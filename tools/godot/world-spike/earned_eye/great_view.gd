extends Node3D
## The place near the sun where a great ship is built (docs/GREAT_SHIPS_MK1.md): the stone that gives
## the metal, blocks of it on their way, and the builders round the section they are at.
const Hull := preload("res://earned_eye/great_hull.gd")
const SwarmView := preload("res://earned_eye/swarm_view.gd")
const PANEL_PX := 450.0
const SUN := Vector3(-0.62, 0.30, -0.72)     # from the ship to the sun
const STONE := Vector3(-15.0, -8.0, 3.0)
const BLOCKS := 46
const BOTS := 34

var camera: Camera3D
var hull: Hull
var stone: MeshInstance3D
var pit: OmniLight3D
var blocks: MultiMeshInstance3D
var bots: MultiMeshInstance3D
var flash: OmniLight3D
var ship: Dictionary = {}
var clock := 0.0
var yaw := 0.75
var pitch := 0.30
var near := 1.0
var chosen := 0
var at_work := -1                # the place the builders are at
var drift := Vector3.ZERO        # it goes along this on its first way
var dice := RandomNumberGenerator.new()

func _ready() -> void:
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	var e := sky.environment
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.008, 0.010, 0.018)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.42, 0.52, 0.76)
	e.ambient_light_energy = 0.34
	e.glow_enabled = true
	e.glow_intensity = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	add_child(sky)
	add_child(SwarmView.far_stars())
	# The sun behind it, and the light of your mirrors from this side.
	for way in [[-SUN, Color(1.0, 0.92, 0.80), 2.3, true], [Vector3(-0.55, -0.50, -0.75), Color(1.0, 0.92, 0.78), 2.3, false], [Vector3(0.3, 0.8, 0.2), Color(0.42, 0.58, 1.0), 0.35, false]]:
		var lamp := DirectionalLight3D.new()
		add_child(lamp)
		lamp.look_at_from_position(Vector3.ZERO, way[0], Vector3.UP)
		lamp.light_color = way[1]
		lamp.light_energy = way[2]
		lamp.shadow_enabled = way[3]
		lamp.directional_shadow_max_distance = 70.0
	camera = Camera3D.new()
	camera.fov = 40.0
	camera.far = 400.0
	add_child(camera)
	var far := SUN.normalized()*150.0
	var ball := SphereMesh.new()
	ball.radius = 4.2
	ball.height = 8.4
	_mesh(ball, SwarmView._paint(SwarmView.SURFACE)).position = far
	var halo := QuadMesh.new()
	halo.size = Vector2.ONE*62.0
	var shine := _mesh(halo, SwarmView._paint(SwarmView.GLOW))
	shine.position = far*0.97
	shine.extra_cull_margin = 60.0
	var rock := StandardMaterial3D.new()
	rock.albedo_color = Color(0.30, 0.27, 0.25)
	rock.metallic = 0.35
	rock.roughness = 0.72
	var grain := NoiseTexture2D.new()
	grain.noise = FastNoiseLite.new()
	grain.noise.frequency = 0.012
	grain.noise.fractal_octaves = 6
	grain.seamless = true
	grain.as_normal_map = true
	grain.bump_strength = 14.0
	rock.normal_enabled = true
	rock.normal_texture = grain
	rock.normal_scale = 1.6
	rock.uv1_triplanar = true
	rock.uv1_scale = Vector3.ONE*0.9
	stone = _mesh(SwarmView._lump(3), rock)
	stone.scale = Vector3.ONE*5.2
	stone.position = STONE
	pit = OmniLight3D.new()                      # where the light melts it
	pit.light_color = Color(1.0, 0.45, 0.12)
	pit.omni_range = 9.0
	pit.position = STONE + Vector3(5.6, 3.6, 1.2)
	add_child(pit)
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	blocks = _many(box, BLOCKS, Hull.dress("armor"))
	bots = _many(box, BOTS, Hull.dress("lamp"))
	flash = OmniLight3D.new()
	flash.light_color = Color(0.72, 0.86, 1.0)
	flash.omni_range = 4.0
	add_child(flash)
	hull = Hull.new()
	add_child(hull)

func _mesh(mesh: Mesh, dress: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = dress
	add_child(node)
	return node

func _many(mesh: Mesh, most: int, dress: Material) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.mesh = mesh
	node.multimesh.instance_count = most
	node.material_override = dress
	node.custom_aabb = AABB(Vector3.ONE*-30.0, Vector3.ONE*60.0)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

## now: a great ship as native lists it, or one that is only thought of.
func read(now: Dictionary) -> void:
	ship = now
	var orders: Array = now["orders"]
	at_work = int(orders[0]["at"]) if not orders.is_empty() and float(now["way_s"]) <= 0.0 and now.get("real", true) else -1

func follow(delta: float) -> void:
	clock += delta
	if ship.is_empty():
		return
	hull.follow(ship, 1)
	var there: bool = float(ship["way_s"]) <= 0.0
	hull.core.visible = there or not ship.get("real", true)
	var gone := float(ship.get("home_share", -1.0))
	hull.position = Vector3(0, 0, 1.0)*(0.0 if gone <= 0.0 or gone >= 1.0 else 60.0*gone*gone)
	stone.visible = gone < 1.0
	stone.rotation.y += delta*0.01
	blocks.visible = at_work >= 0
	bots.visible = at_work >= 0
	flash.visible = at_work >= 0
	pit.light_energy = (7.0 + 2.0*sin(clock*3.1) + sin(clock*7.7)) if at_work >= 0 else 0.0
	if at_work >= 0:
		_work()
	# The panel at the right covers a part of the picture: the ship stands in the middle of the rest.
	var window := Vector2(get_viewport().size) if is_inside_tree() else Vector2(1280, 720)
	var hidden := clampf(PANEL_PX/maxf(window.x, 1.0), 0.0, 0.6)
	var wide := tan(deg_to_rad(camera.fov*0.5))*window.x/maxf(window.y, 1.0)
	var off := maxf(27.0, 9.4/(wide*(1.0 - hidden)))*near
	camera.position = Vector3(sin(yaw)*cos(pitch), sin(pitch), cos(yaw)*cos(pitch))*off
	camera.look_at(Vector3.ZERO)
	camera.h_offset = off*wide*hidden
	camera.v_offset = 0.4*near

## Metal comes over from the stone in an arc; the builders go to and fro where the hull grows.
func _work() -> void:
	var slice := clampf(float(ship["work"]), 0.0, 0.999)*2.0 - 1.0
	var g := Hull.path(hull.form, at_work, slice)
	var from := pit.position
	var to := g.origin
	var over := (from + to)*0.5 + Vector3(0, 5.0, 4.0)
	for i in range(BLOCKS):
		var t := fposmod(clock*0.05 + i*0.61803, 1.0)
		var a := from.lerp(over, t).lerp(over.lerp(to, t), t)
		var wander := Vector3(sin(i*12.9), sin(i*7.3), sin(i*4.1))*(0.55*sin(PI*t) + 0.12)
		var turn := Basis(Vector3(sin(i*3.0), 1.0, cos(i*5.0)).normalized(), clock*0.4 + i)
		blocks.multimesh.set_instance_transform(i, Transform3D(turn.scaled(Vector3(0.20, 0.10, 0.30)*(0.6 + 0.6*fposmod(i*0.37, 1.0))*smoothstep(0.0, 0.08, t)*smoothstep(1.0, 0.94, t)), a + wander))
	for i in range(BOTS):
		var k := clock*(0.35 + 0.3*fposmod(i*0.71, 1.0)) + i*2.4
		var spot := Vector3(sin(k*1.3 + i)*1.15, sin(k*0.9 + 2.0*i)*0.95, sin(k*0.7 + 3.0*i)*0.9)
		spot = spot.normalized()*maxf(spot.length(), 0.8)
		bots.multimesh.set_instance_transform(i, Transform3D(g.basis.scaled(Vector3.ONE*(0.032 if i % 3 else 0.05)), g*spot))
	flash.position = g*Vector3(0.8*sin(clock*2.1), 0.9, 0.5*sin(clock*3.7))
	flash.light_energy = 9.0 if fposmod(clock*7.0, 1.0) < 0.35 + 0.3*sin(clock*1.7) else 0.6

## Where the middle of a section is on the picture, in pixels.
func seen(at: int) -> Vector2:
	return camera.unproject_position(hull.position + Hull.middle(maxi(hull.form, 0), at))

func depth(at: int) -> float:
	return camera.position.distance_to(Hull.middle(maxi(hull.form, 0), at))
