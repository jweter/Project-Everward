extends SceneTree
# Hardware-independent regression: validates the actual gamepad input adapter,
# not a claim that a physical controller was plugged into the Windows laptop.
const Pad = preload("res://gamepad_controls.gd")
var failures: Array[String] = []
var checks := 0

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("GAMEPAD_TEST_FAIL " + message)

func _near(actual: float, expected: float, tol: float = 0.002) -> bool:
	return absf(actual - expected) < tol

func _initialize() -> void:
	var zero: Vector3 = Pad.motion_from_axes(0.02, -0.10, 0.04, 0.02)
	_check(zero == Vector3.ZERO, "drift and trigger rest must be motionless")
	_check(_near(Pad.stick(0.18), 0.0), "deadzone boundary is zero")
	_check(_near(Pad.stick(-0.18), 0.0), "negative deadzone boundary is zero")
	_check(_near(Pad.stick(1.0), 1.0), "full positive stick throw")
	_check(_near(Pad.stick(-1.0), -1.0), "full negative stick throw")
	_check(_near(Pad.stick(0.59), -Pad.stick(-0.59)), "symmetric signed stick")
	_check(Pad.motion_from_axes(0.0, -1.0, 0.0, 0.0) == Vector3(1, 0, 0),
		"left stick UP is forward simulation thrust")
	_check(Pad.motion_from_axes(1.0, 0.0, 0.0, 0.0) == Vector3(0, 1, 0),
		"left stick RIGHT is local strafe")
	_check(Pad.motion_from_axes(0.0, 1.0, 0.0, 0.0) == Vector3(-1, 0, 0),
		"left stick DOWN is reverse")
	_check(Pad.motion_from_axes(0.0, 0.0, 1.0, 0.0) == Vector3(0, 0, -1),
		"left trigger descends")
	_check(Pad.motion_from_axes(0.0, 0.0, 0.0, 1.0) == Vector3(0, 0, 1),
		"right trigger ascends")
	_check(Pad.motion_from_axes(0.0, 0.0, 1.0, 1.0) == Vector3.ZERO,
		"equal trigger pressure cancels vertical thrust")
	_check(_near(Vector2(Pad.motion_from_axes(1, -1, 0, 0).x,
		Pad.motion_from_axes(1, -1, 0, 0).y).length(), 1.0),
		"diagonal movement capped to one stick throw")
	_check(Pad.look_from_axes(1, -1).length() <= 1.001,
		"diagonal look rate capped")
	_check(Pad.look_from_axes(0.03, -0.04) == Vector2.ZERO,
		"tiny right-stick movement cannot rotate probe")
	var binding: Dictionary = {
		JOY_BUTTON_A: KEY_G, JOY_BUTTON_X: KEY_R, JOY_BUTTON_Y: KEY_P,
		JOY_BUTTON_B: KEY_NONE,
		JOY_BUTTON_LEFT_SHOULDER: KEY_T, JOY_BUTTON_RIGHT_SHOULDER: KEY_Y,
		JOY_BUTTON_DPAD_LEFT: KEY_1, JOY_BUTTON_DPAD_RIGHT: KEY_2,
		JOY_BUTTON_DPAD_UP: KEY_BRACKETRIGHT, JOY_BUTTON_DPAD_DOWN: KEY_BRACKETLEFT,
		JOY_BUTTON_START: KEY_TAB
	}
	for button in binding:
		_check(Pad.action_key(int(button)) == int(binding[button]),
			"wrong action mapping for gamepad button %d" % int(button))
	_check(Pad.action_key(9999) == KEY_NONE, "unrecognized button must be inert")
	_check(Pad.input_allowed(false, false, false, false),
		"ordinary interactive flight enables controller input")
	_check(not Pad.input_allowed(true, false, false, false),
		"scripted benchmarks cannot accept live controller input")
	_check(not Pad.input_allowed(false, true, false, false),
		"controltest must ignore an attached gamepad while driving synthetic keys")
	_check(not Pad.input_allowed(false, false, true, false),
		"selftest-sim must ignore analogue controller thrust and look")
	_check(not Pad.input_allowed(false, false, false, true),
		"selftest-input must ignore live controller events")
	_check(Pad.read_motion(-1) == Vector3.ZERO and Pad.read_look(-1) == Vector2.ZERO,
		"absent controller may never generate phantom flight")
	_check(not Pad.brake_pressed(-1) and not Pad.boost_pressed(-1),
		"absent controller may never brake/boost")

	# This is a scene script parse gate, not an actual gamepad hardware test.
	var entry: Variant = load("res://main.gd")
	_check(entry is GDScript and (entry as GDScript).can_instantiate(),
		"real world-spike entrypoint must parse with gamepad integration")
	if failures.is_empty():
		print("GAMEPAD_CONTROLS_PASS checks=%d device=synthetic main=parse" % checks)
	quit(0 if failures.is_empty() else 1)
