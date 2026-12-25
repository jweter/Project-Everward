extends Node3D
## The first dock (docs/SPACE_DOCK_MK1.md): what the builder has welded together so far, and
## the builder at it. Native says how far the work is and where the dock stands; this draws it.
## Own axes: X along the ring, Y up from the rock, Z towards where the probe comes from.
const Prime := preload("res://earned_eye/prime_hull.gd")
const ARCS := [-90.0, -30.0, -150.0, 30.0, 150.0, 90.0]   # dock_arc_deg in dock_frame.hpp
const BAYS := 6                  # steps in which a piece grows
const SIZE := 1.3                # of the builder
const HALF := 0.32               # of the ring's square section

var info: Dictionary = {}
var pieces: Array = []           # eight times BAYS nodes
var builder: Node3D
var claws: Array[Node3D] = []
var bundle: MeshInstance3D       # what it carries over
var arc: OmniLight3D
var spark: MeshInstance3D
var cutter: Node3D
var lamps: Array[OmniLight3D] = []
var glow: StandardMaterial3D
var workshop := Vector3.ZERO     # where on the probe the builder lives, in the dock's axes
var clock := 0.0
var last := Vector3.ZERO

func _init() -> void:
	name = "SpaceDock"

func _ready() -> void:
	var iron := Prime.metal(Color(0.330, 0.262, 0.215), 0.80, 0.46, 0.8, Color(0.66, 0.58, 0.50), 0.5)
	glow = _lamp(Color(1.0, 0.80, 0.52), 9.0)
	var up := float(info["ring_up_m"])
	var r := float(info["ring_m"])
	pieces.append(_foot(iron, up - r - HALF))
	var bay := _bay(r)
	var clad := _cladding(r)
	var strip := _strip(r)
	for middle in ARCS:
		var grown := []
		for i in range(BAYS):
			# Always away from the foot.
			var falls: bool = middle < -91.0 or middle > 91.0
			var start := deg_to_rad(middle + (20.0 - 10.0*i if falls else -30.0 + 10.0*i))
			var part := Node3D.new()
			part.transform = Transform3D(Basis(Vector3.BACK, start), Vector3(0, up, 0))
			_mesh(part, bay, iron)
			if i % 3 != 1:
				_mesh(part, clad, Prime.tile())
			if i == 2:
				_mesh(part, strip, glow)
			add_child(part)
			grown.append(part)
		pieces.append(grown)
	pieces.append(_head(iron, up, r))
	for x in [-1.0, 1.0]:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(x*(r - 1.4), up, 0.9)
		lamp.light_color = Color(1.0, 0.82, 0.58)
		lamp.light_energy = 2.2
		lamp.omni_range = 9.0
		add_child(lamp)
		lamps.append(lamp)
	_builder()

func _mesh(under: Node3D, mesh: Mesh, dress: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = dress
	under.add_child(node)
	return node

static func _lamp(tint: Color, power: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint*0.4
	m.emission_enabled = true
	m.emission = tint
	m.emission_energy_multiplier = power
	return m

static func _spot(r: float, a: float, z: float) -> Vector3:
	return Vector3(cos(a)*r, sin(a)*r, z)

## Ten degrees of the ring: four rails, a square frame, and a brace across each side.
static func _bay(r: float) -> ArrayMesh:
	var kit := Prime.Kit.new()
	var corners := [[-HALF, -HALF], [HALF, -HALF], [HALF, HALF], [-HALF, HALF]]
	var far := deg_to_rad(10.0)
	for c in corners:
		var points := []
		for i in range(4):
			points.append(_spot(r + c[0], far*i/3.0, c[1]))
		kit.pipe(points, 0.034, 0.5, 8)
	for k in range(4):
		var a: Array = corners[k]
		var b: Array = corners[(k + 1) % 4]
		kit.pipe([_spot(r + a[0], 0.0, a[1]), _spot(r + b[0], 0.0, b[1])], 0.026, 0.35, 6)
		var flip: bool = k % 2 == 0
		kit.pipe([_spot(r + a[0], 0.0 if flip else far, a[1]), _spot(r + b[0], far if flip else 0.0, b[1])], 0.017, 0.65, 6)
		# The joint is a cast knuckle with a clamp round it.
		kit.box(_spot(r + a[0], 0.0, a[1]), Vector3(0.105, 0.12, 0.105), Basis.IDENTITY, 0.25, 0.018)
	return kit.done()

## Flat plates over the outside and the back of a bay, for whoever works behind them.
static func _cladding(r: float) -> ArrayMesh:
	var kit := Prime.Kit.new()
	var a := deg_to_rad(5.0)
	var long := r*deg_to_rad(10.0)
	kit.box(_spot(r + HALF + 0.045, a, 0.0), Vector3(0.018, long*0.90, HALF*1.72), Basis(Vector3.BACK, a), 0.5, 0.006)
	kit.box(_spot(r, a, HALF + 0.045), Vector3(HALF*1.5, long*0.80, 0.016), Basis(Vector3.BACK, a), 0.6, 0.006)
	for x in [-1.0, 1.0]:
		for y in [-1.0, 1.0]:
			kit.bolt(_spot(r, a, HALF + 0.053) + Basis(Vector3.BACK, a)*Vector3(x*HALF*0.66, y*long*0.36, 0), Vector3.BACK, 0.020, 0.012)
	return kit.done()

## A lamp let into the inner face, so that the opening can be seen from afar.
static func _strip(r: float) -> ArrayMesh:
	var kit := Prime.Kit.new()
	kit.box(_spot(r - HALF - 0.05, deg_to_rad(5.0), 0.0), Vector3(0.03, 0.46, 0.09), Basis(Vector3.BACK, deg_to_rad(5.0)), 0.5, 0.004)
	return kit.done()

func _step(under: Array, kits: Array) -> void:
	var node := Node3D.new()
	for pair in kits:
		_mesh(node, (pair[0] as Prime.Kit).done(), pair[1])
	add_child(node)
	under.append(node)

## Three legs driven into the rock and a mast on them, up to the ring.
func _foot(iron: Material, top: float) -> Array:
	var grown := []
	for i in range(3):
		var a := TAU*(i + 0.25)/3.0
		var out := Vector3(cos(a), 0, sin(a))
		var kit := Prime.Kit.new()
		var knee := out*1.75 + Vector3.UP*1.35
		var toe := out*2.55 - Vector3.UP*0.55
		for s in [-1.0, 1.0]:
			var beside: Vector3 = out.cross(Vector3.UP)*0.15*s
			kit.pipe([out*0.42 + Vector3.UP*2.35 + beside, knee + beside, toe + beside*0.6], 0.045, 0.5, 8)
		kit.pipe([out*0.42 + Vector3.UP*0.75, knee], 0.032, 0.4, 8)
		kit.box(knee, Vector3(0.24, 0.24, 0.42), Basis(Vector3.UP, -a), 0.3, 0.03)
		kit.box(toe + Vector3.UP*0.62, Vector3(0.62, 0.05, 0.62), Basis(Vector3.UP, -a), 0.35, 0.012)
		for x in [-1.0, 1.0]:
			for z in [-1.0, 1.0]:
				kit.pipe([toe + Vector3(x*0.22, 0.72, z*0.22), toe + Vector3(x*0.26, 0.0, z*0.26)], 0.020, 0.7, 6)
		_step(grown, [[kit, iron]])
	var h := top + 0.4
	for half in range(2):
		var kit := Prime.Kit.new()
		var y0 := -0.4 + h*0.5*half
		var y1 := y0 + h*0.5
		for i in range(4):
			var a := TAU*(i + 0.5)/4.0
			var b := TAU*(i + 1.5)/4.0
			var p := Vector3(cos(a), 0, sin(a))*0.45
			var q := Vector3(cos(b), 0, sin(b))*0.45
			kit.pipe([p + Vector3.UP*y0, p + Vector3.UP*y1], 0.040, 0.5, 8)
			for n in range(3):
				var y := lerpf(y0, y1, n/3.0)
				var z := lerpf(y0, y1, (n + 1)/3.0)
				kit.pipe([p + Vector3.UP*z, q + Vector3.UP*z], 0.024, 0.35, 6)
				kit.pipe([p + Vector3.UP*(y if n % 2 == 0 else z), q + Vector3.UP*(z if n % 2 == 0 else y)], 0.017, 0.65, 6)
		_step(grown, [[kit, iron]])
	var saddle := Prime.Kit.new()
	saddle.box(Vector3(0, top - 0.03, 0), Vector3(1.5, 0.07, 0.95), Basis.IDENTITY, 0.35, 0.012)
	for x in [-1.0, 1.0]:
		saddle.pipe([Vector3(x*0.32, top - 0.9, 0.32), Vector3(x*0.68, top - 0.06, 0.36)], 0.028, 0.5, 6)
		saddle.pipe([Vector3(x*0.32, top - 0.9, -0.32), Vector3(x*0.68, top - 0.06, -0.36)], 0.028, 0.5, 6)
	_step(grown, [[saddle, iron]])
	return grown

## Tanks and a beacon on top, two clamps inside the ring, and the arm that digs.
func _head(iron: Material, up: float, r: float) -> Array:
	var grown := []
	var gold := Prime.metal(Color(0.62, 0.47, 0.26), 0.95, 0.34, 0.4)
	var top := up + r + HALF
	var mast := Prime.Kit.new()
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			mast.pipe([Vector3(x*0.34, top - 0.02, z*HALF), Vector3(x*0.16, top + 1.5, z*0.14), Vector3(x*0.05, top + 2.7, z*0.05)], 0.028, 0.5, 6)
	mast.box(Vector3(0, top + 0.75, 0), Vector3(1.9, 0.10, 0.22), Basis.IDENTITY, 0.4, 0.015)
	var light := Prime.Kit.new()
	light.box(Vector3(0, top + 2.78, 0), Vector3(0.16, 0.16, 0.16), Basis.IDENTITY, 0.5, 0.04)
	_step(grown, [[mast, iron], [light, _lamp(Color(1.0, 0.35, 0.12), 14.0)]])
	for x in [-1.0, 1.0]:
		var ball := Prime.Kit.new()
		ball.frame = Transform3D(Basis(Vector3.RIGHT, PI*0.5), Vector3(x*0.98, top + 0.76, 0))
		var profile := []
		for i in range(15):
			var a := PI*i/14.0
			profile.append(Vector3(maxf(sin(a)*0.60, 0.001), -cos(a)*0.60, 0.0))
		ball.turned(profile, 0.5, 40)
		ball.turned([Vector3(0.602, -0.05, 0), Vector3(0.622, -0.045, 1), Vector3(0.622, 0.045, 1), Vector3(0.602, 0.05, 0)], 0.3, 40)
		_step(grown, [[ball, gold]])
	for x in [-1.0, 1.0]:
		var clamp := Prime.Kit.new()
		var black := Prime.Kit.new()
		clamp.box(Vector3(x*(r - HALF - 0.10), up, 0), Vector3(0.20, 0.62, 0.52), Basis.IDENTITY, 0.35, 0.02)
		for z in [-1.0, 1.0]:
			clamp.pipe([Vector3(x*(r - HALF - 0.16), up - 0.24, z*0.17), Vector3(x*(r - 1.7), up + 0.10, z*0.15), Vector3(x*(r - 2.9), up, z*0.12)], 0.045, 0.5, 8)
		black.pipe([Vector3(x*(r - HALF - 0.12), up + 0.26, 0), Vector3(x*(r - 1.5), up + 0.42, 0.04), Vector3(x*(r - 2.8), up + 0.06, 0)], 0.022, 0.5, 6)
		clamp.box(Vector3(x*(r - 2.98), up, 0), Vector3(0.10, 0.95, 0.70), Basis(Vector3.BACK, x*0.0), 0.3, 0.02)
		_step(grown, [[clamp, iron], [black, Prime.hose()]])
	var arm := Node3D.new()
	var boom := Prime.Kit.new()
	var hose := Prime.Kit.new()
	boom.box(Vector3(0, 1.7, 0.56), Vector3(0.5, 0.42, 0.36), Basis.IDENTITY, 0.35, 0.03)
	for x in [-1.0, 1.0]:
		boom.pipe([Vector3(x*0.13, 1.75, 0.75), Vector3(x*0.12, 2.75, 2.2), Vector3(x*0.10, 0.55, 3.35)], 0.045, 0.5, 8)
	boom.box(Vector3(0, 2.75, 2.2), Vector3(0.40, 0.24, 0.24), Basis.IDENTITY, 0.3, 0.03)
	hose.pipe([Vector3(0, 1.85, 0.7), Vector3(0, 3.0, 2.15), Vector3(0, 0.75, 3.25)], 0.035, 0.5, 8)
	_mesh(arm, boom.done(), iron)
	_mesh(arm, hose.done(), Prime.hose())
	cutter = Node3D.new()
	cutter.position = Vector3(0, 0.42, 3.42)
	var drum := Prime.Kit.new()
	drum.frame = Transform3D(Basis(Vector3.UP, PI*0.5), Vector3.ZERO)
	drum.turned([Vector3(0.001, -0.30, 0), Vector3(0.26, -0.30, 1), Vector3(0.28, -0.27, 1), Vector3(0.28, 0.27, 1), Vector3(0.26, 0.30, 1), Vector3(0.001, 0.30, 0)], 0.4, 28)
	for n in range(24):
		var a := TAU*n/8.0 + 0.26*(n/8)
		drum.box(Vector3(cos(a)*0.31, sin(a)*0.31, -0.2 + 0.2*(n/8)), Vector3(0.10, 0.05, 0.07), Basis(Vector3.BACK, a + 0.5), 0.8, 0.012)
	_mesh(cutter, drum.done(), Prime.alloy())
	arm.add_child(cutter)
	add_child(arm)
	grown.append(arm)
	return grown

## A square body between four arms, two lamps for eyes.
func _builder() -> void:
	builder = Node3D.new()
	builder.name = "Builder"
	builder.scale = Vector3.ONE*SIZE
	add_child(builder)
	var body := Prime.Kit.new()
	var dark := Prime.Kit.new()
	var eyes := Prime.Kit.new()
	body.box(Vector3.ZERO, Vector3(0.52, 0.34, 0.46), Basis.IDENTITY, 0.5, 0.05)
	body.box(Vector3(0, 0.21, 0.02), Vector3(0.36, 0.10, 0.32), Basis.IDENTITY, 0.35, 0.03)
	dark.box(Vector3(0, 0.02, -0.235), Vector3(0.36, 0.17, 0.03), Basis.IDENTITY, 0.4, 0.01)
	for x in [-1.0, 1.0]:
		eyes.box(Vector3(x*0.10, 0.03, -0.256), Vector3(0.075, 0.055, 0.02), Basis.IDENTITY, 0.5, 0.008)
		dark.pipe([Vector3(x*0.20, 0.10, 0.20), Vector3(x*0.27, 0.0, 0.33), Vector3(x*0.20, -0.12, 0.20)], 0.022, 0.5, 6)
		for y in [-1.0, 1.0]:   # the small jets it steers with
			body.box(Vector3(x*0.29, y*0.13, 0.17), Vector3(0.07, 0.06, 0.08), Basis.IDENTITY, 0.3, 0.012)
	_mesh(builder, body.done(), Prime.metal(Color(0.52, 0.36, 0.12), 0.35, 0.50, 0.9, Color(0.62, 0.56, 0.48)))
	_mesh(builder, dark.done(), Prime.hose())
	_mesh(builder, eyes.done(), _lamp(Color(0.72, 0.90, 1.0), 12.0))
	for x in [-1.0, 1.0]:
		for y in [-1.0, 1.0]:
			var limb := Node3D.new()
			limb.position = Vector3(x*0.27, y*0.12, -0.08)
			var bone := Prime.Kit.new()
			bone.pipe([Vector3.ZERO, Vector3(x*0.36, y*0.26, 0.02), Vector3(x*0.30, y*0.30, -0.52)], 0.026, 0.5, 8)
			bone.box(Vector3(x*0.36, y*0.26, 0.02), Vector3(0.10, 0.10, 0.10), Basis.IDENTITY, 0.3, 0.02)
			for s in [-1.0, 1.0]:
				bone.pipe([Vector3(x*0.30, y*0.30, -0.50), Vector3(x*0.30 + s*0.05, y*0.30, -0.58), Vector3(x*0.30 + s*0.02, y*0.30, -0.68)], 0.012, 0.7, 6)
			_mesh(limb, bone.done(), Prime.alloy())
			builder.add_child(limb)
			claws.append(limb)
	var rods := Prime.Kit.new()
	for i in range(9):
		var at := Vector3((i % 3 - 1)*0.075, (i/3 - 1)*0.075, -0.66)
		rods.pipe([at - Vector3.RIGHT*0.62, at + Vector3.RIGHT*(0.62 - 0.05*(i % 2))], 0.030, 0.35 + 0.05*i, 6)
	for x in [-0.4, 0.4]:
		rods.box(Vector3(x, 0, -0.66), Vector3(0.05, 0.27, 0.27), Basis.IDENTITY, 0.2, 0.01)
	bundle = _mesh(builder, rods.done(), Prime.metal(Color(0.330, 0.262, 0.215), 0.80, 0.46, 0.8))
	arc = OmniLight3D.new()
	arc.light_color = Color(0.72, 0.84, 1.0)
	arc.omni_range = 6.0
	add_child(arc)
	var ball := SphereMesh.new()
	ball.radius = 0.035
	ball.height = 0.07
	spark = _mesh(arc, ball, _lamp(Color(0.85, 0.93, 1.0), 40.0))
	spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Where the builder stands for this step of a piece.
func _place(piece: int, bay: int) -> Vector3:
	var up := float(info["ring_up_m"])
	var r := float(info["ring_m"])
	if piece == 0:
		return Vector3(sin(bay*2.1)*1.1, 1.2 + bay*0.45, 1.3)
	if piece == 7:
		return Vector3([0.0, -1.0, 1.0, -r + 1.4, r - 1.4, 0.0][bay], [up + r + 2.0, up + r + 1.2, up + r + 1.2, up + 0.2, up + 0.2, 2.6][bay], [1.1, 1.4, 1.4, 1.2, 1.2, 1.9][bay])
	var middle: float = ARCS[piece - 1]
	var a := deg_to_rad(middle + (25.0 - 10.0*bay if absf(middle) > 91.0 else -25.0 + 10.0*bay))
	return Vector3(cos(a)*r, up + sin(a)*r, HALF + 1.05)

## dock: get_dock. at: the workshop, in the dock's axes.
func follow(dock: Dictionary, at: Vector3, delta: float) -> void:
	info = dock
	workshop = at
	clock += delta
	if pieces.is_empty():
		return
	var on := int(dock["pieces"])
	var piece_s := float(dock["piece_s"])
	var way := float(dock["way_s"])
	var weld := float(dock["weld_s"])
	var share := clampf((piece_s - way)/weld, 0.0, 1.0)
	for k in range(pieces.size()):
		for i in range(BAYS):
			pieces[k][i].visible = k < on or k == on and share*BAYS > float(i)
	for lamp in lamps:
		lamp.visible = bool(dock["done"])
	if cutter != null and bool(dock["done"]):
		cutter.rotation.x = clock*2.4
	builder.visible = bool(dock["builder"])
	arc.visible = false
	if not builder.visible:
		return
	var there := on < int(dock["pieces_all"]) and piece_s > 0.0
	var spot := _place(7, 5) + Vector3(1.6, 0.0, 0.0)      # its work done, it lives at the dock
	if not bool(dock["done"]):
		spot = workshop
	if there:
		var bay := mini(int(share*BAYS), BAYS - 1)
		var work := _place(on, bay)
		if piece_s < way:
			spot = _fly(workshop, _place(on, 0), piece_s/way)
		elif share >= 1.0:
			spot = _fly(_place(on, BAYS - 1), workshop, (piece_s - way - weld)/way)
		else:
			var into := share*BAYS - bay
			spot = work.lerp(_place(on, mini(bay + 1, BAYS - 1)), smoothstep(0.86, 1.0, into)) + Vector3(sin(clock*0.9), cos(clock*0.7), 0)*0.05
			arc.visible = into < 0.80 and sin(clock*3.0) > -0.75
			arc.position = work + Vector3(sin(into*19.0)*0.28, cos(into*13.0)*0.28, -0.88)
			arc.light_energy = 3.0 + 4.0*absf(sin(clock*61.0)*sin(clock*23.0))
	bundle.visible = there and share < 0.84
	bundle.scale = Vector3.ONE*(1.0 - 0.7*share)
	builder.position = spot
	# It faces its work, or the way it goes.
	var way_now := spot - last
	last = spot
	var face := Vector3(0, 0, -1)
	if there and (piece_s < way or share >= 1.0) and way_now.length() > 0.001:
		face = way_now.normalized()
	var want := Basis.looking_at(face, Vector3.UP if absf(face.y) < 0.95 else Vector3.BACK)
	builder.basis = Basis(builder.basis.get_rotation_quaternion().slerp(want.get_rotation_quaternion(), clampf(delta*2.0, 0.0, 1.0))).scaled(Vector3.ONE*SIZE)
	for i in range(claws.size()):
		claws[i].rotation.x = 0.10*sin(clock*(1.7 + 0.3*i) + i) if arc.visible else 0.0

## Out from the probe, over in a bow, and in from the front: it never goes through a beam.
static func _fly(from: Vector3, to: Vector3, t: float) -> Vector3:
	var s := smoothstep(0.0, 1.0, clampf(t, 0.0, 1.0))
	var reach := from.distance_to(to)*0.3
	var lead := Vector3(0, 0, reach)
	return from.bezier_interpolate(from + (Vector3(0, -0.4, 0)*reach if from.z > to.z else lead), to + (lead if from.z > to.z else Vector3(0, -0.4, 0)*reach), to, s)
