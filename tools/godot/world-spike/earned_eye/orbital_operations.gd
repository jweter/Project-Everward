extends PanelContainer
## Selectable read-only local orbital status. Order buttons remain in their
## established native-backed cards; this view never issues an order.
signal controls_requested(card: String)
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
		filter.select(0)
		displayed_ids.clear()
		picker.clear()
		detail.text = ""
		return
	overview.text = String(model.get("overview", "Status not reported"))
	var tick: Variant = model.get("tick")
	observed.text = ("Local simulation snapshot · tick %s" % str(tick) if tick != null else "Local simulation snapshot · tick not reported") + "\nRemote signal age, link availability and per-asset power are not reported here."
	var status := Link.assess({}, int(tick) if tick is int else 0, 0)
	communications.text = "Remote link: %s · last contact not reported. Local controls remain available." % String(status["state"])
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
	if row.is_empty():
		detail_title.text = ""
		detail.text = ""
		return
	detail_title.text = "%s — %s" % [row["title"], row["state"]]
	detail_title.add_theme_color_override("font_color", Look.AMBER if row["state"] == "Attention" else Look.INK)
	detail.text = "Location: %s\n%s" % [row["location"], row["detail"]]
