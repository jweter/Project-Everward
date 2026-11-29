extends RefCounted
# Godot 4 standard joypad mapping, Xbox button names (PlayStation glyphs differ).
# This is an INPUT ADAPTER ONLY. Authoritative flight, mining, power, and
# Fix_It mechanics remain in EverwardSim and first_loop.gd.
const DEADZONE := 0.18
const TRIGGER_DEADZONE := 0.08
const LOOK_DEGREES_PER_SECOND := 95.0

static func input_allowed(scripted: bool, controltest: bool,
		selftest_sim: bool, selftest_input: bool) -> bool:
	# Control-test and selftest modes deliberately run the real manual loop
	# with synthetic keyboard/mouse events. A connected physical gamepad must
	# not contaminate their deterministic expectations.
	return not (scripted or controltest or selftest_sim or selftest_input)

static func primary_device() -> int:
	var ids: Array[int] = Input.get_connected_joypads()
	return ids[0] if not ids.is_empty() else -1

# Remove drift without losing full stick throw. An absent controller produces
# zero motion, not a ghost command or a fallback to unrelated keyboard events.
static func stick(value: float) -> float:
	var value_clamped := clampf(value, -1.0, 1.0)
	var amount := absf(value_clamped)
	if amount <= DEADZONE:
		return 0.0
	return (1.0 if value_clamped > 0.0 else -1.0) * (amount - DEADZONE) / (1.0 - DEADZONE)

static func trigger(value: float) -> float:
	var amount := clampf(value, 0.0, 1.0)
	if amount <= TRIGGER_DEADZONE:
		return 0.0
	return (amount - TRIGGER_DEADZONE) / (1.0 - TRIGGER_DEADZONE)

# Return SIMULATION-FRAME velocity axes: +X forward, +Y right, +Z upward.
# Left stick up is negative Godot-axis Y; triggers provide analogue vertical
# translation. Clamp diagonal stick motion to avoid a 41% speed advantage.
static func motion_from_axes(left_x: float, left_y: float,
		left_trigger: float, right_trigger: float) -> Vector3:
	var planar := Vector2(-stick(left_y), stick(left_x)).limit_length(1.0)
	return Vector3(planar.x, planar.y, trigger(right_trigger) - trigger(left_trigger))

# +X looks right and +Y looks down, matching mouse relative pixel direction.
static func look_from_axes(right_x: float, right_y: float) -> Vector2:
	return Vector2(stick(right_x), stick(right_y)).limit_length(1.0)

static func read_motion(device: int) -> Vector3:
	if device < 0:
		return Vector3.ZERO
	return motion_from_axes(
		Input.get_joy_axis(device, JOY_AXIS_LEFT_X),
		Input.get_joy_axis(device, JOY_AXIS_LEFT_Y),
		Input.get_joy_axis(device, JOY_AXIS_TRIGGER_LEFT),
		Input.get_joy_axis(device, JOY_AXIS_TRIGGER_RIGHT))

static func read_look(device: int) -> Vector2:
	if device < 0:
		return Vector2.ZERO
	return look_from_axes(
		Input.get_joy_axis(device, JOY_AXIS_RIGHT_X),
		Input.get_joy_axis(device, JOY_AXIS_RIGHT_Y))

static func brake_pressed(device: int) -> bool:
	return device >= 0 and Input.is_joy_button_pressed(device, JOY_BUTTON_B)

static func boost_pressed(device: int) -> bool:
	return device >= 0 and Input.is_joy_button_pressed(device, JOY_BUTTON_LEFT_STICK)

# Joypad actions reuse the EXACT existing FirstLoop.keycode command path;
# no second mining/policy/autopilot implementation in GDScript.
static func action_key(button: int) -> int:
	match button:
		JOY_BUTTON_A: return KEY_G           # mine selected deposit
		JOY_BUTTON_X: return KEY_R           # scan / cancel scan
		JOY_BUTTON_Y: return KEY_P           # Jose approach / cancel
		JOY_BUTTON_LEFT_SHOULDER: return KEY_T    # deploy/stow selected arm
		JOY_BUTTON_RIGHT_SHOULDER: return KEY_Y   # attach/detach tool
		JOY_BUTTON_DPAD_LEFT: return KEY_1   # port arm
		JOY_BUTTON_DPAD_RIGHT: return KEY_2  # starboard arm
		JOY_BUTTON_DPAD_UP: return KEY_BRACKETRIGHT
		JOY_BUTTON_DPAD_DOWN: return KEY_BRACKETLEFT
		JOY_BUTTON_START: return KEY_TAB     # systems panel
		_: return KEY_NONE
