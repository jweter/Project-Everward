extends SceneTree
const Scene = preload("res://earned_eye/earned_eye.tscn")
var checks := 0
var failures := 0
const ScienceEvidence=preload("res://evidence.gd")
var science_evidence: RefCounted
var capture_science:=false
var capture_dir:=""
var science_frames: Array[String]=[]
var science_checkpoints: Array[Dictionary]=[]
const SCIENCE_FRAMES=["01_solid","02_heating","03_optics_offline","04_liquid","05_cast_cooling","06_separation","07_tray_forming","08_metrology"]

func setup_science_capture() -> bool:
	root.size=Vector2i(960,540)
	var args:=OS.get_cmdline_user_args()
	capture_science="--capture-science" in args
	if not capture_science:
		return true
	for arg in args:
		if arg.begins_with("--out="):
			capture_dir=arg.substr(6)
	if DisplayServer.get_name()=="headless" or "--exclusive" not in args:
		printerr("SCIENCE_CAPTURE_REFUSED: requires admitted exclusive renderer")
		return false
	if not capture_dir.is_absolute_path() or not DirAccess.dir_exists_absolute(capture_dir):
		printerr("SCIENCE_CAPTURE_REFUSED: fresh absolute output directory required")
		return false
	var dir:=DirAccess.open(capture_dir)
	if not dir.get_files().is_empty() or not dir.get_directories().is_empty():
		printerr("SCIENCE_CAPTURE_REFUSED: output directory not empty")
		return false
	root.size=Vector2i(960,540)
	science_evidence=ScienceEvidence.new("science_capture",args)
	return true

func science_frame(label: String, eye: Node, view: VBoxContainer, online: bool=true) -> void:
	var phase: Dictionary=eye.sim.get_phase_cycle()
	var tick: int=eye.sim.get_tick()
	var energy: float=eye.sim.get_stored_energy_j()
	check(not phase.is_empty() and not phase.get("operation","").is_empty(),label+" native process active")
	check(view.screen.visible==online and view.display_state==(phase if online else {}),label+" earned telemetry gate")
	check(view.feed.render_target_update_mode==(SubViewport.UPDATE_ALWAYS if online else SubViewport.UPDATE_DISABLED),label+" viewport gate")
	science_checkpoints.append({"name":label,"tick":tick,"reserve_j":energy,"optical_view":online,"telemetry":phase.duplicate(true) if online else {}})
	check(view.inspect_bar.visible==online,label+" inspection availability")
	if online:
		var saved: String=eye.sim.save_json()
		var size: Vector2=Vector2(view.feed.size)
		var safe:=Rect2(size*0.04,size*0.92)
		view.inspect_buttons[4].pressed.emit()
		for i in range(12):
			view.inspect_buttons[1].pressed.emit()
			check(view.inside_frame(view.process_rig,safe),label+" orbit safe "+str(i))
		check(is_zero_approx(view.inspect_yaw),label+" orbit closes")
		view.inspect_buttons[1].pressed.emit()
		var wide: float=view.fixture_camera.fov
		view.inspect_buttons[2].pressed.emit()
		var pose: Transform3D=view.fixture_camera.transform
		view.present(true,true,phase)
		check(view.inspect_yaw==30.0 and view.inspect_zoom==-4.0 and view.fixture_camera.transform.is_equal_approx(pose),label+" refresh preserves orbit and zoom")
		check(view.fixture_camera.fov<=maxf(6.0,wide-3.9),label+" zoom narrows the view")
		check(eye.sim.save_json()==saved,label+" inspection read-only")
	else:
		check(view.inspect_key.is_empty() and is_zero_approx(view.inspect_yaw),label+" offline clears inspection")
	if not capture_science:
		return
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	check(eye.sim.get_tick()==tick and eye.sim.get_stored_energy_j()==energy and eye.sim.get_phase_cycle()==phase,label+" capture is read-only")
	var frame:=root.get_texture().get_image()
	var valid: bool=frame!=null and not frame.is_empty() and frame.get_width()>=640 and frame.get_height()>=360
	check(valid,label+" real root viewport")
	if valid:
		var file:=label+".png"
		var saved: bool=frame.save_png(capture_dir.path_join(file))==OK
		check(saved,label+" PNG written")
		if saved:
			science_frames.append(file)

func finish_science_capture() -> void:
	var names: Array=[]
	for item in science_checkpoints:
		names.append(item["name"])
	check(names==SCIENCE_FRAMES,"all eight distinct science checkpoints reached in order")
	if not capture_science:
		return
	check(science_frames.size()==SCIENCE_FRAMES.size()+9,"all seventeen fresh rendered files")
	science_evidence.report["visual_status"]="REVIEW_REQUIRED"
	science_evidence.report["scenario"]="research regression; accelerated native steps and test-only setup, not an uninterrupted player campaign"
	science_evidence.report["frames"]=science_frames
	science_evidence.report["science_checkpoints"]=science_checkpoints
	if science_evidence.finish(capture_dir)!="PASS":
		failures+=1

## Desktop playtest mode "researchtest" (tools/godot/playtest/run_playtest.py).
const PlaytestEvidence = preload("res://earned_eye/playtest_evidence.gd")
var playtest: RefCounted = PlaytestEvidence.open("researchtest")
func finish_playtest(code: int) -> void:
	if playtest != null:
		playtest.finish(code)
	quit(code)
func check(ok: bool, label: String) -> void:
	checks += 1
	if playtest != null:
		playtest.check(label, ok)
	if science_evidence!=null:
		science_evidence.check(label,ok,"research regression")
	if not ok:
		failures += 1
		printerr("RESEARCH_FAIL " + label)
func find_question(t: CanvasLayer, id: String) -> int:
	for i in t.research_rows.size():
		if t.research_rows[i]["id"] == id:
			return i
	return -1
func instrument_project(t: CanvasLayer,id: String) -> Dictionary:
	for entry in t.entries:
		if entry["id"]=="instrument:"+id:
			return entry
	return {}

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
	if not setup_science_capture():
		finish_playtest(2)
		return
	var ordinary = Scene.instantiate()
	ordinary.running = false
	ordinary.research_demo = false
	get_root().add_child(ordinary)
	check(ordinary.ready_for_boot, "normal scene starts")
	if not ordinary.ready_for_boot:
		finish_playtest(1)
		return
	var ot: CanvasLayer = ordinary.terminal
	ot.show_module("Research")
	check(ot.research_available(), "native research bridge compiled and loaded")
	if not ot.research_available():
		finish_playtest(1)
		return
	check(not ordinary.sim.is_research_bench() and ordinary.sim.get_research_samples().is_empty(), "normal startup has no fixture samples")
	check(ordinary.sim.has_method("assemble_test_cell") and ordinary.sim.has_method("run_cell_step") and ordinary.sim.has_method("get_test_cells"), "experimental cell native bridge loaded")
	check(ot.cell_lab != null and ot.cell_lab.assembly_button.disabled and ot.cell_lab.run_button.disabled and ot.cell_lab.pack_button.disabled, "cell bench blocks missing physical samples")
	check(ordinary.sim.get_test_cells().is_empty() and not ordinary.sim.assemble_test_cell("a","a","a","a"), "no free experimental cell")
	check(ordinary.sim.get_storage_used_kg() == 0.0, "no free material in normal scene")
	check(ot.research_info.text.contains("No acquired research samples") and ot.research_run.disabled, "ordinary research blocked")
	check(ot.specimen_next.disabled and ot.specimen_summary.text.contains("No acquired"),"empty inventory no specimen advice")
	check(ot.specimen_view_button.disabled,"empty inventory no optical viewer")
	check(not ot.method_reference.visible and ot.method_reference.text.is_empty(),"no sample has no current method")
	var reference_save: String=ordinary.sim.save_json()
	var reference: String=ot.module_text("Knowledge",{})
	for name in ["XRF - X-ray fluorescence spectroscopy","ICP-OES - Inductively coupled plasma optical emission spectrometry","ICP-MS - Inductively coupled plasma mass spectrometry","HPLC - High-performance liquid chromatography","GC-MS - Gas chromatography-mass spectrometry","DSC - Differential scanning calorimetry","EIS - Electrochemical impedance spectroscopy"]:
		check(reference.contains(name),"authentic method reference "+name)
	check(reference.contains("NOT IMPLEMENTED") and ordinary.sim.save_json()==reference_save,"advanced methods are reference only")
	check(ot.Methods.describe("xrf").is_empty() and ot.Methods.describe("unknown_id").is_empty(),"unimplemented native IDs are not fabricated")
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
		finish_playtest(1)
		return
	var t: CanvasLayer = eye.terminal
	check(t.entries.size() == 6, "bench does not seed engineering advice")
	check(instrument_project(t,"metrology").is_empty(),"bench never unlocks instrument planning")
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
	check(t.specimen_summary.text.contains("historical evidence only") and t.specimen_summary.text.contains("fractured at 1000 N"),"consumed original specimen remains historical evidence")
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
	check(t.specimen_summary.text.contains("0.420 kg") and t.specimen_summary.text.contains("terminal-source") and t.specimen_summary.text.contains("Appearance: UNKNOWN"),"collected specimen summary preserves provenance and unknowns")
	check(t.specimen_next_id=="inspect" and not t.specimen_next.disabled,"specimen recommends optical test")
	check(t.specimen_view_button.disabled and t.specimen_receipt("terminal-lot").is_empty(),"unmeasured specimen cannot reveal geometry")
	var before_summary: String=eye.sim.save_json()
	t.specimen_next.pressed.emit()
	check(t.research_id=="inspect" and t.research_run.disabled and eye.sim.save_json()==before_summary,"recommendation selects blocked question without work")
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
	var instrument:=instrument_project(t,"metrology")
	check(instrument.get("lot")=="terminal-lot" and instrument.get("question_id")=="inspect" and instrument.get("state")=="RESEARCH BLOCKED","metrology route follows acquired precursor and native gate")
	check(instrument_project(t,"burn").get("state")=="RESEARCH REQUIRED" and not instrument_project(t,"burn").has("question_id"),"without a reaction cell its project asks for the part, not for a test")
	t.show_module("Engineering")
	for i in t.entries.size():
		if t.entries[i]["id"]=="instrument:metrology":
			t.inspect_index(i)
			break
	t.research_link.pressed.emit()
	check(t.active_module=="Research" and t.research_lot=="terminal-lot" and t.research_id=="inspect" and t.research_run.disabled and eye.sim.save_json()==before_dependency,"instrument navigation read-only and gated")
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
	check(t.specimen_summary.text.contains("0.120000 m") and t.specimen_summary.text.contains("Electrical: UNKNOWN") and t.specimen_next_id=="electrical","summary updates evidence without inferring chemistry")
	var after_summary: String=eye.sim.save_json()
	t.specimen_next.pressed.emit()
	check(t.research_id=="electrical" and eye.sim.save_json()==after_summary,"select next investigation is read-only")
	check(not t.specimen_view_button.disabled,"earned measured specimen opens viewer")
	eye._refresh()
	await process_frame
	var view_button: Button=t.specimen_view_button
	var view_pos:=view_button.get_global_rect().get_center()
	var view_motion:=InputEventMouseMotion.new()
	view_motion.position=view_pos
	view_motion.global_position=view_pos
	root.push_input(view_motion,true)
	var view_down:=InputEventMouseButton.new()
	view_down.button_index=MOUSE_BUTTON_LEFT
	view_down.position=view_pos
	view_down.global_position=view_pos
	view_down.pressed=true
	view_down.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(view_down,true)
	check(view_button.is_pressed(),"specimen viewer actual mouse down")
	t.refresh_research()
	check(view_button.is_pressed() and not view_button.disabled,"valid refresh preserves specimen button press")
	var view_up:=InputEventMouseButton.new()
	view_up.button_index=MOUSE_BUTTON_LEFT
	view_up.position=view_pos
	view_up.global_position=view_pos
	root.push_input(view_up,true)
	var sv: VBoxContainer=t.process_view
	check(t.active_module=="Observe" and sv.specimen_rig.visible and sv.screen.visible and not sv.cell_rig.visible and not sv.process_rig.visible,"selected specimen reconstruction exclusive")
	check(sv.status.text.contains("0.120000 m") and sv.status.text.contains("actual shape, surface texture and composition unknown"),"only native measured proxy and limitations displayed")
	var sr: Dictionary=t.specimen_receipt("terminal-lot")
	check(is_equal_approx(sv.optical_diameter(sr),0.12),"native diameter parsed")
	check(sv.diameter_gauge.visible and sv.diameter_gauge.get_child_count()==12 and sv.status.text.contains("12.000 mm each"),"diameter gauge uses measured dimension")
	check(not sv.volume_gauge.visible and sv.status.text.contains("Volume and apparent density: UNKNOWN"),"unearned volume and density hidden")
	var incomplete: Dictionary=sr.duplicate(true)
	incomplete["volume_proxy_cm3"]=905.0
	incomplete["density_proxy_kg_m3"]=420000.0/905.0
	check(sv.metrology_text(incomplete).is_empty(),"numbers without measurement receipt rejected")
	for i in range(12):
		sv.inspect_buttons[1].pressed.emit()
		check(sv.inside_frame(sv.specimen_rig,Rect2(Vector2(sv.feed.size)*0.04,Vector2(sv.feed.size)*0.92)),"specimen orbit safe "+str(i))
	sv.inspect_buttons[1].pressed.emit()
	t.refresh_process_view()
	check(sv.inspect_yaw==30.0 and sv.display_state==sr,"specimen refresh preserves angle")
	sv.present(true,false,{}, {},sr)
	check(not sv.specimen_rig.visible and not sv.screen.visible and sv.display_state.is_empty() and not sv.inspect_bar.visible,"optical loss clears specimen")
	var invalid:=sr.duplicate(true)
	invalid["remaining_kg"]=0.0
	sv.present(true,true,{}, {},invalid)
	check(not sv.specimen_rig.visible and sv.display_state.is_empty(),"consumed specimen proxy refused")
	invalid=sr.duplicate(true)
	invalid["optical_observation"]="unverified diameter 0.12 m"
	sv.present(true,true,{}, {},invalid)
	check(not sv.specimen_rig.visible,"unverified geometry refused")
	t.refresh_process_view()
	check(sv.specimen_rig.visible and eye.sim.save_json()==after_summary,"inspection is read-only")
	if capture_science:
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var specimen_frame:=root.get_texture().get_image()
		check(specimen_frame!=null and not specimen_frame.is_empty(),"specimen viewport rendered")
		if specimen_frame!=null and not specimen_frame.is_empty():
			var file: String="00_specimen_proxy.png"
			var saved: bool=specimen_frame.save_png(capture_dir.path_join(file))==OK
			check(saved,"specimen PNG saved")
			if saved:
				science_frames.append(file)
		check(eye.sim.save_json()==after_summary,"specimen capture read-only")
	t.show_module("Research")
	check(t.observed_specimen_lot.is_empty() and not sv.specimen_rig.visible,"leaving viewer clears selection")
	battery = project_dependency(t,"battery")
	check(dependency_state(battery,"optical") == "EVIDENCE RECORDED", "optical prerequisite satisfied")
	check(battery["next"].get("question_id") == "electrical", "battery next research changes to electrical test")
	check(dependency_state(battery,"conductivity") == "RESEARCH BLOCKED", "optics does not establish electrical properties")
	check(instrument_project(t,"metrology").get("question_id")=="electrical","metrology follows electrical prerequisite before melt")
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
	check(not eye.sim.run_research_question("terminal-lot","bias_pulse")["accepted"], "fixture prerequisite enforced")
	t.crusher_seat.pressed.emit()
	t.pick_question(find_question(t,"bias_pulse"))
	check(not t.research_run.disabled, "polarization precursor offered after actual screening")
	var before_bias: float = eye.sim.get_stored_energy_j()
	t.research_run.pressed.emit()
	check(eye.sim.get_stored_energy_j() == before_bias-20.0, "bias pulse costs native stored energy")
	check(t.research_journal.text.contains("Interface polarization only"), "bounded electrochemistry evidence in journal")
	check(t.research_run.disabled and eye.sim.get_inventory_kg("terminal-lot") == 0.42, "no duplicate or free material")
	var bias_save: String = eye.sim.save_json()
	check(not bias_save.is_empty() and eye.sim.load_json(bias_save), "polarization evidence campaign save/load")
	check(eye.sim.save_json() == bias_save, "polarization save exact roundtrip")
	battery = project_dependency(t,"battery")
	check(dependency_state(battery,"polarization") == "EVIDENCE RECORDED", "planner incorporates actual polarization evidence")
	check(dependency_state(battery,"chemistry") == "INSTRUMENT REQUIRED", "pulse does not qualify cell chemistry")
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
	check(stronger.get("state") == "INSTRUMENT REQUIRED" and String(stronger.get("title","")).contains("load that breaks it") and String(stronger.get("requirements","")).contains("strong press"), "maximum load names the press that goes further")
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
	check(instrument_project(t,"higher_load").get("state")=="RESEARCH REQUIRED" and not instrument_project(t,"higher_load").has("question_id"),"bounded maximum asks for the strong press, with no test to run yet")
	check(instrument_project(t,"fragments").get("state")=="RESEARCH REQUIRED" and not instrument_project(t,"fragments").has("question_id"),"fragment receipt identifies screen project without qualified part")
	var comparison_save: String=eye.sim.save_json()
	for i in range(t.sample_picker.item_count):
		if t.sample_picker.get_item_text(i)=="terminal-lot":
			t.pick_sample(i)
			break
	check(not t.comparison_picker.disabled and t.comparison_options.has("fracture-lot") and not t.comparison_options.has("terminal-lot"),"comparison offers distinct physical receipts")
	t.pick_comparison(t.comparison_options.find("fracture-lot")+1)
	check(t.comparison_summary.text.contains("A: terminal-lot | B: fracture-lot"),"comparison uses selected lots")
	check(t.comparison_summary.text.contains("120.000 mm / 120.000 mm"),"equal optical proxies independently earned")
	check(t.comparison_summary.text.contains("no fracture at") and t.comparison_summary.text.contains("fracture at"),"mechanical evidence differs without identification")
	check(t.comparison_summary.text.contains("Apparent density: UNKNOWN / UNKNOWN"),"unearned density remains unknown")
	check(t.comparison_summary.text.contains("zero = historical evidence") and t.comparison_summary.text.contains("0.420 / 0.000 kg"),"historical consumed specimen distinguished")
	check(t.comparison_summary.text.contains("does not establish composition"),"no identity inference")
	check(t.hypothesis_summary.text.contains("Matching diameter proxies") and t.hypothesis_summary.text.contains("Contrasting fracture evidence"),"hypothesis grounded in independently earned observations")
	check(t.hypothesis_summary.text.contains("confounder") and t.hypothesis_summary.text.contains("No causal conclusion"),"hypothesis states limitations")
	check(t.hypothesis_plan.is_empty() and t.hypothesis_button.disabled,"no retest of consumed original lot")
	var hypothesis_before: String=t.hypothesis_summary.text
	t.hypothesis_button.pressed.emit()
	check(eye.sim.save_json()==comparison_save,"blocked hypothesis cannot mutate native state")
	var comparison_text: String=t.comparison_summary.text
	t.refresh()
	check(t.comparison_lot=="fracture-lot" and t.comparison_summary.text==comparison_text,"comparison persists across refresh")
	check(t.hypothesis_summary.text==hypothesis_before,"hypothesis deterministic across refresh")
	check(eye.sim.save_json()==comparison_save,"comparison read-only")
	for i in range(t.sample_picker.item_count):
		if t.sample_picker.get_item_text(i)=="fracture-lot":
			t.pick_sample(i)
			break
	check(t.comparison_lot.is_empty() and not t.comparison_options.has("fracture-lot"),"self comparison refused")
	check(t.hypothesis_plan.is_empty() and t.hypothesis_summary.text.is_empty() and t.hypothesis_button.disabled,"self comparison clears hypothesis")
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
	check(view.heater.visible and not view.forming_head.visible and not view.separation_channel.visible and view.liquid.mesh==view.rectangular_pool,"casting selects thermal fixture and matching rectangular mold")
	# Real GUI press/release separated by an actual frame and native refresh.
	await process_frame
	t.module_scroll.ensure_control_visible(view.inspect_bar)
	await process_frame
	view.inspect_buttons[4].pressed.emit()
	var rotate: Button=view.inspect_buttons[1]
	var click_pos:=rotate.get_global_rect().get_center()
	var motion:=InputEventMouseMotion.new()
	motion.position=click_pos
	motion.global_position=click_pos
	root.push_input(motion,true)
	var down:=InputEventMouseButton.new()
	down.button_index=MOUSE_BUTTON_LEFT
	down.position=click_pos
	down.global_position=click_pos
	down.pressed=true
	down.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(down,true)
	check(rotate.is_pressed(),"active fixture real mouse down")
	await process_frame
	t.refresh_process_view()
	check(rotate.is_pressed() and rotate.has_focus(),"active fixture refresh retains input")
	var release_event:=InputEventMouseButton.new()
	release_event.button_index=MOUSE_BUTTON_LEFT
	release_event.position=click_pos
	release_event.global_position=click_pos
	root.push_input(release_event,true)
	check(view.inspect_yaw==30.0,"active fixture real mouse release rotates")
	await science_frame("01_solid",eye,view)
	var start: Dictionary = eye.sim.get_phase_cycle()
	var energy_at_start: float = eye.sim.get_stored_energy_j()
	for i in range(10):
		t.refresh_process_view()
	check(eye.sim.get_phase_cycle() == start and eye.sim.get_stored_energy_j() == energy_at_start, "view refresh never drives simulation")
	check(eye.sim.advance_ticks(1000000) and twin.advance_ticks(1000000), "advance both runs")
	t.refresh_process_view()
	check(view.display_state == eye.sim.get_phase_cycle() and view.display_state["input_j"] > 0.0, "live temperature and energy update")
	await science_frame("02_heating",eye,view)
	check(eye.sim.allocate_power(0,0.0) and twin.allocate_power(0,0.0), "disconnect camera in active process")
	t.refresh_process_view()
	check(not view.screen.visible and view.display_state.is_empty() and view.feed.render_target_update_mode == SubViewport.UPDATE_DISABLED, "power loss immediately clears visual state")
	check(not view.heater.visible and not view.forming_head.visible and not view.separation_channel.visible,"power loss clears specialized fixture models")
	await science_frame("03_optics_offline",eye,view,false)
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
			if not saw_liquid and view.liquid.visible and view.display_state["liquid_fraction"] > 0.0:
				saw_liquid=true
				await science_frame("04_liquid",eye,view)
			if not saw_molded and view.blank.visible and view.display_state["state"] == "cooling":
				saw_molded=true
				var solid_top: float=view.blank.position.y+0.11*view.blank.scale.y
				var liquid_bottom: float=view.liquid.position.y-0.10*view.liquid.scale.y
				check(absf(solid_top-liquid_bottom)<0.001,"cooling cast solid and liquid proxy layers meet without overlap")
				await science_frame("05_cast_cooling",eye,view)
		if saw_liquid and saw_molded:
			break
	check(saw_liquid and saw_molded, "native liquid fraction and cooling drive reforming geometry")
	t.menu.hide()
	check(view.feed.render_target_update_mode == SubViewport.UPDATE_DISABLED and not view.screen.visible, "hidden terminal suspends viewport")
	check(eye.sim.advance_ticks(300000000) and twin.advance_ticks(300000000), "manufacturing continues with terminal closed")
	t.menu.show()
	t.show_module("Observe")
	check(view.bench.visible and not view.process_rig.visible and view.display_state.get("test","")=="manufacturing", "a finished process gives way to its result: %s" % str(view.display_state))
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
	check(view.heater.visible and view.separation_channel.visible and not view.forming_head.visible and view.liquid.mesh==view.circular_pool,"refinement selects round pool and schematic reject channel")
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
	await science_frame("06_separation",eye,view)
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
	var hardware: Node3D = eye.installed_hardware
	check(hardware != null and hardware.mounts.size()==6,"actual wreck mounts resolved")
	if hardware==null:
		finish_playtest(1)
		return
	check(not hardware.parts["tray"].visible and not hardware.parts["battery"].visible,"no unearned hardware")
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
		if stage==1:
			check(view.display_state.get("state")=="tray forming","actual tray forming checkpoint")
			check(view.forming_head.visible and not view.heater.visible and not view.separation_channel.visible,"forming selects static press die without thermal or separation apparatus")
			await science_frame("07_tray_forming",eye,view)
			var native_state: Dictionary=eye.sim.get_phase_cycle()
			var native_tick: int=eye.sim.get_tick()
			var bad: Dictionary=native_state.duplicate()
			bad.erase("lot")
			view.present(true,true,bad)
			check(not view.screen.visible and view.display_state.is_empty() and view.feed.render_target_update_mode==SubViewport.UPDATE_DISABLED,"missing lot clears previously valid model")
			bad=native_state.duplicate()
			bad["lot"]=" "
			view.present(true,true,bad)
			check(not view.screen.visible and view.display_state.is_empty(),"blank lot rejected")
			bad=native_state.duplicate()
			bad["operation"]="solar collector"
			view.present(true,true,bad)
			check(not view.screen.visible and view.display_state.is_empty(),"mismatched operation and stage rejected")
			t.refresh_process_view()
			check(view.screen.visible and view.display_state==native_state and eye.sim.get_tick()==native_tick,"valid telemetry restores view without advancing work")
		t.menu.hide()
		check(eye.sim.advance_ticks(10000000), "tray work completes unattended")
		t.menu.show()
		t.show_module("Research")
		t.refresh()
		check(eye.sim.get_storage_capacity_kg() == capacity_before+(0.5 if stage == 3 else 0.0), "only installation increases capacity")
		check(hardware.parts["tray"].visible==(stage==3),"tray geometry only appears after native installation")
		check(not hardware.parts["battery"].visible,"tray cannot award battery geometry")
		check(eye.sim.get_inventory_kg("campaign-refined:cast-source") == (product if stage == 0 else 0.0), "refined stock consumed only by forming")
		check(eye.sim.get_inventory_kg("campaign-tray:cast-source") == (product if stage in [1,2] else 0.0), "formed tray retained until installed")
		check(eye.sim.get_inventory_kg("campaign-residue:cast-source")==rejected, "residue retained")
		var stage_save: String = eye.sim.save_json()
		check(not stage_save.is_empty() and eye.sim.load_json(stage_save) and eye.sim.save_json()==stage_save, "persistent stage roundtrip")
	check(t.research_journal.text.contains("Auxiliary tray installed") and t.research_journal.text.contains("QC passed"), "installed component and qualification journal visible")
	t.show_module("Hardware")
	check(t.hardware_view.screen.visible and hardware.installed["tray"]["lot"]=="campaign-tray:cast-source","hardware panel shows earned tray")
	# D16: the opening view holds every mount outline inside the picture, and
	# zoom controls actually change the frame and can be reset.
	var picture:=Rect2(0,0,1,1)
	for kind in hardware.mounts:
		for corner in t.hardware_view.outline(kind):
			check(picture.has_point(corner),"hardware picture frames the whole "+kind+" mount")
	check(t.hardware_view.state_of("tray")=="installed" and t.hardware_view.state_of("drive")=="empty","installed and empty mounts are told apart")
	var base_camera_size: float=t.hardware_view.camera.size
	t.hardware_view.zoom_in_button.pressed.emit()
	check(t.hardware_view.camera.size<base_camera_size,"zoom in narrows the frame")
	t.hardware_view.zoom_out_button.pressed.emit()
	t.hardware_view.zoom_out_button.pressed.emit()
	check(t.hardware_view.camera.size>base_camera_size,"zoom out widens the frame")
	t.hardware_view.reset_view_button.pressed.emit()
	check(is_equal_approx(t.hardware_view.camera.size,base_camera_size),"reset view restores the original frame")
	var mounted_save: String=eye.sim.save_json()
	for i in range(5):
		t.refresh_process_view()
	check(eye.sim.save_json()==mounted_save,"hardware view does not mutate simulation")
	check(eye.sim.allocate_power(0,0.0),"disconnect inspection optics")
	t.refresh_process_view()
	check(not t.hardware_view.screen.visible and t.hardware_view.feed.render_target_update_mode==SubViewport.UPDATE_DISABLED and hardware.parts["tray"].visible,"blind inspection hides image, not installed hardware")
	check(eye.sim.allocate_power(0,50.0),"restore inspection optics")
	eye._refresh()
	t.refresh_process_view()
	check(t.hardware_view.screen.visible,"inspection resumes")
	t.menu.hide()
	check(not t.hardware_view.screen.visible,"closed hardware view stops viewport")
	t.menu.show()
	check(eye.sim.load_json(mounted_save),"restore installed checkpoint")
	t.refresh()
	check(hardware.parts["tray"].visible and hardware.parts["tray"].get_meta("installed_lot")=="campaign-tray:cast-source","installation rehydrates from native save")
	check(eye.sim.load_json(refinement_save) and twin.load_json(refinement_save), "electrical alternative baseline")
	t.refresh()
	check(not hardware.parts["tray"].visible and not hardware.parts["tray"].has_meta("installed_lot"),"older save removes tray without phantom geometry")
	var electrical_steps := ["qualify_electrical","form_electrical","inspect_electrical"]
	for stage in range(electrical_steps.size()):
		t.show_module("Research")
		t.refresh()
		t.crusher_seat.pressed.emit()
		t.pick_question(find_question(t,electrical_steps[stage]))
		check(not t.research_run.disabled, "electrical stage ready")
		t.research_run.pressed.emit()
		check(twin.seat_campaign_crusher("cast-source") and twin.run_research_question("cast-source",electrical_steps[stage])["accepted"], "unattended electrical stage starts")
		check(eye.sim.get_phase_cycle().get("operation")=="electrical component", "native electrical telemetry")
		t.show_module("Observe")
		check(eye.sim.advance_ticks(500000) and twin.advance_ticks(500000), "advance electrical work")
		t.refresh_process_view()
		check(view.screen.visible and view.display_state==eye.sim.get_phase_cycle(), "camera-gated electrical observation")
		t.menu.hide()
		check(eye.sim.advance_ticks(10000000) and twin.advance_ticks(10000000), "electrical work completes unattended")
		t.menu.show()
		t.show_module("Research")
		t.refresh()
		check(eye.sim.get_inventory_kg("campaign-electrical:cast-source")==(0.0 if stage==0 else product), "electrical component mass ledger")
		check(eye.sim.get_inventory_kg("campaign-residue:cast-source")==rejected, "residue retained")
		check(eye.sim.get_stored_energy_j()==twin.get_stored_energy_j(), "view does not affect electrical energy")
		var electrical_save: String=eye.sim.save_json()
		check(not electrical_save.is_empty() and eye.sim.load_json(electrical_save) and twin.load_json(electrical_save), "electrical stage checkpoint")
	check(t.research_journal.text.contains("Electrical QC:") and t.research_journal.text.contains("electrical QC passed"), "electrical QC visible")
	var before_collector: String=eye.sim.save_json()
	# Research fixture uses the same native arm visual as the integrated opening.
	var arm_visual=preload("res://earned_eye/native_arm_visual.gd").new()
	eye.add_child(arm_visual)
	check(arm_visual.mount(eye.wreck_model),"actual XRF visual arm mount")
	eye.native_arm=arm_visual
	t.refresh()
	check(not arm_visual.xrf_attachment.visible,"no unearned XRF housing")
	# Separate branch of the earned conductor; never consume the same part twice.
	check(instrument_project(t,"xrf").get("question_id")=="install_xrf","XRF planner identifies earned precursor")
	check(not t.xrf_spectrum.visible,"no XRF spectrum before measurement")
	check(eye.sim.seat_campaign_crusher("cast-source"),"seat XRF precursor")
	t.refresh()
	t.pick_question(find_question(t,"install_xrf"))
	check(not t.research_run.disabled,"XRF installation ready")
	var xrf_initial_energy: float=eye.sim.get_stored_energy_j()
	t.research_run.pressed.emit()
	check(eye.sim.get_stored_energy_j()==xrf_initial_energy-500.0 and eye.sim.get_inventory_kg("campaign-electrical:cast-source")==0.0,"XRF installation debits part and energy")
	check(t.research_message.begins_with("Recorded: XRF installation"),"installation completion feedback is receipt-confirmed")
	check(instrument_project(t,"xrf").get("question_id")=="calibrate_xrf","XRF planner offers reference check")
	check(arm_visual.xrf_attachment.is_visible_in_tree() and arm_visual.xrf_attachment.get_meta("installed_lot","")=="campaign-electrical:cast-source","earned XRF housing follows port tool")
	check(not arm_visual.xrf_receipt.get("reference_checked",true),"installation does not imply reference check")
	var pose_before: String=eye.sim.save_json()
	arm_visual.sync(eye.sim,false)
	check(not arm_visual.xrf_attachment.visible and arm_visual.xrf_receipt.is_empty(),"optics loss clears XRF visual")
	arm_visual.sync(eye.sim,true)
	check(arm_visual.xrf_attachment.visible and eye.sim.save_json()==pose_before,"visual restore read-only")
	for i in range(t.sample_picker.item_count):
		if t.sample_picker.get_item_text(i)=="fracture-lot":
			t.pick_sample(i)
			break
	t.pick_question(find_question(t,"scan_xrf"))
	check(t.research_run.disabled and not t.xrf_spectrum.visible,"uncalibrated XRF cannot acquire spectrum")
	for i in range(t.sample_picker.item_count):
		if t.sample_picker.get_item_text(i)=="cast-source":
			t.pick_sample(i)
			break
	t.pick_question(find_question(t,"calibrate_xrf"))
	check(not t.research_run.disabled,"reference check ready")
	check(not t.entries.any(func(item): return String(item["id"]).begins_with("xrf:scan:")),"no screening recommendations before reference")
	check(t.method_reference.text.contains("Reference check required") and not t.xrf_spectrum.visible,"unverified reference is clearly distinguished from installed housing")
	t.research_run.pressed.emit()
	check(eye.sim.get_stored_energy_j()==xrf_initial_energy-600.0 and t.research_journal.text.contains("synthetic reference"),"reference check recorded")
	check(t.research_message.begins_with("Recorded: XRF synthetic reference check"),"reference completion feedback")
	check(instrument_project(t,"xrf").get("state")=="PROTOTYPE REFERENCE CHECKED","reference check advances planner")
	check(t.entries.any(func(item): return item["id"]=="xrf:scan:fracture-lot" and item["question_id"]=="scan_xrf" and item["state"]=="EXPERIMENT AVAILABLE"),"earned reference enables retained-fragment screening project")
	check(not t.entries.any(func(item): return item["id"]=="xrf:scan:cast-source"),"consumed conductor not proposed for screening")
	check(arm_visual.xrf_receipt.get("reference_checked",false),"hardware reference status tracks receipt")
	check(t.method_reference.text.contains("Synthetic energy-axis reference: Fe 6.40 keV | Cu 8.05 keV") and t.method_reference.text.contains("Not concentration calibration"),"reference panel exposes earned reference and limitation")
	var reference_record: Dictionary={}
	for record in eye.sim.get_research_knowledge():
		if record.get("lot")=="cast-source":
			reference_record=record
			break
	var reference_forged: Dictionary=reference_record.duplicate(true)
	reference_forged["xrf_reference_kev"]=PackedFloat64Array([1.0,8.05])
	check(t.xrf_spectrum.reference_summary(reference_forged).contains("invalid"),"malformed reference withheld")
	reference_forged=reference_record.duplicate(true)
	reference_forged["xrf_calibration_tick"]=int(reference_forged["xrf_install_tick"])-1
	check(t.xrf_spectrum.reference_summary(reference_forged).contains("invalid"),"premature reference withheld")
	var xrf_hardware_save: String=eye.sim.save_json()
	t.show_module("Hardware")
	check(t.hardware_view.xrf_focus.visible and t.hardware_view.status.text.contains("X-ray fluorescence spectroscopy"),"XRF hardware listed")
	t.hardware_view.xrf_focus.button_pressed=true
	check(t.hardware_view.status.text.contains("PORT XRF PROTOTYPE") and is_equal_approx(t.hardware_view.camera.size,0.40),"XRF close-up selected")
	if capture_science:
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var xrf_hardware_frame:=root.get_texture().get_image()
		check(xrf_hardware_frame!=null and not xrf_hardware_frame.is_empty(),"XRF hardware rendered")
		if xrf_hardware_frame!=null and not xrf_hardware_frame.is_empty():
			var file: String="15_xrf_hardware.png"
			var saved: bool=xrf_hardware_frame.save_png(capture_dir.path_join(file))==OK
			check(saved,"XRF hardware PNG")
			if saved:
				science_frames.append(file)
	check(eye.sim.save_json()==xrf_hardware_save,"hardware inspection read-only")
	t.hardware_view.xrf_focus.button_pressed=false
	t.show_module("Research")
	for i in range(t.sample_picker.item_count):
		if t.sample_picker.get_item_text(i)=="fracture-lot":
			t.pick_sample(i)
			break
	t.pick_question(find_question(t,"scan_xrf"))
	check(not t.research_run.disabled and not t.xrf_spectrum.visible,"earned XRF scan ready but no evidence yet")
	check(not t.xrf_report_button.visible and not t.xrf_report.visible,"unmeasured specimen has no report")
	check(t.research_info.text.contains("Transaction: 150 J") and t.research_info.text.contains("reserve after transaction"),"live screening energy preview")
	check(t.xrf_spectrum.energy_preview("scan_xrf","blocked",100.0).contains("shortfall 50.0 J"),"energy shortfall shown")
	check(t.xrf_spectrum.energy_preview("calibrate_xrf","ready",NAN).contains("reserve unknown"),"invalid reserve never predicted")
	check(t.xrf_spectrum.energy_preview("melt","ready",1000.0).is_empty(),"unrelated experiment does not inherit XRF cost")
	var xrf_mass: float=eye.sim.get_storage_used_kg()
	t.research_run.pressed.emit()
	check(eye.sim.get_stored_energy_j()==xrf_initial_energy-750.0 and eye.sim.get_storage_used_kg()==xrf_mass,"scan energy debited, mass conserved")
	check(t.research_message.begins_with("Recorded: XRF diagnostic spectrum"),"scan completion feedback")
	check(t.xrf_spectrum.receipt_feedback("scan_xrf","missing",eye.sim.get_research_knowledge()).contains("not yet visible"),"missing receipt never claimed complete")
	check(t.research_run.disabled and t.xrf_spectrum.visible and t.xrf_spectrum.channels.size()==6,"recorded channels visible, replay disabled")
	check(not t.research_info.text.contains("reserve after transaction"),"completed scan has no repeat-spend preview")
	check(not t.entries.any(func(item): return item["id"]=="xrf:scan:fracture-lot"),"completed scan removed from engineering queue")
	check(t.research_journal.text.contains("No concentrations or compound identity") and t.research_journal.text.contains("6.40 keV"),"method and limitations shown")
	var xrf_ui_save: String=eye.sim.save_json()
	check(eye.sim.load_json(xrf_ui_save) and eye.sim.save_json()==xrf_ui_save,"XRF evidence survives exact save roundtrip")
	t.refresh()
	check(t.xrf_spectrum.visible and eye.sim.save_json()==xrf_ui_save,"spectrum refresh is read-only")
	var selected_sample_index: int=t.sample_picker.selected
	var selected_question_index: int=find_question(t,"scan_xrf")
	t.sample_picker.set_item_metadata(selected_sample_index,"sample-stability-probe")
	t.question_picker.set_item_metadata(selected_question_index,"question-stability-probe")
	t.refresh()
	check(t.sample_picker.selected==selected_sample_index and t.sample_picker.get_item_metadata(selected_sample_index)=="sample-stability-probe","unchanged sample picker preserves items")
	check(t.question_picker.is_selected(selected_question_index) and t.question_picker.get_item_metadata(selected_question_index)=="question-stability-probe","unchanged question picker preserves items")
	check(t.research_lot=="fracture-lot" and t.research_id=="scan_xrf" and eye.sim.save_json()==xrf_ui_save,"selection stable and read-only")
	var xrf_record: Dictionary={}
	for record in eye.sim.get_research_knowledge():
		if record.get("lot")=="fracture-lot":
			xrf_record=record
			break
	check(xrf_record.get("xrf_model_version")==2 and xrf_record["xrf_channels"][0]["element"]=="Ti","new scan earns six versioned channels")
	check(t.method_reference.text.contains("source "+String(xrf_record["source_body_id"])) and t.method_reference.text.contains("Current matching-form inventory"),"XRF evidence identifies original physical source")
	var wrong_scope: Dictionary=xrf_record.duplicate(true)
	wrong_scope["delivery_tick"]=int(wrong_scope["xrf_scan_tick"])+1
	check(t.xrf_spectrum.validated_channels(wrong_scope).is_empty(),"scan before delivery refused")
	wrong_scope=xrf_record.duplicate(true)
	wrong_scope["source_body_id"]=""
	check(t.xrf_spectrum.validated_channels(wrong_scope).is_empty(),"missing physical source refused")
	check(t.xrf_spectrum.scope_summary(xrf_record,0.0).contains("Historical scope only"),"historical scan cannot identify processed descendants")
	var legacy_xrf: Dictionary=xrf_record.duplicate(true)
	legacy_xrf["xrf_model_version"]=1
	legacy_xrf["xrf_channels"]=[xrf_record["xrf_channels"][2],xrf_record["xrf_channels"][4],xrf_record["xrf_channels"][5]]
	check(t.xrf_spectrum.validated_channels(legacy_xrf).size()==3,"legacy XRF channels stay readable")
	legacy_xrf["xrf_model_version"]=3
	check(t.xrf_spectrum.validated_channels(legacy_xrf).is_empty(),"unsupported XRF model withheld")
	# Earn a genuinely independent comparison spectrum, not synthetic evidence.
	check(eye.sim.run_research_question("terminal-lot","scan_xrf")["accepted"],"second physical specimen earns independent XRF scan")
	var paired_save: String=eye.sim.save_json()
	check(eye.sim.get_stored_energy_j()==xrf_initial_energy-900.0 and eye.sim.get_storage_used_kg()==xrf_mass,"paired XRF scan cost and mass")
	t.refresh()
	var other_xrf: Dictionary={}
	for record in eye.sim.get_research_knowledge():
		if record.get("lot")=="terminal-lot":
			other_xrf=record
			break
	var comparison: String=t.xrf_spectrum.comparison_text(xrf_record,other_xrf)
	check(comparison.contains("Acquired form: fragments / intact") and comparison.contains("Different specimen forms"),"XRF comparison identifies acquisition conditions")
	check(comparison.contains("Ti:") and comparison.contains("Zn:") and comparison.contains("not concentrations"),"paired channel counts and limitation")
	check(t.xrf_spectrum.comparison_text(xrf_record,xrf_record).is_empty(),"self comparison refused")
	var partial_xrf: Dictionary=other_xrf.duplicate(true)
	partial_xrf["xrf_model_version"]=1
	partial_xrf["xrf_channels"]=[other_xrf["xrf_channels"][2],other_xrf["xrf_channels"][4],other_xrf["xrf_channels"][5]]
	check(t.xrf_spectrum.comparison_text(xrf_record,partial_xrf).contains("Ti: %d / UNKNOWN"%xrf_record["xrf_channels"][0]["counts"]),"legacy missing channel is unknown")
	t.pick_comparison(t.comparison_options.find("terminal-lot")+1)
	check(t.comparison_summary.text.contains("XRF diagnostic counts") and eye.sim.save_json()==paired_save,"actual comparison panel is read-only")
	var catalog: String=t.module_text("Knowledge",t.latest_snapshot)
	check(catalog.contains("EARNED XRF EVIDENCE | 2 specimen scans") and catalog.contains("fracture-lot | fragments | model v2") and catalog.contains("terminal-lot | intact | model v2"),"Knowledge indexes both earned specimens")
	check(catalog.find("fracture-lot | fragments")<catalog.find("terminal-lot | intact") and eye.sim.save_json()==paired_save,"catalog deterministic and read-only")
	check(eye.sim.load_json(xrf_ui_save),"restore first scan for independent regression")
	t.refresh()
	check(t.comparison_summary.text.contains("UNKNOWN until both specimens"),"rollback removes second spectrum")
	check(t.module_text("Knowledge",t.latest_snapshot).contains("EARNED XRF EVIDENCE | 1 specimen scans"),"Knowledge catalog removes rolled back scan")
	t.pick_comparison(0)
	var invalid_xrf: Dictionary=xrf_record.duplicate(true)
	invalid_xrf["xrf_channels"][0]["counts"]=-1
	t.xrf_spectrum.present(invalid_xrf)
	check(not t.xrf_spectrum.visible,"invalid channel withheld")
	t.refresh()
	check(t.xrf_spectrum.visible,"native receipt restores chart")
	if capture_science:
		await process_frame
		var xrf_scroll: ScrollContainer=t.xrf_spectrum.get_parent().get_parent()
		xrf_scroll.ensure_control_visible(t.xrf_spectrum)
		t.module_scroll.ensure_control_visible(xrf_scroll)
		await process_frame
		await RenderingServer.frame_post_draw
		var xrf_frame:=root.get_texture().get_image()
		check(xrf_frame!=null and not xrf_frame.is_empty(),"XRF rendered viewport")
		if xrf_frame!=null and not xrf_frame.is_empty():
			var file: String="14_xrf_screening.png"
			var saved: bool=xrf_frame.save_png(capture_dir.path_join(file))==OK
			check(saved,"XRF PNG")
			if saved:
				science_frames.append(file)
		check(eye.sim.save_json()==xrf_ui_save,"XRF capture is read-only")
	check(t.xrf_report_button.visible and not t.xrf_report.visible,"earned report initially collapsed")
	t.xrf_report_button.button_pressed=true
	check(t.xrf_report.visible and t.xrf_report.text.contains("Titanium (Ti): 4.51 keV") and t.xrf_report.text.contains("Zinc (Zn): 8.64 keV"),"full scientific report names elements and energies")
	check(t.xrf_report.text.contains("no validated detection limit") or t.xrf_report.text.contains("No validated detection limit"),"report teaches analytical uncertainty")
	t.refresh()
	check(t.xrf_report.visible and eye.sim.save_json()==xrf_ui_save,"report preserves visibility and is read-only")
	if capture_science:
		await process_frame
		t.module_scroll.ensure_control_visible(t.xrf_report)
		await process_frame
		await RenderingServer.frame_post_draw
		var report_frame:=root.get_texture().get_image()
		check(report_frame!=null and not report_frame.is_empty(),"XRF scientific report viewport")
		if report_frame!=null and not report_frame.is_empty():
			var file: String="16_xrf_scientific_report.png"
			var saved: bool=report_frame.save_png(capture_dir.path_join(file))==OK
			check(saved,"XRF report PNG")
			if saved:
				science_frames.append(file)
	check(eye.sim.save_json()==xrf_ui_save,"report capture read-only")
	check(eye.sim.load_json(before_collector),"restore separate precursor baseline")
	t.refresh()
	check(not t.xrf_spectrum.visible,"rollback removes spectrum")
	check(not t.xrf_report_button.visible and not t.xrf_report.visible and t.xrf_report.text.is_empty(),"rollback removes stale scientific report")
	check(not arm_visual.xrf_attachment.visible and not arm_visual.xrf_attachment.has_meta("installed_lot"),"rollback removes XRF hardware")
	arm_visual.authored_shoulder.show()
	eye.native_arm=null
	arm_visual.queue_free()
	for i in range(t.sample_picker.item_count):
		if t.sample_picker.get_item_text(i)=="cast-source":
			t.pick_sample(i)
			break
	check(not hardware.parts["screen"].visible,"uninstalled screen hidden")
	# Branch from earned precursor; the original campaign history is restored for other tests.
	check(eye.sim.get_inventory_kg("campaign-fragments:fracture-lot")==0.31,"intact fragment lot available")
	t.refresh()
	check(instrument_project(t,"fragments").get("lot")=="cast-source" and instrument_project(t,"fragments").get("question_id")=="install_fragment_screen","screen project links qualified precursor")
	check(eye.sim.seat_campaign_crusher("cast-source"),"seat screen precursor")
	t.refresh()
	t.pick_question(find_question(t,"install_fragment_screen"))
	check(not t.research_run.disabled,"earned screen installation ready")
	var screen_energy: float=eye.sim.get_stored_energy_j()
	t.research_run.pressed.emit()
	check(eye.sim.get_stored_energy_j()==screen_energy-200.0 and eye.sim.get_inventory_kg("campaign-electrical:cast-source")==0,"screen installation debits energy and conductor")
	check(instrument_project(t,"fragments").get("state")=="PROTOTYPE INSTALLED","native receipt marks screen installed")
	check(hardware.parts["screen"].visible and hardware.parts["screen"].get_meta("installed_lot")=="campaign-electrical:cast-source","earned screen mounts at native receipt")
	t.show_module("Hardware")
	check(t.hardware_view.screen.visible and t.hardware_view.status.text.contains("fragment classification attachment"),"installed hardware readout")
	if capture_science:
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var hardware_frame:=root.get_texture().get_image()
		check(hardware_frame!=null and not hardware_frame.is_empty(),"screen hardware actual rendered viewport")
		if hardware_frame!=null and not hardware_frame.is_empty():
			var file: String="09_screen_hardware.png"
			var saved: bool=hardware_frame.save_png(capture_dir.path_join(file))==OK
			check(saved,"screen hardware PNG")
			if saved:
				science_frames.append(file)
	t.show_module("Research")
	for i in range(t.sample_picker.item_count):
		if t.sample_picker.get_item_text(i)=="fracture-lot":
			t.pick_sample(i)
			break
	t.pick_question(find_question(t,"fragments"))
	check(not t.research_run.disabled,"installed screen enables fragment classification")
	var sort_energy: float=eye.sim.get_stored_energy_j()
	var sort_mass: float=eye.sim.get_storage_used_kg()
	t.research_run.pressed.emit()
	var fine: float=eye.sim.get_inventory_kg("campaign-sieve-fine:fracture-lot")
	var coarse: float=eye.sim.get_inventory_kg("campaign-sieve-coarse:fracture-lot")
	check(fine>0.0 and coarse>0.0 and is_equal_approx(fine+coarse,0.31) and is_equal_approx(eye.sim.get_storage_used_kg(),sort_mass),"classification conserves all mass")
	check(eye.sim.get_stored_energy_j()==sort_energy-50.0 and eye.sim.get_inventory_kg("campaign-fragments:fracture-lot")==0.0,"classification debits energy and input")
	check(t.research_journal.text.contains("Fragment classification:") and t.research_run.disabled,"receipt shown and replay disabled")
	var sorted_save: String=eye.sim.save_json()
	check(not sorted_save.is_empty() and eye.sim.load_json(sorted_save) and eye.sim.save_json()==sorted_save,"classification save roundtrip")
	t.refresh()
	check(not t.specimen_view_button.disabled and t.specimen_view_button.text.contains("fractions"),"retained fractions unlock viewer")
	await process_frame
	t.module_scroll.ensure_control_visible(t.specimen_view_button)
	await process_frame
	var fraction_button: Button=t.specimen_view_button
	var fraction_pos:=fraction_button.get_global_rect().get_center()
	var fraction_motion:=InputEventMouseMotion.new()
	fraction_motion.position=fraction_pos
	fraction_motion.global_position=fraction_pos
	root.push_input(fraction_motion,true)
	var fraction_down:=InputEventMouseButton.new()
	fraction_down.button_index=MOUSE_BUTTON_LEFT
	fraction_down.position=fraction_pos
	fraction_down.global_position=fraction_pos
	fraction_down.pressed=true
	fraction_down.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(fraction_down,true)
	check(fraction_button.is_pressed(),"fraction viewer real mouse down")
	t.refresh_research()
	check(fraction_button.is_pressed() and not fraction_button.disabled,"fraction refresh preserves press")
	var fraction_release:=InputEventMouseButton.new()
	fraction_release.button_index=MOUSE_BUTTON_LEFT
	fraction_release.position=fraction_pos
	fraction_release.global_position=fraction_pos
	root.push_input(fraction_release,true)
	check(view.fraction_bins.is_visible_in_tree() and not view.specimen_sphere.visible and not view.diameter_gauge.visible,"classified fractions not original sphere")
	check(view.status.text.contains("Particle diameters") and view.status.text.contains("UNKNOWN"),"no invented fraction properties")
	check(is_equal_approx(view.fraction_bars[0].scale.y,fine/(fine+coarse)) and is_equal_approx(view.fraction_bars[1].scale.y,coarse/(fine+coarse)),"bars reflect recorded mass shares")
	for i in range(12):
		view.inspect_buttons[1].pressed.emit()
		check(view.inside_frame(view.specimen_rig,Rect2(Vector2(view.feed.size)*0.04,Vector2(view.feed.size)*0.92)),"fraction orbit fits "+str(i))
	var receipt: Dictionary=t.specimen_receipt("fracture-lot")
	var invalid_fraction: Dictionary=receipt.duplicate(true)
	invalid_fraction["fine_remaining_kg"]=0.0
	view.present(true,true,{}, {},invalid_fraction)
	check(not view.specimen_rig.visible and not view.screen.visible,"missing fraction hides reconstruction")
	t.refresh_process_view()
	check(view.fraction_bins.is_visible_in_tree() and eye.sim.save_json()==sorted_save,"fraction view read-only")
	if capture_science:
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var fraction_frame:=root.get_texture().get_image()
		check(fraction_frame!=null and not fraction_frame.is_empty(),"fractions actual rendered viewport")
		if fraction_frame!=null and not fraction_frame.is_empty():
			var file: String="10_fraction_examination.png"
			var saved: bool=fraction_frame.save_png(capture_dir.path_join(file))==OK
			check(saved,"fraction PNG")
			if saved:
				science_frames.append(file)
		check(eye.sim.save_json()==sorted_save,"rendered fractions read-only")
	view.present(true,false,{}, {},receipt)
	check(not view.screen.visible and view.display_state.is_empty(),"optical gate clears fractions")
	t.show_module("Research")
	check(t.research_journal.text.contains("Fine fraction resistance (1 V contact proxy): UNKNOWN") and t.research_journal.text.contains("Coarse fraction resistance (1 V contact proxy): UNKNOWN"),"classification alone grants no electrical evidence")
	t.pick_question(find_question(t,"fine_electrical"))
	check(not t.research_run.disabled,"fine fraction independent electrical question ready")
	var fraction_energy_before: float=eye.sim.get_stored_energy_j()
	var fraction_mass_before: float=eye.sim.get_storage_used_kg()
	t.research_run.pressed.emit()
	check(t.research_journal.text.contains("Fine fraction resistance (1 V contact proxy):") and not t.research_journal.text.contains("Fine fraction resistance (1 V contact proxy): UNKNOWN") and t.research_journal.text.contains("Coarse fraction resistance (1 V contact proxy): UNKNOWN"),"fine experiment does not reveal coarse result")
	check(t.research_run.disabled and eye.sim.get_stored_energy_j()==fraction_energy_before-25.0,"fine result debited once")
	t.pick_question(find_question(t,"coarse_electrical"))
	check(not t.research_run.disabled,"coarse fraction independent question ready")
	t.research_run.pressed.emit()
	check(not t.research_journal.text.contains("Coarse fraction resistance (1 V contact proxy): UNKNOWN"),"coarse result independently earned")
	check(eye.sim.get_stored_energy_j()==fraction_energy_before-50.0 and eye.sim.get_storage_used_kg()==fraction_mass_before,"both experiments conserve material and debit energy")
	var fraction_measured_save: String=eye.sim.save_json()
	check(eye.sim.load_json(fraction_measured_save) and eye.sim.save_json()==fraction_measured_save,"fraction measurement persistence")
	t.refresh()
	t.specimen_view_button.pressed.emit()
	check(view.status.text.contains("Fine fraction resistance") and view.status.text.contains("Coarse fraction resistance") and not view.status.text.contains("proxy): UNKNOWN"),"fraction observation shows both earned measurements")
	check(eye.sim.save_json()==fraction_measured_save,"fraction inspection remains read-only")
	if capture_science:
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var electrical_frame:=root.get_texture().get_image()
		check(electrical_frame!=null and not electrical_frame.is_empty(),"fraction electrical real viewport")
		if electrical_frame!=null and not electrical_frame.is_empty():
			var file: String="11_fraction_electrical.png"
			var saved: bool=electrical_frame.save_png(capture_dir.path_join(file))==OK
			check(saved,"fraction electrical PNG")
			if saved:
				science_frames.append(file)
		check(eye.sim.save_json()==fraction_measured_save,"fraction electrical capture read-only")
	t.show_module("Research")
	check(t.research_journal.text.contains("Fine fraction heat response (10 J pulse): UNKNOWN") and t.research_journal.text.contains("Coarse fraction heat response (10 J pulse): UNKNOWN"),"electrical evidence does not grant thermal evidence")
	t.pick_question(find_question(t,"fine_thermal"))
	check(not t.research_run.disabled,"fine thermal independent question ready")
	var heat_energy: float=eye.sim.get_stored_energy_j()
	t.research_run.pressed.emit()
	check(not t.research_journal.text.contains("Fine fraction heat response (10 J pulse): UNKNOWN") and t.research_journal.text.contains("Coarse fraction heat response (10 J pulse): UNKNOWN"),"fine heat test does not disclose coarse")
	check(t.research_run.disabled and eye.sim.get_stored_energy_j()==heat_energy-50.0,"fine heat cost and replay gate")
	t.pick_question(find_question(t,"coarse_thermal"))
	check(not t.research_run.disabled,"coarse thermal independent question ready")
	t.research_run.pressed.emit()
	check(not t.research_journal.text.contains("Coarse fraction heat response (10 J pulse): UNKNOWN"),"coarse thermal independently earned")
	check(eye.sim.get_stored_energy_j()==heat_energy-100.0 and eye.sim.get_storage_used_kg()==fraction_mass_before,"both heat tests conserve material and debit energy")
	var heated_save: String=eye.sim.save_json()
	check(eye.sim.load_json(heated_save) and eye.sim.save_json()==heated_save,"fraction heat evidence persists")
	t.refresh()
	t.specimen_view_button.pressed.emit()
	check(view.status.text.contains("Fine fraction heat response") and view.status.text.contains("Coarse fraction heat response") and not view.status.text.contains("pulse): UNKNOWN"),"both earned heat results shown")
	check(eye.sim.save_json()==heated_save,"thermal inspection read-only")
	var analyzed: Dictionary=view.fraction_analysis(view.display_state)
	check(is_equal_approx(analyzed.get("fine_conductance_s",0.0),1.0/49696.0) and is_equal_approx(analyzed.get("coarse_conductance_s",0.0),1.0/72.0),"contact conductance derived independently")
	check(is_equal_approx(analyzed.get("fine_response_j_kg_k",0.0),10.0/(fine*float(view.display_state["fine_rise_k"]))) and is_equal_approx(analyzed.get("coarse_response_j_kg_k",0.0),10.0/(coarse*float(view.display_state["coarse_rise_k"]))),"heat response normalized by actual fraction mass")
	var incomplete_analysis: Dictionary=view.display_state.duplicate(true)
	incomplete_analysis.erase("coarse_thermal_tick")
	check(not view.fraction_analysis(incomplete_analysis).has("coarse_response_j_kg_k"),"unearned thermal result not derived")
	incomplete_analysis["fine_resistance_ohm"]=0.0
	check(not view.fraction_analysis(incomplete_analysis).has("fine_conductance_s"),"zero resistance rejected")
	check(view.fraction_analysis_text(view.display_state).contains("packing/contact geometry") and view.fraction_analysis_text(view.display_state).contains("690.22"),"ratio and confounder displayed")
	check(eye.sim.save_json()==heated_save,"derived analysis read-only")
	await process_frame
	await process_frame
	var viewport_rect: Rect2=view.screen.get_global_rect()
	var scroll_rect: Rect2=t.module_scroll.get_global_rect()
	check(view.compact_layout and view.compact_header.visible and view.status.get_index()>view.screen.get_index(),"compact fraction layout keeps long results below viewer")
	check(scroll_rect.encloses(viewport_rect),"fraction viewport fully visible without scrolling at 960x540")
	check(view.status.text.contains("mass-normalized heat response"),"full derived measurements retained below viewer")
	var view_order: int=view.status.get_index()
	t.refresh_process_view()
	check(view.status.get_index()==view_order and view.compact_layout,"steady-state refresh retains layout")
	if capture_science:
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var heat_frame:=root.get_texture().get_image()
		check(heat_frame!=null and not heat_frame.is_empty(),"fraction thermal real viewport")
		if heat_frame!=null and not heat_frame.is_empty():
			var file: String="12_fraction_thermal.png"
			var saved: bool=heat_frame.save_png(capture_dir.path_join(file))==OK
			check(saved,"fraction thermal PNG")
			if saved:
				science_frames.append(file)
		check(eye.sim.save_json()==heated_save,"fraction thermal capture read-only")
	t.show_module("Research")
	t.pick_question(find_question(t,"compact_coarse"))
	check(not t.research_run.disabled,"characterized coarse fraction can be selected for compaction")
	var coupon_energy: float=eye.sim.get_stored_energy_j()
	t.research_run.pressed.emit()
	check(eye.sim.get_inventory_kg("campaign-sieve-coarse:fracture-lot")==0.0 and is_equal_approx(eye.sim.get_inventory_kg("campaign-coupon-coarse:fracture-lot"),coarse),"selected fraction moved into coupon")
	check(is_equal_approx(eye.sim.get_inventory_kg("campaign-sieve-fine:fracture-lot"),fine) and eye.sim.get_storage_used_kg()==fraction_mass_before,"other fraction and total mass unchanged")
	check(eye.sim.get_stored_energy_j()==coupon_energy-100.0 and t.research_run.disabled,"coupon energy debit and replay gate")
	check(t.research_journal.text.contains("coupon properties UNKNOWN") and t.research_journal.text.contains("Coarse coupon:"),"coupon properties not inherited")
	var coupon_save: String=eye.sim.save_json()
	check(eye.sim.load_json(coupon_save) and eye.sim.save_json()==coupon_save,"coupon receipt persists")
	t.refresh()
	check(not t.specimen_view_button.disabled and t.specimen_view_button.text.contains("coupons"),"processed descendants remain inspectable")
	check(find_question(t,"fine_coupon_electrical")==-1,"unmanufactured fine coupon has no question")
	t.pick_question(find_question(t,"coarse_coupon_electrical"))
	check(not t.research_run.disabled,"manufactured coupon has independent contact test")
	var coupon_test_energy: float=eye.sim.get_stored_energy_j()
	t.research_run.pressed.emit()
	check(eye.sim.get_stored_energy_j()==coupon_test_energy-25.0 and eye.sim.get_storage_used_kg()==fraction_mass_before,"coupon test debits only energy")
	check(t.research_journal.text.contains("coupon contact resistance") and not t.research_journal.text.contains("coupon properties UNKNOWN"),"coupon test independently updates journal")
	check(t.research_run.disabled,"coupon measurement replay blocked")
	check(t.method_reference.visible and t.method_reference.text.contains("Two-terminal DC contact resistance test") and t.method_reference.text.contains("not bulk conductivity"),"coupon method and limitation shown")
	var method_save: String=eye.sim.save_json()
	t.pick_question(find_question(t,"coarse_thermal"))
	check(t.method_reference.text.contains("Controlled heat-pulse test") and t.method_reference.text.contains("Not DSC") and t.research_run.disabled,"heat pulse is not mislabeled DSC")
	t.pick_question(find_question(t,"coarse_coupon_electrical"))
	check(t.research_id=="coarse_coupon_electrical" and eye.sim.save_json()==method_save,"method selection never changes native evidence")
	var tested_coupon_save: String=eye.sim.save_json()
	check(eye.sim.load_json(tested_coupon_save) and eye.sim.save_json()==tested_coupon_save,"coupon test receipt roundtrip")
	t.refresh()
	var coupon_record: Dictionary={}
	for record in eye.sim.get_research_knowledge():
		if record.get("lot")=="fracture-lot":
			coupon_record=record
			break
	var paired: Dictionary=view.coupon_comparison(coupon_record,"coarse")
	check(not paired.is_empty() and is_equal_approx(paired.get("ratio",0.0),float(coupon_record["coarse_coupon_resistance_ohm"])/float(coupon_record["coarse_resistance_ohm"])),"paired coupon ratio uses earned results")
	check(view.coupon_comparison(coupon_record,"fine").is_empty(),"unmanufactured fine coupon cannot be compared")
	var forged_pair: Dictionary=coupon_record.duplicate(true)
	forged_pair["coarse_coupon_electrical_tick"]=int(forged_pair["coarse_compact_tick"])-1
	check(view.coupon_comparison(forged_pair,"coarse").is_empty(),"premature comparison rejected")
	forged_pair=coupon_record.duplicate(true)
	forged_pair["coarse_coupon_resistance_ohm"]=0.0
	check(view.coupon_comparison(forged_pair,"coarse").is_empty(),"zero contact resistance rejected")
	check(t.research_journal.text.contains("after/before") and t.research_journal.text.contains("contact area and geometry"),"paired comparison states confounders")
	var pending_fine: Dictionary={}
	var pending_coarse: Dictionary={}
	for entry in t.entries:
		if entry["id"]=="fraction:fracture-lot:fine":
			pending_fine=entry
		if entry["id"]=="fraction:fracture-lot:coarse":
			pending_coarse=entry
	check(pending_fine.get("question_id")=="compact_fine" and pending_fine.get("why","").contains("Optional"),"remaining fine fraction offers optional next investigation")
	check(pending_coarse.is_empty(),"completed coarse coupon not proposed again")
	check(eye.sim.save_json()==tested_coupon_save,"analysis and engineering recommendations read-only")
	t.specimen_view_button.pressed.emit()
	check(view.fraction_bars[0].visible and not view.coupon_plates[0].visible and not view.fraction_bars[1].visible and view.coupon_plates[1].visible,"mixed inventory shows loose fine and coupon coarse")
	check(view.status.text.contains("historical") and view.status.text.contains("after/before") and view.status.text.contains("not measured dimensions"),"processed view preserves history and limitations")
	var invalid_coupon_view: Dictionary=view.display_state.duplicate(true)
	invalid_coupon_view["coarse_coupon_remaining_kg"]=0.0
	view.present(true,true,{}, {},invalid_coupon_view)
	check(not view.screen.visible,"missing banked coupon refuses reconstruction")
	t.refresh_process_view()
	check(view.screen.visible and eye.sim.save_json()==tested_coupon_save,"processed view read-only")
	if capture_science:
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var coupon_frame:=root.get_texture().get_image()
		check(coupon_frame!=null and not coupon_frame.is_empty(),"coupon actual viewport")
		if coupon_frame!=null and not coupon_frame.is_empty():
			var file: String="13_coupon_comparison.png"
			var saved: bool=coupon_frame.save_png(capture_dir.path_join(file))==OK
			check(saved,"coupon PNG")
			if saved:
				science_frames.append(file)
		check(eye.sim.save_json()==tested_coupon_save,"coupon capture read-only")
	var wrong_coupon: Dictionary=view.display_state.duplicate(true)
	wrong_coupon["coarse_coupon_lot"]="campaign-coupon-coarse:other-lot"
	check(not view.valid_fraction_receipt(wrong_coupon),"foreign coupon identity refused")
	var double_count: Dictionary=view.display_state.duplicate(true)
	double_count["coarse_remaining_kg"]=coarse
	check(not view.valid_fraction_receipt(double_count),"coupon and original cannot both be counted")
	view.present(true,false,{}, {},view.display_state)
	check(not view.screen.visible and view.display_state.is_empty(),"optical gate clears processed inventory view")
	t.show_module("Research")
	t.pick_question(find_question(t,"compact_fine"))
	check(not t.research_run.disabled,"fine compaction remains available after coarse measurement")
	t.research_run.pressed.emit()
	var both_coupons_save: String=eye.sim.save_json()
	t.specimen_view_button.pressed.emit()
	check(view.coupon_plates[0].visible and view.coupon_plates[1].visible and not view.fraction_bars[0].visible and not view.fraction_bars[1].visible,"both coupons show independently")
	check(view.status.text.contains("Fine coupon comparison: UNKNOWN") and eye.sim.save_json()==both_coupons_save,"untested fine coupon remains unknown")
	check(eye.sim.load_json(tested_coupon_save),"restore mixed inventory")
	t.refresh_process_view()
	check(view.fraction_bars[0].visible and not view.coupon_plates[0].visible and view.coupon_plates[1].visible,"rollback resets displayed material form")
	t.show_module("Research")
	check(eye.sim.load_json(before_collector),"restore independent precursor baseline")
	t.refresh()
	check(not hardware.parts["screen"].visible and not hardware.parts["screen"].has_meta("installed_lot"),"rollback removes screen and receipt metadata")
	for i in range(t.sample_picker.item_count):
		if t.sample_picker.get_item_text(i)=="cast-source":
			t.pick_sample(i)
			break
	# Preserve exact native decimal provenance instead of reparsing through Godot JSON.
	var opening_checkpoint:=before_collector
	for field in ["stored_energy_j","energy_capacity_j","energy_generation_w","power_allocated_propulsion_w"]:
		var rx:=RegEx.create_from_string('"'+field+'": [^,]+')
		var value: String={"stored_energy_j":"24000","energy_capacity_j":"120000","energy_generation_w":"0","power_allocated_propulsion_w":"0"}[field]
		opening_checkpoint=rx.sub(opening_checkpoint,'"'+field+'": '+value)
	opening_checkpoint=opening_checkpoint.replace('"energy_generation_w": 0,','"energy_generation_w": 0, "awakening_fragment_v1": true,')
	var opening_ok: bool=eye.sim.load_json(opening_checkpoint)
	check(opening_ok,"test-only opening bus checkpoint with earned conductor")
	if not opening_ok:
		eye.queue_free()
		finish_playtest(1)
		return
	t.refresh()
	var collector_steps:=["qualify_pv","form_collector","inspect_collector","install_collector"]
	for stage in range(4):
		t.show_module("Research")
		t.refresh()
		check(eye.sim.seat_campaign_crusher("cast-source"),"seat collector precursor")
		t.refresh()
		t.pick_question(find_question(t,collector_steps[stage]))
		check(not t.research_run.disabled,"collector stage available")
		t.research_run.pressed.emit()
		t.show_module("Observe")
		check(eye.sim.advance_ticks(250000),"native collector progress")
		t.refresh_process_view()
		check(view.screen.visible and view.display_state.get("operation")=="solar collector","observable collector work")
		t.menu.hide()
		check(eye.sim.advance_ticks(5000000),"collector finishes unattended")
		t.menu.show()
		t.show_module("Research")
		t.refresh()
		check(hardware.parts["collector"].visible==(stage==3),"only installed collector appears")
		check(eye.sim.get_inventory_kg("campaign-solar:cast-source")==(product if stage in [1,2] else 0.0),"collector inventory ledger")
		check((eye.sim.get_awakening_energy()["collector_peak_w"]>0)==(stage==3),"only installation enables generation")
		var checkpoint: String=eye.sim.save_json()
		check(not checkpoint.is_empty() and eye.sim.load_json(checkpoint) and eye.sim.save_json()==checkpoint,"collector checkpoint roundtrip")
	check(t.research_journal.text.contains("Solar collector installed") and t.research_journal.text.contains("PV screening"),"solar scientific results recorded")
	check(eye.sim.load_json(opening_checkpoint),"restore independent drive branch")
	t.refresh()
	for drive_op in ["qualify_drive","install_drive"]:
		check(eye.sim.seat_campaign_crusher("cast-source"),"seat drive precursor")
		t.refresh()
		t.pick_question(find_question(t,drive_op))
		check(not t.research_run.disabled,"drive stage enabled")
		t.research_run.pressed.emit()
		t.show_module("Observe")
		check(eye.sim.advance_ticks(250000),"drive work advances")
		t.refresh_process_view()
		check(view.screen.visible and view.display_state.get("operation")=="ground drive","drive work observable")
		t.menu.hide()
		check(eye.sim.advance_ticks(5000000),"unattended drive work")
		t.menu.show()
		t.show_module("Research")
		t.refresh()
	check(t.research_journal.text.contains("Ground drive installed"),"drive installation evidence")
	check(eye.sim.get_inventory_kg("campaign-electrical:cast-source")==0 and eye.sim.get_awakening_energy()["drive_force_n"]==182,"conductor committed and native rating")
	check(not eye.sim.start_ground_trial(1),"extended arm blocks motion")
	check(eye.sim.get_arm_state(0)["tool_attached"],"installed drive leaves processing tool attached")
	var drive_save: String=eye.sim.save_json()
	var drive_scene=load("res://earned_eye/awakening.tscn").instantiate()
	drive_scene.running=false
	get_root().add_child(drive_scene)
	var drive_ok: bool=drive_scene.ready_for_boot and drive_scene.sim.load_json(drive_save)
	check(drive_ok,"earned drive loaded in integrated scene")
	if drive_ok:
		drive_scene._refresh()
		var dt: CanvasLayer=drive_scene.terminal
		dt.show_module("Power")
		dt.refresh()
		check(dt.forward_button.disabled and not dt.stow_button.disabled,"Power requires stow before trial")
		dt.stow_button.pressed.emit()
		check(not drive_scene.sim.get_arm_state(0)["tool_attached"],"player stow detaches processing tool")
		check(drive_scene.sim.advance_ticks(10000000),"native stow completes")
		drive_scene._refresh()
		dt.refresh()
		check(not dt.forward_button.disabled,"Power trial button enabled")
		var drive_energy: float=drive_scene.sim.get_stored_energy_j()
		var drive_initial: PackedFloat64Array=drive_scene.sim.get_position()
		var initial_camera: Vector3=drive_scene.camera.global_position
		dt.forward_button.pressed.emit()
		check(drive_scene.sim.get_stored_energy_j()==drive_energy-400.0 and drive_scene.sim.get_awakening_energy()["ground_trial_active"],"native prepaid trial")
		for i in range(20):
			drive_scene.step(0.25)
		var moved: PackedFloat64Array=drive_scene.sim.get_position()
		check(moved[0]-drive_initial[0]>0.1 and moved[0]-drive_initial[0]<0.21 and drive_scene.sim.get_velocity()[0]==0.0,"bounded physical translation")
		check(is_equal_approx(drive_scene.camera.global_position.z-initial_camera.z,-(moved[0]-drive_initial[0])),"optical view follows native translation")
		check(not drive_scene.sim.set_velocity(1.0,0.0,0.0),"flight bypass still refused")
		dt.refresh()
		dt.reverse_button.pressed.emit()
		drive_scene.step(0.25)
		dt.brake_button.pressed.emit()
		check(not drive_scene.sim.get_awakening_energy()["ground_trial_active"] and drive_scene.sim.get_velocity()[0]==0.0,"explicit brake")
	drive_scene.queue_free()
	check(eye.sim.load_json(before_collector),"restore independent metrology branch")
	t.refresh()
	check(not hardware.parts["collector"].visible,"rollback clears collector geometry")
	check(not hardware.parts["metrology"].visible,"formed conductor is not installed instrument")
	check(eye.sim.seat_campaign_crusher("cast-source"),"seat qualified conductor for metrology attachment")
	t.refresh()
	t.pick_question(find_question(t,"install_metrology"))
	check(not t.research_run.disabled,"metrology installation earned")
	t.research_run.pressed.emit()
	t.show_module("Observe")
	check(eye.sim.advance_ticks(500000),"instrument installation advances")
	t.refresh_process_view()
	check(view.screen.visible and view.display_state.get("operation")=="metrology","live installation telemetry")
	t.menu.hide()
	check(eye.sim.advance_ticks(3000000),"installation completes unattended")
	t.menu.show()
	t.show_module("Research")
	t.refresh()
	check(eye.sim.get_inventory_kg("campaign-electrical:cast-source")==0 and t.research_journal.text.contains("Metrology attachment installed"),"conductor committed and installation recorded")
	check(hardware.parts["metrology"].visible and hardware.parts["metrology"].get_meta("installed_lot")=="campaign-electrical:cast-source","receipt mounts instrument geometry")
	check(eye.sim.detach_tool(0) and eye.sim.set_joint_targets(0,0.0,0.0,0.0) and eye.sim.advance_ticks(10000000),"return collection tool")
	var meter_wrist: PackedFloat64Array=eye.sim.get_arm_points(0)[2]
	check(eye.sim.add_specimen("meter-source",meter_wrist[0],meter_wrist[1],meter_wrist[2],0.06,"meter-lot",0.42) and eye.sim.grasp_specimen(0,"meter-source"),"acquire independent metrology sample")
	var meter_path: Dictionary=eye.sim.plan_specimen_delivery(0)
	check(meter_path.get("ok",false),"native delivery route")
	for a in meter_path.get("waypoints",[]):
		check(eye.sim.set_joint_targets(0,a[0],a[1],a[2]) and eye.sim.advance_ticks(10000000),"deliver new specimen waypoint")
	check(eye.sim.deliver_specimen(0) and eye.sim.stage_campaign_optics("meter-lot") and eye.sim.run_research_question("meter-lot","inspect")["accepted"],"earn optical evidence")
	check(eye.sim.attach_tool(0) and eye.sim.seat_campaign_crusher("meter-lot"),"seat intact sample")
	t.refresh()
	for i in t.sample_picker.item_count:
		if t.sample_picker.get_item_text(i).contains("meter-lot"):
			t.pick_sample(i)
			break
	t.pick_question(find_question(t,"measure_density"))
	check(not t.research_run.disabled,"density question enabled by attachment")
	t.research_run.pressed.emit()
	t.show_module("Observe")
	check(eye.sim.advance_ticks(200000),"native measurement advances")
	t.refresh_process_view()
	check(view.screen.visible and view.display_state.get("state")=="volume measurement","live measurement geometry")
	check(view.metrology_head.visible and not view.forming_head.visible and not view.heater.visible and not view.separation_channel.visible,"metrology uses only earned measurement fixture")
	check(not view.display_state.has("volume_proxy_cm3"),"no final result before work completion")
	await science_frame("08_metrology",eye,view)
	t.menu.hide()
	check(eye.sim.advance_ticks(1000000),"complete measurement unattended")
	t.menu.show()
	t.show_module("Research")
	t.refresh()
	check(t.research_journal.text.contains("905 cm") and t.research_journal.text.contains("464.1 kg"),"apparent density readout")
	check(eye.sim.get_inventory_kg("meter-lot")==0.42,"nondestructive mass conservation")
	var meter_save: String=eye.sim.save_json()
	check(not meter_save.is_empty() and eye.sim.load_json(meter_save) and eye.sim.save_json()==meter_save,"metrology persistent roundtrip")
	check(eye.sim.seat_campaign_crusher("meter-lot") and not eye.sim.run_research_question("meter-lot","measure_density")["accepted"],"duplicate measurement refused")
	eye.sim.release_campaign_crusher()
	finish_science_capture()
	eye.queue_free()
	print("RESEARCH_TERMINAL_", "PASS" if failures == 0 else "FAIL", " checks=", checks)
	finish_playtest(0 if failures == 0 else 1)
