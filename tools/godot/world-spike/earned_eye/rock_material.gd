extends RefCounted
## Shared rock, dust and stone surface for the crash site (graphics pass 3).
## Presentation only: colours and relief are artistic, never evidence about
## composition. Two seamless textures are baked once from engine noise and
## projected in world space, so no surface shows a stretched or tiled UV, and
## each pixel costs texture reads rather than the old per-pixel hash noise.

const SEED := 0x2A71
const DUST := Color(0.47, 0.415, 0.355)
const CODE := """
shader_type spatial;
uniform vec4 base_color : source_color = vec4(0.31,0.29,0.26,1.0);
uniform vec4 dust_color : source_color = vec4(0.47,0.415,0.355,1.0);
// 0 = bare rock, 1 = every upward face lies under settled dust.
uniform float dust = 0.8;
// Metres a vertex may sink inward along its normal; never outward, so a
// native collision sphere always stays the outer envelope.
uniform float carve = 0.0;
uniform float carve_scale = 1.0;
uniform float facet = 0.0;
// RGB = relief normal, A = height.
uniform sampler2D grain_map : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D crack_map : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 wp;
varying vec3 wn;

float hash3(vec3 p) { return fract(sin(dot(p,vec3(127.1,311.7,74.7)))*43758.5453); }
float noise3(vec3 p) {
	vec3 i=floor(p); vec3 f=fract(p); f=f*f*(3.0-2.0*f);
	float a=mix(hash3(i),hash3(i+vec3(1,0,0)),f.x);
	float b=mix(hash3(i+vec3(0,1,0)),hash3(i+vec3(1,1,0)),f.x);
	float c=mix(hash3(i+vec3(0,0,1)),hash3(i+vec3(1,0,1)),f.x);
	float d=mix(hash3(i+vec3(0,1,1)),hash3(i+vec3(1,1,1)),f.x);
	return mix(mix(a,b,f.y),mix(c,d,f.y),f.z);
}
void vertex() {
	if (carve>0.0) {
		vec3 q=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz*carve_scale;
		float n=0.65*noise3(q*1.1)+0.35*noise3(q*2.7+7.0);
		VERTEX-=NORMAL*carve*smoothstep(0.15,0.8,n);
	}
	wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	wn=normalize((MODEL_MATRIX*vec4(NORMAL,0.0)).xyz);
}
// Relief gradient (world axes) and height of one map, blended over 3 planes.
vec4 project_map(sampler2D map, vec3 p, vec3 w) {
	vec4 x=texture(map,p.zy); vec4 y=texture(map,p.xz); vec4 z=texture(map,p.xy);
	vec2 gx=x.rg*2.0-1.0; vec2 gy=y.rg*2.0-1.0; vec2 gz=z.rg*2.0-1.0;
	vec3 g=vec3(0.0,gx.y,gx.x)*w.x+vec3(gy.x,0.0,gy.y)*w.y+vec3(gz.x,gz.y,0.0)*w.z;
	return vec4(g,x.a*w.x+y.a*w.y+z.a*w.z);
}
void fragment() {
	vec3 n=normalize(wn);
	if (facet>0.0) {
		vec3 f=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
		f*=sign(dot(f,VIEW)+1e-5);
		n=normalize(mix(n,(INV_VIEW_MATRIX*vec4(f,0.0)).xyz,facet));
	}
	vec3 w=pow(abs(n),vec3(4.0)); w/=(w.x+w.y+w.z);
	float away=length(VERTEX);
	float near_fade=1.0-smoothstep(5.0,22.0,away);
	vec4 broad=project_map(crack_map,wp*vec3(0.30,0.46,0.30),w);
	vec4 mid=project_map(grain_map,wp*0.55,w);
	vec4 fine=project_map(grain_map,wp*2.9,w);
	float macro=texture(grain_map,wp.xz*0.043).a;
	float up=smoothstep(0.30,0.95,n.y+0.30*(mid.a-0.5)+0.20*(broad.a-0.5));
	float cover=clamp(up*dust*(0.72+0.6*macro),0.0,1.0);
	// Dust softens the relief below it; bare faces keep hard joints.
	vec3 g=broad.xyz*mix(1.15,0.18,cover)+mid.xyz*mix(0.75,0.42,cover)+fine.xyz*0.42*near_fade;
	vec3 shaded=normalize(n+(g-dot(g,n)*n));
	NORMAL=normalize((VIEW_MATRIX*vec4(shaded,0.0)).xyz);
	float cavity=smoothstep(0.15,0.70,0.55*broad.a+0.45*mid.a);
	float bed=wp.y*2.6+0.5*broad.a+0.9*macro;
	float strata=smoothstep(0.25,0.75,noise3(vec3(floor(bed)*3.7,0.0,1.0))*0.6+0.4*noise3(vec3(bed*4.0,2.0,0.0)));
	vec3 rock=base_color.rgb*mix(0.72,1.12,cavity)*mix(0.82,1.12,strata)*(0.82+0.36*fine.a);
	vec3 soil=dust_color.rgb*mix(0.66,1.12,macro)*(0.80+0.40*mid.a)*(0.88+0.24*fine.a);
	ALBEDO=mix(rock,soil,cover);
	ROUGHNESS=mix(0.86,1.0,cover);
	SPECULAR=0.25;
	AO=mix(mix(0.62,1.0,cavity),1.0,cover*0.7);
	AO_LIGHT_AFFECT=0.12;
}
"""

static var _shader: Shader
static var _maps := {}

static func shader() -> Shader:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODE
	return _shader

static func make(color: Color, dust: float = 0.8, carve: float = 0.0, carve_scale: float = 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader()
	m.set_shader_parameter("base_color", color)
	m.set_shader_parameter("dust_color", DUST)
	m.set_shader_parameter("dust", dust)
	m.set_shader_parameter("carve", carve)
	m.set_shader_parameter("carve_scale", carve_scale)
	m.set_shader_parameter("facet", 0.75 if carve > 0.0 else 0.0)
	m.set_shader_parameter("grain_map", map("grain"))
	m.set_shader_parameter("crack_map", map("crack"))
	return m

static func map(kind: String) -> ImageTexture:
	if not _maps.has(kind):
		_maps[kind] = _bake(kind)
	return _maps[kind]

static func _bake(kind: String) -> ImageTexture:
	var size := 256
	var noise := FastNoiseLite.new()
	noise.seed = SEED + kind.hash() % 1000
	if kind == "crack":
		noise.noise_type = FastNoiseLite.TYPE_CELLULAR
		noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		noise.frequency = 0.026
		noise.domain_warp_enabled = true
		noise.domain_warp_amplitude = 26.0
		noise.domain_warp_frequency = 0.018
		noise.fractal_type = FastNoiseLite.FRACTAL_FBM
		noise.fractal_octaves = 3
	else:
		noise.frequency = 0.022
		noise.fractal_octaves = 6
		noise.fractal_gain = 0.58
	var height := noise.get_seamless_image(size, size)
	height.convert(Image.FORMAT_L8)
	var normal := height.duplicate() as Image
	normal.convert(Image.FORMAT_RGBA8)
	normal.bump_map_to_normal_map(5.0)
	normal.convert(Image.FORMAT_RGBA8)
	var pixels := normal.get_data()
	var levels := height.get_data()
	for i in range(size*size):
		pixels[i*4 + 3] = levels[i]
	var packed := Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, pixels)
	packed.generate_mipmaps()
	return ImageTexture.create_from_image(packed)
