extends RefCounted
## The NEXT card once the eye is finished: the wreck's own metal, cut up on the
## basin floor, melted in the sun furnace and cast into the three parts of
## docs/SALVAGE_MK1.md. The hearth holds rock or metal, never both, so the
## tender is called home for the melts and sent out again after the last one.
const CrashSite = preload("res://earned_eye/crash_site.gd")
const PARTS := ["road-wheels","gas-bottle","fan-array"]
const WHY := {
	"road-wheels":"Cast wheels from the wreck's metal, and drive half as fast again.",
	"gas-bottle":"Cast a bigger bottle for the furnace, and one visit pays for a trip over the rift.",
	"fan-array":"Cast ribs for the great solar fan, and open it over the hull again."}

var t: Node

func _init(terminal: Node) -> void:
	t=terminal

func next() -> Dictionary:
	if t.recovery==null or not t.recovery.can_melt():
		return {}
	var part:=part_now()
	if part.is_empty():
		return open_basin()
	var goal: Dictionary={"id":part["id"],"title":part["name"],"why":WHY[part["id"]]}
	var step:=work(goal,part,t.host.survival_energy())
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
	var unseen:=CrashSite.CRAGS.size()-Array(info.get("found",[])).size()
	var step: Dictionary=t.look_step("You woke blind in a wreck. Now it sees in full colour, drives, flies and unfolds its own sun fan. "+("%d crags out here have never been seen."%unseen if unseen>0 else "You have found every crag in reach.")+" Engineering lists every experiment that is still open.","drive where you like"+(", then press B to survey for rock" if unseen>0 else ""))
	step["suggested_project"]=goal
	return step

func daylight(why: String) -> Dictionary:
	var wait: Dictionary=t.look_step(why,"press T to speed up time until it is light")
	wait["for_light"]=true
	return wait

func missing() -> Array:
	return PARTS.map(func(id): return t.recovery.cast_info(id)).filter(func(part): return not part.is_empty() and not part["cast"] and not String(part["blocker"]).begins_with("Build the furnace tender"))

func part_now() -> Dictionary:
	var left:=missing()
	return {} if left.is_empty() else left[0]

## The wheels alone first, so they come soon; then one load for everything else.
func metal_wanted() -> float:
	var left:=missing()
	return float(left[0]["metal_kg"]) if left[0]["id"]=="road-wheels" else all_wanted()

func all_wanted() -> float:
	return missing().reduce(func(sum,part): return sum+float(part["metal_kg"]),0.0)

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
		if missing().size()==1 and melt.is_empty() and not to_melt and bot.get("built",false) and not bot["working"] and not t.recovery.tender_button.disabled:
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

func wait_step(p: Dictionary, why: String, until: String) -> Dictionary:
	if t.low_for_arm_job():
		return t.charge_for(why)
	return t.look_step(why,"press T to speed up time until "+until)
