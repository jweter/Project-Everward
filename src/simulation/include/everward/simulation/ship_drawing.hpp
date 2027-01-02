#pragma once
// Ship design Mk I (docs/SHIP_DESIGN_MK1.md). Versioned gameplay balance (v1).
//
// A drawing of a ship: a line of body parts from nose to stern, joined by large collars, and parts
// hung on the small collars of that line. Everything the ship can do follows from the parts, their
// places and its size. Nothing here knows who draws it, or whether it is ever built.
//
// Size stretches the whole drawing. What fills a volume grows with its cube: metal, gas, stores and
// the reactor. What works through a surface grows with its square: nozzles, panels, radiators. So a
// small craft is nimble, and a large one needs more radiators and turns slowly.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstddef>
#include <string>
#include <string_view>
#include <vector>

namespace everward::simulation {
enum class DrawingPlace { nose, body, stern, outside };
enum DrawingSide : int { side_top = 0, side_starboard, side_bottom, side_port };
inline constexpr std::array<std::string_view, 4> drawing_sides{{"top", "starboard", "bottom", "port"}};
struct DrawingPart {
    std::string_view id;
    DrawingPlace place;
    double long_m;                       // along the ship; what hangs outside: how far its middle stands off the hull
    int collars;                         // rows of four small collars along it
    double iron_kg, heavy_kg;
    double gas_kg, stores_kg;
    double power_w, heat_w;              // made or used; given off inside
    double shed_w, sun_w;                // heat given to space; power from sunlight
    double thrust_n, jets_n;             // the main engine; small jets that turn and nudge
};
inline constexpr std::size_t drawing_part_count = 21;
inline constexpr std::array<DrawingPart, drawing_part_count> drawing_parts{{
    // id            place                    long  c  iron  heavy  gas stores  power   heat   shed  sun  thrust jets
    {"head",       DrawingPlace::nose,     2.4, 1, 180.0,  20.0,   0.0,   0.0,  -60.0,   60.0, 0.0, 0.0, 0.0, 0.0},
    {"cabin",      DrawingPlace::nose,     3.4, 1, 300.0,  60.0,   0.0,   0.0, -140.0,  140.0, 0.0, 0.0, 0.0, 0.0},
    {"mind",       DrawingPlace::body,     1.8, 1, 150.0,  30.0,   0.0,   0.0, -200.0,  200.0, 0.0, 0.0, 0.0, 0.0},
    {"reactor",    DrawingPlace::body,     2.6, 1, 280.0,  90.0,   0.0,   0.0, 6000.0, 14000.0, 0.0, 0.0, 0.0, 0.0},
    {"frame",      DrawingPlace::body,     2.4, 2,  90.0,   0.0,   0.0,   0.0,    0.0,    0.0, 0.0, 0.0, 0.0, 0.0},
    {"spine",      DrawingPlace::body,     4.8, 4, 170.0,   0.0,   0.0,   0.0,    0.0,    0.0, 0.0, 0.0, 0.0, 0.0},
    {"tank",       DrawingPlace::body,     3.0, 1, 200.0,   0.0, 700.0,   0.0,    0.0,    0.0, 0.0, 0.0, 0.0, 0.0},
    {"hold",       DrawingPlace::body,     3.0, 1, 260.0,   0.0,   0.0, 600.0,    0.0,    0.0, 0.0, 0.0, 0.0, 0.0},
    {"garden",     DrawingPlace::body,     4.2, 1, 340.0,   0.0,   0.0,   0.0, -900.0,  900.0, 0.0, 0.0, 0.0, 0.0},
    {"lab",        DrawingPlace::body,     3.6, 1, 330.0,  14.0,   0.0,   0.0, -700.0,  700.0, 0.0, 0.0, 0.0, 0.0},
    {"engine",     DrawingPlace::stern,    3.6, 1, 420.0, 150.0,   0.0,   0.0, -300.0, 9000.0, 0.0, 0.0, 11000.0, 0.0},
    {"twin",       DrawingPlace::stern,    4.0, 1, 760.0, 290.0,   0.0,   0.0, -600.0, 18000.0, 0.0, 0.0, 22000.0, 0.0},
    {"dish",       DrawingPlace::outside,  1.1, 0,  35.0,   4.0,   0.0,   0.0,  -80.0,   80.0, 0.0, 0.0, 0.0, 0.0},
    {"radiator",   DrawingPlace::outside,  1.6, 0,  70.0,   0.0,   0.0,   0.0,    0.0,    0.0, 12000.0, 0.0, 0.0, 0.0},
    {"solar",      DrawingPlace::outside,  1.6, 0,  45.0,   0.0,   0.0,   0.0,    0.0,    0.0, 0.0, 1200.0, 0.0, 0.0},
    {"arm",        DrawingPlace::outside,  1.2, 0,  90.0,  10.0,   0.0,   0.0, -150.0,  150.0, 0.0, 0.0, 0.0, 0.0},
    {"bay",        DrawingPlace::outside,  1.2, 0, 190.0,  12.0,   0.0, 100.0, -120.0,  120.0, 0.0, 0.0, 0.0, 0.0},
    {"guard",      DrawingPlace::outside,  0.9, 0, 110.0,  24.0,   0.0,   0.0, -200.0,  200.0, 0.0, 0.0, 0.0, 0.0},
    {"leg",        DrawingPlace::outside,  1.3, 0,  80.0,   0.0,   0.0,   0.0,    0.0,    0.0, 0.0, 0.0, 0.0, 0.0},
    {"jets",       DrawingPlace::outside,  0.4, 0,  40.0,   6.0,   0.0,   0.0,  -40.0,   40.0, 0.0, 0.0, 0.0, 420.0},
    {"pod",        DrawingPlace::outside,  0.8, 0,  60.0,   0.0, 120.0,   0.0,    0.0,    0.0, 0.0, 0.0, 0.0, 0.0},
}};
inline constexpr double drawing_radius_m = 1.5;            // of the line of body parts, at size 1
inline constexpr double drawing_hull_w_m2 = 60.0;          // what bare hull gives to space
inline constexpr double drawing_exhaust_mps = 4500.0;      // the mended main engine's (WHOLE_FLIGHT)
inline constexpr double drawing_work_s_per_kg = 12.0;      // about what the heavy ship takes
inline constexpr double drawing_size_min = 0.1, drawing_size_max = 3.0;
// The forms (docs/SHIP_FORMS_MK1.md). In all but the line the part behind the nose is the heart, and the others are built round it.
inline constexpr std::array<std::string_view, 5> drawing_forms{{"line", "cage", "ring", "star", "wedge"}};
inline constexpr double drawing_beam_kg_m = 30.0;          // of a beam 0.5 m thick, for each metre, at size 1; with its square
inline constexpr std::size_t drawing_body_most = 16, drawing_name_most = 24, drawings_most = 12;

// Makes (docs/SHIP_MAKES_MK1.md): "tank" is the first make of a tank, "tank2" and "tank3" are the ones after it.
// Each is lighter and does more; some of its iron gives way to better metal. Times what the first make has:
struct DrawingMake { double iron, heavy, of_iron, gas, stores, makes, uses, heat, shed, sun, thrust, jets; };   // of_iron: heavy metal for each kg of iron it had
inline constexpr int drawing_makes_most = 3;
inline constexpr std::array<DrawingMake, 2> drawing_makes{{
    {0.86, 1.15, 0.03, 1.20, 1.25, 1.5, 0.85, 1.25, 1.4, 1.4, 1.3, 1.35},
    {0.72, 1.30, 0.06, 1.45, 1.50, 2.2, 0.70, 1.50, 1.9, 1.8, 1.6, 1.70},
}};
inline constexpr std::array<double, 2> drawing_practice{{3.0, 10.0}};      // parts of size 1 built before the second and the third make are known
inline int drawing_make(std::string_view id) { return !id.empty() && (id.back() == '2' || id.back() == '3') ? id.back() - '0' : 1; }
inline std::string_view drawing_base(std::string_view id) { return drawing_make(id) > 1 ? id.substr(0, id.size() - 1) : id; }
inline int drawing_kind(std::string_view id) {             // its place in drawing_parts, -1 for none
    const auto base = drawing_base(id);
    for (std::size_t i = 0; i < drawing_part_count; ++i) if (drawing_parts[i].id == base) return static_cast<int>(i);
    return -1;
}
struct DrawingMade { std::array<std::array<std::string, drawing_part_count>, 2> ids; std::array<std::array<DrawingPart, drawing_part_count>, 2> parts; };
inline const DrawingPart* drawing_part(std::string_view id) {
    static const DrawingMade* const later = [] {
        auto* t = new DrawingMade;
        for (std::size_t m = 0; m < 2; ++m) for (std::size_t i = 0; i < drawing_part_count; ++i) {
            const auto& k = drawing_makes[m]; auto p = drawing_parts[i];
            t->ids[m][i] = std::string(p.id) + static_cast<char>('2' + m); p.id = t->ids[m][i];
            p.heavy_kg = p.heavy_kg * k.heavy + p.iron_kg * k.of_iron; p.iron_kg *= k.iron; p.gas_kg *= k.gas; p.stores_kg *= k.stores;
            p.heat_w *= p.power_w > 0.0 || p.thrust_n > 0.0 ? k.heat : k.uses; p.power_w *= p.power_w > 0.0 ? k.makes : k.uses;
            p.shed_w *= k.shed; p.sun_w *= k.sun; p.thrust_n *= k.thrust; p.jets_n *= k.jets;
            t->parts[m][i] = p;
        }
        return t;
    }();
    const int i = drawing_kind(id), m = drawing_make(id);
    return i < 0 ? nullptr : m == 1 ? &drawing_parts[static_cast<std::size_t>(i)] : &later->parts[static_cast<std::size_t>(m - 2)][static_cast<std::size_t>(i)];
}
struct DrawingFitting {
    int on{}, row{}, side{};             // which body part, which of its rows, which way out
    std::string part;
    bool operator==(const DrawingFitting&) const = default;
};
struct ShipDrawing {
    std::string name;
    double size{1.0};
    std::vector<std::string> body;       // nose first
    std::vector<DrawingFitting> outside;
    std::string form{"line"};            // how the body parts are joined: drawing_frame
    bool operator==(const ShipDrawing&) const = default;
};

// Why this is no drawing at all, "" when it is one. It may still be a bad ship: see drawing_faults.
inline std::string drawing_refused(const ShipDrawing& d) {
    if (d.name.size() > drawing_name_most) return "The name is too long";
    if (!std::isfinite(d.size) || d.size < drawing_size_min || d.size > drawing_size_max) return "The yard cannot build that size";
    if (d.body.size() > drawing_body_most) return "The ship is too long for the yard";
    if (std::find(drawing_forms.begin(), drawing_forms.end(), d.form) == drawing_forms.end()) return "There is no such form";
    for (std::size_t i = 0; i < d.body.size(); ++i) {
        const auto* p = drawing_part(d.body[i]);
        if (!p) return "There is no such part";
        if (p->place == DrawingPlace::outside) return "That part goes on a small collar";
        if (p->place == DrawingPlace::nose && i != 0) return "That part has one large collar: it goes at the nose";
        if (p->place == DrawingPlace::stern && i + 1 != d.body.size()) return "That part has one large collar: it goes at the stern";
    }
    for (std::size_t i = 0; i < d.outside.size(); ++i) {
        const auto& f = d.outside[i]; const auto* p = drawing_part(f.part);
        if (!p) return "There is no such part";
        if (p->place != DrawingPlace::outside) return "That part needs a large collar";
        if (f.on < 0 || f.on >= static_cast<int>(d.body.size()) || f.side < 0 || f.side > 3 || f.row < 0 || f.row >= drawing_part(d.body[static_cast<std::size_t>(f.on)])->collars) return "There is no collar there";
        for (std::size_t j = 0; j < i; ++j) if (d.outside[j].on == f.on && d.outside[j].row == f.row && d.outside[j].side == f.side) return "Something is on that collar";
    }
    return {};
}
// Where everything is at size 1: x behind the nose, y to port, z up.
using DrawingWay = std::array<double, 3>;
struct DrawingSeat { DrawingWay at, back, up; };           // the middle of a part, where its after end points, and its top side
struct DrawingBeam { DrawingWay a, b; double r; };
struct DrawingFrame { std::vector<DrawingSeat> seats; std::vector<DrawingBeam> beams; double long_m{}; };
inline DrawingWay drawing_along(const DrawingWay& p, const DrawingWay& way, double by) { return {p[0] + way[0] * by, p[1] + way[1] * by, p[2] + way[2] * by}; }
inline DrawingWay drawing_out(const DrawingSeat& s, int side) {      // straight out through one of its four sides
    const auto& u = s.up; const auto& b = s.back;
    const DrawingWay port{u[1] * b[2] - u[2] * b[1], u[2] * b[0] - u[0] * b[2], u[0] * b[1] - u[1] * b[0]};
    const double k = side == side_bottom || side == side_starboard ? -1.0 : 1.0;
    const auto& w = side == side_top || side == side_bottom ? u : port;
    return {k * w[0], k * w[1], k * w[2]};
}
inline DrawingFrame drawing_frame(const ShipDrawing& d) {
    constexpr double turn = 2.0 * 3.14159265358979323846;
    DrawingFrame f;
    const auto l = [&](std::size_t i) { return drawing_part(d.body[i])->long_m; };
    const auto put = [&](double x, double y, double z) { f.seats.push_back({{x, y, z}, {1.0, 0.0, 0.0}, {0.0, 0.0, 1.0}}); };
    const std::size_t n = d.body.size();
    double x = 0.0;
    const bool nose = n > 0 && drawing_part(d.body[0])->place == DrawingPlace::nose, stern = n > 0 && drawing_part(d.body[n - 1])->place == DrawingPlace::stern;
    const std::size_t heart = nose ? 1 : 0, last = n - (stern ? 1 : 0);      // the heart, and one past the parts round it
    if (d.form == "line" || n == 0 || last <= heart + 1) {                     // a heart alone is a line in any form
        for (std::size_t i = 0; i < n; ++i) { put(x + 0.5 * l(i), 0.0, 0.0); x += l(i); }
        f.long_m = x;
        return f;
    }
    if (nose) { put(0.5 * l(0), 0.0, 0.0); x = l(0); }
    const double mid = x + 0.5 * l(heart);
    put(mid, 0.0, 0.0); x += l(heart);
    const std::size_t many = last - heart - 1;
    const double r = drawing_radius_m;
    double aft = x;                                                            // how far back the parts round it reach
    if (d.form == "ring") {
        // End to end round the heart, each with half a metre to the next. Few of them leave gaps, closed by beams.
        constexpr double gap = 0.5, least = 5.0;
        const auto round = [&](double big) { double a = 0.0; for (std::size_t i = heart + 1; i < last; ++i) a += 2.0 * std::atan((l(i) + gap) / (2.0 * big)); return a; };
        double big = least;
        if (round(big) > turn) { double low = least, high = 200.0; for (int k = 0; k < 60; ++k) { big = 0.5 * (low + high); (round(big) > turn ? low : high) = big; } big = high; }
        const double spare = std::max(0.0, (turn - round(big)) / static_cast<double>(many));
        const auto at = [&](double a, double far) { return DrawingWay{mid, far * std::sin(a), far * std::cos(a)}; };
        double a = -std::atan((l(heart + 1) + gap) / (2.0 * big));             // the first one on top
        for (std::size_t i = heart + 1; i < last; ++i) {
            const double half = std::atan((l(i) + gap) / (2.0 * big)), m = a + half, to = a + 2.0 * half + spare;
            f.seats.push_back({at(m, big), {0.0, std::cos(m), -std::sin(m)}, {0.0, std::sin(m), std::cos(m)}});
            const auto end = drawing_along(f.seats.back().at, f.seats.back().back, 0.5 * l(i));
            // The next one begins where it will stand.
            const std::size_t j = i + 1 < last ? i + 1 : heart + 1; const double next = std::atan((l(j) + gap) / (2.0 * big)), q = to + next;
            const DrawingWay begin = drawing_along(at(q, big), {0.0, std::cos(q), -std::sin(q)}, -0.5 * l(j));
            const int bits = 1 + static_cast<int>(spare / 0.3);
            DrawingWay from = end;
            for (int k = 1; k <= bits; ++k) { const double u = m + (q - m) * (static_cast<double>(k) / bits); const auto there = k == bits ? begin : at(std::clamp(u, a + 2.0 * half, to), big); f.beams.push_back({from, there, 0.5}); from = there; }
            const double spoke = 0.5 * (a + 2.0 * half + to);
            f.beams.push_back({at(spoke, 0.9 * r), at(spoke, big), 0.22});
            a = to;
        }
        aft = mid + r;
    } else if (d.form == "star") {
        // Arms that lean back a little. More than six parts make them longer.
        constexpr double lean = 0.35;
        const std::size_t arms = std::min<std::size_t>(6, std::max<std::size_t>(many, 2));
        std::vector<double> far(arms, 1.9 * r);
        for (std::size_t i = heart + 1; i < last; ++i) {
            const std::size_t k = (i - heart - 1) % arms;
            const double a = turn * static_cast<double>(k) / static_cast<double>(arms);
            const DrawingWay way{std::sin(lean), std::cos(lean) * std::sin(a), std::cos(lean) * std::cos(a)}, up{-std::cos(lean), std::sin(lean) * std::sin(a), std::sin(lean) * std::cos(a)};
            const DrawingWay root{mid, 0.0, 0.0};
            if (i < heart + 1 + arms) f.beams.push_back({drawing_along(root, way, 0.8 * r), drawing_along(root, way, far[k]), 0.8});
            f.seats.push_back({drawing_along(root, way, far[k] + 0.5 * l(i)), way, up});
            far[k] += l(i);
            aft = std::max(aft, mid + far[k] * std::sin(lean) + r);
        }
    } else if (d.form == "wedge") {
        // Pairs, each farther out and farther back than the one before. One without a partner goes behind the heart.
        constexpr double out = 3.7, back = 2.3;
        const bool odd = many % 2 == 1;
        if (odd) { put(x + 0.5 * l(heart + 1), 0.0, 0.0); x += l(heart + 1); }
        aft = x;
        std::array<DrawingWay, 2> from{{{mid, r, 0.0}, {mid, -r, 0.0}}};
        for (std::size_t i = heart + 1 + (odd ? 1 : 0), k = 0; i < last; ++i, ++k) {
            const double row = static_cast<double>(k / 2 + 1), side = k % 2 == 0 ? 1.0 : -1.0;
            put(mid + row * back, side * row * out, 0.0);
            f.beams.push_back({from[k % 2], f.seats.back().at, 0.45});
            from[k % 2] = f.seats.back().at;
            aft = std::max(aft, mid + row * back + 0.5 * l(i));
        }
    } else {                                                                     // cage
        // Four edges round the heart, opposite ones after each other, and then four more behind them.
        constexpr double side = 3.4;
        constexpr std::array<std::array<double, 2>, 4> corner{{{1, 1}, {-1, -1}, {-1, 1}, {1, -1}}};
        std::array<double, 4> far{{mid - 1.3, mid - 1.3, mid - 1.3, mid - 1.3}};
        for (std::size_t i = heart + 1, k = 0; i < last; ++i, ++k) {
            put(far[k % 4] + 0.5 * l(i), side * corner[k % 4][0], side * corner[k % 4][1]);
            far[k % 4] += l(i);
        }
        const double end = std::max(x, *std::max_element(far.begin(), far.end()));
        for (const double at : {mid - 1.3, end}) for (std::size_t c = 0; c < 4; ++c) {
            constexpr std::array<std::size_t, 4> next{{2, 3, 1, 0}};              // round the square
            const DrawingWay a{at, side * corner[c][0], side * corner[c][1]};
            f.beams.push_back({a, {at, side * corner[next[c]][0], side * corner[next[c]][1]}, 0.3});
            if (at < end) { f.beams.push_back({{mid, 0.75 * r * corner[c][0], 0.75 * r * corner[c][1]}, a, 0.3}); if (far[c] < end) f.beams.push_back({{far[c], a[1], a[2]}, {end, a[1], a[2]}, 0.3}); }
        }
        aft = end;
    }
    if (stern) { put(x + 0.5 * l(n - 1), 0.0, 0.0); x += l(n - 1); }
    f.long_m = std::max(x, aft);
    return f;
}
// The middle of what hangs on a small collar, or with out_m 0 the foot of it on the hull.
inline DrawingWay drawing_hung(const ShipDrawing& d, const DrawingFrame& f, const DrawingFitting& on, double out_m) {
    const auto& s = f.seats[static_cast<std::size_t>(on.on)]; const auto* p = drawing_part(d.body[static_cast<std::size_t>(on.on)]);
    return drawing_along(drawing_along(s.at, s.back, p->long_m * ((on.row + 0.5) / p->collars - 0.5)), drawing_out(s, on.side), drawing_radius_m + out_m);
}
inline double drawing_long_m(const ShipDrawing& d) { return drawing_frame(d).long_m * d.size; }
// How far behind the nose a row of small collars is, in a line.
inline double drawing_row_m(const ShipDrawing& d, int on, int row) {
    double x = 0.0; for (int i = 0; i < on; ++i) x += drawing_part(d.body[static_cast<std::size_t>(i)])->long_m;
    const auto* p = drawing_part(d.body[static_cast<std::size_t>(on)]);
    return (x + p->long_m * (row + 0.5) / p->collars) * d.size;
}

struct DrawingNumbers {
    double to_port_m{}, to_top_m{};            // where the middle of it lies beside the engine, empty
    double iron_kg{}, heavy_kg{}, dry_kg{}, gas_kg{}, stores_kg{}, long_m{}, work_s{};
    double power_made_w{}, sun_w{}, power_used_w{}, heat_w{}, shed_w{};
    double thrust_n{}, jets_n{}, torque_nm{};
    double middle_m{};                   // the centre of mass, behind the nose, tanks full
    double aside_m{};                    // and how far it is off the engine's line, tanks empty
    double gyration_m{}, jet_arm_m{};
    double speed_mps{};                  // all it can change its speed by, with the tanks full
    double push_mps2{};                  // the engine on a full ship
    double about_s{};                    // to turn round and stand still again, 0 when it cannot
    int legs{};
};
struct DrawingLump { double x, y, z, dry, gas, own; };     // own: its own spin inertia about its middle, for each kg
// What follows from the masses and their places. hull: the length of all the hull there is.
inline void drawing_sums(const ShipDrawing& d, const DrawingFrame& frame, DrawingNumbers& n, const std::vector<DrawingLump>& lumps, double hull) {
    const double line = d.size, face = line * line;
    n.dry_kg = n.iron_kg + n.heavy_kg;
    n.shed_w += drawing_hull_w_m2 * 2.0 * 3.14159265358979323846 * drawing_radius_m * line * hull;
    n.work_s = drawing_work_s_per_kg * n.dry_kg;
    const double full = n.dry_kg + n.gas_kg;
    if (full <= 0.0) return;
    double x = 0.0, y = 0.0, z = 0.0;
    for (const auto& l : lumps) {x += l.x * (l.dry + l.gas); y += l.y * l.dry; z += l.z * l.dry;}
    n.middle_m = x / full; n.aside_m = std::hypot(y, z) / n.dry_kg; n.to_port_m = y / n.dry_kg; n.to_top_m = z / n.dry_kg;
    double inertia = 0.0;                // the larger of pitch and yaw
    for (const bool pitch : {true, false}) {
        double sum = 0.0;
        for (const auto& l : lumps) {const double a = l.x - n.middle_m, b = pitch ? l.z : l.y; sum += (l.dry + l.gas) * (a * a + b * b + l.own);}
        inertia = std::max(inertia, sum);
    }
    n.gyration_m = std::sqrt(inertia / full);
    // Jets far out on a ring or an arm turn the ship as well as those far ahead, about two of its three ways round.
    for (const auto& f : d.outside) {
        const auto& s = frame.seats[static_cast<std::size_t>(f.on)];
        const double along = d.form == "line" ? drawing_row_m(d, f.on, f.row) : drawing_hung(d, frame, f, 0.0)[0] * line;
        n.torque_nm += drawing_part(f.part)->jets_n * face * std::hypot(along - n.middle_m, 0.7 * line * std::hypot(s.at[1], s.at[2]));
    }
    n.jet_arm_m = n.jets_n > 0.0 ? n.torque_nm / n.jets_n : 0.0;
    n.speed_mps = n.thrust_n > 0.0 ? drawing_exhaust_mps * std::log(full / n.dry_kg) : 0.0;
    n.push_mps2 = n.thrust_n / full;
    n.about_s = n.torque_nm > 0.0 ? 2.0 * std::sqrt(3.14159265358979323846 * inertia / n.torque_nm) : 0.0;
}
// Of a drawing that is one.
inline DrawingNumbers drawing_numbers(const ShipDrawing& d) {
    DrawingNumbers n;
    const double line = d.size, face = line * line, room = face * line;
    std::vector<DrawingLump> lumps;
    const auto add = [&](const DrawingPart& p, double x, double y, double z, double own) {
        n.iron_kg += p.iron_kg * room; n.heavy_kg += p.heavy_kg * room; n.gas_kg += p.gas_kg * room; n.stores_kg += p.stores_kg * room;
        (p.power_w > 0.0 ? n.power_made_w : n.power_used_w) += std::abs(p.power_w) * room;
        n.heat_w += p.heat_w * (p.thrust_n > 0.0 ? face : room); n.shed_w += p.shed_w * face; n.sun_w += p.sun_w * face;
        n.thrust_n += p.thrust_n * face; n.jets_n += p.jets_n * face;
        lumps.push_back({x, y, z, (p.iron_kg + p.heavy_kg) * room, p.gas_kg * room, own});
    };
    double at = 0.0;
    if (d.form != "line") {
        const auto f = drawing_frame(d);
        double hull = 0.0;
        for (std::size_t i = 0; i < d.body.size(); ++i) {
            const auto& p = *drawing_part(d.body[i]); const double l = p.long_m * line, r = drawing_radius_m * line;
            add(p, f.seats[i].at[0] * line, f.seats[i].at[1] * line, f.seats[i].at[2] * line, l * l / 12.0 + r * r / 4.0);
            hull += l;
        }
        for (const auto& b : f.beams) {
            const double l = std::sqrt((b.a[0] - b.b[0]) * (b.a[0] - b.b[0]) + (b.a[1] - b.b[1]) * (b.a[1] - b.b[1]) + (b.a[2] - b.b[2]) * (b.a[2] - b.b[2])), kg = drawing_beam_kg_m * l * (b.r / 0.5) * (b.r / 0.5) * room;
            n.iron_kg += kg; lumps.push_back({0.5 * (b.a[0] + b.b[0]) * line, 0.5 * (b.a[1] + b.b[1]) * line, 0.5 * (b.a[2] + b.b[2]) * line, kg, 0.0, l * l * face / 12.0});
        }
        for (const auto& q : d.outside) { const auto at_ = drawing_hung(d, f, q, drawing_part(q.part)->long_m); add(*drawing_part(q.part), at_[0] * line, at_[1] * line, at_[2] * line, 0.0); if (drawing_base(q.part) == "leg") ++n.legs; }
        n.long_m = f.long_m * line;
        drawing_sums(d, f, n, lumps, hull);
        return n;
    }
    for (const auto& id : d.body) {
        const auto& p = *drawing_part(id); const double l = p.long_m * line, r = drawing_radius_m * line;
        add(p, at + 0.5 * l, 0.0, 0.0, l * l / 12.0 + r * r / 4.0);
        at += l;
    }
    n.long_m = at;
    for (const auto& f : d.outside) {
        const auto& p = *drawing_part(f.part); const double out = (drawing_radius_m + p.long_m) * line;
        const double y = f.side == side_port ? out : f.side == side_starboard ? -out : 0.0, z = f.side == side_top ? out : f.side == side_bottom ? -out : 0.0;
        add(p, drawing_row_m(d, f.on, f.row), y, z, 0.0);
        if (drawing_base(f.part) == "leg") ++n.legs;
    }
    drawing_sums(d, drawing_frame(d), n, lumps, at);
    return n;
}

struct DrawingFault { std::string id, words; int part{-1}; };   // part: the body part it is about, or -1
// What keeps the drawing from being a ship that flies, the worst first. Empty: it can be built.
inline std::vector<DrawingFault> drawing_faults(const ShipDrawing& d) {
    std::vector<DrawingFault> out;
    if (d.body.empty()) return {{"empty", "Begin with a nose", -1}};
    const auto has = [&](std::string_view id) {return std::any_of(d.body.begin(), d.body.end(), [&](const auto& x) { return drawing_base(x) == id; });};
    if (drawing_part(d.body.front())->place != DrawingPlace::nose) out.push_back({"nose", "It has no nose, so it cannot see", 0});
    if (!has("mind")) out.push_back({"mind", "Nobody is home: it needs a computer", -1});
    if (drawing_part(d.body.back())->place != DrawingPlace::stern) out.push_back({"engine", "It has no engine at its stern", static_cast<int>(d.body.size()) - 1});
    if (d.form != "line" && drawing_frame(d).beams.empty()) out.push_back({"form", "So few parts make only a line: this form needs more of them", -1});
    const auto n = drawing_numbers(d);
    if (n.gas_kg <= 0.0) out.push_back({"gas", "It has no tank, so the engine has nothing to burn", -1});
    if (n.power_made_w + n.sun_w < n.power_used_w) out.push_back({"power", "It uses more power than it makes", -1});
    if (n.shed_w < n.heat_w) out.push_back({"heat", "It makes more heat than it can give away: it needs radiators", -1});
    if (n.jets_n <= 0.0) out.push_back({"jets", "It has no small jets, so it cannot turn", -1});
    else if (n.thrust_n * n.aside_m > n.torque_nm) out.push_back({"aside", "It is heavier on one side: the engine would spin it faster than the jets can hold", -1});
    return out;
}
// Ready-made drawings to begin from, after the owner's pictures. The player changes them as they like.
inline std::vector<ShipDrawing> drawing_starts() {
    struct Ring { int on, row; std::array<std::string_view, 4> parts; };    // top, starboard, bottom, port; "" leaves a collar free
    const auto make = [](const char* name, double size, std::vector<std::string> body, std::initializer_list<Ring> rings) {
        ShipDrawing d{name, size, std::move(body), {}};
        for (const auto& r : rings) for (int s = 0; s < 4; ++s) if (const auto p = r.parts[static_cast<std::size_t>(s)]; !p.empty()) d.outside.push_back({r.on, r.row, s, std::string(p)});
        return d;
    };
    const auto formed = [](std::string_view form, ShipDrawing d) { d.form = form; return d; };
    const std::array<std::string_view, 4> jets{{"jets", "jets", "jets", "jets"}}, cool{{"radiator", "", "radiator", ""}}, wide{{"", "radiator", "", "radiator"}}, legs{{"", "leg", "", "leg"}};
    return {
        make("Prime", 1.0, {"head", "mind", "reactor", "tank", "frame", "engine"}, {{1, 0, jets}, {2, 0, {{"dish", "", "arm", ""}}}, {4, 0, wide}, {4, 1, jets}}),
        make("Extractor", 1.0, {"cabin", "mind", "hold", "hold", "reactor", "tank", "frame", "engine"}, {{1, 0, jets}, {2, 0, {{"", "arm", "", "arm"}}}, {6, 0, cool}, {6, 1, jets}}),
        make("Sentry", 0.8, {"head", "mind", "reactor", "frame", "tank", "engine"}, {{0, 0, {{"guard", "", "arm", ""}}}, {1, 0, jets}, {2, 0, {{"dish", "", "", ""}}}, {3, 0, cool}, {3, 1, cool}, {5, 0, {{"guard", "jets", "guard", "jets"}}}}),
        make("Sentinel", 1.2, {"head", "mind", "spine", "spine", "reactor", "tank", "tank", "twin"}, {{0, 0, {{"guard", "", "guard", ""}}}, {1, 0, jets}, {2, 0, {{"dish", "", "guard", ""}}}, {2, 2, {{"guard", "", "guard", ""}}}, {3, 0, cool}, {3, 1, cool}, {3, 2, cool}, {3, 3, jets}}),
        make("Verdant", 1.0, {"head", "mind", "reactor", "garden", "tank", "frame", "engine"}, {{0, 0, {{"", "", "arm", ""}}}, {1, 0, jets}, {2, 0, {{"dish", "leg", "", "leg"}}}, {4, 0, legs}, {5, 0, cool}, {5, 1, jets}}),
        make("Pelagic", 0.9, {"head", "mind", "reactor", "lab", "tank", "frame", "engine"}, {{0, 0, {{"", "", "arm", ""}}}, {1, 0, {{"jets", "jets", "arm", "jets"}}}, {2, 0, {{"dish", "", "", ""}}}, {5, 0, cool}, {5, 1, jets}}),
        make("Genesis", 1.4, {"head", "mind", "reactor", "garden", "garden", "lab", "tank", "spine", "twin"}, {{1, 0, jets}, {2, 0, {{"dish", "bay", "", "bay"}}}, {7, 0, cool}, {7, 1, cool}, {7, 2, cool}, {7, 3, jets}}),
        make("Horizon", 1.0, {"head", "mind", "reactor", "tank", "tank", "spine", "tank", "tank", "frame", "twin"}, {{1, 0, jets}, {2, 0, {{"dish", "", "pod", ""}}}, {5, 1, cool}, {5, 2, wide}, {8, 1, jets}}),
        formed("ring", make("Halo", 1.0, {"head", "reactor", "garden", "tank", "lab", "mind", "garden", "tank", "lab", "frame", "twin"}, {{1, 0, {{"dish", "", "arm", ""}}}, {2, 0, {{"jets", "", "", ""}}}, {4, 0, {{"jets", "", "", ""}}}, {6, 0, {{"jets", "", "", ""}}}, {8, 0, {{"jets", "", "", ""}}}, {9, 0, {{"radiator", "", "radiator", ""}}}})),
        formed("star", make("Polaris", 1.0, {"head", "mind", "tank", "reactor", "frame", "tank", "garden", "frame", "engine"}, {{2, 0, {{"", "jets", "", "jets"}}}, {4, 1, {{"", "jets", "", "jets"}}}, {5, 0, {{"", "jets", "", "jets"}}}, {7, 1, {{"", "jets", "", "jets"}}}, {4, 0, {{"radiator", "", "", ""}}}, {7, 0, {{"radiator", "", "", ""}}}, {3, 0, {{"dish", "", "", ""}}}, {6, 0, {{"arm", "", "", ""}}}})),
        formed("cage", make("Bastion", 1.2, {"cabin", "mind", "tank", "tank", "lab", "reactor", "spine", "spine", "spine", "spine", "twin"}, {{2, 0, {{"jets", "jets", "", ""}}}, {3, 0, {{"", "", "jets", "jets"}}}, {6, 1, {{"radiator", "guard", "", ""}}}, {7, 1, {{"", "", "radiator", "guard"}}}, {8, 1, {{"guard", "", "", ""}}}, {9, 1, {{"", "", "guard", ""}}}, {6, 3, {{"jets", "jets", "", ""}}}, {7, 3, {{"", "", "jets", "jets"}}}, {5, 0, {{"", "arm", "", ""}}}, {4, 0, {{"", "", "", "dish"}}}})),
        formed("wedge", make("Manta", 1.0, {"cabin", "mind", "reactor", "tank", "tank", "frame", "frame", "tank", "tank", "engine"}, {{1, 0, {{"dish", "", "arm", ""}}}, {3, 0, {{"radiator", "", "", ""}}}, {4, 0, {{"radiator", "", "", ""}}}, {5, 1, {{"jets", "", "jets", ""}}}, {6, 1, {{"jets", "", "jets", ""}}}, {7, 0, {{"jets", "", "jets", "jets"}}}, {8, 0, {{"jets", "jets", "jets", ""}}}})),
        make("Mite", 0.1, {"head", "mind", "tank", "tank", "engine"}, {{1, 0, jets}, {2, 0, {{"radiator", "solar", "radiator", "solar"}}}}),
        make("Scout", 0.3, {"head", "mind", "tank", "engine"}, {{1, 0, jets}, {2, 0, {{"radiator", "solar", "radiator", "solar"}}}, {3, 0, jets}}),
    };
}
// What the yard keeps: each is a drawing, good or bad, and no two have the same name.
inline bool drawings_valid(const std::vector<ShipDrawing>& all) {
    if (all.size() > drawings_most) return false;
    for (std::size_t i = 0; i < all.size(); ++i) {
        if (all[i].name.empty() || !drawing_refused(all[i]).empty()) return false;
        for (std::size_t j = 0; j < i; ++j) if (all[j].name == all[i].name) return false;
    }
    return true;
}
}  // namespace everward::simulation
