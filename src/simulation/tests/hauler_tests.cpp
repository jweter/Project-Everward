// Hauler Mk I (docs/HAULER_MK1.md): the gas a trip costs, the passes it waits for, what it brings.
#include "everward/simulation/hauler.hpp"
#undef NDEBUG
#include <cassert>
#include <cmath>
#include <cstdio>

using namespace everward::simulation;
namespace {
constexpr double g = 0.12;
struct Up { double probe_gas = 85.0, jar = 0.0, plate = 200.0; bool joined = true; };
struct Told { double seconds{}, taken{}, given{}, jar{}, cut{}, lowest{1e9}; };
// Runs until it is back in its bay with nothing left to do.
Told run(Hauler& h, Up& up, double from_s, double most_s) {
    const double period = hauler_period_s(orbital_speed_mps(g));
    Told told;
    for (double t = from_s; t < from_s + most_s; t += 0.5) {
        const auto m = hauler_step_v1(h, {t, 0.5, g, period, up.probe_gas, up.jar, up.plate, launch_tank_room - up.probe_gas, up.joined});
        up.probe_gas += m.gas_to_probe - m.gas_from_probe; up.jar -= m.gas_from_jar; up.plate -= m.plate_cut;
        told.taken += m.gas_from_probe; told.given += m.gas_to_probe; told.jar += m.gas_from_jar; told.cut += m.plate_cut;
        told.lowest = std::min(told.lowest, h.gas_kg);
        assert(h.gas_kg >= -1e-9 && h.gas_kg <= hauler_tank_kg + 1e-9 && h.hold_kg >= 0.0 && h.hold_kg <= hauler_hold_kg + 1e-9);
        assert(up.jar >= -1e-9 && up.plate >= -1e-9 && up.probe_gas >= -1e-9 && hauler_valid(h));
        told.seconds = t - from_s;
        if (h.state == "docked" && !h.ordered) break;
    }
    return told;
}
}  // namespace
int main() {
    // The moon passes once round in about an hour and a half.
    const double period = hauler_period_s(orbital_speed_mps(g));
    assert(period > 5000.0 && period < 6000.0);
    // More on board costs more gas, and a full tank goes down and brings a full hold back.
    const double down = hauler_burn_kg(hauler_dry_kg + hauler_tank_kg, g);
    assert(down > 8.0 && down < 20.0 && hauler_burn_kg(100.0, g) > hauler_burn_kg(60.0, g));
    assert(hauler_lift_kg(hauler_tank_kg - down, g) >= hauler_hold_kg - 1e-6);
    // An empty tank lifts nothing, and what a tank can lift it really can.
    assert(hauler_lift_kg(0.0, g) < 0.0);
    for (double tank = 9.0; tank < 24.0; tank += 1.0) if (const double kg = hauler_lift_kg(tank, g); kg >= 0.0)
        assert(hauler_burn_kg(hauler_dry_kg + tank + kg, g) <= tank + 1e-6);

    {   // Plates: one trip, no gas in the jar below.
        Hauler h; Up up;
        assert(hauler_blocker(h, up.probe_gas, true).empty());
        assert(!hauler_blocker(h, 30.0, true).empty() && !hauler_blocker(h, 85.0, false).empty());
        h.ordered = true; h.cargo = "plates";
        const auto told = run(h, up, 1000.0, 5.0 * period);
        assert(!h.ordered && h.trips == 1 && std::abs(h.bay_plate_kg - hauler_hold_kg) < 1e-6 && std::abs(told.cut - hauler_hold_kg) < 1e-6);
        assert(told.seconds < 2.6 * period && up.probe_gas > 40.0 && told.lowest >= 0.0);
    }
    {   // Gas: it fills its own tank from the jar first, and the trip leaves the probe richer.
        Hauler h; Up up; up.jar = 200.0;
        h.ordered = true; h.cargo = "gas";
        const double before = up.probe_gas;
        const auto told = run(h, up, 0.0, 5.0 * period);
        assert(h.trips == 1 && up.probe_gas > before + 15.0 && told.cut == 0.0 && std::abs(told.given - hauler_hold_kg) < 1e-6);
    }
    {   // Nothing down there: it comes back with what there was, and never strands itself.
        Hauler h; Up up; up.plate = 7.0;
        h.ordered = true; h.cargo = "plates";
        run(h, up, 300.0, 5.0 * period);
        assert(h.trips == 1 && std::abs(h.bay_plate_kg - 7.0) < 1e-6 && up.plate < 1e-9);
        Hauler none; Up dry; none.ordered = true; none.cargo = "gas";
        run(none, dry, 300.0, 5.0 * period);
        assert(none.trips == 1 && none.state == "docked" && none.hold_kg == 0.0);
    }
    {   // Told to keep going it does, until it is told to stop or there is too little gas to go.
        Hauler h; Up up; up.jar = 150.0;
        h.ordered = h.keep_going = true; h.cargo = "gas";
        const auto told = run(h, up, 0.0, 20.0 * period);
        assert(h.trips >= 3 && !h.ordered && up.jar < 1e-6 && told.seconds < 20.0 * period);
    }
    {   // Let go of the stern while it is away: it comes home and waits with its load.
        Hauler h; Up up; up.jar = 200.0;
        h.ordered = true; h.cargo = "gas";
        for (double t = 0.0; t < 1.1 * period; t += 0.5) {
            const auto m = hauler_step_v1(h, {t, 0.5, g, period, up.probe_gas, up.jar, up.plate, 300.0, true});
            up.probe_gas += m.gas_to_probe - m.gas_from_probe; up.jar -= m.gas_from_jar;
        }
        assert(h.state != "docked");
        up.joined = false;
        run(h, up, 1.1 * period, 3.0 * period);
        assert(h.state == "docked" && h.hold_kg > 50.0);
        up.joined = true;
        const double before = up.probe_gas;
        run(h, up, 4.2 * period, period);
        assert(h.hold_kg == 0.0 && up.probe_gas > before + 50.0 && !h.ordered);
    }
    {   // The rock beside the ship: no pass to wait for, little gas, ice and iron for every trip.
        Hauler h; Up up; up.probe_gas = 20.0;
        assert(!hauler_blocker(h, up.probe_gas, true).empty() && hauler_blocker(h, up.probe_gas, true, true).empty() && !hauler_blocker(h, 5.0, true, true).empty());
        h.ordered = true; h.cargo = "rock";
        const auto told = run(h, up, 1234.0, 5000.0);
        assert(h.trips == 1 && !h.ordered && std::abs(h.rock_kg - hauler_hold_kg) < 1e-6 && h.hold_kg == 0.0);
        assert(told.seconds > 120.0 && told.seconds < 600.0 && told.jar == 0.0 && told.cut == 0.0);
        assert(std::abs(told.given - rock_ice_share * hauler_hold_kg) < 1e-6 && up.probe_gas > 35.0 && h.burned_kg < 4.0);
        // Gas for the gas balance: what came in is what was used or is still there.
        assert(std::abs(20.0 + rock_ice_share * h.rock_kg - h.burned_kg - h.gas_kg - up.probe_gas) < 1e-9);
        h.ordered = h.keep_going = true;
        const auto more = run(h, up, 9000.0, 3000.0);
        assert(more.seconds > 2990.0 && h.trips >= 6 && up.probe_gas > 100.0);   // it goes on until told to stop
        h.keep_going = false; run(h, up, 12000.0, 2000.0);
        assert(!h.ordered && h.state == "docked" && h.hold_kg == 0.0);
    }
    {   // With the tanks full the ice boils off to space; the iron still counts.
        Hauler h; Up up; up.probe_gas = launch_tank_room;
        h.ordered = true; h.cargo = "rock";
        run(h, up, 0.0, 5000.0);
        assert(!h.ordered && std::abs(h.rock_kg - hauler_hold_kg) < 1e-6 && h.vented_kg > 20.0 && hauler_valid(h));
    }
    {   // Bad saves.
        Hauler h; h.state = "lost"; assert(!hauler_valid(h));
        h = {}; h.gas_kg = hauler_tank_kg + 1.0; assert(!hauler_valid(h));
        h = {}; h.bay_plate_kg = -1.0; assert(!hauler_valid(h));
        h = {}; h.cargo = "gold"; assert(!hauler_valid(h));
        h = {}; h.state = "up"; assert(!hauler_valid(h));   // on its way without a time to arrive
    }
    std::printf("HAULER_UNIT_OK period %.0f s, down %.1f kg, up full %.1f kg\n", period, down, hauler_burn_kg(hauler_dry_kg + hauler_tank_kg - down + hauler_hold_kg, g));
}
