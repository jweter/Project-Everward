#pragma once
// Digger Drive Mk I on a game whose dock has its diggers (docs/DIGGER_DRIVE_MK1.md).
#include "dock_works_check.hpp"

inline void check_digger_drive(const std::string& json) {
    using namespace everward::binding; using namespace everward::simulation;
    SimCore s; assert(s.load_json(json));
    assert(s.save_json() == json && json.find("\"spots\"") == std::string::npos);   // untouched, a save is what it was
    assert(s.works().diggers >= 1 && !s.steer_digger(1, 0) && !s.digger_dig_here() && !s.drive_digger(3) && !s.drive_digger(-1));
    const auto dug = [](SimCore& c) {
        const double was = c.dock().iron_kg + c.dock().given_iron_kg + c.dock().gas_kg + c.dock().given_gas_kg;
        assert(c.advance_ticks(100000000));
        return c.dock().iron_kg + c.dock().given_iron_kg + c.dock().gas_kg + c.dock().given_gas_kg - was;
    };
    assert(s.drive_digger(0) && s.driven_digger() && s.driven_digger()->which == 0);
    // By hand to the nearest seam: turn to it, and round whatever stops it.
    double spent = 0.0;
    for (; spent < 300.0; spent += 0.1) {
        const auto& h = *s.driven_digger();
        const auto lead = seam_lead(digger_at(s.works(), 0), h.nose);
        if (lead.far_m < 1.0) break;
        assert(s.steer_digger(1, lead.turn_rad > 0.06 ? 1 : lead.turn_rad < -0.06 ? -1 : 0) && s.advance_ticks(100000));
    }
    assert(spent < 60.0);
    s.steer_digger(0, 0);
    // Let go without a word and it is on its way back; a save on the way holds where it is.
    SimCore back; assert(back.load_json(s.save_json()) && !back.driven_digger() && digger_away(back.works(), 0));
    assert(back.advance_ticks(60000000) && !digger_away(back.works(), 0) && !dock_seam_at(digger_at(back.works(), 0)));
    // Shown the seam, it stays, digs what is there, and a save knows it.
    assert(s.digger_dig_here() && !s.driven_digger() && dock_seam_at(digger_spot(s.works(), 0)));
    const std::string told = s.save_json(); SimCore again; assert(again.load_json(told) && again.save_json() == told);
    s.order_digging("both"); back.order_digging("both");
    assert(s.dig_now().kgps > back.dig_now().kgps + 0.19);
    if (s.dock().gas_kg < 300.0 && s.dock().iron_kg < 400.0 && back.dock().gas_kg < 300.0 && back.dock().iron_kg < 400.0) assert(dug(s) > dug(back));
    // Long enough for the bound on a save to matter, and forged places are refused.
    assert(s.advance_ticks(2000000000)); const std::string later = s.save_json(); assert(again.load_json(later));
    const auto at = told.find("\"spots\""); assert(at != std::string::npos);
    std::string forged = told; const auto digit = forged.find("0.", at); assert(digit != std::string::npos); forged.replace(digit, 2, "7.");
    assert(!again.load_json(forged));
    std::printf("DIGGER_DRIVE_NATIVE_PASS drive=%.1fs rate=%.2f\n", spent, s.dig_now().kgps);
}
