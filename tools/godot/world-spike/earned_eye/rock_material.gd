extends RefCounted
## Shared rock and dust surface for the crash site. Presentation only: colours
## and relief are artistic, never evidence about composition. The baked bedrock
## (surfaces.gd) is projected in world space, so beds run level through every
## rock and no surface shows a stretched or tiled UV.
const Surfaces = preload("res://earned_eye/surfaces.gd")
const SEED := 0x2A71
const DUST := Color(0.545, 0.435, 0.335)
const STRATA := """// The beds the whole country is laid down in, each its own colour: ash, rust, pale
// evaporite, dark flow. The same height is the same bed everywhere.
vec3 strata(float h, float k) {
	float a=texture(grain_map,vec2(h*k,0.37)).a; float b=texture(grain_map,vec2(h*k*4.3+0.3,0.71)).a;
	vec3 c=mix(vec3(0.120,0.092,0.082),vec3(0.262,0.142,0.088),smoothstep(0.34,0.50,a));
	c=mix(c,vec3(0.352,0.262,0.182),smoothstep(0.52,0.66,a));
	c=mix(c,vec3(0.172,0.148,0.156),smoothstep(0.60,0.72,b)*0.75);
	return c*(0.82+0.36*b);
}
"""
const CODE := """
shader_type spatial;
uniform vec4 base_color : source_color = vec4(0.31,0.29,0.26,1.0);
uniform vec4 dust_color : source_color = vec4(0.545,0.435,0.335,1.0);
// 0 = bare rock, 1 = every upward face lies under settled dust.
uniform float dust = 0.8;
// Metres a vertex may sink inward along its normal; never outward, so a
// native collision sphere always stays the outer envelope.
uniform float carve = 0.0;
uniform float carve_scale = 1.0;
uniform float facet = 0.0;
// Rock texture repeats per metre: small stones show finer grain.
uniform float grain = 0.25;
// 1 = a stone that has rolled: its beds lie as it fell, not level with the land.
uniform float loose = 0.0;
// How much of the country's own bed colours show in it (0 for rock with a colour of its own).
uniform float beds = 0.0;
uniform sampler2D rock_colour : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_normal : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain_map : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 wp;
varying vec3 wn;
varying vec3 rp;
varying vec3 rn;
varying mat3 lie;
varying float rise;
""" + STRATA + """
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
	wn=normalize(mat3(MODEL_MATRIX)*(NORMAL/vec3(dot(MODEL_MATRIX[0],MODEL_MATRIX[0]),dot(MODEL_MATRIX[1],MODEL_MATRIX[1]),dot(MODEL_MATRIX[2],MODEL_MATRIX[2]))));
	rp=wp; rn=wn; lie=mat3(1.0); rise=1.0;
	if (loose>0.5) {
		vec3 span=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
		lie=mat3(MODEL_MATRIX[0].xyz/span.x,MODEL_MATRIX[1].xyz/span.y,MODEL_MATRIX[2].xyz/span.z);
		rp=VERTEX*span+fract(MODEL_MATRIX[3].xyz*7.31)*4.0;
		rn=wn*lie;
		// Height in the stone, from where it goes into the ground.
		rise=(wp.y-MODEL_MATRIX[3].y)/max(max(span.x,span.y),span.z);
	}
}
void fragment() {
	vec3 n=normalize(wn);
	if (facet>0.0) {
		vec3 f=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
		f*=sign(dot(f,VIEW)+1e-5);
		n=normalize(mix(n,(INV_VIEW_MATRIX*vec4(f,0.0)).xyz,facet));
	}
	vec3 w=pow(abs(loose>0.5?normalize(rn):n),vec3(5.0)); w/=(w.x+w.y+w.z);
	vec3 q=rp*grain;
	vec2 ux=vec2(q.z,-q.y); vec2 uy=q.xz+0.37; vec2 uz=vec2(q.x+0.61,-q.y);
	vec4 cx=texture(rock_colour,ux); vec4 cy=texture(rock_colour,uy); vec4 cz=texture(rock_colour,uz);
	vec4 nx=texture(rock_normal,ux); vec4 ny=texture(rock_normal,uy); vec4 nz=texture(rock_normal,uz);
	// The higher surface wins where two projections meet, so seams stay crisp.
	w=max(w*(0.35+vec3(cx.a,cy.a,cz.a)),0.0001); w/=(w.x+w.y+w.z);
	vec4 c=cx*w.x+cy*w.y+cz*w.z;
	vec4 m=nx*w.x+ny*w.y+nz*w.z;
	vec2 gx=nx.rg*2.0-1.0; vec2 gy=ny.rg*2.0-1.0; vec2 gz=nz.rg*2.0-1.0;
	vec3 g=vec3(0.0,-gx.y,gx.x)*w.x+vec3(gy.x,0.0,gy.y)*w.y+vec3(gz.x,-gz.y,0.0)*w.z;
	vec4 soil=texture(grain_map,wp.xz*0.9); float macro=texture(grain_map,wp.xz*0.043).a;
	float up=smoothstep(0.42,0.92,n.y+0.55*(0.5-c.a)+0.25*(soil.a-0.5));
	float cover=clamp(up*dust*(0.72+0.6*macro),0.0,1.0);
	// Dust has blown up against the foot of every loose stone, so it lies in the ground and not on it.
	cover=max(cover,loose*(1.0-smoothstep(-0.10,0.24,rise+0.30*(soil.a-0.5)))*0.92);
	g*=mix(1.15,0.25,cover);
	// Pits and grains that only a near eye can tell.
	float near=1.0-smoothstep(1.2,4.5,length(VERTEX));
	float pit=0.5;
	if (near>0.0) {
		vec3 f=rp*3.4;
		vec4 px=texture(grain_map,vec2(f.z,-f.y)); vec4 py=texture(grain_map,f.xz+0.37); vec4 pz=texture(grain_map,vec2(f.x+0.61,-f.y));
		pit=mix(0.5,px.a*w.x+py.a*w.y+pz.a*w.z,near);
		vec2 ax=px.rg*2.0-1.0; vec2 ay=py.rg*2.0-1.0; vec2 az=pz.rg*2.0-1.0;
		g+=near*mix(0.75,0.45,cover)*(vec3(0.0,-ax.y,ax.x)*w.x+vec3(ay.x,0.0,ay.y)*w.y+vec3(az.x,-az.y,0.0)*w.z);
	}
	g=lie*g;
	vec3 shaded=normalize(n+(g-dot(g,n)*n));
	NORMAL=normalize((VIEW_MATRIX*vec4(shaded,0.0)).xyz);
	// Greyer than the dust it sheds, with the beds' own colour showing through.
	vec3 tint=c.rgb/vec3(0.185,0.135,0.098);
	vec3 own=beds>0.0?mix(base_color.rgb,strata(wp.y+0.9*(macro-0.5)+0.15*sin(wp.x*0.7+wp.z*0.9),0.105),beds):base_color.rgb;
	vec3 rock=mix(vec3(dot(tint,vec3(0.33))),tint,0.75)*own*(0.82+0.36*macro)*(0.62+0.76*pit);
	vec3 settled=dust_color.rgb*mix(0.72,1.08,macro)*(0.84+0.32*soil.a);
	ALBEDO=mix(rock,settled,cover);
	ROUGHNESS=mix(m.b,1.0,cover);
	SPECULAR=0.3;
	AO=mix(m.a,1.0,cover*0.7);
	AO_LIGHT_AFFECT=0.25;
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
	m.set_shader_parameter("rock_colour", Surfaces.texture("rock_colour"))
	m.set_shader_parameter("rock_normal", Surfaces.texture("rock_normal"))
	m.set_shader_parameter("grain_map", map("grain"))
	return m

static func map(kind: String) -> ImageTexture:
	if not _maps.has(kind):
		_maps[kind] = _bake(kind)
	return _maps[kind]

static func _bake(kind: String) -> ImageTexture:
	var size := 256
	var noise := FastNoiseLite.new()
	noise.seed = SEED + kind.hash() % 1000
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
