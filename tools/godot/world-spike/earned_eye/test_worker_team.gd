extends SceneTree
## Worker Teams Mk I on the Workers screen: two mining bots share a stock list, and both
## go to work on it. The start is a saved game with two mining bots.
const Scene = preload("res://earned_eye/awakening.tscn")
const A := "crash-bot-01"
const B := "crash-bot-02"
const ROCK_B := "crash-outcrop-b"
const ROCK_C := "crash-outcrop-c"
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("WORKER_TEAM_FAIL ", label)

func pick(option: OptionButton, at: int) -> void:
	option.select(at)
	option.item_selected.emit(at)

func run() -> void:
	var eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	eye.route_optical_power(true)
	var t = eye.terminal
	t.show_module("Workers")
	check(not t.workers.team["box"].visible, "no team before there is a miner")
	check(eye.sim.load_json(FileAccess.get_file_as_string("res://earned_eye/team_save.json")), "the saved game loads")
	eye.step(0.05)
	eye.route_optical_power(true)
	t.show_module("Workers")
	t.refresh_module()
	var team: Dictionary = t.workers.team
	check(team["box"].visible, "the team has a card")
	var kept: String = eye.sim.save_json()
	t.refresh_module()
	check(eye.sim.save_json() == kept, "looking changes nothing")
	check(team["work"].disabled and team["why"].text.contains("Nobody is on the team"), "it says what is missing")
	for id in [A, B]:
		check(team["members"][id].visible and not team["members"][id].button_pressed, id + " can join")
		team["members"][id].button_pressed = true
	check(eye.sim.get_team()["members"] == PackedStringArray([A, B]), "both are on the team")
	check(team["work"].disabled and team["why"].text.contains("how much"), "now it needs a list")
	check(team["wants"].has(ROCK_B) and team["wants"].has(ROCK_C), "both rocks are on offer")
	check(team["wants"]["crash-outcrop-a"]["name"].text.ends_with("used up today"), "a rock with nothing left says so")
	check(team["wants"][ROCK_B]["name"].text.ends_with("kg in store"), "the others say what is in store")
	pick(team["wants"][ROCK_B]["pick"], 4)
	pick(team["wants"][ROCK_C]["pick"], 3)
	var state: Dictionary = eye.sim.get_team()
	check(state["want"] == {ROCK_B: 20.0, ROCK_C: 10.0}, "the list is kept")
	check(not team["work"].disabled, "it can start")
	team["work"].pressed.emit()
	check(eye.sim.get_team()["working"] and eye.sim.get_bot(A)["working"] and eye.sim.get_bot(B)["working"], "both go to work")
	check(team["work"].text == "Stop the project", "and can be stopped")
	check(not t.workers.cards[A]["keep"].get_parent().visible and t.workers.cards[A]["orders"].text.begins_with("On the mining team"), "its own keep order gives way to the list")
	check(not t.workers.cards[A]["work"].visible, "and it is started and stopped with the team")
	var rocks := {}
	for i in range(200):
		eye.sim.advance_ticks(1000000)
		for id in [A, B]:
			if eye.sim.get_bot(id)["state"] == "drilling":
				rocks[eye.sim.get_bot(id)["outcrop_id"]] = true
	check(rocks.has(ROCK_B) and rocks.has(ROCK_C), "each takes another rock: " + str(rocks.keys()))
	team["members"][B].button_pressed = false
	check(not eye.sim.get_bot(B)["working"] and eye.sim.get_bot(A)["working"], "leaving the team stops only that one")
	t.workers.refresh()
	check(t.workers.cards[B]["work"].visible and t.workers.cards[B]["keep"].get_parent().visible, "and gives it its own orders back")
	team["work"].pressed.emit()
	check(not eye.sim.get_team()["working"] and not eye.sim.get_bot(A)["working"], "the project stops")
	eye.queue_free()
	print("WORKER_TEAM_%s checks=%d failures=%d" % ["PASS" if failures == 0 else "FAILED", checks, failures])
	quit(1 if failures > 0 else 0)
