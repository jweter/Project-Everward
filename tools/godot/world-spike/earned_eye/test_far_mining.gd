extends SceneTree
## Far Mining Mk I (docs/FAR_MINING_MK1.md): with track rollers the mining bots drive to every
## rock the player knows on this side of the rift and bring it home, sent from the Map, from the
## Workers screen, by the team's list or by the laboratory. The start is a saved game with two
## parked miners.
const Scene = preload("res://earned_eye/awakening.tscn")
const CrashSite = preload("res://earned_eye/crash_site.gd")
const FixIt = preload("res://earned_eye/fix_it_program.gd")
const A := "crash-bot-01"
const B := "crash-bot-02"
const NEAR := ["crash-outcrop-e", "crash-crag-g", "crash-crag-f", "crash-crag-h", "crash-crag-j", "crash-crag-k", "crash-crag-z"]
const OVER := "crash-crag-m"
const FAR := "crash-crag-f"
var checks := 0
var failures := 0
var eye: Node

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAR_MINING_FAIL ", label)

func bot(id: String) -> Dictionary:
	return eye.sim.get_bot(id)

func stock(id: String) -> float:
	return float(eye.sim.get_cache("crash-cache-a")["stored"].get("bulk:" + id, 0.0))

## The saved game with room in the cache, a full battery, and the basin surveyed.
func start(rollers: bool) -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://earned_eye/team_save.json"))
	d["probes"][0]["opening_upgrades"].append("sample-changer")
	if rollers:
		d["probes"][0]["opening_upgrades"].append("track-rollers")
	for miner in d["probes"][0]["worker_bots"]:
		if miner["kind"] == "miner":
			miner["battery_j"] = 11500.0
	check(eye.sim.load_json(JSON.stringify(d)), "the saved game loads")
	# As loading from the menu does: a choice from before may not exist in this game.
	eye.terminal.recovery.selected = 0
	for rock in [CrashSite.FLOOR] + CrashSite.CRAGS + CrashSite.SUNK:
		var at: Array = rock["native"]
		eye.sim.add_opening_outcrop(rock["id"], at[0], at[1], at[2], rock["radius"], rock["remaining_kg"])
	eye.step(0.05)
	eye.route_optical_power(true)

func until(done: Callable, seconds: int) -> bool:
	for i in seconds:
		if done.call():
			return true
		eye.sim.advance_ticks(1000000)
	return done.call()

func pick(option: OptionButton, at: int) -> void:
	option.select(at)
	option.item_selected.emit(at)

func run() -> void:
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	eye.route_optical_power(true)
	var t = eye.terminal
	var m = t.map_screen
	t.menu.show()
	# Without rollers the Map says what is missing, and nothing else has changed.
	start(false)
	t.show_module("Map")
	t.refresh()
	m.choose(FAR)
	check(m.send.visible and m.send.disabled and m.tell.text.contains("Track rollers"), "without rollers the Map says what it takes: " + m.tell.text)
	check(is_equal_approx(bot(A)["speed_mps"], 0.05) and t.recovery.far_rocks().is_empty(), "and the bots are as they were")
	check(not eye.sim.send_miner(A, FAR), "and nobody goes")
	check(FixIt.RECIPES.has("track-rollers") and eye.sim.get_fabricator("crash-fab-a")["recipes"].has("track-rollers"), "Fix_It and the bench know the recipe")
	# Made at the fabricator like every other part.
	t.recovery.refresh()
	check(t.recovery.fab_roller_button.visible, "the fabricator offers them")
	t.show_module("Recovery")
	var why: String = t.recovery.fab_request_blocker("fabricate", "track-rollers")
	check(why.is_empty(), "nothing is in the way of making them: " + why)
	t.recovery.fab_roller_button.pressed.emit()
	for i in 4000:
		eye.step(0.1)
		if eye.sim.get_fabricator("crash-fab-a")["track_rollers"]:
			break
	check(eye.sim.get_fabricator("crash-fab-a")["track_rollers"], "the rollers are made: " + t.recovery.message)
	check(is_equal_approx(bot(A)["speed_mps"], 0.15), "the bots are three times as fast")
	start(true)
	var axle: Node3D = eye.crash_site.bot_parts[A]["rollers"].get_child(0)
	check(axle.is_visible_in_tree(), "and the rollers show on them")
	eye.sim.send_miner(A, "crash-outcrop-e")
	check(until(func(): return bot(A)["state"] == "to_outcrop", 60), "one sets out")
	eye.step(0.05)
	var turned := axle.basis
	eye.step(0.5)
	check(not axle.basis.is_equal_approx(turned), "and they turn as it drives: %s %s" % [bot(A)["status"], bot(A)["position"]])
	# Every rock this side of the rift, there and back.
	for rock in NEAR:
		start(true)
		check(eye.sim.send_miner(A, rock), "it can go to " + rock)
		check(until(func(): return stock(rock) > 0.0, 3000), "and brings some of it home: %s %s" % [rock, bot(A)])
	check(eye.sim.get_send_miner_blocker(A, OVER).contains("rift"), "the rift stops tracks")
	check(eye.sim.get_send_miner_blocker(A, "crash-crag-w") == "No such rock", "rocks nobody has seen are not on offer")
	# From the Map.
	start(true)
	t.show_module("Map")
	t.refresh()
	m.choose(OVER)
	check(m.send.disabled and m.tell.text.contains("rift"), "the Map says why not over the rift: " + m.tell.text)
	m.choose(FAR)
	check(m.send.visible and not m.send.disabled and m.send.text == "Send the mining bot", "the Map sends the free one: " + m.send.text)
	m.send.pressed.emit()
	check(bot(A)["working"] and m.tell.text.contains("on its way to crag F"), "one press does it: " + m.tell.text)
	m.refresh()
	check(m.detail.text.contains("Mining bot works here") and m.send.text == "Send the second mining bot", "the Map shows who digs there: " + m.detail.text)
	m.send.pressed.emit()
	check(until(func(): return stock(FAR) >= 3.0, 9000), "two bots work one crag side by side: %s %s" % [bot(A)["status"], bot(B)["status"]])
	m.refresh()
	check(m.detail.text.contains("m from the cache"), "and it says how far that is: " + m.detail.text)
	check(not m.send.visible, "with both there, there is nobody to send")
	# Sent elsewhere while it is out, it brings home what it has, then goes. That survives a save.
	check(until(func(): return bot(A)["state"] == "to_cache", 3000), "it is on its way back")
	t.show_module("Workers")
	t.refresh_module()
	var card: Dictionary = t.workers.cards[A]
	check(card["place"].get_parent().visible and not card["rock"].visible, "Workers lets you choose where it digs")
	var had := stock(FAR)
	pick(card["place"], card["places"].find("crash-crag-g"))
	check(bot(A)["next_rock"] == "crash-crag-g" and bot(A)["outcrop_id"] == FAR and t.workers.message.contains("brings home what it has first"), "it finishes its trip first: " + t.workers.message)
	check(card["places"][card["place"].selected] == "crash-crag-g", "and the choice stays shown")
	var saved: String = eye.sim.save_json()
	check(eye.sim.load_json(saved) and eye.sim.save_json() == saved, "the order travels in the save")
	check(until(func(): return stock("crash-crag-g") > 0.0, 6000) and stock(FAR) > had, "then it digs at its new rock: " + bot(A)["status"])
	start(true)
	# The team's list and the laboratory reach the same rocks.
	t.show_module("Workers")
	t.refresh_module()
	var team: Dictionary = t.workers.team
	for id in [A, B]:
		t.workers.join_team(true, id)
	check(eye.sim.get_send_miner_blocker(A, FAR).is_empty(), "on a team that rests it can still be sent")
	check(team["wants"].has("crash-crag-h") and team["wants"].has(FAR), "the team's list has the basin's rocks")
	eye.sim.set_team_want("crash-crag-h", 2.0)
	eye.sim.set_team_want("crash-outcrop-e", 2.0)
	check(eye.sim.set_team_working(true), "the team starts")
	check(eye.sim.get_send_miner_blocker(A, FAR).contains("team"), "now the team's list decides")
	check(until(func(): return stock("crash-crag-h") >= 2.0 and stock("crash-outcrop-e") >= 2.0, 9000), "the team fills its list from the basin: %s | %s" % [bot(A)["status"], bot(B)["status"]])
	saved = eye.sim.save_json()
	check(eye.sim.load_json(saved) and eye.sim.save_json() == saved, "and it is saved")
	eye.sim.set_team_working(false)
	for id in [A, B]:
		t.workers.join_team(false, id)
	start(true)
	t.workers.analyze_everything()
	check(eye.sim.get_team()["working"], "one press sets the laboratory and the team to work: " + t.workers.message)
	var before := stock("crash-crag-j")
	check(until(func(): return stock("crash-crag-j") > before, 20000), "the laboratory has basin rock fetched for its tests: %s | %s" % [bot(A)["status"], bot(B)["status"]])
	eye.queue_free()
	print("FAR_MINING_%s checks=%d failures=%d" % ["PASS" if failures == 0 else "FAILED", checks, failures])
	quit(1 if failures > 0 else 0)
