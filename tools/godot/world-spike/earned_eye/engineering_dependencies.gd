extends RefCounted
## Read-only prerequisite DAG. A recorded observation is not material qualification.
## Each node has a stable ID, dependencies, an evidence state and an explanation.
static func node(id: String, title: String, deps: Array, state: String, reason: String, action: Dictionary = {}) -> Dictionary:
	return {"id":id,"title":title,"deps":deps,"state":state,"reason":reason,"action":action}

static func positive(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v) > 0.0

static func question_action(record: Dictionary, id: String) -> Dictionary:
	for q in record.get("questions", []):
		if q.get("id") == id and q.get("state") in ["ready","blocked"]:
			return {"lot":record["lot"],"question_id":id,"state":q["state"],"reason":q.get("explanation","")}
	return {}

static func catalog(s: Dictionary) -> Dictionary:
	var graph := {}
	var records: Array = []
	for r in s.get("campaign_research", []):
		if r.get("provenance") == "physical intake receipt" and not String(r.get("lot","")).is_empty() and (positive(r.get("intact_mass_kg")) or positive(r.get("fragment_mass_kg"))):
			records.append(r)
	# Stable selection: prefer an already characterized candidate, then a ready
	# experiment, then lexical lot ID. Never pool different lots into one claim.
	records.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		var a_rank := candidate_rank(a)
		var b_rank := candidate_rank(b)
		return a_rank > b_rank if a_rank != b_rank else String(a["lot"]) < String(b["lot"]))
	var candidate: Dictionary = records[0] if not records.is_empty() else {}
	var lot := String(candidate.get("lot",""))
	var optical := candidate.has("optical_observation") and not String(candidate.get("optical_observation","")).is_empty()
	var mechanical := optical and (positive(candidate.get("fracture_at_n")) or positive(candidate.get("no_fracture_at_n")))
	var delta: Variant = s.get("energy_delta_j")
	var measured := (delta is int or delta is float) and is_finite(float(delta))
	graph["power_trend"] = node("power_trend","Observe net energy change",[],"EVIDENCE RECORDED" if measured else "MISSING EVIDENCE",
		"Native interval: %.2f J; not a calibrated capacity or generation test." % float(delta) if measured else "Observe battery change over a real simulation interval.")
	graph["sample"] = node("sample","Acquire candidate specimen",[],"EVIDENCE RECORDED" if not lot.is_empty() else "MISSING EVIDENCE",
		"Available physical lot: " + lot if not lot.is_empty() else "Collect a physical sample; no usable lot is recorded.")
	graph["optical"] = node("optical","Optically characterize candidate",["sample"],"EVIDENCE RECORDED" if optical else "MISSING EVIDENCE",
		"Recorded optical evidence for " + lot if optical else "Characterize the selected physical candidate; composition remains unknown.",question_action(candidate,"inspect"))
	graph["mechanical"] = node("mechanical","Record initial mechanical response",["optical"],"EVIDENCE RECORDED" if mechanical else "MISSING EVIDENCE",
		"Bounded mechanical observation for " + lot + "; not strength qualification." if mechanical else "Record at least one controlled load outcome for the same candidate.",question_action(candidate,"crush"))
	var electrical := optical and positive(candidate.get("resistance_ohm"))
	var electrical_action := question_action(candidate,"electrical")
	graph["conductivity"] = node("conductivity","Electrical conductivity test (resistance screening)",["optical"],
		"EVIDENCE RECORDED" if electrical else "MISSING EVIDENCE" if not electrical_action.is_empty() else "INSTRUMENT REQUIRED",
		"%s: %.3f ohm at 1 V; contact/geometry effects included, not bulk conductivity." % [lot,candidate["resistance_ohm"]] if electrical else "Measure resistance with zero-load fixture contacts.",electrical_action)
	graph["wiring"] = node("wiring","Qualify wiring and insulation",["conductivity"],"INSTRUMENT REQUIRED","Resistance screening alone cannot qualify a conductor or insulator; geometry, current rating and dielectric tests are required.")
	graph["structure"] = node("structure","Qualify structural material",["mechanical"],"INSTRUMENT REQUIRED","A fracture trial cannot certify structural suitability; validated stress, geometry and load requirements are missing.")
	var thermal := optical and positive(candidate.get("temperature_rise_k"))
	var thermal_action := question_action(candidate,"thermal")
	graph["thermal"] = node("thermal","Measure thermal response",["optical"],
		"EVIDENCE RECORDED" if thermal else "MISSING EVIDENCE" if not thermal_action.is_empty() else "INSTRUMENT REQUIRED",
		"%s: %.3f K rise during a controlled pulse; phase change unknown." % [lot,candidate["temperature_rise_k"]] if thermal else "Measure temperature rise under a controlled heat pulse.",thermal_action)
	var phase_recorded := thermal and candidate.has("phase_melted") and positive(candidate.get("phase_peak_k"))
	var phase_action := question_action(candidate,"melt")
	# Melting needs the whole collected specimen; a cut or cell-committed lot never clears.
	var partial := positive(candidate.get("collected_mass_kg")) and absf(float(candidate.get("intact_mass_kg",0.0))-float(candidate["collected_mass_kg"]))>1e-9
	var phase_waiting := not phase_action.is_empty() or partial
	if partial:
		phase_action = {}
	graph["phase"] = node("phase","Investigate phase transitions",["thermal"],
		"EVIDENCE RECORDED" if phase_recorded else "MISSING EVIDENCE" if phase_waiting else "INSTRUMENT REQUIRED",
		"%s: %s at %.2f K; not a processing recipe." % [lot,"melted and resolidified" if candidate.get("phase_melted") else "no melting observed",candidate["phase_peak_k"]] if phase_recorded else ("Needs a whole specimen: %s has been partly used." % lot if partial else "Perform a bounded sealed heat/cool cycle."),phase_action)
	var polarized := optical and candidate.has("bias_pulse_tick") and positive(candidate.get("bias_pulse_voltage_v"))
	var bias_action := question_action(candidate,"bias_pulse")
	graph["polarization"] = node("polarization","Screen reversible-bias polarization",["conductivity","thermal"],
		"EVIDENCE RECORDED" if polarized else "MISSING EVIDENCE" if not bias_action.is_empty() else "INSTRUMENT REQUIRED",
		"%s: bounded +/-0.5 V contact response recorded; not ionic conductivity or charge capacity." % lot if polarized else "Screen candidate interface using the calibrated contact fixture; no electrochemical cell is inferred.",bias_action)
	var candidate_cells: Array = s.get("experimental_cells", [])
	var qualified_cell := false
	for experimental_cell in candidate_cells:
		if experimental_cell.get("qualified_candidate",false):
			qualified_cell = true
			break
	graph["chemistry"] = node("chemistry","Experimental electrochemical-cell qualification",["polarization"],"EVIDENCE RECORDED" if qualified_cell else "INSTRUMENT REQUIRED",
		"Two actual charge/discharge cycles, bounded load response and thermal screening qualified an experimental candidate; composition and ship-installation safety remain unknown." if qualified_cell else "Assemble four distinct tested material roles; measure open-circuit voltage and load response, run two cycles and assess thermal behavior. Two-terminal polarization alone does not qualify a cell.")
	graph["generation"] = node("generation","Measure collector output",["power_trend"],"INSTRUMENT REQUIRED","Net battery change alone does not isolate solar generation or illumination.")
	graph["photovoltaic"] = node("photovoltaic","Qualify photovoltaic material",["conductivity"],"INSTRUMENT REQUIRED","No verified photoelectric response or collector material.")
	graph["transducer"] = node("transducer","Qualify vibration transducer",["conductivity","mechanical"],"INSTRUMENT REQUIRED","No measured transduction response or electronics design.")
	graph["fabrication"] = node("fabrication","Validate fabrication process",["structure","phase"],"INSTRUMENT REQUIRED","No approved process, manufacturing equipment or material recipe.")
	var installed_capacity := 0.0
	for experimental_cell in candidate_cells:
		if experimental_cell.get("module_installed",false):
			installed_capacity += float(experimental_cell.get("module_capacity_j",0.0))
	graph["prototype_battery"] = node("prototype_battery","Manufacture and install bounded prototype battery",[],"EVIDENCE RECORDED" if installed_capacity>0.0 else "MISSING EVIDENCE","Installed prototype: +%.1f kJ native capacity; not a rated electrical system." % (installed_capacity/1000.0) if installed_capacity>0.0 else "Use qualified cell and QC-passed conductor/insulator parts in Research.")
	graph["battery_design"] = node("battery_design","Validate production battery design and installation",["power_trend","wiring","chemistry","fabrication","prototype_battery"],"INSTRUMENT REQUIRED","Long-cycle safety, rated protection circuitry and production mounting remain unverified.")
	graph["solar_design"] = node("solar_design","Validate collector design",["generation","photovoltaic","fabrication"],"INSTRUMENT REQUIRED","Output model, recipe and installation are unverified.")
	graph["acoustic_design"] = node("acoustic_design","Validate vibration sensor design",["transducer","fabrication"],"INSTRUMENT REQUIRED","Sensor response, electronics and integration remain unverified.")
	graph["propulsion_design"] = node("propulsion_design","Validate propulsion system",["wiring","fabrication","power_trend"],"INSTRUMENT REQUIRED","Energy source, thrust physics, propellant or reaction method and hardware are unverified.")
	return graph

static func candidate_rank(r: Dictionary) -> int:
	var rank := 0
	if r.has("optical_observation"):
		rank += 4
		if positive(r.get("fracture_at_n")) or positive(r.get("no_fracture_at_n")):
			rank += 4
	if positive(r.get("resistance_ohm")):
		rank += 2
	if positive(r.get("temperature_rise_k")):
		rank += 2
	if r.has("phase_melted"):
		rank += 2
	if r.has("bias_pulse_tick"):
		rank += 2
	for q in r.get("questions", []):
		if q.get("id") in ["inspect","crush","electrical","thermal"] and q.get("state") == "ready":
			rank += 1
			break
	return rank

## DFS emits prerequisites in dependency order once. Unknown IDs/cycles fail
## closed; no node can claim completion while its dependencies remain unmet.
static func visit(id: String, graph: Dictionary, visiting: Dictionary, done: Dictionary, rows: Array[Dictionary]) -> bool:
	if visiting.has(id) or not graph.has(id):
		return false
	if done.has(id):
		return true
	visiting[id] = true
	var row: Dictionary = graph[id].duplicate(true)
	var waiting: Array[String] = []
	for dep in row["deps"]:
		if not visit(dep,graph,visiting,done,rows):
			return false
		if done[dep] != "EVIDENCE RECORDED":
			waiting.append(dep)
	if not waiting.is_empty():
		row["state"] = "BLOCKED BY PREREQUISITES"
		row["reason"] += " Waiting for: " + ", ".join(waiting)
		row["action"] = {}
	elif row["state"] == "MISSING EVIDENCE" and not row["action"].is_empty():
		row["state"] = "EXPERIMENT AVAILABLE" if row["action"]["state"] == "ready" else "RESEARCH BLOCKED"
		row["reason"] += " Native gate: " + String(row["action"]["reason"])
	visiting.erase(id)
	done[id] = row["state"]
	rows.append(row)
	return true

static func resolve(root: String, graph: Dictionary) -> Dictionary:
	var rows: Array[Dictionary] = []
	if not visit(root,graph,{}, {},rows):
		return {"valid":false,"rows":[],"recorded":0,"total":0,"next":{}}
	var recorded := 0
	var next := {}
	for row in rows:
		if row["state"] == "EVIDENCE RECORDED":
			recorded += 1
		elif not row["action"].is_empty():
			if next.is_empty() or (next["state"] != "ready" and row["action"]["state"] == "ready"):
				next = row["action"]
	return {"valid":true,"rows":rows,"recorded":recorded,"total":rows.size(),"next":next}

## `graph` is catalog(s), for a caller that asks about many projects at once.
static func for_project(id: String, s: Dictionary, graph: Dictionary = {}) -> Dictionary:
	var roots := {"battery":"battery_design","solar":"solar_design","acoustics":"acoustic_design","propulsion":"propulsion_design"}
	if not roots.has(id):
		return {}
	return resolve(roots[id],catalog(s) if graph.is_empty() else graph)
