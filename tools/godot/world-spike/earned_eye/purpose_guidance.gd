extends RefCounted
const Plain = preload("res://earned_eye/plain_words.gd")
## Player-facing guidance only. A need is not a recipe or an authorization.
const NEEDS := {
	"optics":"See the surroundings so the probe can locate and handle specimens.",
	"solar":"A bigger collector catches more sun, so the battery fills faster.",
	"battery":"Store more energy for work when generation is low.",
	"endurance":"Keep enough energy to continue working without shutting down.",
	"arm":"Free the seized second arm, so that every arm job takes a third less time.",
	"propulsion":"Get the wheels turning and drive down into the basin, to rock nobody has seen.",
	"acoustics":"Hear how a rock rings, to find cracks inside it without breaking it."
}

static func need(project: Dictionary) -> String:
	return Plain.tidy(String(NEEDS.get(project.get("id",""),project.get("why","Collect evidence for the next repair."))))

# Unknown blockers remain native explanations, never guessed recipes.
## One press does every quick step a test still needs (engineering_terminal.gd, set_up_experiment).
const SET_UP := "Set up for this test"

static func experiment_step(target: Dictionary, setup: String = "") -> String:
	var question: String=String(target.get("question",target.get("question_id","Experiment")))
	var path: String="Research → %s → %s"%[Plain.lot(String(target.get("lot","Choose specimen"))),question]
	if target.get("state")=="ready":
		return path+" → "+(setup if not setup.is_empty() else "Run selected experiment")
	if target.get("state")=="blocked":
		return path+" → "+(setup if not setup.is_empty() else "Read setup requirement (red)")
	return path+" → Review evidence (not runnable)"

static func describe(advice: Dictionary, project: Dictionary, selected: bool, setup: String = "") -> String:
	var module: String=advice.get("module","")
	var immediate: String=advice.get("text","")
	var lines: Array[String]=[]
	if not project.is_empty():
		lines.append("%s: %s — %s"%["GOAL" if selected else "SUGGESTED GOAL",project["title"],need(project)])
	var target: Dictionary=advice.get("target",{})
	if module=="goal_research" and not target.is_empty():
		if advice.has("alternative_reason"):
			lines.append("BLOCKED: "+String(advice["alternative_reason"]))
			lines.append("OPTIONAL ALTERNATIVE: "+String(advice["alternative_title"])+" (selected goal unchanged)")
		var purpose: String=target.get("purpose","")
		if not purpose.is_empty() and not (not project.is_empty() and purpose==need(project)):
			lines.append("NEED: "+purpose)
		if target.get("state")=="blocked" and not advice.get("one_press",false) and not String(target.get("reason","")).is_empty():
			lines.append(("FIRST: "+Plain.reason(String(target["reason"]))+" The button \"%s\" does it in one press."%SET_UP) if setup==SET_UP else "BLOCKED: "+Plain.reason(String(target["reason"])))
		if target.has("stage") and target.has("total"):
			lines.append("NEXT (%d/%d): %s"%[target["stage"],target["total"],experiment_step(target,setup)])
		else:
			lines.append("NEXT: "+experiment_step(target,setup))
	else:
		var prefix: String="GOAL: "+String(project.get("title",""))+" — "
		if not project.is_empty() and immediate.begins_with(prefix):
			immediate=immediate.trim_prefix(prefix)
		lines.append(immediate if project.is_empty() else "NOW: "+immediate)
		var action: String=advice.get("control","")
		if not action.is_empty():
			lines.append("NEXT: "+action)
	if not String(advice.get("where","")).is_empty():
		lines.append("WHERE: "+String(advice["where"]))
	return "\n".join(lines)

# Interpret only explicit native setup refusals and observed actionable controls.
static func setup_control(target: Dictionary, setup: Dictionary) -> String:
	if target.get("state")!="blocked":
		return ""
	var reason: String=String(target.get("reason","")).to_lower()
	var id: String=target.get("question_id","")
	if "thermal" in reason and "powered" in reason and setup.get("thermal_off",false):
		return "Thermal OFF (turn on)"
	if "optics" in reason and "powered" in reason and setup.get("optics_off",false):
		return "Optics OFF (turn on)"
	if id=="inspect" and "sample visibility" in reason:
		if setup.get("can_stage",false):
			return "Stage specimen for optical inspection"
		if setup.get("can_release",false):
			return "Release"
		if setup.get("can_remove_tool",false):
			return "Remove tool"
	var heavier: bool=id=="higher_load" and reason.contains("higher verified force")
	var seat_required: bool=reason.begins_with("seat ") or reason.contains("working port tool and secured sample")
	seat_required=seat_required or heavier
	var tool_required: bool=reason.contains("deployed port tool") or seat_required
	if heavier and setup.get("can_top",false):
		return "1500 N"
	if heavier and setup.get("can_raise",false):
		return "750 N"
	if tool_required and setup.get("can_unfold",false):
		return "Unfold arm"
	if (seat_required or reason.begins_with("release ")) and setup.get("can_release",false):
		return "Release"
	if reason.contains("secured sample") and setup.get("can_load",false):
		return "250 N"
	if tool_required and setup.get("can_fit_tool",false):
		return "Fit tool"
	if seat_required and setup.get("can_seat",false):
		return "Seat / test contacts"
	return ""

static func alternative_advice(title: String, reason: String, alternative: Dictionary, target: Dictionary) -> Dictionary:
	return {"module":"goal_research","label":"Optional experiment","enabled":true,"text":"","alternative_reason":title+" — "+reason,"alternative_title":alternative["title"],"target":target.duplicate(true)}

# Only live, ready experiments on another project are eligible.
static func eligible_alternative(project: Dictionary, selected_id: String, target: Dictionary) -> bool:
	return not String(project.get("id","")).is_empty() and project["id"]!=selected_id and target.get("state")=="ready" and not String(target.get("lot","")).is_empty() and not String(target.get("question_id","")).is_empty()

## The first weight a native refusal names, such as "Needs 8.0 kg of rock".
static func kilograms(refusal: String) -> float:
	var found:=RegEx.create_from_string("([0-9.]+) kg").search(refusal)
	return float(found.get_string(1)) if found!=null else 0.0

## Heating whose total work the probe cannot know in advance.
const OPEN_ENDED := ["melt","cast_blank","refine"]
## Share of a full battery that open-ended heating should start with.
const HEATING_RESERVE := 0.6

# True when the native reserve cannot carry the target's work and stay above
# the critical level. Advice only: the native gate still decides.
static func needs_charge(target: Dictionary, power: Dictionary) -> bool:
	var reserve: float=power.get("reserve_j",0.0)
	var capacity: float=power.get("capacity_j",0.0)
	if capacity<=0.0 or reserve>=0.9*capacity:
		return false
	if String(target.get("reason","")).begins_with("Insufficient stored energy"):
		return true
	if target.get("question_id","") in OPEN_ENDED:
		return reserve<HEATING_RESERVE*capacity
	return target.has("work_j") and reserve-float(target["work_j"])<=float(power.get("critical_reserve_j",0.0))
