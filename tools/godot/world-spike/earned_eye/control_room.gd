extends Node3D
## The control center on top of the dock (docs/CONTROL_CENTER_MK1.md): a round room with a band of
## windows, and more of it with every level. Inside stands a table with the moon on it in light,
## everything that goes round it, and the line down to the crash site. Native says what there is;
## this draws it. Own axes are the dock's, from the middle of its ring.
const Prime := preload("res://earned_eye/prime_hull.gd")
const UP := Basis(Vector3.RIGHT, -PI*0.5)      # what is turned about z stands up
const WIDE := 2.9                              # to the wall
const FLOOR := -0.78
const SILL := -0.02
const LINTEL := 1.16
const PANES := 16
const TABLE := Vector3(0, FLOOR, 0.15)
const GLOBE := 0.40
const GLOBE_AT := Vector3(0, 0.34, 0.15)
const EYE := Vector3(-0.42, 0.74, -2.05)
const LOOKS := 5                               # levels that look different; the lamps count them all
const COOL := Color(0.45, 0.82, 1.0)
const WARM := Color(1.0, 0.74, 0.40)

var parts: Array[Node3D] = []                  # what each level added
var lamps: Array[MeshInstance3D] = []
var screens: Array[ShaderMaterial] = []
var ring: ShaderMaterial                       # round the table: how far the study is
var globe: Node3D
var dots: Array[MeshInstance3D] = []           # the four bodies
var ships: Array[MeshInstance3D] = []
var beam: MeshInstance3D
var camp: MeshInstance3D
var spin: Node3D                               # the fifth level's scanner
var glow: OmniLight3D
var clock := 0.0
var level := 0

func _init() -> void:
	name = "ControlRoom"

static func height(ring_m: float) -> float:
	return ring_m + 5.15

func _part(under: Node3D, kit: Prime.Kit, dress: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = kit.done()
	node.material_override = dress
	under.add_child(node)
	return node

static func _shine(tint: Color, power: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint*0.4
	m.emission_enabled = true
	m.emission = tint
	m.emission_energy_multiplier = power
	return m

## Light in the air over the table.
static func _holo(tint: Color, strength: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(tint.r*strength, tint.g*strength, tint.b*strength, 1.0)
	m.disable_fog = true
	return m

static func _iron() -> ShaderMaterial:
	return Prime.metal(Color(0.330, 0.262, 0.215), 0.80, 0.46, 0.8, Color(0.66, 0.58, 0.50), 0.5)

static func _skin() -> ShaderMaterial:
	return Prime.metal(Color(0.50, 0.485, 0.46), 0.40, 0.48, 0.45, Color(0.70, 0.68, 0.64))

static func _round(a: float, r: float, y: float) -> Vector3:
	return Vector3(sin(a)*r, y, cos(a)*r)

# ---------------------------------------------------------------------- the first room

func _room(ring_m: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Level1"
	add_child(root)
	var skin := Prime.Kit.new()
	var iron := Prime.Kit.new()
	var inner := Prime.Kit.new()
	var dark := Prime.Kit.new()
	var brass := Prime.Kit.new()
	var lamp := Prime.Kit.new()
	for kit in [skin, inner, dark, brass, lamp]:
		kit.frame = Transform3D(UP, Vector3.ZERO)
	# Outside: a bowl up to the sill, and a shallow roof over the windows.
	skin.turned([Vector3(0.40, -1.72, 0), Vector3(1.10, -1.58, 0), Vector3(2.20, -1.16, 0), Vector3(WIDE, -0.62, 1), Vector3(WIDE + 0.05, -0.56, 1), Vector3(WIDE + 0.05, SILL - 0.06, 1), Vector3(WIDE - 0.02, SILL, 0)], 0.5, 72)
	skin.turned([Vector3(WIDE - 0.26, LINTEL, 0), Vector3(WIDE - 0.06, LINTEL + 0.03, 1), Vector3(WIDE - 0.06, LINTEL + 0.12, 1), Vector3(2.30, LINTEL + 0.34, 0), Vector3(1.00, LINTEL + 0.56, 0), Vector3(0.02, LINTEL + 0.60, 0)], 0.42, 72)
	brass.turned([Vector3(WIDE + 0.03, -0.42, 0), Vector3(WIDE + 0.10, -0.40, 1), Vector3(WIDE + 0.10, -0.30, 1), Vector3(WIDE + 0.03, -0.28, 0)], 0.5, 72)
	# Inside: the same the other way round, seen from within.
	inner.turned([Vector3(WIDE - 0.10, SILL, 1), Vector3(WIDE - 0.10, -0.62, 0), Vector3(WIDE - 0.10, FLOOR, 0)], 0.40, 72)
	inner.turned([Vector3(0.0, LINTEL + 0.50, 0), Vector3(1.00, LINTEL + 0.46, 0), Vector3(2.20, LINTEL + 0.24, 0), Vector3(WIDE - 0.30, LINTEL, 1)], 0.35, 72)
	dark.turned([Vector3(WIDE - 0.08, FLOOR, 0), Vector3(0.01, FLOOR, 0)], 0.5, 72)
	# A lit line under the sill and one round the ceiling.
	lamp.turned([Vector3(WIDE - 0.11, -0.10, 0), Vector3(WIDE - 0.13, -0.10, 0), Vector3(WIDE - 0.13, -0.13, 0), Vector3(WIDE - 0.11, -0.13, 0)], 0.5, 72)
	lamp.turned([Vector3(1.66, LINTEL + 0.32, 0), Vector3(1.62, LINTEL + 0.30, 0), Vector3(1.56, LINTEL + 0.32, 0)], 0.5, 72)
	for i in range(PANES):
		var a := TAU*(i + 0.5)/PANES
		var turn := Basis(Vector3.UP, a)
		iron.pipe([_round(a, WIDE - 0.05, SILL - 0.05), _round(a, WIDE - 0.20, LINTEL + 0.05)], 0.034, 0.5, 8)
		iron.box(_round(a, WIDE - 0.04, SILL), Vector3(0.13, 0.05, 0.12), turn, 0.4, 0.01)
		# Ribs up the bowl.
		if i % 2 == 0:
			iron.pipe([_round(a, 0.62, -1.72), _round(a, 2.24, -1.19), _round(a, WIDE + 0.05, -0.62)], 0.045, 0.5, 8)
	# Down to the ring: a trunk, and four legs that stand wide of the tanks on the dock's head.
	var foot := ring_m + 0.34 - height(ring_m)
	iron.pipe([Vector3(0, -1.62, 0), Vector3(0, foot + 2.45, 0)], 0.20, 0.45, 20)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			iron.pipe([Vector3(x*1.05, -1.56, z*0.55), Vector3(x*2.05, foot + 1.5, z*0.42), Vector3(x*2.30, foot - 0.45, z*0.28)], 0.065, 0.5, 10)
		iron.pipe([Vector3(x*2.05, foot + 1.5, -0.42), Vector3(x*2.05, foot + 1.5, 0.42)], 0.045, 0.5, 8)
	# Three desks under the windows, and a seat nobody needs but everybody draws.
	for i in range(3):
		var a := deg_to_rad([-46.0, 0.0, 46.0][i])
		var turn := Basis(Vector3.UP, a)
		var at := _round(a, 2.28, FLOOR)
		iron.box(at + Vector3(0, 0.27, 0), Vector3(1.34, 0.54, 0.44), turn, 0.35, 0.04)
		iron.box(at + Vector3(0, 0.56, 0) - turn*Vector3(0, 0, 0.10), Vector3(1.44, 0.05, 0.66), turn, 0.55, 0.015)
		for k in [-1, 0, 1]:
			_screen(root, at + turn*Vector3(k*0.45, 0.79, 0.02), turn*Basis(Vector3.UP, PI)*Basis(Vector3.RIGHT, -0.28), Vector2(0.42, 0.28), float(i*3 + k + 1))
			iron.box(at + turn*Vector3(k*0.45, 0.60, 0.06), Vector3(0.05, 0.12, 0.04), turn, 0.4, 0.01)
	# The table.
	dark.frame = Transform3D(UP, TABLE)
	brass.frame = dark.frame
	dark.turned([Vector3(0.34, 0.0, 0), Vector3(0.24, 0.10, 0), Vector3(0.22, 0.40, 0), Vector3(0.62, 0.56, 0), Vector3(0.66, 0.60, 1), Vector3(0.66, 0.66, 1), Vector3(0.50, 0.67, 0), Vector3(0.02, 0.60, 0)], 0.4, 56)
	brass.turned([Vector3(0.66, 0.655, 0), Vector3(0.70, 0.67, 1), Vector3(0.69, 0.69, 1), Vector3(0.62, 0.685, 0)], 0.6, 56)
	_part(root, skin, _skin())
	_part(root, iron, _iron())
	_part(root, inner, Prime.metal(Color(0.20, 0.205, 0.215), 0.30, 0.58, 0.35, Color(0.45, 0.44, 0.42)))
	_part(root, dark, Prime.tile())
	_part(root, brass, Prime.bronze())
	_part(root, lamp, _shine(WARM, 3.2))
	_panes(root, WIDE - 0.05, WIDE - 0.20, SILL, LINTEL + 0.03)
	glow = OmniLight3D.new()
	glow.position = Vector3(0, 1.02, -0.5)
	glow.light_color = Color(1.0, 0.82, 0.62)
	glow.light_energy = 0.55
	glow.omni_range = 5.2
	root.add_child(glow)
	var blue := OmniLight3D.new()
	blue.position = GLOBE_AT + Vector3(0, 0.15, 0)
	blue.light_color = COOL
	blue.light_energy = 0.45
	blue.omni_range = 2.6
	root.add_child(blue)
	_hologram(root)
	return root

## Glass that is only there where light catches it.
func _panes(root: Node3D, low: float, high: float, y0: float, y1: float) -> void:
	var glass := Prime.Kit.new()
	glass.frame = Transform3D(UP, Vector3.ZERO)
	glass.turned([Vector3(low, y0, 0), Vector3(high, y1, 0)], 0.5, 72)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.55, 0.75, 0.85, 0.05)
	m.roughness = 0.04
	m.metallic_specular = 0.8
	m.disable_fog = true
	_part(root, glass, m).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

const SCREEN := "shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform float seed = 0.0;
uniform float level = 1.0;
uniform float busy = 0.0;
float h(float n) { return fract(sin(n*91.7 + seed*13.1)*4375.5); }
void fragment() {
	vec2 p = UV;
	float kind = mod(seed, 3.0);
	float lit = 0.0;
	float warm = 0.0;
	if (kind < 0.5) {             // a trace that runs
		float x = p.x*6.0 + TIME*0.35;
		float y = 0.5 + 0.18*sin(x*1.9 + seed) + 0.10*sin(x*4.7) + 0.05*sin(x*11.0);
		lit = smoothstep(0.035, 0.0, abs(1.0 - p.y - y));
		lit += 0.25*step(1.0 - p.y, y)*(1.0 - p.y);
	} else if (kind < 1.5) {      // bars, more of them with every level
		float n = floor(p.x*10.0);
		float tall = 0.15 + 0.7*h(n)*(0.75 + 0.25*sin(TIME*(0.3 + h(n + 5.0)) + n));
		lit = step(0.2, fract(p.x*10.0))*step(1.0 - p.y, tall)*(n < 2.0 + level*2.0 ? 0.8 : 0.18);
		warm = step(7.0, n);
	} else {                      // lines of writing
		float row = floor(p.y*9.0);
		float from = floor(TIME*(0.5 + 2.0*busy));
		lit = step(0.35, fract(p.y*9.0))*step(0.3, fract(p.x*24.0))*step(p.x, 0.25 + 0.65*h(row + from))*0.55;
		warm = step(0.86, h(row + from + 3.0));
	}
	vec2 edge = smoothstep(vec2(0.0), vec2(0.03, 0.05), p)*smoothstep(vec2(0.0), vec2(0.03, 0.05), 1.0 - p);
	vec3 tint = mix(vec3(0.35, 0.75, 1.0), vec3(1.0, 0.66, 0.28), warm);
	ALBEDO = (vec3(0.010, 0.022, 0.032) + tint*lit*1.1)*edge.x*edge.y + vec3(0.004);
}"
static var _screen_code: Shader

func _screen(root: Node3D, at: Vector3, turn: Basis, size: Vector2, kind: float) -> void:
	if _screen_code == null:
		_screen_code = Shader.new()
		_screen_code.code = SCREEN
	var m := ShaderMaterial.new()
	m.shader = _screen_code
	m.set_shader_parameter("seed", kind)
	screens.append(m)
	var plane := QuadMesh.new()
	plane.size = size
	var face := MeshInstance3D.new()
	face.mesh = plane
	face.material_override = m
	face.transform = Transform3D(turn, at)
	root.add_child(face)
	var back := Prime.Kit.new()
	back.box(at - turn*Vector3(0, 0, 0.022), Vector3(size.x + 0.03, size.y + 0.03, 0.036), turn, 0.3, 0.008)
	_part(root, back, Prime.recess())

const PROGRESS := "shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform float share = 0.0;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float a = fract(atan(at.x, -at.z)/6.2831853 + 1.0);
	float cell = step(0.16, fract(a*48.0));
	float on = step(a, share);
	float tip = smoothstep(0.03, 0.0, abs(a - share))*step(0.001, share)*(0.6 + 0.4*sin(TIME*5.0));
	ALBEDO = cell*mix(vec3(0.03, 0.06, 0.08), vec3(1.0, 0.62, 0.22)*1.7, on) + vec3(1.0, 0.8, 0.5)*tip;
}"

func _hologram(root: Node3D) -> void:
	var code := Shader.new()
	code.code = PROGRESS
	ring = ShaderMaterial.new()
	ring.shader = code
	var loop := Prime.Kit.new()
	loop.frame = Transform3D(UP, TABLE)
	loop.turned([Vector3(0.62, 0.690, 0), Vector3(0.53, 0.680, 0)], 0.5, 96)
	_part(root, loop, ring)
	globe = Node3D.new()
	globe.position = GLOBE_AT
	root.add_child(globe)
	# The moon: lines round and lines down, and a skin that is brightest at its rim.
	var lines := SurfaceTool.new()
	lines.begin(Mesh.PRIMITIVE_LINES)
	for i in range(1, 9):
		var b := PI*i/9.0
		_circle(lines, func(a: float) -> Vector3: return Vector3(cos(a)*sin(b), cos(b), sin(a)*sin(b))*GLOBE, 64)
	for i in range(9):
		var b := PI*i/9.0
		_circle(lines, func(a: float) -> Vector3: return Vector3(cos(a)*cos(b), sin(a), cos(a)*sin(b))*GLOBE, 64)
	_light(globe, lines.commit(), _holo(COOL, 0.34))
	var ball := SphereMesh.new()
	ball.radius = GLOBE*0.985
	ball.height = GLOBE*1.97
	var skin := ShaderMaterial.new()
	skin.shader = Shader.new()
	skin.shader.code = "shader_type spatial;\nrender_mode unshaded, blend_add, fog_disabled;\nvoid fragment() { float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6); ALBEDO = vec3(0.25, 0.62, 0.95)*(rim*0.55 + 0.018); }"
	_light(globe, ball, skin)
	# The dock's road, and each of the others on its own.
	var roads := SurfaceTool.new()
	roads.begin(Mesh.PRIMITIVE_LINES)
	_circle(roads, func(a: float) -> Vector3: return Vector3(sin(a), 0, cos(a))*GLOBE*1.16, 96)
	_light(globe, roads.commit(), _holo(WARM, 0.55))
	_dot(globe, Vector3(0, 0, GLOBE*1.16), 0.016, _holo(WARM, 2.2))
	camp = _dot(globe, _camp_at(), 0.012, _holo(Color(0.55, 1.0, 0.70), 1.8))
	beam = MeshInstance3D.new()
	var line := ImmediateMesh.new()
	line.surface_begin(Mesh.PRIMITIVE_LINES)
	var last := _camp_at()
	for i in range(1, 15):        # round the moon, from one relay to the next
		var t := i/14.0
		var next := _camp_at().slerp(Vector3(0, 0, GLOBE), t).normalized()*GLOBE*(1.0 + 0.16*t + 0.14*sin(PI*t))
		line.surface_add_vertex(last)
		line.surface_add_vertex(next)
		last = next
	line.surface_end()
	beam.mesh = line
	beam.material_override = _holo(Color(0.55, 1.0, 0.70), 0.7)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	globe.add_child(beam)

static func _camp_at() -> Vector3:
	return Vector3(0.62, 0.46, 0.64).normalized()*GLOBE

static func _circle(st: SurfaceTool, at: Callable, steps: int) -> void:
	for i in range(steps):
		st.add_vertex(at.call(TAU*i/steps))
		st.add_vertex(at.call(TAU*(i + 1)/steps))

func _light(under: Node3D, mesh: Mesh, dress: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = dress
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	under.add_child(node)
	return node

func _dot(under: Node3D, at: Vector3, r: float, dress: Material) -> MeshInstance3D:
	var ball := SphereMesh.new()
	ball.radius = r
	ball.height = 2.0*r
	ball.radial_segments = 12
	ball.rings = 6
	var node := _light(under, ball, dress)
	node.position = at
	return node

## Where a body stands over the table: round from the dock, and off its plane.
static func place(b: Dictionary) -> Vector3:
	var a := deg_to_rad(float(b["round_deg"]))
	var lean := deg_to_rad(float(b["tilt_deg"]))*sin(a)
	return Vector3(sin(a)*cos(lean), sin(lean), cos(a)*cos(lean))*GLOBE*(1.30 + 0.018*float(b["up_km"]))

# ------------------------------------------------------------------- what levels add

func _add_level(n: int, _ring_m: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Level%d" % n
	add_child(root)
	var skin := Prime.Kit.new()
	var iron := Prime.Kit.new()
	var brass := Prime.Kit.new()
	var lamp := Prime.Kit.new()
	var roof := LINTEL + 0.56
	match n:
		2:         # a crown of aerials, and a small dish turned to the ground
			for i in range(6):
				var a := TAU*i/6.0
				iron.pipe([_round(a, 1.15, roof - 0.06), _round(a, 1.25, roof + 0.9 + 0.5*(i % 2))], 0.022, 0.6, 8)
				lamp.box(_round(a, 1.25, roof + 0.94 + 0.5*(i % 2)), Vector3(0.05, 0.05, 0.05), Basis.IDENTITY, 0.5, 0.01)
			brass.frame = Transform3D(UP, Vector3(0, roof, 0))
			brass.turned([Vector3(1.19, 0.34, 0), Vector3(1.23, 0.36, 1), Vector3(1.23, 0.40, 1), Vector3(1.19, 0.42, 0), Vector3(1.15, 0.38, 0), Vector3(1.19, 0.34, 0)], 0.5, 48)
			iron.pipe([Vector3(0, roof - 0.05, 0), Vector3(0, roof + 0.55, 0)], 0.07, 0.5, 12)
			var aim := Basis.looking_at(Vector3(0.2, -0.45, -1.0).normalized())
			skin.frame = Transform3D(aim*Basis(Vector3.UP, PI), Vector3(0, roof + 0.85, 0))
			var bowl: Array = []
			for k in range(9):
				bowl.append(Vector3(0.02 + 0.68*k/8.0, 0.30*pow(k/8.0, 2.0), 0))
			for k in range(8, -1, -1):
				bowl.append(bowl[k] + Vector3(0, -0.03, 0))
			skin.turned(bowl, 0.4, 48)
			brass.frame = skin.frame
			brass.pipe([Vector3(0.0, 0.0, 0.02), Vector3(0.0, 0.0, 0.46)], 0.018, 0.5, 8)
		3:         # a second deck under the first, wider, with windows of its own
			for kit in [skin, brass, lamp]:
				kit.frame = Transform3D(UP, Vector3.ZERO)
			skin.turned([Vector3(1.9, -2.34, 0), Vector3(3.55, -2.20, 0), Vector3(3.86, -2.02, 1), Vector3(3.88, -1.94, 1), Vector3(3.88, -1.80, 1)], 0.5, 84)
			skin.turned([Vector3(3.80, -1.50, 1), Vector3(3.86, -1.46, 1), Vector3(3.84, -1.36, 1), Vector3(3.30, -1.22, 0), Vector3(2.10, -1.12, 0)], 0.45, 84)
			lamp.turned([Vector3(3.80, -1.80, 0), Vector3(3.76, -1.50, 0)], 0.5, 84)
			brass.turned([Vector3(3.87, -2.00, 0), Vector3(3.93, -1.98, 1), Vector3(3.93, -1.90, 1), Vector3(3.87, -1.88, 0)], 0.5, 84)
			for i in range(28):
				var a := TAU*i/28.0
				iron.pipe([_round(a, 3.87, -1.84), _round(a, 3.82, -1.46)], 0.03, 0.5, 6)
		4:         # two round workrooms out on arms, left and right
			for x in [-1.0, 1.0]:
				var mid := Vector3(x*5.0, -0.55, 0)
				skin.frame = Transform3D(UP, mid)
				skin.turned([Vector3(0.02, -0.92, 0), Vector3(0.62, -0.84, 0), Vector3(1.02, -0.50, 1), Vector3(1.06, -0.20, 1)], 0.5, 48)
				skin.turned([Vector3(1.04, 0.16, 1), Vector3(1.0, 0.44, 0), Vector3(0.60, 0.80, 0), Vector3(0.02, 0.90, 0)], 0.5, 48)
				lamp.frame = skin.frame
				lamp.turned([Vector3(1.00, -0.20, 0), Vector3(0.99, 0.16, 0)], 0.5, 48)
				for i in range(12):
					var a := TAU*i/12.0
					iron.pipe([mid + _round(a, 1.06, -0.24), mid + _round(a, 1.04, 0.20)], 0.026, 0.5, 6)
				for z in [-0.35, 0.35]:
					iron.pipe([Vector3(x*(WIDE - 0.05), -0.45, z), Vector3(x*4.05, -0.52, z*0.8)], 0.10, 0.5, 12)
				brass.pipe([Vector3(x*(WIDE - 0.05), -0.20, 0), Vector3(x*4.05, -0.26, 0)], 0.04, 0.5, 8)
		_:         # a tall mast with a turning scanner
			iron.pipe([Vector3(0, roof, 0), Vector3(0, roof + 5.2, 0)], 0.09, 0.5, 14)
			for i in range(4):
				var a := TAU*(i + 0.5)/4.0
				iron.pipe([_round(a, 1.5, roof - 0.16), Vector3(0, roof + 3.1, 0)], 0.022, 0.6, 6)
			for y in [1.9, 3.1, 4.3]:
				brass.frame = Transform3D(UP, Vector3(0, roof + y, 0))
				brass.turned([Vector3(0.09, -0.05, 0), Vector3(0.17, -0.04, 1), Vector3(0.17, 0.04, 1), Vector3(0.09, 0.05, 0)], 0.5, 24)
			lamp.box(Vector3(0, roof + 5.28, 0), Vector3(0.14, 0.14, 0.14), Basis.IDENTITY, 0.5, 0.03)
			spin = Node3D.new()
			spin.position = Vector3(0, roof + 4.7, 0)
			root.add_child(spin)
			var bar := Prime.Kit.new()
			bar.box(Vector3.ZERO, Vector3(3.2, 0.34, 0.07), Basis.IDENTITY, 0.5, 0.02)
			for i in range(13):
				bar.box(Vector3(-1.5 + 0.25*i, 0, 0.06), Vector3(0.03, 0.32, 0.06), Basis.IDENTITY, 0.6, 0.006)
			_part(spin, bar, _skin())
	for kit_dress in [[skin, _skin()], [iron, _iron()], [brass, Prime.bronze()], [lamp, _shine(WARM, 4.0)]]:
		var mesh: ArrayMesh = (kit_dress[0] as Prime.Kit).done()
		if mesh.get_surface_count() > 0:
			var node := MeshInstance3D.new()
			node.mesh = mesh
			node.material_override = kit_dress[1]
			root.add_child(node)
	return root

## One lamp under the sill for every level it has.
func _count(n: int) -> void:
	while lamps.size() < n:
		var kit := Prime.Kit.new()
		var a := PI + 0.16*(lamps.size() - 0.0)*(1.0 if lamps.size() % 2 == 0 else -1.0)*0.5
		kit.box(_round(a, WIDE + 0.09, -0.18), Vector3(0.10, 0.10, 0.05), Basis(Vector3.UP, a), 0.5, 0.015)
		lamps.append(_part(self, kit, _shine(COOL, 9.0)))
	for i in range(lamps.size()):
		lamps[i].visible = i < n

func follow(center: Dictionary, works: Dictionary, ring_m: float, delta: float) -> void:
	clock += delta
	level = int(center["level"])
	visible = level > 0
	if not visible:
		return
	position.y += height(ring_m)
	while parts.size() < mini(level, LOOKS):
		parts.append(_room(ring_m) if parts.is_empty() else _add_level(parts.size() + 1, ring_m))
	for i in range(parts.size()):
		parts[i].visible = i < level
	_count(mini(level, 30))
	var share := 0.0
	for p in center["programs"]:
		share = maxf(share, float(p["share"]))
	ring.set_shader_parameter("share", share)
	for m in screens:
		m.set_shader_parameter("level", float(level))
		m.set_shader_parameter("busy", 1.0 if share > 0.0 else 0.0)
	glow.light_energy = 1.0 + 0.03*sin(clock*1.7)
	if spin != null:
		spin.rotation.y = clock*0.7
	globe.rotation.y = clock*0.05
	beam.transparency = 0.45 + 0.35*sin(clock*3.0)
	camp.scale = Vector3.ONE*(1.0 + 0.35*maxf(0.0, sin(clock*3.0)))
	_bodies(works)

func _bodies(works: Dictionary) -> void:
	var all: Array = works.get("bodies", [])
	while dots.size() < all.size():
		dots.append(_dot(globe, Vector3.ZERO, 0.011 + 0.00003*float([140, 45, 310, 70][dots.size() % 4]), _holo(Color.WHITE, 1.0)))
	for i in range(all.size()):
		dots[i].position = place(all[i])
		(dots[i].material_override as StandardMaterial3D).albedo_color = Color(0.9, 1.6, 2.0) if all[i]["seen"] else Color(0.16, 0.22, 0.26)
	var out: Array = works.get("freighters", []).filter(func(f): return f["leg"] != "home")
	while ships.size() < out.size():
		ships.append(_dot(globe, Vector3.ZERO, 0.008, _holo(WARM, 2.0)))
	for i in range(ships.size()):
		ships[i].visible = i < out.size()
		if ships[i].visible:
			ships[i].position = ship_at(out[i], all)

## On the way there, at work there, or on the way home.
static func ship_at(f: Dictionary, all: Array) -> Vector3:
	var there := place(all[int(f["body"])])
	var home := Vector3(0, 0, GLOBE*1.16)
	var done := clampf(1.0 - float(f["left_s"])/maxf(float(f["leg_s"]), 1.0), 0.0, 1.0)
	var t: float = {"out":done, "dig":1.0, "back":1.0 - done}[f["leg"]]
	var far := lerpf(home.length(), there.length(), t)
	return home.normalized().slerp(there.normalized(), t)*far

## From the back of the room, over the table and out of the windows. It breathes a little.
func eye() -> Transform3D:
	var at := EYE + Vector3(sin(clock*0.21)*0.035, sin(clock*0.34)*0.012, 0)
	var to := Vector3(0.10, 0.20, 1.0)
	return global_transform*Transform3D(Basis.looking_at(to - at, Vector3.UP), at)
