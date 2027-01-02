extends RefCounted
## A mill that grinds red dust into iron rods and blows them into the sky (docs/WARMING_MK1.md).
## Twelve metres high: a hopper that scoops, a drum that grinds, a stack, and a wheel for the wind.

static func build(land: Node) -> Node3D:
	var out := Node3D.new()
	out.name = "Mill"
	var iron: StandardMaterial3D = land.metal(Color(0.40, 0.25, 0.19), 0.62, 0.75)
	var dark: StandardMaterial3D = land.metal(Color(0.10, 0.09, 0.09), 0.55, 0.6)
	var bright: StandardMaterial3D = land.metal(Color(0.66, 0.62, 0.58), 0.34, 0.9)
	var brass: StandardMaterial3D = land.metal(Color(0.72, 0.48, 0.22), 0.36, 0.9)
	# Four feet on uneven ground, and the drum between them.
	for i in range(4):
		var a := PI/4.0 + i*PI/2.0
		var way := Vector3(cos(a), 0, sin(a))
		land._strut(out, way*1.85 + Vector3.DOWN*0.5, way*0.85 + Vector3.UP*2.6, 0.085, iron)
		land._strut(out, way*1.60 + Vector3.UP*0.25, way.rotated(Vector3.UP, PI/2.0)*1.60 + Vector3.UP*0.25, 0.04, iron)
		land._part(out, land.rod(0.34, 0.10, 14, 0.26), dark, way*1.82 + Vector3.UP*0.02)
	land._part(out, land.rod(1.05, 1.5, 20), iron, Vector3(0, 2.3, 0))
	for y in [1.62, 2.3, 2.98]:
		land._part(out, land.rod(1.10, 0.09, 20), bright, Vector3(0, y, 0))
	land._part(out, land.rod(0.95, 0.7, 20, 0.50), iron, Vector3(0, 3.42, 0))
	# A chute from the ground up to the drum.
	land._part(out, land.rod(0.70, 0.55, 12, 0.34), brass, Vector3(1.75, 0.30, 0), Vector3(PI, 0, 0))
	land._strut(out, Vector3(1.75, 0.45, 0), Vector3(0.75, 2.35, 0), 0.20, brass)
	# The stack, with rings, and a mouth that widens.
	land._part(out, land.rod(0.42, 7.2, 18, 0.30), iron, Vector3(0, 7.2, 0))
	for y in [4.6, 6.4, 8.2, 10.0]:
		land._part(out, land.rod(0.47 - (y - 4.6)*0.015, 0.10, 18), bright, Vector3(0, y, 0))
	land._part(out, land.rod(0.30, 0.8, 18, 0.58), dark, Vector3(0, 11.1, 0))
	for i in range(3):
		var way := Vector3(cos(TAU*i/3.0), 0, sin(TAU*i/3.0))
		land._strut(out, way*2.6 + Vector3.DOWN*0.3, way*0.34 + Vector3.UP*8.2, 0.018, dark)
	# It lives from the wind: three curved sails round the stack.
	var wheel := Node3D.new()
	wheel.name = "Wheel"
	wheel.position = Vector3(0, 5.5, 0)
	out.add_child(wheel)
	for i in range(3):
		var a := TAU*i/3.0
		var way := Vector3(cos(a), 0, sin(a))
		land._part(wheel, land.rod(0.10, 1.9, 8, 0.10), bright, way*1.35, Vector3.ZERO)
		for y in [-0.75, 0.75]:
			land._strut(wheel, way*0.42 + Vector3.UP*y, way*1.35 + Vector3.UP*y, 0.03, bright)
		var sail := BoxMesh.new()
		sail.size = Vector3(0.05, 1.8, 0.62)
		land._part(wheel, sail, brass, way*1.35 + way.cross(Vector3.UP)*0.28, Vector3(0, -a + 0.45, 0))
	land.steam(out, Vector3(0, 11.4, 0), 26.0, 2.6, Color(0.74, 0.36, 0.22), 1.3)
	return out
