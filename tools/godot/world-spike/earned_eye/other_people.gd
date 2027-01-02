extends "res://earned_eye/lost_colony.gd"
## What a people of another sun left on its own world (docs/OTHER_PEOPLES_MK1.md). Nothing here was
## drawn by hand for one of them: native says what body they had, how they spoke, how they built and
## what they counted by, and this makes it out of those few facts. The same facts give the house, the
## likeness of one of them, the slab with their marks, and the sleeper that waits for a greeting.
const INKS := [Color(0.42, 1.0, 0.55), Color(0.78, 0.50, 1.0), Color(1.0, 0.80, 0.30), Color(1.0, 0.42, 0.62), Color(0.55, 1.0, 0.92)]
## Stone, glass, mother-of-pearl or dry thread: one skin with a few numbers in it.
const MADE := AGED_ + """
uniform vec3 tint_a = vec3(0.4);
uniform vec3 tint_b = vec3(0.2);
uniform vec3 dust = vec3(0.4);
uniform vec3 ink = vec3(1.0);
uniform float rough = 0.85;
uniform float metal = 0.0;
uniform float pearl = 0.0;
uniform float dusty = 0.6;
uniform float carved = 0.0;      // cut by hand: pits and grooves
uniform float band = 0.0;         // bands that run round, so many to a metre
uniform float wake = 0.0;
uniform float clock = 0.0;
void fragment() {
	float near = 1.0 - smoothstep(30.0, 140.0, length(VERTEX));
	vec4 a = noise(at*0.55 + 2.0), b = noise(at*2.9 + a.xyz), c = noise(at*12.0);
	vec3 n = normalize(out_way);
	float crack = smoothstep(0.035, 0.0, abs(b.x - 0.5))*smoothstep(0.45, 0.7, a.x)*(1.0 - pearl);
	vec3 col = mix(tint_a, tint_b, clamp(0.25 + 0.9*(a.x - 0.5) + 0.7*(b.x - 0.5) + 0.35*(c.x - 0.5)*near, 0.0, 1.0));
	float ring = band > 0.0 ? 0.5 + 0.5*cos((at.y + 0.10*(a.x - 0.5))*band*6.2832) : 0.5;
	float line = band > 0.0 ? smoothstep(0.93, 1.0, ring) : 0.0;
	float face = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	vec3 sheen = 0.5 + 0.5*cos(6.2832*(vec3(0.0, 0.33, 0.67) + 1.3*face + 0.55*a.x + 0.25*ring));
	col = mix(col, col*(0.55 + 0.9*sheen), pearl);
	float pit = carved*smoothstep(0.56, 0.72, c.x)*(0.4 + 0.6*b.x);
	col *= (1.0 - 0.65*crack)*(1.0 - 0.45*line)*(1.0 - 0.45*pit);
	// Dust lies on whatever looks up, and drifts against the foot of it.
	float lies = dusty*smoothstep(0.35, 0.95, n.y + 0.5*(c.x - 0.5))*(0.55 + 0.45*b.x);
	lies = max(lies, dusty*0.8*smoothstep(0.9, 0.0, at.y + 0.5*b.x));
	col = mix(col, dust*(0.8 + 0.4*c.x), lies);
	ALBEDO = col;
	ROUGHNESS = clamp(mix(rough + 0.25*(c.x - 0.5), 0.95, lies), 0.05, 1.0);
	METALLIC = metal*(1.0 - lies);
	float run = pow(0.5 + 0.5*sin(at.y*2.2 - clock*1.6 + a.x*4.0), 3.0);
	EMISSION = ink*ink*wake*((line*0.9 + crack*0.7)*(0.35 + 0.9*run) + 0.05*pow(1.0 - face, 3.0));
	RIM = 0.25*pearl;
	NORMAL = normalize((VIEW_MATRIX*vec4(normalize(n - a.yzw*0.06 - b.yzw*0.16*(1.0 - 0.7*pearl) - c.yzw*(0.12*rough + 0.20*carved)*near), 0.0)).xyz);
}
"""
const AGED_ := Old.AGED
## A light that stands up out of the house once it is awake, toward the star they point to.
const BEAM := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
uniform vec3 tint;
uniform float wake = 0.0;
void fragment() {
	float side = pow(clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), 3.5);
	ALBEDO = tint*tint*wake*side*0.42*(0.25 + 0.75*UV.y);
}
"""

var now_: Dictionary
var ink := Color.WHITE
var petals: Array[Node3D] = []      # of the sleeper: closed until it is greeted
var bud: ShaderMaterial
var bud_light: OmniLight3D
var organs: ShaderMaterial          # what they spoke with, on their likeness
var open := -1.0
var rng := RandomNumberGenerator.new()
var beam: ShaderMaterial

func begin_kin(kin: Dictionary, looks: Dictionary, height: Callable, detail: String) -> void:
	name = "OtherPeople"
	now_ = kin
	grown = false
	ground = height
	transform = Transform3D(Basis(Vector3.UP, float(kin["turn"])), kin["at"])
	rng.seed = int(kin["seed"])
	ink = INKS[rng.randi() % INKS.size()]
	var fine := 1 if detail == "low" else 2
	var build := String(kin["build"])
	var rock: Vector3 = looks["rock_a"]
	var deep: Vector3 = looks["rock_b"]
	var dust: Vector3 = looks["dust_a"]
	var all := {"ink":Vector3(ink.r, ink.g, ink.b), "dust":dust*0.75}
	match build:
		"laid":      # their own ground, cut and set
			all.merge({"tint_a":rock*0.40, "tint_b":deep*0.17, "rough":0.9, "dusty":0.55, "band":0.0})
		"cast":
			var c := Color.from_hsv(fposmod(ink.h + 0.45, 1.0), 0.60, 0.09)
			all.merge({"tint_a":Vector3(c.r, c.g, c.b), "tint_b":Vector3(c.r, c.g, c.b)*0.25, "rough":0.10, "metal":0.25, "dusty":0.22, "band":0.55})
		"shell":
			all.merge({"tint_a":Vector3(0.26, 0.23, 0.20), "tint_b":Vector3(0.11, 0.08, 0.09), "rough":0.26, "pearl":0.55, "dusty":0.35, "band":1.1})
		_:
			all.merge({"tint_a":Vector3(0.20, 0.17, 0.125), "tint_b":Vector3(0.07, 0.055, 0.042), "rough":0.62, "dusty":0.25, "band":0.8})
	skins["made"] = Old._skin(MADE, all)
	skins["fine"] = Old._skin(MADE, all.merged({"band":0.0, "dusty":0.25}, true))
	skins["figure"] = Old._skin(MADE, all.merged({"band":4.5, "dusty":0.30, "carved":1.0}, true))
	skins["leaf"] = Old._skin(MADE.replace("render_mode ", "render_mode cull_disabled, "), all.merged({"band":0.0, "dusty":0.15}, true))
	organs = Old._skin(MADE, all.merged({"band":0.0, "dusty":0.1, "rough":0.12, "tint_a":Vector3(ink.r, ink.g, ink.b)*0.10, "tint_b":Vector3(0.012, 0.012, 0.016)}, true))
	call("_" + build, int(kin["arms"]), fine)
	_likeness(to_local_(kin["likeness"]), fine)
	_marks(to_local_(kin["marks"]))
	_sleeper(to_local_(kin["caller"]), fine)
	inside = _light(self, ink, 26.0, Vector3(0, 3.2, 0))
	beam = Old._skin(BEAM, {"tint":Vector3(ink.r, ink.g, ink.b)})
	var shaft := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 1.6
	tube.bottom_radius = 0.10
	tube.height = 420.0
	tube.cap_top = false
	tube.cap_bottom = false
	tube.radial_segments = 20
	shaft.mesh = tube
	shaft.material_override = beam
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shaft.transform = Transform3D(Basis(Vector3(cos(rng.randf()*TAU), 0, 0.4).normalized(), 0.22), Vector3.ZERO)
	shaft.position = shaft.basis.y*210.0 + Vector3.UP*{"laid":5.0, "spun":12.3, "cast":8.6, "shell":7.2}[build]
	shaft.name = "Beam"
	add_child(shaft)
	voice = AudioStreamPlayer.new()
	voice.stream = {"knock":Sounds.tone(84.0, -0.30, 0.5, 0.30), "light":Sounds.tone(988.0, 0.02, 0.0, 0.34), "hum":Sounds.tone(174.0, 0.05, 0.05, 0.40)}[kin["way"]]
	add_child(voice)

## One stone with its edges worn off.
func _block(b: RefCounted, middle: Vector3, turn: Basis, size: Vector3) -> void:
	var h := size*0.5
	var w := minf(minf(h.x, h.y), h.z)*0.22
	for axis in range(3):
		for side: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = side
			var u := Vector3.ZERO
			var v := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			v[(axis + 2) % 3] = 1.0
			var first: int = b.at.size()
			# The flat of it, and a rim that leans away: the rims of six sides meet in the worn edges.
			for ring in range(2):
				for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					var p := n*(h[axis] - (w if ring else 0.0)) + u*c.x*(h[(axis + 1) % 3] - (0.0 if ring else w)) + v*c.y*(h[(axis + 2) % 3] - (0.0 if ring else w))
					if ring:
						p -= (u*c.x + v*c.y)*w*0.3
					b.point(middle + turn*p, turn*(n + (u*c.x + v*c.y)*(0.75 if ring else 0.12)))
			var faces := [[0, 1, 2], [0, 2, 3]]
			for k in range(4):
				var j := (k + 1) % 4
				faces.append([k, k + 4, j])
				faces.append([j, k + 4, j + 4])
			for f in faces:
				var a: Vector3 = b.at[first + f[0]]
				var out := (b.at[first + f[1]] as Vector3 - a).cross(b.at[first + f[2]] as Vector3 - a)
				if out.dot(turn*n) > 0.0:
					f = [f[0], f[2], f[1]]
				b.index.append_array(PackedInt32Array([first + f[0], first + f[1], first + f[2]]))

## A hive of stones without mortar: each ring lies a little farther in than the one below.
func _hive(b: RefCounted, middle: Vector3, wide: float, high: float, door: float, fallen: float) -> void:
	var rows := int(high/0.46)
	var foot := minf(_low(middle), minf(_low(middle + Vector3(wide, 0, 0)), _low(middle - Vector3(wide, 0, 0))))
	for j in range(-1, rows):
		var t := clampf(float(j)/rows, 0.0, 1.0)
		var r := wide*pow(1.0 - pow(t, 2.3), 0.62)
		var n := maxi(5, int(TAU*r/0.85))
		for i in range(n):
			var a := TAU*(i + 0.5*(j % 2))/n
			var gate := j < int(0.50*rows) and absf(wrapf(a - door, -PI, PI))*r < 0.75*(1.0 - 0.25*t)
			if gate or t > 0.55 and rng.randf() < fallen*(t - 0.4):
				continue
			var at := middle + Vector3(cos(a)*(r - 0.2), 0, sin(a)*(r - 0.2))
			at.y = foot + 0.46*(j + 0.5)
			var turn := Basis(Vector3.UP, -a)*Basis(Vector3.FORWARD, -0.16*t)*Basis.from_euler(Vector3(rng.randfn(0, 0.03), rng.randfn(0, 0.05), rng.randfn(0, 0.03)))
			_block(b, at, turn, Vector3(0.62, 0.45, TAU*r/n*rng.randf_range(0.90, 0.99)))
	# What fell lies round its foot.
	for i in range(int(14.0*fallen)):
		var a := rng.randf()*TAU
		var at := middle + Vector3(cos(a), 0, sin(a))*(wide + rng.randf_range(0.2, 1.3))
		at.y = _low(at) + 0.12
		_block(b, at, Basis.from_euler(Vector3(rng.randf(), rng.randf()*TAU, rng.randf())), Vector3(0.6, 0.42, 0.7))

func _laid(arms: int, _fine: int) -> void:
	var b := Shapes.new()
	_hive(b, Vector3.ZERO, 4.3, 5.4, PI/arms, 0.25)
	for i in range(arms):
		var a := TAU*i/arms
		_hive(b, Vector3(cos(a), 0, sin(a))*7.6, 2.3, 2.9, a + PI, 0.5 if i else 1.4)
	_piece(b, skins["made"]).name = "House"

func _sheet(points: Array, n: int) -> void:      # four corners, slack and torn
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(n + 1):
		for j in range(n + 1):
			var u := float(i)/n
			var v := float(j)/n
			var p: Vector3 = (points[0] as Vector3).lerp(points[1], u).lerp((points[3] as Vector3).lerp(points[2], u), v)
			st.set_uv(Vector2(u, v))
			st.add_vertex(p - Vector3.UP*(0.9*sin(PI*u)*sin(PI*v) + 0.08*sin(u*11.0 + v*7.0)))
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

func _spun(arms: int, fine: int) -> void:
	skins["skin"] = Old._skin(SKIN.replace("vec3(0.15, 0.085, 0.060), vec3(0.055, 0.035, 0.030)", "vec3(0.22, 0.18, 0.13), vec3(0.08, 0.06, 0.045)").replace("vec3(0.60, 0.24, 0.10)", "vec3(0.55, 0.45, 0.28)").replace("vec3(1.0, 0.30, 0.06)", "vec3(%f, %f, %f)" % [ink.r, ink.g, ink.b]))
	var b := Shapes.new()
	var tall := 12.5
	var knot := func(a, t): return [Vector2.ONE*(1.0 + 0.16*pow(absf(sin(PI*7.0*t)), 8.0) + 0.05*cos(3.0*a)), 0.0, 1.0]
	Old.limb(b, [_p(Vector3(0, _low(Vector3.ZERO) - 1.0, 0), 0.55), _p(Vector3(0.1, 5.0, 0), 0.40), _p(Vector3(-0.1, tall, 0.1), 0.16)], 14*fine, 10*fine, Vector3.RIGHT, knot)
	var heads := []
	var feet := []
	for i in range(arms):
		var a := TAU*i/arms
		var out := Vector3(cos(a), 0, sin(a))
		var foot := out*8.5
		foot.y = _low(foot)
		var head := out*10.6 + Vector3.UP*(foot.y + (5.6 if i else 3.1))
		heads.append(head)
		feet.append(foot)
		Old.limb(b, [_p(foot - Vector3.UP*0.8 - out*0.3, 0.36), _p(foot.lerp(head, 0.5) + out*0.15, 0.27), _p(head, 0.11)], 8*fine, 8*fine, out.cross(Vector3.UP), knot)
		var peg := out*14.2
		peg.y = _low(peg)
		for q in [[head, Vector3(0, tall - 0.3, 0), 1.0], [head, peg, 0.15], [head.lerp(foot, 0.45), Vector3(0, 6.2, 0), 0.5]]:
			var from: Vector3 = q[0]
			var to: Vector3 = q[1]
			Old.limb(b, [_p(from, 0.045), _p(from.lerp(to, 0.5) - Vector3.UP*float(q[2]), 0.035), _p(to, 0.045)], 8, 5, Vector3.RIGHT, _plain)
		_block(b, peg + Vector3.UP*0.1, Basis(Vector3.UP, -a), Vector3(0.7, 0.6, 0.5))
	for i in range(arms):
		# A roof of old web between two masts; now and then the wind has taken it.
		var j := (i + 1) % arms
		if arms > 2 and i == arms - 1 and arms > 3:
			continue
		var top := Vector3(0, tall - 0.8, 0)
		_sheet([top, top.lerp(heads[j], 0.08), heads[j], heads[i]], 9*fine)
		# Where they slept: a pod that hangs from the thread, open below.
		var a := TAU*(i + 0.5)/arms
		var hang := Vector3(cos(a), 0, sin(a))*2.7 + Vector3.UP*(4.6 + 0.9*(i % 2))
		_turned(b, 12*fine, 12*fine, func(t): return Vector2(0.10 + 0.95*pow(sin(PI*clampf(t*0.86 + 0.14, 0.0, 1.0)), 0.8), 2.3*t), Color(0, 0, 1, 1), hang)
		Old.limb(b, [_p(hang + Vector3.UP*2.2, 0.05), _p(Vector3(0, tall - 1.5, 0), 0.05)], 2, 5, Vector3.RIGHT, _plain)
	_piece(b, skins["made"]).name = "House"

func _flask(b: RefCounted, at: Vector3, wide: float, high: float, lean: Basis, fine: int, broken: bool) -> void:
	var first: int = b.at.size()
	var ribs := 5 + rng.randi() % 4
	_turned(b, 18*fine, 20*fine, func(t):
		var r := wide*(0.62 + 0.38*sin(PI*pow(t, 0.75)*1.02))*lerpf(1.0, 0.30, smoothstep(0.45, 0.82, t)) + wide*0.42*smoothstep(0.84, 1.0, t)
		return Vector2(r, -0.6 + (high + 0.6)*t*(0.62 if broken else 1.0)), Color(0, 0, 1, 1))
	for i in range(first, b.at.size()):
		var p: Vector3 = b.at[i]
		var a := atan2(p.z, p.x)
		var k := 1.0 + 0.045*cos(ribs*a)
		p = Vector3(p.x*k, p.y, p.z*k)
		if broken:
			p.y -= 0.55*high*smoothstep(0.40, 0.62, p.y/high)*(0.35 + 0.3*sin(a*3.0) + 0.16*sin(a*8.0))
		b.at[i] = at + lean*p
		b.normal[i] = lean*(b.normal[i] as Vector3)

func _cast(arms: int, fine: int) -> void:
	var b := Shapes.new()
	_flask(b, Vector3(0, _low(Vector3.ZERO), 0), 2.4, 9.0, Basis.IDENTITY, fine, false)
	for i in range(arms):
		var a := TAU*i/arms
		var out := Vector3(cos(a), 0, sin(a))
		var at := out*7.6
		at.y = _low(at)
		_flask(b, at, 1.55, 5.6 + 0.5*(i % 3), Basis(out.cross(Vector3.UP), -0.07), fine, i == 0)
		# The pipe that joins it to the great one, poured in one piece.
		var from := out*1.5 + Vector3.UP*(2.2 + 0.2*i)
		var to := at - out*0.9 + Vector3.UP*1.7
		Old.limb(b, [_p(from - out*0.5, 0.34), _p(from + out*0.9 + Vector3.UP*0.8, 0.26), _p(from.lerp(to, 0.6) + Vector3.UP*1.1, 0.24), _p(to + out*0.3, 0.32)], 7*fine, 7*fine, Vector3.UP, _plain)
	_piece(b, skins["made"]).name = "House"
	# Poured, and run over: round each foot the glass lies in a pool.
	var pool := Shapes.new()
	for i in range(arms + 1):
		var a := TAU*i/arms
		var at := Vector3(cos(a), 0, sin(a))*7.6 if i < arms else Vector3.ZERO
		at.y = _low(at) - 0.18
		var wide := 2.1 if i < arms else 3.3
		_turned(pool, 5, 22, func(t): return [Vector2(wide*1.08, 0.0), Vector2(wide*1.05, 0.14), Vector2(wide*0.94, 0.24), Vector2(wide*0.5, 0.27), Vector2(0.0, 0.28)][mini(4, int(t*4.999))], Color(0, 0, 1, 1), at)
	_piece(pool, skins["made"])

## A shell: a tube that winds up and grows as it goes, chamber after chamber.
func _whorl(b: RefCounted, at: Vector3, turn: Basis, wide: float, turns: float, rise: float, steps: int, sides: int) -> void:
	var points := []
	var n := int(turns*9.0)
	for i in range(n + 1):
		var t := float(i)/n
		var big := wide*exp(-1.9*t)           # from the mouth inward
		var a := TAU*turns*t
		points.append(_p(at + turn*(Vector3(cos(a)*big, 0, sin(a)*big) + Vector3.UP*rise*(1.0 - exp(-1.9*t))), big*0.62))
	Old.limb(b, points, steps, sides, turn*Vector3.UP, func(a, t): return [Vector2(1.0, 0.86)*(1.0 + 0.05*pow(absf(sin(PI*turns*7.0*pow(t, 0.8))), 3.0) + 0.03*cos(a*6.0)), 0.0, 1.0])

func _shell(arms: int, fine: int) -> void:
	var b := Shapes.new()
	_whorl(b, Vector3(0, _low(Vector3.ZERO) + 1.3, 0), Basis(Vector3.UP, PI/arms), 2.9, 3.2, 6.2, 4*fine, 12*fine)
	for i in range(arms):
		var a := TAU*i/arms
		var r := 2.0 + 0.18*i
		var at := Vector3(cos(a), 0, sin(a))*(5.6 + 0.35*i)
		at.y = _low(at) + 0.3
		_whorl(b, at, Basis(Vector3.UP, -a + 0.4)*Basis(Vector3.RIGHT, 0.18*sin(i*2.0)), r*0.62, 2.4, r*(0.9 if i else 0.3), 3*fine, 9*fine)
	_piece(b, skins["made"]).name = "House"

# ---- One of them, as they saw themselves.

func _knob(b: RefCounted, at: Vector3, wide: float, high: float) -> void:
	_turned(b, 8, 12, func(t): return Shapes.round_(t, wide, high), Color(0, 0, 1, 1), at)

## What they spoke with: eyes like lamps, horns to sing and to hear with, or nothing but heavy hands.
func _organ(eyes: RefCounted, b: RefCounted, at: Vector3, out: Vector3, big: float) -> void:
	match String(now_["way"]):
		"light":
			for k in range(3):
				var a := TAU*k/3.0 + PI*0.5
				var side := out.cross(Vector3.UP).normalized()
				var p := at + (side*cos(a) + Vector3.UP*sin(a))*big*0.62
				_knob(eyes, p + out*big*0.25, big*0.52, big*0.52)
				Old.limb(b, [_p(p - out*big*0.3, big*0.30), _p(p + out*big*0.10, big*0.62), _p(p + out*big*0.30, big*0.60)], 4, 14, Vector3.UP, _plain)
		"hum":
			for side_: float in [-1.0, 1.0]:
				var side := out.cross(Vector3.UP).normalized()*side_
				var way := (side*0.9 + Vector3.UP*0.7 + out*0.5).normalized()
				Old.limb(b, [_p(at, big*0.16), _p(at + way*big*0.9, big*0.24), _p(at + way*big*1.7, big*0.52), _p(at + way*big*2.1, big*1.05)], 6, 16, Vector3.FORWARD, _plain)
				Old.limb(eyes, [_p(at + way*big*1.9, big*0.30), _p(at + way*big*2.13, big*0.86)], 2, 16, Vector3.FORWARD, _plain)

func _likeness(at: Vector3, fine: int) -> void:
	var b := Shapes.new()
	var eyes := Shapes.new()
	var knocks := String(now_["way"]) == "knock"
	var tall := float(now_["tall_m"])
	var arms := int(now_["arms"])
	var legs := int(now_["legs"])
	var low := _low(at)
	var out := Vector3(at.x, 0, at.z).normalized()
	var side := out.cross(Vector3.UP)
	# Its stand, with two corners for every arm they had, and wide enough for its feet.
	var corners := maxi(6, arms*2)
	var wide := (1.16 if now_["body"] == "low" else 0.95)/cos(PI/corners)
	_turned(b, 4, corners, func(t): return [Vector2(wide*1.10, -0.5), Vector2(wide*1.05, 0.42), Vector2(wide, 0.50), Vector2(0.0, 0.50)][mini(3, int(t*3.999))], Color(0, 0, 1, 1), Vector3(at.x, low, at.z))
	var base := Vector3(at.x, low + 0.50, at.z)
	var plain := func(_a, t): return [Vector2.ONE*(0.90 + 0.14*pow(absf(sin(PI*4.0*t)), 0.6)), 0.0, 1.0]      # jointed
	var s := 6*fine
	match String(now_["body"]):
		"low":
			var hull := base + Vector3.UP*tall*0.62
			_turned(b, 12, 20, func(t): return Shapes.round_(t, 0.62, tall*0.30), Color(0, 0, 1, 1), hull)
			for i in range(legs):
				var a := TAU*(i + 0.5)/legs
				var way := out*cos(a) + side*sin(a)
				var toe := base + way*0.98
				Old.limb(b, [_p(hull + way*0.40, 0.13), _p(hull + way*0.86 + Vector3.UP*tall*0.30, 0.10), _p(toe + Vector3.UP*0.04, 0.05)], s, 8, Vector3.UP, plain)
				if knocks:
					_knob(b, toe + Vector3.UP*0.08, 0.15, 0.10)
			_arms(b, hull + out*0.42 + Vector3.UP*0.08, out, side, arms, tall*0.75, 0.075, knocks, s)
			_organ(eyes, b, hull + out*0.55 + Vector3.UP*tall*0.18, out, 0.20)
		"tall":
			var hip := base + Vector3.UP*tall*0.58
			for i in range(legs):
				var a := TAU*(i + 0.5)/legs
				var way := out*cos(a) + side*sin(a)
				var toe := base + way*0.80
				Old.limb(b, [_p(hip, 0.10), _p(hip.lerp(toe, 0.45) + way*0.22, 0.075), _p(toe + Vector3.UP*0.03, 0.045)], s, 8, side, plain)
				if knocks:
					_knob(b, toe + Vector3.UP*0.08, 0.20, 0.10)
			var neck := base + Vector3.UP*tall*0.90
			Old.limb(b, [_p(hip - Vector3.UP*0.12, 0.05), _p(hip + Vector3.UP*tall*0.10, 0.25), _p(hip + Vector3.UP*tall*0.24, 0.16), _p(neck, 0.07)], s, 12, side, plain)
			_arms(b, hip + Vector3.UP*tall*0.24, out, side, arms, tall*0.42, 0.055, knocks, s)
			_knob(b, neck + Vector3.UP*0.06, 0.16, 0.24)
			_organ(eyes, b, neck + Vector3.UP*0.10 + out*0.08, out, 0.17)
		"coiled":
			_whorl(b, base + Vector3.UP*tall*0.46 - out*0.10, Basis(Vector3.UP, 0.85)*Basis(out, side, out.cross(side)).orthonormalized(), tall*0.46, 3.2, tall*0.30, 5*fine, 14)
			# The soft foot it crept on, out from under the shell.
			Old.limb(b, [_p(base - out*0.62 + Vector3.UP*0.05, 0.05), _p(base + Vector3.UP*0.12, 0.30), _p(base + out*0.42 + Vector3.UP*tall*0.16, 0.25), _p(base + out*0.50 + Vector3.UP*tall*0.46, 0.13)], s, 12, side, plain)
			_arms(b, base + Vector3.UP*tall*0.30 + out*0.38, out, side, arms, tall*0.62, 0.075, knocks, s)
			_organ(eyes, b, base + Vector3.UP*tall*0.48 + out*0.52, out, 0.17)
		_:
			var bag := base + Vector3.UP*tall*0.74
			_turned(b, 16, 24, func(t): return Vector2(0.85*pow(sin(PI*t), 0.72), -cos(PI*t)*tall*0.24), Color(0, 0, 1, 1), bag)
			for i in range(8):       # cords that run over the bag
				var a := TAU*i/8.0
				var way := out*cos(a) + side*sin(a)
				Old.limb(b, [_p(bag + Vector3.UP*tall*0.24, 0.02), _p(bag + way*0.87, 0.028), _p(bag - Vector3.UP*tall*0.24 + way*0.1, 0.035)], s, 5, Vector3.UP, plain)
			var hull := base + Vector3.UP*tall*0.40
			Old.limb(b, [_p(bag - Vector3.UP*tall*0.22, 0.06), _p(hull + Vector3.UP*0.12, 0.20), _p(hull - Vector3.UP*0.22, 0.10)], s, 12, side, plain)
			Old.limb(b, [_p(hull - Vector3.UP*0.2, 0.035), _p(base - Vector3.UP*0.05, 0.05)], 2, 6, side, plain)
			_arms(b, hull - Vector3.UP*0.10, out, side, arms, tall*0.44, 0.05, knocks, s)
			_organ(eyes, b, hull + Vector3.UP*0.05 + out*0.14, out, 0.17)
	_piece(b, skins["figure"]).name = "Likeness"
	if not eyes.at.is_empty():
		_piece(eyes, organs).name = "Organ"

## Arms spread in a fan in front, each bent its own way; heavy at the end if they knocked.
func _arms(b: RefCounted, from: Vector3, out: Vector3, side: Vector3, n: int, long: float, thick: float, knocks: bool, steps: int) -> void:
	for i in range(n):
		var u := (float(i) + 0.5)/n*2.0 - 1.0
		var way := (out*(1.0 - 0.45*absf(u)) + side*u*1.15).normalized()
		var lift := 0.35*long*(1.0 if i % 2 else 0.35)
		var tip := from + way*long + Vector3.UP*lift
		Old.limb(b, [_p(from, thick), _p(from + way*long*0.5 - Vector3.UP*long*0.16, thick*0.85), _p(from + way*long*0.92 + Vector3.UP*lift*0.5, thick*0.6), _p(tip, thick*0.42), _p(tip + Vector3.UP*thick*0.5 + way*thick*0.3, thick*0.12)], steps, 7, Vector3.UP, func(_a, t): return [Vector2.ONE*(0.88 + 0.16*pow(absf(sin(PI*5.0*t)), 0.6)), 0.0, 1.0])
		if knocks:
			_knob(b, tip, thick*2.3, thick*1.9)

# ---- Their marks: rows of studs, each row a number. The last row is broken off.

func _marks(at: Vector3) -> void:
	var out := Vector3(at.x, 0, at.z).normalized()
	var side := out.cross(Vector3.UP)
	var turn := Basis(side, Vector3.UP, side.cross(Vector3.UP))*Basis(Vector3.RIGHT, 0.06)
	var low := _low(at)
	var slab := Shapes.new()
	_block(slab, Vector3(at.x, low + 0.62, at.z), turn, Vector3(2.0, 2.3, 0.34))
	_block(slab, Vector3(at.x, low + 0.02, at.z) + out*0.1, turn, Vector3(2.5, 0.5, 0.95))
	_block(slab, Vector3(at.x, low + 0.05, at.z) + out*1.15 + side*0.5, turn*Basis.from_euler(Vector3(1.35, 0.3, 0.1)), Vector3(1.5, 0.7, 0.32))
	_piece(slab, skins["fine"]).name = "Marks"
	var studs := Shapes.new()
	for j in range(3):
		var n := int(now_["numbers"][j])
		for i in range(n):
			for face: float in [-1.0, 1.0]:
				var across := 1.62/maxf(n, 5)
				_knob(studs, Vector3(at.x, low + 0.62, at.z) + turn*Vector3((i - (n - 1)*0.5)*minf(across, 0.30), 0.92 - 0.50*j, face*0.18), 0.085, 0.085)
	_piece(studs, organs)

# ---- What waits: a bud of as many petals as they had arms, closed until somebody greets it.

func _sleeper(at: Vector3, fine: int) -> void:
	var low := _low(at)
	var n := int(now_["arms"])
	var foot := Shapes.new()
	_turned(foot, 6, 20, func(t): return [Vector2(0.95, -0.4), Vector2(0.9, 0.18), Vector2(0.62, 0.34), Vector2(0.42, 0.62), Vector2(0.50, 0.74), Vector2(0.0, 0.76)][mini(5, int(t*5.999))], Color(0, 0, 1, 1), Vector3(at.x, low, at.z))
	_piece(foot, skins["fine"]).name = "Sleeper"
	var count := maxi(n, 3)
	for i in range(count):
		var a := TAU*i/count
		var node := Node3D.new()
		add_child(node)
		node.position = Vector3(at.x, low + 0.72, at.z) + Vector3(cos(a), 0, sin(a))*0.34
		node.set_meta("axis", Vector3(-sin(a), 0, cos(a)))
		var st := Shapes.new()
		var wide := PI/count*1.12
		var rows := 8*fine
		var across := 5*fine
		for j in range(rows + 1):
			var t := float(j)/rows
			var r := 0.34 + 0.34*sin(PI*pow(t, 0.8)) - 0.33*t
			for k in range(across + 1):
				var c := a + wide*(2.0*k/across - 1.0)*(1.0 - 0.35*t*t)
				var laps := 1.0 + 0.16*(float(k)/across - 0.5)      # each lies over the next
				var p := Vector3(cos(c)*r*laps, 1.5*t, sin(c)*r*laps) - Vector3(cos(a), 0, sin(a))*0.34
				st.point(p, Vector3(cos(c), 0.5*t - 0.2, sin(c)), Vector2(float(k)/across, t), Vector2.ZERO, Color(0, 0, 1, 1))
		for j in range(rows):
			for k in range(across):
				var q := j*(across + 1) + k
				st.quad(q, q + across + 1, q + 1, q + across + 2)
		_piece(st, skins["leaf"], node)
		petals.append(node)
	var core := Shapes.new()
	_knob(core, Vector3.ZERO, 0.24, 0.42)
	bud = Old._skin("shader_type spatial;\nuniform vec3 tint;\nuniform float lit = 0.0;\nvoid fragment() { float f = clamp(dot(NORMAL, VIEW), 0.0, 1.0); ALBEDO = vec3(0.04) + tint*0.08; ROUGHNESS = 0.15; EMISSION = tint*lit*(0.5 + 1.6*f*f); }", {"tint":Vector3(ink.r, ink.g, ink.b)})
	var node := _piece(core, bud)
	node.position = Vector3(at.x, low + 1.18, at.z)
	bud_light = _light(self, ink, 11.0, Vector3(at.x, low + 1.9, at.z))

## now: what get_new_worlds says of them.
func follow(now: Dictionary, loud: bool, delta: float) -> void:
	now_ = now
	clock += delta
	flash = maxf(0.0, flash - delta*5.0)
	var goal := 1.0 if now["answered"] else 0.0
	wake = goal if wake < 0.0 else move_toward(wake, goal, delta*0.20)
	var wide := 1.0 if int(now["greeted"]) > 0 else 0.0
	open = wide if open < 0.0 else move_toward(open, wide, delta*0.45)
	var slow := smoothstep(0.0, 1.0, wake)
	var breath := slow*(0.82 + 0.18*sin(clock*1.1))
	var eased := smoothstep(0.0, 1.0, open)
	for i in range(petals.size()):
		petals[i].basis = Basis(petals[i].get_meta("axis"), -(1.02 + 0.05*sin(clock*0.9 + i))*eased)
	var on: bool = now["on"]
	var lit: float = bud_light.get_meta("shown", 0.0)
	lit = maxf(1.0 if on else 0.0, lit - delta*6.0)
	bud_light.set_meta("shown", lit)
	bud.set_shader_parameter("lit", eased*0.9 + 3.5*lit + 1.2*breath)
	bud_light.light_energy = 0.35*eased + 3.2*lit + 1.3*breath
	skins["made"].set_shader_parameter("wake", 1.6*breath)
	skins["fine"].set_shader_parameter("wake", 0.9*breath)
	skins["leaf"].set_shader_parameter("wake", 0.9*breath)
	skins["figure"].set_shader_parameter("wake", 0.9*breath)
	organs.set_shader_parameter("wake", 1.2*breath)
	if skins.has("skin"):
		skins["skin"].set_shader_parameter("warm", breath)
	for one in ["made", "fine", "leaf", "figure"]:
		skins[one].set_shader_parameter("clock", fposmod(clock, 3600.0))
	beam.set_shader_parameter("wake", breath)
	get_node("Beam").visible = wake > 0.0
	inside.light_energy = 2.8*breath
	if loud and (tapped or on and not beat_was):
		voice.pitch_scale = 0.84 if tapped else 1.0
		voice.volume_db = -5.0
		voice.play()
	tapped = false
	beat_was = on
