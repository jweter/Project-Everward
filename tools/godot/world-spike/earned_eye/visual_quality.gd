extends RefCounted
## Data-driven graphics presets for the opening world (GRAPHICS_SCALABILITY_STANDARD).
## Presentation only: no preset changes simulation, collision, information,
## objectives or controls. Choose with the user argument --graphics=low|medium|high
## (default medium). The damaged 160x90 monochrome first eye stays exactly that;
## these settings improve tonal range, contact shading and depth within it, and
## the full-colour Hardware reconstruction.

const DEFAULT := "medium"
const PRESETS := {
	"low": {"tonemap":"agx","exposure":1.45,"ssao":false,"ssil":false,"glow":false,"fog_depth_end":60.0,"volumetric":false,"shadow_blur":0.8,"sun_angle":0.5,"scatter":500,"hull_texture":256},
	"medium": {"tonemap":"agx","exposure":1.45,"ssao":true,"ssil":false,"glow":true,"fog_depth_end":60.0,"volumetric":false,"shadow_blur":1.0,"sun_angle":0.6,"scatter":1200,"hull_texture":512},
	"high": {"tonemap":"agx","exposure":1.45,"ssao":true,"ssil":true,"glow":true,"fog_depth_end":60.0,"volumetric":true,"shadow_blur":1.2,"sun_angle":0.7,"scatter":2400,"hull_texture":1024},
}
# Ambient haze tint at full light; it fades to near black in darkness so fog
# never invents light the native illumination does not provide.
const HAZE := Color(0.34, 0.37, 0.41)  # matches the lit background, so distant ground fades into it

static func preset_from_args(args: PackedStringArray) -> String:
	for arg in args:
		if arg.begins_with("--graphics="):
			var name := arg.substr(11).to_lower()
			if PRESETS.has(name):
				return name
	return DEFAULT

static func apply(env: Environment, sun: DirectionalLight3D, name: String) -> Dictionary:
	var p: Dictionary = PRESETS.get(name, PRESETS[DEFAULT])
	# AgX keeps highlights from clipping to flat white and lifts mid-tone separation.
	env.tonemap_mode = Environment.TONE_MAPPER_AGX if p["tonemap"] == "agx" else Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = p["exposure"]
	# Contact shading where rocks meet the ground and in hull recesses.
	env.ssao_enabled = p["ssao"]
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.6
	env.ssao_power = 1.6
	env.ssao_detail = 0.6
	env.ssil_enabled = p["ssil"]
	env.ssil_radius = 3.0
	env.ssil_intensity = 0.8
	env.glow_enabled = p["glow"]
	env.glow_intensity = 0.35
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.1
	# Depth haze gives the shelf and far rocks distance instead of a flat cut-off.
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 4.0
	env.fog_depth_end = p["fog_depth_end"]
	env.fog_depth_curve = 1.2
	env.fog_density = 1.0
	env.fog_light_color = HAZE
	env.fog_sun_scatter = 0.15
	env.volumetric_fog_enabled = p["volumetric"]
	env.volumetric_fog_density = 0.006
	env.volumetric_fog_albedo = Color(0.85, 0.86, 0.88)
	env.volumetric_fog_length = 40.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 0.95
	if sun != null:
		sun.light_angular_distance = p["sun_angle"]
		sun.shadow_blur = p["shadow_blur"]
		sun.shadow_bias = 0.04
		sun.shadow_normal_bias = 1.2
		sun.light_volumetric_fog_energy = 1.5
	return p

## Called with the native illumination fraction on every sync.
static func apply_light(env: Environment, light_fraction: float) -> void:
	var f := clampf(light_fraction, 0.0, 1.0)
	env.fog_light_color = Color(0.012, 0.015, 0.018).lerp(HAZE, f)
	env.fog_light_energy = f
	env.volumetric_fog_emission_energy = 0.0
