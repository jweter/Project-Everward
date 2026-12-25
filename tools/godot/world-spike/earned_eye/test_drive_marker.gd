extends SceneTree
## The mark in the optical picture for the spot NEXT sends the probe to.
var checks := 0
var failures := 0
var eye: Node

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("DRIVE_MARKER_FAIL ", label)

func _initialize() -> void:
	run.call_deferred()

## A goal `metres` away, `turn` degrees right of where the hull points.
func aim(metres: float, turn: float) -> Dictionary:
	var at: PackedFloat64Array = eye.sim.get_position()
	var way := Vector2.from_angle(deg_to_rad(eye.terminal.recovery.heading() + turn))
	eye.terminal.drive_goal = Vector2(at[0], at[1]) + way*metres
	eye.markers.refresh()
	return eye.markers.goal_mark

func run() -> void:
	eye = load("res://earned_eye/awakening.tscn").instantiate()
	root.add_child(eye)
	eye.running = false
	root.size = Vector2i(1280, 720)
	eye.eye_online = true
	eye.terminal.menu.hide()
	for i in range(4):
		await process_frame
	eye.terminal.drive_goal = Vector2.INF
	eye.markers.refresh()
	check(eye.markers.goal_mark.is_empty(), "no spot, no mark")
	var far := aim(12.0, 0.0)
	check(not far.is_empty() and far["foot"].is_finite() and not far["under"], "a spot ahead stands in the picture: %s" % far)
	check(String(far.get("text", "")) == "DRIVE HERE  12 m, AHEAD", "it says how far and where: %s" % far)
	var left := aim(12.0, -12.0)
	check(left["foot"].x < far["foot"].x and left["text"].contains("LEFT"), "a spot to the left stands to the left")
	var aside := aim(6.0, -100.0)
	check(not aside["foot"].is_finite() and aside["side"] == -1 and aside["text"].contains("100° LEFT"), "out of view to the left: an arrow on the left edge: %s" % aside)
	var back := aim(6.0, 170.0)
	check(back["side"] == 1 and back["text"].contains("170° RIGHT"), "behind: an arrow the shorter way round")
	var near := aim(0.9, 0.0)
	check(near["foot"].is_finite() and near["under"], "just ahead, under the picture: the pin stands on its lower edge: %s" % near)
	check(aim(0.1, 0.0).is_empty(), "the mark goes away on arrival")
	aim(12.0, 0.0)
	eye.terminal.menu.show()
	eye.markers.refresh()
	check(not eye.markers.visible, "the onboard computer hides it")
	# The steps that name a drive carry the spot along with the words.
	var t: Node = eye.terminal
	var step: Dictionary = t.look_step("Why.", "hold W to drive 3 m", Vector2(1, 2))
	check(step["to"] == Vector2(1, 2) and not t.look_step("Why.", "press B").has("to"), "a drive step carries its spot")
	print("DRIVE_MARKER_%s checks=%d failures=%d" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
