extends RefCounted
## Synthetic read-only observations. Native admission and debit are tested separately.
const Preview=preload("res://earned_eye/research_energy_preview.gd")

static func verify() -> Array[Dictionary]:
	var results: Array[Dictionary]=[]
	var power: Dictionary={"reserve_j":50000.0,"capacity_j":120000.0,"critical_reserve_j":12000.0,"critical":false,"generation_w":30.0,"load_w":50.0,"net_w":-20.0,"seconds_at_current_load":2500.0}
	var q: Dictionary={"id":"install_drive","state":"ready","work_j":400.0}
	var prior: Dictionary=power.duplicate(true)
	var text:=Preview.describe(power,q,false)
	results.append({"name":"energy advisory shows actual reserve, generation, draw and conditional endurance","ok":text.contains("50.00 / 120.00 kJ") and text.contains("30.0 / draw 50.0 W") and text.contains("net -20.0 W") and text.contains("41.7 min")})
	results.append({"name":"fixed native work projects remaining reserve with explicit uncertainty","ok":text.contains("400 J") and text.contains("49.60 kJ after work alone") and text.contains("Excludes ongoing load/solar") and text.contains("Native readiness still applies") and power==prior})
	power["reserve_j"]=399.0
	power["critical"]=true
	q["state"]="blocked"
	text=Preview.describe(power,q,false)
	results.append({"name":"insufficient reserve gives exact shortfall not permission to run","ok":text.contains("short 1.0 J") and text.contains("Recharge first") and not text.contains("after work alone")})
	power["reserve_j"]=400.0
	text=Preview.describe(power,q,false)
	results.append({"name":"exact work reserve reaches critical and warns despite affordable debit","ok":text.contains("0.00 kJ after work alone") and text.contains("Would reach critical")})
	power.merge({"reserve_j":240400.0,"capacity_j":2400000.0,"critical_reserve_j":240000.0,"critical":false,"generation_w":30.0,"load_w":0.0,"net_w":30.0},true)
	power.erase("seconds_at_current_load")
	text=Preview.describe(power,q,false)
	results.append({"name":"expanded battery threshold follows native capacity and charging does not imply depletion ETA","ok":text.contains("Critical at 240.00 kJ") and text.contains("Would reach critical") and not text.contains("min to empty")})
	results.append({"name":"active job does not advertise another work debit","ok":Preview.describe(power,q,true).contains("Process active") and not Preview.describe(power,q,true).contains("400 J")})
	q["state"]="investigated"
	results.append({"name":"completed research does not promise repeat work","ok":not Preview.describe(power,q,false).contains("400 J")})
	q={"id":"refine","state":"ready"}
	results.append({"name":"variable heat refuses invented estimate","ok":Preview.describe(power,q,false).contains("Total heating work unknown") and not Preview.describe(power,q,false).contains("after work alone")})
	return results
