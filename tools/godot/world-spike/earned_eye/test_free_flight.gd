extends SceneTree
## Steering in orbit (docs/FREE_FLIGHT_MK1.md): what the keys ask for, which way things lie,
## what the player is told, and that the view passes from the launch without a jerk.
## The flight itself is flown, with these keys and by these words, in test_guided_start.gd.
const Flight := preload("res://earned_eye/free_flight.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FREE_FLIGHT_FAIL ", label)

func info(more := {}) -> Dictionary:
	var out := {"position_m":Vector3.ZERO, "velocity_mps":Vector3.ZERO, "rate_rps":Vector3.ZERO, "attitude":Quaternion.IDENTITY,
		"gas_kg":38.0, "scheme":"flight-assist", "scheme_name":"Flight Assist", "stern_m":Vector3(236, -30, 22),
		"stern_axis":Vector3(0.6, 0.8, 0), "stern_up":Vector3(0, 0, 1), "stern_half_length_m":3.8, "stern_gap_m":234.0, "stern_found":false, "bump_mps":0.0}
	out.merge(more, true)
	return out

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	check(Flight.wanted({KEY_W:true, KEY_A:true}) == [Vector3(1, 0, 0), Vector3(0, 0, 1), false], "W pushes ahead while A turns left")
	check(Flight.wanted({KEY_W:true, KEY_S:true})[0] == Vector3.ZERO, "opposite keys cancel out")
	check(Flight.wanted({KEY_A:true, KEY_LEFT:true})[1] == Vector3(0, 0, 1), "two keys for one turn are not twice the turn")
	check(Flight.wanted({KEY_SPACE:true})[2], "Space brakes")
	# The mouse asks for a rate of turn, and the jets make up the difference.
	check(Flight.aimed(Vector2(0.02, 0.02), Vector3.ZERO) == Vector3.ZERO, "a pointer at the middle asks for nothing")
	check(Flight.aimed(Vector2(1, 0), Vector3.ZERO).z == -1.0 and Flight.aimed(Vector2(0, -1), Vector3.ZERO).y == -1.0, "right of the middle turns right, above it lifts the nose")
	check(Flight.aimed(Vector2(0.5, 0), Vector3(0, 0, -0.6)).z > 0.0, "a turn faster than asked is slowed")
	check(Flight.aimed(Vector2.ZERO, Vector3(0, 0, 0.3)).z < -0.9 and Flight.aimed(Vector2.ZERO, Vector3(0.3, 0, 0)).x == 0.0, "at the middle it stops the turn, and leaves the roll to the keys")
	var flight: Node3D = Flight.new()
	root.add_child(flight)
	var at := Vector3(12000, 2000, -40)
	check(flight.sync({}, at, Vector3.FORWARD, 0.1) == at and not flight.visible and flight.aft == null, "before orbit nothing is moved, drawn or built")
	# Facing east and a little up, as a launch leaves it.
	check(flight.sync(info(), at, Vector3(1, 0.3, 0), 0.0).is_equal_approx(at), "it starts where the engine stopped")
	check(flight.visible and flight.aft != null, "the rest of the probe is there")
	check((flight.axes*Vector3.RIGHT).is_equal_approx(Vector3.RIGHT) and (flight.axes*Vector3.BACK).is_equal_approx(Vector3.UP), "ahead is level and up is up")
	check((flight.axes*Vector3.UP).is_equal_approx(Vector3.FORWARD), "left is left")
	check((flight.hull()*Vector3.FORWARD).is_equal_approx(Vector3.RIGHT) and (flight.hull()*Vector3.UP).is_equal_approx(Vector3.UP), "the hull points ahead")
	check(flight.aft.global_position.is_equal_approx(at + Vector3(236, 22, 30)), "the stern is ahead, to the right and above")
	var torn: Vector3 = flight.aft.global_transform*Vector3(0, 0, -3.8)
	check(torn.is_equal_approx(at + flight.axes*flight.to_break()), "the drawn break is where the flight says it is")
	check(flight.advice().begins_with("hold D to turn right") and flight.bearing(flight.to_break()).x < 0.0, "it says to turn toward it")
	# Which way each key turns the hull, as native turns it.
	flight.sync(info({"attitude":Quaternion(Vector3(0, 0, 1), 0.2)}), at, Vector3.RIGHT, 0.0)
	check((flight.hull()*Vector3.FORWARD).z < -0.1, "a left turn swings the nose left")
	flight.sync(info({"attitude":Quaternion(Vector3(0, 1, 0), -0.2)}), at, Vector3.RIGHT, 0.0)
	check((flight.hull()*Vector3.FORWARD).y > 0.1, "the up arrow lifts the nose")
	flight.sync(info({"attitude":Quaternion(Vector3(1, 0, 0), 0.2)}), at, Vector3.RIGHT, 0.0)
	check((flight.hull()*Vector3.RIGHT).y < -0.1, "E drops the right side")
	# The hand-over.
	var before := Basis.looking_at(Vector3(1, -0.4, 0.3))
	var straight: Node3D = Flight.new()
	root.add_child(straight)
	straight.sync(info(), at, Vector3.RIGHT, 0.0)
	check(straight.gaze(before).is_equal_approx(before), "the view starts where the launch left it")
	var last: Basis = before
	var worst := 0.0
	for i in 90:
		straight.sync(info(), at, Vector3.RIGHT, 0.05)
		var now: Basis = straight.gaze(before)
		worst = maxf(worst, rad_to_deg(last.get_rotation_quaternion().angle_to(now.get_rotation_quaternion()))/0.05)
		last = now
	check(last.is_equal_approx(straight.hull()) and worst < 25.0, "and settles on the hull's own way: %.0f degrees a second" % worst)
	# What it says.
	var toward: Vector3 = straight.to_break().normalized()
	var aimed := Quaternion(Vector3(1, 0, 0), toward)
	var cases := {
		"hold W":{"attitude":aimed},
		"let go and coast":{"attitude":aimed, "velocity_mps":toward*4.0},
		"hold F to stop drifting up":{"attitude":aimed, "velocity_mps":toward + Vector3(0, 0, 2)},
		"too fast: hold Space":{"attitude":aimed, "velocity_mps":toward*4.0, "stern_gap_m":20.0},
		"press H: your hauler":{"gas_kg":0.0, "adrift":true}}
	for words in cases:
		straight.doing = ""
		straight.sync(info(cases[words]), at, Vector3.RIGHT, 0.0)
		check(straight.advice().begins_with(words), "%s: %s" % [words, straight.advice()])
	straight.sync(info({"attitude":aimed, "velocity_mps":toward*4.0, "stern_gap_m":20.0}), at, Vector3.RIGHT, 0.0)
	check(straight.order().begins_with("Too fast") and straight.prompt().contains("4.0 m/s"), "it warns before a hard knock")
	straight.sync(info({"attitude":aimed*Quaternion(Vector3(0, 0, 1), deg_to_rad(7.0)), "velocity_mps":toward*3.5}), at, Vector3.RIGHT, 0.0)
	check(straight.advice().begins_with("hold D"), "a turn starts when it is well off")
	straight.sync(info({"attitude":aimed*Quaternion(Vector3(0, 0, 1), deg_to_rad(4.0)), "velocity_mps":toward*3.5}), at, Vector3.RIGHT, 0.0)
	check(straight.advice().begins_with("hold D"), "and goes on until it is done, not just less wrong")
	straight.sync(info({"velocity_mps":-toward}), at, Vector3.RIGHT, 0.0)
	check(straight.prompt().contains("falling behind at 1.0 m/s"), "it says when the gap opens")
	straight.key(KEY_W, true)
	straight.sync({}, at, Vector3.RIGHT, 0.1)
	check(straight.held.is_empty() and not straight.visible, "back in the basin no key stays held")
	straight.sync(info(), at, Vector3.RIGHT, 0.0)
	check(straight.order().begins_with("Hold D to turn right"), "the view itself says what to do")
	print("FREE_FLIGHT_VIEW checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
