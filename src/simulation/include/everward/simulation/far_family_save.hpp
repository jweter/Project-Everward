#pragma once
// The family in a save (docs/FAR_FAMILY_MK1.md): `family` in the dock works of `orbit_v1`.
#include "everward/simulation/far_family.hpp"
#include "everward/simulation/json_value.hpp"
#include <stdexcept>

namespace everward::simulation {
inline JsonValue far_family_to_json(const FarFamily& f) {
    const auto whole = [](std::int64_t n) { return JsonValue(static_cast<double>(n)); };
    JsonValue o = JsonValue::make_object(), children = JsonValue::make_array(), letters = JsonValue::make_array(), places = JsonValue::make_array();
    for (const auto& c : f.children) {
        JsonValue q = JsonValue::make_object();
        q.set("better", JsonValue(c.better)); q.set("task", JsonValue(c.task)); q.set("name", JsonValue(c.name));
        q.set("parent", whole(c.parent)); q.set("at", whole(c.at)); q.set("to", whole(c.to)); q.set("leg", whole(static_cast<int>(c.leg)));
        q.set("left_s", JsonValue(c.left_s)); q.set("gas_kg", JsonValue(c.gas_kg)); q.set("dock", JsonValue(c.dock));
        q.set("told_settle", JsonValue(c.told_settle)); q.set("closer", JsonValue(c.closer)); q.set("asked", JsonValue(c.asked)); q.set("scar", JsonValue(c.scar));
        q.set("made", whole(c.made)); q.set("version", whole(c.version));
        children.push_back(std::move(q));
    }
    for (const auto& l : f.letters) {
        JsonValue q = JsonValue::make_object();
        q.set("who", whole(l.who)); q.set("kind", whole(static_cast<int>(l.kind))); q.set("place", whole(l.place)); q.set("other", whole(l.other));
        q.set("sent_s", JsonValue(l.sent_s)); q.set("bits", JsonValue(l.bits)); q.set("picture", JsonValue(l.picture)); q.set("read", JsonValue(l.read));
        letters.push_back(std::move(q));
    }
    for (std::size_t p = 0; p < far_places.size(); ++p) {
        JsonValue q = JsonValue::make_object();
        q.set("seen_by", whole(f.seen_by[p])); q.set("deep", JsonValue(f.deep[p]));
        places.push_back(std::move(q));
    }
    o.set("clock_s", JsonValue(f.clock_s)); o.set("ear", JsonValue(f.ear)); o.set("parcels", whole(f.parcels));
    o.set("got_gas_kg", JsonValue(f.got_gas_kg)); o.set("got_iron_kg", JsonValue(f.got_iron_kg)); o.set("got_heavy_kg", JsonValue(f.got_heavy_kg));
    o.set("children", std::move(children)); o.set("letters", std::move(letters)); o.set("places", std::move(places));
    return o;
}
inline FarFamily far_family_from_json(const JsonValue& o) {
    const auto whole = [](const JsonValue& v, double most) {
        const double x = v.as_double();
        if (!(x >= -1.0 && x <= most) || x != std::floor(x)) throw std::runtime_error("invalid family");
        return static_cast<std::int64_t>(x);
    };
    const auto small = [&](const JsonValue& v) { return static_cast<int>(whole(v, 1000.0)); };
    FarFamily f;
    f.clock_s = o.require("clock_s").as_double(); f.ear = o.require("ear").as_bool(); f.parcels = whole(o.require("parcels"), 1e9);
    f.got_gas_kg = o.require("got_gas_kg").as_double(); f.got_iron_kg = o.require("got_iron_kg").as_double(); f.got_heavy_kg = o.require("got_heavy_kg").as_double();
    for (const auto& q : o.require("children").as_array()) {
        FarChild c;
        c.better = q.require("better").as_string(); c.task = q.require("task").as_string(); c.name = q.require("name").as_string();
        c.parent = small(q.require("parent")); c.at = small(q.require("at")); c.to = small(q.require("to")); c.leg = static_cast<FarLeg>(small(q.require("leg")));
        c.left_s = q.require("left_s").as_double(); c.gas_kg = q.require("gas_kg").as_double(); c.dock = q.require("dock").as_bool();
        c.told_settle = q.require("told_settle").as_bool(); c.closer = q.require("closer").as_bool(); c.asked = q.require("asked").as_bool(); c.scar = q.require("scar").as_bool();
        c.made = small(q.require("made"));
        if (const JsonValue* v = q.find("version")) c.version = small(*v);
        f.children.push_back(std::move(c));
    }
    for (const auto& q : o.require("letters").as_array())
        f.letters.push_back({small(q.require("who")), static_cast<FarNews>(small(q.require("kind"))), small(q.require("place")), q.require("sent_s").as_double(),
            q.require("bits").as_double(), small(q.require("other")), q.require("picture").as_bool(), q.require("read").as_bool()});
    const auto& places = o.require("places").as_array();
    if (places.size() != far_places.size() || f.children.empty()) throw std::runtime_error("invalid family");
    for (std::size_t p = 0; p < places.size(); ++p) { f.seen_by[p] = small(places[p].require("seen_by")); f.deep[p] = places[p].require("deep").as_bool(); }
    return f;
}
}  // namespace everward::simulation
