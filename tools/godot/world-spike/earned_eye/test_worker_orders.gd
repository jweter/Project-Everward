extends SceneTree
## Worker Orders and Worker Drive Mk I through the real scene: the Workers screen gives
## orders native keeps, and the keys take a worker, drive it to a rock and leave it working
## there. The start is a saved game with a mining bot, a survey bot and a furnace tender.
const Scene = preload("res://earned_eye/awakening.tscn")
const CrashSite = preload("res://earned_eye/crash_site.gd")
const BOT := "crash-bot-01"
const SCOUT := "crash-scout-01"
const TENDER := "basin-tender"
var checks := 0
var failures := 0
var eye: Node

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("WORKER_ORDERS_FAIL ", label)

func press(code: int, down: bool = true) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.pressed = down
	eye._unhandled_key_input(key)

func hold(code: int, on: bool) -> void:
	if on != eye.worker_view.held.has(code):
		press(code, on)

## The player steering by eye: turn until it lies ahead, then drive.
func drive_to(x: float, y: float, close: float, seconds: float) -> bool:
	var elapsed := 0.0
	while elapsed < seconds and eye.worker_view.driving():
		var w: Dictionary = eye.worker_view.info
		var p: PackedFloat64Array = w["position"]
		var way := Vector2(x - p[0], y - p[1])
		if way.length() <= close or String(w["note"]).begins_with("It is up against"):
			break
		var off := wrapf(rad_to_deg(way.angle()) - float(w["heading_deg"]), -180.0, 180.0)
		hold(KEY_D, off > 4.0)
		hold(KEY_A, off < -4.0)
		hold(KEY_W, absf(off) < 20.0)
		eye.step(0.05)
		elapsed += 0.05
	for code in [KEY_W, KEY_A, KEY_D]:
		hold(code, false)
	eye.step(0.05)
	return elapsed < seconds

func run() -> void:
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	check(eye.route_optical_power(true), "optics on")
	var t = eye.terminal
	t.show_module("Workers")
	check(t.active_module == "Workers" and t.workers.visible and not t.recovery.visible, "the Workers screen opens")
	check(t.workers.intro.text.begins_with("Nobody works for you yet") and not t.workers.cards[BOT]["box"].visible, "with nobody built it says what comes first")
	check(eye.worker_view.built().is_empty() and not eye.worker_view.next(), "and there is nobody to drive")
	check(eye.sim.load_json(FileAccess.get_file_as_string("res://earned_eye/workers_save.json")), "the saved game loads")
	eye.set_survival_circuit(2, true)
	eye.step(0.05)
	eye.route_optical_power(true)
	t.show_module("Workers")
	t.refresh_module()
	check(eye.worker_view.built() == [BOT, SCOUT, TENDER], "three workers are listed")
	check(t.workers.intro.text.contains("no need to approach"), "remote control requires no trip to a worker")
	check(t.workers.cards[BOT]["wheel"].text == "Remote control", "remote control is labelled")
	check(t.workers.cards[BOT]["link"].text.begins_with("Remote control ready"), "available link shown without hover")
	check(t.workers.remote_status("Stop the probe first").contains("Stop the probe first"), "unavailable link explains blocker")
	for id in [BOT, SCOUT, TENDER]:
		check(t.workers.cards[id]["box"].visible, id + " has a card")
	check(not t.workers.cards["crash-bot-02"]["box"].visible, "one that was never built has none")

	# Orders.
	var card: Dictionary = t.workers.cards[BOT]
	check(card["doing"].text.contains("take its controls and show it one"), "a miner whose rock is used up says what to do")
	t.show_module("Ship")
	t.refresh()
	check(t.guidance_card.also.contains("used up its rock for today") and t.guidance_card.stack.get_node_or_null("Also") != null, "the first screen says so too: " + t.guidance_card.also)
	t.show_module("Workers")
	t.refresh_module()
	check(not t.guidance.text.contains("ALSO"), "and never as the next step")
	check(card["then"].disabled and card["keep"].selected == 0, "it starts with no amount set")
	card["keep"].select(2)
	card["keep"].item_selected.emit(2)
	var orders: Dictionary = eye.sim.get_worker_orders(BOT)
	check(orders["keep_kg"] == 5.0 and not orders["stop_when_met"] and not card["then"].disabled, "keep 5 kg")
	card["then"].select(1)
	card["then"].item_selected.emit(1)
	card["leave"].select(1)
	card["leave"].item_selected.emit(1)
	orders = eye.sim.get_worker_orders(BOT)
	check(orders["keep_kg"] == 5.0 and orders["stop_when_met"] and orders["probe_reserve_j"] == 40000.0, "then stop, and leave 40 kJ")
	check(card["orders"].text.contains("until the cache holds 5 kg of it, then stop"), "the card says it in words")
	var gas: Dictionary = t.workers.cards[TENDER]
	gas["keep"].select(1)
	gas["keep"].item_selected.emit(1)
	check(eye.sim.get_worker_orders(TENDER)["keep_kg"] == 0.5 and gas["orders"].text.contains("0.5 kg of gas"), "the tender keeps gas")
	check(not t.workers.cards[SCOUT].has("keep"), "a survey bot has nothing to keep")
	var kept: String = eye.sim.save_json()
	check(eye.sim.load_json(kept) and eye.sim.get_worker_orders(BOT) == orders, "orders are saved")

	# Its controls.
	var home: PackedFloat64Array = eye.sim.get_bot(BOT)["position"]
	var before: Vector3 = eye.camera.global_position
	card["wheel"].pressed.emit()
	check(eye.worker_view.driving() and not t.menu.visible, "the button hands over its controls and closes the computer")
	eye._refresh()
	check(eye.camera.global_position.distance_to(before) > 1.0 and eye.camera.global_position.y < -3.0, "the picture comes from the worker")
	check(eye.hud.message.text.contains("drives back by itself") and eye.hud.shown_keys[0] == ["W S", "drive"], "the view says what to do")
	check(not eye.crash_site.bot_lamp.visible, "its own status lamp does not glare into its camera")
	eye.markers.refresh()
	var marked := 0
	for mark in eye.markers.marks:
		if mark.has("native"):
			marked += 1
			var at: PackedFloat64Array = eye.sim.get_bot(BOT)["position"]
			check(absf(mark["metres"] - Vector2(mark["native"][0] - at[0], mark["native"][1] - at[1]).length()) < 0.01, "distances count from the worker: " + mark["name"])
	check(marked > 3, "the rocks are marked")
	var probe: PackedFloat64Array = eye.sim.get_position()
	press(KEY_W)
	for i in range(20):
		eye.step(0.05)
	press(KEY_W, false)
	check(eye.sim.get_driven_worker()["home_m"] > 0.2 and eye.sim.get_position() == probe, "W drives the worker, not the probe")
	press(KEY_F)
	check(eye.worker_view.driving() and eye.worker_view.prompt().begins_with("Drive up to a rock"), "F away from a rock says what is missing")
	press(KEY_E)
	check(not eye.worker_view.driving(), "E goes back to the probe")
	eye._refresh()
	check(eye.camera.global_position.distance_to(before) < 0.01, "and the probe's own eye")
	check(eye.crash_site.bot_lamp.visible, "its lamp is lit again")
	for i in range(200):
		eye.step(0.1)
	var parked: PackedFloat64Array = eye.sim.get_bot(BOT)["position"]
	check(absf(parked[0] - home[0]) < 1e-6 and absf(parked[1] - home[1]) < 1e-6, "it drives home by itself")

	# Show it a rock nobody ever told it about.
	press(KEY_Q)
	check(eye.worker_view.driving() and eye.worker_view.info["id"] == BOT, "Q takes the last one again")
	var d: Array = CrashSite.DEST["native"]
	check(drive_to(1.0, -3.1, 0.1, 40.0) and drive_to(d[0], d[1] - 0.8, 0.1, 40.0) and drive_to(d[0], d[1], 0.0, 10.0), "it drives to outcrop D")
	check(eye.worker_view.prompt() == "Press F: it works outcrop D from now on." and eye.worker_view.key_list()[0][0] == "F", "beside the rock F is offered: " + eye.worker_view.prompt())
	press(KEY_F)
	check(not eye.worker_view.driving() and eye.sim.get_bot(BOT)["outcrop_id"] == CrashSite.DEST["id"] and eye.sim.get_bot(BOT)["working"], "F sets it to work there")
	var got := false
	for i in range(4000):
		eye.sim.advance_ticks(250000)
		if eye.sim.get_worker_orders(BOT)["stock_kg"] > 0.0:
			got = true
			break
	check(got, "its rock reaches the cache")

	# From one to the next.
	check(eye.worker_view.take(BOT), "the bot again")
	press(KEY_Q)
	check(eye.worker_view.info["id"] == SCOUT, "Q goes on to the survey bot")
	press(KEY_Q)
	check(eye.worker_view.info["id"] == TENDER, "and to the tender")
	eye._refresh()
	check(eye.hud.feed_line.text.contains("FURNACE TENDER"), "the view names it")
	press(KEY_W)
	press(KEY_TAB)
	t.menu.show()
	eye.step(0.05)
	check(eye.worker_view.held.is_empty(), "opening the computer lets go of the keys")
	t.menu.hide()
	press(KEY_E)
	eye.route_optical_power(false)
	check(not eye.worker_view.next() and not eye.worker_view.driving(), "blind, nobody can be driven")
	eye.queue_free()
	print("WORKER_ORDERS_%s checks=%d failures=%d" % ["PASS" if failures == 0 else "FAILED", checks, failures])
	quit(1 if failures > 0 else 0)
