extends RefCounted
## What the heavy ship, its yard and the builder bot are made of (docs/SHIPYARD_MK1.md): armoured
## blocks with plates, vents and fittings on them, limbs with pistons, and the dress they wear.
const Prime := preload("res://earned_eye/prime_hull.gd")
const MATS := ["dark", "plate", "gold", "black", "bare", "white", "orange", "lamp", "blue", "window", "lens", "hot", "glass", "leaf", "water", "panel", "soil", "onyx", "seam"]

static var _dress: Dictionary = {}
static var _ghost: ShaderMaterial

const GHOST := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;
uniform float strength = 1.0;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	float lines = smoothstep(0.80, 1.0, sin(at.z*9.0 - TIME*1.6)*0.5 + 0.5);
	ALBEDO = vec3(0.30, 0.66, 0.86);
	ALPHA = (0.035 + 0.42*rim + 0.10*lines)*strength;
}
"""

const HOT := """
shader_type spatial;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float a = atan(at.y, at.x);
	float t = (at.z - 11.45)/0.85 + 0.10*sin(a*5.0 + 1.3) + 0.05*sin(a*17.0);
	vec3 steel = vec3(0.34, 0.33, 0.32);
	vec3 c = mix(steel, vec3(0.42, 0.27, 0.12), smoothstep(0.05, 0.35, t));
	c = mix(c, vec3(0.24, 0.12, 0.27), smoothstep(0.35, 0.58, t));
	c = mix(c, vec3(0.10, 0.19, 0.36), smoothstep(0.58, 0.85, t));
	ALBEDO = c;
	METALLIC = 0.92;
	ROUGHNESS = 0.30 + 0.08*sin(at.z*160.0);
}
"""

static func light(tint: Color, power: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint*0.3
	m.emission_enabled = true
	m.emission = tint
	m.emission_energy_multiplier = power
	return m

static func dress(what: String) -> Material:
	if not _dress.has(what):
		match what:
			"dark": _dress[what] = Prime.metal(Color(0.120, 0.118, 0.116), 0.72, 0.50, 0.45, Color(0.34, 0.33, 0.31), 0.4)
			"plate": _dress[what] = Prime.metal(Color(0.315, 0.305, 0.292), 0.74, 0.43, 0.55, Color(0.50, 0.48, 0.45), 0.5)
			"gold": _dress[what] = Prime.metal(Color(0.40, 0.265, 0.130), 0.90, 0.38, 1.0, Color(0.66, 0.50, 0.32), 0.4)
			"black": _dress[what] = Prime.hose()
			"bare": _dress[what] = Prime.metal(Color(0.47, 0.46, 0.45), 0.95, 0.24, 0.4, Color(0.75, 0.73, 0.70), 0.5)
			"white": _dress[what] = Prime.metal(Color(0.66, 0.655, 0.635), 0.15, 0.42, 0.55, Color(0.42, 0.41, 0.40))
			"onyx": _dress[what] = Prime.metal(Color(0.030, 0.034, 0.044), 0.55, 0.16, 0.25, Color(0.16, 0.18, 0.22), 0.3)
			"orange": _dress[what] = Prime.metal(Color(0.72, 0.27, 0.035), 0.20, 0.42, 0.6, Color(0.55, 0.42, 0.30))
			"lamp": _dress[what] = light(Color(1.0, 0.84, 0.60), 9.0)
			"blue": _dress[what] = light(Color(0.55, 0.80, 1.0), 9.0)
			"seam": _dress[what] = light(Color(0.45, 0.74, 1.0), 2.2)
			"lens": _dress[what] = _lens()
			"hot": _dress[what] = _hot()
			"window": _dress[what] = _pane()
			"glass": _dress[what] = _glass()
			"leaf": _dress[what] = _plain(Color(0.09, 0.27, 0.06), 0.0, 0.75, Color(0.02, 0.07, 0.01))
			"soil": _dress[what] = _plain(Color(0.085, 0.055, 0.035), 0.0, 0.95)
			"water": _dress[what] = _plain(Color(0.03, 0.22, 0.34), 0.0, 0.12, Color(0.01, 0.16, 0.26))
			"panel": _dress[what] = _plain(Color(0.030, 0.036, 0.050), 0.45, 0.30)
	return _dress[what]

## Dark glass: the cabin's light shows through it, faint.
static func _pane() -> StandardMaterial3D:
	var m := light(Color(0.95, 0.74, 0.46), 0.035)
	m.albedo_color = Color(0.02, 0.028, 0.036)
	m.metallic = 0.6
	m.roughness = 0.08
	return m

static func _plain(tint: Color, metallic: float, rough: float, glow := Color.BLACK) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.metallic = metallic
	m.roughness = rough
	if glow != Color.BLACK:
		m.emission_enabled = true
		m.emission = glow
	return m

## Clear glass with a bright edge.
static func _glass() -> StandardMaterial3D:
	var m := _plain(Color(0.62, 0.80, 0.84, 0.13), 0.1, 0.06)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.rim_enabled = true
	m.rim = 0.7
	m.rim_tint = 0.1
	return m

## Coated glass: nearly black, with a violet and green sheen where it turns away.
static func _lens() -> StandardMaterial3D:
	var m := light(Color(0.34, 0.20, 0.52), 0.05)
	m.albedo_color = Color(0.03, 0.02, 0.05)
	m.metallic = 0.7
	m.roughness = 0.05
	m.rim_enabled = true
	m.rim = 0.9
	m.rim_tint = 0.2
	return m

## Metal that has been hot: straw, violet and blue bands towards the mouth.
static func _hot() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = HOT
	var m := ShaderMaterial.new()
	m.shader = shader
	return m

## The same for a crowded ship: many layers of light add up.
static var _faint: ShaderMaterial
static func faint() -> ShaderMaterial:
	if _faint == null:
		_faint = ghost().duplicate()
		_faint.set_shader_parameter("strength", 0.30)
	return _faint

static func ghost() -> ShaderMaterial:
	if _ghost == null:
		var shader := Shader.new()
		shader.code = GHOST
		_ghost = ShaderMaterial.new()
		_ghost.shader = shader
	return _ghost

## One lump being made: a mesh for every dress that it uses.
class Lump:
	var kits: Dictionary = {}
	var swap: Dictionary = {}        # dress -> the one worn instead
	var frame := Transform3D.IDENTITY:
		set(value):
			frame = value
			for kit in kits.values():
				kit.frame = value
	func on(what: String) -> Prime.Kit:
		what = swap.get(what, what)
		if not kits.has(what):
			var kit := Prime.Kit.new()
			kit.stride = 0.16
			kit.frame = frame
			kits[what] = kit
		return kits[what]
	func box(what: String, at: Vector3, size: Vector3, turn := Basis.IDENTITY, bevel := 0.03, tone := 0.5) -> void:
		on(what).box(at, size, turn, tone, bevel)
	func pipe(what: String, points: Array, radius: float, around := 8) -> void:
		on(what).pipe(points, radius, 0.5, around)
	## A straight round bar.
	func bar(what: String, a: Vector3, b: Vector3, radius: float, around := 8) -> void:
		var kit := on(what)
		var was := kit.frame
		var way := (b - a).normalized()
		kit.frame = was*Transform3D(Basis.looking_at(-way, Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT), a)
		kit.turned([Vector3(0.001, 0, 0), Vector3(radius, 0, 0), Vector3(radius, a.distance_to(b), 0), Vector3(0.001, a.distance_to(b), 0)], 0.5, around)
		kit.frame = was
	## A turned part: profile of (radius, along, wear) about the line from at along way.
	func turned(what: String, at: Vector3, way: Vector3, profile: Array, around := 32) -> void:
		var kit := on(what)
		var was := kit.frame
		kit.frame = was*Transform3D(Basis.looking_at(-way, Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT), at)
		kit.turned(profile, 0.5, around)
		kit.frame = was
	func drum(what: String, at: Vector3, way: Vector3, radius: float, long: float, around := 28) -> void:
		var h := long*0.5
		var c := minf(radius, long)*0.10
		turned(what, at, way, [Vector3(0.001, -h, 0), Vector3(radius - c, -h, 1), Vector3(radius, -h + c, 1), Vector3(radius, h - c, 1), Vector3(radius - c, h, 1), Vector3(0.001, h, 0)], around)
	func done(under: Node3D) -> void:
		for what in kits:
			var node := MeshInstance3D.new()
			node.name = what
			node.mesh = kits[what].done()
			node.material_override = dress(what)
			if what in ["lamp", "blue", "seam", "window", "glass"]:
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			under.add_child(node)
	static func dress(what: String) -> Material:
		return (load("res://earned_eye/yard_parts.gd")).dress(what)

## Plates, vents and fittings on a flat piece of hull. turn.y points out of it.
static func field(l: Lump, at: Vector3, turn: Basis, wide: float, long: float, rng: RandomNumberGenerator, cell := 0.95, gold := 0.10) -> void:
	var todo: Array = [Rect2(-wide*0.5, -long*0.5, wide, long)]
	while not todo.is_empty():
		var r: Rect2 = todo.pop_back()
		if maxf(r.size.x, r.size.y) > cell*rng.randf_range(0.9, 1.5):
			var cut := rng.randf_range(0.34, 0.66)
			if r.size.x > r.size.y:
				todo.append(Rect2(r.position, Vector2(r.size.x*cut, r.size.y)))
				todo.append(Rect2(r.position + Vector2(r.size.x*cut, 0), Vector2(r.size.x*(1.0 - cut), r.size.y)))
			else:
				todo.append(Rect2(r.position, Vector2(r.size.x, r.size.y*cut)))
				todo.append(Rect2(r.position + Vector2(0, r.size.y*cut), Vector2(r.size.x, r.size.y*(1.0 - cut))))
			continue
		var mid := r.get_center()
		var w := r.size.x - 0.035
		var d := r.size.y - 0.035
		if w < 0.05 or d < 0.05:
			continue
		var kind := rng.randf()
		var tall := rng.randf_range(0.04, 0.12)
		var here := func(x: float, y: float, z: float) -> Vector3: return at + turn*Vector3(mid.x + x, y, mid.y + z)
		if kind < 0.74:
			var what := "gold" if rng.randf() < gold else "plate" if rng.randf() < 0.70 else "dark"
			l.box(what, here.call(0, tall*0.5, 0), Vector3(w, tall, d), turn, 0.018, rng.randf_range(0.25, 0.75))
			if minf(w, d) > 0.34 and rng.randf() < 0.55:   # a hatch on it
				l.box("dark" if what != "dark" else "plate", here.call(rng.randf_range(-0.1, 0.1)*w, tall + 0.012, rng.randf_range(-0.12, 0.12)*d), Vector3(w*0.52, 0.035, d*0.50), turn, 0.012)
			if minf(w, d) > 0.28:
				for s in [-1.0, 1.0]:
					l.on("bare").bolt(here.call(s*(w*0.5 - 0.06), tall, s*(d*0.5 - 0.06)), turn.y, 0.022, 0.014)
		elif kind < 0.87:     # a vent
			l.box("black", here.call(0, 0.01, 0), Vector3(w, 0.03, d), turn, 0.01)
			var across := w > d
			var n := maxi(3, int(maxf(w, d)/0.11))
			for i in range(n):
				var t := ((i + 0.5)/n - 0.5)*maxf(w, d)
				l.box("plate", here.call(t if across else 0.0, 0.045, 0.0 if across else t), Vector3(0.035 if across else w, 0.06, d if across else 0.035), turn, 0.008)
		else:                 # pipes and a box
			for i in range(2):
				var x := (i - 0.5)*w*0.5
				l.bar("gold" if i == 0 else "black", here.call(x, 0.06, -d*0.5), here.call(x, 0.06, d*0.5), 0.035, 7)
			l.box("dark", here.call(0, 0.08, rng.randf_range(-0.2, 0.2)*d), Vector3(w*0.72, 0.14, d*0.34), turn, 0.02)

## The six ways out of a box, each with its width and length.
static func _faces(size: Vector3) -> Array:
	return [[Vector3.UP, Vector3.RIGHT, size.y, size.x, size.z], [Vector3.DOWN, Vector3.LEFT, size.y, size.x, size.z],
		[Vector3.RIGHT, Vector3.DOWN, size.x, size.y, size.z], [Vector3.LEFT, Vector3.UP, size.x, size.y, size.z],
		[Vector3.BACK, Vector3.RIGHT, size.z, size.x, size.y], [Vector3.FORWARD, Vector3.LEFT, size.z, size.x, size.y]]

## An armoured block: a dark body with its edges cut, and plates on the faces that can be seen.
static func block(l: Lump, at: Vector3, size: Vector3, rng: RandomNumberGenerator, turn := Basis.IDENTITY, bare_sides := [], cell := 0.95, gold := 0.10) -> void:
	l.box("dark", at, size, turn, minf(size.x, minf(size.y, size.z))*0.12)
	var cut := minf(size.x, minf(size.y, size.z))*0.13
	for f in _faces(size):
		if f[0] in bare_sides:
			continue
		var out: Vector3 = f[0]
		var b := Basis(f[1], out, (f[1] as Vector3).cross(out))
		field(l, at + turn*(out*float(f[2])*0.5), turn*b, float(f[3]) - 2.0*cut, float(f[4]) - 2.0*cut, rng, cell, gold)

## A length of eight-sided hull along z with plates on its sides.
static func barrel(l: Lump, at: Vector3, radius: float, long: float, rng: RandomNumberGenerator, sides := [0, 1, 2, 3, 4, 5, 6, 7], cell := 0.95) -> void:
	var flat := radius*2.0*tan(PI/8.0)
	for i in range(8):
		var a := TAU*i/8.0
		var out := Vector3(cos(a), sin(a), 0)
		var b := Basis(Vector3(-sin(a), cos(a), 0), out, Vector3(-sin(a), cos(a), 0).cross(out))
		l.box("dark", at + out*(radius*0.5), Vector3(flat*1.005, radius, long), b, 0.02)
		if i in sides:
			field(l, at + out*radius, b, flat*0.90, long*0.985, rng, cell)

## A lattice between two frames: four long bars and their cross bracing.
static func lattice(l: Lump, from: Vector3, to: Vector3, wide: float, tall: float, bays: int, what := "plate", thick := 0.07) -> void:
	var way := (to - from).normalized()
	var turn := Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT)
	var long := from.distance_to(to)
	var spot := func(x: float, y: float, t: float) -> Vector3: return from + way*long*t + turn*Vector3(x*wide*0.5, y*tall*0.5, 0)
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		l.box(what, spot.call(c.x, c.y, 0.5), Vector3(thick*1.5, thick*1.5, long), turn, thick*0.25)
	for i in range(bays + 1):
		var t := float(i)/bays
		for s in [-1.0, 1.0]:
			l.bar(what, spot.call(-1, s, t), spot.call(1, s, t), thick*0.55, 6)
			l.bar(what, spot.call(s, -1, t), spot.call(s, 1, t), thick*0.55, 6)
			if i < bays:
				var flip := 1.0 if i % 2 == 0 else -1.0
				l.bar(what, spot.call(s, -flip, t), spot.call(s, flip, float(i + 1)/bays), thick*0.45, 6)
				l.bar(what, spot.call(-flip, s, t), spot.call(flip, s, float(i + 1)/bays), thick*0.45, 6)

## One bone of a limb, along -z from its joint: the joint's drum, a boxed beam and its pistons.
static func bone(l: Lump, long: float, w: float, rng: RandomNumberGenerator, skin := "plate", trim := "gold") -> void:
	l.drum("dark", Vector3.ZERO, Vector3.RIGHT, w*0.62, w*1.20)
	for s in [-1.0, 1.0]:
		l.drum(trim, Vector3(s*w*0.63, 0, 0), Vector3.RIGHT, w*0.44, w*0.10)
		l.drum("bare", Vector3(s*w*0.69, 0, 0), Vector3.RIGHT, w*0.20, w*0.10, 16)
		# The cheeks that hold the next joint.
		l.box(skin, Vector3(s*w*0.40, 0, -long*0.17), Vector3(w*0.20, w*0.84, long*0.30), Basis.IDENTITY, w*0.06)
		l.box(skin, Vector3(s*w*0.40, 0, -long*0.90), Vector3(w*0.17, w*0.66, long*0.22), Basis.IDENTITY, w*0.06)
		# A piston above and a hose below.
		l.bar("black", Vector3(s*w*0.24, w*0.46, -long*0.14), Vector3(s*w*0.24, w*0.50, -long*0.50), w*0.11, 10)
		l.bar("bare", Vector3(s*w*0.24, w*0.50, -long*0.50), Vector3(s*w*0.24, w*0.42, -long*0.84), w*0.060, 10)
		l.pipe("black", [Vector3(s*w*0.30, -w*0.30, -long*0.06), Vector3(s*w*0.46, -w*0.58, -long*0.36), Vector3(s*w*0.34, -w*0.46, -long*0.70), Vector3(s*w*0.28, -w*0.26, -long*0.94)], w*0.060, 7)
	l.box("dark", Vector3(0, 0, -long*0.5), Vector3(w*0.62, w*0.62, long*0.84), Basis.IDENTITY, w*0.10)
	for side in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN]:
		var along := Vector3(side.y, -side.x, 0)
		for i in range(3):
			if side.y != 0.0 and i == 1:
				continue
			var z := -long*(0.38 + 0.15*i)
			l.box(trim if rng.randf() < 0.16 else skin, side*w*0.335 + Vector3(0, 0, z), Vector3(w*0.50, w*0.09, long*0.135), Basis(along, side, along.cross(side)), w*0.03, rng.randf_range(0.3, 0.7))
	l.box(trim, Vector3(0, 0, -long*0.80), Vector3(w*0.74, w*0.74, long*0.035), Basis.IDENTITY, w*0.04)

## Where the middle joint of a limb goes: two bones from a to b, bent towards bend.
static func elbow(a: Vector3, b: Vector3, first: float, second: float, bend: Vector3) -> Vector3:
	var way := b - a
	var d := clampf(way.length(), absf(first - second) + 0.01, first + second - 0.01)
	way = way.normalized()
	var side := (bend - way*bend.dot(way)).normalized()
	var along := (first*first + d*d - second*second)/(2.0*d)
	return a + way*along + side*sqrt(maxf(first*first - along*along, 0.0))

## How a bone lies from one joint to the next. bend keeps the drums across the limb.
static func lie(from: Vector3, to: Vector3, bend: Vector3) -> Transform3D:
	var way := (to - from).normalized()
	var up := bend - way*bend.dot(way)
	return Transform3D(Basis.looking_at(way, up if up.length() > 0.01 else Vector3.UP), from)

static func node(under: Node3D, label: String) -> Node3D:
	var n := Node3D.new()
	n.name = label
	under.add_child(n)
	return n
