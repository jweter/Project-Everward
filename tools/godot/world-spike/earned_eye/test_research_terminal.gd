extends SceneTree
const Scene = preload("res://earned_eye/earned_eye.tscn")
var checks := 0
var failures := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("RESEARCH_FAIL " + label)
func find_question(t: CanvasLayer, id: String) -> int:
	for i in t.research_rows.size():
		if t.research_rows[i]["id"] == id:
			return i
	return -1
func recommendation(t: CanvasLayer, lot: String) -> Dictionary:
	for entry in t.entries:
		if entry["id"] == "research:" + lot:
			return entry
	return {}

func project_dependency(t: CanvasLayer, id: String) -> Dictionary:
	for entry in t.entries:
		if entry["id"] == id:
			return entry.get("dependencies",{})
	return {}

func dependency_state(dep: Dictionary, id: String) -> String:
	for row in dep.get("rows",[]):
		if row["id"] == id:
			return row["state"]
	return ""

func same_evidence_advice(a: Dictionary, b: Dictionary) -> bool:
	if a.is_empty() or b.is_empty():
		return false
	for key in ["id", "question_id", "title", "why", "score", "state"]:
		if a.get(key) != b.get(key):
			return false
	return true

func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var ordinary = Scene.instantiate()
	ordinary.running = false
	ordinary.research_demo = false
	get_root().add_child(ordinary)
	check(ordinary.ready_for_boot, "normal scene starts")
	if not ordinary.ready_for_boot:
		quit(1)
		return
	var ot: CanvasLayer = ordinary.terminal
	ot.show_module("Research")
	check(ot.research_available(), "native research bridge compiled and loaded")
	if not ot.research_available():
		quit(1)
		return
	check(not ordinary.sim.is_research_bench() and ordinary.sim.get_research_samples().is_empty(), "normal startup has no fixture samples")
	check(ordinary.sim.get_storage_used_kg() == 0.0, "no free material in normal scene")
	check(ot.research_info.text.contains("No acquired research samples") and ot.research_run.disabled, "ordinary research blocked")
	check(not ordinary.sim.setup_research_bench(), "normal Fix_It runtime rejects bench initialization")
	ot.show_module("Observe")
	check(not ot.process_view.screen.visible and ot.process_view.feed.render_target_update_mode == SubViewport.UPDATE_DISABLED, "blind startup blocks instrument view")
	ot.show_module("Research")
	var clean_save: String = ordinary.sim.save_json()
	ordinary.queue_free()
	var eye = Scene.instantiate()
	eye.running = false
	eye.research_demo = true
	get_root().add_child(eye)
	check(eye.ready_for_boot and eye.sim.is_research_bench(), "explicit bench starts")
	if not eye.ready_for_boot:
		quit(1)
		return
	var t: CanvasLayer = eye.terminal
	check(t.entries.size() == 6, "bench does not seed engineering advice")
	t.show_module("Research")
	check(t.research_body.visible and t.sample_picker.item_count == 2, "research tab displays two bench lots")
	check(t.research_info.text.contains("DEVELOPER RESEARCH BENCH"), "fixture disclosed")
	check(t.research_run.disabled, "no inspection while optics offline")
	check(eye.sim.get_storage_used_kg() == 1.25, "fixture mass in native inventory")
	check(not eye.sim.setup_research_bench(), "cannot seed fixture twice")
	check(eye.sim.save_json().is_empty() and not eye.sim.load_json(clean_save), "bench cannot silently export/import campaign save")
	check(eye.route_optical_power(true), "optics power command")
	t.refresh()
	t.pick_question(find_question(t,"inspect"))
	check(not t.research_run.disabled, "inspection becomes ready")
	var energy: float = eye.sim.get_stored_energy_j()
	t.research_run.pressed.emit()
	check(eye.sim.get_stored_energy_j() == energy-10.0, "inspection costs native energy")
	check(t.research_journal.text.contains("composition unknown"), "actual evidence in journal")
	check(t.research_run.disabled, "completed question no longer ready")
	t.pick_question(find_question(t,"melt"))
	check(t.research_run.disabled and t.research_info.text.contains("future instrument"), "melt not fabricated")
	check(not eye.sim.run_research_question("MAT-0001","melt")["accepted"], "thermal test rejected natively")
	t.pick_question(find_question(t,"crush"))
	check(not t.research_run.disabled, "crush ready with bench tool")
	energy = eye.sim.get_stored_energy_j()
	t.research_run.pressed.emit()
	check(eye.sim.get_stored_energy_j() == energy-100.0, "fracture costs native energy")
	check(eye.sim.get_inventory_kg("MAT-0001") == 0.0 and eye.sim.get_inventory_kg("MAT-0001-F") == 0.5, "fracture transforms native lot")
	check(eye.sim.get_storage_used_kg() == 1.25, "mass conserved")
	check(find_question(t,"fragments") >= 0 and t.research_journal.text.contains("fractured"), "fragment question generated")
	t.pick_sample(1)
	t.pick_question(find_question(t,"crush"))
	check(not t.research_run.disabled, "second sample crush ready")
	energy = eye.sim.get_stored_energy_j()
	t.research_run.pressed.emit()
	check(eye.sim.get_stored_energy_j() == energy-100.0, "negative test costs native energy")
	check(eye.sim.get_inventory_kg("MAT-0002") == 0.75, "negative test preserves sample")
	check(t.research_journal.text.contains("no fracture") and t.research_journal.text.contains("1000 N"), "bounded failure logged")
	t.pick_question(find_question(t,"higher_load"))
	check(t.research_run.disabled, "higher force not available")
	check(eye.sim.get_research_observations().size() == 3, "exactly three executed tests")
	var records: Array = eye.sim.get_research_knowledge()
	check(records.size() == 2 and records[0]["fracture_at_n"] == 1000.0 and records[1]["no_fracture_at_n"] == 1000.0 and not records[1].has("fracture_at_n"), "independent evidence bounds")
	check(t.research_journal.text.contains("tested conditions only") and t.research_journal.text.contains("developer bench"), "bounded evidence and provenance visible")
	var snapshot: String = eye.sim.save_research_checkpoint()
	check(not snapshot.is_empty() and eye.sim.load_research_checkpoint(snapshot), "multi-lot native checkpoint")
	check(eye.sim.save_research_checkpoint() == snapshot, "multi-lot exact roundtrip")
	t.show_module("Engineering")
	t.show_module("Research")
	check(t.research_lot == "MAT-0002" and t.research_id == "higher_load", "selection retained")
	eye.sim.reset()
	t.refresh()
	check(eye.sim.get_research_observations().is_empty() and eye.sim.get_research_samples().is_empty(), "reset clears lab state")
	check(eye.sim.toggle_arm(0) and eye.sim.advance_ticks(5000000), "deploy physical arm")
	var wrist: PackedFloat64Array = eye.sim.get_arm_points(0)[2]
	check(eye.sim.add_specimen("terminal-source", wrist[0], wrist[1], wrist[2], 0.06, "terminal-lot", 0.42), "register physical specimen")
	check(eye.sim.grasp_specimen(0,"terminal-source"), "grasp physical specimen")
	var delivery: Dictionary = eye.sim.plan_specimen_delivery(0)
	check(delivery.get("ok", false), "safe delivery plan")
	for a in delivery.get("waypoints", []):
		check(eye.sim.set_joint_targets(0,a[0],a[1],a[2]) and eye.sim.advance_ticks(10000000), "transport waypoint")
	check(eye.sim.deliver_specimen(0), "deliver physical specimen")
	t.refresh()
	check(t.sample_picker.item_count == 1 and t.research_journal.text.contains("terminal-source"), "physical provenance appears in terminal")
	var initial := recommendation(t,"terminal-lot")
	check(initial.get("question_id") == "inspect", "acquisition recommends optical investigation")
	check(initial.get("state") == "RESEARCH BLOCKED", "staging required")
	var battery := project_dependency(t,"battery")
	check(dependency_state(battery,"sample") == "EVIDENCE RECORDED", "acquisition satisfies candidate prerequisite")
	check(battery["next"].get("lot") == "terminal-lot" and battery["next"].get("question_id") == "inspect", "battery routes to missing optical evidence")
	check(dependency_state(battery,"battery_design") == "BLOCKED BY PREREQUISITES", "battery cannot be built from acquired mass")
	t.show_module("Engineering")
	for i in t.entries.size():
		if t.entries[i]["id"] == "battery":
			t.inspect_index(i)
			break
	check(t.research_link.visible, "battery links to prerequisite investigation")
	var before_dependency: String = eye.sim.save_json()
	t.research_link.pressed.emit()
	check(t.active_module == "Research" and t.research_id == "inspect", "battery opens exact prerequisite question")
	check(eye.sim.save_json() == before_dependency, "dependency navigation does not mutate native state")
	check(t.entries[0]["id"] == "optics" or t.entries[0]["id"] == "arm" or t.entries[0]["id"] == "solar", "survival priorities preserved")
	var plan_before: String = eye.sim.save_json()
	t.show_module("Engineering")
	for i in t.entries.size():
		if t.entries[i]["id"] == initial["id"]:
			t.inspect_index(i)
			break
	check(t.research_link.visible, "engineering recommendation links to research")
	t.research_link.pressed.emit()
	check(t.active_module == "Research" and t.research_lot == "terminal-lot" and t.research_id == "inspect", "related question selected")
	check(eye.sim.save_json() == plan_before, "planning and navigation do not mutate native state")
	check(t.research_journal.text.contains("World XYZ") and t.research_run.disabled, "location visible, unimplemented experiment blocked")
	check(eye.sim.get_research_observations().is_empty(), "collection does not fabricate evidence")
	check(not t.research_stage.disabled, "physical lot may be staged")
	check(eye.sim.allocate_power(0,0.0) and eye.sim.allocate_power(2,25.0), "prepare optical power gates")
	t.research_stage.pressed.emit()
	t.pick_question(find_question(t,"inspect"))
	check(t.research_run.disabled, "unpowered optics refuse")
	check(eye.sim.allocate_power(0,50.0), "power campaign optics")
	t.refresh()
	t.pick_question(find_question(t,"inspect"))
	check(not t.research_run.disabled, "staged powered optics ready")
	var before_optics: float = eye.sim.get_stored_energy_j()
	t.research_run.pressed.emit()
	check(eye.sim.get_stored_energy_j() == before_optics-10.0, "campaign observation consumes energy")
	check(t.research_journal.text.contains("0.120000 m") and t.research_run.disabled, "measured proxy evidence recorded")
	check(eye.sim.get_inventory_kg("terminal-lot") == 0.42, "optical inspection preserves material")
	check(recommendation(t,"terminal-lot").get("question_id") == "electrical", "optical evidence recommends nondestructive electrical screening")
	battery = project_dependency(t,"battery")
	check(dependency_state(battery,"optical") == "EVIDENCE RECORDED", "optical prerequisite satisfied")
	check(battery["next"].get("question_id") == "electrical", "battery next research changes to electrical test")
	check(dependency_state(battery,"conductivity") == "RESEARCH BLOCKED", "optics does not establish electrical properties")
	var campaign_save: String = eye.sim.save_json()
	check(not campaign_save.is_empty() and eye.sim.load_json(campaign_save), "ordinary campaign save reload")
	t.refresh()
	check(t.research_journal.text.contains("0.120000 m") and eye.sim.get_research_observations().size() == 1, "campaign observation survives reload")
	check(eye.sim.save_json() == campaign_save, "campaign save exact roundtrip")
	t.pick_question(find_question(t,"crush"))
	check(t.research_run.disabled and t.crusher_seat.disabled, "crusher unavailable without port tool")
	check(eye.sim.attach_tool(0), "attach port tool")
	t.refresh()
	check(not t.crusher_seat.disabled, "crusher can seat inspected lot")
	t.crusher_seat.pressed.emit()
	check(eye.sim.get_campaign_crusher_lot() == "terminal-lot", "selected lot restrained")
	t.pick_question(find_question(t,"electrical"))
	check(not t.research_run.disabled, "zero-load electrical contacts ready")
	t.crusher_low.pressed.emit()
	check(t.research_run.disabled, "loaded fixture cannot measure resistance")
	t.crusher_release.pressed.emit()
	t.crusher_seat.pressed.emit()
	t.pick_question(find_question(t,"electrical"))
	var before_electrical: float = eye.sim.get_stored_energy_j()
	t.research_run.pressed.emit()
	check(eye.sim.get_stored_energy_j() == before_electrical-5.0, "electrical test consumes energy")
	check(t.research_journal.text.contains("two-terminal screening") and t.research_run.disabled, "resistance visible; duplicate refused")
	check(eye.sim.get_inventory_kg("terminal-lot") == 0.42, "electrical test preserves material")
	battery = project_dependency(t,"battery")
	check(dependency_state(battery,"conductivity") == "EVIDENCE RECORDED", "electrical evidence satisfies screening")
	check(dependency_state(battery,"wiring") == "INSTRUMENT REQUIRED", "screening not wiring qualification")
	check(battery["next"].get("question_id") == "thermal", "next prerequisite changes to thermal")
	check(recommendation(t,"terminal-lot").get("question_id") == "thermal", "thermal screening recommended before crushing")
	t.crusher_seat.pressed.emit()
	check(eye.sim.allocate_power(3,0.0), "disable thermal circuit")
	t.refresh()
	t.pick_question(find_question(t,"thermal"))
	check(t.research_run.disabled, "unpowered thermal circuit refuses heat pulse")
	check(eye.sim.allocate_power(3,25.0), "power thermal circuit")
	t.refresh()
	t.pick_question(find_question(t,"thermal"))
	check(not t.research_run.disabled, "thermal experiment ready")
	var before_thermal: float = eye.sim.get_stored_energy_j()
	t.research_run.pressed.emit()
	check(is_equal_approx(eye.sim.get_stored_energy_j(),before_thermal-425.0), "heat pulse accounts for 420 J plus 5 J overhead")
	check(t.research_journal.text.contains("Thermal pulse") and t.research_run.disabled, "temperature evidence shown; duplicate refused")
	check(eye.sim.get_inventory_kg("terminal-lot") == 0.42, "heat pulse preserves material")
	battery = project_dependency(t,"battery")
	check(dependency_state(battery,"thermal") == "EVIDENCE RECORDED", "thermal prerequisite updated")
	check(dependency_state(battery,"phase") == "RESEARCH BLOCKED", "heat pulse does not establish phase behavior")
	check(recommendation(t,"terminal-lot").get("question_id") == "melt", "phase investigation recommended")
	t.crusher_seat.pressed.emit()
	t.pick_question(find_question(t,"cast_blank"))
	check(t.research_run.disabled, "manufacturing blocked before melt evidence")
	t.pick_question(find_question(t,"melt"))
	check(not t.research_run.disabled, "phase cycle ready")
	t.research_run.pressed.emit()
	check(not eye.sim.get_phase_cycle().is_empty(), "phase starts without fabricated observation")
	check(eye.sim.save_json().is_empty(), "active hot fixture cannot save")
	check(eye.sim.advance_ticks(1000000), "advance phase heating")
	t.refresh()
	check(t.crusher_status.text.contains("heating") and t.crusher_low.disabled, "live phase telemetry")
	check(eye.sim.advance_ticks(300000000), "complete bounded heat and cooldown")
	t.refresh()
	check(eye.sim.get_phase_cycle().is_empty() and eye.sim.get_inventory_kg("terminal-lot") == 0.42, "cooled sample conserved")
	check(t.research_journal.text.contains("no melting observed"), "negative phase evidence visible")
	t.crusher_seat.pressed.emit()
	t.pick_question(find_question(t,"cast_blank"))
	check(t.research_run.disabled, "negative phase evidence cannot qualify casting")
	t.crusher_release.pressed.emit()
	var phase_journal: Array = eye.sim.get_research_observations()
	check(phase_journal.size() == 4 and phase_journal[-1]["test"] == "phase cycle" and phase_journal[-1]["peak_temperature_k"] == 423.15, "phase evidence included in chronological journal")
	battery = project_dependency(t,"battery")
	check(dependency_state(battery,"phase") == "EVIDENCE RECORDED", "phase observation prerequisite")
	check(dependency_state(battery,"fabrication") == "BLOCKED BY PREREQUISITES", "phase result not fabrication")
	check(recommendation(t,"terminal-lot").get("question_id") == "crush", "mechanical investigation next")
	t.crusher_seat.pressed.emit()
	t.crusher_low.pressed.emit()
	t.pick_question(find_question(t,"crush"))
	check(not t.research_run.disabled, "250 N trial ready")
	var before_crush: float = eye.sim.get_stored_energy_j()
	t.research_run.pressed.emit()
	check(eye.sim.get_stored_energy_j() == before_crush-100.0, "negative trial consumes energy")
	check(recommendation(t,"terminal-lot").get("question_id") == "higher_load", "negative evidence changes next investigation")
	battery = project_dependency(t,"battery")
	check(dependency_state(battery,"mechanical") == "EVIDENCE RECORDED", "bounded trial satisfies observation only")
	check(dependency_state(battery,"structure") == "INSTRUMENT REQUIRED", "negative trial does not qualify structural material")
	check(dependency_state(battery,"fabrication") == "BLOCKED BY PREREQUISITES", "fabrication remains blocked")
	check(dependency_state(battery,"battery_design") == "BLOCKED BY PREREQUISITES", "battery remains blocked after experiment")
	check(recommendation(t,"terminal-lot").get("state") == "RESEARCH BLOCKED", "higher force not yet applied")
	t.crusher_high.pressed.emit()
	check(recommendation(t,"terminal-lot").get("state") == "EXPERIMENT AVAILABLE", "native readiness updates recommendation")
	t.pick_question(find_question(t,"higher_load"))
	check(not t.research_run.disabled, "750 N trial ready")
	t.research_run.pressed.emit()
	check(eye.sim.get_inventory_kg("terminal-lot") == 0.42, "strong specimen remains intact")
	check(t.research_journal.text.contains("750 N"), "bounded stronger negative visible")
	var stronger := recommendation(t,"terminal-lot")
	check(stronger.get("state") == "INSTRUMENT REQUIRED" and String(stronger.get("title","")).contains("stronger test fixture"), "maximum load recommends new instrument, not build permission")
	t.crusher_release.pressed.emit()
	var mechanical_save: String = eye.sim.save_json()
	check(not mechanical_save.is_empty() and eye.sim.load_json(mechanical_save), "mechanical campaign checkpoint")
	t.refresh()
	check(eye.sim.get_research_observations().size() == 6 and eye.sim.save_json() == mechanical_save, "mechanical journal roundtrip")
	check(eye.sim.get_stored_energy_j() == before_crush-200.0, "no experiment replay")
	check(same_evidence_advice(recommendation(t,"terminal-lot"), stronger), "recommendation rebuilt from persistent evidence")
	check(eye.sim.detach_tool(0), "release tool for second acquisition")
	check(eye.sim.set_joint_targets(0,0.0,0.0,0.0) and eye.sim.advance_ticks(10000000), "return collector")
	var second: PackedFloat64Array = eye.sim.get_arm_points(0)[2]
	check(eye.sim.add_specimen("sample",second[0],second[1],second[2],0.06,"fracture-lot",0.31), "register different specimen")
	check(eye.sim.grasp_specimen(0,"sample"), "grasp second specimen")
	var route: Dictionary = eye.sim.plan_specimen_delivery(0)
	check(route.get("ok",false), "second delivery plan")
	for a in route.get("waypoints",[]):
		check(eye.sim.set_joint_targets(0,a[0],a[1],a[2]) and eye.sim.advance_ticks(10000000), "second transport waypoint")
	check(eye.sim.deliver_specimen(0), "deliver second specimen")
	check(eye.sim.stage_campaign_optics("fracture-lot") and eye.sim.run_research_question("fracture-lot","inspect")["accepted"], "inspect second specimen")
	check(eye.sim.attach_tool(0) and eye.sim.seat_campaign_crusher("fracture-lot") and eye.sim.set_campaign_crusher_load(2), "prepare second mechanical experiment")
	check(eye.sim.run_research_question("fracture-lot","crush")["accepted"], "fracture second specimen")
	t.refresh()
	var separation := recommendation(t,"fracture-lot")
	check(separation.get("question_id") == "fragments" and separation.get("state") == "INSTRUMENT REQUIRED", "fracture changes recommendation to separation")
	check(same_evidence_advice(recommendation(t,"terminal-lot"), stronger), "independent lot conclusions retained")
	var final_save: String = eye.sim.save_json()
	check(eye.sim.load_json(final_save), "reload both knowledge records")
	t.refresh()
	check(same_evidence_advice(recommendation(t,"fracture-lot"), separation) and same_evidence_advice(recommendation(t,"terminal-lot"), stronger), "distinct advice survives reload")
	var reloaded := project_dependency(t,"battery")
	check(dependency_state(reloaded,"mechanical") == "EVIDENCE RECORDED" and dependency_state(reloaded,"structure") == "INSTRUMENT REQUIRED", "dependency reasoning reconstructed after reload")
	check(dependency_state(project_dependency(t,"solar"),"photovoltaic") == "INSTRUMENT REQUIRED", "solar not inferred from mechanical evidence")
	check(dependency_state(project_dependency(t,"propulsion"),"propulsion_design") == "BLOCKED BY PREREQUISITES", "propulsion remains unbuilt")
	check(eye.sim.detach_tool(0), "prepare collector for casting candidate")
	check(eye.sim.set_joint_targets(0,0.0,0.0,0.0) and eye.sim.advance_ticks(10000000), "return collector for casting candidate")
	var third: PackedFloat64Array = eye.sim.get_arm_points(0)[2]
	check(eye.sim.add_specimen("second-low",third[0],third[1],third[2],0.06,"cast-source",0.31), "register melt-capable specimen")
	check(eye.sim.grasp_specimen(0,"second-low"), "grasp casting specimen")
	route = eye.sim.plan_specimen_delivery(0)
	check(route.get("ok",false), "casting delivery plan")
	for a in route.get("waypoints",[]):
		check(eye.sim.set_joint_targets(0,a[0],a[1],a[2]) and eye.sim.advance_ticks(10000000), "casting transport waypoint")
	check(eye.sim.deliver_specimen(0), "deliver casting specimen")
	check(eye.sim.stage_campaign_optics("cast-source") and eye.sim.run_research_question("cast-source","inspect")["accepted"], "inspect casting specimen")
	check(eye.sim.attach_tool(0) and eye.sim.seat_campaign_crusher("cast-source"), "seat casting specimen")
	check(eye.sim.run_research_question("cast-source","electrical")["accepted"], "electrical screen casting specimen")
	check(eye.sim.seat_campaign_crusher("cast-source"), "reseat for heat pulse")
	check(eye.sim.run_research_question("cast-source","thermal")["accepted"], "thermal screen casting specimen")
	check(eye.sim.seat_campaign_crusher("cast-source") and eye.sim.run_research_question("cast-source","melt")["accepted"], "start qualifying melt")
	check(eye.sim.advance_ticks(300000000), "complete qualifying melt")
	t.refresh()
	check(recommendation(t,"cast-source").get("question_id") == "cast_blank", "Fix_It offers manufacturing after successful phase research")
	for i in range(t.sample_picker.item_count):
		if t.sample_picker.get_item_text(i).contains("cast-source"):
			t.pick_sample(i)
			break
	t.crusher_seat.pressed.emit()
	t.pick_question(find_question(t,"cast_blank"))
	check(not t.research_run.disabled, "manufacture enabled from evidence")
	var observer_baseline: String = ""
	# Fixture occupied prevents saving. Release and capture a baseline for a
	# twin run at identical power settings and native time steps.
	t.crusher_release.pressed.emit()
	observer_baseline = eye.sim.save_json()
	var twin: Object = ClassDB.instantiate("EverwardSim")
	check(eye.sim.load_json(observer_baseline) and twin.load_json(observer_baseline), "both runs restore identical fixed-step baseline")
	check(twin.seat_campaign_crusher("cast-source") and twin.run_research_question("cast-source","cast_blank")["accepted"], "unattended comparison starts")
	t.crusher_seat.pressed.emit()
	t.pick_question(find_question(t,"cast_blank"))
	t.research_run.pressed.emit()
	check(eye.sim.get_phase_cycle().get("operation") == "cast blank", "native manufacturing telemetry")
	eye._refresh()
	t.show_module("Observe")
	var view: VBoxContainer = t.process_view
	check(view.screen.visible and view.feed.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "earned eye enables live model")
	check(view.display_state == eye.sim.get_phase_cycle() and view.solid.visible and not view.liquid.visible, "initial solid and native telemetry")
	var start: Dictionary = eye.sim.get_phase_cycle()
	var energy_at_start: float = eye.sim.get_stored_energy_j()
	for i in range(10):
		t.refresh_process_view()
	check(eye.sim.get_phase_cycle() == start and eye.sim.get_stored_energy_j() == energy_at_start, "view refresh never drives simulation")
	check(eye.sim.advance_ticks(1000000) and twin.advance_ticks(1000000), "advance both runs")
	t.refresh_process_view()
	check(view.display_state == eye.sim.get_phase_cycle() and view.display_state["input_j"] > 0.0, "live temperature and energy update")
	check(eye.sim.allocate_power(0,0.0) and twin.allocate_power(0,0.0), "disconnect camera in active process")
	t.refresh_process_view()
	check(not view.screen.visible and view.display_state.is_empty() and view.feed.render_target_update_mode == SubViewport.UPDATE_DISABLED, "power loss immediately clears visual state")
	check(eye.sim.advance_ticks(1000000) and twin.advance_ticks(1000000), "process advances while blind")
	check(eye.sim.allocate_power(0,50.0) and twin.allocate_power(0,50.0), "restore camera power")
	eye._refresh()
	t.refresh_process_view()
	check(view.screen.visible and view.display_state == eye.sim.get_phase_cycle(), "restored view uses current telemetry")
	var saw_liquid := false
	var saw_molded := false
	for i in range(300):
		if eye.sim.get_phase_cycle().is_empty():
			break
		check(eye.sim.advance_ticks(500000) and twin.advance_ticks(500000), "advance matching process steps")
		t.refresh_process_view()
		if not view.display_state.is_empty():
			saw_liquid = saw_liquid or (view.liquid.visible and view.display_state["liquid_fraction"] > 0.0)
			saw_molded = saw_molded or (view.blank.visible and view.display_state["state"] == "cooling")
		if saw_liquid and saw_molded:
			break
	check(saw_liquid and saw_molded, "native liquid fraction and cooling drive reforming geometry")
	t.menu.hide()
	check(view.feed.render_target_update_mode == SubViewport.UPDATE_DISABLED and not view.screen.visible, "hidden terminal suspends viewport")
	check(eye.sim.advance_ticks(300000000) and twin.advance_ticks(300000000), "manufacturing continues with terminal closed")
	t.menu.show()
	t.show_module("Observe")
	check(view.display_state.is_empty() and not view.screen.visible, "completed process does not leave stale image")
	# The two runtimes can differ by floating-point rounding in the unrelated
	# hull thermal integrator. Require exact process receipts and inventory,
	# identical ticks and energy, and a tight tolerance for hull temperature.
	var observed: Dictionary = JSON.parse_string(eye.sim.save_json())
	var unattended: Dictionary = JSON.parse_string(twin.save_json())
	var op: Dictionary = observed["probes"][0]["probe"]
	var up: Dictionary = unattended["probes"][0]["probe"]
	check(absf(op["temperature_k"]-up["temperature_k"]) < 1e-9, "hull temperature agrees within numerical tolerance")
	op.erase("temperature_k")
	up.erase("temperature_k")
	check(observed == unattended, "observed and unattended outcomes identical apart from hull temperature rounding")
	t.show_module("Research")
	t.refresh()
	check(eye.sim.get_inventory_kg("cast-source") == 0 and eye.sim.get_inventory_kg("campaign-cast:cast-source") == 0.31, "banked output replaces feedstock")
	check(t.research_journal.text.contains("cast blank banked"), "manufacturing journal visible")
	var cast_save: String = eye.sim.save_json()
	check(not cast_save.is_empty() and eye.sim.load_json(cast_save) and eye.sim.save_json() == cast_save, "manufacturing persists without replay")
	# Restore the pre-casting state in the test harness only; exercise the
	# mutually exclusive alternative transformation on the very same feed.
	check(eye.sim.load_json(observer_baseline) and twin.load_json(observer_baseline), "refinement comparison baseline")
	t.refresh()
	check(not eye.sim.run_research_question("cast-source","refine")["accepted"], "refinement requires fixture")
	t.crusher_seat.pressed.emit()
	t.pick_question(find_question(t,"refine"))
	check(not t.research_run.disabled, "refinement enabled by melt evidence")
	t.research_run.pressed.emit()
	check(twin.seat_campaign_crusher("cast-source") and twin.run_research_question("cast-source","refine")["accepted"], "unattended refinement starts")
	eye._refresh()
	t.show_module("Observe")
	check(view.screen.visible and not view.residue.visible, "no rejected material from heating alone")
	var separating := false
	for i in range(300):
		if eye.sim.get_phase_cycle().is_empty():
			break
		check(eye.sim.advance_ticks(500000) and twin.advance_ticks(500000), "matching refinement steps")
		t.refresh_process_view()
		if view.display_state.get("state") == "separating" and view.display_state.get("separated_mass_kg",0.0) > 0.0:
			separating = true
			break
	check(separating and view.residue.visible and view.liquid.visible, "live separated material visualization")
	check(view.display_state == eye.sim.get_phase_cycle(), "view reflects native separation telemetry")
	check(eye.sim.get_inventory_kg("cast-source") == 0.31 and eye.sim.get_inventory_kg("campaign-refined:cast-source") == 0, "provisional separation not banked before cooldown")
	t.menu.hide()
	check(eye.sim.advance_ticks(300000000) and twin.advance_ticks(300000000), "refinement completes unattended")
	t.menu.show()
	t.show_module("Research")
	t.refresh()
	var product: float = eye.sim.get_inventory_kg("campaign-refined:cast-source")
	var rejected: float = eye.sim.get_inventory_kg("campaign-residue:cast-source")
	check(product > 0 and rejected > 0 and absf(product+rejected-0.31)<1e-12 and eye.sim.get_inventory_kg("cast-source")==0, "both output fractions conserve feed mass")
	check(product == twin.get_inventory_kg("campaign-refined:cast-source") and rejected == twin.get_inventory_kg("campaign-residue:cast-source"), "observation does not alter refinement outputs")
	check(eye.sim.get_stored_energy_j() == twin.get_stored_energy_j(), "observation does not alter refinement energy")
	check(t.research_journal.text.contains("refined and residue fractions banked") and t.research_journal.text.contains("target constituent"), "purity and journal readback")
	var refinement_save: String = eye.sim.save_json()
	check(not refinement_save.is_empty() and eye.sim.load_json(refinement_save) and eye.sim.save_json()==refinement_save, "persistent refinement roundtrip")
	var capacity_before: float = eye.sim.get_storage_capacity_kg()
	check(recommendation(t,"cast-source").get("question_id") == "qualify_tray", "Fix_It proposes processed-material qualification")
	check(not eye.sim.run_research_question("cast-source","install_tray")["accepted"], "installation requires all earlier stages")
	var component_steps := ["qualify_tray","form_tray","inspect_tray","install_tray"]
	for stage in range(component_steps.size()):
		t.show_module("Research")
		t.refresh()
		t.crusher_seat.pressed.emit()
		t.pick_question(find_question(t,component_steps[stage]))
		check(not t.research_run.disabled, "native tray stage enabled")
		t.research_run.pressed.emit()
		check(eye.sim.get_phase_cycle().get("operation") == "tray component", "component work telemetry")
		t.show_module("Observe")
		check(eye.sim.advance_ticks(500000), "advance tray work")
		t.refresh_process_view()
		check(view.screen.visible and view.display_state == eye.sim.get_phase_cycle() and view.blank.visible, "camera-gated tray observation")
		t.menu.hide()
		check(eye.sim.advance_ticks(10000000), "tray work completes unattended")
		t.menu.show()
		t.show_module("Research")
		t.refresh()
		check(eye.sim.get_storage_capacity_kg() == capacity_before+(0.5 if stage == 3 else 0.0), "only installation increases capacity")
		check(eye.sim.get_inventory_kg("campaign-refined:cast-source") == (product if stage == 0 else 0.0), "refined stock consumed only by forming")
		check(eye.sim.get_inventory_kg("campaign-tray:cast-source") == (product if stage in [1,2] else 0.0), "formed tray retained until installed")
		check(eye.sim.get_inventory_kg("campaign-residue:cast-source")==rejected, "residue retained")
		var stage_save: String = eye.sim.save_json()
		check(not stage_save.is_empty() and eye.sim.load_json(stage_save) and eye.sim.save_json()==stage_save, "persistent stage roundtrip")
	check(t.research_journal.text.contains("Auxiliary tray installed") and t.research_journal.text.contains("QC passed"), "installed component and qualification journal visible")
	eye.queue_free()
	print("RESEARCH_TERMINAL_", "PASS" if failures == 0 else "FAIL", " checks=", checks)
	quit(0 if failures == 0 else 1)
