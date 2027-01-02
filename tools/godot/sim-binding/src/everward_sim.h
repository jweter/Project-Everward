#pragma once
// Godot wrapper around the engine-independent SimCore (Godot path G1). Thin on purpose: every number comes
// from the real Everward simulation; this class only converts types. Doubles stay doubles (Godot's Vector3 is
// single precision by default), so positions are returned as PackedFloat64Array.

#include "everward_sim_core.hpp"
#include "everward/simulation/opening_feedback.hpp"

#include <godot_cpp/classes/mesh.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
#include <godot_cpp/variant/string.hpp>

namespace godot {

class EverwardSim : public RefCounted {
    GDCLASS(EverwardSim, RefCounted)

protected:
    static void _bind_methods();

public:
    void reset();
    bool add_specimen(const String& id, double x, double y, double z, double radius, const String& lot, double mass);
    bool begin_specimen_acquisition(int64_t arm, const String& target);
    bool cancel_specimen_acquisition(int64_t arm);
    bool grasp_specimen(int64_t arm, const String& target);
    String get_held_specimen(int64_t arm) const;
    Dictionary plan_specimen_delivery(int64_t arm) const;
    bool deliver_specimen(int64_t arm);
    bool release_specimen(int64_t arm);
    bool setup_research_bench();
    bool setup_specimen_research_preview(double x, double y, double z);
    bool seat_preview_crusher();
    bool set_preview_crusher_load(int64_t step);
    bool release_preview_crusher();
    double get_preview_crusher_force_n() const;
    double get_preview_crusher_travel_m() const;
    bool is_preview_crusher_seated() const;
    bool is_research_bench() const;
    PackedStringArray get_research_samples() const;
    Array get_research_questions(const String& lot) const;
    Dictionary run_research_question(const String& lot,const String& id);
    Array get_research_observations() const;
    Array get_research_knowledge() const;
    String get_cell_assembly_blocker(const String& positive,const String& negative,
                                     const String& electrolyte,const String& separator) const;
    bool assemble_test_cell(const String& positive,const String& negative,
                            const String& electrolyte,const String& separator);
    String get_specimen_load_blocker(const String& lot) const;
    Dictionary get_cell_role_status(const String& lot) const;
    String get_cell_trial_blocker(const PackedStringArray& roles) const;
    Dictionary trial_cell_stack(const PackedStringArray& roles);
    double get_gas_capture_reserve_j(const String& lot) const;
    Array get_test_cells() const;
    double get_energy_capacity_j() const;
    bool configure_awakening_energy();
    Dictionary get_awakening_energy() const;
    Dictionary get_optical_lens() const;
    Dictionary get_local_gravity() const;
    Dictionary get_flight_readiness() const;
    Dictionary get_flight_core() const;
    Dictionary get_propellant_run() const;
    String get_propellant_run_blocker(const String& outcrop, double target_kg) const;
    bool start_propellant_run(const String& outcrop, double target_kg);
    bool stop_propellant_run();
    String get_strip_blocker(const String& section_id) const;
    bool start_strip(const String& section_id);
    bool stop_strip();
    Dictionary get_bulk_degas(const String& outcrop) const;
    String get_bulk_degas_blocker(const String& outcrop) const;
    bool start_bulk_degas(const String& outcrop);
    bool stop_bulk_degas();
    Dictionary get_departure() const;
    bool start_departure();
    Dictionary get_flight() const;
    bool fly(const Vector3& push,const Vector3& turn,bool brake);
    bool set_flight_scheme(const String& id);
    bool start_docking();
    bool undock();
    bool call_tow();
    Dictionary get_hauler() const;
    bool send_hauler(const String& cargo, bool keep_going);
    void recall_hauler();
    Dictionary get_dock() const;
    bool order_dock(bool on);
    Dictionary get_works() const;
    bool make_at_dock(const String& what);
    bool order_digging(const String& what);
    // Digger Drive Mk I (docs/DIGGER_DRIVE_MK1.md).
    bool drive_digger(int which);
    bool steer_digger(int forward, int turn);
    bool digger_dig_here();
    bool let_go_digger();
    Dictionary get_digger_drive() const;
    Dictionary get_dock_field() const;
    bool order_freight(int which, int body);
    godot::Dictionary get_successor() const;
    godot::Dictionary get_successor_form(const godot::String& better) const;
    bool design_successor(const godot::String& better, const godot::String& task, const godot::String& name, const godot::String& design);
    godot::Dictionary get_designs() const;
    bool wake_successor();
    bool release_successor();
    godot::Dictionary get_family() const;
    godot::String tell_child(int which, const godot::String& what);
    bool read_letter(int which);
    bool move_in();
    bool order_legacy(bool digs);
    bool switch_body();
    Dictionary get_legacy() const;
    bool order_survey(bool on);
    bool study_program(String id);
    bool keep_studying(bool on);
    bool send_tug();
    bool spin_collectors(bool on);
    bool send_seed(const String& stone);
    bool send_heart(const String& form);
    bool ask_section(int64_t at, const String& kind);
    bool drop_section(int64_t at);
    bool great_sets_out(const String& name);
    bool list_build(const String& what);
    bool list_sooner(int64_t i);
    bool list_drop(int64_t i);
    bool list_work(bool on);
    bool order_yards(const String& stone, bool copying);
    bool order_fins(const String& stone);
    bool grow_lens();
    bool send_light(const String& job);
    bool fly_tug();
    bool steer_tug(int along, int across, int out);
    bool let_go_tug();
    Dictionary get_tug() const;
    bool order_factory(const godot::String& what, int body, int n);
    bool set_factory_working(bool on);
    Dictionary get_yard() const;
    bool order_yard(const godot::String& part);
    bool name_yard_ship(const godot::String& name);
    godot::Array get_drawing_parts() const;
    godot::Array get_drawing_starts() const;
    godot::PackedStringArray get_drawing_forms() const;
    godot::Dictionary get_drawing_frame(const godot::Dictionary& drawing) const;
    godot::Array get_drawings() const;
    Dictionary check_drawing(const Dictionary& drawing, const godot::String& was) const;
    bool keep_drawing(const Dictionary& drawing, const godot::String& was);
    bool drop_drawing(const godot::String& name);
    godot::String get_ship_blocker(const godot::String& name) const;
    bool begin_ship(const godot::String& name);
    bool call_off_ship();
    Array get_own_ships() const;
    Dictionary get_own_wheel() const;
    String get_own_ship_blocker(int64_t which) const;
    bool fly_own_ship(int64_t which);
    bool steer_own_ship(const Vector3& push, const Vector3& turn, bool brake);
    bool hold_own_ship();
    bool look_from_own_ship(int64_t site, const Vector3& way);
    bool let_go_own_ship();
    bool tow_own_ship(int64_t which);
    double fill_own_ship();
    bool start_trial(bool on);
    godot::Dictionary get_swarm() const; String get_swarm_blocker(const String& name) const; bool begin_swarm(const String& name,int64_t count); bool melt_swarm(); String get_swarm_ring_blocker(double tilt_deg) const; bool send_swarm(double tilt_deg); bool call_swarm(); PackedVector2Array get_swarm_spots() const; PackedByteArray get_chart(int64_t world) const;
    godot::Dictionary get_berth() const;
    godot::Dictionary get_drawing_makes() const;
    godot::Dictionary check_refit(int64_t which, const godot::Dictionary& drawing) const;
    bool refit_ship(int64_t which, const godot::Dictionary& drawing);
    void keep_station(bool on);
    bool start_weld();
    PackedFloat32Array get_rock_surface(PackedVector3Array ways) const;
    PackedFloat32Array get_place_surface(int64_t place, PackedVector3Array ways) const;
    Array get_place_lobes(int64_t place) const;
    Dictionary get_voyage() const;
    bool plot_voyage(int64_t to, Vector3 side);
    bool forget_voyage();
    Dictionary get_old_wrecks() const;
    Array get_wreck_limbs() const;
    bool ask_float_ring();
    bool flash_at_wreck();
    Dictionary get_living_world() const;
    Dictionary get_world_sky() const;
    Dictionary get_world_sky_at(double t_s) const;
    PackedFloat32Array get_world_beasts() const;
    PackedFloat32Array get_world_ground(PackedVector2Array places) const;
    PackedFloat32Array get_world_trees(Rect2 part) const;
    Array get_world_patch(Vector2 corner, int64_t across, int64_t down, double cell, double hole_m) const;
    PackedFloat32Array get_world_map(int64_t size, double cell) const;
    PackedVector3Array get_world_brook(double from_z, double to_z, double step) const;
    PackedFloat32Array get_world_warmth(int64_t bands) const;
    bool read_world_light(bool on);
    bool cross_to_world();
    bool drop_world_lander(bool on);
    bool name_world(String name);
    bool light_world_lamp(bool on);
    bool build_world_idea(String id);
    bool build_world_body(int64_t kind);
    bool be_world_body(int64_t kind);
    bool say_as_body();
    void set_world_eye(Dictionary eye);
    Dictionary get_stars() const;
    Dictionary get_star_light(const Vector4i& star) const;
    double get_star_sharp(const Vector4i& star,double times) const;
    bool mark_star(const Vector4i& star,double times);
    bool make_sail_part();
    bool cross_to_star(int64_t to);
    bool name_star(int64_t i,const String& name);
    Dictionary get_new_worlds() const;
    Dictionary get_new_world(int64_t i) const;
    Dictionary get_new_sky_at(double t, int64_t site) const;
    Dictionary get_new_sky() const;
    Dictionary get_new_ground_facts() const;
    PackedFloat32Array get_new_sights() const;
    PackedFloat32Array get_new_ground(PackedVector2Array places) const;
    PackedFloat32Array get_new_stones(Rect2 part) const;
    Array get_new_patch(Vector2 corner, int64_t across, int64_t down, double cell, double hole_m) const;
    PackedFloat32Array get_new_map(int64_t size, double cell, int64_t from, int64_t rows) const;
    Array get_sky_plates() const;
    Vector3 get_sky_hint(double radius) const;
    bool open_sky();
    bool mark_sky(Vector2 at);
    bool cross_to_new_world(int64_t i, int64_t great = -1);
    bool go_to_new_site(int64_t site);
    bool hold_new_lander();
    bool leave_new_site();
    bool name_new_world(int64_t i, String name);
    bool light_new_lamp(bool on);
    Dictionary get_growth(int64_t world, int64_t site) const;
    Dictionary get_growth_here() const;
    PackedByteArray get_growth_map() const;
    PackedFloat32Array get_growth_trees(int64_t from_i, int64_t from_j, int64_t wide) const;
    PackedVector2Array get_growth_next(int64_t seed) const;
    bool sow_seed(int64_t seed);
    Dictionary get_mills() const;
    bool build_mill();
    Dictionary get_sea(int64_t world, int64_t site) const;
    Dictionary get_sea_here() const;
    PackedByteArray get_sea_map() const;
    PackedFloat32Array get_sea_plants(int64_t from_i, int64_t from_j, int64_t wide) const;
    PackedVector2Array get_sea_next(int64_t seed) const;
    bool sow_sea(int64_t seed);
    bool dive(bool in);
    bool scan_new_site(int64_t world, int64_t site, double share);
    bool tap_at_colony();
    godot::String call_kin(int64_t way);
    void set_new_eye(Dictionary eye);
    bool call_relief();
    Dictionary get_hop() const;
    Dictionary get_hop_plan(double distance_m) const;
    String get_hop_blocker(int direction, double distance_m) const;
    String get_hop_to_blocker(double target_x) const;
    bool start_hop(int direction, double distance_m);
    bool start_hop_to(double target_x);
    Dictionary get_colour_filters() const;
    Dictionary poll_opening_cue(bool recovery_blocked, double target, double interface_gain, double alert_gain);
    bool start_ground_trial(int direction);
    bool start_ground_trial_to(double target_x);
    bool set_ground_drive(int throttle, int steer);
    bool start_ground_turn(int direction);
    bool start_ground_turn_to(double heading_degrees);
    bool stop_ground_trial();
    String get_battery_manufacture_blocker(const String& lot,const String& conductor,const String& insulator) const;
    bool manufacture_battery(const String& lot,const String& conductor,const String& insulator);
    String get_cell_step_blocker(const String& lot,const String& step) const;
    bool run_cell_step(const String& lot,const String& step);
    bool stage_campaign_optics(const String& lot);
    bool can_seat_campaign_crusher(const String& lot) const;
    bool seat_campaign_crusher(const String& lot);
    bool set_campaign_crusher_load(int64_t step);
    bool release_campaign_crusher();
    String get_campaign_crusher_lot() const;
    double get_campaign_crusher_load_n() const;
    Dictionary get_phase_cycle() const;
    bool can_stage_campaign_optics(const String& lot) const;
    bool advance_ticks(int64_t wall_ticks);
    int64_t get_tick() const;
    bool set_velocity(double x, double y, double z);
    PackedFloat64Array get_position() const;
    PackedFloat64Array get_velocity() const;
    PackedFloat64Array get_attitude() const;
    bool adjust_attitude(double yaw, double pitch, double roll);
    bool adjust_local_velocity(double x, double y, double z);
    bool add_sphere_body(const String& id, double x, double y, double z, double radius);
    void clear_bodies();
    bool move_sphere_body(const String& id, double x, double y, double z);
    Dictionary get_last_contact() const;
    int64_t drain_contact_events();
    bool setup_bootstrap_deposit(double remaining_kg);
    Dictionary mine_once();
    double get_inventory_kg(const String& material) const;
    double get_extracted_kg() const;
    double get_deposit_remaining_kg() const;
    double get_storage_used_kg() const;
    double get_storage_capacity_kg() const;
    bool has_deposit() const;
    String save_json() const;
    bool load_json(const String& json);
    String save_research_checkpoint() const;
    bool load_research_checkpoint(const String& json);

    // G3 first loop
    bool add_deposit(const String& id, double x, double y, double z, double radius, const String& material_id,
                     const String& display_name, double remaining_kg, double kg_per_cycle);
    bool is_surveyed(const String& id) const;
    double get_world_deposit_remaining_kg(const String& id) const;
    bool start_scan(const String& target_id, double duration_s);
    bool cancel_scan();
    bool is_scanning() const;
    double get_scan_remaining_s() const;
    String get_scan_target() const;
    bool toggle_arm(int64_t arm);
    bool attach_tool(int64_t arm);
    bool detach_tool(int64_t arm);
    bool set_joint_targets(int64_t arm, double shoulder, double elbow, double wrist);
    Dictionary get_arm_state(int64_t arm) const;
    Array get_arm_points(int64_t arm) const;
    Dictionary plan_staging(int64_t arm, const String& target_id) const;
    Dictionary get_basin_survey() const;
    bool start_basin_survey();
    Dictionary get_rock_light(const String& rock) const;
    bool start_rock_reading(const String& rock);
    Dictionary get_furnace(int arm) const;
    bool start_furnace_build(int arm);
    Dictionary get_salvage(int arm) const;
    bool start_salvage(int arm,const String& section_id);
    bool start_metal_service(int arm, bool reload = true);
    bool start_cast(int arm,const String& part_id);
    bool start_furnace_service(int arm);
    Dictionary get_tender(int arm) const;
    Array get_tender_rocks() const;
    bool start_tender_build(int arm);
    bool send_tender(const String& outcrop);
    bool recall_tender();
    // Worker Orders and Worker Drive Mk I (docs/WORKER_ORDERS_MK1.md).
    Dictionary get_worker_orders(const String& id) const;
    bool set_worker_orders(const String& id, double keep_kg, bool stop_when_met, double probe_reserve_j);
    Dictionary get_team() const;
    bool set_team_member(const String& id, bool on);
    bool set_team_want(const String& rock, double kg);
    bool set_team_working(bool on);
    bool teach_team(const String& rock, const PackedFloat64Array& stop);
    String get_take_wheel_blocker(const String& id) const;
    bool take_wheel(const String& id, double heading_deg);
    bool steer_worker(int forward, int turn);
    bool steer_flyer(int forward, int turn, int climb);
    Dictionary get_flyer() const;
    bool send_flyer();
    bool recall_flyer();
    bool let_go_wheel();
    Dictionary get_driven_worker() const;
    bool work_here();
    Dictionary get_tool_work_pose(int arm, const String& body_id) const;
    Dictionary plan_arm_path(int64_t arm, double shoulder, double elbow, double wrist) const;
    Dictionary mine_deposit(const String& target_id);
    Dictionary evaluate_mine(const String& target_id) const;
    // Opening outcrop (mine slice 1): cut prepaid loose samples with the processing tool.
    bool add_opening_outcrop(const String& id, double x, double y, double z, double radius, double remaining_kg);
    bool add_opening_ridge(const String& id, double x, double y, double z, double radius);
    Dictionary get_outcrop(const String& id) const;
    String get_outcrop_cut_blocker(int64_t arm, const String& id, double px, double py, double pz) const;
    bool start_outcrop_cut(int64_t arm, const String& id, double px, double py, double pz);
    bool cancel_outcrop_cut();
    String get_last_outcrop_result() const;
    // Mine slice 2: drill bit and bulk drilling.
    bool grow_opening_outcrop(const String& id, double total_kg);
    bool return_specimen(const String& id, double x, double y, double z, double radius, const String& lot, double mass);
    int64_t get_piece_stamp() const;
    int get_specimen_pieces(const String& id) const;
    String get_fitted_drill_bit() const;
    bool reclaim_drill_bit();
    String get_drill_bit_blocker(const String& lot) const;
    bool start_drill_bit(const String& lot);
    String get_drill_blocker(int64_t arm, const String& id) const;
    bool start_drill_pass(int64_t arm, const String& id);
    Dictionary get_outcrop_job() const;
    bool set_hand(bool held);
    Dictionary get_hand() const;
    String get_streak(const String& lot) const;
    // Mine slice 3: storage cache.
    Dictionary get_cache(const String& id) const;
    String get_cache_build_blocker(int64_t arm, const String& id, double x, double y, double z, double radius) const;
    bool start_cache_build(int64_t arm, const String& id, double x, double y, double z, double radius);
    String get_cache_transfer_blocker(int64_t arm, const String& id, bool to_cache) const;
    bool start_cache_transfer(int64_t arm, const String& id, bool to_cache);
    // Mine slice 4: research station.
    Dictionary get_station(const String& id) const;
    String get_station_build_blocker(int64_t arm, const String& id, double x, double y, double z, double radius) const;
    bool start_station_build(int64_t arm, const String& id, double x, double y, double z, double radius);
    String get_portion_blocker(int64_t arm, const String& id, double x, double y, double z, const String& rock = String(), bool large = false) const;
    bool start_portion(int64_t arm, const String& id, double x, double y, double z, const String& rock = String(), bool large = false);
    // Mine slice 8: fabricator and upgrades built from proven-hard rock.
    Dictionary get_fabricator(const String& id) const;
    Dictionary get_laboratory() const;
    bool set_lab_test(const String& id, bool on);
    bool set_lab_kept(const String& lot, bool keep);
    bool set_laboratory_working(bool on);
    bool set_lab_cut(bool on);
    bool set_lab_fetch(bool on);
    bool set_lab_project(bool on);
    bool set_lab_needs(const Array& jobs, const PackedStringArray& spare);
    void set_laboratory_clear(bool clear);
    Dictionary get_recycler() const;
    bool set_recycler_automatic(bool on);
    bool order_recycling(const String& lot, bool on);
    Dictionary get_neighbour() const;
    Dictionary get_lessons() const;
    PackedStringArray get_known_recipes() const;
    String get_learn_blocker(const String& what, const Dictionary& rocks) const;
    bool learn(const String& what, const Dictionary& rocks);
    Dictionary get_parcel_stock() const;
    String get_send_blocker(const String& key, double kg) const;
    bool send_parcel(const String& id, const String& to, const String& key, double kg);
    String get_receive_blocker(const String& id, const String& key, double kg) const;
    bool receive_parcel(const String& id, const String& key, double kg);
    bool settle_parcel(const String& id, bool taken);
    bool tell_parcel(const String& id);
    void set_company(bool near, double study_pace);
    bool puff_hand();
    bool take_back_parcel(const String& id);
    String get_fabricator_build_blocker(int64_t arm, const String& id, double x, double y, double z, double radius) const;
    bool start_fabricator_build(int64_t arm, const String& id, double x, double y, double z, double radius);
    String get_fabricate_blocker(int64_t arm, const String& id, const String& recipe, const String& rock) const;
    bool start_fabricate(int64_t arm, const String& id, const String& recipe, const String& rock);
    // Mine slice 5: worker bot. route = dock, cache stop, outcrop stop (native xyz each).
    Dictionary get_bot(const String& id) const;
    String get_bot_build_blocker(int64_t arm, const String& id, const String& station, const PackedFloat64Array& route) const;
    bool start_bot_build(int64_t arm, const String& id, const String& station, const PackedFloat64Array& route);
    String get_bot_target_blocker(const String& id, const String& outcrop, const PackedFloat64Array& stop) const;
    String get_send_miner_blocker(const String& id, const String& rock) const;
    bool send_miner(const String& id, const String& rock);
    bool set_bot_target(const String& id, const String& outcrop, const PackedFloat64Array& stop);
    String get_scout_build_blocker(int64_t arm, const String& id, const String& station, const PackedFloat64Array& route,
                                   const String& site_id, const PackedFloat64Array& site) const;
    bool start_scout_build(int64_t arm, const String& id, const String& station, const PackedFloat64Array& route,
                           const String& site_id, const PackedFloat64Array& site);
    String get_scout_site_blocker(const String& id, const String& site_id, const PackedFloat64Array& site,
                                  const PackedFloat64Array& stop) const;
    bool set_scout_site(const String& id, const String& site_id, const PackedFloat64Array& site, const PackedFloat64Array& stop);
    bool set_bot_working(const String& id, bool working);
    Dictionary arm_toggle_plan(int arm) const;
    void enable_fix_it(bool seed_damaged_awakening);
    Dictionary get_fix_it_status() const;
    Dictionary get_integrity() const;
    Dictionary get_solar_state() const;
    void fit_mark1_solar_arrays();
    void set_solar_star(Vector3 direction, double irradiance_w_per_m2, double occlusion);
    double get_stored_energy_j() const;
    PackedStringArray drain_fix_it_events();
    String get_last_scan_refusal() const;
    String get_approach_blocker(double x, double y, double z) const;
    bool set_sphere_body_velocity(const String& id, double x, double y, double z);
    PackedFloat64Array get_hull_samples() const;
    PackedFloat64Array get_body_center(const String& id) const;
    bool allocate_power(int64_t subsystem, double watts);
    PackedFloat64Array get_power_allocations() const;
    bool install_basic_survival_policy();
    bool clear_policy();
    Dictionary get_policy_status() const;
    Dictionary get_scan_power_guidance() const;
    int64_t bounded_selection(int64_t index, int64_t delta, int64_t count) const;

    // Configurable key mapping (owner direction 2026-11-28: "the key mapping should be completely
    // configurable"). The engine-independent system already exists in input_binding.hpp; these are the
    // first calls any engine has made to it.
    bool input_load(const String& json_text);
    String input_dump() const;
    String input_resolve(const String& context_id, const String& device_id, const String& identifier) const;
    PackedStringArray input_bindings_for(const String& action_id) const;
    Dictionary input_rebind(const String& action_id, int64_t slot, const String& device_id,
                            const String& identifier);
    String input_clear(const String& action_id, int64_t slot);
    Array input_catalog() const;

private:
    everward::binding::SimCore core_;
    everward::simulation::OpeningFeedback feedback_;
};

}  // namespace godot
