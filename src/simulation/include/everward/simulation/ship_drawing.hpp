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
inline constexpr double drawing_size_min = 0.2, drawing_size_max = 3.0;
inline constexpr std::size_t drawing_body_most = 16, drawing_name_most = 24, drawings_most = 12;

inline const DrawingPart* drawing_part(std::string_view id) {
    for (const auto& p : drawing_parts) if (p.id == id) return &p;
    return nullptr;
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
    bool operator==(const ShipDrawing&) const = default;
};

// Why this is no drawing at all, "" when it is one. It may still be a bad ship: see drawing_faults.
inline std::string drawing_refused(const ShipDrawing& d) {
    if (d.name.size() > drawing_name_most) return "The name is too long";
    if (!std::isfinite(d.size) || d.size < drawing_size_min || d.size > drawing_size_max) return "The yard cannot build that size";
    if (d.body.size() > drawing_body_most) return "The ship is too long for the yard";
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
inline double drawing_long_m(const ShipDrawing& d) {
    double x = 0.0; for (const auto& id : d.body) x += drawing_part(id)->long_m; return x * d.size;
}
// How far behind the nose a row of small collars is.
inline double drawing_row_m(const ShipDrawing& d, int on, int row) {
    double x = 0.0; for (int i = 0; i < on; ++i) x += drawing_part(d.body[static_cast<std::size_t>(i)])->long_m;
    const auto* p = drawing_part(d.body[static_cast<std::size_t>(on)]);
    return (x + p->long_m * (row + 0.5) / p->collars) * d.size;
}

struct DrawingNumbers {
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
// Of a drawing that is one.
inline DrawingNumbers drawing_numbers(const ShipDrawing& d) {
    DrawingNumbers n;
    const double line = d.size, face = line * line, room = face * line;
    struct Lump { double x, y, z, dry, gas, own; };   // own: its own spin inertia about its middle, for each kg
    std::vector<Lump> lumps;
    const auto add = [&](const DrawingPart& p, double x, double y, double z, double own) {
        n.iron_kg += p.iron_kg * room; n.heavy_kg += p.heavy_kg * room; n.gas_kg += p.gas_kg * room; n.stores_kg += p.stores_kg * room;
        (p.power_w > 0.0 ? n.power_made_w : n.power_used_w) += std::abs(p.power_w) * room;
        n.heat_w += p.heat_w * (p.thrust_n > 0.0 ? face : room); n.shed_w += p.shed_w * face; n.sun_w += p.sun_w * face;
        n.thrust_n += p.thrust_n * face; n.jets_n += p.jets_n * face;
        lumps.push_back({x, y, z, (p.iron_kg + p.heavy_kg) * room, p.gas_kg * room, own});
    };
    double at = 0.0;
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
        if (f.part == "leg") ++n.legs;
    }
    n.dry_kg = n.iron_kg + n.heavy_kg;
    n.shed_w += drawing_hull_w_m2 * 2.0 * 3.14159265358979323846 * drawing_radius_m * line * at;
    n.work_s = drawing_work_s_per_kg * n.dry_kg;
    const double full = n.dry_kg + n.gas_kg;
    if (full <= 0.0) return n;
    double x = 0.0, y = 0.0, z = 0.0;
    for (const auto& l : lumps) {x += l.x * (l.dry + l.gas); y += l.y * l.dry; z += l.z * l.dry;}
    n.middle_m = x / full; n.aside_m = std::hypot(y, z) / n.dry_kg;
    double inertia = 0.0;                // the larger of pitch and yaw
    for (const bool pitch : {true, false}) {
        double sum = 0.0;
        for (const auto& l : lumps) {const double a = l.x - n.middle_m, b = pitch ? l.z : l.y; sum += (l.dry + l.gas) * (a * a + b * b + l.own);}
        inertia = std::max(inertia, sum);
    }
    n.gyration_m = std::sqrt(inertia / full);
    for (const auto& f : d.outside) n.torque_nm += drawing_part(f.part)->jets_n * face * std::abs(drawing_row_m(d, f.on, f.row) - n.middle_m);
    n.jet_arm_m = n.jets_n > 0.0 ? n.torque_nm / n.jets_n : 0.0;
    n.speed_mps = n.thrust_n > 0.0 ? drawing_exhaust_mps * std::log(full / n.dry_kg) : 0.0;
    n.push_mps2 = n.thrust_n / full;
    n.about_s = n.torque_nm > 0.0 ? 2.0 * std::sqrt(3.14159265358979323846 * inertia / n.torque_nm) : 0.0;
    return n;
}

struct DrawingFault { std::string id, words; int part{-1}; };   // part: the body part it is about, or -1
// What keeps the drawing from being a ship that flies, the worst first. Empty: it can be built.
inline std::vector<DrawingFault> drawing_faults(const ShipDrawing& d) {
    std::vector<DrawingFault> out;
    if (d.body.empty()) return {{"empty", "Begin with a nose", -1}};
    const auto has = [&](std::string_view id) {return std::find(d.body.begin(), d.body.end(), id) != d.body.end();};
    if (drawing_part(d.body.front())->place != DrawingPlace::nose) out.push_back({"nose", "It has no nose, so it cannot see", 0});
    if (!has("mind")) out.push_back({"mind", "Nobody is home: it needs a computer", -1});
    if (drawing_part(d.body.back())->place != DrawingPlace::stern) out.push_back({"engine", "It has no engine at its stern", static_cast<int>(d.body.size()) - 1});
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
