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
    // Makes (docs/SHIP_MAKES_MK1.md): each is lighter and does more, and has its name and its place from the first.
    for (const auto& p : drawing_parts) for (const char m : {'2', '3'}) {
        const auto id = std::string(p.id) + m; const auto& q = *drawing_part(id); const auto& o = *drawing_part(m == '2' ? std::string(p.id) : std::string(p.id) + '2');
        CHECK(q.id == id && drawing_base(id) == p.id && drawing_make(id) == m - '0' && q.place == p.place && q.long_m == p.long_m && q.collars == p.collars);
        CHECK(q.iron_kg + q.heavy_kg < o.iron_kg + o.heavy_kg && q.gas_kg >= o.gas_kg && q.stores_kg >= o.stores_kg && q.power_w >= o.power_w && q.shed_w >= o.shed_w && q.sun_w >= o.sun_w && q.thrust_n >= o.thrust_n && q.jets_n >= o.jets_n);
    }
    CHECK(!drawing_part("tank4") && !drawing_part("2") && !drawing_part("") && !drawing_part("tank1") && !drawing_part("tank22"));
    for (const auto& s : starts) for (const char m : {'2', '3'}) {       // a ship of newer parts is a better ship, and still one that flies
        auto x = s; for (auto& id : x.body) id += m; for (auto& f : x.outside) f.part += m;
        const auto n = drawing_numbers(x), o = drawing_numbers(s);
        for (const auto& f : drawing_faults(x)) { std::fprintf(stderr, "%s of make %c: %s\n", s.name.c_str(), m, f.words.c_str()); ++bad; }
        CHECK(n.dry_kg < o.dry_kg && n.speed_mps > 1.2 * o.speed_mps && n.push_mps2 > 1.1 * o.push_mps2);
    }
    // The forms (docs/SHIP_FORMS_MK1.md). In every one each part has its own place, and none stands in another.
    d = prime; d.form = "knot"; CHECK(!drawing_refused(d).empty());
    for (const auto& s : starts) for (const auto form : drawing_forms) {
        auto x = s; x.form = form;
        const auto f = drawing_frame(x); const auto n = drawing_numbers(x), plain = drawing_numbers(s);
        CHECK(f.seats.size() == x.body.size() && std::isfinite(f.long_m) && f.long_m > 0.0 && std::isfinite(n.gyration_m) && std::isfinite(n.torque_nm));
        double beams = 0.0;
        for (const auto& b : f.beams) beams += drawing_beam_kg_m * std::hypot(b.a[0] - b.b[0], b.a[1] - b.b[1], b.a[2] - b.b[2]) * b.r * b.r / 0.25 * s.size * s.size * s.size;
        double parts = 0.0; for (const auto& id : x.body) parts += (drawing_part(id)->iron_kg + drawing_part(id)->heavy_kg); for (const auto& q : x.outside) parts += drawing_part(q.part)->iron_kg + drawing_part(q.part)->heavy_kg;
        CHECK(near(n.dry_kg, parts * s.size * s.size * s.size + beams, 1e-6) && near(n.gas_kg, plain.gas_kg) && near(n.thrust_n, plain.thrust_n));
        CHECK(form != "line" || (f.beams.empty() && near(f.long_m, [&] { double l = 0.0; for (const auto& id : x.body) l += drawing_part(id)->long_m; return l; }())));
        for (std::size_t i = 0; i < f.seats.size(); ++i) {
            const auto& a = f.seats[i]; const double li = drawing_part(x.body[i])->long_m;
            CHECK(near(std::hypot(a.back[0], a.back[1], a.back[2]), 1.0) && near(std::hypot(a.up[0], a.up[1], a.up[2]), 1.0) && std::abs(a.back[0] * a.up[0] + a.back[1] * a.up[1] + a.back[2] * a.up[2]) < 1e-9);
            for (std::size_t j = 0; j < i; ++j) {          // along their axes, half a metre in from the ends
                const auto& b = f.seats[j]; const double lj = drawing_part(x.body[j])->long_m; double least = 1e9;
                for (int p = 0; p <= 12; ++p) for (int q = 0; q <= 12; ++q) { const auto u = drawing_along(a.at, a.back, (li - 1.0) * (p / 12.0 - 0.5)), v = drawing_along(b.at, b.back, (lj - 1.0) * (q / 12.0 - 0.5)); least = std::min(least, std::hypot(u[0] - v[0], u[1] - v[1], u[2] - v[2])); }
                const bool follows = std::abs(a.back[0] * b.back[0] + a.back[1] * b.back[1] + a.back[2] * b.back[2]) > 0.999 && std::hypot(a.at[1] - b.at[1], a.at[2] - b.at[2]) < 1e-9;
                if (least < (follows || form == "ring" || form == "star" ? 0.95 : 2.9)) { std::fprintf(stderr, "%s as a %s: %zu stands in %zu, %.2f m\n", s.name.c_str(), x.form.c_str(), i, j, least); ++bad; }
            }
        }
    }
    {   // Opposite parts of the same mass keep a form straight, and a heavier one pulls it to its side.
        ShipDrawing x{"", 1.0, {"head", "mind", "tank", "tank", "engine"}, {}, "wedge"};
        CHECK(drawing_numbers(x).aside_m < 1e-9);
        x.body[2] = "reactor"; const auto n = drawing_numbers(x); CHECK(n.to_port_m > 0.0 && near(n.aside_m, std::hypot(n.to_port_m, n.to_top_m)));
        // A wide ship turns with jets on its wings, which would do nothing beside its middle.
        x.body[2] = "tank"; x.outside = {{2, 0, side_top, "jets"}}; CHECK(drawing_numbers(x).torque_nm > 0.6 * drawing_part("jets")->jets_n * 3.7);
    }
    std::printf("SHIP_DRAWING_%s\n", bad ? "FAIL" : "PASS");
    return bad ? 1 : 0;
}
