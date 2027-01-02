#pragma once

#include "everward/simulation/composition_estimate.hpp"
#include "everward/simulation/compound_contact.hpp"
#include "everward/simulation/core.hpp"
#include "everward/simulation/sensor_power_guidance.hpp"
#include "everward/simulation/target_selection.hpp"

#include <algorithm>
#include <cmath>
#include <cstddef>
#include <limits>
#include <map>
#include <stdexcept>
#include <string>
#include <utility>
#include <vector>

namespace everward::simulation {

enum class PolicyConditionKind {
    EnergyFractionBelow,
    EnergyFractionAbove,
    TemperatureAboveKelvin,
    TemperatureBelowKelvin
};

enum class PolicyActionKind {
    SetPowerAllocation
};

struct SoftwarePolicyRule {
    std::string id;
    PolicyConditionKind condition{PolicyConditionKind::EnergyFractionBelow};
    double threshold{0.0};
    PolicyActionKind action{PolicyActionKind::SetPowerAllocation};
    PowerSubsystem subsystem{PowerSubsystem::Sensors};
    double action_watts{0.0};
};

struct SoftwarePolicy {
    std::string id;
    bool enabled{true};
    std::vector<SoftwarePolicyRule> rules;
};

struct SoftwarePolicyStatus {
    bool installed{false};
    bool enabled{false};
    bool executor_available{false};
    std::string policy_id;
    std::size_t rule_count{0};
    double minimum_computation_power_w{0.0};
};

// Slice 7 (PHASE2_VERTICAL_SLICE_PLAN.md) runtime/telemetry wiring over
// target_selection.hpp's engine-independent math. has_selection is false for
// no selection, an empty/unknown requested id, or a selection whose body has
// since been deregistered -- selected_target_status() never reports a stale
// id as still selected, matching this codebase's other fail-closed
// registered-body lookups (see manipulator_hull_contact.hpp).
struct TargetSelectionStatus {
    bool has_selection{false};
    std::string body_id;
    double surface_range_m{0.0};
    double closing_speed_mps{0.0};
    // Approach step motion classification (see target_selection.hpp's
    // classify_approach_motion): meaningless default (HoldingRange) whenever
    // has_selection is false.
    ApproachMotionState approach_motion{ApproachMotionState::HoldingRange};
};

// Authoritative One-Probe runtime wrapper. SimulationCore owns the probe's
// mechanical state and integration. ProbeRuntime adds world-contact constraints
// and software policy evaluation without moving either responsibility into
// Unreal Engine. Static sphere bodies are intentionally the first simple shape
// representation; later planetary/mesh bodies can extend this contract.
class ProbeRuntime {
public:
    static constexpr std::size_t kGeneration1MaxPolicyRules = 2;
    static constexpr double kGeneration1MinimumPolicyComputationPowerW = 25.0;
    static constexpr double kGeneration1MinimumSensorPowerW = 50.0;
    // Slice 11 passive-observation trigger. Matches
    // EverwardPlayerController.h's TargetSelectionRangeMeters default, so
    // sensors passively observe the same "nearby" volume a player can
    // already select a target within -- no separate ambient-sensing range is
    // invented.
    static constexpr double kGeneration1PassiveObservationRangeM = 500.0;
    // 12x slower than core.hpp's kNominalActiveScanConfidenceTimeConstantS
    // (10 s): passive observation costs no dedicated scan command or time,
    // so it builds confidence far more slowly than deliberately scanning a
    // selected target.
    static constexpr double kGeneration1PassiveObservationConfidenceTimeConstantS = 120.0;

    ProbeRuntime() = default;
    explicit ProbeRuntime(SimulationCore core) : core_(std::move(core)) {}

    [[nodiscard]] static ProbeRuntime make_canonical_ev0001() {
        ProbeRuntime runtime(SimulationCore::make_canonical_ev0001());
        runtime.core_.allocate_power(PowerSubsystem::Sensors, kGeneration1MinimumSensorPowerW);
        runtime.core_.allocate_power(
            PowerSubsystem::Computation,
            kGeneration1MinimumPolicyComputationPowerW);
        (void)runtime.core_.drain_events();
        return runtime;
    }

    [[nodiscard]] const ProbeStateSnapshot& snapshot() const noexcept { return core_.snapshot(); }
    [[nodiscard]] std::int64_t tick() const noexcept { return core_.tick(); }

    // The deployable solar arrays live in SimulationCore; these forward them so the layers above, and
    // ultimately Godot, can read where the arrays actually point. Nothing recomputes an angle on the
    // way out: one source of truth, passed along unchanged.
    void fit_solar_arrays(const SolarArray& dorsal, const SolarArray& ventral) noexcept {
        core_.fit_solar_arrays(dorsal, ventral);
    }
    void set_solar_environment(const SolarEnvironment& environment) noexcept {
        core_.set_solar_environment(environment);
    }
    [[nodiscard]] const SolarArray& solar_array_dorsal() const noexcept {
        return core_.solar_array_dorsal();
    }
    [[nodiscard]] const SolarArray& solar_array_ventral() const noexcept {
        return core_.solar_array_ventral();
    }
    [[nodiscard]] double solar_generation_w() const noexcept { return core_.solar_generation_w(); }


    void advance_wall_ticks(std::int64_t wall_ticks) {
        const Vector3d start_position = core_.snapshot().position_m;
        core_.advance_wall_ticks(wall_ticks);
        const double elapsed_seconds = static_cast<double>(wall_ticks) / static_cast<double>(SimulationClock::TicksPerSecond);
        // Captured before each body is advanced by its own velocity, so
        // resolve_static_contacts can sweep the probe against a body's true
        // motion during this tick instead of only its already-moved final
        // position. See that method's comment for why this matters.
        std::vector<Vector3d> body_start_positions;
        body_start_positions.reserve(static_bodies_.size());
        for (StaticSphereBody& body : static_bodies_) {
            body_start_positions.push_back(body.center_m);
            body.center_m = contact_add(body.center_m, contact_scale(body.velocity_mps, elapsed_seconds));
        }
        // Captured after integration (so it reflects this tick's gravity/
        // thrust) but before resolve_static_contacts can zero it against a
        // body that turns out not to be the true earliest contact. See
        // resolve_planetary_surface_contact's comment for why this matters.
        const Vector3d integrated_velocity = core_.snapshot().velocity_mps;
        resolve_static_contacts(start_position, body_start_positions);
        resolve_planetary_surface_contact(start_position, integrated_velocity);
        evaluate_policy();
        observe_passive_targets(elapsed_seconds);
        reveal_full_confidence_target_classifications();
    }

    // Slice 9 foundation: forwards straight to SimulationCore, the sole
    // owner of the registered body gravity/contact react to. See
    // core.hpp's set_planetary_body for the fail-closed validation and
    // integrate_gravity for the no-op-when-unregistered guarantee.
    void set_planetary_body(SphericalPlanetaryBody body) { core_.set_planetary_body(std::move(body)); }
    void clear_planetary_body() noexcept { core_.clear_planetary_body(); }
    [[nodiscard]] const std::optional<SphericalPlanetaryBody>& planetary_body() const noexcept {
        return core_.planetary_body();
    }

    [[nodiscard]] std::vector<DomainEvent> drain_events() {
        auto events = core_.drain_events();
        events.insert(events.end(), policy_events_.begin(), policy_events_.end());
        policy_events_.clear();
        std::stable_sort(events.begin(), events.end(), [](const DomainEvent& a, const DomainEvent& b) {
            return a.tick < b.tick;
        });
        return events;
    }

    // World geometry registration remains engine independent. Unreal's test
    // environment registers matching presentation bodies through the adapter;
    // the runtime owns whether the probe can actually pass through them.
    void add_static_sphere_body(StaticSphereBody body) {
        if (body.body_id.empty()) {
            throw std::invalid_argument("physical body id must not be empty");
        }
        if (!(body.radius_m > 0.0) || !std::isfinite(body.radius_m)) {
            throw std::invalid_argument("physical body radius must be finite and positive");
        }
        if (!finite_vector(body.center_m)) {
            throw std::invalid_argument("physical body center must be finite");
        }
        const auto duplicate = std::find_if(
            static_bodies_.begin(), static_bodies_.end(),
            [&body](const StaticSphereBody& existing) {
                return existing.body_id == body.body_id;
            });
        if (duplicate != static_bodies_.end()) {
            throw std::invalid_argument("physical body id already registered: " + body.body_id);
        }
        static_bodies_.push_back(std::move(body));
    }

    void clear_static_bodies() noexcept { static_bodies_.clear(); }

    // Slice 12 "manipulator/tool acquisition of a sampled object": the sole
    // deregistration mutation point, mirroring add_static_sphere_body's sole
    // registration boundary above. A missing/already-removed body_id is a
    // no-op rather than an error -- a caller racing with a body that vanished
    // some other way should treat that as "already gone", the same fail-
    // closed spirit update_static_sphere_body_position already applies to an
    // unknown id. Returns whether a body was actually removed for a caller
    // that needs to distinguish the two.
    bool remove_static_sphere_body(const std::string& body_id) noexcept {
        const auto before = static_bodies_.size();
        static_bodies_.erase(
            std::remove_if(
                static_bodies_.begin(), static_bodies_.end(),
                [&body_id](const StaticSphereBody& body) { return body.body_id == body_id; }),
            static_bodies_.end());
        return static_bodies_.size() != before;
    }

    [[nodiscard]] const std::vector<StaticSphereBody>& static_bodies() const noexcept {
        return static_bodies_;
    }

    // Slice 7 "move": authoritative repositioning for a body currently being
    // carried by a grasping manipulator arm (manipulator_move.hpp's
    // grasped_target_position). Every other registered-body reader --
    // contact, target selection, reach -- already reads static_bodies_
    // directly, so updating center_m here is the single mutation point that
    // makes a carried body's contact/selection/reach telemetry follow it
    // without teaching those readers a second notion of "current position".
    // Fails closed (no-op) when body_id is not currently registered, e.g. it
    // was cleared mid-grasp, rather than re-registering or fabricating a
    // body -- matching this codebase's other registered-body lookups.
    void update_static_sphere_body_position(const std::string& body_id, Vector3d new_center_m) {
        if (!finite_vector(new_center_m)) {
            throw std::invalid_argument("physical body center must be finite");
        }
        const auto found = std::find_if(
            static_bodies_.begin(), static_bodies_.end(),
            [&body_id](const StaticSphereBody& existing) { return existing.body_id == body_id; });
        if (found == static_bodies_.end()) {
            return;
        }
        found->center_m = new_center_m;
    }

    void update_static_sphere_body_velocity(const std::string& body_id, Vector3d new_velocity_mps) {
        if (!finite_vector(new_velocity_mps)) {
            throw std::invalid_argument("physical body velocity must be finite");
        }
        const auto found = std::find_if(
            static_bodies_.begin(), static_bodies_.end(),
            [&body_id](const StaticSphereBody& existing) { return existing.body_id == body_id; });
        if (found == static_bodies_.end()) return;
        found->velocity_mps = new_velocity_mps;
    }

    void set_velocity_mps(Vector3d velocity) { core_.set_velocity_mps(velocity); }
    void adjust_attitude_degrees(EulerAttitudeDegrees delta) {
        core_.adjust_attitude_degrees(delta);
    }
    void adjust_local_velocity_mps(Vector3d local_delta_velocity) {
        core_.adjust_local_velocity_mps(local_delta_velocity);
    }

    [[nodiscard]] SensorPowerGuidance scan_power_guidance() const {
        const auto status = policy_status();
        return sensor_power_guidance(
            core_.snapshot().power_allocated_sensors_w, kGeneration1MinimumSensorPowerW,
            status.installed, status.enabled, status.policy_id);
    }

    void start_scan(const std::string& target_id, double duration_s) {
        const auto guidance = scan_power_guidance();
        if (guidance.state != SensorPowerState::Ready) {
            throw std::runtime_error(
                guidance.compact_message + ". sensors below minimum operating power: need >= " +
                whole_watts(kGeneration1MinimumSensorPowerW) + " W. " + guidance.message);
        }
        core_.start_scan(target_id, duration_s);
    }

    void cancel_scan() { core_.cancel_scan(); }

    void allocate_power(PowerSubsystem subsystem, double watts) {
        core_.allocate_power(subsystem, watts);
        if (subsystem == PowerSubsystem::Sensors &&
            watts < kGeneration1MinimumSensorPowerW &&
            core_.snapshot().is_scanning) {
            core_.cancel_scan();
        }
    }

    void set_subsystem_operational(PowerSubsystem subsystem, bool operational) {
        core_.set_subsystem_operational(subsystem, operational);
    }
    bool install_awakening_drive(double force) {return core_.install_awakening_drive(force);}
    bool set_opening_ground_velocity(double speed,double climb=0) {return core_.set_opening_ground_velocity(speed,climb);}
    void set_opening_fragment_envelope(bool on) {core_.set_opening_fragment_envelope(on);}
    bool turn_opening_ground(double delta) {return core_.turn_opening_ground(delta);}
    bool set_opening_hop_velocity(Vector3d v) {return core_.set_opening_hop_velocity(v);}
    bool strip_opening_mass_kg(double kg) {return core_.strip_opening_mass_kg(kg);}
    bool install_awakening_collector(double peak) {return core_.install_awakening_collector(peak);}
    bool install_awakening_fan() {return core_.install_awakening_fan();}
    bool configure_awakening_energy() {return core_.configure_awakening_energy();}
    void set_energy_generation_w(double watts) { core_.set_energy_generation_w(watts); }
    void set_passive_cooling_w_per_k(double watts_per_k) { core_.set_passive_cooling_w_per_k(watts_per_k); }
    void set_max_operating_temperature_k(double kelvin) { core_.set_max_operating_temperature_k(kelvin); }
    [[nodiscard]] double total_power_allocated_w() const noexcept { return core_.total_power_allocated_w(); }
    void add_stored_material_kg(double kilograms, std::string material_id = "raw_regolith") {
        core_.add_stored_material_kg(kilograms, std::move(material_id));
    }
    void extend_energy_capacity_j(double j) { core_.extend_energy_capacity_j(j); }
    void extend_storage_capacity_kg(double kg) { core_.extend_storage_capacity_kg(kg); }
    [[nodiscard]] double eligible_material_kg(SimulationCore::MaterialEligibility eligible = nullptr) const {
        return core_.eligible_material_kg(eligible);
    }
    std::map<std::string, double> consume_stored_material_kg(double kilograms, SimulationCore::MaterialEligibility eligible = nullptr) {
        return core_.consume_stored_material_kg(kilograms,eligible);
    }
    std::map<std::string, double> consume_stored_material_kg(const std::string& material_id, double kilograms) {
        return core_.consume_stored_material_kg(material_id, kilograms);
    }
    [[nodiscard]] const std::map<std::string, double>& material_inventory_kg() const noexcept {
        return core_.material_inventory_kg();
    }
    [[nodiscard]] const std::map<std::string, TargetKnowledgeState>& target_knowledge() const noexcept {
        return core_.target_knowledge();
    }
    [[nodiscard]] std::optional<TargetKnowledgeState> target_knowledge_state(
            const std::string& target_id) const {
        return core_.target_knowledge_state(target_id);
    }

    // Slice 11 composition estimation with uncertainty: before an active
    // scan's accumulated confidence reaches full, report a confidence-scaled
    // estimate of the registered body's true material instead of nothing at
    // all. Uncertainty narrows as confidence grows and only reaches zero
    // once reveal_full_confidence_target_classifications() takes over the
    // classification outright at confidence 1.0; this never substitutes for
    // that authoritative reveal and never fabricates a material identity for
    // a body that does not carry one. Fails closed to std::nullopt for an
    // unobserved target or a plain reference body with no known composition,
    // matching this codebase's other registered-id lookups.
    [[nodiscard]] std::optional<CompositionEstimate> composition_estimate_for_target(
            const std::string& target_id) const {
        for (const StaticSphereBody& body : static_bodies_) {
            if (body.body_id != target_id || body.material_id.empty()) {
                continue;
            }
            const auto knowledge = core_.target_knowledge_state(target_id);
            if (!knowledge.has_value() || knowledge->confidence <= 0.0 ||
                    knowledge->active_scan_s <= 0.0) {
                return std::nullopt;
            }
            const double confidence = std::clamp(knowledge->confidence, 0.0, 1.0);
            return make_composition_estimate(body.material_id, confidence, 1.0 - confidence, confidence);
        }
        return std::nullopt;
    }

    void consume_stored_energy_j(double joules) { core_.consume_stored_energy_j(joules); }
    void add_stored_energy_j(double joules) { core_.add_stored_energy_j(joules); }
    void set_above_night(bool above) noexcept { core_.set_above_night(above); }
    [[nodiscard]] bool above_night() const noexcept { return core_.above_night(); }
    void set_stern_fan_w(double peak) noexcept { core_.set_stern_fan_w(peak); }
    [[nodiscard]] double stern_fan_w() const noexcept { return core_.stern_fan_w(); }
    [[nodiscard]] double awakening_light_w_m2() const noexcept { return core_.awakening_light_w_m2(); }

    void install_policy(SoftwarePolicy policy) {
        validate_policy(policy);
        active_policy_ = std::move(policy);
        has_policy_ = true;
        policy_events_.push_back({
            tick(),
            DomainEventType::PolicyChanged,
            "policy installed: " + active_policy_.id
        });
    }

    void clear_policy() {
        if (!has_policy_) {
            return;
        }
        const std::string previous_id = active_policy_.id;
        active_policy_ = SoftwarePolicy{};
        has_policy_ = false;
        policy_events_.push_back({tick(), DomainEventType::PolicyChanged, "policy cleared: " + previous_id});
    }

    [[nodiscard]] SoftwarePolicyStatus policy_status() const noexcept {
        SoftwarePolicyStatus status;
        status.installed = has_policy_;
        status.enabled = has_policy_ && active_policy_.enabled;
        status.executor_available = policy_executor_available();
        status.policy_id = has_policy_ ? active_policy_.id : std::string{};
        status.rule_count = has_policy_ ? active_policy_.rules.size() : 0;
        status.minimum_computation_power_w = kGeneration1MinimumPolicyComputationPowerW;
        return status;
    }

    [[nodiscard]] const SoftwarePolicy* active_policy() const noexcept {
        return has_policy_ ? &active_policy_ : nullptr;
    }

    // Selects the nearest registered body within max_selection_range_m, or
    // clears the selection when none is registered or in range. Mirrors
    // find_nearest_selectable_target's own no-guessing contract.
    void select_nearest_target(double max_selection_range_m) {
        const auto nearest = find_nearest_selectable_target(
            core_.snapshot().position_m, static_bodies_, max_selection_range_m);
        selected_target_id_ = nearest.has_value() ? nearest->body_id : std::string{};
    }

    // Explicitly selects a target by id. An empty or currently-unregistered
    // id clears the selection rather than keeping a stale one (fail-closed,
    // same contract as select_target_telemetry).
    void select_target(const std::string& body_id) {
        const auto telemetry = select_target_telemetry(
            body_id, static_bodies_, core_.snapshot().position_m, core_.snapshot().velocity_mps);
        selected_target_id_ = telemetry.has_value() ? telemetry->body_id : std::string{};
    }

    void clear_target_selection() noexcept { selected_target_id_.clear(); }

    // Recomputed from the live registry/pose on every call rather than
    // cached, so range/closing speed always reflect the current tick and a
    // since-deregistered selection reports has_selection=false without
    // requiring a mutating call to notice.
    [[nodiscard]] TargetSelectionStatus selected_target_status() const noexcept {
        const auto& state = core_.snapshot();
        const auto telemetry = select_target_telemetry(
            selected_target_id_, static_bodies_, state.position_m, state.velocity_mps);
        TargetSelectionStatus status;
        if (telemetry.has_value()) {
            status.has_selection = true;
            status.body_id = telemetry->body_id;
            status.surface_range_m = telemetry->surface_range_m;
            status.closing_speed_mps = telemetry->closing_speed_mps;
            status.approach_motion = classify_approach_motion(telemetry->closing_speed_mps);
        }
        return status;
    }

private:
    // The probe is represented by the authoritative compound envelope
    // (ProbeCompoundCollisionEnvelope): several local-space sphere samples
    // rather than one oversized bounding sphere. A candidate therefore
    // carries the contacted body alongside the winning sample's geometry.
    struct ContactCandidate {
        const StaticSphereBody* body{nullptr};
        CompoundContactCandidate sample_hit{};
    };

    [[nodiscard]] static bool finite_vector(Vector3d value) noexcept {
        return std::isfinite(value.x) && std::isfinite(value.y) && std::isfinite(value.z);
    }

    [[nodiscard]] static double dot(Vector3d a, Vector3d b) noexcept {
        return a.x * b.x + a.y * b.y + a.z * b.z;
    }

    // Sweeps every local-space sample in the authoritative compound envelope
    // (rotated by the probe's current attitude) against one body and keeps
    // the earliest genuine hit. This is the direct replacement for the
    // retired single-sphere sweep: a long probe with wing samples can now be
    // touched by its nose or a wing tip instead of an oversized center
    // sphere reporting contact in visibly empty space around the hull.
    //
    // A registered body may itself be moving (StaticSphereBody::velocity_mps,
    // added by the released-object-momentum slice). body_start_center is
    // that body's position at the *start* of this tick (before
    // advance_wall_ticks's own per-tick integration moved it to body's
    // current, already-advanced center_m). The probe/body pair is swept in
    // the body's rest frame -- body held fixed at body_start_center, probe
    // given the pair's *relative* displacement -- which is exact for
    // constant-velocity motion within one fixed step and is the standard
    // way to avoid two moving objects tunnelling through each other: without
    // it, a fast body crossing a stationary probe is tested only against
    // its already-moved final position and can cross the probe's swept path
    // entirely undetected, or a body moving away from the probe can read as
    // an approach because only the probe's own absolute velocity was
    // consulted. See resolve_static_contacts below for why resolution still
    // uses the body's true (current) position once a hit is found.
    [[nodiscard]] bool sweep_probe_against_body(
        Vector3d start,
        Vector3d end,
        EulerAttitudeDegrees attitude,
        const StaticSphereBody& body,
        Vector3d body_start_center,
        ContactCandidate& candidate) const noexcept {
        const Vector3d body_delta = contact_subtract(body.center_m, body_start_center);
        const Vector3d relative_end = contact_subtract(end, body_delta);
        StaticSphereBody rest_frame_body = body;
        rest_frame_body.center_m = body_start_center;

        const CompoundContactCandidate hit = sweep_compound_probe_against_body(
            start, relative_end, attitude, core_.snapshot().compound_collision_envelope, rest_frame_body);
        if (!hit.hit) {
            return false;
        }

        const Vector3d relative_velocity = contact_subtract(core_.snapshot().velocity_mps, body.velocity_mps);
        const double inward_normal_speed = std::max(0.0, -dot(relative_velocity, hit.normal));

        // If we begin touching/overlapping but are already moving apart
        // (relative to the body's own motion), do not manufacture another
        // contact event or pin the probe to the surface.
        if (hit.fraction == 0.0 && inward_normal_speed <= 1e-9) {
            return false;
        }

        candidate.body = &body;
        candidate.sample_hit = hit;
        return true;
    }

    void resolve_static_contacts(Vector3d start_position, const std::vector<Vector3d>& body_start_positions) {
        if (static_bodies_.empty()) {
            return;
        }

        const auto& state = core_.snapshot();
        const Vector3d integrated_end = state.position_m;
        const EulerAttitudeDegrees attitude = state.attitude_degrees;

        ContactCandidate earliest;
        earliest.sample_hit.fraction = std::numeric_limits<double>::infinity();
        std::size_t earliest_index = 0;

        for (std::size_t index = 0; index < static_bodies_.size(); ++index) {
            const StaticSphereBody& body = static_bodies_[index];
            ContactCandidate candidate;
            if (sweep_probe_against_body(
                    start_position, integrated_end, attitude, body, body_start_positions[index], candidate) &&
                candidate.sample_hit.fraction < earliest.sample_hit.fraction) {
                earliest = candidate;
                earliest_index = index;
            }
        }

        if (earliest.body == nullptr) {
            return;
        }

        // The probe's own post-contact velocity must be deflected from its
        // true absolute velocity (resolve_compound_contact's
        // resolved_velocity becomes the probe's actual world velocity via
        // core_.resolve_contact below) -- but the *reported* relative
        // velocity/impact speed a moving body produces must subtract the
        // body's own motion first, exactly like
        // resolve_planetary_surface_contact already does for a moving
        // planetary body. A stationary body (velocity_mps == {}) makes both
        // identical to the pre-existing behavior.
        const Vector3d absolute_incoming_velocity = state.velocity_mps;
        const Vector3d relative_velocity = contact_subtract(absolute_incoming_velocity, earliest.body->velocity_mps);
        const double normal_speed_mps = std::max(0.0, -dot(relative_velocity, earliest.sample_hit.normal));

        // resolve_compound_contact places the resolved probe position
        // relative to whatever body center it is given. earliest.body->
        // center_m is that body's already-advanced end-of-tick position
        // (see advance_wall_ticks), which for a fast-moving body can be far
        // from where the contact actually happened within this tick -- using
        // it directly would snap the probe next to the body's eventual
        // resting place instead of the true contact point. Interpolate the
        // body's own straight-line motion by the same fraction the sweep
        // found instead; for a stationary body (the pre-existing case)
        // body_start_positions[earliest_index] == earliest.body->center_m,
        // so this is exactly the previous behavior.
        StaticSphereBody body_at_contact = *earliest.body;
        body_at_contact.center_m = contact_add(
            body_start_positions[earliest_index],
            contact_scale(
                contact_subtract(earliest.body->center_m, body_start_positions[earliest_index]),
                earliest.sample_hit.fraction));

        const ProbeCollisionSphereSample& sample =
            state.compound_collision_envelope.samples[earliest.sample_hit.sample_index];
        // The velocity is resolved in the body's rest frame and moved back to the world frame: the probe keeps its
        // own tangential motion but can no longer move into the body faster than the body moves (its normal
        // component becomes the body's). For a stationary body this is exactly the previous resolution. Resolving the
        // absolute velocity instead left a stationary probe at rest under a moving body, so the body hit it again on
        // every following tick -- 37 contact events and their damage for one 12 m/s impact (#378 G07).
        CompoundContactResolution resolution = resolve_compound_contact(
            earliest.sample_hit, attitude, sample, body_at_contact, relative_velocity);
        resolution.resolved_velocity = contact_add(resolution.resolved_velocity, earliest.body->velocity_mps);

        core_.resolve_contact(
            earliest.body->body_id,
            resolution.resolved_probe_root,
            resolution.surface_point,
            earliest.sample_hit.normal,
            relative_velocity,
            normal_speed_mps,
            resolution.resolved_velocity);
    }

    // Slice 9 follow-up: swept contact against a registered planetary body's
    // reference sphere, now sweeping the same five-sample compound hull
    // resolve_static_contacts already sweeps against small local bodies
    // instead of treating the probe as a single point at zero clearance --
    // a wing-first or nose-first approach to a planetary surface is now
    // stopped by the actual hull sample nearest the ground, matching how a
    // registered StaticSphereBody already behaves. Composing this with
    // resolve_static_contacts in the same tick (a registered planetary body
    // and static bodies both present) is now covered: advance_wall_ticks()
    // passes both calls the same true pre-tick start_position, and
    // resolve_compound_contact's resolved probe root always lands exactly on
    // that original straight-line segment, so this sweep still finds any
    // true remaining crossing on the shortened [start, resolved_point]
    // segment even when resolve_static_contacts already moved the probe.
    //
    // The position sweep can safely reuse that shortened segment because it
    // is collinear, but the *velocity* used for damage/impact severity
    // cannot: when this sweep actually corrects (resolution.corrected),
    // resolve_static_contacts's stop was not the true earliest contact --
    // the planetary surface was -- so its zeroed/deflected post-contact
    // velocity does not describe this impact. incoming_velocity is
    // therefore taken from the caller (the velocity immediately after this
    // tick's integration, before resolve_static_contacts could touch it)
    // rather than re-read from the current snapshot, so last_contact_
    // normal_speed_mps still reflects the true impact speed instead of
    // whatever resolve_static_contacts left behind. See the "Slice 9
    // composition" cases in software_policy_tests.cpp (a distant unrelated
    // body, a nearer body that legitimately wins, and a body positioned
    // beyond the planetary surface that must not let the probe tunnel
    // through to reach it, including at the correct recorded impact speed).
    void resolve_planetary_surface_contact(Vector3d start_position, Vector3d incoming_velocity) {
        const auto& planetary_body = core_.planetary_body();
        if (!planetary_body.has_value()) {
            return;
        }

        const auto& state = core_.snapshot();
        const CompoundSurfaceContactResolution resolution = resolve_compound_swept_surface_contact(
            start_position,
            state.position_m,
            incoming_velocity,
            state.attitude_degrees,
            state.compound_collision_envelope,
            *planetary_body);
        if (!resolution.corrected) {
            return;
        }

        const Vector3d relative_velocity = body_relative_velocity(incoming_velocity, *planetary_body);
        const double inward_normal_speed = std::max(0.0, -dot(relative_velocity, resolution.normal));

        core_.resolve_contact(
            planetary_body->body_id,
            resolution.resolved_probe_root,
            resolution.surface_point,
            resolution.normal,
            relative_velocity,
            inward_normal_speed,
            resolution.resolved_velocity);
    }

    [[nodiscard]] bool policy_executor_available() const noexcept {
        const auto& state = core_.snapshot();
        return state.computation_operational &&
               state.power_allocated_computation_w >= kGeneration1MinimumPolicyComputationPowerW;
    }

    static void validate_policy(const SoftwarePolicy& policy) {
        if (policy.id.empty()) {
            throw std::invalid_argument("policy id must not be empty");
        }
        if (policy.rules.empty()) {
            throw std::invalid_argument("policy must contain at least one rule");
        }
        if (policy.rules.size() > kGeneration1MaxPolicyRules) {
            throw std::invalid_argument("Generation-1 policy exceeds two-rule computation limit");
        }

        for (const auto& rule : policy.rules) {
            if (rule.id.empty()) {
                throw std::invalid_argument("policy rule id must not be empty");
            }
            switch (rule.condition) {
                case PolicyConditionKind::EnergyFractionBelow:
                case PolicyConditionKind::EnergyFractionAbove:
                    if (rule.threshold < 0.0 || rule.threshold > 1.0) {
                        throw std::invalid_argument("energy-fraction policy threshold must be within [0, 1]");
                    }
                    break;
                case PolicyConditionKind::TemperatureAboveKelvin:
                case PolicyConditionKind::TemperatureBelowKelvin:
                    if (!(rule.threshold > 0.0)) {
                        throw std::invalid_argument("temperature policy threshold must be positive kelvin");
                    }
                    break;
            }
            if (rule.action_watts < 0.0) {
                throw std::invalid_argument("policy power action must be non-negative");
            }
        }
    }

    [[nodiscard]] static bool condition_matches(const SoftwarePolicyRule& rule, const ProbeStateSnapshot& state) noexcept {
        switch (rule.condition) {
            case PolicyConditionKind::EnergyFractionBelow: {
                const double fraction = state.energy_capacity_j > 0.0
                    ? state.stored_energy_j / state.energy_capacity_j
                    : 0.0;
                return fraction < rule.threshold;
            }
            case PolicyConditionKind::EnergyFractionAbove: {
                const double fraction = state.energy_capacity_j > 0.0
                    ? state.stored_energy_j / state.energy_capacity_j
                    : 0.0;
                return fraction > rule.threshold;
            }
            case PolicyConditionKind::TemperatureAboveKelvin:
                return state.temperature_k > rule.threshold;
            case PolicyConditionKind::TemperatureBelowKelvin:
                return state.temperature_k < rule.threshold;
        }
        return false;
    }

    [[nodiscard]] static double current_allocation(PowerSubsystem subsystem, const ProbeStateSnapshot& state) noexcept {
        switch (subsystem) {
            case PowerSubsystem::Sensors:
                return state.power_allocated_sensors_w;
            case PowerSubsystem::Propulsion:
                return state.power_allocated_propulsion_w;
            case PowerSubsystem::Computation:
                return state.power_allocated_computation_w;
            case PowerSubsystem::Thermal:
                return state.power_allocated_thermal_w;
        }
        return 0.0;
    }

    [[nodiscard]] static std::string whole_watts(double watts) {
        return std::to_string(static_cast<long long>(std::llround(watts)));
    }

    [[nodiscard]] static std::string subsystem_label(PowerSubsystem subsystem) {
        switch (subsystem) {
            case PowerSubsystem::Sensors:
                return "Sensors";
            case PowerSubsystem::Propulsion:
                return "Propulsion";
            case PowerSubsystem::Computation:
                return "Computation";
            case PowerSubsystem::Thermal:
                return "Thermal";
        }
        return "Unknown";
    }

    [[nodiscard]] static std::string condition_summary(const SoftwarePolicyRule& rule) {
        switch (rule.condition) {
            case PolicyConditionKind::EnergyFractionBelow:
                return "energy reserve below " +
                       std::to_string(static_cast<long long>(std::llround(rule.threshold * 100.0))) + "%";
            case PolicyConditionKind::EnergyFractionAbove:
                return "energy reserve above " +
                       std::to_string(static_cast<long long>(std::llround(rule.threshold * 100.0))) + "%";
            case PolicyConditionKind::TemperatureAboveKelvin:
                return "temperature above " + whole_watts(rule.threshold) + " K";
            case PolicyConditionKind::TemperatureBelowKelvin:
                return "temperature below " + whole_watts(rule.threshold) + " K";
        }
        return "condition matched";
    }

    void evaluate_policy() {
        if (!has_policy_ || !active_policy_.enabled || !policy_executor_available()) {
            return;
        }

        for (const auto& rule : active_policy_.rules) {
            const auto state_before_action = core_.snapshot();
            if (!condition_matches(rule, state_before_action)) {
                continue;
            }

            const double allocation_before = current_allocation(rule.subsystem, state_before_action);
            if (std::fabs(allocation_before - rule.action_watts) < 1e-9) {
                continue;
            }

            try {
                allocate_power(rule.subsystem, rule.action_watts);
                policy_events_.push_back({
                    tick(),
                    DomainEventType::PolicyRuleTriggered,
                    "AUTOMATION: " + subsystem_label(rule.subsystem) + " " +
                        whole_watts(allocation_before) + " W -> " +
                        whole_watts(rule.action_watts) + " W // " +
                        condition_summary(rule)
                });
            } catch (const std::exception& error) {
                policy_events_.push_back({
                    tick(),
                    DomainEventType::PolicyActionRejected,
                    "AUTOMATION REJECTED: " + subsystem_label(rule.subsystem) + " " +
                        whole_watts(allocation_before) + " W -> " +
                        whole_watts(rule.action_watts) + " W // " +
                        condition_summary(rule) + " // " + error.what()
                });
            }

            if (!policy_executor_available()) {
                break;
            }
        }
    }

    // Slice 11 passive-observation trigger: the sole place that decides
    // *when* a passive observation happens, keeping core.hpp's
    // record_passive_observation() a pure evidence-recording boundary with
    // no notion of registered bodies, range, or sensor power. Every fixed
    // tick the sensors are powered at or above the same minimum an active
    // scan already requires (kGeneration1MinimumSensorPowerW -- no separate
    // ambient/idle power tier is invented), every registered body within
    // kGeneration1PassiveObservationRangeM of the probe accumulates passive
    // evidence at kGeneration1PassiveObservationConfidenceTimeConstantS's far
    // slower rate than an active scan. The body currently under an active
    // scan is skipped so a single tick never double-credits the same
    // evidence through both observation modes; integrate_scan() (core.hpp)
    // remains its sole source of ActiveScan evidence.
    void observe_passive_targets(double seconds) {
        if (seconds <= 0.0) {
            return;
        }
        const auto& state = core_.snapshot();
        if (state.power_allocated_sensors_w < kGeneration1MinimumSensorPowerW) {
            return;
        }
        const double confidence_gain =
            std::min(1.0, seconds / kGeneration1PassiveObservationConfidenceTimeConstantS);
        for (const StaticSphereBody& body : static_bodies_) {
            if (state.is_scanning && body.body_id == state.active_scan_target_id) {
                continue;
            }
            if (surface_range_to_body(state.position_m, body) > kGeneration1PassiveObservationRangeM) {
                continue;
            }
            core_.record_passive_observation(
                body.body_id, seconds, confidence_gain, SimulationCore::kNominalInstrumentResolution);
        }
    }

    // Slice 11 composition/classification: SimulationCore's target_knowledge
    // deliberately never fabricates a classification on its own (see
    // observe_active_scan_progress()'s comment) because it has no notion of
    // registered physical bodies or their ground-truth composition -- only
    // ProbeRuntime owns static_bodies_. This is the one place that closes
    // that gap: once a target's accumulated active-scan confidence has
    // actually reached full (1.0), and the same-id registered body carries a
    // known material_id, the real composition is revealed through
    // SimulationCore::set_target_classification(), the sole mutation point
    // for that field. A plain reference body with an empty material_id (or
    // any id with no matching registered body at all) is left exactly as
    // Core already reported it -- Observed, never a fabricated
    // Characterized reading.
    void reveal_full_confidence_target_classifications() {
        for (const StaticSphereBody& body : static_bodies_) {
            if (body.material_id.empty()) {
                continue;
            }
            const auto knowledge = core_.target_knowledge_state(body.body_id);
            if (!knowledge.has_value() || knowledge->level == KnowledgeLevel::Characterized) {
                continue;
            }
            if (knowledge->active_scan_s > 0.0 && knowledge->confidence >= 1.0) {
                core_.set_target_classification(body.body_id, body.material_id);
            }
        }
    }

    SimulationCore core_{};
    std::vector<StaticSphereBody> static_bodies_{};
    bool has_policy_{false};
    SoftwarePolicy active_policy_{};
    std::vector<DomainEvent> policy_events_{};
    std::string selected_target_id_{};
};

} // namespace everward::simulation
