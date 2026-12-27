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

## Native explanations that can never clear on the same lot. A plan whose next
## step waits on one of these sends the player to a dead end.
const DEAD_ENDS := ["Intact raw feedstock required","already recorded","already completed","already manufactured","committed to","identity occupied","Shortfall:","not suitable","QC failed","Untested intact pre-heating sample","Unprocessed physical specimen or complete original fragments required","Complete original specimen mass required"]
const MODULES := ["Power","Recovery","Research","Engineering"]

## Smoke check for every Engineering plan in one live snapshot (used by the
## headless campaign playtest at every experiment). Returns readable problems;
## empty means every plan is well formed, its next step exists in Research or
## a real module, and it is not a dead end.
static func unfinished_steps(plan: Dictionary) -> Array:
	return plan["steps"].filter(func(row): return row["state"] not in [Plan.DONE, Plan.SKIPPED, Plan.FUTURE])

static func audit(s: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	for e in Planner.recommend(s):
		var plan := Plan.for_item(e, s)
		var id := String(e["id"])
		var st := states(plan)
		if plan["steps"].is_empty():
			problems.append(id + ": empty plan")
			continue
		if st.count(Plan.NEXT) > 1:
			problems.append(id + ": more than one NEXT step")
		var nxt: Dictionary = plan["next"]
		if nxt.has("question_id"):
			var record := Plan.record_for(s, String(nxt.get("lot","")))
			var q := Plan.question_of(record, String(nxt["question_id"]))
			if q.is_empty():
				problems.append("%s: next step %s on %s does not exist in Research" % [id, nxt["question_id"], nxt.get("lot","")])
			elif q.get("state") not in ["ready","blocked"]:
				problems.append("%s: next step %s on %s is %s, not actionable" % [id, nxt["question_id"], nxt["lot"], q.get("state")])
			else:
				if (q["state"] == "ready") != (nxt["state"] == Plan.NEXT):
					problems.append("%s: next step %s shows %s but Research says %s" % [id, nxt["question_id"], nxt["state"], q["state"]])
				for dead in DEAD_ENDS:
					if String(q.get("explanation","")).contains(dead):
						problems.append("%s: next step %s on %s is a dead end: %s" % [id, nxt["question_id"], nxt["lot"], q["explanation"]])
		elif nxt.has("module"):
			if String(nxt["module"]) not in MODULES:
				problems.append("%s: next step opens unknown module %s" % [id, nxt["module"]])
		elif nxt.has("project"):
			if Planner.recommend(s).filter(func(x): return x["id"] == nxt["project"]).is_empty():
				problems.append("%s: next step opens missing project %s" % [id, nxt["project"]])
		elif not nxt.is_empty():
			problems.append("%s: next step \"%s\" has nowhere to go" % [id, nxt.get("title","")])
		# An unfinished plan always says what to do next, unless everything left
		# is explicitly future (no recipe or instrument in this build yet).
		if nxt.is_empty():
			var open: Array = unfinished_steps(plan)
			if not open.is_empty():
				problems.append("%s: unfinished, but no step is actionable (first open step: %s, %s)" % [id, open[0]["title"], open[0]["state"]])
		# Finished hardware never leaves an outstanding route step behind.
		if e["state"] in ["PROTOTYPE INSTALLED","GROUND PROTOTYPE INSTALLED"]:
			for row in plan["steps"]:
				if String(row["title"]).begins_with("Install") and row["state"] != Plan.DONE:
					problems.append("%s: installed, but the plan still says %s" % [id, row["title"]])
		if id == "battery" and e["state"] == "PROTOTYPE INSTALLED" and not nxt.is_empty():
			problems.append("battery: installed, but the plan still points at " + str(nxt.get("title","")))
	return problems

static func specimen_target_regressions() -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	for id in ["scan_xrf", "measure_density"]:
		var reason: String = Plan.PERMANENT_BLOCKERS[id][0]
		var used := {"lot":"used","provenance":"physical intake receipt","questions":[GoalChecks.question(id,"blocked",reason)]}
		var waiting := {"lot":"waiting","provenance":"physical intake receipt","questions":[GoalChecks.question(id,"blocked","Seat lot in zero-load fixture")]}
		var ready := {"lot":"ready","provenance":"physical intake receipt","questions":[GoalChecks.question(id,"ready")]}
		for lots in [[used,waiting,ready],[ready,waiting,used]]:
			results.append({"name":id + ": ready wins in either order","ok":Plan.question_target({"campaign_research":lots},id).get("lot") == "ready"})
		results.append({"name":id + ": temporary blocker wins over permanent blocker","ok":Plan.question_target({"campaign_research":[used,waiting]},id).get("lot") == "waiting"})
		results.append({"name":id + ": permanently blocked stock has no target","ok":Plan.question_target({"campaign_research":[used]},id).is_empty()})
	return results

static func verify() -> Array[Dictionary]:
	var results: Array[Dictionary] = specimen_target_regressions()
	results.append({"name":"audit identifies unfinished implemented work","ok":unfinished_steps({"steps":[{"state":Plan.DONE},{"state":Plan.TODO}]}).size() == 1})
	results.append({"name":"audit permits future-only work","ok":unfinished_steps({"steps":[{"state":Plan.DONE},{"state":Plan.FUTURE}]}).is_empty()})
	results.append({"name":"audit permits completed and skipped work","ok":unfinished_steps({"steps":[{"state":Plan.DONE},{"state":Plan.SKIPPED}]}).is_empty()})
	results.append({"name":"future work cannot hide an unfinished implemented step","ok":unfinished_steps({"steps":[{"state":Plan.TODO},{"state":Plan.FUTURE}]}).size() == 1})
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
	results.append({"name":"installed drive marks route done and points to a ground trial in Power","ok":prop["next"].get("module") == "Power" and prop["done"] == prop["total"] - 10 and prop["steps"][-1]["title"] == "Hop flight" and prop["steps"][-1]["state"] == Plan.TODO and prop["steps"][-3]["title"] == "Mount the thruster on the wreck" and prop["steps"][-4]["title"] == "Strip the wreck to a flight core" and prop["steps"][-6]["title"] == "Machine a cold-gas nozzle and valve" and prop["steps"][-9]["title"] == "Measure local gravity (timed drop)" and prop["steps"][-8]["title"] == "Find rock that gives off gas when heated" and prop["steps"][-7]["title"] == "Capture the gas as propellant"})
	var toured := driven.duplicate(true)
	toured["has_driven"] = true
	var melted := GoalChecks.refined("lot-02")
	melted["questions"].append({"id":"drop_test","state":"blocked","explanation":"Melted specimens are no longer whole"})
	melted["questions"].append({"id":"outgas_test","state":"blocked","explanation":"Melting already drove off its volatiles"})
	var sound := {"lot":"lot-08","provenance":"physical intake receipt","intact_mass_kg":0.1,"collected_mass_kg":0.1,"questions":[GoalChecks.question("inspect","ready"),GoalChecks.question("drop_test","ready"),GoalChecks.question("outgas_test","ready")]}
	toured["campaign_research"] = [melted, sound]
	var tour := Plan.for_item(item(Planner.recommend(toured), "propulsion"), toured)
	results.append({"name":"once the probe has driven, the gravity drop leads, on a sample that can still be dropped","ok":tour["next"].get("question_id") == "drop_test" and tour["next"].get("lot") == "lot-08"})
	sound["questions"] = [GoalChecks.question("inspect","ready"),GoalChecks.question("drop_test","investigated"),{"id":"outgas_test","state":"investigated","explanation":"5.2% gas: promising propellant"},{"id":"capture_gas","state":"blocked","explanation":"Seat the specimen at the fixture"}]
	var capture := Plan.capture_step(toured, true)
	results.append({"name":"a sample is looked at before its gas is captured","ok":capture.get("question_id") == "inspect" and capture.get("lot") == "lot-08"})
	var dropped := driven.duplicate(true)
	var drop_specimen := {"lot":"lot-01","provenance":"physical intake receipt","intact_mass_kg":0.05,"collected_mass_kg":0.05,"questions":[GoalChecks.question("drop_test","investigated")]}
	dropped["campaign_research"] = [drop_specimen]
	var measured := Plan.for_item(item(Planner.recommend(dropped), "propulsion"), dropped)
	results.append({"name":"a recorded drop test marks local gravity measured on the propulsion plan","ok":measured["steps"][-9]["state"] == Plan.DONE and audit(dropped).is_empty()})
	var gassy := driven.duplicate(true)
	gassy["campaign_research"] = [{"lot":"lot-02","provenance":"physical intake receipt","intact_mass_kg":0.05,"collected_mass_kg":0.05,"questions":[{"id":"outgas_test","state":"investigated","explanation":"Released gas equal to 0.1% of its mass at 373 K: too little gas to be worth capturing."}]},{"lot":"lot-08","provenance":"physical intake receipt","intact_mass_kg":0.05,"collected_mass_kg":0.05,"questions":[GoalChecks.question("outgas_test","ready")]}]
	var gas_plan := Plan.for_item(item(Planner.recommend(gassy), "propulsion"), gassy)
	results.append({"name":"a dry rock sends the plan to test another for gas","ok":gas_plan["steps"][-8]["state"] == Plan.TODO and String(gas_plan["steps"][-8]["note"]).begins_with("1 tested so far") and audit(gassy).is_empty()})
	gassy["campaign_research"][1]["questions"] = [{"id":"outgas_test","state":"investigated","explanation":"Released gas equal to 9.0% of its mass at 373 K: promising propellant feedstock."}]
	var found := Plan.for_item(item(Planner.recommend(gassy), "propulsion"), gassy)
	results.append({"name":"a gas-rich rock marks the propellant source found","ok":found["steps"][-8]["state"] == Plan.DONE})
	gassy["campaign_research"][1]["questions"].append(GoalChecks.question("capture_gas","ready"))
	var cap := Plan.for_item(item(Planner.recommend(gassy), "propulsion"), gassy)
	results.append({"name":"after a gas-rich result, capturing it is the next propulsion step when nothing else leads","ok":cap["steps"][-7]["question_id"] == "capture_gas" if cap["steps"][-7].has("question_id") else cap["steps"][-7]["state"] == Plan.TODO})
	# Slice 4C: a QC-passed part can become the thruster once the gas is banked.
	var thr := gassy.duplicate(true)
	thr["campaign_research"][1]["questions"] = [{"id":"outgas_test","state":"investigated","explanation":"Released gas equal to 9.0% of its mass at 373 K: promising propellant feedstock."},GoalChecks.question("capture_gas","investigated")]
	thr["campaign_research"][0]["questions"] = [GoalChecks.question("drop_test","investigated"),GoalChecks.question("form_thruster","ready")]
	var tplan := Plan.for_item(item(Planner.recommend(thr), "propulsion"), thr)
	results.append({"name":"with gas banked, machining the nozzle is a listed propulsion step","ok":tplan["steps"][-6]["title"] == "Machine a cold-gas nozzle and valve" and tplan["steps"][-6]["state"] in [Plan.NEXT, Plan.TODO]})
	thr["campaign_research"][0]["questions"] = [GoalChecks.question("drop_test","investigated"),GoalChecks.question("form_thruster","investigated"),GoalChecks.question("test_thruster","investigated")]
	thr["flight_readiness"] = {"thruster_installed":true,"reference_hop_m":1.0,"reference_hop_kg":2.6,"propellant_kg":0.0036,"can_fly":false}
	var hop := Plan.for_item(item(Planner.recommend(thr), "propulsion"), thr)
	results.append({"name":"installed thruster: route steps done, hop waits on gas and states the propellant gap","ok":hop["steps"][-6]["state"] == Plan.DONE and hop["steps"][-5]["state"] == Plan.DONE and hop["steps"][-4]["state"] == Plan.TODO and hop["steps"][-3]["state"] == Plan.DONE and hop["steps"][-1]["state"] == Plan.TODO and String(hop["steps"][-1]["note"]).contains("2.60 kg") and String(hop["steps"][-1]["note"]).contains("3.6 g")})
	# Slice 5B: the hop leads only when native readiness says it can fly, and is done once flown.
	var ready := thr.duplicate(true)
	ready["flight_readiness"] = {"thruster_installed":true,"reference_hop_m":1.0,"reference_hop_kg":3.97,"min_hop_m":0.10,"min_hop_kg":1.2,"propellant_kg":4.0,"range_m":1.01,"can_fly":true,"hops_flown":0}
	var lead_hop := Plan.hop_step(ready, true)
	results.append({"name":"a fundable hop is next in Power","ok":lead_hop["state"] == Plan.NEXT and lead_hop.get("module") == "Power" and Plan.hop_step(ready, false)["state"] == Plan.TODO})
	ready["flight_readiness"]["hops_flown"] = 1
	ready["flight_readiness"]["last_hop_result"] = "Hop complete: 1.00 m forward"
	var flown := Plan.hop_step(ready, true)
	results.append({"name":"a flown hop is done and quotes the native result","ok":flown["state"] == Plan.DONE and String(flown["note"]).contains("Hop complete")})
	# Slice 5E: the hop destination follows the hop; it leads once a 0.8 m hop is fundable.
	var dest := ready.duplicate(true)
	dest["flight_readiness"]["hops_flown"] = 0
	dest["outcrop_d"] = {"remaining_kg":40.0,"extracted_kg":0.0,"cuts":0}
	dest["probe_x"] = 0.0
	var dplan := Plan.for_item(item(Planner.recommend(dest), "propulsion"), dest)
	results.append({"name":"outcrop D is the last propulsion step when this world has it","ok":dplan["steps"][-1]["title"] == "Hop to outcrop D and drill it" and dplan["steps"][-2]["title"] == "Hop flight" and Plan.for_item(item(Planner.recommend(ready), "propulsion"), ready)["steps"][-1]["title"] == "Hop flight"})
	var dlead := Plan.destination_step(dest, true)
	results.append({"name":"a fundable 0.8 m hop makes outcrop D next in Power","ok":dlead["state"] == Plan.NEXT and dlead.get("module") == "Power" and String(dlead["note"]).contains("ridge") and Plan.destination_step(dest, false)["state"] == Plan.TODO})
	dest["flight_readiness"]["range_m"] = 0.5
	results.append({"name":"a hop too short for D does not lead","ok":Plan.destination_step(dest, true)["state"] == Plan.TODO})
	dest["probe_x"] = -0.8
	var landed := Plan.destination_step(dest, true)
	results.append({"name":"landed at D, drilling it is next in Recovery and says there is no cut route","ok":landed["state"] == Plan.NEXT and landed.get("module") == "Recovery" and String(landed["note"]).contains("no cut route")})
	dest["outcrop_d"]["extracted_kg"] = 1.0
	results.append({"name":"drilled rock from D completes the step","ok":Plan.destination_step(dest, true)["state"] == Plan.DONE})
	# Outcrop E: optional, before the bake, never leads; quotes its measured gas.
	dest["outcrop_e"] = {"remaining_kg":40.0,"extracted_kg":0.0}
	dest["outcrop_e_gas"] = {"measured":false}
	var floor_titles: Array = Plan.for_item(item(Planner.recommend(dest), "propulsion"), dest)["steps"].map(func(x): return x["title"])
	var floor_at := floor_titles.find("Drive to outcrop E and drill it")
	results.append({"name":"outcrop E is offered before the bake and never leads","ok":floor_at >= 0 and floor_titles.find("Bake drilled rock for propellant") == floor_at + 1 and Plan.floor_step(dest)["state"] == Plan.TODO})
	dest["outcrop_e"]["extracted_kg"] = 0.5
	dest["outcrop_e_gas"] = {"measured":true,"gas_fraction":0.106}
	results.append({"name":"drilled outcrop E is done and quotes its gas","ok":Plan.floor_step(dest)["state"] == Plan.DONE and String(Plan.floor_step(dest)["note"]).contains("10.6%")})
	# Sun furnace: offered after outcrop E, never leads, and reports its load.
	dest["sun_furnace"] = {"built":false,"build_kg":8.0,"max_load_kg":9.0}
	var kiln_titles: Array = Plan.for_item(item(Planner.recommend(dest), "propulsion"), dest)["steps"].map(func(x): return x["title"])
	results.append({"name":"the sun furnace is offered right after outcrop E and never leads","ok":kiln_titles.find("Build a sun furnace on the basin floor") == floor_at + 1 and Plan.furnace_step(dest)["state"] == Plan.TODO and String(Plan.furnace_step(dest)["note"]).contains("8 kg")})
	dest["sun_furnace"] = {"built":true,"gas_made_kg":0.318,"load":{"baked":0.4,"done":false}}
	results.append({"name":"a built furnace is done and says how far its load has baked","ok":Plan.furnace_step(dest)["state"] == Plan.DONE and String(Plan.furnace_step(dest)["note"]).contains("0.32 kg") and String(Plan.furnace_step(dest)["note"]).contains("40% baked")})
	dest["furnace_tender"] = {"built":false,"build_kg":3.0,"jar_max_kg":4.0}
	var after: Array = Plan.for_item(item(Planner.recommend(dest), "propulsion"), dest)["steps"]
	var bot_at: int = after.map(func(x): return x["title"]).find("Build a furnace tender")
	results.append({"name":"a built furnace offers its tender next, and a built one says what is in the jar","ok":bot_at == floor_at + 2 and after[bot_at]["state"] == Plan.TODO and Plan.tender_step({"furnace_tender":{"built":true,"jar_kg":1.25,"status":""}})["note"].contains("1.25 kg")})
	# Salvage: offered once a section lies on the floor, waits on the furnace, done when the wheels are on.
	dest["salvage"] = {"hulks":[], "parts":[]}
	var metal_title := "Cast road wheels from the wreck"
	var without: Array = Plan.for_item(item(Planner.recommend(dest), "propulsion"), dest)["steps"].map(func(x): return x["title"])
	dest["salvage"] = {"hulks":[{"section":"main-engine"}], "scrap_kg":3.0, "metal_kg":6.0, "max_melt_kg":6.0, "drive_mps":1.1, "parts":[{"id":"road-wheels","metal_kg":12.0,"cast":false}]}
	var with: Array = Plan.for_item(item(Planner.recommend(dest), "propulsion"), dest)["steps"].map(func(x): return x["title"])
	results.append({"name":"salvage appears once a section has fallen, after the tender","ok":not without.has(metal_title) and with.find(metal_title) == floor_at + 3})
	results.append({"name":"the salvage step says what is on board and never leads","ok":Plan.salvage_step(dest)["state"] == Plan.TODO and String(Plan.salvage_step(dest)["note"]).contains("6.0 kg of metal and 3.0 kg of scrap")})
	dest["salvage"]["parts"][0]["cast"] = true
	results.append({"name":"cast wheels finish the salvage step","ok":Plan.salvage_step(dest)["state"] == Plan.DONE})
	dest.erase("salvage")
	var seeing := Plan.eye_steps({"eye":{"range_m":17.0,"crags":2,"total":8,"mirror":1,"read":0}})
	results.append({"name":"the eye's steps show what is found, fitted and still open","ok":states({"steps":seeing}) == [Plan.DONE, Plan.DONE, Plan.TODO, Plan.TODO] and String(seeing[0]["note"]).contains("2 of 8")})
	dest["rift"] = {"crossed":false}
	var last_step: Dictionary = Plan.for_item(item(Planner.recommend(dest), "propulsion"), dest)["steps"][-1]
	results.append({"name":"the rift hop closes the propulsion plan and never leads","ok":last_step["title"] == "Hop the rift" and last_step["state"] == Plan.TODO})
	dest["rift"] = {"crossed":true}
	results.append({"name":"a crossed rift is done","ok":Plan.rift_step(dest)["state"] == Plan.DONE})
	dest.erase("rift")
	# Slice 5D: an active propellant run is the bake step's progress; the hop names the run.
	var running := thr.duplicate(true)
	running["propellant_run"] = {"active":true,"tank_kg":0.52,"target_kg":1.02,"batches":40}
	var rs := Plan.bake_step(running, true)
	results.append({"name":"an active propellant run leads in Recovery with its native progress","ok":rs["state"] == Plan.NEXT and rs.get("module") == "Recovery" and String(rs["note"]).contains("0.520 of 1.020 kg") and String(rs["note"]).contains("40 batches") and Plan.bake_step(running, false)["state"] == Plan.TODO})
	results.append({"name":"a hop short of gas points to the propellant run","ok":String(hop["steps"][-1]["note"]).contains("propellant run in Recovery")})
	# Slice 5C: strip the wreck to a flight core (Recovery), before the install.
	var strip := thr.duplicate(true)
	var secs := [{"id":"main-engine","stripped":true,"blocker":"Already cut free"},{"id":"debris-shield","stripped":false,"blocker":""},{"id":"main-tankage","stripped":false,"blocker":""}]
	strip["flight_core"] = {"mass_kg":2080.0,"core_mass_kg":1500.0,"stripped_count":1,"cutting":"","progress":0.0,"sections":secs}
	strip["flight_readiness"] = {"gravity_measured":true}
	var sl := Plan.strip_step(strip, true)
	results.append({"name":"a measured-gravity wreck with a cut still possible: stripping is next in Recovery","ok":sl["state"] == Plan.NEXT and sl.get("module") == "Recovery" and String(sl["note"]).begins_with("1 of 3 sections cut free; 2080 kg") and Plan.strip_step(strip, false)["state"] == Plan.TODO})
	strip["flight_core"]["sections"][1]["blocker"] = "Deploy the port arm with its tool fitted"
	var sb := Plan.strip_step(strip, true)
	results.append({"name":"a refused cut shows the native reason","ok":sb["state"] == Plan.BLOCKED and String(sb["note"]).begins_with("Blocked: Deploy the port arm")})
	strip["flight_core"]["cutting"] = "debris-shield"
	strip["flight_core"]["progress"] = 0.25
	results.append({"name":"a cut in progress reports native progress","ok":String(Plan.strip_step(strip, true)["note"]).contains("25%")})
	strip["flight_core"]["mass_kg"] = 1500.0
	strip["flight_core"]["cutting"] = ""
	results.append({"name":"a 1500 kg wreck is stripped to its flight core","ok":Plan.strip_step(strip, true)["state"] == Plan.DONE and String(Plan.strip_step(strip, true)["note"]).contains("1500 kg")})
	strip["flight_readiness"] = {"gravity_measured":false}
	strip["flight_core"]["mass_kg"] = 2500.0
	results.append({"name":"before the drop test, stripping waits","ok":Plan.strip_step(strip, true)["state"] == Plan.TODO})
	# Slice 5A: bake drilled outcrop rock for propellant.
	results.append({"name":"the propulsion plan lists baking drilled rock right before the hop","ok":hop["steps"][-2]["title"] == "Bake drilled rock for propellant" and hop["steps"][-2]["state"] == Plan.TODO})
	var bake := thr.duplicate(true)
	bake["bulk_degas"] = {"measured":true,"worthwhile":true,"blocker":"","baking":false,"batches":0,"progress":0.0,"gas_made_kg":0.0}
	var lead := Plan.bake_step(bake, true)
	results.append({"name":"measured gas-rich outcrop with nothing else leading: baking is next in Recovery","ok":lead["state"] == Plan.NEXT and lead.get("module") == "Recovery" and Plan.bake_step(bake, false)["state"] == Plan.TODO})
	results.append({"name":"a bake that cannot lead keeps the plan's single next step valid","ok":audit(bake).is_empty()})
	bake["bulk_degas"]["blocker"] = "Charge to 80.0 kJ first"
	var bblocked := Plan.bake_step(bake, true)
	results.append({"name":"a refused bake shows the native reason","ok":bblocked["state"] == Plan.BLOCKED and String(bblocked["note"]).begins_with("Blocked: Charge to") and bblocked.get("module") == "Recovery"})
	bake["bulk_degas"] = {"measured":true,"worthwhile":true,"blocker":"","baking":true,"batches":0,"progress":0.5,"gas_made_kg":0.0}
	results.append({"name":"a bake in progress shows its progress","ok":Plan.bake_step(bake, false)["note"] == "Baking: 50% done."})
	results.append({"name":"an unmeasured outcrop leaves baking to do","ok":Plan.bake_step({"bulk_degas":{"measured":false}}, true)["state"] == Plan.TODO})
	bake["bulk_degas"] = {"measured":true,"worthwhile":true,"blocker":"","baking":false,"batches":2,"progress":0.0,"gas_made_kg":0.026}
	var bdone := Plan.for_item(item(Planner.recommend(bake), "propulsion"), bake)
	results.append({"name":"banked batches mark baking done and state the gas made","ok":bdone["steps"][-2]["state"] == Plan.DONE and String(bdone["steps"][-2]["note"]).contains("26.0 g") and bdone["steps"][-1]["state"] == Plan.TODO})
	# Optics: blind but powered -> step 1 done, step 2 next; online -> camera upgrade only future.
	var optics := Plan.for_item(item(Planner.recommend(opening), "optics"), opening)
	results.append({"name":"powered blind probe: optical power test is next, the lens waits for a view","ok":states(optics) == [Plan.DONE, Plan.NEXT, Plan.TODO, Plan.TODO]})
	# Lens Mk I needs a melted lot that is still whole: a refined lot can never be cast.
	var whole := {"lot":"lot-06","provenance":"physical intake receipt","intact_mass_kg":0.1,"collected_mass_kg":0.1,"phase_melted":true,"questions":[GoalChecks.question("inspect","investigated"),GoalChecks.question("electrical","investigated"),GoalChecks.question("thermal","investigated"),GoalChecks.question("melt","investigated"),GoalChecks.question("cast_blank","ready")]}
	stocked["campaign_research"] = [lot, whole]
	var online := Plan.for_item(item(Planner.recommend(stocked), "optics"), stocked)
	var ost := states(online)
	results.append({"name":"working optics: the Lens Mk I route is listed in order on the melted lot","ok":online["total"] == 2 + Plan.LENS_ROUTE.size() + 1 and ost.slice(0, 5) == [Plan.DONE, Plan.DONE, Plan.DONE, Plan.DONE, Plan.DONE] and online["next"].get("question_id") == "cast_blank" and online["next"].get("lot") == "lot-06" and ost[-1] == Plan.TODO and String(online["steps"][-1]["title"]).begins_with("Colour filters")})
	stocked["campaign_research"] = [lot]
	var refined_only := Plan.for_item(item(Planner.recommend(stocked), "optics"), stocked)
	results.append({"name":"a refined lot is never offered for casting a lens; the plan asks for a whole specimen","ok":refined_only["next"].get("module") == "Recovery"})
	var fitted := stocked.duplicate(true)
	fitted["optical_lens"] = {"installed":true,"resolution_px":285.0,"baseline_px":160,"lot":"lot-04","transmission":0.53}
	var lensed := Plan.for_item(item(Planner.recommend(fitted), "optics"), fitted)
	results.append({"name":"installed lens: every lens step done, then find coloured glass for a filter","ok":lensed["done"] == lensed["total"] - 1 and String(lensed["steps"][-1]["title"]) == "Find coloured glass for the next filter" and item(Planner.recommend(fitted), "optics")["why"].contains("285 px")})
	var blank := GoalChecks.refined("lot-11")
	blank["questions"].append({"id":"cast_blank","state":"investigated","explanation":"Cast blank stored."})
	blank["questions"].append({"id":"measure_filter","state":"investigated","explanation":"Passes red light best, selectivity 0.51 (filter needs 0.25): filter candidate."})
	blank["questions"].append(GoalChecks.question("cut_filter","ready"))
	blank["questions"].append(GoalChecks.question("install_filter","blocked","Complete preceding filter stages"))
	var filter_s := fitted.duplicate(true)
	filter_s["campaign_research"] = [blank]
	var filtering := Plan.for_item(item(Planner.recommend(filter_s), "optics"), filter_s)
	results.append({"name":"a red-glass blank makes cutting its filter the next optics step","ok":filtering["next"].get("question_id") == "cut_filter" and filtering["next"].get("lot") == "lot-11" and audit(filter_s).is_empty()})
	var neutral := blank.duplicate(true)
	neutral["questions"] = [{"id":"cast_blank","state":"investigated"},{"id":"measure_filter","state":"investigated","explanation":"Passes red, green and blue about equally (selectivity 0.19): not a colour filter."},GoalChecks.question("cut_filter","blocked","This glass passes all colours about equally; screen another cast blank")]
	filter_s["campaign_research"] = [neutral]
	var no_glass := Plan.for_item(item(Planner.recommend(filter_s), "optics"), filter_s)
	results.append({"name":"neutral glass is skipped; the plan asks for another coloured blank","ok":String(no_glass["steps"][-1]["title"]) == "Find coloured glass for the next filter" and no_glass["next"].get("question_id","") != "cut_filter"})
	filter_s["colour_filters"] = {"bands":["green"],"selectivity":{"green":0.33}}
	filter_s["eye"] = {"range_m":50.0,"crags":3,"total":8,"mirror":1,"read":1,"glass":[{"name":"crag F","band":"green"},{"name":"crag K","band":"blue"}]}
	var tinted: Array = Plan.for_item(item(Planner.recommend(filter_s), "optics"), filter_s)["steps"].filter(func(x): return x["title"] == "Find coloured glass for the next filter")
	results.append({"name":"the glass step names a found crag tinted in a missing colour, and no other","ok":tinted.size() == 1 and String(tinted[0]["note"]).contains("Crag K looks blue") and not String(tinted[0]["note"]).contains("Crag F") and not String(tinted[0]["note"]).contains("Crag U")})
	filter_s["eye"]["glass"].append({"name":"crag U","band":"red"})
	results.append({"name":"red glass beyond the rift is named with the hop it takes","ok":String(Plan.filter_steps(filter_s, true)[-1]["note"]).contains("Crag U looks red")})
	filter_s.erase("eye")
	filter_s["colour_filters"] = {"bands":["red","green","blue"],"selectivity":{"red":0.5,"green":0.3,"blue":0.4}}
	var full := Plan.for_item(item(Planner.recommend(filter_s), "optics"), filter_s)
	results.append({"name":"three mounted bands complete the optics plan","ok":full["done"] == full["total"] and String(full["steps"][-1]["title"]).contains("3 of 3 bands")})
	var dead := GoalChecks.refined("lot-09")
	dead["questions"].append({"id":"cast_blank","state":"investigated","explanation":"Cast blank stored."})
	dead["questions"].append({"id":"qualify_lens","state":"investigated","explanation":"Transmitted 21% through 10 mm (lens needs 50%): not suitable for a lens."})
	var dead_s := stocked.duplicate(true)
	dead_s["campaign_research"] = [dead, whole]
	var lens_plan := Plan.for_item(item(Planner.recommend(dead_s), "optics"), dead_s)
	results.append({"name":"a blank that failed transmission is skipped for another lot","ok":lens_plan["next"].get("lot") == "lot-06"})
	dead["questions"] = dead["questions"].filter(func(q): return not q["id"] in ["cast_blank", "qualify_lens"])
	dead["phase_melted"] = false
	results.append({"name":"rock that would not melt is never a lens candidate","ok":Plan.lens_dead(dead) and Plan.lens_lot(dead_s).get("lot") == "lot-06"})
	# Arm and vibration sensor never pretend an unimplemented recipe is reachable.
	var arm := Plan.for_item(item(Planner.recommend(stocked), "arm"), stocked)
	results.append({"name":"without the recipe the manipulator plan marks repair as future","ok":states(arm) == [Plan.DONE, Plan.DONE, Plan.FUTURE]})
	for row in [[{"repaired":false,"blocker":"Build the fabricator first."},Plan.BLOCKED],[{"repaired":false,"blocker":""},Plan.NEXT],[{"repaired":true,"blocker":""},Plan.DONE]]:
		var repair := stocked.duplicate(true)
		repair["arm_repair"] = row[0]
		var arm_item := item(Planner.recommend(repair), "arm")
		repair["fabricator"] = {"exists":true,"rock_proven_hard":{"outcrop-b":true}}
		var arm_repair := Plan.for_item(arm_item, repair)
		results.append({"name":"arm repair step is %s for %s" % [row[1], str(row[0])],"ok":states(arm_repair) == [Plan.DONE, Plan.DONE, Plan.DONE, Plan.DONE, row[1]] and (arm_repair["next"].is_empty() if row[1] == Plan.DONE else arm_repair["next"].get("module") == "Recovery") and (arm_item["state"] == "OPERATING") == bool(row[0]["repaired"])})
	for row in [[{},"Build the fabricator"],[{"exists":true,"rock_proven_hard":{"outcrop-a":false}},"Prove a rock hard"]]:
		var early := stocked.duplicate(true)
		early["arm_repair"] = {"repaired":false,"blocker":"Prove a rock hard first."}
		early["fabricator"] = row[0]
		var early_plan := Plan.for_item(item(Planner.recommend(early), "arm"), early)
		results.append({"name":"the arm plan leads to: " + row[1],"ok":early_plan["next"].get("title") == row[1] and early_plan["next"].has("building") and states(early_plan)[-1] == Plan.TODO})
	var acoustic := Plan.for_item(item(Planner.recommend(stocked), "acoustics"), stocked)
	results.append({"name":"vibration sensor plan: conductor, build the sensor, then tap tests","ok":acoustic["total"] == 3 and acoustic["steps"][1]["title"] == "Build the vibration sensor (tap test)" and acoustic["steps"][2]["title"] == "Tap-test an intact specimen"})
	var vib_s := stocked.duplicate(true)
	var vib_lot := GoalChecks.refined("lot-07")
	vib_lot.merge({"electrical_kind":"conductor","electrical_qc_pass":true,"electrical_available_kg":0.1,"electrical_stage_count":3},true)
	vib_lot["questions"].append(GoalChecks.question("install_vibration","ready"))
	vib_s["campaign_research"] = [vib_lot]
	var vib_ready := Plan.for_item(item(Planner.recommend(vib_s), "acoustics"), vib_s)
	results.append({"name":"a free QC-passed conductor makes building the sensor the next step","ok":vib_ready["next"].get("question_id") == "install_vibration" and vib_ready["next"].get("lot") == "lot-07" and vib_ready["next"].get("state") == Plan.NEXT})
	var tapped_s := stocked.duplicate(true)
	var built := GoalChecks.refined("lot-07")
	built["vibration_install_tick"] = 100
	var intact := {"lot":"lot-01","provenance":"physical intake receipt","intact_mass_kg":0.05,"collected_mass_kg":0.05,"questions":[GoalChecks.question("tap_test","ready")]}
	tapped_s["campaign_research"] = [built, intact]
	var tap_plan := Plan.for_item(item(Planner.recommend(tapped_s), "acoustics"), tapped_s)
	results.append({"name":"installed sensor: the next step taps an intact specimen","ok":tap_plan["done"] == 2 and tap_plan["next"].get("question_id") == "tap_test" and tap_plan["next"].get("lot") == "lot-01" and audit(tapped_s).is_empty()})
	# Lab parts: fabricator, a hard rock, the part, then the test it is for.
	var stood := {"lot":"stood","provenance":"physical intake receipt","intact_mass_kg":0.1,"collected_mass_kg":0.1,"optical_observation":"grey","no_fracture_at_n":750.0,"questions":[
		{"id":"higher_load","state":"blocked","explanation":"It stood 750 N, the most this fixture can press. Build the strong press (1500 N) at the fabricator."},
		GoalChecks.question("burn","future instrument")]}
	var lab_s := {"ready":true,"campaign_research":[stood],"fabricator":{"exists":false}}
	var lab_plan := func(id: String) -> Dictionary: return Plan.for_item(item(Planner.recommend(lab_s), id), lab_s)
	results.append({"name":"a specimen that stood 750 N leads to the strong press, first of all to a fabricator","ok":lab_plan.call("instrument:higher_load")["next"].get("title") == "Build the fabricator" and audit(lab_s).is_empty()})
	results.append({"name":"nothing a specimen can be asked is marked as not in the game","ok":Planner.recommend(lab_s).all(func(e): return e.get("lot","") != "stood" or not states(Plan.for_item(e, lab_s)).has(Plan.FUTURE))})
	lab_s["fabricator"] = {"exists":true,"rock_proven_hard":{"rock":true}}
	results.append({"name":"with a fabricator and hard rock the next step names the recipe","ok":lab_plan.call("instrument:higher_load")["next"].get("recipe") == "strong-press" and lab_plan.call("instrument:burn")["next"].get("recipe") == "reaction-cell" and audit(lab_s).is_empty()})
	lab_s["fabricator"].merge({"strong_press":true,"reaction_cell":true})
	stood["questions"] = [GoalChecks.question("higher_load","ready"), GoalChecks.question("burn","ready")]
	results.append({"name":"a fitted part leads to its test","ok":lab_plan.call("instrument:higher_load")["next"].get("question_id") == "higher_load" and lab_plan.call("instrument:burn")["next"].get("question_id") == "burn" and audit(lab_s).is_empty()})
	# A specimen that stands 1500 N too has been answered: pressing it again teaches nothing.
	var firm := stood.duplicate(true)
	firm["no_fracture_at_n"] = 1500.0
	firm["questions"] = [GoalChecks.question("higher_load","blocked","A higher verified force is required; the existing result is bounded."), GoalChecks.question("burn","ready")]
	var firm_s := lab_s.duplicate(true)
	firm_s["campaign_research"] = [firm]
	var firm_plan := Plan.for_item(item(Planner.recommend(firm_s), "instrument:higher_load"), firm_s)
	results.append({"name":"a specimen that stood 1500 N finishes the press plan","ok":firm_plan["done"] == firm_plan["steps"].size() and audit(firm_s).is_empty()})
	# Sorting is in the game: a broken specimen without a screen gets the screen's plan.
	var broken := {"lot":"broken","provenance":"physical intake receipt","intact_mass_kg":0.0,"collected_mass_kg":0.42,"fragment_mass_kg":0.42,"optical_observation":"grey","fracture_at_n":750.0,"questions":[GoalChecks.question("fragments","future instrument")]}
	var broken_s := {"ready":true,"campaign_research":[broken]}
	var sorting := Planner.recommend(broken_s).filter(func(e): return e.get("question_id","") == "fragments")
	results.append({"name":"a broken specimen's plan is to build the fragment screen, not to wait for it","ok":not sorting.is_empty() and sorting.all(func(e): return not states(Plan.for_item(e, broken_s)).has(Plan.FUTURE) and not Plan.for_item(e, broken_s)["next"].is_empty()) and audit(broken_s).is_empty()})
	# A portion that was ground into a drill bit is gone: no guide may send the player to test it.
	results.append({"name":"a used-up sample counts as spent","ok":Planner.lot_spent("sample not in inventory") and not Planner.lot_spent("powered thermal circuit required")})
	# Leftovers baked for their gas are done: no plan sends the player to sort them.
	var baked := broken.duplicate(true)
	baked["questions"] = [GoalChecks.question("fragments","blocked","Complete original fragment lot required"), GoalChecks.question("capture_gas","investigated")]
	results.append({"name":"baked fragments are not offered for sorting","ok":Planner.research_project(baked, baked["questions"]).is_empty() and Plan.question_target({"campaign_research":[baked]},"fragments").is_empty()})
	var gassy_bits := broken.duplicate(true)
	gassy_bits["questions"] = [GoalChecks.question("fragments","blocked","Install fragment screen from QC-passed conductor"), {"id":"capture_gas","state":"blocked","explanation":"Seat the specimen at the fixture"}]
	results.append({"name":"fragments of gassy rock may be baked instead","ok":String(Planner.research_project(gassy_bits, gassy_bits["questions"])["requirements"]).contains("bake the fragments") and Plan.gas_question(gassy_bits,"capture_gas") == "capture_gas"})
	# Battery: the playable cell-bench route, not the production evidence tree.
	var untreated := func(name: String, screened: bool) -> Dictionary:
		var qs: Array = []
		for qid in Plan.CELL_SCREEN:
			qs.append(GoalChecks.question(qid, "investigated" if screened else ("ready" if qid == "inspect" else "blocked")))
		var r := {"lot":name,"provenance":"physical intake receipt","intact_mass_kg":0.04,"collected_mass_kg":0.04,"questions":qs}
		if screened:
			r.merge({"bias_pulse_tick":10,"optical_observation":"grey","resistance_ohm":12.0,"temperature_rise_k":3.0}, true)
		return r
	var cells := stocked.duplicate(true)
	cells["campaign_research"] = [untreated.call("lot-05", true), untreated.call("lot-06", true), untreated.call("lot-07", false), lot]
	var bat := Plan.for_item(item(Planner.recommend(cells), "battery"), cells)
	results.append({"name":"battery plan follows the cell bench: recover four specimens, screen them, then the cell steps","ok":bat["steps"][0]["module"] == "Recovery" and String(bat["steps"][0]["note"]).begins_with("3 of 4") and bat["steps"][1]["lot"] == "lot-07" and bat["steps"][1]["question_id"] == "inspect" and bat["steps"][-1]["state"] == Plan.FUTURE and states(bat).count(Plan.FUTURE) == 1})
	cells["experimental_cells"] = [{"lot":"campaign-cell:lot-05","measured_tick":5,"cycles":2,"thermal_tested":true,"qualified_candidate":true,"module_manufactured":true,"module_installed":true,"module_capacity_j":54600.0}]
	var bat_done := Plan.for_item(item(Planner.recommend(cells), "battery"), cells)
	results.append({"name":"installed battery: every step done, only the production design is future","ok":bat_done["done"] == bat_done["total"] - 1 and bat_done["next"].is_empty()})
	# Heat can be recorded before resistance, but bias requires both.
	var out_of_order: Dictionary = untreated.call("lot-11", false)
	out_of_order["questions"] = [GoalChecks.question("inspect","investigated"),GoalChecks.question("electrical","ready"),GoalChecks.question("thermal","investigated"),GoalChecks.question("bias_pulse","blocked")]
	var screen_s := stocked.duplicate(true)
	screen_s["campaign_research"] = [out_of_order, untreated.call("lot-12", true), untreated.call("lot-13", true), untreated.call("lot-14", true)]
	var screen_plan := Plan.for_item(item(Planner.recommend(screen_s), "battery"), screen_s)
	results.append({"name":"thermal-before-electrical still directs the player to resistance","ok":screen_plan["next"].get("question_id") == "electrical" and screen_plan["next"].get("lot") == "lot-11"})
	# Four tested specimens only count when some order of them would work.
	var with_tests := func(name: String, ohm: float, plus: float, minus: float, kept: float) -> Dictionary:
		var r: Dictionary = untreated.call(name, true)
		r.merge({"resistance_ohm":ohm,"bias_pulse_positive_microamp":plus,"bias_pulse_negative_microamp":minus,"bias_pulse_relaxation_mv":kept}, true)
		return r
	var fit_s := stocked.duplicate(true)
	fit_s["campaign_research"] = [with_tests.call("sep", 194291.0, 185.0, -259.0, 27.4), with_tests.call("neg", 936258.0, 295.0, -404.0, 10.6), with_tests.call("pos", 564584.0, 385.0, -440.0, 16.6), with_tests.call("ion", 934908.0, 343.0, -298.0, 21.6)]
	var fit_plan := Plan.for_item(item(Planner.recommend(fit_s), "battery"), fit_s)
	results.append({"name":"the plan names the four the tests fit, and why is measurable","ok":fit_plan["next"].get("cell_action") == "assemble" and String(fit_plan["next"]["note"]).contains("as separator")})
	var alike_s := stocked.duplicate(true)
	alike_s["campaign_research"] = ["a","b","c","d"].map(func(n): return with_tests.call(n, 500000.0, 300.0, -300.0, 12.0))
	var alike_plan := Plan.for_item(item(Planner.recommend(alike_s), "battery"), alike_s)
	results.append({"name":"four alike specimens send the player for another rock instead of a doomed cell","ok":alike_plan["next"].get("module") == "Recovery" and String(alike_plan["next"]["note"]).contains("mV apart")})
	alike_s["campaign_research"].append(untreated.call("e", false))
	alike_plan = Plan.for_item(item(Planner.recommend(alike_s), "battery"), alike_s)
	results.append({"name":"an untested fifth specimen is tested before looking for another rock","ok":alike_plan["next"].get("lot") == "e" and alike_plan["next"].get("question_id") == "inspect"})
	# A completed failed cell is not a candidate for irreversible manufacture.
	var failed := {"lot":"failed-cell","measured_tick":5,"cycles":2,"thermal_tested":true,"qualified_candidate":false}
	var replacement := {"lot":"replacement-cell","measured_tick":0,"cycles":0,"thermal_tested":false,"qualified_candidate":false}
	var fail_s := stocked.duplicate(true)
	fail_s["experimental_cells"] = [failed]
	var fail_plan := Plan.for_item(item(Planner.recommend(fail_s), "battery"), fail_s)
	results.append({"name":"failed cell sends player to replacement specimens rather than manufacture","ok":Plan.best_cell(fail_s).is_empty() and fail_plan["next"].get("module") == "Recovery" and str(fail_plan["next"].get("note")).contains("failed qualification") and fail_plan["steps"][8]["state"] == Plan.TODO})
	fail_s["experimental_cells"].append(replacement)
	var retry_plan := Plan.for_item(item(Planner.recommend(fail_s), "battery"), fail_s)
	results.append({"name":"in-progress replacement wins over completed failed cell","ok":Plan.best_cell(fail_s).get("lot") == "replacement-cell" and retry_plan["next"].get("title") == "Measure the cell's voltage and load response"})
	results.append({"name":"replacement cell navigation selects exact measurement target","ok":retry_plan["next"].get("cell_lot") == "replacement-cell" and retry_plan["next"].get("cell_action") == "measure"})
	for charged in [false,true]:
		replacement["measured_tick"] = 5
		replacement["charged"] = charged
		var cycle_plan := Plan.for_item(item(Planner.recommend(fail_s), "battery"), fail_s)
		results.append({"name":"cycle navigation follows charge state " + str(charged),"ok":cycle_plan["next"].get("cell_action") == ("discharge" if charged else "charge")})
	# A skipped optional screen does not pin the route to an earlier step.
	var skipper := GoalChecks.refined("lot-10")
	skipper["questions"][1]["state"] = "ready"
	var skip_s := stocked.duplicate(true)
	skip_s["campaign_research"] = [skipper]
	var skip := Plan.for_item(item(Planner.recommend(skip_s), "propulsion"), skip_s)
	results.append({"name":"a skipped resistance screen shows SKIPPED and the route continues at qualification","ok":skip["steps"][2]["state"] == Plan.SKIPPED and skip["next"].get("question_id") == "qualify_electrical" and skip["next"].get("lot") == "lot-10"})
	# A specimen partly used up (cell bench, cutting) cannot be melted, so routes skip it.
	var cut: Dictionary = untreated.call("lot-08", true)
	cut["intact_mass_kg"] = 0.02
	cut["questions"].append(GoalChecks.question("melt","blocked","Intact raw feedstock required"))
	var cut_s := stocked.duplicate(true)
	cut_s["campaign_research"] = [cut]
	results.append({"name":"a partly used specimen is not offered for melting","ok":Planner.prototype_goal("solar", cut_s).get("state") == "acquire" and str(Planner.prototype_goal("solar", cut_s).get("excluded")).contains("no longer whole") and audit(cut_s).is_empty()})
	# Endurance: shedding circuits completes step 1 even before hibernating.
	var shed := opening.duplicate(true)
	shed["survival_energy"]["net_w"] = -1.0
	shed["allocations"] = PackedFloat64Array([0.0, 0.0, 25.0, 0.0])
	var endure := Plan.for_item(item(Planner.recommend(shed), "endurance"), shed)
	results.append({"name":"endurance marks circuits shed and points at hibernation","ok":states(endure) == [Plan.DONE, Plan.NEXT, Plan.TODO] and endure["next"].get("module") == "Recovery"})
	shed["survival_energy"].merge({"reserve_j":100970.0,"capacity_j":120000.0,"generation_w":0.0}, true)
	results.append({"name":"a draining but well charged battery is not a project","ok":Planner.recommend(shed).all(func(e): return e["id"] != "endurance")})
	shed["survival_energy"]["reserve_j"] = 30000.0
	var low := Plan.for_item(item(Planner.recommend(shed), "endurance"), shed)
	results.append({"name":"a low battery at night brings it back and says when charging starts","ok":String(low["next"].get("note","")).contains("sunrise")})
	# Metrology density opens its own experiment and finishes once measured.
	var met := stocked.duplicate(true)
	var host := GoalChecks.refined("lot-04")
	host["metrology_install_tick"] = 5
	var sample: Dictionary = untreated.call("lot-03", false)
	sample["questions"].append(GoalChecks.question("measure_density","ready"))
	met["campaign_research"] = [host, sample]
	var dens := Plan.for_item(item(Planner.recommend(met), "instrument:metrology"), met)
	sample["density_proxy_kg_m3"] = 2500.0
	var dens_done := Plan.for_item(item(Planner.recommend(met), "instrument:metrology"), met)
	results.append({"name":"metrology density step opens measure_density on a sample, then shows done","ok":dens["next"].get("question_id") == "measure_density" and dens["next"].get("lot") == "lot-03" and dens_done["next"].is_empty() and dens_done["done"] == dens_done["total"]})
	# A melted lot that comes first can never be measured: skip it for a valid
	# specimen, and fall back to Recovery when every lot is like that.
	var met_bad := met.duplicate(true)
	var heated: Dictionary = untreated.call("lot-02", false)
	heated["questions"].append(GoalChecks.question("measure_density","blocked","Untested intact pre-heating sample within 10-150 mm radius required"))
	var seated_later: Dictionary = met_bad["campaign_research"][1]
	seated_later.erase("density_proxy_kg_m3")
	seated_later["questions"] = [GoalChecks.question("measure_density","blocked","Seat lot in zero-load fixture")]
	met_bad["campaign_research"] = [met_bad["campaign_research"][0], heated, seated_later]
	var skip_heated := Plan.for_item(item(Planner.recommend(met_bad), "instrument:metrology"), met_bad)
	met_bad["campaign_research"] = [met_bad["campaign_research"][0], heated]
	var only_heated := Plan.for_item(item(Planner.recommend(met_bad), "instrument:metrology"), met_bad)
	results.append({"name":"density skips a permanently ineligible lot, else falls back to Recovery","ok":skip_heated["next"].get("lot") == "lot-03" and only_heated["next"].get("module") == "Recovery"})
	# Every synthetic state above passes the same smoke audit the playtest runs.
	var clean := true
	for st in [opening, stocked, cells, skip_s, shed, met]:
		clean = clean and audit(st).is_empty()
	var dirty: Array[String] = []
	for st in [opening, stocked, cells, skip_s, shed, met]:
		dirty.append_array(audit(st))
	results.append({"name":"plan smoke audit is clean on every synthetic state" + ("" if clean else ": " + "; ".join(dirty)),"ok":clean})
	# Plans are read-only: building one does not change the snapshot.
	var before := var_to_str(stocked)
	for e in Planner.recommend(stocked):
		Plan.for_item(e, stocked)
	results.append({"name":"building plans never mutates the snapshot","ok":var_to_str(stocked) == before})
	var text := Plan.plan_text(plan)
	results.append({"name":"plan text numbers steps and names where to do each one","ok":text.begins_with("PLAN — do these in order (6 of ") and text.contains("[NEXT]") == false and text.contains("[BLOCKED] Check that the refined material carries current — Research • lot-04")})
	var xrf_used := {"lot":"used","provenance":"physical intake receipt","questions":[{"id":"scan_xrf","state":"blocked"}]}
	var xrf_raw := {"lot":"raw","provenance":"physical intake receipt","questions":[{"id":"scan_xrf","state":"ready"}]}
	for receipts in [[xrf_used,xrf_raw],[xrf_raw,xrf_used]]:
		var xrf_rows := Plan.xrf_plan({"state":"PROTOTYPE REFERENCE CHECKED"},{"campaign_research":receipts})
		results.append({"name":"XRF prefers ready stock after " + String(receipts[0]["lot"]),"ok":xrf_rows[-1].get("lot") == "raw" and xrf_rows[-1]["state"] == Plan.NEXT})
	var usable := GoalChecks.refined("usable")
	for reason in ["Shortfall: 0.4 g", "Feed exceeds fixture capacity", "Target fraction below requirement"]:
		var rejected := GoalChecks.refined("rejected")
		rejected["questions"][-1] = GoalChecks.question("qualify_electrical","blocked",reason)
		results.append({"name":"component skips " + reason,"ok":Plan.component_target({"campaign_research":[rejected,usable]},"conductor").get("lot") == "usable" and Plan.component_target({"campaign_research":[rejected]},"conductor").is_empty()})
	var partial := {"lot":"partial","provenance":"physical intake receipt","intact_mass_kg":0.02,"collected_mass_kg":0.04,"optical_observation":true,"resistance_ohm":1.0,"temperature_rise_k":2.0}
	results.append({"name":"partially consumed cell feed is not recommended for crushing","ok":Planner.research_project(partial,[GoalChecks.question("crush","blocked","Intact raw feedstock required")]).is_empty()})
	# EP-05: a dependency plan whose evidence is missing and that no current
	# lot can supply points somewhere (Recovery here) instead of stopping.
	var bare := cut_s.duplicate(true)
	bare["campaign_research"] = []
	var sensor := Plan.for_item(item(Planner.recommend(bare), "acoustics"), bare)
	results.append({"name":"vibration sensor plan with no specimen points to Recovery","ok":sensor["next"].get("module") == "Recovery" and audit(bare).is_empty()})
	# EP-04: an installed fragment screen with no fractured lot sends the
	# player to fracture a whole specimen, or to Recovery when none is left.
	var screen := {"state":"PROTOTYPE INSTALLED"}
	var unfractured := {"lot":"unfractured","provenance":"physical intake receipt","intact_mass_kg":0.04,"collected_mass_kg":0.04,"questions":[GoalChecks.question("crush","ready"),GoalChecks.question("fragments","blocked","Complete original fragment lot required")]}
	var fractured := {"lot":"fractured","provenance":"physical intake receipt","intact_mass_kg":0.0,"collected_mass_kg":0.04,"questions":[GoalChecks.question("fragments","ready")]}
	var first_next := func(rows: Array) -> Dictionary:
		for row in rows:
			if row["state"] in [Plan.NEXT, Plan.BLOCKED]:
				return row
		return {}
	var to_crush: Dictionary = first_next.call(Plan.fragment_screen_plan(screen, {"campaign_research":[unfractured]}))
	results.append({"name":"installed screen with nothing fractured points to crushing a whole specimen","ok":to_crush.get("question_id") == "crush" and to_crush.get("lot") == "unfractured" and to_crush["state"] == Plan.NEXT})
	for receipts in [[unfractured,fractured],[fractured,unfractured]]:
		var to_sort: Dictionary = first_next.call(Plan.fragment_screen_plan(screen, {"campaign_research":receipts}))
		results.append({"name":"installed screen sorts the fractured lot after " + String(receipts[0]["lot"]),"ok":to_sort.get("question_id") == "fragments" and to_sort.get("lot") == "fractured"})
	var used_up := unfractured.duplicate(true)
	used_up["intact_mass_kg"] = 0.02
	var to_recover: Dictionary = first_next.call(Plan.fragment_screen_plan(screen, {"campaign_research":[used_up]}))
	results.append({"name":"installed screen with no whole specimen points to Recovery","ok":to_recover.get("module") == "Recovery"})
	# EP-02: a lot whose recipe gate failed for good (mass shortfall, purity,
	# fixture fit) is never the component target, even when it is furthest on.
	var path_q := func(upto: int, state: String, why: String) -> Array:
		var qs: Array = []
		for i in Planner.COMPONENT_PATH.size():
			if i < upto:
				qs.append(GoalChecks.question(Planner.COMPONENT_PATH[i], "investigated"))
			elif i == upto:
				qs.append(GoalChecks.question(Planner.COMPONENT_PATH[i], state, why))
		return qs
	var short := {"lot":"short","provenance":"physical intake receipt","intact_mass_kg":0.004,"collected_mass_kg":0.004,"questions":path_q.call(3, "blocked", "Shortfall: 2.0 g below the 6.0 g melt charge")}
	var fresh := {"lot":"fresh","provenance":"physical intake receipt","intact_mass_kg":0.42,"collected_mass_kg":0.42,"questions":path_q.call(0, "ready", "")}
	for receipts in [[short,fresh],[fresh,short]]:
		var target := Plan.component_target({"campaign_research":receipts}, "conductor")
		results.append({"name":"component target skips a permanent recipe failure after " + String(receipts[0]["lot"]),"ok":target.get("lot") == "fresh"})
	# One tested sample speaks for its whole rock: a piece that came loose later
	# is not melted again to learn what is already known.
	var dud := {"lot":"rock-a","provenance":"physical intake receipt","intact_mass_kg":0.0,"collected_mass_kg":0.42,"phase_melted":false}
	var again := {"lot":"rock-a-fresh-02","provenance":"physical intake receipt","intact_mass_kg":0.42,"collected_mass_kg":0.42,"questions":path_q.call(0, "ready", "")}
	var other := {"lot":"rock-b-fresh-02","provenance":"physical intake receipt","intact_mass_kg":0.42,"collected_mass_kg":0.42,"questions":path_q.call(0, "ready", "")}
	results.append({"name":"a fresh piece of a rock that never melted is left alone","ok":Plan.component_target({"campaign_research":[dud,again]}, "conductor").is_empty() and Plan.component_target({"campaign_research":[dud,again,other]}, "conductor").get("lot") == "rock-b-fresh-02" and Planner.prototype_goal("solar", {"campaign_research":[dud,again],"survival_energy":{}})["state"] == "acquire"})
	var nothing := Plan.component_target({"campaign_research":[short]}, "conductor")
	results.append({"name":"component target is empty when only failed lots remain","ok":nothing.is_empty()})
	# EP-02: part of a specimen went into a test cell; the crusher cannot seat
	# it, so research never recommends intact crushing for it.
	var crush_q := [GoalChecks.question("inspect","investigated"), GoalChecks.question("crush","ready")]
	var intact_lot := {"lot":"whole","provenance":"physical intake receipt","optical_observation":"grey","intact_mass_kg":0.04,"collected_mass_kg":0.04,"questions":crush_q}
	var cell_feed := intact_lot.duplicate(true)
	cell_feed["lot"] = "cell-feed"
	cell_feed["intact_mass_kg"] = 0.03
	results.append({"name":"a whole specimen may be crushed; partly used cell feed is not offered for crushing","ok":Planner.research_project(intact_lot, crush_q).get("question_id") == "crush" and Planner.research_project(cell_feed, crush_q).is_empty()})
	# EP-01: a processed lot the native XRF gate rejects for good is never the
	# target, whatever its order; with only such lots the step goes to Recovery.
	var xrf_melted := {"lot":"melted","provenance":"physical intake receipt","questions":[{"id":"scan_xrf","state":"blocked","explanation":"Unprocessed physical specimen or complete original fragments required"}]}
	var xrf_waiting := {"lot":"waiting","provenance":"physical intake receipt","questions":[{"id":"scan_xrf","state":"blocked","explanation":"Deployed port tool required"}]}
	for receipts in [[xrf_melted,xrf_waiting],[xrf_waiting,xrf_melted]]:
		var rows := Plan.xrf_plan({"state":"PROTOTYPE REFERENCE CHECKED"},{"campaign_research":receipts})
		results.append({"name":"XRF skips a permanently ineligible lot after " + String(receipts[0]["lot"]),"ok":rows[-1].get("lot") == "waiting" and rows[-1]["state"] == Plan.BLOCKED})
	var xrf_none := Plan.xrf_plan({"state":"PROTOTYPE REFERENCE CHECKED"},{"campaign_research":[xrf_melted]})
	results.append({"name":"XRF with only ineligible lots points to Recovery","ok":xrf_none[-1].get("module") == "Recovery" and xrf_none[-1]["state"] == Plan.NEXT})
	# EP-01: density prefers a ready specimen over a temporarily blocked one in either order.
	var d_ready := {"lot":"ready","provenance":"physical intake receipt","questions":[{"id":"measure_density","state":"ready"}]}
	var d_wait := {"lot":"wait","provenance":"physical intake receipt","questions":[{"id":"measure_density","state":"blocked","explanation":"Seat lot in zero-load fixture"}]}
	var d_heated := {"lot":"heated","provenance":"physical intake receipt","questions":[{"id":"measure_density","state":"blocked","explanation":"Untested intact pre-heating sample within 10-150 mm radius required"}]}
	for receipts in [[d_wait,d_ready],[d_ready,d_wait],[d_heated,d_wait,d_ready]]:
		var use := Plan.metrology_use({"campaign_research":receipts})
		results.append({"name":"density prefers ready stock after " + String(receipts[0]["lot"]),"ok":use.get("lot") == "ready" and use["state"] == Plan.NEXT})
	var d_only_heated := Plan.metrology_use({"campaign_research":[d_heated]})
	results.append({"name":"density with only heated lots points to Recovery","ok":d_only_heated.get("module") == "Recovery"})
	return results
