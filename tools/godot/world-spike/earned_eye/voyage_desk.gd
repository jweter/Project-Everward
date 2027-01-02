extends CanvasLayer
## Where to (docs/VOYAGE_MK1.md): every place the whole probe can go, what is there, how long it
## takes and what gas it needs. Picking one draws the road; the player still has to fly onto it.
const Look := preload("res://earned_eye/interface_theme.gd")
const DockWorks := preload("res://earned_eye/dock_works.gd")
const OrbitChart := preload("res://earned_eye/orbit_chart.gd")

const STARS := -11                        # and of those round other suns (docs/OTHER_STARS_MK1.md)
const SKY := -10                          # the row of all the others that go round the sun (docs/NEW_WORLDS_MK1.md)
const WORLD := -9                         # the row of the living world, which is on no road round this moon

var host: Node
var shade: ColorRect
var here: Label
var chart: Control
var note: Label
var forget_button: Button
var relief_button: Button
var cancel: Button
var rows: Array[Dictionary] = []          # one for each place, home first: {place, box, about, cost, go}
var focus_before: Control
var world_row: Dictionary
var sky_row: Dictionary
var star_row: Dictionary

func mount(eye: Node) -> void:
	name = "VoyageDesk"
	host = eye
	layer = 40
	shade = ColorRect.new()
	shade.color = Color(0, 0, 0, 0.50)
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
	column.custom_minimum_size.x = 1010
	column.add_theme_constant_override("separation", 9)
	box.add_child(column)
	column.add_child(_label("WHERE TO", "HeadingLabel"))
	here = _label("", "")
	here.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(here)
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 20)
	column.add_child(both)
	chart = OrbitChart.new()
	chart.names = false
	chart.custom_minimum_size = Vector2(320, OrbitChart.TALL)
	both.add_child(chart)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 17)
	list.alignment = BoxContainer.ALIGNMENT_CENTER
	both.add_child(list)
	for place in range(-1, DockWorks.LOOKS.size()):
		rows.append(_row(list, place))
	world_row = _row(list, WORLD)
	sky_row = _row(list, SKY)
	star_row = _row(list, STARS)
	note = _label("", "MutedLabel")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(note)
	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", 12)
	column.add_child(last)
	relief_button = _button(last, "", ask_relief)
	forget_button = _button(last, "Forget the road", forget)
	cancel = _button(last, "Not now [Esc]", close)
	hide()

func _label(text: String, kind: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = kind
	return label

func _button(under: Node, text: String, act: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(act)
	under.add_child(button)
	return button

func _row(under: Node, place: int) -> Dictionary:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	under.add_child(line)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	line.add_child(words)
	var about := _label("", "")
	var cost := _label("", "MutedLabel")
	for label in [about, cost]:
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		words.add_child(label)
	var go := _button(line, "Go there" if place >= 0 else "Go home", choose.bind(place))
	go.custom_minimum_size.x = 120
	return {"place":place, "box":line, "about":about, "cost":cost, "go":go}

func open() -> void:
	focus_before = get_viewport().gui_get_focus_owner()
	refresh()
	show()
	for row in rows + [world_row, sky_row, star_row]:
		if row["box"].visible and not row["go"].disabled:
			row["go"].grab_focus()
			return
	(relief_button if relief_button.visible and not relief_button.disabled else cancel).grab_focus()

func close() -> void:
	hide()
	if is_instance_valid(focus_before) and focus_before.is_visible_in_tree():
		focus_before.grab_focus()

func choose(place: int) -> void:
	if place == WORLD:
		to_world()
		return
	if place == SKY:
		close()
		host.new_world_desk.open()
		return
	if place == STARS:
		close()
		host.star_desk.open()
		return
	if not host.sim.plot_voyage(place, host.free_flight.stand_side(place)):
		refresh()
		return
	close()
	host.last_command = "The road to %s is drawn. The computer brakes at the other end." % host.free_flight.name_of(place)

## The blue light (docs/LIVING_WORLD_MK1.md): first looked at, then gone to.
func to_world() -> void:
	var it: Dictionary = host.sim.get_living_world()
	if host.sim.cross_to_world() if it["read"] else host.sim.read_world_light(true):
		host.free_flight.let_go()
		host.living_view.read_native()
		close()
	else:
		refresh()

func _show_world() -> void:
	var it: Dictionary = host.sim.get_living_world() if host.sim.has_method("get_living_world") else {}
	world_row["box"].visible = not it.is_empty()
	if it.is_empty():
		return
	world_row["go"].text = "Go there" if it["read"] else "Look at it"
	world_row["about"].text = "A blue light that moves among the stars" if not it["read"] else String(it["name"]) if String(it["name"]) != "" else "The world with air and life"
	var why := String(it["blocker"]) if it["read"] else ""
	world_row["cost"].text = why + "." if why != "" else "%s on the way.   %.0f kg of gas, there and back%s" % [DockWorks.span(float(it["way_s"])), ceilf(float(it["need_gas_kg"])), ".   %.0f kg of iron for a lander" % float(it["need_iron_kg"]) if float(it["need_iron_kg"]) > 0.0 else ""] if it["read"] else "It is on no road round this moon. Hold still and take in its light."
	world_row["cost"].add_theme_color_override("font_color", Look.AMBER if why != "" else Look.MUTED)
	world_row["go"].disabled = why != ""

func _show_sky() -> void:
	var far: Dictionary = host.sim.get_stars() if host.sim.has_method("get_stars") else {}
	star_row["box"].visible = far.get("open", false)
	if far.get("open", false):
		var known: int = far["stars"].filter(func(s): return int(s["index"]) >= 0).size()
		var made := int(far["sail"])
		star_row["about"].text = "Other stars"
		star_row["cost"].text = "Each of them is a sun. Watch the light of one, and see whether something passes in front of it." if known == 0 else "You know of worlds round %d of them. %s" % [known, "The sail is ready." if made >= int(far["sail_parts"]) else "The sail has %d of %d petals." % [made, int(far["sail_parts"])]]
		star_row["go"].text = "Look"
	var it: Dictionary = host.sim.get_new_worlds() if host.sim.has_method("get_new_worlds") else {}
	sky_row["box"].visible = it.get("open", false)
	if not it.get("open", false):
		return
	var many := int(it["found"])
	sky_row["about"].text = "Other worlds round your sun" if many > 0 else "Is there anything else out there?"
	sky_row["cost"].text = "You have found %d of them, and landed at %d places." % [many, int(it["landed"])] if many > 0 else "Worlds wander among the stars. Two pictures of the sky, and you may see one move."
	sky_row["go"].text = "Choose" if many > 0 else "Search"

func forget() -> void:
	host.sim.forget_voyage()
	host.last_command = "You stay where you are."
	close()

func ask_relief() -> void:
	if host.sim.call_relief():
		host.last_command = "The dock sends gas after you."
	close()

static func bill(q: Dictionary) -> String:
	return "%s on the way.   %.0f kg of gas%s" % [DockWorks.span(float(q["way_s"])), ceilf(float(q["need_kg"])), "" if int(q["place"]) < 0 else ", there and back"]

func refresh() -> void:
	var v: Dictionary = host.sim.get_voyage()
	var works: Dictionary = host.sim.get_works()
	if v.is_empty() or works.is_empty():
		return
	chart.ship_at = int(v["at"])
	chart.ship_to = int(v["to"])
	chart.show_works(works)
	var gas := float(host.flying_free.get("gas_kg", 0.0))
	here.text = "You are at %s, with %.0f kg of gas on board." % [host.free_flight.name_of(int(v["at"])), gas]
	if v["plotted"]:
		here.text += " The road to %s is drawn." % host.free_flight.name_of(int(v["to"]))
	for row in rows:
		var q: Dictionary = v["places"][int(row["place"]) + 1]
		row["box"].visible = bool(q["known"]) and not bool(q["here"])
		if not row["box"].visible:
			continue
		row["about"].text = "The rock with your dock" if int(q["place"]) < 0 else "%d   %s" % [int(q["place"]) + 1, DockWorks.tell(works["bodies"][int(q["place"])])]
		var why := String(q["blocker"])
		row["cost"].text = bill(q) if why.is_empty() or why.begins_with("It takes") else why + "."
		row["cost"].add_theme_color_override("font_color", Look.AMBER if not why.is_empty() else Look.MUTED)
		row["go"].disabled = not why.is_empty() or int(v["to"]) == int(q["place"])
	_show_world()
	_show_sky()
	forget_button.visible = v["plotted"]
	relief_button.visible = v["stranded"]
	relief_button.text = "Ask the dock for %.0f kg of gas" % float(v["relief_kg"]) if float(v["relief_s"]) <= 0.0 else "Gas arrives in %s" % DockWorks.span(float(v["relief_s"]))
	relief_button.disabled = float(v["relief_s"]) > 0.0
	note.text = "There is too little gas on board for any way home. The dock can send some after you." if v["stranded"] else "Hold still beside your dock and it fills your tank." if v["home"] and float(v["places"].map(func(q): return float(q.get("need_kg", 0.0))).max()) > gas else ""
	if note.text == "" and works["bodies"][host.free_flight.OLD_PLACE]["seen"] and not v["places"][host.free_flight.OLD_PLACE + 1]["been"] and host.sim.has_method("get_old_wrecks"):
		note.text = "In your survey probe's picture two glints stand high above the great rock. They are not on any chart."
	note.visible = note.text != ""

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
