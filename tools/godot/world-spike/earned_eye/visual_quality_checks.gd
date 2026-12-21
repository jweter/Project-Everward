extends RefCounted
## Presentation-only graphics preset checks (GRAPHICS_SCALABILITY_STANDARD).
const VisualQuality = preload("res://earned_eye/visual_quality.gd")
const CrashSite = preload("res://earned_eye/crash_site.gd")
const CrashGround = preload("res://earned_eye/crash_ground.gd")
const RecoveryPanel = preload("res://earned_eye/recovery_panel.gd")

static func verify() -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	results.append({"name":"graphics preset defaults to medium and reads --graphics=","ok":VisualQuality.preset_from_args(PackedStringArray()) == "medium" and VisualQuality.preset_from_args(PackedStringArray(["--graphics=LOW"])) == "low" and VisualQuality.preset_from_args(PackedStringArray(["--graphics=bogus"])) == "medium"})
	var env := Environment.new()
	var sun := DirectionalLight3D.new()
	VisualQuality.apply(env, sun, "low")
	results.append({"name":"low preset drops the costly effects but keeps tone mapping and depth haze","ok":not env.ssao_enabled and not env.ssil_enabled and not env.volumetric_fog_enabled and env.tonemap_mode == Environment.TONE_MAPPER_AGX and env.fog_enabled})
	VisualQuality.apply(env, sun, "high")
	results.append({"name":"high preset enables contact shading, bounce light and volumetric fog","ok":env.ssao_enabled and env.ssil_enabled and env.volumetric_fog_enabled})
	VisualQuality.apply_light(env, 0.0)
	results.append({"name":"haze adds no light in native darkness","ok":is_zero_approx(env.fog_light_energy) and env.fog_light_color.v < 0.05})
	VisualQuality.apply_light(env, 1.0)
	results.append({"name":"full light haze matches the lit background so the horizon blends","ok":env.fog_light_color.is_equal_approx(Color(0.34, 0.37, 0.41)) and is_equal_approx(env.fog_light_energy, 1.0)})
	sun.free()
	results.append_array(verify_ground())
	return results

static func build_ground(preset: String) -> Array:
	var site := CrashSite.new()
	site.build(RecoveryPanel.SOURCES)
	var ground := CrashGround.new()
	ground.build(site, RecoveryPanel.SOURCES, VisualQuality.PRESETS[preset])
	return [site, ground]

static func has_physics(node: Node) -> bool:
	if node is CollisionObject3D or node is CollisionShape3D:
		return true
	for child in node.get_children():
		if has_physics(child):
			return true
	return false

## Graphics pass 2 ground dressing: presentation only, seeded, clear of bodies.
static func verify_ground() -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var low: Array = build_ground("low")
	var medium: Array = build_ground("medium")
	var again: Array = build_ground("medium")
	var high: Array = build_ground("high")
	var lg: Node3D = low[1]
	var mg: Node3D = medium[1]
	var hg: Node3D = high[1]
	results.append({"name":"ground scatter scales with preset (low < medium < high)","ok":lg.placed.size() > 0 and lg.placed.size() < mg.placed.size() and mg.placed.size() < hg.placed.size()})
	results.append({"name":"ground scatter is seeded: same preset gives the same stones","ok":mg.placed == (again[1] as Node3D).placed})
	var clear := true
	for p in hg.placed:
		if not hg.clear_of_bodies(p, 0.0):
			clear = false
	for source in RecoveryPanel.SOURCES:
		var s: Vector3 = CrashSite.point(source["position"])
		for p in hg.placed:
			if Vector2(p.x, p.z).distance_to(Vector2(s.x, s.z)) < CrashGround.CLEARANCE:
				clear = false
	var cache: Vector3 = CrashSite.point(CrashSite.CACHE["native"])
	for p in hg.placed:
		if Vector2(p.x, p.z).distance_to(Vector2(cache.x, cache.z)) < 2.0*float(CrashSite.CACHE["radius"]):
			clear = false
	results.append({"name":"no scatter stone sits on a specimen, shelf, outcrop, pickup point, storage cache or native rock","ok":clear})
	var ridge_clear: bool = CrashGround.RIDGE_INNER > CrashGround.SCATTER_OUTER
	for rock in CrashSite.ROCKS:
		var c: Vector3 = CrashSite.point(rock["native"])
		if Vector2(c.x, c.z).length() + float(rock["radius"]) >= CrashGround.RIDGE_INNER:
			ridge_clear = false
	results.append({"name":"distant ridges start outside every native rock and the scatter field","ok":ridge_clear})
	var seated: bool = hg.mounds.size() == CrashSite.ROCKS.size()
	for i in range(hg.mounds.size()):
		var c: Vector3 = hg.rock_bodies[i]["center"]
		var top: float = hg.mounds[i].get_aabb().end.y
		if top > c.y - 0.3*float(hg.rock_bodies[i]["radius"]):
			seated = false
	results.append({"name":"every native rock gets a rubble apron that stays below the rock's equator","ok":seated})
	results.append({"name":"ground dressing adds no collision or physics body","ok":not has_physics(lg) and not has_physics(mg) and not has_physics(hg)})
	for pair in [low, medium, again, high]:
		(pair[1] as Node).free()
		(pair[0] as Node).free()
	return results
