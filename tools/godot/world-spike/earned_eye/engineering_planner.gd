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
		# Baked for their gas: the fragments are no longer the complete lot the screen sorts.
		if questions.any(func(q): return q.get("id") == "capture_gas" and q.get("state") == "investigated"):
			return {}
		question_id = "fragments"
		title = "Investigate fragment separation"
		why = "%s fractured at %.0f N under the tested conditions. %.3f kg of fragments remain; investigate separation before choosing a processing method." % [lot, fracture, fragments]
		requirements = "Install primitive fragment screen from a QC-passed conductor. Complete original fragment lot, deployed port tool, powered optics and CPU; 50 J for modeled classification. Composition, purity and suitability remain unknown."
		if questions.any(func(q): return q.get("id") == "capture_gas"):
			requirements += " Or bake the fragments for the gas still in them; after that they cannot be sorted."
		score = 65
	elif not whole_specimen(record):
		return {}
	elif known_number(negative) and float(negative) > 0.0 and not stood_strong_press(record):
		question_id = "higher_load"
		if float(negative) >= 750.0:
			title = "Find the load that breaks it"
			why = "%s did not fracture at %.0f N, the most the plain fixture presses. The strong press doubles that. Neither figure is a hardness or a building strength." % [lot, negative]
			requirements = "The strong press (1500 N), made at the fabricator from rock proven hard; then the whole specimen seated in it."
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
	elif record.has("temperature_rise_k") and not record.has("phase_melted") and whole_specimen(record) and questions.any(func(q): return q.get("id") == "melt" and q.get("state") in ["ready","blocked"]):
		question_id = "melt"
		title = "Investigate phase transition"
		why = "%s has thermal screening but no phase-cycle evidence. Investigate melting before destructive processing." % lot
		requirements = "Sealed zero-load fixture, powered thermal circuit and CPU, energy and completed cooldown. No fabrication recipe."
	elif record.get("phase_melted", false) == true and not record.has("cast_lot") and whole_specimen(record) and questions.any(func(q): return q.get("id") == "cast_blank" and q.get("state") in ["ready","blocked"]):
		question_id = "cast_blank"
		title = "Manufacture a primitive cast blank"
		why = "%s melted and resolidified in a completed experiment. Casting is now possible; it consumes the intact sample and prevents further intact-sample tests." % lot
		requirements = "Sealed zero-load logical mold, computation, thermal power and stored energy. Purity and engineering suitability remain unknown. Alternatively, choose Separate and refine material in Research to investigate binary separation instead of casting this lot."
	elif stood_strong_press(record):
		# The strongest press there is did not break it, so there is nothing left to press.
		return {}
	elif record.has("optical_observation") and partly_used(record):
		# The crusher seats only a whole specimen (everward_sim_core
		# can_seat_campaign_crusher); cell feed and cut lots are past it.
		return {}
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
		# A historical receipt cannot be restored by a setup toggle.
		if q.get("state") == "blocked" and String(q.get("explanation", "")).strip_edges().to_lower() == "sample not in inventory":
			return {}
		found = true
		requirements += "\nNative gate: " + String(q.get("explanation", "Unavailable"))
		if question_id == "higher_load" and String(q.get("explanation","")).contains("strong press"):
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

# One actionable stage per fraction; no automatic destructive processing.
static func fraction_projects(record: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary]=[]
	if record.get("provenance")!="physical intake receipt" or not record.has("fragment_screen_tick"):
		return result
	var lot: String=String(record.get("lot",""))
	if lot.is_empty():
		return result
	for fraction in ["fine","coarse"]:
		var ids: Array[String]=[fraction+"_electrical",fraction+"_thermal","compact_"+fraction,fraction+"_coupon_electrical"]
		var reasons: Array[String]=["Establish independent packed-bed contact response.","Establish independent mass-aware heat response.","Optional modeled compaction for a paired before/after experiment; consumes the loose fraction, preserves mass.","Measure the manufactured coupon; powder resistance is historical, not a coupon rating."]
		for i in range(ids.size()):
			var id: String=ids[i]
			var native: Dictionary={}
			for q in record.get("questions",[]):
				if q.get("id")==id:
					native=q
					break
			if native.is_empty():
				break
			if native.get("state")=="investigated":
				continue
			if native.get("state") not in ["ready","blocked"]:
				break
			var state: String="EXPERIMENT AVAILABLE" if native["state"]=="ready" else "RESEARCH BLOCKED"
			var entry:=project("fraction:"+lot+":"+fraction,String(native["question"])+" ["+lot+"]",64 if i!=2 else 56,reasons[i],
				"Native gate: "+String(native.get("explanation","Unavailable"))+" | No material identity or component qualification.",state)
			entry["lot"]=lot
			entry["question_id"]=id
			result.append(entry)
			break
	return result

# Native question gates distinguish a blocked existing experiment from an
# instrument that has no executable implementation. Never invent a recipe.
static func instrument_projects(s: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary]=[]
	var records: Array=[]
	var installed: Dictionary={}
	var screen_installed: Dictionary={}
	var has_fragments:=false
	for record in s.get("campaign_research",[]):
		if record.get("provenance")!="physical intake receipt" or String(record.get("lot","")).is_empty():
			continue
		records.append(record)
		if known_number(record.get("metrology_install_tick")) and record["metrology_install_tick"]>0:
			installed=record
		if known_number(record.get("fragment_screen_install_tick")) and record["fragment_screen_install_tick"]>0:
			screen_installed=record
		if known_number(record.get("fragment_mass_kg")) and record["fragment_mass_kg"]>0:
			has_fragments=true
	records.sort_custom(func(a: Dictionary,b: Dictionary)->bool: return String(a["lot"])<String(b["lot"]))
	if records.is_empty():
		return result
	# The existing metrology attachment has an implemented manufacturing path.
	# Surface/shape analysis, chemistry and new fixture designs remain research.
	var metrology:=project("instrument:metrology","Density gauge",68,
		"The eye sees how wide a rock is, but not how heavy it is for its size. This gauge measures its volume, so its density can be worked out.",
		"Reserve an intact unheated sample for later density testing. Recover a separate precursor; characterize, refine, qualify, form and inspect a conductor; install the attachment in the existing fixture. Native gate controls each stage.",
		"RESEARCH REQUIRED")
	var best: Dictionary={}
	var best_rank: int=-1
	var order:=["inspect","electrical","thermal","melt","refine","qualify_electrical","form_electrical","inspect_electrical","install_metrology"]
	for record in records:
		# Native catalog display order is not manufacturing prerequisite order.
		# Resume after the furthest finished step: an optional screen the
		# player skipped must not pin the route to an earlier step.
		var at: Dictionary=route_position(record,order)
		if at.is_empty():
			continue
		var stage: int=at["index"]
		var q: Dictionary=at["question"]
		var id: String=order[stage]
		if stage==4 and not record.get("phase_melted",false):
			continue
		if int(record.get("tray_stage_count",0))>0:
			continue
		# A known insulator or failed QC is not a conductor candidate.
		if int(record.get("electrical_stage_count",0))>0 and record.get("electrical_kind")!="conductor":
			continue
		if int(record.get("electrical_stage_count",0))>=3 and not record.get("electrical_qc_pass",false):
			continue
		# Melting and refining need the whole intact specimen.
		if stage<5 and not whole_specimen(record):
			continue
		if too_small_for_part(record) or permanent_recipe_failure(String(q.get("explanation",""))):
			continue
		# Require the appropriate live input inventory, not historical mass.
		var input_key: String="intact_mass_kg" if stage<5 else ("refined_available_kg" if stage<7 else "electrical_available_kg")
		if not known_number(record.get(input_key)) or record[input_key]<=0.0:
			continue
		var rank: int=stage*2+(1 if q["state"]=="ready" else 0)
		if rank>best_rank:
			best_rank=rank
			best={"lot":record["lot"],"question_id":id,"state":q["state"],"reason":q.get("explanation","")}
	if not installed.is_empty():
		metrology["state"]="PROTOTYPE INSTALLED"
		metrology["score"]=18
		metrology["why"]="Native installation receipt: "+String(installed["lot"])+". Individual density measurements still require their own experiment."
	elif not best.is_empty():
		metrology["lot"]=best["lot"]
		metrology["question_id"]=best["question_id"]
		metrology["state"]="EXPERIMENT AVAILABLE" if best["state"]=="ready" else "RESEARCH BLOCKED"
		metrology["requirements"]+="\nCandidate: "+String(best["lot"])+" | Native gate: "+String(best["reason"])
	result.append(metrology)
	var xrf:=project("instrument:xrf","XRF - X-ray fluorescence spectroscopy",66,
		"Elemental screening can guide further investigation without establishing compound identity.",
		"Separate QC-passed conductor, abstract prototype (500 J), synthetic reference check (100 J), then physical specimen screening (150 J). Native gates control availability.",
		"RESEARCH REQUIRED")
	var xrf_install: Dictionary={}
	var xrf_candidate: Dictionary={}
	for record in records:
		if known_number(record.get("xrf_install_tick")) and record["xrf_install_tick"]>0:
			xrf_install=record
		for q in record.get("questions",[]):
			if q.get("id")=="install_xrf" and q.get("state") in ["ready","blocked"] and record.get("electrical_kind")=="conductor" and record.get("electrical_qc_pass",false) and record.get("electrical_available_kg",0.0)>0:
				if xrf_candidate.is_empty() or (xrf_candidate["state"]!="ready" and q["state"]=="ready"):
					xrf_candidate={"lot":record["lot"],"question":q,"state":q["state"]}
	if not xrf_install.is_empty():
		xrf["state"]="REFERENCE CHECK REQUIRED"
		xrf["why"]="Native XRF installation receipt: "+String(xrf_install["lot"])
		if xrf_install.has("xrf_calibration_tick"):
			xrf["state"]="PROTOTYPE REFERENCE CHECKED"
			xrf["score"]=18
			xrf["why"]+=". Individual sample spectra must be independently earned."
		else:
			for q in xrf_install.get("questions",[]):
				if q.get("id")=="calibrate_xrf" and q.get("state") in ["ready","blocked"]:
					xrf["lot"]=xrf_install["lot"]
					xrf["question_id"]=q["id"]
					xrf["state"]="EXPERIMENT AVAILABLE" if q["state"]=="ready" else "RESEARCH BLOCKED"
					xrf["requirements"]+="\nNative gate: "+String(q["explanation"])
	elif not xrf_candidate.is_empty():
		xrf["lot"]=xrf_candidate["lot"]
		xrf["question_id"]="install_xrf"
		xrf["state"]="EXPERIMENT AVAILABLE" if xrf_candidate["state"]=="ready" else "RESEARCH BLOCKED"
		xrf["requirements"]+="\nNative gate: "+String(xrf_candidate["question"]["explanation"])
	result.append(xrf)
	if xrf_install.has("xrf_calibration_tick"):
		for record in records:
			if record.has("xrf_scan_tick") or (float(record.get("intact_mass_kg",0.0))<=0.0 and float(record.get("fragment_mass_kg",0.0))<=0.0):
				continue
			for q in record.get("questions",[]):
				if q.get("id")!="scan_xrf" or q.get("state") not in ["ready","blocked"]:
					continue
				var lot: String=record["lot"]
				var ready: bool=q["state"]=="ready"
				var screening:=project("xrf:scan:"+lot,"XRF screening — "+lot,63 if ready else 45,
					"Independent nondestructive elemental diagnostic channels for retained physical material.",
					"150 J; no material consumed. Native gate: "+String(q["explanation"]),
					"EXPERIMENT AVAILABLE" if ready else "RESEARCH BLOCKED")
				screening["lot"]=lot
				screening["question_id"]="scan_xrf"
				result.append(screening)
				break
	# Listed before anything is broken too: its plan leads from the conductor to the fracture.
	var screen:=project("instrument:fragments","Sieve for crushed rock",67 if has_fragments else 22,
		"Fractured material can be separated into modeled fine and coarse fractions.",
		"Separate QC-passed conductor, existing zero-load fixture, powered CPU/optics and 200 J. Sorting costs 50 J. Particle size does not establish composition.",
		"RESEARCH REQUIRED")
	if not screen_installed.is_empty():
		screen["state"]="PROTOTYPE INSTALLED"
		screen["score"]=18
		screen["why"]="Native installation receipt: "+String(screen_installed["lot"])
	else:
		for record in records:
			if not known_number(record.get("electrical_available_kg")) or record["electrical_available_kg"]<=0:
				continue
			if record.get("electrical_kind")!="conductor" or not record.get("electrical_qc_pass",false):
				continue
			for q in record.get("questions",[]):
				if q.get("id")=="install_fragment_screen" and q.get("state") in ["ready","blocked"]:
					if screen.has("question_id") and (screen["state"]=="EXPERIMENT AVAILABLE" or q["state"]!="ready"):
						continue
					screen["lot"]=record["lot"]
					screen["question_id"]=q["id"]
					screen["state"]="EXPERIMENT AVAILABLE" if q["state"]=="ready" else "RESEARCH BLOCKED"
					screen["requirements"]+="\nNative gate: "+String(q["explanation"])
	result.append(screen)
	result.append_array(lab_part_projects(s))
	return result

## Strong press and reaction cell (docs/STRONG_PRESS_AND_REACTION_CELL_MK1.md):
## the fabricator makes both from rock proven hard. Each is listed once a
## specimen has a question that only it can answer.
const LAB_PARTS := [
	["higher_load","strong_press","Strong press, 1500 N",62,"Some rock stands the full 750 N of the fixture. Twice the force finds the load that breaks it, and gives you fragments of rock too hard to crush today.",
		"1.5 kg of rock proven hard, 3000 J and 90 s at the fabricator. The load that breaks a specimen is not its hardness or its strength as a building material."],
	["burn","reaction_cell","Reaction cell",35,"Find out whether a rock changes chemically when hot. A spot is heated in vacuum, then in rock gas: weight lost is gas leaving, weight gained is oxygen taken up.",
		"1.0 kg of rock proven hard, 3000 J and 90 s at the fabricator, then 900 J and 2 g of captured gas for each test. It shows that something reacts, not which compound forms."]]
## It stood more than the plain fixture's 750 N: the strong press has given its answer.
static func stood_strong_press(record: Dictionary) -> bool:
	return positive_value(record.get("no_fracture_at_n")) and float(record["no_fracture_at_n"])>750.0

## The way from the wreck to orbit. Every other project is optional research.
const MAIN_PATH := ["optics","battery","endurance","solar","arm","propulsion"]
static func optional(id: String) -> bool:
	return not id.is_empty() and not id in MAIN_PATH

## One use answers what the part was built for. More rock can be tested in
## Research, but it must not keep the goal open for every sample there is.
static func lab_part_used(id: String, records: Array) -> bool:
	if id=="burn":
		return records.any(func(r): return known_number(r.get("reaction_test_tick")))
	return records.any(func(r): return stood_strong_press(r) or positive_value(r.get("fracture_at_n")) and float(r["fracture_at_n"])>750.0)

static func lab_part_projects(s: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary]=[]
	for spec in LAB_PARTS:
		var built: bool=s.get("fabricator",{}).get(spec[1],false)
		var waiting: Array[String]=[]
		var target: Dictionary={}
		for record in s.get("campaign_research",[]):
			for q in record.get("questions",[]):
				if q.get("id")!=spec[0]:
					continue
				var stood: bool=positive_value(record.get("no_fracture_at_n")) and float(record["no_fracture_at_n"])>=750.0 and not stood_strong_press(record)
				if q.get("state")=="future instrument" or String(q.get("explanation","")).contains("strong press"):
					waiting.append(record["lot"])
				elif built and q.get("state") in ["ready","blocked"] and (spec[0]=="burn" or stood) and not lot_spent(String(q.get("explanation",""))) and (target.is_empty() or (target["state"]!="ready" and q["state"]=="ready")):
					target={"lot":record["lot"],"state":q["state"],"reason":String(q.get("explanation",""))}
		if not built and waiting.is_empty():
			continue
		var item:=project("instrument:"+String(spec[0]),spec[2],spec[3],spec[4],spec[5],"PROTOTYPE INSTALLED" if built else "RESEARCH REQUIRED")
		if built and lab_part_used(spec[0],s.get("campaign_research",[])):
			item["score"]=18
		elif not target.is_empty():
			item["state"]="EXPERIMENT AVAILABLE" if target["state"]=="ready" else "RESEARCH BLOCKED"
			item["lot"]=target["lot"]
			item["question_id"]=spec[0]
			item["requirements"]+="\nNative gate: "+String(target["reason"])
		out.append(item)
	return out

## Vibration Sensor Mk I (docs/VIBRATION_SENSOR_MK1.md): a QC-passed conductor
## becomes a contact transducer; then non-destructive tap tests per specimen.
static func vibration_project(s: Dictionary) -> Dictionary:
	var item:=project("acoustics","Vibration sensor",30,
		"Tap intact specimens and listen to how they ring: a non-destructive screen for internal flaws before committing a rock to crushing or a recipe.",
		"A separate QC-passed conductor becomes the transducer (300 J); each tap test costs 30 J and keeps the specimen intact. A high Q is a screen, not proof of strength.",
		"RESEARCH REQUIRED")
	var installed: Dictionary={}
	var candidate: Dictionary={}
	var tap: Dictionary={}
	var tapped: bool=s.get("campaign_research",[]).any(func(r): return r.has("tap_test_tick"))
	for record in s.get("campaign_research",[]):
		if known_number(record.get("vibration_install_tick")) and record["vibration_install_tick"]>0:
			installed=record
		for q in record.get("questions",[]):
			if q.get("id")=="install_vibration" and q.get("state") in ["ready","blocked"] and record.get("electrical_kind")=="conductor" and record.get("electrical_qc_pass",false) and record.get("electrical_available_kg",0.0)>0:
				if candidate.is_empty() or (candidate["state"]!="ready" and q["state"]=="ready"):
					candidate={"lot":record["lot"],"question":q,"state":q["state"]}
			if q.get("id")=="tap_test" and q.get("state")=="ready" and tap.is_empty():
				tap={"lot":record["lot"],"question":q}
	if not installed.is_empty():
		item["state"]="PROTOTYPE INSTALLED"
		item["score"]=18
		item["why"]="Vibration sensor installed from "+String(installed["lot"])+". Tap intact specimens in Research (30 J each)."
		if not tap.is_empty() and not tapped:
			item["tap_lot"]=tap["lot"]
	elif not candidate.is_empty():
		item["lot"]=candidate["lot"]
		item["question_id"]="install_vibration"
		item["state"]="EXPERIMENT AVAILABLE" if candidate["state"]=="ready" else "RESEARCH BLOCKED"
		item["requirements"]+="\nNative gate: "+String(candidate["question"]["explanation"])
	return item

## Share of a full battery below which a draining probe should think about sleep.
const LOW_BATTERY := 0.35

static func lens_summary(s: Dictionary) -> String:
	var lens: Dictionary = s.get("optical_lens", {})
	if bool(lens.get("installed", false)):
		var left := view_upgrades_left(s)
		return "Lens Mk I installed: the feed resolves %d px across (was %d). %s" % [int(lens.get("feed_px", lens.get("resolution_px", 0))), int(lens.get("baseline_px", 160)),
			"Every view upgrade is fitted." if left.is_empty() else "Still to fit: %s." % ", ".join(left)]
	return "Live camera feed at 160 px. Make Optical Lens Mk I through Research for a sharper view."

## What the eye can still gain: the lens, three colour filters, the scan mirror and the fine stage.
static func view_upgrades_left(s: Dictionary) -> Array[String]:
	var lens: Dictionary = s.get("optical_lens", {})
	var filters: Dictionary = s.get("colour_filters", {})
	var bands: int = Array(filters.get("bands", [])).size()
	var mirror := int(lens.get("mirror", 0))
	var left: Array[String] = []
	if not bool(lens.get("installed", false)):
		left.append("Optical Lens Mk I")
	if bands < 3:
		left.append("colour filters (%d of 3 fitted)" % bands)
	if mirror < 1:
		left.append("scan mirror")
	if mirror < 2:
		left.append("fine crystal stage")
	return left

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
	result.append(project("optics", "Improve your view", 25 if online else 100,
		lens_summary(s) if online else "The eye is switched off. Switch it back on to see; the parts you fitted are still there." if bool(s.get("optical_lens", {}).get("installed", false)) else "No visual feed. Test the surviving optical head before assuming it is functional.",
		"Existing optical head, usable CPU, native sensor power. Lens Mk I: a melted, cast specimen, the fixture and powered optics.", eye_state))
	# A working camera is only the start of this project.
	result[-1]["unfinished"] = online and not view_upgrades_left(s).is_empty()
	var installed_module := false
	var banked_module := false
	for cell in s.get("experimental_cells",[]):
		installed_module = installed_module or cell.get("module_installed",false)
		banked_module = banked_module or cell.get("module_manufactured",false)
	result.append(project("battery", "Additional battery", 20 if installed_module else 85 if draining else 55,
		"The battery is installed. It stores more, but it does not make power: more solar collectors do." if installed_module else "The battery is made. Install it in Research." if banked_module else "Store more energy, so work can go on after sunset. Four rocks become a test cell; the cell and two electrical parts become a battery.",
		"Rock and the Research bench. No fabricator is needed. The probe has room for one battery.", "PROTOTYPE INSTALLED" if installed_module else "RESEARCH REQUIRED"))
	# The probe drains every night. That is a project only once the battery is getting low.
	var charge := float(power.get("reserve_j",0.0))/maxf(1.0,float(power.get("capacity_j",1.0)))
	if not power.is_empty() and (power.get("critical",false) or draining and charge<LOW_BATTERY):
		result.append(project("endurance","Save battery power",120 if power.get("critical",false) else 95,"The battery is low, and the probe uses more power than it makes. Switch off what you do not need, then sleep until the sun has refilled the battery.","Nothing to build. The switches for the computer, the eye and the heater are in Power.","CRITICAL" if power.get("critical",false) else "POWER DEFICIT"))
	var collector_peak: float=float(power.get("collector_peak_w",0.0))
	result.append(project("solar", "Solar collector extension", 90 if draining else 50,
		(solar_array_note(power) if not solar_array_full(power) and power.has("collector_mounts") else "Collector array installed: %.3f W peak. Evaluate remaining generation deficit." % collector_peak) if collector_peak>0 else "Measured native solar output %.1f W; investigate improved generation." % power["generation_w"] if not power.is_empty() else "Investigate the surviving solar fragment and ways to increase charging.",
		"Scoped photovoltaic screening, forming, load QC and explicit installation, one refined lot per collector, up to %d mounts; larger rated arrays remain research." % int(power.get("collector_mounts",1)), "PROTOTYPE INSTALLED" if solar_array_full(power) else "RESEARCH REQUIRED"))
	var arm_repaired := bool(s.get("arm_repair", {}).get("repaired", false))
	result.append(project("arm", "Manipulator recovery", 15 if arm_repaired else 70 if online else 45,
		"Starboard arm repaired. It braces the wreck, so arm jobs take a third less time." if arm_repaired else "Restore physical interaction to retrieve and assemble materials.",
		"Working optics, the surviving port arm, and a fabricator with rock proven hard.", "OPERATING" if arm_repaired else "DIAGNOSE"))
	result.append(vibration_project(s))
	var ground_force: float=float(power.get("drive_force_n",0.0))
	result.append(project("propulsion", "Propulsion and ground mobility", 10,
		"Ground drive installed: %.0f N proxy. Bounded trials available in Power; flight remains locked." % ground_force if ground_force>0 else "Test a qualified conductor for actuator force and install a scoped ground drive.",
		"Ground traction proxy first; reaction mass, flight propulsion, terrain and rated hardware remain unverified.", "GROUND PROTOTYPE INSTALLED" if ground_force>0 else "RESEARCH REQUIRED"))
	for record in s.get("campaign_research", []):
		var next := research_project(record, record.get("questions", []))
		if not next.is_empty():
			result.append(next)
		result.append_array(fraction_projects(record))
	result.append_array(instrument_projects(s))
	var graph := Dependencies.catalog(s)
	for entry in result:
		var prototype := prototype_goal(entry["id"],s)
		if not prototype.is_empty():
			entry["prototype"]=prototype
		var dependency := Dependencies.for_project(entry["id"],s,graph)
		if not dependency.is_empty():
			# A test this specimen can never do is not a next step.
			if lot_spent(String(dependency["next"].get("reason",""))) and dependency["next"].get("state")=="blocked":
				dependency["next"] = {}
			entry["dependencies"] = dependency
	result.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return int(a["score"]) > int(b["score"]) if a["score"] != b["score"] else String(a["id"]) < String(b["id"]))
	return result

# Prototype routes are distinct from the long-term production qualification DAG.
# Only earned observations, live inventory and native question gates participate.
const COMPONENT_PATH := ["inspect","electrical","thermal","melt","refine","qualify_electrical","form_electrical","inspect_electrical"]
const PROTOTYPE_PATHS := {"solar":["qualify_pv","form_collector","inspect_collector","install_collector"],"propulsion":["qualify_drive","install_drive"]}
const PURPOSES := {"coat_filters":"Lay thin films on clear glass, one stack each for red, green and blue. Each lets one colour through and turns the rest back, so the eye sees in full colour.","burn":"Heat a small spot in vacuum, then in rock gas, and weigh it: does this rock react?","inspect":"Record appearance before testing the material.","electrical":"Find out whether this rock carries current.","thermal":"Measure heat response before trying to process the specimen.","melt":"Find out whether this sample can be melted with the available fixture.","refine":"Separate the useful part of the rock from the rest. This uses the specimen up.","qualify_electrical":"See whether the refined material carries current well enough for electrical parts. From then on it can only become an electrical part, not a storage tray.","form_electrical":"Press the refined material into an electrical part. This uses it up.","inspect_electrical":"Check the new electrical part before anything is built from it.","qualify_pv":"Shine light on the part and see whether it makes current. Not every part does.","form_collector":"Turn the electrical part into a solar collector. It cannot become anything else after that.","inspect_collector":"Measure how much power the collector gives before it is mounted.","install_collector":"Mount the collector on the probe, so the battery charges faster.","qualify_drive":"Measure how hard the part can pull as a motor.","install_drive":"Build the part into the tracks, so the probe can drive.","cast_blank":"Cast the melted specimen into a solid blank; a blank is the lens feedstock.","qualify_lens":"Shine light through the blank; a lens needs at least 50% transmission. Suitability is not known beforehand.","form_lens":"Grind 20 g of the blank into a 12 g lens; 8 g becomes scrap.","inspect_lens":"Measure how much detail the lens resolves; it must beat the old optic by enough to be worth fitting (240 px).","install_lens":"Fit the checked lens; the optical feed then renders at the measured resolution.","drop_test":"Drop an intact specimen 0.30 m and time the fall: g = 2h/t². Flight needs thrust greater than mass times this gravity.","outgas_test":"Warm a sealed specimen to 373 K and measure the gas it releases. Rock with at least 2% gas by mass is worth capturing as thruster propellant.","capture_gas":"Seat the whole gas-rich specimen and heat it to 373 K in the sealed fixture; its gas goes into the propellant tank and the degassed rock stays in storage. It can no longer be melted or cast as a whole specimen.","form_thruster":"Machine 90 g of a QC-passed electrical part into a nozzle and valve; the rest is scrap and the part can no longer become anything else.","test_thruster":"Fire a 5 g pulse of captured gas through the nozzle on the fixture and measure thrust; it must exceed the wreck's weight at measured gravity.","install_thruster":"Mount the tested thruster on the wreck; its thrust must exceed the wreck's weight now, so strip dead structure first if it falls short. A guided hop then needs kilograms of gas from baked drilled rock; specimen gas covers only grams.","measure_filter":"Measure how strongly the cast glass prefers red, green or blue; neutral or weak glass cannot make a filter.","cut_filter":"Cut 5 g of the blank into a filter disc for its colour band.","install_filter":"Mount the filter after the lens; standing still, the feed then shows that colour band.","install_vibration":"Turn a QC-passed conductor into a contact transducer; it can no longer become a collector, drive or other instrument.","tap_test":"Tap the intact specimen and record its ring frequency and decay (Q); non-destructive, a screen for flaws, not proof of strength."}

static func prototype_goal(id: String, s: Dictionary) -> Dictionary:
	if not PROTOTYPE_PATHS.has(id):
		return {}
	var power: Dictionary=s.get("survival_energy",{})
	# The opening solar array has several mounts: one installed collector only
	# completes the route when every mount is used (or the snapshot predates mounts).
	var array_done: bool=solar_array_full(power)
	if (id=="solar" and array_done) or (id=="propulsion" and positive_value(power.get("drive_force_n"))):
		# D11: name the actual unlocked capability, not a generic
		# "verify the capability" -- the owner finding specifically asked
		# what an installed milestone unlocks. Collector wording names the
		# fixed peak RATING, not current output: collector_peak_w is a
		# constant, while actual instantaneous generation (collector_generation_w
		# in everward_sim.cpp) scales with current irradiance and can be far
		# lower, including zero in darkness -- stating peak as "generating now"
		# would misstate the live energy picture Power already shows correctly
		# (Codex review on #647).
		var unlocked: String="%.3f W peak rating (actual output scales with current light; see Power)"%power["collector_peak_w"] if id=="solar" else "%.0f N bounded ground-drive mobility (flight remains locked)"%power["drive_force_n"]
		return {"state":"complete","reason":"Collector installed, "+unlocked+"." if id=="solar" else "Drive installed; unlocks "+unlocked+". Verify in Power."}
	var route: Array=COMPONENT_PATH+PROTOTYPE_PATHS[id]
	var best: Dictionary={}
	var best_rank: int=-1
	var rejected: Array[String]=[]
	var records: Array=s.get("campaign_research",[]).duplicate()
	records.sort_custom(func(a: Dictionary,b: Dictionary)->bool: return String(a.get("lot",""))<String(b.get("lot","")))
	for record in records:
		var lot: String=record.get("lot","")
		if record.get("provenance")!="physical intake receipt" or lot.is_empty():
			continue
		var why: String=""
		if record.get("tray_stage_count",0)>0:
			why="committed to tray fabrication"
		elif record.has("phase_melted") and not record["phase_melted"]:
			why="did not melt under the available phase test"
		elif record.get("electrical_stage_count",0)>0 and record.get("electrical_kind")!="conductor":
			why="not a qualified conductor"
		elif record.get("electrical_stage_count",0)>=3 and not record.get("electrical_qc_pass",false):
			why="electrical QC did not pass"
		elif record.has("refined_lot") and record.get("electrical_stage_count",0)<2 and not positive_value(record.get("refined_available_kg")):
			why="refined stock no longer available"
		elif record.get("electrical_stage_count",0)>=2 and not positive_value(record.get("electrical_available_kg")) and not (id=="solar" and positive_value(record.get("collector_available_kg"))):
			why="electrical part already consumed or unavailable"
		elif not record.has("refined_lot") and not positive_value(record.get("intact_mass_kg")):
			why="no intact precursor remains"
		elif record.get("electrical_stage_count",0)==0 and rock_never_makes(records,rock_of(lot),"conductor"):
			why="another piece of this rock was tried and makes no conductor"
		if not why.is_empty():
			rejected.append(lot+": "+why)
			continue
		var at: Dictionary=route_position(record,route)
		if at.is_empty():
			continue
		var stage: int=at["index"]
		var q: Dictionary=at["question"]
		if stage<=route.find("refine") and not whole_specimen(record):
			rejected.append(lot+": "+PARTLY_USED)
			continue
		if too_small_for_part(record):
			rejected.append(lot+": too small to become a part (%.0f g needed)"%(1000.0*PART_LOT_KG))
			continue
		var reason: String=q.get("explanation","")
		# Native gate explicitly reports recipe/observed qualification failure;
		# don't advise endlessly repeating the same impossible setup.
		if permanent_recipe_failure(reason):
			rejected.append(lot+": "+reason)
			continue
		var rank: int=stage*2+(1 if q["state"]=="ready" else 0)
		if rank>best_rank:
			best_rank=rank
			best={"lot":lot,"question_id":q["id"],"question":q["question"],"state":q["state"],"reason":reason,"purpose":PURPOSES[route[stage]],"stage":stage+1,"total":route.size()}
	var array_note: String=solar_array_note(power) if id=="solar" else ""
	if best.is_empty() and not array_note.is_empty():
		# Some collectors are installed and no lot can build the next one now:
		# report the installed rating first, then how to extend the array.
		return {"state":"complete","reason":"Collector installed, %.3f W peak rating (actual output scales with current light; see Power). %s" % [float(power["collector_peak_w"]),array_note],"excluded":rejected}
	if best.is_empty():
		return {"state":"acquire","reason":(array_note+" " if not array_note.is_empty() else "")+"Recover another unspent physical specimen; no current lot can advance this route.","excluded":rejected}
	best["excluded"]=rejected
	if not array_note.is_empty():
		best["array"]=array_note
	return best

## True when every opening collector mount is used. Snapshots without mount
## counts keep the old single-collector meaning (any installed collector).
static func solar_array_full(power: Dictionary) -> bool:
	if not positive_value(power.get("collector_peak_w")):
		return false
	if not power.has("collector_mounts"):
		return true
	return int(power.get("collector_mounts_used",0))>=int(power["collector_mounts"])

## "1 of 3 collectors installed (3.929 W peak)." or empty before the first.
static func solar_array_note(power: Dictionary) -> String:
	if not positive_value(power.get("collector_peak_w")) or not power.has("collector_mounts"):
		return ""
	return "%d of %d collectors installed (%.3f W peak); build the next from another refined lot." % [int(power.get("collector_mounts_used",0)),int(power["collector_mounts"]),float(power["collector_peak_w"])]

## Native recipe/qualification explanations that no later action clears for
## the same lot: its mass, purity or fit is simply wrong for the recipe.
## Refining keeps about two thirds of a rough specimen, and a part needs 100 g of
## refined feed, so a smaller specimen can never become one.
const PART_LOT_KG := 0.16

static func too_small_for_part(record: Dictionary) -> bool:
	return not record.has("refined_lot") and known_number(record.get("collected_mass_kg")) and float(record["collected_mass_kg"])<PART_LOT_KG-1e-9

## The rock a lot came from. A cut, a portion and a piece that came loose later
## are the same material as the rest of it.
static func rock_of(lot: String) -> String:
	for mark: String in ["-fresh-","-cut-","-portion-"]:
		var at:=lot.find(mark)
		if at>=0:
			return lot.substr(0,at)
	return lot

static func same_rock(records: Array, rock: String) -> Array:
	return records.filter(func(r): return rock_of(String(r.get("lot","")))==rock)

## One tested sample speaks for all of its rock: has it made a good part of this
## kind, or shown that it never will?
static func rock_makes(records: Array, rock: String, kind: String) -> bool:
	return same_rock(records,rock).any(func(r): return r.get("electrical_kind")==kind and r.get("electrical_qc_pass",false))

static func rock_never_makes(records: Array, rock: String, kind: String) -> bool:
	return same_rock(records,rock).any(func(r):
		var stages:=int(r.get("electrical_stage_count",0))
		return r.get("phase_melted",true)==false or stages>0 and r.get("electrical_kind")!=kind or stages>=3 and not r.get("electrical_qc_pass",false))

const RECIPE_FAILURES := ["Shortfall:","Feed exceeds fixture capacity","Target fraction below requirement","No light response measured","Passed load QC","Passed 125 N proxy"]

static func permanent_recipe_failure(reason: String) -> bool:
	return RECIPE_FAILURES.any(func(p): return reason.contains(p))

## Some of the collected specimen is gone (cut, used in a cell, processed).
## Unlike whole_specimen, a record without both masses is not called partly used.
# The next test on each whole, unheated lot toward proving it survives 750 N:
# look at it, crush it at 250 N, then try the higher load.
static func hard_rock_steps(records: Array, purpose: String="Find a specimen hard enough to survive 750 N, so it can become a drill bit.") -> Array[Dictionary]:
	var out: Array[Dictionary]=[]
	for record in records:
		if not bit_sized(record) or record.has("phase_melted") or positive_value(record.get("fracture_at_n")) or known_soft(record,records):
			continue
		var held: Variant=record.get("no_fracture_at_n")
		if positive_value(held) and float(held)>=750.0:
			continue
		var states: Dictionary={}
		for q in record.get("questions",[]):
			states[q["id"]]=q["state"]
		for id in HARD_ORDER:
			if states.get(id,"") in ["ready","blocked"]:
				out.append({"lot":record["lot"],"question_id":id,"why":"","purpose":purpose})
				break
	# Finish the lot that is furthest along before opening another.
	out.sort_custom(func(a,b): return HARD_ORDER.find(a["question_id"])>HARD_ORDER.find(b["question_id"]) if a["question_id"]!=b["question_id"] else String(a["lot"])<String(b["lot"]))
	return out

## Another sample of the same rock already broke at or below 750 N.
static func known_soft(record: Dictionary, records: Array) -> bool:
	var rock:=rock_of(String(record.get("lot","")))
	return not rock.is_empty() and records.any(func(r): return rock_of(String(r.get("lot","")))==rock and positive_value(r.get("fracture_at_n")) and float(r["fracture_at_n"])<=750.0)

## With no hard rock left to find, a sample that stands 250 N still makes a
## slower bit, so the probe can always drill again.
static func soft_bit_steps(records: Array) -> Array[Dictionary]:
	var out: Array[Dictionary]=[]
	for record in records:
		if not bit_sized(record) or record.has("phase_melted") or positive_value(record.get("fracture_at_n")) or positive_value(record.get("no_fracture_at_n")):
			continue
		for id in ["inspect","crush"]:
			if record.get("questions",[]).any(func(q): return q["id"]==id and q["state"] in ["ready","blocked"]):
				out.append({"lot":record["lot"],"question_id":id,"why":"","purpose":"See if this sample stands 250 N. Then it can become a drill bit: slower than one of hard rock, but it cuts."})
				break
	return out

static func soft_lot_in(records: Array) -> bool:
	return records.any(func(r): return bit_sized(r) and not r.has("phase_melted") and positive_value(r.get("no_fracture_at_n")) and not positive_value(r.get("fracture_at_n")))

## Test portions banked from one outcrop's drilled rock.
static func portions_of(rock: String, records: Array) -> Array:
	return records.filter(func(r): return String(r.get("lot","")).begins_with(rock+"-portion-"))

## This outcrop's rock broke below 750 N, so no more portions of it can help.
static func rock_broke(rock: String, records: Array) -> bool:
	return portions_of(rock,records).any(func(r): return positive_value(r.get("fracture_at_n")) and float(r["fracture_at_n"])<=750.0)

## The native grinder needs a whole lot of at least 50 g (kDrillBitMinKg).
static func bit_sized(record: Dictionary) -> bool:
	return whole_specimen(record) and float(record.get("intact_mass_kg",0.0))>=0.05-1e-9

static func hard_lot_in(records: Array) -> bool:
	return records.any(func(r): return bit_sized(r) and positive_value(r.get("no_fracture_at_n")) and float(r["no_fracture_at_n"])>=750.0)

const HARD_ORDER := ["inspect","crush","higher_load"]

# This lot can never run the experiment, whatever the player sets up.
# Refusals from the drop, gas and thruster work that nothing done later clears.
const SPENT := ["sample not in inventory","All the fragments of this specimen","Complete original fragment lot required","Untreated specimen required","Intact unprocessed specimen required","Melting already drove off","Melted specimens are no longer","Fractured specimens","Intact specimen must be in storage","Too little gas","The whole intact specimen","Available QC-passed electrical part","Part is "]
static func lot_spent(reason: String) -> bool:
	return permanent_recipe_failure(reason) or SPENT.any(func(p): return reason.begins_with(p))

static func partly_used(record: Dictionary) -> bool:
	return known_number(record.get("collected_mass_kg")) and known_number(record.get("intact_mass_kg")) and not whole_specimen(record)

const PARTLY_USED := "the intact specimen is no longer whole (cut, used in a test cell or processed), and melting needs all of it"

## Where a lot stands on an ordered route: the first unfinished step after the
## furthest finished one. Earlier unfinished steps were optional screens the
## native gates let the player skip. Returns {} when the route is finished, or
## when that step is absent or not actionable (future instrument).
static func route_position(record: Dictionary, route: Array) -> Dictionary:
	var questions: Dictionary={}
	for q in record.get("questions",[]):
		questions[q.get("id")]=q
	var start: int=0
	for i in route.size():
		if questions.get(route[i],{}).get("state")=="investigated":
			start=i+1
	if start>=route.size():
		return {}
	var q: Dictionary=questions.get(route[start],{})
	if q.get("state") not in ["ready","blocked"]:
		return {}
	return {"index":start,"question":q}

## Native melt, cast, refine and cell assembly need the whole collected
## specimen (everward_sim_core phase_blocker). Synthetic records without the
## collected mass are treated as whole.
static func whole_specimen(record: Dictionary) -> bool:
	if not known_number(record.get("collected_mass_kg")):
		return positive_value(record.get("intact_mass_kg"))
	return positive_value(record.get("intact_mass_kg")) and absf(float(record["intact_mass_kg"])-float(record["collected_mass_kg"]))<1e-9

static func positive_value(value: Variant) -> bool:
	return known_number(value) and float(value)>0.0

static func project_target(item: Dictionary) -> Dictionary:
	if item.has("prototype"):
		var route: Dictionary=item["prototype"]
		return route if route.has("question_id") else {}
	if item.has("lot") and item.has("question_id"):
		return item
	return item.get("dependencies",{}).get("next",{})

# D01: when no Engineering project is chosen yet, name the top-ranked
# candidate instead of a flat generic line. Pure text decision, independent
# of which earlier live-state guard (power, optics, phase cycle...) decided
# this message is the one to show.
# Owner feedback (2026-12-19, post-#644): the blocked/investigated note in
# Research wasn't readable at a glance. One shared traffic-light mapping for
# every question-state color, used by both the question list and the pinned
# detail text, so they never disagree: red = blocked, yellow = ready (not yet
# done), green = investigated (done), gray = not yet relevant.
static func status_color(state: String) -> Color:
	match state:
		"blocked":
			return Color("ff6b6b")
		"ready":
			return Color("ffd166")
		"investigated":
			return Color("6bcf7f")
		_:
			return Color("b8c7c7")

static func no_project_fallback_text(entries: Array) -> String:
	if entries.is_empty():
		return "Material recovered. Choose a question in Research, or review Engineering."
	return "No project selected. Top candidate: "+String(entries[0]["title"])+" — review it in Engineering, or choose a question freely in Research."
