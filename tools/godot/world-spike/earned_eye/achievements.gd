extends RefCounted
## Everything the player can build for the probe and its family, read from the native
## state (docs/ACHIEVEMENTS_MK1.md). Each is counted, so that one more of it is a gain that
## achievement_show.gd can celebrate. Nothing here changes the simulation or a save.
const CrashSite := preload("res://earned_eye/crash_site.gd")
const LivingNotes := preload("res://earned_eye/living_notes.gd")

## What the fabricator makes: title, what it gives, part of the probe it belongs to.
const FITTED := {
	"cache-wall":["Cache wall", "The storage cache holds half as much again.", ""],
	"insulated-lead":["Insulated charging lead", "Your bots charge twice as fast.", ""],
	"starboard-arm":["Second arm", "It moves again. It braces the wreck, and every arm job takes a third less time.", "arms"],
	"wide-tray":["Wide cargo trays", "Each mining bot brings home half as much again.", ""],
	"track-rollers":["Track rollers", "Your bots drive three times as fast, to any rock on this side of the rift.", ""],
	"scan-mirror":["Scan mirror", "Your eye sees three times the detail.", "eye"],
	"fine-scan":["Fine crystal stage", "Your eye is as sharp as it can be made.", "eye"],
	"strong-press":["Strong press", "The laboratory presses twice as hard.", "head"],
	"reaction-cell":["Reaction cell", "You can see what a hot rock does in gas.", "head"],
	"sample-changer":["Laboratory", "It works through your list of tests by itself.", "head"],
	"recycler":["Recycler", "Waste turns back into something to build with.", "head"]}
## What is cast from the wreck's metal.
const CAST := {
	"road-wheels":["Road wheels", "The whole basin is closer now.", "wheels"],
	"gas-bottle":["Gas bottle", "You can carry far more gas.", "drive"],
	"fan-array":["Fan array", "Your upper fan is whole, and full of sunlight.", "dorsal"],
	"flyer":["Flyer", "Something you made can fly.", ""],
	"tender-sled":["Tender sled", "The furnace tender hauls bigger loads.", ""],
	"mirror-row-1":["First mirrors", "More sun falls on the furnace.", ""],
	"mirror-row-2":["Second mirror row", "The field doubles.", ""],
	"mirror-row-3":["Third mirror row", "The field doubles again.", ""],
	"mirror-row-4":["Fourth mirror row", "The field is brighter than the sky.", ""],
	"mirror-row-5":["Last mirror row", "The mirror field is complete.", ""],
	"launch-tank":["Launch tank", "Room for all the gas that leaving takes.", "drive"],
	"launch-nozzle":["Launch nozzle", "Two engines, side by side. Enough to leave.", "drive"]}
## What the control center works out.
const PROGRAMS := {"dig":["Better digging", "More ice and iron come up, every hour from now on."], "build":["Better building", "The dock makes everything sooner."],
	"freight":["Better flying", "Every trip is shorter now."], "stores":["Deeper stores", "The dock has room for more."], "study":["Better thinking", "The next ideas come faster."]}
## What hangs on the station's boom (docs/STATION_MODULES_MK1.md).
const MODULES := {"foundry":["Foundry", "Every load of plain rock now has a little heavy metal in it."], "laboratory":["Laboratory", "The control center thinks faster now."], "hangar":["Hangar", "There is room for two more freighters."], "observatory":["Observatory", "You see the sky far better now."], "receiver":["Sun station", "It makes mirrors, and they send you the light of your star."]}
## The heavy ship, part by part (docs/SHIPYARD_MK1.md).
const SwarmDesk := preload("res://earned_eye/swarm_desk.gd")
const STARLIGHT := [["More than a whole world", "You catch as much as all the people on Earth use."], ["A billionth of your star", "Your mirrors make a ring round the sun."],
	["A millionth of your star", "From far away, somebody could see the glitter."], ["A thousandth of your star", "Nobody ever built anything as large as this."],
	["A hundredth of your star", "Seen from another sun, yours is a little dimmer now."]]
const YARD := {
	"spine":["The ship's spine", "There is a keel in the sky, and it is yours."],
	"hold":["Cargo containers", "The ship already earns its keep: the dock stores more."],
	"port":["Port drill arm", "Ten metres of arm, and a drill as big as you are."],
	"starboard":["Starboard drill arm", "Both arms reach down now, and the rock feels it."],
	"cooler":["Radiators", "What burns hot can be built now."],
	"refinery":["Refinery", "Iron comes out of what you used to throw away."],
	"bridge":["Bridge", "The lights are on in there. It looks back at you."],
	"engine":["A heavy ship", "You were a broken probe on a rock. Look what you have made."]}
## The ones that change what kind of machine you are get the long fanfare.
const GREAT := ["drive", "lens", "thruster", "fabricator", "bot", "furnace", "fan-array", "starboard-arm", "launch-nozzle", "weld", "dock", "engine", "factory", "yard-bot", "yard-engine", "yard-own", "refit", "makes", "swarm", "swarm-map", "center", "star-beam", "module-foundry", "module-laboratory", "module-hangar", "module-observatory", "module-receiver", "starlight", "great-heart", "great-ship", "great-voyage", "child", "body", "new-ground", "thaw", "first-lake", "green-ground", "forest", "green-water", "living-sea", "star-sail", "first-star", "old-wrecks", "woken-house", "star-people", "old-whole", "float-ring"]

## id -> {n, title, line, part, what, value}. Things not built yet are in it too, with n 0,
## so that a number can be shown as it was before.
static func read(host: Object) -> Dictionary:
	var out := {}
	var sim: Object = host.get("sim")
	if sim == null or not sim.has_method("get_research_knowledge") or sim.is_research_bench():
		return out
	_probe(out, sim)
	_ground(out, sim)
	if sim.has_method("get_flight"):
		_orbit(out, sim)
	return out

static func add(out: Dictionary, id: String, n: int, title: String, line: String, part := "", what := "", value := "") -> void:
	out[id] = {"n":n, "title":title, "line":line, "part":part, "what":what, "value":value}

static func many(title: String, n: int) -> String:
	return title if n < 2 else "%s %d" % [title, n]

static func _probe(out: Dictionary, sim: Object) -> void:
	var have := {}
	for r in sim.get_research_knowledge():
		for key in ["tray_installed", "metrology_installed", "drive_installed", "thruster_installed", "collector_installed", "fragment_screen_installed"]:
			if r.get(key, false):
				have[key] = int(have.get(key, 0)) + 1
		for key in ["xrf_install_tick", "vibration_install_tick"]:
			if r.has(key):
				have[key] = 1
	var got := func(key: String) -> int: return int(have.get(key, 0))
	var power: Dictionary = sim.get_awakening_energy()
	add(out, "drive", got.call("drive_installed"), "Ground drive", "You can move. The crash site is not all there is any more.", "wheels", "Push", "%.0f N" % float(power.get("drive_force_n", 0.0)))
	add(out, "tray", got.call("tray_installed"), "Storage tray", "There is room for more on board.", "core", "Room", "%.1f kg" % sim.get_storage_capacity_kg())
	add(out, "metrology", got.call("metrology_installed"), "Density instrument", "You can tell what a rock weighs for its size.", "head")
	add(out, "screen", got.call("fragment_screen_installed"), "Fragment screen", "You can sort what you crush.", "head")
	add(out, "xrf", got.call("xrf_install_tick"), "X-ray instrument", "You can see which elements a rock is made of.", "tools")
	add(out, "vibration", got.call("vibration_install_tick"), "Vibration sensor", "You can hear what a rock is like inside.", "head")
	add(out, "thruster", got.call("thruster_installed"), "Cold-gas thruster", "You can leave the ground. You made that out of rock.", "drive")
	var sun: int = got.call("collector_installed")
	add(out, "collector", sun, many("Solar collector", sun), "More of the sun is yours.", "core", "Collectors", "%.1f W" % float(power.get("collector_peak_w", 0.0)))
	var cells: int = sim.get_test_cells().filter(func(c): return c["module_installed"]).size()
	add(out, "battery", cells, many("Battery", cells), "You can do more before you have to rest.", "core", "Reserve", "%.0f kJ" % (float(power.get("capacity_j", 0.0))/1000.0))
	var lens: Dictionary = sim.get_optical_lens()
	add(out, "lens", 1 if lens.get("installed", false) else 0, "Optical lens", "The world comes into focus.", "eye", "Picture", "%.0f pixels wide" % float(lens.get("feed_px", 0.0)))
	# Coated glass brings all three at once, and that is one great win.
	var coated := bool(sim.get_colour_filters().get("coated", false))
	add(out, "full-colour", 1 if coated else 0, "Full colour", "The world has its colours back. Hold still and look.", "filters", "Colours", "3 of 3")
	for band in [] if coated else ["red", "green", "blue"]:
		var fitted: Array = sim.get_colour_filters().get("bands", [])
		add(out, "filter-" + band, 1 if band in fitted else 0, band.capitalize() + " filter",
			"Hold still, and you see in full colour." if fitted.size() == 3 else "One colour of the world comes back.", "filters", "Colours", "%d of 3" % fitted.size())
	var shop: Dictionary = sim.get_fabricator(CrashSite.FAB["id"])
	add(out, "bit", 0 if String(sim.get_fitted_drill_bit()).is_empty() else 1, "Drill bit", "You can take what you need from solid rock.", "tools")
	var upgrades: Array = Array(shop.get("upgrades", PackedStringArray()))
	var faced := hard_faced(upgrades)
	add(out, "hard-bit", faced, many("Hard-faced drill bit", faced), "It cuts through rock in little more than half the time.", "tools")
	for id in FITTED:
		add(out, id, 1 if id in upgrades else 0, FITTED[id][0], FITTED[id][1], FITTED[id][2])
	for id in ["scan-mirror", "fine-scan"]:
		out[id].merge({"what":out["lens"]["what"], "value":out["lens"]["value"]}, true)

static func _ground(out: Dictionary, sim: Object) -> void:
	var cache: Dictionary = sim.get_cache(CrashSite.CACHE["id"])
	add(out, "cache", 0 if cache.is_empty() else 1, "Storage cache", "What you dig up has a home.", "", "Room", "%.0f kg" % float(cache.get("capacity_kg", 0.0)))
	out["cache-wall"].merge({"what":"Room", "value":out["cache"]["value"]}, true)
	add(out, "station", 0 if sim.get_station(CrashSite.STATION["id"]).is_empty() else 1, "Research station", "You have a place to find things out.")
	add(out, "fabricator", 1 if sim.get_fabricator(CrashSite.FAB["id"]).get("exists", false) else 0, "Fabricator", "Now you can make the things that make things.")
	var bots := [CrashSite.BOT, CrashSite.BOT2].filter(func(b): return not sim.get_bot(b["id"]).is_empty()).size()
	add(out, "bot", bots, many("Mining bot", bots), "You are not alone at work any more." if bots < 2 else "Two of them, digging side by side.")
	add(out, "scout", 0 if sim.get_bot(CrashSite.SCOUT["id"]).is_empty() else 1, "Survey bot", "It goes where you have not been, and comes back to tell you.")
	if sim.has_method("get_furnace"):
		add(out, "furnace", 1 if sim.get_furnace(0).get("built", false) else 0, "Sun furnace", "You hold the heat of the sun in one place.")
	if sim.has_method("get_tender"):
		add(out, "tender", 1 if sim.get_tender(0).get("built", false) else 0, "Furnace tender", "The fire is looked after, whether you are there or not.")
	if sim.has_method("get_salvage"):
		var metal: Dictionary = sim.get_salvage(0)
		for part in metal.get("parts", []):
			var words: Array = CAST.get(String(part["id"]), [String(part["name"]), "Cast from what was wreckage.", ""])
			add(out, part["id"], 1 if part["cast"] else 0, words[0], words[1], words[2])
		var power: Dictionary = sim.get_awakening_energy()
		if out.has("road-wheels"):
			out["road-wheels"].merge({"what":"Top speed", "value":"%.2f m/s" % float(metal.get("drive_mps", 0.0))}, true)
		if out.has("fan-array"):
			out["fan-array"].merge({"what":"In full light", "value":"%.0f W" % float(power.get("fan_peak_w", 0.0))}, true)

static func _orbit(out: Dictionary, sim: Object) -> void:
	add(out, "weld", 1 if sim.get_flight().get("whole", false) else 0, "Whole again", "The break is welded. Both halves of you fly as one.", "payload")
	var dock: Dictionary = sim.get_dock()
	add(out, "builder", 1 if dock.get("builder", false) or dock.get("done", false) else 0, "Builder", "It has two hands, and it starts on your dock.")
	add(out, "dock", 1 if dock.get("done", false) else 0, "Space dock", "A gate of new iron, on a rock nobody had ever touched.")
	var works: Dictionary = sim.get_works()
	var hall: Dictionary = works.get("factory", {})
	for kind in [["digger", int(works.get("diggers", 0)), "Digger", "It lives on the rock, and brings up ice and iron."],
			["probe", works.get("probes", []).size(), "Survey probe", "One more eye out there, and it is yours."],
			["freighter", works.get("freighters", []).size(), "Freighter", "What is far away can come to you."],
			["silo", int(hall.get("silos_built", 0)), "Silo", "The dock can keep more in store."]]:
		add(out, kind[0], kind[1], many(kind[2], kind[1]), kind[3])
	add(out, "engine", 1 if works.get("engine", false) else 0, "Main engine", "Your own engine, cold since before you woke, can burn again.", "drive")
	add(out, "factory", 1 if hall.get("built", false) else 0, "Factory", "From here on, fleets build themselves.")
	var yard: Dictionary = sim.get_yard() if sim.has_method("get_yard") else {}
	add(out, "yard-bot", 1 if yard.get("bot", false) else 0, "Builder bot", "Two strong arms and five tools. It is here to build you a ship.")
	for p in yard.get("parts", []) if not yard.is_empty() else YARD.keys().map(func(id): return {"id":id, "on":false}):
		if YARD.has(p["id"]):
			add(out, "yard-" + String(p["id"]), 1 if p["on"] else 0, YARD[p["id"]][0], YARD[p["id"]][1], "", "Ship", "%d of 8 parts" % int(yard.get("count", 0)))
	var berth: Dictionary = sim.get_berth() if sim.has_method("get_berth") else {}
	var flown: Array = sim.get_own_ships() if sim.has_method("get_own_ships") else []
	var again: bool = berth.get("refit", false)          # a ship of the player's in there, being rebuilt
	var own := flown.size() + (1 if again or berth.get("ready", false) else 0)
	add(out, "yard-own", own, String((berth if berth.get("ready", false) or flown.is_empty() else flown[-1])["drawing"]["name"]) if own > 0 else "A ship of your own", "You drew it. Now it is real.")
	var versions := 0
	var newest: Dictionary = {}
	for s in flown:
		versions += s["past"].size()
		if not s["past"].is_empty() and float(s["since_s"]) >= float(newest.get("since_s", -INF)):
			newest = s
	if again:
		versions += int(berth["versions"])
		if berth["ready"]:
			versions += 1
			newest = berth
	add(out, "refit", versions, "%s %s" % [newest["drawing"]["name"], newest["version"]] if not newest.is_empty() else "A rebuilt ship", "The same ship, and hardly a piece of it is.", "", "Ship")
	var better := 0
	var most := 1
	for m in (sim.get_drawing_makes() if sim.has_method("get_drawing_makes") else {}).values():
		better += int(m["known"]) - 1
		most = maxi(most, int(m["known"]))
	add(out, "makes", better, "Better ship parts", "Black glass, light in the seams. Nobody ever built them like this." if most > 2 else "You built it often enough to see how it should have been done.", "", "Parts worked out", "%d" % better)
	var swarm: Dictionary = sim.get_swarm() if sim.has_method("get_swarm") else {}
	add(out, "swarm", 1 if swarm.get("ready", false) else 0, "A swarm" if swarm.is_empty() else "%d × %s" % [int(swarm["count"]), swarm["drawing"]["name"]], "Very small, very many, and every one of them an eye of yours.")
	add(out, "ear", 1 if works.get("ear", false) else 0, "Listening dish", "News from far away comes in many times faster.")
	var center: Dictionary = works.get("center", {})
	var level := int(center.get("level", 0))
	add(out, "center", level, many("Control center", level), "One room, and the whole moon answers to it." if level < 2 else "It reaches further, and there is more of it.")
	var placed: Array = works.get("station", {}).get("modules", [])
	for m in MODULES:
		var n := placed.count(m)
		add(out, "module-" + m, n, many(MODULES[m][0], n), MODULES[m][1])
	# The first mirror, and then every time a sun station has all it can take.
	var light: Dictionary = works.get("station", {}).get("sun", {})
	var mirrors := int(light.get("collectors", 0))
	add(out, "mirrors", 0 if mirrors == 0 else 1 + mirrors/int(light["each"]), "First light" if mirrors < int(light.get("each", 12)) else "%d mirrors round your station" % mirrors, "A little more of your star works for you.")
	# Yards at the sun, and then its light: each mark is some thousand times the one before (docs/STAR_SWARM_MK1.md).
	var far: Dictionary = light.get("swarm", {})
	var yards: int = far.get("stones", []).filter(func(s): return s["sent"] and float(s["way_share"]) >= 1.0).size()
	add(out, "star-yard", yards, many("Star yard", yards), "It makes another like itself. Then there are two.")
	var reached := int(far.get("reached", 0))
	add(out, "starlight", reached, STARLIGHT[clampi(reached - 1, 0, 4)][0], STARLIGHT[clampi(reached - 1, 0, 4)][1], "", "Light caught", SwarmDesk.part(float(far.get("share", 0.0))))
	var lens: Dictionary = far.get("lens", {})
	var rings := int(lens.get("rings", 0))
	add(out, "star-beam", rings, "A beam for your sail" if rings < 2 else "A lens %s wide" % SwarmDesk.wide(float(lens["wide_m"])), "Light from home goes with you now, far out between the stars.", "", "Sail speed", "%.0f%% of light" % (100.0*float(lens.get("share", 0.01))))
	# Ships built near the sun (docs/GREAT_SHIPS_MK1.md).
	var ships: Array = light.get("great", {}).get("ships", [])
	var stand: int = ships.reduce(func(n, s): return n + int(s["done"]), 0)
	var whole := ships.filter(func(s): return s["home"])
	add(out, "great-heart", ships.filter(func(s): return float(s["way_s"]) <= 0.0).size(), "The heart of a great ship", "It wakes beside its stone, and holds out twelve arms.")
	add(out, "great-section", stand, "Section %d of 12" % (0 if stand == 0 else (stand - 1) % 12 + 1), "Four million tons, and it holds.")
	var seen := ships.filter(func(s): return s["visited"])
	add(out, "great-visit", seen.size(), "Beside %s" % ("a great ship" if seen.is_empty() else String(seen[-1]["name"])), "You flew there in a ship you drew. Its halls have gas for you.")
	var held := ships.filter(func(s): return s.get("landed", false))
	add(out, "great-hall", held.size(), "In the halls of %s" % ("a great ship" if held.is_empty() else String(held[-1]["name"])), "Its arms hold your ship, and its hoses fill the tanks.")
	var sailed := ships.filter(func(s): return s.get("sailed", false))
	add(out, "great-voyage", sailed.size(), "A voyage aboard %s" % ("a great ship" if sailed.is_empty() else String(sailed[-1]["name"])), "It brought you, and everything in its halls, to another world.")
	add(out, "great-ship", whole.size(), "A great ship" if whole.is_empty() else String(whole[-1]["name"]), "1.2 km across, and it came when you called. Look up.")
	for p in center.get("programs", []):
		add(out, "program-" + String(p["id"]), int(p["done"]), many(PROGRAMS[p["id"]][0], int(p["done"])), PROGRAMS[p["id"]][1])
	var child: Dictionary = sim.get_successor() if sim.has_method("get_successor") else {}
	var old: Dictionary = sim.get_legacy() if sim.has_method("get_legacy") else {}
	var gone: int = sim.get_family().get("children", []).size() if sim.has_method("get_family") else 0
	add(out, "child", probes_born(child, gone, old), String(child.get("name", "")) if not String(child.get("name", "")).is_empty() else "A new probe", "A whole new probe, built by you. It is waiting to wake.")
	add(out, "body", 0 if old.is_empty() or old.get("first", false) else 1, "A new body", "You are more than the wreck you woke in.", "core")
	var world: Dictionary = sim.get_living_world() if sim.has_method("get_living_world") else {}
	var others: Dictionary = sim.get_new_worlds() if sim.has_method("get_new_worlds") else {}
	var found := int(others.get("found_all", others.get("found", 0)))
	add(out, "found-world", found, "A new world" if found < 2 else "%d new worlds" % found, "It moved, and you saw it. Nobody had before you.")
	var charted := int(others.get("charted", 0))
	add(out, "swarm-map", charted, "A world on the map" if charted < 2 else "%d worlds on the map" % charted, "Your swarm flew round it until hardly anything was left unseen.")
	var landed := int(others.get("landed", 0))
	add(out, "new-ground", landed, "First landing" if landed < 2 else "Landing %d" % landed, "Your wheels stand on ground nobody has ever seen.")
	var green := int(others.get("green", 0))
	var mills := int(others.get("mills", 0))
	add(out, "mill", mills, "A mill" if mills < 2 else "%d mills" % mills, "It blows iron into the sky, and the cold has a little less room.")
	var thawed := int(others.get("thawed", 0))
	add(out, "thaw", thawed, "Water" if thawed < 2 else "%d worlds thawed" % thawed, "You warmed a whole world. Its ice let go, and the sky turned blue.")
	var lakes := int(others.get("lakes", 0))
	add(out, "first-lake", lakes, "A lake" if lakes < 2 else "%d worlds with lakes" % lakes, "All the water there was ran together, and it stayed.")
	add(out, "green-ground", green, "Something lives there" if green < 2 else "%d places alive" % green, "That world was dead for as long as it has been. Then you came.")
	var forests := int(others.get("forests", 0))
	add(out, "forest", forests, "A forest" if forests < 2 else "%d forests" % forests, "You grew it from nothing, and it makes its own rain.")
	var waters := int(others.get("green_seas", 0))
	add(out, "green-water", waters, "Green water" if waters < 2 else "%d green seas" % waters, "It was clear because it was empty. Now every drop is full.")
	var seas := int(others.get("living_seas", 0))
	add(out, "living-sea", seas, "A living sea" if seas < 2 else "%d living seas" % seas, "Something swims there because of you.")
	add(out, "lost-house", int(others.get("houses", 0)), "Somebody lived here", "A house stands on a world where nobody is.", "head")
	var woken: int = others.get("woken", []).count(true)
	add(out, "woken-house", woken, "It answers", "You said the number that was missing, and a whole house woke up.", "core", "Houses", "%d of 2" % woken)
	var beyond: Dictionary = sim.get_stars() if sim.has_method("get_stars") else {}
	var petals := int(beyond.get("sail", 0))
	add(out, "star-sail", 1 if petals > 0 and petals >= int(beyond.get("sail_parts", 0)) else 0, "A sail for the stars", "No gas could ever take you there. Light can.")
	var been := int(beyond.get("been", 0))
	add(out, "first-star", been, "Another sun" if been < 2 else "%d other suns" % been, "You have crossed the dark between the stars. Nobody saw you come.")
	var kins := int(others.get("kins", 0))
	add(out, "star-house", int(others.get("kins_seen", 0)), "Somebody lived here too", "Under another sun, and nothing like you.", "head")
	add(out, "star-people", kins, "They told you" if kins < 2 else "%d peoples told you" % kins, "You greeted them in their own way, and counted as they did.", "core")
	var right := int(others.get("kins_right", 0))
	add(out, "read-right", right, "Read at first sight" if right < 2 else "%d read at first sight" % right, "You knew how they spoke before you heard them.", "head")
	var notes: Dictionary = world.get("notes", {})
	for kind in notes:
		var q: Dictionary = notes[kind]
		if LivingNotes.IDEAS.has(q["idea_id"]):
			add(out, "idea-" + String(q["idea_id"]), 1 if q["idea_made"] else 0, LivingNotes.IDEAS[q["idea_id"]][0], LivingNotes.IDEAS[q["idea_id"]][1])
		add(out, "body-" + String(kind), 1 if q["body_made"] else 0, "%s body" % LivingNotes.NAMES[kind], "You can step into it, and be one of them.")
	var old_ships: Dictionary = sim.get_old_wrecks() if sim.has_method("get_old_wrecks") else {}
	var traces: Array = old_ships.get("traces", [])
	var records: int = traces.filter(func(q): return q["answered"]).size()
	add(out, "old-wrecks", 1 if traces.any(func(q): return q["seen"]) else 0, "Somebody else", "You are not the first out here. Somebody built ships long before you.", "head")
	add(out, "old-record", records, many("An answer", records), "You counted the way they did, and it opened to you.", "core", "Records", "%d of 2" % records)
	add(out, "old-whole", 1 if old_ships.get("all", false) else 0, "Eleven rings", "You know something that neither of them wrote down.", "head")
	add(out, "float-ring", 1 if old_ships.get("ring", {}).get("proven", false) else 0, "Fire that touches nothing", "They are gone, and one thing they knew burns behind you.", "drive")

## Each bit is hard-faced for itself: the probe's own and those of its mining bots.
static func hard_faced(upgrades: Array) -> int:
	return upgrades.filter(func(u): return String(u).begins_with("hard-faced-bit:")).size()

## Whole probes ever made: those that left, the one in the ring, and the one the player moved
## into, which is in neither place any more. old: get_legacy(), empty until that move.
static func probes_born(child: Dictionary, gone: int, old: Dictionary) -> int:
	var waiting: bool = child.get("whole", false) and not child.get("gone", false)
	return maxi(gone, 1 if child.get("gone", false) else 0) + (1 if waiting else 0) + (0 if old.is_empty() else 1)

## What now has more of than was ever seen before, the great ones first.
## best: id -> the most seen so far, brought up to date here.
static func gained(before: Dictionary, now: Dictionary, best: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in now:
		var n: int = now[id]["n"]
		if n <= int(best.get(id, 0)):
			continue
		best[id] = n
		var win: Dictionary = now[id].duplicate()
		win["id"] = id
		win["great"] = id in GREAT and (n == 1 or id == "child")
		win["was"] = before.get(id, {}).get("value", "")
		out.append(win)
	out.sort_custom(func(a, b): return a["great"] and not b["great"])
	return out

## How many things the player has built in this game.
static func count(best: Dictionary) -> int:
	return best.values().reduce(func(sum, n): return sum + int(n), 0)
