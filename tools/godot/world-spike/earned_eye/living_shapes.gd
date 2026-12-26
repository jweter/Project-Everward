extends RefCounted
## Small builder for the grown shapes of the living world: tubes, shells, sheets and the plants made of them.
var at := PackedVector3Array()
var normal := PackedVector3Array()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var colour := PackedColorArray()
var index := PackedInt32Array()

func point(p: Vector3, n: Vector3, a := Vector2.ZERO, b := Vector2.ZERO, c := Color(1, 1, 1, 0)) -> int:
	at.append(p)
	normal.append(n.normalized() if n.length_squared() > 1e-12 else Vector3.UP)
	uv.append(a)
	uv2.append(b)
	colour.append(c)
	return at.size() - 1

func quad(a: int, b: int, c: int, d: int) -> void:
	index.append_array(PackedInt32Array([a, b, c, b, d, c]))

func mesh() -> ArrayMesh:
	var out := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = at
	arrays[Mesh.ARRAY_NORMAL] = normal
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_COLOR] = colour
	arrays[Mesh.ARRAY_INDEX] = index
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out

## A tube along a path. radii has one entry for each point.
func tube(path: PackedVector3Array, radii: PackedFloat32Array, sides: int, c := Color(1, 1, 1, 0), b := Vector2.ZERO) -> void:
	var first := at.size()
	var across := Vector3.RIGHT
	for i in range(path.size()):
		var along := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		across = (across - along*across.dot(along)).normalized() if absf(across.dot(along)) < 0.98 else along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.FORWARD).normalized()
		var over := along.cross(across)
		for s in range(sides + 1):
			var a := TAU*s/sides
			var out := across*cos(a) + over*sin(a)
			point(path[i] + out*radii[i], out, Vector2(float(s)/sides, float(i)/(path.size() - 1)), b, c)
	for i in range(path.size() - 1):
		for s in range(sides):
			var p := first + i*(sides + 1) + s
			quad(p, p + 1, p + sides + 1, p + sides + 2)

## An egg: rings of a turned shape round the y axis. shape gives (radius, height) from 0 at the bottom to 1 at the top.
func turned(rings: int, sides: int, shape: Callable, c := Color(1, 1, 1, 0), b := Vector2.ZERO, move := Vector3.ZERO) -> void:
	var first := at.size()
	for i in range(rings + 1):
		var t := float(i)/rings
		var here: Vector2 = shape.call(t)
		var slope: Vector2 = shape.call(minf(1.0, t + 0.01)) - shape.call(maxf(0.0, t - 0.01))
		for s in range(sides + 1):
			var a := TAU*s/sides
			point(move + Vector3(cos(a)*here.x, here.y, sin(a)*here.x), Vector3(cos(a)*slope.y, -slope.x, sin(a)*slope.y), Vector2(float(s)/sides, t), b, c)
	for i in range(rings):
		for s in range(sides):
			var p := first + i*(sides + 1) + s
			quad(p, p + sides + 1, p + 1, p + sides + 2)

static func round_(t: float, wide: float, high: float) -> Vector2:
	return Vector2(sin(t*PI)*wide, -cos(t*PI)*high)

# ---- Plants

## fine 0 near by, 1 for the middle distance, 2 far away.
static func parasol(fine: int) -> ArrayMesh:
	var b: RefCounted = new()
	var sides: int = [9, 6, 3][fine]
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	var steps: int = [10, 5, 2][fine]
	for i in range(steps + 1):
		var t := float(i)/steps
		path.append(Vector3(0.35*sin(t*3.1), t*8.2, 0.28*sin(t*2.3 + 1.0) - 0.23))
		radii.append(0.34*pow(1.0 - t, 1.4) + 0.075 + 0.30*exp(-t*22.0))
	b.tube(path, radii, sides)
	for tier in range(3):
		var hub: float = [4.7, 6.6, 8.2][tier]
		var reach: float = [3.3, 2.7, 1.7][tier]
		var round_n: int = [30, 16, 8][fine]
		var rings: int = [5, 3, 1][fine]
		var first: int = b.at.size()
		for i in range(rings + 1):
			for s in range(round_n + 1):
				var a := TAU*s/round_n + tier*0.7
				b.point(Vector3.ZERO, Vector3.UP, Vector2(float(s)/round_n, float(i)/rings), Vector2(reach*(1.0 + 0.10*sin(a*5.0 + tier)), a), Color(hub/10.0, 0, 0, 1))
		for i in range(rings):
			for s in range(round_n):
				var p: int = first + i*(round_n + 1) + s
				b.quad(p, p + 1, p + round_n + 1, p + round_n + 2)
	return b.mesh()

static func bladders(fine: int) -> ArrayMesh:
	var b: RefCounted = new()
	var steps: int = [9, 5, 2][fine]
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in range(steps + 1):
		var t := float(i)/steps
		path.append(Vector3(0.5*sin(t*2.6), t*7.4, 0.4*sin(t*3.4)))
		radii.append(0.30*(1.0 - t) + 0.09 + 0.35*exp(-t*18.0))
	b.tube(path, radii, [8, 5, 3][fine])
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in range(9):
		var t := i/8.0
		var a := fposmod(i*0.618, 1.0)
		var big := lerpf(0.62, 1.15, rng.randf())*lerpf(1.0, 0.72, t)
		var out_m := lerpf(1.55, 0.25, t)
		var up := lerpf(4.0, 9.3, t)
		var middle := Vector3(cos(a*TAU)*out_m, up, sin(a*TAU)*out_m)
		b.turned([9, 5, 3][fine], [12, 7, 5][fine], func(s): return Vector2(sin(s*PI)*big*lerpf(0.55, 1.0, s), -cos(s*PI)*big*1.12), Color(a, big*0.36, 0, 1), Vector2(out_m, up), middle)
	return b.mesh()

static func tuft(blades: int, seed_: int) -> ArrayMesh:
	var b: RefCounted = new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	for i in range(blades):
		var a := rng.randf()*TAU
		var root := Vector3(cos(a), 0, sin(a))*rng.randf()*0.24
		var side := Vector3(cos(a + 1.2), 0, sin(a + 1.2))
		var out := Vector3(cos(a), 0, sin(a))*rng.randf_range(0.06, 0.24)
		var tall := rng.randf_range(0.26, 0.52)
		var first: int = b.at.size()
		for s in range(4):
			var t := s/3.0
			var wide := 0.0085*(1.0 - t*0.92)*(1.0 + 0.8*sin(t*2.6))
			var p := root + out*t*t + Vector3.UP*tall*(t - 0.22*t*t)
			var n := side.cross(Vector3.UP)
			b.point(p - side*wide, n - side*0.5, Vector2(0, t))
			b.point(p + side*wide, n + side*0.5, Vector2(1, t))
		for s in range(3):
			b.quad(first + s*2, first + s*2 + 1, first + s*2 + 2, first + s*2 + 3)
	return b.mesh()

static func flower() -> ArrayMesh:
	var b: RefCounted = new()
	b.tube(PackedVector3Array([Vector3.ZERO, Vector3(0.02, 0.22, 0.01), Vector3(0.05, 0.42, 0.0)]), PackedFloat32Array([0.007, 0.005, 0.004]), 3)
	for i in range(b.uv.size()):
		b.uv[i].y *= 0.76
	for p in range(6):
		var a := TAU*p/6.0
		var out := Vector3(cos(a), 0.45, sin(a))
		var side := Vector3(-sin(a), 0, cos(a))
		var from := Vector3(0.05, 0.42, 0.0)
		var i0: int = b.point(from, Vector3.UP, Vector2(0, 0.8))
		var i1: int = b.point(from + out*0.05 - side*0.022, Vector3.UP, Vector2(0, 0.9))
		var i2: int = b.point(from + out*0.05 + side*0.022, Vector3.UP, Vector2(1, 0.9))
		var i3: int = b.point(from + out*0.085, Vector3.UP, Vector2(0.5, 1.0))
		b.quad(i0, i1, i2, i3)
	return b.mesh()
