extends SceneTree
const Scene = preload("res://earned_eye/awakening.tscn")
const Recovery = preload("res://earned_eye/recovery_panel.gd")
var checks := 0
var failures := 0
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("AWAKENING_FAIL " + label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var eye = Scene.instantiate()
	eye.running = false
	get_root().add_child(eye)
	if not eye.ready_for_boot:
		check(false,"native opening")
		quit(1)
		return
	var t: CanvasLayer = eye.terminal
	var r: VBoxContainer = t.recovery
	t.show_module("Recovery")
	check(not eye.eye_online and r.action.disabled,"blind start blocks acquisition")
	check(eye.sim.get_storage_used_kg()==0 and eye.sim.get_research_samples().is_empty(),"no free material or knowledge")
	var initial: String = eye.sim.save_json()
	check(not initial.is_empty() and eye.sim.get_body_center(Recovery.TARGET).size()==3,"authored native world target persists")
	r.action.pressed.emit()
	check(r.state=="idle" and eye.sim.save_json()==initial,"blind request has no effects")
	check(eye.route_optical_power(true),"earn optical feed")
	r.refresh()
	check(not r.action.disabled,"acquisition available")
	r.action.pressed.emit()
	check(r.state=="deploy","explicit player order")
	eye.step(0.25)
	r.pause_button.pressed.emit()
	for i in range(24):
		eye.step(0.25)
	check(r.paused and r.state=="deploy" and eye.sim.get_storage_used_kg()==0,"pause prevents next stage")
	r.pause_button.pressed.emit()
	check(eye.route_optical_power(false),"disconnect optics")
	for i in range(8):
		eye.step(0.25)
	check(r.state=="deploy" and eye.sim.get_storage_used_kg()==0,"no new acquisition commands while blind")
	check(eye.route_optical_power(true),"restore optics")
	t.menu.hide()
	var saw_held := false
	for i in range(600):
		eye.step(0.25)
		if not eye.sim.get_held_specimen(0).is_empty():
			saw_held = true
			if eye.sim.get_storage_used_kg()!=0:
				check(false,"premature inventory credit")
				break
		if r.state in ["complete","blocked"]:
			break
	check(saw_held,"physical grasp and carry occurred")
	check(r.state=="complete" and r.delivered(),"native route completed: "+r.message)
	check(eye.sim.get_body_center(Recovery.TARGET).is_empty() and eye.sim.get_inventory_kg(Recovery.LOT)==0.42,"bank exactly one physical specimen")
	check(not eye.sim.deliver_specimen(0),"duplicate delivery refused")
	t.menu.show()
	t.show_module("Recovery")
	check(not r.research_button.disabled and r.action.disabled,"completed route leads to research")
	r.research_button.pressed.emit()
	check(t.active_module=="Research","player enters Research")
	check(t.research_lot==Recovery.LOT,"earned lot selected")
	t.research_stage.pressed.emit()
	check(eye.sim.can_stage_campaign_optics(Recovery.LOT),"native optical staging remains valid")
	var question := -1
	for i in range(t.research_rows.size()):
		if t.research_rows[i]["id"]=="inspect":
			question=i
			break
	check(question>=0,"native inspect question exists")
	if question>=0:
		t.pick_question(question)
		check(not t.research_run.disabled,"inspect enabled")
		t.research_run.pressed.emit()
		var recorded := false
		for record in eye.sim.get_research_knowledge():
			if record.get("lot")==Recovery.LOT and record.has("optical_observation"):
				recorded=true
		check(recorded and t.research_journal.text.contains("Optics:") and not t.research_journal.text.contains("Optics: not investigated"),"earned optical observation in journal")
	t.show_module("Recovery")
	r.refresh()
	check(not r.tool_button.disabled,"processing tool available after acquisition")
	r.tool_button.pressed.emit()
	check(eye.sim.get_arm_state(0)["tool_attached"],"native processing tool attached")
	t.show_module("Research")
	var electrical := -1
	for i in range(t.research_rows.size()):
		if t.research_rows[i]["id"]=="electrical":
			electrical=i
			break
	check(electrical>=0,"electrical research available")
	if electrical>=0:
		t.pick_question(electrical)
		# One press does the whole setup, and does not run the test.
		check(t.research_run.text==t.SET_UP and not t.research_run.disabled,"setup is one press away: "+t.research_info.text)
		t.research_run.pressed.emit()
		check(eye.sim.get_campaign_crusher_lot()==Recovery.LOT and t.research_message.begins_with("Set up: "),"the specimen is in the fixture: "+t.research_message)
		check(not t.research_journal.text.contains("Electrical:") or t.research_journal.text.contains("Electrical: not"),"setup runs no test")
		check(not t.research_run.disabled,"electrical native gate ready")
		t.research_run.pressed.emit()
		check(t.research_journal.text.contains("Electrical:"),"electrical observation banked")
	var saved: String = eye.sim.save_json()
	check(not saved.is_empty() and eye.sim.load_json(saved) and eye.sim.save_json()==saved,"completed native progression roundtrip")
	r.refresh()
	check(r.delivered() and r.action.disabled,"reload cannot respawn target")
	check(eye.sim.get_power_allocations()[1]==0 and eye.sim.get_position()==PackedFloat64Array([0,0,0]),"no propulsion awarded")
	eye.queue_free()
	print("AWAKENING_", "PASS" if failures==0 else "FAIL"," checks=",checks)
	quit(0 if failures==0 else 1)
