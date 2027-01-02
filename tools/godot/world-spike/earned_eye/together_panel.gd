extends VBoxContainer
## Together (docs/TEACH_AND_SEND_MK1.md): find the other player on the same Wi-Fi, see how
## their probe is doing, teach them what you have built, and send them material.
const Look = preload("res://earned_eye/interface_theme.gd")
const Icons = preload("res://earned_eye/icons.gd")
const Link = preload("res://earned_eye/play_link.gd")
const PICTURE := Vector2(320, 180)

var host: Node
var link: Node
var note: Label
var pages := {}                 # state -> the part of the screen it shows
var name_edit: LineEdit
var start_button: Button
var found_rows: VBoxContainer
var found_shown := []
var searching: Label
var address_edit: LineEdit
var address_button: Button
var own_address: Label
var waiting: Label
var asking: Label
var let_in_button: Button
var not_now_button: Button
var stop_button: Button
var picture: TextureRect
var picture_words: Label
var their_name: Label
var their_doing: Label
var their_battery: ProgressBar
var their_facts: Label
var together_words: Label
var lesson_words: Label
var lesson_rows: GridContainer
var lesson_buttons := {}        # recipe -> its button
var cargo: OptionButton
var cargo_keys := []
var amount: SpinBox
var most_button: Button
var send_button: Button
var send_words: Label
var parcels: VBoxContainer
var parcels_shown := []
var history: Label

func mount(eye: Node) -> void:
	host = eye
	link = eye.play_link
	add_theme_constant_override("separation", 12)
	var heading := Label.new()
	heading.theme_type_variation = "HeadingLabel"
	heading.text = "Together"
	add_child(heading)
	note = words(self, Look.AMBER)
	_door()
	_search()
	_waiting()
	_asked()
	_linked()
	parcels = VBoxContainer.new()
	add_child(parcels)
	history = words(self, Look.MUTED)
	stop_button = Button.new()
	stop_button.text = "Stop playing together"
	stop_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	stop_button.pressed.connect(func(): link.close_door())
	add_child(stop_button)
	link.changed.connect(func(): if is_visible_in_tree(): refresh())
	link.pictured.connect(func(): picture.texture = link.their_picture)
	refresh()

func words(parent: Node, ink := Look.INK, size_px := Look.BODY) -> Label:
	var label := Look.text("", size_px, ink)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

func page(states: Array) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	pages[box] = states
	return box

func row(parent: Node) -> HBoxContainer:
	var out := HBoxContainer.new()
	out.add_theme_constant_override("separation", 10)
	parent.add_child(out)
	return out

func button(parent: Node, text: String, act: Callable, main := false) -> Button:
	var out := Button.new()
	out.text = text
	if main:
		out.theme_type_variation = "PrimaryButton"
	out.pressed.connect(act)
	parent.add_child(out)
	return out

func _door() -> void:
	var box := page(["off"])
	words(box).text = "Two computers on the same Wi-Fi, a probe each. You both keep your own world and your own saves. Teach each other what you have built, so that nobody has to do the same tests twice, and send each other rock and metal. Where you meet, you work faster and can lend each other a hand."
	var line := row(box)
	line.add_child(Look.text("Your name:"))
	name_edit = LineEdit.new()
	name_edit.max_length = Link.NAME_MAX
	name_edit.custom_minimum_size.x = 260
	name_edit.text = link.my_name
	name_edit.text_submitted.connect(func(_t): start())
	line.add_child(name_edit)
	start_button = button(line, "Play together", start, true)
	words(box, Look.MUTED).text = "The first time, Windows may ask whether the game may use the network. Choose Allow, for private networks."

func start() -> void:
	link.open_door(name_edit.text)
	refresh()

func _search() -> void:
	var box := page(["open"])
	searching = words(box)
	found_rows = VBoxContainer.new()
	found_rows.add_theme_constant_override("separation", 8)
	box.add_child(found_rows)
	own_address = words(box, Look.MUTED)
	var line := row(box)
	line.add_child(Look.text("Address of the other computer:", Look.BODY, Look.MUTED))
	address_edit = LineEdit.new()
	address_edit.placeholder_text = "192.168.1.20"
	address_edit.max_length = 32
	address_edit.custom_minimum_size.x = 220
	address_edit.text_submitted.connect(func(_t): link.call_address(address_edit.text))
	line.add_child(address_edit)
	address_button = button(line, "Call", func(): link.call_address(address_edit.text))

func _waiting() -> void:
	waiting = words(page(["calling", "lost"]))

func _asked() -> void:
	var box := page(["asked"])
	asking = words(box, Look.INK, Look.HEADING)
	var line := row(box)
	let_in_button = button(line, "Let them in", func(): link.let_in(true), true)
	not_now_button = button(line, "Not now", func(): link.let_in(false))

func _linked() -> void:
	var box := page(["linked"])
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Look.plate())
	box.add_child(card)
	var both := row(card)
	both.add_theme_constant_override("separation", 20)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Look.box(Look.BASALT, 0, 0, 6))
	frame.custom_minimum_size = PICTURE
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	both.add_child(frame)
	picture_words = Look.text("No picture from their eye yet", Look.SMALL, Look.MUTED)
	picture_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	picture_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	frame.add_child(picture_words)
	picture = TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	frame.add_child(picture)
	var facts := VBoxContainer.new()
	facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	facts.add_theme_constant_override("separation", 8)
	both.add_child(facts)
	their_name = words(facts, Look.INK, Look.TITLE)
	their_doing = words(facts, Look.ICE)
	their_battery = ProgressBar.new()
	their_battery.show_percentage = false
	their_battery.custom_minimum_size.y = 8
	facts.add_child(their_battery)
	their_facts = words(facts, Look.MUTED)

	together_words = words(box, Look.GREEN)

	box.add_child(title("Teach"))
	lesson_words = words(box, Look.MUTED)
	lesson_rows = GridContainer.new()
	lesson_rows.columns = 2
	lesson_rows.add_theme_constant_override("h_separation", 36)
	lesson_rows.add_theme_constant_override("v_separation", 6)
	box.add_child(lesson_rows)

	box.add_child(title("Send"))
	var line := row(box)
	cargo = OptionButton.new()
	cargo.custom_minimum_size.x = 300
	cargo.item_selected.connect(func(_i): fit_amount())
	line.add_child(cargo)
	amount = SpinBox.new()
	amount.min_value = 0.1
	amount.step = 0.1
	amount.suffix = "kg"
	amount.max_value = 200.0
	amount.value = 2.0
	amount.custom_minimum_size.x = 130
	line.add_child(amount)
	most_button = button(line, "All of it", func(): amount.value = amount.max_value)
	send_button = button(line, "Send", send, true)
	send_words = words(box, Look.MUTED)

func title(text: String) -> Label:
	var out := Label.new()
	out.theme_type_variation = "HeadingLabel"
	out.text = text
	return out

func chosen() -> String:
	return cargo_keys[cargo.selected] if cargo.selected >= 0 and cargo.selected < cargo_keys.size() else ""

func fit_amount() -> void:
	var have := float(host.sim.get_parcel_stock().get(chosen(), 0.0)) if link.playing() else 0.0
	amount.suffix = "kJ" if chosen() == Link.CHARGE else "kg"
	if have > 0.0:
		amount.max_value = maxf(0.1, floorf(have * 10.0 + 1e-6) / 10.0)

func send() -> void:
	var why: String = link.send(chosen(), amount.value)
	refresh()
	if not why.is_empty():
		send_words.text = why + "."

func refresh() -> void:
	if link == null or history == null:
		return
	for box in pages:
		box.visible = link.state in pages[box]
	note.text = link.note
	note.visible = not link.note.is_empty()
	stop_button.visible = not link.state in ["off", "asked"]
	stop_button.text = "Stop playing together" if link.state in ["linked", "lost"] else "Stop looking" if link.state == "open" else "Cancel"
	history.text = "\n".join(link.log)
	history.visible = not link.log.is_empty()
	match link.state:
		"open": refresh_search()
		"calling": waiting.text = "Waiting for the other player to let you in. They see your name on their screen, under Together."
		"lost": waiting.text = "The line to %s dropped. It is picked up again by itself as soon as both games are there. Nothing is lost." % link.other_name()
		"asked": asking.text = "%s wants to play together." % link.other_name()
		"linked": refresh_linked()
	refresh_parcels()

func refresh_search() -> void:
	searching.text = "Looking for the other player. They press Play together too, on the same Wi-Fi." if link.found.is_empty() else "One of you picks the other:"
	var now: Array = link.found.keys().map(func(r): return [r, link.found[r]["name"]])
	if now != found_shown:
		found_shown = now
		for child in found_rows.get_children():
			child.queue_free()
		for f in now:
			var b := button(found_rows, "Play with %s" % f[1], func(): link.call_found(f[0]), true)
			b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var homes: Array = Link.home_addresses()
	own_address.text = "Nobody in the list after a few seconds? Type the address of the other computer here. %s" % ("This computer is on no home network now." if homes.is_empty() else "This one is %s." % " or ".join(homes.map(func(a): return a if link.port == Link.TALK_PORT else "%s:%d" % [a, link.port])))

func refresh_linked() -> void:
	var t: Dictionary = link.theirs
	picture.texture = link.their_picture
	picture_words.visible = link.their_picture == null
	their_name.text = link.other_name()
	var there: bool = t.get("playing", false)
	their_doing.text = "Connecting" if t.is_empty() else "Not in a game at the moment" if not there else t["doing"] if not String(t["doing"]).is_empty() else "Free to do anything"
	their_battery.visible = there
	their_facts.visible = there
	if there:
		their_battery.value = 100.0 * t["battery"]
		their_facts.text = "Battery %.0f%%.  %d things built.  %.1f hours in their world." % [100.0 * t["battery"], t["built"], t["hours"]]
	var gives: Array = link.bonuses() if there else []
	together_words.text = "\n".join(gives)
	together_words.visible = not gives.is_empty()
	refresh_lessons(there)
	refresh_cargo(there)

func refresh_lessons(there: bool) -> void:
	var mine: Array = host.sim.get_lessons().keys() if link.playing() else []
	if mine != lesson_buttons.keys():
		for child in lesson_rows.get_children():
			child.queue_free()
		lesson_buttons.clear()
		for what in mine:
			var line := row(lesson_rows)
			line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(Icons.mark("fabricator", 22, Look.AMBER))
			var label := Look.text(Link.part_name(what))
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(label)
			var b := button(line, "Teach", func(): link.teach(what))
			b.custom_minimum_size.x = 150
			lesson_buttons[what] = b
	lesson_words.text = "Build something at the fabricator, and you can teach it to %s." % link.other_name() if mine.is_empty() else "A lesson tells which rock to use, so %s can skip the tests. It opens every part made from that kind of rock. They still build it themselves." % link.other_name()
	for what in lesson_buttons:
		var b: Button = lesson_buttons[what]
		var knows: bool = what in link.theirs.get("knows", [])
		b.text = "They know how" if knows else "Teaching..." if link.lessons.has(what) else "Teach"
		b.disabled = knows or link.lessons.has(what) or not there
		b.tooltip_text = "" if not link.refusals.has(what) else link.refusals[what]

func refresh_cargo(there: bool) -> void:
	var stock: Dictionary = host.sim.get_parcel_stock() if link.playing() else {}
	var before := chosen()
	if stock.keys() != cargo_keys:
		cargo_keys = stock.keys()
		cargo.clear()
		for key in cargo_keys:
			cargo.add_item("")
		if not cargo_keys.is_empty():
			cargo.select(maxi(cargo_keys.find(before), 0))
	for i in cargo_keys.size():
		var what: String = Link.cargo_name(cargo_keys[i])
		cargo.set_item_text(i, "%s, %.1f %s" % [what[0].to_upper() + what.substr(1), stock[cargo_keys[i]], "kJ" if cargo_keys[i] == Link.CHARGE else "kg"])
	fit_amount()
	var why: String = "" if cargo_keys.is_empty() or not there else host.sim.get_send_blocker(chosen(), amount.value)
	send_button.disabled = cargo_keys.is_empty() or not there or not why.is_empty()
	for control in [cargo, most_button]:
		control.disabled = cargo_keys.is_empty()
	amount.editable = not cargo_keys.is_empty()
	send_words.text = "Rock from your storage cache, metal on board, and iron and gas from your dock can be sent. Side by side you can also share battery charge." if cargo_keys.is_empty() else why + "." if not why.is_empty() else "It leaves your probe and arrives with theirs. What does not fit comes back."

## What is still on its way, also when the other player is gone for the day.
func refresh_parcels() -> void:
	var away: Array = host.sim.get_neighbour()["outbox"] if link.playing() else []
	var now := away.map(func(p): return [p["id"], [p["refused"], p["told"]], link.linked() and p["to"] == link.other.get("id")])
	if now == parcels_shown:
		return
	parcels_shown = now
	for child in parcels.get_children():
		child.queue_free()
	for i in away.size():
		var line := row(parcels)
		var p: Dictionary = away[i]
		var label := Look.text("%s: %s" % [Link.cargo_words(p["key"], p["kg"]), "came back, waiting for room" if p["refused"] else "on its way" if now[i][2] else "settled when you both play again" if p["told"] else "not sent yet"], Look.BODY, Look.ICE)
		line.add_child(label)
		if not p["refused"] and not p["told"] and not now[i][2]:
			button(line, "Take it back", func(): link.take_back(p["id"]); refresh())
