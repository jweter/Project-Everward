extends SceneTree
var checks:=0
var failures:=0
const Evidence=preload("res://evidence.gd")
var evidence: RefCounted
var output_dir:=""
var capture_requested:=false
var frame_names: Array[String]=[]
var capture_error:=""
func setup_evidence() -> bool:
	var args:=OS.get_cmdline_user_args()
	if "--openingtest" not in args:
		return true
	for arg in args:
		if arg.begins_with("--out="):
			output_dir=arg.substr(6)
	capture_requested="--capture-opening" in args
	if output_dir.is_empty() or not output_dir.is_absolute_path() or not DirAccess.dir_exists_absolute(output_dir):
		printerr("OPENING_EVIDENCE_FAIL: fresh absolute output directory required")
		quit(2)
		return false
	var dir:=DirAccess.open(output_dir)
	if not dir.get_files().is_empty():
		printerr("OPENING_EVIDENCE_FAIL: directory already holds files")
		quit(2)
		return false
	evidence=Evidence.new("openingtest",args)
	evidence.report["capture_requested"]=capture_requested
	if capture_requested and (DisplayServer.get_name()=="headless" or "--exclusive" not in args):
		evidence.precondition("admitted renderer",false,"capture needs non-headless exclusive invocation")
		evidence.finish(output_dir,"renderer not available or exclusive flag absent")
		quit(2)
		return false
	return true

func capture(label: String,eye: Node) -> void:
	if evidence==null:
		return
	evidence.event("checkpoint",label)
	if not capture_requested or not capture_error.is_empty():
		return
	await settle()
	await RenderingServer.frame_post_draw
	var frame:=root.get_texture().get_image()
	if frame==null or frame.is_empty() or frame.get_width()<640 or frame.get_height()<360:
		capture_error="missing or undersized root viewport at "+label
		return
	var file:=label+".png"
	if frame.save_png(output_dir.path_join(file))!=OK:
		capture_error="PNG write failed at "+label
		return
	frame_names.append(file)
	evidence.event("frame",file)

func check(ok: bool, label: String) -> void:
	checks+=1
	if evidence!=null:
		evidence.check(label,ok,"actual opening regression")
	if not ok:
		failures+=1
		printerr("PLAYER_EXPERIENCE_FAIL "+label)
func _initialize() -> void:
	call_deferred("run")
func settle() -> void:
	await process_frame
	await process_frame
func run() -> void:
	if not setup_evidence():
		return
	root.size=Vector2i(960,540)
	var eye=load("res://earned_eye/awakening.tscn").instantiate()
	eye.running=false
	root.add_child(eye)
	await settle()
	var t=eye.terminal
	var r=t.recovery
	if evidence!=null:
		evidence.sim_tick=func(): return eye.sim.get_tick() if eye.ready_for_boot else -1
		evidence.precondition("native opening initialized",eye.ready_for_boot,"actual awakening scene")
	await capture("01_blind",eye)
	check(eye.ready_for_boot and t.menu.visible and not eye.eye_online,"blind opening")
	check(t.guidance_button.text=="Restore eye","clear first action")
	check(t.guidance.text.contains("working optical feed") and t.guidance.text.contains("NEXT: Restore eye"),"blind probe explains need, purpose and exact first control")
	check(not eye.status_panel.visible,"HUD hidden behind onboard computer")
	check(not eye.photo_mode.enter(),"photo mode refused while blind")
	var cues=eye.interface_cues
	check(cues!=null and not cues.enabled and cues.played_count==0,"silent initial opening")
	for cue in cues.cues.values():
		check(cue is AudioStreamWAV and cue.data.size()>0 and cue.get_length()<0.3,"bounded synthesized UI tone")
	var next_key := InputEventKey.new()
	next_key.keycode = KEY_N
	next_key.pressed = true
	Input.parse_input_event(next_key)
	await settle()
	check(r.selected == 0 and r.next_index() == -1 and not r.plot.selectable, "no selection while blind")
	var initial_energy: float=eye.sim.get_stored_energy_j()
	t.guidance_button.pressed.emit()
	check(eye.eye_online and not t.menu.visible and eye.image.visible,"explicit first eye reveals world, not opaque menu")
	check(eye.sim.get_stored_energy_j()==initial_energy and eye.sim.get_storage_used_kg()==0,"no manufactured reward")
	check(eye.status.text.contains("Tab: onboard computer"),"visible way back")
	check(eye.status_panel.visible,"HUD restored with optical view")
	check(eye.native_arm.fingers.size()==3 and eye.world_sun.shadow_enabled,"three-fingered grapple and bounded shadows")
	const Arm=preload("res://earned_eye/prime_arm.gd")
	for i in range(3):
		var box:=AABB()
		for piece in eye.native_arm.links[i].get_child(0).find_children("*","MeshInstance3D",false,false):
			box=piece.mesh.get_aabb() if box.size==Vector3.ZERO else box.merge(piece.mesh.get_aabb())
		check(maxf(box.size.x,box.size.y)*0.5<=0.12 and box.position.z>0.0 and box.end.z<Arm.LENGTH[i],"arm segment %d stays inside the native arm's width and between its joints: %s"%[i,box])
		var native_length: float=eye.native_arm.joints[i].global_position.distance_to(eye.native_arm.joints[i+1].global_position)
		check(absf(native_length-Arm.LENGTH[i])<1e-4,"arm segment %d is modelled at its native length"%i)
	await capture("02_first_eye",eye)
	check(cues.last_event=="eye" and cues.event_count==1 and cues.played_count==0,"muted optical transition tracked once")
	eye._refresh()
	eye._refresh()
	check(cues.event_count==1,"no repeated cue on refresh")
	check(r.selected == 1 and t.guidance.text.contains("Specimen 2") or t.guidance.text.contains("specimen 02"), "G is aimed at the rock the guide names: "+t.guidance.text)
	r.select_source(0)
	eye._refresh()
	var before_pick: String = eye.sim.save_json()
	Input.parse_input_event(next_key)
	await settle()
	check(r.selected == 1 and eye.status.text.contains("Local specimen 02") and eye.status.text.contains("Wrist to center"), "N changes the optical target and shows wrist range")
	for i in range(9):
		r.cycle_local()
	check(r.selected == 0 and not before_pick.is_empty() and eye.sim.save_json() == before_pick, "station-aware cycle wraps without advancing the simulation")
	var mute_key:=InputEventKey.new()
	mute_key.keycode=KEY_M
	mute_key.pressed=true
	Input.parse_input_event(mute_key)
	await settle()
	check(cues.enabled and eye.status.text.contains("UI TONES ON"),"explicit opt-in UI tones")
	check(eye.sim.get_stored_energy_j()==initial_energy,"tone preference does not consume or grant native energy")
	var tab:=InputEventKey.new()
	tab.keycode=KEY_TAB
	tab.pressed=true
	Input.parse_input_event(tab)
	await settle()
	check(t.menu.visible and t.guidance_button.text in ["Recovery","Find specimen"],"reopen via actual key input")
	t.guidance_button.pressed.emit()
	await settle()
	check(t.active_module=="Recovery" and not r.action.disabled,"first recovery reachable")
	check(not eye.status_panel.visible and not r.status.text.contains(r.INITIAL_MESSAGE),"online recovery has current guidance and hidden HUD")
	check(r.plot.custom_minimum_size.y>=200,"metric reconstruction given usable height")
	t.module_scroll.ensure_control_visible(r.plot)
	await settle()
	for source in r.plot.points:
		check(r.plot.nearest_source(r.plot.pixel_of(source.point)) == source.index, "distinct map hit " + str(source.index))
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = r.plot.global_position + r.plot.pixel_of(r.plot.points[9].point)
	Input.parse_input_event(click)
	await settle()
	click.pressed = false
	Input.parse_input_event(click)
	await settle()
	check(r.selected == 9 and r.picker.selected == 9 and r.state == "idle", "mouse selects without acquisition")
	Input.parse_input_event(next_key)
	await settle()
	check(r.selected == 0 and eye.sim.save_json() == before_pick, "panel N skips remote station and preserves simulation")
	for dimensions in [Vector2i(960,540),Vector2i(1280,720)]:
		root.size=dimensions
		await settle()
		var screen:=Rect2(Vector2.ZERO,Vector2(dimensions))
		for module in ["Fix_It","Engineering","Power","Recovery","Research","Observe","Hardware","Knowledge","Materials","Diagnostics"]:
			t.show_module(module)
			await settle()
			check(screen.encloses(t.menu.get_global_rect()) and screen.encloses(t.module_tabs.get_global_rect()) and screen.encloses(t.guidance_button.get_global_rect()),"pinned navigation fits "+module+" "+str(dimensions))
			var targets: Array[Control]=[]
			if module=="Recovery":
				targets.assign([r.action,r.pause_button,r.tool_button,r.research_button,r.recharge_button,r.recharge_batch_button])
			elif module=="Research":
				# Cell lab is collapsed by default (D13); expand it so its
				# controls are actually laid out before checking reachability.
				if not t.cell_lab_toggle.button_pressed:
					t.cell_lab_toggle.button_pressed=true
					await settle()
				targets.assign([t.research_stage,t.research_run,t.cell_lab.assembly_button,t.cell_lab.run_button,t.cell_lab.pack_button])
			for target in targets:
				t.module_scroll.ensure_control_visible(target)
				await settle()
				check(t.module_scroll.get_global_rect().encloses(target.get_global_rect()),"reachable by scroll "+target.text+" "+str(dimensions))
	t.show_module("Recovery")
	await capture("03_recovery",eye)
	r.action.pressed.emit()
	t.refresh()
	r.cycle_local()
	r.select_plot_source(3)
	check(r.selected == 0 and r.next_source.disabled and not r.plot.selectable, "route locks selection")
	check(t.guidance_button.text=="View eye","acquisition has view action")
	t.guidance_button.pressed.emit()
	check(not t.menu.visible,"observe acquisition without menu")
	await settle()
	check(eye.work_view and eye.status.text.contains("WORK VIEW"),"explicit recovery guidance selects work framing")
	var origin: Vector3=eye.camera.global_position
	var clock: int=eye.sim.get_tick()
	var charge: float=eye.sim.get_stored_energy_j()
	var view_key:=InputEventKey.new()
	view_key.keycode=KEY_V
	view_key.pressed=true
	Input.parse_input_event(view_key)
	await settle()
	check(not eye.work_view and eye.status.text.contains("FORWARD VIEW"),"actual V input returns forward view")
	Input.parse_input_event(view_key)
	await settle()
	check(eye.work_view and eye.camera.global_position==origin and eye.sim.get_tick()==clock and eye.sim.get_stored_energy_j()==charge,"view switch preserves origin, clock and energy")
	for dimensions in [Vector2i(960,540),Vector2i(1280,720)]:
		root.size=dimensions
		await settle()
		var image_rect: Rect2=eye.image.get_global_rect()
		var hud_rect: Rect2=eye.status_panel.get_global_rect()
		check(image_rect.is_equal_approx(Rect2(Vector2.ZERO,Vector2(dimensions))) and image_rect.encloses(hud_rect) and hud_rect.size.y<dimensions.y*0.30,"picture fills the window and the HUD stays along its foot "+str(dimensions)+str(hud_rect))
	check(eye.image.stretch_mode==TextureRect.STRETCH_KEEP_ASPECT_COVERED,"monochrome feed aspect preserved")
	# Photo mode: read-only, pauses the clock, swallows game keys, restores the HUD.
	var was_running: bool=eye.running
	var before_photo: String=eye.sim.save_json()
	for code in [KEY_P,KEY_H,KEY_TAB,KEY_X,KEY_LEFT]:
		var photo_key:=InputEventKey.new()
		photo_key.keycode=code
		photo_key.pressed=true
		Input.parse_input_event(photo_key)
		await settle()
	check(eye.photo_mode.active and not eye.running and not eye.status_panel.is_visible_in_tree() and not t.menu.visible,"photo mode hides the HUD and pauses")
	check(eye.sim.save_json()==before_photo,"photo mode leaves the simulation unchanged")
	eye.photo_mode.leave()
	await settle()
	check(not eye.photo_mode.active and eye.running==was_running and eye.status_panel.is_visible_in_tree(),"leaving photo mode restores the HUD and clock state")
	check(eye.WindowFit.scale_for(Vector2(960,540))==1.0 and eye.WindowFit.scale_for(Vector2(2560,1440))==2.0,"interface enlarges with the window and never shrinks")
	for title in r.sections:
		check(r.sections[title] is FoldableContainer,"recovery group "+title)
	var moved:=false
	var saw_held:=false
	var initial_tip: Vector3=eye.native_arm.joints[3].global_position
	var worst_error:=0.0
	var samples:=0
	var visible_samples:=0
	var held_samples:=0
	var held_visible:=0
	var saw_delivery_feedback:=false
	var link_error:=0.0
	var snap:=0.0
	var last_turn: Array=[]
	var captured_approach:=false
	var captured_carry:=false
	for i in range(600):
		eye.step(0.25)
		var points: Array=eye.sim.get_arm_points(0)
		var turn: Array=[]
		for part in eye.native_arm.joints.slice(0,3)+eye.native_arm.necks+eye.native_arm.links:
			turn.append(part.global_basis.orthonormalized().get_rotation_quaternion())
		for j in range(last_turn.size()):
			snap=maxf(snap,turn[j].angle_to(last_turn[j]))
		last_turn=turn
		for j in range(4):
			worst_error=maxf(worst_error,eye.native_arm.joints[j].global_position.distance_to(eye.native_point(points[j])))
		for j in range(3):
			var link: MeshInstance3D=eye.native_arm.links[j]
			if link.visible:
				var half: Vector3=link.global_basis.y*0.5
				link_error=maxf(link_error,maxf((link.global_position-half).distance_to(eye.native_point(points[j])),(link.global_position+half).distance_to(eye.native_point(points[j+1]))))
		saw_delivery_feedback=saw_delivery_feedback or eye.status.text.contains("carrying specimen to intake")
		var tip: Vector3=eye.native_arm.joints[3].global_position
		moved=moved or tip.distance_to(initial_tip)>0.1
		samples+=1
		if eye.camera.is_position_in_frustum(tip):
			visible_samples+=1
		if eye.sim.get_held_specimen(0)==r.TARGET:
			saw_held=true
			held_samples+=1
			if eye.camera.is_position_in_frustum(tip):
				held_visible+=1
		if not captured_approach and r.state=="approach" and eye.camera.is_position_in_frustum(tip):
			captured_approach=true
			await capture("04_approach",eye)
		if not captured_carry and r.state=="delivery" and eye.sim.get_held_specimen(0)==r.TARGET:
			captured_carry=true
			check(eye.status.text.contains("carrying specimen to intake"),"carry checkpoint HUD matches native delivery")
			check(eye.native_arm.gripped_id==r.TARGET and eye.native_arm.fingers[0].visible and eye.native_arm.fingers[1].visible,"native held specimen drives provisional jaw state")
			await capture("05_carry",eye)
		if r.state in ["complete","blocked"]:
			break
	check(r.state=="complete" and eye.sim.get_inventory_kg(r.LOT)==0.42,"first acquisition with terminal hidden")
	check(moved and saw_held and worst_error<=0.00001,"native arm visual follows deployed approach and carry")
	check(not eye.native_arm.authored_shoulder.visible,"no duplicate static arm")
	check(visible_samples>=30 and held_visible==held_samples and held_samples>0,"work view covers all sampled carrying tips and at least thirty acquisition poses")
	check(eye.native_arm.joints[0].global_position.distance_to(eye.wreck_model.global_transform*eye.native_arm.SHOULDER)<0.001,"the shoulder mount is built for the native shoulder")
	var mounted: Transform3D=eye.native_arm.mount_base.global_transform
	check((mounted*Vector3(0,0,eye.native_arm.HULL_MOUNT.distance_to(eye.native_arm.SHOULDER))).distance_to(eye.native_arm.joints[0].global_position)<0.001 and mounted.origin.distance_to(eye.wreck_model.global_position)<1.2,"the mount runs from the hull to the shoulder")
	check(link_error<=0.00001,"link ends match native joints")
	check(snap<0.5,"no part of the arm snaps round between steps: %.2f rad"%snap)
	check(saw_delivery_feedback,"eye HUD reports real carrying state")
	eye._refresh()
	check(eye.status.text.contains("Specimen recovered"),"eye HUD reports real intake")
	await capture("06_intake",eye)
	check(cues.last_event=="intake" and cues.played_count==2 and cues.event_count==3,"grasp and intake one-shot cues")
	var count: int=cues.played_count
	eye._refresh()
	check(cues.played_count==count,"no duplicate intake cue")
	check(int(cues.machine_heard.get("arm",0))>0 and int(cues.machine_heard.get("arm_heavy",0))>0 and cues.machine_heard.get("heater",0)==0 and cues.machine_heard.get("drive",0)==0,"real arm motion played the motor sound, light on the way out and straining on the way back, and nothing else ran: "+str(cues.machine_heard))
	cues._process(1.0)
	check(not cues.machine_players["arm"].playing and not cues.machine_players["arm_heavy"].playing,"motor sound stops when the arm is still")
	Input.parse_input_event(mute_key)
	await settle()
	check(not cues.enabled and not cues.player.playing,"mute stops UI cue")
	var any_machine:=false
	for p in cues.machine_players.values():
		any_machine=any_machine or p.playing
	check(not any_machine,"mute stops machine sounds")
	var light: float=clampf(float(eye.survival_energy()["irradiance_w_m2"])/1000.0,0.0,1.0)
	check(eye.world_environment.background_color.is_equal_approx(Color(0.012,0.015,0.018).lerp(eye.VisualQuality.HAZE,light)),"background follows native illumination")
	var checkpoint: String=eye.sim.save_json()
	check(not checkpoint.is_empty(),"native stationary checkpoint")
	eye.native_arm.sync(eye.sim,true)
	check(eye.sim.save_json()==checkpoint,"visual update cannot mutate native state")
	check(eye.sim.load_json(checkpoint),"reload physical state")
	eye._refresh()
	check(eye.native_arm.joints[3].global_position.distance_to(eye.native_point(eye.sim.get_arm_points(0)[3]))<=0.00001,"visual pose restored after save load")
	print("ARM_VISUAL_ALIGNMENT max_error_m=",worst_error," link_error_m=",link_error," tip_in_frustum=",visible_samples,"/",samples," held_in_frustum=",held_visible,"/",held_samples)
	r.tool_button.pressed.emit()
	eye._refresh()
	check(eye.native_arm.tool.visible and eye.sim.get_arm_state(0)["tool_attached"],"attachment appears only after native fitting")
	check(not eye.native_arm.fingers[0].visible and not eye.native_arm.fingers[1].visible,"processing attachment replaces jaw presentation")
	r.tool_button.pressed.emit()
	eye._refresh()
	check(not eye.native_arm.tool.visible and not eye.sim.get_arm_state(0)["tool_attached"],"tool removal reflected")
	check(eye.native_arm.fingers[0].visible and eye.native_arm.fingers[1].visible,"jaw presentation returns after tool removal")
	t.toggle()
	check(t.guidance_button.text=="Research","acquired material leads to investigation")
	check(t.guidance.text.contains("SUGGESTED GOAL:") and t.guidance.text.contains("NEXT") and t.guidance.text.contains("Research →"),"material receipt leads to a purpose and specific research route")
	var recommended: Dictionary=t.guidance_state().get("target",{})
	var before_guidance: String=eye.sim.save_json()
	t.guidance_button.pressed.emit()
	check(t.active_module=="Research","guidance navigates, does not run science")
	check(not recommended.is_empty() and t.research_lot==recommended.get("lot") and t.research_id==recommended.get("question_id"),"guide selects the exact native lot and question")
	check(t.chosen_id.is_empty() and eye.sim.save_json()==before_guidance,"following suggested goal does not select project, spend energy or execute research")
	check(eye.sim.get_research_knowledge().size()==1,"only physical receipt")
	await capture("07_research",eye)
	check(eye.hibernate(),"hibernate by explicit command")
	t.refresh()
	check(t.guidance_button.text=="Recharge" and not eye.eye_online and t.guidance_state()["module"]=="Recovery","hibernate explains direct recharge")
	var hibernation_state: String=eye.sim.save_json()
	t.follow_guidance()
	check(t.active_module=="Recovery" and eye.sim.save_json()==hibernation_state,"recharge guidance navigates without spending time or energy")
	check(not eye.native_arm.visible,"optical isolation hides arm reconstruction")
	check(not cues.player.playing,"optical loss silences feedback")
	check(not eye.set_work_view(false) and eye.work_view,"offline view switch refused")
	await capture("08_hibernation",eye)
	if evidence!=null:
		evidence.report["frames"]=frame_names
		evidence.report["visual_status"]="NOT_RUN" if not capture_requested else "REVIEW_REQUIRED"
		if capture_requested:
			evidence.precondition("eight fresh frames",frame_names.size()==8 and capture_error.is_empty(),capture_error)
		evidence.report["final_tick"]=eye.sim.get_tick()
		evidence.report["final_reserve_j"]=eye.sim.get_stored_energy_j()
		evidence.sim_tick=Callable()
		var result: String=evidence.finish(output_dir)
		if result!="PASS":
			failures+=1
	eye.queue_free()
	await create_timer(0.5).timeout
	await settle()
	print("PLAYER_EXPERIENCE_", "PASS" if failures==0 else "FAIL"," checks=",checks)
	quit(0 if failures==0 else 1)
