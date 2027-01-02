extends Node3D
## Free flight in orbit (docs/FREE_FLIGHT_MK1.md): the player's keys, the view through the
## probe's own eye, the other half of the probe to fly to, and marks for where it is and
## where the probe is really going. Native does the flying; this only asks and shows.
const AftHull := preload("res://earned_eye/aft_hull.gd")
const Hauler := preload("res://earned_eye/hauler.gd")
const HaulerEye := preload("res://earned_eye/hauler_eye.gd")
const JosePilot := preload("res://earned_eye/jose_pilot.gd")
const SpaceRock := preload("res://earned_eye/space_rock.gd")
const DiggerWheel := preload("res://earned_eye/digger_wheel.gd")
const TugWheel := preload("res://earned_eye/tug_wheel.gd")
const SpaceDock := preload("res://earned_eye/space_dock.gd")
const StarBelt := preload("res://earned_eye/star_belt.gd")
const GreatHull := preload("res://earned_eye/great_hull.gd")
const DockWorks := preload("res://earned_eye/dock_works.gd")
const Successor := preload("res://earned_eye/successor.gd")
const Shipyard := preload("res://earned_eye/shipyard.gd")
const OwnFleet := preload("res://earned_eye/own_fleet.gd")
const MainEngine := preload("res://earned_eye/main_engine.gd")
const Prime := preload("res://earned_eye/prime_hull.gd")
const OldWrecks := preload("res://earned_eye/old_wrecks.gd")
const WreckNotes := preload("res://earned_eye/old_wreck_notes.gd")
const FloatRing := preload("res://earned_eye/float_ring.gd")

## Which axis a key asks for: [push or turn, axis, sign]. Body axes: x forward, y left, z up.
const KEYS := {
	KEY_W:["push", 0, 1.0], KEY_S:["push", 0, -1.0],
	KEY_Z:["push", 1, 1.0], KEY_C:["push", 1, -1.0],
	KEY_R:["push", 2, 1.0], KEY_F:["push", 2, -1.0],
	KEY_A:["turn", 2, 1.0], KEY_LEFT:["turn", 2, 1.0], KEY_D:["turn", 2, -1.0], KEY_RIGHT:["turn", 2, -1.0],
	KEY_UP:["turn", 1, -1.0], KEY_DOWN:["turn", 1, 1.0],
	KEY_Q:["turn", 0, -1.0], KEY_E:["turn", 0, 1.0]}
const AIM_STILL := 0.06          # so near the middle, the pointer asks for no turn
const AIM_RATE_RPS := 0.45       # asked for at the rim
const AIM_EASE_RPS := 0.12       # the jets push fully when the turn is this far off
const HAND_OVER_S := 4.0
const TURN_LEAD_S := 0.8
const WHOLE_TURN_DPS2 := 1.5     # how hard the jets turn both halves together, a little under what they do
const BODY_TURN_DPS2 := 3.6      # and the new body, which is lighter
const OLD_PLACE := 2              # the two old wrecks hang above the great rock (wreck_place)
const ROCK_TRIP_KG := 30.0       # to the rock, with some to spare

var held: Dictionary = {}
var aim: Variant = null          # Vector2 while the mouse steers: right and down from the middle, 1 at the rim
var info: Dictionary = {}
var axes := Basis.IDENTITY       # flight axes in the world: ahead, left, up
var origin := Vector3()          # where flight position 0 is drawn
var aft: Node3D
var hauler: Node3D               # the stern's cargo lander
var hauling: Dictionary = {}      # get_hauler
var hauler_eye: HaulerEye
var from_hauler := false          # through the eye the hauler leaves on the rock
var jose := JosePilot.new()
var building: Dictionary = {}     # get_dock
var dock: Node3D                 # what the builder makes of the rock's iron
var works: Dictionary = {}        # get_works
var family: Dictionary = {}       # get_family, empty until the first child has left
var voyage: Dictionary = {}       # get_voyage, empty until the main engine is mended
var ground: Node3D               # the place the ship is at, when that is not the first rock
var ground_at := -1
var old: Dictionary = {}          # get_old_wrecks, empty away from them until something is known
var old_ones: OldWrecks          # the two old ships above the great rock (docs/OLD_WRECKS_MK1.md)
var to_old := false               # the player is on the way to them, or among them
var known_old := {}               # how much was known of each a moment ago
var found_last := ""
var old_goal := ""                # the trace that is looked for now
var child: Successor              # the one it makes that is not a tool
var legacy: Dictionary = {}       # get_legacy: the body the player left, empty until then
var skin: Successor               # the new body, once there is one. `aft` is the frame of the one the player is in
var old_aft: Node3D               # what the old one keeps
var old_hauler: Node3D
var old_fire: MainEngine
var new_hauler: Node3D
var blink := 0.0                  # seconds until the other eye is open, after a change of body
var moving_in := false            # just now, not loaded: the player sees it happen
var arriving := 0.0               # seconds left of the first look out of the new body
var told := false                 # and has read what happened
var in_ring := false              # not out of the dock yet
var closer := false               # through the better eye, close up
var belt: StarBelt
var great_ships: Array[GreatHull] = []     # that have come home, far off in the sky
var workers: Node3D              # what the finished dock makes
var fire: MainEngine                # the main engine, once it is mended
var lit_s := 0.0                  # seconds it has burned since the game was loaded
var float_ring: FloatRing          # what the pale wreck knew, round that engine (docs/FLOATING_RING_MK1.md)
var ring_was := {}                 # get_old_wrecks()["ring"] a moment ago
var ring_watched := false
var watch_fire := 0.0             # the first burn is seen from the rock; seconds that is left
var trying := ""                  # what the player is doing to get ready for it
var yard: Dictionary = {}         # get_yard: empty until the factory hall stands
var shipyard: Shipyard            # the heavy ship behind the dock (docs/SHIPYARD_MK1.md)
var from_yard := false            # through the yard's eye
var fleet: OwnFleet               # the ships the player drew (docs/SHIP_DESIGN_MK1.md)
var yard_aside := 0.0             # the picture moves over for the desk
var from_foot := false            # through the eye low on the dock, among the diggers
var wheel := DiggerWheel.new()    # the player drives one of them
var tug := TugWheel.new()         # or flies a station module into its place
var tug_rest := 0.0               # seconds the picture still stays on the one that locked on
var tug_seen := Transform3D.IDENTITY
var dug := -1                     # how many diggers there were a moment ago
var known: Array = []            # which bodies had been seen a moment ago
var rock: Node3D                 # what the whole probe can fly to
var straps: Array[MeshInstance3D] = []   # hull plates over the break, once welded
var arc: OmniLight3D
var spark: MeshInstance3D
var marks: Control
var said := ""                   # what to do now, and which kind of thing it is
var doing := ""
var since := 0.0                 # seconds the player has had the controls
var digging := false             # the hauler has a place to dig, and keeps it for the trip
var dig_way := Vector3.UP
var watch_dock := false           # the picture goes over there once there is something to see
var from_center := false          # out of the control center's windows
var from_rock := false            # through the eye the builder sets up beside the dock
var from_stern := false          # joined: the player looks through the other half's eye
var passed := 0.0                # seconds since the last picture
var admired := 0.0               # 0..1: the joined probe moves aside for the card
const TUG_REST_S := 4.0
const ROCK_EYE := Vector3(-7.5, -2.0, -11.5)
const ROCK_EYE_TO := Vector3(0.6, -1.2, 0.0)
const WORKSHOP := Vector3(1.15, -1.2, -1.2)         # under the stern, on the other side from the hauler
const ARRIVE_S := 13.0
const TURN_BACK_S := 2.5
const BLINK_S := 2.2             # from one eye to the other
const NEW_EYE := Vector3(0, 0, Successor.NOSE - 1.35)
const STERN_EYE := Vector3(-2.35, 1.30, -2.10)     # on the stern: out to port, above the break

func _init() -> void:
	name = "FreeFlight"
	hide()
	marks = Marks.new()
	marks.name = "FlightMarks"
	marks.flight = self
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marks.hide()

## The marks go over the eye's picture, under the panels.
func mount(eye: Node, over: CanvasLayer) -> void:
	marks.host = eye
	over.add_child(marks)
	marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(marks) and marks.get_parent() == null:
		marks.free()

## True when the key belongs to flying.
func key(code: int, pressed: bool) -> bool:
	if code != KEY_SPACE and code not in KEYS:
		return false
	if pressed:
		# What José held has no key under a finger, so nothing would ever let it go.
		if jose.on:
			jose.on = false
			held.clear()
		held[code] = true
	else:
		held.erase(code)
	return true

func let_go() -> void:
	held.clear()
	aim = null

## What the held keys ask for: [push, turn, brake]. Opposite keys cancel out.
static func wanted(keys: Dictionary) -> Array:
	var ask := {"push":Vector3.ZERO, "turn":Vector3.ZERO}
	for code in keys:
		if code in KEYS:
			var k: Array = KEYS[code]
			ask[k[0]][k[1]] = clampf(ask[k[0]][k[1]] + k[2], -1.0, 1.0)
	return [ask["push"], ask["turn"], keys.has(KEY_SPACE)]

## The turn the jets are asked for so that the nose goes toward the pointer. The pointer sets
## how fast to turn, not how hard, so it feels the same with the assist on or off.
static func aimed(offset: Vector2, rate: Vector3) -> Vector3:
	var pull := clampf((offset.length() - AIM_STILL)/(1.0 - AIM_STILL), 0.0, 1.0)*AIM_RATE_RPS
	var want := offset.normalized()*pull
	var miss := Vector2(want.y - rate.y, -want.x - rate.z)/AIM_EASE_RPS
	return Vector3(0, clampf(miss.x, -1.0, 1.0), clampf(miss.y, -1.0, 1.0))

func steer(sim: Object) -> void:
	if craft_view():
		var own := craft_ask()
		sim.steer_own_ship(own[0], own[1], own[2])
		sim.fly(Vector3.ZERO, Vector3.ZERO, false)
		return
	if jose.on and aim != null:
		jose.on = false
		held.clear()
	elif jose.on:
		held = jose.keys(self)
	var ask := wanted(held)
	var turn: Vector3 = ask[1]
	if aim != null:
		# A key wins on its own axis.
		var toward := aimed(aim, info["rate_rps"])
		turn = Vector3(turn.x, turn.y if turn.y != 0.0 else toward.y, turn.z if turn.z != 0.0 else toward.z)
	sim.fly(ask[0], turn, ask[2])

## What the keys and the pointer ask of the player's own ship.
func craft_ask() -> Array:
	if not craft_view():
		return [Vector3.ZERO, Vector3.ZERO, false]
	var ask := wanted(held)
	if aim != null:
		var toward := aimed(aim, fleet.mine()["rate_rps"])
		ask[1] = Vector3(ask[1].x, ask[1].y if ask[1].y != 0.0 else toward.y, ask[1].z if ask[1].z != 0.0 else toward.z)
	return ask

## The player flies a ship of their own, and sees it from behind.
func craft_view() -> bool:
	return fleet != null and fleet.flying() and not away() and not info.is_empty()

## which: of get_own_ships, or -1 for the one in the berth. Returns what stands in the way.
func take_craft(which: int) -> String:
	var why: String = marks.host.sim.get_own_ship_blocker(which)
	if why != "":
		return why + "."
	if fleet == null:
		_show_fleet(0.0)
	if jose.on:
		jose.on = false
	let_go()
	if not fleet.take(marks.host.sim, which):
		return "It does not answer."
	look_at_yard()
	from_yard = false
	return ""

func _show_fleet(delta: float) -> void:
	if away():
		if fleet != null:
			fleet.hide()
			fleet.wheel = {}
		return
	if fleet == null:
		if marks.host == null or yard.is_empty() or not marks.host.sim.has_method("get_own_ships"):
			return
		fleet = OwnFleet.new()
		add_child(fleet)
	fleet.show()
	fleet.global_transform = Transform3D(axes, origin)
	var was := fleet.flying()
	fleet.follow(marks.host.sim, craft_ask(), delta)
	if was and not fleet.flying():
		let_go()

## The player looks along the nose, with the controls in hand.
func can_aim() -> bool:
	if craft_view():
		return true
	return not info.is_empty() and not moored() and not held_still() and not docking() and not stern_view() and not hauler_view() and not rock_view() and not far_view() and not foot_view() and not center_view() and not tug_view() and not yard_view()

## A mouse event while flying. True if it was for the controls.
func mouse(event: InputEvent, area: Rect2) -> bool:
	if event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT:
			return false
		if not event.pressed:
			var was: bool = aim != null
			aim = null
			return was
		if not can_aim():
			return false
	elif not event is InputEventMouseMotion or aim == null:
		return false
	elif not event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		aim = null
		return true
	aim = ((event.position - area.get_center())/(area.size.y*0.36)).limit_length(1.0)
	return true

## Flight axes for a probe that left the ground facing this way.
static func axes_for(ahead: Vector3) -> Basis:
	var level := Vector3(ahead.x, 0, ahead.z).normalized()
	return Basis(level, Vector3.UP.cross(level), Vector3.UP)

## The hull as native has it: -Z forward, Y up, as the wreck is built.
func hull() -> Basis:
	var turn := Basis(info["attitude"] as Quaternion)
	return Basis.looking_at(axes*(turn*Vector3.RIGHT), axes*(turn*Vector3.BACK))

## flight: get_flight; at: where the engine stopped, carried along the orbit. Returns the hull's place.
func sync(flight: Dictionary, at: Vector3, ahead: Vector3, delta: float) -> Vector3:
	if flight.is_empty():
		if not info.is_empty():
			info = {}
			since = 0.0
			from_stern = false
			from_rock = false
			from_yard = false
			from_hauler = false
			if jose.on:
				jose.on = false
				let_go()
			from_center = false
			admired = 0.0
			said = ""
			doing = ""
			trying = ""
			lit_s = 0.0
			watch_fire = 0.0
			let_go()
			hide()
			marks.hide()
		return at
	if aft == null:
		aft = AftHull.new()
		add_child(aft)
		hauler = Hauler.new()
		aft.add_child(hauler)
		hauler_eye = HaulerEye.new()
		hauler_eye.mount(hauler)
		fire = MainEngine.new()
		aft.add_child(fire)
		_weld()
	if info.is_empty():
		axes = axes_for(ahead)
		show()
		marks.show()
	info = flight
	_dress()
	said = ""
	since += delta
	passed = delta
	origin = at
	var along: Vector3 = axes*(info["stern_axis"] as Vector3)
	aft.global_transform = Transform3D(Basis.looking_at(-along, axes*(info["stern_up"] as Vector3)), origin + axes*(info["stern_m"] as Vector3))
	blink = maxf(blink - delta, 0.0)
	if skin != null:
		_show_old(delta)
	if rock != null:
		rock.visible = whole() and not away()
	if whole():
		if rock == null:
			rock = SpaceRock.new()
			add_child(rock)
			rock.build(marks.host.sim)
		rock.global_transform = Transform3D(axes, origin + axes*(info["rock_m"] as Vector3))
		_show_ground()
		_show_old_ones(delta)
		if String(hauling.get("cargo", "")) == "rock":
			_dig_site()
	hauler.follow(hauling, delta)
	hauler_eye.follow()
	if from_hauler and not hauler_works():
		from_hauler = false
	_show_dock(delta)
	_show_works(delta)
	_show_yard(delta)
	_show_fleet(delta)
	_show_fire(delta)
	_show_child(delta)
	_show_weld()
	marks.queue_redraw()
	return origin + axes*(info["position_m"] as Vector3)

## Where the whole probe is: -1 for the rock with the dock on it (docs/VOYAGE_MK1.md).
func place() -> int:
	return int(voyage.get("at", -1))

func home() -> bool:
	return bool(voyage.get("home", true))

func away() -> bool:
	return not home()

func under_way() -> bool:
	return bool(voyage.get("under_way", false))

func plotted() -> bool:
	return bool(voyage.get("plotted", false)) and not under_way()

func stranded() -> bool:
	return bool(voyage.get("stranded", false))

## Where it is bound, or else where it is.
func goal_place() -> int:
	return int(voyage["to"]) if under_way() or plotted() else place()

static func name_of(it: int) -> String:
	return "the rock with your dock" if it < 0 else DockWorks.NAMES[DockWorks.LOOKS.keys()[it]]

## The place it is bound for comes into view shortly before the engine brakes.
func in_sight() -> bool:
	return not under_way() or float(voyage["left_s"]) <= float(voyage["seen_s"])

func _show_ground() -> void:
	var there := goal_place() if under_way() else place()
	if ground != null and ground_at != there:
		ground.queue_free()
		ground = null
	if there >= 0 and ground == null:
		ground = DockWorks.ground(marks.host.sim, rock, there, DockWorks.LOOKS.keys()[there])
		ground_at = there
		add_child(ground)
	if ground != null:
		ground.visible = in_sight()
		ground.global_transform = Transform3D(axes, origin + axes*(info["rock_m"] as Vector3))
	if under_way() and there < 0:
		rock.visible = in_sight()

func at_old() -> bool:
	return bool(old.get("here", false)) and whole() and not under_way()

func _show_old_ones(delta: float) -> void:
	if to_old and (not at_old() or plotted() or old["all"]):
		to_old = false
	if old_ones == null:
		if not at_old():
			return
		old_ones = OldWrecks.new()
		add_child(old_ones)
		old_ones.build(marks.host)
	if old.is_empty():
		known_old.clear()
	for q in old.get("traces", []):
		# Loaded with some of them known, none of them is news.
		var n := int(q["seen"]) + int(q["answered"])
		if n > int(known_old.get(q["id"], n)):
			found_last = WreckNotes.RECORDS[q["id"]][0] if q["answered"] else WreckNotes.NAMES[q["id"]]
			marks.host.last_command = "%s. O opens your notes." % found_last
		known_old[q["id"]] = n
	if not at_old():
		old_ones.follow({}, Transform3D.IDENTITY, 0.0, false, delta)
		return
	var on := origin + axes*(old["middle_m"] as Vector3)
	old_ones.global_transform = Transform3D(axes, on)
	var ship := _ship_eye()
	old_ones.follow(old, ship, ship.origin.distance_to(on), marks.host.interface_cues != null and marks.host.interface_cues.enabled, delta)
	if to_old:
		_next_trace()

## The front of the ship, where its lamp is, looking along the nose.
func _ship_eye() -> Transform3D:
	var turn := hull()
	return Transform3D(turn, origin + axes*(info["pivot_m"] as Vector3) - turn.z*5.2 + turn.y*1.6)

func trace(id: String) -> Dictionary:
	for t in old.get("traces", []):
		if t["id"] == id:
			return t
	return {}

## The nearest thing not understood yet. It stays the goal until it is, so that the words do not jump.
func _next_trace() -> void:
	if old_goal != "" and not trace(old_goal).get("done", true):
		return
	var least := INF
	old_goal = ""
	for t in old["traces"]:
		var far := ((t["at_m"] as Vector3) - (info["pivot_m"] as Vector3)).length()
		if not t["done"] and far < least:
			least = far
			old_goal = t["id"]

## What was understood last: [heading, seen, thought].
func last_found() -> Array:
	var all: Array = WreckNotes.entries(old)
	for e in all:
		if e[0] == found_last:
			return e
	return all.back()

## On the side it can be seen from. From the other one it is a way round, not through.
func beneath(t: Dictionary) -> bool:
	var off := (info["pivot_m"] as Vector3) - (t["at_m"] as Vector3)
	return off.normalized().dot(t["out"]) > 0.25

func to_trace() -> Vector3:
	var t := trace(old_goal)
	if t.is_empty():
		return (old["middle_m"] as Vector3) - (info["pivot_m"] as Vector3)
	if beneath(t):
		return (t["at_m"] as Vector3) - (info["pivot_m"] as Vector3)
	var at: Vector3 = t["at_m"]
	var side := 60.0 if (info["pivot_m"] as Vector3).y > at.y else -60.0
	return at + Vector3(0, side, -55.0) - (info["pivot_m"] as Vector3)

## Near enough to make it out, and it only has to be looked at.
func before_trace() -> bool:
	var t := trace(old_goal)
	return not t.is_empty() and beneath(t) and to_trace().length() < float(old["reach_m"]) - 3.0

## Y: up to the old ships, away from them again, or a flash of the lamp at a record that waits for one.
func old_key() -> String:
	if not at_old():
		return ""
	var now := trace(String(old["in_view"]))
	if now.get("record", false) and now["seen"] and not now["answered"]:
		if marks.host.sim.flash_at_wreck():
			old_ones.lamp_flash()
		return ""
	if to_old:
		to_old = false
		return "You leave the old wrecks alone for now."
	if plotted():
		return "A road is drawn. Press J and forget it first."
	if held_still():
		return "The ship holds still for the hauler. Call it home first."
	if old["all"]:
		return "You have seen all there is to see from out here. O opens your notes."
	jose.on = false
	let_go()
	to_old = true
	return "You fly up to them."

## What to do before a trace: stop, turn the nose to it, hold still, answer.
func _look_closely() -> void:
	var t := trace(old_goal)
	var to := bearing(to_trace())
	var rate: Vector3 = (info["rate_rps"] as Vector3)*rad_to_deg(1.0)
	var ahead := Vector2(to.x - rate.z*TURN_LEAD_S, to.y + rate.y*TURN_LEAD_S)
	var was := doing
	doing = "look"
	if speed() > (0.05 if was == "stop" else 0.25):
		doing = "stop"
	elif absf(to.x) > (3.0 if was == "turn" else 8.0) and (was != "turn" or ahead.x*to.x > 0.0):
		doing = "turn"
	elif absf(to.y) > (3.0 if was == "tip" else 8.0) and (was != "tip" or ahead.y*to.y > 0.0):
		doing = "tip"
	elif info["scheme"] != "flight-assist" and Vector2(rate.y, rate.z).length() > (0.5 if was == "still" else 2.0):
		doing = "still"
	match doing:
		"stop":
			said = "hold Space to stop in front of it"
		"turn":
			said = "hold %s to turn %s %.0f°" % ["A" if to.x > 0.0 else "D", "left" if to.x > 0.0 else "right", absf(to.x)]
		"tip":
			said = "hold the %s arrow to tip the nose %s %.0f°" % ["up" if to.y > 0.0 else "down", "up" if to.y > 0.0 else "down", absf(to.y)]
		"still":
			said = "hold %s to stop the turn" % (("D" if rate.z > 0.0 else "A") if absf(rate.z) > absf(rate.y) else "the up arrow" if rate.y > 0.0 else "the down arrow")
		_:
			if not t["seen"]:
				said = "hold still and look: %.0f%%" % (100.0*float(t["share"]))
			elif int(old["flashes"]) == 0:
				said = ("that was not its number. " if int(old["wrong"]) > 0 else "") + "count, then press Y once for each %s" % ("knock" if old_goal == "heart" else "light")
			else:
				said = "%d so far. Once more with Y, or wait and it takes that for your answer" % int(old["flashes"])

## Where to stand off from a place: level with it, so that it hangs in the sky and not in front
## of the moon, and a good part of the way round from the sun, where ground shows its shape.
## At home, where the dock is in view.
func stand_side(to: int) -> Vector3:
	var light := (axes.inverse()*sun()).normalized()
	if to < 0 and not building.is_empty():
		return ((building["up"] as Vector3)*1.0 + (building["out"] as Vector3)*0.5 + light*0.7).normalized()
	var level := Vector2(light.x, light.y)
	var round := acos(clampf(cos(deg_to_rad(62.0))/maxf(level.length(), 0.001), 0.0, 1.0))
	level = (level.normalized() if level.length() > 0.001 else Vector2.RIGHT).rotated(round)
	return Vector3(level.x, level.y, -0.10).normalized()

## In the new body. There can be two, and the player in the old one.
func moved() -> bool:
	return skin != null and aft == skin.body

## The new body's looks once native says there is one, and none when an older game is loaded.
func _dress() -> void:
	if legacy.is_empty():
		if skin != null:
			_go_into(false)
			skin.queue_free()
			skin = null
	elif skin == null:
		skin = Successor.new()
		add_child(skin)
		skin.wear(String(legacy["better"]))
		old_aft = aft
		old_hauler = hauler
		old_fire = fire
		new_hauler = Hauler.new()
		skin.body.add_child(new_hauler)
		_go_into(not legacy["first"])
		in_ring = moved() and ring_way().length() < 2.0
		if moving_in:
			arriving = ARRIVE_S
			skin._hold(float(building.get("ring_m", 6.5)))
	elif moved() == bool(legacy["first"]):
		_go_into(not legacy["first"])
		blink = BLINK_S if moving_in else 0.0
	moving_in = false

## What your mirrors round the sun look like from here.
func _belt() -> void:
	var share := float(works["station"]["sun"]["swarm"]["share"])
	if belt == null and share > 0.0:
		belt = StarBelt.new()
		add_child(belt)
	if belt != null:
		belt.follow(share, sun(), marks.host.camera)

## Your great ships, as large as they are (docs/GREAT_SHIPS_MK1.md): three kilometers off, each on its own side.
const GREAT_AT := [Vector3(-0.62, 0.34, -0.71), Vector3(0.66, 0.42, -0.62), Vector3(0.10, 0.78, 0.62)]
const GREAT_OFF_M := 3200.0
func _great_ships() -> void:
	var all: Array = works["station"]["sun"]["great"]["ships"].filter(func(s): return float(s["home_share"]) > 0.0)
	while great_ships.size() > all.size():
		great_ships.pop_back().queue_free()
	for i in range(all.size()):
		if i >= great_ships.size():
			var hull := GreatHull.new()
			hull.scale = Vector3.ONE*100.0
			hull.rotation = Vector3(0.38, 1.25 + 2.1*i, 0.16)
			great_ships.append(hull)
			hull.set_meta("met", float(all[i]["home_share"]) >= 1.0)    # one that comes now is pointed out
		if great_ships[i].get_parent() != dock:
			if great_ships[i].get_parent() != null:
				great_ships[i].get_parent().remove_child(great_ships[i])
			dock.add_child(great_ships[i])
		great_ships[i].follow(all[i])
		great_ships[i].set_meta("called", String(all[i]["name"]))
		var left := 1.0 - float(all[i]["home_share"])
		great_ships[i].position = GREAT_AT[i].normalized()*(GREAT_OFF_M + 45000.0*left*left)

## The player looks out of the new body, or out of the old one.
func _go_into(new_one: bool) -> void:
	aft = skin.body if new_one else old_aft
	hauler = new_hauler if new_one else old_hauler
	fire = skin.fire if new_one else old_fire
	aft.show()
	digging = false
	closer = false
	from_rock = false
	from_yard = false
	from_foot = false
	from_center = false
	from_hauler = false
	from_stern = false
	if workers != null:
		workers.looking = -1
	arriving = 0.0
	blink = 0.0
	in_ring = false

## What the player calls the body nobody is in.
func other_name() -> String:
	return "your old body" if moved() else String(legacy.get("name", ""))

func _placed(at: Vector3, attitude: Quaternion) -> Transform3D:
	var turn := Basis(attitude)
	return Transform3D(Basis.looking_at(axes*(turn*Vector3.RIGHT), axes*(turn*Vector3.BACK)), origin + axes*at)

## Where the wreck is drawn once nobody is in it.
func old_front() -> Transform3D:
	return _placed(legacy["position_m"], legacy["attitude"])

func old_middle() -> Vector3:
	return old_aft.global_transform*Vector3(0, 0, -1.0)

## The body nobody is in: its lander goes to the rock and back for the dock, round and round.
func _show_old(delta: float) -> void:
	var empty: Node3D = old_aft if moved() else skin.body
	var lander := old_hauler if moved() else new_hauler
	empty.visible = not away()
	empty.global_transform = _placed(legacy["stern_m"], legacy["attitude"])
	(old_fire if moved() else skin.fire).follow(true, false, delta)
	var t := fposmod(marks.host.sim.get_tick()/1000000.0, 360.0)
	var h := {"state":"docked", "cargo":"rock", "hold_kg":0.0, "way_s":90.0, "leg_s":0.0, "leg_left_s":0.0}
	if legacy["digs"] and not away() and rock != null:
		if t < 90.0:
			h.merge({"state":"down", "leg_s":t}, true)
		elif t < 240.0:
			h.merge({"state":"loading", "hold_kg":60.0*(t - 90.0)/150.0}, true)
		elif t < 330.0:
			h.merge({"state":"up", "leg_left_s":330.0 - t, "hold_kg":60.0}, true)
		var side := (legacy["stern_m"] as Vector3) - (info["rock_m"] as Vector3) + axes.inverse()*(empty.global_basis*Vector3(-6.0, -5.0, 0.0))
		lander.site = empty.global_transform.affine_inverse()*_site(side.normalized(), empty)
	lander.follow(h, delta)
	# The new eye stays on the old body until the card about it has been read.
	arriving = maxf(TURN_BACK_S if not told else 0.0, arriving - delta) if arriving > 0.0 else 0.0
	if skin.cradle != null and dock != null:
		var shown := ARRIVE_S - arriving
		skin._open_fans(clampf((shown - 3.0)/Successor.UNFOLD_S, 0.0, 1.0) if arriving > 0.0 else 1.0)
		skin.cradle.global_transform = dock.global_transform*Transform3D(Basis.IDENTITY, Vector3(0, float(building["ring_up_m"]), 0))
		skin.cradle.visible = not away()
		for arm in skin.cradle.get_children():
			arm.rotation.y = float(arm.get_meta("side"))*1.25*smoothstep(2.0, 7.0, shown)
	# Its lamp goes on what it looks at, and out again.
	skin.glance.visible = arriving > 0.0
	if arriving > 0.0:
		var eye: Vector3 = aft.global_transform*NEW_EYE
		skin.glance.look_at_from_position(eye + aft.global_basis.y*0.9, old_middle(), aft.global_basis.y)
		skin.glance.light_energy = Successor.GLANCE*smoothstep(3.6, 5.2, ARRIVE_S - arriving)*smoothstep(0.0, 1.0, arriving)
	if in_ring:
		var out := ring_way()
		if away() or out.length() > 13.0 and speed() < 0.1:
			in_ring = false

## From the middle of the ring to the middle of the ship, in the dock's axes.
func ring_way() -> Vector3:
	if building.is_empty():
		return Vector3(0, 0, INF)
	var way: Vector3 = (info["pivot_m"] as Vector3) - (building["base_m"] as Vector3) - (building["up"] as Vector3)*float(building["ring_up_m"])
	return Vector3(way.dot(building["side"]), way.dot(building["up"]), way.dot(building["out"]))

## Out of the ring, one instruction at a time.
func leave_ring() -> String:
	var way := ring_way()
	var near := float(legacy["gap_m"]) < 3.0
	if way.z > 13.0 or near:
		return "hold Space to stop" if speed() > 0.1 or not near else "hold R to rise clear of your old body"
	if (info["velocity_mps"] as Vector3).dot(building["out"]) < 0.8:
		return "hold W to fly out of the ring"
	return "let go: you glide out of the ring"

## Through the player's own eye, wherever it is now.
func own_eye(before: Basis) -> Transform3D:
	var at: Vector3 = aft.global_transform*NEW_EYE
	if arriving <= 0.0:
		return Transform3D(before, at)
	var shown := ARRIVE_S - arriving
	var toward := Basis.looking_at(old_middle() - at, aft.global_basis.y).get_rotation_quaternion()
	var turn := smoothstep(2.0, 5.5, shown)*(1.0 - smoothstep(ARRIVE_S - TURN_BACK_S, ARRIVE_S, shown))
	return Transform3D(Basis(hull().get_rotation_quaternion().slerp(toward, turn)), at)

## How far the new eye has opened: 0 black, 1 clear.
func eye_opened() -> float:
	return smoothstep(0.8, 3.4, ARRIVE_S - arriving) if arriving > 0.0 else 1.0 - smoothstep(0.0, BLINK_S - 0.6, blink)

## The ground nearest the ship, a little to the side the hauler lives on.
func _dig_site() -> void:
	if String(hauling["state"]) == "docked" or not digging:
		var side := (info["position_m"] as Vector3) - (info["rock_m"] as Vector3) + axes.inverse()*(aft.global_basis*Vector3(-6.0, -5.0, 0.0))
		dig_way = side.normalized()
		digging = String(hauling["state"]) != "docked"
	hauler.site = aft.global_transform.affine_inverse()*_site(dig_way, aft)

## Where a lander stands on the ground that way from the middle, square to the ship it came from.
func _site(way: Vector3, from: Node3D) -> Transform3D:
	var deep: PackedFloat32Array = marks.host.sim.get_place_surface(place(), PackedVector3Array([way]))
	var up := axes*way
	var level := up.cross(from.global_basis.x).normalized()
	return Transform3D(Basis(up.cross(level), up, level), rock.global_position + up*(deep[0] + 0.55))

func _show_dock(delta: float) -> void:
	if building.is_empty() or float(building["print_share"]) <= 0.0 or away():
		if dock != null:
			dock.hide()
		return
	var place := Transform3D(axes*Basis(building["side"], building["up"], building["out"]), origin + axes*(building["base_m"] as Vector3))
	if dock == null:
		dock = SpaceDock.new()
		dock.info = building
		add_child(dock)
	dock.show()
	if watch_dock and building["builder"]:
		watch_dock = false
		from_rock = true
		from_yard = false
		from_stern = false
	dock.global_transform = place
	dock.follow(building, place.affine_inverse()*(aft.global_transform*WORKSHOP), delta)

func _show_works(delta: float) -> void:
	if marks.host != null:
		wheel.read(marks.host.sim)
		tug.read(marks.host.sim)
		if tug.placed:
			tug.placed = false
			tug_rest = TUG_REST_S
	if works.is_empty() or away():
		if wheel.driving():
			wheel.let_go(marks.host.sim)
		if tug.flying():
			tug.let_go(marks.host.sim)
		tug_rest = 0.0
		known = []
		dug = -1
		from_foot = false
		if workers != null:
			workers.follow({}, marks.host.sim, sun(), dock, rock, building, delta)
		return
	if workers == null:
		workers = DockWorks.new()
		add_child(workers)
	workers.at_wheel = wheel.info
	workers.at_tug = tug.info
	workers.tug_ask = tug.asked()
	tug_rest = maxf(tug_rest - delta, 0.0)
	if wheel.driving():
		workers.newest = wheel.which()
	workers.follow(works, marks.host.sim, sun(), dock, rock, building, delta)
	_belt()
	_great_ships()
	if marks.host.new_world_desk != null:      # an observatory shows where to look, however the search is opened
		marks.host.new_world_desk.sees_better(float(works["station"]["sky_share"]))
	var seen := DockWorks.seen(works)
	if known.size() == seen.size() and known != seen and not busy():     # news from a survey probe: look
		from_rock = false
		from_yard = false
		from_stern = false
		from_foot = false
		workers.look_newest(known)
		workers.follow(works, marks.host.sim, sun(), dock, rock, building, 0.0)
	known = seen
	if dug >= 0 and int(works["diggers"]) > dug and not busy():          # a new one: go and see it
		look_at_dock()
		from_rock = false
		from_yard = false
		from_stern = false
		from_foot = true
		workers.newest = int(works["diggers"]) - 1
	dug = int(works["diggers"])

func read_yard(sim: Object) -> void:
	yard = sim.get_yard() if not works.is_empty() and sim.has_method("get_yard") else {}
	if not yard.is_empty() and sim.has_method("get_berth"):
		yard["berth"] = sim.get_berth()
	if not yard.is_empty() and sim.has_method("get_swarm"):
		yard["swarm"] = sim.get_swarm()

func _show_yard(delta: float) -> void:
	if away() or yard.is_empty() or dock == null or rock == null:
		from_yard = false
		if shipyard != null:
			shipyard.hide()
		return
	if shipyard == null:
		shipyard = Shipyard.new()
		add_child(shipyard)
	shipyard.global_transform = Transform3D(axes*Basis(yard["side"], yard["up"], -(yard["ahead"] as Vector3)), origin + axes*((yard["base_m"] as Vector3) + (yard["up"] as Vector3)*float(yard["up_m"])))
	var was := shipyard.burn
	shipyard.follow(yard, marks.host.sim, place(), rock, axes, delta)
	if want_berth and shipyard.own != null:
		want_berth = false
		look_at_berth()
	if want_rack and shipyard.rack != null:
		want_rack = false
		look_at_yard()
		shipyard.look = 4
	if shipyard.burn > was and not busy():     # it is whole: see its first burn
		look_at_yard()
		shipyard.look = 0
	yard_aside = move_toward(yard_aside, 1.0 if marks.host.yard_desk != null and marks.host.yard_desk.visible else 0.0, delta*1.6)

func yard_line() -> String:
	if yard.is_empty() or shipyard == null:
		return ""
	var line := Shipyard.line(yard)
	return line + (": the bot " + shipyard.doing if shipyard.bot != null and String(yard["making"]) != "" and shipyard.doing != "" else "")

func yard_title() -> String:
	if shipyard.look == 2:
		return "SEEN FROM THE BRIDGE OF %s" % Shipyard.ship_name(yard).to_upper()
	if shipyard.look == 3:
		return Shipyard.berth_line(yard).to_upper()
	if shipyard.look == 4:
		return Shipyard.swarm_line(yard).to_upper()
	return "THE SHIPYARD" if String(yard["name"]) == "" else "%s IN THE YARD" % String(yard["name"]).to_upper()

func yard_busy() -> bool:
	return not yard.is_empty() and not away() and (String(yard["making"]) != "" or String(yard["next"]) != "" or berth_growing())

func berth_growing() -> bool:
	var b: Dictionary = yard.get("berth", {})
	var s: Dictionary = yard.get("swarm", {})
	return not b.is_empty() and not b["ready"] or not s.is_empty() and not s["ready"]

func yard_view() -> bool:
	return from_yard and not away() and shipyard != null and not yard.is_empty() and not far_view() and not foot_view() and not tug_view()

## The ship that is whole and still in its berth, when the yard's eye is on it.
func ready_craft() -> bool:
	return yard_view() and shipyard.look == 3 and bool((yard.get("berth", {}) as Dictionary).get("ready", false))

func yard_eye() -> Transform3D:
	return shipyard.eye(0.30*smoothstep(0.0, 1.0, yard_aside))

func look_at_yard() -> void:
	from_center = false
	from_hauler = false
	from_rock = false
	from_stern = false
	from_foot = false
	from_yard = true
	if workers != null:
		workers.looking = -1

func yard_pick(id: String) -> void:
	if shipyard != null:
		shipyard.pick = id

func next_yard_look() -> void:
	shipyard.look = shipyard.next_look()

var want_rack := false
var want_berth := false              # as soon as it is there to be seen
func look_at_berth() -> void:
	look_at_yard()
	if shipyard != null and shipyard.own != null:
		shipyard.look = 3

func next_yard_look_name() -> String:
	return Shipyard.LOOKS[shipyard.next_look()] if shipyard != null else ""

## The first child: get_successor, empty until the main engine is mended.
func heir() -> Dictionary:
	return works.get("child", {})

func _show_child(delta: float) -> void:
	if away():
		if child != null:
			child.hide()
		return
	if child == null:
		if not heir().get("begun", false):
			return
		child = Successor.new()
		add_child(child)
	var was := child.viewing()
	if dock != null:
		child.seen_from = dock.global_transform.affine_inverse()*rock_eye().origin
	child.follow(heir(), dock, float(building.get("ring_up_m", 0.0)), float(building.get("ring_m", 0.0)), aft.global_position, delta)
	if child.viewing() and not was or child.leaving() and float(heir()["gone_s"]) < 1.0:
		look_at_dock()
	marks.queue_redraw()

func child_view() -> bool:
	return child != null and home() and child.viewing()

func child_eye() -> Transform3D:
	return child.eye(ship_middle())

## The middle of the player's own hull.
func ship_middle() -> Vector3:
	return aft.global_transform*Vector3(0, 0, -1.0)

## Awake, and its first picture is over.
func child_met() -> bool:
	return child != null and heir().get("awake", false) and not child.viewing()

func mended() -> bool:
	return whole() and bool(works.get("engine", false))

func _show_fire(delta: float) -> void:
	var pushing := mended() and not craft_view() and not held_still() and float(info["gas_kg"]) > 0.0 and (wanted(held)[0] as Vector3).x > 0.0 and not held.has(KEY_SPACE)
	var tries: bool = ring().get("made", false) and not ring()["proven"] and not ring_watched and not plotted()
	if pushing and (lit_s <= 0.0 or tries) and has_rock_eye() and home() and gap() < 400.0:
		look_at_dock()
		watch_fire = 4.0
		if tries:
			lit_s = 0.0
			ring_watched = true
	fire.follow(mended(), pushing, delta)
	_show_ring(delta)
	if pushing:
		lit_s += delta
	elif watch_fire > 0.0:
		watch_fire = maxf(0.0, watch_fire - delta)
		if watch_fire <= 0.0:
			from_rock = false
			from_yard = false

func ring() -> Dictionary:
	return old.get("ring", {})

func _show_ring(delta: float) -> void:
	var now := ring()
	if now.is_empty():
		ring_was = {}
		ring_watched = false
	elif now["made"] and float_ring == null:
		float_ring = FloatRing.new()
	if float_ring == null:
		return
	if float_ring.get_parent() != fire.get_parent():       # it goes along into another body
		if float_ring.get_parent() != null:
			float_ring.get_parent().remove_child(float_ring)
		fire.get_parent().add_child(float_ring)
	float_ring.follow(now, fire, delta)
	if now.is_empty():
		return
	if not ring_was.is_empty():
		if now["made"] and not ring_was["made"]:
			marks.host.last_command = "The ring is set. Eight blocks float round your engine, and nothing touches them."
		elif now["dropped"] and not ring_was["dropped"]:
			marks.host.last_command = "The ring is too hot and has let go. The engine burns on without it." if float(now["hot"]) > 0.9 else "Too little power: the ring has let go."
		elif ring_was["dropped"] and not now["dropped"]:
			marks.host.last_command = "The ring has risen again."
	ring_was = now

## What the ring does, for the line under the picture. Nothing while it hangs there cold.
func ring_line() -> String:
	var now := ring()
	if not now.get("made", false):
		return ""
	var hot := roundf(100.0*float(now["hot"]))
	if now["dropped"]:
		return "   Ring down, %.0f%% hot" % hot if hot > 100.0*float(now["back"]) else "   Ring down, no power"
	return "   Ring %.0f%% hot" % hot if now["holds"] or hot > 15.0 else ""

## Beside the dock: along the rock, as with the first burn, and then the main engine.
func try_ring() -> String:
	var how := try_engine()
	return "hold W until the ring has held for %.0f seconds" % ceilf(float(ring()["proof_s"]) - float(ring()["held_s"])) if how.begins_with("hold W") else how

## The first burn is still to come. Loaded with the engine mended, nobody asks again.
func burn_waits() -> bool:
	return lit_s < 1.5 and not moved() and not heir().get("begun", false) and not marks.host.departure_view.shown_lit

## The first burn: across the way to the rock, so that nothing stands in front of it or behind.
func try_engine() -> String:
	var toward := to_goal().normalized()
	var nose := Basis(info["attitude"] as Quaternion)*Vector3.RIGHT
	var across := nose - toward*nose.dot(toward)
	if across.length() < 0.05:
		across = toward.cross(Vector3.BACK)
	var to := bearing(across.normalized())
	var rate: Vector3 = (info["rate_rps"] as Vector3)*rad_to_deg(1.0)
	if absf(to.x) > (10.0 if trying == "turn" else 25.0) and (trying != "turn" or (to.x - rate.z*TURN_LEAD_S)*to.x > 0.0):
		trying = "turn"
		return "hold %s to turn along the rock" % ("A" if to.x > 0.0 else "D")
	if absf(to.y) > (10.0 if trying == "tip" else 25.0) and (trying != "tip" or (to.y + rate.y*TURN_LEAD_S)*to.y > 0.0):
		trying = "tip"
		return "hold %s to tip the nose along the rock" % ("Up" if to.y > 0.0 else "Down")
	trying = ""
	return "hold W for two seconds"

## The rock's eye closes in on the first burn, and lets go of it again.
func eye_fov(wide: float) -> float:
	if closer and own_view():
		return 20.0
	if craft_view():
		return 62.0
	if yard_view() and not child_view():
		return shipyard.fov()
	if arriving > 0.0:
		var fit := rad_to_deg(2.0*atan(8.0/maxf((aft.global_transform*NEW_EYE).distance_to(old_middle()), 1.0)))
		return lerpf(wide, clampf(fit, 14.0, wide), smoothstep(4.0, 7.0, ARRIVE_S - arriving)*smoothstep(0.0, TURN_BACK_S, arriving))
	if child_view():
		var span := rad_to_deg(2.0*atan(9.0/maxf(child_eye().origin.distance_to(ship_middle()), 1.0)))
		return lerpf(wide, clampf(span, 12.0, wide), smoothstep(4.5, 8.0, Successor.LOOK_S - child.looking))
	if rock_view() and child != null and child.visible and child.leaving():
		var off := rad_to_deg(2.0*atan(17.0/maxf(rock_eye().origin.distance_to(child.body.global_position), 1.0)))
		return lerpf(wide, clampf(off, 17.0, wide), smoothstep(14.0, 34.0, float(heir()["gone_s"])))
	if hauler_view():
		return 52.0
	if watch_fire <= 0.0 or not rock_view() or aft == null:
		return wide
	var close := rad_to_deg(2.0*atan(19.0/maxf(rock_eye().origin.distance_to(aft.global_position), 1.0)))
	var held_s := smoothstep(0.0, 1.2, lit_s)*smoothstep(0.0, 1.2, watch_fire)
	return lerpf(wide, clampf(close, 9.0, wide), held_s)

func sun() -> Vector3:
	return marks.host.world_sun.global_basis.z.normalized()

## Nothing else has the picture.
func own_view() -> bool:
	return arriving <= 0.0 and not (center_view() or stern_view() or hauler_view() or rock_view() or far_view() or foot_view() or child_view() or tug_view() or yard_view() or craft_view())

func sharp() -> bool:
	return moved() and String(legacy.get("better", "")) == "eye"

func foot_view() -> bool:
	return (from_foot or wheel.driving()) and dug > 0 and not far_view() and not tug_view()

## The player has a machine in hand: nothing else takes the picture away.
func busy() -> bool:
	return wheel.driving() or tug.flying() or craft_view()

## Takes the controls of the tug behind the module that waits outside (docs/STATION_MODULES_MK1.md).
func fly_tug() -> String:
	if works.is_empty() or away() or workers == null or workers.boom == null:
		return "Come back to your dock first."
	if wheel.driving():
		wheel.let_go(marks.host.sim)
	if not tug.take(marks.host.sim):
		return "There is nothing for the tug to bring in."
	let_go()
	watch_dock = false
	from_center = false
	workers.looking = -1
	tug_rest = 0.0
	return ""

func tug_view() -> bool:
	return tug.flying() and workers != null and workers.boom != null or tug_rest > 0.0

func tug_eye() -> Transform3D:
	if tug.flying():
		tug_seen = workers.boom.eye(float(building["ring_m"]))
	return tug_seen

## F, in the picture from among the diggers.
func take_digger() -> String:
	if not wheel.take(marks.host.sim, mini(workers.newest, dug - 1)):
		return "Come to rest beside the dock first."
	from_foot = true
	let_go()
	return ""

func foot_eye() -> Transform3D:
	if wheel.driving():
		return workers.digger_eye(wheel.which())
	return workers.foot_eye(dock, rock, marks.host.sim)

## Through the eye of a survey probe.
func far_view() -> bool:
	return workers != null and workers.viewing()

func far_eye() -> Transform3D:
	return workers.eye()

## What the dock should make next, or "send" when a survey probe waits for its order.
func next_work() -> String:
	if away() or plotted():
		return ""
	if works.is_empty() or String(works["making"]) != "":
		return ""
	if int(works["diggers"]) == 0 and works["probes"].is_empty():
		return "digger"
	if works["probes"].is_empty():
		return "survey"
	if not works["all_seen"]:
		return "" if works["surveying"] else "send"
	if works["engine"]:
		return _next_for_child()
	if float(works["heavy_kg"]) >= float(works["engine_heavy_kg"]):
		return "engine"
	if works["freighters"].is_empty():
		return "freighter"
	return "" if works["freighters"].any(func(f): return int(f["bound"]) >= 0 or f["leg"] != "home") else "haul"

func _next_for_child() -> String:
	var c := heir()
	if c.is_empty():
		return ""
	if c["gone"]:
		return _next_for_family()
	if not c["begun"]:
		return "design"
	if c["awake"]:
		return "release" if child_met() else ""
	if c["whole"]:
		return "wake" if skin != null else "choose"
	var idle: bool = not works["freighters"].any(func(f): return int(f["bound"]) >= 0 or f["leg"] != "home")
	return "haul" if idle and float(c["heavy_left_kg"]) > float(works["heavy_kg"]) + 1e-6 else ""

## A dish once there is something to hear, and then the ring is free for another.
func _next_for_family() -> String:
	if int(family.get("heard", 0)) == 0:
		return ""
	return "ear" if not family["ear"] else "design" if String(heir()["blocker"]).is_empty() else ""

## Somebody is under way, or a letter or a picture is.
func news_coming() -> bool:
	return bool(family.get("moving", false)) or int(family.get("coming", 0)) > 0 or bool(family.get("pictures_coming", false))

func work_blocker() -> String:
	var what := next_work()
	if what == "wake":
		return String(heir()["wake_blocker"])
	return String(works[what + "_blocker"]) if what in ["digger", "survey", "freighter", "engine", "ear"] else ""

## Time can be let go for this.
func works_wait() -> bool:
	if away():
		return under_way() and not in_sight() or float(voyage["relief_s"]) > 0.0
	if heir().get("begun", false) and not heir()["whole"] and next_work() != "haul":
		return true
	return not works.is_empty() and (yard_busy() or String(works["making"]) != "" or String(works["center"]["study"]) != "" or not work_blocker().is_empty() or DockWorks.doing(works) != "" and not DockWorks.only_adrift(works) or news_coming())

## Eight straps cut from the old hull, laid round the break.
func _weld() -> void:
	var skin := Prime.blasted()
	for i in range(8):
		var a := TAU*(i + 0.5)/8.0
		var kit := Prime.Kit.new()
		kit.plate(Prime.R - 0.004, Prime.R + 0.016, a - 0.31, a + 0.31, -4.12, -3.30, 0.25 + 0.09*(i % 5), 0.012)
		for z in [-4.05, -3.92, -3.52, -3.38]:
			for b in [a - 0.24, a, a + 0.24]:
				kit.bolt(Prime.on(b, Prime.R + 0.016, z), Prime.on(b, 1.0, 0.0), 0.013, 0.008)
		var strap := MeshInstance3D.new()
		strap.name = "Strap%d" % i
		strap.mesh = kit.done()
		strap.material_override = skin
		strap.hide()
		aft.add_child(strap)
		straps.append(strap)
	arc = OmniLight3D.new()
	arc.light_color = Color(0.72, 0.84, 1.0)
	arc.omni_range = 3.5
	arc.hide()
	aft.add_child(arc)
	spark = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.016
	ball.height = 0.032
	spark.mesh = ball
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(0.9, 0.95, 1.0)
	glow.emission_enabled = true
	glow.emission = Color(0.8, 0.9, 1.0)
	glow.emission_energy_multiplier = 30.0
	spark.material_override = glow
	arc.add_child(spark)

func welding() -> bool:
	return float(hauling.get("weld_share", 0.0)) > 0.0 and not bool(hauling.get("welded", false))

func _show_weld() -> void:
	var share := float(hauling.get("weld_share", 0.0))*8.0
	for i in range(8):
		straps[i].visible = share > float(i)
	arc.visible = welding()
	if arc.visible:
		# Round the edge of the strap it is on; an arc never burns steadily.
		var a := TAU*(floorf(share) + 0.5)/8.0 + 0.62*(absf(fposmod(share*4.0, 2.0) - 1.0) - 0.5)
		arc.position = Prime.on(a, Prime.R + 0.05, -4.12 if fposmod(share*2.0, 1.0) < 0.5 else -3.30)
		arc.light_energy = 2.0 + 2.2*absf(sin(since*61.0)*sin(since*23.0))

## The eye goes on looking where the launch left it, then settles on the way the hull points.
func gaze(before: Basis) -> Basis:
	var mine := hull()
	var t := smoothstep(0.0, HAND_OVER_S, since)
	return mine if t >= 1.0 else Basis(before.get_rotation_quaternion().slerp(mine.get_rotation_quaternion(), t))

func docking() -> bool:
	return bool(info.get("docking", false))

func latched() -> bool:
	return bool(info.get("latched", false))

func docked() -> bool:
	return bool(info.get("docked", false))

## Welded, both halves fly as one craft (docs/WHOLE_FLIGHT_MK1.md).
func whole() -> bool:
	return bool(info.get("whole", false))

## The computer has the controls, for the hauler.
func held_still() -> bool:
	return bool(info.get("held", false))

## Nothing to steer: joined, but not yet one hull.
func moored() -> bool:
	return docked() and not whole()

## While the halves come together the picture is the stern's: it has an eye of its own, and
## the probe comes in backwards. Joined, the player picks.
func stern_view() -> bool:
	return docking() or latched() and not docked() or docked() and (from_stern or admired > 0.0 or welding() or hauler.watched() > 0.0)

## There is an eye on the rock from the builder's first trip on.
func has_rock_eye() -> bool:
	return dock != null and dock.visible

## From behind the dock, with a great ship over it.
var to_great := -1
func look_at_great(which: int) -> void:
	look_at_dock()
	to_great = which

func great_view() -> bool:
	return rock_view() and to_great >= 0 and to_great < great_ships.size()

func _great_eye() -> Transform3D:
	var off: Vector3 = GREAT_AT[to_great]
	var flat := Vector3(off.x, 0, off.z).normalized()
	var sway := Vector3(sin(since*0.05)*0.5, sin(since*0.037)*0.25, 0.0)
	var aside := flat.rotated(Vector3.UP, 0.40)           # the dock to one side, the ship beside it
	var at: Vector3 = dock.global_transform*(aside*-34.0 + Vector3(0, float(building["ring_up_m"]) + 1.0, 0) + sway)
	return Transform3D(Basis.looking_at(dock.global_basis*(flat.rotated(Vector3.UP, 0.13) + Vector3(0, off.y*0.70/Vector2(off.x, off.z).length(), 0)), dock.global_basis.y), at)

func look_at_dock() -> void:
	to_great = -1
	from_rock = true
	from_yard = false
	from_center = false
	from_hauler = false
	from_foot = false
	if workers != null:
		workers.looking = -1

## There is a room on the dock to look out of (docs/CONTROL_CENTER_MK1.md).
func has_center() -> bool:
	return int(works.get("center", {}).get("level", 0)) > 0

func look_from_center() -> void:
	if not has_center() or away() or busy():
		return
	from_center = true
	from_yard = false
	from_hauler = false
	from_rock = false
	from_foot = false
	from_stern = false
	workers.looking = -1

func center_view() -> bool:
	return from_center and has_center() and home() and not far_view() and not tug_view() and workers != null and workers.room != null

func center_eye() -> Transform3D:
	return workers.room.eye()

func rock_view() -> bool:
	return from_rock and has_rock_eye() and not far_view() and not tug_view()

## Behind the ring, a little below its middle: the dock, and the probe beyond it.
func rock_eye() -> Transform3D:
	if to_great >= 0 and to_great < great_ships.size():
		return _great_eye()
	var up := float(building["ring_up_m"])
	var sway := Vector3(sin(since*0.05)*0.5, sin(since*0.037)*0.25, 0.0)
	# With a control center on top there is more to see, so it stands farther off.
	var tall := 1.0 if has_center() else 0.0
	var at: Vector3 = dock.global_transform*(ROCK_EYE*(1.0 + 0.42*tall) + Vector3(0, up + 1.0*tall, 0) + sway)
	var to: Vector3 = dock.global_transform*(ROCK_EYE_TO + Vector3(0, up + 3.0*tall, 0))
	if child != null and child.visible and child.leaving():     # it watches it go
		to = to.lerp(child.body.global_position, smoothstep(2.0, 14.0, float(heir()["gone_s"])))
	if watch_fire > 0.0:        # it turns after the probe
		var ship: Vector3 = aft.global_position
		to = to.lerp(ship, smoothstep(0.0, 1.0, minf(lit_s*1.4, 1.0)))
	return Transform3D(Basis.looking_at(to - at, dock.global_basis.y), at)

## It digs, or is on its way there or back, or about to go again.
func hauler_works() -> bool:
	return hauler != null and whole() and not away() and String(hauling.get("cargo", "")) == "rock" and (bool(hauling.get("ordered", false)) or String(hauling.get("state", "docked")) != "docked")

func hauler_view() -> bool:
	return from_hauler and hauler_works() and not far_view() and not tug_view()

func look_at_hauler() -> void:
	from_hauler = true
	from_yard = false
	from_center = false
	from_stern = false
	from_rock = false
	from_foot = false
	if workers != null:
		workers.looking = -1

func hauler_sight() -> Transform3D:
	return hauler_eye.look(func(at: Vector3) -> Vector3:
		var way := (axes.inverse()*(at - rock.global_position)).normalized()
		var deep: PackedFloat32Array = marks.host.sim.get_place_surface(place(), PackedVector3Array([way]))
		return rock.global_position + axes*way*deep[0])

## Your own eye, the hauler's, the stern's, the one on the rock, and round again.
func next_eye() -> void:
	to_great = -1
	watch_dock = false
	if hauler_view():
		from_hauler = false
		from_stern = true
		return
	if own_view() and hauler_works():
		look_at_hauler()
		return
	var far: Array = workers.eyes() if workers != null and not works.is_empty() else []
	if far_view():
		var after := far.find(workers.looking) + 1
		workers.looking = far[after] if after < far.size() else -1
		if workers.looking < 0:
			look_from_center()
	elif from_center:
		from_center = false
	elif from_rock and not yard.is_empty():
		from_rock = false
		from_yard = true
	elif from_rock or from_yard:
		from_rock = false
		from_yard = false
		from_foot = dug > 0
		if not from_foot and not far.is_empty():
			workers.looking = far[0]
		elif not from_foot:
			look_from_center()
	elif foot_view():
		from_foot = false
		if not far.is_empty():
			workers.looking = far[0]
		else:
			look_from_center()
	elif from_stern:
		from_stern = false
		from_rock = has_rock_eye()
	else:
		from_stern = true

func next_eye_name() -> String:
	if hauler_view():
		return "your stern's eye"
	if own_view() and hauler_works():
		return "the hauler at work"
	var far: Array = workers.eyes() if workers != null and not works.is_empty() else []
	if from_rock and not far_view() and not yard.is_empty():
		return "the yard's eye"
	if (from_rock or from_yard) and not far_view() and dug > 0:
		return "the eye among the diggers"
	if far_view() and workers.looking != far.back() or (from_rock or from_yard or foot_view()) and not far_view() and not far.is_empty():
		return "a survey probe's eye"
	if has_center() and not from_center and (far_view() or foot_view() or from_rock or from_yard):
		return "the control center"
	return "your own eye" if from_center or far_view() or foot_view() or from_rock or from_yard or from_stern and not has_rock_eye() else "the eye on the rock" if from_stern else "your stern's eye"

func stern_eye() -> Transform3D:
	var at: Vector3 = aft.global_transform*STERN_EYE
	var toward: Vector3 = aft.global_transform*Vector3(0.0, -0.05, lerpf(-4.35, -2.75, admired)) - at
	var still := Basis.looking_at(toward, aft.global_basis.y)
	if hauler.watched() > 0.0:
		var after := Basis.looking_at(hauler.body.global_position - at, aft.global_basis.y)
		still = Basis(still.get_rotation_quaternion().slerp(after.get_rotation_quaternion(), hauler.watched()))
	return Transform3D(still, at)

## Where the player is bound, from the probe, in flight axes: the torn end of the stern, then the rock.
func to_goal() -> Vector3:
	if plotted():
		return (voyage["road"] as Vector3)*1000.0
	if to_old:
		return to_trace()
	return (info["rock_m"] as Vector3) - (info["pivot_m"] as Vector3) if whole() else to_break()

## Half the width of the place, for the bracket round it.
func half_across() -> float:
	if to_old:
		return 4.0 if to_goal().length() < 130.0 else 80.0
	return 30.0 if goal_place() < 0 or works.is_empty() else 0.5*float(works["bodies"][goal_place()]["across_m"])

## Clear space to it.
func gap() -> float:
	if under_way():
		return maxf(to_goal().length() - 33.0, 0.0)
	if to_old:
		return maxf(to_goal().length() - (23.0 if beneath(trace(old_goal)) else 0.0), 0.0)
	return float(info["rock_gap_m"]) if whole() else float(info["stern_gap_m"])

## Beside the rock and as good as still: near enough for the hauler to work it.
func at_rock() -> bool:
	return arrived() and not plotted() and not under_way() and gap() < 36.0 and speed() < 0.5

func arrived() -> bool:
	if to_old:
		return false
	return bool(info.get("rock_found" if whole() else "stern_found", false))

## The torn end of the stern, from the probe, in flight axes.
func to_break() -> Vector3:
	return (info["stern_m"] as Vector3) - (info["stern_axis"] as Vector3)*float(info["stern_half_length_m"]) - (info["position_m"] as Vector3)

func speed() -> float:
	return (info["velocity_mps"] as Vector3).length()

## How fast the gap closes; negative when it opens.
func closing() -> float:
	return (info["velocity_mps"] as Vector3).dot(to_goal().normalized())

func spinning() -> float:
	return rad_to_deg((info["rate_rps"] as Vector3).length())

## Where a flight-axes direction lies from the way the hull points: degrees left and up.
func bearing(way: Vector3) -> Vector2:
	var seen := Basis(info["attitude"] as Quaternion).inverse()*way
	return Vector2(rad_to_deg(atan2(seen.y, seen.x)), rad_to_deg(atan2(seen.z, Vector2(seen.x, seen.y).length())))

## Metres it still travels if the brake is held from now, with room to spare.
func stopping_m() -> float:
	return speed()*speed()/(2.0*(0.42 if whole() else 0.14)) + speed()*(2.0 if whole() else 1.0)

## The readings, for the line under the picture.
func prompt() -> String:
	if arriving > 0.0:
		return ""
	if far_view():
		return workers.line()
	if wheel.driving():
		return wheel.prompt()
	if craft_view():
		return fleet.line()
	if tug.flying():
		return tug.prompt()
	if tug_view():
		return "The latches have hold"
	if yard_view():
		return yard_line()
	if docked() and (not whole() or held_still() and not under_way()):
		if welding():
			return "Welding the break, %.0f%% done" % (100.0*float(hauling["weld_share"]))
		var lines: Array = [hauler_line(hauling)] if bool(hauling.get("ordered", false)) or whole() and hauling["state"] != "docked" else []
		if building.get("working", false):
			if not lines.is_empty():      # the builder's line is the one that tells of iron
				lines[0] = String(lines[0]).get_slice("   ", 0)
			lines.append(builder_line(building))
		if not works.is_empty() and lines.is_empty() and DockWorks.doing(works) != "":
			lines.append(DockWorks.doing(works))
		if not lines.is_empty():
			return "    ".join(lines)
		var left := float(info["stern_gas_kg"])
		return "Joined to your stern.   %.0f kg of gas on board%s" % [float(info["gas_kg"]), ",   %.0f kg still coming over" % left if left > 0.5 else ""]
	if latched() and not whole():
		return "The latches have hold."
	if under_way():
		var left := float(voyage["left_s"])
		if left <= float(voyage["brake_s"]):
			return "The engine brakes, %.1f m/s.   %.1f kg of gas" % [speed(), float(info["gas_kg"])]
		return "On the way to %s, %s to go" % [name_of(goal_place()), DockWorks.span(left) if left > 120.0 else "%.0f s" % ceilf(left)]
	if plotted():
		return "The road to %s: %.1f of %.1f m/s   %.1f kg of gas" % [name_of(goal_place()), maxf(float(voyage["along_mps"]), 0.0), float(voyage["burn_mps"]), float(info["gas_kg"])] + ring_line()
	var way := closing()
	var going := "closing at %.1f m/s" % way if way > 0.05 else "falling behind at %.1f m/s" % -way if way < -0.05 else "holding still" if speed() < 0.05 else "passing at %.1f m/s" % speed()
	if to_old:
		return "%s %.0f m, %s   %.1f kg of gas" % ["Old wrecks", to_goal().length(), going, float(info["gas_kg"])]
	if whole():
		return "%s %.0f m, %s   %.1f kg of gas" % ["Rock" if home() else "Ground", maxf(gap(), 0.0), going, float(info["gas_kg"])] + ring_line()
	var text := "Stern %.1f m, " if docking() else "Stern %.0f m, "
	text = text % maxf(float(info["stern_gap_m"]), 0.0)
	return text + going + "   %.1f kg of gas" % float(info["gas_kg"])

## What H sends the hauler for: plates until the break is welded, then gas.
func next_cargo() -> String:
	if whole() and String(hauling.get("rock_blocker", "-")).is_empty():
		return "rock"
	return "plates" if float(hauling.get("weld_share", 0.0)) <= 0.0 and float(hauling.get("bay_plate_kg", 0.0)) + 1e-6 < float(hauling.get("weld_plate_kg", 60.0)) else "gas"

func can_weld() -> bool:
	return String(hauling.get("weld_blocker", "-")).is_empty()

func joined_keys() -> Array:
	var keys: Array = [["Q", "your own eye" if from_stern else "your stern's eye"]]
	if can_weld():
		keys.append(["G", "weld the break"])
	if not hauling.is_empty() and not bool(hauling["ordered"]):
		keys.append(["H", "hauler for hull plates" if next_cargo() == "plates" else "hauler for gas"])
	keys.append_array([["T", "time-lapse"], ["B", "flight log"], ["Tab", "onboard computer"]])
	return keys

## Too little gas to get anywhere, and the hauler at home can come for it (docs/NO_LOST_PROGRESS.md).
func adrift() -> bool:
	return bool(info.get("adrift", false))

func towing() -> bool:
	return bool(info.get("towing", false))

## Everything the pilot can press, once there is something to steer.
func flying_keys() -> Array:
	if arriving > 0.0 or towing():
		return []
	if wheel.driving():
		return wheel.key_list(dug)
	if craft_view():
		return fleet.keys(String(info["scheme_name"])) + [["Tab", "onboard computer"]]
	if tug.flying():
		return tug.key_list()
	if adrift() and not jose.on:
		return [["H", "call the hauler to tow you"], ["Space", "stop"], ["B", "flight log"], ["Tab", "onboard computer"]]
	var keys: Array = [["W S", "push"], ["A D", "turn"], ["↑ ↓", "nose"], ["Q E", "roll"], ["Mouse", "hold to steer"], ["Z C", "sideways"], ["R F", "up, down"], ["Space", "stop"], ["V", String(info["scheme_name"])]]
	if whole():
		if held_still():
			keys = [["T", "time-lapse"]] if in_sight() == not under_way() else []
			if hauling.get("ordered", false):
				keys.append(["H", "call the hauler home"])
			elif next_cargo() == "rock":
				keys.append(["H", "mine it"])
		elif plotted():
			pass
		elif next_cargo() == "rock":
			keys.append(["H", "mine it"])
		elif String(hauling.get("gas_blocker", "-")).is_empty():
			keys.append(["H", "hauler for gas"])
		if building.get("working", false):
			keys.append(["G", "stop building"])
		elif can_build():
			keys.append(["G", "make a builder" if not building["builder"] else "go on building"])
		elif next_work() != "" and work_blocker().is_empty():
			keys.append(["G", {"digger":"make a digger", "survey":"make a survey probe", "send":"send the survey probe out", "freighter":"make a freighter", "haul":"send the freighter for heavy metal", "engine":"mend the main engine", "ear":"make a dish to listen with", "design":"design a second probe" if family.is_empty() else "design another probe", "wake":"wake it", "choose":"wake it, or move in", "release":"let it go"}[next_work()]])
		if jose.on or jose.blocker(self) == "" and not held_still():
			keys.append(["U", "José stays by the rock" if not jose.on else "you fly"])
		if works_wait() and not held_still():
			keys.append(["T", "time-lapse"])
		if can_voyage():
			keys.append(["J", "where to"])
		if at_old() and not held_still() and not plotted() and not old["all"]:
			var now := trace(String(old["in_view"]))
			keys.append(["Y", "flash your lamp" if now.get("record", false) and now["seen"] and not now["answered"] else "leave the wrecks" if to_old else "fly up to the wrecks"])
		if not WreckNotes.entries(old).is_empty():
			keys.append(["O", "what you found"])
		if not family.is_empty():
			keys.append(["I", "letters" if int(family["unread"]) == 0 else "a new letter" if int(family["unread"]) == 1 else "%d new letters" % int(family["unread"])])
		if sharp() and own_view():
			keys.append(["X", "look wide" if closer else "look closer"])
		if skin != null and String(legacy.get("switch_blocker", "-")).is_empty():
			keys.append(["N", "into " + other_name()])
		if not yard.is_empty() and home():
			keys.append(["Y", "the shipyard"])
		if not works.is_empty():
			keys.append(["K", "control center"])
		if home():
			keys.append(["L", next_eye_name()])
		if yard_view():
			keys = keys.filter(func(k): return k[0] in ["T", "Y", "L"])
			if yard["bot"]:
				keys.insert(1, ["X", "look at " + next_yard_look_name()])
			if ready_craft():
				keys.push_front(["F", "fly " + String(yard["berth"]["drawing"]["name"])])
		if foot_view():               # the ship is not in this picture, and F is not for it
			keys = [["F", "drive this digger"]] + keys.filter(func(k): return k[0] in ["H", "G", "T", "J", "K", "L"])
	return keys + [["B", "flight log"], ["Tab", "onboard computer"]]

## One line on where the hauler is, and when it is back.
static func hauler_line(h: Dictionary) -> String:
	if h["cargo"] == "rock":
		return rock_line(h)
	var load_words := "hull plates" if h["cargo"] == "plates" else "gas"
	var home := "back in about %.0f min" % ceilf(float(h["home_in_s"])/60.0)
	match String(h["state"]):
		"docked":
			if float(h["hold_kg"]) > 0.0:
				return "Hauler home, unloading %.0f kg of %s" % [float(h["hold_kg"]), load_words]
			if float(h["gas_kg"]) < float(h["tank_kg"]) - 0.01:
				return "Hauler filling its tank, %.0f of %.0f kg" % [float(h["gas_kg"]), float(h["tank_kg"])]
			return "Hauler ready. It leaves when the basin comes round, %s" % home
		"down":
			return "Hauler on its way down, %s" % home
		"loading":
			return "Hauler in the basin, loading %s: %.0f of %.0f kg, %s" % [load_words, float(h["hold_kg"]), float(h["hold_max_kg"]), home]
		"below":
			return "Hauler loaded with %.0f kg of %s. It waits for you to pass over, %s" % [float(h["hold_kg"]), load_words, home]
	return "Hauler coming up with %.0f kg of %s, %s" % [float(h["hold_kg"]), load_words, home]

static func rock_line(h: Dictionary) -> String:
	var got := "   %.0f kg of iron so far" % float(h["iron_kg"]) if float(h["iron_kg"]) >= 0.5 else ""
	match String(h["state"]):
		"docked":
			return ("Melting the ice, keeping the iron" if float(h["hold_kg"]) > 0.0 else "Hauler fuelling" if h["ready"] else "Holding still for the hauler") + got
		"down":
			return "Hauler on its way to the rock" + got
		"loading", "below":
			return "Hauler digging, %.0f of %.0f kg" % [float(h["hold_kg"]), float(h["hold_max_kg"])] + got
	return "Hauler coming back with %.0f kg of rock" % float(h["hold_kg"]) + got

## The main engine has burned, and nothing is on its way that would be left behind.
func can_voyage() -> bool:
	return mended() and not burn_waits() and not under_way()

func can_build() -> bool:
	return not building.is_empty() and not building["working"] and not building["done"] and String(building["blocker"]).is_empty()

## The builder has nothing to weld and nobody fetches it any.
func builder_starved() -> bool:
	return building.get("working", false) and not String(building["blocker"]).is_empty() and not hauling.get("ordered", false)

static func builder_line(d: Dictionary) -> String:
	if d["done"]:
		return "The dock is finished"
	if not d["builder"]:
		if float(d["print_share"]) <= 0.0:
			return "Builder waits for iron"
		return "Making a builder, %.0f%%" % (100.0*float(d["print_share"]))
	var which := "piece %d of %d" % [int(d["pieces"]) + 1, int(d["pieces_all"])]
	var t := float(d["piece_s"])
	if t <= 0.0:
		return "Builder waits for iron, %.0f of %.0f kg" % [maxf(float(d["iron_kg"]), 0.0), float(d["piece_kg"])]
	if t < float(d["way_s"]):
		return "Builder taking %s over" % which
	if t < float(d["way_s"]) + float(d["weld_s"]):
		return "Builder welding %s, %.0f%%" % [which, 100.0*(t - float(d["way_s"]))/float(d["weld_s"])]
	return "Builder coming back for the next piece"

static func settled(flight: Dictionary) -> bool:
	return not flight.is_empty() and (flight["velocity_mps"] as Vector3).length() < 0.06

## What to do now, for the middle of the picture. Nothing once the stern is reached.
func order() -> String:
	if info.is_empty() or moored() or held_still():
		return ""
	if mended() and burn_waits():
		return try_engine().left(1).to_upper() + try_engine().substr(1)
	if arriving > 0.0:
		return ""
	if towing():
		return "The hauler has you in tow, and brings you in"
	if adrift():
		return ("The tank is empty. " if float(info["gas_kg"]) <= 0.05 else "The gas is as good as gone. ") + "Press H: your hauler comes and tows you"
	if in_ring:
		return leave_ring().left(1).to_upper() + leave_ring().substr(1)
	if jose.on:
		return jose.line(self)
	if whole() and at_rock():
		return ""
	if plotted():
		return advice().left(1).to_upper() + advice().substr(1)
	if latched() and not whole():
		return "The latches draw you together"
	if docking():
		return "The flight computer backs you onto the break. Any key takes the controls back"
	if can_dock():
		return DOCK_WORDS
	return "Hold Space to stop beside it" if arrived() else advice().left(1).to_upper() + advice().substr(1)

const DOCK_WORDS := "Press G: the flight computer joins you to your stern"

func can_dock() -> bool:
	return not docking() and bool(info.get("stern_found", false)) and settled(info) and String(info.get("dock_blocker", "-")).is_empty()

## How fast it is sensible to come in from here.
func brisk() -> float:
	return clampf(gap()*0.06, 0.4, 12.0) if whole() else clampf(to_break().length()*0.04, 0.25, 4.0)

## One plain instruction, for the view and for the NEXT card. It stands until it is
## done, so that nobody has to tap a key at the edge of a limit.
func advice() -> String:
	if towing():
		return "watch"
	if adrift():
		return "press H: your hauler comes and tows you"
	if said == "" and not info.is_empty():
		_think()
	return said

## Onto the road: the nose along it, then the engine until the ship is fast enough.
func _take_road() -> void:
	var to := bearing(to_goal())
	var rate: Vector3 = (info["rate_rps"] as Vector3)*rad_to_deg(1.0)
	# How far each turn still carries it once it is told to stop.
	var swing := Vector2(rate.z*absf(rate.z), -rate.y*absf(rate.y))/(2.0*(BODY_TURN_DPS2 if moved() else WHOLE_TURN_DPS2))
	var ahead := to - swing
	var along := float(voyage["along_mps"])
	var across := float(voyage["across_mps"])
	var was := doing
	doing = "push"
	if float(info["gas_kg"]) <= 0.0:
		doing = "empty"
	elif speed() > 0.3 and was == "stop" or across > 1.5 and across > 0.8*float(voyage["true_share"])*maxf(along, 0.0) or along < -0.5:
		doing = "stop"
	elif absf(to.x) > (2.0 if was == "turn" else 5.0) and ahead.x*to.x > 0.0:
		doing = "turn"
	elif absf(to.y) > (2.0 if was == "tip" else 5.0) and ahead.y*to.y > 0.0:
		doing = "tip"
	elif Vector2(rate.y, rate.z).length() > (0.5 if was == "still" else 2.0):
		doing = "still"
	match doing:
		"empty":
			said = "press J and forget the road: the tank is empty"
		"stop":
			said = "hold Space to stop: the ship slides off the road"
		"turn":
			said = "hold %s to turn %s %.0f° onto the road" % ["A" if to.x > 0.0 else "D", "left" if to.x > 0.0 else "right", absf(to.x)]
		"tip":
			said = "hold the %s arrow to tip the nose %s %.0f° onto the road" % ["up" if to.y > 0.0 else "down", "up" if to.y > 0.0 else "down", absf(to.y)]
		"still":
			said = "let go: the turn stops by itself" if info["scheme"] == "flight-assist" else "hold %s to stop the turn" % (("D" if rate.z > 0.0 else "A") if absf(rate.z) > absf(rate.y) else "the up arrow" if rate.y > 0.0 else "the down arrow")
		_:
			said = "hold W: %.0f of %.0f m/s" % [maxf(along, 0.0), ceilf(float(voyage["burn_mps"]))]

func _think() -> void:
	if plotted():
		_take_road()
		return
	if to_old and before_trace():
		_look_closely()
		return
	var to := bearing(to_goal())
	var way := closing()
	# Speed that does not lead there, as the hull feels it: y to its left, z up.
	var off := Basis(info["attitude"] as Quaternion).inverse()*((info["velocity_mps"] as Vector3) - to_goal().normalized()*way)
	var sideways := Vector2(off.y, off.z).length()
	var limit := maxf(0.12, way*0.08)
	var was := doing
	# A turn carries on after the key is let go, so it has to end early.
	var rate: Vector3 = (info["rate_rps"] as Vector3)*rad_to_deg(1.0)
	var assisted: bool = info["scheme"] == "flight-assist"
	var ahead := Vector2(to.x - rate.z*TURN_LEAD_S, to.y + rate.y*TURN_LEAD_S)
	doing = "coast"
	if float(info["gas_kg"]) <= 0.0:
		doing = "empty"
	elif (gap() < 12.0 if whole() else to_break().length() < 4.6) and speed() > 0.05:
		doing = "stop"
	elif way > brisk()*(1.05 if was == "slow" else 1.7) or way > 0.5 and stopping_m() > gap()*(0.8 if was == "slow" else 1.0):
		doing = "slow"
	elif way > -0.2 and sideways > limit*(0.4 if was == "drift" else 1.0) and (not assisted or sideways > limit*3.0):
		doing = "drift"
	elif not assisted and Vector2(rate.y, rate.z).length() > (0.5 if was == "still" else 3.0) and (was == "still" or ahead.x*to.x <= 0.0 and absf(rate.z) > 1.0 or ahead.y*to.y <= 0.0 and absf(rate.y) > 1.0):
		doing = "still"
	elif absf(to.x) > (1.0 if was == "turn" else 6.0) and (was != "turn" or ahead.x*to.x > 0.0):
		doing = "turn"
	elif absf(to.y) > (1.0 if was == "tip" else 6.0) and (was != "tip" or ahead.y*to.y > 0.0):
		doing = "tip"
	elif way < brisk()*(0.95 if was == "push" else 0.6):
		doing = "push"
	match doing:
		"empty":
			said = "the tank is empty: coast"
		"stop":
			said = "hold Space to stop beside it"
		"slow":
			said = "too fast: hold Space to slow down to %.1f m/s" % brisk()
		"drift":
			if absf(off.y) > absf(off.z):
				said = "hold %s to stop drifting %s" % (["C", "left"] if off.y > 0.0 else ["Z", "right"])
			else:
				said = "hold %s to stop drifting %s" % (["F", "up"] if off.z > 0.0 else ["R", "down"])
		"still":
			said = "hold %s to stop the turn" % (("D" if rate.z > 0.0 else "A") if absf(rate.z) > absf(rate.y) else "the up arrow" if rate.y > 0.0 else "the down arrow")
		"turn":
			said = "hold %s to turn %s %.0f°" % ["A" if to.x > 0.0 else "D", "left" if to.x > 0.0 else "right", absf(to.x)]
		"tip":
			said = "hold the %s arrow to tip the nose %s %.0f°" % ["up" if to.y > 0.0 else "down", "up" if to.y > 0.0 else "down", absf(to.y)]
		"push":
			said = "hold W until you close at %.1f m/s" % brisk()
		_:
			said = "let go and coast"

class Marks extends Control:
	## A bracket round the stern, or an arrow at the edge toward it; a ring where the probe
	## is really heading; and one line that says what to do.
	const COOL := Color(0.60, 0.84, 0.93, 0.95)
	const WARM := Color(0.96, 0.76, 0.42, 0.95)
	var flight: Node3D
	var host: Node
	## Where its place lies, as from behind the module: the dot has to come into the small ring.
	func _sights(at: Vector2, tug: RefCounted) -> void:
		const WIDE := 62.0
		const GOOD := Color(0.55, 1.0, 0.68, 0.95)
		var off: Vector3 = tug.info["at_m"]
		var tint := GOOD if tug.lined_up() else WARM
		draw_circle(at, WIDE, Color(0.03, 0.05, 0.07, 0.62))
		draw_arc(at, WIDE, 0.0, TAU, 64, Color(COOL, 0.6), 1.5, true)
		draw_arc(at, 13.0, 0.0, TAU, 32, tint, 2.0, true)
		for way in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			draw_line(at + way*18.0, at + way*(WIDE - 6.0), Color(COOL, 0.28), 1.0, true)
		# Near the middle a little counts for much, far out it only has to show the way.
		var flat := Vector2(-off.x, off.y)
		var far := flat.length()
		var out := 13.0*far/float(tug.info["latch_m"]) if far < float(tug.info["latch_m"]) else 13.0 + (WIDE - 20.0)*(1.0 - exp(-(far - float(tug.info["latch_m"]))/3.5))
		draw_circle(at + (flat.normalized()*out if far > 0.001 else Vector2.ZERO), 5.0, tint)
		# How fast it goes in, against what the latches stand.
		var fast := -(tug.info["velocity_mps"] as Vector3).z
		var most := float(tug.info["latch_mps"])
		_words(at + Vector2(0, WIDE + 16.0), "%.1f m   %.1f m/s" % [off.z, maxf(fast, 0.0)], WARM if fast > most and off.z < 8.0 else COOL, 13)

	func _draw() -> void:
		if host == null or flight.info.is_empty() or flight.since < 1.0:
			return
		var camera: Camera3D = host.camera
		var area: Rect2 = host.markers.feed_rect()
		var scale := area.size/Vector2(host.feed.size)
		var seen := area.intersection(Rect2(Vector2.ZERO, size - Vector2(0, 96)))
		var middle := area.get_center()
		if flight.child_view():
			draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 1.0 - flight.child.opened()))
			_words(Vector2(middle.x, seen.position.y + 44.0), "SEEN BY %s" % String(flight.heir()["name"]).to_upper(), COOL, 13)
			return
		if flight.eye_opened() < 1.0:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 1.0 - flight.eye_opened()))
			return
		if flight.craft_view():
			_craft(camera, area, scale, seen, middle)
			return
		if flight.tug_view():
			var at_it: bool = flight.tug.flying()
			_words(Vector2(middle.x, seen.position.y + 44.0), "AT THE CONTROLS OF THE TUG" if at_it else "IN ITS PLACE", COOL if at_it else Color(0.55, 1.0, 0.68, 0.95), 13)
			if at_it:
				_sights(Vector2(seen.end.x - 96.0, seen.position.y + 96.0), flight.tug)
			return
		if flight.foot_view():
			_words(Vector2(middle.x, seen.position.y + 44.0), "AT THE WHEEL OF DIGGER %d" % (flight.wheel.which() + 1) if flight.wheel.driving() else "SEEN FROM THE FOOT OF THE DOCK", COOL, 13)
			return
		if flight.far_view():
			_words(Vector2(middle.x, seen.position.y + 44.0), "SEEN FROM A SURVEY PROBE", COOL, 13)
			return
		if flight.hauler_view():
			_words(Vector2(middle.x, seen.position.y + 44.0), "THE HAULER AT WORK", COOL, 13)
			return
		if flight.center_view():
			_words(Vector2(middle.x, seen.position.y + 44.0), "THE CONTROL CENTER", COOL, 13)
			return
		if flight.yard_view():
			if flight.yard_aside < 0.5:
				_words(Vector2(middle.x, seen.position.y + 44.0), flight.yard_title(), COOL, 13)
			return
		if flight.rock_view():
			_words(Vector2(middle.x, seen.position.y + 44.0), "SEEN FROM THE ROCK" if not flight.great_view() else "SEEN FROM BEHIND YOUR DOCK", COOL, 13)
			if flight.great_view():
				_great(camera, area, scale, seen)
			return
		if flight.stern_view():
			_words(Vector2(middle.x, seen.position.y + 44.0), "SEEN FROM YOUR STERN", COOL, 13)
			_order(seen, middle)
			return
		if flight.moored() or flight.held_still() and not (flight.under_way() and flight.in_sight()):
			return
		if flight.in_ring:
			_order(seen, middle)
			return
		if flight.plotted():
			_road(camera, area, scale, seen, middle)
			_order(seen, middle)
			return
		var there: Node3D = flight.aft if not flight.whole() else flight.rock if flight.goal_place() < 0 else flight.ground
		var at: Vector3 = there.global_position
		if flight.to_old:
			at = flight.origin + flight.axes*((flight.info["pivot_m"] as Vector3) + flight.to_goal())
		var far := camera.global_position.distance_to(at)
		var words := "%s  %.0f m" % ["YOUR STERN" if not flight.whole() else "ROCK" if flight.goal_place() < 0 else flight.name_of(flight.goal_place()).trim_prefix("the ").to_upper(), maxf(flight.gap(), 0.0)]
		if flight.to_old:
			words = "%s  %.0f m" % ["THE OLD WRECKS" if flight.to_goal().length() > 130.0 else "LOOK HERE", flight.to_goal().length()]
		elif flight.at_old() and not flight.old["all"]:
			_not_rock(camera, area, scale, seen)
		_great(camera, area, scale, seen)
		var behind := camera.is_position_behind(at)
		var spot := area.position + camera.unproject_position(at)*scale if not behind else Vector2(-1, -1)
		if not behind and seen.grow(-30.0).has_point(spot):
			var half := maxf(area.size.y*0.5*(flight.half_across() if flight.whole() else 3.6)/(far*tan(deg_to_rad(camera.fov)*0.5)), 14.0)
			# Up close the thing itself is plain to see.
			if half < seen.size.y*0.22:
				var leg := minf(half*0.35, 14.0)
				for x in [-1.0, 1.0]:
					for y in [-1.0, 1.0]:
						var corner: Vector2 = spot + Vector2(x, y)*half
						draw_line(corner, corner - Vector2(x*leg, 0), COOL, 1.5, true)
						draw_line(corner, corner - Vector2(0, y*leg), COOL, 1.5, true)
				_words(spot - Vector2(0, half + 10.0), words, COOL, 13)
		else:
			var local := camera.global_basis.inverse()*(at - camera.global_position)
			_arrow(seen, Vector2(local.x, -local.y), words)
		# Where it is really going, which is not always where it points.
		if flight.speed() > 0.15:
			var going: Vector3 = camera.global_position + (flight.axes*(flight.info["velocity_mps"] as Vector3)).normalized()*50.0
			if not camera.is_position_behind(going):
				var ring := area.position + camera.unproject_position(going)*scale
				draw_arc(ring, 9.0, 0.0, TAU, 28, WARM, 1.5, true)
				for a in [0.0, PI, -PI*0.5]:
					draw_line(ring + Vector2.from_angle(a)*9.0, ring + Vector2.from_angle(a)*16.0, WARM, 1.5, true)
		draw_line(middle - Vector2(7, 0), middle + Vector2(7, 0), Color(COOL, 0.45), 1.0, true)
		draw_line(middle - Vector2(0, 7), middle + Vector2(0, 7), Color(COOL, 0.45), 1.0, true)
		_pointer(area, middle)
		_order(seen, middle)
	## A ship of the player's own: the way to the next hoop, where it is going, and what the pointer asks.
	func _craft(camera: Camera3D, area: Rect2, scale: Vector2, seen: Rect2, middle: Vector2) -> void:
		var fleet: Node3D = flight.fleet
		if fleet.flash > 0.0:
			draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.72, 0.30, 0.16*minf(1.0, fleet.flash*2.0)))
		_words(Vector2(middle.x, seen.position.y + 44.0), "FLYING %s" % fleet.named(fleet.which()).to_upper(), COOL, 13)
		var gate := int(fleet.wheel["gate"])
		var at: Vector3 = fleet.global_transform*(fleet.wheel["gate_m"][gate] as Vector3) if gate >= 0 else flight.rock.global_position if flight.rock != null else Vector3.ZERO
		var words := "%s  %.0f m" % ["HOOP" if gate >= 0 else "ROCK", ((fleet.wheel["gate_m"][gate] as Vector3) - (fleet.mine()["position_m"] as Vector3)).length() if gate >= 0 else maxf(0.0, float(fleet.mine()["far_m"]) - 20.0)]
		var spot := area.position + camera.unproject_position(at)*scale if not camera.is_position_behind(at) else Vector2(-1, -1)
		if spot.x >= 0.0 and seen.grow(-30.0).has_point(spot):
			if gate >= 0:
				_words(spot, words, WARM, 13)
		else:
			var local := camera.global_basis.inverse()*(at - camera.global_position)
			_arrow(Rect2(seen.position + Vector2(0, 40), seen.size - Vector2(0, 40)), Vector2(local.x, -local.y), words)
		if fleet.speed() > 0.3:
			var going: Vector3 = camera.global_position + (flight.axes*(fleet.mine()["velocity_mps"] as Vector3)).normalized()*50.0
			if not camera.is_position_behind(going):
				var ring := area.position + camera.unproject_position(going)*scale
				draw_arc(ring, 9.0, 0.0, TAU, 28, WARM, 1.5, true)
				for a in [0.0, PI, -PI*0.5]:
					draw_line(ring + Vector2.from_angle(a)*9.0, ring + Vector2.from_angle(a)*16.0, WARM, 1.5, true)
		_pointer(area, middle)
		_great(camera, area, scale, seen)
		var order: String = fleet.order()
		if order != "":
			_words(Vector2(middle.x, seen.position.y + seen.size.y*0.86), order, Color(0.93, 0.95, 0.96), 20)
	func _pointer(area: Rect2, middle: Vector2) -> void:
		if flight.aim != null:
			var rim: float = area.size.y*0.36
			var tip: Vector2 = middle + (flight.aim as Vector2)*rim
			draw_arc(middle, rim, 0.0, TAU, 72, Color(COOL, 0.22), 1.0, true)
			draw_line(middle, tip, Color(COOL, 0.55), 1.5, true)
			draw_circle(tip, 4.0, COOL)
	## The name of a great ship, and the way to one that the player has not seen yet.
	func _great(camera: Camera3D, area: Rect2, scale: Vector2, seen: Rect2) -> void:
		for hull in flight.great_ships:
			if not hull.is_visible_in_tree():
				continue
			var at: Vector3 = hull.global_position
			var far := camera.global_position.distance_to(at)
			if far < 1600.0:
				continue                 # right beside it the picture says it
			var words := "%s  %.1f km" % [String(hull.get_meta("called")).to_upper(), far/1000.0]
			var spot := area.position + camera.unproject_position(at)*scale if not camera.is_position_behind(at) else Vector2(-1, -1)
			if spot.x >= 0.0 and seen.grow(-30.0).has_point(spot):
				hull.set_meta("met", true)
				var tall := 900.0/camera.global_position.distance_to(at)/tan(deg_to_rad(camera.fov*0.5))*area.size.y*0.5
				_words(spot + Vector2(0, tall + 18.0), words, Color(COOL, 0.8), 13)
			elif not hull.get_meta("met") or flight.craft_view():
				var local := camera.global_basis.inverse()*(at - camera.global_position)
				_arrow(seen, Vector2(local.x, -local.y), words)
		_mouth(camera, area, scale, seen)
	## The way into a hall of the great ship, for a ship that is flown.
	func _mouth(camera: Camera3D, area: Rect2, scale: Vector2, seen: Rect2) -> void:
		var d: Dictionary = flight.fleet.mine() if flight.craft_view() else {}
		if not d.has("mouth_m") or d.has("hall") or float(d["mouth_off_m"]) > 1700.0:
			return
		var at: Vector3 = flight.fleet.global_transform*(d["mouth_m"] as Vector3)
		var words := "A HALL  %.0f m" % float(d["mouth_off_m"])
		var spot := area.position + camera.unproject_position(at)*scale if not camera.is_position_behind(at) else Vector2(-1, -1)
		if spot.x >= 0.0 and seen.grow(-30.0).has_point(spot):
			var wide := clampf(50.0/camera.global_position.distance_to(at)/tan(deg_to_rad(camera.fov*0.5))*area.size.y*0.5, 9.0, 260.0)
			for x in [-1.0, 1.0]:
				for y in [-1.0, 1.0]:
					var corner := spot + Vector2(x*wide, y*wide*0.6)
					draw_line(corner, corner - Vector2(x*minf(14.0, wide*0.5), 0), Color(WARM, 0.9), 2.0, true)
					draw_line(corner, corner - Vector2(0, y*minf(14.0, wide*0.5)), Color(WARM, 0.9), 2.0, true)
			_words(spot - Vector2(0, wide*0.6 + 12.0), words, WARM, 13)
		else:
			var local := camera.global_basis.inverse()*(at - camera.global_position)
			_arrow(seen, Vector2(local.x, -local.y), words)
	## Something else hangs above this ground. A quiet mark: nobody has to go there.
	func _not_rock(camera: Camera3D, area: Rect2, scale: Vector2, seen: Rect2) -> void:
		var at: Vector3 = flight.old_ones.global_position
		if camera.global_position.distance_to(at) < 150.0:
			return      # right beside them the picture says it
		var words := "%s  %.0f m" % ["TWO OLD WRECKS" if int(flight.old["known"]) > 0 else "NOT ROCK", camera.global_position.distance_to(at)]
		var spot := area.position + camera.unproject_position(at)*scale if not camera.is_position_behind(at) else Vector2(-1, -1)
		if spot.x >= 0.0 and seen.grow(-30.0).has_point(spot):
			draw_arc(spot, 46.0, 0.0, TAU, 48, Color(WARM, 0.55), 1.5, true)
			_words(spot - Vector2(0, 58.0), words, WARM, 13)
		else:
			var local := camera.global_basis.inverse()*(at - camera.global_position)
			_arrow(seen, Vector2(local.x, -local.y), words)
	## Where to point: three rings that open toward the player, and how fast it already goes.
	func _road(camera: Camera3D, area: Rect2, scale: Vector2, seen: Rect2, middle: Vector2) -> void:
		var way: Vector3 = (flight.axes*(flight.voyage["road"] as Vector3)).normalized()
		var at := camera.global_position + way*2000.0
		var share := clampf(float(flight.voyage["along_mps"])/float(flight.voyage["burn_mps"]), 0.0, 1.0)
		var words := "TO %s" % String(flight.name_of(flight.goal_place())).trim_prefix("the ").to_upper()
		var spot := area.position + camera.unproject_position(at)*scale if not camera.is_position_behind(at) else Vector2(-1, -1)
		if spot.x >= 0.0 and seen.grow(-30.0).has_point(spot):
			for r in [16.0, 24.0, 34.0]:
				draw_arc(spot, r, 0.0, TAU, 48, Color(COOL, 0.85 - r*0.018), 1.5, true)
			if share > 0.0:
				draw_arc(spot, 42.0, -PI*0.5, -PI*0.5 + TAU*share, 64, WARM, 3.0, true)
			_words(spot - Vector2(0, 54.0), words, COOL, 13)
		else:
			var local := camera.global_basis.inverse()*way
			_arrow(seen, Vector2(local.x, -local.y), words)
		draw_line(middle - Vector2(7, 0), middle + Vector2(7, 0), Color(COOL, 0.45), 1.0, true)
		draw_line(middle - Vector2(0, 7), middle + Vector2(0, 7), Color(COOL, 0.45), 1.0, true)
	func _arrow(seen: Rect2, flat: Vector2, words: String) -> void:
		var way := flat.normalized() if flat.length() > 0.01 else Vector2.RIGHT
		var room := seen.size*0.5 - Vector2(40, 60)
		var edge := seen.get_center() + way*minf(room.x/maxf(absf(way.x), 0.001), room.y/maxf(absf(way.y), 0.001))
		var side := way.orthogonal()
		draw_colored_polygon(PackedVector2Array([edge + way*18.0, edge - way*4.0 + side*11.0, edge - way*4.0 - side*11.0]), COOL)
		_words(edge - way*Vector2(90, 34), words, COOL, 13)
	func _order(seen: Rect2, middle: Vector2) -> void:
		var order: String = flight.order()
		if order != "" and flight.since > flight.HAND_OVER_S:
			_words(Vector2(middle.x, seen.position.y + seen.size.y*0.86), order, WARM if order.begins_with("Too fast") else Color(0.93, 0.95, 0.96), 20)
	## Centred on the point.
	func _words(at: Vector2, text: String, tone: Color, tall: int) -> void:
		var font := get_theme_default_font()
		var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x
		var from := Vector2(roundf(at.x - wide*0.5), roundf(at.y))
		draw_rect(Rect2(from + Vector2(-tall*0.5, -tall*1.08), Vector2(wide + tall, tall*1.5)), Color(0.02, 0.05, 0.07, 0.62))
		draw_string(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, tone)
