extends Node3D
## The bay on the living world (docs/LIVING_WORLD_MK1.md): land, sea, brook, sky, weather, plants
## and the lander. The shape of the land, where each tree stands and what the season has done come
## from the native world; here they only get their looks. Built a piece at a time while the lander
## is still on its way down.
const Shaders := preload("res://earned_eye/living_shaders.gd")
const Shapes := preload("res://earned_eye/living_shapes.gd")
const Surfaces := preload("res://earned_eye/surfaces.gd")
const VisualQuality := preload("res://earned_eye/visual_quality.gd")
const MAP := 640
const MAP_CELL := 2.0
const TREE_BLOCK := 90.0
const DETAIL := {
	"low":{"cell":4.0, "tufts":7000, "flowers":700, "span":44.0, "near":70.0, "wood":430.0, "drops":1200, "shadow":120.0},
	"medium":{"cell":2.5, "tufts":15000, "flowers":1800, "span":54.0, "near":110.0, "wood":750.0, "drops":2600, "shadow":190.0},
	"high":{"cell":2.0, "tufts":42000, "flowers":5000, "span":84.0, "near":170.0, "wood":1000.0, "drops":4200, "shadow":260.0}}

var sim: Object
var preset := "medium"
var detail: Dictionary
var sun: DirectionalLight3D
var moonlight: DirectionalLight3D
var environment := Environment.new()
var sky_paint: ShaderMaterial
var told: Array[ShaderMaterial] = []      # everything that knows the season
var water: ShaderMaterial
var rover_body: Node3D          # only seen by somebody who has left it
var hearth: OmniLight3D         # of its open heater
var environment_up := 0.0       # how high the sun stands
var falling: Array[ShaderMaterial] = []
var drops: Array[MultiMeshInstance3D] = []
var noise: ImageTexture
var map: ImageTexture
var lander: Node3D
var lamp: SpotLight3D
var chute: MeshInstance3D
var jobs: Array[Callable] = []
var built := 0
var mist := 0.0

func mount(native: Object, quality: String) -> void:
	name = "LivingLand"
	sim = native
	preset = quality if DETAIL.has(quality) else "medium"
	detail = DETAIL[preset]
	_light()
	jobs = [_pictures, _near_land, _far_land, _sea, _brook, _grass, _weather, _lander]
	for block in _wood_blocks():
		jobs.append(_wood.bind(block))

func ready_share() -> float:
	return 1.0 if jobs.is_empty() else float(built)/(built + jobs.size())

## One piece each call, so nothing stands still while it is made.
func build_some(most_ms := 12.0) -> void:
	var began := Time.get_ticks_usec()
	while not jobs.is_empty() and (Time.get_ticks_usec() - began)/1000.0 < most_ms:
		jobs.pop_front().call()
		built += 1

func build_all() -> void:
	while not jobs.is_empty():
		build_some(1000.0)

func _light() -> void:
	var p: Dictionary = VisualQuality.PRESETS[preset]
	sky_paint = Shaders.material(Shaders.SKY)
	var sky := Sky.new()
	sky.sky_material = sky_paint
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_sky_contribution = 1.0
	environment.ambient_light_energy = 0.75
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.14
	environment.adjustment_saturation = 1.16
	environment.ssao_enabled = p["ssao"]
	environment.ssao_radius = 1.6
	environment.ssao_intensity = 1.6
	environment.ssil_enabled = p["ssil"]
	environment.glow_enabled = p["glow"]
	environment.glow_intensity = 0.55
	environment.glow_bloom = 0.04
	environment.glow_hdr_threshold = 1.1
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	environment.fog_aerial_perspective = 0.75
	environment.fog_sky_affect = 0.0
	environment.volumetric_fog_enabled = p["volumetric"]
	environment.volumetric_fog_length = 110.0
	environment.volumetric_fog_detail_spread = 1.6
	environment.volumetric_fog_ambient_inject = 0.35
	environment.volumetric_fog_anisotropy = 0.62
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if preset != "low" else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = detail["shadow"]
	sun.directional_shadow_split_1 = 0.07
	sun.directional_shadow_split_2 = 0.2
	sun.directional_shadow_split_3 = 0.5
	sun.directional_shadow_blend_splits = preset == "high"
	sun.light_angular_distance = 0.5
	sun.shadow_bias = 0.12
	sun.shadow_normal_bias = 2.6
	sun.shadow_blur = p["shadow_blur"]
	add_child(sun)
	moonlight = DirectionalLight3D.new()
	moonlight.light_color = Color(0.55, 0.68, 1.0)
	moonlight.light_specular = 0.2
	moonlight.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	moonlight.rotation_degrees = Vector3(-52, 140, 0)
	add_child(moonlight)

func _tell(m: ShaderMaterial) -> ShaderMaterial:
	m.set_shader_parameter("noise", noise)
	m.set_shader_parameter("map", map)
	m.set_shader_parameter("map_m", MAP*MAP_CELL)
	told.append(m)
	return m

## Four kinds of lumps in one picture that repeats without a seam.
static func lumps_picture(size: int) -> ImageTexture:
	var parts: Array[Image] = []
	for i in range(4):
		var f := FastNoiseLite.new()
		f.seed = 11 + i*7
		f.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		f.frequency = [5.0, 7.0, 9.0, 4.0][i]/size
		f.fractal_octaves = 5
		var picture := f.get_seamless_image(size, size, false, false, 0.12, true)
		picture.convert(Image.FORMAT_L8)
		parts.append(picture)
	var bytes := PackedByteArray()
	bytes.resize(size*size*4)
	var data := parts.map(func(p): return p.get_data())
	for c in range(4):
		var from: PackedByteArray = data[c]
		for i in range(size*size):
			bytes[i*4 + c] = from[i]
	var image := Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, bytes)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func _pictures() -> void:
	noise = lumps_picture(256 if preset == "low" else 512)
	var land: PackedFloat32Array = sim.get_world_map(MAP, MAP_CELL)
	var chart := Image.create_from_data(MAP, MAP, false, Image.FORMAT_RGBAF, land.to_byte_array())
	chart.convert(Image.FORMAT_RGBAH)
	map = ImageTexture.create_from_image(chart)
	sky_paint.set_shader_parameter("noise", noise)

func _surface(m: ShaderMaterial, names: Dictionary) -> ShaderMaterial:
	for key in names:
		m.set_shader_parameter(key + "_c", Surfaces.texture(names[key] + "_colour"))
		m.set_shader_parameter(key + "_n", Surfaces.texture(names[key] + "_normal"))
	return m

func _patch(corner: Vector2, across: int, down: int, cell: float, hole: float, paint: Material, casts: bool) -> void:
	var arrays: Array = sim.get_world_patch(corner, across, down, cell, hole)
	if arrays.is_empty() or arrays[Mesh.ARRAY_INDEX].is_empty():
		return
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func _near_land() -> void:
	var paint := _surface(_tell(Shaders.material(Shaders.LAND)), {"rock":"rock", "sand":"sand", "dirt":"gravel"})
	set_meta("land", paint)
	var cell: float = detail["cell"]
	var blocks := 6
	var wide := 960.0/blocks
	for j in range(blocks):
		for i in range(blocks):
			_patch(Vector2(-480.0 + i*wide, -480.0 + j*wide), int(wide/cell), int(wide/cell), cell, 0.0, paint, true)

func _far_land() -> void:
	var paint: ShaderMaterial = get_meta("land")
	_patch(Vector2(-1920, -1920), 320, 320, 12.0, 480.0, paint, false)
	_patch(Vector2(-9600, -9600), 320, 320, 60.0, 1920.0, paint, false)

## Rings that grow with distance, out to where the mist takes them.
func _sea() -> void:
	water = _tell(Shaders.material(Shaders.WATER))
	var b := Shapes.new()
	var sides := 160 if preset != "low" else 96
	var r := 0.0
	var rings := 0
	while r < 26000.0:
		for s in range(sides + 1):
			var a := TAU*s/sides
			b.point(Vector3(cos(a)*r, 0, sin(a)*r), Vector3.UP)
		r += maxf(1.6 if preset == "high" else 2.4, r*0.045)
		rings += 1
	for i in range(rings - 1):
		for s in range(sides):
			var p := i*(sides + 1) + s
			b.quad(p, p + sides + 1, p + 1, p + sides + 2)
	var node := MeshInstance3D.new()
	node.mesh = b.mesh()
	node.material_override = water
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = Vector3(0, 0, 130)
	node.name = "Sea"
	add_child(node)

func _brook() -> void:
	var paint := _tell(Shaders.material(Shaders.WATER))
	paint.set_shader_parameter("brook", true)
	var path: PackedVector3Array = sim.get_world_brook(-900.0, 118.0, 2.0)
	var b := Shapes.new()
	for i in range(path.size()):
		var along := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var side := Vector3(-along.z, 0, along.x)*5.2
		for s in range(4):
			b.point(path[i] + Vector3.UP*0.06 + side*(s/1.5 - 1.0), Vector3.UP)
	for i in range(path.size() - 1):
		for s in range(3):
			var p := i*4 + s
			b.quad(p, p + 1, p + 4, p + 5)
	var node := MeshInstance3D.new()
	node.mesh = b.mesh()
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func _swarm(mesh: Mesh, paint: Material, count: int, seeds: Callable) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = mesh
	many.instance_count = count
	for i in range(count):
		many.set_instance_transform(i, Transform3D.IDENTITY)
		many.set_instance_custom_data(i, seeds.call(i))
	many.custom_aabb = AABB(Vector3(-3000, -200, -3000), Vector3(6000, 1200, 6000))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func _grass() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var seeds := func(_i): return Color(rng.randf(), rng.randf(), rng.randf(), rng.randf())
	var paint := _tell(Shaders.material(Shaders.GRASS))
	paint.set_shader_parameter("span", detail["span"])
	_swarm(Shapes.tuft({"low":7, "medium":9, "high":11}[preset], 4 if preset == "high" else 3), paint, detail["tufts"], seeds).name = "Grass"
	var buds := _tell(Shaders.material(Shaders.GRASS))
	buds.set_shader_parameter("span", float(detail["span"])*0.8)
	buds.set_shader_parameter("flower", true)
	_swarm(Shapes.flower(), buds, detail["flowers"], seeds).name = "Flowers"

func _weather() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var one := QuadMesh.new()
	one.size = Vector2.ONE
	for flakes in [false, true]:
		var paint := Shaders.material(Shaders.FALLING)
		paint.set_shader_parameter("flakes", flakes)
		falling.append(paint)
		drops.append(_swarm(one, paint, detail["drops"], func(_i): return Color(rng.randf(), rng.randf(), rng.randf(), rng.randf())))

func _wood_blocks() -> Array:
	var out := []
	var most: float = detail["wood"]
	var n := int(ceilf(most/TREE_BLOCK))
	for j in range(-n, n + 1):
		for i in range(-n, n + 1):
			var middle := Vector2(i + 0.5, j + 0.5)*TREE_BLOCK
			if middle.length() < most and middle.y < 260.0:
				out.append(Rect2(Vector2(i, j)*TREE_BLOCK, Vector2.ONE*TREE_BLOCK))
	out.sort_custom(func(a, b): return a.get_center().length_squared() < b.get_center().length_squared())
	return out

var _tree_paint: Array[ShaderMaterial] = []
var _tree_mesh := {}

func _wood(block: Rect2) -> void:
	if _tree_paint.is_empty():
		for kind in range(2):
			var paint := _tell(Shaders.material(Shaders.TREE))
			paint.set_shader_parameter("kind", kind)
			_tree_paint.append(paint)
			for fine in range(3):
				_tree_mesh[kind*3 + fine] = Shapes.parasol(fine) if kind == 0 else Shapes.bladders(fine)
		_tree_paint.append(_tell(Shaders.material(Shaders.STONE)))
		_tree_paint[2].set_shader_parameter("rock_c", Surfaces.texture("rock_colour"))
		_tree_paint[2].set_shader_parameter("rock_n", Surfaces.texture("rock_normal"))
	var trees: PackedFloat32Array = sim.get_world_trees(block)
	var sorts := [[], [], []]
	for i in range(0, trees.size(), 5):
		sorts[int(trees[i])].append(i)
	var places := PackedVector2Array()
	for i in range(0, trees.size(), 5):
		places.append(Vector2(trees[i + 1], trees[i + 2]))
	var high: PackedFloat32Array = sim.get_world_ground(places)
	var middle := block.get_center()
	var away := middle.length()
	var near: float = detail["near"]
	for kind in range(3):
		if sorts[kind].is_empty() or (kind == 2 and away > 420.0):
			continue
		# The eye never gets further out than the rover may, so far woods need only their far shape.
		var levels := [0, 1, 2] if kind < 2 else [0]
		for fine in levels:
			var from: float = [0.0, near, near*2.4][fine]
			var to: float = [near, near*2.4, 0.0][fine]
			if kind < 2 and to > 0.0 and away - 64.0 - 460.0 > to:
				continue
			var many := MultiMesh.new()
			many.transform_format = MultiMesh.TRANSFORM_3D
			many.use_custom_data = true
			many.mesh = _tree_mesh[kind*3 + fine] if kind < 2 else Surfaces.rock(int(absf(middle.x*0.37 + middle.y*0.11)) % Surfaces.KINDS, 1)
			many.instance_count = sorts[kind].size()
			for n in range(sorts[kind].size()):
				var i: int = sorts[kind][n]
				var size := trees[i + 3]
				var turn := Basis(Vector3.UP, trees[i + 4])
				if kind == 2:
					turn = turn*Basis(Vector3.RIGHT, trees[i + 4]*1.7)
				var where := Vector3(trees[i + 1], high[i/5] - (0.12 if kind < 2 else 0.18*size), trees[i + 2])
				many.set_instance_transform(n, Transform3D(turn.scaled(Vector3.ONE*size), where) if kind < 2 else Transform3D(turn.scaled(Vector3(1.0, 0.72, 1.0)*size), where))
				many.set_instance_custom_data(n, Color(fposmod(trees[i + 4]*3.7 + size*5.1, 1.0), size, 0, 0))
			var node := MultiMeshInstance3D.new()
			node.multimesh = many
			node.material_override = _tree_paint[kind]
			node.position = Vector3.ZERO
			if kind < 2:
				# Measured from the block's own middle, so give or take its size.
				node.visibility_range_begin = from
				node.visibility_range_end = to
				node.visibility_range_begin_margin = 0.0
			else:
				node.visibility_range_end = 260.0
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if fine < 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(node)

static func metal(colour: Color, rough: float, shine: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = rough
	m.metallic = shine
	return m

func _part(under: Node, mesh: Mesh, paint: Material, where: Vector3, turn := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	node.position = where
	node.rotation = turn
	under.add_child(node)
	return node

static func rod(radius: float, tall: float, sides := 10, top := -1.0) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.bottom_radius = radius
	m.top_radius = radius if top < 0.0 else top
	m.height = tall
	m.radial_segments = sides
	m.rings = 1
	return m

func _lander() -> void:
	lander = Node3D.new()
	lander.name = "Lander"
	add_child(lander)
	var foil := metal(Color(0.83, 0.58, 0.24), 0.32, 0.95)
	var grey := metal(Color(0.46, 0.47, 0.50), 0.42, 0.85)
	var dark := metal(Color(0.075, 0.08, 0.09), 0.60, 0.4)
	var white := metal(Color(0.80, 0.80, 0.78), 0.55, 0.0)
	_part(lander, rod(1.05, 0.62, 8), foil, Vector3(0, 1.12, 0), Vector3(0, PI/8.0, 0))
	_part(lander, rod(1.16, 0.07, 8), grey, Vector3(0, 1.45, 0), Vector3(0, PI/8.0, 0))
	_part(lander, rod(1.12, 0.06, 8), grey, Vector3(0, 0.80, 0), Vector3(0, PI/8.0, 0))
	_part(lander, rod(0.62, 0.42, 8, 0.45), white, Vector3(0, 1.70, 0), Vector3(0, PI/8.0, 0))
	for i in range(4):
		var a := PI/4.0 + i*PI/2.0
		var out := Vector3(cos(a), 0, sin(a))
		_strut(lander, out*0.95 + Vector3.UP*1.35, out*1.95 + Vector3.UP*0.10, 0.045, grey)
		_strut(lander, out.rotated(Vector3.UP, 0.42)*1.0 + Vector3.UP*0.82, out*1.70 + Vector3.UP*0.44, 0.028, grey)
		_strut(lander, out.rotated(Vector3.UP, -0.42)*1.0 + Vector3.UP*0.82, out*1.70 + Vector3.UP*0.44, 0.028, grey)
		_part(lander, rod(0.27, 0.06, 14, 0.20), dark, out*1.97 + Vector3.UP*0.03)
		_part(lander, rod(0.17, 0.26, 12, 0.08), dark, out.rotated(Vector3.UP, PI/4.0)*0.62 + Vector3.UP*0.66)
	# The ramp the rover rolled down, toward the sea.
	for side in [-0.36, 0.36]:
		_strut(lander, Vector3(side, 0.92, 1.0), Vector3(side, 0.04, 3.1), 0.05, grey)
	for i in range(9):
		var t := i/8.0
		_strut(lander, Vector3(-0.36, lerpf(0.92, 0.05, t), lerpf(1.0, 3.05, t)), Vector3(0.36, lerpf(0.92, 0.05, t), lerpf(1.0, 3.05, t)), 0.018, dark)
	var mast := rod(0.03, 1.5, 8)
	_part(lander, mast, grey, Vector3(-0.35, 2.55, -0.2))
	var dish := SphereMesh.new()
	dish.radius = 0.36
	dish.height = 0.22
	dish.is_hemisphere = true
	_part(lander, dish, white, Vector3(-0.35, 3.32, -0.2), Vector3(PI*0.80, 0.4, 0))
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.72, 0.42)
	light.omni_range = 9.0
	light.light_energy = 0.0
	light.position = Vector3(0, 2.1, 1.2)
	light.name = "Beacon"
	lander.add_child(light)
	var bulb := metal(Color(1.0, 0.75, 0.45), 0.4, 0.0)
	bulb.emission_enabled = true
	bulb.emission = Color(1.0, 0.66, 0.34)
	bulb.emission_energy_multiplier = 2.0
	_part(lander, rod(0.05, 0.10, 10), bulb, Vector3(0.35, 1.98, 0.2))
	lander.position = Vector3(0, sim.get_world_ground(PackedVector2Array([Vector2.ZERO]))[0] - 0.03, 0)

func _strut(under: Node, a: Vector3, b: Vector3, thick: float, paint: Material) -> void:
	var node := _part(under, rod(thick, a.distance_to(b), 8), paint, (a + b)*0.5)
	var y := (b - a).normalized()
	var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.UP).normalized()
	node.basis = Basis(x, y, x.cross(y))

static func sunlight(up: float) -> Color:
	return Color(1.0, 0.36, 0.13).lerp(Color(1.0, 0.70, 0.44), smoothstep(0.0, 0.16, up)).lerp(Color(1.0, 0.94, 0.84), smoothstep(0.14, 0.55, up))

## Brings all of it to the moment. sky: get_world_sky(). eye: where the camera is. rover: where its wheels are.
func present(sky: Dictionary, eye: Vector3, rover: Vector3) -> void:
	var toward: Vector3 = sky["sun"]
	var up := toward.y
	environment_up = up
	environment.fog_sky_affect = 0.0
	environment.fog_aerial_perspective = 0.75
	environment.adjustment_saturation = 1.16
	var cloud: float = sky["cloud"]
	var wet: float = sky["wet"]
	var night := 1.0 - smoothstep(-0.16, 0.03, up)
	var clock := fposmod(float(sky["t_s"]), 7200.0)
	var to: float = sky["wind_to"]
	var wind := Vector2(cos(to), sin(to))*float(sky["wind_mps"])*0.3
	var through := 1.0 - 0.80*smoothstep(0.45, 1.0, cloud)
	sun.visible = up > -0.02
	if absf(up) < 0.999:
		sun.look_at_from_position(toward*100.0, Vector3.ZERO, Vector3.UP)
	sun.light_color = sunlight(up)
	sun.light_energy = 4.2*smoothstep(-0.01, 0.20, up)*through
	sun.light_volumetric_fog_energy = 1.3
	moonlight.light_energy = 0.17*night*(1.0 - 0.6*cloud)
	# The eye opens as it gets dark, not so far that night stops being night.
	environment.tonemap_exposure = lerpf(1.02, 3.0, smoothstep(0.12, -0.20, up))*lerpf(1.0, 1.25, wet)
	environment.ambient_light_energy = lerpf(1.25, 0.75, smoothstep(0.12, 0.50, up))
	var day := smoothstep(-0.12, 0.25, up)
	var haze := Color(0.012, 0.018, 0.028).lerp(Color(0.50, 0.63, 0.68), day)
	haze = haze.lerp(Color(0.52, 0.32, 0.26), 0.55*smoothstep(-0.12, 0.03, up)*(1.0 - smoothstep(0.08, 0.32, up)))
	haze = haze.lerp(Color(haze.get_luminance(), haze.get_luminance(), haze.get_luminance())*0.9, 0.6*wet)
	# Mist over the bay in the cool of a calm morning.
	var morning := smoothstep(0.20, 0.27, sky["day"])*smoothstep(0.42, 0.31, sky["day"])*smoothstep(4.6, 2.2, sky["wind_mps"])
	mist = morning
	environment.fog_light_color = haze
	environment.fog_light_energy = 1.0
	environment.fog_sun_scatter = 0.12*day
	environment.fog_density = lerpf(0.00017, 0.0021, wet) + 0.0007*morning
	environment.volumetric_fog_density = lerpf(0.0035, 0.016, maxf(wet*0.8, morning))
	environment.volumetric_fog_albedo = Color(0.86, 0.90, 0.95)
	environment.sky_custom_fov = 0.0
	sky_paint.set_shader_parameter("sun", toward)
	sky_paint.set_shader_parameter("cloud", cloud)
	sky_paint.set_shader_parameter("wet", wet)
	sky_paint.set_shader_parameter("clock", clock)
	sky_paint.set_shader_parameter("wind", wind)
	sky_paint.set_shader_parameter("pole", Vector3(0, sin(sky["site_lat"]), -cos(sky["site_lat"])))
	sky_paint.set_shader_parameter("turned", TAU*fposmod(float(sky["t_s"])/float(sky["day_s"]) + float(sky["year"]), 1.0))
	sky_paint.set_shader_parameter("cold", smoothstep(9.0, 0.0, sky["mean_c"]))
	var bloom := smoothstep(0.15, 0.55, sky["leaf"])*(1.0 - smoothstep(0.17, 0.30, sky["year"])) if sky["year"] < 0.5 else 0.0
	for m in told:
		m.set_shader_parameter("snow", sky["snow_m"])
		m.set_shader_parameter("leaf", sky["leaf"])
		m.set_shader_parameter("turn", sky["turn"])
		m.set_shader_parameter("ice", sky["ice"])
		m.set_shader_parameter("wet", 0.0 if sky["snowing"] else wet)
		m.set_shader_parameter("bloom", bloom)
		m.set_shader_parameter("night", night)
		m.set_shader_parameter("clock", clock)
		m.set_shader_parameter("wind", wind)
		m.set_shader_parameter("eye", eye)
		m.set_shader_parameter("rover", rover)
	if water != null:
		water.set_shader_parameter("glow", 1.0)
	for i in range(falling.size()):
		var on: bool = bool(sky["snowing"]) == (i == 1)
		falling[i].set_shader_parameter("amount", smoothstep(0.02, 0.8, wet) if on else 0.0)
		falling[i].set_shader_parameter("eye", eye)
		falling[i].set_shader_parameter("wind", wind)
		falling[i].set_shader_parameter("clock", clock)
		falling[i].set_shader_parameter("light", Vector3(haze.r, haze.g, haze.b)*(1.25 if i == 1 else 1.05))
		drops[i].visible = on and wet > 0.02
	if lander != null:
		lander.get_node("Beacon").light_energy = 1.4*smoothstep(0.10, -0.06, up)

## What the animals taught, and where the eye is: more light at night, the rover seen from outside, the world under water.
func tune(info: Dictionary, warm: bool, outside: bool, under: bool, eye: Vector3) -> void:
	if info["night_eye"] and not outside:
		environment.tonemap_exposure *= lerpf(1.0, 1.9, smoothstep(0.10, -0.12, environment_up))
	if rover_body == null and outside:
		_rover()
	if rover_body != null:
		rover_body.visible = outside
		if outside:
			rover_body.position = info["rover"]
			rover_body.rotation.y = float(info["rover_yaw"])
	if hearth == null and warm:
		hearth = OmniLight3D.new()
		hearth.light_color = Color(1.0, 0.52, 0.24)
		hearth.omni_range = 7.0
		add_child(hearth)
	if hearth != null:
		hearth.light_energy = 1.2 if warm else 0.0
		hearth.position = (info["rover"] as Vector3) + Vector3(0, 0.55, 0)
	if not under:
		return
	# Red goes first in water, and nothing is far.
	var day := smoothstep(-0.12, 0.35, environment_up)
	var deep := clampf(-eye.y/14.0, 0.0, 1.0)
	environment.fog_light_color = Color(0.010, 0.050, 0.075).lerp(Color(0.075, 0.33, 0.36).lerp(Color(0.02, 0.13, 0.20), deep), day)
	environment.fog_density = 0.085
	environment.fog_sky_affect = 1.0
	environment.fog_aerial_perspective = 0.0
	environment.volumetric_fog_density = 0.0
	environment.fog_sun_scatter = 0.35*day
	environment.adjustment_saturation = 0.92

func _rover() -> void:
	rover_body = Node3D.new()
	rover_body.name = "Rover"
	add_child(rover_body)
	var white := metal(Color(0.80, 0.80, 0.77), 0.45, 0.2)
	var dark := metal(Color(0.10, 0.10, 0.11), 0.8, 0.1)
	var grey := metal(Color(0.42, 0.42, 0.43), 0.4, 0.8)
	var hull := BoxMesh.new()
	hull.size = Vector3(1.35, 0.30, 0.80)
	_part(rover_body, hull, white, Vector3(0, 0.62, 0))
	var deck := BoxMesh.new()
	deck.size = Vector3(1.05, 0.05, 0.92)
	_part(rover_body, deck, dark, Vector3(-0.12, 0.80, 0))
	for side in [-1.0, 1.0]:
		for x in [-0.72, 0.0, 0.72]:
			_part(rover_body, rod(0.27, 0.20, 18), dark, Vector3(x, 0.27, side*0.66), Vector3(PI*0.5, 0, 0))
			_part(rover_body, rod(0.12, 0.22, 10), grey, Vector3(x, 0.27, side*0.66), Vector3(PI*0.5, 0, 0))
			_strut(rover_body, Vector3(x, 0.27, side*0.52), Vector3(x*0.5, 0.60, side*0.38), 0.03, grey)
	_part(rover_body, rod(0.04, 0.62, 10), grey, Vector3(0.45, 1.05, 0))
	var head := BoxMesh.new()
	head.size = Vector3(0.16, 0.16, 0.34)
	_part(rover_body, head, white, Vector3(0.47, 1.40, 0))
	for side in [-1.0, 1.0]:
		_part(rover_body, rod(0.05, 0.03, 12), dark, Vector3(0.56, 1.40, side*0.10), Vector3(0, 0, PI*0.5))
	_part(rover_body, rod(0.16, 0.34, 12), grey, Vector3(-0.72, 0.78, 0), Vector3(0, 0, 0.5))
