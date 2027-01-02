#include "everward_sim.h"

#include <godot_cpp/core/class_db.hpp>

namespace godot {

void EverwardSim::_bind_methods() {
    ClassDB::bind_method(D_METHOD("reset"), &EverwardSim::reset);
    ClassDB::bind_method(D_METHOD("setup_research_bench"), &EverwardSim::setup_research_bench);
    ClassDB::bind_method(D_METHOD("setup_specimen_research_preview", "x", "y", "z"), &EverwardSim::setup_specimen_research_preview);
    ClassDB::bind_method(D_METHOD("seat_preview_crusher"), &EverwardSim::seat_preview_crusher);
    ClassDB::bind_method(D_METHOD("set_preview_crusher_load", "step"), &EverwardSim::set_preview_crusher_load);
    ClassDB::bind_method(D_METHOD("release_preview_crusher"), &EverwardSim::release_preview_crusher);
    ClassDB::bind_method(D_METHOD("get_preview_crusher_force_n"), &EverwardSim::get_preview_crusher_force_n);
    ClassDB::bind_method(D_METHOD("get_preview_crusher_travel_m"), &EverwardSim::get_preview_crusher_travel_m);
    ClassDB::bind_method(D_METHOD("is_preview_crusher_seated"), &EverwardSim::is_preview_crusher_seated);
    ClassDB::bind_method(D_METHOD("is_research_bench"), &EverwardSim::is_research_bench);
    ClassDB::bind_method(D_METHOD("get_research_samples"), &EverwardSim::get_research_samples);
    ClassDB::bind_method(D_METHOD("get_research_questions", "lot"), &EverwardSim::get_research_questions);
    ClassDB::bind_method(D_METHOD("run_research_question", "lot", "id"), &EverwardSim::run_research_question);
    ClassDB::bind_method(D_METHOD("get_research_observations"), &EverwardSim::get_research_observations);
    ClassDB::bind_method(D_METHOD("get_research_knowledge"), &EverwardSim::get_research_knowledge);
    ClassDB::bind_method(D_METHOD("get_cell_assembly_blocker","positive","negative","electrolyte","separator"),&EverwardSim::get_cell_assembly_blocker);
    ClassDB::bind_method(D_METHOD("assemble_test_cell","positive","negative","electrolyte","separator"),&EverwardSim::assemble_test_cell);
    ClassDB::bind_method(D_METHOD("get_test_cells"),&EverwardSim::get_test_cells);
    ClassDB::bind_method(D_METHOD("get_specimen_load_blocker","lot"),&EverwardSim::get_specimen_load_blocker);
    ClassDB::bind_method(D_METHOD("get_cell_role_status","lot"),&EverwardSim::get_cell_role_status);
    ClassDB::bind_method(D_METHOD("get_cell_trial_blocker","roles"),&EverwardSim::get_cell_trial_blocker);
    ClassDB::bind_method(D_METHOD("trial_cell_stack","roles"),&EverwardSim::trial_cell_stack);
    ClassDB::bind_method(D_METHOD("get_gas_capture_reserve_j","lot"),&EverwardSim::get_gas_capture_reserve_j);
    ClassDB::bind_method(D_METHOD("get_energy_capacity_j"),&EverwardSim::get_energy_capacity_j);
    ClassDB::bind_method(D_METHOD("configure_awakening_energy"),&EverwardSim::configure_awakening_energy);
    ClassDB::bind_method(D_METHOD("get_awakening_energy"),&EverwardSim::get_awakening_energy);
    ClassDB::bind_method(D_METHOD("get_optical_lens"),&EverwardSim::get_optical_lens);
    ClassDB::bind_method(D_METHOD("get_local_gravity"),&EverwardSim::get_local_gravity);
    ClassDB::bind_method(D_METHOD("get_flight_readiness"),&EverwardSim::get_flight_readiness);
    ClassDB::bind_method(D_METHOD("get_flight_core"),&EverwardSim::get_flight_core);
    ClassDB::bind_method(D_METHOD("get_propellant_run"),&EverwardSim::get_propellant_run);
    ClassDB::bind_method(D_METHOD("get_propellant_run_blocker","outcrop","target_kg"),&EverwardSim::get_propellant_run_blocker);
    ClassDB::bind_method(D_METHOD("start_propellant_run","outcrop","target_kg"),&EverwardSim::start_propellant_run);
    ClassDB::bind_method(D_METHOD("stop_propellant_run"),&EverwardSim::stop_propellant_run);
    ClassDB::bind_method(D_METHOD("get_strip_blocker","section_id"),&EverwardSim::get_strip_blocker);
    ClassDB::bind_method(D_METHOD("start_strip","section_id"),&EverwardSim::start_strip);
    ClassDB::bind_method(D_METHOD("stop_strip"),&EverwardSim::stop_strip);
    ClassDB::bind_method(D_METHOD("get_laboratory"),&EverwardSim::get_laboratory);
    ClassDB::bind_method(D_METHOD("set_lab_test","id","on"),&EverwardSim::set_lab_test);
    ClassDB::bind_method(D_METHOD("set_lab_kept","lot","keep"),&EverwardSim::set_lab_kept);
    ClassDB::bind_method(D_METHOD("set_laboratory_working","on"),&EverwardSim::set_laboratory_working);
    ClassDB::bind_method(D_METHOD("set_lab_cut","on"),&EverwardSim::set_lab_cut);
    ClassDB::bind_method(D_METHOD("set_lab_fetch","on"),&EverwardSim::set_lab_fetch);
    ClassDB::bind_method(D_METHOD("set_lab_project","on"),&EverwardSim::set_lab_project);
    ClassDB::bind_method(D_METHOD("set_lab_needs","jobs","spare"),&EverwardSim::set_lab_needs);
    ClassDB::bind_method(D_METHOD("set_laboratory_clear","clear"),&EverwardSim::set_laboratory_clear);
    ClassDB::bind_method(D_METHOD("get_recycler"),&EverwardSim::get_recycler);
    ClassDB::bind_method(D_METHOD("set_recycler_automatic","on"),&EverwardSim::set_recycler_automatic);
    ClassDB::bind_method(D_METHOD("order_recycling","lot","on"),&EverwardSim::order_recycling);
    ClassDB::bind_method(D_METHOD("get_neighbour"),&EverwardSim::get_neighbour);
    ClassDB::bind_method(D_METHOD("get_lessons"),&EverwardSim::get_lessons);
    ClassDB::bind_method(D_METHOD("get_known_recipes"),&EverwardSim::get_known_recipes);
    ClassDB::bind_method(D_METHOD("get_learn_blocker","what","rocks"),&EverwardSim::get_learn_blocker);
    ClassDB::bind_method(D_METHOD("learn","what","rocks"),&EverwardSim::learn);
    ClassDB::bind_method(D_METHOD("get_parcel_stock"),&EverwardSim::get_parcel_stock);
    ClassDB::bind_method(D_METHOD("get_send_blocker","key","kg"),&EverwardSim::get_send_blocker);
    ClassDB::bind_method(D_METHOD("send_parcel","id","to","key","kg"),&EverwardSim::send_parcel);
    ClassDB::bind_method(D_METHOD("get_receive_blocker","id","key","kg"),&EverwardSim::get_receive_blocker);
    ClassDB::bind_method(D_METHOD("receive_parcel","id","key","kg"),&EverwardSim::receive_parcel);
    ClassDB::bind_method(D_METHOD("settle_parcel","id","taken"),&EverwardSim::settle_parcel);
    ClassDB::bind_method(D_METHOD("set_company","near","study_pace"),&EverwardSim::set_company);
    ClassDB::bind_method(D_METHOD("puff_hand"),&EverwardSim::puff_hand);
    ClassDB::bind_method(D_METHOD("tell_parcel","id"),&EverwardSim::tell_parcel);
    ClassDB::bind_method(D_METHOD("take_back_parcel","id"),&EverwardSim::take_back_parcel);
    ClassDB::bind_method(D_METHOD("get_bulk_degas","outcrop"),&EverwardSim::get_bulk_degas);
    ClassDB::bind_method(D_METHOD("get_bulk_degas_blocker","outcrop"),&EverwardSim::get_bulk_degas_blocker);
    ClassDB::bind_method(D_METHOD("start_bulk_degas","outcrop"),&EverwardSim::start_bulk_degas);
    ClassDB::bind_method(D_METHOD("stop_bulk_degas"),&EverwardSim::stop_bulk_degas);
    ClassDB::bind_method(D_METHOD("get_departure"),&EverwardSim::get_departure);
    ClassDB::bind_method(D_METHOD("start_departure"),&EverwardSim::start_departure);
    ClassDB::bind_method(D_METHOD("get_flight"),&EverwardSim::get_flight);
    ClassDB::bind_method(D_METHOD("fly","push","turn","brake"),&EverwardSim::fly);
    ClassDB::bind_method(D_METHOD("set_flight_scheme","id"),&EverwardSim::set_flight_scheme);
    ClassDB::bind_method(D_METHOD("start_docking"),&EverwardSim::start_docking);
    ClassDB::bind_method(D_METHOD("undock"),&EverwardSim::undock);
    ClassDB::bind_method(D_METHOD("call_tow"),&EverwardSim::call_tow);
    ClassDB::bind_method(D_METHOD("get_hauler"),&EverwardSim::get_hauler);
    ClassDB::bind_method(D_METHOD("send_hauler","cargo","keep_going"),&EverwardSim::send_hauler);
    ClassDB::bind_method(D_METHOD("recall_hauler"),&EverwardSim::recall_hauler);
    ClassDB::bind_method(D_METHOD("get_dock"),&EverwardSim::get_dock);
    ClassDB::bind_method(D_METHOD("order_dock","on"),&EverwardSim::order_dock);
    ClassDB::bind_method(D_METHOD("get_works"),&EverwardSim::get_works);
    ClassDB::bind_method(D_METHOD("make_at_dock","what"),&EverwardSim::make_at_dock);
    ClassDB::bind_method(D_METHOD("order_digging","what"),&EverwardSim::order_digging);
    ClassDB::bind_method(D_METHOD("drive_digger","which"),&EverwardSim::drive_digger);
    ClassDB::bind_method(D_METHOD("steer_digger","forward","turn"),&EverwardSim::steer_digger);
    ClassDB::bind_method(D_METHOD("digger_dig_here"),&EverwardSim::digger_dig_here);
    ClassDB::bind_method(D_METHOD("let_go_digger"),&EverwardSim::let_go_digger);
    ClassDB::bind_method(D_METHOD("get_digger_drive"),&EverwardSim::get_digger_drive);
    ClassDB::bind_method(D_METHOD("get_dock_field"),&EverwardSim::get_dock_field);
    ClassDB::bind_method(D_METHOD("order_survey","on"),&EverwardSim::order_survey);
    ClassDB::bind_method(D_METHOD("study_program","id"),&EverwardSim::study_program);
    ClassDB::bind_method(D_METHOD("keep_studying","on"),&EverwardSim::keep_studying);
    ClassDB::bind_method(D_METHOD("spin_collectors","on"),&EverwardSim::spin_collectors);
    ClassDB::bind_method(D_METHOD("list_build","what"),&EverwardSim::list_build);
    ClassDB::bind_method(D_METHOD("list_sooner","i"),&EverwardSim::list_sooner);
    ClassDB::bind_method(D_METHOD("list_drop","i"),&EverwardSim::list_drop);
    ClassDB::bind_method(D_METHOD("list_work","on"),&EverwardSim::list_work);
    ClassDB::bind_method(D_METHOD("send_seed","stone"),&EverwardSim::send_seed);
    ClassDB::bind_method(D_METHOD("send_heart","form"),&EverwardSim::send_heart);
    ClassDB::bind_method(D_METHOD("ask_section","at","kind"),&EverwardSim::ask_section);
    ClassDB::bind_method(D_METHOD("drop_section","at"),&EverwardSim::drop_section);
    ClassDB::bind_method(D_METHOD("great_sets_out","name"),&EverwardSim::great_sets_out);
    ClassDB::bind_method(D_METHOD("order_yards","stone","copying"),&EverwardSim::order_yards);
    ClassDB::bind_method(D_METHOD("order_fins","stone"),&EverwardSim::order_fins);
    ClassDB::bind_method(D_METHOD("grow_lens"),&EverwardSim::grow_lens);
    ClassDB::bind_method(D_METHOD("send_light","job"),&EverwardSim::send_light);
    ClassDB::bind_method(D_METHOD("send_tug"),&EverwardSim::send_tug);
    ClassDB::bind_method(D_METHOD("fly_tug"),&EverwardSim::fly_tug);
    ClassDB::bind_method(D_METHOD("steer_tug","along","across","out"),&EverwardSim::steer_tug);
    ClassDB::bind_method(D_METHOD("let_go_tug"),&EverwardSim::let_go_tug);
    ClassDB::bind_method(D_METHOD("get_tug"),&EverwardSim::get_tug);
    ClassDB::bind_method(D_METHOD("order_factory", "what", "body", "n"), &EverwardSim::order_factory);
    ClassDB::bind_method(D_METHOD("set_factory_working", "on"), &EverwardSim::set_factory_working);
    ClassDB::bind_method(D_METHOD("get_yard"), &EverwardSim::get_yard);
    ClassDB::bind_method(D_METHOD("order_yard", "part"), &EverwardSim::order_yard);
    ClassDB::bind_method(D_METHOD("name_yard_ship", "name"), &EverwardSim::name_yard_ship);
    ClassDB::bind_method(D_METHOD("get_drawing_parts"), &EverwardSim::get_drawing_parts);
    ClassDB::bind_method(D_METHOD("get_drawing_starts"), &EverwardSim::get_drawing_starts);
    ClassDB::bind_method(D_METHOD("get_drawing_makes"), &EverwardSim::get_drawing_makes);
    ClassDB::bind_method(D_METHOD("check_refit", "which", "drawing"), &EverwardSim::check_refit);
    ClassDB::bind_method(D_METHOD("refit_ship", "which", "drawing"), &EverwardSim::refit_ship);
    ClassDB::bind_method(D_METHOD("get_drawing_forms"), &EverwardSim::get_drawing_forms);
    ClassDB::bind_method(D_METHOD("get_drawing_frame", "drawing"), &EverwardSim::get_drawing_frame);
    ClassDB::bind_method(D_METHOD("get_drawings"), &EverwardSim::get_drawings);
    ClassDB::bind_method(D_METHOD("check_drawing", "drawing", "was"), &EverwardSim::check_drawing);
    ClassDB::bind_method(D_METHOD("keep_drawing", "drawing", "was"), &EverwardSim::keep_drawing);
    ClassDB::bind_method(D_METHOD("drop_drawing", "name"), &EverwardSim::drop_drawing);
    ClassDB::bind_method(D_METHOD("get_ship_blocker", "name"), &EverwardSim::get_ship_blocker);
    ClassDB::bind_method(D_METHOD("begin_ship", "name"), &EverwardSim::begin_ship);
    ClassDB::bind_method(D_METHOD("call_off_ship"), &EverwardSim::call_off_ship);
    ClassDB::bind_method(D_METHOD("get_own_ships"), &EverwardSim::get_own_ships);
    ClassDB::bind_method(D_METHOD("get_own_wheel"), &EverwardSim::get_own_wheel);
    ClassDB::bind_method(D_METHOD("get_own_ship_blocker", "which"), &EverwardSim::get_own_ship_blocker);
    ClassDB::bind_method(D_METHOD("fly_own_ship", "which"), &EverwardSim::fly_own_ship);
    ClassDB::bind_method(D_METHOD("steer_own_ship", "push", "turn", "brake"), &EverwardSim::steer_own_ship);
    ClassDB::bind_method(D_METHOD("hold_own_ship"), &EverwardSim::hold_own_ship);
    ClassDB::bind_method(D_METHOD("look_from_own_ship", "site", "way"), &EverwardSim::look_from_own_ship);
    ClassDB::bind_method(D_METHOD("let_go_own_ship"), &EverwardSim::let_go_own_ship);
    ClassDB::bind_method(D_METHOD("tow_own_ship", "which"), &EverwardSim::tow_own_ship);
    ClassDB::bind_method(D_METHOD("fill_own_ship"), &EverwardSim::fill_own_ship);
    ClassDB::bind_method(D_METHOD("start_trial", "on"), &EverwardSim::start_trial);
    ClassDB::bind_method(D_METHOD("get_berth"), &EverwardSim::get_berth);
    ClassDB::bind_method(D_METHOD("order_freight","which","body"),&EverwardSim::order_freight);
    ClassDB::bind_method(D_METHOD("get_successor"),&EverwardSim::get_successor);
    ClassDB::bind_method(D_METHOD("get_successor_form","better"),&EverwardSim::get_successor_form);
    ClassDB::bind_method(D_METHOD("design_successor","better","task","name","design"),&EverwardSim::design_successor,DEFVAL(""));
    ClassDB::bind_method(D_METHOD("get_designs"),&EverwardSim::get_designs);
    ClassDB::bind_method(D_METHOD("wake_successor"),&EverwardSim::wake_successor);
    ClassDB::bind_method(D_METHOD("release_successor"),&EverwardSim::release_successor);
    ClassDB::bind_method(D_METHOD("get_family"),&EverwardSim::get_family);
    ClassDB::bind_method(D_METHOD("tell_child","which","what"),&EverwardSim::tell_child);
    ClassDB::bind_method(D_METHOD("read_letter","which"),&EverwardSim::read_letter);
    ClassDB::bind_method(D_METHOD("move_in"),&EverwardSim::move_in);
    ClassDB::bind_method(D_METHOD("order_legacy","digs"),&EverwardSim::order_legacy);
    ClassDB::bind_method(D_METHOD("switch_body"),&EverwardSim::switch_body);
    ClassDB::bind_method(D_METHOD("get_legacy"),&EverwardSim::get_legacy);
    ClassDB::bind_method(D_METHOD("keep_station","on"),&EverwardSim::keep_station);
    ClassDB::bind_method(D_METHOD("start_weld"),&EverwardSim::start_weld);
    ClassDB::bind_method(D_METHOD("get_rock_surface","ways"),&EverwardSim::get_rock_surface);
    ClassDB::bind_method(D_METHOD("get_place_surface","place","ways"),&EverwardSim::get_place_surface);
    ClassDB::bind_method(D_METHOD("get_place_lobes","place"),&EverwardSim::get_place_lobes);
    ClassDB::bind_method(D_METHOD("get_voyage"),&EverwardSim::get_voyage);
    ClassDB::bind_method(D_METHOD("plot_voyage","to","side"),&EverwardSim::plot_voyage);
    ClassDB::bind_method(D_METHOD("forget_voyage"),&EverwardSim::forget_voyage);
    ClassDB::bind_method(D_METHOD("get_old_wrecks"),&EverwardSim::get_old_wrecks);
    ClassDB::bind_method(D_METHOD("get_wreck_limbs"),&EverwardSim::get_wreck_limbs);
    ClassDB::bind_method(D_METHOD("ask_float_ring"),&EverwardSim::ask_float_ring);
    ClassDB::bind_method(D_METHOD("flash_at_wreck"),&EverwardSim::flash_at_wreck);
    ClassDB::bind_method(D_METHOD("get_living_world"),&EverwardSim::get_living_world);
    ClassDB::bind_method(D_METHOD("get_world_sky"),&EverwardSim::get_world_sky);
    ClassDB::bind_method(D_METHOD("get_world_sky_at","t_s"),&EverwardSim::get_world_sky_at);
    ClassDB::bind_method(D_METHOD("get_world_beasts"),&EverwardSim::get_world_beasts);
    ClassDB::bind_method(D_METHOD("get_world_ground","places"),&EverwardSim::get_world_ground);
    ClassDB::bind_method(D_METHOD("get_world_trees","part"),&EverwardSim::get_world_trees);
    ClassDB::bind_method(D_METHOD("get_world_patch","corner","across","down","cell","hole_m"),&EverwardSim::get_world_patch);
    ClassDB::bind_method(D_METHOD("get_world_map","size","cell"),&EverwardSim::get_world_map);
    ClassDB::bind_method(D_METHOD("get_world_brook","from_z","to_z","step"),&EverwardSim::get_world_brook);
    ClassDB::bind_method(D_METHOD("get_world_warmth","bands"),&EverwardSim::get_world_warmth);
    ClassDB::bind_method(D_METHOD("read_world_light","on"),&EverwardSim::read_world_light);
    ClassDB::bind_method(D_METHOD("cross_to_world"),&EverwardSim::cross_to_world);
    ClassDB::bind_method(D_METHOD("drop_world_lander","on"),&EverwardSim::drop_world_lander);
    ClassDB::bind_method(D_METHOD("name_world","name"),&EverwardSim::name_world);
    ClassDB::bind_method(D_METHOD("light_world_lamp","on"),&EverwardSim::light_world_lamp);
    ClassDB::bind_method(D_METHOD("build_world_idea","id"),&EverwardSim::build_world_idea);
    ClassDB::bind_method(D_METHOD("build_world_body","kind"),&EverwardSim::build_world_body);
    ClassDB::bind_method(D_METHOD("be_world_body","kind"),&EverwardSim::be_world_body);
    ClassDB::bind_method(D_METHOD("say_as_body"),&EverwardSim::say_as_body);
    ClassDB::bind_method(D_METHOD("set_world_eye","eye"),&EverwardSim::set_world_eye);
    ClassDB::bind_method(D_METHOD("get_stars"),&EverwardSim::get_stars);
    ClassDB::bind_method(D_METHOD("get_star_light","star"),&EverwardSim::get_star_light);
    ClassDB::bind_method(D_METHOD("get_star_sharp","star","times"),&EverwardSim::get_star_sharp);
    ClassDB::bind_method(D_METHOD("mark_star","star","times"),&EverwardSim::mark_star);
    ClassDB::bind_method(D_METHOD("make_sail_part"),&EverwardSim::make_sail_part);
    ClassDB::bind_method(D_METHOD("cross_to_star","to"),&EverwardSim::cross_to_star);
    ClassDB::bind_method(D_METHOD("name_star","i","name"),&EverwardSim::name_star);
    ClassDB::bind_method(D_METHOD("get_new_worlds"),&EverwardSim::get_new_worlds);
    ClassDB::bind_method(D_METHOD("get_new_world","i"),&EverwardSim::get_new_world);
    ClassDB::bind_method(D_METHOD("get_new_sky_at","t","site"),&EverwardSim::get_new_sky_at);
    ClassDB::bind_method(D_METHOD("get_new_sky"),&EverwardSim::get_new_sky);
    ClassDB::bind_method(D_METHOD("get_new_ground_facts"),&EverwardSim::get_new_ground_facts);
    ClassDB::bind_method(D_METHOD("get_new_sights"),&EverwardSim::get_new_sights);
    ClassDB::bind_method(D_METHOD("get_new_ground","places"),&EverwardSim::get_new_ground);
    ClassDB::bind_method(D_METHOD("get_new_stones","part"),&EverwardSim::get_new_stones);
    ClassDB::bind_method(D_METHOD("get_new_patch","corner","across","down","cell","hole_m"),&EverwardSim::get_new_patch);
    ClassDB::bind_method(D_METHOD("get_new_map","size","cell","from","rows"),&EverwardSim::get_new_map);
    ClassDB::bind_method(D_METHOD("get_sky_plates"),&EverwardSim::get_sky_plates);
    ClassDB::bind_method(D_METHOD("get_sky_hint","radius"),&EverwardSim::get_sky_hint);
    ClassDB::bind_method(D_METHOD("open_sky"),&EverwardSim::open_sky);
    ClassDB::bind_method(D_METHOD("mark_sky","at"),&EverwardSim::mark_sky);
    ClassDB::bind_method(D_METHOD("cross_to_new_world","i","great"),&EverwardSim::cross_to_new_world,DEFVAL(-1));
    ClassDB::bind_method(D_METHOD("go_to_new_site","site"),&EverwardSim::go_to_new_site);
    ClassDB::bind_method(D_METHOD("hold_new_lander"),&EverwardSim::hold_new_lander);
    ClassDB::bind_method(D_METHOD("leave_new_site"),&EverwardSim::leave_new_site);
    ClassDB::bind_method(D_METHOD("name_new_world","i","name"),&EverwardSim::name_new_world);
    ClassDB::bind_method(D_METHOD("light_new_lamp","on"),&EverwardSim::light_new_lamp);
    ClassDB::bind_method(D_METHOD("get_growth","world","site"),&EverwardSim::get_growth);
    ClassDB::bind_method(D_METHOD("get_growth_here"),&EverwardSim::get_growth_here);
    ClassDB::bind_method(D_METHOD("get_growth_map"),&EverwardSim::get_growth_map);
    ClassDB::bind_method(D_METHOD("get_growth_trees","from_i","from_j","wide"),&EverwardSim::get_growth_trees);
    ClassDB::bind_method(D_METHOD("get_growth_next","seed"),&EverwardSim::get_growth_next);
    ClassDB::bind_method(D_METHOD("sow_seed","seed"),&EverwardSim::sow_seed);
    ClassDB::bind_method(D_METHOD("get_mills"),&EverwardSim::get_mills);
    ClassDB::bind_method(D_METHOD("build_mill"),&EverwardSim::build_mill);
    ClassDB::bind_method(D_METHOD("get_sea","world","site"),&EverwardSim::get_sea);
    ClassDB::bind_method(D_METHOD("get_sea_here"),&EverwardSim::get_sea_here);
    ClassDB::bind_method(D_METHOD("get_sea_map"),&EverwardSim::get_sea_map);
    ClassDB::bind_method(D_METHOD("get_sea_plants","from_i","from_j","wide"),&EverwardSim::get_sea_plants);
    ClassDB::bind_method(D_METHOD("get_sea_next","seed"),&EverwardSim::get_sea_next);
    ClassDB::bind_method(D_METHOD("sow_sea","seed"),&EverwardSim::sow_sea);
    ClassDB::bind_method(D_METHOD("dive","in"),&EverwardSim::dive);
    ClassDB::bind_method(D_METHOD("get_swarm"),&EverwardSim::get_swarm);
    ClassDB::bind_method(D_METHOD("get_swarm_blocker","name"),&EverwardSim::get_swarm_blocker);
    ClassDB::bind_method(D_METHOD("begin_swarm","name","count"),&EverwardSim::begin_swarm);
    ClassDB::bind_method(D_METHOD("melt_swarm"),&EverwardSim::melt_swarm);
    ClassDB::bind_method(D_METHOD("get_swarm_ring_blocker","tilt_deg"),&EverwardSim::get_swarm_ring_blocker);
    ClassDB::bind_method(D_METHOD("send_swarm","tilt_deg"),&EverwardSim::send_swarm);
    ClassDB::bind_method(D_METHOD("call_swarm"),&EverwardSim::call_swarm);
    ClassDB::bind_method(D_METHOD("get_swarm_spots"),&EverwardSim::get_swarm_spots);
    ClassDB::bind_method(D_METHOD("get_chart","world"),&EverwardSim::get_chart);
    ClassDB::bind_method(D_METHOD("scan_new_site","world","site","share"),&EverwardSim::scan_new_site);
    ClassDB::bind_method(D_METHOD("tap_at_colony"),&EverwardSim::tap_at_colony);
    ClassDB::bind_method(D_METHOD("call_kin","way"),&EverwardSim::call_kin);
    ClassDB::bind_method(D_METHOD("set_new_eye","eye"),&EverwardSim::set_new_eye);
    ClassDB::bind_method(D_METHOD("call_relief"),&EverwardSim::call_relief);
    ClassDB::bind_method(D_METHOD("get_hop"),&EverwardSim::get_hop);
    ClassDB::bind_method(D_METHOD("get_hop_plan","distance_m"),&EverwardSim::get_hop_plan);
    ClassDB::bind_method(D_METHOD("get_hop_blocker","direction","distance_m"),&EverwardSim::get_hop_blocker);
    ClassDB::bind_method(D_METHOD("get_hop_to_blocker","target_x"),&EverwardSim::get_hop_to_blocker);
    ClassDB::bind_method(D_METHOD("start_hop","direction","distance_m"),&EverwardSim::start_hop);
    ClassDB::bind_method(D_METHOD("start_hop_to","target_x"),&EverwardSim::start_hop_to);
    ClassDB::bind_method(D_METHOD("get_colour_filters"),&EverwardSim::get_colour_filters);
    ClassDB::bind_method(D_METHOD("poll_opening_cue", "recovery_blocked", "target", "interface_gain", "alert_gain"),
                         &EverwardSim::poll_opening_cue);
    ClassDB::bind_method(D_METHOD("start_ground_trial","direction"),&EverwardSim::start_ground_trial);
    ClassDB::bind_method(D_METHOD("start_ground_trial_to","target_x"),&EverwardSim::start_ground_trial_to);
    ClassDB::bind_method(D_METHOD("set_ground_drive","throttle","steer"),&EverwardSim::set_ground_drive);
    ClassDB::bind_method(D_METHOD("start_ground_turn","direction"),&EverwardSim::start_ground_turn);
    ClassDB::bind_method(D_METHOD("start_ground_turn_to","heading_degrees"),&EverwardSim::start_ground_turn_to);
    ClassDB::bind_method(D_METHOD("stop_ground_trial"),&EverwardSim::stop_ground_trial);
    ClassDB::bind_method(D_METHOD("get_battery_manufacture_blocker","lot","conductor","insulator"),&EverwardSim::get_battery_manufacture_blocker);
    ClassDB::bind_method(D_METHOD("manufacture_battery","lot","conductor","insulator"),&EverwardSim::manufacture_battery);
    ClassDB::bind_method(D_METHOD("get_cell_step_blocker","lot","step"),&EverwardSim::get_cell_step_blocker);
    ClassDB::bind_method(D_METHOD("run_cell_step","lot","step"),&EverwardSim::run_cell_step);
    ClassDB::bind_method(D_METHOD("stage_campaign_optics", "lot"), &EverwardSim::stage_campaign_optics);
    ClassDB::bind_method(D_METHOD("can_seat_campaign_crusher","lot"), &EverwardSim::can_seat_campaign_crusher);
    ClassDB::bind_method(D_METHOD("seat_campaign_crusher","lot"), &EverwardSim::seat_campaign_crusher);
    ClassDB::bind_method(D_METHOD("set_campaign_crusher_load","step"), &EverwardSim::set_campaign_crusher_load);
    ClassDB::bind_method(D_METHOD("release_campaign_crusher"), &EverwardSim::release_campaign_crusher);
    ClassDB::bind_method(D_METHOD("get_campaign_crusher_lot"), &EverwardSim::get_campaign_crusher_lot);
    ClassDB::bind_method(D_METHOD("get_campaign_crusher_load_n"), &EverwardSim::get_campaign_crusher_load_n);
    ClassDB::bind_method(D_METHOD("get_phase_cycle"), &EverwardSim::get_phase_cycle);
    ClassDB::bind_method(D_METHOD("can_stage_campaign_optics", "lot"), &EverwardSim::can_stage_campaign_optics);
    ClassDB::bind_method(D_METHOD("advance_ticks", "wall_ticks"), &EverwardSim::advance_ticks);
    ClassDB::bind_method(D_METHOD("get_tick"), &EverwardSim::get_tick);
    ClassDB::bind_method(D_METHOD("set_velocity", "x", "y", "z"), &EverwardSim::set_velocity);
    ClassDB::bind_method(D_METHOD("get_position"), &EverwardSim::get_position);
    ClassDB::bind_method(D_METHOD("get_velocity"), &EverwardSim::get_velocity);
    ClassDB::bind_method(D_METHOD("get_attitude"), &EverwardSim::get_attitude);
    ClassDB::bind_method(D_METHOD("adjust_attitude", "yaw", "pitch", "roll"), &EverwardSim::adjust_attitude);
    ClassDB::bind_method(D_METHOD("adjust_local_velocity", "x", "y", "z"), &EverwardSim::adjust_local_velocity);
    ClassDB::bind_method(D_METHOD("add_specimen","id","x","y","z","radius","lot","mass"), &EverwardSim::add_specimen);
    ClassDB::bind_method(D_METHOD("begin_specimen_acquisition","arm","target"), &EverwardSim::begin_specimen_acquisition);
    ClassDB::bind_method(D_METHOD("cancel_specimen_acquisition","arm"), &EverwardSim::cancel_specimen_acquisition);
    ClassDB::bind_method(D_METHOD("grasp_specimen","arm","target"), &EverwardSim::grasp_specimen);
    ClassDB::bind_method(D_METHOD("get_held_specimen","arm"), &EverwardSim::get_held_specimen);
    ClassDB::bind_method(D_METHOD("plan_specimen_delivery","arm"), &EverwardSim::plan_specimen_delivery);
    ClassDB::bind_method(D_METHOD("deliver_specimen","arm"), &EverwardSim::deliver_specimen);
    ClassDB::bind_method(D_METHOD("release_specimen","arm"), &EverwardSim::release_specimen);
    ClassDB::bind_method(D_METHOD("add_sphere_body", "id", "x", "y", "z", "radius"), &EverwardSim::add_sphere_body);
    ClassDB::bind_method(D_METHOD("clear_bodies"), &EverwardSim::clear_bodies);
    ClassDB::bind_method(D_METHOD("move_sphere_body", "id", "x", "y", "z"), &EverwardSim::move_sphere_body);
    ClassDB::bind_method(D_METHOD("add_deposit", "id", "x", "y", "z", "radius", "material_id", "display_name",
                                  "remaining_kg", "kg_per_cycle"),
                         &EverwardSim::add_deposit);
    ClassDB::bind_method(D_METHOD("is_surveyed", "id"), &EverwardSim::is_surveyed);
    ClassDB::bind_method(D_METHOD("get_world_deposit_remaining_kg", "id"), &EverwardSim::get_world_deposit_remaining_kg);
    ClassDB::bind_method(D_METHOD("start_scan", "target_id", "duration_s"), &EverwardSim::start_scan);
    ClassDB::bind_method(D_METHOD("cancel_scan"), &EverwardSim::cancel_scan);
    ClassDB::bind_method(D_METHOD("is_scanning"), &EverwardSim::is_scanning);
    ClassDB::bind_method(D_METHOD("get_scan_remaining_s"), &EverwardSim::get_scan_remaining_s);
    ClassDB::bind_method(D_METHOD("get_scan_target"), &EverwardSim::get_scan_target);
    ClassDB::bind_method(D_METHOD("toggle_arm", "arm"), &EverwardSim::toggle_arm);
    ClassDB::bind_method(D_METHOD("attach_tool", "arm"), &EverwardSim::attach_tool);
    ClassDB::bind_method(D_METHOD("detach_tool", "arm"), &EverwardSim::detach_tool);
    ClassDB::bind_method(D_METHOD("set_joint_targets", "arm", "shoulder", "elbow", "wrist"), &EverwardSim::set_joint_targets);
    ClassDB::bind_method(D_METHOD("get_arm_state", "arm"), &EverwardSim::get_arm_state);
    ClassDB::bind_method(D_METHOD("get_arm_points", "arm"), &EverwardSim::get_arm_points);
    ClassDB::bind_method(D_METHOD("plan_staging", "arm", "target_id"), &EverwardSim::plan_staging);
    ClassDB::bind_method(D_METHOD("plan_arm_path", "arm", "shoulder", "elbow", "wrist"), &EverwardSim::plan_arm_path);
    ClassDB::bind_method(D_METHOD("mine_deposit", "target_id"), &EverwardSim::mine_deposit);
    ClassDB::bind_method(D_METHOD("evaluate_mine", "target_id"), &EverwardSim::evaluate_mine);
    ClassDB::bind_method(D_METHOD("add_opening_outcrop", "id", "x", "y", "z", "radius", "remaining_kg"),
                         &EverwardSim::add_opening_outcrop);
    ClassDB::bind_method(D_METHOD("add_opening_ridge", "id", "x", "y", "z", "radius"), &EverwardSim::add_opening_ridge);
    ClassDB::bind_method(D_METHOD("get_outcrop", "id"), &EverwardSim::get_outcrop);
    ClassDB::bind_method(D_METHOD("get_outcrop_cut_blocker", "arm", "id", "px", "py", "pz"),
                         &EverwardSim::get_outcrop_cut_blocker);
    ClassDB::bind_method(D_METHOD("start_outcrop_cut", "arm", "id", "px", "py", "pz"), &EverwardSim::start_outcrop_cut);
    ClassDB::bind_method(D_METHOD("cancel_outcrop_cut"), &EverwardSim::cancel_outcrop_cut);
    ClassDB::bind_method(D_METHOD("get_last_outcrop_result"), &EverwardSim::get_last_outcrop_result);
    ClassDB::bind_method(D_METHOD("grow_opening_outcrop", "id", "total_kg"), &EverwardSim::grow_opening_outcrop);
    ClassDB::bind_method(D_METHOD("return_specimen", "id", "x", "y", "z", "radius", "lot", "mass"), &EverwardSim::return_specimen);
    ClassDB::bind_method(D_METHOD("get_piece_stamp"), &EverwardSim::get_piece_stamp);
    ClassDB::bind_method(D_METHOD("get_specimen_pieces", "id"), &EverwardSim::get_specimen_pieces);
    ClassDB::bind_method(D_METHOD("reclaim_drill_bit"), &EverwardSim::reclaim_drill_bit);
    ClassDB::bind_method(D_METHOD("get_fitted_drill_bit"), &EverwardSim::get_fitted_drill_bit);
    ClassDB::bind_method(D_METHOD("get_drill_bit_blocker", "lot"), &EverwardSim::get_drill_bit_blocker);
    ClassDB::bind_method(D_METHOD("start_drill_bit", "lot"), &EverwardSim::start_drill_bit);
    ClassDB::bind_method(D_METHOD("get_drill_blocker", "arm", "id"), &EverwardSim::get_drill_blocker);
    ClassDB::bind_method(D_METHOD("start_drill_pass", "arm", "id"), &EverwardSim::start_drill_pass);
    ClassDB::bind_method(D_METHOD("get_basin_survey"), &EverwardSim::get_basin_survey);
    ClassDB::bind_method(D_METHOD("start_basin_survey"), &EverwardSim::start_basin_survey);
    ClassDB::bind_method(D_METHOD("get_rock_light", "rock"), &EverwardSim::get_rock_light);
    ClassDB::bind_method(D_METHOD("start_rock_reading", "rock"), &EverwardSim::start_rock_reading);
    ClassDB::bind_method(D_METHOD("get_furnace", "arm"), &EverwardSim::get_furnace);
    ClassDB::bind_method(D_METHOD("start_furnace_build", "arm"), &EverwardSim::start_furnace_build);
    ClassDB::bind_method(D_METHOD("get_salvage", "arm"), &EverwardSim::get_salvage);
    ClassDB::bind_method(D_METHOD("start_salvage", "arm", "section_id"), &EverwardSim::start_salvage);
    ClassDB::bind_method(D_METHOD("start_metal_service", "arm", "reload"), &EverwardSim::start_metal_service, DEFVAL(true));
    ClassDB::bind_method(D_METHOD("start_cast", "arm", "part_id"), &EverwardSim::start_cast);
    ClassDB::bind_method(D_METHOD("start_furnace_service", "arm"), &EverwardSim::start_furnace_service);
    ClassDB::bind_method(D_METHOD("get_tender", "arm"), &EverwardSim::get_tender);
    ClassDB::bind_method(D_METHOD("get_tender_rocks"), &EverwardSim::get_tender_rocks);
    ClassDB::bind_method(D_METHOD("start_tender_build", "arm"), &EverwardSim::start_tender_build);
    ClassDB::bind_method(D_METHOD("send_tender", "outcrop"), &EverwardSim::send_tender);
    ClassDB::bind_method(D_METHOD("recall_tender"), &EverwardSim::recall_tender);
    ClassDB::bind_method(D_METHOD("get_worker_orders", "id"), &EverwardSim::get_worker_orders);
    ClassDB::bind_method(D_METHOD("get_team"), &EverwardSim::get_team);
    ClassDB::bind_method(D_METHOD("set_team_member", "id", "on"), &EverwardSim::set_team_member);
    ClassDB::bind_method(D_METHOD("set_team_want", "rock", "kg"), &EverwardSim::set_team_want);
    ClassDB::bind_method(D_METHOD("set_team_working", "on"), &EverwardSim::set_team_working);
    ClassDB::bind_method(D_METHOD("teach_team", "rock", "stop"), &EverwardSim::teach_team);
    ClassDB::bind_method(D_METHOD("set_worker_orders", "id", "keep_kg", "stop_when_met", "probe_reserve_j"), &EverwardSim::set_worker_orders);
    ClassDB::bind_method(D_METHOD("get_take_wheel_blocker", "id"), &EverwardSim::get_take_wheel_blocker);
    ClassDB::bind_method(D_METHOD("take_wheel", "id", "heading_deg"), &EverwardSim::take_wheel);
    ClassDB::bind_method(D_METHOD("steer_worker", "forward", "turn"), &EverwardSim::steer_worker);
    ClassDB::bind_method(D_METHOD("steer_flyer", "forward", "turn", "climb"), &EverwardSim::steer_flyer);
    ClassDB::bind_method(D_METHOD("get_flyer"), &EverwardSim::get_flyer);
    ClassDB::bind_method(D_METHOD("send_flyer"), &EverwardSim::send_flyer);
    ClassDB::bind_method(D_METHOD("recall_flyer"), &EverwardSim::recall_flyer);
    ClassDB::bind_method(D_METHOD("let_go_wheel"), &EverwardSim::let_go_wheel);
    ClassDB::bind_method(D_METHOD("get_driven_worker"), &EverwardSim::get_driven_worker);
    ClassDB::bind_method(D_METHOD("work_here"), &EverwardSim::work_here);
    ClassDB::bind_method(D_METHOD("get_tool_work_pose", "arm", "body_id"), &EverwardSim::get_tool_work_pose);
    ClassDB::bind_method(D_METHOD("get_outcrop_job"), &EverwardSim::get_outcrop_job);
    ClassDB::bind_method(D_METHOD("set_hand", "held"), &EverwardSim::set_hand);
    ClassDB::bind_method(D_METHOD("get_hand"), &EverwardSim::get_hand);
    ClassDB::bind_method(D_METHOD("get_streak", "lot"), &EverwardSim::get_streak);
    ClassDB::bind_method(D_METHOD("get_cache", "id"), &EverwardSim::get_cache);
    ClassDB::bind_method(D_METHOD("get_cache_build_blocker", "arm", "id", "x", "y", "z", "radius"), &EverwardSim::get_cache_build_blocker);
    ClassDB::bind_method(D_METHOD("start_cache_build", "arm", "id", "x", "y", "z", "radius"), &EverwardSim::start_cache_build);
    ClassDB::bind_method(D_METHOD("get_cache_transfer_blocker", "arm", "id", "to_cache"), &EverwardSim::get_cache_transfer_blocker);
    ClassDB::bind_method(D_METHOD("start_cache_transfer", "arm", "id", "to_cache"), &EverwardSim::start_cache_transfer);
    ClassDB::bind_method(D_METHOD("get_station", "id"), &EverwardSim::get_station);
    ClassDB::bind_method(D_METHOD("get_station_build_blocker", "arm", "id", "x", "y", "z", "radius"), &EverwardSim::get_station_build_blocker);
    ClassDB::bind_method(D_METHOD("start_station_build", "arm", "id", "x", "y", "z", "radius"), &EverwardSim::start_station_build);
    ClassDB::bind_method(D_METHOD("get_portion_blocker", "arm", "id", "x", "y", "z", "rock", "large"), &EverwardSim::get_portion_blocker, DEFVAL(String()), DEFVAL(false));
    ClassDB::bind_method(D_METHOD("start_portion", "arm", "id", "x", "y", "z", "rock", "large"), &EverwardSim::start_portion, DEFVAL(String()), DEFVAL(false));
    ClassDB::bind_method(D_METHOD("get_fabricator", "id"), &EverwardSim::get_fabricator);
    ClassDB::bind_method(D_METHOD("get_fabricator_build_blocker", "arm", "id", "x", "y", "z", "radius"), &EverwardSim::get_fabricator_build_blocker);
    ClassDB::bind_method(D_METHOD("start_fabricator_build", "arm", "id", "x", "y", "z", "radius"), &EverwardSim::start_fabricator_build);
    ClassDB::bind_method(D_METHOD("get_fabricate_blocker", "arm", "id", "recipe", "rock"), &EverwardSim::get_fabricate_blocker);
    ClassDB::bind_method(D_METHOD("start_fabricate", "arm", "id", "recipe", "rock"), &EverwardSim::start_fabricate);
    ClassDB::bind_method(D_METHOD("get_bot", "id"), &EverwardSim::get_bot);
    ClassDB::bind_method(D_METHOD("get_bot_build_blocker", "arm", "id", "station", "route"), &EverwardSim::get_bot_build_blocker);
    ClassDB::bind_method(D_METHOD("start_bot_build", "arm", "id", "station", "route"), &EverwardSim::start_bot_build);
    ClassDB::bind_method(D_METHOD("get_bot_target_blocker", "id", "outcrop", "stop"), &EverwardSim::get_bot_target_blocker);
    ClassDB::bind_method(D_METHOD("set_bot_target", "id", "outcrop", "stop"), &EverwardSim::set_bot_target);
    ClassDB::bind_method(D_METHOD("get_send_miner_blocker", "id", "rock"), &EverwardSim::get_send_miner_blocker);
    ClassDB::bind_method(D_METHOD("send_miner", "id", "rock"), &EverwardSim::send_miner);
    ClassDB::bind_method(D_METHOD("get_scout_build_blocker", "arm", "id", "station", "route", "site_id", "site"), &EverwardSim::get_scout_build_blocker);
    ClassDB::bind_method(D_METHOD("start_scout_build", "arm", "id", "station", "route", "site_id", "site"), &EverwardSim::start_scout_build);
    ClassDB::bind_method(D_METHOD("get_scout_site_blocker", "id", "site_id", "site", "stop"), &EverwardSim::get_scout_site_blocker);
    ClassDB::bind_method(D_METHOD("set_scout_site", "id", "site_id", "site", "stop"), &EverwardSim::set_scout_site);
    ClassDB::bind_method(D_METHOD("set_bot_working", "id", "working"), &EverwardSim::set_bot_working);
    ClassDB::bind_method(D_METHOD("arm_toggle_plan", "arm"), &EverwardSim::arm_toggle_plan);
    ClassDB::bind_method(D_METHOD("enable_fix_it", "seed_damaged_awakening"), &EverwardSim::enable_fix_it);
    ClassDB::bind_method(D_METHOD("get_fix_it_status"), &EverwardSim::get_fix_it_status);
    ClassDB::bind_method(D_METHOD("get_integrity"), &EverwardSim::get_integrity);
    ClassDB::bind_method(D_METHOD("get_solar_state"), &EverwardSim::get_solar_state);
    ClassDB::bind_method(D_METHOD("fit_mark1_solar_arrays"), &EverwardSim::fit_mark1_solar_arrays);
    ClassDB::bind_method(
        D_METHOD("set_solar_star", "direction", "irradiance_w_per_m2", "occlusion"),
        &EverwardSim::set_solar_star);
    ClassDB::bind_method(D_METHOD("get_stored_energy_j"), &EverwardSim::get_stored_energy_j);
    ClassDB::bind_method(D_METHOD("drain_fix_it_events"), &EverwardSim::drain_fix_it_events);
    ClassDB::bind_method(D_METHOD("get_last_scan_refusal"), &EverwardSim::get_last_scan_refusal);
    ClassDB::bind_method(D_METHOD("get_approach_blocker", "x", "y", "z"), &EverwardSim::get_approach_blocker);
    ClassDB::bind_method(D_METHOD("set_sphere_body_velocity", "id", "x", "y", "z"), &EverwardSim::set_sphere_body_velocity);
    ClassDB::bind_method(D_METHOD("get_hull_samples"), &EverwardSim::get_hull_samples);
    ClassDB::bind_method(D_METHOD("get_body_center", "id"), &EverwardSim::get_body_center);
    ClassDB::bind_method(D_METHOD("allocate_power", "subsystem", "watts"), &EverwardSim::allocate_power);
    ClassDB::bind_method(D_METHOD("get_power_allocations"), &EverwardSim::get_power_allocations);
    ClassDB::bind_method(D_METHOD("install_basic_survival_policy"), &EverwardSim::install_basic_survival_policy);
    ClassDB::bind_method(D_METHOD("clear_policy"), &EverwardSim::clear_policy);
    ClassDB::bind_method(D_METHOD("get_policy_status"), &EverwardSim::get_policy_status);
    ClassDB::bind_method(D_METHOD("get_scan_power_guidance"), &EverwardSim::get_scan_power_guidance);
    ClassDB::bind_method(D_METHOD("bounded_selection", "index", "delta", "count"), &EverwardSim::bounded_selection);
    ClassDB::bind_method(D_METHOD("input_load", "json_text"), &EverwardSim::input_load);
    ClassDB::bind_method(D_METHOD("input_dump"), &EverwardSim::input_dump);
    ClassDB::bind_method(D_METHOD("input_resolve", "context_id", "device_id", "identifier"), &EverwardSim::input_resolve);
    ClassDB::bind_method(D_METHOD("input_bindings_for", "action_id"), &EverwardSim::input_bindings_for);
    ClassDB::bind_method(D_METHOD("input_rebind", "action_id", "slot", "device_id", "identifier"), &EverwardSim::input_rebind);
    ClassDB::bind_method(D_METHOD("input_clear", "action_id", "slot"), &EverwardSim::input_clear);
    ClassDB::bind_method(D_METHOD("input_catalog"), &EverwardSim::input_catalog);
    ClassDB::bind_method(D_METHOD("get_last_contact"), &EverwardSim::get_last_contact);
    ClassDB::bind_method(D_METHOD("drain_contact_events"), &EverwardSim::drain_contact_events);
    ClassDB::bind_method(D_METHOD("setup_bootstrap_deposit", "remaining_kg"), &EverwardSim::setup_bootstrap_deposit);
    ClassDB::bind_method(D_METHOD("mine_once"), &EverwardSim::mine_once);
    ClassDB::bind_method(D_METHOD("get_inventory_kg", "material"), &EverwardSim::get_inventory_kg);
    ClassDB::bind_method(D_METHOD("get_extracted_kg"), &EverwardSim::get_extracted_kg);
    ClassDB::bind_method(D_METHOD("get_deposit_remaining_kg"), &EverwardSim::get_deposit_remaining_kg);
    ClassDB::bind_method(D_METHOD("get_storage_used_kg"), &EverwardSim::get_storage_used_kg);
    ClassDB::bind_method(D_METHOD("get_storage_capacity_kg"), &EverwardSim::get_storage_capacity_kg);
    ClassDB::bind_method(D_METHOD("has_deposit"), &EverwardSim::has_deposit);
    ClassDB::bind_method(D_METHOD("save_json"), &EverwardSim::save_json);
    ClassDB::bind_method(D_METHOD("load_json", "json"), &EverwardSim::load_json);
    ClassDB::bind_method(D_METHOD("save_research_checkpoint"), &EverwardSim::save_research_checkpoint);
    ClassDB::bind_method(D_METHOD("load_research_checkpoint", "json"), &EverwardSim::load_research_checkpoint);
}

void EverwardSim::reset() { core_.reset(); feedback_ = {}; }
bool EverwardSim::setup_research_bench() { return core_.setup_research_bench(); }
bool EverwardSim::setup_specimen_research_preview(double x,double y,double z) { return core_.setup_specimen_research_preview(x,y,z); }
bool EverwardSim::seat_preview_crusher() { return core_.seat_preview_crusher(); }
bool EverwardSim::set_preview_crusher_load(int64_t step) { return step >= 0 && step <= 2 && core_.set_preview_crusher_load(static_cast<int>(step)); }
bool EverwardSim::release_preview_crusher() { return core_.release_preview_crusher(); }
double EverwardSim::get_preview_crusher_force_n() const { return core_.preview_crusher_force_n(); }
double EverwardSim::get_preview_crusher_travel_m() const { return core_.preview_crusher_travel_m(); }
bool EverwardSim::is_preview_crusher_seated() const { return core_.preview_crusher_seated(); }
bool EverwardSim::is_research_bench() const { return core_.research_bench_active(); }
PackedStringArray EverwardSim::get_research_samples() const {
    PackedStringArray out;
    for (const auto& id : core_.research_samples()) out.push_back(String(id.c_str()));
    return out;
}
Array EverwardSim::get_research_questions(const String& lot) const {
    Array out;
    for (const auto& q : core_.research_questions(lot.utf8().get_data())) {
        Dictionary d;
        d["id"] = String(q.id.c_str());
        d["question"] = String(q.question.c_str());
        d["state"] = q.state == everward::simulation::ResearchQuestionState::Ready ? "ready" :
            q.state == everward::simulation::ResearchQuestionState::Investigated ? "investigated" :
            q.state == everward::simulation::ResearchQuestionState::FutureInstrument ? "future instrument" : "blocked";
        d["explanation"] = String(q.explanation.c_str());
        if (q.observed_force_n) d["observed_force_n"] = *q.observed_force_n;
        if (const auto work=core_.research_work_j(lot.utf8().get_data(),q)) d["work_j"]=*work;
        out.push_back(d);
    }
    return out;
}
static Dictionary research_observation(const everward::simulation::PrimitiveObservation& o) {
    Dictionary d;
    d["lot"] = String(o.lot_id.c_str());
    d["resulting_lot"] = String(o.resulting_lot_id.c_str());
    d["test"] = o.test == everward::simulation::PrimitiveTest::Inspect ? "inspect" : o.test == everward::simulation::PrimitiveTest::Electrical ? "electrical" : o.test == everward::simulation::PrimitiveTest::Thermal ? "thermal" : "crush";
    d["outcome"] = o.outcome == everward::simulation::PrimitiveOutcome::Observed ? "observed" :
        o.outcome == everward::simulation::PrimitiveOutcome::Fractured ? "fractured" : "no fracture";
    d["tick"] = o.tick;
    d["mass_kg"] = o.sample_kg;
    d["energy_j"] = o.energy_used_j;
    if (o.applied_force_n) d["force_n"] = *o.applied_force_n;
    if (o.measured_resistance_ohm) { d["resistance_ohm"] = *o.measured_resistance_ohm; d["test_voltage_v"] = 1.0; d["current_a"] = 1.0 / *o.measured_resistance_ohm; }
    if (o.thermal_rise_millikelvin) { d["temperature_rise_k"] = *o.thermal_rise_millikelvin / 1000.0; d["initial_temperature_k"] = everward::simulation::thermal_baseline_k; d["heat_input_j"] = everward::simulation::thermal_pulse_j_per_kg * o.sample_kg; }
    d["detail"] = String(o.detail.c_str());
    return d;
}
Dictionary EverwardSim::run_research_question(const String& lot,const String& id) {
    const auto result = core_.run_research_question(lot.utf8().get_data(),id.utf8().get_data());
    Dictionary d;
    d["accepted"] = result.accepted;
    d["refusal"] = String(result.refusal.c_str());
    if (result.observation) d["observation"] = research_observation(*result.observation);
    return d;
}
bool EverwardSim::stage_campaign_optics(const String& lot) { return core_.stage_campaign_optics(lot.utf8().get_data()); }
bool EverwardSim::can_stage_campaign_optics(const String& lot) const { return core_.campaign_optics_can_stage(lot.utf8().get_data()); }
bool EverwardSim::can_seat_campaign_crusher(const String& lot) const { return core_.can_seat_campaign_crusher(lot.utf8().get_data()); }
bool EverwardSim::seat_campaign_crusher(const String& lot) { return core_.seat_campaign_crusher(lot.utf8().get_data()); }
bool EverwardSim::set_campaign_crusher_load(int64_t step) { return step >= 0 && step <= 3 && core_.set_campaign_crusher_load(static_cast<int>(step)); }
bool EverwardSim::release_campaign_crusher() { return core_.release_campaign_crusher(); }
String EverwardSim::get_campaign_crusher_lot() const { return String(core_.campaign_crusher_lot().c_str()); }
double EverwardSim::get_campaign_crusher_load_n() const { return core_.campaign_crusher_load_n(); }
Dictionary EverwardSim::get_phase_cycle() const {
    Dictionary d;
    if (const auto& job=core_.tray_job()) {
        d["lot"]=String(core_.campaign_crusher_lot().c_str());
        // Flight Recovery Mk I slice 4C: thruster forming, fire test and installation.
        if (job->stage>=31 && job->stage<=33) {
            const auto i=static_cast<std::size_t>(job->stage-31);
            static constexpr double work[3]{everward::simulation::thruster_form_j,everward::simulation::thrust_test_j,everward::simulation::thruster_install_j};
            d["operation"]="cold-gas thruster";
            d["state"]=everward::simulation::thruster_operation[i];
            d["input_j"]=job->input_j;
            d["work_fraction"]=job->input_j/work[i];
            return d;
        }
        // Gas capture (30) and filter stages (19-21) previously fell through to the lens table.
        if (job->stage==30) {
            d["operation"]="gas capture";
            d["state"]="heating the sealed specimen to 373 K";
            d["input_j"]=job->input_j;
            if (const auto r=core_.specimen_provenance(core_.campaign_crusher_lot())) {
                const bool crushed=!r->crush_trials.empty() && r->crush_trials.back().fractured;
                const double done=job->input_j/everward::simulation::leftover_energy_j_v1(r->source_body_id,r->collected_mass_kg,crushed);
                d["work_fraction"]=done;
                // Heat and gas release share the energy evenly over the job, so both rise with it.
                d["sample_k"]=everward::simulation::thermal_baseline_k+done*(everward::simulation::capture_peak_k-everward::simulation::thermal_baseline_k);
                d["gas_g"]=1000.0*done*everward::simulation::leftover_gas_kg_v1(r->source_body_id,r->collected_mass_kg,crushed);
                d["gas_total_g"]=1000.0*everward::simulation::leftover_gas_kg_v1(r->source_body_id,r->collected_mass_kg,crushed);
                d["heater_w"]=everward::simulation::capture_power_w;
            }
            return d;
        }
        if (job->stage==everward::simulation::coat_job_stage) {
            d["operation"]="colour coating";
            d["state"]=everward::simulation::coat_operation;
            d["input_j"]=job->input_j;
            d["work_fraction"]=job->input_j/everward::simulation::coat_work_j;
            return d;
        }
        if (job->stage>=19 && job->stage<=21) {
            const auto i=static_cast<std::size_t>(job->stage-19);
            d["operation"]="colour filter";
            d["state"]=everward::simulation::filter_operation[i];
            d["input_j"]=job->input_j;
            d["work_fraction"]=job->input_j/everward::simulation::filter_work_j[i];
            return d;
        }
        if (job->stage>=15) {
            static constexpr const char* lens_states[4]{"lens transmission test","lens forming","lens resolution QC","lens installation"};
            const auto i=static_cast<std::size_t>(job->stage-15);
            d["operation"]="optical lens";
            d["state"]=lens_states[i];
            d["input_j"]=job->input_j;
            d["work_fraction"]=job->input_j/everward::simulation::lens_work_j[i];
            return d;
        }
        if (job->stage>=13) {
            d["operation"]="ground drive";
            d["state"]=job->stage==13?"actuator force test":"drive fabrication and installation";
            d["input_j"]=job->input_j;
            d["work_fraction"]=job->input_j/(job->stage==13?everward::simulation::drive_test_j:everward::simulation::drive_install_j);
            return d;
        }
        if (job->stage>=9) {
            const auto i=job->stage-9;
            d["operation"]="solar collector";
            d["state"]=everward::simulation::collector_operations[i];
            d["input_j"]=job->input_j;
            d["work_fraction"]=job->input_j/everward::simulation::collector_work_j[i];
            return d;
        }
        if (job->stage>=7) {
            d["operation"]="metrology";
            d["state"]=job->stage==7?"instrument installation":"volume measurement";
            d["input_j"]=job->input_j;
            d["work_fraction"]=job->input_j/(job->stage==7?everward::simulation::metrology_install_j:everward::simulation::metrology_measure_j);
            return d;
        }
        const bool electrical=job->stage>=4;
        const auto i=electrical?job->stage-4:job->stage;
        d["operation"]=electrical?"electrical component":"tray component";
        d["state"]=electrical?everward::simulation::link_operation[i]:everward::simulation::tray_operation[i];
        d["input_j"]=job->input_j;
        d["work_fraction"]=job->input_j/(electrical?everward::simulation::link_work_j[i]:everward::simulation::tray_work_j[i]);
        return d;
    }
    if (const auto& c = core_.phase_cycle()) {
        d["lot"] = String(core_.campaign_crusher_lot().c_str());
        d["operation"] = core_.refining() ? "refinement" : core_.casting() ? "cast blank" : "phase research";
        d["temperature_k"] = c->temperature_k();
        d["liquid_fraction"] = c->liquid_fraction();
        d["input_j"] = c->input_j + core_.separation_input_j();
        if (core_.refining()) {
            const auto fraction = core_.separation_fraction();
            d["separation_fraction"] = fraction;
            const auto receipt = core_.specimen_provenance(core_.campaign_crusher_lot());
            const auto balance = everward::simulation::campaign_refinement_plan(receipt->source_body_id,receipt->collected_mass_kg);
            d["separated_mass_kg"] = balance.reject_kg()*fraction;
            d["feed_mass_kg"] = balance.feed_kg;
        }
        d["state"] = c->aborted ? "aborted cooldown" : c->cooling && core_.refining() && core_.separation_fraction() < 1.0 ? "separating" : c->cooling ? "cooling" : "heating";
    }
    return d;
}
String EverwardSim::get_cell_assembly_blocker(const String& a,const String& b,const String& e,const String& s) const {
    return String::utf8(core_.cell_assembly_blocker({a.utf8().get_data(),b.utf8().get_data(),e.utf8().get_data(),s.utf8().get_data()}).c_str());
}
bool EverwardSim::assemble_test_cell(const String& a,const String& b,const String& e,const String& s) {
    return core_.assemble_experimental_cell({a.utf8().get_data(),b.utf8().get_data(),e.utf8().get_data(),s.utf8().get_data()});
}
double EverwardSim::get_gas_capture_reserve_j(const String& lot) const { return core_.gas_capture_reserve_j(lot.utf8().get_data()); }
String EverwardSim::get_specimen_load_blocker(const String& lot) const { return String::utf8(core_.specimen_load_blocker(lot.utf8().get_data()).c_str()); }
Dictionary EverwardSim::get_cell_role_status(const String& lot) const {
    const auto s=core_.cell_role_status(lot.utf8().get_data());
    Dictionary d;
    d["ready"]=s.ready;
    d["reason"]=String::utf8(s.reason.c_str());
    d["test"]=String(s.test.c_str());
    return d;
}
namespace {
std::array<std::string,4> role_array(const PackedStringArray& roles) {
    std::array<std::string,4> out;
    for (int i=0;i<4 && i<roles.size();++i) out[static_cast<std::size_t>(i)]=roles[i].utf8().get_data();
    return out;
}
}
String EverwardSim::get_cell_trial_blocker(const PackedStringArray& roles) const {
    return String::utf8(core_.cell_trial_blocker(role_array(roles)).c_str());
}
Dictionary EverwardSim::trial_cell_stack(const PackedStringArray& roles) {
    using namespace everward::simulation;
    Dictionary d;
    const auto r=core_.trial_cell_stack(role_array(roles));
    if (!r) return d;
    const double efficiency=r->discharge_to_sink_j/cell_charge_input_j;
    d["ocv_v"]=r->open_circuit_v; d["ocv_ok"]=r->open_circuit_v>=cell_min_ocv_v;
    d["internal_ohm"]=r->internal_resistance_ohm; d["ohm_ok"]=r->internal_resistance_ohm<=cell_max_resistance_ohm;
    d["peak_k"]=r->max_temperature_k; d["heat_ok"]=r->max_temperature_k<=cell_max_temperature_k;
    d["efficiency"]=efficiency; d["efficiency_ok"]=efficiency>=cell_min_efficiency;
    d["pass"]=bool(d["ocv_ok"]) && bool(d["ohm_ok"]) && bool(d["heat_ok"]) && bool(d["efficiency_ok"]);
    return d;
}
Array EverwardSim::get_test_cells() const {
    Array out;
    for (const auto& c:core_.experimental_cells()) {
        Dictionary d;
        d["lot"]=String(c.lot_id.c_str());
        PackedStringArray roles;
        for (const auto& r:c.role_lots) roles.push_back(String(r.c_str()));
        d["roles"]=roles;
        d["assembled_tick"]=c.assembled_tick;
        d["measured_tick"]=c.measured_tick;
        d["last_tick"]=c.last_tick;
        d["cycles"]=c.cycles;
        d["charged"]=c.charged;
        d["thermal_tested"]=c.thermal_tested;
        d["ocv_v"]=c.open_circuit_v;
        d["internal_ohm"]=c.internal_resistance_ohm;
        d["buffered_j"]=c.buffered_energy_j;
        d["charge_input_j"]=c.cumulative_charge_input_j;
        d["load_output_j"]=c.cumulative_load_output_j;
        d["peak_k"]=c.max_temperature_k;
        d["qualified_candidate"]=everward::simulation::cell_candidate_qualified_v1(c);
        d["module_manufactured"]=c.module_tick!=0;
        d["module_installed"]=c.installed_tick!=0;
        if (c.module_tick) {
            d["module_lot"]=String(everward::simulation::campaign_battery_lot(c.lot_id).c_str());
            d["module_mass_kg"]=c.module_mass_kg;
            d["module_capacity_j"]=everward::simulation::battery_capacity_v2(c);
            d["conductor_lot"]=String(c.conductor_lot.c_str());
            d["insulator_lot"]=String(c.insulator_lot.c_str());
        }
        out.push_back(d);
    }
    return out;
}
double EverwardSim::get_energy_capacity_j() const {return core_.energy_capacity_j();}
bool EverwardSim::configure_awakening_energy() {return core_.configure_awakening_energy();}
bool EverwardSim::start_ground_trial(int direction) {return core_.start_ground_trial(direction);}
bool EverwardSim::start_ground_trial_to(double target_x) {return core_.start_ground_trial_to(target_x);}
bool EverwardSim::set_ground_drive(int throttle,int steer) {return core_.set_ground_drive(throttle,steer);}
bool EverwardSim::start_ground_turn(int direction) {return core_.start_ground_turn(direction);}
bool EverwardSim::start_ground_turn_to(double heading_degrees) {return core_.start_ground_turn_to(heading_degrees);}
bool EverwardSim::stop_ground_trial() {return core_.stop_ground_trial();}
Dictionary EverwardSim::poll_opening_cue(bool recovery_blocked, double target, double interface_gain, double alert_gain) {
    using namespace everward::simulation;
    Dictionary out;
    if (!core_.awakening_energy_active()) return out;
    const auto draw = core_.power_allocations();
    const auto health = core_.integrity();
    const double reserve = core_.stored_energy_j(), capacity = core_.energy_capacity_j();
    // Match the opening's optical power proxy. No renderer-supplied claims
    // about inventory, the camera, battery state, time or installed sensors.
    const bool online = reserve > 0 && draw[0] >= 50.0 && draw[2] >= 25.0 &&
                        health.sensors > 0 && health.computation > 0;
    const OpeningReadout readout{core_.tick(), opening_reserve_band(reserve, capacity), online,
        !core_.held_specimen(0).empty(), core_.intake_receipt_count(), recovery_blocked,
        draw[0] + draw[1] + draw[2] + draw[3] == 0.0, reserve / capacity, target};
    AudioMixSettings mix;
    mix.bus(AudioBus::Interface).volume = std::isfinite(interface_gain) ? interface_gain : 0.0;
    mix.bus(AudioBus::EssentialAlerts).volume = std::isfinite(alert_gain) ? alert_gain : 0.0;
    const auto cue = feedback_.observe(readout, mix);
    if (!cue) return out;
    out["name"] = String(cue->name.c_str());
    out["id"] = String(cue->event.event_id.c_str());
    out["tick"] = cue->event.simulation_tick;
    out["seed"] = static_cast<int64_t>(cue->event.stable_audio_seed);
    out["bus"] = String(bus_name(cue->delivery.bus));
    out["gain"] = cue->delivery.gain;
    out["text"] = String(cue->delivery.text_equivalent.c_str());
    return out;
}

// Optical Lens Mk I: the measured resolution of the installed lens, if any.
Dictionary EverwardSim::get_basin_survey() const {
    using everward::binding::SimCore;
    Dictionary d;
    d["blocker"]=String::utf8(core_.basin_survey_blocker().c_str());
    d["range_m"]=core_.survey_range_m();
    d["energy_j"]=SimCore::kSiteSurveyJ;
    d["seconds"]=static_cast<double>(SimCore::kSiteSurveyTicks)/everward::simulation::SimulationClock::TicksPerSecond;
    Array found;
    for (const auto& site:SimCore::basin_sites()) {
        if (!core_.outcrop_info(site.id).exists) continue;
        Dictionary f;
        f["id"]=String::utf8(site.id);
        f["position"]=PackedFloat64Array{site.center.x,site.center.y,site.center.z};
        f["radius"]=site.radius_m;
        f["appearance"]=String::utf8(core_.site_appearance(site.id).c_str());
        found.push_back(f);
    }
    d["found"]=found;
    return d;
}
// Reading a rock's light: what it would take from here, and the best reading so far.
Dictionary EverwardSim::get_rock_light(const String& rock) const {
    const std::string id=rock.utf8().get_data();
    Dictionary d;
    d["blocker"]=String::utf8(core_.rock_reading_blocker(id).c_str());
    d["pixels"]=core_.rock_pixels(id);
    d["bands"]=core_.mounted_filter_count();
    d["energy_j"]=core_.rock_reading_j();
    d["seconds"]=core_.rock_reading_seconds();
    if (const auto* r=core_.rock_reading(id)) {
        using namespace everward::simulation;
        Dictionary b;
        b["bands"]=r->bands; b["pixels"]=r->pixels; b["tick"]=r->tick;
        b["gas"]=r->gas; b["gas_error"]=r->gas_error;
        b["clear"]=r->clear; b["clear_error"]=r->clear_error;
        b["gas_verdict"]=rock_light_verdict(r->gas,r->gas_error,propellant_min_fraction);
        b["clear_verdict"]=rock_light_verdict(r->clear,r->clear_error,scan_crystal_min_transmission);
        b["words"]=String::utf8(rock_light_words(*r).c_str());
        d["reading"]=b;
    }
    return d;
}
bool EverwardSim::start_rock_reading(const String& rock) { return core_.start_rock_reading(rock.utf8().get_data()); }
// The sun furnace: where it stands or would stand, what is in it and what the arm may do.
Dictionary EverwardSim::get_furnace(int arm) const {
    using everward::binding::SimCore;
    using namespace everward::simulation;
    Dictionary d;
    const bool built=core_.furnace_built();
    d["id"]=String(kSunFurnaceId);
    d["built"]=built;
    const auto site=core_.furnace_site();
    const auto hearth=built?core_.body_center(kSunFurnaceId).value_or(site.hearth):site.hearth;
    const auto dish=built?core_.body_center(kSunFurnaceDishId).value_or(site.dish):site.dish;
    d["hearth"]=PackedFloat64Array{hearth.x,hearth.y,hearth.z};
    d["dish"]=PackedFloat64Array{dish.x,dish.y,dish.z};
    d["hearth_radius"]=SimCore::kFurnaceHearthM;
    d["dish_m2"]=sun_furnace_dish_m2; d["area_m2"]=sun_furnace_area_m2(core_.tick(),core_.salvage().mirrors());
    d["build_kg"]=sun_furnace_build_kg;
    d["build_energy_j"]=SimCore::kFurnaceBuildJ;
    d["build_seconds"]=core_.arm_job_seconds(SimCore::kFurnaceBuildTicks);
    d["service_energy_j"]=SimCore::kFurnaceServiceJ;
    d["service_seconds"]=core_.arm_job_seconds(SimCore::kFurnaceServiceTicks);
    d["max_load_kg"]=sun_furnace_max_load_kg;
    d["rock_on_board_kg"]=core_.probe_bulk_kg();
    d["next_rock"]=String::utf8(core_.furnace_next_rock().c_str());
    d["site_blocker"]=String::utf8(core_.furnace_site_blocker().c_str());
    d["build_blocker"]=String::utf8(core_.furnace_build_blocker(arm).c_str());
    d["service_blocker"]=String::utf8(core_.furnace_service_blocker(arm).c_str());
    d["heat_w"]=built?sun_furnace_heat_w(core_.tick(),core_.salvage().mirrors()):0.0;
    int done=0; double gas=0.0,rock=0.0;
    for (const auto& l:core_.furnace_loads()) if (l.taken_tick>=0) {++done; gas+=sun_furnace_gas_kg(l); rock+=l.rock_kg;}
    d["loads_done"]=done; d["gas_made_kg"]=gas; d["rock_baked_kg"]=rock;
    if (const auto* l=core_.furnace_load()) {
        Dictionary in;
        in["outcrop"]=String::utf8(l->outcrop_id.c_str());
        in["rock_kg"]=l->rock_kg;
        in["baked"]=sun_furnace_baked(*l,core_.tick(),core_.salvage().mirrors());
        in["done"]=core_.furnace_done();
        in["seconds_left"]=sun_furnace_seconds_left(*l,core_.tick(),core_.salvage().mirrors());
        // The yield is only known once this rock has been measured.
        in["gas_kg"]=core_.outcrop_measured_gas_fraction(l->outcrop_id)?sun_furnace_gas_kg(*l):-1.0;
        d["load"]=in;
    }
    return d;
}
bool EverwardSim::start_furnace_build(int arm) { return core_.start_furnace_build(arm); }
bool EverwardSim::start_furnace_service(int arm) { return core_.start_furnace_service(arm); }
// The wreck's fallen sections, the metal made from them and the parts it can become.
Dictionary EverwardSim::get_salvage(int arm) const {
    using namespace everward::simulation;
    Dictionary d;
    if (!core_.awakening_energy_active()) return d;
    const auto& sv=core_.salvage();
    Array hulks;
    for (const auto& s:strip_sections) {
        const auto at=core_.body_center(salvage_body_id(s.id));
        if (!core_.section_stripped(s.id) || !at) continue;
        Dictionary h;
        h["section"]=String(s.id); h["name"]=String(s.name); h["body"]=String(salvage_body_id(s.id).c_str());
        h["center"]=PackedFloat64Array{at->x,at->y,at->z}; h["radius"]=salvage_hulk_radius_m;
        h["left_kg"]=sv.left_kg(s.id); h["full_kg"]=salvage_section_kg(s.id);
        h["blocker"]=String::utf8(core_.salvage_blocker(arm,s.id).c_str());
        hulks.push_back(h);
    }
    d["hulks"]=hulks;
    d["pass_kg"]=core_.cut_pass_kg(); d["pass_energy_j"]=core_.cut_pass_j();
    d["pass_seconds"]=core_.arm_job_seconds(everward::binding::SimCore::kSalvagePassTicks);
    d["scrap_kg"]=core_.inventory_kg(salvage_scrap_lot); d["metal_kg"]=core_.inventory_kg(salvage_metal_lot);
    d["min_melt_kg"]=salvage_min_melt_kg; d["max_melt_kg"]=sv.max_melt_kg(core_.tick());
    d["service_blocker"]=String::utf8(core_.metal_service_blocker(arm).c_str());
    d["drive_mps"]=core_.floor_max_mps(); d["wheels_mps"]=road_wheels_max_mps; d["fan_w"]=fan_array_peak_w;
    if (const auto* m=sv.melt()) {
        Dictionary in;
        in["kg"]=m->kg; in["melted"]=salvage_melted(*m,core_.tick(),sv.mirrors()); in["done"]=core_.metal_done();
        in["seconds_left"]=salvage_melt_seconds_left(*m,core_.tick(),sv.mirrors());
        d["melt"]=in;
    }
    Array parts;
    for (const auto& p:salvage_parts) {
        Dictionary e;
        e["id"]=String(p.id); e["name"]=String(p.name); e["metal_kg"]=p.metal_kg; e["energy_j"]=p.energy_j;
        e["seconds"]=core_.arm_job_seconds(p.ticks); e["cast"]=sv.parts.contains(p.id);
        e["blocker"]=String::utf8(core_.cast_blocker(arm,p.id).c_str());
        parts.push_back(e);
    }
    d["parts"]=parts;
    return d;
}
bool EverwardSim::start_salvage(int arm,const String& section_id) { return core_.start_salvage(arm,section_id.utf8().get_data()); }
bool EverwardSim::start_metal_service(int arm, bool reload) { return core_.start_metal_service(arm,reload); }
bool EverwardSim::start_cast(int arm,const String& part_id) { return core_.start_cast(arm,part_id.utf8().get_data()); }
// The bot that keeps the furnace fed: what it costs, where it is and what it is doing.
Dictionary EverwardSim::get_tender(int arm) const {
    using namespace everward::simulation;
    Dictionary d;
    if (!core_.awakening_energy_active() || !core_.furnace_built()) return d;
    const auto& t=core_.tender();
    d["id"]=String(kFurnaceTenderId);
    d["built"]=t.has_value();
    d["build_kg"]=furnace_tender_build_kg;
    d["build_energy_j"]=everward::binding::SimCore::kTenderBuildJ;
    d["build_seconds"]=core_.arm_job_seconds(everward::binding::SimCore::kTenderBuildTicks);
    d["cargo_max_kg"]=core_.tender_cargo_max_kg();
    d["battery_max_j"]=furnace_tender_battery_j;
    d["range_m"]=furnace_tender_range_m;
    d["jar_kg"]=core_.tender_jar_kg();
    d["jar_max_kg"]=core_.tender_jar_max_kg();
    d["jar_collect_kg"]=core_.jar_collect_kg();
    if (!t) {
        d["build_blocker"]=String::utf8(core_.tender_build_blocker(arm).c_str());
        return d;
    }
    const auto at=core_.body_center(kFurnaceTenderId).value_or(t->dock_m);
    d["position"]=PackedFloat64Array{at.x,at.y,at.z};
    if (const auto& w=core_.driven_worker(); w && w->id==kFurnaceTenderId) d["held_heading_deg"]=w->heading_deg;
    d["rock"]=String::utf8(t->outcrop_id.c_str());
    d["state"]=String::utf8(t->state.c_str());
    d["working"]=t->working;
    d["battery_j"]=t->battery_j;
    d["cargo_kg"]=t->cargo_kg;
    d["job_seconds_left"]=double(t->job_ticks_left)/SimulationClock::TicksPerSecond;
    d["status"]=String::utf8(t->status.c_str());
    d["route"]=PackedFloat64Array{t->dock_m.x,t->dock_m.y,t->via_m.x,t->via_m.y,t->stop_m.x,t->stop_m.y};
    d["route_m"]=furnace_tender_route_m(*t);
    const auto* l=core_.furnace_load();
    d["jar_full"]=l && core_.furnace_done() && core_.tender_jar_kg()+sun_furnace_gas_kg(*l)>core_.tender_jar_max_kg()+1e-9;
    return d;
}
Array EverwardSim::get_tender_rocks() const {
    Array out;
    if (core_.awakening_energy_active() && core_.tender()) for (const auto& id:core_.tender_rocks()) out.push_back(String::utf8(id.c_str()));
    return out;
}
bool EverwardSim::start_tender_build(int arm) { return core_.start_tender_build(arm); }
bool EverwardSim::send_tender(const String& outcrop) { return core_.send_tender(std::string(outcrop.utf8().get_data())); }
bool EverwardSim::recall_tender() { return core_.recall_tender(); }
Dictionary EverwardSim::get_worker_orders(const String& id) const {
    using namespace everward::simulation;
    Dictionary d;
    const std::string who(id.utf8().get_data());
    const bool tender=core_.tender() && who==kFurnaceTenderId;
    const auto info=core_.bot_info(who);
    if (!tender && !info.exists) return d;
    const auto o=core_.worker_orders(who);
    d["keep_kg"]=o.keep_kg;
    d["stop_when_met"]=o.stop_when_met;
    d["probe_reserve_j"]=o.probe_reserve_j;
    d["resting"]=o.resting;
    d["stock_kg"]=tender ? core_.tender_jar_kg() : core_.bot_stock_kg(who);
    d["stock_max_kg"]=tender ? core_.tender_jar_max_kg() : core_.cache_capacity_kg();
    d["can_keep"]=tender || info.bot.kind=="miner";
    d["uses_probe"]=!tender;
    return d;
}
Dictionary EverwardSim::get_team() const {
    const auto& t=core_.team();
    Dictionary d;
    d["working"]=t.working;
    PackedStringArray members;
    for (const auto& id:t.members) members.push_back(String::utf8(id.c_str()));
    d["members"]=members;
    Dictionary want,stock;
    for (const auto& [id,kg]:t.want) want[String::utf8(id.c_str())]=kg;
    PackedStringArray known;
    for (const auto& [id,ways]:t.routes) {
        known.push_back(String::utf8(id.c_str()));
        stock[String::utf8(id.c_str())]=core_.team_stock_kg(id);
    }
    d["want"]=want; d["known"]=known; d["stock"]=stock;
    d["blocker"]=String::utf8(core_.team_work_blocker().c_str());
    return d;
}
bool EverwardSim::set_team_member(const String& id, bool on) { return core_.set_team_member(id.utf8().get_data(),on); }
bool EverwardSim::set_team_want(const String& rock, double kg) { return core_.set_team_want(rock.utf8().get_data(),kg); }
bool EverwardSim::set_team_working(bool on) { return core_.set_team_working(on); }
bool EverwardSim::teach_team(const String& rock, const PackedFloat64Array& stop) {
    return stop.size()==3 && core_.teach_team(rock.utf8().get_data(),{stop[0],stop[1],stop[2]});
}
bool EverwardSim::set_worker_orders(const String& id, double keep_kg, bool stop_when_met, double probe_reserve_j) {
    return core_.set_worker_orders(id.utf8().get_data(),{keep_kg,stop_when_met,probe_reserve_j});
}
String EverwardSim::get_take_wheel_blocker(const String& id) const { return String::utf8(core_.take_wheel_blocker(id.utf8().get_data()).c_str()); }
bool EverwardSim::take_wheel(const String& id, double heading_deg) { return core_.take_wheel(id.utf8().get_data(),heading_deg); }
bool EverwardSim::steer_worker(int forward, int turn) { return core_.steer_worker(forward,turn); }
bool EverwardSim::steer_flyer(int forward, int turn, int climb) { return core_.steer_worker(forward,turn,climb); }
bool EverwardSim::send_flyer() { return core_.send_flyer(); }
bool EverwardSim::recall_flyer() { return core_.recall_flyer(); }
// The worker on gas jets: where it is, how it moves and what it has left.
Dictionary EverwardSim::get_flyer() const {
    using namespace everward::simulation;
    Dictionary d;
    const auto& f=core_.flyer();
    if (!f) return d;
    const auto at=core_.body_center(kFlyerId).value_or(f->pad_m);
    d["id"]=String(kFlyerId);
    d["position"]=PackedFloat64Array{at.x,at.y,at.z};
    d["velocity"]=PackedFloat64Array{f->velocity_mps.x,f->velocity_mps.y,f->velocity_mps.z};
    d["pad"]=PackedFloat64Array{f->pad_m.x,f->pad_m.y,f->pad_m.z};
    d["push_mps2"]=core_.flyer_push_mps2();
    d["state"]=String::utf8(f->state.c_str());
    d["ordered"]=f->ordered;
    d["gas_kg"]=f->gas_kg;
    d["gas_max_kg"]=flyer_tank_kg;
    d["reserve_kg"]=core_.flyer_reserve_kg();
    d["hover_kgps"]=(flyer_dry_kg+f->gas_kg)*flyer_gravity/flyer_exhaust_mps;
    d["height_m"]=at.z-f->pad_m.z;
    d["standing"]=at.z<=f->pad_m.z+1e-6;
    d["status"]=String::utf8(f->status.c_str());
    d["search_blocker"]=String::utf8(core_.flyer_search_blocker().c_str());
    if (const auto& w=core_.driven_worker(); w && w->id==kFlyerId) d["held_heading_deg"]=w->heading_deg;
    return d;
}
bool EverwardSim::let_go_wheel() { return core_.let_go_wheel(); }
bool EverwardSim::work_here() { return core_.work_here(); }
Dictionary EverwardSim::get_driven_worker() const {
    using namespace everward::simulation;
    Dictionary d;
    const auto& w=core_.driven_worker();
    if (!w) return d;
    const bool tender=w->id==kFurnaceTenderId, flies=w->id==kFlyerId;
    const auto at=core_.body_center(w->id).value_or(Vector3d{});
    d["id"]=String::utf8(w->id.c_str());
    d["position"]=PackedFloat64Array{at.x,at.y,at.z};
    d["heading_deg"]=w->heading_deg;
    d["speed_mps"]=w->speed_mps;
    d["note"]=String::utf8(w->note.c_str());
    d["home_m"]=core_.worker_way_home_m();
    // What the flyer lives on is gas.
    d["battery_j"]=flies ? core_.flyer()->gas_kg : tender ? core_.tender()->battery_j : core_.bot_info(w->id).bot.battery_j;
    d["battery_max_j"]=flies ? flyer_tank_kg : tender ? furnace_tender_battery_j : everward::binding::SimCore::kBotBatteryJ;
    d["rock"]=String::utf8(core_.worker_rock_here().c_str());
    d["work_blocker"]=String::utf8(core_.work_here_blocker().c_str());
    return d;
}
bool EverwardSim::start_basin_survey() { return core_.start_basin_survey(); }
Dictionary EverwardSim::get_optical_lens() const {
    Dictionary d;
    const auto* r=core_.installed_lens();
    d["installed"]=r!=nullptr;
    d["resolution_px"]=core_.optical_resolution_px();
    d["baseline_px"]=everward::simulation::lens_baseline_px;
    d["feed_px"]=core_.eye_feed_px(false);
    d["moving_px"]=core_.eye_feed_px(true);
    d["mirror"]=core_.has_upgrade("fine-scan")?2:core_.has_upgrade("scan-mirror")?1:0;
    d["lot"]=r?String(r->lot_id.c_str()):String();
    d["transmission"]=r?r->lens_stages[0].measurement:0.0;
    return d;
}
// Flight Recovery Mk I: local gravity is reported only once a drop test measured it.
Dictionary EverwardSim::get_local_gravity() const {
    Dictionary d;
    d["measured"]=core_.gravity_measured();
    if (core_.gravity_measured()) {
        d["gravity_mps2"]=everward::simulation::drop_gravity_estimate_mps2();
        d["uncertainty_mps2"]=everward::simulation::drop_gravity_uncertainty_mps2();
    }
    return d;
}
// Flight Recovery Mk I slice 4C: everything between the wreck and its first hop.
Dictionary EverwardSim::get_flight_readiness() const {
    const auto f=core_.flight_readiness();
    Dictionary d;
    d["gravity_measured"]=f.gravity_measured;
    d["gravity_mps2"]=f.gravity_mps2;
    d["thruster_built"]=f.thruster_built;
    d["thruster_tested"]=f.thruster_tested;
    d["thruster_installed"]=f.thruster_installed;
    d["thrust_n"]=f.thrust_n;
    d["exhaust_speed_mps"]=f.exhaust_speed_mps;
    d["mass_flow_kg_s"]=f.mass_flow_kg_s;
    d["mass_kg"]=f.mass_kg;
    d["weight_n"]=f.weight_n;
    d["propellant_kg"]=f.propellant_kg;
    d["hover_s"]=f.hover_s;
    d["range_m"]=f.range_m;
    d["reference_hop_m"]=everward::simulation::hop_reference_m;
    d["reference_hop_kg"]=f.reference_hop_kg;
    d["test_gas_kg"]=everward::simulation::thrust_test_gas_kg;
    d["blocker"]=String(everward::simulation::flight_blocker_id(f.blocker));
    d["min_hop_m"]=everward::simulation::hop_min_m;
    d["max_hop_m"]=everward::simulation::hop_max_m;
    d["min_hop_kg"]=f.min_hop_kg;
    d["hops_flown"]=int(core_.hop_flights().size());
    d["last_hop_result"]=String(core_.last_hop_result().c_str());
    d["can_fly"]=f.blocker==everward::simulation::FlightBlocker::Ready;  // the core still checks path, power and work
    return d;
}
// Flight Recovery Mk I slice 5C: wreck sections the port arm can cut free.
Dictionary EverwardSim::get_flight_core() const {
    namespace sim=everward::simulation;
    Dictionary d;
    d["mass_kg"]=core_.probe_mass_kg();
    d["opening_mass_kg"]=sim::opening_wreck_mass_kg;
    d["core_mass_kg"]=sim::flight_core_mass_kg();
    d["power_w"]=sim::strip_power_w;
    Array sections;
    for (const auto& s:sim::strip_sections) {
        Dictionary e;
        e["id"]=String(s.id); e["name"]=String(s.name); e["mass_kg"]=s.mass_kg; e["energy_j"]=s.energy_j;
        e["seconds"]=sim::strip_seconds_v1(s); e["stripped"]=core_.section_stripped(s.id);
        e["blocker"]=String(core_.strip_blocker(s.id).c_str()); e["reserve_j"]=core_.strip_reserve_j(s.id);
        sections.push_back(e);
    }
    d["sections"]=sections;
    const auto& job=core_.strip_job();
    d["cutting"]=job?String(job->section.c_str()):String();
    double progress=0.0;
    if (job) if (const auto s=sim::strip_section_v1(job->section)) progress=job->input_j/s->energy_j;
    d["progress"]=progress;
    d["stripped_count"]=int(core_.strip_records().size());
    d["last_result"]=String(core_.last_strip_result().c_str());
    return d;
}
// Flight Recovery Mk I slice 5D: the unattended propellant run.
Dictionary EverwardSim::get_propellant_run() const {
    Dictionary d;
    const auto& r=core_.propellant_run();
    d["active"]=bool(r);
    d["tank_kg"]=core_.inventory_kg(everward::simulation::propellant_lot);
    d["last_result"]=String(core_.last_propellant_run_result().c_str());
    if (r) {
        d["outcrop"]=String(r->outcrop.c_str());
        d["target_kg"]=r->target_kg;
        d["charging"]=r->charging;
        d["charge_target_j"]=core_.run_charge_target_j();
        d["drill_arm"]=r->drill_arm;
        d["batches"]=r->batches; d["passes"]=r->passes; d["charges"]=r->charges;
        d["gained_kg"]=core_.inventory_kg(everward::simulation::propellant_lot)-r->start_kg;
        d["elapsed_s"]=double(core_.tick()-r->start_tick)/everward::simulation::SimulationClock::TicksPerSecond;
    }
    return d;
}
String EverwardSim::get_propellant_run_blocker(const String& outcrop, double target_kg) const { return String(core_.propellant_run_blocker(outcrop.utf8().get_data(),target_kg).c_str()); }
bool EverwardSim::start_propellant_run(const String& outcrop, double target_kg) { return core_.start_propellant_run(outcrop.utf8().get_data(),target_kg); }
bool EverwardSim::stop_propellant_run() { return core_.stop_propellant_run(); }
String EverwardSim::get_strip_blocker(const String& section_id) const { return String(core_.strip_blocker(section_id.utf8().get_data()).c_str()); }
bool EverwardSim::start_strip(const String& section_id) { return core_.start_strip(section_id.utf8().get_data()); }
bool EverwardSim::stop_strip() { return core_.stop_strip(); }
// Colour Filter Wheel Mk I: installed bands and their measured selectivity.
Dictionary EverwardSim::get_colour_filters() const {
    Dictionary d;
    Array bands;
    Dictionary selectivity;
    for (int b=0;b<everward::simulation::filter_band_count;++b) if (const double clean=core_.filter_selectivity(b); clean>0.0) {
        const String name(everward::simulation::filter_band_name[b]);
        bands.push_back(name);
        selectivity[name]=clean;
    }
    d["bands"]=bands;
    d["coated"]=core_.coated_filters();
    d["selectivity"]=selectivity;
    d["lens_installed"]=core_.installed_lens()!=nullptr;
    return d;
}
Dictionary EverwardSim::get_awakening_energy() const {
    Dictionary d;
    if (!core_.awakening_energy_active()) return d;
    const auto draw=core_.power_allocations();
    const double load=draw[0]+draw[1]+draw[2]+draw[3];
    const double gen=core_.solar_readout().generation_w;
    const double reserve=core_.stored_energy_j(),capacity=core_.energy_capacity_j();
    d["generation_w"]=gen;
    d["drive_force_n"]=core_.drive_force();
    d["ground_trial_active"]=core_.ground_trial_active();
    d["ground_trial_targeted"]=core_.ground_trial_targeted();
    d["ground_turn_active"]=core_.ground_turn_active();
    d["ground_drive_held"]=core_.ground_drive_held();
    d["off_spine"]=core_.off_spine();
    d["on_level_ground"]=core_.on_level_ground();
    d["ground_slope"]=core_.ground_slope();
    d["heading_degrees"]=core_.heading_degrees();
    d["ground_result"]=String(core_.last_ground_result().c_str());
    d["ground_trial_blocker"]=String(core_.ground_trial_blocker().c_str());
    d["collector_peak_w"]=core_.collector_peak();
    d["fan_peak_w"]=core_.fan_peak();
    d["collector_mounts_used"]=core_.installed_collector_count();
    d["collector_mounts"]=everward::simulation::kAwakeningCollectorMounts;
    d["collector_generation_w"]=core_.collector_peak()*core_.awakening_irradiance()/1000.0;
    d["irradiance_w_m2"]=core_.awakening_irradiance();
    d["load_w"]=load;
    d["net_w"]=gen-load;
    d["charge_fraction"]=reserve/capacity;
    d["reserve_j"]=reserve;
    d["capacity_j"]=capacity;
    d["critical_reserve_j"]=everward::simulation::opening_critical_reserve_j(capacity);
    const auto band = everward::simulation::opening_reserve_band(reserve, capacity);
    d["critical"] = band != everward::simulation::ReserveBand::Normal;
    d["depleted"] = band == everward::simulation::ReserveBand::Empty;
    d["warning"] = String(everward::simulation::reserve_warning(band));
    d["hibernate"]=load==0;
    if (load>gen) d["seconds_at_current_load"]=reserve/(load-gen);
    return d;
}
String EverwardSim::get_battery_manufacture_blocker(const String& lot,const String& conductor,const String& insulator) const {
    return String::utf8(core_.battery_manufacture_blocker(lot.utf8().get_data(),conductor.utf8().get_data(),insulator.utf8().get_data()).c_str());
}
bool EverwardSim::manufacture_battery(const String& lot,const String& conductor,const String& insulator) {
    return core_.manufacture_battery(lot.utf8().get_data(),conductor.utf8().get_data(),insulator.utf8().get_data());
}
String EverwardSim::get_cell_step_blocker(const String& lot,const String& step) const {
    return String::utf8(core_.cell_step_blocker(lot.utf8().get_data(),step.utf8().get_data()).c_str());
}
bool EverwardSim::run_cell_step(const String& lot,const String& step) {
    return core_.run_cell_step(lot.utf8().get_data(),step.utf8().get_data());
}
Array EverwardSim::get_research_knowledge() const {
    Array out;
    for (const auto& k : core_.research_knowledge()) {
        Dictionary d;
        d["lot"] = String(k.lot_id.c_str());
        d["provenance"] = core_.research_bench_active() ? "developer bench (authored specimen)" : "MAPS diagnostic intake (collected specimen)";
        if (const auto r = core_.specimen_provenance(k.lot_id)) {
            d["provenance"] = "physical intake receipt";
            d["source_body_id"] = String(r->source_body_id.c_str());
            PackedFloat64Array location;
            location.push_back(r->collection_position_m.x);
            location.push_back(r->collection_position_m.y);
            location.push_back(r->collection_position_m.z);
            d["collection_position_m"] = location;
            d["grasp_tick"] = r->grasp_tick;
            d["delivery_tick"] = r->delivery_tick;
            d["collection_arm"] = r->arm;
            d["collected_mass_kg"] = r->collected_mass_kg;
            if (r->drive_test) d["drive_force_proxy_n"]=r->drive_test->measurement;
            if (r->drive_install) d["drive_installed"]=true;
            if (r->thruster_form) d["thruster_formed"]=true;
            if (r->thrust_test) {
                d["thrust_n"]=r->thrust_test->measurement;
                d["thruster_exhaust_speed_mps"]=everward::simulation::thruster_exhaust_speed_v1(r->source_body_id);
            }
            if (r->thruster_install) d["thruster_installed"]=true;
            d["collector_stage_count"]=static_cast<int64_t>(r->solar_stages.size());
            if (!r->solar_stages.empty()) {
                d["pv_loaded_voltage_v"]=r->solar_stages[0].measurement;
                d["pv_loaded_current_a"]=r->solar_stages[0].measurement/10.0;
            }
            if (r->solar_stages.size()>=2) {
                d["collector_lot"]=String(everward::simulation::campaign_solar_lot(k.lot_id).c_str());
                d["collector_mass_kg"]=r->refinement_evidence->balance.retained_kg();
            }
            if (r->solar_stages.size()>=3) {
                d["collector_qc_voltage_v"]=r->solar_stages[2].measurement;
                d["collector_peak_w"]=everward::simulation::collector_peak_w(r->solar_stages[2].measurement);
            }
            d["collector_installed"]=r->solar_stages.size()==4;
            if (r->xrf_scan_tick) {
                d["xrf_scan_tick"]=*r->xrf_scan_tick;
                d["xrf_scan_scope"]=r->xrf_scan_fragments?"fragments":"intact";
                Array channels;
                d["xrf_model_version"]=r->xrf_scan_model_version;
                const auto append_channels=[&](const auto& counts,const auto& elements,const auto& energies) {
                    for (std::size_t i=0;i<counts.size();++i) {
                        Dictionary peak;
                        peak["element"]=elements[i];
                        peak["energy_kev"]=energies[i];
                        peak["counts"]=counts[i];
                        channels.append(peak);
                    }
                };
                if (r->xrf_scan_model_version==2)
                    append_channels(everward::simulation::xrf_counts_v2(r->source_body_id),everward::simulation::xrf_line_element_v2,everward::simulation::xrf_line_kev_v2);
                else
                    append_channels(everward::simulation::xrf_counts_v1(r->source_body_id),everward::simulation::xrf_line_element,everward::simulation::xrf_line_kev);
                d["xrf_channels"]=channels;
            }
            if (r->xrf_install_tick) d["xrf_install_tick"]=*r->xrf_install_tick;
            if (r->drop_test_tick) {
                d["drop_test_tick"]=*r->drop_test_tick;
                d["gravity_mps2"]=everward::simulation::drop_gravity_estimate_mps2();
                d["gravity_uncertainty_mps2"]=everward::simulation::drop_gravity_uncertainty_mps2();
            }
            if (r->outgas_test_tick) {
                d["outgas_test_tick"]=*r->outgas_test_tick;
                d["volatile_fraction"]=everward::simulation::outgas_measured_fraction_v1(r->source_body_id);
            }
            if (r->vibration_install_tick) d["vibration_install_tick"]=*r->vibration_install_tick;
            if (r->reaction_test_tick) {
                const auto x=everward::binding::SimCore::reaction_reading(*r);
                d["reaction_test_tick"]=*r->reaction_test_tick;
                d["reaction_loss_mg"]=x.loss_mg;
                d["reaction_gain_mg"]=x.gain_mg;
                d["reaction_heat_j"]=x.heat_j;
                d["reaction_onset_k"]=x.onset_k;
            }
            if (r->tap_test_tick) {
                d["tap_test_tick"]=*r->tap_test_tick;
                d["tap_frequency_hz"]=everward::simulation::tap_frequency_hz_v1(r->source_body_id);
                d["tap_quality"]=everward::simulation::tap_quality_v1(r->source_body_id);
            }
            if (r->xrf_calibration_tick) {
                d["xrf_calibration_tick"]=*r->xrf_calibration_tick;
                d["xrf_reference_kev"]=PackedFloat64Array();
                PackedFloat64Array refs;
                for (double e:everward::simulation::xrf_reference_kev) refs.push_back(e);
                d["xrf_reference_kev"]=refs;
            }
            if (r->fragment_screen_install_tick) {
                d["fragment_screen_installed"]=true;
                d["fragment_screen_install_tick"]=*r->fragment_screen_install_tick;
            }
            if (r->fragment_screen) {
                const auto& f=*r->fragment_screen;
                d["fragment_screen_tick"]=f.tick;
                d["fragment_screen_feed_kg"]=f.feed_kg;
                d["fragment_fine_kg"]=f.fine_kg;
                d["fragment_coarse_kg"]=f.feed_kg-f.fine_kg;
                d["fragment_fine_lot"]=String(everward::simulation::fragment_fine_lot(k.lot_id).c_str());
                d["fragment_coarse_lot"]=String(everward::simulation::fragment_coarse_lot(k.lot_id).c_str());
                for (std::size_t i=0;i<2;++i) if (r->fraction_electrical[i]) {
                    const auto& m=*r->fraction_electrical[i];
                    d[i==0?"fine_electrical_tick":"coarse_electrical_tick"]=m.tick;
                    d[i==0?"fine_resistance_ohm":"coarse_resistance_ohm"]=m.resistance_ohm;
                }
                for (std::size_t i=0;i<2;++i) if (r->fraction_thermal[i]) {
                    const auto& m=*r->fraction_thermal[i];
                    d[i==0?"fine_thermal_tick":"coarse_thermal_tick"]=m.tick;
                    d[i==0?"fine_rise_k":"coarse_rise_k"]=m.rise_k;
                }
                for (std::size_t i=0;i<2;++i) if (r->fraction_compact_tick[i]) {
                    d[i==0?"fine_compact_tick":"coarse_compact_tick"]=*r->fraction_compact_tick[i];
                    d[i==0?"fine_coupon_lot":"coarse_coupon_lot"]=String(everward::simulation::fraction_coupon_lot(k.lot_id,i==1).c_str());
                }
                for (std::size_t i=0;i<2;++i) if (r->coupon_electrical[i]) {
                    const auto& m=*r->coupon_electrical[i];
                    d[i==0?"fine_coupon_electrical_tick":"coarse_coupon_electrical_tick"]=m.tick;
                    d[i==0?"fine_coupon_resistance_ohm":"coarse_coupon_resistance_ohm"]=m.resistance_ohm;
                }
            }
            if (r->metrology_install) {
                d["metrology_installed"]=true;
                d["metrology_install_tick"]=r->metrology_install->end_tick;
            }
            if (r->metrology_measure) {
                d["volume_proxy_cm3"]=r->metrology_measure->measurement;
                d["density_proxy_kg_m3"]=r->collected_mass_kg*1e6/r->metrology_measure->measurement;
                d["metrology_measure_tick"]=r->metrology_measure->end_tick;
            }
            if (r->bias_pulse) {
                d["bias_pulse_tick"] = r->bias_pulse->tick;
                d["bias_pulse_voltage_v"] = 0.5;
                d["bias_pulse_positive_microamp"] = r->bias_pulse->positive_current_microamp;
                d["bias_pulse_negative_microamp"] = r->bias_pulse->negative_current_microamp;
                d["bias_pulse_relaxation_mv"] = r->bias_pulse->relaxation_millivolt;
                d["bias_pulse_energy_j"] = everward::simulation::campaign_bias_pulse_energy_j;
            }
        }
        d["observation_count"] = static_cast<int64_t>(k.observation_count);
        d["experiment_energy_j"] = k.experiment_energy_j;
        d["intact_mass_kg"] = core_.inventory_kg(k.lot_id);
        if (const auto r = core_.specimen_provenance(k.lot_id); r && r->cast_evidence) {
            const auto output = everward::simulation::campaign_cast_lot(k.lot_id);
            d["cast_lot"] = String(output.c_str());
            d["cast_mass_kg"] = core_.inventory_kg(output);
            d["cast_energy_j"] = r->cast_evidence->input_j;
        }
        if (const auto r = core_.specimen_provenance(k.lot_id); r && r->refinement_evidence) {
            const auto& e = *r->refinement_evidence;
            const auto& b = e.balance;
            d["refined_lot"] = String(everward::simulation::campaign_refined_lot(k.lot_id).c_str());
            d["residue_lot"] = String(everward::simulation::campaign_residue_lot(k.lot_id).c_str());
            d["refined_mass_kg"] = b.retained_kg();
            d["residue_mass_kg"] = b.reject_kg();
            d["feed_purity"] = b.feed_purity();
            d["refined_purity"] = b.product_purity();
            d["target_recovery"] = b.recovery();
            d["refinement_energy_j"] = e.cycle.input_j+e.separation_input_j;
            d["feed_target_kg"] = b.feed_target_kg;
            d["retained_target_kg"] = b.retained_target_kg;
            d["retained_impurity_kg"] = b.retained_impurity_kg;
            d["refined_available_kg"]=core_.inventory_kg(everward::simulation::campaign_refined_lot(k.lot_id));
            d["tray_stage_count"]=static_cast<int64_t>(r->tray_stages.size());
            if (!r->tray_stages.empty()) {
                d["tray_deflection_mm"]=r->tray_stages[0].measurement;
                d["tray_proof_pass"]=everward::simulation::tray_proof_pass(r->tray_stages[0]);
            }
            if (r->tray_stages.size()>=2) {
                d["tray_lot"]=String(everward::simulation::campaign_tray_lot(k.lot_id).c_str());
                d["tray_mass_kg"]=b.retained_kg();
            }
            if (r->tray_stages.size()>=3) {
                d["tray_length_mm"]=r->tray_stages[2].measurement;
                d["tray_qc_pass"]=everward::simulation::tray_qc_pass(r->tray_stages[2]);
            }
            d["tray_installed"]=r->tray_stages.size()==4;
            d["electrical_stage_count"]=static_cast<int64_t>(r->link_stages.size());
            if (!r->link_stages.empty()) {
                const auto resistance=r->link_stages[0].measurement;
                const auto kind=everward::simulation::link_kind(resistance);
                d["refined_resistance_ohm"]=resistance;
                d["electrical_kind"]=kind==1?"conductor":kind==2?"insulator":"neither";
            }
            if (r->link_stages.size()>=2) {
                d["electrical_lot"]=String(everward::simulation::campaign_link_lot(k.lot_id).c_str());
                d["electrical_mass_kg"]=b.retained_kg();
            }
            if (r->link_stages.size()==3) {
                d["electrical_qc_ohm"]=r->link_stages[2].measurement;
                d["electrical_qc_pass"]=everward::simulation::link_qc_pass(r->link_stages[0].measurement,r->link_stages[2].measurement);
            }
        }
        if (k.phase_evidence) {
            d["phase_melted"] = k.phase_evidence->melted;
            d["phase_peak_k"] = k.phase_evidence->peak_k;
            d["phase_input_j"] = k.phase_evidence->input_j;
            d["phase_start_tick"] = k.phase_evidence->start_tick;
            d["phase_end_tick"] = k.phase_evidence->end_tick;
        }
        if (k.optical_observation) d["optical_observation"] = String(k.optical_observation->c_str());
        if (k.thermal_rise_millikelvin) { d["temperature_rise_k"] = *k.thermal_rise_millikelvin / 1000.0; d["initial_temperature_k"] = everward::simulation::thermal_baseline_k; }
        if (k.measured_resistance_ohm) { d["resistance_ohm"] = *k.measured_resistance_ohm; d["test_voltage_v"] = 1.0; d["current_a"] = 1.0 / *k.measured_resistance_ohm; }
        if (k.no_fracture_at_n) d["no_fracture_at_n"] = *k.no_fracture_at_n;
        if (k.fracture_at_n) d["fracture_at_n"] = *k.fracture_at_n;
        if (k.fragment_lot_id) {
            d["fragment_lot"] = String(k.fragment_lot_id->c_str());
            d["fragment_mass_kg"] = core_.inventory_kg(*k.fragment_lot_id);
        }
        out.push_back(d);
    }
    return out;
}
Array EverwardSim::get_research_observations() const {
    std::vector<std::pair<int64_t,Dictionary>> journal;
    for (const auto& o : core_.research_observations()) journal.emplace_back(o.tick,research_observation(o));
    for (const auto& k : core_.research_knowledge()) {
        if (const auto r=core_.specimen_provenance(k.lot_id)) {
            for (bool install:{false,true}) {
                const auto& stage=install?r->drive_install:r->drive_test;
                if(!stage) continue;
                Dictionary row;
                row["lot"]=String(k.lot_id.c_str());
                row["test"]=install?"ground drive installation":"actuator force test";
                row["outcome"]=install?"drive installed":stage->measurement>=125?"proxy test passed":"proxy test failed";
                row["tick"]=stage->end_tick;
                row["start_tick"]=stage->start_tick;
                row["mass_kg"]=r->refinement_evidence->balance.retained_kg();
                row["energy_j"]=stage->energy_j;
                row["detail"]="Provisional ground traction model; not flight propulsion.";
                journal.emplace_back(stage->end_tick,row);
            }
            for (std::size_t i=0;i<r->solar_stages.size();++i) {
                const auto& stage=r->solar_stages[i];
                Dictionary row;
                row["lot"]=String(k.lot_id.c_str());
                row["test"]=everward::simulation::collector_operations[i];
                row["outcome"]=i==0?(stage.measurement>0?"light response recorded":"no light response"):i==1?"collector formed":i==2?(stage.measurement>0?"load QC passed":"load QC failed"):"collector installed";
                row["tick"]=stage.end_tick;
                row["start_tick"]=stage.start_tick;
                row["mass_kg"]=r->refinement_evidence->balance.retained_kg();
                row["energy_j"]=stage.energy_j;
                row["detail"]="Modeled response at 1000 W/m2 and 10 ohm load; dark reference zero.";
                journal.emplace_back(stage.end_tick,row);
            }
            if (r->xrf_scan_tick) {
                Dictionary row;
                row["lot"]=String(k.lot_id.c_str());
                row["test"]="XRF (X-ray fluorescence spectroscopy)";
                row["outcome"]=r->xrf_scan_model_version==2?"qualitative six-channel spectrum recorded":"qualitative three-channel spectrum recorded";
                row["tick"]=*r->xrf_scan_tick;
                row["mass_kg"]=r->collected_mass_kg;
                row["energy_j"]=everward::simulation::xrf_scan_j;
                row["detail"]=r->xrf_scan_model_version==2?"Fictional Ti/Mn/Fe/Ni/Cu/Zn diagnostic counts; concentrations and unmodeled elements unknown.":"Fictional Fe/Cu/Zn diagnostic counts; concentrations and unmodeled elements unknown.";
                journal.emplace_back(*r->xrf_scan_tick,row);
            }
            if (r->xrf_calibration_tick) {
                Dictionary row;
                row["lot"]=String(k.lot_id.c_str());
                row["test"]="XRF reference check";
                row["outcome"]="synthetic energy-axis reference recorded";
                row["tick"]=*r->xrf_calibration_tick;
                row["mass_kg"]=0.0;
                row["energy_j"]=everward::simulation::xrf_calibration_j;
                row["detail"]="Nominal Fe 6.40 keV and Cu 8.05 keV; modeled reference check, not concentration calibration.";
                journal.emplace_back(*r->xrf_calibration_tick,row);
            }
            if (r->xrf_install_tick) {
                Dictionary row;
                row["lot"]=String(k.lot_id.c_str());
                row["test"]="XRF prototype installation";
                row["outcome"]="abstract module installed";
                row["tick"]=*r->xrf_install_tick;
                row["mass_kg"]=r->refinement_evidence->balance.retained_kg();
                row["energy_j"]=everward::simulation::xrf_install_j;
                row["detail"]="Modeled installation; no elemental evidence or real hardware design.";
                journal.emplace_back(*r->xrf_install_tick,row);
            }
            if (r->fragment_screen_install_tick) {
                Dictionary row;
                row["lot"]=String(k.lot_id.c_str());
                row["test"]="fragment screen";
                row["outcome"]="screen installed";
                row["tick"]=*r->fragment_screen_install_tick;
                row["mass_kg"]=r->refinement_evidence->balance.retained_kg();
                row["energy_j"]=everward::simulation::fragment_screen_install_j;
                row["detail"]="Conductor committed to logical particle-size classification attachment.";
                journal.emplace_back(*r->fragment_screen_install_tick,row);
            }
            if (r->fragment_screen) {
                const auto& f=*r->fragment_screen;
                Dictionary row;
                row["lot"]=String(k.lot_id.c_str());
                row["test"]="fragment classification";
                row["outcome"]="fine and coarse fractions stored";
                row["tick"]=f.tick;
                row["mass_kg"]=f.feed_kg;
                row["energy_j"]=everward::simulation::fragment_screen_test_j;
                row["detail"]=String("Modeled fine ")+String::num(f.fine_kg,6)+" kg; coarse "+String::num(f.feed_kg-f.fine_kg,6)+" kg. Particle-size proxy; composition unknown.";
                journal.emplace_back(f.tick,row);
            }
            for (std::size_t i=0;i<2;++i) if (r->fraction_electrical[i]) {
                const auto& f=*r->fraction_electrical[i];
                Dictionary row;
                row["lot"]=String(k.lot_id.c_str());
                row["test"]=i==0?"fine fraction electrical":"coarse fraction electrical";
                row["outcome"]="packed-bed contact resistance recorded";
                row["tick"]=f.tick;
                row["mass_kg"]=i==0?r->fragment_screen->fine_kg:r->fragment_screen->feed_kg-r->fragment_screen->fine_kg;
                row["energy_j"]=everward::simulation::fraction_electrical_energy_j;
                row["detail"]=String("1 V contact screening: ")+String::num(f.resistance_ohm,3)+" ohm; composition and bulk conductivity unknown.";
                journal.emplace_back(f.tick,row);
            }
            for (std::size_t i=0;i<2;++i) if (r->fraction_thermal[i]) {
                const auto& f=*r->fraction_thermal[i];
                Dictionary row;
                row["lot"]=String(k.lot_id.c_str());
                row["test"]=i==0?"fine fraction thermal":"coarse fraction thermal";
                row["outcome"]="modeled heat response recorded";
                row["tick"]=f.tick;
                row["mass_kg"]=i==0?r->fragment_screen->fine_kg:r->fragment_screen->feed_kg-r->fragment_screen->fine_kg;
                row["energy_j"]=everward::simulation::fraction_thermal_energy_j;
                row["detail"]=String("10 J heat pulse; 40 J overhead; rise ")+String::num(f.rise_k,6)+" K. Not intrinsic heat capacity.";
                journal.emplace_back(f.tick,row);
            }
            for (std::size_t i=0;i<2;++i) if (r->fraction_compact_tick[i]) {
                Dictionary row;
                row["lot"]=String(k.lot_id.c_str());
                row["test"]=i==0?"fine fraction compaction":"coarse fraction compaction";
                row["outcome"]="test coupon stored";
                row["tick"]=*r->fraction_compact_tick[i];
                row["mass_kg"]=i==0?r->fragment_screen->fine_kg:r->fragment_screen->feed_kg-r->fragment_screen->fine_kg;
                row["energy_j"]=everward::simulation::fraction_compact_energy_j;
                row["detail"]="Modeled compaction; mass retained, coupon properties unknown.";
                journal.emplace_back(*r->fraction_compact_tick[i],row);
            }
            for (std::size_t i=0;i<2;++i) if (r->coupon_electrical[i]) {
                const auto& f=*r->coupon_electrical[i];
                Dictionary row;
                row["lot"]=String(k.lot_id.c_str());
                row["test"]=i==0?"fine coupon electrical":"coarse coupon electrical";
                row["outcome"]="coupon contact resistance recorded";
                row["tick"]=f.tick;
                row["mass_kg"]=i==0?r->fragment_screen->fine_kg:r->fragment_screen->feed_kg-r->fragment_screen->fine_kg;
                row["energy_j"]=everward::simulation::coupon_electrical_energy_j;
                row["detail"]=String("1 V modeled coupon screening: ")+String::num(f.resistance_ohm,3)+" ohm; bulk conductivity and chemistry unknown.";
                journal.emplace_back(f.tick,row);
            }
            for (bool install:{true,false}) {
                const auto& stage=install?r->metrology_install:r->metrology_measure;
                if (!stage) continue;
                Dictionary row;
                row["lot"]=String(k.lot_id.c_str());
                row["test"]="metrology";
                row["outcome"]=install?"instrument installed":"volume proxy measured";
                row["tick"]=stage->end_tick;
                row["start_tick"]=stage->start_tick;
                row["mass_kg"]=install?r->refinement_evidence->balance.retained_kg():r->collected_mass_kg;
                row["energy_j"]=stage->energy_j;
                row["detail"]=install?"Conductor committed to fixture attachment.":"Quantized sphere volume; apparent density, not chemistry or true grain density.";
                journal.emplace_back(stage->end_tick,row);
            }
        }
        if (!k.phase_evidence) continue;
        const auto r = core_.specimen_provenance(k.lot_id);
        if (!r) continue;
        const auto& e = *k.phase_evidence;
        Dictionary d;
        d["lot"] = String(k.lot_id.c_str());
        d["resulting_lot"] = String(k.lot_id.c_str());
        d["test"] = "phase cycle";
        d["outcome"] = e.melted ? "melted and resolidified" : "no melting observed";
        d["tick"] = e.end_tick;
        d["start_tick"] = e.start_tick;
        d["mass_kg"] = r->collected_mass_kg;
        d["energy_j"] = e.input_j;
        d["peak_temperature_k"] = e.peak_k;
        d["detail"] = String("Sealed phase cycle; peak ") + String::num(e.peak_k,2) + " K; cooled to baseline; processing recipe unknown.";
        journal.emplace_back(e.end_tick,d);
        if (r->cast_evidence) {
            Dictionary cast;
            cast["lot"] = String(k.lot_id.c_str());
            cast["resulting_lot"] = String(everward::simulation::campaign_cast_lot(k.lot_id).c_str());
            cast["test"] = "manufacturing";
            cast["outcome"] = "cast blank banked";
            cast["tick"] = r->cast_evidence->end_tick;
            cast["start_tick"] = r->cast_evidence->start_tick;
            cast["mass_kg"] = r->collected_mass_kg;
            cast["energy_j"] = r->cast_evidence->input_j;
            cast["detail"] = "Solid cast blank; original lot consumed; purity and engineering qualification unknown.";
            journal.emplace_back(r->cast_evidence->end_tick,cast);
        }
        if (r->refinement_evidence) {
            const auto& ref = *r->refinement_evidence;
            Dictionary row;
            row["lot"] = String(k.lot_id.c_str());
            row["resulting_lot"] = String(everward::simulation::campaign_refined_lot(k.lot_id).c_str());
            row["test"] = "refinement";
            row["outcome"] = "refined and residue fractions banked";
            row["tick"] = ref.cycle.end_tick;
            row["start_tick"] = ref.cycle.start_tick;
            row["mass_kg"] = ref.balance.feed_kg;
            row["energy_j"] = ref.cycle.input_j+ref.separation_input_j;
            row["detail"] = "Modeled binary constituent separation; both outputs retained. Chemical identity and qualification unknown.";
            journal.emplace_back(ref.cycle.end_tick,row);
            for (std::size_t i=0;i<r->tray_stages.size();++i) {
                const auto& s=r->tray_stages[i];
                Dictionary t;
                t["lot"]=String(k.lot_id.c_str());
                t["resulting_lot"]=String(everward::simulation::campaign_tray_lot(k.lot_id).c_str());
                t["test"]=everward::simulation::tray_operation[i];
                t["outcome"]=i==0?(everward::simulation::tray_proof_pass(s)?"proof passed":"proof failed"):i==1?"tray formed":i==2?(everward::simulation::tray_qc_pass(s)?"QC passed":"QC failed"):"tray installed";
                t["tick"]=s.end_tick;
                t["start_tick"]=s.start_tick;
                t["mass_kg"]=ref.balance.retained_kg();
                t["energy_j"]=s.energy_j;
                t["detail"]="Scoped modeled tray recipe, not general material certification.";
                journal.emplace_back(s.end_tick,t);
            }
            for (std::size_t i=0;i<r->link_stages.size();++i) {
                const auto& s=r->link_stages[i];
                Dictionary t;
                t["lot"]=String(k.lot_id.c_str());
                t["resulting_lot"]=String((i==0?everward::simulation::campaign_refined_lot(k.lot_id):everward::simulation::campaign_link_lot(k.lot_id)).c_str());
                t["test"]=everward::simulation::link_operation[i];
                t["outcome"]=i==0?(everward::simulation::link_kind(s.measurement)==0?"qualification failed":"electrical feed qualified"):i==1?"electrical part formed":everward::simulation::link_qc_pass(r->link_stages[0].measurement,s.measurement)?"electrical QC passed":"electrical QC failed";
                t["tick"]=s.end_tick;
                t["start_tick"]=s.start_tick;
                t["mass_kg"]=ref.balance.retained_kg();
                t["energy_j"]=s.energy_j;
                t["detail"]="Modeled 1 V contact geometry only; not a current or dielectric voltage rating.";
                journal.emplace_back(s.end_tick,t);
            }
        }
    }
    std::stable_sort(journal.begin(),journal.end(),[](const auto& a,const auto& b){return a.first<b.first;});
    Array out;
    for (const auto& entry : journal) out.push_back(entry.second);
    return out;
}
bool EverwardSim::advance_ticks(int64_t wall_ticks) { return core_.advance_ticks(wall_ticks); }
int64_t EverwardSim::get_tick() const { return core_.tick(); }
bool EverwardSim::set_velocity(double x, double y, double z) { return core_.set_velocity(x, y, z); }

PackedFloat64Array EverwardSim::get_position() const {
    const auto p = core_.position();
    PackedFloat64Array out;
    out.push_back(p.x);
    out.push_back(p.y);
    out.push_back(p.z);
    return out;
}

static PackedFloat64Array triple(double a, double b, double c) {
    PackedFloat64Array out;
    out.push_back(a);
    out.push_back(b);
    out.push_back(c);
    return out;
}

PackedFloat64Array EverwardSim::get_velocity() const {
    const auto v = core_.velocity();
    return triple(v.x, v.y, v.z);
}
PackedFloat64Array EverwardSim::get_attitude() const {
    const auto a = core_.attitude();
    return triple(a.yaw, a.pitch, a.roll);
}
bool EverwardSim::adjust_attitude(double yaw, double pitch, double roll) { return core_.adjust_attitude(yaw, pitch, roll); }
bool EverwardSim::adjust_local_velocity(double x, double y, double z) { return core_.adjust_local_velocity(x, y, z); }
bool EverwardSim::add_sphere_body(const String& id, double x, double y, double z, double radius) {
    return core_.add_sphere_body(std::string(id.utf8().get_data()), x, y, z, radius);
}
void EverwardSim::clear_bodies() { core_.clear_bodies(); }
bool EverwardSim::move_sphere_body(const String& id, double x, double y, double z) {
    return core_.move_sphere_body(std::string(id.utf8().get_data()), x, y, z);
}
Dictionary EverwardSim::get_last_contact() const {
    const auto c = core_.last_contact();
    Dictionary d;
    d["has_contact"] = c.has_contact;
    d["body_id"] = String::utf8(c.body_id.c_str());
    d["point"] = triple(c.point.x, c.point.y, c.point.z);
    d["normal"] = triple(c.normal.x, c.normal.y, c.normal.z);
    d["normal_speed"] = c.normal_speed;
    d["tick"] = c.tick;
    return d;
}
int64_t EverwardSim::drain_contact_events() { return core_.drain_contact_events(); }

static std::string to_std(const String& s) { return std::string(s.utf8().get_data()); }
static PackedFloat64Array angles3(const everward::simulation::ManipulatorArmAngles& a) {
    return triple(a.shoulder_degrees, a.elbow_degrees, a.wrist_degrees);
}

bool EverwardSim::add_specimen(const String& id,double x,double y,double z,double radius,const String& lot,double mass) {
    return core_.add_specimen(to_std(id),x,y,z,radius,to_std(lot),mass);
}
bool EverwardSim::begin_specimen_acquisition(int64_t arm,const String& target) {
    return arm >= 0 && arm < 2 && core_.begin_specimen_acquisition(static_cast<int>(arm),to_std(target));
}
bool EverwardSim::cancel_specimen_acquisition(int64_t arm) {
    return arm >= 0 && arm < 2 && core_.cancel_specimen_acquisition(static_cast<int>(arm));
}
bool EverwardSim::grasp_specimen(int64_t arm,const String& target) {
    return arm >= 0 && arm < 2 && core_.grasp_specimen(static_cast<int>(arm),to_std(target));
}
String EverwardSim::get_held_specimen(int64_t arm) const {
    if (arm < 0 || arm > 1) return {};
    return String::utf8(core_.held_specimen(static_cast<int>(arm)).c_str());
}
Dictionary EverwardSim::plan_specimen_delivery(int64_t arm) const {
    Dictionary d;
    Array waypoints;
    const auto path = arm >= 0 && arm < 2 ? core_.plan_specimen_delivery(static_cast<int>(arm)) : std::nullopt;
    if (path) for (const auto& w : *path) waypoints.push_back(angles3(w));
    d["ok"] = path.has_value();
    d["waypoints"] = waypoints;
    return d;
}
bool EverwardSim::deliver_specimen(int64_t arm) {
    return arm >= 0 && arm < 2 && core_.deliver_specimen(static_cast<int>(arm));
}
bool EverwardSim::release_specimen(int64_t arm) {
    return arm >= 0 && arm < 2 && core_.release_specimen(static_cast<int>(arm));
}
bool EverwardSim::add_deposit(const String& id, double x, double y, double z, double radius, const String& material_id,
                              const String& display_name, double remaining_kg, double kg_per_cycle) {
    return core_.add_deposit(to_std(id), x, y, z, radius, to_std(material_id), to_std(display_name), remaining_kg,
                             kg_per_cycle);
}
bool EverwardSim::is_surveyed(const String& id) const { return core_.is_surveyed(to_std(id)); }
double EverwardSim::get_world_deposit_remaining_kg(const String& id) const {
    return core_.world_deposit_remaining_kg(to_std(id));
}
bool EverwardSim::start_scan(const String& target_id, double duration_s) {
    return core_.start_scan(to_std(target_id), duration_s);
}
bool EverwardSim::cancel_scan() { return core_.cancel_scan(); }
bool EverwardSim::is_scanning() const { return core_.is_scanning(); }
double EverwardSim::get_scan_remaining_s() const { return core_.scan_remaining_s(); }
String EverwardSim::get_scan_target() const { return String::utf8(core_.scan_target().c_str()); }
bool EverwardSim::toggle_arm(int64_t arm) { return core_.toggle_arm(static_cast<int>(arm)); }
bool EverwardSim::attach_tool(int64_t arm) { return core_.attach_tool(static_cast<int>(arm)); }
bool EverwardSim::detach_tool(int64_t arm) { return core_.detach_tool(static_cast<int>(arm)); }
bool EverwardSim::set_joint_targets(int64_t arm, double shoulder, double elbow, double wrist) {
    return core_.set_joint_targets(static_cast<int>(arm), shoulder, elbow, wrist);
}
Dictionary EverwardSim::get_arm_state(int64_t arm) const {
    const auto a = core_.arm_info(static_cast<int>(arm));
    Dictionary d;
    d["deployed"] = a.deployed;
    d["deploying"] = a.deploying;
    d["stowing"] = a.stowing;
    d["tool_attached"] = a.tool_attached;
    d["accepts_joint_commands"] = a.accepts_joint_commands;
    d["deployment_fraction"] = a.deployment_fraction;
    d["angles"] = angles3(a.angles);
    d["commanded"] = angles3(a.commanded);
    return d;
}
Array EverwardSim::get_arm_points(int64_t arm) const {
    Array out;
    for (const auto& p : core_.arm_points(static_cast<int>(arm))) out.push_back(triple(p.x, p.y, p.z));
    return out;
}
Dictionary EverwardSim::plan_staging(int64_t arm, const String& target_id) const {
    const auto p = core_.plan_staging(static_cast<int>(arm), to_std(target_id));
    Dictionary d;
    d["has_solution"] = p.has_solution;
    d["position"] = triple(p.probe_position.x, p.probe_position.y, p.probe_position.z);
    d["angles"] = angles3(p.angles);
    d["tool_gap_m"] = p.tool_gap_m;
    return d;
}
Dictionary EverwardSim::plan_arm_path(int64_t arm, double shoulder, double elbow, double wrist) const {
    const auto path = core_.plan_arm_path(static_cast<int>(arm), shoulder, elbow, wrist);
    Dictionary d;
    Array waypoints;
    if (path) {
        for (const auto& w : *path) waypoints.push_back(angles3(w));
    }
    d["ok"] = path.has_value();
    d["waypoints"] = waypoints;
    return d;
}
Dictionary EverwardSim::get_tool_work_pose(int arm, const String& body_id) const {
    Dictionary d;
    const auto pose = core_.tool_work_pose(arm, to_std(body_id));
    if (pose) d["angles"] = angles3(*pose);
    return d;
}
Dictionary EverwardSim::arm_toggle_plan(int arm) const {
    const auto p = core_.arm_toggle_plan(arm);
    Dictionary d;
    d["deploying"] = p.deploying;
    d["refusal"] = String::utf8(p.refusal.c_str());
    return d;
}
Dictionary EverwardSim::evaluate_mine(const String& target_id) const {
    const auto r = core_.evaluate_mine(to_std(target_id));
    Dictionary d;
    d["ready"] = r.accepted;   // the dry run's "would be accepted"
    d["remaining_kg"] = r.remaining_kg;
    d["tool_gap_m"] = r.tool_gap_m;
    d["arm"] = r.arm;
    d["reason"] = String::utf8(r.reason.c_str());
    return d;
}
Dictionary EverwardSim::mine_deposit(const String& target_id) {
    const auto r = core_.mine_deposit(to_std(target_id));
    Dictionary d;
    d["accepted"] = r.accepted;
    d["extracted_kg"] = r.extracted_kg;
    d["remaining_kg"] = r.remaining_kg;
    d["tool_gap_m"] = r.tool_gap_m;
    d["arm"] = r.arm;
    d["material_id"] = String::utf8(r.material_id.c_str());
    d["reason"] = String::utf8(r.reason.c_str());
    return d;
}

bool EverwardSim::add_opening_ridge(const String& id, double x, double y, double z, double radius) {
    return core_.add_opening_ridge(to_std(id), x, y, z, radius);
}

bool EverwardSim::add_opening_outcrop(const String& id, double x, double y, double z, double radius,
                                      double remaining_kg) {
    return core_.add_opening_outcrop(to_std(id), x, y, z, radius, remaining_kg);
}
Dictionary EverwardSim::get_outcrop(const String& id) const {
    const auto o = core_.outcrop_info(to_std(id));
    Dictionary d;
    if (!o.exists) return d;
    d["remaining_kg"] = o.remaining_kg;
    d["extracted_kg"] = o.extracted_kg;
    d["cuts"] = o.cuts;
    d["chip_kg"] = everward::binding::SimCore::kOutcropChipKg;
    d["cut_energy_j"] = everward::binding::SimCore::kOutcropCutJ;
    d["cut_seconds"] = core_.arm_job_seconds(everward::binding::SimCore::kOutcropCutTicks);
    d["loose_chip"] = String::utf8(o.loose_chip.c_str());
    d["next_chip"] = String::utf8(o.next_chip.c_str());
    d["next_lot"] = String::utf8(o.next_lot.c_str());
    d["cutting"] = o.cutting;
    d["cut_remaining_s"] = o.cut_remaining_s;
    d["tool_gap_m"] = o.tool_gap_m;
    d["drilling"] = o.drilling;
    d["drilled_kg"] = o.drilled_kg;
    d["bulk_stock_kg"] = o.bulk_stock_kg;
    d["drill_pass_kg"] = everward::binding::SimCore::kDrillPassKg;
    d["drill_energy_j"] = core_.drill_pass_j(core_.fitted_drill_bit());
    d["drill_seconds"] = core_.arm_job_seconds(core_.drill_pass_ticks(core_.fitted_drill_bit()));
    return d;
}
String EverwardSim::get_outcrop_cut_blocker(int64_t arm, const String& id, double px, double py, double pz) const {
    return String::utf8(core_.outcrop_cut_blocker(static_cast<int>(arm), to_std(id), {px, py, pz}).c_str());
}
bool EverwardSim::start_outcrop_cut(int64_t arm, const String& id, double px, double py, double pz) {
    return core_.start_outcrop_cut(static_cast<int>(arm), to_std(id), {px, py, pz});
}
bool EverwardSim::cancel_outcrop_cut() { return core_.cancel_outcrop_cut(); }
String EverwardSim::get_last_outcrop_result() const { return String::utf8(core_.last_outcrop_result().c_str()); }
bool EverwardSim::return_specimen(const String& id, double x, double y, double z, double radius, const String& lot, double mass) {
    return core_.return_specimen(to_std(id), x, y, z, radius, to_std(lot), mass);
}
int64_t EverwardSim::get_piece_stamp() const { return static_cast<int64_t>(core_.piece_stamp()); }
int EverwardSim::get_specimen_pieces(const String& id) const { return core_.specimen_pieces(to_std(id)); }
bool EverwardSim::grow_opening_outcrop(const String& id, double total_kg) {
    return core_.grow_opening_outcrop(to_std(id), total_kg);
}
bool EverwardSim::reclaim_drill_bit() { return core_.reclaim_drill_bit(); }
String EverwardSim::get_fitted_drill_bit() const { return String::utf8(core_.fitted_drill_bit().c_str()); }
String EverwardSim::get_drill_bit_blocker(const String& lot) const {
    return String::utf8(core_.drill_bit_blocker(to_std(lot)).c_str());
}
bool EverwardSim::start_drill_bit(const String& lot) { return core_.start_drill_bit(to_std(lot)); }
String EverwardSim::get_drill_blocker(int64_t arm, const String& id) const {
    return String::utf8(core_.drill_blocker(static_cast<int>(arm), to_std(id)).c_str());
}
bool EverwardSim::start_drill_pass(int64_t arm, const String& id) {
    return core_.start_drill_pass(static_cast<int>(arm), to_std(id));
}
Dictionary EverwardSim::get_outcrop_job() const {
    Dictionary d;
    const auto kind = core_.outcrop_job_kind();
    if (kind.empty()) return d;
    d["kind"] = String::utf8(kind.c_str());
    d["remaining_s"] = core_.outcrop_job_remaining_s();
    d["bit_energy_j"] = everward::binding::SimCore::kDrillBitJ;
    return d;
}
bool EverwardSim::set_hand(bool held) { return core_.set_hand(held); }
// The mark a sample leaves on a white tile: "black", "brown", "white", or "" for no such sample.
String EverwardSim::get_streak(const String& lot) const {
    return String(core_.streak(lot.utf8().get_data()).c_str());
}

// The hand on the tool (docs/HAND_ON_THE_DRILL_MK1.md): what the gauge shows, and how the last job went.
Dictionary EverwardSim::get_hand() const {
    const auto& h = core_.hand();
    const auto& l = core_.last_hand();
    Dictionary d;
    d["fits"] = core_.hand_fits();
    d["held"] = h.held;
    d["force"] = h.force;
    d["founder"] = h.founder;
    d["heat"] = h.heat;
    d["bound"] = h.bound();
    d["speed"] = h.speed;
    d["good"] = h.good;
    d["binds"] = h.binds;
    d["touched"] = h.touched;
    d["done"] = core_.outcrop_job_done();
    d["clean_hole"] = h.puff_s > 0.0;
    d["puff_wait"] = h.puff_wait_s;
    d["puffs"] = h.puffs;
    Dictionary last;
    last["n"] = l.n;
    last["kind"] = String::utf8(l.kind.c_str());
    last["kg"] = l.kg;
    last["good"] = l.good;
    last["binds"] = l.binds;
    last["clean"] = l.clean;
    d["last"] = last;
    return d;
}
Dictionary EverwardSim::get_cache(const String& id) const {
    using everward::binding::SimCore;
    const auto c = core_.cache_info(to_std(id));
    Dictionary d;
    if (!c.exists) return d;
    d["capacity_kg"] = c.capacity_kg;
    d["stored_kg"] = c.stored_kg;
    Dictionary stored;
    for (const auto& [k, kg] : c.stored) stored[String::utf8(k.c_str())] = kg;
    d["stored"] = stored;
    d["built_tick"] = static_cast<int64_t>(c.built_tick);
    d["tool_gap_m"] = c.tool_gap_m;
    d["build_kg"] = SimCore::kCacheBuildKg;
    d["takes_load"] = core_.cache_takes_load(to_std(id));
    d["transfer_kg"] = SimCore::kCacheTransferKg;
    d["transfer_energy_j"] = SimCore::kCacheTransferJ;
    d["transfer_seconds"] = core_.arm_job_seconds(SimCore::kCacheTransferTicks);
    return d;
}
String EverwardSim::get_cache_build_blocker(int64_t arm, const String& id, double x, double y, double z, double radius) const {
    return String::utf8(core_.cache_build_blocker(static_cast<int>(arm), to_std(id), {x, y, z}, radius).c_str());
}
bool EverwardSim::start_cache_build(int64_t arm, const String& id, double x, double y, double z, double radius) {
    return core_.start_cache_build(static_cast<int>(arm), to_std(id), {x, y, z}, radius);
}
String EverwardSim::get_cache_transfer_blocker(int64_t arm, const String& id, bool to_cache) const {
    return String::utf8(core_.cache_transfer_blocker(static_cast<int>(arm), to_std(id), to_cache).c_str());
}
bool EverwardSim::start_cache_transfer(int64_t arm, const String& id, bool to_cache) {
    return core_.start_cache_transfer(static_cast<int>(arm), to_std(id), to_cache);
}
Dictionary EverwardSim::get_station(const String& id) const {
    using everward::binding::SimCore;
    const auto c = core_.station_info(to_std(id));
    Dictionary d;
    if (!c.exists) return d;
    d["built_tick"] = static_cast<int64_t>(c.built_tick);
    d["tool_gap_m"] = c.tool_gap_m;
    d["source_outcrop"] = String::utf8(c.source_outcrop.c_str());
    d["portions"] = c.portions;
    d["loose_portion"] = String::utf8(c.loose_portion.c_str());
    d["loose_portion_kg"] = c.loose_portion_kg;
    d["next_portion"] = String::utf8(c.next_portion.c_str());
    d["next_lot"] = String::utf8(c.next_lot.c_str());
    d["cache_rock_kg"] = c.cache_rock_kg;
    Dictionary rocks, rock_kg;
    for (const auto& [rock, n] : c.rock_portions) rocks[String::utf8(rock.c_str())] = n;
    for (const auto& [rock, kg] : c.rock_cache_kg) rock_kg[String::utf8(rock.c_str())] = kg;
    d["rock_portions"] = rocks;
    d["rock_cache_kg"] = rock_kg;
    d["build_kg"] = SimCore::kStationBuildKg;
    d["portion_kg"] = SimCore::kPortionKg;
    d["large_portion_kg"] = SimCore::kLargePortionKg;
    d["portion_energy_j"] = SimCore::kPortionJ;
    d["portion_seconds"] = core_.arm_job_seconds(SimCore::kPortionTicks);
    return d;
}
Dictionary EverwardSim::get_fabricator(const String& id) const {
    using everward::binding::SimCore;
    Dictionary d;
    const auto sid = to_std(id);
    // Always report recipes, proof and upgrades so the panel can explain the
    // next step before the fabricator exists.
    d["exists"] = core_.fabricator_exists(sid);
    d["built_tick"] = static_cast<int64_t>(core_.fabricator_built_tick(sid));
    d["tool_gap_m"] = d["exists"] ? core_.outcrop_tool_gap(sid, 0).value_or(-1.0) : -1.0;
    d["build_kg"] = SimCore::kFabBuildKg;
    d["build_energy_j"] = SimCore::kFabBuildJ;
    d["build_seconds"] = core_.arm_job_seconds(SimCore::kFabBuildTicks);
    Dictionary recipes;
    for (const auto& r : SimCore::kRecipes) {
        Dictionary rd;
        rd["rock_kg"] = r.rock_kg;
        rd["energy_j"] = r.energy_j;
        rd["seconds"] = core_.arm_job_seconds(r.ticks);
        rd["proof"] = String(r.proof);
        recipes[String(r.id)] = rd;
    }
    d["recipes"] = recipes;
    PackedStringArray ups;
    for (const auto& u : core_.upgrades()) ups.push_back(String::utf8(u.c_str()));
    d["upgrades"] = ups;
    d["cache_wall"] = core_.has_upgrade("cache-wall");
    const auto bit = core_.facing_target_bit();
    d["facing_bit"] = String::utf8(bit.c_str());
    d["facing_bit_hard_faced"] = core_.hard_faced(bit);
    d["fitted_bit_hard_faced"] = core_.hard_faced(core_.fitted_drill_bit());
    d["hard_faced_pass_energy_j"] = SimCore::kHardFacedPassJ;
    d["hard_faced_pass_seconds"] = static_cast<double>(SimCore::kHardFacedPassTicks) / everward::simulation::SimulationClock::TicksPerSecond;
    const std::vector<std::string> kRocks{"crash-outcrop-a","crash-outcrop-b","crash-outcrop-c","crash-outcrop-d","crash-outcrop-e","crash-crag-f","crash-crag-g","crash-crag-h","crash-crag-j","crash-crag-k","crash-crag-m","crash-crag-p","crash-crag-u","crash-crag-x","crash-crag-z"};
    Dictionary proven, clear;
    for (const auto& rock : kRocks) clear[String::utf8(rock.c_str())] = core_.rock_proven_clear(rock);
    d["rock_proven_clear"] = clear;
    for (const auto& rock : kRocks)
        proven[String::utf8(rock.c_str())] = core_.rock_proven_hard(rock);
    d["rock_proven_hard"] = proven;
    Dictionary insulating;
    for (const auto& rock : kRocks)
        insulating[String::utf8(rock.c_str())] = core_.rock_proven_insulator(rock);
    d["rock_proven_insulator"] = insulating;
    d["insulated_lead"] = core_.has_upgrade("insulated-lead");
    d["insulated_charge_w"] = SimCore::kInsulatedChargeW;
    d["wide_tray"] = core_.has_upgrade("wide-tray");
    d["track_rollers"] = core_.has_upgrade(everward::simulation::track_rollers_upgrade);
    d["wide_tray_kg"] = SimCore::kWideTrayKg;
    d["scan_mirror"] = core_.has_upgrade("scan-mirror");
    d["fine_scan"] = core_.has_upgrade("fine-scan");
    d["strong_press"] = core_.has_upgrade("strong-press");
    d["reaction_cell"] = core_.has_upgrade("reaction-cell");
    d["sample_changer"] = core_.has_upgrade(everward::simulation::sample_changer_upgrade);
    d["recycler"] = core_.has_upgrade(everward::simulation::recycler_upgrade);
    d["starboard_arm"] = core_.starboard_arm_repaired();
    d["arm_job_time_factor"] = core_.arm_job_seconds(1000000);
    return d;
}
// Laboratory Mk I: its program, what is left to do and what it says. Empty until it is built.
Dictionary EverwardSim::get_laboratory() const {
    using namespace everward::simulation;
    Dictionary d;
    if (!core_.has_upgrade(sample_changer_upgrade)) return d;
    const auto& p = core_.laboratory();
    Array tests, samples;
    for (const char* id : lab_tests) {
        Dictionary t;
        t["id"] = id;
        t["on"] = p.wants(id);
        t["due"] = static_cast<int64_t>(core_.lab_due_count(id));
        t["possible"] = core_.lab_possible(id);
        tests.push_back(t);
    }
    for (const auto& [lot, r] : core_.specimen_receipts()) {
        if (!core_.lab_whole(r)) continue;
        Dictionary s;
        s["lot"] = String::utf8(lot.c_str());
        s["kept"] = p.keeps(lot);
        samples.push_back(s);
    }
    Array rocks;
    for (const auto& id : core_.lab_rocks()) {
        const auto r = core_.lab_rock(id);
        Dictionary k;
        k["rock"] = String::utf8(id.c_str());
        k["stock_kg"] = core_.cache_rock_kg(id);
        k["done"] = r.done;
        k["left"] = r.left;
        k["needs_sample"] = r.needs_sample;
        k["fetching"] = core_.lab_wants_fetched(id);
        k["hard"] = r.hard;
        k["broke"] = r.broke;
        k["resistance_ohm"] = r.resistance_ohm;
        rocks.push_back(k);
    }
    d["tests"] = tests;
    d["samples"] = samples;
    d["rocks"] = rocks;
    d["cut"] = p.cut;
    d["fetch"] = p.fetch;
    d["project"] = p.project;
    Array jobs;
    for (const auto& job : p.jobs) {
        Dictionary j;
        j["lot"] = String::utf8(job.lot.c_str());
        j["test"] = String::utf8(job.test.c_str());
        jobs.push_back(j);
    }
    PackedStringArray spare;
    for (const auto& lot : p.spare) spare.push_back(String::utf8(lot.c_str()));
    d["jobs"] = jobs;
    d["spare"] = spare;
    d["working"] = p.working;
    d["reports"] = p.reports;
    d["busy"] = p.working && p.last_tick > 0 && core_.tick() < p.last_tick + 2 * lab_change_ticks;
    d["status"] = String::utf8(core_.laboratory_status().c_str());
    return d;
}
bool EverwardSim::set_lab_test(const String& id, bool on) { return core_.set_lab_test(to_std(id), on); }
bool EverwardSim::set_lab_kept(const String& lot, bool keep) { return core_.set_lab_kept(to_std(lot), keep); }
bool EverwardSim::set_lab_cut(bool on) { return core_.set_lab_cut(on); }
bool EverwardSim::set_lab_fetch(bool on) { return core_.set_lab_fetch(on); }
bool EverwardSim::set_lab_project(bool on) { return core_.set_lab_project(on); }
// Each job is a Dictionary with "lot" and "test".
bool EverwardSim::set_lab_needs(const Array& jobs, const PackedStringArray& spare) {
    std::vector<everward::simulation::LabJob> list;
    for (int64_t i = 0; i < jobs.size(); ++i) {
        const Dictionary j = jobs[i];
        list.push_back({to_std(j.get("lot", "")), to_std(j.get("test", ""))});
    }
    std::vector<std::string> lots;
    for (int64_t i = 0; i < spare.size(); ++i) lots.push_back(to_std(spare[i]));
    return core_.set_lab_needs(list, lots);
}
bool EverwardSim::set_laboratory_working(bool on) { return core_.set_laboratory_working(on); }
void EverwardSim::set_laboratory_clear(bool clear) { core_.set_laboratory_clear(clear); }

// Recycler Mk I: its orders, what it could take and what came of it. Empty until it is built.
Dictionary EverwardSim::get_recycler() const {
    using namespace everward::simulation;
    Dictionary d;
    if (!core_.has_upgrade(recycler_upgrade)) return d;
    const auto& r = core_.recycler();
    Array items;
    for (const auto& i : core_.recycle_items()) {
        Dictionary e;
        e["lot"] = String::utf8(i.lot.c_str());
        e["from"] = String::utf8(recycle_root(i.lot).c_str());
        e["kind"] = String::utf8(i.kind.c_str());
        e["kg"] = i.kg;
        e["waste"] = i.waste;
        e["queued"] = i.queued;
        e["energy_j"] = recycler_need_j(i.kg);
        items.push_back(e);
        if (i.lot == r.lot) d["share"] = r.done_j / recycler_need_j(i.kg);
    }
    d["items"] = items;
    d["automatic"] = r.automatic;
    d["queued"] = static_cast<int64_t>(r.queue.size());
    d["lot"] = String::utf8(r.lot.c_str());
    d["status"] = String::utf8(core_.recycler_status().c_str());
    d["taken"] = static_cast<int64_t>(r.taken.size());
    d["taken_kg"] = r.taken_kg();
    d["reclaimed_kg"] = core_.reclaimed_kg();
    d["yield"] = recycler_yield;
    d["power_w"] = recycler_power_w;
    return d;
}
bool EverwardSim::set_recycler_automatic(bool on) { return core_.set_recycler_automatic(on); }
bool EverwardSim::order_recycling(const String& lot, bool on) { return core_.order_recycling(to_std(lot), on); }

// Teach and Send Mk I: rock -> the proofs known of it, both ways across the binding. What is not
// a list of words becomes a proof that no world bears out, and native refuses the lesson.
static Dictionary proofs_out(const everward::simulation::RockProofs& proofs) {
    Dictionary out;
    for (const auto& [rock, known] : proofs) {
        PackedStringArray list;
        for (const auto& p : known) list.push_back(String::utf8(p.c_str()));
        out[String::utf8(rock.c_str())] = list;
    }
    return out;
}
static everward::simulation::RockProofs proofs_in(const Dictionary& rocks) {
    everward::simulation::RockProofs out;
    const Array names = rocks.keys();
    for (int64_t i = 0; i < names.size() && i <= static_cast<int64_t>(everward::simulation::neighbour_most_rocks); ++i) {
        auto& known = out[to_std(String(names[i]))];
        const Variant v = rocks[names[i]];
        if (v.get_type() != Variant::ARRAY && v.get_type() != Variant::PACKED_STRING_ARRAY) continue;
        const Array list = v;
        for (int64_t k = 0; k < list.size() && k < 4; ++k) known.insert(to_std(String(list[k])));
    }
    return out;
}
Dictionary EverwardSim::get_neighbour() const {
    const auto& n = core_.neighbour();
    Dictionary d, received;
    PackedStringArray taught;
    for (const auto& id : n.taught) taught.push_back(String::utf8(id.c_str()));
    for (const auto& [key, kg] : n.received_kg) received[String::utf8(key.c_str())] = kg;
    Array outbox;
    for (const auto& p : n.outbox) {
        Dictionary e;
        e["id"] = String::utf8(p.id.c_str());
        e["to"] = String::utf8(p.to.c_str());
        e["key"] = String::utf8(p.key.c_str());
        e["kg"] = p.kg;
        e["refused"] = p.refused;
        e["told"] = p.told;
        outbox.push_back(e);
    }
    d["taught"] = taught;
    d["proofs"] = proofs_out(n.proofs);
    d["received_kg"] = received;
    d["outbox"] = outbox;
    d["lent_s"] = n.lent_s;
    return d;
}
Dictionary EverwardSim::get_lessons() const {
    Dictionary d;
    for (const char* id : everward::simulation::lesson_recipes) {
        const auto rocks = core_.lesson(id);
        if (!rocks.empty()) d[id] = proofs_out(rocks);
    }
    return d;
}
PackedStringArray EverwardSim::get_known_recipes() const {
    PackedStringArray out;
    for (const char* id : everward::simulation::lesson_recipes) if (core_.recipe_known(id)) out.push_back(id);
    return out;
}
String EverwardSim::get_learn_blocker(const String& what, const Dictionary& rocks) const {
    return String::utf8(core_.learn_blocker(to_std(what), proofs_in(rocks)).c_str());
}
bool EverwardSim::learn(const String& what, const Dictionary& rocks) { return core_.learn(to_std(what), proofs_in(rocks)); }
Dictionary EverwardSim::get_parcel_stock() const {
    Dictionary d;
    for (const auto& [key, kg] : core_.parcel_stock()) d[String::utf8(key.c_str())] = kg;
    return d;
}
String EverwardSim::get_send_blocker(const String& key, double kg) const { return String::utf8(core_.send_blocker(to_std(key), kg).c_str()); }
bool EverwardSim::send_parcel(const String& id, const String& to, const String& key, double kg) {
    return core_.send_parcel(to_std(id), to_std(to), to_std(key), kg);
}
String EverwardSim::get_receive_blocker(const String& id, const String& key, double kg) const {
    return String::utf8(core_.receive_blocker(to_std(id), to_std(key), kg).c_str());
}
bool EverwardSim::receive_parcel(const String& id, const String& key, double kg) { return core_.receive_parcel(to_std(id), to_std(key), kg); }
bool EverwardSim::settle_parcel(const String& id, bool taken) { return core_.settle_parcel(to_std(id), taken); }
void EverwardSim::set_company(bool near, double study_pace) { core_.set_company(near, study_pace); }
bool EverwardSim::puff_hand() { return core_.puff_hand(); }
bool EverwardSim::tell_parcel(const String& id) { return core_.tell_parcel(to_std(id)); }
bool EverwardSim::take_back_parcel(const String& id) { return core_.take_back_parcel(to_std(id)); }

String EverwardSim::get_fabricator_build_blocker(int64_t arm, const String& id, double x, double y, double z, double radius) const {
    return String::utf8(core_.fabricator_build_blocker(static_cast<int>(arm), to_std(id), {x, y, z}, radius).c_str());
}
bool EverwardSim::start_fabricator_build(int64_t arm, const String& id, double x, double y, double z, double radius) {
    return core_.start_fabricator_build(static_cast<int>(arm), to_std(id), {x, y, z}, radius);
}
String EverwardSim::get_fabricate_blocker(int64_t arm, const String& id, const String& recipe, const String& rock) const {
    return String::utf8(core_.fabricate_blocker(static_cast<int>(arm), to_std(id), to_std(recipe), to_std(rock)).c_str());
}
bool EverwardSim::start_fabricate(int64_t arm, const String& id, const String& recipe, const String& rock) {
    return core_.start_fabricate(static_cast<int>(arm), to_std(id), to_std(recipe), to_std(rock));
}
String EverwardSim::get_station_build_blocker(int64_t arm, const String& id, double x, double y, double z, double radius) const {
    return String::utf8(core_.station_build_blocker(static_cast<int>(arm), to_std(id), {x, y, z}, radius).c_str());
}
bool EverwardSim::start_station_build(int64_t arm, const String& id, double x, double y, double z, double radius) {
    return core_.start_station_build(static_cast<int>(arm), to_std(id), {x, y, z}, radius);
}
String EverwardSim::get_portion_blocker(int64_t arm, const String& id, double x, double y, double z, const String& rock, bool large) const {
    return String::utf8(core_.portion_blocker(static_cast<int>(arm), to_std(id), {x, y, z}, to_std(rock), large).c_str());
}
bool EverwardSim::start_portion(int64_t arm, const String& id, double x, double y, double z, const String& rock, bool large) {
    return core_.start_portion(static_cast<int>(arm), to_std(id), {x, y, z}, to_std(rock), large);
}
namespace {
bool bot_route(const PackedFloat64Array& r, everward::simulation::Vector3d out[3]) {
    if (r.size() != 9) return false;
    for (int i = 0; i < 3; ++i) out[i] = {r[3 * i], r[3 * i + 1], r[3 * i + 2]};
    return true;
}
}
Dictionary EverwardSim::get_bot(const String& id) const {
    using everward::binding::SimCore;
    const auto info = core_.bot_info(to_std(id));
    Dictionary d;
    if (!info.exists) return d;
    const auto& b = info.bot;
    d["kind"] = String::utf8(b.kind.c_str());
    d["state"] = String::utf8(b.state.c_str());
    d["working"] = b.working;
    d["battery_j"] = b.battery_j;
    d["battery_capacity_j"] = SimCore::kBotBatteryJ;
    d["cargo_kg"] = b.cargo_kg;
    d["cargo_capacity_kg"] = core_.bot_cargo_kg(b);
    d["job_remaining_s"] = static_cast<double>(b.job_ticks_left) / everward::simulation::SimulationClock::TicksPerSecond;
    d["status"] = String::utf8(b.status.c_str());
    d["drill_bit_lot"] = String::utf8(b.drill_bit_lot.c_str());
    d["outcrop_id"] = String::utf8(b.outcrop_id.c_str());
    d["next_rock"] = String::utf8(b.next_rock.c_str());
    d["haul_m"] = SimCore::bot_haul_m(b);
    PackedVector2Array road;   // from its dock past the cache to its rock, for the Map
    for (const auto& p : core_.bot_road(b)) road.push_back(Vector2(static_cast<real_t>(p.x), static_cast<real_t>(p.y)));
    d["road"] = road;
    d["cache_id"] = String::utf8(b.cache_id.c_str());
    d["built_tick"] = static_cast<int64_t>(b.built_tick);
    PackedFloat64Array pos;
    pos.push_back(info.position.x); pos.push_back(info.position.y); pos.push_back(info.position.z);
    d["position"] = pos;
    const bool scout = b.kind == "surveyor";
    d["build_kg"] = scout ? SimCore::kScoutBuildKg : SimCore::kBotBuildKg;
    if (scout) {
        d["site_found"] = core_.site_found(b);
        d["survey_energy_j"] = SimCore::kSurveyJ;
        d["survey_seconds"] = static_cast<double>(SimCore::kSurveyTicks) / everward::simulation::SimulationClock::TicksPerSecond;
        d["leave_j"] = SimCore::kScoutLeaveJ;
        d["cargo_capacity_kg"] = SimCore::kSurveyCoreKgNative;
    }
    d["charge_w"] = core_.bot_charge_w();
    d["speed_mps"] = core_.bot_speed_mps();
    return d;
}
String EverwardSim::get_bot_build_blocker(int64_t arm, const String& id, const String& station, const PackedFloat64Array& route) const {
    everward::simulation::Vector3d p[3];
    if (!bot_route(route, p)) return "Invalid route";
    return String::utf8(core_.bot_build_blocker(static_cast<int>(arm), to_std(id), to_std(station), p[0], p[1], p[2]).c_str());
}
bool EverwardSim::start_bot_build(int64_t arm, const String& id, const String& station, const PackedFloat64Array& route) {
    everward::simulation::Vector3d p[3];
    return bot_route(route, p) && core_.start_bot_build(static_cast<int>(arm), to_std(id), to_std(station), p[0], p[1], p[2]);
}
String EverwardSim::get_scout_build_blocker(int64_t arm, const String& id, const String& station, const PackedFloat64Array& route,
                                            const String& site_id, const PackedFloat64Array& site) const {
    everward::simulation::Vector3d p[3];
    if (!bot_route(route, p)) return "Invalid route";
    if (site.size() != 4) return "Invalid survey site";
    return String::utf8(core_.scout_build_blocker(static_cast<int>(arm), to_std(id), to_std(station), p[0], p[1], p[2],
                                                  to_std(site_id), {site[0], site[1], site[2]}, site[3]).c_str());
}
bool EverwardSim::start_scout_build(int64_t arm, const String& id, const String& station, const PackedFloat64Array& route,
                                    const String& site_id, const PackedFloat64Array& site) {
    everward::simulation::Vector3d p[3];
    return bot_route(route, p) && site.size() == 4 &&
           core_.start_scout_build(static_cast<int>(arm), to_std(id), to_std(station), p[0], p[1], p[2],
                                   to_std(site_id), {site[0], site[1], site[2]}, site[3]);
}
String EverwardSim::get_bot_target_blocker(const String& id, const String& outcrop, const PackedFloat64Array& stop) const {
    if (stop.size() != 3) return "Invalid outcrop stop";
    return String::utf8(core_.bot_target_blocker(to_std(id), to_std(outcrop), {stop[0], stop[1], stop[2]}).c_str());
}
bool EverwardSim::set_bot_target(const String& id, const String& outcrop, const PackedFloat64Array& stop) {
    return stop.size() == 3 && core_.set_bot_target(to_std(id), to_std(outcrop), {stop[0], stop[1], stop[2]});
}
String EverwardSim::get_send_miner_blocker(const String& id, const String& rock) const {
    return String::utf8(core_.send_miner_blocker(to_std(id), to_std(rock)).c_str());
}
bool EverwardSim::send_miner(const String& id, const String& rock) { return core_.send_miner(to_std(id), to_std(rock)); }
String EverwardSim::get_scout_site_blocker(const String& id, const String& site_id, const PackedFloat64Array& site,
                                           const PackedFloat64Array& stop) const {
    if (site.size() != 4 || stop.size() != 3) return "Invalid survey site";
    return String::utf8(core_.scout_site_blocker(to_std(id), to_std(site_id), {site[0], site[1], site[2]}, site[3],
                                                 {stop[0], stop[1], stop[2]}).c_str());
}
bool EverwardSim::set_scout_site(const String& id, const String& site_id, const PackedFloat64Array& site,
                                 const PackedFloat64Array& stop) {
    return site.size() == 4 && stop.size() == 3 &&
        core_.set_scout_site(to_std(id), to_std(site_id), {site[0], site[1], site[2]}, site[3], {stop[0], stop[1], stop[2]});
}
bool EverwardSim::set_bot_working(const String& id, bool working) { return core_.set_bot_working(to_std(id), working); }

void EverwardSim::enable_fix_it(bool seed_damaged_awakening) { core_.enable_fix_it(seed_damaged_awakening); }
Dictionary EverwardSim::get_fix_it_status() const {
    const auto f = core_.fix_it_info();
    Dictionary d;
    d["enabled"] = f.enabled;
    d["state"] = String::utf8(f.state.c_str());
    d["stage"] = String::utf8(f.stage.c_str());
    d["subsystem"] = String::utf8(f.subsystem.c_str());
    d["reason"] = String::utf8(f.reason.c_str());
    d["progress"] = f.progress;
    d["material_required_kg"] = f.material_required_kg;
    d["material_consumed_kg"] = f.material_consumed_kg;
    d["last_completed_material_consumed_kg"] = f.last_completed_material_consumed_kg;
    d["total_material_consumed_kg"] = f.total_material_consumed_kg;
    d["energy_required_j"] = f.energy_required_j;
    d["energy_consumed_j"] = f.energy_consumed_j;
    d["target_integrity"] = f.target_integrity;
    d["last_event"] = String::utf8(f.last_event.c_str());
    return d;
}
// The arrays, for the visual adapter to follow.
//
// AXIS CONTRACT, so the renderer and the solver cannot silently disagree:
//   * gimbal_rad turns about the SIMULATION +X axis, which is the probe's long axis.
//   * The sign is right-handed about +X, y toward z.
//   * tilt_rad turns about the array's lateral axis and is applied BEFORE the gimbal.
//   * At both angles zero the arrays rest TOP AND BOTTOM, per sheet DSRP-01 item 6.
//   * Simulation +X is the game's -Z, which is recorded in types.hpp.
// The adapter owns the frame conversion; this method reports simulation angles unconverted, so there is
// exactly one place where the mapping lives and one place to fix if it is ever wrong.
Dictionary EverwardSim::get_solar_state() const {
    const auto s = core_.solar_readout();
    Dictionary d;
    Dictionary dorsal;
    dorsal["gimbal_rad"] = s.dorsal_gimbal_rad;
    dorsal["tilt_rad"] = s.dorsal_tilt_rad;
    dorsal["tracking"] = s.dorsal_tracking;
    dorsal["deployed"] = s.dorsal_deployed;
    Dictionary ventral;
    ventral["gimbal_rad"] = s.ventral_gimbal_rad;
    ventral["tilt_rad"] = s.ventral_tilt_rad;
    ventral["tracking"] = s.ventral_tracking;
    ventral["deployed"] = s.ventral_deployed;
    d["dorsal"] = dorsal;
    d["ventral"] = ventral;
    d["generation_w"] = s.generation_w;
    d["axis"] = "gimbal about simulation +X, right-handed, y toward z; sim +X is godot -Z";
    return d;
}

void EverwardSim::fit_mark1_solar_arrays() { core_.fit_mark1_solar_arrays(); }

void EverwardSim::set_solar_star(Vector3 direction, double irradiance_w_per_m2, double occlusion) {
    core_.set_solar_star(
        everward::simulation::Vector3d{static_cast<double>(direction.x), static_cast<double>(direction.y),
                 static_cast<double>(direction.z)},
        irradiance_w_per_m2, occlusion);
}

Dictionary EverwardSim::get_integrity() const {
    const auto i = core_.integrity();
    Dictionary d;
    d["sensors"] = i.sensors;
    d["propulsion"] = i.propulsion;
    d["computation"] = i.computation;
    d["thermal"] = i.thermal;
    return d;
}
double EverwardSim::get_stored_energy_j() const { return core_.stored_energy_j(); }
PackedStringArray EverwardSim::drain_fix_it_events() {
    PackedStringArray out;
    for (const auto& line : core_.drain_fix_it_events()) out.push_back(String::utf8(line.c_str()));
    return out;
}

bool EverwardSim::set_sphere_body_velocity(const String& id, double x, double y, double z) {
    return core_.set_sphere_body_velocity(id.utf8().get_data(), x, y, z);
}
// Flat [x, y, z, radius] per hull sample, simulation frame.
PackedFloat64Array EverwardSim::get_hull_samples() const {
    PackedFloat64Array out;
    for (const auto& s : core_.hull_samples()) {
        out.push_back(s.center.x);
        out.push_back(s.center.y);
        out.push_back(s.center.z);
        out.push_back(s.radius);
    }
    return out;
}
String EverwardSim::get_approach_blocker(double x, double y, double z) const {
    return String::utf8(core_.approach_blocker(x, y, z).c_str());
}
PackedFloat64Array EverwardSim::get_body_center(const String& id) const {
    PackedFloat64Array out;
    if (const auto c = core_.body_center(id.utf8().get_data())) {
        out.push_back(c->x);
        out.push_back(c->y);
        out.push_back(c->z);
    }
    return out;
}
String EverwardSim::get_last_scan_refusal() const { return String::utf8(core_.last_scan_refusal().c_str()); }
bool EverwardSim::allocate_power(int64_t subsystem, double watts) {
    return core_.allocate_power(static_cast<int>(subsystem), watts);
}
PackedFloat64Array EverwardSim::get_power_allocations() const {
    PackedFloat64Array out;
    for (double w : core_.power_allocations()) out.push_back(w);
    return out;
}
bool EverwardSim::install_basic_survival_policy() { return core_.install_basic_survival_policy(); }
bool EverwardSim::clear_policy() { return core_.clear_policy(); }
Dictionary EverwardSim::get_policy_status() const {
    const auto s = core_.policy_status();
    Dictionary d;
    d["installed"] = s.installed;
    d["enabled"] = s.enabled;
    d["executor_available"] = s.executor_available;
    d["policy_id"] = String::utf8(s.policy_id.c_str());
    d["rule_count"] = static_cast<int64_t>(s.rule_count);
    return d;
}
Dictionary EverwardSim::get_scan_power_guidance() const {
    const auto g = core_.scan_power_guidance();
    Dictionary d;
    const char* state = g.state == everward::simulation::SensorPowerState::Ready ? "ready"
        : g.state == everward::simulation::SensorPowerState::BelowFloorPolicyInstalled ? "below_floor_policy"
                                                                                      : "below_floor_manual";
    d["state"] = String(state);
    d["message"] = String::utf8(g.message.c_str());
    d["compact"] = String::utf8(g.compact_message.c_str());
    return d;
}

// #378 G11: the HUD selection rule from first_loop_controls.hpp, so the Godot panel uses the simulation's own rule.
int64_t EverwardSim::bounded_selection(int64_t index, int64_t delta, int64_t count) const {
    const auto clamp_int = [](int64_t v) {
        return static_cast<int>(std::clamp<int64_t>(v, std::numeric_limits<int>::min(), std::numeric_limits<int>::max()));
    };
    return everward::simulation::bounded_selection(clamp_int(index), clamp_int(delta), clamp_int(count));
}

bool EverwardSim::setup_bootstrap_deposit(double remaining_kg) { return core_.setup_bootstrap_deposit(remaining_kg); }

Dictionary EverwardSim::mine_once() {
    const auto r = core_.mine_once();
    Dictionary d;
    d["accepted"] = r.accepted;
    d["extracted_kg"] = r.extracted_kg;
    d["remaining_kg"] = r.remaining_kg;
    d["material_id"] = String::utf8(r.material_id.c_str());
    d["reason"] = String::utf8(r.reason.c_str());
    return d;
}

double EverwardSim::get_inventory_kg(const String& material) const {
    return core_.inventory_kg(std::string(material.utf8().get_data()));
}
double EverwardSim::get_extracted_kg() const { return core_.extracted_kg(); }
double EverwardSim::get_deposit_remaining_kg() const { return core_.deposit_remaining_kg(); }
double EverwardSim::get_storage_used_kg() const { return core_.storage_used_kg(); }
double EverwardSim::get_storage_capacity_kg() const { return core_.storage_capacity_kg(); }
bool EverwardSim::has_deposit() const { return core_.has_deposit(); }
String EverwardSim::save_json() const { return String::utf8(core_.save_json().c_str()); }
bool EverwardSim::load_json(const String& json) {
    if (!core_.load_json(std::string(json.utf8().get_data()))) return false;
    feedback_ = {};
    return true;
}
String EverwardSim::save_research_checkpoint() const { return String::utf8(core_.save_research_checkpoint().c_str()); }
bool EverwardSim::load_research_checkpoint(const String& json) { return core_.load_research_checkpoint(std::string(json.utf8().get_data())); }

// ------------------------------------------------------------------------- configurable key mapping
bool EverwardSim::input_load(const String& json_text) { return core_.input_load(to_std(json_text)); }

String EverwardSim::input_dump() const { return String(core_.input_dump().c_str()); }

String EverwardSim::input_resolve(const String& context_id, const String& device_id,
                                  const String& identifier) const {
    return String(core_.input_resolve(to_std(context_id), to_std(device_id), to_std(identifier)).c_str());
}

PackedStringArray EverwardSim::input_bindings_for(const String& action_id) const {
    PackedStringArray out;
    for (const auto& entry : core_.input_bindings_for(to_std(action_id))) {
        out.push_back(String(entry.c_str()));
    }
    return out;
}

Dictionary EverwardSim::input_rebind(const String& action_id, int64_t slot, const String& device_id,
                                     const String& identifier) {
    const auto outcome = core_.input_rebind(to_std(action_id), static_cast<int>(slot), to_std(device_id),
                                            to_std(identifier));
    Dictionary d;
    d["result"] = String(outcome.first.c_str());
    d["conflicts_with"] = String(outcome.second.c_str());
    return d;
}

String EverwardSim::input_clear(const String& action_id, int64_t slot) {
    return String(core_.input_clear(to_std(action_id), static_cast<int>(slot)).c_str());
}

Array EverwardSim::input_catalog() const {
    Array out;
    for (const auto& row : core_.input_catalog()) {
        Dictionary d;
        d["action"] = String(row[0].c_str());
        d["context"] = String(row[1].c_str());
        d["description"] = String(row[2].c_str());
        d["essential"] = row[3] == "essential";
        out.push_back(d);
    }
    return out;
}

// Flight Recovery Mk I slice 5A: baking drilled rock for propellant.
Dictionary EverwardSim::get_bulk_degas(const String& outcrop) const {
    namespace sim=everward::simulation;
    const auto id=to_std(outcrop);
    Dictionary d;
    const auto f=core_.outcrop_measured_gas_fraction(id);
    d["outcrop"]=outcrop;
    d["measured"]=f.has_value();
    d["gas_fraction"]=f.value_or(0.0);
    d["worthwhile"]=f && *f>=sim::propellant_min_fraction;
    d["batch_kg"]=sim::bulk_degas_batch_kg_v1(id);
    d["batch_gas_kg"]=f?sim::bulk_degas_gas_kg_v1(id,sim::bulk_degas_batch_kg_v1(id)):0.0;
    d["batch_energy_j"]=sim::bulk_degas_energy_j_v1(id,sim::bulk_degas_batch_kg_v1(id));
    d["batch_seconds"]=sim::bulk_degas_seconds_v1(id,sim::bulk_degas_batch_kg_v1(id));
    d["reserve_j"]=core_.bulk_degas_reserve_j(id);
    d["rock_in_storage_kg"]=core_.inventory_kg("bulk:"+id);
    d["degassed_kg"]=core_.inventory_kg(sim::degassed_rock_lot(id));
    int batches=0; double baked=0.0, gas=0.0;
    for (const auto& b:core_.bulk_degas_batches()) if (b.outcrop_id==id) { ++batches; baked+=b.rock_kg; gas+=b.gas_kg; }
    d["batches"]=batches;
    d["baked_kg"]=baked;
    d["gas_made_kg"]=gas;
    d["propellant_kg"]=core_.inventory_kg(sim::propellant_lot);
    const auto& job=core_.bulk_degas_job();
    d["baking"]=job.has_value() && job->outcrop==id;
    d["progress"]=job && job->target_j>0?job->input_j/job->target_j:0.0;
    d["last_result"]=String::utf8(core_.last_bulk_degas_result().c_str());
    d["blocker"]=String::utf8(core_.bulk_degas_blocker(id).c_str());
    return d;
}
String EverwardSim::get_bulk_degas_blocker(const String& outcrop) const {
    return String::utf8(core_.bulk_degas_blocker(to_std(outcrop)).c_str());
}
bool EverwardSim::start_bulk_degas(const String& outcrop) { return core_.start_bulk_degas(to_std(outcrop)); }
bool EverwardSim::stop_bulk_degas() { return core_.stop_bulk_degas(); }
// Flight Recovery Mk I slice 5B: the guided hop.
bool EverwardSim::start_departure() { return core_.start_departure(); }
// Free flight Mk I (docs/FREE_FLIGHT_MK1.md). Vectors are x forward, y left, z up; turns are roll, pitch, yaw.
bool EverwardSim::fly(const Vector3& push,const Vector3& turn,bool brake) {
    if (!core_.free_flight()) return false;
    everward::simulation::FlightCommand c;
    c.push={push.x,push.y,push.z}; c.turn={turn.x,turn.y,turn.z}; c.brake=brake;
    core_.set_flight_command(c);
    return true;
}
bool EverwardSim::set_flight_scheme(const String& id) { return core_.set_flight_scheme(id.utf8().get_data()); }
bool EverwardSim::start_docking() { return core_.start_docking(); }
bool EverwardSim::undock() { return core_.undock(); }
bool EverwardSim::call_tow() { return core_.call_tow(); }
bool EverwardSim::send_hauler(const String& cargo, bool keep_going) { return core_.send_hauler(cargo.utf8().get_data(), keep_going); }
void EverwardSim::recall_hauler() { core_.recall_hauler(); }
bool EverwardSim::order_dock(bool on) { return core_.order_dock(on); }
// Empty until the rock is found. Directions and places are in flight axes.
Dictionary EverwardSim::get_dock() const {
    using namespace everward::simulation;
    Dictionary d;
    if (!core_.ship() || !core_.rock_found()) return d;
    const auto& k = core_.dock(); const auto f = dock_frame();
    const auto three = [](const std::array<double, 3>& v) { return Vector3(v[0], v[1], v[2]); };
    d["working"] = k.working; d["builder"] = k.builder(); d["done"] = k.done(); d["pieces"] = k.pieces; d["pieces_all"] = dock_pieces;
    d["print_share"] = k.print_s / builder_print_s; d["piece_s"] = k.piece_s; d["way_s"] = dock_way_s; d["weld_s"] = dock_weld_s;
    d["standing"] = dock_standing(k); d["iron_kg"] = core_.iron_kg(); d["builder_iron_kg"] = builder_iron_kg; d["piece_kg"] = dock_piece_kg;
    d["store_gas_kg"] = k.gas_kg; d["store_iron_kg"] = k.iron_kg; d["store_gas_max_kg"] = k.gas_room_kg(); d["store_iron_max_kg"] = k.iron_room_kg();
    d["beside"] = core_.beside_rock(); d["blocker"] = String::utf8(core_.dock_build_blocker().c_str());
    d["base_m"] = three(f.base); d["up"] = three(f.up); d["out"] = three(f.out); d["side"] = three(f.side);
    d["ring_up_m"] = dock_ring_up_m; d["ring_m"] = dock_ring_m;
    return d;
}
bool EverwardSim::make_at_dock(const String& what) { return core_.make_at_dock(what.utf8().get_data()); }
bool EverwardSim::order_digging(const String& what) { return core_.order_digging(what.utf8().get_data()); }
bool EverwardSim::drive_digger(int which) { return core_.drive_digger(which); }
bool EverwardSim::steer_digger(int forward, int turn) { return core_.steer_digger(forward, turn); }
bool EverwardSim::digger_dig_here() { return core_.digger_dig_here(); }
bool EverwardSim::let_go_digger() { return core_.let_go_digger(); }
// Empty while nobody is at the wheel.
Dictionary EverwardSim::get_digger_drive() const {
    using namespace everward::simulation;
    Dictionary d;
    if (!core_.driven_digger()) return d;
    const auto& h = *core_.driven_digger();
    const auto at = digger_at(core_.works(), h.which);
    const auto* on = dock_seam_at(at);
    const auto lead = seam_lead(at, h.nose, &core_.works(), h.which);
    d["which"] = h.which; d["nose"] = Vector3(h.nose[0], h.nose[1], h.nose[2]); d["forward"] = h.forward; d["stopped"] = String::utf8(h.stopped.c_str());
    d["on"] = on ? (on->ice ? "ice" : "iron") : ""; d["rich"] = seam_rich; d["blocker"] = String::utf8(digger_dig_blocker(core_.works(), h.which).c_str());
    d["lead"] = lead.seam < 0 ? "" : dock_seams[static_cast<std::size_t>(lead.seam)].ice ? "ice" : "iron"; d["lead_m"] = lead.far_m; d["lead_rad"] = lead.turn_rad;
    d["cable_m"] = std::max(0.0, digger_cable_m - rock_apart_m(at, dock_field_way(0.0, 0.0)));
    return d;
}
// What lies round the foot of the dock: seams to dig, and boulders in the way.
Dictionary EverwardSim::get_dock_field() const {
    using namespace everward::simulation;
    Dictionary d; Array seams, boulders;
    const auto three = [](const Way& w) { return Vector3(w[0], w[1], w[2]); };
    for (std::size_t i = 0; i < dock_seams.size(); ++i) { Dictionary q; q["way"] = three(dock_seam_ways()[i]); q["wide_m"] = dock_seams[i].wide_m; q["ice"] = dock_seams[i].ice; seams.push_back(q); }
    for (std::size_t i = 0; i < dock_boulders.size(); ++i) { Dictionary q; q["way"] = three(dock_boulder_ways()[i]); q["size_m"] = dock_boulders[i].size_m; boulders.push_back(q); }
    d["seams"] = seams; d["boulders"] = boulders; d["foot"] = three(dock_field_way(0.0, 0.0)); d["cable_m"] = digger_cable_m;
    return d;
}
bool EverwardSim::order_freight(int which, int body) { return core_.order_freight(which, body); }
bool EverwardSim::design_successor(const String& better, const String& task, const String& name, const String& design) {
    return core_.design_successor(better.utf8().get_data(), task.utf8().get_data(), name.utf8().get_data(), design.utf8().get_data());
}
// Every version there is (ship_designs.hpp), the first of them version 2, and a free name for the next.
Dictionary EverwardSim::get_designs() const {
    using namespace everward::simulation;
    Dictionary d, free;
    const auto& w = core_.works();
    Array all;
    for (std::size_t i = 0; i < w.designs.size(); ++i) {
        Dictionary q;
        q["version"] = design_number(i); q["name"] = String::utf8(w.designs[i].name.c_str());
        q["better"] = String(w.designs[i].better.c_str()); q["from"] = w.designs[i].from;
        all.push_back(q);
    }
    for (const auto b : successor_betters) free[String(std::string(b).c_str())] = String(design_suggestion(w.designs, b).c_str());
    d["all"] = all; d["free"] = free; d["mine"] = core_.version(); d["next"] = design_number(w.designs.size());
    return d;
}
bool EverwardSim::wake_successor() { return core_.wake_successor(); }
bool EverwardSim::release_successor() { return core_.release_successor(); }
String EverwardSim::tell_child(int which, const String& what) { return String(core_.tell_child(which, what.utf8().get_data()).c_str()); }
bool EverwardSim::read_letter(int which) { return core_.read_letter(which); }
// Those that left, and what they wrote (docs/FAR_FAMILY_MK1.md). Empty until the first is gone.
// A place nobody has written about yet is only its number.
Dictionary EverwardSim::get_family() const {
    using namespace everward::simulation;
    static constexpr const char* legs[] = {"way", "look", "fuel", "ask", "build", "make", "send", "rest"};
    static constexpr const char* kinds[] = {"arrived", "closer", "asks", "through", "around", "settles", "dock", "parcel", "made", "rests"};
    Dictionary d;
    const auto& f = core_.works().family;
    if (f.children.empty()) return d;
    Array children, letters, places;
    int unread = 0, heard = 0;
    std::array<bool, far_places.size()> told{}, told_deep{};
    std::vector<bool> known(f.children.size());     // the player has heard that it exists
    for (std::size_t i = 0; i < f.children.size(); ++i) known[i] = f.children[i].parent < 0;
    for (const auto& l : f.letters) {
        Dictionary q;
        q["who"] = l.who; q["kind"] = kinds[static_cast<int>(l.kind)]; q["place"] = l.place; q["other"] = l.other; q["sent_s"] = l.sent_s;
        q["heard"] = l.heard(); q["read"] = l.read; q["picture"] = l.picture; q["shown"] = l.shown(); q["words_share"] = std::min(1.0, l.bits / far_words_bits);
        letters.push_back(q);
        if (!l.heard()) continue;
        ++heard;
        if (!l.read) ++unread;
        told[static_cast<std::size_t>(l.place)] = true;
        if (l.kind == FarNews::closer || l.kind == FarNews::through) told_deep[static_cast<std::size_t>(l.place)] = true;
        if (l.other >= 0) known[static_cast<std::size_t>(l.other)] = true;
    }
    bool moving = false, pictures = false;
    int asking = -1;
    for (std::size_t i = 0; i < f.children.size(); ++i) {
        const auto& c = f.children[i];
        Dictionary q;
        q["name"] = String::utf8(c.name.c_str()); q["better"] = String(c.better.c_str()); q["task"] = String(c.task.c_str()); q["parent"] = c.parent; q["version"] = c.version;
        if (const auto* design = design_of(core_.works().designs, c.version)) q["design"] = String::utf8(design->name.c_str());
        q["at"] = c.at; q["to"] = c.leg == FarLeg::way ? c.to : -1; q["leg"] = legs[static_cast<int>(c.leg)]; q["left_s"] = c.left_s;
        q["dock"] = c.dock; q["scar"] = c.scar; q["known"] = static_cast<bool>(known[i]); q["gas_kg"] = c.gas_kg; q["reach_mps"] = far_reach_mps(c, far_tank_kg);
        children.push_back(q);
        // Whether something new may still come of it by itself.
        if (c.leg != FarLeg::rest && c.leg != FarLeg::send) moving = true;
        if (c.leg == FarLeg::ask && asking < 0
            && std::any_of(f.letters.begin(), f.letters.end(), [&](const auto& l) { return l.kind == FarNews::asks && l.who == static_cast<int>(i) && l.heard(); })) asking = static_cast<int>(i);
    }
    for (const auto& l : f.letters) pictures = pictures || (l.heard() && l.picture && l.shown() < 1.0);
    for (std::size_t p = 0; p < far_places.size(); ++p) {
        const auto& b = far_places[p];
        Dictionary q;
        q["id"] = String(std::string(b.id).c_str()); q["told"] = told[p]; q["deep"] = told_deep[p]; q["step_mps"] = b.step_mps;
        if (told[p]) {
            q["far_km"] = b.far_km; q["ice"] = b.ice; q["iron"] = b.iron; q["heavy"] = b.heavy; q["seen_by"] = f.seen_by[p];
            q["light_s"] = b.far_km / light_kmps; q["rate_bps"] = far_rate_bps(f, static_cast<int>(p)); q["ground"] = far_ground(static_cast<int>(p));
        }
        places.push_back(q);
    }
    d["children"] = children; d["letters"] = letters; d["places"] = places;
    d["clock_s"] = f.clock_s; d["ear"] = f.ear; d["ear_iron_kg"] = ear_iron_kg;
    d["unread"] = unread; d["heard"] = heard; d["coming"] = static_cast<int64_t>(f.letters.size()) - heard; d["moving"] = moving; d["pictures_coming"] = pictures; d["asking"] = asking;
    d["light_told"] = f.light_told(); d["parcels"] = static_cast<int64_t>(f.parcels); d["family_most"] = static_cast<int64_t>(family_most);
    d["got_gas_kg"] = f.got_gas_kg; d["got_iron_kg"] = f.got_iron_kg; d["got_heavy_kg"] = f.got_heavy_kg;
    // What it takes to get to the last place from the one before, for whoever is designed next.
    d["last_step_mps"] = far_places.back().step_mps; d["last_open"] = f.dock_at(far_last - 1);
    return d;
}
bool EverwardSim::move_in() { return core_.move_in(); }
bool EverwardSim::order_legacy(bool digs) { return core_.order_legacy(digs); }
bool EverwardSim::switch_body() { return core_.switch_body(); }
// The body the player is not in, and what the new one is. Empty before that.
Dictionary EverwardSim::get_legacy() const {
    using namespace everward::simulation;
    Dictionary d;
    if (!core_.legacy()) return d;
    const auto& l = *core_.legacy(); const auto& b = core_.works().body;
    const auto three = [](const std::array<double, 3>& v) { return Vector3(v[0], v[1], v[2]); };
    d["name"] = String::utf8(b.name.c_str()); d["better"] = String(b.better.c_str()); d["version"] = b.version;
    d["first"] = l.first; d["switch_blocker"] = String(core_.switch_blocker().c_str());
    d["digs"] = l.digs; d["dig_kgps"] = legacy_dig_kgps; d["gas_kg"] = l.gas_kg;
    d["position_m"] = three(whole_front_m(l.at)); d["stern_m"] = three(whole_stern_m(l.at));
    d["attitude"] = Quaternion(l.at.attitude[1], l.at.attitude[2], l.at.attitude[3], l.at.attitude[0]);
    d["gap_m"] = core_.ship() && core_.voyage().home() ? legacy_touch(*core_.ship(), l.at).gap_m : 1e6;
    return d;
}
// Empty until the main engine is mended.
Dictionary EverwardSim::get_successor() const {
    using namespace everward::simulation;
    Dictionary d;
    const auto& w = core_.works();
    if (!core_.dock().done() || !w.engine) return d;
    const auto& c = w.child;
    d["blocker"] = String::utf8(successor_blocker(w).c_str());
    d["begun"] = c.begun(); d["better"] = String(c.better.c_str()); d["task"] = String(c.task.c_str()); d["name"] = String::utf8(c.name.c_str()); d["version"] = c.version;
    d["pieces"] = c.pieces; d["pieces_all"] = successor_pieces; d["piece_share"] = c.piece_s / successor_piece_s; d["piece_all_s"] = successor_piece_s;
    d["whole"] = c.whole(); d["awake"] = c.awake; d["gone"] = c.gone_s >= 0.0; d["gone_s"] = std::max(0.0, c.gone_s);
    d["own_reach_mps"] = core_.ship_craft().exhaust_mps * std::log(1.0 + core_.ship_tank_kg() / core_.whole_dry_kg());
    d["waits_for"] = String::utf8(core_.successor_waits_for().c_str()); d["wake_blocker"] = String::utf8(core_.wake_blocker().c_str());
    d["body_blocker"] = String::utf8(core_.body_blocker().c_str());
    d["iron_kg"] = successor_pieces * successor_piece_iron_kg; d["heavy_kg"] = successor_pieces * successor_piece_heavy_kg; d["gas_kg"] = successor_gas_kg;
    d["heavy_left_kg"] = (successor_pieces - c.paid_pieces()) * successor_piece_heavy_kg; d["name_most"] = static_cast<int64_t>(successor_name_most);
    return d;
}
// What one would be able to do; "" is its maker's own engine, eye and hold in a new body.
Dictionary EverwardSim::get_successor_form(const String& better) const {
    using namespace everward::simulation;
    const auto f = successor_form(better.utf8().get_data());
    Dictionary d;
    d["exhaust_mps"] = f.exhaust_mps; d["sight"] = f.sight; d["hold"] = f.hold; d["reach_mps"] = successor_reach_mps(f); d["dry_kg"] = successor_dry_kg;
    return d;
}
bool EverwardSim::order_factory(const String& what, int body, int n) { return core_.order_factory(what.utf8().get_data(), body, n); }
bool EverwardSim::set_factory_working(bool on) { return core_.set_factory_working(on); }
// The ship behind the dock. Empty until the factory hall stands.
Dictionary EverwardSim::get_yard() const {
    using namespace everward::simulation;
    Dictionary d;
    if (!core_.dock().done() || !core_.works().factory.built) return d;
    const auto& y = core_.works().yard;
    const auto id = [](int part) { return String(std::string(yard_id(part)).c_str()); };
    d["bot"] = y.bot; d["laid_out"] = y.paid(yard_bot); d["next"] = id(y.next); d["making"] = id(y.making);
    d["make_share"] = y.making == yard_none ? 0.0 : y.make_s / yard_make_s(y.making);
    d["left_s"] = y.making == yard_none ? 0.0 : yard_make_s(y.making) - y.make_s;
    d["waits_for"] = String::utf8(core_.yard_waits_for().c_str()); d["name"] = String::utf8(y.name.c_str()); d["name_most"] = static_cast<int64_t>(successor_name_most);
    d["count"] = y.count(); d["whole"] = y.whole(); d["heavy_kg"] = core_.works().heavy_kg(); d["iron_kg"] = core_.dock().iron_kg + core_.own_iron_kg();
    d["drill_kgps"] = yard_drill_kgps; d["refined"] = yard_refined; d["hold_iron_kg"] = yard_hold_iron_kg; d["hold_gas_kg"] = yard_hold_gas_kg;
    Array parts;
    for (int i = yard_bot; i < static_cast<int>(yard_modules); ++i) {
        if (i == yard_none) continue;
        Dictionary q;
        q["id"] = id(i); q["on"] = y.has(i); q["iron_kg"] = yard_iron_kg(i); q["heavy_kg"] = yard_heavy_kg(i); q["make_s"] = yard_make_s(i);
        q["blocker"] = String::utf8(core_.yard_blocker(yard_id(i)).c_str());
        parts.push_back(q);
    }
    d["parts"] = parts;
    const auto o = yard_frame();
    const auto v = [](const std::array<double, 3>& x) { return Vector3(x[0], x[1], x[2]); };
    d["base_m"] = v(o.base); d["up"] = v(o.up); d["ahead"] = v(o.ahead); d["side"] = v(o.side); d["up_m"] = yard_up_m;
    return d;
}
bool EverwardSim::order_yard(const String& part) { return core_.order_yard(part.utf8().get_data()); }
bool EverwardSim::name_yard_ship(const String& name) { return core_.name_yard_ship(name.utf8().get_data()); }
namespace {
// A drawing as the game holds it: {name, size, body: [id], outside: [{on, row, side, part}]}.
Dictionary drawing_out(const everward::simulation::ShipDrawing& x) {
    Dictionary d; d["name"] = String::utf8(x.name.c_str()); d["size"] = x.size;
    Array body, outside;
    for (const auto& id : x.body) body.push_back(String(id.c_str()));
    for (const auto& f : x.outside) { Dictionary q; q["on"] = f.on; q["row"] = f.row; q["side"] = f.side; q["part"] = String(f.part.c_str()); outside.push_back(q); }
    d["body"] = body; d["outside"] = outside; d["form"] = String(x.form.c_str());
    return d;
}
everward::simulation::ShipDrawing drawing_in(const Dictionary& d) {
    everward::simulation::ShipDrawing x; x.name = String(d.get("name", "")).utf8().get_data(); x.size = d.get("size", 1.0); x.form = String(d.get("form", "line")).utf8().get_data();
    const Array body = d.get("body", Array()), outside = d.get("outside", Array());
    for (int i = 0; i < body.size(); ++i) x.body.push_back(String(body[i]).utf8().get_data());
    for (int i = 0; i < outside.size(); ++i) {
        const Dictionary q = outside[i];
        x.outside.push_back({static_cast<int>(static_cast<int64_t>(q.get("on", -1))), static_cast<int>(static_cast<int64_t>(q.get("row", -1))), static_cast<int>(static_cast<int64_t>(q.get("side", -1))), String(q.get("part", "")).utf8().get_data()});
    }
    return x;
}
Array drawings_out(const std::vector<everward::simulation::ShipDrawing>& all) { Array a; for (const auto& x : all) a.push_back(drawing_out(x)); return a; }
}  // namespace
Array EverwardSim::get_drawing_parts() const {
    using namespace everward::simulation;
    Array a;
    for (int make = 1; make <= drawing_makes_most; ++make) for (const auto& first : drawing_parts) {
        const auto& p = make == 1 ? first : *drawing_part(std::string(first.id) + static_cast<char>('0' + make));
        Dictionary d; d["id"] = String(std::string(p.id).c_str()); d["base"] = String(std::string(first.id).c_str()); d["make"] = make;
        d["place"] = p.place == DrawingPlace::nose ? "nose" : p.place == DrawingPlace::stern ? "stern" : p.place == DrawingPlace::body ? "body" : "outside";
        d["long_m"] = p.long_m; d["collars"] = p.collars; d["iron_kg"] = p.iron_kg; d["heavy_kg"] = p.heavy_kg; d["gas_kg"] = p.gas_kg; d["stores_kg"] = p.stores_kg;
        d["power_w"] = p.power_w; d["heat_w"] = p.heat_w; d["shed_w"] = p.shed_w; d["sun_w"] = p.sun_w; d["thrust_n"] = p.thrust_n; d["jets_n"] = p.jets_n;
        a.push_back(d);
    }
    return a;
}
// Where everything of a drawing is, at size 1, with the nose at -z and the middle of its length at 0. Each seat begins at the part's fore end.
Dictionary EverwardSim::get_drawing_frame(const Dictionary& drawing) const {
    using namespace everward::simulation;
    Dictionary d; const auto x = drawing_in(drawing);
    if (!drawing_refused(x).empty()) return d;
    const auto f = drawing_frame(x);
    const auto way = [](const DrawingWay& w) { return Vector3(-w[1], w[2], w[0]); };
    const auto at = [&](const DrawingWay& w) { return way(w) - Vector3(0, 0, 0.5 * f.long_m); };
    Array seats, beams;
    for (std::size_t i = 0; i < f.seats.size(); ++i) {
        const auto& s = f.seats[i]; const Vector3 up = way(s.up), back = way(s.back);
        seats.push_back(Transform3D(Basis(up.cross(back), up, back), at(s.at) - back * 0.5 * drawing_part(x.body[i])->long_m));
    }
    for (const auto& b : f.beams) { Dictionary q; q["a"] = at(b.a); q["b"] = at(b.b); q["r"] = b.r; beams.push_back(q); }
    d["seats"] = seats; d["beams"] = beams; d["long_m"] = f.long_m; d["beam_kg_m"] = drawing_beam_kg_m;
    return d;
}
// Of each kind of part: the newest make the yard knows, how many it has built, and how many teach it the next. next is 0 when there is none.
Dictionary EverwardSim::get_drawing_makes() const {
    using namespace everward::simulation;
    Dictionary all; const auto& y = core_.works().yard;
    for (std::size_t i = 0; i < drawing_part_count; ++i) {
        const int known = y.newest(static_cast<int>(i));
        Dictionary d; d["known"] = known; d["built"] = y.practice[i]; d["next"] = known < drawing_makes_most ? drawing_practice[static_cast<std::size_t>(known - 1)] : 0.0; d["since"] = known > 1 ? y.practice[i] - drawing_practice[static_cast<std::size_t>(known - 2)] : 0.0;
        all[String(std::string(drawing_parts[i].id).c_str())] = d;
    }
    return all;
}
// What it takes to rebuild a ship as this drawing, and what it would be called then.
Dictionary EverwardSim::check_refit(int64_t which, const Dictionary& drawing) const {
    using namespace everward::simulation;
    Dictionary d; auto x = drawing_in(drawing); const auto& all = core_.works().yard.ships;
    d["blocker"] = String::utf8(core_.refit_blocker(static_cast<int>(which), x).c_str());
    if (which < 0 || which >= static_cast<int64_t>(all.size()) || !drawing_refused(x).empty()) return d;
    const auto& s = all[static_cast<std::size_t>(which)]; x.name = s.drawing.name;
    const auto b = berth_for(x, 0.0, s); const auto v = ship_next_version(s, x);
    d["iron_kg"] = b.iron_kg; d["heavy_kg"] = b.heavy_kg; d["work_s"] = b.work_s; d["version"] = String((std::to_string(v[0]) + "." + std::to_string(v[1])).c_str());
    return d;
}
bool EverwardSim::refit_ship(int64_t which, const Dictionary& drawing) { return core_.refit_ship(static_cast<int>(which), drawing_in(drawing)); }
PackedStringArray EverwardSim::get_drawing_forms() const { PackedStringArray a; for (const auto f : everward::simulation::drawing_forms) a.push_back(String(std::string(f).c_str())); return a; }
Array EverwardSim::get_drawing_starts() const { return drawings_out(everward::simulation::drawing_starts()); }
Array EverwardSim::get_drawings() const { return drawings_out(core_.works().yard.drawings); }
// What a drawing makes of the ship. refused: it is no drawing, and there are no numbers. blocker: why it cannot be kept.
Dictionary EverwardSim::check_drawing(const Dictionary& drawing, const String& was) const {
    using namespace everward::simulation;
    Dictionary d; const auto x = drawing_in(drawing); const auto refused = drawing_refused(x);
    d["refused"] = String::utf8(refused.c_str()); d["blocker"] = String::utf8(core_.drawing_blocker(x, was.utf8().get_data()).c_str());
    d["size_min"] = drawing_size_min; d["size_max"] = drawing_size_max; d["body_most"] = static_cast<int64_t>(drawing_body_most); d["radius_m"] = drawing_radius_m;
    if (!refused.empty()) return d;
    const auto n = drawing_numbers(x);
    d["swarm_size"] = swarm_size_most; d["swarm_fits"] = swarm_fits(n);
    d["iron_kg"] = n.iron_kg; d["heavy_kg"] = n.heavy_kg; d["dry_kg"] = n.dry_kg; d["gas_kg"] = n.gas_kg; d["stores_kg"] = n.stores_kg; d["long_m"] = n.long_m; d["work_s"] = n.work_s;
    d["power_made_w"] = n.power_made_w; d["sun_w"] = n.sun_w; d["power_used_w"] = n.power_used_w; d["heat_w"] = n.heat_w; d["shed_w"] = n.shed_w;
    d["thrust_n"] = n.thrust_n; d["middle_m"] = n.middle_m; d["aside_m"] = n.aside_m; d["aside"] = Vector3(-n.to_port_m, n.to_top_m, 0.0); d["speed_mps"] = n.speed_mps; d["push_mps2"] = n.push_mps2; d["about_s"] = n.about_s; d["legs"] = n.legs;
    Array faults;
    for (const auto& f : drawing_faults(x)) { Dictionary q; q["id"] = String(f.id.c_str()); q["words"] = String::utf8(f.words.c_str()); q["part"] = f.part; faults.push_back(q); }
    d["faults"] = faults;
    return d;
}
bool EverwardSim::keep_drawing(const Dictionary& drawing, const String& was) { return core_.keep_drawing(drawing_in(drawing), was.utf8().get_data()); }
String EverwardSim::get_ship_blocker(const String& name) const { return String::utf8(core_.ship_blocker(name.utf8().get_data()).c_str()); }
bool EverwardSim::begin_ship(const String& name) { return core_.begin_ship(name.utf8().get_data()); }
bool EverwardSim::call_off_ship() { return core_.call_off_ship(); }
// The player's own ship beside the yard. Empty when nothing is there.
Dictionary EverwardSim::get_berth() const {
    Dictionary d; const auto& b = core_.works().yard.berth;
    if (!b) return d;
    const auto place = everward::simulation::own_berth_place(b->drawing, everward::simulation::drawing_numbers(b->drawing)); d["side_m"] = place.side_m; d["up_m"] = place.up_m;
    Array fresh; for (const bool x : everward::simulation::drawing_new_parts(b->drawing, b->was ? &b->was->drawing : nullptr)) fresh.push_back(x);
    if (b->was) { const auto v = everward::simulation::ship_next_version(*b->was, b->drawing); d["version"] = String((std::to_string(v[0]) + "." + std::to_string(v[1])).c_str()); d["versions"] = static_cast<int>(b->was->past.size()); }
    d["fresh"] = fresh; d["refit"] = b->was.has_value(); d["new_form"] = !b->was || b->was->drawing.form != b->drawing.form || b->was->drawing.size != b->drawing.size;
    d["drawing"] = drawing_out(b->drawing); d["share"] = b->share(); d["ready"] = b->ready(); d["fly_blocker"] = String::utf8(core_.own_ship_blocker(-1).c_str()); d["left_s"] = b->work_s - b->done_s;
    d["iron_kg"] = b->iron_kg; d["heavy_kg"] = b->heavy_kg; d["waits_for"] = String::utf8(core_.berth_waits_for().c_str());
    return d;
}
// The swarm of very small craft, wherever it is. Empty while there is none.
Dictionary EverwardSim::get_swarm() const {
    using namespace everward::simulation;
    Dictionary d; const auto& b = core_.works().yard.swarm;
    if (!b) return d;
    d["drawing"] = drawing_out(b->drawing); d["count"] = b->count; d["share"] = b->share(); d["ready"] = b->ready(); d["left_s"] = b->work_s - b->done_s; d["stage"] = String::utf8(b->stage.c_str());
    d["waits_for"] = String::utf8(core_.swarm_waits_for().c_str()); d["iron_kg"] = b->iron_kg; d["heavy_kg"] = b->heavy_kg;
    d["gas"] = b->each.gas_kg > 0.0 ? b->gas_kg / b->each.gas_kg : 0.0; d["speed_mps"] = b->speed_mps(); d["long_m"] = b->each.long_m; d["eye_deg"] = b->eye_deg(); d["radar"] = b->radar();
    d["tilt_deg"] = b->tilt_deg; d["age_s"] = b->age_s; d["back_s"] = b->left_s; d["back_all_s"] = swarm_up_s;
    if (const auto& n = core_.new_worlds(); n.there()) {
        const auto w = core_.new_facts(n.at); const auto& m = n.worlds[static_cast<std::size_t>(n.at)].chart;
        d["reach_deg"] = swarm_reach_deg(*b, w); d["ship_tilt_deg"] = swarm_ship_tilt_deg; d["hazy"] = swarm_hazy(w); d["round_s"] = swarm_round_s(w); d["charted"] = m.share();
        d["spare_mps"] = std::max(0.0, b->speed_mps() - swarm_keep_mps(w)); d["low_r"] = swarm_low_r; d["node"] = swarm_node;
    }
    return d;
}
String EverwardSim::get_swarm_blocker(const String& name) const { return String::utf8(core_.swarm_blocker(name.utf8().get_data()).c_str()); }
bool EverwardSim::begin_swarm(const String& name, int64_t count) { return count > 0 && count < 1000 && core_.begin_swarm(name.utf8().get_data(), static_cast<int>(count)); }
bool EverwardSim::melt_swarm() { return core_.melt_swarm(); }
String EverwardSim::get_swarm_ring_blocker(double tilt_deg) const { return String::utf8(core_.swarm_ring_blocker(tilt_deg).c_str()); }
bool EverwardSim::send_swarm(double tilt_deg) { return core_.send_swarm(tilt_deg); }
bool EverwardSim::call_swarm() { return core_.call_swarm(); }
// Where each of them is round the world, seen from outside: latitude, and the angle east of the sun's side.
PackedVector2Array EverwardSim::get_swarm_spots() const {
    using namespace everward::simulation;
    PackedVector2Array out; const auto& b = core_.works().yard.swarm; const auto& n = core_.new_worlds();
    if (!b || !b->away() || !n.there()) return out;
    const auto w = core_.new_facts(n.at);
    for (int k = 0; k < b->count; ++k) { const auto at = swarm_spot(*b, w, k, b->age_s); out.push_back(Vector2(at.lat, at.east)); }
    return out;
}
// The map the swarms have drawn: 255 for a square that was seen, south first. Empty when nobody has begun it.
PackedByteArray EverwardSim::get_chart(int64_t world) const {
    using namespace everward::simulation;
    PackedByteArray out; const auto& n = core_.new_worlds();
    if (world < 0 || world >= n.found) return out;
    const auto& m = n.worlds[static_cast<std::size_t>(world)].chart;
    if (!m.any()) return out;
    out.resize(chart_cells); auto* p = out.ptrw();
    for (int c = 0; c < chart_cells; ++c) p[c] = m.has(c) ? 255 : 0;
    return out;
}
// The player's own ships, out of their berth. centre_m: the middle of the ship's length, where it is drawn.
Array EverwardSim::get_own_ships() const {
    using namespace everward::simulation;
    Array out; const auto& all = core_.works().yard.ships;
    const auto three = [](const Way& v) { return Vector3(v[0], v[1], v[2]); };
    for (std::size_t i = 0; i < all.size(); ++i) {
        const auto& s = all[i]; const auto at = own_now(all, i);
        Dictionary d; d["drawing"] = drawing_out(s.drawing); d["attitude"] = Quaternion(at.attitude[1], at.attitude[2], at.attitude[3], at.attitude[0]);
        auto c = flight_to_world(at.attitude, {s.numbers.middle_m - 0.5 * s.numbers.long_m, 0.0, 0.0});
        for (std::size_t k = 0; k < 3; ++k) c[k] += at.position_m[k];
        d["centre_m"] = three(c); d["position_m"] = three(at.position_m); d["velocity_mps"] = three(at.velocity_mps); d["rate_rps"] = three(at.rate_rps);
        d["gas_kg"] = at.gas_kg; d["tank_kg"] = s.numbers.gas_kg; d["long_m"] = s.numbers.long_m; d["wide_m"] = s.shape.wide_m; d["still"] = s.still() && !s.towed();
        d["far_m"] = own_apart_m(at.position_m, rock_centre_m);
        const auto& great = core_.works().station.great;
        const bool along = core_.came_along(i); d["along"] = along; d["out"] = s.from.has_value();
        if (const int g = along ? great.away : great_signal(great, at.position_m, rock_centre_m); g >= 0) {
            const auto berth = great_berth(static_cast<std::size_t>(g)); const auto& big = great.ships[static_cast<std::size_t>(g)];
            d["great"] = String::utf8(big.name.c_str()); d["great_m"] = std::max(0.0, great_gap(big, great_local(berth, at.position_m)).gap_m - s.shape.wide_m);
            const auto here = great_local(berth, at.position_m);
            Way mouth{};
            if (const int k = great_mouth(big, here, mouth); k >= 0) {
                // The nearest mouth of a hall, and that hall: the middle of its floor, the way through it and up.
                const auto world = [&](const Way& v) { auto p = great_world(berth, v); for (std::size_t i = 0; i < 3; ++i) p[i] += berth.at[i]; return three(p); };
                const auto h = great_hall(big.form, k);
                d["mouth_m"] = world(mouth); d["mouth_off_m"] = own_apart_m(mouth, here);
                d["hall_floor_m"] = world(h.floor); d["hall_through"] = three(great_world(berth, h.axes[0])); d["hall_up"] = three(great_world(berth, h.axes[1])); d["hall_size_m"] = Vector3(hall_through_m, hall_high_m, hall_along_m);
                if (hall_holds(h, here) && !s.towed()) { d["hall"] = d["great"]; d["arms_ready"] = slow_for_arms(at); }
            }
            d["at_hangar"] = great_beside(great, at.position_m, true) >= 0;
        } d["tow_left_s"] = s.towed() ? std::max(0.0, own_tow_time_s(all, i) - s.tow_s) : 0.0; d["towed"] = s.towed();
        const auto version = [](int a, int c) { return String((std::to_string(a) + "." + std::to_string(c)).c_str()); };
        Array past; for (const auto& c : s.past) { Dictionary q; q["drawing"] = drawing_out(c.drawing); q["version"] = version(c.major, c.minor); q["since_s"] = c.since_s; q["best_s"] = c.best_s; past.push_back(q); }
        d["version"] = version(s.major, s.minor); d["since_s"] = s.since_s; d["past"] = past; d["moored"] = s.still() && core_.own_moored(i, own_moored_m);
        d["best_s"] = s.best_s; d["near_hoses"] = core_.own_near_hoses(i); d["blocker"] = String::utf8(core_.own_ship_blocker(static_cast<int>(i)).c_str());
        out.push_back(d);
    }
    return out;
}
// Empty while nobody flies one of them.
Dictionary EverwardSim::get_own_wheel() const {
    using namespace everward::simulation;
    Dictionary d; const auto& w = core_.own_wheel();
    if (!w) return d;
    const auto& s = core_.works().yard.ships[w->which];
    const auto three = [](const Way& v) { return Vector3(v[0], v[1], v[2]); };
    d["which"] = static_cast<int64_t>(w->which); d["gate"] = w->gate; d["passed"] = w->passed; d["gates"] = trial_gates; d["trial_s"] = w->trial_s; d["last_s"] = w->last_s;
    d["held"] = w->held; d["bump_mps"] = w->bump_mps; d["gas_kgps"] = w->gas_kgps; d["weak"] = core_.out_there() ? out_far_m(core_.works().station.great, s.at.position_m) > great_signal_m : own_weak(core_.works().station.great, s.at.position_m, rock_centre_m); d["lost_m"] = own_lost_m; d["spare_gas_kg"] = core_.out_there() ? core_.out_gas_spare_kg() : core_.own_gas_spare_kg();
    d["out"] = core_.out_there(); d["look"] = w->look; d["look_s"] = look_time_s(s.drawing);
    PackedVector3Array at, way;
    for (int i = 0; i < trial_gates; ++i) { at.push_back(three(trial_gate_m(i))); way.push_back(three(trial_way(i))); }
    d["gate_m"] = at; d["gate_way"] = way; d["gate_r_m"] = trial_gate_r_m(s);
    return d;
}
String EverwardSim::get_own_ship_blocker(int64_t which) const { return String::utf8(core_.own_ship_blocker(static_cast<int>(std::clamp<int64_t>(which, -2, 1000))).c_str()); }
bool EverwardSim::fly_own_ship(int64_t which) { return which >= -1 && which < 1000 && core_.fly_own_ship(static_cast<int>(which)); }
bool EverwardSim::steer_own_ship(const Vector3& push, const Vector3& turn, bool brake) { return core_.steer_own_ship({{push.x, push.y, push.z}, {turn.x, turn.y, turn.z}, brake}); }
bool EverwardSim::hold_own_ship() { return core_.hold_own_ship(); }
bool EverwardSim::look_from_own_ship(int64_t site, const Vector3& way) { return core_.look_from_own_ship(static_cast<int>(std::clamp<int64_t>(site, -1, 1000)), {way.x, way.y, way.z}); }
bool EverwardSim::let_go_own_ship() { return core_.let_go_own_ship(); }
bool EverwardSim::tow_own_ship(int64_t which) { return which >= 0 && which < 1000 && core_.tow_own_ship(static_cast<int>(which)); }
double EverwardSim::fill_own_ship() { return core_.fill_own_ship(); }
bool EverwardSim::start_trial(bool on) { return core_.start_trial(on); }
bool EverwardSim::drop_drawing(const String& name) { return core_.drop_drawing(name.utf8().get_data()); }
bool EverwardSim::study_program(String id) { return core_.study_program(id.utf8().get_data()); }
bool EverwardSim::keep_studying(bool on) { return core_.keep_studying(on); }
bool EverwardSim::spin_collectors(bool on) { return core_.spin_collectors(on); }
bool EverwardSim::list_build(const String& what) { return core_.list_build(to_std(what)); }
bool EverwardSim::list_sooner(int64_t i) { return i >= 0 && i < 64 && core_.list_sooner(static_cast<int>(i)); }
bool EverwardSim::list_drop(int64_t i) { return i >= 0 && i < 64 && core_.list_drop(static_cast<int>(i)); }
bool EverwardSim::list_work(bool on) { return core_.list_work(on); }
bool EverwardSim::send_heart(const String& form) { return core_.send_heart(to_std(form)); }
bool EverwardSim::ask_section(int64_t at, const String& kind) { return core_.ask_section(static_cast<int>(std::clamp<int64_t>(at, -1, 99)), to_std(kind)); }
bool EverwardSim::drop_section(int64_t at) { return core_.drop_section(static_cast<int>(std::clamp<int64_t>(at, -1, 99))); }
bool EverwardSim::great_sets_out(const String& name) { return core_.great_sets_out(to_std(name)); }
bool EverwardSim::send_seed(const String& stone) { return core_.send_seed(to_std(stone)); }
bool EverwardSim::order_yards(const String& stone, bool copying) { return core_.order_yards(to_std(stone), copying); }
bool EverwardSim::grow_lens() { return core_.grow_lens(); }
bool EverwardSim::order_fins(const String& stone) { return core_.order_fins(to_std(stone)); }
bool EverwardSim::send_light(const String& job) { return core_.send_light(job.utf8().get_data()); }
bool EverwardSim::send_tug() { return core_.send_tug(); }
bool EverwardSim::fly_tug() { return core_.fly_tug(); }
bool EverwardSim::steer_tug(int along, int across, int out) { return core_.steer_tug(along, across, out); }
bool EverwardSim::let_go_tug() { return core_.let_go_tug(); }
Dictionary EverwardSim::get_tug() const {
    Dictionary d;
    if (!core_.tug()) return d;
    const auto& t = *core_.tug();
    d["at_m"] = Vector3(t.at_m[0], t.at_m[1], t.at_m[2]); d["velocity_mps"] = Vector3(t.velocity_mps[0], t.velocity_mps[1], t.velocity_mps[2]);
    d["off_m"] = t.off_m(); d["speed_mps"] = t.speed_mps(); d["stopped"] = String::utf8(t.stopped.c_str()); d["knocks"] = t.knocks;
    d["latch_m"] = everward::simulation::tug_latch_m; d["latch_mps"] = everward::simulation::tug_latch_mps;
    return d;
}
bool EverwardSim::order_survey(bool on) { return core_.order_survey(on); }
void EverwardSim::keep_station(bool on) { core_.keep_station(on); }
// Empty until the dock stands. What has not been visited is known only by its road.
Dictionary EverwardSim::get_works() const {
    using namespace everward::simulation;
    Dictionary d;
    if (!core_.dock().done()) return d;
    const auto& w = core_.works();
    d["making"] = String(w.making.c_str()); d["make_share"] = w.making.empty() ? 0.0 : w.make_s / works_make_s(w);
    d["diggers"] = w.diggers; d["diggers_most"] = digger_most; d["order"] = String(std::string(dig_orders[w.order].id).c_str());
    const auto dig = core_.dig_now();
    d["dig_kgps"] = dig.kgps; d["ice"] = dig.ice; d["iron"] = dig.iron;
    Array fleet;
    for (int i = 0; i < w.diggers; ++i) {
        const auto at = digger_at(w, i);
        const auto* on = dock_seam_at(digger_spot(w, i));
        Dictionary q; q["way"] = Vector3(at[0], at[1], at[2]); q["away"] = digger_away(w, i); q["seam"] = on ? (on->ice ? "ice" : "iron") : "";
        fleet.push_back(q);
    }
    d["fleet"] = fleet;
    d["surveying"] = w.surveying; d["all_seen"] = w.all_seen(); d["probes_most"] = static_cast<int64_t>(survey_most);
    d["digger_iron_kg"] = digger_iron_kg; d["survey_iron_kg"] = survey_iron_kg; d["survey_gas_kg"] = survey_gas_kg;
    d["digger_blocker"] = String::utf8(core_.make_blocker("digger").c_str()); d["survey_blocker"] = String::utf8(core_.make_blocker("survey").c_str());
    d["freighter_iron_kg"] = freighter_iron_kg; d["freighter_gas_kg"] = freighter_gas_kg; d["freighters_most"] = static_cast<int64_t>(w.freighters_most());
    d["load_kg"] = freight_load_kg; d["fuel_kg"] = freight_fuel_kg; d["heavy_kg"] = w.heavy_kg(); d["engine"] = w.engine;
    d["engine_heavy_kg"] = engine_heavy_kg; d["engine_iron_kg"] = engine_iron_kg;
    d["freighter_blocker"] = String::utf8(core_.make_blocker("freighter").c_str()); d["engine_blocker"] = String::utf8(core_.make_blocker("engine").c_str());
    d["ear"] = w.family.ear; d["ear_blocker"] = String::utf8(core_.make_blocker("ear").c_str());
    {
        Dictionary q; Array all;
        const auto costs = build_costs(w);
        for (std::size_t i = 0; i < costs.size(); ++i) {
            Dictionary e; e["what"] = String(w.list.what[i].c_str()); e["iron_kg"] = costs[i].iron_kg; e["heavy_kg"] = costs[i].heavy_kg; e["make_s"] = costs[i].make_s / works_pace(w);
            all.push_back(e);
        }
        int out = 0;
        for (const auto& s : w.freighters) out += s.leg != FreightLeg::home && s.body != s.bound;
        q["open"] = core_.dock().done() && w.center.level >= 1; q["items"] = all; q["working"] = w.list.working; q["most"] = static_cast<int64_t>(build_list_most);
        q["waits_for"] = String::utf8(core_.list_wait().c_str()); q["fetch"] = build_list_fetch(w, core_.dock()); q["lent"] = out; q["iron_room_kg"] = core_.dock().iron_room_kg();
        Dictionary no;
        for (const char* x : {"center", "silo", "seed"}) no[x] = String::utf8(build_list_blocker(w, x).c_str());
        for (const auto x : station_kinds) no[String(std::string(x).c_str())] = String::utf8(build_list_blocker(w, x).c_str());
        q["blockers"] = no;
        d["build_list"] = q;
    }
    {
        const auto& f = w.factory;
        Dictionary q; Array routes;
        for (const int n : f.routes) routes.push_back(n);
        q["built"] = f.built; q["working"] = f.working; q["diggers"] = f.diggers; q["probes"] = f.probes; q["routes"] = routes;
        q["missing"] = String(std::string(factory_missing(w).what).c_str()); q["waits_for"] = String::utf8(factory_wait(w, core_.dock()).c_str()); q["fleet_most"] = static_cast<int64_t>(fleet_most);
        q["silos"] = f.silos; q["silos_built"] = w.silos; q["silos_most"] = silo_most; q["silo_iron_kg"] = silo_iron_kg;
        q["iron_kg"] = factory_iron_kg; q["heavy_kg"] = factory_heavy_kg;
        d["factory"] = q; d["factory_blocker"] = String::utf8(core_.make_blocker("factory").c_str());
    }
    {
        const auto& c = w.center;
        static constexpr double gains[] = {program_dig_gain, program_build_gain, program_freight_gain, 0.0, program_study_gain};
        Dictionary q; Array programs;
        for (int i = 0; i < static_cast<int>(center_programs.size()); ++i) {
            Dictionary p;
            p["id"] = String(std::string(center_programs[static_cast<std::size_t>(i)]).c_str()); p["done"] = c.done[static_cast<std::size_t>(i)]; p["gain"] = gains[i];
            p["iron_kg"] = program_step_iron_kg(c, i); p["gas_kg"] = program_step_gas_kg(c, i); p["study_s"] = program_step_s(c, i) / c.study_gain() / w.study_pace();
            p["share"] = c.study == i ? c.study_s / program_step_s(c, i) : 0.0; p["blocker"] = String::utf8(core_.program_blocker(i).c_str());
            programs.push_back(p);
        }
        q["level"] = c.level; q["steps_most"] = c.steps_most(); q["programs"] = programs; q["keeps"] = c.keeps; q["keeps_level"] = center_keeps_level;
        q["study"] = c.study < 0 ? String() : String(std::string(center_programs[static_cast<std::size_t>(c.study)]).c_str());
        q["iron_kg"] = center_level_iron_kg(c.level + 1); q["heavy_kg"] = center_level_heavy_kg(c.level + 1); q["make_s"] = center_level_s(c.level + 1) / works_pace(w);
        q["store_iron_kg"] = program_store_iron_kg; q["store_gas_kg"] = program_store_gas_kg;
        d["center"] = q; d["center_blocker"] = String::utf8(core_.make_blocker("center").c_str());
    }
    {
        const auto& t = w.station;
        const auto name = [](int kind) { return kind < 0 ? String() : String(std::string(station_kinds[static_cast<std::size_t>(kind)]).c_str()); };
        Dictionary q, blockers; Array modules;
        for (const int k : t.modules) modules.push_back(name(k));
        for (std::size_t k = 0; k < station_kinds.size(); ++k) blockers[name(static_cast<int>(k))] = String::utf8(core_.make_blocker(station_kinds[k]).c_str());
        q["modules"] = modules; q["adrift"] = name(t.adrift); q["tow_share"] = t.tow_s < 0.0 ? -1.0 : t.tow_s / module_tow_s; q["tow_s"] = module_tow_s;
        q["places"] = station_places(w.center.level); q["places_most"] = station_places_most; q["blockers"] = blockers;
        q["iron_kg"] = module_iron_at_kg(t.out() + 1); q["heavy_kg"] = module_heavy_kg; q["make_s"] = module_make_s / works_pace(w);
        q["foundry_kg"] = t.foundry_kg; q["foundry_kg_h"] = foundry_share * core_.dig_now().kgps * 3600.0; q["lab_gain"] = laboratory_gain; q["sky_share"] = t.sky_share(); q["berths"] = static_cast<int64_t>(hangar_berths);
        Dictionary sun;
        sun["receivers"] = t.count(4); sun["collectors"] = t.collectors; sun["most"] = t.collectors_most(); sun["each"] = collectors_each; sun["spinning"] = t.spinning;
        sun["share"] = t.spin_s < 0.0 ? -1.0 : t.spin_s / collector_make_s; sun["make_s"] = collector_make_s / std::max(1, t.count(4)); sun["iron_kg"] = collector_iron_kg;
        sun["job"] = String(std::string(light_jobs[static_cast<std::size_t>(t.light)]).c_str()); sun["gain"] = collector_gain * t.collectors; sun["each_gain"] = collector_gain;
        sun["watts"] = collector_w * t.collectors; sun["star_share"] = collector_star_share * t.collectors; sun["blocker"] = String::utf8(core_.collectors_blocker().c_str());
        q["sun"] = sun;
        {
            const auto& s = t.swarm;
            Dictionary far; Array stones, marks;
            for (std::size_t i = 0; i < sun_stones.size(); ++i) {
                const auto& k = sun_stones[i];
                const auto y = std::find_if(s.yards.begin(), s.yards.end(), [&](const auto& o) { return o.stone == static_cast<int>(i); });
                const double all = stone_metal_kg(k);
                Dictionary e;
                e["id"] = String(std::string(k.id).c_str()); e["au"] = k.au; e["across_m"] = k.across_m; e["metal_kg"] = all; e["needs"] = k.needs; e["heats"] = k.cools > 0.0; e["share_most"] = stone_share(k, all);
                e["double_s"] = stone_double_s(k); e["blocker"] = String::utf8(seed_blocker(s, static_cast<int>(i)).c_str()); e["sent"] = y != s.yards.end();
                if (y != s.yards.end()) {
                    e["way_share"] = 1.0 - y->way_s / seed_way_s; e["way_s"] = y->way_s; e["yards"] = y->yards_kg / yard_kg; e["yards_share"] = y->yards_kg / all; e["mirrors_share"] = y->mirrors_kg / all;
                    e["copying"] = y->copying; e["done"] = y->done(); e["share"] = y->share(); e["mirrors_in_s"] = y->mirrors_in_s(); e["pace"] = y->pace(); e["hot"] = y->hot(); e["cool_yards"] = y->cool_kg() / yard_kg; e["fins_share"] = y->fins_kg / all; e["finning"] = y->finning; e["can_fin"] = y->can_fin();
                    e["fins_cost"] = y->fins_want_kg() / all; e["fins_in_s"] = y->fins_want_kg() / (y->yards_kg * y->pace()) * stone_double_s(k) / 0.6931471805599453;
                    e["can_copy"] = !y->done() && y->yards_kg < yards_most_share * all;
                }
                stones.push_back(e);
            }
            for (const double m : swarm_marks) marks.push_back(m);
            far["open"] = w.station.count(4) > 0 && (w.center.level >= seed_center_level || s.out() > 0); far["seed"] = s.seed; far["sent"] = static_cast<int64_t>(s.yards.size());
            far["stones"] = stones; far["marks"] = marks; far["reached"] = s.marks(); far["share"] = s.share(); far["gain"] = s.gain(); far["watts"] = s.share() * star_w; far["star_w"] = star_w;
            far["iron_kg"] = seed_iron_at_kg(s.out() + 1); far["heavy_kg"] = seed_heavy_kg; far["make_s"] = seed_make_s / works_pace(w); far["way_s"] = seed_way_s; far["blocker"] = String::utf8(core_.make_blocker("seed").c_str());
            {
                Dictionary lens; const int next = std::min(s.lens + 1, lens_most), from = lens_from(s);
                lens["rings"] = s.lens; lens["most"] = lens_most; lens["wide_m"] = lens_wide_m(s.lens); lens["next_m"] = lens_wide_m(next); lens["left_s"] = s.lens_s; lens["make_s"] = lens_make_s;
                lens["blocker"] = String::utf8(core_.beam_blocker().c_str()); lens["share"] = beam_sail_share(s.lens); lens["next_share"] = beam_sail_share(next); lens["reach_ly"] = star_reach(s.lens); lens["next_reach_ly"] = star_reach(next);
                // What the next ring takes of the light that is caught, and the stone that gives it.
                lens["costs"] = from < 0 || s.share() <= 0.0 ? 1.0 : stone_share(s.yards[static_cast<std::size_t>(from)].at(), lens_ring_kg(next)) / s.share(); lens["from"] = from < 0 ? -1 : s.yards[static_cast<std::size_t>(from)].stone;
                lens["mirrors_have"] = from < 0 ? 0.0 : s.yards[static_cast<std::size_t>(from)].mirrors_kg / lens_ring_kg(next);
                far["lens"] = lens;
            }
            sun["swarm"] = far;
        }
        {
            const auto& y = t.great;
            const double share = t.swarm.share();
            const auto word = [](std::string_view x) { return String(std::string(x).c_str()); };
            Dictionary g; Array ships, kinds, forms;
            for (const auto& k : great_kinds) { Dictionary e; e["id"] = word(k.id); e["power"] = k.power; e["heat"] = k.heat; e["job"] = k.job; e["gain"] = k.job == 3 ? great_gain_each : k.job >= 0 ? great_gain : 0.0; kinds.push_back(e); }
            for (std::size_t i = 0; i < great_forms.size(); ++i) { Dictionary e; e["id"] = word(great_forms[i].id); e["favours"] = great_forms[i].favours; e["blocker"] = String::utf8(heart_send_blocker(y, static_cast<int>(i)).c_str()); forms.push_back(e); }
            for (const auto& s : y.ships) {
                Dictionary e; Array built, orders, faults;
                for (const int k : s.built) built.push_back(k);
                for (const auto& o : s.orders) { Dictionary one; one["at"] = o.at; one["kind"] = o.kind; orders.push_back(one); }
                const auto p = great_planned(s);           // what the player has drawn, built or not
                for (const auto f : great_faults(p)) faults.push_back(word(f));
                const auto off = p.push_off();
                e["form"] = s.form; e["way_s"] = s.way_s; e["way_share"] = 1.0 - s.way_s / heart_way_s; e["built"] = built; e["orders"] = orders; e["work"] = s.work; e["done"] = s.done();
                e["section_s"] = section_s(s, share); e["light_s"] = section_light_s(share); e["hands_s"] = section_hands_s(s);
                e["power_made"] = p.power_made(); e["power_used"] = p.power_used(); e["heat_made"] = p.heat_made(); e["heat_shed"] = p.heat_shed(); e["engines"] = p.count(great_engine); e["planned"] = p.done(); e["off_x"] = off[0]; e["off_y"] = off[1];
                e["faults"] = faults; e["ready"] = great_ready(s); e["name"] = String::utf8(s.name.c_str()); e["home_share"] = s.home_s < 0.0 ? -1.0 : s.home_s / great_home_s; e["home"] = s.home(); e["visited"] = s.visited; e["landed"] = s.landed; e["sailed"] = s.sailed;
                ships.push_back(e);
            }
            g["open"] = t.swarm.marks() >= 1 || y.out() > 0; g["heart"] = y.heart; g["ships"] = ships; g["kinds"] = kinds; g["forms"] = forms; g["at_work"] = y.at_work();
            g["iron_kg"] = heart_iron_at_kg(y.out() + 1); g["heavy_kg"] = heart_heavy_kg; g["make_s"] = heart_make_s / works_pace(w); g["way_s"] = heart_way_s; g["home_s"] = great_home_s; g["section_kg"] = section_kg;
            g["across_m"] = 3.0 * great_half_m; g["dig_gain"] = y.gain(0); g["build_gain"] = y.gain(1); g["study_gain"] = y.gain(2); g["blocker"] = String::utf8(core_.make_blocker("heart").c_str());
            sun["great"] = g;
        }
        d["station"] = q;
    }
    const double quick = w.center.freight_gain();   // so that what is shown is real time
    Array freighters;
    for (const auto& f : w.freighters) {
        static constexpr const char* legs[] = {"home", "out", "dig", "back"};
        Dictionary q; q["bound"] = f.bound; q["leg"] = legs[static_cast<int>(f.leg)]; q["body"] = f.body; q["left_s"] = f.left_s / quick; q["leg_s"] = freight_leg_s(f.leg, f.body) / quick;
        const double way = f.body < 0 ? 0.0 : survey_way_s(-1, f.body);
        q["home_in_s"] = (f.left_s + (f.leg == FreightLeg::out ? freight_dig_s + way : f.leg == FreightLeg::dig ? way : 0.0)) / quick;
        freighters.push_back(q);
    }
    d["freighters"] = freighters;
    Array probes, bodies;
    for (const auto& p : w.probes) {
        Dictionary q; q["at"] = p.at; q["to"] = p.to; q["left_s"] = p.to < 0 ? p.left_s : p.left_s / quick;
        q["way_s"] = p.to < 0 ? 0.0 : survey_way_s(p.at, p.to) / quick;
        probes.push_back(q);
    }
    int seen = 0;
    for (std::size_t i = 0; i < orbit_bodies.size(); ++i) {
        const auto& b = orbit_bodies[i];
        Dictionary q; q["id"] = String(std::string(b.id).c_str()); q["up_km"] = b.up_km; q["round_deg"] = b.round_deg; q["tilt_deg"] = b.tilt_deg; q["seen"] = w.seen[i]; q["loads"] = static_cast<int64_t>(w.trips[i]); q["trip_s"] = freight_trip_s(static_cast<int>(i)) / quick;
        if (w.seen[i]) {++seen; q["across_m"] = b.across_m; q["ice"] = b.ice; q["iron"] = b.iron; q["heavy"] = b.heavy;}
        bodies.push_back(q);
    }
    d["probes"] = probes; d["bodies"] = bodies; d["seen"] = seen;
    return d;
}
bool EverwardSim::start_weld() { return core_.start_weld(); }
// The hauler and the weld (docs/HAULER_MK1.md). Empty until the probe has been joined to its stern.
Dictionary EverwardSim::get_hauler() const {
    using namespace everward::simulation;
    Dictionary d;
    if (!core_.free_flight() || (!core_.docked() && core_.hauler().trips == 0 && !core_.hauler().ordered)) return d;
    const auto& h = core_.hauler();
    d["state"] = String(h.state.c_str()); d["cargo"] = String(h.cargo.c_str());
    d["ordered"] = h.ordered; d["keep_going"] = h.keep_going; d["trips"] = h.trips;
    d["gas_kg"] = h.gas_kg; d["tank_kg"] = hauler_tank_kg; d["hold_kg"] = h.hold_kg; d["hold_max_kg"] = h.cargo == "rock" ? core_.rock_hold_kg() : hauler_hold_kg;
    d["bay_plate_kg"] = h.bay_plate_kg; d["jar_kg"] = core_.tender_jar_kg(); d["hull_left_kg"] = core_.hull_plate_left_kg();
    const bool moving = h.state == "down" || h.state == "up";
    d["leg_left_s"] = moving ? std::max(0.0, h.arrive_s - core_.orbit_seconds()) : 0.0;
    d["leg_s"] = moving ? (h.cargo == "rock" ? rock_way_s : hauler_way_s) - std::max(0.0, h.arrive_s - core_.orbit_seconds()) : 0.0;
    d["home_in_s"] = core_.hauler_home_in_s();
    d["rock_kg"] = h.rock_kg; d["iron_kg"] = core_.iron_kg(); d["ready"] = core_.ship_ready();
    d["rock_blocker"] = core_.ship() ? String::utf8(core_.hauler_blocker("rock").c_str()) : String("-");
    d["way_s"] = h.cargo == "rock" ? rock_way_s : hauler_way_s;
    d["blocker"] = String::utf8(core_.hauler_blocker("plates").c_str()); d["gas_blocker"] = String::utf8(core_.hauler_blocker("gas").c_str());
    d["weld_share"] = core_.weld_share(); d["welded"] = core_.welded();
    d["weld_blocker"] = String::utf8(core_.weld_blocker().c_str()); d["weld_plate_kg"] = weld_plate_kg;
    return d;
}
Dictionary EverwardSim::get_flight() const {
    using namespace everward::simulation;
    Dictionary d;
    if (!core_.free_flight()) return d;
    const auto& f=*core_.free_flight();
    const auto three=[](const std::array<double,3>& v) {return Vector3(v[0],v[1],v[2]);};
    d["position_m"]=three(f.position_m); d["velocity_mps"]=three(f.velocity_mps); d["rate_rps"]=three(f.rate_rps);
    d["attitude"]=Quaternion(f.attitude[1],f.attitude[2],f.attitude[3],f.attitude[0]);
    d["gas_kg"]=f.gas_kg;
    const auto& k=core_.flight_scheme();
    d["scheme"]=String(std::string(k.id).c_str()); d["scheme_name"]=String(std::string(k.name).c_str());
    d["stern_m"]=three(stern_centre_m); d["stern_axis"]=three(stern_axis); d["stern_half_length_m"]=stern_half_length_m;
    d["stern_gap_m"]=stern_gap_m(f); d["stern_found"]=core_.stern_found(); d["bump_mps"]=core_.stern_bump_mps();
    d["gas_kgps"]=core_.flight_gas_kgps(); d["tank_kg"]=core_.ship_tank_kg();
    // Welded, one craft flies: where the wreck and the stern are on it, and the rock out there.
    d["stern_up"]=Vector3(0,0,1); d["whole"]=core_.ship().has_value(); d["held"]=core_.ship_held();
    if (core_.ship()) {
        const auto& w=*core_.ship();
        const auto nose=flight_to_world(w.attitude,{1.0,0.0,0.0});
        d["position_m"]=three(whole_front_m(w)); d["velocity_mps"]=three(w.velocity_mps); d["rate_rps"]=three(w.rate_rps);
        d["attitude"]=Quaternion(w.attitude[1],w.attitude[2],w.attitude[3],w.attitude[0]);
        d["pivot_m"]=three(w.position_m); d["stern_m"]=three(whole_stern_m(w)); d["stern_axis"]=Vector3(-nose[0],-nose[1],-nose[2]);
        d["stern_up"]=three(flight_to_world(w.attitude,{0.0,0.0,1.0}));
        d["rock_m"]=three(rock_centre_m); d["rock_gap_m"]=core_.voyage().under_way() ? 1e6 : place_gap_m(w,core_.voyage().at); d["rock_found"]=core_.place_found();
        d["rock_near_m"]=rock_reach_m;
    }
    d["adrift"]=core_.adrift(); d["towing"]=core_.towing();
    d["docking"]=core_.docking(); d["latched"]=core_.latched(); d["docked"]=core_.docked();
    d["dock_blocker"]=String::utf8(core_.dock_blocker().c_str()); d["stern_gas_kg"]=core_.stern_gas_kg(); d["stern_gas_full_kg"]=stern_gas_full_kg; d["stern_fan_w"]=stern_fan_peak_w;
    return d;
}
// How far the rock's ground is from its middle, along unit vectors in flight axes.
PackedFloat32Array EverwardSim::get_place_surface(int64_t place, PackedVector3Array ways) const {
    PackedFloat32Array out; out.resize(ways.size());
    if (place<-1 || place>=static_cast<int64_t>(everward::simulation::orbit_bodies.size())) return out;
    for (int64_t i=0;i<ways.size();++i) {const auto w=ways[i].normalized(); out.set(i,static_cast<float>(everward::simulation::ground_radius_m(static_cast<int>(place),{w.x,w.y,w.z})));}
    return out;
}
// The lumps a place is made of: how the first rock is stretched, where it sits, and how it is turned.
Array EverwardSim::get_place_lobes(int64_t place) const {
    using namespace everward::simulation;
    Array out;
    if (place<-1 || place>=static_cast<int64_t>(orbit_bodies.size())) return out;
    const auto three=[](const std::array<double,3>& v) {return Vector3(v[0],v[1],v[2]);};
    const auto g=ground_of(static_cast<int>(place));
    for (std::size_t i=0;i<g.count;++i) {
        Dictionary d; d["stretch"]=three(g.lobes[i].stretch); d["middle_m"]=three(g.lobes[i].middle_m);
        d["turn"]=Basis(three(lobe_axis(g.lobes[i],0)),three(lobe_axis(g.lobes[i],1)),three(lobe_axis(g.lobes[i],2)));
        out.push_back(d);
    }
    return out;
}
// Where the whole probe is, where it is bound, and what every place would cost it.
Dictionary EverwardSim::get_voyage() const {
    using namespace everward::simulation;
    Dictionary d;
    if (!core_.ship() || !core_.works().engine) return d;
    const auto& v=core_.voyage();
    const auto three=[](const std::array<double,3>& x) {return Vector3(x[0],x[1],x[2]);};
    const double mps=core_.voyage_orbit_mps(),mass=core_.whole_dry_kg()+core_.inventory_kg(propellant_lot);
    d["at"]=v.at; d["to"]=v.to; d["plotted"]=v.plotted(); d["under_way"]=v.under_way(); d["home"]=v.home();
    d["left_s"]=v.left_s; d["brake_s"]=core_.voyage_brake_left_s(); d["road"]=three(v.road); d["side"]=three(v.side);
    d["seen_s"]=core_.voyage_brake_left_s()+voyage_seen_s*(core_.legacy() ? successor_form(core_.works().body.better).sight : 1.0);
    d["stranded"]=core_.stranded(); d["relief_s"]=v.relief_s; d["relief_kg"]=voyage_relief_kg;
    d["heavy_aboard_kg"]=std::max(0.0,voyage_got(v).heavy-core_.works().hauled_heavy_kg);
    if (v.plotted()) {
        d["burn_mps"]=voyage_burn_mps(v.at,v.to,mps); d["way_s"]=voyage_way_s(v.at,v.to);
        d["along_mps"]=voyage_along_mps(v,core_.ship()->velocity_mps); d["across_mps"]=voyage_across_mps(v,core_.ship()->velocity_mps);
        d["true_share"]=voyage_true;
    }
    Array places;
    int been=0;
    for (int i=-1;i<static_cast<int>(orbit_bodies.size());++i) {
        const auto b=voyage_place(i);
        Dictionary q; q["place"]=i; q["id"]=String(std::string(b.id).c_str());
        q["known"]=voyage_known(core_.works(),i); q["been"]=i<0 || v.been[static_cast<std::size_t>(i)];
        if (i>=0 && v.been[static_cast<std::size_t>(i)]) ++been;
        q["dug_kg"]=i<0 ? 0.0 : v.dug_kg[static_cast<std::size_t>(i)];
        q["here"]=i==v.at && !v.under_way();
        if (i!=v.at) {q["way_s"]=voyage_way_s(v.at,i); q["burn_mps"]=voyage_burn_mps(v.at,i,mps); q["need_kg"]=voyage_need_kg(v.at,i,mps,mass,core_.way_exhaust_mps());}
        q["blocker"]=String::utf8(core_.voyage_blocker(i).c_str());
        places.push_back(q);
    }
    d["places"]=places; d["been"]=been;
    return d;
}
bool EverwardSim::plot_voyage(int64_t to, Vector3 side) {return core_.plot_voyage(static_cast<int>(to),{side.x,side.y,side.z});}
bool EverwardSim::forget_voyage() {return core_.forget_voyage();}
// Old Wrecks Mk I (docs/OLD_WRECKS_MK1.md): empty until the ship is there, or something is known.
Dictionary EverwardSim::get_old_wrecks() const {
    using namespace everward::simulation;
    Dictionary d;
    const auto& w=core_.wrecks();
    if (!core_.at_wrecks() && !w.any()) return d;
    const auto three=[](const std::array<double,3>& x) {return Vector3(x[0],x[1],x[2]);};
    const auto name=[](std::string_view x) {return String(std::string(x).c_str());};
    const int at=core_.wreck_in_view(); const auto& lamp=core_.wreck_lamp();
    d["here"]=core_.at_wrecks(); d["middle_m"]=three(wreck_to_flight_m({}));
    d["in_view"]=at<0 ? String() : name(wreck_traces[static_cast<std::size_t>(at)].id);
    d["reach_m"]=wreck_reach_m; d["known"]=w.known(); d["known_most"]=static_cast<int>(wreck_trace_count); d["all"]=w.all();
    d["flashes"]=lamp.flashes; d["wrong"]=lamp.wrong; d["pause_s"]=wreck_pause_s;
    Array traces;
    for (std::size_t i=0;i<wreck_trace_count;++i) {
        const auto& t=wreck_traces[i]; Dictionary q;
        q["id"]=name(t.id); q["at_m"]=three(wreck_to_flight_m(t.at_m)); q["out"]=three(t.out); q["record"]=t.record;
        q["species"]=t.species<0 ? String() : name(species_v1[static_cast<std::size_t>(t.species)].id);
        q["beats"]=t.record ? species_v1[static_cast<std::size_t>(t.species)].count_base : 0;
        q["share"]=w.look_s[i]/wreck_look_s; q["seen"]=w.seen(i); q["answered"]=w.answered[i]; q["done"]=w.done(i);
        traces.push_back(q);
    }
    d["traces"]=traces;
    const auto& r=w.ring; Dictionary g;
    g["can"]=core_.ring_blocker().empty(); g["asked"]=r.asked; g["paid"]=r.paid(); g["iron_kg"]=ring_iron_kg; g["iron_have_kg"]=core_.ring_iron_have_kg();
    g["make_s"]=ring_make_s; g["left_s"]=ring_make_s-r.made_s; g["made"]=r.made(); g["proven"]=r.proven(); g["proof_s"]=ring_proof_s; g["held_s"]=r.held_s;
    g["holds"]=core_.ring_holds(); g["dropped"]=r.dropped; g["hot"]=r.hot(); g["temp_c"]=r.temp_k-273.15; g["back"]=(ring_back_k-ring_cold_k)/(ring_limit_k-ring_cold_k);
    d["ring"]=g;
    return d;
}
// What is solid of them: {kind, species, points (Vector4: place from their middle, thickness)}.
Array EverwardSim::get_wreck_limbs() const {
    using namespace everward::simulation;
    Array out;
    for (const auto& l:wreck_limbs()) {
        Dictionary d; d["kind"]=String(std::string(l.kind).c_str()); d["species"]=String(std::string(species_v1[static_cast<std::size_t>(l.species)].id).c_str());
        Array points; for (std::size_t i=0;i<l.count;++i) points.push_back(Vector4(l.at[i].x,l.at[i].y,l.at[i].z,l.at[i].r));
        d["points"]=points; out.push_back(d);
    }
    return out;
}
// Floating Ring Mk I (docs/FLOATING_RING_MK1.md).
bool EverwardSim::ask_float_ring() {return core_.ask_ring();}
bool EverwardSim::flash_at_wreck() {return core_.flash_at_wreck();}
// Living World Mk I (docs/LIVING_WORLD_MK1.md).
Dictionary EverwardSim::get_living_world() const {
    using namespace everward::simulation;
    Dictionary d;
    if (!core_.world_in_sight()) return d;
    const auto& w=core_.living_world(); const auto& now=core_.world_now();
    const auto text=[](const std::string& s) {return String::utf8(s.c_str());};
    d["stage"]=text(w.stage); d["home"]=w.home(); d["there"]=w.there(); d["left_s"]=w.left_s; d["way_s"]=world_way_s;
    d["read"]=w.read(); d["light_share"]=w.light_s/world_light_s; d["reading_light"]=core_.reading_world_light(); d["light_left_s"]=world_light_s-w.light_s;
    d["lander"]=text(w.lander); d["landed"]=w.landed(); d["fall_s"]=w.fall_s; d["fall_all_s"]=world_fall_s; d["fall_m"]=world_fall_m(w.fall_s);
    d["morning_in_s"]=w.lander=="waiting" ? world_morning_in_s(core_.world_time_s()) : 0.0;
    d["crossings"]=w.crossings; d["name"]=text(w.name);
    d["need_gas_kg"]=core_.world_gas_kg(); d["need_iron_kg"]=w.lander=="none" ? world_lander_iron_kg : 0.0; d["iron_kg"]=core_.world_iron_kg(); d["gas_kg"]=core_.inventory_kg(propellant_lot);
    d["blocker"]=text(core_.world_blocker());
    d["rover"]=Vector3(w.rover.x,std::max(-0.35,world_height(w.rover.x,w.rover.z)),w.rover.z); d["rover_yaw"]=w.rover.yaw; d["rover_mps"]=w.rover.mps; d["lamp"]=w.rover.lamp;
    d["stopped"]=text(now.stopped); d["up_m"]=now.up_m; d["balloon"]=w.balloon(); d["still_s"]=now.still_s;
    d["target"]=now.target; d["reading"]=now.reading<0 ? String() : String(world_reading_ids[static_cast<std::size_t>(now.reading)]);
    if (now.target>=0) {
        const auto& b=now.beasts[static_cast<std::size_t>(now.target)];
        d["target_kind"]=String(world_kind_ids[static_cast<std::size_t>(b.kind)]); d["target_fright"]=now.moods[static_cast<std::size_t>(now.target)].fright; d["target_habit"]=b.habit; d["target_cold"]=b.cold; d["target_answer"]=b.answer;
        d["target_at"]=Vector3(b.x,b.y,b.z);
    }
    Dictionary notes,readings; Array seasons;
    for (std::size_t k=0;k<world_kinds;++k) {
        Dictionary n; const auto& q=w.notes[k];
        n["look"]=q.look_s/world_look_s; n["habit"]=q.habit_s/world_habit_s; n["cold"]=q.cold_s/world_cold_s; n["answer"]=q.answer_s/world_answer_s; n["kin"]=w.kin[k];
        n["idea"]=w.idea(k); n["idea_id"]=String(world_idea_ids[k]); n["idea_asked"]=w.asked[k]; n["idea_made"]=w.made(k); n["idea_share"]=w.made_s[k]/world_idea_s; n["idea_ship"]=world_idea_ship[k];
        n["body_known"]=w.body_known(k); n["body_asked"]=w.body_asked[k]; n["body_made"]=w.body_made(k); n["body_share"]=w.body_s[k]/world_body_make_s;
        notes[String(world_kind_ids[k])]=n;
    }
    for (std::size_t i=0;i<w.readings.size();++i) readings[String(world_reading_ids[i])]=w.readings[i]/world_read_s;
    for (const bool b:w.seasons) seasons.push_back(b);
    d["notes"]=notes; d["readings"]=readings; d["seasons"]=seasons; d["known"]=w.known(); d["known_most"]=world_known_most;
    d["wear"]=w.wear; d["knocks"]=now.knocks; d["knock"]=text(now.knock); d["roam_m"]=w.roam_m(); d["night_eye"]=w.made(2); d["idea_iron_kg"]=world_idea_iron_kg;
    d["warned"]=now.warned_by>=0 ? now.moods[static_cast<std::size_t>(now.warned_by)].warn/world_warn_s : 0.0; if (now.warned_by>=0) {const auto& b=now.beasts[static_cast<std::size_t>(now.warned_by)]; d["warned_from"]=Vector3(b.x,b.y+1.5,b.z);}
    d["stoop_s"]=now.stoop_s; d["sing_s"]=now.sing_s; d["flashes"]=now.flashes; d["reply"]=now.reply_s<world_reply_s(now.reply) ? now.reply : 0;
    d["in_body"]=w.body.kind; d["lost"]=now.body.lost;
    if (w.in_body()) {
        const auto& way=world_ways_v1[static_cast<std::size_t>(w.body.kind)]; const auto& b=now.body; Dictionary q;
        q["at"]=Vector3(w.body.x,w.body.y,w.body.z); q["yaw"]=w.body.yaw; q["tip"]=w.body.tip; q["mps"]=w.body.mps; q["whole"]=w.body.whole; q["eye_m"]=way.eye_m; q["best_mps"]=way.mps; q["manner_mps"]=way.manner_mps; q["reach_m"]=way.reach_m;
        q["move"]=way.move==BodyMove::walk ? "walk" : way.move==BodyMove::swim ? "swim" : way.move==BodyMove::hover ? "hover" : "glide";
        q["call"]=b.call; q["said"]=b.said; q["calling"]=b.call>0 && !b.listening(); q["listening"]=b.listening(); q["pulse"]=b.pulse(); q["own_pulse"]=b.own_pulse(); q["call_s"]=b.call_s; q["pulse_s"]=world_pulse_s;
        q["doubt"]=b.doubt; q["near"]=b.near; q["near_m"]=b.near_m; q["right"]=b.right; q["wrong"]=b.wrong; q["challenged"]=b.challenged; q["stopped"]=text(b.stopped);
        if (b.near>=0) {const auto& o=now.beasts[static_cast<std::size_t>(b.near)]; q["near_at"]=Vector3(o.x,o.y,o.z);}
        d["body"]=q;
    }
    return d;
}
Dictionary EverwardSim::get_world_sky() const {return get_world_sky_at(core_.world_time_s());}
Dictionary EverwardSim::get_world_sky_at(double t) const {
    using namespace everward::simulation;
    Dictionary d;
    if (!std::isfinite(t) || t<0.0 || t>1e12) return d;
    const auto sun=world_sun(t); const auto year=world_year_now(t); const auto w=world_weather(t);
    d["t_s"]=t; d["sun"]=Vector3(sun.east,sun.up,-sun.north); d["year"]=world_year(t); d["season"]=world_season(world_year(t)); d["day"]=world_detail::fract(t/world_day_s);
    d["day_s"]=world_day_s; d["year_s"]=world_year_s; d["sun_lat"]=world_sun_lat(world_year(t)); d["site_lat"]=world_site_deg*world_detail::pi/180.0; d["tilt"]=world_tilt_deg*world_detail::pi/180.0;
    d["mean_c"]=year.mean_c; d["snow_m"]=year.snow_m; d["ice"]=year.ice; d["leaf"]=year.leaf; d["turn"]=year.turn;
    d["cloud"]=w.cloud; d["wet"]=w.wet; d["snowing"]=w.snowing; d["wind_mps"]=w.wind_mps; d["wind_to"]=w.wind_to; d["air_c"]=w.air_c;
    d["air_bar"]=world_air_bar; d["gravity"]=world_gravity; d["radius_km"]=world_radius_km; d["roam_m"]=world_roam_m; d["eye_m"]=world_eye_m;
    return d;
}
PackedFloat32Array EverwardSim::get_world_beasts() const {   // twelve numbers each
    PackedFloat32Array out;
    const auto& now=core_.world_now();
    out.resize(static_cast<int64_t>(now.beasts.size()*12));
    float* p=out.ptrw();
    for (std::size_t i=0;i<now.beasts.size();++i) {
        const auto& b=now.beasts[i];
        for (const double v:{double(b.kind),b.here ? 1.0 : 0.0,b.x,b.y,b.z,b.yaw,b.mps,b.open,b.glow,now.moods[i].fright,b.habit ? 1.0 : 0.0,b.cold ? 1.0 : 0.0}) *p++=static_cast<float>(v);
    }
    return out;
}
PackedFloat32Array EverwardSim::get_world_ground(PackedVector2Array places) const {
    PackedFloat32Array out; out.resize(places.size());
    const Vector2* at=places.ptr(); float* p=out.ptrw();
    for (int64_t i=0;i<places.size();++i) p[i]=static_cast<float>(everward::simulation::world_height(at[i].x,at[i].y));
    return out;
}
PackedFloat32Array EverwardSim::get_world_trees(Rect2 part) const {   // kind, x, z, size, turn
    PackedFloat32Array out;
    if (!(part.size.x>=0.0f && part.size.x<=4000.0f && part.size.y>=0.0f && part.size.y<=4000.0f && std::abs(part.position.x)<1e5f && std::abs(part.position.y)<1e5f)) return out;
    const auto trees=everward::simulation::world_trees(part.position.x,part.position.y,part.position.x+part.size.x,part.position.y+part.size.y);
    out.resize(static_cast<int64_t>(trees.size()*5));
    float* p=out.ptrw();
    for (const auto& t:trees) for (const double v:{double(t.kind),t.x,t.z,t.size,t.turn}) *p++=static_cast<float>(v);
    return out;
}
// A square of the land as mesh arrays. Squares wholly nearer the middle than hole_m are left out: a finer one lies there.
template <class Height> static Array land_patch(const Height& height, Vector2 corner, int64_t across, int64_t down, double cell, double hole_m) {
    Array out;
    if (across<1 || down<1 || across>1024 || down>1024 || !(cell>=0.1 && cell<=1000.0) || std::abs(corner.x)>1e5f || std::abs(corner.y)>1e5f) return out;
    const int64_t w=across+1,h=down+1;
    // One more all round, for the slopes at the edge.
    std::vector<float> high(static_cast<std::size_t>((w+2)*(h+2)));
    for (int64_t j=0;j<h+2;++j) for (int64_t i=0;i<w+2;++i) high[static_cast<std::size_t>(j*(w+2)+i)]=static_cast<float>(height(corner.x+static_cast<double>(i-1)*cell,corner.y+static_cast<double>(j-1)*cell));
    PackedVector3Array at,normal; PackedInt32Array index;
    at.resize(w*h); normal.resize(w*h);
    Vector3* p=at.ptrw(); Vector3* n=normal.ptrw();
    const auto y=[&](int64_t i,int64_t j) {return high[static_cast<std::size_t>((j+1)*(w+2)+i+1)];};
    for (int64_t j=0;j<h;++j) for (int64_t i=0;i<w;++i) {
        const double x=corner.x+static_cast<double>(i)*cell,z=corner.y+static_cast<double>(j)*cell;
        const bool under=hole_m>0.0 && std::max(std::abs(x),std::abs(z))<hole_m-0.01;
        p[j*w+i]=Vector3(static_cast<float>(x),y(i,j)-(under ? static_cast<float>(cell*0.6) : 0.0f),static_cast<float>(z));
        n[j*w+i]=Vector3(y(i-1,j)-y(i+1,j),static_cast<float>(2.0*cell),y(i,j-1)-y(i,j+1)).normalized();
    }
    index.resize(across*down*6);
    int64_t k=0; int32_t* q=index.ptrw();
    for (int64_t j=0;j<down;++j) for (int64_t i=0;i<across;++i) {
        const double x0=corner.x+static_cast<double>(i)*cell,z0=corner.y+static_cast<double>(j)*cell;
        const double edge=hole_m-1.5*cell;
        if (hole_m>0.0 && std::max(std::abs(x0),std::abs(x0+cell))<edge && std::max(std::abs(z0),std::abs(z0+cell))<edge) continue;
        const auto a=static_cast<int32_t>(j*w+i),b=a+1,c=static_cast<int32_t>(a+w),d=c+1;
        for (const int32_t v:{a,b,c,b,d,c}) q[k++]=v;
    }
    index.resize(k);
    out.resize(Mesh::ARRAY_MAX);
    out[Mesh::ARRAY_VERTEX]=at; out[Mesh::ARRAY_NORMAL]=normal; out[Mesh::ARRAY_INDEX]=index;
    return out;
}
Array EverwardSim::get_world_patch(Vector2 corner, int64_t across, int64_t down, double cell, double hole_m) const {return land_patch([](double x,double z) {return everward::simulation::world_height(x,z);},corner,across,down,cell,hole_m);}
// The land as a picture, the landing place in the middle: height, metres inland, how much wood, metres from the brook.
PackedFloat32Array EverwardSim::get_world_map(int64_t size, double cell) const {
    using namespace everward::simulation;
    PackedFloat32Array out;
    if (size<2 || size>1024 || !(cell>=0.1 && cell<=100.0)) return out;
    out.resize(size*size*4);
    float* p=out.ptrw();
    for (int64_t j=0;j<size;++j) for (int64_t i=0;i<size;++i) {
        const double x=(static_cast<double>(i)+0.5-0.5*static_cast<double>(size))*cell,z=(static_cast<double>(j)+0.5-0.5*static_cast<double>(size))*cell;
        *p++=static_cast<float>(world_height(x,z)); *p++=static_cast<float>(std::clamp(world_coast_z(x)-z,-4000.0,4000.0));
        *p++=static_cast<float>(world_wood(x,z)); *p++=static_cast<float>(std::min(400.0,std::abs(x-world_brook_x(z))));
    }
    return out;
}
PackedVector3Array EverwardSim::get_world_brook(double from_z, double to_z, double step) const {
    using namespace everward::simulation;
    PackedVector3Array out;
    if (!(step>=0.2) || !(to_z>from_z) || to_z-from_z>5000.0) return out;
    for (double z=from_z;z<=to_z;z+=step) out.push_back(Vector3(static_cast<float>(world_brook_x(z)),static_cast<float>(world_brook_y(z)),static_cast<float>(z)));
    return out;
}
// Degrees C from the south pole to the north pole, at this time of the year.
PackedFloat32Array EverwardSim::get_world_warmth(int64_t bands) const {
    using namespace everward::simulation;
    PackedFloat32Array out;
    if (bands<2 || bands>512) return out;
    out.resize(bands);
    const double year=world_year(core_.world_time_s());
    for (int64_t i=0;i<bands;++i) out.set(i,static_cast<float>(world_mean_c((static_cast<double>(i)/static_cast<double>(bands-1)-0.5)*world_detail::pi*0.998,year)));
    return out;
}
bool EverwardSim::read_world_light(bool on) {return core_.read_world_light(on);}
bool EverwardSim::cross_to_world() {return core_.cross_to_world();}
bool EverwardSim::drop_world_lander(bool on) {return core_.drop_world_lander(on);}
bool EverwardSim::name_world(String name) {return core_.name_world(std::string(name.utf8().get_data()));}
bool EverwardSim::light_world_lamp(bool on) {return core_.light_world_lamp(on);}
bool EverwardSim::build_world_idea(String id) {return core_.build_world_idea(std::string(id.utf8().get_data()));}
bool EverwardSim::build_world_body(int64_t kind) {return kind>=0 && kind<16 && core_.build_world_body(static_cast<int>(kind));}
bool EverwardSim::be_world_body(int64_t kind) {return kind>=-1 && kind<16 && core_.be_world_body(static_cast<int>(kind));}
bool EverwardSim::say_as_body() {return core_.say_as_body();}
void EverwardSim::set_world_eye(Dictionary eye) {
    everward::simulation::WorldEye e;
    e.on_ground=eye.get("on_ground",false); e.watching=eye.get("watching",false); e.creep=eye.get("creep",false); e.balloon=eye.get("balloon",false);
    e.forward=eye.get("forward",0.0); e.turn=eye.get("turn",0.0); e.yaw=eye.get("yaw",0.0); e.tip=eye.get("tip",0.0); e.zoom=eye.get("zoom",1.0);
    e.warm=eye.get("warm",false); e.hum=eye.get("hum",false); e.rise=eye.get("rise",0.0);
    core_.set_world_eye(e);
}
// New Worlds Mk I (docs/NEW_WORLDS_MK1.md).
// Other Stars Mk I (docs/OTHER_STARS_MK1.md).
namespace {
using namespace everward::simulation;
String star_text(const std::string& s) {return String::utf8(s.c_str());}
astronomy::Coordinate star_sector_of(const Vector4i& s) {return {s.x,s.y,s.z};}
// The sun the ship is at, as it looks from a world as warm as home: how wide against ours, and its heat.
Dictionary sun_told(const StarWay& w,std::int64_t sky,int i) {
    Dictionary d; d["kind"]=String("G"); d["wide"]=1.0; d["heat_k"]=5772.0; d["light"]=1.0; d["call"]=String("Your own sun"); d["name"]=String(); d["visits"]=1; d["ours"]=i<0;
    if (i<0) return d;
    if (const auto s=star_of(sky,w,i)) {
        const auto& known=w.stars[static_cast<std::size_t>(i)];
        d["kind"]=String::chr(new_star_letters[static_cast<std::size_t>(s->kind)]); d["wide"]=new_star_wide(*s); d["heat_k"]=s->temperature_k; d["light"]=s->light;
        d["call"]=star_text(s->call); d["name"]=star_text(known.name); d["visits"]=known.visits;
    }
    return d;
}
}
Dictionary EverwardSim::get_stars() const {
    using namespace everward::simulation;
    Dictionary d;
    d["open"]=core_.stars_open();
    if (!core_.stars_open()) return d;
    const auto& w=core_.stars(); const auto sky=core_.star_sky(); const int reach=w.at<0 ? core_.beam_rings() : 0;
    d["home"]=w.home(); d["at"]=w.at; d["to"]=w.to; d["asleep"]=w.asleep(); d["left_s"]=w.left_s; d["all_s"]=w.asleep() ? star_sleep_s(w.trip_ly,w.trip_share) : star_sleep_s(w.trip_ly); d["beam"]=core_.beam_rings(); d["trip_ly"]=w.trip_ly; d["trip_years"]=w.asleep() ? star_years(w.trip_ly,w.trip_share) : 0.0; d["years"]=w.years; d["been"]=w.been();
    d["sail"]=w.sail; d["sail_parts"]=sail_parts; d["sail_part_kg"]=sail_part_kg; d["sail_blocker"]=star_text(core_.sail_blocker()); d["watch_blocker"]=star_text(core_.star_watch_blocker());
    d["least"]=star_times_least; d["most"]=star_times_most; d["here"]=sun_told(w,sky,w.at); d["from"]=sun_told(w,sky,w.at); d["onward"]=sun_told(w,sky,w.to); d["iron_kg"]=core_.world_iron_kg(); d["near_sun"]=core_.near_sun(); d["reach_ly"]=star_reach(reach);
    Array all;
    if (w.asleep()) {   // whence and whereto, and nothing to choose
        for (const int i:{w.at,w.to}) if (const auto s=star_of(sky,w,i)) {
            Dictionary x; x["index"]=i; x["call"]=star_text(s->call); x["name"]=star_text(w.stars[static_cast<std::size_t>(i)].name); x["heat_k"]=s->temperature_k; x["radius"]=s->radius; x["visits"]=w.stars[static_cast<std::size_t>(i)].visits; all.push_back(x);
        }
        d["stars"]=all; return d;
    }
    const auto here=star_at(sky,w,w.at);
    // The screens ask many times a second, and a wide lens has hundreds of stars to look through.
    static thread_local struct { std::int64_t sky{-1}; std::array<double,3> here{}; int reach{-1}; std::vector<NewStar> all; } last;
    if (last.sky!=sky || last.here!=here || last.reach!=reach) last={sky,here,reach,star_choices(sky,w,reach)};
    auto list=last.all;
    for (std::size_t i=0;i<w.stars.size();++i) {   // and every one that is known, if the sail reaches it
        const auto& p=w.stars[i];
        if (static_cast<int>(i)==w.at || std::any_of(list.begin(),list.end(),[&](const NewStar& s) {return s.sector==p.sector && s.slot==p.slot;})) continue;
        if (auto s=star_of(sky,w,static_cast<int>(i)); s && std::hypot(s->x-here[0],s->y-here[1],s->z-here[2])<=star_reach(reach)) list.push_back(*s);
    }
    if (w.at>=0) {
        Dictionary x; const double ly=std::hypot(here[0],here[1],here[2]);
        x["index"]=-1; x["ours"]=true; x["call"]=String("Your own sun"); x["name"]=String(); x["letter"]=String("G"); x["heat_k"]=5772.0; x["light"]=1.0; x["radius"]=1.0;
        x["ly"]=ly; x["years"]=star_years(ly,core_.sail_share(-1)); x["at"]=Vector3(-here[0],-here[1],-here[2]); x["dips"]=0; x["visits"]=1; x["found"]=w.ours.found; x["steady"]=false; x["more"]=false; x["blocker"]=star_text(core_.star_blocker(-1)); x["key"]=Vector4i(0,0,0,-1);
        all.push_back(x);
    }
    for (const auto& s:list) {
        Dictionary x; const int i=star_index(w,s.sector,s.slot); const double ly=std::hypot(s.x-here[0],s.y-here[1],s.z-here[2]);
        const int dips=i<0 ? 0 : w.stars[static_cast<std::size_t>(i)].dips, visits=i<0 ? 0 : w.stars[static_cast<std::size_t>(i)].visits;
        x["key"]=Vector4i(static_cast<int>(s.sector.x),static_cast<int>(s.sector.y),static_cast<int>(s.sector.z),static_cast<int>(s.slot));
        x["index"]=i<0 ? -2 : i; x["ours"]=false; x["call"]=star_text(s.call); x["name"]=i<0 ? String() : star_text(w.stars[static_cast<std::size_t>(i)].name);
        x["letter"]=String::chr(new_star_letters[static_cast<std::size_t>(s.kind)]); x["heat_k"]=s.temperature_k; x["light"]=s.light; x["radius"]=s.radius;
        x["ly"]=ly; x["years"]=star_years(ly,core_.sail_share(i<0 ? 0 : i)); x["at"]=Vector3(s.x-here[0],s.y-here[1],s.z-here[2]); x["dips"]=dips; x["visits"]=visits;
        x["pointed"]=i>=0 && (core_.new_worlds().kin.star==i || std::any_of(w.stars.begin(),w.stars.end(),[&](const auto& p) {return p.worlds.kin.star==i;}));      // another people showed the way to it
        x["found"]=visits>0 ? w.stars[static_cast<std::size_t>(i)].worlds.found : dips; x["more"]=visits==0 && dips<std::min(s.worlds,star_dips_most);
        x["blocker"]=star_text(core_.star_blocker(i<0 ? static_cast<int>(w.stars.size()) : i));
        all.push_back(x);
    }
    d["stars"]=all;
    return d;
}
// One long look at it. steady: nothing (else) passes in front.
Dictionary EverwardSim::get_star_light(const Vector4i& star) const {
    using namespace everward::simulation;
    Dictionary d;
    if (!core_.stars_open()) return d;
    const auto s=star_of(core_.star_sky(),star_sector_of(star),static_cast<unsigned>(star.w));
    if (!s) return d;
    const int i=star_index(core_.stars(),s->sector,s->slot),n=i<0 ? 0 : core_.stars().stars[static_cast<std::size_t>(i)].dips;
    const auto light=star_light(*s,n); PackedFloat32Array out; out.resize(static_cast<int64_t>(light.size()));
    for (std::size_t k=0;k<light.size();++k) out.set(static_cast<int64_t>(k),static_cast<float>(light[k]));
    d["light"]=out; d["dips"]=n; d["steady"]=n>=std::min(s->worlds,star_dips_most);
    return d;
}
double EverwardSim::get_star_sharp(const Vector4i& star,double times) const {
    using namespace everward::simulation;
    if (!core_.stars_open() || !std::isfinite(times) || times<star_times_least || times>star_times_most) return 0.0;
    const auto s=star_of(core_.star_sky(),star_sector_of(star),static_cast<unsigned>(star.w));
    if (!s) return 0.0;
    const int i=star_index(core_.stars(),s->sector,s->slot);
    const int n=i<0 ? 0 : core_.stars().stars[static_cast<std::size_t>(i)].dips;
    return n>=std::min(s->worlds,star_dips_most) ? 0.0 : star_sharp(star_light(*s,n),times,star_dip(*s,n).depth);
}
bool EverwardSim::mark_star(const Vector4i& star,double times) {return star.w>=0 && core_.mark_star(star_sector_of(star),static_cast<unsigned>(star.w),times);}
bool EverwardSim::make_sail_part() {return core_.make_sail_part();}
bool EverwardSim::cross_to_star(int64_t to) {return to>=-1 && to<static_cast<int64_t>(everward::simulation::stars_most) && core_.cross_to_star(static_cast<int>(to));}
bool EverwardSim::name_star(int64_t i,const String& name) {return i>=0 && i<static_cast<int64_t>(everward::simulation::stars_most) && core_.name_star(static_cast<int>(i),name.utf8().get_data());}
Dictionary EverwardSim::get_new_worlds() const {
    using namespace everward::simulation;
    Dictionary d;
    d["open"]=core_.sky_open();
    if (!core_.sky_open()) return d;
    const auto& w=core_.new_worlds(); const auto& now=core_.new_now();
    const auto text=[](const std::string& s) {return String::utf8(s.c_str());};
    d["looked"]=w.any(); d["found"]=w.found; d["most"]=static_cast<int64_t>(new_worlds_most(w.seed)); d["near_sun"]=core_.near_sun(); d["our_sun"]=core_.stars().home(); d["sun"]=sun_told(core_.stars(),core_.star_sky(),core_.stars().at); d["blocker"]=text(core_.sky_blocker());
    d["stage"]=text(w.stage); d["home"]=w.home(); d["there"]=w.there(); d["at"]=w.at; d["left_s"]=w.left_s; d["aboard"]=w.aboard; d["site"]=w.site; d["landed"]=core_.all_worlds(&NewWorlds::landed); d["known"]=core_.all_worlds(&NewWorlds::known); d["green"]=core_.all_worlds(&NewWorlds::green); d["forests"]=core_.all_worlds(&NewWorlds::forests); d["green_seas"]=core_.all_worlds(&NewWorlds::green_seas); d["living_seas"]=core_.all_worlds(&NewWorlds::living_seas); d["found_all"]=core_.all_worlds([](const NewWorlds& x) {return x.found;});
    d["mills"]=core_.all_worlds(&NewWorlds::mills); d["lakes"]=core_.all_worlds([](const NewWorlds& x) {return new_lakes(x);}); d["thawed"]=core_.all_worlds(&NewWorlds::thawed); d["charted"]=core_.all_worlds(&NewWorlds::charted); d["charted_at"]=swarm_mapped;
    d["lander"]=text(w.lander); d["fall_s"]=w.fall_s; d["fall_all_s"]=world_fall_s; d["fall_m"]=world_fall_m(w.fall_s); d["down"]=w.down();
    d["iron_kg"]=core_.world_iron_kg(); d["own_iron_kg"]=core_.iron_kg(); d["lander_iron_kg"]=new_lander_iron_kg; d["gas_kg"]=core_.inventory_kg(propellant_lot);
    if (const auto* big=core_.carrier()) {      // as the view of a hull reads it
        Dictionary e; Array built; for (const int k : big->built) built.push_back(k);
        e["name"]=text(big->name); e["form"]=big->form; e["built"]=built; e["orders"]=Array(); e["work"]=0.0; e["way_s"]=0.0; e["ships"]=core_.ships_in_halls(core_.works().station.great.away);
        const auto berth=great_berth(static_cast<std::size_t>(core_.works().station.great.away)); const auto three=[](const Way& v) {return Vector3(v[0],v[1],v[2]);};
        e["berth"]=Transform3D(Basis(three(berth.axes[0]),three(berth.axes[1]),three(berth.axes[2])),three(berth.at));
        d["carrier"]=e;
    }
    const auto& ours=core_.our_worlds(); Array woken; for (const auto& c:ours.colonies) woken.push_back(c.answered);
    d["woken"]=woken; d["houses"]=std::count_if(ours.colonies.begin(),ours.colonies.end(),[](const auto& c) {return c.seen(0);});
    // Other Peoples Mk I (docs/OTHER_PEOPLES_MK1.md)
    d["kins"]=core_.all_worlds([](const NewWorlds& x) {return static_cast<int>(x.kin.answered);}); d["kins_seen"]=core_.all_worlds([](const NewWorlds& x) {return static_cast<int>(x.kin.seen(0));}); d["kins_right"]=core_.all_worlds([](const NewWorlds& x) {return static_cast<int>(x.kin.read_right());});
    d["kin_hidden"]=!new_sun_of(w.seed).ours && kin_at(w.seed).at.world>=w.found;      // they lived on a world here that nobody has found yet
    if (!w.there() || w.site<0) return d;
    if (w.at_kin()) {
        const auto& k=kin_at(w.seed); const auto& q=w.kin; const auto& n=now.kin; const auto& ground=new_place_of(w).ground;
        const auto at=[&](const std::array<double,2>& p) {return Vector3(p[0],new_height(ground,p[0],p[1]),p[1]);};
        Dictionary h;
        h["at"]=at(kin_spot(k,0)); h["likeness"]=at(kin_spot(k,1)); h["marks"]=at(kin_spot(k,2)); h["caller"]=at(k.at.ends[static_cast<std::size_t>(k.caller)]); h["turn"]=k.at.turn;
        h["seed"]=static_cast<int64_t>(new_place_of(w).facts.seed); h["body"]=String(kin_body_ids[static_cast<std::size_t>(k.body)]); h["build"]=String(kin_build_ids[static_cast<std::size_t>(k.build)]); h["tale"]=String(kin_tale_ids[static_cast<std::size_t>(k.tale)]); h["row_kind"]=String(kin_row_ids[static_cast<std::size_t>(k.row_kind)]);
        h["way"]=String(kin_way_ids[static_cast<std::size_t>(k.way)]); h["arms"]=k.arms; h["legs"]=k.legs; h["tall_m"]=k.tall_m; h["gravity_g"]=k.gravity_g; h["air_bar"]=k.air_bar; h["light"]=k.light;
        Array looks, all, row; for (const double v:q.look_s) looks.push_back(v/colony_look_s);
        const auto b=n.near && n.taps==0 && q.greeted>0 && !q.answered ? row_beat(k.row,k.gap,n.play_s) : ColonyBeat{};
        for (std::size_t i=0;i<kin_numbers;++i) {all.push_back(k.row[i]); row.push_back(static_cast<int>(i)<b.number && static_cast<int>(i)!=k.gap ? k.row[i] : 0);}      // row: only what was heard, and 0 for what was left out
        h["looks"]=looks; h["numbers"]=all; h["row"]=row; h["number"]=b.number; h["beat"]=b.beat; h["on"]=b.on; h["gap"]=b.number==k.gap;
        h["look"]=n.look; h["near"]=n.near; h["greeted"]=q.greeted; h["wrong"]=q.wrong; h["right"]=q.read_right(); h["answered"]=q.answered; h["quiet_s"]=n.quiet_s; h["taps"]=n.taps; h["tries"]=n.tries; h["last"]=n.last;
        h["star"]=q.star<0 ? Dictionary() : sun_told(core_.stars(),core_.star_sky(),q.star);
        d["kin"]=h;
    }
    if (const int who=w.people(); who>=0) {      // docs/LOST_COLONIES_MK1.md
        const auto k=static_cast<std::size_t>(who); const auto& c=colony_place(w.seed,k); const auto& q=w.colonies[k]; const auto& n=now.colony; const auto& ground=new_place_of(w).ground;
        const auto at=[&](double x,double z) {return Vector3(x,new_height(ground,x,z),z);};
        Dictionary h; Array ends, hear;
        h["people"]=String(std::string(species_v1[k].id).c_str()); h["told"]=core_.colony_told(k); h["at"]=at(c.x,c.z); h["turn"]=c.turn; h["guest"]=at(c.guest[0],c.guest[1]);
        for (const auto& e:c.ends) ends.push_back(at(e[0],e[1]));
        for (const double v:q.hear_s) hear.push_back(v/colony_hear_s);
        h["ends"]=ends; h["hear"]=hear; h["house"]=q.look_s[0]/colony_look_s; h["guest_look"]=q.look_s[1]/colony_look_s; h["answered"]=q.answered; h["both"]=w.colonies[0].answered && w.colonies[1].answered;
        h["alive"]=q.heard(static_cast<std::size_t>(c.alive)) ? c.alive : -1;      // nobody knows which before it was heard
        h["look"]=n.look; h["end"]=n.end; h["talking"]=n.talking; h["taps"]=n.taps; h["tries"]=n.tries; h["last"]=n.last; h["step"]=species_v1[k].count_base;
        const auto b=n.talking && n.taps==0 && !q.answered ? colony_beat(c,n.play_s) : ColonyBeat{};
        h["number"]=b.number; h["beat"]=b.beat; h["on"]=b.on; h["gap"]=b.number==c.gap; Array row; for (int q2=0;q2<static_cast<int>(colony_row);++q2) row.push_back(q2<b.number && q2!=c.gap ? c.row[static_cast<std::size_t>(q2)] : 0);      // only what was heard, and 0 for what was left out
        h["row"]=row;
        d["colony"]=h;
    }
    const auto& p=new_place_of(w); const auto& s=w.worlds[static_cast<std::size_t>(w.at)].sites[static_cast<std::size_t>(w.site)];
    d["light_in_s"]=w.lander=="waiting" ? new_light_in_s(p.facts,static_cast<std::size_t>(w.site),core_.world_time_s()) : 0.0;
    d["rover"]=Vector3(s.rover.x,new_height(p.ground,s.rover.x,s.rover.z),s.rover.z); d["rover_yaw"]=s.rover.yaw; d["rover_mps"]=s.rover.mps; d["lamp"]=s.rover.lamp;
    const auto& diver=s.sea.diver; d["diving"]=diver.in; d["can_dive"]=core_.dive_blocker().empty(); d["diver"]=Vector3(diver.x,diver.y,diver.z); d["diver_yaw"]=diver.yaw; d["diver_mps"]=diver.mps; d["water_m"]=diver.made ? -new_height(p.ground,diver.x,diver.z) : 0.0;
    d["stopped"]=text(now.stopped); d["still_s"]=now.still_s; d["target"]=now.target; d["reading"]=now.reading<0 ? String() : String(new_reading_ids[static_cast<std::size_t>(now.reading)]);
    Dictionary readings; Array sights;
    for (std::size_t i=0;i<s.readings.size();++i) readings[String(new_reading_ids[i])]=s.readings[i]/new_read_s;
    for (const double v:s.sights) sights.push_back(v/new_look_s);
    d["readings"]=readings; d["sights"]=sights; d["site_known"]=s.known(); d["site_most"]=new_notes_most; d["deep_m"]=new_deep_m; d["roam_m"]=new_roam_m;
    return d;
}
// One that was found. What only somebody who was there can know is left out until then.
Dictionary EverwardSim::get_new_world(int64_t i) const {
    using namespace everward::simulation;
    Dictionary d;
    const auto& n=core_.new_worlds();
    if (i<0 || i>=n.found) return d;
    const auto text=[](const std::string& s) {return String::utf8(s.c_str());};
    const auto f=core_.new_facts(static_cast<int>(i)); const auto& w=n.worlds[static_cast<std::size_t>(i)];
    d["index"]=i; d["address"]=text(f.address); d["call"]=text(f.call); d["name"]=text(w.name); d["visits"]=w.visits; d["kind"]=String(new_kind_ids[static_cast<std::size_t>(f.kind)]);
    d["orbit_au"]=f.orbit_au; d["true_au"]=f.orbit_au*std::sqrt(new_sun_of(n.seed).light); d["light"]=f.light; d["year_s"]=f.year_s; d["year_from"]=f.year_from; d["radius_km"]=f.radius_km; d["hue"]=f.hue; d["tone"]=f.tone; d["has_air"]=f.air(); d["parent"]=f.parent;
    d["need_gas_kg"]=core_.new_gas_kg(static_cast<int>(i)); d["way_s"]=core_.new_trip_s(static_cast<int>(i),n.at==i ? core_.works().station.great.away : -1); d["blocker"]=text(core_.new_blocker(static_cast<int>(i)));
    if (core_.stars().home()) {      // docs/GREAT_SHIPS_MK1.md: or aboard one of these
        Array great;
        const auto& ships=core_.works().station.great.ships;
        for (std::size_t k=0;k<ships.size();++k) if (ships[k].home()) {
            const int g=static_cast<int>(k); Dictionary e;
            e["ship"]=g; e["name"]=text(ships[k].name); e["way_s"]=core_.new_trip_s(static_cast<int>(i),g); e["blocker"]=text(core_.new_blocker(static_cast<int>(i),g)); e["ships"]=core_.ships_in_halls(g); e["landers"]=core_.landers_wanted(static_cast<int>(i),g);
            great.push_back(e);
        }
        d["great"]=great;
    }
    if (new_sun_of(n.seed).ours) for (std::size_t k=0;k<colony_count;++k) if (core_.colony_told(k) && f.kind==colony_kinds[k] && colony_place(n.seed,k).world==i) {
        d["people"]=String(std::string(species_v1[k].id).c_str()); d["people_site"]=colony_place(n.seed,k).site; d["people_woken"]=n.colonies[k].answered;
    }
    // From afar only that something on it is too even; from above also where.
    if (!new_sun_of(n.seed).ours) if (const auto& k=kin_at(n.seed); k.at.world==i) {d["kin"]=n.kin.answered; if (w.visits>0) d["kin_site"]=k.at.site;}
    if (w.visits<1) return d;
    d["charted"]=core_.new_worlds().worlds[static_cast<std::size_t>(i)].chart.share();
    d["day_s"]=f.day_s; d["tilt_deg"]=f.tilt_deg; d["gravity"]=f.gravity; d["air_bar"]=f.air_bar; d["carbon_bar"]=f.carbon_bar; d["mean_c"]=f.mean_c; d["sea"]=f.sea(); d["sea_share"]=f.sea_share;
    d["wind_mps"]=f.wind_mps; d["moons"]=f.moons; d["parent_deg"]=f.parent_deg; d["parent_up"]=f.parent_up; d["parent_way"]=f.parent_way; d["seed"]=static_cast<int64_t>(f.seed);
    d["thaw"]=f.thaw;
    if (const auto was=new_world_facts(n.seed,static_cast<std::size_t>(i)); warm_world(was)) {
        Dictionary q; const auto& h=w.warm;
        q["mills"]=w.mills(); q["full"]=warm_mills_full; q["most"]=warm_mills_most; q["rods"]=h.rods; q["freed"]=h.freed; q["thaw"]=h.thaw; q["open"]=h.open; q["cold_c"]=was.mean_c; q["risen"]=h.risen/double(warm_rise_min); q["cold_bar"]=was.air_bar; q["goal_c"]=warm_goal_c(was);
        d["warm"]=q;
    }
    Array sites;
    for (std::size_t k=0;k<new_site_count;++k) {
        Dictionary q; const auto& s=w.sites[k];
        q["form"]=String(new_form_ids[static_cast<std::size_t>(f.sites[k].form)]); q["lat_deg"]=f.sites[k].lat_deg; q["lon"]=f.sites[k].lon; q["mean_c"]=new_site_mean_c(f,k,core_.world_time_s());
        q["down"]=s.down; q["known"]=s.known(); q["most"]=new_notes_most; q["light"]=new_sun(f,k,core_.world_time_s()).up>0.0;
        q["green"]=grow_sum(s.grow).green/double(grow_cells); q["scanned"]=s.scanned; {const auto& all=sea_place(new_place_at(n,static_cast<std::size_t>(i),k),k); q["sea_green"]=all.squares>0 ? sea_sum(s.sea).green/double(all.squares) : 0.0;}
        q["light_in_s"]=s.down ? 0.0 : new_light_in_s(f,k,core_.world_time_s());
        q["blocker"]=n.there() && n.at==i ? text(core_.new_site_blocker(static_cast<int>(k))) : String();
        sites.push_back(q);
    }
    d["sites"]=sites;
    return d;
}
// Where the player is, or looks from above: the site's own sun and weather.
Dictionary EverwardSim::get_new_sky_at(double t, int64_t site) const {
    using namespace everward::simulation;
    Dictionary d; const auto& n=core_.new_worlds();
    if (n.at<0 || site<0 || site>=static_cast<int64_t>(new_site_count) || !std::isfinite(t) || t<0.0 || t>1e12) return d;
    const auto f=core_.new_facts(n.at); const auto k=static_cast<std::size_t>(site); const auto sun=new_sun(f,k,t); const auto w=new_weather(f,k,t);
    d["t_s"]=t; d["sun"]=Vector3(sun.east,sun.up,-sun.north); d["year"]=new_year(f,t); d["hour"]=new_hour(f,k,t); d["sun_lat"]=new_sun_lat(f,t); d["site_lat"]=f.sites[k].lat_deg*world_detail::pi/180.0;
    d["turn"]=world_detail::fract(t/f.day_s); d["cloud"]=w.cloud; d["wet"]=w.wet; d["dust"]=w.dust; d["wind_mps"]=w.wind_mps; d["wind_to"]=w.wind_to; d["air_c"]=w.air_c;
    return d;
}
Dictionary EverwardSim::get_new_sky() const {return get_new_sky_at(core_.world_time_s(),std::max(0,core_.new_worlds().site));}
Dictionary EverwardSim::get_new_ground_facts() const {
    using namespace everward::simulation;
    Dictionary d; const auto& n=core_.new_worlds();
    if (!n.there() || n.site<0) return d;
    const auto& g=new_place_of(n).ground;
    d["form"]=String(new_form_ids[static_cast<std::size_t>(g.form)]); d["sea"]=g.sea; d["lake"]=g.lake; d["basin"]=g.drop!=0.0 && !new_house(n.seed,n.at,n.site); d["dune_m"]=g.dune_m; d["dune_c"]=g.dune_c; d["dune_s"]=g.dune_s; d["crack"]=g.crack; d["seed"]=static_cast<int64_t>(g.seed);
    return d;
}
PackedFloat32Array EverwardSim::get_new_sights() const {   // kind, x, y, z, turn, size, how wide its foot is
    PackedFloat32Array out; const auto& n=core_.new_worlds();
    if (!n.there() || n.site<0) return out;
    for (const auto& t:everward::simulation::new_place_of(n).sights) for (const double v:{double(t.kind),t.x,t.y,t.z,t.turn,t.size,everward::simulation::new_sight_stem_m(t)}) out.push_back(static_cast<float>(v));
    return out;
}
PackedFloat32Array EverwardSim::get_new_ground(PackedVector2Array places) const {
    PackedFloat32Array out; const auto& n=core_.new_worlds();
    if (!n.there() || n.site<0) return out;
    const auto& g=everward::simulation::new_place_of(n).ground; out.resize(places.size());
    const Vector2* at=places.ptr(); float* p=out.ptrw();
    for (int64_t i=0;i<places.size();++i) p[i]=static_cast<float>(everward::simulation::new_height(g,at[i].x,at[i].y));
    return out;
}
PackedFloat32Array EverwardSim::get_new_stones(Rect2 part) const {   // x, z, size, turn
    PackedFloat32Array out; const auto& n=core_.new_worlds();
    if (!n.there() || n.site<0 || !(part.size.x>=0.0f && part.size.x<=2000.0f && part.size.y>=0.0f && part.size.y<=2000.0f && std::abs(part.position.x)<1e5f && std::abs(part.position.y)<1e5f)) return out;
    const auto all=everward::simulation::new_stones(everward::simulation::new_place_of(n).ground,part.position.x,part.position.y,part.position.x+part.size.x,part.position.y+part.size.y);
    out.resize(static_cast<int64_t>(all.size()*4)); float* p=out.ptrw();
    for (const auto& t:all) for (const double v:{t.x,t.z,t.size,t.turn}) *p++=static_cast<float>(v);
    return out;
}
Array EverwardSim::get_new_patch(Vector2 corner, int64_t across, int64_t down, double cell, double hole_m) const {
    const auto& n=core_.new_worlds();
    if (!n.there() || n.site<0) return Array();
    const auto& g=everward::simulation::new_place_of(n).ground;
    return land_patch([&g](double x,double z) {return everward::simulation::new_height(g,x,z);},corner,across,down,cell,hole_m);
}
// Some rows of the land as a picture: height, metres inland, how deep in a crack. By rows, so that no frame waits for all of it.
PackedFloat32Array EverwardSim::get_new_map(int64_t size, double cell, int64_t from, int64_t rows) const {
    using namespace everward::simulation;
    PackedFloat32Array out; const auto& n=core_.new_worlds();
    if (!n.there() || n.site<0 || size<2 || size>1024 || !(cell>=0.1 && cell<=100.0) || from<0 || rows<1 || from+rows>size) return out;
    const auto& g=new_place_of(n).ground;
    out.resize(size*rows*4); float* p=out.ptrw();
    for (int64_t j=from;j<from+rows;++j) for (int64_t i=0;i<size;++i) {
        const double x=(static_cast<double>(i)+0.5-0.5*static_cast<double>(size))*cell,z=(static_cast<double>(j)+0.5-0.5*static_cast<double>(size))*cell;
        *p++=static_cast<float>(new_height(g,x,z)); *p++=g.lake ? static_cast<float>(std::clamp(8.0*new_height(g,x,z),-4000.0,4000.0)) : g.sea ? static_cast<float>(std::clamp(new_coast_z(g,x)-z,-4000.0,4000.0)) : 4000.0f;
        *p++=g.crack>0.0 ? static_cast<float>(new_crack(g,x,z)) : 0.0f; *p++=1.0f;
    }
    return out;
}
// The two pictures of the sky: x, y, how bright, its colour. Nothing says which one moved.
Array EverwardSim::get_sky_plates() const {
    Array out; const auto& n=core_.new_worlds();
    if (!n.any() || n.found>=static_cast<int>(everward::simulation::new_world_count)) return out;
    const auto plate=everward::simulation::new_sky_plate(n.seed,n.found);
    for (int second=0;second<2;++second) {
        PackedFloat32Array a;
        // The one that matters is not put first.
        for (std::size_t k=plate.stars.size();k-->0;) {
            const auto& t=plate.stars[(k+7)%plate.stars.size()];
            if ((t.what==3 && second==1) || (t.what==4 && second==0)) continue;
            const bool moved=t.what==1 && second==1;
            for (const double v:{moved ? plate.to_x : t.x,moved ? plate.to_y : t.y,t.bright*(t.what==2 && second==0 ? 0.35 : 1.0),t.hue}) a.push_back(static_cast<float>(v));
        }
        out.push_back(a);
    }
    return out;
}
// Somewhere in this circle it moves. A better eye can ask for a smaller one; the middle of it says nothing.
Vector3 EverwardSim::get_sky_hint(double radius) const {
    const auto& n=core_.new_worlds();
    if (!n.any() || n.found>=static_cast<int>(everward::simulation::new_world_count) || !(radius>=0.05 && radius<=1.0)) return Vector3();
    const auto plate=everward::simulation::new_sky_plate(n.seed,n.found); const double turn=6.283*plate.stars[0].hue, off=0.55*(radius-0.04);
    return Vector3(static_cast<float>(0.5*(plate.stars[0].x+plate.to_x)+off*std::cos(turn)),static_cast<float>(0.5*(plate.stars[0].y+plate.to_y)+off*std::sin(turn)),static_cast<float>(radius));
}
bool EverwardSim::open_sky() {return core_.open_sky();}
bool EverwardSim::mark_sky(Vector2 at) {return core_.mark_sky(at.x,at.y);}
bool EverwardSim::cross_to_new_world(int64_t i, int64_t great) {return i>=0 && i<64 && great>=-1 && great<64 && core_.cross_to_new(static_cast<int>(i),static_cast<int>(great));}
bool EverwardSim::go_to_new_site(int64_t site) {return site>=0 && site<64 && core_.go_to_new_site(static_cast<int>(site));}
bool EverwardSim::hold_new_lander() {return core_.hold_new_lander();}
bool EverwardSim::leave_new_site() {return core_.leave_new_site();}
bool EverwardSim::name_new_world(int64_t i, String name) {return i>=0 && i<64 && core_.name_new_world(static_cast<int>(i),std::string(name.utf8().get_data()));}
bool EverwardSim::light_new_lamp(bool on) {return core_.light_new_lamp(on);}
// Growing Mk I (docs/GROWING_MK1.md): how one place stands, from anywhere.
Dictionary EverwardSim::get_growth(int64_t world, int64_t site) const {
    using namespace everward::simulation;
    Dictionary d; const auto& n=core_.new_worlds();
    if (world<0 || world>=n.found || site<0 || site>=static_cast<int64_t>(new_site_count)) return d;
    const auto k=static_cast<std::size_t>(site); const auto& s=n.worlds[static_cast<std::size_t>(world)].sites[k]; const auto& g=s.grow; const auto sum=grow_sum(g);
    d["can"]=grow_world(core_.new_facts(static_cast<int>(world))); d["samples"]=static_cast<int64_t>(g.samples.size()); d["samples_most"]=grow_samples; d["lifeless"]=g.lifeless(); d["sown"]=g.sown();
    d["packs"]=g.packs; d["packs_most"]=grow_packs_most; d["step"]=g.step; d["minutes"]=g.sown() ? g.step-g.began : int64_t(0);
    d["green"]=sum.green; d["grass"]=sum.grass; d["wood"]=sum.wood; d["mixed"]=sum.mixed; d["forest"]=sum.wood>=grow_forest; d["forest_at"]=grow_forest; d["cells"]=grow_cells;
    d["sick_step"]=g.sick_step; d["sick"]=g.sick_kind<0 ? String() : String(grow_seed_ids[static_cast<std::size_t>(g.sick_kind)]); d["sick_lost"]=g.sick_lost; d["scanned"]=s.scanned;
    if (s.scanned>=1.0) {   // what only somebody who has seen all of it can tell
        const auto p=new_place_now(n,static_cast<std::size_t>(world),k); Array all;
        for (const auto& t:p.sights) {Dictionary q; q["kind"]=String(new_sight_ids[static_cast<std::size_t>(t.kind)]); q["x"]=t.x; q["z"]=t.z; all.push_back(q);}
        d["finds"]=all;
        if (grow_world(p.facts)) {const auto& q=grow_place(p,k); int good=0; for (std::size_t c=0;c<q.can.size();++c) good+=int(q.can[c]==1 && q.wet[c]>=grow_needs[seed_grass].wet); d["good_ground"]=good/double(grow_cells);}
    }
    return d;
}
// The square under the rover, and which seed would take in it.
Dictionary EverwardSim::get_growth_here() const {
    using namespace everward::simulation;
    Dictionary d; const auto* s=core_.new_here();
    if (!s) return d;
    const auto& n=core_.new_worlds(); const auto p=new_place_now(n); const auto k=static_cast<std::size_t>(n.site);
    d=get_growth(n.at,n.site); d["sample_share"]=core_.new_now().sample_s/grow_sample_s; d["sample_due"]=new_sample_due(p,*s); d["apart_m"]=grow_apart_m; d["cell_m"]=grow_cell_m; d["wide"]=grow_wide;
    Array near; for (const auto& a:s->grow.samples) near.push_back(Vector2(a[0],a[1])); d["sampled"]=near;
    Array knows, why;
    const auto text=[](const std::string& t) {return String::utf8(t.c_str());};
    for (int i=0;i<grow_seeds;++i) {knows.push_back(text(core_.seed_blocker(i))); why.push_back(text(core_.sow_blocker(i)));}
    d["knows"]=knows; d["why"]=why;
    const int at=grow_cell_of(s->rover.x,s->rover.z); d["cell"]=at;
    if (at>=0 && grow_world(p.facts)) {
        d["wet"]=grow_wet(grow_place(p,k),s->grow,at%grow_wide-grow_half,at/grow_wide-grow_half);
        const GrowCell c=s->grow.sown() ? s->grow.cells[static_cast<std::size_t>(at)] : GrowCell{};
        Array have; for (int i=0;i<grow_seeds;++i) have.push_back(c.at(i)); d["have"]=have; d["soil"]=c.soil();
    }
    return d;
}
// Eight bytes for each square: the five that grow, the soil, how damp it is, and whether anything could grow there.
PackedByteArray EverwardSim::get_growth_map() const {
    using namespace everward::simulation;
    PackedByteArray out; const auto* s=core_.new_here(); const auto& n=core_.new_worlds();
    if (!s || !grow_world(new_place_now(n).facts)) return out;
    const auto& q=grow_place(new_place_of(n),static_cast<std::size_t>(n.site));
    out.resize(grow_cells*8); auto* b=out.ptrw();
    for (std::size_t c=0;c<static_cast<std::size_t>(grow_cells);++c) {
        for (int i=0;i<6;++i) *b++=s->grow.sown() ? static_cast<uint8_t>(std::lround(s->grow.cells[c].at(i)*255.0)) : 0;
        *b++=static_cast<uint8_t>(std::lround(q.wet[c]*255.0)); *b++=static_cast<uint8_t>(q.can[c]);
    }
    return out;
}
PackedFloat32Array EverwardSim::get_growth_trees(int64_t from_i, int64_t from_j, int64_t wide) const {   // kind, x, y, z, size, turn
    using namespace everward::simulation;
    PackedFloat32Array out; const auto* s=core_.new_here();
    if (!s || !s->grow.sown() || wide<1 || wide>grow_wide || std::abs(from_i)>grow_wide || std::abs(from_j)>grow_wide) return out;
    const auto& p=new_place_of(core_.new_worlds()); std::vector<GrowTree> all;
    for (int64_t j=from_j;j<from_j+wide;++j) for (int64_t i=from_i;i<from_i+wide;++i) grow_trees(p,s->grow,static_cast<int>(i),static_cast<int>(j),all);
    for (const auto& t:all) for (const double v:{double(t.kind),t.x,new_height(p.ground,t.x,t.z),t.z,t.size,t.turn}) out.push_back(static_cast<float>(v));
    return out;
}
// The nearest square this seed would take in, or none.
PackedVector2Array EverwardSim::get_growth_next(int64_t seed) const {
    using namespace everward::simulation;
    PackedVector2Array out; const auto* s=core_.new_here();
    if (!s || seed<0 || seed>=grow_seeds || !core_.seed_blocker(static_cast<int>(seed)).empty()) return out;
    const auto& n=core_.new_worlds(); const auto p=new_place_now(n); const auto k=static_cast<std::size_t>(n.site);
    if (!grow_blocker(p,k,s->grow,static_cast<int>(seed),s->rover.x,s->rover.z,core_.world_time_s()).empty()) {
        if (!grow_world(p.facts) || !s->grow.lifeless() || s->grow.packs<1 || new_site_mean_c(p.facts,k,core_.world_time_s())<grow_needs[static_cast<std::size_t>(seed)].c0) return out;
    } else {out.push_back(Vector2(s->rover.x,s->rover.z)); return out;}
    double least=1e18; Vector2 best;
    for (int j=-grow_half;j<=grow_half;++j) for (int i=-grow_half;i<=grow_half;++i) {
        const double x=grow_mid(i),z=grow_mid(j),d=std::hypot(x-s->rover.x,z-s->rover.z);
        if (d<least && grow_blocker(p,k,s->grow,static_cast<int>(seed),x,z,core_.world_time_s()).empty()) {least=d; best=Vector2(x,z);}
    }
    if (least<1e17) out.push_back(best);
    return out;
}
// Warming Mk I (docs/WARMING_MK1.md): the mills of this place, and whether another could stand ahead of the rover.
Dictionary EverwardSim::get_mills() const {
    using namespace everward::simulation;
    Dictionary d; const auto* s=core_.new_here(); const auto& n=core_.new_worlds();
    if (!s || !warm_world(new_place_of(n).facts)) return d;
    const auto now=grow_step_at(core_.world_time_s()); const auto text=[](const std::string& t) {return String::utf8(t.c_str());};
    Array at; for (const auto& m:s->mills.at) at.push_back(Vector2(m.x,m.z));
    const int sets=s->mills.sets(now);
    d["at"]=at; d["sets"]=sets; d["sets_most"]=warm_sets_most; d["next_s"]=sets>=warm_sets_most ? 0.0 : (s->mills.from+(sets+1)*warm_set_min)*grow_step_s-core_.world_time_s(); d["apart_m"]=warm_apart_m;
    d["why"]=text(core_.mill_blocker());
    // The nearest place where one could stand, whether or not its parts are ready.
    const auto* const house=new_house(n.seed,n.at,n.site); const auto& p=new_place_of(n); const int all=n.worlds[static_cast<std::size_t>(n.at)].mills(); double least=1e18; Vector2 best;
    for (int j=-21;j<=21;++j) for (int i=-21;i<=21;++i) {
        const double x=i*20.0+10.0,z=j*20.0+10.0,far=std::hypot(x-s->rover.x,z-s->rover.z);
        if (far<least && warm_ground_blocker(p,s->mills,all,x,z,house).empty()) {least=far; best=Vector2(x,z);}
    }
    if (least<1e17) d["next"]=best;
    return d;
}
bool EverwardSim::build_mill() {return core_.build_mill();}
bool EverwardSim::sow_seed(int64_t seed) {return seed>=0 && seed<64 && core_.sow(static_cast<int>(seed));}
// Seas Mk I (docs/SEAS_MK1.md), told in the same words as what grows on land.
Dictionary EverwardSim::get_sea(int64_t world, int64_t site) const {
    using namespace everward::simulation;
    Dictionary d; const auto& n=core_.new_worlds();
    if (world<0 || world>=n.found || site<0 || site>=static_cast<int64_t>(new_site_count)) return d;
    const auto k=static_cast<std::size_t>(site); const auto& g=n.worlds[static_cast<std::size_t>(world)].sites[k].sea; const auto sum=sea_sum(g); const auto& p=new_place_at(n,static_cast<std::size_t>(world),k);
    d["can"]=sea_world(p,k) && new_lake_full(n,static_cast<std::size_t>(world)); d["lake"]=p.ground.lake; d["rising"]=p.ground.lake && !new_lake_full(n,static_cast<std::size_t>(world)); d["samples"]=static_cast<int64_t>(g.samples.size()); d["samples_most"]=grow_samples; d["lifeless"]=g.lifeless(); d["sown"]=g.sown(); d["packs"]=g.packs; d["packs_most"]=grow_packs_most; d["step"]=g.step; d["minutes"]=g.sown() ? g.step-g.began : int64_t(0);
    d["fed"]=sum.fed; d["green"]=sum.green; d["kelp"]=sum.kelp; d["reef"]=sum.reef; d["swimmers"]=sum.swimmers; d["rotten"]=sum.rotten; d["blooms"]=g.blooms; d["living"]=sum.swimmers>=sea_alive; d["living_at"]=sea_alive; d["squares"]=sea_place(p,k).squares;
    return d;
}
Dictionary EverwardSim::get_sea_here() const {
    using namespace everward::simulation;
    Dictionary d; const auto* s=core_.new_here();
    if (!s) return d;
    const auto& n=core_.new_worlds(); const auto& p=new_place_of(n); const auto k=static_cast<std::size_t>(n.site); const auto& g=s->sea;
    d=get_sea(n.at,n.site); d["sample_share"]=g.diver.in ? core_.new_now().sample_s/grow_sample_s : 0.0; d["sample_due"]=g.diver.in && sea_sample_due(p,k,g); d["apart_m"]=grow_apart_m;
    Array near,knows,why,have; for (const auto& a:g.samples) near.push_back(Vector2(a[0],a[1]));
    for (int i=0;i<sea_seeds;++i) {knows.push_back(String::utf8(core_.sea_seed_blocker(i).c_str())); why.push_back(String::utf8(core_.sea_sow_blocker(i).c_str()));}
    d["sampled"]=near; d["knows"]=knows; d["why"]=why;
    const int at=g.diver.made ? grow_cell_of(g.diver.x,g.diver.z) : -1; d["cell"]=at;
    if (at>=0) {
        const GrowCell c=g.sown() ? g.cells[static_cast<std::size_t>(at)] : GrowCell{};
        for (int i=0;i<sea_seeds;++i) have.push_back(c.at(i)); d["have"]=have; d["rot"]=c.at(5); d["deep_m"]=sea_place(p,k).deep[static_cast<std::size_t>(at)];
        d["light"]=sea_light(sea_place(p,k).deep[static_cast<std::size_t>(at)]); d["runoff"]=sea_runoff(s->grow,sea_place(p,k),at%grow_wide-grow_half,at/grow_wide-grow_half);
    }
    return d;
}
// Eight bytes for each square: the five that live, the rot, how deep it is in fifths of a metre, and whether it is sea.
PackedByteArray EverwardSim::get_sea_map() const {
    using namespace everward::simulation;
    PackedByteArray out; const auto* s=core_.new_here(); const auto& n=core_.new_worlds();
    if (!s || !sea_world(new_place_of(n),static_cast<std::size_t>(n.site))) return out;
    const auto& q=sea_place(new_place_of(n),static_cast<std::size_t>(n.site));
    out.resize(grow_cells*8); auto* b=out.ptrw();
    for (std::size_t c=0;c<static_cast<std::size_t>(grow_cells);++c) {
        for (int i=0;i<6;++i) *b++=s->sea.sown() ? static_cast<uint8_t>(std::lround(s->sea.cells[c].at(i)*255.0)) : 0;
        *b++=static_cast<uint8_t>(std::lround(std::clamp(q.deep[c]*5.0,0.0,255.0))); *b++=static_cast<uint8_t>(q.can[c]);
    }
    return out;
}
PackedFloat32Array EverwardSim::get_sea_plants(int64_t from_i, int64_t from_j, int64_t wide) const {   // kind, x, y, z, size, turn
    using namespace everward::simulation;
    PackedFloat32Array out; const auto* s=core_.new_here();
    if (!s || !s->sea.sown() || wide<1 || wide>grow_wide || std::abs(from_i)>grow_wide || std::abs(from_j)>grow_wide) return out;
    const auto& p=new_place_of(core_.new_worlds()); std::vector<GrowTree> all;
    for (int64_t j=from_j;j<from_j+wide;++j) for (int64_t i=from_i;i<from_i+wide;++i) sea_plants(p,s->sea,static_cast<int>(i),static_cast<int>(j),all);
    for (const auto& t:all) for (const double v:{double(t.kind),t.x,new_height(p.ground,t.x,t.z),t.z,t.size,t.turn}) out.push_back(static_cast<float>(v));
    return out;
}
// The nearest square it would take in, or none.
PackedVector2Array EverwardSim::get_sea_next(int64_t seed) const {
    using namespace everward::simulation;
    PackedVector2Array out; const auto* s=core_.new_here();
    if (!s || seed<0 || seed>=sea_seeds || !s->sea.diver.made || !s->sea.lifeless() || s->sea.packs<1 || !core_.sea_seed_blocker(static_cast<int>(seed)).empty()) return out;
    const auto& n=core_.new_worlds(); const auto p=new_place_now(n); const auto k=static_cast<std::size_t>(n.site); const auto& d=s->sea.diver; const double t=core_.world_time_s();
    // Iron would take nearly anywhere, so it is asked for where there is little of it, in shallow water.
    const auto good=[&](double x,double z) {
        if (!sea_blocker(p,k,s->sea,static_cast<int>(seed),x,z,t).empty()) return false;
        const auto at=static_cast<std::size_t>(grow_cell_of(x,z));
        return seed!=sea_iron || ((!s->sea.sown() || s->sea.cells[at].at(sea_iron)<0.20) && sea_place(p,k).deep[at]<=12.0F);
    };
    if (good(d.x,d.z)) {out.push_back(Vector2(d.x,d.z)); return out;}
    double least=1e18; Vector2 best;
    for (int j=-grow_half;j<=grow_half;++j) for (int i=-grow_half;i<=grow_half;++i) {
        const double x=grow_mid(i),z=grow_mid(j),far=std::hypot(x-d.x,z-d.z);
        if (far<least && good(x,z)) {least=far; best=Vector2(x,z);}
    }
    if (least<1e17) out.push_back(best);
    return out;
}
bool EverwardSim::sow_sea(int64_t seed) {return seed>=0 && seed<64 && core_.sow_sea(static_cast<int>(seed));}
bool EverwardSim::dive(bool in) {return core_.dive(in);}
bool EverwardSim::scan_new_site(int64_t world, int64_t site, double share) {return world>=0 && world<64 && site>=0 && site<64 && core_.scan_new_site(static_cast<int>(world),static_cast<int>(site),share);}
bool EverwardSim::tap_at_colony() {return core_.tap_at_colony();}
String EverwardSim::call_kin(int64_t way) {
    static constexpr std::array<const char*,5> heard{{"","yes","not_so","no_air","quiet"}};
    return String(heard[static_cast<std::size_t>(core_.call_kin(static_cast<int>(std::clamp<int64_t>(way,-1,99))))]);
}
void EverwardSim::set_new_eye(Dictionary eye) {
    everward::simulation::WorldEye e;
    e.on_ground=eye.get("on_ground",false); e.watching=eye.get("watching",false); e.creep=eye.get("creep",false);
    e.forward=eye.get("forward",0.0); e.turn=eye.get("turn",0.0); e.yaw=eye.get("yaw",0.0); e.tip=eye.get("tip",0.0); e.zoom=eye.get("zoom",1.0); e.rise=eye.get("rise",0.0);
    core_.set_new_eye(e);
}
bool EverwardSim::call_relief() {return core_.call_relief();}
PackedFloat32Array EverwardSim::get_rock_surface(PackedVector3Array ways) const {
    PackedFloat32Array out; out.resize(ways.size());
    for (int64_t i=0;i<ways.size();++i) {const auto w=ways[i].normalized(); out.set(i,static_cast<float>(everward::simulation::rock_radius_m({w.x,w.y,w.z})));}
    return out;
}
// What the launch still lacks, and where the wreck is while it flies.
Dictionary EverwardSim::get_departure() const {
    Dictionary d;
    if (!core_.awakening_energy_active()) return d;
    const auto flying=core_.departure().has_value();
    const auto p=flying?core_.departure()->plan:core_.departure_plan();
    d["blocker"]=String::utf8(core_.departure_blocker().c_str());
    d["valid"]=p.valid; d["gas_kg"]=p.gas_kg; d["burn_s"]=p.burn_s; d["orbit_mps"]=p.orbit_mps;
    d["load_kg"]=core_.departure_load_kg();   // the burn, and some to steer with
    d["gas_on_board_kg"]=core_.inventory_kg("propellant:gas"); d["gas_at_furnace_kg"]=core_.tender_jar_kg();
    d["flying"]=flying;
    if (flying) {
        const auto s=core_.departure_state();
        d["seconds"]=core_.departure_seconds(); d["height_m"]=s.height_m; d["along_m"]=s.along_m;
        d["speed_mps"]=s.speed_mps; d["in_orbit"]=s.in_orbit;
    }
    return d;
}
Dictionary EverwardSim::get_hop() const {
    Dictionary d;
    const auto& h=core_.hop_job();
    d["in_flight"]=h.has_value();
    d["progress"]=h?std::min(1.0,h->t/h->profile.total_s):0.0;
    d["elapsed_s"]=h?h->t:0.0;
    d["total_s"]=h?h->profile.total_s:0.0;
    d["distance_m"]=h?h->profile.distance_m:0.0;
    d["direction"]=h?h->direction:0;
    d["falling"]=h?h->falling:false;
    // Valve open while it climbs away and again while it brakes.
    d["burning"]=h && !h->falling && (h->t<h->profile.boost_s || h->t>h->profile.total_s-h->profile.boost_s);
    d["braking"]=h && h->t>h->profile.total_s*0.5;
    d["tilt_deg"]=h?h->profile.tilt_rad*180.0/3.14159265358979323846:0.0;
    d["height_m"]=h?core_.position().z-h->start.z:0.0;
    // Straight-ahead distance that clears the rift from here, 0 if none does.
    d["rift_hop_m"]=core_.rift_hop_m();
    d["rift_crossed"]=core_.rift_crossed();
    d["beyond_rift"]=core_.off_spine() && core_.beyond_rift(core_.position().x,core_.position().y);
    d["flights"]=int(core_.hop_flights().size());
    d["last_result"]=String(core_.last_hop_result().c_str());
    return d;
}
Dictionary EverwardSim::get_hop_plan(double distance_m) const {
    const auto p=core_.hop_plan(distance_m);
    Dictionary d;
    d["valid"]=p.valid;
    d["distance_m"]=distance_m;
    d["gas_kg"]=p.gas_kg;
    d["total_s"]=p.total_s;
    d["boost_s"]=p.boost_s;
    d["peak_m"]=p.peak_m;
    d["tilt_deg"]=p.tilt_rad*180.0/3.14159265358979323846;
    d["reserve_j"]=core_.hop_reserve_j(distance_m);
    return d;
}
String EverwardSim::get_hop_blocker(int direction, double distance_m) const { return String(core_.hop_blocker(direction,distance_m).c_str()); }
String EverwardSim::get_hop_to_blocker(double target_x) const { return String(core_.hop_to_blocker(target_x).c_str()); }
bool EverwardSim::start_hop(int direction, double distance_m) { return core_.start_hop(direction,distance_m); }
bool EverwardSim::start_hop_to(double target_x) { return core_.start_hop_to(target_x); }

}  // namespace godot
