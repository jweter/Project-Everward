extends RefCounted
## Watching time pass (docs/TIME_LAPSE_MK1.md). The probe idles and the eye
## opens for a frame now and then, so a day goes by in seconds. The simulation
## still runs every one of its own steps; only the wait is shorter.
const CrashSite = preload("res://earned_eye/crash_site.gd")
const RATE := 60.0
const HAUL_RATE := 150.0   # the gas for a launch takes many days: one passes in four seconds
const LONG_WAIT_S := 4.0   # a wait still going after this many seconds on screen goes faster and faster
const LONGEST_RATE := 600.0   # a wait of hours that is still going after VERY_LONG_S on screen
const VERY_LONG_S := 10.0
const VERY_LONG_GAIN := 40.0
const LONG_WAIT_GAIN := 30.0   # times faster, more each second, up to HAUL_RATE
const RAMP := 1.2          # seconds to reach full speed
const EYE_W := 3.0         # 50 W optics, open about one second in seventeen
const RESERVE_J := 5000.0  # wake before the battery is really empty

var host: Node
var active := false
var rate := 1.0
var shown_s := 0.0
var loads: PackedFloat64Array
var below_target := false
var baking := false
var tending := false
var metal := false
## Waiting for daylight because the next step (docs/BASIN_SURVEY.md) needs it.
var for_light := false
var wants_light := false
## Rock the next build is waiting for the mining bot to bring, 0 when none.
var rock_kg := 0.0
## The outcrop that rock must come from, "" when any will do.
var rock := ""
## Kilograms of gas wanted in the tender's jar, 0 when nothing waits for it.
var gas_kg := 0.0
## Waiting for the gas and then the light for the launch (docs/DEPARTURE_MK1.md).
var for_launch := false
## Waiting for the survey bot, or the mining bot, to come home.
var scout_out := false
var bot_returning := false
var bot_unloading := false
## In orbit: the hauler's trip, or the weld (docs/HAULER_MK1.md).
var hauling := false
var welding := false

func setup(owner: Node) -> void:
	host = owner

func furnace_baking() -> bool:
	if not host.sim.has_method("get_furnace"):
		return false
	if metal_melting():
		return true
	var load_now: Dictionary = host.sim.get_furnace(0).get("load", {})
	return not load_now.is_empty() and not bool(load_now.get("done", false))

func metal_melting() -> bool:
	return host.sim.has_method("get_salvage") and not bool(host.sim.get_salvage(0).get("melt", {"done":true})["done"])

## The tender reloads by itself, so there is nothing to stop for until it cannot go on.
func tender_busy() -> bool:
	if not host.sim.has_method("get_tender"):
		return false
	var bot: Dictionary = host.sim.get_tender(0)
	return bool(bot.get("working", false)) and not bool(bot.get("jar_full", false))

func target_j() -> float:
	return host.terminal.recovery.recharge_target_fraction*host.sim.get_energy_capacity_j()

## What a sleep would ruin: it cuts the power that the work is living on.
func spoils() -> String:
	if not String(host.sim.get_flight_core().get("cutting", "")).is_empty():
		return "Wait for the arm to finish its cut."
	if CrashSite.rock_ids().any(func(rock): return host.sim.get_bulk_degas(rock).get("baking", false)):
		return "Wait for the rock to finish baking."
	return "Wait for the scan to finish." if host.sim.is_scanning() else ""

## Empty when time can be let go, otherwise what to finish first.
func blocker() -> String:
	if not host.eye_online:
		return "Turn the optics on first."
	if host.probe_moving():
		return "Stop the probe first."
	if not host.sim.get_outcrop_job().is_empty():
		return "Finish the current job first."
	# Letting time go puts the probe to sleep, and that would ruin either one.
	var ruined := spoils()
	if not ruined.is_empty():
		return ruined
	if host.sim.get_stored_energy_j() <= 2.0*RESERVE_J:
		return "The battery is too low to watch. Hibernate instead."
	return ""

## A battery this close to its target is not what the player is waiting for.
const WORTH_CHARGING := 0.05
## Slow enough to watch the hauler go over to the rock and back.
const DIG_RATE := 40.0
var digging := false
var trips := 0
var building := false
var wants_builder := false
var first_dig := false
## The finished dock at work (docs/DOCK_WORKS_MK1.md).
var making := ""
var wanting := ""
var freighting := false     # a freighter is on its way
var loads_home := 0
var listing := false         # the factory works down its list
var surveying := false
var studying := ""        # a program of the control center (docs/CONTROL_CENTER_MK1.md)
var towing := ""          # the tug alone brings this module to its place (docs/STATION_MODULES_MK1.md)
var asked := ""           # the player waits for enough iron or gas for this: "center" or a program
var seen := 0
var growing := false      # the dock builds the first child
var child_name := ""
var voyaging := false     # the whole probe is on its way (docs/VOYAGE_MK1.md)
var listening := false    # those who left may write (docs/FAR_FAMILY_MK1.md)
var heard := 0
var relief := false       # it waits for gas from the dock
var yarding := ""         # what the shipyard works towards (docs/SHIPYARD_MK1.md)
var short := false        # of gas or iron for the living world (docs/LIVING_WORLD_MK1.md)
## Until there is enough for a level of the control center, or for a step of one of its programs.
func start_for(what: String) -> bool:
	asked = ""
	if not start():
		return false
	asked = what
	star = _star()
	heat = _heat()
	list = _list()
	great = _great()
	return true

## What the player waits for at the star (docs/STAR_SWARM_MK1.md): a seed made, one arrived, a stone used up.
var star: Array = []
func _star() -> Array:
	var far: Dictionary = host.swarm_desk.swarm() if host.get("swarm_desk") != null else {}
	if far.is_empty():
		return []
	return [far["seed"], far["stones"].filter(func(s): return s["sent"] and float(s["way_share"]) >= 1.0).size(), far["stones"].filter(func(s): return s.get("done", false)).size(), int(far.get("lens", {}).get("rings", 0))]

## Stones where the yards are too hot and nothing is done about it (docs/STAR_HEAT_MK1.md).
var heat := 0
func _heat() -> int:
	var far: Dictionary = host.swarm_desk.swarm() if host.get("swarm_desk") != null else {}
	return far.get("stones", []).filter(func(s): return s.get("hot", false) and s["copying"] and not s["finning"]).size()

## And at a great ship (docs/GREAT_SHIPS_MK1.md): a heart made, one there, all that was asked for built, one come home.
var great: Array = []
func _great() -> Array:
	var yard: Dictionary = host.great_desk.great() if host.get("great_desk") != null else {}
	if yard.is_empty():
		return []
	return [yard["heart"], yard["ships"].filter(func(s): return float(s["way_s"]) <= 0.0).size(), yard["ships"].filter(func(s): return s["orders"].is_empty()).size(), yard["ships"].filter(func(s): return s["home"]).size()]

## And for the build list (docs/BUILD_LIST_MK1.md): what is left, and whether it needs the player.
var list: Dictionary = {}
func _list() -> Dictionary:
	var works: Dictionary = host.sim.get_works()
	if not works.has("build_list"):
		return {}
	return {"left":works["build_list"]["items"].size(), "making":String(works["making"]), "adrift":String(works["station"]["adrift"]) != "" and float(works["station"]["tow_share"]) < 0.0, "says":host.plan_desk.doing(works)}

func _still_short(what: String) -> bool:
	var works: Dictionary = host.sim.get_works()
	if what == "center":
		return not String(works["center_blocker"]).is_empty()
	if what == "seed":
		return not String(works["station"]["sun"]["swarm"]["blocker"]).is_empty()
	if what == "heart":
		return not String(works["station"]["sun"]["great"]["blocker"]).is_empty()
	if what in works["station"]["blockers"]:
		return not String(works["station"]["blockers"][what]).is_empty()
	return works["center"]["programs"].any(func(p): return p["id"] == what and not String(p["blocker"]).is_empty())

func start() -> bool:
	var why := blocker()
	if why.is_empty():
		var advice: Dictionary = host.terminal.guidance_state()
		rock_kg = float(advice.get("rock_kg", 0.0))
		rock = String(advice.get("rock", ""))
		gas_kg = float(advice.get("gas_kg", 0.0))
		scout_out = advice.get("scout_out", false)
		bot_returning = advice.get("bot_returning", false)
		bot_unloading = advice.get("bot_unloading", false)
		wants_light = advice.get("for_light", false)
		for_launch = advice.get("for_launch", false)
		var hauler: Dictionary = host.sim.get_hauler() if host.sim.has_method("get_hauler") else {}
		hauling = hauler.get("ordered", false)
		digging = hauling and String(hauler["cargo"]) == "rock"
		trips = int(hauler.get("trips", 0))
		var plan: Dictionary = host.sim.get_dock() if host.sim.has_method("get_dock") else {}
		building = plan.get("working", false)
		wants_builder = not plan.is_empty() and not plan["builder"] and String(plan["blocker"]) != ""
		first_dig = float(hauler.get("iron_kg", 0.0)) < 1.0
		making = ""
		studying = ""
		towing = ""
		asked = ""
		listing = false
		wanting = ""
		yarding = ""
		var way: Dictionary = host.sim.get_voyage() if host.sim.has_method("get_voyage") else {}
		voyaging = way.get("under_way", false)
		relief = float(way.get("relief_s", 0.0)) > 0.0
		if voyaging and _sight_in_s() <= 5.0:
			host.last_command = "You are nearly there."
			return false
		short = _short_of_world()
		surveying = false
		freighting = false
		growing = false
		listening = host.free_flight != null and host.free_flight.news_coming() and not host.free_flight.away()
		heard = int(host.free_flight.family.get("heard", 0)) if listening else 0
		if plan.get("done", false) and host.sim.has_method("get_works"):
			var works: Dictionary = host.sim.get_works()
			making = works["making"]
			towing = String(works["station"]["adrift"]) if float(works["station"]["tow_share"]) >= 0.0 else ""
			studying = works["center"]["study"] if not works["center"]["keeps"] else ""
			# A factory with work on its list makes one thing after the other: T goes on to the end.
			listing = bool(works["factory"]["working"]) and String(works["factory"]["missing"]) != "" and String(works["factory"]["waits_for"]).find(" first") < 0
			wanting = host.free_flight.next_work() if not host.free_flight.work_blocker().is_empty() else ""
			surveying = works["probes"].any(func(p): return int(p["to"]) >= 0) or works["surveying"] and not works["all_seen"]
			seen = int(works["seen"])
			loads_home = _loads(works)
			freighting = works["freighters"].any(func(f): return int(f["bound"]) >= 0 or f["leg"] != "home")
			var child: Dictionary = host.sim.get_successor() if host.sim.has_method("get_successor") else {}
			growing = child.get("begun", false) and not child["whole"]
			yarding = _yard_order()
			child_name = String(child.get("name", ""))
			host.sim.keep_station(true)
		welding = float(hauler.get("weld_share", 0.0)) > 0.0 and not hauler.get("welded", false)
		loads = host.sim.get_power_allocations()
		host.hibernate()
		why = host.terminal.recovery.recharge_blocker()
		if why == "Battery reserve is full.":
			why = ""
		if not why.is_empty():
			restore()
	if not why.is_empty():
		host.last_command = "Time-lapse: "+why
		return false
	host.sim.allocate_power(0, EYE_W)
	active = true
	rate = 1.0
	shown_s = 0.0
	below_target = host.sim.get_stored_energy_j() < target_j()-WORTH_CHARGING*host.sim.get_energy_capacity_j()
	tending = tender_busy()
	# The tender waits while metal melts, so that is what to watch for.
	metal = metal_melting()
	tending = tending and not metal
	baking = furnace_baking() and not tending
	for_light = too_dark() and (wants_light or not host.terminal.first_outing(host.survival_energy()).is_empty())
	host.last_command = ""
	return true

## The native survey refuses to look round below this light (kSurveyMinIrradiance).
const SURVEY_LIGHT := 150.0
func too_dark() -> bool:
	return float(host.survival_energy().get("irradiance_w_m2", 0.0)) < SURVEY_LIGHT

func cached_kg() -> float:
	if not rock.is_empty():
		return host.terminal.rock_in_cache(rock)
	return float(host.terminal.recovery.cache_info().get("stored_kg", 0.0))

func restore() -> void:
	for circuit in range(loads.size()):
		host.sim.allocate_power(circuit, loads[circuit])

func stop(why: String) -> void:
	if not active:
		return
	active = false
	asked = ""
	if host.sim.has_method("keep_station"):
		host.sim.keep_station(false)
	restore()
	host.last_command = why

## What is paid for, and then what is ordered after it.
func _yard_order() -> String:
	var yard: Dictionary = host.sim.get_yard() if host.sim.has_method("get_yard") else {}
	if yard.is_empty():
		return ""
	if String(yard["making"]) != "" or String(yard["next"]) != "":
		return String(yard["making"]) if String(yard["making"]) != "" else String(yard["next"])
	var berth: Dictionary = host.sim.get_berth() if host.sim.has_method("get_berth") else {}
	var swarm: Dictionary = host.sim.get_swarm() if host.sim.has_method("get_swarm") else {}
	return "swarm" if not swarm.is_empty() and not swarm["ready"] else "berth" if not berth.is_empty() and not berth["ready"] else ""

func _short_of_world() -> bool:
	var it: Dictionary = host.sim.get_living_world() if host.sim.has_method("get_living_world") else {}
	var why := String(it.get("blocker", ""))
	if why.begins_with("It takes") or why.begins_with("The lander takes"):
		return true
	# The same for one of those found in the sky, if there is none that it is enough for.
	var others: Dictionary = host.sim.get_new_worlds() if host.sim.has_method("get_new_worlds") else {}
	var lacks := false
	for i in range(int(others.get("found", 0))):
		var w: Dictionary = host.sim.get_new_world(i)
		if int(w["visits"]) == 0:
			if String(w["blocker"]).is_empty():
				return false
			lacks = lacks or String(w["blocker"]).begins_with("It takes") or String(w["blocker"]).begins_with("The lander takes")
	return lacks

func _no_longer_wanting() -> bool:
	return String((host.sim.get_successor() if wanting == "wake" else host.sim.get_works())[wanting + "_blocker"]).is_empty()

static func _loads(works: Dictionary) -> int:
	return works["bodies"].reduce(func(sum, b): return sum + int(b["loads"]), 0)

## Seconds until the place it is bound for comes into view.
func _sight_in_s() -> float:
	var way: Dictionary = host.sim.get_voyage()
	return float(way["left_s"]) - float(way["seen_s"])

func top_rate() -> float:
	if voyaging or relief or asked in ["sun", "list", "great"]:
		return HAUL_RATE
	if yarding != "" and towing == "" and not digging and making == "" and wanting == "":
		return minf(ceiling, minf(HAUL_RATE + shown_s*VERY_LONG_GAIN, LONGEST_RATE))
	if listing or short or making in ["center", "foundry", "laboratory", "hangar", "observatory", "receiver", "seed", "heart"] or towing != "" and making == "":
		return HAUL_RATE
	if listening and asked == "" and not (digging or building or growing or making != "" or wanting != ""):
		return minf(ceiling, minf(HAUL_RATE + shown_s*VERY_LONG_GAIN, LONGEST_RATE))
	if digging or building or making != "" or wanting != "":
		return DIG_RATE
	if surveying or freighting or growing or studying != "" or asked != "":
		return HAUL_RATE
	var usual := minf(HAUL_RATE+shown_s*VERY_LONG_GAIN, LONGEST_RATE) if for_launch and gas_kg > 0.0 else clampf(RATE+(shown_s-LONG_WAIT_S)*LONG_WAIT_GAIN, RATE, HAUL_RATE)
	return minf(ceiling, maxf(usual, minf(HAUL_RATE+(shown_s-VERY_LONG_S)*VERY_LONG_GAIN, LONGEST_RATE)))

## The simulation takes every step, so more speed is more work. A computer that
## needs over half its time for that gets less speed, never a stuttering picture.
var ceiling := LONGEST_RATE
func pace_to_machine(cost_s: float, frame_s: float) -> void:
	if cost_s > 0.5*frame_s:
		ceiling = maxf(RATE, ceiling*0.9)
	elif cost_s < 0.35*frame_s:
		ceiling = minf(LONGEST_RATE, ceiling*1.02)

## One screen frame. False when the simulation refuses to advance.
func step(delta: float) -> bool:
	shown_s += delta
	rate = minf(top_rate(), rate+(RATE-1.0)*delta/RAMP)
	var most := minf(delta, 0.1)*rate
	if voyaging:      # never past the first sight of it
		most = minf(most, maxf(_sight_in_s(), 0.02))
	if not host.sim.advance_ticks(int(round(most*1_000_000.0))):
		return false
	var energy: float = host.sim.get_stored_energy_j()
	if voyaging or relief:
		if voyaging and _sight_in_s() <= 0.05:
			stop("There it is.")
		elif relief and float(host.sim.get_voyage()["relief_s"]) <= 0.0:
			stop("The gas from your dock is on board.")
		elif energy <= RESERVE_J:
			stop("Time-lapse stopped: the battery is nearly empty. Hibernate until daylight.")
		return true
	if asked == "sun":
		var now := _star()
		if _heat() > heat:
			stop("The yards are too hot and slow down. Grow fins, or begin with the mirrors.")
		elif now != star:
			stop("The lens is ready. Your sail has never had so much light." if int(now[3]) > int(star[3]) else "The seed is ready at the dock." if now[0] and not star[0] else "The seed is there, and unfolds its first yard." if int(now[1]) > int(star[1]) else "All of that stone is used up.")
		elif energy <= RESERVE_J:
			stop("Time-lapse stopped: the battery is nearly empty. Hibernate until daylight.")
		heat = _heat()
		return true
	if asked == "great":
		var now := _great()
		if now != great:
			if now[0] and not great[0]:
				stop("The heart is ready at the dock.")
			elif int(now[1]) > int(great[1]):
				stop("The heart is there, and wakes.")
			elif int(now[3]) > int(great[3]):
				stop("It is here. Look up from your dock.")
			elif int(now[2]) > int(great[2]):
				stop("Every section you asked for stands.")
			great = now             # the player can give orders while time passes
		elif energy <= RESERVE_J:
			stop("Time-lapse stopped: the battery is nearly empty. Hibernate until daylight.")
		return true
	if asked == "list":
		var so := _list()
		if so["adrift"]:
			stop("It is out of the dock. K: bring it to its place.")
		elif so["left"] == 0 and so["making"] == "":
			stop("Everything on your build list is made.")
		elif so["says"][1]:
			stop(String(so["says"][0]))
		elif energy <= RESERVE_J:
			stop("Time-lapse stopped: the battery is nearly empty. Hibernate until daylight.")
		return true
	if baking and not furnace_baking():
		stop("The metal has melted: pour it at the furnace." if metal else "The furnace is done: the gas is ready to collect.")
	elif tending and not tender_busy():
		stop("The tender has stopped: "+String(host.sim.get_tender(0).get("status", "")))
	elif gas_kg > 0.0 and float(host.sim.get_tender(0).get("jar_kg", 0.0)) >= gas_kg:
		stop("There is enough gas in the tank to launch." if for_launch else "There is enough gas in the jar to fly.")
	elif for_launch and gas_kg <= 0.0 and host.terminal.recovery.light_to_launch(host.sim.get_tick()):
		stop("The light is right for the launch.")
	elif for_light and not too_dark():
		stop("It is light again.")
	elif rock_kg > 0.0 and cached_kg() >= rock_kg:
		stop("The mining bot has brought enough rock.")
	elif short and not _short_of_world():
		stop("There is enough on board to go.")
	elif welding and bool(host.sim.get_hauler().get("welded", false)):
		stop("The break is welded.")
	elif yarding != "" and _yard_order() != yarding:
		stop("The ship you designed is ready in its berth." if yarding == "berth" else "The swarm is ready, and its tanks are filling." if yarding == "swarm" else "%s is at work on the gantry." % "The builder bot" if yarding == "bot" else "%s: done. The ship has one part more." % host.free_flight.Shipyard.WORDS[yarding])
	elif asked != "" and not _still_short(asked):
		stop("There is enough for it: K opens the control center.")
	elif studying != "" and String(host.sim.get_works()["center"]["study"]) != studying:
		stop("The control center has worked it out.")
	elif towing != "" and String(host.sim.get_works()["station"]["adrift"]) == "":
		stop("The tug has put %s in its place." % host.free_flight.DockWorks.MADE[towing].replace("a ", "the "))
	elif surveying and int(host.sim.get_works()["seen"]) > seen:
		stop("A survey probe has come to one of them.")
	elif listening and int(host.sim.get_family()["heard"]) > heard:
		stop("A letter has come in.")
	elif listening and not host.free_flight.news_coming():
		stop("Everything they sent is here.")
	elif listing and not growing and yarding == "":
		var works: Dictionary = host.sim.get_works()
		if String(works["factory"]["missing"]) == "" and String(works["making"]) == "":
			stop("Everything on the factory's list is there.")
	elif making != "" and String(host.sim.get_works()["making"]) == "":
		stop({"digger":"The digger is made, and crawls off to work.", "survey":"The survey probe is made. It hangs in the ring and waits for its orders.",
			"freighter":"The freighter is made, and moored beside the ring.", "engine":"The main engine is mended.", "center":"The control center is ready: K.", "seed":"The seed for the sun is ready. K, and then your sun station.", "foundry":"The foundry is out of the dock. K, to put it in its place.", "laboratory":"The laboratory is out of the dock. K, to put it in its place.", "hangar":"The hangar is out of the dock. K, to put it in its place.", "observatory":"The observatory is out of the dock. K, to put it in its place.", "receiver":"The sun station is out of the dock. K, to put it in its place.", "factory":"The factory hall stands. Write its list on the Workers screen.", "silo":"The store room is made.", "ear":"The dish stands, and your dock can hear them."}[making])
	elif growing and bool(host.sim.get_successor()["whole"]):
		stop("%s is whole." % child_name)
	elif freighting and not growing and not listening and yarding == "" and _loads(host.sim.get_works()) > loads_home:
		stop("A freighter is back with its load.")
	elif wanting != "" and _no_longer_wanting():
		stop("There is enough for "+host.free_flight.DockWorks.MADE.get(wanting,child_name)+".")
	elif hauling and not bool(host.sim.get_hauler().get("ordered", false)):
		stop("The hauler is back.")
	elif building and bool(host.sim.get_dock()["done"]):
		stop("The dock is finished.")
	elif building and host.free_flight.builder_starved():
		stop("The builder waits for iron.")
	elif digging and not building and wants_builder and float(host.sim.get_dock()["iron_kg"]) >= float(host.sim.get_dock()["builder_iron_kg"]):
		stop("There is iron enough for a builder.")
	elif digging and not building and int(host.sim.get_hauler()["trips"]) > trips and (first_dig or int(host.sim.get_hauler()["trips"]) >= trips + 5):
		stop("The hauler is back with a load of rock.")
	elif scout_out and not host.terminal.recovery.scout_info().get("working", false):
		stop("The survey bot is back.")
	elif bot_returning and String(host.terminal.recovery.bot_info().get("state", "")) == "docked":
		stop("The mining bot is back at its dock.")
	elif bot_unloading and float(host.terminal.recovery.bot_info().get("cargo_kg", 0.0)) <= 1e-9:
		stop("The mining bot has unloaded.")
	elif energy <= RESERVE_J:
		stop("Time-lapse stopped: the battery is nearly empty. Hibernate until daylight.")
	elif below_target and energy >= target_j():
		stop("Time-lapse stopped: the battery reached its target.")
	return true

func text() -> String:
	return "%.0f times faster%s" % [rate, ", tender at work" if tending else ", metal melting" if metal else ", furnace baking" if baking else ""]
