extends CanvasLayer
## The build list (docs/BUILD_LIST_MK1.md): what your station becomes, in the order the player wants it.
## The dock takes it up one after the other, and the freighters fetch what the next one needs.
const Look := preload("res://earned_eye/interface_theme.gd")
const PlanView := preload("res://earned_eye/plan_view.gd")
const DockWorks := preload("res://earned_eye/dock_works.gd")
## name, colour of its sign
const THINGS := {
	"center":["Control center", Color(0.56, 0.90, 1.0)],
	"foundry":["Foundry", Color(1.0, 0.52, 0.22)],
	"laboratory":["Laboratory", Color(0.45, 0.78, 1.0)],
	"hangar":["Hangar", Color(0.96, 0.80, 0.48)],
	"observatory":["Observatory", Color(0.80, 0.72, 1.0)],
	"receiver":["Sun station", Color(1.0, 0.84, 0.36)],
	"silo":["Store room", Color(0.72, 0.80, 0.70)],
	"seed":["Seed for the sun", Color(1.0, 0.70, 0.45)]}

var host: Node
var shade: ColorRect
var world: SubViewport
var view: PlanView
var tags: Tags
var total: Label
var rows_box: VBoxContainer
var scroll: ScrollContainer
var rows: Array = []
var empty: Label
var adds: Dictionary = {}
var work: Button
var limit: Label
var state: Label
var let_go: Button
var leave: Button
var now: Dictionary = {}
var works: Dictionary = {}
var since := 0.0
var focus_before: Control

func mount(eye: Node) -> void:
	name = "PlanDesk"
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
	world.msaa_3d = Viewport.MSAA_2X
	world.render_target_update_mode = SubViewport.UPDATE_DISABLED
	window.add_child(world)
	view = PlanView.new()
	world.add_child(view)
	tags = Tags.new()
	tags.desk = self
	shade.add_child(tags)
	tags.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var left := VBoxContainer.new()
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.add_child(left)
	left.anchor_right = 1.0
	left.offset_left = 26.0
	left.offset_right = -480.0
	left.offset_top = 18.0
	left.add_child(Look.text("YOUR STATION, AS IT WILL BE", Look.TITLE, Look.INK, true))
	total = _label(left, "", "")
	total.custom_minimum_size.x = 340
	total.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", Look.box(Color(Look.BASALT, 0.92), 16, 12, 6, Look.LINE))
	shade.add_child(box)
	box.anchor_left = 1.0
	box.anchor_right = 1.0
	box.anchor_bottom = 1.0
	box.offset_left = -460.0
	box.offset_right = -14.0
	box.offset_top = 14.0
	box.offset_bottom = -14.0
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	box.add_child(column)
	_label(column, "Build list", "HeadingLabel")
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	rows_box = VBoxContainer.new()
	rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows_box.add_theme_constant_override("separation", 4)
	scroll.add_child(rows_box)
	empty = _label(rows_box, "Nothing yet. Choose below what you want, first things first. The dock builds them one after the other, and your freighters fetch the metal.", "MutedLabel")
	_label(column, "Add to the list", "MutedLabel")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	column.add_child(grid)
	for what in THINGS:
		var b := _button(grid, THINGS[what][0], add.bind(what))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_color_override("font_color", THINGS[what][1])
		adds[what] = b
	limit = _label(column, "", "MutedLabel")
	state = _label(column, "", "")
	work = _button(column, "", toggle)
	let_go = _button(column, "", pass_time)
	leave = _button(column, "Back [Esc]", close)
	hide()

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

func _read() -> bool:
	works = host.sim.get_works() if host.sim.has_method("get_works") else {}
	now = works.get("build_list", {})
	return now.get("open", false)

func open() -> bool:
	if not _read():
		return false
	focus_before = get_viewport().gui_get_focus_owner()
	show()
	world.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	refresh()
	(work if not work.disabled and work.visible else adds["foundry"]).grab_focus()
	return true

func close() -> void:
	if watching():
		host.time_lapse.stop("Back to normal time.")
	world.render_target_update_mode = SubViewport.UPDATE_DISABLED
	hide()
	if is_instance_valid(focus_before) and focus_before.is_visible_in_tree():
		focus_before.grab_focus()

func add(what: String) -> void:
	if host.sim.list_build(what):
		view.chosen = int(now["items"].size())
	refresh()
	await get_tree().process_frame
	if visible and not rows.is_empty():
		scroll.ensure_control_visible(rows[-1]["box"])

func sooner(i: int) -> void:
	if host.sim.list_sooner(i):
		view.chosen = i - 1
	refresh()

func drop(i: int) -> void:
	if host.sim.list_drop(i):
		view.chosen = -1
	refresh()

func toggle() -> void:
	host.sim.list_work(not bool(now["working"]))
	refresh()

func watching() -> bool:
	return host.time_lapse.active and host.time_lapse.asked == "list"

func pass_time() -> void:
	if watching():
		host.time_lapse.stop("Back to normal time.")
	elif not host.time_lapse.start_for("list"):
		state.text = host.last_command
		return
	refresh()

static func named(what: String, level: int) -> String:
	return "Level %d of the control center" % level if what == "center" else THINGS[what][0]

static func span(s: float) -> String:
	return "%.0f min" % ceilf(s/60.0) if s < 5400.0 else ("%.1f h" % (s/3600.0)).replace(".0 h", " h")

## What is being done for the list right now, and whether it waits for the player.
static func doing(w: Dictionary) -> Array:
	var l: Dictionary = w["build_list"]
	var adrift := String(w["station"]["adrift"])
	if adrift != "":
		return ["The %s is out of the dock. " % String(THINGS[adrift][0]).to_lower() + ("The tug brings it to its place." if float(w["station"]["tow_share"]) >= 0.0 else "Bring it to its place: go back, then fly it in or send the tug."), float(w["station"]["tow_share"]) < 0.0]
	var making := String(w["making"])
	if making != "":
		return ["The dock makes %s: %.0f%%." % [DockWorks.MADE.get(making, making), 100.0*float(w["make_share"])], false]
	if l["items"].is_empty():
		return ["", false]
	if not l["working"]:
		return ["Nothing on it is being built yet.", true]
	var why := String(l["waits_for"])
	if why == "":
		return ["The dock begins.", false]
	var to := int(l["fetch"])
	if to >= 0 or int(l["lent"]) > 0:
		if w["freighters"].is_empty():
			return [why + ". You have no freighter to fetch it.", true]
		var where: String = " at " + DockWorks.NAMES[w["bodies"][to]["id"]] if to >= 0 else ""
		return [why.get_slice(": have", 0) + ". Your freighters fetch it" + where + ".", false]
	if why.contains("opens the next place"):
		return [why + ". Put it on the list before this one.", true]
	return [why + ".", not why.ends_with("of iron")]

func refresh() -> void:
	if not _read():
		close()
		return
	view.read(host.sim.get_dock(), works)
	var items: Array = now["items"]
	while rows.size() < items.size():
		rows.append(_row(rows.size()))
	empty.visible = items.is_empty()
	var iron := 0.0
	var heavy := 0.0
	var level := int(works["center"]["level"]) + int(String(works["making"]) == "center")
	for i in range(rows.size()):
		var row: Dictionary = rows[i]
		row["box"].visible = i < items.size()
		if i >= items.size():
			continue
		var x: Dictionary = items[i]
		level += int(x["what"] == "center")
		iron += float(x["iron_kg"])
		heavy += float(x["heavy_kg"])
		row["name"].text = "%d  %s" % [i + 1, named(x["what"], level)]
		row["name"].add_theme_color_override("font_color", THINGS[x["what"]][1])
		row["cost"].text = "%.0f kg of iron%s, %s" % [float(x["iron_kg"]), ", %.0f kg of heavy metal" % float(x["heavy_kg"]) if float(x["heavy_kg"]) > 0.0 else "", span(float(x["make_s"]))]
		row["up"].disabled = i == 0
		row["box"].add_theme_stylebox_override("panel", Look.plate(Look.RAISED if i == view.chosen else Look.PANEL, 10.0, 5.0, 6))
	if view.chosen >= items.size():
		view.chosen = -1
	total.text = "" if items.is_empty() else "Everything on the list takes %.0f kg of iron and %.0f kg of heavy metal." % [iron, heavy]
	var full: bool = items.size() >= int(now["most"])
	var no_place := false
	for what in adds:
		var why := String(now["blockers"][what])
		adds[what].disabled = why != ""
		no_place = no_place or why.begins_with("Every place")
	limit.text = "The list is full: eight things at most." if full else "Every place on the boom is taken or on the list." if no_place else ""
	limit.visible = limit.text != ""
	adds["silo"].visible = works["factory"]["built"]
	adds["seed"].visible = works["station"]["sun"]["swarm"]["open"]
	var said := doing(works)
	state.text = said[0]
	state.visible = state.text != ""
	state.add_theme_color_override("font_color", Look.AMBER if said[1] else Look.ICE)
	var on: bool = now["working"]
	work.text = "Stop building from the list" if on else "Build it all, one after the other"
	work.visible = on or not items.is_empty()
	let_go.visible = watching() or on and not said[1] and (not items.is_empty() or String(works["making"]) != "")
	let_go.text = "Stop: normal time" if watching() else "Let time pass until you are needed"

func _row(i: int) -> Dictionary:
	var box := PanelContainer.new()
	rows_box.add_child(box)
	box.mouse_entered.connect(func(): view.chosen = i; refresh())
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 5)
	box.add_child(line)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(words)
	var title := _label(words, "", "")
	title.add_theme_font_override("font", Look.bold())
	var cost := _label(words, "", "MutedLabel")
	var up := _button(line, "Sooner", sooner.bind(i))
	var off := _button(line, "Remove", drop.bind(i))
	for b in [up, off]:
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.focus_entered.connect(func(): view.chosen = i)
	return {"box":box, "name":title, "cost":cost, "up":up, "off":off}

func _process(delta: float) -> void:
	if not visible:
		return
	view.follow(delta)
	tags.queue_redraw()
	since += delta
	if since > 0.25:
		since = 0.0
		refresh()

func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode in [KEY_ESCAPE, KEY_K]:
		close()
		host.open_center()
		host._refresh()
	elif event.keycode == KEY_T and let_go.visible:
		pass_time()
	else:
		return
	get_viewport().set_input_as_handled()

## Its number on everything that hangs there in light. Drag turns the station, the wheel comes closer.
class Tags extends Control:
	var desk: CanvasLayer
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			desk.view.yaw -= event.relative.x*0.006
		elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			desk.view.near = clampf(desk.view.near*(0.92 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.08), 0.5, 1.4)
	func _draw() -> void:
		if desk.now.is_empty():
			return
		for i in range(desk.now["items"].size()):
			var at: Vector2 = desk.view.seen(i)
			if at == Vector2.INF:
				continue
			var on: bool = i == desk.view.chosen
			var ink: Color = Look.AMBER if on else Look.ICE
			draw_circle(at, 13.0, Color(Look.BASALT, 0.85))
			draw_arc(at, 13.0, 0, TAU, 32, ink, 2.5 if on else 1.4, true)
			draw_string(Look.bold(), at + Vector2(-13, 5), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 26, 15, ink)
