extends Control
## The Generation-1 probe in side view, as the owner's sheets draw it, with
## the parts this probe has back filled in. Read from the native state only:
## it promises nothing that the game cannot do yet.
const Look := preload("res://earned_eye/interface_theme.gd")
const LENGTH := 15.8
enum {LATER, PART, HAVE}
## id, short name, what it is, [front, back] in metres from the nose, half height
const MODULES := [
	["boom", "Sensor boom", 0.0, 2.4, 0.10],
	["eye", "Telescope", 1.7, 2.75, 0.55],
	["head", "Instrument head", 2.4, 3.6, 1.05],
	["core", "Computation core", 3.7, 5.6, 1.05],
	["reactor", "Reactor", 5.7, 7.6, 1.08],
	["payload", "Instrument bay", 7.7, 11.2, 0.98],
	["storage", "Storage", 11.3, 13.0, 1.05],
	["drive", "Main propulsion", 13.1, 15.0, 0.95]]
const WORDS := {LATER:"not yet", PART:"part way", HAVE:"working"}

var states := {}     # id -> [state, note]
var hovered := ""

func _init() -> void:
	custom_minimum_size = Vector2(0, 268)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_PASS

static func read(host: Object) -> Dictionary:
	var sim: Object = host.get("sim")
	var out := {}
	for id in ["boom", "dish", "ventral", "reactor", "payload", "storage"]:
		out[id] = [LATER, "Not yet built."]
	out["head"] = [PART, "Yours, damaged. The part of the probe that came down with you."]
	out["core"] = [PART, "Yours, in the same hull. Running on battery and sunlight."]
	out["eye"] = [PART, "The damaged first eye. Cast a lens to begin its repair."]
	out["arms"] = [PART, "One arm of four."]
	out["dorsal"] = [PART, "One torn strip of the fan. Cast the rest from the wreck's metal at the sun furnace."]
	out["drive"] = [LATER, "The main engine is dead. A cold-gas thruster is the first step back."]
	if sim == null:
		return out
	if sim.has_method("get_optical_lens"):
		var lens: Dictionary = sim.get_optical_lens()
		var stage := int(lens.get("mirror", 0)) if lens.get("installed", false) else -1
		if stage >= 0:
			out["eye"] = [HAVE if stage >= 2 else PART, ["Lens cast. Next: the scan mirror.", "Lens and scan mirror. Next: the fine stage.", "Lens, scan mirror and fine stage: full detail."][clampi(stage, 0, 2)]]
	if sim.has_method("get_salvage"):
		for part in sim.get_salvage(0).get("parts", []):
			if part["id"] == "fan-array" and part["cast"]:
				out["dorsal"] = [HAVE, "Cast from the wreck's metal and unfolded."]
	if sim.has_method("get_flight_readiness") and sim.get_flight_readiness().get("thruster_installed", false):
		out["drive"] = [PART, "A cold-gas thruster flies short hops. The main engine is still to come."]
	return out

func present(host: Object) -> void:
	var now := read(host)
	if now != states:
		states = now
		queue_redraw()

func summary() -> String:
	var have := 0
	var part := 0
	for id in states:
		have += 1 if states[id][0] == HAVE else 0
		part += 1 if states[id][0] == PART else 0
	return "%d of %d systems working, %d part way" % [have, states.size(), part]

func _scale() -> float:
	return minf((size.x - 40.0)/LENGTH, (size.y - 44.0)/7.4)
func _at(x: float, y: float) -> Vector2:
	var k := _scale()
	return Vector2((size.x - LENGTH*k)*0.5 + x*k, size.y*0.5 + 20.0 - y*k)

func _tone(id: String) -> Array:
	var state: int = states.get(id, [LATER, ""])[0]
	var line: Color = [Look.LINE.lightened(0.12), Look.AMBER, Look.GREEN][state]
	var fill: Color = [Color(Look.LINE, 0.10), Color(Look.AMBER, 0.16), Color(Look.GREEN, 0.22)][state]
	if hovered == id:
		fill.a += 0.16
		line = line.lightened(0.25)
	return [line, fill]

func _rect(id: String, x0: float, x1: float, h: float) -> void:
	var tone := _tone(id)
	var c := 0.10
	var p := PackedVector2Array([_at(x0, h - c), _at(x0 + c, h), _at(x1 - c, h), _at(x1, h - c), _at(x1, -h + c), _at(x1 - c, -h), _at(x0 + c, -h), _at(x0, -h + c)])
	draw_colored_polygon(p, tone[1])
	p.append(p[0])
	draw_polyline(p, tone[0], 1.4, true)

func _draw() -> void:
	draw_style_box(Look.box(Look.BASALT, 0, 0, 4, Look.LINE), Rect2(Vector2.ZERO, size))
	var font := get_theme_default_font()
	draw_string(font, Vector2(12, 20), "GENERATION-1 PROBE  //  "+summary(), HORIZONTAL_ALIGNMENT_LEFT, -1, Look.SMALL, Look.INK)
	draw_string(font, Vector2(0, 20), "green working   amber part way   grey not yet", HORIZONTAL_ALIGNMENT_RIGHT, size.x - 12.0, Look.SMALL, Look.MUTED)
	_fan("dorsal", 1.0)
	_fan("ventral", -1.0)
	_dish()
	_arms()
	for m in MODULES:
		_rect(m[0], m[2], m[3], m[4])
	_marks()
	# The name and note of what is pointed at, or the names of what is under way.
	if hovered.is_empty():
		draw_string(font, Vector2(12, size.y - 10), "Point at a part to see what it needs.", HORIZONTAL_ALIGNMENT_LEFT, -1, Look.SMALL, Look.MUTED)
	else:
		draw_string(font, Vector2(12, size.y - 10), "%s, %s. %s" % [title(hovered), WORDS[states[hovered][0]], states[hovered][1]], HORIZONTAL_ALIGNMENT_LEFT, size.x - 24.0, Look.SMALL, _tone(hovered)[0])

static func title(id: String) -> String:
	for m in MODULES:
		if m[0] == id:
			return m[1]
	return {"dorsal":"Upper fan array", "ventral":"Lower fan array", "dish":"Radio dish", "arms":"Manipulators"}[id]

const FAN_X := 9.6
func _fan(id: String, side: float) -> void:
	var tone := _tone(id)
	var strip: bool = states.get(id, [LATER, ""])[0] == PART
	const COUNT := 12
	for i in range(COUNT):
		var a := deg_to_rad(4.0 + 172.0*i/COUNT)
		var b := deg_to_rad(4.0 + 172.0*(i + 1)/COUNT)
		var quad := PackedVector2Array()
		for v in [[a, 0.5], [a, 2.45], [b, 2.45], [b, 0.5]]:
			quad.append(_at(FAN_X - cos(v[0])*v[1], side*(0.95 + sin(v[0])*v[1])))
		var lit: bool = not strip or i in [5, 6]
		draw_colored_polygon(quad, tone[1] if lit else Color(Look.LINE, 0.10))
		quad.append(quad[0])
		draw_polyline(quad, tone[0] if lit else Look.LINE.lightened(0.12), 1.0, true)
		for r in [1.15, 1.8]:
			draw_line(_at(FAN_X - cos(a)*r, side*(0.95 + sin(a)*r)), _at(FAN_X - cos(b)*r, side*(0.95 + sin(b)*r)), Color(tone[0] if lit else Look.LINE, 0.6), 1.0, true)

func _dish() -> void:
	var tone := _tone("dish")
	draw_polyline(PackedVector2Array([_at(3.0, 1.05), _at(3.0, 2.0), _at(3.25, 2.4)]), tone[0], 2.0, true)
	var bowl := PackedVector2Array()
	for i in range(13):
		var t := i/6.0 - 1.0
		bowl.append(_at(3.25 + t*1.05 - (1.0 - t*t)*0.10, 2.75 + t*0.50 - (1.0 - t*t)*0.38))
	draw_colored_polygon(bowl, tone[1])
	bowl.append(bowl[0])
	draw_polyline(bowl, tone[0], 1.4, true)
	draw_line(_at(3.12, 2.42), _at(2.95, 3.15), tone[0], 1.0, true)

func _arms() -> void:
	var tone := _tone("arms")
	var spare := Look.LINE.lightened(0.12)
	var first := true
	for way in [[[2.7, -0.95], [2.1, -1.8], [1.9, -2.9], [1.5, -3.2]], [[3.3, -1.0], [3.7, -2.0], [3.2, -3.0], [2.9, -3.4]], [[2.6, 0.95], [1.9, 1.5], [0.9, 1.7], [0.5, 1.5]], [[3.4, 1.0], [4.0, 1.7], [4.7, 1.9], [5.0, 1.7]]]:
		var line: Color = tone[0] if first or states.get("arms", [LATER])[0] == HAVE else spare
		for i in range(way.size() - 1):
			draw_line(_at(way[i][0], way[i][1]), _at(way[i + 1][0], way[i + 1][1]), line, 3.0 if i < 2 else 1.6, true)
		for i in range(way.size() - 1):
			draw_circle(_at(way[i][0], way[i][1]), 3.0, line)
		first = false

# Collars, seams and the hollow nozzle, so it reads as the machine on the sheets.
func _marks() -> void:
	for m in MODULES:
		if m[0] in ["boom", "eye"]:
			continue
		var tone := _tone(m[0])
		var faint := Color(tone[0], 0.45)
		var x0: float = m[2]
		var x1: float = m[3]
		var h: float = m[4]
		for x in [x0 + 0.16, x1 - 0.16]:
			draw_line(_at(x, h), _at(x, -h), faint, 1.0, true)
		for y in [-0.5, 0.0, 0.45]:
			draw_line(_at(x0 + 0.16, y*h), _at(x1 - 0.16, y*h), Color(faint, 0.25), 1.0, true)
	var tone := _tone("drive")
	var bell := PackedVector2Array([_at(15.0, 0.42), _at(15.8, 0.8), _at(15.8, -0.8), _at(15.0, -0.42)])
	draw_colored_polygon(bell, tone[1])
	draw_polyline(bell, tone[0], 1.4, true)
	draw_line(_at(15.8, 0.8), _at(15.8, -0.8), Color(tone[0], 0.5), 1.0, true)
	var eye := _tone("eye")
	draw_line(_at(1.7, 0.42), _at(1.7, -0.42), Color(0.62, 0.42, 0.95) if states.get("eye", [LATER, ""])[0] != LATER and String(states["eye"][1]).begins_with("Lens") else eye[0], 3.0, true)

func part_at(p: Vector2) -> String:
	var k := _scale()
	var o := _at(0.0, 0.0)
	var x := (p.x - o.x)/k
	var y := (o.y - p.y)/k
	for m in [MODULES[1], MODULES[0]] + MODULES.slice(2):
		if x >= m[2] and x <= m[3] and absf(y) <= maxf(m[4], 0.25):
			return m[0]
	if x > 15.0 and x <= LENGTH and absf(y) < 0.8:
		return "drive"
	if Vector2(x - FAN_X, absf(y) - 0.95).length() < 2.45 and absf(y) > 0.95:
		return "dorsal" if y > 0.0 else "ventral"
	if x > 2.1 and x < 4.4 and y > 2.0:
		return "dish"
	if x > 0.4 and x < 5.1 and absf(y) > 0.9:
		return "arms"
	return ""

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var now := part_at(event.position)
		if now != hovered:
			hovered = now
			queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and not hovered.is_empty():
		hovered = ""
		queue_redraw()
