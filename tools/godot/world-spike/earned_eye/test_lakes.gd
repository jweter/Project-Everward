extends "res://earned_eye/test_seas.gd"
## Lakes Mk I in the game (docs/LAKES_MK1.md): on a cold world that six mills have warmed, meltwater
## fills the low ground before the player's eyes. The rover is not drowned, the diver waits until the
## water lies still, and then a dead lake is brought to life like a sea.
const PLACE := 2             # the craters of this save's cold world; in its canyon stands a house

func mills() -> Dictionary:
	return eye.sim.get_mills()

func warm() -> Dictionary:
	return eye.sim.get_new_world(int(info()["at"]))["warm"]

func high(at: Vector2) -> float:
	return eye.sim.get_new_ground(PackedVector2Array([at]))[0]

func run() -> void:
	sort = "rust"
	var at := arrive(func(_at): return PLACE)
	check(eye.sim.get_new_ground_facts()["basin"] and not here()["can"] and here()["lake"] == false, "low ground, and no water in it")
	taught([true, true, true, true])
	for i in range(2000):
		if Vector2(info()["rover"].x, info()["rover"].z).length() > float(info()["deep_m"]) + 3.0:
			break
		drive(Vector2(200, 40), 1.0)
	still()
	wait(20.0)
	check(float(info()["readings"]["deep"]) >= 1.0, "the deep is read")
	var from := clock
	while int(warm()["mills"]) < 6 and clock - from < 2500.0:
		var m := mills()
		if int(m["sets"]) < 1:
			still()
			press(KEY_T)
			wait(0.5)
		elif String(m["why"]) == "":
			still()
			press(KEY_B)
			wait(0.2)
		else:
			drive(m["next"], 1.0)
	still()
	check(int(warm()["mills"]) == 6, "six mills stand")
	check(mills()["at"].all(func(p): return high(p) >= 0.5), "none of them where the water will come")
	# The rover goes down as far as it can get towards the low ground.
	var low := Vector2(info()["rover"].x, info()["rover"].z)
	for k in range(47*47):
		var p := Vector2((k % 47 - 23)*20.0, (k/47 - 23)*20.0)
		if p.length() < 430.0 and high(p) < -4.0 and p.distance_to(Vector2(info()["rover"].x, info()["rover"].z)) < low.distance_to(Vector2(info()["rover"].x, info()["rover"].z)) + (1.0e6 if high(low) >= -4.0 else 0.0):
			low = p
	for i in range(3000):
		if info()["rover"].y < -3.0:
			break
		drive(low, 1.0)
	still()
	print("  the rover waits at %.1f m" % info()["rover"].y)
	var was: Vector3 = info()["rover"]
	again("before the ice melts")
	view.fast = false
	while not warm()["open"]:
		eye.sim.advance_ticks(20000000)
	settle()
	ashore()
	wait(0.3)
	check(info()["rover"].y >= 0.0, "the rover is not in the water: %.1f m, it was at %.1f m" % [info()["rover"].y, was.y])
	check(view.land.ground["sea"] and view.land.water != null and view.land.level < -3.0, "the water begins at the bottom: %.1f m" % view.land.level)
	check("low ground" in str(view.heat.waits()) and here()["rising"] and not info()["can_dive"], "and the card says so: " + str(view.heat.waits()))
	press(KEY_X)
	check(not view.diving(), "nobody dives yet: " + view.said)
	var before: float = view.land.level
	for i in range(30):
		eye.sim.advance_ticks(60000000)
		wait(0.3)
	check(view.land.level > before + 1.0, "it rises: %.1f m, then %.1f m" % [before, view.land.level])
	again("half full")
	ashore()
	wait(0.3)
	check(here()["rising"] and view.land.level < -0.05, "a loaded save goes on from there: %.1f m" % view.land.level)
	for i in range(90):
		eye.sim.advance_ticks(60000000)
		wait(0.2)
	wait(12.0)
	check(here()["can"] and info()["can_dive"] and absf(view.land.level) < 0.05, "it lies still: %.2f m" % view.land.level)
	check(int(Steps.read(eye)["first-lake"]["n"]) == 1 and view.known.any(func(n): return n[0] == "The low ground"), "a win, and a note")
	check("lake" in str(view.tide.calls()), "the card tells of the diver: " + str(view.tide.calls()))
	again("with a lake")
	ashore()
	press(KEY_X)
	wait(1.0)
	check(view.diving() and view.camera.position.y < -0.5, "X goes under water")
	check(view.over.sea_bar.visible and not view.over.warm_bar.visible, "one list at a time under water, not the warming card over it")
	tend(func(): return here()["lifeless"], 900.0, "three samples say that the lake is empty")
	tend(func(): return patches(0) >= 14, 600.0, "iron")
	tend(func(): return patches(1) >= 9, 600.0, "and plankton")
	tend(func(): return int(here()["green"]) >= 12, 1500.0, "and the lake turns green")
	again("with a green lake")
	press(KEY_X)
	wait(0.5)
	press(KEY_V)
	wait(0.5)
	check(view.choosing() and float(eye.sim.get_new_world(at)["sea_share"]) > 0.05, "from orbit there are seas on it now")
	again("seen from orbit")
	print("LAKES_DONE %d checks, %d failures; %.0f s on screen" % [checks, failures, clock])
	eye.queue_free()
	await process_frame
	quit(1 if failures > 0 else 0)
