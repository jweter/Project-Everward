extends Node3D
## The rock on the probe's own orbit (docs/WHOLE_FLIGHT_MK1.md). Its ground is native's: the
## same function the hull touches says where every corner of this mesh lies. Boulders, dust
## and colour are only dress. Stands in flight axes: x ahead, y left, z up.
const FACE := 88               # squares along each side of the six
const STONES := 5400
const BIG_M := 0.6              # from here on a stone is worn round and shows its own ground
const BIG_FACE := 18
const MIDDLE_M := 0.25          # and from here on worn round, in fewer corners
const MIDDLE_FACE := 9
## Where a young hit broke through to clean ice, and how wide (two of rock_bowls in whole_flight.hpp).
const ICE: Array[Vector4] = [Vector4(0.2673, 0.5345, 0.8018, 0.47), Vector4(0.0, 0.96, -0.28, 0.24)]
const NOISE := """float hash(vec3 p) { p = fract(p*vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yzx + 33.33); return fract((p.x + p.y)*p.z); }
// Value noise with its slope.
vec4 noise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p);
	vec3 u = f*f*(3.0 - 2.0*f); vec3 du = 6.0*f*(1.0 - f);
	float a = hash(i), b = hash(i + vec3(1,0,0)), c = hash(i + vec3(0,1,0)), d = hash(i + vec3(1,1,0));
	float e = hash(i + vec3(0,0,1)), g = hash(i + vec3(1,0,1)), h = hash(i + vec3(0,1,1)), k = hash(i + vec3(1,1,1));
	float k1 = b - a, k2 = c - a, k3 = e - a, k4 = a - b - c + d, k5 = a - c - e + h, k6 = a - b - e + g, k7 = -a + b + c - d + e - g - h + k;
	return vec4(a + k1*u.x + k2*u.y + k3*u.z + k4*u.x*u.y + k5*u.y*u.z + k6*u.z*u.x + k7*u.x*u.y*u.z,
		du*vec3(k1 + k4*u.y + k6*u.z + k7*u.y*u.z, k2 + k5*u.z + k4*u.x + k7*u.z*u.x, k3 + k6*u.x + k5*u.y + k7*u.x*u.y));
}
"""
const GROUND := """
uniform vec4 ice[2];
uniform vec4 seams[4];          // by the dock: middle, and how wide; below zero for iron
uniform float seamed = 0.0;
uniform float size = 1.0;       // of the whole, against the rock beside the dock
uniform vec3 shape = vec3(1.0); // how it is stretched, axis by axis
uniform vec3 tint = vec3(1.0);
uniform float bare = 0.0;       // a core laid open: metal, not stone
varying vec3 at;
varying vec3 out_way;
// Bowls in the ground, cut out of a grid of balls. xyz: slope, w: freshness.
vec4 pits(vec3 p, float cell, float share) {
	vec3 g = floor(p/cell); vec4 sum = vec4(0.0);
	for (int z = 0; z <= 1; z++) for (int y = 0; y <= 1; y++) for (int x = 0; x <= 1; x++) {
		vec3 k = g + vec3(float(x), float(y), float(z)) - step(fract(p/cell), vec3(0.5));
		if (hash(k + 7.0) > share) continue;
		vec3 off = p - (k + 0.3 + 0.4*vec3(hash(k + 3.0), hash(k + 9.0), hash(k + 5.0)))*cell;
		float r = cell*mix(0.14, 0.42, hash(k + 11.0));
		float d = length(off)/r;
		if (d > 1.5) continue;
		float dh = d < 1.0 ? 1.5*d*smoothstep(1.08, 0.82, d) : -0.75*(1.5 - d);
		sum.xyz += off/max(length(off), 0.001)*dh*0.62;
		sum.w += smoothstep(1.0, 0.7, d)*hash(k + 13.0);
	}
	return sum;
}
void vertex() { at = VERTEX; out_way = NORMAL; }
void fragment() {
	float away = length(VERTEX)/size;
	float close = 1.0 - smoothstep(30.0, 110.0, away), near = 1.0 - smoothstep(90.0, 420.0, away);
	vec3 n = normalize(out_way);
	// Grain is not drawn out where the body is: q runs alike along every axis.
	vec3 q = at*shape/size;
	vec4 broad = noise(q*0.11 + 3.0), lump = noise(q*0.42 + 11.0), rough = noise(q*1.35), grit = noise(q*5.2 + 5.0), sand = noise(q*19.0);
	// Dust lies where the ground is flat to the pull of the rock, and stone shows where it is not.
	float flat_by = dot(n, normalize(at/vec3(33.0, 21.0, 17.0)/vec3(33.0, 21.0, 17.0)));
	float dust = smoothstep(0.80, 0.97, flat_by + 0.16*(lump.x - 0.5) + 0.10*(rough.x - 0.5));
	// No bowl is a clean circle: slumped sides, and knocks from later hits.
	vec3 bent = q + (vec3(lump.x, noise(q*0.42 + 47.0).x, noise(q*0.42 + 83.0).x) - 0.5)*2.6 + (rough.yzw)*0.16;
	vec4 big = pits(bent, 9.0, 0.42)*0.8, small = pits(bent + 31.0, 2.6, 0.45)*0.75, tiny = pits(bent + 57.0, 0.9, 0.4)*0.7;
	vec3 slope = lump.yzw*0.30 + rough.yzw*mix(0.46, 0.16, dust)*near + grit.yzw*mix(0.34, 0.14, dust)*near + sand.yzw*0.15*close;
	slope -= big.xyz + small.xyz*near + tiny.xyz*close;
	// A bigger body shows, close by, what a small one has no room for.
	float more = smoothstep(1.2, 2.0, size);
	vec3 m = at*shape;
	float by_it = more*(1.0 - smoothstep(25.0, 110.0, length(VERTEX)));
	vec4 gravel = noise(m*1.7 + 21.0), chips = noise(m.yzx*5.3 + m*2.1 + 13.0), dirt = noise(m.zxy*13.0 + m*5.0);
	vec4 knocks = by_it > 0.0 ? pits(m + gravel.yzw*0.10 + 71.0, 2.2, 0.35)*0.7 : vec4(0.0);
	slope += (gravel.yzw*0.30 + chips.wyz*0.22 + dirt.zwy*0.16 - knocks.xyz)*by_it;
	n = normalize(n/shape);
	slope -= n*dot(slope, n);
	n = normalize(n - slope);
	NORMAL = normalize((VIEW_MATRIX*MODEL_MATRIX*vec4(n/shape, 0.0)).xyz);
	float iron = smoothstep(0.50, 0.68, broad.x*0.6 + lump.x*0.4);
	vec3 stone = mix(vec3(0.082, 0.074, 0.068), vec3(0.170, 0.098, 0.058), iron);
	stone *= 0.70 + 0.60*mix(0.5, rough.x*0.6 + grit.x*0.4, near);
	vec3 powder = mix(vec3(0.155, 0.138, 0.122), vec3(0.205, 0.148, 0.106), iron)*(0.88 + 0.24*lump.x);
	vec3 c = mix(stone, powder, dust*0.85);
	c = mix(c, c*1.35, clamp(big.w*0.5, 0.0, 0.5));
	float shine = 0.0;
	for (int i = 0; i < 2; i++) {
		float d = acos(clamp(dot(normalize(at), ice[i].xyz), -1.0, 1.0))/ice[i].w;
		float vein = smoothstep(1.02, 0.55, d + 0.75*(lump.x - 0.5) + 0.42*(rough.x - 0.5))*(1.0 - 0.55*dust*smoothstep(0.35, 0.65, broad.x + 0.3*rough.x));
		// Dirty ice: bands of soot frozen into it, and clean only where it broke last.
		float soot = smoothstep(0.30, 0.72, 0.5*noise(q*vec3(0.5, 2.6, 0.7) + rough.yzw*0.5).x + 0.3*rough.x + 0.2*grit.x);
		c = mix(c, mix(vec3(0.075, 0.080, 0.084), vec3(0.215, 0.262, 0.295), soot)*(0.80 + 0.35*grit.x), vein*0.90);
		shine = max(shine, vein);
	}
	// The seams a digger is sent to: ice broken open and still clean, and iron no dust has covered.
	float vein_iron = 0.0;
	for (int i = 0; i < 4; i++) {
		if (seamed < 0.5) break;
		float wide = abs(seams[i].w);
		vec3 off = at - seams[i].xyz;
		if (dot(off, off) > wide*wide*4.0) continue;
		vec4 torn = noise(at*0.9 + float(i)*13.0);
		float lies = smoothstep(1.12, 0.80, length(off)/wide + 0.55*(torn.x - 0.5) + 0.30*(rough.x - 0.5) + 0.10*(grit.x - 0.5));
		if (seams[i].w > 0.0) {
			// Broken plates: hairlines that start and stop, and a few that gape.
			vec4 run = noise(at*vec3(1.7, 3.1, 2.2) + torn.yzw*0.9 + 5.0), fine = noise(at*vec3(5.1, 3.7, 6.3) + run.yzw*0.35 + 19.0);
			float split = smoothstep(0.045, 0.0, abs(run.x - 0.5))*smoothstep(0.42, 0.62, rough.x) + 0.6*smoothstep(0.05, 0.0, abs(fine.x - 0.5))*smoothstep(0.45, 0.65, lump.x + 0.3*(grit.x - 0.5));
			split = min(split, 1.0);
			vec3 clean = mix(vec3(0.36, 0.46, 0.52), vec3(0.62, 0.70, 0.74), smoothstep(0.35, 0.75, rough.x*0.6 + grit.x*0.4));
			clean *= 0.72 + 0.56*mix(0.5, sand.x, close);
			clean = mix(clean, vec3(0.10, 0.17, 0.22), split*0.70);
			clean = mix(clean, powder, 0.55*smoothstep(0.60, 0.80, torn.x + 0.25*(grit.x - 0.5)));
			c = mix(c, clean, lies);
			shine = max(shine, lies*0.9);
		} else {
			vein_iron = max(vein_iron, lies);
		}
	}
	c *= tint*mix(1.0, 0.80 + 0.40*(gravel.x*0.3 + chips.x*0.4 + dirt.x*0.3), by_it);
	// Old metal: long crystals across it, scoured bright on the ridges.
	float grain = noise(q*vec3(0.35, 3.4, 5.5) + rough.yzw*0.25).x;
	vec3 core = mix(vec3(0.060, 0.054, 0.052), vec3(0.235, 0.215, 0.200), smoothstep(0.35, 0.80, 0.55*grain + 0.45*rough.x));
	float plate = bare*(1.0 - 0.80*dust*smoothstep(0.40, 0.70, lump.x));
	// Reddened by a very long time in the open, bright where stones wore it.
	float worn = smoothstep(0.44, 0.74, 0.42*grain + 0.33*grit.x + 0.25*sand.x);
	vec3 raw = mix(mix(vec3(0.16, 0.052, 0.020), vec3(0.42, 0.170, 0.068), rough.x*0.5 + sand.x*0.5), vec3(0.40, 0.35, 0.31), worn);
	core = mix(core, raw, vein_iron);
	plate = max(plate, vein_iron*0.95);
	ALBEDO = mix(c, core, plate);
	METALLIC = mix(plate*0.85, 0.15 + 0.45*worn, vein_iron);   // all metal would be black: there is no sky to mirror
	ROUGHNESS = mix(mix(0.97, 0.50, shine), 0.36 + 0.26*rough.x, plate);
	SPECULAR = mix(mix(0.12, 0.38, shine), 0.5, plate);
}
"""
const STONE := """
varying vec3 at;
varying vec3 way;
varying vec3 seat;
varying vec3 up;                // away from the middle of the rock
varying float reach;            // how big it is
uniform float size = 1.0;
uniform vec3 tint = vec3(1.0);
void vertex() { at = (MODEL_MATRIX*vec4(VERTEX, 0.0)).xyz; way = normalize((MODEL_MATRIX*vec4(NORMAL, 0.0)).xyz); seat = NODE_POSITION_WORLD*0.0 + INSTANCE_CUSTOM.xyz;
	up = normalize((MODEL_MATRIX*vec4(COLOR.xyz*2.0 - 1.0, 0.0)).xyz); reach = length(MODEL_MATRIX[0].xyz); }
void fragment() {
	float close = 1.0 - smoothstep(20.0, 90.0, length(VERTEX)/size);
	vec3 p = at/min(size, 1.2) + seat*40.0;
	vec4 lump = noise(p*1.3), rough = noise(p*4.1 + 7.0), grit = noise(p*15.0 + 3.0);
	vec3 slope = lump.yzw*0.42 + rough.yzw*0.34 + grit.yzw*0.20*close;
	// Up to a big one there is room for cracks and crumbs.
	float big = smoothstep(0.22, 0.55, reach)*(1.0 - smoothstep(14.0, 60.0, length(VERTEX)));
	vec4 crumb = noise(p*38.0 + 9.0), split = noise(p*vec3(2.2, 7.5, 2.6) + rough.yzw*0.3 + 17.0);
	float crack = big*smoothstep(0.075, 0.0, abs(split.x - 0.5))*smoothstep(0.35, 0.6, rough.x);
	slope += (crumb.yzw*0.26 + noise(p*9.0 + 27.0).yzw*0.24 + split.yzw*crack*0.9)*big;
	vec3 n = normalize(way);
	slope -= n*dot(slope, n);
	n = normalize(n - slope);
	NORMAL = normalize((VIEW_MATRIX*vec4(n, 0.0)).xyz);
	vec3 c = mix(vec3(0.088, 0.080, 0.074), vec3(0.165, 0.100, 0.062), smoothstep(0.35, 0.75, seat.x + 0.5*(lump.x - 0.5)));
	c *= 0.62 + 0.76*(rough.x*0.6 + grit.x*0.4);
	c = mix(c, vec3(0.165, 0.145, 0.126), 0.55*smoothstep(0.55, 0.75, lump.x));
	c *= (1.0 - 0.55*crack)*mix(1.0, 0.72 + 0.56*crumb.x, big);
	// Dust stays on what lies flat, and banks up against the foot.
	float lies = smoothstep(0.62, 0.92, dot(n, up) + 0.30*(rough.x - 0.5));
	float foot = 1.0 - smoothstep(0.0, 0.34, dot(at, up)/reach - 0.25 + 0.30*(lump.x - 0.5) + 0.12*(rough.x - 0.5));
	vec3 powder = vec3(0.180, 0.143, 0.114)*(0.80 + 0.40*grit.x);
	ALBEDO = mix(c, powder, clamp(max(lies*0.75, foot*0.90), 0.0, 1.0))*tint;
	ROUGHNESS = 0.95;
	SPECULAR = 0.12;
}
"""

func _init() -> void:
	name = "SpaceRock"

func build(sim: Object) -> void:
	var ways := PackedVector3Array()
	for face in range(6):
		for j in range(FACE + 1):
			for i in range(FACE + 1):
				ways.append(_way(face, 2.0*i/FACE - 1.0, 2.0*j/FACE - 1.0))
	var radii: PackedFloat32Array = sim.get_rock_surface(ways)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	verts.resize(ways.size())
	normals.resize(ways.size())
	for i in range(ways.size()):
		verts[i] = ways[i]*radii[i]
	# Slopes straight from the function, so no seam shows where two sides meet.
	var probes := PackedVector3Array()
	for way in ways:
		var a := way.cross(Vector3.RIGHT if absf(way.x) < 0.7 else Vector3.UP).normalized()
		probes.append((way + a*0.012).normalized())
		probes.append((way + way.cross(a)*0.012).normalized())
	var beside: PackedFloat32Array = sim.get_rock_surface(probes)
	for i in range(ways.size()):
		var n := (probes[2*i]*beside[2*i] - verts[i]).cross(probes[2*i + 1]*beside[2*i + 1] - verts[i]).normalized()
		normals[i] = n if n.dot(ways[i]) > 0.0 else -n
	var index := PackedInt32Array()
	for face in range(6):
		for j in range(FACE):
			for i in range(FACE):
				var k := face*(FACE + 1)*(FACE + 1) + j*(FACE + 1) + i
				index.append_array([k, k + 1, k + FACE + 1, k + 1, k + FACE + 2, k + FACE + 1])
	if (verts[index[1]] - verts[index[0]]).cross(verts[index[2]] - verts[index[0]]).dot(verts[index[0]]) > 0.0:
		for t in range(0, index.size(), 3):   # Godot's front is clockwise
			var swap := index[t]
			index[t] = index[t + 1]
			index[t + 1] = swap
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = mesh
	ground.material_override = _shaded(GROUND)
	add_child(ground)
	var field: Dictionary = sim.get_dock_field() if sim.has_method("get_dock_field") else {}
	if not field.is_empty():
		var rich := PackedVector3Array(field["seams"].map(func(s): return s["way"]))
		var far: PackedFloat32Array = sim.get_rock_surface(rich)
		var where: Array[Vector4] = []
		for i in range(rich.size()):
			var at := rich[i]*far[i]
			where.append(Vector4(at.x, at.y, at.z, float(field["seams"][i]["wide_m"])*(1.0 if field["seams"][i]["ice"] else -1.0)))
		ground.material_override.set_shader_parameter("seams", where)
		ground.material_override.set_shader_parameter("seamed", 1.0)
	_stones(sim, field)

## Another body from the same ground: stretched, and dressed for what it is made of.
func like(shape: Vector3, tint: Vector3, ice: float, bare: float) -> Node3D:
	var out := Node3D.new()
	out.name = "OtherBody"
	var size := pow(shape.x*shape.y*shape.z, 1.0/3.0)
	for part in get_children():
		var copy: GeometryInstance3D = part.duplicate()
		var dress: ShaderMaterial = part.material_override.duplicate()
		dress.set_shader_parameter("size", size)
		dress.set_shader_parameter("tint", tint*(Vector3.ONE if bare < 0.5 else Vector3(0.9, 0.85, 0.8)))
		if part is MeshInstance3D:
			dress.set_shader_parameter("shape", shape)
			dress.set_shader_parameter("bare", bare)
			dress.set_shader_parameter("seamed", 0.0)
			dress.set_shader_parameter("ice", ICE.map(func(i): return Vector4(i.x, i.y, i.z, maxf(i.w*ice, 0.0001))))
		copy.material_override = dress
		copy.transform = Transform3D(Basis.from_scale(shape), Vector3.ZERO)
		out.add_child(copy)
	return out

static func _way(face: int, u: float, v: float) -> Vector3:
	# Tangent spacing keeps the squares alike from the middle of a side to its corners.
	var a := tan(u*PI*0.25)
	var b := tan(v*PI*0.25)
	return [Vector3(1, a, b), Vector3(-1, -a, b), Vector3(-a, 1, b), Vector3(a, -1, b), Vector3(b, a, -1)*Vector3(-1, 1, -1), Vector3(b, a, -1)][face].normalized()

func _shaded(code: String) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = "shader_type spatial;\n" + NOISE + code
	var material := ShaderMaterial.new()
	material.shader = shader
	if code == GROUND:
		material.set_shader_parameter("ice", ICE)
	return material

## Whether a stone would lie where a digger drives, and be more than it can crawl over.
static func _in_the_way(at: Vector3, size: float, field: Dictionary, foot: Vector3, seams: Array) -> bool:
	if field.is_empty() or size < 0.12:
		return false
	if size >= 0.34 and at.distance_to(foot) < float(field["cable_m"]) + 1.5:
		return true
	for s in seams:
		if at.distance_to(s[0]) < s[1]:
			return true
	return false

## Rubble half sunk in the dust: a few as big as a house, most like a fist would lift.
func _stones(sim: Object, field: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x20C
	var ways := PackedVector3Array()
	for i in range(STONES):
		ways.append(Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized())
	var radii: PackedFloat32Array = sim.get_rock_surface(ways)
	var kinds := 6
	# Round the foot of the dock native says where the boulders are.
	var placed: Array = field.get("boulders", [])
	var marks := PackedVector3Array([field.get("foot", Vector3.UP)])
	for s in field.get("seams", []):
		marks.append(s["way"])
	for b in placed:
		marks.append(b["way"])
	var far: PackedFloat32Array = sim.get_rock_surface(marks)
	var seams: Array = range(field.get("seams", []).size()).map(func(k): return [marks[k + 1]*far[k + 1], float(field["seams"][k]["wide_m"])])
	var dress := _shaded(STONE)
	for kind in range(kinds):
		var cuts := blows(rng)
		var small: Array = []
		var middle: Array = []
		var big: Array = []
		for i in range(STONES/kinds):
			var k := kind*(STONES/kinds) + i
			var size := minf(0.075/pow(rng.randf_range(0.004, 1.0), 0.62), 1.7)
			var custom := Color(rng.randf(), rng.randf(), rng.randf())
			var turn := Basis(Quaternion(Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized(), rng.randf()*TAU))
			var shape := Vector3(rng.randf_range(0.75, 1.25), rng.randf_range(0.65, 1.0), rng.randf_range(0.75, 1.25))*size
			var stands := Transform3D(turn*Basis.from_scale(shape), ways[k]*(radii[k] - 0.25*size))
			if _in_the_way(ways[k]*radii[k], size, field, marks[0]*far[0], seams):
				continue
			(big if size >= BIG_M else middle if size >= MIDDLE_M else small).append([stands, custom, (stands.basis.inverse()*ways[k]).normalized()])
		for i in range(kind, placed.size(), kinds):
			var at := 1 + seams.size() + i
			var size := float(placed[i]["size_m"])
			var up := marks[at]
			var spun := Basis(Quaternion(Vector3(sin(i*7.1), cos(i*3.7), sin(i*5.3 + 1.0)).normalized(), i*2.399))
			var stands := Transform3D(spun*Basis.from_scale(Vector3(1.0, 0.82, 0.93)*size), up*(far[at] - 0.25*size))
			big.append([stands, Color(fmod(i*0.618, 1.0), fmod(i*0.414, 1.0), fmod(i*0.732, 1.0)), (stands.basis.inverse()*up).normalized()])
		_scatter("Stones%d" % kind, stone(cuts), small, dress)
		_scatter("Boulders%d" % kind, boulder(cuts, kind, BIG_FACE), big, dress)
		_scatter("Blocks%d" % kind, boulder(cuts, kind, MIDDLE_FACE), middle, dress)

func _scatter(called: String, mesh: Mesh, which: Array, dress: Material) -> void:
	var field := MultiMesh.new()
	field.transform_format = MultiMesh.TRANSFORM_3D
	field.use_custom_data = true
	field.use_colors = true       # which way is up, in its own axes
	field.mesh = mesh
	field.instance_count = which.size()
	for i in range(which.size()):
		var up: Vector3 = which[i][2]
		field.set_instance_transform(i, which[i][0])
		field.set_instance_custom_data(i, which[i][1])
		field.set_instance_color(i, Color(up.x*0.5 + 0.5, up.y*0.5 + 0.5, up.z*0.5 + 0.5))
	var node := MultiMeshInstance3D.new()
	node.name = called
	node.multimesh = field
	node.material_override = dress
	add_child(node)

## Some forty flat cuts.
static func blows(rng: RandomNumberGenerator) -> Array[Plane]:
	var cuts: Array[Plane] = []
	for i in range(34):
		cuts.append(Plane(Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized(), rng.randf_range(0.70, 0.97)))
	for way in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
		cuts.append(Plane(way, 1.0))
		cuts.append(Plane(-way, 1.0))
	return cuts

## The same block after a very long time: its edges worn off, and bites out of it.
static func boulder(cuts: Array[Plane], kind: int, sides: int) -> ArrayMesh:
	var lumps := FastNoiseLite.new()
	lumps.seed = 90 + kind
	lumps.frequency = 1.1
	lumps.fractal_octaves = 4
	var far := func(way: Vector3) -> float:
		# A soft smallest of the distances to all cuts.
		var sum := 0.0
		for cut in cuts:
			var toward := way.dot(cut.normal)
			if toward > 0.05:
				sum += pow(toward/cut.d, 26.0)
		var out := pow(sum, -1.0/26.0)
		var at := way*out
		return out*(1.0 + 0.10*lumps.get_noise_3dv(at) - 0.16*smoothstep(0.12, 0.34, lumps.get_noise_3dv(at*0.8 + Vector3.ONE*9.0)))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face in range(6):
		for j in range(sides + 1):
			for i in range(sides + 1):
				var way := _way(face, 2.0*i/sides - 1.0, 2.0*j/sides - 1.0)
				var a := way.cross(Vector3.RIGHT if absf(way.x) < 0.7 else Vector3.UP).normalized()
				var here: Vector3 = way*far.call(way)
				var one := (way + a*0.04).normalized()
				var two := (way + way.cross(a)*0.04).normalized()
				var n: Vector3 = (one*far.call(one) - here).cross(two*far.call(two) - here).normalized()
				tool.set_normal(n if n.dot(way) > 0.0 else -n)
				tool.add_vertex(here)
	for face in range(6):
		for j in range(sides):
			for i in range(sides):
				var k := face*(sides + 1)*(sides + 1) + j*(sides + 1) + i
				for t in ([k, k + 1, k + sides + 1, k + 1, k + sides + 2, k + sides + 1] if outward(face) else [k + 1, k, k + sides + 1, k + sides + 2, k + 1, k + sides + 1]):
					tool.add_index(t)
	return tool.commit()

## Whether the squares of a side already run the way Godot's fronts do, clockwise.
static func outward(face: int) -> bool:
	var a := _way(face, 0.0, 0.0)
	return (_way(face, 0.1, 0.0) - a).cross(_way(face, 0.0, 0.1) - a).dot(a) < 0.0

## A broken block: each face of what the cuts leave is whole, so that no edge is ragged.
static func stone(cuts: Array[Plane]) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for cut in cuts:
		var a := cut.normal.cross(Vector3.UP if absf(cut.normal.y) < 0.9 else Vector3.RIGHT).normalized()*4.0
		var b := cut.normal.cross(a)
		var middle := cut.normal*cut.d
		var face := PackedVector3Array([middle + a + b, middle + a - b, middle - a - b, middle - a + b])
		for other in cuts:
			if other != cut and not face.is_empty():
				face = Geometry3D.clip_polygon(face, other)
		for i in range(1, face.size() - 1):
			var tri := [face[0], face[i], face[i + 1]]
			if (tri[1] - tri[0]).cross(tri[2] - tri[0]).dot(cut.normal) > 0.0:   # Godot's front is clockwise
				tri = [tri[1], tri[0], tri[2]]
			for p in tri:
				tool.set_normal(cut.normal)
				tool.add_vertex(p)
	return tool.commit()
