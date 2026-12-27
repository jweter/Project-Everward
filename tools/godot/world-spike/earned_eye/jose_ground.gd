extends RefCounted
## José Take the Wheel, first ground slice (docs/JOSE_TAKE_THE_WHEEL.md).
## José only chains the same native, prepaid 400 J drive pulses the player can
## press by hand, aimed with start_ground_trial_to so the simulation itself
## brakes at the stop point. No teleporting, no hidden movement, no new costs.
## Pure decision logic so it can be checked without a scene.

const PULSE_J := 400.0
const ARRIVAL_M := 0.02
const MIN_PROGRESS_M := 0.002
const MAX_PULSES := 40
## The arm's work points and the thruster only line up on the drive line, facing along it.
const LINE_M := 0.005
const SQUARE_DEG := 0.05
const MIN_PROGRESS_DEG := 0.05

## One action for this frame.
## ctx: x, dest_x, trial_active, blocker, energy_j, critical_j, pulses, last_progress_m,
## and once the probe has turned: y, heading (degrees), last_turn_deg.
## Returns {action: arrived|wait|pulse|turn|stow|stop, reason, heading (turn only)}.
static func decide(ctx: Dictionary) -> Dictionary:
	var offset: float = float(ctx["dest_x"]) - float(ctx["x"])
	if bool(ctx.get("trial_active", false)):
		return {"action":"wait","reason":"Driving."}
	var y: float = float(ctx.get("y", 0.0))
	var heading: float = float(ctx.get("heading", 0.0))
	if at_place(float(ctx["x"]), y, heading, float(ctx["dest_x"])):
		return {"action":"arrived","reason":"Arrived."}
	if int(ctx.get("pulses", 0)) > 0 and float(ctx.get("last_turn_deg", 0.0)) < MIN_PROGRESS_DEG and float(ctx.get("last_progress_m", 1.0)) < MIN_PROGRESS_M:
		return {"action":"stop","reason":"The last drive pulse made no progress (contact or terrain). Control returned to you."}
	if int(ctx.get("pulses", 0)) >= MAX_PULSES:
		return {"action":"stop","reason":"Stopped after %d drive pulses without arriving. Control returned to you." % MAX_PULSES}
	var blocker: String = String(ctx.get("blocker", ""))
	if blocker == "Stow both arms":
		return {"action":"stow","reason":"Stowing both arms before driving."}
	if not blocker.is_empty():
		return {"action":"stop","reason":"Cannot drive: %s." % blocker}
	if float(ctx["energy_j"]) - PULSE_J < float(ctx["critical_j"]):
		return {"action":"stop","reason":"The next drive pulse (400 J) would drop below the critical reserve. Recharge first."}
	var wanted := course(offset, y)
	if absf(angle_difference(deg_to_rad(heading), deg_to_rad(wanted))) > deg_to_rad(SQUARE_DEG):
		return {"action":"turn","heading":wanted,"reason":"Squaring up to the drive line." if wanted == 0.0 else "Turning toward the destination."}
	return {"action":"pulse","reason":"Driving %s toward the destination." % ("+X" if offset > 0 else "-X")}

static func at_place(x: float, y: float, heading: float, dest_x: float) -> bool:
	return absf(dest_x - x) <= ARRIVAL_M and absf(y) <= LINE_M and absf(heading) <= SQUARE_DEG

## Heading that points the hull's long axis at a stop on the drive line, within a
## quarter turn of square: José backs in rather than swinging right round.
static func course(offset_x: float, y: float) -> float:
	if absf(y) <= LINE_M:
		return 0.0
	var bearing := rad_to_deg(atan2(-y, offset_x))
	if bearing > 90.0:
		bearing -= 180.0
	elif bearing < -90.0:
		bearing += 180.0
	return bearing

## Rough pulse count for the readout; each pulse moves about 0.10 to 0.2 m.
static func pulse_estimate(distance_m: float) -> Vector2i:
	if absf(distance_m) <= ARRIVAL_M:
		return Vector2i(0, 0)
	return Vector2i(ceili(absf(distance_m) / 0.2), ceili(absf(distance_m) / 0.1))

static func header(engaged: bool, destination: String) -> String:
	return "JOSÉ TAKE THE WHEEL // ENGAGED // %s" % destination if engaged else "JOSÉ TAKE THE WHEEL // pick a place you have been, then engage"

## Readout for an idle destination: direction, distance and the honest energy cost.
static func preview(x: float, dest_x: float, y: float = 0.0, heading: float = 0.0) -> String:
	var d := dest_x - x
	if at_place(x, y, heading, dest_x):
		return "You are here."
	if absf(y) > LINE_M or absf(heading) > SQUARE_DEG:
		return "%.3f m away. José turns, drives there and squares up, 400 J a pulse, prepaid. Brake or any drive control takes the wheel back." % Vector2(d, y).length()
	var n := pulse_estimate(d)
	var count := "%d" % n.x if n.x == n.y else "%d–%d" % [n.x, n.y]
	return "%.3f m %s. About %s drive pulse%s, 400 J each, prepaid. Brake or any drive control takes the wheel back." % [absf(d), "+X" if d > 0 else "-X", count, "" if n.y == 1 else "s"]

# ------------------------------------------------------------------ out in the basin
## Off the drive line José steers like the player: turn pulses to point the hull,
## then the held drive. Same native orders, same cost, no path the player lacks.
const REACHED_M := 0.15
## Beside a rock the arm needs the hull closer to its mark than that.
const MARK_M := 0.03
## He backs up this far rather than turning round for it.
const BACK_UP_M := 1.0
## Turned further off than this, he stops and points the hull again.
const AIM_DEG := 3.0
## On the ramp there is little room to either side.
const AIM_RAMP_DEG := 1.2
## At the mark he turns until the arm's side faces the work this closely.
const FACE_DEG := 1.0
## Seconds without getting nearer before he gives the wheel back.
const STUCK_S := 25.0

## One action for this frame. ctx: here, to (Vector2, native x and y), heading,
## turning, driving, in_reach, on_ramp, blocker, energy_j, floor_j, stuck_s, and
## face: the heading that puts the thing on the arm's side, once he stands at its mark.
static func roam(ctx: Dictionary) -> Dictionary:
	var way: Vector2 = Vector2(ctx["to"]) - Vector2(ctx["here"])
	if bool(ctx.get("in_reach", false)):
		return {"action":"arrived","reason":"Arrived."}
	var there: bool = way.length() <= float(ctx.get("close", REACHED_M))
	var facing: bool = not ctx.has("face") or absf(angle_difference(deg_to_rad(float(ctx["heading"])), deg_to_rad(float(ctx["face"])))) <= deg_to_rad(FACE_DEG)
	if there and facing:
		return {"action":"arrived","reason":"Arrived."}
	if float(ctx.get("stuck_s", 0.0)) > STUCK_S:
		return {"action":"stop","reason":"Something is in the way and he got no nearer. Drive round it, then ask him again."}
	if float(ctx["energy_j"]) < float(ctx["floor_j"]):
		return {"action":"stop","reason":"The battery is close to its critical reserve. Recharge first."}
	if bool(ctx.get("turning", false)):
		return {"action":"wait","reason":"Turning."}
	var blocker: String = String(ctx.get("blocker", ""))
	if not bool(ctx.get("driving", false)) and not blocker.is_empty():
		if blocker == "Stow both arms":
			return {"action":"stow","reason":"Stowing both arms before driving."}
		return {"action":"stop","reason":"Cannot drive: %s." % blocker}
	if there:
		return {"action":"brake" if bool(ctx.get("driving", false)) else "turn","heading":float(ctx["face"]),"reason":"Turning the arm's side toward it."}
	var wanted := rad_to_deg(way.angle())
	var off := absf(angle_difference(deg_to_rad(float(ctx["heading"])), deg_to_rad(wanted)))
	var back: bool = way.length() < BACK_UP_M and off > PI / 2.0
	if back:
		off = PI - off
		wanted = wrapf(wanted + 180.0, -180.0, 180.0)
	if off > deg_to_rad(AIM_RAMP_DEG if bool(ctx.get("on_ramp", false)) else AIM_DEG if way.length() > 1.0 else 3.0 * AIM_DEG):
		return {"action":"brake" if bool(ctx.get("driving", false)) else "turn","heading":wanted,"reason":"Turning toward the way ahead."}
	return {"action":"drive","throttle":-1 if back else 1,"reason":"Driving. %.0f m to go." % way.length()}
