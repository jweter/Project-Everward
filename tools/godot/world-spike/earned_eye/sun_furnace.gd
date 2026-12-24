extends Node3D
## Sun furnace Mk I on the basin floor (docs/SUN_FURNACE_MK1.md): a ring of
## stones around a crucible, and a dish of the wreck's own foil that throws the
## sun on it. Everything shown follows native state: where it stands, how far it
## is built, what is in the hearth and how hot it is. Nothing here collides.
const Surfaces := preload("res://earned_eye/surfaces.gd")
const RockMaterial := preload("res://earned_eye/rock_material.gd")
const HullDetail := preload("res://earned_eye/hull_detail.gd")
const DISH_RADIUS := 1.13        # 4 square metres of foil
const PETALS := 12
const RINGS := 5
const BEAM := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float strength = 0.0;
uniform sampler2D dust : repeat_enable, filter_linear_mipmap;
void fragment() {
	// Dust in the light: thickest toward the hearth, where the same light is squeezed small.
	float side = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float grain = texture(dust, UV*vec2(3.0, 1.2) + vec2(TIME*0.012, TIME*0.02)).r;
	float squeeze = mix(0.22, 1.0, UV.y*UV.y)*(1.0 - 0.75*smoothstep(0.80, 1.0, UV.y));
	ALBEDO = vec3(1.0, 0.90, 0.72)*strength*side*side*squeeze*mix(0.55, 1.25, grain);
}
"""

var parts: Array[Node3D] = []     # in the order the arm puts them up
var dish: Node3D
var charge: Node3D
var crucible: Node3D
var pool: MeshInstance3D
var scrap: Array[Node3D] = []
var spent: Node3D
var beam: MeshInstance3D
var glow: OmniLight3D
var ember: StandardMaterial3D
var frost: Node3D
var vapour: GPUParticles3D
var aimed := Vector3.ZERO
var seen_sun := Vector3.ZERO
var heat := 0.0

func _ready() -> void:
	name = "SunFurnace"
	var stone := RockMaterial.make(Color(0.33, 0.30, 0.275), 0.45)
	var dark := RockMaterial.make(Color(0.17, 0.155, 0.145), 0.15)
	var strut := HullDetail._metal(Color(0.30, 0.305, 0.31), 0.85, 0.45)
	_hearth(stone, dark)
	_mast(stone, strut)
	_dish(strut)
	_light()
	hide()

func _rock(parent: Node3D, kind: int, at: Vector3, size: Vector3, turn: float, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = Surfaces.rock(kind % Surfaces.KINDS, 2)
	node.material_override = mat
	node.basis = Basis(Vector3(0.2*sin(turn), 1.0, 0.2*cos(turn)).normalized(), turn).scaled(size)
	node.position = at
	parent.add_child(node)
	return node

func _hearth(stone: Material, dark: Material) -> void:
	# Two uneven courses with a gap toward the wreck, where the arm goes in.
	for i in range(17):
		var low := i < 10
		var a := TAU*(float(i)/10.0 if low else (float(i - 10) + 0.5)/7.0) + 0.13*sin(i*2.7)
		var r := 0.30 if low else 0.275
		var block := _rock(self, i*3 + 1, Vector3(cos(a)*r, 0.045 if low else 0.155, sin(a)*r), Vector3(0.125, 0.085 if low else 0.075, 0.105)*(0.92 + 0.12*sin(i*5.1)), a*1.7 + i, stone)
		parts.append(block)
	charge = Node3D.new()
	charge.name = "Charge"
	add_child(charge)
	ember = StandardMaterial3D.new()
	ember.albedo_color = Color(0.13, 0.115, 0.105)
	ember.roughness = 0.95
	ember.emission_enabled = true
	ember.emission = Color(1.0, 0.36, 0.10)
	ember.emission_energy_multiplier = 0.0
	# Heat shows in the cracks and hollows first; the crust stays dark.
	var veins := FastNoiseLite.new()
	veins.seed = 0xE3
	veins.noise_type = FastNoiseLite.TYPE_CELLULAR
	veins.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	veins.frequency = 0.035
	veins.fractal_octaves = 2
	var hot := Gradient.new()
	hot.offsets = PackedFloat32Array([0.0, 0.07, 0.19, 0.40])
	hot.colors = PackedColorArray([Color(1.0, 0.66, 0.22), Color(0.95, 0.34, 0.05), Color(0.26, 0.055, 0.008), Color(0.02, 0.004, 0.001)])
	var glow_map: Image = veins.get_seamless_image(256, 256)
	glow_map.convert(Image.FORMAT_RGB8)
	for y in range(256):
		for x in range(256):
			glow_map.set_pixel(x, y, hot.sample(glow_map.get_pixel(x, y).r))
	glow_map.generate_mipmaps()
	ember.emission = Color.WHITE
	ember.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	ember.emission_texture = ImageTexture.create_from_image(glow_map)
	ember.uv1_triplanar = true
	ember.uv1_scale = Vector3.ONE*0.75
	for i in range(13):
		var a := i*2.4
		var r := 0.055*sqrt(float(i))
		_rock(charge, i*5 + 2, Vector3(cos(a)*r, 0.13 - r*0.18 + 0.012*sin(i*3.3), sin(a)*r), Vector3.ONE*(0.062 + 0.012*sin(i*1.9)), i*1.3, ember)
	_crucible(stone, dark)
	# Baked rock is tipped out beside the hearth and the heap grows.
	spent = Node3D.new()
	spent.name = "SpentRock"
	add_child(spent)
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x5EED
	for i in range(72):
		var a := rng.randf()*TAU
		var r := 0.34*sqrt(rng.randf())
		var s := rng.randf_range(0.035, 0.075)
		_rock(spent, i, Vector3(0.62 + cos(a)*r, maxf(0.13*(1.0 - r/0.36), 0.0) + s*0.25, 0.25 + sin(a)*r*0.8), Vector3(s, s*0.75, s), rng.randf()*TAU, dark)

func _mast(stone: Material, strut: Material) -> void:
	# Foot stones and a three-legged stand cut from hull strut.
	var stand := Node3D.new()
	stand.name = "Stand"
	add_child(stand)
	for i in range(3):
		var a := TAU*i/3.0 + 0.4
		var foot := Vector3(cos(a)*0.62, 0.0, sin(a)*0.62)
		var top := Vector3(cos(a)*0.05, 1.02, sin(a)*0.05)
		_tube(stand, foot, top, 0.022, strut)
		_tube(stand, foot.lerp(top, 0.35), Vector3(cos(a + TAU/3.0)*0.62, 0, sin(a + TAU/3.0)*0.62).lerp(Vector3(cos(a + TAU/3.0)*0.05, 1.02, sin(a + TAU/3.0)*0.05), 0.35), 0.010, strut)
		for k in range(3):
			_rock(stand, i*3 + k, foot + Vector3(cos(a + k*2.1)*0.10, 0.03, sin(a + k*2.1)*0.10), Vector3.ONE*(0.11 - 0.015*k), i + k*1.7, stone)
	parts.append(stand)

func _tube(parent: Node3D, a: Vector3, b: Vector3, r: float, mat: Material) -> void:
	var node := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = r
	shape.bottom_radius = r
	shape.height = a.distance_to(b)
	shape.radial_segments = 10
	shape.rings = 1
	node.mesh = shape
	node.material_override = mat
	var up := (b - a).normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	node.transform = Transform3D(Basis(side, up, side.cross(up)), (a + b)*0.5)
	parent.add_child(node)

# Depth of the dish at a radius: a parabola that focuses about two metres out.
static func bowl(r: float) -> float:
	return r*r/8.0

func _dish(strut: Material) -> void:
	dish = Node3D.new()
	dish.name = "Dish"
	add_child(dish)
	var foil := StandardMaterial3D.new()
	foil.albedo_color = Color(0.93, 0.80, 0.55)
	foil.metallic = 1.0
	foil.roughness = 0.16
	foil.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rng := RandomNumberGenerator.new()
	rng.seed = 0xD15C
	for p in range(PETALS):
		var petal := Node3D.new()
		dish.add_child(petal)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		# Each petal is hand-laid foil: a grid with a little crumple, open seams between.
		var from := TAU*p/PETALS + 0.018
		var to := TAU*(p + 1)/PETALS - 0.018
		var grid: Array = []
		for j in range(RINGS + 1):
			var row: Array = []
			var r := lerpf(0.13, DISH_RADIUS*(1.0 - 0.012*rng.randf()), float(j)/RINGS)
			for i in range(5):
				var a := lerpf(from, to, i/4.0)
				var wrinkle := 0.0 if i in [0, 4] or j in [0, RINGS] else rng.randf_range(-0.007, 0.007)
				row.append(Vector3(cos(a)*r, sin(a)*r, bowl(r) + wrinkle))
			grid.append(row)
		for j in range(RINGS):
			for i in range(4):
				for v in [grid[j][i], grid[j + 1][i + 1], grid[j + 1][i], grid[j][i], grid[j][i + 1], grid[j + 1][i + 1]]:
					st.add_vertex(v)
		st.generate_normals()
		var sheet := MeshInstance3D.new()
		sheet.name = "Foil%d" % p
		sheet.mesh = st.commit()
		sheet.material_override = foil
		petal.add_child(sheet)
		var a0 := TAU*p/PETALS
		for k in range(4):
			var r0 := lerpf(0.10, DISH_RADIUS + 0.02, k/4.0)
			var r1 := lerpf(0.10, DISH_RADIUS + 0.02, (k + 1)/4.0)
			_tube(petal, Vector3(cos(a0)*r0, sin(a0)*r0, bowl(r0) - 0.022), Vector3(cos(a0)*r1, sin(a0)*r1, bowl(r1) - 0.022), 0.011, strut)
		var a1 := TAU*(p + 1)/PETALS
		_tube(petal, Vector3(cos(a0)*DISH_RADIUS, sin(a0)*DISH_RADIUS, bowl(DISH_RADIUS) - 0.01), Vector3(cos(a1)*DISH_RADIUS, sin(a1)*DISH_RADIUS, bowl(DISH_RADIUS) - 0.01), 0.013, strut)
		parts.append(petal)
	var hub := MeshInstance3D.new()
	var plate := CylinderMesh.new()
	plate.top_radius = 0.14
	plate.bottom_radius = 0.10
	plate.height = 0.09
	hub.mesh = plate
	hub.material_override = strut
	hub.rotation_degrees = Vector3(90, 0, 0)
	hub.position = Vector3(0, 0, -0.03)
	dish.add_child(hub)

# A clay-lined pan for metal: torn plate stands in it until it runs.
func _crucible(stone: Material, dark: Material) -> void:
	crucible = Node3D.new()
	crucible.name = "Crucible"
	add_child(crucible)
	var pan := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.150
	ring.outer_radius = 0.200
	ring.rings = 40
	ring.ring_segments = 12
	pan.mesh = ring
	pan.position.y = 0.195
	pan.scale.y = 1.9
	pan.material_override = stone
	crucible.add_child(pan)
	pool = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.165
	disc.bottom_radius = 0.10
	disc.height = 0.04
	disc.radial_segments = 40
	pool.mesh = disc
	var run := StandardMaterial3D.new()
	run.albedo_color = Color(0.62, 0.58, 0.54)
	run.metallic = 0.7
	run.roughness = 0.22
	run.emission_enabled = true
	run.emission = Color(1.0, 0.30, 0.07)
	pool.material_override = run
	crucible.add_child(pool)
	var plate := HullDetail._metal(Color(0.42, 0.41, 0.40), 0.75, 0.5)
	for i in range(9):
		var a := i*2.4
		var piece := MeshInstance3D.new()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		HullDetail._box(st, Vector3.ZERO, Vector3(0.10 + 0.03*sin(i*2.1), 0.006, 0.07 + 0.02*cos(i*1.7)), Basis.IDENTITY, 0.002)
		HullDetail._box(st, Vector3(0.035, 0.012, 0), Vector3(0.006, 0.022, 0.066), Basis.IDENTITY, 0.002)
		st.generate_normals()
		piece.mesh = st.commit()
		piece.material_override = plate if i % 3 else dark
		var r := 0.030*sqrt(float(i))
		piece.transform = Transform3D(Basis.from_euler(Vector3(0.9*sin(i*3.1), a, 0.8*cos(i*2.3))), Vector3(cos(a)*r, 0.235 + 0.012*(i % 4), sin(a)*r))
		piece.set_meta("rest", piece.position.y)
		crucible.add_child(piece)
		scrap.push_front(piece)

func _light() -> void:
	beam = MeshInstance3D.new()
	beam.name = "Beam"
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shader := Shader.new()
	shader.code = BEAM
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var noise := FastNoiseLite.new()
	noise.seed = 0xBEA3
	noise.frequency = 0.02
	noise.fractal_octaves = 3
	mat.set_shader_parameter("dust", ImageTexture.create_from_image(noise.get_seamless_image(128, 128)))
	beam.material_override = mat
	add_child(beam)
	glow = OmniLight3D.new()
	glow.name = "HearthGlow"
	glow.light_color = Color(1.0, 0.80, 0.52)
	glow.omni_range = 3.2
	glow.omni_attenuation = 1.6
	glow.position = Vector3(0, 0.34, 0)
	add_child(glow)
	# Gas on its way to the cold trap: the little that gets past it.
	vapour = GPUParticles3D.new()
	vapour.name = "Vapour"
	vapour.amount = 26
	vapour.lifetime = 5.0
	vapour.preprocess = 5.0
	vapour.visibility_aabb = AABB(Vector3(-2, -0.5, -2), Vector3(4, 4, 4))
	var flow := ParticleProcessMaterial.new()
	flow.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	flow.emission_sphere_radius = 0.10
	flow.direction = Vector3(0.25, 1, 0.1)
	flow.spread = 11.0
	flow.initial_velocity_min = 0.22
	flow.initial_velocity_max = 0.42
	flow.gravity = Vector3(0.05, 0.015, 0.02)
	flow.scale_min = 0.5
	flow.scale_max = 1.0
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.25))
	grow.add_point(Vector2(1, 1.0))
	var grow_map := CurveTexture.new()
	grow_map.curve = grow
	flow.scale_curve = grow_map
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0)])
	var fade_map := GradientTexture1D.new()
	fade_map.gradient = fade
	flow.color_ramp = fade_map
	vapour.process_material = flow
	var puff := QuadMesh.new()
	puff.size = Vector2(0.55, 0.55)
	var soft := GradientTexture2D.new()
	var round_fade := Gradient.new()
	round_fade.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	soft.gradient = round_fade
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	var mist := StandardMaterial3D.new()
	mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mist.vertex_color_use_as_albedo = true
	mist.albedo_texture = soft
	mist.albedo_color = Color(0.86, 0.88, 0.92)
	mist.roughness = 1.0
	mist.proximity_fade_enabled = true
	mist.proximity_fade_distance = 0.25
	puff.material = mist
	vapour.draw_pass_1 = puff
	vapour.position = Vector3(0, 0.22, 0)
	add_child(vapour)

# The light between the rim of the dish and the hearth.
func _shape_beam(focus: Vector3) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(40):
		var a := TAU*i/40.0
		var b := TAU*(i + 1)/40.0
		for v in [[a, 0.0], [b, 0.0], [b, 1.0], [a, 0.0], [b, 1.0], [a, 1.0]]:
			var rim: Vector3 = dish.transform*Vector3(cos(v[0])*DISH_RADIUS*0.97, sin(v[0])*DISH_RADIUS*0.97, bowl(DISH_RADIUS))
			var spot := focus + Vector3(cos(v[0])*0.09, 0, sin(v[0])*0.09)
			st.set_uv(Vector2(v[0]/TAU, v[1]))
			st.add_vertex(rim.lerp(spot, v[1]))
	st.generate_normals()
	beam.mesh = st.commit()

## place: where native put it (or will); toward_sun: unit vector to the sun; sun: 0..1.
func sync(info: Dictionary, job: Dictionary, toward_sun: Vector3, sun: float) -> void:
	var building := String(job.get("kind", "")) == "furnace"
	visible = bool(info.get("built", false)) or building
	if not visible:
		return
	var h: PackedFloat64Array = info["hearth"]
	var d: PackedFloat64Array = info["dish"]
	position = Vector3(h[1], -3.75, -h[0])
	var hub := Vector3(d[1], d[2], -d[0]) - position
	var share := 1.0 if not building else clampf(1.0 - float(job["remaining_s"])/maxf(float(info["build_seconds"]), 0.001), 0.0, 1.0)
	for i in range(parts.size()):
		parts[i].visible = share >= float(i + 1)/(parts.size() + 1)
	if hub != aimed or toward_sun.distance_squared_to(seen_sun) > 0.0001:
		aimed = hub
		seen_sun = toward_sun
		get_node("Stand").position = Vector3(hub.x, 0.0, hub.z)
		var focus := Vector3(0, 0.17, 0)
		# A mirror faces halfway between the sun and what it lights.
		var face := (toward_sun.normalized() + (focus - hub).normalized()).normalized()
		dish.transform = Transform3D(Basis.looking_at(-face, Vector3.UP), hub)
		_shape_beam(focus)
	dish.visible = share > 0.6
	var load: Dictionary = info.get("load", {})
	var baking := not load.is_empty() and not bool(load.get("done", false))
	heat = sun if share >= 1.0 else 0.0
	charge.visible = not load.is_empty()
	var melt: Dictionary = info.get("melt", {})
	crucible.visible = not melt.is_empty()
	if crucible.visible:
		var run := float(melt["melted"])
		for i in range(scrap.size()):
			# Pieces slump into the pool one after another.
			var gone := clampf(run*1.25*scrap.size() - i, 0.0, 1.0)
			scrap[i].visible = gone < 1.0
			scrap[i].position.y = scrap[i].get_meta("rest") - 0.05*gone
		pool.visible = run > 0.02
		pool.position.y = lerpf(0.165, 0.200, run)
		(pool.material_override as StandardMaterial3D).emission_energy_multiplier = lerpf(0.12, 1.0, maxf(heat, 0.25 if bool(melt["done"]) else 0.0))*0.75
	spent.visible = share >= 1.0
	var heap := mini(int(ceil(float(info.get("rock_baked_kg", 0.0))*3.0)), spent.get_child_count())
	for i in range(spent.get_child_count()):
		spent.get_child(i).visible = i < heap
	beam.visible = heat > 0.02
	(beam.material_override as ShaderMaterial).set_shader_parameter("strength", heat*0.042)
	glow.light_energy = heat*(1.3 if not load.is_empty() else 0.45 if not melt.is_empty() else 0.7)
	ember.emission_energy_multiplier = heat*2.2
	vapour.emitting = baking and heat > 0.1
	vapour.visible = vapour.emitting
