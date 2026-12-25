extends Node3D
## The stern's main engine once it is mended (docs/FREIGHT_MK1.md): the new throat, the fire
## while it pushes, and the heat it leaves in the bell. Sits in the axes of aft_hull.gd.
const Prime := preload("res://earned_eye/prime_hull.gd")
const MOUTH := 3.80               # where the bell ends
const REACH := 17.0               # how far the fire can be seen
const FIRE := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float strength = 0.0;
uniform float beat = 0.0;
uniform float reach = 1.0;
uniform vec3 hot : source_color = vec3(0.86, 0.93, 1.0);
uniform vec3 cool : source_color = vec3(0.34, 0.48, 1.0);
uniform float power = 1.0;
uniform float edge = 2.0;
float hash(float n) { return fract(sin(n)*43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f*f*(3.0 - 2.0*f);
	float n = i.x + i.y*57.0;
	return mix(mix(hash(n), hash(n + 1.0), f.x), mix(hash(n + 57.0), hash(n + 58.0), f.x), f.y);
}
void fragment() {
	// UV.y runs from the bell to the end. The gas spreads, so it thins as it goes.
	// Clamped: a hair over 1 at the end gave pow() a negative number, and one such pixel lit the view.
	float along = clamp(UV.y, 0.0, 1.0);
	float face = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), edge);
	float streak = 0.72 + 0.28*noise(vec2(UV.x*46.0, along*5.0 - beat*9.0)) + 0.18*noise(vec2(UV.x*18.0, along*2.0 - beat*5.0));
	float thin = pow(1.0 - along, 2.6)*(1.0 - smoothstep(0.75, 1.0, along));
	float light = strength*power*face*streak*thin;
	ALBEDO = mix(hot, cool, smoothstep(0.0, 0.34, along))*light;
}
"""

var strength := 0.0               # 0..1, what the bell gives now
var heat := 0.0
var clock := 0.0
var liner: MeshInstance3D
var glow: ShaderMaterial
var cones: Array[ShaderMaterial] = []
var fires: Array[MeshInstance3D] = []
var shine: OmniLight3D
var wash: SpotLight3D

func _init() -> void:
	name = "MainEngine"

func _ready() -> void:
	# The new throat, turned from the splinter's metal, and what the heat does to it.
	var kit := Prime.Kit.new()
	var inside: Array = []
	for k in range(9):
		var t := k/8.0*0.55
		inside.append(Vector3(0.27 + 0.30*pow(t, 0.62) - 0.032, 3.18 + 0.60*t, 0))
	inside.append(Vector3(inside[8].x - 0.012, inside[8].y + 0.004, 1))
	inside.push_front(Vector3(0.0, 3.150, 0))
	inside.reverse()
	kit.turned(inside, 0.7, 96)
	liner = MeshInstance3D.new()
	liner.mesh = kit.done()
	liner.material_override = Prime.metal(Color(0.55, 0.50, 0.42), 0.95, 0.26, 0.2, Color(0.86, 0.80, 0.70), 0.8)
	add_child(liner)
	glow = ShaderMaterial.new()
	glow.shader = Shader.new()
	glow.shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float heat = 0.0;
varying float deep;
void vertex() { deep = 1.0 - smoothstep(3.15, 3.80, VERTEX.z); }
void fragment() {
	float t = clamp(heat*(0.35 + 0.75*deep), 0.0, 1.0);
	ALBEDO = vec3(1.0, 0.30 + 0.45*t, 0.08 + 0.55*t*t)*pow(t, 2.2)*3.4;
}
"""
	var bell := Prime.Kit.new()
	var skin: Array = []
	for k in range(13):
		var t := k/12.0
		skin.append(Vector3(0.27 + 0.30*pow(t, 0.62) - 0.036, 3.18 + 0.60*t, 0))
	skin.push_front(Vector3(0.0, 3.155, 0))
	skin.reverse()
	bell.turned(skin, 0.5, 72)
	var warm := MeshInstance3D.new()
	warm.name = "Heat"
	warm.mesh = bell.done()
	warm.material_override = glow
	warm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(warm)
	# [radius at the bell, radius at the end, length, brightness, how thin the edge is]
	for c in [[0.20, 0.42, 3.4, 3.4, 1.4], [0.42, 1.55, 8.0, 0.85, 1.7], [0.54, 4.3, REACH, 0.26, 2.2]]:
		var fire := MeshInstance3D.new()
		fire.mesh = _cone(c[0], c[1], c[2])
		fire.position.z = MOUTH - 0.35
		fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = FIRE
		m.set_shader_parameter("power", c[3])
		m.set_shader_parameter("edge", c[4])
		fire.material_override = m
		cones.append(m)
		fires.append(fire)
		add_child(fire)
	shine = OmniLight3D.new()
	shine.position.z = MOUTH + 1.2
	shine.light_color = Color(0.72, 0.83, 1.0)
	shine.omni_range = 26.0
	shine.omni_attenuation = 1.4
	add_child(shine)
	wash = SpotLight3D.new()          # what the fire throws on whatever stands behind
	wash.position.z = MOUTH
	wash.rotation.y = PI
	wash.light_color = Color(0.66, 0.78, 1.0)
	wash.spot_range = 90.0
	wash.spot_angle = 52.0
	wash.spot_attenuation = 1.0
	add_child(wash)
	_show()

## Widening like gas let out into nothing: fast at first, then straight on.
static func _cone(r0: float, r1: float, long: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const AROUND := 64
	const STEPS := 28
	for k in range(STEPS + 1):
		var t := float(k)/STEPS
		var r := lerpf(r0, r1, pow(t, 0.72))
		var lean := (r1 - r0)*0.72*pow(maxf(t, 0.02), -0.28)/long
		for i in range(AROUND + 1):
			var a := TAU*i/AROUND
			st.set_uv(Vector2(float(i)/AROUND, t))
			st.set_normal(Vector3(cos(a), sin(a), -lean).normalized())
			st.add_vertex(Vector3(cos(a)*r, sin(a)*r, t*long))
	for k in range(STEPS):
		for i in range(AROUND):
			var a := k*(AROUND + 1) + i
			var b := a + AROUND + 1
			for v in [a, b, a + 1, a + 1, b, b + 1]:
				st.add_index(v)
	return st.commit()

## pushing: the main engine is asked for, and there is gas for it.
func follow(mended: bool, pushing: bool, delta: float) -> void:
	visible = mended
	clock += delta
	strength = move_toward(strength, 1.0 if mended and pushing else 0.0, delta*(3.2 if pushing else 5.0))
	heat = lerpf(heat, 1.0 if strength > 0.5 else 0.0, 1.0 - exp(-delta/(0.9 if strength > 0.5 else 5.0)))
	if is_node_ready():
		_show()

func _show() -> void:
	var flicker := 1.0 + 0.05*sin(clock*61.0) + 0.04*sin(clock*97.0 + 1.3)
	for m in cones:
		m.set_shader_parameter("strength", strength*flicker)
		m.set_shader_parameter("beat", clock)
	for f in fires:
		f.visible = strength > 0.001
	glow.set_shader_parameter("heat", heat)
	shine.visible = strength > 0.01 or heat > 0.05
	shine.light_energy = 7.0*strength*flicker + 0.25*heat
	wash.visible = strength > 0.01
	wash.light_energy = 9.0*strength*flicker
