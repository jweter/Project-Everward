extends Node3D
## Salvage Mk I (docs/SALVAGE_MK1.md): the three sections cut off the wreck,
## lying where they slid to on the basin floor. Native state places them and says
## how much is left; each one loses its plates as the arm cuts it up.
## Presentation only.
const Surfaces := preload("res://earned_eye/surfaces.gd")
const HullDetail := preload("res://earned_eye/hull_detail.gd")
const HullDust := preload("res://earned_eye/hull_dust.gd")
const HullMaterials := preload("res://earned_eye/hull_materials.gd")
const FLOOR_Y := -3.75

var hulks := {}            # section id -> {"root", "bites", "at"}
var falling := {}          # sections still on their way down from the hull
var sparks: GPUParticles3D
var arc: OmniLight3D
var skin: StandardMaterial3D
var bare: StandardMaterial3D
var dark: StandardMaterial3D
var heat: StandardMaterial3D
var foil: StandardMaterial3D
var soot: StandardMaterial3D

func _ready() -> void:
	name = "WreckSalvage"
	skin = _worked(HullDetail._metal(Color(0.60, 0.575, 0.535), 0.30, 0.58), "worn")
	bare = _worked(HullDetail._metal(Color(0.52, 0.51, 0.50), 0.85, 0.46), "worn")
	dark = _worked(HullDetail._metal(Color(0.13, 0.13, 0.135), 0.6, 0.62), "worn")
	# A nozzle that has run hot is straw, then blue, then grey toward the lip.
	heat = _worked(HullDetail._metal(Color(0.30, 0.255, 0.225), 0.75, 0.50), "worn")
	foil = HullDetail._metal(Color(0.70, 0.54, 0.30), 0.95, 0.42)
	soot = HullDetail._metal(Color(0.012, 0.011, 0.010), 0.0, 1.0)
	soot.cull_mode = BaseMaterial3D.CULL_DISABLED
	_engine()
	_shield()
	_tank()
	_sparks()

static func _worked(base: StandardMaterial3D, family: String) -> StandardMaterial3D:
	var m := HullMaterials.detailed(base, family, 512)
	# Torn sheet shows both its sides.
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _hulk(id: String) -> Dictionary:
	var root := Node3D.new()
	root.name = id.to_pascal_case()
	root.visible = false
	add_child(root)
	hulks[id] = {"root":root, "bites":[], "at":Vector3.INF}
	return hulks[id]

func _put(parent: Node3D, mesh: Mesh, mat: Material, dusty := true) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	if dusty:
		node.material_overlay = HullDust.coat(Transform3D.IDENTITY, 0.0, 2.0)
	parent.add_child(node)
	return node

func _boxes(parent: Node3D, list: Array, mat: Material, bevel := 0.006) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for b in list:
		HullDetail._box(st, b[0], b[1], b[2] if b.size() > 2 else Basis.IDENTITY, bevel)
	st.generate_normals()
	return _put(parent, st.commit(), mat)

## A bent pipe through these points.
func _pipe(parent: Node3D, points: Array, radius: float, mat: Material, sides := 12) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var curve := Curve3D.new()
	for i in range(points.size()):
		var along: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)])*0.22
		curve.add_point(points[i], -along, along)
	var steps := points.size()*7
	var rings: Array = []
	var up := Vector3(0.31, 0.92, 0.23).normalized()
	for i in range(steps + 1):
		var at := curve.sample_baked(curve.get_baked_length()*i/steps)
		var ahead := curve.sample_baked(minf(curve.get_baked_length(), curve.get_baked_length()*i/steps + 0.02))
		var behind := curve.sample_baked(maxf(0.0, curve.get_baked_length()*i/steps - 0.02))
		var way := (ahead - behind).normalized()
		var side := way.cross(up).normalized()
		var top := side.cross(way)
		var ring: Array = []
		for k in range(sides):
			var a := TAU*k/sides
			ring.append([at + (side*cos(a) + top*sin(a))*radius, side*cos(a) + top*sin(a)])
		rings.append(ring)
	for i in range(steps):
		for k in range(sides):
			for v in [rings[i][k], rings[i + 1][k], rings[i + 1][(k + 1)%sides], rings[i][k], rings[i + 1][(k + 1)%sides], rings[i][(k + 1)%sides]]:
				st.set_normal(v[1])
				st.add_vertex(v[0])
	return _put(parent, st.commit(), mat)

## A piece of thin sheet over (u, v) in 0..1, `shape` giving its middle surface.
func _sheet(parent: Node3D, shape: Callable, columns: int, rows: int, thick: float, mat: Material, creased := false) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spots: Array = []
	var out: Array = []
	for j in range(rows + 1):
		for i in range(columns + 1):
			var u := float(i)/columns
			var v := float(j)/rows
			spots.append(shape.call(u, v))
			var du: Vector3 = shape.call(u + 0.004, v) - shape.call(u - 0.004, v)
			var dv: Vector3 = shape.call(u, v + 0.004) - shape.call(u, v - 0.004)
			out.append(du.cross(dv).normalized())
	var corner := func(i: int, j: int, side: float, flat: Variant = null) -> void:
		var k := j*(columns + 1) + i
		st.set_normal(flat if flat != null else out[k]*side)
		st.add_vertex(spots[k] + out[k]*thick*0.5*side)
	for j in range(rows):
		for i in range(columns):
			for tri in [[[0, 0], [1, 0], [1, 1]], [[0, 0], [1, 1], [0, 1]]]:
				# Creased metal is flat between its folds.
				var at: Array = tri.map(func(c): return spots[(j + c[1])*(columns + 1) + i + c[0]])
				var face: Vector3 = (at[1] - at[0]).cross(at[2] - at[0]).normalized()
				for side in [1.0, -1.0]:
					for c in tri:
						corner.call(i + c[0], j + c[1], side, face*side if creased else null)
	# The cut edge: a line of bare metal round the sheet.
	var edges: Array = []
	for i in range(columns):
		edges.append_array([[i, 0, i + 1, 0], [i, rows, i + 1, rows]])
	for j in range(rows):
		edges.append_array([[0, j, 0, j + 1], [columns, j, columns, j + 1]])
	for e in edges:
		var a: int = e[1]*(columns + 1) + e[0]
		var b: int = e[3]*(columns + 1) + e[2]
		var away: Vector3 = (spots[b] - spots[a]).cross(out[a]).normalized()
		var mid: Vector3 = shape.call(0.5, 0.5)
		if away.dot(spots[a] - mid) < 0.0:
			away = -away
		for c in [[e[0], e[1], 1.0], [e[2], e[3], 1.0], [e[2], e[3], -1.0], [e[0], e[1], 1.0], [e[2], e[3], -1.0], [e[0], e[1], -1.0]]:
			corner.call(c[0], c[1], c[2], away)
	return _put(parent, st.commit(), mat)

static func _noise(seed_value: int, frequency: float) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.frequency = frequency
	n.fractal_octaves = 3
	return n

# The dead main engine: its bell on one side, lip in the dust, chamber and gimbal ring behind.
func _engine() -> void:
	var h := _hulk("main-engine")
	var body := Node3D.new()
	# Its resting pose on flat ground (lowest centre of mass), pressed 5 cm into the dust.
	body.transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(9.5), deg_to_rad(39.4), deg_to_rad(36.6))), Vector3(0, 0.233, 0))
	h["root"].add_child(body)
	var dent := _noise(0xE461, 1.3)
	var bell := func(s: float) -> float:   # radius at s along the bell, 0 at the throat
		return 0.105 + 0.405*pow(s, 0.62)
	const GORES := 18
	const LONG := 0.92
	for i in range(GORES):
		var a0 := TAU*i/GORES
		var a1 := TAU*(i + 1)/GORES
		var gore := _sheet(body, func(u: float, v: float) -> Vector3:
			var a := lerpf(a0, a1, u)
			var r: float = bell.call(clampf(v, 0.0, 1.05))
			# It landed on its lip: one side is folded in.
			var hit := pow(maxf(0.0, cos(a + 1.9)), 3.0)*smoothstep(0.35, 1.0, v)
			r *= 1.0 - 0.34*hit + 0.05*dent.get_noise_3d(cos(a)*2.0, sin(a)*2.0, v*2.0)*v
			return Vector3(cos(a)*r, sin(a)*r, -0.05 - LONG*v + 0.10*hit), 5, 22, 0.007, heat)
		h["bites"].append(gore)
	# Hoops round the bell, and the chamber, injector dome and gimbal that stay to the end.
	for v in [0.16, 0.36, 0.58, 0.80]:
		var hoop: Array = []
		for k in range(29):
			var a := TAU*k/28.0
			var hit := pow(maxf(0.0, cos(a + 1.9)), 3.0)*smoothstep(0.35, 1.0, v)
			var r: float = bell.call(v)*(1.0 - 0.34*hit) + 0.012
			hoop.append(Vector3(cos(a)*r, sin(a)*r, -0.05 - LONG*v + 0.10*hit))
		var ring := _pipe(body, hoop, 0.011, dark, 6)
		if v > 0.3:
			h["bites"].append(ring)
	_lathe(body, [[0.0, 0.47], [0.10, 0.465], [0.165, 0.43], [0.185, 0.37], [0.185, 0.34], [0.215, 0.335], [0.215, 0.295], [0.185, 0.29], [0.18, 0.16], [0.155, 0.08], [0.115, 0.0], [0.105, -0.05]], bare)
	_lathe(body, [[0.13, 0.52], [0.20, 0.52], [0.20, 0.47], [0.13, 0.47]], dark)
	var bolts: Array = []
	for k in range(16):
		var a := TAU*k/16.0
		bolts.append([Vector3(cos(a)*0.200, sin(a)*0.200, 0.342), Vector3(0.018, 0.018, 0.016), Basis(Vector3.BACK, a)])
	_boxes(body, bolts, bare, 0.003)
	# Feed lines torn off short, one actuator still pinned to its lug.
	_pipe(body, [Vector3(0.17, 0.02, 0.24), Vector3(0.27, 0.05, 0.28), Vector3(0.30, 0.08, 0.42), Vector3(0.27, 0.15, 0.55), Vector3(0.31, 0.24, 0.60)], 0.030, bare)
	_pipe(body, [Vector3(-0.10, 0.14, 0.30), Vector3(-0.17, 0.24, 0.36), Vector3(-0.14, 0.30, 0.50), Vector3(-0.22, 0.33, 0.58)], 0.022, dark)
	_pipe(body, [Vector3(-0.16, -0.06, 0.10), Vector3(-0.21, -0.02, 0.0), Vector3(-0.23, 0.03, -0.14)], 0.010, bare, 8)
	_boxes(body, [[Vector3(0.02, 0.235, 0.20), Vector3(0.05, 0.06, 0.42), Basis(Vector3.RIGHT, -0.13)], [Vector3(0.02, 0.255, 0.43), Vector3(0.034, 0.034, 0.10), Basis(Vector3.RIGHT, -0.13)]], dark, 0.008)

func _lathe(parent: Node3D, profile: Array, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 40
	for i in range(profile.size() - 1):
		var a := Vector2(profile[i][0], profile[i][1])
		var b := Vector2(profile[i + 1][0], profile[i + 1][1])
		var along := b - a
		var n := Vector2(-along.y, along.x).normalized()
		for k in range(SIDES):
			var t0 := TAU*k/SIDES
			var t1 := TAU*(k + 1)/SIDES
			for v in [[a, t0], [b, t0], [b, t1], [a, t0], [b, t1], [a, t1]]:
				st.set_normal(Vector3(cos(v[1])*n.x, sin(v[1])*n.x, n.y))
				st.add_vertex(Vector3(cos(v[1])*v[0].x, sin(v[1])*v[0].x, v[0].y))
	return _put(parent, st.commit(), mat)

# A hole a pebble made: soot-dark inside, its rim turned up in torn, bright petals.
func _puncture(plate: Node3D, at: Vector2, fold: Callable, size: float) -> void:
	var here := Vector3(at.x, at.y, float(fold.call(at.x, at.y)) + 0.055 + 0.0035)
	var out := Vector3(-(float(fold.call(at.x + 0.01, at.y)) - float(fold.call(at.x - 0.01, at.y)))/0.02,
		-(float(fold.call(at.x, at.y + 0.01)) - float(fold.call(at.x, at.y - 0.01)))/0.02, 1.0).normalized()
	var side := out.cross(Vector3.UP).normalized()
	var up := side.cross(out)
	var hole := SurfaceTool.new()
	var rim := SurfaceTool.new()
	for st in [hole, rim]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 11
	for k in range(N):
		var a := TAU*k/N
		var b := TAU*(k + 1)/N
		var ra := size*(1.0 + 0.22*sin(k*2.7))
		var rb := size*(1.0 + 0.22*sin(((k + 1) % N)*2.7))
		var pa := here + (side*cos(a) + up*sin(a))*ra
		var pb := here + (side*cos(b) + up*sin(b))*rb
		for v in [here, pa, pb]:
			hole.set_normal(out)
			hole.add_vertex(v)
		var m := (a + b)*0.5
		var tip := here + (side*cos(m) + up*sin(m))*size*1.75 + out*size*(0.5 + 0.4*sin(k*4.1))
		var face := (pb - pa).cross(tip - pa).normalized()
		for v in [pa, pb, tip]:
			rim.set_normal(face if face.dot(out) > 0.0 else -face)
			rim.add_vertex(v)
	_put(plate, hole.commit(), soot, false)
	_put(plate, rim.commit(), bare, false)

# The forward debris shield: a stack of thin bumpers on standoffs, crushed and holed.
func _shield() -> void:
	var h := _hulk("debris-shield")
	var body := Node3D.new()
	body.transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(-61), deg_to_rad(-28), deg_to_rad(7))), Vector3(0, 0.27, 0))
	h["root"].add_child(body)
	var crush := _noise(0x5E1D, 0.75)
	var fold := func(x: float, y: float) -> float:
		# The nose hit low and to one side; the sheets buckled round it.
		var d := Vector2(x + 0.18, y + 0.20).length()
		# Metal buckles along lines: straight slopes meeting at creases, never a drape.
		var dent := -0.24*maxf(0.0, 1.0 - d*1.9)
		var ridge := 0.05*(1.0 - absf(fposmod(x*1.15 + y*0.62 + 0.21, 0.62)/0.31 - 1.0))
		var cross := 0.035*(1.0 - absf(fposmod(y*1.4 - x*0.38, 0.74)/0.37 - 1.0))
		return dent + ridge + cross + 0.014*crush.get_noise_2d(x*2.0, y*2.0)
	const COLUMNS := 5
	const ROWS := 4
	const WIDE := 1.38
	const HIGH := 1.02
	var frame: Array = []
	for layer in [1, 0]:   # cut from the end of the list, so the outer sheet goes first
		for r in range(ROWS):
			for c in range(COLUMNS):
				if layer == 0 and (c == 4 and r == 3 or c == 0 and r == 0):
					continue   # lost in the slide
				var x0 := -WIDE*0.5 + WIDE*c/COLUMNS
				var y0 := -HIGH*0.5 + HIGH*r/ROWS
				var lift: float = 0.055 - 0.11*float(layer)
				var seed_at := Vector2(c*3.7 + float(layer)*9.1, r*5.3)
				var curl: float = 0.07*crush.get_noise_2d(seed_at.x*40.0, seed_at.y*40.0)
				var plate := _sheet(body, func(u: float, v: float) -> Vector3:
					var x := x0 + (0.008 + u*0.984)*WIDE/COLUMNS
					var y := y0 + (0.008 + v*0.984)*HIGH/ROWS
					var z: float = fold.call(x, y)*(1.0 if layer == 0 else 0.62) + lift
					# Free corners lift where the fasteners let go.
					return Vector3(x, y, z + curl*maxf(0.0, u + v - 1.35)*4.5), 14, 14, 0.004, skin if layer == 0 else bare)
				h["bites"].append(plate)
				if layer == 0 and (r*COLUMNS + c)*7 % 5 < 3:
					_puncture(plate, Vector2(x0 + WIDE/COLUMNS*(0.3 + 0.4*absf(sin(c*2.1 + r))), y0 + HIGH/ROWS*(0.3 + 0.4*absf(cos(r*1.7 + c)))), fold, 0.012 + 0.010*absf(sin(c*5.0 + r*3.0)))
	# Hat-section ribs behind, bent with the crush, and the standoffs between the layers.
	for r in range(ROWS + 1):
		var y := -HIGH*0.5 + HIGH*r/ROWS
		var line: Array = []
		for k in range(9):
			var x := -WIDE*0.5 + WIDE*k/8.0
			line.append(Vector3(x, y, fold.call(x, y)*0.62 - 0.085))
		_pipe(body, line, 0.017, dark, 6)
	for c in range(COLUMNS + 1):
		for r in range(ROWS + 1):
			var x := -WIDE*0.5 + WIDE*c/COLUMNS
			var y := -HIGH*0.5 + HIGH*r/ROWS
			var z: float = fold.call(x, y)
			frame.append([Vector3(x, y, z*0.80), Vector3(0.016, 0.016, 0.125 + absf(z)*0.38)])
			frame.append([Vector3(x, y, z + 0.060), Vector3(0.034, 0.034, 0.006)])
	_boxes(body, frame, dark, 0.002)
	# The mount ring it was cut from.
	_pipe(body, [Vector3(-0.46, -0.36, -0.13), Vector3(-0.40, -0.10, -0.22), Vector3(-0.42, 0.26, -0.18)], 0.026, dark, 10)
	_pipe(body, [Vector3(0.44, -0.38, -0.12), Vector3(0.40, 0.0, -0.21), Vector3(0.46, 0.33, -0.15)], 0.026, dark, 10)

# The main tank: a long drum with domed ends, split along the top where it burst.
func _tank() -> void:
	var h := _hulk("main-tankage")
	var body := Node3D.new()
	body.transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(1), deg_to_rad(68), deg_to_rad(34))), Vector3(0, 0.335, 0))
	h["root"].add_child(body)
	const RADIUS := 0.38
	const HALF := 0.54
	const STAVES := 16
	var dent := _noise(0x7A4C, 1.1)
	var skin_at := func(a: float, z: float) -> Vector3:
		var r := RADIUS
		if absf(z) > HALF:
			var k := clampf((absf(z) - HALF)/0.27, 0.0, 1.0)
			r = RADIUS*sqrt(maxf(0.0, 1.0 - k*k))
		r *= 1.0 + 0.030*dent.get_noise_3d(cos(a)*1.6, sin(a)*1.6, z*2.2)
		# Two flats where it hit rock on the way down.
		for hit in [[0.35, -0.22, 0.13], [2.75, 0.30, 0.10]]:
			var off := Vector2(wrapf(a - float(hit[0]), -PI, PI)*RADIUS, z - float(hit[1])).length()
			r -= float(hit[2])*maxf(0.0, 1.0 - off*3.1)
		return Vector3(cos(a)*r, sin(a)*r, z)
	for i in range(STAVES):
		var a0 := TAU*i/STAVES
		var a1 := TAU*(i + 1)/STAVES
		# The burst opened two staves near the top; their halves stand up like petals.
		var burst := i == 3 or i == 4
		var stave := _sheet(body, func(u: float, v: float) -> Vector3:
			var a := lerpf(a0, a1, u)
			var z := lerpf(-HALF - 0.262, HALF + 0.262, v)
			var p: Vector3 = skin_at.call(a, z)
			if burst:
				# Each side tore free along a ragged line and rolled back on its hinge.
				var gape := smoothstep(0.42, 0.22, absf(z + 0.04))
				var tooth := 1.0 - 0.55*absf(fposmod(z*4.3 + (0.35 if i == 3 else 0.8), 1.0)*2.0 - 1.0)*gape
				var hinge: float = a0 if i == 3 else a1
				var s: float = (u if i == 3 else 1.0 - u)*(a1 - a0)*RADIUS*tooth*(1.0 + 0.45*gape)
				var n := Vector3(cos(hinge), sin(hinge), 0)
				var t := Vector3(-n.y, n.x, 0)*(1.0 if i == 3 else -1.0)
				var turn: float = gape*(0.75 + 0.35*sin(z*11.0 + i) + s*(7.0 + 3.0*sin(z*17.0 + i*2.0)))
				var from: Vector3 = skin_at.call(hinge, z)
				p = p.lerp(from + (t*cos(turn) + n*sin(turn))*s, gape)
			return p, 8 if burst else 6, 56, 0.006, skin, burst)
		h["bites"].append(stave)
	# Frames and the slosh baffle inside, seen through the split.
	for z in [-0.54, 0.54]:   # the weld lands where the domes join
		var bead: Array = []
		for k in range(33):
			bead.append(skin_at.call(TAU*k/32.0, z)*Vector3(1.012, 1.012, 1.0))
		_pipe(body, bead, 0.010, bare, 6)
	for z in [-0.52, -0.18, 0.18, 0.52]:
		var hoop: Array = []
		for k in range(33):
			var p: Vector3 = skin_at.call(TAU*k/32.0, z)
			hoop.append(Vector3(p.x*0.972, p.y*0.972, z))
		_pipe(body, hoop, 0.012, dark, 6)
	_lathe(body, [[0.10, 0.018], [0.375, 0.018], [0.375, 0.006], [0.10, 0.006]], dark)
	# Straps, one snapped, and the outlet with its torn line.
	for z in [-0.40, 0.45]:
		var strap: Array = []
		for k in range(27 if z > 0.0 else 19):
			var a := TAU*(k + 9)/32.0
			var p: Vector3 = skin_at.call(a, z)
			strap.append(p*Vector3(1.03, 1.03, 1.0) + (Vector3(0.02, 0.03, 0.0)*pow(maxf(0.0, (k - 15)/3.0), 2.0) if z < 0.0 else Vector3.ZERO))
		h["bites"].append(_pipe(body, strap, 0.012, foil, 6))
	_lathe(body, [[0.075, 0.87], [0.075, 0.82], [0.115, 0.815], [0.115, 0.78], [0.10, 0.74]], bare)
	_pipe(body, [Vector3(0, 0, 0.84), Vector3(0.02, 0.03, 0.94), Vector3(0.10, 0.08, 1.01), Vector3(0.21, 0.07, 1.03)], 0.034, bare)

func _sparks() -> void:
	sparks = GPUParticles3D.new()
	sparks.name = "CuttingSparks"
	sparks.amount = 70
	sparks.lifetime = 1.1
	sparks.emitting = false
	sparks.visibility_aabb = AABB(Vector3(-3, -2, -3), Vector3(6, 5, 6))
	var toss := ParticleProcessMaterial.new()
	toss.direction = Vector3(0, 0.7, 0.4)
	toss.spread = 48.0
	toss.initial_velocity_min = 0.5
	toss.initial_velocity_max = 2.1
	toss.gravity = Vector3(0, -0.9, 0)
	toss.damping_min = 0.2
	toss.damping_max = 0.7
	toss.scale_min = 0.4
	toss.scale_max = 1.0
	var cool := Gradient.new()
	cool.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	cool.colors = PackedColorArray([Color(1.0, 0.93, 0.75), Color(1.0, 0.55, 0.16), Color(0.35, 0.05, 0.0, 0.0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = cool
	toss.color_ramp = ramp
	sparks.process_material = toss
	var bit := BoxMesh.new()
	bit.size = Vector3(0.004, 0.018, 0.004)
	var lit := StandardMaterial3D.new()
	lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lit.vertex_color_use_as_albedo = true
	lit.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lit.albedo_color = Color(2.6, 2.6, 2.6)
	bit.material = lit
	sparks.draw_pass_1 = bit
	sparks.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
	add_child(sparks)
	arc = OmniLight3D.new()
	arc.light_color = Color(0.80, 0.88, 1.0)
	arc.omni_range = 2.6
	arc.light_energy = 0.0
	add_child(arc)

## tool_tip: where the cutting tool is, in the scene.
func sync(info: Dictionary, job: Dictionary, tool_tip: Vector3, tick: int) -> void:
	var here := {}
	var cutting := String(job.get("kind", "")) == "salvage"
	for found in info.get("hulks", []):
		var id := String(found["section"])
		if not hulks.has(id):
			continue
		here[id] = true
		var h: Dictionary = hulks[id]
		var c: PackedFloat64Array = found["center"]
		var at := Vector3(c[1], FLOOR_Y, -c[0])
		if h["at"] != at:
			h["at"] = at
			h["root"].position = at
		# Plates go one by one as metal is taken; the frame is what the furnace cannot use.
		var bites: Array = h["bites"]
		var stay := int(ceil(bites.size()*float(found["left_kg"])/maxf(float(found["full_kg"]), 0.001) - 0.0001))
		for i in range(bites.size()):
			bites[i].visible = i < stay
	for id in hulks:
		hulks[id]["root"].visible = here.has(id) and not falling.has(id)
	sparks.emitting = cutting
	if cutting:
		sparks.global_position = tool_tip
		arc.global_position = tool_tip + Vector3.UP*0.12
	# Steady enough to read as an arc, never a strobe.
	arc.light_energy = 1.1 + 0.25*sin(tick*1e-6*7.0) if cutting else 0.0
