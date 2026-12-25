extends Node3D
## What the wreck's metal becomes for a launch (docs/DEPARTURE_MK1.md): a sled
## behind the furnace tender and a tank beside the hearth. Drawn only; the native
## core moves the tender and holds the gas.
const CrashSite := preload("res://earned_eye/crash_site.gd")
const CrashGround := preload("res://earned_eye/crash_ground.gd")
const Surfaces := preload("res://earned_eye/surfaces.gd")
const RockMaterial := preload("res://earned_eye/rock_material.gd")
const HullDetail := preload("res://earned_eye/hull_detail.gd")
const HullDust := preload("res://earned_eye/hull_dust.gd")
const GROUND := -3.75
const TANK_R := 0.78
const TANK_Y := 1.12          # middle of the tank over the ground
const TANK_AWAY := 3.1
const HITCH := 0.20           # behind the tender's middle
const BAR := 0.40             # hitch to the sled's middle
const TRAY_KG := 3.0
## Cold gas frosts the metal as far up as it reaches.
const FROST := """shader_type spatial;
uniform float level = 0.0;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	vec2 wrap = vec2(atan(at.x, at.z)/6.2832*3.0, at.y*0.9);
	float n = texture(grain, wrap).r;
	float fine = texture(grain, wrap*6.0).r;
	float cold = level <= 0.001 ? 0.0 : smoothstep(0.045, -0.045, at.y - level + (n - 0.5)*0.16);
	float white = cold*smoothstep(0.12, 0.62, fine*0.6 + n*0.5);
	vec3 metal = mix(vec3(0.20, 0.195, 0.185), vec3(0.30, 0.29, 0.275), fine)*(0.72 + 0.45*n);
	ALBEDO = mix(metal, vec3(0.39, 0.42, 0.45), white*0.92);
	METALLIC = 0.85*(1.0 - white);
	ROUGHNESS = mix(0.40 + 0.22*n, 0.85, white);
}
"""

var sled: Node3D
var stones: Node3D
var tank: Node3D
var shell: ShaderMaterial
var stone: ShaderMaterial
var hearth := Vector3.INF
var fill := 0.0
var placed := false

func _ready() -> void:
	name = "LaunchGear"
	var steel := HullDetail._metal(Color(0.42, 0.41, 0.40), 0.9, 0.42)
	var dark := HullDetail._metal(Color(0.15, 0.155, 0.16), 0.7, 0.55)
	_sled(steel, dark)
	_tank(steel, dark)

func _boxes(parent: Node3D, parts: Array, mat: Material, bevel: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for b in parts:
		HullDetail._box(st, b[0], b[1], b[2] if b.size() > 2 else Basis.IDENTITY, bevel)
	st.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = mat
	node.material_overlay = HullDust.coat(Transform3D.IDENTITY, 1.0)
	parent.add_child(node)

func _rod(parent: Node3D, a: Vector3, b: Vector3, r: float, mat: Material, sides := 12) -> void:
	var shape := CylinderMesh.new()
	shape.bottom_radius = r
	shape.top_radius = r
	shape.height = a.distance_to(b)
	shape.radial_segments = sides
	shape.rings = 1
	var node := MeshInstance3D.new()
	node.mesh = shape
	node.material_override = mat
	var up := (b - a).normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	node.transform = Transform3D(Basis(side, up, side.cross(up)), (a + b)*0.5)
	parent.add_child(node)

func _ring(parent: Node3D, y: float, r: float, thick: float, mat: Material) -> void:
	var node := MeshInstance3D.new()
	var loop := TorusMesh.new()
	loop.inner_radius = r - thick
	loop.outer_radius = r + thick
	loop.rings = 64
	loop.ring_segments = 10
	node.mesh = loop
	node.material_override = mat
	node.position.y = y
	parent.add_child(node)

## A shallow cast pan on two runners, open at the front like a stone boat.
func _sled(steel: Material, dark: Material) -> void:
	sled = Node3D.new()
	sled.name = "Sled"
	add_child(sled)
	var pan: Array = [
		[Vector3(0, 0.060, 0), Vector3(0.330, 0.010, 0.400)],
		[Vector3(-0.170, 0.098, 0), Vector3(0.010, 0.080, 0.400), Basis(Vector3.BACK, 0.22)],
		[Vector3(0.170, 0.098, 0), Vector3(0.010, 0.080, 0.400), Basis(Vector3.BACK, -0.22)],
		[Vector3(0, 0.094, 0.203), Vector3(0.340, 0.074, 0.010), Basis(Vector3.RIGHT, 0.22)],
		[Vector3(0, 0.082, -0.207), Vector3(0.335, 0.056, 0.010), Basis(Vector3.RIGHT, -0.55)]]
	_boxes(sled, pan, steel, 0.004)
	var under: Array = []
	for x in [-0.125, 0.125]:
		under.append([Vector3(x, 0.014, 0.01), Vector3(0.030, 0.016, 0.400)])
		under.append([Vector3(x, 0.034, -0.217), Vector3(0.030, 0.014, 0.080), Basis(Vector3.RIGHT, 0.62)])
		for z in [-0.13, 0.0, 0.13]:
			under.append([Vector3(x, 0.037, z), Vector3(0.020, 0.040, 0.026)])
	for z in [-0.10, 0.02, 0.14]:
		under.append([Vector3(-0.183, 0.100, z), Vector3(0.010, 0.072, 0.014), Basis(Vector3.BACK, 0.22)])
		under.append([Vector3(0.183, 0.100, z), Vector3(0.010, 0.072, 0.014), Basis(Vector3.BACK, -0.22)])
	_boxes(sled, under, dark, 0.003)
	_rod(sled, Vector3(-0.10, 0.060, -0.215), Vector3(0, 0.080, -BAR), 0.008, dark)
	_rod(sled, Vector3(0.10, 0.060, -0.215), Vector3(0, 0.080, -BAR), 0.008, dark)
	stones = Node3D.new()
	sled.add_child(stones)
	stone = RockMaterial.make(Color(0.36, 0.31, 0.265), 0.45)
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x51ED
	for i in range(30):
		var node := MeshInstance3D.new()
		node.mesh = Surfaces.rock(i % Surfaces.KINDS, 2)
		node.material_override = stone
		var s := rng.randf_range(0.032, 0.050)
		node.basis = Basis(Vector3(rng.randf(), 1, rng.randf()).normalized(), rng.randf()*TAU).scaled(Vector3(s, s*0.85, s*1.1))
		@warning_ignore("integer_division")
		var layer := i/15
		@warning_ignore("integer_division")
		var row := (i/3) % 5
		node.position = Vector3((i % 3 - 1)*0.088*(1.0 - layer*0.2), 0.090 + layer*0.050, (row - 2)*0.074*(1.0 - layer*0.2)) + Vector3(rng.randf_range(-0.014, 0.014), rng.randf_range(-0.005, 0.009), rng.randf_range(-0.014, 0.014))
		stones.add_child(node)
	sled.hide()

## Two cast bowls welded at the belt, on a splayed stand.
func _tank(steel: Material, dark: Material) -> void:
	tank = Node3D.new()
	tank.name = "LaunchTank"
	add_child(tank)
	var ball := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = TANK_R
	sphere.height = TANK_R*2.0
	sphere.radial_segments = 72
	sphere.rings = 36
	ball.mesh = sphere
	shell = ShaderMaterial.new()
	shell.shader = Shader.new()
	shell.shader.code = FROST
	var noise := FastNoiseLite.new()
	noise.seed = 0x3C
	noise.frequency = 0.012
	noise.fractal_octaves = 5
	var tex := NoiseTexture2D.new()
	tex.seamless = true
	tex.noise = noise
	shell.set_shader_parameter("grain", tex)
	ball.material_override = shell
	ball.material_overlay = HullDust.coat(Transform3D.IDENTITY, 0.0)
	ball.position.y = TANK_Y
	tank.add_child(ball)
	_ring(tank, TANK_Y, TANK_R + 0.004, 0.020, steel)
	for y in [-0.42, 0.42]:
		_ring(tank, TANK_Y + y, sqrt(TANK_R*TANK_R - y*y) + 0.002, 0.007, steel)
	var bolts: Array = []
	for i in range(24):
		var a := TAU*i/24.0
		bolts.append([Vector3(cos(a), 0, sin(a))*(TANK_R + 0.018) + Vector3.UP*TANK_Y, Vector3(0.026, 0.062, 0.026), Basis(Vector3.UP, -a)])
	_boxes(tank, bolts, dark, 0.004)
	_ring(tank, 0.36, 0.40, 0.024, dark)
	for i in range(4):
		var a := TAU*i/4.0 + 0.4
		var way := Vector3(cos(a), 0, sin(a))
		_rod(tank, way*0.92 + Vector3.UP*0.02, way*0.70 + Vector3.UP*(TANK_Y - 0.22), 0.030, dark)
		_rod(tank, way*0.88 + Vector3.UP*0.13, way*0.40 + Vector3.UP*0.36, 0.018, dark)
		_boxes(tank, [[way*0.92 + Vector3.UP*0.012, Vector3(0.20, 0.024, 0.20), Basis(Vector3.UP, -a)]], steel, 0.005)
	# Neck, valve wheel and a fill line down to the ground.
	_rod(tank, Vector3(0, TANK_Y + TANK_R - 0.02, 0), Vector3(0, TANK_Y + TANK_R + 0.10, 0), 0.075, steel, 24)
	_rod(tank, Vector3(0, TANK_Y + TANK_R + 0.09, 0), Vector3(0, TANK_Y + TANK_R + 0.16, 0), 0.030, dark)
	_ring(tank, TANK_Y + TANK_R + 0.16, 0.085, 0.010, steel)
	var last := Vector3(0, TANK_Y - TANK_R + 0.02, 0)
	for p in [Vector3(0, 0.22, 0), Vector3(0, 0.10, -0.10), Vector3(0, 0.03, -0.35), Vector3(0.05, 0.02, -0.95)]:
		_rod(tank, last, p, 0.018, dark)
		last = p
	tank.hide()

## Beside the hearth, wherever the tender's roads leave the most room. The side the
## wreck works from stays open.
static func tank_place(hearth_at: Vector3, dish_at: Vector3) -> Vector3:
	var h := Vector2(hearth_at.x, hearth_at.z)
	var d := Vector2(dish_at.x, dish_at.z)
	var out := (d - h).normalized()
	var best := h + out.rotated(1.6)*TANK_AWAY
	var most := -INF
	for i in range(-22, 23):
		var p := h + out.rotated(i*0.1)*TANK_AWAY
		var room := minf(p.distance_to(d) - 1.13, 1.5)
		if not CrashGround.ROAM.grow(-1.0).has_point(p) or CrashGround.on_ramp_footprint(Vector3(p.x, 0, p.y), 1.4):
			continue
		for rock in CrashSite.floor_rocks():
			var c := CrashSite.point(rock["native"])
			var at := Vector2(c.x, c.z)
			room = minf(room, at.distance_to(p) - float(rock["radius"]))
			if at.distance_to(h) < 30.0:
				room = minf(room, Geometry2D.get_closest_point_to_segment(p, h, at).distance_to(p))
		if room > most:
			most = room
			best = p
	return Vector3(best.x, GROUND, best.y)

## info: get_furnace; bot: get_tender; cast: ids of cast parts; here: where the tender is drawn.
func sync(info: Dictionary, bot: Dictionary, cast: Array, here: Transform3D, tint: Color) -> void:
	var built := bool(info.get("built", false))
	tank.visible = built and "launch-tank" in cast
	if built:
		var h := Vector3(info["hearth"][1], GROUND, -info["hearth"][0])
		if h != hearth:
			hearth = h
			tank.position = tank_place(h, Vector3(info["dish"][1], info["dish"][2], -info["dish"][0]))
			var way := h - tank.position
			tank.basis = Basis.looking_at(Vector3(way.x, 0, way.z).normalized(), Vector3.UP)
	if tank.visible:
		var full := clampf(float(bot.get("jar_kg", 0.0))/maxf(float(bot.get("jar_max_kg", 1.0)), 0.001), 0.0, 1.0)
		if not is_equal_approx(full, fill):
			fill = full
			shell.set_shader_parameter("level", lerpf(-TANK_R, TANK_R, full) if full > 0.0 else -10.0)
	sled.visible = bool(bot.get("built", false)) and "tender-sled" in cast
	if not sled.visible:
		placed = false
		return
	var hitch := here*Vector3(0, 0, HITCH)
	var pull := hitch - sled.position
	pull.y = 0.0
	if not placed or pull.length() > 1.5 or pull.length() < 0.001:
		pull = -here.basis.z
		placed = true
	pull = pull.normalized()
	sled.transform = Transform3D(Basis.looking_at(pull, Vector3.UP), Vector3(hitch.x, GROUND, hitch.z) - pull*BAR)
	stone.set_shader_parameter("base_color", tint)
	var over := clampf((float(bot.get("cargo_kg", 0.0)) - TRAY_KG)/maxf(float(bot.get("cargo_max_kg", 9.0)) - TRAY_KG, 0.001), 0.0, 1.0)
	var count := int(ceilf(stones.get_child_count()*over - 0.001))
	for i in range(stones.get_child_count()):
		stones.get_child(i).visible = i < count
