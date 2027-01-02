extends CanvasLayer
## Worlds round your sun (docs/NEW_WORLDS_MK1.md). Two pictures of the same piece of sky, one after
## the other: the stars stand still, and a world moves. Whoever finds the one that moved has found a
## place to go to. What is found stays on the chart, and from here the ship sets out.
const Colony := preload("res://earned_eye/lost_colony_words.gd")
const Look := preload("res://earned_eye/interface_theme.gd")
const DockWorks := preload("res://earned_eye/dock_works.gd")
const Notes := preload("res://earned_eye/new_world_notes.gd")
const Looks := preload("res://earned_eye/new_world_looks.gd")
## What a dot of light tells before anybody was there.
const DOTS := {"ember":"A dark speck close to the sun", "salt":"A bright pale dot, nearer to the sun than you", "sleeper":"A blue and white dot", "rust":"A red dot", "ice":"A faint white dot, far out", "haze":"An orange dot, very far out"}
const StarDesk := preload("res://earned_eye/star_desk.gd")
const BLINK_S := 0.75

## The picture, or the chart.
class Plate extends Control:
	var desk: CanvasLayer
	func _draw() -> void:
		desk.draw_sky(self)
	func _gui_input(event: InputEvent) -> void:
		desk.sky_input(self, event)

var host: Node
var shade: ColorRect
var title: Label
var words: Label
var sky: Control
var told: Label
var list: VBoxContainer
var search_button: Button
var hold_button: Button
var stars_button: Button
var back_button: Button
var searching := false
var plates: Array = []
var second := false
var held := false                # the player stopped the blinking
var blink_s := 0.0
var misses := 0
var looked_s := 0.0
var better := 0.0                # 0 to 1: how much a better eye narrows it down (see sees_better)
var cross := Vector2(0.5, 0.5)   # for the arrow keys
var cross_shown := false
var found_s := 0.0               # seconds left of the joy of it
var found_at := Vector2.ZERO
var info: Dictionary = {}
var worlds: Array = []
var focus_before: Control

func mount(eye: Node) -> void:
	name = "NewWorldDesk"
	host = eye
	layer = 41
	shade = ColorRect.new()
	shade.color = Color(0, 0, 0, 0.62)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var middle := CenterContainer.new()
	shade.add_child(middle)
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := PanelContainer.new()
	box.theme = Look.theme()
	box.add_theme_stylebox_override("panel", Look.box(Look.BASALT, 22, 16, 6, Look.LINE))
	middle.add_child(box)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 9)
	box.add_child(column)
	title = Label.new()
	title.theme_type_variation = "HeadingLabel"
	column.add_child(title)
	words = Label.new()
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size.x = 1060
	column.add_child(words)
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 20)
	column.add_child(both)
	sky = Plate.new()
	sky.desk = self
	sky.custom_minimum_size = Vector2(640, 440)
	sky.focus_mode = Control.FOCUS_ALL
	sky.clip_contents = true
	both.add_child(sky)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(400, 440)
	both.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 14)
	scroll.add_child(list)
	told = Label.new()
	told.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	told.custom_minimum_size = Vector2(1060, 24)
	column.add_child(told)
	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", 12)
	column.add_child(last)
	search_button = _button(last, "", _switch)
	hold_button = _button(last, "", func(): hold(not held))
	stars_button = _button(last, "Other stars", to_stars)
	back_button = _button(last, "Back [Esc]", close)
	hide()

func _button(under: Node, text: String, act: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(act)
	under.add_child(button)
	return button

# ---- For others. An observatory needs only these two.

## Opens the two pictures of the sky, if the sky can be searched now.
func open_search() -> bool:
	if not host.sim.open_sky():
		return false
	open()
	_search(true)
	return true

## How much better the sky is seen than with the ship's own eye: 0 as it is, 1 as good as it gets.
## It narrows down where to look. It does not find anything by itself.
func sees_better(share: float) -> void:
	better = clampf(share, 0.0, 1.0)

# ----

func open() -> void:
	if not visible:
		focus_before = get_viewport().gui_get_focus_owner()
	told.text = ""
	refresh()
	show()
	_search(int(info["found"]) == 0 and String(info["blocker"]) == "" and host.sim.open_sky())
	back_button.grab_focus()

func close() -> void:
	hide()
	searching = false
	if is_instance_valid(focus_before) and focus_before.is_visible_in_tree():
		focus_before.grab_focus()

## Worlds of other suns (docs/OTHER_STARS_MK1.md).
func to_stars() -> void:
	close()
	host.star_desk.open()

func _switch() -> void:
	told.text = ""
	_search(not searching and host.sim.open_sky())

func _search(on: bool) -> void:
	refresh()
	plates = host.sim.get_sky_plates() if on else []
	searching = on and plates.size() == 2
	second = false
	held = false
	blink_s = BLINK_S
	misses = 0
	looked_s = 0.0
	cross_shown = false
	_texts()
	sky.queue_redraw()

func hold(on: bool) -> void:
	held = on
	second = not second if on else second
	_texts()
	sky.queue_redraw()

func _texts() -> void:
	title.text = "SEARCH THE SKY" if searching else "WORLDS ROUND YOUR SUN" if info.get("our_sun", true) else "WORLDS ROUND " + StarDesk.called(info["sun"]).to_upper()
	words.text = "Two pictures of the same stars, taken some days apart, shown one after the other. Stars stand still. Find the dot that jumps, and click on it." if searching else "Every one of these is a place. What it is like, you will only know when you have been there." if not worlds.is_empty() else "Nobody has looked yet."
	search_button.text = "To the chart" if searching else "Search the sky for another"
	search_button.visible = not (searching and worlds.is_empty())
	search_button.disabled = not searching and String(info.get("blocker", "")) != ""
	hold_button.visible = searching
	stars_button.visible = not searching and host.star_desk != null and host.star_desk.able()
	hold_button.text = "Let them change" if held else "Hold this picture"
	if not searching and String(info.get("blocker", "")) != "" and told.text == "":
		say(String(info["blocker"]) + ".", Look.MUTED)

func say(text: String, ink: Color) -> void:
	told.text = text
	told.add_theme_color_override("font_color", ink)

func refresh() -> void:
	info = host.sim.get_new_worlds()
	worlds.clear()
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	for i in range(int(info.get("found", 0))):
		var w: Dictionary = host.sim.get_new_world(i)
		worlds.append(w)
		_row(w)
	if worlds.is_empty():
		_line(list, "What you find is listed here.", Look.MUTED)

func _line(under: Node, text: String, ink: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 260
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_color_override("font_color", ink)
	under.add_child(label)
	return label

func _row(w: Dictionary) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	list.add_child(line)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 0)
	line.add_child(text)
	var been: bool = int(w["visits"]) > 0
	_line(text, Notes.called(w), Look.INK).theme_type_variation = "HeadingLabel"
	var about := String(DOTS[w["kind"]]) + (". Its light has passed through air" if w["has_air"] and not been else "")
	if been:
		var notes := 0
		var down := 0
		for s in w["sites"]:
			notes += int(s["known"])
			down += 1 if s["down"] else 0
		about = "%s. %s" % [Notes.KINDS[w["kind"]][0], "%d of %d notes, rovers at %d of 3 places" % [notes, 3*int(w["sites"][0]["most"]), down] if down > 0 else "You have not landed yet"]
	_line(text, about + ".", Color(0.86, 0.88, 0.86))
	if w.has("people"):
		_line(text, "Your records name this world: there is a house on it, and it is awake." if w["people_woken"] else "%s names this world." % Colony.WORDS[w["people"]]["told"], Look.ICE)
	if w.has("kin"):
		_line(text, "Somebody lived here, and told you about it." if w["kin"] else "Something on it shines back too evenly. No rock does that.", Look.ICE)
	var why := String(w["blocker"])
	var iron := "" if int(info["aboard"]) > 0 else ", and %.0f kg of iron for a lander" % float(info["lander_iron_kg"])
	_line(text, why + "." if why != "" else "%s on the way. %.0f kg of gas there and back%s." % [DockWorks.span(float(w["way_s"])), ceilf(float(w["need_gas_kg"])), iron], Look.AMBER if why != "" else Look.MUTED)
	var go := _button(line, "Go there", go_to.bind(int(w["index"])))
	go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	go.disabled = why != ""
	for g in w.get("great", []):
		_aboard(text, w, g)

## The same way aboard a great ship: it needs none of your gas, and takes what stands in its halls.
func _aboard(under: Node, w: Dictionary, g: Dictionary) -> void:
	var why := String(g["blocker"])
	var ships := int(g["ships"])
	var button := _button(under, "Aboard %s" % g["name"], go_to.bind(int(w["index"]), int(g["ship"])))
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.disabled = why != ""
	var load_ := "no gas of yours" + ("" if ships == 0 else ", with the ship in its halls" if ships == 1 else ", with the %d ships in its halls" % ships) + (" and up to %d landers" % int(g["landers"]) if int(g["landers"]) > 1 else "")
	_line(under, why + "." if why != "" else "%s on the way, %s." % [DockWorks.span(float(g["way_s"])), load_], Look.AMBER if why != "" else Look.MUTED)

func go_to(i: int, great := -1) -> void:
	if host.sim.cross_to_new_world(i, great):
		host.free_flight.let_go()
		host.new_view.read_native()
		close()
		host.voyage_desk.close()
	else:
		refresh()

# ---- The picture

func _process(delta: float) -> void:
	if not visible:
		return
	found_s = maxf(0.0, found_s - delta)
	if searching and not held:
		looked_s += delta
		blink_s -= delta
		if blink_s <= 0.0:
			blink_s = BLINK_S
			second = not second
	sky.queue_redraw()

## The circle in which to look, once it is narrowed down. Empty while there is none.
func hint() -> Vector3:
	var need := maxf(better, clampf(maxf((misses - 2)*0.25, (looked_s - 40.0)/60.0), 0.0, 1.0))
	return host.sim.get_sky_hint(lerpf(0.42, 0.13, need)) if need > 0.0 else Vector3.ZERO

func sky_input(on: Control, event: InputEvent) -> void:
	if not searching:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			on.grab_focus()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		on.grab_focus()
		mark(event.position/on.size)
	elif event is InputEventKey and event.pressed:
		var step: Vector2 = {KEY_LEFT:Vector2(-1, 0), KEY_RIGHT:Vector2(1, 0), KEY_UP:Vector2(0, -1), KEY_DOWN:Vector2(0, 1)}.get(event.keycode, Vector2.ZERO)
		if step != Vector2.ZERO:
			cross_shown = true
			cross = (cross + step*Vector2(0.008, 0.011)*(1.0 if event.shift_pressed else 1.8)).clamp(Vector2.ZERO, Vector2.ONE)
			on.accept_event()
		elif event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and not event.echo:
			if cross_shown:
				mark(cross)
			on.accept_event()

func _near(stars: PackedFloat32Array, at: Vector2, most: float) -> int:
	var best := -1
	for i in range(0, stars.size(), 4):
		var d := Vector2(stars[i], stars[i + 1]).distance_to(at)
		if d < most:
			most = d
			best = i
	return best

## Is it this one? If not, says what the player was looking at instead.
func mark(at: Vector2) -> bool:
	if not searching:
		return false
	if host.sim.mark_sky(at):
		found_at = at
		found_s = 4.0
		_search(false)
		var w: Dictionary = worlds[-1]
		say("It moved, so it goes round the sun as you do. Nobody has seen it before you. On the chart it is called %s." % w["call"], Look.GREEN)
		back_button.grab_focus()
		return true
	misses += 1
	var a := _near(plates[0], at, 0.026)
	var b := _near(plates[1], at, 0.026)
	var text := "There is nothing there. Look for a dot that is in one place first, and then a little way off."
	if a >= 0 and b >= 0:
		text = "That one stands still. It only burns brighter in one of the pictures: some stars do." if absf(plates[0][a + 2] - plates[1][b + 2]) > 0.1 else "That one is at the same place in both. It is a star, and very far away."
	elif a >= 0 or b >= 0:
		text = "That is in only one of the pictures, and nowhere near it in the other. Something struck the eye while it was open."
	if misses == 3:
		text += " The circle shows where to look."
	say(text, Look.AMBER)
	return false

func draw_sky(on: Control) -> void:
	var size := on.size
	on.draw_rect(Rect2(Vector2.ZERO, size), Color(0.018, 0.024, 0.036))
	if searching:
		_draw_plate(on, size)
	else:
		_draw_chart(on, size)
	on.draw_rect(Rect2(Vector2.ZERO, size), Look.ICE if on.has_focus() and searching else Look.LINE, false, 1.0)

func _draw_plate(on: Control, size: Vector2) -> void:
	var stars: PackedFloat32Array = plates[1 if second else 0]
	for i in range(0, stars.size(), 4):
		var p := Vector2(stars[i], stars[i + 1])*size
		var bright := stars[i + 2]
		var ink := Color(1.0, 0.82, 0.66).lerp(Color(0.72, 0.84, 1.0), stars[i + 3])
		var r := 0.9 + 2.3*bright
		for k in range(4):
			on.draw_circle(p, r*(1.4 + 0.6*k), Color(ink, 0.03 + 0.05*bright), true, -1.0, true)
		on.draw_circle(p, r, Color(ink, 0.35 + 0.65*bright), true, -1.0, true)
	var h := hint()
	if h.z > 0.0:
		var points := PackedVector2Array()
		for i in range(65):
			points.append((Vector2(h.x, h.y) + Vector2(cos(TAU*i/64.0), sin(TAU*i/64.0))*h.z)*size)
		on.draw_polyline(points, Color(Look.ICE, 0.55), 1.5, true)
	if cross_shown:
		var c := cross*size
		for way in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			on.draw_line(c + way*7.0, c + way*18.0, Look.AMBER, 1.5, true)
	on.draw_string(on.get_theme_default_font(), Vector2(14, 25), "PICTURE 2" if second else "PICTURE 1", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Look.MUTED)

## From above, the sun in the middle. Roads far out are drawn closer together than they are.
func _far(au: float, size: Vector2) -> float:
	return size.y*0.5*lerpf(0.13, 0.94, clampf(log(au/0.2)/log(12.5/0.2), 0.0, 1.0))

func _draw_chart(on: Control, size: Vector2) -> void:
	var font := on.get_theme_default_font()
	var mid := size*0.5
	var ink := StarDesk.ink_of(info["sun"]) if info.has("sun") else Color.WHITE
	for i in range(5):
		on.draw_circle(mid, 7.0 + i*5.0, Color(1.0, 0.82, 0.52, 0.10)*ink)
	on.draw_circle(mid, 6.0, Color(1.0, 0.93, 0.78)*ink, true, -1.0, true)
	var t := float(host.sim.get_tick())*1.0e-6
	# At another sun the ship waits out where the stones of ice are.
	var out := 1.0 if info.get("our_sun", true) else 12.0
	on.draw_arc(mid, _far(out, size), 0.0, TAU, 96, Color(Look.ICE, 0.35), 1.0, true)
	var home := mid + Vector2.from_angle(-TAU*fposmod(t/28800.0, 1.0))*_far(out, size)
	on.draw_circle(home, 4.0, Look.ICE, true, -1.0, true)
	on.draw_string(font, home + Vector2(8, 5), "You", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Look.ICE)
	for w in worlds:
		var r := _far(float(w["orbit_au"]), size)
		var at := mid + Vector2.from_angle(-TAU*fposmod(t/float(w["year_s"]) + float(w["year_from"]), 1.0))*r
		var look := Looks.of(w)
		var c: Vector3 = (look["land_a"] as Vector3).lerp(look["low"], 0.5*float(look["thick"]))
		c = c/maxf(0.01, maxf(c.x, maxf(c.y, c.z)))*0.95
		on.draw_arc(mid, r, 0.0, TAU, 128, Color(Look.LINE, 0.9), 1.0, true)
		on.draw_circle(at, 3.5 + 3.5*sqrt(float(w["radius_km"])/6400.0), Color(c.x, c.y, c.z), true, -1.0, true)
		on.draw_string_outline(font, at + Vector2(11, 5), Notes.called(w), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0.018, 0.024, 0.036))
		on.draw_string(font, at + Vector2(11, 5), Notes.called(w), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Look.INK)
		if found_s > 0.0 and w == worlds[-1]:
			var ring := 1.0 - fposmod(found_s, 1.0)
			on.draw_arc(at, 10.0 + 26.0*ring, 0.0, TAU, 48, Color(Look.GREEN, 1.0 - ring), 2.0, true)

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
