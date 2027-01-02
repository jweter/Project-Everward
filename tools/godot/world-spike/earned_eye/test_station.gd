extends SceneTree
## The station: modules are made, flown or towed to their places, do their work, and stay
## (docs/STATION_MODULES_MK1.md). Starts where the control center's play-test starts.
const Scene := preload("res://earned_eye/awakening.tscn")
var eye: Node
var checks := 0
var failed := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("STATION_CHECK_FAILED ", what)

func hub() -> Dictionary:
	return eye.sim.get_works()["station"]

func until(done: Callable, most := 9000) -> bool:
	for i in range(most):
		if done.call():
			return true
		eye.sim.advance_ticks(20_000_000)
	return false

func press(code: int, down := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	eye._unhandled_key_input(event)

func level() -> int:
	return int(eye.sim.get_works()["center"]["level"])

func raise() -> void:
	var n := level()
	check(until(func(): return eye.sim.get_works()["center_blocker"] == "") and eye.sim.make_at_dock("center") and until(func(): return level() > n), "level %d of the control center is made" % (n + 1))

func make(kind: String) -> void:
	check(until(func(): return String(hub()["blockers"][kind]) == ""), "there comes to be enough for a " + kind)
	eye.open_center()
	eye.center_desk.refresh()
	var go: Button = eye.center_desk.modules[kind]["go"]
	check(go.visible and not go.disabled and eye.center_desk.modules[kind]["what"].text.contains("kg of iron"), "the desk offers a %s and says what it takes" % kind)
	go.pressed.emit()
	check(String(eye.sim.get_works()["making"]) == kind and eye.center_desk.modules[kind]["why"].text.begins_with("Being made"), "the dock makes it, and the desk says so")
	eye.center_desk.close()
	check(until(func(): return String(hub()["adrift"]) == kind), "it comes out of the dock")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	eye.terminal.saves.library.dir = "user://test-station/"
	eye.terminal.saves.library.legacy_path = "user://test-station/none.json"
	eye.feed.render_target_update_mode = SubViewport.UPDATE_DISABLED
	check(eye.sim.load_json(FileAccess.get_file_as_string("res://earned_eye/told_save.json")), "the save loads")
	eye.departure_view.resumed = true
	eye.route_optical_power(true)
	eye.terminal.menu.hide()
	eye.sim.keep_station(true)
	eye.step(0.05)
	var flight: Node3D = eye.free_flight
	var desk: CanvasLayer = eye.center_desk
	eye.open_center()
	check(int(hub()["places"]) == 0 and not desk.station_box.visible, "without a control center nobody speaks of a station")
	desk.close()
	raise()
	eye.step(0.05)
	check(flight.workers.boom != null and flight.workers.boom.rims.size() == 1, "the first level grows the boom, with one place")
	make("foundry")
	eye.step(0.05)
	var boom: Node3D = flight.workers.boom
	check(boom.loose != null and boom.loose_kind == "foundry", "it is seen outside")
	check(flight.DockWorks.only_adrift(works_alone()), "the line under the picture says that it waits, and no time has to pass for that")
	check(eye.terminal.center_hint().contains("K, and bring it"), "NEXT says what to do about it")

	# By hand: first too fast, then properly.
	eye.open_center()
	check(desk.adrift_box.visible and desk.fly.visible and desk.tow.visible, "the desk gives the choice")
	desk.fly.pressed.emit()
	eye.step(0.05)
	check(flight.tug.flying() and flight.tug_view() and not desk.visible, "the controls of the tug are taken")
	check(not flight.own_view() and not flight.center_view() and eye.camera.global_position.distance_to(boom.loose.global_position) < 14.0, "the picture is from behind the tug")
	check(not eye.achievement_show.stands_still(), "no screen of its own comes up while somebody flies")
	check(flight.prompt().contains("m from its place") and flight.flying_keys()[0][0] == "W S", "the words under the picture lead there")
	press(KEY_TAB)
	press(KEY_TAB, false)
	var worst := steer_in(3.0)
	check(String(flight.tug.info.get("stopped", "")) != "" and float(worst) > 0.4 and String(hub()["adrift"]) == "foundry", "too fast, it is pushed back, and says why")
	check(flight.prompt().contains("Try again"), "and the player reads it")
	steer_in(0.3)
	check(not flight.tug.flying() and hub()["modules"] == ["foundry"] and String(hub()["adrift"]) == "", "slow and straight, the latches take it")
	check(flight.tug_view() and boom.standing.size() == 1 and boom.loose == null, "the picture stays on it for a moment")
	for i in range(50):
		eye.step(0.1)
	check(not flight.tug_view(), "and lets go again")
	var heavy := float(eye.sim.get_works()["heavy_kg"])
	check(float(hub()["foundry_kg_h"]) >= 0.0 and until(func(): return float(eye.sim.get_works()["heavy_kg"]) > heavy), "the foundry finds heavy metal in plain rock")
	eye.open_center()
	check(desk.modules["hangar"]["go"].disabled and desk.modules["hangar"]["why"].text != "", "with the only place taken, the button is grey and says why")
	desk.close()
	var won: Dictionary = eye.achievement_show.Achievements.read(eye)
	check(int(won["module-foundry"]["n"]) == 1 and int(won["module-hangar"]["n"]) == 0, "the foundry counts as an achievement")

	var shown: Dictionary = preload("res://earned_eye/upgrade_subject.gd").find(eye, "module-foundry")
	check(not shown.is_empty() and eye.achievement_show.stands_still(), "and its picture can be shown")

	# The tug alone, and the player who takes over half way.
	raise()
	make("laboratory")
	eye.open_center()
	desk.tow.pressed.emit()
	check(float(hub()["tow_share"]) >= 0.0 and not desk.tow.visible and desk.fly.text == "Take over yourself", "the tug goes by itself")
	desk.close()
	eye.step(0.05)
	check(flight.DockWorks.doing(eye.sim.get_works()).begins_with("The tug brings a laboratory"), "and the line says so")
	var saved: String = eye.sim.save_json()
	check(until(func(): return hub()["modules"].size() == 2), "it gets there alone")
	check(is_equal_approx(float(hub()["lab_gain"]), 0.5), "the laboratory speeds the thinking")
	var then: String = eye.sim.save_json()
	check(eye.sim.load_json(saved) and hub()["modules"].size() == 1 and float(hub()["tow_share"]) >= 0.0, "a save keeps the tug on its way")
	eye.step(0.05)
	check(boom.standing.size() == 1 and boom.loose_kind == "laboratory", "and the picture follows the save back")
	check(eye.sim.load_json(then) and hub()["modules"] == ["foundry", "laboratory"], "a save keeps the station")
	eye.step(0.05)

	raise()
	var berths := int(eye.sim.get_works()["freighters_most"])
	make("hangar")
	check(flight.fly_tug() == "", "the controls can be taken without the desk")
	eye.step(0.05)
	press(KEY_E)
	check(not flight.tug.flying() and String(hub()["adrift"]) == "hangar", "E lets go, and nothing is lost")
	eye.sim.send_tug()
	check(until(func(): return hub()["modules"].size() == 3) and int(eye.sim.get_works()["freighters_most"]) == berths + 2, "a hangar has room for two more freighters")
	eye.terminal.menu.show()
	eye.terminal.show_module("Workers")
	var panel: Node = eye.terminal.workers
	panel.refresh()
	check(panel.works["routes"].size() >= 20, "every one of them can be given its orders")
	check(until(func(): return String(eye.sim.get_works()["factory_blocker"]) == "") and eye.sim.make_at_dock("factory") and until(func(): return eye.sim.get_works()["factory"]["built"]), "a factory hall is built")
	panel.refresh()
	var room := int(eye.sim.get_works()["freighters_most"])
	check(room == 10, "with the factory and a hangar there are ten berths")
	var to: int = eye.sim.get_works()["bodies"].find_custom(func(b): return b["seen"])
	var pick: OptionButton = panel.works["hall"]["routes"][to]
	check(pick.item_count == room + 1 and pick.get_item_text(room) == str(room), "its list goes up to as many freighters as there are berths")
	check(panel.command_production(eye.sim, "freighter", to, room + 1) == "Unsupported production target.", "and no further")
	panel.command_production(eye.sim, "freighter", to, room)
	check(int(eye.sim.get_works()["factory"]["routes"][to]) == room, "the factory takes on that many for one road")
	var model := preload("res://earned_eye/orbital_operations_model.gd")
	var asked: Array = model.capture(eye.sim)["production"].filter(func(p): return p["kind"] == "freighter")
	check(not asked.is_empty() and asked.all(func(p): return int(p["max"]) == room), "the Fleet page knows it too")
	check(flight.DockWorks.Freighters.BERTHS.size() >= 20, "and every freighter has its own place to lie")
	eye.terminal.menu.hide()

	# An observatory, and the sky with it (docs/NEW_WORLDS_MK1.md).
	check(eye.new_world_desk.better == 0.0, "the ship's own eye has no help")
	raise()
	make("observatory")
	eye.sim.send_tug()
	check(until(func(): return hub()["modules"].has("observatory")) and is_equal_approx(float(hub()["sky_share"]), 0.5), "the observatory stands")
	eye.step(0.05)
	eye.open_center()
	eye.center_desk.refresh()
	var search: Button = eye.center_desk.sky_go
	check(search.is_visible_in_tree() and not search.disabled, "its desk opens the sky: " + search.text)
	search.pressed.emit()
	check(eye.new_world_desk.visible and eye.new_world_desk.searching and not eye.center_desk.visible, "the two pictures are there")
	var ring: Vector3 = eye.new_world_desk.hint()
	check(ring.z > 0.0, "and a circle shows where to look from the first moment")
	eye.new_world_desk.sees_better(1.0)
	check(eye.new_world_desk.hint().z < ring.z, "which more of them make smaller")
	eye.new_world_desk.close()
	check(eye.sim.load_json(eye.sim.save_json()) and hub()["modules"].size() == 4, "a save keeps it")

	# A sun station, and the mirrors that fly with it (docs/SUN_COLLECTORS_MK1.md).
	check(not eye.sim.spin_collectors(true) and not eye.sim.send_light("dig"), "without a sun station there is no light to send")
	raise()
	make("receiver")
	check(not eye.center_desk.light["box"].visible, "nothing to choose before it is in its place")
	eye.sim.send_tug()
	check(until(func(): return hub()["modules"].has("receiver")), "the sun station stands")
	eye.open_center()
	eye.center_desk.refresh()
	var light: Dictionary = eye.center_desk.light
	check(light["box"].visible and light["make"].text.contains("80 kg") and light["jobs"]["dig"].button_pressed, "its card says what a mirror takes, and where the light goes")
	light["make"].pressed.emit()
	check(hub()["sun"]["spinning"], "one press, and it goes on making them")
	check(until(func(): return int(hub()["sun"]["collectors"]) == 3), "three mirrors fly")
	eye.step(0.05)
	check(flight.workers.swarm != null and flight.workers.swarm.visible and flight.workers.swarm.film.multimesh.visible_instance_count == 3, "and can be seen")
	var make_s := float(hub()["make_s"])
	light["jobs"]["build"].pressed.emit()
	check(String(hub()["sun"]["job"]) == "build" and is_equal_approx(make_s/float(hub()["make_s"]), 1.09), "sent to the dock, their light makes it build 9% faster")
	check(light["line"].text.contains("building goes 9% faster"), "and the card says so: " + light["line"].text)
	check(eye.sim.load_json(eye.sim.save_json()) and int(hub()["sun"]["collectors"]) == 3 and String(hub()["sun"]["job"]) == "build", "a save keeps them")
	check(int(eye.achievement_show.Achievements.read(eye)["mirrors"]["n"]) == 1, "the first light is a win")
	check(until(func(): return int(hub()["sun"]["collectors"]) == 12), "it makes as many as it can take")
	eye.center_desk.refresh()
	check(not light["make"].visible and light["why"].text.contains("All the light"), "then it says so")
	eye.center_desk.close()
	print("STATION_%s %d checks, %d failed" % ["PASS" if failed == 0 else "FAIL", checks, failed])
	quit(0 if failed == 0 else 1)

## The works as they are when nothing else goes on: other news comes first in the line.
func works_alone() -> Dictionary:
	var w: Dictionary = eye.sim.get_works().duplicate(true)
	w["child"] = {}
	w["probes"] = []
	w["freighters"] = []
	return w

## Flies it in with the keys a player has, no faster than this at the end. The speed it came in with.
func steer_in(fast: float) -> float:
	var tug: RefCounted = eye.free_flight.tug
	var came := 0.0
	var tried := false
	for i in range(6000):
		if not tug.flying() or tried and String(tug.info["stopped"]) != "":
			break
		var at: Vector3 = tug.info["at_m"]
		var v: Vector3 = tug.info["velocity_mps"]
		var want := Vector3(clampf(-at.x*0.25, -1.2, 1.2), clampf(-at.y*0.25, -1.2, 1.2), -fast if Vector2(at.x, at.y).length() < 0.35 else 0.0)
		for axis in [[KEY_D, KEY_A, want.x - v.x], [KEY_R, KEY_F, want.y - v.y], [KEY_S, KEY_W, want.z - v.z]]:
			press(axis[0], axis[2] > 0.05)
			press(axis[1], axis[2] < -0.05)
		came = -v.z
		eye.step(0.05)
		tried = true if at.z > 1.0 else tried
	for code in tug.KEYS:
		press(code, false)
	return came
