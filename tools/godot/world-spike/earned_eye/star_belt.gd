extends MeshInstance3D
## The mirrors round the sun (docs/STAR_SWARM_MK1.md), as they look in the sky over the dock: a band of
## glitter to both sides of it, which grows longer, broader and brighter with the light they catch.
const FAR_M := 42000.0
const HALF := 0.62               # of the picture's width, for one metre of way: 32 degrees to each side
const GLITTER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float grown = 0.0;       // 0 to 1, by tens
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)))*43758.5453); }
float sparks(vec2 p, float fine, float share) {
	vec2 g = p*fine, cell = floor(g), f = fract(g) - 0.5;
	float n = hash(cell);
	vec2 off = (vec2(hash(cell + 3.1), hash(cell + 7.7)) - 0.5)*0.7;
	float blink = 0.35 + 0.65*pow(0.5 + 0.5*sin(TIME*(0.5 + 2.0*hash(cell + 1.3)) + n*50.0), 6.0);
	return step(1.0 - share, n)*blink*smoothstep(0.16, 0.0, length(f - off));
}
void fragment() {
	vec2 p = (UV - 0.5)*2.0;
	float along = abs(p.x), reach = mix(0.30, 0.95, grown);
	float thick = mix(0.012, 0.10, grown*grown)*(1.0 - 0.45*along);
	float band = exp(-pow(p.y/thick, 2.0))*smoothstep(reach, reach*0.45, along);
	float away = smoothstep(0.02, 0.10, length(p));
	float dust = mix(0.02, 0.06, grown)*band;
	float points = (sparks(p, 90.0, 0.10 + 0.35*grown) + sparks(p + 0.37, 170.0, 0.15 + 0.4*grown)*0.7)*band;
	ALBEDO = vec3(1.0, 0.80, 0.50);
	ALPHA = clamp((dust + points*mix(0.7, 2.2, grown))*away*smoothstep(0.0, 0.05, grown), 0.0, 1.0);
}
"""

func _init() -> void:
	name = "StarBelt"
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE*FAR_M*2.0*HALF
	mesh = quad
	var shader := Shader.new()
	shader.code = GLITTER
	var dress := ShaderMaterial.new()
	dress.shader = shader
	material_override = dress
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 1000.0
	hide()

## share: of all the star gives. From a hundred billionth on it can be seen.
func follow(share: float, sun: Vector3, eye: Camera3D) -> void:
	var grown := clampf((log(maxf(share, 1e-30))/log(10.0) + 12.0)/9.0, 0.0, 1.0)
	visible = grown > 0.0 and eye != null and eye.is_inside_tree()
	if not visible:
		return
	material_override.set_shader_parameter("grown", grown)
	global_transform = Transform3D(Basis.looking_at(-sun, Vector3(0.25, 1.0, 0.1).normalized() if absf(sun.y) < 0.95 else Vector3.RIGHT), eye.global_position + sun*FAR_M)
