extends VBoxContainer
# Genesis III/7: player-operated test-cell bench. Native simulation is the only
# authority for prerequisites, materials, energy, measurements and saves.
const ROLES := ["Positive electrode", "Negative electrode", "Electrolyte", "Separator"]
const STEPS := ["measure", "charge", "discharge", "thermal", "install_battery"]
## What each part has to do, and what the player has measured that bears on it.
const ROLE_JOBS := [
	"Takes in electrons and ions when the cell runs. It should pass current.",
	"Gives up electrons and ions when the cell runs. It should pass current.",
	"Lets ions cross between the electrodes but should not carry electrons.",
	"Keeps the electrodes apart so they cannot short, while ions still pass through."]
const Look = preload("res://earned_eye/interface_theme.gd")
var role_status: Array[Label] = []
var chosen: Array[bool] = [false, false, false, false]   # the player picked this one
var trial_button: Button
var trial_all_button: Button
var trial_text: Label
var trials: Dictionary = {}       # arrangement -> reading, this session only
var use_best_button: Button
var overall: Label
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
		var role := role_pickers.size()
		picker.item_selected.connect(func(_index: int):
			chosen[role] = true
			refresh())
		column.add_child(picker)
		role_pickers.append(picker)
		var job := Label.new()
		job.text = ROLE_JOBS[role_pickers.size() - 1]
		job.theme_type_variation = "MutedLabel"
		job.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(job)
		var status := Label.new()
		status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(status)
		role_status.append(status)
	overall = Label.new()
	overall.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(overall)
	# Nothing the single-specimen tests measure says which order works, so the
	# order is tried dry first instead of being guessed with sealed material.
	var trial_row := HBoxContainer.new()
	add_child(trial_row)
	trial_button = Button.new()
	trial_button.text = "Try this arrangement dry (5 J)"
	trial_button.tooltip_text = "Clamps the four specimens together without cutting or sealing them. Uses no material."
	trial_button.pressed.connect(_trial)
	trial_row.add_child(trial_button)
	trial_all_button = Button.new()
	trial_all_button.text = "Try all 24 orders (120 J)"
	trial_all_button.tooltip_text = "Tries every order of these four specimens. Uses no material."
	trial_all_button.pressed.connect(_trial_all)
	trial_row.add_child(trial_all_button)
	use_best_button = Button.new()
	use_best_button.text = "Use the best order"
	use_best_button.pressed.connect(_use_best)
	trial_row.add_child(use_best_button)
	trial_text = Label.new()
	trial_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(trial_text)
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

## The button a plan step means, in the words on it.
static func button_name(action: String) -> String:
	return {"assemble":"choose four specimens, try the order dry, then Assemble","manufacture":"Manufacture battery module"}.get(action, "%s → Run cell experiment" % action)

func _specimens(r: PackedStringArray) -> bool:
	return r.size() == 4 and not r.has("") and r[0] != r[1] and r[0] != r[2] and r[0] != r[3] and r[1] != r[2] and r[1] != r[3] and r[2] != r[3]

func _trial() -> void:
	if not _ready_sim() or trial_button.disabled:
		return
	var r := _roles()
	var reading: Dictionary = eye.sim.trial_cell_stack(r)
	if not reading.is_empty():
		trials["|".join(r)] = reading
	refresh()

func _orders(r: PackedStringArray) -> Array[PackedStringArray]:
	var out: Array[PackedStringArray] = []
	for a in 4:
		for b in 4:
			for c in 4:
				if a != b and b != c and a != c:
					out.append(PackedStringArray([r[a], r[b], r[c], r[6 - a - b - c]]))
	return out

func _trial_all() -> void:
	if not _ready_sim() or trial_all_button.disabled:
		return
	for order in _orders(_roles()):
		if trials.has("|".join(order)):
			continue
		var reading: Dictionary = eye.sim.trial_cell_stack(order)
		if reading.is_empty():
			break
		trials["|".join(order)] = reading
	refresh()

## Passing orders first, then the one that returns most of its charge.
func best_order(r: PackedStringArray) -> PackedStringArray:
	var best := PackedStringArray()
	for order in _orders(r):
		var t: Dictionary = trials.get("|".join(order), {})
		if t.get("pass", false) and (best.is_empty() or t["efficiency"] > trials["|".join(best)]["efficiency"]):
			best = order
	return best

func _use_best() -> void:
	var best := best_order(_roles())
	if best.is_empty():
		return
	for i in 4:
		chosen[i] = pick_lot(role_pickers[i], best[i])
	refresh()

func pick_lot(picker: OptionButton, lot: String) -> bool:
	for i in picker.item_count:
		if picker.get_item_text(i) == lot and not picker.is_item_separator(i):
			picker.select(i)
			return true
	return false

func trial_summary(r: PackedStringArray) -> String:
	if not _specimens(r):
		return ""
	var t: Dictionary = trials.get("|".join(r), {})
	var tried := 0
	var passed := 0
	for order in _orders(r):
		var one: Dictionary = trials.get("|".join(order), {})
		tried += 1 if not one.is_empty() else 0
		passed += 1 if one.get("pass", false) else 0
	var mark := func(ok: bool) -> String: return "good" if ok else "FAILS"
	var text := "This order has not been tried dry yet. The tests so far measure each specimen alone. How four of them work together depends on the order, and a sealed cell cannot be taken apart." if t.is_empty() else \
		"Dry reading: %.2f V (needs 0.50 or more: %s), %.0f ohm (65 or less: %s), %.0f K when run hard (320 or less: %s), returns %.0f%% of its charge (55 or more: %s).\n%s" % [
		t["ocv_v"], mark.call(t["ocv_ok"]), t["internal_ohm"], mark.call(t["ohm_ok"]), t["peak_k"], mark.call(t["heat_ok"]), 100.0 * t["efficiency"], mark.call(t["efficiency_ok"]),
		"This order should qualify. Only the sealed cell's own tests prove it." if t["pass"] else "A cell sealed in this order would fail. Try another order."]
	if tried > 0:
		text += "\n%d of 24 orders of these four tried, %d would qualify." % [tried, passed]
	return text

func _assemble() -> void:
	if not _ready_sim():
		return
	var r := _roles()
	if assembly_button.disabled:
		return
	last_result = "Cell assembled." if eye.sim.assemble_test_cell(r[0], r[1], r[2], r[3]) else "Assembly refused by native simulation."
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

## Fills the four lists: specimens that can go in, those that still need a test,
## then those that never can, with the reason under each choice.
func refresh_roles(samples: PackedStringArray) -> PackedStringArray:
	var ready: Array[String] = []
	var waiting: Array[String] = []
	var spent: Array[String] = []
	var status := {}
	for lot in samples:
		status[lot] = eye.sim.get_cell_role_status(lot)
		(ready if status[lot]["ready"] else waiting if not String(status[lot]["test"]).is_empty() else spent).append(lot)
	var taken: Array[String] = []
	for i in role_pickers.size():
		var picker := role_pickers[i]
		var previous := _selected_text(picker)
		var wanted: Array[String] = []
		for group in [["CAN BE USED", ready], ["NEEDS TESTS FIRST", waiting], ["CANNOT BE USED", spent]]:
			if not group[1].is_empty():
				wanted.append(group[0])
				wanted.append_array(group[1])
		var shown: Array[String] = []
		for k in picker.item_count:
			shown.append(picker.get_item_text(k))
		if shown != wanted:
			picker.clear()
			for text in wanted:
				if text in ["CAN BE USED", "NEEDS TESTS FIRST", "CANNOT BE USED"]:
					picker.add_separator(text)
				else:
					picker.add_item(text)
			for k in picker.item_count:
				var lot := picker.get_item_text(k)
				if status.has(lot):
					picker.set_item_disabled(k, spent.has(lot))
		# Keep the player's choice; otherwise offer a usable specimen no other role has.
		if previous.is_empty() or not status.has(previous) or spent.has(previous) or not chosen[i] and waiting.has(previous) and not ready.is_empty():
			chosen[i] = false
			previous = ""
			for lot in ready + waiting:
				if not taken.has(lot) and not _chosen_elsewhere(lot, i):
					previous = lot
					break
		if previous.is_empty() or not pick_lot(picker, previous):
			picker.select(-1)
			previous = ""
		taken.append(previous)
	var r := _roles()
	var good := 0
	for i in 4:
		var line := "No specimen left for this role. Collect or cut an untreated one."
		var color := Look.RED
		if not r[i].is_empty():
			var s: Dictionary = status[r[i]]
			if r.count(r[i]) > 1:
				line = "Chosen for two roles. Each role needs its own specimen."
			elif s["ready"]:
				good += 1
				line = "Ready: %.0f g on hand, uses 20 g." % (1000.0 * eye.sim.get_inventory_kg(r[i]))
				color = Look.GREEN
			else:
				line = "%s." % s["reason"]
				color = Look.AMBER
			line += "\n" + evidence(r[i])
		role_status[i].text = line
		role_status[i].add_theme_color_override("font_color", color)
	overall.text = "%d of 4 roles ready. %d specimens can be used, %d need tests first, %d cannot be used." % [good, ready.size(), waiting.size(), spent.size()]
	return r

func _chosen_elsewhere(lot: String, role: int) -> bool:
	for i in role_pickers.size():
		if i != role and _selected_text(role_pickers[i]) == lot:
			return true
	return false

## What has been measured on it that matters in a cell.
func evidence(lot: String) -> String:
	for record in eye.sim.get_research_knowledge():
		if record.get("lot") != lot:
			continue
		var parts: PackedStringArray = []
		if record.has("resistance_ohm"):
			var ohm: float = record["resistance_ohm"]
			parts.append("%s ohm (%s)" % [String.num(ohm, 0), "passes current well" if ohm < 100.0 else "blocks current" if ohm > 100000.0 else "passes some current"])
		if record.has("temperature_rise_k"):
			parts.append("warms %.1f K per pulse" % record["temperature_rise_k"])
		if record.has("bias_pulse_tick"):
			parts.append("polarizes %.1f mV" % record["bias_pulse_relaxation_mv"])
		return "Measured: " + ", ".join(parts) if not parts.is_empty() else "Nothing measured yet."
	return ""

func refresh(auto_select: bool = true) -> void:
	if assembly_button == null:
		return
	show_cell_receipt({})
	if not _ready_sim():
		for button in [assembly_button,run_button,pack_button,trial_button,trial_all_button,use_best_button]:
			button.disabled = true
		status_text.text = "Campaign experimental cell laboratory unavailable; physical intake and powered instruments required."
		return
	var r := refresh_roles(eye.sim.get_research_samples())
	var assembly_reason: String = eye.sim.get_cell_assembly_blocker(r[0],r[1],r[2],r[3])
	assembly_button.disabled = not assembly_reason.is_empty()
	assembly_button.tooltip_text = assembly_reason
	var trial_reason: String = eye.sim.get_cell_trial_blocker(r)
	trial_button.disabled = not trial_reason.is_empty() or trials.has("|".join(r))
	var untried := _orders(r).filter(func(o): return not trials.has("|".join(o))).size() if _specimens(r) else 0
	trial_all_button.disabled = not trial_reason.is_empty() or untried == 0 or eye.sim.get_stored_energy_j() < 5.0 * untried
	use_best_button.disabled = not _specimens(r) or best_order(r).is_empty() or best_order(r) == r
	trial_text.text = trial_summary(r)
	trial_text.visible = not trial_text.text.is_empty()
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
	if cell_id.is_empty():
		run_button.disabled = true
	else:
		run_button.disabled = not reason.is_empty()
	if not cell_id.is_empty():
		if run_button.disabled and auto_select:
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

# Navigation only; preserve native blockers and never invoke action handlers.
func focus_plan_action(cell_id: String, action: String) -> void:
	refresh()
	if action == "assemble":
		assembly_button.grab_focus()
		return
	for i in cell_picker.item_count:
		if cell_picker.get_item_text(i) == cell_id:
			cell_picker.select(i)
			if action == "manufacture":
				refresh(false)
				pack_button.grab_focus()
				return
			for j in step_picker.item_count:
				if step_picker.get_item_text(j) == action:
					step_picker.select(j)
					refresh(false)
					step_picker.grab_focus()
					return
	status_text.text += "\nPlanned cell or action unavailable; review current receipts."