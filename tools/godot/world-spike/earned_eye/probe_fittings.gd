extends RefCounted
## The shapes of what the player bolts to the probe (docs/UPGRADE_REVEAL_MK1.md): large
## enough to be seen from across the basin, each in a place of its own. Measured in the
## hull's frame: x starboard, y up, z astern, about the barrel's own axis. Presentation only.
const PrimeHull := preload("res://earned_eye/prime_hull.gd")
const PrimeArm := preload("res://earned_eye/prime_arm.gd")
const R := PrimeHull.R
const STERN := PrimeHull.STERN
const MOST_COLLECTORS := 4
const MOST_BATTERIES := 3
const CELL := """
shader_type spatial;
render_mode cull_back;
void fragment() {
	// Thin silver fingers over dark blue glass; far away they melt into it.
	vec2 px=fwidth(UV*vec2(3.0,18.0));
	vec2 to=abs(fract(UV*vec2(3.0,18.0))-0.5);
	float bus=smoothstep(0.5-0.045-px.x,0.5-0.02,to.x)*(1.0-smoothstep(0.3,0.8,px.x));
	float finger=smoothstep(0.5-0.10-px.y,0.5-0.04,to.y)*(1.0-smoothstep(0.3,0.8,px.y));
	float trace=max(bus,finger*0.26);
	ALBEDO=mix(mix(vec3(0.014,0.040,0.150),vec3(0.034,0.046,0.200),COLOR.g),vec3(0.55,0.57,0.60),trace);
	METALLIC=mix(0.10,0.8,trace); ROUGHNESS=mix(0.13,0.34,trace); SPECULAR=0.35;
	CLEARCOAT=0.18; CLEARCOAT_ROUGHNESS=0.10;
}
"""
static var _cell: ShaderMaterial
static var _lit: StandardMaterial3D

static func cell_look() -> ShaderMaterial:
	if _cell == null:
		var shader := Shader.new()
		shader.code = CELL
		_cell = ShaderMaterial.new()
		_cell.shader = shader
	return _cell

## The small windows of a battery that is charged.
static func lit_look() -> StandardMaterial3D:
	if _lit == null:
		_lit = StandardMaterial3D.new()
		_lit.albedo_color = Color(0.05, 0.10, 0.08)
		_lit.emission_enabled = true
		_lit.emission = Color(0.36, 0.95, 0.62)
		_lit.emission_energy_multiplier = 1.4
	return _lit

static func on(angle: float, r: float, z: float) -> Vector3:
	return PrimeHull.on(angle, r, z)

static func put(out: PrimeArm.Parts, parent: Node3D, label: String) -> void:
	PrimeArm.add_parts(out, parent, label)

static func build(kind: String, parent: Node3D, n := 0) -> void:
	match kind:
		"collector": collector(parent, n)
		"battery": battery(parent, n)
		"tray": tray(parent)
		"metrology": metrology(parent)
		"screen": screen(parent)
		"drive": drive(parent)
		"vibration": vibration(parent)
		"thruster": thruster(parent)
		"launch-nozzle": launch_nozzle(parent)

## A wing of cells on the hull's shoulder: first to port, then to starboard, then ahead of those.
static func collector(parent: Node3D, n: int) -> void:
	var side := -1.0 if n % 2 == 0 else 1.0
	var z := 0.24 if n < 2 else -0.56
	var root := on(PI*0.5 - side*deg_to_rad(47.0), R + 0.055, z)
	# x out from the hull along the wing, y the lit face, z astern.
	var out_way := Vector3(side*cos(0.20), sin(0.20), 0.0)
	var wing := Transform3D(Basis(out_way, Vector3(-side*sin(0.20)*side*side, cos(0.20), 0.0) if side > 0.0 else Vector3(sin(0.20), cos(0.20), 0.0), Vector3(0, 0, side)), root)
	var out := PrimeArm.Parts.new()
	out.frame = wing
	var alloy := out.of("alloy")
	var brass := out.of("bronze")
	const LONG := 0.86
	const WIDE := 0.70
	# Edge frame, two ribs under it, a hinge along the hull.
	for x: float in [0.05, 0.05 + LONG]:
		alloy.box(Vector3(x, 0, 0), Vector3(0.024, 0.034, WIDE + 0.024), Basis.IDENTITY, 0.8, 0.005)
	for s: float in [-1.0, 1.0]:
		alloy.box(Vector3(0.05 + LONG*0.5, 0, s*WIDE*0.5), Vector3(LONG, 0.034, 0.024), Basis.IDENTITY, 0.8, 0.005)
		alloy.box(Vector3(0.05 + LONG*0.5, -0.024, s*WIDE*0.22), Vector3(LONG, 0.026, 0.020), Basis.IDENTITY, 0.5, 0.004)
		brass.box(Vector3(0.0, -0.01, s*WIDE*0.30), Vector3(0.09, 0.050, 0.10), Basis.IDENTITY, 0.7, 0.008)
		alloy.pipe([Vector3(0.0, 0.0, s*WIDE*0.30 - 0.07), Vector3(0.0, 0.0, s*WIDE*0.30 + 0.07)], 0.020, 0.7, 12)
		# A strut from low on the barrel to the middle of the wing.
		var foot: Vector3 = wing.affine_inverse()*on(PI*0.5 - side*deg_to_rad(84.0), R, z + s*side*WIDE*0.22)
		alloy.pipe([foot, Vector3(0.05 + LONG*0.55, -0.036, s*WIDE*0.22)], 0.014, 0.8, 10)
		brass.box(foot, Vector3(0.05, 0.05, 0.06), Basis.IDENTITY, 0.6, 0.008)
	out.of("dark").box(Vector3(0.05 + LONG*0.5, -0.006, 0), Vector3(LONG - 0.02, 0.012, WIDE - 0.02), Basis.IDENTITY, 0.4, 0.002)
	out.of("hose").pipe([Vector3(0.10, -0.03, 0.05), Vector3(0.0, -0.06, 0.06), wing.affine_inverse()*on(PI*0.5 - side*deg_to_rad(52.0), R + 0.01, z + 0.16*side)], 0.011, 0.5, 8)
	put(out, parent, "Wing")
	var cells := PrimeHull.Kit.new()
	cells.frame = wing
	const ROWS := 5
	const LINES := 4
	for i in ROWS:
		for k in LINES:
			var a := Vector3(0.066 + (LONG - 0.032)*i/ROWS + 0.006, 0.008, -WIDE*0.5 + 0.016 + (WIDE - 0.032)*k/LINES + 0.006)
			var b := a + Vector3((LONG - 0.032)/ROWS - 0.012, 0, (WIDE - 0.032)/LINES - 0.012)
			_cell_quad(cells, a, b, fposmod(i*0.37 + k*0.61, 1.0))
	var glass := MeshInstance3D.new()
	glass.name = "WingCells"
	glass.mesh = cells.done()
	glass.material_override = cell_look()
	parent.add_child(glass)

static func _cell_quad(kit: PrimeHull.Kit, a: Vector3, b: Vector3, tone: float) -> void:
	var corners := [a, Vector3(b.x, a.y, a.z), b, Vector3(a.x, a.y, b.z)]
	var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	kit.st.set_smooth_group(-1)
	kit.st.set_color(Color(0, tone, 0))
	var order := [0, 1, 2, 0, 2, 3]
	# Seen from the lit side whichever way the wing's frame is handed.
	var turned: Vector3 = (kit.frame.basis*(corners[1] - corners[0])).cross(kit.frame.basis*(corners[2] - corners[0]))
	if turned.dot(Vector3.UP) > 0.0:
		order.reverse()
	for i in order:
		kit.st.set_uv(uv[i])
		kit.st.add_vertex(kit.frame*corners[i])

## A pack on the starboard flank, across from the one she woke on; the next ones ahead of it.
static func battery(parent: Node3D, n: int) -> void:
	var c := Vector3(0.965, -0.20, 0.52 - 0.40*n)
	var size := Vector3(0.30, 0.44, 0.34)
	var out := PrimeArm.Parts.new()
	var dark := out.of("dark")
	var alloy := out.of("alloy")
	var brass := out.of("bronze")
	dark.box(c, size, Basis.IDENTITY, 0.6, 0.018)
	for k in 6:
		alloy.box(c + Vector3(size.x*0.5 + 0.007, -0.03, (k - 2.5)*0.050), Vector3(0.020, 0.27, 0.014), Basis.IDENTITY, 0.4, 0.003)
	for y: float in [-0.195, 0.195]:
		alloy.box(c + Vector3(0, y, 0), size*Vector3(1, 0, 1) + Vector3(0.028, 0.042, 0.028), Basis.IDENTITY, 0.8, 0.008)
		for z: float in [-0.12, 0.0, 0.12]:
			brass.bolt(c + Vector3(size.x*0.5 + 0.014, y, z), Vector3.RIGHT, 0.011, 0.009)
	for z: float in [-0.11, 0.11]:
		brass.box(c + Vector3(0, size.y*0.5 + 0.004, z), Vector3(size.x + 0.036, 0.012, 0.040), Basis.IDENTITY, 0.5, 0.004)
		brass.box(c + Vector3(size.x*0.5 + 0.018, 0, z), Vector3(0.010, size.y + 0.02, 0.040), Basis.IDENTITY, 0.5, 0.004)
		for y: float in [-0.12, 0.12]:
			alloy.box(c + Vector3(-size.x*0.5 - 0.05, y, z), Vector3(0.16, 0.045, 0.045), Basis.IDENTITY, 0.8, 0.007)
	for k in 2:
		var top := c + Vector3(-0.06 + 0.12*k, size.y*0.5 + 0.022, 0)
		brass.box(top, Vector3(0.046, 0.044, 0.046), Basis.IDENTITY, 0.8, 0.006)
		out.of("hose").pipe([top, top + Vector3(0, 0.09, 0), on(0.42 + 0.05*k, 0.80, c.z + 0.03*k), on(0.75 + 0.05*k, 0.775, c.z - 0.02)], 0.015, 0.5, 9)
	put(out, parent, "Pack")
	var windows := PrimeHull.Kit.new()
	for k in 5:
		windows.box(c + Vector3(size.x*0.5 + 0.012, 0.145, (k - 2)*0.044), Vector3(0.012, 0.020, 0.030), Basis.IDENTITY, 0.5, 0.002)
	var lit := MeshInstance3D.new()
	lit.name = "PackLamps"
	lit.mesh = windows.done()
	lit.material_override = lit_look()
	parent.add_child(lit)

## An open rack on the stern, with the bins the samples ride in.
static func tray(parent: Node3D) -> void:
	var out := PrimeArm.Parts.new()
	var c := Vector3(0.34, -0.10, STERN + 0.17)
	var size := Vector3(0.52, 0.30, 0.28)
	var alloy := out.of("alloy")
	var bright := out.of("bright")
	bright.box(c + Vector3(0, -size.y*0.5, 0), Vector3(size.x, 0.016, size.z), Basis.IDENTITY, 0.7, 0.004)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			alloy.box(c + Vector3(sx*size.x*0.5, 0, sz*size.z*0.5), Vector3(0.026, size.y + 0.03, 0.026), Basis.IDENTITY, 0.8, 0.005)
		for y: float in [-0.02, 0.14]:
			alloy.pipe([c + Vector3(sx*size.x*0.5, y, -size.z*0.5), c + Vector3(sx*size.x*0.5, y, size.z*0.5)], 0.009, 0.7, 8)
		alloy.box(c + Vector3(sx*0.18, -0.13, -size.z*0.5 - 0.02), Vector3(0.05, 0.06, 0.08), Basis.IDENTITY, 0.6, 0.006)
	for y: float in [-0.02, 0.14]:
		for sz: float in [-1.0, 1.0]:
			alloy.pipe([c + Vector3(-size.x*0.5, y, sz*size.z*0.5), c + Vector3(size.x*0.5, y, sz*size.z*0.5)], 0.009, 0.7, 8)
	for i: int in 3:
		var at := c + Vector3((i - 1)*0.165, -0.045, 0)
		var wall := out.of("bronze" if i == 1 else "dark")
		for s: float in [-1.0, 1.0]:
			wall.box(at + Vector3(s*0.070, 0, 0), Vector3(0.010, 0.18, 0.225), Basis.IDENTITY, 0.6, 0.003)
			wall.box(at + Vector3(0, 0, s*0.110), Vector3(0.150, 0.18, 0.010), Basis.IDENTITY, 0.6, 0.003)
		wall.box(at + Vector3(0, -0.085, 0), Vector3(0.150, 0.010, 0.225), Basis.IDENTITY, 0.3, 0.003)
		alloy.pipe([at + Vector3(-0.04, 0.09, 0.118), at + Vector3(-0.04, 0.12, 0.128), at + Vector3(0.04, 0.12, 0.128), at + Vector3(0.04, 0.09, 0.118)], 0.005, 0.9, 7)
	put(out, parent, "Rack")

## A balance: a cup hung from a beam, in a frame with a scale behind it.
static func metrology(parent: Node3D) -> void:
	var out := PrimeArm.Parts.new()
	var c := Vector3(-0.02, 0.40, STERN + 0.12)
	var alloy := out.of("alloy")
	var bright := out.of("bright")
	var brass := out.of("bronze")
	out.of("dark").box(c + Vector3(0, 0, -0.09), Vector3(0.34, 0.34, 0.05), Basis.IDENTITY, 0.6, 0.010)
	alloy.box(c + Vector3(0, -0.16, 0), Vector3(0.36, 0.035, 0.22), Basis.IDENTITY, 0.7, 0.008)
	for s: float in [-1.0, 1.0]:
		alloy.box(c + Vector3(s*0.165, 0.01, 0.0), Vector3(0.028, 0.32, 0.05), Basis.IDENTITY, 0.8, 0.006)
	bright.box(c + Vector3(0, 0.15, 0.0), Vector3(0.36, 0.030, 0.05), Basis.IDENTITY, 0.9, 0.006)
	bright.box(c + Vector3(0, 0.085, 0.03), Vector3(0.24, 0.014, 0.018), Basis(Vector3.BACK, 0.10), 0.9, 0.003)
	brass.turned_at(c + Vector3(0, 0.085, 0.04), 0.022, 0.030)
	for s: float in [-1.0, 1.0]:
		var hang := c + Vector3(s*0.105, 0.085 + s*0.011, 0.03)
		brass.pipe([hang, hang + Vector3(0, -0.12, 0)], 0.0035, 0.8, 6)
		var cup := Transform3D(Basis(Vector3.RIGHT, PI*0.5), hang + Vector3(0, -0.13, 0))
		bright.frame = cup
		bright.turned([Vector3(0.0, 0.020, 0), Vector3(0.036, 0.018, 0), Vector3(0.046, 0.0, 1), Vector3(0.043, 0.0, 1), Vector3(0.034, 0.014, 0), Vector3(0.0, 0.016, 0)], 0.7, 24)
		bright.frame = Transform3D.IDENTITY
	for k in 11:
		brass.box(c + Vector3((k - 5)*0.022, 0.032, -0.062), Vector3(0.003, 0.030 if k % 5 == 0 else 0.018, 0.004), Basis.IDENTITY, 0.8, 0.001)
	put(out, parent, "Balance")

## Three sieves in a stack, each finer than the one above, on a shaker.
static func screen(parent: Node3D) -> void:
	var out := PrimeArm.Parts.new()
	var c := Vector3(-0.34, -0.06, STERN + 0.17)
	var upright := Basis(Vector3.RIGHT, PI*0.5)      # the kits turn things about z
	out.of("alloy").box(c + Vector3(0, -0.19, -0.02), Vector3(0.34, 0.035, 0.30), Basis.IDENTITY, 0.6, 0.008)
	for i: int in 3:
		var kind: String = ["bright", "bronze", "bright"][i]
		var kit := out.of(kind)
		kit.frame = Transform3D(upright, c + Vector3(0, 0.12 - 0.105*i, 0))
		kit.turned([Vector3(0.128, -0.045, 1), Vector3(0.138, -0.045, 1), Vector3(0.138, -0.034, 1), Vector3(0.130, -0.028, 0), Vector3(0.130, 0.030, 0), Vector3(0.138, 0.036, 1), Vector3(0.138, 0.046, 1), Vector3(0.122, 0.046, 0)], 0.7, 40)
		kit.turned([Vector3(0.128, -0.045, 1), Vector3(0.124, 0.046, 0)], 0.3, 40, 0.0, TAU, 0.4)
		kit.frame = Transform3D.IDENTITY
		var mesh := out.of("alloy")
		var lines: int = [6, 10, 16][i]
		for k in lines:
			var x := lerpf(-0.12, 0.12, (k + 0.5)/lines)
			var half := sqrt(maxf(0.125*0.125 - x*x, 0.0))
			for turn in [Basis.IDENTITY, Basis(Vector3.UP, PI*0.5)]:
				mesh.box(c + Vector3(0, 0.115 - 0.105*i, 0) + turn*Vector3(x, 0, 0), Vector3(0.004, 0.004, half*2.0), turn, 0.9, 0.001)
	for i: int in 3:
		var a := TAU*i/3.0 + 0.5
		out.of("alloy").pipe([c + Vector3(cos(a)*0.150, -0.18, sin(a)*0.150), c + Vector3(cos(a)*0.150, 0.19, sin(a)*0.150)], 0.008, 0.8, 8)
		out.of("bronze").bolt(c + Vector3(cos(a)*0.150, 0.19, sin(a)*0.150), Vector3.UP, 0.015, 0.012)
	put(out, parent, "Sieve")

## The drive's gearbox under the stern, with a shaft out to each track.
static func drive(parent: Node3D) -> void:
	var out := PrimeArm.Parts.new()
	var c := Vector3(0.02, -0.50, STERN + 0.08)
	out.of("dark").box(c, Vector3(0.34, 0.26, 0.18), Basis.IDENTITY, 0.6, 0.016)
	for s: float in [-1.0, 1.0]:
		out.of("bright").pipe([c + Vector3(s*0.17, -0.02, 0), c + Vector3(s*0.36, -0.12, -0.03), Vector3(s*0.55, -0.80, STERN - 0.12)], 0.026, 0.7, 12)
		out.of("bronze").box(c + Vector3(s*0.175, -0.02, 0), Vector3(0.03, 0.10, 0.10), Basis.IDENTITY, 0.8, 0.008)
	for k in 7:
		out.of("alloy").box(c + Vector3((k - 3)*0.042, 0.0, 0.094), Vector3(0.012, 0.20, 0.016), Basis.IDENTITY, 0.5, 0.003)
	put(out, parent, "Gearbox")

## An ear on the starboard bow: a coil round a heavy pin, pressed to the hull by a spring.
static func vibration(parent: Node3D) -> void:
	var out := PrimeArm.Parts.new()
	var turn := PrimeHull.lie(0.50)
	var at := on(0.50, R + 0.01, -0.62)
	out.of("alloy").box(at + turn*Vector3(0, 0.012, 0), Vector3(0.22, 0.030, 0.24), turn, 0.8, 0.008)
	var way := Transform3D(turn*Basis(Vector3.RIGHT, PI*0.5), at)
	var brass := out.of("bronze")
	brass.frame = way
	brass.turned([Vector3(0.0, -0.17, 0), Vector3(0.050, -0.17, 1), Vector3(0.056, -0.164, 1), Vector3(0.056, -0.130, 0), Vector3(0.030, -0.124, 0), Vector3(0.030, -0.02, 0)], 0.8, 32)
	brass.frame = Transform3D.IDENTITY
	var coil: Array = []
	for i: int in 57:
		var a := TAU*i/8.0
		coil.append(at + turn*Vector3(cos(a)*0.062, 0.035 + 0.0014*i, sin(a)*0.062))
	out.of("bright").pipe(coil, 0.008, 0.9, 7)
	out.of("hose").pipe([at + turn*Vector3(0.09, 0.03, 0.10), at + turn*Vector3(0.12, 0.06, 0.18), on(0.62, 0.79, -0.34), on(0.62, 0.78, -0.10)], 0.010, 0.5, 8)
	put(out, parent, "Geophone")

static func bell(out: PrimeArm.Parts, z: float, r: float, x := 0.0) -> void:
	# About a line straight down: the kits' z becomes down.
	var down := Transform3D(Basis(Vector3.RIGHT, PI*0.5), Vector3(x, -0.68, z))
	var bright := out.of("bright")
	bright.frame = down
	var throat := r*0.34
	var profile: Array = [Vector3(r*0.62, -0.02, 0), Vector3(r*0.66, 0.02, 1), Vector3(r*0.66, 0.05, 1), Vector3(throat, 0.095, 0)]
	for k in 7:
		var t := (k + 1)/7.0
		profile.append(Vector3(throat + (r - throat)*pow(t, 0.62), 0.095 + 0.165*t, 1.0 if k == 6 else 0.0))
	profile.append(Vector3(r - 0.008, 0.262, 1))
	for k in 6:
		var t := 1.0 - (k + 1)/6.0
		profile.append(Vector3(maxf(throat + (r - throat)*pow(t, 0.62) - 0.008, 0.012), 0.095 + 0.160*t, 0.0))
	bright.turned(profile, 0.7, 40)
	bright.frame = Transform3D.IDENTITY
	var brass := out.of("bronze")
	brass.frame = down
	for g: float in [0.13, 0.175, 0.22]:
		var at: float = throat + (r - throat)*pow((g - 0.095)/0.165, 0.62)
		brass.turned([Vector3(at, g - 0.006, 0), Vector3(at + 0.009, g - 0.004, 1), Vector3(at + 0.009, g + 0.004, 1), Vector3(at, g + 0.006, 0)], 0.7, 40)
	brass.frame = Transform3D.IDENTITY

## Cold gas: two tanks on the after shoulders, their lines, and a nozzle under the belly.
static func thruster(parent: Node3D) -> void:
	var out := PrimeArm.Parts.new()
	for s: float in [-1.0, 1.0]:
		var a := PI*0.5 - s*deg_to_rad(30.0)
		var c := on(a, R + 0.155, 0.785)
		var ball := out.of("bright")
		var profile: Array = []
		for k in 17:
			var t := PI*k/16.0
			profile.append(Vector3(sin(t)*0.150, c.z - cos(t)*0.150, 0.0))
		ball.frame = Transform3D(Basis.IDENTITY, Vector3(c.x, c.y, 0))
		ball.turned(profile, 0.75, 40)
		ball.frame = Transform3D.IDENTITY
		var band := out.of("bronze")
		band.frame = Transform3D(Basis.IDENTITY, Vector3(c.x, c.y, 0))
		band.turned([Vector3(0.149, c.z - 0.020, 0), Vector3(0.157, c.z - 0.018, 1), Vector3(0.157, c.z + 0.018, 1), Vector3(0.149, c.z + 0.020, 0)], 0.6, 40)
		band.frame = Transform3D.IDENTITY
		var turn := PrimeHull.lie(a)
		out.of("alloy").box(on(a, R + 0.012, 0.785), Vector3(0.20, 0.035, 0.24), turn, 0.8, 0.008)
		for q: float in [-1.0, 1.0]:
			out.of("alloy").box(on(a, R + 0.05, 0.785) + turn*Vector3(q*0.075, 0, 0), Vector3(0.022, 0.10, 0.10), turn*Basis(Vector3.BACK, q*0.5), 0.7, 0.005)
		# Down round the barrel to the belly.
		var line: Array = [c + Vector3(0, 0, 0.14), c + Vector3(s*0.03, -0.02, 0.185)]
		for k in 8:
			line.append(on(a - s*(0.25 + k*0.30), R + 0.030, 0.885 if k < 6 else lerpf(0.885, 0.3, (k - 5)/2.0)))
		line.append(Vector3(s*0.06, -0.72, -0.05))
		out.of("bronze").pipe(line, 0.014, 0.7, 10)
	bell(out, -0.10, 0.145)
	put(out, parent, "ColdGas")

## The second, larger nozzle, cast from the wreck's own metal, behind the first.
static func launch_nozzle(parent: Node3D) -> void:
	var out := PrimeArm.Parts.new()
	bell(out, 0.30, 0.190)
	out.of("alloy").box(Vector3(0, -0.735, 0.30), Vector3(0.44, 0.05, 0.36), Basis.IDENTITY, 0.8, 0.010)
	for s: float in [-1.0, 1.0]:
		out.of("bronze").pipe([Vector3(s*0.10, -0.74, 0.30), Vector3(s*0.26, -0.74, 0.40), on(-PI*0.5 + s*0.62, R + 0.030, 0.62), on(-PI*0.5 + s*1.0, R + 0.030, 0.66)], 0.022, 0.8, 12)
	put(out, parent, "LaunchNozzle")
