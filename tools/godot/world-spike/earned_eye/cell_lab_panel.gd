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
var cell_diagram: VBoxContainer
var diagram_title: Label
var diagram_roles: Array[Label]=[]
var diagram_measurement: Label
var diagram_energy: Label
var diagram_package: Label
var diagram_state: Dictionary={}
## Set by focus() for one refresh so a plan's chosen step is shown even when
## the native gate blocks it (the player then sees why).
var hold_step := false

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
	mount_diagram()
	refresh()

# A receipt schematic, not a physical camera or a second electrochemical model.
func mount_diagram() -> void:
	cell_diagram=VBoxContainer.new()
	add_child(cell_diagram)
	diagram_title=Label.new()
	cell_diagram.add_child(diagram_title)
	var roles_grid:=GridContainer.new()
	roles_grid.columns=2
	cell_diagram.add_child(roles_grid)
	for i in range(4):
		var panel:=PanelContainer.new()
		panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var style:=StyleBoxFlat.new()
		style.bg_color=[Color(0.22,0.12,0.10),Color(0.10,0.17,0.24),Color(0.13,0.22,0.19),Color(0.21,0.21,0.21)][i]
		style.content_margin_left=8
		style.content_margin_right=8
		style.content_margin_top=5
		style.content_margin_bottom=5
		panel.add_theme_stylebox_override("panel",style)
		roles_grid.add_child(panel)
		var label:=Label.new()
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		panel.add_child(label)
		diagram_roles.append(label)
	diagram_measurement=Label.new()
	diagram_energy=Label.new()
	diagram_package=Label.new()
	for label in [diagram_measurement,diagram_energy,diagram_package]:
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		cell_diagram.add_child(label)
	show_cell_receipt({})

func show_cell_receipt(record: Dictionary) -> void:
	diagram_state={}
	cell_diagram.hide()
	var roles: Variant=record.get("roles")
	if not (roles is PackedStringArray) or roles.size()!=4 or String(record.get("lot","")).is_empty():
		return
	for role in roles:
		if role.is_empty():
			return
	diagram_state=record.duplicate(true)
	diagram_title.text="SEALED CELL // NATIVE RECEIPT SCHEMATIC (not physical geometry)"
	for i in range(4):
		diagram_roles[i].text="%s\n%s"%[ROLES[i],roles[i]]
	var measured: bool=record.get("measured_tick",0)>0
	diagram_measurement.text=("Measured: %.2f V open circuit | %.1f ohm internal resistance"%[record["ocv_v"],record["internal_ohm"]]) if measured else "Electrical characterization: not yet measured"
	diagram_energy.text="Bus input %.1f J  >  Cell buffer %.1f J  >  Isolated load %.1f J (cumulative input/output; buffer current)\n%d completed cycles | %s | %s"%[record["charge_input_j"],record["buffered_j"],record["load_output_j"],record["cycles"],"charged" if record["charged"] else "not charged","thermal tested" if record["thermal_tested"] else "thermal test pending"]
	if record.get("thermal_tested",false):
		diagram_energy.text+=" | %.1f K peak"%record["peak_k"]
	diagram_package.text="Prototype qualified; packaging not yet recorded" if record.get("qualified_candidate",false) else "Prototype not qualified"
	if record.get("module_manufactured",false):
		diagram_package.text="Module %s | %.3f kg | %.2f J derated capacity\nConductor: %s | Insulator: %s"%["INSTALLED" if record.get("module_installed",false) else "BANKED / NOT INSTALLED",record["module_mass_kg"],record["module_capacity_j"],record["conductor_lot"],record["insulator_lot"]]
	cell_diagram.show()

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
	show_cell_receipt({})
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
		if run_button.disabled and not hold_step:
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
		show_cell_receipt(c)
		details = "Selected cell: %s | recorded measurements and material lineage below." % c["lot"]
		details += "\nNative bus capacity: %.2f J | packaging: %s" % [eye.sim.get_energy_capacity_j(),"ready" if pack_reason.is_empty() else pack_reason]
	status_text.text = "%s\nAssembly: %s\nNext test: %s\n%s" % [last_result, "ready" if assembly_reason.is_empty() else assembly_reason, "ready" if reason.is_empty() else reason, details]

## Engineering plan "Go to step" for the cell bench: selects the plan's role
## specimens, cell and action. Only changes what is selected on screen; the
## player still presses the button. Returns false when the cell is not listed.
func focus(target: Dictionary) -> bool:
	if not _ready_sim():
		return false
	refresh()
	var action := String(target.get("cell_action", ""))
	if action == "assemble":
		var roles: Array = target.get("roles", [])
		for i in mini(roles.size(), role_pickers.size()):
			for j in role_pickers[i].item_count:
				if role_pickers[i].get_item_text(j) == String(roles[i]):
					role_pickers[i].select(j)
		refresh()
		assembly_button.grab_focus.call_deferred()
		return _roles() == PackedStringArray(roles)
	var cell_index := -1
	for i in cell_picker.item_count:
		if cell_picker.get_item_text(i) == String(target.get("cell", "")):
			cell_index = i
	if cell_index < 0:
		return false
	cell_picker.select(cell_index)
	if action != "manufacture":
		var choices: Array = ["charge","discharge"] if action == "cycle" else [action]
		var chosen: String = choices[0]
		for c in choices:
			if eye.sim.get_cell_step_blocker(String(target["cell"]), c).is_empty():
				chosen = c
				break
		step_picker.select(STEPS.find(chosen))
	hold_step = true
	refresh()
	hold_step = false
	(pack_button if action == "manufacture" else run_button).grab_focus.call_deferred()
	return true
