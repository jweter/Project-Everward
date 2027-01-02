extends CanvasLayer
## Great ships (docs/GREAT_SHIPS_MK1.md): the player chooses a form, says what each of its twelve
## sections is to be, watches it grow near the sun, and sends it home under a name.
const Look := preload("res://earned_eye/interface_theme.gd")
const GreatView := preload("res://earned_eye/great_view.gd")
const Hull := preload("res://earned_eye/great_hull.gd")
const SwarmDesk := preload("res://earned_eye/swarm_desk.gd")
## name, what it is
const KINDS := {
	"foundry":["Foundry", "Melts and rolls its own metal. The next sections go faster, and so does building at home."],
	"reactor":["Reactor", "Three stars in bottles. They feed everything else."],
	"cooler":["Coolers", "Tall fins that give heat off to the dark. Without them it cooks."],
	"engine":["Engine", "No rocket bells: a field of tiles that throws charge and light. Set them opposite each other, or it turns round itself."],
	"garden":["Gardens", "Woods and lakes under glass. Whoever can walk there thinks better: all study goes faster."],
	"hangar":["Hangar", "Halls for whole fleets. Helps with everything a little."],
	"guard":["Guard", "Light guns that break stones in the way. At home they loosen rock for your diggers."]}
const FORMS := {
	"lattice":["Lattice", "An open frame with towns on its beams. Foundries count twice in it."],
	"rings":["Rings", "Three crossed rings. Their turning gives weight, so gardens count twice."],
	"facets":["Facets", "A closed body of plates with streets between them. Guards count twice."]}
const STAGES := ["Melting the metal", "Bringing it over", "Joining the hull", "Testing it"]
const NAMES := ["Long Morning", "Atlas", "First of Many"]

var host: Node
var shade: ColorRect
var world: SubViewport
var view: GreatView
var overlay: Over
var title: Label
var line: Label
var state: Label
var look: Button
var stage: Stage
var make: Button
var wait_heart: Button
var heart_row: HBoxContainer
var form_box: VBoxContainer
var form_buttons: Array[Button] = []
var form_line: Label
var send: Button
var work_box: VBoxContainer
var place_line: Label
var about: Label
var kind_buttons: Array[Button] = []
var drop: Button
var meters: Meters
var advice: Label
var name_row: HBoxContainer
var name_edit: LineEdit
var go: Button
var let_go: Button
var leave: Button
var told: Label
var yard: Dictionary = {}
var chosen := 0
var form := 0
var since := 0.0

func mount(eye: Node) -> void:
	name = "GreatDesk"
	host = eye
	layer = 41
	shade = ColorRect.new()
	shade.color = Color.BLACK
	shade.theme = Look.theme()
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var window := SubViewportContainer.new()
	window.stretch = true
	shade.add_child(window)
	window.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world = SubViewport.new()
	world.own_world_3d = true
	world.msaa_3d = Viewport.MSAA_4X
	world.render_target_update_mode = SubViewport.UPDATE_DISABLED
	window.add_child(world)
	view = GreatView.new()
	world.add_child(view)
	overlay = Over.new()
	overlay.desk = self
	shade.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var left := VBoxContainer.new()
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.add_child(left)
	left.anchor_right = 1.0
	left.offset_left = 26.0
	left.offset_right = -464.0
	left.offset_top = 18.0
	title = Look.text("GREAT SHIP", Look.TITLE, Look.INK, true)
	left.add_child(title)
	line = _label(left, "", "")
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", Look.box(Color(Look.BASALT, 0.90), 18, 12, 6, Look.LINE))
	shade.add_child(box)
	box.anchor_left = 1.0
	box.anchor_right = 1.0
	box.anchor_bottom = 1.0
	box.offset_left = -444.0
	box.offset_right = -14.0
	box.offset_top = 14.0
	box.offset_bottom = -14.0
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	box.add_child(column)
	state = _label(column, "", "")
	look = _button(column, "See it from your dock", look_up)
	stage = Stage.new()
	stage.custom_minimum_size = Vector2(0, 34)
	column.add_child(stage)
	heart_row = _row(column)
	make = _button(heart_row, "", make_heart)
	make.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	make.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wait_heart = _button(heart_row, "Wait for it", func(): close(false); host.center_desk.wait_for("heart"))
	form_box = VBoxContainer.new()
	form_box.add_theme_constant_override("separation", 7)
	column.add_child(form_box)
	_label(form_box, "Its form", "HeadingLabel")
	var row := _row(form_box)
	var group := ButtonGroup.new()
	for i in range(FORMS.size()):
		var b := _button(row, FORMS.values()[i][0], pick_form.bind(i))
		b.toggle_mode = true
		b.button_group = group
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		form_buttons.append(b)
	form_line = _label(form_box, "", "")
	send = _button(form_box, "", send_heart)
	work_box = VBoxContainer.new()
	work_box.add_theme_constant_override("separation", 7)
	column.add_child(work_box)
	place_line = _label(work_box, "", "HeadingLabel")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 7)
	grid.add_theme_constant_override("v_separation", 6)
	work_box.add_child(grid)
	for i in range(KINDS.size()):
		var b := KindButton.new()
		b.kind = i
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(0, 40)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.tooltip_text = KINDS.values()[i][1]
		b.pressed.connect(ask.bind(i))
		b.mouse_entered.connect(tell.bind(i))
		b.focus_entered.connect(tell.bind(i))
		grid.add_child(b)
		kind_buttons.append(b)
	drop = _button(grid, "Leave it open", take_back)
	drop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	about = _label(work_box, "", "MutedLabel")
	about.custom_minimum_size = Vector2(0, 42)
	meters = Meters.new()
	meters.custom_minimum_size = Vector2(0, 104)
	work_box.add_child(meters)
	advice = _label(work_box, "", "")
	name_row = _row(work_box)
	name_edit = LineEdit.new()
	name_edit.max_length = 24
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.text_submitted.connect(func(_t): set_out())
	name_row.add_child(name_edit)
	go = _button(name_row, "Send it home", set_out)
	let_go = _button(column, "", pass_time)
	var room := Control.new()
	room.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(room)
	told = _label(column, "", "")
	told.add_theme_color_override("font_color", Look.ICE)
	leave = _button(_row(column), "Back to your star [Esc]", close)
	hide()

func _row(under: Node) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	under.add_child(row)
	return row

func _label(under: Node, text: String, kind: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = kind
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	under.add_child(label)
	return label

func _button(under: Node, text: String, act: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(act)
	under.add_child(button)
	return button

func great() -> Dictionary:
	var works: Dictionary = host.sim.get_works() if host.sim.has_method("get_works") else {}
	return works.get("station", {}).get("sun", {}).get("great", {})

## The one that is being built, or else the last that was.
func ship() -> Dictionary:
	return yard["ships"][-1] if not yard.get("ships", []).is_empty() else {}

func open() -> bool:
	yard = great()
	if not yard.get("open", false):
		return false
	host.swarm_desk.close()
	form = maxi(0, yard["forms"].find_custom(func(f): return not String(f["blocker"]).begins_with("You have")))
	told.text = ""
	chosen = maxi(0, _next_open(-1))
	show()
	world.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	refresh()
	(make if make.is_visible_in_tree() and not make.disabled else send if send.is_visible_in_tree() else kind_buttons[0] if work_box.visible else leave).grab_focus()
	return true

func close(back := true) -> void:
	if watching():
		host.time_lapse.stop("Back to normal time.")
	world.render_target_update_mode = SubViewport.UPDATE_DISABLED
	hide()
	if back:
		host.swarm_desk.open()

func _next_open(after: int) -> int:
	var s := ship()
	if s.is_empty():
		return 0
	for i in range(1, 13):
		var at := posmod(after + i, 12)
		if planned(s, at) < 0:
			return at
	return -1

## What is there, or is asked for.
static func planned(s: Dictionary, at: int) -> int:
	for o in s["orders"]:
		if int(o["at"]) == at:
			return int(o["kind"])
	return int(s["built"][at])

func choose(at: int) -> void:
	chosen = posmod(at, 12)
	view.chosen = chosen
	about.text = ""
	if visible:
		refresh()

func make_heart() -> void:
	if host.sim.make_at_dock("heart"):
		told.text = "The dock begins on the heart."
	refresh()

func pick_form(i: int) -> void:
	form = i
	refresh()

func send_heart() -> void:
	if host.sim.send_heart(FORMS.keys()[form]):
		told.text = "The heart is on its way to a stone near the sun."
		chosen = 0
	refresh()
	if work_box.visible:
		kind_buttons[0].grab_focus()

func ask(i: int) -> void:
	var was_empty := planned(ship(), chosen) < 0
	if host.sim.ask_section(chosen, KINDS.keys()[i]):
		told.text = ""
		yard = great()
		var next := _next_open(chosen)
		if was_empty and next >= 0:
			choose(next)
	refresh()

func take_back() -> void:
	host.sim.drop_section(chosen)
	refresh()

func tell(i: int) -> void:
	about.text = KINDS.values()[i][1]

func set_out() -> void:
	var words := name_edit.text.strip_edges()
	if words == "":
		words = name_edit.placeholder_text
	if host.sim.great_sets_out(words):
		told.text = "%s sets out for your station." % words
		let_go.grab_focus()
	else:
		told.text = "It needs a name of plain letters first."
	refresh()

func watching() -> bool:
	return host.time_lapse.active and host.time_lapse.asked == "great"

func look_up() -> void:
	close(false)
	host.free_flight.look_at_great(yard["ships"].size() - 1)
	host.step(0.0)

func pass_time() -> void:
	if watching():
		host.time_lapse.stop("Back to normal time.")
	elif host.time_lapse.start_for("great"):
		told.text = ""
	else:
		told.text = host.last_command
	refresh()

func refresh() -> void:
	yard = great()
	if not yard.get("open", false):
		close()
		return
	var works: Dictionary = host.sim.get_works()
	var making: bool = String(works["making"]) == "heart"
	var s := ship()
	var busy: bool = yard["at_work"]
	var home: bool = not busy and not s.is_empty() and not s["home"]
	var choosing: bool = not busy and not home and (making or yard["heart"] or s.is_empty())
	var why := String(yard["blocker"])
	# The picture: the ship, or the form that is thought of.
	if choosing:
		var empty: Array = []
		empty.resize(12)
		empty.fill(-1)
		view.read({"form":form, "built":empty, "orders":[], "work":0.0, "way_s":0.0, "real":false})
	else:
		view.read(s)
	title.text = String(s["name"]).to_upper() if not choosing and String(s["name"]) != "" else "GREAT SHIP"
	line.text = "1.2 km across. The dot is your probe." if choosing else "%s, 1.2 km across. %d of 12 sections stand." % [FORMS.values()[int(s["form"])][0], int(s["done"])] if busy else \
		"On its way to your station." if home else "It lies off your station. Look up from the dock."
	heart_row.visible = not making and not yard["heart"] and not busy and not home and yard["ships"].size() < 3
	make.text = "Make a heart: %.0f kg of iron, %.0f kg of heavy metal, %s" % [float(yard["iron_kg"]), float(yard["heavy_kg"]), SwarmDesk.span(float(yard["make_s"]))]
	make.disabled = why != ""
	wait_heart.visible = host.center_desk.only_waiting(why)
	form_box.visible = choosing
	for i in range(3):
		form_buttons[i].set_pressed_no_signal(i == form)
	form_line.text = FORMS.values()[form][1]
	var no := String(yard["forms"][form]["blocker"])
	send.text = "Begin: send the heart, %s on the way" % SwarmDesk.span(float(yard["way_s"])) if no == "" else no
	send.disabled = no != ""
	work_box.visible = busy
	look.visible = not busy and not choosing and host.free_flight != null and not host.free_flight.away()
	stage.visible = false
	if making:
		state.text = "The dock makes the heart: %.0f%%." % (100.0*float(works["make_share"]))
	elif choosing:
		state.text = "The heart lies ready at the dock: a mind and a reactor, with arms to hold twelve sections." if yard["heart"] else \
			"Your dock makes only its heart. All the rest is built near the sun, out of a stone and the light your mirrors catch." + ("\n" + why + "." if why != "" else "")
	elif busy:
		_working(s)
	elif home:
		state.text = "%s is under way for the first time. It arrives in %s." % [s["name"], SwarmDesk.span(float(yard["home_s"])*(1.0 - float(s["home_share"])))]
	else:
		state.text = ("Your great ships: %s." % ", ".join(yard["ships"].map(func(x): return String(x["name"])))) + _helps() + ("\n" + why + "." if heart_row.visible and why != "" else "")
	let_go.visible = watching() or making or home or busy and (float(s["way_s"]) > 0.0 or not s["orders"].is_empty())
	let_go.text = "Stop: normal time" if watching() else "Let time pass"
	told.visible = told.text != ""

func _helps() -> String:
	var out := PackedStringArray()
	for x in [["dig_gain", "digging"], ["build_gain", "building"], ["study_gain", "study"]]:
		if float(yard[x[0]]) > 0.0:
			out.append("%s %.0f%%" % [x[1], 100.0*float(yard[x[0]])])
	return "" if out.is_empty() else "\nFaster at home for them: %s." % ", ".join(out)

func _working(s: Dictionary) -> void:
	var orders: Array = s["orders"]
	if float(s["way_s"]) > 0.0:
		state.text = "The heart is on its way: %s left. Say now what its sections are to be." % SwarmDesk.span(float(s["way_s"]))
	elif orders.is_empty():
		state.text = "The builders wait. Choose a section, and what it is to be." if int(s["done"]) < 12 else "All twelve sections stand." + _helps()
	else:
		var left := float(s["section_s"])*(1.0 - float(s["work"]))
		state.text = "%s, %s left%s. %s" % [KINDS.values()[int(orders[0]["kind"])][0], SwarmDesk.span(left), "" if orders.size() == 1 else ", then %d more" % (orders.size() - 1),
			"More mirrors round the sun would make it faster." if float(s["light_s"]) > float(s["hands_s"]) else "There is light enough: foundries make it faster."]
		stage.visible = true
		stage.read(float(s["work"]))
	var there := int(s["built"][chosen])
	var plan := planned(s, chosen)
	place_line.text = "Section %d: %s" % [chosen + 1, "open" if plan < 0 else KINDS.values()[plan][0].to_lower() + ("" if plan == there else ", asked for" if there < 0 else ", built anew")]
	if about.text == "":
		about.text = KINDS.values()[plan][1] if plan >= 0 else "Click a section of the ship, then choose what it is to be."
	for i in range(kind_buttons.size()):
		kind_buttons[i].set_pressed_no_signal(i == plan)
		kind_buttons[i].read(yard["kinds"][i], int(yard["forms"][int(s["form"])]["favours"]) == i)
	var first: bool = not orders.is_empty() and int(orders[0]["at"]) == chosen and float(s["work"]) > 0.0
	drop.disabled = plan == there or first
	drop.text = "Leave it open" if there < 0 else "Leave it as it is"
	meters.read(s)
	advice.text = says(s)
	advice.add_theme_color_override("font_color", Look.GREEN if s["faults"].is_empty() else Look.AMBER)
	name_row.visible = s["ready"]
	if name_row.visible and name_edit.placeholder_text == "":
		name_edit.placeholder_text = NAMES[clampi(yard["ships"].size() - 1, 0, 2)]

static func says(s: Dictionary) -> String:
	var faults: Array = s["faults"]
	var out := PackedStringArray()
	if "power" in faults:
		out.append("More power is used than made: add a reactor.")
	if "heat" in faults:
		out.append("It makes more heat than it sheds: add coolers.")
	if "engines" in faults:
		out.append("It needs two engines or more, opposite each other.")
	elif "askew" in faults:
		out.append("The engines push beside the middle: set them opposite each other.")
	var open := 12 - int(s["planned"])
	if open > 0:
		out.append("%d section%s still open." % [open, " is" if open == 1 else "s are"])
	if out.is_empty():
		return "It is whole and sound. Give it a name." if s["ready"] else "As it is drawn now, it will fly."
	return " ".join(out.slice(0, 2))

func _process(delta: float) -> void:
	if not visible:
		return
	view.follow(delta)
	overlay.queue_redraw()
	since += delta
	if since > (0.05 if watching() else 0.25):
		since = 0.0
		refresh()

func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		close()
	elif name_edit.has_focus():
		return
	elif event.keycode in [KEY_PAGEUP, KEY_PAGEDOWN]:
		choose(chosen + (1 if event.keycode == KEY_PAGEDOWN else -1))
	elif event.keycode == KEY_T and let_go.visible:
		pass_time()
	else:
		return
	get_viewport().set_input_as_handled()

## The sections as marks that can be clicked, and the size of it all.
class Over extends Control:
	var desk: CanvasLayer
	var hover := -1
	func _at(p: Vector2) -> int:
		var best := -1
		var most := 60.0
		for i in range(12):
			var d: float = desk.view.seen(i).distance_to(p) + desk.view.depth(i)*0.8 - 16.0
			if d < most:
				most = d
				best = i
		return best
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
				desk.view.yaw -= event.relative.x*0.005
				desk.view.pitch = clampf(desk.view.pitch + event.relative.y*0.004, -1.2, 1.2)
			hover = _at(event.position) if desk.work_box.visible else -1
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hover >= 0 else Control.CURSOR_ARROW
		elif event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT:
				var hit := _at(event.position)
				if hit >= 0 and desk.work_box.visible:
					desk.choose(hit)
			elif event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				desk.view.near = clampf(desk.view.near*(0.92 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.08), 0.35, 1.6)
	func _draw() -> void:
		if desk.view.ship.is_empty():
			return
		var font := Look.bold()
		var camera: Camera3D = desk.view.camera
		# A rule of half a kilometer, as long as it is at the ship, and the probe beside it.
		var unit: float = (size.y*0.5)/(tan(deg_to_rad(camera.fov*0.5))*camera.position.length())
		var at := Vector2(28.0, size.y - 34.0)
		draw_line(at, at + Vector2(unit*5.0, 0), Look.INK, 2.0)
		for x in [0.0, unit*5.0]:
			draw_line(at + Vector2(x, -6), at + Vector2(x, 6), Look.INK, 2.0)
		draw_string(font, at + Vector2(0, 24), "500 m", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Look.INK)
		var dot := at + Vector2(unit*5.0 + 26.0, 0)
		draw_circle(dot, maxf(unit*0.08, 1.0), Look.ICE)
		draw_arc(dot, 9.0, 0, TAU, 24, Color(Look.ICE, 0.5), 1.0, true)
		draw_string(font, dot + Vector2(16, 5), "your probe", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Look.ICE)
		if not desk.work_box.visible:
			return
		var s: Dictionary = desk.ship()
		for i in range(12):
			var p: Vector2 = desk.view.seen(i)
			var on: bool = i == desk.chosen
			var plan: int = desk.planned(s, i)
			var ink: Color = Hull.INKS[plan] if plan >= 0 else Look.INK
			var faint := clampf(1.3 - (desk.view.depth(i) - camera.position.length())/12.0, 0.35, 1.0)
			if on:
				draw_arc(p, 20.0, 0, TAU, 40, Color.WHITE, 2.5, true)
			draw_circle(p, 9.0, Color(Look.BASALT, 0.8*faint))
			if plan < 0:
				draw_arc(p, 9.0, 0, TAU, 24, Color(ink, 0.8*faint), 1.5, true)
			elif int(s["built"][i]) == plan:
				draw_circle(p, 7.0, Color(ink, faint))
			else:                    # asked for: a ring that fills
				draw_arc(p, 7.5, 0, TAU, 24, Color(ink, 0.45*faint), 3.0, true)
				if not s["orders"].is_empty() and int(s["orders"][0]["at"]) == i:
					draw_arc(p, 7.5, -PI*0.5, -PI*0.5 + TAU*float(s["work"]), 32, ink, 4.0, true)
			if on or i == hover:
				var words: String = "%d  %s" % [i + 1, "open" if plan < 0 else KINDS.values()[plan][0]]
				draw_string_outline(font, p + Vector2(26, 5), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color(0, 0, 0, 0.8))
				draw_string(font, p + Vector2(26, 5), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Look.INK)

## What it is called, its colour, and what it gives and takes: bolts of power, drops of heat.
class KindButton extends Button:
	var kind := 0
	var facts: Dictionary = {}
	var twice := false
	func read(f: Dictionary, double: bool) -> void:
		if facts.is_empty() or twice != double:
			facts = f
			twice = double
			queue_redraw()
	func _draw() -> void:
		if facts.is_empty():
			return
		var ink: Color = Hull.INKS[kind]
		draw_rect(Rect2(8, 8, 6, size.y - 16), ink)
		draw_string(Look.bold(), Vector2(22, 17), KINDS.values()[kind][0] + (" ×2" if twice else ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Look.INK)
		var x := 22.0
		for part in [["power", float(facts["power"]), Color(0.45, 0.76, 1.0)], ["heat", float(facts["heat"]), Color(1.0, 0.46, 0.28)]]:
			if part[1] == 0.0:
				continue
			var words := "%s%d %s" % ["+" if part[1] > 0.0 else "−", absi(int(part[1])), part[0]]
			draw_string(Look.bold(), Vector2(x, 33), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, part[2])
			x += 62.0

## The four steps of one section.
class Stage extends Control:
	var share := 0.0
	const ENDS := [0.0, 0.30, 0.45, 0.85, 1.0]
	func read(s: float) -> void:
		share = s
		queue_redraw()
	func _draw() -> void:
		var step := 0
		for i in range(4):
			var a: float = size.x*ENDS[i] + (2.0 if i > 0 else 0.0)
			var b: float = size.x*ENDS[i + 1]
			draw_rect(Rect2(a, 22, b - a, 10), Look.RAISED)
			var fill := clampf((share - ENDS[i])/(ENDS[i + 1] - ENDS[i]), 0.0, 1.0)
			draw_rect(Rect2(a, 22, (b - a)*fill, 10), [Color(1.0, 0.45, 0.14), Color(0.80, 0.78, 0.74), Color(0.55, 0.80, 1.0), Look.GREEN][i])
			if share >= ENDS[i]:
				step = i
		draw_string(Look.bold(), Vector2(0, 14), STAGES[step], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Look.MUTED)

## Power and heat of the whole drawing, and the ship from behind with its engines.
class Meters extends Control:
	var s: Dictionary = {}
	func _planned(at: int) -> int:
		return load("res://earned_eye/great_desk.gd").planned(s, at)
	func read(now: Dictionary) -> void:
		s = now
		queue_redraw()
	func _draw() -> void:
		if s.is_empty():
			return
		var font := Look.bold()
		var wide := size.x - 122.0
		for i in range(2):
			var used := float(s["power_used"] if i == 0 else s["heat_made"])
			var most := float(s["power_made"] if i == 0 else s["heat_shed"])
			var y := 50.0*i
			var unit := wide/maxf(30.0, maxf(used, most))
			var bad := used > most
			draw_string(font, Vector2(0, y + 13), "Power: %d of %d used" % [int(used), int(most)] if i == 0 else "Heat: %d, sheds %d" % [int(used), int(most)], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Look.RED if bad else Look.INK)
			draw_rect(Rect2(0, y + 20, wide, 14), Look.RAISED)
			draw_rect(Rect2(0, y + 20, unit*most, 14), Color(Color(0.36, 0.62, 0.86) if i == 0 else Color(0.42, 0.62, 0.66), 0.45))
			draw_rect(Rect2(0, y + 23, unit*used, 8), Look.RED if bad else Color(0.45, 0.76, 1.0) if i == 0 else Color(1.0, 0.52, 0.30))
			draw_line(Vector2(unit*most, y + 17), Vector2(unit*most, y + 37), Look.INK, 2.0)
		var mid := Vector2(size.x - 52.0, 48.0)
		draw_circle(mid, 46.0, Color(Look.BASALT, 0.9))
		draw_arc(mid, 46.0, 0, TAU, 48, Look.LINE, 1.5, true)
		for i in range(12):
			var p := Hull.place(i)
			var at := mid + Vector2(p.x, -p.y)*(27.0 if p.z == 0.0 else 30.0 if p.z < 0.0 else 22.0)
			var on: bool = _planned(i) == 3
			draw_circle(at, 6.0 if on else 2.5, Hull.INKS[3] if on else Look.LINE)
		if int(s["engines"]) > 0:
			var push := mid + Vector2(float(s["off_x"]), -float(s["off_y"]))*25.0
			var ok := push.distance_to(mid) < 0.5
			draw_line(mid, push, Look.RED, 2.0)
			draw_arc(push, 8.0, 0, TAU, 24, Look.GREEN if ok else Look.RED, 2.5, true)
		draw_string(font, Vector2(mid.x - 46.0, 106.0), "from behind", HORIZONTAL_ALIGNMENT_CENTER, 92, 12, Look.MUTED)
