extends MeshInstance3D
## The broken natural arch that carries the authored specimens (graphics
## pass 3). The eleven specimens lie on one circle in the plane x = -1.2587,
## so the rock behind them is a curved rib following that circle, instead of
## eleven free-standing planks. Presentation only: no collision body, and it
## stays behind the shelves (x < FACE) and outside the arm's side of the
## circle, so the acquisition path and the view to the work floor stay open.

const CENTER := Vector2(-1.2, -0.92)  # Godot (z, y) of the specimen circle
const RADIUS := 3.2436
const FACE := -1.44
const INNER := RADIUS - 0.13
const ALONG := 74
const AROUND := 28
## Finer rows and columns per authored one.
const FINE := 4
const FOOT := 68.0
const TIP := -83.0

static func on_circle(degrees: float, radius: float) -> Vector2:
	var a := deg_to_rad(degrees)
	return CENTER + Vector2(-cos(a), -sin(a))*radius

func build(_floor_y: float, mat: Material) -> void:
	name = "SpecimenArch"
	var noise := FastNoiseLite.new()
	noise.seed = 0x51A7
	noise.frequency = 0.42
	noise.fractal_octaves = 3
	var rows: Array[PackedVector3Array] = []
	for i in range(ALONG + 1):
		var t := float(i)/float(ALONG)
		var degrees := lerpf(FOOT, TIP, t)
		# Heavy foot, a narrow waist (the first eye sees the far native rocks
		# past it), then a broken overhang.
		var width := lerpf(2.6, 0.95, smoothstep(0.0, 0.40, t)) + 0.55*exp(-pow((t - 0.02)/0.10, 2.0))
		var depth := 0.75 + 0.75*smoothstep(0.10, 0.32, t)*(1.0 - 0.55*smoothstep(0.55, 1.0, t))
		var close := 1.0 - 0.45*smoothstep(0.975, 1.0, t)
		width *= close
		depth *= close
		# One bite per cross-section shapes the outer silhouette, so the face
		# in front never folds over itself.
		var rim := on_circle(degrees, INNER + width)
		var bite := 0.75*clampf(0.5 + 1.1*noise.get_noise_2d(rim.x*1.8, rim.y*1.8), 0.0, 1.0)
		var row := PackedVector3Array()
		for s in range(AROUND):
			var a := TAU*float(s)/float(AROUND)
			# Rounded-square section: u along the radius, v into the rock (-x).
			var c := cos(a)
			var d := sin(a)
			var k := lerpf(1.0, 1.0/maxf(absf(c), absf(d)), 0.72)
			var u := 0.5 + 0.5*c*k
			var v := 0.5 + 0.5*d*k
			# Uneven joints: no straight rows across the face, ends stay put.
			var along := degrees
			if i > 0 and i < ALONG:
				along += 0.85*sin(float(i*7 + s*13))
			var ring := on_circle(along, INNER + width*u)
			var p := Vector3(FACE - depth*v, ring.y, ring.x)
			var lump := 0.5 + 0.5*noise.get_noise_3d(p.x, p.y, p.z)
			# Bedding: harder layers stand proud of softer ones at fixed heights.
			var layer := p.y*1.5 + 0.8*noise.get_noise_2d(p.z*0.7, 9.0)
			var bed := 0.5 + 0.5*noise.get_noise_1d(floorf(layer)*37.0)
			var lip := smoothstep(0.0, 0.5, layer - floorf(layer))
			# Erosion only removes rock: inward from the back and outer sides.
			var cut := clampf(0.70*lump + 0.10*bed*lip, 0.0, 0.92)
			u -= bite*maxf(u - 0.30, 0.0)
			v -= cut*maxf(v - 0.25, 0.0)
			# The front face keeps close to the shelves beside the circle.
			v += (0.16*lump + 0.10*bed*lip)*(1.0 - v)*smoothstep(0.20, 0.75, u)
			ring = on_circle(along, INNER + width*u)
			row.append(Vector3(FACE - depth*v, ring.y, ring.x))
		rows.append(row)
	rows = _weathered(rows)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var around := rows[0].size()
	for i in range(rows.size() - 1):
		for s in range(around):
			var n := (s + 1) % around
			for v in [rows[i][s], rows[i + 1][n], rows[i][n], rows[i][s], rows[i + 1][s], rows[i + 1][n]]:
				st.add_vertex(v)
	for end in [0, rows.size() - 1]:
		var mid := Vector3.ZERO
		for p in rows[end]:
			mid += p/float(around)
		for s in range(around):
			var n := (s + 1) % around
			for v in ([mid, rows[end][s], rows[end][n]] if end == 0 else [mid, rows[end][n], rows[end][s]]):
				st.add_vertex(v)
	st.index()
	st.generate_normals()
	mesh = st.commit()
	material_override = mat

## The authored shape, rounded and then broken again at hand size: spalls and
## worn beds cut inward only, and nothing comes forward of the shelves.
func _weathered(rows: Array[PackedVector3Array]) -> Array[PackedVector3Array]:
	var chip := FastNoiseLite.new()
	chip.seed = 0x51D3
	chip.noise_type = FastNoiseLite.TYPE_CELLULAR
	chip.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	chip.fractal_type = FastNoiseLite.FRACTAL_NONE
	chip.frequency = 1.3
	var wear := FastNoiseLite.new()
	wear.seed = 0x51D5
	wear.frequency = 1.2
	wear.fractal_octaves = 4
	var fine: Array[PackedVector3Array] = []
	for r in range((rows.size() - 1)*FINE + 1):
		var a := mini(r/FINE, rows.size() - 2)
		var t := float(r - a*FINE)/FINE
		var before: PackedVector3Array = rows[maxi(a - 1, 0)]
		var after: PackedVector3Array = rows[mini(a + 2, rows.size() - 1)]
		var ring := PackedVector3Array()
		var mid := Vector3.ZERO
		for s in range(AROUND):
			ring.append(rows[a][s].cubic_interpolate(rows[a + 1][s], before[s], after[s], t))
			mid += ring[s]/float(AROUND)
		var row := PackedVector3Array()
		for c in range(AROUND*FINE):
			var s := c/FINE
			var p := ring[s].cubic_interpolate(ring[(s + 1) % AROUND], ring[(s + AROUND - 1) % AROUND], ring[(s + 2) % AROUND], float(c - s*FINE)/FINE)
			var cut := 0.11*(0.5 + 0.5*wear.get_noise_3d(p.x*1.5, p.y*3.0, p.z*1.5)) + 0.10*(1.0 - smoothstep(0.0, 0.35, 1.0 + chip.get_noise_3d(p.x, p.y*1.9, p.z)))
			# The face that carries the shelves, and the rim just inside their
			# circle, stay whole: every shelf is rooted in rock.
			var out := Vector2(p.z, p.y).distance_to(CENTER) - RADIUS
			cut *= maxf(lerpf(0.35, 1.0, smoothstep(0.02, 0.30, FACE - p.x))*smoothstep(0.10, 0.45, out), smoothstep(0.30, 0.55, FACE - p.x))
			p += (mid - p).normalized()*cut
			p.x = minf(p.x, FACE)
			row.append(p)
		fine.append(row)
	return fine
