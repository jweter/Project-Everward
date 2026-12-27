extends VBoxContainer
## The Fix_It screen: program version, ranked advice, and what it has seen.
## Buttons only navigate or set advice aside; none of them runs a job.
const Look = preload("res://earned_eye/interface_theme.gd")
const Program = preload("res://earned_eye/fix_it_program.gd")
const NoteView = preload("res://earned_eye/note_view.gd")
const PrettyList = preload("res://earned_eye/pretty_list.gd")
var terminal: Node
var program: RefCounted=Program.new()
var state: Dictionary={}
var findings: Array[Dictionary]=[]
## Advice the player set aside, by id. This session only.
var deferred: Dictionary={}
var inspected: String=""
var version_label: Label
var picker: ItemList
var detail: Label
var go_button: Button
var defer_button: Button
var watch_label: Label
var history_label: Label

func text_label(parent: Node) -> Label:
	var out:=Label.new()
	out.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	out.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(out)
	return out

func mount(t: Node) -> void:
	terminal=t
	version_label=text_label(self)
	version_label.add_theme_color_override("font_color",Look.ICE)
	NoteView.new().follow(version_label)
	var split:=HBoxContainer.new()
	add_child(split)
	picker=ItemList.new()
	picker.custom_minimum_size=Vector2(330,220)
	picker.size_flags_vertical=Control.SIZE_EXPAND_FILL
	picker.item_selected.connect(inspect)
	split.add_child(picker)
	split.add_theme_constant_override("separation",20)
	PrettyList.new().dress(picker,func(_i): return "")
	var right:=VBoxContainer.new()
	right.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	split.add_child(right)
	detail=text_label(right)
	NoteView.new().follow(detail)
	var row:=HFlowContainer.new()
	right.add_child(row)
	go_button=Button.new()
	go_button.theme_type_variation="PrimaryButton"
	go_button.pressed.connect(go)
	row.add_child(go_button)
	defer_button=Button.new()
	defer_button.pressed.connect(toggle_deferred)
	row.add_child(defer_button)
	watch_label=text_label(self)
	NoteView.new().follow(watch_label)
	history_label=text_label(self)
	history_label.add_theme_color_override("font_color",Look.MUTED)
	NoteView.new().follow(history_label)

func clear_session() -> void:
	program.clear()
	deferred.clear()
	inspected=""

func top() -> Dictionary:
	var rows:=Program.evaluate(program.facts(terminal),deferred)
	return rows[0] if not rows.is_empty() and not rows[0]["deferred"] else {}

## Work Fix_It would do now that has its own Recovery button, best first.
func builds() -> Array[Dictionary]:
	return Program.evaluate(program.facts(terminal),deferred).filter(func(item): return item["module"]=="Recovery" and not String(item["control"]).is_empty() and item["severity"] in [Program.LIMITING,Program.NEXT] and not item["deferred"] and not item.get("advice_only",false))

## Fabricator upgrades still to make, always in the same order, so that the card
## finishes one before it starts the next.
func upgrades() -> Array[Dictionary]:
	var out:=Program.evaluate(program.facts(terminal),deferred).filter(func(item): return String(item["id"]).begins_with("upgrade:") and not String(item["control"]).is_empty() and not item["deferred"])
	var order: Array=Program.RECIPES.keys()
	out.sort_custom(func(a,b): return order.find(String(a["id"]).trim_prefix("upgrade:"))<order.find(String(b["id"]).trim_prefix("upgrade:")))
	return out

func refresh() -> void:
	state=program.facts(terminal)
	findings=Program.evaluate(state,deferred)
	version_label.text=Program.version_text(state)
	picker.clear()
	var at: int=0
	for i in findings.size():
		var item:=findings[i]
		var waiting: bool=not String(item["blocker"]).is_empty()
		picker.add_item("[%s] %s"%["DEFERRED" if item["deferred"] else item["severity"],item["title"]]+(" (waiting)" if waiting else ""))
		picker.set_item_tooltip(i,item["title"])
		picker.set_item_custom_fg_color(i,Look.MUTED.darkened(0.2) if item["deferred"] else Color(Program.COLORS[item["severity"]]))
		if item["id"]==inspected:
			at=i
	watch_label.text=Program.watch_text(state)
	history_label.text=Program.history_text(state)
	if findings.is_empty():
		detail.text="Nothing needs fixing that Fix_It can see."
		go_button.hide()
		defer_button.hide()
		return
	picker.select(at)
	show_item(findings[at])

func inspect(index: int) -> void:
	if index>=0 and index<findings.size():
		inspected=findings[index]["id"]
		show_item(findings[index])

func show_item(item: Dictionary) -> void:
	detail.text=Program.detail_text(item)
	go_button.show()
	go_button.text="Restore the feed" if item["module"]=="eye" else "Show me where: "+("Research" if item["module"]=="goal_research" else String(item["module"]))
	defer_button.visible=item["severity"]!=Program.CRITICAL
	defer_button.text="Bring back" if item["deferred"] else "Not now"

func current() -> Dictionary:
	var picked:=picker.get_selected_items()
	return findings[picked[0]] if not picked.is_empty() and picked[0]<findings.size() else {}

func toggle_deferred() -> void:
	var item:=current()
	if item.is_empty():
		return
	if deferred.has(item["id"]):
		deferred.erase(item["id"])
	else:
		deferred[item["id"]]=true
	inspected=""
	refresh()

func go() -> void:
	var item:=current()
	if not item.is_empty():
		terminal.open_fix_it_advice(item)
