extends CanvasLayer
## Notes from the worlds made by rules (docs/NEW_WORLDS_MK1.md): first what was seen or measured,
## beside it what the player's probe makes of it. Nothing is told before it was seen.
const Look := preload("res://earned_eye/interface_theme.gd")
const Grow := preload("res://earned_eye/new_growth_guide.gd")
const Sea := preload("res://earned_eye/new_sea_guide.gd")
const Colony := preload("res://earned_eye/lost_colony_words.gd")
const Kin := preload("res://earned_eye/other_people_words.gd")
const KINDS := {
	"ember":["Ember world", "Small, black and close to the sun. Cracks in it glow."],
	"salt":["Salt world", "Dry and hot, white with what its seas left behind."],
	"sleeper":["Sleeper world", "Air, rain and open sea, and not one green thing."],
	"rust":["Rust world", "Cold red sand under thin air."],
	"ice":["Ice world", "A shell of ice, cracked from end to end."],
	"haze":["Haze world", "Orange haze as thick as soup, and rain that is not water."]}
const FORMS := {"plain":"Plain", "shore":"Shore", "heights":"Mountains", "canyon":"Canyons", "craters":"Craters", "dunes":"Dunes", "cracks":"Cracked ground"}
const SIGHTS := {
	"iron":["Iron from the sky", "Something dark lies there and shines", "A lump of bare metal, pitted all over as if by thumbs.", "Iron and nickel, and it did not form here. It is the heart of a small world that broke up before this one was finished."],
	"crystals":["Crystals", "Something glitters", "Six-sided spears of clear stone, some taller than your rover.", "They grow a hair's breadth in a hundred years, and only where nothing disturbs them. It has been quiet here for a very long time."],
	"pillars":["Stone pillars", "A wall that looks built", "Hundreds of stone columns packed together, nearly all with six sides.", "Nobody built them. Thick lava shrinks as it cools, and it cracks the way drying mud does, straight down."],
	"arch":["Stone arch", "There is a gate in the stone", "A bow of rock wide enough to drive through.", "The soft beds went first and the hard one stayed. Under little weight such a thing can stand for a million years."],
	"spring":["Terraced spring", "Steam stands over a pale mound", "Pools set one above another, each with a rim as thin as a plate.", "The water built them itself, out of what it carried up. Warm, wet and full of minerals: on some worlds such places are where it all began."],
	"layers":["Layered stone", "A striped tower stands there", "A stump of stone in hundreds of thin bands, like pages.", "Each band is a season, a flood or a fall of dust. It is a diary that nobody kept and nobody lost."],
	"vent":["Vent", "A plume rises from the ground", "Gas comes out of a throat in the rock, and does not stop.", "This world still has heat inside. That is worth knowing about a place where something might be asked to grow."],
	"glass":["Black glass", "Black stones shine there", "Smooth black blocks with edges sharper than any blade you have.", "Stone that melted and cooled too fast to become crystal. Either a fire from below, or something that fell very hard."]}
const SIGHTS_HAZE := {
	"spring":["A dark spring", "Mist stands over a pale mound", "Pools set one above another, filled with something darker than water.", "Liquid methane. It carries wax and tar up from below and lays them down in rims, as warm water does with lime elsewhere."]}
const SIGHTS_ICE := {
	"vent":["Ice fountain", "A plume rises from the ground", "Water bursts out of a crack, freezes as it flies, and does not stop.", "So there is a sea under the ice, and something keeps it warm. The great planet pulls and lets go on every round."],
	"layers":["Layered ice", "A striped tower stands there", "A stump of ice in thin bands, clear and clouded by turns.", "Each band is one more time the sea came up through a crack and froze. It is a diary of a sea nobody has seen."]}
## Air, ground, and what lies under it: what was measured, and what it may mean.
const READINGS := {
	"ember":[
		["No air at all. At noon the sky is black, with the stars out.", "So close to the sun nothing light can stay. What there was blew away long ago."],
		["Dark stone full of metal, hot by day and colder than your own moon by night.", "Nothing could grow here as it is. But there is more iron under your wheels than in all your stores."],
		["The sounding comes back at once from some places. There are long hollow tunnels down there.", "Lava ran out of them and left the roof standing. In there it is neither day nor night, and never too hot."]],
	"salt":[
		["Air of %AIR% bar, nearly all of it carbon dioxide and nitrogen, and dry as an oven.", "It holds the heat in like a lid. The water went up into it, and the sun took the water apart."],
		["Salt, gypsum and borax, in plates as wide as your rover.", "This was the bottom of a sea. Everything a living thing would need was dissolved in it, and it is all still here."],
		["Something soft and wet sends the sounding back: brine, forty metres down.", "The sea did not all leave. The last of it hides where the sun cannot reach."]],
	"sleeper":[
		["Air of %AIR% bar: nitrogen and carbon dioxide, and no oxygen at all.", "Oxygen does not stay in air by itself. Something alive has to keep making it, and here nothing does."],
		["Sand, clay, phosphorus, water. Not one cell, and not one trace of one.", "Everything that is needed is here, apart from a beginning. If you ever learn how to plant something, think of this place."],
		["Fresh water, thirty metres down, moving slowly toward the sea.", "Rain falls here and runs off over bare stone, with nothing to hold it back. Roots would."]],
	"rust":[
		["Air of %AIR% bar, so thin that your fan hardly moves it.", "It was thicker once. Something carried all those pebbles here, and it was not wind."],
		["Iron that has rusted, and salts that freeze only far below zero.", "Rust needs water. There was some, and for long enough to get into every grain."],
		["Ice, clean and metres thick, under a few metres of sand.", "So the water never left, it only lay down. Warm this world a little, and it would get up again."]],
	"ice":[
		["No air to speak of. The sky is black, and frost falls straight down.", "What little gas there is comes out of the cracks, and is gone again in an hour."],
		["Water ice, as hard as granite in this cold, with brown salt in the cracks.", "The salt came from below. It is what sea water leaves when it freezes."],
		["The sounding goes down through kilometres of ice, and then the ice ends.", "There is an ocean under your wheels, with more water in it than a world ten times this size can show. It is dark there, but it is not cold."]],
	"haze":[
		["Air of %AIR% bar: nitrogen, and a smog of things that are nearly alive.", "Sunlight knocks small gases together up there until they become large ones. They drift down all year, like snow."],
		["Sand made of tar and wax, over stones made of ice.", "Carbon, hydrogen, nitrogen: the same bricks that life is built from, in heaps, and too cold to do anything."],
		["Below the ice there is water, and it is mixed with ammonia.", "Warmth from inside keeps it from freezing. Two seas lie one above the other here, and neither knows of the other."]]}
const HEADS := ["The air", "The ground", "Under the ground"]

var host: Node
var title: Label
var list: VBoxContainer
var name_box: LineEdit
var told: Label
var close_button: Button

static func sight(kind: String, world_kind: String) -> Array:
	if world_kind == "haze" and SIGHTS_HAZE.has(kind):
		return SIGHTS_HAZE[kind]
	if world_kind == "ice" and SIGHTS_ICE.has(kind):
		return SIGHTS_ICE[kind]
	return SIGHTS[kind]

static func called(world: Dictionary) -> String:
	return String(world.get("call", "")) if String(world.get("name", "")) == "" else String(world["name"])

## Everything known of the place where the player is: [heading, seen, thought].
static func entries(info: Dictionary, world: Dictionary, sights: PackedFloat32Array) -> Array:
	var out := []
	if not info.has("readings") or not world.has("air_bar"):
		return out
	var ids := ["air", "ground", "deep"]
	for i in range(3):
		if float(info["readings"][ids[i]]) >= 1.0:
			var two: Array = READINGS[world["kind"]][i]
			out.append([HEADS[i], String(two[0]).replace("%AIR%", "%.2f" % float(world.get("warm", {}).get("cold_bar", world["air_bar"]))), two[1]])
	for i in range(info["sights"].size()):
		if float(info["sights"][i]) >= 1.0:
			var one := sight(["iron", "crystals", "pillars", "arch", "spring", "layers", "vent", "glass"][int(sights[i*7])], world["kind"])
			out.append([one[0], one[2], one[3]])
	return out

func mount(eye: Node) -> void:
	name = "NewWorldNotes"
	host = eye
	layer = 42
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var middle := CenterContainer.new()
	shade.add_child(middle)
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := PanelContainer.new()
	box.theme = Look.theme()
	box.add_theme_stylebox_override("panel", Look.box(Look.BASALT, 24, 18, 6, Look.LINE))
	middle.add_child(box)
	var rows := VBoxContainer.new()
	rows.custom_minimum_size = Vector2(760, 520)
	rows.add_theme_constant_override("separation", 9)
	box.add_child(rows)
	title = _words(rows, "", Look.INK)
	title.theme_type_variation = "HeadingLabel"
	var naming := HBoxContainer.new()
	naming.add_theme_constant_override("separation", 10)
	rows.add_child(naming)
	name_box = LineEdit.new()
	name_box.max_length = 24
	name_box.custom_minimum_size.x = 260
	name_box.placeholder_text = "Give it a name"
	name_box.text_submitted.connect(func(_t): give_name())
	naming.add_child(name_box)
	var ok := Button.new()
	ok.text = "Name it"
	ok.pressed.connect(give_name)
	naming.add_child(ok)
	told = Label.new()
	told.theme_type_variation = "MutedLabel"
	naming.add_child(told)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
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

func _words(under: Node, text: String, colour: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", colour)
	under.add_child(label)
	return label

func give_name() -> void:
	var text := name_box.text.strip_edges()
	if text != "" and host.sim.name_new_world(int(host.sim.get_new_worlds()["at"]), text):
		told.text = "%s it is." % text
		close_button.grab_focus()
	else:
		told.text = "Letters, digits, spaces and hyphens only."
	refresh(false)

func close() -> void:
	hide()

func open() -> void:
	refresh()
	show()
	close_button.grab_focus()

func refresh(names := true) -> void:
	var info: Dictionary = host.sim.get_new_worlds()
	var world: Dictionary = host.sim.get_new_world(int(info["at"]))
	title.text = called(world).to_upper() + "   " + String(KINDS[world["kind"]][0])
	if names:
		name_box.text = String(world["name"])
		told.text = "On the chart it is called %s." % world["call"]
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	_words(list, facts(world), Look.ICE)
	var all: Array = entries(info, world, host.sim.get_new_sights()) + Grow.entries(host.sim.get_growth_here(), host.sim.get_growth_map()) + Sea.entries(host.sim.get_sea_here(), host.sim.get_sea_map()) + Colony.entries(info) + preload("res://earned_eye/new_warm_guide.gd").entries(world, host.sim.get_sea_here().get("lake", false)) + Kin.entries(info)
	for one in all:
		_words(list, String(one[0]), Look.INK).theme_type_variation = "HeadingLabel"
		_words(list, one[1], Color(0.90, 0.92, 0.90))
		_words(list, one[2], Look.MUTED)
	if all.is_empty():
		_words(list, "Nothing yet from this place. Land, hold still, and look at what stands out.", Look.MUTED)

static func facts(w: Dictionary) -> String:
	if not w.has("gravity"):
		return ""
	var air := "no air" if not w["has_air"] else "air of %.2f bar" % float(w["air_bar"])
	return "%.0f km across.   Things weigh %.0f%% of what they weigh on Earth.   %.0f °C on average, %s.   A day lasts %.0f minutes." % [2.0*float(w["radius_km"]), float(w["gravity"])/0.0981, float(w["mean_c"]), air, float(w["day_s"])/60.0]

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE or event.keycode == KEY_N and not name_box.has_focus():
			hide()
			get_viewport().set_input_as_handled()
