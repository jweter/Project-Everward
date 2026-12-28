extends RefCounted
## The evolving Fix_It program (docs/FIX_IT_UPGRADE_AND_DRONE_ECOLOGY.md).
## Reads what the machine already knows, ranks what limits it and explains the
## fix. It recommends; the player decides. Nothing here changes the simulation,
## and nothing is granted: every number comes from native readouts, from the
## observation log below, or from BUILD, which repeats the Recovery build costs.
const Plain = preload("res://earned_eye/plain_words.gd")
const CrashSite = preload("res://earned_eye/crash_site.gd")
const ORIGIN := "\"I don't care how you do it. Just Fix_It.\""

const CRITICAL := "CRITICAL"
const LIMITING := "LIMITING"
const NEXT := "NEXT STEP"
const IMPROVE := "IMPROVE"
const WATCH := "WATCH"
const RANK := {CRITICAL:400, LIMITING:300, NEXT:200, IMPROVE:100, WATCH:50}
const COLORS := {CRITICAL:"f07f6e", LIMITING:"e8a95f", NEXT:"e8e4da", IMPROVE:"8fc7d6", WATCH:"9aa6ad"}

## Costs of things that do not exist yet, so have no native readout. The
## mining test compares these with what each build really takes.
const BUILD := {
	"cache":{"kg":5.0,"j":3000.0,"s":60.0},
	"station":{"kg":8.0,"j":4000.0,"s":90.0},
	"miner":{"kg":4.0,"j":6000.0,"s":120.0},
	"scout":{"kg":3.0,"j":4000.0,"s":90.0},
}
## Native floor below which bots stop charging from the probe (kBotProbeReserveJ).
const BOT_CHARGE_FLOOR_J := 20000.0

## Each version is earned by something the machine physically did. It is worked
## out from the current state every time, so old saves get the right version
## and no new save data is needed.
const VERSIONS := [
	{"version":"0.1","name":"Survive","earn":"","gains":"Watches the battery reserve and the circuits."},
	{"version":"0.2","name":"See","earn":"Restore the optical feed.","gains":"Finds the nearest thing worth recovering."},
	{"version":"0.3","name":"Diagnose","earn":"Bank a specimen and record one test on it.","gains":"Picks the next experiment from recorded evidence."},
	{"version":"0.4","name":"Extract","earn":"Grind a drill bit from a hard specimen.","gains":"Plans drilling and what the rock is for."},
	{"version":"0.5","name":"Build","earn":"Build the storage cache.","gains":"Plans structures and watches storage."},
	{"version":"0.6","name":"Automate","earn":"Build a worker bot.","gains":"Times the bots at work and finds what holds them back."},
	{"version":"0.7","name":"Improve","earn":"Fabricate an upgrade.","gains":"Forecasts when a worked outcrop runs out."},
	{"version":"0.8","name":"Refine","earn":"Build the sun furnace.","gains":"Keeps the hearth, the gas jar and the tender busy."},
	{"version":"0.9","name":"Fly","earn":"Cast a flyer.","gains":"Watches the flyer's gas and the ground it has not searched."},
]
const FUTURE := "Next: Redesign, a successor probe. The space dock can design one."

const RECIPES := {
	"cache-wall":{"title":"Raise the cache wall","limit":"The cache holds 30 kg, so a working miner fills it.","gain":"Cache capacity goes from 30 to 45 kg.","trade":"The rock used is gone.","control":"fab_wall_button"},
	"hard-faced-bit":{"title":"Hard-face the drill bit","limit":"Every drill pass with a plain bit costs 1500 J and 60 s.","gain":"A pass costs 900 J and 36 s: 40% less energy and time.","trade":"The upgrade belongs to that one bit, and the miner must be parked.","control":"fab_bit_button","saves_charge":true},
	"insulated-lead":{"title":"Insulate the charging lead","limit":"The bots charge slowly from the probe.","gain":"Bots charge at twice the power.","trade":"The probe's reserve falls faster while a bot charges.","control":"fab_lead_button","saves_charge":true},
	"wide-tray":{"title":"Widen the bot cargo trays","limit":"Each trip brings 1 kg of rock.","gain":"A trip brings 1.5 kg.","trade":"The rock used is gone.","control":"fab_tray_button"},
	"track-rollers":{"title":"Put the bots on rollers","limit":"The tracks drag, so a bot's battery only takes it to the nearest rocks.","gain":"The bots drive three times as fast and far, and fetch from any rock on this side of the rift.","trade":"The rock used is gone.","control":"fab_roller_button"},
	"starboard-arm":{"title":"Repair the damaged arm","limit":"The starboard arm is seized, so nothing braces the wreck and the port arm has to press gently.","gain":"Every arm job takes a third less time for the same energy.","trade":"The rock becomes bearings, and the arm braces the wreck: it does not carry a second tool.","control":"fab_arm_button"},
	"scan-mirror":{"title":"Give the eye a scan mirror","limit":"The new lens is sharper than the few pixels behind it.","gain":"Every picture has three times the detail across.","trade":"Pictures are only half as sharp while driving.","control":"fab_eye_buttons:scan-mirror"},
	"fine-scan":{"title":"Give the eye a fine stage","limit":"The scan mirror moves in coarse steps.","gain":"The eye reaches its full sharpness.","trade":"It takes a clear crystal, and pictures soften while driving.","control":"fab_eye_buttons:fine-scan"},
	"strong-press":{"title":"Fit a strong press","limit":"The test fixture presses with 750 N, and some rock stands that.","gain":"It presses with 1500 N, enough to break any rock found here so far.","trade":"The rock used is gone.","control":"fab_lab_buttons:strong-press"},
	"sample-changer":{"title":"Build a sample changer","limit":"Every sample has to be loaded and tested by hand.","gain":"The laboratory runs your list of tests on every new sample by itself.","trade":"It spends the same energy as you would, and never the last 30% of your battery.","control":"fab_lab_buttons:sample-changer"},
	"recycler":{"title":"Build a recycler","limit":"Failed cells, castings and scrap only take up room.","gain":"Nine tenths of their weight comes back as building rock.","trade":"It uses 40 W while it crushes, and never the last 30% of your battery.","control":"fab_lab_buttons:recycler"},
	"reaction-cell":{"title":"Fit a reaction cell","limit":"Nothing here can show whether a rock reacts when it is hot.","gain":"You can weigh a hot spot in vacuum and in rock gas.","trade":"Each test spends 2 g of captured gas.","control":"fab_lab_buttons:reaction-cell"},
}

# ------------------------------------------------------------- observation log
## What Fix_It has watched the bots do. It lasts for this session only and is
## cleared when a checkpoint loads. Waits that jump time are not counted,
## because nothing was observed during them.
var watched: Dictionary={}
var last_tick: int=-1
const MAX_GAP_S := 5.0
const SAMPLE_S := 1.0

func clear() -> void:
	watched.clear()
	last_tick=-1

func sample(sim: Object) -> void:
	if sim==null or not sim.has_method("get_bot"):
		return
	var tick: int=sim.get_tick()
	if last_tick>=0 and tick<last_tick:
		clear()
	var gap: float=float(tick-last_tick)/1000000.0 if last_tick>=0 else -1.0
	if gap>=0.0 and gap<SAMPLE_S:
		return
	last_tick=tick
	for id in [CrashSite.BOT["id"],CrashSite.BOT2["id"],CrashSite.SCOUT["id"]]:
		var bot: Dictionary=sim.get_bot(id)
		if bot.is_empty():
			continue
		var row: Dictionary=watched.get(id,{"total":0.0,"charging":0.0,"starved":0.0,"moving":0.0,"working":0.0,"unloading":0.0,"kg":0.0,"cargo":float(bot["cargo_kg"]),"rock":String(bot["outcrop_id"])})
		var cargo: float=float(bot["cargo_kg"])
		var active: bool=bool(bot["working"]) or String(bot["state"])!="docked"
		if active and gap>0.0 and gap<=MAX_GAP_S:
			# A new outcrop is new evidence; do not mix the two.
			if row["rock"]!=String(bot["outcrop_id"]):
				row={"total":0.0,"charging":0.0,"starved":0.0,"moving":0.0,"working":0.0,"unloading":0.0,"kg":0.0,"cargo":cargo,"rock":String(bot["outcrop_id"])}
			row["total"]+=gap
			row[activity(String(bot["state"]))]+=gap
			if bot["state"]=="docked" and sim.get_stored_energy_j()<=BOT_CHARGE_FLOOR_J+1.0:
				row["starved"]+=gap
			row["kg"]+=maxf(0.0,cargo-float(row["cargo"]))
		row["cargo"]=cargo
		watched[id]=row

static func activity(state: String) -> String:
	match state:
		"docked": return "charging"
		"drilling","surveying": return "working"
		"unloading": return "unloading"
	return "moving"

# -------------------------------------------------------------------- facts
## Everything the advice may use, gathered once. Site facts are only read
## while the optical feed is on, the same rule Recovery uses.
func facts(terminal: Node) -> Dictionary:
	var host: Node=terminal.host
	var f: Dictionary={"ready":host.ready_for_boot and host.sim!=null,"watched":watched}
	if not f["ready"]:
		return f
	var sim: Object=host.sim
	var panel: Node=terminal.recovery
	f["power"]=host.survival_energy()
	f["energy_j"]=sim.get_stored_energy_j()
	f["cpu_on"]=sim.get_power_allocations()[2]>=25.0
	f["online"]=panel!=null and panel.optical_online()
	f["storage_kg"]=sim.get_storage_used_kg()
	f["storage_capacity_kg"]=sim.get_storage_capacity_kg()
	var banked: int=0
	var tested: int=0
	for record in sim.get_research_knowledge():
		if record.get("provenance")!="physical intake receipt":
			continue
		banked+=1
		if int(record.get("observation_count",0))>0:
			tested+=1
	f["banked"]=banked
	f["tested"]=tested
	f["bit"]=String(sim.get_fitted_drill_bit())
	f["cache"]=sim.get_cache(CrashSite.CACHE["id"])
	f["station"]=sim.get_station(CrashSite.STATION["id"])
	f["miner"]=sim.get_bot(CrashSite.BOT["id"])
	f["miner2"]=sim.get_bot(CrashSite.BOT2["id"])
	f["scout"]=sim.get_bot(CrashSite.SCOUT["id"])
	f["fab"]=sim.get_fabricator(CrashSite.FAB["id"])
	f["outcrops"]={}
	for id in f["fab"].get("rock_proven_hard",{}):
		var rock: Dictionary=sim.get_outcrop(id)
		if not rock.is_empty():
			f["outcrops"][id]=rock
	f["drilled_kg"]=float(f["outcrops"].get(CrashSite.OUTCROP["id"],{}).get("drilled_kg",0.0))
	if panel!=null:
		f["blockers"]={
			"drill":panel.drill_request_blocker(),"cache":panel.cache_request_blocker("build"),"store":panel.cache_request_blocker("store"),
			"station":panel.station_request_blocker("station"),"miner":panel.station_request_blocker("bot"),"miner2":panel.station_request_blocker("bot2"),"scout":panel.station_request_blocker("scout"),
			"portion":panel.station_request_blocker("portion"),"fabricator":panel.fab_request_blocker("fabricator","")}
		for recipe in f["fab"].get("recipes",{}):
			f["blockers"][recipe]=panel.fab_request_blocker("fabricate",recipe)
		var bit: Dictionary=panel.drill_bit_candidate() if String(f["bit"]).is_empty() else {"lot":"","reason":""}
		f["bit_lot"]=String(bit["lot"])
		f["blockers"]["bit"]="" if not f["bit_lot"].is_empty() else String(bit["reason"])
	if panel!=null and not bool(panel.departure_info().get("flying",false)):
		f["furnace"]=panel.furnace_info()
		f["tender"]=panel.tender_info()
		f["salvage"]=panel.salvage_info()
		f["flyer"]=sim.get_flyer() if sim.has_method("get_flyer") else {}
		f["flyer_wanted"]=panel.part_wanted("flyer")
	f["solar_installed"]=float(f["power"].get("collector_peak_w",0.0))>0.0
	# The best experiment that can run right now, exactly as Engineering ranks it.
	for item in terminal.entries:
		if item["state"]!="EXPERIMENT AVAILABLE":
			continue
		var target: Dictionary=terminal.live_project_target(item)
		if target.get("state")=="ready":
			f["experiment"]={"title":item["title"],"why":item["why"],"target":target}
			break
	return f

# ------------------------------------------------------------------ versions
static func level(f: Dictionary) -> int:
	if not f.get("ready",false):
		return 0
	var bot: bool=not f["miner"].is_empty() or not f["scout"].is_empty()
	var earned: Array[bool]=[true,
		f["online"] or f["banked"]>0,
		f["tested"]>0,
		not f["bit"].is_empty() or f["drilled_kg"]>0.0 or not f["cache"].is_empty(),
		not f["cache"].is_empty(),
		bot,
		not f["fab"].get("upgrades",PackedStringArray()).is_empty(),
		bool(f.get("furnace",{}).get("built",false)),
		not f.get("flyer",{}).is_empty()]
	var out: int=0
	for i in earned.size():
		if not earned[i]:
			break
		out=i
	return out

# ------------------------------------------------------------ recommendations
static func finding(id: String, severity: String, title: String, limit: String, why: String, gain: String, extra: Dictionary={}) -> Dictionary:
	var out: Dictionary={"id":id,"severity":severity,"title":title,"limit":limit,"why":why,"gain":gain,
		"material":"none","energy":"none","time":"none","needs":"","trade":"none known","alternatives":"",
		"blocker":"","module":"Recovery","control":"","boost":0}
	out.merge(extra,true)
	return out

static func cost(kind: String) -> Dictionary:
	var c: Dictionary=BUILD[kind]
	return {"material":"%.1f kg of rock"%c["kg"],"energy":"%.0f J"%c["j"],"time":"%.0f s"%c["s"]}

static func with_cost(kind: String, extra: Dictionary) -> Dictionary:
	var out: Dictionary=cost(kind)
	out.merge(extra,true)
	return out

static func rock_name(id: String) -> String:
	return "outcrop "+id.trim_prefix("crash-outcrop-").to_upper()

static func evaluate(f: Dictionary, deferred: Dictionary={}) -> Array[Dictionary]:
	var out: Array[Dictionary]=[]
	if not f.get("ready",false):
		return out
	power_findings(f,out)
	if f["cpu_on"]:
		site_findings(f,out)
	for item in out:
		item["deferred"]=deferred.has(item["id"]) and item["severity"]!=CRITICAL
		item["score"]=int(RANK[item["severity"]])+int(item["boost"])+(20 if String(item["blocker"]).is_empty() else 0)-(1000 if item["deferred"] else 0)
	out.sort_custom(func(a,b): return a["score"]>b["score"] if a["score"]!=b["score"] else a["id"]<b["id"])
	return out

static func power_findings(f: Dictionary, out: Array[Dictionary]) -> void:
	var p: Dictionary=f["power"]
	if p.is_empty():
		return
	var net: float=float(p["net_w"])
	if p["critical"]:
		out.append(finding("reserve",CRITICAL,"Protect the battery reserve","The reserve is %.1f kJ of %.1f kJ."%[p["reserve_j"]/1000.0,p["capacity_j"]/1000.0],
			"Powered circuits shut down when the reserve is empty.","The computer keeps running.",
			{"module":"Power","needs":"Switch circuits off, or hibernate and recharge.","trade":"Work stops while circuits are off."}))
	elif net<0.0 and p.has("seconds_at_current_load"):
		out.append(finding("drain",WATCH,"Battery is draining","The circuits draw %.0f W and sunlight gives %.0f W."%[p["load_w"],p["generation_w"]],
			"At this rate the reserve lasts %.0f simulated minutes."%(float(p["seconds_at_current_load"])/60.0),"Switching off unused circuits stretches the reserve.",
			{"module":"Power","trade":"Optics off means no feed and no arm work."}))
	if not f["cpu_on"]:
		if not p["critical"]:
			out.append(finding("cpu",LIMITING,"Restart the computer","Computation is switched off.","Fix_It can only watch the battery until it is back.","Diagnosis, research and arm work return.",
				{"module":"Power","energy":"25 W while on"}))
		return
	if f["banked"]>0 and not f["solar_installed"]:
		var starved: bool=charge_limited(f)
		out.append(finding("solar",LIMITING if starved else IMPROVE,"Add a solar collector",
			"The surviving solar fragment gives %.0f W right now."%p["generation_w"],
			"Every build, drill pass and bot charge is paid from it.","More generation shortens every recharge.",
			{"module":"Engineering","project":"solar","material":"a qualified electrical part","energy":"see the Engineering plan","time":"see the Engineering plan",
			"needs":"The steps in the Solar collector plan.","trade":"Uses a specimen that other parts could need.","alternatives":"Wait for sunlight, or run fewer circuits."}))

## The miner spent a real share of its watched time waiting for charge.
static func charge_limited(f: Dictionary) -> bool:
	var row: Dictionary=f["watched"].get(CrashSite.BOT["id"],{})
	return not row.is_empty() and row["total"]>=600.0 and row["charging"]/row["total"]>=0.3

static func site_findings(f: Dictionary, out: Array[Dictionary]) -> void:
	var miner: Dictionary=f["miner"]
	if not f["online"]:
		var resting: bool=bool(miner.get("working",false)) or bool(f["scout"].get("working",false))
		out.append(finding("optics",WATCH if resting else LIMITING,"Optical feed is resting" if resting else "Restore the optical feed","Without the feed Fix_It cannot see the crash site.",
			"The bots keep working while it is off." if resting else "The arm cannot be guided blind.","Site checks and arm work return.",
			{"module":"eye","energy":"50 W while on","trade":"The feed uses power that could charge the battery or a bot."}))
		return
	var block: Dictionary=f.get("blockers",{})
	if f["banked"]==0:
		out.append(finding("specimen",NEXT,"Recover the first specimen","There is no material to test or build with.","Every later repair starts from tested material.","Opens research on a real sample.",
			{"needs":"The port arm and the optical feed."}))
		return
	if f.has("experiment"):
		var e: Dictionary=f["experiment"]
		out.append(finding("experiment",NEXT,String(e["title"]),"An open question about banked material.",String(e["why"]),"Recorded evidence that later parts depend on.",
			{"module":"goal_research","target":e["target"],"needs":"Setup is shown in Research.","energy":"shown in Research","time":"shown in Research","boost":5}))
	extraction_findings(f,block,out)
	build_findings(f,block,out)
	bot_findings(f,out)
	upgrade_findings(f,block,out)
	machine_findings(f,out)

## The sun furnace, its tender and the flyer. The NEXT card has its own route
## through these, so this is marked advice only and never changes the card.
static func machine_findings(f: Dictionary, out: Array[Dictionary]) -> void:
	var from: int=out.size()
	var furnace: Dictionary=f.get("furnace",{})
	if furnace.is_empty():
		return
	if furnace["built"]:
		furnace_findings(f,out)
		tender_findings(f,out)
	elif not f["fab"].get("upgrades",PackedStringArray()).is_empty():
		out.append(finding("furnace",IMPROVE,"Build the sun furnace","Baking gas out of rock drains the battery.","Sunlight on %.0f m² of foil can do the baking instead."%float(furnace["dish_m2"]),"Rock gas and, later, metal, without battery heat.",
			{"material":"%.0f kg of drilled rock"%float(furnace["build_kg"]),"energy":"%.0f J"%float(furnace["build_energy_j"]),"time":"%.0f s"%float(furnace["build_seconds"]),"needs":"Level ground off the spine, near rock that holds gas.","blocker":furnace["build_blocker"],"control":"furnace_button","trade":"There is foil for one, so it stays where you put it."}))
	flyer_findings(f,out)
	for i in range(from,out.size()):
		out[i]["advice_only"]=true

static func furnace_findings(f: Dictionary, out: Array[Dictionary]) -> void:
	var furnace: Dictionary=f["furnace"]
	var baking: Dictionary=furnace.get("load",{})
	var melt: Dictionary=f.get("salvage",{}).get("melt",{})
	var fed: bool=bool(f["tender"].get("built",false)) and bool(f["tender"]["working"])
	var service: Dictionary={"energy":"%.0f J"%float(furnace["service_energy_j"]),"time":"%.0f s"%float(furnace["service_seconds"]),"blocker":furnace["service_blocker"],"control":"furnace_button","trade":"The arm is busy while it works."}
	if not melt.is_empty():
		if melt["done"]:
			out.append(finding("metal-ready",IMPROVE,"Pour the metal","%.0f kg of metal is melted and waiting."%float(melt["kg"]),"The hearth can do nothing else until it is poured.","Metal to cast parts from.",service.merged({"control":"","needs":"Stand beside the furnace, then use Recovery, Salvage."},true)))
	elif not baking.is_empty():
		if baking["done"] and not fed:
			out.append(finding("gas-ready",IMPROVE,"Collect the baked gas","The load in the furnace is done.","A finished load keeps the hearth from taking the next one.","%s in the tank."%(gas_text(float(baking["gas_kg"])) if float(baking["gas_kg"])>=0.0 else "Its gas"),service.merged({"needs":"Stand beside the furnace."},true)))
	elif not fed:
		out.append(finding("hearth-idle",IMPROVE,"Load the furnace","The hearth is empty.","Sunlight falls on it and heats nothing.","Gas from up to %.0f kg of rock a load."%float(furnace["max_load_kg"]),service.merged({"material":"drilled rock that holds gas","needs":"Stand beside the furnace with the rock on board."},true)))

static func tender_findings(f: Dictionary, out: Array[Dictionary]) -> void:
	var tender: Dictionary=f["tender"]
	if tender.is_empty():
		return
	if not tender["built"]:
		out.append(finding("tender",IMPROVE,"Build a furnace tender","You carry every load to the furnace yourself.","Its own solar panel runs it, so it costs the probe nothing.","Rock is fetched and gas is stored while you are away.",
			{"material":"%.0f kg of drilled rock"%float(tender["build_kg"]),"energy":"%.0f J"%float(tender["build_energy_j"]),"time":"%.0f s"%float(tender["build_seconds"]),"needs":"A furnace that is baking.","blocker":tender["build_blocker"],"control":"furnace_button","trade":"It works one crag at a time."}))
		return
	var jar: float=float(tender["jar_kg"])
	if tender["jar_full"]:
		var bottled: bool=f["salvage"].get("parts",[]).any(func(part): return part["id"]=="gas-bottle" and part["cast"])
		out.append(finding("jar-full",LIMITING,"The gas jar is full","It holds %s of %.0f kg."%[gas_text(jar),float(tender["jar_max_kg"])],"The tender and the furnace have stopped, because the next load has nowhere to go.","The furnace and the tender start again.",
			{"needs":"Stand beside the furnace and collect the gas.","control":"furnace_button","trade":"none, apart from the drive","alternatives":"" if bottled else "Cast the gas bottle, so the jar holds more."}))
	elif not tender["working"]:
		out.append(finding("tender-idle",IMPROVE,"The furnace tender is parked","Nobody brings the furnace rock.","It has %.0f of %.0f kJ in its own battery."%[float(tender["battery_j"])/1000.0,float(tender["battery_max_j"])/1000.0],"Gas is made while you do something else.",
			{"control":"tender_button","needs":"A surveyed crag within %.0f m of the furnace."%float(tender["range_m"]),"trade":"It fills the hearth, so call it home before you melt metal."}))

static func flyer_findings(f: Dictionary, out: Array[Dictionary]) -> void:
	var flyer: Dictionary=f.get("flyer",{})
	if flyer.is_empty():
		if not f.get("flyer_wanted",false):
			return
		for part in f["salvage"].get("parts",[]):
			if part["id"]=="flyer":
				out.append(finding("flyer",IMPROVE,"Cast a flyer","Everything here is found from the ground.","Rock behind a rise stays unknown until you drive there.","A small craft that finds rocks from the air.",
					{"material":"%.0f kg of the wreck's metal"%float(part["metal_kg"]),"energy":"%.0f J"%float(part["energy_j"]),"time":"%.0f s"%float(part["seconds"]),"needs":"Metal from the furnace.","blocker":part["blocker"],"control":"cast_buttons:flyer","trade":"It flies on the same rock gas as you do."}))
		return
	if flyer["ordered"] or not flyer["standing"]:
		return
	var why: String=String(flyer["search_blocker"])
	var gas: float=float(flyer["gas_kg"])
	if gas<=float(flyer["reserve_kg"]):
		out.append(finding("flyer-gas",IMPROVE,"The flyer needs gas","It holds %s and keeps %s to land with."%[gas_text(gas),gas_text(float(flyer["reserve_kg"]))],"It fills up from the furnace jar, and the jar has too little.","The flyer can search again.",
			{"module":"Workers","material":"up to %s of rock gas"%gas_text(float(flyer["gas_max_kg"])),"needs":"Gas in the furnace jar.","trade":"That gas does not go into your own tank."}))
	elif why.is_empty():
		out.append(finding("flyer-idle",IMPROVE,"Send the flyer to search","It stands on its pad with %s of gas."%gas_text(gas),"There is ground nobody has looked at yet.","New rocks on the map.",
			{"module":"Workers","material":"rock gas from its tank","trade":"It uses gas that you could fly on."}))

static func gas_text(kg: float) -> String:
	return "%.0f g"%(1000.0*kg) if kg<1.0 else "%.1f kg"%kg

static func extraction_findings(f: Dictionary, block: Dictionary, out: Array[Dictionary]) -> void:
	var miner: Dictionary=f["miner"]
	if f["bit"].is_empty() and miner.is_empty():
		out.append(finding("bit",NEXT,"Grind a drill bit","The arm can only cut 0.1 kg at a time.","Structures need kilograms of rock.","Each drill pass brings in 0.5 kg.",
			{"material":"one whole hard specimen","energy":"400 J","time":"20 s","needs":"A specimen that did not fracture at 750 N.","trade":"That specimen is used up.","blocker":block.get("bit",""),"control":"bit_button","alternatives":"Keep cutting 0.1 kg samples."}))
	elif not f["bit"].is_empty() and f["cache"].is_empty():
		var rock: Dictionary=f["outcrops"].get(CrashSite.OUTCROP["id"],{})
		if float(rock.get("bulk_stock_kg",0.0))+1e-9<BUILD["cache"]["kg"]:
			out.append(finding("drill",NEXT,"Drill rock for the storage cache","%.1f kg of the %.1f kg needed is drilled."%[float(rock.get("bulk_stock_kg",0.0)),BUILD["cache"]["kg"]],"The cache is the first structure and the others need it.","Rock for the first building.",
				{"energy":"%.0f J a pass"%float(rock.get("drill_energy_j",1500.0)),"time":"%.0f s a pass"%float(rock.get("drill_seconds",60.0)),"blocker":block.get("drill",""),"control":"drill_button","trade":"Drilled rock fills the probe's own storage."}))

static func build_findings(f: Dictionary, block: Dictionary, out: Array[Dictionary]) -> void:
	var cache: Dictionary=f["cache"]
	var station: Dictionary=f["station"]
	if cache.is_empty():
		if not f["bit"].is_empty():
			out.append(finding("cache",NEXT,"Build the storage cache","The probe holds %.1f of %.1f kg itself."%[f["storage_kg"],f["storage_capacity_kg"]],"There is nowhere else to put rock.","Stores 30 kg at the crash site.",
				with_cost("cache",{"needs":"Drilled rock in probe storage.","blocker":block.get("cache",""),"control":"cache_build_button","trade":"The rock stays in the structure."})))
		return
	if station.is_empty():
		out.append(finding("station",NEXT,"Build the research station","Bulk rock cannot be tested or worked.","Bots are assembled at the station.","Test portions from any stored rock, and worker bots.",
			with_cost("station",{"needs":"Rock in the cache.","blocker":block.get("station",""),"control":"station_build_button","trade":"Takes most of an early cache."})))
		return
	if not String(station.get("loose_portion","")).is_empty():
		out.append(finding("portion",IMPROVE,"Bank the test portion","A portion is waiting on the bench.","The bench holds one portion at a time.","Frees the bench and opens its tests.",{"time":"one arm trip"}))
	if f["miner"].is_empty():
		out.append(finding("miner",NEXT,"Build the mining bot","Each drill pass ties up the probe's arm.","Drilling and hauling can run while the probe does something else.","Rock arrives in the cache without the arm.",
			with_cost("miner",{"needs":"Rock in the cache; the bot includes its own drill bit.","blocker":block.get("miner",""),"control":"bot_build_button","trade":"The bot has its own drill bit and charges from the probe.","alternatives":"Keep drilling with the arm.","boost":10})))
	elif f.get("miner2",{}).is_empty() and f["outcrops"].has(CrashSite.SCOUT["next_site"]["id"]):
		out.append(finding("miner2",IMPROVE,"Build the second mining bot","One miner works one outcrop at a time.","Outcrop C is known and has room for another miner.","Two outcrops, or both sides of C, worked at once.",
			with_cost("miner",{"needs":"Rock in the cache; the second miner includes its own drill bit.","blocker":block.get("miner2",""),"control":"bot2_build_button","trade":"Two miners share the charge the probe can give."})))
	if f["scout"].is_empty():
		out.append(finding("scout",NEXT if not f["miner"].is_empty() else IMPROVE,"Build the survey bot","Only rock within reach of the arm is known.","Upgrades need rock that is proven hard.","Finds rock beyond the arm's reach and brings back a core.",
			with_cost("scout",{"needs":"Rock in the cache.","blocker":block.get("scout",""),"control":"scout_build_button","trade":"Charges from the probe."})))
	elif not bool(f["scout"].get("working",false)) and not bool(f["scout"].get("site_found",false)):
		out.append(finding("survey",NEXT,"Send the survey bot","The survey bot is parked and its site is unexplored.","New rock could suit upgrades this rock cannot.","A new outcrop and a 0.5 kg core.",
			{"energy":"%.0f J from its own battery"%float(f["scout"].get("survey_energy_j",0.0)),"time":"%.0f s on site, plus travel"%float(f["scout"].get("survey_seconds",0.0)),"control":"scout_send_button"}))
	if not bool(f["fab"].get("exists",false)):
		out.append(finding("fabricator",NEXT if not f["miner"].is_empty() else IMPROVE,"Build the fabricator","Nothing here can improve a part once it is made.","Repair keeps the machine as it was. Upgrades change it.","Turns proven rock into upgrades.",
			{"material":"%.1f kg of rock"%float(f["fab"].get("build_kg",0.0)),"energy":"%.0f J"%float(f["fab"].get("build_energy_j",0.0)),"time":"%.0f s"%float(f["fab"].get("build_seconds",0.0)),"needs":"Rock in the cache.","blocker":block.get("fabricator",""),"control":"fab_build_button"}))

static func bot_findings(f: Dictionary, out: Array[Dictionary]) -> void:
	var miner: Dictionary=f["miner"]
	var cache: Dictionary=f["cache"]
	if miner.is_empty() or cache.is_empty():
		return
	var rock: String=String(miner["outcrop_id"])
	var room: float=float(cache["capacity_kg"])-float(cache["stored_kg"])
	if room<1.0:
		out.append(finding("cache-full",LIMITING,"The cache is nearly full","%.1f of %.0f kg is stored."%[cache["stored_kg"],cache["capacity_kg"]],"The mining bot stops when it brings more of the rock there is most of. Scarcer rock pushes some of that rock out.","Room for every kind of rock.",
			{"control":"cache_take_button","needs":"Build something with the rock, or take some back.","alternatives":"Raise the cache wall." if not bool(f["fab"].get("cache_wall",false)) else "Park the mining bot."}))
	elif not bool(miner["working"]):
		out.append(finding("miner-idle",IMPROVE,"The mining bot is parked","It is not bringing in rock.","The cache has room for %.1f kg."%room,"About 1 kg a trip without using the arm.",
			{"control":"bot_work_button","trade":"It charges from the probe while it works."}))
	var second: Dictionary=f.get("miner2",{})
	if room>=1.0 and not second.is_empty() and not bool(second["working"]):
		out.append(finding("miner2-idle",IMPROVE,"The second mining bot is parked","It is not bringing in rock.","The cache has room for %.1f kg."%room,"More rock without using the arm.",
			{"control":"bot2_work_button","trade":"It charges from the probe while it works."}))
	var row: Dictionary=f["watched"].get(CrashSite.BOT["id"],{})
	if row.is_empty() or row["total"]<600.0:
		return
	var share: float=row["charging"]/row["total"]
	if charge_limited(f):
		var ways: Array[String]=[]
		if not bit_faced(f):
			ways.append("hard-face its bit, so each pass uses less energy")
		if f["fab"].get("recipes",{}).has("insulated-lead") and not bool(f["fab"].get("insulated_lead",false)):
			ways.append("insulate the charging lead")
		if not f["solar_installed"]:
			ways.append("add a solar collector")
		ways.append("leave the optics off while it charges")
		var starved: bool=row["starved"]>=0.5*row["charging"]
		out.append(finding("miner-charge",LIMITING,"The mining bot spends its time charging","%.0f%% of %.0f watched minutes went on charging."%[100.0*share,row["total"]/60.0],
			"The probe was at its 20 kJ floor for most of that, so it had no charge to give." if starved else "The charging lead gives %.0f W."%float(miner.get("charge_w",0.0)),
			"More of its time goes on drilling.",{"module":"Power" if starved else "Recovery","needs":"Choose one of the ways below.","alternatives":sentence(ways),"trade":"Each way costs rock, energy or view."}))
	if level(f)>=6 and row["kg"]>0.0 and f["outcrops"].has(rock):
		var left: float=float(f["outcrops"][rock]["remaining_kg"])
		var rate: float=row["kg"]/row["total"]
		var other: Dictionary=f["watched"].get(CrashSite.BOT2["id"],{})
		if not other.is_empty() and other["rock"]==rock and other["total"]>=600.0 and bool(second.get("working",false)):
			rate+=other["kg"]/other["total"]
		var hours: float=left/rate/3600.0
		out.append(finding("depletion",LIMITING if left<5.0 else WATCH,"%s has %.1f kg left"%[rock_name(rock).capitalize(),left],"The bot digs faster than new rock comes loose: about 8 kg each day.",
			"At the rate watched so far it lasts about %.1f simulated hours."%hours,"Time to move the miner before it has to wait.",
			{"control":"bot_target_button","needs":"Another known outcrop.","trade":"A farther outcrop means longer trips."}))

## A working miner's bit is not offered for facing, so ask the upgrade list.
static func bit_faced(f: Dictionary) -> bool:
	var bits: Array[String]=[]
	for key in ["miner","miner2"]:
		if not f.get(key,{}).is_empty():
			bits.append(String(f[key].get("drill_bit_lot","")))
	if bits.is_empty():
		bits.append(String(f["bit"]))
	var done: Array=Array(f["fab"].get("upgrades",PackedStringArray()))
	return bits.all(func(bit): return not bit.is_empty() and done.has("hard-faced-bit:"+bit))

static func sentence(ways: Array[String]) -> String:
	var text: String="; ".join(ways)
	return text.left(1).to_upper()+text.substr(1)+"."

static func upgrade_findings(f: Dictionary, block: Dictionary, out: Array[Dictionary]) -> void:
	var fab: Dictionary=f["fab"]
	if not bool(fab.get("exists",false)):
		return
	if not fab.get("rock_proven_hard",{}).values().has(true):
		out.append(finding("prove-hard",NEXT,"Prove a rock hard","The fabricator has no rock it can trust.","It only works rock that survived the 750 N crush.","Opens every fabricator upgrade.",
			{"material":"0.1 kg test portion","needs":"Prepare a portion, bank it, then crush it at 750 N in Research.","blocker":block.get("portion",""),"control":"portion_button","alternatives":"Survey for harder rock if this one fractures."}))
		return
	var done: Dictionary={"cache-wall":bool(fab.get("cache_wall",false)),"hard-faced-bit":bit_faced(f),"insulated-lead":bool(fab.get("insulated_lead",false)),"starboard-arm":bool(fab.get("starboard_arm",false)),"wide-tray":bool(fab.get("wide_tray",false)),"track-rollers":bool(fab.get("track_rollers",false)),
		"scan-mirror":bool(fab.get("scan_mirror",false)),"fine-scan":bool(fab.get("fine_scan",false)),
		"strong-press":bool(fab.get("strong_press",false)),"reaction-cell":bool(fab.get("reaction_cell",false)),"recycler":bool(fab.get("recycler",false)),"sample-changer":bool(fab.get("sample_changer",false))}
	for recipe in fab.get("recipes",{}):
		if bool(done.get(recipe,false)):
			continue
		# A recipe added later still gets advice, from its native cost alone.
		var text: Dictionary=RECIPES.get(recipe,{"title":"Fabricate "+String(recipe).replace("-"," "),"limit":"A fabricator recipe is unused.","gain":"See the recipe in Recovery.","trade":"The rock used is gone.","control":""})
		var c: Dictionary=fab["recipes"][recipe]
		var urgent: bool=(recipe=="cache-wall" and float(f["cache"].get("capacity_kg",0.0))-float(f["cache"].get("stored_kg",0.0))<1.0) or (bool(text.get("saves_charge",false)) and charge_limited(f))
		out.append(finding("upgrade:"+recipe,LIMITING if urgent else IMPROVE,text["title"],text["limit"],"It answers a limit Fix_It has measured." if urgent else "Nothing is waiting on it yet.",text["gain"],
			{"material":"%.1f kg of proven rock"%float(c["rock_kg"]),"energy":"%.0f J"%float(c["energy_j"]),"time":"%.0f s"%float(c["seconds"]),"needs":"Proven rock in the cache.","trade":text["trade"],"blocker":block.get(recipe,""),"control":text["control"],"boost":0 if urgent else 10}))

# -------------------------------------------------------------------- words
static func detail_text(item: Dictionary) -> String:
	var lines: Array[String]=["%s  [%s]"%[item["title"],"DEFERRED" if item["deferred"] else item["severity"]],"",
		"LIMIT: "+item["limit"],"WHY NOW: "+item["why"],"GAIN: "+item["gain"],""]
	if [item["material"],item["energy"],item["time"]]!=["none","none","none"]:
		lines.append("Material: %s | Energy: %s | Time: %s"%[item["material"],item["energy"],item["time"]])
	if not String(item["needs"]).is_empty():
		lines.append("Needs: "+item["needs"])
	if item["trade"]!="none known":
		lines.append("Trade-off: "+item["trade"])
	if not String(item["alternatives"]).is_empty():
		lines.append("Other ways: "+item["alternatives"])
	if not String(item["blocker"]).is_empty():
		lines.append_array(["","WAITING ON: "+item["blocker"]])
	return "\n".join(lines)

static func version_text(f: Dictionary) -> String:
	var at: int=level(f)
	var now: Dictionary=VERSIONS[at]
	var text: String="FIX_IT %s // %s\n%s"%[now["version"],String(now["name"]).to_upper(),now["gains"]]
	if at+1<VERSIONS.size():
		var next: Dictionary=VERSIONS[at+1]
		text+="\nGrows into %s %s: %s %s"%[next["version"],next["name"],next["earn"],next["gains"]]
	else:
		text+="\n"+FUTURE
	return text

## What has been built, oldest first, from native build times. Survives saves.
static func history_text(f: Dictionary) -> String:
	var rows: Array=[]
	for pair in [["cache","Storage cache built"],["station","Research station built"],["miner","Mining bot built"],["miner2","Second mining bot built"],["scout","Survey bot built"],["fab","Fabricator built"]]:
		var info: Dictionary=f.get(pair[0],{})
		if info.is_empty() or (pair[0]=="fab" and not bool(info.get("exists",false))):
			continue
		rows.append([int(info["built_tick"]),pair[1]])
	rows.sort_custom(func(a,b): return a[0]<b[0])
	var lines: Array[String]=["REPAIR LOG  "+ORIGIN]
	for row in rows:
		lines.append("%.1f simulated h: %s"%[float(row[0])/3600000000.0,row[1]])
	for upgrade in f.get("fab",{}).get("upgrades",PackedStringArray()):
		var parts: PackedStringArray=String(upgrade).split(":",true,1)
		lines.append("Upgrade: "+parts[0].replace("-"," ")+(" (%s)"%Plain.lot(parts[1]) if parts.size()>1 else ""))
	if lines.size()==1:
		lines.append("Nothing built yet.")
	return "\n".join(lines)

static func watch_text(f: Dictionary) -> String:
	if level(f)<5:
		return ""
	var lines: Array[String]=["BOTS AT WORK (watched this session)"]
	for pair in [[CrashSite.BOT["id"],"Mining bot"],[CrashSite.BOT2["id"],"Second mining bot"],[CrashSite.SCOUT["id"],"Survey bot"]]:
		var row: Dictionary=f["watched"].get(pair[0],{})
		if row.is_empty() or row["total"]<60.0:
			continue
		var t: float=row["total"]
		lines.append("%s, %.0f min: charging %.0f%%, travelling %.0f%%, %s %.0f%%, unloading %.0f%%."%[pair[1],t/60.0,100.0*row["charging"]/t,100.0*row["moving"]/t,"surveying" if pair[0]==CrashSite.SCOUT["id"] else "drilling",100.0*row["working"]/t,100.0*row["unloading"]/t])
	if lines.size()==1:
		lines.append("Not enough watched work yet.")
	return "\n".join(lines)
