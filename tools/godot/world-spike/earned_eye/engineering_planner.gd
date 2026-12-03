extends RefCounted
const Dependencies = preload("res://earned_eye/engineering_dependencies.gd")
## Read-only planning. Scores rank investigation opportunities, not build permission.
static func known_number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value)) and float(value) >= 0.0

static func project(id: String, title: String, score: int, why: String, requirements: String, state: String) -> Dictionary:
	return {"id": id, "title": title, "score": score, "why": why, "requirements": requirements, "state": state}

## Only campaign receipts from the native public knowledge projection are
## eligible. Diagnostic bench data never enters campaign engineering advice.
static func research_project(record: Dictionary, questions: Array) -> Dictionary:
	if record.get("provenance") != "physical intake receipt":
		return {}
	var lot := String(record.get("lot", ""))
	if lot.is_empty():
		return {}
	var intact: Variant = record.get("intact_mass_kg")
	var fragments: Variant = record.get("fragment_mass_kg")
	var fracture: Variant = record.get("fracture_at_n")
	var negative: Variant = record.get("no_fracture_at_n")
	var id := "research:" + lot
	var question_id := ""
	var title := ""
	var why := ""
	var requirements := ""
	var score := 60
	if int(record.get("electrical_stage_count",0)) > 0:
		var electrical_stage := int(record["electrical_stage_count"])
		if electrical_stage >= 3 or record.get("electrical_kind") == "neither":
			return {}
		question_id = ["qualify_electrical","form_electrical","inspect_electrical"][electrical_stage]
		title = ["Qualify refined electrical feed","Form electrical part","Inspect electrical part"][electrical_stage]
		why = "Refined contact test qualified a %s under the modeled 1 V conditions." % record["electrical_kind"]
		requirements = "Powered fixture and energy; finished part requires QC. No complete circuit rating."
		score = 74
	elif record.has("refined_lot"):
		var stage := int(record.get("tray_stage_count",0))
		if stage >= 4 or (stage > 0 and not record.get("tray_proof_pass",false)) or (stage >= 3 and not record.get("tray_qc_pass",false)):
			return {}
		question_id = ["qualify_tray","form_tray","inspect_tray","install_tray"][stage]
		title = ["Qualify refined feedstock for tray","Form auxiliary storage tray","Inspect tray dimensions","Install qualified storage tray"][stage]
		why = "Use processed-lot evidence for this specific component, not raw-material assumptions."
		requirements = "Explicit fixture stage, powered computation, stored energy; only installation grants 0.5 kg storage capacity. Before committing this lot, electrical qualification is an alternative in Research."
		score = 72
	elif known_number(fracture) and float(fracture) > 0.0:
		if not known_number(fragments) or float(fragments) <= 0.0:
			return {}
		question_id = "fragments"
		title = "Investigate fragment separation"
		why = "%s fractured at %.0f N under the tested conditions. %.3f kg of fragments remain; investigate separation before choosing a processing method." % [lot, fracture, fragments]
		requirements = "Separation instrument and method; composition, purity and suitability remain unknown. No recipe or construction permission."
		score = 65
	elif not known_number(intact) or float(intact) <= 0.0:
		return {}
	elif known_number(negative) and float(negative) > 0.0:
		question_id = "higher_load"
		if float(negative) >= 750.0:
			title = "Investigate stronger test fixture"
			why = "%s did not fracture at %.0f N, the highest current campaign detent. This does not establish hardness or structural suitability." % [lot, negative]
			requirements = "A verified stronger fixture, safe restraint and calibrated load; no design or recipe available."
		else:
			title = "Investigate higher mechanical load"
			why = "%s did not fracture at %.0f N under the tested conditions. Test a higher load before choosing a processing method." % [lot, negative]
			requirements = "Secured intact specimen, working port tool, higher calibrated load, computation and stored energy."
			score = 65
	elif record.has("optical_observation") and not record.has("resistance_ohm") and questions.any(func(q): return q.get("id") == "electrical" and q.get("state") in ["ready","blocked"]):
		question_id = "electrical"
		title = "Investigate electrical response"
		why = "%s has optical evidence but no electrical measurement. Screen resistance before destructive processing." % lot
		requirements = "Intact specimen, zero-load fixture contacts, computation and stored energy. No bulk conductivity or wiring qualification."
	elif record.has("optical_observation") and not record.has("temperature_rise_k") and questions.any(func(q): return q.get("id") == "thermal" and q.get("state") in ["ready","blocked"]):
		question_id = "thermal"
		title = "Investigate thermal response"
		why = "%s has no controlled heat-pulse observation. Measure before destructive processing." % lot
		requirements = "Intact specimen, zero-load fixture, powered thermal circuit, computation and stored energy. Melting and reaction properties remain unknown."
	elif record.has("temperature_rise_k") and not record.has("phase_melted") and questions.any(func(q): return q.get("id") == "melt" and q.get("state") in ["ready","blocked"]):
		question_id = "melt"
		title = "Investigate phase transition"
		why = "%s has thermal screening but no phase-cycle evidence. Investigate melting before destructive processing." % lot
		requirements = "Sealed zero-load fixture, powered thermal circuit and CPU, energy and completed cooldown. No fabrication recipe."
	elif record.get("phase_melted", false) == true and not record.has("cast_lot") and questions.any(func(q): return q.get("id") == "cast_blank" and q.get("state") in ["ready","blocked"]):
		question_id = "cast_blank"
		title = "Manufacture a primitive cast blank"
		why = "%s melted and resolidified in a completed experiment. Casting is now possible; it consumes the intact sample and prevents further intact-sample tests." % lot
		requirements = "Sealed zero-load logical mold, computation, thermal power and stored energy. Purity and engineering suitability remain unknown. Alternatively, choose Separate and refine material in Research to investigate binary separation instead of casting this lot."
	elif record.has("optical_observation"):
		question_id = "crush"
		title = "Investigate mechanical processing"
		why = "%s has an optical observation but no mechanical result. Establish whether it fractures at a controlled load." % lot
		requirements = "Working port tool, restrained intact specimen, calibrated load, computation and stored energy. No material suitability established."
	else:
		question_id = "inspect"
		title = "Characterize collected specimen"
		why = "%s was physically collected but has no optical evidence. Inspect before drawing material conclusions." % lot
		requirements = "Native optical staging, working optics, computation and stored energy."
	var state := "RESEARCH BLOCKED"
	var found := false
	for q in questions:
		if q.get("id") != question_id:
			continue
		found = true
		requirements += "\nNative gate: " + String(q.get("explanation", "Unavailable"))
		if question_id == "higher_load" and known_number(negative) and float(negative) >= 750.0:
			state = "INSTRUMENT REQUIRED"
		elif q.get("state") == "ready":
			state = "EXPERIMENT AVAILABLE"
		elif q.get("state") == "future instrument":
			state = "INSTRUMENT REQUIRED"
		break
	if not found:
		return {}
	var entry := project(id, title + " [" + lot + "]", score, why, requirements, state)
	entry["lot"] = lot
	entry["question_id"] = question_id
	return entry

static func recommend(s: Dictionary) -> Array[Dictionary]:
	var online := bool(s.get("eye_online", false))
	var ready := bool(s.get("ready", false))
	var energy: Variant = s.get("energy_j")
	var health: Dictionary = s.get("integrity", {})
	var sensors: Variant = health.get("sensors")
	var cpu: Variant = health.get("computation")
	var delta: Variant = s.get("energy_delta_j")
	var draining := known_number(energy) and (delta is float or delta is int) and is_finite(float(delta)) and float(delta) < -0.001
	var power: Dictionary = s.get("survival_energy",{})
	if not power.is_empty():
		draining = draining or float(power.get("net_w",0.0))<0.0
	var result: Array[Dictionary] = []
	var eye_state := "DIAGNOSE"
	if online:
		eye_state = "OPERATING"
	elif ready and known_number(energy) and float(energy) > 0.0 and known_number(sensors) and float(sensors) > 0.0 and known_number(cpu) and float(cpu) > 0.0:
		eye_state = "POWER TEST AVAILABLE"
	result.append(project("optics", "Optical head recovery", 25 if online else 100,
		"Live camera feed available; investigate future upgrades." if online else "No visual feed. Test the surviving optical head before assuming it is functional.",
		"Existing optical head, usable CPU, native sensor power. Camera construction/repair not yet implemented.", eye_state))
	var installed_module := false
	var banked_module := false
	for cell in s.get("experimental_cells",[]):
		installed_module = installed_module or cell.get("module_installed",false)
		banked_module = banked_module or cell.get("module_manufactured",false)
	result.append(project("battery", "Additional battery", 20 if installed_module else 85 if draining else 55,
		"Prototype installed; additional storage does not solve a generation deficit." if installed_module else "Install the banked prototype through Research." if banked_module else "Investigate endurance; qualify a cell and separate electrical parts for the prototype recipe.",
		"One prototype mount, native energy capacity and explicit installation; rated protection and production battery engineering remain unverified.", "PROTOTYPE INSTALLED" if installed_module else "RESEARCH REQUIRED"))
	if not power.is_empty() and (power.get("critical",false) or draining):
		result.append(project("endurance","Preserve energy reserve",120 if power.get("critical",false) else 95,"Native bus deficit or low reserve. Disconnect unused loads; hibernate to recharge through the surviving fragment.","Open Power to control CPU, optics and thermal circuits. Instantaneous estimate excludes process work.","CRITICAL" if power.get("critical",false) else "POWER DEFICIT"))
	var collector_peak: float=float(power.get("collector_peak_w",0.0))
	result.append(project("solar", "Solar collector extension", 90 if draining else 50,
		"Prototype collector installed: %.3f W peak. Evaluate remaining generation deficit." % collector_peak if collector_peak>0 else "Measured native solar output %.1f W; investigate improved generation." % power["generation_w"] if not power.is_empty() else "Investigate the surviving solar fragment and ways to increase charging.",
		"Scoped photovoltaic screening, forming, load QC and explicit opening installation; larger rated arrays remain research.", "PROTOTYPE INSTALLED" if collector_peak>0 else "RESEARCH REQUIRED"))
	result.append(project("arm", "Manipulator recovery", 70 if online else 45,
		"Restore physical interaction to retrieve and assemble materials.",
		"Actuator diagnostics, control, power, reachable materials. No stationary-slice arm command yet.", "DIAGNOSE"))
	result.append(project("acoustics", "Vibration sensor", 30,
		"Investigate structural vibrations and mechanical faults; acoustic sensing is not available in this slice.",
		"Transducer, electronics, processing software and fabrication.", "RESEARCH REQUIRED"))
	var ground_force: float=float(power.get("drive_force_n",0.0))
	result.append(project("propulsion", "Propulsion and ground mobility", 10,
		"Ground drive installed: %.0f N proxy. Bounded trials available in Power; flight remains locked." % ground_force if ground_force>0 else "Test a qualified conductor for actuator force and install a scoped ground drive.",
		"Ground traction proxy first; reaction mass, flight propulsion, terrain and rated hardware remain unverified.", "GROUND PROTOTYPE INSTALLED" if ground_force>0 else "RESEARCH REQUIRED"))
	for record in s.get("campaign_research", []):
		var next := research_project(record, record.get("questions", []))
		if not next.is_empty():
			result.append(next)
	for entry in result:
		var dependency := Dependencies.for_project(entry["id"],s)
		if not dependency.is_empty():
			entry["dependencies"] = dependency
	result.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return int(a["score"]) > int(b["score"]) if a["score"] != b["score"] else String(a["id"]) < String(b["id"]))
	return result
