extends Node3D
## Free flight in orbit (docs/FREE_FLIGHT_MK1.md): the player's keys, the view through the
## probe's own eye, the other half of the probe to fly to, and marks for where it is and
## where the probe is really going. Native does the flying; this only asks and shows.
const AftHull := preload("res://earned_eye/aft_hull.gd")

## Which axis a key asks for: [push or turn, axis, sign]. Body axes: x forward, y left, z up.
const KEYS := {
	KEY_W:["push", 0, 1.0], KEY_S:["push", 0, -1.0],
	KEY_Z:["push", 1, 1.0], KEY_C:["push", 1, -1.0],
	KEY_R:["push", 2, 1.0], KEY_F:["push", 2, -1.0],
	KEY_A:["turn", 2, 1.0], KEY_LEFT:["turn", 2, 1.0], KEY_D:["turn", 2, -1.0], KEY_RIGHT:["turn", 2, -1.0],
	KEY_UP:["turn", 1, -1.0], KEY_DOWN:["turn", 1, 1.0],
	KEY_Q:["turn", 0, -1.0], KEY_E:["turn", 0, 1.0]}
const HAND_OVER_S := 4.0
const TURN_LEAD_S := 0.8

var held: Dictionary = {}
var info: Dictionary = {}
var axes := Basis.IDENTITY       # flight axes in the world: ahead, left, up
var origin := Vector3()          # where flight position 0 is drawn
var aft: Node3D
var marks: Control
var said := ""                   # what to do now, and which kind of thing it is
var doing := ""
var since := 0.0                 # seconds the player has had the controls
var from_stern := false          # joined: the player looks through the other half's eye
var passed := 0.0                # seconds since the last picture
var admired := 0.0               # 0..1: the joined probe moves aside for the card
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
		held[code] = true
	else:
		held.erase(code)
	return true

func let_go() -> void:
	held.clear()

## What the held keys ask for: [push, turn, brake]. Opposite keys cancel out.
static func wanted(keys: Dictionary) -> Array:
	var ask := {"push":Vector3.ZERO, "turn":Vector3.ZERO}
	for code in keys:
		if code in KEYS:
			var k: Array = KEYS[code]
			ask[k[0]][k[1]] = clampf(ask[k[0]][k[1]] + k[2], -1.0, 1.0)
	return [ask["push"], ask["turn"], keys.has(KEY_SPACE)]

func steer(sim: Object) -> void:
	var ask := wanted(held)
	sim.fly(ask[0], ask[1], ask[2])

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
			admired = 0.0
			said = ""
			doing = ""
			let_go()
			hide()
			marks.hide()
		return at
	if aft == null:
		aft = AftHull.new()
		add_child(aft)
	if info.is_empty():
		axes = axes_for(ahead)
		show()
		marks.show()
	info = flight
	said = ""
	since += delta
	passed = delta
	origin = at
	var along: Vector3 = axes*(info["stern_axis"] as Vector3)
	aft.global_transform = Transform3D(Basis.looking_at(-along, Vector3.UP), origin + axes*(info["stern_m"] as Vector3))
	marks.queue_redraw()
	return origin + axes*(info["position_m"] as Vector3)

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

## While the halves come together the picture is the stern's: it has an eye of its own, and
## the probe comes in backwards. Joined, the player picks.
func stern_view() -> bool:
	return docking() or latched() and not docked() or docked() and (from_stern or admired > 0.0)

func stern_eye() -> Transform3D:
	var at: Vector3 = aft.global_transform*STERN_EYE
	return Transform3D(Basis.looking_at(aft.global_transform*Vector3(0.0, -0.05, lerpf(-4.35, -2.75, admired)) - at, aft.global_basis.y), at)

## The torn end of the stern, from the probe, in flight axes.
func to_break() -> Vector3:
	return (info["stern_m"] as Vector3) - (info["stern_axis"] as Vector3)*float(info["stern_half_length_m"]) - (info["position_m"] as Vector3)

func speed() -> float:
	return (info["velocity_mps"] as Vector3).length()

## How fast the gap closes; negative when it opens.
func closing() -> float:
	return (info["velocity_mps"] as Vector3).dot(to_break().normalized())

func spinning() -> float:
	return rad_to_deg((info["rate_rps"] as Vector3).length())

## Where a flight-axes direction lies from the way the hull points: degrees left and up.
func bearing(way: Vector3) -> Vector2:
	var seen := Basis(info["attitude"] as Quaternion).inverse()*way
	return Vector2(rad_to_deg(atan2(seen.y, seen.x)), rad_to_deg(atan2(seen.z, Vector2(seen.x, seen.y).length())))

## Metres it still travels if the brake is held from now, with room to spare.
func stopping_m() -> float:
	return speed()*speed()/(2.0*0.14) + speed()*1.0

## The readings, for the line under the picture.
func prompt() -> String:
	if docked():
		var left := float(info["stern_gas_kg"])
		return "Joined to your stern.   %.0f kg of gas on board%s" % [float(info["gas_kg"]), ",   %.0f kg still coming over" % left if left > 0.5 else ""]
	if latched():
		return "The latches have hold."
	var way := closing()
	var text := "Stern %.1f m, " if docking() else "Stern %.0f m, "
	text = text % maxf(float(info["stern_gap_m"]), 0.0)
	text += "closing at %.1f m/s" % way if way > 0.05 else "falling behind at %.1f m/s" % -way if way < -0.05 else "holding still" if speed() < 0.05 else "passing at %.1f m/s" % speed()
	return text + "   %.1f kg of gas" % float(info["gas_kg"])

static func settled(flight: Dictionary) -> bool:
	return not flight.is_empty() and (flight["velocity_mps"] as Vector3).length() < 0.06

## What to do now, for the middle of the picture. Nothing once the stern is reached.
func order() -> String:
	if info.is_empty() or docked():
		return ""
	if latched():
		return "The latches draw you together"
	if docking():
		return "The flight computer backs you onto the break. Any key takes the controls back"
	if can_dock():
		return DOCK_WORDS
	return "Hold Space to stop beside it" if info.get("stern_found", false) else advice().left(1).to_upper() + advice().substr(1)

const DOCK_WORDS := "Press G: the flight computer joins you to your stern"

func can_dock() -> bool:
	return not docking() and bool(info.get("stern_found", false)) and settled(info) and String(info.get("dock_blocker", "-")).is_empty()

## How fast it is sensible to come in from here.
func brisk() -> float:
	return clampf(to_break().length()*0.04, 0.25, 4.0)

## One plain instruction, for the view and for the NEXT card. It stands until it is
## done, so that nobody has to tap a key at the edge of a limit.
func advice() -> String:
	if said == "" and not info.is_empty():
		_think()
	return said

func _think() -> void:
	var to := bearing(to_break())
	var way := closing()
	# Speed that does not lead there, as the hull feels it: y to its left, z up.
	var off := Basis(info["attitude"] as Quaternion).inverse()*((info["velocity_mps"] as Vector3) - to_break().normalized()*way)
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
	elif to_break().length() < 4.6 and speed() > 0.05:
		doing = "stop"
	elif way > brisk()*(1.05 if was == "slow" else 1.7) or way > 0.5 and stopping_m() > float(info["stern_gap_m"])*(0.8 if was == "slow" else 1.0):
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
			said = "press B to go back to the basin, just before the launch"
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
	func _draw() -> void:
		if host == null or flight.info.is_empty() or flight.since < 1.0:
			return
		var camera: Camera3D = host.camera
		var area: Rect2 = host.markers.feed_rect()
		var scale := area.size/Vector2(host.feed.size)
		var seen := area.intersection(Rect2(Vector2.ZERO, size - Vector2(0, 96)))
		var middle := area.get_center()
		if flight.stern_view():
			_words(Vector2(middle.x, seen.position.y + 44.0), "SEEN FROM YOUR STERN", COOL, 13)
			_order(seen, middle)
			return
		if flight.docked():
			return
		var at: Vector3 = flight.aft.global_position
		var far := camera.global_position.distance_to(at)
		var words := "YOUR STERN  %.0f m" % maxf(float(flight.info["stern_gap_m"]), 0.0)
		var behind := camera.is_position_behind(at)
		var spot := area.position + camera.unproject_position(at)*scale if not behind else Vector2(-1, -1)
		if not behind and seen.grow(-30.0).has_point(spot):
			var half := maxf(area.size.y*0.5*3.6/(far*tan(deg_to_rad(camera.fov)*0.5)), 14.0)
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
			var flat := Vector2(local.x, -local.y)
			var way := flat.normalized() if flat.length() > 0.01 else Vector2.RIGHT
			var room := seen.size*0.5 - Vector2(40, 60)
			var edge := seen.get_center() + way*minf(room.x/maxf(absf(way.x), 0.001), room.y/maxf(absf(way.y), 0.001))
			var side := way.orthogonal()
			draw_colored_polygon(PackedVector2Array([edge + way*18.0, edge - way*4.0 + side*11.0, edge - way*4.0 - side*11.0]), COOL)
			_words(edge - way*Vector2(90, 34), words, COOL, 13)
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
		_order(seen, middle)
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
