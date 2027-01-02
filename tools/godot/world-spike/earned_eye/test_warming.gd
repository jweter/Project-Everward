extends "res://earned_eye/test_growing.gd"
## Warming Mk I in the game (docs/WARMING_MK1.md): on a cold, dry world the card leads from the first
## breath of thin air to six mills; the world tips over, its ice melts, and what was learned on the
## living world grows there. The mills are drawn, saved, and go on while nobody is there.

func mills() -> Dictionary:
	return eye.sim.get_mills()

func warm() -> Dictionary:
	return eye.sim.get_new_world(int(info()["at"]))["warm"]

func run() -> void:
	sort = "rust"
	var at := arrive(func(_at): return 0)
	check(view.on_ground() and not mills().is_empty() and not view.over.warm_bar.visible and not view.over.bar.visible, "a cold world, and nothing is said about warming before it was asked what it is made of")
	press(KEY_B)
	check("find out" in view.said, "a try says so: " + view.said)
	check(not here()["can"], "nothing could grow here")
	taught([true, true, true, true])
	var cold := float(eye.sim.get_new_world(at)["mean_c"])
	check(cold < -35.0, "it is cold: %.0f" % cold)
	follow(func(): return float(info()["readings"]["deep"]) >= 1.0, 300.0, "the card leads to what lies under the ground")
	wait(0.5)
	check(view.over.warm_bar.visible and "ice" in str(view.heat.next()), "and then it speaks of mills: " + str(view.heat.next()))
	follow(func(): return int(warm()["mills"]) >= 1, 200.0, "the first mill stands")
	press(KEY_B)
	check("near another" in view.said, "two do not stand side by side: " + view.said)
	check(int(Steps.read(eye)["mill"]["n"]) == 1, "it counts as a win")
	check(view.land.mills.size() == 1, "it is there to be seen")
	again("with one mill")
	follow(func(): return int(warm()["mills"]) >= 3, 900.0, "two more stand")
	check(float(warm()["freed"]) < 0.3 and not warm()["open"], "three are too few to tip it over")
	follow(func(): return int(warm()["mills"]) >= 6, 1500.0, "six stand")
	wait(0.5)
	check(view.land.mills.size() == 6 and not view.key_list().is_empty(), "all six are drawn")
	again("with six mills")
	var sky_then: Vector3 = view.land.looks["zenith"]
	follow(func(): return warm()["open"], 900.0, "the ice melts")
	check(float(eye.sim.get_new_world(at)["mean_c"]) > -4.0 and float(eye.sim.get_new_world(at)["air_bar"]) > float(warm()["cold_bar"]) + 0.2, "it is warm and the air is thicker: %.0f" % float(eye.sim.get_new_world(at)["mean_c"]))
	wait(1.0)
	check(int(Steps.read(eye)["thaw"]["n"]) == 1 and view.known.any(func(n): return n[0] == "Water"), "a win, and a note")
	check(view.land.looks["zenith"] != sky_then and view.land.growth != null, "the sky has changed, and the ground is ready to be drawn green")
	check(here()["can"], "something could grow here now")
	again("thawed")
	tend(func(): return here()["lifeless"], 600.0, "the ground is asked whether anything lives there")
	check(view.over.bar.visible and not view.over.warm_bar.visible, "the field takes the place of the thermometer")
	tend(func(): return patches(0) >= 9, 600.0, "a first crust")
	tend(func(): return patches(1) >= 9, 1200.0, "and moss")
	again("with moss on a cold world")
	var green := int(here()["green"])
	var thaw := float(warm()["thaw"])
	press(KEY_V)
	wait(0.5)
	check(view.choosing() and eye.sim.cross_to_new_world(at), "home it goes")
	for i in range(900):
		eye.sim.advance_ticks(20000000)
		if i % 90 == 0 and info()["home"] and int(eye.sim.get_growth(at, 0)["green"]) > green + 20:
			break
	check(info()["home"] and int(eye.sim.get_growth(at, 0)["green"]) > green + 20 and float(eye.sim.get_new_world(at)["warm"]["thaw"]) > thaw + 0.1, "the mills go on, and so does the green, with nobody there")
	again("at home with a warm world far away")
	print("WARMING_DONE %d checks, %d failures; %.0f °C, then %.0f; %.0f s on screen" % [checks, failures, cold, float(eye.sim.get_new_world(at)["mean_c"]), clock])
	eye.queue_free()
	await process_frame
	quit(1 if failures > 0 else 0)

## Does what the card says about this place, whatever it is.
func follow(done: Callable, most: float, what: String) -> void:
	var from := clock
	while not done.call() and clock - from < most:
		if view.fast:
			wait(0.5)
			continue
		var step: Array = view.guide.next()
		var told := String(step[1])
		if "press B for" in told:
			drive(mills()["next"], 1.0)
		elif told.begins_with("press B"):
			still()
			press(KEY_B)
			wait(0.1)
		elif told.begins_with("press N"):
			still()
			eye.sim.name_new_world(int(info()["at"]), "Ember Two")
			wait(0.1)
		elif told.begins_with("drive") and "hold still" in told:
			var p: Vector3 = view.standing()
			if Vector2(p.x, p.z).length() > float(info()["deep_m"]) + 3.0:
				still()
				wait(0.5)
			else:
				drive(Vector2(p.x, p.z).normalized()*200.0 if Vector2(p.x, p.z).length() > 8.0 else Vector2(200, 40), 1.0)
		elif told == "hold still for a moment":
			still()
			wait(0.5)
		else:          # what there is to look at can wait; the parts of a mill cannot be hurried
			still()
			press(KEY_T)
			wait(0.5)
	still()
	check(done.call(), "%s, within %.0f s. The card: %s. %s" % [what, most, view.guide.next(), mills().get("why", "")])
	print("  %s after %.0f s. %.0f °C, %s" % [what, clock, float(eye.sim.get_new_world(int(info()["at"]))["mean_c"]), view.heat.state()])

## Ninety metres from the last sample, and another way round whenever the ground does not let it through.
func next_sample(_had: int) -> Vector2:
	var all: Array = here()["sampled"]
	var from: Vector2 = all[-1] if not all.is_empty() else Vector2.ZERO
	var way := from.angle() + 0.9*int(clock/40.0)
	var to := from + Vector2.from_angle(way)*95.0
	return to if all.all(func(one): return to.distance_to(one) > 85.0) and to.length() < 420.0 else from + Vector2.from_angle(way + PI)*95.0
