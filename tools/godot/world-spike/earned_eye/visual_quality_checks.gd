extends RefCounted
## Presentation-only graphics preset checks (GRAPHICS_SCALABILITY_STANDARD).
const VisualQuality = preload("res://earned_eye/visual_quality.gd")
const CrashSite = preload("res://earned_eye/crash_site.gd")
const CrashGround = preload("res://earned_eye/crash_ground.gd")
const RecoveryPanel = preload("res://earned_eye/recovery_panel.gd")
const HullMaterials = preload("res://earned_eye/hull_materials.gd")
const HullDetail = preload("res://earned_eye/hull_detail.gd")
const WRECK := "res://wreck_preview/awakening_wreck_power.glb"

static func verify() -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	results.append({"name":"graphics preset defaults to medium and reads --graphics=","ok":VisualQuality.preset_from_args(PackedStringArray()) == "medium" and VisualQuality.preset_from_args(PackedStringArray(["--graphics=LOW"])) == "low" and VisualQuality.preset_from_args(PackedStringArray(["--graphics=bogus"])) == "medium"})
	var env := Environment.new()
	var sun := DirectionalLight3D.new()
	VisualQuality.apply(env, sun, "low")
	results.append({"name":"low preset drops the costly effects but keeps tone mapping and depth haze","ok":not env.ssao_enabled and not env.ssil_enabled and not env.volumetric_fog_enabled and env.tonemap_mode == Environment.TONE_MAPPER_AGX and env.fog_enabled})
	VisualQuality.apply(env, sun, "high")
	results.append({"name":"high preset enables contact shading, bounce light and volumetric fog","ok":env.ssao_enabled and env.ssil_enabled and env.volumetric_fog_enabled})
	VisualQuality.apply_light(env, 0.0)
	results.append({"name":"haze adds no light in native darkness","ok":is_zero_approx(env.fog_light_energy) and env.fog_light_color.v < 0.05})
	VisualQuality.apply_light(env, 1.0)
	results.append({"name":"full light haze matches the lit background so the horizon blends","ok":env.fog_light_color.is_equal_approx(VisualQuality.HAZE) and is_equal_approx(env.fog_light_energy, 1.0)})
	sun.free()
	results.append_array(verify_ground())
	results.append_array(verify_hull())
	results.append_array(verify_detail())
	return results

## Graphics pass 2 hull detail: overrides only, authored look kept, arm untouched.
static func verify_hull() -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(ProjectSettings.globalize_path(WRECK), state) != OK:
		results.append({"name":"hull detail: wreck model loads","ok":false})
		return results
	var wreck := doc.generate_scene(state)
	var before := {}
	for node in wreck.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		for i in range(mesh_node.mesh.get_surface_count()):
			var m := mesh_node.mesh.surface_get_material(i) as StandardMaterial3D
			before["%s/%d" % [mesh_node.name, i]] = [m, m.albedo_color, m.metallic, m.albedo_texture]
	var changed := HullMaterials.apply(wreck, VisualQuality.PRESETS["medium"])
	var arm_clean := true
	var look_kept := true
	var shared_clean := true
	for node in wreck.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		for i in range(mesh_node.mesh.get_surface_count()):
			var old: Array = before["%s/%d" % [mesh_node.name, i]]
			var base := mesh_node.mesh.surface_get_material(i) as StandardMaterial3D
			if base != old[0] or base.albedo_color != old[1] or base.metallic != old[2] or base.albedo_texture != old[3]:
				shared_clean = false
			var override := mesh_node.get_surface_override_material(i) as StandardMaterial3D
			if String(mesh_node.name).begins_with("arm_") and override != null:
				arm_clean = false
			if override != null and (override.albedo_color != base.albedo_color or override.metallic != base.metallic):
				look_kept = false
	results.append({"name":"hull detail reaches the body's alloy, composite and bronze surfaces","ok":changed >= 8})
	results.append({"name":"hull detail never overrides the port arm's surfaces","ok":arm_clean})
	results.append({"name":"hull detail keeps every authored colour and metalness","ok":look_kept})
	results.append({"name":"hull detail leaves the shared imported materials unmodified","ok":shared_clean})
	var low: Dictionary = HullMaterials.maps_for("panel", HullMaterials.texture_size(VisualQuality.PRESETS["low"]))
	var high: Dictionary = HullMaterials.maps_for("panel", HullMaterials.texture_size(VisualQuality.PRESETS["high"]))
	results.append({"name":"hull detail texture size follows the preset (low < high)","ok":(low["normal"] as Texture2D).get_width() < (high["normal"] as Texture2D).get_width()})
	wreck.free()
	return results

## Frame, foil, radiator and tracks added over the plain core.
static func verify_detail() -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var hull := Node3D.new()
	var detail := HullDetail.new()
	detail.mount(hull)
	results.append({"name":"tracks stay off the hull until the drive is fitted","ok":not detail.tracks.visible})
	var low := INF
	var smooth := true
	var last := HullDetail.belt_point(0.0)
	for i in range(1, 401):
		var at := HullDetail.belt_point(HullDetail._loop_length()*i/400.0)
		smooth = smooth and at.origin.distance_to(last.origin) < HullDetail._loop_length()/400.0*1.05 and at.basis.y.angle_to(last.basis.y) < 0.2
		low = minf(low, at.origin.y)
		last = at
	results.append({"name":"track belt is one closed loop that lies on the ground","ok":smooth and low > HullDetail.GROUND and low < HullDetail.GROUND + 0.02})
	detail.fit_drive(true)
	detail.follow(Transform3D.IDENTITY)
	detail.follow(Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.2)))
	results.append({"name":"driving forward rolls both belts by the ground covered","ok":absf(detail.rolled[0] - 0.2) < 0.001 and absf(detail.rolled[1] - 0.2) < 0.001})
	detail.rolled = [1.0, 1.0]
	detail.follow(Transform3D(Basis(Vector3.UP, -0.1), Vector3(0, 0, -0.2)))
	results.append({"name":"a right turn runs the port belt forward and the starboard belt back","ok":detail.rolled[0] > 1.01 and detail.rolled[1] < 0.99})
	detail.rolled = [1.0, 1.0]
	detail.follow(Transform3D(Basis.IDENTITY, Vector3(0, 0, -30.0)))
	results.append({"name":"a hop or a restored save never spins the tracks","ok":detail.rolled == [1.0, 1.0]})
	var inside := true
	var outward := true
	for node: MeshInstance3D in detail.find_children("Hull*", "MeshInstance3D", true, false):
		var box := node.mesh.get_aabb()
		inside = inside and box.position.z > HullDetail.Z0 - 0.04 and box.position.y > HullDetail.Y0 - 0.04 and box.position.x > HullDetail.X0 - 0.04 and box.end.x < HullDetail.X1 + 0.08
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	HullDetail._box(st, Vector3.ZERO, Vector3(1, 0.5, 0.3), Basis.IDENTITY, 0.02)
	var faces := st.commit().get_faces()
	for i in range(0, faces.size(), 3):
		outward = outward and (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i]).dot(faces[i] + faces[i + 1] + faces[i + 2]) < 0.0
	results.append({"name":"hull detail stays within a hand of the native hull","ok":inside})
	# The first battery's own box: x -1.21 to -0.77, y -0.54 to 0.12, z 0 to 0.64.
	var pack := AABB(Vector3(-1.25, -0.58, -0.04), Vector3(0.66, 0.74, 0.72))
	var parts := detail.find_children("Battery*", "MeshInstance3D", true, false).filter(func(n): return n.name != &"BatteryHoses")
	results.append({"name":"the battery stands where the first one did","ok":parts.size() == 3 and parts.all(func(n): return pack.encloses(Transform3D(Basis.IDENTITY, detail.hull.position)*n.mesh.get_aabb()))})
	# Nothing the eye gains may stand in front of it.
	detail.hull.fit_eye(3, ["red", "green", "blue"])
	detail.hull.fit_fan(true)
	var clear := true
	for part in detail.hull.eye_parts:
		clear = clear and part.position.z + part.mesh.get_aabb().position.z > -1.377
	results.append({"name":"the finished eye never reaches its own viewpoint; the fan has all its petals","ok":clear and detail.hull.petals.size() == 14})
	results.append({"name":"every detail face points out","ok":outward and faces.size() == 132})
	results.append({"name":"hull detail adds no collision","ok":not has_physics(hull)})
	hull.free()
	return results

static func build_ground(preset: String) -> Array:
	var site := CrashSite.new()
	site.build(RecoveryPanel.SOURCES)
	var ground := CrashGround.new()
	ground.build(site, RecoveryPanel.SOURCES, VisualQuality.PRESETS[preset])
	return [site, ground]

static func has_physics(node: Node) -> bool:
	if node is CollisionObject3D or node is CollisionShape3D:
		return true
	for child in node.get_children():
		if has_physics(child):
			return true
	return false

## Graphics pass 2 ground dressing: presentation only, seeded, clear of bodies.
static func verify_ground() -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var low: Array = build_ground("low")
	var medium: Array = build_ground("medium")
	var again: Array = build_ground("medium")
	var high: Array = build_ground("high")
	var lg: Node3D = low[1]
	var mg: Node3D = medium[1]
	var hg: Node3D = high[1]
	results.append({"name":"ground scatter scales with preset (low < medium < high)","ok":lg.placed.size() > 0 and lg.placed.size() < mg.placed.size() and mg.placed.size() < hg.placed.size()})
	results.append({"name":"ground scatter is seeded: same preset gives the same stones","ok":mg.placed == (again[1] as Node3D).placed})
	var clear := true
	for p in hg.placed:
		# Crest grit sits on the spine itself; everything else is floor scatter.
		if p.y < CrashGround.SPINE_TOP - 0.5 and not hg.clear_of_bodies(p, 0.0):
			clear = false
	for source in RecoveryPanel.SOURCES:
		var s: Vector3 = CrashSite.point(source["position"])
		for p in hg.placed:
			if Vector2(p.x, p.z).distance_to(Vector2(s.x, s.z)) < CrashGround.CLEARANCE:
				clear = false
	var cache: Vector3 = CrashSite.point(CrashSite.CACHE["native"])
	for p in hg.placed:
		if Vector2(p.x, p.z).distance_to(Vector2(cache.x, cache.z)) < 2.0*float(CrashSite.CACHE["radius"]):
			clear = false
	results.append({"name":"no scatter stone sits on a specimen, shelf, outcrop, pickup point, storage cache or native rock","ok":clear})
	var talus_clear: bool = hg.talus.size() > 100
	for t in hg.talus:
		for source in RecoveryPanel.SOURCES:
			var s: Vector3 = CrashSite.point(source["position"])
			if Vector2(t.x, t.z).distance_to(Vector2(s.x, s.z)) < CrashGround.CLEARANCE + t.y:
				talus_clear = false
		if Vector2(t.x, t.z).distance_to(Vector2(cache.x, cache.z)) < float(CrashSite.CACHE["radius"]) + t.y:
			talus_clear = false
		if absf(t.z) < CrashGround.RAMP_HALF + 1.0 and t.x > 0.8 and t.x < CrashGround.RAMP_FOOT:
			talus_clear = false
	results.append({"name":"fallen blocks leave specimens, cache and the ramp's track clear","ok":talus_clear})
	# Faces wound the wrong way are culled: the ramp once vanished from above.
	for piece in [hg.ramp, hg.spine] + hg.mounds + [hg.terrain, hg.middle_land, hg.far_land]:
		var up := 0.0
		var down := 0.0
		var faces: PackedVector3Array = piece.mesh.get_faces()
		for i in range(0, faces.size(), 3):
			# Godot fronts are clockwise, so a face seen from above has a downward cross.
			var y := (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i]).y
			if y < 0.0:
				up -= y
			else:
				down += y
		results.append({"name":"%s faces the sky, not the ground beneath it" % piece.name,"ok":up > (3.0 if piece == hg.spine else 20.0)*down})  # the scarp is undercut
	var seated: bool = hg.mounds.size() == CrashSite.ROCKS.size()
	for i in range(hg.mounds.size()):
		var c: Vector3 = hg.rock_bodies[i]["center"]
		var top: float = hg.mounds[i].get_aabb().end.y
		if top > c.y - 0.3*float(hg.rock_bodies[i]["radius"]):
			seated = false
	results.append({"name":"every native rock gets a rubble apron that stays below the rock's equator","ok":seated})
	# The wreck spine never buries a native rock, the outcrop, cache or station,
	# and its crest stays under the hull's lowest part.
	var spine_ok: bool = hg.spine != null
	var bodies: Array = hg.rock_bodies.duplicate()
	for body in [CrashSite.OUTCROP, CrashSite.CACHE, CrashSite.STATION]:
		bodies.append({"center":CrashSite.point(body["native"]),"radius":float(body["radius"])})
	var verts: PackedVector3Array = hg.spine.mesh.get_faces() if spine_ok else PackedVector3Array()
	for v in verts:
		if v.y > CrashGround.SPINE_TOP + 0.001:
			spine_ok = false
		for body in bodies:
			var c: Vector3 = body["center"]
			if Vector2(v.x - c.x, v.z - c.z).length() < float(body["radius"]) + 0.15 and v.y > hg.floor_y + 0.05:
				spine_ok = false
				print("SPINE_BURIES ", c, " at ", v)
	results.append({"name":"wreck spine crest stays under the hull and buries no native body","ok":spine_ok})
	# The first eye (socket position at load) keeps a clear line of sight down
	# to every arm-side work point on the basin floor.
	var eye := Vector3(0.0, 0.0, -1.377)
	var targets: Array[Vector3] = [CrashSite.point(CrashSite.OUTCROP["native"]), CrashSite.point(CrashSite.OUTCROP["pickup"]),
		CrashSite.point(CrashSite.CACHE["native"]), CrashSite.point(CrashSite.STATION["native"]), CrashSite.point(CrashSite.STATION["bench"])]
	var route: Array = CrashSite.BOT["route"]
	for i in range(0, route.size(), 3):
		targets.append(CrashSite.point([route[i], route[i + 1], route[i + 2]]))
	# The top of every native rock stays visible too (they are collision bodies).
	for rock in hg.rock_bodies:
		targets.append((rock["center"] as Vector3) + Vector3.UP*float(rock["radius"])*0.8)
	var sight := verts.size() > 0
	# Pass 3: the arch, terrain and hull cradle must keep the same lines open.
	var added: Array = [medium[0].arch, hg.terrain]
	added.append(hg.ramp)
	added.append_array(hg.find_children("HullCradle*", "MeshInstance3D", true, false))
	var open_view := added.size() > 2
	var work: Array[Vector3] = targets.slice(0, targets.size() - hg.rock_bodies.size())
	for node: MeshInstance3D in added:
		var faces := node.mesh.get_faces()
		for t in work:
			for i in range(0, faces.size(), 3):
				var hit: Variant = Geometry3D.segment_intersects_triangle(eye, t, node.transform*faces[i], node.transform*faces[i + 1], node.transform*faces[i + 2])
				# Floor targets touch the ground they stand on.
				if hit != null and (hit as Vector3).distance_to(t) > 0.35:
					open_view = false
					print("PASS3_BLOCKS ", node.name, " ", t, " at ", hit)
					break
	# A native rock may be partly behind the arch, never wholly: its top or one
	# of its flanks stays in view, so no collision body is a surprise.
	for rock in hg.rock_bodies:
		var c: Vector3 = rock["center"]
		var side := (c - eye).cross(Vector3.UP).normalized()
		var seen := false
		for offset in [Vector3.UP, side, -side]:
			var t: Vector3 = c + offset*float(rock["radius"])*0.8
			var hidden := false
			for node: MeshInstance3D in [medium[0].arch, hg.spine]:
				var faces := node.mesh.get_faces()
				for i in range(0, faces.size(), 3):
					hidden = hidden or Geometry3D.segment_intersects_triangle(eye, t, faces[i], faces[i + 1], faces[i + 2]) != null
			seen = seen or not hidden
		if not seen:
			open_view = false
			print("PASS3_HIDES_ROCK ", c)
	results.append({"name":"arch, terrain and hull cradle never block the first eye's work targets","ok":open_view})
	var level := true
	for body in bodies:
		var c: Vector3 = body["center"]
		level = level and absf(hg.ground_y(c.x, c.z) - hg.floor_y) < 0.001
	results.append({"name":"terrain stays level at every native body","ok":level})
	var cradle_ok := true
	for node: MeshInstance3D in hg.find_children("HullCradle*", "MeshInstance3D", true, false):
		cradle_ok = cradle_ok and (node.transform*node.mesh.get_aabb()).end.y < CrashGround.HULL_UNDERSIDE
	results.append({"name":"hull cradle stays below the hull so it never blocks a drive","ok":cradle_ok})
	for t in targets:
		for i in range(0, verts.size(), 3):
			if Geometry3D.segment_intersects_triangle(eye, t, verts[i], verts[i + 1], verts[i + 2]) != null:
				sight = false
				print("SPINE_BLOCKS ", t)
				break
	# Control: a floor point beyond the spine must read as hidden, or the test proves nothing.
	var control := false
	for i in range(0, verts.size(), 3):
		if Geometry3D.segment_intersects_triangle(eye, Vector3(2.0, hg.floor_y, -4.0), verts[i], verts[i + 1], verts[i + 2]) != null:
			control = true
	sight = sight and control
	results.append({"name":"wreck spine never blocks the first eye's view of the outcrop, pickup, cache, station, bot route or native rock tops","ok":sight})
	results.append({"name":"ground dressing adds no collision or physics body","ok":not has_physics(lg) and not has_physics(mg) and not has_physics(hg)})
	for pair in [low, medium, again, high]:
		(pair[1] as Node).free()
		(pair[0] as Node).free()
	return results
