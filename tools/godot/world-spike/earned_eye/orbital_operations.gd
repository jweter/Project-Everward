extends PanelContainer
## Local orbital status and bounded native-backed command requests.
signal controls_requested(card: String)
signal rest_requested(asset_id: String)
signal route_requested(asset_id: String, destination: int)
signal survey_requested(enabled: bool)
signal mining_requested(priority: String)
signal factory_requested(enabled: bool)
signal logistics_requested(action: String, repeat: bool)
signal production_requested(kind: String, body: int, count: int)
const Link = preload("res://earned_eye/operations_link.gd")
const Look = preload("res://earned_eye/interface_theme.gd")
const FILTERS := ["All assets", "Needs attention", "Station", "Workers", "Ships"]
var filter: OptionButton
var picker: OptionButton
var overview: Label
var observed: Label
var communications: Label
var detail_title: Label
var detail: Label
var empty: Label
var controls: Button
var rest: Button
var destination_picker: OptionButton
var assign_route: Button
var command_hint: Label
var command_result: Label
var survey_start: Button
var survey_pause: Button
var survey_hint: Label
var mining_hint: Label
var factory_start: Button
var factory_pause: Button
var factory_hint: Label
var production_picker: OptionButton
var production_count: SpinBox
var production_apply: Button
var production_targets: Array = []
var logistics_buttons: Dictionary = {}
var logistics_repeat: CheckButton
var mining_buttons: Dictionary = {}
var command_asset := ""
var model: Dictionary = {}
var selected_id := ""
var displayed_ids: Array[String] = []

func _init() -> void:
	name = "OrbitalOperations"
	add_theme_stylebox_override("panel", Look.plate(Look.PANEL, 12, 10))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	column.add_child(Look.text("Orbital operations center", Look.HEADING, Look.ICE))
	overview = _line(column)
	observed = _line(column)
	communications = _line(column)
	observed.add_theme_color_override("font_color", Look.MUTED)
	observed.add_theme_font_size_override("font_size", Look.SMALL)
	var toolbar := HFlowContainer.new()
	toolbar.add_theme_constant_override("h_separation", 8)
	column.add_child(toolbar)
	filter = OptionButton.new()
	filter.name = "AssetFilter"
	for item in FILTERS:
		filter.add_item(item)
	filter.item_selected.connect(func(_i): _refresh_choices())
	toolbar.add_child(filter)
	picker = OptionButton.new()
	picker.name = "AssetPicker"
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.item_selected.connect(_select)
	toolbar.add_child(picker)
	empty = _line(column)
	detail_title = _line(column)
	detail_title.add_theme_font_size_override("font_size", 18)
	detail = _line(column)
	controls = Button.new()
	controls.text = "Go to existing controls"
	controls.pressed.connect(func():
		var card := String(_selected().get("controls", ""))
		if not card.is_empty():
			controls_requested.emit(card))
	column.add_child(controls)
	rest = Button.new()
	rest.text = "Rest after current trip"
	rest.pressed.connect(func():
		if rest.visible and not rest.disabled:
			rest_requested.emit(selected_id))
	column.add_child(rest)
	destination_picker = OptionButton.new()
	column.add_child(destination_picker)
	assign_route = Button.new()
	assign_route.text = "Assign freight route"
	assign_route.pressed.connect(func():
		if assign_route.visible and not assign_route.disabled and destination_picker.selected >= 0:
			route_requested.emit(selected_id, destination_picker.get_selected_id()))
	column.add_child(assign_route)
	command_hint = _line(column)
	command_result = _line(column)
	survey_hint = _line(column)
	survey_start = Button.new()
	survey_start.text = "Start survey fleet"
	survey_start.pressed.connect(func():
		if survey_start.visible and not survey_start.disabled:
			survey_requested.emit(true))
	column.add_child(survey_start)
	survey_pause = Button.new()
	survey_pause.text = "Pause survey fleet"
	survey_pause.pressed.connect(func():
		if survey_pause.visible and not survey_pause.disabled:
			survey_requested.emit(false))
	column.add_child(survey_pause)
	mining_hint = _line(column)
	for priority in ["both", "ice", "iron"]:
		var button := Button.new()
		button.text = {"both":"Mine ice and iron", "ice":"Prioritize ice", "iron":"Prioritize iron"}[priority]
		button.pressed.connect(_request_mining.bind(priority))
		column.add_child(button)
		mining_buttons[priority] = button
	destination_picker.item_selected.connect(func(_i): _update_command_buttons(_selected()))
	factory_hint = _line(column)
	factory_start = Button.new()
	factory_start.text = "Start factory automation"
	factory_start.pressed.connect(func():
		if factory_start.visible and not factory_start.disabled:
			factory_requested.emit(true))
	column.add_child(factory_start)
	factory_pause = Button.new()
	factory_pause.text = "Pause factory automation"
	factory_pause.pressed.connect(func():
		if factory_pause.visible and not factory_pause.disabled:
			factory_requested.emit(false))
	column.add_child(factory_pause)
	production_picker = OptionButton.new()
	column.add_child(production_picker)
	production_count = SpinBox.new()
	production_count.step = 1
	column.add_child(production_count)
	production_apply = Button.new()
	production_apply.text = "Set desired production count"
	column.add_child(production_apply)
	production_picker.item_selected.connect(func(_i): _sync_production(true))
	production_count.value_changed.connect(func(_v): _sync_production(false))
	production_apply.pressed.connect(_apply_production)
	logistics_repeat = CheckButton.new()
	logistics_repeat.text = "Repeat haul trips"
	column.add_child(logistics_repeat)
	for action in ["build","gas","rock","plates","recall"]:
		var button := Button.new()
		button.pressed.connect(_request_logistics.bind(action))
		column.add_child(button)
		logistics_buttons[action] = button
	hide()

func _line(parent: Node) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

func present(next: Dictionary) -> void:
	model = next
	visible = not model.is_empty()
	if not visible:
		selected_id = ""
		command_asset = ""
		command_result.text = ""
		filter.select(0)
		displayed_ids.clear()
		picker.clear()
		detail.text = ""
		return
	overview.text = String(model.get("overview", "Status not reported"))
	var tick: Variant = model.get("tick")
	observed.text = ("Local simulation snapshot · tick %s" % str(tick) if tick != null else "Local simulation snapshot · tick not reported") + "\nRemote signal age, link availability and per-asset power are not reported here."
	communications.text = Link.family_summary(model.get("communications", {})) + "\nLocal controls remain available."
	_refresh_choices()

func _matches(row: Dictionary) -> bool:
	match filter.selected:
		1: return row["state"] == "Attention"
		2: return row["group"] == "Station"
		3: return row["group"] == "Worker"
		4: return row["group"] == "Ship"
		_: return true

func _refresh_choices() -> void:
	var rows: Array = model.get("assets", []).filter(_matches)
	var ids: Array[String] = []
	var titles: Array[String] = []
	for row in rows:
		ids.append(String(row["id"]))
		titles.append(String(row["title"]))
	var changed := ids != displayed_ids or picker.item_count != titles.size()
	if not changed:
		for i in titles.size():
			if picker.get_item_text(i) != titles[i]:
				changed = true
				break
	if changed:
		picker.clear()
		for title in titles:
			picker.add_item(title)
		displayed_ids = ids
	if selected_id not in displayed_ids:
		selected_id = displayed_ids[0] if not displayed_ids.is_empty() else ""
	picker.disabled = displayed_ids.is_empty()
	picker.select(displayed_ids.find(selected_id))
	_show_detail()

func _select(index: int) -> void:
	if index >= 0 and index < displayed_ids.size():
		selected_id = displayed_ids[index]
		_show_detail()

func _selected() -> Dictionary:
	for row in model.get("assets", []):
		if row["id"] == selected_id and _matches(row):
			return row
	return {}

func _show_detail() -> void:
	var row := _selected()
	empty.visible = row.is_empty()
	empty.text = "No assets need attention." if filter.selected == 1 else "No assets match this filter."
	detail_title.visible = not row.is_empty()
	detail.visible = not row.is_empty()
	controls.visible = not String(row.get("controls", "")).is_empty()
	_show_commands(row)
	_show_survey_commands(row)
	_show_mining_commands(row)
	_show_factory_commands(row)
	_show_logistics(row)
	if row.is_empty():
		detail_title.text = ""
		detail.text = ""
		return
	detail_title.text = "%s — %s" % [row["title"], row["state"]]
	detail_title.add_theme_color_override("font_color", Look.AMBER if row["state"] == "Attention" else Look.INK)
	detail.text = "Location: %s\n%s" % [row["location"], row["detail"]]

func _show_commands(row: Dictionary) -> void:
	var freight := String(row.get("id", "")).begins_with("freighter:")
	rest.visible = freight
	destination_picker.visible = freight
	assign_route.visible = freight
	command_hint.visible = freight
	if not freight:
		command_asset = ""
		return
	var previous := destination_picker.get_selected_id() if command_asset == selected_id and destination_picker.selected >= 0 else int(row.get("bound", -1))
	var destinations: Array = row.get("destinations", [])
	var changed := command_asset != selected_id or destination_picker.item_count != destinations.size()
	if not changed:
		for i in range(destinations.size()):
			if destination_picker.get_item_id(i) != int(destinations[i]["id"]) or destination_picker.get_item_text(i) != String(destinations[i]["label"]):
				changed = true
				break
	if changed:
		destination_picker.clear()
		for destination in destinations:
			destination_picker.add_item(String(destination["label"]), int(destination["id"]))
		var index := destination_picker.get_item_index(previous)
		destination_picker.select(index if index >= 0 else (0 if not destinations.is_empty() else -1))
	command_asset = selected_id
	_update_command_buttons(row)

func _update_command_buttons(row: Dictionary) -> void:
	var blocker := String(row.get("command_blocker", ""))
	var bound := int(row.get("bound", -2))
	var has_destination := destination_picker.selected >= 0
	var duplicate := has_destination and destination_picker.get_selected_id() == bound
	rest.disabled = not blocker.is_empty() or bound == -1
	destination_picker.disabled = not blocker.is_empty() or not has_destination
	assign_route.disabled = not blocker.is_empty() or not has_destination or duplicate
	command_hint.text = blocker if not blocker.is_empty() else "Survey a destination to unlock freight routes." if not has_destination else "Already assigned to this destination." if duplicate else "Assign a surveyed destination, or finish the current trip and rest."

func _show_survey_commands(row: Dictionary) -> void:
	var show_survey := String(row.get("id", "")).begins_with("survey:")
	survey_start.visible = show_survey
	survey_pause.visible = show_survey
	survey_hint.visible = show_survey
	var available := bool(model.get("survey_available", false))
	var active := bool(model.get("surveying", false))
	var complete := bool(model.get("survey_complete", false))
	survey_start.disabled = not available or active or complete
	survey_pause.disabled = not available or not active
	survey_hint.text = "These orders apply to the entire local survey fleet, not just this probe."
	if complete:
		survey_hint.text += " All local targets have been surveyed."
	if not available:
		survey_hint.text += " Survey command status unavailable."

func _request_mining(priority: String) -> void:
	var button: Button = mining_buttons.get(priority)
	if is_instance_valid(button) and button.visible and not button.disabled:
		mining_requested.emit(priority)

func _show_mining_commands(row: Dictionary) -> void:
	var id := String(row.get("id", ""))
	var show_mining := id == "dock" or id.begins_with("digger:")
	var available := bool(model.get("mining_available", false))
	var current := String(model.get("mining_priority", ""))
	mining_hint.visible = show_mining
	mining_hint.text = "Mining priorities apply to the dock and all its diggers."
	if not available:
		mining_hint.text += " Complete the dock or wait for native order status."
	else:
		mining_hint.text += " Current priority: " + String({"both":"ice and iron", "ice":"ice first", "iron":"iron first"}.get(current, "Not reported"))
	for priority in mining_buttons:
		var button: Button = mining_buttons[priority]
		button.visible = show_mining
		button.disabled = not available or current == priority

func _show_factory_commands(row: Dictionary) -> void:
	var show_factory := String(row.get("id", "")) == "factory"
	var available := bool(model.get("factory_available", false))
	var active := bool(model.get("factory_working", false))
	factory_start.visible = show_factory
	factory_pause.visible = show_factory
	factory_hint.visible = show_factory
	factory_start.disabled = not available or active
	factory_pause.disabled = not available or not active
	factory_hint.text = "Factory controls freight routes while active. Pausing retains existing routes. Set desired production counts below."
	_show_production(show_factory and available)

func show_command_result(result: String) -> void:
	command_result.text = result

func _show_production(show_targets: bool) -> void:
	var next: Array = model.get("production", []) if show_targets else []
	var changed := next != production_targets
	production_picker.visible = not next.is_empty()
	production_count.visible = production_picker.visible
	production_apply.visible = production_picker.visible
	if changed:
		var old := production_picker.selected
		production_targets = next.duplicate(true)
		production_picker.clear()
		for target in production_targets:
			production_picker.add_item("%s (desired %d)" % [target["label"], target["count"]])
		production_picker.select(clampi(old, 0, next.size()-1) if not next.is_empty() else -1)
	_sync_production(changed)

func _sync_production(reset: bool) -> void:
	var i := production_picker.selected
	if i < 0 or i >= production_targets.size():
		production_apply.disabled = true
		return
	var target: Dictionary = production_targets[i]
	production_count.max_value = int(target["max"])
	if reset:
		production_count.set_value_no_signal(int(target["count"]))
	production_apply.disabled = int(production_count.value) == int(target["count"])

func _apply_production() -> void:
	var i := production_picker.selected
	if not production_apply.visible or production_apply.disabled or i < 0 or i >= production_targets.size():
		return
	var target: Dictionary = production_targets[i]
	production_requested.emit(String(target["kind"]), int(target["body"]), int(production_count.value))

func _show_logistics(row: Dictionary) -> void:
	var actions: Dictionary = model.get("logistics", {})
	var id := String(row.get("id", ""))
	logistics_repeat.visible = id == "hauler" and actions.has("gas")
	for action in logistics_buttons:
		var button: Button = logistics_buttons[action]
		var spec: Dictionary = actions.get(action, {})
		button.visible = not spec.is_empty() and (id == "hauler" if action != "build" else id in ["builder","dock"])
		button.text = String(spec.get("label", ""))
		button.tooltip_text = String(spec.get("blocker", ""))
		button.disabled = not button.tooltip_text.is_empty()

func _request_logistics(action: String) -> void:
	var button: Button = logistics_buttons[action]
	if button.visible and not button.disabled:
		logistics_requested.emit(action, logistics_repeat.button_pressed)
