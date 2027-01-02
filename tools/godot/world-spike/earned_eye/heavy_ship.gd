extends Node3D
## The heavy ship (docs/SHIPYARD_MK1.md): eight modules, each in lumps that the builder bot sets
## in one after the other. Its nose looks along -z, up is +y, starboard +x; the middle is the origin.
const Parts := preload("res://earned_eye/yard_parts.gd")
const ORDER := ["spine", "hold", "port", "starboard", "cooler", "refinery", "bridge", "engine"]
const SHOULDER := Vector3(2.35, 0.75, -4.7)
const UPPER := 5.0
const FORE := 5.8
const DRILL := 2.9                        # from the wrist to the tip

var lumps: Dictionary = {}                # of each module: its nodes, in the order they are set in
var work: Dictionary = {}                 # of each module: where the bot has to reach, one for each lump
var arms: Dictionary = {}                 # port, starboard: {upper, fore, wrist, bit}
var tips: Dictionary = {}                 # where each drill meets the ground, in these axes
var ring: StandardMaterial3D              # the engine's glow
var ring_light: OmniLight3D
var dish: Node3D
var head_lamps: Array[SpotLight3D] = []
var clock := 0.0
var fired := 0.0                          # 0..1, how hard the engine burns

func _init() -> void:
	name = "HeavyShip"

static func _rng(seed_: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	return r

func has(id: String) -> bool:
	return lumps.has(id)

## Makes a module's lumps, hidden, the first time anything asks for them.
func make(id: String) -> void:
	if lumps.has(id):
		return
	lumps[id] = []
	work[id] = []
	call("_" + id) if id not in ["port", "starboard"] else _arm(id)
	for n in lumps[id]:
		n.hide()

func _lump(id: String, l: Parts.Lump, reach: Vector3) -> Node3D:
	var n := Parts.node(self, "%s_%d" % [id, lumps[id].size()])
	l.done(n)
	lumps[id].append(n)
	work[id].append(reach)
	return n

# ------------------------------------------------------------------- the modules

## The pressure hull, the boxed deck on top, and the open lattice that carries everything.
func _spine() -> void:
	var rng := _rng(11)
	var l := Parts.Lump.new()
	Parts.barrel(l, Vector3(0, 0, -2.6), 1.45, 4.2, rng, [0, 1, 3, 4, 5, 7])
	Parts.barrel(l, Vector3(0, 0, 2.5), 1.40, 5.4, rng, [0, 1, 3, 4, 5, 7])
	for z in [-4.75, -0.35, 5.2]:
		l.turned("gold", Vector3(0, 0, z), Vector3.BACK, [Vector3(1.3, -0.16, 0), Vector3(1.66, -0.14, 1), Vector3(1.70, -0.10, 1), Vector3(1.70, 0.10, 1), Vector3(1.66, 0.14, 1), Vector3(1.3, 0.16, 0)], 40)
		l.turned("dark", Vector3(0, 0, z), Vector3.BACK, [Vector3(1.3, -0.30, 0), Vector3(1.60, -0.28, 1), Vector3(1.60, 0.28, 1), Vector3(1.3, 0.30, 0)], 40)
	# The forward bulkhead, closed until the bridge is fixed to it.
	l.drum("plate", Vector3(0, 0, -4.86), Vector3.BACK, 1.34, 0.12, 40)
	l.drum("dark", Vector3(0, 0, -4.95), Vector3.BACK, 0.70, 0.10, 8)
	l.drum("gold", Vector3(0, 0, -5.0), Vector3.BACK, 0.20, 0.10, 20)
	for i in range(12):
		var a := TAU*i/12.0
		l.box("dark" if i % 3 else "gold", Vector3(cos(a)*1.03, sin(a)*1.03, -4.94), Vector3(0.16, 0.30, 0.09), Basis(Vector3.BACK, a), 0.02)
	_lump("spine", l, Vector3(0.6, 1.5, -2.0))
	l = Parts.Lump.new()
	for s in [-1.0, 1.0]:      # the lattices down both sides
		Parts.lattice(l, Vector3(s*1.95, 0.85, -4.4), Vector3(s*1.95, 0.85, 5.3), 0.85, 1.25, 6, "plate", 0.075)
		for i in range(4):
			Parts.block(l, Vector3(s*1.95, 0.85 + rng.randf_range(-0.2, 0.2), -3.4 + 2.4*i), Vector3(0.55, 0.60, rng.randf_range(0.7, 1.2)), rng, Basis.IDENTITY, [], 0.45)
		for y in [0.20, -0.25]:
			l.bar("gold" if y > 0.0 else "bare", Vector3(s*1.62, y, -4.5), Vector3(s*1.62, y, 5.2), 0.075, 9)
	_lump("spine", l, Vector3(-1.8, 1.6, 1.0))
	l = Parts.Lump.new()
	var z := -4.9
	for long in [2.5, 2.2, 1.9, 2.6]:       # the deck: four boxes, no two alike
		Parts.block(l, Vector3(0, 1.98 + rng.randf_range(-0.05, 0.10), z + long*0.5), Vector3(2.35 + rng.randf_range(-0.25, 0.15), 0.95, long - 0.10), rng, Basis.IDENTITY, [Vector3.DOWN], 0.85, 0.07)
		z += long
	for s in [-1.0, 1.0]:
		l.bar("gold", Vector3(s*1.28, 1.66, -4.8), Vector3(s*1.28, 1.66, 4.2), 0.06, 8)
		l.box("blue", Vector3(s*0.75, 2.0, -5.0), Vector3(0.34, 0.12, 0.05))
	_lump("spine", l, Vector3(0.5, 2.5, 0.0))
	l = Parts.Lump.new()       # a crane on the deck, rails and masts
	Parts.lattice(l, Vector3(0.45, 2.70, 0.2), Vector3(0.45, 2.70, 5.4), 0.42, 0.30, 7, "gold", 0.045)
	l.drum("dark", Vector3(0.45, 2.66, 0.3), Vector3.UP, 0.34, 0.5)
	for s in [-1.0, 1.0]:
		l.pipe("black", [Vector3(s*1.0, 2.55, -4.2), Vector3(s*1.15, 2.72, -2.0), Vector3(s*1.05, 2.60, 1.0), Vector3(s*1.2, 2.66, 3.8)], 0.055)
		l.box("lamp", Vector3(s*1.22, 2.30, -4.9), Vector3(0.14, 0.14, 0.10))
	l.bar("bare", Vector3(-0.7, 2.4, 3.6), Vector3(-0.7, 2.95, 3.6), 0.030)
	l.bar("bare", Vector3(-0.9, 2.4, 3.2), Vector3(-0.9, 2.8, 3.2), 0.022)
	_lump("spine", l, Vector3(0.45, 2.9, 3.0))

## Containers in two rows, and the small arms that fill them.
func _hold() -> void:
	var rng := _rng(23)
	for s in [-1.0, 1.0]:
		var l := Parts.Lump.new()
		for i in range(3):
			var at := Vector3(s*2.62, -0.95, -3.0 + 2.72*i)
			var size := Vector3(1.55, 1.55, 2.52)
			l.box("dark", at, size, Basis.IDENTITY, 0.20)
			for e in [-1.0, 1.0]:       # corner irons and the ribs between them
				l.box("plate", at + Vector3(0, 0, e*1.16), Vector3(1.68, 1.68, 0.16), Basis.IDENTITY, 0.20)
				l.box("gold", at + Vector3(s*0.79, e*0.52, 0), Vector3(0.07, 0.10, 2.0), Basis.IDENTITY, 0.02)
			for k in range(5):
				l.box("plate", at + Vector3(s*0.79, 0, -0.84 + 0.42*k), Vector3(0.09, 1.20, 0.13), Basis.IDENTITY, 0.02)
				l.box("plate", at + Vector3(0, 0.79, -0.84 + 0.42*k), Vector3(1.20, 0.09, 0.13), Basis.IDENTITY, 0.02)
			Parts.field(l, at + Vector3(s*0.78, 0, 0), Basis(Vector3(0, -s, 0), Vector3(s, 0, 0), Vector3(0, 0, 1)) if s > 0.0 else Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1)), 1.1, 2.0, rng, 0.8, 0.05)
			l.box("lamp" if i == 1 else "blue", at + Vector3(s*0.87, 0.64, 0.95), Vector3(0.03, 0.09, 0.22))
		for k in range(2):         # held on by
			l.bar("gold", Vector3(s*1.9, 0.02, -2.9 + 5.4*k), Vector3(s*1.2, 0.9, -2.9 + 5.4*k), 0.09)
		l.pipe("gold", [Vector3(s*2.2, -1.85, -4.2), Vector3(s*2.3, -1.92, 0.0), Vector3(s*2.2, -1.85, 4.0)], 0.09)
		_lump("hold", l, Vector3(s*2.3, 0.1, -0.2))
	for s in [-1.0, 1.0]:
		var l := Parts.Lump.new()
		var root := Vector3(s*1.15, -1.45, -4.3)
		var knee := root + Vector3(s*0.75, -1.15, -1.15)
		var hand := knee + Vector3(-s*0.15, -1.35, -0.75)
		for b in [[root, knee, 0.42], [knee, hand, 0.36]]:
			l.frame = Parts.lie(b[0], b[1], Vector3(s, 0.2, -0.5))
			Parts.bone(l, (b[0] as Vector3).distance_to(b[1]), b[2], rng)
		l.frame = Parts.lie(hand, hand + Vector3(0, -1.0, -0.35), Vector3(0, 0, -1))
		_claw(l, 0.50)
		l.frame = Transform3D.IDENTITY
		_lump("hold", l, Vector3(s*1.2, 0.2, -4.0))

## Three curved fingers round a palm, along -z.
static func _claw(l: Parts.Lump, r: float) -> void:
	l.drum("dark", Vector3(0, 0, -r*0.3), Vector3.BACK, r*0.55, r*0.8)
	l.drum("gold", Vector3(0, 0, -r*0.55), Vector3.BACK, r*0.60, r*0.18)
	for i in range(3):
		var a := TAU*i/3.0 + 0.5
		var out := Vector3(cos(a), sin(a), 0)
		var line := [out*r*0.45 + Vector3(0, 0, -r*0.6), out*r*0.95 + Vector3(0, 0, -r*1.1), out*r*0.80 + Vector3(0, 0, -r*1.7), out*r*0.20 + Vector3(0, 0, -r*2.2)]
		for k in range(3):
			var way: Vector3 = line[k + 1] - line[k]
			l.box("plate", (line[k] + line[k + 1])*0.5, Vector3(r*(0.34 - 0.07*k), r*(0.26 - 0.06*k), way.length()*1.12), Basis.looking_at(way, out), 0.02)

## One of the two long arms with its drill. They are set where they belong by pose().
func _arm(id: String) -> void:
	var s := -1.0 if id == "port" else 1.0
	var rng := _rng(31 if s < 0.0 else 37)
	var l := Parts.Lump.new()
	l.drum("dark", Vector3(s*1.75, SHOULDER.y, SHOULDER.z), Vector3.RIGHT, 0.82, 0.9, 36)
	l.drum("gold", Vector3(s*2.05, SHOULDER.y, SHOULDER.z), Vector3.RIGHT, 0.90, 0.22, 36)
	Parts.block(l, Vector3(s*1.55, SHOULDER.y + 0.55, SHOULDER.z + 0.75), Vector3(0.8, 0.8, 1.2), rng, Basis.IDENTITY, [], 0.6)
	_lump(id, l, Vector3(s*1.9, 1.3, -4.0))
	var set_ := {}
	for bone in [["upper", UPPER, 0.92], ["fore", FORE, 0.78]]:
		l = Parts.Lump.new()
		Parts.bone(l, bone[1], bone[2], rng)
		if bone[0] == "fore":
			l.drum("dark", Vector3(0, 0, -FORE), Vector3.RIGHT, 0.46, 0.95)
			l.box("blue", Vector3(0, 0.44, -FORE*0.80), Vector3(0.20, 0.07, 0.12))
		set_[bone[0]] = _lump(id, l, Vector3(s*2.1, 1.7, -4.2))
	l = Parts.Lump.new()       # the wrist and the collar that the drill turns in
	l.drum("gold", Vector3(0, 0, -0.30), Vector3.BACK, 0.50, 0.28, 28)
	l.turned("plate", Vector3(0, 0, -0.45), Vector3.FORWARD, [Vector3(0.42, 0, 0), Vector3(0.70, 0.12, 1), Vector3(0.74, 0.55, 1), Vector3(0.60, 0.70, 1), Vector3(0.40, 0.72, 0)], 12)
	for i in range(6):
		var a := TAU*i/6.0
		var out := Vector3(cos(a), sin(a), 0)
		l.box("gold" if i % 2 == 0 else "dark", out*0.74 + Vector3(0, 0, -0.78), Vector3(0.30, 0.16, 0.52), Basis(Vector3(-out.y, out.x, 0), out, Vector3(0, 0, 1)*signf(1.0)).orthonormalized(), 0.03)
	for s2 in [-1.0, 1.0]:      # two lamps that look at the work
		l.bar("black", Vector3(s2*0.55, 0.50, -0.30), Vector3(s2*0.55, 0.62, -0.95), 0.10, 10)
		l.drum("lamp", Vector3(s2*0.55, 0.625, -0.97), Vector3(0, -0.18, 1).normalized(), 0.085, 0.03, 12)
	var wrist := _lump(id, l, Vector3(s*2.0, 1.6, -4.4))
	var bit := Parts.node(wrist, "Bit")
	l = Parts.Lump.new()       # a stepped cone of toothed rings
	for k in range(8):
		var t := k/7.0
		var r := lerpf(0.60, 0.11, pow(t, 0.85))
		var z := -1.22 - 1.55*t
		l.turned("dark", Vector3(0, 0, z), Vector3.FORWARD, [Vector3(r*0.72, -0.02, 0), Vector3(r, 0.0, 1), Vector3(r*0.97, 0.10, 1), Vector3(r*0.66, 0.24, 0)], 24)
		var n := maxi(4, int(r*22.0))
		for i in range(n):
			var a := TAU*(i + 0.5*k)/n
			var out := Vector3(cos(a), sin(a), 0)
			l.box("bare", out*(r + 0.035) + Vector3(0, 0, z - 0.06), Vector3(0.07, 0.12, 0.11), Basis.looking_at((out*0.55 + Vector3(0, 0, -1)).normalized(), out), 0.014)
	l.turned("bare", Vector3(0, 0, -2.72), Vector3.FORWARD, [Vector3(0.10, 0, 0), Vector3(0.06, 0.12, 1), Vector3(0.002, 0.24, 1)], 10)
	l.done(bit)
	set_["wrist"] = wrist
	set_["bit"] = bit
	arms[id] = set_
	pose(id, _rest(id))

## Tall panels of fins that give the heat away, standing out from both sides.
func _cooler() -> void:
	var rng := _rng(41)
	for s in [-1.0, 1.0]:
		var l := Parts.Lump.new()
		var tilt := Basis(Vector3.BACK, -s*0.42)
		l.frame = Transform3D(tilt, Vector3(s*2.15, 1.55, 2.1))
		for i in range(3):
			var at := Vector3(s*1.35, 0, -2.0 + 2.0*i)
			l.box("black", at, Vector3(2.1, 0.05, 1.74), Basis.IDENTITY, 0.01)
			for e in [-1.0, 1.0]:
				l.box("plate", at + Vector3(0, 0, e*0.92), Vector3(2.35, 0.20, 0.10), Basis.IDENTITY, 0.025)
				l.box("plate", at + Vector3(e*1.12, 0, 0), Vector3(0.11, 0.20, 1.90), Basis.IDENTITY, 0.025)
			for k in range(17):
				l.box("bare", at + Vector3(-1.0 + 0.125*k, 0, 0), Vector3(0.022, 0.15, 1.72), Basis(Vector3.BACK, 0.35), 0.004)
			l.bar("gold", at + Vector3(-1.2, -0.14, -0.75), at + Vector3(1.05, -0.14, -0.75), 0.05)
			l.bar("gold", at + Vector3(-1.2, -0.14, 0.75), at + Vector3(1.05, -0.14, 0.75), 0.05)
		l.bar("dark", Vector3(s*0.10, -0.05, -3.0), Vector3(s*0.10, -0.05, 3.0), 0.17, 14)
		l.frame = Transform3D.IDENTITY
		for k in range(3):
			Parts.block(l, Vector3(s*1.95, 1.58, 0.1 + 2.0*k), Vector3(0.45, 0.35, 0.5), rng, Basis.IDENTITY, [], 0.4)
		_lump("cooler", l, Vector3(s*2.0, 1.9, 2.0))

## Under the belly: hoppers, columns and tanks with their pipes, in an open cage.
func _refinery() -> void:
	var rng := _rng(53)
	var l := Parts.Lump.new()
	for x in [-1.25, 1.25]:
		for z in [-2.6, 0.4, 3.4]:
			l.box("plate", Vector3(x, -2.45, z), Vector3(0.15, 2.0, 0.15))
		l.box("plate", Vector3(x, -3.45, 0.4), Vector3(0.22, 0.20, 6.4))
		l.bar("dark", Vector3(x, -1.5, -2.6), Vector3(x, -3.4, 0.4), 0.05)
		l.bar("dark", Vector3(x, -1.5, 3.4), Vector3(x, -3.4, 0.4), 0.05)
	for z in [-2.6, 0.4, 3.4]:
		l.box("plate", Vector3(0, -3.45, z), Vector3(2.5, 0.18, 0.20))
	_lump("refinery", l, Vector3(1.3, 1.6, 0.4))
	l = Parts.Lump.new()
	l.turned("bare", Vector3(-0.55, -1.5, -1.7), Vector3.DOWN, [Vector3(0.10, 0, 0), Vector3(0.62, 0.05, 1), Vector3(0.64, 0.85, 1), Vector3(0.14, 1.65, 1), Vector3(0.12, 1.9, 0)], 28)
	l.turned("gold", Vector3(-0.55, -1.5, -1.7), Vector3.DOWN, [Vector3(0.60, 0.40, 0), Vector3(0.69, 0.41, 1), Vector3(0.69, 0.52, 1), Vector3(0.60, 0.53, 0)], 28)
	for it in [[0.62, -1.5, 0.44, 1.7], [0.55, 0.3, 0.50, 1.55], [-0.65, 0.5, 0.42, 1.75]]:
		var r: float = it[2]
		var tall: float = it[3]
		l.turned("plate", Vector3(it[0], -1.52, it[1]), Vector3.DOWN, [Vector3(r*0.3, 0, 0), Vector3(r*0.85, 0.08, 1), Vector3(r, 0.24, 1), Vector3(r, tall - 0.24, 1), Vector3(r*0.85, tall - 0.08, 1), Vector3(r*0.3, tall, 0)], 26)
		for t in [0.3, 0.7]:
			l.turned("gold", Vector3(it[0], -1.52 - tall*t, it[1]), Vector3.DOWN, [Vector3(r*0.98, -0.05, 0), Vector3(r + 0.05, -0.04, 1), Vector3(r + 0.05, 0.04, 1), Vector3(r*0.98, 0.05, 0)], 26)
	l.turned("bare", Vector3(0, -2.5, 1.5), Vector3.BACK, [Vector3(0.02, 0, 0), Vector3(0.42, 0.10, 1), Vector3(0.60, 0.34, 1), Vector3(0.60, 1.36, 1), Vector3(0.42, 1.60, 1), Vector3(0.02, 1.70, 0)], 28)
	_lump("refinery", l, Vector3(-1.3, 1.6, 0.0))
	l = Parts.Lump.new()
	for p in [[[-0.55, -3.35, -1.7], [-0.55, -3.25, -0.6], [-0.65, -3.2, 0.5]], [[0.62, -1.9, -1.0], [1.1, -2.1, -0.6], [1.1, -2.9, 0.1], [0.55, -3.1, 0.4]], [[-0.65, -2.0, 0.9], [-1.1, -2.3, 1.3], [-1.05, -2.6, 2.2], [-0.5, -2.6, 2.6]], [[0.95, -1.7, -2.4], [1.18, -2.4, -1.8], [1.1, -3.1, 1.0], [0.6, -3.0, 2.0]], [[0.5, -1.7, 3.1], [0.9, -2.3, 3.0], [0.7, -3.1, 2.4]]]:
		l.pipe("gold" if p.size() > 3 else "bare", p.map(func(v): return Vector3(v[0], v[1], v[2])), 0.095, 10)
	for i in range(5):
		l.drum("dark", Vector3(-1.1 + 0.55*i, -3.25, -2.3 + 0.3*(i % 2)), Vector3.UP, 0.13, 0.25, 12)
	Parts.block(l, Vector3(0, -3.0, 3.1), Vector3(1.6, 0.7, 0.7), rng, Basis.IDENTITY, [Vector3.UP], 0.5)
	for x in [-1.33, 1.33]:
		l.box("lamp", Vector3(x, -3.25, -2.4), Vector3(0.08, 0.10, 0.28))
		l.box("lamp", Vector3(x, -3.25, 1.4), Vector3(0.08, 0.10, 0.28))
	_lump("refinery", l, Vector3(1.4, 1.5, 1.4))

## The angular cabin at the nose: a cage of bronze round dark panes, with light behind them.
func _bridge() -> void:
	var rng := _rng(61)
	var l := Parts.Lump.new()
	Parts.block(l, Vector3(0, 0.10, -5.35), Vector3(2.1, 2.3, 0.9), rng, Basis.IDENTITY, [Vector3.BACK, Vector3.FORWARD], 0.7)
	# Sections of the cabin, back to front: half width at the top, the waist and the floor, and the heights.
	var cuts := [[-5.7, 0.80, 1.18, 0.85, 1.35, 0.25, -1.15], [-6.9, 0.72, 1.08, 0.78, 1.30, 0.10, -1.25], [-7.9, 0.46, 0.80, 0.58, 0.72, -0.20, -1.20], [-8.55, 0.22, 0.50, 0.40, -0.10, -0.55, -1.05]]
	var outline := func(c: Array) -> Array: return [Vector3(-c[1], c[4], c[0]), Vector3(c[1], c[4], c[0]), Vector3(c[2], c[5], c[0]), Vector3(c[3], c[6], c[0]), Vector3(-c[3], c[6], c[0]), Vector3(-c[2], c[5], c[0])]
	for k in range(3):
		var a: Array = outline.call(cuts[k])
		var b: Array = outline.call(cuts[k + 1])
		for i in range(6):
			var j := (i + 1) % 6
			var mid: Vector3 = (a[i] + a[j] + b[i] + b[j])*0.25
			var out := Vector3(mid.x, mid.y - 0.0, -0.35 if k > 0 else 0.0).normalized()
			var glazed: bool = i in [0, 1, 5] and k > 0 or i in [1, 5]
			var inset := func(p: Vector3) -> Vector3: return p.lerp(mid, 0.05) - out*(0.07 if glazed else 0.0)
			l.on("window" if glazed else "plate").quad(inset.call(a[i]), inset.call(a[j]), inset.call(b[j]), inset.call(b[i]), out, Color(0.0, 0.5, 0.0))
			l.bar("gold", a[i], b[i], 0.075, 8)
			l.bar("gold" if k % 2 == 0 else "dark", b[i], b[j], 0.065, 8)
			if glazed:     # glazing bars
				for t in [0.33, 0.67]:
					l.bar("dark", (a[i] as Vector3).lerp(a[j], t), (b[i] as Vector3).lerp(b[j], t), 0.030, 6)
				l.bar("dark", (a[i] as Vector3).lerp(b[i], 0.5), (a[j] as Vector3).lerp(b[j], 0.5), 0.030, 6)
	var last: Array = outline.call(cuts[3])
	for i in range(1, 5):
		l.on("dark").quad(last[0], last[i], last[i + 1], last[0], Vector3.FORWARD, Color(0.0, 0.5, 0.0))
	for s in [-1.0, 1.0]:
		l.box("plate", Vector3(s*1.12, -0.55, -6.3), Vector3(0.20, 0.55, 1.5), Basis(Vector3.UP, s*0.07), 0.05)
		l.box("gold", Vector3(s*1.24, -0.55, -6.3), Vector3(0.06, 0.16, 1.1), Basis(Vector3.UP, s*0.07), 0.02)
	_lump("bridge", l, Vector3(0.5, 1.7, -5.8))
	l = Parts.Lump.new()       # eyes of every kind, over the cabin and under the chin
	for it in [[-0.62, 1.72, -6.0, 0.24], [-0.12, 1.80, -6.15, 0.17], [0.34, 1.70, -6.05, 0.21], [0.76, 1.62, -5.9, 0.14], [-0.34, -1.55, -7.3, 0.22], [0.30, -1.52, -7.4, 0.17]]:
		var at := Vector3(it[0], it[1], it[2])
		l.drum("dark", at + Vector3(0, 0, 0.25), Vector3.BACK, it[3], 0.75, 20)
		l.drum("gold", at + Vector3(0, 0, -0.06), Vector3.BACK, float(it[3])*1.12, 0.10, 20)
		l.drum("lens", at + Vector3(0, 0, -0.135), Vector3.BACK, float(it[3])*0.55, 0.03, 16)
	Parts.block(l, Vector3(0.05, 1.55, -5.5), Vector3(1.9, 0.35, 0.8), rng, Basis.IDENTITY, [], 0.5)
	for s in [-1.0, 1.0]:
		l.box("dark", Vector3(s*0.95, -1.38, -6.5), Vector3(0.36, 0.30, 0.40), Basis.IDENTITY, 0.05)
		l.drum("lamp", Vector3(s*0.95, -1.38, -6.72), Vector3.BACK, 0.12, 0.04, 16)
		var beam := SpotLight3D.new()
		beam.light_color = Color(0.86, 0.93, 1.0)
		beam.light_energy = 3.0
		beam.spot_range = 22.0
		beam.spot_angle = 26.0
		beam.position = Vector3(s*0.95, -1.38, -6.8)
		beam.rotation = Vector3(-0.75, -s*0.15, 0)
		head_lamps.append(beam)
	var n := _lump("bridge", l, Vector3(0.0, 2.0, -5.6))
	for beam in head_lamps:
		n.add_child(beam)
	l = Parts.Lump.new()       # the dish on its mast
	l.bar("dark", Vector3(-1.1, 1.9, -2.6), Vector3(-2.7, 2.15, -2.6), 0.11)
	l.drum("gold", Vector3(-2.75, 2.2, -2.6), Vector3.UP, 0.18, 0.5)
	var stand := _lump("bridge", l, Vector3(-0.9, 2.7, -3.4))
	dish = Parts.node(stand, "Dish")
	dish.position = Vector3(-2.75, 2.55, -2.6)
	l = Parts.Lump.new()
	var bowl: Array = []
	for i in range(9):
		var r := lerpf(0.01, 1.0, i/8.0)
		bowl.append(Vector3(r, 0.12 + 0.36*r*r, 0))
	for i in range(8, -1, -1):
		bowl.append(bowl[i] - Vector3(0, 0.03, 0))
	l.turned("plate", Vector3.ZERO, Vector3.FORWARD, bowl, 36)
	for i in range(3):
		var a := TAU*i/3.0
		l.bar("bare", Vector3(cos(a)*0.85, sin(a)*0.85, -0.38), Vector3(0, 0, -0.92), 0.014, 5)
	l.drum("gold", Vector3(0, 0, -0.93), Vector3.BACK, 0.07, 0.12, 12)
	l.done(dish)
	dish.rotation = Vector3(0.75, 0.5, 0)

## The great engine: ribbed rings of growing width, and the ring of light at its end.
func _engine() -> void:
	var rng := _rng(71)
	var l := Parts.Lump.new()
	Parts.barrel(l, Vector3(0, 0, 6.05), 1.72, 1.5, rng, [0, 1, 2, 3, 4, 5, 6, 7], 0.7)
	l.turned("bare", Vector3(0, 0, 6.8), Vector3.BACK, [Vector3(1.50, -0.05, 0), Vector3(1.62, 0.0, 1), Vector3(1.62, 0.14, 1), Vector3(1.45, 0.20, 0), Vector3(1.45, 0.30, 0), Vector3(1.66, 0.34, 1), Vector3(1.66, 0.50, 1), Vector3(1.45, 0.56, 0), Vector3(1.45, 0.66, 0), Vector3(1.72, 0.70, 1), Vector3(1.72, 0.88, 1), Vector3(1.50, 0.95, 0)], 56)
	_lump("engine", l, Vector3(0.6, 1.8, 6.0))
	l = Parts.Lump.new()
	for band in [[7.75, 1.78, 0.30, "plate"], [8.25, 1.98, 1.35, "dark"], [9.85, 1.92, 0.22, "gold"], [10.15, 2.08, 1.25, "dark"]]:
		var long: float = band[2]
		var r: float = band[1]
		l.turned(band[3], Vector3(0, 0, band[0]), Vector3.BACK, [Vector3(r - 0.4, 0, 0), Vector3(r - 0.08, 0.0, 1), Vector3(r, 0.08, 1), Vector3(r, long - 0.08, 1), Vector3(r - 0.08, long, 1), Vector3(r - 0.4, long, 0)], 56)
		if long > 1.0:
			for i in range(14):        # plates round it, no two rows alike
				var a := TAU*i/14.0
				var wide := rng.randf_range(0.28, 0.40)
				var z0: float = float(band[0]) + 0.14
				var z1: float = float(band[0]) + long - 0.14
				var cut := lerpf(z0, z1, rng.randf_range(0.35, 0.65))
				for span in [[z0, cut - 0.03], [cut + 0.03, z1]]:
					var what := "gold" if rng.randf() < 0.22 else "plate"
					l.on(what).plate(r, r + rng.randf_range(0.06, 0.17), a, a + wide, span[0], span[1], rng.randf_range(0.3, 0.7), 0.02)
	_lump("engine", l, Vector3(-0.6, 2.1, 9.0))
	l = Parts.Lump.new()
	for i in range(10):            # feed lines and pumps over the rings
		var a := TAU*(i + 0.3)/10.0
		var out := Vector3(cos(a), sin(a), 0)
		var line := [out*1.75 + Vector3(0, 0, 6.7), out*2.22 + Vector3(0, 0, 7.6), out*2.30 + Vector3(0, 0, 9.4), out*2.34 + Vector3(0, 0, 11.3)]
		l.pipe("gold" if i % 3 == 0 else "black" if i % 3 == 1 else "bare", line, 0.065 if i % 2 == 0 else 0.045, 8)
		if i % 2 == 0:
			l.box("dark", out*2.28 + Vector3(0, 0, 8.3 + 0.35*(i % 4)), Vector3(0.42, 0.30, 0.66), Basis(Vector3(-out.y, out.x, 0), out, Vector3(-out.y, out.x, 0).cross(out)), 0.05)
	# The mouth: a heavy lip, dark vanes, a bright heart.
	l.turned("hot", Vector3(0, 0, 11.5), Vector3.BACK, [Vector3(1.7, 0, 0), Vector3(2.20, 0.0, 1), Vector3(2.30, 0.10, 1), Vector3(2.30, 0.62, 1), Vector3(2.18, 0.76, 1), Vector3(1.96, 0.76, 1), Vector3(1.90, 0.55, 0), Vector3(1.86, 0.10, 0)], 64)
	l.turned("black", Vector3(0, 0, 11.6), Vector3.BACK, [Vector3(1.88, 0.05, 0), Vector3(0.45, -0.10, 0)], 48)
	for i in range(12):
		var a := TAU*i/12.0
		var out := Vector3(cos(a), sin(a), 0)
		l.box("dark", out*1.12 + Vector3(0, 0, 11.78), Vector3(0.07, 1.35, 0.42), Basis(Vector3(-out.y, out.x, 0), out, Vector3(-out.y, out.x, 0).cross(out)), 0.02)
	l.turned("gold", Vector3(0, 0, 11.7), Vector3.BACK, [Vector3(0.44, 0, 0), Vector3(0.60, 0.05, 1), Vector3(0.60, 0.34, 1), Vector3(0.50, 0.42, 1), Vector3(0.40, 0.30, 0)], 32)
	var n := _lump("engine", l, Vector3(0.5, 2.3, 11.0))
	ring = Parts.light(Color(0.62, 0.80, 1.0), 3.0)
	for it in [[[Vector3(1.90, 0.60, 0), Vector3(1.80, 0.62, 0)], 64], [[Vector3(0.40, 0.25, 0), Vector3(0.002, 0.34, 0)], 32]]:
		var kit := Parts.Prime.Kit.new()
		kit.frame = Transform3D(Basis.IDENTITY, Vector3(0, 0, 11.6))
		kit.turned(it[0], 0.5, it[1])
		var glow := MeshInstance3D.new()
		glow.name = "Glow"
		glow.mesh = kit.done()
		glow.material_override = ring
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(glow)
	ring_light = OmniLight3D.new()
	ring_light.position = Vector3(0, 0, 13.0)
	ring_light.light_color = Color(0.62, 0.80, 1.0)
	ring_light.omni_range = 11.0
	n.add_child(ring_light)

# ------------------------------------------------------------------- how it stands and moves

func _rest(id: String) -> Vector3:
	if tips.has(id):
		return tips[id] + Vector3(0, 1.8, 0)
	return Vector3((-1.0 if id == "port" else 1.0)*3.9, -2.2, -10.6)

## Puts a drill's tip where it should be; the joints follow.
func pose(id: String, tip: Vector3, way := Vector3(0, -1, -0.22)) -> void:
	var a: Dictionary = arms[id]
	var s := -1.0 if id == "port" else 1.0
	way = way.normalized()
	var from := Vector3(s*SHOULDER.x, SHOULDER.y, SHOULDER.z)
	var hand := tip - way*DRILL
	hand = from + (hand - from).limit_length(UPPER + FORE - 0.05)
	var bend := Vector3(s*0.75, 1.0, -0.55)
	var mid := Parts.elbow(from, hand, UPPER, FORE, bend)
	a["upper"].transform = Parts.lie(from, mid, bend)
	a["fore"].transform = Parts.lie(mid, hand, bend)
	a["wrist"].transform = Parts.lie(hand, hand + way, Vector3(0, 0.1, -1))

## share: how much of the module that is being built is there, 0 to 1 over all its lumps.
func show_module(id: String, share: float, ghost := false) -> void:
	make(id)
	var all: Array = lumps[id]
	for i in range(all.size()):
		var n: Node3D = all[i]
		n.visible = ghost or share*all.size() >= i + 1.0 - 1e-6
		if id not in ["port", "starboard"] or i == 0:
			n.position = Vector3.ZERO
		_dress(n, ghost)

## The one the bot holds: there, though not fast yet.
func show_lump(id: String, i: int) -> void:
	lumps[id][i].show()
	_dress(lumps[id][i], false)

static func _dress(n: Node, ghost: bool) -> void:
	if n.has_meta("ghost") and n.get_meta("ghost") == ghost or not n.has_meta("ghost") and not ghost:
		return
	n.set_meta("ghost", ghost)
	for c in n.find_children("*", "", true, false):
		if c is MeshInstance3D:
			if not c.has_meta("dress"):
				c.set_meta("dress", c.material_override)
			c.material_override = Parts.ghost() if ghost else c.get_meta("dress")
		elif c is Light3D:
			c.visible = not ghost

func step(on: Dictionary, delta: float) -> void:
	clock += delta
	for id in arms:
		if on.get(id, false) and tips.has(id):
			var t := clock*0.31 + (0.0 if id == "port" else 2.1)
			pose(id, tips[id] + Vector3(sin(t)*0.35, -0.25 + 0.20*sin(t*2.3), cos(t*0.7)*0.35), Vector3(0.05*sin(t), -1, -0.20 + 0.05*cos(t)))
			arms[id]["bit"].rotation.z += delta*5.0
		else:
			pose(id, _rest(id))
	if dish != null and on.get("bridge", false):
		dish.rotation.y = 0.5 + 0.8*sin(clock*0.07)
	if ring != null:
		ring.emission_energy_multiplier = lerpf(1.6 + 0.25*sin(clock*1.3), 26.0 + 3.0*sin(clock*41.0), fired)
		ring_light.light_energy = lerpf(0.9, 14.0, fired)
