extends Node3D
## What a cold-gas hop looks like from the wreck: a pale jet under the hull,
## dust driven out along the ground, and grit that takes its time coming down.
## Presentation only: the native core flies the hop and says when the valve is open.
const JET := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float strength = 0.0;
// 2 lets it fade out before the open end (a cylinder's side uses half of V).
uniform float fade = 1.0;
void fragment() {
	float edge=pow(abs(dot(normalize(NORMAL),normalize(VIEW))),2.0);
	float streaks=0.7+0.3*sin(UV.x*88.0+sin(UV.y*9.0-TIME*31.0)*1.6);
	float body=pow(max(1.0-UV.y*fade,0.0),1.6)*smoothstep(0.0,0.05,UV.y);
	ALBEDO=vec3(0.80,0.90,1.0)*edge*streaks*body*strength*0.55;
}
"""
const PUFF := """
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, diffuse_lambert_wrap, specular_disabled;
uniform sampler2D swirl : repeat_enable, filter_linear_mipmap;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest;
varying vec4 tint;
varying float turn;
void vertex() {
	turn=INSTANCE_CUSTOM.x+float(INSTANCE_ID)*1.7;
	tint=COLOR;
	mat4 face=mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
	face=face*mat4(vec4(length(MODEL_MATRIX[0].xyz),0,0,0),vec4(0,length(MODEL_MATRIX[1].xyz)*0.42,0,0),vec4(0,0,length(MODEL_MATRIX[2].xyz),0),vec4(0,0,0,1));
	MODELVIEW_MATRIX=VIEW_MATRIX*face;
	// Lit as a cloud: mostly from above, whichever way the card faces.
	NORMAL=normalize((VIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz+vec3(0.0,0.0,0.4));
}
void fragment() {
	vec2 q=UV-0.5;
	// A low sheet, torn by noise at two scales, so no card reads as a round ball.
	float n=texture(swirl,q*vec2(0.9,0.38)+vec2(turn*0.13,turn*0.07)).r*0.65+texture(swirl,q*vec2(2.6,1.1)+vec2(turn*0.31,turn*0.19)).r*0.35;
	float a=smoothstep(0.5,0.0,length(q))*smoothstep(0.24,0.86,n);
	float behind=texture(scene_depth,SCREEN_UV).r;
	vec4 back=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.0-1.0,behind,1.0);
	float room=VERTEX.z-back.z/back.w;
	ALBEDO=vec3(0.62,0.47,0.34)*(0.8+0.4*n);
	ROUGHNESS=1.0;
	ALPHA=a*tint.a*smoothstep(0.0,0.9,room)*smoothstep(1.2,4.0,-VERTEX.z);
}
"""
const NOZZLE_Y := -0.85        # under the hull
const LENGTH := 2.6
const FLOOR_Y := -3.75

var jet: MeshInstance3D
var dust: GPUParticles3D
var grit: GPUParticles3D
var push := 0.0        # 0..1, eased valve
var kick := 0.0        # 1 as the valve slams open or the tracks meet the ground, then dying away
var clock := 0.0
var was_burning := false
var was_flying := false
var look := Vector2()  # 0..1: how far the eye has turned down to the crack, and its speed
var lean := Vector2()  # degrees: how far the hull pitches into the hop, and its speed

func _init() -> void:
	name = "HopJet"
	jet = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.07
	cone.bottom_radius = 0.62
	cone.height = LENGTH
	cone.cap_top = false
	cone.cap_bottom = false
	cone.radial_segments = 32
	jet.mesh = cone
	jet.material_override = _shaded(JET)
	jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jet.position.y = NOZZLE_Y - LENGTH*0.5
	add_child(jet)
	var noise := FastNoiseLite.new()
	noise.seed = 0x77
	noise.frequency = 0.018
	noise.fractal_octaves = 4
	var swirl := NoiseTexture2D.new()
	swirl.width = 256
	swirl.height = 256
	swirl.seamless = true
	swirl.noise = noise
	var puff := _shaded(PUFF)
	puff.set_shader_parameter("swirl", swirl)
	dust = _emitter(520, 4.6, Vector2(1.6, 3.8), Vector2(2.4, 5.4), 7.0)
	var card := QuadMesh.new()
	card.material = puff
	dust.draw_pass_1 = card
	add_child(dust)
	grit = _emitter(220, 4.0, Vector2(1.2, 3.6), Vector2(0.008, 0.024), 34.0)
	var stone := SphereMesh.new()
	stone.radius = 0.5
	stone.height = 0.7
	stone.radial_segments = 5
	stone.rings = 2
	var rock := StandardMaterial3D.new()
	rock.albedo_color = Color(0.30, 0.24, 0.19)
	rock.roughness = 1.0
	stone.material = rock
	grit.draw_pass_1 = stone
	add_child(grit)
	jet.visible = false

func _shaded(code: String) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = code
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat

func _emitter(count: int, life: float, speed: Vector2, size: Vector2, spread: float) -> GPUParticles3D:
	var out := GPUParticles3D.new()
	out.amount = count
	out.lifetime = life
	out.emitting = false
	out.local_coords = false
	out.top_level = true
	out.visibility_aabb = AABB(Vector3(-14, -2, -14), Vector3(28, 8, 28))
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var how := ParticleProcessMaterial.new()
	how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	how.emission_ring_axis = Vector3.UP
	how.emission_ring_height = 0.05
	how.emission_ring_radius = 0.9
	how.emission_ring_inner_radius = 0.3
	how.direction = Vector3(0, 0.12, 0)
	how.spread = spread
	how.radial_velocity_min = speed.x
	how.radial_velocity_max = speed.y
	how.initial_velocity_min = 0.1
	how.initial_velocity_max = 0.7
	how.gravity = Vector3(0, -0.12, 0)
	how.damping_min = 0.5
	how.damping_max = 1.1
	how.scale_min = size.x
	how.scale_max = size.y
	how.angle_max = 180.0
	if spread < 20.0:
		var grow := Curve.new()
		grow.add_point(Vector2(0, 0.25))
		grow.add_point(Vector2(1, 1.0))
		var grow_texture := CurveTexture.new()
		grow_texture.curve = grow
		how.scale_curve = grow_texture
		var fade := Gradient.new()
		fade.offsets = PackedFloat32Array([0.0, 0.12, 0.5, 1.0])
		fade.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.52), Color(1, 1, 1, 0.24), Color(1, 1, 1, 0.0)])
		var fade_texture := GradientTexture1D.new()
		fade_texture.gradient = fade
		how.color_ramp = fade_texture
	out.process_material = how
	return out

## The pitch the hull shows, in degrees: nose down to go, up to stop.
func pitch() -> float:
	# The whole hull shudders while the valve is open, hardest as it slams.
	var shudder := 0.05*push + 0.30*kick
	return lean.x + shudder*(sin(clock*41.0) + 0.6*sin(clock*67.0 + 1.3))

## hop: get_hop(); place: the wreck's centre; turn: its heading.
func sync(hop: Dictionary, delta: float, place: Vector3, turn: Basis) -> void:
	var flying := bool(hop.get("in_flight", false))
	var burning := flying and bool(hop.get("burning", false))
	push = move_toward(push, 1.0 if burning else 0.0, delta*(7.0 if burning else 3.5))
	clock = fposmod(clock + delta, 1000.0) if flying or kick > 0.0 else 0.0
	kick = 0.0 if kick < 0.01 else kick*exp(-2.6*delta)
	if burning and not was_burning:
		kick = 1.0
	if was_flying and not flying and delta > 0.0:
		# 2.5 tonnes come down on the tracks: the nose dips and comes back.
		kick = 0.8
		lean.y -= 5.0
	was_burning = burning
	was_flying = flying
	var want := 0.0
	if burning:
		want = float(hop.get("tilt_deg", 0.0))*0.32*(1.0 if bool(hop.get("braking", false)) else -1.0)*float(hop.get("direction", 1))
	# A heavy hull on a small jet: a critically damped swing, never a snap.
	var rate := 2.2
	var stepped := clampf(delta, 0.0, 0.1)
	lean.y += (rate*rate*(want - lean.x) - 2.0*rate*lean.y)*stepped
	lean.x += lean.y*stepped
	if not flying and kick <= 0.0 and absf(lean.x) < 0.02 and absf(lean.y) < 0.05:
		lean = Vector2.ZERO
	# The eye watches the crack pass underneath, then lifts to the landing.
	var down := 1.0 if flying and float(hop.get("progress", 0.0)) < 0.42 else 0.0
	look.y += (1.9*(down - look.x) - 2.76*look.y)*stepped
	look.x += look.y*stepped
	if not flying and absf(look.x) < 0.002 and absf(look.y) < 0.005:
		look = Vector2.ZERO
	jet.visible = push > 0.01
	(jet.material_override as ShaderMaterial).set_shader_parameter("strength", push*(1.0 + 1.4*kick))
	transform = Transform3D(turn, place)
	# The jet reaches the ground only from low down, and there is none over the rift.
	var above := place.y + 2.75 if place.x > 5.0 else place.y
	var ground := FLOOR_Y if place.x > 5.0 else -1.0
	var reach := push*(1.0 - smoothstep(0.5, 1.9, above))
	if preload("res://earned_eye/rift.gd").over(place.x, place.z, -0.2):
		reach = 0.0
	for cloud in [dust, grit]:
		cloud.global_position = Vector3(place.x, ground + 0.08, place.z)
		cloud.amount_ratio = clampf(reach*(0.75 + 0.25*kick), 0.05, 1.0)
		cloud.speed_scale = 1.0 + 0.9*kick
		cloud.emitting = reach > 0.12
