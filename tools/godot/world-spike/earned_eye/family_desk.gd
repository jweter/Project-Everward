extends CanvasLayer
## Letters from those who left (docs/FAR_FAMILY_MK1.md): who they are, what they wrote, the picture
## that came with it as far as it is here, and what they can be asked. Nobody is steered from here.
const Look := preload("res://earned_eye/interface_theme.gd")
const Words := preload("res://earned_eye/far_words.gd")
const FarPicture := preload("res://earned_eye/far_picture.gd")
const SuccessorDesign := preload("res://earned_eye/successor_design.gd")

var host: Node
var shade: ColorRect
var who_list: VBoxContainer
var letter_list: VBoxContainer
var picture: FarPicture
var under: Label
var subject: Label
var words: Label
var reply: Label
var link: Label
var next_button: Button
var through: Button
var around: Button
var closer: Button
var settle: Button
var cancel: Button
var focus_before: Control
var chosen := -1                 # the letter that is open
var who := 0                     # the one that can be asked something
var answered := ""
var since := 0.0
var stamp := ""                  # what the lists were built from

func mount(eye: Node) -> void:
	name = "FamilyDesk"
	host = eye
	layer = 40
	shade = ColorRect.new()
	shade.color = Color(0, 0, 0, 0.50)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var middle := CenterContainer.new()
	shade.add_child(middle)
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := PanelContainer.new()
	box.theme = Look.theme()
	box.add_theme_stylebox_override("panel", Look.box(Look.BASALT, 22, 16, 6, Look.LINE))
	middle.add_child(box)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	box.add_child(column)
	column.add_child(_label("LETTERS", "HeadingLabel"))
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 24)
	column.add_child(both)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 390
	left.add_theme_constant_override("separation", 6)
	both.add_child(left)
	who_list = _list(left, 230)
	left.add_child(_label("What they wrote", "MutedLabel"))
	letter_list = _list(left, 250)
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(620, 560)
	right.add_theme_constant_override("separation", 8)
	both.add_child(right)
	subject = _label("", "HeadingLabel")
	right.add_child(subject)
	picture = FarPicture.new()
	picture.custom_minimum_size = Vector2(620, 262)
	right.add_child(picture)
	under = _label("", "MutedLabel")
	right.add_child(under)
	words = _label("", "")
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(words)
	var say := HBoxContainer.new()
	say.add_theme_constant_override("separation", 8)
	right.add_child(say)
	through = _button(say, "Go through", tell.bind("through"))
	around = _button(say, "Go round", tell.bind("around"))
	closer = _button(say, "", tell.bind("closer"))
	settle = _button(say, "", tell.bind("settle"))
	reply = _label("", "")
	reply.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reply.add_theme_color_override("font_color", Look.ICE)
	right.add_child(reply)
	link = _label("", "MutedLabel")
	link.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(link)
	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", 12)
	column.add_child(last)
	next_button = _button(last, "Next letter", next_letter)
	cancel = _button(last, "Close [Esc]", close)
	hide()

func _label(text: String, kind: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = kind
	return label

func _button(under_it: Node, text: String, act: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(act)
	under_it.add_child(button)
	return button

func _list(under_it: Node, tall: float) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = tall
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	under_it.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 4)
	scroll.add_child(rows)
	return rows

func family() -> Dictionary:
	return host.sim.get_family() if host.sim.has_method("get_family") else {}

## The first that came in and was not read, or -1.
static func unread(f: Dictionary) -> int:
	for i in range(f.get("letters", []).size()):
		if f["letters"][i]["heard"] and not f["letters"][i]["read"]:
			return i
	return -1

func open() -> void:
	var f := family()
	if f.is_empty():
		return
	focus_before = get_viewport().gui_get_focus_owner()
	answered = ""
	stamp = ""
	var first := unread(f)
	var asks := int(f["asking"])
	if first < 0 and asks >= 0:        # a question that was read and not answered
		for i in range(f["letters"].size()):
			if f["letters"][i]["kind"] == "asks" and int(f["letters"][i]["who"]) == asks:
				first = i
	if first < 0:
		for i in range(f["letters"].size()):
			first = i if f["letters"][i]["heard"] else first
	show()
	read(first)
	(through if through.visible else next_button if next_button.visible else cancel).grab_focus()

func close() -> void:
	hide()
	if is_instance_valid(focus_before) and focus_before.is_visible_in_tree():
		focus_before.grab_focus()

func read(i: int) -> void:
	chosen = i
	answered = ""
	if i >= 0:
		host.sim.read_letter(i)
		who = int(family()["letters"][i]["who"])
	refresh()

func next_letter() -> void:
	read(unread(family()))
	if not next_button.visible:
		(through if through.visible else cancel).grab_focus()

func choose(child: int) -> void:
	who = child
	answered = ""
	refresh()

func tell(what: String) -> void:
	var f := family()
	answered = Words.answer(f["children"][who]["name"], host.sim.tell_child(who, what))
	refresh()
	cancel.grab_focus()

## Nothing is said about one that has written something which is not here yet: that is its news to tell.
static func line(f: Dictionary, i: int) -> String:
	var c: Dictionary = f["children"][i]
	if f["letters"].any(func(l): return int(l["who"]) == i and not l["heard"]):
		return "is sending something"
	return Words.doing(f, c)

func refresh() -> void:
	var f := family()
	if f.is_empty():
		close()
		return
	var now := "%d %d %d %s" % [chosen, who, int(f["unread"]), "|".join(range(f["children"].size()).map(func(i): return line(f, i) if f["children"][i]["known"] else ""))]
	now += str(f["letters"].filter(func(l): return l["heard"]).size())
	if now != stamp:
		stamp = now
		_lists(f)
	var l: Dictionary = f["letters"][chosen] if chosen >= 0 else {}
	picture.visible = l.get("picture", false)
	under.visible = picture.visible
	if l.is_empty():
		subject.text = "Nothing yet"
		words.text = "%s has only just left. The first word comes when it gets somewhere." % f["children"][0]["name"]
	else:
		subject.text = "%s: %s" % [f["children"][int(l["who"])]["name"], Words.subject(f, l)]
		words.text = Words.letter(f, l)
	if picture.visible:
		var near: bool = l["kind"] != "arrived"
		var warm: bool = f["children"][int(l["who"])]["better"] == "eye"
		picture.show_place(int(l["place"]), near, warm, float(l["shown"]))
		var place: Dictionary = f["places"][int(l["place"])]
		under.text = "%s, %s%s" % [Words.called(f, int(l["place"])), Words.WHAT[place["id"]], ", in warmth" if near and warm else ""]
		if float(l["shown"]) < 1.0:
			under.text += ".  %.0f%% of the picture is here" % floorf(100.0*float(l["shown"]))
	var c: Dictionary = f["children"][who]
	var quiet: bool = not f["letters"].any(func(q): return int(q["who"]) == who and not q["heard"])
	var asking: bool = int(f["asking"]) == who and c["leg"] == "ask"
	through.visible = asking
	around.visible = asking
	var here: Dictionary = f["places"][int(c["at"])] if int(c["at"]) >= 0 else {}
	var idle: bool = quiet and not here.is_empty() and c["leg"] in ["look", "fuel", "send", "rest"]
	closer.visible = idle and not here["deep"]
	closer.text = "Ask %s to look closer" % c["name"]
	settle.visible = idle and not c["dock"] and here.get("ground", false)
	settle.text = "Ask %s to stay and build a dock" % c["name"]
	reply.text = answered
	reply.visible = answered != ""
	link.text = _link(f)
	var left: int = f["letters"].filter(func(q): return q["heard"] and not q["read"]).size()
	next_button.visible = left > 0
	next_button.text = "Next letter" if left < 2 else "Next letter (%d)" % left

## How well they can be heard.
static func _link(f: Dictionary) -> String:
	var far := -1
	for p in range(f["places"].size()):
		if f["places"][p]["told"]:
			far = p
	var out := "Your dock hears them with a dish." if f["ear"] else "Your dock hears them with a bare wire. Words take their time, and pictures take longer."
	if far >= 0:
		var place: Dictionary = f["places"][far]
		out += "  %s is %s km away: %.2f s for light, and %s bits a second." % [Words.called(f, far), _thousands(float(place["far_km"])), float(place["light_s"]), ("%.0f" if float(place["rate_bps"]) >= 10.0 else "%.1f" if float(place["rate_bps"]) >= 1.0 else "%.2f") % float(place["rate_bps"])]
	if int(f["parcels"]) > 0:
		out += "  Parcels so far: %d, with %.0f kg of gas, %.0f kg of iron and %.0f kg of heavy metal." % [int(f["parcels"]), float(f["got_gas_kg"]), float(f["got_iron_kg"]), float(f["got_heavy_kg"])]
	return out

static func _thousands(x: float) -> String:
	var n := int(x)
	return "%d" % n if n < 1000 else "%d %03d" % [n/1000, n % 1000]

func _clear(list: Node) -> void:
	for old in list.get_children():
		list.remove_child(old)
		old.queue_free()

func _lists(f: Dictionary) -> void:
	_clear(who_list)
	_clear(letter_list)
	_who(f, -1, 0)
	for i in range(f["letters"].size() - 1, -1, -1):
		var l: Dictionary = f["letters"][i]
		if not l["heard"]:
			continue
		var row := _button(letter_list, "%s: %s" % [f["children"][int(l["who"])]["name"], Words.subject(f, l)], read.bind(i))
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.toggle_mode = true
		row.set_pressed_no_signal(i == chosen)
		if not l["read"]:
			row.add_theme_color_override("font_color", Look.AMBER)

## Whoever was made by one stands under it.
func _who(f: Dictionary, parent: int, deep: int) -> void:
	for i in range(f["children"].size()):
		var c: Dictionary = f["children"][i]
		if int(c["parent"]) != parent or not c["known"]:
			continue
		var inset := MarginContainer.new()
		inset.add_theme_constant_override("margin_left", 18*deep)
		who_list.add_child(inset)
		var row := _button(inset, "%s, %s\n%s\n%s" % [c["name"], Words.BETTER[c["better"]], SuccessorDesign.version_line(c["design"], int(c["version"])), line(f, i)], choose.bind(i))
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.toggle_mode = true
		row.set_pressed_no_signal(i == who)
		row.tooltip_text = Words.TASK[c["task"]]
		_who(f, i, deep + 1)

func _process(delta: float) -> void:
	since += delta
	if visible and since > 0.4:
		since = 0.0
		refresh()

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
