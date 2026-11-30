extends CanvasLayer
const Planner = preload("res://earned_eye/engineering_planner.gd")
var host: Node
var menu: PanelContainer
var projects: ItemList
var detail: Label
var telemetry: Label
var selected_label: Label
var select_button: Button
var power_button: Button
var entries: Array[Dictionary] = []
var inspected_id := ""
var chosen_id := ""
var last_energy: Variant = null
var observed_delta: Variant = null
var refresh_clock := 0.0

func mount(eye: Node) -> void:
	host = eye
	layer = 5
	menu = PanelContainer.new()
	add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.offset_left = 18
	menu.offset_top = 18
	menu.offset_right = -18
	menu.offset_bottom = -18
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.055, 0.055, 1)
	style.border_color = Color(0.24, 0.48, 0.42)
	style.set_border_width_all(1)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	menu.add_theme_stylebox_override("panel", style)
	var layout := VBoxContainer.new()
	menu.add_child(layout)
	var header := HBoxContainer.new()
	layout.add_child(header)
	var title := Label.new()
	title.text = "FIX_IT // ENGINEERING TERMINAL"
	title.add_theme_font_size_override("font_size", 23)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = "Close [Tab]"
	close.pressed.connect(toggle)
	header.add_child(close)
	telemetry = Label.new()
	telemetry.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(telemetry)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(body)
	projects = ItemList.new()
	projects.custom_minimum_size.x = 285
	projects.size_flags_vertical = Control.SIZE_EXPAND_FILL
	projects.item_selected.connect(inspect_index)
	body.add_child(projects)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(scroll)
	detail = Label.new()
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(detail)
	select_button = Button.new()
	select_button.text = "Set as active project (planning only)"
	select_button.pressed.connect(select_inspected)
	right.add_child(select_button)
	power_button = Button.new()
	power_button.text = "Run optical power test"
	power_button.pressed.connect(run_optical_test)
	right.add_child(power_button)
	selected_label = Label.new()
	selected_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(selected_label)
	menu.show()
	refresh()

func toggle() -> void:
	menu.visible = not menu.visible
	if menu.visible:
		refresh()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		toggle()
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	refresh_clock += delta
	if refresh_clock >= 1.0:
		refresh_clock = 0.0
		refresh(true)

func snapshot() -> Dictionary:
	var s := {"ready": host.ready_for_boot, "eye_online": host.eye_online}
	if host.sim != null and host.ready_for_boot:
		s["energy_j"] = host.sim.get_stored_energy_j()
		s["integrity"] = host.sim.get_integrity()
		s["allocations"] = host.sim.get_power_allocations()
		if host.sim.has_method("get_storage_used_kg"):
			s["stored_kg"] = host.sim.get_storage_used_kg()
	return s

func number_text(value: Variant, scale: float, unit: String) -> String:
	return "%.2f %s" % [float(value)*scale,unit] if Planner.known_number(value) else "unknown"

func refresh(sample_energy: bool = false) -> void:
	var s := snapshot()
	var energy: Variant = s.get("energy_j")
	if not Planner.known_number(energy):
		last_energy = null
		observed_delta = null
	elif sample_energy or not Planner.known_number(last_energy):
		observed_delta = float(energy) - float(last_energy) if Planner.known_number(last_energy) else null
		last_energy = energy
	s["energy_delta_j"] = observed_delta
	telemetry.text = "BATTERY %s | STORED MATERIAL %s | OPTICS %s\nCapacity / solar fragment output: unverified | Environment: unidentified" % [
		number_text(energy,0.001,"kJ"),number_text(s.get("stored_kg"),1.0,"kg"),"FEED ACTIVE" if host.eye_online else "OFFLINE"]
	entries = Planner.recommend(s)
	# Preserve inspected project by identity when recommendation order changes.
	projects.clear()
	var selected := 0
	for i in entries.size():
		var item := entries[i]
		projects.add_item(String(item["title"]))
		if item["id"] == inspected_id:
			selected = i
	projects.select(selected)
	inspect_index(selected)
	update_active()

func inspect_index(index: int) -> void:
	if index < 0 or index >= entries.size():
		return
	var item := entries[index]
	inspected_id = item["id"]
	detail.text = "%s\n\n%s\n\nREASON\n%s\n\nPREREQUISITES\n%s\n\nSelection records intent only. No materials consumed and no hardware granted." % [item["title"],item["state"],item["why"],item["requirements"]]
	power_button.visible = inspected_id == "optics"
	power_button.disabled = item["state"] != "POWER TEST AVAILABLE"

func select_inspected() -> void:
	if not inspected_id.is_empty():
		chosen_id = inspected_id
	update_active()

func update_active() -> void:
	selected_label.text = "ACTIVE PROJECT: none selected"
	for item in entries:
		if item["id"] == chosen_id:
			selected_label.text = "ACTIVE PROJECT: %s // %s" % [item["title"],item["state"]]
			break

func run_optical_test() -> void:
	if inspected_id != "optics" or power_button.disabled:
		return
	host.route_optical_power(true)
	refresh()
