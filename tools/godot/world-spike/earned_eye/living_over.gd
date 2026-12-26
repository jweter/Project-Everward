extends Control
## What is laid over the picture of the living world: the spectrum of its light, the mark round what
## is being watched, the glow of the fall, and a card for each thing learned.
const Look := preload("res://earned_eye/interface_theme.gd")
const Notes := preload("res://earned_eye/living_notes.gd")
const Shaders := preload("res://earned_eye/living_shaders.gd")
const CARD_S := 11.0
## What is missing from its light: [nanometres, half width, depth, name, share of the light it takes to be sure].
const LINES := [
	[560.0, 62.0, 0.34, "Something absorbs green", 0.55],
	[690.0, 5.0, 0.30, "", 0.70],
	[720.0, 11.0, 0.30, "", 0.45],
	[762.0, 6.0, 0.62, "Oxygen", 0.35],
	[820.0, 13.0, 0.34, "", 0.6],
	[889.0, 9.0, 0.24, "Methane", 0.80],
	[940.0, 26.0, 0.66, "Water", 0.20]]

var v: Node
var cards: Array = []          # [heading, seen, thought] waiting to be shown
var card_box: PanelContainer
var card_head: Label
var card_seen: Label
var card_thought: Label
var card_s := 0.0
var line: Label
var line_s := 0.0
var fire: ColorRect

func mount(view: Node) -> void:
	v = view
	name = "LivingOver"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Look.theme()
	fire = ColorRect.new()
	fire.material = Shaders.material(Shaders.PLASMA)
	fire.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fire)
	fire.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fire.show_behind_parent = true
	fire.hide()
	card_box = PanelContainer.new()
	card_box.add_theme_stylebox_override("panel", Look.box(Color(Look.BASALT, 0.90), 18, 13, 6, Look.LINE))
	card_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card_box)
	card_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	card_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	card_box.offset_right = -22
	card_box.offset_top = 22
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	card_box.add_child(rows)
	card_head = _label(rows, "HeadingLabel")
	card_seen = _label(rows, "")
	card_thought = _label(rows, "MutedLabel")
	line = Label.new()
	add_child(line)
	line.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	line.offset_top = 26
	line.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card_box.hide()
	hide()

func _label(under: Node, kind: String) -> Label:
	var label := Label.new()
	label.theme_type_variation = kind
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 350
	under.add_child(label)
	return label

func card(head: String, seen: String, thought: String) -> void:
	cards.append([head, seen, thought])

func toast(text: String) -> void:
	line.text = text
	line_s = 4.0

func present(delta: float) -> void:
	line_s = maxf(0.0, line_s - delta)
	line.visible = line_s > 0.0
	card_s = maxf(0.0, card_s - delta)
	if card_s <= 0.0 and not cards.is_empty():
		var one: Array = cards.pop_front()
		card_head.text = String(one[0]).to_upper()
		card_seen.text = one[1]
		card_thought.text = one[2]
		card_s = CARD_S if cards.is_empty() else CARD_S*0.6
		card_box.reset_size.call_deferred()
	card_box.visible = card_s > 0.0 and not v.bare and not v.notes.visible
	card_box.modulate.a = smoothstep(0.0, 0.8, card_s)
	var left := float(v.info.get("fall_s", 0.0)) if v.falling() else 0.0
	# The shell is wrapped in light until it has lost its speed; then it is thrown off.
	var hot := smoothstep(76.0, 64.0, left)*smoothstep(v.CHUTE_S + 4.0, v.CHUTE_S + 11.0, left)
	fire.visible = hot > 0.0
	fire.material.set_shader_parameter("hot", hot)
	fire.material.set_shader_parameter("t", 80.0 - left)
	queue_redraw()

func _draw() -> void:
	if v == null or not v.busy():
		return
	if v.reading():
		_spectrum()
	if v.falling():
		_fall()
	if v.over_land() and v.land != null and not v.land.jobs.is_empty():
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.04))
		_centre("The rover opens its eye. %.0f%%" % (100.0*v.land.ready_share()))
	elif v.on_ground() and not v.bare and not v.fast:
		if v.in_body():
			v.body.draw(self)
		else:
			_target()
			_danger()
	if v.blink > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, smoothstep(0.0, 0.3, v.blink)))

func _centre(text: String) -> void:
	var font := get_theme_default_font()
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	draw_string(font, Vector2((size.x - wide)*0.5, size.y*0.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Look.INK)

func _fall() -> void:
	var left := float(v.info["fall_s"])
	var chute: float = v.CHUTE_S
	var white := maxf(smoothstep(chute + 7.0, chute + 1.0, left)*smoothstep(chute - 3.5, chute, left), 0.0)
	if white > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.93, 0.95, 0.97, white))
	var dust := smoothstep(4.0, 0.0, left)
	if dust > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.55, 0.43, 0.40, dust*0.85))

## Something stands up to the rover, or falls on it: a red edge on the side it is on.
func _danger() -> void:
	var warned := float(v.info["warned"])
	var close := maxf(warned, 1.0 if float(v.info["stoop_s"]) > 2.5 else 0.0)
	if close <= 0.05:
		return
	var edge := 10.0 + 26.0*close
	var ink := Color(0.85, 0.24, 0.12, 0.45*minf(1.0, close + 0.2))
	var clear := Color(ink, 0.0)
	for one in [[Vector2.ZERO, Vector2(size.x, 0), Vector2(0, edge)], [Vector2(0, size.y), Vector2(size.x, size.y), Vector2(0, -edge)], [Vector2.ZERO, Vector2(0, size.y), Vector2(edge, 0)], [Vector2(size.x, 0), size, Vector2(-edge, 0)]]:
		draw_polygon(PackedVector2Array([one[0], one[1], one[1] + one[2], one[0] + one[2]]), PackedColorArray([ink, ink, clear, clear]))

func _target() -> void:
	if int(v.info["target"]) < 0:
		return
	var at: Vector3 = v.info["target_at"]
	var kind := String(v.info["target_kind"])
	at.y += {"table":1.4, "longback":1.0, "drifter":0.3}.get(kind, 0.15)
	if v.camera.is_position_behind(at):
		return
	var shape := Vector2(v.view.size)
	var p: Vector2 = v.camera.unproject_position(at)*size/shape
	var wide: float = {"drifter":3.0, "table":2.6, "ribbon":1.2, "plume":0.55, "crab":0.5, "kite":3.0, "longback":15.0}[kind]
	var r := clampf(wide/maxf(v.camera.position.distance_to(at), 0.5)/tan(deg_to_rad(v.camera.fov)*0.5)*size.y*0.5, 22.0, size.y*0.36)
	var note: Dictionary = v.info["notes"][kind]
	var afraid: bool = float(v.info["target_fright"]) > 0.3
	var ink := Look.AMBER if afraid else Color(0.94, 0.95, 0.92, 0.85)
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var c: Vector2 = p + corner*r
		draw_line(c, c - Vector2(corner.x*minf(14.0, r*0.4), 0), ink, 1.6, true)
		draw_line(c, c - Vector2(0, corner.y*minf(14.0, r*0.4)), ink, 1.6, true)
	var font := get_theme_default_font()
	var seen := float(note["look"]) >= 1.0
	var base := p + Vector2(-r, r + 20.0)
	draw_string_outline(font, base, Notes.NAMES[kind] if seen else "Not seen before", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color(0, 0, 0, 0.6))
	draw_string(font, base, Notes.NAMES[kind] if seen else "Not seen before", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ink)
	# Four marks: what it is, what it does, what the season does to it, what it does about you.
	for i in range(4):
		var share := float(note[Notes.PARTS[i]])
		var bar := Rect2(base + Vector2(i*26.0, 8.0), Vector2(22.0, 4.0))
		draw_rect(bar, Color(0, 0, 0, 0.55))
		if share > 0.0:
			draw_rect(Rect2(bar.position, Vector2(bar.size.x*share, bar.size.y)), Look.GREEN if share >= 1.0 else ink)

static func light_at(nm: float) -> float:
	# A sun a little cooler than white, thrown back by blue sea and air.
	var c := 0.62 + 0.55*exp(-pow((nm - 455.0)/90.0, 2.0)) + 0.16*smoothstep(600.0, 760.0, nm) - 0.10*smoothstep(800.0, 1000.0, nm)
	for one in LINES:
		c *= 1.0 - float(one[2])*exp(-pow((nm - float(one[0]))/float(one[1]), 2.0))
	return c

static func colour_of(nm: float) -> Color:
	if nm > 700.0:
		return Color(0.60, 0.13, 0.12).lerp(Color(0.34, 0.22, 0.24), smoothstep(700.0, 860.0, nm))
	return Color.from_hsv(lerpf(0.76, 0.0, smoothstep(405.0, 665.0, nm)), 0.62, 0.92)

func _spectrum() -> void:
	var share := float(v.info["light_share"])
	var font := get_theme_default_font()
	var wide := minf(size.x*0.62, 860.0)
	var box := Rect2((size.x - wide)*0.5, size.y*0.585, wide, minf(size.y*0.18, 190.0))
	draw_rect(box.grow(16.0), Color(Look.BASALT, 0.72))
	var points := PackedVector2Array()
	var steps := 260
	var rng := RandomNumberGenerator.new()
	rng.seed = int(float(v.info["light_left_s"])*3.0)
	var shake := 0.030/sqrt(maxf(share, 0.004))
	for i in range(steps + 1):
		var nm := lerpf(400.0, 1000.0, float(i)/steps)
		var y := clampf(light_at(nm) + rng.randfn(0.0, shake), 0.0, 1.30)
		var p := box.position + Vector2(wide*i/steps, box.size.y*(1.0 - y/1.30))
		points.append(p)
		draw_line(Vector2(p.x, box.end.y), p, Color(colour_of(nm), 0.40), wide/steps + 1.0)
	draw_polyline(points, Look.INK, 1.6, true)
	for nm in [400, 500, 600, 700, 800, 900, 1000]:
		draw_string(font, Vector2(box.position.x + wide*(nm - 400)/600.0 - 14.0, box.end.y + 14.0), str(nm), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Look.MUTED)
	for one in LINES:
		if one[3] == "" or share < float(one[4]):
			continue
		var x: float = box.position.x + wide*(float(one[0]) - 400.0)/600.0
		var y: float = box.position.y + box.size.y*(1.0 - light_at(float(one[0]))/1.30)
		draw_line(Vector2(x, box.position.y - 4.0), Vector2(x, y - 5.0), Color(Look.AMBER, 0.8), 1.2, true)
		var said := String(one[3])
		var w := font.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(font, Vector2(clampf(x - w*0.5, box.position.x, box.end.x - w), box.position.y - 9.0), said, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Look.AMBER)
