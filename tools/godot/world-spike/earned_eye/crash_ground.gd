extends Node3D
## Graphics pass 2: presentation-only ground dressing for the crash-site opening
## (GRAPHICS_SCALABILITY_STANDARD, VISUAL_DIRECTION terrain standard).
## Adds rubble mounds that seat the native collision rocks on the basin floor,
## seeded regolith scatter, and a distant broken ridgeline so the horizon is
## not a ruler-flat cut. Nothing here is native collision, a specimen, a
## deposit or information: no body is added, the scatter has no physics, and
## every placement keeps clear of specimens, shelves, the outcrop, its
## pickup point and the storage cache. Scatter density scales with the graphics preset; mounds and
## ridges are cheap and present at every preset so Low still reads as grounded.

const CrashSite = preload("res://earned_eye/crash_site.gd")
const SEED := 0x45E7
## Scatter keeps this far (m, horizontal) from specimens, shelves and the outcrop.
const CLEARANCE := 0.45
const SCATTER_INNER := 1.2
const SCATTER_OUTER := 24.0
const RIDGE_INNER := 26.0
const RIDGE_OUTER := 58.0
const RIDGE_SEGMENTS := 180
const RIDGE_RINGS := 8

var floor_y := -3.75
var keep_clear: Array[Vector3] = []
var clear_zones: Array = []
var rock_bodies: Array[Dictionary] = []
var mounds: Array[MeshInstance3D] = []
var ridge: MeshInstance3D
var scatter: Array[MultiMeshInstance3D] = []
var placed: PackedVector3Array = PackedVector3Array()

## site: the built crash_site node (its material() and floor level are reused).
func build(site: Node3D, sources: Array, preset: Dictionary) -> void:
	floor_y = site.floor_surface_y
	keep_clear.clear()
	for source in sources:
		keep_clear.append(CrashSite.point(source["position"]))
	for id in site.shelves:
		keep_clear.append((site.shelves[id] as Node3D).position)
	for id in site.buttresses:
		keep_clear.append((site.buttresses[id] as Node3D).position)
	keep_clear.append(CrashSite.point(CrashSite.OUTCROP["native"]))
	keep_clear.append(CrashSite.point(CrashSite.OUTCROP["pickup"]))
	# The storage cache grows walls around its native sphere; keep its whole
	# build ring clear, not just the centre.
	clear_zones = [{"center":CrashSite.point(CrashSite.CACHE["native"]),"radius":float(CrashSite.CACHE["radius"])*2.0}]
	rock_bodies.clear()
	for rock in CrashSite.ROCKS:
		rock_bodies.append({"center":CrashSite.point(rock["native"]),"radius":float(rock["radius"])})
	var rubble: Material = site.material(Color(0.33,0.31,0.28))
	# Stones and far ridges are a few pixels each in the first eye, or fogged:
	# a plain lit material costs far less than the procedural rock shader.
	var stone := _plain(Color(0.36,0.34,0.31), 0.95)
	var ridge_mat := _plain(Color(0.22,0.215,0.205), 1.0)
	for rock in rock_bodies:
		mounds.append(_mound(rock["center"], rock["radius"], rubble))
	ridge = _ridge(ridge_mat)
	_scatter(int(preset.get("scatter", 0)), stone)

func _plain(color: Color, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m

# A low rubble apron from the floor up into the lower hemisphere of a native
# rock, so the authoritative sphere reads as seated rather than hovering.
# The apron's peak ends inside the sphere's lower third, well below its
# equator, so the rock's own silhouette and size are unchanged.
func _mound(center: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var noise := FastNoiseLite.new()
	noise.seed = SEED + int(center.x*31.0 + center.z*17.0)
	noise.frequency = 1.6
	var bottom := center.y - radius
	var top := minf(center.y - radius*0.65, center.y)
	var rise := top - floor_y
	var base_radius := radius*1.9 + maxf(0.0, bottom - floor_y)*1.2
	var rings := 9
	var segments := 28
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid: Array[PackedVector3Array] = []
	for r in range(rings + 1):
		var f := float(r)/float(rings)
		var row := PackedVector3Array()
		for s in range(segments):
			var a := TAU*float(s)/float(segments)
			var dir := Vector2(cos(a), sin(a))
			var jag := 1.0 + 0.22*noise.get_noise_2d(dir.x*2.0, dir.y*2.0)
			var rr := base_radius*f*jag
			# Talus profile: steep near the rock, long gentle skirt.
			var h := rise*pow(1.0 - f, 1.6)
			h += 0.08*radius*noise.get_noise_2d(dir.x*rr*3.0, dir.y*rr*3.0)*(1.0 - f)
			if r == rings:
				h = -0.02
			row.append(Vector3(center.x + dir.x*maxf(rr, 0.001), floor_y + h, center.z + dir.y*maxf(rr, 0.001)))
		grid.append(row)
	for r in range(rings):
		for s in range(segments):
			var t := (s + 1) % segments
			_quad(st, grid[r][s], grid[r][t], grid[r + 1][t], grid[r + 1][s])
	st.generate_normals()
	var node := MeshInstance3D.new()
	node.name = "RubbleApron"
	node.mesh = st.commit()
	node.material_override = mat
	add_child(node)
	return node

# Upward-facing quad wound for Godot's clockwise front faces seen from above.
func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v in [a, c, b, a, d, c]:
		st.add_vertex(v)

# A broken ring of low ridges and buttes well outside every native body; the
# depth haze softens it into the background instead of a hard line.
func _ridge(mat: Material) -> MeshInstance3D:
	var noise := FastNoiseLite.new()
	noise.seed = SEED
	noise.frequency = 0.9
	noise.fractal_octaves = 4
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid: Array[PackedVector3Array] = []
	for r in range(RIDGE_RINGS + 1):
		var f := float(r)/float(RIDGE_RINGS)
		var row := PackedVector3Array()
		for s in range(RIDGE_SEGMENTS):
			var a := TAU*float(s)/float(RIDGE_SEGMENTS)
			var dir := Vector2(cos(a), sin(a))
			var rr := lerpf(RIDGE_INNER, RIDGE_OUTER, f)
			# Broad rolling crests with a few flat-topped mesas; eroded, not spiky.
			var crest := clampf(0.5 + 0.6*noise.get_noise_2d(dir.x*1.4, dir.y*1.4), 0.0, 1.0)
			var mesa := smoothstep(0.58, 0.68, 0.5 + 0.5*noise.get_noise_2d(dir.x*3.0 + 40.0, dir.y*3.0))
			var profile := smoothstep(0.0, 0.6, f)*(1.0 - 0.3*smoothstep(0.8, 1.0, f))
			var h := profile*(0.8 + 4.2*smoothstep(0.0, 1.0, crest)) + smoothstep(0.25, 0.5, f)*2.6*mesa
			h += 0.35*noise.get_noise_2d(dir.x*rr*0.25, dir.y*rr*0.25)*profile
			if r == 0:
				h = -0.05
			row.append(Vector3(dir.x*rr, floor_y + h, dir.y*rr))
		grid.append(row)
	for r in range(RIDGE_RINGS):
		for s in range(RIDGE_SEGMENTS):
			var t := (s + 1) % RIDGE_SEGMENTS
			_quad(st, grid[r][s], grid[r][t], grid[r + 1][t], grid[r + 1][s])
	st.generate_normals()
	var node := MeshInstance3D.new()
	node.name = "DistantRidges"
	node.mesh = st.commit()
	node.material_override = mat
	# Far, large and static: its shadow would only darken the basin edge.
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func _stone_mesh(rng: RandomNumberGenerator) -> Mesh:
	var sphere := SphereMesh.new()
	sphere.radial_segments = 6
	sphere.rings = 3
	var arrays := sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	# Jitter shared positions identically so the faceted stone stays closed.
	var offsets := {}
	for i in range(verts.size()):
		var key := Vector3i(roundi(verts[i].x*1000.0), roundi(verts[i].y*1000.0), roundi(verts[i].z*1000.0))
		if not offsets.has(key):
			offsets[key] = 0.78 + 0.34*rng.randf()
		verts[i] *= offsets[key]
		verts[i].y *= 0.62
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in index:
		st.add_vertex(verts[i])
	st.generate_normals()
	return st.commit()

func clear_of_bodies(p: Vector3, size: float) -> bool:
	var flat := Vector2(p.x, p.z)
	for k in keep_clear:
		if flat.distance_to(Vector2(k.x, k.z)) < CLEARANCE + size:
			return false
	for rock in rock_bodies + clear_zones:
		var c: Vector3 = rock["center"]
		if flat.distance_to(Vector2(c.x, c.z)) < float(rock["radius"])*1.05 + size:
			return false
	return true

# Seeded so every run, preset change and screenshot shows the same ground.
# Stones gather in patches (a low-frequency acceptance field) rather than
# an even sprinkle, and most sit near the probe where they are resolved.
func _scatter(count: int, mat: Material) -> void:
	placed = PackedVector3Array()
	if count <= 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var patches := FastNoiseLite.new()
	patches.seed = SEED + 7
	patches.frequency = 0.22
	# Variants 0-2 are pebbles (no shadow); 3-4 are cobbles that cast one.
	var variants := 5
	var transforms: Array = []
	for v in range(variants):
		transforms.append([])
	var tries := 0
	while placed.size() < count and tries < count*8:
		tries += 1
		var r := lerpf(SCATTER_INNER, SCATTER_OUTER, pow(rng.randf(), 2.0))
		var a := rng.randf()*TAU
		var p := Vector3(cos(a)*r, floor_y, sin(a)*r)
		if rng.randf() > 0.15 + 0.85*smoothstep(-0.2, 0.45, patches.get_noise_2d(p.x, p.z)):
			continue
		var big := rng.randf() < 0.14
		var size := rng.randf_range(0.12, 0.34) if big else rng.randf_range(0.02, 0.08)
		size *= lerpf(1.0, 1.7, r/SCATTER_OUTER)
		if not clear_of_bodies(p, size):
			continue
		var basis := Basis(Vector3.UP, rng.randf()*TAU)*Basis(Vector3.RIGHT, rng.randf_range(-0.25, 0.25))
		basis = basis.scaled(Vector3.ONE*size)
		# Partly buried: stones sink 10-45% of their height into the regolith.
		p.y = floor_y + size*0.62*rng.randf_range(0.10, 0.45)
		var v := 3 + rng.randi() % 2 if big else rng.randi() % 3
		transforms[v].append(Transform3D(basis, p))
		placed.append(p)
	for v in range(variants):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _stone_mesh(rng)
		mm.instance_count = transforms[v].size()
		for i in range(transforms[v].size()):
			mm.set_instance_transform(i, transforms[v][i])
		var node := MultiMeshInstance3D.new()
		node.name = "RegolithScatter%d" % v
		node.multimesh = mm
		node.material_override = mat
		# Pebble shadows are sub-pixel in the first eye; only cobbles cast one.
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if v >= 3 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		scatter.append(node)
