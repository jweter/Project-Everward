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
const RIDGE_SEGMENTS := 220
## A second, taller range behind the first: two haze-separated silhouettes
## give the basin depth.
const FAR_INNER := 66.0
const FAR_OUTER := 112.0
## Open ground swells gently; the work area and every body stay on the floor.
const LEVEL_MARGIN := 1.4
const TERRAIN_OUTER := 64.0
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
const RIDGE_RINGS := 8
## The ramp down the talus and the level floor beyond it. The native drive holds
## the wreck's height on exactly this ground (everward_sim_core.hpp, ground_level).
const RAMP_TOP := 0.80
const RAMP_FOOT := 11.2
const RAMP_BLEND := 1.0
const RAMP_HALF := 1.2      # for the hull's centre
const RAMP_WIDTH := 2.5     # half-width of the packed rock
const RAMP_BANK := 1.5      # how far the loose sides run out at full height
const ROAM := Rect2(5.2, -17.4, 14.2, 28.8)  # scene x, z

var floor_y := -3.75
# Three crest points (lip, ledge, far edge) for each cross-section of the spine.
var crest: Array[PackedVector3Array] = []
var keep_clear: Array[Vector3] = []
var clear_zones: Array = []
var rock_bodies: Array[Dictionary] = []
var mounds: Array[MeshInstance3D] = []
var ridge: MeshInstance3D
var far_ridge: MeshInstance3D
var terrain: MeshInstance3D
var swell: FastNoiseLite
var level_zones: Array[Vector3] = []
var spine: MeshInstance3D
var ramp: MeshInstance3D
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
	clear_zones.append({"center":CrashSite.point(CrashSite.FLOOR["native"]),"radius":float(CrashSite.FLOOR["radius"])*1.5})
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
	# Horizontal discs (x, z, radius) where the ground stays exactly on the
	# native floor: the whole arm-side work area and every native body.
	level_zones.clear()
	level_zones.append(Vector3(-1.6, -2.4, 3.6))
	level_zones.append(Vector3(-3.6, -4.6, 2.2))
	for rock in rock_bodies:
		var c: Vector3 = rock["center"]
		level_zones.append(Vector3(c.x, c.z, float(rock["radius"])*2.6))
	swell = FastNoiseLite.new()
	swell.seed = SEED + 11
	swell.frequency = 0.075
	swell.fractal_octaves = 3
	var rubble: Material = site.material(Color(0.36,0.315,0.27), 0.55)
	var stone: Material = site.material(Color(0.34,0.30,0.265), 0.45)
	var ridge_mat := _plain(Color(0.21,0.175,0.145), 1.0)
	for rock in rock_bodies:
		mounds.append(_mound(rock["center"], rock["radius"], rubble))
	terrain = _terrain(site.material(Color(0.24,0.215,0.19), 1.0))
	# The flat authored slab stays as the floor reference but is no longer drawn.
	var slab := site.get_node_or_null("BasinFloor") as Node3D
	if slab != null:
		slab.hide()
	ridge = _ridge(ridge_mat, RIDGE_INNER, RIDGE_OUTER, 6.5, 0)
	far_ridge = _ridge(ridge_mat, FAR_INNER, FAR_OUTER, 17.0, 50)
	far_ridge.name = "FarRange"
	spine = _spine(site.material(Color(0.40,0.345,0.295), 0.85))
	ramp = _ramp(site.material(Color(0.37,0.32,0.275), 0.7))
	_cradle(stone)
	_scatter(int(preset.get("scatter", 0)), stone)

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
	var rx := maxf(maxf(ROAM.position.x - x, x - ROAM.end.x), 0.0)
	var rz := maxf(maxf(ROAM.position.y - z, z - ROAM.end.y), 0.0)
	return minf(open, smoothstep(0.0, LEVEL_MARGIN*2.5, Vector2(rx, rz).length()))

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
	st.set_smooth_group(-1)
	var rows: Array[PackedVector3Array] = []
	var x := SPINE_RIGHT - 0.05
	while x < RAMP_FOOT + 0.31:
		var top := SPINE_TOP - ramp_drop(x)
		var height := maxf(top - floor_y, 0.0)
		var row := PackedVector3Array()
		for i in range(17):
			var u := float(i)/8.0 - 1.0
			var side := signf(u)
			var a := absf(u)
			var z := 0.0
			var y := top
			if a <= 0.63:
				# The track only ever dips below the native ground line.
				z = u/0.63*RAMP_WIDTH*0.92
				y -= 0.035*(0.5 + 0.5*noise.get_noise_2d(x*3.0, z*3.0))
			else:
				var f := (a - 0.63)/0.37
				var out := 1.0 + 0.45*noise.get_noise_2d(x*1.3, side*31.0 + f*2.0)
				z = side*(RAMP_WIDTH + RAMP_BANK*height/2.75*f*out)
				y = top - height*f - 0.10*minf(height, 1.0)*(0.5 + 0.5*noise.get_noise_2d(x*4.0, z*4.0))
			if a >= 0.999 or x > RAMP_FOOT:
				y = floor_y - 0.03
			row.append(Vector3(x, maxf(y, floor_y - 0.03), z))
		rows.append(row)
		x += 0.24
	for r in range(rows.size() - 1):
		for i in range(16):
			_quad(st, rows[r][i], rows[r + 1][i], rows[r + 1][i + 1], rows[r][i + 1])
	st.generate_normals()
	var node := MeshInstance3D.new()
	node.name = "WreckRamp"
	node.mesh = st.commit()
	node.material_override = mat
	add_child(node)
	return node

func ground_y(x: float, z: float) -> float:
	var open := openness(x, z)
	if open <= 0.0:
		return floor_y
	# Low swells with a few shallow old craters; drained flat at the ridges.
	var r := Vector2(x, z).length()
	var h := 0.75*swell.get_noise_2d(x, z) + 0.10*swell.get_noise_2d(x*6.0, z*6.0)
	for c: Vector3 in [Vector3(-11.0, -9.0, 3.4), Vector3(8.5, 9.5, 2.6), Vector3(-9.0, 7.0, 2.0), Vector3(15.0, -17.0, 4.2), Vector3(-20.0, -4.0, 4.6)]:
		var d: float = Vector2(x - c.x, z - c.y).length()/c.z
		if d < 1.9:
			h += c.z*(0.13*exp(-pow((d - 1.0)/0.22, 2.0)) - 0.17*(1.0 - smoothstep(0.0, 1.0, d)))
	return floor_y + h*open*(1.0 - 0.6*smoothstep(26.0, 40.0, r))

# One polar sheet, dense near the probe, reaching under the first ridges.
func _terrain(mat: Material) -> MeshInstance3D:
	var rings := 74
	var segments := 128
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var index := PackedInt32Array()
	for r in range(rings + 1):
		var radius := TERRAIN_OUTER*pow(float(r)/float(rings), 1.7)
		for s in range(segments):
			var a := TAU*float(s)/float(segments)
			var x := cos(a)*radius
			var z := sin(a)*radius
			verts.append(Vector3(x, ground_y(x, z), z))
			var e := 0.12 + radius*0.012
			normals.append(Vector3(ground_y(x - e, z) - ground_y(x + e, z), 2.0*e, ground_y(x, z - e) - ground_y(x, z + e)).normalized())
			if r < rings:
				var i := r*segments + s
				var j := r*segments + (s + 1) % segments
				for v in [i, j + segments, j, i, i + segments, j + segments]:
					index.append(v)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = index
	var sheet := ArrayMesh.new()
	sheet.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.name = "BasinGround"
	node.mesh = sheet
	node.material_override = mat
	add_child(node)
	return node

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
func _ridge(mat: Material, inner: float, outer: float, relief: float, salt: int) -> MeshInstance3D:
	var noise := FastNoiseLite.new()
	noise.seed = SEED + salt
	noise.frequency = 0.9
	noise.fractal_octaves = 4
	# Few octaves for the skyline: high ones become needles seen edge-on.
	var broad := FastNoiseLite.new()
	broad.seed = SEED + salt + 1
	broad.frequency = 0.9
	broad.fractal_octaves = 2
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid: Array[PackedVector3Array] = []
	for r in range(RIDGE_RINGS + 1):
		var f := float(r)/float(RIDGE_RINGS)
		var row := PackedVector3Array()
		for s in range(RIDGE_SEGMENTS):
			var a := TAU*float(s)/float(RIDGE_SEGMENTS)
			var dir := Vector2(cos(a), sin(a))
			var rr := lerpf(inner, outer, f)
			# Broad rolling crests with a few flat-topped mesas; eroded, not spiky.
			var crest := clampf(0.5 + 0.6*broad.get_noise_2d(dir.x*1.4, dir.y*1.4), 0.0, 1.0)
			var mesa := smoothstep(0.52, 0.74, 0.5 + 0.5*broad.get_noise_2d(dir.x*2.4 + 40.0, dir.y*2.4))
			var profile := smoothstep(0.0, 0.6, f)*(1.0 - 0.3*smoothstep(0.8, 1.0, f))
			var h := relief*(profile*(0.12 + 0.68*smoothstep(0.1, 0.95, crest)) + smoothstep(0.25, 0.5, f)*0.42*mesa)
			h += 0.09*relief*noise.get_noise_2d(dir.x*rr*0.25, dir.y*rr*0.25)*profile
			if r == 0:
				h = -0.6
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
	# Hard edges between fracture faces, like the loose stones.
	st.set_smooth_group(-1)
	var rows: Array[PackedVector3Array] = []
	var z := SPINE_FRONT - FRONT_TAPER
	while z <= SPINE_BACK + SPINE_TAPER + 0.001:
		var run := clampf(minf((z - (SPINE_FRONT - FRONT_TAPER))/FRONT_TAPER, (SPINE_BACK + SPINE_TAPER - z)/SPINE_TAPER), 0.0, 1.0)
		# The ends break down in uneven steps rather than one ramp.
		var fall := clampf(run + 0.30*noise.get_noise_1d(floorf(z*1.7)*23.0)*sin(run*PI), 0.0, 1.0)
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
		var bite: float = clear*0.42*smoothstep(0.35, 0.75, n.call(14.0))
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
			var y := floor_y + h*pts[i].y*fall
			if i >= SCARP_LEVELS and i < SCARP_LEVELS + 3:
				y -= 0.03*n.call(12.0 + float(i))*fall
			if pts[i].y == 0.0:
				y = floor_y - 0.03
			row.append(Vector3(pts[i].x, y, z))
		crest.append(row.slice(SCARP_LEVELS, SCARP_LEVELS + 3))
		rows.append(row)
		z += SPINE_STEP
	for r in range(rows.size() - 1):
		for i in range(rows[r].size() - 1):
			_quad(st, rows[r][i], rows[r + 1][i], rows[r + 1][i + 1], rows[r][i + 1])
	st.generate_normals()
	var node := MeshInstance3D.new()
	node.name = "WreckSpine"
	node.mesh = st.commit()
	node.material_override = mat
	add_child(node)
	return node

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
	if in_spine_footprint(p, size) or on_ramp_footprint(p, size):
		return false
	# Nothing the wreck would have to climb stands on ground it can drive on.
	if size > 0.14 and ROAM.has_point(Vector2(p.x, p.z)):
		return false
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
		p.y = ground_y(p.x, p.z) + size*0.62*rng.randf_range(0.10, 0.45)
		var v := 3 + rng.randi() % 2 if big else rng.randi() % 3
		transforms[v].append(Transform3D(basis, p))
		placed.append(p)
	# Grit on the spine crest ahead of and behind the wreck (never under its
	# starting footprint), so the hull's ledge reads as rock, not a slab.
	var crest_count := count/8
	var crest_tries := 0
	var on_crest := 0
	while on_crest < crest_count and crest_tries < crest_count*6:
		crest_tries += 1
		var p := Vector3(rng.randf_range(SPINE_LEFT + 0.08, SPINE_RIGHT - 0.05), SPINE_TOP, rng.randf_range(SPINE_FRONT, SPINE_BACK))
		var top := crest_y(p.x, p.z)
		if (p.z > -1.5 and p.z < 1.2) or top == -INF:
			continue
		if rng.randf() > 0.15 + 0.85*smoothstep(-0.2, 0.45, patches.get_noise_2d(p.x*3.0, p.z)):
			continue
		var size := rng.randf_range(0.015, 0.06)
		var basis := Basis(Vector3.UP, rng.randf()*TAU).scaled(Vector3.ONE*size)
		p.y = top - 0.03 + size*0.62*rng.randf_range(0.10, 0.45)
		transforms[rng.randi() % 3].append(Transform3D(basis, p))
		placed.append(p)
		on_crest += 1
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
