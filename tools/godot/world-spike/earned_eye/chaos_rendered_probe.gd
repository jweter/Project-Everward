extends SceneTree
## Explicit rendered-only synthetic opening. Never load a campaign/player save.
const Schema := "everward.chaos-rendered/1"
const Novel := preload("res://earned_eye/chaos_novice_observer.gd")
const Visibility := preload("res://earned_eye/chaos_arm_visibility.gd")
const CaptureIds := ["blind","powered","power","work","recovered"]
const CheckIds := ["blind_terminal","next_card","next_bounds","next_font","optics_restored",
	"terminal_toggle","drive_disabled","drive_bounds","drive_refused","work_toggle","recovery_complete","geometry"]
var sandbox := ""
var preset := ""
var resolution := Vector2i.ZERO
var checks: Dictionary = {}
var frames := 0
var eye: Node

func _initialize() -> void:
	run.call_deferred()

func emit_receipt(payload: Dictionary) -> void:
	print("CHAOS_RENDERED ", JSON.stringify(payload))

func refuse() -> void:
	print("CHAOS_RENDERED_REFUSED")
	quit(2)

func guarded(args: PackedStringArray) -> bool:
	var seen := {}
	for arg in args:
		var name := arg.get_slice("=",0)
		if name not in ["--sandbox","--graphics","--capture-size"] or seen.has(name) or not arg.contains("="):
			return false
		seen[name]=true
		var value := arg.substr(name.length()+1)
		match name:
			"--sandbox": sandbox=value.replace("\\","/").simplify_path()
			"--graphics": preset=value
			"--capture-size":
				if value=="960x540":
					resolution=Vector2i(960,540)
				elif value=="1280x720":
					resolution=Vector2i(1280,720)
	if seen.size()!=3 or sandbox.is_empty() or not sandbox.is_absolute_path() or preset not in ["low","medium","high"] or resolution==Vector2i.ZERO:
		return false
	var actual := OS.get_user_data_dir().replace("\\","/").simplify_path()
	var guarded_home := sandbox
	if OS.get_name()=="Windows":
		actual=actual.to_lower()
		guarded_home=guarded_home.to_lower()
	if not actual.begins_with(guarded_home+"/"):
		return false
	if FileAccess.get_file_as_string(sandbox.path_join(".everward-chaos-rendered"))!=Schema+"\n":
		return false
	var path := sandbox.path_join("frames")
	if not DirAccess.dir_exists_absolute(path) or not DirAccess.get_files_at(path).is_empty() or not DirAccess.get_directories_at(path).is_empty():
		return false
	return not FileAccess.file_exists("user://genesis-opening-v1.json") and (
		not DirAccess.dir_exists_absolute("user://saves") or DirAccess.get_files_at("user://saves").is_empty())

func settle() -> void:
	await process_frame
	await process_frame

func key(code: Key) -> void:
	var down := InputEventKey.new()
	down.keycode=code
	down.pressed=true
	Input.parse_input_event(down)
	await settle()
	var up := InputEventKey.new()
	up.keycode=code
	up.pressed=false
	Input.parse_input_event(up)
	await settle()

func capture(id: String) -> bool:
	if frames>=CaptureIds.size() or CaptureIds[frames]!=id:
		return false
	var started := Time.get_ticks_usec()
	await settle()
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image==null or image.is_empty() or image.get_size()!=resolution:
		return false
	var wait_ms := float(Time.get_ticks_usec()-started)/1000.0
	var path := sandbox.path_join("frames").path_join(id+".png")
	if FileAccess.file_exists(path) or image.save_png(path)!=OK:
		return false
	frames+=1
	emit_receipt({"event":"frame","id":id,"width":image.get_width(),"height":image.get_height(),
		"capture_wait_ms":wait_ms,"sha256":FileAccess.get_sha256(path)})
	return true

## Measure actual control rectangles and ancestors that clip content, not the
## hidden guidance source. This is objective layout evidence, not OCR/contrast.
func fits(control: Control) -> bool:
	if not control.is_visible_in_tree() or control.size.x<=0 or control.size.y<=0:
		return false
	var rect := control.get_global_rect()
	if not root.get_visible_rect().grow(1.0).encloses(rect):
		return false
	var at := control.get_parent()
	while at!=null:
		if at is Control and at.clip_contents and not at.get_global_rect().grow(1.0).encloses(rect):
			return false
		at=at.get_parent()
	return true

func card_checks(card: Control) -> void:
	var shown: Dictionary=Novel.capture(card,card.source.text)
	checks.next_card=shown.visible and shown.routes.size()==1 and shown.routes==shown.source_routes and not card.source.is_visible_in_tree() and shown.button.visible and not String(shown.button.text).strip_edges().is_empty()
	checks.next_bounds=fits(card.button) and fits(card)
	checks.next_font=card.button.get_theme_font_size("font_size")>=14
	var count := 0
	for row in card.stack.get_children():
		if row is HFlowContainer:
			for label in row.find_children("*","Label",true,false):
				if label.is_visible_in_tree():
					count+=1
					checks.next_bounds=checks.next_bounds and fits(label)
					checks.next_font=checks.next_font and label.get_theme_font_size("font_size")>=14
	checks.next_bounds=checks.next_bounds and count>0
	checks.next_font=checks.next_font and count>0

func joint_error() -> float:
	var points: Array=eye.sim.get_arm_points(0)
	if points.size()!=4 or eye.native_arm.joints.size()!=4:
		return 1000000.0
	var worst := 0.0
	for i in 4:
		var p: PackedFloat64Array=points[i]
		if p.size()!=3:
			return 1000000.0
		var expected := Vector3(p[1],p[2],-p[0])
		var observed: Vector3=eye.native_arm.joints[i].global_position
		if not expected.is_finite() or not observed.is_finite():
			return 1000000.0
		worst=maxf(worst,expected.distance_to(observed))
	return worst

func run() -> void:
	# Guard before loading or instantiating the native scene. A headless renderer
	# must never create frames or run the actual scenario.
	if DisplayServer.get_name().to_lower()=="headless" or not guarded(OS.get_cmdline_user_args()):
		refuse()
		return
	root.size=resolution
	var packed := load("res://earned_eye/awakening.tscn") as PackedScene
	if packed==null:
		refuse()
		return
	eye=packed.instantiate()
	eye.running=false
	root.add_child(eye)
	await settle()
	if not eye.ready_for_boot:
		refuse()
		return
	emit_receipt({"event":"start","schema":Schema,"display":DisplayServer.get_name(),
		"method":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),
		"vendor":RenderingServer.get_video_adapter_vendor(),"api":RenderingServer.get_video_adapter_api_version(),
		"preset":preset,"width":resolution.x,"height":resolution.y})
	var t: CanvasLayer=eye.terminal
	var recovery: VBoxContainer=t.recovery
	var start_position: PackedFloat64Array=eye.sim.get_position()
	checks.blind_terminal=t.menu.visible and not eye.eye_online and not start_position.is_empty()
	card_checks(t.guidance_card)
	if not await capture("blind"):
		refuse()
		return
	await key(KEY_O)
	checks.optics_restored=eye.eye_online and float(eye.sim.get_power_allocations()[0])>0.0
	if t.menu.visible:
		await key(KEY_TAB)
	var closed: bool=not t.menu.visible
	if not await capture("powered"):
		refuse()
		return
	await key(KEY_TAB)
	checks.terminal_toggle=closed and t.menu.visible
	t.show_module("Power")
	t.refresh()
	await settle()
	# Scroll the actual player panel if necessary so the refused control is in frame.
	if t.module_scroll!=null:
		t.module_scroll.ensure_control_visible(t.forward_button)
	await settle()
	checks.drive_disabled=t.forward_button.disabled and t.reverse_button.disabled
	checks.drive_bounds=fits(t.forward_button) and not String(t.forward_button.text).strip_edges().is_empty()
	if not await capture("power"):
		refuse()
		return
	if t.menu.visible:
		await key(KEY_TAB)
	await key(KEY_W)
	checks.drive_refused=eye.sim.get_position()==start_position and eye.status.text.contains("install the ground drive")
	var original_view: bool=eye.work_view
	var clock: int=eye.sim.get_tick()
	var charge: float=eye.sim.get_stored_energy_j()
	await key(KEY_V)
	var toggled: bool=eye.work_view!=original_view
	await key(KEY_V)
	checks.work_toggle=toggled and eye.work_view==original_view and eye.sim.get_tick()==clock and eye.sim.get_stored_energy_j()==charge
	for i in 12:
		if recovery.selected==0:
			break
		recovery.cycle_local()
	var stored: float=eye.sim.get_storage_used_kg()
	await key(KEY_G)
	var started: bool=recovery.state!="idle" and eye.work_view and recovery.selected==0
	var audit := Visibility.new()
	audit.cache_meshes(eye.wreck_model)
	audit.cache_meshes(eye.crash_site)
	var poses := 0
	var clear := 0
	var held := 0
	var held_clear := 0
	var max_error := 0.0
	var work_captured := false
	for i in 600:
		eye.step(0.25)
		max_error=maxf(max_error,joint_error())
		var tip: Vector3=eye.native_arm.joints[3].global_position
		if eye.camera.is_position_in_frustum(tip):
			poses+=1
			var has_sample: bool=eye.sim.get_held_specimen(0)==recovery.TARGET
			if has_sample:
				held+=1
			if audit.blocking_mesh(eye.camera.global_position,tip).is_empty():
				clear+=1
				if has_sample:
					held_clear+=1
					if not work_captured:
						work_captured=await capture("work")
						if not work_captured:
							refuse()
							return
		if recovery.state in ["complete","blocked"]:
			break
	if not work_captured and not await capture("work"):
		refuse()
		return
	checks.recovery_complete=started and recovery.state=="complete" and eye.sim.get_storage_used_kg()>stored and eye.sim.get_position()==start_position
	checks.geometry=not audit.meshes.is_empty() and audit.coverage_pass(poses,clear,held,held_clear) and max_error<=0.01
	if not await capture("recovered"):
		refuse()
		return
	var failures := 0
	for id in CheckIds:
		var ok: bool=checks.get(id,false)
		emit_receipt({"event":"check","id":id,"ok":ok})
		if not ok:
			failures+=1
	emit_receipt({"event":"geometry","mesh_count":audit.meshes.size(),"poses":poses,"clear":clear,"held":held,"held_clear":held_clear,"max_joint_error_m":max_error})
	emit_receipt({"event":"end","frames":frames,"checks":CheckIds.size(),"failures":failures})
	eye.queue_free()
	quit(0 if failures==0 else 1)
