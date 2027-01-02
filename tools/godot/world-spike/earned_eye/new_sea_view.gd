extends Node3D
## What lives in the water off a landing place (docs/SEAS_MK1.md): how green and how clear it is, the
## kelp and the reef where the native rules say they stand, schools of swimmers, and the light that
## comes down. Seen from the shore only the colour of the water tells of it.
const Living := preload("res://earned_eye/living_shaders.gd")
const Shapes := preload("res://earned_eye/living_shapes.gd")
const WIDE := 47
const BYTES := 8             # iron, plankton, kelp, reef, swimmers, rot, depth in fifths of a metre, can
const BLOCK := 6
const BUILD_MS := 5.0
const SCHOOLS := 6
const SEEN_M := 75.0         # nothing is farther than this under water

const KELP := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform float time = 0.0;
uniform vec2 wind = vec2(0.3, 0.1);
varying float own;
varying float high;
void vertex() {
	own = INSTANCE_CUSTOM.r; high = UV.y;
	vec3 root = (MODEL_MATRIX*vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float tall = INSTANCE_CUSTOM.g, phase = dot(root.xz, vec2(0.21, 0.17));
	// The swell runs over it; the tops lag behind.
	vec2 sway = vec2(sin(time*0.55 + phase - high*2.1), cos(time*0.43 + phase*1.3 - high*1.7))*0.13*tall*high*high + wind*0.03*tall*high*high;
	sway += 0.10*high*vec2(sin(time*1.6 + high*9.0 + own*30.0 + VERTEX.x*2.0), cos(time*1.4 + high*8.0 + own*20.0));
	vec3 p = (MODEL_MATRIX*vec4(VERTEX, 1.0)).xyz;
	p.xz += sway; p.y -= 0.35*length(sway)*high;
	VERTEX = (inverse(MODEL_MATRIX)*vec4(p, 1.0)).xyz;
}
void fragment() {
	vec3 c = mix(vec3(0.075, 0.070, 0.018), vec3(0.24, 0.23, 0.055), high)*mix(0.75, 1.25, own);
	c = mix(c, vec3(0.42, 0.20, 0.09), 0.35*smoothstep(0.7, 1.0, own));
	c *= 0.80 + 0.35*abs(sin(UV.x*3.14159));
	// What hangs right before the eye gives way.
	ALPHA = smoothstep(0.7, 1.7, length(VERTEX)); ALPHA_HASH_SCALE = 1.0;
	ALBEDO = c; ROUGHNESS = 0.6; SPECULAR = 0.15;
	BACKLIGHT = vec3(0.26, 0.30, 0.08)*(0.35 + 0.65*high);
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
"""
const REEF := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float night = 0.0;
varying float own;
varying vec3 at;
void vertex() { own = INSTANCE_CUSTOM.r; at = (MODEL_MATRIX*vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 a = own < 0.25 ? vec3(0.82, 0.26, 0.22) : own < 0.5 ? vec3(0.86, 0.55, 0.20) : own < 0.75 ? vec3(0.55, 0.28, 0.62) : vec3(0.80, 0.42, 0.52);
	float fine = texture(noise, at.xz*1.7 + at.y*0.9).r, rough = texture(noise, at.xz*0.45 + at.y*0.3).g;
	vec3 c = a*mix(0.35, 1.0, smoothstep(0.30, 0.62, fine))*mix(0.55, 1.1, rough);
	// The newest stone, at the tips, is still pale.
	c = mix(c, mix(a, vec3(0.96, 0.92, 0.86), 0.65), smoothstep(0.80, 1.0, UV.y));
	ALBEDO = c; ROUGHNESS = 0.8; SPECULAR = 0.2; BACKLIGHT = a*0.10;
	NORMAL_MAP = vec3(0.5 + 0.9*(fine - 0.5), 0.5 + 0.9*(rough - 0.5), 1.0); NORMAL_MAP_DEPTH = 0.0;
	EMISSION = a*0.05*night*smoothstep(0.7, 1.0, UV.y);
}
"""
const FISH := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform float time = 0.0;
uniform vec3 back = vec3(0.10, 0.22, 0.34);
uniform vec3 flank = vec3(0.75, 0.82, 0.84);
uniform vec3 mark = vec3(0.95, 0.55, 0.20);
uniform float night = 0.0;
varying float along;
varying float high;
vec3 way(vec4 s, float t) {
	// All of a school go round together, each on a line of its own beside the others.
	float a = t*0.34 + s.x*0.85;
	vec3 mid = vec3(cos(a)*5.6 + 1.5*cos(a*2.3), 0.9*sin(a*1.7), sin(a)*4.6 + 1.2*sin(a*1.9));
	vec3 off = (s.yzw - 0.5)*vec3(2.3, 1.5, 2.3);
	return mid + off*(1.0 + 0.22*sin(t*0.5 + s.y*6.0)) + 0.10*vec3(sin(t*1.3 + s.z*30.0), cos(t*1.1 + s.w*30.0), sin(t*1.2 + s.y*30.0));
}
void vertex() {
	vec4 s = INSTANCE_CUSTOM;
	vec3 p = way(s, time), ahead = normalize(way(s, time + 0.06) - p);
	vec3 side = normalize(cross(ahead, vec3(0.0, 1.0, 0.0))), up = cross(side, ahead);
	along = VERTEX.x; high = VERTEX.y;
	vec3 v = VERTEX*(0.75 + 0.5*s.w);
	v.z += 0.045*sin(time*11.0 + s.x*40.0 - v.x*16.0)*smoothstep(0.10, -0.24, v.x);
	VERTEX = p + ahead*v.x + up*v.y + side*v.z;
	NORMAL = normalize(ahead*NORMAL.x + up*NORMAL.y + side*NORMAL.z);
}
void fragment() {
	vec3 c = mix(flank, back, smoothstep(-0.01, 0.035, high));
	c = mix(c, mark, smoothstep(0.012, 0.004, abs(high - 0.008))*smoothstep(-0.2, -0.05, along));
	c = mix(c, vec3(0.01), smoothstep(0.014, 0.010, length(vec2(along - 0.17, high - 0.012))));
	ALBEDO = c; METALLIC = 0.55*smoothstep(0.03, -0.02, high); ROUGHNESS = 0.28; BACKLIGHT = flank*0.15;
	EMISSION = mark*night*0.25*smoothstep(0.012, 0.004, abs(high - 0.008));
}
"""
const SPECKS := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
uniform vec3 eye = vec3(0.0);
uniform float time = 0.0;
uniform float span = 16.0;
uniform float much = 0.1;
uniform float night = 0.0;
uniform vec3 light = vec3(0.4, 0.6, 0.6);
varying float show;
varying float own;
void vertex() {
	vec3 seat = INSTANCE_CUSTOM.xyz*span; own = INSTANCE_CUSTOM.w;
	vec3 p = seat + 0.5*vec3(sin(time*0.21 + own*40.0), 0.6*sin(time*0.17 + own*70.0) - time*0.03, cos(time*0.19 + own*55.0));
	p += span*floor((eye - p)/span + 0.5);
	float away = distance(p, eye);
	show = step(fract(own*13.7), much)*smoothstep(span*0.5, span*0.3, away)*smoothstep(0.25, 0.9, away)*step(p.y, -0.05);
	float size = mix(0.0035, 0.010, fract(own*5.1))*(1.0 + 0.10*away);
	VERTEX = p + (INV_VIEW_MATRIX[0].xyz*VERTEX.x + INV_VIEW_MATRIX[1].xyz*VERTEX.y)*size*step(0.001, show);
	MODELVIEW_MATRIX = VIEW_MATRIX;
}
void fragment() {
	float r = length(UV - 0.5)*2.0;
	ALBEDO = mix(light, vec3(0.72, 0.85, 0.45)*max(light.g, 0.02), 0.5*step(0.4, own)) + vec3(0.05, 0.70, 0.85)*night*step(0.72, own)*0.9;
	ALPHA = smoothstep(1.0, 0.2, r)*show*0.55;
}
"""
const RAYS := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 eye = vec3(0.0);
uniform vec3 down = vec3(0.0, -1.0, 0.0);
uniform vec3 light = vec3(0.1, 0.2, 0.2);
uniform float time = 0.0;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying float near;
varying float own;
void vertex() {
	own = INSTANCE_CUSTOM.z;
	vec2 seat = INSTANCE_CUSTOM.xy*44.0, p = seat + 44.0*floor((eye.xz - seat)/44.0 + 0.5);
	vec3 top = vec3(p.x, -0.1, p.y), to = eye - top; vec3 side = normalize(cross(down, to - down*dot(to, down)));
	float len = 20.0;
	VERTEX = top + down*(0.5 - VERTEX.y)*len + side*VERTEX.x*mix(0.7, 2.6, own)*(1.0 + 0.5*(0.5 - VERTEX.y));
	near = smoothstep(2.0, 7.0, length(to - down*dot(to, down)))*smoothstep(22.0, 13.0, distance(p, eye.xz));
	MODELVIEW_MATRIX = VIEW_MATRIX;
}
void fragment() {
	float edge = smoothstep(0.0, 0.5, UV.x)*smoothstep(1.0, 0.5, UV.x), fall = (1.0 - UV.y)*(1.0 - UV.y)*smoothstep(0.0, 0.22, UV.y);
	float play = texture(noise, vec2(own*7.0 + UV.x*0.05, time*0.018 + own)).r;
	ALBEDO = light*edge*edge*fall*near*smoothstep(0.42, 0.66, play);
}
"""

var land: Node               # new_world_land.gd
var step := -1
var field := PackedByteArray()
var water: ImageTexture      # iron, plankton, rot, and how much stands there
var taste: Image
var kelp: ShaderMaterial
var reef: ShaderMaterial
var fish: ShaderMaterial
var specks: ShaderMaterial
var rays: ShaderMaterial
var adrift: Array[MultiMeshInstance3D] = []
var schools: Array[MultiMeshInstance3D] = []
var school_at: Array[Vector2i] = []
var groups := {}
var due: Array[Vector2i] = []
var time := 0.0

## The water of the living world, tinted by what lives in this one.
static func water_code() -> String:
	var code := Living.WATER.replace("uniform bool brook = false;", "uniform bool brook = false;\nuniform sampler2D brine : repeat_disable, filter_linear, hint_default_black;\nuniform vec3 murk = vec3(0.0);\nuniform float murk_d = 0.03;")
	# From below, the far surface goes over into the water round it.
	var last := "night*0.35*smoothstep(0.62, 0.84, specks*lace*1.6);"
	code = code.replace(last, last + "\n\t\tEMISSION = mix(murk, EMISSION*mix(vec3(1.0), vec3(0.75, 1.1, 0.55), smoothstep(0.05, 0.6, texture(brine, at.xz/940.0 + 0.5).g)), exp(-length(at - CAMERA_POSITION_WORLD)*murk_d));")
	return code.replace("vec3 col = mix(shallow, abyss, 1.0 - exp(-d*0.30));", """vec3 life = max(abs(at.x), abs(at.z)) < 470.0 ? texture(brine, at.xz/940.0 + 0.5).rgb : vec3(0.0);
	float green_ = smoothstep(0.03, 0.55, life.g + 0.10*(a.x + b.x)), brown = smoothstep(0.15, 0.60, life.b);
	vec3 col = mix(mix(mix(shallow, vec3(0.085, 0.250, 0.060), green_*0.85), vec3(0.16, 0.10, 0.035), brown), mix(mix(abyss, vec3(0.012, 0.075, 0.034), green_*0.9), vec3(0.055, 0.035, 0.014), brown), 1.0 - exp(-d*0.30));""")

func begin(under: Node) -> void:
	name = "Brine"
	land = under
	water = ImageTexture.create_from_image(Image.create_empty(WIDE, WIDE, false, Image.FORMAT_RGBA8))
	var code := Shader.new()
	code.code = water_code()
	land.water.shader = code
	land.water.set_shader_parameter("brine", water)
	kelp = Living.material(KELP)
	reef = Living.material(REEF)
	reef.set_shader_parameter("noise", land.noise)
	fish = Living.material(FISH)
	var hue := fposmod(float(land.world["hue"])*1.7 + 0.1, 1.0)
	for one in [["back", Color.from_hsv(hue, 0.70, 0.34)], ["mark", Color.from_hsv(fposmod(hue + 0.45, 1.0), 0.75, 0.95)]]:
		fish.set_shader_parameter(one[0], Vector3(one[1].r, one[1].g, one[1].b))
	refresh()

## Brings the picture to the water as it is now. True when something had changed.
func refresh() -> bool:
	var all: PackedByteArray = land.sim.get_sea_map()
	if all == field or all.size() != WIDE*WIDE*BYTES:
		return false
	var was := field
	field = all
	var bytes := PackedByteArray()
	bytes.resize(WIDE*WIDE*4)
	for k in range(WIDE*WIDE):
		var b := k*BYTES
		bytes[k*4] = all[b]
		bytes[k*4 + 1] = all[b + 1]
		bytes[k*4 + 2] = all[b + 5]
		bytes[k*4 + 3] = maxi(all[b + 2], all[b + 3])
		if (all[b + 2] > 0 or all[b + 3] > 0) if was.is_empty() else (all[b + 2] != was[b + 2] or all[b + 3] != was[b + 3]):
			var block := Vector2i((k % WIDE)/BLOCK, (k/WIDE)/BLOCK)
			if not block in due:
				due.append(block)
	taste = Image.create_from_data(WIDE, WIDE, false, Image.FORMAT_RGBA8, bytes)
	water.update(taste)
	school_at.clear()
	return true

func build_all() -> void:
	while not due.is_empty():
		_plants(due.pop_front())

func _plants(block: Vector2i) -> void:
	var all: PackedFloat32Array = land.sim.get_sea_plants(block.x*BLOCK - 23, block.y*BLOCK - 23, BLOCK)
	for node in groups.get(block, []):
		node.queue_free()
	var nodes := []
	for shape in range(3):        # kelp, branches, domes
		var mine := []
		for i in range(0, all.size(), 6):
			if (0 if int(all[i]) == 0 else 1 + int(all[i + 5]*10.0) % 2) == shape:
				mine.append(i)
		if mine.is_empty():
			continue
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.mesh = _shape(shape)
		many.instance_count = mine.size()
		for n in range(mine.size()):
			var i: int = mine[n]
			var size := all[i + 4]
			var tall := minf(-all[i + 2]*0.88, 11.0*size) if shape == 0 else size*1.5
			var wide := 0.55 + 0.75*size if shape == 0 else size*1.5
			many.set_instance_transform(n, Transform3D(Basis(Vector3.UP, all[i + 5]).scaled_local(Vector3(wide, tall, wide)), Vector3(all[i + 1], all[i + 2] - 0.06, all[i + 3])))
			many.set_instance_custom_data(n, Color(fposmod(all[i + 5]*3.7, 1.0), tall, 0, 0))
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.material_override = kelp if shape == 0 else reef
		node.visible = false
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if land.preset == "high" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		nodes.append(node)
	groups[block] = nodes

static var _shapes := {}
static func _shape(k: int) -> ArrayMesh:
	if not _shapes.has(k):
		_shapes[k] = [_kelp, _branches, _domes, _swimmer][k].call()
	return _shapes[k]

static func _kelp() -> ArrayMesh:
	var b := Shapes.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for s in range(6):
		var a := rng.randf()*TAU
		var root := Vector3(cos(a), 0, sin(a))*rng.randf_range(0.1, 0.9)
		var tall := rng.randf_range(0.62, 1.0)
		var side := Vector3(cos(a + 1.1), 0, sin(a + 1.1))
		var first := b.at.size()
		for i in range(15):
			var t := i/14.0
			var wide := (0.030 + 0.085*sin(PI*minf(1.0, t*1.05)))*(1.0 if i % 2 == 0 else 0.72)
			var turn := side.rotated(Vector3.UP, t*2.4 + s)
			var p := root*(1.0 - 0.3*t) + Vector3.UP*t*tall + 0.07*Vector3(sin(t*7.0 + s), 0, cos(t*6.0 + s))
			for e: float in [-1.0, 1.0]:
				b.point(p + turn*wide*e, turn.cross(Vector3.UP), Vector2(0.5 + 0.5*e, t*tall))
		for i in range(14):
			b.quad(first + i*2, first + i*2 + 1, first + i*2 + 2, first + i*2 + 3)
		# Blades along the stem, each pointing up and out.
		for i in range(2, 13):
			var t := i/14.0
			var out := Vector3(cos(i*2.4 + s), 0.55, sin(i*2.4 + s)).normalized()
			var across := out.cross(Vector3.UP).normalized()
			var p := root*(1.0 - 0.3*t) + Vector3.UP*t*tall + 0.07*Vector3(sin(t*7.0 + s), 0, cos(t*6.0 + s))
			var from := b.at.size()
			for q in range(4):
				var l := q/3.0
				var w := 0.075*sin(PI*(0.12 + 0.86*l))
				var c := p + Vector3(out.x, out.y*0.075*(1.0 - l*0.6), out.z)*l*0.55
				b.point(c - across*w, Vector3.UP + out*0.4, Vector2(0, t*tall))
				b.point(c + across*w, Vector3.UP + out*0.4, Vector2(1, t*tall))
			for q in range(3):
				b.quad(from + q*2, from + q*2 + 1, from + q*2 + 2, from + q*2 + 3)
	return b.mesh()

static func _branches() -> ArrayMesh:
	var b := Shapes.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var ends := []
	for i in range(7):
		var a := TAU*i/7.0 + rng.randf()*0.5
		ends.append([Vector3(cos(a), 0, sin(a))*0.10, Vector3(cos(a)*rng.randf_range(0.3, 0.9), 1.0, sin(a)*rng.randf_range(0.3, 0.9)).normalized(), 0.34, 0.072, 0])
	while not ends.is_empty():
		var one: Array = ends.pop_front()
		var level: int = one[4]
		var to: Vector3 = one[0] + one[1]*one[2]
		var tip: float = one[3]*0.74
		var first := b.at.size()
		b.tube(PackedVector3Array([one[0], one[0].lerp(to, 0.5) + Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5)*0.04, to, to + one[1]*tip*0.7]), PackedFloat32Array([one[3], one[3]*0.86, tip, tip*0.25]), 6)
		for i in range(first, b.uv.size()):
			b.uv[i].y = (level + b.uv[i].y)/3.0
		if level < 2:
			for k in range(2 if rng.randf() < 0.6 else 3):
				var way: Vector3 = (one[1] + Vector3(rng.randf() - 0.5, rng.randf()*0.5, rng.randf() - 0.5)*1.5).normalized()
				ends.append([to, way, one[2]*0.76, tip, level + 1])
	return b.mesh()

static func _domes() -> ArrayMesh:
	var b := Shapes.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in range(6):
		var a := rng.randf()*TAU
		var r := rng.randf_range(0.20, 0.46)
		b.turned(9, 14, func(t): return Vector2(sin(t*PI*0.5 + PI*0.5)*r*(1.0 + 0.05*sin(t*22.0)), sin(t*PI*0.5)*r*0.85) if t < 1.0 else Vector2(0.0, r*0.85), Color.WHITE, Vector2.ZERO, Vector3(cos(a), 0, sin(a))*0.42*(0.0 if i == 0 else 1.0))
	# Plates, one above the other.
	for i in range(3):
		var r := 0.62 - 0.14*i
		var at := Vector3(0.35*cos(i*2.1), 0.30 + 0.19*i, 0.35*sin(i*2.1))
		b.turned(6, 16, func(t): return Vector2(r*sin(t*PI), 0.05*(t - 0.5) + 0.10*sin(t*PI)*r), Color.WHITE, Vector2.ZERO, at)
	return b.mesh()

static func _swimmer() -> ArrayMesh:
	var b := Shapes.new()
	var rows := 10
	var sides := 8
	for i in range(rows + 1):
		var t := float(i)/rows
		var fat := pow(sin(PI*clampf(0.04 + 0.90*pow(t, 0.75), 0.0, 1.0)), 0.85)
		for s in range(sides + 1):
			var a := TAU*s/sides
			b.point(Vector3(0.24 - 0.44*t, sin(a)*0.058*fat, cos(a)*0.026*fat), Vector3(0.0, sin(a)*0.5, cos(a)), Vector2(float(s)/sides, t))
	for i in range(rows):
		for s in range(sides):
			var p := i*(sides + 1) + s
			b.quad(p, p + 1, p + sides + 1, p + sides + 2)
	# Tail and back fin.
	for fin in [[Vector3(-0.19, 0, 0), Vector3(-0.30, 0.075, 0), Vector3(-0.255, 0, 0), Vector3(-0.30, -0.075, 0)], [Vector3(0.06, 0.050, 0), Vector3(-0.03, 0.098, 0), Vector3(-0.08, 0.040, 0), Vector3(-0.02, 0.045, 0)]]:
		var at := []
		for p in fin:
			at.append(b.point(p, Vector3.BACK))
		b.index.append_array(PackedInt32Array([at[0], at[1], at[2], at[0], at[2], at[3]]))
	return b.mesh()

## What floats about the eye, and the light from above. Made when the player first goes under.
func _adrift() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	specks = Living.material(SPECKS)
	rays = Living.material(RAYS)
	rays.set_shader_parameter("noise", land.noise)
	var one := QuadMesh.new()
	for kind in [[specks, {"low":900, "medium":2200, "high":4200}[land.preset]], [rays, {"low":14, "medium":30, "high":44}[land.preset]]]:
		var node: MultiMeshInstance3D = land._swarm(one, kind[0], kind[1], func(_i): return Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
		land.remove_child(node)
		add_child(node)
		adrift.append(node)
	for i in range(SCHOOLS):
		var node: MultiMeshInstance3D = land._swarm(_shape(3), fish, {"low":40, "medium":70, "high":110}[land.preset], func(n): return Color(float(n % 23)/23.0 + 0.02*rng.randf(), rng.randf(), rng.randf(), rng.randf()))
		land.remove_child(node)
		add_child(node)
		node.multimesh.custom_aabb = AABB(Vector3(-10, -4, -10), Vector3(20, 8, 20))
		node.visible = false
		schools.append(node)

## The nearest squares where they live, each with one school.
func _gather(eye: Vector3) -> void:
	var middle := Vector2i(int(floorf(eye.x/20.0 + 0.5)) + 23, int(floorf(eye.z/20.0 + 0.5)) + 23)
	if not school_at.is_empty() and school_at[0] == middle:
		return
	school_at = [middle]
	var all := []
	for j in range(maxi(0, middle.y - 4), mini(WIDE, middle.y + 5)):
		for i in range(maxi(0, middle.x - 4), mini(WIDE, middle.x + 5)):
			var b := (j*WIDE + i)*BYTES
			# In every second square, so that they do not stand in rows.
			if field[b + 4] > 12 and field[b + 6] > 15 and (i*7 + j*13) % 3 != 1:
				all.append([Vector2(i - middle.x, j - middle.y).length(), i, j, field[b + 6]/5.0, field[b + 4]/255.0])
	all.sort_custom(func(a, c): return a[0] < c[0])
	for n in range(SCHOOLS):
		var node: MultiMeshInstance3D = schools[n]
		node.visible = n < all.size()
		if node.visible:
			var one: Array = all[n]
			node.position = Vector3((one[1] - 23)*20.0, -clampf(float(one[3])*0.5, 1.9, 9.0), (one[2] - 23)*20.0)
			node.rotation.y = one[1]*1.3 + one[2]*2.1
			node.multimesh.visible_instance_count = int(node.multimesh.instance_count*clampf(0.25 + float(one[4]), 0.25, 1.0))

## How green and how rotten the water is at a place: bilinear, as the surface is drawn.
func water_at(at: Vector3) -> Color:
	var p := Vector2(at.x/20.0 + 23.0, at.z/20.0 + 23.0).clamp(Vector2.ZERO, Vector2(WIDE - 1.001, WIDE - 1.001))
	var i := int(p.x)
	var j := int(p.y)
	return taste.get_pixel(i, j).lerp(taste.get_pixel(i + 1, j), p.x - i).lerp(taste.get_pixel(i, j + 1).lerp(taste.get_pixel(i + 1, j + 1), p.x - i), p.y - j)

## up: the height of the sun. under: the eye is in the water.
func show_sea(eye: Vector3, under: bool, up: float, t: float) -> void:
	if int(t/60.0) != step or field.is_empty():
		step = int(t/60.0)
		refresh()
	for block in groups:
		for node in groups[block]:
			node.visible = under
	for node in adrift:
		node.visible = under
	if not under:
		for node in schools:
			node.visible = false
		school_at.clear()
		return
	var began := Time.get_ticks_usec()
	while not due.is_empty() and (Time.get_ticks_usec() - began)/1000.0 < BUILD_MS:
		_plants(due.pop_front())
	if adrift.is_empty():
		_adrift()
	_gather(eye)
	# Their own time: a school does not race when hours are let go by.
	time = fposmod(Time.get_ticks_msec()/1000.0, 3600.0)
	var here := water_at(eye)
	var green := smoothstep(0.03, 0.60, here.g)
	var brown := smoothstep(0.15, 0.60, here.b)
	var day := smoothstep(-0.12, 0.35, up)
	var night := 1.0 - smoothstep(-0.16, 0.03, up)
	var deep := clampf(-eye.y/16.0, 0.0, 1.0)
	var env: Environment = land.environment
	var blue: Color = Color(0.050, 0.30, 0.40).lerp(Color(0.012, 0.10, 0.20), deep)
	var full := Color(0.13, 0.37, 0.27).lerp(Color(0.045, 0.18, 0.135), deep)
	var murk := blue.lerp(full, green*0.85).lerp(Color(0.13, 0.085, 0.03), brown)
	env.fog_light_color = Color(0.004, 0.016, 0.024).lerp(murk, day)
	# An empty sea is as clear as glass.
	env.fog_density = lerpf(0.030, 0.085, green) + 0.10*brown
	env.fog_sun_scatter = 0.0
	var far := env.fog_light_color.srgb_to_linear()
	land.water.set_shader_parameter("murk", Vector3(far.r, far.g, far.b))
	land.water.set_shader_parameter("murk_d", env.fog_density)
	var light := Color(0.004, 0.012, 0.016).lerp(murk*1.6 + Color(0.10, 0.14, 0.13), day)
	for m in [kelp, reef, fish, specks, rays]:
		m.set_shader_parameter("time", time)
		m.set_shader_parameter("night", night)
	for m in [specks, rays]:
		m.set_shader_parameter("eye", eye)
	specks.set_shader_parameter("much", 0.10 + 0.75*green + 0.3*brown)
	specks.set_shader_parameter("light", Vector3(light.r, light.g, light.b))
	var ray := Color(0.30, 0.46, 0.46).lerp(Color(0.26, 0.44, 0.22), green)*(0.42*smoothstep(0.05, 0.5, up)*(1.0 - 0.7*brown)*(1.0 - 0.6*deep))
	rays.set_shader_parameter("light", Vector3(ray.r, ray.g, ray.b))
	# Light bends towards straight down where it goes into water.
	var sun: Vector3 = land.sun.global_basis.z
	rays.set_shader_parameter("down", Vector3(-sun.x*0.75, -sqrt(maxf(0.05, 1.0 - 0.5625*(sun.x*sun.x + sun.z*sun.z))), -sun.z*0.75).normalized())
