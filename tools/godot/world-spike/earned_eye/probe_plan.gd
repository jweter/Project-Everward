extends VBoxContainer
## The Generation-1 probe in side view, as the owner's sheets draw it, with
## the parts this probe has back filled in. Any part can be chosen, on the
## drawing or by button, and read below it. Read from the native state only:
## it promises nothing that the game cannot do yet.
const Look := preload("res://earned_eye/interface_theme.gd")
const LENGTH := 15.8
enum {LATER, PART, HAVE}
## id, short name, [front, back] in metres from the nose, half height
const MODULES := [
	["boom", "Sensor boom", 0.0, 2.4, 0.10],
	["eye", "Telescope", 1.7, 2.75, 0.55],
	["head", "Instrument head", 2.4, 3.6, 1.05],
	["core", "Computation core", 3.7, 5.6, 1.05],
	["reactor", "Reactor", 5.7, 7.6, 1.08],
	["payload", "Instrument bay", 7.7, 11.2, 0.98],
	["storage", "Storage", 11.3, 13.0, 1.05],
	["drive", "Main propulsion", 13.1, 15.0, 0.95]]
## Where each part is pointed at, in metres from the nose and above the middle.
## In order: what the wreck can have now, then what is still to come.
const SPOTS := {"eye":[1.93, 0.0], "filters":[2.06, 0.80], "head":[3.0, 0.45], "arms":[2.1, -1.8], "tools":[1.45, -3.25],
	"core":[4.65, 0.0], "wheels":[4.85, -1.34], "dorsal":[9.6, 2.4], "drive":[14.1, 0.0],
	"boom":[0.8, 0.0], "dish":[3.25, 2.6], "reactor":[6.65, 0.0], "payload":[9.4, 0.0], "ventral":[9.6, -2.4], "storage":[12.15, 0.0]}
const WORDS := {LATER:"not yet", PART:"part way", HAVE:"working"}
const PURPOSE := {
	"boom":"Holds sensors out ahead, away from the hull's own noise.",
	"eye":"Sees. Everything you drive to, drill or read by its light is found with it.",
	"filters":"Passes one colour of light at a time, so the eye can put a colour picture together.",
	"head":"Carries the telescope and the roots of the arms.",
	"arms":"Reach, lift, drill and carry.",
	"tools":"The hand picks samples up. Tools seat on the same wrist.",
	"core":"Your mind, and the battery that keeps it running.",
	"wheels":"Moves you over the ground.",
	"dorsal":"Turns sunlight into power.",
	"ventral":"Turns sunlight into power, below the hull.",
	"drive":"Flight.",
	"dish":"Talks and listens over long distances.",
	"reactor":"Power that does not depend on the sun.",
	"payload":"Room for laboratory instruments.",
	"storage":"Holds material in bulk."}

var states := {}      # id -> [state, what you have, what comes next, level]
var bands: Array = []
var known := false    # false until a look that later ones can be compared with
var fresh := {}       # parts gained and not looked at yet
var before := {}      # id -> what you had before the gain
var hovered := ""
var selected := "eye"
var pair: BoxContainer
var canvas: Control
var picks := {}
var heading: Label
var rows := {}        # row name -> [key label, value label]

func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var legend := Look.text("Schematic side view: blocks show module locations and status, not the physical shape of the containers.", Look.SMALL, Look.MUTED)
	legend.name = "SchematicLegend"
	legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(legend)
	# The report stands beside the drawing, so both are seen at once.
	pair = BoxContainer.new()
	pair.add_theme_constant_override("separation", 14)
	add_child(pair)
	resized.connect(func(): pair.vertical = size.x < 720.0)
	canvas = Control.new()
	canvas.custom_minimum_size = Vector2(300, 280)
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas.mouse_filter = Control.MOUSE_FILTER_PASS
	canvas.draw.connect(draw_probe)
	canvas.gui_input.connect(on_canvas)
	canvas.mouse_exited.connect(point_at.bind(""))
	canvas.size_flags_stretch_ratio = 1.7
	pair.add_child(canvas)
	var row := HFlowContainer.new()
	add_child(row)
	for id in SPOTS:
		var pick := Button.new()
		pick.toggle_mode = true
		pick.pressed.connect(choose.bind(id))
		row.add_child(pick)
		picks[id] = pick
	var report := VBoxContainer.new()
	report.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	report.custom_minimum_size.x = 270
	report.add_theme_constant_override("separation", 3)
	pair.add_child(report)
	heading = Label.new()
	heading.add_theme_font_size_override("font_size", Look.HEADING)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	report.add_child(heading)
	for name in ["What it does", "You have", "Before", "Next"]:
		var key := Label.new()
		key.text = name
		key.theme_type_variation = "MutedLabel"
		key.add_theme_font_size_override("font_size", Look.SMALL)
		report.add_child(key)
		var value := Label.new()
		value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		report.add_child(value)
		rows[name] = [key, value]

static func read(host: Object) -> Dictionary:
	var sim: Object = host.get("sim")
	var out := {}
	for id in ["boom", "dish", "ventral", "reactor", "payload", "storage"]:
		out[id] = [LATER, "Nothing. It was lost in the crash.", "It cannot be rebuilt yet.", 0]
	out["eye"] = [PART, "The damaged first eye.", "Cast a lens.", 0]
	out["filters"] = [LATER, "None. You see in grey.", "Cast a lens, then coat clear glass for red, green and blue.", 0]
	out["head"] = [PART, "Yours, damaged. It came down with you.", "Repairs to the eye and arm fill it in.", 0]
	out["arms"] = [PART, "One arm of four.", "The other three cannot be rebuilt yet.", 0]
	out["tools"] = [PART, "The hand.", "Make a drill bit from a lot that did not break when it was loaded.", 0]
	out["core"] = [PART, "Yours, in the same hull.", "Add a battery to store more.", 0]
	out["wheels"] = [LATER, "None. The wreck lies where it fell.", "Build a ground drive.", 0]
	out["dorsal"] = [PART, "One torn strip.", "Cast the rest from the wreck's metal at the sun furnace.", 0]
	out["drive"] = [LATER, "A dead main engine.", "Build a cold-gas thruster, the first step back.", 0]
	if sim == null:
		return out
	if sim.has_method("get_optical_lens"):
		var lens: Dictionary = sim.get_optical_lens()
		if lens.get("installed", false):
			var stage := clampi(int(lens.get("mirror", 0)), 0, 2)
			var has: String = ["A lens", "A lens and a scan mirror", "A lens, a scan mirror and the fine stage"][stage]
			out["eye"] = [HAVE if stage == 2 else PART, "%s. The lens is cast from %s. The picture is %d pixels wide." % [has, lens.get("lot", "?"), roundi(float(lens.get("feed_px", 0.0)))],
				["Add the scan mirror.", "Add the fine stage.", "Nothing. This is its full detail."][stage], stage + 1]
			out["filters"][2] = "Coat clear glass for red, green and blue."
	if sim.has_method("get_colour_filters"):
		var fitted: Array = sim.get_colour_filters().get("bands", [])
		if not fitted.is_empty():
			var missing := BANDS.keys().filter(func(b): return b not in fitted)
			out["filters"] = [HAVE if missing.is_empty() else PART, both(fitted).left(1).to_upper()+both(fitted).substr(1)+" glass.",
				"Nothing. You see in full colour when you stand still." if missing.is_empty() else "Find %s glass." % both(missing), fitted.size()]
	var cast := []
	var stops := {}    # what stops each casting, in the native words
	var speed := 0.0
	if sim.has_method("get_salvage"):
		var salvage: Dictionary = sim.get_salvage(0)
		speed = float(salvage.get("drive_mps", 0.0))
		for part in salvage.get("parts", []):
			if part["cast"]:
				cast.append(part["id"])
			elif not String(part.get("blocker", "")).is_empty():
				stops[part["id"]] = " Not yet: %s." % String(part["blocker"]).trim_suffix(".")
	out["dorsal"][2] += stops.get("fan-array", "")
	var power: Dictionary = sim.get_awakening_energy() if sim.has_method("get_awakening_energy") else {}
	if "fan-array" in cast:
		out["dorsal"] = [HAVE, "The upper fan, cast from the wreck's metal. It adds up to %.0f W in full light." % float(power.get("fan_peak_w", 0.0)), "Nothing. It is whole.", 1]
	if not power.is_empty():
		out["core"][1] = "Yours, in the same hull. Its battery holds up to %.0f kJ." % (float(power["capacity_j"])/1000.0)
		out["core"][3] = roundi(float(power["capacity_j"])/1000.0)
		var force := float(power.get("drive_force_n", 0.0))
		if force > 0.0:
			var wheels := "road-wheels" in cast
			out["wheels"] = [HAVE if wheels else PART, "A ground drive that pushes with %.0f N%s. Top speed on open floor is %.2f m/s." % [force, ", on cast road wheels" if wheels else "", speed],
				"Nothing. It is as fast as it gets for now." if wheels else "Cast road wheels from the wreck's metal."+stops.get("road-wheels", ""), 2 if wheels else 1]
	var brace: Object = host.get("brace_arm")
	if brace != null and brace.repaired(sim):
		out["arms"] = [PART, "Two arms of four. One works; the other, on new stone bearings, braces the wreck so the work goes faster.", "The other two cannot be rebuilt yet.", 1]
	var bit := String(sim.get_fitted_drill_bit()) if sim.has_method("get_fitted_drill_bit") else ""
	var arm: Object = host.get("native_arm")
	var xrf: Dictionary = arm.get("xrf_receipt") if arm != null else {}
	var held := "The hand."
	if not bit.is_empty():
		held = "The hand, and a drill bit made from %s." % bit
	if not xrf.is_empty():
		held += " An X-ray fluorescence prototype from %s, its reference %s." % [xrf["lot"], "checked" if xrf["reference_checked"] else "not checked yet"]
	if not bit.is_empty() or not xrf.is_empty():
		out["tools"] = [HAVE if not bit.is_empty() else PART, held, "Nothing. Drill rock with it." if not bit.is_empty() else out["tools"][2], (1 if not bit.is_empty() else 0) + (1 if not xrf.is_empty() else 0)]
	if sim.has_method("get_flight_readiness"):
		var flight: Dictionary = sim.get_flight_readiness()
		if flight.get("thruster_installed", false):
			out["drive"] = [PART, "A cold-gas thruster that pushes with %.0f N, and %.2f kg of gas. Hops flown: %d." % [float(flight["thrust_n"]), float(flight["propellant_kg"]), int(flight["hops_flown"])], "The main engine cannot be rebuilt yet.", 1]
			if "launch-nozzle" in cast:
				out["drive"] = [PART, "A cold-gas thruster and a second nozzle cast to match it: %.0f N together for the launch. %.0f kg of gas on board." % [2.0*float(flight["thrust_n"]), float(flight["propellant_kg"])], "The main engine cannot be rebuilt yet.", 2]
	var orbit: Dictionary = sim.get_flight() if sim.has_method("get_flight") else {}
	if bool(orbit.get("docked", false)) or bool(orbit.get("whole", false)):
		_aft(out, orbit, sim.get_works() if sim.has_method("get_works") else {})
	var old: Dictionary = sim.get_legacy() if sim.has_method("get_legacy") else {}
	if not old.is_empty() and not old.get("first", false):
		_new_body(out, old)
	return out

## What came back with the stern (docs/WHOLE_AGAIN_MK1.md), and what has been mended since.
static func _aft(out: Dictionary, orbit: Dictionary, works: Dictionary) -> void:
	var welded := bool(orbit.get("whole", false))
	var weld := "Nothing. It is yours again." if welded else "Weld the break, so that the two halves fly as one."
	var state := HAVE if welded else PART
	out["storage"] = [state, "The tanks in your stern. They hold the gas you fly on.", weld, 2 if welded else 1]
	out["payload"] = [state, "The bay your hauler flies from, in the stern.", weld, 2 if welded else 1]
	out["ventral"] = [PART, "The petals your stern still has. They add up to %.0f W in full light." % float(orbit.get("stern_fan_w", 0.0)), "The missing ones cannot be rebuilt yet.", 1]
	out["reactor"][1] = "Nothing that works."
	if bool(works.get("engine", false)):
		out["drive"] = [HAVE, "The main engine, mended with heavy metal, and the cold-gas jets that turn and stop you.", "Nothing. It takes you wherever your survey probes have been.", 4]
	else:
		out["drive"] = [PART, "The cold-gas jets, and a main engine whose throat burned away.", "Heavy metal for a new throat. A dock and its freighters can bring it.", 3]

## The body the player moved into (docs/CHANGE_OF_BODY_MK1.md). Nothing of the old one is aboard.
static func _new_body(out: Dictionary, old: Dictionary) -> void:
	var whole := "Nothing. It is whole."
	var not_aboard := "Nothing. The old body keeps its own."
	out["eye"] = [HAVE, "A new eye, without a flaw.", whole, 5]
	out["filters"] = [HAVE, "Red, green and blue glass. You see in full colour.", whole, 4]
	out["head"] = [HAVE, "New, without a scar.", whole, 1]
	out["core"] = [HAVE, "You. The same mind, in a new hull.", whole, out["core"][3]]
	out["dorsal"] = [HAVE, "A whole fan of new petals.", whole, 2]
	out["ventral"] = [HAVE, "A whole fan of new petals.", whole, 2]
	out["payload"] = [HAVE, "The bay your hauler flies from.", whole, 3]
	out["storage"] = [HAVE, "Tanks and stores.", whole, 3]
	out["drive"] = [HAVE, "A new main engine, and the jets that turn and stop you.", whole, 5]
	out["arms"] = [LATER, not_aboard, "Arms for this body cannot be built yet.", out["arms"][3]]
	out["tools"] = [LATER, not_aboard, "They need an arm to hold them.", out["tools"][3]]
	out["wheels"] = [LATER, "None. This body was made to fly.", "Nothing. It never has to touch the ground.", out["wheels"][3]]
	for id in ["boom", "dish", "reactor"]:
		out[id] = [LATER, "Nothing yet. There is room for it.", "It cannot be built yet.", 0]
	var better: String = {"engine":"drive", "eye":"eye", "hold":"storage"}.get(String(old.get("better", "")), "")
	if better != "":
		out[better][1] += " " + {"drive":"It gets better speed out of every kilogram of gas.", "eye":"It is the better one %s was built for: X looks closer." % old["name"], "storage":"They are the better ones %s was built for: the hauler digs twice as much at a time." % old["name"]}[better]

static func both(words: Array) -> String:
	return ", ".join(words.slice(0, -1))+" and "+words[-1] if words.size() > 1 else String(words[0])

func present(host: Object) -> void:
	var now := read(host)
	var sim: Object = host.get("sim")
	var lit: Array = sim.get_colour_filters().get("bands", []) if sim != null and sim.has_method("get_colour_filters") else []
	if known and now == states and lit == bands:
		return
	if known and sim != null:
		for id in now:
			if now[id][3] > states[id][3]:
				before[id] = states[id][1]
				if id != selected or not is_visible_in_tree():
					fresh[id] = true
			elif now[id][3] < states[id][3]:
				before.erase(id)
				fresh.erase(id)
	known = sim != null
	states = now
	bands = lit
	show_choice()

## A restored save is not a new achievement.
func forget() -> void:
	known = false
	fresh.clear()
	before.clear()
	if not states.is_empty():
		show_choice()

func choose(id: String) -> void:
	if id != selected and not fresh.has(selected):
		before.erase(selected)
	selected = id
	fresh.erase(id)
	show_choice()

func show_choice() -> void:
	for id in picks:
		var pick: Button = picks[id]
		pick.text = title(id)+("  new" if fresh.has(id) else "")
		pick.tooltip_text = WORDS[states[id][0]].capitalize()
		pick.set_pressed_no_signal(id == selected)
		var color: Color = Look.ICE if fresh.has(id) else [Look.MUTED, Look.AMBER, Look.GREEN][states[id][0]]
		for part in ["font_color", "font_pressed_color", "font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
			pick.add_theme_color_override(part, color)
	var chosen: Array = states[selected]
	heading.text = "%s: %s" % [title(selected), WORDS[chosen[0]]]
	heading.add_theme_color_override("font_color", [Look.INK, Look.AMBER, Look.GREEN][chosen[0]])
	rows["What it does"][1].text = PURPOSE[selected]
	rows["You have"][1].text = chosen[1]
	rows["Before"][1].text = before.get(selected, "")
	rows["Next"][1].text = chosen[2]
	for label in rows["Before"]:
		label.visible = before.has(selected)
	canvas.queue_redraw()

## What the report says, line by line, as it is shown.
func report_text() -> PackedStringArray:
	var out := PackedStringArray([heading.text])
	for name in rows:
		if rows[name][1].visible:
			out.append("%s: %s" % [name, rows[name][1].text])
	return out

func summary() -> String:
	var have := 0
	var part := 0
	for id in states:
		have += 1 if states[id][0] == HAVE else 0
		part += 1 if states[id][0] == PART else 0
	return "%d of %d parts working, %d part way" % [have, states.size(), part]

func spot(id: String) -> Vector2:
	return _at(SPOTS[id][0], SPOTS[id][1])

func _scale() -> float:
	return minf((canvas.size.x - 40.0)/LENGTH, (canvas.size.y - 66.0)/7.2)
func _at(x: float, y: float) -> Vector2:
	var k := _scale()
	return Vector2((canvas.size.x - LENGTH*k)*0.5 + x*k, canvas.size.y*0.5 + 2.0 - y*k)

func _tone(id: String) -> Array:
	var state: int = states.get(id, [LATER, ""])[0]
	var line: Color = [Look.LINE.lightened(0.12), Look.AMBER, Look.GREEN][state]
	var fill: Color = [Color(Look.LINE, 0.10), Color(Look.AMBER, 0.16), Color(Look.GREEN, 0.22)][state]
	if id in [hovered, selected]:
		fill.a += 0.16
		line = line.lightened(0.25)
	return [line, fill]

func _rect(id: String, x0: float, x1: float, h: float) -> void:
	var tone := _tone(id)
	var c := 0.10
	var p := PackedVector2Array([_at(x0, h - c), _at(x0 + c, h), _at(x1 - c, h), _at(x1, h - c), _at(x1, -h + c), _at(x1 - c, -h), _at(x0 + c, -h), _at(x0, -h + c)])
	canvas.draw_colored_polygon(p, tone[1])
	p.append(p[0])
	canvas.draw_polyline(p, tone[0], 1.4, true)

func draw_probe() -> void:
	canvas.draw_style_box(Look.box(Look.BASALT, 0, 0, 4, Look.LINE), Rect2(Vector2.ZERO, canvas.size))
	var font := get_theme_default_font()
	canvas.draw_string(font, Vector2(12, 20), "GENERATION-1 PROBE  //  "+summary(), HORIZONTAL_ALIGNMENT_LEFT, -1, Look.SMALL, Look.INK)
	if canvas.size.x > 700.0:
		canvas.draw_string(font, Vector2(0, 20), "green working   amber part way   grey not yet", HORIZONTAL_ALIGNMENT_RIGHT, canvas.size.x - 12.0, Look.SMALL, Look.MUTED)
	_fan("dorsal", 1.0)
	_fan("ventral", -1.0)
	_dish()
	_wheels()
	_arms()
	_tools()
	for m in MODULES:
		_rect(m[0], m[2], m[3], m[4])
	_marks()
	_filters()
	for id in fresh:
		canvas.draw_circle(spot(id), 5.0, Look.ICE)
	if not hovered.is_empty() and hovered != selected:
		_tag(hovered, Look.MUTED)
	_tag(selected, _tone(selected)[0])

# The name of a part, on a line that runs from the part to clear space.
func _tag(id: String, color: Color) -> void:
	var font := get_theme_default_font()
	var from := spot(id)
	var y := 46.0 if SPOTS[id][1] >= 0.0 else canvas.size.y - 14.0
	var wide := font.get_string_size(title(id), HORIZONTAL_ALIGNMENT_LEFT, -1, Look.SMALL).x + 14.0
	var plate := Rect2(clampf(from.x - wide*0.5, 6.0, canvas.size.x - wide - 6.0), y - 14.0, wide, 20.0)
	canvas.draw_line(from, Vector2(from.x, plate.end.y if from.y > y else plate.position.y), color, 1.4, true)
	canvas.draw_circle(from, 3.0, color)
	canvas.draw_style_box(Look.box(Look.PANEL, 0, 0, 3, color), plate)
	canvas.draw_string(font, Vector2(plate.position.x + 7.0, y), title(id), HORIZONTAL_ALIGNMENT_LEFT, -1, Look.SMALL, Look.INK)

static func title(id: String) -> String:
	for m in MODULES:
		if m[0] == id:
			return m[1]
	return {"dorsal":"Upper fan array", "ventral":"Lower fan array", "dish":"Radio dish", "arms":"Arms", "tools":"Hand and tools", "filters":"Colour filters", "wheels":"Ground drive"}[id]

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
		canvas.draw_colored_polygon(quad, tone[1] if lit else Color(Look.LINE, 0.10))
		quad.append(quad[0])
		canvas.draw_polyline(quad, tone[0] if lit else Look.LINE.lightened(0.12), 1.0, true)
		for r in [1.15, 1.8]:
			canvas.draw_line(_at(FAN_X - cos(a)*r, side*(0.95 + sin(a)*r)), _at(FAN_X - cos(b)*r, side*(0.95 + sin(b)*r)), Color(tone[0] if lit else Look.LINE, 0.6), 1.0, true)

func _dish() -> void:
	var tone := _tone("dish")
	canvas.draw_polyline(PackedVector2Array([_at(3.0, 1.05), _at(3.0, 2.0), _at(3.25, 2.4)]), tone[0], 2.0, true)
	var bowl := PackedVector2Array()
	for i in range(13):
		var t := i/6.0 - 1.0
		bowl.append(_at(3.25 + t*1.05 - (1.0 - t*t)*0.10, 2.75 + t*0.50 - (1.0 - t*t)*0.38))
	canvas.draw_colored_polygon(bowl, tone[1])
	bowl.append(bowl[0])
	canvas.draw_polyline(bowl, tone[0], 1.4, true)
	canvas.draw_line(_at(3.12, 2.42), _at(2.95, 3.15), tone[0], 1.0, true)

func counts_arms() -> bool:
	return int(states.get("arms", [LATER, "", "", 0])[3]) > 0

func _arms() -> void:
	var tone := _tone("arms")
	var spare := Look.LINE.lightened(0.12)
	var built := 2 if counts_arms() else 1
	var index := 0
	for way in [[[2.7, -0.95], [2.1, -1.8], [1.9, -2.9], [1.5, -3.2]], [[3.3, -1.0], [3.7, -2.0], [3.2, -3.0], [2.9, -3.4]], [[2.6, 0.95], [1.9, 1.5], [0.9, 1.7], [0.5, 1.5]], [[3.4, 1.0], [4.0, 1.7], [4.7, 1.9], [5.0, 1.7]]]:
		var line: Color = tone[0] if index < built or states.get("arms", [LATER])[0] == HAVE else spare
		for i in range(way.size() - 1):
			canvas.draw_line(_at(way[i][0], way[i][1]), _at(way[i + 1][0], way[i + 1][1]), line, 3.0 if i < 2 else 1.6, true)
		for i in range(way.size() - 1):
			canvas.draw_circle(_at(way[i][0], way[i][1]), 3.0, line)
		index += 1

const BANDS := {"red":Color("e0604f"), "green":Color("6fbf73"), "blue":Color("5c8fe0")}
func _filters() -> void:
	var tone := _tone("filters")
	var i := 0
	for band in BANDS:
		var at := _at(1.80 + 0.26*i, 0.80)
		var r := 0.12*_scale()
		if band in bands:
			canvas.draw_circle(at, r, BANDS[band])
		canvas.draw_arc(at, r, 0.0, TAU, 20, tone[0], 1.2, true)
		i += 1

# The hand on the first arm, and the bit in it once one is fitted.
func _tools() -> void:
	var tone := _tone("tools")
	var wrist := _at(1.5, -3.2)
	canvas.draw_circle(wrist, 5.0, tone[0])
	for way in [Vector2(-0.42, -0.02), Vector2(-0.30, -0.26), Vector2(-0.06, -0.36)]:
		canvas.draw_line(wrist, _at(1.5 + way.x, -3.2 + way.y), tone[0], 2.0, true)

# The sheets show no ground drive: this is what the wreck itself stands on.
func _wheels() -> void:
	var tone := _tone("wheels")
	var r := 0.20*_scale()
	var belt := StyleBoxFlat.new()
	belt.bg_color = tone[1]
	belt.border_color = tone[0]
	belt.set_border_width_all(1)
	belt.set_corner_radius_all(int(r) + 2)
	belt.anti_aliasing = true
	canvas.draw_style_box(belt, Rect2(_at(4.05, -1.12), Vector2(1.55*_scale(), 2.0*r + 4.0)))
	for i in range(3):
		canvas.draw_arc(_at(4.05, -1.12) + Vector2(r + 2.0 + i*(1.55*_scale() - 2.0*r - 4.0)*0.5, r + 2.0), r*0.72, 0.0, TAU, 18, tone[0], 1.2, true)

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
			canvas.draw_line(_at(x, h), _at(x, -h), faint, 1.0, true)
		for y in [-0.5, 0.0, 0.45]:
			canvas.draw_line(_at(x0 + 0.16, y*h), _at(x1 - 0.16, y*h), Color(faint, 0.25), 1.0, true)
	var tone := _tone("drive")
	var bell := PackedVector2Array([_at(15.0, 0.42), _at(15.8, 0.8), _at(15.8, -0.8), _at(15.0, -0.42)])
	canvas.draw_colored_polygon(bell, tone[1])
	canvas.draw_polyline(bell, tone[0], 1.4, true)
	canvas.draw_line(_at(15.8, 0.8), _at(15.8, -0.8), Color(tone[0], 0.5), 1.0, true)
	var eye := _tone("eye")
	canvas.draw_line(_at(1.7, 0.42), _at(1.7, -0.42), Color(0.62, 0.42, 0.95) if states.has("eye") and states["eye"][3] > 0 else eye[0], 3.0, true)

func part_at(p: Vector2) -> String:
	var k := _scale()
	var o := _at(0.0, 0.0)
	var x := (p.x - o.x)/k
	var y := (o.y - p.y)/k
	if x > 1.6 and x < 2.4 and y > 0.58 and y < 1.0:
		return "filters"
	if x > 0.9 and x < 1.85 and y < -2.9 and y > -3.7:
		return "tools"
	if x > 4.0 and x < 5.65 and y < -1.08 and y > -1.6:
		return "wheels"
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

func on_canvas(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		point_at(part_at(event.position))
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var id := part_at(event.position)
		if not id.is_empty():
			choose(id)
			canvas.accept_event()

func point_at(id: String) -> void:
	if id != hovered:
		hovered = id
		canvas.queue_redraw()
