extends Node3D
## The living world from outside (docs/LIVING_WORLD_MK1.md): a point of light on the way there, a
## globe with its seasons from a high orbit, and the ride of the lander down to the edge of its air.
## The sun, the warmth of each latitude and the hour are native; the coasts are drawn here.
const Shaders := preload("res://earned_eye/living_shaders.gd")
const FAR := 1500.0          # radii off when it is still the blue light
const ORBIT := 3.1           # radii from its middle, where the ship stays

var sim: Object
var ball: MeshInstance3D
var rim: MeshInstance3D
var paint: ShaderMaterial
var air: ShaderMaterial
var space: ShaderMaterial
var environment := Environment.new()
var warmth: ImageTexture
var warm_at := -1.0e9
var camera: Camera3D
var spark: MeshInstance3D

func mount(native: Object, quality: String) -> void:
	name = "LivingGlobe"
	sim = native
	paint = Shaders.material(Shaders.GLOBE)
	air = Shaders.material(Shaders.RIM)
	space = Shaders.material(Shaders.SPACE)
	var sky := Sky.new()
	sky.sky_material = space
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.tonemap_exposure = 1.25
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.10
	environment.adjustment_saturation = 1.12
	environment.glow_enabled = quality != "low"
	environment.glow_intensity = 0.5
	environment.glow_bloom = 0.03
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	ball = _sphere(1.0, paint, 128 if quality != "low" else 72)
	rim = _sphere(1.06, air, 96)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	spark = MeshInstance3D.new()
	spark.mesh = quad
	spark.material_override = Shaders.material(Shaders.SPARK)
	spark.extra_cull_margin = 16000.0
	add_child(spark)
	var f := FastNoiseLite.new()
	f.seed = 5
	f.frequency = 0.02
	f.fractal_octaves = 5
	space.set_shader_parameter("noise", ImageTexture.create_from_image(f.get_seamless_image(256, 256)))

func _sphere(radius: float, m: Material, sides: int) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = 2.0*radius
	mesh.radial_segments = sides
	mesh.rings = sides/2
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 10.0
	add_child(node)
	return node

static func spot(lat: float, east: float) -> Vector3:
	return Vector3(cos(lat)*cos(east), sin(lat), -cos(lat)*sin(east))

## How far off the ship is, in radii, with this share of the way left. Even steps would show
## nothing for most of the way and everything in the last second.
static func off(left_share: float) -> float:
	return ORBIT*pow(FAR/ORBIT, clampf(left_share, 0.0, 1.0))

## Puts the world, the light and the eye where they belong. away: share of the way still to go.
## fall: 0 in orbit, 1 at the edge of the air. sway: what the player turned the eye by.
func present(sky: Dictionary, eye: Camera3D, away: float, fall: float, sway: Vector2) -> void:
	camera = eye
	var t: float = sky["t_s"]
	if absf(t - warm_at) > 60.0:
		warm_at = t
		var bands: PackedFloat32Array = sim.get_world_warmth(64)
		warmth = ImageTexture.create_from_image(Image.create_from_data(64, 1, false, Image.FORMAT_RF, bands.to_byte_array()))
		paint.set_shader_parameter("warmth", warmth)
	# The sun stands still; the world turns under it, east first.
	var sun := spot(sky["sun_lat"], 0.0)
	var hour := (float(sky["day"]) - 0.5)*TAU
	var site := spot(sky["site_lat"], hour)
	paint.set_shader_parameter("sun", sun)
	paint.set_shader_parameter("turned", hour)
	paint.set_shader_parameter("site", spot(sky["site_lat"], 0.0))
	paint.set_shader_parameter("clock", fposmod(t, 72000.0))
	paint.set_shader_parameter("turn", sky["turn"])
	paint.set_shader_parameter("turn_south", float(sim.get_world_sky_at(t + 0.5*float(sky["year_s"]))["turn"]))
	air.set_shader_parameter("sun", sun)
	space.set_shader_parameter("sun", sun)
	# The ship keeps to the lit side, off to one side of noon, so that evening is always in the picture.
	var at := spot(0.42 + 0.30*sway.y, 0.75 + sway.x)*off(away)
	var look := Vector3.ZERO
	if fall > 0.0:
		var f := smoothstep(0.0, 1.0, fall)
		var over := site.rotated(site.cross(Vector3.UP).normalized(), 0.16)*lerpf(ORBIT, 1.035, pow(f, 0.45))
		at = at.slerp(over, smoothstep(0.0, 0.25, fall))
		look = Vector3.ZERO.lerp(site*0.995, smoothstep(0.05, 0.4, fall))
	var far := at.length()
	spark.visible = far > 24.0
	spark.scale = Vector3.ONE*far*0.16*tan(deg_to_rad(eye.fov)*0.5)*2.0
	spark.material_override.set_shader_parameter("amount", smoothstep(24.0, 160.0, far))
	eye.near = 0.002 if fall > 0.0 else 0.05
	eye.far = 6000.0
	eye.look_at_from_position(at, look, Vector3.UP.rotated(Vector3.RIGHT, 0.0))
	# Seen from the ship its axis leans, as it does.
	eye.rotate_object_local(Vector3.FORWARD, float(sky["tilt"])*0.8*(1.0 - smoothstep(0.0, 0.3, fall)))
