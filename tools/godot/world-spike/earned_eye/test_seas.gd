extends "res://earned_eye/test_growing.gd"
## Seas Mk I in the game (docs/SEAS_MK1.md): from the rover into the diver, three samples of an empty
## sea, and then what the card says until swimmers keep it going by themselves. What went into the
## water is drawn, saved, seen from orbit, and too much of it rots.

func here() -> Dictionary:
	return eye.sim.get_sea_here()

func patches(k: int) -> int:
	return view.tide.patches(k)

func words() -> RefCounted:
	return view.tide

func next_place(k: int) -> PackedVector2Array:
	return eye.sim.get_sea_next(k)

## The nearest water of some depth that is far enough from every sample.
func next_sample(_had: int) -> Vector2:
	var field: PackedByteArray = view.sea_field()
	var at: Vector3 = view.standing()
	var here_ := Vector2(at.x, at.z)
	var best := Vector2(1.0e9, 0)
	for k in range(47*47):
		var p := Vector2((k % 47 - 23)*20.0, (k/47 - 23)*20.0)
		if field[k*8 + 7] == 1 and field[k*8 + 6] > 25 and here()["sampled"].all(func(s): return s.distance_to(p) > 85.0) and p.distance_to(here_) < best.distance_to(here_):
			best = p
	return best

func run() -> void:
	var at := arrive(func(w): return [0, 1, 2].filter(func(k): return eye.sim.get_sea(w, k)["can"])[0])
	check(here()["can"] and info()["can_dive"] and not view.diving(), "there is a sea beside the lander")
	check(view.tide.calls().is_empty(), "nobody is sent into the water before they know anything about it")
	taught([true, true, true, true])
	check("X" in str(view.tide.calls()), "who has read the living sea is told of the diver: " + str(view.tide.calls()))
	check(view.over.bar.visible and not view.over.sea_bar.visible, "on land the list is that of the land")
	press(KEY_1)
	check(not here()["sown"], "a number on land puts nothing into the water")
	press(KEY_X)
	wait(1.0)
	check(view.diving() and view.camera.position.y < -0.5 and not view.over.bar.visible and view.over.sea_bar.visible, "X goes under water: " + str(view.camera.position))
	check("DIVER" in view.phase() and view.key_list().any(func(k): return k[0] == "R F"), "the line at the top says so: " + view.phase())
	check(view.land.rover_body != null and view.land.rover_body.visible, "the rover can be seen from outside")
	press(KEY_1)
	check("nothing lives in the water" in view.said, "nothing goes in before the water was read: " + view.said)
	# Down and up by the keys, and never through the floor.
	var high: float = info()["diver"].y
	press(KEY_F)
	wait(6.0)
	press(KEY_F, false)
	check(info()["diver"].y < high - 0.5 and info()["diver"].y > -float(info()["water_m"]), "F goes down to the floor: %.1f of %.1f" % [info()["diver"].y, info()["water_m"]])
	press(KEY_R)
	wait(20.0)
	press(KEY_R, false)
	check(absf(info()["diver"].y + 0.7) < 0.01, "and R up to the surface, not out of it: %.2f" % info()["diver"].y)
	tend(func(): return here()["lifeless"], 500.0, "three samples say that the sea is empty")
	check(view.known.any(func(n): return n[0] == "Nothing lives in the water"), "and it stands in the notes")
	again("with the water read")
	check(view.diving(), "a loaded save wakes up in the diver")
	press(KEY_2)
	check("iron" in view.said, "plankton does not take in a starved sea: " + view.said)
	check(view.tide.next()[0].begins_with("This water is clear"), "iron is first: " + str(view.tide.next()))
	tend(func(): return patches(0) >= 14, 600.0, "iron goes in where the card says")
	tend(func(): return patches(1) >= 9, 600.0, "then plankton")
	# Learned things decide what comes next.
	tend(func(): return int(here()["green"]) >= 12, 900.0, "and the water turns green")
	check(int(Steps.read(eye)["green-water"]["n"]) == 1, "which is a win")
	check(view.land.brine.water_at(view.camera.position).g > 0.02 or view.land.brine.field.size() > 0, "and is drawn")
	again("with green water")
	tend(func(): return patches(2) >= 5, 900.0, "kelp is planted")
	check("mirror crab" in String(here()["knows"][3]), "a reef has to be learned from a crab: " + String(here()["knows"][3]))
	wait(1.0)
	check("mirror crab" in str(view.tide.waits()), "the card says so: " + str(view.tide.waits()))
	watched([2, 4])
	tend(func(): return patches(3) >= 4, 900.0, "then a reef")
	tend(func(): return patches(4) >= 3, 1500.0, "and then the first swimmers")
	again("with swimmers")
	tend(func(): return here()["living"], 2500.0, "and the sea lives")
	check(int(Steps.read(eye)["living-sea"]["n"]) == 1, "a living sea is a win of its own")
	wait(1.0)
	check(view.known.any(func(n): return n[0] == "A living sea"), "and a note")
	ashore()
	view.land.brine.build_all()
	var stand: int = eye.sim.get_sea_plants(-23, -23, 47).size()/6
	# One that came up within a 255th of growth is drawn with the next change.
	check(absi(plants_seen() - stand) <= 3 and stand > 40, "all kelp and reef is drawn, and only once: %d of %d" % [plants_seen(), stand])
	var spot := swimmers_at()
	check(spot.x < 1.0e8, "there is a place with a school")
	drive(spot, 1.0)
	for i in range(200):
		if view.land.brine.schools.any(func(s): return s.visible):
			break
		drive(spot, 1.0)
	still()
	check(view.land.brine.schools.any(func(s): return s.visible), "and they are drawn round the diver")
	press(KEY_N)
	check(view.notes.visible and view.notes.list.get_child_count() > 12, "the notes tell of the sea")
	view.notes.close()
	again("with a living sea")
	ashore()
	# Far too much in one place.
	while int(here()["packs"]) < 6:
		wait(5.0, 0.5)
	for i in range(5):
		eye.sim.sow_sea(0)
	check("far too much" in String(here()["why"][0]) or float(here()["have"][0]) > 0.8, "there is an end to what one place takes: " + str(here()["why"]))
	var blooms := int(here()["blooms"])
	for i in range(40):
		eye.sim.advance_ticks(60000000)
	check(int(here()["blooms"]) > blooms, "too much iron in green water blooms and rots: %d, then %d" % [blooms, int(here()["blooms"])])
	wait(1.0)
	check(view.known.any(func(n): return n[0] == "Too much at once"), "and there is a note about that")
	press(KEY_X)
	wait(1.0)
	check(view.on_ground() and not view.diving() and view.camera.position.y > -0.5 and view.over.bar.visible, "X goes back to the rover")
	for block in view.land.brine.groups:
		for node in view.land.brine.groups[block]:
			check(not node.visible, "nothing under water costs anything from the shore")
			break
		break
	press(KEY_X)
	wait(0.3)
	press(KEY_V)
	wait(0.5)
	check(view.choosing() and not info().get("diving", false) and float(eye.sim.get_new_world(at)["sites"][int(maxi(0, 0))].get("sea_green", -1.0)) >= 0.0, "the ship's eye leaves the diver where it is")
	check((view.globe.paint.get_shader_parameter("bloomed") as Vector3).length() > 0.05, "the coast is green from orbit")
	again("seen from orbit")
	print("SEAS_DONE %d checks, %d failures; %s, %.0f s on screen" % [checks, failures, eye.sim.get_sea(at, 0), clock])
	eye.queue_free()
	await process_frame
	quit(1 if failures > 0 else 0)

## Kinds of animal that were watched for long enough on the living world.
func watched(kinds: Array) -> void:
	var visit := WORLD.duplicate(true)
	visit["seasons"] = [true, true, true, true]
	for k in kinds:
		visit["notes"][k*3] = 10
	var text: String = eye.sim.save_json()
	var from := text.find('"world": {')
	text = text.substr(0, from) + '"world": ' + JSON.stringify(visit) + text.substr(text.find("}", from) + 1)
	check(eye.sim.load_json(text), "a player who has watched a crab and the ribbons")
	settle()

## A loaded save builds its land bit by bit.
func ashore() -> void:
	for i in range(3000):
		if view.land != null and view.land.jobs.is_empty():
			return
		wait(0.1)

func plants_seen() -> int:
	var many := 0
	for block in view.land.brine.groups:
		for node in view.land.brine.groups[block]:
			many += node.multimesh.instance_count
	return many

func swimmers_at() -> Vector2:
	var field: PackedByteArray = view.sea_field()
	var at: Vector3 = info()["diver"]
	var best := Vector2(1.0e9, 0)
	for k in range(47*47):
		var p := Vector2((k % 47 - 23)*20.0, (k/47 - 23)*20.0)
		if field[k*8 + 4] > 12 and field[k*8 + 6] > 20 and p.distance_to(Vector2(at.x, at.z)) < best.distance_to(Vector2(at.x, at.z)):
			best = p
	return best
