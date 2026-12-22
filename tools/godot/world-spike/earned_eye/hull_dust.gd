extends RefCounted
## Settled basin dust on the wreck's upward faces and ledges (graphics pass
## 3). One transparent overlay on the body meshes: authored materials, the
## port arm and every mesh stay untouched. Object space, so it rides along.
const RockMaterial = preload("res://earned_eye/rock_material.gd")
const CODE := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, shadows_disabled;
uniform vec4 dust_color : source_color = vec4(0.47,0.415,0.355,1.0);
uniform sampler2D grain_map : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 p;
varying vec3 n;
void vertex() { p=VERTEX; n=NORMAL; }
void fragment() {
	vec3 a=abs(normalize(n));
	vec2 uv=a.y>max(a.x,a.z)?p.xz:(a.x>a.z?p.zy:p.xy);
	float blotch=texture(grain_map,uv*0.9).a*0.65+texture(grain_map,uv*4.1).a*0.35;
	vec3 world=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.0)).xyz);
	float top=smoothstep(0.35,0.9,world.y);
	// Side faces keep streaks thrown up by the landing, heavier low down.
	float splash=(1.0-top)*smoothstep(0.35,-0.75,p.y)*0.55;
	ALBEDO=dust_color.rgb*mix(0.8,1.1,blotch);
	ROUGHNESS=1.0;
	SPECULAR=0.1;
	ALPHA=clamp((top*0.85+splash)*smoothstep(0.32,0.66,blotch+top*0.14),0.0,0.9);
}
"""

static func apply(wreck: Node) -> int:
	var shader := Shader.new()
	shader.code = CODE
	var dust := ShaderMaterial.new()
	dust.shader = shader
	dust.set_shader_parameter("grain_map", RockMaterial.map("grain"))
	dust.set_shader_parameter("dust_color", RockMaterial.DUST)
	var covered := 0
	for part in ["CoreMesh", "BatteryMesh"]:
		var node := wreck.find_child(part, true, false) as MeshInstance3D
		if node != null:
			node.material_overlay = dust
			covered += 1
	return covered
