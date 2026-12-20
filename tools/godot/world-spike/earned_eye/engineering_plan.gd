extends RefCounted
## Read-only ordered plan for an Engineering project (owner request 2026-12-20:
## "put the plan in order so I know what I need to do for that engineering
## feature"). Every step's state is derived from data the planner already
## reads: native question states, physical receipts, installed hardware and
## the dependency graph. Nothing here runs a test, consumes stock or grants
## hardware, and a step that has no implemented recipe says so instead of
## pretending to be reachable.
const Planner = preload("res://earned_eye/engineering_planner.gd")
const Dependencies = preload("res://earned_eye/engineering_dependencies.gd")

const DONE := "done"
const NEXT := "next"
const READY := "ready"
const BLOCKED := "blocked"
const TODO := "todo"
const FUTURE := "future"

const STEP_TITLES := {
	"inspect":"Inspect the specimen optically",
	"electrical":"Screen electrical resistance",
	"thermal":"Measure thermal response",
	"melt":"Run a melt / phase test",
	"refine":"Separate and refine the material",
	"qualify_electrical":"Qualify refined feed for electrical use",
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
}

## Optical Lens Mk I route on one lot (docs/OPTICAL_LENS_MK1.md).
const LENS_ROUTE := ["inspect","thermal","melt","cast_blank","qualify_lens","form_lens","inspect_lens","install_lens"]

static func label(state: String) -> String:
	match state:
		DONE: return "DONE"
		NEXT: return "NEXT"
		READY: return "READY"
		BLOCKED: return "BLOCKED"
		FUTURE: return "NOT IN THIS BUILD YET"
		_: return "TO DO"

static func color(state: String) -> Color:
	match state:
		DONE: return Color("6bcf7f")
		NEXT, READY: return Color("ffd166")
		BLOCKED: return Color("ff6b6b")
		FUTURE: return Color("7f8c8c")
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
	for id in route:
		var q := question_of(record, id)
		var title := String(STEP_TITLES.get(id, q.get("question", id)))
		var where := "Research" + (" • " + lot if not lot.is_empty() else "")
		var state := TODO
		var note := String(Planner.PURPOSES.get(id, ""))
		var extra := {}
		if q.get("state") == "investigated":
			state = DONE
			note = ""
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
		for qid in route:
			steps.append(step(String(STEP_TITLES.get(qid, qid)), "Research", TODO, String(Planner.PURPOSES.get(qid, ""))))
	if id == "solar":
		steps.append(step("Check the added solar generation", "Power", NEXT if complete else TODO, "Output scales with current light; none in darkness.", {"module":"Power"} if complete else {}))
		steps.append(step("Larger rated solar arrays", "—", FUTURE, "No native recipe for rated arrays exists yet."))
	else:
		steps.append(step("Run a bounded ground trial", "Power", NEXT if complete else TODO, "Stow both arms first; about 4 s and 400 J per trial; use the brake to stop.", {"module":"Power"} if complete else {}))
		steps.append(step("Flight propulsion", "—", FUTURE, "Reaction mass, thrust physics and flight hardware are not implemented."))
	return steps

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
		var where := "Research" if not extra.is_empty() else ("—" if state == FUTURE else "Research")
		steps.append(step(String(row["title"]), where, state, "" if state == DONE else String(row["reason"]), extra))
	return steps

## A lot whose glass failed transmission or whose lens failed QC cannot make a lens.
static func lens_dead(record: Dictionary) -> bool:
	return String(question_of(record, "qualify_lens").get("explanation","")).contains("not suitable") \
		or String(question_of(record, "inspect_lens").get("explanation","")).contains("QC failed")

## The lot furthest along the lens route; ties prefer one whose next step can run now.
static func lens_lot(s: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var best_rank := -1
	for r in records(s):
		if lens_dead(r):
			continue
		var rank := 0
		var ready := false
		for id in LENS_ROUTE:
			var q := question_of(r, id)
			if q.get("state") == "investigated":
				rank += 2
			else:
				ready = q.get("state") == "ready"
				break
		if ready:
			rank += 1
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
		step("Run the optical power test", "Engineering • Run optical power test", DONE if online else (NEXT if powered else TODO), "" if online else "Tests the surviving optical head; it is not assumed to work."),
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
			var current := {}
			for id in LENS_ROUTE:
				var q := question_of(record, id)
				if q.get("state") != "investigated":
					current = {"lot":record["lot"],"question_id":id,"state":String(q.get("state","blocked")),"reason":String(q.get("explanation",""))}
					break
			steps.append_array(lot_route(record, LENS_ROUTE, current))
	var px := int(lens.get("resolution_px", 160)) if installed else 160
	steps.append(step("Colour imaging sensor", "—", FUTURE, "A lens sharpens the %d px monochrome feed; colour needs a new sensor, and no sensor recipe exists yet." % px))
	return steps

static func endurance_plan(s: Dictionary) -> Array[Dictionary]:
	var p: Dictionary = s.get("survival_energy", {})
	var resting := bool(p.get("hibernate", false))
	return [
		step("Turn off unused circuits (optics, thermal)", "Power", DONE if resting else NEXT, "", {} if resting else {"module":"Power"}),
		step("Hibernate and recharge toward a target reserve", "Recovery", NEXT if resting else TODO, "Passive charging through the surviving solar fragment.", {"module":"Recovery"} if resting else {}),
		step("Restart the CPU once reserve has recovered", "Power", TODO, "Circuits never restart automatically."),
	]

static func arm_plan(s: Dictionary) -> Array[Dictionary]:
	var online := bool(s.get("eye_online", false))
	var have := not records(s).is_empty()
	return [
		step("Restore optics", "Engineering • Optical head recovery", DONE if online else NEXT, "Arm commands need a working view."),
		step("Recover a specimen with the surviving port arm", "Recovery", DONE if have else (NEXT if online else TODO), "", {"module":"Recovery"} if online and not have else {}),
		step("Repair or replace the damaged arm", "—", FUTURE, "No actuator repair recipe exists yet."),
	]

static func xrf_plan(item: Dictionary, s: Dictionary) -> Array[Dictionary]:
	var state := String(item.get("state",""))
	var installed: bool = state in ["REFERENCE CHECK REQUIRED","PROTOTYPE REFERENCE CHECKED"] or item.get("question_id") == "calibrate_xrf"
	var checked: bool = state == "PROTOTYPE REFERENCE CHECKED"
	var steps: Array[Dictionary] = [step("Make a QC-passed electrical conductor", "Research", DONE if installed or item.get("question_id") == "install_xrf" else NEXT, "Same first eight steps as the solar route.")]
	var current := {"lot":item.get("lot",""),"question_id":item.get("question_id",""),"state":"ready" if state == "EXPERIMENT AVAILABLE" else "blocked","reason":""}
	for qid in ["install_xrf","calibrate_xrf"]:
		var done: bool = installed if qid == "install_xrf" else checked
		var row := step(String(STEP_TITLES[qid]), "Research", DONE if done else TODO)
		if not done and current["question_id"] == qid:
			row["state"] = NEXT if current["state"] == "ready" else BLOCKED
			row["lot"] = current["lot"]
			row["question_id"] = qid
		steps.append(row)
	steps.append(step(String(STEP_TITLES["scan_xrf"]), "Research", NEXT if checked else TODO, "Elemental screening only; not a compound identity."))
	return steps

static func question_plan(item: Dictionary, s: Dictionary) -> Array[Dictionary]:
	var steps: Array[Dictionary] = [acquire_step(s, false)]
	var lot := String(item.get("lot",""))
	var qid := String(item.get("question_id",""))
	var state := String(item.get("state",""))
	var note := String(item.get("requirements",""))
	if state == "INSTRUMENT REQUIRED":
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
	elif id == "arm":
		steps = arm_plan(s)
	elif id == "instrument:xrf":
		steps = xrf_plan(item, s)
	elif id == "instrument:metrology":
		if item.get("state") == "PROTOTYPE INSTALLED":
			steps.append(step(String(STEP_TITLES["install_metrology"]), "Research", DONE))
			steps.append(step("Measure apparent density on an intact, unheated sample", "Research", NEXT, "Each measurement is its own 50 J experiment."))
		elif item.has("question_id"):
			steps.append(acquire_step(s, false))
			var current := {"lot":item["lot"],"question_id":item["question_id"],"state":"ready" if item["state"] == "EXPERIMENT AVAILABLE" else "blocked","reason":""}
			steps.append_array(lot_route(record_for(s, String(item["lot"])), Planner.COMPONENT_PATH + ["install_metrology"], current))
		else:
			steps.append(acquire_step(s, true, String(item.get("requirements",""))))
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
		if row["state"] == DONE:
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
