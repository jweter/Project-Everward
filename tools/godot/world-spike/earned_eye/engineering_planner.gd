extends RefCounted
## Read-only planning. Scores rank investigation opportunities, not build permission.
static func known_number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value)) and float(value) >= 0.0

static func project(id: String, title: String, score: int, why: String, requirements: String, state: String) -> Dictionary:
	return {"id": id, "title": title, "score": score, "why": why, "requirements": requirements, "state": state}

static func recommend(s: Dictionary) -> Array[Dictionary]:
	var online := bool(s.get("eye_online", false))
	var ready := bool(s.get("ready", false))
	var energy: Variant = s.get("energy_j")
	var health: Dictionary = s.get("integrity", {})
	var sensors: Variant = health.get("sensors")
	var cpu: Variant = health.get("computation")
	var delta: Variant = s.get("energy_delta_j")
	var draining := known_number(energy) and (delta is float or delta is int) and is_finite(float(delta)) and float(delta) < -0.001
	var result: Array[Dictionary] = []
	var eye_state := "DIAGNOSE"
	if online:
		eye_state = "OPERATING"
	elif ready and known_number(energy) and float(energy) > 0.0 and known_number(sensors) and float(sensors) > 0.0 and known_number(cpu) and float(cpu) > 0.0:
		eye_state = "POWER TEST AVAILABLE"
	result.append(project("optics", "Optical head recovery", 25 if online else 100,
		"Live camera feed available; investigate future upgrades." if online else "No visual feed. Test the surviving optical head before assuming it is functional.",
		"Existing optical head, usable CPU, native sensor power. Camera construction/repair not yet implemented.", eye_state))
	result.append(project("battery", "Additional battery", 85 if draining else 55,
		"Stored energy fell during the last observed interval. Investigate endurance; extra storage alone cannot fix an energy deficit." if draining else "Assess energy storage endurance. Capacity and cell chemistry are not yet known.",
		"Cell materials, conductors, fabrication, installation and a validated capacity model. No recipe available.", "RESEARCH REQUIRED"))
	result.append(project("solar", "Solar collector extension", 90 if draining else 50,
		"Observed net energy loss suggests investigating generation as well as storage; actual solar fragment output is unverified." if draining else "Investigate the surviving solar fragment and ways to increase charging.",
		"Measured illumination and collector output, photovoltaic material, wiring and fabrication.", "RESEARCH REQUIRED"))
	result.append(project("arm", "Manipulator recovery", 70 if online else 45,
		"Restore physical interaction to retrieve and assemble materials.",
		"Actuator diagnostics, control, power, reachable materials. No stationary-slice arm command yet.", "DIAGNOSE"))
	result.append(project("acoustics", "Vibration sensor", 30,
		"Investigate structural vibrations and mechanical faults; acoustic sensing is not available in this slice.",
		"Transducer, electronics, processing software and fabrication.", "RESEARCH REQUIRED"))
	result.append(project("propulsion", "First thruster", 10,
		"Mobility requires construction of missing propulsion hardware.",
		"Manufacturing, energy source, propulsion research and verified construction. No engine at startup.", "PREREQUISITES MISSING"))
	result.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return int(a["score"]) > int(b["score"]) if a["score"] != b["score"] else String(a["id"]) < String(b["id"]))
	return result
