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
// Mesh space to the hull's own axes, so soot sits round the torn panel.
uniform mat4 to_hull = mat4(1.0);
uniform float soot = 0.0;
uniform float fine = 1.0;
uniform float amount = 1.0;
varying vec3 p;
varying vec3 hull;
varying vec3 n;
void vertex() { p=VERTEX*fine; n=NORMAL; hull=(to_hull*vec4(VERTEX,1.0)).xyz; }
void fragment() {
	vec3 a=abs(normalize(n));
	vec2 uv=a.y>max(a.x,a.z)?p.xz:(a.x>a.z?p.zy:p.xy);
	float blotch=texture(grain_map,uv*0.9).a*0.65+texture(grain_map,uv*4.1).a*0.35;
	vec3 world=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.0)).xyz);
	float top=smoothstep(0.35,0.9,world.y);
	// Side faces keep streaks thrown up by the landing, heavier low down.
	float splash=(1.0-top)*smoothstep(0.35,-0.75,p.y)*0.55;
	float cover=clamp((top*0.85+splash)*smoothstep(0.32,0.66,blotch+top*0.14),0.0,0.9);
	// Burnt on: densest at the tear, drawn up and back by the slide.
	vec3 r=hull-vec3(-0.77,-0.34,-0.50);
	r.y*=r.y>0.0?0.75:1.3; r.z*=r.z>0.0?0.62:1.3;
	float burnt=soot*smoothstep(0.78,0.22,length(r)+0.55*(blotch-0.5));
	ALBEDO=mix(dust_color.rgb*mix(0.8,1.1,blotch),vec3(0.018,0.016,0.015),burnt*(1.0-0.45*cover));
	ROUGHNESS=1.0;
	SPECULAR=0.1;
	ALPHA=max(cover*amount,burnt*0.88);
}
"""

static var _shader: Shader

## fine: how many times finer the blotches are, for machines smaller than the wreck.
static func coat(to_hull := Transform3D.IDENTITY, soot := 0.0, fine := 1.0, amount := 1.0) -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODE
	var dust := ShaderMaterial.new()
	dust.shader = _shader
	dust.set_shader_parameter("grain_map", RockMaterial.map("grain"))
	dust.set_shader_parameter("dust_color", RockMaterial.DUST)
	dust.set_shader_parameter("to_hull", to_hull)
	dust.set_shader_parameter("soot", soot)
	dust.set_shader_parameter("fine", fine)
	dust.set_shader_parameter("amount", amount)
	return dust

static func apply(wreck: Node) -> int:
	var covered := 0
	for part in ["CoreMesh", "BatteryMesh", "PowerHarnessMesh"]:
		var node := wreck.find_child(part, true, false) as MeshInstance3D
		if node != null:
			var to_hull := Transform3D.IDENTITY
			var at: Node = node
			while at is Node3D:
				to_hull = (at as Node3D).transform*to_hull
				if at == wreck:
					break
				at = at.get_parent()
			node.material_overlay = coat(to_hull, 1.0)
			covered += 1
	return covered
