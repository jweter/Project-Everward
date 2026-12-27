extends RefCounted
## What the player's own machines look like: the ore bin, the research station, the
## press, the miners and the scout. Printed from the crash floor's dust and fitted
## with salvaged metal. Presentation only: every body stays inside its native
## sphere's footprint, and nothing here moves by itself (crash_site.gd does that).
## Lengths in metres; y counts up from the floor, -z is forward for a worker.
const Site := preload("res://earned_eye/site_kit.gd")
const UP := Vector3.UP

# --- The ore bin. y 0 is its rim, as crash_site.gd hangs it. ---------------------
static func cache(parent: Node3D, r: float) -> void:
	var k := Site.Kit.new()
	k.use(Site.PRINT)
	# A printed bowl, thicker at the foot, and the floor inside it.
	k.upright(Vector3.ZERO, [Vector3(r*1.02, -0.13, 0), Vector3(r*1.02, -0.055, 0), Vector3(r*0.965, -0.030, 1), Vector3(r*0.955, 0.052, 0),
		Vector3(r*0.945, 0.060, 1), Vector3(r*0.845, 0.060, 1), Vector3(r*0.835, 0.052, 0), Vector3(r*0.815, -0.070, 0), Vector3(0, -0.070, 0)], 0.55, 56)
	for i in range(8):
		var a := TAU*(i + 0.5)/8.0
		var turn := Basis(UP, -a)
		# Ribs that carry the bowl, each with a steel strap and a bolt.
		k.use(Site.PRINT).box(turn*Vector3(r*0.985, -0.045, 0), Vector3(0.050, 0.150, 0.042), turn, 0.42, 0.006)
		k.use(Site.STEEL).box(turn*Vector3(r*1.075, -0.010, 0), Vector3(0.004, 0.110, 0.020), turn, 0.4, 0.001)
		for y in [-0.050, 0.030]:
			k.bolt(turn*Vector3(r*1.082, y, 0), turn*Vector3.RIGHT, 0.0055, 0.004)
	# The steel rim, bolted down.
	k.use(Site.STEEL).upright(Vector3.ZERO, [Vector3(r*0.985, 0.052, 0), Vector3(r*0.985, 0.066, 1), Vector3(r*0.972, 0.070, 1), Vector3(r*0.838, 0.070, 1), Vector3(r*0.825, 0.066, 1), Vector3(r*0.825, 0.046, 0)], 0.5, 56)
	k.use(Site.FRAME).bolts_round(Vector3(0, 0.070, 0), r*0.905, 24, 0.0055)
	# Where a worker tips its tray: a striped sill on the dock's side, and a lit gauge beside it.
	for a: float in [0.45]:
		var turn := Basis(UP, -a)
		k.use(Site.FRAME).box(turn*Vector3(r*0.965, 0.060, 0), Vector3(0.050, 0.024, 0.140), turn, 0.5, 0.004)
		k.use(Site.HAZARD).box(turn*Vector3(r*0.965, 0.0735, 0), Vector3(0.040, 0.004, 0.130), turn, 0.5, 0.001)
	var g := Basis(UP, -1.18)
	k.use(Site.SHELL).box(g*Vector3(r*1.075, 0.002, 0), Vector3(0.026, 0.120, 0.052), g, 0.6, 0.004)
	k.use(Site.GLASS).box(g*Vector3(r*1.120, 0.006, 0), Vector3(0.003, 0.096, 0.030), g, 0.5, 0.001)
	for i in range(6):
		k.use(Site.SIGNAL).slab(g*Vector3(r*1.127, -0.034 + 0.016*i, 0), Vector3(0.002, 0.008, 0.020), g)
	k.use(Site.RUBBER).pipe([g*Vector3(r*1.10, -0.050, 0.010), g*Vector3(r*1.16, -0.085, 0.03), g*Vector3(r*1.22, -0.098, 0.10), g*Vector3(r*1.12, -0.100, 0.24)], 0.006, 0.5, 7)
	Site.node(parent, "CacheBowl", k, Site.look())

## The taller wall: a second ring printed from hard dark rock, banded and tied down.
static func cache_wall(parent: Node3D, r: float) -> void:
	var k := Site.Kit.new()
	k.use(Site.DARK_PRINT).upright(Vector3.ZERO, [Vector3(r*0.985, 0.070, 0), Vector3(r*0.995, 0.078, 1), Vector3(r*0.985, 0.155, 0), Vector3(r*0.965, 0.163, 1), Vector3(r*0.870, 0.163, 1), Vector3(r*0.855, 0.155, 0), Vector3(r*0.845, 0.070, 0)], 0.75, 56)
	k.use(Site.ACCENT).upright(Vector3.ZERO, [Vector3(r*0.99, 0.103, 0), Vector3(r*1.008, 0.105, 1), Vector3(r*1.008, 0.123, 1), Vector3(r*0.99, 0.125, 0)], 0.5, 56)
	for i in range(8):
		var a := TAU*(i + 0.5)/8.0
		var turn := Basis(UP, -a)
		k.use(Site.STEEL).box(turn*Vector3(r*1.012, 0.098, 0), Vector3(0.007, 0.120, 0.024), turn, 0.4, 0.002)
		k.use(Site.STEEL).box(turn*Vector3(r*0.925, 0.166, 0), Vector3(0.060, 0.007, 0.024), turn, 0.4, 0.002)
		for y in [0.075, 0.140]:
			k.use(Site.FRAME).bolt(turn*Vector3(r*1.024, y, 0), turn*Vector3.RIGHT, 0.0055, 0.004)
	Site.node(parent, "WallRing", k, Site.look())

# --- The research station. y 0 is the floor, x and z count from its native centre. -
static func station(parent: Node3D, at: Vector3, deck: float, bench: Vector3) -> void:
	var k := Site.Kit.new()
	# A printed foot with a chamfered cabinet on it.
	k.use(Site.PRINT).box(Vector3(0, 0.018, 0), Vector3(0.44, 0.05, 0.37), Basis.IDENTITY, 0.45, 0.012)
	k.use(Site.SHELL)
	k.extrude([Vector2(-0.158, 0.040), Vector2(0.158, 0.040), Vector2(0.158, deck - 0.022), Vector2(0.142, deck - 0.004), Vector2(-0.142, deck - 0.004), Vector2(-0.158, deck - 0.022)], -0.188, 0.188, 0.62, 0.004)
	k.use(Site.FRAME).box(Vector3(0, deck + 0.002, 0), Vector3(0.392, 0.014, 0.330), Basis.IDENTITY, 0.5, 0.004)
	k.use(Site.STEEL).box(Vector3(0, deck + 0.011, 0), Vector3(0.372, 0.007, 0.310), Basis.IDENTITY, 0.45, 0.002)
	# Drawers with grips, louvres and a lit seam on each long side.
	for s in [-1.0, 1.0]:
		for i in range(3):
			var x := -0.118 + 0.118*i
			k.use(Site.FRAME).box(Vector3(x, 0.076, s*0.1585), Vector3(0.104, 0.052, 0.003), Basis.IDENTITY, 0.35, 0.001)
			k.use(Site.SHELL).box(Vector3(x, 0.076, s*0.161), Vector3(0.096, 0.044, 0.006), Basis.IDENTITY, 0.75 - 0.15*i, 0.002)
			if i == 1:
				for j in range(5):
					k.use(Site.FRAME).slab(Vector3(x, 0.061 + 0.0075*j, s*0.1645), Vector3(0.074, 0.003, 0.002))
			else:
				k.use(Site.STEEL).rod(Vector3(x - 0.020, 0.086, s*0.171), Vector3(x + 0.020, 0.086, s*0.171), 0.0028, 8)
				for e in [-0.020, 0.020]:
					k.rod(Vector3(x + e, 0.086, s*0.163), Vector3(x + e, 0.086, s*0.172), 0.0022, 6)
		k.use(Site.SIGNAL).slab(Vector3(0, deck - 0.013, s*0.1525), Vector3(0.300, 0.0035, 0.004), Basis(Vector3.RIGHT, s*0.75))
		k.use(Site.ACCENT).box(Vector3(s*0.1895, 0.076, 0), Vector3(0.004, 0.028, 0.230), Basis.IDENTITY, 0.5, 0.001)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			k.use(Site.STEEL).bolt(Vector3(sx*0.176, deck + 0.0145, sz*0.145), UP, 0.0065, 0.005)
			k.use(Site.STEEL).upright(Vector3(sx*0.200, 0.0, sz*0.168), [Vector3(0.026, -0.01, 0), Vector3(0.026, 0.010, 1), Vector3(0.010, 0.016, 1), Vector3(0.010, 0.060, 0), Vector3(0, 0.060, 0)], 0.4, 14)
	# The sample stage: a braced post, a ringed dish, and two lit arms bent over it.
	var stage := Vector3(bench.x - at.x, bench.y - at.y, bench.z - at.z)
	var foot := Vector3(clampf(stage.x, -0.17, 0.17), deck + 0.012, clampf(stage.z, -0.13, 0.13))
	k.use(Site.FRAME).upright(foot, [Vector3(0.040, 0, 0), Vector3(0.040, 0.010, 1), Vector3(0.026, 0.022, 1), Vector3(0.020, 0.030, 0), Vector3(0, 0.030, 0)], 0.5, 20)
	k.use(Site.STEEL).rod(foot + Vector3(0, 0.02, 0), stage + Vector3(0, -0.020, 0), 0.0125, 16)
	k.use(Site.COPPER).upright(foot + Vector3(0, 0.12, 0), [Vector3(0.012, -0.010, 0), Vector3(0.018, -0.008, 1), Vector3(0.018, 0.008, 1), Vector3(0.012, 0.010, 0)], 0.5, 18)
	k.piston(foot + Vector3(0.045, 0.004, 0.030), stage + Vector3(0.030, -0.030, 0.020), 0.008)
	k.piston(foot + Vector3(-0.045, 0.004, 0.030), stage + Vector3(-0.030, -0.030, 0.020), 0.008)
	k.use(Site.FRAME).upright(stage, [Vector3(0, -0.026, 0), Vector3(0.058, -0.026, 0), Vector3(0.086, -0.006, 1), Vector3(0.088, 0.004, 1), Vector3(0.080, 0.005, 1), Vector3(0.066, -0.008, 0), Vector3(0, -0.010, 0)], 0.6, 40)
	k.use(Site.STEEL).upright(stage, [Vector3(0.092, -0.004, 0), Vector3(0.092, 0.006, 1), Vector3(0.084, 0.008, 1), Vector3(0.083, 0.003, 0)], 0.5, 40)
	for a: float in [2.5, 3.8]:
		var out := Vector3(cos(a), 0, -sin(a))
		var knee := stage + out*0.150 + Vector3(0, 0.030, 0)
		var head := stage + out*0.098 + Vector3(0, 0.078, 0)
		k.use(Site.FRAME).rod(stage + out*0.086 + Vector3(0, -0.012, 0), knee, 0.0048, 8)
		k.rod(knee, head, 0.0042, 8)
		k.use(Site.COPPER).rod(knee - Vector3(0, 0, 0.008), knee + Vector3(0, 0, 0.008), 0.008, 12)
		var aim := (stage - head).normalized()
		k.use(Site.SHELL).rod(head - aim*0.012, head + aim*0.014, 0.012, 14)
		k.use(Site.LAMP).rod(head + aim*0.0135, head + aim*0.0155, 0.0095, 14)
	# The spectrometer: a turned column whose glass looks at the stage, with its gold-wrapped cooler.
	var bay := Vector3(0.105, deck + 0.0145, 0.040)
	k.use(Site.SHELL).upright(bay, [Vector3(0.056, 0, 0), Vector3(0.056, 0.052, 1), Vector3(0.050, 0.058, 1), Vector3(0.050, 0.062, 0)], 0.6, 36)
	k.use(Site.FRAME).upright(bay, [Vector3(0.052, 0.060, 0), Vector3(0.052, 0.070, 1), Vector3(0.047, 0.074, 0)], 0.5, 36)
	var dome: Array = []
	for i in range(9):
		var t := PI*0.5*i/8.0
		dome.append(Vector3(0.047*cos(t), 0.073 + 0.040*sin(t), 0))
	k.use(Site.GLASS).upright(bay, dome, 0.5, 36)
	k.use(Site.STEEL).bolts_round(bay + Vector3(0, 0.058, 0), 0.0525, 10, 0.003)
	k.use(Site.ACCENT).upright(bay, [Vector3(0.0565, 0.030, 0), Vector3(0.0572, 0.031, 0), Vector3(0.0572, 0.039, 0), Vector3(0.0565, 0.040, 0)], 0.5, 36)
	k.use(Site.FOIL).box(bay + Vector3(-0.005, 0.030, -0.110), Vector3(0.090, 0.056, 0.066), Basis.IDENTITY, 0.5, 0.010)
	for i in range(7):
		k.use(Site.FRAME).box(bay + Vector3(-0.041 + 0.012*i, 0.068, -0.110), Vector3(0.0022, 0.028, 0.060), Basis.IDENTITY, 0.6, 0.0008)
	k.use(Site.COPPER).pipe([bay + Vector3(-0.020, 0.036, -0.055), bay + Vector3(-0.055, 0.050, -0.065), bay + Vector3(-0.058, 0.040, -0.105)], 0.0045, 0.5, 8)
	k.use(Site.COPPER).pipe([bay + Vector3(0.020, 0.036, -0.052), bay + Vector3(0.048, 0.054, -0.062), bay + Vector3(0.046, 0.040, -0.090)], 0.0045, 0.5, 8)
	# A tilted readout, facing the wreck.
	var tilt := Basis(UP, PI*0.5)*Basis(Vector3.RIGHT, -0.5)
	k.use(Site.FRAME).box(Vector3(0.150, deck + 0.052, 0.128), Vector3(0.076, 0.050, 0.008), tilt, 0.5, 0.003)
	k.use(Site.GLASS).box(Vector3(0.150, deck + 0.052, 0.128) + tilt*Vector3(0, 0, 0.0045), Vector3(0.068, 0.042, 0.002), tilt, 0.5, 0.0005)
	for i in range(9):
		var tall := 0.006 + 0.024*absf(sin(i*1.7))
		k.use(Site.SIGNAL).slab(Vector3(0.150, deck + 0.052, 0.128) + tilt*Vector3(-0.028 + 0.007*i, -0.016 + tall*0.5, 0.0062), Vector3(0.0035, tall, 0.0006), tilt)
	k.use(Site.STEEL).rod(Vector3(0.150, deck + 0.010, 0.128), Vector3(0.150, deck + 0.034, 0.128), 0.005, 8)
	# The mast: a lattice foot, a small dish, and the lamp above it (crash_site.gd).
	var mast := Vector3(-0.14, deck + 0.012, 0.11)
	k.use(Site.STEEL).rod(mast, mast + Vector3(0, 0.215, 0), 0.0058, 10)
	for i in range(3):
		var a := TAU*i/3.0
		k.use(Site.FRAME).rod(mast + Vector3(cos(a)*0.030, 0, sin(a)*0.030), mast + Vector3(0, 0.075, 0), 0.0028, 6)
	var way := Basis(UP, 0.7)*Basis(Vector3.RIGHT, 0.85)
	var was := k.frame
	k.frame = Transform3D(way, mast + Vector3(0, 0.150, 0))
	k.use(Site.SHELL).turned([Vector3(0.006, -0.006, 0), Vector3(0.024, 0.000, 0), Vector3(0.040, 0.013, 0), Vector3(0.048, 0.024, 1), Vector3(0.046, 0.0245, 1), Vector3(0.036, 0.013, 0), Vector3(0.020, 0.004, 0), Vector3(0, 0.001, 0)], 0.6, 28)
	k.use(Site.STEEL).rod(Vector3.ZERO, Vector3(0, 0, 0.034), 0.0024, 6)
	k.use(Site.COPPER).rod(Vector3(0, 0, 0.032), Vector3(0, 0, 0.040), 0.0055, 10)
	k.frame = was
	# Cables leave the cabinet and lie on the floor.
	k.use(Site.RUBBER).pipe([Vector3(0.150, 0.060, 0.155), Vector3(0.165, 0.030, 0.205), Vector3(0.185, 0.008, 0.250), Vector3(0.250, 0.006, 0.300)], 0.0075, 0.5, 8)
	k.use(Site.RUBBER).pipe([Vector3(0.120, 0.060, 0.155), Vector3(0.130, 0.025, 0.200), Vector3(0.140, 0.007, 0.260), Vector3(0.200, 0.005, 0.330)], 0.0055, 0.5, 8)
	var body := Site.node(parent, "StationBody", k, Site.look(Color(0.78, 0.27, 0.05)))
	body.position = Vector3(at.x, at.y, at.z)

# --- The press. y 0 is the floor. ------------------------------------------------
static func press(parent: Node3D, at: Vector3, deck: float) -> MeshInstance3D:
	var k := Site.Kit.new()
	k.use(Site.DARK_PRINT).box(Vector3(0, 0.014, 0), Vector3(0.44, 0.045, 0.37), Basis.IDENTITY, 0.6, 0.012)
	k.use(Site.FRAME).box(Vector3(0, deck*0.5 + 0.012, 0), Vector3(0.385, deck - 0.024, 0.315), Basis.IDENTITY, 0.6, 0.008)
	k.use(Site.STEEL).box(Vector3(0, deck - 0.004, 0), Vector3(0.392, 0.012, 0.322), Basis.IDENTITY, 0.35, 0.003)
	k.use(Site.HAZARD).box(Vector3(0, deck - 0.004, 0.1595), Vector3(0.330, 0.011, 0.006), Basis.IDENTITY, 0.5, 0.001)
	k.use(Site.HAZARD).box(Vector3(0, deck - 0.004, -0.1595), Vector3(0.330, 0.011, 0.006), Basis.IDENTITY, 0.5, 0.001)
	# Four guide columns with nuts, a crosshead and the big cylinder on it.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var q := Vector3(sx*0.128, 0, sz*0.062)
			k.use(Site.STEEL).rod(q + Vector3(0, deck, 0), q + Vector3(0, deck + 0.262, 0), 0.0125, 18)
			for y in [deck + 0.008, deck + 0.305]:
				k.use(Site.FRAME).upright(q + Vector3(0, y, 0), [Vector3(0.023, -0.010, 1), Vector3(0.023, 0.008, 1), Vector3(0.013, 0.012, 1), Vector3(0, 0.013, 0)], 0.5, 6)
	var y0 := deck + 0.235
	k.use(Site.ACCENT).extrude([Vector2(-0.094, y0 + 0.012), Vector2(-0.080, y0), Vector2(0.080, y0), Vector2(0.094, y0 + 0.012), Vector2(0.094, y0 + 0.042), Vector2(0.066, y0 + 0.062), Vector2(-0.066, y0 + 0.062), Vector2(-0.094, y0 + 0.042)], -0.172, 0.172, 0.5, 0.005)
	for sx in [-1.0, 1.0]:
		k.use(Site.FRAME).box(Vector3(sx*0.160, y0 + 0.030, 0), Vector3(0.012, 0.050, 0.150), Basis.IDENTITY, 0.5, 0.003)
	k.use(Site.SHELL).upright(Vector3(0, y0 + 0.058, 0), [Vector3(0.056, 0, 0), Vector3(0.056, 0.012, 1), Vector3(0.046, 0.018, 0), Vector3(0.046, 0.060, 1), Vector3(0.040, 0.066, 1), Vector3(0, 0.066, 0)], 0.6, 32)
	k.use(Site.STEEL).bolts_round(Vector3(0, y0 + 0.070, 0), 0.051, 8, 0.0045)
	k.use(Site.COPPER).upright(Vector3(0, y0 + 0.122, 0), [Vector3(0.014, 0, 0), Vector3(0.014, 0.012, 1), Vector3(0.008, 0.016, 0), Vector3(0, 0.016, 0)], 0.5, 14)
	k.use(Site.RUBBER).pipe([Vector3(0.010, y0 + 0.132, 0), Vector3(0.075, y0 + 0.135, 0.020), Vector3(0.150, y0 + 0.070, 0.060), Vector3(0.178, deck + 0.110, 0.095), Vector3(0.172, deck + 0.030, 0.110)], 0.0065, 0.5, 9)
	k.use(Site.RUBBER).pipe([Vector3(0.046, y0 + 0.095, 0), Vector3(0.105, y0 + 0.095, 0.040), Vector3(0.160, y0 + 0.030, 0.090), Vector3(0.166, deck + 0.070, 0.115), Vector3(0.150, deck + 0.030, 0.118)], 0.0055, 0.5, 9)
	# The accumulator and the pump they feed from.
	k.use(Site.COPPER).upright(Vector3(0.163, deck, 0.118), [Vector3(0.022, 0, 0), Vector3(0.022, 0.050, 1), Vector3(0.015, 0.062, 0), Vector3(0.006, 0.066, 1), Vector3(0, 0.068, 0)], 0.5, 18)
	k.use(Site.SHELL).box(Vector3(-0.150, deck + 0.040, 0.122), Vector3(0.062, 0.078, 0.052), Basis.IDENTITY, 0.6, 0.005)
	k.use(Site.GLASS).box(Vector3(-0.150, deck + 0.050, 0.149), Vector3(0.046, 0.034, 0.003), Basis.IDENTITY, 0.5, 0.001)
	for i in range(4):
		k.use(Site.SIGNAL).slab(Vector3(-0.166 + 0.0105*i, deck + 0.044 + 0.003*i, 0.1512), Vector3(0.006, 0.010 + 0.006*i, 0.001))
	# The bed: a ribbed bolster with the hot plate set in it.
	k.use(Site.FRAME).box(Vector3(0, deck + 0.014, 0), Vector3(0.210, 0.026, 0.150), Basis.IDENTITY, 0.5, 0.005)
	for i in range(9):
		k.use(Site.STEEL).box(Vector3(-0.088 + 0.022*i, deck + 0.014, 0.077), Vector3(0.005, 0.020, 0.008), Basis.IDENTITY, 0.5, 0.001)
		k.use(Site.STEEL).box(Vector3(-0.088 + 0.022*i, deck + 0.014, -0.077), Vector3(0.005, 0.020, 0.008), Basis.IDENTITY, 0.5, 0.001)
	k.use(Site.HEAT).box(Vector3(0, deck + 0.029, 0), Vector3(0.150, 0.008, 0.105), Basis.IDENTITY, 0.5, 0.002)
	k.use(Site.RUBBER).pipe([Vector3(-0.150, 0.050, 0.150), Vector3(-0.170, 0.015, 0.205), Vector3(-0.140, 0.006, 0.270), Vector3(-0.060, 0.005, 0.310)], 0.007, 0.5, 8)
	var body := Site.node(parent, "PressBody", k, Site.look(Color(0.80, 0.29, 0.045)))
	body.position = at
	return body

static func ram() -> ArrayMesh:
	var k := Site.Kit.new()
	k.use(Site.FRAME).box(Vector3(0, -0.012, 0), Vector3(0.285, 0.030, 0.150), Basis.IDENTITY, 0.6, 0.005)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			k.use(Site.COPPER).upright(Vector3(sx*0.128, -0.012, sz*0.062), [Vector3(0.0135, -0.022, 0), Vector3(0.022, -0.020, 1), Vector3(0.022, 0.020, 1), Vector3(0.0135, 0.022, 0)], 0.5, 16)
	k.use(Site.STEEL).upright(Vector3.ZERO, [Vector3(0.026, 0.0, 0), Vector3(0.026, 0.110, 0)], 0.5, 20)
	k.use(Site.STEEL).box(Vector3(0, -0.036, 0), Vector3(0.135, 0.022, 0.095), Basis.IDENTITY, 0.35, 0.004)
	k.use(Site.HEAT).box(Vector3(0, -0.048, 0), Vector3(0.120, 0.004, 0.082), Basis.IDENTITY, 0.5, 0.001)
	return k.done()

static func recycler(parent: Node3D, x: float, floor_y: float, z: float) -> void:
	var k := Site.Kit.new()
	k.use(Site.DARK_PRINT).box(Vector3(0, 0.030, 0), Vector3(0.200, 0.075, 0.270), Basis.IDENTITY, 0.55, 0.008)
	k.use(Site.FRAME).box(Vector3(0, 0.092, 0), Vector3(0.180, 0.052, 0.245), Basis.IDENTITY, 0.5, 0.005)
	for s in [-1.0, 1.0]:
		k.use(Site.SHELL).box(Vector3(0, 0.222, s*0.112), Vector3(0.172, 0.215, 0.016), Basis.IDENTITY, 0.55, 0.004)
		for q: Vector2 in [Vector2(-0.070, 0.135), Vector2(0.070, 0.135), Vector2(-0.070, 0.312), Vector2(0.070, 0.312)]:
			k.use(Site.STEEL).bolt(Vector3(q.x, q.y, s*0.120), Vector3(0, 0, s), 0.006, 0.004)
		# The jaw's flywheel, on an axle through the cheek.
		k.use(Site.FRAME).rod(Vector3(0.050, 0.285, s*0.118), Vector3(0.050, 0.285, s*0.138), 0.046, 28)
		k.use(Site.HAZARD).rod(Vector3(0.050, 0.285, s*0.138), Vector3(0.050, 0.285, s*0.140), 0.034, 24)
		k.use(Site.STEEL).rod(Vector3(0.050, 0.285, s*0.138), Vector3(0.050, 0.285, s*0.146), 0.011, 12)
		# The hopper's two leaning lips, ribbed.
		var lean := Basis(Vector3.BACK, -0.5*s)
		var lip := Vector3(0.098*s, 0.372, 0)
		k.use(Site.SHELL).box(lip, Vector3(0.010, 0.125, 0.245), lean, 0.65, 0.003)
		k.use(Site.HAZARD).box(lip + lean*Vector3(0, 0.064, 0), Vector3(0.014, 0.008, 0.248), lean, 0.5, 0.002)
		for i in range(4):
			k.use(Site.FRAME).box(lip + lean*Vector3(0.007*s, 0, -0.092 + 0.061*i), Vector3(0.008, 0.110, 0.006), lean, 0.5, 0.001)
	k.use(Site.STEEL).box(Vector3(-0.068, 0.230, 0), Vector3(0.020, 0.185, 0.200), Basis.IDENTITY, 0.4, 0.003)
	for i in range(7):
		k.use(Site.STEEL).box(Vector3(-0.055, 0.150 + 0.026*i, 0), Vector3(0.010, 0.010, 0.196), Basis.IDENTITY, 0.6, 0.004)
	# The chute the crushed metal leaves by.
	k.use(Site.STEEL).box(Vector3(-0.112, 0.070, 0), Vector3(0.075, 0.006, 0.130), Basis(Vector3.BACK, 0.55), 0.4, 0.001)
	var body := Site.node(parent, "RecyclerBody", k, Site.look(Color(0.80, 0.29, 0.045)))
	body.position = Vector3(x, floor_y, z)

# --- The workers. ------------------------------------------------------------------
static func _track(k: Site.Kit, side: float, x: float, wide: float, tall: float, long: float) -> void:
	var r := tall*0.5 - 0.004
	var flat := long - tall
	var length := 2.0*flat + TAU*r
	var shoes := roundi(length/0.0135)
	var c := Vector3(side*x, tall*0.5, 0)
	k.use(Site.RUBBER)
	for i in range(shoes):
		var s := length*i/shoes
		var at := Vector3.ZERO
		var turn := 0.0
		if s < flat:
			at = Vector3(0, -r, s - flat*0.5)
		elif s < flat + PI*r:
			turn = (s - flat)/r
			at = Vector3(0, -r*cos(turn), flat*0.5 + r*sin(turn))
		elif s < 2.0*flat + PI*r:
			turn = PI
			at = Vector3(0, r, flat*0.5 - (s - flat - PI*r))
		else:
			turn = PI + (s - 2.0*flat - PI*r)/r
			at = Vector3(0, -r*cos(turn), -flat*0.5 + r*sin(turn))
		var b := Basis(Vector3.RIGHT, -turn)
		k.use(Site.FRAME if i % 2 == 0 else Site.RUBBER).slab(c + at, Vector3(wide, 0.0036, 0.0118), b, 0.3 + 0.4*float(i % 2))
		k.use(Site.STEEL).slab(c + at + b*Vector3(0, -0.0034, 0), Vector3(wide*0.94, 0.0042, 0.0032), b, 0.2)
	k.use(Site.FRAME).box(c, Vector3(wide*0.50, tall*0.52, flat + r*0.6), Basis.IDENTITY, 0.4, 0.004)
	# Road wheels between the shoes, seen from the side.
	for z: float in [-flat*0.5, -flat*0.17, flat*0.17, flat*0.5]:
		var end := absf(z) > flat*0.4
		var w := r*0.78 if end else r*0.62
		var y := 0.0 if end else -r*0.22
		k.use(Site.STEEL).rod(c + Vector3(-side*wide*0.40, y, z), c + Vector3(side*wide*0.42, y, z), w, 18)
		k.use(Site.ACCENT if end else Site.FRAME).rod(c + Vector3(side*wide*0.42, y, z), c + Vector3(side*wide*0.47, y, z), w*0.55, 12)

static func miner(parent: Node3D, mat: Material, number: int) -> void:
	var k := Site.Kit.new()
	for s in [-1.0, 1.0]:
		_track(k, s, 0.0985, 0.042, 0.064, 0.25)
		# Mudguards: a flat top bent down at both ends, with the worker's number on it.
		k.use(Site.SHELL).box(Vector3(s*0.099, 0.0725, 0), Vector3(0.050, 0.005, 0.190), Basis.IDENTITY, 0.65, 0.0015)
		k.box(Vector3(s*0.099, 0.0660, -0.108), Vector3(0.050, 0.004, 0.034), Basis(Vector3.RIGHT, -0.45), 0.6, 0.0012)
		k.box(Vector3(s*0.099, 0.0660, 0.108), Vector3(0.050, 0.004, 0.034), Basis(Vector3.RIGHT, 0.45), 0.6, 0.0012)
		k.use(Site.ACCENT).slab(Vector3(s*0.1195, 0.0753, 0.0), Vector3(0.007, 0.0008, 0.186))
		k.use(Site.FRAME).digit(0, Vector3(s*0.0960 - 0.0095, 0.0755, -0.056), 0.022, Basis(Vector3.RIGHT, -PI*0.5))
		k.digit(number, Vector3(s*0.0960 - 0.0095, 0.0755, -0.056) + Vector3(0.019, 0, 0), 0.022, Basis(Vector3.RIGHT, -PI*0.5))
	# The belly, gold-wrapped where it hides the warm electronics.
	k.use(Site.FRAME).box(Vector3(0, 0.052, 0), Vector3(0.146, 0.046, 0.205), Basis.IDENTITY, 0.5, 0.006)
	k.use(Site.FOIL).box(Vector3(0, 0.080, 0.020), Vector3(0.140, 0.020, 0.150), Basis.IDENTITY, 0.5, 0.005)
	# The sloped nose with its two headlights.
	k.use(Site.SHELL).extrude([Vector2(-0.112, 0.060), Vector2(-0.108, 0.086), Vector2(-0.072, 0.122), Vector2(-0.022, 0.126), Vector2(-0.016, 0.060)], -0.070, 0.070, 0.65, 0.004)
	k.use(Site.ACCENT).extrude([Vector2(-0.0800, 0.1175), Vector2(-0.0720, 0.1235), Vector2(-0.0360, 0.1270), Vector2(-0.0360, 0.1200)], -0.026, 0.026, 0.5, 0.0012)
	for s in [-1.0, 1.0]:
		var q := Vector3(s*0.047, 0.1030, -0.0920)
		k.use(Site.FRAME).rod(q, q + Vector3(0, 0.004, -0.016), 0.0145, 18)
		k.use(Site.STEEL).rod(q + Vector3(0, 0.0038, -0.0155), q + Vector3(0, 0.0043, -0.0175), 0.0135, 18)
		k.use(Site.LAMP).rod(q + Vector3(0, 0.0042, -0.0172), q + Vector3(0, 0.0046, -0.0186), 0.0102, 18)
	k.use(Site.HAZARD).box(Vector3(0, 0.050, -0.111), Vector3(0.150, 0.020, 0.010), Basis.IDENTITY, 0.5, 0.003)
	k.use(Site.STEEL)
	for s in [-1.0, 1.0]:
		k.bolt(Vector3(s*0.055, 0.050, -0.116), Vector3.FORWARD, 0.0045, 0.003)
		k.rod(Vector3(s*0.0725, 0.106, -0.060), Vector3(s*0.0725, 0.106, -0.030), 0.0028, 6)
	# The drill's cradle: two arms, two pistons, a motor with cooling rings, a hose.
	for s in [-1.0, 1.0]:
		k.use(Site.FRAME).box(Vector3(s*0.031, 0.069, -0.119), Vector3(0.009, 0.018, 0.045), Basis.IDENTITY, 0.5, 0.002)
		k.piston(Vector3(s*0.040, 0.042, -0.106), Vector3(s*0.030, 0.056, -0.142), 0.0062)
	k.use(Site.FRAME).rod(Vector3(0, 0.070, -0.108), Vector3(0, 0.070, -0.146), 0.0255, 22)
	for i in range(4):
		k.use(Site.STEEL).rod(Vector3(0, 0.070, -0.114 - 0.008*i), Vector3(0, 0.070, -0.117 - 0.008*i), 0.0282, 22)
	k.use(Site.RUBBER).pipe([Vector3(0.018, 0.090, -0.128), Vector3(0.028, 0.112, -0.128), Vector3(0.030, 0.116, -0.105), Vector3(0.026, 0.104, -0.088)], 0.0042, 0.5, 8)
	# Eyes on a short neck.
	k.use(Site.STEEL).rod(Vector3(-0.040, 0.120, -0.044), Vector3(-0.040, 0.158, -0.044), 0.0052, 10)
	k.use(Site.COPPER).rod(Vector3(-0.040, 0.150, -0.044), Vector3(-0.040, 0.157, -0.044), 0.0090, 12)
	k.use(Site.SHELL).box(Vector3(-0.040, 0.168, -0.046), Vector3(0.052, 0.022, 0.026), Basis.IDENTITY, 0.7, 0.004)
	for s in [-1.0, 1.0]:
		k.use(Site.FRAME).rod(Vector3(-0.040 + s*0.0135, 0.168, -0.058), Vector3(-0.040 + s*0.0135, 0.168, -0.0635), 0.0088, 16)
		k.use(Site.GLASS).rod(Vector3(-0.040 + s*0.0135, 0.168, -0.0632), Vector3(-0.040 + s*0.0135, 0.168, -0.0650), 0.0068, 16)
	# The battery at the back: finned, strapped, with its charging port and a whip aerial.
	k.use(Site.FRAME).box(Vector3(0, 0.083, 0.106), Vector3(0.118, 0.044, 0.026), Basis.IDENTITY, 0.4, 0.004)
	for i in range(11):
		k.use(Site.STEEL).box(Vector3(-0.050 + 0.010*i, 0.084, 0.121), Vector3(0.0022, 0.038, 0.011), Basis.IDENTITY, 0.35, 0.0007)
	k.use(Site.ACCENT).box(Vector3(0, 0.1065, 0.107), Vector3(0.122, 0.005, 0.030), Basis.IDENTITY, 0.5, 0.0015)
	k.use(Site.COPPER).rod(Vector3(0.040, 0.052, 0.103), Vector3(0.040, 0.052, 0.113), 0.0085, 14)
	k.use(Site.RUBBER).rod(Vector3(0.040, 0.052, 0.112), Vector3(0.040, 0.052, 0.1145), 0.0055, 12)
	k.use(Site.FRAME).rod(Vector3(0.058, 0.106, 0.098), Vector3(0.058, 0.122, 0.098), 0.0042, 8)
	k.use(Site.STEEL).pipe([Vector3(0.058, 0.120, 0.098), Vector3(0.058, 0.190, 0.101), Vector3(0.059, 0.250, 0.110)], 0.0011, 0.5, 5)
	Site.node(parent, "BotBody", k, mat)

## The open tray. It is drawn half as wide again once a wider one is fitted.
static func tray() -> ArrayMesh:
	var k := Site.Kit.new()
	k.use(Site.FRAME).box(Vector3(0, -0.012, 0), Vector3(0.128, 0.004, 0.104), Basis.IDENTITY, 0.4, 0.001)
	for s in [-1.0, 1.0]:
		var lean := Basis(Vector3.BACK, -0.16*s)
		k.use(Site.SHELL).box(Vector3(s*0.0665, 0.004, 0), Vector3(0.004, 0.036, 0.108), lean, 0.55, 0.0012)
		for i in range(4):
			k.use(Site.FRAME).box(Vector3(s*0.0695, 0.003, -0.042 + 0.028*i), Vector3(0.005, 0.030, 0.005), lean, 0.5, 0.001)
		k.use(Site.STEEL).box(Vector3(s*0.0695, 0.022, 0), Vector3(0.007, 0.004, 0.110), Basis.IDENTITY, 0.45, 0.001)
		k.use(Site.SHELL).box(Vector3(0, 0.003, s*0.0525), Vector3(0.130, 0.032, 0.004), Basis.IDENTITY, 0.55, 0.0012)
	return k.done()

## The auger: a hardened core with two flutes wound round it. Its point is at -z.
static func auger() -> ArrayMesh:
	var k := Site.Kit.new()
	k.use(Site.STEEL).turned([Vector3(0, -0.110, 0), Vector3(0.004, -0.104, 1), Vector3(0.0085, -0.080, 0), Vector3(0.0105, -0.024, 0), Vector3(0.0215, -0.020, 1), Vector3(0.0215, -0.008, 1), Vector3(0, -0.008, 0)], 0.4, 18)
	var steps := 46
	for f in range(2):
		for i in range(steps):
			var ring: Array = []
			for e in [i, i + 1]:
				var t := float(e)/steps
				var a := t*TAU*2.6 + PI*f
				var r := lerpf(0.0060, 0.0265, pow(t, 0.75))
				var out := Vector3(cos(a), sin(a), 0)
				var z := lerpf(-0.106, -0.024, t)
				ring.append([out*0.004 + Vector3(0, 0, z), out*r + Vector3(0, 0, z - 0.001), out*r + Vector3(0, 0, z + 0.002), out*0.004 + Vector3(0, 0, z + 0.0035)])
			var p: Array = ring[0]
			var q: Array = ring[1]
			k.quad(p[0], p[1], q[1], q[0], Vector3.FORWARD, Color(0, 0.6, 0), 1)
			k.quad(p[2], p[3], q[3], q[2], Vector3.BACK, Color(0, 0.4, 0.15), 2)
			k.quad(p[1], p[2], q[2], q[1], p[1] + q[1] - Vector3(0, 0, p[1].z + q[1].z), Color(1, 0.9, 0), 3)
	return k.done()

## The strip that says what a worker is doing, seen from behind, above and the front.
static func miner_lamp() -> ArrayMesh:
	var k := Site.Kit.new()
	k.slab(Vector3(0, 0.0965, 0.1202), Vector3(0.086, 0.0050, 0.002))
	k.slab(Vector3(0, 0.1272, -0.0270), Vector3(0.090, 0.0016, 0.0040))
	k.rod(Vector3(-0.040, 0.179, -0.046), Vector3(-0.040, 0.186, -0.046), 0.0058, 12)
	return k.done()

static func scout(parent: Node3D, mat: Material) -> void:
	var k := Site.Kit.new()
	for s in [-1.0, 1.0]:
		_track(k, s, 0.088, 0.034, 0.058, 0.23)
		k.use(Site.SHELL).box(Vector3(s*0.088, 0.066, 0), Vector3(0.042, 0.004, 0.170), Basis.IDENTITY, 0.65, 0.0012)
		k.box(Vector3(s*0.088, 0.0605, -0.097), Vector3(0.042, 0.0035, 0.030), Basis(Vector3.RIGHT, -0.42), 0.6, 0.001)
		k.box(Vector3(s*0.088, 0.0605, 0.097), Vector3(0.042, 0.0035, 0.030), Basis(Vector3.RIGHT, 0.42), 0.6, 0.001)
		k.use(Site.ACCENT).slab(Vector3(s*0.100, 0.0685, 0), Vector3(0.010, 0.0008, 0.166))
	k.use(Site.FOIL).box(Vector3(0, 0.054, 0), Vector3(0.134, 0.040, 0.186), Basis.IDENTITY, 0.5, 0.007)
	k.use(Site.SHELL).extrude([Vector2(-0.102, 0.062), Vector2(-0.094, 0.080), Vector2(-0.066, 0.100), Vector2(0.088, 0.096), Vector2(0.098, 0.084), Vector2(0.098, 0.062)], -0.064, 0.064, 0.68, 0.004)
	k.use(Site.ACCENT).extrude([Vector2(-0.0910, 0.0820), Vector2(-0.0660, 0.1015), Vector2(-0.0400, 0.1010), Vector2(-0.0400, 0.0900)], -0.018, 0.018, 0.5, 0.001)
	# Solar wings folded out over the tail.
	for s in [-1.0, 1.0]:
		k.use(Site.FRAME).box(Vector3(s*0.052, 0.1085, 0.062), Vector3(0.094, 0.005, 0.082), Basis(Vector3.BACK, s*0.14), 0.5, 0.0015)
		k.use(Site.CELL).box(Vector3(s*0.052, 0.1118, 0.062), Vector3(0.088, 0.0020, 0.076), Basis(Vector3.BACK, s*0.14), 0.5, 0.0005)
		k.use(Site.FRAME).rod(Vector3(s*0.040, 0.092, -0.0840), Vector3(s*0.040, 0.094, -0.0980), 0.0115, 16)
		k.use(Site.LAMP).rod(Vector3(s*0.040, 0.094, -0.0975), Vector3(s*0.040, 0.0942, -0.0995), 0.0084, 16)
	# The mast: a tapered tube, a clamp for the scanner, cables wound up it.
	k.use(Site.STEEL).upright(Vector3(0, 0.098, -0.05), [Vector3(0.016, 0, 0), Vector3(0.016, 0.006, 1), Vector3(0.0085, 0.012, 0), Vector3(0.0065, 0.155, 0), Vector3(0, 0.156, 0)], 0.5, 14)
	for i in range(2):
		var wound: Array = []
		for j in range(9):
			var a := j*0.75 + PI*i
			wound.append(Vector3(cos(a)*0.0095, 0.105 + 0.017*j, -0.05 + sin(a)*0.0095))
		k.use(Site.RUBBER).pipe(wound, 0.0020, 0.5, 5)
	k.use(Site.COPPER).upright(Vector3(0, 0.245, -0.05), [Vector3(0.007, 0, 0), Vector3(0.012, 0.002, 1), Vector3(0.012, 0.012, 1), Vector3(0, 0.014, 0)], 0.5, 14)
	# The corer on the nose.
	k.use(Site.FRAME).rod(Vector3(0, 0.050, -0.094), Vector3(0, 0.050, -0.120), 0.0185, 18)
	k.use(Site.STEEL).rod(Vector3(0, 0.050, -0.118), Vector3(0, 0.050, -0.182), 0.0105, 16)
	k.use(Site.COPPER).rod(Vector3(0, 0.050, -0.180), Vector3(0, 0.050, -0.190), 0.0122, 16)
	k.use(Site.RUBBER).pipe([Vector3(0.014, 0.062, -0.105), Vector3(0.030, 0.082, -0.112), Vector3(0.026, 0.088, -0.088)], 0.0035, 0.5, 7)
	k.use(Site.STEEL).pipe([Vector3(-0.050, 0.096, 0.092), Vector3(-0.050, 0.170, 0.096), Vector3(-0.051, 0.225, 0.106)], 0.0010, 0.5, 5)
	Site.node(parent, "ScoutBody", k, mat)

## The scanner's head: a dish, its feed on three struts, and a counterweight.
static func scout_dish() -> ArrayMesh:
	var k := Site.Kit.new()
	k.use(Site.FRAME).box(Vector3(0, -0.004, 0.004), Vector3(0.026, 0.020, 0.020), Basis.IDENTITY, 0.5, 0.003)
	k.frame = Transform3D(Basis(Vector3.RIGHT, 0.42), Vector3(0, 0.010, -0.010))
	var bowl: Array = []
	for i in range(8):
		var t := i/7.0
		bowl.append(Vector3(0.052*t, -0.026*t*t, 0))
	bowl.append(Vector3(0.0545, -0.0275, 1))
	for i in range(8):
		var t := 1.0 - i/7.0
		bowl.append(Vector3(0.054*t, -0.026*t*t + 0.0030, 0))
	k.use(Site.SHELL).turned(bowl, 0.7, 36)
	for i in range(3):
		var a := TAU*i/3.0
		k.use(Site.STEEL).rod(Vector3(cos(a)*0.043, sin(a)*0.043, -0.018), Vector3(0, 0, -0.052), 0.0014, 5)
	k.use(Site.COPPER).rod(Vector3(0, 0, -0.046), Vector3(0, 0, -0.057), 0.0065, 12)
	return k.done()

static func scout_lamp() -> ArrayMesh:
	var k := Site.Kit.new()
	k.slab(Vector3(0, 0.078, 0.0992), Vector3(0.080, 0.0045, 0.002))
	k.slab(Vector3(0, 0.1002, -0.0300), Vector3(0.084, 0.0016, 0.0040))
	k.rod(Vector3(0, 0.262, -0.036), Vector3(0, 0.268, -0.036), 0.0045, 10)
	return k.done()

## A stake with a lit head, left where a site was surveyed.
static func beacon() -> ArrayMesh:
	var k := Site.Kit.new()
	k.use(Site.STEEL).rod(Vector3(0, -0.02, 0), Vector3(0, 0.285, 0), 0.0050, 10)
	for i in range(3):
		var a := TAU*i/3.0
		var out := Vector3(cos(a), 0, sin(a))
		k.use(Site.FRAME).rod(Vector3(0, 0.110, 0), out*0.060, 0.0030, 7)
		k.use(Site.FRAME).upright(out*0.062, [Vector3(0.012, -0.004, 0), Vector3(0.012, 0.004, 1), Vector3(0, 0.006, 0)], 0.5, 10)
	k.use(Site.HAZARD).rod(Vector3(0, 0.170, 0), Vector3(0, 0.215, 0), 0.0072, 12)
	k.use(Site.FRAME).upright(Vector3(0, 0.285, 0), [Vector3(0.006, -0.006, 0), Vector3(0.020, 0.0, 1), Vector3(0.020, 0.006, 1), Vector3(0, 0.007, 0)], 0.5, 16)
	k.use(Site.FRAME).upright(Vector3(0, 0.330, 0), [Vector3(0.020, 0, 1), Vector3(0.016, 0.006, 1), Vector3(0, 0.008, 0)], 0.5, 16)
	return k.done()

## A small signal light in a wire cage, on a foot at y 0.
static func signal_lamp() -> ArrayMesh:
	var k := Site.Kit.new()
	k.upright(Vector3.ZERO, [Vector3(0.0095, -0.008, 0), Vector3(0.0095, 0.008, 0), Vector3(0.006, 0.013, 0), Vector3(0, 0.0145, 0)], 0.5, 16)
	return k.done()

static func lamp_glow(colour: Color, energy := 3.0) -> StandardMaterial3D:
	var glow := StandardMaterial3D.new()
	glow.albedo_color = colour
	glow.emission_enabled = true
	glow.emission = colour
	glow.emission_energy_multiplier = energy
	return glow
