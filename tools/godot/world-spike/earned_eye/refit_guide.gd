extends RefCounted
## The NEXT card once the eye is finished: the wreck's own metal, cut up on the
## basin floor, melted in the sun furnace and cast into the three parts of
## docs/SALVAGE_MK1.md, and after them the launch (docs/DEPARTURE_MK1.md): ice,
## a sled, mirrors, a second nozzle, a tank, the gas and the light to fly by.
## The hearth holds rock or metal, never both, so the tender is called home for
## the melts and sent out again after the last one.
const CrashSite = preload("res://earned_eye/crash_site.gd")
const SalvageSteps = preload("res://earned_eye/salvage_steps.gd")
const FamilyDesk = preload("res://earned_eye/family_desk.gd")
const PARTS := ["road-wheels","gas-bottle","fan-array"]
const LAUNCH_PARTS := ["mirror-row-1","mirror-row-2","mirror-row-3","mirror-row-4","tender-sled","mirror-row-5","launch-nozzle","launch-tank"]
const STAY := {"id":"departure","title":"A home in orbit","why":"Make yourself whole, and make machines that work for you."}
const LEAVE := {"id":"departure","title":"Leave this world","why":"Fly to orbit under your own power."}
const ColonyWords := preload("res://earned_eye/lost_colony_words.gd")
const NEW_WORLD := {"id":"new-worlds","title":"Worlds nobody has seen","why":"Find them in the sky, go there, and learn what they are."}
const STARS := {"id":"other-stars","title":"Another sun","why":"Find a world in the light of a star, make a sail, and go."}
const WORLD := {"id":"living-world","title":"A world with life","why":"Watch it for a year, and take nothing."}
## Enough for the flight, and for the eye all the way up.
const LAUNCH_RESERVE := 0.5
const WHY := {
	"tender-sled":"The tender hauls three times as much ice on a sled, and you cut wreckage twice as fast.",
	"mirror-row-1":"More mirrors, more sunlight on the hearth: ice bakes and metal melts sooner.",
	"mirror-row-2":"Every row makes the next one quicker.",
	"mirror-row-3":"Every row makes the next one quicker.",
	"mirror-row-4":"Every row makes the next one quicker.",
	"mirror-row-5":"One last row, and the furnace can bake the gas for a launch in a few days.",
	"launch-nozzle":"One nozzle cannot lift you and the gas. Cast a second one to match it.",
	"launch-tank":"The gas for a launch needs a tank the size of the one you lost.",
	"road-wheels":"Cast wheels from the wreck's metal, and drive half as fast again.",
	"gas-bottle":"Cast a bigger bottle for the furnace, and one visit pays for a trip over the rift.",
	"fan-array":"Cast ribs for the great solar fan, and open it over the hull again."}

var t: Node

func _init(terminal: Node) -> void:
	t=terminal

## The player pressed "Lead me through these steps".
var asked := false

## The wheels lead as soon as the player starts on them: asked for, or with metal in hand.
func wheels_first() -> bool:
	if t.recovery==null or t.host.at_living_world():
		return false
	var metal: Dictionary=t.recovery.salvage_info()
	if metal.is_empty() or bool(t.recovery.cast_info("road-wheels").get("cast",true)):
		return false
	# Before the ice is found, metal in hand was cut for the wheels. After that it is for the launch.
	return asked or (t.workshop_first or not t.recovery.seam_found()) and float(metal["scrap_kg"])+float(metal["metal_kg"])+float(metal.get("melt",{}).get("kg",0.0))>1e-6

func wheels() -> Dictionary:
	if not wheels_first():
		return {}
	var goal: Dictionary={"id":"road-wheels","title":"Road wheels","why":WHY["road-wheels"]}
	var step: Dictionary
	if t.recovery.can_melt():
		return next()
	if t.recovery.nearest_hulk().is_empty():
		step=counted(t.cut_wreck(goal,t.host.sim.get_flight_readiness(),"The dead wreck is good metal."))
	else:
		step=counted(t.gas_step(t.host.sim.get_flight_readiness(),t.host.survival_energy(),0.0,"The wreck's metal melts in a sun furnace."))
	if not step.is_empty():
		step["suggested_project"]=goal
	return step

func counted(step: Dictionary) -> Dictionary:
	var lead:=SalvageSteps.lead(t.recovery)
	if not step.is_empty() and not lead.is_empty() and step.has("text"):
		step["text"]=lead+" "+String(step["text"])
	return step

func next() -> Dictionary:
	if t.host.at_living_world():
		var away: Node=t.host.away_view()
		var there: Array=away.guide.next()
		return t.look_step(there[0],there[1]).merged({"suggested_project":NEW_WORLD if away==t.host.new_view else STARS if away==t.host.star_view else WORLD})
	if t.recovery==null or not t.recovery.can_melt():
		return {}
	var part:=part_now()
	if part.is_empty():
		var away:=leave(t.host.survival_energy())
		if not away.is_empty() and not away.has("suggested_project"):
			away["suggested_project"]=STAY if t.recovery.departure_info().get("in_orbit",false) else LEAVE
		return away if not away.is_empty() else open_basin()
	var goal: Dictionary={"id":part["id"],"title":part["name"],"why":WHY[part["id"]]}
	var step:=counted(work(goal,part,t.host.survival_energy()))
	if not step.is_empty() and not step.has("suggested_project"):
		step["suggested_project"]=goal
	return step

## Nothing left to rebuild from this wreck: say so, and leave the choice to the player.
func open_basin() -> Dictionary:
	var goal: Dictionary={"id":"open-basin","title":"The basin is yours","why":"The great parts of the wreck are back."}
	# The fan has nothing to open for at night.
	if t.host.time_lapse.too_dark():
		return daylight("The fan array is up and waits for the sun.").merged({"suggested_project":goal})
	var info: Dictionary=t.recovery.survey_info()
	var unseen:=CrashSite.CRAGS.size()-Array(info.get("found",[])).filter(func(rock): return CrashSite.CRAGS.any(func(crag): return crag["id"]==rock["id"])).size()
	var step: Dictionary=t.look_step("You woke blind in a wreck. Now it sees in full colour, drives, flies and unfolds its own sun fan. "+("%d crags out here have never been seen."%unseen if unseen>0 else "You have found every crag in reach.")+" Engineering lists every experiment that is still open.","drive where you like"+(", then press B to survey for rock" if unseen>0 else ""))
	step["suggested_project"]=goal
	return step

func daylight(why: String) -> Dictionary:
	var wait: Dictionary=t.look_step(why,"press T to speed up time until it is light")
	wait["for_light"]=true
	return wait

func missing() -> Array:
	# Wheels, bottle and fan are extras: they lead only when the player wants them.
	var refit:=uncast(PARTS if asked or t.workshop_first else ["road-wheels"] if wheels_first() else [])
	return refit if not refit.is_empty() or not t.recovery.seam_found() else uncast(LAUNCH_PARTS)

## The first hop still waits for gas, so the hearth belongs to rock.
func gas_first() -> bool:
	if t.workshop_first or wheels_first():
		return false
	var f: Dictionary=t.host.sim.get_flight_readiness()
	return bool(f.get("thruster_installed",false)) and int(f.get("hops_flown",0))==0 and float(f["propellant_kg"])+1e-6<float(f["reference_hop_kg"])

func uncast(parts: Array) -> Array:
	return parts.map(func(id): return t.recovery.cast_info(id)).filter(func(part): return not part.is_empty() and not part["cast"] and not String(part["blocker"]).begins_with("Build the furnace tender"))

func part_now() -> Dictionary:
	var left:=missing()
	return {} if left.is_empty() else left[0]

## What the list under Salvage is about: the next part, or an extra nobody asked for yet.
func part_offered() -> Dictionary:
	var part:=part_now()
	var extras:=uncast(PARTS)
	return part if not part.is_empty() or extras.is_empty() else extras[0]

## The wheels alone first, so they come soon; then one load for everything else.
## The launch parts come one by one too: each row of mirrors speeds up the next,
## and the sled waits for two rows, because it takes long to melt with one dish.
func metal_wanted() -> float:
	var left:=missing()
	return float(left[0]["metal_kg"]) if left[0]["id"]=="road-wheels" or left[0]["id"] in LAUNCH_PARTS else all_wanted()

func all_wanted() -> float:
	var left:=missing()
	if t.workshop_first and not left.is_empty() and left[0]["id"] in LAUNCH_PARTS:
		left=left.slice(0,2)
	return left.reduce(func(sum,part): return sum+float(part["metal_kg"]),0.0)

## Metal still to cut before the next part can be cast, or for the parts after it.
func metal_short() -> float:
	var metal: Dictionary=t.recovery.salvage_info()
	if metal.is_empty() or missing().is_empty():
		return 0.0
	var have:=float(metal["metal_kg"])+float(metal.get("melt",{}).get("kg",0.0))+float(metal["scrap_kg"])
	if not t.workshop_first and missing()[0]["id"] in LAUNCH_PARTS:
		return maxf(0.0,all_wanted()-have)   # one press cuts all the launch needs
	var now:=metal_wanted()-have
	return now if now>1e-6 else maxf(0.0,all_wanted()-have)

## On the way to a launch: what is poured and what is in the hearth will do for every part.
func metal_covered() -> bool:
	if t.workshop_first or not asked and not t.recovery.seam_found():
		return false
	var metal: Dictionary=t.recovery.salvage_info()
	return float(metal.get("metal_kg",0.0))+float(metal.get("melt",{}).get("kg",0.0))+1e-6>=all_wanted()

func work(goal: Dictionary, part: Dictionary, p: Dictionary) -> Dictionary:
	if bool(t.host.sim.get_hop().get("in_flight",false)):
		return t.look_step("The wreck is in the air.","wait for it to land")
	var metal: Dictionary=t.recovery.salvage_info()
	var melt: Dictionary=metal.get("melt",{})
	var have:=float(metal["metal_kg"])+float(melt.get("kg",0.0))
	var short:=metal_wanted()-have-float(metal["scrap_kg"])
	if short>1e-6:
		return cut_step(goal,p,metal,short,"")
	# A melt takes minutes even at full speed: time to fetch the next load.
	var later:=all_wanted()-have-float(metal["scrap_kg"])
	if later>1e-6 and not melt.is_empty() and not melt["done"]:
		return cut_step(goal,p,metal,later,"The sun is melting the scrap. Fetch more meanwhile, for the parts after this one.")
	return hearth_step(part,p,metal,melt)

# ------------------------------------------------------------------- the wreckage
func cut_step(goal: Dictionary, p: Dictionary, metal: Dictionary, short: float, reason: String) -> Dictionary:
	var why:=("%s %.0f kg of metal still to cut from the wreckage on the basin floor."%[reason,ceilf(short)]).strip_edges()
	var hulk: Dictionary=t.recovery.nearest_hulk()
	if hulk.is_empty():
		return t.cut_wreck(goal,t.host.sim.get_flight_readiness(),"The dead wreck is good metal.")
	var untouched: bool=float(metal["metal_kg"])+float(metal["scrap_kg"])<=0.0 and metal.get("melt",{}).is_empty()
	if not p.get("off_spine",false):
		if untouched and t.host.time_lapse.too_dark():
			return daylight("Your eye sees in full colour now, but the basin is dark. Wait for daylight to see it.")
		if untouched:
			why="Look around: this is the basin in full colour. "+why
	if t.expedition.beyond(t.expedition.here()):
		return t.expedition.cross_rift(p,why)
	if not p.get("off_spine",false) or not p.get("on_level_ground",true):
		return t.first_steps_down(p,why)
	var near: Dictionary=t.recovery.hulk_in_reach()
	if near.is_empty():
		return t.expedition.drive_to(t.arm_stop(Vector2(hulk["center"][0],hulk["center"][1])),p,why)
	if t.low_for_arm_job():
		return t.charge_for(why)
	if not t.host.sim.get_campaign_crusher_lot().is_empty():
		return release(why)
	return t.expedition.on_floor(t.build_step(why.trim_suffix("."),"The arm cuts %.0f kg at a time."%float(metal["pass_kg"]),"salvage_button"))

func release(why: String) -> Dictionary:
	return {"text":why+" Take the sample out of the fixture first.","label":"Release sample","module":"release_fixture","enabled":true,"control":"Research → Release"}

# --------------------------------------------------------------------- the hearth
func hearth_step(part: Dictionary, p: Dictionary, metal: Dictionary, melt: Dictionary) -> Dictionary:
	var info: Dictionary=t.recovery.furnace_info()
	var bot: Dictionary=t.recovery.tender_info()
	var load: Dictionary=info.get("load",{})
	var poured:=float(metal["metal_kg"])+1e-6>=float(part["metal_kg"])
	var to_melt:=float(metal["scrap_kg"])+1e-6>=float(metal["min_melt_kg"])
	var why:="The scrap is ready to melt."
	if poured:
		why="There is enough metal to cast it."
	elif melt.get("done",false):
		why="The metal has melted."
	if t.expedition.beyond(t.expedition.here()):
		return t.expedition.cross_rift(p,why)
	if not p.get("off_spine",false) or not p.get("on_level_ground",true):
		return t.first_steps_down(p,why)
	if poured:
		# The last melt is out, so the hearth can go back to making gas.
		if missing().size()==1 and part["id"] in PARTS and melt.is_empty() and not to_melt and bot.get("built",false) and not bot["working"] and not t.recovery.tender_button.disabled:
			return t.expedition.on_floor(t.build_step("The hearth is free again","Send the tender back to work before you cast the last part.","tender_button"))
	elif melt.is_empty():
		if bot.get("working",false):
			return t.expedition.on_floor(t.build_step("The furnace has to take the scrap now","Call the tender home, or it fills the hearth with rock again.","tender_button"))
		if not load.is_empty() and not load["done"]:
			return wait_step(p,"The hearth still has rock in it: %.0f%% baked. The scrap goes in after that."%floorf(100.0*float(load["baked"])),"the bake is done")
	elif not melt["done"]:
		return wait_step(p,"The sun is melting %.0f kg of scrap: %.0f%% done. It goes on while you explore."%[float(melt["kg"]),floorf(100.0*float(melt["melted"]))],"it has melted")
	if not t.recovery.furnace_in_reach(info):
		return t.expedition.drive_to(t.furnace_stop(info),p,why)
	return t.furnace_visit(info,p,why)

# --------------------------------------------------------------------- the launch
## From the first look for ice to the launch itself. Empty when there is no way
## to a launch from here.
func leave(p: Dictionary) -> Dictionary:
	var away: Dictionary=t.recovery.departure_info()
	if away.is_empty() or not away["valid"]:
		return {}
	if away.get("in_orbit",false):
		var up=t.host.free_flight
		if up.docked():
			return joined(up)
		if up.docking() or up.latched():
			return t.look_step("The flight computer joins you to your stern.","watch")
		if up.can_dock():
			return t.look_step("You found the rest of the probe, and its lugs still fit yours.","press G to join it")
		if up.towing():
			return t.look_step("The hauler that was left in your stern came for you, and pushes you home.","watch")
		if up.adrift():
			return t.look_step("The tank is empty, and nothing is lost: a small hauler still sits in your stern, and it can come for you.","press H to call it")
		if t.host.flying_free.get("stern_found",false):
			return t.look_step("You found the rest of the probe. Come to rest within 12 m of the torn end to join it.",up.advice())
		if t.host.flying_free.is_empty():
			return t.look_step("You are in orbit.","watch")
		return t.look_step("You are in orbit and the controls are yours. The rest of the probe drifts %.0f m away: come up beside the torn end and stop there."%t.host.free_flight.to_break().length(),t.host.free_flight.advice())
	if away["flying"]:
		return t.look_step("You are on your way up.","watch")
	if t.host.time_lapse.too_dark() and not t.recovery.seam_found():
		return daylight("It is too dark to look for ice.")
	var need:=float(away["load_kg"])
	if not t.recovery.seam_found():
		return find_ice(p,need)
	var on_board:=float(away["gas_on_board_kg"])
	var why:="A launch takes %.0f kg of gas."%ceilf(need)
	if on_board+1e-6<need:
		return launch_gas(p,why,need,on_board,float(away["gas_at_furnace_kg"]))
	return lift_off(p,need)

## Joined to the stern: the hauler, the weld, and gas for whatever comes next (docs/HAULER_MK1.md).
func joined(up: Node) -> Dictionary:
	var h: Dictionary=up.hauling
	if h.is_empty():
		return t.look_step("You are whole again.","watch")
	if up.welding():
		return t.look_step("Hull plates go over the break, one after the other.","watch, or press T to let time pass")
	if up.whole() and (up.away() or up.plotted()):
		return on_voyage(up,h)
	if up.whole() and up.can_build() and not up.building["builder"]:
		return t.look_step("There is iron enough for the first machine you have ever made up here: a builder. It will weld a dock onto the rock, piece by piece.","press G to make it")
	if up.whole() and up.can_build():
		return t.look_step("The dock stands at %d of %d pieces, and there is iron for the next one."%[int(up.building["pieces"]),int(up.building["pieces_all"])],"press G to go on building")
	if up.builder_starved():
		return t.look_step("The builder is out of iron. The dock stands at %d of %d pieces."%[int(up.building["pieces"]),int(up.building["pieces_all"])],"press H to send the hauler for more")
	if up.building.get("working",false):
		return t.look_step((up.hauler_line(h)+". " if h["ordered"] else "")+up.builder_line(up.building)+".","press T to let time pass" if h["ordered"] else "press H to keep iron coming")
	if h["ordered"] and up.building.get("done",false) and not h["keep_going"]:
		return t.look_step("The dock is finished, and the hauler comes home and stays.","press T to let time pass")
	if h["ordered"] and up.building.get("done",false):
		return t.look_step("The dock mines independently. Open Fleet to direct diggers and surveys, or recall the hauler to continue.","press H to call the hauler home")
	if h["ordered"]:
		return t.look_step(up.hauler_line(h)+".","press T to let time pass")
	if h["welded"]:
		return at_large(up,h)
	if up.can_weld():
		return t.look_step("The plates are in the bay, enough to close the break for good.","press G to weld it")
	if String(h["blocker"]).is_empty():
		return t.look_step("Only latches hold your two halves together. The hauler in your stern can fetch %.0f kg of hull plates from the basin to weld them."%float(h["weld_plate_kg"]),"press H to send it")
	return t.look_step("Only latches hold your two halves together. The hauler could fetch plates to weld them, but: "+String(h["blocker"]).left(1).to_lower()+String(h["blocker"]).substr(1)+".","open Fleet to check the hauler")

## One hull again: fly to the rock, then mine it (docs/WHOLE_FLIGHT_MK1.md).
func at_large(up: Node, h: Dictionary) -> Dictionary:
	if up.towing():
		return t.look_step("Your hauler pushes you to the rock. It brings a hold full of it along: the ice in it is gas to go on with.","watch")
	if up.adrift():
		return t.look_step("There is too little gas left to fly or to dig with, and nothing is lost: your hauler can push you to the rock and start you off.","press H to call it")
	if up.works.get("engine",false):
		if up.burn_waits() and not up.held_still():
			return t.look_step("Your main engine is mended. It has been cold since before you woke.",up.try_engine())
		return for_child(up,h)
	if up.works.get("surveying",false) and not up.works.get("all_seen",false):
		return t.look_step(up.DockWorks.doing(up.works)+".","press T to let time pass")
	if not up.arrived():
		if float(up.info["gas_kg"])<up.ROCK_TRIP_KG and String(h["gas_blocker"]).is_empty() and up.gap()>400.0:
			return t.look_step("All of you can fly now, but %.0f kg of gas is little for the way to the rock and back."%float(up.info["gas_kg"]),"press H to send the hauler for gas")
		return t.look_step("One hull again. A rock with ice and iron in it goes round with you, %.0f m away."%maxf(up.gap(),0.0),up.advice())
	if String(h["rock_blocker"]).is_empty():
		if up.building.get("done",false):
			return at_works(up)
		if float(h["iron_kg"])>0.0:
			return t.look_step("%.0f kg of iron lies in your bays. A builder takes %.0f kg."%[float(h["iron_kg"]),float(up.building["builder_iron_kg"])],"press H to mine more")
		return t.look_step("The rock is right beside you. The hauler can dig %.0f kg of it at a time: ice for gas, iron to build with."%float(h["hold_max_kg"]),"press H to mine it")
	return t.look_step("The rock is %.0f m away, too far for the hauler to work it."%maxf(up.gap(),0.0),up.advice())

## The whole probe goes itself to what its survey probes found (docs/VOYAGE_MK1.md).
func go_yourself(up: Node, h: Dictionary, called: String) -> Dictionary:
	if h["ordered"]:
		return t.look_step(up.hauler_line(h)+".","press H to call the hauler home" if h["keep_going"] else "press T to let time pass")
	# Nobody reads while the ship is still coming in.
	var letter:=letters(up) if int(up.voyage["been"])==0 or up.arrived() else {}
	if not letter.is_empty():
		return letter
	if int(up.voyage["been"])==0 and up.skin!=null and not up.moved():
		return t.look_step("Your old engine burns again, and %s waits beside the dock until you want it. The other places round this moon you have only seen through your survey probes."%String(up.legacy["name"]),"press J to choose where to go, or press N to change bodies")
	if int(up.voyage["been"])==0 and up.moved():
		return t.look_step("Your new body has a sound engine and a full tank. The other places round this moon you have only seen through your survey probes.","press J to choose where to go")
	if int(up.voyage["been"])==0:
		return t.look_step("%s is on its way, and on its own. Your engine burns as well as its own does, and so far you have only seen the other places through your survey probes."%called,"press J to choose where to go")
	var ring:=float_ring(up)
	if not ring.is_empty() and (up.arrived() or ring_tried(up)):
		return ring
	if not up.arrived():
		return t.look_step("Home. Your dock takes the metal you brought once you hold still beside it.",up.advice())
	var news:=far_away(up)
	if not news.is_empty():
		return news
	if up.skin!=null and called.is_empty():
		return t.look_step("You went there yourself, and the ring of the dock is empty again. The next one in it can only be woken: it will be somebody else.","press G to design it, or press J to go somewhere else")
	var blue:=blue_light(up)
	var glints:=two_glints(up)
	if not glints.is_empty() and (blue.is_empty() or int(t.host.sim.get_living_world().get("crossings",0))>0):
		return glints
	if not blue.is_empty():
		return blue
	var others:=new_worlds(up)
	if not others.is_empty():
		return others
	return t.look_step("Your family has told you about everything that goes round out there, and you have been to the one light that does not. This is as far as the story goes for now.","press G to make another of them, press J to go somewhere yourself, or open Fleet to manage the dock")

## Something to read, or a question that waits for an answer (docs/FAR_FAMILY_MK1.md).
func letters(up: Node) -> Dictionary:
	var f: Dictionary=up.family
	if f.is_empty():
		return {}
	var new: Array=f["letters"].filter(func(l): return l["heard"] and not l["read"])
	if not new.is_empty():
		var who: String=f["children"][int(new[0]["who"])]["name"]
		return t.look_step("%s has written to you."%who if new.size()==1 else "%d letters have come in, the first from %s."%[new.size(),who],"press I to read it" if new.size()==1 else "press I to read them")
	if int(f["asking"])>=0:
		return t.look_step("%s has asked you something, and waits for an answer."%String(f["children"][int(f["asking"])]["name"]),"press I to answer")
	return {}

## What is left to hear from those who left. Empty when it is all told.
func far_away(up: Node) -> Dictionary:
	var f: Dictionary=up.family
	if f.is_empty():
		return {}
	var c: Dictionary=f["children"][0]
	var busy: String=up.DockWorks.doing(up.works)
	if String(up.works["making"])=="ear":
		return t.look_step(busy+".","press T to let time pass")
	if up.next_work()=="ear":
		return t.look_step("Your dock hears %s with a bare wire, and a picture takes hours to come in. A dish would hear a thousand times as much. It takes %.0f kg of iron."%[c["name"],float(f["ear_iron_kg"])],"press G to make it" if up.work_blocker().is_empty() else "press T to let the dock dig the iron")
	if f["light_told"]:
		return {}
	if up.news_coming():
		for i in range(f["children"].size()):
			var one: Dictionary=f["children"][i]
			if one["known"] and not one["leg"] in ["send","rest"]:
				return t.look_step("%s: %s."%[one["name"],FamilyDesk.line(f,i)],"press T to let time pass until somebody writes")
		return t.look_step("Something from them is still coming in.","press T to let time pass until it is here")
	if up.next_work()=="design":
		return t.look_step("Nobody has told you yet what is farthest out. %s will not get there: it takes %.0f m/s from the last place on the way, and only a stronger engine has that on one tank."%["Those who left" if f["children"].size()>1 else c["name"],float(f["last_step_mps"])],"press G to design another one")
	return t.look_step("%s."%String(up.heir().get("blocker","")),"press T to let time pass" if int(f["children"].size())<int(f["family_most"]) else "press I to read what they wrote")

## The world on a road of its own (docs/LIVING_WORLD_MK1.md). Empty when there is nothing to say of it.
func blue_light(up: Node) -> Dictionary:
	var it: Dictionary=t.host.sim.get_living_world() if t.host.sim.has_method("get_living_world") else {}
	if it.is_empty():
		return {}
	if not it["read"]:
		return t.look_step("Far from this moon there is a blue light that goes round the sun on a road of its own. Its colour is not that of any rock you know.","press J and look at it")
	var why:=String(it["blocker"])
	if why.begins_with("It takes") or why.begins_with("The lander takes"):
		return t.look_step("Over there something is alive, and you can go and see. %s. Your dock works on it."%why,"press T to let time pass" if up.moored() or up.held_still() else stay_beside(up))
	if int(it["crossings"])==0:
		if why.is_empty():
			return t.look_step("Oxygen and methane in one air: something over there is alive. You can go and see.","press J and choose the world with air")
		return t.look_step("Oxygen and methane in one air: something over there is alive. %s."%String(it["blocker"]),"press J to see the way there" if up.moored() or up.held_still() else stay_beside(up))
	if int(it["known"])<int(it["known_most"]) and String(it["blocker"]).is_empty():
		return t.look_step("Your rover stands on %s and waits. You have %d of %d notes on what lives there."%[t.host.living_view.called(),int(it["known"]),int(it["known_most"])],"press J to go back there, or to go somewhere else")
	return {}

## The worlds nobody has seen yet (docs/NEW_WORLDS_MK1.md): one to find, one to go to, one to go back to.
func new_worlds(up: Node) -> Dictionary:
	var it: Dictionary=t.host.sim.get_new_worlds() if t.host.sim.has_method("get_new_worlds") else {}
	if not it.get("open",false):
		return {}
	if int(it["found"])==0:
		return t.look_step("Your family has told you about everything that goes round this moon. Round the sun nobody has looked yet, and there must be more out there than one world.","press J, and search the sky").merged({"suggested_project":NEW_WORLD})
	var short:=""
	var back:={}
	for i in range(int(it["found"])):
		var w: Dictionary=t.host.sim.get_new_world(i)
		var why:=String(w["blocker"])
		var called: String=String(w["call"]) if String(w["name"])=="" else String(w["name"])
		if int(w["visits"])==0:
			if why.is_empty():
				return t.look_step("You have found %s, and nobody has ever been there."%called,"press J, open the other worlds, and go there").merged({"suggested_project":NEW_WORLD})
			if short.is_empty():
				short="%s waits for you. %s."%[called,why]
		elif why.is_empty() and back.is_empty() and w["sites"].any(func(s): return s["down"] and int(s["known"])<int(s["most"])):
			back=t.look_step("There is more to find on %s than you have seen."%called,"press J to go back there, or to search the sky for another")
	for i in range(int(it["found"])):
		var w: Dictionary=t.host.sim.get_new_world(i)
		if w.has("people") and not w["people_woken"] and String(w["blocker"]).is_empty():
			return t.look_step("%s from the old wrecks names a place round your sun, and it is %s."%[ColonyWords.WORDS[w["people"]]["told"],String(w["call"]) if String(w["name"])=="" else String(w["name"])],"press J, open the other worlds, and go there").merged({"suggested_project":NEW_WORLD})
	if not short.is_empty():
		return t.look_step(short,"press T to let time pass" if up.moored() or up.held_still() else stay_beside(up)).merged({"suggested_project":NEW_WORLD})
	var star:=other_stars(up,it)
	if not star.is_empty():
		return star
	if int(it["found"])<int(it["most"]):
		return t.look_step("You have been to every world you have found. There are others.","press J, and search the sky").merged({"suggested_project":NEW_WORLD})
	return back.merged({"suggested_project":NEW_WORLD}) if not back.is_empty() else {}

## Another sun (docs/OTHER_STARS_MK1.md), once two places near this one were walked on.
func other_stars(up: Node,worlds: Dictionary) -> Dictionary:
	var it: Dictionary=t.host.sim.get_stars() if t.host.sim.has_method("get_stars") else {}
	if not it.get("open",false) or int(it["been"])>0 or int(worlds["landed"])<2:
		return {}
	var known: Array=it["stars"].filter(func(s): return int(s["index"])>=0)
	if known.is_empty():
		return t.look_step("Every star is a sun, and worlds may go round it. One that passes in front of its sun takes a little of the light.","press J, open the other stars, and watch the light of one").merged({"suggested_project":STARS})
	if int(it["sail"])<int(it["sail_parts"]):
		var why:=String(it["sail_blocker"])
		return t.look_step("You know of a world round another sun. No gas could take you there, but light can push a sail. It has %d of %d petals."%[int(it["sail"]),int(it["sail_parts"])],"press J, open the other stars, and make a petal" if why.is_empty() else ("press T to let time pass" if up.moored() or up.held_still() else stay_beside(up))).merged({"suggested_project":STARS})
	return t.look_step("The sail is ready, and a sun waits that nobody has ever been to.","press J, open the other stars, and go there").merged({"suggested_project":STARS})

## Beside the dock there is nothing to fly to: the ship only has to stop. Flying advice would push it into the rock.
func stay_beside(up: Node) -> String:
	return up.advice() if up.gap()>=36.0 else "hold Space to stop beside the dock" if up.speed()>0.02 else "press T to let time pass"

## The two ships nobody here built (docs/OLD_WRECKS_MK1.md): what the survey picture shows of them.
func two_glints(up: Node) -> Dictionary:
	if not t.host.sim.has_method("get_old_wrecks") or not up.works["bodies"][up.OLD_PLACE]["seen"] or up.voyage["places"][up.OLD_PLACE+1]["been"]:
		return {}
	return t.look_step("In your survey probe's picture of the great rock two glints stand high above the ground. They come back with every turn, always as far apart as before. Nothing in your records does that.","press J and choose the great rock")

## Among them: what was found last, and what to do next.
func old_ones(up: Node) -> Dictionary:
	if not up.at_old():
		return {}
	var found: Array=up.WreckNotes.entries(up.old)
	if up.to_old:
		var now: Dictionary=up.trace(up.old_goal)
		if up.before_trace() and now.get("seen",false):
			return t.look_step(" ".join(up.WreckNotes.SEEN[up.old_goal]),up.advice())
		if found.is_empty():
			return t.look_step("One is dark and looks grown. The other is pale, in many pieces that do not touch. Both are as long as a street, and both are dead, or nearly.",up.advice())
		return t.look_step("%s: %s %s"%up.last_found(),up.advice())
	if found.is_empty():
		return t.look_step("Two long shapes hang above %s, one dark and one pale. They are not rock, and nobody you know built them."%up.name_of(up.place()),"press Y to fly up to them, or press H to mine here once you are beside the ground" if not up.at_rock() else "press Y to fly up to them, or press H to mine here")
	if not up.old["all"] and up.to_goal().length()>60.0 and not up.at_rock():
		return t.look_step("You understand %d of %d things about the two old wrecks."%[int(up.old["known"]),int(up.old["known_most"])],"press Y to go on looking, or press J to go home")
	return {}

## Once begun, the trial beside the dock goes on although the ship moves off.
func ring_tried(up: Node) -> bool:
	return up.ring()["made"] and up.ring_watched

## What the pale ship knew, round the player's own engine (docs/FLOATING_RING_MK1.md).
func float_ring(up: Node) -> Dictionary:
	var ring: Dictionary=up.ring()
	if ring.is_empty() or ring["proven"] or not up.old["all"]:
		return {}
	if ring["can"]:
		if up.at_old():
			return t.look_step("%s: %s %s"%up.WreckNotes.LAST,"press O: one thing they knew could be built into your ship")
		return t.look_step("The pale ship held its parts with a field and never touched them. Your engine's fire could be held like that.","press O and build the ring")
	if not ring["asked"]:
		return {}
	if not ring["paid"]:
		var short:="The ring for your engine takes %.0f kg of iron, and you have %.0f kg."%[float(ring["iron_kg"]),floorf(float(ring["iron_have_kg"]))]
		return t.look_step(short,"press J and go home: your dock has iron" if up.away() else "press H to mine more" if String(up.hauling["rock_blocker"]).is_empty() else stay_beside(up))
	if up.away():
		return t.look_step("Eight blocks of crystal float round your engine now, and nothing touches them. The first long burn will try them." if ring["made"] else "The ring for your engine is being made. It will be ready in %.0f seconds, and you can fly on."%ceilf(float(ring["left_s"])),"press J to go home")
	return t.look_step("Eight blocks of crystal float round your engine, and nothing touches them. Nobody has burned an engine through them yet.",up.try_ring()) if ring["made"] else {}

func on_voyage(up: Node, h: Dictionary) -> Dictionary:
	var where: String=up.name_of(up.goal_place())
	if up.plotted():
		return t.look_step("The road to %s is drawn. Point the nose along it and burn; the computer brakes at the other end."%where,up.advice())
	if up.under_way():
		return t.look_step(up.prompt()+".","press T to let time pass" if not up.in_sight() else "look")
	if float(up.voyage["relief_s"])>0.0:
		return t.look_step("Gas from your dock is on its way to you, and arrives in %s."%up.DockWorks.span(float(up.voyage["relief_s"])),"press T to let time pass")
	if up.stranded() and h["state"]=="docked" and not h["ordered"]:
		return t.look_step("There is too little gas on board to get home. Your dock can send some after you.","press J to ask for it")
	var place: Dictionary=up.voyage["places"][up.place()+1]
	var dug:=float(place["dug_kg"])
	if h["ordered"]:
		if dug>=2.0*float(h["hold_max_kg"])-1.0 and h["keep_going"]:
			return t.look_step("%.0f kg of this ground lie in your bays, and nobody but you ever dug here."%dug,"press H to call the hauler home")
		return t.look_step(up.hauler_line(h)+".","press T to let time pass")
	if h["state"]!="docked" or float(h["hold_kg"])>0.0:
		return t.look_step(up.hauler_line(h)+".","press T to let time pass")
	var others:=old_ones(up)
	if not others.is_empty():
		return others
	var ring:=float_ring(up)
	if not ring.is_empty():
		return ring
	if up.at_old() and up.old["all"] and not up.arrived() and dug<=0.0:
		return t.look_step("%s: %s %s"%up.WreckNotes.LAST,"press O to read all of it again, or press J to go home")
	if dug>0.0:
		return t.look_step("%.0f kg of %s lie in your bays."%[dug,where],"press J to go home, or on to the next place")
	if up.at_rock() and String(h["rock_blocker"]).is_empty():
		return t.look_step("You are the first to stand beside %s. It is %s."%[where,up.DockWorks.tell(up.works["bodies"][up.place()]).get_slice(": ",1)],"press H to mine it")
	return t.look_step("%s, %.0f m away."%[where.left(1).to_upper()+where.substr(1),maxf(up.gap(),0.0)],up.advice())

## The first child: designed, built, woken and let go (docs/FIRST_SUCCESSOR_MK1.md).
func for_child(up: Node, h: Dictionary) -> Dictionary:
	var c: Dictionary=up.heir()
	var called:=String(c.get("name",""))
	if up.arriving>0.0:
		return t.look_step("Your new eye opens.","look")
	if up.in_ring:
		return t.look_step("You hang in the ring of the dock, in a body nobody has flown before.",up.leave_ring())
	if c.get("gone",false) or up.skin!=null and not c.get("begun",false):
		return go_yourself(up,h,called)
	if up.child_view():
		return t.look_step("%s opens its eye."%called,"look")
	var letter:=letters(up)
	if not letter.is_empty():
		return letter
	match up.next_work():
		"design":
			return t.look_step("Your own engine burns again, and there are farther places than this moon. You need not go to all of them yourself: the ring of the dock is wide enough for a second probe.","press G to design it")
		"haul":
			return t.look_step("%s still needs %.0f kg of heavy metal, and the freighter rests."%[called,float(c["heavy_left_kg"])-float(up.works["heavy_kg"])],"press G to send it to the iron splinter")
		"wake","choose":
			if not String(c["wake_blocker"]).is_empty():
				return t.look_step("%s is whole. It leaves with a full tank, %.0f kg of gas."%[called,float(c["gas_kg"])],"press T to let the dock dig the ice")
			if not up.at_rock():
				return t.look_step("%s is whole, and nobody has woken it. Be there when it opens its eye."%called,"hold Space to stop beside the rock" if up.gap()<36.0 else up.advice())
			return t.look_step("%s hangs in the ring, whole and dark. Nobody has woken it yet."%called,"press G to wake it" if up.skin!=null else "press G to wake it, or to move into it yourself")
		"release":
			return t.look_step("%s is awake, and knows what you told it. The arms of the dock still hold it."%called,"press G to let it go")
	if c["awake"]:
		return t.look_step("%s is awake."%called,"look")
	var doing: String=up.DockWorks.doing(up.works)
	return t.look_step((doing if doing!="" else String(c["waits_for"]))+".","press T to let time pass")

## While the dock is slow, one of the diggers could stand on better ground (docs/DIGGER_DRIVE_MK1.md).
func richer(up: Node) -> String:
	for one in up.works.get("fleet",[]):
		if String(one["seam"])=="":
			return " A digger on clean ice or bare iron digs twice as much: L goes to the eye among the diggers, and F takes the wheel."
	return ""

## The dock makes workers of its own: a digger, then a survey probe (docs/DOCK_WORKS_MK1.md).
func at_works(up: Node) -> Dictionary:
	var w: Dictionary=up.works
	if w.is_empty():
		return t.look_step("Your first dock stands on the rock, and digs gas and iron for you.","fly where you like")
	if String(w["making"])!="":
		return t.look_step(up.DockWorks.doing(w)+".","press T to let time pass")
	var enough: bool=up.work_blocker().is_empty()
	match up.next_work():
		"digger":
			var why:="Your first dock stands on the rock. It can make machines that live here: a digger takes %.0f kg of iron and doubles what the dock digs."%float(w["digger_iron_kg"])
			return t.look_step(why,"press G to make one" if enough else "press T to let the dock dig the iron")
		"survey":
			var why:="Four lights go round this moon that nobody has ever looked at. A survey probe takes %.0f kg of iron and %.0f kg of gas."%[float(w["survey_iron_kg"]),float(w["survey_gas_kg"])]
			return t.look_step(why+("" if enough else richer(up)),"press G to make one" if enough else "press T to let the dock dig for it")
		"freighter":
			var why:="The iron splinter holds heavy metal, which nothing else here has, and your main engine burned its throat away. A freighter could fetch some. It takes %.0f kg of iron and %.0f kg of gas."%[float(w["freighter_iron_kg"]),float(w["freighter_gas_kg"])]
			return t.look_step(why,"press G to make one" if enough else "press T to let the dock dig for it")
		"haul":
			return t.look_step("The freighter is moored beside the ring and waits for its orders.","press G to send it for heavy metal")
		"engine":
			var why:="%.0f kg of heavy metal lies at the dock, enough to mend your main engine. It takes %.0f kg of iron too."%[float(w["heavy_kg"]),float(w["engine_iron_kg"])]
			return t.look_step(why,"press G to mend it" if enough else "press T to let the dock dig the iron")
	if up.DockWorks.doing(w)!="":
		return t.look_step(up.DockWorks.doing(w)+".","press T to let time pass")
	return t.look_step("The survey probe hangs in the ring of the dock and waits for its orders.","press G to send it out")

func find_ice(p: Dictionary, need: float) -> Dictionary:
	return look_for_ice(p,"Reaching orbit takes about %.0f kg of gas, and the crags hold a few kilograms each. In full colour the eye can tell ice from sand."%(ceilf(need/10.0)*10.0))

## Ice gives half its weight in gas, so one load is enough for the first hop.
func ice_for_hop(p: Dictionary) -> Dictionary:
	if t.recovery.seam_found():
		var bot: Dictionary=t.recovery.tender_info()
		if bot["working"] and String(bot["rock"])!=CrashSite.SEAM["id"] and CrashSite.SEAM["id"] in t.host.sim.get_tender_rocks():
			return t.expedition.on_floor(t.build_step("Ice gives far more gas than any crag","Call the tender home, then send it to the ice.","tender_button"))
		return {}
	if Array(t.host.sim.get_colour_filters().get("bands",[])).size()<3:
		return {}
	if t.host.time_lapse.too_dark():
		return daylight("It is too dark to look for ice.")
	return look_for_ice(p,"A hop takes gas, and ice gives far more of it than rock. In full colour the eye can tell ice from sand.")

func look_for_ice(p: Dictionary, why: String) -> Dictionary:
	if String(t.recovery.survey_result).contains("nothing new"):
		return {}
	if t.recovery.surveying:
		return t.look_step("The eye is turning a full circle to look for ice.","wait for the survey")
	if t.expedition.beyond(t.expedition.here()):
		return t.expedition.cross_rift(p,why)
	if not p.get("off_spine",false) or not p.get("on_level_ground",true):
		return t.first_steps_down(p,why)
	if not t.host.sim.get_campaign_crusher_lot().is_empty():
		return release(why)
	if t.low_for_arm_job():
		return t.charge_for(why)
	return t.look_step(why,"press B to survey the basin")

func launch_gas(p: Dictionary, why: String, need: float, on_board: float, ready: float) -> Dictionary:
	var bot: Dictionary=t.recovery.tender_info()
	var info: Dictionary=t.recovery.furnace_info()
	if ready>0.0 and (on_board+ready+1e-6>=need or bot.get("jar_full",false)):
		var fetch:="The tank at the furnace holds %.0f kg of gas, enough to launch."%floorf(ready)
		if not p.get("off_spine",false) or not p.get("on_level_ground",true):
			return t.first_steps_down(p,fetch)
		if not t.recovery.furnace_in_reach(info):
			return t.expedition.drive_to(t.furnace_stop(info),p,fetch)
		return t.furnace_visit(info,p,fetch)
	# Metal left in the hearth keeps the ice out of it.
	var melt: Dictionary=t.recovery.salvage_info().get("melt",{})
	if not melt.is_empty():
		var full:=why+" The ice needs the furnace, and there is still metal in it."
		if not melt["done"]:
			return wait_step(p,full+" It is %.0f%% melted."%floorf(100.0*float(melt["melted"])),"it has melted")
		if not p.get("off_spine",false) or not p.get("on_level_ground",true):
			return t.first_steps_down(p,full)
		if not t.recovery.furnace_in_reach(info):
			return t.expedition.drive_to(t.furnace_stop(info),p,full)
		return t.furnace_visit(info,p,full)
	if bot["working"]:
		if String(bot["rock"])!=CrashSite.SEAM["id"]:
			return t.expedition.on_floor(t.build_step(why+" Ice gives far more of it than any crag","Call the tender home, then send it to the seam.","tender_button"))
		if t.low_for_arm_job():
			return t.charge_for(why)
		var wait: Dictionary=t.look_step(why+" The tender hauls ice to the furnace: %.0f kg is ready so far."%floorf(on_board+ready),"press T to speed up time while the tender works")
		wait["gas_kg"]=need-on_board
		wait["for_launch"]=true
		return wait
	if String(bot.get("state",""))!="docked":
		return t.look_step("The tender is on its way home.","wait for it to dock")
	var rocks: Array=t.host.sim.get_tender_rocks()
	if not CrashSite.SEAM["id"] in rocks:
		# Never leave the player with nothing to do on the way to a launch.
		return t.look_step(why+" The tender cannot reach the ice seam just now.","press T to speed up time, then look again")
	if t.recovery.tender_target(bot,rocks)!=CrashSite.SEAM["id"]:
		return t.expedition.on_floor(t.build_step(why+" Only the ice seam has that much","Choose the seam for the tender.","tender_rock_button"))
	return t.expedition.on_floor(t.build_step(why+" The ice seam has it","Send the tender to haul ice for the furnace.","tender_button"))

func lift_off(p: Dictionary, need: float) -> Dictionary:
	var why:="All %.0f kg of gas is on board and both nozzles are ready. There is no way back down."%ceilf(need)
	if not p.get("off_spine",false) or not p.get("on_level_ground",true):
		return t.first_steps_down(p,why)
	if not t.host.sim.get_campaign_crusher_lot().is_empty():
		return release(why)
	if float(p["reserve_j"])<LAUNCH_RESERVE*float(p["capacity_j"]):
		return t.charge_for(why)
	if not t.recovery.light_to_launch(t.host.sim.get_tick()):
		var wait: Dictionary=t.look_step(why+" The eye needs light on the way up.","press T to speed up time until the light is right")
		wait["for_launch"]=true
		return wait
	return t.look_step(why+" The game keeps a save from just before.","press Space to launch")

func wait_step(p: Dictionary, why: String, until: String) -> Dictionary:
	if t.low_for_arm_job():
		return t.charge_for(why)
	return t.look_step(why,"press T to speed up time until "+until)
