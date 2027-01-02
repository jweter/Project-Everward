extends "res://earned_eye/living_land.gd"
## One landing place on a world made by rules (docs/NEW_WORLDS_MK1.md). Its shape, its stones and what
## there is to find come from the native world; the lander, the light and the sea are those of the
## living world, and everything else gets its looks from new_world_looks.gd.
const New := preload("res://earned_eye/new_world_shaders.gd")
const Looks := preload("res://earned_eye/new_world_looks.gd")
const Sights := preload("res://earned_eye/new_world_sights.gd")
const Growth := preload("res://earned_eye/new_growth_view.gd")
const Brine := preload("res://earned_eye/new_sea_view.gd")
const Colony := preload("res://earned_eye/lost_colony.gd")
const Kin := preload("res://earned_eye/other_people.gd")
const ROWS := 40             # of the picture of the land, at a time

const Mill := preload("res://earned_eye/new_mill.gd")
var mills: Array[Node3D] = []
var mill_places := []
var level := 0.0             # where the water stands: below 0 while a lake still fills (docs/LAKES_MK1.md)
var deepest := 0.0
var looked := -1.0           # how far the thaw was when the colours were last mixed
var world: Dictionary
var looks: Dictionary
var form := ""
var ground: Dictionary
var heights := PackedFloat32Array()
var paints := {}
var mine: Array[ShaderMaterial] = []      # all that know the colours of this place
var steams: Array[ShaderMaterial] = []
var sights: Array[Node3D] = []
var dust: ShaderMaterial
var pebbles: ShaderMaterial
var brine: Node3D            # what lives in the water, if anything could (docs/SEAS_MK1.md)
var growth: Node3D           # null where nothing could grow (docs/GROWING_MK1.md)
var house: Node3D            # of another people, where there is one (docs/LOST_COLONIES_MK1.md)

func begin(native: Object, quality: String, here: Dictionary) -> void:
	name = "NewLand"
	sim = native
	world = here
	looks = Looks.of(here)
	ground = native.get_new_ground_facts()
	form = ground["form"]
	preset = quality if DETAIL.has(quality) else "medium"
	detail = DETAIL[preset]
	_light()
	sky_paint = Shaders.material(New.SKY)
	environment.sky.sky_material = sky_paint
	if looks["thick"] <= 0.0:
		environment.fog_enabled = false
		environment.volumetric_fog_enabled = false
	jobs = [_lumps]
	for j in range(0, MAP, ROWS):
		jobs.append(_rows.bind(j))
	jobs.append_array([_map, _paint])
	var blocks := 6
	for j in range(blocks):
		for i in range(blocks):
			jobs.append(_block.bind(Vector2(-480.0 + i*960.0/blocks, -480.0 + j*960.0/blocks), 960.0/blocks))
	jobs.append_array([_middle, _horizon])
	if ground["sea"]:
		jobs.append(_sea)
	for k in range(4):
		jobs.append(_stones.bind(k))
	jobs.append(_pebbles)
	if looks["thick"] > 0.0:
		jobs.append(_weather)
	jobs.append_array([_lander, _stand])
	for k in range(native.get_new_sights().size()/7):
		jobs.append(_sight.bind(k))
	if not native.get_growth_map().is_empty():
		jobs.append(_life)
	if native.get_new_worlds().has("colony"):
		jobs.append(_house)
	if native.get_new_worlds().has("kin"):
		jobs.append(_kin)
	if not native.get_sea_map().is_empty():
		jobs.append(_depths)

func _depths() -> void:
	brine = Brine.new()
	add_child(brine)
	brine.begin(self)
	brine.build_all()

## Meltwater gathers in the low ground: the water is drawn from its deepest place upwards.
func _fill() -> void:
	var risen := float(world.get("warm", {}).get("risen", 0.0))
	if risen <= 0.0 or not jobs.is_empty():
		return
	if not ground["sea"]:
		ground = sim.get_new_ground_facts()
		if not ground["sea"]:
			return
		_sea()
		if not sim.get_sea_map().is_empty():
			_depths()
	if not ground.get("lake", false):
		return
	if deepest == 0.0:
		var field: PackedByteArray = sim.get_sea_map()
		for i in range(6, field.size(), 8):
			deepest = maxf(deepest, field[i]/5.0)
		level = _level(risen)
	# A narrow bottom fills quickly, a wide top slowly. The steps of a minute are not to be seen.
	level = move_toward(level, _level(risen), maxf(0.02, absf(level - _level(risen))*0.1))
	get_node("Sea").position.y = level
	for m in mine:
		m.set_shader_parameter("sea", true)
		m.set_shader_parameter("level", level)
	for k in range(mills.size()):
		if mills[k].position.y < 0.0 or mills[k].has_meta("afloat"):
			if not mills[k].has_meta("afloat"):
				mills[k].set_meta("afloat", mills[k].position.y)
			mills[k].position.y = maxf(mills[k].get_meta("afloat"), level - 0.4)

func _level(risen: float) -> float:
	return -deepest*pow(1.0 - clampf(risen, 0.0, 1.0), 2.0)

func show_mills(at: Array) -> void:
	for k in range(at.size()):
		if k < mill_places.size() and mill_places[k] == at[k]:
			continue
		if k < mills.size():
			mills[k].queue_free()
			mills.resize(k)
			mill_places.resize(k)
		var one: Node3D = Mill.build(self)
		add_child(one)
		one.position = Vector3(at[k].x, sim.get_new_ground(PackedVector2Array([at[k]]))[0], at[k].y)
		one.rotation.y = fposmod(at[k].x*0.37 + at[k].y*0.11, TAU)
		mills.append(one)
		mill_places.append(at[k])
	while mills.size() > at.size():
		mills.pop_back().queue_free()
		mill_places.pop_back()
	for one in mills:
		one.get_node("Wheel").rotation.y = fposmod(Time.get_ticks_msec()*0.0011 + one.position.x, TAU)

## The colours follow the thaw, and so do the plants' first hour and the haze.
func _thaw() -> void:
	var now := float(world.get("thaw", 0.0)) + 0.2*float(world.get("air_bar", 0.0))
	if absf(now - looked) < 0.01:
		return
	looked = now
	looks = Looks.of(world)
	for m in mine:
		m.set_shader_parameter("thaw", float(world.get("thaw", 0.0)))
		for key in ["dust_a", "dust_b"]:
			if not m.has_meta("own_dust"):
				m.set_shader_parameter(key, looks[key])
	if growth == null and jobs.is_empty() and not sim.get_growth_map().is_empty():
		_life()

func _life() -> void:
	growth = Growth.new()
	add_child(growth)
	growth.begin(self)
	growth.build_all()

func _tell(m: ShaderMaterial) -> ShaderMaterial:
	super(m)
	for key in ["dust_a", "dust_b", "rock_a", "rock_b", "crack_c", "seam_c"]:
		m.set_shader_parameter(key, looks[key])
	m.set_shader_parameter("thaw", float(world.get("thaw", 0.0)))
	mine.append(m)
	return m

func _lumps() -> void:
	noise = lumps_picture(256 if preset == "low" else 512)
	sky_paint.set_shader_parameter("noise", noise)

func _rows(from: int) -> void:
	heights.append_array(sim.get_new_map(MAP, MAP_CELL, from, ROWS))

func _map() -> void:
	var chart := Image.create_from_data(MAP, MAP, false, Image.FORMAT_RGBAF, heights.to_byte_array())
	chart.convert(Image.FORMAT_RGBAH)
	map = ImageTexture.create_from_image(chart)
	heights.clear()

func _paint() -> void:
	var paint := _surface(_tell(Shaders.material(New.LAND)), {"rock":"rock", "sand":"sand", "dirt":"gravel"})
	paint.set_shader_parameter("crack_glow", looks["glow"])
	paint.set_shader_parameter("gloss", looks["gloss"])
	paint.set_shader_parameter("plates", float(looks["plates"])*(1.0 if form in ["plain", "cracks"] else 0.35))
	paint.set_shader_parameter("sea", ground["sea"])
	paint.set_shader_parameter("ripples", 0.0 if looks["thick"] <= 0.0 else 1.0 if form == "dunes" else 0.28)
	paint.set_shader_parameter("ripple_way", Vector2(ground["dune_c"], ground["dune_s"]))
	set_meta("land", paint)

func _patch(corner: Vector2, across: int, down: int, cell: float, hole: float, paint: Material, casts: bool) -> void:
	var arrays: Array = sim.get_new_patch(corner, across, down, cell, hole)
	if arrays.is_empty() or arrays[Mesh.ARRAY_INDEX].is_empty():
		return
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func _block(corner: Vector2, wide: float) -> void:
	var cell: float = detail["cell"]
	_patch(corner, int(wide/cell), int(wide/cell), cell, 0.0, get_meta("land"), true)

func _middle() -> void:
	_patch(Vector2(-1920, -1920), 240, 240, 16.0, 480.0, get_meta("land"), false)

func _horizon() -> void:
	_patch(Vector2(-9600, -9600), 240, 240, 80.0, 1920.0, get_meta("land"), false)

func _sea() -> void:
	super()
	water.set_shader_parameter("shallow", looks["shallow"])
	water.set_shader_parameter("abyss", looks["abyss"])
	water.set_shader_parameter("still", 1.0 if ground.get("lake", false) else 0.0)

# ---- Stones

func stone(kind: String) -> ShaderMaterial:
	if not paints.has(kind):
		var m := _tell(Shaders.material(New.STONE))
		m.set_shader_parameter("rock_c", Surfaces.texture("rock_colour"))
		m.set_shader_parameter("rock_n", Surfaces.texture("rock_normal"))
		match kind:
			"iron":
				m.set_shader_parameter("metal", 1.0)
			"bedded":
				m.set_shader_parameter("beds", 1.0)
				m.set_shader_parameter("scale", 0.30)
			"pillar":
				m.set_shader_parameter("scale", 0.7)
				m.set_shader_parameter("rock_a", (looks["rock_b"] as Vector3)*0.9)
				m.set_shader_parameter("rock_b", (looks["rock_b"] as Vector3)*0.6)
			"sinter", "vent":
				var pale := Vector3(1.75, 1.62, 1.38) if kind == "sinter" else Vector3(1.05, 0.93, 0.62) if world["kind"] != "ice" else Vector3(1.9, 1.95, 2.0)
				m.set_shader_parameter("rock_a", pale)
				m.set_shader_parameter("rock_b", pale*Vector3(0.85, 0.62, 0.42))
				m.set_shader_parameter("dust_a", pale)
				m.set_shader_parameter("dust_b", pale*0.9)
				m.set_meta("own_dust", true)
		paints[kind] = m
	return paints[kind]

func crystal() -> ShaderMaterial:
	if not paints.has("crystal"):
		var m := Shaders.material(New.CRYSTAL)
		var c := Color.from_hsv(fposmod(float(world["hue"])*2.3 + 0.45, 1.0), 0.45, 0.95)
		m.set_shader_parameter("tint", Vector3(c.r, c.g, c.b))
		paints["crystal"] = m
	return paints["crystal"]

func glass() -> StandardMaterial3D:
	if not paints.has("glass"):
		var m := metal(Color(0.035, 0.045, 0.040), 0.08, 0.0)
		m.metallic_specular = 0.8
		m.clearcoat_enabled = true
		paints["glass"] = m
	return paints["glass"]

func pool() -> StandardMaterial3D:
	if not paints.has("pool"):
		var a: Vector3 = looks["shallow"]
		var m := metal(Color(a.x, a.y, a.z) if world["kind"] == "haze" else Color(0.05, 0.34, 0.38), 0.04, 0.0)
		m.metallic_specular = 0.6
		paints["pool"] = m
	return paints["pool"]

func steam_colour() -> Color:
	return {"ember":Color(0.62, 0.52, 0.34), "salt":Color(0.92, 0.84, 0.66), "rust":Color(0.86, 0.76, 0.68), "haze":Color(0.78, 0.62, 0.42)}.get(world["kind"], Color(0.88, 0.92, 0.96))

func steam(under: Node3D, at: Vector3, tall: float, wide: float, colour: Color, speed: float) -> void:
	var paint := Shaders.material(New.STEAM)
	paint.set_shader_parameter("noise", noise)
	paint.set_shader_parameter("tall", tall)
	paint.set_shader_parameter("wide", wide)
	paint.set_shader_parameter("speed", speed)
	paint.set_meta("colour", colour)
	steams.append(paint)
	var one := QuadMesh.new()
	one.size = Vector2.ONE
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var node := _swarm(one, paint, 90 if preset != "low" else 36, func(_i): return Color(rng.randf(), rng.randf(), rng.randf(), 0))
	remove_child(node)
	under.add_child(node)
	node.multimesh.custom_aabb = AABB(Vector3(-tall, -2, -tall), Vector3(2.0*tall, tall*1.4, 2.0*tall))
	node.position = at

func _stones(part: int) -> void:
	var half := 470.0          # all the ground a rover may drive on (new_roam_m), and a little more
	# Stones are kept in squares of 7 m. The one that begins at 0 belongs to the first half, so none is drawn twice.
	var from := Vector2(-half if part % 2 == 0 else 7.0, -half if part < 2 else 7.0)
	var box := Rect2(from, Vector2(0.0 if part % 2 == 0 else half, 0.0 if part < 2 else half) - from)
	var all: PackedFloat32Array = sim.get_new_stones(box)
	var places := PackedVector2Array()
	for i in range(0, all.size(), 4):
		places.append(Vector2(all[i], all[i + 1]))
	var high: PackedFloat32Array = sim.get_new_ground(places)
	# In squares, so that what is far off or behind costs nothing.
	var sorts := {}
	for i in range(places.size()):
		var key := Vector3i(int(floorf(places[i].x/100.0)), int(floorf(places[i].y/100.0)), i % 4)
		if not sorts.has(key):
			sorts[key] = []
		sorts[key].append(i)
	for key in sorts:
		var some: Array = sorts[key]
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.mesh = Surfaces.rock((key.z + part*3) % Surfaces.KINDS, 2)
		many.instance_count = some.size()
		for n in range(some.size()):
			var i: int = some[n]
			var size := all[i*4 + 2]
			var turn := all[i*4 + 3]
			var b := Basis(Vector3.UP, turn)*Basis(Vector3.RIGHT, 0.5*sin(turn*7.0))
			many.set_instance_transform(n, Transform3D(b.scaled(Vector3(size, size*0.78, size)), Vector3(places[i].x, high[i] - size*0.06, places[i].y)))
			many.set_instance_custom_data(n, Color(fposmod(turn*3.7 + size*5.1, 1.0), size, 0, 0))
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.material_override = stone("rock")
		node.visibility_range_end = 330.0
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(node)

func _pebbles() -> void:
	pebbles = _tell(Shaders.material(New.PEBBLES))
	var span: float = {"low":22.0, "medium":30.0, "high":40.0}[preset]
	pebbles.set_shader_parameter("span", span)
	pebbles.set_shader_parameter("share", 0.20 if form == "dunes" else 0.35 if world["kind"] == "salt" else 0.72)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	_swarm(Surfaces.pebble(2), pebbles, {"low":1600, "medium":4200, "high":9000}[preset], func(_i): return Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))

func _weather() -> void:
	super()
	dust = falling[1]

func _stand() -> void:
	lander.position.y = sim.get_new_ground(PackedVector2Array([Vector2.ZERO]))[0] - 0.03

func _house() -> void:
	house = Colony.new()
	house.begin(sim.get_new_worlds()["colony"], func(at: Vector3): return sim.get_new_ground(PackedVector2Array([Vector2(at.x, at.z)]))[0], preset)
	add_child(house)

func _kin() -> void:
	house = Kin.new()
	house.begin_kin(sim.get_new_worlds()["kin"], looks, func(at: Vector3): return sim.get_new_ground(PackedVector2Array([Vector2(at.x, at.z)]))[0], preset)
	add_child(house)

func _sight(k: int) -> void:
	var all: PackedFloat32Array = sim.get_new_sights()
	var one: Node3D = Sights.build(Sights.KINDS[int(all[k*7])], int(ground["seed"]) + k, self)
	add_child(one)
	one.transform = Transform3D(Basis(Vector3.UP, all[k*7 + 4]).scaled(Vector3.ONE*all[k*7 + 5]), Vector3(all[k*7 + 1], all[k*7 + 2], all[k*7 + 3]))
	# Broad feet stand as deep as the lowest ground under them.
	var r := 2.5*all[k*7 + 5]
	var round_: PackedFloat32Array = sim.get_new_ground(PackedVector2Array([Vector2(one.position.x + r, one.position.z), Vector2(one.position.x - r, one.position.z), Vector2(one.position.x, one.position.z + r), Vector2(one.position.x, one.position.z - r)]))
	one.position.y = lerpf(all[k*7 + 2], minf(all[k*7 + 2], Array(round_).min()), 0.6)
	sights.append(one)

## Brings all of it to the moment. sky: get_new_sky(). eye: where the camera is.
func show_sky(sky: Dictionary, eye: Vector3) -> void:
	_thaw()
	_fill()
	var toward: Vector3 = sky["sun"]
	var up := toward.y
	environment_up = up
	var thick: float = looks["thick"]
	var aired := thick > 0.0
	var cloud: float = sky["cloud"]
	var wet: float = sky["wet"]
	var stir: float = sky["dust"]
	var veil: float = looks["veil"]
	var t := float(sky["t_s"])
	var clock := fposmod(t, 7200.0)
	var wind := Vector2(cos(float(sky["wind_to"])), sin(float(sky["wind_to"])))*float(sky["wind_mps"])*0.3
	var day := smoothstep(-0.12, 0.25, up) if aired else smoothstep(-0.02, 0.03, up)
	var night := 1.0 - smoothstep(-0.16, 0.03, up)
	var low := Color(looks["low"].x, looks["low"].y, looks["low"].z)
	var through := (1.0 - 0.80*smoothstep(0.45, 1.0, cloud))*(1.0 - 0.75*stir)*(1.0 - 0.72*veil)
	sun.visible = up > -0.02
	if absf(up) < 0.999:
		sun.look_at_from_position(toward*100.0, Vector3.ZERO, Vector3.UP)
	# Far from the sun the eye opens, and it opens by less than the light falls off.
	var strong := clampf(pow(float(world["light"]), 0.10), 0.72, 1.22)
	var tint := sunlight(up)
	if world["kind"] == "rust":
		tint = Color(0.80, 0.86, 1.0).lerp(Color(1.0, 0.90, 0.78), smoothstep(0.0, 0.25, up)).lerp(tint, float(world.get("thaw", 0.0)))
	var ink := Looks.sun_ink(world)
	sun.light_color = (tint if aired else Color(1.0, 0.97, 0.93))*Color(ink.x, ink.y, ink.z)
	low = low*Color(1, 1, 1).lerp(Color(ink.x, ink.y, ink.z), 0.55)
	sun.light_energy = (4.2*smoothstep(-0.01, 0.20, up) if aired else 4.6*smoothstep(-0.012, 0.012, up))*through*strong
	sun.light_angular_distance = clampf(rad_to_deg(Looks.sun_r(world))*2.0, 0.2, 2.0) + 3.0*veil
	sun.light_volumetric_fog_energy = 1.2
	var giant := float(world.get("parent_deg", 0.0))/22.0 if int(world["parent"]) > 0 else 0.0
	moonlight.light_energy = night*(0.10 + 0.25*giant)*(1.0 - 0.6*cloud)
	if giant > 0.0:
		moonlight.look_at_from_position(Looks.great_way(world)*100.0, Vector3.ZERO, Vector3.UP)
	environment.tonemap_exposure = (lerpf(1.02, 3.0, smoothstep(0.12, -0.20, up)) if aired else lerpf(0.92, 3.2, smoothstep(0.03, -0.10, up)))*lerpf(1.0, 1.25, maxf(wet, stir))
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY if aired else Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_energy = lerpf(1.25, 0.80, smoothstep(0.12, 0.50, up))
	if not aired:
		# What lights a shadow here is the bright ground itself, and at night the stars.
		var back: Vector3 = (looks["dust_a"] as Vector3)*0.35
		environment.ambient_light_color = Color(0.5 + back.x*0.5, 0.5 + back.y*0.5, 0.5 + back.z*0.5)
		environment.ambient_light_energy = lerpf(0.05, 0.22, day)
	var haze := (low*0.012).lerp(low*lerpf(1.0, 0.72, stir), day)
	haze = haze.lerp(Color(low.r*0.55 + 0.1, low.g*0.42, low.b*0.36), 0.5*smoothstep(-0.12, 0.03, up)*(1.0 - smoothstep(0.08, 0.32, up)))
	haze.a = 1.0
	environment.fog_light_color = haze
	environment.fog_light_energy = 1.0
	environment.fog_sun_scatter = 0.10*day
	environment.fog_density = lerpf(0.00006, 0.00022, thick) + 0.0016*wet + 0.0075*stir + 0.0006*veil
	environment.fog_sky_affect = 0.0
	environment.fog_aerial_perspective = 0.75
	environment.adjustment_saturation = 1.16
	environment.volumetric_fog_density = (lerpf(0.0008, 0.0035, thick) + 0.010*maxf(wet, stir))
	environment.volumetric_fog_albedo = Color(haze.r, haze.g, haze.b).lerp(Color(0.9, 0.9, 0.9), 0.4)
	var told_sky := {"sun":toward, "sun_r":Looks.sun_r(world), "sun_ink":ink, "thick":thick, "zenith":looks["zenith"], "low":looks["low"], "dusk_c":looks["dusk_c"], "veil":veil, "dust":stir, "cloud":cloud, "cloud_c":looks["cloud_c"], "wet":wet, "clock":clock, "wind":wind,
			"pole":Vector3(0, sin(sky["site_lat"]), -cos(sky["site_lat"])), "turned":TAU*fposmod(float(sky["turn"]) + float(sky["year"]), 1.0),
			"great_at":Looks.great_way(world), "great_r":Looks.great_r(world), "ringed":int(world["parent"]) == 2, "great_a":looks["great_a"], "great_b":looks["great_b"], "moon_at":Looks.moons(world, t)}
	for one in told_sky:
		sky_paint.set_shader_parameter(one, told_sky[one])
	var frost := 0.0
	if world["kind"] in ["sleeper", "rust"]:
		frost = smoothstep(4.0, -28.0, float(world["sites"][int(sky["site"])]["mean_c"]))*(0.9 if world["kind"] == "sleeper" else 0.35)
	for m in mine:
		m.set_shader_parameter("frost", frost)
		m.set_shader_parameter("wet", wet)
		m.set_shader_parameter("clock", clock)
	if pebbles != null:
		pebbles.set_shader_parameter("eye", eye)
	if growth != null:
		growth.show_sky(sky, eye, wind, night)
	if water != null:
		for one in [["ice", smoothstep(0.45, 0.10, float(world.get("thaw", 0.0))) if ground.get("lake", false) else 0.0], ["wet", wet], ["night", night], ["clock", clock], ["wind", wind*(0.35 if world["kind"] == "haze" else 1.0)], ["eye", eye], ["glow", 0.0]]:
			water.set_shader_parameter(one[0], one[1])
	for m in steams:
		var c: Color = m.get_meta("colour")
		m.set_shader_parameter("clock", fposmod(t, 3600.0))
		m.set_shader_parameter("wind", wind)
		var lit := lerpf(0.05, 0.95, day)*(tint if aired else Color.WHITE)
		m.set_shader_parameter("colour", Vector3(c.r*lit.r, c.g*lit.g, c.b*lit.b))
	for i in range(falling.size()):
		var much := smoothstep(0.02, 0.8, wet) if i == 0 else maxf(0.05*thick, stir)
		falling[i].set_shader_parameter("amount", much)
		falling[i].set_shader_parameter("eye", eye)
		falling[i].set_shader_parameter("wind", wind*(1.0 if i == 0 else 3.0))
		falling[i].set_shader_parameter("clock", clock)
		falling[i].set_shader_parameter("light", Vector3(haze.r, haze.g, haze.b)*1.15)
		drops[i].visible = much > 0.01
	if lander != null:
		lander.get_node("Beacon").light_energy = 1.4*smoothstep(0.10, -0.06, up)

## Under water, or only beside it. info: get_new_worlds.
func below(info: Dictionary, under: bool, eye: Vector3, t: float) -> void:
	tune(info.merged({"night_eye":false}), false, under, under, eye)
	if brine != null:
		brine.show_sea(eye, under, environment_up, t)
	if under:
		for one in drops:
			one.visible = false
