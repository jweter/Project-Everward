extends RefCounted
## How each rock looks up close: its colour, its grain, the way it shines and the
## way it broke. The same source always looks the same, in the hand of the arm, on
## the ledge and in every test picture. An illustration only: a look proves nothing
## about what a rock is made of, and the readings never come from here.
const Surfaces = preload("res://earned_eye/surfaces.gd")
const RockMaterial = preload("res://earned_eye/rock_material.gd")
const CrashSite = preload("res://earned_eye/crash_site.gd")

## kind and stretch: the shape. bands, grains, flecks, gloss, clear: 0 to 1.
const LOOKS := {
	"awakening-lot-01": {"kind":0, "stretch":Vector3(1.0,0.82,0.92), "base":Color(0.13,0.14,0.13), "second":Color(0.34,0.36,0.20), "grains":0.85, "size":9.0, "gloss":0.35},
	"awakening-lot-02": {"kind":3, "stretch":Vector3(1.0,0.66,0.86), "base":Color(0.36,0.19,0.12), "second":Color(0.17,0.15,0.16), "bands":0.95, "size":5.0, "flecks":0.10, "gloss":0.30},
	"awakening-lot-03": {"kind":5, "stretch":Vector3(0.94,0.86,1.0), "base":Color(0.66,0.64,0.60), "second":Color(0.30,0.29,0.31), "grains":0.95, "size":12.0, "flecks":0.10, "gloss":0.45},
	"awakening-lot-04": {"kind":1, "stretch":Vector3(1.0,0.78,0.80), "base":Color(0.44,0.45,0.47), "second":Color(0.21,0.19,0.18), "grains":0.45, "size":7.0, "flecks":0.75, "gloss":0.60},
	"awakening-lot-05": {"kind":6, "stretch":Vector3(0.82,1.0,0.80), "base":Color(0.16,0.22,0.19), "second":Color(0.45,0.29,0.18), "grains":0.55, "size":8.0, "flecks":0.45, "gloss":0.50},
	"awakening-lot-06": {"kind":2, "stretch":Vector3(1.0,0.52,0.90), "base":Color(0.075,0.078,0.09), "second":Color(0.23,0.24,0.27), "bands":0.65, "size":9.0, "flecks":0.30, "gloss":0.80},
	"awakening-lot-07": {"kind":7, "stretch":Vector3(0.90,0.92,1.0), "base":Color(0.50,0.35,0.17), "second":Color(0.72,0.58,0.36), "grains":0.50, "size":6.0, "gloss":0.85, "clear":0.60},
	"awakening-lot-08": {"kind":4, "stretch":Vector3(1.0,0.74,1.0), "base":Color(0.78,0.76,0.70), "second":Color(0.58,0.63,0.66), "bands":0.35, "size":4.0, "gloss":0.12},
	"awakening-lot-09": {"kind":5, "stretch":Vector3(0.84,1.0,0.78), "base":Color(0.13,0.19,0.29), "second":Color(0.42,0.52,0.62), "grains":0.60, "size":7.0, "gloss":0.95, "clear":0.55},
	"awakening-lot-10": {"kind":3, "stretch":Vector3(0.96,0.70,1.0), "base":Color(0.49,0.38,0.25), "second":Color(0.71,0.60,0.44), "bands":0.80, "size":8.0, "flecks":0.08, "gloss":0.25},
	"awakening-lot-11": {"kind":1, "stretch":Vector3(0.88,0.94,1.0), "base":Color(0.33,0.11,0.09), "second":Color(0.58,0.30,0.22), "grains":0.70, "size":8.0, "gloss":0.90, "clear":0.45},
	"crash-outcrop-a": {"kind":2, "stretch":Vector3(1.0,0.80,0.90), "base":Color(0.33,0.29,0.25), "second":Color(0.17,0.16,0.16), "grains":0.55, "size":10.0, "flecks":0.12, "gloss":0.20},
	"crash-outcrop-b": {"kind":4, "stretch":Vector3(0.95,0.75,1.0), "base":Color(0.36,0.25,0.19), "second":Color(0.55,0.44,0.34), "bands":0.70, "size":6.0, "gloss":0.22},
	"crash-outcrop-c": {"kind":6, "stretch":Vector3(1.0,0.86,0.80), "base":Color(0.25,0.27,0.29), "second":Color(0.52,0.53,0.52), "grains":0.80, "size":8.0, "flecks":0.25, "gloss":0.35},
}
const MARKS := ["-fresh-", ":fresh-", "-cut-", ":cut-", "-portion-", ":portion-"]
static var _shader: Shader
static var _soft := {}

## The rock a lot came from: fresh pieces, cuts, portions and powders look like it.
static func source_of(lot: String) -> String:
	var name := lot.get_slice(":", lot.get_slice_count(":") - 1) if lot.begins_with("campaign-") or lot.begins_with("bulk:") else lot
	for mark: String in MARKS:
		if name.contains(mark):
			return name.left(name.find(mark))
	return name

static func look_of(lot: String) -> Dictionary:
	var source := source_of(lot)
	if LOOKS.has(source):
		return LOOKS[source]
	# A rock without a drawn look gets one from its name, always the same.
	var rng := RandomNumberGenerator.new()
	rng.seed = source.hash()
	var crag := source.begins_with("crash-")
	var base := CrashSite.crag_colour(source) if crag else Color.from_hsv(rng.randf_range(0.02, 0.62), rng.randf_range(0.08, 0.40), rng.randf_range(0.22, 0.62))
	var glassy := crag and not CrashSite.glass_of(source).is_empty()
	return {"kind":rng.randi() % Surfaces.KINDS, "stretch":Vector3(1.0, rng.randf_range(0.66, 1.0), rng.randf_range(0.78, 1.0)), "base":base,
		"second":base.lightened(0.35) if rng.randf() < 0.5 else base.darkened(0.45), "bands":0.7 if rng.randf() < 0.4 else 0.0, "grains":rng.randf_range(0.4, 0.9),
		"size":rng.randf_range(5.0, 11.0), "flecks":rng.randf_range(0.0, 0.3), "gloss":0.85 if glassy else rng.randf_range(0.15, 0.5), "clear":0.4 if glassy else 0.0}

static func mesh_of(lot: String, detail: int = 2) -> ArrayMesh:
	return Surfaces.rock(int(look_of(lot)["kind"]), detail)

static func lowest(mesh: ArrayMesh) -> float:
	var low := INF
	for p: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		low = minf(low, p.y)
	return low

## Half the size of the stone along each axis, for one whose longest is `radius`.
static func size_of(lot: String, radius: float) -> Vector3:
	return Vector3(look_of(lot)["stretch"])*radius

static func material_of(lot: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader()
	m.set_shader_parameter("rock_normal", Surfaces.texture("rock_normal"))
	m.set_shader_parameter("grain_map", RockMaterial.map("grain"))
	dress(m, lot)
	return m

## Turns an existing surface into this lot's rock.
static func dress(m: ShaderMaterial, lot: String) -> void:
	var look := look_of(lot)
	m.set_shader_parameter("base_color", look["base"])
	m.set_shader_parameter("second_color", look["second"])
	for key in ["bands", "grains", "flecks", "gloss", "clear"]:
		m.set_shader_parameter(key, float(look.get(key, 0.0)))
	m.set_shader_parameter("size", float(look["size"]))

static func shader() -> Shader:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODE
	return _shader

const CODE := """
shader_type spatial;
uniform vec4 base_color : source_color = vec4(0.4,0.4,0.4,1.0);
uniform vec4 second_color : source_color = vec4(0.2,0.2,0.2,1.0);
uniform float bands = 0.0;
uniform float grains = 0.5;
uniform float flecks = 0.0;
uniform float gloss = 0.3;
uniform float clear = 0.0;
// Grains across one unit of the picture.
uniform float size = 8.0;
// 0 = as it broke, 1 = cut or cast smooth.
uniform float smooth_cut = 0.0;
// 0 = dry rock, 1 = fully molten: the grain is gone and the surface flows.
uniform float melted = 0.0;
// How much of the melt is still skinned over.
uniform float crust = 0.0;
uniform sampler2D rock_normal : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain_map : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 op;
varying vec3 on;
varying mat3 turn;

vec3 hash33(vec3 p) {
	p=vec3(dot(p,vec3(127.1,311.7,74.7)),dot(p,vec3(269.5,183.3,246.1)),dot(p,vec3(113.5,271.9,124.6)));
	return fract(sin(p)*43758.5453);
}
float noise3(vec3 p) {
	vec3 i=floor(p); vec3 f=fract(p); f=f*f*(3.0-2.0*f);
	float a=mix(hash33(i).x,hash33(i+vec3(1,0,0)).x,f.x);
	float b=mix(hash33(i+vec3(0,1,0)).x,hash33(i+vec3(1,1,0)).x,f.x);
	float c=mix(hash33(i+vec3(0,0,1)).x,hash33(i+vec3(1,0,1)).x,f.x);
	float d=mix(hash33(i+vec3(0,1,1)).x,hash33(i+vec3(1,1,1)).x,f.x);
	return mix(mix(a,b,f.y),mix(c,d,f.y),f.z);
}
// The crystal a point lies in: its own random numbers, and how near its edge is.
vec4 crystal(vec3 p) {
	vec3 i=floor(p); vec3 f=fract(p);
	float best=9.0; float next=9.0; vec3 id=vec3(0.0);
	for (int x=-1;x<=1;x++) for (int y=-1;y<=1;y++) for (int z=-1;z<=1;z++) {
		vec3 c=vec3(float(x),float(y),float(z));
		vec3 r=hash33(i+c);
		vec3 d=c+r-f;
		float l=dot(d,d);
		if (l<best) { next=best; best=l; id=hash33(i+c+17.0); }
		else if (l<next) next=l;
	}
	return vec4(id,sqrt(next)-sqrt(best));
}
void vertex() {
	vec3 span=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	op=VERTEX*span;
	on=normalize(NORMAL/span);
	turn=mat3(MODEL_MATRIX[0].xyz/span.x,MODEL_MATRIX[1].xyz/span.y,MODEL_MATRIX[2].xyz/span.z);
}
void fragment() {
	vec3 n=normalize(on);
	vec3 w=pow(abs(n),vec3(5.0)); w/=(w.x+w.y+w.z);
	vec3 q=op*1.6;
	vec4 nx=texture(rock_normal,q.zy); vec4 ny=texture(rock_normal,q.xz+0.37); vec4 nz=texture(rock_normal,q.xy+0.61);
	vec3 f=op*2.7;
	vec4 px=texture(grain_map,f.zy); vec4 py=texture(grain_map,f.xz+0.37); vec4 pz=texture(grain_map,f.xy+0.61);
	float pit=px.a*w.x+py.a*w.y+pz.a*w.z;
	vec2 ax=nx.rg*2.0-1.0+0.6*(px.rg*2.0-1.0); vec2 ay=ny.rg*2.0-1.0+0.6*(py.rg*2.0-1.0); vec2 az=nz.rg*2.0-1.0+0.6*(pz.rg*2.0-1.0);
	vec3 g=vec3(0.0,ax.y,ax.x)*w.x+vec3(ay.x,0.0,ay.y)*w.y+vec3(az.x,az.y,0.0)*w.z;
	float raw=(1.0-0.85*smooth_cut)*(1.0-melted);

	vec3 wavy=op+0.10*vec3(noise3(op*3.0),noise3(op*3.0+9.0),noise3(op*3.0+21.0));
	float bed=noise3(vec3(wavy.x*0.7,wavy.y*size*1.6,wavy.z*0.7)+3.0);
	vec4 c=crystal(wavy*size*1.7);
	vec4 fine=crystal(op*size*4.2+5.0);
	float patchy=noise3(op*size*0.45+31.0);
	float solid=1.0-melted;
	float mixed=bands*smoothstep(0.38,0.62,bed)+(1.0-bands)*mix(smoothstep(0.72,1.0,c.x),step(0.86,fine.y),0.4)*(0.35+1.1*patchy)*grains;
	mixed=mix(mixed,0.35,melted);
	vec3 colour=mix(base_color.rgb,second_color.rgb,clamp(mixed,0.0,1.0));
	colour*=mix(1.0,0.66+0.68*c.y,grains*solid);
	colour*=mix(1.0,0.70+0.60*fine.z,0.7*solid);
	colour*=0.78+0.44*mix(0.5,noise3(op*2.3+50.0),solid);
	colour*=mix(1.0,0.55+0.9*pit,raw);
	// Dark seams between the crystals.
	colour*=mix(1.0,smoothstep(0.0,0.10,c.w),0.45*grains*raw);

	float fleck=step(1.0-0.22*flecks,fine.x)*smoothstep(0.02,0.08,fine.w)*solid;
	// A crystal face catches the light as one little mirror, so the rock glints as it turns.
	float face=smoothstep(0.55,0.95,c.z)*gloss*grains*solid;
	vec3 tilt=(c.xyz-0.5)*1.1*face+(fine.yzx-0.5)*1.3*fleck;
	vec3 flow=vec3(0.0);
	float skin=0.0;
	if (melted>0.0) {
		// Slow currents, and rafts of skin that drift on them while part is still solid.
		vec3 s=op*5.0+1.6*vec3(noise3(op*3.1+TIME*0.05),0.0,noise3(op*3.1+7.0-TIME*0.04));
		flow=melted*0.62*vec3(noise3(s)-0.5,0.0,noise3(s+13.0)-0.5);
		float raft=noise3(op*5.5+vec3(TIME*0.03,0.0,TIME*0.02))*0.7+noise3(op*13.0)*0.3;
		skin=melted*smoothstep(0.0,0.05,raft-(1.0-0.62*crust));
		flow+=skin*0.5*(px.rgb-0.5);
		colour=mix(colour*mix(1.0,0.36+0.34*noise3(s*0.8+40.0),melted),colour*(0.75+0.6*pit),skin);
	}
	vec3 bent=g*1.05*raw+tilt+flow;
	vec3 shaded=normalize(n+bent-dot(bent,n)*n);
	NORMAL=normalize((VIEW_MATRIX*vec4(turn*shaded,0.0)).xyz);

	float rough=mix(0.92,0.42,gloss)+0.16*(0.5-pit)*raw;
	rough=mix(rough,0.16,face);
	rough=mix(rough,0.24,fleck);
	rough=mix(rough,min(rough,0.42),smooth_cut*0.8);
	ROUGHNESS=clamp(mix(mix(rough,0.07,melted),0.75,skin),0.05,1.0);
	METALLIC=0.92*fleck;
	SPECULAR=mix(0.35,0.6,max(gloss,melted));
	ALBEDO=mix(colour,mix(second_color.rgb,vec3(0.85,0.80,0.72),0.45),fleck);
	// Clear crystal lets light through where it is thin.
	float rim=pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),2.0);
	ALBEDO=mix(ALBEDO,second_color.rgb*1.25,clear*0.55*rim*solid);
	BACKLIGHT=second_color.rgb*0.5*clear;
	AO=mix(1.0,clamp(0.45+0.9*pit,0.0,1.0),raw);
	AO_LIGHT_AFFECT=0.3;
}
"""

# ------------------------------------------------------------------ the bench round it
## Worn metal, ceramic and paint: a base colour, broken up by fine scratches and
## smudges. `brushed` runs the scratches one way.
static func worn(colour: Color, metallic: float, roughness: float, brushed: bool = true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.metallic = metallic
	m.roughness = minf(1.0, roughness*1.45)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(1.1, 1.1, 1.1)
	m.roughness_texture = soft("brushed" if brushed else "cast", false)
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.normal_enabled = true
	m.normal_scale = 0.16 if brushed else 0.55
	m.normal_texture = soft("brushed" if brushed else "cast", true)
	return m

static func soft(kind: String, bumps: bool) -> ImageTexture:
	var key := kind + ("n" if bumps else "")
	if _soft.has(key):
		return _soft[key]
	var noise := FastNoiseLite.new()
	noise.seed = 41 + kind.length()
	noise.frequency = 0.05
	noise.fractal_octaves = 4
	var img := noise.get_seamless_image(128, 128)
	if kind == "brushed":
		# Long along one axis: squeeze a strip and stretch it back.
		img.resize(6, 128, Image.INTERPOLATE_LANCZOS)
		img.resize(128, 128, Image.INTERPOLATE_CUBIC)
	img.convert(Image.FORMAT_RGBA8)
	if bumps:
		img.bump_map_to_normal_map(3.0)
	img.generate_mipmaps()
	_soft[key] = ImageTexture.create_from_image(img)
	return _soft[key]

## A round pot with walls and a floor, made by turning its outline.
static func pot(inner: float, outer: float, low: float, floor_y: float, high: float) -> ArrayMesh:
	var line: Array[Vector2] = [Vector2(0, floor_y), Vector2(inner - 0.03, floor_y), Vector2(inner, floor_y + 0.03), Vector2(inner, high - 0.02), Vector2(inner + 0.02, high), Vector2(outer - 0.02, high), Vector2(outer, high - 0.02), Vector2(outer, low), Vector2(0, low)]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 64
	for k in line.size() - 1:
		var run := (line[k + 1] - line[k]).normalized()
		for i in SIDES:
			var a := TAU*i/SIDES
			var b := TAU*(i + 1)/SIDES
			for corner in [[k, a], [k + 1, a], [k + 1, b], [k, a], [k + 1, b], [k, b]]:
				var at: Vector2 = line[corner[0]]
				tool.set_normal(Vector3(-run.y*cos(corner[1]), run.x, -run.y*sin(corner[1])))
				tool.add_vertex(Vector3(at.x*cos(corner[1]), at.y, at.x*sin(corner[1])))
	return tool.commit()

static var _blocks := {}
## A box with rounded edges, so every edge catches the light as a real one does.
static func block(size: Vector3) -> ArrayMesh:
	if _blocks.has(size):
		return _blocks[size]
	var half := size*0.5
	var r := clampf(minf(size.x, minf(size.y, size.z))*0.22, 0.0, 0.03)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var index := PackedInt32Array()
	for axis in 3:
		for side: float in [-1.0, 1.0]:
			var u := (axis + 1) % 3
			var v := (axis + 2) % 3
			var first := points.size()
			for i in 4:
				for j in 4:
					var core := Vector3.ZERO
					var out := Vector3.ZERO
					core[axis] = side*(half[axis] - r)
					out[axis] = side
					core[u] = (half[u] - r)*(-1.0 if i < 2 else 1.0)
					core[v] = (half[v] - r)*(-1.0 if j < 2 else 1.0)
					if i in [0, 3]:
						out[u] = signf(core[u])
					if j in [0, 3]:
						out[v] = signf(core[v])
					out = out.normalized()
					points.append(core + out*r)
					normals.append(out)
			for i in 3:
				for j in 3:
					var a := first + i*4 + j
					var quad := [a, a + 4, a + 5, a, a + 5, a + 1] if side < 0.0 else [a, a + 5, a + 4, a, a + 1, a + 5]
					index.append_array(PackedInt32Array(quad))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_blocks[size] = mesh
	return mesh

## A dark room with three soft lamps: what the metal and the crystals reflect.
static func studio() -> Environment:
	var img := Image.create(128, 64, false, Image.FORMAT_RGBF)
	for y in 64:
		for x in 128:
			var up := 1.0 - y/63.0
			var c := Color(0.040, 0.046, 0.052).lerp(Color(0.13, 0.145, 0.16), up)
			for lamp in [[34.0, 14.0, 12.0, 6.0, Color(3.4, 3.2, 2.9)], [92.0, 20.0, 7.0, 11.0, Color(1.1, 1.35, 1.7)], [66.0, 5.0, 26.0, 2.5, Color(1.5, 1.5, 1.5)],
					# A row of low windows: what a pool of melt mirrors.
					[8.0, 23.0, 4.5, 2.2, Color(2.0, 2.0, 1.9)], [40.0, 23.0, 4.5, 2.2, Color(2.0, 2.0, 1.9)], [72.0, 23.0, 4.5, 2.2, Color(2.0, 2.0, 1.9)], [104.0, 23.0, 4.5, 2.2, Color(2.0, 2.0, 1.9)]]:
				var dx := absf(x - lamp[0])
				dx = minf(dx, 128.0 - dx)
				var edge := (1.0 - smoothstep(lamp[2]*0.8, lamp[2]*1.25, dx))*(1.0 - smoothstep(lamp[3]*0.8, lamp[3]*1.25, absf(y - lamp[1])))
				c += lamp[4]*edge
			img.set_pixel(x, y, c)
	var sky := Sky.new()
	var panorama := PanoramaSkyMaterial.new()
	panorama.panorama = ImageTexture.create_from_image(img)
	sky.sky_material = panorama
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.030, 0.037, 0.042)
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# The bench top fades into the dark room.
	env.fog_enabled = true
	env.fog_light_color = env.background_color
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 6.0
	env.fog_depth_end = 11.0
	env.fog_density = 1.0
	env.fog_sky_affect = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 3.0
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.3
	return env
