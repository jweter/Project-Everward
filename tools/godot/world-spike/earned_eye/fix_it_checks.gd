extends RefCounted
## Pure checks for the Fix_It program: made-up machines, no simulation.
const Program = preload("res://earned_eye/fix_it_program.gd")
const CrashSite = preload("res://earned_eye/crash_site.gd")

static func machine(extra: Dictionary={}) -> Dictionary:
	var f: Dictionary={"ready":true,"watched":{},"power":{"critical":false,"net_w":10.0,"load_w":50.0,"generation_w":60.0,"reserve_j":60000.0,"capacity_j":120000.0},
		"energy_j":60000.0,"cpu_on":true,"online":true,"storage_kg":1.0,"storage_capacity_kg":10.0,"banked":2,"tested":2,"bit":"","bit_lot":"","cache":{},"station":{},
		"miner":{},"scout":{},"fab":{"exists":false,"upgrades":PackedStringArray(),"rock_proven_hard":{},"recipes":{}},"outcrops":{},"drilled_kg":0.0,"blockers":{},"solar_installed":true}
	f.merge(extra,true)
	return f

static func industrial(charging: float, remaining: float) -> Dictionary:
	var a: String=CrashSite.OUTCROP["id"]
	return machine({"cache":{"capacity_kg":45.0,"stored_kg":10.0},"station":{"loose_portion":""},
		"miner":{"working":true,"state":"docked","outcrop_id":a,"drill_bit_lot":"hard","charge_w":40.0},"scout":{"working":false,"site_found":true},
		"fab":{"exists":true,"upgrades":PackedStringArray(["cache-wall"]),"cache_wall":true,"facing_bit":"","facing_bit_hard_faced":false,"rock_proven_hard":{a:true},
			"recipes":{"cache-wall":{"rock_kg":2.0,"energy_j":2500.0,"seconds":60.0},"hard-faced-bit":{"rock_kg":1.0,"energy_j":2000.0,"seconds":60.0},"future-part":{"rock_kg":3.0,"energy_j":100.0,"seconds":10.0}}},
		"outcrops":{a:{"remaining_kg":remaining}},
		"watched":{CrashSite.BOT["id"]:{"total":1000.0,"charging":charging,"starved":0.0,"moving":0.0,"working":1000.0-charging,"unloading":0.0,"kg":2.0,"rock":a}}})

static func ids(f: Dictionary, deferred: Dictionary={}) -> Array:
	return Program.evaluate(f,deferred).map(func(item): return item["id"])

static func verify() -> Array[Dictionary]:
	var out: Array[Dictionary]=[]
	var critical:=machine({"banked":0,"tested":0})
	critical["power"]["critical"]=true
	out.append({"name":"Fix_It puts survival first and it cannot be set aside","ok":ids(critical,{"reserve":true})[0]=="reserve"})
	out.append({"name":"Fix_It says nothing before the computer starts","ok":Program.evaluate({"ready":false}).is_empty() and Program.level({"ready":false})==0})
	out.append({"name":"Fix_It with no computer only watches power","ok":ids(machine({"cpu_on":false}))==["cpu"]})
	out.append({"name":"Fix_It blind advises the eye and claims nothing about the site","ok":ids(machine({"online":false}))==["optics"]})
	out.append({"name":"Fix_It versions need every earlier step","ok":Program.level(machine({"tested":0,"cache":{"stored_kg":0.0}}))==1 and Program.level(machine())==2 and Program.level(industrial(0.0,30.0))==6})
	var slow:=industrial(600.0,30.0)
	var fast:=industrial(100.0,30.0)
	out.append({"name":"Fix_It names charging as the limit only when it was measured","ok":ids(slow).has("miner-charge") and not ids(fast).has("miner-charge")})
	out.append({"name":"Fix_It raises an upgrade that answers a measured limit","ok":ids(slow).find("upgrade:hard-faced-bit")<ids(slow).find("upgrade:future-part") and Program.evaluate(slow).filter(func(i): return i["id"]=="upgrade:hard-faced-bit")[0]["severity"]==Program.LIMITING})
	var faced:=industrial(600.0,30.0)
	faced["fab"]["upgrades"]=PackedStringArray(["cache-wall","hard-faced-bit:hard"])
	out.append({"name":"Fix_It does not advise facing a working miner's faced bit","ok":not ids(faced).has("upgrade:hard-faced-bit")})
	out.append({"name":"Fix_It advises recipes it has no words for","ok":ids(fast).has("upgrade:future-part")})
	# 2 kg in 1000 s, 4 kg left: 2000 s, 0.6 h.
	var dry: Array=Program.evaluate(industrial(100.0,4.0)).filter(func(i): return i["id"]=="depletion")
	out.append({"name":"Fix_It forecasts depletion from the watched rate","ok":dry.size()==1 and dry[0]["severity"]==Program.LIMITING and String(dry[0]["why"]).contains("0.6 simulated hours")})
	# A second miner on the same rock at the same rate halves the forecast.
	var pair:=industrial(100.0,4.0)
	pair["miner2"]={"working":true,"drill_bit_lot":"other"}
	pair["watched"][CrashSite.BOT2["id"]]=pair["watched"][CrashSite.BOT["id"]].duplicate()
	pair["fab"]["upgrades"]=PackedStringArray(["hard-faced-bit:hard"])
	var sooner: Array=Program.evaluate(pair).filter(func(i): return i["id"]=="depletion")
	out.append({"name":"Fix_It counts both miners in the forecast and in bit facing","ok":String(sooner[0]["why"]).contains("0.3 simulated hours") and ids(pair).has("upgrade:hard-faced-bit") and Program.watch_text(pair).contains("Second mining bot, 17 min")})
	pair["miner2"]={}
	pair["outcrops"][CrashSite.SCOUT["next_site"]["id"]]={"remaining_kg":40.0}
	out.append({"name":"Fix_It offers a second miner once outcrop C is known","ok":ids(pair).has("miner2") and not ids(slow).has("miner2")})
	var full:=industrial(100.0,30.0)
	full["cache"]["stored_kg"]=44.5
	out.append({"name":"Fix_It reports a cache with no room","ok":ids(full).has("cache-full")})
	var complete:=true
	for f in [critical,machine(),machine({"bit":"hard"}),slow,full]:
		for item in Program.evaluate(f):
			for field in ["title","limit","why","gain","material","energy","time","trade","module"]:
				complete=complete and not String(item[field]).is_empty()
	out.append({"name":"Fix_It advice always states limit, reason, gain, cost and trade-off","ok":complete})
	return out
