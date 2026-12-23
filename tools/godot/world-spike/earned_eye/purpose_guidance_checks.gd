extends RefCounted
const Guide=preload("res://earned_eye/purpose_guidance.gd")

static func verify() -> Array[Dictionary]:
	var results: Array[Dictionary]=[]
	var solar: Dictionary={"id":"solar","title":"Solar collector extension"}
	var target: Dictionary={"lot":"lot-02","question_id":"qualify_pv","question":"Measure light response","state":"ready","purpose":"Measure whether the conductor responds to light.","stage":9,"total":12}
	var advice: Dictionary={"module":"goal_research","target":target}
	var before: Dictionary=advice.duplicate(true)
	var ready:=Guide.describe(advice,solar,true)
	results.append({"name":"selected need, scientific purpose, numbered route and real button","ok":ready.contains("GOAL: Solar collector extension") and ready.contains("Generate more power") and ready.contains("Measure whether the conductor responds") and ready.contains("NEXT (9/12): Research → lot-02 → Measure light response → Run selected experiment")})
	var suggested:=Guide.describe(advice,solar,false)
	results.append({"name":"recommendation is explicitly not player selection","ok":suggested.begins_with("SUGGESTED GOAL:") and not suggested.begins_with("GOAL:")})
	results.append({"name":"formatting does not mutate advice","ok":advice==before})
	target["state"]="blocked"
	var blocked:=Guide.describe(advice,solar,true,"Seat / test contacts")
	results.append({"name":"blocked experiment points to setup not run","ok":blocked.contains("Seat / test contacts") and not blocked.contains("Run selected experiment")})
	var unknown:=Guide.describe(advice,solar,true)
	results.append({"name":"unknown blocker fails closed instead of making up instructions","ok":unknown.contains("Read setup requirement (red)") and not unknown.contains("Run selected experiment")})
	target["state"]="investigated"
	results.append({"name":"completed experiment is not advertised as runnable","ok":Guide.describe(advice,solar,true).contains("not runnable")})
	var stop: Dictionary={"module":"Recovery","text":"Circuits isolated. Build up reserve.","control":"Recovery → Recharge toward selected reserve"}
	var interrupted:=Guide.describe(stop,solar,true)
	results.append({"name":"survival interruption preserves the long-term goal but makes immediate action clear","ok":interrupted.contains("GOAL: Solar collector") and interrupted.contains("NOW: Circuits isolated") and interrupted.contains("NEXT: Recovery → Recharge")})
	var retry: Dictionary={"module":"goal_recovery","text":"GOAL: Solar collector extension — Recover another physical specimen.","control":"Recovery → Local specimen 02 → Acquire local specimen"}
	var acquisition:=Guide.describe(retry,solar,true)
	results.append({"name":"acquisition names a source and a real control without claiming material suitability","ok":acquisition.contains("NOW: Recover another physical specimen.") and acquisition.contains("NEXT: Recovery → Local specimen 02 → Acquire local specimen") and acquisition.count("GOAL:")==1})
	results.append({"name":"optical head recovery only promises perception","ok":Guide.need({"id":"optics"}).contains("locate and handle specimens") and not Guide.need({"id":"optics"}).contains("fabricate")})
	var gate: Dictionary={"state":"blocked","question_id":"qualify_pv","reason":"Seat precursor in zero-load fixture"}
	results.append({"name":"native collector blocker identifies tool attachment then fixture seating","ok":Guide.setup_control(gate,{"can_fit_tool":true})=="Fit tool" and Guide.setup_control(gate,{"can_seat":true})=="Seat / test contacts"})
	results.append({"name":"native conflicting fixture blocker routes release first","ok":Guide.setup_control(gate,{"can_fit_tool":true,"can_release":true})=="Release"})
	gate["reason"]="Shortfall: 0.400 g"
	results.append({"name":"material shortfall never becomes an irrelevant fixture command","ok":Guide.setup_control(gate,{"can_seat":true,"can_fit_tool":true})=="" and Guide.describe({"module":"goal_research","target":gate},solar,true).contains("BLOCKED: Shortfall: 0.400 g")})
	gate["reason"]="Powered computation and thermal circuits required"
	results.append({"name":"explicit thermal refusal offers the real off toggle only when it is off","ok":Guide.setup_control(gate,{"thermal_off":true})=="Thermal OFF (turn on)" and Guide.setup_control(gate,{})==""})
	var alternate:=Guide.alternative_advice("Solar collector extension","No runnable experiment.",{"title":"Ground mobility"},{"lot":"lot-03","question":"Measure resistance","state":"ready"})
	var alternate_text:=Guide.describe(alternate,solar,true)
	results.append({"name":"alternative retains selected goal and identifies optional exact experiment","ok":alternate_text.contains("GOAL: Solar collector extension") and alternate_text.contains("BLOCKED: Solar collector extension") and alternate_text.contains("OPTIONAL ALTERNATIVE: Ground mobility") and alternate_text.contains("NEXT: Research → lot-03 → Measure resistance → Run selected experiment")})
	var exhausted:=Guide.alternative_advice("Solar collector extension","No uncollected sources detected.",{"title":"Ground mobility"},{"lot":"lot-03","question":"Measure resistance","state":"ready"})
	var exhausted_text:=Guide.describe(exhausted,solar,true)
	results.append({"name":"exhausted sources retain goal and offer an existing specimen experiment","ok":exhausted_text.contains("No uncollected sources detected") and exhausted_text.contains("selected goal unchanged") and exhausted_text.contains("NEXT: Research → lot-03")})
	var candidate: Dictionary={"id":"propulsion","title":"Ground mobility"}
	var live: Dictionary={"lot":"lot-03","question_id":"conductivity","state":"ready"}
	results.append({"name":"alternative eligibility accepts only another ready identified experiment","ok":Guide.eligible_alternative(candidate,"solar",live) and not Guide.eligible_alternative(candidate,"propulsion",live)})
	for unavailable in ["blocked","investigated","running",""]:
		var unavailable_target:=live.duplicate()
		unavailable_target["state"]=unavailable
		results.append({"name":"alternative rejects unavailable state "+unavailable,"ok":not Guide.eligible_alternative(candidate,"solar",unavailable_target)})
	results.append({"name":"alternative rejects missing native specimen or question identity","ok":not Guide.eligible_alternative(candidate,"solar",{"state":"ready","question_id":"conductivity"}) and not Guide.eligible_alternative(candidate,"solar",{"state":"ready","lot":"lot-03"})})
	return results
