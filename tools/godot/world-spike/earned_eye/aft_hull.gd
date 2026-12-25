extends Node3D
## The aft half of the probe, adrift in orbit (docs/FREE_FLIGHT_MK1.md): what the sheared lugs
## at the wreck's stern once held. Drawn from the owner's sheets 01 to 04 and 07 at the
## wreck's own scale: storage, an open truss with its tanks, the instrument bay, two great
## fans and the hollow engine. Origin in the middle, torn end at -Z, engine at +Z.
const Prime := preload("res://earned_eye/prime_hull.gd")
const RockMaterial := preload("res://earned_eye/rock_material.gd")
const HALF := 3.8          # stern_half_length_m in free_flight.hpp
const R := Prime.R
const DRUM := Prime.DRUM
const FAN_AT := 1.10

var lamp: OmniLight3D
var bulb: StandardMaterial3D
var clock := 0.0
var fresh := false            # never broken: nothing is missing (successor.gd)

func _ready() -> void:
	name = "AftHull"
	var rng := RandomNumberGenerator.new()
	rng.seed = 0xAF7
	var frame := Prime.Kit.new()
	var plates := Prime.Kit.new()
	var tiles := Prime.Kit.new()
	var brass := Prime.Kit.new()
	var black := Prime.Kit.new()
	var inner := Prime.Kit.new()
	_drums(inner)
	_collars(frame, brass)
	_storage(plates, frame, brass, rng)
	_truss(frame, tiles, brass, black)
	_bay(tiles, plates, frame, brass, rng)
	_drive(plates, frame, brass, black, rng)
	_torn_end(frame, inner, brass, black, rng)
	_runs(brass, black, frame, rng)
	_nozzle(frame, inner, brass)
	for pair in [["Frame", frame, Prime.alloy()], ["Plates", plates, Prime.blasted()], ["Tiles", tiles, Prime.tile()], ["Bronze", brass, Prime.bronze()], ["Hoses", black, Prime.hose()], ["Inner", inner, Prime.recess()]]:
		var node := MeshInstance3D.new()
		node.name = "Aft"+pair[0]
		node.mesh = (pair[1] as Prime.Kit).done()
		node.material_override = pair[2]
		add_child(node)
	_fan(1.0, [])
	_fan(-1.0, [0, 1, 2, 5, 9])
	_lamp()

func _process(delta: float) -> void:
	# One lamp still works, on a slow double blink.
	clock = fposmod(clock + delta, 2.8)
	var on := 1.0 if clock < 0.10 or clock > 0.32 and clock < 0.42 else 0.0
	lamp.light_energy = 2.2*on
	bulb.emission_energy_multiplier = 0.15 + 26.0*on

func _drums(kit: Prime.Kit) -> void:
	for span in [[-3.62, -1.92], [-0.52, 1.72], [1.86, 2.96]]:
		var r := DRUM - 0.02 if span[0] < 1.8 else 0.56
		kit.turned([Vector3(0.0, span[0], 0), Vector3(r, span[0], 0), Vector3(r, span[1], 0), Vector3(0.0, span[1], 0)], 0.35, 72, 0.0, TAU, 0.35)
		for k in range(int((span[1] - span[0])/0.15)):
			var z: float = span[0] + 0.08 + 0.15*k
			kit.turned([Vector3(r, z - 0.012, 0), Vector3(r + 0.030, z - 0.012, 1), Vector3(r + 0.030, z + 0.012, 1), Vector3(r, z + 0.012, 0)], 0.7, 72, 0.0, TAU, 0.1)

func _collars(kit: Prime.Kit, brass: Prime.Kit) -> void:
	for c in [[-3.58, 0.090, 0.766], [-2.78, 0.062, 0.766], [-1.96, 0.080, 0.768], [-0.50, 0.080, 0.768], [0.62, 0.062, 0.766], [1.66, 0.090, 0.768], [1.90, 0.070, 0.720], [2.92, 0.080, 0.700]]:
		kit.collar(c[0], c[1], c[2], 0.55)
		for i in range(36):
			var a := TAU*(i + 0.5)/36.0
			brass.bolt(Prime.on(a, c[2] - 0.023, c[0]), Prime.on(a, 1.0, 0.0), 0.010, 0.012)

## Twelve blasted plates round, some gone.
func _storage(plates: Prime.Kit, frame: Prime.Kit, brass: Prime.Kit, rng: RandomNumberGenerator) -> void:
	for row in [[-3.52, -2.82], [-2.74, -2.01]]:
		for i in range(12):
			if not fresh and row[0] < -3.0 and i in [1, 7, 8]:
				continue
			var a := TAU*i/12.0
			var r := R - 0.004*(i % 2)
			var tone := rng.randf_range(0.25, 0.95)
			plates.plate(DRUM, r, a + 0.010, a + TAU/12.0 - 0.010, row[0], row[1], tone)
			for b in [a + 0.045, a + TAU/12.0 - 0.045]:
				for z in [row[0] + 0.03, row[1] - 0.03]:
					brass.bolt(Prime.on(b, r - 0.001, z), Prime.on(b, 1.0, 0.0), 0.0085, 0.006)
			if rng.randf() < 0.5:
				var c := a + TAU/24.0
				plates.plate(R - 0.01, R + 0.012, c - 0.15, c + 0.15, row[0] + 0.10, row[1] - 0.10, clampf(tone + 0.25, 0, 1), 0.006)
	for i in range(4):
		var a := TAU*(i + 0.5)/4.0
		var turn := Prime.lie(a)
		frame.box(Prime.on(a, R + 0.035, -2.38), Vector3(0.26, 0.09, 0.44), turn, 0.6, 0.012)
		for k in range(6):
			frame.box(Prime.on(a, R + 0.088, -2.38 + 0.06*(k - 2.5)), Vector3(0.20, 0.012, 0.014), turn, 0.85, 0.003)

## Sheet 07, panel 4: a cage of tubes, with the round tanks the hull was built about.
func _truss(frame: Prime.Kit, tiles: Prime.Kit, brass: Prime.Kit, black: Prime.Kit) -> void:
	const A := -1.92
	const B := -0.54
	const N := 8
	for ring in range(3):
		var z := lerpf(A, B, ring/2.0)
		for i in range(N):
			var a := TAU*i/N
			var here := Prime.on(a, 0.70, z)
			frame.pipe([here, here.lerp(Prime.on(a + TAU/N, 0.70, z), 0.5), Prime.on(a + TAU/N, 0.70, z)], 0.020, 0.6, 8)
			brass.turned_at(here, 0.040, 0.060, 16)
			if ring < 2:
				var far := lerpf(A, B, (ring + 1)/2.0)
				frame.pipe([here, Prime.on(a, 0.70, (z + far)*0.5), Prime.on(a, 0.70, far)], 0.026, 0.55, 9)
				var to := Prime.on(a + (TAU/N if (i + ring) % 2 == 0 else -TAU/N), 0.70, far)
				frame.pipe([here, here.lerp(to, 0.5), to], 0.015, 0.7, 7)
	for i in range(4):
		var a := TAU*(i + 0.5)/4.0
		for z in [-1.57, -0.90]:
			var at := Prime.on(a, 0.36, z)
			var ball: Array = []
			for k in range(19):
				var t := PI*k/18.0
				ball.append(Vector2(sin(t)*0.285, -cos(t)*0.285))
			tiles.frame = Transform3D(Basis.IDENTITY, at)
			for k in range(18):
				tiles.turned([Vector3(ball[k].x, ball[k].y, 0), Vector3(ball[k + 1].x, ball[k + 1].y, 0)], 0.5 + 0.1*(i % 2), 36)
			tiles.frame = Transform3D.IDENTITY
			brass.frame = Transform3D(Basis.IDENTITY, at)
			brass.turned([Vector3(0.284, -0.020, 1), Vector3(0.293, -0.016, 1), Vector3(0.293, 0.016, 1), Vector3(0.284, 0.020, 1)], 0.6, 36)
			brass.frame = Transform3D.IDENTITY
			black.pipe([at + Vector3(0, 0, 0.27), Prime.on(a + 0.2, 0.18, z + 0.36), Prime.on(a + 0.4, 0.14, -0.60)], 0.016, 0.5, 8)

## Dark tile in staggered courses, with the bay's hatches over it.
func _bay(tiles: Prime.Kit, plates: Prime.Kit, frame: Prime.Kit, brass: Prime.Kit, rng: RandomNumberGenerator) -> void:
	for span in [[-0.455, 0.585, 5], [0.655, 1.610, 4]]:
		var tall: float = (span[1] - span[0])/span[2]
		for row in range(span[2]):
			for i in range(18):
				if rng.randf() < 0.045 and not fresh:
					continue
				var a := TAU*(i + 0.5*(row % 2))/18.0
				tiles.plate(DRUM, R - 0.006 + rng.randf_range(-0.004, 0.0), a + 0.006, a + TAU/18.0 - 0.006, span[0] + tall*row + 0.004, span[0] + tall*(row + 1) - 0.002, rng.randf(), 0.006)
	for b in [[0.5, 0.05, 0.42, 0.13, 0.62], [2.65, 0.05, 0.42, 0.13, 0.62], [3.75, 0.10, 0.30, 0.10, 0.46], [5.6, 0.08, 0.34, 0.12, 0.54], [0.25, 1.15, 0.24, 0.08, 0.40], [2.9, 1.15, 0.24, 0.08, 0.40]]:
		var turn := Prime.lie(b[0])
		var size := Vector3(b[2], b[3], b[4])
		var at := Prime.on(b[0], R + size.y*0.35, b[1])
		plates.box(at, size, turn, rng.randf_range(0.4, 0.95), 0.014)
		frame.box(at + turn*Vector3(0, size.y*0.5 + 0.005, 0), Vector3(size.x*0.74, 0.012, size.z*0.70), turn, 0.35, 0.004)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 0.0, 1.0]:
				brass.bolt(at + turn*Vector3(sx*(size.x*0.5 - 0.020), size.y*0.5, sz*(size.z*0.5 - 0.020)), turn.y, 0.010, 0.008)

## The propulsion module steps in, ringed by its feed lines and small jets.
func _drive(plates: Prime.Kit, frame: Prime.Kit, brass: Prime.Kit, black: Prime.Kit, rng: RandomNumberGenerator) -> void:
	for i in range(10):
		var a := TAU*i/10.0
		plates.plate(0.56, 0.665, a + 0.030, a + TAU/10.0 - 0.030, 1.95, 2.86, rng.randf_range(0.15, 0.7))
		(brass if i % 2 == 0 else black).pipe([Prime.on(a, 0.60, 1.88), Prime.on(a, 0.705, 1.98), Prime.on(a, 0.705, 2.80), Prime.on(a, 0.52, 3.02), Prime.on(a, 0.40, 3.10)], 0.022, 0.6, 9)
	for i in range(4):
		var a := TAU*(i + 0.5)/4.0
		var turn := Prime.lie(a)
		frame.box(Prime.on(a, 0.74, 2.40), Vector3(0.20, 0.16, 0.26), turn, 0.7, 0.014)
		for s in [-1.0, 1.0]:
			frame.frame = Transform3D(turn*Basis(Vector3.UP, s*PI*0.5), Prime.on(a, 0.76, 2.40) + turn*Vector3(s*0.10, 0, 0))
			frame.turned([Vector3(0.022, 0.0, 0), Vector3(0.052, 0.10, 1), Vector3(0.046, 0.10, 1), Vector3(0.012, 0.01, 0)], 0.8, 20)
			frame.frame = Transform3D.IDENTITY

## Where it broke: sheared lugs that match the wreck's, a bulkhead, and lines torn out by the root.
func _torn_end(frame: Prime.Kit, inner: Prime.Kit, brass: Prime.Kit, black: Prime.Kit, rng: RandomNumberGenerator) -> void:
	const Z := -3.63
	frame.turned([Vector3(0.735, Z + 0.03, 0), Vector3(0.700, Z, 1), Vector3(0.600, Z, 0), Vector3(0.590, Z + 0.05, 1), Vector3(0.0, Z + 0.05, 0)], 0.45)
	for i in range(12):
		var a := TAU*(i + 0.5)/12.0
		inner.box(Prime.on(a, 0.38, Z + 0.035), Vector3(0.034, 0.40, 0.040), Prime.lie(a), 0.8, 0.005)
	for i in range(8):
		var a := TAU*(i + 0.3)/8.0
		var long := rng.randf_range(0.06, 0.20)
		frame.box(Prime.on(a, 0.700, Z - long*0.45), Vector3(0.070, 0.045, long), Prime.lie(a)*Basis(Vector3.UP, rng.randf_range(-0.35, 0.35))*Basis(Vector3.RIGHT, rng.randf_range(-0.2, 0.3)), 0.7, 0.006)
	for k in range(16):
		var a := rng.randf_range(0.0, TAU)
		var from := Prime.on(a, rng.randf_range(0.25, 0.58), Z + 0.03)
		var reach := rng.randf_range(0.18, 0.62)
		var stray := Vector3(rng.randf_range(-0.22, 0.22), rng.randf_range(-0.22, 0.22), 0)
		(black if k % 3 != 0 else brass).pipe([from, from + Vector3(0, 0, -reach*0.35), from + stray*0.6 + Vector3(0, 0, -reach*0.75), from + stray*1.3 + Vector3(0, 0, -reach*0.9)], rng.randf_range(0.009, 0.017), 0.5, 8)
	# Skin peeled back round the break.
	for i in range(26):
		var a := TAU*(i + rng.randf_range(-0.3, 0.3))/26.0
		var out := Prime.on(a, 1.0, 0.0)
		var side := Prime.on(a + PI*0.5, 1.0, 0.0)*rng.randf_range(0.05, 0.10)
		var tip := Prime.on(a, R + rng.randf_range(-0.05, 0.10), Z - rng.randf_range(0.03, 0.16))
		var root := Prime.on(a, R - 0.004, Z + 0.07)
		for s in [1.0, -1.0]:
			frame.quad(root - side, root + side, tip + side*0.4, tip - side*0.5, out*s, Color(0.5, 0.75, 0.0))

func _runs(brass: Prime.Kit, black: Prime.Kit, frame: Prime.Kit, rng: RandomNumberGenerator) -> void:
	for bundle in [[0.95, 3], [2.1, 3], [3.3, 2], [4.4, 3], [5.9, 2]]:
		var a: float = bundle[0]
		for k in range(bundle[1]):
			var b := a + 0.045*k
			var r := 0.788 - 0.004*(k % 2)
			(black if (k + int(a*10.0)) % 3 == 0 else brass).pipe([Prime.on(b, 0.72, -3.50), Prime.on(b, r, -3.38), Prime.on(b, r, -2.10), Prime.on(b, 0.74, -1.85), Prime.on(b + 0.05, 0.74, -0.65), Prime.on(b, r, -0.38), Prime.on(b, r, 1.50), Prime.on(b, 0.70, 1.78)], 0.0135, rng.randf_range(0.3, 0.8), 9)
		var mid: float = a + 0.0225*(bundle[1] - 1)
		for z in [-3.2, -2.55, -2.2, -0.25, 0.30, 0.85, 1.35]:
			frame.box(Prime.on(mid, 0.790, z), Vector3(0.042*bundle[1] + 0.040, 0.040, 0.030), Prime.lie(mid), 0.7, 0.005)

## Open to the throat, as the sheets insist: an inside and an outside, with a rolled lip.
func _nozzle(frame: Prime.Kit, inner: Prime.Kit, brass: Prime.Kit) -> void:
	var outside: Array = [Vector3(0.40, 2.96, 0), Vector3(0.42, 3.04, 1), Vector3(0.30, 3.10, 0), Vector3(0.27, 3.16, 0)]
	var inside: Array = [Vector3(0.0, 3.13, 0), Vector3(0.20, 3.14, 0)]
	for k in range(13):
		var t := k/12.0
		var r := 0.27 + 0.30*pow(t, 0.62)
		outside.append(Vector3(r, 3.18 + 0.60*t, 0))
		inside.append(Vector3(r - 0.024, 3.18 + 0.60*t, 0))
	outside.append_array([Vector3(0.585, 3.785, 1), Vector3(0.585, 3.80, 1), Vector3(0.546, 3.80, 1)])
	frame.turned(outside, 0.6)
	inside.reverse()
	inner.turned(inside, 0.35, 96, 0.0, TAU, 0.45)
	for k in range(5):
		var t := 0.10 + 0.19*k
		var r := 0.27 + 0.30*pow(t, 0.62)
		var z := 3.18 + 0.60*t
		brass.turned([Vector3(r, z - 0.014, 0), Vector3(r + 0.018, z - 0.010, 1), Vector3(r + 0.018, z + 0.010, 1), Vector3(r + 0.004, z + 0.014, 0)], 0.6, 72)

## One great fan above and one below, the lower with petals gone.
func _fan(side: float, gone: Array) -> void:
	const IN := 0.86
	const OUT := 2.75
	const COUNT := 15
	var arc := PI/COUNT
	var half := arc*0.5
	var cells := ShaderMaterial.new()
	cells.shader = Shader.new()
	# Browner than the fan on the wreck: nothing but black sky stands behind these.
	cells.shader.code = Prime.PETAL.replace("vec3(0.022,0.013,0.013)", "vec3(0.105,0.058,0.046)").replace("vec3(0.050,0.027,0.022)", "vec3(0.190,0.100,0.074)")
	cells.set_shader_parameter("grain_map", RockMaterial.map("grain"))
	var sheet := Prime.Kit.new()
	var ribs := Prime.Kit.new()
	for i in range(COUNT):
		if i in gone:
			continue
		var turn := Basis(Vector3.RIGHT, (i - (COUNT - 1)*0.5)*arc)
		var x := 0.009 if i % 2 == 0 else -0.009
		var at := func(r: float, a: float) -> Vector3: return turn*Vector3(x, cos(a)*r*side, sin(a)*r)
		for k in range(5):
			var r0 := lerpf(IN, OUT, k/5.0) + 0.010
			var r1 := lerpf(IN, OUT, (k + 1)/5.0) - 0.010
			for s in range(3):
				var a0 := lerpf(-half + 0.006, half - 0.006, s/3.0)
				var a1 := lerpf(-half + 0.006, half - 0.006, (s + 1)/3.0)
				sheet.quad(at.call(r0, a0), at.call(r0, a1), at.call(r1, a1), at.call(r1, a0), Vector3.RIGHT, Color.BLACK, 1)
		for s in [-1.0, 1.0]:
			var lean := turn*Basis(Vector3.RIGHT, s*(half - 0.003)*side)
			ribs.box(Vector3(x, 0, 0) + lean*Vector3(0, side*(IN + OUT)*0.5, 0), Vector3(0.032, OUT - IN, 0.018), lean, 0.6, 0.004)
		for k in range(6):
			var r := lerpf(IN, OUT, k/5.0)
			ribs.box(Vector3(x, 0, 0) + turn*Vector3(0, side*r*cos(half*0.6), 0), Vector3(0.028, 0.020, 2.0*r*sin(half)), turn, 0.8 if k == 5 else 0.45, 0.004)
	# The root arch the petals stand on, with its struts to the hull.
	for k in range(9):
		var a := lerpf(-1.35, 1.35, k/8.0)
		var foot := Vector3(0, side*R*0.98, sin(a)*IN*0.92)
		var head := Vector3(0, side*(cos(a)*IN*0.55 + 0.42), sin(a)*IN)
		if absf(head.y) > absf(foot.y) + 0.02:
			ribs.pipe([foot + Vector3(0.06, 0, 0), (foot + head)*0.5 + Vector3(0.03, 0, 0), head], 0.014, 0.6, 7)
			ribs.pipe([foot - Vector3(0.06, 0, 0), (foot + head)*0.5 - Vector3(0.03, 0, 0), head], 0.014, 0.6, 7)
	for pair in [["Cells", sheet, cells], ["Ribs", ribs, Prime.metal(Color(0.34, 0.235, 0.15), 0.9, 0.40, 0.7, Color(0.72, 0.54, 0.35))]]:
		var node := MeshInstance3D.new()
		node.name = "%sFan%s" % ["Upper" if side > 0.0 else "Lower", pair[0]]
		node.position.z = FAN_AT
		node.mesh = (pair[1] as Prime.Kit).done()
		node.material_override = pair[2]
		add_child(node)

func _lamp() -> void:
	bulb = StandardMaterial3D.new()
	bulb.albedo_color = Color(0.3, 0.12, 0.05)
	bulb.emission_enabled = true
	bulb.emission = Color(1.0, 0.42, 0.14)
	var ball := SphereMesh.new()
	ball.radius = 0.020
	ball.height = 0.04
	var node := MeshInstance3D.new()
	node.name = "Lamp"
	node.mesh = ball
	node.material_override = bulb
	node.position = Vector3(0, R + 0.03, -3.30)
	add_child(node)
	lamp = OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.45, 0.16)
	lamp.omni_range = 4.0
	lamp.position = Vector3(0, R + 0.22, -3.36)
	add_child(lamp)
