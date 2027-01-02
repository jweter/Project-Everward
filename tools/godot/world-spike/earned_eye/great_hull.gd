extends Node3D
## A great ship (docs/GREAT_SHIPS_MK1.md), 1.2 km across; one unit here is a hundred meters. Twelve
## sections round a heart, in one of three forms: a lattice, three rings, or a closed body of facets.
## A section is made of slices, so that one that is being built can be shown as far as it is done.
const YardParts := preload("res://earned_eye/yard_parts.gd")
const KINDS := ["foundry", "reactor", "cooler", "engine", "garden", "hangar", "guard"]
const INKS := [Color(1.0, 0.50, 0.16), Color(0.38, 0.70, 1.0), Color(0.95, 0.28, 0.16), Color(0.50, 0.95, 1.0), Color(0.42, 0.86, 0.36), Color(1.0, 0.86, 0.48), Color(0.78, 0.50, 1.0)]
const SLICES := 10
const HALF := 4.2
const RINGS := [5.1, 6.0, 6.9]
const TIP := 7.2                 # from the heart to a corner of the facets
const SKIN := """
shader_type spatial;
uniform vec3 base = vec3(0.10, 0.10, 0.11);
uniform float metallic = 0.75;
uniform float rough = 0.42;
uniform float lights = 0.10;     // share of the windows that are lit
uniform vec3 ink = vec3(1.0, 0.70, 0.36);
uniform float power = 2.4;
varying vec3 tint;
float hash(vec2 p) { p = fract(p*vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x*p.y); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f*f*(3.0 - 2.0*f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { tint = COLOR.rgb; }
void fragment() {
	vec2 p = UV + tint.r*37.0;
	vec2 wide = fwidth(UV);
	float px = max(wide.x, wide.y);
	// Plates: big ones cut into smaller ones, each of its own shade, with a dark gap between.
	vec2 size = vec2(0.83, 0.61), cell = floor(p/size), f = fract(p/size);
	for (int i = 0; i < 3; i++) {
		float h = hash(cell + 3.7 + float(i)*1.9), cut = mix(0.28, 0.72, hash(cell + 8.1 + float(i)));
		if (h < 0.42) { bool far = f.x > cut; f.x = far ? (f.x - cut)/(1.0 - cut) : f.x/cut; size.x *= far ? 1.0 - cut : cut; cell += far ? vec2(0.31, 0.17) : vec2(0.07, 0.23); }
		else if (h < 0.84) { bool far = f.y > cut; f.y = far ? (f.y - cut)/(1.0 - cut) : f.y/cut; size.y *= far ? 1.0 - cut : cut; cell += far ? vec2(0.19, 0.41) : vec2(0.13, 0.03); }
	}
	vec2 e = min(f, 1.0 - f)*size;
	float gap = 1.0 - smoothstep(0.002, 0.002 + max(px, 0.003), min(e.x, e.y));
	gap *= clamp(0.012/max(px, 1e-4), 0.0, 1.0);
	float shade = mix(0.80, 1.18, hash(cell))*mix(0.85, 1.15, tint.g);
	// Windows, in streets: many here, none there.
	vec2 w = p/vec2(0.026, 0.040), wc = floor(w), wf = fract(w);
	float street = smoothstep(0.42, 0.72, noise(p*1.9 + 7.0))*(0.35 + 0.65*step(0.35, hash(vec2(wc.y, 1.0))));
	float chance = lights*street*2.2;
	float on = step(1.0 - chance, hash(wc));
	float pane = step(0.22, wf.x)*step(wf.x, 0.78)*step(0.30, wf.y)*step(wf.y, 0.72);
	float near = on*pane*mix(0.5, 1.5, hash(wc + 9.0));
	float lit = mix(near, chance*0.10, smoothstep(0.35, 1.3, px/0.026));
	ALBEDO = base*shade*(1.0 - 0.55*gap);
	METALLIC = metallic;
	ROUGHNESS = clamp(rough + 0.18*(hash(cell + 1.0) - 0.5), 0.05, 1.0);
	EMISSION = ink*lit*power;
}
"""
const MIND := """
shader_type spatial;
render_mode unshaded;
uniform float awake = 1.0;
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
	float n = abs(noise(at*3.0 + TIME*0.15) - 0.5)*2.0, m = abs(noise(at*7.0 - TIME*0.25) - 0.5)*2.0;
	float veins = pow(1.0 - n, 7.0) + 0.5*pow(1.0 - m, 9.0);
	float edge = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.0);
	ALBEDO = (vec3(0.10, 0.20, 0.42) + vec3(0.75, 1.15, 1.7)*veins + vec3(0.3, 0.5, 0.9)*edge)*mix(0.35, 1.0, awake);
}
"""
static var _dress: Dictionary = {}
static var _meshes: Dictionary = {}      # what was made once is kept: [form, kind, at] -> {dress: mesh}

## Boxes, cut pyramids and turned bodies, gathered by what they wear.
class Mass:
	var all: Dictionary = {}
	func _on(what: String) -> Array:
		if not all.has(what):
			all[what] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array()]
		return all[what]
	func quad(what: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, tint: Color) -> void:
		var on := _on(what)
		var n := (b - a).cross(d - a) if (b - a).cross(d - a).length_squared() > 1e-12 else (c - b).cross(d - b)
		n = n.normalized()
		if n.dot(out) > 0.0:             # the front of a face turns with the clock
			var t := b
			b = d
			d = t
		else:
			n = -n
		var u := (b - a).normalized() if a.distance_squared_to(b) > 1e-12 else (c - d).normalized()
		var v := n.cross(u)
		on[0].append_array([a, b, c, a, c, d])
		for p in [a, b, c, a, c, d]:
			on[1].append(n)
			on[2].append(tint)
			on[3].append(Vector2((p - a).dot(u), (p - a).dot(v)))
	## top: how wide the far end (along y) is, as a share of the near one.
	func box(what: String, g: Transform3D, size: Vector3, tone := 0.5, top := Vector2.ONE) -> void:
		var h := size*0.5
		var p: Array[Vector3] = []
		for y in [-1.0, 1.0]:
			var s := top if y > 0.0 else Vector2.ONE
			for c in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				p.append(g*Vector3(c[0]*h.x*s.x, y*h.y, c[1]*h.z*s.y))
		var tint := Color(fposmod(g.origin.x*1.37 + g.origin.y*2.11 + g.origin.z*0.73, 1.0), tone, 0.0)
		quad(what, p[0], p[1], p[2], p[3], -g.basis.y, tint)
		quad(what, p[4], p[5], p[6], p[7], g.basis.y, tint)
		for i in range(4):
			var j := (i + 1) % 4
			quad(what, p[i], p[j], p[j + 4], p[i + 4], (p[i] + p[j])*0.5 - g.origin - g.basis.y*(-h.y), tint)
	## profile: (radius, height) about y.
	func lathe(what: String, g: Transform3D, profile: Array, around := 20, a0 := 0.0, a1 := TAU) -> void:
		for k in range(profile.size() - 1):
			var p: Vector2 = profile[k]
			var q: Vector2 = profile[k + 1]
			for i in range(around):
				var a := lerpf(a0, a1, float(i)/around)
				var b := lerpf(a0, a1, float(i + 1)/around)
				var u := Vector3(cos(a), 0, sin(a))
				var v := Vector3(cos(b), 0, sin(b))
				var out := (u + v)*(q.y - p.y) + Vector3.UP*(p.x - q.x)*2.0
				quad(what, g*(u*p.x + Vector3.UP*p.y), g*(v*p.x + Vector3.UP*p.y), g*(v*q.x + Vector3.UP*q.y), g*(u*q.x + Vector3.UP*q.y), g.basis*out, Color(0, 0.5, 0))
	func ball(what: String, g: Transform3D, r: float, from := -1.0, around := 24) -> void:
		var line: Array = []
		for i in range(13):
			var a := lerpf(asin(from), PI*0.5, i/12.0)
			line.append(Vector2(maxf(cos(a)*r, 0.0005), sin(a)*r))
		lathe(what, g, line, around)
	func meshes() -> Dictionary:
		var out := {}
		for what in all:
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = all[what][0]
			a[Mesh.ARRAY_NORMAL] = all[what][1]
			a[Mesh.ARRAY_COLOR] = all[what][2]
			a[Mesh.ARRAY_TEX_UV] = all[what][3]
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			out[what] = mesh
		return out

static func _skin(base: Color, metallic: float, rough: float, lights: float, ink := Color(1.0, 0.70, 0.36), power := 2.4) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = SKIN
	for k in [["base", Vector3(base.r, base.g, base.b)], ["metallic", metallic], ["rough", rough], ["lights", lights], ["ink", Vector3(ink.r, ink.g, ink.b)], ["power", power]]:
		m.set_shader_parameter(k[0], k[1])
	return m

static func dress(what: String) -> Material:
	if not _dress.has(what):
		match what:
			"hull": _dress[what] = _skin(Color(0.088, 0.092, 0.102), 0.72, 0.44, 0.08)
			"city": _dress[what] = _skin(Color(0.070, 0.070, 0.076), 0.60, 0.46, 0.40, Color(1.0, 0.66, 0.30), 3.0)
			"deck": _dress[what] = _skin(Color(0.060, 0.062, 0.068), 0.55, 0.50, 0.0)
			"armor": _dress[what] = _skin(Color(0.160, 0.168, 0.185), 0.82, 0.34, 0.0)
			"bronze": _dress[what] = _skin(Color(0.36, 0.235, 0.115), 0.92, 0.34, 0.0)
			"bed": _dress[what] = _skin(Color(0.05, 0.10, 0.03), 0.0, 0.9, 0.05)
			"glass": _dress[what] = YardParts.dress("glass")
			"leaf": _dress[what] = YardParts.dress("leaf")
			"water": _dress[what] = YardParts.dress("water")
			"mind":
				_dress[what] = ShaderMaterial.new()
				_dress[what].shader = Shader.new()
				_dress[what].shader.code = MIND
			_:
				_dress[what] = YardParts.light({"fire":Color(1.0, 0.42, 0.10), "blue":Color(0.42, 0.72, 1.0), "ember":Color(0.9, 0.20, 0.07), "drive":Color(0.45, 0.92, 1.0), "bay":Color(1.0, 0.80, 0.46), "violet":Color(0.66, 0.36, 1.0), "lamp":Color(1.0, 0.80, 0.52)}[what],
					{"fire":5.0, "blue":4.0, "ember":0.35, "drive":2.0, "bay":2.6, "violet":3.5, "lamp":5.0}[what])
	return _dress[what]

## The same twelve places as in great_ship.hpp, in units of HALF.
static func place(at: int) -> Vector3:
	var a := 1.0 if at & 1 else -1.0
	var b := 1.0 if at & 2 else -1.0
	return Vector3(0, a, b) if at < 4 else Vector3(a, 0, b) if at < 8 else Vector3(a, b, 0)

static func along(at: int) -> Vector3:
	return [Vector3.RIGHT, Vector3.UP, Vector3.BACK][at/4]

static func corners(at: int) -> Array:
	var p := place(at)
	return [Vector3(0, p.y, 0), Vector3(0, 0, p.z)] if at < 4 else [Vector3(p.x, 0, 0), Vector3(0, 0, p.z)] if at < 8 else [Vector3(p.x, 0, 0), Vector3(0, p.y, 0)]

## Where the section runs at t (-1 to 1): z along it, y away from the heart.
static func path(form: int, at: int, t: float) -> Transform3D:
	var out := place(at).normalized()
	var way := along(at)
	var here := place(at)*HALF + way*t*HALF
	if form == 1:
		way = way.cross(out)
		var a := t*PI*0.25
		var r: float = RINGS[at/4]
		here = (out*cos(a) + way*sin(a))*r
		var side := way
		way = side*cos(a) - out*sin(a)
		out = here.normalized()
	elif form == 2:
		var ends := corners(at)
		here = (ends[0]*(1.0 - t) + ends[1]*(1.0 + t))*0.5*TIP
		way = (ends[1] - ends[0]).normalized()
	return Transform3D(Basis(out.cross(way), out, way), here)

static func middle(form: int, at: int) -> Vector3:
	return path(form, at, 0.0).origin

static func _dice(form: int, at: int, slice: int) -> RandomNumberGenerator:
	var dice := RandomNumberGenerator.new()
	dice.seed = 7919*form + 131*at + slice + 5
	return dice

static func _off(g: Transform3D, x: float, y: float, z: float) -> Transform3D:
	return Transform3D(g.basis, g*Vector3(x, y, z))

## Towers that stand on a hull, out along y.
static func _towers(m: Mass, g: Transform3D, wide: float, long: float, tall: float, many: int, dice: RandomNumberGenerator) -> void:
	for i in range(many):
		var h := tall*pow(dice.randf(), 2.2) + 0.10
		var w := dice.randf_range(0.05, 0.13)
		var at := _off(g, dice.randf_range(-0.5, 0.5)*wide, 0.0, dice.randf_range(-0.5, 0.5)*long)
		m.box("city", _off(at, 0, h*0.5, 0), Vector3(w, h, w*dice.randf_range(0.7, 1.4)), dice.randf(), Vector2(0.8, 0.8))
		if h > tall*0.45:
			m.box("hull", _off(at, 0, h + 0.13, 0), Vector3(0.018, 0.26, 0.018))
			m.box("lamp", _off(at, 0, h + 0.27, 0), Vector3(0.022, 0.022, 0.022))

static func _lattice(m: Mass, at: int, i: int, long: float, hall: bool) -> void:
	var t := (i + 0.5)/SLICES*2.0 - 1.0
	var g := path(0, at, t)
	# The beam is square to the cube, not to the way out.
	var p := place(at)
	var n: Array = [Vector3(0, p.y, 0), Vector3(0, 0, p.z)] if at < 4 else [Vector3(p.x, 0, 0), Vector3(0, 0, p.z)] if at < 8 else [Vector3(p.x, 0, 0), Vector3(0, p.y, 0)]
	var f := Transform3D(Basis(n[0], n[1], n[0].cross(n[1])), g.origin)
	var dice := _dice(0, at, i)
	if i == 0 or i == SLICES - 1:
		var end := path(0, at, -1.0 if i == 0 else 1.0)
		f.origin = end.origin
		var s := 1.62 + 0.05*(at/4)
		m.box("hull", f, Vector3(s, s, s), 0.5)
		for k in range(3):
			for way in [-1.0, 1.0]:
				var turn := Basis(f.basis[(k + 1) % 3], f.basis[k]*way, f.basis[(k + 1) % 3].cross(f.basis[k]*way))
				var face := Transform3D(turn, f.origin + f.basis[k]*way*s*0.5)
				m.box("armor", _off(face, dice.randf_range(-0.25, 0.25), 0.05, dice.randf_range(-0.25, 0.25)), Vector3(0.8, 0.12, 0.8), dice.randf(), Vector2(0.85, 0.85))
				if (face.origin.normalized()).dot(turn.y) > 0.3 and at % 4 == k:
					_towers(m, face, 1.1, 1.1, 1.1, 9, dice)
		return
	m.box("city", f, Vector3(0.72, 0.72, long*1.01), dice.randf())
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			m.box("armor", _off(f, sx*0.40, sy*0.40, 0), Vector3(0.24, 0.24, long*1.01), dice.randf())
	for k in range(4):
		var turn := Basis(f.basis.z, PI*0.5*k)*f.basis
		var side := Transform3D(turn, f.origin)
		if dice.randf() < 0.6:
			m.box("hull", _off(side, dice.randf_range(-0.1, 0.1), 0.46, dice.randf_range(-0.1, 0.1)), Vector3(0.42, 0.22, long*dice.randf_range(0.45, 0.9)), dice.randf(), Vector2(0.9, 0.9))
		if k < 2 and not hall and dice.randf() < 0.55:      # a terrace, with a town on it
			var deck := _off(side, 0, 0.0, 0)
			var wide := dice.randf_range(0.6, 1.2)
			m.box("hull", _off(deck, 0.45 + wide*0.5, -0.1, 0), Vector3(wide, 0.07, long*0.62), 0.6)
			_towers(m, _off(deck, 0.45 + wide*0.5, -0.06, 0), wide*0.85, long*0.5, 0.45, 5, dice)

static func _ring(m: Mass, at: int, i: int, long: float, kind: int) -> void:
	var t := (i + 0.5)/SLICES*2.0 - 1.0
	var g := path(1, at, t)
	var dice := _dice(1, at, i)
	# A flat band with raised rims; its floor is the outer side, where a turn gives weight.
	m.box("hull", _off(g, 0, 0.10, 0), Vector3(1.10, 0.20, long*1.10), dice.randf())
	for s in [-1.0, 1.0]:
		m.box("armor", _off(g, s*0.60, 0.02, 0), Vector3(0.20, 0.52, long*1.10), dice.randf(), Vector2(0.8, 1.0))
		m.box("city", _off(g, s*0.47, -0.14, 0), Vector3(0.10, 0.34, long*1.06), dice.randf())
		m.box("lamp", _off(g, s*0.605, -0.25, 0), Vector3(0.03, 0.02, long*0.5))
	if kind != 4:
		_towers(m, Transform3D(Basis(-g.basis.x, -g.basis.y, g.basis.z), g.origin), 0.75, long*0.9, 0.55, 8, dice)
	if i % 5 == 2:
		m.box("bronze", _off(g, 0, 0.02, 0), Vector3(1.50, 0.62, long*0.30), 0.5, Vector2(0.9, 0.8))
	if i == 0 or i == SLICES - 1:           # where the quarters are joined
		var e := path(1, at, -1.0 if i == 0 else 1.0)
		m.box("armor", e, Vector3(1.58, 0.74, 0.55), dice.randf(), Vector2(0.86, 0.8))
		m.box("city", _off(e, 0, 0.44, 0), Vector3(0.9, 0.22, 0.34), 0.5, Vector2(0.8, 0.8))

static func _facet(m: Mass, at: int, i: int, long: float) -> void:
	var t := (i + 0.5)/SLICES*2.0 - 1.0
	var g := path(2, at, t)
	var dice := _dice(2, at, i)
	m.box("hull", _off(g, 0, -0.16, 0), Vector3(0.42, 0.40, long*1.02), dice.randf(), Vector2(0.45, 1.0))
	m.box("lamp" if i % 3 == 1 else "bronze", _off(g, 0, 0.06, 0), Vector3(0.07, 0.05, long*0.6))
	var p := place(at)
	for s in [-1.0, 1.0]:
		var n: Vector3 = (p + along(at)*s).normalized()
		var edge := path(2, at, 0.0).origin
		var centre: Vector3 = n*TIP/sqrt(3.0)
		var inward := (centre - edge).normalized()
		var far := edge.distance_to(centre)*(1.0 - absf(t))
		var lie := Basis(inward.cross(n)*(1.0 if inward.cross(n).dot(g.basis.z) > 0.0 else -1.0), n, Vector3.ZERO)
		lie = Basis(inward, n, inward.cross(n))
		var rows := maxi(1, ceili(far/0.95))
		for k in range(rows):
			var from := far*k/rows
			var deep := far/rows
			var here := Transform3D(lie, g.origin + inward*(from + deep*0.5))
			var gate := dice.randf()
			if gate < 0.20 and absf(t) < 0.85:      # open: terraces with towns in them
				m.box("city", _off(here, 0, -0.62, 0), Vector3(deep, 0.10, long), dice.randf())
				_towers(m, _off(here, 0, -0.57, 0), deep*0.8, long*0.8, 0.55, 7, dice)
			else:
				var up := dice.randf_range(-0.07, 0.07)
				m.box("city", _off(here, 0, -0.34 + up, 0), Vector3(deep*0.98, 0.34, long*0.98), dice.randf())
				m.box("armor", _off(here, 0, -0.10 + up, 0), Vector3(deep*0.99, 0.16, long*0.99), dice.randf(), Vector2(0.96, 0.96))
				if dice.randf() < 0.3:
					m.box("armor", _off(here, 0, 0.02 + up, 0), Vector3(deep*0.6, 0.12, long*0.6), dice.randf(), Vector2(0.8, 0.8))

## Half of the hall of a hangar, which goes right through it: as large as great_visit.hpp says.
const HALL_FLOOR := [0.78, 0.68, 0.12]
static func _hall(m: Mass, form: int, at: int, s: float, dice: RandomNumberGenerator) -> void:
	var f := _off(path(form, at, 0.0), 0, HALL_FLOOR[form], 0)
	m.box("deck", _off(f, 0, -0.04, s*0.29), Vector3(1.30, 0.08, 0.58), 0.35)
	m.box("hull", _off(f, 0, -0.33, s*0.24), Vector3(0.80, 0.52, 0.48), 0.5, Vector2(1.45, 1.1))      # what it stands on
	m.box("armor", _off(f, 0, 0.64, s*0.29), Vector3(1.30, 0.08, 0.58), 0.6)
	m.box("armor", _off(f, 0, 0.30, s*0.54), Vector3(1.30, 0.76, 0.08), 0.45)
	# Inside: galleries with windows along the wall, lights under the roof, lamps that lead the way in.
	for y in [0.13, 0.27, 0.41]:
		m.box("city", _off(f, 0, y, s*0.494), Vector3(1.22, 0.085, 0.012), dice.randf())
		m.box("bronze", _off(f, 0, y - 0.052, s*0.488), Vector3(1.24, 0.010, 0.024), 0.5)
	for x in [-0.45, -0.15, 0.15, 0.45]:
		m.box("bay", _off(f, x, 0.596, s*0.22), Vector3(0.05, 0.008, 0.36))
		m.box("bronze", _off(f, x, 0.30, s*0.485), Vector3(0.022, 0.60, 0.030), 0.5)
	for k in range(13):
		for z in [0.13, 0.42]:
			m.box("lamp", _off(f, -0.60 + 0.1*k, 0.002, s*z), Vector3(0.010, 0.004, 0.010))
	for k in range(7):
		var h := dice.randf_range(0.02, 0.05)
		m.box("armor", _off(f, dice.randf_range(-0.55, 0.55), h*0.5, s*0.455), Vector3(dice.randf_range(0.03, 0.09), h, 0.035), dice.randf())
	# The rim of light round both mouths.
	for x in [-0.652, 0.652]:
		m.box("bronze", _off(f, x, 0.30, s*0.52), Vector3(0.03, 0.70, 0.035), 0.4)
		m.box("bronze", _off(f, x, 0.62, s*0.26), Vector3(0.03, 0.035, 0.52), 0.4)
		m.box("bay", _off(f, x*1.02, 0.30, s*0.503), Vector3(0.014, 0.60, 0.010))
		m.box("bay", _off(f, x*1.02, 0.598, s*0.25), Vector3(0.014, 0.010, 0.50))
		m.box("bay", _off(f, x*1.02, 0.0, s*0.25), Vector3(0.014, 0.008, 0.50))
	_towers(m, _off(f, 0, 0.67, s*0.29), 1.1, 0.5, 0.5, 9, dice)

## What the section is for, on the outer side of its hull.
static func _district(m: Mass, form: int, kind: int, at: int, i: int, long: float) -> void:
	var t := (i + 0.5)/SLICES*2.0 - 1.0
	var g := _off(path(form, at, t), 0, [0.70, 0.22, 0.06][form], 0)
	var dice := _dice(form + 3, at, i)
	var inner := i > 0 and i < SLICES - 1
	match kind:
		0:      # furnaces with open mouths, and chimneys
			if not inner: return
			m.box("hull", _off(g, 0, 0.20, 0), Vector3(0.95, 0.42, long*0.9), 0.4, Vector2(0.82, 0.95))
			for s in [-1.0, 1.0]:
				m.box("fire", _off(g, s*0.452, 0.20, 0), Vector3(0.05, 0.16, long*0.55))
				m.lathe("bronze", _off(g, s*0.22, 0.40, 0.0), [Vector2(0.13, 0), Vector2(0.10, 0.35 + 0.25*(i % 2)), Vector2(0.12, 0.38 + 0.25*(i % 2)), Vector2(0.08, 0.38 + 0.25*(i % 2))], 12)
				m.lathe("fire", _off(g, s*0.22, 0.39 + 0.25*(i % 2), 0.0), [Vector2(0.09, 0.37), Vector2(0.001, 0.37)], 12)
		1:      # drums with a ring of blue
			if i % 3 != 1: return
			m.lathe("armor", g, [Vector2(0.62, 0), Vector2(0.66, 0.10), Vector2(0.52, 0.22)], 32)
			m.lathe("blue", g, [Vector2(0.50, 0.22), Vector2(0.50, 0.30)], 32)
			m.ball("bronze", _off(g, 0, 0.30, 0), 0.50, 0.0, 32)
			m.lathe("blue", g, [Vector2(0.36, 0.655), Vector2(0.33, 0.69)], 32)
			for k in range(8):
				var turn := Transform3D(g.basis*Basis(Vector3.UP, TAU*k/8.0), g.origin)
				m.box("hull", _off(turn, 0.56, 0.28, 0), Vector3(0.10, 0.56, 0.06), 0.4, Vector2(0.5, 1.0))
		2:      # tall fins that glow a little with the heat
			for k in range(3):
				var z := (k/3.0 - 0.33)*long
				for s in [-1.0, 1.0]:
					var fin := Transform3D(g.basis*Basis(Vector3.BACK, -s*0.42), g*Vector3(s*0.20, 0.0, z))
					m.box("hull", _off(fin, 0, 0.75, 0), Vector3(0.035, 1.5, 0.24), 0.3, Vector2(0.6, 0.7))
					m.box("ember", _off(fin, 0, 0.50, 0), Vector3(0.045, 0.95, 0.035), 0.3, Vector2(1.0, 0.5))
		3:      # no bells: a field of tiles that throws light and charge back
			var flat := form != 0 or absf(g.basis.z.z) < 0.7
			if not flat and (i > 2 or g.basis.z.z < 0.0) and (i < SLICES - 3 or g.basis.z.z > 0.0): return
			var back := Basis(Vector3.RIGHT, Vector3(0, 0, -1), Vector3.UP)
			if flat:                 # one long field that follows the section
				var out := (Vector3.FORWARD - g.basis.z*g.basis.z.dot(Vector3.FORWARD)).normalized()
				back = Basis(out.cross(g.basis.z), out, g.basis.z)
			var c := path(form, at, t).origin
			for k in range(1 if flat else 4):
				var plate := Transform3D(back, c + back.y*0.95) if flat else Transform3D(back, c + Basis(Vector3.BACK, PI*0.5*k + PI*0.25)*Vector3(1.15, 0, 0))
				var size := Vector2(1.5, 1.5)
				if flat:
					size = Vector2(1.5, long*1.03)
				m.box("armor", _off(plate, 0, 0.0, 0), Vector3(size.x, 0.30, size.y), 0.4, Vector2(0.95, 1.0 if flat else 0.95))
				var nx := maxi(1, roundi(size.x/0.36))
				var ny := maxi(1, roundi(size.y/0.36))
				for a in range(nx):
					for b in range(ny):
						m.lathe("drive", _off(plate, (a + 0.5)/nx*size.x*0.94 - size.x*0.47, 0.155, (b + 0.5)/ny*size.y*0.94 - size.y*0.47), [Vector2(0.135, 0.0), Vector2(0.135, 0.02), Vector2(0.001, 0.02)], 6)
				m.box("hull", Transform3D(back, (plate.origin + c)*0.5 if flat else plate.origin + Vector3(0, 0, 0.4)), Vector3(size.x*0.35, 0.8, size.y*0.8), 0.4)
		4:      # woods and water under glass
			var inside := form == 1
			var bed := Transform3D(Basis(-g.basis.x, -g.basis.y, g.basis.z), path(1, at, t).origin) if inside else g
			var wide := 0.86 if inside else 1.0
			m.box("bed", _off(bed, 0, 0.03, 0), Vector3(wide, 0.08, long*1.05))
			if i % 3 == 1:
				m.box("water", _off(bed, 0.12*sin(at), 0.075, 0), Vector3(wide*0.42, 0.02, long*0.8))
			for k in range(26):
				var r := dice.randf_range(0.03, 0.085)
				var x := dice.randf_range(-0.46, 0.46)*wide
				if i % 3 == 1 and absf(x - 0.12*sin(at)) < wide*0.24: continue
				m.lathe("leaf", _off(bed, x, 0.06, dice.randf_range(-0.5, 0.5)*long), [Vector2(r, 0.0), Vector2(r*1.1, r*0.8), Vector2(r*0.55, r*1.9), Vector2(0.001, r*2.4)], 6)
			var arch: Array = []
			for k in range(9):
				arch.append(Vector2(cos(PI*k/8.0)*wide*0.53, sin(PI*k/8.0)*0.52))
			for k in range(8):
				var a: Vector2 = arch[k]
				var b: Vector2 = arch[k + 1]
				m.quad("glass", bed*Vector3(a.x, a.y, -long*0.53), bed*Vector3(b.x, b.y, -long*0.53), bed*Vector3(b.x, b.y, long*0.53), bed*Vector3(a.x, a.y, long*0.53), bed.basis*Vector3(a.x + b.x, a.y + b.y, 0), Color(0, 0.5, 0))
				var mid := (a + b)*0.5
				var rib := Transform3D(bed.basis*Basis(Vector3.BACK, (b - a).angle()), bed*Vector3(mid.x, mid.y, -long*0.5))
				m.box("bronze", rib, Vector3(a.distance_to(b)*1.06, 0.03, 0.035))
		5:      # halls with lit mouths, and small craft before them
			if not inner: return
			if i == SLICES/2 or i == SLICES/2 - 1:
				_hall(m, form, at, -1.0 if i < SLICES/2 else 1.0, dice)
				return
			m.box("hull", _off(g, 0, 0.24, 0), Vector3(1.30, 0.50, long*0.94), 0.6, Vector2(0.9, 1.0))
			for s in [-1.0, 1.0]:
				m.box("bay", _off(g, s*0.635, 0.20, 0), Vector3(0.05, 0.22, long*0.62))
				m.box("armor", _off(g, s*0.70, 0.07, 0), Vector3(0.30, 0.03, long*0.74))
				if dice.randf() < 0.7:
					m.box("armor", _off(g, s*dice.randf_range(0.9, 1.5), dice.randf_range(0.1, 0.4), dice.randf_range(-0.3, 0.3)), Vector3(0.14, 0.04, 0.05), 0.9, Vector2(0.5, 0.6))
			if i % 2 == 0:
				_towers(m, _off(g, 0, 0.48, 0), 0.6, long*0.6, 0.5, 4, dice)
		6:      # domes with an eye of violet glass
			if i % 2 == 0 or not inner: return
			m.lathe("armor", g, [Vector2(0.44, 0), Vector2(0.48, 0.08), Vector2(0.38, 0.16)], 24)
			m.ball("hull", _off(g, 0, 0.14, 0), 0.36, 0.0)
			var aim := Transform3D(g.basis*Basis(Vector3.RIGHT, dice.randf_range(-0.6, 0.6))*Basis(Vector3.BACK, dice.randf_range(-0.6, 0.6)), g*Vector3(0, 0.20, 0))
			for s in [-1.0, 1.0]:
				m.lathe("armor", _off(aim, s*0.10, 0, 0), [Vector2(0.07, 0.2), Vector2(0.06, 0.95), Vector2(0.085, 0.97), Vector2(0.085, 1.08), Vector2(0.05, 1.08)], 10)
				m.lathe("violet", _off(aim, s*0.10, 0, 0), [Vector2(0.055, 1.06), Vector2(0.001, 1.07)], 10)
			m.lathe("violet", g, [Vector2(0.385, 0.16), Vector2(0.385, 0.18)], 24)

## Part of a section, from one slice to another, as meshes by dress. kind -1: only its hull.
static func section(form: int, kind: int, at: int, from := 0, to := SLICES) -> Dictionary:
	var key := [form, kind, at, from, to]
	if _meshes.has(key):
		return _meshes[key]
	var m := Mass.new()
	var long := path(form, at, 1.0/SLICES).origin.distance_to(path(form, at, -1.0/SLICES).origin)
	for i in range(from, to):
		match form:
			0: _lattice(m, at, i, long, kind == 5 and absi(2*i + 1 - SLICES) < 4)      # nothing before the mouths of a hall
			1: _ring(m, at, i, long, kind)
			2: _facet(m, at, i, long)
		if kind >= 0:
			_district(m, form, kind, at, i, long)
	# The arm of the heart that holds it.
	if from == 0:
		var g := path(form, at, 0.0)
		var reach: float = g.origin.length() - [0.5, 0.3, 0.8][form]
		m.box("hull", Transform3D(g.basis, g.basis.y*(1.0 + reach)*0.5), Vector3(0.16, reach - 1.0, 0.16), 0.4)
		for s in [-1.0, 1.0]:
			m.box("bronze", Transform3D(g.basis, g.basis.y*(1.0 + reach)*0.5 + g.basis.x*s*0.12), Vector3(0.04, reach - 1.0, 0.04), 0.4)
	_meshes[key] = m.meshes()
	return _meshes[key]

static func heart() -> Dictionary:
	if not _meshes.has("heart"):
		var m := Mass.new()
		m.ball("mind", Transform3D.IDENTITY, 0.92, -1.0, 48)
		for k in range(3):
			var turn := Transform3D(Basis([Vector3.RIGHT, Vector3.UP, Vector3.BACK][k], PI*0.5) if k != 1 else Basis.IDENTITY, Vector3.ZERO)
			var r := 1.06 + 0.07*k
			m.lathe("armor", turn, [Vector2(r, -0.11), Vector2(r + 0.10, -0.08), Vector2(r + 0.10, 0.08), Vector2(r, 0.11), Vector2(r - 0.05, 0.0), Vector2(r, -0.11)], 64)
			m.lathe("blue", turn, [Vector2(r + 0.102, -0.015), Vector2(r + 0.102, 0.015)], 64)
		for k in range(12):
			var p := place(k).normalized()
			var side := along(k)
			m.box("bronze", Transform3D(Basis(p.cross(side), p, side), p*1.24), Vector3(0.34, 0.20, 0.34), 0.5, Vector2(0.7, 0.7))
		_meshes["heart"] = m.meshes()
	return _meshes["heart"]

static func stand(under: Node3D, meshes: Dictionary, all_as: Material = null) -> Node3D:
	var node := Node3D.new()
	for what in meshes:
		var part := MeshInstance3D.new()
		part.name = what
		part.mesh = meshes[what]
		part.material_override = all_as if all_as != null else dress(what)
		if all_as != null or what in ["fire", "blue", "ember", "drive", "bay", "violet", "lamp", "glass", "mind"]:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(part)
	under.add_child(node)
	return node

var form := -1
var shown: Array = []            # of each place: [kind, as, slices]
var nodes: Array = []
var core: Node3D

func _init() -> void:
	name = "GreatHull"
	shown.resize(12)
	nodes.resize(12)

## ship: one of the "ships" that native lists. most: sections made new in one go, as each takes a moment.
## True when everything is as it should be.
func follow(ship: Dictionary, most := 1, drawn := true) -> bool:
	if int(ship["form"]) != form:
		form = int(ship["form"])
		for n in nodes:
			if n != null:
				n.queue_free()
		shown.fill(null)
		nodes.fill(null)
	if core == null:
		core = stand(self, heart())
	var orders: Array = ship["orders"]
	for at in range(12):
		var kind := int(ship["built"][at])
		var want: Array = [kind, "solid", SLICES]
		if kind < 0:
			var order := orders.find_custom(func(o): return int(o["at"]) == at)
			var n := int(floorf(float(ship["work"])*SLICES)) if order == 0 else 0
			want = [int(orders[order]["kind"]) if order >= 0 else -1, "grown" if order == 0 and float(ship["way_s"]) <= 0.0 else "asked" if order >= 0 else "open", n]
		if shown[at] == want or not drawn and want[1] != "solid":
			continue
		if most <= 0:
			return false
		most -= 1
		if nodes[at] != null:
			nodes[at].queue_free()
		shown[at] = want
		nodes[at] = Node3D.new()
		add_child(nodes[at])
		if want[2] > 0:
			stand(nodes[at], section(form, want[0], at, 0, want[2]))
		if want[2] < SLICES:
			stand(nodes[at], section(form, want[0], at, want[2], SLICES), _light(want[1], want[0]))
	return true

static func _light(how: String, kind: int) -> Material:
	var key := "light %s %d" % [how, kind]
	if not _dress.has(key):
		var ink: Color = INKS[kind] if kind >= 0 else Color(0.34, 0.60, 0.78)
		_dress[key] = YardParts.ghost().duplicate()
		_dress[key].shader = Shader.new()
		_dress[key].shader.code = YardParts.GHOST.replace("vec3(0.30, 0.66, 0.86)", "vec3(%f, %f, %f)" % [ink.r, ink.g, ink.b]).replace("at.z*9.0", "(at.x + at.y + at.z)*3.0")
		_dress[key].set_shader_parameter("strength", {"open":0.10, "asked":0.22, "grown":0.34}[how])
	return _dress[key]
