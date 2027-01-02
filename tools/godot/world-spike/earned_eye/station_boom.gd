extends Node3D
## The boom that grows out of the dock, and what hangs on it (docs/STATION_MODULES_MK1.md). Native
## says what there is and where the tug has come to; this draws it. In the axes of the ring's middle.
const Prime := preload("res://earned_eye/prime_hull.gd")
const ALONG := Vector3(-0.935, 0.262, -0.240)
const PITCH_M := 5.6
const FIRST_M := 4.6
const WARM := Color(1.0, 0.78, 0.50)
const COOL := Color(0.55, 0.85, 1.0)
const GREEN := Color(0.45, 1.0, 0.62)

var trusses: Array[Node3D] = []    # one for every two places
var rims: Array[Dictionary] = []   # {root, dress}: the latches of a place
var standing: Array[Node3D] = []
var kinds: Array = []
var loose: Node3D                  # the module that is adrift
var loose_kind := ""
var tug: Node3D
var jets: Array[Node3D] = []
var at_m := Vector3(-7.0, 5.0, 26.0)
var clock := 0.0
var turning: Array[Node3D] = []
var aim := Vector3.ZERO            # where the mirrors fly, for the cups of the sun stations
var guide: Node3D                  # hoops of light that lead to the place, while somebody flies
var guide_dress: StandardMaterial3D

func _init() -> void:
	name = "StationBoom"

static func root_at(ring_m: float) -> Vector3:
	return Vector3(-ring_m*0.707, ring_m*0.707, 0.0)

## A place: its middle on the boom, x along it, z straight out. Even ones look to the front, odd ones up.
static func place(i: int, ring_m: float) -> Transform3D:
	var along := ALONG.normalized()
	var front := (Vector3.BACK - along*along.z).normalized()
	var above := front.cross(along)
	if above.y < 0.0:
		above = -above
	var z := front if i % 2 == 0 else above
	var y := above if i % 2 == 0 else -front
	var turn := Basis(y.cross(z), y, z)
	return Transform3D(turn, root_at(ring_m) + along*(FIRST_M + PITCH_M*(i/2)) + z*0.55)

static func _part(under: Node3D, kit: Prime.Kit, dress: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = kit.done()
	node.material_override = dress
	under.add_child(node)
	return node

static func _shine(tint: Color, power: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint*0.4
	m.emission_enabled = true
	m.emission = tint
	m.emission_energy_multiplier = power
	return m

static func _pale() -> ShaderMaterial:
	return Prime.metal(Color(0.62, 0.60, 0.56), 0.30, 0.52, 0.35, Color(0.74, 0.72, 0.68))

static func _dark() -> ShaderMaterial:
	return Prime.metal(Color(0.330, 0.262, 0.215), 0.80, 0.46, 0.8, Color(0.66, 0.58, 0.50), 0.5)

static func _lamp(under: Node3D, at: Vector3, tint: Color, power: float, reach: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = tint
	lamp.light_energy = power
	lamp.omni_range = reach
	under.add_child(lamp)
	return lamp

## Three rails and their lattice, from where the last piece ended.
func _truss(n: int, ring_m: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Boom%d" % n
	add_child(root)
	var iron := Prime.Kit.new()
	var brass := Prime.Kit.new()
	var along := ALONG.normalized()
	var turn := Basis.looking_at(-along, Vector3.UP)       # +z is outward
	var frame := Transform3D(turn, root_at(ring_m))
	iron.frame = frame
	brass.frame = frame
	var from := 0.0 if n == 0 else FIRST_M + PITCH_M*(n - 1) + 1.1
	var to := FIRST_M + PITCH_M*n + 1.1
	var rails: Array = []
	for k in range(4):
		var a := TAU*(k + 0.5)/4.0
		rails.append(Vector3(cos(a), sin(a), 0)*0.52)
	var steps := int(roundf((to - from)/0.9))
	for k in range(4):
		iron.pipe([rails[k] + Vector3(0, 0, from), rails[k] + Vector3(0, 0, to)], 0.055, 0.55, 8)
		for i in range(steps):
			var a := lerpf(from, to, float(i)/steps)
			var b := lerpf(from, to, float(i + 1)/steps)
			iron.pipe([rails[k] + Vector3(0, 0, a), rails[(k + 1) % 4] + Vector3(0, 0, b)], 0.026, 0.45, 6)
			iron.pipe([rails[k] + Vector3(0, 0, b), rails[(k + 1) % 4] + Vector3(0, 0, b)], 0.030, 0.5, 6)
	# A cable tray, and the node that two places share.
	brass.pipe([Vector3(0.18, -0.20, from), Vector3(0.18, -0.20, to)], 0.07, 0.6, 8)
	brass.pipe([Vector3(-0.14, -0.22, from), Vector3(-0.14, -0.22, to)], 0.045, 0.6, 8)
	var node := FIRST_M + PITCH_M*n
	brass.turned([Vector3(0.50, node - 0.85, 0), Vector3(0.66, node - 0.72, 1), Vector3(0.66, node + 0.72, 1), Vector3(0.50, node + 0.85, 0)], 0.5, 32)
	_part(root, iron, _dark())
	_part(root, brass, Prime.bronze())
	return root

## The latches of a place, with a ring of light that says whether it waits for something.
func _rim(i: int, ring_m: float) -> Dictionary:
	var root := Node3D.new()
	root.name = "Place%d" % i
	root.transform = place(i, ring_m)
	add_child(root)
	var iron := Prime.Kit.new()
	var glow := Prime.Kit.new()
	iron.turned([Vector3(0.52, -0.10, 0), Vector3(0.86, 0.02, 1), Vector3(0.86, 0.16, 1), Vector3(0.66, 0.18, 1), Vector3(0.62, 0.02, 0)], 0.5, 48)
	for k in range(6):
		var a := TAU*k/6.0
		iron.box(Vector3(cos(a)*0.90, sin(a)*0.90, 0.20), Vector3(0.16, 0.16, 0.34), Basis(Vector3.BACK, a), 0.6, 0.03)
	glow.turned([Vector3(0.68, 0.185, 0), Vector3(0.80, 0.185, 0)], 0.5, 48)
	_part(root, iron, _dark())
	var dress := _shine(WARM, 5.0)
	_part(root, glow, dress)
	return {"root":root, "dress":dress}

static func _neck(kit: Prime.Kit) -> void:
	kit.turned([Vector3(0.50, 0.10, 0), Vector3(0.78, 0.20, 1), Vector3(0.78, 0.44, 1), Vector3(0.62, 0.60, 0)], 0.5, 40)

## A drum with a fire in it: slits of light, a chute for rock, and fins that throw the heat away.
func _foundry(root: Node3D) -> void:
	var hull := Prime.Kit.new()
	var iron := Prime.Kit.new()
	var brass := Prime.Kit.new()
	var fire := Prime.Kit.new()
	_neck(iron)
	hull.turned([Vector3(0.62, 0.55, 0), Vector3(1.38, 0.95, 1), Vector3(1.46, 1.25, 1), Vector3(1.46, 2.75, 1), Vector3(1.20, 3.25, 1), Vector3(0.60, 3.50, 1), Vector3(0.02, 3.55, 0)], 0.5, 64)
	for z in [1.25, 2.0, 2.75]:
		iron.turned([Vector3(1.45, z - 0.09, 0), Vector3(1.55, z - 0.07, 1), Vector3(1.55, z + 0.07, 1), Vector3(1.45, z + 0.09, 0)], 0.5, 64)
	for k in range(16):
		var a := TAU*(k + 0.5)/16.0
		for z in [1.62, 2.38]:
			fire.box(Vector3(cos(a)*1.465, sin(a)*1.465, z), Vector3(0.030, 0.30, 0.34), Basis(Vector3.BACK, a), 0.5, 0.006)
	for k in range(5):       # the fins, all on the far side from the boom's root
		var z := 1.15 + 0.42*k
		iron.box(Vector3(-2.15, 0, z), Vector3(1.35, 1.9, 0.045), Basis.IDENTITY, 0.55, 0.01)
	brass.pipe([Vector3(-1.5, 0.55, 0.95), Vector3(-2.2, 0.55, 0.95), Vector3(-2.2, 0.55, 3.0), Vector3(-1.3, 0.55, 3.0)], 0.06, 0.6, 8)
	brass.pipe([Vector3(-1.5, -0.55, 0.95), Vector3(-2.2, -0.55, 0.95), Vector3(-2.2, -0.55, 3.0), Vector3(-1.3, -0.55, 3.0)], 0.06, 0.6, 8)
	iron.pipe([Vector3(0.7, 0.9, 3.0), Vector3(1.1, 1.5, 3.5), Vector3(1.1, 2.1, 3.7)], 0.30, 0.5, 16)
	_part(root, hull, Prime.blasted())
	_part(root, iron, _dark())
	_part(root, brass, Prime.bronze())
	_part(root, fire, _shine(Color(1.0, 0.42, 0.12), 9.0))
	_lamp(root, Vector3(0.9, -1.9, 2.0), Color(1.0, 0.45, 0.16), 1.4, 5.0)

## A glazed drum with benches lit in blue inside, and a wheel of sample flasks that turns.
func _laboratory(root: Node3D) -> void:
	var hull := Prime.Kit.new()
	var iron := Prime.Kit.new()
	var brass := Prime.Kit.new()
	var light := Prime.Kit.new()
	_neck(iron)
	hull.turned([Vector3(0.62, 0.55, 0), Vector3(1.30, 0.80, 1), Vector3(1.42, 1.00, 1), Vector3(1.42, 1.25, 1), Vector3(1.30, 1.30, 0)], 0.5, 64)
	hull.turned([Vector3(1.30, 2.55, 0), Vector3(1.42, 2.60, 1), Vector3(1.42, 2.85, 1), Vector3(1.10, 3.20, 1), Vector3(0.45, 3.35, 1), Vector3(0.02, 3.36, 0)], 0.5, 64)
	for k in range(12):
		var a := TAU*k/12.0
		iron.box(Vector3(cos(a)*1.36, sin(a)*1.36, 1.92), Vector3(0.07, 0.09, 1.30), Basis(Vector3.BACK, a), 0.5, 0.015)
	iron.turned([Vector3(0.30, 1.25, 0), Vector3(0.42, 1.28, 1), Vector3(0.42, 2.58, 1), Vector3(0.30, 2.60, 0)], 0.4, 28)
	light.turned([Vector3(0.55, 1.34, 0), Vector3(1.10, 1.34, 0)], 0.5, 48)
	light.turned([Vector3(1.10, 2.52, 0), Vector3(0.55, 2.52, 0)], 0.5, 48)
	brass.pipe([Vector3(0, 0, 3.3), Vector3(0, 0, 4.1)], 0.05, 0.6, 8)
	brass.pipe([Vector3(0.5, 0.3, 3.2), Vector3(0.5, 0.3, 3.8)], 0.03, 0.6, 8)
	brass.turned([Vector3(0.02, 4.02, 0), Vector3(0.34, 4.18, 1), Vector3(0.36, 4.20, 1), Vector3(0.02, 4.06, 0)], 0.5, 28)
	_part(root, hull, _pale())
	_part(root, iron, _dark())
	_part(root, brass, Prime.bronze())
	_part(root, light, _shine(Color(0.50, 0.80, 1.0), 4.0))
	var pane := CylinderMesh.new()
	pane.top_radius = 1.37
	pane.bottom_radius = 1.37
	pane.height = 1.28
	pane.cap_top = false
	pane.cap_bottom = false
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.30, 0.55, 0.70, 0.16)
	glass.metallic = 0.4
	glass.roughness = 0.08
	var window := MeshInstance3D.new()
	window.mesh = pane
	window.material_override = glass
	window.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	window.transform = Transform3D(Basis(Vector3.RIGHT, PI*0.5), Vector3(0, 0, 1.92))
	root.add_child(window)
	var wheel := Node3D.new()
	wheel.name = "Turning"
	wheel.position.z = 1.92
	root.add_child(wheel)
	var flask := Prime.Kit.new()
	var inside := Prime.Kit.new()
	for k in range(10):
		var a := TAU*k/10.0
		var at := Vector3(cos(a), sin(a), 0)*0.88
		flask.pipe([at*0.5, at], 0.018, 0.6, 6)
		flask.box(at - Vector3(0, 0, 0.27), Vector3(0.20, 0.20, 0.05), Basis(Vector3.BACK, a), 0.6, 0.01)
		inside.pipe([at - Vector3(0, 0, 0.24), at + Vector3(0, 0, 0.24)], 0.075, 0.5, 12)
	_part(wheel, flask, Prime.bronze())
	_part(wheel, inside, _shine(GREEN, 2.6))
	turning.append(wheel)
	_lamp(root, Vector3(0, -1.9, 1.9), Color(0.55, 0.82, 1.0), 1.1, 5.0)

## An open bay: ribs without a skin, a deck with lines of light, and arms that hold a freighter.
func _hangar(root: Node3D) -> void:
	var hull := Prime.Kit.new()
	var iron := Prime.Kit.new()
	var brass := Prime.Kit.new()
	var light := Prime.Kit.new()
	_neck(iron)
	hull.box(Vector3(0, 0, 0.82), Vector3(4.4, 3.0, 0.30), Basis.IDENTITY, 0.5, 0.05)
	for x in [-1.95, -0.65, 0.65, 1.95]:
		var rib: Array = []
		for k in range(13):
			var a := PI*k/12.0
			rib.append(Vector3(x, cos(a)*1.45, 0.95 + sin(a)*2.55))
		iron.pipe(rib, 0.085, 0.5, 8)
	for a in [0.22, 0.5, 0.78]:
		iron.pipe([Vector3(-2.0, cos(PI*a)*1.45, 0.95 + sin(PI*a)*2.55), Vector3(2.0, cos(PI*a)*1.45, 0.95 + sin(PI*a)*2.55)], 0.05, 0.5, 8)
	hull.box(Vector3(0, 0, 3.53), Vector3(4.2, 0.95, 0.07), Basis.IDENTITY, 0.5, 0.02)
	for y in [-1.25, 1.25]:
		light.box(Vector3(0, y, 0.985), Vector3(4.0, 0.07, 0.03), Basis.IDENTITY, 0.5, 0.005)
	for x in [-1.3, 0.0, 1.3]:
		light.box(Vector3(x, 0, 3.47), Vector3(0.7, 0.16, 0.05), Basis.IDENTITY, 0.5, 0.01)
		for side in [-1.0, 1.0]:
			brass.pipe([Vector3(x, side*0.75, 0.98), Vector3(x, side*1.0, 1.55), Vector3(x, side*0.42, 1.95)], 0.06, 0.6, 8)
			brass.box(Vector3(x, side*0.40, 1.97), Vector3(0.30, 0.08, 0.22), Basis.IDENTITY, 0.6, 0.02)
	hull.box(Vector3(-0.2, 0, 1.60), Vector3(1.7, 0.62, 0.55), Basis.IDENTITY, 0.35, 0.06)   # what is on the stand
	_part(root, hull, _pale())
	_part(root, iron, _dark())
	_part(root, brass, Prime.bronze())
	_part(root, light, _shine(WARM, 7.0))
	_lamp(root, Vector3(0, 0, 2.9), WARM, 1.8, 5.5)

## A white dome that turns with the sky, open along a slit, and in it a mirror looking out.
func _observatory(root: Node3D) -> void:
	var hull := Prime.Kit.new()
	var iron := Prime.Kit.new()
	var light := Prime.Kit.new()
	_neck(iron)
	hull.turned([Vector3(0.62, 0.55, 0), Vector3(1.40, 0.85, 1), Vector3(1.50, 1.05, 1), Vector3(1.50, 1.80, 1), Vector3(1.30, 1.88, 0)], 0.5, 64)
	iron.turned([Vector3(1.49, 1.74, 0), Vector3(1.62, 1.78, 1), Vector3(1.62, 1.92, 1), Vector3(1.40, 1.96, 0)], 0.5, 64)
	for k in range(12):
		var a := TAU*(k + 0.5)/12.0
		light.box(Vector3(cos(a)*1.505, sin(a)*1.505, 1.40), Vector3(0.03, 0.22, 0.12), Basis(Vector3.BACK, a), 0.5, 0.005)
	iron.turned([Vector3(1.42, 1.93, 0), Vector3(0.02, 1.93, 0)], 0.5, 48)      # its floor
	_part(root, hull, _pale())
	_part(root, iron, _dark())
	_part(root, light, _shine(COOL, 4.0))
	var dome := Node3D.new()
	dome.name = "Turning"
	dome.position.z = 1.92
	root.add_child(dome)
	var skin := Prime.Kit.new()
	var frame := Prime.Kit.new()
	var tube := Prime.Kit.new()
	var inside := Prime.Kit.new()
	# Ribs close together make the shell. Two are left out where the slit is.
	var wide := 0.40
	for k in range(40):
		var a := lerpf(wide, TAU - wide, k/39.0)
		var rib: Array = []
		for j in range(9):
			var up := PI*0.5*j/9.6
			rib.append(Vector3(cos(a)*cos(up), sin(a)*cos(up), sin(up))*1.44)
		skin.pipe(rib, 0.125, 0.45, 8)
	frame.turned([Vector3(0.50, 1.36, 0), Vector3(0.50, 1.46, 1), Vector3(0.30, 1.56, 1), Vector3(0.02, 1.59, 0)], 0.5, 32)
	for side in [-1.0, 1.0]:     # the lips of the slit
		var lip: Array = []
		for j in range(13):
			var up := PI*0.56*j/12.0
			lip.append(Vector3(cos(up)*1.50, side*0.58, sin(up)*1.50))
		frame.pipe(lip, 0.065, 0.6, 8)
	# The telescope leans out through it.
	var lean := Basis(Vector3.UP, 0.72)
	var from := Vector3(-0.15, 0, 0.25)
	var along := lean*Vector3.BACK
	tube.frame = Transform3D(lean, from)
	tube.turned([Vector3(0.02, -0.30, 0), Vector3(0.44, -0.26, 1), Vector3(0.50, -0.10, 1), Vector3(0.50, 1.75, 1), Vector3(0.45, 1.78, 1), Vector3(0.43, 0.30, 0)], 0.4, 40)
	frame.pipe([from + along*0.4 + Vector3(0, -0.75, 0), from + along*0.4 + Vector3(0, 0.75, 0)], 0.09, 0.6, 10)
	for side in [-1.0, 1.0]:
		frame.pipe([from + along*0.4 + Vector3(0, side*0.72, 0), Vector3(0.1, side*0.9, 0.0)], 0.08, 0.6, 8)
	inside.frame = Transform3D(lean, from)
	inside.turned([Vector3(0.02, 1.02, 0), Vector3(0.43, 1.12, 0)], 0.5, 40)
	_part(dome, skin, _pale())
	_part(dome, frame, Prime.bronze())
	_part(dome, tube, _dark())
	_part(dome, inside, _shine(Color(0.45, 0.70, 1.0), 2.2))
	turning.append(dome)
	_lamp(root, Vector3(0, 0, 2.3), Color(0.55, 0.78, 1.0), 0.9, 3.5)

## A cup of bright plates on a yoke, a burning point held over it, and black fins for the heat left over.
func _receiver(root: Node3D) -> void:
	var hull := Prime.Kit.new()
	var iron := Prime.Kit.new()
	var fins := Prime.Kit.new()
	_neck(iron)
	hull.turned([Vector3(0.62, 0.55, 0), Vector3(1.05, 0.72, 1), Vector3(1.12, 0.90, 1), Vector3(1.12, 1.45, 1), Vector3(0.80, 1.66, 1), Vector3(0.02, 1.70, 0)], 0.5, 48)
	for side in [-1.0, 1.0]:
		iron.pipe([Vector3(0, side*1.0, 1.2), Vector3(0, side*1.25, 1.9), Vector3(0, side*0.62, 2.35)], 0.10, 0.6, 10)
		iron.pipe([Vector3(side*1.0, 0, 1.0), Vector3(side*2.5, 0, 1.0)], 0.06, 0.6, 8)
		for k in range(6):
			fins.box(Vector3(side*(1.45 + 0.21*k), 0, 1.0), Vector3(0.03, 1.7, 0.95), Basis.IDENTITY, 0.5, 0.008)
	_part(root, hull, _pale())
	_part(root, iron, Prime.bronze())
	_part(root, fins, _dark())
	var cup := Node3D.new()
	cup.name = "Cup"
	cup.position.z = 2.45
	root.add_child(cup)
	var plates := Prime.Kit.new()
	var frame := Prime.Kit.new()
	var glow := Prime.Kit.new()
	for k in range(12):
		var a := TAU*k/12.0
		for ring in range(3):
			var r := 0.52 + 0.46*ring
			var lean := atan(r/2.2)
			var turn := Basis(Vector3.BACK, a)*Basis(Vector3.UP, -lean)
			plates.box(Vector3(cos(a)*r, sin(a)*r, r*r/4.4), Vector3(0.47, TAU*(r + 0.06)/12.0, 0.03), turn, 0.5, 0.01)
		frame.pipe([Vector3(cos(a)*0.2, sin(a)*0.2, -0.10), Vector3(cos(a)*0.9, sin(a)*0.9, 0.10), Vector3(cos(a)*1.66, sin(a)*1.66, 0.60)], 0.03, 0.6, 6)
	frame.turned([Vector3(0.02, -0.34, 0), Vector3(0.34, -0.30, 1), Vector3(0.34, -0.02, 1), Vector3(0.02, 0.02, 0)], 0.5, 28)
	for k in range(3):
		var a := TAU*(k + 0.5)/3.0
		frame.pipe([Vector3(cos(a)*1.62, sin(a)*1.62, 0.60), Vector3(cos(a)*0.12, sin(a)*0.12, 1.36)], 0.028, 0.6, 6)
	frame.turned([Vector3(0.20, 1.34, 0), Vector3(0.22, 1.40, 1), Vector3(0.18, 1.60, 1), Vector3(0.02, 1.62, 0)], 0.5, 24)
	glow.turned([Vector3(0.02, 1.26, 0), Vector3(0.15, 1.30, 1), Vector3(0.17, 1.35, 0)], 0.5, 24)
	_part(cup, plates, Prime.metal(Color(0.86, 0.72, 0.46), 0.95, 0.16, 0.05, Color(0.95, 0.86, 0.66)))
	_part(cup, frame, _dark())
	_part(cup, glow, _shine(Color(1.0, 0.80, 0.46), 14.0))
	_lamp(cup, Vector3(0, 0, 1.05), Color(1.0, 0.78, 0.44), 1.6, 3.5)

func build(kind: String) -> Node3D:
	var root := Node3D.new()
	root.name = kind.capitalize()
	match kind:
		"foundry": _foundry(root)
		"laboratory": _laboratory(root)
		"hangar": _hangar(root)
		"observatory": _observatory(root)
		"receiver": _receiver(root)
	return root

## Small and square, with a jet at every corner. It holds the module by its far end.
func _tug() -> Node3D:
	var root := Node3D.new()
	root.name = "Tug"
	var hull := Prime.Kit.new()
	var iron := Prime.Kit.new()
	var lamp := Prime.Kit.new()
	hull.box(Vector3(0, 0, 0.95), Vector3(1.0, 0.72, 0.90), Basis.IDENTITY, 0.5, 0.12)
	iron.box(Vector3(0, 0, 0.42), Vector3(0.62, 0.50, 0.24), Basis.IDENTITY, 0.5, 0.05)
	for x in [-1.0, 1.0]:
		iron.pipe([Vector3(x*0.30, 0, 0.45), Vector3(x*0.62, 0, 0.16), Vector3(x*0.52, 0, -0.10)], 0.05, 0.6, 8)
		for y in [-1.0, 1.0]:
			iron.pipe([Vector3(x*0.42, y*0.28, 1.0), Vector3(x*0.92, y*0.66, 1.0)], 0.045, 0.5, 8)
			iron.box(Vector3(x*0.98, y*0.70, 1.0), Vector3(0.24, 0.24, 0.34), Basis.IDENTITY, 0.5, 0.04)
			lamp.box(Vector3(x*0.28, y*0.20, 1.41), Vector3(0.10, 0.06, 0.02), Basis.IDENTITY, 0.5, 0.008)
			var jet := MeshInstance3D.new()
			var ball := SphereMesh.new()
			ball.radius = 0.06
			ball.height = 0.55
			ball.radial_segments = 10
			ball.rings = 5
			jet.mesh = ball
			jet.rotation.x = PI*0.5
			jet.position = Vector3(x*0.98, y*0.70, 1.38)
			jet.material_override = _shine(Color(0.72, 0.86, 1.0), 10.0)
			jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(jet)
			jets.append(jet)
	_part(root, hull, Prime.metal(Color(0.52, 0.36, 0.12), 0.35, 0.55, 1.0, Color(0.62, 0.56, 0.48)))
	_part(root, iron, _dark())
	_part(root, lamp, _shine(Color(1.0, 0.30, 0.20), 6.0))
	return root

func _guide() -> Node3D:
	var root := Node3D.new()
	root.name = "Guide"
	guide_dress = _shine(WARM, 2.2)
	guide_dress.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	guide_dress.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	guide_dress.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	for k in range(7):
		var hoop := MeshInstance3D.new()
		var band := TorusMesh.new()
		band.inner_radius = 3.00
		band.outer_radius = 3.07
		band.rings = 72
		band.ring_segments = 6
		hoop.mesh = band
		hoop.rotation.x = PI*0.5
		hoop.position.z = 1.2 + 3.6*k
		hoop.material_override = guide_dress
		hoop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(hoop)
	add_child(root)
	return root

## They go out one after the other as the module comes through.
func _lead(flown: Dictionary, next: int, ring_m: float) -> void:
	if flown.is_empty():
		if guide != null:
			guide.hide()
		return
	if guide == null:
		guide = _guide()
	guide.show()
	guide.transform = place(next, ring_m)
	var lined := float(flown["off_m"]) <= float(flown["latch_m"])
	var tint := GREEN if lined else WARM
	guide_dress.emission = tint
	guide_dress.albedo_color = Color(tint, 0.55)
	for hoop in guide.get_children():
		hoop.visible = hoop.position.z < float((flown["at_m"] as Vector3).z) + 1.5

func length() -> float:
	return 4.25 if loose_kind == "laboratory" else 4.1 if loose_kind in ["observatory", "receiver"] else 3.6

func follow(station: Dictionary, flown: Dictionary, asked: Vector3i, ring_m: float, delta: float) -> void:
	clock += delta
	var open := int(station.get("places", 0))
	visible = open > 0
	if not visible:
		return
	while trusses.size() < (open + 1)/2:
		trusses.append(_truss(trusses.size(), ring_m))
	while rims.size() < open:
		rims.append(_rim(rims.size(), ring_m))
	for i in range(trusses.size()):
		trusses[i].visible = i*2 < open
	# Another game may have been loaded: what stands is compared by kind, not by number.
	var now: Array = station["modules"]
	for i in range(maxi(kinds.size(), now.size())):
		if i < kinds.size() and (i >= now.size() or kinds[i] != now[i]):
			turning = turning.filter(func(w): return not standing[i].is_ancestor_of(w))
			standing[i].queue_free()
			standing[i] = null
		if i >= now.size():
			continue
		if i >= standing.size():
			standing.append(null)
		if standing[i] == null:
			standing[i] = build(now[i])
			standing[i].transform = place(i, ring_m)
			add_child(standing[i])
	standing.resize(now.size())
	kinds = now.duplicate()
	var next := now.size()
	for i in range(rims.size()):
		rims[i]["root"].visible = i < open
		var dress: StandardMaterial3D = rims[i]["dress"]
		var waits := i >= next
		var tint := WARM if waits else COOL
		if i == next and not flown.is_empty():
			tint = GREEN if float(flown["off_m"]) <= float(flown["latch_m"]) else WARM
		dress.emission = tint
		dress.emission_energy_multiplier = (4.0 + 3.0*sin(clock*3.0)) if i == next else 1.6
	_carry(station, flown, asked, next, ring_m, delta)
	_lead(flown, next, ring_m)
	for w in turning:
		w.rotation.z += delta*0.35
	for i in range(kinds.size()):
		if kinds[i] == "receiver":
			_look(standing[i], delta)

## The cup turns to where the light comes from, as far as it can.
func _look(station: Node3D, delta: float) -> void:
	var cup: Node3D = station.get_node("Cup")
	var way := Vector3.BACK if aim == Vector3.ZERO else (station.transform.affine_inverse()*aim).normalized()
	way.z = maxf(way.z, 0.25)
	var want := Quaternion(Vector3.BACK, way.normalized())
	cup.quaternion = want if delta <= 0.0 else cup.quaternion.slerp(want, minf(1.0, delta*0.6))

## Where the light arrives, one for each sun station.
func cups() -> Array:
	var out := []
	for i in range(mini(kinds.size(), standing.size())):
		if kinds[i] == "receiver":
			out.append(standing[i].transform*Vector3(0, 0, 2.5))
	return out

## What is adrift: where the player has flown it, where the tug alone has come to, or waiting.
func _carry(station: Dictionary, flown: Dictionary, asked: Vector3i, next: int, ring_m: float, delta: float) -> void:
	var kind := String(station["adrift"])
	if kind != loose_kind:
		if loose != null:
			turning = turning.filter(func(w): return not loose.is_ancestor_of(w))
			loose.queue_free()
			loose = null
			jets.clear()
			tug = null
		loose_kind = kind
		if kind != "":
			loose = build(kind)
			add_child(loose)
			tug = _tug()
			tug.position.z = length()
			loose.add_child(tug)
	if loose == null:
		return
	var share := float(station["tow_share"])
	var from := Vector3(-7.0, 5.0, 26.0)
	if not flown.is_empty():
		at_m = flown["at_m"]
	elif share >= 0.0:
		var aim := Vector3(0, 0, from.z)
		at_m = from.lerp(aim, smoothstep(0.0, 0.45, share)) if share < 0.45 else aim.lerp(Vector3.ZERO, smoothstep(0.45, 1.0, share))
	else:
		at_m = from + Vector3(sin(clock*0.11)*0.2, sin(clock*0.17)*0.15, 0.0)
	var base := place(next, ring_m)
	loose.transform = Transform3D(base.basis, base*at_m)
	var busy := asked != Vector3i.ZERO or flown.is_empty() and share >= 0.0 and fmod(clock, 3.0) < 0.3
	for jet in jets:
		jet.visible = busy
		jet.scale = Vector3.ONE*(0.8 + 0.3*sin(clock*41.0))

## From over the tug's back, along the way it goes in.
func eye(ring_m: float) -> Transform3D:
	var base := place(kinds.size(), ring_m)
	var back := length() + 6.2
	var at := base*(at_m + Vector3(0, 3.1, back))
	var to := base*(at_m*Vector3(0.55, 0.55, 0.0) + Vector3(0, 0.3, 0))
	var frame := global_transform
	return Transform3D(Basis.looking_at(frame.basis*(to - at), frame.basis*base.basis.y), frame*at)
