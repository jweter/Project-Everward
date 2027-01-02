extends Node3D
## The two old ships above the great rock (docs/OLD_WRECKS_MK1.md). What is solid of them is
## native's, limb by limb; this gives the limbs their skin, and the two records their beat.
## Stands in flight axes: x ahead, y left, z up, with the middle of the two at 0.
const Shapes := preload("res://earned_eye/living_shapes.gd")
const SpaceRock := preload("res://earned_eye/space_rock.gd")
const Sounds := preload("res://earned_eye/living_sounds.gd")
const SEEN_M := 1400.0           # from farther off they are not drawn
const LAMP_M := 150.0            # from here the ship's lamp helps
const BEAT_S := 0.55
const REST_S := 2.6              # longer than a beat, so the number can be heard

const AGED := "shader_type spatial;\n%s\n" % "render_mode diffuse_burley, specular_schlick_ggx;" + SpaceRock.NOISE + """
varying vec3 at;
varying vec3 out_way;
void vertex() { at = VERTEX; out_way = NORMAL; }
"""
## Grown metal: rings like a tree's, pores between them, and a skin that catches the light along its ridges.
const GROWN := AGED + """
const float SLAT = 0.85;         // metres from one slat to the next
uniform float worn = 0.0;        // rubbed bright by all who went through
uniform float warm = 0.0;        // what still beats, seen through the thin places near it
uniform vec3 heart = vec3(0.0);
void fragment() {
	float far = length(VERTEX), near = 1.0 - smoothstep(60.0, 260.0, far);
	vec4 broad = noise(at*0.23), lump = noise(at*1.1 + 4.0), fine = noise(at*6.5 + 9.0), dust = noise(at*26.0);
	// Smooth backs of old metal, and between them open slats with the dark behind.
	float back = smoothstep(0.34, 0.56, COLOR.g + 0.10*(lump.x - 0.5));
	float metre = UV.y*COLOR.b*400.0/SLAT + 0.25*broad.x;
	float wave = 0.5 + 0.5*cos(metre*6.2832);
	float seen = clamp(1.0 - fwidth(metre)*1.6, 0.0, 1.0);      // too fine from afar: an even dark
	float slat = mix(0.45, smoothstep(0.30, 0.62, wave), seen)*(1.0 - back);
	float gap = (1.0 - mix(0.45, smoothstep(0.22, 0.5, wave), seen))*(1.0 - back);
	float seam = smoothstep(0.96, 1.0, 0.5 + 0.5*cos(metre*6.2832/7.0 + 3.0*lump.x))*back*near;
	float pore = smoothstep(0.74, 0.88, fine.x)*back;
	vec3 c = mix(vec3(0.022, 0.024, 0.030), vec3(0.082, 0.086, 0.098), back*(0.35 + 0.65*broad.x));
	c = mix(c, vec3(0.125, 0.130, 0.145), smoothstep(0.50, 0.9, lump.x)*0.6*back);
	c *= (1.0 - 0.94*gap)*(1.0 - 0.6*seam)*(1.0 - 0.6*pore*near);
	// Dust has settled for a very long time.
	c = mix(c, vec3(0.085, 0.083, 0.082), smoothstep(0.5, 0.85, dust.x)*0.16*near*(1.0 - gap));
	c = mix(c, vec3(0.21, 0.207, 0.203)*(0.75 + 0.5*lump.x), worn*(1.0 - 0.5*pore));
	float glow = warm*exp(-distance(at, heart)*0.30)*(0.05 + 0.40*gap);
	ALBEDO = c;
	METALLIC = 0.72*(1.0 - gap);
	ROUGHNESS = clamp(0.20 - 0.06*worn + 0.24*fine.x + 0.16*lump.x + 0.4*gap, 0.1, 1.0);
	SPECULAR = 0.5*(1.0 - gap);
	EMISSION = vec3(1.0, 0.33, 0.07)*glow*2.6;
	vec3 bend = lump.yzw*0.07 + fine.yzw*0.09*near + dust.yzw*0.03*near;
	// Each slat is round: lean the surface along the limb, whichever way that lies in the eye.
	vec3 along = cross(dFdy(VERTEX), NORMAL)*dFdx(metre) + cross(NORMAL, dFdx(VERTEX))*dFdy(metre);
	along *= sign(dot(cross(dFdx(VERTEX), dFdy(VERTEX)), NORMAL))/max(length(along), 1e-6);
	NORMAL = normalize((VIEW_MATRIX*vec4(normalize(out_way - bend), 0.0)).xyz - along*sin(metre*6.2832)*0.8*seen*(1.0 - back));
	RIM = 0.30*back; RIM_TINT = 0.3;
}
"""
## Set crystal: milk and pearl outside, deep inside, and gold along the edges.
const SET := AGED + """
uniform float lit = 0.0;
uniform float depth = 0.0;       // 0 the pale bows, 1 clear crystal
uniform float stars = 1.0;
void fragment() {
	vec3 n = normalize(out_way);
	float face = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), rim = pow(1.0 - face, 3.0);
	float near = 1.0 - smoothstep(40.0, 200.0, length(VERTEX));
	vec4 cloud = noise(at*0.16 + n*0.8), vein = noise(at*0.7 + cloud.xyz), pit = noise(at*9.0);
	// Cut in long three-cornered faces, each a little turned from the next.
	vec2 g = vec2(UV.x*12.0, UV.y*COLOR.b*400.0/3.6);
	g.x += 0.5*g.y;
	vec2 cell = floor(g), in_cell = fract(g);
	float half_ = step(1.0, in_cell.x + in_cell.y);
	vec3 turn = vec3(hash(vec3(cell, half_)), hash(vec3(cell, half_ + 7.0)), hash(vec3(cell, half_ + 13.0))) - 0.5;
	turn *= step(0.001, COLOR.b)*(1.0 - depth);
	float edge = min(min(in_cell.x, in_cell.y), abs(in_cell.x + in_cell.y - 1.0));
	float line = smoothstep(0.05, 0.0, edge)*clamp(1.0 - fwidth(g.y)*2.0, 0.0, 1.0)*step(0.001, COLOR.b)*(1.0 - depth);
	// Thin layers: the colour turns with the angle.
	vec3 film = 0.5 + 0.5*cos(6.2832*(vec3(0.0, 0.33, 0.62) + 1.1*face + 0.5*cloud.x + 0.9*turn.x));
	vec3 pearl = mix(vec3(0.50, 0.53, 0.62), vec3(0.80, 0.80, 0.84), cloud.x + 0.5*turn.y)*mix(vec3(1.0), film, 0.26);
	pearl = mix(pearl, vec3(0.95), line*0.5);
	vec3 clear = mix(vec3(0.05, 0.17, 0.21), vec3(0.34, 0.62, 0.66), clamp(0.5*n.z + 0.35 + 0.3*n.x + rim*0.5, 0.0, 1.0))*mix(vec3(1.0), film, 0.30);
	float gold = COLOR.r*(1.0 - 0.35*smoothstep(0.5, 0.8, vein.x)*near);
	vec3 c = mix(pearl, clear, depth);
	c *= 1.0 - 0.22*smoothstep(0.76, 0.82, pit.x)*near*(1.0 - gold);      // dust has pitted it
	float crack = smoothstep(0.014, 0.0, abs(vein.x - 0.5))*smoothstep(0.5, 0.7, cloud.x);
	c = mix(c, c*0.5, crack*0.6*near);
	ALBEDO = mix(c, vec3(0.72, 0.47, 0.17), gold);
	METALLIC = gold*0.9;
	ROUGHNESS = mix(mix(0.24, 0.10, depth) + 0.12*pit.x, 0.30, gold);
	SPECULAR = 0.65;
	CLEARCOAT = 0.7*(1.0 - gold); CLEARCOAT_ROUGHNESS = 0.08;
	float inner = pow(face, 2.0)*(0.55 + 0.45*vein.x);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX*vec4(turn, 0.0)).xyz*0.42*(1.0 - gold));
	EMISSION = vec3(0.30, 0.78, 1.0)*lit*depth*inner*3.2 + vec3(0.5, 0.72, 0.9)*rim*mix(0.020, 0.045, depth)*stars + film*rim*0.02;
}
"""

var host: Node
var info := {}                   # get_old_wrecks
var skins := {}
var heart_light: OmniLight3D
var core_light: OmniLight3D
var heart: MeshInstance3D
var lamp: SpotLight3D
var knot: Array = []
var clock := 0.0
var flash := 0.0                 # the player's lamp: 1 just lit
var voices := {}
var beat_was := {"heart":false, "core":false}

static func _skin(code: String, values := {}) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = code
	var m := ShaderMaterial.new()
	m.shader = shader
	for key in values:
		m.set_shader_parameter(key, values[key])
	return m

## A smooth way through the points of a limb: [places, thicknesses, 0..1 along].
static func way_through(points: Array, steps: int) -> Array:
	var path := PackedVector3Array()
	var thick := PackedFloat32Array()
	var last := points.size() - 1
	for i in range(last):
		for s in range(steps + (1 if i == last - 1 else 0)):
			var u := float(s)/steps
			var p: Vector4 = points[i].cubic_interpolate(points[i + 1], points[maxi(i - 1, 0)], points[mini(i + 2, last)], u)
			path.append(Vector3(p.x, p.y, p.z))
			thick.append(maxf(lerpf(points[i].w, points[i + 1].w, smoothstep(0.0, 1.0, u)), 0.04))
	return [path, thick]

## A limb with a cross-section of its own. cut gives, for an angle and a share of the way, how far
## the surface stands out as a share of the thickness, and the colour channels (gold, ridge, rings).
static func limb(b: RefCounted, points: Array, steps: int, sides: int, up: Vector3, cut: Callable) -> void:
	var way := way_through(points, steps)
	var path: PackedVector3Array = way[0]
	var thick: PackedFloat32Array = way[1]
	var n := path.size()
	var long := 0.0
	for i in range(1, n):
		long += path[i].distance_to(path[i - 1])
	var ring: Array[PackedVector3Array] = []
	var shade: Array[PackedColorArray] = []
	for i in range(n):
		var along := (path[mini(i + 1, n - 1)] - path[maxi(i - 1, 0)]).normalized()
		var across := up.cross(along)
		across = across.normalized() if across.length() > 0.05 else along.cross(Vector3.RIGHT).normalized()
		var over := along.cross(across)
		var at := PackedVector3Array()
		var tint := PackedColorArray()
		for s in range(sides + 1):
			var a := TAU*(s % sides)/sides
			var c: Array = cut.call(a, float(i)/(n - 1))
			at.append(path[i] + (across*cos(a)*float(c[0].x) + over*sin(a)*float(c[0].y))*thick[i])
			tint.append(Color(c[1], c[2], long/400.0, 1.0))
		ring.append(at)
		shade.append(tint)
	var first: int = b.at.size()
	for i in range(n):
		for s in range(sides + 1):
			var round := ring[i][(s + 1) % sides] - ring[i][(s + sides - 1) % sides]
			var ahead := ring[mini(i + 1, n - 1)][s] - ring[maxi(i - 1, 0)][s]
			b.point(ring[i][s], round.cross(ahead), Vector2(float(s)/sides, float(i)/(n - 1)), Vector2.ZERO, shade[i][s])
	for i in range(n - 1):
		for s in range(sides):
			var p: int = first + i*(sides + 1) + s
			b.quad(p, p + sides + 1, p + 1, p + sides + 2)
	for end in [0, n - 1]:          # closed at both ends
		var middle: int = b.point(path[end], (path[end] - path[1 if end == 0 else n - 2]), Vector2(0.5, float(end)/(n - 1)), Vector2.ZERO, shade[end][0])
		for s in range(sides):
			var p: int = first + end*(sides + 1) + s
			b.index.append_array(PackedInt32Array([middle, p, p + 1] if end == 0 else [middle, p + 1, p]))

## Two points and a waist of six flat sides, each face its own.
static func crystal(b: RefCounted, points: Array) -> void:
	var low := Vector3(points[0].x, points[0].y, points[0].z)
	var mid := Vector3(points[1].x, points[1].y, points[1].z)
	var top := Vector3(points[2].x, points[2].y, points[2].z)
	var r: float = points[1].w
	var belt: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	for k in range(2):
		for s in range(6):
			var a := TAU*(s + 0.5)/6.0
			belt[k].append(mid + (low if k == 0 else top).lerp(mid, 0.86) - mid + Vector3(cos(a), sin(a), 0)*r*0.96)
	for s in range(6):
		var t := (s + 1) % 6
		for face in [[low, belt[0][t], belt[0][s]], [top, belt[1][s], belt[1][t]], [belt[0][s], belt[0][t], belt[1][t]], [belt[0][s], belt[1][t], belt[1][s]]]:
			var n: Vector3 = (face[1] - face[0]).cross(face[2] - face[0]).normalized()
			if n.dot((face[0] + face[1] + face[2])/3.0 - mid) < 0.0:
				n = -n
				face = [face[0], face[2], face[1]]
			for p in [0, 2, 1]:
				b.index.append(b.point(face[p], n, Vector2.ZERO, Vector2.ZERO, Color(0, 0.5, 0, 1)))

## Three smooth backs run the length of everything grown; the valleys between them are open slats.
static func grown_cut(a: float, t: float, ribs: float, twist: float, flat := Vector2.ONE) -> Array:
	var lobe := pow(0.5 + 0.5*cos(3.0*a + twist*t), 1.6)
	var rib := pow(absf(sin(PI*ribs*t)), 0.55)
	var out := (0.60 + 0.40*lobe)*(0.93 + 0.07*rib)
	return [flat*out, 0.0, lobe]

func _piece(b: RefCounted, skin: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = b.mesh()
	node.material_override = skin
	add_child(node)
	return node

func build(eye: Node) -> void:
	name = "OldWrecks"
	host = eye
	var dark := Shapes.new()
	var pale := Shapes.new()
	var clear := Shapes.new()
	var core := Shapes.new()
	var gold := Shapes.new()
	for l in host.sim.get_wreck_limbs():
		var points: Array = l["points"]
		match String(l["kind"]):
			"crown":
				limb(dark, points, 12, 30, Vector3.BACK, func(a, t): return grown_cut(a, t, 2.0, 0.0, Vector2(1.0, lerpf(0.34, 0.85, t))))
			"spine":
				limb(dark, points, 26, 36, Vector3.BACK, func(a, t): return grown_cut(a, t, 9.0, 4.2))
			"bow":
				limb(dark, points, 18, 24, Vector3(0, points[2].y - 2.0, points[2].z).normalized(), func(a, t): return grown_cut(a, t, 1.0*points.size(), 3.4))
			"sinew":
				limb(dark, points, 7, 10, Vector3.RIGHT, func(a, t): return grown_cut(a, t, 3.0, 3.0))
			"arc":
				# A lens in cross-section, its two edges shod in gold.
				limb(pale, points, 14, 28, _middle_of(points), func(a, t):
					var edge := pow(absf(sin(a)), 14.0)
					var thin := lerpf(0.12, 1.0, pow(sin(PI*clampf(t, 0.0, 1.0)), 0.6))      # drawn out to a point at both ends
					return [Vector2(0.34*(1.0 - 0.3*edge), 1.0)*thin, smoothstep(0.6, 0.85, edge), 0.0])
				_wire(gold, points)
			"ring":
				limb(gold, points, 8, 10, Vector3.BACK, func(_a, _t): return [Vector2.ONE, 1.0, 0.0])
			"knot":
				knot = points      # drawn strand by strand in _dress
			"core":
				crystal(core, points)
			_:
				crystal(clear, points)
	_dress(dark, gold, clear)
	skins = {"dark":_skin(GROWN), "pale":_skin(SET), "gold":_skin(SET), "clear":_skin(SET, {"depth":1.0, "lit":0.05}), "core":_skin(SET, {"depth":1.0})}
	_piece(dark, skins["dark"]).name = "Grown"
	_piece(pale, skins["pale"]).name = "Pale"
	_piece(gold, skins["gold"]).name = "Gold"
	_piece(clear, skins["clear"]).name = "Clear"
	_piece(core, skins["core"]).name = "Core"
	_flakes()
	heart_light = _glow(Color(1.0, 0.42, 0.14), 26.0)
	core_light = _glow(Color(0.45, 0.80, 1.0), 42.0)
	core_light.position = Vector3(44, 0, -8)
	lamp = SpotLight3D.new()
	lamp.light_color = Color(1.0, 0.96, 0.90)
	lamp.spot_range = LAMP_M + 30.0
	lamp.spot_angle = 26.0
	lamp.spot_attenuation = 0.5
	lamp.spot_angle_attenuation = 0.7
	lamp.shadow_enabled = true
	add_child(lamp)
	for who in beat_was:
		voices[who] = AudioStreamPlayer.new()
		add_child(voices[who])
	voices["heart"].stream = Sounds.tone(58.0, -0.25, 0.35, 0.34)
	voices["core"].stream = Sounds.tone(1174.0, 0.01, 0.0, 0.50)

## Away from the middle of the bow it is part of, so that its edges lie along it.
static func _middle_of(points: Array) -> Vector3:
	var a := Vector3(points[0].x, points[0].y, points[0].z)
	var b := Vector3(points[2].x, points[2].y, points[2].z)
	var c := Vector3(points[4].x, points[4].y, points[4].z)
	return (b - a).cross(c - a).normalized()

func _glow(tint: Color, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = tint
	light.omni_range = reach
	light.omni_attenuation = 1.2
	add_child(light)
	return light

func _spot(id: String) -> Vector3:
	for t in info["traces"]:
		if t["id"] == id:
			return (t["at_m"] as Vector3) - (info["middle_m"] as Vector3)
	return Vector3.ZERO

## What is only to be looked at: the worn door, the torn place with the heart in it, the loops to hold on to, and the knot.
func _dress(dark: RefCounted, gold: RefCounted, clear: RefCounted) -> void:
	info = host.sim.get_old_wrecks()
	var down := Vector3(0, 0, -1)
	# The door: a lip worn down in three places round a dark hole.
	var door := _spot("door")
	var lip := Shapes.new()
	_loop(lip, door + down*0.15, 1.75, 0.42, 48, func(a): return 1.0 - 0.34*pow(0.5 + 0.5*cos(3.0*a), 3.0), func(a): return 1.0 - 0.45*pow(0.5 + 0.5*cos(3.0*a), 3.0))
	_piece(lip, _skin(GROWN, {"worn":1.0})).name = "Lip"
	var hole := StandardMaterial3D.new()
	hole.albedo_color = Color(0.004, 0.004, 0.005)
	hole.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_disc(door + down*0.22, 1.62, hole)
	# The torn place: the skin stands open in tongues round what beats.
	var h := _spot("heart")
	for i in range(9):
		var a := TAU*(i + 0.35*sin(i*2.7))/9.0
		var out := Vector3(cos(a), sin(a), 0)
		var tall := 1.6 + 0.9*absf(sin(i*1.9))
		limb(dark, [_p(h + out*1.7 - down*0.9, 0.62), _p(h + out*2.1 + down*0.5, 0.46), _p(h + out*(2.5 + 0.2*tall) + down*tall, 0.07)], 6, 9, Vector3(-sin(a), cos(a), 0), func(x, t): return grown_cut(x, t, 2.0, 1.0, Vector2(1.0, 0.55)))
	_disc(h + down*0.05, 1.9, hole)
	heart = MeshInstance3D.new()
	var b := Shapes.new()
	b.turned(18, 30, func(t): return Shapes.round_(t, 1.0, 1.15))
	heart.mesh = b.mesh()
	heart.position = h + down*0.45
	heart.material_override = _skin(AGED + """
uniform float beat = 0.0;
void fragment() {
	vec4 a = noise(at*2.1), b = noise(at*5.5 + a.xyz);
	float vein = smoothstep(0.10, 0.0, abs(a.x - 0.5)) + 0.6*smoothstep(0.07, 0.0, abs(b.x - 0.5));
	ALBEDO = mix(vec3(0.045, 0.020, 0.016), vec3(0.16, 0.06, 0.03), b.x);
	ROUGHNESS = 0.32; METALLIC = 0.2;
	EMISSION = vec3(1.0, 0.34, 0.07)*(vein*(0.35 + 5.0*beat) + 0.5*beat);
	NORMAL = normalize((VIEW_MATRIX*vec4(normalize(out_way - a.yzw*0.18 - b.yzw*0.12), 0.0)).xyz);
}
""")
	add_child(heart)
	# Loops of gold, in fours, on every face of the empty room.
	var room := _spot("room") + Vector3(0, 0, 5)
	for s in range(6):
		var a := TAU*s/6.0
		var out := Vector3(cos(a), sin(a), 0)
		var side := Vector3(-sin(a), cos(a), 0)
		for k in range(4):
			var at := room + out*3.05 + side*(0.55 if k % 2 else -0.55) + Vector3(0, 0, -1.2 if k < 2 else -2.4) - out*(0.32 if k < 2 else 0.95)
			limb(gold, [_p(at - side*0.28, 0.06), _p(at - side*0.20 + out*0.42, 0.06), _p(at + side*0.20 + out*0.42, 0.06), _p(at + side*0.28, 0.06)], 5, 6, Vector3.BACK, func(_a, _t): return [Vector2.ONE, 1.0, 0.0])
	# Two fine rings still hang round the light in the middle.
	for k in range(2):
		var path := []
		for i in range(37):
			var a := TAU*i/36.0
			path.append(_p(Vector3(44, 0, 8) + Basis(Vector3.RIGHT, 0.5 if k else -0.35)*Vector3(cos(a), sin(a), 0)*(6.0 + 1.1*k), 0.07))
		limb(gold, path, 2, 5, Vector3.BACK, func(_a, _t): return [Vector2.ONE, 1.0, 0.0])
	# The knot: dark growth wound eleven times round the broken bow, and gold that runs into it.
	for strand in range(3):
		var path := []
		for i in range(45):
			var t := i/44.0
			var s := t*4.0
			var k := mini(int(s), 3)
			var here: Vector4 = knot[k].lerp(knot[k + 1], s - k)
			var step: Vector4 = knot[k + 1] - knot[k]
			var along := Vector3(here.x, here.y, here.z)
			var ahead := Vector3(step.x, step.y, step.z).normalized()
			var side := Vector3.UP
			var over := ahead.cross(side)
			var a := TAU*(t*3.67 + strand/3.0)
			var far := 1.15 + 1.55*sin(PI*t)
			path.append(_p(along + (side*cos(a)*0.75 + over*sin(a))*far, 0.18 + 0.50*sin(PI*t)))
		limb(dark, path, 3, 10, Vector3.UP, func(x, t): return grown_cut(x, t, 30.0, 9.0))
	for i in range(7):
		var a := PI + PI*(i + 0.5)/7.0
		var path := []
		for k in range(6):
			var t := k/5.0
			var wave := a + 0.35*sin(t*5.0 + i)
			path.append(_p(Vector3(11.0 - 9.0*t, 0.5 + cos(wave)*(3.05 - 0.45*t), 3.0 - 0.8*t + sin(wave)*(3.05 - 0.45*t)), 0.085*(1.0 - 0.75*t)))
		limb(gold, path, 6, 6, Vector3.BACK, func(_a, _t): return [Vector2.ONE, 1.0, 0.0])

## A thread of gold that runs beside a bow, a little outside it.
func _wire(gold: RefCounted, points: Array) -> void:
	var middle := Vector3(44, 0, 8)
	var path := []
	for i in range(points.size()):
		var at := Vector3(points[i].x, points[i].y, points[i].z)
		path.append(_p(at + (at - middle).normalized()*lerpf(0.5, points[i].w + 0.9, sin(PI*i/(points.size() - 1.0))), 0.07))
	limb(gold, path, 10, 5, _middle_of(points), func(_a, _t): return [Vector2.ONE, 1.0, 0.0])

static func _p(at: Vector3, thick: float) -> Vector4:
	return Vector4(at.x, at.y, at.z, thick)

## A lip round a hole that looks down: wide and thick as the angle says.
func _loop(b: RefCounted, at: Vector3, wide: float, thick: float, n: int, out: Callable, fat: Callable) -> void:
	var path := []
	for i in range(n + 1):
		var a := TAU*i/n
		path.append(_p(at + Vector3(cos(a), sin(a), 0)*wide*float(out.call(a)), thick*float(fat.call(a))))
	limb(b, path, 1, 12, Vector3.BACK, func(_a, _t): return [Vector2.ONE, 0.0, 0.8])

func _disc(at: Vector3, wide: float, skin: Material) -> void:
	var node := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = wide
	disc.bottom_radius = wide
	disc.height = 0.06
	node.mesh = disc
	node.material_override = skin
	node.transform = Transform3D(Basis(Vector3.RIGHT, PI*0.5), at)
	add_child(node)

## What came off both, and never left: nothing out here pulls it away.
func _flakes() -> void:
	for side in range(2):
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		var b := Shapes.new()
		if side == 0:
			limb(b, [Vector4(-1, 0, 0, 0.1), Vector4(-0.2, 0.15, 0, 0.5), Vector4(0.5, 0.1, 0.1, 0.35), Vector4(1, -0.2, 0, 0.05)], 2, 7, Vector3.BACK, func(a, t): return grown_cut(a, t, 2.0, 1.0, Vector2(1, 0.5)))
		else:
			crystal(b, [Vector4(0, 0, -1.3, 0.1), Vector4(0, 0, 0.15, 0.42), Vector4(0, 0, 1, 0.1)])
		many.mesh = b.mesh()
		many.instance_count = 170
		var rng := RandomNumberGenerator.new()
		rng.seed = 90 + side
		for i in range(many.instance_count):
			# Thickest over the two shot places, and never between an eye below and what it came to see.
			var spot := (Vector3(-36, 0, 14) if side == 0 else Vector3(20, 0, 20)) + Vector3(rng.randfn(0, 15), rng.randfn(0, 11), absf(rng.randfn(0, 11)))
			var size := 0.12 + 0.9*pow(rng.randf(), 5.0)
			many.set_instance_transform(i, Transform3D(Basis(Quaternion(Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized(), rng.randf()*TAU)).scaled(Vector3.ONE*size), spot))
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.material_override = skins["dark"] if side == 0 else skins["pale"]
		add_child(node)

## How bright a record is now: so many beats, then a rest. Answered, it breathes.
static func pulse(t: float, beats: int, done: bool) -> float:
	if done:
		return 0.55 + 0.25*sin(t*0.9)
	var at := fposmod(t, beats*BEAT_S + REST_S)
	return exp(-fposmod(at, BEAT_S)*7.0)*smoothstep(0.0, 0.03, fposmod(at, BEAT_S)) if at < beats*BEAT_S else 0.0

func lamp_flash() -> void:
	flash = 1.0

## eye: where the ship's lamp is and points, in the world. near: metres to the middle.
func follow(now: Dictionary, eye: Transform3D, near: float, loud: bool, delta: float) -> void:
	info = now
	visible = not info.is_empty() and info["here"] and near < SEEN_M
	if not visible:
		return
	clock += delta
	flash = maxf(0.0, flash - delta*3.2)
	var share := {"heart":0.0, "core":0.0}
	for t in info["traces"]:
		if t["record"]:
			share[t["id"]] = pulse(clock + (1.3 if t["id"] == "core" else 0.0), int(t["beats"]), t["answered"])
			var on: bool = share[t["id"]] > 0.3 and not t["answered"]
			if on and not beat_was[t["id"]] and loud and near < LAMP_M:
				var far: float = eye.origin.distance_to(global_transform*((t["at_m"] as Vector3) - (info["middle_m"] as Vector3)))
				voices[t["id"]].volume_db = -7.0 - minf(far*0.16, 24.0)
				voices[t["id"]].play()
			beat_was[t["id"]] = on
	skins["dark"].set_shader_parameter("heart", _spot("heart"))
	skins["dark"].set_shader_parameter("warm", 0.10 + share["heart"])
	heart.material_override.set_shader_parameter("beat", share["heart"])
	skins["core"].set_shader_parameter("lit", 0.16 + 1.5*share["core"])
	heart_light.position = _spot("heart") + Vector3(0, 0, -3.2)
	heart_light.light_energy = 0.3 + 4.0*share["heart"]
	core_light.light_energy = 0.5 + 5.0*share["core"]
	lamp.visible = near < LAMP_M + 60.0
	lamp.global_transform = eye
	lamp.light_energy = (9.0 + 18.0*flash)*smoothstep(LAMP_M + 60.0, LAMP_M, near)
