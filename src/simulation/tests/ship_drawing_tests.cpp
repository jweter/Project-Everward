// Ship design Mk I (docs/SHIP_DESIGN_MK1.md).
#include "everward/simulation/ship_drawing.hpp"
#include <cstdio>
#include <cstdlib>
#include <limits>
using namespace everward::simulation;
static int bad = 0;
#define CHECK(x) do {if (!(x)) {std::fprintf(stderr, "SHIP_DRAWING_FAIL line %d: %s\n", __LINE__, #x); ++bad;}} while (0)
static bool near(double a, double b, double share = 1e-9) {return std::abs(a - b) <= share * std::max(1.0, std::abs(b));}
static bool fault(const ShipDrawing& d, const char* id) {for (const auto& f : drawing_faults(d)) if (f.id == id) return true; return false;}

int main() {
    for (const auto& p : drawing_parts) CHECK(drawing_part(p.id) == &p && p.long_m > 0.0 && p.iron_kg > 0.0 && (p.collars > 0) == (p.place != DrawingPlace::outside));
    const auto starts = drawing_starts();
    for (const auto& d : starts) {
        CHECK(drawing_refused(d).empty());
        for (const auto& f : drawing_faults(d)) {std::fprintf(stderr, "%s: %s\n", d.name.c_str(), f.words.c_str()); ++bad;}
        const auto n = drawing_numbers(d);
        std::printf("%-10s size %.1f  %5.1f m  dry %7.1f  gas %7.1f  dv %6.0f m/s  push %5.2f  about %5.1f s  power %6.0f/%6.0f  heat %6.0f/%6.0f  work %.1f h\n", d.name.c_str(), d.size, n.long_m, n.dry_kg, n.gas_kg, n.speed_mps, n.push_mps2, n.about_s, n.power_used_w, n.power_made_w + n.sun_w, n.heat_w, n.shed_w, n.work_s / 3600.0);
    }
    const ShipDrawing prime = starts[0];
    // What is a drawing and what is not.
    auto d = prime; d.body[1] = "castle"; CHECK(!drawing_refused(d).empty());
    d = prime; d.body[2] = "dish"; CHECK(!drawing_refused(d).empty());
    d = prime; d.body.insert(d.body.begin() + 2, "head"); CHECK(!drawing_refused(d).empty());
    d = prime; d.body.push_back("tank"); CHECK(!drawing_refused(d).empty());
    d = prime; d.outside.push_back(d.outside[0]); CHECK(!drawing_refused(d).empty());
    d = prime; d.outside.push_back({1, 1, 0, "dish"}); CHECK(!drawing_refused(d).empty());
    d = prime; d.outside.push_back({9, 0, 0, "dish"}); CHECK(!drawing_refused(d).empty());
    d = prime; d.outside.push_back({3, 0, 0, "tank"}); CHECK(!drawing_refused(d).empty());
    for (const double s : {0.0, -1.0, 100.0, std::numeric_limits<double>::quiet_NaN()}) {d = prime; d.size = s; CHECK(!drawing_refused(d).empty());}
    d = prime; d.name = std::string(200, 'x'); CHECK(!drawing_refused(d).empty());
    CHECK(drawing_refused({}).empty() && fault({}, "empty"));
    // Each thing that is missing is said.
    d = prime; d.body.pop_back(); d.outside.clear(); CHECK(fault(d, "engine") && fault(d, "jets") && fault(d, "heat"));
    d = prime; d.body[1] = "frame"; CHECK(fault(d, "mind"));
    d = prime; d.body[3] = "hold"; CHECK(fault(d, "gas"));
    d = prime; d.body[2] = "frame"; CHECK(fault(d, "power"));
    d = prime; d.body.erase(d.body.begin()); d.outside.clear(); CHECK(fault(d, "nose"));
    // Heavy on one side: three arms on the port side of a small ship.
    d = prime; d.outside.clear(); d.outside = {{1, 0, side_top, "jets"}, {2, 0, side_port, "radiator"}, {3, 0, side_port, "radiator"}, {4, 0, side_port, "radiator"}, {4, 1, side_port, "leg"}};
    CHECK(fault(d, "aside") && !fault(prime, "aside"));
    // Size: volumes go with the cube and surfaces with the square.
    auto big = prime; big.size = 2.0; const auto a = drawing_numbers(prime), b = drawing_numbers(big);
    CHECK(near(b.dry_kg, 8.0 * a.dry_kg) && near(b.gas_kg, 8.0 * a.gas_kg) && near(b.thrust_n, 4.0 * a.thrust_n) && near(b.shed_w, 4.0 * a.shed_w) && near(b.long_m, 2.0 * a.long_m));
    CHECK(near(b.speed_mps, a.speed_mps) && near(b.push_mps2, 0.5 * a.push_mps2) && near(b.gyration_m, 2.0 * a.gyration_m) && near(b.about_s, 2.0 * a.about_s));
    CHECK(fault(big, "heat"));           // the same ship twice as long runs too hot
    // The centre of mass and the spin inertia of two parts, worked out by hand.
    const ShipDrawing two{"", 1.0, {"tank", "frame"}, {}}; const auto t = drawing_numbers(two);
    const double m1 = 900.0, m2 = 90.0, mid = (m1 * 1.5 + m2 * 4.2) / (m1 + m2), r2 = drawing_radius_m * drawing_radius_m / 4.0;
    const double inertia = m1 * ((1.5 - mid) * (1.5 - mid) + 9.0 / 12.0 + r2) + m2 * ((4.2 - mid) * (4.2 - mid) + 5.76 / 12.0 + r2);
    CHECK(near(t.middle_m, mid) && near(t.gyration_m, std::sqrt(inertia / (m1 + m2))) && t.speed_mps == 0.0 && t.aside_m == 0.0);
    std::printf("SHIP_DRAWING_%s\n", bad ? "FAIL" : "PASS");
    return bad ? 1 : 0;
}
