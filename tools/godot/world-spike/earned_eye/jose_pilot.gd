extends RefCounted
## José at the controls in orbit: he flies the whole probe to the rock and keeps it there,
## by the same advice the player reads. Any flying key or the mouse takes the controls back.
## He goes back once the rock has drifted this far, and rests again well inside it.
const LEAVE_M := 32.0
const CLOSE_M := 14.0
const TOO_CLOSE_M := 7.0
var on := false
var beside := false

func blocker(flight: Node3D) -> String:
	if flight.info.is_empty() or not flight.whole():
		return "José can hold you beside the rock once you are one hull again"
	if flight.plotted() or flight.under_way() or flight.in_ring or flight.arriving > 0.0:
		return "José cannot take over on the way to another place"
	if float(flight.info["gas_kg"]) <= 0.0:
		return "There is no gas to fly with"
	return ""

func toggle(flight: Node3D) -> String:
	if on:
		on = false
		flight.let_go()
		return "You have the controls."
	var why := blocker(flight)
	if why != "":
		return why + "."
	on = true
	beside = false
	flight.to_old = false      # he keeps to rocks
	return "José flies you to the rock and keeps you beside it. Any flying key takes the controls back."

## The keys he holds now, as the player would.
func keys(flight: Node3D) -> Dictionary:
	if blocker(flight) != "":
		on = false
		return {}
	if flight.held_still():
		return {}
	var gap: float = flight.gap()
	if beside and gap > LEAVE_M:
		beside = false
	elif not beside and gap < CLOSE_M:
		beside = true
	if beside:
		if gap < TOO_CLOSE_M and flight.closing() > -0.15:
			return away(flight)
		# The least creep adds up over an hour, so he keeps the brake on.
		return {KEY_SPACE:true} if gap >= TOO_CLOSE_M + 1.0 or flight.closing() > -0.1 else {}
	flight.advice()
	var to: Vector2 = flight.bearing(flight.to_goal())
	match String(flight.doing):
		"stop", "slow":
			return {KEY_SPACE:true}
		"push":
			return {KEY_W:true}
		"turn":
			return {(KEY_A if to.x > 0.0 else KEY_D):true}
		"tip":
			return {(KEY_UP if to.y > 0.0 else KEY_DOWN):true}
		"drift":
			var off: Vector3 = Basis(flight.info["attitude"] as Quaternion).inverse()*((flight.info["velocity_mps"] as Vector3) - flight.to_goal().normalized()*flight.closing())
			if absf(off.y) > absf(off.z):
				return {(KEY_C if off.y > 0.0 else KEY_Z):true}
			return {(KEY_F if off.z > 0.0 else KEY_R):true}
		"still":
			var rate: Vector3 = flight.info["rate_rps"]
			if absf(rate.z) > absf(rate.y):
				return {(KEY_D if rate.z > 0.0 else KEY_A):true}
			return {(KEY_UP if rate.y > 0.0 else KEY_DOWN):true}
	return {}

## Straight away from the rock, by whichever jets point there, without turning the hull.
func away(flight: Node3D) -> Dictionary:
	var out: Vector3 = -(Basis(flight.info["attitude"] as Quaternion).inverse()*flight.to_goal()).normalized()
	var side := out.abs().max_axis_index()
	return {[[KEY_W, KEY_S], [KEY_Z, KEY_C], [KEY_R, KEY_F]][side][0 if out[side] > 0.0 else 1]:true}

func line(flight: Node3D) -> String:
	return "José keeps you beside the rock" if beside or flight.held_still() else "José flies you to the rock. Any flying key takes over"
