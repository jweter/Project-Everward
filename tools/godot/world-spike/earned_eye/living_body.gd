extends RefCounted
## The player in a body made like one of the animals (docs/LIVING_WORLD_MK2.md): the picture from
## behind it or out of its eyes, what they say and what you say, and what to do next. How it moves
## and what they make of it is native (living_bodies.hpp).
const Look := preload("res://earned_eye/interface_theme.gd")
const Notes := preload("res://earned_eye/living_notes.gd")
const EACH := 12
## How far behind its body the eye hangs, and how high over it.
const BEHIND := {"drifter":Vector2(11.0, 2.0), "table":Vector2(8.5, 2.4), "ribbon":Vector2(4.6, 0.9), "plume":Vector2(2.3, 0.9), "crab":Vector2(1.25, 0.42), "kite":Vector2(8.5, 2.9), "longback":Vector2(38.0, 9.0)}
## From inside: how far ahead of its middle, and how high, the eyes sit.
const EYES := {"drifter":Vector2(0.0, -0.9), "table":Vector2(0.95, 2.45), "ribbon":Vector2(1.15, 0.05), "plume":Vector2(0.12, 0.36), "crab":Vector2(0.20, 0.13), "kite":Vector2(0.9, 0.05), "longback":Vector2(17.5, 1.2)}
const MOVES := {"walk":"walks", "swim":"swims", "hover":"floats", "glide":"glides"}

var v: Node
var inside := false             # out of its own eyes
var at := Vector3.ZERO          # the camera, following
var turned := 0.0
var bank := 0.0
var aside := 0.0                # how far round it the eye went, to see past trees
var before := Vector2(1.0, 0.0) # how whole it was, and its yaw
var lost := 0
var fresh := true

func _init(view: Node) -> void:
	v = view

func on() -> bool:
	return v.info.has("body")

func body() -> Dictionary:
	return v.info["body"]

func kind() -> String:
	return Notes.KINDS[int(v.info["in_body"])]

func note() -> Dictionary:
	return v.info["notes"][kind()]

func accepted() -> bool:
	return float(note()["kin"]) >= 1.0

func enter() -> void:
	fresh = true
	inside = false
	bank = 0.0

# --- the picture ---

## The numbers of one more animal: the player.
func numbers() -> PackedFloat32Array:
	var q := body()
	var p: Vector3 = q["at"]
	var k := kind()
	var open := 1.0 if not k in ["table", "plume"] else 1.0 - 0.65*float(q["own_pulse"])
	return PackedFloat32Array([float(v.info["in_body"]), 0.0 if inside else 1.0, p.x, p.y, p.z, q["yaw"], absf(q["mps"]), open, maxf(float(q["own_pulse"]), 0.40 if k in ["drifter", "ribbon"] else 0.0), 0.0, 0.0, 0.0])

func turned_to() -> Basis:
	var q := body()
	return Basis(Vector3.UP, q["yaw"])*Basis(Vector3(0, 0, 1), float(q["tip"]))*Basis(Vector3.RIGHT, bank)

func camera(eye: Camera3D, gaze: Vector2, zoomed: bool, delta: float) -> void:
	var q := body()
	var k := kind()
	var p: Vector3 = q["at"]
	var yaw := float(q["yaw"])
	var spin := wrapf(yaw - before.y, -PI, PI)/maxf(delta, 0.001)
	bank = lerpf(bank, clampf(-spin*0.8, -0.8, 0.8) if String(q["move"]) in ["glide", "swim"] and k != "longback" else 0.0, 1.0 - exp(-delta*3.0))
	before.y = yaw
	if fresh:
		turned = yaw
	turned += wrapf(yaw - turned, -PI, PI)*(1.0 - exp(-delta*(3.0 if k != "longback" else 1.2)))
	eye.near = 0.02 if k in ["crab", "plume"] else 0.08
	if inside:
		var see: Vector2 = EYES[k]
		eye.basis = Basis.from_euler(Vector3(gaze.y + float(q["tip"])*0.8, yaw - PI*0.5 + gaze.x, 0.0))*Basis(Vector3(0, 0, 1), bank*0.35)
		at = p + Vector3(cos(yaw)*see.x, see.y, -sin(yaw)*see.x)
	else:
		var back: Vector2 = BEHIND[k]*(0.55 if zoomed else 1.0)
		var way := turned + gaze.x + aside
		var tip := clampf(gaze.y, -0.9, 0.9)
		var middle := middle_of(p, k)
		var behind := func(a: float) -> Vector3: return middle - Vector3(cos(a)*cos(tip), sin(tip), -sin(a)*cos(tip))*back.x + Vector3(0, back.y, 0)
		var best := 0.0
		var most := -1.0
		if String(q["move"]) == "walk" and k != "crab" and k != "plume":
			for one in [aside, 0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3]:
				var clear := _share(middle, behind.call(turned + gaze.x + one)) - 0.06*absf(one) - (0.10 if one != aside else 0.0)
				if clear > most:
					most = clear
					best = one
		aside = best if fresh else lerpf(aside, best, 1.0 - exp(-delta*2.0))
		var want: Vector3 = behind.call(way if not fresh else turned + gaze.x + aside)
		at = want if fresh else at.lerp(want, 1.0 - exp(-delta*9.0))
		at = _clear(at, String(q["move"]) == "swim")
		eye.look_at_from_position(at, middle + Vector3(0, back.y*0.45, 0), Vector3.UP)
	eye.position = _clear(at if inside else middle_of(p, k).lerp(at, _share(middle_of(p, k), at)), String(q["move"]) == "swim")
	fresh = false

func middle_of(p: Vector3, k: String) -> Vector3:
	return p + Vector3(0, {"table":2.0, "plume":0.3, "crab":0.12}.get(k, 0.0), 0)

## How much of the way from the body out to the eye is free of trees.
func _share(from: Vector3, to: Vector3) -> float:
	var low := Vector2(minf(from.x, to.x), minf(from.z, to.z)) - Vector2(7, 7)
	var trees: PackedFloat32Array = v.host.sim.get_world_trees(Rect2(low, Vector2(absf(from.x - to.x), absf(from.z - to.z)) + Vector2(14, 14)))
	var a := Vector2(from.x, from.z)
	var line := Vector2(to.x, to.z) - a
	var share := 1.0
	for i in range(0, trees.size(), 5):
		var size := trees[i + 3]
		var at_tree := Vector2(trees[i + 1], trees[i + 2])
		var ground: float = v._floor(at_tree)
		if minf(from.y, to.y) > ground + 14.0*size:
			continue
		# Under the roofs only the stem is in the way.
		var wide := (0.8 if int(trees[i]) == 2 or maxf(from.y, to.y) < ground + 2.6*size else 3.6)*size + 0.3
		var along := clampf((at_tree - a).dot(line)/maxf(line.length_squared(), 0.001), 0.0, 1.0)
		var off := (a + line*along).distance_to(at_tree)
		if off < wide and a.distance_to(at_tree) > wide*0.8:
			share = minf(share, maxf(0.45, along - sqrt(maxf(wide*wide - off*off, 0.0))/maxf(line.length(), 0.001)))
	return share

## Never in the ground, and never half in the water: from under it one sees another world.
func _clear(p: Vector3, wet: bool) -> Vector3:
	var room := 0.05 if kind() in ["crab", "plume"] else 0.35
	var floor_y: float = v._floor(Vector2(p.x, p.z))
	p.y = maxf(p.y, floor_y + room)
	if wet and p.y > -0.22 and floor_y < -0.6:
		p.y = -0.22 if body()["at"].y < -0.6 else maxf(p.y, 0.28)
	elif absf(p.y) < 0.12 and floor_y < 0.0:
		p.y = 0.12
	return p

# --- what happened ---

func news(info: Dictionary) -> String:
	if int(info["lost"]) > lost:
		lost = int(info["lost"])
		return "The picture is gone, and so is that body. You are not: you never left the ship. The lander makes another."
	lost = int(info["lost"])
	return ""

# --- words ---

func line() -> String:
	var q := body()
	var them: String = Notes.MANY[kind()]
	if float(v.info["stoop_s"]) > 2.5:
		return "A knife kite is coming down on you. Hold still."
	if String(q["stopped"]) != "":
		return String(q["stopped"])
	if accepted():
		return "You are one of them."
	if q["calling"]:
		return "They call. Count."
	if q["listening"]:
		return "They wait for you: once for each time they called."
	if float(q["doubt"]) > 0.55:
		return "They are not sure of you." + (" Slower." if float(q["mps"]) > float(q["manner_mps"]) else "")
	if int(q["near"]) >= 0 and float(q["near_m"]) < float(q["reach_m"]):
		return "The %s are all round you." % them if int(q["right"]) > 0 else "They have noticed you."
	return ""

func next() -> Array:
	var q := body()
	var k := kind()
	var them: String = Notes.MANY[k]
	if accepted():
		return ["They took you for one of their own, and %s." % ("open when you do" if k == "plume" else "go where you go"), "go where you like, or press X to go back to your rover"]
	if int(q["near"]) < 0:
		return ["There are no %s here at this time of the year." % them, "look round as long as you like, or press X to go back to your rover"]
	if float(q["near_m"]) > float(q["reach_m"]):
		return ["The nearest %s is %.0f m away, %s." % [Notes.NAMES[k].to_lower(), float(q["near_m"]), side()], "go over to it" + (", and slow down when you are close" if float(q["manner_mps"]) < float(q["best_mps"]) else "")]
	if q["listening"]:
		return ["They called and wait for an answer. A stranger gives the wrong one.", "press U as many times as they called"]
	if q["calling"]:
		return ["They are calling.", "count, and wait until they have finished"]
	return ["You are near enough. Sooner or later one of them calls.", "stay with them, slowly, and wait for it"]

func side() -> String:
	var q := body()
	var to: Vector3 = q["near_at"] - q["at"]
	var off := rad_to_deg(wrapf(atan2(-to.z, to.x) - float(q["yaw"]), -PI, PI))
	var level := " and above you" if to.y > 6.0 and to.y > Vector2(to.x, to.z).length()*0.3 else " and below you" if to.y < -6.0 and -to.y > Vector2(to.x, to.z).length()*0.3 else ""
	return ("straight ahead" if absf(off) < 14.0 else "behind you" if absf(off) > 150.0 else "to the %s" % ("left" if off > 0.0 else "right")) + level

func keys() -> Array:
	var glide := String(body()["move"]) == "glide"
	var out := [["W S", "beat its wings, brake" if glide else "ahead, back"], ["A D", "turn"]]
	if String(body()["move"]) != "walk":
		out.append(["R F", "up, down"])
	out.append_array([["U", "call"], ["V", "from behind" if inside else "its own eyes"], ["Arrows", "look"], ["Z", "closer"], ["X", "back to the rover"], ["N", "field notes"], ["P", "photo mode"], ["Tab", "onboard computer"], ["Esc", "menu"]])
	return out

func phase() -> Array:
	var q := body()
	var p: Vector3 = q["at"]
	var where := "%.0f M UP" % maxf(p.y - maxf(0.0, v._floor(Vector2(p.x, p.z))), 0.0) if String(q["move"]) in ["hover", "glide"] else "%.0f M DOWN" % -p.y if String(q["move"]) == "swim" else ""
	var out := ["IN THE BODY OF A " + Notes.NAMES[kind()].to_upper(), v.date()]
	if where != "":
		out.append(where)
	out.append("%.1f M/S" % absf(float(q["mps"])))
	if float(q["whole"]) < 0.995:
		out.append("BODY %.0f%%" % (100.0*float(q["whole"])))
	return out

# --- over the picture ---

func draw(c: Control) -> void:
	var q := body()
	var font := c.get_theme_default_font()
	var middle := c.size.x*0.5
	var y := maxf(c.size.y*0.115, 64.0)
	if int(q["near"]) >= 0 and not accepted():
		_mark(c, q["near_at"])
	if accepted():
		return
	if int(q["call"]) > 0:
		# Their calls above, yours below, so that nobody has to count by ear alone.
		var heard := mini(int(q["call"]), int(float(q["call_s"])/float(q["pulse_s"])) + 1)
		c.draw_rect(Rect2(middle - 150.0, y - 26.0, 300.0, 78.0), Color(Look.BASALT, 0.62))
		_word(c, font, "They", middle - 132.0, y + 5.0)
		_word(c, font, "You", middle - 132.0, y + 37.0)
		for i in range(heard):
			var lit: bool = i == heard - 1 and float(q["pulse"]) > 0.5
			c.draw_circle(Vector2(middle - 62.0 + i*34.0, y), 11.0 if lit else 8.0, Color(0.55, 0.90, 1.0) if lit else Color(0.40, 0.66, 0.76), true, -1.0, true)
		for i in range(int(q["call"]) if q["listening"] else 0):
			var spot := Vector2(middle - 62.0 + i*34.0, y + 32.0)
			if i < int(q["said"]):
				c.draw_circle(spot, 8.0, Look.AMBER, true, -1.0, true)
			else:
				c.draw_arc(spot, 8.0, 0.0, TAU, 24, Color(Look.INK, 0.55), 1.5, true)
	# How far they take you for one of them, a quarter for each right answer; and under it their doubt.
	var bar := Vector2(middle - 78.0, y + (66.0 if int(q["call"]) > 0 else 0.0))
	for i in range(4):
		var full := clampf(float(note()["kin"])*4.0 - i, 0.0, 1.0)
		c.draw_rect(Rect2(bar + Vector2(i*40.0, 0), Vector2(36.0, 6.0)), Color(0, 0, 0, 0.55))
		if full > 0.0:
			c.draw_rect(Rect2(bar + Vector2(i*40.0, 0), Vector2(36.0*full, 6.0)), Look.GREEN)
	if float(q["doubt"]) > 0.05:
		c.draw_rect(Rect2(bar + Vector2(0, 10.0), Vector2(156.0, 4.0)), Color(0, 0, 0, 0.55))
		c.draw_rect(Rect2(bar + Vector2(0, 10.0), Vector2(156.0*minf(1.0, float(q["doubt"])), 4.0)), Look.AMBER)

func _word(c: Control, font: Font, text: String, x: float, y: float) -> void:
	c.draw_string(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Look.INK)

func _mark(c: Control, where: Vector3) -> void:
	var eye: Camera3D = v.camera
	if eye.is_position_behind(where):
		return
	var p: Vector2 = eye.unproject_position(where)*c.size/Vector2(v.view.size)
	if not Rect2(Vector2.ZERO, c.size).grow(-20.0).has_point(p):
		return
	var near := float(body()["near_m"]) < float(body()["reach_m"])
	var ink := Color(0.55, 0.90, 1.0, 0.85) if near else Color(Look.INK, 0.75)
	var top := p - Vector2(0, 26.0)
	c.draw_colored_polygon(PackedVector2Array([top, top + Vector2(-7, -11), top + Vector2(7, -11)]), ink)
	if not near:
		c.draw_string(c.get_theme_default_font(), top + Vector2(12, -2), "%.0f m" % float(body()["near_m"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink)
