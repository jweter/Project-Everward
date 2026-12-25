extends RefCounted
## The player at the wheel of a digger on the space rock (docs/DIGGER_DRIVE_MK1.md). Native says
## where it is, what stops it and what the ground is worth; this passes the keys on and finds the words.
const KEYS := {KEY_W:Vector2i(1, 0), KEY_UP:Vector2i(1, 0), KEY_S:Vector2i(-1, 0), KEY_DOWN:Vector2i(-1, 0),
	KEY_A:Vector2i(0, 1), KEY_LEFT:Vector2i(0, 1), KEY_D:Vector2i(0, -1), KEY_RIGHT:Vector2i(0, -1)}
const GROUND := {"ice":"clean ice", "iron":"bare iron"}

var info: Dictionary = {}          # get_digger_drive; empty while nobody is at a wheel
var held: Dictionary = {}
var said := ""                     # what the last key came to, until the next move

func driving() -> bool:
	return not info.is_empty()

func which() -> int:
	return int(info.get("which", -1))

func read(sim: Object) -> void:
	info = sim.get_digger_drive() if sim.has_method("get_digger_drive") else {}
	if info.is_empty():
		held.clear()

func take(sim: Object, one: int) -> bool:
	held.clear()
	said = ""
	var ok: bool = sim.drive_digger(one)
	read(sim)
	return ok

func let_go(sim: Object) -> void:
	sim.let_go_digger()
	read(sim)

func steer(sim: Object, still: bool) -> void:
	if not driving():
		return
	if still:
		held.clear()
	var ask := Vector2i.ZERO
	for code in held:
		ask += KEYS[code]
	sim.steer_digger(clampi(ask.x, -1, 1), clampi(ask.y, -1, 1))

## Every key is for the digger, apart from the ones for the game itself. Returns what to tell the player.
func key(sim: Object, code: int, pressed: bool, diggers: int) -> String:
	if code in KEYS:
		if pressed:
			held[code] = true
			said = ""
		else:
			held.erase(code)
		return ""
	if not pressed:
		return ""
	match code:
		KEY_F:
			if String(info["blocker"]) != "":
				said = String(info["blocker"]) + "."
				return ""
			var on := String(info["on"])
			if sim.digger_dig_here():
				read(sim)
				return "It digs %s now, twice as much as on common ground." % GROUND[on] if on != "" else "It digs here now. The ground is no richer than by the dock."
		KEY_Q:
			if diggers < 2:
				said = "There is no other digger."
			else:
				take(sim, (which() + 1) % diggers)
		KEY_E, KEY_BACKSPACE, KEY_L:
			let_go(sim)
			return "The digger crawls back to its place and digs on."
	return ""

static func side(turn: float) -> String:
	var a := rad_to_deg(turn)
	return "straight ahead" if absf(a) < 12.0 else "behind you" if absf(a) > 140.0 else "%.0f° to the %s" % [absf(a), "left" if a > 0.0 else "right"]

func prompt() -> String:
	if said != "":
		return said
	if String(info["stopped"]) != "":
		return String(info["stopped"]) + ". Turn, or back away with S"
	if String(info["on"]) != "":
		return "This is %s. Press F, and it digs twice as much here" % GROUND[info["on"]] if String(info["blocker"]) == "" else String(info["blocker"])
	if String(info["lead"]) == "":
		return "Every rich place within reach has its digger"
	return "%s %.0f m off, %s" % [String(GROUND[info["lead"]]).capitalize().replace(" I", " i"), float(info["lead_m"]), side(float(info["lead_rad"]))]

func key_list(diggers: int) -> Array:
	var keys: Array = [["W S", "drive"], ["A D", "turn"], ["F", "dig here"]]
	if diggers > 1:
		keys.append(["Q", "next digger"])
	return keys + [["E", "let go"], ["Tab", "onboard computer"], ["F6", "report a problem"]]
