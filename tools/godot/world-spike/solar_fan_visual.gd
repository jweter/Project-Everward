extends RefCounted
## Visual-only adapter for the two independently replaceable Prime solar fans.
##
## The simulation is authoritative for gimbal_rad (solar_power.hpp; PR #488).
## This adapter NEVER computes sunlight, changes energy, requests thrust, or
## changes the hull pose. Missing/unapproved GLBs are deliberately tolerated.
##
## Right-handed coordinate mapping at the interop boundary:
## simulation +X (hull forward) -> Godot -Z (hull forward)
## simulation +Y (panel zero normal) -> Godot +X
## simulation +Z -> Godot -Y
## Therefore a positive angle about simulation +X maps to a positive local
## rotation about Godot -Z. This mapping needs parity verification with actual
## GDExtension simulation attitude/angle exposure before live hookup.

const SIDES: Array[String] = ["dorsal", "ventral"]
const PIVOT_NAME := "solar_tracker_roll"
const GODOT_FORWARD_AXIS := Vector3.FORWARD

var _rotors: Dictionary = {}
var _zero_basis: Dictionary = {}


func bind_fan(side: String, part: Node3D) -> bool:
	if not SIDES.has(side) or part == null or not is_instance_valid(part):
		return false
	var motor := part.find_child(PIVOT_NAME, true, false)
	if not (motor is Node3D):
		return false
	var rotor := motor as Node3D
	_rotors[side] = rotor
	_zero_basis[side] = rotor.transform.basis
	return true


func has_fan(side: String) -> bool:
	return _rotors.has(side) and is_instance_valid(_rotors[side])


func apply_authoritative_angle(side: String, simulation_gimbal_rad: float) -> bool:
	# Only the exact simulation angle is accepted, never an estimated render
	# angle that could diverge from the physical power and damage state.
	if not has_fan(side) or not is_finite(simulation_gimbal_rad):
		return false
	var rotor := _rotors[side] as Node3D
	var reference := _zero_basis[side] as Basis
	var radians := wrapf(simulation_gimbal_rad, -PI, PI)
	# Applying repeatedly is absolute (from zero), not additive each frame.
	rotor.transform.basis = reference * Basis(GODOT_FORWARD_AXIS, radians)
	return true


func unbind_fan(side: String) -> void:
	# Hardware can be replaced at runtime; any future bind uses the new source.
	_rotors.erase(side)
	_zero_basis.erase(side)


func clear() -> void:
	_rotors.clear()
	_zero_basis.clear()
