extends RefCounted
## Shapes and finishes for the port arm: turned end fittings, geared hinge
## drums, ram, conduits and clamps. Presentation only. The native joints say
## where everything is; a link is one unit tall and stretched to its length.
const HullMaterials = preload("res://earned_eye/hull_materials.gd")

static func finish(base: StandardMaterial3D, family: String, tile: float, size: int) -> StandardMaterial3D:
	var out := HullMaterials.detailed(base, family, size)
	out.uv1_scale = Vector3.ONE/tile
	return out

## A turned part around Y from (radius, height) pairs. Edges stay crisp: every
## segment of the outline has its own normals.
static func turned(outline: PackedVector2Array, sides: int = 32) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(outline.size()-1):
		var a := outline[i]
		var b := outline[i+1]
		var along := b-a
		if along.length() < 1e-6:
			continue
		var out := Vector2(along.y, -along.x).normalized()
		for k in range(sides):
			var t0 := TAU*k/sides
			var t1 := TAU*(k+1)/sides
			var d0 := Vector3(cos(t0), 0, sin(t0))
			var d1 := Vector3(cos(t1), 0, sin(t1))
			var corners := [[a, d0], [b, d0], [b, d1], [a, d0], [b, d1], [a, d1]]
			for c in corners:
				var at: Vector2 = c[0]
				var way: Vector3 = c[1]
				tool.set_normal((way*out.x+Vector3.UP*out.y).normalized())
				tool.add_vertex(way*at.x+Vector3.UP*at.y)
	return tool.commit()

static func part(parent: Node3D, label: String, mesh: Mesh, mat: Material, at: Vector3 = Vector3.ZERO, turn: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.material_override = mat
	parent.add_child(node)
	node.position = at
	node.rotation = turn
	return node

static func rod(radius: float, height: float, sides: int = 16) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	return mesh

## A stepped flange with a rounded shoulder, r the tube's radius, h its height
## as a share of the link. Wide end up.
static func fitting(r: float, h: float) -> ArrayMesh:
	return turned(PackedVector2Array([
		Vector2(0.0, -h*0.5), Vector2(r*1.04, -h*0.5), Vector2(r*1.12, -h*0.42), Vector2(r*1.12, -h*0.10),
		Vector2(r*1.22, h*0.02), Vector2(r*1.22, h*0.16), Vector2(r*1.42, h*0.24), Vector2(r*1.42, h*0.44),
		Vector2(r*1.36, h*0.5), Vector2(0.0, h*0.5)]))

## The hinge: a drum across the arm, a bronze gear cap each side and a ring of
## bolts. Its axis is X.
static func hinge(joint: MeshInstance3D, r: float, width: float, dark: Material, bronze: Material, steel: Material) -> void:
	var w := width*0.5
	joint.mesh = turned(PackedVector2Array([
		Vector2(0.0, -w), Vector2(r*0.80, -w), Vector2(r*0.90, -w*0.90), Vector2(r*0.90, -w*0.62),
		Vector2(r, -w*0.55), Vector2(r, -w*0.12), Vector2(r*0.94, -w*0.08), Vector2(r*0.94, w*0.08),
		Vector2(r, w*0.12), Vector2(r, w*0.55), Vector2(r*0.90, w*0.62), Vector2(r*0.90, w*0.90),
		Vector2(r*0.80, w), Vector2(0.0, w)]), 40)
	joint.material_override = dark
	var cap := turned(PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(r*0.56, 0.0), Vector2(r*0.56, 0.012), Vector2(r*0.50, 0.018),
		Vector2(r*0.24, 0.018), Vector2(r*0.20, 0.030), Vector2(0.0, 0.030)]), 32)
	var bolt := rod(r*0.055, 0.014, 6)
	for side in [-1.0, 1.0]:
		part(joint, "GearCap", cap, bronze, Vector3(0, side*w, 0), Vector3(0.0 if side > 0.0 else PI, 0, 0))
		for i in range(10):
			var t := TAU*i/10.0
			part(joint, "Bolt", bolt, steel, Vector3(cos(t)*r*0.69, side*(w+0.004), sin(t)*r*0.69))

## Two conduits that leave one hinge, bow away from the tube and return.
static func conduit(radius: float, stand_off: float, bow: float, thick: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 28
	var sides := 10
	var at := func(i: int) -> Vector3:
		var u := float(i)/rings
		return Vector3(sin(u*TAU*1.5)*radius*0.10, lerpf(-0.47, 0.47, u), -(radius+stand_off+bow*pow(sin(u*PI), 0.6)))
	for i in range(rings):
		for k in range(sides):
			var quad := []
			for c in [[i, k], [i+1, k], [i+1, k+1], [i, k], [i+1, k+1], [i, k+1]]:
				var t: float = TAU*c[1]/sides
				var way := Vector3(cos(t), 0, sin(t))
				quad.append([at.call(c[0])+way*thick, way])
			for q in quad:
				tool.set_normal(q[1])
				tool.add_vertex(q[0])
	return tool.commit()
