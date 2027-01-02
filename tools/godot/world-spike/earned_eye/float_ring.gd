extends Node3D
## The ring round the mouth of the main engine (docs/FLOATING_RING_MK1.md): eight blocks of set
## crystal that hold the jet and touch nothing. Sits in the axes of aft_hull.gd, beside main_engine.gd.
## Idle they hang slack and turn slowly. While they hold the jet they stand out, and glow as they
## heat up. When the field gives up they drop onto their seats on the bell.
const Prime := preload("res://earned_eye/prime_hull.gd")
const MainEngine := preload("res://earned_eye/main_engine.gd")
const BLOCKS := 4                 # in each of the two rows; they counted in fours
const SPAN := 1.34                # radians one block covers
## [radius at rest, place at rest, radius held, place held] of each row
const ROWS := [[0.735, 3.66, 0.96, 4.02], [0.655, 3.40, 0.82, 4.50]]
const CRYSTAL := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
uniform float heat = 0.0;        // 0 cold, 1 where it lets go
uniform float field = 0.0;
uniform float lit = 0.0;         // the jet is right beside them: without this they would be plain white
varying vec3 at;
float hash(vec3 p) { return fract(sin(dot(p, vec3(12.99, 78.23, 37.72)))*43758.5453); }
void vertex() { at = VERTEX; }
void fragment() {
	float face = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), rim = pow(1.0 - face, 3.0);
	// Cut in faces, each a little turned from the next, with layers that colour the light.
	vec3 cell = vec3(floor(UV.x*9.0 + 0.5*floor(UV.y*3.0)), floor(UV.y*3.0), COLOR.g);
	float turn = hash(cell) - 0.5;
	vec3 film = 0.5 + 0.5*cos(6.2832*(vec3(0.0, 0.33, 0.62) + 1.1*face + 0.8*turn));
	float gold = COLOR.r;
	// Clear and dark to look into, pale where it is seen along its skin.
	vec3 pearl = mix(vec3(0.020, 0.11, 0.18), vec3(0.34, 0.56, 0.70), clamp(rim*1.4 + 0.30 + 0.55*turn, 0.0, 1.0))*mix(vec3(1.0), film, 0.24);
	ALBEDO = mix(pearl, vec3(0.74, 0.49, 0.18), gold)*mix(1.0, 0.06, lit)*mix(vec3(1.0), vec3(0.9, 0.35, 0.2), smoothstep(0.4, 0.9, heat)*(1.0 - gold));
	METALLIC = gold*0.95;
	ROUGHNESS = mix(0.14, 0.28, gold);
	SPECULAR = 0.7*(1.0 - 0.85*lit);
	CLEARCOAT = 0.8*(1.0 - gold)*(1.0 - 0.9*lit); CLEARCOAT_ROUGHNESS = 0.06;
	NORMAL = normalize(NORMAL + vec3(turn, hash(cell + 3.0) - 0.5, 0.0)*0.30*(1.0 - gold));
	// The inner side, toward the jet, is the hottest: dull red first, then orange, near white at the end.
	float t = heat*(0.62 + 0.38*COLOR.b);
	vec3 ember = vec3(1.0, 0.06 + 0.60*t*t, 0.01 + 0.30*t*t*t)*pow(t, 4.0)*4.5*(0.75 + 0.5*hash(cell + 9.0));
	EMISSION = ember*(1.0 - 0.5*gold) + vec3(0.35, 0.72, 1.0)*field*(0.03 + 0.50*rim)*(1.0 - gold)*(1.0 - smoothstep(0.3, 0.8, heat)) + vec3(1.0, 0.58, 0.18)*gold*field*0.35;
}
"""
## What holds them: seen only as threads of light between the blocks and the jet.
const FIELD := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float field = 0.0;
uniform float beat = 0.0;
void fragment() {
	float along = clamp(UV.y, 0.0, 1.0);
	float thread = pow(0.5 + 0.5*cos(UV.x*6.2832*16.0 + 5.0*along - beat*1.7), 18.0);
	float ends = sin(along*3.1416);
	ALBEDO = vec3(0.42, 0.74, 1.0)*field*ends*(0.05 + 0.85*thread);
}
"""

var blocks: Array[Node3D] = []
var skin: ShaderMaterial
var threads: ShaderMaterial
var net: MeshInstance3D
var glow: OmniLight3D
var up := 0.0                     # 0 on the seats, 1 floating
var hold := 0.0                   # 0 slack, 1 holding the jet
var turn := 0.0
var clock := 0.0

func _init() -> void:
	name = "FloatRing"

func _ready() -> void:
	skin = ShaderMaterial.new()
	skin.shader = Shader.new()
	skin.shader.code = CRYSTAL
	for row in range(2):
		for i in range(BLOCKS):
			var block := MeshInstance3D.new()
			block.mesh = _block(0.80 - 0.10*row, 0.082 - 0.014*row, row*BLOCKS + i)
			block.material_override = skin
			blocks.append(block)
			add_child(block)
	# Brass feet on the bell's collar, where they come to lie.
	var brass := Prime.Kit.new()
	brass.turned([Vector3(0.60, 3.26, 0), Vector3(0.66, 3.28, 1), Vector3(0.66, 3.32, 1), Vector3(0.60, 3.34, 0)], 0.6, 72)
	var seat := MeshInstance3D.new()
	seat.mesh = brass.done()
	seat.material_override = Prime.metal(Color(0.70, 0.47, 0.17), 0.96, 0.24, 0.2, Color(0.90, 0.72, 0.42))
	add_child(seat)
	threads = ShaderMaterial.new()
	threads.shader = Shader.new()
	threads.shader.code = FIELD
	net = MeshInstance3D.new()
	net.mesh = MainEngine._cone(0.56, 0.84, 1.15)
	net.position.z = MainEngine.MOUTH - 0.06
	net.material_override = threads
	net.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(net)
	glow = OmniLight3D.new()
	glow.position.z = 4.2
	glow.light_color = Color(1.0, 0.45, 0.16)
	glow.omni_range = 7.0
	add_child(glow)
	_show(0.0)

## One block: a piece of a ring, thick in the middle and pointed at both ends, six-sided, a gold
## thread along its back. Colour: red for gold, green its own number, blue the side to the jet.
static func _block(radius: float, thick: float, number: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)           # cut, not turned
	const STEPS := 14
	const SIDES := 6
	var at := func(k: int, s: int) -> Vector3:
		var t := float(k)/STEPS
		var a := (t - 0.5)*SPAN
		var w := thick*maxf(0.04, pow(sin(PI*clampf(t, 0.0, 1.0)), 0.55))
		var b := TAU*s/SIDES
		var r := radius + w*0.72*cos(b)
		return Vector3(cos(a)*r, sin(a)*r, w*1.55*sin(b))
	for k in range(STEPS):
		for s in range(SIDES):
			for q in [[k, s], [k + 1, s], [k, s + 1], [k, s + 1], [k + 1, s], [k + 1, s + 1]]:
				var inner := 0.5 - 0.5*cos(TAU*(s + 0.5)/SIDES)
				st.set_color(Color(0.0, number/8.0, inner))
				st.set_uv(Vector2(float(q[0])/STEPS, float(q[1])/SIDES))
				st.add_vertex(at.call(q[0], q[1]))
	# The thread, a little proud of the outer edge.
	for k in range(2, STEPS - 2):
		var rim := func(j: int, side: float, lift: float) -> Vector3:
			var p: Vector3 = at.call(j, 0)
			var out := Vector3(p.x, p.y, 0).normalized()
			return p + out*lift + Vector3(0, 0, side*0.020)
		for face in [[-1.0, 0.0, -1.0, 0.022], [-1.0, 0.022, 1.0, 0.022], [1.0, 0.022, 1.0, 0.0]]:
			var p := [rim.call(k, face[0], face[1]), rim.call(k + 1, face[0], face[1]), rim.call(k, face[2], face[3]), rim.call(k + 1, face[2], face[3])]
			for v in [0, 1, 2, 2, 1, 3]:
				st.set_color(Color(1.0, number/8.0, 0.0))
				st.set_uv(Vector2.ZERO)
				st.add_vertex(p[v])
	st.generate_normals()
	return st.commit()

## ring: get_old_wrecks()["ring"]; fire: the engine it stands round, whose jet it draws together.
func follow(ring: Dictionary, fire: Node3D, delta: float) -> void:
	visible = ring.get("made", false) and fire.visible
	if not visible:
		return
	clock += delta
	# They drop at once and rise slowly.
	up = move_toward(up, 0.0 if ring["dropped"] else 1.0, delta*(3.0 if ring["dropped"] else 0.6))
	hold = move_toward(hold, 1.0 if ring["holds"] else 0.0, delta*2.5)
	turn = fposmod(turn + delta*up*(0.10 + 0.55*hold), TAU)
	if is_node_ready():
		skin.set_shader_parameter("lit", fire.strength)
		_show(float(ring["hot"]))
	for i in range(fire.fires.size()):       # the jet, drawn together and longer
		fire.fires[i].scale = Vector3(1.0 - 0.34*hold, 1.0 - 0.34*hold, 1.0 + 0.45*hold)

func _show(hot: float) -> void:
	var risen := smoothstep(0.0, 1.0, up)
	for n in range(blocks.size()):
		var row: int = n/BLOCKS
		var way: Array = ROWS[row]
		var slack := (1.0 - hold)*risen
		var far := lerpf(way[0], lerpf(way[2] - 0.05, way[2], hold), risen) + 0.012*slack*sin(clock*0.9 + n*1.7)
		var z := lerpf(way[1], way[3], risen) + 0.02*slack*sin(clock*0.7 + n*2.3) + 0.004*hold*sin(clock*71.0 + n)
		var a := TAU*(n % BLOCKS)/BLOCKS + (TAU/8.0 if row == 1 else 0.0) + (turn if row == 0 else -turn)
		var out := Vector3(cos(a), sin(a), 0)
		var mid := 0.80 - 0.10*row
		blocks[n].transform = Transform3D(Basis(Vector3.BACK, a), out*(far - mid) + Vector3(0, 0, z))
		blocks[n].rotate_object_local(Vector3.UP, 0.05*slack*sin(clock*0.6 + n))
	skin.set_shader_parameter("heat", hot)
	skin.set_shader_parameter("field", 0.25*risen + 0.75*hold)
	threads.set_shader_parameter("field", hold)
	threads.set_shader_parameter("beat", clock)
	net.visible = hold > 0.01
	glow.light_energy = 2.2*pow(hot, 3.0)
	glow.visible = hot > 0.2
