extends Node3D
## A ship as it is drawn (docs/SHIP_DESIGN_MK1.md, docs/SHIP_FORMS_MK1.md): body parts on large
## bronze collars, nose at -z, the beams that hold them in any form but a line, and what hangs on the
## small collars. Every part is modelled once, at size 1; where it goes comes from the simulation.
const Parts := preload("res://earned_eye/yard_parts.gd")
const R := 1.5                            # of the large collars
const BACK := Vector3(0, 0, 1)
## Newer makes wear other metal (docs/SHIP_MAKES_MK1.md): white shells and steel, then black glass and light.
const WEAR := {2:{"plate":"white", "gold":"bare"}, 3:{"plate":"onyx", "dark":"onyx", "gold":"bare"}}
const OUT := [Vector3.UP, Vector3.RIGHT, Vector3.DOWN, Vector3.LEFT]     # top, starboard, bottom, port

static var made: Dictionary = {}          # id -> Node3D, to copy from
var kinds: Dictionary = {}                # id -> what the simulation says of it
var drawing: Dictionary = {}
var body: Array[Node3D] = []
var outside: Array[Node3D] = []
var seats: Array[Transform3D] = []        # of each body part, from its fore end, at size 1
var beams: Node3D                         # null in a line
var beams_kg := 0.0
var long := 0.0                           # of all of it, at size 1
var wide := 3.8                           # how far it reaches from its axis to the side, at size 1
var tall := 3.8                           # and up or down
var sim_: Object

func _init() -> void:
	name = "DrawnShip"

func learn(sim: Object) -> void:
	sim_ = sim
	for p in sim.get_drawing_parts():
		kinds[p["id"]] = p

## Where a small collar is and which way is out, in this node's axes.
func collar(on: int, row: int, side: int) -> Transform3D:
	var kind: Dictionary = kinds[drawing["body"][on]]
	var out: Vector3 = OUT[side]
	return seats[on]*Transform3D(Basis(out.cross(BACK), out, BACK), out*R + BACK*float(kind["long_m"])*(row + 0.5)/int(kind["collars"]))

func show_drawing(d: Dictionary) -> void:
	drawing = d
	for n in body + outside:
		n.queue_free()
	body.clear()
	outside.clear()
	if beams != null:
		beams.queue_free()
		beams = null
	order.clear()
	_on = -1
	var frame: Dictionary = sim_.get_drawing_frame(d)
	seats.assign(frame["seats"])
	long = float(frame["long_m"])
	wide = 3.8
	tall = 3.8
	for i in range(d["body"].size()):
		var n := _copy(d["body"][i])
		n.transform = seats[i]
		body.append(n)
		for z in [0.0, float(kinds[d["body"][i]]["long_m"])]:
			var end: Vector3 = seats[i]*(BACK*z)
			wide = maxf(wide, absf(end.x) + R)
			tall = maxf(tall, absf(end.y) + R)
	if not frame["beams"].is_empty():
		_beams(frame)
	for f in d["outside"]:
		var n := _copy(f["part"])
		n.transform = collar(int(f["on"]), int(f["row"]), int(f["side"]))
		outside.append(n)
	scale = Vector3.ONE*float(d["size"])

## From the nose aft, each body part with what hangs on it, and how much of the work is done when it
## is on: [{node, until}]. What is not on yet stands there as a drawing in light.
var order: Array = []
var _on := -1
## fresh: which parts are new, along the body and then outside; the others were on the ship before, and
## stand from the beginning. beams_old: so do the beams.
func grow(share: float, fresh: Array = [], beams_old := false) -> void:
	if order.is_empty():
		var sum := 0.0
		var old := func(i: int) -> bool: return i < fresh.size() and not fresh[i]
		for i in range(body.size()):
			if old.call(i):
				order.append({"node":body[i], "until":0.0})
		for k in range(outside.size()):
			if old.call(body.size() + k):
				order.append({"node":outside[k], "until":0.0})
		if beams != null and beams_old:
			order.append({"node":beams, "until":0.0})
		for i in range(body.size()):
			if not old.call(i):
				sum += _mass(drawing["body"][i])
				order.append({"node":body[i], "until":sum})
			for k in range(outside.size()):
				if int(drawing["outside"][k]["on"]) == i and not old.call(body.size() + k):
					sum += _mass(drawing["outside"][k]["part"])
					order.append({"node":outside[k], "until":sum})
			if beams != null and not beams_old and i == heart():     # first what holds the rest
				sum += beams_kg
				order.append({"node":beams, "until":sum})
		for o in order:
			o["until"] /= maxf(sum, 1e-6)
	var on := order.filter(func(o): return share >= float(o["until"]) - 1e-9).size()
	if on == _on:
		return
	_on = on
	for i in range(order.size()):
		_dress(order[i]["node"], i >= on)

## The part that is being made, null when the ship is whole.
func in_hand() -> Node3D:
	return order[_on]["node"] if _on >= 0 and _on < order.size() else null

## The part that the others are built round.
func heart() -> int:
	return 1 if kinds[drawing["body"][0]]["place"] == "nose" and drawing["body"].size() > 1 else 0

## Girders between the parts, and a lid on every end that nothing is joined to.
func _beams(frame: Dictionary) -> void:
	beams = Node3D.new()
	add_child(beams)
	beams_kg = 0.0
	var l := Parts.Lump.new()
	for b in frame["beams"]:
		var a: Vector3 = b["a"]
		var to: Vector3 = b["b"]
		var r := float(b["r"])
		var far := a.distance_to(to)
		if far < 0.01:
			continue
		var way := (to - a)/far
		beams_kg += float(frame["beam_kg_m"])*far*pow(r/0.5, 2.0)
		if r >= 0.7:                      # an arm of a star
			Parts.lattice(l, a, to, 1.25, 1.25, maxi(1, roundi(far/0.9)), "plate", 0.09)
			l.bar("dark", a, to, 0.34, 18)
		elif r >= 0.48 and far < 1.3:     # a joint in a ring
			l.drum("dark", (a + to)*0.5, way, 0.96, far + 0.1, 32)
			for t in [0.25, 0.75]:
				l.drum("gold", a.lerp(to, t), way, 1.03, minf(0.10, far*0.2), 32)
		elif r >= 0.4:
			Parts.lattice(l, a, to, 0.78, 0.78, maxi(1, roundi(far/0.8)), "plate", 0.07)
			l.bar("dark", a, to, 0.20, 14)
		else:
			l.bar("plate", a, to, r*0.62, 14)
			for t in [minf(0.18/far, 0.5), 1.0 - minf(0.18/far, 0.5)]:
				l.drum("gold", a.lerp(to, t), way, r*0.95, 0.16, 20)
	var ends: Array[Vector3] = []
	for i in range(seats.size()):
		ends.append(seats[i].origin)
		ends.append(seats[i]*(BACK*float(kinds[drawing["body"][i]]["long_m"])))
	for i in range(ends.size()):
		var place: String = kinds[drawing["body"][i/2]]["place"]
		if (place == "nose" and i % 2 == 0) or (place == "stern" and i % 2 == 1):
			continue
		var joined := false
		for j in range(ends.size()):
			joined = joined or j/2 != i/2 and ends[i].distance_to(ends[j]) < 0.05
		if not joined:
			_lid(l, ends[i], seats[i/2].basis.z*(1.0 if i % 2 else -1.0))
	l.done(beams)

static func _lid(l: Parts.Lump, at: Vector3, out: Vector3) -> void:
	l.turned("plate", at, out, [Vector3(1.22, -0.02, 0), Vector3(1.14, 0.10, 1), Vector3(0.80, 0.20, 1), Vector3(0.52, 0.24, 1), Vector3(0.50, 0.20, 0), Vector3(0.001, 0.20, 0)], 40)
	l.turned("gold", at, out, [Vector3(0.40, 0.19, 0), Vector3(0.44, 0.26, 1), Vector3(0.52, 0.26, 1), Vector3(0.56, 0.20, 0)], 32)
	l.drum("window", at + out*0.205, out, 0.40, 0.02, 24)

func _mass(id: String) -> float:
	return float(kinds[id]["iron_kg"]) + float(kinds[id]["heavy_kg"])

static func _dress(n: Node, ghost: bool) -> void:
	for c in n.find_children("*", "GeometryInstance3D", true, false):
		if not c.has_meta("dress"):
			c.set_meta("dress", c.material_override)
		c.material_override = Parts.faint() if ghost else c.get_meta("dress")
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if ghost else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func _copy(id: String) -> Node3D:
	if not made.has(id) or not is_instance_valid(made[id]):
		made[id] = model(id, float(kinds[id]["long_m"]), kinds[id]["place"])
	var n: Node3D = made[id].duplicate()
	add_child(n)
	return n

## The copies to copy from belong to no scene, so they have to be let go by hand.
static func forget() -> void:
	for n in made.values():
		if is_instance_valid(n):
			n.free()
	made.clear()

static func make_of(id: String) -> int:
	return int(id.right(1)) if id.right(1) in ["2", "3"] else 1

static func base(id: String) -> String:
	return id.left(-1) if make_of(id) > 1 else id

static func _rng(seed_: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	return r

static func model(called: String, l_m: float, place: String) -> Node3D:
	var id := base(called)
	var make := make_of(called)
	var n := Node3D.new()
	n.name = called.capitalize().replace(" ", "")
	var l := Parts.Lump.new()
	l.swap = WEAR.get(make, {})
	var rng := _rng(hash(id) % 100000)
	if place == "outside":
		_foot(l)
	else:
		if place != "nose":
			_ring(l, 0.0)
		if place != "stern":
			_ring(l, l_m)
		for side in range(4):        # a seat under each small collar
			var rows := {"frame":2, "spine":4}.get(id, 1) as int
			for row in range(rows):
				var out: Vector3 = OUT[side]
				var at := out*(R - 0.16) + BACK*l_m*(row + 0.5)/rows
				l.drum("dark", at, out, 0.34, 0.26, 20)
				l.drum("gold", out*(R - 0.02) + BACK*l_m*(row + 0.5)/rows, out, 0.30, 0.07, 24)
	match id:
		"head": _head(l, l_m, rng)
		"cabin": _cabin(l, l_m, rng)
		"mind": _mind(l, l_m, rng)
		"reactor": _reactor(l, l_m, rng)
		"frame", "spine": _frame(l, l_m, rng)
		"tank": _tank(l, l_m)
		"hold": _hold(l, l_m, rng)
		"garden": _garden(l, l_m, rng)
		"lab": _lab(l, l_m)
		"engine": _engine(l, l_m, rng)
		"twin": _twin(l, l_m, rng)
		"dish": _dish(l)
		"radiator": _radiator(l)
		"solar": _solar(l)
		"arm": _arm(l, rng)
		"bay": _bay(l, rng)
		"guard": _guard(l, rng)
		"leg": _leg(l)
		"jets": _jets(l)
		"pod": _pod(l)
	if make > 1:
		_newer(l, make, l_m, place)
	l.done(n)
	return n

## What tells a newer make apart: lines of light, and from the third on smooth shoulders and ribs.
static func _newer(l: Parts.Lump, make: int, l_m: float, place: String) -> void:
	if place == "outside":
		for k in range(make - 1):
			l.turned("seam", Vector3.UP*(0.10 + 0.07*k), Vector3.UP, [Vector3(0.26, -0.012, 0), Vector3(0.292, -0.012, 0), Vector3(0.292, 0.012, 0), Vector3(0.26, 0.012, 0)], 32)
		return
	var ends: Array = []
	if place != "nose":
		ends.append([0.0, 1.0])
	if place != "stern":
		ends.append([l_m, -1.0])
	for e in ends:
		var inward: Vector3 = BACK*float(e[1])
		for k in range(make - 1):
			l.turned("seam", BACK*float(e[0]) + inward*(0.105 + 0.06*k), inward, [Vector3(1.40, -0.010, 0), Vector3(1.512, -0.010, 0), Vector3(1.512, 0.010, 0), Vector3(1.40, 0.010, 0)], 56)
		if make > 2:
			l.turned("onyx", BACK*float(e[0]), inward, [Vector3(1.20, 0.20, 0), Vector3(1.49, 0.20, 1), Vector3(1.47, 0.28, 1), Vector3(1.36, 0.50, 1), Vector3(1.30, 0.56, 0)], 56)
	if make > 2:
		var from := 0.6 if place != "nose" else l_m*0.6
		var to := l_m - 0.6 if place != "stern" else l_m*0.4
		for i in range(4):
			var out := Vector3(cos(PI*0.25 + PI*0.5*i), sin(PI*0.25 + PI*0.5*i), 0)
			if to > from + 0.2:
				l.bar("onyx", out*1.34 + BACK*from, out*1.34 + BACK*to, 0.085, 12)
				l.bar("seam", out*1.415 + BACK*from, out*1.415 + BACK*to, 0.018, 6)

# ------------------------------------------------------------------ what joins them

static func _ring(l: Parts.Lump, z: float) -> void:
	l.turned("gold", BACK*z, BACK, [Vector3(1.18, -0.07, 0), Vector3(1.48, -0.07, 1), Vector3(1.52, -0.04, 1), Vector3(1.52, 0.04, 1), Vector3(1.48, 0.07, 1), Vector3(1.18, 0.07, 0)], 48)
	for i in range(16):
		var a := TAU*(i + 0.5)/16.0
		l.box("dark", Vector3(cos(a), sin(a), 0)*1.50 + BACK*z, Vector3(0.10, 0.09, 0.20), Basis(BACK, a - PI*0.5), 0.02)

static func _foot(l: Parts.Lump) -> void:
	l.drum("gold", Vector3.UP*0.04, Vector3.UP, 0.27, 0.08, 24)
	l.drum("dark", Vector3.UP*0.15, Vector3.UP, 0.19, 0.16, 16)

# ------------------------------------------------------------------ along the body

static func _shell(l: Parts.Lump, from: float, to: float, r: float, rng: RandomNumberGenerator, sides := [0, 1, 2, 3, 4, 5, 6, 7]) -> void:
	Parts.barrel(l, BACK*(from + to)*0.5, r, to - from, rng, sides, 0.85)

static func _head(l: Parts.Lump, long_: float, rng: RandomNumberGenerator) -> void:
	_shell(l, 1.25, long_ - 0.08, 1.24, rng)
	l.turned("dark", Vector3.ZERO, BACK, [Vector3(0.50, 0.25, 0), Vector3(0.74, 0.30, 1), Vector3(1.05, 0.80, 1), Vector3(1.20, 1.30, 0)], 40)
	for i in range(8):           # armour that leans in to the eye
		var a := TAU*(i + 0.5)/8.0
		var out := Vector3(cos(a), sin(a), 0)
		var way := (out*0.48 + BACK*1.0).normalized()
		l.box("plate" if i % 3 else "gold", out*1.03 + BACK*0.80, Vector3(0.70, 0.10, 1.0), Basis(Vector3(-out.y, out.x, 0), out - way*out.dot(way), way).orthonormalized(), 0.03, rng.randf_range(0.3, 0.7))
	l.turned("gold", Vector3.ZERO, BACK, [Vector3(0.44, 0.10, 0), Vector3(0.56, 0.10, 1), Vector3(0.60, 0.16, 1), Vector3(0.58, 0.40, 0)], 40)
	l.turned("bare", Vector3.ZERO, BACK, [Vector3(0.34, 0.16, 0), Vector3(0.45, 0.14, 1), Vector3(0.45, 0.36, 0)], 36)
	l.turned("lens", Vector3.ZERO, BACK, [Vector3(0.001, 0.12, 0), Vector3(0.16, 0.145, 0), Vector3(0.28, 0.20, 0), Vector3(0.36, 0.30, 0)], 36)
	for s in [-1.0, 1.0]:
		l.drum("dark", Vector3(s*0.72, 0.42, 0.42), BACK, 0.15, 0.30, 18)
		l.drum("lens", Vector3(s*0.72, 0.42, 0.265), BACK, 0.11, 0.02, 18)
		l.box("lamp", Vector3(s*0.74, -0.34, 0.40), Vector3(0.20, 0.16, 0.05))

static func _cabin(l: Parts.Lump, long_: float, rng: RandomNumberGenerator) -> void:
	_shell(l, 2.2, long_ - 0.08, 1.22, rng)
	var cuts := [[0.10, 0.50, -0.70], [0.85, 0.86, -0.95], [2.25, 1.14, -1.10]]
	var line := func(c: Array) -> Array:
		var w: float = c[1]
		return [Vector3(-w*0.55, w, c[0]), Vector3(w*0.55, w, c[0]), Vector3(w, w*0.25, c[0]), Vector3(w*0.7, c[2], c[0]), Vector3(-w*0.7, c[2], c[0]), Vector3(-w, w*0.25, c[0])]
	for k in range(2):
		var a: Array = line.call(cuts[k])
		var b: Array = line.call(cuts[k + 1])
		for i in range(6):
			var j := (i + 1) % 6
			var mid: Vector3 = (a[i] + a[j] + b[i] + b[j])*0.25
			var out := Vector3(mid.x, mid.y, -0.3).normalized()
			l.on("window" if i in [0, 1, 5] else "plate").quad(a[i], a[j], b[j], b[i], out, Color(0.0, 0.5, 0.0))
			l.bar("gold", a[i], b[i], 0.055, 8)
			l.bar("gold", a[i], a[j], 0.050, 8)
			if i in [0, 1, 5]:
				l.bar("dark", (a[i] + a[j])*0.5, (b[i] + b[j])*0.5, 0.028, 6)
	var front: Array = line.call(cuts[0])
	for i in range(1, 5):
		l.on("window").quad(front[0], front[i], front[mini(i + 1, 5)], front[0], Vector3.FORWARD, Color(0.0, 0.5, 0.0))
	for s in [-1.0, 1.0]:
		l.drum("lamp", Vector3(s*0.36, -0.86, 0.34), BACK, 0.12, 0.08, 16)

static func _mind(l: Parts.Lump, long_: float, rng: RandomNumberGenerator) -> void:
	_shell(l, 0.08, long_ - 0.08, 1.20, rng, [0, 2, 4, 6])
	for i in range(4):           # racks behind slits of light
		var a := PI*0.25 + PI*0.5*i
		var out := Vector3(cos(a), sin(a), 0)
		var turn := Basis(Vector3(-out.y, out.x, 0), out, BACK*-1.0).orthonormalized()
		for k in range(5):
			var z := long_*(0.20 + 0.15*k)
			l.box("plate", out*1.24 + BACK*z, Vector3(0.84, 0.12, 0.17), turn, 0.02, rng.randf_range(0.3, 0.7))
			l.box("blue" if (k + i) % 3 else "lamp", out*1.305 + BACK*z + turn.x*rng.randf_range(-0.25, 0.25), Vector3(0.16, 0.02, 0.05), turn, 0.004)

static func _reactor(l: Parts.Lump, long_: float, rng: RandomNumberGenerator) -> void:
	_shell(l, 0.08, 0.95, 1.22, rng)
	l.drum("dark", BACK*(long_*0.66), BACK, 0.74, long_*0.62, 36)
	for k in range(5):
		l.turned("gold" if k % 2 == 0 else "bare", BACK*(1.12 + 0.28*k), BACK, [Vector3(0.72, -0.05, 0), Vector3(0.86, -0.04, 1), Vector3(0.86, 0.04, 1), Vector3(0.72, 0.05, 0)], 36)
	for i in range(8):           # the heat goes out through these
		var a := TAU*(i + 0.5)/8.0
		var out := Vector3(cos(a), sin(a), 0)
		l.pipe("gold" if i % 2 else "black", [out*1.05 + BACK*0.95, out*1.16 + BACK*1.35, out*1.12 + BACK*2.0, out*1.20 + BACK*(long_ - 0.06)], 0.065, 9)
	Parts.lattice(l, BACK*0.95, BACK*(long_ - 0.06), 1.62, 1.62, 2, "plate", 0.07)
	l.box("lamp", Vector3(0.62, 0.62, 1.0).normalized()*0.0 + Vector3(0.90, 0.90, 0.5), Vector3(0.22, 0.05, 0.22), Basis(BACK, -PI*0.25))

static func _frame(l: Parts.Lump, long_: float, rng: RandomNumberGenerator) -> void:
	var bays := int(round(long_/1.2))
	Parts.lattice(l, BACK*0.05, BACK*(long_ - 0.05), 1.78, 1.78, bays, "plate", 0.085)
	l.bar("dark", BACK*0.05, BACK*(long_ - 0.05), 0.30, 18)
	for i in range(4):
		var a := PI*0.5*i + 0.35
		var out := Vector3(cos(a), sin(a), 0)*0.46
		l.bar("gold" if i % 2 else "black", out + BACK*0.05, out + BACK*(long_ - 0.05), 0.065, 9)
	for k in range(bays):
		Parts.block(l, Vector3(0.0, -0.55 if k % 2 else 0.55, 0.6 + 1.2*k), Vector3(0.62, 0.40, 0.62), rng, Basis.IDENTITY, [], 0.5)
	if bays > 2:                 # a stiff ring halfway
		l.turned("plate", BACK*long_*0.5, BACK, [Vector3(1.0, -0.22, 0), Vector3(1.30, -0.20, 1), Vector3(1.30, 0.20, 1), Vector3(1.0, 0.22, 0)], 8)

static func _tank(l: Parts.Lump, long_: float) -> void:
	l.turned("bare", Vector3.ZERO, BACK, [Vector3(0.30, 0.06, 0), Vector3(0.90, 0.16, 1), Vector3(1.24, 0.50, 1), Vector3(1.30, 0.80, 1), Vector3(1.30, long_ - 0.80, 1), Vector3(1.24, long_ - 0.50, 1), Vector3(0.90, long_ - 0.16, 1), Vector3(0.30, long_ - 0.06, 0)], 56)
	for z in [0.85, long_*0.5, long_ - 0.85]:
		l.turned("gold", BACK*z, BACK, [Vector3(1.28, -0.06, 0), Vector3(1.345, -0.05, 1), Vector3(1.345, 0.05, 1), Vector3(1.28, 0.06, 0)], 56)
	for i in range(4):
		var a := PI*0.25 + PI*0.5*i
		var out := Vector3(cos(a), sin(a), 0)
		l.bar("dark", out*1.32 + BACK*0.05, out*1.32 + BACK*(long_ - 0.05), 0.075, 9)
		l.box("gold", out*1.37 + BACK*long_*0.5, Vector3(0.24, 0.10, 0.36), Basis(BACK, a - PI*0.5), 0.02)

static func _hold(l: Parts.Lump, long_: float, rng: RandomNumberGenerator) -> void:
	Parts.lattice(l, BACK*0.05, BACK*(long_ - 0.05), 2.02, 2.02, 2, "plate", 0.09)
	for x in [-0.47, 0.47]:
		for y in [-0.47, 0.47]:
			var at := Vector3(x, y, long_*0.5)
			Parts.block(l, at, Vector3(0.88, 0.88, long_ - 0.35), rng, Basis.IDENTITY, [Vector3.FORWARD, Vector3.BACK], 0.9, 0.16)
			for e in [-1.0, 1.0]:
				l.box("gold", at + BACK*e*(long_*0.5 - 0.30), Vector3(0.96, 0.96, 0.10), Basis.IDENTITY, 0.06)

## Glass over a bed of earth, ribs round it, and light from above.
static func _glazed(l: Parts.Lump, long_: float) -> void:
	l.turned("glass", Vector3.ZERO, BACK, [Vector3(1.24, 0.10, 0), Vector3(1.24, long_ - 0.10, 0)], 48)
	var n := int(long_/0.8)
	for k in range(n + 1):
		l.turned("plate" if k % n else "dark", BACK*lerpf(0.14, long_ - 0.14, float(k)/n), BACK, [Vector3(1.20, -0.045, 0), Vector3(1.30, -0.04, 1), Vector3(1.30, 0.04, 1), Vector3(1.20, 0.045, 0)], 48)
	for a in [PI*0.25, PI*0.75, PI*1.25, PI*1.75]:
		var out := Vector3(cos(a), sin(a), 0)
		l.bar("gold", out*1.30 + BACK*0.1, out*1.30 + BACK*(long_ - 0.1), 0.045, 8)
	l.box("lamp", Vector3(0, 1.13, long_*0.5), Vector3(0.12, 0.03, long_*0.72), Basis.IDENTITY, 0.01)

static func _garden(l: Parts.Lump, long_: float, rng: RandomNumberGenerator) -> void:
	_glazed(l, long_)
	l.box("dark", Vector3(0, -0.72, long_*0.5), Vector3(1.80, 0.30, long_ - 0.30), Basis.IDENTITY, 0.05)
	l.box("soil", Vector3(0, -0.55, long_*0.5), Vector3(1.70, 0.08, long_ - 0.40), Basis.IDENTITY, 0.03)
	for i in range(int(long_*22.0)):      # leaves in tufts
		var at := Vector3(rng.randf_range(-0.74, 0.74), -0.52, rng.randf_range(0.35, long_ - 0.35))
		var tall := rng.randf_range(0.18, 0.85)*(1.0 - 0.45*absf(at.x))
		for k in range(4):
			var a := rng.randf()*TAU
			var lean := Vector3(cos(a)*0.55, 1.0, sin(a)*0.55).normalized()
			l.box("leaf", at + lean*tall*0.55, Vector3(0.15, tall, 0.02), Basis(Quaternion(Vector3.UP, lean))*Basis(Vector3.UP, a), 0.008, rng.randf())

static func _lab(l: Parts.Lump, long_: float) -> void:
	_glazed(l, long_)
	l.drum("water", BACK*long_*0.5, BACK, 0.92, long_ - 0.9, 40)
	for z in [0.42, long_ - 0.42]:
		l.drum("dark", BACK*z, BACK, 1.02, 0.18, 40)
		l.drum("gold", BACK*z, BACK, 1.05, 0.06, 40)
	for i in range(5):
		var a := PI*(0.22 + 0.14*i)
		l.bar("blue", Vector3(cos(a), sin(a), 0)*0.99 + BACK*0.7, Vector3(cos(a), sin(a), 0)*0.99 + BACK*(long_ - 0.7), 0.022, 6)
	l.pipe("gold", [Vector3(-0.9, -0.55, 0.5), Vector3(-1.02, -0.38, 1.2), Vector3(-0.96, -0.50, long_ - 1.1), Vector3(-0.9, -0.55, long_ - 0.5)], 0.055, 9)

static func _bell(l: Parts.Lump, at: Vector3, z: float, r: float, tall: float) -> void:
	l.turned("gold", at + BACK*(z - 0.08), BACK, [Vector3(r*0.38, 0, 0), Vector3(r*0.56, 0.02, 1), Vector3(r*0.56, 0.12, 1), Vector3(r*0.40, 0.15, 0)], 32)
	l.turned("dark", at + BACK*z, BACK, [Vector3(r*0.34, 0, 0), Vector3(r*0.50, tall*0.20, 0), Vector3(r*0.72, tall*0.50, 0), Vector3(r*0.94, tall*0.92, 1), Vector3(r, tall, 1), Vector3(r*0.95, tall, 1), Vector3(r*0.68, tall*0.50, 0), Vector3(r*0.28, tall*0.12, 0), Vector3(0.001, tall*0.10, 0)], 48)
	for k in range(4):
		var t := 0.35 + 0.17*k
		l.turned("bare", at + BACK*(z + tall*t), BACK, [Vector3(r*lerpf(0.60, 0.92, k/3.0), -0.025, 0), Vector3(r*lerpf(0.66, 0.97, k/3.0), 0, 1), Vector3(r*lerpf(0.62, 0.95, k/3.0), 0.025, 0)], 48)

static func _engine(l: Parts.Lump, long_: float, rng: RandomNumberGenerator) -> void:
	_shell(l, 0.08, 1.35, 1.20, rng)
	l.drum("dark", BACK*1.62, BACK, 0.72, 0.60, 32)
	for i in range(6):
		var a := TAU*i/6.0
		var out := Vector3(cos(a), sin(a), 0)
		l.pipe("gold" if i % 2 else "bare", [out*1.0 + BACK*1.35, out*1.02 + BACK*1.65, out*0.66 + BACK*2.0], 0.085, 9)
	_bell(l, Vector3.ZERO, 1.95, 1.12, long_ - 1.95)

static func _twin(l: Parts.Lump, long_: float, rng: RandomNumberGenerator) -> void:
	_shell(l, 0.08, 1.0, 1.20, rng)
	for s in [-1.0, 1.0]:
		var at := Vector3(0, s*0.92, 0)
		Parts.barrel(l, at + BACK*1.70, 0.74, 1.40, rng, [0, 1, 2, 3, 4, 5, 6, 7], 0.6)
		for t in [1.05, 2.38]:
			l.turned("gold", at + BACK*t, BACK, [Vector3(0.6, -0.06, 0), Vector3(0.86, -0.05, 1), Vector3(0.86, 0.05, 1), Vector3(0.6, 0.06, 0)], 32)
		_bell(l, at, 2.46, 0.84, long_ - 2.46)

# ------------------------------------------------------------------ on the small collars: y is out

static func _dish(l: Parts.Lump) -> void:
	l.bar("dark", Vector3.UP*0.2, Vector3.UP*0.95, 0.10, 14)
	l.drum("gold", Vector3.UP*0.72, Vector3.UP, 0.16, 0.10, 18)
	var way := Vector3(0.0, 1.0, -0.45).normalized()
	var at := Vector3.UP*0.98
	l.turned("plate", at, way, [Vector3(0.05, 0.0, 0), Vector3(0.45, 0.07, 0), Vector3(0.80, 0.24, 0), Vector3(1.05, 0.46, 1), Vector3(1.07, 0.47, 1), Vector3(0.80, 0.27, 0), Vector3(0.45, 0.10, 0), Vector3(0.001, 0.03, 0)], 48)
	l.turned("gold", at, way, [Vector3(1.04, 0.44, 0), Vector3(1.10, 0.45, 1), Vector3(1.10, 0.50, 1), Vector3(1.04, 0.50, 0)], 48)
	var turn := Basis(Quaternion(Vector3.UP, way))
	for i in range(3):
		var a := TAU*i/3.0
		l.bar("gold", at + turn*Vector3(cos(a)*1.04, 0.47, sin(a)*1.04), at + way*1.15, 0.022, 6)
	l.drum("bare", at + way*1.15, way, 0.075, 0.14, 14)

static func _sheet(l: Parts.Lump, what: String, ribs: int) -> void:
	l.bar("dark", Vector3.UP*0.2, Vector3.UP*0.62, 0.09, 12)
	l.bar("gold", Vector3(0, 0.62, -0.95), Vector3(0, 0.62, 0.95), 0.065, 10)
	for k in range(2):
		var y := 0.72 + 1.02*k + 0.48
		l.box(what, Vector3(0, y, 0), Vector3(0.045, 0.94, 2.02), Basis.IDENTITY, 0.01)
		for z in [-1.03, 1.03]:
			l.bar("gold", Vector3(0, y - 0.49, z), Vector3(0, y + 0.49, z), 0.036, 8)
		for e in [-0.49, 0.49]:
			l.bar("gold", Vector3(0, y + e, -1.03), Vector3(0, y + e, 1.03), 0.036, 8)
		for i in range(ribs):
			var z := lerpf(-0.95, 0.95, (i + 0.5)/ribs)
			l.box("bare" if ribs > 8 else "dark", Vector3(0, y, z), Vector3(0.10 if ribs > 8 else 0.056, 0.92, 0.014), Basis.IDENTITY, 0.003)

static func _radiator(l: Parts.Lump) -> void:
	_sheet(l, "black", 22)

static func _solar(l: Parts.Lump) -> void:
	_sheet(l, "panel", 6)

static func _arm(l: Parts.Lump, rng: RandomNumberGenerator) -> void:
	var line := [Vector3(0, 0.30, 0), Vector3(0, 1.10, -0.95), Vector3(0, 0.95, -2.20), Vector3(0, 1.50, -2.75)]
	for k in range(3):
		l.frame = Parts.lie(line[k], line[k + 1], Vector3.UP)
		Parts.bone(l, (line[k] as Vector3).distance_to(line[k + 1]), 0.34 - 0.05*k, rng)
	l.frame = Parts.lie(line[3], line[3] + Vector3(0, 1.0, -0.4), Vector3.BACK)
	l.drum("dark", Vector3(0, 0, -0.10), BACK, 0.17, 0.24, 18)
	l.drum("gold", Vector3(0, 0, -0.20), BACK, 0.19, 0.06, 18)
	for i in range(3):
		var a := TAU*i/3.0
		var out := Vector3(cos(a), sin(a), 0)
		l.box("plate", out*0.20 + Vector3(0, 0, -0.36), Vector3(0.10, 0.08, 0.34), Basis.looking_at((out*0.5 + Vector3.FORWARD).normalized(), out), 0.015)
		l.box("plate", out*0.20 + Vector3(0, 0, -0.62), Vector3(0.08, 0.06, 0.30), Basis.looking_at((out*-0.5 + Vector3.FORWARD).normalized(), out), 0.015)
	l.frame = Transform3D.IDENTITY

static func _bay(l: Parts.Lump, rng: RandomNumberGenerator) -> void:
	var at := Vector3(0, 0.95, 0)
	for s in [-1.0, 1.0]:
		l.box("plate", at + Vector3(0, s*0.62, 0), Vector3(1.30, 0.12, 1.70), Basis.IDENTITY, 0.03)
		l.box("plate", at + BACK*s*0.82, Vector3(1.30, 1.16, 0.12), Basis.IDENTITY, 0.03)
		for e in [-1.0, 1.0]:
			l.bar("gold", at + Vector3(s*0.66, e*0.62, -0.84), at + Vector3(s*0.66, e*0.62, 0.84), 0.05, 8)
			l.bar("gold", at + Vector3(s*0.66, -0.62, e*0.84), at + Vector3(s*0.66, 0.62, e*0.84), 0.05, 8)
	l.box("black", at, Vector3(0.06, 1.14, 1.56))
	for s in [-1.0, 1.0]:
		l.box("lamp", at + Vector3(s*0.40, 0.54, 0), Vector3(0.10, 0.03, 1.0))
		l.box("dark", at + Vector3(s*0.36, -0.18, 0), Vector3(0.34, 0.14, 0.44), Basis.IDENTITY, 0.04)
		l.drum("lens", at + Vector3(s*0.36, -0.18, -0.23), BACK, 0.05, 0.03, 12)
		for z in [-0.42, 0.42]:
			l.bar("bare", at + Vector3(s*0.36, -0.14, 0), at + Vector3(s*0.36, -0.10, z), 0.02, 6)
			l.drum("black", at + Vector3(s*0.36, -0.08, z), Vector3.UP, 0.18, 0.02, 20)
	Parts.field(l, at + Vector3.UP*0.68, Basis.IDENTITY, 1.1, 1.4, rng, 0.7)

static func _guard(l: Parts.Lump, rng: RandomNumberGenerator) -> void:
	l.drum("plate", Vector3.UP*0.30, Vector3.UP, 0.34, 0.16, 28)
	var at := Vector3(0, 0.66, 0)
	Parts.block(l, at, Vector3(0.86, 0.50, 1.20), rng, Basis.IDENTITY, [Vector3.FORWARD, Vector3.DOWN], 0.5)
	for x in [-0.25, 0.0, 0.25]:
		for y in [-0.11, 0.11]:
			l.drum("gold", at + Vector3(x, y, -0.64), BACK, 0.095, 0.16, 18)
			l.drum("black", at + Vector3(x, y, -0.725), BACK, 0.065, 0.02, 16)
	l.drum("lamp", at + Vector3(0.0, 0.30, -0.45), BACK, 0.05, 0.06, 12)

static func _leg(l: Parts.Lump) -> void:
	var knee := Vector3(0, 0.95, 0.55)
	var foot := Vector3(0, 2.0, 0.15)
	l.drum("dark", Vector3(0, 0.34, 0), Vector3.RIGHT, 0.20, 0.44, 22)
	for s in [-1.0, 1.0]:
		l.bar("plate", Vector3(s*0.17, 0.34, 0), knee + Vector3(s*0.10, 0, 0), 0.075, 9)
	l.bar("bare", Vector3(0, 0.50, -0.05), foot.lerp(knee, 0.45), 0.055, 10)
	l.drum("gold", knee, Vector3.RIGHT, 0.14, 0.34, 20)
	l.bar("dark", knee, foot, 0.10, 12)
	l.bar("gold", knee.lerp(foot, 0.3), knee.lerp(foot, 0.42), 0.13, 12)
	l.turned("plate", foot, Vector3.UP, [Vector3(0.12, -0.10, 0), Vector3(0.42, 0.04, 1), Vector3(0.50, 0.09, 1), Vector3(0.50, 0.15, 1), Vector3(0.001, 0.15, 0)], 28)

static func _jets(l: Parts.Lump) -> void:
	l.box("plate", Vector3.UP*0.34, Vector3(0.46, 0.30, 0.52), Basis.IDENTITY, 0.06)
	for way in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var at: Vector3 = Vector3.UP*0.36 + way*0.24
		l.turned("dark", at, way, [Vector3(0.05, 0, 0), Vector3(0.075, 0.06, 0), Vector3(0.135, 0.24, 1), Vector3(0.12, 0.24, 1), Vector3(0.05, 0.06, 0)], 22)
	l.drum("gold", Vector3.UP*0.52, Vector3.UP, 0.13, 0.08, 18)

static func _pod(l: Parts.Lump) -> void:
	l.turned("bare", Vector3(0, 0.66, -1.0), BACK, [Vector3(0.02, 0, 0), Vector3(0.28, 0.10, 1), Vector3(0.42, 0.36, 1), Vector3(0.42, 1.64, 1), Vector3(0.28, 1.90, 1), Vector3(0.02, 2.0, 0)], 32)
	for z in [-0.5, 0.5]:
		l.turned("gold", Vector3(0, 0.66, z), BACK, [Vector3(0.40, -0.05, 0), Vector3(0.455, -0.04, 1), Vector3(0.455, 0.04, 1), Vector3(0.40, 0.05, 0)], 32)
