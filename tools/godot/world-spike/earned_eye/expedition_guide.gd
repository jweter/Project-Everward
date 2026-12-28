extends RefCounted
## The NEXT card after the first flight: rock from the open basin for the eye's
## fine stage and its three colour filters, the last of them from beyond the
## rift. It reads only what the player has seen or measured. A rock's strength,
## resistance or glass is never named before a survey or a test has shown it.
const Planner = preload("res://earned_eye/engineering_planner.gd")
const Plan = preload("res://earned_eye/engineering_plan.gd")
const CrashSite = preload("res://earned_eye/crash_site.gd")
const Rift = preload("res://earned_eye/rift.gd")
const Navigation = preload("res://earned_eye/survey_navigation.gd")

## A pale rock may give the fine stage, a filter and the bots' charging lead.
const CRYSTAL_LOAD_KG := 2.5
## One drill pass is more than a filter needs.
const GLASS_LOAD_KG := 0.5
const BENCH_ROUTE := ["inspect","crush","higher_load","electrical","thermal","melt","cast_blank","qualify_lens","measure_filter","cut_filter","install_filter"]
const CRYSTAL_TESTS := ["crush","higher_load","electrical","qualify_lens"]
## Where the wreck lines up before it meets the edge, from the middle of the rift.
const RUN_UP_M := 6.5
const HULL_HALF_WIDTH_M := 1.6

var t: Node

func _init(terminal: Node) -> void:
	t=terminal

func next() -> Dictionary:
	if t.recovery==null or not t.host.sim.has_method("get_hop") or int(t.host.sim.get_flight_readiness().get("hops_flown",0))<1:
		return {}
	var p: Dictionary=t.host.survival_energy()
	if float(p.get("drive_force_n",0.0))<=0.0 or not bool(t.host.sim.get_optical_lens().get("installed",false)):
		return {}
	var goal:=goal_now()
	if goal.is_empty():
		return {}
	var step:=work(goal,p)
	if not step.is_empty() and not step.has("suggested_project"):
		step["suggested_project"]=goal
	return step

func goal_now() -> Dictionary:
	if wants_crystal():
		return {"id":"fine-eye","title":"The sharpest eye","why":"Cut a fine stage from clear crystal, and see the basin in full detail."}
	var missing:=missing_bands()
	if not missing.is_empty():
		return {"id":"colour-eye","title":"See in colour","why":"Mount a red, a green and a blue filter, and see the basin in its real colours."}
	return {}

func work(goal: Dictionary, p: Dictionary) -> Dictionary:
	if bool(t.host.sim.get_hop().get("in_flight",false)):
		return t.look_step("The wreck is in the air.","wait for it to land")
	# Finish what is already on the bench or in the cache before the next trip.
	var bench:=bench_step(goal)
	if not bench.is_empty():
		return bench
	var carried:=aboard()
	var target:=next_rock(carried)
	if carried.is_empty() or not p.get("off_spine",false):
		if not carried.is_empty():
			return store_step(carried)
		var tool:=drill_step(goal)
		if not tool.is_empty() or t.host.sim.get_fitted_drill_bit().is_empty():
			return tool
	if target.is_empty():
		return home_step(carried) if not carried.is_empty() else survey_step(p)
	return trip_step(target,p,carried)

# ----------------------------------------------------------------- what is known
func fab() -> Dictionary:
	return t.recovery.fab_info()

func wants_crystal() -> bool:
	return bool(fab().get("exists",false)) and bool(fab().get("scan_mirror",false)) and not bool(fab().get("fine_scan",false))

func missing_bands() -> Array:
	var have: Array=Array(t.host.sim.get_colour_filters().get("bands",[]))
	return ["blue","green","red"].filter(func(band): return not have.has(band))

func portions(rock: String) -> Array:
	return Planner.portions_of(rock,t.latest_snapshot.get("campaign_research",[]))

func proven(rock: String, what: String) -> bool:
	return bool(fab().get("rock_proven_"+what,{}).get(rock,false))

## False once a test has ruled this rock out for the fine stage.
func may_be_crystal(rock: String) -> bool:
	if Planner.rock_broke(rock,t.latest_snapshot.get("campaign_research",[])):
		return false
	for record in portions(rock):
		if answered(record,"electrical") and not proven(rock,"insulator") or answered(record,"qualify_lens") and not proven(rock,"clear"):
			return false
	return true

## A portion that gave, or can never give, a filter says the rest cannot either.
func may_be_glass(rock: String, look: String) -> bool:
	var missing:=missing_bands()
	if missing.is_empty() or portions(rock).any(func(r): return Plan.filter_dead(r) or answered(r,"install_filter") or r.get("phase_melted",true)==false):
		return false
	# One filter on the wheel is enough to see a tint from afar.
	return missing.size()==3 and look.begins_with("pale") or missing.any(func(band): return look.ends_with("tinted "+band))

func answered(record: Dictionary, question: String) -> bool:
	# A rock that holds at full force never gets a breaking point to record.
	if question in ["crush","higher_load"] and Planner.positive_value(record.get("no_fracture_at_n")) and float(record["no_fracture_at_n"])>=750.0:
		return true
	return record.get("questions",[]).any(func(q): return q["id"]==question and q["state"]=="investigated")

func crystal_proven(rock: String) -> bool:
	return proven(rock,"hard") and proven(rock,"insulator") and proven(rock,"clear")

func crags() -> Array:
	return t.recovery.survey_info().get("found",[])

func look_of(rock: String) -> String:
	for crag in crags():
		if crag["id"]==rock:
			return String(crag["appearance"])
	return ""

func useful(rock: String) -> bool:
	var look:=look_of(rock)
	return wants_crystal() and look.begins_with("pale") and may_be_crystal(rock) or may_be_glass(rock,look)

func load_kg(rock: String) -> float:
	return CRYSTAL_LOAD_KG if wants_crystal() and look_of(rock).begins_with("pale") and may_be_crystal(rock) else GLASS_LOAD_KG

func on_board_kg(rock: String) -> float:
	return float(t.host.sim.get_outcrop(rock).get("bulk_stock_kg",0.0))

func aboard() -> Array:
	return crags().map(func(c): return String(c["id"])).filter(func(id): return on_board_kg(id)>=0.1-1e-9 and useful(id))

func beyond(at: Vector2) -> bool:
	return at.y>=(Rift.NEAR_LIP+Rift.FAR_LIP)*0.5+Rift.bend_x(-at.x)

func here() -> Vector2:
	var at: PackedFloat64Array=t.host.sim.get_position()
	return Vector2(at[0],at[1])

func spot(crag: Dictionary) -> Vector2:
	return Vector2(crag["position"][0],crag["position"][1])

func called(rock: String) -> String:
	return CrashSite.rock_name(rock)

## The next crag to load up at: this side of the rift first, then the nearest.
func next_rock(carried: Array) -> Dictionary:
	var at:=here()
	var far_side:=beyond(at)
	var best: Dictionary={}
	var least:=INF
	for crag in crags():
		var id:=String(crag["id"])
		var wanted:=load_kg(id)
		if not useful(id) or on_board_kg(id)+t.rock_in_cache(id)+1e-6>=wanted or not t.rock_left(id):
			continue
		var across:=beyond(spot(crag))!=far_side
		# What is on board goes home before anyone risks another crossing.
		if across and not carried.is_empty():
			continue
		var cost:=at.distance_to(spot(crag))+(1000.0 if across else 0.0)
		if cost<least:
			least=cost
			best=crag
	return best

# ------------------------------------------------------------------- at the bench
## The next test on a portion of basin rock, or the next portion to test.
func bench_step(goal: Dictionary) -> Dictionary:
	var fresh: Array=[]
	for crag in crags():
		var rock:=String(crag["id"])
		if not useful(rock):
			continue
		for record in portions(rock):
			var question:=next_test(rock,record)
			if question.is_empty():
				continue
			var step: Dictionary=t.research_step(record["lot"],question,goal)
			if not step.is_empty():
				return step
		# Proven crystal waits for the fabricator, not for another test.
		if t.recovery.portion_rocks().has(rock) and (not crystal_proven(rock) or may_be_glass(rock,look_of(rock))):
			fresh.append(rock)
	if fresh.is_empty():
		return {}
	return t.take_portion(goal["title"],fresh,"Take a portion of %s rock and find out what it is good for."%called(fresh[0]))

## Crush and measure first: melting ends both.
func next_test(rock: String, record: Dictionary) -> String:
	var look:=look_of(rock)
	for question in BENCH_ROUTE:
		if answered(record,question):
			continue
		if question in CRYSTAL_TESTS and (not wants_crystal() or not may_be_crystal(rock) or question!="qualify_lens" and record.has("phase_melted")):
			continue
		if question in Plan.FILTER_ROUTE and not may_be_glass(rock,look):
			continue
		return question
	return ""

## Restore the probe's drill when it is missing (including legacy transferred-bit saves).
func drill_step(goal: Dictionary) -> Dictionary:
	if not t.host.sim.get_fitted_drill_bit().is_empty():
		return {}
	var why:="The probe has no fitted drill bit, and rock out in the basin takes one."
	if not String(t.recovery.drill_bit_candidate()["lot"]).is_empty():
		return t.build_step(goal["title"],why+" You have a hard sample to grind another from.","bit_button")
	var records: Array=t.latest_snapshot.get("campaign_research",[])
	var hard: Array=t.recovery.portion_rocks().filter(func(rock): return proven(rock,"hard"))
	for rock in hard:
		for step in Planner.hard_rock_steps(portions(rock),"Check that this portion survives 750 N, so it can become a drill bit."):
			var research: Dictionary=t.research_step(step["lot"],step["question_id"],goal)
			if not research.is_empty():
				return research
	if not hard.is_empty():
		return t.take_portion(goal["title"],hard,why+" Take a portion of rock that is known to be hard, to grind another.")
	# None of it left in the cache: a miner can fetch some.
	var known: Dictionary=fab().get("rock_proven_hard",{})
	for rock in known:
		if known[rock] and t.rock_left(rock):
			var fetched: Dictionary=t.fetch_rock({"title":"%s. %s"%[goal["title"],why.trim_suffix(".")]},rock,0.5)
			if not fetched.is_empty():
				return fetched
	# A transferred-bit legacy save or an empty cache may still have loose rock
	# or a reachable ledge cut. Never send a drill-less probe on a mining trip.
	var recover: Dictionary=t.hard_rock_guidance(true)
	if not recover.is_empty():
		# A completed press can still hold the arm. Release it before sending the player to Acquire.
		return t.at_crash_site(recover) if recover.get("module","") == "goal_recovery" else recover
	return {"text":goal["title"]+". "+why+" "+t.recovery.bit_whereabouts(),"label":"Recovery","module":"Recovery","enabled":true,"control":"Recovery → Outcrop: cut and drill"}

func store_step(carried: Array) -> Dictionary:
	if t.low_for_arm_job():
		return t.charge_for("The rock from the basin goes into the cache.")
	return t.build_step("Unload the rock from %s"%called(carried[0]),"The research station takes its test portions from the cache.","cache_store_button")

# ------------------------------------------------------------------- out in the basin
func survey_step(p: Dictionary) -> Dictionary:
	if String(t.recovery.survey_result).contains("nothing new"):
		return {}
	if t.recovery.surveying:
		return {"text":"The eye is turning a full circle to look for rock.","label":"View eye","module":"look","enabled":true,"control":"View eye (button here)"}
	var why:="The eye can now pick out rock %.0f m away."%float(t.recovery.survey_info().get("range_m",0.0))
	if not p.get("off_spine",false) or not p.get("on_level_ground",true):
		return t.first_steps_down(p,why)
	var refusal:=String(t.recovery.survey_blocker())
	if refusal.begins_with("Too dark"):
		return {"text":why+" It is too dark to survey.","label":"View eye","module":"look","enabled":true,"control":"View eye, press T to speed up time until it is light"}
	return t.look_step(why+" Look round for pale rock: it may be clear crystal.","press B to survey the basin")

func trip_step(crag: Dictionary, p: Dictionary, _carried: Array) -> Dictionary:
	var rock:=String(crag["id"])
	var name_text:=called(rock).capitalize()
	var why:="%s is pale. That can be clear crystal or frozen gas, and only a sample tells."%name_text
	var look:=look_of(rock)
	if look.contains("tinted") and not (wants_crystal() and look.begins_with("pale")):
		why="%s has a %s tint: glass for the next filter."%[name_text,look.get_slice("tinted ",1)]
	return trip_to(crag,p,why,load_kg(rock))

## Fetch this much of one basin rock, wherever the probe stands now.
func trip_to(crag: Dictionary, p: Dictionary, why: String, kg: float) -> Dictionary:
	var rock:=String(crag["id"])
	why+=" Bring %.1f kg home."%kg
	var across:=beyond(spot(crag))!=beyond(here())
	if across and not enough_gas():
		return cross_rift(p,why)
	if not p.get("off_spine",false) or not p.get("on_level_ground",true):
		return t.first_steps_down(p,why)
	if across:
		return cross_rift(p,why)
	if t.recovery.floor_rock()["id"]==rock and t.recovery.floor_in_reach():
		if t.low_for_arm_job():
			return t.charge_for(why)
		return on_floor(t.build_step(why.trim_suffix("."),"%.1f kg still to drill."%maxf(0.5,kg-on_board_kg(rock)-t.rock_in_cache(rock)),"drill_button"))
	return drive_to(t.arm_stop(spot(crag)),p,why).merged({"jose":rock})

func home_step(carried: Array) -> Dictionary:
	var names: Array=carried.map(func(rock): return called(rock))
	var step: Dictionary=t.build_step("You have rock from %s on board"%" and ".join(names),"Take it home to test it.","cache_store_button")
	return step

## Drive there in a straight line, or round whatever stands in the way.
func drive_to(goal: Vector2, p: Dictionary, why: String) -> Dictionary:
	if t.low_for_drive(here().distance_to(goal)):
		return t.charge_for(why)
	var by:=way_round(goal)
	if by!=goal:
		return t.look_step(why+" Something stands in the straight line, so go round it.",t.steer_to(by,p),by)
	return t.look_step(why,t.steer_to(goal,p),goal)

func way_round(goal: Vector2) -> Vector2:
	var from:=here()
	var nearest:=INF
	var by:=goal
	for block in obstacles():
		var at: Vector2=block["at"]
		var keep: float=block["radius"]+HULL_HALF_WIDTH_M
		var on:=Geometry2D.get_closest_point_to_segment(at,from,goal)
		var along:=from.distance_to(on)
		if on.distance_to(at)>=keep or along<0.5 or along>=nearest or on.distance_to(goal)<0.1:
			continue
		nearest=along
		var side: Vector2=(on-at).normalized() if on.distance_to(at)>0.05 else (goal-from).orthogonal().normalized()
		by=at+side*(keep+0.8)
	return by

func obstacles() -> Array:
	var out: Array=[]
	for rock in CrashSite.floor_rocks():
		if not t.host.sim.get_outcrop(rock["id"]).is_empty():
			out.append({"at":Vector2(rock["native"][0],rock["native"][1]),"radius":float(rock["radius"])})
	for hulk in t.recovery.salvage_info().get("hulks",[]):
		out.append({"at":Vector2(hulk["center"][0],hulk["center"][1]),"radius":0.6})
	var kiln: Dictionary=t.recovery.furnace_info()
	if kiln.get("built",false):
		out.append({"at":Vector2(kiln["hearth"][0],kiln["hearth"][1]),"radius":0.6})
		out.append({"at":Vector2(kiln["dish"][0],kiln["dish"][1]),"radius":1.0})
	return out

# ------------------------------------------------------------------- the rift
func enough_gas() -> bool:
	return beyond(here()) or float(t.host.sim.get_flight_readiness()["propellant_kg"])+1e-6>=2.0*float(t.host.sim.get_hop_plan(CROSSING_M).get("gas_kg",0.0))

## Over the rift with gas for the way back, or back with what the trip brought.
func cross_rift(p: Dictionary, why: String) -> Dictionary:
	var out:=beyond(here())
	var f: Dictionary=t.host.sim.get_flight_readiness()
	var hop_kg:=float(t.host.sim.get_hop_plan(CROSSING_M).get("gas_kg",0.0))
	var tank:=float(f["propellant_kg"])
	if not out:
		why+=" It stands beyond the rift, which only a hop gets across."
		if not enough_gas():
			# Less wreck to lift is worth more than another day of baking rock.
			var lighter: Dictionary=t.cut_wreck(goal_now(),f,"A hop over the rift and back takes %.1f kg of gas. Every part cut off the dead wreck makes it cheaper."%(2.0*hop_kg))
			if not lighter.is_empty():
				return lighter
			return t.gas_step(f,p,2.0*hop_kg,"The hop there and the hop back take %.1f kg of gas together, and the tank holds %.1f kg."%[2.0*hop_kg,tank])
	else:
		why+=" The way home is over the rift."
		if tank+1e-6<hop_kg:
			return stranded_step(p,why+" The hop back takes %.1f kg of gas and the tank holds %.1f kg."%[hop_kg,tank])
	var facing:=-90.0 if out else 90.0
	var at:=here()
	var middle:=(Rift.NEAR_LIP+Rift.FAR_LIP)*0.5+Rift.bend_x(-at.x)
	var from_middle:=absf(at.y-middle)
	if at.x<-9.0 or at.x>22.0 or from_middle>RUN_UP_M+2.0:
		var x:=clampf(at.x,-8.0,20.0)
		var line:=(Rift.NEAR_LIP+Rift.FAR_LIP)*0.5+Rift.bend_x(-x)
		return drive_to(Vector2(x,line+(RUN_UP_M if out else -RUN_UP_M)),p,why)
	var edge:=at+Vector2(0.0,-3.0 if out else 3.0)
	var turn:=wrapf(facing-float(p.get("heading_degrees",0.0)),-180.0,180.0)
	if absf(turn)>4.0:
		return t.look_step(why+" Face the edge squarely.","hold %s to turn %s %.0f°"%["D" if turn>0.0 else "A","right" if turn>0.0 else "left",absf(turn)],edge)
	if t.low_for_arm_job():
		return t.charge_for(why)
	if t.recovery.rift_ready() or t.recovery.rift_hop()>0.0 and String(t.host.sim.get_hop_blocker(1,t.recovery.rift_hop()))=="Stow both arms":
		return t.look_step(why+" You are at the edge.","press Space to hop the rift")
	return t.look_step(why,"hold W to drive 3 m to the edge",edge)

## The furnace is on the other side, so the gas for the way back has to come
## out of rock over here, baked in the probe's own fixture.
func stranded_step(p: Dictionary, why: String) -> Dictionary:
	var best: Dictionary={}
	var least:=INF
	for crag in crags():
		var b: Dictionary=t.host.sim.get_bulk_degas(crag["id"])
		var known:=bool(b.get("measured",false))
		if not beyond(spot(crag)) or known and float(b.get("gas_fraction",0.0))<0.02 or not t.rock_left(crag["id"]):
			continue
		# Pale rock may hold frozen gas; tinted rock is glass.
		var cost:=here().distance_to(spot(crag))+(0.0 if known else 100.0)+(1000.0 if String(crag["appearance"]).contains("tinted") else 0.0)
		if cost<least:
			least=cost
			best=crag
	if best.is_empty():
		return {} if String(t.recovery.survey_result).contains("nothing new") else t.look_step(why+" Look round for rock that may hold gas.","press B to survey the basin")
	var rock:=String(best["id"])
	why+=" %s may hold the gas."%called(rock).capitalize()
	if t.recovery.floor_rock()["id"]!=rock or not t.recovery.floor_in_reach():
		return drive_to(t.arm_stop(spot(best)),p,why)
	if t.low_for_arm_job():
		return t.charge_for(why)
	var b: Dictionary=t.host.sim.get_bulk_degas(rock)
	if bool(b.get("baking",false)):
		return {"text":why+" The first batch is baking, to measure it.","label":"View eye","module":"look","enabled":true,"control":"View eye, wait for the bake to finish (%.0f%% done)"%(100.0*float(b.get("progress",0.0)))}
	if float(b.get("rock_in_storage_kg",0.0))+1e-9<float(b.get("batch_kg",0.25)):
		return on_floor(t.build_step(why.trim_suffix("."),"Drill some to bake.","drill_button"))
	if not bool(b.get("measured",false)):
		if String(b.get("blocker","")).begins_with("Charge to "):
			return t.charge_for(why)
		return on_floor(t.build_step(why.trim_suffix("."),"Bake one batch to measure it.","bake_button"))
	return on_floor(t.build_step(why.trim_suffix("."),"The probe can drill, bake and recharge by itself until there is enough.","run_long_button"))

func on_floor(step: Dictionary) -> Dictionary:
	step["on_floor"]=true
	return step

## The longest guided hop: enough for the crossing wherever the edge is met.
const CROSSING_M := 4.9
