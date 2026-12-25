#undef NDEBUG
#include "everward/simulation/ascent.hpp"
#include "everward/simulation/furnace_tender.hpp"
#include "everward/simulation/salvage.hpp"
#include <algorithm>
#include <cassert>
#include <cmath>
#include <cstdio>
using namespace everward::simulation;
// Wherever the furnace stands on the near floor (x -16 to 28, y 6.4 to 46), the
// tender can reach the ice seam and carry a full sled home on one charge.
void test_tender_reaches_the_seam() {
    const Vector3d seam{-3.0, 30.0, furnace_tender_z_m};
    for (const double x : {-16.0, 28.0}) for (const double y : {6.4, 46.0}) {
        FurnaceTender t;
        t.dock_m = t.via_m = {x, y, furnace_tender_z_m};
        t.stop_m = seam;
        assert(furnace_tender_route_m(t) + 2.2 <= furnace_tender_range_m);  // 2.2: round the hearth
        assert(furnace_tender_leave_j(t, tender_sled_cargo_kg, tender_sled_pass_kg) + 2.0*2.2/furnace_tender_speed_mps*furnace_tender_drive_w <= furnace_tender_battery_j);
    }
}
int main() {
    test_tender_reaches_the_seam();
    const auto day = kAwakeningLightPeriodTicks;
    const auto near = [](double a, double b) { return std::abs(a - b) <= 1e-6 * std::max(1.0, std::abs(b)); };
    Salvage s;
    // No rows: exactly the furnace as it was.
    assert(s.mirrors().empty() && sun_furnace_area_m2(0, s.mirrors()) == sun_furnace_dish_m2);
    assert(sun_furnace_heat_j(0, day, s.mirrors()) == sun_furnace_heat_j(0, day));
    assert(s.max_melt_kg(0) == salvage_max_melt_kg);
    // Each row counts from the moment it is cast, and not before.
    s.parts["mirror-row-1"] = day;
    assert(sun_furnace_area_m2(day - 1, s.mirrors()) == 4.0 && sun_furnace_area_m2(day, s.mirrors()) == 8.0);
    assert(near(sun_furnace_heat_j(0, day, s.mirrors()), sun_furnace_heat_j(0, day)));
    assert(near(sun_furnace_heat_j(day, 2 * day, s.mirrors()), 2.0 * sun_furnace_heat_j(day, 2 * day)));
    // A load that is already baking speeds up when a row goes up.
    assert(near(sun_furnace_heat_j(0, 2 * day, s.mirrors()), 3.0 * sun_furnace_heat_j(0, day)));
    // Mirrors do not catch light at night.
    assert(sun_furnace_heat_w(day + day / 2, s.mirrors()) == 0.0);
    // Every row can be cast from one melt of the field that stands before it.
    std::int64_t tick = 0;
    Salvage g;
    double metal = 0.0, seconds = 0.0;
    for (const auto& row : mirror_rows) {
        const auto* p = salvage_part(row.id);
        assert(p && near(p->metal_kg, row.area_m2 * mirror_kg_per_m2));
        const SalvageMelt m{p->metal_kg, tick, -1};
        assert(m.kg <= g.max_melt_kg(tick) + 1e-9);
        const double wait = salvage_melt_seconds_left(m, tick, g.mirrors());
        seconds += wait; metal += m.kg;
        tick += static_cast<std::int64_t>((wait + 1.0) * 1e6);
        assert(salvage_melted(m, tick, g.mirrors()) == 1.0);
        g.parts[row.id] = tick;
    }
    assert(sun_furnace_area_m2(tick, g.mirrors()) == 100.0);
    // The whole field stays inside its share of the chapter's waiting time, at 60x.
    assert(seconds / 60.0 < 17.0 * 60.0);
    // Forged: a charge larger than the mirrors could melt then.
    assert(!salvage_melt_valid({54.0, 0, -1}, g) && salvage_melt_valid({6.0, 0, -1}, g) && salvage_melt_valid({54.0, tick, -1}, g));
    // The launch tank holds a whole launch, and a second nozzle leaves no thruster behind.
    assert(g.jar_max_kg(4.0) == 4.0);
    g.parts["gas-bottle"] = tick; assert(g.jar_max_kg(4.0) == gas_bottle_jar_kg);
    g.parts["launch-tank"] = tick; assert(g.jar_max_kg(4.0) == launch_tank_kg);
    double most = 0.0;
    for (int ve = 600; ve <= 760; ve += 5) for (int f = 40; f <= 65; ++f) {
        const auto plan = departure_plan_v1(1500.0, ve * f / 100.0, f / 100.0, 0.12);
        assert(plan.valid); most = std::max(most, plan.gas_kg);
    }
    assert(most < launch_tank_kg && most < ice_seam_kg * ice_seam_fraction);
    double parts_kg = 0.0;
    for (const auto& p : salvage_parts) parts_kg += p.metal_kg;
    assert(parts_kg < 594.0);   // the wreck has metal enough for all of it
    // Ice is quick under a full field.
    const SunFurnaceLoad ice{kIceSeamId, 9.0, tick, -1};
    std::printf("MIRROR_FIELD_UNIT_OK metal=%.0f kg cast_min_at_60x=%.1f ice_load_s=%.0f\n",
        metal, seconds / 3600.0, sun_furnace_seconds_left(ice, tick, g.mirrors()));
}
