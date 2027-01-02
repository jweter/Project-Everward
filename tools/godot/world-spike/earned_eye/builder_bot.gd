extends Node3D
## The builder bot (docs/SHIPYARD_MK1.md): four driven wheels that grip the rail deck, a torso on a
## turntable, a head full of eyes, and two strong arms that change their tools. It faces -z.
const Parts := preload("res://earned_eye/yard_parts.gd")
const SIZE := 1.9
const UPPER := 1.02
const FORE := 0.98
const TOOL := 0.52                        # from the wrist to the tip
const SHOULDER := Vector3(0.50, 1.50, 0.0)        # from the turntable's foot, when it stands straight
const TABLE := 0.66                       # how high the turntable lies
const TOOLS := ["gripper", "fastener", "welder", "cutter", "eye"]
const TOOL_WORDS := {"gripper":"gripper", "fastener":"fastener", "welder":"welder", "cutter":"cutting head", "eye":"inspection eye"}

var wheels: Array[Node3D] = []
var torso: Node3D                         # turns on the table
var chest: Node3D                         # leans in it
var head: Node3D
var arms: Array[Dictionary] = []          # port, starboard: {upper, fore, hand, tools:{name:node}, spin}
var holding := ["gripper", "welder"]
var goals: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]      # where each tip is, in the parent's axes
var clock := 0.0
var feet: Array[Node3D] = []              # the clamps that hold it down while it works

func _init() -> void:
	name = "BuilderBot"

func _ready() -> void:
	scale = Vector3.ONE*SIZE
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var l := Parts.Lump.new()
	# The car: black underneath, white shoulders over the wheels.
	l.box("black", Vector3(0, 0.36, 0), Vector3(0.86, 0.26, 1.42), Basis.IDENTITY, 0.06)
	l.box("dark", Vector3(0, 0.50, 0), Vector3(0.74, 0.12, 1.24), Basis.IDENTITY, 0.04)
	for s in [-1.0, 1.0]:
		l.box("white", Vector3(s*0.37, 0.545, 0), Vector3(0.24, 0.10, 1.30), Basis(Vector3.BACK, -s*0.20), 0.035)
		l.box("white", Vector3(0, 0.50, s*0.69), Vector3(0.62, 0.11, 0.14), Basis(Vector3.RIGHT, s*0.55), 0.03)
		l.box("orange", Vector3(s*0.445, 0.46, 0), Vector3(0.03, 0.05, 0.50), Basis.IDENTITY, 0.01)
		l.box("lamp", Vector3(s*0.27, 0.37, -0.72), Vector3(0.13, 0.055, 0.02), Basis.IDENTITY, 0.008)
		for z in [-0.30, 0.0, 0.30]:
			l.box("dark", Vector3(s*0.437, 0.34, z), Vector3(0.03, 0.14, 0.24), Basis.IDENTITY, 0.01)
		for z in [-0.48, 0.48]:
			l.bar("bare", Vector3(s*0.30, 0.27, z), Vector3(s*0.56, 0.27, z), 0.045, 10)
	l.drum("dark", Vector3(0, 0.60, 0), Vector3.UP, 0.33, 0.12, 36)
	l.drum("bare", Vector3(0, 0.65, 0), Vector3.UP, 0.29, 0.03, 36)
	l.done(self)
	for x in [-1.0, 1.0]:
		for z in [-0.48, 0.48]:
			wheels.append(_wheel(Vector3(x*0.58, 0.27, z), x))
			var foot := Parts.node(self, "Clamp")
			foot.position = Vector3(x*0.33, 0.24, signf(z)*0.20)
			l = Parts.Lump.new()
			l.bar("bare", Vector3.ZERO, Vector3(0, -0.20, 0), 0.035, 10)
			l.box("orange", Vector3(0, -0.21, 0), Vector3(0.17, 0.035, 0.17), Basis.IDENTITY, 0.01)
			l.done(foot)
			feet.append(foot)
	torso = Parts.node(self, "Torso")
	torso.position = Vector3(0, TABLE, 0)
	l = Parts.Lump.new()
	l.box("white", Vector3(0, 0.13, 0.02), Vector3(0.50, 0.22, 0.44), Basis.IDENTITY, 0.06)
	l.box("dark", Vector3(0, 0.30, 0.02), Vector3(0.34, 0.20, 0.30), Basis.IDENTITY, 0.04)
	l.box("orange", Vector3(0, 0.15, -0.205), Vector3(0.22, 0.035, 0.02), Basis.IDENTITY, 0.006)
	l.drum("bare", Vector3(0, 0.38, 0), Vector3.RIGHT, 0.12, 0.44, 24)
	l.done(torso)
	chest = Parts.node(torso, "Chest")
	chest.position = Vector3(0, 0.38, 0)
	_chest()
	for s in [-1.0, 1.0]:
		arms.append(_arm(s, rng))

func _wheel(at: Vector3, side: float) -> Node3D:
	var n := Parts.node(self, "Wheel")
	n.position = at
	var l := Parts.Lump.new()
	l.turned("black", Vector3.ZERO, Vector3.RIGHT, [Vector3(0.15, -0.10, 0), Vector3(0.235, -0.105, 0), Vector3(0.262, -0.07, 1), Vector3(0.262, 0.07, 1), Vector3(0.235, 0.105, 0), Vector3(0.15, 0.10, 0)], 36)
	for i in range(18):
		var a := TAU*i/18.0
		var out := Vector3(0, sin(a), cos(a))
		for s in [-1.0, 1.0]:
			l.box("black", out*0.266 + Vector3(s*0.05, 0, 0), Vector3(0.092, 0.030, 0.045), Basis(Vector3.RIGHT, out, Vector3.RIGHT.cross(out)).rotated(out, s*0.35), 0.006)
	l.drum("dark", Vector3(side*0.06, 0, 0), Vector3.RIGHT, 0.155, 0.09, 24)
	for i in range(6):
		var a := TAU*i/6.0
		var out := Vector3(0, sin(a), cos(a))
		l.box("dark", out*0.09 + Vector3(side*0.108, 0, 0), Vector3(0.02, 0.13, 0.035), Basis(Vector3.RIGHT, out, Vector3.RIGHT.cross(out)), 0.006)
	l.drum("orange", Vector3(side*0.112, 0, 0), Vector3.RIGHT, 0.042, 0.03, 16)
	l.done(n)
	return n

func _chest() -> void:
	var l := Parts.Lump.new()
	# Broad above, narrow at the waist, white over a black frame.
	l.box("dark", Vector3(0, 0.26, 0.02), Vector3(0.34, 0.52, 0.28), Basis.IDENTITY, 0.05)
	l.box("white", Vector3(0, 0.40, -0.10), Vector3(0.56, 0.42, 0.18), Basis(Vector3.RIGHT, -0.10), 0.06)
	l.box("white", Vector3(0, 0.15, -0.10), Vector3(0.38, 0.16, 0.16), Basis(Vector3.RIGHT, 0.16), 0.05)
	l.box("dark", Vector3(0, 0.27, -0.175), Vector3(0.30, 0.03, 0.05), Basis.IDENTITY, 0.01)
	l.box("orange", Vector3(-0.17, 0.52, -0.185), Vector3(0.10, 0.035, 0.03), Basis(Vector3.RIGHT, -0.10), 0.006)
	l.box("blue", Vector3(0.17, 0.52, -0.188), Vector3(0.07, 0.020, 0.03), Basis(Vector3.RIGHT, -0.10), 0.004)
	l.box("black", Vector3(0, 0.38, 0.19), Vector3(0.44, 0.44, 0.16), Basis.IDENTITY, 0.05)
	for i in range(4):
		l.box("dark", Vector3(0, 0.25 + 0.09*i, 0.275), Vector3(0.34, 0.035, 0.03), Basis.IDENTITY, 0.008)
	l.box("dark", Vector3(0, 0.64, 0.02), Vector3(0.62, 0.09, 0.24), Basis.IDENTITY, 0.03)
	for s in [-1.0, 1.0]:
		l.drum("white", Vector3(s*0.40, 0.46, 0), Vector3.RIGHT, 0.205, 0.10, 32)
		l.drum("dark", Vector3(s*0.33, 0.46, 0), Vector3.RIGHT, 0.17, 0.10, 32)
		for i in range(3):         # loops of cable from the back to the shoulder
			var r := 0.20 + 0.055*i
			l.pipe("black", [Vector3(s*0.16, 0.56 - 0.07*i, 0.24), Vector3(s*(0.24 + r*0.5), 0.60 - 0.10*i, 0.24 + r), Vector3(s*(0.40 + r*0.45), 0.36 - 0.12*i, 0.18 + r*0.8), Vector3(s*0.45, 0.34 - 0.05*i, 0.07)], 0.021, 7)
	for i in range(5):             # a ribbed neck
		l.drum("black", Vector3(0, 0.70 + 0.030*i, 0.0), Vector3.UP, 0.085 - 0.004*(i % 2), 0.022, 20)
	l.done(chest)
	head = Parts.node(chest, "Head")
	head.position = Vector3(0, 0.90, 0)
	l = Parts.Lump.new()
	l.box("white", Vector3(0, 0.065, 0.045), Vector3(0.44, 0.15, 0.27), Basis(Vector3.RIGHT, 0.05), 0.045)
	l.box("white", Vector3(0, 0.125, -0.06), Vector3(0.40, 0.04, 0.26), Basis(Vector3.RIGHT, 0.10), 0.015)
	l.box("black", Vector3(0, 0.045, -0.095), Vector3(0.43, 0.135, 0.15), Basis.IDENTITY, 0.03)
	for it in [[-0.145, 0.045], [-0.035, 0.032], [0.05, 0.032], [0.145, 0.045]]:
		l.drum("dark", Vector3(it[0], 0.045, -0.175), Vector3.BACK, it[1], 0.035, 20)
		l.drum("orange", Vector3(it[0], 0.045, -0.190), Vector3.BACK, float(it[1])*0.80, 0.014, 20)
		l.drum("lens", Vector3(it[0], 0.045, -0.198), Vector3.BACK, float(it[1])*0.52, 0.010, 16)
	for s in [-1.0, 1.0]:
		l.box("dark", Vector3(s*0.232, 0.06, 0.05), Vector3(0.03, 0.09, 0.15), Basis.IDENTITY, 0.01)
	l.bar("bare", Vector3(0.15, 0.13, 0.11), Vector3(0.15, 0.30, 0.13), 0.006, 6)
	l.done(head)
	var beam := SpotLight3D.new()
	beam.light_color = Color(0.92, 0.95, 1.0)
	beam.light_energy = 3.2
	beam.spot_range = 13.0
	beam.spot_angle = 30.0
	beam.position = Vector3(0, 0.05, -0.24)
	head.add_child(beam)

func _arm(s: float, rng: RandomNumberGenerator) -> Dictionary:
	var out := {"side":s, "tools":{}, "spin":[]}
	for b in [["upper", UPPER, 0.235], ["fore", FORE, 0.195]]:
		var n := Parts.node(self, "%s_%s" % ["Port" if s < 0.0 else "Starboard", b[0]])
		var l := Parts.Lump.new()
		Parts.bone(l, b[1], b[2], rng, "white", "orange")
		l.done(n)
		out[b[0]] = n
	var hand := Parts.node(self, "Hand")
	var l := Parts.Lump.new()
	l.drum("dark", Vector3.ZERO, Vector3.RIGHT, 0.115, 0.22, 24)
	l.drum("black", Vector3(0, 0, -0.10), Vector3.BACK, 0.095, 0.12, 24)
	l.drum("orange", Vector3(0, 0, -0.17), Vector3.BACK, 0.105, 0.030, 24)
	l.done(hand)
	out["hand"] = hand
	for what in TOOLS:
		var n := Parts.node(hand, what.capitalize())
		n.position = Vector3(0, 0, -0.18)
		out["spin"].append_array(_tool(what, n))
		out["tools"][what] = n
	return out

## The heads that sit in the changer. Returns what turns while it works.
static func _tool(what: String, n: Node3D) -> Array:
	var l := Parts.Lump.new()
	l.drum("dark", Vector3(0, 0, -0.02), Vector3.BACK, 0.085, 0.05, 20)
	var turning: Array = []
	match what:
		"gripper":
			l.box("white", Vector3(0, 0, -0.09), Vector3(0.20, 0.13, 0.10), Basis.IDENTITY, 0.02)
			for s in [-1.0, 1.0]:
				l.box("dark", Vector3(s*0.10, 0, -0.18), Vector3(0.05, 0.10, 0.14), Basis(Vector3.UP, s*0.35), 0.012)
				l.box("white", Vector3(s*0.095, 0, -0.27), Vector3(0.035, 0.09, 0.13), Basis(Vector3.UP, -s*0.30), 0.010)
		"fastener":
			l.drum("orange", Vector3(0, 0, -0.10), Vector3.BACK, 0.080, 0.11, 20)
			l.drum("white", Vector3(0, 0, -0.185), Vector3.BACK, 0.060, 0.07, 20)
			var bit := Parts.node(n, "Bit")
			var b := Parts.Lump.new()
			b.turned("bare", Vector3(0, 0, -0.22), Vector3.FORWARD, [Vector3(0.045, 0, 0), Vector3(0.045, 0.05, 1), Vector3(0.022, 0.06, 1), Vector3(0.022, 0.11, 1), Vector3(0.001, 0.12, 0)], 6)
			b.done(bit)
			turning.append(bit)
		"welder":
			l.drum("white", Vector3(0, 0, -0.09), Vector3.BACK, 0.075, 0.10, 20)
			l.pipe("black", [Vector3(0.05, 0.06, 0.0), Vector3(0.08, 0.10, -0.12), Vector3(0.03, 0.05, -0.20)], 0.014, 6)
			l.turned("bare", Vector3(0, 0, -0.14), Vector3.FORWARD, [Vector3(0.050, 0, 0), Vector3(0.045, 0.08, 1), Vector3(0.020, 0.17, 1), Vector3(0.008, 0.20, 1), Vector3(0.001, 0.20, 0)], 16)
		"cutter":
			l.box("white", Vector3(0, 0.05, -0.10), Vector3(0.10, 0.10, 0.16), Basis.IDENTITY, 0.02)
			var disc := Parts.node(n, "Disc")
			disc.position = Vector3(0, 0, -0.20)
			var d := Parts.Lump.new()
			d.drum("bare", Vector3.ZERO, Vector3.RIGHT, 0.13, 0.012, 32)
			for i in range(16):
				var a := TAU*i/16.0
				d.box("bare", Vector3(0, sin(a), cos(a))*0.133, Vector3(0.016, 0.020, 0.020), Basis(Vector3.RIGHT, -a + 0.5), 0.003)
			d.drum("orange", Vector3.ZERO, Vector3.RIGHT, 0.035, 0.05, 16)
			d.done(disc)
			turning.append(disc)
		"eye":
			l.box("dark", Vector3(0, 0, -0.10), Vector3(0.17, 0.13, 0.13), Basis.IDENTITY, 0.02)
			l.drum("black", Vector3(0, 0, -0.20), Vector3.BACK, 0.060, 0.10, 24)
			l.drum("blue", Vector3(0, 0, -0.253), Vector3.BACK, 0.042, 0.008, 20)
	l.done(n)
	return turning

func take(which: int, what: String) -> void:
	holding[which] = what

## Drives the joints: goals are in the parent's axes. lean 0..1 bends it over its work.
func step(delta: float, at_work: bool, rolled: float) -> void:
	clock += delta
	for w in wheels:
		w.rotation.x -= rolled/(0.262*SIZE)
	for f in feet:
		f.position.y = move_toward(f.position.y, 0.21 if at_work else 0.30, delta*0.12)
	var mine := transform.affine_inverse()
	var a := mine*goals[0]
	var b := mine*goals[1]
	var mid := (a + b)*0.5
	var flat := Vector3(mid.x, 0, mid.z)
	var yaw := atan2(-flat.x, -flat.z) if flat.length() > 0.05 else 0.0
	torso.rotation.y = lerp_angle(torso.rotation.y, yaw, 1.0 - exp(-2.5*delta))
	var lean := clampf((flat.length() - 0.55)*0.55 + (0.95 - mid.y)*0.32, 0.0, 0.95)
	chest.rotation.x = lerpf(chest.rotation.x, -lean, 1.0 - exp(-2.5*delta))
	var breast := torso.transform*chest.transform
	# The head keeps looking at the work.
	var look: Vector3 = (breast*head.transform).affine_inverse()*mid
	head.rotation.y = clampf(head.rotation.y + atan2(-look.x, -look.z)*(1.0 - exp(-3.0*delta)), -1.0, 1.0)
	head.rotation.x = clampf(head.rotation.x + atan2(look.y, Vector2(look.x, look.z).length())*(1.0 - exp(-3.0*delta)), -0.9, 0.6)
	for i in range(2):
		var arm := arms[i]
		var s: float = arm["side"]
		var from: Vector3 = breast*Vector3(s*0.53, 0.46, 0)
		var tip: Vector3 = [a, b][i]
		var down := clampf((from.y - tip.y - 0.5)*1.2, 0.0, 1.0)      # reaching below, or holding out in front
		var way: Vector3 = ((tip - from).normalized() + Vector3(0, -0.9*down, 0)).normalized()
		var hand := tip - way*TOOL
		hand = from + (hand - from).limit_length(UPPER + FORE - 0.02)
		var out: Vector3 = breast.basis*Vector3(s*1.0, lerpf(-0.8, 0.55, down), 0.45)
		var mid_ := Parts.elbow(from, hand, UPPER, FORE, out)
		arm["upper"].transform = Parts.lie(from, mid_, out)
		arm["fore"].transform = Parts.lie(mid_, hand, out)
		arm["hand"].transform = Parts.lie(hand, hand + way, breast.basis.x.cross(way))
		for what in arm["tools"]:
			arm["tools"][what].visible = what == holding[i]
		if at_work:
			for n in arm["spin"]:
				if n.name == "Disc":
					n.rotation.x += delta*26.0
				else:
					n.rotation.z += delta*14.0

## Where a tool's tip really is, in the parent's axes.
func tip(which: int) -> Vector3:
	return transform*(arms[which]["hand"].transform*Vector3(0, 0, -TOOL))
