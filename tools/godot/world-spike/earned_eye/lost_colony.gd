extends Node3D
## The house of one of the two peoples on a world that is not theirs (docs/LOST_COLONIES_MK1.md).
## Where everything stands is native's; here it gets its shape, its light and its voice.
## x runs along the house, z across it, and the ground in its middle is at 0.
const Shapes := preload("res://earned_eye/living_shapes.gd")
const Old := preload("res://earned_eye/old_wrecks.gd")
const Sounds := preload("res://earned_eye/living_sounds.gd")
const WARM := Color(1.0, 0.42, 0.14)
const COLD := Color(0.45, 0.80, 1.0)
const HEART := Old.AGED + """
uniform float beat = 0.0;
uniform float alive = 0.0;
void fragment() {
	vec4 a = noise(at*2.6), b = noise(at*7.0 + a.xyz);
	float vein = smoothstep(0.09, 0.0, abs(a.x - 0.5)) + 0.6*smoothstep(0.06, 0.0, abs(b.x - 0.5));
	ALBEDO = mix(vec3(0.035, 0.030, 0.032), vec3(0.11, 0.075, 0.065), b.x);
	ROUGHNESS = 0.42; METALLIC = 0.35;
	EMISSION = vec3(1.0, 0.34, 0.07)*(vein*(0.10*alive + 4.5*beat) + 0.35*beat);
	NORMAL = normalize((VIEW_MATRIX*vec4(normalize(out_way - a.yzw*0.2 - b.yzw*0.14), 0.0)).xyz);
}
"""
## What is left of the skin between two ribs: thin, dry, torn, and the sun comes through it.
const SKIN := "shader_type spatial;\nrender_mode cull_disabled, diffuse_burley, specular_schlick_ggx;\n" + Old.SpaceRock.NOISE + """
varying vec3 at;
uniform float warm = 0.0;
void vertex() { at = VERTEX; }
void fragment() {
	vec4 a = noise(at*0.8 + 3.0), b = noise(at*3.1), c = noise(at*11.0);
	float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	float hold = smoothstep(0.0, 0.30, edge);          // it tore in the middle first, and along its foot
	float hole = a.x + 0.35*(b.x - 0.5) + 0.12*(c.x - 0.5) + 0.20*hold + 0.22*(1.0 - UV.y) + 0.45*smoothstep(0.72, 1.0, UV.y);
	if (hole > 0.80) { discard; }
	float rim = smoothstep(0.66, 0.80, hole);
	float vein = smoothstep(0.035, 0.0, abs(a.x - 0.47)) + 0.6*smoothstep(0.045, 0.0, abs(b.x - 0.5));
	ALBEDO = mix(vec3(0.15, 0.085, 0.060), vec3(0.055, 0.035, 0.030), clamp(vein + rim, 0.0, 1.0))*(0.7 + 0.6*c.x);
	ROUGHNESS = 0.55 + 0.25*b.x;
	BACKLIGHT = vec3(0.60, 0.24, 0.10)*(1.0 - 0.75*clamp(vein + 0.6*rim, 0.0, 1.0));
	EMISSION = vec3(1.0, 0.30, 0.06)*warm*(0.05 + 0.55*vein*(1.0 - rim));
	NORMAL = normalize(NORMAL + (VIEW_MATRIX*vec4(a.yzw*0.25 + b.yzw*0.25 + c.yzw*0.12, 0.0)).xyz);
}
"""
## Light that runs along what joins the house to its ends, once it is awake.
const VEIN := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;
uniform vec3 tint;
uniform float wake = 0.0;
uniform float clock = 0.0;
void fragment() {
	float run = pow(0.5 + 0.5*sin(UV.y*22.0 - clock*2.4), 6.0);
	ALBEDO = tint*wake*(0.25 + 1.8*run);
	ALPHA = 1.0;
}
"""

var grown := true                 # whose it is: the dark people's, or the pale ones'
var skins := {}
var ends := []                    # [body, light, material] of each of the three
var floats := []                  # [node, where it lies, how far it rises, how it turns]
var inside: OmniLight3D
var voice: AudioStreamPlayer
var vein: ShaderMaterial
var wake := -1.0                  # 0 dead, 1 awake; below 0: not known yet
var clock := 0.0
var flash := 0.0                  # the player's own lamp or knock: 1 just given
var tapped := false               # and not heard yet
var beat_was := false
var ground: Callable              # height at a place of the world

static func _plain(_a: float, _t: float) -> Array:
	return [Vector2.ONE, 1.0, 0.0]

func begin(house: Dictionary, height: Callable, detail: String) -> void:
	name = "LostColony"
	grown = String(house["people"]) == "veyrith"
	ground = height
	transform = Transform3D(Basis(Vector3.UP, float(house["turn"])), house["at"])
	var fine := 1 if detail == "low" else 2
	skins["dark"] = Old._skin(Old.GROWN.replace("SLAT = 0.85", "SLAT = 0.34")
		.replace("*(0.05 + 0.40*gap)", "*(0.02 + 0.30*gap*gap*gap*(0.25 + 0.75*fine.x)*(0.35 + 0.65*pow(0.5 + 0.5*sin(metre*0.55 - clock*1.1), 2.0)))")
		.replace("uniform float warm", "uniform float clock = 0.0;\nuniform float warm"))
	skins["pale"] = Old._skin(Old.SET)
	skins["clear"] = Old._skin(Old.SET, {"depth":1.0, "lit":0.04})
	vein = Old._skin(VEIN, {"tint":Vector3(1.0, 0.36, 0.08) if grown else Vector3(0.35, 0.78, 1.0)})
	if grown:
		_hall(fine)
	else:
		_garden(fine)
	_guest(to_local_(house["guest"]))
	for at in house["ends"]:
		_end(to_local_(at))
	inside = _light(self, WARM if grown else COLD, 24.0, Vector3(0, 3.4, 0))
	voice = AudioStreamPlayer.new()
	voice.stream = Sounds.tone(58.0, -0.25, 0.35, 0.34) if grown else Sounds.tone(1174.0, 0.01, 0.0, 0.40)
	add_child(voice)

## Before it is in the tree, to_local does not work yet.
func to_local_(at: Vector3) -> Vector3:
	return transform.affine_inverse()*at

func _low(at: Vector3) -> float:
	return float(ground.call(transform*Vector3(at.x, 0, at.z))) - transform.origin.y

func _p(at: Vector3, thick: float) -> Vector4:
	return Vector4(at.x, at.y, at.z, thick)

func _piece(b: RefCounted, skin: Material, under: Node3D = self) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = b.mesh()
	node.material_override = skin
	under.add_child(node)
	return node

## A turned shape with its outside out: the builder's own winds the other way, for leaves seen from both sides.
func _turned(b: RefCounted, rings: int, sides: int, shape: Callable, c := Color(1, 1, 1, 0), move := Vector3.ZERO) -> void:
	var from: int = b.index.size()
	b.turned(rings, sides, shape, c, Vector2.ZERO, move)
	for i in range(from, b.index.size(), 3):
		var keep: int = b.index[i + 1]
		b.index[i + 1] = b.index[i + 2]
		b.index[i + 2] = keep

func _light(under: Node3D, tint: Color, reach: float, at: Vector3) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = tint
	light.omni_range = reach
	light.omni_attenuation = 1.3
	light.light_energy = 0.0
	light.position = at
	under.add_child(light)
	return light

# ---- The dark people's: it was planted, and it grew.

func _hall(fine: int) -> void:
	var b := Shapes.new()
	var cut := func(a, t): return Old.grown_cut(a, t, 5.0, 2.2)
	for i in range(5):
		for side: float in [-1.0, 1.0]:
			var x := 4.0*(i - 2)
			var z: float = side*(5.4 - 0.25*absf(i - 2.0))
			var foot := _low(Vector3(x, 0, z))
			var lean := 0.5*sin(i*2.3 + side)
			if i == 4:      # the pair that never closed
				var tall := 2.7 if side > 0.0 else 1.5
				Old.limb(b, [_p(Vector3(x, foot - 1.2, z), 0.80), _p(Vector3(x, foot + 0.5*tall, z*1.05), 0.66), _p(Vector3(x - 0.2, foot + tall, z*0.98), 0.30), _p(Vector3(x - 0.3, foot + tall + 0.5, z*0.92), 0.05)], 5*fine, 9*fine, Vector3.RIGHT, cut)
				continue
			Old.limb(b, [_p(Vector3(x, foot - 1.2, z), 0.86), _p(Vector3(x, foot + 1.4, z*1.07), 0.72), _p(Vector3(x + 0.3*lean, 4.6, z*0.93), 0.58), _p(Vector3(x + 0.7*lean, 6.9, z*0.52), 0.44), _p(Vector3(x + lean, 7.9, -side*0.25), 0.26)], 6*fine, 12*fine, Vector3.RIGHT, cut)
			# Toes that hold on to the ground.
			for k in range(3):
				var a := TAU*k/3.0 + side
				var to := Vector3(x + 1.9*cos(a), 0, z + 1.9*sin(a))
				to.y = _low(to) - 0.25
				Old.limb(b, [_p(Vector3(x, foot + 0.9, z), 0.34), _p(Vector3(x, foot, z).lerp(to, 0.5) + Vector3.UP*0.35, 0.30), _p(to, 0.07)], 3*fine, 8, Vector3.UP, cut)
	# The back, and the sinews that hang between the ribs.
	var back := []
	for i in range(8):
		var x := -9.2 + 2.1*i
		back.append(_p(Vector3(x, 7.75 + 0.35*sin(i*0.9) - 0.06*absf(x), 0.4*sin(i*1.7)), 0.55 - 0.05*absf(i - 3.0)))
	Old.limb(b, back, 5*fine, 12*fine, Vector3.UP, func(a, t): return Old.grown_cut(a, t, 11.0, 3.6))
	for i in range(3):
		for side: float in [-1.0, 1.0]:
			for k in range(4):
				var h := 2.2 + 1.35*k
				var wide: float = 5.5 - 0.035*pow(h, 2.2)
				var x := 4.0*(i - 2)
				Old.limb(b, [_p(Vector3(x, h, side*wide), 0.12), _p(Vector3(x + 2.0, h - 0.45 - 0.1*k, side*(wide + 0.15)), 0.07), _p(Vector3(x + 4.0, h + 0.15*sin(k*3.0 + i), side*wide), 0.12)], 4, 6, Vector3.UP, func(_a, _t): return [Vector2.ONE, 0.0, 0.7])
	skins["skin"] = Old._skin(SKIN)
	for bay in [[0, 1.0], [0, -1.0], [1, -1.0], [2, 1.0]]:
		_web(4.0*(int(bay[0]) - 2), float(bay[1]), 3*fine)
	_piece(b, skins["dark"]).name = "Hall"
	skins["dark"].set_shader_parameter("heart", Vector3(0, 2.0, 0))

## The old skin of one bay, hung from the back and slack in its middle.
func _web(x: float, side: float, fine: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 4*fine
	for i in range(n + 1):
		for j in range(n + 1):
			var u := float(i)/n
			var v := float(j)/n
			var h := lerpf(7.5, 2.6, v)
			var slack := sin(PI*u)*(0.35 + 0.55*v)
			st.set_uv(Vector2(u, v))
			st.add_vertex(Vector3(x + 4.0*u, h - 0.35*slack, side*(5.5 - 0.035*pow(h, 2.2) - 0.5*slack + 0.10*sin(u*9.0 + v*5.0 + x))))
	for i in range(n):
		for j in range(n):
			var k := i*(n + 1) + j
			for q: int in [k, k + 1, k + n + 1, k + 1, k + n + 2, k + n + 1]:
				st.add_index(q)
	st.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = skins["skin"]
	add_child(node)

# ---- The pale ones': set out part by part, and no part touches the next.

func _garden(fine: int) -> void:
	var gold := Shapes.new()
	for i in range(4):
		var a := PI/4.0 + i*PI/2.0
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-sin(a), 0, cos(a))
		var foot := _low(out*8.5)
		var node := Node3D.new()
		add_child(node)
		var b := Shapes.new()
		var wire := Shapes.new()
		var points := [_p(out*8.9 + Vector3.UP*(foot - 0.5), 0.5), _p(out*9.5 + Vector3.UP*(foot + 2.4), 1.5), _p(out*8.0 + Vector3.UP*(foot + 5.6), 1.75), _p(out*4.9 + Vector3.UP*(foot + 8.3), 1.2), _p(out*1.5 + Vector3.UP*(foot + 9.5), 0.12)]
		Old.limb(b, points, 7*fine, 12*fine, side, func(x, t):
			var edge := pow(absf(sin(x)), 14.0)
			return [Vector2(0.30*(1.0 - 0.3*edge), 1.0)*lerpf(0.15, 1.0, pow(sin(PI*clampf(t, 0.0, 1.0)), 0.6)), smoothstep(0.6, 0.85, edge), 0.0])
		_piece(b, skins["pale"], node)
		var path := []
		for q in points:
			path.append(_p(Vector3(q.x, q.y, q.z) + Vector3.UP*0.15 - out*(float(q.w)*0.42 + 0.35), 0.045))
		Old.limb(wire, path, 6*fine, 5, side, _plain)
		_piece(wire, skins["pale"], node)
		floats.append([node, Transform3D(Basis(side, 0.05 + 0.035*(i % 3)), Vector3(0, -0.30, 0)), 1.15, 0.7 + 0.13*i])
	# The garden: two low steps, and seats cut for something the size of a hand.
	for k in range(2):
		var r := 2.45 - 0.75*k
		var step := Shapes.new()
		_turned(step, 10, 48, func(t): return [Vector2(r, -0.8), Vector2(r, 0.22 + 0.30*k), Vector2(r - 0.05, 0.28 + 0.30*k), Vector2(0.0, 0.29 + 0.30*k)][mini(3, int(t*3.999))], Color(0, 0, 0.01, 1))
		_piece(step, skins["pale"])
	for i in range(12):
		var a := TAU*(i + 0.5*(i % 2))/12.0
		var at := Vector3(cos(a), 0, sin(a))*(2.07 if i % 2 else 1.25) + Vector3.UP*(0.30 if i % 2 else 0.60)
		var cup := []
		for s in range(13):
			cup.append(_p(at + Vector3(cos(TAU*s/12.0)*0.17, 0.07, sin(TAU*s/12.0)*0.17), 0.028))
		Old.limb(gold, cup, 1, 5, Vector3.UP, _plain)
		for s in range(4):
			var c := TAU*(s + 0.5)/4.0
			var claw := Vector3(cos(c), 0, sin(c))
			Old.limb(gold, [_p(at + claw*0.07, 0.02), _p(at + claw*0.22 + Vector3.UP*0.07, 0.022), _p(at + claw*0.19 + Vector3.UP*0.24, 0.008)], 3, 4, Vector3.UP, _plain)
	_piece(gold, skins["pale"]).name = "Seats"
	# What hung over it all, and now lies on its side among the seats.
	var heart := Node3D.new()
	add_child(heart)
	var b := Shapes.new()
	Old.crystal(b, [Vector4(0, 0, -1.15, 0.05), Vector4(0, 0, 0.1, 0.42), Vector4(0, 0, 1.5, 0.05)])
	skins["core"] = Old._skin(Old.SET, {"depth":1.0, "lit":0.02})
	_piece(b, skins["core"], heart)
	floats.append([heart, Transform3D(Basis(Vector3.UP, 0.7)*Basis(Vector3.RIGHT, 0.12), Vector3(0.1, 1.0, 0)), 2.9, 0.35])

# ---- What one people left in the other's house.

func _guest(at: Vector3) -> void:
	var b := Shapes.new()
	var low := _low(at)
	if grown:       # a pale crystal, and a ring that grew round it
		var node := Node3D.new()
		add_child(node)
		node.transform = Transform3D(Basis(Vector3.RIGHT, -PI*0.5), at + Vector3.UP*(low - at.y + 1.15))
		Old.crystal(b, [Vector4(0, 0, -1.2, 0.05), Vector4(0, 0, 0.0, 0.40), Vector4(0, 0, 1.25, 0.05)])
		_piece(b, skins["clear"], node)
		var ring := Shapes.new()
		for k in range(3):
			var a := TAU*k/3.0
			var out := Vector3(cos(a), 0, sin(a))
			var turn := Vector3(cos(a + 1.3), 0, sin(a + 1.3))
			var foot := at + Vector3.UP*(low - at.y)
			Old.limb(ring, [_p(foot + out*0.95 - Vector3.UP*0.4, 0.26), _p(foot + out*0.80 + Vector3.UP*0.35, 0.21), _p(foot + (out + turn).normalized()*0.50 + Vector3.UP*0.85, 0.15), _p(foot + turn*0.43 + Vector3.UP*1.25, 0.06)], 8, 12, Vector3.UP, func(a_, t): return Old.grown_cut(a_, t, 7.0, 2.0))
		_piece(ring, skins["dark"])
	else:           # a dark rib, grown up against the bow that is cracked
		var out := Vector3(at.x, 0, at.z).normalized()
		var side := out.cross(Vector3.UP)
		var foot := at + Vector3.UP*(low - at.y)
		Old.limb(b, [_p(foot - Vector3.UP*0.9, 0.46), _p(foot + Vector3.UP*1.1 + out*0.2, 0.40), _p(foot + Vector3.UP*3.2 + out*1.3, 0.34), _p(foot + Vector3.UP*5.0 + out*2.6, 0.28)], 9, 16, side, func(a, t): return Old.grown_cut(a, t, 9.0, 2.6))
		for k in range(4):       # fingers round the bow
			var h := 4.3 + 0.45*k
			var grip := foot + Vector3.UP*h + out*(2.15 + 0.1*k)
			var way := 1.0 if k % 2 else -1.0
			Old.limb(b, [_p(grip, 0.20), _p(grip + side*way*1.0 + out*0.5, 0.17), _p(grip + side*way*1.95 + out*1.1, 0.13), _p(grip + side*way*1.55 + out*1.75, 0.04)], 6, 9, Vector3.UP, func(a, t): return Old.grown_cut(a, t, 4.0, 2.0))
		for k in range(3):
			var a := TAU*k/3.0
			var to := foot + Vector3(cos(a), 0, sin(a))*1.3
			to.y = _low(to) - 0.2
			Old.limb(b, [_p(foot + Vector3.UP*0.7, 0.22), _p(foot.lerp(to, 0.6) + Vector3.UP*0.3, 0.19), _p(to, 0.05)], 4, 8, Vector3.UP, func(a_, t): return Old.grown_cut(a_, t, 3.0, 1.0))
		_piece(b, skins["dark"])

# ---- The three ends, and what runs to them.

func _end(at: Vector3) -> void:
	var n := ends.size()
	var out := Vector3(at.x, 0, at.z).normalized()
	var side := out.cross(Vector3.UP)
	var far := Vector2(at.x, at.z).length()
	var path := []
	var line := PackedVector3Array()
	var steps := 12
	for i in range(steps + 1):
		var t := float(i)/steps
		var p := out*lerpf(3.0, far, t) + side*(0.75 if grown else 0.0)*sin(t*9.0 + n*2.0)*sin(PI*t)
		p.y = _low(p)
		path.append(_p(p + Vector3.UP*(0.10 if grown else 0.0), lerpf(0.42, 0.24, t) if grown else 0.07))
		if i > 0 or not grown:
			line.append(p + Vector3.UP*(0.10 + lerpf(0.42, 0.24, t)*0.90 if grown else 0.10))
	var b := Shapes.new()
	if grown:
		Old.limb(b, path, 4, 10, Vector3.UP, func(a, t): return Old.grown_cut(a, t, 24.0, 5.0))
		_piece(b, skins["dark"])
	else:
		Old.limb(b, path, 2, 5, Vector3.UP, _plain)
		_piece(b, skins["pale"])
	var thread := Shapes.new()
	var thin := PackedFloat32Array()
	thin.resize(line.size())
	thin.fill(0.035 if grown else 0.05)
	thread.tube(line, thin, 5)
	_piece(thread, vein).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var skin: ShaderMaterial
	var body: MeshInstance3D
	var c := Shapes.new()
	if grown:
		skin = Old._skin(HEART)
		_turned(c, 18, 30, func(t): return Shapes.round_(t, 0.78, 1.35))
		for i in range(c.at.size()):      # three backs, as all of theirs have
			var p: Vector3 = c.at[i]
			var k := 1.0 + 0.16*cos(3.0*atan2(p.z, p.x))
			c.at[i] = Vector3(p.x*k, p.y, p.z*k)
		body = _piece(c, skin)
		body.position = Vector3(at.x, _low(at) - 0.15, at.z)
		var hold := Shapes.new()
		for k in range(3):
			var a := TAU*(k + 0.5)/3.0
			var way := Vector3(cos(a), 0, sin(a))
			Old.limb(hold, [_p(body.position + way*1.15 - Vector3.UP*0.3, 0.20), _p(body.position + way*1.0 + Vector3.UP*0.6, 0.17), _p(body.position + way*0.62 + Vector3.UP*1.35, 0.05)], 6, 9, Vector3.UP, func(a_, t): return Old.grown_cut(a_, t, 5.0, 1.0))
		_piece(hold, skins["dark"])
	else:
		skin = Old._skin(Old.SET, {"depth":1.0, "lit":0.0})
		Old.crystal(c, [Vector4(0, 0, -0.5, 0.05), Vector4(0, 0, 0.6, 0.46), Vector4(0, 0, 2.3, 0.05)])
		body = _piece(c, skin)
		body.transform = Transform3D(Basis(Vector3(cos(n*2.0), 0, sin(n*2.0)), 0.10)*Basis(Vector3.RIGHT, -PI*0.5), Vector3(at.x, _low(at) + 0.1, at.z))
		var foot := Shapes.new()
		for k in range(4):
			var a := TAU*(k + 0.5)/4.0
			var way := Vector3(cos(a), 0, sin(a))
			var from := Vector3(at.x, _low(at), at.z)
			Old.limb(foot, [_p(from + way*0.85 - Vector3.UP*0.1, 0.04), _p(from + way*0.72 + Vector3.UP*0.35, 0.05), _p(from + way*0.55 + Vector3.UP*0.75, 0.02)], 5, 5, Vector3.UP, _plain)
		_piece(foot, skins["pale"])
	ends.append([body, _light(self, WARM if grown else COLD, 9.0, Vector3(at.x, _low(at) + 1.3, at.z) - out*1.6), skin])

func tap() -> void:
	flash = 1.0
	tapped = true

## now: what get_new_worlds says of this house.
func follow(now: Dictionary, loud: bool, delta: float) -> void:
	clock += delta
	flash = maxf(0.0, flash - delta*5.0)
	var goal := 1.0 if now["answered"] else 0.0
	wake = goal if wake < 0.0 else move_toward(wake, goal, delta*0.22)
	var slow := smoothstep(0.0, 1.0, wake)
	var breath := slow*(0.82 + 0.18*sin(clock*1.3))
	var on: bool = now["on"]
	for i in range(ends.size()):
		var mine: bool = i == int(now["alive"])
		var lit := 1.0 if mine and on else 0.0
		var shown: float = ends[i][1].get_meta("shown", 0.0)
		shown = maxf(lit, shown - delta*6.0)
		ends[i][1].set_meta("shown", shown)
		ends[i][1].light_energy = 3.0*shown + 1.1*breath
		if grown:
			ends[i][2].set_shader_parameter("beat", maxf(shown, 0.30*breath))
			ends[i][2].set_shader_parameter("alive", 1.0 if mine else breath)
		else:
			ends[i][2].set_shader_parameter("lit", maxf(shown*1.3, maxf(0.06 if mine else 0.0, 0.45*breath)))
	for f in floats:
		var bob := 0.10*sin(clock*float(f[3]) + float(f[2]))*slow
		var lies: Transform3D = f[1]
		var risen := Transform3D(Basis.IDENTITY if f[0] != floats[-1][0] else Basis(Vector3.UP, clock*0.25)*Basis(Vector3.RIGHT, -PI*0.5), lies.origin + Vector3.UP*(float(f[2]) + bob))
		f[0].transform = lies.interpolate_with(risen, slow)
	if grown:
		skins["dark"].set_shader_parameter("warm", 1.7*breath)
		skins["dark"].set_shader_parameter("clock", fposmod(clock, 3600.0))
		skins["skin"].set_shader_parameter("warm", breath)
	else:
		skins["core"].set_shader_parameter("lit", 0.02 + 0.85*breath)
		skins["clear"].set_shader_parameter("lit", 0.04 + 0.3*breath)
	vein.set_shader_parameter("wake", slow)
	vein.set_shader_parameter("clock", fposmod(clock, 3600.0))
	inside.light_energy = (2.6 if grown else 3.2)*breath
	if loud and (tapped or on and not beat_was):
		voice.pitch_scale = (1.35 if grown else 0.75) if tapped else 1.0
		voice.volume_db = -5.0
		voice.play()
	tapped = false
	beat_was = on
