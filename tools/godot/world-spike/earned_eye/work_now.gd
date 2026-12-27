extends RefCounted
## What the probe is busy with this moment, in one place for every picture that
## shows it: {title, does, share (0 to 1, or -1), left_s (or -1), scene, site}.
## `scene` says which picture belongs to it: "eye" for work out on the ground,
## "fixture" for a test, "worker" for a worker that sets out. Read only; empty when nothing runs.
const CrashSite = preload("res://earned_eye/crash_site.gd")
const Plain = preload("res://earned_eye/plain_words.gd")

## Arm jobs: [title, what can be seen, the place it happens at].
const ARM := {
	"cut": ["Cutting a rock sample", "The cutter works its way round a piece of the outcrop.", "outcrop"],
	"drill": ["Drilling rock", "The bit grinds the outcrop to rubble, and the rubble goes into storage.", "outcrop"],
	"bit": ["Grinding a drill bit", "A hard specimen is ground to a cutting edge.", ""],
	"build": ["Building the storage cache", "The arm stacks drilled rock into a round wall.", "cache"],
	"store": ["Putting rock in the cache", "The arm tips a load of rock over the wall.", "cache"],
	"take": ["Taking rock from the cache", "The arm lifts a load of rock back on board.", "cache"],
	"station": ["Building the research station", "The arm sets up a stone bench with its clamp.", "station"],
	"portion": ["Cutting a test sample", "The station trims a piece of cache rock to size.", "station"],
	"bot": ["Building the mining bot", "The arm puts the bot together at the station.", "station"],
	"bot2": ["Building the second mining bot", "The arm puts the bot together at the station.", "station"],
	"scout": ["Building the survey bot", "The arm puts the bot together at the station.", "station"],
	"fabricator": ["Building the fabricator", "The arm sets up the press beside the research station.", "fabricator"],
	"fabricate": ["The fabricator is pressing a part", "Its ram works hard rock into shape.", "fabricator"],
	"furnace": ["Building the sun furnace", "The arm lays the hearth and sets up the mirror.", "furnace"],
	"furnace_service": ["Working at the furnace", "The arm loads or empties the hearth.", "furnace"],
	"furnace_tender": ["Building the furnace tender", "The arm puts the bot together at the furnace.", "furnace"],
	"metal_service": ["Working at the furnace", "The arm moves metal in or out of the hearth.", "furnace"],
	"cast_part": ["Casting a part", "Molten metal runs into the mould.", "furnace"],
	"survey": ["Looking a rock over", "The bot goes round it.", ""],
	"reading": ["Reading a rock", "The eye looks at it through the filters.", ""],
	"salvage": ["Cutting up the wreckage", "The cutter takes a piece of metal off.", ""],
}
## The route of the arm before and after a job, by the state of the Recovery screen.
const ROUTE := {
	"deploy": ["Fetching a specimen", "The arm unfolds."],
	"approach": ["Fetching a specimen", "The gripper moves in on the rock."],
	"delivery": ["Fetching a specimen", "The arm carries the rock to the intake."],
	"cut_deploy": ["Getting the arm ready", "The arm unfolds and takes its tool."],
	"cut_approach": ["Moving the arm into place", "The tool swings over to where the work is."],
}
## Fixture work, by the simulation's name of the operation.
const FIXTURE := {
	"phase research": ["Melting test", "The heater warms the sample until it melts or the limit is reached."],
	"cast blank": ["Casting a blank", "The melt fills a mould and sets."],
	"refinement": ["Refining", "The melt is separated: useful metal stays, the rest runs off."],
	"gas capture": ["Baking out the gas", "Two hot rails warm the sealed rock, and its gas goes into the tank."],
	"electrical component": ["Making an electrical part", "Refined metal is tested, pressed into a part and checked."],
	"tray component": ["Making a storage tray", "Refined metal is pressed into a tray and checked."],
	"metrology": ["Measuring the size of a sample", "The jaws close on the rock to find its volume."],
	"solar collector": ["Making a solar collector", "A part is pressed flat, tested in the light and mounted."],
	"ground drive": ["Making the ground drive", "The part is tested for pull and built into the tracks."],
	"optical lens": ["Making a lens", "Clear glass is ground, polished and checked."],
	"colour filter": ["Making a colour filter", "Tinted glass is measured and cut to a thin disc."],
	"cold-gas thruster": ["Making a thruster", "A nozzle and valve are machined, fired and mounted."],
}

static func read(host: Node) -> Dictionary:
	if host == null or host.sim == null or not host.ready_for_boot or host.terminal == null or host.terminal.recovery == null:
		return {}
	# Short news, so it goes before a job that takes minutes.
	if host.send_off != null and host.send_off.showing():
		return host.send_off.read()
	var phase: Dictionary = host.sim.get_phase_cycle()
	if not phase.is_empty():
		return fixture(phase)
	var route: Node = host.terminal.recovery
	var job: Dictionary = host.sim.get_outcrop_job()
	if not job.is_empty():
		return arm(String(job["kind"]), float(job["remaining_s"]), route)
	if route.state in ROUTE:
		var words: Array = ROUTE[route.state]
		var aim: Array = ARM.get(route.cut_job, []) if String(route.state).begins_with("cut_") else []
		return {"key": "route", "title": aim[0] if not aim.is_empty() else words[0], "does": words[1] + (" Paused." if route.paused else ""), "share": -1.0, "left_s": -1.0, "scene": "eye", "site": place(aim[2], route) if not aim.is_empty() else ""}
	return {}

static func arm(kind: String, left_s: float, route: Node) -> Dictionary:
	var words: Array = ARM.get(kind, ["The arm is at work", "", ""])
	var title: String = words[0]
	if kind == "fabricate" and route.FAB_RECIPES.has(route.fab_recipe):
		title = "Making: " + String(route.FAB_RECIPES[route.fab_recipe]).to_lower()
	return {"key": kind, "title": title, "does": words[1], "share": -1.0, "left_s": left_s, "scene": "eye", "site": place(words[2], route)}

static func place(name: String, route: Node) -> String:
	match name:
		"cache": return CrashSite.CACHE["id"]
		"station": return CrashSite.STATION["id"]
		"fabricator": return CrashSite.FAB["id"]
		"furnace": return "basin-furnace"
		"outcrop": return route.work_outcrop()["id"]
	return ""

static func fixture(phase: Dictionary) -> Dictionary:
	var operation := String(phase.get("operation", ""))
	var words: Array = FIXTURE.get(operation, ["A test is running", ""])
	var share := -1.0
	var does: String = words[1]
	if phase.has("work_fraction"):
		share = clampf(float(phase["work_fraction"]), 0.0, 1.0)
	elif phase.has("temperature_k"):
		does += " Now %.0f °C%s." % [float(phase["temperature_k"]) - 273.15, ", cooling" if phase.get("state") in ["cooling", "aborted cooldown"] else ", %.0f%% molten" % (100.0*float(phase["liquid_fraction"])) if float(phase["liquid_fraction"]) > 0.0 else ""]
		if phase.get("state") == "separating":
			share = float(phase.get("separation_fraction", 0.0))
	return {"key": operation, "title": words[0], "does": does, "share": share, "left_s": -1.0, "scene": "fixture", "site": "", "lot": Plain.lot(String(phase.get("lot", "")))}

static func left_text(seconds: float) -> String:
	if seconds < 0.0:
		return ""
	return "%.0f s left" % seconds if seconds < 90.0 else "%.0f min left" % (seconds/60.0)
