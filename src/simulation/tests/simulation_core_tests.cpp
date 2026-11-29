#include "everward/simulation/core.hpp"

// This test file is entirely `assert()`-based, and .github/workflows/foundation.yml
// configures this target's build with `-DCMAKE_BUILD_TYPE=Release`, which
// defines NDEBUG and would otherwise compile every assert() below into a
// silent no-op: the test binary would still run to completion and CTest
// would report success regardless of whether any assertion actually held.
// `assert.h`/`<cassert>` intentionally has no include guard so it can be
// re-included after `#undef NDEBUG` to force real, active assertions in this
// translation unit no matter what NDEBUG state the build type otherwise
// defines. See ERROR_RESOLUTION_LEDGER.md, 2026-08-22, for how this was
// found and why it matters: it applied to every simulation-core CTest since
// PR #68, not just this file's own tests.
#undef NDEBUG
#include <cassert>
#include <cmath>
#include <iostream>
#include <limits>
#include <stdexcept>

using everward::simulation::KnowledgeLevel;
using everward::simulation::SimulationClock;
using everward::simulation::SimulationCore;
using everward::simulation::SphericalPlanetaryBody;
using everward::simulation::Vector3d;

static bool nearly_equal(double a, double b, double eps = 1e-9) {
    return std::fabs(a - b) <= eps;
}

int main() {
    SimulationCore core;
    assert(core.tick() == 0);
    assert(core.snapshot().probe_id == "EV-0001");

    core.set_velocity_mps(Vector3d{10.0, -2.0, 0.5});
    core.advance_wall_ticks(SimulationClock::TicksPerSecond / 2);
    assert(core.tick() == 500000);
    assert(nearly_equal(core.snapshot().position_m.x, 5.0));
    assert(nearly_equal(core.snapshot().position_m.y, -1.0));
    assert(nearly_equal(core.snapshot().position_m.z, 0.25));

    core.advance_wall_ticks(SimulationClock::TicksPerSecond / 2);
    assert(core.tick() == 1000000);
    assert(nearly_equal(core.snapshot().position_m.x, 10.0));
    assert(nearly_equal(core.snapshot().position_m.y, -2.0));
    assert(nearly_equal(core.snapshot().position_m.z, 0.5));

    auto events = core.drain_events();
    assert(events.size() == 3);
    assert(core.drain_events().empty());

    bool threw = false;
    try {
        core.advance_wall_ticks(-1);
    } catch (const std::invalid_argument&) {
        threw = true;
    }
    assert(threw);

    // ScanCommand: validation.
    {
        SimulationCore scan_core;

        bool empty_target_threw = false;
        try {
            scan_core.start_scan("", 60.0);
        } catch (const std::invalid_argument&) {
            empty_target_threw = true;
        }
        assert(empty_target_threw);

        bool non_positive_duration_threw = false;
        try {
            scan_core.start_scan("asteroid-1", 0.0);
        } catch (const std::invalid_argument&) {
            non_positive_duration_threw = true;
        }
        assert(non_positive_duration_threw);

        bool negative_duration_threw = false;
        try {
            scan_core.start_scan("asteroid-1", -5.0);
        } catch (const std::invalid_argument&) {
            negative_duration_threw = true;
        }
        assert(negative_duration_threw);

        assert(!scan_core.snapshot().is_scanning);
    }

    // ScanCommand: happy path emits scan_started then scan_complete after the
    // scan duration elapses, and blocks a second concurrent scan.
    {
        SimulationCore scan_core;
        scan_core.start_scan("asteroid-1", 2.0);

        assert(scan_core.snapshot().is_scanning);
        assert(scan_core.snapshot().active_scan_target_id == "asteroid-1");
        assert(nearly_equal(scan_core.snapshot().scan_remaining_s, 2.0));

        auto started_events = scan_core.drain_events();
        assert(started_events.size() == 1);
        assert(started_events.front().type == everward::simulation::DomainEventType::ScanStarted);

        bool already_scanning_threw = false;
        try {
            scan_core.start_scan("asteroid-2", 5.0);
        } catch (const std::runtime_error&) {
            already_scanning_threw = true;
        }
        assert(already_scanning_threw);

        // First half-second: still scanning, no completion event yet.
        scan_core.advance_wall_ticks(SimulationClock::TicksPerSecond / 2);
        assert(scan_core.snapshot().is_scanning);
        auto mid_events = scan_core.drain_events();
        assert(mid_events.size() == 1);
        assert(mid_events.front().type == everward::simulation::DomainEventType::SimulationAdvanced);

        // Remaining 1.5 seconds crosses the 2.0 second scan duration.
        scan_core.advance_wall_ticks(SimulationClock::TicksPerSecond + SimulationClock::TicksPerSecond / 2);
        assert(!scan_core.snapshot().is_scanning);
        assert(scan_core.snapshot().active_scan_target_id.empty());
        assert(nearly_equal(scan_core.snapshot().scan_remaining_s, 0.0));

        auto completion_events = scan_core.drain_events();
        assert(completion_events.size() == 2);
        assert(completion_events.front().type == everward::simulation::DomainEventType::ScanCompleted);
        assert(completion_events.back().type == everward::simulation::DomainEventType::SimulationAdvanced);

        // Scanning again after completion is allowed.
        scan_core.start_scan("asteroid-2", 1.0);
        assert(scan_core.snapshot().is_scanning);
    }

    // Slice 11 foundation: a completed active scan accumulates
    // target_knowledge for the scanned id via observe_active_scan_progress(),
    // proportional to elapsed real seconds against
    // kNominalActiveScanConfidenceTimeConstantS (10.0), and leaves every
    // other target's knowledge untouched.
    {
        SimulationCore knowledge_core;
        knowledge_core.start_scan("asteroid-1", 2.0);
        (void)knowledge_core.drain_events();

        // No knowledge yet for a target that has never been observed.
        assert(!knowledge_core.target_knowledge_state("asteroid-1").has_value());
        assert(knowledge_core.target_knowledge().empty());

        // Halfway through the scan: partial credit, still merely "observed".
        knowledge_core.advance_wall_ticks(SimulationClock::TicksPerSecond / 2);
        auto mid_knowledge = knowledge_core.target_knowledge_state("asteroid-1");
        assert(mid_knowledge.has_value());
        assert(mid_knowledge->level == everward::simulation::KnowledgeLevel::Observed);
        assert(nearly_equal(mid_knowledge->active_scan_s, 0.5));
        assert(nearly_equal(mid_knowledge->confidence, 0.05));
        assert(nearly_equal(mid_knowledge->best_instrument_resolution, 1.0));
        assert(mid_knowledge->classification.empty());

        // Completing the full 2.0 s scan accumulates the remainder; no
        // classification is ever fabricated by this foundation layer.
        knowledge_core.advance_wall_ticks(
            SimulationClock::TicksPerSecond + SimulationClock::TicksPerSecond / 2);
        auto completed_knowledge = knowledge_core.target_knowledge_state("asteroid-1");
        assert(completed_knowledge.has_value());
        assert(nearly_equal(completed_knowledge->active_scan_s, 2.0));
        assert(nearly_equal(completed_knowledge->confidence, 0.2));
        assert(completed_knowledge->classification.empty());

        // A different, never-scanned target still reports no knowledge.
        assert(!knowledge_core.target_knowledge_state("asteroid-2").has_value());
    }

    // Slice 11 composition/classification: set_target_classification() is
    // the sole mutation point that reveals a target's material identity. It
    // fails closed rather than fabricating a reading in every case where the
    // caller does not actually have both an observed target and a known
    // material.
    {
        SimulationCore classification_core;

        // No-op: the target has never been observed at all.
        classification_core.set_target_classification("asteroid-1", "iron_bearing_silicate_regolith");
        assert(!classification_core.target_knowledge_state("asteroid-1").has_value());

        classification_core.start_scan("asteroid-1", 5.0);
        (void)classification_core.drain_events();
        classification_core.advance_wall_ticks(SimulationClock::TicksPerSecond);
        auto observed = classification_core.target_knowledge_state("asteroid-1");
        assert(observed.has_value());
        assert(observed->level == KnowledgeLevel::Observed);
        assert(observed->classification.empty());

        // No-op: an empty material_id must never characterize a target,
        // matching a plain reference body with no known composition.
        classification_core.set_target_classification("asteroid-1", "");
        auto still_observed = classification_core.target_knowledge_state("asteroid-1");
        assert(still_observed->level == KnowledgeLevel::Observed);
        assert(still_observed->classification.empty());

        // A known material_id on an already-observed target characterizes it.
        classification_core.set_target_classification("asteroid-1", "iron_bearing_silicate_regolith");
        auto characterized = classification_core.target_knowledge_state("asteroid-1");
        assert(characterized.has_value());
        assert(characterized->level == KnowledgeLevel::Characterized);
        assert(characterized->classification == "iron_bearing_silicate_regolith");

        // Leaves every other target's knowledge untouched.
        assert(!classification_core.target_knowledge_state("asteroid-2").has_value());
    }

    // ScanCommand: cancellation. cancel_scan() rejects when no scan is in
    // progress, and otherwise discards the active scan's target/progress
    // immediately, emits ScanCancelled exactly once, and leaves the probe
    // free to start a new scan right away rather than staying blocked by
    // "scan already in progress".
    {
        SimulationCore cancel_core;

        bool no_scan_threw = false;
        try {
            cancel_core.cancel_scan();
        } catch (const std::runtime_error&) {
            no_scan_threw = true;
        }
        assert(no_scan_threw);

        cancel_core.start_scan("asteroid-1", 10.0);
        (void)cancel_core.drain_events();
        cancel_core.advance_wall_ticks(SimulationClock::TicksPerSecond * 3);
        assert(nearly_equal(cancel_core.snapshot().scan_remaining_s, 7.0));
        (void)cancel_core.drain_events();

        cancel_core.cancel_scan();
        assert(!cancel_core.snapshot().is_scanning);
        assert(cancel_core.snapshot().active_scan_target_id.empty());
        assert(nearly_equal(cancel_core.snapshot().scan_remaining_s, 0.0));

        auto cancel_events = cancel_core.drain_events();
        assert(cancel_events.size() == 1);
        assert(cancel_events.front().type == everward::simulation::DomainEventType::ScanCancelled);

        // Advancing well past the original duration never emits a completion
        // for the cancelled scan.
        cancel_core.advance_wall_ticks(SimulationClock::TicksPerSecond * 20);
        auto after_events = cancel_core.drain_events();
        for (const auto& event : after_events) {
            assert(event.type != everward::simulation::DomainEventType::ScanCompleted);
        }

        // A new scan can start immediately after cancellation.
        cancel_core.start_scan("asteroid-2", 1.0);
        assert(cancel_core.snapshot().is_scanning);
        assert(cancel_core.snapshot().active_scan_target_id == "asteroid-2");
    }

    // ScanCommand: cancellation is not gated by can_scan. A scan paused by a
    // probe-wide lockout (unlike ordinary progress, which cannot advance
    // while locked out) can still be explicitly abandoned, distinguishing
    // "pause while capability is unavailable" (integrate_scan) from
    // deliberate cancellation.
    {
        SimulationCore locked_cancel_core;
        locked_cancel_core.start_scan("asteroid-1", 5.0);
        locked_cancel_core.set_subsystem_operational(everward::simulation::PowerSubsystem::Sensors, false);
        (void)locked_cancel_core.drain_events();

        assert(!locked_cancel_core.snapshot().can_scan);
        assert(locked_cancel_core.snapshot().is_scanning);

        locked_cancel_core.cancel_scan();
        assert(!locked_cancel_core.snapshot().is_scanning);

        auto events = locked_cancel_core.drain_events();
        assert(events.size() == 1);
        assert(events.front().type == everward::simulation::DomainEventType::ScanCancelled);
    }

    // PowerAllocationCommand: validation.
    {
        SimulationCore power_core;

        bool negative_watts_threw = false;
        try {
            power_core.allocate_power(everward::simulation::PowerSubsystem::Sensors, -1.0);
        } catch (const std::invalid_argument&) {
            negative_watts_threw = true;
        }
        assert(negative_watts_threw);

        bool over_capacity_threw = false;
        try {
            power_core.allocate_power(everward::simulation::PowerSubsystem::Propulsion,
                                       power_core.snapshot().power_capacity_w + 1.0);
        } catch (const std::runtime_error&) {
            over_capacity_threw = true;
        }
        assert(over_capacity_threw);

        assert(nearly_equal(power_core.total_power_allocated_w(), 0.0));
    }

    // PowerAllocationCommand: happy path sets per-subsystem allocation, emits
    // PowerAllocationChanged, allows reallocation, and rejects a combined
    // request that would exceed total capacity.
    {
        SimulationCore power_core;
        const double capacity = power_core.snapshot().power_capacity_w;

        power_core.allocate_power(everward::simulation::PowerSubsystem::Sensors, 100.0);
        assert(nearly_equal(power_core.snapshot().power_allocated_sensors_w, 100.0));

        auto sensor_events = power_core.drain_events();
        assert(sensor_events.size() == 1);
        assert(sensor_events.front().type == everward::simulation::DomainEventType::PowerAllocationChanged);

        power_core.allocate_power(everward::simulation::PowerSubsystem::Propulsion, 200.0);
        power_core.allocate_power(everward::simulation::PowerSubsystem::Computation, 50.0);
        power_core.allocate_power(everward::simulation::PowerSubsystem::Thermal, 25.0);
        assert(nearly_equal(power_core.total_power_allocated_w(), 375.0));
        auto discarded_events = power_core.drain_events();
        assert(discarded_events.size() == 3);

        // Reallocating an already-allocated subsystem replaces its share
        // rather than accumulating on top of it.
        power_core.allocate_power(everward::simulation::PowerSubsystem::Sensors, 40.0);
        assert(nearly_equal(power_core.snapshot().power_allocated_sensors_w, 40.0));
        assert(nearly_equal(power_core.total_power_allocated_w(), 315.0));

        // A request that would push the combined allocation past capacity is
        // rejected and leaves existing allocations untouched.
        bool exceeds_capacity_threw = false;
        try {
            power_core.allocate_power(everward::simulation::PowerSubsystem::Propulsion, capacity);
        } catch (const std::runtime_error&) {
            exceeds_capacity_threw = true;
        }
        assert(exceeds_capacity_threw);
        assert(nearly_equal(power_core.snapshot().power_allocated_propulsion_w, 200.0));
        assert(nearly_equal(power_core.total_power_allocated_w(), 315.0));

        // Allocating exactly the remaining headroom is allowed.
        const double remaining = capacity - power_core.total_power_allocated_w();
        power_core.allocate_power(everward::simulation::PowerSubsystem::Thermal, 25.0 + remaining);
        assert(nearly_equal(power_core.total_power_allocated_w(), capacity));
    }

    // EnergyConsumption: allocating power with no elapsed time does not
    // touch stored energy, and zero allocated power draws nothing even as
    // time advances (mirrors allocate_power's own no-op-when-invalid guard
    // style: no allocation, no consumption, no event).
    {
        SimulationCore energy_core;
        const double initial_energy = energy_core.snapshot().stored_energy_j;

        energy_core.advance_wall_ticks(SimulationClock::TicksPerSecond * 10);
        assert(nearly_equal(energy_core.snapshot().stored_energy_j, initial_energy));

        auto events = energy_core.drain_events();
        for (const auto& event : events) {
            assert(event.type != everward::simulation::DomainEventType::EnergyDepleted);
        }
    }

    // EnergyConsumption: happy path. Allocated power draws down stored
    // energy at watts * elapsed seconds on the same fixed-step integration
    // path as movement and scanning, without depleting it.
    {
        SimulationCore energy_core;
        const double initial_energy = energy_core.snapshot().stored_energy_j;

        energy_core.allocate_power(everward::simulation::PowerSubsystem::Sensors, 100.0);
        energy_core.allocate_power(everward::simulation::PowerSubsystem::Propulsion, 150.0);
        (void)energy_core.drain_events();

        energy_core.advance_wall_ticks(SimulationClock::TicksPerSecond * 4);
        const double expected_energy = initial_energy - 250.0 * 4.0;
        assert(nearly_equal(energy_core.snapshot().stored_energy_j, expected_energy));
        assert(energy_core.snapshot().stored_energy_j > 0.0);

        auto events = energy_core.drain_events();
        assert(events.size() == 1);
        assert(events.front().type == everward::simulation::DomainEventType::SimulationAdvanced);
    }

    // EnergyConsumption: boundary case. Advancing exactly enough time to
    // draw down all stored energy lands it precisely at zero and emits
    // EnergyDepleted exactly once, alongside the routine SimulationAdvanced
    // event for that same fixed step.
    //
    // Deliberately allocates a modest 100 W here rather than the full
    // power_capacity_w: at 100 W the thermal equilibrium
    // (ambient_temperature_k + 100 / passive_cooling_w_per_k = 343.15 K)
    // stays below max_operating_temperature_k (373.15 K), so temperature_k
    // asymptotically approaches but never reaches the overheat threshold no
    // matter how long this test runs, keeping this test isolated to the
    // energy-depletion transition alone. The previous version of this test
    // allocated the full power_capacity_w (750 W, whose 668.15 K equilibrium
    // is well past the threshold) and depended on depletion (~666,667 s)
    // happening before the probe also crossed max_operating_temperature_k
    // (~300,250 s at that wattage) — it did not, so this test was actually
    // asserting a stale two-event expectation against a state that, once
    // integrate_overheat_response() was added, also carried an
    // OverheatStarted event. `-DCMAKE_BUILD_TYPE=Release` in CI defines
    // NDEBUG, which silently compiled every assert() in this file into a
    // no-op, so CTest never actually caught this; see the NDEBUG fix at the
    // top of this file and ERROR_RESOLUTION_LEDGER.md, 2026-08-22.
    {
        SimulationCore energy_core;
        energy_core.allocate_power(everward::simulation::PowerSubsystem::Computation, 100.0);
        (void)energy_core.drain_events();

        const double capacity_w = 100.0;
        const double initial_energy = energy_core.snapshot().stored_energy_j;
        const double exact_depletion_seconds = initial_energy / capacity_w;
        // Round the tick count up (not truncate) so the whole-tick elapsed
        // time this test actually advances by is guaranteed to reach or
        // exceed exact_depletion_seconds. Truncating here previously left a
        // sub-tick fractional remainder of simulated time unaccounted for,
        // so stored_energy_j landed a fraction of a joule above zero instead
        // of at or below it, and EnergyDepleted never fired.
        const auto exact_depletion_ticks =
            static_cast<std::int64_t>(std::ceil(exact_depletion_seconds * SimulationClock::TicksPerSecond));

        energy_core.advance_wall_ticks(exact_depletion_ticks);
        assert(nearly_equal(energy_core.snapshot().stored_energy_j, 0.0, 1e-3));
        // Confirms this test stays isolated from the overheat threshold, as
        // explained above, so the two-event expectation below holds.
        assert(!energy_core.snapshot().is_overheated);

        auto depletion_events = energy_core.drain_events();
        assert(depletion_events.size() == 2);
        assert(depletion_events.front().type == everward::simulation::DomainEventType::EnergyDepleted);
        assert(depletion_events.back().type == everward::simulation::DomainEventType::SimulationAdvanced);

        // Further advancing while fully depleted clamps at zero rather than
        // going negative, and does not re-emit EnergyDepleted since the
        // event marks the >0 -> 0 transition, not a steady depleted state.
        energy_core.advance_wall_ticks(SimulationClock::TicksPerSecond);
        assert(nearly_equal(energy_core.snapshot().stored_energy_j, 0.0));
        auto steady_state_events = energy_core.drain_events();
        for (const auto& event : steady_state_events) {
            assert(event.type != everward::simulation::DomainEventType::EnergyDepleted);
        }
    }

    // ThermalLoad: no-op case. With no allocated power and the probe already
    // at its default ambient baseline, temperature_k does not move even as
    // simulated time advances: zero waste heat and zero displacement from
    // ambient both mean zero net passive-cooling flow (mirrors
    // EnergyConsumption's own no-op guard case).
    {
        SimulationCore thermal_core;
        const double initial_temperature = thermal_core.snapshot().temperature_k;
        assert(nearly_equal(initial_temperature, thermal_core.snapshot().ambient_temperature_k));

        thermal_core.advance_wall_ticks(SimulationClock::TicksPerSecond * 10);
        assert(nearly_equal(thermal_core.snapshot().temperature_k, initial_temperature));
    }

    // ThermalLoad: happy path under sustained allocated power. Allocated
    // power is treated as waste heat dissipated into the probe's thermal
    // mass while passive cooling proportional to (temperature - ambient)
    // pulls back toward equilibrium, following:
    //   T(t) = T_eq + (T0 - T_eq) * exp(-(cooling_w_per_k / thermal_capacity_j_per_k) * t)
    //   T_eq = ambient_temperature_k + heating_w / cooling_w_per_k
    // computed independently here from the documented probe defaults rather
    // than by re-deriving the implementation's own code.
    {
        SimulationCore thermal_core;
        const double initial_temperature = thermal_core.snapshot().temperature_k;
        const double thermal_capacity = thermal_core.snapshot().thermal_capacity_j_per_k;
        const double ambient = thermal_core.snapshot().ambient_temperature_k;
        const double cooling_w_per_k = thermal_core.snapshot().passive_cooling_w_per_k;

        thermal_core.allocate_power(everward::simulation::PowerSubsystem::Sensors, 100.0);
        thermal_core.allocate_power(everward::simulation::PowerSubsystem::Propulsion, 150.0);
        (void)thermal_core.drain_events();

        const double heating_w = 250.0;
        const double elapsed_s = 4.0;
        thermal_core.advance_wall_ticks(SimulationClock::TicksPerSecond * 4);

        const double equilibrium_k = ambient + heating_w / cooling_w_per_k;
        const double decay_rate_per_s = cooling_w_per_k / thermal_capacity;
        const double expected_temperature =
            equilibrium_k + (initial_temperature - equilibrium_k) * std::exp(-decay_rate_per_s * elapsed_s);
        assert(nearly_equal(thermal_core.snapshot().temperature_k, expected_temperature));
        // Under sustained heating the probe warms toward, but has not yet
        // reached, its equilibrium temperature.
        assert(thermal_core.snapshot().temperature_k > initial_temperature);
        assert(thermal_core.snapshot().temperature_k < equilibrium_k);
    }

    // ThermalLoad: accumulates across multiple fixed steps rather than only
    // reflecting the most recent one, tracks stored-energy consumption (both
    // driven by the same total_power_allocated_w() draw) without one
    // affecting the other's own state, and is step-size independent: two
    // steps totalling 5 seconds land at the same temperature as one 5-second
    // step, because the underlying integration is solved exactly rather than
    // by fixed-size Euler updates.
    {
        SimulationCore split_steps;
        SimulationCore single_step;
        const double initial_energy = split_steps.snapshot().stored_energy_j;

        split_steps.allocate_power(everward::simulation::PowerSubsystem::Computation, 60.0);
        single_step.allocate_power(everward::simulation::PowerSubsystem::Computation, 60.0);
        (void)split_steps.drain_events();
        (void)single_step.drain_events();

        split_steps.advance_wall_ticks(SimulationClock::TicksPerSecond * 2);
        split_steps.advance_wall_ticks(SimulationClock::TicksPerSecond * 3);
        single_step.advance_wall_ticks(SimulationClock::TicksPerSecond * 5);

        assert(nearly_equal(split_steps.snapshot().temperature_k, single_step.snapshot().temperature_k, 1e-6));
        assert(split_steps.snapshot().temperature_k > split_steps.snapshot().ambient_temperature_k);
        assert(nearly_equal(split_steps.snapshot().stored_energy_j, initial_energy - 60.0 * 5.0));
    }

    // ThermalLoad: passive cooling with zero allocated power. A probe
    // displaced above ambient (e.g. left over from prior heating) cools back
    // toward ambient_temperature_k over time even while drawing no power at
    // all, since Newtonian cooling depends only on the temperature
    // difference, not on any active heat source.
    {
        SimulationCore cooling_core;
        cooling_core.allocate_power(everward::simulation::PowerSubsystem::Propulsion, 400.0);
        (void)cooling_core.drain_events();
        cooling_core.advance_wall_ticks(SimulationClock::TicksPerSecond * 3600);
        cooling_core.allocate_power(everward::simulation::PowerSubsystem::Propulsion, 0.0);
        (void)cooling_core.drain_events();

        const double heated_temperature = cooling_core.snapshot().temperature_k;
        const double ambient = cooling_core.snapshot().ambient_temperature_k;
        assert(heated_temperature > ambient);

        cooling_core.advance_wall_ticks(SimulationClock::TicksPerSecond * 3600);
        const double cooled_temperature = cooling_core.snapshot().temperature_k;

        // Temperature moved strictly closer to ambient, and never overshoots
        // past it, even though this is an explicit-formula update rather
        // than a small fixed-size step.
        assert(cooled_temperature < heated_temperature);
        assert(cooled_temperature >= ambient);
    }

    // ThermalLoad: set_passive_cooling_w_per_k() validation (mirrors
    // set_energy_generation_w's own non-negative guard), then the disabled
    // cooling pathway (passive_cooling_w_per_k == 0) falling back to the
    // pure waste-heat accumulation integrate_thermal_load uses when no
    // passive-cooling pathway is configured, rather than dividing by zero or
    // silently applying the Newtonian-cooling formula anyway. Before
    // set_passive_cooling_w_per_k() existed, this fallback branch had no
    // configuration hook reachable from any test in this file and was
    // therefore never exercised; see the 2026-08-23 post-NDEBUG-fix mutation
    // audit in ERROR_RESOLUTION_LEDGER.md. A probe with a hardware loadout
    // carrying no radiator at all keeps accumulating waste heat without
    // bound rather than ever settling at a finite equilibrium.
    {
        SimulationCore no_cooling_core;

        bool negative_cooling_threw = false;
        try {
            no_cooling_core.set_passive_cooling_w_per_k(-1.0);
        } catch (const std::invalid_argument&) {
            negative_cooling_threw = true;
        }
        assert(negative_cooling_threw);
        assert(nearly_equal(no_cooling_core.snapshot().passive_cooling_w_per_k, 2.0));

        no_cooling_core.set_passive_cooling_w_per_k(0.0);
        const double thermal_capacity = no_cooling_core.snapshot().thermal_capacity_j_per_k;
        const double ambient = no_cooling_core.snapshot().ambient_temperature_k;

        no_cooling_core.allocate_power(everward::simulation::PowerSubsystem::Thermal, 200.0);
        (void)no_cooling_core.drain_events();

        no_cooling_core.advance_wall_ticks(SimulationClock::TicksPerSecond * 10);
        const double expected_after_first_step = ambient + (200.0 * 10.0) / thermal_capacity;
        assert(nearly_equal(no_cooling_core.snapshot().temperature_k, expected_after_first_step));

        // Accumulates further across a second step rather than plateauing at
        // any equilibrium, unlike the Newtonian-cooling path exercised by
        // the other ThermalLoad tests above.
        no_cooling_core.advance_wall_ticks(SimulationClock::TicksPerSecond * 10);
        const double expected_after_second_step = expected_after_first_step + (200.0 * 10.0) / thermal_capacity;
        assert(nearly_equal(no_cooling_core.snapshot().temperature_k, expected_after_second_step));

        // With zero allocated power and no cooling pathway, temperature_k
        // stays exactly where it was rather than drifting back toward
        // ambient the way the Newtonian-cooling path does.
        no_cooling_core.allocate_power(everward::simulation::PowerSubsystem::Thermal, 0.0);
        (void)no_cooling_core.drain_events();
        no_cooling_core.advance_wall_ticks(SimulationClock::TicksPerSecond * 3600);
        assert(nearly_equal(no_cooling_core.snapshot().temperature_k, expected_after_second_step));
    }

    // OverheatResponse: no-op case. With no allocated power, temperature_k
    // never approaches max_operating_temperature_k, so is_overheated stays
    // false and can_scan/can_thrust remain available.
    {
        SimulationCore overheat_core;
        overheat_core.advance_wall_ticks(SimulationClock::TicksPerSecond * 100000);
        assert(!overheat_core.snapshot().is_overheated);
        assert(overheat_core.snapshot().can_scan);
        assert(overheat_core.snapshot().can_thrust);

        auto events = overheat_core.drain_events();
        for (const auto& event : events) {
            assert(event.type != everward::simulation::DomainEventType::OverheatStarted);
        }
    }

    // OverheatResponse: happy path. Sustained maximum allocated power drives
    // temperature_k toward an equilibrium well above
    // max_operating_temperature_k. Advancing exactly to the analytically
    // computed crossing time (from the same closed-form cooling equation
    // integrate_thermal_load itself uses, rounded up to a whole tick as
    // EnergyConsumption's own exact-boundary test does) lands temperature_k
    // at or just past the limit and triggers exactly one OverheatStarted
    // transition that locks out can_scan/can_thrust, matching the
    // ScanCommand/allocate_power capability-gating pattern.
    {
        SimulationCore overheat_core;
        const double capacity_w = overheat_core.snapshot().power_capacity_w;
        const double thermal_capacity = overheat_core.snapshot().thermal_capacity_j_per_k;
        const double ambient = overheat_core.snapshot().ambient_temperature_k;
        const double cooling_w_per_k = overheat_core.snapshot().passive_cooling_w_per_k;
        const double max_temp = overheat_core.snapshot().max_operating_temperature_k;

        overheat_core.allocate_power(everward::simulation::PowerSubsystem::Propulsion, capacity_w);
        (void)overheat_core.drain_events();

        const double equilibrium_k = ambient + capacity_w / cooling_w_per_k;
        const double decay_rate_per_s = cooling_w_per_k / thermal_capacity;
        const double crossing_seconds =
            -std::log((max_temp - equilibrium_k) / (ambient - equilibrium_k)) / decay_rate_per_s;
        const auto crossing_ticks =
            static_cast<std::int64_t>(std::ceil(crossing_seconds * SimulationClock::TicksPerSecond));

        assert(overheat_core.snapshot().can_scan);
        assert(overheat_core.snapshot().can_thrust);

        overheat_core.advance_wall_ticks(crossing_ticks);
        assert(overheat_core.snapshot().temperature_k >= max_temp);
        assert(overheat_core.snapshot().is_overheated);
        assert(!overheat_core.snapshot().can_scan);
        assert(!overheat_core.snapshot().can_thrust);

        auto crossing_events = overheat_core.drain_events();
        std::size_t overheat_started_count = 0;
        for (const auto& event : crossing_events) {
            if (event.type == everward::simulation::DomainEventType::OverheatStarted) {
                ++overheat_started_count;
            }
        }
        assert(overheat_started_count == 1);

        // While overheated, scanning and thrust commands are rejected just
        // like any other capability-gated command.
        bool scan_rejected = false;
        try {
            overheat_core.start_scan("asteroid-1", 10.0);
        } catch (const std::runtime_error&) {
            scan_rejected = true;
        }
        assert(scan_rejected);

        bool thrust_rejected = false;
        try {
            overheat_core.set_velocity_mps(Vector3d{1.0, 0.0, 0.0});
        } catch (const std::runtime_error&) {
            thrust_rejected = true;
        }
        assert(thrust_rejected);

        // Remaining above the limit does not re-emit OverheatStarted: the
        // event marks the crossing transition, not a steady overheated state.
        overheat_core.advance_wall_ticks(SimulationClock::TicksPerSecond);
        auto steady_state_events = overheat_core.drain_events();
        for (const auto& event : steady_state_events) {
            assert(event.type != everward::simulation::DomainEventType::OverheatStarted);
        }
    }

    // OverheatResponse: recovery. Deallocating power lets temperature_k decay
    // back toward ambient; once it drops back below
    // max_operating_temperature_k, is_overheated clears exactly once via
    // OverheatEnded and can_scan/can_thrust are restored.
    {
        SimulationCore overheat_core;
        overheat_core.allocate_power(everward::simulation::PowerSubsystem::Propulsion,
                                      overheat_core.snapshot().power_capacity_w);
        overheat_core.advance_wall_ticks(SimulationClock::TicksPerSecond * 400000);
        assert(overheat_core.snapshot().is_overheated);
        (void)overheat_core.drain_events();

        overheat_core.allocate_power(everward::simulation::PowerSubsystem::Propulsion, 0.0);
        (void)overheat_core.drain_events();

        overheat_core.advance_wall_ticks(SimulationClock::TicksPerSecond * 400000);
        assert(overheat_core.snapshot().temperature_k < overheat_core.snapshot().max_operating_temperature_k);
        assert(!overheat_core.snapshot().is_overheated);
        assert(overheat_core.snapshot().can_scan);
        assert(overheat_core.snapshot().can_thrust);

        auto events = overheat_core.drain_events();
        std::size_t overheat_ended_count = 0;
        for (const auto& event : events) {
            if (event.type == everward::simulation::DomainEventType::OverheatEnded) {
                ++overheat_ended_count;
            }
        }
        assert(overheat_ended_count == 1);
    }

    // OverheatResponse: set_max_operating_temperature_k validation. Zero and
    // negative thresholds are rejected as not physically meaningful; the
    // probe's existing threshold is left untouched by a rejected call.
    {
        SimulationCore validation_core;
        const double original_threshold = validation_core.snapshot().max_operating_temperature_k;

        bool zero_threw = false;
        try {
            validation_core.set_max_operating_temperature_k(0.0);
        } catch (const std::invalid_argument&) {
            zero_threw = true;
        }
        assert(zero_threw);

        bool negative_threw = false;
        try {
            validation_core.set_max_operating_temperature_k(-1.0);
        } catch (const std::invalid_argument&) {
            negative_threw = true;
        }
        assert(negative_threw);

        assert(nearly_equal(validation_core.snapshot().max_operating_temperature_k, original_threshold));
    }

    // OverheatResponse: exact-equality boundary. Closes the standing gap
    // named in the 2026-08-23 post-NDEBUG-fix mutation audit
    // (ERROR_RESOLUTION_LEDGER.md): the crossing test above always overshoots
    // max_operating_temperature_k by construction (std::ceil-rounded ticks),
    // so it cannot distinguish integrate_overheat_response()'s `>=` from a
    // weakened `>` at exact equality. Rather than trying to land the
    // closed-form thermal integration bit-exactly on a moving target, this
    // holds temperature_k exactly fixed (zero allocated power leaves it
    // unchanged — delta-from-equilibrium is exactly zero, so no floating-
    // point drift is possible) and moves max_operating_temperature_k to meet
    // it exactly via the new set_max_operating_temperature_k() hook.
    {
        SimulationCore boundary_core;
        const double starting_temperature_k = boundary_core.snapshot().temperature_k;
        boundary_core.set_max_operating_temperature_k(starting_temperature_k);
        assert(!boundary_core.snapshot().is_overheated);
        assert(boundary_core.snapshot().can_scan);
        assert(boundary_core.snapshot().can_thrust);

        boundary_core.advance_wall_ticks(1);

        // temperature_k must not have drifted at all: zero allocated power
        // means heating_w is zero, and the probe already starts at its own
        // ambient baseline, so equilibrium_k equals starting_temperature_k
        // and the exponential term is multiplied by an exact-zero delta.
        assert(boundary_core.snapshot().temperature_k == starting_temperature_k);

        // At exact equality, `>=` must trigger the lockout; a weakened `>`
        // would not, since temperature_k is not strictly greater than the
        // threshold.
        assert(boundary_core.snapshot().is_overheated);
        assert(!boundary_core.snapshot().can_scan);
        assert(!boundary_core.snapshot().can_thrust);

        std::size_t overheat_started_count = 0;
        for (const auto& event : boundary_core.drain_events()) {
            if (event.type == everward::simulation::DomainEventType::OverheatStarted) {
                ++overheat_started_count;
            }
        }
        assert(overheat_started_count == 1);
    }

    // EnergyDepletionResponse: no-op case. With no allocated power,
    // stored_energy_j never reaches zero, so is_energy_depleted stays false
    // and can_scan/can_thrust remain available (mirrors OverheatResponse's
    // own no-op case).
    {
        SimulationCore depletion_core;
        depletion_core.advance_wall_ticks(SimulationClock::TicksPerSecond * 10);
        assert(!depletion_core.snapshot().is_energy_depleted);
        assert(depletion_core.snapshot().can_scan);
        assert(depletion_core.snapshot().can_thrust);
    }

    // EnergyDepletionResponse: happy path. Advancing exactly to the point
    // stored_energy_j is drawn down to zero (the same closed-form
    // watts * seconds accounting EnergyConsumption's own boundary test
    // uses, rounded up to a whole tick) sets is_energy_depleted, locks out
    // can_scan/can_thrust via the same capability derivation the overheat
    // response uses, and causes scan/thrust commands to be rejected, even
    // though temperature_k has not come anywhere near
    // max_operating_temperature_k in this scenario. Deliberately allocates
    // a modest 100 W (not the full power_capacity_w) so this test stays
    // isolated to the energy-depletion transition alone, for the same
    // equilibrium-below-threshold reason documented on EnergyConsumption's
    // boundary case above.
    {
        SimulationCore depletion_core;
        depletion_core.allocate_power(everward::simulation::PowerSubsystem::Computation, 100.0);
        (void)depletion_core.drain_events();

        const double capacity_w = 100.0;
        const double initial_energy = depletion_core.snapshot().stored_energy_j;
        const double exact_depletion_seconds = initial_energy / capacity_w;
        const auto exact_depletion_ticks =
            static_cast<std::int64_t>(std::ceil(exact_depletion_seconds * SimulationClock::TicksPerSecond));

        assert(depletion_core.snapshot().can_scan);
        assert(depletion_core.snapshot().can_thrust);

        depletion_core.advance_wall_ticks(exact_depletion_ticks);
        assert(nearly_equal(depletion_core.snapshot().stored_energy_j, 0.0, 1e-3));
        assert(depletion_core.snapshot().is_energy_depleted);
        assert(!depletion_core.snapshot().can_scan);
        assert(!depletion_core.snapshot().can_thrust);
        assert(!depletion_core.snapshot().is_overheated);

        bool scan_rejected = false;
        try {
            depletion_core.start_scan("asteroid-1", 10.0);
        } catch (const std::runtime_error&) {
            scan_rejected = true;
        }
        assert(scan_rejected);

        bool thrust_rejected = false;
        try {
            depletion_core.set_velocity_mps(Vector3d{1.0, 0.0, 0.0});
        } catch (const std::runtime_error&) {
            thrust_rejected = true;
        }
        assert(thrust_rejected);
    }

    // EnergyDepletionResponse / OverheatResponse interaction: when both
    // lockout causes are active at once and only one clears, capabilities
    // must stay locked rather than being wrongly restored by the recovering
    // cause. Sustained maximum allocated power drives the probe into both
    // is_overheated and is_energy_depleted; deallocating power then lets
    // temperature_k decay back below max_operating_temperature_k (firing
    // OverheatEnded) while stored_energy_j remains permanently at zero
    // (this probe's default energy_generation_w is 0.0, so there is no
    // active recharge source in this scenario — see the dedicated
    // EnergyGeneration recovery test above for the case where one exists),
    // so can_scan/can_thrust must remain false throughout.
    {
        SimulationCore combined_core;
        combined_core.allocate_power(everward::simulation::PowerSubsystem::Propulsion,
                                      combined_core.snapshot().power_capacity_w);
        // 700,000s comfortably exceeds both the ~666,667s energy-depletion
        // time (5.0e8 J / 750 W) and the much shorter overheat-crossing time
        // at this same sustained maximum wattage, so both lockout causes are
        // active by the time this call returns.
        combined_core.advance_wall_ticks(SimulationClock::TicksPerSecond * 700000);
        assert(combined_core.snapshot().is_overheated);
        assert(combined_core.snapshot().is_energy_depleted);
        assert(!combined_core.snapshot().can_scan);
        assert(!combined_core.snapshot().can_thrust);
        (void)combined_core.drain_events();

        combined_core.allocate_power(everward::simulation::PowerSubsystem::Propulsion, 0.0);
        (void)combined_core.drain_events();

        // 1,000,000s of passive cooling from here comfortably decays
        // temperature_k back below max_operating_temperature_k (the
        // analogous OverheatResponse recovery test only needed 400,000s
        // starting from just above the threshold; this scenario starts much
        // hotter, closer to the sustained-power equilibrium, so it needs
        // more cooling time to cross back down).
        combined_core.advance_wall_ticks(SimulationClock::TicksPerSecond * 1000000);
        assert(combined_core.snapshot().temperature_k < combined_core.snapshot().max_operating_temperature_k);
        assert(!combined_core.snapshot().is_overheated);

        // The overheat side recovered (and fired OverheatEnded exactly once,
        // matching OverheatResponse's own recovery test), but energy
        // depletion is still active, so capabilities must remain locked.
        auto events = combined_core.drain_events();
        std::size_t overheat_ended_count = 0;
        for (const auto& event : events) {
            assert(event.type != everward::simulation::DomainEventType::EnergyDepleted);
            if (event.type == everward::simulation::DomainEventType::OverheatEnded) {
                ++overheat_ended_count;
            }
        }
        assert(overheat_ended_count == 1);

        assert(combined_core.snapshot().is_energy_depleted);
        assert(nearly_equal(combined_core.snapshot().stored_energy_j, 0.0));
        assert(!combined_core.snapshot().can_scan);
        assert(!combined_core.snapshot().can_thrust);

        bool scan_still_rejected = false;
        try {
            combined_core.start_scan("asteroid-1", 10.0);
        } catch (const std::runtime_error&) {
            scan_still_rejected = true;
        }
        assert(scan_still_rejected);
    }

    // EnergyGeneration: validation. Negative generation is rejected,
    // mirroring allocate_power's own non-negative watts validation, and
    // leaves energy_generation_w at its default 0.0.
    {
        SimulationCore generation_core;

        bool negative_watts_threw = false;
        try {
            generation_core.set_energy_generation_w(-1.0);
        } catch (const std::invalid_argument&) {
            negative_watts_threw = true;
        }
        assert(negative_watts_threw);
        assert(nearly_equal(generation_core.snapshot().energy_generation_w, 0.0));
    }

    // EnergyGeneration: exact no-op when generation exactly offsets allocated
    // consumption. The net rate is precisely zero, so stored_energy_j does
    // not move even as simulated time advances, and neither EnergyDepleted
    // nor EnergyRestored fires.
    {
        SimulationCore balanced_core;
        balanced_core.set_energy_generation_w(100.0);
        balanced_core.allocate_power(everward::simulation::PowerSubsystem::Computation, 100.0);
        (void)balanced_core.drain_events();
        const double initial_energy = balanced_core.snapshot().stored_energy_j;

        balanced_core.advance_wall_ticks(SimulationClock::TicksPerSecond * 10);
        assert(nearly_equal(balanced_core.snapshot().stored_energy_j, initial_energy));

        auto events = balanced_core.drain_events();
        for (const auto& event : events) {
            assert(event.type != everward::simulation::DomainEventType::EnergyDepleted);
            assert(event.type != everward::simulation::DomainEventType::EnergyRestored);
        }
    }

    // EnergyGeneration: recovery. Draws stored_energy_j to zero with
    // generation below consumption (mirrors EnergyConsumption's own boundary
    // case, net-drain accounted), locking out can_scan/can_thrust via
    // is_energy_depleted, then drops consumption to zero so the same passive
    // generation that could not keep up now recharges stored_energy_j back
    // above zero: is_energy_depleted clears, can_scan/can_thrust are
    // restored, and EnergyRestored fires exactly once. This is the recovery
    // path the prior slice's EnergyDepletionResponse interaction test
    // explicitly named as not existing yet.
    {
        SimulationCore recovery_core;
        recovery_core.set_energy_generation_w(20.0);
        recovery_core.allocate_power(everward::simulation::PowerSubsystem::Computation, 100.0);
        (void)recovery_core.drain_events();

        const double net_drain_w = 100.0 - 20.0;
        const double initial_energy = recovery_core.snapshot().stored_energy_j;
        const double exact_depletion_seconds = initial_energy / net_drain_w;
        const auto exact_depletion_ticks =
            static_cast<std::int64_t>(std::ceil(exact_depletion_seconds * SimulationClock::TicksPerSecond));

        recovery_core.advance_wall_ticks(exact_depletion_ticks);
        assert(nearly_equal(recovery_core.snapshot().stored_energy_j, 0.0, 1e-3));
        assert(recovery_core.snapshot().is_energy_depleted);
        assert(!recovery_core.snapshot().can_scan);
        assert(!recovery_core.snapshot().can_thrust);

        auto depletion_events = recovery_core.drain_events();
        bool saw_energy_depleted = false;
        for (const auto& event : depletion_events) {
            assert(event.type != everward::simulation::DomainEventType::EnergyRestored);
            if (event.type == everward::simulation::DomainEventType::EnergyDepleted) {
                saw_energy_depleted = true;
            }
        }
        assert(saw_energy_depleted);

        // Dropping allocated power to zero leaves only the passive
        // generation source active: net rate is now +20 W, so
        // stored_energy_j recharges from the exact zero clamp above.
        recovery_core.allocate_power(everward::simulation::PowerSubsystem::Computation, 0.0);
        (void)recovery_core.drain_events();

        recovery_core.advance_wall_ticks(SimulationClock::TicksPerSecond);
        assert(nearly_equal(recovery_core.snapshot().stored_energy_j, 20.0));
        assert(!recovery_core.snapshot().is_energy_depleted);
        assert(recovery_core.snapshot().can_scan);
        assert(recovery_core.snapshot().can_thrust);

        auto recovery_events = recovery_core.drain_events();
        std::size_t energy_restored_count = 0;
        for (const auto& event : recovery_events) {
            if (event.type == everward::simulation::DomainEventType::EnergyRestored) {
                ++energy_restored_count;
            }
        }
        assert(energy_restored_count == 1);

        // Continuing to advance while net-positive does not re-emit
        // EnergyRestored: the event marks the 0 -> > 0 transition, not a
        // steady recharging state.
        recovery_core.advance_wall_ticks(SimulationClock::TicksPerSecond);
        auto steady_state_events = recovery_core.drain_events();
        for (const auto& event : steady_state_events) {
            assert(event.type != everward::simulation::DomainEventType::EnergyRestored);
        }
    }

    // EnergyGeneration: clamps at energy_capacity_j rather than charging past
    // it, mirroring the existing clamp-at-zero floor for depletion. An
    // absurdly high generation rate (equal to the whole energy_capacity_j,
    // i.e. a full recharge in under a second) makes the saturation
    // deterministic well within this test's short elapsed time.
    {
        SimulationCore capacity_core;
        const double capacity_j = capacity_core.snapshot().energy_capacity_j;
        capacity_core.set_energy_generation_w(capacity_j);

        capacity_core.advance_wall_ticks(SimulationClock::TicksPerSecond * 10);
        assert(nearly_equal(capacity_core.snapshot().stored_energy_j, capacity_j));
        assert(!capacity_core.snapshot().is_energy_depleted);

        // Remaining saturated across further steps does not overshoot past
        // energy_capacity_j or re-emit EnergyRestored (stored_energy_j was
        // already positive before this call, so no 0 -> > 0 transition
        // occurs).
        capacity_core.advance_wall_ticks(SimulationClock::TicksPerSecond * 10);
        assert(nearly_equal(capacity_core.snapshot().stored_energy_j, capacity_j));
        auto events = capacity_core.drain_events();
        for (const auto& event : events) {
            assert(event.type != everward::simulation::DomainEventType::EnergyRestored);
            assert(event.type != everward::simulation::DomainEventType::EnergyDepleted);
        }
    }

    // CanonicalProbe: make_canonical_ev0001() configures the canonical
    // EV-0001 probe's real hardware loadout (currently just its passive
    // generation source) without disturbing the bare SimulationCore()
    // default every other test in this file relies on.
    {
        // The bare default stays exactly generation-free.
        SimulationCore bare_core;
        assert(nearly_equal(bare_core.snapshot().energy_generation_w, 0.0));

        SimulationCore canonical_core = SimulationCore::make_canonical_ev0001();
        assert(canonical_core.snapshot().probe_id == "EV-0001");
        assert(canonical_core.tick() == 0);
        assert(nearly_equal(canonical_core.snapshot().energy_generation_w,
                             SimulationCore::kCanonicalEv0001EnergyGenerationW));
        assert(canonical_core.snapshot().energy_generation_w > 0.0);

        // The generation source is genuinely wired into the same energy
        // balance every other EnergyGeneration test exercises: with nothing
        // allocated, stored_energy_j rises by exactly generation_w * seconds.
        const double initial_energy = canonical_core.snapshot().stored_energy_j;
        canonical_core.advance_wall_ticks(SimulationClock::TicksPerSecond * 10);
        const double expected_energy =
            initial_energy + SimulationCore::kCanonicalEv0001EnergyGenerationW * 10.0;
        assert(nearly_equal(canonical_core.snapshot().stored_energy_j, expected_energy));

        auto events = canonical_core.drain_events();
        for (const auto& event : events) {
            assert(event.type != everward::simulation::DomainEventType::EnergyDepleted);
        }
    }

    // SubsystemOperationalState: every failed subsystem immediately sheds
    // its allocation, rejects positive reallocation, and can be restored.
    // Repeating the same state is a no-op rather than duplicating events.
    {
        for (const auto subsystem : {everward::simulation::PowerSubsystem::Sensors,
                                     everward::simulation::PowerSubsystem::Propulsion,
                                     everward::simulation::PowerSubsystem::Computation,
                                     everward::simulation::PowerSubsystem::Thermal}) {
            SimulationCore component_core;
            component_core.allocate_power(subsystem, 50.0);
            (void)component_core.drain_events();
            assert(nearly_equal(component_core.total_power_allocated_w(), 50.0));

            component_core.set_subsystem_operational(subsystem, false);
            assert(nearly_equal(component_core.total_power_allocated_w(), 0.0));

            bool allocation_rejected = false;
            try {
                component_core.allocate_power(subsystem, 1.0);
            } catch (const std::runtime_error&) {
                allocation_rejected = true;
            }
            assert(allocation_rejected);

            auto failure_events = component_core.drain_events();
            assert(failure_events.size() == 1);
            assert(failure_events.front().type ==
                   everward::simulation::DomainEventType::SubsystemOperationalStateChanged);

            component_core.set_subsystem_operational(subsystem, false);
            assert(component_core.drain_events().empty());

            component_core.set_subsystem_operational(subsystem, true);
            component_core.allocate_power(subsystem, 1.0);
            assert(nearly_equal(component_core.total_power_allocated_w(), 1.0));
        }
    }

    // SubsystemOperationalState: command ownership stays granular. Sensor
    // failure blocks scans but leaves propulsion available; propulsion
    // failure blocks movement but leaves scanning available.
    {
        SimulationCore sensor_core;
        sensor_core.set_subsystem_operational(everward::simulation::PowerSubsystem::Sensors, false);
        assert(!sensor_core.snapshot().sensors_operational);
        assert(!sensor_core.snapshot().can_scan);
        assert(sensor_core.snapshot().can_thrust);

        bool scan_rejected = false;
        try {
            sensor_core.start_scan("asteroid-1", 1.0);
        } catch (const std::runtime_error&) {
            scan_rejected = true;
        }
        assert(scan_rejected);
        sensor_core.set_velocity_mps(Vector3d{1.0, 0.0, 0.0});

        SimulationCore propulsion_core;
        propulsion_core.set_subsystem_operational(everward::simulation::PowerSubsystem::Propulsion, false);
        assert(propulsion_core.snapshot().can_scan);
        assert(!propulsion_core.snapshot().can_thrust);
        propulsion_core.start_scan("asteroid-1", 1.0);

        bool thrust_rejected = false;
        try {
            propulsion_core.set_velocity_mps(Vector3d{1.0, 0.0, 0.0});
        } catch (const std::runtime_error&) {
            thrust_rejected = true;
        }
        assert(thrust_rejected);
    }

    // SubsystemOperationalState: a sensor failure also pauses an already
    // active scan. The authoritative target and remaining duration survive
    // the lockout, no false ScanCompleted event is emitted, and restoring
    // the sensors resumes the same scan from the preserved progress point.
    {
        SimulationCore interrupted_scan_core;
        interrupted_scan_core.start_scan("asteroid-1", 2.0);
        (void)interrupted_scan_core.drain_events();

        interrupted_scan_core.advance_wall_ticks(SimulationClock::TicksPerSecond / 2);
        assert(nearly_equal(interrupted_scan_core.snapshot().scan_remaining_s, 1.5));
        (void)interrupted_scan_core.drain_events();

        interrupted_scan_core.set_subsystem_operational(
            everward::simulation::PowerSubsystem::Sensors, false);
        (void)interrupted_scan_core.drain_events();
        interrupted_scan_core.advance_wall_ticks(SimulationClock::TicksPerSecond * 5);

        assert(interrupted_scan_core.snapshot().is_scanning);
        assert(interrupted_scan_core.snapshot().active_scan_target_id == "asteroid-1");
        assert(nearly_equal(interrupted_scan_core.snapshot().scan_remaining_s, 1.5));
        auto paused_events = interrupted_scan_core.drain_events();
        for (const auto& event : paused_events) {
            assert(event.type != everward::simulation::DomainEventType::ScanCompleted);
        }

        interrupted_scan_core.set_subsystem_operational(
            everward::simulation::PowerSubsystem::Sensors, true);
        (void)interrupted_scan_core.drain_events();
        interrupted_scan_core.advance_wall_ticks(
            SimulationClock::TicksPerSecond + SimulationClock::TicksPerSecond / 2);

        assert(!interrupted_scan_core.snapshot().is_scanning);
        auto resumed_events = interrupted_scan_core.drain_events();
        std::size_t scan_completed_count = 0;
        for (const auto& event : resumed_events) {
            if (event.type == everward::simulation::DomainEventType::ScanCompleted) {
                ++scan_completed_count;
            }
        }
        assert(scan_completed_count == 1);
    }

    // SubsystemOperationalState: component recovery does not bypass an
    // independent probe-wide energy lockout. Capability returns only after
    // both the sensor hardware and stored energy have recovered.
    {
        SimulationCore stacked_core;
        stacked_core.set_subsystem_operational(everward::simulation::PowerSubsystem::Sensors, false);
        stacked_core.allocate_power(everward::simulation::PowerSubsystem::Computation, 100.0);
        const auto depletion_ticks = static_cast<std::int64_t>(std::ceil(
            stacked_core.snapshot().stored_energy_j / 100.0 * SimulationClock::TicksPerSecond));
        stacked_core.advance_wall_ticks(depletion_ticks);
        assert(stacked_core.snapshot().is_energy_depleted);
        assert(!stacked_core.snapshot().can_scan);

        stacked_core.set_subsystem_operational(everward::simulation::PowerSubsystem::Sensors, true);
        assert(stacked_core.snapshot().sensors_operational);
        assert(!stacked_core.snapshot().can_scan);

        stacked_core.allocate_power(everward::simulation::PowerSubsystem::Computation, 0.0);
        stacked_core.set_energy_generation_w(20.0);
        stacked_core.advance_wall_ticks(SimulationClock::TicksPerSecond);
        assert(!stacked_core.snapshot().is_energy_depleted);
        assert(stacked_core.snapshot().can_scan);
    }

    // add_stored_material_kg: the sole authoritative mutation boundary for
    // mined/collected material. This must be the same field the Unreal HUD's
    // STORAGE readout reads (ProbeSimulationAdapter.cpp's
    // Telemetry.StorageUsedKilograms = Snapshot.storage_used_kg), so any
    // mining bridge that instead accumulates extracted mass only in its own
    // adapter-side counter leaves that readout permanently at zero.
    {
        SimulationCore storage_core;
        assert(nearly_equal(storage_core.snapshot().storage_used_kg, 0.0));

        storage_core.add_stored_material_kg(5.0);
        assert(nearly_equal(storage_core.snapshot().storage_used_kg, 5.0));

        storage_core.add_stored_material_kg(2.5);
        assert(nearly_equal(storage_core.snapshot().storage_used_kg, 7.5));

        auto storage_events = storage_core.drain_events();
        assert(!storage_events.empty());
        assert(storage_events.back().type == everward::simulation::DomainEventType::MaterialStored);

        bool negative_threw = false;
        try {
            storage_core.add_stored_material_kg(-1.0);
        } catch (const std::invalid_argument&) {
            negative_threw = true;
        }
        assert(negative_threw);
        assert(nearly_equal(storage_core.snapshot().storage_used_kg, 7.5));

        bool non_finite_threw = false;
        try {
            storage_core.add_stored_material_kg(std::numeric_limits<double>::infinity());
        } catch (const std::invalid_argument&) {
            non_finite_threw = true;
        }
        assert(non_finite_threw);

        bool over_capacity_threw = false;
        try {
            storage_core.add_stored_material_kg(storage_core.snapshot().storage_capacity_kg);
        } catch (const std::runtime_error&) {
            over_capacity_threw = true;
        }
        assert(over_capacity_threw);
        assert(nearly_equal(storage_core.snapshot().storage_used_kg, 7.5));

        // Filling exactly to capacity is accepted, not just anything below it.
        SimulationCore full_core;
        full_core.add_stored_material_kg(full_core.snapshot().storage_capacity_kg);
        assert(nearly_equal(
            full_core.snapshot().storage_used_kg, full_core.snapshot().storage_capacity_kg));
    }

    // material_inventory_kg: per-material breakdown of storage_used_kg. Must
    // stay in exact sync with the aggregate so it can be trusted for a future
    // inventory readout without inventing a second, divergent notion of what
    // is stored.
    {
        SimulationCore inventory_core;
        assert(inventory_core.material_inventory_kg().empty());

        // Default material id matches ResourceDeposit's own default so an
        // unspecified caller and an unspecified deposit agree.
        inventory_core.add_stored_material_kg(4.0);
        assert(inventory_core.material_inventory_kg().size() == 1);
        assert(nearly_equal(inventory_core.material_inventory_kg().at("raw_regolith"), 4.0));

        inventory_core.add_stored_material_kg(3.0, "iron_bearing_silicate_regolith");
        assert(inventory_core.material_inventory_kg().size() == 2);
        assert(nearly_equal(inventory_core.material_inventory_kg().at("raw_regolith"), 4.0));
        assert(nearly_equal(
            inventory_core.material_inventory_kg().at("iron_bearing_silicate_regolith"), 3.0));
        assert(nearly_equal(inventory_core.snapshot().storage_used_kg, 7.0));

        // Adding more of an already-tracked material accumulates rather than
        // overwriting or creating a duplicate entry.
        inventory_core.add_stored_material_kg(1.0, "raw_regolith");
        assert(inventory_core.material_inventory_kg().size() == 2);
        assert(nearly_equal(inventory_core.material_inventory_kg().at("raw_regolith"), 5.0));

        bool empty_material_id_threw = false;
        try {
            inventory_core.add_stored_material_kg(1.0, "");
        } catch (const std::invalid_argument&) {
            empty_material_id_threw = true;
        }
        assert(empty_material_id_threw);

        // Consumption depletes deterministically in ascending material_id
        // order: "iron_bearing_silicate_regolith" sorts before "raw_regolith",
        // so it is drained first, then the remainder is taken from
        // "raw_regolith".
        inventory_core.consume_stored_material_kg(4.0);
        assert(nearly_equal(inventory_core.snapshot().storage_used_kg, 4.0));
        assert(inventory_core.material_inventory_kg().size() == 1);
        assert(!inventory_core.material_inventory_kg().contains("iron_bearing_silicate_regolith"));
        assert(nearly_equal(inventory_core.material_inventory_kg().at("raw_regolith"), 4.0));

        // Draining a material exactly to zero removes its entry entirely
        // rather than leaving a stale zero-kilogram record.
        inventory_core.consume_stored_material_kg(4.0);
        assert(nearly_equal(inventory_core.snapshot().storage_used_kg, 0.0));
        assert(inventory_core.material_inventory_kg().empty());
    }

    // Named-material consume_stored_material_kg(material_id, kilograms)
    // (Slice 12 remainder, issue #274): the atomic authoritative boundary a
    // caller uses when it must draw from one specific material rather than
    // whatever the generic overload's deterministic ascending-order draw
    // happens to pick.
    {
        SimulationCore named_core;
        named_core.add_stored_material_kg(5.0, "iron_bearing_silicate_regolith");
        named_core.add_stored_material_kg(3.0, "carbonaceous_regolith");
        assert(nearly_equal(named_core.snapshot().storage_used_kg, 8.0));

        // Success: draws only from the named material, leaves the other
        // material's balance and the aggregate exactly consistent.
        const auto depleted = named_core.consume_stored_material_kg("iron_bearing_silicate_regolith", 2.0);
        assert(depleted.size() == 1);
        assert(nearly_equal(depleted.at("iron_bearing_silicate_regolith"), 2.0));
        assert(nearly_equal(named_core.snapshot().storage_used_kg, 6.0));
        assert(nearly_equal(
            named_core.material_inventory_kg().at("iron_bearing_silicate_regolith"), 3.0));
        assert(nearly_equal(named_core.material_inventory_kg().at("carbonaceous_regolith"), 3.0));

        // Insufficient: the named material exists but not enough of it. Fails
        // closed with no mutation at all -- not even a partial draw of the
        // 3.0 kg that is actually available.
        bool insufficient_threw = false;
        try {
            named_core.consume_stored_material_kg("iron_bearing_silicate_regolith", 100.0);
        } catch (const std::runtime_error&) {
            insufficient_threw = true;
        }
        assert(insufficient_threw);
        assert(nearly_equal(named_core.snapshot().storage_used_kg, 6.0));
        assert(nearly_equal(
            named_core.material_inventory_kg().at("iron_bearing_silicate_regolith"), 3.0));

        // Wrong material: plenty of total storage exists (via
        // carbonaceous_regolith), but not under the requested id. Must not
        // silently substitute a different material to make up the shortfall.
        bool wrong_material_threw = false;
        try {
            named_core.consume_stored_material_kg("raw_regolith", 1.0);
        } catch (const std::runtime_error&) {
            wrong_material_threw = true;
        }
        assert(wrong_material_threw);
        assert(nearly_equal(named_core.snapshot().storage_used_kg, 6.0));
        assert(!named_core.material_inventory_kg().contains("raw_regolith"));
        assert(nearly_equal(named_core.material_inventory_kg().at("carbonaceous_regolith"), 3.0));

        // Invalid request (empty material id / non-positive kilograms) also
        // fails closed with no partial mutation.
        bool invalid_threw = false;
        try {
            named_core.consume_stored_material_kg("", 1.0);
        } catch (const std::invalid_argument&) {
            invalid_threw = true;
        }
        assert(invalid_threw);
        assert(nearly_equal(named_core.snapshot().storage_used_kg, 6.0));

        // Draining a named material exactly to its available balance removes
        // its entry entirely, matching the generic overload's behavior, and
        // leaves the untouched material exactly as it was.
        const auto exhausted = named_core.consume_stored_material_kg("iron_bearing_silicate_regolith", 3.0);
        assert(nearly_equal(exhausted.at("iron_bearing_silicate_regolith"), 3.0));
        assert(!named_core.material_inventory_kg().contains("iron_bearing_silicate_regolith"));
        assert(nearly_equal(named_core.material_inventory_kg().at("carbonaceous_regolith"), 3.0));
        assert(nearly_equal(named_core.snapshot().storage_used_kg, 3.0));
    }

    // Slice 9 foundation: with no planetary body registered (the default),
    // advancing ticks must be byte-for-byte identical to every existing
    // deep-space scenario -- gravity is strictly opt-in.
    {
        SimulationCore no_gravity_core;
        assert(!no_gravity_core.planetary_body().has_value());
        no_gravity_core.set_velocity_mps(Vector3d{10.0, 0.0, 0.0});
        no_gravity_core.advance_wall_ticks(SimulationClock::TicksPerSecond);
        assert(nearly_equal(no_gravity_core.snapshot().velocity_mps.x, 10.0));
        assert(nearly_equal(no_gravity_core.snapshot().position_m.x, 10.0));
    }

    // Registering a planetary body must fail closed on invalid fields rather
    // than silently accepting nonsensical gravity.
    {
        SimulationCore validation_core;
        bool empty_id_threw = false;
        try {
            validation_core.set_planetary_body(SphericalPlanetaryBody{"", {}, 1.0, {}, 1.0});
        } catch (const std::invalid_argument&) {
            empty_id_threw = true;
        }
        assert(empty_id_threw);

        bool non_positive_radius_threw = false;
        try {
            validation_core.set_planetary_body(SphericalPlanetaryBody{"moon", {}, 0.0, {}, 1.0});
        } catch (const std::invalid_argument&) {
            non_positive_radius_threw = true;
        }
        assert(non_positive_radius_threw);

        bool negative_mu_threw = false;
        try {
            validation_core.set_planetary_body(SphericalPlanetaryBody{"moon", {}, 1.0, {}, -1.0});
        } catch (const std::invalid_argument&) {
            negative_mu_threw = true;
        }
        assert(negative_mu_threw);
        assert(!validation_core.planetary_body().has_value());
    }

    // A registered body's gravity accelerates the probe toward its center
    // each tick, matching the closed-form Newtonian point-mass result
    // gravitational_acceleration() itself already proves deterministic.
    {
        SimulationCore gravity_core;
        const SphericalPlanetaryBody moon{
            "test-moon", Vector3d{0.0, 0.0, -1'000.0}, 200.0, Vector3d{}, 4.0e6};
        gravity_core.set_planetary_body(moon);
        assert(gravity_core.planetary_body().has_value());
        assert(gravity_core.planetary_body()->body_id == "test-moon");

        const double seconds = 1.0;
        gravity_core.advance_wall_ticks(SimulationClock::TicksPerSecond);
        // The moon sits 1000 m in -z from the probe's starting position, so
        // Newtonian point-mass attraction (mu / distance^2, directed toward
        // the moon's center) pulls velocity.z negative.
        const double expected_az = -moon.gravitational_parameter_m3_s2 / (1'000.0 * 1'000.0);
        assert(nearly_equal(gravity_core.snapshot().velocity_mps.z, expected_az * seconds, 1e-6));
        assert(gravity_core.snapshot().velocity_mps.z < 0.0);
        assert(nearly_equal(gravity_core.snapshot().position_m.x, 0.0));
        assert(nearly_equal(gravity_core.snapshot().position_m.y, 0.0));

        gravity_core.clear_planetary_body();
        assert(!gravity_core.planetary_body().has_value());
        const double velocity_after_clear = gravity_core.snapshot().velocity_mps.z;
        gravity_core.advance_wall_ticks(SimulationClock::TicksPerSecond);
        assert(nearly_equal(gravity_core.snapshot().velocity_mps.z, velocity_after_clear));
    }

    std::cout << "Everward simulation core tests passed\n";
    // Slice 11: passive observations use an explicit authoritative boundary
    // and accumulate supplied evidence without fabricating a classification.
    {
        SimulationCore core;
        core.record_passive_observation("passive-target", 5.0, 0.10, 0.25);
        core.record_passive_observation("passive-target", 7.0, 0.15, 0.40);
        const auto knowledge = core.target_knowledge_state("passive-target");
        assert(knowledge.has_value());
        assert(knowledge->level == KnowledgeLevel::Observed);
        assert(knowledge->passive_observation_s == 12.0);
        assert(knowledge->active_scan_s == 0.0);
        assert(knowledge->confidence == 0.25);
        assert(knowledge->best_instrument_resolution == 0.40);
        assert(knowledge->classification.empty());
    }

    // The deployable arrays, as the RUNTIME drives them. Everything above proves the maths; this proves
    // the probe actually uses it.
    {
        using everward::simulation::SolarArray;
        using everward::simulation::SolarEnvironment;
        using everward::simulation::mark1_solar_array;

        SimulationCore core;

        // Inert until fitted: a bare core must keep its exact generation-free baseline, which every
        // existing timing test depends on.
        assert(core.solar_generation_w() == 0.0);
        const auto rest = core.snapshot().compound_collision_envelope;
        assert(rest.samples[rest.kArraySampleA].local_center_m.z > 2.3);    // dorsal, top
        assert(rest.samples[rest.kArraySampleB].local_center_m.z < -2.3);   // ventral, bottom

        SolarArray dorsal = mark1_solar_array();
        dorsal.local_normal = {0.0, 0.0, 1.0};
        SolarArray ventral = mark1_solar_array();
        ventral.local_normal = {0.0, 0.0, 1.0};
        core.fit_solar_arrays(dorsal, ventral);

        SolarEnvironment env{};
        env.irradiance_w_per_m2 = everward::simulation::kSolarConstantWPerM2;
        env.sun_direction = {0.0, 1.0, 0.0};   // off the beam: the arrays must turn to reach it
        core.set_solar_environment(env);

        // Fitted but not yet advanced, the panels are still edge-on and make nothing.
        assert(core.solar_generation_w() == 0.0);

        for (int i = 0; i < 600; ++i) {
            core.advance_wall_ticks(SimulationClock::TicksPerSecond / 60);
        }

        // They turned, they are making power, and both motors ran.
        assert(core.solar_generation_w() > 0.0);
        assert(core.solar_array_dorsal().gimbal_tracking);
        assert(core.solar_array_ventral().gimbal_tracking);

        // The collision samples went with them. This is the whole point of a dynamic envelope: the
        // arrays are no longer top and bottom, so neither are the spheres that guard them.
        const auto turned = core.snapshot().compound_collision_envelope;
        const auto& a = turned.samples[turned.kArraySampleA].local_center_m;
        assert(std::fabs(a.y) > 2.0);    // swung onto the lateral axis, following the star
        assert(std::fabs(a.z) < 1.0);
        // Still the same distance from the axis: turning an array does not resize it.
        assert(std::fabs(std::sqrt(a.y * a.y + a.z * a.z) - turned.kArrayOffsetM) < 1e-9);

        // Tracking moved the panels and NOTHING else. Attitude belongs to the thrusters alone, so a
        // probe that spent ten seconds chasing the sun has not drifted a millimetre.
        assert(core.snapshot().attitude_degrees.yaw == 0.0);
        assert(core.snapshot().attitude_degrees.pitch == 0.0);
        assert(core.snapshot().attitude_degrees.roll == 0.0);
        assert(core.snapshot().velocity_mps.x == 0.0);
        assert(core.snapshot().velocity_mps.y == 0.0);
        assert(core.snapshot().velocity_mps.z == 0.0);

        // Stowing one array halves nothing silently: the other keeps working, and the stowed one stops
        // reporting itself as tracking. Independently replaceable hardware behaves independently.
        SolarArray stowed = dorsal;
        stowed.deployed = false;
        core.fit_solar_arrays(stowed, core.solar_array_ventral());
        for (int i = 0; i < 60; ++i) {
            core.advance_wall_ticks(SimulationClock::TicksPerSecond / 60);
        }
        assert(!core.solar_array_dorsal().gimbal_tracking);
        assert(core.solar_array_ventral().gimbal_tracking);
        assert(core.solar_generation_w() > 0.0);
    }

    return 0;
}
