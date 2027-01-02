extends "res://earned_eye/living_view.gd"
## Between the stars, and beside another sun (docs/OTHER_STARS_MK1.md): the ship asleep on its sail
## while the years go by, and then the new sun with a stone of ice and iron to live from. The worlds
## there are met through new_world_view.gd, as those at home are.
const Scene := preload("res://earned_eye/star_scene.gd")
const StarGuide := preload("res://earned_eye/star_guide.gd")
const StarOver := preload("res://earned_eye/star_over.gd")
const WorldNotes := preload("res://earned_eye/new_world_notes.gd")

var around: Dictionary = {}    # get_new_worlds
var worlds: Array = []
var scene: Node3D
var slept := false

func mount(eye: Node) -> void:
	name = "StarView"
	guide = StarGuide.new(self)
	_screen(eye, "StarFeed", StarOver.new())
	notes = WorldNotes.new()       # only so that what asks whether notes are open has an answer
	host.add_child(notes)
	notes.mount(host)

func able() -> bool:
	return host.sim != null and host.sim.has_method("get_stars") and host.ready_for_boot

func reset() -> void:
	super()
	slept = false
	showing = false
	_drop(scene)
	scene = null
	worlds = []
	around = {}

func read_native() -> void:
	info = host.sim.get_stars() if able() else {}
	if not info.get("open", false) or info["home"] or not (info["asleep"] or info["near_sun"]):
		info = {}
		return
	# In the words the view of the living world knows.
	info.merge({"stage":"out" if info["asleep"] else "there", "lander":"none", "there":not info["asleep"], "landed":false, "crossings":0, "reading_light":false, "dips_here":0})
	worlds = []
	if not info["asleep"]:
		around = host.sim.get_new_worlds()
		for i in range(int(around["found"])):
			worlds.append(host.sim.get_new_world(i))

func busy() -> bool:
	return not info.is_empty()

func on_ground() -> bool:
	return false

func share() -> float:
	return clampf(1.0 - float(info["left_s"])/maxf(1.0, float(info["all_s"])), 0.0, 1.0)

func year() -> int:
	return int(floorf(share()*float(info["trip_years"])))

static func name_of(sun: Dictionary) -> String:
	return String(sun["name"]) if String(sun["name"]) != "" else String(sun["call"])

func called() -> String:
	return name_of(info["onward"] if info["asleep"] else info["here"])

func arrival_line() -> String:
	return "Nobody has ever been here." if int(info["here"]["visits"]) < 2 else "You have been here before."

func _tell_native() -> void:
	pass

func step(delta: float) -> bool:
	passed = delta
	if not bare:
		blink = maxf(0.0, blink - delta)
	_look_round(delta)
	if bare:
		return true
	fast_s = fast_s + delta if fast else 0.0
	rate = move_toward(rate, top_rate(), delta*maxf(60.0, top_rate()))
	var most := minf(delta, 0.1 if rate > 2.0 else 0.25)*rate
	var slept_on := under_way()
	if slept_on:
		most = minf(most, float(info["left_s"]) + 0.02)
	var began := Time.get_ticks_usec()
	var ok: bool = host.sim.advance_ticks(int(round(most*1.0e6)))
	if rate > 30.0:
		_pace((Time.get_ticks_usec() - began)/1.0e6, delta)
	read_native()
	if slept_on and not under_way():
		stop_fast("")
		if not busy():
			host.last_command = "You are home. %d years have gone by." % int(round(float(host.sim.get_stars()["years"])))
	elif fast and not under_way() and open_before.is_empty() and not guide.open_now().is_empty():
		stop_fast(guide.event("ready"))
	return ok

func key(code: int, pressed: bool) -> bool:
	if code in DRIVE:
		return true
	if code in LOOK or code in [KEY_M, KEY_O, KEY_F11, KEY_ESCAPE, KEY_T, KEY_P] or bare or fast or not pressed:
		return super(code, pressed)
	said = ""
	match code:
		KEY_J:
			if not under_way():
				let_go()
				host.new_world_desk.open()
		KEY_K:
			if not under_way():
				let_go()
				host.star_desk.open()
		KEY_C:
			gaze = Vector2.ZERO
	return true

func mouse(event: InputEvent, began_here: bool) -> void:
	super(event, began_here)

func save_picture() -> void:
	DirAccess.make_dir_recursive_absolute(host.PhotoMode.FOLDER)
	var path: String = "%s/other-sun-%d.png" % [host.PhotoMode.FOLDER, int(Time.get_unix_time_from_system())]
	var picture := view.get_texture().get_image()
	over.toast("Saved: " + ProjectSettings.globalize_path(path) if picture != null and picture.save_png(path) == OK else "The picture could not be saved.")

# --- the picture ---

## Another view has the picture: this one rests, and does not take it back by itself.
func rest() -> void:
	if showing:
		showing = false
		over.visible = false
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		let_go()

func sync() -> bool:
	var was := busy()
	var mine := super()
	if was and not busy():
		_drop(scene)
		scene = null
		slept = false
	return mine

func _sounds(_mine: bool) -> void:
	pass

func _read_sky() -> void:
	sky = {"t_s":float(host.sim.get_tick())*1.0e-6}

func _news() -> void:
	if slept and not under_way():
		blink = 0.5
		over.arrive()
	slept = under_way()

func _scene(_delta: float) -> void:
	if scene == null:
		scene = Scene.new()
		scene.mount(host.graphics_preset)
		view.add_child(scene)
	lamp.light_energy = 0.0
	var asleep := under_way()
	scene.present(share() if asleep else -1.0, info["from"] if asleep else info["here"], info["onward"] if asleep else info["here"], camera, gaze, float(sky["t_s"]))

# --- words ---

func phase() -> String:
	var parts := []
	if under_way():
		parts = ["ASLEEP", "TO " + called().to_upper(), "%.1f LIGHT YEARS" % float(info["trip_ly"]), "%s LEFT ON YOUR CLOCK" % DockWorks.span(float(info["left_s"])).to_upper()]
	else:
		parts = ["BESIDE " + called().to_upper(), "%.0f KG OF GAS" % float(around["gas_kg"]), "%.0f KG OF IRON" % float(around["own_iron_kg"])]
	if rate > 1.7:
		parts.append("TIME × %.0f" % rate)
	return " // ".join(parts)

func key_list() -> Array:
	if fast:
		return [["Any key", "stop"]]
	var keys := [["Arrows", "look"], ["T", "let time pass"]]
	if not under_way():
		keys = [["J", "worlds of this sun"], ["K", "other stars"]] + keys
	keys.append_array([["P", "photo mode"], ["Tab", "onboard computer"], ["F6", "report a problem"], ["Esc", "menu"]])
	return keys
