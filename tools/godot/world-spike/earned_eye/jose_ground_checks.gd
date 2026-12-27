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
	results.append({"name":"José turns toward a stop when it is off the drive line","ok":Jose.decide(ctx({"x":0.0,"y":0.1,"dest_x":0.1}))["action"]=="turn" and is_equal_approx(Jose.decide(ctx({"x":0.0,"y":0.1,"dest_x":0.1}))["heading"],-45.0)})
	results.append({"name":"José backs in rather than turning past a quarter turn","ok":is_equal_approx(Jose.course(-0.1,0.1),45.0) and is_equal_approx(absf(Jose.course(0.0,0.1)),90.0) and Jose.course(0.3,0.0)==0.0})
	results.append({"name":"José drives once it faces the stop, and squares up before calling it arrived","ok":Jose.decide(ctx({"x":0.0,"y":0.1,"dest_x":0.1,"heading":-45.0}))["action"]=="pulse" and Jose.decide(ctx({"x":0.178,"heading":-45.0}))["action"]=="turn" and Jose.decide(ctx({"x":0.178,"heading":-45.0}))["heading"]==0.0})
	results.append({"name":"José counts turning as progress and stops when a turn is blocked","ok":Jose.decide(ctx({"heading":30.0,"pulses":1,"last_progress_m":0.0,"last_turn_deg":14.0}))["action"]=="turn" and Jose.decide(ctx({"heading":30.0,"pulses":1,"last_progress_m":0.0,"last_turn_deg":0.0}))["action"]=="stop"})
	results.append({"name":"José preview is honest about turning","ok":Jose.preview(0.0,0.0,0.3,20.0).contains("squares up") and Jose.preview(0.0,0.0,0.0,20.0)!="You are here."})
	results.append({"name":"José header shows who has the wheel","ok":Jose.header(true,"Crash site").begins_with("JOSÉ TAKE THE WHEEL // ENGAGED // Crash site") and Jose.header(false,"").contains("engage")})
	var roam := func(over: Dictionary) -> Dictionary:
		var c := {"here":Vector2.ZERO,"to":Vector2(10,0),"heading":0.0,"energy_j":50000.0,"floor_j":13000.0}
		c.merge(over, true)
		return Jose.roam(c)
	results.append({"name":"José drives across the basin when he faces the place","ok":roam.call({})["action"]=="drive" and roam.call({})["throttle"]==1})
	results.append({"name":"José brakes, then turns, when he is off course","ok":roam.call({"heading":40.0,"driving":true})["action"]=="brake" and roam.call({"heading":40.0})["action"]=="turn" and is_zero_approx(roam.call({"heading":40.0})["heading"])})
	results.append({"name":"José backs up a little rather than turning round","ok":roam.call({"to":Vector2(-0.4,0)})["throttle"]==-1 and roam.call({"to":Vector2(-4,0)})["action"]=="turn"})
	results.append({"name":"José turns the arm's side to the rock before he calls it arrived","ok":roam.call({"to":Vector2(0.1,0),"face":152.0})["action"]=="turn" and is_equal_approx(roam.call({"to":Vector2(0.1,0),"face":152.0})["heading"],152.0) and roam.call({"to":Vector2(0.1,0),"face":152.0,"driving":true})["action"]=="brake" and roam.call({"to":Vector2(0.1,0),"face":152.0,"heading":152.4})["action"]=="arrived"})
	results.append({"name":"José gives the wheel back when stuck or low on power","ok":roam.call({"stuck_s":30.0})["action"]=="stop" and roam.call({"energy_j":12500.0})["action"]=="stop"})
	return results
