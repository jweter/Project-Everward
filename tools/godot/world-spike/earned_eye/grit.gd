extends Node3D
## Loose pebbles round the eye: real little stones where the camera is close
## enough to see that painted ones are flat. Laid out by place, not by time, so
## the same spot always has the same stones. Presentation only; far too small
## for the drive to notice.
const Surfaces = preload("res://earned_eye/surfaces.gd")
const TILE := 3.0
const SEED := 0x6217
const SHADE := 1         # tiles round the eye whose stones throw shadows

var ground: Node3D
var stone: Material
var reach := 0
var per_tile := 0
var fine := false     # whether the tiles underfoot get the denser stones
var stood := Vector2i(1 << 30, 0)
var tiles := {}
var lists := {}       # the stones of each tile laid out
var spare: Array[MultiMeshInstance3D] = []
var patches := FastNoiseLite.new()

func setup(crash_ground: Node3D, material: Material, preset: Dictionary) -> void:
	name = "Grit"
	ground = crash_ground
	stone = material
	reach = int(preset.get("grit_reach", 0))
	per_tile = int(preset.get("grit", 0))
	fine = per_tile >= 400
	patches.seed = SEED
	patches.frequency = 0.23

## Builds the nearest missing tile, one a frame, and hands back those left behind.
## After a jump (a loaded save, the first look) it lays the whole field at once,
## about 0.4 s on the high setting, so stones never sprout in front of the eye.
func follow(eye: Vector3) -> void:
	if per_tile <= 0:
		return
	var here := Vector2i(floori(eye.x/TILE), floori(eye.z/TILE))
	for key: Vector2i in tiles.keys():
		if maxi(absi(key.x - here.x), absi(key.y - here.y)) > reach + 1:
			var node: MultiMeshInstance3D = tiles[key]
			if node != null:
				node.hide()
				spare.append(node)
			tiles.erase(key)
			lists.erase(key)
	var jumped := not tiles.has(here)
	if here != stood:
		stood = here
		for key: Vector2i in tiles:
			if tiles[key] != null:
				tiles[key].multimesh.mesh = _shape(key)
				_shade(key, tiles[key])
	for ring in range(reach + 1):
		for dx in range(-ring, ring + 1):
			for dz in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dz)) != ring:
					continue
				var key := here + Vector2i(dx, dz)
				if not tiles.has(key):
					tiles[key] = _lay(key)
					if not jumped:
						return

## The ground's clear lane has moved: lay every tile again.
func relay() -> void:
	for node: MultiMeshInstance3D in tiles.values():
		if node != null:
			node.hide()
			spare.append(node)
	tiles.clear()
	lists.clear()

static func layout(key: Vector2i, count: int, noise: FastNoiseLite, clear: Callable, height: Callable) -> Array[Transform3D]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(key.x, key.y, SEED))
	var out: Array[Transform3D] = []
	for i in range(count):
		var p := Vector3((key.x + rng.randf())*TILE, 0, (key.y + rng.randf())*TILE)
		var size := minf(0.019*pow(1.0 - rng.randf()*0.995, -0.46), 0.12)
		var turn := Basis(Vector3.UP, rng.randf()*TAU)*Basis(Vector3.RIGHT, rng.randf()*TAU)
		# Flat side down, whichever way it tumbled.
		var squash := rng.randf_range(0.52, 0.85)
		var sunk := rng.randf_range(0.05, 0.45)
		if rng.randf() > 0.18 + 0.82*smoothstep(-0.25, 0.35, noise.get_noise_2d(p.x, p.z)) or not clear.call(p, size):
			continue
		p.y = float(height.call(p.x, p.z)) + size*squash*(sunk - 0.12)
		out.append(Transform3D(turn.scaled(Vector3(size, size*squash, size)), p))
	return out

## Broken faces only show close up: the stones underfoot get the most, the ring round
## them fewer, and all the rest are thirty-two faces each.
func _shape(key: Vector2i) -> Mesh:
	var kind := posmod(key.x*7 + key.y*13, Surfaces.KINDS)
	var off := maxi(absi(key.x - stood.x), absi(key.y - stood.y))
	return Surfaces.pebble(kind) if off > 1 else Surfaces.rock(kind, 1 if fine and off == 0 else 0)

## A shadow costs a stone twice over again, wherever it lies: the distance that hides far stones
## does not hide them from the sun. Farther off, a shadow is a pixel or two under the stone.
func _shade(key: Vector2i, node: MultiMeshInstance3D) -> void:
	var near := maxi(absi(key.x - stood.x), absi(key.y - stood.y)) <= SHADE
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if near else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Triangles in all the stones laid out now.
func triangles() -> int:
	var sum := 0
	for key: Vector2i in lists:
		var mesh: Mesh = tiles[key].multimesh.mesh
		sum += lists[key].size()*mesh.surface_get_array_index_len(0)/3
	return sum

func clear(p: Vector3, size: float) -> bool:
	return ground.clear_of_bodies(p, size) and not ground.pressed.has(Vector2i(floori(p.x/ground.PRESS_CELL), floori(p.z/ground.PRESS_CELL))) and (size < 0.025 or ground.off_lane(p, size))

## Pebbles under a belt go into the dust where they lie.
func press(a: Vector2, b: Vector2, half: float) -> void:
	for key: Vector2i in tiles:
		var node: MultiMeshInstance3D = tiles[key]
		if node == null or not Rect2(Vector2(key)*TILE, Vector2.ONE*TILE).grow(half + 0.8).has_point((a + b)*0.5):
			continue
		var list: Array[Transform3D] = lists[key]
		for i in range(list.size()):
			var at := Vector2(list[i].origin.x, list[i].origin.z)
			if at.distance_to(Geometry2D.get_closest_point_to_segment(at, a, b)) < half:
				node.multimesh.set_instance_transform(i, Transform3D(list[i].basis, list[i].origin - node.position - Vector3(0, list[i].basis.x.length()*1.6, 0)))

func _lay(key: Vector2i) -> MultiMeshInstance3D:
	var list := layout(key, per_tile, patches, clear, ground.ground_y)
	if list.is_empty():
		return null
	lists[key] = list
	var node: MultiMeshInstance3D = spare.pop_back() if not spare.is_empty() else null
	if node == null:
		node = MultiMeshInstance3D.new()
		node.multimesh = MultiMesh.new()
		node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		node.material_override = stone
		node.visibility_range_end = (reach - 0.25)*TILE
		node.visibility_range_end_margin = TILE*1.2
		node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(node)
	node.multimesh.instance_count = 0
	node.multimesh.mesh = _shape(key)
	_shade(key, node)
	node.multimesh.instance_count = list.size()
	var middle := Vector3((key.x + 0.5)*TILE, float(ground.floor_y), (key.y + 0.5)*TILE)
	node.position = middle
	for i in range(list.size()):
		node.multimesh.set_instance_transform(i, Transform3D(list[i].basis, list[i].origin - middle))
	node.show()
	return node
