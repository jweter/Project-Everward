extends Node3D
## The dock's freighters (docs/FREIGHT_MK1.md): moored on either side of the ring, on their way
## out and home, and at work beside a body while a survey probe looks on.
const Prime := preload("res://earned_eye/prime_hull.gd")
const AWAY_S := 260.0
const OUT := Vector3(0.0, 0.42, 1.0)       # up and away from the rock, in the dock's axes
## Beside the ring, from its middle: place, and the way the nose points.
const BERTHS: Array = [[Vector3(10.6, 1.0, 0.6), Vector3(-0.28, 0.10, 1.0)], [Vector3(-10.8, 2.6, 1.8), Vector3(0.24, 0.16, 1.0)],
	# The factory's fleet has eight (docs/FACTORY_MK1.md). They lie clear of the eye on the rock.
	[Vector3(11.6, 5.6, 2.0), Vector3(-0.24, 0.14, 1.0)], [Vector3(12.0, -3.6, 1.8), Vector3(-0.26, 0.20, 1.0)],
	[Vector3(16.0, 1.6, 1.2), Vector3(-0.20, 0.08, 1.0)], [Vector3(9.4, 10.2, 1.4), Vector3(-0.18, 0.06, 1.0)],
	[Vector3(16.4, 6.6, 2.2), Vector3(-0.22, 0.10, 1.0)], [Vector3(14.6, 11.4, 1.6), Vector3(-0.16, 0.04, 1.0)],
	# Two more for every hangar on the station (docs/STATION_MODULES_MK1.md).
	[Vector3(19.8, -2.6, 1.6), Vector3(-0.16, 0.06, 1.0)], [Vector3(19.8, 2.6, 1.6), Vector3(-0.16, 0.06, 1.0)], [Vector3(19.8, 7.8, 1.6), Vector3(-0.16, 0.06, 1.0)], [Vector3(19.8, 13.0, 1.6), Vector3(-0.16, 0.06, 1.0)],
	[Vector3(23.6, -1.6, 1.6), Vector3(-0.16, 0.06, 1.0)], [Vector3(23.6, 3.6, 1.6), Vector3(-0.16, 0.06, 1.0)], [Vector3(23.6, 8.8, 1.6), Vector3(-0.16, 0.06, 1.0)], [Vector3(23.6, 14.0, 1.6), Vector3(-0.16, 0.06, 1.0)],
	[Vector3(27.4, -0.6, 1.6), Vector3(-0.16, 0.06, 1.0)], [Vector3(27.4, 4.6, 1.6), Vector3(-0.16, 0.06, 1.0)], [Vector3(27.4, 9.8, 1.6), Vector3(-0.16, 0.06, 1.0)], [Vector3(27.4, 15.0, 1.6), Vector3(-0.16, 0.06, 1.0)]]

var ships: Array[Dictionary] = []
var clock := 0.0

func _init() -> void:
	name = "Freighters"

static func _part(under: Node3D, kit: Prime.Kit, dress: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = kit.done()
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

static func _beam(kit: Prime.Kit, from: Vector3, to: Vector3, wide: float, tone := 0.5) -> void:
	var way := to - from
	var up := Vector3.UP if absf(way.normalized().y) < 0.95 else Vector3.RIGHT
	kit.box((from + to)*0.5, Vector3(wide, wide, way.length()), Basis.looking_at(way, up), tone, wide*0.14)

## Nine metres of truss. Nose at -Z with a claw and lamps, an open cage for the load, four tanks,
## three small bells.
func _ship() -> Dictionary:
	var root := Node3D.new()
	root.name = "Freighter"
	add_child(root)
	var hull := Prime.Kit.new()
	var bare := Prime.Kit.new()
	var brass := Prime.Kit.new()
	var dark := Prime.Kit.new()
	var tanks := Prime.Kit.new()
	var cells := Prime.Kit.new()
	var lamp := Prime.Kit.new()
	# The spine: four rails with cross-pieces.
	const S := 0.34
	var rails := [Vector2(-S, -S), Vector2(S, -S), Vector2(S, S), Vector2(-S, S)]
	for i in range(4):
		var a: Vector2 = rails[i]
		var b: Vector2 = rails[(i + 1) % 4]
		_beam(bare, Vector3(a.x, a.y, -3.5), Vector3(a.x, a.y, 3.1), 0.07, 0.6)
		for k in range(11):
			var z := -3.5 + 0.66*k
			_beam(bare, Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), 0.045, 0.5)
			if k < 10:
				_beam(bare, Vector3(a.x, a.y, z), Vector3(b.x, b.y, z + 0.66), 0.032, 0.45)
	# The cage: hoops and bars round the forward half.
	for z in [-3.1, -2.0, -0.9, 0.2]:
		for i in range(12):
			var a := TAU*i/12.0
			var b := TAU*(i + 1)/12.0
			_beam(hull, Vector3(cos(a)*1.55, sin(a)*1.55, z), Vector3(cos(b)*1.55, sin(b)*1.55, z), 0.10, 0.55)
		for i in range(4):
			var a := TAU*(i + 0.5)/4.0
			_beam(bare, Vector3(cos(a)*0.46, sin(a)*0.46, z), Vector3(cos(a)*1.52, sin(a)*1.52, z), 0.06, 0.5)
	for i in range(12):
		var a := TAU*i/12.0
		_beam(bare, Vector3(cos(a)*1.55, sin(a)*1.55, -3.1), Vector3(cos(a)*1.55, sin(a)*1.55, 0.2), 0.045, 0.6)
	# Tanks, strapped to the after half.
	for i in range(4):
		var a := TAU*(i + 0.5)/4.0
		var at := Vector3(cos(a)*0.98, sin(a)*0.98, 1.55)
		var line: Array = []
		for k in range(17):
			var t := PI*k/16.0
			line.append(Vector3(sin(t)*0.60, -cos(t)*0.60 + (0.36 if k > 8 else -0.36 if k < 8 else 0.0), 0))
		var tank := Prime.Kit.new()
		tank.turned(line, 0.6, 40)
		var node := _part(root, tank, Prime.metal(Color(0.62, 0.40, 0.14), 0.95, 0.22, 0.25, Color(0.90, 0.66, 0.34)))
		node.position = at
		for z in [1.2, 1.9]:
			brass.turned_at(Vector3(at.x, at.y, z), 0.615, 0.05, 40)
		dark.pipe([at + Vector3(0, 0, 0.94), at*Vector3(0.72, 0.72, 1) + Vector3(0, 0, 1.22), Vector3(cos(a)*0.32, sin(a)*0.32, 3.0)], 0.035, 0.4, 8)
	# The box that thinks, on the spine between cage and tanks.
	hull.box(Vector3(0, 0.62, 0.55), Vector3(0.62, 0.42, 0.50), Basis.IDENTITY, 0.5, 0.05)
	hull.box(Vector3(0, -0.60, 0.52), Vector3(0.52, 0.34, 0.44), Basis.IDENTITY, 0.35, 0.05)
	bare.pipe([Vector3(0.18, 0.82, 0.55), Vector3(0.24, 1.60, 0.62)], 0.014, 0.6, 6)
	# Three bells on a plate.
	hull.turned_at(Vector3(0, 0, 3.16), 0.92, 0.16, 48)
	for i in range(3):
		var a := TAU*i/3.0 + PI*0.5
		var at := Vector3(cos(a)*0.50, sin(a)*0.50, 3.24)
		var bell := Prime.Kit.new()
		var line: Array = []
		for k in range(9):
			var t := k/8.0
			line.append(Vector3(0.11 + 0.20*pow(t, 0.6), 0.55*t, 0))
		line.append(Vector3(0.325, 0.56, 1))
		for k in range(8, -1, -1):
			var t := k/8.0
			line.append(Vector3(0.095 + 0.20*pow(t, 0.6), 0.55*t + 0.004, 0))
		bell.turned(line, 0.5, 36)
		_part(root, bell, Prime.alloy()).position = at
	# Two fans of cells on booms, clear of the cage.
	for x in [-1.0, 1.0]:
		_beam(bare, Vector3(x*0.4, 0, 0.75), Vector3(x*2.1, 0, 0.75), 0.06, 0.6)
		for k in range(3):
			var mid := Vector3(x*(2.65 + 1.08*k), 0, 0.75)
			cells.box(mid, Vector3(1.02, 0.02, 1.5), Basis.IDENTITY, 0.35, 0.005)
			for z in [-0.76, 0.0, 0.76]:
				brass.box(mid + Vector3(0, 0.012, z), Vector3(1.05, 0.026, 0.028), Basis.IDENTITY, 0.6, 0.004)
			for i in range(1, 6):
				brass.box(mid + Vector3((i - 3)*0.17, 0.012, 0), Vector3(0.010, 0.010, 1.48), Basis.IDENTITY, 0.6, 0.002)
	# The nose: a turntable, two arms with claws, two lamps.
	hull.turned_at(Vector3(0, 0, -3.62), 0.62, 0.22, 40)
	for x in [-1.0, 1.0]:
		dark.pipe([Vector3(x*0.40, 0.10, -3.7), Vector3(x*0.98, 0.42, -4.1), Vector3(x*0.84, 0.10, -4.75)], 0.075, 0.5, 12)
		for i in range(3):
			var a := TAU*i/3.0
			var root_at := Vector3(x*0.84, 0.10, -4.75)
			var off := Vector3(cos(a), sin(a), 0)
			bare.pipe([root_at, root_at + off*0.20 + Vector3(0, 0, -0.16), root_at + off*0.10 + Vector3(0, 0, -0.42)], 0.030, 0.8, 8)
		lamp.turned_at(Vector3(x*0.30, 0.42, -3.72), 0.10, 0.06, 20)
		dark.turned_at(Vector3(x*0.30, 0.42, -3.66), 0.125, 0.08, 20)
	_part(root, hull, Prime.metal(Color(0.47, 0.33, 0.13), 0.35, 0.55, 1.0, Color(0.62, 0.56, 0.48)))
	_part(root, bare, Prime.alloy())
	_part(root, brass, Prime.bronze())
	_part(root, dark, Prime.hose())
	_part(root, cells, Prime.metal(Color(0.022, 0.030, 0.070), 0.55, 0.24, 0.1, Color(0.2, 0.2, 0.25)))
	_part(root, lamp, _lamp(Color(1.0, 0.88, 0.68), 9.0))
	# What it brings home: broken metal, packed between the hoops.
	var load_kit := Prime.Kit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 90071
	for i in range(74):
		var a := rng.randf()*TAU
		var r := rng.randf_range(0.74, 1.18)
		var size := Vector3(rng.randf_range(0.26, 0.62), rng.randf_range(0.22, 0.50), rng.randf_range(0.30, 0.66))
		var turn := Basis(Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized(), rng.randf()*TAU)
		load_kit.box(Vector3(cos(a)*r, sin(a)*r, rng.randf_range(-2.8, -0.1)), size, turn, rng.randf_range(0.2, 0.9), minf(size.y, size.x)*0.24)
	var cargo := _part(root, load_kit, Prime.metal(Color(0.20, 0.17, 0.15), 0.72, 0.50, 1.0, Color(0.70, 0.60, 0.50)))
	# Fire from the small bells, and the lamps' light.
	var jet := OmniLight3D.new()
	jet.position = Vector3(0, 0, 4.4)
	jet.light_color = Color(0.70, 0.84, 1.0)
	jet.omni_range = 9.0
	root.add_child(jet)
	for i in range(3):
		var a := TAU*i/3.0 + PI*0.5
		var ball := SphereMesh.new()
		ball.radius = 0.16
		ball.height = 1.3
		var flame := MeshInstance3D.new()
		flame.mesh = ball
		flame.rotation.x = PI*0.5
		flame.position = Vector3(cos(a)*0.50, sin(a)*0.50, -0.25)
		flame.material_override = _lamp(Color(0.75, 0.88, 1.0), 4.5)
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		jet.add_child(flame)
	var beam := SpotLight3D.new()
	beam.position = Vector3(0, 0.42, -3.8)
	beam.light_color = Color(1.0, 0.90, 0.72)
	beam.spot_range = 34.0
	beam.spot_angle = 30.0
	beam.light_energy = 3.0
	root.add_child(beam)
	return {"root":root, "load":cargo, "jet":jet, "beam":beam}

## at_body: id and place of the body a survey probe looks at now, or "".
func follow(works: Dictionary, dock: Node3D, ring_up: float, body_id: String, spot: Transform3D, delta: float) -> void:
	clock += delta
	var list: Array = works.get("freighters", [])
	while ships.size() < list.size():
		ships.append(_ship())
	for i in range(ships.size()):
		var s: Dictionary = ships[i]
		var root: Node3D = s["root"]
		if i >= list.size() or dock == null:
			root.hide()
			continue
		var f: Dictionary = list[i]
		var leg := String(f["leg"])
		if leg == "dig":
			root.visible = body_id != "" and works["bodies"][int(f["body"])]["id"] == body_id
			if root.visible:
				root.global_transform = spot
				var done := 1.0 - float(f["left_s"])/maxf(float(f["leg_s"]), 1.0)
				s["load"].visible = done > 0.5
			s["jet"].hide()
			s["beam"].show()
			continue
		var gone := 0.0 if leg == "home" else float(f["leg_s"]) - float(f["left_s"]) if leg == "out" else float(f["left_s"])
		root.visible = gone <= AWAY_S
		if not root.visible:
			continue
		var berth: Array = BERTHS[i % BERTHS.size()]
		var nose: Vector3 = (berth[1] as Vector3).normalized()
		var away := OUT.normalized()
		# Out: it lets go, turns its nose to the road and pushes. Home: tail first, braking.
		var turn := smoothstep(0.0, 18.0, gone)
		var facing := nose.slerp(away, turn)
		root.global_transform = Transform3D(dock.global_basis*Basis.looking_at(facing, Vector3.UP), dock.global_transform*(Vector3(0, ring_up, 0) + berth[0] + away*0.022*gone*gone))
		s["load"].visible = leg == "back"
		s["beam"].visible = leg != "home"
		var jet: OmniLight3D = s["jet"]
		jet.visible = gone > 6.0 and gone < 90.0
		jet.light_energy = 2.6 + 0.5*sin(clock*41.0 + i)
