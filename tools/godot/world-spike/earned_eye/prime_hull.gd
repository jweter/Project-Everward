extends Node3D
## The wreck as what it is: the forward end of the Generation-1 probe (canon
## sheets 02, 04 and 07). A round body of blasted plates and dark tile between
## bolted collars, bronze conduit along its length, one flank torn open.
## Presentation only. The native hull is unchanged: everything here stays inside
## its outline, apart from the skids, which end where its underside does.
const RockMaterial := preload("res://earned_eye/rock_material.gd")
const HullDust := preload("res://earned_eye/hull_dust.gd")
const AXIS_X := 0.03          # the barrel's centre, a little starboard of the eye's
const R := 0.755              # outside of the plates
const DRUM := 0.655           # the pressure drum under them
const FRONT := -0.985
const STERN := 0.985
const UNDERSIDE := -0.77

const METAL := """
shader_type spatial;
render_mode cull_back;
uniform vec4 base : source_color = vec4(0.2,0.2,0.21,1.0);
uniform vec4 bare : source_color = vec4(0.62,0.59,0.55,1.0);
uniform float metal = 0.8;
uniform float rough = 0.45;
uniform float wear = 0.8;
uniform float brushed = 0.0;
uniform float cells = 0.0;
uniform sampler2D grain_map : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 p;
varying vec3 n;
void vertex() { p=VERTEX; n=NORMAL; }
float tri(vec3 q, vec3 w) { return texture(grain_map,q.zy).a*w.x+texture(grain_map,q.xz).a*w.y+texture(grain_map,q.xy).a*w.z; }
void fragment() {
	vec3 w=abs(normalize(n)); w=pow(w,vec3(6.0)); w/=w.x+w.y+w.z;
	float broad=tri(p*0.8,w); float mid=tri(p*3.7,w); float fine=tri(p*17.0,w);
	// COLOR.r: a cut edge. COLOR.g: tone of this one plate. COLOR.b: depth in a gap.
	float worn=COLOR.r*wear*smoothstep(0.36,0.62,mid*0.6+fine*0.4+0.10);
	// Handling marks away from the edges, sparse.
	worn=max(worn,wear*0.55*smoothstep(0.70,0.80,mid*0.55+fine*0.45));
	float streak=texture(grain_map,vec2(p.z*1.1,atan(p.y,p.x)*2.6)).a;
	vec3 tone=base.rgb*mix(0.74,1.22,COLOR.g)*mix(0.84,1.14,broad)*mix(1.0,mix(0.88,1.1,streak),0.6);
	float shade=1.0-0.8*COLOR.b;
	ALBEDO=mix(tone,bare.rgb,worn)*shade;
	METALLIC=mix(metal,0.92,worn);
	ROUGHNESS=clamp(mix(rough*mix(0.72,1.30,mid*0.7+broad*0.3),0.33,worn*0.8)+brushed*(fine-0.5)*0.3,0.12,1.0);
	AO=shade; AO_LIGHT_AFFECT=0.6;
	// Blasted or milled grain, too small to model.
	float px=length(fwidth(p));
	float keep=1.0-smoothstep(0.0012,0.006,px);
	// Far off, or in a coarse eye, a small bright edge would sparkle: spread it.
	ROUGHNESS=mix(ROUGHNESS,max(ROUGHNESS,0.72),smoothstep(0.004,0.022,px));
	vec3 bump=vec3(dFdx(fine),dFdy(fine),0.0)*keep*mix(0.16,0.22,brushed);
	NORMAL=normalize(NORMAL-bump);
}
"""
static var _shader: Shader

class Kit:
	## One mesh being built. Colours carry wear, tone and gap depth to the shader.
	var st := SurfaceTool.new()
	## Where the next pieces go: everything passes through quad, so this moves them all.
	var frame := Transform3D.IDENTITY
	var stride := 0.03        # length of one piece of a bent pipe
	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, tint: Color, group: int = -1) -> void:
		if ((b - a).cross(c - a) + (c - a).cross(d - a)).dot(out) > 0.0:  # both halves: one may be a sliver
			var t := b
			b = d
			d = t
		st.set_smooth_group(group)
		st.set_color(tint)
		for v in [a, b, c, a, c, d]:
			st.add_vertex(frame*v)
	func box(at: Vector3, size: Vector3, turn := Basis.IDENTITY, tone := 0.5, bevel := 0.006) -> void:
		var h := size*0.5
		var b := minf(bevel, minf(h.x, minf(h.y, h.z))*0.6)
		var flat := Color(0.0, tone, 0.0)
		var edge := Color(1.0, tone, 0.0)
		for k in range(3):
			var u := (k + 1) % 3
			var v := (k + 2) % 3
			for s in [-1.0, 1.0]:
				var q: Array[Vector3] = []
				for c in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
					var p := Vector3()
					p[k] = s*h[k]
					p[u] = c[0]*(h[u] - b)
					p[v] = c[1]*(h[v] - b)
					q.append(at + turn*p)
				var out := Vector3()
				out[k] = s
				quad(q[0], q[1], q[2], q[3], turn*out, flat)
				# The cut along the edge this face shares with the next axis.
				for t in [-1.0, 1.0]:
					var e: Array[Vector3] = []
					for c in [[0, -1], [0, 1], [1, 1], [1, -1]]:
						var p := Vector3()
						p[k] = s*(h[k] - (b if c[0] == 1 else 0.0))
						p[u] = t*(h[u] - (0.0 if c[0] == 1 else b))
						p[v] = c[1]*(h[v] - b)
						e.append(at + turn*p)
					out = Vector3()
					out[k] = s
					out[u] = t
					quad(e[0], e[1], e[2], e[3], turn*out, edge)
	## A curved plate standing on the drum, with its four edges cut.
	func plate(r0: float, r1: float, a0: float, a1: float, z0: float, z1: float, tone := 0.5, cut := 0.009) -> void:
		var steps := maxi(2, ceili((a1 - a0)/deg_to_rad(4.5)))
		var da := cut/r1
		var flat := Color(0.0, tone, 0.0)
		var edge := Color(1.0, tone, 0.0)
		var side := Color(0.0, tone, 0.75)
		for i in range(steps):
			var p := lerpf(a0 + da, a1 - da, float(i)/steps)
			var q := lerpf(a0 + da, a1 - da, float(i + 1)/steps)
			var u := Vector3(cos(p), sin(p), 0)
			var v := Vector3(cos(q), sin(q), 0)
			var out := u + v
			quad(u*r1 + Vector3(0, 0, z0 + cut), v*r1 + Vector3(0, 0, z0 + cut), v*r1 + Vector3(0, 0, z1 - cut), u*r1 + Vector3(0, 0, z1 - cut), out, flat, 1)
			for s in [-1.0, 1.0]:
				var z := z0 if s < 0.0 else z1
				var lip := Vector3(0, 0, z - s*cut)
				var end := Vector3(0, 0, z)
				quad(u*r1 + lip, v*r1 + lip, v*(r1 - cut) + end, u*(r1 - cut) + end, out + Vector3(0, 0, s*2.0), edge, 2)
				quad(u*(r1 - cut) + end, v*(r1 - cut) + end, v*r0 + end, u*r0 + end, Vector3(0, 0, s), side)
		for s in [-1.0, 1.0]:
			var a := a0 if s < 0.0 else a1
			var u := Vector3(cos(a - s*da), sin(a - s*da), 0)
			var w := Vector3(cos(a), sin(a), 0)
			var out: Vector3 = Vector3(-sin(a), cos(a), 0)*s
			quad(u*r1 + Vector3(0, 0, z0 + cut), u*r1 + Vector3(0, 0, z1 - cut), w*(r1 - cut) + Vector3(0, 0, z1), w*(r1 - cut) + Vector3(0, 0, z0), out + w, edge)
			quad(w*(r1 - cut) + Vector3(0, 0, z0), w*(r1 - cut) + Vector3(0, 0, z1), w*r0 + Vector3(0, 0, z1), w*r0 + Vector3(0, 0, z0), out, side)
	## A turned part about the hull's length. profile: (radius, z, wear), front to back.
	func turned(profile: Array, tone := 0.5, around := 96, a0 := 0.0, a1 := TAU, depth := 0.0) -> void:
		for k in range(profile.size() - 1):
			var p: Vector3 = profile[k]
			var q: Vector3 = profile[k + 1]
			var slope := Vector2(q.y - p.y, p.x - q.x)
			var tint := Color(maxf(p.z, q.z) if Vector2(p.x, p.y).distance_to(Vector2(q.x, q.y)) < 0.016 else 0.0, tone, depth)
			for i in range(around):
				var u := Vector3(cos(lerpf(a0, a1, float(i)/around)), sin(lerpf(a0, a1, float(i)/around)), 0)
				var v := Vector3(cos(lerpf(a0, a1, float(i + 1)/around)), sin(lerpf(a0, a1, float(i + 1)/around)), 0)
				var out: Vector3 = (u + v)*0.5*slope.x + Vector3(0, 0, slope.y)
				quad(u*p.x + Vector3(0, 0, p.y), v*p.x + Vector3(0, 0, p.y), v*q.x + Vector3(0, 0, q.y), u*q.x + Vector3(0, 0, q.y), out, tint, k + 1)
	## A bolted flange: two lips with a groove between them.
	func collar(z: float, width: float, r: float, tone := 0.5) -> void:
		var h := width*0.5
		var c := 0.007
		turned([Vector3(DRUM, z - h, 0), Vector3(r - c, z - h, 1), Vector3(r, z - h + c, 1), Vector3(r, z - h*0.30 - c, 1), Vector3(r - c, z - h*0.30, 1), Vector3(r - 0.022, z - h*0.24, 0),
			Vector3(r - 0.022, z + h*0.24, 0), Vector3(r - c, z + h*0.30, 1), Vector3(r, z + h*0.30 + c, 1), Vector3(r, z + h - c, 1), Vector3(r - c, z + h, 1), Vector3(DRUM, z + h, 0)], tone)
	## A six-sided bolt head standing on a point, along out.
	func bolt(at: Vector3, out: Vector3, r := 0.011, tall := 0.008) -> void:
		var side := out.cross(Vector3.BACK if absf(out.z) < 0.9 else Vector3.RIGHT).normalized()
		var up := out.cross(side)
		var ring: Array[Vector3] = []
		for i in range(6):
			ring.append(at + (side*cos(TAU*i/6.0) + up*sin(TAU*i/6.0))*r)
		for i in range(6):
			var a := ring[i]
			var b := ring[(i + 1) % 6]
			quad(a, b, b + out*tall, a + out*tall, a + b - at*2.0, Color(0.5, 0.5, 0.2))
			quad(a + out*tall, b + out*tall, at + out*tall*1.15, at + out*tall*1.15, out, Color(0.8, 0.7, 0.0))
	## A pipe or cable along a soft curve through the points.
	func pipe(points: Array, radius: float, tone := 0.5, around := 10) -> void:
		var curve := Curve3D.new()
		curve.up_vector_enabled = false
		for i in range(points.size()):
			var ease: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)])*0.18
			curve.add_point(points[i], -ease, ease)
		var length := curve.get_baked_length()
		var steps := maxi(3, int(length/stride))
		var last: Array[Vector3] = []
		var from := Vector3()
		var side := Vector3()
		for s in range(steps + 1):
			var here := curve.sample_baked(length*s/steps, true)
			var along := (curve.sample_baked(minf(length*s/steps + 0.006, length), true) - curve.sample_baked(maxf(length*s/steps - 0.006, 0.0), true)).normalized()
			if s == 0:
				side = along.cross(Vector3.BACK if absf(along.z) < 0.9 else Vector3.RIGHT).normalized()
			side = (side - along*side.dot(along)).normalized()
			var up := along.cross(side)
			var ring: Array[Vector3] = []
			for k in range(around):
				ring.append(here + (side*cos(TAU*k/around) + up*sin(TAU*k/around))*radius)
			if s > 0:
				for k in range(around):
					var n := (k + 1) % around
					quad(last[k], last[n], ring[n], ring[k], (last[k] + ring[n])*0.5 - (here + from)*0.5, Color(0.0, tone, 0.0), 1)
			last = ring
			from = here
	## A short bevelled cylinder about a point, lying along the hull.
	func turned_at(at: Vector3, r: float, tall: float, around := 28) -> void:
		var h := tall*0.5
		var c := minf(0.006, h*0.5)
		var profile := [Vector2(0.0, -h), Vector2(r - c, -h), Vector2(r, -h + c), Vector2(r, h - c), Vector2(r - c, h), Vector2(0.0, h)]
		for k in range(5):
			var p: Vector2 = profile[k]
			var q: Vector2 = profile[k + 1]
			for i in range(around):
				var u := Vector3(cos(TAU*i/around), sin(TAU*i/around), 0)
				var v := Vector3(cos(TAU*(i + 1)/around), sin(TAU*(i + 1)/around), 0)
				quad(at + u*p.x + Vector3(0, 0, p.y), at + v*p.x + Vector3(0, 0, p.y), at + v*q.x + Vector3(0, 0, q.y), at + u*q.x + Vector3(0, 0, q.y),
					(u + v)*0.5*(q.y - p.y) + Vector3(0, 0, p.x - q.x), Color(1.0 if k in [1, 3] else 0.0, 0.5, 0.0), k + 1)
	func done() -> ArrayMesh:
		st.generate_normals()
		return st.commit()

static func metal(base: Color, metallic: float, rough: float, wear := 0.8, bare := Color(0.60, 0.575, 0.54), brushed := 0.0) -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = METAL
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("base", base)
	m.set_shader_parameter("bare", bare)
	m.set_shader_parameter("metal", metallic)
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("wear", wear)
	m.set_shader_parameter("brushed", brushed)
	m.set_shader_parameter("grain_map", RockMaterial.map("grain"))
	return m

# Sheet 07: machined alloy, blasted plate, dark tile, bronze, black hose.
static func alloy() -> ShaderMaterial: return metal(Color(0.235, 0.235, 0.24), 0.88, 0.40, 0.9, Color(0.62, 0.60, 0.57), 0.6)
static func blasted() -> ShaderMaterial: return metal(Color(0.300, 0.295, 0.285), 0.62, 0.62, 0.75)
static func tile() -> ShaderMaterial: return metal(Color(0.070, 0.070, 0.074), 0.12, 0.72, 0.55, Color(0.27, 0.26, 0.25))
static func bronze() -> ShaderMaterial: return metal(Color(0.46, 0.27, 0.13), 0.92, 0.36, 0.7, Color(0.80, 0.56, 0.32))
static func hose() -> ShaderMaterial: return metal(Color(0.040, 0.039, 0.040), 0.0, 0.62, 0.15, Color(0.2, 0.2, 0.2))
static func recess() -> ShaderMaterial: return metal(Color(0.085, 0.083, 0.082), 0.55, 0.62, 0.4, Color(0.34, 0.32, 0.30))

func _add(label: String, kit: Kit, mat: Material, dusty := true) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = kit.done()
	node.material_override = mat
	if dusty:
		node.material_overlay = HullDust.coat(Transform3D(Basis.IDENTITY, position), 0.65, 1.7, 0.50)
	add_child(node)
	return node

static func on(angle: float, r: float, z: float) -> Vector3:
	return Vector3(cos(angle)*r, sin(angle)*r, z)
# Axes of something lying on the barrel: x round it, y outward, z along it.
static func lie(angle: float) -> Basis:
	return Basis(Vector3(sin(angle), -cos(angle), 0), Vector3(cos(angle), sin(angle), 0), Vector3.BACK)

var fresh := false           # never fell: nothing is torn or missing (successor.gd)

func build() -> void:
	name = "PrimeHull"
	position.x = AXIS_X
	var rng := RandomNumberGenerator.new()
	rng.seed = 0xD5A9
	var frame := Kit.new()
	var plates := Kit.new()
	var tiles := Kit.new()
	var brass := Kit.new()
	var black := Kit.new()
	var inner := Kit.new()
	_drum(inner)
	_collars(frame, brass)
	_plates(plates, tiles, brass, rng)
	_runs(brass, black, frame, rng)
	_boxes(frame, plates, brass, rng)
	_ends(frame, inner, brass, black, rng)
	_skids(frame, brass)
	_wound(inner, frame, black, brass, rng)
	_add("HullFrame", frame, alloy())
	_add("HullPlates", plates, blasted())
	_add("HullTiles", tiles, tile())
	_add("HullBronze", brass, bronze())
	_add("HullHoses", black, hose())
	_add("HullInner", inner, recess(), false)
	# The battery is its own part: it stands outside the hull, where the first one did.
	var pack: Array[Kit] = [Kit.new(), Kit.new(), Kit.new(), Kit.new()]
	_battery(pack[0], pack[1], pack[2], pack[3])
	for i in range(4):
		_add(["BatteryFrame", "BatteryCase", "BatteryStraps", "BatteryHoses"][i], pack[i], [alloy(), tile(), bronze(), hose()][i])

## What shows in every gap: the drum, its hoops and its stringers.
func _drum(kit: Kit) -> void:
	kit.turned([Vector3(DRUM - 0.02, FRONT + 0.02, 0), Vector3(DRUM - 0.02, STERN - 0.02, 0)], 0.35, 72, 0.0, TAU, 0.35)
	for k in range(14):
		var z := lerpf(FRONT + 0.10, STERN - 0.10, k/13.0)
		kit.turned([Vector3(DRUM - 0.02, z - 0.012, 0), Vector3(DRUM + 0.012, z - 0.012, 1), Vector3(DRUM + 0.012, z + 0.012, 1), Vector3(DRUM - 0.02, z + 0.012, 0)], 0.7, 72, 0.0, TAU, 0.1)
	for i in range(24):
		var a := TAU*i/24.0
		kit.box(on(a, DRUM, 0.0), Vector3(0.022, 0.03, STERN - FRONT - 0.10), lie(a), 0.7, 0.003)

const COLLARS := [[-0.930, 0.090, 0.766], [-0.430, 0.062, 0.766], [-0.300, 0.062, 0.766], [0.410, 0.070, 0.768], [0.560, 0.055, 0.764], [0.940, 0.080, 0.766]]
func _collars(kit: Kit, brass: Kit) -> void:
	for c in COLLARS:
		kit.collar(c[0], c[1], c[2], 0.55)
		var count := 36
		for i in range(count):
			var a := TAU*(i + 0.5)/count
			brass.bolt(on(a, c[2] - 0.023, c[0]), on(a, 1.0, 0.0), 0.010, 0.012)
	# Clamp blocks that lock each pair of collars together.
	for i in range(12):
		var a := TAU*(i + 0.25)/12.0
		kit.box(on(a, 0.742, -0.365), Vector3(0.060, 0.036, 0.100), lie(a), 0.8, 0.006)
		brass.pipe([on(a + 0.16, 0.725, -0.43), on(a + 0.16, 0.725, -0.30)], 0.010, 0.5, 8)
		kit.box(on(a + 0.1, 0.735, 0.487), Vector3(0.090, 0.030, 0.110), lie(a + 0.1), 0.65, 0.006)

# Where the skin is gone: angle, z, half-widths. The low port shoulder took the first blow.
const WOUND := Vector4(3.62, -0.02, 0.50, 0.30)
static func torn(a: float, z: float) -> bool:
	return Vector2(angle_difference(WOUND.x, a)/WOUND.z, (z - WOUND.y)/WOUND.w).length() < 1.0

func _plates(plates: Kit, tiles: Kit, brass: Kit, rng: RandomNumberGenerator) -> void:
	var gap := 0.010
	# Forward: blasted plate, twelve round, split unevenly along their length.
	for i in range(12):
		var a := TAU*i/12.0
		var cut := rng.randf_range(-0.76, -0.60)
		for span in [[-0.880, cut], [cut + 0.014, -0.466]]:
			var tone := rng.randf_range(0.25, 0.95)
			plates.plate(DRUM, R - 0.004*(i % 2), a + gap, a + TAU/12.0 - gap, span[0], span[1], tone)
			_corner_bolts(brass, a + gap, a + TAU/12.0 - gap, span[0], span[1], R - 0.004*(i % 2))
			if rng.randf() < 0.45 and span[1] - span[0] > 0.15:
				# A raised cover or a recessed-looking service strip on it.
				var c := a + TAU/24.0
				plates.plate(R - 0.01, R + 0.009, c - 0.12, c + 0.12, span[0] + 0.045, span[1] - 0.045, clampf(tone + 0.25, 0, 1), 0.005)
	# Amidships: dark tile, smaller and in three staggered courses.
	for row in range(3):
		var z0 := -0.266 + 0.2145*row
		for i in range(18):
			var a := TAU*(i + 0.5*(row % 2))/18.0
			if not fresh and torn(a + TAU/36.0, z0 + 0.107):
				continue
			var lift := rng.randf_range(-0.004, 0.0)
			tiles.plate(DRUM, R - 0.006 + lift, a + 0.006, a + TAU/18.0 - 0.006, z0 + 0.004, z0 + 0.2105, rng.randf(), 0.006)
	# Aft: only some of the plates came down with her.
	for i in range(12):
		var a := TAU*(i + 0.5)/12.0
		if not fresh and i in [2, 6, 9, 10]:
			continue
		plates.plate(DRUM, R - 0.006, a + gap, a + TAU/12.0 - gap, 0.592, 0.896, rng.randf_range(0.2, 0.85))
		_corner_bolts(brass, a + gap, a + TAU/12.0 - gap, 0.592, 0.896, R - 0.006)

func _corner_bolts(kit: Kit, a0: float, a1: float, z0: float, z1: float, r: float) -> void:
	for a in [a0 + 0.035, a1 - 0.035]:
		for z in [z0 + 0.026, z1 - 0.026]:
			kit.bolt(on(a, r - 0.001, z), on(a, 1.0, 0.0), 0.0075, 0.005)

## Conduit along the barrel, in clips, and hoops of it round the joints.
func _runs(brass: Kit, black: Kit, frame: Kit, rng: RandomNumberGenerator) -> void:
	for bundle in [[0.42, 3], [0.95, 2], [2.22, 3], [2.66, 2], [-0.62, 3], [-0.95, 2], [-2.2, 2]]:
		var a: float = bundle[0]
		for k in range(bundle[1]):
			var b := a + 0.040*k
			var r := 0.783 - 0.004*(k % 2)
			var lean := rng.randf_range(-0.04, 0.04)
			var way := [on(b, 0.72, -0.885), on(b, r, -0.80), on(b, r, -0.10), on(b + lean, r, 0.06), on(b + lean, r, 0.48), on(b + lean, 0.72, 0.60)]
			(black if (k + int(a*10.0)) % 3 == 0 else brass).pipe(way, 0.0115, rng.randf_range(0.3, 0.8), 9)
		var mid: float = a + 0.020*(bundle[1] - 1)
		for z in [-0.72, -0.52, -0.21, 0.20, 0.34]:
			frame.box(on(mid, 0.786, z), Vector3(0.040*bundle[1] + 0.035, 0.036, 0.026), lie(mid), 0.7, 0.005)
	for z in [-0.385, -0.345, 0.468, 0.505]:
		var hoop: Array = []
		for i in range(25):
			hoop.append(on(TAU*i/24.0, 0.700 + 0.006*sin(i*2.1), z))
		(brass if z in [-0.385, 0.468] else black).pipe(hoop, 0.012, 0.5, 8)

## Junction boxes, a service hatch and small instruments.
func _boxes(frame: Kit, plates: Kit, brass: Kit, rng: RandomNumberGenerator) -> void:
	for b in [[0.62, -0.60, 0.17, 0.05, 0.22], [2.45, -0.66, 0.20, 0.06, 0.26], [1.98, 0.10, 0.13, 0.05, 0.30], [0.72, 0.12, 0.20, 0.055, 0.24], [-0.38, -0.66, 0.15, 0.05, 0.24], [-0.40, 0.14, 0.18, 0.055, 0.30], [2.92, -0.70, 0.12, 0.05, 0.16], [0.10, 0.74, 0.22, 0.05, 0.20], [2.55, 0.74, 0.18, 0.05, 0.22]]:
		var a: float = b[0]
		var turn := lie(a)
		var size := Vector3(b[2], b[3], b[4])
		var at := on(a, R + size.y*0.35, b[1])
		(frame if rng.randf() < 0.5 else plates).box(at, size, turn, rng.randf_range(0.4, 0.95), 0.009)
		frame.box(at + turn*Vector3(0, size.y*0.5 + 0.004, 0), Vector3(size.x*0.72, 0.010, size.z*0.62), turn, 0.35, 0.003)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				brass.bolt(at + turn*Vector3(sx*(size.x*0.5 - 0.014), size.y*0.5, sz*(size.z*0.5 - 0.014)), turn.y, 0.0075, 0.006)
		if size.x > 0.17:
			for k in range(5):
				frame.box(at + turn*Vector3(0, size.y*0.5 + 0.011, (k - 2)*size.z*0.11), Vector3(size.x*0.56, 0.008, 0.010), turn*Basis(Vector3.RIGHT, 0.5), 0.8, 0.002)
	# Handrails a crane or an arm would take her by.
	for a in [1.16, 1.98]:
		for z in [-0.70]:
			brass.pipe([on(a, 0.75, z - 0.13), on(a, 0.805, z - 0.12), on(a, 0.805, z + 0.12), on(a, 0.75, z + 0.13)], 0.011, 0.6, 8)

func _ends(frame: Kit, inner: Kit, brass: Kit, black: Kit, rng: RandomNumberGenerator) -> void:
	# Front face, behind the eye's bezel.
	frame.turned([Vector3(0.40, FRONT + 0.012, 0), Vector3(0.700, FRONT + 0.012, 0), Vector3(0.735, FRONT + 0.030, 1)].map(func(p): return p), 0.45)
	for i in range(24):
		var a := TAU*(i + 0.5)/24.0
		brass.bolt(on(a, 0.712, FRONT + 0.014), Vector3.FORWARD, 0.011, 0.010)
	# Stern bulkhead: rings and ribs. Mounted hardware bolts on over it.
	frame.turned([Vector3(0.735, STERN - 0.030, 0), Vector3(0.700, STERN - 0.004, 1), Vector3(0.600, STERN - 0.004, 0), Vector3(0.590, STERN - 0.016, 1), Vector3(0.0, STERN - 0.016, 0)], 0.45)
	for i in range(12):
		var a := TAU*(i + 0.5)/12.0
		inner.box(on(a, 0.40, STERN - 0.008), Vector3(0.030, 0.36, 0.030), lie(a), 0.8, 0.005)
	frame.turned([Vector3(0.235, STERN - 0.016, 0), Vector3(0.235, STERN + 0.012, 1), Vector3(0.210, STERN + 0.018, 1), Vector3(0.170, STERN + 0.018, 1), Vector3(0.160, STERN + 0.004, 0), Vector3(0.0, STERN + 0.004, 0)], 0.75, 48)
	for i in range(36):
		var a := TAU*(i + 0.5)/36.0
		brass.bolt(on(a, 0.650, STERN - 0.004), Vector3.BACK, 0.010, 0.009)
	# Where the next module was: sheared lugs and the ends of its lines.
	for i in range(8):
		var a := TAU*(i + 0.3)/8.0
		frame.box(on(a, 0.700, STERN + 0.012), Vector3(0.070, 0.045, rng.randf_range(0.030, 0.060)), lie(a)*Basis(Vector3.UP, rng.randf_range(-0.25, 0.25)), 0.7, 0.006)
	for k in range(7):
		var a := rng.randf_range(2.4, 3.9)
		var r := rng.randf_range(0.42, 0.58)
		var from := on(a, r, STERN - 0.02)
		var drop := rng.randf_range(0.10, 0.34)
		(black if k % 2 == 0 else brass).pipe([from, from + Vector3(0, 0.0, 0.045), from + Vector3(rng.randf_range(-0.04, 0.04), -drop*0.5, 0.075), from + Vector3(rng.randf_range(-0.06, 0.06), -drop, 0.05)], 0.0095, 0.5, 8)

## The battery she woke on, hung outboard of the port side in the old one's place.
func _battery(frame: Kit, tiles: Kit, brass: Kit, black: Kit) -> void:
	var c := Vector3(-0.985 - AXIS_X, -0.21, 0.32)
	var size := Vector3(0.36, 0.58, 0.58)
	tiles.box(c, size, Basis.IDENTITY, 0.6, 0.020)
	# Ribbed cooling faces outboard and fore, straps, terminals on top.
	for k in range(9):
		frame.box(c + Vector3(-size.x*0.5 - 0.008, 0, (k - 4)*0.056), Vector3(0.022, 0.44, 0.014), Basis.IDENTITY, 0.35, 0.003)
	for k in range(5):
		for s in [-1.0, 1.0]:
			frame.box(c + Vector3((k - 2)*0.056, 0, s*(size.z*0.5 + 0.006)), Vector3(0.014, 0.44, 0.018), Basis.IDENTITY, 0.35, 0.003)
	for y in [-0.255, 0.255]:
		frame.box(c + Vector3(0, y, 0), Vector3(size.x + 0.030, 0.046, size.z + 0.030), Basis.IDENTITY, 0.75, 0.008)
		for s in [-1.0, 0.0, 1.0]:
			brass.bolt(c + Vector3(-size.x*0.5 - 0.015, y, s*0.24), Vector3.LEFT, 0.012, 0.010)
			brass.bolt(c + Vector3(s*0.12, y, -size.z*0.5 - 0.015), Vector3.FORWARD, 0.012, 0.010)
	for z in [-0.16, 0.16]:
		brass.box(c + Vector3(0, size.y*0.5 + 0.004, z), Vector3(size.x + 0.040, 0.012, 0.050), Basis.IDENTITY, 0.5, 0.004)
		brass.box(c + Vector3(-size.x*0.5 - 0.022, 0, z), Vector3(0.010, size.y + 0.02, 0.050), Basis.IDENTITY, 0.5, 0.004)
		# Brackets to the barrel.
		for y in [-0.20, 0.14]:
			frame.box(c + Vector3(size.x*0.5 + 0.070, y, z), Vector3(0.18, 0.050, 0.050), Basis.IDENTITY, 0.8, 0.007)
	for k in range(3):
		var top := c + Vector3(-0.08 + 0.08*k, size.y*0.5 + 0.02, 0.02*k)
		brass.box(top, Vector3(0.044, 0.040, 0.044), Basis.IDENTITY, 0.8, 0.006)
		black.pipe([top + Vector3(0, 0.01, 0), top + Vector3(0.0, 0.10, 0.0), on(2.78 - 0.06*k, 0.79, 0.24 + 0.03*k), on(2.55 - 0.06*k, 0.785, 0.22 + 0.03*k), on(1.95 - 0.05*k, 0.785, 0.16 + 0.03*k), on(1.86, 0.72, 0.12 + 0.03*k)], 0.014, 0.5, 9)

## Two skids under the barrel. The drive's tracks bolt to these later.
func _skids(frame: Kit, brass: Kit) -> void:
	for x in [-0.50, 0.605]:
		var u: float = x - AXIS_X
		frame.box(Vector3(u, UNDERSIDE + 0.030, 0.0), Vector3(0.110, 0.060, 1.62), Basis.IDENTITY, 0.45, 0.010)
		for z in [-0.72, -0.30, 0.41, 0.80]:
			var hip := on(atan2(-0.46, signf(u)*0.55), 0.70, z)
			frame.pipe([Vector3(u, UNDERSIDE + 0.05, z), Vector3(u, UNDERSIDE + 0.05, z).lerp(hip, 0.5), hip], 0.030, 0.6, 10)
			frame.pipe([Vector3(u, UNDERSIDE + 0.05, z), Vector3(u*0.45, -0.70, z)], 0.022, 0.6, 9)
			frame.box(Vector3(u, UNDERSIDE + 0.068, z), Vector3(0.130, 0.040, 0.12), Basis.IDENTITY, 0.8, 0.008)
			for s in [-1.0, 1.0]:
				brass.bolt(Vector3(u + 0.046*s, UNDERSIDE + 0.088, z), Vector3.UP, 0.011, 0.010)

## The wound: bent ribs, lining in rags and loose looms, with peeled skin round it.
func _wound(inner: Kit, frame: Kit, black: Kit, brass: Kit, rng: RandomNumberGenerator) -> void:
	for k in range(9):
		var a := WOUND.x + rng.randf_range(-0.36, 0.36)
		var z := WOUND.y + rng.randf_range(-0.22, 0.22)
		frame.box(on(a, 0.672, z), Vector3(rng.randf_range(0.04, 0.13), 0.035, rng.randf_range(0.05, 0.14)), lie(a)*Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)), rng.randf(), 0.006)
	for k in range(7):
		var a0 := WOUND.x + rng.randf_range(-0.42, -0.1)
		var z := WOUND.y + rng.randf_range(-0.24, 0.24)
		var way: Array = []
		for i in range(5):
			way.append(on(a0 + 0.15*i, 0.690 + rng.randf_range(0.0, 0.055), z + rng.randf_range(-0.05, 0.05)))
		(black if k % 3 != 0 else brass).pipe(way, rng.randf_range(0.007, 0.012), 0.5, 7)
	# Skin curled outward where it let go.
	for i in range(22):
		var t := TAU*i/22.0
		var a := WOUND.x + cos(t)*WOUND.z*1.0
		var z := WOUND.y + sin(t)*WOUND.w*1.0
		var out := lie(a)
		var away := (out.x*-cos(t) + out.z*sin(t)).normalized()
		var side := out.y.cross(away)
		var reach := rng.randf_range(0.03, 0.09)
		var lift := rng.randf_range(0.010, 0.050)
		var half := rng.randf_range(0.03, 0.055)
		var root := on(a, 0.742, z)
		var p := [root - side*half, root + side*half, root + side*half*0.5 + away*reach + out.y*lift, root - side*half*0.6 + away*reach*0.8 + out.y*lift]
		frame.quad(p[0], p[1], p[2], p[3], out.y, Color(0.5, 0.75, 0.0))
		frame.quad(p[0] - out.y*0.004, p[1] - out.y*0.004, p[2] - out.y*0.004, p[3] - out.y*0.004, -out.y, Color(0.2, 0.4, 0.3))

# ---- the fan array ---------------------------------------------------------
# Sheets 01 to 04: a half disc of dark petals on bronze ribs, standing along
# the hull. Cast from the wreck's metal, it replaces the torn strip.
const HUB := Vector3(0.0, 1.12, 0.0)
const PETALS := 14
const PETAL_ARC := 0.2618        # 15 degrees each
const FAN_IN := 0.40
const FAN_OUT := 2.05
const PETAL := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain_map : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 p;
void vertex() { p=VERTEX; }
void fragment() {
	// Cells laid in rings from the hub, bronze traces between them.
	float r=length(p.yz); float a=atan(p.z,p.y);
	vec2 cell=vec2(r/0.036,a*r/0.036);
	vec2 px=fwidth(vec2(r,a*r))/0.036;
	vec2 to=abs(fract(cell)-0.5);
	vec2 line=smoothstep(0.5-0.035-px,vec2(0.5-0.035)+px*0.2,to);
	float trace=max(line.x,line.y)*(1.0-smoothstep(0.25,0.7,max(px.x,px.y)))+0.10*smoothstep(0.25,0.7,max(px.x,px.y));
	float tone=texture(grain_map,floor(cell)*0.137).a;
	float dust=texture(grain_map,p.yz*0.7).a*0.6+texture(grain_map,p.yz*3.1).a*0.4;
	vec3 glass=mix(vec3(0.022,0.013,0.013),vec3(0.050,0.027,0.022),tone);
	ALBEDO=mix(mix(glass,vec3(0.17,0.100,0.058),trace),vec3(0.24,0.17,0.12),0.30*smoothstep(0.45,0.8,dust));
	SPECULAR=0.22; METALLIC=mix(0.0,0.35,trace); ROUGHNESS=mix(0.46,0.62,trace)+0.35*smoothstep(0.45,0.8,dust);
	if (!FRONT_FACING) NORMAL=-NORMAL;
}
"""
var fan: Node3D
var petals: Array[Node3D] = []
var opening := -1.0        # 0..1 while it unfolds

func fit_fan(fitted: bool, animate := false) -> void:
	if fitted and fan == null:
		_build_fan()
	if fan == null or fan.visible == fitted and petals.size() > 0 and fan.get_meta("fitted", false) == fitted:
		return
	fan.visible = fitted
	fan.set_meta("fitted", fitted)
	var strip := get_parent().get_parent().find_child("SolarMesh", true, false) as Node3D
	if strip != null:
		strip.visible = not fitted
	open_fan(0.0 if animate else 1.0)
	opening = 0.0 if animate and fitted else -1.0
	set_process(opening >= 0.0)

func _ready() -> void:
	set_process(opening >= 0.0)

func _process(delta: float) -> void:
	opening = minf(opening + delta/9.0, 1.0)
	open_fan(opening)
	if opening >= 1.0:
		opening = -1.0
		set_process(false)

## 0 folded upright, 1 spread. Petals are drawn out one after another, as a hand fan opens.
func open_fan(amount: float) -> void:
	var ease := smoothstep(0.0, 1.0, amount)
	for i in range(petals.size()):
		petals[i].rotation.x = (i - (PETALS - 1)*0.5)*PETAL_ARC*ease

func _build_fan() -> void:
	fan = Node3D.new()
	fan.name = "FanArray"
	fan.position = HUB - position
	add_child(fan)
	var cells := ShaderMaterial.new()
	cells.shader = Shader.new()
	cells.shader.code = PETAL
	cells.set_shader_parameter("grain_map", RockMaterial.map("grain"))
	var sheet := Kit.new()
	var ribs := Kit.new()
	var half := PETAL_ARC*0.5
	var at := func(r: float, a: float, x: float) -> Vector3: return Vector3(x, cos(a)*r, sin(a)*r)
	const RINGS := [0.0, 0.17, 0.36, 0.58, 0.80, 1.0]
	for k in range(RINGS.size() - 1):
		var r0 := lerpf(FAN_IN, FAN_OUT, RINGS[k]) + 0.008
		var r1 := lerpf(FAN_IN, FAN_OUT, RINGS[k + 1]) - 0.008
		for s in range(3):
			var a0 := lerpf(-half + 0.008, half - 0.008, s/3.0)
			var a1 := lerpf(-half + 0.008, half - 0.008, (s + 1)/3.0)
			sheet.quad(at.call(r0, a0, 0.0), at.call(r0, a1, 0.0), at.call(r1, a1, 0.0), at.call(r1, a0, 0.0), Vector3.RIGHT, Color.BLACK, 1)
	# Side ribs, cross ribs and the bright outer rail.
	for s in [-1.0, 1.0]:
		var turn := Basis(Vector3.RIGHT, s*(half - 0.004))
		ribs.box(turn*Vector3(0, (FAN_IN + FAN_OUT)*0.5, 0), Vector3(0.026, FAN_OUT - FAN_IN, 0.014), turn, 0.6, 0.003)
	for k in range(RINGS.size()):
		var r := lerpf(FAN_IN, FAN_OUT, RINGS[k])
		var wide := 2.0*r*sin(half)
		ribs.box(Vector3(0, r*cos(half*0.6), 0), Vector3(0.024, 0.016, wide), Basis.IDENTITY, 0.8 if k == RINGS.size() - 1 else 0.45, 0.003)
		for s in [-1.0, 1.0]:
			var turn := Basis(Vector3.RIGHT, s*(half - 0.004))
			ribs.box(turn*Vector3(0, r, 0), Vector3(0.034, 0.034, 0.026), turn, 0.9, 0.004)
	ribs.box(Vector3(0, FAN_IN*0.62, 0), Vector3(0.022, FAN_IN*0.76, 0.050), Basis.IDENTITY, 0.6, 0.005)
	var sheet_mesh := sheet.done()
	var rib_mesh := ribs.done()
	var brass := metal(Color(0.34, 0.235, 0.15), 0.9, 0.40, 0.7, Color(0.72, 0.54, 0.35))
	for i in range(PETALS):
		var petal := Node3D.new()
		petal.position.x = 0.007 if i % 2 == 0 else -0.007
		fan.add_child(petal)
		petals.append(petal)
		for pair in [[sheet_mesh, cells], [rib_mesh, brass]]:
			var node := MeshInstance3D.new()
			node.mesh = pair[0]
			node.material_override = pair[1]
			petal.add_child(node)
	# Hub: a bolted drum lying across the hull, on a yoke over the old bearing.
	var hub := Kit.new()
	var bolts := Kit.new()
	hub.turned([Vector3(0.0, -0.075, 0), Vector3(0.085, -0.075, 0), Vector3(0.095, -0.066, 1), Vector3(0.095, -0.050, 0), Vector3(0.155, -0.046, 0), Vector3(0.163, -0.038, 1), Vector3(0.163, 0.038, 0), Vector3(0.155, 0.046, 1), Vector3(0.095, 0.050, 0), Vector3(0.095, 0.066, 0), Vector3(0.085, 0.075, 1), Vector3(0.0, 0.075, 0)], 0.6, 48)
	for i in range(12):
		for s in [-1.0, 1.0]:
			bolts.bolt(on(TAU*i/12.0, 0.126, s*0.047), Vector3(0, 0, s), 0.010, 0.008)
	var across := Basis(Vector3.UP, PI*0.5)
	for pair in [[hub, alloy()], [bolts, bronze()]]:
		var node := MeshInstance3D.new()
		node.mesh = (pair[0] as Kit).done()
		node.material_override = pair[1]
		node.basis = across
		fan.add_child(node)
	var yoke := Kit.new()
	for s in [-1.0, 1.0]:
		yoke.box(Vector3(s*0.105, -0.06, 0), Vector3(0.030, 0.26, 0.15), Basis.IDENTITY, 0.6, 0.008)
		yoke.box(Vector3(s*0.115, -0.19, 0), Vector3(0.090, 0.040, 0.20), Basis.IDENTITY, 0.8, 0.008)
	var node := MeshInstance3D.new()
	node.mesh = yoke.done()
	node.material_override = alloy()
	fan.add_child(node)

# ---- the eye ---------------------------------------------------------------
# Sheet 06: a deep barrel, violet and green coatings, small instruments beside
# it. Stage 1 is the cast lens, 2 the scan mirror, 3 the fine stage. Filters
# show in their own wheel housing. Nothing reaches the first eye at z -1.377.
const GLASS := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, shadows_disabled, cull_back;
uniform float coat = 1.0;
uniform float size = 0.47;
varying vec3 at;
void vertex() { at=VERTEX; }
void fragment() {
	float f=1.0-clamp(dot(normalize(NORMAL),normalize(VIEW)),0.0,1.0);
	float r=length(at.xy)/size*0.47;
	// A multilayer coating throws back violet head on and green at a slant.
	vec3 violet=vec3(0.36,0.10,0.75); vec3 green=vec3(0.05,0.48,0.27); vec3 amber=vec3(0.62,0.30,0.10);
	vec3 film=mix(violet,mix(violet,green,0.75),smoothstep(0.26,0.62,f)*smoothstep(0.46,0.30,r)); film=mix(film,amber,smoothstep(0.62,0.95,f)*0.6);
	// Ghosts of the elements behind, slid by the view: thin crescents and one small disc.
	vec2 v=normalize(VIEW).xy;
	vec2 g=at.xy/size;
	float disc=smoothstep(0.20,0.05,length(g+v*0.75));
	float outer=length(g-v*0.22); float inside=length(g+v*0.30);
	float crescent=smoothstep(0.74,0.90,outer)*smoothstep(1.02,0.92,outer)*smoothstep(-0.2,0.9,dot(normalize(g+vec2(1e-4)),normalize(vec2(-0.5,0.85))));
	float thin=smoothstep(0.045,0.0,abs(inside-0.52))*smoothstep(-0.5,0.8,dot(normalize(g+vec2(1e-4)),normalize(vec2(0.6,-0.7))));
	float sheen=0.16*smoothstep(0.1,1.0,length(g))+0.55*crescent+0.35*thin+0.45*disc;
	ALBEDO=film*0.20;
	EMISSION=film*sheen*0.10*coat;
	METALLIC=0.0; SPECULAR=0.7; ROUGHNESS=0.04;
	ALPHA=clamp(0.10+0.62*sheen+0.5*pow(f,2.0),0.0,0.92)*coat;
}
"""
var eye_stage := -1
var eye_filters := []       # the colours fitted, by name
var eye_parts: Array[Node3D] = []

static func _dome(r: float, rise: float) -> ArrayMesh:
	var kit := Kit.new()
	var profile: Array = []
	for i in range(13):
		var t := i/12.0
		profile.append(Vector3(r*(1.0 - t), -rise*(1.0 - pow(1.0 - t, 2.0)), 0))
	kit.st.set_smooth_group(1)
	for k in range(12):
		for i in range(64):
			var u := Vector3(cos(TAU*i/64.0), sin(TAU*i/64.0), 0)
			var v := Vector3(cos(TAU*(i + 1)/64.0), sin(TAU*(i + 1)/64.0), 0)
			var p: Vector3 = profile[k]
			var q: Vector3 = profile[k + 1]
			kit.quad(u*p.x + Vector3(0, 0, p.y), v*p.x + Vector3(0, 0, p.y), v*q.x + Vector3(0, 0, q.y), u*q.x + Vector3(0, 0, q.y), Vector3.FORWARD, Color.WHITE, 1)
	return kit.done()

static func glass(size: float, coat := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = GLASS
	m.set_shader_parameter("coat", coat)
	m.set_shader_parameter("size", size)
	return m

func fit_eye(stage: int, filters := []) -> void:
	if stage == eye_stage and filters == eye_filters:
		return
	eye_stage = stage
	eye_filters = filters.duplicate()
	for part in eye_parts:
		part.queue_free()
	eye_parts.clear()
	# Each stage is a piece of its own, so that a new one can be shown for itself.
	for own in range(1, stage + 1):
		_eye_stage(own)
	if not filters.is_empty():
		_filter_wheel(filters)

## The pane of one colour in the filter wheel.
func pane_of(band: String) -> Array:
	return eye_parts.filter(func(part): return part.get_meta("band", "") == band)

## The pieces of the eye that a stage added: 1 lens, 2 scan mirror, 3 fine stage, 4 filters.
func eye_of(stage: int) -> Array:
	return eye_parts.filter(func(part): return part.get_meta("stage", 0) == stage)

func _eye_part(node: Node3D, stage: int) -> void:
	node.set_meta("stage", stage)
	eye_parts.append(node)

func _eye_kits(stage: int, kits: Array, mats: Array) -> void:
	for i in kits.size():
		var node := _add(["EyeFrame", "EyeBronze", "EyeWells"][i] + str(stage), kits[i], mats[i], false)
		node.position.x = -AXIS_X
		_eye_part(node, stage)

func _eye_stage(stage: int) -> void:
	var dark := Kit.new()
	var brass := Kit.new()
	var well := Kit.new()
	var lenses: Array = []      # [centre, radius, rise]
	if stage == 1:
		# The cell that holds the cast lens, with its three clamps.
		dark.turned([Vector3(0.522, -1.150, 0), Vector3(0.522, -1.172, 0), Vector3(0.515, -1.180, 1), Vector3(0.480, -1.180, 1), Vector3(0.468, -1.168, 0), Vector3(0.468, -1.120, 0)], 0.5)
		for i in range(24):
			brass.bolt(on(TAU*i/24.0, 0.499, -1.180), Vector3.FORWARD, 0.009, 0.006)
		lenses.append([Vector3(0, 0, -1.175), 0.470, 0.050])
	if stage == 2:
		# The scan mirror's drive ring, turned by three motors round the bezel.
		dark.turned([Vector3(0.600, -1.150, 0), Vector3(0.600, -1.236, 0), Vector3(0.592, -1.244, 1), Vector3(0.548, -1.244, 1), Vector3(0.540, -1.236, 0), Vector3(0.540, -1.180, 0)], 0.75)
		for i in range(60):
			var a := TAU*i/60.0
			dark.box(on(a, 0.603, -1.205), Vector3(0.020, 0.016, 0.050), lie(a), 0.4, 0.003)
		for i in range(3):
			var a := TAU*i/3.0 + 0.5
			dark.box(on(a, 0.660, -1.165), Vector3(0.135, 0.070, 0.120), lie(a), 0.7, 0.010)
			brass.turned_at(on(a, 0.665, -1.225), 0.036, 0.040)
			brass.pipe([on(a + 0.10, 0.665, -1.150), on(a + 0.17, 0.690, -1.120), on(a + 0.19, 0.690, -1.020)], 0.010, 0.5, 8)
	if stage == 3:
		# The fine stage's hood, and the two small guide eyes from the sheet.
		dark.turned([Vector3(0.545, -1.240, 0), Vector3(0.558, -1.330, 0), Vector3(0.552, -1.338, 1), Vector3(0.538, -1.338, 1), Vector3(0.530, -1.330, 0), Vector3(0.520, -1.240, 0)], 0.35)
		for k in range(3):
			dark.turned([Vector3(0.552, -1.262 - 0.022*k, 0), Vector3(0.562, -1.262 - 0.022*k, 1), Vector3(0.562, -1.270 - 0.022*k, 1), Vector3(0.552, -1.270 - 0.022*k, 0)], 0.7)
		for g in [[-0.62, 0.095], [-0.30, 0.062]]:
			var c := on(g[0], 0.715, 0.0)
			var r: float = g[1]
			dark.turned_at(c + Vector3(0, 0, -1.10), r, 0.24)
			brass.turned_at(c + Vector3(0, 0, -1.205), r + 0.010, 0.020)
			well.turned_at(c + Vector3(0, 0, -1.212), r*0.84, 0.020)
			lenses.append([c + Vector3(0, 0, -1.224), r*0.80, r*0.10])
	_eye_kits(stage, [dark, brass, well] if stage == 3 else [dark, brass], [alloy(), bronze(), hose()])
	for l in lenses:
		var lens := MeshInstance3D.new()
		lens.name = "EyeGlass"
		lens.mesh = _dome(l[1], l[2])
		lens.material_override = glass(l[1])
		lens.position = l[0] - Vector3(AXIS_X, 0, 0)
		lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(lens)
		_eye_part(lens, stage)

## A turret beside the lens, with a pane for each colour cast so far.
func _filter_wheel(filters: Array) -> void:
	var dark := Kit.new()
	var brass := Kit.new()
	var c := on(0.80, 0.700, -1.13)
	dark.turned_at(c, 0.135, 0.090)
	brass.turned_at(c + Vector3(0, 0, -0.045), 0.030, 0.030)
	_eye_kits(4, [dark, brass], [alloy(), bronze()])
	const TINTS := {"red":Color(0.26, 0.025, 0.02), "blue":Color(0.02, 0.06, 0.28), "green":Color(0.025, 0.19, 0.05)}
	for i in range(TINTS.size()):
		var band: String = TINTS.keys()[i]
		if not band in filters:
			continue
		var pane := MeshInstance3D.new()
		pane.mesh = _dome(0.036, 0.006)
		var tint := StandardMaterial3D.new()
		tint.albedo_color = TINTS[band]
		tint.metallic = 0.3
		tint.roughness = 0.08
		tint.emission_enabled = true
		tint.emission = TINTS[band]*0.05
		pane.material_override = tint
		pane.position = on(0.80, 0.700, -1.176) + Vector3(cos(TAU*i/3.0), sin(TAU*i/3.0), 0)*0.082 - Vector3(AXIS_X, 0, 0)
		add_child(pane)
		pane.set_meta("band", band)
		_eye_part(pane, 4)
