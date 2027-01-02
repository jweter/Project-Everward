extends CanvasLayer
## Other stars (docs/OTHER_STARS_MK1.md): where they stand round the ship, and one long look at the
## light of each. A world that passes in front of its sun takes a little of its light, always after
## the same time. Folded at that time the dips lie on each other, and the world is found. Then a sail
## is made, petal by petal, and the ship can go.
const Look := preload("res://earned_eye/interface_theme.gd")
const DockWorks := preload("res://earned_eye/dock_works.gd")
const Star := preload("res://earned_eye/star_shaders.gd")
const KINDS := {"M":"A small red star", "K":"An orange star", "G":"A yellow star, much like your own", "F":"A white star", "A":"A blue-white star", "B":"A hot blue star", "O":"A hot blue star"}
const HINT_STEP := 0.05

## The map, or the two strips of light.
class Plate extends Control:
	var desk: CanvasLayer
	func _draw() -> void:
		desk.draw_plate(self)
	func _gui_input(event: InputEvent) -> void:
		desk.plate_input(self, event)

## Six petals, filled as they are made.
class Petals extends Control:
	var made := 0
	func _draw() -> void:
		for i in range(6):
			var way := Vector2.from_angle(TAU*i/6.0 - PI*0.5)
			var side := way.orthogonal()
			var shape := PackedVector2Array([way*5.0, way*27.0 + side*14.0, way*31.0, way*27.0 - side*14.0])
			for k in range(4):
				shape[k] += size*0.5
			if i < made:
				draw_colored_polygon(shape, Color(0.90, 0.74, 0.50))
			shape.append(shape[0])
			draw_polyline(shape, Look.LINE if i >= made else Look.AMBER, 1.2, true)

var host: Node
var shade: ColorRect
var title: Label
var words: Label
var plate: Control
var told: Label
var card: VBoxContainer
var head: Label
var about: Label
var road: Label
var name_box: LineEdit
var petals: Petals
var sail_words: Label
var sail_button: Button
var watch_button: Button
var go_button: Button
var fold_line: HBoxContainer
var slider: HSlider
var fold_words: Label
var mark_button: Button
var back_button: Button
var info: Dictionary = {}
var stars: Array = []
var chosen := 0
var watching := false
var light := PackedFloat32Array()
var dips := 0
var steady := false
var sharp := 0.0
var misses := 0
var looked_s := 0.0
var scan: Array = []                 # sharpness of every fold, worked out a few at a time
var turn := Vector2(0.5, 0.45)       # of the map
var dragging := false
var asked_s := 0.0
var focus_before: Control

func mount(eye: Node) -> void:
	name = "StarDesk"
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
	title = _label(column, 1060, "HeadingLabel")
	words = _label(column, 1060)
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 20)
	column.add_child(both)
	plate = Plate.new()
	plate.desk = self
	plate.custom_minimum_size = Vector2(680, 430)
	plate.focus_mode = Control.FOCUS_ALL
	plate.clip_contents = true
	both.add_child(plate)
	card = VBoxContainer.new()
	card.custom_minimum_size.x = 360
	card.add_theme_constant_override("separation", 9)
	both.add_child(card)
	head = _label(card, 360, "HeadingLabel")
	about = _label(card, 360)
	road = _label(card, 360)
	name_box = LineEdit.new()
	name_box.max_length = 24
	name_box.placeholder_text = "Give this sun a name"
	name_box.text_submitted.connect(func(_t): give_name())
	card.add_child(name_box)
	var first := HBoxContainer.new()
	first.add_theme_constant_override("separation", 12)
	card.add_child(first)
	watch_button = _button(first, "Watch its light", watch)
	go_button = _button(first, "Go there", go)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_child(gap)
	var sail := HBoxContainer.new()
	sail.add_theme_constant_override("separation", 14)
	card.add_child(sail)
	petals = Petals.new()
	petals.custom_minimum_size = Vector2(70, 70)
	sail.add_child(petals)
	var beside := VBoxContainer.new()
	beside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sail.add_child(beside)
	sail_words = _label(beside, 260)
	sail_button = _button(beside, "", make_petal)
	sail_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	fold_line = HBoxContainer.new()
	fold_line.add_theme_constant_override("separation", 14)
	column.add_child(fold_line)
	fold_words = Label.new()
	fold_words.custom_minimum_size.x = 190
	fold_line.add_child(fold_words)
	slider = HSlider.new()
	slider.step = 0.01
	slider.custom_minimum_size = Vector2(600, 30)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(_v): _folded())
	slider.gui_input.connect(_slide)
	fold_line.add_child(slider)
	mark_button = _button(fold_line, "They lie on each other", mark)
	told = _label(column, 1060)
	told.custom_minimum_size.y = 24
	var last := HBoxContainer.new()
	column.add_child(last)
	back_button = _button(last, "Back [Esc]", back)
	hide()

func _label(under: Node, wide: float, kind := "") -> Label:
	var label := Label.new()
	label.theme_type_variation = kind
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = wide
	under.add_child(label)
	return label

func _button(under: Node, text: String, act: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(act)
	under.add_child(button)
	return button

static func called(s: Dictionary) -> String:
	return String(s["name"]) if String(s["name"]) != "" else String(s["call"])

## Is there anything to open?
func able() -> bool:
	return host.sim != null and host.sim.has_method("get_stars") and host.sim.get_stars().get("open", false)

func open() -> void:
	if not able() or host.sim.get_stars()["asleep"]:
		return
	if not visible:
		focus_before = get_viewport().gui_get_focus_owner()
	told.text = ""
	watching = false
	refresh()
	# Begin with a star that can be gone to, or the nearest that still has something to show.
	chosen = 0
	for i in range(stars.size()):
		if int(stars[i]["index"]) >= 0 and int(stars[i]["visits"]) == 0:
			chosen = i
			break
	_texts()
	show()
	plate.grab_focus()

func close() -> void:
	hide()
	watching = false
	dragging = false
	if is_instance_valid(focus_before) and focus_before.is_visible_in_tree():
		focus_before.grab_focus()

func back() -> void:
	if watching:
		watching = false
		told.text = ""
		refresh()
		_texts()
		plate.grab_focus()
	else:
		close()

func refresh() -> void:
	var was: Variant = stars[chosen]["key"] if chosen < stars.size() else null
	info = host.sim.get_stars()
	stars = info["stars"]
	stars.sort_custom(func(a, b): return float(a["ly"]) < float(b["ly"]))
	chosen = 0
	for i in range(stars.size()):
		if stars[i]["key"] == was:
			chosen = i

func star() -> Dictionary:
	return stars[chosen] if chosen < stars.size() else {}

func say(text: String, ink: Color) -> void:
	told.text = text
	told.add_theme_color_override("font_color", ink)

func choose(i: int) -> void:
	if stars.is_empty():
		return
	chosen = posmod(i, stars.size())
	asked_s = 0.0
	told.text = ""
	_texts()

func _texts() -> void:
	var s := star()
	if s.is_empty():
		return
	title.text = "THE LIGHT OF " + called(s).to_upper() if watching else "OTHER STARS"
	words.text = ("Above: its light, one point for every look. Below: the same light, cut into pieces that are laid over each other. Change how many pieces until the dips fall on one place." if not steady else "Its light, one point for every look.") if watching else "The nearest suns, as they stand round you. Turn the map with the mouse, and click on a star. Each ring is four light years."
	head.text = called(s)
	about.text = ("The sun you woke under." if s["ours"] else KINDS[s["letter"]] + ".") + (" " + _worlds(s) if not s["ours"] else "")
	var why := String(s["blocker"])
	road.text = "%.1f light years. The sail needs about %d years." % [float(s["ly"]), int(round(float(s["years"])))] + (" " + why + "." if why != "" else "")
	road.add_theme_color_override("font_color", Look.AMBER if why != "" else Look.MUTED)
	name_box.visible = int(s["visits"]) > 0 and not s["ours"]
	if name_box.visible and not name_box.has_focus():
		name_box.text = String(s["name"])
	watch_button.visible = not watching and int(s["visits"]) == 0 and (int(s["index"]) == -2 or s["more"])
	watch_button.disabled = String(info["watch_blocker"]) != ""
	watch_button.tooltip_text = String(info["watch_blocker"])
	go_button.visible = not watching
	go_button.disabled = why != ""
	go_button.text = "Yes, sleep for %d years" % int(round(float(s["years"]))) if asked_s > 0.0 else "Go there"
	var made := int(info["sail"])
	petals.made = made
	petals.queue_redraw()
	var whole: bool = made >= int(info["sail_parts"])
	sail_words.text = ("The sail is ready. Light alone will push you." if int(info.get("beam", 0)) == 0 else "The sail is ready. On every way from or to your sun, your beam gives it %d%% of the speed of light." % roundi(pow(2.0, int(info["beam"])))) if whole else "A sail of iron film, %d of %d petals. Light pushes it, and it needs no gas." % [made, int(info["sail_parts"])]
	sail_button.visible = not whole
	sail_button.text = "Make a petal, %.0f kg of iron" % float(info["sail_part_kg"])
	sail_button.disabled = String(info["sail_blocker"]) != ""
	if sail_button.visible and sail_button.disabled:
		sail_words.text += " " + String(info["sail_blocker"]) + "."
	fold_line.visible = watching and not steady
	back_button.text = "Back to the stars [Esc]" if watching else "Back [Esc]"
	plate.queue_redraw()

func _worlds(s: Dictionary) -> String:
	var n := int(s["found"])
	if int(s["visits"]) > 0:
		return "You have been there, and know %d of its worlds." % n
	if s.get("pointed", false):
		return "Another people pointed to this star, and a world passes in front of it. That is a place to go."
	return "Nobody has watched it yet." if int(s["index"]) == -2 else "%s in front of it. That is a place to go." % ("One world passes" if n == 1 else "%d worlds pass" % n)

func give_name() -> void:
	var s := star()
	if host.sim.name_star(int(s["index"]), name_box.text.strip_edges()):
		name_box.release_focus()
		refresh()
		_texts()
		say("From now on it is called %s." % called(star()), Look.GREEN)
	else:
		say("A name has letters, digits and spaces.", Look.AMBER)

func make_petal() -> void:
	if host.sim.make_sail_part():
		refresh()
		_texts()
		say("The last petal is made. The sail is folded at your bow, thinner than a hair and wider than a field." if int(info["sail"]) >= int(info["sail_parts"]) else "A petal is rolled out, thin enough for light to push. It lies folded at your bow.", Look.GREEN)
	else:
		refresh()
		_texts()

## It is a long time, so it is asked twice.
func go() -> void:
	var s := star()
	if asked_s <= 0.0:
		asked_s = 8.0
		say("Everything here goes on without you for %d years. What you grew will have grown, and you can come back." % int(round(float(s["years"]))), Look.ICE)
		_texts()
		return
	asked_s = 0.0
	if host.sim.cross_to_star(int(s["index"])):
		host.free_flight.let_go()
		host.star_view.read_native()
		close()
		host.voyage_desk.close()
		host.new_world_desk.close()
	else:
		refresh()
		_texts()

# ---- One long look

func watch() -> void:
	if star().is_empty() or String(info["watch_blocker"]) != "":
		return
	watching = true
	misses = 0
	told.text = ""
	_read_light()
	if not steady:
		slider.grab_focus()

func _read_light() -> void:
	var it: Dictionary = host.sim.get_star_light(star()["key"])
	light = it["light"]
	dips = int(it["dips"])
	steady = it["steady"]
	looked_s = 0.0
	scan = []
	slider.min_value = float(info["least"])
	slider.max_value = float(info["most"])
	slider.set_value_no_signal(lerpf(float(info["least"]), float(info["most"]), 0.5))
	if steady:
		say("Its light is steady." + (" Worlds may still go round it, only not in front of it as seen from here." if dips == 0 else " Nothing else passes in front of it."), Look.MUTED)
	_folded()
	_texts()

func _folded() -> void:
	sharp = host.sim.get_star_sharp(star()["key"], slider.value) if watching and not steady else 0.0
	fold_words.text = "Cut into %.2f pieces" % slider.value
	plate.queue_redraw()

func _slide(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		var step: float = {KEY_LEFT:-1.0, KEY_RIGHT:1.0}.get(event.keycode, 0.0)
		if step != 0.0:
			slider.value += step*(0.01 if event.shift_pressed else 0.05)
			slider.accept_event()
		elif event.keycode in [KEY_ENTER, KEY_KP_ENTER] and not event.echo:
			mark()
			slider.accept_event()

## Do the dips lie on each other? If not, says what the player sees instead.
func mark() -> bool:
	if not watching or steady:
		return false
	var s := star()
	if host.sim.mark_star(s["key"], slider.value):
		var of := int(round(slider.value))
		refresh()
		_read_light()
		say("Something passed in front of it %d times while you watched, and always after the same time. It is a world. " % of + ("You can go there." if steady else "And something else is hidden in what is left."), Look.GREEN)
		if steady:
			back_button.grab_focus()
		return true
	misses += 1
	var key: Vector4i = s["key"]
	if sharp > 0.5 and [2.0, 3.0].any(func(k): return slider.value*k <= slider.max_value and host.sim.get_star_sharp(key, slider.value*k) > 0.6):
		say("There are dips, but more than one. A single world makes a single dip. Cut it into more pieces, twice or three times as many.", Look.AMBER)
	else:
		say("The dips are still smeared out. Go slowly, and watch for a dark place in the lower strip." + (" The mark under the strip shows where to look." if misses >= 2 else ""), Look.AMBER)
	return false

## A few folds are tried in every frame, so that there is help when it is wanted.
func _scan_some() -> void:
	var many := int(round((slider.max_value - slider.min_value)/HINT_STEP)) + 1
	for k in range(8):
		if scan.size() < many:
			scan.append(host.sim.get_star_sharp(star()["key"], slider.min_value + scan.size()*HINT_STEP))

## Where the right fold is, or 0 while nobody needs to be told.
func hint() -> float:
	if not watching or steady or misses < 2 and looked_s < 60.0 or scan.is_empty() or scan.size() < int(round((slider.max_value - slider.min_value)/HINT_STEP)) + 1:
		return 0.0
	# Half as many pieces look nearly as sharp, so the last of the sharp ones is the right one.
	var top: float = scan.max()
	var at := scan.size() - 1
	while at > 0 and scan[at] < 0.85*top:
		at -= 1
	for k in range(maxi(0, at - 6), at + 1):
		if scan[k] > scan[at]:
			at = k
	return slider.min_value + at*HINT_STEP

# ---- The picture

func _process(delta: float) -> void:
	if not visible:
		return
	if watching and not steady:
		looked_s += delta
		_scan_some()
		if hint() > 0.0:
			plate.queue_redraw()
	if asked_s > 0.0:
		asked_s -= delta
		if asked_s <= 0.0:
			_texts()

## Where a star stands in the picture of the map. z: how near it is to the eye.
func spot(at: Vector3, size: Vector2) -> Vector3:
	var p := at.rotated(Vector3.UP, turn.x).rotated(Vector3.RIGHT, turn.y)
	var near := 1.0 + p.z*0.018
	var one := size.y*0.5*0.92/float(info["reach_ly"])
	return Vector3(size.x*0.5 + p.x*one*near, size.y*0.5 - p.y*one*near, p.z)

func plate_input(on: Control, event: InputEvent) -> void:
	if watching:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = event.pressed
		if event.pressed:
			on.grab_focus()
			var best := -1
			var least := 26.0
			for i in range(stars.size()):
				var p := spot(stars[i]["at"], on.size)
				var d: float = Vector2(p.x, p.y).distance_to(event.position)
				if d < least:
					least = d
					best = i
			if best >= 0:
				choose(best)
	elif event is InputEventMouseMotion and dragging:
		turn = Vector2(turn.x + event.relative.x*0.008, clampf(turn.y + event.relative.y*0.008, -1.4, 1.4))
		on.queue_redraw()
	elif event is InputEventKey and event.pressed:
		var step: int = {KEY_LEFT:-1, KEY_UP:-1, KEY_RIGHT:1, KEY_DOWN:1}.get(event.keycode, 0)
		if step != 0:
			choose(chosen + step)
			on.accept_event()
		elif event.keycode in [KEY_ENTER, KEY_KP_ENTER] and not event.echo:
			watch()
			on.accept_event()

func draw_plate(on: Control) -> void:
	on.draw_rect(Rect2(Vector2.ZERO, on.size), Color(0.018, 0.024, 0.036))
	if not info.is_empty():
		if watching:
			_draw_light(on, on.size)
		else:
			_draw_map(on, on.size)
	on.draw_rect(Rect2(Vector2.ZERO, on.size), Look.ICE if on.has_focus() else Look.LINE, false, 1.0)

static func ink_of(s: Dictionary) -> Color:
	var c := Star.ink(float(s["heat_k"]))
	return Color(c.x, c.y, c.z)

func _draw_map(on: Control, size: Vector2) -> void:
	var font := on.get_theme_default_font()
	for r in range(4, int(info["reach_ly"]) + 1, 4):
		var ring := PackedVector2Array()
		for i in range(73):
			var p := spot(Vector3(cos(TAU*i/72.0), 0, sin(TAU*i/72.0))*r, size)
			ring.append(Vector2(p.x, p.y))
		on.draw_polyline(ring, Color(Look.LINE, 0.55), 1.0, true)
	var order := range(stars.size())
	order.sort_custom(func(a, b): return spot(stars[a]["at"], size).z < spot(stars[b]["at"], size).z)
	var me := size*0.5
	if not star().is_empty():
		var to := spot(star()["at"], size)
		on.draw_dashed_line(me, Vector2(to.x, to.y), Color(Look.AMBER, 0.7), 1.2, 6.0, true, true)
	on.draw_circle(me, 3.5, Look.ICE, true, -1.0, true)
	on.draw_string(font, me + Vector2(8, 16), "You", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Look.ICE)
	for i in order:
		var s: Dictionary = stars[i]
		var p := spot(s["at"], size)
		var at := Vector2(p.x, p.y)
		var flat_ := spot((s["at"] as Vector3)*Vector3(1, 0, 1), size)
		on.draw_line(at, Vector2(flat_.x, flat_.y), Color(Look.LINE, 0.8), 1.0, true)
		var ink := ink_of(s)
		var r := (2.2 + 1.9*sqrt(float(s["radius"])))*(1.0 + p.z*0.02)
		for k in range(4):
			on.draw_circle(at, r*(1.5 + 0.8*k), Color(ink, 0.10), true, -1.0, true)
		on.draw_circle(at, r, ink.lerp(Color.WHITE, 0.35), true, -1.0, true)
		if int(s["index"]) != -2:
			on.draw_arc(at, r + 7.0, 0.0, TAU, 40, Look.GREEN if int(s["visits"]) > 0 else Look.ICE, 1.3, true)
		if i == chosen:
			on.draw_arc(at, r + 11.0, 0.0, TAU, 40, Look.AMBER, 1.6, true)
		if i == chosen or int(s["index"]) != -2:
			on.draw_string_outline(font, at + Vector2(r + 14, 5), called(s), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0.018, 0.024, 0.036))
			on.draw_string(font, at + Vector2(r + 14, 5), called(s), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Look.INK if i == chosen else Look.MUTED)

func _draw_light(on: Control, size: Vector2) -> void:
	var font := on.get_theme_default_font()
	var ink := ink_of(star())
	var n := light.size()
	var half := size.y*0.5
	var tall := (half - 46.0)/0.040
	var mid := 30.0 + (half - 46.0)*0.38
	if steady:
		half = size.y
	on.draw_string(font, Vector2(14, 22), "ITS LIGHT, MONTH AFTER MONTH", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Look.MUTED)
	for i in range(n):
		on.draw_rect(Rect2(14.0 + (size.x - 28.0)*i/n, mid - (light[i] - 1.0)*tall, 1.6, 1.6), Color(ink, 0.60))
	if steady:
		return
	on.draw_line(Vector2(0, half), Vector2(size.x, half), Look.LINE, 1.0)
	on.draw_string(font, Vector2(14, half + 20), "THE PIECES, LAID OVER EACH OTHER", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Look.MUTED)
	var bins := PackedFloat32Array()
	var many := PackedInt32Array()
	bins.resize(90)
	many.resize(90)
	var times := slider.value
	for i in range(n):
		var f := fposmod((i + 0.5)/n*times, 1.0)
		on.draw_rect(Rect2(14.0 + (size.x - 28.0)*f, half + mid - (light[i] - 1.0)*tall, 1.6, 1.6), Color(ink, 0.34))
		bins[int(f*90.0)] += light[i]
		many[int(f*90.0)] += 1
	var mean := PackedVector2Array()
	for b in range(90):
		if many[b] > 0:
			mean.append(Vector2(14.0 + (size.x - 28.0)*(b + 0.5)/90.0, half + mid - (bins[b]/many[b] - 1.0)*tall))
	on.draw_polyline(mean, Look.AMBER, 1.8, true)
	# How sharp it is, and where to look once that is wanted.
	var bar := Rect2(size.x - 224, half + 11, 210, 7)
	on.draw_rect(bar, Color(Look.LINE, 0.6))
	on.draw_rect(Rect2(bar.position, Vector2(bar.size.x*sharp, bar.size.y)), Look.GREEN if sharp > 0.75 else Look.AMBER)
	on.draw_string(font, bar.position + Vector2(-54, 9), "Sharp", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Look.MUTED)
	var h := hint()
	if h > 0.0:
		var span := slider.max_value - slider.min_value
		var line := Rect2(14, size.y - 12, size.x - 28, 3)
		on.draw_rect(line, Color(Look.LINE, 0.7))
		on.draw_rect(Rect2(line.position.x + line.size.x*((h - slider.min_value)/span - 0.02), line.position.y - 2, line.size.x*0.04, 7), Look.ICE)
		on.draw_circle(Vector2(line.position.x + line.size.x*(times - slider.min_value)/span, line.position.y + 1.5), 4.0, Look.AMBER, true, -1.0, true)

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		back()
		get_viewport().set_input_as_handled()
