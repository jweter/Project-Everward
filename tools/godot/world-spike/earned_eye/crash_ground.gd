extends Node3D
## Graphics pass 2: presentation-only ground dressing for the crash-site opening
## (GRAPHICS_SCALABILITY_STANDARD, VISUAL_DIRECTION terrain standard).
## Adds rubble mounds that seat the native collision rocks on the basin floor,
## seeded broken rock, and the baked landform out to the far range. Nothing here is native collision, a specimen, a
## deposit or information: no body is added, the scatter has no physics, and
## every placement keeps clear of specimens, shelves, the outcrop, its
## pickup point and the storage cache. Scatter density scales with the graphics preset; the
## land itself is the same at every preset.

const CrashSite = preload("res://earned_eye/crash_site.gd")
const HullDetail = preload("res://earned_eye/hull_detail.gd")
const Grit = preload("res://earned_eye/grit.gd")
const TrackMarks = preload("res://earned_eye/track_marks.gd")
const Surfaces = preload("res://earned_eye/surfaces.gd")
const GroundMaterial = preload("res://earned_eye/ground_material.gd")
const Rift = preload("res://earned_eye/rift.gd")
const SEED := 0x45E7
## Scatter keeps this far (m, horizontal) from specimens, shelves and the outcrop.
const CLEARANCE := 0.45
const SCATTER_INNER := 1.2
const SCATTER_OUTER := 60.0
## Open ground swells gently; the work area and every body stay on the floor.
const LEVEL_MARGIN := 1.4
## The drawn land: fine around everywhere the wreck can go, coarser outward to
## the far range. Scene x, z; every edge lies on the next sheet's grid.
const NEAR := Rect2(-32, -56, 104, 96)
const MIDDLE := Rect2(-112, -136, 264, 256)
const FAR := Rect2(-360, -384, 760, 752)
## The wreck's rock spine (Godot x across, z along the native drive line).
## The native probe drives level at native z 0 while every native body in the
## basin sits ~3.75 m lower, so the wreck rests on a bedrock spine whose crest
## is just under its lowest hull part (the mount adapter, y -0.99). The crest's
## left edge stops at x -0.30 so the first eye keeps a clear line of sight down
## to every work point on the arm side (outcrop, pickup, cache, station, bot
## route); the hull overhangs that edge like a wreck lodged on a scarp lip.
const SPINE_TOP := -1.0
const SPINE_LEFT := -0.30
const SPINE_RIGHT := 0.95
const SPINE_RIGHT_BASE := 5.1
const SPINE_BACK := 9.0
const SPINE_FRONT := -12.5
const SPINE_TAPER := 3.4  # behind the wreck
const FRONT_TAPER := 1.5  # shorter: a native rock stands just beyond
const HULL_UNDERSIDE := -0.77
const SPINE_STEP := 0.22
const SCARP_LEVELS := 14
## The ramp down the talus and the level floor beyond it. The native drive holds
## the wreck's height on exactly this ground (everward_sim_core.hpp, ground_level).
const RAMP_TOP := 0.80
const RAMP_FOOT := 11.2
const RAMP_BLEND := 1.0
const RAMP_HALF := 1.2      # for the hull's centre
const RAMP_WIDTH := 2.5     # half-width of the packed rock
const RAMP_COLUMNS := 57
const RAMP_BANK := 3.6      # how far the loose sides run out at full height
const ROAM := Rect2(5.2, -30.0, 43.0, 48.0)  # scene x, z
const ROAM_FAR := Rect2(49.2, -28.0, 20.0, 42.0)  # the floor beyond the rift

var floor_y := -3.75
# Three crest points (lip, ledge, far edge) for each cross-section of the spine.
var crest: Array[PackedVector3Array] = []
var flank: Array[PackedVector3Array] = []
# Fallen blocks as (x, size, z).
var talus: PackedVector3Array = []
var cradle: Array[MeshInstance3D] = []
var keep_clear: Array[Vector3] = []
var clear_zones: Array = []
var rock_bodies: Array[Dictionary] = []
var mounds: Array[MeshInstance3D] = []
var middle_land: MeshInstance3D
var far_land: MeshInstance3D
var terrain: MeshInstance3D
var level_zones: Array[Vector3] = []
var spine: MeshInstance3D
var ramp: MeshInstance3D
var grit: Node3D
var ramp_rows: Array[PackedVector3Array] = []
var scatter: Array[MultiMeshInstance3D] = []
var far_scatter := {}   # the same stones for a distance, by their place in scatter
var stones: Array = []             # where each of them lies, node by node
## Bounds of everything a stone must keep clear of.
var work_area := Rect2()
var placed: PackedVector3Array = PackedVector3Array()

## site: the built crash_site node (its material() and floor level are reused).
func build(site: Node3D, sources: Array, preset: Dictionary) -> void:
	floor_y = site.floor_surface_y
	keep_clear.clear()
	for source in sources:
		keep_clear.append(CrashSite.point(source["position"]))
	for id in site.shelves:
		keep_clear.append((site.shelves[id] as Node3D).position)
	keep_clear.append(CrashSite.point(CrashSite.OUTCROP["native"]))
	keep_clear.append(CrashSite.point(CrashSite.OUTCROP["pickup"]))
	# The storage cache grows walls around its native sphere; keep its whole
	# build ring clear, not just the centre.
	clear_zones = [{"center":CrashSite.point(CrashSite.CACHE["native"]),"radius":float(CrashSite.CACHE["radius"])*2.0},
		{"center":CrashSite.point(CrashSite.STATION["native"]),"radius":float(CrashSite.STATION["radius"])*3.0}]
	# The worker bot's route, sampled every 0.2 m with its body plus margin.
	var route: Array = CrashSite.BOT["route"]
	for i in range(0, route.size() - 3, 3):
		var a := CrashSite.point([route[i], route[i + 1], route[i + 2]])
		var b := CrashSite.point([route[i + 3], route[i + 4], route[i + 5]])
		var steps := maxi(1, ceili(a.distance_to(b)/0.2))
		for k in range(steps + 1):
			clear_zones.append({"center":a.lerp(b, float(k)/float(steps)),"radius":float(CrashSite.BOT["radius"]) + 0.2})
	for rock in CrashSite.floor_rocks():
		clear_zones.append({"center":CrashSite.point(rock["native"]),"radius":float(rock["radius"])*1.5})
	rock_bodies.clear()
	for rock in CrashSite.ROCKS:
		rock_bodies.append({"center":CrashSite.point(rock["native"]),"radius":float(rock["radius"])})
	# The arch foot, and the survey bot's route and site, stay level and clear.
	clear_zones.append({"center":Vector3(-1.75, floor_y, -3.9),"radius":0.75})
	var scout: Array = CrashSite.SCOUT["route"]
	for i in range(0, scout.size() - 3, 3):
		var a := CrashSite.point([scout[i], scout[i + 1], scout[i + 2]])
		var b := CrashSite.point([scout[i + 3], scout[i + 4], scout[i + 5]])
		var steps := maxi(1, ceili(a.distance_to(b)/0.2))
		for k in range(steps + 1):
			clear_zones.append({"center":a.lerp(b, float(k)/float(steps)),"radius":float(CrashSite.SCOUT["radius"]) + 0.2})
	var spots: Array = clear_zones + rock_bodies + keep_clear.map(func(k): return {"center":k,"radius":CLEARANCE})
	work_area = Rect2(spots[0]["center"].x, spots[0]["center"].z, 0, 0)
	for spot in spots:
		work_area = work_area.merge(Rect2(spot["center"].x, spot["center"].z, 0, 0).grow(float(spot["radius"])*1.1 + 0.1))
	# Horizontal discs (x, z, radius) where the ground stays exactly on the
	# native floor: the whole arm-side work area and every native body.
	level_zones.clear()
	level_zones.append(Vector3(-1.6, -2.4, 3.6))
	level_zones.append(Vector3(-3.6, -4.6, 2.2))
	for rock in rock_bodies:
		var c: Vector3 = rock["center"]
		level_zones.append(Vector3(c.x, c.z, float(rock["radius"])*2.6))
	var stone: Material = site.material(Color(0.255,0.232,0.225), 0.75)
	# Loose stones: broken faces, and less dust than the bedrock keeps.
	for look in [["loose", 1.0], ["facet", 0.8], ["dust", 0.24]]:
		(stone as ShaderMaterial).set_shader_parameter(look[0], look[1])
	for rock in rock_bodies:
		mounds.append(_mound(rock["center"], rock["radius"], GroundMaterial.feathered()))
	terrain = _land("BasinGround", NEAR, 0.5, 2.0, Rift.STRIP)
	add_child(Rift.build(ground_y))
	middle_land = _land("BasinRim", MIDDLE, 2.0, 4.0, NEAR)
	far_land = _land("FarRange", FAR, 4.0, 0.0, MIDDLE)
	# The flat authored slab stays as the floor reference but is no longer drawn.
	var slab := site.get_node_or_null("BasinFloor") as Node3D
	if slab != null:
		slab.hide()
	var bedrock: ShaderMaterial = site.material(Color(0.37,0.325,0.295), 0.5)
	bedrock.set_shader_parameter("beds", 0.7)
	spine = _spine(bedrock)
	ramp = _ramp(GroundMaterial.feathered())
	_cradle(stone)
	_scatter(int(preset.get("scatter", 0)), stone)
	_debris(int(preset.get("scatter", 0)) > 0)
	grit = Grit.new()
	add_child(grit)
	grit.setup(self, stone, preset)

## 0 on the level work floor and native bodies, 1 on open ground.
func openness(x: float, z: float) -> float:
	var open := 1.0
	for zone in level_zones:
		open = minf(open, smoothstep(0.0, LEVEL_MARGIN*2.5, Vector2(x - zone.x, z - zone.y).length() - zone.z))
	# The spine and its talus also meet the ground at floor level.
	var dx := maxf(maxf(SPINE_LEFT - 0.6 - x, x - SPINE_RIGHT_BASE - 0.2), 0.0)
	var dz := maxf(maxf(SPINE_FRONT - FRONT_TAPER - z, z - SPINE_BACK - SPINE_TAPER), 0.0)
	open = minf(open, smoothstep(0.0, LEVEL_MARGIN*2.5, Vector2(dx, dz).length()))
	# Level wherever the wreck can drive.
	for floor_area in [ROAM, ROAM_FAR]:
		var rx := maxf(maxf(floor_area.position.x - x, x - floor_area.end.x), 0.0)
		var rz := maxf(maxf(floor_area.position.y - z, z - floor_area.end.y), 0.0)
		open = minf(open, smoothstep(0.0, LEVEL_MARGIN*2.5, Vector2(rx, rz).length()))
	return open

## Drop of the ramp's surface below the crest at scene x.
static func ramp_drop(x: float) -> float:
	var full := SPINE_TOP + 3.75
	var grade := full/(RAMP_FOOT - RAMP_TOP - RAMP_BLEND)
	var d := clampf(x - RAMP_TOP, 0.0, RAMP_FOOT - RAMP_TOP)
	var up := RAMP_FOOT - RAMP_TOP - d
	if d < RAMP_BLEND:
		return grade*d*d/(2.0*RAMP_BLEND)
	if up < RAMP_BLEND:
		return full - grade*up*up/(2.0*RAMP_BLEND)
	return grade*(d - RAMP_BLEND/2.0)

static func on_ramp_footprint(p: Vector3, margin: float) -> bool:
	return p.x < RAMP_FOOT + margin and p.x > 0.0 and absf(p.z) < RAMP_WIDTH + RAMP_BANK + margin

## Broken rock packed into a slope: a worn track the wreck fits on, loose banks each side.
func _ramp(mat: Material) -> MeshInstance3D:
	var noise := FastNoiseLite.new()
	noise.seed = SEED + 23
	noise.frequency = 0.55
	noise.fractal_octaves = 3
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	# Red tells the ground shader this mesh's own slope rules here.
	st.set_color(Color(1, 0, 0))
	var rows: Array[PackedVector3Array] = []
	# It starts as a dusting over the crest, so no step shows where the two meet.
	var x := 0.04
	while x < RAMP_FOOT + 1.3:
		var top := SPINE_TOP - ramp_drop(x)
		var height := maxf(top - floor_y, 0.0)
		var row := PackedVector3Array()
		for i in range(RAMP_COLUMNS):
			var u := 2.0*i/(RAMP_COLUMNS - 1.0) - 1.0
			var side := signf(u)
			var a := absf(u)
			var edge := RAMP_WIDTH + 0.45*noise.get_noise_2d(x*0.9, side*47.0)
			var bank := RAMP_BANK*(0.25 + 0.75*height/2.75)*(1.0 + 0.45*noise.get_noise_2d(x*1.1, side*31.0))
			var z := side*(a/0.5*edge if a < 0.5 else edge + (a - 0.5)/0.5*bank)
			# The track only ever dips below the native ground line: two worn
			# ruts, and rough grit between them.
			var rut := exp(-pow((absf(z) - 0.62)/0.24, 2.0))
			var y := top - 0.03*rut*smoothstep(0.7, 1.6, x) - 0.07*(0.5 + 0.5*noise.get_noise_2d(x*3.0, z*3.0))*smoothstep(0.7, 1.6, x)
			var f := clampf((absf(z) - edge*0.86)/(bank + edge*0.14), 0.0, 1.0)
			y -= height*smoothstep(0.0, 1.0, f)
			y += 0.75*minf(height, 1.0)*sin(f*PI)*noise.get_noise_2d(x*1.7, z*1.7)
			y -= 0.10*(1.0 - smoothstep(0.0, 0.42 + 0.30*noise.get_noise_2d(z*2.3, 9.0), x - 0.04))
			if a >= 0.999 or x > RAMP_FOOT + 1.0:
				y = floor_y - 0.12
			row.append(Vector3(x, maxf(y, floor_y - 0.12), z))
		rows.append(row)
		x += 0.16
	for r in range(rows.size() - 1):
		# Blue: how thinly it lies where it runs out over the crest.
		st.set_color(Color(1, 0, 1.0 - smoothstep(0.0, 7.0, float(r))))
		for i in range(RAMP_COLUMNS - 1):
			_quad(st, rows[r][i], rows[r][i + 1], rows[r + 1][i + 1], rows[r + 1][i])
	ramp_rows = rows
	st.index()
	st.generate_normals()
	var node := MeshInstance3D.new()
	node.name = "WreckRamp"
	node.layers |= TrackMarks.LAND_LAYER
	node.mesh = st.commit()
	node.material_override = mat
	add_child(node)
	return node

## The lowest drawn ramp surface under a stone, so nothing stands on air.
func ramp_y(x: float, z: float, reach: float) -> float:
	var lowest := INF
	for dx: float in [-reach, 0.0, reach]:
		var row := ramp_rows[clampi(roundi((x + dx - 0.04)/0.16), 0, ramp_rows.size() - 1)]
		for dz: float in [-reach, 0.0, reach]:
			var at := z + dz
			for i in range(row.size() - 1):
				if at >= row[i].z and at <= row[i + 1].z:
					lowest = minf(lowest, lerpf(row[i].y, row[i + 1].y, inverse_lerp(row[i].z, row[i + 1].z, at)))
					break
	return floor_y if lowest == INF else lowest

func ground_y(x: float, z: float) -> float:
	var open := openness(x, z)
	return floor_y if open <= 0.0 else floor_y + Surfaces.land_height(x, z)*open

static var _sheets := {}
# One square sheet of land. `outer` is the next sheet's step: the rim lies on
# straight lines between its points, so no crack opens between the two.
func _land(label: String, area: Rect2, step: float, outer: float, hole: Rect2) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.layers |= TrackMarks.LAND_LAYER
	add_child(node)
	node.material_override = GroundMaterial.shared()
	if not _sheets.has(label):
		_sheets[label] = _sheet(area, step, outer, hole)
	node.mesh = _sheets[label]
	return node

func _sheet(area: Rect2, step: float, outer: float, hole: Rect2) -> ArrayMesh:
	var w := roundi(area.size.x/step) + 1
	var d := roundi(area.size.y/step) + 1
	var close := outer == 2.0
	# The drive floor's levelling reaches into the next sheet too, or a gap opens.
	var levelled := outer > 0.0
	var heights := PackedFloat32Array()
	heights.resize(w*d)
	for j in range(d):
		for i in range(w):
			var x := area.position.x + i*step
			var z := area.position.y + j*step
			if hole.has_area() and hole.grow(-step*1.5).has_point(Vector2(x, z)):
				continue
			var y := 0.0
			var edge_x := i == 0 or i == w - 1
			if outer > 0.0 and (edge_x or j == 0 or j == d - 1):
				var along := z if edge_x else x
				var a := floorf(along/outer + 0.0001)*outer
				var from := Vector2(x, a) if edge_x else Vector2(a, z)
				var to := from + (Vector2(0, outer) if edge_x else Vector2(outer, 0))
				y = lerpf(ground_y(from.x, from.y), ground_y(to.x, to.y), (along - a)/outer)
			else:
				y = ground_y(x, z) if levelled else floor_y + Surfaces.land_height(x, z)
			heights[j*w + i] = y
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	verts.resize(w*d)
	normals.resize(w*d)
	colours.resize(w*d)
	# Red marks ground whose own shape (levelled for the drive) rules over the map's.
	colours.fill(Color(1, 0, 0) if close else Color(0, 0, 0))
	for j in range(d):
		for i in range(w):
			var k := j*w + i
			verts[k] = Vector3(area.position.x + i*step, heights[k], area.position.y + j*step)
			var left := heights[k - 1] if i > 0 else heights[k]
			var right := heights[k + 1] if i < w - 1 else heights[k]
			var back := heights[k - w] if j > 0 else heights[k]
			var front := heights[k + w] if j < d - 1 else heights[k]
			normals[k] = Vector3(left - right, 2.0*step, back - front).normalized()
			if close and (i < 8 or j < 8 or i > w - 9 or j > d - 9):
				colours[k] = Color(float(mini(mini(i, j), mini(w - 1 - i, d - 1 - j)))/8.0, 0, 0)
	var index := PackedInt32Array()
	for j in range(d - 1):
		for i in range(w - 1):
			if hole.has_area() and hole.has_point(Vector2(area.position.x + (i + 0.5)*step, area.position.y + (j + 0.5)*step)):
				continue
			var k := j*w + i
			index.append_array([k, k + 1, k + w + 1, k, k + w + 1, k + w])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = index
	var sheet := ArrayMesh.new()
	sheet.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return sheet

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
	# The basin's own ground, thinning out grain by grain at the foot.
	var thin := func(r: int) -> Color: return Color(1, 0, 0.95*smoothstep(0.50, 1.0, float(r)/rings))
	for r in range(rings):
		for s in range(segments):
			var t := (s + 1) % segments
			for corner in [[r, s], [r + 1, t], [r, t], [r, s], [r + 1, s], [r + 1, t]]:
				st.set_color(thin.call(corner[0]))
				st.add_vertex(grid[corner[0]][corner[1]])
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

## Half-width of the spine footprint at height y (floor..crest), for clearance.
static func in_spine_footprint(p: Vector3, margin: float) -> bool:
	if p.z > SPINE_BACK + SPINE_TAPER + margin or p.z < SPINE_FRONT - FRONT_TAPER - margin:
		return false
	return p.x > SPINE_LEFT - 0.15 - margin and p.x < SPINE_RIGHT_BASE + margin

# Cross-section across x, extruded along z: an undercut scarp on the arm side,
# the slightly uneven crest the hull rests on, a broken shoulder that never
# rises above the crest (so the first eye still sees the native rocks on the
# far side), and a wide irregular talus flank that pulls in where a native
# rock sits. Noise on the scarp only cuts into the rock, and the crest
# under the hull only dips, never rises.
func _spine(mat: Material) -> MeshInstance3D:
	var noise := FastNoiseLite.new()
	noise.seed = SEED + 3
	noise.frequency = 0.35
	noise.fractal_octaves = 3
	var joints := FastNoiseLite.new()
	joints.seed = SEED + 5
	joints.noise_type = FastNoiseLite.TYPE_CELLULAR
	joints.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	joints.fractal_type = FastNoiseLite.FRACTAL_NONE
	joints.frequency = 0.62
	var h := SPINE_TOP - floor_y
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var rows: Array[PackedVector3Array] = []
	var z := SPINE_FRONT - FRONT_TAPER
	while z <= SPINE_BACK + SPINE_TAPER + 0.001:
		# The ends break down in uneven blocks, and each part of the face breaks
		# off at its own place: no single cut runs across the whole spine.
		var falls := func(i: int, up: float) -> float:
			var out := absf(float(i) - (SCARP_LEVELS + 1.0))/9.0
			var short := 0.9*minf(out*out, 1.0)*up + 1.5*maxf(0.0, noise.get_noise_2d(float(i)*0.55 + 70.0, up*2.0 + 40.0))
			var run := clampf(minf((z - (SPINE_FRONT - FRONT_TAPER) - short*0.4)/FRONT_TAPER, (SPINE_BACK + SPINE_TAPER - z - short)/SPINE_TAPER), 0.0, 1.0)
			var block := noise.get_noise_2d(floorf(z*1.7 + float(i)*0.31)*23.0, float(i)*2.0)
			return clampf(run + 0.22*block*sin(run*PI), 0.0, 1.0)
		var n := func(k: float) -> float: return 0.5 + 0.5*noise.get_noise_2d(k*13.7, z)
		var width: float = n.call(1.0)
		# (x, y) from the arm-side foot round to the far foot. The scarp is a
		# broken face: joint columns step back into the rock by up to a third
		# of a metre and harder beds overhang softer ones, but nothing leans
		# further out than the original verified face.
		var pts: Array[Vector2] = []
		for level in range(SCARP_LEVELS):
			var up := float(level)/float(SCARP_LEVELS)
			var column := clampf(0.5 + 1.1*joints.get_noise_2d(z*1.0, up*1.3), 0.0, 1.0)
			var bed: float = 0.5 + 0.5*noise.get_noise_1d(floorf(up*9.0 + 0.6*n.call(20.0))*61.0)
			var back: float = 0.24*column + 0.12*bed + 0.14*n.call(3.0 + up*4.0)
			# The hull rests on the lip: fade the cuts out just below it.
			back *= 1.0 - smoothstep(0.82, 0.98, up)
			pts.append(Vector2(SPINE_LEFT - 0.12*(1.0 - up) + back, up))
		# Beyond the hull the lip has broken back and slumped in places.
		var clear := smoothstep(1.5, 2.6, absf(z))
		var bite: float = clear*0.42*smoothstep(0.30, 0.85, n.call(14.0))
		for i in range(pts.size()):
			pts[i].x += bite*pts[i].y
		pts.append_array([
			Vector2(SPINE_LEFT + 0.05*n.call(5.0) + bite, 1.0 - 0.10*clear*n.call(15.0)),
			Vector2(0.25, 1.0 - 0.09*clear*n.call(16.0)), Vector2(SPINE_RIGHT, 1.0 - 0.12*clear*n.call(17.0)),
			Vector2(1.10 + 0.15*n.call(6.0), 0.88 - 0.05*n.call(7.0)),
			Vector2(1.45 + 0.30*n.call(8.0), 0.70 - 0.08*n.call(9.0)),
			Vector2(1.9 + 0.9*width, 0.45 + 0.08*n.call(10.0)),
			Vector2(2.4 + 1.6*width, 0.20 + 0.06*n.call(11.0)),
			Vector2(2.9 + 2.2*width, 0.0)])
		# Pull the far flank in so it never reaches a native rock's footprint.
		var limit := INF
		for rock in rock_bodies:
			var c: Vector3 = rock["center"]
			var r: float = rock["radius"]
			if c.x > SPINE_RIGHT:
				# Pull in smoothly over a few metres either side of the rock.
				limit = minf(limit, c.x - r - 0.3 + maxf(0.0, absf(z - c.z) - r - 0.3)*1.2)
		var far: float = pts[pts.size() - 1].x
		if far > limit and limit > SPINE_RIGHT + 0.3:
			for i in range(SCARP_LEVELS + 3, pts.size()):
				pts[i].x = SPINE_RIGHT + (pts[i].x - SPINE_RIGHT)*(limit - SPINE_RIGHT)/(far - SPINE_RIGHT)
				# A squeezed rim may not rise where the hull could pass.
				if pts[i].x < 1.05:
					pts[i].y = minf(pts[i].y, 1.0)
		var row := PackedVector3Array()
		for i in range(pts.size()):
			var fall: float = falls.call(i, pts[i].y)
			var y := floor_y + h*pts[i].y*fall
			if i >= SCARP_LEVELS and i < SCARP_LEVELS + 3:
				y -= 0.03*n.call(12.0 + float(i))*fall
			if pts[i].y == 0.0:
				y = floor_y - 0.03
			row.append(Vector3(pts[i].x, y, z))
		# Nothing beside the crest stands above it, or the lip tears into a fin.
		# The beds dip with the lip, and where the ridge runs out it slopes
		# instead of overhanging.
		var lip := row[SCARP_LEVELS]
		var tall := maxf(lip.y - floor_y, 0.0)
		var ending := smoothstep(0.02, 0.30, 1.0 - tall/h - 0.13)
		for i in range(1, SCARP_LEVELS):
			var y := floor_y - 0.03 + (tall + 0.03)*pts[i].y
			row[i] = Vector3(lerpf(row[i].x, lip.x - 0.45*(lip.y - y) - 0.10, ending), y, z)
		for i in range(SCARP_LEVELS + 3, row.size() - 1):
			row[i].y = minf(row[i].y, row[i - 1].y)
		for i in range(SCARP_LEVELS, row.size() - 1):
			row[i].y = maxf(row[i].y, floor_y - 0.03)
		crest.append(row.slice(SCARP_LEVELS, SCARP_LEVELS + 3))
		rows.append(row)
		flank.append(row)
		z += SPINE_STEP
	# Joint columns step back, but no block stands proud as a sliver.
	var face := rows.duplicate(true)
	for r in range(1, rows.size() - 1):
		for i in range(1, SCARP_LEVELS):
			rows[r][i].x = 0.25*face[r - 1][i].x + 0.5*face[r][i].x + 0.25*face[r + 1][i].x
	_weathered(st, rows)
	var node := MeshInstance3D.new()
	node.name = "WreckSpine"
	node.mesh = st.commit()
	node.material_override = mat
	add_child(node)
	return node

# The scarp's cross-sections are a third of a metre apart: flat faces that size
# read as tiles. Cut them finer, wear the edges and chip the beds, always into
# the rock on the arm side and never upward on the crest.
const SPINE_FINE := Vector2i(3, 3)
func _weathered(st: SurfaceTool, rows: Array[PackedVector3Array]) -> void:
	var chip := FastNoiseLite.new()
	chip.seed = SEED + 41
	chip.noise_type = FastNoiseLite.TYPE_CELLULAR
	chip.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	chip.fractal_type = FastNoiseLite.FRACTAL_NONE
	chip.frequency = 1.5
	var wear := FastNoiseLite.new()
	wear.seed = SEED + 43
	wear.frequency = 1.1
	wear.fractal_octaves = 4
	var columns := rows[0].size()
	var fine: Array[PackedVector3Array] = []
	for r in range((rows.size() - 1)*SPINE_FINE.x + 1):
		var a := mini(r/SPINE_FINE.x, rows.size() - 2)
		var t := float(r - a*SPINE_FINE.x)/SPINE_FINE.x
		var row := PackedVector3Array()
		for c in range((columns - 1)*SPINE_FINE.y + 1):
			var i := mini(c/SPINE_FINE.y, columns - 2)
			var u := float(c - i*SPINE_FINE.y)/SPINE_FINE.y
			var p := rows[a][i].lerp(rows[a][i + 1], u).lerp(rows[a + 1][i].lerp(rows[a + 1][i + 1], u), t)
			var at := i + u
			var cut := 0.10*(0.5 + 0.5*wear.get_noise_3d(p.x*1.6, p.y*2.6, p.z*1.6)) + 0.09*(1.0 - smoothstep(0.0, 0.35, 1.0 + chip.get_noise_3d(p.x, p.y*1.9, p.z)))
			if at < SCARP_LEVELS - 1.0:
				p.x += cut*smoothstep(0.0, 1.0, at)*(1.0 - smoothstep(SCARP_LEVELS - 3.0, SCARP_LEVELS - 1.0, at))
			elif at > SCARP_LEVELS + 2.0:
				p.y -= cut*1.3*smoothstep(SCARP_LEVELS + 2.0, SCARP_LEVELS + 3.0, at)*(1.0 - smoothstep(columns - 2.0, columns - 1.0, at))
			row.append(p)
		fine.append(row)
	for r in range(fine.size() - 1):
		for c in range(fine[r].size() - 1):
			_quad(st, fine[r][c], fine[r + 1][c], fine[r + 1][c + 1], fine[r][c + 1])
	st.index()
	st.generate_normals()

func _stone_mesh(rng: RandomNumberGenerator) -> Mesh:
	var sphere := SphereMesh.new()
	sphere.radial_segments = 7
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
	# Hard edges: broken stone, not pebbles from a river.
	st.set_smooth_group(-1)
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in index:
		st.add_vertex(verts[i])
	st.generate_normals()
	return st.commit()

func clear_of_bodies(p: Vector3, size: float) -> bool:
	if in_spine_footprint(p, size) or on_ramp_footprint(p, size) or Rift.over(p.x, p.z, size*0.5):
		return false
	# Nothing the wreck would have to climb stands on ground it can drive on.
	if size > 0.14 and (ROAM.has_point(Vector2(p.x, p.z)) or ROAM_FAR.has_point(Vector2(p.x, p.z))):
		return false
	var flat := Vector2(p.x, p.z)
	if not work_area.grow(size).has_point(flat):
		return true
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
## Broken blocks wedged under the starting hull, whose underside sits 0.23 m
## above the crest. Their tops stay just below it, so the hull rests on rock
## from every angle and can still move off them.
func _cradle(mat: Material) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 11
	for z in [-0.78, -0.30, 0.22, 0.74]:
		for x in [-0.08, 0.30, 0.64]:
			var block := MeshInstance3D.new()
			block.name = "HullCradle"
			block.mesh = _stone_mesh(rng)
			var box := block.mesh.get_aabb()
			var size := Vector3(rng.randf_range(0.30, 0.46), rng.randf_range(0.28, 0.34), rng.randf_range(0.34, 0.52))
			block.scale = size/box.size
			var center := Vector3(x + rng.randf_range(-0.05, 0.05), HULL_UNDERSIDE - 0.012 - size.y*0.5, z + rng.randf_range(-0.06, 0.06))
			block.position = center - box.get_center()*block.scale
			block.material_override = mat
			add_child(block)
			cradle.append(block)

func clear_cradle(cleared: bool) -> void:
	for block in cradle:
		block.visible = not cleared

## Height of the spine's crest at a point, or -INF where the lip has broken away.
func crest_y(x: float, z: float) -> float:
	var at := (z - (SPINE_FRONT - FRONT_TAPER))/SPINE_STEP
	var k := clampi(floori(at), 0, crest.size() - 2)
	var heights: Array[float] = []
	for row in [crest[k], crest[k + 1]]:
		if x < row[0].x or x > row[2].x:
			return -INF
		var side := 0 if x < row[1].x else 1
		heights.append(lerpf(row[side].y, row[side + 1].y, inverse_lerp(row[side].x, row[side + 1].x, x)))
	return lerpf(heights[0], heights[1], clampf(at - k, 0.0, 1.0))

func _scatter(count: int, mat: Material) -> void:
	placed = PackedVector3Array()
	if count <= 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var patches := FastNoiseLite.new()
	patches.seed = SEED + 7
	patches.frequency = 0.09
	# Stones are grouped by kind and by ground tile, so far tiles can drop to
	# coarser cuts and unseen ones are never drawn.
	var groups := {}
	var heart := ROAM.get_center()*Vector2(0.55, 0.35)
	var tries := 0
	while placed.size() < count and tries < count*10:
		tries += 1
		# Even over the ground near the wreck's range, thinning outward.
		var r := lerpf(SCATTER_INNER, SCATTER_OUTER, pow(rng.randf(), 0.62))
		if rng.randf() < smoothstep(24.0, SCATTER_OUTER, r)*0.7:
			continue
		var a := rng.randf()*TAU
		var p := Vector3(heart.x + cos(a)*r, floor_y, heart.y + sin(a)*r)
		var patch := smoothstep(-0.25, 0.45, patches.get_noise_2d(p.x, p.z))
		if rng.randf() > 0.06 + 0.94*patch:
			continue
		# Many small, few large, like any field of broken rock.
		var size := minf(0.045*pow(1.0 - rng.randf()*0.998, -0.52), 1.15)
		if not clear_of_bodies(p, size):
			continue
		_place(groups, rng, p, size)
		placed.append(p)
		# Rock breaks where it lies: big pieces sit among their own crumbs.
		if size > 0.22:
			for i in range(rng.randi_range(3, 9)):
				var chip := size*rng.randf_range(0.08, 0.32)
				var at := p + Vector3(size*rng.randf_range(0.8, 2.2), 0, 0).rotated(Vector3.UP, rng.randf()*TAU)
				if clear_of_bodies(at, chip):
					_place(groups, rng, at, chip)
					placed.append(at)
	_talus(groups, rng)
	# Grit on the spine crest ahead of and behind the wreck (never under its
	# starting footprint), so the hull's ledge reads as rock, not a slab.
	var crest_count := count/10
	var crest_tries := 0
	var on_crest := 0
	while on_crest < crest_count and crest_tries < crest_count*6:
		crest_tries += 1
		var p := Vector3(rng.randf_range(SPINE_LEFT + 0.08, SPINE_RIGHT - 0.05), SPINE_TOP, rng.randf_range(SPINE_FRONT, SPINE_BACK))
		var top := crest_y(p.x, p.z)
		if (p.z > -1.5 and p.z < 1.2) or top == -INF:
			continue
		if rng.randf() > 0.15 + 0.85*smoothstep(-0.2, 0.45, patches.get_noise_2d(p.x*3.0, p.z*2.0)):
			continue
		_place(groups, rng, p, rng.randf_range(0.012, 0.05), top - 0.012)
		placed.append(p)
		on_crest += 1
	for key: Vector4i in groups:
		var list: Array = groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Surfaces.rock(key.x, key.y)
		mm.instance_count = list.size()
		for i in range(list.size()):
			mm.set_instance_transform(i, list[i])
		var node := MultiMeshInstance3D.new()
		node.name = "RegolithScatter"
		node.multimesh = mm
		node.material_override = mat
		# Grit shadows are finer than a shadow texel; stones cast theirs.
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if key.y > 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if key.y == 0:
			node.visibility_range_end = 34.0
			node.visibility_range_end_margin = 6.0
			node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(node)
		scatter.append(node)
		stones.append(list)
		if key.y >= 2:
			# From farther off the same stones with a quarter of the faces.
			var far := MultiMeshInstance3D.new()
			far.name = "RegolithFar"
			# Filled stone by stone: a copy made with duplicate() is an error
			# where nothing is drawn, and the check of the Windows copy stops at it.
			far.multimesh = MultiMesh.new()
			far.multimesh.transform_format = MultiMesh.TRANSFORM_3D
			far.multimesh.mesh = Surfaces.rock(key.x, key.y - 1)
			far.multimesh.instance_count = list.size()
			for i in range(list.size()):
				far.multimesh.set_instance_transform(i, list[i])
			far.material_override = mat
			var middle := mm.get_aabb().size.length()*0.5
			node.visibility_range_end = 14.0 + middle
			far.visibility_range_begin = 14.0 + middle
			add_child(far)
			far_scatter[scatter.size() - 1] = far

# Blocks that have come off the scarp and lie along its foot, clear of every
# work point, route and the ground the wreck drives on.
func _talus(groups: Dictionary, rng: RandomNumberGenerator) -> void:
	for i in range(420):
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var size := minf(0.09*pow(1.0 - rng.randf()*0.995, -0.55), 0.95)
		var z := rng.randf_range(SPINE_FRONT - 2.5, SPINE_BACK + SPINE_TAPER + 1.5)
		var out := absf(rng.randfn(0.0, 0.9)) + size*0.4
		var x := SPINE_LEFT - 0.2 - out if side < 0.0 else lerpf(1.4, 5.2, rng.randf()) + out*0.3
		if side > 0.0 and absf(z) < RAMP_WIDTH + RAMP_BANK + 0.8 + size:
			# On the ramp's loose banks instead, never on the track itself.
			x = rng.randf_range(1.6, RAMP_FOOT - 1.0)
			var rise := SPINE_TOP - ramp_drop(x) - floor_y
			var f := rng.randf_range(0.12, 1.05)
			size = minf(size, 0.42)
			var spot := Vector3(x, 0, signf(z)*(RAMP_WIDTH + size*1.2 + RAMP_BANK*rise/2.75*f))
			if _clear_of_work(Vector2(x, spot.z), size):
				_place(groups, rng, spot, size, ramp_y(x, spot.z, size*0.5) - size*0.12)
				talus.append(Vector3(x, size, spot.z))
			continue
		var p := Vector3(x, floor_y, z)
		var flat := Vector2(x, z)
		var free := not (ROAM.has_point(flat) and size > 0.14)
		free = free and _clear_of_work(flat, size)
		# The first eye looks past the scarp's near face at the work floor.
		if not free or (side < 0.0 and z > -7.5 and z < 1.0 and size > 0.16):
			continue
		_place(groups, rng, p, size, _flank_y(x, z))
		talus.append(Vector3(x, size, z))

## What the wreck shed as it came in, strewn back along its path and half
## buried since. Scenery: too thin to drive over or trip on.
func _debris(wanted: bool) -> void:
	if not wanted:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 91
	var skin := CrashSite.machined(Color(0.42,0.41,0.40), 0.85, 0.45)
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	var foil := CrashSite.machined(Color(0.55,0.44,0.28), 0.85, 0.36)
	foil.cull_mode = BaseMaterial3D.CULL_DISABLED
	for kind in range(5):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _shed_piece(rng, kind)
		var places: Array[Transform3D] = []
		for i in range(60):
			# Thick near the wreck's tail, thinning out behind.
			var back := 3.5 + 34.0*pow(rng.randf(), 1.7)
			var p := Vector3(rng.randf_range(-0.32, 0.22)*(back + 9.0) - 1.0, floor_y, back)
			var size := rng.randf_range(0.10, 0.34)*(1.6 if rng.randf() < 0.12 else 1.0)
			if places.size() >= 13 or not clear_of_bodies(p, size) or ROAM.has_point(Vector2(p.x, p.z)):
				continue
			var turn := Basis(Vector3.UP, rng.randf()*TAU)*Basis(Vector3.RIGHT, rng.randf_range(-0.6, 0.6))*Basis(Vector3.BACK, rng.randf_range(-0.5, 0.5))
			p.y = ground_y(p.x, p.z) + size*0.04
			places.append(Transform3D(turn.scaled_local(Vector3.ONE*size), p))
		mm.instance_count = places.size()
		for i in range(places.size()):
			mm.set_instance_transform(i, places[i])
		var node := MultiMeshInstance3D.new()
		node.name = "ShedPieces"
		node.multimesh = mm
		node.material_override = foil if kind == 1 else skin
		add_child(node)

# One torn plate about a unit across: ragged outline, bent along one line and curled.
static func _shed_piece(rng: RandomNumberGenerator, kind: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	if kind == 4:
		# A length of frame with its bracket still on.
		HullDetail._box(st, Vector3.ZERO, Vector3(1.5, 0.12, 0.12), Basis.IDENTITY, 0.02)
		HullDetail._box(st, Vector3(0.55, 0.05, 0.18), Vector3(0.34, 0.05, 0.36), Basis(Vector3.RIGHT, 0.5), 0.01)
		HullDetail._box(st, Vector3(-0.86, 0.10, 0.0), Vector3(0.40, 0.09, 0.10), Basis(Vector3.BACK, -0.7), 0.02)
		st.generate_normals()
		return st.commit()
	var n := 9
	var crease := rng.randf_range(-0.25, 0.25)
	var bend := rng.randf_range(0.35, 1.0)
	var curl := rng.randf_range(0.1, 0.5)
	var wide := rng.randf_range(0.45, 0.95)
	var ripple := 0.07 if kind == 1 else 0.015
	var cut := PackedFloat32Array()
	for i in range(4*(n + 1)):
		cut.append(rng.randf_range(0.72, 1.0))
	var at := func(i: int, j: int) -> Vector3:
		var u := 2.0*i/n - 1.0
		var v := 2.0*j/n - 1.0
		u *= cut[j] if u < 0.0 else cut[n + 1 + j]
		v *= (cut[2*n + 2 + i] if v < 0.0 else cut[3*n + 3 + i])*wide
		var over := maxf(u - crease, 0.0)
		return Vector3(u - over*(1.0 - cos(bend)), over*sin(bend) + curl*v*v + ripple*sin(i*2.9 + j*1.7)*cos(j*3.7), v)
	for i in range(n):
		for j in range(n):
			for q in [at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j), at.call(i + 1, j + 1), at.call(i, j + 1)]:
				st.add_vertex(q)
	st.generate_normals()
	return st.commit()

func _clear_of_work(flat: Vector2, size: float) -> bool:
	for k in keep_clear:
		if flat.distance_to(Vector2(k.x, k.z)) < CLEARANCE + size:
			return false
	for body in clear_zones + rock_bodies:
		if flat.distance_to(Vector2(body["center"].x, body["center"].z)) < float(body["radius"])*1.1 + size:
			return false
	return true

## Height of the talus flank or floor at a point beside the spine.
func _flank_y(x: float, z: float) -> float:
	var row: PackedVector3Array = flank[clampi(roundi((z - (SPINE_FRONT - FRONT_TAPER))/SPINE_STEP), 0, flank.size() - 1)]
	for i in range(row.size() - 1):
		if x >= row[i].x and x <= row[i + 1].x and row[i].x > SPINE_RIGHT - 0.1:
			return lerpf(row[i].y, row[i + 1].y, (x - row[i].x)/maxf(row[i + 1].x - row[i].x, 0.001))
	return floor_y

## The tender noses loose stones out of its way: everything lying on its route
## ends up along the edge. `path` is in the scene; a new route puts the old one back.
var _lane: Array = []
var lane := PackedVector2Array()
var lane_half := 0.0
func off_lane(p: Vector3, size: float) -> bool:
	for k in range(lane.size() - 1):
		var at := Vector2(p.x, p.z)
		if at.distance_to(Geometry2D.get_closest_point_to_segment(at, lane[k], lane[k + 1])) < lane_half + size:
			return false
	return true
func clear_lane(path: PackedVector2Array, half: float) -> void:
	for put in _lane:
		_lay(put[0], put[1], put[2])
	_lane.clear()
	lane = path
	lane_half = half
	if grit != null:
		grit.relay()
	for n in range(stones.size()):
		for i in range(stones[n].size()):
			var stone: Transform3D = stones[n][i]
			var size := stone.basis.x.length()
			if size < 0.025:
				continue
			var at := Vector2(stone.origin.x, stone.origin.z)
			var moved := at
			for k in range(path.size() - 1):
				var near := Geometry2D.get_closest_point_to_segment(moved, path[k], path[k + 1])
				var room := half + size
				var away := moved - near
				if away.length() < room:
					var side := away.normalized() if away.length() > 0.01 else (path[k + 1] - path[k]).orthogonal().normalized()
					moved = near + side*(room + 0.05*size)
			if moved != at:
				_lane.append([n, i, stone])
				_lay(n, i, Transform3D(stone.basis, Vector3(moved.x, stone.origin.y, moved.y)))

## A belt runs from one point to the other: loose stones under it are pressed
## into the dust, up to the size a track rides over.
const PRESS_CELL := 0.12
const PRESS_MAX := 0.30
var pressed := {}               # ground cells a belt has covered, for the pebbles
var _sunk: Array = []
var _near := {}
func press(from: Vector3, to: Vector3, half: float) -> void:
	if _near.is_empty():
		for n in range(stones.size()):
			for i in range(stones[n].size()):
				var at: Vector3 = stones[n][i].origin
				_near.get_or_add(Vector2i(floori(at.x/2.0), floori(at.z/2.0)), []).append([n, i])
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	var side := (b - a).normalized().orthogonal()
	var along := ceili(a.distance_to(b)/(PRESS_CELL*0.5))
	var across := ceili(half*2.0/(PRESS_CELL*0.5))
	for u in range(along + 1):
		for w in range(across + 1):
			var p := a.lerp(b, float(u)/along) + side*lerpf(-half, half, float(w)/across)
			pressed[Vector2i(floori(p.x/PRESS_CELL), floori(p.y/PRESS_CELL))] = true
	var middle := (a + b)*0.5
	var home := Vector2i(floori(middle.x/2.0), floori(middle.y/2.0))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for which in _near.get(home + Vector2i(dx, dz), []):
				var stone: Transform3D = stones[which[0]][which[1]]
				var size := stone.basis.x.length()
				var at := Vector2(stone.origin.x, stone.origin.z)
				if size > PRESS_MAX or at.distance_to(Geometry2D.get_closest_point_to_segment(at, a, b)) > half + size*0.6:
					continue
				var bed := ground_y(at.x, at.y) - size*0.85
				if stone.origin.y > bed:
					_sunk.append([which[0], which[1], stone])
					_lay(which[0], which[1], Transform3D(stone.basis, Vector3(at.x, bed, at.y)))
	if grit != null:
		grit.press(a, b, half)

func release() -> void:
	for put in _sunk:
		_lay(put[0], put[1], put[2])
	_sunk.clear()
	if not pressed.is_empty():
		pressed.clear()
		if grit != null:
			grit.relay()

func _lay(n: int, i: int, at: Transform3D) -> void:
	stones[n][i] = at
	scatter[n].multimesh.set_instance_transform(i, at)
	if far_scatter.has(n):
		far_scatter[n].multimesh.set_instance_transform(i, at)

func _place(groups: Dictionary, rng: RandomNumberGenerator, p: Vector3, size: float, height: float = INF) -> void:
	var detail := 0 if size < 0.07 else 1 if size < 0.20 else 2 if size < 0.55 else 3
	var tile := 12.0 if detail < 2 else 30.0
	# Settled the way loose rock lies: any turn, a small lean, flat side down, sunk into the dust.
	var basis := Basis(Vector3.UP, rng.randf()*TAU)*Basis(Vector3.RIGHT, rng.randf_range(-0.35, 0.35))*Basis(Vector3.FORWARD, rng.randf()*TAU)
	basis = basis.scaled(Vector3(size, size*rng.randf_range(0.46, 0.76), size))
	p.y = (ground_y(p.x, p.z) if height == INF else height) + size*rng.randf_range(-0.06, 0.20)
	var cell := Vector2i(floori(p.x/tile), floori(p.z/tile))
	# Two shapes to a patch of ground: turned every way they pass for many, and a patch costs two draws.
	var kind := posmod(cell.x*5 + cell.y*3 + (rng.randi() % 2)*4, Surfaces.KINDS)
	var key := Vector4i(kind, detail, cell.x, cell.y)
	if not groups.has(key):
		groups[key] = []
	groups[key].append(Transform3D(basis, p))
