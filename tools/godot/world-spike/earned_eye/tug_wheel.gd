extends RefCounted
## The player at the controls of the tug that puts a station module in its place
## (docs/STATION_MODULES_MK1.md). Native flies it; this passes the keys on and finds the words.
## As in free flight: W S ahead and back, A D sideways, R F up and down.
const KEYS := {KEY_W:Vector3i(0, 0, -1), KEY_UP:Vector3i(0, 1, 0), KEY_S:Vector3i(0, 0, 1), KEY_DOWN:Vector3i(0, -1, 0),
	KEY_A:Vector3i(-1, 0, 0), KEY_LEFT:Vector3i(-1, 0, 0), KEY_D:Vector3i(1, 0, 0), KEY_RIGHT:Vector3i(1, 0, 0),
	KEY_R:Vector3i(0, 1, 0), KEY_F:Vector3i(0, -1, 0)}

var info: Dictionary = {}          # get_tug; empty while nobody flies it
var held: Dictionary = {}
var placed := false                # it has just locked on, until somebody has read this

func flying() -> bool:
	return not info.is_empty()

func read(sim: Object) -> void:
	var was := flying()
	info = sim.get_tug() if sim.has_method("get_tug") else {}
	if info.is_empty():
		held.clear()
		placed = placed or was and String(sim.get_works()["station"]["adrift"]) == ""

func take(sim: Object) -> bool:
	held.clear()
	var ok: bool = sim.fly_tug()
	read(sim)
	placed = false
	return ok

func let_go(sim: Object) -> void:
	sim.let_go_tug()
	read(sim)

func asked() -> Vector3i:
	var ask := Vector3i.ZERO
	for code in held:
		ask += KEYS[code]
	return ask.clamp(-Vector3i.ONE, Vector3i.ONE)

func steer(sim: Object, still: bool) -> void:
	if not flying():
		return
	if still:
		held.clear()
	var ask := asked()
	sim.steer_tug(ask.x, ask.y, ask.z)

## Returns what to tell the player.
func key(sim: Object, code: int, pressed: bool) -> String:
	if code in KEYS:
		if pressed:
			held[code] = true
		else:
			held.erase(code)
		return ""
	if pressed and code in [KEY_E, KEY_BACKSPACE, KEY_L, KEY_K]:
		let_go(sim)
		return "You let go of the tug. K, when you want it back in place."
	return ""

func lined_up() -> bool:
	return flying() and float(info["off_m"]) <= float(info["latch_m"])

func slow() -> bool:
	return flying() and absf((info["velocity_mps"] as Vector3).z) <= float(info["latch_mps"])

static func aside(at: Vector3) -> String:
	var parts: Array = []
	if absf(at.x) > 0.3:
		parts.append("%.1f m %s" % [absf(at.x), "left" if at.x > 0.0 else "right"])
	if absf(at.y) > 0.3:
		parts.append("%.1f m %s" % [absf(at.y), "down" if at.y > 0.0 else "up"])
	return " and ".join(parts)

func prompt() -> String:
	if String(info["stopped"]) != "":
		return String(info["stopped"]) + ". Try again"
	var at: Vector3 = info["at_m"]
	var go := aside(at)
	var in_mps := -(info["velocity_mps"] as Vector3).z
	if go != "":
		return "%s%.0f m from its place. Its place lies %s" % ["Slow down: " if at.z < 4.0 and in_mps > 0.2 else "", at.z, go]
	if in_mps > float(info["latch_mps"]) and at.z < 8.0:
		return "%.1f m. Too fast for the latches: let go of W" % at.z
	if in_mps < 0.05:
		return "Right in front of it. %.1f m to go: W%s" % [at.z, ", gently" if at.z < 8.0 else ""]
	return "Right in front of it. %.1f m to go, at %.1f m/s" % [at.z, in_mps]

func key_list() -> Array:
	return [["W S", "in, out"], ["A D", "sideways"], ["R F", "up, down"], ["E", "let go"], ["Tab", "onboard computer"], ["F6", "report a problem"]]
