extends RefCounted
## Data-driven graphics presets for the opening world (GRAPHICS_SCALABILITY_STANDARD).
## Presentation only: no preset changes simulation, collision, information,
## objectives or controls. Choose with the user argument --graphics=low|medium|high
## (default: high on a
## separate graphics card, medium otherwise). The damaged 160x90 monochrome first eye stays exactly that;
## these settings improve tonal range, contact shading and depth within it, and
## the full-colour Hardware reconstruction.

const DEFAULT := "medium"
const PRESETS := {
	"low": {"shafts":0,"grit":0,"grit_reach":0,"smooth":false,"tonemap":"agx","exposure":EXPOSURE,"ssao":false,"ssil":false,"glow":false,"fog_depth_end":560.0,"volumetric":false,"dust":0.0,"fog_grid":0,"shadow_size":2048,"shadow_filter":2,"shadow_blur":0.8,"sun_angle":0.5,"scatter":900,"surfaces":1,"hull_texture":256},
	"medium": {"shafts":12,"grit":230,"grit_reach":4,"smooth":true,"tonemap":"agx","exposure":EXPOSURE,"ssao":true,"ssil":false,"glow":true,"fog_depth_end":560.0,"volumetric":true,"dust":0.010,"fog_grid":80,"shadow_size":4096,"shadow_filter":3,"shadow_blur":1.0,"sun_angle":0.6,"scatter":3200,"surfaces":0,"hull_texture":512},
	"high": {"shafts":24,"grit":420,"grit_reach":6,"smooth":true,"tonemap":"agx","exposure":EXPOSURE,"ssao":true,"ssil":true,"glow":true,"fog_depth_end":560.0,"volumetric":true,"dust":0.008,"fog_grid":144,"shadow_size":8192,"shadow_filter":4,"shadow_blur":1.2,"sun_angle":0.7,"scatter":9000,"surfaces":0,"hull_texture":1024},
}
# Ambient haze tint at full light; it fades to near black in darkness so fog
# never invents light the native illumination does not provide.
const HAZE := Color(0.60, 0.545, 0.485)  # matches the lit background, so distant ground fades into it

## Low warm sunlight against cool sky fill: long shadows and readable relief.
const SUN_COLOR := Color(1.0, 0.87, 0.73)
const SUN_LOW := Color(1.0, 0.65, 0.42)
const SUN_ENERGY := 3.4
const EXPOSURE := 1.45
const AMBIENT_COLOR := Color(0.60, 0.68, 0.80)

## Sunlit ground lights the undersides and shaded faces above it. A second,
## shadowless light from below stands in for that bounce at almost no cost.
const BOUNCE_COLOR := Color(1.0, 0.78, 0.60)
const BOUNCE_ENERGY := 0.30

static func bounce_light(sun: DirectionalLight3D) -> DirectionalLight3D:
	var light := DirectionalLight3D.new()
	light.name = "GroundBounce"
	light.light_color = BOUNCE_COLOR
	light.light_energy = 0.0
	light.light_specular = 0.0
	light.light_volumetric_fog_energy = 0.0
	light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	light.rotation_degrees = Vector3(35.0, sun.rotation_degrees.y + 180.0, 0.0)
	return light

## Smooth edges, and shadows whose grain settles over a few frames. The first
## eyes are too coarse for temporal smoothing, but each of their pixels still
## gathers light over its whole width.
static func smooth(view: Viewport, name: String, wide: bool) -> void:
	var on: bool = PRESETS.get(name, PRESETS[DEFAULT])["smooth"]
	view.msaa_3d = Viewport.MSAA_4X if on and not wide else Viewport.MSAA_DISABLED
	view.use_taa = on and wide
	# So few pixels cost little: four samples of the lit scene in each keep small stones from sparkling.
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = 2.0 if on and not wide else 1.0
	view.anisotropic_filtering_level = Viewport.ANISOTROPY_16X if on else Viewport.ANISOTROPY_4X

## Fill light follows the native illumination, down to a bare trace at night.
## The giant the moon circles lights its nights: soft, low and always from one side.
static func star_light() -> DirectionalLight3D:
	var light := DirectionalLight3D.new()
	light.name = "Starlight"
	light.light_color = Color(0.70, 0.78, 1.0)
	light.light_energy = 0.0
	light.light_specular = 0.3
	light.shadow_enabled = false
	light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	light.basis = Basis.looking_at(-Vector3(0.62, 0.55, -0.56).normalized())
	return light

## The sun crosses the sky once per light cycle: highest at noon, where the opening was
## composed, and on the horizon exactly when the native light runs out. It goes back
## round below the horizon at night. Direction only; how bright it is stays native.
const CYCLE_S := 600.0
const NOON_ELEVATION := 27.0
## From the left of the first view and a little ahead at noon, so rock and machine are lit
## from the side and the work floor is in the sun; it goes down in front, behind the range.
const NOON_AZIMUTH := -96.0
const DAY_SWEEP := -70.0     # degrees from noon to sunset

## How bright the native light is at a time of day (awakening_irradiance_w_m2), 0..1.
static func daylight(seconds: float) -> float:
	var p := absf(fposmod(seconds+CYCLE_S*0.5, CYCLE_S)-CYCLE_S*0.5)
	return maxf(0.0, 1.0-p/(CYCLE_S*0.25))

static func sun_rotation(seconds: float) -> Vector3:
	var p := fposmod(seconds+CYCLE_S*0.5, CYCLE_S)-CYCLE_S*0.5
	var quarter := CYCLE_S*0.25
	var across := p/quarter if absf(p) <= quarter else signf(p)*(2.0-absf(p)/quarter)
	var up := asin(sin(deg_to_rad(NOON_ELEVATION))*cos(PI*0.5*p/quarter))
	return Vector3(-up, deg_to_rad(NOON_AZIMUTH+DAY_SWEEP*across), 0.0)

## Low sun shines through more dust.
static func sun_colour(light_fraction: float) -> Color:
	return SUN_LOW.lerp(SUN_COLOR, smoothstep(0.0, 0.55, light_fraction))

## Light the high dust still catches round sunset and sunrise, in linear units:
## strongest as the sun touches the horizon, gone well after it has set.
const AFTERGLOW := Color(0.064, 0.031, 0.019)
static func afterglow(sun_height: float) -> Color:
	var k := smoothstep(-0.20, -0.005, sun_height)*(1.0 - smoothstep(0.01, 0.26, sun_height))
	return Color(AFTERGLOW.r*k, AFTERGLOW.g*k, AFTERGLOW.b*k)

## How much longer the eye holds an exposure than at noon. Light falls off twice as the
## sun sinks: less of it, and at a flatter angle.
## The last step up starts as the sun touches the horizon, so the ground settles into
## the night instead of going black at sunset and coming back.
static func exposure(light_fraction: float, sun_height: float = 1.0) -> float:
	return pow(scene_light(1.0)/scene_light(light_fraction), 0.36)*(1.0+0.40*smoothstep(-0.07, 0.07, -sun_height))

## The same, for the renderer: before the tone curve, where bright things roll off instead
## of being cut flat.
static func eye_exposure(light_fraction: float, sun_height: float) -> float:
	return EXPOSURE*pow(exposure(light_fraction, sun_height), 1.45)

## 0 while the sun is up, 1 once the afterglow has gone.
static func nightfall(sun_height: float) -> float:
	return smoothstep(0.0, 0.18, -sun_height)

static func scene_light(f: float) -> float:
	return 0.35*ambient(f)+1.4*f*sin(PI*0.5*f)+0.6*starlight(f)

static func starlight(light_fraction: float) -> float:
	return 0.10*(1.0 - smoothstep(0.0, 0.25, light_fraction))

static func ambient(light_fraction: float) -> float:
	return 0.17 + 0.46*light_fraction

## What to use when the player has not said: the top setting is made for a
## separate graphics card.
static func suggested() -> String:
	return "high" if RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU else DEFAULT

static func preset_from_args(args: PackedStringArray, fallback: String = DEFAULT) -> String:
	for arg in args:
		if arg.begins_with("--graphics="):
			var name := arg.substr(11).to_lower()
			if PRESETS.has(name):
				return name
	return fallback

static func apply(env: Environment, sun: DirectionalLight3D, name: String) -> Dictionary:
	var p: Dictionary = PRESETS.get(name, PRESETS[DEFAULT])
	# AgX keeps highlights from clipping to flat white and lifts mid-tone separation.
	env.tonemap_mode = Environment.TONE_MAPPER_AGX if p["tonemap"] == "agx" else Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = p["exposure"]
	# Contact shading where rocks meet the ground and in hull recesses.
	env.ssao_enabled = p["ssao"]
	env.ssao_radius = 0.7
	env.ssao_intensity = 1.2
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
	env.fog_depth_begin = 25.0
	env.fog_depth_end = p["fog_depth_end"]
	env.fog_depth_curve = 1.0
	env.fog_density = 0.74   # the last range keeps some of its own colour
	env.fog_light_color = HAZE
	env.fog_sun_scatter = 0.03
	# What stands far off takes the colour of the sky behind it, not one flat haze.
	env.fog_aerial_perspective = 0.85
	env.volumetric_fog_enabled = p["volumetric"]
	# Light shafts: thin air everywhere, thicker dust low down (dust_air.gd).
	# It scatters only the shadowed sun, so it goes dark with the native light.
	env.volumetric_fog_density = 0.0008
	env.volumetric_fog_anisotropy = 0.45
	env.volumetric_fog_ambient_inject = 0.0
	env.volumetric_fog_detail_spread = 1.6
	if int(p["fog_grid"]) > 0:
		RenderingServer.environment_set_volumetric_fog_volume_size(p["fog_grid"], 64)
	RenderingServer.directional_shadow_atlas_set_size(p["shadow_size"], true)
	RenderingServer.directional_soft_shadow_filter_set_quality(p["shadow_filter"])
	env.volumetric_fog_albedo = Color(0.85, 0.86, 0.88)
	env.volumetric_fog_length = 40.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.14
	env.adjustment_saturation = 0.95
	env.ambient_light_color = AMBIENT_COLOR
	if sun != null:
		sun.light_color = SUN_COLOR
		sun.light_angular_distance = p["sun_angle"]
		sun.shadow_blur = p["shadow_blur"]
		sun.shadow_bias = 0.04
		sun.shadow_normal_bias = 1.2
		sun.light_volumetric_fog_energy = 0.40   # more of it lays a milky veil over near rock
		# Finest shadow texels go to the wreck, arm and arch near the eye.
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun.directional_shadow_split_1 = 0.10
		sun.directional_shadow_split_2 = 0.24
		sun.directional_shadow_split_3 = 0.52
		sun.directional_shadow_blend_splits = true
		sun.directional_shadow_fade_start = 0.85
	return p

## Called with the native illumination fraction on every sync.
static func apply_light(env: Environment, light_fraction: float, glow: Color = Color.BLACK) -> void:
	var f := clampf(light_fraction, 0.0, 1.0)
	# Far rock keeps the colour of the air in front of it while the sky still glows.
	var air := Color(0.012, 0.015, 0.018).lerp(HAZE, f).srgb_to_linear()*f + Color(0.33, 0.27, 0.31)*(glow.r + glow.g + glow.b)*0.55
	air.a = 1.0
	env.fog_light_color = air.linear_to_srgb()
	env.fog_light_energy = 0.0 if f <= 0.0 and glow.r <= 0.0 else 1.0
	env.volumetric_fog_emission_energy = 0.0
