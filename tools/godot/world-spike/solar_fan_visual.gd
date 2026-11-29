extends RefCounted
## Visual-only receiver for Claude's authoritative two-axis SolarArray state.
##
## C++ simulation (PRs #488 and #491) owns gimbal_rad and tilt_rad. This
## adapter never computes sunlight, changes energy, commands thrusters, or
## rotates the probe hull. The shipping model is not staged by this script.
##
## IMPORTANT: use the *existing* main.gd::_sim_to_godot convention:
## sim (x,y,z) -> Godot (y,z,-x). Its determinant is -1, so it is a
## reflection, NOT a proper right-handed basis rotation. Angular signs invert.
## simulation +X (forward) -> Godot -Z (forward)
## simulation +Y (tilt axis) -> Godot +X
## simulation +Z -> Godot +Y
## Thus C++ Rx(gimbal)*Ry(tilt) -> Godot R(-Z,-gimbal)*R(+X,-tilt).
## The dorsal hub must move from ABOVE to PORT (-Godot X) at gimbal +90 deg.
## Tests use that observable against the owner's actual imported GLBs.

const SIDES: Array[String] = ["dorsal", "ventral"]
const ROLL_NODE := "solar_tracker_roll"
const TILT_NODE := "solar_tracker_tilt"
const GODOT_LONGITUDINAL_AXIS := Vector3.FORWARD
const GODOT_TILT_AXIS := Vector3.RIGHT

var _rolls: Dictionary = {}
var _roll_zeros: Dictionary = {}
var _tilts: Dictionary = {}
var _tilt_zeros: Dictionary = {}


func bind_fan(side: String, part: Node3D) -> bool:
	if not SIDES.has(side) or part == null or not is_instance_valid(part):
		return false
	var motor := part.find_child(ROLL_NODE, true, false)
	if not (motor is Node3D):
		return false
	var roll := motor as Node3D
	# Rebinding the same, already-rotated hardware must not silently change
	# its zero datum. Only actual replacement refreshes the reference basis.
	if has_fan(side) and _rolls[side] == roll:
		return true
	_rolls[side] = roll
	_roll_zeros[side] = roll.transform.basis
	var tilt := roll.find_child(TILT_NODE, true, false)
	if tilt is Node3D:
		_tilts[side] = tilt
		_tilt_zeros[side] = (tilt as Node3D).transform.basis
	else:
		_tilts.erase(side)
		_tilt_zeros.erase(side)
	return true


func has_fan(side: String) -> bool:
	return _rolls.has(side) and is_instance_valid(_rolls[side])


func has_independent_tilt_joint(side: String) -> bool:
	return _tilts.has(side) and is_instance_valid(_tilts[side])


func apply_authoritative_pose(side: String, simulation_gimbal_rad: float,
		simulation_tilt_rad: float) -> bool:
	if not has_fan(side) or not is_finite(simulation_gimbal_rad) or not is_finite(simulation_tilt_rad):
		return false
	var roll := _rolls[side] as Node3D
	var roll_zero := _roll_zeros[side] as Basis
	var roll_rotation := Basis(GODOT_LONGITUDINAL_AXIS, -wrapf(simulation_gimbal_rad, -PI, PI))
	var tilt_rotation := Basis(GODOT_TILT_AXIS, -wrapf(simulation_tilt_rad, -PI, PI))
	if has_independent_tilt_joint(side):
		# Hardware's two serial pivots: roll about the hull's spine,
		# then tilt around the array's own transverse hinge.
		var tilt := _tilts[side] as Node3D
		roll.transform.basis = roll_zero * roll_rotation
		tilt.transform.basis = (_tilt_zeros[side] as Basis) * tilt_rotation
	else:
		# Existing #489 source GLB has only the roll pivot. This produces
		# the correct two-angle FINAL VISUAL ORIENTATION, but the geometry
		# is not yet a physically independent replaceable tilt-bearing.
		# Do not treat this fallback as finished mechanical artwork.
		roll.transform.basis = roll_zero * roll_rotation * tilt_rotation
	return true


func apply_authoritative_angle(side: String, simulation_gimbal_rad: float) -> bool:
	# Compatibility for PR #488's one-axis state; new code should supply
	# both angles from the authoritative PR #491 runtime bridge.
	return apply_authoritative_pose(side, simulation_gimbal_rad, 0.0)


func unbind_fan(side: String) -> void:
	_rolls.erase(side)
	_roll_zeros.erase(side)
	_tilts.erase(side)
	_tilt_zeros.erase(side)


func clear() -> void:
	_rolls.clear()
	_roll_zeros.clear()
	_tilts.clear()
	_tilt_zeros.clear()
