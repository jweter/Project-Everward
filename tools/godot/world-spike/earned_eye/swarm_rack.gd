extends Node3D
## The swarm in its rack beside the yard (docs/SWARM_MK1.md): many copies of one drawn ship, as
## cheap to draw as a single one. The ones that are not made yet are missing.
const DrawnShip := preload("res://earned_eye/drawn_ship.gd")
const Parts := preload("res://earned_eye/yard_parts.gd")
const TALL := 4                          # so many above one another

var drawing: Dictionary = {}
var count := 0
var many: Array[MultiMeshInstance3D] = []
var rails: Node3D
var size := Vector3.ONE                  # of all of it, for the eye that looks at it

## Every piece of a drawn ship once, with the place of it in the ship: [mesh, material, transform].
static func pieces(sim: Object, of: Dictionary) -> Array:
	var one := DrawnShip.new()
	one.learn(sim)
	one.show_drawing(of)
	var out := []
	for m in one.find_children("*", "MeshInstance3D", true, false):
		var at: Transform3D = m.transform
		var up: Node = m.get_parent()
		while up != one:
			at = (up as Node3D).transform*at
			up = up.get_parent()
		out.append([m.mesh, m.material_override, one.transform*at])
	one.free()
	return out

func show_swarm(sim: Object, of: Dictionary, n: int, long_m: float) -> void:
	drawing = of
	count = n
	for m in many:
		m.queue_free()
	many.clear()
	if rails != null:
		rails.queue_free()
	var all := pieces(sim, of)
	var box := AABB()
	for p in all:
		box = box.merge((p[2] as Transform3D)*(p[0] as Mesh).get_aabb())
	var tall := mini(TALL, n)
	var rows := ceili(float(n)/tall)
	var step := Vector3(0.0, box.size.y*1.18 + 0.08, box.size.z*1.12 + 0.12)
	size = Vector3(box.size.x, step.y*tall, step.z*rows)
	for p in all:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = p[0]
		mm.instance_count = n
		for k in range(n):
			mm.set_instance_transform(k, Transform3D(Basis.IDENTITY, _seat(k, tall, rows, step) - box.get_center())*(p[2] as Transform3D))
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = p[1]
		add_child(node)
		many.append(node)
	rails = Node3D.new()
	add_child(rails)
	var l := Parts.Lump.new()
	var wall := -box.size.x*0.5 - 0.10
	var thick := clampf(0.06*long_m, 0.03, 0.12)
	for r in range(rows + 1):
		var z := (r - rows*0.5)*step.z
		l.bar("dark", Vector3(wall, -size.y*0.5 - 0.1, z), Vector3(wall, size.y*0.5 + 0.1, z), thick)
	for t in range(tall + 1):
		var y := (t - tall*0.5)*step.y
		l.bar("plate", Vector3(wall, y, -size.z*0.5), Vector3(wall, y, size.z*0.5), thick*0.8)
	for k in range(n):
		var at := _seat(k, tall, rows, step)
		l.bar("gold", Vector3(wall, at.y, at.z), Vector3(-0.12*long_m, at.y, at.z), thick*0.5)
	l.done(rails)
	# Work lamps, so that they are seen on the dark side too.
	for end in [-1.0, 1.0]:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0.9 + 0.35*size.y, 0.25*size.y, end*size.z*0.34)
		lamp.omni_range = 2.0 + size.y*1.4 + size.z*0.5
		lamp.light_energy = 2.6
		lamp.light_color = Color(1.0, 0.94, 0.84)
		rails.add_child(lamp)

static func _seat(k: int, tall: int, rows: int, step: Vector3) -> Vector3:
	return Vector3(0.0, (tall*0.5 - 0.5 - k % tall)*step.y, (k/tall - rows*0.5 + 0.5)*step.z)

func grow(made: int) -> void:
	for m in many:
		m.multimesh.visible_instance_count = made
