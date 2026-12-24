extends Node3D
## Built detail over the wreck's plain core: corner extrusions, a crinkled
## foil blanket, a finned radiator, a top hatch with rails, a broken mast,
## and the ground drive's two tracks once that drive is fitted.
## Presentation only. Nothing here collides, and nothing passes the native
## hull's front or its underside except the tracks, which stand on the ground
## the native drive already rolls on.
const X0 := -0.77
const X1 := 0.875
const Y0 := -0.77
const Y1 := 0.77
const Z0 := -0.987
const Z1 := 0.987
const TRACK_X := [-0.50, 0.605]  # track centres, port and starboard
const TRACK_HALF := 0.80         # length between the end wheels, halved
const TRACK_RADIUS := 0.098
const TRACK_PLATES := 46
const GROUND := -1.0             # ground below the hull's centre

var tracks: Node3D
var plates: Array[MultiMesh] = []
var wheels: Array[Node3D] = []
var rolled := [0.0, 0.0]
var last_place := Transform3D.IDENTITY
var placed_once := false

func mount(wreck: Node3D) -> void:
	name = "HullDetail"
	wreck.add_child(self)
	# Built in scene axes about the hull's centre, whatever way the model was authored.
	transform = wreck.transform.affine_inverse()
	_frame()
	_blanket()
	_radiator()
	_roof()
	_tracks()

static func _metal(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	return m

# One mesh from many boxes: [centre, size, optional basis].
func _boxes(label: String, parts: Array, mat: Material, bevel: float = 0.006) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for part in parts:
		_box(st, part[0], part[1], part[2] if part.size() > 2 else Basis.IDENTITY, bevel)
	st.generate_normals()
	return _add(label, st.commit(), mat)

func _add(label: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.material_override = mat
	add_child(node)
	return node

# A box with its twelve edges cut, so each one catches a line of light.
static func _box(st: SurfaceTool, at: Vector3, size: Vector3, turn: Basis, bevel: float) -> void:
	var h := size*0.5
	var b := minf(bevel, minf(h.x, minf(h.y, h.z))*0.6)
	var points := PackedVector3Array()
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				points.append_array([Vector3(sx*h.x, sy*(h.y - b), sz*(h.z - b)), Vector3(sx*(h.x - b), sy*h.y, sz*(h.z - b)), Vector3(sx*(h.x - b), sy*(h.y - b), sz*h.z)])
	var face := func(ids: Array) -> void:
		var mid := Vector3.ZERO
		for i in ids:
			mid += points[i]/ids.size()
		for k in range(1, ids.size() - 1):
			var a: Vector3 = points[ids[0]]
			var c: Vector3 = points[ids[k]]
			var d: Vector3 = points[ids[k + 1]]
			if (c - a).cross(d - a).dot(mid) > 0.0:
				var swap := c
				c = d
				d = swap
			for v in [a, c, d]:
				st.add_vertex(at + turn*v)
	var id := func(sx: int, sy: int, sz: int, k: int) -> int:
		return (sx*4 + sy*2 + sz)*3 + k
	for s in [0, 1]:
		face.call([id.call(s, 0, 0, 0), id.call(s, 1, 0, 0), id.call(s, 1, 1, 0), id.call(s, 0, 1, 0)])
		face.call([id.call(0, s, 0, 1), id.call(1, s, 0, 1), id.call(1, s, 1, 1), id.call(0, s, 1, 1)])
		face.call([id.call(0, 0, s, 2), id.call(1, 0, s, 2), id.call(1, 1, s, 2), id.call(0, 1, s, 2)])
		for t in [0, 1]:
			face.call([id.call(s, t, 0, 0), id.call(s, t, 1, 0), id.call(s, t, 1, 1), id.call(s, t, 0, 1)])
			face.call([id.call(s, 0, t, 0), id.call(s, 1, t, 0), id.call(s, 1, t, 2), id.call(s, 0, t, 2)])
			face.call([id.call(0, s, t, 1), id.call(1, s, t, 1), id.call(1, s, t, 2), id.call(0, s, t, 2)])
			for u in [0, 1]:
				face.call([id.call(s, t, u, 0), id.call(s, t, u, 1), id.call(s, t, u, 2)])

func _frame() -> void:
	var rails: Array = []
	var fittings: Array = []
	var bolts: Array = []
	var mid := Vector3((X0 + X1)*0.5, 0.0, 0.0)
	var span := Vector3(X1 - X0, Y1 - Y0, Z1 - Z0)
	var w := 0.052
	for a in [-1.0, 1.0]:
		for b in [-1.0, 1.0]:
			rails.append([mid + Vector3(0, a*(span.y - w)*0.5, b*(span.z - w)*0.5) + Vector3(0, a, b)*0.009, Vector3(span.x - 0.14, w, w)])
			rails.append([mid + Vector3(a*(span.x - w)*0.5, 0, b*(span.z - w)*0.5) + Vector3(a, 0, b)*0.009, Vector3(w, span.y - 0.14, w)])
			rails.append([mid + Vector3(a*(span.x - w)*0.5, b*(span.y - w)*0.5, 0) + Vector3(a, b, 0)*0.009, Vector3(w, w, span.z - 0.14)])
			for c in [-1.0, 1.0]:
				var corner := mid + Vector3(a*(span.x - 0.10)*0.5, b*(span.y - 0.10)*0.5, c*(span.z - 0.10)*0.5) + Vector3(a, b, c)*0.014
				fittings.append([corner, Vector3.ONE*0.10])
				bolts.append([corner + Vector3(a*0.052, 0, 0), Vector3(0.010, 0.034, 0.034)])
				bolts.append([corner + Vector3(0, 0, c*0.052), Vector3(0.034, 0.034, 0.010)])
	_boxes("HullRails", rails, _metal(Color(0.33, 0.335, 0.34), 0.85, 0.42), 0.010)
	_boxes("HullFittings", fittings, _metal(Color(0.20, 0.205, 0.215), 0.8, 0.5), 0.016)
	_boxes("HullBolts", bolts, _metal(Color(0.52, 0.44, 0.33), 0.9, 0.35), 0.004)

# Foil insulation quilted over the lower starboard side, torn at one corner.
func _blanket() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 0xB1A7
	noise.frequency = 3.6
	noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	noise.fractal_octaves = 3
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var columns := 150
	var rows := 56
	var at := func(i: int, j: int) -> Vector3:
		var z := lerpf(Z0 + 0.07, Z1 - 0.07, float(i)/columns)
		var y := lerpf(Y0 + 0.07, -0.08, float(j)/rows)
		var quilt := pow(absf(sin(z*PI/0.31))*absf(sin((y - Y0)*PI/0.31)), 0.4)
		var edge := minf(minf(i, columns - i), minf(j, rows - j))/5.0
		return Vector3(X1 + 0.004 + minf(edge, 1.0)*(0.012 + 0.030*quilt*(0.45 + 0.75*noise.get_noise_2d(z, y))), y, z)
	for i in range(columns):
		for j in range(rows):
			var torn := Vector2(float(i)/columns - 1.0, float(j)/rows - 1.0).length() + 0.10*noise.get_noise_2d(i*0.03, j*0.07 + 4.0) < 0.27
			if torn:
				continue
			for v in [at.call(i, j), at.call(i + 1, j + 1), at.call(i, j + 1), at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1)]:
				st.add_vertex(v)
	st.generate_normals()
	var foil := _metal(Color(0.60, 0.50, 0.36), 0.80, 0.34)
	foil.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add("HullBlanket", st.commit(), foil)

func _radiator() -> void:
	var fins: Array = []
	for i in range(23):
		var z := lerpf(-0.70, 0.42, i/22.0)
		# Three fins took a knock in the landing.
		var bent := 0.45 if i in [15, 16] else 0.22 if i == 17 else 0.0
		fins.append([Vector3(X1 + 0.030, 0.33, z), Vector3(0.050, 0.56, 0.007), Basis(Vector3.UP, bent)])
	_boxes("HullRadiatorFins", fins, _metal(Color(0.62, 0.63, 0.64), 0.8, 0.36), 0.002)
	_boxes("HullRadiatorFrame", [
		[Vector3(X1 + 0.028, 0.63, -0.14), Vector3(0.062, 0.034, 1.22)], [Vector3(X1 + 0.028, 0.03, -0.14), Vector3(0.062, 0.034, 1.22)],
		[Vector3(X1 + 0.028, 0.33, -0.74), Vector3(0.062, 0.62, 0.030)], [Vector3(X1 + 0.028, 0.33, 0.46), Vector3(0.062, 0.62, 0.030)],
		[Vector3(X1 + 0.004, 0.33, -0.14), Vector3(0.010, 0.60, 1.18)]], _metal(Color(0.16, 0.165, 0.175), 0.7, 0.5))
	# Coolant lines from the radiator over the rear edge.
	var pipes: Array = []
	for k in [0.0, 0.055]:
		pipes.append([Vector3(X1 + 0.026, 0.56 - k*2.0, 0.70), Vector3(0.026, 0.026, 0.46)])
		pipes.append([Vector3(X1 + 0.026, 0.37 - k*1.0, 0.92 - k), Vector3(0.026, 0.40 - k*2.0, 0.026)])
	_boxes("HullCoolantLines", pipes, _metal(Color(0.58, 0.36, 0.22), 0.9, 0.35), 0.010)

func _roof() -> void:
	_boxes("HullHatch", [[Vector3(0.50, Y1 + 0.016, 0.50), Vector3(0.50, 0.032, 0.62)], [Vector3(0.50, Y1 + 0.040, 0.50), Vector3(0.40, 0.020, 0.52)],
		[Vector3(0.50, Y1 + 0.030, -0.62), Vector3(0.44, 0.060, 0.40)], [Vector3(-0.42, Y1 + 0.022, 0.62), Vector3(0.40, 0.044, 0.34)]], _metal(Color(0.27, 0.275, 0.285), 0.75, 0.48), 0.012)
	var rails: Array = []
	for x in [0.20, 0.80]:
		rails.append([Vector3(x, Y1 + 0.085, 0.50), Vector3(0.022, 0.022, 0.62)])
		for z in [0.22, 0.50, 0.78]:
			rails.append([Vector3(x, Y1 + 0.045, z), Vector3(0.018, 0.085, 0.018)])
	for k in range(5):
		rails.append([Vector3(0.36 + 0.07*k, Y1 + 0.066, -0.62), Vector3(0.012, 0.022, 0.34)])
	# The mast that sheared in the crash: a stub and a leaning, bent remnant.
	rails.append([Vector3(-0.42, Y1 + 0.11, 0.62), Vector3(0.046, 0.16, 0.046)])
	rails.append([Vector3(-0.47, Y1 + 0.28, 0.67), Vector3(0.022, 0.26, 0.022), Basis(Vector3(1, 0, 1).normalized(), 0.42)])
	_boxes("HullRoofRails", rails, _metal(Color(0.50, 0.44, 0.35), 0.85, 0.4), 0.005)

# ---- tracks ----------------------------------------------------------------

func _tracks() -> void:
	tracks = Node3D.new()
	tracks.name = "DriveTracks"
	add_child(tracks)
	var dark := _metal(Color(0.12, 0.125, 0.13), 0.75, 0.55)
	var steel := _metal(Color(0.34, 0.33, 0.32), 0.85, 0.45)
	var beams: Array = []
	for x in TRACK_X:
		beams.append([Vector3(x, Y0 - 0.055, 0.0), Vector3(0.10, 0.11, 1.30)])
		beams.append([Vector3(x, Y0 - 0.015, 0.0), Vector3(0.30, 0.03, 1.10)])
	var frame := _boxes("DriveBeams", beams, dark, 0.012)
	remove_child(frame)
	tracks.add_child(frame)
	var plate := SurfaceTool.new()
	plate.begin(Mesh.PRIMITIVE_TRIANGLES)
	plate.set_smooth_group(-1)
	var pitch := _loop_length()/TRACK_PLATES
	_box(plate, Vector3.ZERO, Vector3(0.25, 0.012, pitch*0.88), Basis.IDENTITY, 0.004)
	_box(plate, Vector3(0, 0.010, 0), Vector3(0.23, 0.014, 0.014), Basis.IDENTITY, 0.004)
	plate.generate_normals()
	var plate_mesh := plate.commit()
	var wheel := CylinderMesh.new()
	wheel.top_radius = TRACK_RADIUS - 0.022
	wheel.bottom_radius = wheel.top_radius
	wheel.height = 0.16
	wheel.radial_segments = 20
	var hub := SurfaceTool.new()
	hub.begin(Mesh.PRIMITIVE_TRIANGLES)
	hub.set_smooth_group(-1)
	for k in range(5):
		_box(hub, Basis(Vector3.RIGHT, TAU*k/5.0)*Vector3(0, 0.044, 0), Vector3(0.175, 0.016, 0.016), Basis.IDENTITY, 0.003)
	hub.generate_normals()
	var hub_mesh := hub.commit()
	for x in TRACK_X:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = plate_mesh
		many.instance_count = TRACK_PLATES
		plates.append(many)
		var belt := MultiMeshInstance3D.new()
		belt.name = "TrackBelt"
		belt.multimesh = many
		belt.material_override = steel
		tracks.add_child(belt)
		for i in range(6):
			var axle := Node3D.new()
			axle.position = Vector3(x, GROUND + TRACK_RADIUS + 0.004, lerpf(-TRACK_HALF, TRACK_HALF, i/5.0))
			tracks.add_child(axle)
			wheels.append(axle)
			for part in [[wheel, Basis(Vector3.BACK, PI/2.0), dark], [hub_mesh, Basis.IDENTITY, steel]]:
				var node := MeshInstance3D.new()
				node.mesh = part[0]
				node.basis = part[1]
				node.material_override = part[2]
				axle.add_child(node)
	_turn_tracks()
	tracks.hide()

static func _loop_length() -> float:
	return 4.0*TRACK_HALF + TAU*TRACK_RADIUS

## Position and pitch of a point `s` metres round the belt, from the bottom
## front, running backwards along the ground.
static func belt_point(s: float) -> Transform3D:
	s = fposmod(s, _loop_length())
	var flat := 2.0*TRACK_HALF
	var bend := PI*TRACK_RADIUS
	var middle := GROUND + TRACK_RADIUS + 0.004
	if s < flat:
		return Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, middle - TRACK_RADIUS, -TRACK_HALF + s))
	s -= flat
	if s < bend:
		var a := s/TRACK_RADIUS
		return Transform3D(Basis(Vector3.RIGHT, PI - a), Vector3(0, middle - TRACK_RADIUS*cos(a), TRACK_HALF + TRACK_RADIUS*sin(a)))
	s -= bend
	if s < flat:
		return Transform3D(Basis.IDENTITY, Vector3(0, middle + TRACK_RADIUS, TRACK_HALF - s))
	var a := (s - flat)/TRACK_RADIUS
	return Transform3D(Basis(Vector3.RIGHT, -a), Vector3(0, middle + TRACK_RADIUS*cos(a), -TRACK_HALF - TRACK_RADIUS*sin(a)))

func _turn_tracks() -> void:
	for t in range(plates.size()):
		for i in range(TRACK_PLATES):
			var at := belt_point(float(i)/TRACK_PLATES*_loop_length() + rolled[t])
			at.origin.x = TRACK_X[t]
			plates[t].set_instance_transform(i, at)
		for i in range(6):
			wheels[t*6 + i].basis = Basis(Vector3.RIGHT, -rolled[t]/TRACK_RADIUS)

## Fits or removes the tracks with the native drive's own receipt.
func fit_drive(fitted: bool) -> void:
	tracks.visible = fitted

## Rolls each belt by the ground its own side covered, so a turn on the spot
## runs them in opposite directions. A jump (hop, restore) rolls nothing.
func follow(place: Transform3D) -> void:
	if placed_once and tracks.visible:
		var moved := false
		for t in range(2):
			var side := Vector3(TRACK_X[t], 0, 0)
			var step := (place*side - last_place*side).dot(-place.basis.z.normalized())
			if absf(step) > 0.00001 and absf(step) < 1.0:
				rolled[t] = fposmod(rolled[t] + step, _loop_length()*TAU)
				moved = true
		if moved:
			_turn_tracks()
	last_place = place
	placed_once = true
