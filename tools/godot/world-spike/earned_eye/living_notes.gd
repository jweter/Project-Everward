extends CanvasLayer
## Field notes from the living world (docs/LIVING_WORLD_MK1.md): what was seen, and beside it what
## the player's probe makes of it. The two are never mixed. Nothing here is told before it was watched.
const Look := preload("res://earned_eye/interface_theme.gd")
const KINDS := ["drifter", "table", "ribbon", "plume", "crab", "kite", "longback"]
const NAMES := {"drifter":"Drifter", "table":"Walking table", "ribbon":"Ribbon", "plume":"Plume", "crab":"Mirror crab", "kite":"Knife kite", "longback":"Longback"}
const MANY := {"drifter":"drifters", "table":"walking tables", "ribbon":"ribbons", "plume":"plumes", "crab":"mirror crabs", "kite":"knife kites", "longback":"longbacks"}
## What it is, what it does, what the season does to it, what it does about you, and what it is to be one of them.
const PARTS := ["look", "habit", "cold", "answer"]
const HITS := {"table":"It kicked the rover. The wheels are bent. They mend while you stand still, faster beside the lander.", "kite":"The knife kite struck the rover and let go: too hard to eat. Your wheels mend while you stand still."}
## What knowing an animal well gives the idea for: its name, what it does for you, and where the idea came from.
const IDEAS := {
	"legs":["Sprung legs", "The rover drives half as fast again and climbs steeper ground. A kick does half the harm.", "A walking table goes over stones that stop your wheels. Each leg gives, and gives back."],
	"night_eye":["Night eye", "After dark the rover's eye gathers more light, and the bay can be read by the moon.", "Ribbons read one another's light in black water. An eye that adds up slowly could do it too."],
	"soft_feet":["Soft feet", "Animals notice the rover from less than half as far.", "Plumes feel the ground shake before they see anything. So do most things here. Then the ground should not shake."],
	"mirror_skin":["Mirror skin, for the ship", "The fans at your stern give a quarter more power: thin layers throw the light back onto them.", "The shell of a mirror crab is nothing but thin layers, each one a colour. Laid on your own fans they waste no light."],
	"sail":["Folding sail, for the ship", "Coming here and going home take a third less gas: the ship brakes on the thin upper air.", "A knife kite falls with folded wings and opens them only at the end. A ship can do that at the edge of the air."],
	"long_voice":["Long voice", "The ship hears the rover from 600 m away and not only 460.", "A longback's low note crosses the whole bay. Low and slow goes far. The rover can speak like that."]}
## For each: what it is, what it does, what the season does to it, what it does about you, what one learns among them. First what was seen, then what it may mean.
const ANIMALS := {
	"drifter":[
		["A pale bell five metres wide, afloat well above the trees, trailing threads.", "The air down here is dense, 2.6 bar of it. A bag of hydrogen that size lifts more than a hundred kilograms."],
		["At dusk they all come down to the bay and hang their threads in the water.", "They lose water all day through that thin skin. Hydrogen can be made from water as well."],
		["The leaves turn, and the drifters rise into a line and go south along the coast.", "Without warm ground there is no rising air to hold them. They follow it."],
		["Your lamp was the only light on the shore, and they came to it out of the dark and hung over you.", "Each of them carries a lamp. A light that stays in one place may be one of them in need, or one with something to say."],
		["From among them the bay is one slow breath. They sink together, and rise together, and nobody is first.", "When one glows the next one answers, and it goes all the way down the line. They count each other, to know that nobody is missing."]],
	"table":[
		["Three legs, no head. On its back a ring of petals turns to face the sun.", "It grazes on light. A plant with legs, or an animal that keeps its plants on its back: from here nobody can tell."],
		["In the evening the herd walks into a ring, backs together, and stands there until morning.", "Something hunts at night, or did for long enough that they still remember."],
		["They have shut their petals and stand still in the snow. Their skin is barely above freezing.", "There is too little light to pay for walking. They wait."],
		["It turned to face you, opened every petal and stamped. It did not run, and it did not come nearer.", "A warning costs less than a fight, for both. It leaves room to go away, and means it."],
		["In the ring you stand with your back to the others, and look outward. So does everybody.", "The stamping is a roll call. Whoever answers has a place, and whoever has a place is watched over."]],
	"ribbon":[
		["A flat body two metres long that swims with a wave along its edges, always with others.", "Every one follows the one in front. A school has no leader, only neighbours."],
		["After dark light runs down the school from front to back, over and over.", "The same light as in the small things in the water. It may be how each keeps its place in the dark."],
		["Under the ice they go on as before, slower, close to the bottom.", "Ice floats and keeps the cold out. The deep water of the bay stays at two degrees all winter."],
		["You flashed your lamp, and the whole school gave it back: as many times as you did.", "They do not only see light, they count it. Anything that counts can be talked to a little."],
		["Inside the school the water pushes you along. You swim at half the cost, and know where everyone is without looking.", "The light comes from the front and says: turn, or: faster, or: here. You have begun to tell which."]],
	"plume":[
		["A tube in wet ground, and out of it a fan of fine cream feathers.", "Spores and dust fall slowly in thick air. A net on a stalk is enough to live on."],
		["It was gone in a blink. Then the fan came back, a little at a time.", "It felt the ground shake. What eats it must be heavier than what does not."],
		["Every tube has a lid on it now, and no fan has come out for days.", "There is nothing in the air to catch. A lid is cheaper than a fan."],
		["You opened your heater beside it, and in the middle of the cold it lifted its lid and put out its fan.", "It does not know the month. It knows warm from cold. You told it something that was not true, for a while."],
		["At this height the grass is a forest, and the ground is never quiet. Steps, rain, roots, water under the stones.", "They hear with their feet, and tell each other by shutting. The whole bed is one ear."]],
	"crab":[
		["Eight legs under a shell like polished metal. It is hard to see, because you see the wood in it.", "Thin layers in the shell throw back every colour alike. Some beetles on other worlds are said to do it with nothing but sugar."],
		["It came out from under the trees and stood in front of the rover, looking. Or looking at itself.", "Nothing here has ever been shiny except another crab."],
		["They sit in a ring round the lander, legs drawn in, and do not move.", "The lander's heat source keeps its feet a few degrees warmer than the snow."],
		["They came out of the dark to your open heater, and sat down against the wheels.", "Nothing here has ever been warm without being alive. They may think that you are."],
		["Among them you see no crabs, only the wood, over and over, and eyes in it.", "They tap on each other's shells. It is how one mirror finds out that another is there."]],
	"kite":[
		["Six metres of wing and almost no body. It circles over the hill and hardly ever beats them.", "Thick air and little weight: here a thing the size of a door can stay up all day for nothing."],
		["It folded, fell, and pulled out just over the grass.", "It hunts, so there is enough down there worth hunting. Most of what lives here has not been seen yet."],
		["In winter it still flies. The white ground gives it away from far off.", "It does not leave, so something still moves under the snow."],
		["You ran across the open, and it folded its wings and fell on you. When you stopped it opened them again.", "It does not hunt shapes. It hunts running. What keeps still is a stone."],
		["From up here the bay is a map of warm air. You feel the hill lift you before you reach it.", "They dip a wing to say where the air rises. Hunters, and they share that."]],
	"longback":[
		["Far out in the bay a back came up, went on for longer than a ship, and went under.", "Nearly forty metres. Water carries the weight, and air this rich lets a breath last."],
		["It breathes four or five times, always the same distance apart, and then not for a long while.", "It is on its way somewhere and the bay is only the road."],
		["It came back the other way, with the winter behind it.", "North in spring, south in autumn. It crosses half the world twice a year to stay in the light."],
		["You held one low note at the edge of the sea. It turned on its side, glowed, and sang back for a long time.", "The note goes through water for hundreds of kilometres. It may have thought you were far away, and large."],
		["Beside it you are slow for the first time and nothing hurries you. It keeps one eye on you, and it is the size of your head.", "The song has parts, and they come back in the same order. The coast is in it. It is how they know the way."]]}
const READINGS := {
	"air":["The air", "2.6 bar: nitrogen, 24 parts in a hundred oxygen, water, and a little methane.", "Oxygen and methane use each other up within decades. Something makes both, all the time."],
	"water":["The sea", "Salt water, saltier than blood. Under the lens every drop of it is moving.", "Whatever lives here began in there."],
	"leaf":["The leaves", "They take in green light and throw back red and blue, so everything that grows is plum coloured.", "It is a simpler way to use light than chlorophyll, and may be older. In the shade below there is a second, teal plant that lives on what the tall ones leave over."]}
const SEASONS := [
	["Spring", "Snow melts from the south side of every stone first. White flowers open before the grass.", "The axis leans 28 degrees. The north begins to turn toward the sun."],
	["Summer", "The sun hardly leaves the sky. The trees have unfolded all their roofs.", "Now the north leans toward the sun, and it stands high for most of the day."],
	["Autumn", "The leaves go from plum to rust, and the bay empties.", "The leaves take back what they can use before the frost gets it."],
	["Winter", "Ice from the shore out to the stacks. The parasol trees have shut like umbrellas.", "The sun is as near as ever. It only stands too low to warm anything."]]

var host: Node
var shade: ColorRect
var title: Label
var name_box: LineEdit
var name_button: Button
var told: Label
var list: VBoxContainer
var close_button: Button
var scroll: ScrollContainer

func mount(eye: Node) -> void:
	name = "LivingNotes"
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
	var rows := VBoxContainer.new()
	rows.custom_minimum_size.x = 960
	rows.add_theme_constant_override("separation", 9)
	box.add_child(rows)
	title = _label(rows, "", "HeadingLabel")
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	rows.add_child(line)
	_label(line, "What you call this world", "")
	name_box = LineEdit.new()
	name_box.custom_minimum_size.x = 240
	name_box.max_length = 16
	name_box.placeholder_text = "Up to 16 letters or digits"
	name_box.text_submitted.connect(func(_t): give_name())
	line.add_child(name_box)
	name_button = Button.new()
	name_button.text = "Write it down"
	name_button.pressed.connect(give_name)
	line.add_child(name_button)
	told = _label(line, "", "MutedLabel")
	scroll = ScrollContainer.new()
	scroll.custom_minimum_size.y = 430
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rows.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 7)
	scroll.add_child(list)
	close_button = Button.new()
	close_button.text = "Back [N]"
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	close_button.pressed.connect(close)
	rows.add_child(close_button)
	hide()

func _label(under: Node, text: String, kind: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = kind
	under.add_child(label)
	return label

func _words(under: Node, text: String, colour: Color) -> void:
	var label := _label(under, text, "")
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", colour)

static func called(info: Dictionary) -> String:
	return String(info.get("name", "")) if String(info.get("name", "")) != "" else "the living world"

## Everything known so far, in the order it is shown: [heading, seen, thought].
static func entries(info: Dictionary) -> Array:
	var out := []
	for id in READINGS:
		if float(info["readings"][id]) >= 1.0:
			out.append(READINGS[id])
	for kind in KINDS:
		for i in range(5):
			if float(info["notes"][kind][(PARTS + ["kin"])[i]]) >= 1.0:
				out.append([NAMES[kind], ANIMALS[kind][i][0], ANIMALS[kind][i][1]])
	for i in range(4):
		if info["seasons"][i]:
			out.append(SEASONS[i])
	return out

## What could be built now and has not been asked for: ids of ideas, and "body/" and a kind.
static func buildable(info: Dictionary) -> Array:
	var out := []
	for kind in KINDS:
		var q: Dictionary = info["notes"][kind]
		if q["idea"] and not q["idea_asked"] and IDEAS.has(q["idea_id"]):
			out.append(String(q["idea_id"]))
	for kind in KINDS:
		if info["notes"][kind]["body_known"] and not info["notes"][kind]["body_asked"]:
			out.append("body/" + kind)
	return out

static func ready_bodies(info: Dictionary) -> Array:
	return KINDS.filter(func(kind): return info["notes"][kind]["body_made"])

func _row(head: String, words: String, button: String, act: Callable) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	list.add_child(line)
	var both := VBoxContainer.new()
	both.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	both.add_theme_constant_override("separation", 0)
	line.add_child(both)
	_words(both, head, Color(0.90, 0.92, 0.90))
	_words(both, words, Look.MUTED)
	var b := Button.new()
	b.text = button
	b.custom_minimum_size.x = 150
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = not act.is_valid()
	if act.is_valid():
		b.pressed.connect(act)
		b.set_meta("does", true)
	line.add_child(b)

func _build(done: bool) -> void:
	if done:
		refresh()
		_first()

func _be(kind: String) -> void:
	if host.living_view.be(KINDS.find(kind)):
		close()
	else:
		refresh()

## What it leads to: things to build, and bodies to go among them in.
func _workshop(info: Dictionary) -> void:
	var at_all := false
	for kind in KINDS:
		var q: Dictionary = info["notes"][kind]
		var id := String(q["idea_id"])
		if not IDEAS.has(id) or not q["idea"]:
			continue
		if not at_all:
			_label(list, "IDEAS", "HeadingLabel")
			at_all = true
		var ship: bool = q["idea_ship"]
		var button := "Built" if q["idea_made"] else "%.0f%%" % (100.0*float(q["idea_share"])) if float(q["idea_share"]) > 0.0 else "Ordered" if q["idea_asked"] else "Build it"
		var words: String = IDEAS[id][1]
		if not q["idea_made"]:
			words += " The ship makes it for %.0f kg of iron." % float(info["idea_iron_kg"]) if ship else " The lander makes it while the rover stands beside it."
		_row(IDEAS[id][0], words, button, (func(): _build(host.sim.build_world_idea(id))) if not q["idea_asked"] else Callable())
	at_all = false
	for i in range(KINDS.size()):
		var kind: String = KINDS[i]
		var q: Dictionary = info["notes"][kind]
		if not q["body_known"]:
			continue
		if not at_all:
			_label(list, "BODIES LIKE THEIRS", "HeadingLabel")
			_words(list, "You stay in the ship and drive it from there. If it is lost, you are not, and the lander makes another.", Look.MUTED)
			at_all = true
		var inside: bool = int(info["in_body"]) == i
		var button := "You are in it" if inside else "Step in" if q["body_made"] else "%.0f%%" % (100.0*float(q["body_share"])) if q["body_asked"] else "Build it"
		var words := "They took you for one of their own." if float(q["kin"]) >= 1.0 else "A good likeness." if float(q["cold"]) >= 1.0 else "A fair likeness. You have not seen how they live through the cold, and they will doubt it sooner."
		_row(NAMES[kind], words, button, Callable() if inside or q["body_asked"] and not q["body_made"] else (func(): _be(kind)) if q["body_made"] else (func(): _build(host.sim.build_world_body(i))))

func _first() -> void:
	for b in list.find_children("*", "Button", true, false):
		if b.has_meta("does"):
			b.grab_focus()
			return
	close_button.grab_focus()

func open() -> void:
	refresh()
	show()
	_first()

func close() -> void:
	hide()

func give_name() -> void:
	var text := name_box.text.strip_edges()
	if text != "" and host.sim.name_world(text):
		told.text = "%s it is." % text
		close_button.grab_focus()
	else:
		told.text = "Letters, digits, spaces and hyphens only."
	refresh_title()

func refresh_title() -> void:
	var info: Dictionary = host.sim.get_living_world()
	title.text = "FIELD NOTES   %d of %d" % [int(info["known"]), int(info["known_most"])]

func refresh() -> void:
	var info: Dictionary = host.sim.get_living_world()
	if info.is_empty():
		return
	refresh_title()
	name_box.text = String(info["name"])
	told.text = ""
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	var all := entries(info)
	if all.is_empty():
		_words(list, "Nothing yet. Hold still, look at something alive, and give it time.", Look.MUTED)
	_workshop(info)
	var before := ""
	for one in all:
		if one[0] != before:
			_label(list, String(one[0]).to_upper(), "HeadingLabel")
			before = one[0]
		_words(list, one[1], Color(0.90, 0.92, 0.90))
		_words(list, one[2], Look.MUTED)

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE or event.keycode == KEY_N and not name_box.has_focus():
			close()
			get_viewport().set_input_as_handled()
