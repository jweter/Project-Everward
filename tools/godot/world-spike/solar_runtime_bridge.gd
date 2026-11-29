extends RefCounted
## Godot presentation bridge for the authoritative solar state exported by
## EverwardSim (Claude's two-axis runtime binding, PR #491). This module
## READS angles; it never solves sun tracking or changes thrust/attitude.
##
## The native binding may be absent in older build configurations. Fail
## closed (0 driven arrays) rather than inventing angles or crashing.

const SIDES: Array[String] = ["dorsal", "ventral"]


static func sync_from_sim(simulation: Object, visual: RefCounted) -> int:
	if simulation == null or visual == null or not is_instance_valid(simulation) \
			or not is_instance_valid(visual):
		return 0
	if not simulation.has_method("get_solar_state"):
		return 0
	var telemetry: Variant = simulation.call("get_solar_state")
	if not (telemetry is Dictionary):
		return 0
	var state := telemetry as Dictionary
	var driven := 0
	for side in SIDES:
		var record: Variant = state.get(side)
		if not (record is Dictionary):
			continue
		var array := record as Dictionary
		if not array.has("gimbal_rad") or not array.has("tilt_rad"):
			continue
		var roll: Variant = array["gimbal_rad"]
		var pitch: Variant = array["tilt_rad"]
		if not (typeof(roll) == TYPE_FLOAT or typeof(roll) == TYPE_INT):
			continue
		if not (typeof(pitch) == TYPE_FLOAT or typeof(pitch) == TYPE_INT):
			continue
		if not is_finite(float(roll)) or not is_finite(float(pitch)):
			continue
		if visual.apply_authoritative_pose(side, float(roll), float(pitch)):
			driven += 1
	return driven


# Explicit developer-only starter-world assumption: 1 AU irradiance, clear
# sky, no terrain/eclipse/atmospheric attenuation. Production scenarios
# must supply those physical inputs from their environment model instead.
# This call is NEVER made in ordinary test or player mode.
static func configure_solar_demo(simulation: Object,
		godot_star_direction: Vector3, irradiance_w_m2: float = 1361.0) -> bool:
	if simulation == null or not is_instance_valid(simulation):
		return false
	if not simulation.has_method("fit_mark1_solar_arrays") or \
			not simulation.has_method("set_solar_star"):
		return false
	if godot_star_direction.length_squared() <= 1e-12 or \
			not is_finite(irradiance_w_m2) or irradiance_w_m2 < 0.0:
		return false
	# This is the existing main.gd::_godot_to_sim orientation transform
	# applied to a DIRECTION, without adding the sim_origin position.
	var sun := godot_star_direction.normalized()
	var sim_sun := Vector3(-sun.z, sun.x, sun.y)
	simulation.call("fit_mark1_solar_arrays")
	simulation.call("set_solar_star", sim_sun, irradiance_w_m2, 0.0)
	return true
