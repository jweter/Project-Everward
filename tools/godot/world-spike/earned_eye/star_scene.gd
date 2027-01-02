extends Node3D
## The ship on its sail between two suns, and beside the new one (docs/OTHER_STARS_MK1.md).
## It flies toward -Z. The sail is drawn far smaller than a real one would have to be.
const Shaders := preload("res://earned_eye/living_shaders.gd")
const New := preload("res://earned_eye/new_world_shaders.gd")
const Star := preload("res://earned_eye/star_shaders.gd")
const PrimeHull := preload("res://earned_eye/prime_hull.gd")
const AftHull := preload("res://earned_eye/aft_hull.gd")
const INNER := 4.0
const REACH := 60.0
const FAR := 9000.0
const AHEAD := Vector3(-0.17, 0.03, -1.0)   # beside the sail, so that the new sun can be seen to grow

var environment := Environment.new()
var craft: Node3D
var sail: ShaderMaterial
var light: DirectionalLight3D
var suns: Array = []            # two quads: the one behind, and the one ahead
var stone: MeshInstance3D
var space: ShaderMaterial

func mount(quality: String) -> void:
	name = "StarScene"
	space = Shaders.material(New.SPACE)
	space.set_shader_parameter("sun_r", 0.00001)
	space.set_shader_parameter("sun", Vector3(0, -1, 0))
	var f := FastNoiseLite.new()
	f.seed = 5
	f.frequency = 0.02
	f.fractal_octaves = 5
	space.set_shader_parameter("noise", ImageTexture.create_from_image(f.get_seamless_image(256, 256)))
	var sky := Sky.new()
	sky.sky_material = space
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.55, 0.65, 0.85)
	environment.ambient_light_energy = 0.10
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.tonemap_exposure = 1.2
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.10
	environment.adjustment_saturation = 1.15
	environment.glow_enabled = quality != "low"
	environment.glow_intensity = 0.6
	environment.glow_bloom = 0.04
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	light = DirectionalLight3D.new()
	light.shadow_enabled = quality != "low"
	light.directional_shadow_max_distance = 260.0
	add_child(light)
	for i in range(2):
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE
		var node := MeshInstance3D.new()
		node.mesh = quad
		node.material_override = Shaders.material(Star.SUN)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.extra_cull_margin = 16000.0
		add_child(node)
		suns.append(node)
	craft = Node3D.new()
	add_child(craft)
	var fore := PrimeHull.new()
	craft.add_child(fore)
	fore.position.z = 2.0
	var aft := AftHull.new()
	aft.fresh = true
	craft.add_child(aft)
	aft.position.z = 2.0 + PrimeHull.STERN + AftHull.HALF
	_sail()
	stone = MeshInstance3D.new()
	stone.mesh = _stone(64 if quality != "low" else 36)
	stone.material_override = Shaders.material(Star.STONE)
	add_child(stone)

func _sail() -> void:
	sail = Shaders.material(Star.SAIL)
	sail.set_shader_parameter("inner", INNER)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 22
	var wide := 14
	for petal in range(6):
		var mid := TAU*petal/6.0
		for i in range(rows):
			for j in range(wide):
				var corners := []
				for c in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					var along := INNER + (REACH - INNER)*float(i + c.x)/rows
					var round_out := 1.0 - 0.35*pow(float(i + c.x)/rows, 5.0)
					var off := along*tan(deg_to_rad(28.6))*round_out*(2.0*float(j + c.y)/wide - 1.0)
					corners.append(Vector2(cos(mid), sin(mid))*along + Vector2(-sin(mid), cos(mid))*off)
				for p in corners:
					st.set_color(Color(float(petal)/6.0, 0, 0))
					st.set_normal(Vector3.BACK)
					st.add_vertex(Vector3(p.x, p.y, 0.0))
	var film := MeshInstance3D.new()
	film.mesh = st.commit()
	film.material_override = sail
	film.position.z = -26.0
	film.extra_cull_margin = 80.0
	film.custom_aabb = AABB(Vector3(-62, -62, -62), Vector3(124, 124, 124))
	craft.add_child(film)
	# The lines it pulls on, from the hub and from half way out.
	var rope := StandardMaterial3D.new()
	rope.albedo_color = Color(0.35, 0.33, 0.30)
	rope.metallic = 0.6
	rope.roughness = 0.4
	for k in range(6):
		var a := TAU*k/6.0
		var from := Vector3(cos(a)*INNER, sin(a)*INNER, -26.0)
		var to := Vector3(cos(a)*0.7, sin(a)*0.7, 1.2)
		_rod(from, to, 0.035, rope)
		_rod(from, Vector3(cos(a + TAU/6.0)*INNER, sin(a + TAU/6.0)*INNER, -26.0), 0.12, rope)

func _rod(a: Vector3, b: Vector3, r: float, m: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = a.distance_to(b)
	mesh.radial_segments = 6
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = m
	craft.add_child(node)
	var y := (b - a).normalized()
	var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.UP).normalized()
	node.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b)*0.5)

func _stone(sides: int) -> ArrayMesh:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = sides*2
	ball.rings = sides
	var arrays := ball.get_mesh_arrays()
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var f := FastNoiseLite.new()
	f.seed = 11
	f.frequency = 0.9
	f.fractal_octaves = 5
	for i in range(at.size()):
		var n := at[i].normalized()
		at[i] = n*Vector3(30, 21, 25)*(1.0 + 0.34*f.get_noise_3dv(n) - 0.20*maxf(0.0, f.get_noise_3dv(n*2.3 + Vector3.ONE*7.0)))
	arrays[Mesh.ARRAY_VERTEX] = at
	var raw := ArrayMesh.new()
	raw.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var st := SurfaceTool.new()
	st.create_from(raw, 0)
	st.generate_normals()
	return st.commit()

func _sun(i: int, way: Vector3, half: float, heat_k: float, t: float, bright: float, eye: Camera3D) -> void:
	var node: MeshInstance3D = suns[i]
	node.visible = bright > 0.001
	# Never smaller than a point can be seen; a face shows only once it is a good deal more than that.
	var drawn := maxf(half, 0.0045)
	node.position = eye.position + way*FAR
	node.basis = eye.basis.scaled_local(Vector3.ONE*FAR*tan(drawn)*8.0)
	var m: ShaderMaterial = node.material_override
	m.set_shader_parameter("ink", Star.ink(heat_k))
	m.set_shader_parameter("clock", fposmod(t, 5000.0))
	m.set_shader_parameter("near", smoothstep(0.006, 0.018, half))
	m.set_shader_parameter("cool", clampf((4800.0 - heat_k)/1500.0, 0.0, 1.0))
	m.set_shader_parameter("bright", bright)

## Half its width as drawn, in radians, beside the ship.
static func half_of(wide: float) -> float:
	return clampf(0.055*wide, 0.022, 0.15)

## share: how much of the way is behind it, or below 0 beside a star. from, to: {heat_k, wide}.
func present(share: float, from: Dictionary, to: Dictionary, eye: Camera3D, gaze: Vector2, t: float) -> void:
	var asleep := share >= 0.0
	stone.visible = not asleep
	eye.near = 0.5
	eye.far = 20000.0
	eye.fov = 46.0
	if not asleep:
		craft.basis = Basis.from_euler(Vector3(0.10, -0.62, 0.0))
		craft.position = Vector3.ZERO
		stone.position = Vector3(-78, -46, -40)
		stone.basis = Basis.from_euler(Vector3(0.3, t*0.004, 0.2))
		var round_ := Basis.from_euler(Vector3(-0.06 + gaze.y*0.7, 0.30 + gaze.x, 0.0))
		eye.position = round_*Vector3(0, 0, 118)
		eye.basis = round_*Basis.from_euler(Vector3(0.0, 0.06, 0.0))
		var way := Vector3(-0.30, 0.20, -1.0).normalized()
		_sun(1, way, half_of(float(to["wide"])), float(to["heat_k"]), t, 1.0, eye)
		suns[0].visible = false
		_light(way, float(to["heat_k"]), 3.2)
		_film(0.55, way, float(to["heat_k"]), 1.0, t)
		return
	# Leaving, the old sun pushes from behind. Half way round it turns over, so that the new one can stop it.
	var turned := PI*smoothstep(0.40, 0.60, share)
	craft.basis = Basis.from_euler(Vector3(0.0, turned, 0.0))
	craft.position = Vector3.ZERO
	var gone := clampf(share/0.22, 0.0, 1.0)
	var come := clampf((share - 0.74)/0.26, 0.0, 1.0)
	var old := half_of(float(from["wide"]))*pow(0.02, gone)
	var new := half_of(float(to["wide"]))*pow(0.02, 1.0 - come)
	# The eye goes slowly round the ship: it looks back at the old sun first, and ahead to the new one at the end.
	var side := lerpf(2.85, -0.30, smoothstep(0.12, 0.80, share)) + gaze.x
	var round_ := Basis.from_euler(Vector3(-0.14 - 0.10*sin(share*9.0) + gaze.y*0.7, side, 0.0))
	eye.position = round_*Vector3(0, 0, lerpf(lerpf(150.0, 105.0, smoothstep(0.0, 0.15, share)), 175.0, smoothstep(0.60, 0.85, share)))
	eye.basis = round_
	_sun(0, Vector3(0.10, 0.06, 1.0).normalized(), old, float(from["heat_k"]), t, lerpf(1.0, 0.30, gone), eye)
	_sun(1, AHEAD.normalized(), new, float(to["heat_k"]), t, lerpf(0.30, 1.0, come), eye)
	var fade := maxf(pow(1.0 - gone, 2.0), pow(come, 2.0))
	var way := Vector3(0.10, 0.06, 1.0).normalized() if share < 0.5 else AHEAD.normalized()
	var heat := float(from["heat_k"]) if share < 0.5 else float(to["heat_k"])
	_light(way, heat, lerpf(0.10, 3.2, fade))
	_film(maxf(0.30, maxf(smoothstep(0.01, 0.10, share)*(1.0 - smoothstep(0.30, 0.38, share)), smoothstep(0.70, 0.80, share))) if share > 0.01 else 0.0, way, heat, fade, t)

func _light(way: Vector3, heat_k: float, energy: float) -> void:
	var c := Star.ink(heat_k)
	light.look_at_from_position(way*100.0, Vector3.ZERO, Vector3.UP)
	light.light_color = Color(c.x, c.y, c.z)
	light.light_energy = energy

func _film(open: float, way: Vector3, heat_k: float, lit: float, t: float) -> void:
	sail.set_shader_parameter("open", open)
	sail.set_shader_parameter("sun_way", way)
	sail.set_shader_parameter("ink", Star.ink(heat_k))
	sail.set_shader_parameter("lit", lit)
	sail.set_shader_parameter("clock", fposmod(t, 1000.0))
