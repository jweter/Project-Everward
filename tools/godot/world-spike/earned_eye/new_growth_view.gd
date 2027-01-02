extends Node3D
## What grows round a landing place (docs/GROWING_MK1.md): crust and moss on the ground, grass that
## goes along with the eye, and the trees, each where the native field says it stands. The plants are
## those of the living world, because that is where the player learned to write their seeds.
const Living := preload("res://earned_eye/living_shaders.gd")
const Shapes := preload("res://earned_eye/living_shapes.gd")
const WIDE := 47             # squares across, of 20 m each
const BYTES := 8             # crust, moss, grass, parasol, bladder, soil, damp, can
const BLOCK := 6             # squares across in one group of trees
const TREES_MS := 5.0        # a frame, for groups whose trees have grown

var land: Node               # new_world_land.gd
var step := -1               # the minute the picture was made for
var field := PackedByteArray()
var life: ImageTexture
var papers: Array[ShaderMaterial] = []
var grass: Array[MultiMeshInstance3D] = []
var tree_paint: Array[ShaderMaterial] = []
var groups := {}             # block -> [nodes]
var due: Array[Vector2i] = []
var green := 0.0             # the share of all squares that is green

static func grass_code() -> String:
	var code := Living.GRASS
	code = code.replace("void vertex() {", "uniform sampler2D life : repeat_disable, filter_linear, hint_default_black;\nvoid vertex() {")
	code = code.replace("vec4 m = land_at(p);", "vec4 m = vec4(land_at(p).r, 99.0, 0.0, 99.0); vec4 alive = textureLod(life, p/940.0 + 0.5, 0.0);")
	# Each tuft waits for its own share of the square to be green, so a meadow closes by and by.
	return code.replace("float size = (0.55", "grows *= smoothstep(0.02, 0.22, alive.b - 0.75*fract(own*3.7 + n.b)*(1.0 - 0.35*alive.b));\n\tfloat size = (0.55")

func begin(under: Node) -> void:
	name = "Growth"
	land = under
	var blank := Image.create_empty(WIDE, WIDE, false, Image.FORMAT_RGBA8)
	life = ImageTexture.create_from_image(blank)
	land.get_meta("land").set_shader_parameter("life", life)
	land.get_meta("land").set_shader_parameter("alive", 1.0)
	refresh()

func _paint(code: String) -> ShaderMaterial:
	var m := Living.material(code)
	m.set_shader_parameter("noise", land.noise)
	m.set_shader_parameter("map", land.map)
	m.set_shader_parameter("map_m", land.MAP*land.MAP_CELL)
	m.set_shader_parameter("life", life)
	papers.append(m)
	return m

func _meadow() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for flower in [false, true]:
		var m := _paint(grass_code())
		m.set_shader_parameter("span", float(land.detail["span"])*(0.8 if flower else 1.0))
		m.set_shader_parameter("flower", flower)
		var mesh: Mesh = Shapes.flower() if flower else Shapes.tuft({"low":7, "medium":9, "high":11}[land.preset], 4 if land.preset == "high" else 3)
		var node: MultiMeshInstance3D = land._swarm(mesh, m, land.detail["flowers" if flower else "tufts"], func(_i): return Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
		land.remove_child(node)
		add_child(node)
		grass.append(node)

## Brings the picture to the field as it is now. True when something had changed.
func refresh() -> bool:
	var sim: Object = land.sim
	var all: PackedByteArray = sim.get_growth_map()
	if all == field or all.size() != WIDE*WIDE*BYTES:
		return false
	var was := field
	field = all
	var bytes := PackedByteArray()
	bytes.resize(WIDE*WIDE*4)
	var grown := {}
	var count := 0
	var any_grass := false
	for k in range(WIDE*WIDE):
		var b := k*BYTES
		var wood := mini(255, all[b + 3] + all[b + 4])
		bytes[k*4] = all[b]
		bytes[k*4 + 1] = all[b + 1]
		bytes[k*4 + 2] = all[b + 2]
		bytes[k*4 + 3] = wood
		any_grass = any_grass or all[b + 2] > 20
		if all[b] > 128 or all[b + 1] > 76 or all[b + 2] > 76:
			count += 1
		# A tree is set anew when it has grown enough to be seen to have grown.
		if was.is_empty() and wood > 0 or not was.is_empty() and (absi(all[b + 3] - was[b + 3]) > 0 or absi(all[b + 4] - was[b + 4]) > 0):
			grown[Vector2i((k % WIDE)/BLOCK, (k/WIDE)/BLOCK)] = true
	green = float(count)/(WIDE*WIDE)
	life.update(Image.create_from_data(WIDE, WIDE, false, Image.FORMAT_RGBA8, bytes))
	if any_grass and grass.is_empty():
		_meadow()
	for block in grown:
		if not block in due:
			due.append(block)
	return true

func build_all() -> void:
	while not due.is_empty():
		_trees(due.pop_front())

func _trees(block: Vector2i) -> void:
	if tree_paint.is_empty():
		for kind in range(2):
			var m := _paint(Living.TREE)
			m.set_shader_parameter("kind", kind)
			tree_paint.append(m)
	var all: PackedFloat32Array = land.sim.get_growth_trees(block.x*BLOCK - 23, block.y*BLOCK - 23, BLOCK)
	for node in groups.get(block, []):
		node.queue_free()
	var nodes := []
	var near: float = land.detail["near"]
	for kind in range(2):
		var mine := []
		for i in range(0, all.size(), 6):
			if int(all[i]) == kind:
				mine.append(i)
		if mine.is_empty():
			continue
		for fine in range(3):
			var many := MultiMesh.new()
			many.transform_format = MultiMesh.TRANSFORM_3D
			many.use_custom_data = true
			many.mesh = _shape(kind, fine)
			many.instance_count = mine.size()
			for n in range(mine.size()):
				var i: int = mine[n]
				var size := all[i + 4]
				many.set_instance_transform(n, Transform3D(Basis(Vector3.UP, all[i + 5]).scaled(Vector3.ONE*size), Vector3(all[i + 1], all[i + 2] - 0.10*size, all[i + 3])))
				many.set_instance_custom_data(n, Color(fposmod(all[i + 5]*3.7, 1.0), size, 0, 0))
			var node := MultiMeshInstance3D.new()
			node.multimesh = many
			node.material_override = tree_paint[kind]
			node.visibility_range_begin = [0.0, near, near*2.4][fine]
			node.visibility_range_end = [near, near*2.4, 0.0][fine]
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if fine < 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(node)
			nodes.append(node)
	groups[block] = nodes

static var _shapes := {}
static func _shape(kind: int, fine: int) -> ArrayMesh:
	var key := kind*3 + fine
	if not _shapes.has(key):
		_shapes[key] = Shapes.parasol(fine) if kind == 0 else Shapes.bladders(fine)
	return _shapes[key]

## sky: get_new_sky. eye, rover: where the camera and the rover are.
func show_sky(sky: Dictionary, eye: Vector3, wind: Vector2, night: float) -> void:
	var now := int(float(sky["t_s"])/60.0)
	if now != step:
		step = now
		refresh()
	var began := Time.get_ticks_usec()
	while not due.is_empty() and (Time.get_ticks_usec() - began)/1000.0 < TREES_MS:
		_trees(due.pop_front())
	# The leaves go by the warmth of the season, as they do where they come from.
	var mean := float(land.world["sites"][int(sky["site"])]["mean_c"])
	var leaf := clampf((mean + 1.0)/9.0, 0.0, 1.0)
	for m in papers:
		for one in [["leaf", leaf], ["turn", smoothstep(7.0, 2.0, mean)*0.8], ["snow", 0.0], ["bloom", smoothstep(9.0, 14.0, mean)], ["wet", float(sky["wet"])], ["night", night], ["clock", fposmod(float(sky["t_s"]), 7200.0)], ["wind", wind], ["eye", eye], ["rover", eye]]:
			m.set_shader_parameter(one[0], one[1])
