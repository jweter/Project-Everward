extends RefCounted
## Deterministic UI advisory tests. These are synthetic read-only observations,
## not gameplay saves or evidence that the authored specimens have these traits.
const Planner=preload("res://earned_eye/engineering_planner.gd")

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
	# D11: an installed prototype names the specific capability it unlocked.
	var installed_drive:=Planner.prototype_goal("propulsion",{"survival_energy":{"drive_force_n":182.0}})
	results.append({"name":"installed ground drive names its actual force and that flight stays locked","ok":installed_drive.get("state")=="complete" and String(installed_drive.get("reason","")).contains("182 N") and String(installed_drive.get("reason","")).contains("flight remains locked")})
	var installed_collector:=Planner.prototype_goal("solar",{"survival_energy":{"collector_peak_w":2.5}})
	results.append({"name":"installed collector names its peak rating (not a generic 'verify capability' line) without implying that is the current output","ok":installed_collector.get("state")=="complete" and String(installed_collector.get("reason","")).contains("2.500 W peak rating") and not String(installed_collector.get("reason","")).contains("Verify the actual capability")})
	return results
