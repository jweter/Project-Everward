extends RefCounted
## The rift across the basin (docs/RIFT_HOP_MK1.md): a crack too wide for the
## tracks. Native keeps the wreck's centre 1.1 m, half its width, back from
## x 47.1 and 49.3, so no lip drawn here ever comes nearer than that.
## Presentation only.
const RockMaterial = preload("res://earned_eye/rock_material.gd")
const Surfaces = preload("res://earned_eye/surfaces.gd")
const GroundMaterial = preload("res://earned_eye/ground_material.gd")
const NEAR_LIP := 47.1
const FAR_LIP := 49.3
## The strip of open ground this mesh replaces, on the near sheet's half-metre grid.
const STRIP := Rect2(44.5, -56.0, 7.5, 96.0)
## Where it pinches shut, well past anywhere the wreck can go.
const ENDS := Vector2(-52.0, 36.0)
const PINCH := 15.0
const DEPTH := 13.0
const STEP := 0.0625
## Close together where the light and the eye still reach.
const LEVELS := [0.0, 0.06, 0.15, 0.27, 0.40, 0.54, 0.70, 0.86, 1.02, 1.20, 1.40, 1.60, 1.80, 2.05, 2.30, 2.60, 2.95, 3.35, 3.8, 4.4, 5.2, 6.2, 7.6, 10.0, 13.0]

## The same wander as rift_bend in everward_sim_core.hpp (native x is -z here).
static func bend_x(z: float) -> float:
	return 0.8*sin(-0.23*z) + 0.6*sin(-0.091*z + 1.3)

## 1 along the open stretch, 0 where it has closed.
static func gape(z: float) -> float:
	return smoothstep(0.0, PINCH, minf(z - ENDS.x, ENDS.y - z))

static func over(x: float, z: float, margin: float) -> bool:
	var at := x - bend_x(z)
	return at > NEAR_LIP - margin and at < FAR_LIP + margin and gape(z) > 0.0

static func mesh(height: Callable) -> ArrayMesh:
	var chip := FastNoiseLite.new()      # broken edges
	chip.seed = 0x52
	chip.frequency = 0.9
	chip.fractal_octaves = 4
	var bend := FastNoiseLite.new()      # slow wander of the walls below the lips
	bend.seed = 0x53
	bend.frequency = 0.10
	var bed := FastNoiseLite.new()       # which rock layers stand proud
	bed.seed = 0x54
	bed.frequency = 0.55
	bed.fractal_octaves = 3
	var joints := FastNoiseLite.new()    # blocks that have dropped out between joints
	joints.seed = 0x55
	joints.noise_type = FastNoiseLite.TYPE_CELLULAR
	joints.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	joints.fractal_type = FastNoiseLite.FRACTAL_NONE
	joints.frequency = 1.0
	var slumped := func(at: float, side: float) -> float:
		return smoothstep(0.10, 0.42, bend.get_noise_2d(at*2.6, side*90.0) + 0.16*chip.get_noise_2d(at*3.1, side*33.0))
	var rows: Array[PackedVector3Array] = []
	var count := roundi(STRIP.size.y/STEP) + 1
	for r in range(count):
		var z := STRIP.position.y + r*STEP
		var open := gape(z)
		var middle := (NEAR_LIP + FAR_LIP)*0.5 + bend_x(z)
		# The outer edges lie on straight lines between the ground sheet's points.
		var a := floorf(z/0.5)*0.5
		var t := (z - a)/0.5
		var left_y: float = lerpf(height.call(STRIP.position.x, a), height.call(STRIP.position.x, a + 0.5), t)
		var right_y: float = lerpf(height.call(STRIP.end.x, a), height.call(STRIP.end.x, a + 0.5), t)
		var row := PackedVector3Array()
		var far_side: Array[Vector3] = []
		for side: float in [-1.0, 1.0]:
			var bite := 0.32*pow(absf(chip.get_noise_2d(z*0.7, side*40.0))*1.8, 1.5) + 0.07*absf(chip.get_noise_2d(z*4.0, side*70.0))
			# In places the edge has broken and hangs as a shelf below the ground.
			var slump: float = slumped.call(z, side)
			var rim := lerpf(middle, (NEAR_LIP if side < 0.0 else FAR_LIP) + bend_x(z), open)
			var lip := lerpf(middle, (NEAR_LIP if side < 0.0 else FAR_LIP) + bend_x(z) - side*minf(bite + 0.52*slump, 0.86), open)
			var sag := (0.10 + 0.55*slump*(0.7 + 0.6*chip.get_noise_2d(z*0.8, side*55.0)))*open
			var edge_x := STRIP.position.x if side < 0.0 else STRIP.end.x
			var edge_y := left_y if side < 0.0 else right_y
			var pts: Array[Vector3] = [Vector3(edge_x, edge_y, z)]
			for s: float in [0.2, 0.4, 0.6, 0.75, 0.88, 0.95]:
				pts.append(Vector3(lerpf(edge_x, rim, s), edge_y - 0.05*s*s*s*s*open + 0.025*chip.get_noise_2d(z*4.0, s*30.0 + side)*sin(s*PI)*open, z))
			pts.append(Vector3(rim, edge_y - 0.06*open, z))
			# The shelf is rubble and broken steps, each part of it dropped its own way.
			for s: float in [0.12, 0.25, 0.38, 0.52, 0.66, 0.80, 0.92]:
				var own := chip.get_noise_3d(z*2.4, s*4.0, side*21.0)
				var block := joints.get_noise_2d(z*1.5 + own*0.4, s*2.2 + side*9.0)
				var fallen := smoothstep(0.0, 0.42, s + 0.30*block*slump)*(1.0 + 0.30*own) - 0.16*block*slump
				pts.append(Vector3(lerpf(rim, lip, s), edge_y - 0.06*open - sag*maxf(fallen, 0.0), z))
			var wander := 0.55*bend.get_noise_2d(z, side*3.0)
			for d: float in LEVELS:
				# Layers break back in steps; the crack narrows slowly on its way down.
				var ledge := bed.get_noise_2d(z*0.35, d*4.2 + side*19.0)
				var into := 0.03*d + smoothstep(0.0, 1.2, d)*(0.30*ledge + wander*minf(d*0.35, 1.0)) + 0.09*chip.get_noise_3d(z*2.2, d*3.0, side*11.0)*smoothstep(0.0, 0.3, d)
				into += (0.17*(0.5 + 0.5*joints.get_noise_3d(z*1.1 + 0.25*chip.get_noise_2d(z*2.0, d), d*1.7, side*13.0)) + 0.07*chip.get_noise_3d(z*7.0, d*8.0, side*17.0))*smoothstep(0.05, 0.4, d)
				# The side of a slump is ragged all the way down, not one sheer plane.
				if d > 0.0:
					var aside := (1.5*chip.get_noise_2d(d*1.6, side*61.0) + 0.5*joints.get_noise_2d(d*2.1, side*67.0))*smoothstep(0.0, 0.5, d)
					into += 0.52*(float(slumped.call(z + aside, side)) - slump)
				# It may lean out over the crack a little, easing to a stop, never cut flat.
				if into < 0.0:
					into = -0.25*tanh(-into/0.25)
				var x: float = lip - side*into*open
				var room := side*(x - middle)
				if room < 0.30:
					room = 0.02 + 0.28*exp((room - 0.30)/0.28)
				x = middle + side*room
				pts.append(Vector3(x, edge_y - 0.06*open - sag - d*open, z))
			if side < 0.0:
				for p in pts:
					row.append(p)
			else:
				far_side = pts
		far_side.reverse()
		for p in far_side:
			row.append(p)
		rows.append(row)
	var width := rows[0].size()
	var verts := PackedVector3Array()
	for row in rows:
		verts.append_array(row)
	var index := PackedInt32Array()
	for r in range(rows.size() - 1):
		for i in range(width - 1):
			var k := r*width + i
			index.append_array([k, k + 1, k + width + 1, k, k + width + 1, k + width])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for k in range(verts.size()):
		var v := verts[k]
		var drop: float = maxf(maxf(rows[k/width][0].y, rows[k/width][width - 1].y) - v.y, 0.0)
		# Alpha runs out where the lip breaks: 8-bit green is too coarse for that.
		st.set_color(Color(1, smoothstep(0.08, 2.6, drop), 0, 1.0 - smoothstep(0.0, 0.09, drop)))
		st.add_vertex(v)
	for i in index:
		st.add_index(i)
	st.generate_normals()
	return st.commit()

static var _mesh: ArrayMesh

static func build(height: Callable) -> MeshInstance3D:
	if _mesh == null:
		_mesh = mesh(height)
	var node := MeshInstance3D.new()
	node.name = "Rift"
	node.mesh = _mesh
	node.material_override = GroundMaterial.shared()
	for block in chockstones(height):
		node.add_child(block)
	return node

## Blocks that fell in and jammed: they show how deep the crack is.
static func chockstones(height: Callable) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x5C
	var rock := RockMaterial.make(Color(0.30, 0.265, 0.235), 0.55)
	var z := ENDS.x + 12.0
	while z < ENDS.y - 12.0:
		z += rng.randf_range(2.6, 7.5)
		var size := rng.randf_range(0.65, 1.15)
		var stone := MeshInstance3D.new()
		stone.name = "Chockstone"
		stone.mesh = Surfaces.rock(rng.randi() % Surfaces.KINDS, 3)
		stone.material_override = rock
		stone.basis = (Basis(Vector3.UP, rng.randf()*TAU)*Basis(Vector3.RIGHT, rng.randf_range(-0.7, 0.7))).scaled(Vector3(size, size*0.8, size))
		var x := (NEAR_LIP + FAR_LIP)*0.5 + bend_x(z)
		stone.position = Vector3(x + rng.randf_range(-0.35, 0.35), float(height.call(STRIP.position.x, z)) - rng.randf_range(1.6, 2.8) - size*0.6, z)
		out.append(stone)
	return out
