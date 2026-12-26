#pragma once
// First Successor Mk I (docs/FIRST_SUCCESSOR_MK1.md). Versioned gameplay balance (v1).
//
// The first thing the probe makes that is not a tool. Its maker chooses the one thing it does
// better, what it is told to do first, its name, and the name of the design it is built to. The dock builds it a piece at a time inside
// its ring. Whole, it lies there until it is woken; awake, it stays until it is let go. After
// that nobody steers it.
#include "everward/simulation/dock_works.hpp"
#include "everward/simulation/whole_flight.hpp"

namespace everward::simulation {
// What a child can do, beside what its maker can: 1 is the same.
struct SuccessorForm { double exhaust_mps{}, sight{1.0}, hold{1.0}; };
inline SuccessorForm successor_form(std::string_view better) {
    SuccessorForm f{whole_craft_mended.exhaust_mps};
    if (better == "engine") f.exhaust_mps = 6500.0;
    if (better == "eye") f.sight = 2.0;
    if (better == "hold") f.hold = 2.0;
    return f;
}
inline constexpr double successor_dry_kg = successor_pieces * (successor_piece_iron_kg + successor_piece_heavy_kg);
static_assert(far_dry_kg == successor_dry_kg && far_tank_kg == successor_gas_kg);
// The speed a full tank gives it.
inline double successor_reach_mps(const SuccessorForm& f) { return f.exhaust_mps * std::log(1.0 + successor_gas_kg / successor_dry_kg); }

// Why one cannot be designed yet, "" when it can.
inline std::string successor_blocker(const DockWorks& w) {
    if (w.child.begun() && w.child.gone_s < 0.0) return "There is one already: " + w.child.name;
    if (w.child.begun() && w.child.gone_s < far_seen_leaving_s) return "Let " + w.child.name + " get clear of the dock first";
    if (!w.engine) return "Mend the main engine first";
    if (w.family.children.size() >= family_most) return "The family is as large as you can listen to";
    return {};
}
inline bool successor_begin(DockWorks& w, std::string_view better, std::string_view task, std::string_view name, std::string_view design = {}, int maker = 1) {
    if (!successor_blocker(w).empty() || (!design.empty() && !successor_name_ok(design))) return false;
    Successor c; c.better = better; c.task = task; c.name = name;
    if (!c.begun() || !successor_valid(c)) return false;
    // No two of them answer to one name.
    if (std::any_of(w.family.children.begin(), w.family.children.end(), [&](const auto& o) { return o.name == name; }) || w.body.name == name) return false;
    c.version = design_for(w.designs, design, better, maker);
    if (c.version == 0) return false;
    w.child = std::move(c);
    return true;
}
// What the next piece waits for, "" when nothing. own_iron_kg: what the probe can add from beside the rock.
inline std::string successor_wait(const DockWorks& w, const SpaceDock& d, double own_iron_kg) {
    const auto& c = w.child;
    if (!c.begun() || c.whole() || c.piece_s > 0.0) return {};
    const auto kg = [](double x) { return std::to_string(static_cast<int>(x)) + " kg"; };
    if (w.heavy_kg() + 1e-9 < successor_piece_heavy_kg) return "The next piece takes " + kg(successor_piece_heavy_kg) + " of heavy metal: have a freighter bring it";
    if (d.iron_kg + own_iron_kg + 1e-9 < successor_piece_iron_kg) return "The next piece takes " + kg(successor_piece_iron_kg) + " of iron: the diggers are at it";
    return {};
}
// Returns the iron the probe gave.
inline double successor_step_v1(DockWorks& w, SpaceDock& d, double own_iron_kg, double dt) {
    auto& c = w.child;
    if (c.gone_s >= 0.0) { c.gone_s += dt; return 0.0; }
    if (!c.begun() || c.whole()) return 0.0;
    double gave = 0.0;
    if (c.piece_s <= 0.0) {
        if (!successor_wait(w, d, own_iron_kg).empty()) return 0.0;
        const double own = std::min(d.iron_kg, successor_piece_iron_kg);
        d.iron_kg -= own;
        gave = successor_piece_iron_kg - own;
        w.paid_iron_kg += gave;
    }
    c.piece_s += dt;
    if (c.piece_s + 1e-9 >= successor_piece_s) { c.piece_s = 0.0; ++c.pieces; }
    return gave;
}
inline std::string successor_wake_blocker(const DockWorks& w, const SpaceDock& d, double own_gas_kg) {
    const auto& c = w.child;
    if (!c.whole()) return "It is not whole yet";
    if (c.awake) return c.name + " is awake";
    if (d.gas_kg + own_gas_kg + 1e-9 < successor_gas_kg) return "It leaves with " + std::to_string(static_cast<int>(successor_gas_kg)) + " kg of gas: the diggers are at it";
    return {};
}
struct SuccessorWoke { bool ok{}; double gas_kg{}; };   // gas_kg: what the probe gave
inline SuccessorWoke successor_wake(DockWorks& w, SpaceDock& d, double own_gas_kg) {
    if (!successor_wake_blocker(w, d, own_gas_kg).empty()) return {};
    const double own = std::min(d.gas_kg, successor_gas_kg);
    d.gas_kg -= own;
    w.paid_gas_kg += successor_gas_kg - own;
    w.child.awake = true;
    return {true, successor_gas_kg - own};
}
inline bool successor_release(DockWorks& w) {
    if (!w.child.awake || w.child.gone_s >= 0.0) return false;
    w.child.gone_s = 0.0;
    far_leave(w.family, w.child.better, w.child.task, w.child.name, -1, -1);
    w.family.children.back().version = w.child.version;
    return true;
}
// What those who left are doing. A parcel goes into the dock's stores; what has no room there is lost.
inline void family_step_v1(DockWorks& w, SpaceDock& d, double dt) {
    const auto got = far_step_v1(w.family, w.child.name, dt);
    designs_fill(w);
    d.gas_kg = std::max(d.gas_kg, std::min(d.gas_room_kg(), d.gas_kg + got.gas_kg));
    d.iron_kg = std::max(d.iron_kg, std::min(d.iron_room_kg(), d.iron_kg + got.iron_kg));
}
}  // namespace everward::simulation
