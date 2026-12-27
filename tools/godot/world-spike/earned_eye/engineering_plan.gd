extends RefCounted
## Read-only ordered plan for an Engineering project (owner request 2026-12-20:
## "put the plan in order so I know what I need to do for that engineering
## feature"). Every step's state is derived from data the planner already
## reads: native question states, physical receipts, installed hardware and
## the dependency graph. Nothing here runs a test, consumes stock or grants
## hardware, and a step that has no implemented recipe says so instead of
## pretending to be reachable.
const Planner = preload("res://earned_eye/engineering_planner.gd")
const CellRule = preload("res://earned_eye/cell_rule.gd")
const Dependencies = preload("res://earned_eye/engineering_dependencies.gd")

const DONE := "done"
const NEXT := "next"
const READY := "ready"
const BLOCKED := "blocked"
const TODO := "todo"
const FUTURE := "future"
## An optional screen the player went past on this lot; the native gates did
## not need it, so it is neither outstanding nor a blocker.
const SKIPPED := "skipped"

const STEP_TITLES := {
	"inspect":"Inspect the specimen optically",
	"electrical":"Screen electrical resistance",
	"thermal":"Measure thermal response",
	"melt":"Run a melt / phase test",
	"refine":"Separate and refine the material",
	"qualify_electrical":"Check that the refined material carries current",
	"form_electrical":"Form an electrical part",
	"inspect_electrical":"Inspect the electrical part (QC)",
	"qualify_pv":"Screen the part for light response",
	"form_collector":"Form a solar collector",
	"inspect_collector":"Load-test the collector (QC)",
	"install_collector":"Install the collector",
	"qualify_drive":"Measure actuator force",
	"install_drive":"Build and install the ground drive",
	"install_metrology":"Install the metrology attachment",
	"install_xrf":"Build the XRF prototype",
	"calibrate_xrf":"Run the XRF reference check",
	"scan_xrf":"Screen a specimen with XRF",
	"cast_blank":"Cast the melt into a solid blank",
	"qualify_lens":"Test the blank's light transmission",
	"form_lens":"Grind and polish a lens from the blank",
	"inspect_lens":"Check the lens resolution (QC)",
	"install_lens":"Install the lens in the optical head",
	"drop_test":"Measure local gravity (timed drop)",
	"outgas_test":"Find rock that gives off gas when heated",
	"capture_gas":"Capture the gas as propellant",
	"form_thruster":"Machine a cold-gas nozzle and valve",
	"test_thruster":"Fire-test the thruster (5 g of gas)",
	"install_thruster":"Mount the thruster on the wreck",
	"measure_filter":"Measure the blank's colour transmission",
	"cut_filter":"Cut a colour filter from the blank",
	"install_filter":"Mount the filter in the wheel",
	"coat_filters":"Coat clear glass for red, green and blue",
	"install_vibration":"Build the vibration sensor (tap test)",
	"tap_test":"Tap-test an intact specimen",
	"burn":"Heat a spot in vacuum and in rock gas",
}

## Optical Lens Mk I route on one lot (docs/OPTICAL_LENS_MK1.md).
const LENS_ROUTE := ["inspect","thermal","melt","cast_blank","qualify_lens","form_lens","inspect_lens","install_lens"]
## The short way to full colour: thin films on any clear blank (docs/COATED_COLOUR_GLASS_MK1.md).
const COAT_ROUTE := ["inspect","thermal","melt","cast_blank","qualify_lens","coat_filters"]
const FILTER_ROUTE := ["measure_filter","cut_filter","install_filter"]

static func label(state: String) -> String:
	match state:
		DONE: return "DONE"
		NEXT: return "NEXT"
		READY: return "READY"
		BLOCKED: return "BLOCKED"
		FUTURE: return "NOT IN THIS BUILD YET"
		SKIPPED: return "SKIPPED"
		_: return "TO DO"

static func color(state: String) -> Color:
	match state:
		DONE: return Color("6bcf7f")
		NEXT, READY: return Color("ffd166")
		BLOCKED: return Color("f0a94a")   # waiting, not an emergency
		FUTURE, SKIPPED: return Color("7f8c8c")
		_: return Color("b8c7c7")

static func step(title: String, where: String, state: String, note: String = "", extra: Dictionary = {}) -> Dictionary:
	var row := {"title":title,"where":where,"state":state,"note":note}
	row.merge(extra, true)
	return row

static func records(s: Dictionary) -> Array:
	var out: Array = []
	for r in s.get("campaign_research", []):
		if r.get("provenance") == "physical intake receipt" and not String(r.get("lot","")).is_empty():
			out.append(r)
	return out

static func record_for(s: Dictionary, lot: String) -> Dictionary:
	for r in records(s):
		if String(r["lot"]) == lot:
			return r
	return {}

## Native blockers that no later action can clear for that lot (everward_sim_core
## metrology_blocker / xrf_scan_blocker): a heated, crushed or part-used lot.
const PERMANENT_BLOCKERS := {
	"measure_density": ["Untested intact pre-heating sample"],
	"scan_xrf": ["Unprocessed physical specimen or complete original fragments required", "Complete original specimen mass required"],
	"fragments": ["Complete original fragment lot required", "Classification already recorded", "Classification output identity already used"],
}

## The lot to point a step at: a ready question first, else one that is only
## temporarily blocked. Lots the native gates reject for good are skipped, so
## the caller can fall back to Recovery instead of an impossible experiment.
static func question_target(s: Dictionary, id: String) -> Dictionary:
	var target := {}
	for r in records(s):
		var q := question_of(r, id)
		if not q.get("state") in ["ready","blocked"]:
			continue
		var reason := String(q.get("explanation",""))
		if q["state"] == "blocked" and PERMANENT_BLOCKERS.get(id, []).any(func(p): return reason.contains(p)):
			continue
		if target.is_empty() or (target["state"] != "ready" and q["state"] == "ready"):
			target = {"lot":r["lot"],"question_id":id,"state":q["state"],"reason":reason}
	return target

static func question_of(record: Dictionary, id: String) -> Dictionary:
	for q in record.get("questions", []):
		if q.get("id") == id:
			return q
	return {}

## One step per native question on a single lot, in prerequisite order.
## `current` is the planner's chosen question; it becomes NEXT/BLOCKED.
static func lot_route(record: Dictionary, route: Array, current: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var lot := String(record.get("lot", current.get("lot","")))
	var last_done := -1
	for i in route.size():
		if question_of(record, route[i]).get("state") == "investigated":
			last_done = i
	for i in route.size():
		var id: String = route[i]
		var q := question_of(record, id)
		var title := String(STEP_TITLES.get(id, q.get("question", id)))
		var where := "Research" + (" • " + lot if not lot.is_empty() else "")
		var state := TODO
		var note := String(Planner.PURPOSES.get(id, ""))
		var extra := {}
		if q.get("state") == "investigated":
			state = DONE
			note = ""
		elif i < last_done:
			state = SKIPPED
			note = "Optional; you went past it on this lot."
		elif id == current.get("question_id"):
			state = NEXT if current.get("state") == "ready" else BLOCKED
			if state == BLOCKED and not String(current.get("reason","")).is_empty():
				note = "Blocked: " + String(current["reason"]) + ("\n" + note if not note.is_empty() else "")
			extra = {"lot":lot,"question_id":id}
		out.append(step(title, where, state, note, extra))
	return out

static func acquire_step(s: Dictionary, needed: bool, reason: String = "") -> Dictionary:
	var have := not records(s).is_empty()
	if needed:
		return step("Recover an unspent physical specimen", "Recovery", NEXT, reason, {"module":"Recovery"})
	return step("Recover a physical specimen", "Recovery", DONE if have else NEXT, "" if have else "Nothing physical has been collected yet.", {} if have else {"module":"Recovery"})

static func prototype_plan(id: String, item: Dictionary, s: Dictionary) -> Array[Dictionary]:
	var route: Array = Planner.COMPONENT_PATH + Planner.PROTOTYPE_PATHS[id]
	var proto: Dictionary = item.get("prototype", {})
	var steps: Array[Dictionary] = []
	var complete: bool = proto.get("state") == "complete"
	if complete:
		steps.append(acquire_step(s, false))
		for qid in route:
			steps.append(step(String(STEP_TITLES.get(qid, qid)), "Research", DONE))
	elif proto.has("question_id"):
		steps.append(acquire_step(s, false))
		steps.append_array(lot_route(record_for(s, String(proto["lot"])), route, proto))
	else:
		var why := String(proto.get("reason", "No current lot can advance this route."))
		steps.append(acquire_step(s, true, why))
		steps[-1]["part"] = "conductor"
		for qid in route:
			steps.append(step(String(STEP_TITLES.get(qid, qid)), "Research", TODO, String(Planner.PURPOSES.get(qid, ""))))
	if id == "solar":
		steps.append(step("Check the added solar generation", "Power", NEXT if complete else TODO, "Output scales with current light; none in darkness.", {"module":"Power"} if complete else {}))
		steps.append(step("Larger rated solar arrays", "—", FUTURE, "Up to three earned collectors share the opening bus; rated arrays beyond that have no recipe yet."))
	else:
		var driven := bool(s.get("has_driven", false))
		steps.append(step("Run a bounded ground trial", "Power", (DONE if driven else NEXT) if complete else TODO, "" if driven else "Stow both arms first; 400 J per pulse to drive (about 4 s) or turn (up to 15°); use the brake to stop.", {"module":"Power"} if complete and not driven else {}))
		steps.append(gravity_step(s, steps.filter(func(x): return x["state"] in [NEXT, BLOCKED]).is_empty()))
		steps.append(outgas_step(s, steps.filter(func(x): return x["state"] in [NEXT, BLOCKED]).is_empty()))
		steps.append(capture_step(s, steps.filter(func(x): return x["state"] in [NEXT, BLOCKED]).is_empty()))
		for qid in ["form_thruster","test_thruster"]:
			steps.append(thruster_step(s, qid, steps.filter(func(x): return x["state"] in [NEXT, BLOCKED]).is_empty()))
		steps.append(strip_step(s, steps.filter(func(x): return x["state"] in [NEXT, BLOCKED]).is_empty()))
		steps.append(thruster_step(s, "install_thruster", steps.filter(func(x): return x["state"] in [NEXT, BLOCKED]).is_empty()))
		if s.has("outcrop_e"):
			steps.append(floor_step(s))
		if s.has("sun_furnace"):
			steps.append(furnace_step(s))
			if s["sun_furnace"].get("built", false):
				steps.append(tender_step(s))
		if not s.get("salvage", {}).get("hulks", []).is_empty():
			steps.append(salvage_step(s))
			steps.append(fan_step(s))
		steps.append(bake_step(s, steps.filter(func(x): return x["state"] in [NEXT, BLOCKED]).is_empty()))
		steps.append(hop_step(s, steps.filter(func(x): return x["state"] in [NEXT, BLOCKED]).is_empty()))
		if s.has("outcrop_d"):
			steps.append(destination_step(s, steps.filter(func(x): return x["state"] in [NEXT, BLOCKED]).is_empty()))
		if s.has("rift"):
			steps.append(rift_step(s))
	return steps

## Flight Recovery Mk I slice 1: measure local gravity with a timed drop of
## any intact stored specimen (docs/FLIGHT_RECOVERY_MK1.md).
static func gravity_step(s: Dictionary, may_lead: bool) -> Dictionary:
	var title := String(STEP_TITLES["drop_test"])
	var candidate: Dictionary = {}
	for r in records(s):
		var q := question_of(r, "drop_test")
		if q.get("state") == "investigated":
			return step(title, "Research • " + String(r["lot"]), DONE)
		if q.get("state") in ["ready","blocked"] and not Planner.lot_spent(String(q.get("explanation",""))) and (candidate.is_empty() or (candidate["q"].get("state") != "ready" and q["state"] == "ready")):
			candidate = {"lot":r["lot"],"q":q}
	var purpose := String(Planner.PURPOSES["drop_test"])
	if candidate.is_empty() or not may_lead:
		return step(title, "Research", TODO, purpose)
	var ready: bool = candidate["q"]["state"] == "ready"
	var note := purpose if ready else "Blocked: " + String(candidate["q"].get("explanation","")) + "\n" + purpose
	return step(title, "Research • " + String(candidate["lot"]), NEXT if ready else BLOCKED, note, {"lot":candidate["lot"],"question_id":"drop_test"})

## Flight Recovery Mk I slice 2: find a specimen whose gas is worth capturing.
static func outgas_step(s: Dictionary, may_lead: bool) -> Dictionary:
	var title := String(STEP_TITLES["outgas_test"])
	var candidate: Dictionary = {}
	var tested := 0
	for r in records(s):
		var q := question_of(r, "outgas_test")
		if q.get("state") == "investigated":
			tested += 1
			if String(q.get("explanation","")).contains("promising propellant"):
				return step(title, "Research • " + String(r["lot"]), DONE)
		elif q.get("state") in ["ready","blocked"] and not Planner.lot_spent(String(q.get("explanation",""))) and (candidate.is_empty() or (candidate["q"].get("state") != "ready" and q["state"] == "ready")):
			candidate = {"lot":r["lot"],"q":q}
	var purpose := String(Planner.PURPOSES["outgas_test"])
	if tested > 0:
		purpose = "%d tested so far gave too little gas; try another rock. " % tested + purpose
	if candidate.is_empty() or not may_lead:
		return step(title, "Research", TODO, purpose)
	var ready: bool = candidate["q"]["state"] == "ready"
	var note := purpose if ready else "Blocked: " + String(candidate["q"].get("explanation","")) + "\n" + purpose
	return step(title, "Research • " + String(candidate["lot"]), NEXT if ready else BLOCKED, note, {"lot":candidate["lot"],"question_id":"outgas_test"})

## The experiment that moves this lot on toward warming it or capturing its gas,
## or "" when it cannot. The fixture only takes a sample that has been looked
## at, and its refusal does not say so.
static func gas_question(record: Dictionary, id: String) -> String:
	var q := question_of(record, id)
	if not q.get("state") in ["ready","blocked"] or (q["state"] == "blocked" and (Planner.lot_spent(String(q.get("explanation",""))) or String(q.get("explanation","")).begins_with("Run the outgassing"))):
		return ""
	if id == "capture_gas" and question_of(record, "inspect").get("state") in ["ready","blocked"]:
		return "inspect"
	return id

## Flight Recovery Mk I slice 3: bank a gas-rich specimen's volatiles as propellant.
static func capture_step(s: Dictionary, may_lead: bool) -> Dictionary:
	var title := String(STEP_TITLES["capture_gas"])
	var candidate: Dictionary = {}
	for r in records(s):
		var q := question_of(r, "capture_gas")
		if q.get("state") == "investigated":
			return step(title, "Research • " + String(r["lot"]), DONE)
		if q.get("state") in ["ready","blocked"] and not Planner.lot_spent(String(q.get("explanation",""))) and (candidate.is_empty() or (candidate["q"].get("state") != "ready" and q["state"] == "ready")):
			candidate = {"lot":r["lot"],"q":q}
	var purpose := String(Planner.PURPOSES["capture_gas"])
	if candidate.is_empty() or not may_lead:
		return step(title, "Research", TODO, purpose)
	if gas_question(record_for(s, String(candidate["lot"])), "capture_gas") == "inspect":
		var look := question_of(record_for(s, String(candidate["lot"])), "inspect")
		return step(title, "Research • " + String(candidate["lot"]), NEXT if look["state"] == "ready" else BLOCKED, "Look at the sample first; the fixture only takes one that has been inspected.\n" + purpose, {"lot":candidate["lot"],"question_id":"inspect"})
	var ready: bool = candidate["q"]["state"] == "ready"
	var note := purpose if ready else "Blocked: " + String(candidate["q"].get("explanation","")) + "\n" + purpose
	return step(title, "Research • " + String(candidate["lot"]), NEXT if ready else BLOCKED, note, {"lot":candidate["lot"],"question_id":"capture_gas"})

static func thruster_ready(record: Dictionary, qid: String) -> bool:
	# Blocked only by the fixture, power or energy: the lot itself is right.
	var why := String(question_of(record, qid).get("explanation", ""))
	return why.begins_with("Seat the lot") or why.begins_with("Powered CPU") or why.begins_with("Insufficient stored") or why.begins_with("Fixture unavailable")

## Flight Recovery Mk I slice 4C: machine, fire-test and install a cold-gas
## thruster from a QC-passed part. One installed thruster is enough.
static func thruster_step(s: Dictionary, qid: String, may_lead: bool) -> Dictionary:
	var title := String(STEP_TITLES[qid])
	var candidate: Dictionary = {}
	var readiness: Dictionary = s.get("flight_readiness", {})
	if qid == "install_thruster" and readiness.get("thruster_installed", false):
		return step(title, "Research", DONE)
	for r in records(s):
		var q := question_of(r, qid)
		if q.get("state") == "investigated":
			return step(title, "Research • " + String(r["lot"]), DONE)
		if q.get("state") in ["ready","blocked"] and not Planner.lot_spent(String(q.get("explanation",""))) and (candidate.is_empty() or (candidate["q"].get("state") != "ready" and q["state"] == "ready")):
			candidate = {"lot":r["lot"],"q":q}
	var purpose := String(Planner.PURPOSES[qid])
	if candidate.is_empty() or not may_lead:
		return step(title, "Research", TODO, purpose)
	var ready: bool = candidate["q"]["state"] == "ready"
	var note := purpose if ready else "Blocked: " + String(candidate["q"].get("explanation","")) + "\n" + purpose
	return step(title, "Research • " + String(candidate["lot"]), NEXT if ready else BLOCKED, note, {"lot":candidate["lot"],"question_id":qid})

## Flight Recovery Mk I slice 5C: cut dead structure off the wreck with the
## port arm's tool until a 1.5 t flight core is left. Every cut is native-gated;
## this step only reports the first refusal.
static func strip_step(s: Dictionary, may_lead: bool) -> Dictionary:
	var title := "Strip the wreck to a flight core"
	var c: Dictionary = s.get("flight_core", {})
	var f: Dictionary = s.get("flight_readiness", {})
	var purpose := "Cut the dead main engine, crushed debris shield and ruptured tankage free with the port arm's tool (Recovery). Less mass to lift: a weak thruster can lift it and a hop needs far less gas."
	if c.is_empty():
		return step(title, "Recovery", TODO, purpose)
	var mass := float(c.get("mass_kg", 0.0))
	if mass > 0.0 and mass <= float(c.get("core_mass_kg", 0.0)):
		return step(title, "Recovery", DONE, "Stripped to a %.0f kg flight core." % mass)
	var done := int(c.get("stripped_count", 0))
	var progress := "%d of %d sections cut free; %.0f kg left to lift. " % [done, (c.get("sections", []) as Array).size(), mass]
	if not String(c.get("cutting", "")).is_empty():
		var cut := "Cutting: %.0f%% done." % (100.0 * float(c.get("progress", 0.0)))
		return step(title, "Recovery", NEXT, cut, {"module":"Recovery"}) if may_lead else step(title, "Recovery", TODO, cut)
	if not f.get("gravity_measured", false) or not may_lead:
		return step(title, "Recovery", TODO, progress + purpose)
	for e in c.get("sections", []):
		if e.get("stripped", false):
			continue
		var refusal := String(e.get("blocker", ""))
		if refusal.is_empty():
			return step(title, "Recovery", NEXT, progress + purpose, {"module":"Recovery"})
		return step(title, "Recovery", BLOCKED, "Blocked: " + refusal + "\n" + progress + purpose, {"module":"Recovery"})
	return step(title, "Recovery", TODO, progress + purpose)

## Flight Recovery Mk I slice 5A: bake drilled outcrop rock from probe
## storage for propellant. Done once a batch is banked; the hop step states
## how far the tank still is from a hop.
static func bake_step(s: Dictionary, may_lead: bool) -> Dictionary:
	var title := "Bake drilled rock for propellant"
	var b: Dictionary = s.get("bulk_degas", {})
	var purpose := "Heats small batches of drilled outcrop rock in the sealed fixture; the gas fills the propellant tank."
	var run: Dictionary = s.get("propellant_run", {})
	if run.get("active", false):
		var note := "Propellant run: tank %.3f of %.3f kg after %d batch%s. Fast-forward it in Recovery." % [float(run.get("tank_kg", 0.0)), float(run.get("target_kg", 0.0)), int(run.get("batches", 0)), "" if int(run.get("batches", 0)) == 1 else "es"]
		return step(title, "Recovery", NEXT, note, {"module":"Recovery"}) if may_lead else step(title, "Recovery", TODO, note)
	if b.get("baking", false):
		var progress := "Baking: %.0f%% done." % (100.0 * float(b.get("progress", 0.0)))
		return step(title, "Recovery", NEXT, progress, {"module":"Recovery"}) if may_lead else step(title, "Recovery", TODO, progress)
	if int(b.get("batches", 0)) > 0:
		return step(title, "Recovery", DONE, "%d batch%s baked, %.1f g of gas made. Bake more to fill the tank." % [int(b["batches"]), "" if int(b["batches"]) == 1 else "es", 1000.0 * float(b.get("gas_made_kg", 0.0))])
	if not b.get("measured", false) or not b.get("worthwhile", false) or not may_lead:
		return step(title, "Recovery", TODO, purpose)
	var refusal := String(b.get("blocker", ""))
	if refusal.is_empty():
		return step(title, "Recovery", NEXT, purpose, {"module":"Recovery"})
	return step(title, "Recovery", BLOCKED, "Blocked: " + refusal + "\n" + purpose, {"module":"Recovery"})

## Flight Recovery Mk I slice 5B: the guided hop is built (Power module).
## It leads only when the native readiness says the tank can fund the shortest
## hop; otherwise it states the measured propellant gap.
static func hop_step(s: Dictionary, may_lead: bool = false) -> Dictionary:
	var title := "Hop flight"
	var f: Dictionary = s.get("flight_readiness", {})
	var flown := int(f.get("hops_flown", 0))
	if flown > 0:
		return step(title, "Power", DONE, "%d hop%s flown. %s" % [flown, "" if flown == 1 else "s", String(f.get("last_hop_result", ""))])
	if not f.get("thruster_installed", false):
		return step(title, "Power", TODO, "Guided cold-gas hop from the Power module once the thruster is installed and the tank holds enough gas.")
	var note := "A %.1f m hop needs about %.2f kg of gas; the tank holds %.1f g." % [float(f.get("reference_hop_m",1.0)), float(f.get("reference_hop_kg",0.0)), 1000.0*float(f.get("propellant_kg",0.0))]
	if float(f.get("min_hop_kg", 0.0)) > 0.0:
		note += " The shortest %.2f m hop needs %.2f kg." % [float(f.get("min_hop_m",0.10)), float(f["min_hop_kg"])]
	if not f.get("can_fly", false):
		note += " A propellant run in Recovery drills, bakes and recharges until the tank holds enough."
	if f.get("can_fly", false) and may_lead:
		return step(title, "Power", NEXT, "Ready to hop up to %.2f m. Stow both arms, pick a distance and hop. %s" % [float(f.get("range_m",0.0)), note], {"module":"Power"})
	return step(title, "Power", TODO, note)

## Outcrop E on the basin floor: driven to, drilled from wherever the wreck
## parks. Optional extra gas, so it never leads.
static func floor_step(s: Dictionary) -> Dictionary:
	var title := "Drive to outcrop E and drill it"
	var e: Dictionary = s.get("outcrop_e", {})
	var gas: Dictionary = s.get("outcrop_e_gas", {})
	if float(e.get("extracted_kg", 0.0)) > 0.0:
		var found := "It holds %.1f%% gas." % (100.0*float(gas.get("gas_fraction", 0.0))) if gas.get("measured", false) else "Bake a batch in Recovery to measure its gas; the fixture works down there too."
		return step(title, "Recovery", DONE, "%.1f kg drilled from outcrop E. %s" % [float(e["extracted_kg"]), found])
	return step(title, "Recovery", TODO, "Optional second rock for propellant. Take a fitted drill bit down the ramp (90° right at the crash point); the optical view points to outcrop E. Stop with it 2 to 4 m ahead and 1 to 2 m to the left, then drill from Recovery.")

## Sun furnace Mk I (docs/SUN_FURNACE_MK1.md): sunlight instead of battery
## heat. Optional, so it never leads.
static func furnace_step(s: Dictionary) -> Dictionary:
	var title := "Build a sun furnace on the basin floor"
	var f: Dictionary = s.get("sun_furnace", {})
	if not f.get("built", false):
		return step(title, "Recovery", TODO, "Optional, and the fast way to fill the tank. Drill %.0f kg of any rock, park on level ground near rock with gas in it, then press F. A dish of the wreck's foil bakes %.0f kg at a time with no battery heat." % [float(f.get("build_kg", 8.0)), float(f.get("max_load_kg", 3.0))])
	var load: Dictionary = f.get("load", {})
	var now := "It is empty: load it." if load.is_empty() else "A load is ready to collect." if load.get("done", false) else "Its load is %.0f%% baked." % (100.0*float(load.get("baked", 0.0)))
	return step(title, "Recovery", DONE, "%.2f kg of gas made so far. %s" % [float(f.get("gas_made_kg", 0.0)), now])

## Furnace tender Mk I (docs/FURNACE_TENDER_MK1.md): somebody to do the fetching.
static func tender_step(s: Dictionary) -> Dictionary:
	var title := "Build a furnace tender"
	var bot: Dictionary = s.get("furnace_tender", {})
	if not bot.get("built", false):
		return step(title, "Recovery", TODO, "Optional. While the furnace bakes, bring %.0f kg of drilled rock and press F. The crawler fetches rock from one crag, reloads the furnace and stores up to %.0f kg of gas while you are away." % [float(bot.get("build_kg", 3.0)), float(bot.get("jar_max_kg", 4.0))])
	return step(title, "Recovery", DONE, "%.2f kg of gas waits in its jar. %s" % [float(bot.get("jar_kg", 0.0)), String(bot.get("status", ""))])

## Salvage Mk I (docs/SALVAGE_MK1.md): the wreck's own metal, melted by the sun.
static func salvage_step(s: Dictionary) -> Dictionary:
	var title := "Cast road wheels from the wreck"
	var v: Dictionary = s.get("salvage", {})
	var wheels: Array = v.get("parts", []).filter(func(p): return p["id"] == "road-wheels")
	var need := float(wheels[0]["metal_kg"]) if not wheels.is_empty() else 12.0
	if not wheels.is_empty() and wheels[0]["cast"]:
		return step(title, "Recovery", DONE, "The probe drives at up to %.1f m/s on open ground." % float(v.get("drive_mps", 0.0)))
	var kiln: Dictionary = s.get("sun_furnace", {})
	if not kiln.get("built", false):
		return step(title, "Recovery", TODO, "Optional. The sections you cut off slid down to the basin floor. Build the sun furnace down there; it can melt them. Recovery → Salvage lists every step.")
	return step(title, "Recovery", TODO, "Optional. Park beside a fallen section and press F to cut scrap, then melt it in the sun furnace, up to %.0f kg at a time. Wheels take %.0f kg; you have %.1f kg of metal and %.1f kg of scrap." % [float(v.get("max_melt_kg", 6.0)), need, float(v.get("metal_kg", 0.0)), float(v.get("scrap_kg", 0.0))])

## The first large part of the design to come back.
static func fan_step(s: Dictionary) -> Dictionary:
	var title := "Refit the fan array"
	var v: Dictionary = s.get("salvage", {})
	var fans: Array = v.get("parts", []).filter(func(p): return p["id"] == "fan-array")
	var need := float(fans[0]["metal_kg"]) if not fans.is_empty() else 18.0
	if not fans.is_empty() and fans[0]["cast"]:
		return step(title, "Recovery", DONE, "It stands over the hull and adds up to %.0f W in full light." % float(v.get("fan_w", 0.0)))
	return step(title, "Recovery", TODO, "Optional. Ribs for the whole fan take %.0f kg of the wreck's metal, cast at the sun furnace; you have %.1f kg. It adds up to %.0f W in full light, as much as three good collectors." % [need, float(v.get("metal_kg", 0.0)), float(v.get("fan_w", 24.0))])

## Seeing farther (BASIN_SURVEY, SCAN_MIRROR_MK1, ROCK_LIGHT_MK1): what the eye
## is for once it has a lens, and the two parts that sharpen it.
static func eye_steps(s: Dictionary) -> Array[Dictionary]:
	var eye: Dictionary = s.get("eye", {})
	var out: Array[Dictionary] = []
	var found := int(eye.get("crags", 0))
	out.append(step("Survey the basin for rock", "Optical view • B", DONE if found > 0 else TODO,
		"%d of %d crags found. This eye reaches %.0f m." % [found, int(eye.get("total", found)), float(eye.get("range_m", 0.0))] if found > 0 else "Drive down the ramp, stop, and press B. This eye can tell rock from ground out to %.0f m; a sharper one sees farther." % float(eye.get("range_m", 0.0))))
	var mirror := int(eye.get("mirror", 0))
	out.append(step("Fit a scan mirror", "Recovery • Fabricator", DONE if mirror >= 1 else TODO,
		"" if mirror >= 1 else "Three times the lens's detail, from 1 kg of rock that survived the 750 N crush. Needs the fabricator."))
	out.append(step("Fit the fine scan stage", "Recovery • Fabricator", DONE if mirror >= 2 else TODO,
		"" if mirror >= 2 else "Full detail. Needs the scan mirror and rock proven hard, insulating and at least 75% clear. Reading a rock's light tells you which crag to try."))
	var read := int(eye.get("read", 0))
	out.append(step("Read a rock's light", "Optical view • R", DONE if read > 0 else TODO,
		"%d rock%s read from a distance." % [read, "" if read == 1 else "s"] if read > 0 else "With one colour filter mounted, press R to estimate a rock's gas and clarity before you drive to it."))
	return out

## The rift (docs/RIFT_HOP_MK1.md): the first place only a hop can reach.
## Optional, so it never leads.
static func rift_step(s: Dictionary) -> Dictionary:
	var title := "Hop the rift"
	var r: Dictionary = s.get("rift", {})
	if r.get("crossed", false):
		return step(title, "Optical view • Space", DONE, "You have stood on the far side.")
	return step(title, "Optical view • Space", TODO, "A crack crosses the whole basin floor about 48 m to the right of the crash point, too wide for the tracks. Drive up to it square on; a hop of about 4.5 m clears it on roughly 4 kg of gas, and the way back costs the same. Crags M, P and U stand beyond it: gas for the furnace, and the basin's only red glass.")

## Flight Recovery Mk I slice 5E: the hop destination. Outcrop D lies behind
## the aft rubble ridge, out of arm and drive reach; a 0.80 m hop toward -X
## lands beside it. Done once rock has been drilled from it.
static func destination_step(s: Dictionary, may_lead: bool = false) -> Dictionary:
	var title := "Hop to outcrop D and drill it"
	var d: Dictionary = s.get("outcrop_d", {})
	var f: Dictionary = s.get("flight_readiness", {})
	var purpose := "Outcrop D sits past arm reach behind the aft rubble ridge, which stops the ground drive. A 0.80 m hop toward -X clears the ridge and lands with D's face at the port tool; its gas is unknown until its first bake."
	if float(d.get("extracted_kg", 0.0)) > 0.0:
		return step(title, "Recovery", DONE, "%.1f kg drilled from outcrop D. Bake a batch in Recovery to measure its gas." % float(d["extracted_kg"]))
	if absf(float(s.get("probe_x", 0.0)) + 0.8) <= 0.025:
		return step(title, "Recovery", NEXT if may_lead else TODO, "Landed at outcrop D. Drill it from Recovery (no cut route: the gripper cannot reach a loose sample there).", {"module":"Recovery"} if may_lead else {})
	# The short hop to it starts from where the wreck lay, not from the basin floor.
	if f.get("can_fly", false) and float(f.get("range_m", 0.0)) >= 0.8 and may_lead and not s.get("survival_energy", {}).get("off_spine", false):
		return step(title, "Power", NEXT, "Stow both arms and use Hop to outcrop D in the Power module. " + purpose, {"module":"Power"})
	return step(title, "Power", TODO, purpose)

## Where a dependency step goes when its evidence is missing and no lot offers
## the experiment. Anything else needs a specimen it can use: Recovery.
const MISSING_EVIDENCE_TARGETS := {
	"power_trend": {"module":"Power"},
	"prototype_battery": {"project":"battery"},
}

static func dependency_plan(dependency: Dictionary, s: Dictionary) -> Array[Dictionary]:
	# A step with no implemented instrument stays FUTURE even while it also waits on prerequisites.
	var graph: Dictionary = Dependencies.catalog(s)
	var steps: Array[Dictionary] = []
	if not dependency.get("valid", false):
		steps.append(step("Planning blocked: dependency graph invalid", "—", BLOCKED))
		return steps
	for row in dependency["rows"]:
		var action: Dictionary = row.get("action", {})
		var state := TODO
		var extra := {}
		match String(row["state"]):
			"EVIDENCE RECORDED": state = DONE
			"EXPERIMENT AVAILABLE": state = READY
			"RESEARCH BLOCKED": state = BLOCKED
			"INSTRUMENT REQUIRED": state = FUTURE
		if graph.get(row["id"], {}).get("state") == "INSTRUMENT REQUIRED":
			state = FUTURE
		if not action.is_empty() and state in [READY, BLOCKED]:
			extra = {"lot":action["lot"],"question_id":action["question_id"]}
		elif String(row["state"]) == "MISSING EVIDENCE" and state == TODO:
			# Prerequisites met, but no current lot offers the experiment
			# (nothing collected, or the candidate was partly used): say where to go.
			var target: Dictionary = MISSING_EVIDENCE_TARGETS.get(String(row["id"]), {"module":"Recovery"})
			state = READY
			extra = target
		var where := "Research" if not extra.is_empty() else ("—" if state == FUTURE else "Research")
		if extra.has("module"):
			where = String(extra["module"])
		elif extra.has("project"):
			where = "Engineering"
		steps.append(step(String(row["title"]), where, state, "" if state == DONE else String(row["reason"]), extra))
	return steps

## A lot whose glass failed transmission or whose lens failed QC cannot make a lens.
static func lens_dead(record: Dictionary) -> bool:
	return record.get("phase_melted", true) == false or String(question_of(record, "qualify_lens").get("explanation","")).contains("not suitable") \
		or String(question_of(record, "inspect_lens").get("explanation","")).contains("QC failed")

## The lot furthest along the lens route; ties prefer one whose next step can run now.
## Melting and casting need the whole intact specimen, so a lot that was
## refined, cut or used in a test cell before casting can never make a lens.
static func lens_lot(s: Dictionary, route: Array = LENS_ROUTE) -> Dictionary:
	var best: Dictionary = {}
	var best_rank := -1
	for r in records(s):
		if lens_dead(r):
			continue
		var at := Planner.route_position(r, route)
		if at.is_empty():
			continue
		if int(at["index"]) <= route.find("cast_blank") and not Planner.whole_specimen(r):
			continue
		var rank: int = int(at["index"]) * 2 + (1 if at["question"].get("state") == "ready" else 0)
		if rank > best_rank:
			best_rank = rank
			best = r
	return best

static func optics_plan(item: Dictionary, s: Dictionary = {}) -> Array[Dictionary]:
	var state := String(item.get("state",""))
	var powered: bool = state in ["POWER TEST AVAILABLE","OPERATING"]
	var online: bool = state == "OPERATING"
	var lens: Dictionary = s.get("optical_lens", {})
	var installed := bool(lens.get("installed", false))
	var steps: Array[Dictionary] = [
		step("Power the CPU and sensors", "Power", DONE if powered else NEXT, "" if powered else "The optical head needs computation, sensor power and stored energy.", {} if powered else {"module":"Power"}),
		step("Run the optical power test", "Engineering • Run optical power test", DONE if online else (NEXT if powered else TODO), "" if online else "Tests the surviving optical head; it is not assumed to work.", {} if online else {"project":"optics"}),
	]
	if installed:
		for id in LENS_ROUTE:
			steps.append(step(String(STEP_TITLES.get(id, id)), "Research • " + String(lens.get("lot","")), DONE))
	elif not online:
		steps.append(step("Make and install Optical Lens Mk I", "Research", TODO, "Needs a working view first: recover, melt and cast a specimen, then test, form, check and install the lens."))
	else:
		var record := lens_lot(s)
		if record.is_empty():
			steps.append(acquire_step(s, true, "Lens Mk I needs a meltable specimen that has not been refined or used up."))
		else:
			var at := Planner.route_position(record, LENS_ROUTE)
			var q: Dictionary = at["question"]
			var current := {"lot":record["lot"],"question_id":LENS_ROUTE[at["index"]],"state":String(q.get("state","blocked")),"reason":String(q.get("explanation",""))}
			steps.append_array(lot_route(record, LENS_ROUTE, current))
	steps.append_array(filter_steps(s, installed))
	if installed and s.has("eye"):
		steps.append_array(eye_steps(s))
	return steps

## A cast blank whose glass is neutral or too weak, or whose band already has a filter.
static func filter_dead(record: Dictionary) -> bool:
	var screen := String(question_of(record, "measure_filter").get("explanation",""))
	return screen.contains("not a colour filter") or screen.contains("too weak") \
		or String(question_of(record, "install_filter").get("explanation","")).contains("already installed in this band")

## Surveyed rocks whose tint is a colour the wheel still lacks.
static func tinted_rocks(s: Dictionary, bands: Array) -> String:
	var eye: Dictionary = s.get("eye", {}) if s.get("eye") is Dictionary else {}
	var out := ""
	for rock in eye.get("glass", []):
		if rock["band"] not in bands:
			out += " %s looks %s." % [String(rock["name"]).left(1).to_upper() + String(rock["name"]).substr(1), rock["band"]]
	return "" if out.is_empty() else out + " Drill it and make a test portion."

## Colour Filter Wheel Mk I (docs/COLOUR_FILTER_WHEEL_MK1.md): one filter per
## band, cut from cast blanks and mounted after the lens.
static func filter_steps(s: Dictionary, lens_installed: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var filters: Dictionary = s.get("colour_filters", {}) if s.get("colour_filters") is Dictionary else {}
	var bands: Array = filters.get("bands", []) if filters.get("bands") is Array else []
	if not lens_installed:
		out.append(step("Colour filters (red, green, blue)", "Research", TODO, "After the lens: coat clear glass with thin films, one each for red, green and blue. The detector sees only brightness, so colour comes from one exposure through each."))
		return out
	var have := "%d of 3 bands mounted%s" % [bands.size(), (" (" + ", ".join(bands) + ")") if not bands.is_empty() else ""]
	if bands.size() >= 3:
		out.append(step("Colour filters: " + have, "Research", DONE))
		return out
	var glass := lens_lot(s, COAT_ROUTE)
	if not glass.is_empty() and int(Planner.route_position(glass, COAT_ROUTE)["index"]) >= COAT_ROUTE.find("qualify_lens"):
		var on := Planner.route_position(glass, COAT_ROUTE)
		var coat: Dictionary = on["question"]
		if not bands.is_empty():
			out.append(step("Colour filters: " + have, "Research", DONE))
		out.append_array(lot_route(glass, COAT_ROUTE, {"lot":glass["lot"],"question_id":COAT_ROUTE[on["index"]],"state":String(coat.get("state","blocked")),"reason":String(coat.get("explanation",""))}))
		return out
	var best: Dictionary = {}
	var best_rank := -1
	for r in records(s):
		if filter_dead(r):
			continue
		var at := Planner.route_position(r, FILTER_ROUTE)
		if at.is_empty():
			continue
		var rank: int = int(at["index"]) * 2 + (1 if at["question"].get("state") == "ready" else 0)
		if rank > best_rank:
			best_rank = rank
			best = r
	if not bands.is_empty():
		out.append(step("Colour filters: " + have, "Research", DONE))
	if best.is_empty():
		out.append(step("Find coloured glass for the next filter", "Research", TODO,
			"Melt and cast another whole specimen, then measure its colour transmission. Neutral or weakly coloured glass cannot make a filter." + tinted_rocks(s, bands)))
		return out
	var at := Planner.route_position(best, FILTER_ROUTE)
	var q: Dictionary = at["question"]
	var current := {"lot":best["lot"],"question_id":FILTER_ROUTE[at["index"]],"state":String(q.get("state","blocked")),"reason":String(q.get("explanation",""))}
	out.append_array(lot_route(best, FILTER_ROUTE, current))
	return out

## Power allocation order: [0] optics/sensors, [2] computation, [3] thermal.
static func circuit_on(s: Dictionary, index: int) -> bool:
	var a: Variant = s.get("allocations", [])
	return (a is PackedFloat64Array or a is Array) and a.size() > index and float(a[index]) > 0.0

static func endurance_plan(s: Dictionary) -> Array[Dictionary]:
	var p: Dictionary = s.get("survival_energy", {})
	var resting := bool(p.get("hibernate", false))
	var critical := bool(p.get("critical", false))
	var shed := resting or (not circuit_on(s, 0) and not circuit_on(s, 3))
	return [
		step("Switch off the eye and the heater", "Power", DONE if shed else NEXT, "They use the most power. You can switch the eye back on whenever you want to go on working.", {} if shed else {"module":"Power"}),
		step("Sleep until the battery has refilled", "Recovery", DONE if resting and not critical else (NEXT if shed else TODO), "It is dark now, so charging starts at sunrise." if p.has("generation_w") and float(p["generation_w"]) <= 0.0 else "The sun charges the battery while the probe sleeps.", {"module":"Recovery"} if shed and not (resting and not critical) else {}),
		step("Switch the computer back on", "Power", NEXT if resting and not critical else TODO, "It may stay off until you switch it on.", {"module":"Power"} if resting and not critical else {}),
	]

static func arm_plan(s: Dictionary) -> Array[Dictionary]:
	var online := bool(s.get("eye_online", false))
	var have := not records(s).is_empty()
	var steps: Array[Dictionary] = [
		step("Restore optics", "Engineering • Improve your view", DONE if online else NEXT, "Arm commands need a working view.", {} if online else {"project":"optics"}),
		step("Recover a specimen with the surviving port arm", "Recovery", DONE if have else (NEXT if online else TODO), "", {"module":"Recovery"} if online and not have else {})]
	var arm: Dictionary = s.get("arm_repair", {})
	if arm.is_empty():
		steps.append(step(ARM_TITLE, "—", FUTURE, "This probe has no fabricator recipe for it."))
		return steps
	var fab: Dictionary = s.get("fabricator", {})
	var repaired := bool(arm.get("repaired", false))
	steps.append_array(fabricator_steps(fab, repaired, online and have))
	var ready: bool = online and have and fab.get("exists", false) and proven_rock(fab)
	var blocker := String(arm.get("blocker", ""))
	var note := "New bearings of hard rock free the seized starboard arm. It then braces the wreck, and every arm job takes a third less time."
	steps.append(step(ARM_TITLE, "Recovery", DONE if repaired else TODO if not ready else NEXT if blocker.is_empty() else BLOCKED, "" if repaired else note if blocker.is_empty() or not ready else "Blocked: " + blocker + "\n" + note, {"module":"Recovery","recipe":"starboard-arm"} if ready and not repaired else {}))
	return steps

const ARM_TITLE := "Repair or replace the damaged arm"

static func proven_rock(fab: Dictionary) -> bool:
	return fab.get("rock_proven_hard", {}).values().has(true)

## What everything made at the fabricator needs first: the machine, and rock it can trust.
static func fabricator_steps(fab: Dictionary, made: bool, reached := true) -> Array[Dictionary]:
	var bench: bool = made or fab.get("exists", false)
	var hard: bool = made or proven_rock(fab)
	return [
		step("Build the fabricator", "Recovery", DONE if bench else NEXT if reached else TODO, "" if bench else "It stands beside the research station and the storage cache, and takes 6 kg of drilled rock.", {"module":"Recovery","building":true} if reached and not bench else {}),
		step("Prove a rock hard", "Research", DONE if hard else (NEXT if bench and reached else TODO), "" if hard else "Bank a test portion of rock from the cache and crush it at 750 N. If it does not break, the fabricator can use that rock. If it breaks, try rock from another outcrop: the survey bot finds more. Loose specimens do not count.", {"module":"Recovery","building":true,"prove":true} if bench and reached and not hard else {})]

## A lab part made at the fabricator, then the test it is for.
static func lab_part_plan(item: Dictionary, s: Dictionary) -> Array[Dictionary]:
	var press: bool = item["id"] == "instrument:higher_load"
	var fab: Dictionary = s.get("fabricator", {})
	var built: bool = fab.get("strong_press" if press else "reaction_cell", false)
	var ready: bool = fab.get("exists", false) and proven_rock(fab)
	var name := "strong press" if press else "reaction cell"
	var steps := fabricator_steps(fab, built)
	steps.append(step("Fabricate the " + name, "Recovery", DONE if built else (NEXT if ready else TODO), "" if built else String(item.get("requirements", "")), {"module":"Recovery","recipe":"strong-press" if press else "reaction-cell"} if ready and not built else {}))
	var used := Planner.lab_part_used("higher_load" if press else "burn", records(s))
	var title := "Press a specimen that stood 750 N" if press else String(STEP_TITLES["burn"])
	if item.has("question_id") and String(item.get("requirements", "")).contains("Measure its resistance first"):
		# A step of its own: the card once named only the refusal, for ever.
		var ohms := {}
		for r in records(s):
			if r["lot"] == item["lot"]:
				ohms = question_of(r, "electrical")
		steps.append(step(String(STEP_TITLES["electrical"]), "Research • " + String(item["lot"]), NEXT if ohms.get("state") == "ready" else BLOCKED, String(ohms.get("explanation", "")), {"lot":item["lot"],"question_id":"electrical"}))
		steps.append(step(title, "Research", TODO, String(Planner.PURPOSES["burn"])))
	elif item.has("question_id") and String(item.get("requirements", "")).contains("captured gas in the tank"):
		steps.append(step("Catch 2 g of gas from heated rock", "Recovery", NEXT, "The test burns the spot in gas of its own, so the tank has to hold a little.", {"module":"Recovery","gas":true}))
		steps.append(step(title, "Research", TODO, String(Planner.PURPOSES["burn"])))
	elif item.has("question_id"):
		steps.append(step(title, "Research • " + String(item["lot"]), NEXT if item["state"] == "EXPERIMENT AVAILABLE" else BLOCKED, String(item.get("requirements", "")), {"lot":item["lot"],"question_id":item["question_id"]}))
	else:
		steps.append(step(title, "Research", DONE if used else TODO, "" if used else "Needs a whole specimen that has already stood 750 N." if press else "Needs a whole specimen with its resistance measured."))
	return steps

static func vibration_plan(item: Dictionary, s: Dictionary) -> Array[Dictionary]:
	var installed: bool = item.get("state") == "PROTOTYPE INSTALLED"
	var steps: Array[Dictionary] = []
	if installed or item.get("question_id") == "install_vibration":
		steps.append(step("Make a QC-passed electrical conductor", "Research", DONE))
	else:
		steps.append(component_step("conductor", s, "Same first eight steps as the solar route; the conductor becomes the transducer."))
	var build := step(String(STEP_TITLES["install_vibration"]), "Research", DONE if installed else TODO, "" if installed else String(Planner.PURPOSES["install_vibration"]))
	if not installed and item.get("question_id") == "install_vibration":
		build["state"] = NEXT if item.get("state") == "EXPERIMENT AVAILABLE" else BLOCKED
		build["lot"] = item["lot"]
		build["question_id"] = "install_vibration"
		build["where"] = "Research • " + String(item["lot"])
	steps.append(build)
	var tapped := false
	for r in records(s):
		tapped = tapped or r.has("tap_test_tick")
	var tap := step(String(STEP_TITLES["tap_test"]), "Research", DONE if tapped and not item.has("tap_lot") else (NEXT if installed else TODO), String(Planner.PURPOSES["tap_test"]))
	if installed and item.has("tap_lot"):
		tap["state"] = NEXT
		tap["lot"] = item["tap_lot"]
		tap["question_id"] = "tap_test"
		tap["where"] = "Research • " + String(item["tap_lot"])
	elif installed and not tapped:
		tap = acquire_step(s, true, "Tap tests need an intact specimen in storage (not melted or fractured).")
	steps.append(tap)
	return steps

static func xrf_plan(item: Dictionary, s: Dictionary) -> Array[Dictionary]:
	var state := String(item.get("state",""))
	var installed: bool = state in ["REFERENCE CHECK REQUIRED","PROTOTYPE REFERENCE CHECKED"] or item.get("question_id") == "calibrate_xrf"
	var checked: bool = state == "PROTOTYPE REFERENCE CHECKED"
	var steps: Array[Dictionary] = []
	if installed or item.get("question_id") == "install_xrf":
		steps.append(step("Make a QC-passed electrical conductor", "Research", DONE))
	else:
		steps.append(component_step("conductor", s, "Same first eight steps as the solar route."))
	var current := {"lot":item.get("lot",""),"question_id":item.get("question_id",""),"state":"ready" if state == "EXPERIMENT AVAILABLE" else "blocked","reason":""}
	for qid in ["install_xrf","calibrate_xrf"]:
		var done: bool = installed if qid == "install_xrf" else checked
		var row := step(String(STEP_TITLES[qid]), "Research", DONE if done else TODO)
		if not done and current["question_id"] == qid:
			row["state"] = NEXT if current["state"] == "ready" else BLOCKED
			row["lot"] = current["lot"]
			row["question_id"] = qid
		steps.append(row)
	var scanned := false
	for r in records(s):
		if r.has("xrf_scan_tick"):
			scanned = true
	var scan := question_target(s, "scan_xrf")
	var note := "Elemental screening only; not a compound identity."
	if scanned:
		steps.append(step(String(STEP_TITLES["scan_xrf"]), "Research", DONE))
	elif checked and scan.is_empty():
		steps.append(step(String(STEP_TITLES["scan_xrf"]), "Recovery", NEXT, "Every current lot has been processed or part used. Recover an unprocessed specimen to scan. " + note, {"module":"Recovery"}))
	elif checked and not scan.is_empty():
		var blocked: bool = scan["state"] != "ready"
		steps.append(step(String(STEP_TITLES["scan_xrf"]), "Research • " + String(scan["lot"]), BLOCKED if blocked else NEXT, ("Blocked: " + String(scan["reason"]) + "\n" if blocked and not String(scan["reason"]).is_empty() else "") + note, {"lot":scan["lot"],"question_id":"scan_xrf"}))
	else:
		steps.append(step(String(STEP_TITLES["scan_xrf"]), "Research", TODO, note))
	return steps

## A QC-passed electrical part of one kind ("conductor" or "insulator"). Points
## at the lot furthest along the component route that can still become one.
## Whether a refined feed is a conductor or insulator is only known once it is
## qualified, so an unqualified lot is a candidate for either.
static func component_target(s: Dictionary, kind: String, avoid: Array = []) -> Dictionary:
	var best := {}
	var best_rank := -1
	for r in records(s):
		var stage := int(r.get("electrical_stage_count", 0))
		if stage == 0 and (avoid.has(r["lot"]) or Planner.rock_never_makes(records(s), Planner.rock_of(String(r["lot"])), kind)):
			continue
		if stage > 0 and r.get("electrical_kind") != kind:
			continue
		if stage >= 3:
			if r.get("electrical_qc_pass", false) and Planner.positive_value(r.get("electrical_available_kg")):
				return {"done":true,"lot":r["lot"]}
			continue
		if int(r.get("tray_stage_count", 0)) > 0 or (r.has("phase_melted") and not r["phase_melted"]):
			continue
		var at := Planner.route_position(r, Planner.COMPONENT_PATH)
		if at.is_empty():
			continue
		if Planner.permanent_recipe_failure(String(at["question"].get("explanation",""))):
			continue
		if Planner.too_small_for_part(r):
			continue
		var index: int = at["index"]
		if index <= Planner.COMPONENT_PATH.find("refine") and not Planner.whole_specimen(r):
			continue
		if at["question"].get("state") == "blocked" and Planner.permanent_recipe_failure(String(at["question"].get("explanation",""))):
			continue
		if index > Planner.COMPONENT_PATH.find("refine") and stage == 0 and not Planner.positive_value(r.get("refined_available_kg")):
			continue
		var rank: int = index * 2 + (1 if at["question"].get("state") == "ready" else 0)
		if rank > best_rank:
			best_rank = rank
			best = {"lot":r["lot"],"question_id":Planner.COMPONENT_PATH[index],"state":at["question"].get("state"),"reason":String(at["question"].get("explanation",""))}
	return best

static func component_step(kind: String, s: Dictionary, note: String = "", avoid: Array = []) -> Dictionary:
	var title := "Make a QC-passed electrical %s" % kind
	var t := component_target(s, kind, avoid)
	if t.get("done", false):
		return step(title, "Research • " + String(t["lot"]), DONE)
	if t.is_empty():
		return step(title, "Recovery", NEXT, "No current lot can become one: recover an unspent specimen of at least %.0f g, or cut a large sample at the research station. Then inspect, melt, refine, qualify, form and check it." % (1000.0 * Planner.PART_LOT_KG) + ("\n" + note if not note.is_empty() else ""), {"module":"Recovery","part":kind})
	var blocked: bool = t["state"] != "ready"
	var detail := "Next: %s on %s." % [String(STEP_TITLES.get(t["question_id"], t["question_id"])), t["lot"]]
	if blocked and not String(t["reason"]).is_empty():
		detail = "Blocked: " + String(t["reason"]) + "\n" + detail
	return step(title, "Research • " + String(t["lot"]), BLOCKED if blocked else NEXT, detail + ("\n" + note if not note.is_empty() else ""), {"lot":t["lot"],"question_id":t["question_id"]})

## Prototype battery, played at the Research cell bench (cell_lab_panel.gd):
## four screened untreated specimens -> sealed cell -> voltage, two cycles,
## thermal check -> module from QC-passed conductor + insulator -> install.
## The production-design evidence tree (engineering_dependencies.gd) is not a
## route the player can follow in this build, so the project page leaves it out.
const CELL_SCREEN := ["inspect","electrical","thermal","bias_pulse"]
const CELL_ROLES := 4

static func cell_role_candidate(r: Dictionary) -> bool:
	return not r.has("phase_melted") and not r.has("refined_lot") and not r.has("cast_lot") \
		and not Planner.positive_value(r.get("fracture_at_n")) and Planner.whole_specimen(r) \
		and float(r.get("intact_mass_kg", 0.0)) >= 0.02

static func screen_progress(r: Dictionary) -> int:
	var n := 0
	for id in CELL_SCREEN:
		if question_of(r, id).get("state") == "investigated":
			n += 1
	return n

## Unlike optional precursor screens in other routes, the cell bench needs
## every screen. Thermal can be performed before electrical.
static func first_missing_cell_screen(r: Dictionary) -> Dictionary:
	for i in CELL_SCREEN.size():
		var q := question_of(r, CELL_SCREEN[i])
		if q.get("state") != "investigated":
			return {"index":i,"question":q} if not q.is_empty() else {}
	return {}

static func failed_cell(c: Dictionary) -> bool:
	return bool(c.get("thermal_tested", false)) and int(c.get("cycles", 0)) >= 2 \
		and not bool(c.get("qualified_candidate", false)) \
		and not bool(c.get("module_manufactured", false)) and not bool(c.get("module_installed", false))

static func best_cell(s: Dictionary) -> Dictionary:
	var best := {}
	var best_rank := -1
	for c in s.get("experimental_cells", []):
		if failed_cell(c):
			continue
		var rank := int(c.get("module_installed", false)) * 64 + int(c.get("module_manufactured", false)) * 32 \
			+ int(c.get("thermal_tested", false)) * 16 + mini(int(c.get("cycles", 0)), 2) * 4 + int(int(c.get("measured_tick", 0)) > 0) * 2 + 1
		if rank > best_rank:
			best_rank = rank
			best = c
	return best

## What the battery is worth to the player, from the cell's own two cycles.
static func module_worth(cell: Dictionary) -> String:
	if int(cell.get("cycles", 0)) < 2 or float(cell.get("charge_input_j", 0.0)) <= 0.0:
		return ""
	return "It will add about %.0f kJ to your battery. " % (80.0 * float(cell["load_output_j"]) / float(cell["charge_input_j"]))

## The lots reserved for the test cell: four that fit together, or the four most-screened.
static func cell_lots(candidates: Array, best: Array) -> Array:
	var ranked := candidates.duplicate()
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ra := screen_progress(a)
		var rb := screen_progress(b)
		if ra != rb:
			return ra > rb
		# Small specimens can do nothing bigger, so the cell takes those first.
		if Planner.too_small_for_part(a) != Planner.too_small_for_part(b):
			return Planner.too_small_for_part(a)
		return String(a["lot"]) < String(b["lot"]))
	return (ranked.slice(0, CELL_ROLES) if best.is_empty() else best).map(func(r): return r["lot"])

## What the sample changer can do for a project (docs/LABORATORY_MK1.md): the tests its
## unfinished steps ask of samples on board, in plan order, and the lots it needs whole.
## The hot reaction is left out, because it spends gas: the player ticks that one.
const LAB_TESTS := {"inspect":"inspect","electrical":"electrical","thermal":"thermal","bias_pulse":"bias_pulse","tap_test":"tap_test","crush":"crush","higher_load":"crush"}

static func lab_needs(item: Dictionary, s: Dictionary) -> Dictionary:
	var jobs: Array = []
	var spare: Array = []
	if item.get("id") == "battery" and best_cell(s).is_empty():
		var candidates := records(s).filter(func(r): return cell_role_candidate(r))
		for lot in cell_lots(candidates, CellRule.best(candidates)):
			spare.append(lot)
			for id in CELL_SCREEN:
				add_lab_job(jobs, record_for(s, lot), id)
		# No four of the tested ones fit together: the untested ones are next.
		if jobs.is_empty() and CellRule.best(candidates).is_empty():
			for r in candidates:
				for id in CELL_SCREEN:
					add_lab_job(jobs, r, id)
	for row in for_item(item, s)["steps"]:
		if row["state"] in [DONE, SKIPPED, FUTURE] or not row.has("lot") or not row.has("question_id"):
			continue
		var id := String(row["question_id"])
		var record := record_for(s, String(row["lot"]))
		if record.is_empty():
			continue
		if id in ["crush", "higher_load"]:
			if lab_can_press(record, s):
				add_lab_job(jobs, record, id)
			continue
		add_lab_job(jobs, record, id)
		if not spare.has(row["lot"]):
			spare.append(row["lot"])
	return {"jobs":jobs, "spare":spare}

## The changer presses only drilled portions, up to 750 N, until one has shown what its rock does.
static func lab_can_press(record: Dictionary, s: Dictionary) -> bool:
	var rock := Planner.rock_of(String(record["lot"]))
	return String(record["lot"]).contains("-portion-") and not Planner.portions_of(rock, records(s)).any(func(r):
		return Planner.positive_value(r.get("fracture_at_n")) or (Planner.positive_value(r.get("no_fracture_at_n")) and float(r["no_fracture_at_n"]) >= 750.0))

static func add_lab_job(jobs: Array, record: Dictionary, id: String) -> void:
	if not LAB_TESTS.has(id) or question_of(record, id).get("state") == "investigated":
		return
	var job := {"lot":record["lot"], "test":LAB_TESTS[id]}
	if not jobs.has(job):
		jobs.append(job)

static func battery_plan(s: Dictionary) -> Array[Dictionary]:
	var cell := best_cell(s)
	var assembled := not cell.is_empty()
	var candidates: Array = []
	var screened := 0
	for r in records(s):
		if cell_role_candidate(r):
			candidates.append(r)
			if r.has("bias_pulse_tick"):
				screened += 1
	var steps: Array[Dictionary] = []
	# Four tested specimens are not enough if no order of them would work.
	var best: Array = [] if assembled else CellRule.best(candidates)
	var short: String = CellRule.missing(candidates) if not assembled and screened >= CELL_ROLES and best.is_empty() else ""
	var have_all := assembled or candidates.size() >= CELL_ROLES and (short.is_empty() or screened < candidates.size())
	var recovery_note := "%d of %d on hand. The test cell needs four different parts, one rock for each. A rock you have melted, refined, cast or crushed will not do." % [candidates.size(), CELL_ROLES]
	if not short.is_empty():
		recovery_note = short + " Collect or cut a rock you have not tested, or test a fresh piece."
	if not assembled and s.get("experimental_cells", []).any(func(c): return failed_cell(c)):
		recovery_note += " Previous cell failed qualification; test a replacement."
	steps.append(step("Collect four rocks that have not been melted or crushed", "Recovery", DONE if have_all else NEXT,
		"" if have_all else recovery_note,
		{} if have_all else {"module":"Recovery"}))
	var screened_all := assembled or screened >= CELL_ROLES and short.is_empty()
	if screened_all:
		steps.append(step("Run four tests on each rock: look, resistance, heat and bias pulse", "Research", DONE))
	else:
		# Finish the specimen closest to screened first.
		var target := {}
		var best_rank := -1
		for r in candidates:
			if r.has("bias_pulse_tick"):
				continue
			var at := first_missing_cell_screen(r)
			if at.is_empty():
				continue
			var rank: int = int(at["index"]) * 4 + (2 if Planner.too_small_for_part(r) else 0) + (1 if at["question"].get("state") == "ready" else 0)
			if rank > best_rank:
				best_rank = rank
				target = {"lot":r["lot"],"question_id":CELL_SCREEN[at["index"]],"state":at["question"].get("state"),"reason":String(at["question"].get("explanation",""))}
		var note := "%d of %d rocks tested." % [screened, CELL_ROLES] if short.is_empty() else "%d tested, but no four of them make a working cell. %s" % [screened, short]
		if target.is_empty():
			steps.append(step("Run four tests on each rock: look, resistance, heat and bias pulse", "Research", TODO, note))
		else:
			var blocked: bool = target["state"] != "ready"
			note += " Next: %s on %s." % [String(STEP_TITLES.get(target["question_id"], "Screen the bias-pulse response")), target["lot"]]
			if blocked and not String(target["reason"]).is_empty():
				note = "Blocked: " + String(target["reason"]) + "\n" + note
			steps.append(step("Run four tests on each rock: look, resistance, heat and bias pulse", "Research • " + String(target["lot"]), BLOCKED if blocked else NEXT, note, {"lot":target["lot"],"question_id":target["question_id"]}))
	var bench := "Research • cell bench"
	var cycles := int(cell.get("cycles", 0))
	var cell_rows := [
		["Assemble a sealed test cell from the four rocks", assembled, "Pick one rock for each of the four parts; 80 J." if best.is_empty() else "Your tests fit %s as positive electrode, %s as negative electrode, %s as electrolyte and %s as separator; 80 J." % best.map(func(r): return r["lot"])],
		["Measure the cell's voltage and load response", int(cell.get("measured_tick", 0)) > 0, "Run the 'measure' cell experiment."],
		["Run two charge and discharge cycles", cycles >= 2, "%d of 2 cycles. Charging draws 200 J from the bus; discharge goes to a test load." % cycles],
		["Check the cell's thermal stability", bool(cell.get("thermal_tested", false)), "Run the 'thermal' cell experiment after the second discharge."],
	]
	var actions := ["assemble", "measure", "discharge" if cell.get("charged", false) else "charge", "thermal"]
	var action_index := 0
	var ready := screened_all
	for row in cell_rows:
		var done: bool = row[1] or bool(cell.get("module_manufactured", false))
		steps.append(step(row[0], bench, DONE if done else (NEXT if ready else TODO), "" if done else row[2], {"module":"Research","cell_action":actions[action_index],"cell_lot":cell.get("lot", "")} if ready and not done else {}))
		action_index += 1
		ready = ready and done
	var banked := bool(cell.get("module_manufactured", false))
	# Until the cell is assembled, keep the role specimens out of the melt route.
	var roles: Array = [] if assembled else cell_lots(candidates, best)
	for kind in ["conductor","insulator"]:
		if banked:
			steps.append(step("Make a QC-passed electrical %s" % kind, "Research", DONE))
		else:
			steps.append(component_step(kind, s, "It goes into the battery with the cell. Use a different rock from the four in the cell.", roles))
	var parts_ready: bool = banked or (component_target(s, "conductor").get("done", false) and component_target(s, "insulator").get("done", false))
	var manufacture_ready: bool = ready and parts_ready and bool(cell.get("qualified_candidate", false))
	steps.append(step("Manufacture the battery module", bench, DONE if banked else (NEXT if manufacture_ready else TODO),
		"" if banked else module_worth(cell) + "Choose the qualified cell, conductor and insulator; 150 J. The module is banked, not yet installed.", {"module":"Research","cell_action":"manufacture","cell_lot":cell.get("lot", "")} if manufacture_ready and not banked else {}))
	var installed := bool(cell.get("module_installed", false))
	steps.append(step("Install the battery module", bench, DONE if installed else (NEXT if banked else TODO),
		"" if installed else "Run 'install_battery' on the cell; 50 J. " + module_worth(cell), {"module":"Research","cell_action":"install_battery","cell_lot":cell.get("lot", "")} if banked and not installed else {}))
	steps.append(step("A bigger, longer-lasting battery", "—", FUTURE, "Not in this build yet. Nothing to do here."))
	return steps

## Metrology attachment once installed: each density measurement is its own experiment.
static func metrology_use(s: Dictionary) -> Dictionary:
	for r in records(s):
		if r.has("density_proxy_kg_m3"):
			return step("Measure apparent density on an intact, unheated sample", "Research • " + String(r["lot"]), DONE)
	var target := question_target(s, "measure_density")
	var note := "Each measurement is its own 50 J experiment."
	if target.is_empty():
		return step("Measure apparent density on an intact, unheated sample", "Recovery", NEXT, "Recover an intact sample that has not been heated or crushed. " + note, {"module":"Recovery"})
	var blocked: bool = target["state"] != "ready"
	return step("Measure apparent density on an intact, unheated sample", "Research • " + String(target["lot"]), BLOCKED if blocked else NEXT,
		("Blocked: " + String(target["reason"]) + "\n" if blocked and not String(target["reason"]).is_empty() else "") + note, {"lot":target["lot"],"question_id":"measure_density"})

## Primitive fragment screen: install from a QC-passed conductor, then sort a fractured lot.
static func fragment_screen_plan(item: Dictionary, s: Dictionary) -> Array[Dictionary]:
	var steps: Array[Dictionary] = []
	var installed: bool = item.get("state") == "PROTOTYPE INSTALLED"
	if installed or item.get("question_id") == "install_fragment_screen":
		steps.append(step("Make a QC-passed electrical conductor", "Research", DONE))
	else:
		steps.append(component_step("conductor", s))
	if installed:
		steps.append(step("Install the fragment screen", "Research", DONE))
	elif item.get("question_id") == "install_fragment_screen":
		var ready: bool = item.get("state") == "EXPERIMENT AVAILABLE"
		steps.append(step("Install the fragment screen", "Research • " + String(item["lot"]), NEXT if ready else BLOCKED, String(item.get("requirements","")), {"lot":item["lot"],"question_id":"install_fragment_screen"}))
	else:
		steps.append(step("Install the fragment screen", "Research", TODO, "200 J in the existing fixture."))
	var sorted := false
	for r in records(s):
		if r.has("fragment_screen_tick"):
			sorted = true
	# Unfractured or already sorted lots can never be sorted (fragment_screen_blocker).
	var target := question_target(s, "fragments")
	if installed and not sorted and target.is_empty():
		steps.append(fracture_step(s))
	if sorted:
		steps.append(step("Sort a fractured lot into fine and coarse fractions", "Research", DONE))
	elif installed and not target.is_empty():
		var blocked: bool = target["state"] != "ready"
		steps.append(step("Sort a fractured lot into fine and coarse fractions", "Research • " + String(target["lot"]), BLOCKED if blocked else NEXT,
			("Blocked: " + String(target["reason"]) + "\n" if blocked and not String(target["reason"]).is_empty() else "") + "50 J. Particle size does not establish composition.", {"lot":target["lot"],"question_id":"fragments"}))
	else:
		steps.append(step("Sort a fractured lot into fine and coarse fractions", "Research", TODO, "50 J. Needs a fractured lot with its fragments."))
	return steps

## The screen sorts only a complete fragment lot, so with none on hand the
## next step is to fracture a whole specimen at a controlled load, or to
## recover one when no whole specimen is left.
static func fracture_step(s: Dictionary) -> Dictionary:
	var title := "Fracture a whole specimen at a controlled load"
	var crush := {}
	for r in records(s):
		if not Planner.whole_specimen(r):
			continue
		var q := question_of(r, "crush")
		# It stood 250 N: the same specimen can still break at a higher load.
		if q.get("state") == "investigated" and not (Planner.positive_value(r.get("no_fracture_at_n")) and float(r["no_fracture_at_n"]) >= 750.0):
			q = question_of(r, "higher_load")
		if q.get("state") in ["ready","blocked"] and (crush.is_empty() or (crush["state"] != "ready" and q["state"] == "ready")):
			crush = {"lot":r["lot"],"question_id":q["id"],"state":q["state"],"reason":String(q.get("explanation",""))}
	var note := "The fragment screen sorts only the complete fragments of one fractured lot."
	if crush.is_empty():
		return step(title, "Recovery", NEXT, "No whole specimen is left to fracture. Recover one. " + note, {"module":"Recovery"})
	var blocked: bool = crush["state"] != "ready"
	return step(title, "Research • " + String(crush["lot"]), BLOCKED if blocked else NEXT,
		("Blocked: " + String(crush["reason"]) + "\n" if blocked and not String(crush["reason"]).is_empty() else "") + note, {"lot":crush["lot"],"question_id":crush["question_id"]})

static func question_plan(item: Dictionary, s: Dictionary) -> Array[Dictionary]:
	var steps: Array[Dictionary] = [acquire_step(s, false)]
	var lot := String(item.get("lot",""))
	var qid := String(item.get("question_id",""))
	var state := String(item.get("state",""))
	var note := String(item.get("requirements",""))
	if qid == "fragments":
		# Sorting needs the fragment screen, which has its own plan.
		for part in Planner.recommend(s):
			if part["id"] == "instrument:fragments":
				return fragment_screen_plan(part, s)
	if state == "INSTRUMENT REQUIRED":
		# Everything a specimen can still be asked has a part you can make.
		for part in Planner.recommend(s):
			if part["id"] == "instrument:" + qid:
				steps.append_array(for_item(part, s)["steps"])
				return steps
		steps.append(step(String(item["title"]), "—", FUTURE, note))
	else:
		var s_state := NEXT if state == "EXPERIMENT AVAILABLE" else BLOCKED
		steps.append(step(String(item["title"]), "Research • " + lot, s_state, note, {"lot":lot,"question_id":qid}))
	return steps

## Returns {"steps": [...], "done": n, "total": m, "next": step-or-empty}.
static func for_item(item: Dictionary, s: Dictionary) -> Dictionary:
	var id := String(item.get("id",""))
	var steps: Array[Dictionary] = []
	if Planner.PROTOTYPE_PATHS.has(id) and item.has("prototype"):
		steps = prototype_plan(id, item, s)
	elif id == "optics":
		steps = optics_plan(item, s)
	elif id == "endurance":
		steps = endurance_plan(s)
	elif id == "battery":
		steps = battery_plan(s)
	elif id == "instrument:fragments":
		steps = fragment_screen_plan(item, s)
	elif id == "arm":
		steps = arm_plan(s)
	elif id in ["instrument:higher_load", "instrument:burn"]:
		steps = lab_part_plan(item, s)
	elif id == "acoustics":
		steps = vibration_plan(item, s)
	elif id == "instrument:xrf":
		steps = xrf_plan(item, s)
	elif id == "instrument:metrology":
		if item.get("state") == "PROTOTYPE INSTALLED":
			steps.append(step(String(STEP_TITLES["install_metrology"]), "Research", DONE))
			steps.append(metrology_use(s))
		elif item.has("question_id"):
			steps.append(acquire_step(s, false))
			var current := {"lot":item["lot"],"question_id":item["question_id"],"state":"ready" if item["state"] == "EXPERIMENT AVAILABLE" else "blocked","reason":""}
			steps.append_array(lot_route(record_for(s, String(item["lot"])), Planner.COMPONENT_PATH + ["install_metrology"], current))
		else:
			steps.append(acquire_step(s, true, String(item.get("requirements",""))))
			steps[-1]["part"] = "conductor"
	elif item.has("dependencies"):
		steps = dependency_plan(item["dependencies"], s)
	elif item.has("question_id"):
		steps = question_plan(item, s)
	else:
		steps.append(step(String(item.get("title","")), "—", FUTURE, String(item.get("requirements",""))))
	# Exactly one primary NEXT: the first actionable step. Other ready steps stay READY.
	var next := {}
	var done := 0
	for row in steps:
		if row["state"] in [DONE, SKIPPED]:
			done += 1
		elif next.is_empty() and row["state"] in [NEXT, READY, BLOCKED]:
			if row["state"] == READY:
				row["state"] = NEXT
			next = row
		elif row["state"] == NEXT:
			row["state"] = READY
	return {"steps":steps,"done":done,"total":steps.size(),"next":next}

static func header(plan: Dictionary) -> String:
	return "PLAN — do these in order (%d of %d done)" % [plan["done"], plan["total"]]

static func row_text(index: int, row: Dictionary) -> String:
	return "%d. [%s] %s — %s" % [index + 1, label(row["state"]), row["title"], row["where"]]

static func plan_text(plan: Dictionary) -> String:
	var lines: Array[String] = [header(plan)]
	var steps: Array = plan["steps"]
	for i in steps.size():
		lines.append(row_text(i, steps[i]))
		if not String(steps[i]["note"]).is_empty() and steps[i]["state"] != DONE:
			lines.append("     " + String(steps[i]["note"]).replace("\n", "\n     "))
	return "\n".join(lines)
