extends RefCounted
## Deterministic checks for the ordered Engineering plan. Synthetic read-only
## observations, not gameplay saves or evidence about authored specimens.
const Planner = preload("res://earned_eye/engineering_planner.gd")
const Plan = preload("res://earned_eye/engineering_plan.gd")
const GoalChecks = preload("res://earned_eye/goal_guidance_checks.gd")

static func states(plan: Dictionary) -> Array:
	var out: Array = []
	for row in plan["steps"]:
		out.append(row["state"])
	return out

static func item(entries: Array, id: String) -> Dictionary:
	for e in entries:
		if e["id"] == id:
			return e
	return {}

static func verify() -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	# Every recommended project, blind opening through refined stock, gets a plan
	# with at most one primary NEXT step and never an empty list.
	var lot := GoalChecks.refined("lot-04")
	var opening := {"eye_online":false,"ready":true,"energy_j":5000.0,"integrity":{"sensors":1.0,"computation":1.0},"survival_energy":{"generation_w":50.0,"net_w":-2.0,"critical":false,"hibernate":false},"campaign_research":[]}
	var stocked := opening.duplicate(true)
	stocked["eye_online"] = true
	stocked["campaign_research"] = [lot]
	var all_ok := true
	var bad := ""
	for s in [opening, stocked]:
		for e in Planner.recommend(s):
			var plan := Plan.for_item(e, s)
			if plan["steps"].is_empty() or states(plan).count(Plan.NEXT) > 1 or plan["done"] > plan["total"]:
				all_ok = false
				bad = e["id"]
	results.append({"name":"every Engineering project has a non-empty ordered plan with one primary next step"+("" if all_ok else " (failed: "+bad+")"),"ok":all_ok})
	# Solar: the full route is shown in order and the planner's current question is the next step.
	var entries := Planner.recommend(stocked)
	var solar := item(entries, "solar")
	var plan := Plan.for_item(solar, stocked)
	var titles: Array = []
	for row in plan["steps"]:
		titles.append(row["title"])
	var route_len: int = Planner.COMPONENT_PATH.size() + Planner.PROTOTYPE_PATHS["solar"].size()
	results.append({"name":"solar plan lists acquire, every route step, then use and future steps","ok":plan["total"] == route_len + 3 and titles[0].begins_with("Recover") and titles.find("Install the collector") > titles.find("Form a solar collector")})
	var nxt: Dictionary = plan["next"]
	results.append({"name":"solar plan marks finished research done and the native blocker as the next step","ok":plan["done"] == 6 and nxt.get("question_id") == "qualify_electrical" and nxt.get("lot") == "lot-04" and nxt.get("state") == Plan.BLOCKED and String(nxt.get("note","")).contains("Seat the processed lot")})
	results.append({"name":"future solar arrays are labeled as not in this build","ok":plan["steps"][-1]["state"] == Plan.FUTURE and Plan.label(Plan.FUTURE) == "NOT IN THIS BUILD YET"})
	# No viable stock: the first step sends the player to Recovery.
	var empty := opening.duplicate(true)
	var solar_empty := Plan.for_item(item(Planner.recommend(empty), "solar"), empty)
	results.append({"name":"without usable stock the plan starts with recovering a specimen","ok":solar_empty["next"].get("module") == "Recovery" and solar_empty["done"] == 0})
	# Installed drive: route complete, next is the bounded trial in Power, flight stays future.
	var driven := stocked.duplicate(true)
	driven["survival_energy"]["drive_force_n"] = 182.0
	var prop := Plan.for_item(item(Planner.recommend(driven), "propulsion"), driven)
	results.append({"name":"installed drive marks route done and points to a ground trial in Power","ok":prop["next"].get("module") == "Power" and prop["done"] == prop["total"] - 2 and prop["steps"][-1]["title"] == "Flight propulsion"})
	# Optics: blind but powered -> step 1 done, step 2 next; online -> camera upgrade only future.
	var optics := Plan.for_item(item(Planner.recommend(opening), "optics"), opening)
	results.append({"name":"powered blind probe: optical power test is next, the lens waits for a view","ok":states(optics) == [Plan.DONE, Plan.NEXT, Plan.TODO, Plan.FUTURE]})
	var online := Plan.for_item(item(Planner.recommend(stocked), "optics"), stocked)
	var ost := states(online)
	results.append({"name":"working optics: the Lens Mk I route is listed in order on the melted lot","ok":online["total"] == 2 + Plan.LENS_ROUTE.size() + 1 and ost.slice(0, 5) == [Plan.DONE, Plan.DONE, Plan.DONE, Plan.DONE, Plan.DONE] and online["next"].get("question_id") == "cast_blank" and online["next"].get("lot") == "lot-04" and ost[-1] == Plan.FUTURE})
	var fitted := stocked.duplicate(true)
	fitted["optical_lens"] = {"installed":true,"resolution_px":285.0,"baseline_px":160,"lot":"lot-04","transmission":0.53}
	var lensed := Plan.for_item(item(Planner.recommend(fitted), "optics"), fitted)
	results.append({"name":"installed lens: every lens step done, only the colour sensor is future","ok":lensed["done"] == lensed["total"] - 1 and lensed["next"].is_empty() and String(lensed["steps"][-1]["note"]).contains("285 px") and item(Planner.recommend(fitted), "optics")["why"].contains("285 px")})
	var dead := GoalChecks.refined("lot-09")
	dead["questions"].append({"id":"cast_blank","state":"investigated","explanation":"Cast blank stored."})
	dead["questions"].append({"id":"qualify_lens","state":"investigated","explanation":"Transmitted 21% through 10 mm (lens needs 50%): not suitable for a lens."})
	var dead_s := stocked.duplicate(true)
	dead_s["campaign_research"] = [dead, lot]
	var lens_plan := Plan.for_item(item(Planner.recommend(dead_s), "optics"), dead_s)
	results.append({"name":"a blank that failed transmission is skipped for another lot","ok":lens_plan["next"].get("lot") == "lot-04"})
	# Arm and vibration sensor never pretend an unimplemented recipe is reachable.
	var arm := Plan.for_item(item(Planner.recommend(stocked), "arm"), stocked)
	results.append({"name":"manipulator plan credits the recovered specimen and marks repair as future","ok":states(arm) == [Plan.DONE, Plan.DONE, Plan.FUTURE]})
	var acoustic := Plan.for_item(item(Planner.recommend(stocked), "acoustics"), stocked)
	results.append({"name":"vibration sensor plan comes from the prerequisite graph and ends in a future design step","ok":acoustic["total"] >= 3 and acoustic["steps"][-1]["state"] == Plan.FUTURE})
	# Plans are read-only: building one does not change the snapshot.
	var before := var_to_str(stocked)
	for e in Planner.recommend(stocked):
		Plan.for_item(e, stocked)
	results.append({"name":"building plans never mutates the snapshot","ok":var_to_str(stocked) == before})
	var text := Plan.plan_text(plan)
	results.append({"name":"plan text numbers steps and names where to do each one","ok":text.begins_with("PLAN — do these in order (6 of ") and text.contains("[NEXT]") == false and text.contains("[BLOCKED] Qualify refined feed for electrical use — Research • lot-04")})
	return results
