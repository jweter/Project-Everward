extends RefCounted
## Deterministic UI advisory tests. These are synthetic read-only observations,
## not gameplay saves or evidence that the authored specimens have these traits.
const Planner=preload("res://earned_eye/engineering_planner.gd")
const PurposeGuide=preload("res://earned_eye/purpose_guidance.gd")
const Catalog=preload("res://earned_eye/material_catalog.gd")

static func question(id: String, state: String, reason: String="") -> Dictionary:
	return {"id":id,"question":id,"state":state,"explanation":reason}

static func refined(lot: String) -> Dictionary:
	var questions: Array=[]
	for id in Planner.COMPONENT_PATH.slice(0,5):
		questions.append(question(id,"investigated"))
	questions.append(question("qualify_electrical","blocked","Seat the processed lot at the fixture"))
	return {"lot":lot,"provenance":"physical intake receipt","intact_mass_kg":0.0,"phase_melted":true,"refined_lot":"refined:"+lot,"refined_available_kg":0.2,"questions":questions}

static func verify() -> Array[Dictionary]:
	var results: Array[Dictionary]=[]
	var short:=refined("lot-11")
	short["refined_available_kg"]=0.0996
	short["questions"][-1]=question("qualify_electrical","blocked","Recipe needs 100 g. Shortfall: 0.400 g.")
	var available:=refined("lot-04")
	var spent:=refined("lot-02")
	spent.merge({"electrical_stage_count":3,"electrical_kind":"conductor","electrical_qc_pass":true,"electrical_available_kg":0.0},true)
	var s: Dictionary={"campaign_research":[spent,short,available]}
	var next:=Planner.prototype_goal("solar",s)
	results.append({"name":"solar chooses available refined candidate instead of consumed or undersized lots","ok":next.get("lot")=="lot-04" and next.get("question_id")=="qualify_electrical" and next.get("state")=="blocked"})
	results.append({"name":"exclusions name the native 0.400 g shortage and consumed part","ok":str(next.get("excluded")).contains("0.400 g") and str(next.get("excluded")).contains("already consumed")})
	s["campaign_research"]=[spent,short]
	next=Planner.prototype_goal("solar",s)
	results.append({"name":"no viable stock requests another physical candidate","ok":next.get("state")=="acquire" and not next.has("question_id")})
	s["survival_energy"]={"collector_peak_w":1.4}
	results.append({"name":"installed capability supersedes incomplete production DAG","ok":Planner.prototype_goal("solar",s).get("state")=="complete"})
	s["survival_energy"]={"collector_peak_w":1.4,"collector_mounts_used":1,"collector_mounts":3}
	s["campaign_research"]=[spent,short,available]
	var more:=Planner.prototype_goal("solar",s)
	results.append({"name":"one of three collectors installed: the next collector route continues on another lot","ok":more.get("lot")=="lot-04" and more.get("state")!="complete" and String(more.get("array","")).contains("1 of 3 collectors")})
	s["survival_energy"]={"collector_peak_w":4.2,"collector_mounts_used":3,"collector_mounts":3}
	results.append({"name":"all three collector mounts used completes the solar array","ok":Planner.prototype_goal("solar",s).get("state")=="complete"})
	s["campaign_research"]=[spent,short]
	s["survival_energy"]={"collector_peak_w":1.4,"collector_mounts_used":1,"collector_mounts":3}
	var none_left:=Planner.prototype_goal("solar",s)
	results.append({"name":"one collector and no lot for the next: report the rating and how to extend the array","ok":none_left.get("state")=="complete" and String(none_left.get("reason","")).contains("1.400 W peak") and String(none_left.get("reason","")).contains("1 of 3 collectors")})
	s["survival_energy"]={"collector_peak_w":1.4}
	s.erase("survival_energy")
	var conductor:=refined("conductor")
	conductor.merge({"electrical_stage_count":3,"electrical_kind":"conductor","electrical_qc_pass":true,"electrical_available_kg":0.2},true)
	for id in ["qualify_electrical","form_electrical","inspect_electrical"]:
		# Replace qualification's old blocker with earned evidence.
		if id=="qualify_electrical":
			conductor["questions"][-1]=question(id,"investigated")
		else:
			conductor["questions"].append(question(id,"investigated"))
	conductor["questions"].append(question("qualify_drive","ready"))
	conductor["questions"].append(question("qualify_pv","ready"))
	s["campaign_research"]=[conductor]
	results.append({"name":"same qualified part supports alternative unexecuted goals","ok":Planner.prototype_goal("solar",s).get("question_id")=="qualify_pv" and Planner.prototype_goal("propulsion",s).get("question_id")=="qualify_drive"})
	conductor["electrical_available_kg"]=0.0
	conductor["collector_available_kg"]=0.2
	conductor["questions"][-1]=question("qualify_pv","investigated")
	conductor["questions"].append(question("form_collector","investigated"))
	conductor["questions"].append(question("inspect_collector","ready"))
	results.append({"name":"formed collector advances solar but is unavailable for drive","ok":Planner.prototype_goal("solar",s).get("question_id")=="inspect_collector" and Planner.prototype_goal("propulsion",s).get("state")=="acquire"})
	# D01: no-project-selected fallback names the top candidate, not a flat generic line.
	results.append({"name":"no-project fallback names the top-ranked candidate","ok":Planner.no_project_fallback_text([{"title":"Solar collector"},{"title":"Ground drive"}])=="No project selected. Top candidate: Solar collector — review it in Engineering, or choose a question freely in Research."})
	results.append({"name":"no-project fallback with no candidates stays the original generic line","ok":Planner.no_project_fallback_text([])=="Material recovered. Choose a question in Research, or review Engineering."})
	# Owner feedback: Research status needs a clear red/yellow/green traffic light.
	var blocked_color:=Planner.status_color("blocked")
	var ready_color:=Planner.status_color("ready")
	var investigated_color:=Planner.status_color("investigated")
	var other_color:=Planner.status_color("future instrument")
	results.append({"name":"blocked is red, distinct from the other three states","ok":blocked_color!=ready_color and blocked_color!=investigated_color and blocked_color!=other_color})
	results.append({"name":"ready, investigated and the neutral fallback are three distinct colors","ok":ready_color!=investigated_color and ready_color!=other_color and investigated_color!=other_color})
	results.append({"name":"status_color is a pure function of state, not incidental call order","ok":Planner.status_color("blocked")==blocked_color and Planner.status_color("ready")==ready_color})
	# D02: the Engineering project list has a much larger state vocabulary
	# than Research questions; every literal state project()/research_project()
	# can set must land in exactly one of the three traffic-light colors
	# (never the neutral fallback, which would mean an un-colored gap).
	var project_states:=["DIAGNOSE","OPERATING","POWER TEST AVAILABLE","PROTOTYPE INSTALLED","RESEARCH REQUIRED","CRITICAL","POWER DEFICIT","GROUND PROTOTYPE INSTALLED","EXPERIMENT AVAILABLE","RESEARCH BLOCKED","EVIDENCE RECORDED","BLOCKED BY PREREQUISITES","MISSING EVIDENCE","INSTRUMENT REQUIRED","REFERENCE CHECK REQUIRED","PROTOTYPE REFERENCE CHECKED"]
	var neutral:=Color("b8c7c7")
	var all_colored:=true
	for state in project_states:
		if Planner.project_status_color(state)==neutral:
			all_colored=false
	results.append({"name":"every known Engineering project state gets a real traffic-light color, not the unknown fallback","ok":all_colored})
	results.append({"name":"an unrecognized project state still falls back to neutral rather than guessing","ok":Planner.project_status_color("SOME_FUTURE_STATE_NOT_YET_WRITTEN")==neutral})
	results.append({"name":"achieved/operating project states are green like investigated research","ok":Planner.project_status_color("OPERATING")==Planner.status_color("investigated")})
	results.append({"name":"actionable-now project states are yellow like ready research","ok":Planner.project_status_color("EXPERIMENT AVAILABLE")==Planner.status_color("ready")})
	results.append({"name":"blocked/needs-attention project states are red like blocked research","ok":Planner.project_status_color("RESEARCH BLOCKED")==Planner.status_color("blocked") and Planner.project_status_color("CRITICAL")==Planner.status_color("blocked")})
	# Guided start: the drill bit hunt and the charge-first rule.
	var small:={"lot":"small","intact_mass_kg":0.04,"collected_mass_kg":0.04,"questions":[question("inspect","ready")]}
	var fresh:={"lot":"fresh","intact_mass_kg":0.2,"collected_mass_kg":0.2,"questions":[question("inspect","ready")]}
	var held:={"lot":"held","intact_mass_kg":0.2,"collected_mass_kg":0.2,"no_fracture_at_n":250.0,"questions":[question("inspect","investigated"),question("crush","investigated"),question("higher_load","blocked")]}
	var broke:={"lot":"broke","intact_mass_kg":0.2,"collected_mass_kg":0.2,"fracture_at_n":250.0,"questions":[question("inspect","ready")]}
	var hunt:=Planner.hard_rock_steps([small,fresh,broke,held])
	results.append({"name":"drill bit hunt finishes the furthest lot first and skips small or broken ones","ok":hunt.map(func(step): return step["lot"]+":"+step["question_id"])==["held:higher_load","fresh:inspect"]})
	var proven:=held.duplicate()
	proven["no_fracture_at_n"]=750.0
	results.append({"name":"a lot that survived 750 N ends the hunt","ok":Planner.hard_lot_in([fresh,proven]) and not Planner.hard_lot_in([fresh,held]) and Planner.hard_rock_steps([proven]).is_empty()})
	var battery:={"reserve_j":30000.0,"capacity_j":120000.0,"critical_reserve_j":12000.0}
	results.append({"name":"heating of unknown length waits for a charged battery","ok":PurposeGuide.needs_charge({"question_id":"melt"},battery) and not PurposeGuide.needs_charge({"question_id":"inspect"},battery)})
	results.append({"name":"known work must leave the critical reserve intact","ok":PurposeGuide.needs_charge({"question_id":"x","work_j":18000.0},battery) and not PurposeGuide.needs_charge({"question_id":"x","work_j":17000.0},battery)})
	results.append({"name":"a nearly full battery never asks for charge","ok":not PurposeGuide.needs_charge({"question_id":"x","work_j":200000.0},{"reserve_j":110000.0,"capacity_j":120000.0,"critical_reserve_j":12000.0})})
	results.append({"name":"a refusal's first weight is read","ok":PurposeGuide.kilograms("Needs 8.0 kg of rock stored in the cache (1.5 kg now).")==8.0 and PurposeGuide.kilograms("Stop first.")==0.0})
	# D11: an installed prototype names the specific capability it unlocked.
	var installed_drive:=Planner.prototype_goal("propulsion",{"survival_energy":{"drive_force_n":182.0}})
	results.append({"name":"installed ground drive names its actual force and that flight stays locked","ok":installed_drive.get("state")=="complete" and String(installed_drive.get("reason","")).contains("182 N") and String(installed_drive.get("reason","")).contains("flight remains locked")})
	var installed_collector:=Planner.prototype_goal("solar",{"survival_energy":{"collector_peak_w":2.5}})
	results.append({"name":"installed collector names its peak rating (not a generic 'verify capability' line) without implying that is the current output","ok":installed_collector.get("state")=="complete" and String(installed_collector.get("reason","")).contains("2.500 W peak rating") and not String(installed_collector.get("reason","")).contains("Verify the actual capability")})
	# D15: intentionally different synthetic samples with historical and current masses.
	var historic: Dictionary={"lot":"lot-spent","provenance":"physical intake receipt","collected_mass_kg":0.31,"intact_mass_kg":0.0,"resistance_ohm":84.0,"test_voltage_v":1.0,"electrical_kind":"conductor","electrical_stage_count":3,"electrical_qc_pass":true,"electrical_available_kg":0.0,"refined_available_kg":0.0,"refined_lot":"refined-spent"}
	var thermal: Dictionary={"lot":"lot-thermal","provenance":"physical intake receipt","collected_mass_kg":0.12,"intact_mass_kg":0.0,"refined_available_kg":0.0996,"refined_lot":"refined-thermal","refined_mass_kg":0.0996,"refined_purity":0.9729,"residue_mass_kg":0.0204,"catalog_lineage":[{"lot":"residue-thermal","label":"Residue","available_kg":0.0204}],"temperature_rise_k":1.55,"catalog_thermal_receipt":{"temperature_rise_k":1.55,"initial_temperature_k":293.15,"mass_kg":0.12,"heat_input_j":120.0},"phase_melted":true,"phase_peak_k":414.0,"phase_input_j":12353.8}
	var untreated: Dictionary={"lot":"lot-unknown","provenance":"physical intake receipt","intact_mass_kg":0.25}
	var bench: Dictionary={"lot":"bench","provenance":"developer bench (authored specimen)","resistance_ohm":1.0,"intact_mass_kg":1.0}
	var lots: Array=[historic,thermal,untreated,bench]
	var before:=lots.duplicate(true)
	var all_text:=Catalog.catalog_text(lots)
	results.append({"name":"catalog distinguishes recovered original mass, current stock and only physical receipts","ok":all_text.contains("310.000 g | original stock now: 0.000 g") and all_text.contains("99.600 g") and not all_text.contains("bench")})
	results.append({"name":"catalog pairs thermal result with actual receipt conditions rather than cumulative energy","ok":all_text.contains("rise 1.550 K | initial 293.150 K | tested mass 120.000 g | heat input 120.000 J")})
	results.append({"name":"catalog includes derivative identity and current available residue","ok":all_text.contains("Residue (residue-thermal): 20.400 g in inventory")})
	var electrical_text:=Catalog.catalog_text(lots,"electrical")
	results.append({"name":"electrical filter shows historical qualification not live stock, and leaves unknowns unranked","ok":electrical_text.contains("lot-spent") and electrical_text.contains("formed part now 0.000 g") and not electrical_text.contains("lot-unknown") and not electrical_text.contains("lot-thermal")})
	var thermal_text:=Catalog.catalog_text(lots,"thermal")
	results.append({"name":"thermal filter shows measured response only, not untested or unrelated lots","ok":thermal_text.contains("lot-thermal") and not thermal_text.contains("lot-unknown") and not thermal_text.contains("lot-spent")})
	var stock_text:=Catalog.catalog_text(lots,"stock")
	results.append({"name":"available-stock filter excludes spent lots but includes near-threshold and untreated stock","ok":stock_text.contains("lot-thermal") and stock_text.contains("lot-unknown") and not stock_text.contains("lot-spent")})
	results.append({"name":"empty evidence filter does not infer that untested stock is unsuitable","ok":Catalog.catalog_text(lots,"mechanical").contains("Unknown properties do not demonstrate suitability or unsuitability")})
	results.append({"name":"material filtering and display do not mutate any source receipt","ok":lots==before})
	results.append({"name":"a missing original quantity remains unknown rather than consumed","ok":Catalog.row_text({"lot":"unknown","provenance":"physical intake receipt"}).contains("available original mass UNKNOWN")})
	var insulator: Dictionary={"lot":"insulator","provenance":"physical intake receipt","electrical_stage_count":1,"electrical_kind":"insulator"}
	results.append({"name":"insulation qualification is not mislabeled as useless electrical material","ok":Catalog.row_text(insulator).contains("insulation candidate")})
	var bias: Dictionary={"lot":"bias","provenance":"physical intake receipt","bias_pulse_tick":1,"bias_pulse_voltage_v":0.5,"bias_pulse_positive_microamp":181.0,"bias_pulse_negative_microamp":-427.0,"bias_pulse_relaxation_mv":7.0}
	results.append({"name":"negative measured bias current remains a signed observation","ok":Catalog.catalog_text([bias],"electrical").contains("negative -427.000 µA")})
	# #641: native stage 1 qualification is not a passed part inspection.
	var qualified: Dictionary={"lot":"qualified","provenance":"physical intake receipt","electrical_stage_count":1,"electrical_kind":"conductor","refined_resistance_ohm":0.25}
	var formed:=qualified.duplicate(true)
	formed["electrical_stage_count"]=2
	var passed:=formed.duplicate(true)
	passed.merge({"electrical_stage_count":3,"electrical_qc_pass":true},true)
	var failed:=passed.duplicate(true)
	failed["electrical_qc_pass"]=false
	var unknown:=passed.duplicate(true)
	unknown.erase("electrical_qc_pass")
	var neither:=qualified.duplicate(true)
	neither.merge({"electrical_kind":"neither","resistance_ohm":0.5},true)
	var insulation:=qualified.duplicate(true)
	insulation["electrical_kind"]="insulator"
	results.append({"name":"qualified conductor is not a QC-passed part","ok":Catalog.categories(qualified).has("Conductor (refined qualification; QC not yet recorded)")})
	results.append({"name":"formed conductor still awaits QC","ok":Catalog.categories(formed).has("Conductor (refined qualification; QC not yet recorded)")})
	results.append({"name":"successful native QC is explicit","ok":Catalog.categories(passed).has("Conductor (refined qualification; QC passed)")})
	results.append({"name":"failed native QC is explicit and never suggests passed inspection","ok":Catalog.categories(failed).has("Conductor (refined qualification; QC failed)") and Catalog.row_text(failed).contains("QC failed")})
	results.append({"name":"missing QC stays unknown instead of inventing failure","ok":Catalog.categories(unknown).has("Conductor (refined qualification; QC UNKNOWN)") and Catalog.row_text(unknown).contains("QC UNKNOWN") and str(Catalog.measurement_lines(unknown)).contains("QC UNKNOWN")})
	results.append({"name":"unsuitable refined feed cannot be relabeled from its raw resistance","ok":Catalog.categories(neither).has("Neither conductor nor insulator qualified") and not Catalog.categories(neither).has("Conductor candidate")})
	results.append({"name":"insulator qualifier also awaits QC","ok":Catalog.categories(insulation).has("Insulator (refined qualification; QC not yet recorded)")})
	var bulk: Array=[{"source":"rock","label":"Rock","stock_kg":1.0}]
	failed["source_body_id"]="rock:cut-1"
	results.append({"name":"bulk category preserves failure and is not a material qualification claim","ok":str(Catalog.bulk_lines(bulk,[failed],"")).contains("QC failed")})
	return results
