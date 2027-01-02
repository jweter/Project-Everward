// Docking, hauling and life in orbit, on a game that was really played there
// (docs/WHOLE_AGAIN_MK1.md, docs/HAULER_MK1.md, docs/WHOLE_FLIGHT_MK1.md, docs/SPACE_DOCK_MK1.md).
// Usage: docking_native_smoke tools/godot/world-spike/earned_eye/orbit_save.json
#include "docking_check.hpp"
#include "hauler_check.hpp"
#include "whole_flight_check.hpp"
#include "tow_check.hpp"
#include "successor_check.hpp"
#include "family_check.hpp"
#include "factory_check.hpp"
#include "yard_check.hpp"
#include "living_world_check.hpp"
#include "voyage_check.hpp"
#include "old_wrecks_check.hpp"
#include "change_of_body_check.hpp"
#include "digger_drive_check.hpp"
#include "control_center_check.hpp"
#include "new_worlds_check.hpp"
#include "station_check.hpp"

#include <fstream>
#include <iterator>

int main(int count, char** words) {
    assert(count == 2);
    std::ifstream file(words[1]);
    assert(file);
    const std::string save{std::istreambuf_iterator<char>(file), {}};
    everward::binding::SimCore played;
    assert(played.load_json(save));
    check_tow_to_stern(played.save_json());
    const auto welded = check_hauler(check_docking(played.save_json()));
    check_tow_to_rock(welded);
    const auto mended = check_freight(check_dock_works(check_space_dock(check_whole_flight(welded))));
    check_yard(check_factory(mended));
    const auto gone = check_successor(mended);
    check_family(gone);
    check_old_wrecks(check_voyage(mended));
    check_living_world(gone);
    check_change_of_body(mended, "hold");
    check_change_of_body(mended, "engine");
    check_digger_drive(mended);
    check_control_center(mended);
    check_new_worlds(mended);
    check_station(mended);
}
