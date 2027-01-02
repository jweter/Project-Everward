extends CanvasLayer
## The control center's own desk (docs/CONTROL_CENTER_MK1.md), at the right of the picture so that
## the room stays in sight: what the next level takes, the programs it works out, and the workers
## left at the crash site, whose controls can be taken from here.
const Look := preload("res://earned_eye/interface_theme.gd")
const WorkerView := preload("res://earned_eye/worker_view.gd")
const SwarmDesk := preload("res://earned_eye/swarm_desk.gd")
## name, what a step does, the sentence on what there is now
const PROGRAMS := {
	"dig":["Digging", "The dock's arm and its diggers bring up 15% more", "Digs %.0f%% faster"],
	"build":["Building", "The dock makes machines 25% faster", "Builds %.0f%% faster"],
	"freight":["Flying", "Freighters and survey probes make their trips 20% faster", "Flies %.0f%% faster"],
	"stores":["Stores", "Room for 300 kg more iron and 200 kg more gas", "Room for %.0f kg more iron"],
	"study":["Thinking", "The center works programs out 25% faster", "Thinks %.0f%% faster"]}
## What can hang on the station's boom (docs/STATION_MODULES_MK1.md): name, what it does, its colour.
const MODULES := {
	"foundry":["Foundry", "Melts the plain rock your diggers bring, and finds about 2 kg of heavy metal in every ton", Color(1.0, 0.52, 0.22)],
	"laboratory":["Laboratory", "The control center works its programs out 50% faster", Color(0.45, 0.78, 1.0)],
	"hangar":["Hangar", "Berths for 2 more freighters", Color(0.96, 0.80, 0.48)],
	"observatory":["Observatory", "A great mirror that narrows down where to look for new worlds", Color(0.80, 0.72, 1.0)],
	"receiver":["Sun station", "Makes mirrors that send the light of your star to the station, and can take the light of 12", Color(1.0, 0.84, 0.36)]}
## What the light can speed up (docs/SUN_COLLECTORS_MK1.md).
const JOBS := {"dig":"Digging", "build":"Building", "study":"Thinking"}
const NEW_ROOM := {1:"A room with windows over your dock. From it you can steer the workers you left at the crash site, and work out programs that make everything here better.",
	2:"A crown of aerials. Programs can go two steps further, and the center can go on studying by itself.",
	3:"A second deck. Programs can go two steps further.", 4:"Two workrooms on arms. Programs can go two steps further.", 5:"A tall mast with a scanner. Programs can go two steps further."}

var host: Node
var shade: ColorRect             # takes the clicks that are not for the desk
var title: Label
var store: Label
var level_line: Label
var level_note: Label
var build: Button
var wait_level: Button
var station_box: VBoxContainer
var station_line: Label
var list_go: Button              # opens the build list (docs/BUILD_LIST_MK1.md)
var plan: Plan
var adrift_box: Control
var adrift_line: Label
var fly: Button
var tow: Button
var sky_go: Button               # opens the search of docs/NEW_WORLDS_MK1.md
var light: Dictionary = {}       # of the sun station: {box, swarm, line, make, jobs}
var modules := {}                # kind -> {count, go, wait, why}
var programs_box: VBoxContainer
var rows := {}                   # id -> {name, pips, now, go, wait, why, bar}
var keeps: CheckBox
var camp_box: VBoxContainer
var camp := {}                   # worker id -> {doing, go}
var answer: Label
var fleet: Button
var leave: Button
var focus_before: Control
var since := 0.0
var was_looking := false         # in the room before the desk was opened

func mount(eye: Node) -> void:
	name = "CenterDesk"
	host = eye
	layer = 40
	shade = ColorRect.new()
	shade.color = Color(0, 0, 0, 0.0)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := PanelContainer.new()
	box.theme = Look.theme()
	var back := Look.box(Color(Look.BASALT, 0.93), 20, 14, 6, Look.LINE)
	box.add_theme_stylebox_override("panel", back)
	shade.add_child(box)
	box.anchor_left = 1.0
	box.anchor_right = 1.0
	box.anchor_bottom = 1.0
	box.offset_left = -560.0
	box.offset_right = -14.0
	box.offset_top = 14.0
	box.offset_bottom = -14.0
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	box.add_child(column)
	title = _label(column, "", "HeadingLabel")
	store = _label(column, "", "MutedLabel")
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var inside := VBoxContainer.new()
	inside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inside.add_theme_constant_override("separation", 10)
	scroll.add_child(inside)
	var next := _card(inside)
	level_line = _label(next, "", "")
	level_note = _label(next, "", "MutedLabel")
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 8)
	next.add_child(pair)
	build = _button(pair, "", raise_level)
	wait_level = _button(pair, "Let time pass until there is enough", wait_for.bind("center"))
	fleet = _button(inside, "See everything in orbit and give orders", open_fleet)
	fleet.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_station(inside)
	programs_box = VBoxContainer.new()
	programs_box.add_theme_constant_override("separation", 8)
	inside.add_child(programs_box)
	_label(programs_box, "Programs", "HeadingLabel")
	for id in PROGRAMS:
		rows[id] = _program(id)
	keeps = CheckBox.new()
	keeps.text = "Go on by itself, but keep iron for the next level"
	keeps.toggled.connect(keep)
	programs_box.add_child(keeps)
	camp_box = VBoxContainer.new()
	camp_box.add_theme_constant_override("separation", 6)
	inside.add_child(camp_box)
	_label(camp_box, "At the crash site", "HeadingLabel")
	for id in WorkerView.NAMES:
		var card := _card(camp_box)
		var line := HBoxContainer.new()
		card.add_child(line)
		var words := _label(line, "", "")
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var go := _button(line, "Take its controls", steer.bind(id))
		go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		camp[id] = {"box":card.get_parent(), "doing":words, "go":go}
	answer = _label(column, "", "")
	answer.add_theme_color_override("font_color", Look.ICE)
	leave = _button(column, "Close [Esc]", close)
	hide()

func _label(under: Node, text: String, kind: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = kind
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	under.add_child(label)
	return label

func _button(under: Node, text: String, act: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(act)
	under.add_child(button)
	return button

func _card(under: Node) -> VBoxContainer:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", Look.plate(Look.PANEL, 12.0, 9.0, 7))
	under.add_child(box)
	var inside := VBoxContainer.new()
	inside.add_theme_constant_override("separation", 5)
	box.add_child(inside)
	return inside

func _program(id: String) -> Dictionary:
	var inside := _card(programs_box)
	var top := HBoxContainer.new()
	inside.add_child(top)
	var name_line := Look.text(PROGRAMS[id][0], 17, Look.INK, true)
	name_line.custom_minimum_size.x = 92
	top.add_child(name_line)
	var pips := Pips.new()
	pips.custom_minimum_size = Vector2(150, 18)
	pips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(pips)
	var now := Look.text("", Look.BODY, Look.GREEN)
	top.add_child(now)
	_label(inside, PROGRAMS[id][1] + ", every step.", "MutedLabel")
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 8)
	inside.add_child(pair)
	pair.alignment = BoxContainer.ALIGNMENT_BEGIN
	return {"box":inside.get_parent(), "pips":pips, "now":now, "go":_button(pair, "", study.bind(id)), "wait":_button(pair, "Wait for it", wait_for.bind(id)), "why":_label(pair, "", "")}

func _station(under: Node) -> void:
	station_box = VBoxContainer.new()
	station_box.add_theme_constant_override("separation", 8)
	under.add_child(station_box)
	_label(station_box, "Your station", "HeadingLabel")
	list_go = _button(station_box, "", open_list)
	list_go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	plan = Plan.new()
	plan.custom_minimum_size = Vector2(0, 62)
	station_box.add_child(plan)
	station_line = _label(station_box, "", "MutedLabel")
	var loose := _card(station_box)
	adrift_box = loose.get_parent()
	adrift_line = _label(loose, "", "")
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 8)
	loose.add_child(pair)
	fly = _button(pair, "Fly it in yourself", fly_tug)
	tow = _button(pair, "", send_tug)
	for kind in MODULES:
		var inside := _card(station_box)
		var top := HBoxContainer.new()
		inside.add_child(top)
		var name_line := Look.text(MODULES[kind][0], 17, MODULES[kind][2], true)
		name_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(name_line)
		var count := Look.text("", Look.BODY, Look.GREEN)
		top.add_child(count)
		var what := _label(inside, "", "MutedLabel")
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		inside.add_child(line)
		modules[kind] = {"count":count, "what":what, "go":_button(line, "", make_module.bind(kind)), "wait":_button(line, "Wait for it", wait_for.bind(kind)), "why":_label(line, "", ""), "box":inside.get_parent()}
		if kind == "observatory":
			sky_go = _button(inside, "Search the sky", search_sky)
			sky_go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		if kind == "receiver":
			_light(inside)

func _light(under: Node) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	under.add_child(box)
	var swarm := Swarm.new()
	swarm.custom_minimum_size = Vector2(0, 26)
	box.add_child(swarm)
	var line := _label(box, "", "")
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 8)
	box.add_child(pair)
	var make := _button(pair, "", func(): host.sim.spin_collectors(not bool(works()["station"]["sun"]["spinning"])); refresh())
	make.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var why := _label(pair, "", "")
	why.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var words := Look.text("Light goes to", Look.BODY, Look.MUTED)
	row.add_child(words)
	light = {"box":box, "swarm":swarm, "line":line, "make":make, "why":why, "jobs":{}}
	var group := ButtonGroup.new()
	for job in JOBS:
		var button := _button(row, JOBS[job], func(): host.sim.send_light(job); refresh())
		button.toggle_mode = true
		button.button_group = group
		light["jobs"][job] = button
	light["far"] = _label(box, "", "MutedLabel")
	light["star"] = _button(box, "See your star", open_star)
	light["star"].size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

static func power(watts: float) -> String:
	return "%.1f MW" % (watts/1.0e6)

func _show_light(sun: Dictionary) -> void:
	light["box"].visible = int(sun["receivers"]) > 0
	if not light["box"].visible:
		return
	var n := int(sun["collectors"])
	light["swarm"].read(n, int(sun["most"]), float(sun["share"]))
	light["line"].text = "No mirror flies yet. Each one makes the work you choose %.0f%% faster." % (100.0*float(sun["each_gain"]))
	if n > 0:
		light["line"].text = "%d of %d mirrors send you %s: %s goes %.0f%% faster. For each part you catch, your star gives off %.0f billion billion more." % [n, int(sun["most"]), power(float(sun["watts"])), String(JOBS[sun["job"]]).to_lower(), 100.0*float(sun["gain"]), 1.0e-18/float(sun["star_share"])]
	var on: bool = sun["spinning"]
	var full := n >= int(sun["most"])
	light["make"].text = "Stop making mirrors" if on else "Make mirrors: %.0f kg of iron each, %s" % [float(sun["iron_kg"]), minutes(float(sun["make_s"]))]
	light["make"].visible = not full
	var why := String(sun["blocker"])
	var busy := float(sun["share"]) >= 0.0
	light["why"].text = "All the light it can take. Another sun station takes more." if full else "The next one: %.0f%%." % (100.0*float(sun["share"])) if busy else why + "." if on and why != "" else ""
	light["why"].visible = light["why"].text != ""
	light["why"].add_theme_color_override("font_color", Look.GREEN if full else Look.ICE if busy else Look.AMBER)
	for job in light["jobs"]:
		light["jobs"][job].set_pressed_no_signal(String(sun["job"]) == job)
	# Mirrors round the star itself (docs/STAR_SWARM_MK1.md), from the level that can work a seed out.
	var far: Dictionary = sun["swarm"]
	light["star"].visible = far["open"]
	light["far"].visible = far["open"]
	light["far"].text = "Round the star itself: %s. All work goes %.0f%% faster for it." % [SwarmDesk.part(float(far["share"])), 100.0*float(far["gain"])] if float(far["share"]) > 0.0 else "Your mirrors here catch next to nothing of it. A seed can make them where the light is strong."

## What there is to know of worlds round the sun. Empty while nobody thinks of looking.
func sky() -> Dictionary:
	var out: Dictionary = host.sim.get_new_worlds() if host.sim.has_method("get_new_worlds") else {}
	return out if out.get("open", false) else {}

func search_sky() -> void:
	close()
	if host.new_world_desk.open_search():
		return
	open()
	answer.text = String(sky().get("blocker", "The sky cannot be searched now")) + "."

func open_list() -> void:
	close()
	if not host.plan_desk.open():
		open()

func open_star() -> void:
	close()
	if not host.swarm_desk.open():
		open()

func make_module(kind: String) -> void:
	if host.sim.make_at_dock(kind):
		answer.text = "The dock begins on %s." % host.free_flight.DockWorks.MADE[kind]
	refresh()

func fly_tug() -> void:
	var why: String = host.free_flight.fly_tug()
	if why != "":
		answer.text = why
		return
	was_looking = false
	close()
	host.last_command = ""
	host._refresh()

func send_tug() -> void:
	if host.sim.send_tug():
		answer.text = "The tug takes it there, slowly."
	refresh()

func _show_station(w: Dictionary, level: int) -> void:
	var s: Dictionary = w["station"]
	station_box.visible = int(s["places"]) > 0
	if not station_box.visible:
		return
	var list: Dictionary = w["build_list"]
	var waiting: int = list["items"].size()
	list_go.text = "Plan your station" if waiting == 0 else "Build list: %d to come%s" % [waiting, "" if list["working"] else ", not started"]
	var taken: Array = s["modules"]
	var kind := String(s["adrift"])
	plan.read(taken, int(s["places"]), int(s["places_most"]), MODULES, kind)
	station_line.text = "%d of %d places taken." % [taken.size(), int(s["places"])] + (" Level %d of the control center opens the next one." % (level + 1) if int(s["places"]) < int(s["places_most"]) else "")
	adrift_box.visible = kind != ""
	if kind != "":
		var towed := float(s["tow_share"])
		adrift_line.text = "The %s is out of the dock. %s" % [String(MODULES[kind][0]).to_lower(), "The tug takes it there, %.0f%%." % (100.0*towed) if towed >= 0.0 else "It has to be brought to its place."]
		fly.text = "Take over yourself" if towed >= 0.0 else "Fly it in yourself"
		tow.text = "Let the tug do it, %s" % minutes(float(s["tow_s"]))
		tow.visible = towed < 0.0
	for id in modules:
		var row: Dictionary = modules[id]
		var n := taken.count(id)
		var busy: bool = String(w["making"]) == id
		var why := String(s["blockers"][id])
		row["count"].text = "" if n == 0 else "%d in place" % n
		row["go"].visible = not busy
		row["go"].text = "Make one, %s" % minutes(float(s["make_s"]))
		row["what"].text = "%s. Takes %.0f kg of iron and %.0f kg of heavy metal." % [MODULES[id][1], float(s["iron_kg"]), float(s["heavy_kg"])]
		row["go"].disabled = not why.is_empty()
		row["wait"].visible = not busy and only_waiting(why)
		row["why"].text = "Being made: %.0f%%." % (100.0*float(w["make_share"])) if busy else "" if why.is_empty() else why + "."
		row["why"].visible = not row["why"].text.is_empty()
		row["why"].size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row["why"].add_theme_color_override("font_color", Look.ICE if busy else Look.AMBER)
		if id == "receiver":
			_show_light(s["sun"])
		if id == "observatory":
			var heavens := sky()
			var stays := String(heavens.get("blocker", ""))
			row["box"].visible = not heavens.is_empty() or n > 0 or busy
			sky_go.visible = n > 0 and not heavens.is_empty()
			sky_go.disabled = not stays.is_empty()
			sky_go.text = "Search the sky" if stays.is_empty() else "Search the sky: " + stays.left(1).to_lower() + stays.substr(1)

func works() -> Dictionary:
	return host.sim.get_works() if host.sim.has_method("get_works") else {}

func open() -> void:
	focus_before = get_viewport().gui_get_focus_owner()
	answer.text = ""
	was_looking = host.free_flight.from_center
	host.free_flight.look_from_center()
	show()
	refresh()
	(build if not build.disabled else rows["dig"]["go"] if programs_box.visible and not rows["dig"]["go"].disabled else leave).grab_focus()

func close() -> void:
	if not was_looking:
		host.free_flight.from_center = false
	hide()
	if is_instance_valid(focus_before) and focus_before.is_visible_in_tree():
		focus_before.grab_focus()

func raise_level() -> void:
	if host.sim.make_at_dock("center"):
		answer.text = "The dock begins on it." if int(works()["center"]["level"]) == 0 else "The dock begins on level %d." % (int(works()["center"]["level"]) + 1)
	refresh()

func study(id: String) -> void:
	if host.sim.study_program(id):
		answer.text = "The center works on %s." % String(PROGRAMS[id][0]).to_lower()
	refresh()

func keep(on: bool) -> void:
	host.sim.keep_studying(on)
	refresh()

## The list of all that flies and works up here is the onboard computer's Fleet page.
func open_fleet() -> void:
	close()
	host.terminal.menu.show()
	host.terminal.show_module("Workers")
	host.terminal.refresh()

func wait_for(what: String) -> void:
	close()
	host.time_lapse.start_for(what)
	host._refresh()

func steer(id: String) -> void:
	var why: String = host.worker_view.blocker(id)
	if not why.is_empty():
		answer.text = why + "."
		return
	hide()
	host.free_flight.let_go()
	if not host.worker_view.take(id):
		show()
		answer.text = "Its controls did not answer."
		return
	host.last_command = ""
	host._refresh()

## Only more digging stands in the way of it.
static func only_waiting(why: String) -> bool:
	return (why.ends_with("of iron") or why.ends_with("of gas")) and why.contains("takes")

static func gain(p: Dictionary, c: Dictionary) -> String:
	var n := int(p["done"])
	if n == 0:
		return ""
	return PROGRAMS[p["id"]][2] % (n*float(c["store_iron_kg"]) if p["id"] == "stores" else 100.0*n*float(p["gain"]))

static func minutes(seconds: float) -> String:
	return "%.0f min" % ceilf(seconds/60.0) if seconds < 3540.0 else ("%.1f h" % (ceilf(seconds/360.0)/10.0)).replace(".0 h", " h")

func refresh() -> void:
	var w := works()
	if w.is_empty():
		close()
		return
	var c: Dictionary = w["center"]
	var level := int(c["level"])
	title.text = "Control center" if level == 0 else "Control center, level %d" % level
	var dock: Dictionary = host.sim.get_dock()
	store.text = "In the dock's stores: %.0f of %.0f kg of iron, %.0f of %.0f kg of gas. Heavy metal: %.0f kg." % [float(dock["store_iron_kg"]), float(dock["store_iron_max_kg"]), float(dock["store_gas_kg"]), float(dock["store_gas_max_kg"]), float(w["heavy_kg"])]
	var own := float(host.free_flight.hauling.get("iron_kg", 0.0)) if host.free_flight.home() and host.free_flight.at_rock() else 0.0
	if own >= 1.0:
		store.text += " Your probe lies beside it with %.0f kg more iron." % own
	var making: bool = String(w["making"]) == "center"
	var why := String(w["center_blocker"])
	level_line.text = "%s is being built, %.0f%%." % ["It" if level == 0 else "Level %d" % (level + 1), 100.0*float(w["make_share"])] if making else "Build it on top of the dock" if level == 0 else "Next: level %d" % (level + 1)
	level_note.text = String(NEW_ROOM.get(level + 1, "Programs can go two steps further."))
	var cost := "%.0f kg of iron" % float(c["iron_kg"]) + (", %.0f kg of heavy metal" % float(c["heavy_kg"]) if float(c["heavy_kg"]) > 0.0 else "")
	build.visible = not making
	build.text = "Build it: %s, %s" % [cost, minutes(float(c["make_s"]))]
	build.disabled = not why.is_empty()
	wait_level.visible = only_waiting(why)
	if not making and not why.is_empty():
		level_note.text += "\n" + why + "."
	programs_box.visible = level > 0
	fleet.visible = level > 0
	camp_box.visible = level > 0
	_show_station(w, level)
	for p in c["programs"]:
		_show_program(p, c)
	keeps.visible = level >= int(c["keeps_level"])
	keeps.set_pressed_no_signal(bool(c["keeps"]))
	var there: Array = host.worker_view.built()
	for id in camp:
		camp[id]["box"].visible = id in there
		if id in there:
			var refused: String = host.worker_view.blocker(id)
			camp[id]["doing"].text = "%s: %s" % [WorkerView.NAMES[id], state_of(id)] + ("\n" + refused + "." if not refused.is_empty() else "")
			camp[id]["go"].disabled = not refused.is_empty()
	camp_box.visible = level > 0 and not there.is_empty()
	answer.visible = not answer.text.is_empty()

func state_of(id: String) -> String:
	var info: Dictionary = host.sim.get_flyer() if id == "basin-flyer" else host.sim.get_tender(0) if id == "basin-tender" else host.sim.get_bot(id)
	var said := String(info.get("status", "")).trim_suffix(".")
	return "parked" if said.is_empty() else said.left(1).to_lower() + said.substr(1)

func _show_program(p: Dictionary, c: Dictionary) -> void:
	var row: Dictionary = rows[p["id"]]
	var why := String(p["blocker"])
	var busy: bool = String(c["study"]) == String(p["id"])
	row["pips"].show_steps(int(p["done"]), int(c["steps_most"]), float(p["share"]) if busy else -1.0)
	row["now"].text = gain(p, c)
	row["go"].visible = not busy
	row["go"].text = "Step %d: %.0f kg iron, %.0f kg gas, %s" % [int(p["done"]) + 1, float(p["iron_kg"]), float(p["gas_kg"]), minutes(float(p["study_s"]))]
	row["go"].disabled = not why.is_empty()
	row["wait"].visible = only_waiting(why)
	row["why"].text = "Worked out: %.0f%%, %s left." % [100.0*float(p["share"]), minutes(float(p["study_s"])*(1.0 - float(p["share"])))] if busy else "" if why.is_empty() else why + "."
	row["why"].visible = not row["why"].text.is_empty()
	row["why"].size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# That another one is under way is no trouble, only a reason.
	row["why"].add_theme_color_override("font_color", Look.ICE if busy else Look.MUTED if why.begins_with("One program") else Look.AMBER)

func _process(delta: float) -> void:
	since += delta
	if visible and since > 0.3:
		since = 0.0
		refresh()

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_K]:
		close()
		host._refresh()
		get_viewport().set_input_as_handled()

## The boom from above, with a hexagon for every place on it.
class Plan extends Control:
	var taken: Array = []
	var places := 0
	var most := 0
	var kinds: Dictionary = {}
	var coming := ""
	func read(now: Array, room: int, all: int, colours: Dictionary, loose: String) -> void:
		if now != taken or room != places or all != most or loose != coming:
			taken = now.duplicate()
			places = room
			most = all
			kinds = colours
			coming = loose
			queue_redraw()
	static func hexagon(at: Vector2, r: float) -> PackedVector2Array:
		var out := PackedVector2Array()
		for k in range(7):
			out.append(at + Vector2.from_angle(TAU*k/6.0)*r)
		return out
	func _draw() -> void:
		if most <= 0:
			return
		var y := size.y*0.5
		var step := minf((size.x - 70.0)/most, 74.0)
		draw_arc(Vector2(24, y), 17.0, 0.0, TAU, 40, Look.ICE, 3.0, true)
		draw_circle(Vector2(24, y), 4.0, Look.ICE)
		for i in range(most):
			var at := Vector2(41.0 + step*(i + 0.62), y)
			var open := i < places
			draw_line(at - Vector2(step - 20.0 if i > 0 else step*0.62, 0), at - Vector2(20, 0), Look.ICE if open else Color(Look.LINE, 0.6), 3.0)
			var shape := hexagon(at, 20.0)
			var kind: String = taken[i] if i < taken.size() else coming if i == taken.size() else ""
			if kind != "":
				var tint: Color = kinds[kind][2]
				draw_colored_polygon(shape.slice(0, 6), Color(tint, 0.85 if i < taken.size() else 0.22))
				draw_polyline(shape, tint, 2.0, true)
				draw_string(Look.bold(), at + Vector2(-20, 6), String(kinds[kind][0]).left(1), HORIZONTAL_ALIGNMENT_CENTER, 40, 17, Look.BASALT if i < taken.size() else tint)
			else:
				draw_polyline(shape, Look.ICE if open else Color(Look.LINE, 0.6), 2.0 if open else 1.0, true)
				if open:
					draw_string(Look.bold(), at + Vector2(-20, 6), "+", HORIZONTAL_ALIGNMENT_CENTER, 40, 18, Look.ICE)

## One little mirror for each, and the next one as it grows.
class Swarm extends Control:
	var flying := 0
	var most := 0
	var share := -1.0
	func read(n: int, room: int, part: float) -> void:
		if n != flying or room != most or part != share:
			flying = n
			most = room
			share = part
			queue_redraw()
	func _draw() -> void:
		var rows := 1 if most <= 24 else 2
		var across := ceili(float(most)/rows)
		var step := minf((size.x - 8.0)/maxi(1, across), 20.0)
		var r := minf(step*0.44, size.y/rows*0.44)
		for i in range(most):
			var at := Vector2(6.0 + step*(i % across + 0.5), size.y*((i/across) + 0.5)/rows)
			var shape := Plan.hexagon(at, r)
			if i < flying:
				draw_colored_polygon(shape.slice(0, 6), Color(1.0, 0.84, 0.36))
			elif i == flying and share > 0.05:
				draw_colored_polygon(Plan.hexagon(at, r*share).slice(0, 6), Look.AMBER)
			draw_polyline(shape, Color(1.0, 0.84, 0.36, 0.9 if i < flying else 0.3), 1.0, true)

## Steps behind it, steps this level allows, and the one that fills up now.
class Pips extends Control:
	var done := 0
	var most := 0
	var share := -1.0
	func show_steps(n: int, room: int, part: float) -> void:
		if n != done or room != most or part != share:
			done = n
			most = room
			share = part
			queue_redraw()
	func _draw() -> void:
		if most <= 0:
			return
		var wide := minf((size.x - 12.0)/most, 30.0)
		for i in range(most):
			var cell := Rect2(6.0 + i*wide, size.y*0.5 - 5.0, wide - 4.0, 10.0)
			draw_rect(cell, Look.GREEN if i < done else Look.RAISED)
			if i == done and share >= 0.0:
				draw_rect(Rect2(cell.position, Vector2(cell.size.x*clampf(share, 0.0, 1.0), cell.size.y)), Look.AMBER)
			draw_rect(cell, Color(Look.LINE, 0.9), false, 1.0)
