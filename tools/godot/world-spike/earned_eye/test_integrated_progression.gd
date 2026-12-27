extends SceneTree
const Plain = preload("res://earned_eye/plain_words.gd")
const Scene = preload("res://earned_eye/awakening.tscn")
const Planner = preload("res://earned_eye/engineering_planner.gd")
const GoalChecks = preload("res://earned_eye/goal_guidance_checks.gd")
const PurposeChecks = preload("res://earned_eye/purpose_guidance_checks.gd")
const EnergyChecks = preload("res://earned_eye/research_energy_checks.gd")
const VisualChecks = preload("res://earned_eye/visual_quality_checks.gd")
const Jose = preload("res://earned_eye/jose_ground.gd")
const JoseChecks = preload("res://earned_eye/jose_ground_checks.gd")
const UnlockChecks = preload("res://earned_eye/unlock_notices_checks.gd")
const Consumption = preload("res://earned_eye/consumption_warnings.gd")
const ConsumptionChecks = preload("res://earned_eye/consumption_warnings_checks.gd")
const ReadinessChecks = preload("res://earned_eye/research_readiness_checks.gd")
const PlanChecks = preload("res://earned_eye/engineering_plan_checks.gd")
const MachineChecks = preload("res://earned_eye/machine_sounds_checks.gd")
const Plan = preload("res://earned_eye/engineering_plan.gd")
const FeedChecks = preload("res://earned_eye/optical_feed_checks.gd")
const Recovery = preload("res://earned_eye/recovery_panel.gd")
var eye: Node
var t: CanvasLayer
var r: VBoxContainer
var checks:=0
var failures:=0
var unlock_notes: Array[String]=[]
var recharge_ticks:=0
var recharge_clicks:=0
var recharge_cycles:=0
var stage_ticks: Dictionary={}
var stage_start:=0
var stage_wait_start:=0
var stage_name:="collector"
const Evidence=preload("res://evidence.gd")
var battery_evidence: RefCounted
var battery_output:=""
var battery_frames: Array[String]=[]
# --planstest: the Engineering plan smoke check as a playtest-runner mode
# (tools/godot/playtest/run_playtest.py). Same campaign; report.json lists every
# plan audit and Go-to-step check plus whether the whole campaign passed.
var plan_evidence: RefCounted
var plan_output:=""
func setup_plan_evidence() -> bool:
	var args:=OS.get_cmdline_user_args()
	if not "--planstest" in args:
		return true
	for arg in args:
		if arg.begins_with("--out="):
			plan_output=arg.substr(6)
	if plan_output.is_empty() or not plan_output.is_absolute_path() or not DirAccess.dir_exists_absolute(plan_output) or not DirAccess.open(plan_output).get_files().is_empty():
		printerr("PLANSTEST_REFUSED: fresh absolute --out directory required")
		return false
	plan_evidence=Evidence.new("planstest",args)
	return true
func plan_check(ok: bool,label: String) -> bool:
	if plan_evidence!=null:
		plan_evidence.check(label,ok,"Engineering plan smoke check")
	return check(ok,label)

func setup_battery_capture() -> bool:
	# Fixed test viewport for deterministic GUI hit testing in both modes.
	root.size=Vector2i(960,540)
	var args:=OS.get_cmdline_user_args()
	if not "--capture-battery" in args:
		return true
	for arg in args:
		if arg.begins_with("--out="):
			battery_output=arg.substr(6)
	if DisplayServer.get_name()=="headless" or not "--exclusive" in args or not battery_output.is_absolute_path() or not DirAccess.dir_exists_absolute(battery_output):
		printerr("BATTERY_CAPTURE_REFUSED: admitted renderer and fresh absolute directory required")
		return false
	var dir:=DirAccess.open(battery_output)
	if not dir.get_files().is_empty() or not dir.get_directories().is_empty():
		printerr("BATTERY_CAPTURE_REFUSED: output directory not empty")
		return false
	root.size=Vector2i(960,540)
	battery_evidence=Evidence.new("battery_capture",args)
	return true

# Project the actual visible mesh envelopes, not a nominal model size.
func projected_fixture_bounds(node: Node3D, camera: Camera3D, points: Array[Vector2]) -> void:
	if not node.is_visible_in_tree():
		return
	if node is MeshInstance3D:
		var bounds: AABB=node.mesh.get_aabb()
		for i in range(8):
			points.append(camera.unproject_position(node.to_global(bounds.get_endpoint(i))))
	for child in node.get_children():
		if child is Node3D:
			projected_fixture_bounds(child,camera,points)

func battery_capture(label: String,lab: VBoxContainer) -> void:
	var saved: String=eye.sim.save_json()
	var receipt: Dictionary=lab.diagram_state
	t.show_module("Observe")
	var view: VBoxContainer=t.process_view
	check(view.screen.visible and view.cell_rig.visible and not view.process_rig.visible and view.display_state==receipt,label+" fresh selected receipt")
	var packaged: bool=receipt.get("module_manufactured",false)
	var installed: bool=receipt.get("module_installed",false)
	check(view.cell_layers.visible==not packaged and view.cell_case.visible==packaged and view.cell_mount.visible==installed and view.cell_contacts.visible==(not packaged and receipt.get("measured_tick",0)>0),label+" correct fixture state")
	view.present(true,false,{},receipt)
	check(not view.screen.visible and not view.cell_rig.visible and view.display_state.is_empty() and view.feed.render_target_update_mode==SubViewport.UPDATE_DISABLED,label+" offline clears fixture")
	t.refresh_process_view()
	check(view.screen.visible and view.display_state==receipt,label+" native gate restores fixture")
	var points: Array[Vector2]=[]
	projected_fixture_bounds(view.cell_rig,view.fixture_camera,points)
	var bounds:=Rect2(points[0],Vector2.ZERO) if not points.is_empty() else Rect2()
	for point in points:
		bounds=bounds.expand(point)
	var size: Vector2=Vector2(view.feed.size)
	var safe:=Rect2(size*0.04,size*0.92)
	check(not points.is_empty() and safe.encloses(bounds) and bounds.size.y>=size.y*0.60,label+" fixture fills 60% of height with safe margins")
	print("BATTERY_FRAME ",label," bounds=",bounds," viewport=",size)
	check(view.inspect_bar.visible and view.inspect_buttons.size()==5,label+" inspection controls available")
	# Use real GUI input, not a manually emitted pressed signal.
	await process_frame
	t.module_scroll.ensure_control_visible(view.inspect_bar)
	await process_frame
	var button: Button=view.inspect_buttons[1]
	var pos:=button.get_global_rect().get_center()
	var motion:=InputEventMouseMotion.new()
	motion.position=pos
	motion.global_position=pos
	root.push_input(motion,true)
	print("INSPECTION_INPUT ",label," root=",root.size," button=",button.get_global_rect()," scroll=",t.module_scroll.get_global_rect()," pos=",pos)
	var down:=InputEventMouseButton.new()
	down.button_index=MOUSE_BUTTON_LEFT
	down.position=pos
	down.global_position=pos
	down.pressed=true
	down.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(down,true)
	check(button.is_pressed(),label+" real mouse down reaches button")
	await process_frame
	t.refresh_process_view()
	check(button.is_pressed() and button.has_focus(),label+" refresh retains pending press and focus")
	var up:=InputEventMouseButton.new()
	up.button_index=MOUSE_BUTTON_LEFT
	up.position=pos
	up.global_position=pos
	up.pressed=false
	root.push_input(up,true)
	check(view.inspect_yaw==30.0,label+" real mouse release rotates once")
	view.inspect_buttons[4].pressed.emit()
	var initial: Transform3D=view.fixture_camera.transform
	for i in range(12):
		view.inspect_buttons[1].pressed.emit()
		check(view.inside_frame(view.cell_rig,safe),label+" full orbit safe "+str(i))
	check(is_zero_approx(view.inspect_yaw),label+" full orbit returns to origin")
	view.inspect_buttons[0].pressed.emit()
	view.inspect_buttons[3].pressed.emit()
	var rotated: Transform3D=view.fixture_camera.transform
	var zoomed: float=view.fixture_camera.fov
	t.refresh_process_view()
	check(view.inspect_yaw==-30.0 and view.inspect_zoom==4.0 and view.fixture_camera.transform.is_equal_approx(rotated) and is_equal_approx(view.fixture_camera.fov,zoomed),label+" refresh preserves inspection")
	for i in range(8):
		view.inspect_buttons[2].pressed.emit()
	check(view.inspect_zoom==view.ZOOM_IN and view.fixture_camera.fov<zoomed-10.0,label+" bounded zoom in that can be seen")
	for i in range(8):
		view.inspect_buttons[3].pressed.emit()
	check(view.inspect_zoom==view.ZOOM_OUT and view.inside_frame(view.cell_rig,safe),label+" bounded zoom out")
	view.inspect_buttons[4].pressed.emit()
	check(view.fixture_camera.transform.is_equal_approx(initial) and view.inspect_zoom==0.0 and view.inspect_yaw==0.0,label+" reset restores original")
	view.inspect_buttons[1].pressed.emit()
	view.present(true,false,{},receipt)
	view.inspect_buttons[1].pressed.emit()
	check(not view.inspect_bar.visible and view.inspect_yaw==0.0 and view.display_state.is_empty(),label+" offline ignores control")
	t.refresh_process_view()
	check(view.fixture_camera.transform.is_equal_approx(initial) and eye.sim.save_json()==saved,label+" offline recovery read-only reset")
	if battery_evidence!=null:
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var rendered:=root.get_texture().get_image()
		if check(rendered!=null and not rendered.is_empty(),label+" real fixture viewport"):
			var file:=label+"_fixture.png"
			if check(rendered.save_png(battery_output.path_join(file))==OK,label+" fixture PNG"):
				battery_frames.append(file)
	t.show_module("Research")
	check(eye.sim.save_json()==saved and not view.cell_rig.visible and view.feed.render_target_update_mode==SubViewport.UPDATE_DISABLED,label+" read-only and closed")
	if battery_evidence==null:
		return
	await process_frame
	await process_frame
	t.module_scroll.ensure_control_visible(lab.cell_diagram)
	await process_frame
	await RenderingServer.frame_post_draw
	check(not saved.is_empty() and eye.sim.save_json()==saved,label+" capture read-only")
	var visible_rect: Rect2=t.module_scroll.get_global_rect()
	var diagram_rect: Rect2=lab.cell_diagram.get_global_rect()
	check(lab.cell_diagram.is_visible_in_tree() and visible_rect.encloses(diagram_rect),label+" schematic fully visible")
	var frame:=root.get_texture().get_image()
	var ok: bool=frame!=null and not frame.is_empty() and frame.get_width()>=640 and frame.get_height()>=360
	check(ok,label+" root viewport")
	if ok:
		var file:=label+".png"
		if check(frame.save_png(battery_output.path_join(file))==OK,label+" PNG written"):
			battery_frames.append(file)
func milestone(next: String) -> void:
	var now: int=eye.sim.get_tick()
	var idle: int=recharge_ticks-stage_wait_start
	stage_ticks[stage_name]={"elapsed_ticks":now-stage_start,"recharge_ticks":idle,"non_wait_ticks":now-stage_start-idle}
	stage_start=now
	stage_wait_start=recharge_ticks
	stage_name=next
func wait_cycle(count: int=1) -> bool:
	var start: int=eye.sim.get_tick()
	if count==16:
		r.recharge_target_button.pressed.emit()
	elif count==4:
		r.recharge_batch_button.pressed.emit()
	else:
		r.recharge_button.pressed.emit()
	var elapsed: int=eye.sim.get_tick()-start
	if elapsed<=0:
		return false
	recharge_ticks+=elapsed
	recharge_clicks+=1
	recharge_cycles+=int(round(float(elapsed)/600000000.0))
	return true
func check(ok: bool,label: String) -> bool:
	checks+=1
	if battery_evidence!=null:
		battery_evidence.check(label,ok,"integrated progression")
	if not ok:
		failures+=1
		printerr("PROGRESSION_FAIL "+label)
	return ok
func _initialize() -> void:
	call_deferred("run")
func finish() -> void:
	if eye != null:
		eye.queue_free()
	if failures==0:
		var total: int=eye.sim.get_tick()
		var non_wait: int=total-recharge_ticks
		check(non_wait>=0 and recharge_ticks>0 and stage_ticks.size()==4,"complete pacing ledger")
		check(recharge_clicks<recharge_cycles,"target waits reduce repeated player actions")
		print("OPENING_PACING ",JSON.stringify({"total_ticks":total,"recharge_ticks":recharge_ticks,"non_wait_ticks":non_wait,"recharge_clicks":recharge_clicks,"recharge_cycles":recharge_cycles,"milestones":stage_ticks}))
	if battery_evidence!=null:
		check(battery_frames.size()==9,"four paired battery checkpoints and metrology captured")
		battery_evidence.report["frames"]=battery_frames
		battery_evidence.report["visual_status"]="REVIEW_REQUIRED"
		battery_evidence.report["scenario"]="actual integrated campaign; accelerated native stepping"
		if battery_evidence.finish(battery_output)!="PASS":
			failures+=1
	if plan_evidence!=null:
		plan_evidence.precondition("native campaign scene initialized",eye!=null,"actual awakening scene")
		plan_evidence.check("headless campaign completed with every check passing (%d checks, %d plan audits)"%[checks,plan_audits],failures==0 and plan_audits>=70,"integrated progression")
		if plan_evidence.finish(plan_output)!="PASS":
			failures+=1
	print("INTEGRATED_PROGRESSION_", "PASS" if failures==0 else "FAIL"," checks=",checks)
	quit(0 if failures==0 else 1)
func acquire(index: int) -> bool:
	t.show_module("Recovery")
	r.refresh()
	r.picker.item_selected.emit(index)
	if not check(r.selected==index and not r.action.disabled,"source selectable: "+str(index)):
		return false
	if index == 1:
		t.menu.hide()
		var order := InputEventKey.new()
		order.pressed = true
		order.keycode = KEY_G
		eye._unhandled_key_input(order)
		check(r.state == "deploy" and eye.work_view, "optical G starts native route in work view")
		t.menu.show()
	else:
		r.action.pressed.emit()
	for i in range(600):
		eye.step(0.25)
		if r.state in ["complete","blocked"]:
			break
	if index == 1:
		var before: String = eye.sim.save_json()
		r.research_button.pressed.emit()
		t.refresh()
		check(t.active_module == "Research" and t.research_lot == r.lot() and t.sample_lots[t.sample_picker.selected] == r.lot(), "Open Research follows second physical intake")
		check(eye.sim.save_json() == before and r.next_index() == 2, "research navigation is read-only and cycling skips consumed bodies")
		t.show_module("Recovery")
	return check(r.state=="complete" and r.delivered(),"physical intake "+str(index)+": "+r.message)
func select_lot(lot: String) -> bool:
	t.show_module("Research")
	t.refresh()
	for i in range(t.sample_picker.item_count):
		if t.sample_lots[i]==lot:
			t.pick_sample(i)
			return true
	return false
## Headless smoke check of every Engineering plan at this point of the
## campaign: the plan is well formed, its next step exists and is not a dead
## end, and "Go to step" opens that step without changing the simulation.
var plan_audits := 0
func audit_plans(label: String) -> void:
	t.refresh()
	var s: Dictionary=t.snapshot()
	var problems: Array[String]=PlanChecks.audit(s)
	plan_audits+=1
	plan_check(problems.is_empty(),"Engineering plans sound "+label+("" if problems.is_empty() else ": "+"; ".join(problems)))
	var before: String=eye.sim.save_json()
	var lab_open: bool=t.cell_lab_toggle.button_pressed
	var module: String=t.active_module
	var lot: String=t.research_lot
	var question: String=t.research_id
	t.show_module("Engineering")
	t.refresh()
	for i in range(t.entries.size()):
		t.inspect_index(i)
		var nxt: Dictionary=t.current_plan["next"]
		if nxt.is_empty():
			continue
		t.go_to_plan_step()
		var ok: bool
		if nxt.has("cell_action"):
			ok=t.active_module=="Research" and t.cell_lab.visible and cell_lab_shows(nxt)
		elif nxt.has("question_id"):
			ok=t.active_module=="Research" and t.research_lot==nxt["lot"] and t.research_id==nxt["question_id"]
		elif nxt.has("project"):
			ok=t.active_module=="Engineering" and t.inspected_id==nxt["project"]
		else:
			ok=t.active_module==String(nxt["module"])
		plan_check(ok,"Go to step opens "+str(t.entries[i]["id"])+" next step "+label+": "+str(nxt.get("title")))
		t.show_module("Engineering")
		t.refresh()
	plan_check(eye.sim.save_json()==before,"plan navigation is read-only "+label)
	t.research_lot=lot
	t.research_id=question
	t.cell_lab_toggle.button_pressed=lab_open
	t.show_module(module)
	t.refresh()
## The Dec 25 playtest: specimens that could never go in a cell were offered as
## if they could, the card sent the player to a crushed one, nothing said why a
## specimen would not load, and a loaded one stopped the game being saved.
func check_playtest_reports(lab: VBoxContainer, roles: Array[String]) -> void:
	lab.refresh()
	var picker: OptionButton=lab.role_pickers[0]
	for i in picker.item_count:
		if picker.is_item_separator(i):
			continue
		var lot: String=picker.get_item_text(i)
		var status: Dictionary=eye.sim.get_cell_role_status(lot)
		check(picker.is_item_disabled(i)==(not status["ready"] and String(status["test"]).is_empty()),"only a specimen that can still qualify is offered: "+lot)
		check(status["ready"]==roles.has(lot),"the lab and the plan agree on "+lot+": "+String(status["reason"]))
		check(status["ready"] or not String(status["reason"]).is_empty(),"a specimen that is not ready says why: "+lot)
	for i in range(4):
		check(roles.has(lab._selected_text(lab.role_pickers[i])) and lab.role_status[i].text.begins_with("Ready"),"each role opens on a specimen that can be used: "+lab.role_status[i].text)
	var project: String=t.chosen_id
	t.chosen_id="battery"
	t.refresh()
	var g: Dictionary=t.guidance_state()
	check(g["module"]=="cell_step" and g["step"]["cell_action"]=="assemble","NEXT follows the battery plan to the cell lab: "+str(g.get("control")))
	t.follow_guidance()
	check(t.active_module=="Research" and lab.visible,"its button opens the cell lab")
	t.chosen_id=project
	# Loading, swapping and unloading, over and over, with one button.
	for turn in range(3):
		for lot in roles:
			if not select_lot(lot) or not check(not t.load_button.disabled,"%s can be loaded, round %d: %s"%[lot,turn+1,t.load_note.text]):
				return
			t.load_button.pressed.emit()
			check(eye.sim.get_campaign_crusher_lot()==lot,"one press loads it: "+t.load_note.text)
	t.unload_button.pressed.emit()
	check(eye.sim.get_campaign_crusher_lot().is_empty(),"and one unloads it")
	t.load_button.pressed.emit()
	var mass: float=eye.sim.get_inventory_kg(roles[3])
	var checkpoint: String=eye.capture_opening_checkpoint()
	check(eye.opening_checkpoint_blocker().is_empty() and not checkpoint.is_empty() and eye.sim.get_campaign_crusher_lot()==roles[3],"the game saves with a specimen loaded, and it stays loaded")
	check(eye.restore_opening_checkpoint(checkpoint) and eye.sim.get_campaign_crusher_lot()==roles[3] and eye.sim.get_inventory_kg(roles[3])==mass,"the save brings it back loaded")
	check(eye.capture_opening_checkpoint()==checkpoint,"and saves the same again")
	t.show_module("Research")
	for lot in eye.sim.get_research_samples():
		var why: String=eye.sim.get_specimen_load_blocker(lot)
		select_lot(lot)
		check(why.is_empty() or t.load_note.text.contains(why),"a specimen that cannot be loaded says why: "+lot)
	t.unload_button.pressed.emit()
	# Every job the fixture can do has a picture (report 12).
	for job in [["gas capture","heating the sealed specimen to 373 K"],["cold-gas thruster","Install the thruster"],["colour filter","Cut and polish a colour filter disc"]]:
		t.process_view.present(true,true,{"lot":"x","operation":job[0],"state":job[1],"input_j":10.0,"work_fraction":0.5})
		check(t.process_view.screen.visible,"Observe shows "+job[0])
	t.process_view.clear_view("")

## The cell lab selects what a battery plan step names: the cell and its
## action (assembly only focuses the button; the player picks the roles).
func cell_lab_shows(nxt: Dictionary) -> bool:
	var lab=t.cell_lab
	var action: String=nxt["cell_action"]
	if action=="assemble":
		return true
	if lab._selected_text(lab.cell_picker)!=String(nxt["cell_lot"]):
		return false
	return action=="manufacture" or lab._selected_text(lab.step_picker)==action
func experiment(id: String,seat: bool=true) -> bool:
	audit_plans("before "+id)
	t.show_module("Research")
	t.refresh()
	if seat:
		t.crusher_seat.pressed.emit()
	for i in range(t.research_rows.size()):
		if t.research_rows[i]["id"]!=id:
			continue
		t.pick_question(i)
		check(t.research_info.get_parent().get_parent() == t.question_picker.get_parent().get_parent(),"current experiment detail pinned outside history scroll")
		if id in ["qualify_pv","form_collector","inspect_collector","install_collector","qualify_drive","install_drive","install_metrology","measure_density"]:
			var power: Dictionary=eye.sim.get_awakening_energy()
			var work: Dictionary=t.research_rows[i]
			check(power.has("critical_reserve_j") and absf(power["critical_reserve_j"]-0.1*power["capacity_j"])<0.001,id+" native critical reserve")
			check(work.has("work_j") and t.research_work_label.text.contains("Work ") and t.research_work_label.text.contains("after work alone"),id+" real work forecast")
		if not check(not t.research_run.disabled,id+" ready: "+t.research_info.text):
			return false
		# The readiness checklist must agree with the simulation on every real
		# ready stage: a ready experiment never shows a NEEDED row.
		var needed: Array=[]
		for r in t.readiness_rows:
			if not r["ok"]:
				needed.append(r["label"])
		check(not t.readiness_rows.is_empty() and needed.is_empty() and t.readiness_box.get_child_count()==t.readiness_rows.size()+1,id+" readiness checklist all met when native says ready "+str(needed))
		# D11: a step that uses up material says so before it is run.
		var consumes: bool=Consumption.consumes(id)
		check(t.research_consumption.visible==consumes and (not consumes or (t.research_consumption.text.contains(t.research_lot) and t.research_run.text==Consumption.run_label(id))) and t.research_run.text.begins_with("Run selected experiment"),id+" D11 consumption warning shown only for consuming steps: "+t.research_consumption.text)
		t.research_run.pressed.emit()
		var active: bool=not eye.sim.get_phase_cycle().is_empty()
		if active and not eye.sim.get_phase_cycle().has("temperature_k"):
			t.refresh()
			check(t.crusher_status.text.contains(String(eye.sim.get_phase_cycle()["state"])) and t.crusher_release.text=="Abort",id+" fixture status names a job that reports no temperature: "+t.crusher_status.text)
		if active and id.ends_with("_lens"):
			var cycle: Dictionary=eye.sim.get_phase_cycle()
			check(cycle.get("operation")=="optical lens" and String(cycle.get("state","")).begins_with("lens") and cycle.get("work_fraction",-1.0)>=0.0 and cycle.get("work_fraction",2.0)<=1.0,id+" live process telemetry names the lens stage: "+str(cycle))
			t.refresh()
			check(t.crusher_status.text.contains(String(cycle["state"])),id+" fixture status shows the lens stage: "+t.crusher_status.text)
		if active:
			t.show_module("Observe")
			# Accelerate only elapsed native time, never change stored energy,
			# inventory, phase, results or power through a test checkpoint.
			for step in range(1200):
				if eye.sim.get_phase_cycle().is_empty():
					break
				if not eye.sim.advance_ticks(250000):
					return check(false,id+" native tick refused")
			if not check(eye.sim.get_phase_cycle().is_empty(),id+" process completed"):
				return false
		t.show_module("Research")
		t.refresh()
		# D03: any unlock notice is about this lot and matches the native list.
		if t.research_unlock.visible:
			unlock_notes.append(t.research_unlock.text)
			var flagged:=0
			for q in t.research_rows:
				if t.newly_ready_questions.has(t.research_lot+":"+String(q["id"])):
					flagged+=1
					check(q["state"]!="investigated" and (t.research_unlock.text.contains(String(q["question"])) or t.research_unlock.text.contains("more, marked NEW in the list")),id+" D03 unlocked step is unfinished and listed")
			check(flagged>0 and t.research_unlock.text.begins_with("NEW ON "+t.research_lot) and t.research_unlock_go.visible,id+" D03 unlock notice names lot and offers navigation")
		for q in t.research_rows:
			if q["id"]==id:
				return check(q["state"]=="investigated",id+" evidence recorded: "+str(q))
		return check(false,id+" result missing")
	return check(false,id+" question missing")
# Optical Lens Mk I on the survey lot's cast blank, played through the real terminal.
func verify_lens(scene: Node) -> bool:
	var saved: Array=[eye,t,r,recharge_ticks,recharge_clicks,recharge_cycles]
	eye=scene
	t=scene.terminal
	r=scene.terminal.recovery
	var lot:="awakening-lot-11"
	var ok:=lens_route(lot)
	if ok:
		var lens: Dictionary=eye.sim.get_optical_lens()
		ok=check(lens["installed"] and lens["lot"]==lot and lens["resolution_px"]==285.0 and lens["baseline_px"]==160,"lens installed with its measured resolution: "+str(lens))
		check(is_equal_approx(eye.sim.get_inventory_kg("campaign-cast:"+lot),0.1) and eye.sim.get_inventory_kg("campaign-lens:"+lot)==0.0 and eye.sim.get_inventory_kg("campaign-lens-scrap:"+lot)==0.008,"lens mass ledger: blank 100 g, lens installed, 8 g scrap")
		eye.step(0.25)
		check(eye.feed.size==Vector2i(285,160),"the optical feed now renders at the lens resolution: "+str(eye.feed.size))
		check(eye.status.text.contains("LENS MK I // 285 x 160 MONOCHROME"),"status names the lens feed")
		audit_plans("after lens install")
		var done_plan:=optics_plan()
		var nxt: Dictionary=done_plan["next"]
		check(nxt.get("question_id")=="measure_filter" and nxt.get("lot")==lot,"optics plan: lens done, next screens the same blank for a colour filter: "+str(nxt))
		var s: String=eye.sim.save_json()
		check(not s.is_empty() and eye.sim.load_json(s) and eye.sim.save_json()==s,"installed lens save round trip")
		ok=ok and filter_route(lot)
	eye=saved[0]
	t=saved[1]
	r=saved[2]
	recharge_ticks=saved[3]
	recharge_clicks=saved[4]
	recharge_cycles=saved[5]
	return ok
func lens_route(lot: String) -> bool:
	if not recharge() or not inspect_lot(lot) or not fit_fixture():
		return false
	check(eye.sim.get_optical_lens()["resolution_px"]==160.0 and not eye.sim.get_optical_lens()["installed"],"damaged 160 px eye before the lens")
	check(eye.feed.size==Vector2i(160,90),"first eye feed is 160 x 90 before the lens")
	for id in ["thermal","melt","cast_blank","qualify_lens","form_lens","inspect_lens","install_lens"]:
		if id in ["melt","cast_blank","form_lens"] and not recharge():
			return false
		if id=="qualify_lens":
			var plan:=optics_plan()
			var nxt: Dictionary=plan["next"]
			check(nxt.get("question_id")=="qualify_lens" and nxt.get("lot")==lot and (nxt.get("state")==Plan.NEXT or String(nxt.get("note","")).contains("Seat the cast blank")),"optics plan points at the next lens step on the cast lot, with the native blocker: "+str(nxt))
		if not experiment(id):
			return false
	return true
# Colour Filter Wheel Mk I: the survey blank's red glass becomes the first filter.
func filter_route(lot: String) -> bool:
	for id in ["measure_filter","cut_filter","install_filter"]:
		if not recharge():
			return false
		if not experiment(id):
			return false
	var filters: Dictionary=eye.sim.get_colour_filters()
	check(filters["bands"]==["red"] and is_equal_approx(float(filters["selectivity"]["red"]),0.51),"red filter mounted with its measured selectivity: "+str(filters))
	check(is_equal_approx(eye.sim.get_inventory_kg("campaign-cast:"+lot),0.095) and eye.sim.get_inventory_kg("campaign-filter:"+lot)==0.0,"filter mass ledger: 5 g of blank became the mounted filter")
	eye.step(0.25)
	check(eye.status.text.contains("LENS MK I // 285 x 160 FILTERS R // TWO-TONE"),"status names the two-tone feed: "+eye.status.text)
	var mat:=eye.image.material as ShaderMaterial
	check(mat.get_shader_parameter("band_mask")==Vector3(1,0,0) and float(mat.get_shader_parameter("saturation"))>0.45,"feed shader shows the red band while still")
	var plan:=optics_plan()
	# The steps for seeing farther (scan mirror, fine scan) come after the glass.
	var plan_titles: Array=plan["steps"].map(func(step): return String(step["title"]))
	var glass_at:=plan_titles.find("Find coloured glass for the next filter")
	check(glass_at>0 and String(plan_titles[glass_at-1]).contains("1 of 3 bands mounted (red)"),"optics plan counts the mounted band and asks for more coloured glass")
	var s: String=eye.sim.save_json()
	if not check(not s.is_empty() and eye.sim.load_json(s) and eye.sim.save_json()==s,"mounted filter save round trip"):
		return false
	read_rock_light()
	return check(eye.sim.load_json(s) and eye.route_optical_power(true),"back to the bench after reading a rock")

# With one filter mounted, R turns the eye to outcrop A and estimates its gas.
func read_rock_light() -> void:
	var id: String=r.CrashSite.OUTCROP["id"]
	var guard:=0
	while float(eye.survival_energy()["irradiance_w_m2"])<200.0 and guard<4000 and eye.sim.advance_ticks(10000000):
		guard+=1
	check(eye.route_optical_power(true),"optics on for the reading")
	t.menu.hide()
	eye._refresh()
	r.refresh()
	check(r.light_target().get("id","")==id and r.light_blocker().is_empty() and r.light_button.visible and not r.light_button.disabled,"outcrop A can be read: "+r.light_blocker())
	var before: float=eye.sim.get_stored_energy_j()
	var wide: float=eye.camera.fov
	var key:=InputEventKey.new()
	key.keycode=KEY_R
	key.pressed=true
	eye._unhandled_key_input(key)
	check(r.light_progress()==0.0 and absf(before-eye.sim.get_stored_energy_j()-350.0)<1.0,"R prepays one exposure per filter: "+r.message)
	check(eye.sim.save_json().is_empty(),"no save in the middle of a reading")
	for i in range(12):
		eye.step(0.25)
	var to: Vector3=(r.CrashSite.point(r.light_rock["native"])-eye.camera.global_position).normalized() if not r.light_rock.is_empty() else Vector3.ZERO
	check(eye.camera.fov<wide*0.6 and to.dot(-eye.camera.global_basis.z)>0.999,"the eye closes in on the rock while it reads: fov %.1f"%eye.camera.fov)
	for i in range(16):
		eye.step(0.25)
	var reading: Dictionary=eye.sim.get_rock_light(id).get("reading",{})
	check(r.light_progress()<0.0 and is_equal_approx(eye.camera.fov,wide) and int(reading.get("bands",0))==1,"one colour read and the view comes back: "+str(reading))
	check(absf(float(reading.get("gas",0.0))-0.052)<=float(reading.get("gas_error",0.0))+0.0005,"the true 5.2% lies inside the stated error")
	check(r.survey_result.begins_with("Outcrop A. Light read in 1 colour") and eye.status.text.contains("Outcrop A"),"the result is on screen: "+r.survey_result)
	check(r.survey_status.text.contains("Outcrop A by its light") and String(eye.sim.get_rock_light(id)["blocker"]).contains("no sharper") and r.light_target().get("id","")!=id,"Recovery keeps it, the same look again is refused, and the next rock is offered: "+r.survey_status.text)
func optics_plan() -> Dictionary:
	var s: Dictionary=t.snapshot()
	for e in Planner.recommend(s):
		if e["id"]=="optics":
			return Plan.for_item(e,s)
	return {"steps":[],"next":{},"done":0,"total":0}
# José Take the Wheel: the same prepaid native pulses, braked by the simulation.
func jose_drive(limit: int=400) -> void:
	for i in range(limit):
		eye.step(0.25)
		if not r.jose_engaged:
			return
func verify_jose() -> bool:
	if not recharge():
		return false
	t.show_module("Recovery")
	r.refresh()
	r.jose_picker.item_selected.emit(0)
	check(not r.jose_button.disabled and r.jose_status.text.contains("-X") and r.jose_status.text.contains("400 J each"),"José previews direction and pulse cost: "+r.jose_status.text)
	var before_move: String=eye.sim.save_json()
	r.jose_button.pressed.emit()
	check(r.jose_engaged and r.jose_status.text.contains("JOSÉ TAKE THE WHEEL // ENGAGED // Crash site"),"José shows who has the wheel")
	jose_drive()
	var home: PackedFloat64Array=eye.sim.get_position()
	if not check(not r.jose_engaged and absf(home[0])<=Jose.ARRIVAL_M and eye.sim.get_velocity()[0]==0.0 and r.jose_message.begins_with("Arrived at Crash site") and r.jose_pulses>=1,"José drives back to the crash site and stops: x=%.4f %s"%[home[0],r.jose_message]):
		return false
	check(absf(home[1])<=0.005 and absf(home[2])<=0.005 and not eye.sim.save_json().is_empty() and eye.sim.save_json()!=before_move,"José moved the real probe on the native track and left a saveable state")
	# Manual takeover: Brake releases José at once.
	r.jose_picker.item_selected.emit(1)
	r.jose_button.pressed.emit()
	for i in range(40):
		eye.step(0.25)
		if eye.sim.get_awakening_energy()["ground_trial_active"]:
			break
	check(eye.sim.get_awakening_energy()["ground_trial_targeted"],"José is driving a targeted native pulse")
	t.show_module("Power")
	t.refresh()
	t.brake_button.pressed.emit()
	check(not r.jose_engaged and not eye.sim.get_awakening_energy()["ground_trial_active"] and eye.sim.get_velocity()[0]==0.0,"Brake takes the wheel back immediately")
	# Re-engage to finish at the survey station.
	t.show_module("Recovery")
	r.refresh()
	r.jose_button.pressed.emit()
	jose_drive()
	var station: PackedFloat64Array=eye.sim.get_position()
	for i in range(40):
		if eye.sim.get_arm_state(0)["deployed"]:
			break
		eye.step(0.25)
	check(eye.sim.get_arm_state(0)["deployed"] and r.jose_message.contains("Port arm redeploying"),"José puts back the port arm it stowed for the drive")
	return check(not r.jose_engaged and absf(station[0]-0.178)<=Jose.ARRIVAL_M and r.at_source_station(10) and r.jose_message.begins_with("Arrived at Survey station"),"José returns to the survey station: x=%.4f %s"%[station[0],r.jose_message])
func pulse_done() -> void:
	for i in range(60):
		eye.step(0.25)
		if not eye.sim.get_awakening_energy()["ground_trial_active"]:
			return
func press(code: Key) -> void:
	var event:=InputEventKey.new()
	event.keycode=code
	event.pressed=true
	eye._unhandled_key_input(event)
func release(code: Key) -> void:
	var event:=InputEventKey.new()
	event.keycode=code
	event.pressed=false
	eye._unhandled_key_input(event)
# Holds a drive key until done() or the time runs out, then lets go.
func hold(code: Key, seconds: float, done: Callable=func(): return false) -> bool:
	press(code)
	for i in range(int(seconds/0.1)):
		if done.call():
			break
		eye.step(0.1)
	var reached: bool=done.call()
	release(code)
	eye.step(0.1)
	return reached
func scene_forward(node: Node3D) -> Vector2:
	var f: Vector3=-node.global_basis.z
	return Vector2(f.x,f.z).normalized()
# Turning on the spot: buttons, keys, camera, arm gating, saves and José's way home.
func verify_turning() -> bool:
	if not recharge():
		return false
	t.show_module("Power")
	t.refresh()
	check(t.turn_buttons.visible and t.turn_right_button.disabled,"deployed arm prevents turning")
	t.stow_button.pressed.emit()
	for i in range(40):
		eye.step(0.25)
	t.refresh()
	if not check(not t.turn_left_button.disabled and not t.turn_right_button.disabled and t.square_button.disabled,"turning available once stowed; already square"):
		return false
	var origin: PackedFloat64Array=eye.sim.get_position()
	var energy: float=eye.sim.get_stored_energy_j()
	var view:=scene_forward(eye.camera)
	var before_turn: String=eye.sim.save_json()
	t.menu.hide()
	check(eye.sim.toggle_arm(0),"extend the arm again")
	for i in range(40):
		eye.step(0.25)
	press(KEY_D)
	check(not eye.sim.get_awakening_energy()["ground_trial_active"] and eye.status.text.contains("Stowing both arms first"),"a drive key folds the arms first and says so: "+eye.status.text)
	t.menu.show()
	t.show_module("Power")
	t.stow_button.pressed.emit()
	for i in range(40):
		eye.step(0.25)
	energy=eye.sim.get_stored_energy_j()
	t.turn_right_button.pressed.emit()
	check(eye.sim.get_awakening_energy()["ground_turn_active"] and eye.sim.get_stored_energy_j()==energy-400.0,"turn is one prepaid pulse")
	pulse_done()
	var heading: float=eye.sim.get_attitude()[0]
	check(heading>5.0 and heading<=15.0001 and eye.sim.get_position()==origin,"turn right changes heading only: %.3f"%heading)
	# Scene right is +x: turning right swings a -z view toward +x by the native angle.
	check(absf(rad_to_deg(view.angle_to(scene_forward(eye.camera)))-heading)<0.01,"the first eye turns with the hull")
	t.refresh()
	check(not t.square_button.disabled and t.module_text("Power",t.snapshot()).contains("° right"),"heading shown and Square up offered")
	check(not r.at_source_station(10) and r.outcrop_blocker().contains("Square up"),"arm work waits until the probe is square")
	var turned: String=eye.sim.save_json()
	check(not turned.is_empty() and eye.sim.load_json(before_turn) and eye.sim.load_json(turned) and eye.sim.get_attitude()[0]==heading,"heading is saved")
	eye._refresh()
	# Keys from the optical view: D turns, W drives along the new heading, A turns back.
	t.menu.hide()
	press(KEY_D)
	check(eye.status.text.contains("Turning right."),"the optical view answers the key: "+eye.status.text)
	hold(KEY_D,3.0)
	check(not eye.sim.get_awakening_energy()["ground_trial_active"] and eye.status.text.contains("Stopped."),"letting go stops the turn: "+eye.status.text)
	var steeper: float=eye.sim.get_attitude()[0]
	check(steeper>heading+5.0,"D turns right")
	hold(KEY_W,3.0)
	var moved: PackedFloat64Array=eye.sim.get_position()
	check(moved[1]-origin[1]>0.03 and moved[0]>origin[0] and moved[2]==origin[2],"W drives along the heading, not the old line")
	hold(KEY_A,3.0)
	check(eye.sim.get_attitude()[0]<steeper-5.0,"A turns left")
	press(KEY_S)
	check(eye.sim.get_awakening_energy()["ground_drive_held"],"S backs up")
	# Opening the computer lets go of the controls.
	t.menu.show()
	eye.step(0.1)
	check(eye.held_drive.is_empty() and not eye.sim.get_awakening_energy()["ground_trial_active"],"opening the computer stops a held drive")
	# José finds the way back from off the line and leaves the arm usable.
	t.show_module("Recovery")
	r.refresh()
	r.jose_picker.item_selected.emit(1)
	check(r.jose_status.text.contains("squares up"),"José says it will turn: "+r.jose_status.text)
	r.jose_button.pressed.emit()
	jose_drive(800)
	for i in range(40):
		eye.step(0.25)
	var back: PackedFloat64Array=eye.sim.get_position()
	# This test stowed the arms by hand, so it puts the port arm back itself.
	check(eye.sim.toggle_arm(0),"port arm redeploys after the turn home")
	for i in range(40):
		eye.step(0.25)
	if not verify_ramp():
		return false
	back=eye.sim.get_position()
	return check(not r.jose_engaged and r.at_source_station(10) and r.squared_up() and absf(back[0]-0.178)<=Jose.ARRIVAL_M,"José returns a turned probe to the station, square: x=%.4f y=%.4f heading=%.4f %s"%[back[0],back[1],eye.sim.get_attitude()[0],r.jose_message])
# Down the ramp to the basin floor by the held keys, a drive there, and home again.
func verify_ramp() -> bool:
	if not recharge():
		return false
	t.show_module("Power")
	t.stow_button.pressed.emit()
	for i in range(40):
		eye.step(0.25)
	t.menu.hide()
	var turned:=hold(KEY_D,30.0,func(): return eye.sim.get_attitude()[0]>=89.0)
	if not check(turned and absf(eye.sim.get_attitude()[0]-90.0)<3.0,"hold D to face the ramp: %.2f"%eye.sim.get_attitude()[0]):
		return false
	hold(KEY_W,60.0,func(): return eye.sim.get_position()[1]>=6.0)
	var mid: PackedFloat64Array=eye.sim.get_position()
	var ground: Node3D=eye.crash_ground
	check(mid[2]<-0.8 and mid[2]>-2.0 and eye.status.text.contains("ON THE RAMP"),"part way down the ramp at %s: %s"%[mid,eye.status.text])
	check(absf(mid[2]-1.0-(ground.SPINE_TOP-ground.ramp_drop(mid[1])))<0.001,"the drawn ramp and the native ground agree")
	var lean: float=rad_to_deg(eye.hull_turn().y.angle_to(Vector3.UP))
	check(lean>15.0 and lean<18.0 and eye.hull_turn().y.x>0.0,"hull leans down the slope: %.2f"%lean)
	if not check(hold(KEY_W,60.0,func(): return eye.sim.get_position()[1]>=12.5),"drives off the foot of the ramp"):
		return false
	var floor_at: PackedFloat64Array=eye.sim.get_position()
	check(absf(floor_at[2]+2.75)<0.000001 and eye.hull_turn().y.is_equal_approx(Vector3.UP),"level on the basin floor: %s"%floor_at)
	check(eye.status.text.contains("RAMP 1 m"),"the feed points back to the ramp: "+eye.status.text)
	var saved: String=eye.sim.save_json()
	check(not saved.is_empty() and eye.sim.load_json(saved) and eye.sim.get_position()==floor_at,"the basin floor is saved")
	check(not r.at_source_station(10) and r.drill_request_blocker().contains("out of arm reach") and eye.status.text.contains("OUTCROP E 8 m"),"outcrop E is pointed out but too far: %s / %s"%[r.drill_request_blocker(),eye.status.text])
	t.show_module("Recovery")
	r.refresh()
	# Playtest reports 4 and 5: José drives from here too, over and back.
	r.select_jose_place(r.jose_index("crash-outcrop-e"))
	check(not r.jose_button.disabled and r.jose_status.text.contains("José drives there"),"José offers the way across the basin: "+r.jose_status.text)
	r.jose_button.pressed.emit()
	t.menu.hide()
	eye.step(0.25)
	eye.markers.refresh()
	var pin: Dictionary=eye.markers.goal_mark
	check(not pin.is_empty() and pin["spot"].distance_to(r.jose_target(r.jose_places()[r.jose_place]))<0.01 and pin["text"].begins_with("JOSÉ"),"the picture marks where José is going: %s"%pin)
	jose_drive(1600)
	eye.step(0.25)
	check(not r.jose_engaged and r.jose_message.begins_with("Arrived") and r.floor_in_reach(),"José parks with outcrop E in arm reach: %s %s"%[eye.sim.get_position(),r.jose_message])
	r.select_jose_place(r.jose_index("foot"))
	r.jose_button.pressed.emit()
	jose_drive(40)
	check(r.jose_engaged and eye.status.text.contains("José is driving"),"the picture says who drives: "+eye.status.text)
	hold(KEY_W,2.0,func(): return false)
	check(not r.jose_engaged,"any drive key takes the wheel back")
	r.jose_button.pressed.emit()
	jose_drive(1600)
	check(r.jose_message.begins_with("Arrived") and Vector2(eye.sim.get_position()[0],eye.sim.get_position()[1]).distance_to(t.RAMP_FOOT)<1.0,"José drives to the foot of the ramp: %s %s"%[eye.sim.get_position(),r.jose_message])
	if not recharge():
		return false
	r.select_jose_place(0)
	check(not r.jose_button.disabled,"José can drive up the ramp: "+r.jose_status.text)
	r.jose_button.pressed.emit()
	jose_drive(3000)
	check(not r.jose_engaged and r.squared_up() and absf(eye.sim.get_position()[0])<=Jose.ARRIVAL_M and absf(eye.sim.get_position()[2])<0.000001,"José climbs the ramp and squares up at the crash site: %s %s"%[eye.sim.get_position(),r.jose_message])
	# Down again by hand for the rest.
	if not recharge():
		return false
	t.show_module("Power")
	t.stow_button.pressed.emit()
	for i in range(40):
		eye.step(0.25)
	t.menu.hide()
	hold(KEY_D,30.0,func(): return eye.sim.get_attitude()[0]>=89.0)
	hold(KEY_W,120.0,func(): return eye.sim.get_position()[1]>=12.5)
	floor_at=eye.sim.get_position()
	hold(KEY_A,20.0,func(): return eye.sim.get_attitude()[0]<=1.0)
	check(hold(KEY_W,60.0,func(): return eye.sim.get_position()[0]>=5.0),"drives across the floor")
	eye.step(0.25)
	check(r.floor_in_reach() and eye.status.text.contains("OUTCROP E IN ARM REACH") and not r.drill_request_blocker().contains("reach"),"parked beside outcrop E at %s: %s / %s"%[eye.sim.get_position(),r.drill_request_blocker(),eye.status.text])
	check(eye.sim.toggle_arm(0),"the port arm deploys on the level floor")
	for i in range(40):
		eye.step(0.25)
	check(not eye.sim.start_ground_trial(-1),"the wreck stays put while the arm is out")
	check(eye.sim.toggle_arm(0),"and stows again")
	for i in range(40):
		eye.step(0.25)
	check(hold(KEY_S,60.0,func(): return eye.sim.get_position()[0]<=floor_at[0]),"backs up to where it turned")
	hold(KEY_D,30.0,func(): return eye.sim.get_attitude()[0]>=89.0)
	if not check(hold(KEY_S,120.0,func(): return eye.sim.get_position()[1]<=0.1),"backs up the ramp to the spine: %s %s"%[eye.sim.get_position(),eye.status.text]):
		return false
	check(absf(eye.sim.get_position()[2])<0.000001,"back at the height of the arm's work points")
	t.show_module("Recovery")
	r.refresh()
	r.jose_picker.item_selected.emit(1)
	r.jose_button.pressed.emit()
	jose_drive(1600)
	check(eye.sim.toggle_arm(0),"port arm redeploys after the climb")
	for i in range(40):
		eye.step(0.25)
	return check(r.squared_up() and r.at_source_station(10),"home from the basin: %s %.3f %s"%[eye.sim.get_position(),eye.sim.get_attitude()[0],r.jose_message])
func verify_native_obstacle_contact(site: Node3D) -> void:
	# Isolated legacy diagnostic: not an opening-flight unlock.
	var diagnostic: Object=ClassDB.instantiate("EverwardSim")
	if not check(site.seed_native(diagnostic),"diagnostic registers same native obstacle manifest"):
		return
	var target: Array=site.ROCKS[0]["native"]
	var direction:=Vector3(target[0],target[1],target[2]).normalized()
	check(diagnostic.set_velocity(direction.x,direction.y,direction.z),"isolated diagnostic approach")
	for i in range(60):
		diagnostic.advance_ticks(250000)
		if diagnostic.get_last_contact()["has_contact"]:
			break
	var contact: Dictionary=diagnostic.get_last_contact()
	var matched:=false
	for rock in site.ROCKS:
		if contact["has_contact"] and contact["body_id"]==rock["id"]:
			var center: PackedFloat64Array=diagnostic.get_body_center(rock["id"])
			var hit: PackedFloat64Array=contact["point"]
			matched=is_equal_approx(Vector3(hit[0]-center[0],hit[1]-center[1],hit[2]-center[2]).length(),rock["radius"])
	check(matched,"native contact lies on registered obstacle sphere")
	check(diagnostic.get_storage_used_kg()==0,"obstacle contact awards no material")
	print("CRASH_SITE_CONTACT_PASS body=",contact["body_id"]," tick=",contact["tick"])

func verify_recharge_batch() -> bool:
	var candidate=Scene.instantiate()
	candidate.running=false
	get_root().add_child(candidate)
	if not check(candidate.ready_for_boot and candidate.hibernate(),"batch test isolated opening hibernation"):
		candidate.queue_free()
		return false
	var panel: VBoxContainer=candidate.terminal.recovery
	var start: String=candidate.sim.save_json()
	candidate.terminal.chosen_id="solar"
	var checkpoint: String=candidate.capture_opening_checkpoint()
	var envelope: Variant=JSON.parse_string(checkpoint)
	check(envelope is Dictionary and envelope.get("version")==1 and envelope.get("native")==start,"opening envelope preserves exact native state")
	check(candidate.sim.save_json()==start,"checkpoint capture does not advance time")
	panel.state="approach"
	check(candidate.capture_opening_checkpoint().is_empty() and candidate.opening_checkpoint_blocker().contains("acquisition"),"active route cannot checkpoint")
	panel.state="idle"
	panel.refresh()
	check(panel.recharge_status.text.contains("%)"),"D08 reserve percentage shown alongside kJ")
	check(panel.recharge_status.text.contains("ETA") or panel.recharge_status.text.contains("No net charge"),"D08 charging ETA or explicit no-charge reason shown")
	var start_tick: int=candidate.sim.get_tick()
	panel.recharge_batch_button.pressed.emit()
	var batch: String=candidate.sim.save_json()
	var batch_tick: int=candidate.sim.get_tick()
	check(batch_tick-start_tick>=2399980000 and batch_tick-start_tick<=2400020000,"bounded four cycle advancement")
	check(candidate.sim.get_awakening_energy()["hibernate"],"batch does not restart circuits")
	if not check(not batch.is_empty() and candidate.sim.load_json(start),"restore unmodified initial checkpoint for equivalence"):
		candidate.queue_free()
		return false
	for i in range(4):
		panel.recharge_button.pressed.emit()
	check(candidate.sim.save_json()==batch,"four single cycles and one batch identical native state")
	check(candidate.sim.load_json(start),"restore before target wait")
	panel.refresh()
	check(not panel.recharge_target_button.disabled,"target recharge offered from low reserve")
	candidate.terminal.show_module("Power")
	var guided_before: String=candidate.sim.save_json()
	candidate.terminal.follow_guidance()
	check(candidate.terminal.active_module=="Recovery" and candidate.sim.save_json()==guided_before,"Fix_It navigates to recharge without advancing time")
	panel.recharge_target_button.pressed.emit()
	var target_save: String=candidate.sim.save_json()
	check(candidate.sim.get_stored_energy_j()>=0.9*candidate.sim.get_energy_capacity_j() and candidate.sim.get_tick()-start_tick<=16*600020000,"target wait earns reserve with bounded cycles")
	check(candidate.sim.get_awakening_energy()["hibernate"] and panel.recharge_target_button.disabled,"target wait never restarts or repeats at target")
	check(candidate.terminal.guidance_state()["module"]=="Power","reached target guides explicit restart")
	check(candidate.sim.load_json(start),"restore before manual target equivalence")
	for cycle in range(16):
		if candidate.sim.get_stored_energy_j()>=0.90*candidate.sim.get_energy_capacity_j():
			break
		panel.recharge_button.pressed.emit()
	check(candidate.sim.save_json()==target_save,"target wait identical to individual cycles")
	candidate.terminal.chosen_id="propulsion"
	check(candidate.restore_opening_checkpoint(checkpoint) and candidate.sim.save_json()==start,"opening checkpoint restores exact native state")
	check(candidate.terminal.chosen_id=="solar","checkpoint restores player goal, not incidental selection")
	var corrupt: Dictionary=envelope.duplicate(true)
	corrupt["selected_source"]=999
	check(not candidate.restore_opening_checkpoint(JSON.stringify(corrupt)) and candidate.sim.save_json()==start,"invalid selection leaves live state unchanged")
	corrupt=envelope.duplicate(true)
	corrupt["scene"]="diagnostic"
	check(not candidate.restore_opening_checkpoint(JSON.stringify(corrupt)) and candidate.sim.save_json()==start,"wrong scene refused")
	corrupt=envelope.duplicate(true)
	corrupt["native"]="{}"
	check(not candidate.restore_opening_checkpoint(JSON.stringify(corrupt)) and candidate.sim.save_json()==start,"invalid native state refused")
	# Mutate only one authored source property, then round-trip through the
	# real native loader so the scene guard cannot pass just because the
	# serialized text was noncanonical.
	for mutation in [
			{"key":"sample_mass_kg","value":0.0},
			{"key":"material_id","value":"wrong-opening-lot"},
			{"key":"radius_m","value":0.07},
			{"key":"velocity_mps","value":{"x":0.01,"y":0.0,"z":0.0}},
			{"key":"radius_m","value":100.0,"body_id":"crash-rock-01"},
			{"key":"radius_m","value":0.01,"body_id":"crash-rock-01"}]:
		var altered: Dictionary=JSON.parse_string(start)
		var target_id: String=mutation.get("body_id",panel.SOURCES[0]["id"])
		var mutation_label: String=mutation["key"]+" of "+target_id
		var found:=false
		for body in altered["probes"][0]["static_bodies"]:
			if body["body_id"]==target_id:
				body[mutation["key"]]=mutation["value"]
				found=true
				break
		check(found,"authored body present for "+mutation_label)
		var native_probe: Object=ClassDB.instantiate("EverwardSim")
		if not check(native_probe!=null and native_probe.load_json(JSON.stringify(altered,"",false,true)),"native accepts altered "+mutation_label):
			candidate.queue_free()
			return false
		var canonical: String=native_probe.save_json()
		check(not canonical.is_empty() and canonical!=start,"canonical altered "+mutation_label)
		corrupt=envelope.duplicate(true)
		corrupt["native"]=canonical
		check(not candidate.restore_opening_checkpoint(JSON.stringify(corrupt)) and candidate.sim.save_json()==start,"scene refuses altered "+mutation_label+" without mutation")
	# Native saves may legitimately contain additional bodies in other scenes,
	# but this authored opening cannot render or safely accept them.
	var extra: Dictionary=JSON.parse_string(start)
	var unexpected: Dictionary=extra["probes"][0]["static_bodies"][0].duplicate(true)
	unexpected["body_id"]="unexpected-checkpoint-obstacle"
	unexpected["radius_m"]=1.0
	extra["probes"][0]["static_bodies"].append(unexpected)
	var extra_probe: Object=ClassDB.instantiate("EverwardSim")
	if not check(extra_probe!=null and extra_probe.load_json(JSON.stringify(extra,"",false,true)),"native accepts additional collision body"):
		candidate.queue_free()
		return false
	corrupt=envelope.duplicate(true)
	corrupt["native"]=extra_probe.save_json()
	check(not candidate.restore_opening_checkpoint(JSON.stringify(corrupt)) and candidate.sim.save_json()==start,"scene refuses unexpected collision body without mutation")
	var test_path: String="user://genesis-checkpoint-test-"+str(Time.get_ticks_usec())+".json"
	check(not FileAccess.file_exists(test_path),"fresh isolated checkpoint slot")
	check(candidate.write_checkpoint_file(test_path,checkpoint) and candidate.read_checkpoint_file(test_path)==checkpoint,"durable checkpoint staged and read back")
	check(not candidate.write_checkpoint_file(test_path,"") and candidate.read_checkpoint_file(test_path)==checkpoint,"empty replacement preserves prior checkpoint")
	# Force a rename failure without touching a real player slot. A directory
	# cannot be replaced with the staged file; only our stage may be removed.
	var blocked_path: String=test_path+"-blocked"
	check(DirAccess.make_dir_absolute(ProjectSettings.globalize_path(blocked_path))==OK,"create isolated blocked destination")
	check(not candidate.write_checkpoint_file(blocked_path,checkpoint),"directory destination refuses checkpoint")
	check(DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(blocked_path)),"failed replacement preserves destination")
	var stage_prefix: String=blocked_path.get_file()+".stage-"
	var stage_count:=0
	for filename in DirAccess.get_files_at("user://"):
		if filename.begins_with(stage_prefix):
			stage_count+=1
	check(stage_count==0,"failed replacement leaves no staged checkpoint")
	check(DirAccess.remove_absolute(ProjectSettings.globalize_path(blocked_path))==OK,"remove isolated blocked destination")
	check(candidate.read_checkpoint_file(test_path)==checkpoint,"failed unrelated save preserves valid checkpoint")
	check(candidate.sim.load_json(target_save),"later checkpoint test state")
	var later: String=candidate.capture_opening_checkpoint()
	check(candidate.write_checkpoint_file(test_path,later) and candidate.read_checkpoint_file(test_path)==later,"verified replacement checkpoint")
	check(candidate.restore_opening_checkpoint(candidate.read_checkpoint_file(test_path)) and candidate.sim.save_json()==target_save,"disk checkpoint restoration")
	check(DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path))==OK,"remove isolated test artifact")
	check(candidate.sim.load_json(batch),"restore original batch test state")
	var selection_before: String=candidate.sim.save_json()
	panel.select_recharge_target(0)
	check(panel.recharge_target_fraction==0.50 and candidate.sim.save_json()==selection_before,"choose reserve without advancing time")
	panel.select_recharge_target(-1)
	panel.select_recharge_target(99)
	check(panel.recharge_target_fraction==0.50,"invalid reserve goal refused")
	panel.recharge_target_button.pressed.emit()
	check(candidate.sim.get_stored_energy_j()>=0.50*candidate.sim.get_energy_capacity_j(),"selected reserve reached")
	check(candidate.sim.load_json(batch),"restore after alternate target")
	panel.select_recharge_target(2)
	var invalid_before: String=candidate.sim.save_json()
	panel.wait_for_recharge(99)
	check(candidate.sim.save_json()==invalid_before,"unbounded wait refused")
	for i in range(24):
		if candidate.sim.get_energy_capacity_j()-candidate.sim.get_stored_energy_j()<=7400.0:
			break
		panel.recharge_button.pressed.emit()
	var near_full_tick: int=candidate.sim.get_tick()
	panel.recharge_batch_button.pressed.emit()
	check(candidate.sim.get_stored_energy_j()==candidate.sim.get_energy_capacity_j(),"batch stops at full reserve")
	check(candidate.sim.get_tick()-near_full_tick<=600020000,"full reserve stops remaining cycles")
	panel.refresh()
	check(panel.recharge_button.disabled and panel.recharge_batch_button.disabled,"full reserve disables waits")
	check(panel.recharge_blocker()=="Battery reserve is full.","full battery explanation")
	check(panel.recharge_status.text.contains("Blocked") and panel.recharge_status.text.contains("Battery reserve is full."),"full reserve reason visible without tooltip")
	var full: String=candidate.sim.save_json()
	panel.recharge_batch_button.pressed.emit()
	check(candidate.sim.save_json()==full,"full reserve request no-op")
	candidate.queue_free()
	return failures==0

# Intersect the actual authored cap, not merely the AABB of the rock.
# Frontmost (+x) point of a mesh along the x axis at one height and depth.
func front_x(node: MeshInstance3D,y: float,z: float) -> float:
	var best:=-INF
	var faces: PackedVector3Array=node.mesh.get_faces()
	for i in range(0,faces.size(),3):
		var hit: Variant=Geometry3D.ray_intersects_triangle(Vector3(10,y,z),Vector3.LEFT,faces[i],faces[i+1],faces[i+2])
		if hit!=null:
			best=maxf(best,hit.x)
	return best

func surface_y(node: MeshInstance3D, x: float, z: float) -> float:
	var a:=Vector3(x,node.position.y+node.mesh.get_aabb().end.y+0.01,z)-node.position
	var b:=Vector3(x,node.position.y+node.mesh.get_aabb().position.y-0.01,z)-node.position
	var highest: float=-INF
	var faces: PackedVector3Array=node.mesh.get_faces()
	for i in range(0,faces.size(),3):
		var hit=Geometry3D.segment_intersects_triangle(a,b,faces[i],faces[i+1],faces[i+2])
		if hit!=null:
			highest=maxf(highest,hit.y+node.position.y)
	return highest

func run() -> void:
	if "--recharge-only" in OS.get_cmdline_user_args():
		var ok:=verify_recharge_batch()
		if ok:
			print("INTEGRATED_PROGRESSION_PASS checks=",checks)
		else:
			printerr("PROGRESSION_FAIL recharge-only")
		quit(0 if ok else 1)
		return
	if not setup_battery_capture() or not setup_plan_evidence():
		quit(2)
		return
	if not verify_recharge_batch():
		finish()
		return
	eye=Scene.instantiate()
	eye.running=false
	get_root().add_child(eye)
	if not check(eye.ready_for_boot,"normal scene initialized"):
		finish()
		return
	t=eye.terminal
	r=t.recovery
	check(eye.sim.get_storage_used_kg()==0 and r.picker.disabled,"blind empty opening")
	check(eye.specimen_markers.size()==11 and not eye.specimen_markers["survey-specimen-01"].visible,"blind physical geometry withheld")
	check(not r.plot.online and r.plot.points.is_empty(),"blind reconstruction withheld")
	check(not eye.installed_hardware.parts["drive"].visible,"opening has no unearned drive")
	var site: Node3D=eye.crash_site
	check(site!=null and site.shelves.size()==11 and site.collision_visuals.size()==19 and site.collision_visuals.has("crash-outcrop-d") and site.collision_visuals.has("crash-ridge-aft"),"authored terrain manifest: five rocks, outcrops D and E, eight crags, the ice seam, two sunk crags, and the aft ridge")
	verify_native_obstacle_contact(site)
	for rock in site.ROCKS:
		var mesh: MeshInstance3D=site.collision_visuals[rock["id"]]
		var reach:=0.0
		for v in mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			reach=maxf(reach,(mesh.basis*v).length())
		check(not mesh.visible and eye.sim.get_body_center(rock["id"]).size()==3 and reach<=float(rock["radius"])+0.001 and reach>float(rock["radius"])*0.97,"native obstacle drawn out to its registered radius and never past it (%.4f of %.4f)"%[reach,rock["radius"]])
	for source in r.SOURCES:
		var center: Vector3=site.point(source["position"])
		var shelf: MeshInstance3D=site.shelves[source["id"]]
		var shelf_bounds: AABB=shelf.mesh.get_aabb()
		check(shelf.mesh is ArrayMesh and shelf.mesh.get_faces().size()==144,"faceted closed outcrop surfaces")
		check(is_equal_approx(shelf.position.y+shelf_bounds.end.y,center.y-0.06) and site.floor_surface_y<center.y-0.06,"original source lower tangent and floor clearance")
		check(is_equal_approx(shelf_bounds.size.x,0.34) and is_equal_approx(shelf_bounds.size.z,0.08),"fractured geometry preserves verified envelope")
		check(is_equal_approx(surface_y(shelf,center.x,center.z),center.y-0.06),"actual top triangles meet specimen lower tangent")
		# The arch face at this shelf: in front of the shelf's back end, so the
		# shelf is rooted in rock, and behind the specimen itself.
		var face_x: float=front_x(site.arch,center.y-0.085,center.z)
		check(face_x>shelf.position.x+shelf_bounds.position.x+0.005 and face_x<center.x-0.06,"shelf rooted in the arch and arch behind specimen %s (face %.3f, shelf back %.3f, specimen %.3f)"%[source["id"],face_x,shelf.position.x+shelf_bounds.position.x,center.x])
	var arch_bounds: AABB=site.arch.mesh.get_aabb()
	check(arch_bounds.position.y<=site.floor_surface_y and arch_bounds.end.x<-1.3187,"arch grounded and entirely behind every specimen")


	if not check(eye.route_optical_power(true),"restore optics"):
		finish()
		return
	r.refresh()
	check(r.plot.online and r.plot.points.size()==11,"optics expose native reconstruction")
	for rock in site.ROCKS:
		var mesh: MeshInstance3D=site.collision_visuals[rock["id"]]
		check(mesh.visible and mesh.global_position.is_equal_approx(eye.native_point(eye.sim.get_body_center(rock["id"]))),"native obstacle rendered at collision center")

	check(eye.route_optical_power(false),"isolate optics")
	check(t.next_goal_source().get("unavailable",false),"optical isolation reports unknown source availability, not exhaustion")
	check(not r.plot.online and r.plot.points.is_empty(),"optical loss immediately clears plot")
	check(not site.collision_visuals["crash-rock-01"].visible,"native obstacle geometry gated by optical isolation")
	check(eye.route_optical_power(true),"restore optics after visual check")
	check(t.next_goal_source().has("index") and not t.next_goal_source().get("unavailable",false),"restored optics expose a live recovery source again")
	r.refresh()
	var first: MeshInstance3D=eye.specimen_markers["awakening-specimen-01"]
	check(first.visible and first.global_position.is_equal_approx(eye.native_point(eye.sim.get_body_center("awakening-specimen-01"))),"native specimen geometry follows actual world center")
	for i in range(3):
		if not acquire(i):
			finish()
			return
	eye._refresh()
	check(not first.visible and first.get_parent()==eye.survey_view,"intake removes visual body")
	check(site.shelves["awakening-specimen-01"].visible,"fixed outcrop persists after specimen intake")
	r.refresh()
	check(r.plot.points.size()==8,"intake removes source from reconstruction")
	check(absf(eye.sim.get_storage_used_kg()-1.15)<1e-9,"three independent sources banked")
	var before: String=eye.sim.save_json()
	check(not before.is_empty() and eye.sim.load_json(before) and eye.sim.save_json()==before,"unmodified native checkpoint roundtrip")
	r.refresh()
	check(r.action.disabled,"cannot recover consumed source twice")
	t.show_module("Power")
	t.sleep_button.pressed.emit()
	var reserve: float=eye.sim.get_stored_energy_j()
	t.show_module("Recovery")
	r.refresh()
	check(not r.recharge_button.disabled,"passive recharge wait available")
	# Actual player command, each click advances one native illumination cycle.
	for i in range(16):
		if eye.sim.get_stored_energy_j()>=100000:
			break
		var tick_before: int=eye.sim.get_tick()
		if not wait_cycle():
			check(false,"initial recharge refused")
			finish()
			return
		if not check(eye.sim.get_tick()-tick_before>=599980000,"explicit wait advances native time"):
			finish()
			return
	check(eye.sim.get_stored_energy_j()>=100000 and eye.sim.get_stored_energy_j()>reserve,"earned reserve by passive recharge")
	eye._refresh()
	t.show_module("Power")
	t.refresh()
	t.cpu_button.pressed.emit()
	t.sensor_button.pressed.emit()
	t.thermal_button.pressed.emit()
	t.show_module("Recovery")
	r.refresh()
	var powered_tick: int=eye.sim.get_tick()
	r.recharge_button.pressed.emit()
	r.recharge_batch_button.pressed.emit()
	check(r.recharge_button.disabled and r.recharge_batch_button.disabled and eye.sim.get_tick()==powered_tick,"powered waits refused")
	check(r.recharge_blocker().contains("Isolate powered circuits"),"powered wait explains recovery action")
	check(r.recharge_status.text.contains("Isolate powered circuits"),"powered wait blocker persistently visible")
	var lot:="awakening-lot-02"
	if not check(select_lot(lot),"select physically acquired second lot"):
		finish()
		return
	t.research_stage.pressed.emit()
	if not experiment("inspect",false):
		finish()
		return
	t.show_module("Recovery")
	r.refresh()
	r.tool_button.pressed.emit()
	if not check(eye.sim.get_arm_state(0)["tool_attached"],"fit processing tool after optical inspection"):
		finish()
		return
	for fixture in GoalChecks.verify()+EnergyChecks.verify()+PurposeChecks.verify()+ReadinessChecks.verify()+PlanChecks.verify()+VisualChecks.verify()+ConsumptionChecks.verify()+UnlockChecks.verify()+JoseChecks.verify()+FeedChecks.verify()+MachineChecks.verify():
		check(fixture["ok"],fixture["name"])
	t.show_module("Engineering")
	for i in t.entries.size():
		if t.entries[i]["id"]=="solar":
			t.inspect_index(i)
			break
	var before_goal: String=eye.sim.save_json()
	# Owner request 2026-12-20: every project shows its ordered plan, and the
	# "Go to step" button only navigates.
	var plan_rows: Array=t.current_plan.get("steps",[])
	check(plan_rows.size()>=13 and t.plan_stages.size()<=6 and t.plan_box.get_children().any(func(line): return String(line.text).begins_with("PLAN — do these in order")),"solar shows a short plan")
	check(t.current_plan["next"].get("question_id")=="electrical" and t.current_plan["next"].get("lot")==lot and t.plan_go.visible and t.plan_go.text.contains("Test it without harming it"),"plan next step is the real native question")
	t.plan_go.pressed.emit()
	check(t.active_module=="Research" and t.research_lot==lot and t.research_id=="electrical" and eye.sim.save_json()==before_goal,"plan step button navigates without executing")
	t.show_module("Engineering")
	for i in t.entries.size():
		if t.entries[i]["id"]=="solar":
			t.inspect_index(i)
			break
	t.select_button.pressed.emit()
	check(t.chosen_id=="solar" and t.guidance.text.contains("GOAL: Solar collector"),"active solar goal guides the player")
	t.guidance_button.pressed.emit()
	check(t.active_module=="Research" and t.research_lot==lot and t.research_id=="electrical" and eye.sim.save_json()==before_goal,"goal navigation selects exact lot/question without executing")
	for id in ["electrical","thermal","melt","refine","qualify_electrical","form_electrical","inspect_electrical","qualify_pv","form_collector","inspect_collector","install_collector"]:
		t.refresh()
		var target: Dictionary=t.active_goal_guidance().get("target",{})
		check(target.get("lot")==lot and target.get("question_id")==id,"goal follows real collector prerequisite: "+id+" "+str(target))
		if not experiment(id):
			finish()
			return
	var named_cause:=false
	for note in unlock_notes:
		named_cause=named_cause or note.contains("(unlocked by your result: ")
	check(not unlock_notes.is_empty() and named_cause,"D03 collector route showed what unlocked and why: "+str(unlock_notes.size()))
	var before_ack: String=eye.sim.save_json()
	if t.research_unlock_go.visible:
		t.research_unlock_go.pressed.emit()
		check(eye.sim.save_json()==before_ack and not t.newly_ready_questions.has(t.research_lot+":"+t.research_id),"D03 unlock shortcut only selects and acknowledges")
	var p: Dictionary=eye.sim.get_awakening_energy()
	check(absf(p["collector_peak_w"]-3.92931)<1e-8,"earned first collector contribution")
	check(p["collector_mounts_used"]==1 and p["collector_mounts"]==3,"one of three opening collector mounts used: "+str(p))
	var installed_goal: Dictionary=t.active_goal_guidance()
	var installed_text: String=String(installed_goal.get("text",""))
	if installed_goal.get("module")=="Power":
		check(installed_text.contains("3.929 W peak rating") and installed_text.contains("see Power") and installed_text.contains("1 of 3 collectors"),"D11 names the peak rating and how to extend the array: "+installed_text)
	else:
		check(installed_goal.get("module")=="goal_research" and installed_text.contains("1 of 3 collectors installed (3.929 W peak)"),"with another usable lot, guidance continues to the next collector and names the installed array: "+installed_text)
	t.chosen_id=""
	t.refresh()
	check(eye.installed_hardware.parts["collector"].visible,"earned collector visible")
	check(eye.sim.get_inventory_kg("campaign-solar:"+lot)==0 and eye.sim.get_inventory_kg("campaign-residue:"+lot)>0,"installed part consumed; rejected fraction retained")
	check(eye.sim.get_stored_energy_j()>0,"survived actual processing energy")
	var saved: String=eye.sim.save_json()
	check(not saved.is_empty() and eye.sim.load_json(saved) and eye.sim.save_json()==saved,"final native checkpoint")
	milestone("metrology")
	print("OPENING_COLLECTOR_PEAK_W=",p["collector_peak_w"]," RESERVE_J=",eye.sim.get_stored_energy_j()," TICK=",eye.sim.get_tick())
	# Continue the same native history, with no checkpoint edits.
	if not recharge():
		finish()
		return
	if not acquire(3):
		finish()
		return
	var conductor:="awakening-lot-04"
	if not check(select_lot(conductor),"select independently recovered metrology precursor"):
		finish()
		return
	t.research_stage.pressed.emit()
	if not experiment("inspect",false):
		finish()
		return
	t.show_module("Recovery")
	r.tool_button.pressed.emit()
	if not check(eye.sim.get_arm_state(0)["tool_attached"],"fit tool after new acquisition"):
		finish()
		return
	for id in ["electrical","thermal","melt","refine","qualify_electrical","form_electrical","inspect_electrical","install_metrology"]:
		if not experiment(id):
			finish()
			return
	check(eye.installed_hardware.parts["metrology"].visible and eye.installed_hardware.parts["collector"].visible,"collector and metrology coexist")
	var metrology_project: Dictionary={}
	for entry in t.entries:
		if entry["id"]=="instrument:metrology":
			metrology_project=entry
			break
	check(metrology_project.get("state")=="PROTOTYPE INSTALLED" and not metrology_project.has("question_id") and metrology_project.get("why","").contains(conductor),"planner recognizes actual metrology installation receipt")
	check(eye.sim.get_inventory_kg("campaign-electrical:"+conductor)==0,"independent conductor committed")
	if not recharge():
		finish()
		return
	t.show_module("Recovery")
	r.tool_button.pressed.emit()
	check(not eye.sim.get_arm_state(0)["tool_attached"],"remove tool via Recovery")
	var sample:="awakening-lot-01"
	if not check(select_lot(sample),"select separate intact sample"):
		finish()
		return
	t.research_stage.pressed.emit()
	if not experiment("inspect",false):
		finish()
		return
	t.show_module("Recovery")
	r.tool_button.pressed.emit()
	t.show_module("Research")
	var pre_measurement: Dictionary=t.specimen_receipt(sample)
	check(not pre_measurement.is_empty() and t.process_view.metrology_text(pre_measurement).is_empty(),"installed metrology alone does not disclose volume")
	if not experiment("measure_density"):
		finish()
		return
	var found:=false
	for rec in eye.sim.get_research_knowledge():
		if rec.get("lot")==sample and rec.has("volume_proxy_cm3"):
			found=check(rec["volume_proxy_cm3"]==905.0 and absf(rec["density_proxy_kg_m3"]-420000.0/905.0)<1e-8,"earned apparent density")
	check(found and eye.sim.get_inventory_kg(sample)==0.42,"nondestructive sample measurement")
	t.refresh()
	check(t.specimen_summary.text.contains("905 cm3") and t.specimen_summary.text.contains("464.1 kg/m3"),"earned metrology displayed in research summary")
	var compare_save: String=eye.sim.save_json()
	check(t.comparison_options.has("awakening-lot-03"),"separate retained specimen available for comparison")
	t.pick_comparison(t.comparison_options.find("awakening-lot-03")+1)
	check(t.comparison_summary.text.contains("Apparent density: 464.088 kg/m3 / UNKNOWN"),"measured density never copied to unmeasured lot")
	check(eye.sim.save_json()==compare_save,"metrology comparison read-only")
	check(not t.hypothesis_plan.is_empty() and not t.hypothesis_button.disabled,"retained pair gets a missing measurement hypothesis")
	var planned: Dictionary=t.hypothesis_plan.duplicate()
	check(planned.get("lot")=="awakening-lot-03","hypothesis selects unmeasured retained lot")
	t.hypothesis_button.pressed.emit()
	check(t.research_lot==planned["lot"] and t.research_id==planned["id"],"hypothesis navigates to exact native question")
	check(t.research_run.disabled==(planned["state"]!="ready"),"hypothesis respects native gate")
	check(eye.sim.save_json()==compare_save,"hypothesis selection never executes experiment")
	for i in range(t.sample_picker.item_count):
		if t.sample_lots[i]==sample:
			t.pick_sample(i)
			break
	var measured_receipt: Dictionary=t.specimen_receipt(sample)
	var before_view: String=eye.sim.save_json()
	eye._refresh()
	t.specimen_view_button.pressed.emit()
	var met_view: VBoxContainer=t.process_view
	check(met_view.specimen_rig.visible and met_view.volume_gauge.visible and met_view.status.text.contains("905 cm3"),"earned volume envelope visible")
	for i in range(12):
		met_view.inspect_buttons[1].pressed.emit()
		check(met_view.inside_frame(met_view.specimen_rig,Rect2(Vector2(met_view.feed.size)*0.04,Vector2(met_view.feed.size)*0.92)),"metrology envelope safe orbit "+str(i))
	var malformed: Dictionary=measured_receipt.duplicate(true)
	malformed["density_proxy_kg_m3"]=1.0
	check(met_view.metrology_text(malformed).is_empty(),"inconsistent density refused")
	malformed=measured_receipt.duplicate(true)
	malformed["remaining_kg"]=0.1
	check(met_view.metrology_text(malformed)==met_view.metrology_text(measured_receipt),"density uses original collected mass")
	if battery_evidence!=null:
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var met_frame:=root.get_texture().get_image()
		check(met_frame!=null and not met_frame.is_empty(),"metrology real viewport")
		if met_frame!=null and not met_frame.is_empty():
			var file: String="00_metrology_specimen.png"
			if check(met_frame.save_png(battery_output.path_join(file))==OK,"metrology screenshot saved"):
				battery_frames.append(file)
	t.show_module("Research")
	check(eye.sim.save_json()==before_view and not met_view.specimen_rig.visible,"metrology inspection read-only")
	check(eye.sim.get_inventory_kg("awakening-lot-03")==0.42,"unused third sample retained")
	check(eye.sim.get_awakening_energy()["collector_peak_w"]==p["collector_peak_w"],"collector survives instrument research")
	var final: String=eye.sim.save_json()
	check(not final.is_empty() and eye.sim.load_json(final) and eye.sim.save_json()==final,"combined installed state roundtrip")
	milestone("battery")
	print("CAMPAIGN_METROLOGY_PASS reserve_j=",eye.sim.get_stored_energy_j()," tick=",eye.sim.get_tick())
	if not await battery_campaign() or not mobility_campaign():
		finish()
		return
	finish()

func mobility_campaign() -> bool:
	if not recharge() or not acquire(9) or not inspect_lot("awakening-lot-10") or not fit_fixture():
		return false
	for id in ["thermal","melt","refine","qualify_electrical","form_electrical","inspect_electrical","qualify_drive","install_drive"]:
		if id in ["melt","refine"] and not recharge():
			return false
		if not experiment(id):
			return false
	var p: Dictionary=eye.sim.get_awakening_energy()
	if not check(p["drive_force_n"]==139 and eye.sim.get_inventory_kg("campaign-electrical:awakening-lot-10")==0,"qualified drive installed with exclusive material"):
		return false
	t.refresh()
	check(eye.installed_hardware.parts["drive"].visible and eye.installed_hardware.installed["drive"]["force_n"]==139,"receipt mounts drive housing")
	var survey_marker: MeshInstance3D=eye.specimen_markers["survey-specimen-01"]
	var fixed_center: Vector3=survey_marker.global_position
	t.show_module("Recovery")
	r.picker.item_selected.emit(10)
	check(r.action.disabled and not r.at_source_station(10),"survey target inaccessible from origin")
	check(r.source_name(10)=="Survey station at X=0.178 m - specimen 11","remote source label identifies station and specimen")
	var before: String=eye.sim.save_json()
	r.action.pressed.emit()
	check(r.state=="idle" and eye.sim.save_json()==before,"unreachable UI request cannot award sample")
	t.show_module("Power")
	t.refresh()
	check(t.forward_button.disabled and not t.stow_button.disabled,"arms prevent motion")
	t.stow_button.pressed.emit()
	for i in range(40):
		eye.step(0.25)
	t.refresh()
	if not check(not t.forward_button.disabled,"native stow and trial available"):
		return false
	var origin: PackedFloat64Array=eye.sim.get_position()
	var optical_origin: Vector3=eye.camera.global_position
	var energy: float=eye.sim.get_stored_energy_j()
	t.forward_button.pressed.emit()
	check(eye.sim.get_awakening_energy()["ground_trial_active"] and eye.sim.get_stored_energy_j()==energy-400.0,"explicit prepaid movement")
	check(eye.sim.save_json().is_empty(),"active movement cannot be saved")
	for i in range(20):
		eye.step(0.25)
	var moved: PackedFloat64Array=eye.sim.get_position()
	var distance: float=moved[0]-origin[0]
	if not check(distance>0.15 and distance<0.20 and not eye.sim.get_awakening_energy()["ground_trial_active"] and eye.sim.get_velocity()[0]==0.0,"bounded native movement"):
		return false
	check(is_equal_approx(eye.camera.global_position.z-optical_origin.z,-distance),"camera follows translated probe")
	check(survey_marker.global_position.is_equal_approx(fixed_center),"movement does not drag world resource")
	t.show_module("Recovery")
	r.refresh()
	if not check(r.at_source_station(10) and not r.action.disabled,"survey station reached"):
		return false
	if not acquire(10):
		return false
	eye._refresh()
	check(not survey_marker.visible,"survey intake removes world geometry")
	check(eye.sim.get_inventory_kg("awakening-lot-11")==0.12,"physical survey sample banked")
	check(eye.installed_hardware.parts["collector"].visible and eye.installed_hardware.parts["metrology"].visible and eye.installed_hardware.parts["battery"].visible,"prior hardware persists during mobility")
	var receipts:=0
	for rec in eye.sim.get_research_knowledge():
		if rec.get("provenance")=="physical intake receipt":
			receipts+=1
	check(receipts==11,"eleven unique physical receipts")
	check(r.next_index() == -1 and r.next_source.disabled, "no cycling after final delivery")
	var checkpoint: String=eye.sim.save_json()
	check(not checkpoint.is_empty() and eye.sim.load_json(checkpoint) and eye.sim.save_json()==checkpoint,"surveyed state roundtrip")
	check(eye.sim.get_position()[0]==moved[0],"translated position persists")
	r.refresh()
	check(r.action.disabled,"survey resource cannot be recovered twice")
	var campaign_checkpoint: String=eye.capture_opening_checkpoint()
	var fresh_path: String="user://genesis-campaign-test-"+str(Time.get_ticks_usec())+".json"
	check(not campaign_checkpoint.is_empty() and eye.write_checkpoint_file(fresh_path,campaign_checkpoint),"progressed campaign disk checkpoint")
	var resumed=Scene.instantiate()
	resumed.running=false
	get_root().add_child(resumed)
	check(resumed.ready_for_boot and resumed.sim.get_storage_used_kg()==0.0,"fresh opening before resume")
	check(resumed.restore_opening_checkpoint(resumed.read_checkpoint_file(fresh_path)),"fresh scene restores progressed campaign")
	check(resumed.sim.save_json()==checkpoint and resumed.sim.get_position()[0]==moved[0],"fresh resume preserves exact native ledger and position")
	check(resumed.installed_hardware.parts["collector"].visible and resumed.installed_hardware.parts["metrology"].visible and resumed.installed_hardware.parts["battery"].visible and resumed.installed_hardware.parts["drive"].visible,"earned hardware rehydrates in fresh scene")
	check(resumed.terminal.recovery.selected==10 and resumed.terminal.recovery.delivered() and resumed.terminal.recovery.action.disabled,"restored survey receipt prevents duplicate intake")
	check(not resumed.specimen_markers["survey-specimen-01"].visible,"spent source geometry remains absent")
	check(DirAccess.remove_absolute(ProjectSettings.globalize_path(fresh_path))==OK,"remove isolated campaign checkpoint")
	# Optical Lens Mk I: the alternative route for the survey lot, in the resumed
	# scene, so the main journey still reproduces the owner's 99.6 g refusal.
	if not verify_lens(resumed):
		return false
	resumed.queue_free()
	if not verify_jose():
		return false
	if not verify_turning():
		return false
	# Reproduce the owner's exact 99.6 g refusal without fabricating a receipt.
	if not recharge() or not inspect_lot("awakening-lot-11") or not fit_fixture():
		return false
	t.show_module("Research")
	check(t.research_power_row.visible and t.research_circuit_buttons[3].text.contains("ON"),"contextual research circuit state")
	t.research_circuit_buttons[3].pressed.emit()
	check(eye.sim.get_power_allocations()[3]==0 and t.research_circuit_buttons[3].text.contains("OFF"),"research thermal switch uses native allocation")
	t.research_circuit_buttons[3].pressed.emit()
	check(eye.sim.get_power_allocations()[3]==25,"research thermal restart")
	for id in ["thermal","melt","refine"]:
		if id in ["melt","refine"] and not recharge():
			return false
		if not experiment(id):
			return false
	t.show_module("Research")
	t.refresh()
	t.crusher_seat.pressed.emit()
	for id in ["qualify_electrical","qualify_tray"]:
		for i in range(t.research_rows.size()):
			if t.research_rows[i]["id"]!=id:
				continue
			t.pick_question(i)
			check(t.research_run.disabled and t.research_info.text.contains("99.600 g") and t.research_info.text.contains("Shortfall: 0.400 g"),id+" exact feed blocker")
			check(t.research_work_label.text.contains("100 J"),id+" native work budget")
			var reserve: float=eye.sim.get_stored_energy_j()
			t.research_run.pressed.emit()
			check(eye.sim.get_stored_energy_j()==reserve and eye.sim.get_phase_cycle().is_empty(),id+" blocked action spends nothing")
	t.crusher_release.pressed.emit()
	# D15: verify catalog against the same real survey lot and native receipts.
	var catalog_before: String=eye.sim.save_json()
	t.show_module("Materials")
	check(t.material_browser.visible and t.data_label.text.contains("RECOVERED MATERIAL CATALOG | 11 specimen(s)"),"catalog includes every physical receipt after survey")
	var survey_catalog: Dictionary={}
	for item in t.latest_snapshot.get("campaign_research",[]):
		if item.get("lot")=="awakening-lot-11":
			survey_catalog=item
			break
	var thermal_receipt: Dictionary=survey_catalog.get("catalog_thermal_receipt",{})
	check(thermal_receipt.get("test")=="thermal" and is_equal_approx(float(thermal_receipt.get("mass_kg",0.0)),0.12) and thermal_receipt.has("heat_input_j"),"catalog binds thermal conditions to native experiment receipt")
	check(is_equal_approx(float(survey_catalog.get("refined_available_kg",0.0)),0.0996) and t.data_label.text.contains("99.600 g refined feed on hand"),"catalog reports exact native near-threshold stock")
	var lineage_matches:=false
	for form in survey_catalog.get("catalog_lineage",[]):
		if form["lot"]==survey_catalog.get("residue_lot") and is_equal_approx(float(form["available_kg"]),eye.sim.get_inventory_kg(form["lot"])):
			lineage_matches=true
	check(lineage_matches,"catalog residue quantity comes from live derivative inventory")
	t.material_filter.select(2)
	t.material_filter.item_selected.emit(2)
	check(t.material_filter_key=="thermal" and t.data_label.text.contains("awakening-lot-11") and t.data_label.text.contains("heat input"),"thermal evidence filter retains the measured survey lot")
	t.material_filter.select(4)
	t.material_filter.item_selected.emit(4)
	check(t.material_filter_key=="stock" and t.data_label.text.contains("awakening-lot-11"),"available-stock filter retains unspent survey feed")
	t.material_filter.select(0)
	t.material_filter.item_selected.emit(0)
	check(eye.sim.save_json()==catalog_before,"catalog selection and all filters leave native state unchanged")
	t.show_module("Research")
	milestone("complete")
	print("CAMPAIGN_MOBILITY_PASS displacement_m=",distance," reserve_j=",eye.sim.get_stored_energy_j()," tick=",eye.sim.get_tick())
	return failures==0

func choose(picker: OptionButton, value: String) -> bool:
	for i in range(picker.item_count):
		if picker.get_item_text(i)==value:
			picker.select(i)
			picker.item_selected.emit(i)
			return true
	return check(false,"picker missing "+value)

func inspect_lot(lot: String) -> bool:
	t.show_module("Recovery")
	if eye.sim.get_arm_state(0)["tool_attached"]:
		r.tool_button.pressed.emit()
	if not check(select_lot(lot),"select physical lot "+lot):
		return false
	t.research_stage.pressed.emit()
	return experiment("inspect",false)

func fit_fixture() -> bool:
	t.show_module("Recovery")
	if not eye.sim.get_arm_state(0)["tool_attached"]:
		r.tool_button.pressed.emit()
	return check(eye.sim.get_arm_state(0)["tool_attached"],"processing tool fitted")

func battery_campaign() -> bool:
	if not recharge():
		return false
	for index in range(4,9):
		if not acquire(index):
			return false
	var roles: Array[String]=["awakening-lot-05","awakening-lot-06","awakening-lot-07","awakening-lot-08"]
	for lot in roles:
		if not inspect_lot(lot) or not fit_fixture():
			return false
		for id in ["electrical","thermal","bias_pulse"]:
			if not experiment(id):
				return false
		check(eye.sim.get_inventory_kg(lot)==0.04,"untreated screened role mass "+lot)
	audit_plans("before cell assembly")
	t.show_module("Research")
	t.refresh()
	var lab: VBoxContainer=t.cell_lab
	check(not lab.cell_diagram.visible and lab.diagram_state.is_empty(),"no schematic before native cell exists")
	check_playtest_reports(lab,roles)
	t.show_module("Research")
	t.refresh()
	for i in range(4):
		if not choose(lab.role_pickers[i],roles[i]):
			return false
	if not check(not lab.assembly_button.disabled,"four distinct screened physical roles"):
		return false
	# What the tests promise, the dry trial reads.
	var promised: Dictionary=lab.Rule.expect(lab.records_of(PackedStringArray(roles),lab.usable_records()))
	check(promised.get("pass",false) and lab.Rule.best(lab.usable_records()).size()==4,"the tests of these four say they make a working cell")
	# Trying the order dry costs energy only, and reads what the sealed cell will.
	var before_trial: float=eye.sim.get_stored_energy_j()
	lab.trial_button.pressed.emit()
	var dry: Dictionary=lab.trials.get("|".join(roles),{})
	check(not dry.is_empty() and is_equal_approx(before_trial-eye.sim.get_stored_energy_j(),5.0) and roles.all(func(l): return eye.sim.get_inventory_kg(l)==0.04),"a dry trial costs 5 J and no material")
	for key in ["ocv_v","internal_ohm","peak_k","efficiency"]:
		check(is_equal_approx(promised.get(key,-1.0),dry.get(key,-2.0)),"the tests foretell the dry trial: "+key)
	check(not lab.Rule.expect(lab.records_of(PackedStringArray([roles[1],roles[0],roles[2],roles[3]]),lab.usable_records()))["pass"],"swapped electrodes give no voltage")
	var reserve: float=eye.sim.get_stored_energy_j()
	lab.assembly_button.pressed.emit()
	var cell_id: String="campaign-cell:"+roles[0]
	if not check(eye.sim.get_inventory_kg(cell_id)==0.08 and eye.sim.get_stored_energy_j()==reserve-80.0,"sealed cell conserves mass and assembly energy"):
		return false
	check(lab.cell_diagram.visible and lab.diagram_state==eye.sim.get_test_cells()[0],"assembly diagram uses native receipt")
	check(lab.diagram_measurement.text.contains("not yet measured"),"no fabricated electrical measurement")
	await battery_capture("01_assembled",lab)
	for i in range(4):
		check(lab.diagram_roles[i].text.contains(roles[i]),"actual role provenance "+roles[i])
	for lot in roles:
		check(eye.sim.get_inventory_kg(lot)==0.02,"retained role material "+lot)
	for step in ["measure","charge","discharge","charge","discharge","thermal"]:
		# Time held for reading still lets the one step pass that the next test needs.
		var moment: float=eye.held_step()
		check(moment>0.0 and is_zero_approx(eye.held_step()),"one moment passes after the last cell step, before "+step)
		eye.step(moment)
		audit_plans("before cell "+step)
		t.show_module("Research")
		lab.refresh()
		if not choose(lab.step_picker,step) or not check(not lab.run_button.disabled and lab.step_picker.get_item_text(lab.step_picker.selected)==step,"cell experiment ready "+step):
			return false
		reserve=eye.sim.get_stored_energy_j()
		lab.run_button.pressed.emit()
		check(lab.diagram_state==eye.sim.get_test_cells()[0],"diagram reflects recorded "+step)
		check(lab.diagram_measurement.text.contains("Measured:"),"only earned measurement displayed")
		if step=="charge":
			check(eye.sim.get_stored_energy_j()==reserve-200.0,"charge costs real bus energy")
			if eye.sim.get_test_cells()[0]["cycles"]==0:
				await battery_capture("02_charged",lab)
		elif step=="discharge":
			check(eye.sim.get_stored_energy_j()==reserve,"isolated discharge cannot charge bus")
	var cell: Dictionary=eye.sim.get_test_cells()[0]
	check(dry["ocv_v"]==cell["ocv_v"] and dry["internal_ohm"]==cell["internal_ohm"] and dry["peak_k"]==cell["peak_k"] and dry["pass"]==cell["qualified_candidate"],"the dry trial told the truth about the sealed cell")
	if not check(cell["qualified_candidate"] and cell["cycles"]==2 and not cell["charged"],"qualified discharged prototype cell"):
		return false
	for lot in ["awakening-lot-03","awakening-lot-09"]:
		if not recharge() or not inspect_lot(lot) or not fit_fixture():
			return false
		for id in ["thermal","melt","refine","qualify_electrical","form_electrical","inspect_electrical"]:
			if id in ["melt","refine"] and not recharge():
				return false
			if not experiment(id):
				return false
	eye.step(0.05)
	audit_plans("before battery manufacture")
	t.show_module("Research")
	t.refresh()
	var conductor: String="campaign-electrical:awakening-lot-09"
	var insulator: String="campaign-electrical:awakening-lot-03"
	if not choose(lab.conductor_picker,conductor) or not choose(lab.insulator_picker,insulator):
		return false
	if not check(not lab.pack_button.disabled,"qualified parts and cell available: "+lab.status_text.text):
		return false
	var mass: float=0.08+eye.sim.get_inventory_kg(conductor)+eye.sim.get_inventory_kg(insulator)
	var capacity: float=eye.sim.get_energy_capacity_j()
	reserve=eye.sim.get_stored_energy_j()
	lab.pack_button.pressed.emit()
	cell=eye.sim.get_test_cells()[0]
	if not check(cell["module_manufactured"] and not cell["module_installed"],"manufactured module banked"):
		return false
	check(eye.sim.get_inventory_kg(cell["module_lot"])==mass and eye.sim.get_inventory_kg(conductor)==0.0 and eye.sim.get_inventory_kg(insulator)==0.0 and eye.sim.get_inventory_kg(cell_id)==0.0,"module mass and exclusive lineage")
	check(eye.sim.get_energy_capacity_j()==capacity and eye.sim.get_stored_energy_j()==reserve-150.0,"packaging no capacity or charge credit")
	t.refresh()
	check(not eye.installed_hardware.parts["battery"].visible,"banked module not mounted")
	check(lab.diagram_package.text.contains("BANKED / NOT INSTALLED") and lab.diagram_state==cell,"banked module receipt distinct from installation")
	await battery_capture("03_banked",lab)
	# Making the battery goes on to fit it by itself. Hold that for one tick to look at the plan.
	check(t.press.active and t.press.cell==cell_id,"making the battery goes on to fit it")
	t.press.active=false
	eye.step(0.05)
	audit_plans("before battery install")
	t.show_module("Research")
	lab.refresh()
	if not choose(lab.step_picker,"install_battery") or not check(not lab.run_button.disabled,"installation ready"):
		return false
	reserve=eye.sim.get_stored_energy_j()
	t.press.active=true
	t.press.advance(10.0)
	t.refresh()
	cell=eye.sim.get_test_cells()[0]
	check(cell["module_installed"] and eye.sim.get_inventory_kg(cell["module_lot"])==0.0,"native installation consumes banked module")
	check(eye.sim.get_energy_capacity_j()==capacity+cell["module_capacity_j"] and eye.sim.get_stored_energy_j()==reserve-50.0,"empty capacity increase only")
	check(eye.installed_hardware.parts["battery"].visible and eye.installed_hardware.parts["metrology"].visible and eye.installed_hardware.parts["collector"].visible,"three earned components coexist")
	check(cell["charge_input_j"]==400.0 and is_equal_approx(cell["module_capacity_j"],80000.0*cell["load_output_j"]/400.0) and cell["module_capacity_j"]>50000.0,"capacity derives from measured discharge and derating")
	check(not eye.sim.run_cell_step(cell_id,"install_battery"),"duplicate installation refused")
	check(lab.diagram_package.text.contains("Module INSTALLED") and lab.diagram_state==cell,"installed module receipt")
	await battery_capture("04_installed",lab)
	var diagram_save: String=eye.sim.save_json()
	for i in range(5):
		lab.refresh()
	check(eye.sim.save_json()==diagram_save,"receipt diagram refresh is read-only")
	lab.show_cell_receipt({})
	check(not lab.cell_diagram.visible and lab.diagram_state.is_empty(),"missing receipt clears diagram")
	lab.refresh()
	check(lab.cell_diagram.visible and lab.diagram_state==cell,"diagram restored from native record")
	var receipts:=0
	for rec in eye.sim.get_research_knowledge():
		if rec.get("provenance")=="physical intake receipt":
			receipts+=1
			# The registered source mass is verified by each independent native intake.
	check(receipts==9,"nine unique physical receipts")
	var checkpoint: String=eye.sim.save_json()
	check(not checkpoint.is_empty() and eye.sim.load_json(checkpoint) and eye.sim.save_json()==checkpoint,"combined battery state roundtrip")
	lab.refresh()
	check(lab.diagram_state==eye.sim.get_test_cells()[0] and lab.diagram_package.text.contains("Module INSTALLED"),"receipt diagram restored after reload")
	audit_plans("after battery install")
	milestone("mobility")
	print("CAMPAIGN_BATTERY_PASS capacity_added_j=",cell["module_capacity_j"]," module_mass_kg=",cell["module_mass_kg"]," reserve_j=",eye.sim.get_stored_energy_j()," tick=",eye.sim.get_tick())
	return failures==0

func recharge() -> bool:
	t.show_module("Power")
	t.sleep_button.pressed.emit()
	t.show_module("Recovery")
	r.select_recharge_target(2)
	for i in range(17):
		if eye.sim.get_stored_energy_j()>=110000:
			break
		if not check(not r.recharge_button.disabled,"idle recharge available"):
			return false
		if not wait_cycle(16 if r.can_wait_to_target() else 1):
			return check(false,"native recharge refused")
	if not check(eye.sim.get_stored_energy_j()>=110000,"earned sufficient processing reserve"):
		return false
	t.show_module("Power")
	t.cpu_button.pressed.emit()
	t.sensor_button.pressed.emit()
	t.thermal_button.pressed.emit()
	return check(eye.eye_online,"restore powered circuits")
