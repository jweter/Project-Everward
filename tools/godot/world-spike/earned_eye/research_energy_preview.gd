extends RefCounted
## Read-only projection of native reserve and known work. Never an admission
## gate, an energy transaction, or a prediction of unobserved material behavior.

static func base_text(power: Dictionary) -> String:
	var reserve: float=power["reserve_j"]
	var capacity: float=power["capacity_j"]
	var text := "Reserve %.2f / %.2f kJ · Solar %.1f / draw %.1f W · net %+.1f W" % [reserve/1000.0,capacity/1000.0,power["generation_w"],power["load_w"],power["net_w"]]
	if power.has("critical_reserve_j"):
		text+="\nCritical at %.2f kJ." % (float(power["critical_reserve_j"])/1000.0)
		if power.get("critical",false):
			text+=" Recharge or reduce load."
	if power.has("seconds_at_current_load"):
		text+=" ~%.1f min to empty at current light/load." % (float(power["seconds_at_current_load"])/60.0)
	return text

static func describe(power: Dictionary, question: Dictionary, process_active: bool) -> String:
	var text:=base_text(power)
	var state: String=question.get("state","")
	if process_active:
		return text+"\nProcess active; see Observe for live work. No new work forecast."
	if state not in ["ready","blocked"]:
		return text
	var reserve: float=power["reserve_j"]
	if question.has("work_j"):
		var cost: float=question["work_j"]
		if not is_finite(cost) or cost<0.0:
			return text+"\nWork estimate unavailable."
		text+="\nWork %.0f J · " % cost
		if reserve<cost:
			return text+("short %.1f J. Recharge first." % (cost-reserve))
		var after:=reserve-cost
		text+="%.2f kJ after work alone." % (after/1000.0)
		if power.has("critical_reserve_j") and after<=float(power["critical_reserve_j"]):
			text+=" Would reach critical reserve; recharge first."
		return text+" Excludes ongoing load/solar. Native readiness still applies."
	if question.get("id","") in ["melt","cast_blank","refine"]:
		return text+"\nTotal heating work unknown; ongoing load is additional. Recharge before long processing."
	return text+"\nWork estimate unavailable; check native readiness."
