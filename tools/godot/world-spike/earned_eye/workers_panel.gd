extends VBoxContainer
## Workers screen (docs/WORKER_ORDERS_MK1.md): every machine that works for you, what it is
## doing, the standing orders it follows, and its controls. Native keeps and obeys the orders.
const Plain = preload("res://earned_eye/plain_words.gd")
const Look = preload("res://earned_eye/interface_theme.gd")
const Pictures = preload("res://earned_eye/item_pictures.gd")
const Portrait = preload("res://earned_eye/worker_portrait.gd")
const CrashSite := preload("res://earned_eye/crash_site.gd")
const DockWorks := preload("res://earned_eye/dock_works.gd")
const OrbitChart := preload("res://earned_eye/orbit_chart.gd")
const OperationsLink := preload("res://earned_eye/operations_link.gd")
const Operations := preload("res://earned_eye/orbital_operations.gd")
const OperationsModel := preload("res://earned_eye/orbital_operations_model.gd")
const DIG_FOR := ["both", "ice", "iron"]
const TENDER := "basin-tender"
const FLYER := "basin-flyer"
const FLYER_PART := "flyer"
const MINERS := ["crash-bot-01", "crash-bot-02"]
const KEEP_ROCK := [0.0, 2.0, 5.0, 10.0, 20.0, 30.0]
const KEEP_GAS := [0.0, 0.5, 1.0, 2.0, 4.0, 8.0]
const LEAVE := [20000.0, 40000.0, 60000.0, 80000.0]

var host: Node
var heading: Label
var operations: Operations
var intro: Label
var cards: Dictionary = {}     # worker id -> its controls
var team: Dictionary = {}      # the mining team's controls
var old_body: Dictionary = {}  # the one the player has left
var hauler: Dictionary = {}    # the cargo lander's, once in orbit
var builder: Dictionary = {}
var works: Dictionary = {}     # what the finished dock makes
const LAB_WORDS := {"inspect":"Look at it", "electrical":"Electrical resistance", "thermal":"Response to heat", "bias_pulse":"Bias pulse, for battery parts", "tap_test":"Tap test", "burn":"Hot reaction, 2 g of gas each", "crush":"Press at 750 N, which can break it. Drilled test portions only, until one shows what its rock does"}
const SHORT_WORDS := {"inspect":"a look", "electrical":"resistance", "thermal":"heat", "bias_pulse":"bias pulse", "tap_test":"tap test", "burn":"hot reaction", "crush":"the press"}
var laboratory: Dictionary = {}  # runs the player's list of tests
var recycler: Dictionary = {}  # takes the laboratory's waste
var next_one: Label            # a worker that could be built now, and where
var message := ""
var status: Label

func mount(eye: Node) -> void:
	host = eye
	add_theme_constant_override("separation", 10)
	heading = Label.new()
	heading.theme_type_variation = "HeadingLabel"
	heading.text = "Workers / remote control"
	add_child(heading)
	intro = _line(self)
	intro.theme_type_variation = "MutedLabel"
	status = _line(self)
	operations = Operations.new()
	operations.controls_requested.connect(_show_operation_controls)
	operations.rest_requested.connect(_rest_operation)
	operations.route_requested.connect(_route_operation)
	operations.survey_requested.connect(_survey_operation)
	operations.mining_requested.connect(_mining_operation)
	operations.factory_requested.connect(_factory_operation)
	operations.production_requested.connect(_production_operation)
	operations.logistics_requested.connect(_logistics_operation)
	add_child(operations)
	works = _works_card()
	old_body = _old_body_card()
	hauler = _hauler_card()
	builder = _builder_card()
	for id in host.worker_view.NAMES if host.worker_view != null else {}:
		cards[id] = _card(id)
	# After the workers themselves: a team is made of them.
	team = _team_card()
	laboratory = _laboratory_card()
	recycler = _recycler_card()
	next_one = _line(self)

func _line(parent: Node) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

func _card(id: String) -> Dictionary:
	var box := PanelContainer.new()
	add_child(box)
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 18)
	box.add_child(pair)
	var portrait := Portrait.new(id, func(): return host.send_off.body(id) if host.get("send_off") != null else null)
	pair.add_child(portrait)
	var inside := VBoxContainer.new()
	inside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inside.add_theme_constant_override("separation", 6)
	pair.add_child(inside)
	var title := Label.new()
	title.theme_type_variation = "HeadingLabel"
	title.text = String(host.worker_view.NAMES[id])
	title.add_theme_font_size_override("font_size", 21)
	inside.add_child(title)
	var card := {"box":box, "portrait":portrait, "doing":_line(inside), "orders":_line(inside)}
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	inside.add_child(row)
	card["work"] = _button(row, toggle_work.bind(id))
	card["rock"] = _button(row, next_rock.bind(id))
	card["wheel"] = _button(row, take_controls.bind(id))
	card["wheel"].text = "Remote control"
	card["link"] = _line(inside)
	if id == FLYER:
		card["rock"].hide()
		box.hide()
		return card
	if id != CrashSite.SCOUT["id"]:
		var lines: Array = (KEEP_GAS if id == TENDER else KEEP_ROCK).map(func(kg): return keep_text(id, kg))
		card["keep"] = _choice(inside, "Keep in store", lines, func(_i): give(id))
		card["then"] = _choice(inside, "Once that is there", ["Rest, and top it up when some is used", "Stop work"], func(_i): give(id))
	if id in MINERS:
		card["place"] = _choice(inside, "Digs at", [""], func(at): send_to(id, card["places"][at]))
		card["places"] = []
	if id != TENDER:
		card["leave"] = _choice(inside, "Leave in your battery", LEAVE.map(func(j): return "At least %.0f kJ" % (j/1000.0)), func(_i): give(id))
	box.hide()
	return card

func _hauler_card() -> Dictionary:
	var box := PanelContainer.new()
	add_child(box)
	var inside := VBoxContainer.new()
	inside.add_theme_constant_override("separation", 6)
	box.add_child(inside)
	var title := Label.new()
	title.theme_type_variation = "HeadingLabel"
	title.text = "Hauler"
	inside.add_child(title)
	var card := {"box":box, "doing":_line(inside), "orders":_line(inside)}
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	inside.add_child(row)
	card["gas"] = _button(row, haul.bind("gas"))
	card["rock"] = _button(row, haul.bind("rock"))
	card["plates"] = _button(row, haul.bind("plates"))
	card["again"] = CheckBox.new()
	card["again"].text = "Keep going until there is too little to fetch"
	inside.add_child(card["again"])
	box.hide()
	return card

## The same button sends it and calls it off.
func haul(cargo: String) -> void:
	if host.sim.get_hauler()["ordered"]:
		host.sim.recall_hauler()
		message = "The hauler stays." if not host.sim.get_hauler()["ordered"] else "The hauler comes home and stays."
	else:
		host.send_hauler(cargo, hauler["again"].button_pressed)
		message = host.last_command
	refresh()

func _show_hauler() -> void:
	var info: Dictionary = host.sim.get_hauler() if host.sim.has_method("get_hauler") else {}
	hauler["box"].visible = not info.is_empty()
	if info.is_empty():
		return
	var out := bool(info["ordered"])
	hauler["doing"].text = (host.free_flight.hauler_line(info) if out else "In the bay of your stern.") + "\nTank %.0f of %.0f kg. Trips so far: %d." % [float(info["gas_kg"]), float(info["tank_kg"]), int(info["trips"])]
	hauler["orders"].text = "It goes down when the basin passes below, once in an hour and a half, and brings up to %.0f kg. The furnace jar holds %.0f kg of gas; %.0f kg of old hull is left. A trip burns about 35 kg of gas, and it fills up from the jar first.%s" % [float(info["hold_max_kg"]), float(info["jar_kg"]), float(info["hull_left_kg"]), "\nBeside a rock it digs instead: ice for gas, and iron. You have %.0f kg of iron." % float(info["iron_kg"]) if host.free_flight.whole() else ""]
	hauler["plates"].visible = not out and float(info["weld_share"]) <= 0.0
	hauler["plates"].text = "Send it for hull plates"
	hauler["gas"].text = ("Call it off" if info["state"] == "docked" else "Make this the last trip") if out else "Send it for gas"
	hauler["rock"].visible = not out and host.free_flight.whole()
	hauler["rock"].text = "Mine the rock"
	for key in ["gas", "rock", "plates"]:
		var why := "" if out else String(info[{"gas":"gas_blocker", "rock":"rock_blocker", "plates":"blocker"}[key]])
		hauler[key].disabled = not why.is_empty()
		hauler[key].tooltip_text = why
	hauler["again"].visible = not out

func _old_body_card() -> Dictionary:
	var box := PanelContainer.new()
	add_child(box)
	var inside := VBoxContainer.new()
	inside.add_theme_constant_override("separation", 6)
	box.add_child(inside)
	var title := Label.new()
	title.theme_type_variation = "HeadingLabel"
	title.text = "Your old body"
	inside.add_child(title)
	var card := {"box":box, "title":title, "doing":_line(inside)}
	card["move"] = _button(inside, change_body)
	card["go"] = _button(inside, order_old_body)
	box.hide()
	return card

func order_old_body() -> void:
	var digs: bool = not host.sim.get_legacy()["digs"]
	host.sim.order_legacy(digs)
	message = "It digs for the dock again." if digs else "It rests."
	refresh()

func change_body() -> void:
	host.change_body()
	message = host.last_command
	refresh()

func _show_old_body() -> void:
	var info: Dictionary = host.sim.get_legacy() if host.sim.has_method("get_legacy") else {}
	old_body["box"].visible = not info.is_empty()
	if info.is_empty():
		return
	var who := String(info["name"]) if info["first"] else "your old body"
	old_body["title"].text = who.to_upper() if not info["first"] else who
	var why := String(info["switch_blocker"])
	old_body["move"].text = "Move into " + who
	old_body["move"].disabled = not why.is_empty()
	old_body["move"].tooltip_text = why
	old_body["doing"].text = "Nobody is in it, and it stays beside the dock. " + ("Its lander brings the dock %.0f kg of rock an hour." % (float(info["dig_kgps"])*3600.0) if info["digs"] else "It rests.")
	old_body["go"].text = "Let it rest" if info["digs"] else "Let it dig for the dock"

func _builder_card() -> Dictionary:
	var box := PanelContainer.new()
	add_child(box)
	var inside := VBoxContainer.new()
	inside.add_theme_constant_override("separation", 6)
	box.add_child(inside)
	var title := Label.new()
	title.theme_type_variation = "HeadingLabel"
	title.text = "Builder"
	inside.add_child(title)
	var card := {"box":box, "doing":_line(inside), "orders":_line(inside)}
	card["go"] = _button(inside, build)
	box.hide()
	return card

func build() -> void:
	host.order_dock()
	message = host.last_command
	refresh()

func _works_card() -> Dictionary:
	var box := PanelContainer.new()
	add_child(box)
	var inside := VBoxContainer.new()
	inside.add_theme_constant_override("separation", 6)
	box.add_child(inside)
	var title := Label.new()
	title.theme_type_variation = "HeadingLabel"
	title.text = "The dock"
	inside.add_child(title)
	var card := {"box":box, "doing":_line(inside), "orders":_line(inside)}
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	inside.add_child(row)
	card["digger"] = _button(row, make.bind("digger"))
	card["survey"] = _button(row, make.bind("survey"))
	card["send"] = _button(row, survey)
	card["freighter"] = _button(row, make.bind("freighter"))
	card["engine"] = _button(row, make.bind("engine"))
	card["design"] = _button(row, open_design)
	card["ear"] = _button(row, build_dish)
	card["letters"] = _button(row, open_letters)
	card["where"] = _button(row, where_to)
	card["drive"] = _button(row, drive_digger)
	card["dig"] = _choice(inside, "Dig for", ["Ice and iron alike", "Ice first, for gas", "Iron first, to build with"], func(i): dig_for(DIG_FOR[i]))
	card["routes"] = []
	for i in range(DockWorks.Freighters.BERTHS.size()):      # with a hangar in every place of the station
		card["routes"].append(_choice(inside, "Freighter %d" % (i + 1), ["Rest at the dock"], func(at): route(i, at)))
	card["hall"] = _factory_part(inside)
	card["chart"] = OrbitChart.new()
	inside.add_child(card["chart"])
	box.hide()
	return card

## To the wheel of the first digger that is not on rich ground.
func drive_digger() -> void:
	var up = host.free_flight
	var fleet: Array = host.sim.get_works()["fleet"]
	var best := 0
	for i in range(fleet.size() - 1, -1, -1):
		if String(fleet[i]["seam"]) == "":
			best = i
	up.look_at_dock()
	up.workers.newest = best
	message = up.take_digger()
	if message == "":
		host.terminal.menu.hide()
	refresh()

func open_design() -> void:
	if host.free_flight.next_work() == "design":
		host.terminal.menu.hide()
		host.work_dock("design")

func build_dish() -> void:
	if host.free_flight.next_work() == "ear":
		make("ear")

func open_letters() -> void:
	if not host.free_flight.family.is_empty():
		host.terminal.menu.hide()
		host.read_letters()

func make(what: String) -> void:
	host.work_dock(what)
	message = host.last_command
	refresh()

## at: a line of its list. The first is rest, then the visited bodies in the chart's order.
func route(which: int, at: int) -> void:
	var goals := _goals(host.sim.get_works())
	var body: int = goals[at] if at >= 0 and at < goals.size() else -1
	if not host.sim.order_freight(which, body):
		message = "That order was refused."
	else:
		message = "It finishes the trip it is on, then it rests." if body < 0 else "It goes to %s and back until you tell it to rest." % DockWorks.NAMES[host.sim.get_works()["bodies"][body]["id"]]
	refresh()

static func _goals(info: Dictionary) -> Array:
	var out: Array = [-1]
	for i in range(info["bodies"].size()):
		if info["bodies"][i]["seen"]:
			out.append(i)
	return out

## The factory hall (docs/FACTORY_MK1.md): its list, one line for each thing to keep.
func _factory_part(inside: Node) -> Dictionary:
	var part := {"note":_line(inside), "routes":[]}
	part["build"] = _button(inside, make.bind("factory"))
	part["work"] = _button(inside, run_factory)
	part["yard"] = _button(inside, open_yard)
	part["digger"] = _choice(inside, "Diggers to keep", range(4).map(str), func(n): keep_at_dock("digger", -1, n))
	part["survey"] = _choice(inside, "Survey probes to keep", range(3).map(str), func(n): keep_at_dock("survey", -1, n))
	part["silo"] = _choice(inside, "Store rooms to keep", range(5).map(str), func(n): keep_at_dock("silo", -1, n))
	for i in range(DockWorks.NAMES.size()):
		part["routes"].append(_choice(inside, "", range(9).map(str), func(n): keep_at_dock("freighter", i, n)))
	return part

## The yard stands on its own screen, beside the ship itself (docs/SHIPYARD_MK1.md).
func open_yard() -> void:
	if host.free_flight == null or host.free_flight.away() or host.free_flight.yard.is_empty():
		message = "The yard is at your dock: open it when you are back there."
		refresh()
		return
	host.terminal.menu.hide()
	host.open_yard()

func run_factory() -> void:
	var on: bool = not host.sim.get_works()["factory"]["working"]
	host.sim.set_factory_working(on)
	message = "The factory makes what is missing from its list, and sends the freighters." if on else "The factory rests. The freighters keep their last orders."
	refresh()

func keep_at_dock(what: String, body: int, n: int) -> void:
	if host.sim.order_factory(what, body, n):
		message = "It is on the factory's list."
	else:
		message = "The ring has berths for %d freighters in all." % int(host.sim.get_works()["factory"]["fleet_most"])
	refresh()

func _show_factory(info: Dictionary) -> void:
	var hall: Dictionary = works["hall"]
	var f: Dictionary = info["factory"]
	hall["note"].visible = info["engine"]
	hall["build"].visible = info["engine"] and not f["built"] and String(info["making"]) != "factory"
	hall["build"].text = "Build the factory hall"
	hall["build"].disabled = not String(info["factory_blocker"]).is_empty()
	hall["build"].tooltip_text = String(info["factory_blocker"])
	hall["work"].visible = f["built"]
	hall["yard"].visible = f["built"]
	hall["yard"].text = "Open the shipyard [Y]"
	hall["work"].text = "Let the factory rest" if f["working"] else "Start the factory"
	if not f["built"]:
		hall["note"].text = "FACTORY\nA hall on the ring makes things in half the time and has berths for %d freighters. You write down how many of each to keep, and it does the rest. It takes %.0f kg of iron and %.0f kg of heavy metal.%s" % [int(f["fleet_most"]), float(f["iron_kg"]), float(f["heavy_kg"]), "" if String(info["factory_blocker"]).is_empty() else "\n%s." % info["factory_blocker"]]
	else:
		hall["note"].text = "FACTORY\n%s" % DockWorks.factory(info)
	for what in [["digger", "diggers"], ["survey", "probes"], ["silo", "silos"]]:
		hall[what[0]].get_parent().visible = f["built"]
		hall[what[0]].select(int(f[what[1]]))
	hall["silo"].tooltip_text = "Each takes %.0f kg of iron, and holds as much again as the dock did at first. What does not fit is thrown away." % float(f["silo_iron_kg"])
	for i in range(hall["routes"].size()):
		var row: Control = hall["routes"][i].get_parent()
		row.visible = f["built"] and info["bodies"][i]["seen"]
		if row.visible:
			(row.get_child(0) as Label).text = "Freighters to %s" % DockWorks.NAMES[info["bodies"][i]["id"]]
			hall["routes"][i].tooltip_text = "%s, %s there and back" % [DockWorks.tell(info["bodies"][i]), DockWorks.span(float(info["bodies"][i]["trip_s"]))]
			var pick: OptionButton = hall["routes"][i]
			while pick.item_count <= int(info["freighters_most"]):      # a hangar brings more berths
				pick.add_item(str(pick.item_count))
			pick.item_count = int(info["freighters_most"]) + 1
			pick.select(int(f["routes"][i]))

func _show_freight(info: Dictionary) -> void:
	var goals := _goals(info)
	for i in range(works["routes"].size()):
		var pick: OptionButton = works["routes"][i]
		# While the factory works, its list says where they go.
		pick.visible = i < info["freighters"].size() and not info["factory"]["working"]
		pick.get_parent().visible = pick.visible
		if not pick.visible:
			continue
		var lines: Array = goals.map(func(g): return "Rest at the dock" if g < 0 else "%s, %s there and back" % [DockWorks.tell(info["bodies"][g]), DockWorks.span(float(info["bodies"][g]["trip_s"]))])
		if pick.item_count != lines.size() or range(lines.size()).any(func(k): return pick.get_item_text(k) != lines[k]):
			pick.clear()
			for line in lines:
				pick.add_item(line)
		pick.select(goals.find(int(info["freighters"][i]["bound"])))
	var need := float(info["engine_heavy_kg"])
	works["engine"].visible = not info["engine"] and String(info["making"]) != "engine" and float(info["heavy_kg"]) >= need
	works["engine"].text = "Mend the main engine"
	works["engine"].disabled = not String(info["engine_blocker"]).is_empty()
	works["engine"].tooltip_text = String(info["engine_blocker"])
	works["freighter"].text = "Make a freighter"
	works["freighter"].visible = info["all_seen"] and info["freighters"].size() < int(info["freighters_most"])
	works["freighter"].disabled = not String(info["freighter_blocker"]).is_empty()
	works["freighter"].tooltip_text = String(info["freighter_blocker"])

## The list of places is over the view, so this screen makes way for it.
func where_to() -> void:
	host.terminal.menu.hide()
	host.where_to()

func dig_for(what: String) -> void:
	var receipt := OperationsLink.execute_local_mining(host.sim, what)
	message = "The dock and its diggers go for %s." % {"both":"ice and iron alike", "ice":"ice first", "iron":"iron first"}[what] if receipt.get("state") == "accepted" else "That order was refused: %s." % String(receipt.get("reason", "no answer from the dock"))
	refresh()

## One order for all of them: see what is left, or stay where they are.
func survey() -> void:
	var on: bool = not host.sim.get_works()["surveying"]
	host.sim.order_survey(on)
	message = "The survey probes share out what is left to see." if on else "A probe on its way still gets there. None goes farther."
	refresh()

func _show_works() -> void:
	var info: Dictionary = host.sim.get_works() if host.sim.has_method("get_works") else {}
	works["box"].visible = not info.is_empty()
	if info.is_empty():
		return
	var plan: Dictionary = host.sim.get_dock()
	works["doing"].text = "%d of %d diggers, %d of %d survey probes.\n%s." % [int(info["diggers"]), int(info["diggers_most"]), info["probes"].size(), int(info["probes_most"]),
		DockWorks.doing(info) if DockWorks.doing(info) != "" else "Digs %.0f kg of rock a minute" % (60.0*float(info["dig_kgps"]))]
	if info["all_seen"]:
		var lines: Array = range(info["freighters"].size()).map(func(i): return DockWorks.freighter(info, i)).filter(func(line): return line != "" and line != DockWorks.doing(info))
		works["doing"].text += "\n%d of %d freighters, %.0f kg of heavy metal in store.%s" % [info["freighters"].size(), int(info["freighters_most"]), float(info["heavy_kg"]), "".join(lines.map(func(line): return "\n" + line + "."))]
	_show_freight(info)
	_show_factory(info)
	works["orders"].text = "You have %.0f kg of iron, and %.0f kg more lies in the dock. A digger takes %.0f kg of iron. A survey probe takes %.0f kg of iron and %.0f kg of gas.%s" % [maxf(float(plan["iron_kg"]), 0.0), float(plan["store_iron_kg"]), float(info["digger_iron_kg"]), float(info["survey_iron_kg"]), float(info["survey_gas_kg"]),
		" A freighter takes %.0f kg of iron and %.0f kg of gas, and %.0f kg of gas for each trip. It brings %.0f kg." % [float(info["freighter_iron_kg"]), float(info["freighter_gas_kg"]), float(info["fuel_kg"]), float(info["load_kg"])] if info["all_seen"] else ""]
	for what in ["digger", "survey"]:
		works[what].text = "Make a digger" if what == "digger" else "Make a survey probe"
		works[what].disabled = not String(info[what + "_blocker"]).is_empty()
		works[what].tooltip_text = String(info[what + "_blocker"])
		works[what].visible = int(info["diggers"]) < int(info["diggers_most"]) if what == "digger" else info["probes"].size() < int(info["probes_most"])
	var family: Dictionary = host.free_flight.family
	var next: String = host.free_flight.next_work()
	works["design"].visible = next == "design"
	works["design"].text = "Design a successor"
	works["ear"].visible = next == "ear"
	works["ear"].text = "Build listening dish (%.0f kg iron)" % float(family.get("ear_iron_kg", 0.0))
	works["ear"].tooltip_text = String(info.get("ear_blocker", ""))
	works["ear"].disabled = not works["ear"].tooltip_text.is_empty()
	works["letters"].visible = not family.is_empty()
	works["letters"].text = "Messages (%d unread)" % int(family.get("unread", 0))
	works["drive"].visible = int(info["diggers"]) > 0 and not host.free_flight.away()
	works["drive"].text = "Drive a digger"
	works["send"].visible = not info["probes"].is_empty() and not info["all_seen"]
	works["send"].text = "Stop the survey" if info["surveying"] else "Survey what is left"
	works["dig"].select(DIG_FOR.find(String(info["order"])))
	works["where"].text = "Go there yourself"
	works["where"].visible = host.free_flight.can_voyage()
	var way: Dictionary = host.sim.get_voyage() if host.sim.has_method("get_voyage") else {}
	works["chart"].ship_at = int(way["at"]) if not way.is_empty() and not way["home"] and not way["under_way"] else -2
	works["chart"].show_works(info)

func _show_builder() -> void:
	var info: Dictionary = host.sim.get_dock() if host.sim.has_method("get_dock") else {}
	builder["box"].visible = not info.is_empty() and not info["done"]
	if info.is_empty():
		return
	var busy := bool(info["working"]) or float(info["piece_s"]) > 0.0
	builder["doing"].text = (host.free_flight.builder_line(info) if busy or info["done"] else "Not made yet." if not info["builder"] else "At rest in the stern's workshop.") + "\nThe dock stands at %d of %d pieces." % [int(info["pieces"]), int(info["pieces_all"])]
	builder["orders"].text = "In the dock's stores: %.0f of %.0f kg of gas, %.0f of %.0f kg of iron. They come over to you when you hold still beside it." % [float(info["store_gas_kg"]), float(info["store_gas_max_kg"]), float(info["store_iron_kg"]), float(info["store_iron_max_kg"])] if info["done"] else "It takes %.0f kg of iron to make, and each piece of the dock %.0f kg. You have %.0f kg." % [float(info["builder_iron_kg"]), float(info["piece_kg"]), maxf(float(info["iron_kg"]), 0.0)]
	builder["go"].visible = not info["done"]
	builder["go"].text = "Stop after this piece" if info["working"] else "Build the dock" if info["builder"] else "Make a builder"
	var why := "" if info["working"] else String(info["blocker"])
	builder["go"].disabled = not why.is_empty()
	builder["go"].tooltip_text = why

func _laboratory_card() -> Dictionary:
	var box := PanelContainer.new()
	add_child(box)
	var inside := VBoxContainer.new()
	inside.add_theme_constant_override("separation", 6)
	box.add_child(inside)
	var title := Label.new()
	title.theme_type_variation = "HeadingLabel"
	title.text = "Laboratory"
	inside.add_child(title)
	var card := {"box":box, "doing":_line(inside), "orders":_line(inside), "tests":{}, "rows":{}}
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	inside.add_child(row)
	card["all"] = _button(row, analyze_everything)
	card["all"].text = "Fetch and test everything"
	card["all"].tooltip_text = "Ticks every test but the hot reaction, which spends gas, cuts samples by itself, sends the mining team for rock it has none of, and starts."
	card["work"] = _button(row, run_laboratory)
	card["cut"] = CheckBox.new()
	card["cut"].text = "Cut a sample from the cache when a rock has a test left (300 J, 100 g)"
	card["cut"].toggled.connect(func(on): host.sim.set_lab_cut(on); refresh())
	inside.add_child(card["cut"])
	card["fetch"] = CheckBox.new()
	card["fetch"].text = "Send the mining team for a rock when none is in the cache"
	card["fetch"].toggled.connect(func(on): host.sim.set_lab_fetch(on); refresh())
	inside.add_child(card["fetch"])
	card["project"] = CheckBox.new()
	card["project"].text = "Do first what my active project needs"
	card["project"].tooltip_text = "It follows the plan of the project you made active in Engineering, and never presses a sample that project needs whole."
	card["project"].toggled.connect(func(on): project_first(on); refresh())
	inside.add_child(card["project"])
	card["needs"] = _line(inside)
	card["rocks"] = _line(inside)
	_line(inside).text = "The tests, in this order:"
	for id in LAB_WORDS:
		card["tests"][id] = CheckBox.new()
		card["tests"][id].toggled.connect(func(on): host.sim.set_lab_test(id, on); refresh())
		inside.add_child(card["tests"][id])
	card["also"] = _line(inside)
	card["list"] = HFlowContainer.new()
	inside.add_child(card["list"])
	box.hide()
	return card

func run_laboratory() -> void:
	var on: bool = not host.sim.get_laboratory()["working"]
	message = ("The laboratory starts on its list. The reports go to Materials." if on else "The laboratory rests.") if host.sim.set_laboratory_working(on) else "Tick at least one test first, or let your project choose."
	refresh()

func project_first(on: bool) -> void:
	host.sim.set_lab_project(on)
	host.terminal.order_lab()

## What the active project asks of the laboratory, or whose turn it is when it asks nothing.
static func needs_line(needs: Dictionary) -> String:
	if String(needs["title"]).is_empty():
		return "No active project. Choose one in Engineering with \"Make this my active project\"."
	var line := "Your project: %s." % needs["title"]
	var by_test := {}
	for job in needs["jobs"]:
		by_test[job["test"]] = int(by_test.get(job["test"], 0)) + 1
	var parts := PackedStringArray()
	for id in by_test:
		parts.append("%s on %d %s" % [SHORT_WORDS[id], by_test[id], "sample" if by_test[id] == 1 else "samples"])
	if not parts.is_empty():
		line += " Still to test for it: %s." % ", ".join(parts)
	else:
		line += " No test is waiting for it."
		if not String(needs["next"]).is_empty():
			line += " Its next step is yours: %s." % needs["next"]
	if not needs["spare"].is_empty():
		line += " %d %s kept out of the press for it." % [needs["spare"].size(), "sample is" if needs["spare"].size() == 1 else "samples are"]
	return line

## One press for the whole chain: rock from the team, samples from the cache, reports from the
## bench. It takes only miners that are doing nothing: one with work of its own keeps it.
func analyze_everything() -> void:
	for test in host.sim.get_laboratory()["tests"]:
		if test["possible"] and test["id"] != "burn":
			host.sim.set_lab_test(test["id"], true)
	host.sim.set_lab_fetch(true)
	project_first(true)
	host.sim.set_laboratory_working(true)
	var there: Array = host.worker_view.built()
	if host.sim.get_team()["members"].is_empty():
		for id in MINERS:
			if id in there and not host.sim.get_bot(id)["working"]:
				join_team(true, id)
	else:
		for stop in host.terminal.recovery.miner_stops():
			host.sim.teach_team(stop[0], stop[1])
	if not host.sim.get_team()["members"].is_empty():
		host.sim.set_team_working(true)
		message = "The laboratory and the mining team are at work. What they learn shows on the Laboratory card, and in Materials."
	elif MINERS.any(func(id): return id in there):
		message = "The laboratory is at work on what the cache holds. Your mining bots follow orders of their own: tick one on the Mining team card and start its project, and it fetches the rest."
	else:
		message = "The laboratory is at work on what the cache holds. With a mining bot it could send for more."
	refresh()

## Which rocks are known, what was found out, and what is still missing.
static func rock_line(rock: Dictionary, team_on: bool) -> String:
	var found := PackedStringArray()
	if rock["hard"]:
		found.append("stands 750 N")
	elif rock["broke"]:
		found.append("breaks at 750 N")
	var ohm := float(rock["resistance_ohm"])
	if ohm >= 0.0:
		found.append("insulates" if ohm >= 10000.0 else "conducts, %.0f ohm" % ohm if ohm < 100.0 else "conducts poorly, %.0f ohm" % ohm)
	var all := int(rock["done"]) + int(rock["left"])
	var line := "%s: %d of %d tests done." % [CrashSite.rock_name(rock["rock"]).trim_prefix("the ").capitalize(), int(rock["done"]), all]
	if not found.is_empty():
		line += " It %s." % " and ".join(found)
	if rock["needs_sample"]:
		if float(rock["stock_kg"]) >= 0.1:
			line += " It needs a new sample, and the cache has the rock."
		elif rock["fetching"] and team_on:
			line += " The mining team is asked for some."
		else:
			line += " It needs a new sample, and there is no such rock in the cache."
	return line

func _show_laboratory() -> void:
	var info: Dictionary = host.sim.get_laboratory() if host.sim.has_method("get_laboratory") else {}
	laboratory["box"].visible = not info.is_empty()
	if info.is_empty():
		return
	var any := false
	var left := 0
	for test in info["tests"]:
		var pick: CheckBox = laboratory["tests"][test["id"]]
		any = any or test["on"]
		left += int(test["due"]) if test["on"] else 0
		pick.set_pressed_no_signal(test["on"])
		pick.visible = test["possible"]
		pick.text = "%s (%d to do)" % [LAB_WORDS[test["id"]], int(test["due"])]
	laboratory["doing"].text = "Resting." if not info["working"] else String(info["status"]) if not String(info["status"]).is_empty() else "Loading the first sample."
	laboratory["orders"].text = "It loads each whole sample and runs the tests you tick, as you would by hand: the same circuits must be on, and it costs the same energy, plus 40 J a sample. %d tests to do, %d reports filed. Read them in Materials." % [left, int(info["reports"])]
	laboratory["cut"].set_pressed_no_signal(info["cut"])
	laboratory["fetch"].set_pressed_no_signal(info["fetch"])
	laboratory["project"].set_pressed_no_signal(info["project"])
	laboratory["needs"].visible = info["project"]
	if info["project"]:
		laboratory["needs"].text = needs_line(host.terminal.lab_needs())
	var team_on := bool(host.sim.get_team()["working"])
	laboratory["all"].visible = not (info["working"] and info["fetch"] and team_on)
	var lines: Array = info["rocks"].map(func(rock): return rock_line(rock, team_on)) if any else []
	laboratory["rocks"].text = "\n".join(lines)
	laboratory["rocks"].visible = not lines.is_empty()
	for rock in info["rocks"]:
		laboratory["doing"].text = laboratory["doing"].text.replace(rock["rock"], CrashSite.rock_name(rock["rock"]))
	laboratory["work"].text = "Stop the program" if info["working"] else "Start the program"
	laboratory["work"].disabled = not info["working"] and not any and not info["project"]
	laboratory["also"].text = "Untick a sample to keep it out of the program." if not info["samples"].is_empty() else "No whole sample on board."
	var seen := {}
	for sample in info["samples"]:
		var lot := String(sample["lot"])
		seen[lot] = true
		if not laboratory["rows"].has(lot):
			var pick := CheckBox.new()
			pick.text = lot
			pick.toggled.connect(func(on): host.sim.set_lab_kept(lot, not on); refresh())
			laboratory["list"].add_child(pick)
			laboratory["rows"][lot] = pick
		laboratory["rows"][lot].set_pressed_no_signal(not sample["kept"])
	for lot in laboratory["rows"].keys():
		if not seen.has(lot):
			laboratory["rows"][lot].queue_free()
			laboratory["rows"].erase(lot)

func _recycler_card() -> Dictionary:
	var box := PanelContainer.new()
	add_child(box)
	var inside := VBoxContainer.new()
	inside.add_theme_constant_override("separation", 6)
	box.add_child(inside)
	var title := Label.new()
	title.theme_type_variation = "HeadingLabel"
	title.text = "Recycler"
	inside.add_child(title)
	var card := {"box":box, "doing":_line(inside), "orders":_line(inside), "rows":{}}
	card["auto"] = CheckBox.new()
	card["auto"].text = "Take waste by itself: failed cells, failed parts and scrap"
	card["auto"].toggled.connect(recycle_waste)
	inside.add_child(card["auto"])
	card["also"] = _line(inside)
	card["list"] = HFlowContainer.new()
	inside.add_child(card["list"])
	box.hide()
	return card

func recycle_waste(on: bool) -> void:
	host.sim.set_recycler_automatic(on)
	message = "The recycler takes waste as it appears." if on else "The recycler takes only what you tick."
	refresh()

func recycle(on: bool, lot: String) -> void:
	message = ("On its list." if on else "Off its list.") if host.sim.order_recycling(lot, on) else "It cannot take that one."
	refresh()

func _show_recycler() -> void:
	var info: Dictionary = host.sim.get_recycler() if host.sim.has_method("get_recycler") else {}
	recycler["box"].visible = not info.is_empty()
	if info.is_empty():
		return
	var idle: bool = not info["automatic"] and int(info["queued"]) == 0 and String(info["lot"]).is_empty()
	var line := "Resting. Tick what it may take." if idle or String(info["status"]).is_empty() else String(info["status"])
	if info.has("share"):
		line += " %.0f%% done." % (100.0*float(info["share"]))
	recycler["doing"].text = line
	recycler["orders"].text = "%.0f%% of what goes in comes back as building rock, and the rest is dust. It counts for anything you build. Nobody can prove what it is, so it is no use for tests or upgrades.\nTaken so far: %.2f kg. Reclaimed rock in the cache: %.2f kg." % [100.0*float(info["yield"]), float(info["taken_kg"]), float(info["reclaimed_kg"])]
	recycler["auto"].set_pressed_no_signal(info["automatic"])
	recycler["also"].text = "Or choose for yourself. Whatever goes in is gone, but its test reports stay." if not info["items"].is_empty() else "Nothing on board that it could take."
	var seen := {}
	for item in info["items"]:
		var lot := String(item["lot"])
		seen[lot] = true
		if not recycler["rows"].has(lot):
			var pick := CheckBox.new()
			pick.toggled.connect(recycle.bind(lot))
			recycler["list"].add_child(pick)
			recycler["rows"][lot] = pick
		var row: CheckBox = recycler["rows"][lot]
		row.text = "%s from %s, %.0f g%s" % [String(item["kind"]).left(1).to_upper() + String(item["kind"]).substr(1), item["from"], 1000.0*float(item["kg"]), ", waste" if item["waste"] else ""]
		row.set_pressed_no_signal(item["queued"] or lot == String(info["lot"]))
	for lot in recycler["rows"].keys():
		if not seen.has(lot):
			recycler["rows"][lot].queue_free()
			recycler["rows"].erase(lot)

func _team_card() -> Dictionary:
	var box := PanelContainer.new()
	add_child(box)
	var inside := VBoxContainer.new()
	inside.add_theme_constant_override("separation", 6)
	box.add_child(inside)
	var title := Label.new()
	title.theme_type_variation = "HeadingLabel"
	title.text = "Mining team"
	inside.add_child(title)
	var card := {"box":box, "why":_line(inside), "members":{}, "wants":{}}
	card["why"].theme_type_variation = "MutedLabel"
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 12)
	inside.add_child(row)
	card["work"] = _button(row, toggle_team)
	for id in MINERS:
		var member := CheckBox.new()
		member.text = String(host.worker_view.NAMES[id])
		member.toggled.connect(join_team.bind(id))
		row.add_child(member)
		card["members"][id] = member
	card["list"] = HFlowContainer.new()
	card["list"].add_theme_constant_override("h_separation", 10)
	card["list"].add_theme_constant_override("v_separation", 10)
	inside.add_child(card["list"])
	box.hide()
	return card

func join_team(on: bool, id: String) -> void:
	if (id in host.sim.get_team()["members"]) == on:
		return
	# The team starts out knowing every stop the player has already used.
	for stop in host.terminal.recovery.miner_stops():
		host.sim.teach_team(stop[0], stop[1])
	host.sim.set_team_member(id, on)
	message = "The %s %s the mining team." % [String(host.worker_view.NAMES[id]).to_lower(), "is on" if on else "has left"]
	refresh()

func want_rock(at: int, rock: String) -> void:
	host.sim.set_team_want(rock, KEEP_ROCK[at])
	message = ""
	refresh()

func toggle_team() -> void:
	var on := not bool(host.sim.get_team()["working"])
	message = ("The team is on its way." if on else "The team stops and drives home.") if host.sim.set_team_working(on) else "The team could not start."
	refresh()

func _show_team(there: Array) -> void:
	var state: Dictionary = host.sim.get_team()
	var miners := MINERS.filter(func(id): return id in there)
	team["box"].visible = not miners.is_empty()
	if miners.is_empty():
		return
	for id in MINERS:
		team["members"][id].visible = id in miners
		team["members"][id].set_pressed_no_signal(id in state["members"])
	var rocks := {}
	for stop in host.terminal.recovery.miner_stops():
		rocks[stop[0]] = true
	for id in Array(state["known"]) + host.terminal.recovery.far_rocks():
		rocks[id] = true
	var in_order := rocks.keys()
	in_order.sort_custom(func(a, b): return a < b if a.contains("outcrop") == b.contains("outcrop") else a.contains("outcrop"))
	for rock in in_order:
		if not team["wants"].has(rock):
			team["wants"][rock] = _want_tile(rock)
	for rock in team["wants"]:
		var line: Dictionary = team["wants"][rock]
		line["box"].visible = rocks.has(rock)
		var want := float(state["want"].get(rock, 0.0))
		line["fill"].visible = want > 0.0
		line["fill"].value = clampf(float(state["stock"].get(rock, 0.0))/maxf(want, 0.001), 0.0, 1.0)
		line["pick"].select(nearest(KEEP_ROCK, float(state["want"].get(rock, 0.0))))
		line["name"].text = "%s, %s" % [Plain.place(rock, CrashSite.rock_name(rock).capitalize()), "used up today" if float(host.sim.get_outcrop(rock).get("remaining_kg", 1.0)) <= 1e-6 else "%.1f kg in store" % float(state["stock"].get(rock, 0.0))]
	var on := bool(state["working"])
	team["work"].text = "Stop the project" if on else "Start the project"
	team["work"].disabled = not on and not String(state["blocker"]).is_empty()
	team["why"].text = "One list for the whole team. Each one takes the rock you are shortest of, and moves on when a rock is used up for the day. " + ("They find their own way to any rock on this side of the rift." if host.terminal.recovery.has_rollers() else "Drive one of them to a new rock and press F there, and they all know the way. Track rollers from the fabricator take them to every rock on this side of the rift.") + ("" if on or String(state["blocker"]).is_empty() else "\n%s." % state["blocker"])

## One rock on the team's list: its picture, how much is in store, and how much to keep.
func _want_tile(rock: String) -> Dictionary:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", Look.box(Look.BASALT, 8, 7, 8))
	team["list"].add_child(box)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	box.add_child(column)
	var words := Look.text("", 13, Look.INK)
	words.custom_minimum_size = Vector2(158, 36)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(words)
	var picture := TextureRect.new()
	picture.texture = Pictures.of(rock, "heap")
	picture.custom_minimum_size = Vector2(158, 72)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	column.add_child(picture)
	var fill := ProgressBar.new()
	fill.show_percentage = false
	fill.max_value = 1.0
	fill.custom_minimum_size.y = 6
	column.add_child(fill)
	var pick := OptionButton.new()
	pick.fit_to_longest_item = false
	pick.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	pick.custom_minimum_size.x = 120
	for kg in KEEP_ROCK:
		pick.add_item("None" if kg <= 0.0 else "Keep %.0f kg" % kg)
	pick.item_selected.connect(want_rock.bind(rock))
	column.add_child(pick)
	return {"box":box, "pick":pick, "name":words, "fill":fill}

func _button(row: Node, action: Callable) -> Button:
	var button := Button.new()
	button.pressed.connect(action)
	row.add_child(button)
	return button

func _choice(parent: Node, caption: String, lines: Array, changed: Callable) -> OptionButton:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := Label.new()
	label.text = caption
	label.custom_minimum_size.x = 220
	row.add_child(label)
	var pick := OptionButton.new()
	pick.fit_to_longest_item = false
	pick.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	pick.custom_minimum_size.x = 120
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for line in lines:
		pick.add_item(line)
	pick.item_selected.connect(changed)
	row.add_child(pick)
	return pick

static func keep_text(id: String, kg: float) -> String:
	if kg <= 0.0:
		return "As much as fits"
	return ("%.1f kg of gas in the jar" if id == TENDER else "%.0f kg of its rock in the cache") % kg

## The choice nearest to what native holds, so an order from an older or newer game still shows.
static func nearest(choices: Array, value: float) -> int:
	var best := 0
	for i in range(choices.size()):
		if absf(choices[i] - value) < absf(choices[best] - value):
			best = i
	return best

func give(id: String) -> void:
	var card: Dictionary = cards[id]
	var kg := 0.0
	if card.has("keep"):
		kg = (KEEP_GAS if id == TENDER else KEEP_ROCK)[card["keep"].selected]
	var stop: bool = card.has("then") and card["then"].selected == 1 and kg > 0.0
	var leave: float = LEAVE[card["leave"].selected] if card.has("leave") else LEAVE[0]
	message = "Orders given to the %s." % String(host.worker_view.NAMES[id]).to_lower() if host.sim.set_worker_orders(id, kg, stop, leave) else "Those orders were refused."
	refresh()

func toggle_work(id: String) -> void:
	if id == FLYER:
		var out := bool(host.sim.get_flyer()["ordered"])
		message = ("The flyer is on its way home." if out else "The flyer searches the basin and comes home by itself.") if (host.sim.recall_flyer() if out else host.sim.send_flyer()) else String(host.sim.get_flyer()["search_blocker"]) + "."
		refresh()
		return
	var panel = host.terminal.recovery
	match id:
		TENDER:
			panel.order_tender()
		"crash-bot-01":
			panel.toggle_bot_work()
		"crash-bot-02":
			panel.toggle_bot2_work()
		_:
			panel.toggle_scout()
	message = panel.message
	refresh()

func next_rock(id: String) -> void:
	var panel = host.terminal.recovery
	if id == TENDER:
		panel.next_tender_rock()
		message = ""
	else:
		panel.toggle_bot_target()
		message = panel.message
	refresh()

## With track rollers a miner goes to any rock you know this side of the rift.
func send_to(id: String, rock: String) -> void:
	if rock == host.terminal.recovery.digs_at(id) and host.sim.get_bot(id)["working"]:
		return
	message = host.terminal.recovery.send_miner(id, rock)
	refresh()

func _show_place(id: String, card: Dictionary, teamed: bool) -> void:
	var pick: OptionButton = card["place"]
	var on: bool = host.terminal.recovery.has_rollers() and not teamed
	pick.get_parent().visible = on
	if not on:
		return
	var goes: String = host.terminal.recovery.digs_at(id)
	var rocks: Array = host.terminal.recovery.minable()
	if not goes in rocks:
		rocks.append(goes)
	if card["places"] != rocks:
		card["places"] = rocks
		pick.clear()
		for rock in rocks:
			pick.add_item("")
	for i in rocks.size():
		var gone := float(host.sim.get_outcrop(rocks[i]).get("remaining_kg", 0.0)) <= 1e-9
		pick.set_item_text(i, CrashSite.rock_name(rocks[i]).capitalize() + (", used up today" if gone else ""))
		pick.set_item_disabled(i, gone)
	pick.select(rocks.find(goes))

func take_controls(id: String) -> void:
	var why: String = host.worker_view.blocker(id)
	if not why.is_empty():
		message = why + "."
	elif not host.worker_view.take(id):
		message = "Its controls did not answer."
	else:
		message = ""
	refresh()

## OPS-02: explicit idempotent rest order for a single native freight slot.
func _factory_operation(enabled: bool) -> void:
	message = command_factory(host.sim, enabled)
	refresh()
	operations.show_command_result(message)

static func command_factory(sim: Object, enabled: bool) -> String:
	if not sim.get_departure().get("in_orbit", false):
		return "Factory orders require orbit."
	var factory: Dictionary = sim.get_works().get("factory", {})
	if not factory.get("built", false) or not factory.has("working"):
		return "Build the factory hall first."
	if bool(factory["working"]) == enabled:
		return "Factory already follows this order."
	sim.set_factory_working(enabled)
	if bool(sim.get_works().get("factory", {}).get("working", not enabled)) != enabled:
		return "Native factory order not confirmed."
	return "Factory automation enabled." if enabled else "Factory paused. Freighters retain their last orders."

func _mining_operation(priority: String) -> void:
	message = command_mining(host.sim, priority)
	refresh()
	operations.show_command_result(message)

static func command_mining(sim: Object, priority: String) -> String:
	if priority not in DIG_FOR:
		return "Unsupported mining priority."
	if not sim.get_departure().get("in_orbit", false):
		return "Mining orders require orbit."
	if not sim.get_dock().get("done", false):
		return "Complete the orbital dock first."
	var info: Dictionary = sim.get_works()
	if not info.has("order"):
		return "Mining order status unavailable."
	if String(info["order"]) == priority:
		return "Mining fleet already follows this priority."
	var receipt := OperationsLink.execute_local_mining(sim, priority)
	if receipt.get("state") != "accepted":
		return "Mining order %s: %s" % [String(receipt.get("state", "unknown")), String(receipt.get("reason", "No native receipt"))]
	return "Mining priority accepted: %s." % {"both":"ice and iron", "ice":"ice first", "iron":"iron first"}[priority]

func _survey_operation(enabled: bool) -> void:
	message = command_survey(host.sim, enabled)
	refresh()
	operations.show_command_result(message)

static func command_survey(sim: Object, enabled: bool) -> String:
	if not sim.get_departure().get("in_orbit", false):
		return "Survey orders require orbit."
	var info: Dictionary = sim.get_works()
	if info.get("probes", []).is_empty():
		return "Build a survey probe first."
	if not info.has("surveying"):
		return "Survey status unavailable."
	if bool(info["surveying"]) == enabled:
		return "Survey fleet already follows this order."
	if enabled and info.get("all_seen", false):
		return "All local targets have been surveyed."
	sim.order_survey(enabled)
	if bool(sim.get_works().get("surveying", not enabled)) != enabled:
		return "Native survey order refused."
	return "Survey fleet enabled." if enabled else "Survey fleet paused. Probes finish their current journeys."

func _rest_operation(asset_id: String) -> void:
	message = rest_freighter(host.sim, asset_id)
	refresh()
	operations.show_command_result(message)

func _route_operation(asset_id: String, destination: int) -> void:
	message = command_freighter(host.sim, asset_id, destination)
	refresh()
	operations.show_command_result(message)

static func rest_freighter(sim: Object, asset_id: String) -> String:
	return command_freighter(sim, asset_id, -1)

static func command_freighter(sim: Object, asset_id: String, destination: int) -> String:
	if not asset_id.begins_with("freighter:"):
		return "Select a freighter."
	var slot := asset_id.trim_prefix("freighter:")
	if not slot.is_valid_int() or str(int(slot)) != slot:
		return "Invalid freighter slot."
	var index := int(slot)
	if not sim.get_departure().get("in_orbit", false):
		return "Freight orders require orbit."
	var info: Dictionary = sim.get_works()
	var fleet: Array = info.get("freighters", [])
	if index < 0 or index >= fleet.size():
		return "Freighter no longer available."
	if info.get("factory", {}).get("working", false):
		return "Pause the factory before changing its freight orders."
	var bodies: Array = info.get("bodies", [])
	if destination < -1 or destination >= bodies.size():
		return "Destination no longer available."
	if destination >= 0 and not bodies[destination].get("seen", false):
		return "Survey this destination before assigning freight."
	if int(fleet[index].get("bound", -2)) == destination:
		return "Already assigned to this destination."
	if not sim.order_freight(index, destination):
		return "Native freight order refused."
	return "Rest order accepted. The freighter finishes its current trip, then rests." if destination == -1 else "Freight route accepted."

## Jump to the existing order card without issuing a command.
func _show_operation_controls(card: String) -> void:
	var target: Control = null
	match card:
		"works": target = works.get("box")
		"builder": target = builder.get("box")
		"hauler": target = hauler.get("box")
		"legacy": target = old_body.get("box")
	if is_instance_valid(target) and target.is_visible_in_tree() and host.terminal.module_scroll != null:
		host.terminal.module_scroll.ensure_control_visible(target)

func refresh() -> void:
	if status == null or host.worker_view == null:
		return
	var there: Array = host.worker_view.built()
	var any := not there.is_empty()
	intro.text = "Give workers standing orders or select Remote control from wherever the probe is parked. W/A/S/D drive, F assigns a rock, Q switches workers, and E returns to the probe. The probe eye must be online; there is no need to approach each worker." if any else "Nobody works for you yet. The first one is a mining bot: build the cache and the research station in Recovery, and it can be built there."
	var orbital: bool = host.terminal.recovery.departure_info().get("in_orbit", false)
	heading.text = "Fleet / operations" if orbital else "Workers / remote control"
	var snapshot := OperationsModel.capture(host.sim) if orbital else {}
	if not snapshot.is_empty():
		snapshot["logistics"] = logistics_options(host.sim.get_dock(), host.sim.get_hauler(), host.free_flight.whole())
		snapshot["communications"] = OperationsLink.family_status(host.free_flight.family)
	operations.present(snapshot)
	if orbital:
		intro.text = "Inspect your assets and choose what to mine, survey or carry using the existing order controls below."
	status.text = message
	status.visible = not message.is_empty()
	_show_old_body()
	_show_hauler()
	_show_builder()
	_show_works()
	_show_team(there)
	_show_laboratory()
	_show_recycler()
	for id in cards:
		cards[id]["box"].visible = id in there
		if id in there:
			_show(id, cards[id])
	# Nothing else in the game says that this one exists.
	next_one.visible = not FLYER in there and TENDER in there and host.terminal.recovery.part_wanted(FLYER_PART)
	next_one.text = "One more could work for you: a flyer that finds rocks from the air, on both sides of the rift. Cast it from 8 kg of the wreck's metal in Recovery, under Salvage."

## The flyer lives on gas, not on a battery, and has one job of its own: to look.
func _show_flyer(card: Dictionary) -> void:
	var info: Dictionary = host.sim.get_flyer()
	card["doing"].text = "%s\nTank %.0f%% full, %.2f of %.1f kg." % [info["status"], 100.0*float(info["gas_kg"])/float(info["gas_max_kg"]), float(info["gas_kg"]), float(info["gas_max_kg"])]
	card["portrait"].store_sign = "gas"
	card["portrait"].show_state(bool(info["ordered"]), float(info["gas_kg"])/float(info["gas_max_kg"]), "%.2f of %.1f kg gas" % [float(info["gas_kg"]), float(info["gas_max_kg"])], -1.0, "")
	card["orders"].text = "It fills up from the furnace jar, flies over the whole basin, the far side of the rift too, and names every rock it sees. Or take its controls and fly it yourself."
	card["work"].text = "Call it home" if info["ordered"] else "Search the basin"
	var blocker: String = host.worker_view.blocker(FLYER)
	card["wheel"].disabled = not blocker.is_empty()
	card["wheel"].tooltip_text = blocker
	card["link"].text = remote_status(blocker)

func _show(id: String, card: Dictionary) -> void:
	if id == FLYER:
		_show_flyer(card)
		return
	var panel = host.terminal.recovery
	var orders: Dictionary = host.sim.get_worker_orders(id)
	var info: Dictionary = host.sim.get_tender(0) if id == TENDER else host.sim.get_bot(id)
	var working := bool(info["working"])
	var full: float = info["battery_max_j"] if id == TENDER else info["battery_capacity_j"]
	var room: float = info["cargo_max_kg"] if id == TENDER else info["cargo_capacity_kg"]
	card["doing"].text = "%s\nBattery %.0f%%. Carrying %.1f of %.1f kg." % [info["status"] if not String(info["status"]).is_empty() else "Parked.", 100.0*float(info["battery_j"])/full, float(info["cargo_kg"]), room]
	card["portrait"].show_state(working, float(info["battery_j"])/full, "Battery %.0f%%" % (100.0*float(info["battery_j"])/full), float(info["cargo_kg"])/maxf(room, 0.001) if room > 0.0 else -1.0, "%.1f of %.1f kg" % [float(info["cargo_kg"]), room])
	# A rock that ran out stops its miner for good, so say what comes next.
	if not working and id != TENDER and String(info["status"]).contains("exhausted"):
		card["doing"].text += "\nMore comes loose at daybreak. To go on now, send it to another rock, or take its controls and show it one."
	card["orders"].text = summary(id, orders, String(info["rock"] if id == TENDER else info["outcrop_id"]))
	# On the team, the list and the team's own button stand in for these.
	var squad: Dictionary = host.sim.get_team()
	var teamed: bool = id in squad["members"] and bool(squad["working"])
	card["work"].visible = not teamed
	for row in ["keep", "then"]:
		if card.has(row):
			card[row].get_parent().visible = not teamed
	if teamed:
		card["orders"].text = "On the mining team, now at %s." % CrashSite.rock_name(String(info["outcrop_id"]))
	var work: Button = card["work"]
	work.text = "Stop work" if working else "Start work"
	work.disabled = false
	work.tooltip_text = ""
	var rock: Button = card["rock"]
	if id == TENDER:
		var rocks: Array = host.sim.get_tender_rocks() if not working else []
		var aim: String = panel.tender_target(info, rocks) if not working else ""
		work.text = "Call it home" if working else "Send it to %s" % CrashSite.rock_name(aim) if not aim.is_empty() else "No crag in range"
		work.disabled = not working and aim.is_empty()
		rock.visible = rocks.size() > 1
		rock.text = "Choose another crag"
	elif id == CrashSite.BOT["id"]:
		var other: Array = panel.bot_other_target()
		rock.visible = not other.is_empty() and not teamed
		if rock.visible:
			rock.text = "Send it to %s" % CrashSite.rock_name(other[0])
			rock.tooltip_text = host.sim.get_bot_target_blocker(id, other[0], other[1])
			rock.disabled = not rock.tooltip_text.is_empty()
	else:
		rock.hide()
	if card.has("place"):
		_show_place(id, card, teamed)
		if card["place"].get_parent().visible:
			rock.hide()
	if card.has("keep"):
		card["keep"].select(nearest(KEEP_GAS if id == TENDER else KEEP_ROCK, float(orders["keep_kg"])))
		for i in range(1, card["keep"].item_count):
			card["keep"].set_item_disabled(i, (KEEP_GAS if id == TENDER else KEEP_ROCK)[i] > float(orders["stock_max_kg"]) + 1e-6)
		card["then"].select(int(orders["stop_when_met"]))
		card["then"].disabled = float(orders["keep_kg"]) <= 0.0
	if card.has("leave"):
		card["leave"].select(nearest(LEAVE, float(orders["probe_reserve_j"])))
	var why: String = host.worker_view.blocker(id)
	card["wheel"].disabled = not why.is_empty()
	card["wheel"].tooltip_text = why
	card["link"].text = remote_status(why)

## Show blockers without requiring a hover, including on small screens.
static func remote_status(blocker: String) -> String:
	return "Remote control ready — no travel required." if blocker.is_empty() else "Remote control unavailable: " + blocker

## The orders in one sentence, as you would say them.
static func summary(id: String, orders: Dictionary, rock: String) -> String:
	var where := CrashSite.rock_name(rock) if not rock.is_empty() else "no rock yet"
	var keep := float(orders["keep_kg"])
	if id == CrashSite.SCOUT["id"]:
		return "Orders: survey its next site and bring back a core."
	if id == TENDER:
		var gas := "until the jar is full" if keep <= 0.0 else "until %.1f kg of gas waits in the jar, then %s" % [keep, "stop" if orders["stop_when_met"] else "rest until you collect it"]
		return "Orders: bake rock from %s %s. Now in the jar: %.2f kg." % [where, gas, float(orders["stock_kg"])]
	var rocks := "until the cache is full" if keep <= 0.0 else "until the cache holds %.0f kg of it, then %s" % [keep, "stop" if orders["stop_when_met"] else "rest and top it up"]
	return "Orders: mine %s %s. In the cache now: %.1f kg of it." % [where, rocks, float(orders["stock_kg"])]

func _production_operation(kind: String, body: int, count: int) -> void:
	message = command_production(host.sim, kind, body, count)
	refresh()
	operations.show_command_result(message)

static func command_production(sim: Object, kind: String, body: int, count: int) -> String:
	if not sim.get_departure().get("in_orbit", false):
		return "Production orders require orbit."
	var info: Dictionary = sim.get_works()
	var factory: Dictionary = info.get("factory", {})
	if not factory.get("built", false):
		return "Build the factory hall first."
	var keys := {"digger":"diggers", "survey":"probes", "silo":"silos"}
	var limits := {"digger":3, "survey":2, "silo":4, "freighter":int(info.get("freighters_most", 8))}
	if not limits.has(kind) or count < 0 or count > int(limits[kind]):
		return "Unsupported production target."
	var current: int
	if kind == "freighter":
		var bodies: Array = info.get("bodies", [])
		var routes: Array = factory.get("routes", [])
		if body < 0 or body >= bodies.size() or body >= routes.size() or not bodies[body].get("seen", false):
			return "Select a surveyed freight destination."
		current = int(routes[body])
	else:
		if body != -1 or not factory.has(keys[kind]):
			return "Production target unavailable."
		current = int(factory[keys[kind]])
	if current == count:
		return "Production target already assigned."
	if not sim.order_factory(kind, body, count):
		return "Native production order refused; check factory capacity."
	var updated: Dictionary = sim.get_works()["factory"]
	var actual: int = int(updated["routes"][body]) if kind == "freighter" else int(updated[keys[kind]])
	return "Production target accepted." if actual == count else "Production target not confirmed."

static func logistics_options(dock: Dictionary, haul_info: Dictionary, whole: bool) -> Dictionary:
	var result := {}
	if not dock.is_empty() and not dock.get("done", false):
		result["build"] = {"label":"Stop after this piece" if dock.get("working", false) else "Build the dock" if dock.get("builder", false) else "Make a builder","blocker":"" if dock.get("working", false) else String(dock.get("blocker", "Status unavailable"))}
	if not haul_info.is_empty():
		if haul_info.get("ordered", false):
			result["recall"] = {"label":"Finish hauling and rest","blocker":""}
		else:
			result["gas"] = {"label":"Send for gas","blocker":String(haul_info.get("gas_blocker", "Status unavailable"))}
			if whole:
				result["rock"] = {"label":"Mine the rock","blocker":String(haul_info.get("rock_blocker", "Status unavailable"))}
			if float(haul_info.get("weld_share", 1.0)) <= 0.0:
				result["plates"] = {"label":"Send for hull plates","blocker":String(haul_info.get("blocker", "Status unavailable"))}
	return result

func _logistics_operation(action: String, repeat: bool) -> void:
	if not host.sim.get_departure().get("in_orbit", false):
		return
	var options := logistics_options(host.sim.get_dock(), host.sim.get_hauler(), host.free_flight.whole())
	if not options.has(action) or not String(options[action]["blocker"]).is_empty():
		message = "Logistics order unavailable."
	elif action == "build":
		host.order_dock()
		message = host.last_command
	elif action == "recall":
		host.sim.recall_hauler()
		message = "Hauler recall requested; current trip may finish."
	else:
		host.send_hauler(action, repeat)
		message = host.last_command
	refresh()
	operations.show_command_result(message)
