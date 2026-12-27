extends RefCounted
## Models of everything the probe can carry, for the pictures in the hold: the rock
## itself, and what the fixture made of it. Each is about one unit across and stands
## on y = 0. Illustrations only; amounts and readings never come from here.
const SampleLook = preload("res://earned_eye/sample_look.gd")

## What a clean piece of each metal looks like.
const METALS := {"titanium": Color(0.60, 0.61, 0.63), "manganese": Color(0.52, 0.47, 0.47), "iron": Color(0.50, 0.50, 0.51), "nickel": Color(0.70, 0.66, 0.58), "copper": Color(0.86, 0.45, 0.28), "zinc": Color(0.62, 0.68, 0.74)}
const PLAIN_METAL := Color(0.58, 0.59, 0.60)
## The forms the catalog speaks of, as shapes.
const FORMS := {"Fragments": "rubble", "Fine fraction": "dust", "Coarse fraction": "rubble", "Fine coupon": "coupon", "Coarse coupon": "coupon", "Cast": "cast", "Refined feed": "ingot",
	"Residue": "slag", "Tray": "tray", "Electrical part": "coil", "Collector": "solar"}

static func metal(colour: Color, rough := 0.32) -> StandardMaterial3D:
	return _worn(colour, 0.95, rough)

## The scratches are one square picture; laid this way its edge falls outside the model.
static func _worn(colour: Color, metallic: float, rough: float, brushed := true) -> StandardMaterial3D:
	var m := SampleLook.worn(colour, metallic, rough, brushed)
	m.uv1_scale = Vector3.ONE*0.72
	m.uv1_offset = Vector3.ONE*0.5
	return m

static func build(form: String, lot: String, metal_name := "") -> Node3D:
	var top := Node3D.new()
	var shine: Color = METALS.get(metal_name, PLAIN_METAL)
	match form:
		"heap": _heap(top, lot, 26, 0.17, 0.62)
		"rubble": _in_pot(top, lot, 0.13)
		"dust": _dust(top, lot)
		"ingot": _ingot(top, shine)
		"cast": _cast(top, shine)
		"coupon": _coupon(top, lot)
		"slag": _slag(top, lot)
		"tray": _tray(top, shine)
		"coil": _coil(top, shine)
		"bead": _bead(top)
		"solar": _solar(top)
		"cell": _cell(top)
		"gas": _bottle(top)
		"scrap": _scrap(top)
		"bit": _bit(top, lot)
		_: _rock(top, lot)
	return top

static func _put(top: Node3D, mesh: Mesh, m: Material, at: Vector3, turned := Vector3.ZERO, grown := Vector3.ONE) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = m
	part.position = at
	part.rotation = turned
	part.scale = grown
	top.add_child(part)
	return part

static func _rock(top: Node3D, lot: String) -> void:
	var mesh := SampleLook.mesh_of(lot, 3)
	var half := SampleLook.size_of(lot, 0.56)
	_put(top, mesh, SampleLook.material_of(lot), Vector3(0, -SampleLook.lowest(mesh)*half.y, 0), Vector3(0, 0.7, 0), half)

static func _stones(top: Node3D, lot: String, count: int, size: float, reach: float, base_y: float, steep: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SampleLook.source_of(lot).hash()
	var m := SampleLook.material_of(lot)
	m.set_shader_parameter("size", 14.0)
	for i in count:
		# From the rim inward and up, so the heap closes at the top.
		var share := float(i)/float(count)
		var r := reach*sqrt(1.0 - share)
		var a := i*2.39996 + rng.randf_range(-0.2, 0.2)
		var s := size*rng.randf_range(0.75, 1.25)
		_put(top, SampleLook.Surfaces.rock(rng.randi() % SampleLook.Surfaces.KINDS, 1), m, Vector3(cos(a)*r, base_y + s*0.55 + (reach - r)*steep, sin(a)*r), Vector3(rng.randf()*TAU, rng.randf()*TAU, rng.randf()*TAU), Vector3.ONE*s)

static func _heap(top: Node3D, lot: String, count: int, size: float, reach: float) -> void:
	_stones(top, lot, count, size, reach, 0.0, 0.72)
	var core := SphereMesh.new()
	_put(top, core, SampleLook.material_of(lot), Vector3(0, 0, 0), Vector3.ZERO, Vector3(reach*1.7, reach*1.1, reach*1.7))

static func _dish(top: Node3D) -> void:
	_put(top, SampleLook.pot(0.52, 0.58, 0.0, 0.06, 0.24), metal(Color(0.40, 0.42, 0.44), 0.42), Vector3.ZERO)

static func _in_pot(top: Node3D, lot: String, size: float) -> void:
	_dish(top)
	_stones(top, lot, 24, size, 0.40, 0.08, 0.55)

static func _dust(top: Node3D, lot: String) -> void:
	_dish(top)
	var m := SampleLook.material_of(lot)
	m.set_shader_parameter("size", 26.0)
	_put(top, SphereMesh.new(), m, Vector3(0, 0.09, 0), Vector3.ZERO, Vector3(0.98, 0.42, 0.98))
	_stones(top, lot, 16, 0.028, 0.44, 0.12, 0.30)

## A bar with sloping sides, as it comes out of its mould.
static func _bar(low: Vector2, high: Vector2, tall: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var ring := func(half: Vector2, y: float) -> Array: return [Vector3(-half.x, y, -half.y), Vector3(half.x, y, -half.y), Vector3(half.x, y, half.y), Vector3(-half.x, y, half.y)]
	var rows: Array = [ring.call(low - Vector2.ONE*0.02, 0.0), ring.call(low, 0.02), ring.call(high, tall - 0.03), ring.call(high - Vector2.ONE*0.03, tall), ring.call(high - Vector2.ONE*0.09, tall), ring.call(high - Vector2.ONE*0.11, tall - 0.025)]
	for k in rows.size() - 1:
		for i in 4:
			var j := (i + 1) % 4
			for p: Vector3 in [rows[k][i], rows[k + 1][i], rows[k + 1][j], rows[k][i], rows[k + 1][j], rows[k][j]]:
				tool.add_vertex(p)
	var lid: Array = rows[-1]
	for p: Vector3 in [lid[0], lid[3], lid[2], lid[0], lid[2], lid[1]]:
		tool.add_vertex(p)
	tool.generate_normals()
	return tool.commit()

static func _ingot(top: Node3D, shine: Color) -> void:
	var m := metal(shine)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var bar := _bar(Vector2(0.50, 0.25), Vector2(0.42, 0.18), 0.26)
	_put(top, bar, m, Vector3(0, 0, -0.27), Vector3(0, 0.04, 0))
	_put(top, bar, m, Vector3(0.02, 0, 0.27), Vector3(0, -0.05, 0))
	_put(top, bar, m, Vector3(-0.02, 0.265, 0.0), Vector3(0, 0.10, 0))

static func _cast(top: Node3D, shine: Color) -> void:
	var m := metal(shine.darkened(0.12), 0.45)
	var disc := CylinderMesh.new()
	disc.top_radius = 0.50
	disc.bottom_radius = 0.53
	disc.height = 0.20
	disc.radial_segments = 64
	_put(top, disc, m, Vector3(0, 0.10, 0))
	var lip := TorusMesh.new()
	lip.inner_radius = 0.42
	lip.outer_radius = 0.50
	lip.rings = 64
	_put(top, lip, m, Vector3(0, 0.20, 0))

static func _coupon(top: Node3D, lot: String) -> void:
	var m := SampleLook.material_of(lot)
	m.set_shader_parameter("smooth_cut", 1.0)
	var disc := CylinderMesh.new()
	disc.top_radius = 0.42
	disc.bottom_radius = 0.42
	disc.height = 0.20
	disc.radial_segments = 48
	_put(top, disc, m, Vector3(0, 0.10, 0))
	_put(top, disc, m, Vector3(0.10, 0.28, 0.02), Vector3(0.10, 0.4, -0.06))

static func _slag(top: Node3D, lot: String) -> void:
	var m := SampleLook.material_of(lot)
	var look := SampleLook.look_of(lot)
	m.set_shader_parameter("base_color", Color(look["base"]).darkened(0.55))
	m.set_shader_parameter("second_color", Color(0.10, 0.09, 0.09))
	m.set_shader_parameter("gloss", 0.95)
	m.set_shader_parameter("smooth_cut", 0.7)
	_dish(top)
	_put(top, SphereMesh.new(), m, Vector3(0, 0.13, 0), Vector3.ZERO, Vector3(0.96, 0.20, 0.96))
	for p in [Vector3(0.18, 0.20, 0.10), Vector3(-0.16, 0.21, -0.12)]:
		_put(top, SphereMesh.new(), m, p, Vector3.ZERO, Vector3(0.40, 0.16, 0.34))

static func _tray(top: Node3D, shine: Color) -> void:
	var m := metal(shine, 0.38)
	_put(top, SampleLook.block(Vector3(1.10, 0.05, 0.74)), m, Vector3(0, 0.025, 0))
	for x in [-0.53, 0.53]:
		_put(top, SampleLook.block(Vector3(0.05, 0.26, 0.74)), m, Vector3(x, 0.13, 0))
	for z in [-0.35, 0.35]:
		_put(top, SampleLook.block(Vector3(1.10, 0.26, 0.05)), m, Vector3(0, 0.13, z))
	_put(top, SampleLook.block(Vector3(0.04, 0.18, 0.66)), m, Vector3(0.12, 0.10, 0))

static func _coil(top: Node3D, shine: Color) -> void:
	var wire := metal(shine, 0.24)
	var ends := _worn(Color(0.16, 0.18, 0.20), 0.1, 0.6)
	var core := CylinderMesh.new()
	core.top_radius = 0.26
	core.bottom_radius = 0.26
	core.height = 0.62
	_put(top, core, ends, Vector3(0, 0.36, 0))
	for y in [0.04, 0.68]:
		var plate := CylinderMesh.new()
		plate.top_radius = 0.46
		plate.bottom_radius = 0.46
		plate.height = 0.07
		plate.radial_segments = 64
		_put(top, plate, ends, Vector3(0, y, 0))
	var loop := TorusMesh.new()
	loop.inner_radius = 0.325
	loop.outer_radius = 0.395
	loop.rings = 64
	loop.ring_segments = 12
	for i in 8:
		_put(top, loop, wire, Vector3(0, 0.115 + i*0.070, 0), Vector3(0.03, i*1.3, 0.0))
	var lead := CylinderMesh.new()
	lead.top_radius = 0.034
	lead.bottom_radius = 0.034
	lead.height = 0.40
	_put(top, lead, wire, Vector3(0.44, 0.16, 0.20), Vector3(0.9, 0.0, -0.9))

static func _bead(top: Node3D) -> void:
	var clay := _worn(Color(0.86, 0.84, 0.79), 0.0, 0.30, false)
	for i in 4:
		var ring := CylinderMesh.new()
		ring.top_radius = 0.34 - 0.03*(i % 2)
		ring.bottom_radius = 0.44 - 0.03*(i % 2)
		ring.height = 0.16
		ring.radial_segments = 48
		_put(top, ring, clay, Vector3(0, 0.08 + i*0.165, 0))
	var pin := CylinderMesh.new()
	pin.top_radius = 0.09
	pin.bottom_radius = 0.09
	pin.height = 0.92
	_put(top, pin, metal(PLAIN_METAL), Vector3(0, 0.46, 0))

static func _solar(top: Node3D) -> void:
	var frame := metal(Color(0.56, 0.58, 0.60), 0.40)
	var glass := _worn(Color(0.035, 0.075, 0.19), 0.55, 0.12)
	var lines := metal(Color(0.75, 0.75, 0.72), 0.30)
	var tilt := Node3D.new()
	tilt.rotation.x = 0.62
	tilt.position = Vector3(0, 0.33, 0)
	top.add_child(tilt)
	_put(tilt, SampleLook.block(Vector3(1.16, 0.06, 0.88)), frame, Vector3.ZERO)
	for x in 4:
		for z in 3:
			_put(tilt, SampleLook.block(Vector3(0.26, 0.02, 0.26)), glass, Vector3(-0.405 + x*0.27, 0.035, -0.27 + z*0.27))
	for x in 4:
		_put(tilt, SampleLook.block(Vector3(0.012, 0.012, 0.82)), lines, Vector3(-0.405 + x*0.27, 0.046, 0))
	_put(top, SampleLook.block(Vector3(0.08, 0.34, 0.08)), frame, Vector3(0, 0.15, -0.12))
	_put(top, SampleLook.block(Vector3(0.50, 0.05, 0.40)), frame, Vector3(0, 0.025, -0.10))

static func _cell(top: Node3D) -> void:
	var can := metal(Color(0.62, 0.64, 0.66), 0.30)
	var wrap := _worn(Color(0.13, 0.22, 0.27), 0.2, 0.45)
	var body := CylinderMesh.new()
	body.top_radius = 0.29
	body.bottom_radius = 0.29
	body.height = 0.92
	body.radial_segments = 48
	_put(top, body, can, Vector3(0, 0.46, 0))
	var sleeve := body.duplicate() as CylinderMesh
	sleeve.top_radius = 0.30
	sleeve.bottom_radius = 0.30
	sleeve.height = 0.60
	_put(top, sleeve, wrap, Vector3(0, 0.42, 0))
	var nub := body.duplicate() as CylinderMesh
	nub.top_radius = 0.10
	nub.bottom_radius = 0.11
	nub.height = 0.08
	_put(top, nub, metal(METALS["copper"]), Vector3(0, 0.96, 0))

static func _bottle(top: Node3D) -> void:
	var skin := metal(Color(0.72, 0.74, 0.75), 0.26)
	var body := CapsuleMesh.new()
	body.radius = 0.33
	body.height = 0.98
	body.radial_segments = 48
	_put(top, body, skin, Vector3(0, 0.52, 0))
	var band := TorusMesh.new()
	band.inner_radius = 0.32
	band.outer_radius = 0.355
	band.rings = 48
	for y in [0.34, 0.70]:
		_put(top, band, _worn(Color(0.16, 0.18, 0.20), 0.3, 0.5), Vector3(0, y, 0))
	var neck := CylinderMesh.new()
	neck.top_radius = 0.07
	neck.bottom_radius = 0.09
	neck.height = 0.16
	_put(top, neck, metal(METALS["copper"]), Vector3(0, 1.07, 0))
	var tap := CylinderMesh.new()
	tap.top_radius = 0.13
	tap.bottom_radius = 0.13
	tap.height = 0.04
	_put(top, tap, _worn(Color(0.55, 0.20, 0.13), 0.2, 0.5), Vector3(0, 1.17, 0))

static func _scrap(top: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 15:
		var long := rng.randf_range(0.30, 0.72)
		var m := metal([Color(0.55, 0.57, 0.58), Color(0.38, 0.39, 0.40), Color(0.60, 0.52, 0.42)][i % 3], rng.randf_range(0.3, 0.6))
		_put(top, SampleLook.block(Vector3(long, rng.randf_range(0.03, 0.05), rng.randf_range(0.10, 0.28))), m, Vector3(rng.randf_range(-0.22, 0.22), 0.05 + i*0.030, rng.randf_range(-0.20, 0.20)), Vector3(rng.randf_range(-0.35, 0.35), rng.randf()*TAU, rng.randf_range(-0.30, 0.30)))

static func _bit(top: Node3D, lot: String) -> void:
	var steel := metal(Color(0.46, 0.48, 0.50), 0.36)
	var shank := CylinderMesh.new()
	shank.top_radius = 0.15
	shank.bottom_radius = 0.17
	shank.height = 0.46
	_put(top, shank, steel, Vector3(0, 0.92, 0))
	var body := CylinderMesh.new()
	body.top_radius = 0.30
	body.bottom_radius = 0.36
	body.height = 0.38
	body.radial_segments = 48
	_put(top, body, steel, Vector3(0, 0.52, 0))
	var stone := SampleLook.material_of(lot)
	stone.set_shader_parameter("smooth_cut", 0.6)
	# Three cutting wheels set with teeth of the hard rock.
	for i in 3:
		var a := TAU*i/3.0
		var arm := Node3D.new()
		arm.rotation.y = a
		top.add_child(arm)
		var cone := CylinderMesh.new()
		cone.top_radius = 0.20
		cone.bottom_radius = 0.05
		cone.height = 0.30
		_put(arm, cone, steel, Vector3(0.17, 0.22, 0), Vector3(0, 0, -0.75))
		for k in 9:
			var b := TAU*k/9.0
			_put(arm, SampleLook.Surfaces.rock(k % SampleLook.Surfaces.KINDS, 1), stone, Vector3(0.17, 0.22, 0) + Basis(Vector3.BACK, -0.75)*Vector3(cos(b)*0.17, 0.06, sin(b)*0.17), Vector3(b, b, 0), Vector3.ONE*0.062)
