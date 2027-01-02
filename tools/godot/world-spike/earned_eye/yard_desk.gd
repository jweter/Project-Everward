extends CanvasLayer
## The shipyard's desk (docs/SHIPYARD_MK1.md): on the left what can be built and what it takes, on
## the right the yard itself, where the chosen module stands as a drawing in light until it is real.
const Look := preload("res://earned_eye/interface_theme.gd")
const Shipyard := preload("res://earned_eye/shipyard.gd")
const DockWorks := preload("res://earned_eye/dock_works.gd")
const OwnFleet := preload("res://earned_eye/own_fleet.gd")
const WIDE := 500.0
const IDS := ["bot", "spine", "hold", "port", "starboard", "cooler", "refinery", "bridge", "engine"]

var host: Node
var shade: Control                        # what achievement_show.gd asks for
var box: PanelContainer
var title: Label
var work_line: Label
var work_bar: ProgressBar
var rows: Dictionary = {}                 # id -> {button, state, mark}
var about_title: Label
var about: Label
var bars: Dictionary = {}                 # iron, heavy -> {bar, label}
var order: Button
var called_off: Button
var look_button: Button
var design_button: Button                 # to the drawing board (docs/SHIP_DESIGN_MK1.md)
var berth_row: HBoxContainer              # the player's own ship, beside the yard
var berth_line: Label
var berth_off: Button
var swarm_row: HBoxContainer              # very small ones, many at once (docs/SWARM_MK1.md)
var swarm_line: Label
var swarm_off: Button
var swarm_sure := 0.0
var fleet_row: HBoxContainer              # the ships that left the berth, one at a time
var fleet_line: Label
var fleet_buttons: Dictionary = {}         # next, fly, home, refit, history
var fleet_acts: HBoxContainer
var fleet_at := 0
var berth_fly: Button
var name_box: HBoxContainer
var name_edit: LineEdit
var note: Label
var chosen := "bot"
var focus_before: Control
var since := 0.0

func mount(eye: Node) -> void:
	name = "YardDesk"
	host = eye
	layer = 40
	shade = Control.new()
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box = PanelContainer.new()
	box.theme = Look.theme()
	box.add_theme_stylebox_override("panel", Look.box(Color(Look.BASALT, 0.95), 18, 12, 0, Look.LINE))
	shade.add_child(box)
	box.custom_minimum_size.x = WIDE
	box.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 5)
	box.add_child(column)
	title = Look.text("SHIPYARD", Look.HEADING)
	title.theme_type_variation = "HeadingLabel"
	column.add_child(title)
	work_line = Look.text("", Look.BODY)
	work_line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(work_line)
	work_bar = _bar(column, Look.AMBER, 8)
	berth_row = HBoxContainer.new()
	column.add_child(berth_row)
	berth_line = Look.text("", Look.SMALL, Look.ICE)
	berth_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	berth_line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	berth_row.add_child(berth_line)
	berth_off = _button(berth_row, "Call it off", func() -> void:
		host.sim.call_off_ship()
		host.free_flight.read_yard(host.sim)
		refresh())
	berth_fly = _button(berth_row, "Fly it", func() -> void: _told(host.fly_craft(-1)))
	_small(berth_off)
	_small(berth_fly)
	swarm_row = HBoxContainer.new()
	column.add_child(swarm_row)
	swarm_line = Look.text("", Look.SMALL, Look.ICE)
	swarm_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	swarm_line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	swarm_row.add_child(swarm_line)
	swarm_off = _button(swarm_row, "Melt it down", melt_swarm)
	_small(swarm_off)
	fleet_row = HBoxContainer.new()
	column.add_child(fleet_row)
	fleet_line = Look.text("", Look.SMALL, Look.ICE)
	fleet_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fleet_line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	fleet_row.add_child(fleet_line)
	for b in [["next", "Next", next_craft], ["home", "Bring it home", func() -> void:
			host.sim.tow_own_ship(fleet_at)
			refresh()], ["fly", "Fly it", func() -> void: _told(host.fly_craft(fleet_at))]]:
		fleet_buttons[b[0]] = _button(fleet_row, b[1], b[2])
		_small(fleet_buttons[b[0]])
	fleet_acts = HBoxContainer.new()
	column.add_child(fleet_acts)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fleet_acts.add_child(gap)
	for b in [["history", "What it was before", func() -> void: host.ship_history.open(fleet_at)], ["refit", "Rebuild it", func() -> void: host.design_desk.open_refit(fleet_at)]]:
		fleet_buttons[b[0]] = _button(fleet_acts, b[1], b[2])
		_small(fleet_buttons[b[0]])
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 2)
	column.add_child(list)
	for id in IDS:
		rows[id] = _row(list, id)
	about_title = Look.text("", Look.HEADING)
	column.add_child(about_title)
	about = Look.text("", Look.BODY, Look.INK)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size = Vector2(WIDE - 40, 42)
	column.add_child(about)
	for kind in [["iron", Look.AMBER], ["heavy", Look.ICE]]:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		column.add_child(line)
		var label := Look.text("", Look.SMALL, Look.MUTED)
		label.custom_minimum_size.x = 210
		line.add_child(label)
		var bar := _bar(line, kind[1], 10)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bars[kind[0]] = {"bar":bar, "label":label, "line":line}
	note = Look.text("", Look.SMALL, Look.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(WIDE - 40, 36)
	column.add_child(note)
	var acts := HBoxContainer.new()
	acts.add_theme_constant_override("separation", 8)
	column.add_child(acts)
	order = _button(acts, "", give_order)
	order.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	called_off = _button(acts, "Call it off", call_off)
	name_box = HBoxContainer.new()
	name_box.add_theme_constant_override("separation", 8)
	column.add_child(name_box)
	name_box.add_child(Look.text("The ship's name", Look.SMALL, Look.MUTED))
	name_edit = LineEdit.new()
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.placeholder_text = "It has none yet"
	name_edit.text_submitted.connect(func(_t): give_name())
	name_edit.focus_exited.connect(give_name)
	name_box.add_child(name_edit)
	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", 8)
	column.add_child(last)
	look_button = _button(last, "", look_on)
	look_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	design_button = _button(last, "Design a ship", func() -> void: host.design_desk.open())
	_button(last, "Close [Esc]", close)
	hide()

func _button(under: Node, text: String, act: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(act)
	under.add_child(button)
	return button

static func _small(button: Button) -> void:
	button.add_theme_font_size_override("font_size", 12)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var flat: StyleBox = Look.theme().get_stylebox(state, "Button").duplicate()
		flat.content_margin_top = 1
		flat.content_margin_bottom = 1
		button.add_theme_stylebox_override(state, flat)

static func _bar(under: Node, ink: Color, tall: float) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.step = 0.0
	bar.custom_minimum_size.y = tall
	bar.add_theme_stylebox_override("background", Look.box(Look.RAISED, 0, 0, 3))
	bar.add_theme_stylebox_override("fill", Look.box(ink, 0, 0, 3))
	under.add_child(bar)
	return bar

func _row(under: Node, id: String) -> Dictionary:
	var button := Button.new()
	button.toggle_mode = true
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.text = "      " + Shipyard.WORDS[id]
	button.custom_minimum_size = Vector2(WIDE - 40, 25)
	button.pressed.connect(choose.bind(id))
	under.add_child(button)
	var mark := Control.new()
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(mark)
	mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mark.draw.connect(_draw_mark.bind(mark, id))
	var state := Look.text("", Look.SMALL, Look.MUTED)
	state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	state.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	state.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(state)
	state.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	state.offset_right = -12
	return {"button":button, "state":state, "mark":mark}

## Full when it stands, a slice of the whole while it is built, a ring while it is only wanted.
func _draw_mark(mark: Control, id: String) -> void:
	var yard := info()
	var p := Shipyard.part(yard, id)
	if p.is_empty():
		return
	var at := Vector2(19, mark.size.y*0.5)
	var ink: Color = Look.GREEN if p["on"] else Look.AMBER if id in [yard["making"], yard["next"]] else Look.MUTED if p["blocker"] == "" else Look.LINE
	if p["on"]:
		mark.draw_circle(at, 6.0, ink, true, -1.0, true)
		return
	mark.draw_arc(at, 6.0, 0, TAU, 24, Color(ink, 0.55), 1.5, true)
	if id == yard["making"]:
		mark.draw_arc(at, 6.0, -PI*0.5, -PI*0.5 + TAU*float(yard["make_share"]), 24, ink, 4.0, true)

func info() -> Dictionary:
	return host.free_flight.yard

func open() -> void:
	focus_before = get_viewport().gui_get_focus_owner()
	var yard := info()
	# What is in hand, or the first that can be ordered.
	chosen = String(yard["making"]) if String(yard["making"]) != "" else String(yard["next"])
	if chosen == "":
		for p in yard["parts"]:
			if chosen == "" and String(p["blocker"]) == "":
				chosen = p["id"]
	if chosen == "":
		chosen = "engine"
	name_edit.text = yard["name"]
	name_edit.max_length = int(yard["name_most"])
	host.free_flight.look_at_yard()
	show()
	refresh()
	rows[chosen]["button"].grab_focus()

func close() -> void:
	if not visible:
		return
	give_name()
	hide()
	host.free_flight.yard_pick("")
	if is_instance_valid(focus_before) and focus_before.is_visible_in_tree():
		focus_before.grab_focus()

func choose(id: String) -> void:
	chosen = id
	refresh()

func give_order() -> void:
	var yard := info()
	if host.sim.order_yard(chosen):
		host.free_flight.read_yard(host.sim)
		note.text = ""
	refresh()

func call_off() -> void:
	host.sim.order_yard("")
	host.free_flight.read_yard(host.sim)
	refresh()

func give_name() -> void:
	var said := name_edit.text.strip_edges()
	if said == "" or not info().get("bot", false) or said == String(info()["name"]):
		name_edit.text = said if said != "" else String(info().get("name", ""))
		return
	if not host.sim.name_yard_ship(said):
		name_edit.text = info()["name"]
	host.free_flight.read_yard(host.sim)

func look_on() -> void:
	host.free_flight.next_yard_look()
	refresh()

static func does(id: String, yard: Dictionary) -> String:
	match id:
		"bot": return "Four wheels on a rail, two arms, five tools. It sets in every part of the ship that hangs under it."
		"spine": return "The pressure hull, the deck and the lattice. Everything else is fixed to it."
		"hold": return "Works for the dock at once: room for %.0f kg more iron and %.0f kg more gas." % [float(yard["hold_iron_kg"]), float(yard["hold_gas_kg"])]
		"port", "starboard": return "Drills the ground under the ship: %.1f kg more rock for the dock every second." % float(yard["drill_kgps"])
		"cooler": return "Gives the heat away. The refinery and the engine run too hot without them."
		"refinery": return "Takes iron out of what was thrown away: %.0f%% of all rock that is dug." % (100.0*float(yard["refined"]))
		"bridge": return "A cabin, a dish and eyes of every kind. From then on you can look out of the ship itself."
		"engine": return "Makes the ship whole. Its first burn follows at once: watch it."
	return ""

func state_of(p: Dictionary, yard: Dictionary) -> String:
	if p["on"]:
		return "built"
	if p["id"] == yard["making"]:
		return "%.0f%%,  %s left" % [100.0*float(yard["make_share"]), DockWorks.span(float(yard["left_s"]))]
	if p["id"] == yard["next"]:
		return "comes next"
	if String(p["blocker"]) != "":
		return String(p["blocker"]).trim_prefix("It needs ").trim_suffix(" first").insert(0, "after ") if String(p["blocker"]).begins_with("It needs") else "after the builder bot"
	return "%.0f kg iron%s" % [float(p["iron_kg"]), "  +  %.0f heavy" % float(p["heavy_kg"]) if float(p["heavy_kg"]) > 0.0 else ""]

func refresh() -> void:
	var yard := info()
	if yard.is_empty():
		close()
		return
	var name_ := String(yard["name"])
	title.text = "SHIPYARD" if name_ == "" else "SHIPYARD   %s" % name_.to_upper()
	work_line.text = host.free_flight.yard_line()
	if work_line.text == "":
		work_line.text = "%s is whole, and works for the dock." % (name_ if name_ != "" else "The ship") if yard["whole"] else "%d of %d parts of the ship are on. Pick what comes next." % [int(yard["count"]), IDS.size() - 1] if yard["bot"] else "A builder bot and a ship far larger than you. The bot comes first."
	var berth: Dictionary = yard.get("berth", {})
	berth_row.visible = not berth.is_empty()
	berth_line.text = Shipyard.berth_line(yard)
	berth_off.visible = not berth.is_empty() and float(berth["share"]) <= 0.0
	berth_fly.visible = not berth.is_empty() and berth["ready"]
	berth_fly.disabled = String(berth.get("fly_blocker", "")) != ""
	berth_fly.tooltip_text = String(berth.get("fly_blocker", ""))
	var swarm: Dictionary = yard.get("swarm", {})
	swarm_row.visible = not swarm.is_empty()
	swarm_line.text = Shipyard.swarm_line(yard)
	swarm_off.text = "Sure? Press again" if swarm_sure > 0.0 else "Melt it down"
	swarm_off.tooltip_text = "Their iron goes back to the dock, as much as its stores can hold. The gas in their tanks is lost."
	_show_fleet()
	work_bar.visible = String(yard["making"]) != ""
	work_bar.value = float(yard["make_share"])
	for id in IDS:
		var p := Shipyard.part(yard, id)
		rows[id]["button"].set_pressed_no_signal(id == chosen)
		rows[id]["state"].text = state_of(p, yard)
		rows[id]["state"].add_theme_color_override("font_color", Look.GREEN if p["on"] else Look.AMBER if id in [yard["making"], yard["next"]] else Look.MUTED)
		rows[id]["mark"].queue_redraw()
	var p := Shipyard.part(yard, chosen)
	about_title.text = Shipyard.WORDS[chosen]
	about.text = does(chosen, yard)
	var paid: bool = p["on"] or yard["making"] == chosen
	for kind in ["iron", "heavy"]:
		var need := float(p[kind + "_kg"])
		var have := maxf(0.0, float(yard[kind + "_kg"]))
		bars[kind]["line"].visible = not (paid or need <= 0.0)
		bars[kind]["label"].text = "%s   %.0f of %.0f kg" % ["Iron" if kind == "iron" else "Heavy metal", minf(have, need), need]
		bars[kind]["bar"].value = clampf(have/maxf(need, 1.0), 0.0, 1.0)
	var blocked := String(p["blocker"])
	order.disabled = blocked != "" or yard["next"] == chosen
	order.text = "Built" if p["on"] else "Being built" if yard["making"] == chosen else "Ordered" if yard["next"] == chosen else "Order %s" % Shipyard.SHORT[chosen]
	called_off.visible = String(yard["next"]) != ""
	note.text = _note(p, yard)
	name_box.visible = yard["bot"]
	look_button.text = "Look at %s [X]" % host.free_flight.next_yard_look_name()
	look_button.disabled = not yard["bot"]
	design_button.visible = yard["bot"]
	host.free_flight.yard_pick(chosen)

func _show_fleet() -> void:
	var ships: Array = host.sim.get_own_ships() if host.sim.has_method("get_own_ships") else []
	fleet_row.visible = not ships.is_empty()
	fleet_acts.visible = fleet_row.visible
	if ships.is_empty():
		return
	fleet_at = posmod(fleet_at, ships.size())
	var d: Dictionary = ships[fleet_at]
	fleet_line.text = ("%d of %d   " % [fleet_at + 1, ships.size()] if ships.size() > 1 else "") + OwnFleet.about(d)
	fleet_line.tooltip_text = String(d["blocker"])
	fleet_buttons["next"].visible = ships.size() > 1
	fleet_buttons["home"].disabled = bool(d["towed"])
	fleet_buttons["fly"].disabled = String(d["blocker"]) != ""
	var berth: Dictionary = host.sim.get_berth()
	fleet_buttons["refit"].disabled = not d["moored"] or not berth.is_empty()
	fleet_buttons["refit"].tooltip_text = "%s is in the berth" % berth["drawing"]["name"] if not berth.is_empty() else "" if d["moored"] else "Bring it home first"
	fleet_buttons["history"].disabled = d["past"].is_empty()
	fleet_buttons["history"].tooltip_text = "It is still as it was first built" if d["past"].is_empty() else ""
	fleet_buttons["fly"].tooltip_text = String(d["blocker"])

## A second press within a few seconds does it.
func melt_swarm() -> void:
	if swarm_sure <= 0.0:
		swarm_sure = 5.0
		refresh()
		return
	swarm_sure = 0.0
	host.sim.melt_swarm()
	host.free_flight.read_yard(host.sim)
	refresh()

func next_craft() -> void:
	fleet_at += 1
	refresh()

func _told(ok: bool) -> void:
	if not ok:
		note.text = host.last_command

func _note(p: Dictionary, yard: Dictionary) -> String:
	if p["on"] or yard["making"] == p["id"]:
		return ""
	if String(p["blocker"]) != "":
		return String(p["blocker"]) + "."
	if yard["next"] == p["id"]:
		return "%s. It begins by itself when that is settled. T lets time pass." % yard["waits_for"] if String(yard["waits_for"]) != "" else ""
	var words := "It takes %s of work." % DockWorks.span(float(p["make_s"]))
	if float(yard["heavy_kg"]) < float(p["heavy_kg"]):
		words += " Heavy metal comes with freighters from the iron splinter."
	elif float(yard["iron_kg"]) < float(p["iron_kg"]):
		words += " You can order now: it waits for the iron."
	return words

func _process(delta: float) -> void:
	if not visible:
		return
	if info().is_empty() or host.free_flight.away():
		close()
		return
	since += delta
	swarm_sure = maxf(0.0, swarm_sure - delta)
	if since >= 0.25:
		since = 0.0
		refresh()

func _input(event: InputEvent) -> void:
	if not visible or host.design_desk.visible or host.ship_history.visible or not event is InputEventKey or not event.pressed:
		return
	if event.keycode == KEY_ESCAPE or event.keycode == KEY_Y and not name_edit.has_focus():
		close()
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_X and not name_edit.has_focus():
		if info().get("bot", false):
			look_on()
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_T and not name_edit.has_focus():
		close()
		host.time_lapse.start()
		get_viewport().set_input_as_handled()
