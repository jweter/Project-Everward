extends VBoxContainer
## The Engineering list: every project by its full name, grouped by what it is for,
## with its status on a badge. Reads plans; never changes the simulation.
const Look = preload("res://earned_eye/interface_theme.gd")
const Plan = preload("res://earned_eye/engineering_plan.gd")
const Plain = preload("res://earned_eye/plain_words.gd")

signal inspected(id: String)

const CRITICAL := "Critical"
const AVAILABLE := "Available"
const RUNNING := "In progress"
const RESEARCH := "Research required"
const SETUP := "Setup required"
const RESOURCES := "Missing resources"
const INSTRUMENT := "Instrument required"
const FUTURE := "Future development"
const DONE := "Completed"
## In the order "Ready first" lists them.
const STATUSES := {
	CRITICAL: {"color": Color("ff6b6b"), "means": "An immediate survival problem."},
	AVAILABLE: {"color": Color("5fd9e8"), "means": "You can do its next step now."},
	RUNNING: {"color": Color("6fa8ff"), "means": "Its next step is running."},
	SETUP: {"color": Color("ffe066"), "means": "Equipment or a specimen needs preparing first."},
	RESEARCH: {"color": Color("f0a94a"), "means": "Needs an answer from Research first."},
	RESOURCES: {"color": Color("ff8f4d"), "means": "Needs more material or energy."},
	INSTRUMENT: {"color": Color("bd93f9"), "means": "Needs an instrument you have not built yet."},
	FUTURE: {"color": Color("8d9a9a"), "means": "Not in this build yet."},
	DONE: {"color": Color("6bcf7f"), "means": "Built and working."},
}
const GROUPS := ["Critical survival", "Sensors", "Power generation", "Energy storage", "Repairs and maintenance", "Mobility",
	"Material characterization", "Scientific instruments", "Material processing", "Manufacturing",
	"Future engineering opportunities", "Completed projects"]
## Folded until the player opens them: nothing waits for what is in them.
const QUIET := ["Material characterization", "Scientific instruments", "Material processing", "Manufacturing", "Future engineering opportunities", "Completed projects"]
## Nothing on the way to launch waits for these.
const OPTIONAL := ["Material characterization", "Scientific instruments", "Material processing", "Manufacturing"]
const HOME := {"endurance": "Critical survival", "solar": "Power generation", "battery": "Energy storage",
	"arm": "Repairs and maintenance", "propulsion": "Mobility", "optics": "Sensors", "acoustics": "Scientific instruments",
	"instrument:metrology": "Scientific instruments", "instrument:xrf": "Scientific instruments",
	"instrument:fragments": "Material processing", "instrument:burn": "Scientific instruments", "instrument:higher_load": "Scientific instruments"}
const CHARACTERIZE := ["inspect", "electrical", "thermal", "melt", "crush", "higher_load", "scan_xrf", "fine_electrical", "fine_thermal", "coarse_electrical", "coarse_thermal", "fine_coupon_electrical", "coarse_coupon_electrical"]
const PROCESS := ["fragments", "cast_blank", "refine", "compact_fine", "compact_coarse"]
## The first keeps the groups. Every other order is one plain list: groups stay in their
## own order, so a sort inside them would hardly show.
const BY_TYPE := "Grouped by type"
const BY_IMPORTANCE := "Most important first"
const BY_READY := "Ready first"
const BY_STEPS_LEFT := "Fewest steps left"
const BY_SHARE_DONE := "Closest to finished"
const BY_NAME := "Name"
const SORTS := [BY_TYPE, BY_IMPORTANCE, BY_READY, BY_STEPS_LEFT, BY_SHARE_DONE, BY_NAME]
const SETUP_WORDS := ["seat", "release", "unfold", "stow", "deploy", "zero load", "zero-load", "optics", "powered", "circuit", "cpu", "cool", "port tool", "daylight", "too dark", "restart", "secured"]
const RESOURCE_WORDS := ["kj", " j ", "energy", "reserve", "charge", " kg", "stock", "recover", "collect", "not enough"]

## Other words a player may look for a project by.
const ALSO_CALLED := {"optics": "optical optics eye camera lens colour color filter scan mirror sharper picture"}

var search: LineEdit
var filter: OptionButton
var sorting: OptionButton
var summary: Label
var list: VBoxContainer
var rows: Array[Dictionary] = []
var selected_id := ""
var active_id := ""
## The player's own folding, by group.
var folded := {}
var shown := ""
var buttons := {}

func _init() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(260, 0)
	search = LineEdit.new()
	search.placeholder_text = "Search projects and specimens"
	search.clear_button_enabled = true
	search.text_changed.connect(func(_text): rebuild())
	add_child(search)
	var choices := HBoxContainer.new()
	add_child(choices)
	filter = OptionButton.new()
	filter.add_item("All statuses")
	for status in STATUSES:
		filter.add_item(status)
		filter.set_item_tooltip(filter.item_count - 1, STATUSES[status]["means"])
	sorting = OptionButton.new()
	for sort in SORTS:
		sorting.add_item(sort)
	for picker in [filter, sorting]:
		picker.fit_to_longest_item = false
		picker.clip_text = true
		picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		picker.item_selected.connect(func(_index): rebuild())
		choices.add_child(picker)
	summary = Label.new()
	summary.theme_type_variation = "MutedLabel"
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.mouse_filter = Control.MOUSE_FILTER_STOP   # a label shows no tooltip without it
	add_child(summary)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(list)

static func mentions(text: String, words: Array) -> bool:
	return words.any(func(word): return text.contains(word))

## What stands between the player and the project's next step.
static func status_of(item: Dictionary, plan: Dictionary, running_lot: String = "") -> String:
	var state := String(item.get("state", ""))
	var next: Dictionary = plan.get("next", {})
	if state == "CRITICAL":
		return CRITICAL
	if not item.get("unfinished", false) and state in ["OPERATING", "PROTOTYPE INSTALLED", "GROUND PROTOTYPE INSTALLED", "EVIDENCE RECORDED", "PROTOTYPE REFERENCE CHECKED"]:
		return DONE
	var lot := String(next.get("lot", item.get("lot", "")))
	if not running_lot.is_empty() and lot == running_lot:
		return RUNNING
	if state in ["EXPERIMENT AVAILABLE", "POWER TEST AVAILABLE", "POWER DEFICIT"]:
		return AVAILABLE
	if state == "INSTRUMENT REQUIRED":
		return INSTRUMENT
	if next.is_empty() and item.get("unfinished", false):
		return SETUP
	if next.is_empty():
		# Every step that can be done is done; the rest is not in the game.
		return FUTURE if plan.get("steps", []).any(func(row): return row["state"] == Plan.FUTURE) else RESEARCH
	if next.get("state") in [Plan.NEXT, Plan.READY]:
		return AVAILABLE
	var why := (String(next.get("note", "")) + " " + String(item.get("requirements", "")).get_slice("Native gate: ", 1) if item.get("requirements", "").contains("Native gate: ") else String(next.get("note", ""))).to_lower()
	if mentions(why, SETUP_WORDS):
		return SETUP
	return RESOURCES if mentions(why, RESOURCE_WORDS) else RESEARCH

static func group_of(item: Dictionary, status: String) -> String:
	if status == DONE:
		return "Completed projects"
	if status == FUTURE:
		return "Future engineering opportunities"
	if HOME.has(item["id"]):
		return HOME[item["id"]]
	var question := String(item.get("question_id", ""))
	if question in CHARACTERIZE:
		return "Material characterization"
	return "Material processing" if question in PROCESS else "Manufacturing"

## "Investigate phase transition [awakening-lot-10]" is one method and one specimen.
static func method_of(item: Dictionary) -> String:
	var lot := String(item.get("lot", ""))
	return String(item["title"]).replace(" [" + lot + "]", "").replace(" — " + lot, "") if not HOME.has(item["id"]) and not lot.is_empty() else ""

## The same step on the same specimen can stand next in several plans.
static func step_key(plan: Dictionary) -> String:
	var next: Dictionary = plan.get("next", {})
	return "" if next.is_empty() else "%s|%s|%s" % [next.get("title", ""), next.get("lot", ""), next.get("question_id", "")]

## The step that can be done now and moves the most projects forward, or {}.
func best_step() -> Dictionary:
	var helped := {}
	for row in rows:
		if row["status"] == AVAILABLE and row["step"] != "":
			helped.get_or_add(row["step"], []).append(row)
	var best: Array = []
	for key in helped:
		if helped[key].size() > maxi(1, best.size()):
			best = helped[key]
	return {} if best.is_empty() else {"title": best[0]["next"], "lot": best[0]["next_lot"], "projects": best.map(func(row): return row["title"])}

## `running_lot` is the specimen an experiment is running on, if any.
func present(entries: Array, snapshot: Dictionary, chosen: String, inspected_now: String, running_lot: String = "") -> void:
	rows.clear()
	for i in entries.size():
		var item: Dictionary = entries[i]
		var plan: Dictionary = Plan.for_item(item, snapshot)
		var status := status_of(item, plan, running_lot)
		rows.append({"id": item["id"], "title": item["title"], "lot": item.get("lot", ""), "method": method_of(item), "status": status,
			"group": group_of(item, status), "score": item["score"], "step": step_key(plan), "next": plan.get("next", {}).get("title", ""), "next_lot": plan.get("next", {}).get("lot", ""), "done": plan.get("done", 0), "total": plan.get("total", 0), "stops": stops_of(plan, item), "order": i})
	active_id = chosen
	selected_id = inspected_now
	rebuild()

const PlanStages = preload("res://earned_eye/plan_stages.gd")
## [done, all] of the few steps the plan beside the list shows.
static func stops_of(plan: Dictionary, item: Dictionary) -> Array:
	if plan.get("steps", []).is_empty():
		return [0, 0]
	var stages := PlanStages.of(plan, item)
	return [stages.filter(func(one): return one["state"] == Plan.DONE).size(), stages.size()]

func visible_rows() -> Array:
	var wanted := search.text.strip_edges().to_lower()
	var only := "" if filter.selected <= 0 else filter.get_item_text(filter.selected)
	var out := rows.filter(func(row): return (only.is_empty() or row["status"] == only) and (wanted.is_empty() or (row["title"] + " " + row["group"] + " " + row["status"] + " " + Plain.lot(row["lot"]) + " " + ALSO_CALLED.get(row["id"], "")).to_lower().contains(wanted)))
	var ready := STATUSES.keys()
	var left := func(row): return row["total"] - row["done"]
	var share := func(row): return float(row["done"])/maxf(1.0, row["total"])
	var order := order_name()
	# Finished work, work for later and plans without steps have no place among the rest.
	var last := func(row):
		if order in [BY_TYPE, BY_NAME]:
			return 0
		if row["status"] in [FUTURE, DONE]:
			return 2 if row["status"] == FUTURE else 3
		return 1 if order in [BY_STEPS_LEFT, BY_SHARE_DONE] and row["total"] == 0 else 0
	out.sort_custom(func(a, b):
		var x: Variant = last.call(a)
		var y: Variant = last.call(b)
		if x != y:
			return x < y
		match order:
			BY_READY:
				x = ready.find(a["status"])
				y = ready.find(b["status"])
			BY_STEPS_LEFT:
				x = left.call(a)
				y = left.call(b)
			BY_SHARE_DONE:
				x = -share.call(a)
				y = -share.call(b)
			BY_NAME:
				x = String(a["title"]).to_lower()
				y = String(b["title"]).to_lower()
		return x < y if x != y else a["order"] < b["order"])
	return out

func order_name() -> String:
	return SORTS[maxi(0, sorting.selected)]

func count(status: String) -> int:
	return rows.filter(func(row): return row["status"] == status).size()

func rebuild() -> void:
	var now := visible_rows()
	var open := rows.filter(func(row): return row["status"] not in [DONE, FUTURE])
	var side := open.filter(func(row): return row["group"] in OPTIONAL).size()
	summary.text = "%d main project%s. %d more are optional research: do them when you are curious." % [open.size() - side, "" if open.size() - side == 1 else "s", side]
	if now.size() < rows.size():
		summary.text += " Showing %d of %d." % [now.size(), rows.size()]
	var best := best_step()
	if not best.is_empty():
		summary.text += "\nHelps the most, %d projects at once: %s%s." % [best["projects"].size(), String(best["title"]).trim_suffix("."), " (%s)" % Plain.lot(best["lot"]) if best["lot"] != "" else ""]
		summary.tooltip_text = "It is the next step for: " + ", ".join(best["projects"])
	else:
		summary.tooltip_text = ""
	# Built again only when something in it changed, so scrolling and focus survive a refresh.
	var key := var_to_str([now, active_id, search.text, order_name()])
	if key != shown:
		shown = key
		var focus_id := ""
		for id in buttons:
			if buttons[id].has_focus():
				focus_id = id
		for child in list.get_children():
			list.remove_child(child)
			child.queue_free()
		buttons.clear()
		if order_name() != BY_TYPE:
			for row in now:
				list.add_child(_row(row, full_name(row) + progress(row)))
		for group in GROUPS if order_name() == BY_TYPE else []:
			var members := now.filter(func(row): return row["group"] == group)
			if not members.is_empty():
				list.add_child(_group(group, members))
		if buttons.has(focus_id):
			buttons[focus_id].grab_focus()
	mark(selected_id)

func mark(id: String) -> void:
	selected_id = id
	for key in buttons:
		buttons[key].set_pressed_no_signal(key == id)

func _group(group: String, members: Array) -> Control:
	var box := FoldableContainer.new()
	var ready := members.filter(func(row): return row["status"] in [AVAILABLE, CRITICAL]).size()
	box.title = "%s%s  (%d%s)" % ["Optional: " if group in OPTIONAL else "", group, members.size(), ", %d ready" % ready if ready > 0 else ""]
	# A search opens what it finds, and the player's own goal is never hidden.
	box.folded = folded.get(group, group in QUIET and not members.any(func(row): return row["id"] in [active_id, selected_id])) and search.text.strip_edges().is_empty() and filter.selected <= 0
	box.folding_changed.connect(func(is_folded): folded[group] = is_folded)
	# The name of a group is a quiet line over its cards, not another plate.
	for look in ["title_panel", "title_hover_panel", "title_collapsed_panel", "title_collapsed_hover_panel"]:
		box.add_theme_stylebox_override(look, Look.box(Color(Look.RAISED, 0.35 if look.contains("hover") else 0.0), 2, 3, 6))
	box.add_theme_stylebox_override("panel", Look.box(Color.TRANSPARENT, 0, 1, 0))
	box.add_theme_font_size_override("font_size", 14)
	box.add_theme_color_override("font_color", Look.MUTED)
	box.add_theme_color_override("collapsed_font_color", Look.MUTED)
	var inside := VBoxContainer.new()
	inside.add_theme_constant_override("separation", 4)
	box.add_child(inside)
	var methods := {}
	for row in members:
		methods.get_or_add(row["method"], []).append(row)
	for method in methods:
		var shared: bool = method != "" and methods[method].size() > 1
		if shared:
			var head := Label.new()
			head.text = "%s: %d specimens" % [method, methods[method].size()]
			head.theme_type_variation = "MutedLabel"
			head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			inside.add_child(head)
		for row in methods[method]:
			inside.add_child(_row(row, Plain.lot(row["lot"]) if shared else full_name(row)))
	return box

static func full_name(row: Dictionary) -> String:
	return "%s: %s" % [row["method"], Plain.lot(row["lot"])] if row["method"] != "" else row["title"]

## The number the list is ordered by, when it is ordered by steps.
func progress(row: Dictionary) -> String:
	if row["total"] == 0 or row["status"] == DONE or not order_name() in [BY_STEPS_LEFT, BY_SHARE_DONE]:
		return ""
	var left: int = row["total"] - row["done"]
	return "  (%d step%s left)" % [left, "" if left == 1 else "s"] if order_name() == BY_STEPS_LEFT else "  (%d of %d steps done)" % [row["done"], row["total"]]

func _row(row: Dictionary, text: String) -> Control:
	var line := HBoxContainer.new()
	var button := Button.new()
	button.theme_type_variation = "RowButton"
	button.icon = Icons.get_icon(sign_of(row), 22, STATUSES[row["status"]]["color"])
	button.toggle_mode = true
	button.text = text + ("  (your active project)" if row["id"] == active_id else "")
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(func():
		mark(row["id"])
		inspected.emit(row["id"]))
	line.add_child(button)
	var ends := HBoxContainer.new()
	ends.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ends.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	ends.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ends.offset_right = -10
	button.add_child(ends)
	ends.add_child(badge(row["status"]))
	ends.add_child(_ring(row))
	# The words end where the badge begins.
	ends.minimum_size_changed.connect(func():
		var plate := Look.box(Color(Look.RAISED, 0.35), 12, 9, 8)
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			plate = Look.box(Look.RAISED if state != "normal" else Color(Look.RAISED, 0.35), 12, 9, 8, Look.AMBER if state.contains("pressed") else Color.TRANSPARENT)
			plate.content_margin_right = ends.get_combined_minimum_size().x + 18.0
			button.add_theme_stylebox_override(state, plate))
	buttons[row["id"]] = button
	return line

const Icons = preload("res://earned_eye/icons.gd")
const SIGNS := {"endurance": "battery", "solar": "solar", "battery": "cell", "arm": "arm", "propulsion": "wheel", "optics": "lens", "acoustics": "sound_test", "drill-bit": "drill", "instrument:metrology": "weigh", "instrument:xrf": "xray", "instrument:fragments": "grind", "instrument:burn": "melt", "instrument:higher_load": "weight"}
static func sign_of(row: Dictionary) -> String:
	return SIGNS.get(row["id"], {"Mobility": "wheel", "Sensors": "lens", "Power generation": "solar", "Energy storage": "battery", "Material characterization": "Research", "Scientific instruments": "xray", "Material processing": "refine"}.get(row["group"], "parts"))

## How much of the plan is done, as a ring with the steps left inside it.
static func _ring(row: Dictionary) -> Control:
	var stops: Array = row.get("stops", [row["done"], row["total"]])
	var ring := Control.new()
	ring.custom_minimum_size = Vector2(28, 28)
	ring.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.draw.connect(func():
		var at := Vector2(14, 14)
		if row["status"] == DONE:
			ring.draw_texture_rect(Icons.get_icon("done", 22, Look.GREEN), Rect2(3, 3, 22, 22), false)
			return
		if stops[1] == 0:
			return
		ring.draw_arc(at, 11.5, 0.0, TAU, 40, Look.LINE, 3.0, true)
		ring.draw_arc(at, 11.5, -PI*0.5, -PI*0.5 + TAU*float(stops[0])/float(stops[1]), 40, Look.GREEN, 3.0, true)
		var font := Look.lettering(0.4)
		var words := str(stops[1] - stops[0])
		ring.draw_string(font, at + Vector2(-font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x*0.5, 5), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Look.INK))
	return ring

static func badge(status: String) -> Control:
	var ink: Color = STATUSES[status]["color"]
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", Look.box(Color(ink, 0.14), 7, 1, 8, Color(ink, 0.7)))
	plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plate.tooltip_text = STATUSES[status]["means"]
	var label := Label.new()
	label.text = status
	label.add_theme_font_size_override("font_size", Look.SMALL)
	label.add_theme_color_override("font_color", ink)
	plate.add_child(label)
	return plate
