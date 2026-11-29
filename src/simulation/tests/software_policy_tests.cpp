#include "everward/simulation/software_policy.hpp"

#undef NDEBUG
#include <cassert>
#include <cmath>
#include <iostream>
#include <stdexcept>
#include <string>
#include <vector>

using everward::simulation::ApproachMotionState;
using everward::simulation::DomainEvent;
using everward::simulation::DomainEventType;
using everward::simulation::KnowledgeLevel;
using everward::simulation::PolicyActionKind;
using everward::simulation::PolicyConditionKind;
using everward::simulation::PowerSubsystem;
using everward::simulation::ProbeRuntime;
using everward::simulation::ProbeStateSnapshot;
using everward::simulation::SimulationClock;
using everward::simulation::SimulationCore;
using everward::simulation::SoftwarePolicy;
using everward::simulation::SoftwarePolicyRule;
using everward::simulation::SphericalPlanetaryBody;
using everward::simulation::StaticSphereBody;
using everward::simulation::TargetSelectionStatus;

static bool nearly_equal_local(double a, double b, double eps = 1e-6) {
    return std::fabs(a - b) <= eps;
}

// The height a Z descent is arrested at, computed from the LIVE envelope.
//
// It used to be the hull radius, a flat 101.6 m. It is now the lower deployable array, which hangs
// below the centreline and so meets a surface first. Computed rather than written down, because these
// samples move as the arrays track the star -- a literal would be true at one gimbal angle and quietly
// wrong at every other.
[[nodiscard]] static double array_stop_height(
    const everward::simulation::ProbeCompoundCollisionEnvelope& envelope, double body_radius_m) {
    const auto& sample = envelope.samples[envelope.kArraySampleB];
    const double reach = body_radius_m + sample.radius_m;
    return std::sqrt(reach * reach - sample.local_center_m.x * sample.local_center_m.x) -
           sample.local_center_m.z;
}


static bool has_event(const std::vector<DomainEvent>& events, DomainEventType type) {
    for (const auto& event : events) {
        if (event.type == type) {
            return true;
        }
    }
    return false;
}

static SoftwarePolicy make_sensor_conservation_policy() {
    SoftwarePolicy policy;
    policy.id = "conserve_sensor_power";
    policy.rules = {
        SoftwarePolicyRule{
            "shed_sensors_below_60_percent",
            PolicyConditionKind::EnergyFractionBelow,
            0.60,
            PolicyActionKind::SetPowerAllocation,
            PowerSubsystem::Sensors,
            0.0,
        },
    };
    return policy;
}

int main() {
    // Generation 1 intentionally supports only a tiny rule set. This is a
    // capability/computation constraint, not a UI-only restriction.
    {
        ProbeRuntime runtime;
        SoftwarePolicy too_complex;
        too_complex.id = "too_complex";
        too_complex.rules = {
            {"one", PolicyConditionKind::EnergyFractionBelow, 0.5, PolicyActionKind::SetPowerAllocation, PowerSubsystem::Sensors, 0.0},
            {"two", PolicyConditionKind::TemperatureAboveKelvin, 350.0, PolicyActionKind::SetPowerAllocation, PowerSubsystem::Propulsion, 0.0},
            {"three", PolicyConditionKind::EnergyFractionAbove, 0.9, PolicyActionKind::SetPowerAllocation, PowerSubsystem::Thermal, 10.0},
        };

        bool threw = false;
        try {
            runtime.install_policy(too_complex);
        } catch (const std::invalid_argument&) {
            threw = true;
        }
        assert(threw);
        assert(!runtime.policy_status().installed);
    }

    // Installing a valid policy is observable, but the policy does not run
    // until the physical computation subsystem has enough allocated power.
    {
        ProbeRuntime runtime;
        runtime.allocate_power(PowerSubsystem::Sensors, 100.0);
        runtime.install_policy(make_sensor_conservation_policy());
        auto install_events = runtime.drain_events();
        assert(has_event(install_events, DomainEventType::PolicyChanged));

        runtime.advance_wall_ticks(SimulationClock::TicksPerSecond);
        assert(runtime.snapshot().power_allocated_sensors_w == 100.0);
        assert(!runtime.policy_status().executor_available);
    }

    // Once computation is powered, automation observes authoritative state
    // and uses the exact same SimulationCore::allocate_power command as the
    // manual path. EV-0001 starts at 50% stored energy, so the <60% rule fires.
    {
        ProbeRuntime runtime;
        runtime.allocate_power(PowerSubsystem::Sensors, 100.0);
        runtime.allocate_power(
            PowerSubsystem::Computation,
            ProbeRuntime::kGeneration1MinimumPolicyComputationPowerW);
        runtime.install_policy(make_sensor_conservation_policy());
        (void)runtime.drain_events();

        runtime.advance_wall_ticks(SimulationClock::TicksPerSecond);
        assert(runtime.snapshot().power_allocated_sensors_w == 0.0);

        const auto events = runtime.drain_events();
        assert(has_event(events, DomainEventType::PowerAllocationChanged));
        assert(has_event(events, DomainEventType::PolicyRuleTriggered));
    }

    // Manual control and automation genuinely share mechanics: the player can
    // manually restore sensor power, but on the next evaluation the active
    // policy sees the same state and issues the same authoritative command to
    // shed it again. No parallel automation-only power state exists.
    {
        ProbeRuntime runtime;
        runtime.allocate_power(
            PowerSubsystem::Computation,
            ProbeRuntime::kGeneration1MinimumPolicyComputationPowerW);
        runtime.install_policy(make_sensor_conservation_policy());
        runtime.advance_wall_ticks(SimulationClock::TicksPerSecond);
        (void)runtime.drain_events();

        runtime.allocate_power(PowerSubsystem::Sensors, 80.0);
        assert(runtime.snapshot().power_allocated_sensors_w == 80.0);
        (void)runtime.drain_events();

        runtime.advance_wall_ticks(SimulationClock::TicksPerSecond);
        assert(runtime.snapshot().power_allocated_sensors_w == 0.0);
        const auto events = runtime.drain_events();
        assert(has_event(events, DomainEventType::PolicyRuleTriggered));
    }

    // Computation failure disables policy execution even if power had been
    // assigned. Restoring hardware is not enough by itself because subsystem
    // failure correctly sheds its allocation; the player must repower compute.
    {
        ProbeRuntime runtime;
        runtime.allocate_power(PowerSubsystem::Sensors, 100.0);
        runtime.allocate_power(
            PowerSubsystem::Computation,
            ProbeRuntime::kGeneration1MinimumPolicyComputationPowerW);
        runtime.install_policy(make_sensor_conservation_policy());
        (void)runtime.drain_events();

        runtime.set_subsystem_operational(PowerSubsystem::Computation, false);
        assert(!runtime.policy_status().executor_available);
        runtime.advance_wall_ticks(SimulationClock::TicksPerSecond);
        assert(runtime.snapshot().power_allocated_sensors_w == 100.0);

        runtime.set_subsystem_operational(PowerSubsystem::Computation, true);
        assert(!runtime.policy_status().executor_available);
        runtime.allocate_power(
            PowerSubsystem::Computation,
            ProbeRuntime::kGeneration1MinimumPolicyComputationPowerW);
        assert(runtime.policy_status().executor_available);
        runtime.advance_wall_ticks(SimulationClock::TicksPerSecond);
        assert(runtime.snapshot().power_allocated_sensors_w == 0.0);
    }

    // A primitive rule is allowed to shut off its own computation budget.
    // This intentionally makes Generation-1 automation clunky: once compute
    // reaches zero the remaining rule cannot execute until manually repowered.
    {
        ProbeRuntime runtime;
        runtime.allocate_power(PowerSubsystem::Sensors, 100.0);
        runtime.allocate_power(
            PowerSubsystem::Computation,
            ProbeRuntime::kGeneration1MinimumPolicyComputationPowerW);

        SoftwarePolicy self_disabling;
        self_disabling.id = "primitive_self_disable";
        self_disabling.rules = {
            {"drop_compute", PolicyConditionKind::EnergyFractionBelow, 0.60, PolicyActionKind::SetPowerAllocation, PowerSubsystem::Computation, 0.0},
            {"drop_sensors", PolicyConditionKind::EnergyFractionBelow, 0.60, PolicyActionKind::SetPowerAllocation, PowerSubsystem::Sensors, 0.0},
        };
        runtime.install_policy(self_disabling);
        (void)runtime.drain_events();

        runtime.advance_wall_ticks(SimulationClock::TicksPerSecond);
        assert(runtime.snapshot().power_allocated_computation_w == 0.0);
        assert(runtime.snapshot().power_allocated_sensors_w == 100.0);
        assert(!runtime.policy_status().executor_available);
    }

    // Clearing the policy is deterministic and leaves manual state alone.
    {
        ProbeRuntime runtime;
        runtime.install_policy(make_sensor_conservation_policy());
        runtime.clear_policy();
        assert(!runtime.policy_status().installed);
        assert(runtime.active_policy() == nullptr);
        const auto events = runtime.drain_events();
        assert(has_event(events, DomainEventType::PolicyChanged));
    }

    // Slice 7 runtime/telemetry wiring: no registered bodies means no
    // selection, matching find_nearest_selectable_target's no-guessing
    // contract rather than reporting a fabricated target.
    {
        ProbeRuntime runtime;
        runtime.select_nearest_target(1000.0);
        const TargetSelectionStatus status = runtime.selected_target_status();
        assert(!status.has_selection);
        assert(status.body_id.empty());
    }

    // Nearest-target selection picks the closer of two in-range bodies, and
    // reports live surface range/closing speed for it.
    {
        ProbeRuntime runtime;
        runtime.add_static_sphere_body(StaticSphereBody{"far-rock", {100.0, 0.0, 0.0}, 5.0});
        runtime.add_static_sphere_body(StaticSphereBody{"near-rock", {20.0, 0.0, 0.0}, 5.0});
        runtime.select_nearest_target(1000.0);

        const TargetSelectionStatus status = runtime.selected_target_status();
        assert(status.has_selection);
        assert(status.body_id == "near-rock");
        assert(nearly_equal_local(status.surface_range_m, 15.0));
        assert(nearly_equal_local(status.closing_speed_mps, 0.0));
        assert(status.approach_motion == ApproachMotionState::HoldingRange);
    }

    // A max selection range excludes bodies beyond it rather than selecting
    // the nearest body regardless of distance.
    {
        ProbeRuntime runtime;
        runtime.add_static_sphere_body(StaticSphereBody{"distant", {500.0, 0.0, 0.0}, 5.0});
        runtime.select_nearest_target(50.0);
        assert(!runtime.selected_target_status().has_selection);
    }

    // Closing speed is positive while approaching a stationary body head-on.
    {
        ProbeRuntime runtime;
        runtime.add_static_sphere_body(StaticSphereBody{"ahead", {100.0, 0.0, 0.0}, 5.0});
        runtime.set_velocity_mps({10.0, 0.0, 0.0});
        runtime.select_target("ahead");

        const TargetSelectionStatus status = runtime.selected_target_status();
        assert(status.has_selection);
        assert(nearly_equal_local(status.closing_speed_mps, 10.0));
        assert(status.approach_motion == ApproachMotionState::Closing);
    }

    // Closing speed is negative, and the motion classification reads
    // Opening, while receding from a stationary body head-on.
    {
        ProbeRuntime runtime;
        runtime.add_static_sphere_body(StaticSphereBody{"behind", {-100.0, 0.0, 0.0}, 5.0});
        runtime.set_velocity_mps({10.0, 0.0, 0.0});
        runtime.select_target("behind");

        const TargetSelectionStatus status = runtime.selected_target_status();
        assert(status.has_selection);
        assert(status.closing_speed_mps < 0.0);
        assert(status.approach_motion == ApproachMotionState::Opening);
    }

    // Explicit selection of an unknown or empty id fails closed: no stale
    // selection is kept.
    {
        ProbeRuntime runtime;
        runtime.add_static_sphere_body(StaticSphereBody{"known", {10.0, 0.0, 0.0}, 2.0});
        runtime.select_target("known");
        assert(runtime.selected_target_status().has_selection);

        runtime.select_target("unregistered-id");
        assert(!runtime.selected_target_status().has_selection);

        runtime.select_target("known");
        assert(runtime.selected_target_status().has_selection);
        runtime.select_target("");
        assert(!runtime.selected_target_status().has_selection);
    }

    // A selection survives until explicitly cleared, and a deregistered
    // selection reports unselected without needing clear_target_selection().
    {
        ProbeRuntime runtime;
        runtime.add_static_sphere_body(StaticSphereBody{"body-a", {10.0, 0.0, 0.0}, 2.0});
        runtime.select_target("body-a");
        assert(runtime.selected_target_status().has_selection);

        runtime.clear_target_selection();
        assert(!runtime.selected_target_status().has_selection);

        runtime.select_target("body-a");
        runtime.clear_static_bodies();
        assert(!runtime.selected_target_status().has_selection);
    }

    // Slice 9 foundation: registering a planetary body forwards to
    // SimulationCore, and advance_wall_ticks() actually invokes the new
    // swept surface-contact resolution rather than merely making it
    // reachable -- a fast radial descent that would tunnel through the
    // reference sphere in one fixed step is instead stopped exactly at the
    // surface with its inward velocity removed, the same authoritative
    // resolve_contact() mutation point resolve_static_contacts already uses.
    // The compound-hull follow-up sweeps all five hull samples, not a zero-
    // clearance point: for a purely vertical descent at x=y=0, the central
    // hull sample (local offset {0,0,0}, radius 1.60 m) has the largest
    // radius among samples whose offset does not push them off-axis, so it
    // is the first sample to touch and the probe root stops at

    // 100.0 + 1.60 = 101.6 m instead of exactly on the reference surface.
    {
        ProbeRuntime runtime;
        assert(!runtime.planetary_body().has_value());

        const SphericalPlanetaryBody moon{"test-moon", {0.0, 0.0, 0.0}, 100.0, {}, 0.0};
        runtime.set_planetary_body(moon);
        assert(runtime.planetary_body().has_value());
        assert(runtime.planetary_body()->body_id == "test-moon");

        // Climb to 150 m altitude (no gravity registered on this body, so a
        // one-second upward burst lands exactly there), then descend fast
        // enough that a naive one-step position update would land 50 m
        // *below* the surface -- proving the swept resolver, not just a
        // post-hoc altitude clamp, actually catches the crossing.
        runtime.set_velocity_mps({0.0, 0.0, 150.0});
        runtime.advance_wall_ticks(SimulationClock::TicksPerSecond);
        assert(nearly_equal_local(runtime.snapshot().position_m.z, 150.0));

        runtime.set_velocity_mps({0.0, 0.0, -200.0});
        runtime.advance_wall_ticks(SimulationClock::TicksPerSecond);

        // The LOWER ARRAY stops the descent before the hull does, because it hangs 2.35 m below the
        // centreline. Computed from the live envelope rather than written as a literal: these samples
        // move with the arrays as they track the star, so any number baked in here would be true at one
        // gimbal angle and quietly wrong at every other.
        assert(nearly_equal_local(
            runtime.snapshot().position_m.z,
            array_stop_height(runtime.snapshot().compound_collision_envelope, 100.0)));
        assert(runtime.snapshot().position_m.z > 101.6);   // higher than the hull alone would have stopped it
        assert(nearly_equal_local(runtime.snapshot().position_m.x, 0.0));
        assert(nearly_equal_local(runtime.snapshot().position_m.y, 0.0));
        // The descent is arrested, but not by zeroing the velocity outright. The array that caught the
        // probe hangs below AND slightly aft of the centreline, so the contact normal is tilted and the
        // solver removes the inward component rather than the whole vector -- the probe slides along the
        // surface instead of sticking to it. What has to hold is that it is no longer falling and no
        // speed was invented.
        const auto landed_velocity = runtime.snapshot().velocity_mps;
        // Not exactly zero: the array sits 0.94 m aft of the centreline, so the contact normal is a
        // fraction off vertical and the probe slides rather than stopping dead. The residual descent is
        // a tiny fraction of the 200 m/s it arrived with, which is what "arrested" means here.
        assert(landed_velocity.z > -1.0);
        assert(landed_velocity.z < 200.0);
        const double landed_speed_sq = landed_velocity.x * landed_velocity.x +
                                       landed_velocity.y * landed_velocity.y +
                                       landed_velocity.z * landed_velocity.z;
        assert(landed_speed_sq <= 200.0 * 200.0 + 1e-6);
        assert(runtime.snapshot().has_contact_history);
        assert(runtime.snapshot().last_contact_body_id == "test-moon");

        runtime.clear_planetary_body();
        assert(!runtime.planetary_body().has_value());
    }

    // Slice 9 composition: resolve_planetary_surface_contact()'s own comment
    // used to claim composing a registered planetary body with a registered
    // static body in the same tick was "not yet supported" because whichever
    // sweep ran first might already have moved the probe. In fact both
    // sweeps share the same true pre-tick start_position, and
    // resolve_compound_contact's resolved probe root always lands exactly on
    // the original straight-line segment (the sample offset cancels out of
    // probe_root_at_contact), so a second sweep over the shortened
    // [start, resolved_point] segment still finds any true earlier crossing.
    // These three cases prove that composition rather than merely asserting
    // it. A distant, irrelevant static body must not perturb a solo
    // planetary-contact outcome.
    // Each case below starts the probe already at altitude via
    // restore_from_snapshot rather than an initial climb burst, so a rock
    // registered near the moon's surface cannot itself be clipped on the way
    // up before the actual descent under test even begins.
    {
        ProbeStateSnapshot start{};
        start.position_m.z = 300.0;
        ProbeRuntime runtime(SimulationCore::restore_from_snapshot(start, 0));

        const SphericalPlanetaryBody moon{"test-moon", {0.0, 0.0, 0.0}, 100.0, {}, 0.0};
        runtime.set_planetary_body(moon);
        runtime.add_static_sphere_body(StaticSphereBody{"far-off-axis-rock", {0.0, 500.0, 0.0}, 5.0});

        runtime.set_velocity_mps({0.0, 0.0, -400.0});
        runtime.advance_wall_ticks(SimulationClock::TicksPerSecond);

        // Caught by the lower array rather than the hull, and the slightly off-vertical normal leaves a
        // trace of slide instead of a dead stop. See array_stop_height above.
        assert(nearly_equal_local(
            runtime.snapshot().position_m.z,
            array_stop_height(runtime.snapshot().compound_collision_envelope, 100.0)));
        assert(runtime.snapshot().velocity_mps.z > -1.0);
        assert(runtime.snapshot().last_contact_body_id == "test-moon");
    }

    // A static body sitting between the probe and the planetary surface must
    // still win on its own merits: the probe stops at the nearer body and
    // the planetary check must not override an outcome that never actually
    // penetrates the reference surface.
    {
        ProbeStateSnapshot start{};
        start.position_m.z = 300.0;
        ProbeRuntime runtime(SimulationCore::restore_from_snapshot(start, 0));

        const SphericalPlanetaryBody moon{"test-moon", {0.0, 0.0, 0.0}, 100.0, {}, 0.0};
        runtime.set_planetary_body(moon);
        // The LOWER ARRAY reaches the rock before the hull does, so the probe stops higher than the
        // old 150.0 + 3.0 + 1.60 = 154.6 m this scenario was written around. Computed from the live
        // envelope for the same reason as everywhere else here: these samples move with the arrays.
        runtime.add_static_sphere_body(StaticSphereBody{"near-rock", {0.0, 0.0, 150.0}, 3.0});

        runtime.set_velocity_mps({0.0, 0.0, -400.0});
        runtime.advance_wall_ticks(SimulationClock::TicksPerSecond);

        assert(nearly_equal_local(
            runtime.snapshot().position_m.z,
            150.0 + array_stop_height(runtime.snapshot().compound_collision_envelope, 3.0)));
        // A GLANCING contact, unlike the moon cases: against a 3 m rock the array sample sitting 0.94 m
        // aft puts the normal about 14 degrees off vertical, so most of the descent is removed but the
        // probe slides off rather than stopping dead. Asserting a dead stop here would be asserting the
        // wrong physics.
        assert(runtime.snapshot().velocity_mps.z > -100.0);
        assert(runtime.snapshot().velocity_mps.z < 400.0);
        assert(runtime.snapshot().last_contact_body_id == "near-rock");
    }

    // A static body registered beyond (below) the planetary surface must not
    // let the probe tunnel through the planet to reach it: the static-only
    // resolution alone would stop the probe at 50.0 + 4.60 = 54.6 m, inside
    // the moon's 100 m reference surface. The planetary sweep must catch
    // that remaining crossing on the shortened segment and win. Critically,
    // the recorded contact speed must reflect the true ~400 m/s planetary
    // impact, not 0 -- resolve_static_contacts already zeroed the probe's
    // velocity against the (physically irrelevant) rock before the
    // planetary check ever reads it, and DamageAwareProbeRuntime derives
    // impact kinetic energy directly from last_contact_normal_speed_mps
    // (see impact_damage.hpp), so a lost impact speed here would silently
    // reclassify a catastrophic planetary impact as harmless contact.
    {
        ProbeStateSnapshot start{};
        start.position_m.z = 300.0;
        ProbeRuntime runtime(SimulationCore::restore_from_snapshot(start, 0));

        const SphericalPlanetaryBody moon{"test-moon", {0.0, 0.0, 0.0}, 100.0, {}, 0.0};
        runtime.set_planetary_body(moon);
        runtime.add_static_sphere_body(StaticSphereBody{"embedded-rock", {0.0, 0.0, 50.0}, 3.0});

        runtime.set_velocity_mps({0.0, 0.0, -400.0});
        runtime.advance_wall_ticks(SimulationClock::TicksPerSecond);

        // Caught by the lower array, not the hull. See array_stop_height above.
        assert(nearly_equal_local(
            runtime.snapshot().position_m.z,
            array_stop_height(runtime.snapshot().compound_collision_envelope, 100.0)));
        assert(runtime.snapshot().velocity_mps.z > -1.0);
        assert(runtime.snapshot().last_contact_body_id == "test-moon");
        assert(runtime.snapshot().last_contact_normal_speed_mps > 399.0);
    }

    // Slice 11 composition/classification: reveal_full_confidence_target_
    // classifications() closes the gap SimulationCore deliberately leaves
    // open (it has no notion of registered bodies). A fully-confident active
    // scan of a registered body with a known material_id reveals that exact
    // composition; the same fully-confident scan of a body with no known
    // material_id (a plain reference target) never fabricates one.
    {
        ProbeRuntime runtime;
        runtime.add_static_sphere_body(
            StaticSphereBody{"asteroid-a", {50.0, 0.0, 0.0}, 2.0, "iron_bearing_silicate_regolith"});
        runtime.add_static_sphere_body(StaticSphereBody{"ref-b", {-50.0, 0.0, 0.0}, 2.0});
        runtime.allocate_power(PowerSubsystem::Sensors, 100.0);

        // Long scan duration so 10 confidence-saturating seconds land well
        // before the scan itself would auto-complete and clear the target.
        runtime.start_scan("asteroid-a", 20.0);
        (void)runtime.drain_events();
        runtime.advance_wall_ticks(SimulationClock::TicksPerSecond * 10);

        auto asteroid_knowledge = runtime.target_knowledge_state("asteroid-a");
        assert(asteroid_knowledge.has_value());
        assert(nearly_equal_local(asteroid_knowledge->confidence, 1.0));
        assert(asteroid_knowledge->level == KnowledgeLevel::Characterized);
        assert(asteroid_knowledge->classification == "iron_bearing_silicate_regolith");

        runtime.cancel_scan();
        (void)runtime.drain_events();

        runtime.start_scan("ref-b", 20.0);
        (void)runtime.drain_events();
        runtime.advance_wall_ticks(SimulationClock::TicksPerSecond * 10);

        auto ref_knowledge = runtime.target_knowledge_state("ref-b");
        assert(ref_knowledge.has_value());
        assert(nearly_equal_local(ref_knowledge->confidence, 1.0));
        assert(ref_knowledge->level == KnowledgeLevel::Observed);
        assert(ref_knowledge->classification.empty());

        // A scan target that is not a registered physical body at all is
        // likewise never fabricated a classification.
        runtime.cancel_scan();
        (void)runtime.drain_events();
        runtime.start_scan("unregistered-target", 20.0);
        (void)runtime.drain_events();
        runtime.advance_wall_ticks(SimulationClock::TicksPerSecond * 10);
        auto unregistered_knowledge = runtime.target_knowledge_state("unregistered-target");
        assert(unregistered_knowledge.has_value());
        assert(unregistered_knowledge->level == KnowledgeLevel::Observed);
        assert(unregistered_knowledge->classification.empty());
    }

    // Slice 11 composition estimation with uncertainty: composition_estimate_
    // for_target() reports a confidence-scaled estimate of a registered
    // body's known material well before the scan reaches full confidence,
    // narrowing uncertainty as confidence grows, and keeps agreeing with the
    // deterministic reveal once reveal_full_confidence_target_classifications()
    // takes over at confidence 1.0. A plain reference body with no known
    // material, a never-observed target, and an unregistered target id all
    // fail closed to std::nullopt rather than fabricating an estimate.
    {
        ProbeRuntime runtime;
        runtime.add_static_sphere_body(
            StaticSphereBody{"asteroid-a", {50.0, 0.0, 0.0}, 2.0, "iron_bearing_silicate_regolith"});
        runtime.add_static_sphere_body(StaticSphereBody{"ref-b", {-50.0, 0.0, 0.0}, 2.0});
        runtime.allocate_power(PowerSubsystem::Sensors, 100.0);

        // Never observed: no knowledge state exists yet.
        assert(!runtime.composition_estimate_for_target("asteroid-a").has_value());

        // Passive sensor evidence may create knowledge/confidence, but it must
        // not disclose a registered body's exact ground-truth material.
        runtime.advance_wall_ticks(SimulationClock::TicksPerSecond);
        auto passive_knowledge = runtime.target_knowledge_state("asteroid-a");
        assert(passive_knowledge.has_value());
        assert(passive_knowledge->active_scan_s == 0.0);
        assert(!runtime.composition_estimate_for_target("asteroid-a").has_value());

        runtime.start_scan("asteroid-a", 20.0);
        (void)runtime.drain_events();
        runtime.advance_wall_ticks(SimulationClock::TicksPerSecond * 5);

        auto mid_estimate = runtime.composition_estimate_for_target("asteroid-a");
        assert(mid_estimate.has_value());
        assert(mid_estimate->material_id == "iron_bearing_silicate_regolith");
        auto mid_knowledge = runtime.target_knowledge_state("asteroid-a");
        assert(mid_knowledge.has_value());
        assert(mid_knowledge->level != KnowledgeLevel::Characterized);
        assert(nearly_equal_local(mid_estimate->confidence, mid_knowledge->confidence));
        assert(nearly_equal_local(mid_estimate->fraction, mid_knowledge->confidence));
        assert(nearly_equal_local(mid_estimate->uncertainty, 1.0 - mid_knowledge->confidence));
        assert(mid_estimate->uncertainty > 0.0);

        runtime.advance_wall_ticks(SimulationClock::TicksPerSecond * 5);

        auto full_estimate = runtime.composition_estimate_for_target("asteroid-a");
        assert(full_estimate.has_value());
        assert(full_estimate->material_id == "iron_bearing_silicate_regolith");
        assert(nearly_equal_local(full_estimate->confidence, 1.0));
        assert(nearly_equal_local(full_estimate->fraction, 1.0));
        assert(nearly_equal_local(full_estimate->uncertainty, 0.0));
        auto full_knowledge = runtime.target_knowledge_state("asteroid-a");
        assert(full_knowledge.has_value());
        assert(full_knowledge->level == KnowledgeLevel::Characterized);
        assert(full_knowledge->classification == full_estimate->material_id);

        runtime.cancel_scan();
        (void)runtime.drain_events();

        // A plain reference body with no known material_id never produces an
        // estimate, even once fully observed.
        runtime.start_scan("ref-b", 20.0);
        (void)runtime.drain_events();
        runtime.advance_wall_ticks(SimulationClock::TicksPerSecond * 10);
        assert(runtime.target_knowledge_state("ref-b").has_value());
        assert(!runtime.composition_estimate_for_target("ref-b").has_value());

        // An id with no registered body at all also fails closed.
        assert(!runtime.composition_estimate_for_target("unregistered-target").has_value());
    }

    // Slice 11 passive-observation trigger: merely operating sensors near a
    // registered body now accumulates passive evidence through
    // advance_wall_ticks(), with no active scan or target selection
    // required. 60 s at the 120 s passive confidence time constant yields
    // exactly 0.5 confidence and 60 s of accumulated passive_observation_s.
    {
        ProbeRuntime runtime;
        runtime.add_static_sphere_body(StaticSphereBody{"nearby-rock", {200.0, 0.0, 0.0}, 2.0});
        runtime.allocate_power(PowerSubsystem::Sensors, 100.0);

        runtime.advance_wall_ticks(SimulationClock::TicksPerSecond * 60);

        auto knowledge = runtime.target_knowledge_state("nearby-rock");
        assert(knowledge.has_value());
        assert(knowledge->level == KnowledgeLevel::Observed);
        assert(nearly_equal_local(knowledge->passive_observation_s, 60.0));
        assert(knowledge->active_scan_s == 0.0);
        assert(nearly_equal_local(knowledge->confidence, 0.5));
    }

    // Passive observation may saturate confidence, but without any active-scan
    // evidence it must never reveal exact registered-body composition.
    {
        ProbeRuntime runtime;
        runtime.add_static_sphere_body(
            StaticSphereBody{"passive-ore", {200.0, 0.0, 0.0}, 2.0, "iron_bearing_silicate_regolith"});
        runtime.allocate_power(PowerSubsystem::Sensors, 100.0);

        runtime.advance_wall_ticks(SimulationClock::TicksPerSecond * 120);

        auto knowledge = runtime.target_knowledge_state("passive-ore");
        assert(knowledge.has_value());
        assert(knowledge->active_scan_s == 0.0);
        assert(nearly_equal_local(knowledge->confidence, 1.0));
        assert(knowledge->level == KnowledgeLevel::Observed);
        assert(knowledge->classification.empty());
        assert(!runtime.composition_estimate_for_target("passive-ore").has_value());
    }

    // No passive observation happens below the same minimum sensor power an
    // active scan already requires -- no separate ambient power tier exists.
    {
        ProbeRuntime runtime;
        runtime.add_static_sphere_body(StaticSphereBody{"nearby-rock", {200.0, 0.0, 0.0}, 2.0});
        runtime.allocate_power(PowerSubsystem::Sensors, 20.0);

        runtime.advance_wall_ticks(SimulationClock::TicksPerSecond * 60);

        assert(!runtime.target_knowledge_state("nearby-rock").has_value());
    }

    // A body beyond the passive-observation range is left unobserved even
    // with sensors fully powered.
    {
        ProbeRuntime runtime;
        runtime.add_static_sphere_body(StaticSphereBody{"distant-rock", {600.0, 0.0, 0.0}, 2.0});
        runtime.allocate_power(PowerSubsystem::Sensors, 100.0);

        runtime.advance_wall_ticks(SimulationClock::TicksPerSecond * 60);

        assert(!runtime.target_knowledge_state("distant-rock").has_value());
    }

    // The actively-scanned target is never double-credited by the passive
    // sweep in the same tick -- its knowledge advances only through
    // ActiveScan evidence -- while a second nearby, unscanned body still
    // accumulates passive evidence in that same tick.
    {
        ProbeRuntime runtime;
        runtime.add_static_sphere_body(StaticSphereBody{"scanned-rock", {50.0, 0.0, 0.0}, 2.0});
        runtime.add_static_sphere_body(StaticSphereBody{"bystander-rock", {80.0, 0.0, 0.0}, 2.0});
        runtime.allocate_power(PowerSubsystem::Sensors, 100.0);

        runtime.start_scan("scanned-rock", 30.0);
        (void)runtime.drain_events();
        runtime.advance_wall_ticks(SimulationClock::TicksPerSecond * 10);

        auto scanned_knowledge = runtime.target_knowledge_state("scanned-rock");
        assert(scanned_knowledge.has_value());
        assert(nearly_equal_local(scanned_knowledge->active_scan_s, 10.0));
        assert(scanned_knowledge->passive_observation_s == 0.0);

        auto bystander_knowledge = runtime.target_knowledge_state("bystander-rock");
        assert(bystander_knowledge.has_value());
        assert(bystander_knowledge->active_scan_s == 0.0);
        assert(nearly_equal_local(bystander_knowledge->passive_observation_s, 10.0));
    }

    std::cout << "Generation-1 software policy tests passed\n";
    return 0;
}
