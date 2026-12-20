extends RefCounted
## José Take the Wheel, first ground slice (docs/JOSE_TAKE_THE_WHEEL.md).
## José only chains the same native, prepaid 400 J drive pulses the player can
## press by hand, aimed with start_ground_trial_to so the simulation itself
## brakes at the stop point. No teleporting, no hidden movement, no new costs.
## Pure decision logic so it can be checked without a scene.

const PULSE_J := 400.0
const ARRIVAL_M := 0.02
const MIN_PROGRESS_M := 0.002
const MAX_PULSES := 12

## One action for this frame.
## ctx: x, dest_x, trial_active, blocker, energy_j, critical_j, pulses, last_progress_m
## Returns {action: arrived|wait|pulse|stow|stop, reason}.
static func decide(ctx: Dictionary) -> Dictionary:
	var offset: float = float(ctx["dest_x"]) - float(ctx["x"])
	if bool(ctx.get("trial_active", false)):
		return {"action":"wait","reason":"Driving."}
	if absf(offset) <= ARRIVAL_M:
		return {"action":"arrived","reason":"Arrived."}
	if int(ctx.get("pulses", 0)) > 0 and float(ctx.get("last_progress_m", 1.0)) < MIN_PROGRESS_M:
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
	return {"action":"pulse","reason":"Driving %s toward the destination." % ("+X" if offset > 0 else "-X")}

## Rough pulse count for the readout; each pulse moves about 0.10 to 0.2 m.
static func pulse_estimate(distance_m: float) -> Vector2i:
	if absf(distance_m) <= ARRIVAL_M:
		return Vector2i(0, 0)
	return Vector2i(ceili(absf(distance_m) / 0.2), ceili(absf(distance_m) / 0.1))

static func header(engaged: bool, destination: String) -> String:
	return "JOSÉ TAKE THE WHEEL // ENGAGED // %s" % destination if engaged else "JOSÉ TAKE THE WHEEL // pick a place you have been, then engage"

## Readout for an idle destination: direction, distance and the honest energy cost.
static func preview(x: float, dest_x: float) -> String:
	var d := dest_x - x
	if absf(d) <= ARRIVAL_M:
		return "You are here."
	var n := pulse_estimate(d)
	var count := "%d" % n.x if n.x == n.y else "%d–%d" % [n.x, n.y]
	return "%.3f m %s. About %s drive pulse%s, 400 J each, prepaid. Brake or any drive control takes the wheel back." % [absf(d), "+X" if d > 0 else "-X", count, "" if n.y == 1 else "s"]
