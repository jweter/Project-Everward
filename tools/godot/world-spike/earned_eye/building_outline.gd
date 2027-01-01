extends RefCounted
## The outline of a building that does not stand yet, taken from its own model: where
## a round bin goes the lines are round. Loops round the model at a few heights, and
## the edge of the whole thing as seen from the eye.
const CrashSite = preload("res://earned_eye/crash_site.gd")
const HEIGHTS := 4
## Masts and lamps are thin: a loop that small says nothing about the shape.
const THIN := 0.25
var site: Node
var known := {}            # building id -> {"points", "loops"}

func _init(crash_site: Node) -> void:
	site = crash_site

## The model's corners and its loops, in the scene. Read once: a building does not change shape.
func shape(id: String) -> Dictionary:
	if known.has(id):
		return known[id]
	var root: Node3D = {"crash-cache-a":site.cache_visual, "crash-station-a":site.station_visual, "crash-fab-a":site.fab_visual}.get(id)
	if root == null:
		return {}
	# The bin is modelled round its own rim and only takes its place once it stands.
	var shift := Vector3.ZERO
	if id == CrashSite.CACHE["id"]:
		var at := CrashSite.point(CrashSite.CACHE["native"])
		shift = Vector3(at.x, maxf(at.y + 0.5*float(CrashSite.CACHE["radius"]), site.floor_surface_y + 0.08), at.z) - root.global_position
	var points := PackedVector3Array()
	_collect(root, points, shift)
	if points.is_empty():
		return {}
	var low := INF
	var high := -INF
	for p in points:
		low = minf(low, p.y)
		high = maxf(high, p.y)
	low = maxf(low, site.floor_surface_y)
	var loops: Array[PackedVector3Array] = []
	var corners := PackedVector3Array()
	var widest := 0.0
	var band := (high - low)/HEIGHTS
	for i in HEIGHTS:
		var flat := PackedVector2Array()
		for p in points:
			if p.y >= low + band*i - 0.01 and p.y <= low + band*(i + 1) + 0.01:
				flat.append(Vector2(p.x, p.z))
		var hull := Geometry2D.convex_hull(flat) if flat.size() > 2 else PackedVector2Array()
		var box := Rect2(hull[0], Vector2.ZERO) if not hull.is_empty() else Rect2()
		for h in hull:
			box = box.expand(h)
		# Enough for the edge of the whole: every corner of a detailed model would take too long to place.
		for h in hull:
			corners.append_array([Vector3(h.x, low + band*i, h.y), Vector3(h.x, low + band*(i + 1), h.y)])
		widest = maxf(widest, box.size.length())
		if hull.size() < 4 or box.size.length() < widest*THIN:
			continue
		# The foot on the ground, and the top edge of its widest part: more lines only tangle.
		for at in ([low, low + band] if i == 0 else [low + band*(i + 1)]):
			var loop := PackedVector3Array()
			for h in hull:
				loop.append(Vector3(h.x, at, h.y))
			if loops.size() < 2:
				loops.append(loop)
			elif box.size.length() > widest*0.8:
				loops[1] = loop
	known[id] = {"points":corners, "loops":loops}
	return known[id]

func _collect(node: Node, into: PackedVector3Array, shift: Vector3) -> void:
	# What is fitted later (walls, lamps lit by work) is hidden now and not part of the plan.
	if node is Node3D and not node.visible and node.get_parent() != site:
		return
	if node is MeshInstance3D and node.mesh != null and String(node.name) != "CacheFill":
		var place: Transform3D = node.global_transform
		for s in node.mesh.get_surface_count():
			for v in node.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				into.append(place*v + shift)
	for child in node.get_children():
		_collect(child, into, shift)

## Pairs of points in the picture. `seen` turns a place in the scene into one; empty when any of it is behind the eye.
func lines(id: String, camera: Camera3D, seen: Callable) -> PackedVector2Array:
	var out := PackedVector2Array()
	var it := shape(id)
	if it.is_empty():
		return out
	var flat := PackedVector2Array()
	for p in it["points"]:
		if camera.is_position_behind(p):
			return PackedVector2Array()
		flat.append(seen.call(p))
	_loop(Geometry2D.convex_hull(flat), out)
	for loop in it["loops"]:
		var ring := PackedVector2Array()
		for p in loop:
			ring.append(seen.call(p))
		ring.append(ring[0])
		_loop(ring, out)
	return out

static func _loop(ring: PackedVector2Array, out: PackedVector2Array) -> void:
	for i in range(1, ring.size()):
		out.append_array([ring[i - 1], ring[i]])
