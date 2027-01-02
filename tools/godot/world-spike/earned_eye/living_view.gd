extends Node
## The living world as the player meets it (docs/LIVING_WORLD_MK1.md): its light in the telescope,
## the way there, the high orbit, the lander's fall and the rover in the bay. Native keeps the
## world, the clock and what has been learned. This shows it, and takes the picture, the keys and
## the pace of time over from the probe for as long as the ship is away.
const Globe := preload("res://earned_eye/living_globe.gd")
const Land := preload("res://earned_eye/living_land.gd")
const Beasts := preload("res://earned_eye/living_beasts.gd")
const Notes := preload("res://earned_eye/living_notes.gd")
const Guide := preload("res://earned_eye/living_guide.gd")
const Over := preload("res://earned_eye/living_over.gd")
const Sounds := preload("res://earned_eye/living_sounds.gd")
const Body := preload("res://earned_eye/living_body.gd")
const DockWorks := preload("res://earned_eye/dock_works.gd")
const VisualQuality := preload("res://earned_eye/visual_quality.gd")
const CHUTE_S := 40.0          # of the fall left when the shell comes off and the ground can be seen
const READ_RATE := 6.0
const WAY_RATE := 120.0
const WAIT_RATE := 60.0
const FAST := 300.0
const DRIVE := {KEY_W:Vector2(1, 0), KEY_S:Vector2(-1, 0), KEY_A:Vector2(0, 1), KEY_D:Vector2(0, -1)}
const LOOK := {KEY_LEFT:Vector2(1, 0), KEY_RIGHT:Vector2(-1, 0), KEY_UP:Vector2(0, 1), KEY_DOWN:Vector2(0, -1)}
const RISE := {KEY_R:1.0, KEY_SPACE:1.0, KEY_F:-1.0}

var host: Node
var view: SubViewport
var camera: Camera3D
var lamp: SpotLight3D
var globe: Node3D
var land: Node3D
var beasts: Node3D
var over: Control
var notes: CanvasLayer
var guide: RefCounted = Guide.new(self)
var body := Body.new(self)       # the animal the player is in, if any
var sounds: Node
var warm := false               # the shutters of the rover's heat source are open
var shake := 0.0
var knocks := -1                # how often the rover was hit so far; -1: just loaded
var body_known: Array = []      # what could be built when last looked
var info: Dictionary = {}       # get_living_world
var sky: Dictionary = {}
var all := PackedFloat32Array() # get_world_beasts, while on the ground
var held: Dictionary = {}
var gaze := Vector2.ZERO        # what the player turned the eye by, against the rover's nose
var dragging := false
var in_orbit := false           # the ship's eye, while the rover stands below
var zoomed := false
var riding := false             # up under the balloon
var fast := false
var rate := 1.0
var ceiling := FAST
var fast_s := 0.0
var bare := false               # photo mode: nothing over the picture, and time stands still
var asked_home := 0.0
var said := ""
var known: Array = []           # headings and texts already on the page; the rest is news
var fresh := true               # just loaded: what is known is no news
var open_before: Array = []     # what could be watched when time was let go
var blink := 0.0                # seconds of black left between two eyes
var showing := false            # the picture is ours
var fov := 62.0
var bob := 0.0
var passed := 0.0               # seconds since the last picture

func mount(eye: Node) -> void:
	name = "LivingView"
	_screen(eye, "LivingWorldFeed", Over.new())
	sounds = Sounds.new()
	add_child(sounds)
	notes = Notes.new()
	host.add_child(notes)
	notes.mount(host)

## The picture, its eye and lamp, and what is laid over it.
func _screen(eye: Node, title: String, cover: Control) -> void:
	host = eye
	view = SubViewport.new()
	view.name = title
	view.own_world_3d = true
	view.size = Vector2i(640, 360)
	view.use_debanding = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	camera = Camera3D.new()
	camera.current = true
	view.add_child(camera)
	lamp = SpotLight3D.new()
	lamp.spot_range = 46.0
	lamp.spot_angle = 34.0
	lamp.light_energy = 0.0
	lamp.light_color = Color(1.0, 0.95, 0.86)
	lamp.shadow_enabled = true
	lamp.position = Vector3(0.25, -0.35, 0.0)
	camera.add_child(lamp)
	over = cover
	var layer: Node = host.image.get_parent()
	layer.add_child(over)
	layer.move_child(over, host.image.get_index() + 1)
	over.mount(self)

func able() -> bool:
	return host.sim != null and host.sim.has_method("get_living_world") and host.ready_for_boot

## A save was loaded: forget everything that belonged to the game before.
func reset() -> void:
	let_go()
	fast = false
	rate = 1.0
	in_orbit = false
	zoomed = false
	riding = false
	bare = false
	warm = false
	shake = 0.0
	knocks = -1
	body.enter()
	body.lost = 0
	fresh = true
	known.clear()
	gaze = Vector2.ZERO
	said = ""
	if notes != null:
		notes.hide()
	_drop(globe)
	_drop(land)
	globe = null
	land = null
	beasts = null
	info = {}

func _drop(node: Node) -> void:
	if node != null:
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		node.queue_free()

func _exit_tree() -> void:
	for node in [globe, land]:
		if is_instance_valid(node) and node.get_parent() == null:
			node.free()

func let_go() -> void:
	held.clear()
	dragging = false

func read_native() -> void:
	info = host.sim.get_living_world() if able() else {}

## The ship is on its way, or there, or its eye is held on that light.
func busy() -> bool:
	return not info.is_empty() and (not info["home"] or info["reading_light"])

func reading() -> bool:
	return busy() and info["home"]

func under_way() -> bool:
	return busy() and String(info["stage"]) in ["out", "back"]

func falling() -> bool:
	return busy() and String(info["lander"]) == "falling"

func loud() -> bool:
	return host.interface_cues != null and host.interface_cues.enabled

func in_body() -> bool:
	return on_ground() and info.has("body")

func on_ground() -> bool:
	return busy() and info["there"] and info["landed"] and not in_orbit

## Can the bay be seen: from the rover, or from under the chute.
func over_land() -> bool:
	return on_ground() or falling() and float(info["fall_s"]) <= CHUTE_S

func called() -> String:
	return Notes.called(info)

# --- time ---

func top_rate() -> float:
	if reading():
		return READ_RATE
	if fast:
		return minf(ceiling, 30.0 + 60.0*fast_s)
	if under_way():
		return WAY_RATE
	if falling():
		return 1.6 if float(info["fall_s"]) > CHUTE_S + 1.0 else 1.0
	return WAIT_RATE if String(info["lander"]) == "waiting" else 1.0

## One screen frame, in place of the probe's own.
func step(delta: float) -> bool:
	passed = delta
	if not bare:
		asked_home = maxf(0.0, asked_home - delta)
		blink = maxf(0.0, blink - delta)
	_look_round(delta)
	_tell_native()
	if bare or notes.visible:
		return true
	fast_s = fast_s + delta if fast else 0.0
	rate = move_toward(rate, top_rate(), delta*maxf(60.0, top_rate()))
	if falling():
		rate = minf(rate, 1.6)
	var most := minf(delta, 0.1)*rate if rate > 2.0 else minf(delta, 0.25)*rate
	if under_way():
		most = minf(most, float(info["left_s"]) + 0.02)
	var began := Time.get_ticks_usec()
	var before := String(info["stage"]) + String(info["lander"])
	var was_waiting := String(info["lander"]) == "waiting"
	var ok: bool = host.sim.advance_ticks(int(round(most*1.0e6)))
	if rate > 30.0:
		_pace((Time.get_ticks_usec() - began)/1.0e6, delta)
	var was := String(info["stage"])
	read_native()
	if String(info["stage"]) + String(info["lander"]) != before:
		said = ""
	if fast and under_way() == false and was in ["out", "back"] or fast and was_waiting and falling():
		stop_fast("")
	elif fast and watching():
		var new_ones: Array = guide.open_now().filter(func(one): return not one in open_before)
		if not new_ones.is_empty():
			stop_fast(guide.event(new_ones[0]))
	return ok

func _pace(cost_s: float, frame_s: float) -> void:
	if cost_s > 0.5*frame_s:
		ceiling = maxf(60.0, ceiling*0.9)
	elif cost_s < 0.35*frame_s:
		ceiling = minf(FAST, ceiling*1.02)

## Where time that was let go stops by itself when something happens.
func watching() -> bool:
	return on_ground()

func let_time_go() -> void:
	if falling() or reading():
		return
	if in_body():
		said = "Not while you are in this body. Press X to go back to the rover first."
		return
	let_go()
	fast = true
	open_before = guide.open_now()
	said = ""

func stop_fast(why: String) -> void:
	fast = false
	rate = 1.0
	said = why

# --- the player ---

func _look_round(delta: float) -> void:
	var ask := Vector2.ZERO
	for code in held:
		ask += LOOK.get(code, Vector2.ZERO)
	gaze += ask*delta*(0.5 if zoomed else 1.4)
	# Driving on, the eye comes back to the way ahead.
	if on_ground() and not dragging and ask == Vector2.ZERO and held.has(KEY_W):
		gaze.x = lerpf(gaze.x, 0.0, 1.0 - exp(-delta*0.9))
	gaze.y = clampf(gaze.y, -1.2, 1.3)
	gaze.x = wrapf(gaze.x, -PI, PI)

func _tell_native() -> void:
	var go := Vector2.ZERO
	if on_ground() and not fast and not host.terminal.menu.visible and not notes.visible and host.eye_online:
		for code in held:
			go += DRIVE.get(code, Vector2.ZERO)
	var rise := 0.0
	for code in held:
		rise += RISE.get(code, 0.0)
	var ground := on_ground()
	host.sim.set_world_eye({"on_ground":ground, "watching":ground and not fast and host.eye_online, "creep":held.has(KEY_SHIFT), "balloon":riding,
		"forward":clampf(go.x, -1.0, 1.0), "turn":clampf(go.y, -1.0, 1.0), "yaw":float(info.get("rover_yaw", 0.0)) + gaze.x, "tip":gaze.y, "zoom":3.0 if zoomed else 1.0,
		"rise":clampf(rise, -1.0, 1.0), "warm":warm, "hum":held.has(KEY_U) and not in_body()})

## True when the key was meant for this. Every key is, apart from the ones for the game itself.
func key(code: int, pressed: bool) -> bool:
	if notes.visible:
		return true
	if code in DRIVE or code in LOOK or code == KEY_SHIFT or code in RISE and in_body() or code == KEY_U and on_ground() and not in_body() and not bare:
		if pressed and fast:
			stop_fast("Back to normal time.")
		if pressed:
			held[code] = true
			said = ""
		else:
			held.erase(code)
		return true
	if code in [KEY_M, KEY_O, KEY_F11]:
		return false
	if not pressed:
		return true
	if bare:
		if code in [KEY_ENTER, KEY_KP_ENTER]:
			save_picture()
		elif code in [KEY_P, KEY_ESCAPE]:
			bare = false
		elif code == KEY_Z:
			zoomed = not zoomed
		return true
	if code == KEY_ESCAPE:
		return false
	if fast:
		stop_fast("Back to normal time.")
		return true
	if reading():
		if code in [KEY_J, KEY_BACKSPACE, KEY_E]:
			host.sim.read_world_light(false)
			read_native()
			host.last_command = "You look away. What you have of its light is kept."
		return true
	said = ""
	if in_body() and _body_key(code):
		return true
	match code:
		KEY_T:
			let_time_go()
		KEY_P:
			let_go()
			bare = true
		KEY_N:
			if int(info["crossings"]) > 0:
				let_go()
				notes.open()
		KEY_G:
			_lander_key()
		KEY_H:
			_home_key()
		KEY_V:
			if info["landed"] and info["there"]:
				in_orbit = not in_orbit
				let_go()
				gaze = Vector2.ZERO
				riding = false
				blink = 0.5
		KEY_Z:
			zoomed = not zoomed and (on_ground() or over_land())
		KEY_L:
			if on_ground():
				host.sim.light_world_lamp(not info["lamp"])
		KEY_B:
			if on_ground() and info["balloon"]:
				riding = not riding
		KEY_K:
			if on_ground():
				warm = not warm
				said = "The shutters of your heat source are open. It glows, and warms what sits near it." if warm else "The heat source is shut."
		KEY_X:
			if on_ground():
				let_go()
				notes.open()
		KEY_C:
			gaze = Vector2.ZERO
	return true

## What a key does while the player is one of them. False: it does what it always does.
func _body_key(code: int) -> bool:
	match code:
		KEY_U:
			if host.sim.say_as_body():
				if loud():
					sounds.call_of(body.kind(), true)
		KEY_V:
			body.inside = not body.inside
			body.fresh = true
			blink = 0.35
			gaze = Vector2.ZERO
		KEY_X:
			be(-1)
		KEY_L, KEY_B, KEY_K:
			pass
		_:
			return false
	return true

## Into a body made like one of them, or back to the rover.
func be(which: int) -> bool:
	if not host.sim.be_world_body(which):
		return false
	let_go()
	riding = false
	zoomed = false
	in_orbit = false
	gaze = Vector2.ZERO
	blink = 0.5
	body.enter()
	read_native()
	said = "Back in the rover. The body is brought out again whenever you want it." if which < 0 else ""
	return true

func _lander_key() -> void:
	if not info["there"] or info["landed"] or falling():
		return
	if String(info["lander"]) == "aboard":
		if host.sim.drop_world_lander(true):
			read_native()
			said = "The lander lets go at the next sunrise over the bay."
	elif host.sim.drop_world_lander(false):
		read_native()
		said = "The lander stays on board."

func _home_key() -> void:
	if not info["there"] or falling():
		return
	if asked_home <= 0.0:
		asked_home = 6.0
		said = "It is an hour of flight home, and the gas for it is on board. Press H again to go."+(" The rover stays, and waits for you." if info["landed"] else "")
		return
	asked_home = 0.0
	if host.sim.cross_to_world():
		in_orbit = false
		riding = false
		zoomed = false
		let_go()
		gaze = Vector2.ZERO
		read_native()

## Holding the button turns the eye.
func mouse(event: InputEvent, began_here: bool) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed and began_here
		elif began_here and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and over_land():
			zoomed = event.button_index == MOUSE_BUTTON_WHEEL_UP
	elif event is InputEventMouseMotion and dragging:
		var turn := 0.0013 if zoomed else 0.0040
		gaze += Vector2(event.relative.x, event.relative.y)*turn

func save_picture() -> void:
	DirAccess.make_dir_recursive_absolute(host.PhotoMode.FOLDER)
	var path: String = "%s/living-world-%d.png" % [host.PhotoMode.FOLDER, int(Time.get_unix_time_from_system())]
	var picture := view.get_texture().get_image()
	over.toast("Saved: " + ProjectSettings.globalize_path(path) if picture != null and picture.save_png(path) == OK else "The picture could not be saved.")

# --- the picture ---

## Called at the end of every refresh. True while the picture, the words and the keys are ours.
func sync() -> bool:
	var delta := passed
	passed = 0.0
	read_native()
	var mine: bool = busy() and host.eye_online
	if mine != showing:
		showing = mine
		blink = 0.35
		host.image.texture = view.get_texture() if mine else host.feed.get_texture()
		if mine:
			host.image.material.set_shader_parameter("coarse", 0.0)
			host.image.material.set_shader_parameter("hurt", 0.0)
		if not mine:
			let_go()
	host.image.material.set_shader_parameter("grade", 0.0 if mine else 1.0)
	over.visible = mine
	_sounds(mine)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if mine else SubViewport.UPDATE_DISABLED
	if not busy():
		if info.get("home", false) and (land != null or globe != null):
			reset()
			read_native()
		return false
	_read_sky()
	_news()
	if not mine:
		return true
	host.feed.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var paint: ShaderMaterial = host.image.material
	paint.set_shader_parameter("band_mask", Vector3.ONE)
	paint.set_shader_parameter("saturation", 1.0)
	paint.set_shader_parameter("exposure", 1.0)
	paint.set_shader_parameter("night", 0.0)
	paint.set_shader_parameter("shafts", 0.0)   # those belong to the crash world's sun
	_fit()
	_scene(delta)
	over.present(delta)
	return true

func _read_sky() -> void:
	sky = host.sim.get_world_sky()

func _sounds(mine: bool) -> void:
	sounds.present(mine and on_ground() and loud() and not bare, info, held.has(KEY_U) and not in_body())

func _fit() -> void:
	var want := Vector2i(host.image.size) if host.image.size.x >= 64.0 else Vector2i(1280, 720)
	if view.size != want:
		view.size = want
	view.scaling_3d_scale = 0.77 if host.graphics_preset == "low" else 1.0
	var smooth_edges: bool = VisualQuality.PRESETS.get(host.graphics_preset, VisualQuality.PRESETS["medium"])["smooth"]
	# Grass and rain leave trails behind temporal smoothing, so edges are smoothed in space.
	view.msaa_3d = Viewport.MSAA_4X if smooth_edges else Viewport.MSAA_DISABLED
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if not smooth_edges else Viewport.SCREEN_SPACE_AA_DISABLED

func _put(node: Node3D, on: bool) -> void:
	if node == null or (node.get_parent() != null) == on:
		return
	if on:
		view.add_child(node)
	else:
		view.remove_child(node)

func _scene(delta: float) -> void:
	# The bay is made a piece at a time on the way there, or all at once when the rover is already down.
	if land == null and not reading() and String(info["stage"]) != "back":
		land = Land.new()
		land.mount(host.sim, host.graphics_preset)
	if land != null:
		land.sim = host.sim
		land.build_some(26.0 if over_land() else 5.0)
	var ground: bool = over_land() and land != null and land.jobs.is_empty()
	if globe == null and not ground:
		globe = Globe.new()
		globe.mount(host.sim, host.graphics_preset)
	# Two skies in one world would fight, so only one of them is ever in it.
	if ground:
		_put(globe, false)
		_put(land, true)
		_ground(delta)
	else:
		_put(land, false)
		_put(globe, true)
		_space()

func _space() -> void:
	globe.sim = host.sim
	var left := 0.0
	if reading():
		left = 1.0
	elif under_way():
		var share := float(info["left_s"])/float(info["way_s"])
		left = share if String(info["stage"]) == "out" else 1.0 - share
	var fall := clampf(1.0 - (float(info["fall_s"]) - CHUTE_S)/(float(info["fall_all_s"]) - CHUTE_S), 0.0, 1.0) if falling() else 0.0
	var turned: bool = String(info["lander"]) in ["none", "aboard"] and info["there"]
	globe.present(sky, camera, left, maxf(fall, 0.001) if falling() else 0.0, gaze if turned or in_orbit or under_way() else gaze*0.4)
	camera.fov = 5.0 if reading() else 40.0
	lamp.light_energy = 0.0

func _ground(delta: float) -> void:
	camera.near = 0.08
	camera.far = 30000.0
	var up := 0.0
	var toward: Vector3 = sky["sun"]
	if falling():
		var high := float(info["fall_m"])
		land.lander.position.y = _floor(Vector2.ZERO) - 0.03 + high
		var swing := clampf(high/300.0, 0.0, 1.0)*0.10
		var t := float(info["fall_s"])
		camera.basis = Basis.from_euler(Vector3(lerpf(-0.42, -0.10, smoothstep(24.0, 3.0, t)) + gaze.y + swing*sin(t*1.1), lerpf(PI*0.52, PI, smoothstep(26.0, 5.0, t)) + gaze.x + swing*0.6*sin(t*0.7), swing*sin(t*0.83)))
		# Out past the edge of its deck.
		var out := -camera.basis.z*Vector3(1, 0, 1)
		camera.position = Vector3(0.0, land.lander.position.y + 1.75, 0.0) + out.normalized()*1.35
		fov = 68.0
	elif in_body():
		land.lander.position.y = _floor(Vector2.ZERO) - 0.03
		body.camera(camera, gaze, zoomed, delta)
		fov = lerpf(fov, 74.0 if body.inside else 66.0, 1.0 - exp(-delta*6.0))
	else:
		land.lander.position.y = _floor(Vector2.ZERO) - 0.03
		var at: Vector3 = info["rover"]
		var yaw := float(info["rover_yaw"])
		up = float(info["up_m"])
		# It leans with the ground under its four wheels.
		var ahead := Vector2(cos(yaw), -sin(yaw))
		var side := Vector2(-ahead.y, ahead.x)
		var here := Vector2(at.x, at.z)
		var h: PackedFloat32Array = host.sim.get_world_ground(PackedVector2Array([here + ahead*0.8, here - ahead*0.8, here + side*0.6, here - side*0.6]))
		var pitch := atan2(h[0] - h[1], 1.6)
		var roll := atan2(h[2] - h[3], 1.2)
		if up > 0.5:
			pitch = 0.02*sin(float(sky["t_s"])*0.6)
			roll = 0.03*sin(float(sky["t_s"])*0.43)
		bob += float(info["rover_mps"])*delta
		camera.position = Vector3(at.x, at.y + float(sky["eye_m"]) + up + 0.012*sin(bob*5.0), at.z)
		var lean := Basis(Vector3(ahead.x, 0, ahead.y), roll)*Basis(Vector3(side.x, 0, side.y), pitch)
		camera.basis = lean*Basis.from_euler(Vector3(gaze.y, yaw - PI*0.5 + gaze.x, 0.0))
		fov = lerpf(fov, 22.0 if zoomed else 64.0, 1.0 - exp(-delta*9.0))
	if shake > 0.0:
		shake = maxf(0.0, shake - delta)
		camera.basis = camera.basis*Basis.from_euler(Vector3(sin(shake*61.0), sin(shake*47.0), sin(shake*53.0))*0.05*shake)
	camera.fov = fov
	var rover: Vector3 = info["rover"]
	land.present(sky, camera.position, rover if on_ground() else Vector3(0, -500, 0))
	var dark := 1.0 - smoothstep(-0.10, 0.10, toward.y)
	lamp.light_energy = lerpf(4.0, 9.0, dark) if info["lamp"] and on_ground() and not in_body() else 0.0
	land.tune(info, warm, in_body(), camera.position.y < 0.0 and _floor(Vector2(camera.position.x, camera.position.z)) < 0.0, camera.position)
	if beasts == null:
		beasts = Beasts.new()
		beasts.mount(land)
		land.add_child(beasts)
	all = host.sim.get_world_beasts()
	if in_body():
		all.append_array(body.numbers())
	beasts.present(all, minf(delta, 0.1)*rate, toward)
	if in_body():
		beasts.lean(body.turned_to())

func _floor(at: Vector2) -> float:
	return host.sim.get_world_ground(PackedVector2Array([at]))[0]

## What was learned since the last look goes on a card, once.
func _news() -> void:
	if knocks >= 0 and int(info["knocks"]) > knocks:
		shake = 0.9
		if loud():
			sounds.call_of("table", false)
		said = Notes.HITS.get(String(info["knock"]), "Something hit you.") if not in_body() else "It struck you. Your body is at %.0f%%." % (100.0*float(info["body"]["whole"]))
	knocks = int(info["knocks"])
	var gone: String = body.news(info)
	if gone != "":
		shake = 0.0
		blink = 0.5
		said = gone
	var can: Array = Notes.buildable(info)
	if not fresh:
		for one in can:
			if not one in body_known:
				over.card("An idea", Notes.IDEAS[one][2] if one in Notes.IDEAS else "You know the %s well enough to build a body like theirs, and to go among them in it." % Notes.MANY[one.trim_prefix("body/")], "Press N and have it built.")
	body_known = can
	var page := Notes.entries(info)
	if fresh:
		fresh = false
	elif page.size() > known.size():
		for one in page:
			if not one in known:
				over.card(one[0], one[1], one[2])
	known = page

# --- words ---

const POINTS := ["E", "NE", "N", "NW", "W", "SW", "S", "SE"]
func heading() -> String:
	return POINTS[int(round(fposmod(float(info["rover_yaw"]) + gaze.x, TAU)/(TAU/8.0))) % 8]

func date() -> String:
	var day := int(floorf(float(sky["year"])*24.0))
	return "DAY %d OF %s" % [day % 6 + 1, String(Notes.SEASONS[int(sky["season"])][0]).to_upper()]

func phase() -> String:
	var parts := []
	if reading():
		parts = ["TELESCOPE", "THE BLUE LIGHT"]
	elif under_way():
		parts = ["ON THE WAY " + ("TO " + called().to_upper() if String(info["stage"]) == "out" else "HOME"), "%s LEFT" % DockWorks.span(float(info["left_s"])).to_upper()]
	elif falling():
		parts = ["LANDER", "%.1f KM UP" % (float(info["fall_m"])/1000.0) if float(info["fall_m"]) > 1000.0 else "%.0f M UP" % float(info["fall_m"])]
	elif in_body():
		parts = body.phase()
	elif on_ground():
		parts = ["ROVER", date(), "%.0f °C" % float(sky["air_c"]), "LOOKING " + heading()]
	else:
		parts = ["HIGH ORBIT", date() + " AT THE BAY"]
	if on_ground() and not in_body() and float(info["wear"]) > 0.01:
		parts.append("WHEELS %.0f%%" % (100.0*(1.0 - 0.6*float(info["wear"]))))
	if rate > 1.7:
		parts.append("TIME × %.0f" % rate)
	return " // ".join(parts)

func prompt() -> String:
	if bare:
		return ""
	if not said.is_empty():
		return said
	var line: String = guide.line()
	return line if line != "" else String(guide.next()[0])

## The amber line over it: what to do.
func next_line() -> String:
	if bare or fast:
		return ""
	var step := String(guide.next()[1])
	return "NEXT: " + step.left(1).to_upper() + step.substr(1) + "."

func key_list() -> Array:
	if fast:
		return [["Any key", "stop"]]
	if reading():
		return [["J", "look away"], ["Tab", "onboard computer"]]
	if in_body():
		return body.keys()
	var keys := []
	if on_ground():
		keys = [["W S", "drive"], ["A D", "turn"], ["Shift", "creep"], ["Arrows", "look"], ["Z", "closer"], ["T", "let time pass"], ["L", "lamp off" if info["lamp"] else "lamp"], ["K", "shut the heater" if warm else "heater"], ["U", "hum"]]
		if info["balloon"]:
			keys.append(["B", "come down" if riding else "balloon"])
		if Notes.ready_bodies(info).size() > 0:
			keys.append(["X", "another body"])
		keys.append(["V", "ship's eye"])
	elif falling():
		return [["Arrows", "look"], ["P", "photo mode"], ["Tab", "onboard computer"]]
	else:
		if info["there"] and not info["landed"]:
			keys.append(["G", "send the lander" if String(info["lander"]) == "aboard" else "hold the lander back"])
		if info["there"] and info["landed"]:
			keys.append(["V", "rover's eye"])
		keys.append_array([["Arrows", "look"], ["T", "let time pass"]])
	if int(info["crossings"]) > 0:
		keys.append(["N", "field notes"])
	if info["there"]:
		keys.append(["H", "fly home"])
	keys.append_array([["P", "photo mode"], ["Tab", "onboard computer"], ["F6", "report a problem"], ["Esc", "menu"]])
	return keys
