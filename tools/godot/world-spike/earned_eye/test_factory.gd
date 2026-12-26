extends SceneTree
## Factory Mk I (docs/FACTORY_MK1.md): the hall is built, takes a list on the Workers screen, and
## makes and sends a small fleet by itself. A save in the middle goes on the same way.
const Scene = preload("res://earned_eye/awakening.tscn")
var checks := 0
var failures := 0
var eye: Node

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FACTORY_FAIL ", label)

func works() -> Dictionary:
	return eye.sim.get_works()

func pass_time(done: Callable, hours: float) -> bool:
	eye.sim.keep_station(true)
	for i in range(int(hours*180.0)):
		if done.call():
			return true
		eye.sim.advance_ticks(20_000_000)
	return done.call()

func make(what: String) -> bool:
	return pass_time(func(): return String(works()[what + "_blocker"]) == "", 30.0) and eye.sim.make_at_dock(what)

func run() -> void:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	check(eye.sim.load_json(FileAccess.get_file_as_string("res://earned_eye/freight_save.json")), "the game saved with a full chart loads")
	eye.departure_view.resumed = true
	eye.route_optical_power(true)
	eye.terminal.show_module("Workers")
	var panel = eye.terminal.workers
	panel.refresh()
	var hall: Dictionary = panel.works["hall"]
	check(not hall["note"].is_visible_in_tree() and not hall["build"].visible, "nothing is said of a factory before the main engine is mended")
	check(make("freighter") and pass_time(func(): return works()["freighters"].size() == 1, 1.0) and eye.sim.order_freight(0, 3), "a freighter goes for heavy metal")
	check(make("engine") and pass_time(func(): return works()["engine"], 1.0), "and the main engine is mended")
	panel.refresh()
	check(hall["build"].visible and hall["build"].disabled and "heavy metal" in hall["note"].text, "then the hall is offered, and says what it waits for: " + hall["note"].text)
	check("factory hall" in eye.terminal.workers_hint(), "the card mentions it")
	check(pass_time(func(): return String(works()["factory_blocker"]) == "", 30.0), "one more load is enough: " + String(works()["factory_blocker"]))
	panel.refresh()
	hall["build"].pressed.emit()
	check(String(works()["making"]) == "factory", "a press builds it")
	check(pass_time(func(): return works()["factory"]["built"], 1.0), "it stands")

	panel.refresh()
	check(hall["work"].visible and int(works()["freighters_most"]) == 8, "there is room for a fleet")
	hall["digger"].item_selected.emit(2)
	hall["survey"].item_selected.emit(2)
	hall["routes"][3].item_selected.emit(2)
	hall["routes"][0].item_selected.emit(1)
	hall["routes"][2].item_selected.emit(8)
	check(works()["factory"]["routes"] == [1, 0, 0, 2] and "8 freighters" in panel.message, "the list holds what fits: " + str(works()["factory"]["routes"]))
	check(hall["routes"][2].selected == 0, "and the screen shows what it holds")
	hall["work"].pressed.emit()
	check(works()["factory"]["working"] and not panel.works["routes"][0].visible, "at work, the list decides where the freighters go")
	check(not eye.sim.order_freight(0, -1), "and nothing else does")
	check(pass_time(func(): return works()["freighters"].size() == 2, 40.0), "it goes down the list by itself: " + hall["note"].text)
	var half: String = eye.sim.save_json()
	var there := func(): return String(works()["factory"]["missing"]) == "" and String(works()["making"]) == ""
	check(pass_time(there, 40.0), "until everything is there")
	var one := works()
	check(int(one["diggers"]) == 2 and one["probes"].size() == 2 and one["freighters"].size() == 3, "as many as were asked for")
	var bound: Array = one["freighters"].map(func(f): return int(f["bound"]))
	bound.sort()
	check(bound == [0, 3, 3], "and each freighter has its way: " + str(bound))
	panel.refresh()
	check("list is there" in hall["note"].text, "it says so: " + hall["note"].text)
	check(eye.sim.load_json(half) and eye.sim.save_json() == half, "a save in the middle loads as it was")
	check(pass_time(there, 40.0) and works()["freighters"].size() == 3, "and goes on to the same end")

	hall["routes"][3].item_selected.emit(1)
	pass_time(func(): return false, 0.02)
	check(works()["freighters"].filter(func(f): return int(f["bound"]) == -1).size() == 1, "one too many rests when its trip is done")
	hall["routes"][0].item_selected.emit(2)
	pass_time(func(): return false, 0.02)
	check(works()["freighters"].filter(func(f): return int(f["bound"]) == 0).size() == 2, "and takes the next place that opens")

	# T goes on until the list is done.
	hall["routes"][1].item_selected.emit(1)
	eye.terminal.menu.hide()
	eye.time_lapse.start()
	check(eye.time_lapse.active and eye.time_lapse.listing, "time can be let go: " + eye.last_command)
	for i in range(20000):
		if not eye.time_lapse.active:
			break
		eye.step(0.1)
	check(there.call() and works()["freighters"].size() == 4 and "list" in eye.last_command, "and stops when the list is done: " + eye.last_command)
	# Store rooms: the last thing on the list, and the dock then holds more.
	var held := float(eye.sim.get_dock()["store_iron_max_kg"])
	hall["silo"].item_selected.emit(2)
	check(String(works()["factory"]["missing"]) == "silo" and pass_time(there, 10.0), "store rooms are made when asked for")
	panel.refresh()
	check(int(works()["factory"]["silos_built"]) == 2 and is_equal_approx(float(eye.sim.get_dock()["store_iron_max_kg"]), 3.0*held) and "1800 kg of iron" in panel.builder["orders"].text, "and the dock holds three times as much: " + panel.builder["orders"].text)
	check(pass_time(func(): return float(eye.sim.get_dock()["store_gas_kg"]) > 401.0, 60.0), "which the fleet fills, once the probe itself is full")
	var full: String = eye.sim.save_json()
	check(eye.sim.load_json(full) and eye.sim.save_json() == full, "a store beyond the first room loads as it was")
	hall["work"].pressed.emit()
	check(not works()["factory"]["working"] and panel.works["routes"][3].visible and eye.sim.order_freight(0, -1), "at rest, each freighter takes orders again")
	eye.sync_hull()
	check(eye.free_flight.workers.hall != null and eye.free_flight.workers.hall.visible, "the hall is on the ring")
	check(eye.free_flight.workers.silos.size() == 2, "with its store rooms")
	eye.queue_free()
	await process_frame
	print("FACTORY_", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
