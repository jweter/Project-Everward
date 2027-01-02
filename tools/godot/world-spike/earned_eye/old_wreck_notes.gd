extends CanvasLayer
## What the player found at the old wrecks (docs/OLD_WRECKS_MK1.md): what was seen, and beside it
## what the probe makes of it. The two are never mixed. Nothing is told before it was looked at.
##
## Two things nobody has decided yet stay open in these words, and a test holds them to it:
## why the two fought, and who struck first.
const Look := preload("res://earned_eye/interface_theme.gd")
const NAMES := {"ribs":"The dark hull", "door":"A doorway", "heart":"What still beats", "joint":"Where the two meet", "room":"A room without a floor", "core":"What still shines", "arc":"Parts that never touched"}
const SEEN := {
	"ribs":["The bows have rings in them like a tree, one inside the other, and no seam anywhere.", "Nobody built this. It was grown. By the dust between the outer rings it has drifted here for some sixty thousand years."],
	"door":["The rim is worn smooth in three places, evenly round it. It has no top and no bottom.", "Whoever went in and out had three legs, and put them down all round the opening. Many of them, for a long time."],
	"heart":["Under the torn skin lies a lump as big as you are, and it is warm. It knocks three times, and waits.", "Something in it decays slowly and feeds it. It waits for an answer, and three may be how they count."],
	"joint":["The end of the dark hull goes round the broken bow of the pale one. This growth has rings too, eleven of them, and gold runs out of the crystal into the dark.", "A wreck does not do that. After the fight there was somebody alive on both sides, and for eleven rings' time they held each other's ship together."],
	"room":["A hollow crystal. On every wall are small gold loops, always four together, and nothing says which wall is the floor.", "Nobody ever stood in here. They floated, and held on with four arms."],
	"core":["A crystal as tall as a house. Four short lights go through it, and then none for a while.", "It has lived on next to nothing since then. It waits too, and they may have counted in fours."],
	"arc":["The pale bows end in points, and between one and the next there are some metres of nothing. No bolt, no weld, no mark of one.", "Something held them in place without touching them, and it must have needed power. Now only the stillness out here holds them."]}
const RECORDS := {
	"heart":["The dark ship's record", "It opened like a hand. Pictures, pressed into skin: a pale ship comes out of the night, light comes out of it, and a bow is gone. With every picture comes the same sound. You write it down as Veyrith.", "That may be what they called themselves. They tell it like this: the others struck first."],
	"core":["The pale ship's record", "The light took your four and gave back pictures: a dark ship comes out of the night, something grows out of it, and pale bows come apart. Under every picture runs the same row of lights. You read it as Aethren.", "That may be what they called themselves. They tell it like this: the others struck first."]}
const LAST := ["What neither of them says", "Both records end with the fight. Neither has the eleven rings in it.", "They cannot both be right about who was first. What came afterwards stands in no record, only here, in what grew. Why they fought at all, nobody has told you."]

## The first thing to be made from what was understood (docs/FLOATING_RING_MK1.md).
const RING := ["A ring for your engine", "Eight blocks of crystal, set in your own workshop, float round the mouth of your main engine. Their field holds the jet, so the hottest gas touches nothing and can be hotter: 30% more push, and 30% more speed from every kilogram of gas.",
	"The field takes 400 W while you burn. The blocks heat up, and after about eleven seconds without a rest they let go. Then the engine burns as before, until they have cooled and rise again."]

var host: Node
var build_button: Button
var title: Label
var list: VBoxContainer
var scroll: ScrollContainer
var close_button: Button
var focus_before: Control

func mount(eye: Node) -> void:
	name = "OldWreckNotes"
	host = eye
	layer = 40
	var shade := ColorRect.new()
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
	var rows := VBoxContainer.new()
	rows.custom_minimum_size.x = 960
	rows.add_theme_constant_override("separation", 10)
	box.add_child(rows)
	title = _words(rows, "", "HeadingLabel")
	scroll = ScrollContainer.new()
	scroll.custom_minimum_size.y = 450
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rows.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 7)
	scroll.add_child(list)
	close_button = Button.new()
	close_button.text = "Back [O]"
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	close_button.pressed.connect(close)
	rows.add_child(close_button)
	hide()

func _words(under: Node, text: String, kind := "", colour := Color.TRANSPARENT) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = kind
	if kind == "":
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_color_override("font_color", colour)
	under.add_child(label)
	return label

## Everything known so far: [heading, seen, thought].
static func entries(info: Dictionary) -> Array:
	var out := []
	if info.is_empty():
		return out
	for t in info["traces"]:
		if t["seen"]:
			out.append([NAMES[t["id"]]] + SEEN[t["id"]])
		if t["answered"]:
			out.append(RECORDS[t["id"]])
	if info["all"]:
		out.append(LAST)
	return out

func refresh() -> void:
	var info: Dictionary = host.sim.get_old_wrecks()
	title.text = "THE OLD WRECKS" if info.is_empty() else "THE OLD WRECKS   %d of %d" % [int(info["known"]), int(info["known_most"])]
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	for e in entries(info):
		_words(list, String(e[0]).to_upper(), "MutedLabel")
		_words(list, e[1], "", Look.INK)
		_words(list, "It may be:  " + e[2], "", Look.ICE)
		list.add_child(HSeparator.new())
	build_button = null
	var ring: Dictionary = info.get("ring", {})
	if not ring.is_empty() and (ring["can"] or ring["asked"]):
		var at := list.get_child_count()
		_words(list, RING[0], "HeadingLabel")
		_words(list, RING[1], "", Look.INK)
		_words(list, RING[2], "", Look.ICE)
		if ring["can"]:
			build_button = Button.new()
			build_button.text = "Build it: %.0f kg of iron" % float(ring["iron_kg"])
			build_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			build_button.pressed.connect(build)
			list.add_child(build_button)
		_words(list, state(ring), "MutedLabel")
		list.add_child(HSeparator.new())
		for i in range(at, list.get_child_count()):      # what can be done stands first
			list.move_child(list.get_child(i), i - at)
	if list.get_child_count() == 0:
		_words(list, "Nothing yet. Fly close, hold still and look at one thing at a time.", "", Look.INK)

static func state(ring: Dictionary) -> String:
	var have := "%.0f kg of iron on hand" % floorf(float(ring["iron_have_kg"]))
	if not ring["asked"]:
		return have
	if not ring["paid"]:
		return "Ordered. It begins once there are %.0f kg of iron. %s." % [float(ring["iron_kg"]), have]
	if not ring["made"]:
		return "It is being made, and takes another %.0f s. You can fly on." % ceilf(float(ring["left_s"]))
	return "It holds. Your ship counts on it for every long way." if ring["proven"] else "It is ready. Burn your main engine for %.0f seconds to try it." % ceilf(float(ring["proof_s"]))

func build() -> void:
	if host.sim.ask_float_ring():
		refresh()
		close_button.grab_focus()
		scroll.scroll_vertical = 0

func open() -> void:
	focus_before = get_viewport().gui_get_focus_owner()
	refresh()
	show()
	scroll.scroll_vertical = 0
	(build_button if build_button != null else close_button).grab_focus()

func close() -> void:
	hide()
	if is_instance_valid(focus_before) and focus_before.is_visible_in_tree():
		focus_before.grab_focus()

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode in [KEY_ESCAPE, KEY_O]:
		close()
		get_viewport().set_input_as_handled()
