extends VBoxContainer
const Plain = preload("res://earned_eye/plain_words.gd")
## The Materials screen: every recovered specimen in a table that sorts and filters,
## its details and test reports beside it, and a second specimen next to it to compare.
const Look = preload("res://earned_eye/interface_theme.gd")
const Catalog = preload("res://earned_eye/material_catalog.gd")
const Identity = preload("res://earned_eye/material_identity.gd")
const Reports = preload("res://earned_eye/lab_reports.gd")
const Readout = preload("res://earned_eye/readout.gd")

signal research_asked(lot: String)
signal picture_asked(lot: String, test: String, tick: int)
const TestBench = preload("res://earned_eye/test_bench.gd")

const COLUMNS := ["Specimen", "Original left", "Made from it", "Condition", "Resistance", "Melts", "Fracture", "To test"]
const WIDTHS := [284, 96, 104, 92, 84, 52, 92, 60]
const KEY_WIDTH := 120.0
const HELP := ["The name on its receipt", "Untouched specimen still in storage, in grams", "Refined, cast, crushed or formed material still in storage, in grams",
	"Untreated specimens keep every option open", "Contact resistance at 1 V", "Seen in the melting test", "Load at which it broke, or the highest load it stood", "Basic tests still open"]
var storage: Label
var left: VBoxContainer
var search: LineEdit
var toolbar: HFlowContainer
var table: Tree
var count_label: Label
var heading: Label
var compare_button: Button
var research_button: Button
var picture_button: Button
var shown_report: Dictionary = {}
var report_picker: OptionButton
var left_text: Readout
var right_box: VBoxContainer
var right_head: Label
var right_text: Readout
var records: Array = []
var observations: Array = []
var filter_key := "all"
var sort_column := 0
var descending := false
var selected_lot := ""
var pinned_lot := ""
var shown := ""
## Rocks with several pieces are one line; the player opens it to see each piece.
var folded := {}

func _init() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	storage = Label.new()
	storage.theme_type_variation = "MutedLabel"
	storage.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(storage)
	toolbar = HFlowContainer.new()
	add_child(toolbar)
	search = LineEdit.new()
	search.placeholder_text = "Search specimens and places"
	search.clear_button_enabled = true
	search.custom_minimum_size.x = 240
	search.text_changed.connect(func(_text): rebuild())
	toolbar.add_child(search)
	var split := HSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	add_child(split)
	left = VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.7
	left.custom_minimum_size.x = 200
	split.add_child(left)
	table = Tree.new()
	table.columns = COLUMNS.size()
	table.column_titles_visible = true
	table.hide_root = true
	table.select_mode = Tree.SELECT_ROW
	table.custom_minimum_size = Vector2(0, 180)
	table.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for i in COLUMNS.size():
		table.set_column_title_tooltip_text(i, HELP[i] + ". Click to sort.")
		table.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
		table.set_column_custom_minimum_width(i, WIDTHS[i])
		table.set_column_expand(i, i == 0)
	table.column_title_clicked.connect(sort_by)
	table.item_selected.connect(func(): select(String(table.get_selected().get_metadata(0))))
	table.item_collapsed.connect(func(item): folded[Identity.rock_of(String(item.get_metadata(0)))] = item.collapsed)
	left.add_child(table)
	count_label = Label.new()
	count_label.theme_type_variation = "MutedLabel"
	count_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(count_label)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.custom_minimum_size.x = 300
	split.add_child(right)
	heading = Label.new()
	heading.theme_type_variation = "HeadingLabel"
	right.add_child(heading)
	report_picker = OptionButton.new()
	report_picker.clip_text = true
	report_picker.fit_to_longest_item = false
	report_picker.tooltip_text = "The summary, or the report of one finished test"
	report_picker.item_selected.connect(func(_index): show_detail())
	right.add_child(report_picker)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = 150
	right.add_child(scroll)
	var pair := HBoxContainer.new()
	pair.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pair.add_theme_constant_override("separation", 16)
	scroll.add_child(pair)
	left_text = Readout.new()
	left_text.key_width = KEY_WIDTH
	left_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pair.add_child(left_text)
	right_box = VBoxContainer.new()
	right_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pair.add_child(right_box)
	right_head = Label.new()
	right_head.theme_type_variation = "HeadingLabel"
	right_box.add_child(right_head)
	right_text = Readout.new()
	right_text.key_width = KEY_WIDTH
	right_box.add_child(right_text)
	right_box.hide()
	var actions := HBoxContainer.new()
	right.add_child(actions)
	compare_button = Button.new()
	compare_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	compare_button.tooltip_text = "Keeps this specimen on screen while you choose another one in the table"
	compare_button.pressed.connect(toggle_compare)
	actions.add_child(compare_button)
	research_button = Button.new()
	research_button.text = "Test it in Research"
	research_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	research_button.pressed.connect(func(): research_asked.emit(selected_lot))
	actions.add_child(research_button)
	picture_button = Button.new()
	picture_button.text = "See this test"
	picture_button.tooltip_text = "Opens Observe with the fixture as it stood for this test"
	picture_button.pressed.connect(func(): picture_asked.emit(selected_lot, String(shown_report["test"]), int(shown_report["tick"])))
	actions.add_child(picture_button)
	picture_button.hide()

func present(all: Array, log_rows: Array, storage_text: String) -> void:
	records = all.filter(func(r): return r.get("provenance") == "physical intake receipt" and not String(r.get("lot", "")).is_empty())
	observations = log_rows
	storage.text = storage_text
	if record(selected_lot).is_empty():
		selected_lot = String(records[0]["lot"]) if not records.is_empty() else ""
	if record(pinned_lot).is_empty():
		pinned_lot = ""
	rebuild()

func record(lot: String) -> Dictionary:
	for r in records:
		if r["lot"] == lot:
			return r
	return {}

func set_filter(key: String) -> void:
	filter_key = key
	rebuild()

func sort_by(column: int, _button: int = MOUSE_BUTTON_LEFT) -> void:
	# Numbers read best with the largest on top, names from A.
	descending = not descending if column == sort_column else column in [1, 2, 4, 6]
	sort_column = column
	rebuild()

static func cell(r: Dictionary, column: int) -> String:
	match column:
		0: return Plain.lot(String(r["lot"]))
		1: return "%.1f g" % (1000.0*float(r.get("intact_mass_kg", 0.0))) if float(r.get("intact_mass_kg", 0.0)) > 0.0 else "none"
		2: return "%.1f g" % (1000.0*Catalog.processed_kg(r)) if Catalog.processed_kg(r) > 0.0 else "none"
		3: return Catalog.condition(r)
		4: return short_ohm(float(r["resistance_ohm"])) if r.has("resistance_ohm") else "?"
		5: return ("yes" if r["phase_melted"] else "no") if r.has("phase_melted") else "?"
		6: return "%.0f N" % float(r["fracture_at_n"]) if r.has("fracture_at_n") else "over %.0f N" % float(r["no_fracture_at_n"]) if r.has("no_fracture_at_n") else "?"
		7: return str(Catalog.missing_tests(r).size())
	return ""

static func short_ohm(x: float) -> String:
	for step in [[1.0e9, "GΩ"], [1.0e6, "MΩ"], [1.0e3, "kΩ"], [1.0, "Ω"]]:
		if x >= step[0]:
			return "%s %s" % [String.num(x/step[0], 1), step[1]]
	return "%s mΩ" % String.num(x*1000.0, 1)

## -1 stands for "not measured"; those rows go last whichever way the column sorts.
## A rock's line (rock_sum) brings its own totals.
static func sort_value(r: Dictionary, column: int) -> Variant:
	if r.get("totals", {}).has(column):
		return r["totals"][column]
	match column:
		1: return float(r.get("intact_mass_kg", 0.0))
		2: return Catalog.processed_kg(r)
		3: return ["untreated", "dried", "heat tested", "melted once", "partly used", "processed", "used up"].find(Catalog.condition(r))
		4: return float(r.get("resistance_ohm", -1.0))
		5: return int(r["phase_melted"]) if r.has("phase_melted") else -1
		6: return float(r.get("fracture_at_n", float(r["no_fracture_at_n"]) + 0.5 if r.has("no_fracture_at_n") else -1.0))
		7: return Catalog.missing_tests(r).size()
	return String(r["lot"])

func visible_records() -> Array:
	var wanted := search.text.strip_edges().to_lower()
	var out := records.filter(func(r): return Catalog.matches_filter(r, filter_key) and (wanted.is_empty() or (String(r["lot"]) + " " + Plain.lot(String(r["lot"])) + " " + String(r.get("source_body_id", "")) + " " + Catalog.condition(r) + " " + " ".join(Catalog.categories(r))).to_lower().contains(wanted)))
	out.sort_custom(comes_before)
	return out

func comes_before(a: Dictionary, b: Dictionary) -> bool:
	var x: Variant = sort_value(a, sort_column)
	var y: Variant = sort_value(b, sort_column)
	if x == y:
		return String(a["lot"]) < String(b["lot"])
	if sort_column in [4, 5, 6] and (float(x) < 0.0) != (float(y) < 0.0):
		return float(y) < 0.0
	return x > y if descending else x < y

## All pieces of a rock as one: their material together, and what the tests on any of
## them showed, since they are all the same material.
static func rock_sum(pieces: Array) -> Dictionary:
	var sum := {"lot": Identity.rock_of(String(pieces[0]["lot"]))}
	for field in ["resistance_ohm", "phase_melted", "fracture_at_n", "no_fracture_at_n"]:
		for r in pieces:
			if r.has(field):
				sum[field] = r[field]
	var whole := 0.0
	var made := 0.0
	var untouched := 0
	var open := Catalog.BASIC_TESTS.size()
	for r in pieces:
		whole += float(r.get("intact_mass_kg", 0.0))
		made += Catalog.processed_kg(r)
		untouched += int(float(r.get("intact_mass_kg", 0.0)) > 0.0)
		open = mini(open, Catalog.missing_tests(r).size())
	sum["pieces_left"] = untouched
	# Most pieces left first, then the processed rocks, then the used up ones.
	sum["totals"] = {1: whole, 2: made, 3: -untouched if untouched > 0 else 5 if made > 0.0 else 6, 7: open}
	return sum

static func rock_row(pieces: Array) -> Array:
	var sum := rock_sum(pieces)
	var rock := String(sum["lot"])
	var whole: float = sum["totals"][1]
	var made: float = sum["totals"][2]
	var untouched: int = sum["pieces_left"]
	var title := Plain.lot(rock) if rock.begins_with("awakening-lot-") else Plain.lot(String(pieces[0]["lot"])).get_slice(", ", 0)
	return [title, "%.1f g" % (1000.0*whole) if whole > 0.0 else "none", "%.1f g" % (1000.0*made) if made > 0.0 else "none",
		"%d of %d left" % [untouched, pieces.size()] if untouched > 0 else "processed" if made > 0.0 else "used up", cell(sum, 4), cell(sum, 5), cell(sum, 6), str(sum["totals"][7])]

## Inside its rock's line a piece needs only its own number.
static func piece_name(lot: String) -> String:
	var parts := Plain.lot(lot).split(", ")
	return "First piece" if lot == Identity.rock_of(lot) else parts[-1].capitalize()

func rebuild() -> void:
	var now := visible_records()
	var rocks := {}
	for r in now:
		rocks.get_or_add(Identity.rock_of(String(r["lot"])), []).append(r)
	# The lines sort by what they show, so a rock counts with all its pieces.
	var lines := rocks.values().map(func(pieces): return pieces[0] if pieces.size() == 1 else rock_sum(pieces))
	lines.sort_custom(comes_before)
	var key := var_to_str([now.map(func(r): return range(COLUMNS.size()).map(func(i): return cell(r, i))), sort_column, descending])
	if key != shown:
		shown = key
		table.clear()
		var top := table.create_item()
		for i in COLUMNS.size():
			table.set_column_title(i, COLUMNS[i] + ((" ▼" if descending else " ▲") if i == sort_column else ""))
		for line in lines:
			var rock := Identity.rock_of(String(line["lot"]))
			var pieces: Array = rocks[rock]
			var under := top
			if pieces.size() > 1:
				var kept: Array = pieces.filter(Catalog.has_stock)
				under = _row(top, String((pieces if kept.is_empty() else kept)[0]["lot"]), rock_row(pieces))
			for r in pieces:
				var words: Array = range(COLUMNS.size()).map(func(i): return cell(r, i))
				if under != top:
					words[0] = piece_name(String(r["lot"]))
				_row(under, String(r["lot"]), words)
			if under != top:
				under.collapsed = folded.get(rock, true)
	var have := records.filter(Catalog.has_stock).size()
	count_label.text = "Showing %d of %d specimens, from %d rock%s. %d still hold material%s. \"?\" means not measured." % [now.size(), records.size(), rocks.size(), "" if rocks.size() == 1 else "s", have, "; the others are history" if have < records.size() else ""]
	_mark()
	show_detail()

func _row(under: TreeItem, lot: String, words: Array) -> TreeItem:
	var item := table.create_item(under)
	item.set_metadata(0, lot)
	for i in COLUMNS.size():
		item.set_text(i, words[i])
		if words[i] in ["?", "none", "used up"]:
			item.set_custom_color(i, Look.MUTED)
	return item

func _mark() -> void:
	var top := table.get_root()
	if top == null:
		return
	table.set_block_signals(true)
	for item in top.get_children():
		# A folded rock is marked for the piece inside it.
		var inside := item.get_children().filter(func(piece): return piece.get_metadata(0) == selected_lot)
		if not inside.is_empty() and not item.collapsed:
			inside[0].select(0)
		elif not inside.is_empty() or item.get_metadata(0) == selected_lot:
			item.select(0)
	table.set_block_signals(false)

func select(lot: String) -> void:
	if lot == selected_lot:
		return
	selected_lot = lot
	report_picker.clear()
	_mark()
	show_detail()

func toggle_compare() -> void:
	pinned_lot = selected_lot if pinned_lot.is_empty() else ""
	show_detail()

func summary(r: Dictionary) -> String:
	var missing := Catalog.missing_tests(r)
	var rock := Identity.rock_of(String(r["lot"]))
	var lines: Array[String] = [Identity.describe(rock, Identity.evidence(records).get(rock, {})), "", "Condition: " + Catalog.condition(r), "Original left: " + cell(r, 1), "Made from it: " + cell(r, 2)]
	var role: Dictionary = r.get("cell_status", {})
	if not role.is_empty():
		lines.append("Battery cell: " + ("can be used in a cell" if role.get("ready", false) else String(role.get("reason", ""))))
	lines.append("Still to test: " + (", ".join(missing) if not missing.is_empty() else "nothing basic"))
	lines.append("")
	lines.append("RESULTS")
	lines.append_array(Catalog.measurement_lines(r))
	return Plain.tidy("\n".join(lines))

func show_detail() -> void:
	var r := record(selected_lot)
	var there := not r.is_empty()
	heading.text = Plain.lot(selected_lot) if there else "No specimens recovered yet"
	compare_button.disabled = not there
	compare_button.text = "Compare with another" if pinned_lot.is_empty() else "Stop comparing"
	research_button.disabled = not there or not Catalog.has_stock(r)
	report_picker.visible = there
	right_box.visible = false
	# Two reports side by side need the room; the table keeps its names in view.
	left.size_flags_stretch_ratio = 1.7 if pinned_lot.is_empty() else 0.42
	if not there:
		left_text.present("Pick up a specimen in Recovery. It gets a row here, and every test you run adds a report.")
		return
	var reports := Reports.reports_for(r, observations)
	var picked := maxi(report_picker.selected, 0)
	var names: Array[String] = ["Summary (%d test reports below)" % reports.size() if not reports.is_empty() else "Summary (no tests yet)"]
	for report in reports:
		names.append("%s, %s" % [report["title"], report["when"]])
	if report_picker.item_count != names.size() or report_picker.get_item_text(0) != names[0]:
		report_picker.clear()
		for name_text in names:
			report_picker.add_item(name_text)
		picked = mini(picked, names.size() - 1)
	report_picker.select(picked)
	var other := record(pinned_lot)
	if not other.is_empty() and pinned_lot != selected_lot:
		# The same report from both, or the two summaries.
		right_box.visible = true
		right_head.text = Plain.lot(pinned_lot)
		var twin: Array = Reports.reports_for(other, observations).filter(func(o): return picked > 0 and o["test"] == reports[picked - 1]["test"])
		right_text.present(summary(other) if picked == 0 else Reports.text(twin[-1], other) if not twin.is_empty() else "This specimen has not had this test.")
	shown_report = {} if picked == 0 else reports[picked - 1]
	picture_button.visible = not shown_report.is_empty() and TestBench.PICTURES.has(shown_report["test"])
	left_text.present(summary(r) if picked == 0 else Reports.text(reports[picked - 1], r))
