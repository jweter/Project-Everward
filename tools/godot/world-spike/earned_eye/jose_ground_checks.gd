extends RefCounted
## Pure checks for José Take the Wheel (ground slice).
const Jose = preload("res://earned_eye/jose_ground.gd")

static func ctx(over: Dictionary) -> Dictionary:
	var c := {"x":0.0,"dest_x":0.178,"trial_active":false,"blocker":"","energy_j":50000.0,"critical_j":12000.0,"pulses":0,"last_progress_m":1.0}
	c.merge(over, true)
	return c

static func verify() -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	results.append({"name":"José pulses toward a reachable destination","ok":Jose.decide(ctx({}))["action"]=="pulse" and Jose.decide(ctx({}))["reason"].contains("+X")})
	results.append({"name":"José drives -X when the destination is behind","ok":Jose.decide(ctx({"x":0.178,"dest_x":0.0}))["reason"].contains("-X")})
	results.append({"name":"José waits while a pulse is running and arrives inside tolerance","ok":Jose.decide(ctx({"trial_active":true}))["action"]=="wait" and Jose.decide(ctx({"x":0.165}))["action"]=="arrived"})
	results.append({"name":"José stows arms itself but stops on any other native blocker","ok":Jose.decide(ctx({"blocker":"Stow both arms"}))["action"]=="stow" and Jose.decide(ctx({"blocker":"Finish active work"}))["action"]=="stop" and Jose.decide(ctx({"blocker":"Finish active work"}))["reason"].contains("Finish active work")})
	results.append({"name":"José refuses a pulse that would breach the critical reserve","ok":Jose.decide(ctx({"energy_j":12300.0}))["action"]=="stop" and Jose.decide(ctx({"energy_j":12500.0}))["action"]=="pulse"})
	results.append({"name":"José gives up on no progress or too many pulses","ok":Jose.decide(ctx({"pulses":1,"last_progress_m":0.0}))["action"]=="stop" and Jose.decide(ctx({"pulses":Jose.MAX_PULSES}))["action"]=="stop" and Jose.decide(ctx({"pulses":2,"last_progress_m":0.15}))["action"]=="pulse"})
	results.append({"name":"José preview gives distance, direction and the 400 J pulse cost","ok":Jose.preview(0.0,0.178).begins_with("0.178 m +X.") and Jose.preview(0.0,0.178).contains("400 J each") and Jose.preview(0.17,0.178)=="You are here."})
	results.append({"name":"José header shows who has the wheel","ok":Jose.header(true,"Crash site").begins_with("JOSÉ TAKE THE WHEEL // ENGAGED // Crash site") and Jose.header(false,"").contains("engage")})
	return results
