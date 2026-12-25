extends RefCounted
## The manipulator's parts, after canon sheet 06: round joint housings with
## bolted covers, segments with twin drive barrels inside an open truss, a
## 210 mm tool interface and the three heads that fit it.
## Presentation only. Lengths are the native ones and nothing here is wider
## than the native arm envelope at the segments. Every part is modelled along
## +Z from the inner joint; native_arm_visual.gd places it.
const PrimeHull := preload("res://earned_eye/prime_hull.gd")
const Kit := PrimeHull.Kit

const LENGTH: Array[float] = [1.80, 1.50, 0.79]   # native segment lengths
const RADIUS: Array[float] = [0.108, 0.094, 0.076]
const JOINT_R: Array[float] = [0.138, 0.130, 0.098]
const JOINT_W: Array[float] = [0.270, 0.250, 0.190]
const NECK: Array[float] = [0.215, 0.200, 0.150]  # joint centre to segment flange
const FACE := 0.485           # tool interface, from the wrist joint
const TIP := 0.79
const FACE_R := 0.105         # the sheet's 210 mm

static var _finish := {}
static func finish(kind: String) -> ShaderMaterial:
	if not _finish.has(kind):
		match kind:
			"alloy": _finish[kind] = PrimeHull.metal(Color(0.225, 0.222, 0.218), 0.78, 0.43, 0.9, Color(0.62, 0.60, 0.57), 0.6)
			"bright": _finish[kind] = PrimeHull.metal(Color(0.330, 0.323, 0.312), 0.86, 0.33, 0.7, Color(0.70, 0.68, 0.64), 0.8)
			"bronze": _finish[kind] = PrimeHull.bronze()
			"hose": _finish[kind] = PrimeHull.hose()
			"dark": _finish[kind] = PrimeHull.metal(Color(0.110, 0.107, 0.104), 0.45, 0.60, 0.5, Color(0.36, 0.34, 0.32))
			"carbide": _finish[kind] = PrimeHull.metal(Color(0.30, 0.295, 0.29), 0.95, 0.27, 1.0, Color(0.74, 0.72, 0.68), 0.5)
	return _finish[kind]

## A set of kits, one for each finish, that become one mesh each.
class Parts:
	var kits := {}
	var frame := Transform3D.IDENTITY
	func of(kind: String) -> Kit:
		if not kits.has(kind):
			kits[kind] = Kit.new()
		kits[kind].frame = frame
		return kits[kind]

static func add_parts(out: Parts, parent: Node3D, label: String) -> void:
	for kind in out.kits:
		var node := MeshInstance3D.new()
		node.name = label + kind.capitalize()
		node.mesh = out.kits[kind].done()
		node.material_override = finish(kind)
		parent.add_child(node)

static func dir(a: float, r: float, z: float) -> Vector3:
	return Vector3(cos(a)*r, sin(a)*r, z)
static func lie(a: float) -> Basis:
	return Basis(Vector3(sin(a), -cos(a), 0), Vector3(cos(a), sin(a), 0), Vector3.BACK)

## A turned outline mirrored about the joint: run it backwards for the near side,
## or its faces would point inward.
static func lathe(kit: Kit, outline: Array, back: bool, tone: float, around: int) -> void:
	if back:
		outline.reverse()
	kit.turned(outline, tone, around)

## A straight round bar between two points.
static func bar(kit: Kit, a: Vector3, b: Vector3, r: float, tone := 0.5, sides := 8, capped := false) -> void:
	var along := (b - a).normalized()
	var u := along.cross(Vector3.RIGHT if absf(along.x) < 0.8 else Vector3.UP).normalized()
	var v := along.cross(u)
	for i in range(sides):
		var p := (u*cos(TAU*i/sides) + v*sin(TAU*i/sides))*r
		var q := (u*cos(TAU*(i + 1)/sides) + v*sin(TAU*(i + 1)/sides))*r
		kit.quad(a + p, a + q, b + q, b + p, p + q, Color(0.0, tone, 0.0), 1)
		if capped:
			kit.quad(a + p, a + q, a, a, -along, Color(0.4, tone, 0.0))
			kit.quad(b + p, b + q, b, b, along, Color(0.4, tone, 0.0))

## A square-edged ring round the segment.
static func hoop(kit: Kit, z: float, r0: float, r1: float, width: float, tone := 0.5, around := 40) -> void:
	var h := width*0.5
	var c := minf(0.003, h*0.4)
	kit.turned([Vector3(r0, z - h, 0), Vector3(r1 - c, z - h, 1), Vector3(r1, z - h + c, 1), Vector3(r1, z + h - c, 1), Vector3(r1 - c, z + h, 1), Vector3(r0, z + h, 0), Vector3(r0, z - h, 0)], tone, around)

static func barrel(kit: Kit, z0: float, z1: float, r: float, tone := 0.5, around := 36) -> void:
	var c := 0.006
	kit.turned([Vector3(0.0, z0, 0), Vector3(r - c, z0, 1), Vector3(r, z0 + c, 1), Vector3(r, z1 - c, 1), Vector3(r - c, z1, 1), Vector3(0.0, z1, 0)], tone, around)

static func bolts(kit: Kit, count: int, r: float, z: float, out: float, size := 0.006, turn := 0.0) -> void:
	for i in range(count):
		kit.bolt(dir(TAU*i/count + turn, r, z), Vector3(0, 0, out), size, size*0.9)

## One load-bearing segment between two joints.
static func segment(index: int) -> Parts:
	var out := Parts.new()
	var r := RADIUS[index]
	var z0 := NECK[index]
	var z1 := LENGTH[index] - NECK[index + 1]
	var mid := lerpf(z0, z1, 0.52)
	var alloy := out.of("alloy")
	var bright := out.of("bright")
	var brass := out.of("bronze")
	var black := out.of("hose")
	var dark := out.of("dark")
	# Bolted flanges, a raceway groove in each.
	for s in [-1.0, 1.0]:
		var z := z0 if s < 0.0 else z1
		lathe(alloy, [Vector3(r*0.55, z, 0), Vector3(r*0.86, z, 1), Vector3(r*0.92, z - s*0.006, 1), Vector3(r*0.92, z - s*0.020, 1), Vector3(r*0.80, z - s*0.024, 0),
			Vector3(r*0.80, z - s*0.034, 0), Vector3(r*0.97, z - s*0.038, 1), Vector3(r, z - s*0.043, 1), Vector3(r, z - s*0.066, 1), Vector3(r*0.96, z - s*0.071, 1), Vector3(r*0.40, z - s*0.071, 0)], s > 0.0, 0.6, 44)
		hoop(brass, z - s*0.029, r*0.70, r*0.84, 0.008, 0.6)
		bolts(brass, 12, r*0.86, z - s*0.071, -s, 0.0055)
	# The drive: a spine with a barrel either side of a polished mid collar.
	dark.turned([Vector3(r*0.34, z0 + 0.05, 0), Vector3(r*0.34, z1 - 0.05, 0)], 0.4, 20)
	barrel(bright, z0 + 0.100, mid - 0.085, r*0.56, 0.42)
	barrel(alloy, mid + 0.085, z1 - 0.150, r*0.60, 0.50)
	for span in [[z0 + 0.100, mid - 0.085, r*0.56, 0.115], [mid + 0.085, z1 - 0.150, r*0.60, 0.070]]:
		var count := int((span[1] - span[0])/span[3])
		for k in range(1, count):
			hoop(dark if k % 3 else brass, lerpf(span[0], span[1], float(k)/count), span[2] - 0.004, span[2] + 0.005, 0.014, 0.8, 30)
	barrel(bright, z1 - 0.140, z1 - 0.085, r*0.46, 0.5)
	bright.turned([Vector3(r*0.5, mid - 0.055, 0), Vector3(r*0.80, mid - 0.055, 1), Vector3(r*0.84, mid - 0.050, 1), Vector3(r*0.84, mid + 0.050, 1), Vector3(r*0.80, mid + 0.055, 1), Vector3(r*0.5, mid + 0.055, 0)], 0.75, 44)
	for i in range(6):
		alloy.box(dir(TAU*(i + 0.5)/6.0, r*0.87, mid), Vector3(r*0.36, r*0.16, 0.074), lie(TAU*(i + 0.5)/6.0), 0.55, 0.003)
	# The open truss: six longerons, hoops, and a brace in every other bay.
	var bays := maxi(4, roundi((z1 - z0 - 0.142)/0.155))
	var at: Array[float] = []
	for k in range(bays + 1):
		at.append(lerpf(z0 + 0.071, z1 - 0.071, float(k)/bays))
	for i in range(6):
		var a := TAU*i/6.0
		bar(alloy, dir(a, r*0.94, at[0]), dir(a, r*0.94, at[bays]), 0.0062, 0.65)
		for k in range(1, bays):
			alloy.box(dir(a, r*0.95, at[k]), Vector3(0.018, 0.016, 0.022), lie(a), 0.7, 0.003)
			brass.bolt(dir(a, r*0.95 + 0.008, at[k]), dir(a, 1.0, 0.0), 0.0048, 0.005)
		for k in range(bays):
			if (i + k) % 3 == 0:
				bar(dark, dir(a, r*0.94, at[k]), dir(a + TAU/6.0, r*0.94, at[k + 1]), 0.0038, 0.8, 6)
	for k in range(1, bays):
		hoop(alloy, at[k], r*0.88, r*0.965, 0.010, 0.6)
	# Two bronze lines in clamps, and black cable that sags between them.
	for i in range(2):
		var a := TAU*(0.25 + 3.0*i)/6.0
		bar(brass, dir(a, r*0.78, z0 + 0.06), dir(a, r*0.78, z1 - 0.06), 0.0085, 0.55, 10)
		for k in range(1, bays):
			brass.box(dir(a, r*0.80, at[k]), Vector3(0.026, 0.024, 0.016), lie(a), 0.8, 0.003)
	for i in range(3):
		var a := TAU*(1.5 + i*0.13)/6.0 + (0.0 if i < 2 else 2.2)
		var run: Array = []
		for k in range(bays*2 + 1):
			run.append(dir(a + 0.05*sin(k*1.9 + i), r*(0.80 if k % 2 == 0 else 0.86), lerpf(z0 + 0.05, z1 - 0.05, k/float(bays*2))))
		black.pipe(run, 0.0068, 0.5, 8)
	return out

## A joint's drum: its axis is Z here. The segment after it carries the cheeks.
static func housing(index: int) -> Parts:
	var out := Parts.new()
	var r := JOINT_R[index]
	var h := JOINT_W[index]*0.5
	var alloy := out.of("alloy")
	var bright := out.of("bright")
	var brass := out.of("bronze")
	var dark := out.of("dark")
	dark.turned([Vector3(r*0.88, -h*0.60, 0), Vector3(r*0.88, h*0.60, 0)], 0.5, 48)
	for s in [-1.0, 1.0]:
		# A crowned cover, stepped like a bearing cap.
		var p := func(rr: float, zz: float, w: float) -> Vector3: return Vector3(r*rr, s*h*zz, w)
		lathe(alloy, [p.call(0.88, 0.36, 0), p.call(0.985, 0.37, 1), p.call(1.0, 0.41, 1), p.call(1.0, 0.70, 1), p.call(0.975, 0.75, 1), p.call(0.90, 0.80, 0)], s < 0.0, 0.62, 56)
		lathe(bright, [p.call(0.90, 0.80, 0), p.call(0.80, 0.885, 1), p.call(0.60, 0.935, 0)], s < 0.0, 0.35, 56)
		lathe(dark, [p.call(0.60, 0.935, 0), p.call(0.585, 0.90, 1), p.call(0.47, 0.90, 0)], s < 0.0, 0.5, 48)
		lathe(brass, [p.call(0.47, 0.90, 0), p.call(0.47, 0.955, 1), p.call(0.44, 0.975, 1), p.call(0.35, 0.975, 0)], s < 0.0, 0.5, 48)
		lathe(alloy, [p.call(0.35, 0.975, 0), p.call(0.33, 0.93, 1), p.call(0.20, 0.93, 0), p.call(0.19, 1.0, 1), p.call(0.0, 1.0, 0)], s < 0.0, 0.75, 32)
		for i in range(12):
			var a := TAU*(i + 0.5)/12.0
			brass.bolt(dir(a, r*0.70, s*h*0.912), Vector3(0, 0, s), 0.0058, 0.007)
		for i in range(24):
			var a := TAU*i/24.0
			dark.box(dir(a, r*1.0, s*h*0.555), Vector3(0.010, 0.005, h*0.16), lie(a), 0.6, 0.001)
	return out

## What joins a drum to a segment, from the joint's centre out to the flange.
## Local X lies along the hinge. Forked: two cheeks; otherwise one knuckle.
static func neck(index: int, forked: bool, reach: float, end_r: float) -> Parts:
	var out := Parts.new()
	var r := JOINT_R[index]
	var h := JOINT_W[index]*0.5
	var alloy := out.of("alloy")
	var brass := out.of("bronze")
	var dark := out.of("dark")
	var from := r*0.62
	if forked:
		for s in [-1.0, 1.0]:
			alloy.box(Vector3(s*h*0.53, 0, (from + reach - 0.03)*0.5 + 0.004), Vector3(h*0.26, r*1.18, reach - 0.03 - from), Basis.IDENTITY, 0.45, 0.008)
			for y in [-0.42, 0.42]:
				brass.bolt(Vector3(s*h*0.66, r*y, reach - 0.055), Vector3(s, 0, 0), 0.0075, 0.007)
	else:
		alloy.box(Vector3(0, 0, (from + reach - 0.03)*0.5 + 0.004), Vector3(h*0.62, r*1.12, reach - 0.03 - from), Basis.IDENTITY, 0.45, 0.009)
	# The rotary stage the segment bolts to.
	alloy.turned([Vector3(0, reach - 0.050, 0), Vector3(end_r*0.86, reach - 0.050, 1), Vector3(end_r*0.90, reach - 0.045, 1), Vector3(end_r*0.90, reach - 0.022, 1), Vector3(end_r*0.76, reach - 0.018, 0), Vector3(end_r*0.76, reach + 0.004, 0)], 0.55, 44)
	hoop(brass, reach - 0.010, end_r*0.70, end_r*0.82, 0.007, 0.6)
	# A brake motor beside it, square to the hinge.
	for s in [-1.0, 1.0]:
		dark.box(Vector3(0, s*r*0.70, reach - 0.052), Vector3(h*0.44, r*0.30, 0.050), Basis.IDENTITY, 0.6, 0.006)
		brass.bolt(Vector3(0, s*r*0.86, reach - 0.052), Vector3(0, s, 0), 0.011, 0.008)
	return out

## The last segment: short truss, rotary wrist, tool interface.
static func wrist() -> Parts:
	var out := Parts.new()
	var r := RADIUS[2]
	var z0 := NECK[2]
	var alloy := out.of("alloy")
	var bright := out.of("bright")
	var brass := out.of("bronze")
	var black := out.of("hose")
	var dark := out.of("dark")
	alloy.turned([Vector3(r*0.5, z0, 0), Vector3(r*0.88, z0, 1), Vector3(r*0.95, z0 + 0.006, 1), Vector3(r*0.95, z0 + 0.034, 1), Vector3(r*0.88, z0 + 0.040, 1), Vector3(r*0.4, z0 + 0.040, 0)], 0.6, 44)
	bolts(brass, 10, r*0.80, z0 + 0.040, 1.0, 0.005)
	barrel(bright, z0 + 0.045, FACE - 0.150, r*0.62, 0.45)
	for k in range(4):
		hoop(dark if k != 2 else brass, z0 + 0.070 + 0.026*k, r*0.6, r*0.68, 0.010, 0.7, 30)
	for i in range(6):
		var a := TAU*i/6.0
		bar(alloy, dir(a, r*0.90, z0 + 0.036), dir(a, r*0.98, FACE - 0.150), 0.0058, 0.65)
	hoop(alloy, z0 + 0.100, r*0.85, r*0.99, 0.009, 0.6)
	for i in range(3):
		var a := TAU*(i + 0.5)/3.0
		black.pipe([dir(a, r*0.72, z0 + 0.03), dir(a + 0.12, r*0.92, z0 + 0.09), dir(a, r*0.90, FACE - 0.145)], 0.0065, 0.5, 8)
	# Rotary wrist, locking collar, and the face the tools land on.
	alloy.turned([Vector3(r*0.5, FACE - 0.152, 0), Vector3(r*1.10, FACE - 0.152, 1), Vector3(r*1.16, FACE - 0.146, 1), Vector3(r*1.16, FACE - 0.118, 1), Vector3(r*1.02, FACE - 0.112, 0), Vector3(r*1.02, FACE - 0.096, 0),
		Vector3(FACE_R*0.96, FACE - 0.088, 1), Vector3(FACE_R, FACE - 0.082, 1), Vector3(FACE_R, FACE - 0.050, 1), Vector3(FACE_R*0.95, FACE - 0.044, 1), Vector3(FACE_R*0.88, FACE - 0.040, 0), Vector3(FACE_R*0.88, FACE - 0.012, 0)], 0.6, 56)
	hoop(brass, FACE - 0.104, r*0.98, r*1.07, 0.010, 0.6, 48)
	bright.turned([Vector3(FACE_R*0.88, FACE - 0.030, 0), Vector3(FACE_R*0.94, FACE - 0.030, 1), Vector3(FACE_R*0.96, FACE - 0.026, 1), Vector3(FACE_R*0.96, FACE - 0.005, 1), Vector3(FACE_R*0.93, FACE, 1), Vector3(FACE_R*0.62, FACE, 1), Vector3(FACE_R*0.60, FACE - 0.012, 0)], 0.7, 56)
	dark.turned([Vector3(FACE_R*0.60, FACE - 0.012, 0), Vector3(FACE_R*0.30, FACE - 0.018, 0), Vector3(FACE_R*0.28, FACE - 0.006, 1), Vector3(0, FACE - 0.006, 0)], 0.5, 36)
	bolts(brass, 16, 0.085, FACE, 1.0, 0.0045)
	for i in range(8):
		brass.bolt(dir(TAU*i/8.0, FACE_R*0.44, FACE - 0.016), Vector3.BACK, 0.004, 0.010)
	for i in range(3):   # alignment keys
		alloy.box(dir(TAU*i/3.0, FACE_R*0.985, FACE - 0.022), Vector3(0.022, 0.014, 0.042), lie(TAU*i/3.0), 0.8, 0.003)
	return out

## What every tool lands with: the other half of the interface. It ends at z.
static func _coupling(out: Parts, z: float) -> void:
	out.of("alloy").turned([Vector3(FACE_R*0.5, FACE + 0.004, 0), Vector3(FACE_R*0.93, FACE + 0.004, 1), Vector3(FACE_R*0.98, FACE + 0.010, 1), Vector3(FACE_R*0.98, FACE + 0.030, 1), Vector3(FACE_R*0.90, FACE + 0.036, 0),
		Vector3(FACE_R*0.80, FACE + 0.040, 0), Vector3(FACE_R*0.80, z, 1), Vector3(0, z, 0)], 0.5, 52)
	hoop(out.of("bronze"), FACE + 0.043, FACE_R*0.78, FACE_R*0.87, 0.008, 0.6, 48)

## Tool A, the grapple: the palm. Its fingers are separate, so they can close.
static func palm() -> Parts:
	var out := Parts.new()
	_coupling(out, FACE + 0.085)
	var alloy := out.of("alloy")
	for i in range(3):
		var a := TAU*i/3.0 + PI*0.5
		for s in [-1.0, 1.0]:
			alloy.box(dir(a, 0.064, FACE + 0.088) + lie(a).x*s*0.028, Vector3(0.012, 0.056, 0.070), lie(a), 0.6, 0.004)
		bar(out.of("bronze"), dir(a, 0.066, KNUCKLE) - lie(a).x*0.038, dir(a, 0.066, KNUCKLE) + lie(a).x*0.038, 0.012, 0.6, 12, true)
		alloy.box(dir(a + PI/3.0, 0.056, FACE + 0.078), Vector3(0.030, 0.030, 0.034), lie(a + PI/3.0), 0.7, 0.004)
	barrel(out.of("bright"), FACE + 0.080, FACE + 0.108, 0.034, 0.5, 28)
	return out

const KNUCKLE := FACE + 0.105
const FINGER := [0.115, 0.110]   # knuckle to middle joint, and on to the pad

## One finger piece along +Z from its pin, Y outward. The outer piece ends in a pad.
static func finger(outer: bool) -> Parts:
	var out := Parts.new()
	var alloy := out.of("alloy")
	var length: float = FINGER[1 if outer else 0]
	var thick := 0.030 if outer else 0.038
	bar(alloy, Vector3(-0.021, 0, 0), Vector3(0.021, 0, 0), 0.0215, 0.6, 18, true)
	bar(out.of("bronze"), Vector3(-0.026, 0, 0), Vector3(0.026, 0, 0), 0.0105, 0.6, 12, true)
	alloy.box(Vector3(0, 0, length*0.46), Vector3(thick, thick*0.92, length*0.78), Basis.IDENTITY, 0.5, 0.005)
	bar(out.of("bright"), Vector3(0, thick*0.66, 0.016), Vector3(0, thick*0.60, length*0.80), 0.0065, 0.5, 10, true)
	hoop_box(alloy, length*0.70, thick)
	if outer:
		var pad := out.of("carbide")
		pad.box(Vector3(0, -0.002, length*0.90), Vector3(0.036, 0.024, length*0.26), Basis.IDENTITY, 0.6, 0.005)
		for k in range(3):
			pad.box(Vector3(0, -0.015, length*(0.82 + 0.06*k)), Vector3(0.032, 0.006, 0.0035), Basis.IDENTITY, 0.8, 0.001)
	else:
		bolts(out.of("bronze"), 1, 0.0, length*0.88, 1.0, 0.004)
		alloy.box(Vector3(0, thick*0.62, length*0.40), Vector3(thick*0.7, 0.010, 0.030), Basis.IDENTITY, 0.7, 0.003)
	return out

static func hoop_box(kit: Kit, z: float, thick: float) -> void:
	kit.box(Vector3(0, 0, z), Vector3(thick*1.16, thick*1.08, 0.012), Basis.IDENTITY, 0.75, 0.003)

## How far out a finger's pins and pad stand: closed on something, or open.
## Returns the two hinge angles that put the pad's inner face at the aperture.
static func finger_pose(aperture: float) -> Vector2:
	var reach := TIP + 0.004 - KNUCKLE
	var target := Vector2(aperture + 0.012 - 0.066, reach)
	var a: float = FINGER[0]
	var b: float = FINGER[1]
	var d := minf(target.length(), a + b - 0.0005)
	var bend := acos(clampf((d*d - a*a - b*b)/(2.0*a*b), -1.0, 1.0))
	var lean := atan2(target.x, target.y) + atan2(b*sin(bend), a + b*cos(bend))
	return Vector2(lean, lean - bend)

## Tool B, the drilling head: shroud and motor. The bit array is separate.
static func drill() -> Parts:
	var out := Parts.new()
	_coupling(out, FACE + 0.060)
	var alloy := out.of("alloy")
	var bright := out.of("bright")
	var brass := out.of("bronze")
	alloy.turned([Vector3(0.070, FACE + 0.056, 0), Vector3(0.101, FACE + 0.056, 1), Vector3(0.106, FACE + 0.062, 1), Vector3(0.106, FACE + 0.150, 1), Vector3(0.101, FACE + 0.156, 1), Vector3(0.095, FACE + 0.160, 0)], 0.5, 56)
	bright.turned([Vector3(0.095, FACE + 0.160, 0), Vector3(0.099, FACE + 0.166, 1), Vector3(0.099, FACE + 0.178, 1), Vector3(0.066, FACE + 0.268, 0), Vector3(0.062, FACE + 0.272, 1), Vector3(0.058, FACE + 0.268, 1), Vector3(0.058, FACE + 0.225, 0), Vector3(0, FACE + 0.225, 0)], 0.6, 56)
	for i in range(8):
		var a := TAU*i/8.0
		(brass if i % 2 else out.of("hose")).pipe([dir(a, 0.088, FACE + 0.040), dir(a, 0.111, FACE + 0.064), dir(a, 0.111, FACE + 0.146), dir(a, 0.092, FACE + 0.172)], 0.0062, 0.6, 8)
		alloy.box(dir(a, 0.108, FACE + 0.106), Vector3(0.022, 0.014, 0.018), lie(a), 0.7, 0.003)
		brass.bolt(dir(a + PI/8.0, 0.0905, FACE + 0.200), Vector3(cos(a + PI/8.0), sin(a + PI/8.0), 0.36).normalized(), 0.0055, 0.006)
	return out

## The turning part, about +Z with its origin at the native tip. The point ends
## where the first bit's did, 55 mm past the tip.
static func bits() -> Parts:
	var out := Parts.new()
	var steel := out.of("carbide")
	barrel(out.of("dark"), -0.075, -0.012, 0.050, 0.5, 32)
	steel.turned([Vector3(0.026, -0.014, 0), Vector3(0.026, 0.012, 1), Vector3(0.018, 0.030, 1), Vector3(0.0, 0.055, 0)], 0.6, 20)
	for i in range(3):
		var a := TAU*i/3.0
		steel.box(dir(a, 0.022, 0.014), Vector3(0.007, 0.020, 0.040), lie(a)*Basis(Vector3.UP, 0.42), 0.9, 0.002)
	for i in range(6):
		var a := TAU*(i + 0.5)/6.0
		barrel_at(out.of("alloy"), dir(a, 0.040, -0.006), 0.0145, 0.030)
		cone_at(steel, dir(a, 0.040, 0.009), 0.0125, 0.026)
	return out

static func barrel_at(kit: Kit, at: Vector3, r: float, tall: float) -> void:
	kit.turned_at(at, r, tall, 12)
static func cone_at(kit: Kit, at: Vector3, r: float, tall: float) -> void:
	for i in range(8):
		var u := dir(TAU*i/8.0, r, 0.0)
		var v := dir(TAU*(i + 1)/8.0, r, 0.0)
		kit.quad(at + u, at + v, at + Vector3(0, 0, tall), at + Vector3(0, 0, tall), u + v + Vector3(0, 0, r), Color(0.7, 0.7, 0.0))

## The brace arm's end: a strut to a broad pad that stands on rock. Ends at TIP.
static func foot() -> Parts:
	var out := Parts.new()
	_coupling(out, FACE + 0.060)
	var alloy := out.of("alloy")
	var brass := out.of("bronze")
	barrel(out.of("bright"), FACE + 0.055, TIP - 0.060, 0.034, 0.5, 28)
	barrel(brass, TIP - 0.092, TIP - 0.046, 0.052, 0.6, 28)
	alloy.turned([Vector3(0, TIP - 0.052, 0), Vector3(0.070, TIP - 0.052, 1), Vector3(0.140, TIP - 0.026, 1), Vector3(0.145, TIP - 0.020, 1), Vector3(0.145, TIP - 0.006, 1), Vector3(0.138, TIP, 1), Vector3(0, TIP, 0)], 0.5, 44)
	bolts(brass, 8, 0.106, TIP - 0.036, -1.0, 0.006)
	for i in range(4):
		bar(alloy, dir(TAU*(i + 0.5)/4.0, 0.076, FACE + 0.056), dir(TAU*(i + 0.5)/4.0, 0.112, TIP - 0.034), 0.0075, 0.6, 10)
	return out

## Tool C, the sample head: a chamber with four curved blades round the intake.
static func sampler() -> Parts:
	var out := Parts.new()
	_coupling(out, FACE + 0.080)
	var alloy := out.of("alloy")
	var brass := out.of("bronze")
	var blade := out.of("bright")
	alloy.turned([Vector3(0.070, FACE + 0.070, 0), Vector3(0.090, FACE + 0.070, 1), Vector3(0.095, FACE + 0.076, 1), Vector3(0.095, FACE + 0.140, 1), Vector3(0.090, FACE + 0.146, 1), Vector3(0.074, FACE + 0.150, 0), Vector3(0.060, FACE + 0.150, 1), Vector3(0.052, FACE + 0.110, 0), Vector3(0, FACE + 0.105, 0)], 0.5, 52)
	hoop(brass, FACE + 0.108, 0.093, 0.100, 0.012, 0.6, 48)
	bolts(brass, 12, 0.083, FACE + 0.148, 1.0, 0.0045)
	for i in range(4):
		var mid := TAU*(i + 0.5)/4.0
		var steps := 7
		var rows := 8
		var shape := func(k: int, j: int, inner: float) -> Vector3:
			var t := float(j)/rows
			var wide := lerpf(0.66, 0.40, t*t)
			var a := mid + lerpf(-wide, wide, float(k)/steps)
			var rr := 0.074 + 0.034*sin(t*2.2) - 0.012*t*t - inner
			return dir(a, rr, FACE + 0.146 + (TIP + 0.010 - FACE - 0.146)*t*(1.0 - 0.10*pow(absf(2.0*k/steps - 1.0), 2.0)))
		for j in range(rows):
			for k in range(steps):
				var out_way := dir(mid + lerpf(-0.5, 0.5, (k + 0.5)/steps), 1.0, 0.1)
				var worn := 1.0 if j == rows - 1 else 0.0
				blade.quad(shape.call(k, j, 0.0), shape.call(k + 1, j, 0.0), shape.call(k + 1, j + 1, 0.0), shape.call(k, j + 1, 0.0), out_way, Color(worn, 0.5, 0.0), 1)
				blade.quad(shape.call(k, j, 0.004), shape.call(k + 1, j, 0.004), shape.call(k + 1, j + 1, 0.004), shape.call(k, j + 1, 0.004), -out_way, Color(worn, 0.3, 0.3), 2)
			for k in [0, steps]:
				blade.quad(shape.call(k, j, 0.0), shape.call(k, j + 1, 0.0), shape.call(k, j + 1, 0.004), shape.call(k, j, 0.004), lie(mid).x*(1.0 if k == 0 else -1.0), Color(1, 0.6, 0))
		for k in range(steps):
			blade.quad(shape.call(k, rows, 0.0), shape.call(k + 1, rows, 0.0), shape.call(k + 1, rows, 0.004), shape.call(k, rows, 0.004), Vector3.BACK, Color(1, 0.6, 0))
		alloy.box(dir(mid, 0.092, FACE + 0.150), Vector3(0.040, 0.016, 0.034), lie(mid), 0.7, 0.004)
		bar(brass, dir(mid, 0.102, FACE + 0.156) - lie(mid).x*0.024, dir(mid, 0.102, FACE + 0.156) + lie(mid).x*0.024, 0.006, 0.6, 10, true)
	return out

## The mount: hull plate, base rotation drum and a cage of struts, along +Z from
## the hull to the flange behind the shoulder joint.
static func base(length: float) -> Parts:
	var out := Parts.new()
	var alloy := out.of("alloy")
	var brass := out.of("bronze")
	var r := RADIUS[0]
	alloy.turned([Vector3(0, -0.10, 0), Vector3(0.190, -0.10, 0), Vector3(0.190, 0.012, 1), Vector3(0.184, 0.018, 1), Vector3(0.150, 0.018, 0), Vector3(0.150, 0.060, 1), Vector3(0.144, 0.066, 1), Vector3(0.128, 0.066, 0), Vector3(0.128, 0.115, 1), Vector3(0.122, 0.121, 1), Vector3(0, 0.121, 0)], 0.5, 60)
	bolts(brass, 16, 0.170, 0.018, 1.0, 0.009)
	hoop(brass, 0.090, 0.126, 0.137, 0.014, 0.6, 52)
	barrel(out.of("bright"), 0.121, length - 0.060, r*0.62, 0.45)
	for k in range(4):
		hoop(out.of("dark"), lerpf(0.145, length - 0.080, k/3.0), r*0.6, r*0.70, 0.014, 0.7, 30)
	alloy.turned([Vector3(r*0.4, length - 0.060, 0), Vector3(r*0.95, length - 0.060, 1), Vector3(r, length - 0.054, 1), Vector3(r, length - 0.022, 1), Vector3(r*0.92, length - 0.016, 1), Vector3(r*0.92, length, 1), Vector3(r*0.5, length, 0)], 0.6, 48)
	bolts(brass, 12, r*0.84, length - 0.060, -1.0, 0.006)
	for i in range(8):
		var a := TAU*i/8.0
		bar(alloy, dir(a, 0.165, 0.015), dir(a + (TAU/16.0 if i % 2 else -TAU/16.0), r*0.93, length - 0.050), 0.010, 0.6, 10)
		alloy.box(dir(a, 0.163, 0.028), Vector3(0.036, 0.030, 0.026), lie(a), 0.7, 0.004)
	for i in range(3):
		var a := TAU*(i + 0.4)/3.0
		out.of("hose").pipe([dir(a, 0.140, 0.0), dir(a, 0.158, 0.09), dir(a + 0.15, r*1.02, length*0.6), dir(a + 0.1, r*0.80, length - 0.055)], 0.009, 0.5, 8)
	return out

## Hoses that cross a joint. The vertex shader bends them, so they follow any
## angle without rebuilding a mesh: from a to d, leaving along b and arriving along c.
const LOOP := """
shader_type spatial;
uniform vec3 a; uniform vec3 b; uniform vec3 c; uniform vec3 d; uniform vec3 across;
varying float along;
void vertex() {
	float t=VERTEX.y; float s=1.0-t;
	vec3 at=s*s*s*a+3.0*s*s*t*b+3.0*s*t*t*c+t*t*t*d;
	vec3 way=normalize(3.0*s*s*(b-a)+6.0*s*t*(c-b)+3.0*t*t*(d-c));
	vec3 u=normalize(across-way*dot(across,way)); vec3 v=cross(way,u);
	VERTEX=at+u*VERTEX.x+v*VERTEX.z; NORMAL=u*NORMAL.x+v*NORMAL.z; along=t;
}
void fragment() {
	float rib=sin(along*190.0); float end=step(along,0.07)+step(0.93,along);
	ALBEDO=mix(vec3(0.020)*(0.9+0.25*rib),vec3(0.30,0.16,0.07),end); METALLIC=0.9*end; ROUGHNESS=mix(0.60,0.38,end);
}
"""
static var _loop: Shader
static func hose(r: float) -> MeshInstance3D:
	if _loop == null:
		_loop = Shader.new()
		_loop.code = LOOP
	var node := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = 1.0
	mesh.radial_segments = 8
	mesh.rings = 22
	mesh.cap_top = false
	mesh.cap_bottom = false
	var lifted := SurfaceTool.new()
	lifted.append_from(mesh, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0.5, 0)))
	node.mesh = lifted.commit()
	node.material_override = ShaderMaterial.new()
	node.material_override.shader = _loop
	return node

## The X-ray instrument, beside the wrist. Origin halfway from wrist to tip.
static func xrf() -> Parts:
	var out := Parts.new()
	var alloy := out.of("alloy")
	var brass := out.of("bronze")
	alloy.box(Vector3(0.098, 0, -0.045), Vector3(0.060, 0.050, 0.060), Basis.IDENTITY, 0.5, 0.004)
	out.of("dark").box(Vector3(0.163, 0, -0.005), Vector3(0.082, 0.110, 0.190), Basis.IDENTITY, 0.6, 0.008)
	for z in [-0.080, 0.060]:
		alloy.box(Vector3(0.163, 0, z), Vector3(0.090, 0.118, 0.016), Basis.IDENTITY, 0.7, 0.003)
		for x in [0.130, 0.196]:
			brass.bolt(Vector3(x, 0.059, z), Vector3.UP, 0.0050, 0.005)
	out.frame = Transform3D(Basis.IDENTITY, Vector3(0.163, 0, 0))
	barrel(out.of("bright"), 0.088, 0.122, 0.030, 0.5, 28)
	hoop(out.of("bronze"), 0.104, 0.028, 0.035, 0.008, 0.6, 28)
	return out
