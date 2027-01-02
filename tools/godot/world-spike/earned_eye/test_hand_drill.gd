extends SceneTree
## Hand on the drill: E pressed as a player presses it, on the first rock sample. Nothing is
## taken from a player who leaves it alone, and letting go, a menu or a lost window ends it.
const Scene = preload("res://earned_eye/awakening.tscn")
const CrashSite = preload("res://earned_eye/crash_site.gd")
const DT := 1.0 / 60.0
var eye: Node
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("HAND_DRILL_FAIL ", what)

func key(pressed: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_E
	e.physical_keycode = KEY_E
	e.pressed = pressed
	root.push_input(e)

## Real frames: the pace of time is what a player gets.
func frame() -> void:
	eye.work_rate = eye.work_rate_after(DT)
	eye.step(DT)

func until(done: Callable, seconds: float) -> float:
	var t := 0.0
	while t < seconds and not done.call():
		frame()
		t += DT
	return t

func begin_cut() -> void:
	eye.terminal.show_module("Recovery")
	eye.terminal.recovery.outcrop_button.pressed.emit()
	eye.terminal.menu.hide()
	until(func(): return eye.terminal.recovery.state == "cutting", 120.0)

func over() -> bool:
	return eye.terminal.recovery.state != "cutting"

func run() -> void:
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	await process_frame
	eye.route_optical_power(true)
	var hand: Control = eye.hand_drill
	key(true)
	check(not hand.down, "with nothing to cut, E does nothing")
	begin_cut()
	check(eye.terminal.recovery.state == "cutting", "the cutter is at the rock")
	frame()
	check(hand.visible and hand.prompt() == "Hold E to lean on the cutter.", "the gauge offers it: " + hand.prompt())
	check(eye.work_rate_after(10.0) > 1.0, "left alone, the work still hurries by itself")
	# Felt for: clean, quick, and the sample is the same 0.1 kg.
	var took := until(func():
		var h: Dictionary = hand.hand
		var want: bool = float(h["force"]) < 0.88 * float(h["founder"]) or float(h["founder"]) == 0.0
		if want != hand.down:
			key(want)
		return over(), 60.0)
	check(took < 8.0 and eye.work_rate == 1.0, "by hand it takes seconds, at the pace of real time: %.1f" % took)
	check(hand.told == 1 and hand.in_a_row == 1 and hand.news.begins_with("Clean cut"), "a clean cut is said: " + hand.news)
	check(eye.sim.get_outcrop(CrashSite.OUTCROP["id"])["cuts"] == 1, "one cut, one sample")
	frame()
	check(not hand.down and not hand.busy(), "the key starts afresh with the next piece of work")
	key(false)
	# The next one is leaned on without mercy: it sticks, says so, and goes on.
	eye.terminal.recovery.start_or_retry()
	until(func(): return eye.terminal.recovery.state in ["idle", "complete", "blocked"], 400.0)
	begin_cut()
	check(eye.terminal.recovery.state == "cutting", "a second cut runs: " + eye.terminal.recovery.message)
	key(true)
	until(func(): return hand.hand["bound"], 20.0)
	check(hand.hand["bound"] and "stuck" in hand.news and hand.in_a_row == 0, "leaned on too hard, the bit sticks: " + hand.news)
	var at: Vector2 = eye.camera.unproject_position(eye.native_arm.tool_tip) / Vector2(eye.feed.size)
	check(hand.gaze == 1.0 and eye.camera.fov < 40.0 and at.distance_to(Vector2(0.5, 0.5)) < 0.05, "the eye is on the tool: %s" % at)
	check(eye.camera.h_offset != 0.0 and not eye.native_arm.drill_chips.emitting, "it is felt, and no chips fly")
	var done: float = hand.hand["done"]
	until(func(): return not hand.hand["bound"], 5.0)
	check(float(hand.hand["done"]) >= done, "nothing already cut is lost")
	# The onboard computer takes the hand away, and so does another window.
	eye.terminal.menu.show()
	frame()
	check(not hand.down and not hand.visible, "opening the computer lets go")
	eye.terminal.menu.hide()
	key(true)
	eye.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not hand.down, "a lost window lets go")
	key(false)
	until(func(): return hand.gaze == 0.0, 5.0)
	check(not hand.busy() and eye.camera.h_offset == 0.0, "let go, the eye is still and the work goes on by itself")
	check(eye.camera.fov > 80.0, "and looks ahead again")
	until(over, 60.0)
	check(eye.sim.get_outcrop(CrashSite.OUTCROP["id"])["cuts"] == 2, "and it finishes")
	print("HAND_DRILL_TEST checks=%d failures=%d seconds=%.1f" % [checks, failures, took])
	quit(1 if failures else 0)
