extends Node3D
## The air at work: motes that drift through the sunlight in front of the eye, a dust
## devil that wanders the far basin, and what a worker's belts and drill throw up.
## (Streamers running over the ground are drawn by ground_material.gd.) Presentation
## only: nothing here pushes, covers or measures anything.
const GroundMaterial := preload("res://earned_eye/ground_material.gd")
const HopJet := preload("res://earned_eye/hop_jet.gd")

const COLUMN := """
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, unshaded, fog_disabled;
uniform sampler2D swirl : repeat_enable, filter_linear_mipmap;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest;
uniform vec3 lit : source_color = vec3(0.62,0.47,0.34);
uniform float strength = 0.0;
varying float up;
void vertex() {
	up=1.0-UV.y;
	// The column leans and bends as it walks.
	VERTEX.x+=sin(TIME*0.31+up*2.4)*2.6*up*up+sin(TIME*0.83+up*5.0)*0.45*up;
	VERTEX.z+=cos(TIME*0.27+up*2.0)*2.2*up*up;
}
void fragment() {
	// One turning rate for the whole height: a rate that changed with height would wind
	// the pattern tighter every second until it was drawn as wires.
	float spin=TIME*0.16;
	float n=texture(swirl,vec2(UV.x*2.0+spin+up*0.9,up*0.9-TIME*0.05)).r*0.62+texture(swirl,vec2(UV.x*5.0+spin*2.0+up*1.7,up*2.2-TIME*0.11)).r*0.38;
	float rim=pow(abs(dot(NORMAL,VIEW)),1.15);
	float a=smoothstep(0.30,0.74,n)*rim*rim*smoothstep(1.0,0.25,up)*smoothstep(0.0,0.05,up);
	float behind=texture(scene_depth,SCREEN_UV).r;
	vec4 back=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.0-1.0,behind,1.0);
	ALBEDO=lit*mix(0.75,1.20,n);
	ALPHA=a*strength*smoothstep(0.0,3.0,VERTEX.z-back.z/back.w);
}
"""
const MOTE := """
shader_type spatial;
render_mode blend_add, cull_disabled, depth_draw_never, shadows_disabled, unshaded, fog_disabled;
uniform vec3 lit : source_color = vec3(1.0,0.84,0.62);
uniform float strength = 0.0;
varying float seen;
void vertex() {
	mat4 face=mat4(INV_VIEW_MATRIX[0]*length(MODEL_MATRIX[0].xyz),INV_VIEW_MATRIX[1]*length(MODEL_MATRIX[1].xyz),INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
	MODELVIEW_MATRIX=VIEW_MATRIX*face;
	seen=COLOR.a*(0.55+0.45*sin(TIME*1.7+float(INSTANCE_ID)*2.4));
}
void fragment() {
	float d=length(UV-0.5)*2.0;
	ALBEDO=lit*strength*seen*smoothstep(1.0,0.0,d)*smoothstep(0.5,1.4,-VERTEX.z);
}
"""
const WALK := 260.0        # seconds for the dust devil to cross and come round again

var column: MeshInstance3D
var motes: GPUParticles3D
var puffs := {}            # worker id: what its belts throw up
var swirl: NoiseTexture2D
var floor_y := -3.75
var clock := 0.0

func mount(ground: float) -> void:
	name = "MovingAir"
	floor_y = ground
	var noise := FastNoiseLite.new()
	noise.seed = 0x5D
	noise.frequency = 0.02
	noise.fractal_octaves = 4
	swirl = NoiseTexture2D.new()
	swirl.width = 256
	swirl.height = 256
	swirl.seamless = true
	swirl.noise = noise
	column = MeshInstance3D.new()
	column.name = "DustDevil"
	var tube := CylinderMesh.new()
	tube.bottom_radius = 1.3
	tube.top_radius = 4.2
	tube.height = 26.0
	tube.radial_segments = 28
	tube.rings = 18
	tube.cap_top = false
	tube.cap_bottom = false
	column.mesh = tube
	column.material_override = _look(COLUMN)
	column.material_override.set_shader_parameter("swirl", swirl)
	column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	column.extra_cull_margin = 6.0
	add_child(column)
	motes = GPUParticles3D.new()
	motes.name = "Motes"
	motes.amount = 90
	motes.lifetime = 9.0
	motes.preprocess = 9.0
	motes.local_coords = false
	motes.visibility_aabb = AABB(Vector3(-8, -4, -8), Vector3(16, 8, 16))
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var how := ParticleProcessMaterial.new()
	how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	how.emission_box_extents = Vector3(5, 1.8, 5)
	how.direction = Vector3(0.86, 0.10, 0.51)
	how.spread = 25.0
	how.initial_velocity_min = 0.08
	how.initial_velocity_max = 0.34
	how.gravity = Vector3.ZERO
	how.scale_min = 0.004
	how.scale_max = 0.011
	how.color_ramp = _fade(0.9)
	motes.process_material = how
	var card := QuadMesh.new()
	card.material = _look(MOTE)
	motes.draw_pass_1 = card
	add_child(motes)

static func _look(code: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = code
	return mat

static func _fade(most: float) -> GradientTexture1D:
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.15, 0.6, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, most), Color(1, 1, 1, most*0.6), Color(1, 1, 1, 0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	return ramp

## Where the dust devil stands after so many seconds: far out, never over the work floor.
static func devil_at(seconds: float) -> Vector2:
	var t := fposmod(seconds/WALK, 1.0)
	return Vector2(lerpf(-46.0, 74.0, t) + 5.0*sin(t*31.0), -54.0 + 9.0*sin(t*9.0) + 4.0*sin(t*23.0))

## eye: where the picture is taken; light: how much sun there is, 0 to 1.
func sync(eye: Vector3, light: float, delta: float, ground: Callable) -> void:
	clock += clampf(delta, 0.0, 0.25)
	for made: GPUParticles3D in puffs.values():
		if clock - float(made.get_meta("told")) > 1.0:
			made.emitting = false
	var at := devil_at(clock + 95.0)
	column.position = Vector3(at.x, float(ground.call(at.x, at.y)) + 12.5, at.y)
	var t := fposmod((clock + 95.0)/WALK, 1.0)
	column.material_override.set_shader_parameter("strength", 0.62*smoothstep(0.0, 0.12, t)*smoothstep(1.0, 0.88, t)*smoothstep(0.1, 0.6, light)*smoothstep(38.0, 62.0, Vector2(eye.x, eye.z).distance_to(at)))
	column.material_override.set_shader_parameter("lit", Color(0.66, 0.55, 0.44).lerp(Color(0.70, 0.40, 0.24), 1.0 - light))
	column.visible = light > 0.1
	motes.position = eye
	# At night the streamers have only the giant's light to be seen by.
	GroundMaterial.shared().set_shader_parameter("streamers", lerpf(0.15, 1.0, light))
	GroundMaterial.feathered().set_shader_parameter("streamers", 0.0)
	motes.visible = light > 0.05
	(motes.draw_pass_1.surface_get_material(0) as ShaderMaterial).set_shader_parameter("strength", 0.8*light)

## A worker at at, moving or drilling: its belts lift dust behind it, its drill in front.
func worker(id: String, at: Transform3D, moving: bool, drilling: bool) -> void:
	if not puffs.has(id):
		if not moving and not drilling:
			return
		puffs[id] = _puff()
	var made: GPUParticles3D = puffs[id]
	made.emitting = moving or drilling
	made.set_meta("told", clock)
	made.position = at.origin + at.basis*(Vector3(0, 0.05, -0.27) if drilling else Vector3(0, 0.02, 0.13))

func _puff() -> GPUParticles3D:
	var out := GPUParticles3D.new()
	out.amount = 26
	out.lifetime = 2.4
	out.local_coords = false
	out.visibility_aabb = AABB(Vector3(-2, -0.5, -2), Vector3(4, 2, 4))
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var how := ParticleProcessMaterial.new()
	how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	how.emission_box_extents = Vector3(0.10, 0.01, 0.03)
	how.direction = Vector3(0.3, 1.0, 0.2)
	how.spread = 60.0
	how.initial_velocity_min = 0.04
	how.initial_velocity_max = 0.16
	how.gravity = Vector3(0.03, -0.02, 0.02)
	how.damping_min = 0.05
	how.damping_max = 0.12
	how.scale_min = 0.10
	how.scale_max = 0.30
	how.angle_max = 180.0
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.25))
	grow.add_point(Vector2(1, 1.0))
	var wide := CurveTexture.new()
	wide.curve = grow
	how.scale_curve = wide
	how.color_ramp = _fade(0.34)
	out.process_material = how
	var look := _look(HopJet.PUFF.replace("smoothstep(0.0,0.9,room)*smoothstep(1.2,4.0,-VERTEX.z)", "smoothstep(0.0,0.10,room)*smoothstep(0.25,0.7,-VERTEX.z)"))
	look.set_shader_parameter("swirl", swirl)
	var card := QuadMesh.new()
	card.material = look
	out.draw_pass_1 = card
	add_child(out)
	return out
