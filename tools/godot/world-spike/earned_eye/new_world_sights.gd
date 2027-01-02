extends RefCounted
## What there is to find on the worlds made by rules (docs/NEW_WORLDS_MK1.md). Where each stands and
## how large it is comes from the native world; here it gets its shape.
const Shapes := preload("res://earned_eye/living_shapes.gd")
const Surfaces := preload("res://earned_eye/surfaces.gd")
const KINDS := ["iron", "crystals", "pillars", "arch", "spring", "layers", "vent", "glass"]
## How high the eye looks for it, and how much room the mark round it takes.
const TALL := {"iron":1.0, "crystals":1.6, "pillars":3.4, "arch":5.0, "spring":0.7, "layers":2.4, "vent":1.2, "glass":0.7}
const WIDE := {"iron":2.0, "crystals":2.6, "pillars":4.6, "arch":7.0, "spring":3.8, "layers":4.2, "vent":2.0, "glass":2.4}

## stone(kind of look) gives the material, steam(tall, wide, colour) a rising plume.
static func build(kind: String, seed_: int, land: Node) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var out := Node3D.new()
	match kind:
		"iron": _iron(out, rng, land)
		"crystals": _crystals(out, rng, land)
		"pillars": _pillars(out, rng, land)
		"arch": _arch(out, rng, land)
		"spring": _spring(out, rng, land)
		"layers": _layers(out, rng, land)
		"vent": _vent(out, rng, land)
		"glass": _glass(out, rng, land)
	return out

static func _add(under: Node, mesh: Mesh, paint: Material, at := Vector3.ZERO, turn := Basis.IDENTITY, size := Vector3.ONE) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	node.transform = Transform3D(turn.scaled_local(size), at)
	under.add_child(node)
	return node

## Flat faces: every corner is its own.
static func _prism(b: RefCounted, foot: Vector3, top: Vector3, r0: float, r1: float, sides: int, turn: float, point := 0.0) -> void:
	var y := (top - foot).normalized()
	var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.UP).normalized()
	var z := x.cross(y)
	var ring := func(r: float, i: int) -> Vector3: return (x*cos(turn + TAU*i/sides) + z*sin(turn + TAU*i/sides))*r
	for i in range(sides):
		var a: Vector3 = foot + ring.call(r0, i)
		var c: Vector3 = foot + ring.call(r0, i + 1)
		var d: Vector3 = top + ring.call(r1, i)
		var e: Vector3 = top + ring.call(r1, i + 1)
		_face(b, [a, c, e, d], (ring.call(1.0, i) + ring.call(1.0, i + 1)))
		_face(b, [d, e, top + y*point], y + (ring.call(1.0, i) + ring.call(1.0, i + 1))*(0.5 if point > 0.0 else 0.0))

static func _face(b: RefCounted, p: Array, out: Vector3) -> void:
	var n: Vector3 = (p[1] - p[0]).cross(p[2] - p[0])
	if n.length_squared() < 1e-10:
		return
	if n.dot(out) < 0.0:
		n = -n
	var first: int = b.at.size()
	for q in p:
		b.point(q, n)
	for i in range(1, p.size() - 1):
		var tri := [first, first + i, first + i + 1]
		# Front faces wind clockwise.
		if ((p[i] - p[0]) as Vector3).cross(p[i + 1] - p[0]).dot(n) > 0.0:
			tri = [first, first + i + 1, first + i]
		b.index.append_array(PackedInt32Array(tri))

static func _rubble(out: Node3D, rng: RandomNumberGenerator, paint: Material, many: int, near: float, far: float, size: float) -> void:
	for i in range(many):
		var a := rng.randf()*TAU
		var r := rng.randf_range(near, far)
		var s := size*rng.randf_range(0.35, 1.0)
		_add(out, Surfaces.rock(rng.randi() % Surfaces.KINDS, 1), paint, Vector3(cos(a)*r, s*0.12, sin(a)*r), Basis(Vector3(rng.randf(), 1, rng.randf()).normalized(), rng.randf()*TAU), Vector3(s, s*0.75, s))

static func _iron(out: Node3D, rng: RandomNumberGenerator, land: Node) -> void:
	_add(out, Surfaces.rock(rng.randi() % 8, 3), land.stone("iron"), Vector3(0, 0.75, 0), Basis(Vector3(0.3, 1, 0.2).normalized(), rng.randf()*TAU), Vector3(1.75, 1.25, 1.45))
	_rubble(out, rng, land.stone("iron"), 4, 2.2, 5.0, 0.35)
	_rubble(out, rng, land.stone("rock"), 12, 2.4, 7.5, 0.5)

static func _crystals(out: Node3D, rng: RandomNumberGenerator, land: Node) -> void:
	var b := Shapes.new()
	for i in range(19):
		var a := rng.randf()*TAU
		var r := 1.5*sqrt(rng.randf())
		var tall := rng.randf_range(0.7, 1.5) if i > 4 else rng.randf_range(2.0, 3.4)
		var lean := Vector3(cos(a), 0, sin(a))*(0.12 + 0.40*r/1.5)*tall
		var foot := Vector3(cos(a)*r, -0.3, sin(a)*r)
		var wide := tall*rng.randf_range(0.085, 0.14)
		_prism(b, foot, foot + lean + Vector3.UP*tall, wide*0.85, wide, 6, rng.randf()*TAU, wide*1.5)
	_add(out, b.mesh(), land.crystal())
	_rubble(out, rng, land.stone("rock"), 14, 1.3, 4.4, 0.6)

static func _pillars(out: Node3D, rng: RandomNumberGenerator, land: Node) -> void:
	var b := Shapes.new()
	var cell := 0.92
	for q in range(-5, 6):
		for p in range(-5, 6):
			var at := Vector2(p + 0.5*(q & 1), q*0.866)*cell
			var r := at.length()
			if r > 3.9 + 0.5*sin(atan2(at.y, at.x)*3.0):
				continue
			var tall := lerpf(6.6, 0.5, pow(r/4.2, 1.5)) + rng.randf_range(-0.7, 0.7)
			if tall < 0.25:
				continue
			_prism(b, Vector3(at.x, -0.8, at.y), Vector3(at.x, tall, at.y), cell*0.565, cell*0.55, 6, PI/6.0)
	_add(out, b.mesh(), land.stone("pillar"))
	_rubble(out, rng, land.stone("rock"), 9, 4.4, 7.5, 0.7)

static func _arch(out: Node3D, rng: RandomNumberGenerator, land: Node) -> void:
	var b := Shapes.new()
	var f := FastNoiseLite.new()
	f.seed = rng.randi() % 10000
	f.frequency = 0.16
	f.fractal_octaves = 4
	var steps := 44
	var sides := 22
	for i in range(steps + 1):
		var t := lerpf(-0.06, 1.06, float(i)/steps)
		var a := PI*t
		var middle := Vector3(-cos(a)*6.2, sin(a)*6.4 - 0.2, 0.9*sin(t*5.0))
		var out_way := Vector3(-cos(a), sin(a), 0)
		var thick := lerpf(2.5, 1.0, sin(clampf(t, 0.0, 1.0)*PI))
		for s in range(sides + 1):
			var c := TAU*s/sides
			var way := out_way*cos(c)*0.85 + Vector3.BACK*sin(c)*1.15
			var p := middle + way*thick
			var n := f.get_noise_3dv(p)
			# The softer beds have been eaten back.
			p += way*(0.85*n + 0.14*sin(p.y*5.2 + 2.0*n))*thick*0.55
			b.point(p, way)
	for i in range(steps):
		for s in range(sides):
			var p := i*(sides + 1) + s
			b.quad(p, p + 1, p + sides + 1, p + sides + 2)
	_smooth(b)
	_add(out, b.mesh(), land.stone("bedded"))
	for side in [-1.0, 1.0]:
		var heap := Node3D.new()
		heap.position.x = side*6.6
		out.add_child(heap)
		_rubble(heap, rng, land.stone("bedded"), 7, 1.9, 4.2, 0.9)

## Normals from the faces as they came out, and the winding turned to match.
static func _smooth(b: RefCounted) -> void:
	var sum := PackedVector3Array()
	sum.resize(b.at.size())
	var agree := 0.0
	for i in range(0, b.index.size(), 3):
		var n: Vector3 = (b.at[b.index[i + 2]] - b.at[b.index[i]]).cross(b.at[b.index[i + 1]] - b.at[b.index[i]])
		agree += n.dot(b.normal[b.index[i]])
		for k in range(3):
			sum[b.index[i + k]] += n
	if agree < 0.0:
		for i in range(0, b.index.size(), 3):
			var k: int = b.index[i + 1]
			b.index[i + 1] = b.index[i + 2]
			b.index[i + 2] = k
	for i in range(sum.size()):
		b.normal[i] = (sum[i]*(1.0 if agree >= 0.0 else -1.0)).normalized()

## A closed shape from a ring that changes with height: wide(angle, t) metres, high(t) metres.
static func _mound(rings: int, sides: int, wide: Callable, high: Callable) -> ArrayMesh:
	var b := Shapes.new()
	for i in range(rings + 1):
		var t := float(i)/rings
		for s in range(sides + 1):
			var a := TAU*s/sides
			var r: float = wide.call(a if s < sides else 0.0, t)
			b.point(Vector3(cos(a)*r, high.call(t), sin(a)*r), Vector3(cos(a), 0.6, sin(a)))
	for i in range(rings):
		for s in range(sides):
			var p := i*(sides + 1) + s
			b.quad(p, p + sides + 1, p + 1, p + sides + 2)
	_smooth(b)
	return b.mesh()

static func _spring(out: Node3D, rng: RandomNumberGenerator, land: Node) -> void:
	# Terraces that the water built out of what it carried.
	for i in range(5):
		var r := 3.5 - i*0.52
		var own := rng.randf()*TAU
		var base := i*0.17 - 0.25
		_add(out, _mound(5, 64, func(a, t): return r*(1.0 + 0.06*sin(a*3.0 + own) + 0.035*sin(a*7.0 + own*2.0) + 0.016*sin(a*17.0))*[1.05, 1.03, 1.0, 0.965, 0.95, 0.0][int(round(t*5.0))], func(t): return base + [0.0, 0.18, 0.42, 0.42, 0.34, 0.33][int(round(t*5.0))]), land.stone("sinter"), Vector3.ZERO)
		var pool := CylinderMesh.new()
		pool.top_radius = r*0.99
		pool.bottom_radius = r*0.99
		pool.height = 0.01
		pool.radial_segments = 48
		_add(out, pool, land.pool(), Vector3(0, base + 0.385, 0))
	land.steam(out, Vector3(0, 0.6, 0), 7.0, 1.7, Color(0.86, 0.88, 0.90), 0.13)
	_rubble(out, rng, land.stone("rock"), 9, 4.0, 7.0, 0.5)

static func _layers(out: Node3D, rng: RandomNumberGenerator, land: Node) -> void:
	var top := 4.9
	var f := FastNoiseLite.new()
	f.seed = rng.randi() % 10000
	f.frequency = 0.9
	f.fractal_octaves = 3
	var wide := func(a: float, t: float) -> float:
		if t >= 1.0:
			return 0.0
		var bed := 0.5 + 0.5*signf(sin(t*31.0 + 2.0*sin(t*9.0)))
		var n := f.get_noise_2d(cos(a)*1.3, sin(a)*1.3)
		return lerpf(3.5, 1.5, pow(t, 0.8))*(1.0 + 0.34*n + 0.10*bed + 0.05*f.get_noise_3d(cos(a)*3.0, t*6.0, sin(a)*3.0))
	_add(out, _mound(64, 56, wide, func(t): return minf(t*1.02, 1.0)*top - 0.3), land.stone("bedded"))
	_rubble(out, rng, land.stone("bedded"), 14, 3.4, 7.0, 0.7)

static func _vent(out: Node3D, rng: RandomNumberGenerator, land: Node) -> void:
	_add(out, _mound(9, 40, func(a, t): return [2.6, 2.0, 1.5, 1.15, 0.95, 0.85, 0.72, 0.60, 0.50, 0.0][int(round(t*9.0))]*(1.0 + 0.09*sin(a*3.0 + 1.0) + 0.05*sin(a*8.0)), func(t): return [-0.3, 0.10, 0.34, 0.66, 1.0, 1.22, 1.22, 1.0, 0.5, 0.3][int(round(t*9.0))]), land.stone("vent"))
	land.steam(out, Vector3(0, 0.9, 0), 24.0, 1.5, land.steam_colour(), 0.22)
	_rubble(out, rng, land.stone("rock"), 10, 1.9, 5.0, 0.45)

static func _glass(out: Node3D, rng: RandomNumberGenerator, land: Node) -> void:
	for i in range(6):
		var a := rng.randf()*TAU
		var r := 0.0 if i == 0 else rng.randf_range(1.0, 2.6)
		var s := 1.9 if i == 0 else rng.randf_range(0.4, 1.0)
		_add(out, Surfaces.rock(rng.randi() % 8, 2), land.glass(), Vector3(cos(a)*r, 0.25*s, sin(a)*r), Basis(Vector3.UP, rng.randf()*TAU), Vector3(s, s*0.55, s*0.85))
	_rubble(out, rng, land.glass(), 16, 1.6, 6.5, 0.22)
