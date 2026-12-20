extends RefCounted
## Presentation-only graphics preset checks (GRAPHICS_SCALABILITY_STANDARD).
const VisualQuality = preload("res://earned_eye/visual_quality.gd")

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
	return results
