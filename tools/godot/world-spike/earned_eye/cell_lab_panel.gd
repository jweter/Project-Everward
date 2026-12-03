extends VBoxContainer
# Genesis III/7: player-operated test-cell bench. Native simulation is the only
# authority for prerequisites, materials, energy, measurements and saves.
const ROLES := ["Positive electrode", "Negative electrode", "Electrolyte", "Separator"]
const STEPS := ["measure", "charge", "discharge", "thermal", "install_battery"]
var conductor_picker: OptionButton
var insulator_picker: OptionButton
var pack_button: Button
var eye: Node
var role_pickers: Array[OptionButton] = []
var cell_picker: OptionButton
var step_picker: OptionButton
var assembly_button: Button
var run_button: Button
var status_text: Label
var last_result := ""

func mount(host: Node) -> void:
	eye = host
	var heading := Label.new()
	heading.text = "EXPERIMENTAL CELL // FOUR PHYSICAL SPECIMENS"
	add_child(heading)
	var row := GridContainer.new()
	row.columns=2
	add_child(row)
	for label in ROLES:
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(column)
		var label_node := Label.new()
		label_node.text = label
		column.add_child(label_node)
		var picker := OptionButton.new()
		picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		picker.fit_to_longest_item=false
		picker.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		picker.item_selected.connect(func(_index: int): refresh())
		column.add_child(picker)
		role_pickers.append(picker)
	assembly_button = Button.new()
	assembly_button.text = "Assemble sealed test cell (0.02 kg per role / 80 J)"
	assembly_button.pressed.connect(_assemble)
	add_child(assembly_button)
	var action_row := HBoxContainer.new()
	add_child(action_row)
	cell_picker = OptionButton.new()
	cell_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell_picker.fit_to_longest_item=false
	cell_picker.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	cell_picker.item_selected.connect(func(_index: int): refresh())
	action_row.add_child(cell_picker)
	step_picker = OptionButton.new()
	for step in STEPS:
		step_picker.add_item(step)
	step_picker.item_selected.connect(func(_index: int): refresh())
	action_row.add_child(step_picker)
	run_button = Button.new()
	run_button.text = "Run cell experiment"
	run_button.pressed.connect(_run)
	action_row.add_child(run_button)
	var pack_row := HBoxContainer.new()
	add_child(pack_row)
	conductor_picker = OptionButton.new()
	insulator_picker = OptionButton.new()
	for picker in [conductor_picker,insulator_picker]:
		picker.tooltip_text = "QC-passed conductor" if picker == conductor_picker else "QC-passed insulator"
		picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		picker.fit_to_longest_item=false
		picker.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		picker.item_selected.connect(func(_index: int): refresh())
		pack_row.add_child(picker)
	pack_button = Button.new()
	pack_button.text = "Manufacture battery module (150 J)"
	pack_button.pressed.connect(_pack)
	add_child(pack_button)
	status_text = Label.new()
	status_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(status_text)
	refresh()

func _ready_sim() -> bool:
	return eye != null and eye.sim != null and eye.ready_for_boot and not eye.sim.is_research_bench() and eye.sim.has_method("get_test_cells") and eye.sim.has_method("manufacture_battery")

func _selected_text(picker: OptionButton) -> String:
	return picker.get_item_text(picker.selected) if picker.selected >= 0 else ""

func _roles() -> PackedStringArray:
	var chosen := PackedStringArray()
	for picker in role_pickers:
		chosen.append(_selected_text(picker))
	return chosen

func _assemble() -> void:
	if not _ready_sim():
		return
	var r := _roles()
	last_result = "Cell assembly accepted." if eye.sim.assemble_test_cell(r[0], r[1], r[2], r[3]) else "Assembly refused by native simulation."
	refresh()

func _run() -> void:
	if not _ready_sim():
		return
	var cell_id := _selected_text(cell_picker)
	var step := _selected_text(step_picker)
	last_result = "Native cell experiment recorded: %s." % step if eye.sim.run_cell_step(cell_id, step) else "Cell experiment refused by native simulation."
	refresh()

func _pack() -> void:
	if not _ready_sim():
		return
	last_result = "Module manufactured; select install_battery (50 J) on a later tick." if eye.sim.manufacture_battery(_selected_text(cell_picker),_selected_text(conductor_picker),_selected_text(insulator_picker)) else "Module refused by native simulation."
	refresh()

func refresh_parts(picker: OptionButton, kind: String) -> void:
	var previous := _selected_text(picker)
	picker.clear()
	for r in eye.sim.get_research_knowledge():
		if r.get("electrical_kind") == kind and r.get("electrical_qc_pass",false):
			var lot := String(r.get("electrical_lot",""))
			if eye.sim.get_inventory_kg(lot)>0.0:
				picker.add_item(lot)
				if lot == previous:
					picker.select(picker.item_count-1)
	if picker.selected<0 and picker.item_count>0:
		picker.select(0)

func refresh() -> void:
	if assembly_button == null:
		return
	assembly_button.disabled = true
	run_button.disabled = true
	pack_button.disabled = true
	if not _ready_sim():
		status_text.text = "Campaign experimental cell laboratory unavailable; physical intake and powered instruments required."
		return
	var samples: PackedStringArray = eye.sim.get_research_samples()
	for picker in role_pickers:
		var previous := _selected_text(picker)
		picker.clear()
		for lot in samples:
			picker.add_item(lot)
		if picker.item_count > 0:
			var found := samples.find(previous)
			picker.select(found if found >= 0 else 0)
	var r := _roles()
	var assembly_reason: String = eye.sim.get_cell_assembly_blocker(r[0],r[1],r[2],r[3])
	assembly_button.disabled = not assembly_reason.is_empty()
	var cells: Array = eye.sim.get_test_cells()
	var previous_id := _selected_text(cell_picker)
	cell_picker.clear()
	for cell in cells:
		cell_picker.add_item(String(cell["lot"]))
	var selected := -1
	for i in cell_picker.item_count:
		if cell_picker.get_item_text(i) == previous_id:
			selected = i
	if selected < 0 and cell_picker.item_count > 0:
		selected = cell_picker.item_count - 1
	if selected >= 0:
		cell_picker.select(selected)
	var cell_id := _selected_text(cell_picker)
	var reason: String = eye.sim.get_cell_step_blocker(cell_id,_selected_text(step_picker))
	if not cell_id.is_empty():
		run_button.disabled = not reason.is_empty()
		if run_button.disabled:
			for i in step_picker.item_count:
				var candidate := step_picker.get_item_text(i)
				if eye.sim.get_cell_step_blocker(cell_id,candidate).is_empty():
					step_picker.select(i)
					reason = ""
					run_button.disabled = false
					break
	refresh_parts(conductor_picker,"conductor")
	refresh_parts(insulator_picker,"insulator")
	var pack_reason: String = eye.sim.get_battery_manufacture_blocker(cell_id,_selected_text(conductor_picker),_selected_text(insulator_picker))
	pack_button.disabled = not pack_reason.is_empty()
	var details := ""
	for c in cells:
		if c["lot"] != cell_id:
			continue
		details = "Cell: %s | %d completed cycles | %.2f V OCV | %.1f ohm internal resistance | %.0f J charging input | %.0f J delivered to isolated load | %.0f J buffered | %.1f K peak" % [c["lot"],c["cycles"],c["ocv_v"],c["internal_ohm"],c["charge_input_j"],c["load_output_j"],c["buffered_j"],c["peak_k"]]
		details += "\n" + ("Experimental candidate QUALIFIED" if c["qualified_candidate"] else "Candidate NOT QUALIFIED / work incomplete.")
		if c.get("module_manufactured",false):
			details += "\nModule: %.3f kg | %.2f J derated capacity | %s" % [c["module_mass_kg"],c["module_capacity_j"],"INSTALLED" if c["module_installed"] else "banked, uninstalled"]
		details += "\nNative bus capacity: %.2f J | packaging: %s" % [eye.sim.get_energy_capacity_j(),"ready" if pack_reason.is_empty() else pack_reason]
	status_text.text = "%s\nAssembly: %s\nNext test: %s\n%s" % [last_result, "ready" if assembly_reason.is_empty() else assembly_reason, "ready" if reason.is_empty() else reason, details]
