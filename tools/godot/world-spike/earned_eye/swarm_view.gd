extends Node3D
## Your star and what flies round it (docs/STAR_SWARM_MK1.md), as a model to look into: the roads are
## drawn closer together than they are, and every glint stands for a great many mirrors.
const ROAD := 9.0                # of one astronomical unit
const STAR_R := 1.25
const GLINTS := 3600             # most, for each stone
const SPARKS := 300              # yards
const PANEL_PX := 450.0
const TILT := 0.52               # the eye over the plane of the roads
const SURFACE := """
shader_type spatial;
render_mode unshaded;
varying vec3 at;
float hash(vec3 p) { return fract(sin(dot(p, vec3(12.99, 78.23, 37.72)))*43758.55); }
float noise(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f*f*(3.0 - 2.0*f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}
void vertex() { at = VERTEX; }
void fragment() {
	vec3 p = at*5.0 + vec3(0.0, TIME*0.05, 0.0);
	float boil = noise(p) * 0.5 + noise(p*2.7 + TIME*0.08)*0.3 + noise(p*7.0 - TIME*0.12)*0.2;
	float edge = pow(clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 0.55);
	vec3 hot = mix(vec3(1.0, 0.42, 0.10), vec3(1.0, 0.93, 0.74), smoothstep(0.25, 0.75, boil)*edge);
	ALBEDO = hot*(0.55 + 0.85*edge);
}
"""
const GLOW := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float caught = 0.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = (UV - 0.5)*2.0;
	float r = length(p), a = atan(p.y, p.x);
	float rays = 0.82 + 0.10*sin(a*9.0 + TIME*0.10) + 0.08*sin(a*23.0 - TIME*0.07);
	float shine = smoothstep(1.0, 0.0, r);
	ALBEDO = mix(vec3(1.0, 0.56, 0.22), vec3(1.0, 0.84, 0.58), shine);
	ALPHA = (0.42*pow(shine, 3.2)*rays + 0.35*pow(shine, 9.0))*(1.0 - 0.25*caught);
}
"""
## INSTANCE_CUSTOM: how far along the road from the stone (-0.5 to 0.5 of a turn), across it, over it, its own number.
const GLINT := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float road = 5.0;
uniform float turn = 0.0;
uniform float spread = 0.1;      // part of the whole road that is taken
uniform float lift = 0.03;       // radians up and down
uniform float wide = 0.05;
uniform float tight = 0.0;       // 1: a cloud close round the stone
uniform vec3 ink = vec3(1.0, 0.80, 0.42);
uniform float size = 0.032;
varying float lit;
void vertex() {
	vec4 me = INSTANCE_CUSTOM;
	float a = turn + me.x*6.28318*spread;
	float r = road + me.y*wide;
	float up = me.z*lift;
	vec3 at = vec3(cos(a)*cos(up), sin(up), sin(a)*cos(up))*r;
	if (tight > 0.5) {
		float b = me.x*40.0 + TIME*(0.5 + me.w);
		at = vec3(cos(turn), 0.0, sin(turn))*road + vec3(cos(b), me.z*0.9, sin(b))*(0.16 + 0.16*abs(me.y))*(0.6 + spread);
	}
	float blink = pow(0.5 + 0.5*sin(TIME*(0.7 + me.w*1.9) + me.w*90.0), 9.0);
	lit = 0.30 + 1.1*blink;
	vec3 eye = (VIEW_MATRIX*MODEL_MATRIX*vec4(at, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX*vec4(eye + vec3(VERTEX.xy*size*(0.7 + 0.8*blink), 0.0), 1.0);
}
void fragment() {
	float r = length(UV - 0.5)*2.0;
	ALBEDO = ink;
	ALPHA = lit*pow(clamp(1.0 - r, 0.0, 1.0), 1.6);
}
"""
const STREAM := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float force = 0.5;
void fragment() {
	float side = pow(1.0 - abs(UV.x - 0.5)*2.0, 2.0);
	float run = 0.6 + 0.4*sin(UV.y*70.0 - TIME*7.0);
	ALBEDO = vec3(1.0, 0.80, 0.48);
	ALPHA = force*side*run*smoothstep(0.0, 0.08, UV.y)*smoothstep(1.0, 0.9, UV.y);
}
"""

var camera: Camera3D
var glow: ShaderMaterial
var stones: Array = []           # {id, au, road, rock, glints, sparks, line, turn}
var home: MeshInstance3D
var beams: Array = []
var lens: Node3D                 # at home, and the light it sends out to the stars
var lens_rings: Array = []
var ray: MeshInstance3D
var clock := 0.0
var yaw := 0.6
var near := 1.0                  # 1 as it is, less is closer
var chosen := -1

static func _paint(code: String) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = code
	var out := ShaderMaterial.new()
	out.shader = shader
	return out

func _mesh(mesh: Mesh, dress: Material, under: Node = self) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = dress
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	under.add_child(node)
	return node

func _ready() -> void:
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color(0.008, 0.010, 0.018)
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color(0.5, 0.6, 0.8)
	sky.environment.ambient_light_energy = 0.25
	add_child(sky)
	camera = Camera3D.new()
	camera.fov = 42.0
	camera.far = 200.0
	add_child(camera)
	var ball := SphereMesh.new()
	ball.radius = STAR_R
	ball.height = 2.0*STAR_R
	ball.radial_segments = 64
	ball.rings = 32
	_mesh(ball, _paint(SURFACE))
	var halo := QuadMesh.new()
	halo.size = Vector2.ONE*9.5
	glow = _paint(GLOW)
	_mesh(halo, glow).extra_cull_margin = 10.0
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.86, 0.66)
	lamp.light_energy = 5.0
	lamp.omni_range = 30.0
	lamp.omni_attenuation = 0.5
	add_child(lamp)
	add_child(far_stars())
	_road(ROAD, Color(0.56, 0.78, 0.84, 0.30))
	var dot := SphereMesh.new()
	dot.radius = 0.13
	dot.height = 0.26
	var blue := StandardMaterial3D.new()
	blue.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blue.albedo_color = Color("8fc7d6")
	home = _mesh(dot, blue)
	home.position = Vector3(cos(0.9), 0, sin(0.9))*ROAD
	_lens()

## Rings of film one in the other, square to the way out, and a thin ray that leaves through them.
func _lens() -> void:
	lens = Node3D.new()
	add_child(lens)
	var out := (home.position.normalized() + Vector3(0, 0.55, 0)).normalized()
	lens.position = home.position + out*0.75
	lens.basis = Basis(Quaternion(Vector3.UP, out))
	for i in range(4):
		var ring := TorusMesh.new()
		ring.outer_radius = 0.20 + 0.17*i
		ring.inner_radius = ring.outer_radius - 0.035
		ring.rings = 48
		ring.ring_segments = 6
		var ink := StandardMaterial3D.new()
		ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.albedo_color = Color(1.0, 0.86, 0.50)
		ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		lens_rings.append(_mesh(ring, ink, lens))
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	ray = _mesh(quad, _paint(STREAM))
	ray.extra_cull_margin = 20.0
	ray.set_meta("out", out)

static func far_stars() -> Node3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE*0.16
	many.mesh = quad
	many.instance_count = 700
	var dice := RandomNumberGenerator.new()
	dice.seed = 41
	for i in range(700):
		var way := Vector3(dice.randfn(), dice.randfn(), dice.randfn()).normalized()
		many.set_instance_transform(i, Transform3D(Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT).scaled(Vector3.ONE*dice.randf_range(0.4, 1.3)), way*90.0))
		many.set_instance_color(i, Color(0.9, 0.9, 1.0).lerp(Color(1.0, 0.75, 0.55), dice.randf())*dice.randf_range(0.15, 0.8))
	var dress := StandardMaterial3D.new()
	dress.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dress.vertex_color_use_as_albedo = true
	dress.cull_mode = BaseMaterial3D.CULL_DISABLED
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = dress
	return node

func _road(r: float, ink: Color) -> MeshInstance3D:
	var line := ImmediateMesh.new()
	line.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in range(181):
		line.surface_add_vertex(Vector3(cos(TAU*i/180.0), 0, sin(TAU*i/180.0))*r)
	line.surface_end()
	var dress := StandardMaterial3D.new()
	dress.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dress.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dress.albedo_color = ink
	return _mesh(line, dress)

static func _lump(number: int) -> ArrayMesh:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 20
	ball.rings = 12
	var all := ball.get_mesh_arrays()
	var at: PackedVector3Array = all[Mesh.ARRAY_VERTEX]
	for i in range(at.size()):
		var p := at[i]
		at[i] = p*Vector3(1.25, 0.82, 0.95)*(1.0 + 0.14*sin(p.x*4.1 + number) + 0.11*sin(p.y*5.3 + 2.0*number) + 0.09*sin(p.z*7.7 - number))
	all[Mesh.ARRAY_VERTEX] = at
	var tool := SurfaceTool.new()
	tool.create_from_arrays(all)
	tool.generate_normals()
	return tool.commit()

func _flock(most: int, number: int) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	many.mesh = quad
	many.instance_count = most
	var dice := RandomNumberGenerator.new()
	dice.seed = 77 + number
	for i in range(most):
		many.set_instance_transform(i, Transform3D.IDENTITY)
		many.set_instance_custom_data(i, Color(dice.randf() - 0.5, clampf(dice.randfn(), -2.5, 2.5), clampf(dice.randfn(), -2.0, 2.0), dice.randf()))
	many.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = _paint(GLINT)
	node.custom_aabb = AABB(Vector3.ONE*-14.0, Vector3.ONE*28.0)
	add_child(node)
	return node

func _build(all: Array) -> void:
	for i in range(all.size()):
		var s: Dictionary = all[i]
		var r := ROAD*sqrt(float(s["au"]))
		var ink := StandardMaterial3D.new()
		ink.albedo_color = Color(0.46, 0.40, 0.34)
		ink.roughness = 0.9
		var rock := _mesh(_lump(i), ink)
		rock.scale = Vector3.ONE*(0.055 + 0.045*log(float(s["across_m"])/150.0)/log(10.0))
		var glints := _flock(GLINTS, i)
		var sparks := _flock(SPARKS, 100 + i)
		glints.material_override.set_shader_parameter("road", r)
		sparks.material_override.set_shader_parameter("road", r)
		sparks.material_override.set_shader_parameter("tight", 1.0)
		sparks.material_override.set_shader_parameter("ink", Color(1.0, 0.48, 0.16))
		var quad := QuadMesh.new()
		quad.size = Vector2(0.10, 1.0)
		var beam := _mesh(quad, _paint(STREAM))
		var fins := _fins() if s["heats"] else null
		beam.visible = false
		stones.append({"id":s["id"], "road":r, "rock":rock, "glints":glints, "sparks":sparks, "beam":beam, "fins":fins, "start":i*2.39996, "pace":0.02*pow(float(s["au"]), -1.5),
			"line":_road(r, Color(0.62, 0.55, 0.42, 0.16))})

## Long thin plates that stand out of the stone all round, edge on to the sun.
func _fins() -> Node3D:
	var all := Node3D.new()
	add_child(all)
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var plate := BoxMesh.new()
	plate.size = Vector3(0.34, 0.16, 0.006)
	for i in range(9):
		var one := _mesh(plate, ink, all)
		var a := TAU*i/9.0
		one.transform = Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a), 0, sin(a))*0.30)
	all.set_meta("ink", ink)
	all.visible = false
	return all

func place(i: int) -> Vector3:
	var s: Dictionary = stones[i]
	var a: float = s["start"] + clock*s["pace"]
	return Vector3(cos(a), 0, sin(a))*float(s["road"])

## far: what native says of the swarm.
func read(far: Dictionary) -> void:
	if stones.is_empty():
		_build(far["stones"])
	for i in range(stones.size()):
		var now: Dictionary = far["stones"][i]
		var s: Dictionary = stones[i]
		var there: bool = now["sent"] and float(now["way_share"]) >= 1.0
		var part := float(now.get("mirrors_share", 0.0))
		# From the first few to all of them by tens, so that growth can be seen all the way.
		var most := log(float(now["share_most"])/1e-14)/log(10.0)
		var grown := clampf(log(maxf(float(now.get("share", 0.0)), 1e-20)/1e-14)/log(10.0)/most, 0.0, 1.0)
		var band := clampf((log(float(now["share_most"]))/log(10.0) + 11.0)/8.0, 0.0, 1.0)     # the great ones become shells
		var flock: ShaderMaterial = s["glints"].material_override
		s["glints"].multimesh.visible_instance_count = int(GLINTS*pow(grown, 2.0)*(0.35 + 0.65*band)) if part > 0.0 else 0
		flock.set_shader_parameter("spread", clampf(0.04 + 0.96*pow(grown, 3.0), 0.0, 1.0))
		flock.set_shader_parameter("lift", 0.01 + 0.34*band*pow(grown, 2.0))
		flock.set_shader_parameter("wide", 0.03 + 0.07*band)
		flock.set_shader_parameter("size", 0.050 + 0.02*band)
		s["sparks"].multimesh.visible_instance_count = int(clampf(3.0 + 7.0*log(maxf(1.0, float(now.get("yards", 1.0))))/log(2.0), 1.0, SPARKS)) if there and not now["done"] else 0
		if s["fins"] != null:
			var grown_fins := float(now.get("fins_share", 0.0))
			s["fins"].visible = grown_fins > 0.0
			s["fins"].get_meta("ink").albedo_color = Color(0.20, 0.27, 0.32) if now.get("done", false) else Color(0.66, 0.24, 0.10)     # they glow while there is heat to lose
			s["fins"].scale = Vector3.ONE*clampf(1.0 + 0.16*log(maxf(grown_fins, 1e-5)/1e-3)/log(10.0), 0.6, 1.5)
			s["sparks"].material_override.set_shader_parameter("ink", Color(1.0, 0.16, 0.06) if now.get("hot", false) else Color(1.0, 0.48, 0.16))
		s["beam"].visible = part > 0.0
		s["beam"].material_override.set_shader_parameter("force", 0.10 + 0.30*grown)
		s["line"].material_override.albedo_color = Color(0.56, 0.78, 0.84, 0.75) if i == chosen else Color(1.0, 0.78, 0.45, 0.34) if now["sent"] else Color(0.62, 0.55, 0.42, 0.16)
	var beam: Dictionary = far.get("lens", {})
	var rings := int(beam.get("rings", 0))
	var left := float(beam.get("left_s", 0.0))
	for i in range(4):
		lens_rings[i].visible = i < rings or i == rings and left > 0.0
		lens_rings[i].material_override.albedo_color.a = 1.0 if i < rings else 0.15 + 0.6*(1.0 - left/maxf(1.0, float(beam.get("make_s", 1.0))))
	ray.visible = rings > 0
	ray.set_meta("wide", 0.16 + 0.16*rings)
	ray.material_override.set_shader_parameter("force", 0.35 + 0.1*rings)
	glow.set_shader_parameter("caught", clampf(float(far["share"])*1e3, 0.0, 1.0))

func follow(delta: float) -> void:
	clock += delta
	var aim := Vector3(0, -0.4, 0)
	# The panel at the right covers a part of the picture: the model stands in the middle of the rest.
	var window := Vector2(get_viewport().size) if is_inside_tree() else Vector2(1280, 720)
	var hidden := clampf(PANEL_PX/maxf(window.x, 1.0), 0.0, 0.6)
	var wide := tan(deg_to_rad(camera.fov*0.5))*window.x/maxf(window.y, 1.0)
	var off := maxf(24.0, 11.2/(wide*(1.0 - hidden)))*near
	camera.position = aim + Vector3(cos(yaw)*cos(TILT), sin(TILT), sin(yaw)*cos(TILT))*off
	camera.look_at(aim)
	camera.h_offset = off*wide*hidden
	if ray.visible:
		var out: Vector3 = ray.get_meta("out")*9.0
		var across := out.cross(camera.position - lens.position).normalized()
		ray.transform = Transform3D(Basis(across*float(ray.get_meta("wide")), out, across.cross(out).normalized()), lens.position + out*0.5)
	for i in range(stones.size()):
		var at := place(i)
		var s: Dictionary = stones[i]
		s["rock"].position = at
		s["rock"].rotation.y += delta*0.2
		if s["fins"] != null:
			s["fins"].position = at
			s["fins"].rotation.y = s["rock"].rotation.y
		var a: float = s["start"] + clock*s["pace"]
		s["glints"].material_override.set_shader_parameter("turn", a)
		s["sparks"].material_override.set_shader_parameter("turn", a)
		if s["beam"].visible:
			var way := home.position - at
			var side := way.cross(camera.position - at).normalized()
			s["beam"].transform = Transform3D(Basis(side, way, side.cross(way).normalized()), at + way*0.5)

## Where it is on the picture, in pixels.
func seen(i: int) -> Vector2:
	return camera.unproject_position(place(i) if i >= 0 else home.position)
