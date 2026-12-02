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
	var campaign_save: String = eye.sim.save_json()
	check(not campaign_save.is_empty() and eye.sim.load_json(campaign_save), "ordinary campaign save reload")
	t.refresh()
	check(t.research_journal.text.contains("0.120000 m") and eye.sim.get_research_observations().size() == 1, "campaign observation survives reload")
	check(eye.sim.save_json() == campaign_save, "campaign save exact roundtrip")
	t.pick_question(find_question(t,"crush"))
	check(t.research_run.disabled, "unknown material response stays blocked")
	eye.queue_free()
	print("RESEARCH_TERMINAL_", "PASS" if failures == 0 else "FAIL", " checks=", checks)
	quit(0 if failures == 0 else 1)
