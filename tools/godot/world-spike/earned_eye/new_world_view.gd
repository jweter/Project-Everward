extends "res://earned_eye/living_view.gd"
## A world made by rules as the player meets it (docs/NEW_WORLDS_MK1.md): the way there, the orbit
## with its three places, the lander's fall, and the rover on ground nobody has seen. It works like
## the view of the living world and shares its eye, its keys and its pace of time.
const NewGlobe := preload("res://earned_eye/new_world_globe.gd")
const NewLand := preload("res://earned_eye/new_world_land.gd")
const NewNotes := preload("res://earned_eye/new_world_notes.gd")
const NewGuide := preload("res://earned_eye/new_world_guide.gd")
const NewOver := preload("res://earned_eye/new_world_over.gd")
const NewGrow := preload("res://earned_eye/new_growth_guide.gd")
const NewTide := preload("res://earned_eye/new_sea_guide.gd")
const Colony := preload("res://earned_eye/lost_colony_words.gd")
const Kin := preload("res://earned_eye/other_people_words.gd")
const NewWarm := preload("res://earned_eye/new_warm_guide.gd")
const Flight := preload("res://earned_eye/new_world_flight.gd")
const PICK := {KEY_1:0, KEY_2:1, KEY_3:2, KEY_KP_1:0, KEY_KP_2:1, KEY_KP_3:2, KEY_4:3, KEY_5:4, KEY_KP_4:3, KEY_KP_5:4}   # a place from above, a seed on the ground

var world: Dictionary = {}             # get_new_world of the one it is about
var sights := PackedFloat32Array()     # get_new_sights, seven numbers each
var where := ""                        # the world and place the ground was made for
var page := 0                          # notes at this place when last looked
var page_of := ""
var grow := NewGrow.new(self)          # words for what the player sows (docs/GROWING_MK1.md)
var tide := NewTide.new(self)          # and for what goes into the water (docs/SEAS_MK1.md)
var heat := NewWarm.new(self)          # and for mills on a cold world (docs/WARMING_MK1.md)
var flight := Flight.new(self)         # your own ships, out of the halls of the great ship (docs/GREAT_SHIPS_MK1.md)
var _sea := PackedByteArray()
var _sea_of := ""
var swarm: Dictionary = {}             # get_swarm (docs/SWARM_MK1.md)
var ring := 45.0                       # how far the ring leans that the player has in mind
var ring_fresh := true                 # nobody has leaned it since the save was loaded, or since the ship came
var seen: Dictionary = {}              # world -> which of its places were wholly seen from above
var grew := Vector2(0.0, 0.0)          # of the map: its share, and the swarm's age when it last grew
var _field := PackedByteArray()        # get_growth_map, for the minute and place in _field_of
var _field_of := ""

func mount(eye: Node) -> void:
	name = "NewWorldView"
	guide = NewGuide.new(self)
	_screen(eye, "NewWorldFeed", NewOver.new())
	notes = NewNotes.new()
	host.add_child(notes)
	notes.mount(host)

func able() -> bool:
	return host.sim != null and host.sim.has_method("get_new_worlds") and host.ready_for_boot

func let_go() -> void:
	super()
	if flight != null:
		flight.let_go()

func reset() -> void:
	super()
	flight.reset()
	where = ""
	page_of = ""
	world = {}
	swarm = {}
	seen.clear()
	ring_fresh = true
	grew = Vector2.ZERO
	# Another save can hold another field at the very same minute.
	_field_of = ""
	_field = PackedByteArray()
	_sea_of = ""
	_sea = PackedByteArray()
	if grow != null:
		grow.told = []
		tide.told = []

func read_native() -> void:
	info = host.sim.get_new_worlds() if able() else {}
	if busy():
		world = host.sim.get_new_world(int(info["at"]))
		world["sun"] = info["sun"]
		if info["down"]:
			info["growth"] = host.sim.get_growth_here()
			info["seas"] = host.sim.get_sea_here()
			info["mills_here"] = host.sim.get_mills() if host.sim.has_method("get_mills") else {}
	_read_swarm()
	flight.read()

## Is the player's eye in the diver, under water?
func diving() -> bool:
	return on_ground() and info.get("diving", false)

## Where the player is down there, and which way the nose points.
func standing() -> Vector3:
	return info["diver"] if diving() else info["rover"]

func facing() -> float:
	return float(info["diver_yaw"] if diving() else info["rover_yaw"])

func sea_field() -> PackedByteArray:
	var g: Dictionary = info.get("seas", {})
	if g.is_empty() or not g["can"]:
		return PackedByteArray()
	var now := "%d/%d/%d/%d" % [int(info["at"]), int(info["site"]), int(g["step"]), int(g["packs"])]
	if now != _sea_of:
		_sea_of = now
		_sea = host.sim.get_sea_map()
	return _sea

func sow_sea(k: int) -> void:
	var g: Dictionary = info["seas"]
	if not host.sim.sow_sea(k):
		said = String(g["why"][k]) + "."
		return
	var much := float(g["have"][0])
	read_native()
	over.sea_bar.flash[k] = 1.0
	if land != null and land.brine != null:
		land.brine.refresh()
	said = ["A rusty cloud drifts away in all directions." if much <= 0.5 else "That is a lot of iron for one place. If everything grows at once, it will rot.", "A breath of green, and it is gone. Give it a few minutes.", "The kelp holds on to the floor.", "A small grey crust sits on the stone.", "They hang still for a moment. Then they are off."][k]

func build_mill() -> void:
	if heat.here().is_empty():
		said = "Mills are for cold worlds with iron in their dust."
		return
	if not host.sim.build_mill():
		said = String(heat.here()["why"]) + "."
		return
	let_go()
	read_native()
	said = "It unfolds, coughs, and a thin red thread climbs into the sky."

func dive() -> void:
	if not host.sim.dive(not diving()):
		said = "There is no sea here to dive in."
		return
	let_go()
	gaze = Vector2.ZERO
	zoomed = false
	blink = 0.5
	read_native()

func _read_swarm() -> void:
	swarm = host.sim.get_swarm() if busy() and info["there"] and host.sim.has_method("get_swarm") else {}
	if swarm.is_empty() or swarm["stage"] == "dock":
		swarm = {}
		ring_fresh = true
		return
	if ring_fresh:
		ring = float(swarm["tilt_deg"]) if swarm["stage"] != "aboard" else clampf(45.0, 0.0, maxf(0.0, floorf(float(swarm["reach_deg"]))))
		ring_fresh = false
	swarm["ring_blocker"] = host.sim.get_swarm_ring_blocker(ring)
	if float(swarm["charted"]) != grew.x or float(swarm["age_s"]) < grew.y:
		grew = Vector2(float(swarm["charted"]), float(swarm["age_s"]))

## They have passed over all that this ring has to show: a whole day brought nothing new.
func worn() -> bool:
	return not swarm.is_empty() and swarm["stage"] == "out" and float(swarm["age_s"]) - grew.y > 1.05*float(world["day_s"])

## Lets the swarm go into the ring the player has in mind, or leans the one it is in.
func send_swarm() -> void:
	if swarm.is_empty():
		said = ""
		return
	var out: bool = swarm["stage"] == "out"
	if out and absf(ring - float(swarm["tilt_deg"])) < 0.5:
		said = "They fly this ring already. Lean it with A and D first."
	elif host.sim.send_swarm(ring):
		said = "The ring leans over to %.0f°." % ring if out else "There they go: %d of them, one after another." % int(swarm["count"])
		read_native()
	else:
		said = String(swarm["ring_blocker"]) + "."

func call_swarm() -> void:
	if host.sim.has_method("call_swarm") and host.sim.call_swarm():
		said = "They let go of the ring and climb back to you."
		read_native()

## The field of squares as it is this minute.
func field() -> PackedByteArray:
	var g: Dictionary = info.get("growth", {})
	if g.is_empty() or not g["can"]:
		return PackedByteArray()
	var now := "%d/%d/%d/%d" % [int(info["at"]), int(info["site"]), int(g["step"]), int(g["packs"])]
	if now != _field_of:
		_field_of = now
		_field = host.sim.get_growth_map()
	return _field

func sow(k: int) -> void:
	var g: Dictionary = info.get("growth", {})
	if g.is_empty() or not g["can"]:
		return
	if not host.sim.sow_seed(k):
		said = String(g["why"][k]) + "."
		return
	read_native()
	over.bar.flash[k] = 1.0
	if land != null and land.growth != null:
		land.growth.refresh()
	said = "%s is sown. It takes from here to ten metres all round." % NewGrow.SEEDS[k]

func busy() -> bool:
	return info.has("home") and not info["home"]

func reading() -> bool:
	return false

func step(delta: float) -> bool:
	if choosing() and not swarm.is_empty() and not bare and not fast and not notes.visible and swarm["stage"] != "back":
		var was := ring
		ring = clampf(ring + delta*24.0*(int(held.has(KEY_D)) - int(held.has(KEY_A))), 0.0, 90.0)
		if ring != was:
			said = ""
	return super(delta)

func watching() -> bool:
	return on_ground() or choosing()

func on_ground() -> bool:
	return busy() and info["down"]

## In orbit, with no lander under way and nobody below.
func choosing() -> bool:
	return busy() and info["there"] and int(info["site"]) < 0 and not flight.on()

func called() -> String:
	return NewNotes.called(world)

func _tell_native() -> void:
	flight.steer()
	var go := Vector2.ZERO
	var rise := 0.0
	var ground := on_ground()
	if ground and not fast and not host.terminal.menu.visible and not notes.visible and host.eye_online:
		for code in held:
			go += DRIVE.get(code, Vector2.ZERO)
			rise += RISE.get(code, 0.0)
	host.sim.set_new_eye({"on_ground":ground, "watching":ground and not fast and host.eye_online, "creep":held.has(KEY_SHIFT), "forward":clampf(go.x, -1.0, 1.0), "turn":clampf(go.y, -1.0, 1.0),
		"rise":clampf(rise, -1.0, 1.0), "yaw":(facing() if ground else 0.0) + gaze.x, "tip":gaze.y, "zoom":3.0 if zoomed else 1.0})

func key(code: int, pressed: bool) -> bool:
	if notes.visible:
		return true
	if flight.on() and not bare and not fast and not code in [KEY_M, KEY_O, KEY_F11, KEY_ESCAPE, KEY_P]:
		return flight.key(code, pressed)
	if code in RISE and diving() and not bare:
		if pressed and fast:
			stop_fast("Back to normal time.")
		if pressed:
			held[code] = true
			said = ""
		else:
			held.erase(code)
		return true
	if code in DRIVE or code in LOOK or code in [KEY_SHIFT, KEY_M, KEY_O, KEY_F11, KEY_ESCAPE, KEY_T, KEY_P] or bare or fast or not pressed:
		return super(code, pressed)
	said = ""
	if code in PICK:
		if diving():
			sow_sea(PICK[code])
		elif on_ground():
			sow(PICK[code])
		elif PICK[code] < 3:
			choose(PICK[code])
		return true
	match code:
		KEY_N:
			if int(world["visits"]) > 0:
				let_go()
				notes.open()
		KEY_G:
			if host.sim.hold_new_lander():
				read_native()
				said = "The lander stays on board."
		KEY_H:
			_home_key()
		KEY_V:
			if host.sim.leave_new_site():
				_turn_away()
		KEY_X:
			if on_ground():
				dive()
		KEY_B:
			if on_ground() and not diving():
				build_mill()
		KEY_F:
			if choosing():
				send_swarm()
		KEY_E:
			if choosing():
				flight.next_one()
		KEY_R:
			if choosing():
				call_swarm()
		KEY_Z:
			zoomed = not zoomed and over_land()
		KEY_L:
			if on_ground() and not call_kin("light"):
				host.sim.light_new_lamp(not info["lamp"])
		KEY_K:
			if call_kin("knock"):
				pass
			elif host.sim.tap_at_colony() and land != null and land.house != null:
				land.house.tap()
		KEY_U:
			call_kin("hum")
		KEY_C:
			gaze = Vector2.ZERO
	return true

## A knock, a flash or a low note at what another people left. False where nothing waits for one.
func call_kin(way: String) -> bool:
	var k := Kin.of(info)
	if k.is_empty() or not on_ground() or not k["near"] or k["answered"]:
		return false
	var heard: String = host.sim.call_kin(Kin.WAYS.find(way))
	said = Kin.told(heard, way)
	if land != null and land.house != null and heard != "no_air":
		if way == "light":
			land.house.flash = 1.0
		if heard == "yes":
			land.house.tap()
	return true

func _turn_away() -> void:
	let_go()
	gaze = Vector2.ZERO
	zoomed = false
	blink = 0.5
	read_native()

## Down to one of the three places, or back into the rover that stands there.
func choose(k: int) -> void:
	if not choosing():
		return
	if host.sim.go_to_new_site(k):
		_turn_away()
	else:
		said = String(world["sites"][k]["blocker"]) + "."

func mouse(event: InputEvent, began_here: bool) -> void:
	if flight.on() and not bare:
		flight.mouse(event, began_here)
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and began_here and choosing() and not bare:
		var craft: int = flight.hit(over, event.position)
		if craft >= 0:
			flight.take(craft)
			return
		var k: int = over.place_hit(event.position)
		if k >= 0:
			choose(k)
			return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and began_here and on_ground() and not bare and not fast:
		var row: int = (over.sea_bar if diving() else over.bar).row_at(event.position - over.global_position)
		if row >= 0:
			sow_sea(row) if diving() else sow(row)
			return
	super(event, began_here)

func _home_key() -> void:
	if not info["there"] or falling():
		return
	if asked_home <= 0.0:
		asked_home = 6.0
		said = ("%s is ready to take you home. Press H again to go." % info["carrier"]["name"] if info.has("carrier") else "The gas for the way back is on board. Press H again to go.") + (" What stands on the ground stays, and waits for you." if world["sites"].any(func(s): return s["down"]) else "")
		return
	asked_home = 0.0
	if host.sim.cross_to_new_world(int(info["at"])):
		_turn_away()

func save_picture() -> void:
	DirAccess.make_dir_recursive_absolute(host.PhotoMode.FOLDER)
	var path: String = "%s/new-world-%d.png" % [host.PhotoMode.FOLDER, int(Time.get_unix_time_from_system())]
	var picture := view.get_texture().get_image()
	over.toast("Saved: " + ProjectSettings.globalize_path(path) if picture != null and picture.save_png(path) == OK else "The picture could not be saved.")

# --- the picture ---

func _sounds(_mine: bool) -> void:
	pass

func _read_sky() -> void:
	sky = host.sim.get_new_sky()
	if sky.is_empty():
		sky = {"t_s":host.sim.get_time_s() if host.sim.has_method("get_time_s") else 0.0}
	sky["site"] = maxi(0, int(info["site"]))

func _scene(delta: float) -> void:
	passed_s = delta
	var here := "%d/%d" % [int(info["at"]), int(info["site"])]
	if here != where:
		_drop(land)
		land = null
		where = here
		sights = host.sim.get_new_sights()
	if land == null and info["there"] and int(info["site"]) >= 0:
		land = NewLand.new()
		land.begin(host.sim, host.graphics_preset, world)
	if land != null:
		land.sim = host.sim
		land.world = world
		land.build_some(26.0 if over_land() else 6.0)
	var ground: bool = over_land() and land != null and land.jobs.is_empty()
	if globe == null and not ground:
		globe = NewGlobe.new()
		globe.begin(host.graphics_preset)
	if ground:
		_put(globe, false)
		_put(land, true)
		_ground(delta)
	else:
		_put(land, false)
		_put(globe, true)
		_space()

func _space() -> void:
	globe.dress(world)
	var left := 0.0
	if under_way():
		var share := float(info["left_s"])/float(world["way_s"])
		left = share if String(info["stage"]) == "out" else 1.0 - share
	var fall := maxf(0.001, clampf(1.0 - (float(info["fall_s"]) - CHUTE_S)/(float(info["fall_all_s"]) - CHUTE_S), 0.0, 1.0)) if falling() else 0.0
	if host.sim.has_method("get_chart"):
		var charted := float(world.get("charted", 0.0))
		globe.lay_chart("%s/%.5f" % [world["address"], charted], host.sim.get_chart(int(info["at"])) if charted > 0.0 and globe.chart != "%s/%.5f" % [world["address"], charted] else PackedByteArray())
	globe.show_world(sky, camera, left, fall, gaze if not falling() else gaze*0.4, maxi(0, int(info["site"])), float(sky.get("t_s", 0.0)))
	globe.show_ship(info.get("carrier", {}), sky, float(info["left_s"])/float(world["way_s"]) if under_way() else -1.0, not falling(), float(sky.get("t_s", 0.0)))
	camera.fov = 40.0
	flight.show(passed_s)
	globe.ring.show_swarm(swarm, ring, choosing() and not bare, camera)
	lamp.light_energy = 0.0

func _ground(delta: float) -> void:
	camera.near = 0.08
	camera.far = 30000.0
	var toward: Vector3 = sky["sun"]
	land.lander.position.y = _floor(Vector2.ZERO) - 0.03
	if falling():
		var high := float(info["fall_m"])
		var t := float(info["fall_s"])
		land.lander.position.y += high
		# Under a chute it swings; on jets alone it stands still in the sky.
		var swing := clampf(high/300.0, 0.0, 1.0)*(0.10 if world["has_air"] else 0.015)
		camera.basis = Basis.from_euler(Vector3(lerpf(-0.42, -0.10, smoothstep(24.0, 3.0, t)) + gaze.y + swing*sin(t*1.1), lerpf(PI*0.52, PI, smoothstep(26.0, 5.0, t)) + gaze.x + swing*0.6*sin(t*0.7), swing*sin(t*0.83)))
		var out := -camera.basis.z*Vector3(1, 0, 1)
		camera.position = Vector3(0.0, land.lander.position.y + 1.75, 0.0) + out.normalized()*1.35
		fov = 68.0
	elif diving():
		var at: Vector3 = info["diver"]
		var yaw := facing()
		drift = lerpf(drift, 0.10*signf(wrapf(yaw - last_yaw, -PI, PI)) if absf(wrapf(yaw - last_yaw, -PI, PI)) > 0.0005 else 0.0, 1.0 - exp(-delta*2.5))
		last_yaw = yaw
		bob += delta
		camera.position = at + Vector3(0, 0.05*sin(bob*0.8), 0)
		camera.basis = Basis.from_euler(Vector3(gaze.y + 0.008*sin(bob*0.6), yaw - PI*0.5 + gaze.x, drift + 0.012*sin(bob*0.5)))
		fov = lerpf(fov, 24.0 if zoomed else 72.0, 1.0 - exp(-delta*9.0))
	else:
		var at: Vector3 = info["rover"]
		var yaw := float(info["rover_yaw"])
		var ahead := Vector2(cos(yaw), -sin(yaw))
		var side := Vector2(-ahead.y, ahead.x)
		var here := Vector2(at.x, at.z)
		var h: PackedFloat32Array = host.sim.get_new_ground(PackedVector2Array([here + ahead*0.8, here - ahead*0.8, here + side*0.6, here - side*0.6]))
		bob += float(info["rover_mps"])*delta
		camera.position = Vector3(at.x, maxf(at.y, -0.35) + EYE_M + 0.012*sin(bob*5.0), at.z)
		var lean := Basis(Vector3(ahead.x, 0, ahead.y), atan2(h[2] - h[3], 1.2))*Basis(Vector3(side.x, 0, side.y), atan2(h[0] - h[1], 1.6))
		# The mast takes out most of the slope, or the horizon, and any water, stands on its side.
		lean = Basis(Quaternion.IDENTITY.slerp(lean.get_rotation_quaternion(), 0.35))
		camera.basis = lean*Basis.from_euler(Vector3(gaze.y, yaw - PI*0.5 + gaze.x, 0.0))
		fov = lerpf(fov, 22.0 if zoomed else 64.0, 1.0 - exp(-delta*9.0))
	camera.fov = fov
	land.show_sky(sky, camera.position)
	land.show_mills(info.get("mills_here", {}).get("at", []))
	land.below(info, diving(), camera.position, float(sky["t_s"]))
	lamp.light_energy = lerpf(4.0, 9.0, 1.0 - smoothstep(-0.10, 0.10, toward.y))*(0.35 if diving() else 1.0) if on_ground() and info["lamp"] else 0.0
	if land.house != null and info.has("colony"):
		land.house.follow(info["colony"], on_ground() and loud() and not bare, delta)
		if not land.house.grown:      # they speak in light, and so the lamp answers them
			lamp.light_energy += 7.0*land.house.flash
	elif land.house != null and info.has("kin"):
		land.house.follow(info["kin"], on_ground() and loud() and not bare, delta)
		lamp.light_energy += 7.0*land.house.flash*(1.0 if info["kin"]["way"] == "light" or int(info["kin"]["greeted"]) == 0 else 0.0)

var passed_s := 0.0          # since the last picture
var drift := 0.0
var last_yaw := 0.0

const EYE_M := 1.35          # world_eye_m

func _floor(at: Vector2) -> float:
	return host.sim.get_new_ground(PackedVector2Array([at]))[0]

## What was learned since the last look goes on a card, once.
func _news() -> void:
	_scans()
	if not on_ground():
		page_of = ""
		return
	if sights.is_empty():
		sights = host.sim.get_new_sights()
	var here := "%d/%d" % [int(info["at"]), int(info["site"])]
	var all: Array = NewNotes.entries(info, world, sights) + NewGrow.entries(info.get("growth", {}), field()) + NewTide.entries(info.get("seas", {}), sea_field()) + Colony.entries(info) + NewWarm.entries(world, info.get("seas", {}).get("lake", false)) + Kin.entries(info)
	if here == page_of and all.size() > known.size():
		for one in all:
			if not one in known:
				over.card(one[0], one[1], one[2])
	known = all
	page_of = here

## A place that was wholly seen from above goes on a card: what stands out there, and whether
## anything would grow. What was seen before a save was loaded is not news.
func _scans() -> void:
	if not info.get("there", false) or not host.sim.has_method("get_swarm"):
		return
	var at := int(info["at"])
	var now: Array = world["sites"].map(func(q): return float(q["scanned"]) >= 1.0)
	if seen.has(at):
		for k in range(now.size()):
			if now[k] and not seen[at][k]:
				over.card("Place %d, seen from above" % (k + 1), finds(k), good(k))
	seen[at] = now

func finds(k: int) -> String:
	var g: Dictionary = host.sim.get_growth(int(info["at"]), k)
	var all := []
	for f in g.get("finds", []):
		var what := String(NewNotes.sight(String(f["kind"]), world["kind"])[0])
		if not what in all:
			all.append(what)
	return "Worth a visit: %s." % ", ".join(all).to_lower() if not all.is_empty() else "Nothing stands out there."

## The same in few words, for the list: the first two, and how many more.
func finds_short(k: int) -> String:
	var all := finds(k).trim_prefix("Worth a visit: ").trim_suffix(".").split(", ")
	return ", ".join(all.slice(0, 2)) + (" and %d more" % (all.size() - 2) if all.size() > 2 else "")

func good(k: int) -> String:
	var g: Dictionary = host.sim.get_growth(int(info["at"]), k)
	if not g.get("can", false):
		return "Nothing of yours would grow there."
	return "Grass could hold on to %.0f%% of the ground." % (100.0*float(g.get("good_ground", 0.0)))

# --- words ---

func phase() -> String:
	var parts := []
	if under_way():
		parts = ["ON THE WAY " + ("TO " + called().to_upper() if String(info["stage"]) == "out" else "HOME"), "%s LEFT" % DockWorks.span(float(info["left_s"])).to_upper()]
	elif falling():
		parts = ["LANDER", "%.1f KM UP" % (float(info["fall_m"])/1000.0) if float(info["fall_m"]) > 1000.0 else "%.0f M UP" % float(info["fall_m"])]
	elif diving():
		parts = ["DIVER", called().to_upper(), "%.0f M DOWN" % -float((info["diver"] as Vector3).y), "%.0f M OF WATER" % float(info["water_m"]), "LOOKING " + heading()]
	elif on_ground():
		parts = ["ROVER", called().to_upper(), "%.0f °C" % float(sky.get("air_c", 0.0)), "LOOKING " + heading(), "%d OF %d NOTES" % [int(info["site_known"]), int(info["site_most"])]]
	else:
		parts = ["HIGH ORBIT", called().to_upper()]
	if flight.on():
		return " // ".join(["FLYING " + flight.named().to_upper()] + parts)
	if info.has("carrier") and not over_land():
		parts.push_front("ABOARD " + String(info["carrier"]["name"]).to_upper())
	if rate > 1.7:
		parts.append("TIME × %.0f" % rate)
	return " // ".join(parts)

func key_list() -> Array:
	if fast:
		return [["Any key", "stop"]]
	var keys := []
	if flight.on():
		return flight.keys()
	if diving():
		if info["seas"]["lifeless"]:
			keys.append(["1 - 5", "let go"])
		keys.append_array([["W S", "swim where you look"], ["A D", "turn"], ["R F", "up, down"], ["Arrows", "look"], ["X", "back to the rover"], ["T", "let time pass"], ["L", "lamp off" if info["lamp"] else "lamp"], ["V", "ship's eye"]])
	elif on_ground():
		if info.has("growth") and info["growth"]["can"] and info["growth"]["lifeless"]:
			keys.append(["1 - 5", "sow"])
		keys.append_array([["W S", "drive"], ["A D", "turn"], ["Shift", "creep"], ["Arrows", "look"], ["Z", "closer"], ["T", "let time pass"], ["L", "lamp off" if info["lamp"] else "lamp"], ["V", "ship's eye"]])
		if info.get("can_dive", false):
			keys.append(["X", "dive"])
		if info.get("colony", {}).get("talking", false) and not info["colony"]["answered"]:
			keys.push_front(["K", "knock back" if info["colony"]["people"] == "veyrith" else "flash your lamp"])
		var kin := Kin.of(info)
		if not kin.is_empty() and kin["near"] and not kin["answered"]:
			keys = keys.filter(func(q): return q[0] != "L")
			for one in [["hum", "U", "hum"], ["light", "L", "flash"], ["knock", "K", "knock"]]:
				if int(kin["greeted"]) == 0 or one[0] == kin["way"]:
					keys.push_front([one[1], one[2]])
		if not heat.here().is_empty() and heat.deep() and int(heat.world()["mills"]) < int(heat.world()["most"]):
			keys.append(["B", "build a mill"])
	elif falling():
		return [["Arrows", "look"], ["P", "photo mode"], ["Tab", "onboard computer"]]
	else:
		if choosing():
			keys.append(["1 2 3", "choose a place"])
			if flight.ready_one() >= 0:
				keys.append(["E", "fly %s out" % flight.called(flight.ready_one())])
			if not swarm.is_empty() and swarm["stage"] != "back":
				keys.append_array([["A D", "lean the ring"], ["F", "let the swarm go" if swarm["stage"] == "aboard" else "fly that ring"]])
			if not swarm.is_empty() and swarm["stage"] == "out":
				keys.append(["R", "call the swarm back"])
		elif String(info["lander"]) == "waiting":
			keys.append(["G", "hold the lander back"])
		keys.append_array([["Arrows", "look"], ["T", "let time pass"]])
	if int(world["visits"]) > 0:
		keys.append(["N", "notes"])
	if info["there"]:
		keys.append(["H", "fly home" if info["our_sun"] else "fly back"])
	keys.append_array([["P", "photo mode"], ["Tab", "onboard computer"], ["F6", "report a problem"], ["Esc", "menu"]])
	return keys
