extends Node3D
## Furnace tender Mk I (docs/FURNACE_TENDER_MK1.md): a knee-high crawler that
## chisels rock, feeds the sun furnace and keeps its gas in a jar beside the
## hearth. Native state places it and says what it is doing; this only draws it.
const Surfaces := preload("res://earned_eye/surfaces.gd")
const RockMaterial := preload("res://earned_eye/rock_material.gd")
const HullDetail := preload("res://earned_eye/hull_detail.gd")
const HullDust := preload("res://earned_eye/hull_dust.gd")
const FLOOR_Y := -3.75
const TRACK_X := 0.142
const TrackMarks = preload("res://earned_eye/track_marks.gd")
var marks: Node3D
var home := Vector3()
const HALF := 0.150          # half the straight run of a belt
const WHEEL := 0.046
const PLATES := 26
const TURN_RATE := 1.6       # rad/s
const BLOW := 1.25           # seconds between hammer blows

var parts: Array[Node3D] = []      # in the order the arm puts them together
var bot: Node3D
var jar: Node3D
var bottle: Node3D     # Salvage Mk I: the cast one beside it
var boom: Node3D
var stones: Node3D
var gauge: MeshInstance3D
var lamp: StandardMaterial3D
var chips: GPUParticles3D
var belts: Array[MultiMesh] = []
var axles: Array[Node3D] = []
var rolled := PackedFloat32Array([0.0, 0.0])
var heading := 0.0
var placed := false
var last_tick := 0
var stone: ShaderMaterial

func _ready() -> void:
	name = "FurnaceTender"
	marks = TrackMarks.new()
	marks.setup([-TRACK_X, TRACK_X] as Array[float], 0.078, _loop()/PLATES, 230)
	add_child(marks)
	bot = Node3D.new()
	bot.name = "Crawler"
	add_child(bot)
	var paint := HullDetail._metal(Color(0.47, 0.44, 0.38), 0.25, 0.58)
	var dark := HullDetail._metal(Color(0.13, 0.135, 0.14), 0.7, 0.55)
	var steel := HullDetail._metal(Color(0.42, 0.41, 0.40), 0.9, 0.42)
	var foil := HullDetail._metal(Color(0.86, 0.66, 0.34), 1.0, 0.30)
	_running_gear(dark, steel)
	_body(paint, dark, steel, foil)
	_tray(paint, steel)
	_boom(dark, steel)
	_panel(dark, steel)
	_head(dark)
	_jar(foil, dark, steel)
	hide()

func _mesh(parent: Node3D, boxes: Array, mat: Material, bevel: float, dusty: bool = true) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for b in boxes:
		HullDetail._box(st, b[0], b[1], b[2] if b.size() > 2 else Basis.IDENTITY, bevel)
	st.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = mat
	if dusty:
		node.material_overlay = HullDust.coat(Transform3D.IDENTITY, 1.0)
	parent.add_child(node)
	return node

func _rod(parent: Node3D, a: Vector3, b: Vector3, r0: float, r1: float, mat: Material, sides: int = 14) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.bottom_radius = r0
	shape.top_radius = r1
	shape.height = a.distance_to(b)
	shape.radial_segments = sides
	shape.rings = 1
	var node := MeshInstance3D.new()
	node.mesh = shape
	node.material_override = mat
	var up := (b - a).normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	node.transform = Transform3D(Basis(side, up, side.cross(up)), (a + b)*0.5)
	parent.add_child(node)
	return node

func _group(label: String) -> Node3D:
	var node := Node3D.new()
	node.name = label
	bot.add_child(node)
	parts.append(node)
	return node

func _running_gear(dark: Material, steel: Material) -> void:
	var gear := _group("RunningGear")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	HullDetail._box(st, Vector3.ZERO, Vector3(0.078, 0.007, _loop()/PLATES*0.86), Basis.IDENTITY, 0.002)
	HullDetail._box(st, Vector3(0, 0.006, 0), Vector3(0.074, 0.008, 0.007), Basis.IDENTITY, 0.002)
	st.generate_normals()
	var plate := st.commit()
	for side in [-1.0, 1.0]:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = plate
		many.instance_count = PLATES
		belts.append(many)
		var belt := MultiMeshInstance3D.new()
		belt.multimesh = many
		belt.material_override = HullDetail.belt_steel()
		gear.add_child(belt)
		for i in range(4):
			var axle := Node3D.new()
			axle.position = Vector3(side*TRACK_X, WHEEL + 0.008, lerpf(-HALF, HALF, i/3.0))
			gear.add_child(axle)
			axles.append(axle)
			_rod(axle, Vector3(-0.026, 0, 0), Vector3(0.026, 0, 0), WHEEL - 0.009, WHEEL - 0.009, dark, 28)
			_rod(axle, Vector3(-0.029, 0, 0), Vector3(0.029, 0, 0), WHEEL - 0.017, WHEEL - 0.017, steel, 28)
			_rod(axle, Vector3(-0.0295, 0, 0), Vector3(0.0295, 0, 0), WHEEL - 0.022, WHEEL - 0.022, dark, 28)
			_rod(axle, Vector3(-0.034, 0, 0), Vector3(0.034, 0, 0), 0.010, 0.010, steel, 16)
			var spokes: Array = []
			for k in range(5):
				var out := Basis(Vector3.RIGHT, TAU*k/5.0)
				spokes.append([out*Vector3(0, 0.016, 0), Vector3(0.062, 0.022, 0.0055), out])
			_mesh(axle, spokes, steel, 0.0015, false)
		# The frame that carries the wheels, inside the belt.
		_mesh(gear, [[Vector3(side*(TRACK_X - 0.044), WHEEL + 0.012, 0), Vector3(0.014, 0.034, 0.30)]], dark, 0.004)
	_turn_belts()

static func _loop() -> float:
	return 4.0*HALF + TAU*WHEEL

func _turn_belts() -> void:
	for t in range(belts.size()):
		for i in range(PLATES):
			var s := fposmod(float(i)/PLATES*_loop() + rolled[t], _loop())
			var at := Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, 0, -HALF + s))
			var bend := PI*WHEEL
			if s >= 2.0*HALF:
				s -= 2.0*HALF
				if s < bend:
					at = Transform3D(Basis(Vector3.RIGHT, PI - s/WHEEL), Vector3(0, WHEEL*(1.0 - cos(s/WHEEL)), HALF + WHEEL*sin(s/WHEEL)))
				elif s < bend + 2.0*HALF:
					at = Transform3D(Basis.IDENTITY, Vector3(0, 2.0*WHEEL, HALF - (s - bend)))
				else:
					var a := (s - bend - 2.0*HALF)/WHEEL
					at = Transform3D(Basis(Vector3.RIGHT, -a), Vector3(0, WHEEL*(1.0 + cos(a)), -HALF - WHEEL*sin(a)))
			at.origin += Vector3(-TRACK_X if t == 0 else TRACK_X, 0.008, 0)
			belts[t].set_instance_transform(i, at)
		for i in range(4):
			axles[t*4 + i].basis = Basis(Vector3.RIGHT, -rolled[t]/WHEEL)

func _body(paint: Material, dark: Material, steel: Material, foil: Material) -> void:
	var hull := _group("Hull")
	# A tub with a sloped nose and mudguards, cut from hull plate.
	_mesh(hull, [
		[Vector3(0, 0.105, 0.0), Vector3(0.176, 0.072, 0.335)],
		[Vector3(0, 0.118, -0.180), Vector3(0.172, 0.060, 0.070), Basis(Vector3.RIGHT, 0.55)],
		[Vector3(0, 0.146, 0.0), Vector3(0.205, 0.012, 0.300)],
		[Vector3(-TRACK_X, 0.120, 0.0), Vector3(0.090, 0.007, 0.350)],
		[Vector3(TRACK_X, 0.120, 0.0), Vector3(0.090, 0.007, 0.350)],
		[Vector3(-TRACK_X, 0.111, -0.192), Vector3(0.090, 0.007, 0.050), Basis(Vector3.RIGHT, -0.5)],
		[Vector3(TRACK_X, 0.111, -0.192), Vector3(0.090, 0.007, 0.050), Basis(Vector3.RIGHT, -0.5)]], paint, 0.006)
	# Battery in salvaged foil, strapped on behind the nose.
	_mesh(hull, [[Vector3(-0.044, 0.175, -0.075), Vector3(0.078, 0.048, 0.085)]], foil, 0.010)
	_mesh(hull, [
		[Vector3(-0.044, 0.176, -0.096), Vector3(0.084, 0.053, 0.008)],
		[Vector3(-0.044, 0.176, -0.054), Vector3(0.084, 0.053, 0.008)],
		[Vector3(0.052, 0.166, -0.080), Vector3(0.070, 0.030, 0.070)],
		[Vector3(0, 0.080, 0.176), Vector3(0.120, 0.020, 0.018)],
		[Vector3(-0.035, 0.080, 0.190), Vector3(0.012, 0.030, 0.026)],
		[Vector3(0.035, 0.080, 0.190), Vector3(0.012, 0.030, 0.026)]], dark, 0.003)
	var bolts: Array = []
	for z in [-0.125, -0.045, 0.045, 0.125]:
		for x in [-0.094, 0.094]:
			bolts.append([Vector3(x, 0.154, z), Vector3(0.008, 0.006, 0.008), Basis(Vector3.UP, z*9.0)])
	_mesh(hull, bolts, steel, 0.0015)

func _tray(paint: Material, steel: Material) -> void:
	var tray := _group("Tray")
	tray.position = Vector3(0, 0.158, 0.085)
	_mesh(tray, [
		[Vector3(0, 0.006, 0), Vector3(0.230, 0.008, 0.180)],
		[Vector3(-0.119, 0.040, 0), Vector3(0.008, 0.078, 0.190), Basis(Vector3.BACK, 0.16)],
		[Vector3(0.119, 0.040, 0), Vector3(0.008, 0.078, 0.190), Basis(Vector3.BACK, -0.16)],
		[Vector3(0, 0.034, -0.092), Vector3(0.236, 0.064, 0.008)],
		[Vector3(0, 0.030, 0.094), Vector3(0.236, 0.056, 0.008), Basis(Vector3.RIGHT, 0.20)]], paint, 0.003)
	# Pressed ribs, so the thin sheet does not flap, and a worn marker stripe.
	var ribs: Array = []
	for z in [-0.066, -0.022, 0.022, 0.066]:
		ribs.append([Vector3(-0.125, 0.040, z), Vector3(0.008, 0.064, 0.010), Basis(Vector3.BACK, 0.16)])
		ribs.append([Vector3(0.125, 0.040, z), Vector3(0.008, 0.064, 0.010), Basis(Vector3.BACK, -0.16)])
	for x in [-0.075, 0.0, 0.075]:
		ribs.append([Vector3(x, 0.029, 0.099), Vector3(0.010, 0.044, 0.008), Basis(Vector3.RIGHT, 0.20)])
	_mesh(tray, ribs, paint, 0.002)
	_mesh(tray, [[Vector3(-0.0375, 0.030, 0.0995), Vector3(0.050, 0.014, 0.003), Basis(Vector3.RIGHT, 0.20)], [Vector3(0.0375, 0.030, 0.0995), Vector3(0.050, 0.014, 0.003), Basis(Vector3.RIGHT, 0.20)]], HullDetail._metal(Color(0.72, 0.30, 0.07), 0.0, 0.7), 0.001)
	_mesh(tray, [
		[Vector3(-0.126, 0.080, 0), Vector3(0.014, 0.010, 0.196)],
		[Vector3(0.126, 0.080, 0), Vector3(0.014, 0.010, 0.196)]], steel, 0.003)
	stones = Node3D.new()
	stones.name = "Load"
	tray.add_child(stones)
	stone = RockMaterial.make(Color(0.36, 0.31, 0.265), 0.45)
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x7E4D
	for i in range(24):
		var layer := i/12
		var node := MeshInstance3D.new()
		node.mesh = Surfaces.rock(i % Surfaces.KINDS, 2)
		node.material_override = stone
		var s := rng.randf_range(0.024, 0.036)
		node.basis = Basis(Vector3(rng.randf(), 1, rng.randf()).normalized(), rng.randf()*TAU).scaled(Vector3(s, s*0.85, s*1.1))
		node.position = Vector3((i % 4 - 1.5)*0.052, 0.030 + layer*0.034, (i/4 % 3 - 1)*0.054) + Vector3(rng.randf_range(-0.010, 0.010), rng.randf_range(-0.004, 0.006), rng.randf_range(-0.010, 0.010))
		stones.add_child(node)

func _boom(dark: Material, steel: Material) -> void:
	var mount := _group("Boom")
	mount.position = Vector3(0.052, 0.182, -0.105)
	_mesh(mount, [[Vector3(-0.022, 0.0, 0), Vector3(0.010, 0.052, 0.044)], [Vector3(0.022, 0.0, 0), Vector3(0.010, 0.052, 0.044)]], dark, 0.003)
	boom = Node3D.new()
	boom.name = "Hammer"
	boom.position = Vector3(0, 0.012, 0)
	mount.add_child(boom)
	_rod(boom, Vector3(-0.031, 0, 0), Vector3(0.031, 0, 0), 0.009, 0.009, steel)
	_mesh(boom, [[Vector3(0, 0.004, -0.050), Vector3(0.030, 0.026, 0.120)], [Vector3(0, -0.002, -0.118), Vector3(0.044, 0.044, 0.052)]], dark, 0.005)
	# Hammer body, then the chisel ground from hull steel.
	_rod(boom, Vector3(0, -0.004, -0.140), Vector3(0, -0.026, -0.182), 0.017, 0.013, steel)
	_rod(boom, Vector3(0, -0.026, -0.182), Vector3(0, -0.050, -0.228), 0.0085, 0.0028, steel)
	_rod(boom, Vector3(0.013, 0.022, -0.012), Vector3(0.013, 0.018, -0.105), 0.005, 0.005, steel)
	chips = GPUParticles3D.new()
	chips.name = "Chips"
	chips.amount = 18
	chips.lifetime = 2.4
	chips.emitting = false
	chips.visibility_aabb = AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2))
	var toss := ParticleProcessMaterial.new()
	toss.direction = Vector3(0, 0.8, 0.6)
	toss.spread = 38.0
	toss.initial_velocity_min = 0.05
	toss.initial_velocity_max = 0.17
	toss.gravity = Vector3(0, -0.12, 0)      # this world's own
	toss.scale_min = 0.4
	toss.scale_max = 1.2
	toss.angular_velocity_min = -160.0
	toss.angular_velocity_max = 160.0
	chips.process_material = toss
	var chip := BoxMesh.new()
	chip.size = Vector3(0.006, 0.004, 0.007)
	chip.material = stone
	chips.draw_pass_1 = chip
	chips.position = Vector3(0, -0.050, -0.228)
	boom.add_child(chips)

func _panel(dark: Material, steel: Material) -> void:
	var mast := _group("Panel")
	_rod(mast, Vector3(-0.090, 0.150, 0.170), Vector3(-0.072, 0.358, 0.150), 0.006, 0.006, steel)
	_rod(mast, Vector3(0.090, 0.150, 0.170), Vector3(0.072, 0.358, 0.150), 0.006, 0.006, steel)
	var sheet := Node3D.new()
	sheet.position = Vector3(0, 0.345, 0.115)
	sheet.rotation = Vector3(-0.42, 0, 0)
	mast.add_child(sheet)
	_mesh(sheet, [[Vector3.ZERO, Vector3(0.372, 0.010, 0.232)]], dark, 0.003)
	var cell := StandardMaterial3D.new()
	cell.albedo_color = Color(0.022, 0.034, 0.072)
	cell.metallic = 0.35
	cell.roughness = 0.16
	var cells: Array = []
	for i in range(6):
		for j in range(4):
			cells.append([Vector3((i - 2.5)*0.0595, 0.0068, (j - 1.5)*0.0545), Vector3(0.0560, 0.0030, 0.0510)])
	_mesh(sheet, cells, cell, 0.001, false)
	_mesh(sheet, [[Vector3(-0.0595, 0.0088, 0), Vector3(0.0025, 0.0012, 0.215)], [Vector3(0.0595, 0.0088, 0), Vector3(0.0025, 0.0012, 0.215)]], steel, 0.0003, false)

func _head(dark: Material) -> void:
	var head := _group("Head")
	_rod(head, Vector3(-0.055, 0.196, -0.120), Vector3(-0.055, 0.262, -0.128), 0.007, 0.006, dark)
	_mesh(head, [[Vector3(-0.055, 0.276, -0.130), Vector3(0.056, 0.034, 0.046)], [Vector3(-0.055, 0.296, -0.140), Vector3(0.060, 0.005, 0.064)]], dark, 0.004)
	_rod(head, Vector3(-0.055, 0.276, -0.150), Vector3(-0.055, 0.276, -0.164), 0.014, 0.013, dark, 20)
	lamp = StandardMaterial3D.new()
	lamp.albedo_color = Color(0.05, 0.05, 0.05)
	lamp.emission_enabled = true
	_rod(head, Vector3(-0.055, 0.276, -0.163), Vector3(-0.055, 0.276, -0.1655), 0.0095, 0.0095, lamp, 20)
	_rod(head, Vector3(-0.085, 0.158, 0.02), Vector3(-0.098, 0.44, 0.045), 0.0022, 0.0010, dark, 6)

## Where the gas waits: a hull bottle on a cradle, piped to the hearth.
func _jar(foil: Material, dark: Material, steel: Material) -> void:
	jar = Node3D.new()
	jar.name = "GasJar"
	add_child(jar)
	parts.push_front(jar)
	var flask := MeshInstance3D.new()
	var shape := CapsuleMesh.new()
	shape.radius = 0.115
	shape.height = 0.52
	shape.radial_segments = 40
	flask.mesh = shape
	flask.material_override = foil
	flask.material_overlay = HullDust.coat(Transform3D.IDENTITY, 1.0)
	flask.basis = Basis(Vector3.RIGHT, PI/2.0)
	flask.position = Vector3(0, 0.165, 0)
	jar.add_child(flask)
	bottle = Node3D.new()
	bottle.name = "CastBottle"
	jar.add_child(bottle)
	var ball := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.185
	sphere.height = 0.37
	ball.mesh = sphere
	ball.material_override = HullDetail._metal(Color(0.50, 0.49, 0.47), 0.8, 0.48)
	ball.material_overlay = HullDust.coat(Transform3D.IDENTITY, 0.0)
	ball.position = Vector3(0.36, 0.215, 0)
	bottle.add_child(ball)
	# The seam where two cast halves meet, a foot ring and the line to the old jar.
	for hoop_at in [[0.215, 0.180, 0.200], [0.030, 0.105, 0.135]]:
		var seam := MeshInstance3D.new()
		var loop := TorusMesh.new()
		loop.inner_radius = hoop_at[1]
		loop.outer_radius = hoop_at[2]
		loop.rings = 40
		loop.ring_segments = 8
		seam.mesh = loop
		seam.material_override = dark
		seam.position = Vector3(0.36, hoop_at[0], 0)
		bottle.add_child(seam)
	_rod(bottle, Vector3(0.36, 0.39, 0), Vector3(0.36, 0.445, 0), 0.024, 0.020, steel)
	_rod(bottle, Vector3(0.36, 0.430, 0), Vector3(0.02, 0.275, 0), 0.010, 0.010, steel)
	for z in [-0.12, 0.12]:
		var hoop := MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.inner_radius = 0.114
		ring.outer_radius = 0.124
		ring.rings = 40
		ring.ring_segments = 8
		hoop.mesh = ring
		hoop.material_override = steel
		hoop.basis = Basis(Vector3.RIGHT, PI/2.0)
		hoop.position = Vector3(0, 0.165, z)
		jar.add_child(hoop)
		_mesh(jar, [[Vector3(0, 0.030, z), Vector3(0.250, 0.060, 0.034)], [Vector3(-0.105, 0.080, z), Vector3(0.022, 0.070, 0.030), Basis(Vector3.BACK, 0.35)], [Vector3(0.105, 0.080, z), Vector3(0.022, 0.070, 0.030), Basis(Vector3.BACK, -0.35)]], dark, 0.005)
	_rod(jar, Vector3(0, 0.165, -0.25), Vector3(0, 0.165, -0.300), 0.022, 0.018, steel)
	_mesh(jar, [[Vector3(0, 0.200, -0.288), Vector3(0.060, 0.010, 0.010)], [Vector3(0, 0.186, -0.288), Vector3(0.010, 0.030, 0.010)]], steel, 0.002)
	# A sight glass along the side shows how full it is.
	_mesh(jar, [[Vector3(-0.112, 0.196, 0), Vector3(0.014, 0.020, 0.190)]], dark, 0.003, false)
	gauge = MeshInstance3D.new()
	var bar := BoxMesh.new()
	bar.size = Vector3(0.004, 0.009, 0.176)
	gauge.mesh = bar
	var lit := StandardMaterial3D.new()
	lit.albedo_color = Color(0.05, 0.09, 0.10)
	lit.emission_enabled = true
	lit.emission = Color(0.45, 0.85, 1.0)
	lit.emission_energy_multiplier = 0.9
	gauge.material_override = lit
	jar.add_child(gauge)

## The pipe from the valve to the hearth lies on the ground.
func _pipe(to: Vector3) -> void:
	var old := jar.get_node_or_null("Pipe")
	if old != null:
		old.free()
	var run := Node3D.new()
	run.name = "Pipe"
	jar.add_child(run)
	var from := Vector3(0, 0.165, -0.300)
	var mat := HullDetail._metal(Color(0.20, 0.20, 0.21), 0.5, 0.6)
	var last := from
	for i in range(1, 17):
		var u := i/16.0
		var p := from.bezier_interpolate(from + Vector3(0, 0, -0.14), to + Vector3(0, 0.02, 0.16), to, u)
		p.y = maxf(p.y - 0.10*sin(PI*u), 0.014)
		_rod(run, last, p, 0.010, 0.010, mat, 8)
		last = p

## info: get_tender; furnace: get_furnace; rock: native centre of its crag, or empty; tint: that crag's colour.
func sync(info: Dictionary, furnace: Dictionary, job: Dictionary, rock: PackedFloat64Array, tint: Color, tick: int) -> void:
	var delta := clampf((tick - last_tick)*1e-6, 0.0, 30.0)
	last_tick = tick
	var building := String(job.get("kind", "")) == "furnace_tender"
	visible = bool(info.get("built", false)) or building
	if not visible:
		placed = false
		return
	var h := _scene(furnace["hearth"])
	var d := _scene(furnace["dish"])
	var out := Vector3(d.x - h.x, 0, d.z - h.z).normalized()
	var dock := h + out*0.62
	var beside := h + out*0.40 + out.cross(Vector3.UP)*0.80
	if not jar.position.is_equal_approx(beside):
		jar.position = beside
		jar.basis = Basis.looking_at(Vector3(h.x - beside.x, 0, h.z - beside.z).normalized().rotated(Vector3.UP, 0.75), Vector3.UP)
		_pipe(jar.transform.affine_inverse()*(h + (beside - h).normalized()*0.30 + Vector3.UP*0.06))
	var share := 1.0 if not building else clampf(1.0 - float(job["remaining_s"])/maxf(float(info["build_seconds"]), 0.001), 0.0, 1.0)
	for i in range(parts.size()):
		parts[i].visible = share >= float(i + 1)/(parts.size() + 1)
	bottle.visible = float(info["jar_max_kg"]) > 5.0 and jar.visible
	var full := clampf(float(info.get("jar_kg", 0.0))/float(info["jar_max_kg"]), 0.0, 1.0)
	gauge.visible = full > 0.004
	gauge.scale = Vector3(1, 1, maxf(full, 0.004))
	gauge.position = Vector3(-0.120, 0.196, 0.088*(1.0 - full))
	var state := String(info.get("state", "docked"))
	var at := _scene(info["position"]) if info.has("position") else dock
	var step := at - bot.position
	var aim := heading
	if state == "chiselling" and rock.size() == 3:
		aim = _facing(_scene(rock) - at, heading)
	elif state == "docked" or state == "serving":
		aim = _facing(h - at, heading) if state == "serving" else _facing(out, heading)
	elif step.length() > 0.0005:
		aim = _facing(step, heading)
	if info.has("held_heading_deg"):
		aim = -deg_to_rad(float(info["held_heading_deg"]))
	var skipped := not placed or step.length() > 1.5
	if skipped:
		heading = aim
		placed = true
	else:
		var turn := clampf(angle_difference(heading, aim), -TURN_RATE*delta, TURN_RATE*delta)
		heading = wrapf(heading + turn, -PI, PI)
		var ahead := step.dot(Vector3(-sin(heading), 0, -cos(heading)))
		if absf(turn) + absf(ahead) > 0.00001:
			rolled[0] += ahead - turn*TRACK_X
			rolled[1] += ahead + turn*TRACK_X
			_turn_belts()
	stone.set_shader_parameter("base_color", tint)
	bot.position = at
	if building:
		marks.follow(Transform3D(), false)
	else:
		if skipped:
			# It drove on unseen, or this is another save: draw the road it uses.
			if not home.is_equal_approx(dock):
				marks.clear()
			home = dock
			marks.follow(Transform3D(), false)
			if state != "docked" or float(info.get("jar_kg", 0.0)) > 0.0:
				var way: PackedFloat64Array = info["route"]
				marks.wear(PackedVector2Array([Vector2(way[1], -way[0]), Vector2(way[3], -way[2]), Vector2(way[5], -way[4])]), FLOOR_Y)
		marks.follow(Transform3D(Basis(Vector3.UP, heading), at), true)
	bot.rotation = Vector3(0, heading, 0)
	var loaded := int(ceilf(stones.get_child_count()*float(info.get("cargo_kg", 0.0))/float(info["cargo_max_kg"]) - 0.001))
	for i in range(stones.get_child_count()):
		stones.get_child(i).visible = i < loaded
	# Raised for the road; at the rock it lifts slowly and falls hard.
	var hammering := state == "chiselling"
	var beat := fposmod(tick*1e-6, BLOW)/BLOW
	boom.rotation.x = (lerpf(0.0, 0.42, smoothstep(0.0, 0.80, beat)) if beat < 0.86 else lerpf(0.42, 0.0, (beat - 0.86)/0.14)) if hammering else 0.62
	chips.emitting = hammering
	var glow := Color(1.0, 0.62, 0.22) if hammering or state == "serving" else Color(0.55, 0.90, 1.0)
	lamp.emission = glow
	lamp.emission_energy_multiplier = 2.6 if bool(info.get("working", false)) else 0.35

static func _scene(native: Variant) -> Vector3:
	return Vector3(native[1], FLOOR_Y, -native[0])

static func _facing(way: Vector3, otherwise: float) -> float:
	return atan2(-way.x, -way.z) if Vector2(way.x, way.z).length() > 0.0005 else otherwise
