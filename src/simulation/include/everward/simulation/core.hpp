#pragma once

#include "everward/simulation/clock.hpp"
#include "everward/simulation/material_consumption.hpp"
#include "everward/simulation/planetary_body.hpp"
#include "everward/simulation/solar_power.hpp"
#include "everward/simulation/types.hpp"

#include <cmath>
#include <functional>
#include <cstdint>
#include <map>
#include <optional>
#include <stdexcept>
#include <string>
#include <utility>
#include <vector>

namespace everward::simulation {

class SimulationCore {
public:
    static constexpr double kCanonicalEv0001EnergyGenerationW = 75.0;
    // Slice 11 foundation (observe_active_scan_progress() below): matches
    // EverwardPlayerController.h's default Phase2ScanDurationSeconds, so one
    // uninterrupted nominal-length active scan brings a target's knowledge
    // confidence to full (1.0). A sensor-damage-elongated scan (see
    // impact_damage.hpp's DamageAwareProbeRuntime::start_scan) still reaches
    // the same confidence, it simply takes longer wall-clock time to do so,
    // since duration is the only channel scan damage already degrades.
    static constexpr double kNominalActiveScanConfidenceTimeConstantS = 10.0;
    // Per-instrument resolving power beyond this nominal baseline is later
    // work (Slice 11's "instrument-dependent resolution" bullet); this
    // foundation records a fixed nominal value rather than inventing one.
    static constexpr double kNominalInstrumentResolution = 1.0;

    SimulationCore() = default;

    [[nodiscard]] static SimulationCore make_canonical_ev0001() {
        SimulationCore core;
        core.set_energy_generation_w(kCanonicalEv0001EnergyGenerationW);
        return core;
    }

    // Save/load restoration boundary (see save_data.hpp). Unlike the command
    // methods below, this does not replay gameplay actions: it reconstructs
    // authoritative state that was already valid when a save was captured.
    // It therefore checks internal consistency (finite values, capacities,
    // scan-state agreement) rather than command-specific gameplay rules, so
    // a corrupt or hand-edited save fails clearly instead of resuming into
    // physically impossible state.
    [[nodiscard]] static SimulationCore restore_from_snapshot(
            ProbeStateSnapshot snapshot,
            std::int64_t tick) {
        if (tick < 0) {
            throw std::invalid_argument("tick must be non-negative");
        }
        require_finite_vector(snapshot.position_m, "position_m");
        require_finite_vector(snapshot.velocity_mps, "velocity_mps");
        require_finite_attitude(snapshot.attitude_degrees);
        if (!std::isfinite(snapshot.mass_kg) || snapshot.mass_kg <= 0.0) {
            throw std::invalid_argument("mass_kg must be finite and positive");
        }
        if (!std::isfinite(snapshot.energy_capacity_j) || snapshot.energy_capacity_j <= 0.0) {
            throw std::invalid_argument("energy_capacity_j must be finite and positive");
        }
        if (!std::isfinite(snapshot.stored_energy_j) ||
            snapshot.stored_energy_j < 0.0 ||
            snapshot.stored_energy_j > snapshot.energy_capacity_j + 1e-6) {
            throw std::invalid_argument("stored_energy_j out of range for energy_capacity_j");
        }
        if (!std::isfinite(snapshot.energy_generation_w) || snapshot.energy_generation_w < 0.0) {
            throw std::invalid_argument("energy_generation_w must be finite and non-negative");
        }
        if (!std::isfinite(snapshot.awakening_drive_force_n) || (snapshot.awakening_drive_force_n!=0 && (!snapshot.awakening_fragment_v1 || snapshot.awakening_drive_force_n<125 || snapshot.awakening_drive_force_n>200))) throw std::invalid_argument("invalid opening drive rating");
        if (!std::isfinite(snapshot.awakening_collector_peak_w) || snapshot.awakening_collector_peak_w<0 || snapshot.awakening_collector_peak_w>kAwakeningCollectorMounts*kAwakeningCollectorMaxPeakW || (!snapshot.awakening_fragment_v1 && snapshot.awakening_collector_peak_w!=0)) throw std::invalid_argument("invalid collector rating");
        if (snapshot.awakening_fan_peak_w!=0.0 && (snapshot.awakening_fan_peak_w!=kAwakeningFanPeakW || !snapshot.awakening_fragment_v1)) throw std::invalid_argument("invalid fan array rating");
        if (snapshot.awakening_fragment_v1 && (snapshot.energy_generation_w!=0.0 || snapshot.power_allocated_propulsion_w!=0.0 || snapshot.can_thrust || snapshot.energy_capacity_j<kAwakeningBatteryCapacityJ || (snapshot.stored_energy_j==0.0 && (snapshot.power_allocated_sensors_w!=0.0 || snapshot.power_allocated_computation_w!=0.0 || snapshot.power_allocated_thermal_w!=0.0)))) throw std::invalid_argument("invalid opening energy profile");
        if (!std::isfinite(snapshot.temperature_k) || snapshot.temperature_k <= 0.0) {
            throw std::invalid_argument("temperature_k must be finite and positive");
        }
        if (!std::isfinite(snapshot.ambient_temperature_k) || snapshot.ambient_temperature_k <= 0.0) {
            throw std::invalid_argument("ambient_temperature_k must be finite and positive");
        }
        if (!std::isfinite(snapshot.thermal_capacity_j_per_k) || snapshot.thermal_capacity_j_per_k <= 0.0) {
            throw std::invalid_argument("thermal_capacity_j_per_k must be finite and positive");
        }
        if (!std::isfinite(snapshot.passive_cooling_w_per_k) || snapshot.passive_cooling_w_per_k < 0.0) {
            throw std::invalid_argument("passive_cooling_w_per_k must be finite and non-negative");
        }
        if (!std::isfinite(snapshot.max_operating_temperature_k) ||
            snapshot.max_operating_temperature_k <= 0.0) {
            throw std::invalid_argument("max_operating_temperature_k must be finite and positive");
        }
        if (!std::isfinite(snapshot.storage_capacity_kg) || snapshot.storage_capacity_kg < 0.0) {
            throw std::invalid_argument("storage_capacity_kg must be finite and non-negative");
        }
        if (!std::isfinite(snapshot.storage_used_kg) ||
            snapshot.storage_used_kg < 0.0 ||
            snapshot.storage_used_kg > snapshot.storage_capacity_kg + 1e-6) {
            throw std::invalid_argument("storage_used_kg out of range for storage_capacity_kg");
        }
        double material_inventory_total_kg = 0.0;
        for (const auto& [material_id, kilograms] : snapshot.material_inventory_kg) {
            if (material_id.empty()) {
                throw std::invalid_argument("material_inventory_kg entry must have a non-empty material id");
            }
            if (!std::isfinite(kilograms) || kilograms <= 0.0) {
                throw std::invalid_argument("material_inventory_kg entry must be finite and positive");
            }
            material_inventory_total_kg += kilograms;
        }
        if (std::abs(material_inventory_total_kg - snapshot.storage_used_kg) > 1e-6) {
            throw std::invalid_argument(
                "material_inventory_kg does not sum to storage_used_kg");
        }
        if (!std::isfinite(snapshot.power_capacity_w) || snapshot.power_capacity_w < 0.0) {
            throw std::invalid_argument("power_capacity_w must be finite and non-negative");
        }
        const double total_allocated_w =
            snapshot.power_allocated_sensors_w + snapshot.power_allocated_propulsion_w +
            snapshot.power_allocated_computation_w + snapshot.power_allocated_thermal_w;
        if (snapshot.power_allocated_sensors_w < 0.0 || snapshot.power_allocated_propulsion_w < 0.0 ||
            snapshot.power_allocated_computation_w < 0.0 || snapshot.power_allocated_thermal_w < 0.0 ||
            total_allocated_w > snapshot.power_capacity_w + 1e-6) {
            throw std::invalid_argument("power allocation out of range for power_capacity_w");
        }
        if (!std::isfinite(snapshot.scan_remaining_s) || snapshot.scan_remaining_s < 0.0) {
            throw std::invalid_argument("scan_remaining_s must be finite and non-negative");
        }
        if (snapshot.is_scanning == snapshot.active_scan_target_id.empty()) {
            throw std::invalid_argument(
                "is_scanning must agree with whether active_scan_target_id is set");
        }
        for (const auto& [target_id, knowledge] : snapshot.target_knowledge) {
            if (target_id.empty() || knowledge.target_id != target_id) {
                throw std::invalid_argument(
                    "target_knowledge entry key must be a non-empty id matching its target_id");
            }
            if (!std::isfinite(knowledge.passive_observation_s) || knowledge.passive_observation_s < 0.0 ||
                !std::isfinite(knowledge.active_scan_s) || knowledge.active_scan_s < 0.0) {
                throw std::invalid_argument("target_knowledge observation durations must be finite and non-negative");
            }
            if (!std::isfinite(knowledge.confidence) ||
                knowledge.confidence < 0.0 || knowledge.confidence > 1.0) {
                throw std::invalid_argument("target_knowledge confidence must be finite and between 0 and 1");
            }
            if (!std::isfinite(knowledge.best_instrument_resolution) ||
                knowledge.best_instrument_resolution < 0.0 || knowledge.best_instrument_resolution > 1.0) {
                throw std::invalid_argument(
                    "target_knowledge best_instrument_resolution must be finite and between 0 and 1");
            }
        }

        snapshot.attitude_degrees.yaw = normalize_degrees(snapshot.attitude_degrees.yaw);
        snapshot.attitude_degrees.pitch = normalize_degrees(snapshot.attitude_degrees.pitch);
        snapshot.attitude_degrees.roll = normalize_degrees(snapshot.attitude_degrees.roll);

        SimulationCore core;
        core.clock_ = SimulationClock(tick);
        core.probe_ = std::move(snapshot);
        return core;
    }

    [[nodiscard]] const ProbeStateSnapshot& snapshot() const noexcept { return probe_; }
    [[nodiscard]] std::int64_t tick() const noexcept { return clock_.tick(); }

    // A bounded local ground-traction demonstrator, not a flight thruster.
    bool install_awakening_drive(double force_n) {
        if (!probe_.awakening_fragment_v1 || probe_.awakening_drive_force_n!=0 ||
            !std::isfinite(force_n) || force_n<125 || force_n>200) return false;
        probe_.awakening_drive_force_n=force_n;
        return true;
    }
    // climb is the vertical speed that keeps the wreck on sloping ground (caller's terrain).
    bool set_opening_ground_velocity(double speed,double climb=0) {
        if (!probe_.awakening_fragment_v1 || probe_.awakening_drive_force_n<125 ||
            !std::isfinite(speed) || std::abs(speed)>kOpeningGroundMaxMps ||
            !std::isfinite(climb) || std::abs(climb)>0.5*kOpeningGroundMaxMps) return false;
        if (speed!=0 && (!probe_.propulsion_operational || !probe_.computation_operational ||
            !probe_.sensors_operational || probe_.is_overheated || probe_.stored_energy_j<=0 ||
            probe_.power_allocated_computation_w<25 || probe_.power_allocated_sensors_w<50 || planetary_body_)) return false;
        // Along the hull's heading (positive yaw turns toward +Y, the probe's right).
        const double yaw=probe_.attitude_degrees.yaw*kDegreesToRadians;
        probe_.velocity_mps={speed*std::cos(yaw),speed*std::sin(yaw),climb};
        return true;
    }
    // Driving off the canonical line sweeps what is left of the wreck, not the original
    // 15.8 m hull. Set by the ground drive for the length of a drive only.
    void set_opening_fragment_envelope(bool on) {
        opening_fragment_envelope_=on && probe_.awakening_fragment_v1;
        probe_.compound_collision_envelope=ProbeCompoundCollisionEnvelope{};
        sync_array_envelope();
    }
    // One step of a ground-traction turn on the spot. Yaw only, at most 5 deg per call,
    // under the same power and hardware gates as the drive. Contact is the caller's.
    bool turn_opening_ground(double delta_degrees) {
        if (!std::isfinite(delta_degrees) || std::abs(delta_degrees)>5.0 || !set_opening_ground_velocity(0)) return false;
        if (delta_degrees!=0 && (!probe_.propulsion_operational || !probe_.computation_operational ||
            !probe_.sensors_operational || probe_.is_overheated || probe_.stored_energy_j<=0 ||
            probe_.power_allocated_computation_w<25 || probe_.power_allocated_sensors_w<50 || planetary_body_)) return false;
        probe_.attitude_degrees.yaw=normalize_degrees(probe_.attitude_degrees.yaw+delta_degrees);
        return true;
    }
    // Flight Recovery Mk I slice 5C: dead structure cut off the opening wreck.
    bool strip_opening_mass_kg(double kg) {
        if (!probe_.awakening_fragment_v1 || !std::isfinite(kg) || !(kg>0) || probe_.mass_kg-kg<=0) return false;
        probe_.mass_kg-=kg;
        return true;
    }
    // Flight Recovery Mk I slice 5B: the guided cold-gas hop steers the wreck along
    // its planned arc. Only the opening fragment, powered and below 2 m/s; zero is
    // always accepted so the guidance can stop the probe at touchdown.
    bool set_opening_hop_velocity(Vector3d v) {
        if (!probe_.awakening_fragment_v1 || planetary_body_ ||
            !std::isfinite(v.x) || !std::isfinite(v.y) || !std::isfinite(v.z) ||
            v.x*v.x+v.y*v.y+v.z*v.z>4.0) return false;
        const bool stop=v.x==0 && v.y==0 && v.z==0;
        if (!stop && (!probe_.propulsion_operational || !probe_.computation_operational ||
            !probe_.sensors_operational || probe_.is_overheated)) return false;
        probe_.velocity_mps=v;
        return true;
    }
    bool install_awakening_collector(double peak_w) {
        // Up to kAwakeningCollectorMounts collectors share the opening bus; the
        // caller (receipt ledger) enforces the mount count, this the total rating.
        if (!probe_.awakening_fragment_v1 || !std::isfinite(peak_w) || peak_w<=0 || peak_w>kAwakeningCollectorMaxPeakW ||
            probe_.awakening_collector_peak_w+peak_w>kAwakeningCollectorMounts*kAwakeningCollectorMaxPeakW) return false;
        probe_.awakening_collector_peak_w+=peak_w;
        return true;
    }
    bool install_awakening_fan() {
        if (!probe_.awakening_fragment_v1 || probe_.awakening_fan_peak_w!=0.0) return false;
        probe_.awakening_fan_peak_w=kAwakeningFanPeakW;
        return true;
    }
    bool configure_awakening_energy() {
        if (clock_.tick()!=0 || probe_.awakening_fragment_v1 || probe_.storage_used_kg!=0 || probe_.is_scanning ||
            solar_dorsal_.area_m2!=0 || solar_ventral_.area_m2!=0) return false;
        probe_.awakening_fragment_v1=true;
        probe_.energy_generation_w=0;
        probe_.energy_capacity_j=kAwakeningBatteryCapacityJ;
        probe_.stored_energy_j=kAwakeningInitialChargeJ;
        probe_.is_energy_depleted=false;
        probe_.power_allocated_sensors_w=0;
        probe_.power_allocated_propulsion_w=0;
        probe_.power_allocated_thermal_w=0;
        probe_.power_allocated_computation_w=probe_.computation_operational?25.0:0.0;
        refresh_capability_lockouts();
        return true;
    }
    void advance_wall_ticks(std::int64_t wall_ticks) {
        if (wall_ticks < 0) {
            throw std::invalid_argument("wall_ticks must be non-negative");
        }
        clock_.advance_by(wall_ticks);
        const double seconds = ticks_to_seconds(wall_ticks);
        integrate_gravity(seconds);
        integrate_probe(seconds);
        // After the probe has moved, so the arrays aim from where it actually is, and before the energy
        // balance, so the watts spent this step are the watts the arrays are making this step.
        integrate_solar_tracking(seconds);
        integrate_scan(seconds);
        integrate_energy_balance(seconds);
        integrate_thermal_load(seconds);
        integrate_overheat_response();
        refresh_capability_lockouts();
        events_.push_back({clock_.tick(), DomainEventType::SimulationAdvanced, "fixed step"});
    }

    [[nodiscard]] std::vector<DomainEvent> drain_events() {
        auto out = std::move(events_);
        events_.clear();
        return out;
    }

    void set_velocity_mps(Vector3d velocity) {
        require_finite_vector(velocity, "velocity");
        if (!probe_.can_thrust) {
            throw std::runtime_error("propulsion unavailable");
        }
        probe_.velocity_mps = velocity;
        events_.push_back({clock_.tick(), DomainEventType::ManeuverStarted, "velocity command accepted"});
    }

    void adjust_attitude_degrees(EulerAttitudeDegrees delta) {
        require_finite_attitude(delta);
        if (!probe_.can_thrust) {
            throw std::runtime_error("propulsion unavailable");
        }

        probe_.attitude_degrees.yaw =
            normalize_degrees(probe_.attitude_degrees.yaw + delta.yaw);
        probe_.attitude_degrees.pitch =
            normalize_degrees(probe_.attitude_degrees.pitch + delta.pitch);
        probe_.attitude_degrees.roll =
            normalize_degrees(probe_.attitude_degrees.roll + delta.roll);
        events_.push_back({
            clock_.tick(),
            DomainEventType::AttitudeChanged,
            "attitude trim accepted"
        });
    }

    void adjust_local_velocity_mps(Vector3d local_delta_velocity) {
        require_finite_vector(local_delta_velocity, "local velocity trim");
        if (!probe_.can_thrust) {
            throw std::runtime_error("propulsion unavailable");
        }

        const Vector3d world_delta = rotate_local_to_world(
            local_delta_velocity,
            probe_.attitude_degrees);
        probe_.velocity_mps.x += world_delta.x;
        probe_.velocity_mps.y += world_delta.y;
        probe_.velocity_mps.z += world_delta.z;
        events_.push_back({
            clock_.tick(),
            DomainEventType::ManeuverStarted,
            "probe-relative velocity trim accepted"
        });
    }

    void start_scan(const std::string& target_id, double duration_s) {
        if (target_id.empty()) {
            throw std::invalid_argument("target_id must not be empty");
        }
        if (!(duration_s > 0.0)) {
            throw std::invalid_argument("duration_s must be positive");
        }
        if (!probe_.can_scan) {
            throw std::runtime_error("scanning unavailable");
        }
        if (probe_.is_scanning) {
            throw std::runtime_error("scan already in progress");
        }

        probe_.is_scanning = true;
        probe_.active_scan_target_id = target_id;
        probe_.scan_remaining_s = duration_s;
        events_.push_back({clock_.tick(), DomainEventType::ScanStarted, "scan started: " + target_id});
    }

    void cancel_scan() {
        if (!probe_.is_scanning) {
            throw std::runtime_error("no scan in progress");
        }

        const std::string cancelled_target = probe_.active_scan_target_id;
        probe_.is_scanning = false;
        probe_.active_scan_target_id.clear();
        probe_.scan_remaining_s = 0.0;
        events_.push_back({clock_.tick(), DomainEventType::ScanCancelled, "scan cancelled: " + cancelled_target});
    }

    void allocate_power(PowerSubsystem subsystem, double watts) {
        if (probe_.awakening_fragment_v1 && watts>0.0 && (subsystem==PowerSubsystem::Propulsion || probe_.stored_energy_j<=0.0)) throw std::runtime_error("opening circuit unavailable");
        if (watts < 0.0) {
            throw std::invalid_argument("watts must be non-negative");
        }
        if (watts > 0.0 && !subsystem_operational(subsystem)) {
            throw std::runtime_error(subsystem_name(subsystem) + " subsystem unavailable");
        }

        double sensors = probe_.power_allocated_sensors_w;
        double propulsion = probe_.power_allocated_propulsion_w;
        double computation = probe_.power_allocated_computation_w;
        double thermal = probe_.power_allocated_thermal_w;

        switch (subsystem) {
            case PowerSubsystem::Sensors:
                sensors = watts;
                break;
            case PowerSubsystem::Propulsion:
                propulsion = watts;
                break;
            case PowerSubsystem::Computation:
                computation = watts;
                break;
            case PowerSubsystem::Thermal:
                thermal = watts;
                break;
        }

        const double requested_total = sensors + propulsion + computation + thermal;
        if (requested_total > probe_.power_capacity_w) {
            throw std::runtime_error("power allocation exceeds capacity");
        }

        probe_.power_allocated_sensors_w = sensors;
        probe_.power_allocated_propulsion_w = propulsion;
        probe_.power_allocated_computation_w = computation;
        probe_.power_allocated_thermal_w = thermal;

        events_.push_back({clock_.tick(), DomainEventType::PowerAllocationChanged,
                            subsystem_name(subsystem) + " allocation set to " + std::to_string(watts) + " W"});
    }

    void set_subsystem_operational(PowerSubsystem subsystem, bool operational) {
        bool& current = subsystem_operational_ref(subsystem);
        if (current == operational) {
            return;
        }

        current = operational;
        if (!operational) {
            subsystem_allocation_ref(subsystem) = 0.0;
        }
        refresh_capability_lockouts();
        events_.push_back({clock_.tick(), DomainEventType::SubsystemOperationalStateChanged,
                            subsystem_name(subsystem) + (operational ? " restored" : " failed")});
    }

    void set_energy_generation_w(double watts) {
        if (watts < 0.0) {
            throw std::invalid_argument("watts must be non-negative");
        }
        if (probe_.awakening_fragment_v1 && watts!=0.0) throw std::runtime_error("opening has no baseline generator");
        probe_.energy_generation_w = watts;
    }

    void set_passive_cooling_w_per_k(double watts_per_k) {
        if (watts_per_k < 0.0) {
            throw std::invalid_argument("watts_per_k must be non-negative");
        }
        probe_.passive_cooling_w_per_k = watts_per_k;
    }

    void set_max_operating_temperature_k(double kelvin) {
        if (!(kelvin > 0.0)) {
            throw std::invalid_argument("kelvin must be positive");
        }
        probe_.max_operating_temperature_k = kelvin;
    }

    // Slice 9 foundation: an optional registered planetary body the probe's
    // own gravity/surface-contact integration reacts to. Registering a body
    // is the sole way gravity or planetary surface contact affect the probe
    // -- with none registered (the default, and every existing deep-space
    // scenario), integrate_gravity() is a no-op and advance_wall_ticks()
    // behaves exactly as before this field existed.
    void set_planetary_body(SphericalPlanetaryBody body) {
        if (body.body_id.empty()) {
            throw std::invalid_argument("planetary body id must not be empty");
        }
        if (!(body.radius_m > 0.0) || !std::isfinite(body.radius_m)) {
            throw std::invalid_argument("planetary body radius must be finite and positive");
        }
        require_finite_vector(body.center_m, "planetary body center");
        require_finite_vector(body.velocity_mps, "planetary body velocity");
        if (!std::isfinite(body.gravitational_parameter_m3_s2) ||
            body.gravitational_parameter_m3_s2 < 0.0) {
            throw std::invalid_argument(
                "planetary body gravitational_parameter_m3_s2 must be finite and non-negative");
        }
        planetary_body_ = std::move(body);
    }

    void clear_planetary_body() noexcept { planetary_body_.reset(); }

    [[nodiscard]] const std::optional<SphericalPlanetaryBody>& planetary_body() const noexcept {
        return planetary_body_;
    }

    // Contact detection lives in the engine-independent ProbeRuntime, while
    // this method is the sole mutation boundary for applying the resulting
    // physical resolution to authoritative probe state. Unreal may visualize
    // the same envelopes, but it does not author the mechanical outcome.
    void resolve_contact(
        const std::string& body_id,
        Vector3d resolved_position_m,
        Vector3d contact_point_m,
        Vector3d surface_normal,
        Vector3d relative_velocity_mps,
        double normal_speed_mps,
        Vector3d resolved_velocity_mps) {
        if (body_id.empty()) {
            throw std::invalid_argument("contact body_id must not be empty");
        }
        require_finite_vector(resolved_position_m, "resolved contact position");
        require_finite_vector(contact_point_m, "contact point");
        require_finite_vector(surface_normal, "contact surface normal");
        require_finite_vector(relative_velocity_mps, "contact relative velocity");
        require_finite_vector(resolved_velocity_mps, "resolved contact velocity");
        if (!std::isfinite(normal_speed_mps) || normal_speed_mps < 0.0) {
            throw std::invalid_argument("contact normal speed must be finite and non-negative");
        }

        probe_.position_m = resolved_position_m;
        probe_.velocity_mps = resolved_velocity_mps;
        probe_.has_contact_history = true;
        probe_.last_contact_body_id = body_id;
        probe_.last_contact_point_m = contact_point_m;
        probe_.last_contact_surface_normal = surface_normal;
        probe_.last_contact_relative_velocity_mps = relative_velocity_mps;
        probe_.last_contact_normal_speed_mps = normal_speed_mps;
        probe_.last_contact_tick = clock_.tick();
        events_.push_back({
            clock_.tick(),
            DomainEventType::Contact,
            "contact: " + body_id + " normal speed " + std::to_string(normal_speed_mps) + " m/s"
        });
    }

    // Mining and any future sample-collection mechanics must route extracted
    // mass through this authoritative mutator rather than accumulating it in
    // an adapter/engine-side counter: storage_used_kg is read directly by the
    // Unreal systems-panel HUD (see ProbeSimulationAdapter.cpp's telemetry
    // conversion), so simulation-owned state is the only place that can move
    // it without creating a truth split between what the HUD reports and
    // what was actually mined.
    void add_stored_material_kg(double kilograms, std::string material_id = "raw_regolith") {
        if (!std::isfinite(kilograms) || kilograms < 0.0) {
            throw std::invalid_argument("stored material delta must be finite and non-negative");
        }
        if (material_id.empty()) {
            throw std::invalid_argument("stored material id must not be empty");
        }
        const double updated_kg = probe_.storage_used_kg + kilograms;
        if (updated_kg > probe_.storage_capacity_kg + 1e-6) {
            throw std::runtime_error("stored material would exceed storage capacity");
        }
        probe_.storage_used_kg = updated_kg;
        if (kilograms > 0.0) {
            probe_.material_inventory_kg[material_id] += kilograms;
        }
        events_.push_back({clock_.tick(), DomainEventType::MaterialStored,
                            "stored material increased by " + std::to_string(kilograms) + " kg " +
                            material_id});
    }

    // Depletes the per-material breakdown deterministically in ascending
    // material_id order rather than proportionally, so a caller that does not
    // (yet) know which material a consumer such as Fix_It repair should draw
    // from gets a reproducible, testable result instead of floating-point
    // drift from repeated proportional scaling. Returns exactly which
    // material_id(s) were depleted and how many kilograms came from each, so
    // callers such as Fix_It can report which stored material a repair
    // actually drew from instead of only the aggregate kilogram figure.
    void extend_energy_capacity_j(double j) {
        if (!std::isfinite(j) || j<=0 || !std::isfinite(probe_.energy_capacity_j+j) || probe_.energy_capacity_j+j<=probe_.energy_capacity_j)
            throw std::invalid_argument("invalid energy capacity increment");
        probe_.energy_capacity_j+=j; // empty module: never credit stored energy.
    }
    void extend_storage_capacity_kg(double kg) {
        if (!std::isfinite(kg) || kg<=0 || !std::isfinite(probe_.storage_capacity_kg+kg)) throw std::invalid_argument("invalid capacity increment");
        probe_.storage_capacity_kg+=kg;
    }
    using MaterialEligibility = std::function<bool(const std::string&)>;
    [[nodiscard]] double eligible_material_kg(MaterialEligibility eligible = nullptr) const {
        if (!eligible) return probe_.storage_used_kg;
        double total = 0;
        for (const auto& [id,kg] : probe_.material_inventory_kg)
            if (eligible(id)) total += kg;
        return total;
    }
    std::map<std::string, double> consume_stored_material_kg(double kilograms, MaterialEligibility eligible = nullptr) {
        if (!std::isfinite(kilograms) || kilograms < 0.0) {
            throw std::invalid_argument("material consumption must be finite and non-negative");
        }
        if (kilograms > eligible_material_kg(eligible) + 1e-9) {
            throw std::runtime_error("insufficient stored material");
        }
        probe_.storage_used_kg = std::max(0.0, probe_.storage_used_kg - kilograms);
        double remaining_to_deplete = kilograms;
        std::map<std::string, double> depleted_kg;
        for (auto it = probe_.material_inventory_kg.begin();
             it != probe_.material_inventory_kg.end() && remaining_to_deplete > 1e-9;) {
            if (eligible && !eligible(it->first)) { ++it; continue; }
            const double taken = std::min(it->second, remaining_to_deplete);
            if (taken > 0.0) {
                depleted_kg[it->first] += taken;
            }
            it->second -= taken;
            remaining_to_deplete -= taken;
            if (it->second <= 1e-9) {
                it = probe_.material_inventory_kg.erase(it);
            } else {
                ++it;
            }
        }
        events_.push_back({clock_.tick(), DomainEventType::MaterialConsumed,
                            "stored material consumed by " + std::to_string(kilograms) + " kg"});
        return depleted_kg;
    }

    // Named-material atomic consumption boundary (Slice 12 remainder,
    // issue #274): unlike the generic overload above, this never substitutes
    // a different material to make up a shortfall. It reuses
    // plan_material_consumption() -- the same read-only planning primitive a
    // caller can use to check eligibility first -- as the sole pre-mutation
    // gate, so an absent, insufficient, or otherwise-invalid material_id
    // fails closed with no mutation at all rather than partially depleting
    // storage or falling back to a different material_id. A caller that
    // knows exactly which material a use requires (as opposed to Fix_It's
    // still-generic repair draw, which intentionally keeps using the
    // overload above until a component/material selection policy exists)
    // should consume through this boundary instead.
    std::map<std::string, double> consume_stored_material_kg(
            const std::string& material_id, double kilograms) {
        const auto plan = plan_material_consumption(probe_.material_inventory_kg, material_id, kilograms);
        if (!plan.can_consume) {
            throw std::runtime_error("insufficient stored material: " + material_id);
        }
        probe_.storage_used_kg = std::max(0.0, probe_.storage_used_kg - kilograms);
        if (plan.remaining_kg <= 1e-9) {
            probe_.material_inventory_kg.erase(material_id);
        } else {
            probe_.material_inventory_kg[material_id] = plan.remaining_kg;
        }
        events_.push_back({clock_.tick(), DomainEventType::MaterialConsumed,
                            "stored material consumed by " + std::to_string(kilograms) + " kg " +
                            material_id});
        return {{material_id, kilograms}};
    }

    // Read-only per-material breakdown of storage_used_kg. See
    // ProbeStateSnapshot::material_inventory_kg for the invariant this keeps.
    [[nodiscard]] const std::map<std::string, double>& material_inventory_kg() const noexcept {
        return probe_.material_inventory_kg;
    }

    // Engine-independent passive-observation boundary for Slice 11. The
    // observing instrument supplies confidence/resolution; Core records that
    // evidence without inventing precision from elapsed time. A later sensor
    // or Unreal presentation layer may call this boundary when it has a real
    // passive-observation trigger.
    void record_passive_observation(
            const std::string& target_id,
            double duration_s,
            double confidence_gain,
            double instrument_resolution) {
        if (target_id.empty()) {
            throw std::invalid_argument("target_id must not be empty");
        }
        auto entry = probe_.target_knowledge.find(target_id);
        if (entry == probe_.target_knowledge.end()) {
            entry = probe_.target_knowledge
                        .emplace(target_id, make_unknown_target_knowledge(target_id))
                        .first;
        }
        apply_observation(
            entry->second,
            {ObservationMode::Passive, duration_s, confidence_gain, instrument_resolution, ""});
    }

    // Read-only per-target science knowledge accumulated by
    // observe_active_scan_progress(). See ProbeStateSnapshot::target_knowledge.
    [[nodiscard]] const std::map<std::string, TargetKnowledgeState>& target_knowledge() const noexcept {
        return probe_.target_knowledge;
    }

    // Fails closed to std::nullopt for a target never observed, rather than
    // fabricating an Unknown-level reading, matching this codebase's other
    // registered-id lookups (e.g. selected_target_status()).
    [[nodiscard]] std::optional<TargetKnowledgeState> target_knowledge_state(
            const std::string& target_id) const {
        const auto entry = probe_.target_knowledge.find(target_id);
        if (entry == probe_.target_knowledge.end()) {
            return std::nullopt;
        }
        return entry->second;
    }

    // Sole authoritative mutation point for revealing a target's composition
    // classification. This never runs on its own timer inside
    // observe_active_scan_progress() -- that method (see its own comment)
    // deliberately never fabricates a classification from elapsed time
    // alone. A caller that actually knows the scanned id's ground-truth
    // material (e.g. ProbeRuntime, which owns the registered static body
    // list) calls this once it judges the accumulated scan confidence
    // sufficient. Fails closed (no mutation) for a target never observed or
    // an empty material_id, so a plain reference body with no known
    // composition can never be spuriously "characterized".
    void set_target_classification(const std::string& target_id, const std::string& material_id) {
        if (material_id.empty()) {
            return;
        }
        const auto entry = probe_.target_knowledge.find(target_id);
        if (entry == probe_.target_knowledge.end()) {
            return;
        }
        entry->second.classification = material_id;
        entry->second.level = KnowledgeLevel::Characterized;
    }

    // In orbit the sun does not set (docs/FREE_FLIGHT_MK1.md). Never part of a save.
    void set_above_night(bool above) noexcept {above_night_=above;}
    [[nodiscard]] bool above_night() const noexcept {return above_night_;}
    // The fans of the stern, while it is latched on (docs/WHOLE_AGAIN_MK1.md). Never part of a save either.
    void set_stern_fan_w(double peak) noexcept {stern_fan_w_=peak;}
    [[nodiscard]] double stern_fan_w() const noexcept {return stern_fan_w_;}
    [[nodiscard]] double awakening_light_w_m2() const noexcept {return awakening_irradiance_w_m2(clock_.tick(),above_night_);}
    // Charge from another probe's battery. What is over the top is not taken.
    void add_stored_energy_j(double joules) {
        if (!std::isfinite(joules) || joules < 0.0) {
            throw std::invalid_argument("added energy must be finite and non-negative");
        }
        const double before = probe_.stored_energy_j;
        probe_.stored_energy_j = std::min(probe_.energy_capacity_j, before + joules);
        if (before <= 0.0 && probe_.stored_energy_j > 0.0) {
            probe_.is_energy_depleted = false;
            refresh_capability_lockouts();
            events_.push_back({clock_.tick(), DomainEventType::EnergyRestored,
                                "stored energy restored by another probe"});
        }
    }
    void consume_stored_energy_j(double joules) {
        if (!std::isfinite(joules) || joules < 0.0) {
            throw std::invalid_argument("energy consumption must be finite and non-negative");
        }
        if (joules > probe_.stored_energy_j + 1e-6) {
            throw std::runtime_error("insufficient stored energy");
        }
        const double before = probe_.stored_energy_j;
        probe_.stored_energy_j = std::max(0.0, probe_.stored_energy_j - joules);
        if (before > 0.0 && probe_.stored_energy_j <= 0.0) {
            probe_.is_energy_depleted = true;
            shed_opening_loads();
            refresh_capability_lockouts();
            events_.push_back({clock_.tick(), DomainEventType::EnergyDepleted,
                                "stored energy depleted by direct consumption"});
        }
        events_.push_back({clock_.tick(), DomainEventType::EnergyConsumed,
                            "stored energy consumed by " + std::to_string(joules) + " J"});
    }

    [[nodiscard]] double total_power_allocated_w() const noexcept {
        return probe_.power_allocated_sensors_w + probe_.power_allocated_propulsion_w +
               probe_.power_allocated_computation_w + probe_.power_allocated_thermal_w;
    }

    // --- Deployable solar arrays -------------------------------------------------------------
    //
    // Authoritative state lives HERE, not in the renderer. Godot reads these angles and applies them;
    // it never computes a tracking angle of its own, or the two would disagree the moment damage,
    // occlusion or a jammed motor entered the picture.
    //
    // Two arrays, because they are independently replaceable hardware with their own motors. Inert by
    // default -- no area, not deployed, no star -- so a bare core keeps its exact generation-free
    // baseline and every existing timing test is untouched. Fitting panels is something a scenario does.

    void fit_solar_arrays(const SolarArray& dorsal, const SolarArray& ventral) noexcept {
        if (probe_.awakening_fragment_v1) return; // no unearned full arrays
        solar_dorsal_ = dorsal;
        solar_ventral_ = ventral;
        sync_array_envelope();
    }

    void set_solar_environment(const SolarEnvironment& environment) noexcept {
        solar_environment_ = environment;
    }

    [[nodiscard]] const SolarArray& solar_array_dorsal() const noexcept { return solar_dorsal_; }
    [[nodiscard]] const SolarArray& solar_array_ventral() const noexcept { return solar_ventral_; }
    [[nodiscard]] const SolarEnvironment& solar_environment() const noexcept { return solar_environment_; }
    [[nodiscard]] double solar_generation_w() const noexcept { return solar_generation_w_; }

    void sync_array_envelope() noexcept {
        // The collision samples follow the arrays. An envelope that described a fixed pose would guard
        // empty space the moment the panels turned, and let the arrays themselves clip through whatever
        // was beside the probe.
        if (opening_fragment_envelope_) {
            probe_.compound_collision_envelope.set_opening_fragment();
            return;
        }
        probe_.compound_collision_envelope.set_array_gimbals(
            solar_dorsal_.gimbal_rad, solar_ventral_.gimbal_rad);
    }

    void integrate_solar_tracking(double seconds) {
        if (seconds <= 0.0) {
            return;
        }
        solar_dorsal_ = track_sun(solar_dorsal_, solar_environment_, probe_.attitude_degrees, seconds);
        solar_ventral_ = track_sun(solar_ventral_, solar_environment_, probe_.attitude_degrees, seconds);
        // Fully qualified: the accessor of the same name below would otherwise hide the free function
        // and the call would not compile -- which is the compiler catching a genuinely confusing pair
        // of names rather than a nuisance.
        solar_generation_w_ =
            ::everward::simulation::solar_generation_w(
                solar_dorsal_, solar_environment_, probe_.attitude_degrees) +
            ::everward::simulation::solar_generation_w(
                solar_ventral_, solar_environment_, probe_.attitude_degrees);
        sync_array_envelope();
    }

    static constexpr double kOpeningGroundMaxMps=1.15;

private:
    bool opening_fragment_envelope_{false};
    static constexpr double kDegreesToRadians =
        3.141592653589793238462643383279502884 / 180.0;

    static void require_finite_vector(Vector3d value, const char* label) {
        if (!std::isfinite(value.x) || !std::isfinite(value.y) ||
            !std::isfinite(value.z)) {
            throw std::invalid_argument(std::string(label) + " must be finite");
        }
    }

    static void require_finite_attitude(EulerAttitudeDegrees value) {
        if (!std::isfinite(value.yaw) || !std::isfinite(value.pitch) ||
            !std::isfinite(value.roll)) {
            throw std::invalid_argument("attitude trim must be finite");
        }
    }

    [[nodiscard]] static double normalize_degrees(double degrees) noexcept {
        double normalized = std::fmod(degrees, 360.0);
        if (normalized >= 180.0) {
            normalized -= 360.0;
        } else if (normalized < -180.0) {
            normalized += 360.0;
        }
        return normalized;
    }

    [[nodiscard]] static Vector3d rotate_local_to_world(
        Vector3d local,
        EulerAttitudeDegrees attitude) noexcept {
        const double yaw = attitude.yaw * kDegreesToRadians;
        const double pitch = attitude.pitch * kDegreesToRadians;
        const double roll = attitude.roll * kDegreesToRadians;

        const double cy = std::cos(yaw);
        const double sy = std::sin(yaw);
        const double cp = std::cos(pitch);
        const double sp = std::sin(pitch);
        const double cr = std::cos(roll);
        const double sr = std::sin(roll);

        return {
            (cp * cy) * local.x + (sr * sp * cy - cr * sy) * local.y +
                (-(cr * sp * cy + sr * sy)) * local.z,
            (cp * sy) * local.x + (sr * sp * sy + cr * cy) * local.y +
                (cy * sr - cr * sp * sy) * local.z,
            sp * local.x + (-sr * cp) * local.y + (cr * cp) * local.z,
        };
    }

    [[nodiscard]] bool subsystem_operational(PowerSubsystem subsystem) const noexcept {
        switch (subsystem) {
            case PowerSubsystem::Sensors:
                return probe_.sensors_operational;
            case PowerSubsystem::Propulsion:
                return probe_.propulsion_operational;
            case PowerSubsystem::Computation:
                return probe_.computation_operational;
            case PowerSubsystem::Thermal:
                return probe_.thermal_operational;
        }
        return false;
    }

    bool& subsystem_operational_ref(PowerSubsystem subsystem) noexcept {
        switch (subsystem) {
            case PowerSubsystem::Sensors:
                return probe_.sensors_operational;
            case PowerSubsystem::Propulsion:
                return probe_.propulsion_operational;
            case PowerSubsystem::Computation:
                return probe_.computation_operational;
            case PowerSubsystem::Thermal:
                return probe_.thermal_operational;
        }
        return probe_.computation_operational;
    }

    double& subsystem_allocation_ref(PowerSubsystem subsystem) noexcept {
        switch (subsystem) {
            case PowerSubsystem::Sensors:
                return probe_.power_allocated_sensors_w;
            case PowerSubsystem::Propulsion:
                return probe_.power_allocated_propulsion_w;
            case PowerSubsystem::Computation:
                return probe_.power_allocated_computation_w;
            case PowerSubsystem::Thermal:
                return probe_.power_allocated_thermal_w;
        }
        return probe_.power_allocated_computation_w;
    }

    [[nodiscard]] static std::string subsystem_name(PowerSubsystem subsystem) {
        switch (subsystem) {
            case PowerSubsystem::Sensors:
                return "sensors";
            case PowerSubsystem::Propulsion:
                return "propulsion";
            case PowerSubsystem::Computation:
                return "computation";
            case PowerSubsystem::Thermal:
                return "thermal";
        }
        return "unknown";
    }

    [[nodiscard]] static double ticks_to_seconds(std::int64_t ticks) noexcept {
        return static_cast<double>(ticks) / static_cast<double>(SimulationClock::TicksPerSecond);
    }

    // Semi-implicit Euler: velocity is updated by the registered body's
    // gravitational acceleration before integrate_probe() advances position
    // by the (now gravity-affected) velocity, matching the order every other
    // per-tick integration step in this class already uses (accumulate a
    // rate, then apply it once per fixed step). With no planetary body
    // registered this is exactly a no-op, preserving every existing
    // deep-space command-driven translation test unchanged.
    void integrate_gravity(double seconds) noexcept {
        if (!planetary_body_.has_value()) {
            return;
        }
        const Vector3d accel = gravitational_acceleration(probe_.position_m, *planetary_body_);
        probe_.velocity_mps.x += accel.x * seconds;
        probe_.velocity_mps.y += accel.y * seconds;
        probe_.velocity_mps.z += accel.z * seconds;
    }

    void integrate_probe(double seconds) noexcept {
        probe_.position_m.x += probe_.velocity_mps.x * seconds;
        probe_.position_m.y += probe_.velocity_mps.y * seconds;
        probe_.position_m.z += probe_.velocity_mps.z * seconds;
    }

    void integrate_scan(double seconds) {
        if (!probe_.is_scanning || !probe_.can_scan) {
            return;
        }

        observe_active_scan_progress(seconds);

        probe_.scan_remaining_s -= seconds;
        if (probe_.scan_remaining_s <= 0.0) {
            const std::string completed_target = probe_.active_scan_target_id;
            probe_.is_scanning = false;
            probe_.active_scan_target_id.clear();
            probe_.scan_remaining_s = 0.0;
            events_.push_back({clock_.tick(), DomainEventType::ScanCompleted, "scan complete: " + completed_target});
        }
    }

    // Slice 11 foundation: the sole authoritative point that mutates
    // target_knowledge. Called every fixed tick an active scan is actually
    // progressing (guarded by integrate_scan()'s is_scanning/can_scan check
    // above), so a locked-out or cancelled scan accumulates nothing. See
    // kNominalActiveScanConfidenceTimeConstantS's comment for why elongated
    // (damage-degraded) scans still reach full confidence rather than a
    // different ceiling.
    void observe_active_scan_progress(double seconds) {
        auto entry = probe_.target_knowledge.find(probe_.active_scan_target_id);
        if (entry == probe_.target_knowledge.end()) {
            entry = probe_.target_knowledge
                        .emplace(probe_.active_scan_target_id,
                                 make_unknown_target_knowledge(probe_.active_scan_target_id))
                        .first;
        }
        ObservationEvidence evidence;
        evidence.mode = ObservationMode::ActiveScan;
        evidence.duration_s = seconds;
        evidence.confidence_gain = std::min(1.0, seconds / kNominalActiveScanConfidenceTimeConstantS);
        evidence.instrument_resolution = kNominalInstrumentResolution;
        apply_observation(entry->second, evidence);
    }

    void shed_opening_loads() {
        if (!probe_.awakening_fragment_v1) return;
        probe_.power_allocated_sensors_w=0;
        probe_.power_allocated_propulsion_w=0;
        probe_.power_allocated_computation_w=0;
        probe_.power_allocated_thermal_w=0;
        if (probe_.is_scanning) cancel_scan();
    }
    bool above_night_{};
    double stern_fan_w_{};
    void integrate_energy_balance(double seconds) {
        // Solar ADDS to whatever baseline generation a scenario fitted, rather than replacing it: a
        // probe can carry both an RTG and panels, and overwriting the field would silently delete one.
        const double net_rate_w =
            (probe_.awakening_fragment_v1?awakening_fragment_w(clock_.tick(),above_night_)+(probe_.awakening_collector_peak_w+probe_.awakening_fan_peak_w+stern_fan_w_)*awakening_light_w_m2()/1000.0:probe_.energy_generation_w+solar_generation_w_) - total_power_allocated_w();
        if (net_rate_w == 0.0 || seconds <= 0.0) {
            return;
        }

        const double previous_energy_j = probe_.stored_energy_j;
        double updated_energy_j = previous_energy_j + net_rate_w * seconds;
        if (updated_energy_j < 0.0) {
            updated_energy_j = 0.0;
        } else if (updated_energy_j > probe_.energy_capacity_j) {
            updated_energy_j = probe_.energy_capacity_j;
        }
        probe_.stored_energy_j = updated_energy_j;

        if (previous_energy_j > 0.0 && updated_energy_j <= 0.0) {
            probe_.is_energy_depleted = true;
            shed_opening_loads();
            events_.push_back({clock_.tick(), DomainEventType::EnergyDepleted,
                                "stored energy depleted by allocated power draw"});
        } else if (previous_energy_j <= 0.0 && updated_energy_j > 0.0) {
            probe_.is_energy_depleted = false;
            events_.push_back({clock_.tick(), DomainEventType::EnergyRestored,
                                "stored energy restored above zero by passive generation"});
        }
    }

    void integrate_thermal_load(double seconds) noexcept {
        if (seconds <= 0.0) {
            return;
        }

        const double heating_w = total_power_allocated_w();
        const double cooling_w_per_k = probe_.passive_cooling_w_per_k;

        if (cooling_w_per_k <= 0.0) {
            if (heating_w > 0.0) {
                probe_.temperature_k += (heating_w * seconds) / probe_.thermal_capacity_j_per_k;
            }
            return;
        }

        const double decay_rate_per_s = cooling_w_per_k / probe_.thermal_capacity_j_per_k;
        const double equilibrium_k = probe_.ambient_temperature_k + heating_w / cooling_w_per_k;
        const double delta_from_equilibrium_k = probe_.temperature_k - equilibrium_k;
        probe_.temperature_k = equilibrium_k + delta_from_equilibrium_k * std::exp(-decay_rate_per_s * seconds);
    }

    void integrate_overheat_response() {
        const bool exceeds_limit = probe_.temperature_k >= probe_.max_operating_temperature_k;

        if (exceeds_limit && !probe_.is_overheated) {
            probe_.is_overheated = true;
            events_.push_back({clock_.tick(), DomainEventType::OverheatStarted,
                                "temperature_k reached max_operating_temperature_k"});
        } else if (!exceeds_limit && probe_.is_overheated) {
            probe_.is_overheated = false;
            events_.push_back({clock_.tick(), DomainEventType::OverheatEnded,
                                "temperature_k dropped below max_operating_temperature_k"});
        }
    }

    void refresh_capability_lockouts() noexcept {
        const bool probe_locked_out = probe_.is_overheated || probe_.is_energy_depleted;
        probe_.can_scan = !probe_locked_out && probe_.sensors_operational;
        probe_.can_thrust = !probe_locked_out && probe_.propulsion_operational && !probe_.awakening_fragment_v1;
    }

    SimulationClock clock_{};
    ProbeStateSnapshot probe_{};
    SolarArray solar_dorsal_{};
    SolarArray solar_ventral_{};
    SolarEnvironment solar_environment_{};
    double solar_generation_w_{0.0};
    std::vector<DomainEvent> events_{};
    std::optional<SphericalPlanetaryBody> planetary_body_{};
};

} // namespace everward::simulation
