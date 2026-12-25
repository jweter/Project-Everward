extends Node3D
## The first child (docs/FIRST_SUCCESSOR_MK1.md): the probe of the owner's sheets as it was meant
## to be, new and without a scar. The dock builds it inside its ring, nose toward its maker. Native
## says how much of it there is; this draws it, wakes it and lets it go.
## Axes of `body` are those of aft_hull.gd: nose at -Z, engine at +Z.
const Prime := preload("res://earned_eye/prime_hull.gd")
const AftHull := preload("res://earned_eye/aft_hull.gd")
const MainEngine := preload("res://earned_eye/main_engine.gd")
const NOSE := -4.615              # middle of the forward hull
const MIDDLE := -1.05             # of all of it, which hangs in the middle of the ring
const FAN_AT := 1.10
const FAN_IN := 0.86
const FAN_OUT := 2.75
const PETALS := 15
const UNFOLD_S := 14.0
const LOOK_S := 11.0              # its first picture
const GLANCE := 7.0
const AWAY_S := 240.0             # how long it can be seen leaving
# Its way out: straight along the ring, then up and over, then its own engine.
const CLEAR_S := 26.0
const TURN_S := 16.0
const LIGHT_S := CLEAR_S + TURN_S + 3.0
const DRIFT := 0.62               # m/s, once it is under way

var info: Dictionary = {}         # get_successor
var body: Node3D
var parts: Array = []             # for each of the six pieces, the nodes that appear one after another
var petals: Array[Node3D] = []    # 30, each with the turn it opens to in its metadata
var cradle: Node3D
var arc: OmniLight3D
var glance: SpotLight3D           # its lamp, on its maker while it looks
var lamps: Array[OmniLight3D] = []
var bulbs: StandardMaterial3D
var iris: ShaderMaterial
var fire: MainEngine
var clock := 0.0
var woke_s := -1.0                # since it woke, as it is shown; below zero before
var was_awake := -1               # -1: not looked at yet
var looking := 0.0                # seconds left of its first picture
var side := 1.0                   # the side it leaves on, away from its maker
var built_for := ""
var seen_from := Vector3(0, 0, 30)  # the eye on the rock, in the dock's axes

func _init() -> void:
	name = "Successor"

func leaving() -> bool:
	return bool(info.get("gone", false))

## How many nodes of it can be seen.
func shown() -> int:
	var n := 0
	for piece in parts:
		for node in piece:
			n += 1 if node.visible else 0
	return n

# ------------------------------------------------------------------------ the parts

## New metal: paler, hardly worn.
static func _fresh_plate() -> ShaderMaterial: return Prime.metal(Color(0.50, 0.49, 0.47), 0.50, 0.46, 0.22, Color(0.72, 0.70, 0.67))
static func _fresh_alloy() -> ShaderMaterial: return Prime.metal(Color(0.34, 0.34, 0.35), 0.90, 0.32, 0.25, Color(0.70, 0.68, 0.65), 0.5)
static func _gold() -> ShaderMaterial: return Prime.metal(Color(0.70, 0.47, 0.17), 0.96, 0.24, 0.2, Color(0.90, 0.72, 0.42))

func _add(piece: int, kits: Array, at := Vector3.ZERO) -> void:
	while parts.size() <= piece:
		parts.append([])
	for pair in kits:
		var node := MeshInstance3D.new()
		node.mesh = (pair[0] as Prime.Kit).done()
		node.material_override = pair[1]
		node.position = at
		body.add_child(node)
		parts[piece].append(node)

func _build() -> void:
	built_for = String(info["better"])
	body = Node3D.new()
	body.name = "Child"
	add_child(body)
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x51CC
	var aft := AftHull.new()
	aft.fresh = true
	var front := Prime.new()
	front.fresh = true
	var at_nose := Vector3(0, 0, NOSE)
	var plate := _fresh_plate()
	var alloy := _fresh_alloy()
	var brass := Prime.bronze()
	var tile := Prime.tile()
	var hose := Prime.hose()
	var recess := Prime.recess()
	var kit := func() -> Prime.Kit: return Prime.Kit.new()
	# The spine: the drums the rest is hung on, end to end.
	var a: Prime.Kit = kit.call()
	var b: Prime.Kit = kit.call()
	var c: Prime.Kit = kit.call()
	aft._drums(a)
	aft._collars(b, c)
	b.turned([Vector3(0.735, -3.60, 0), Vector3(0.700, -3.64, 1), Vector3(0.0, -3.64, 0)], 0.45)
	_add(0, [[a, recess], [b, alloy], [c, brass]])
	# Tanks and stores.
	a = kit.call(); b = kit.call(); c = kit.call()
	var d: Prime.Kit = kit.call()
	var e: Prime.Kit = kit.call()
	aft._truss(b, d, c, e)
	aft._storage(a, b, c, rng)
	_add(1, [[b, alloy], [d, _gold()], [e, hose], [c, brass], [a, plate]])
	if built_for == "hold":
		_add(1, _bays())
	# The instrument bay, and what runs along the hull.
	a = kit.call(); b = kit.call(); c = kit.call(); d = kit.call(); e = kit.call()
	aft._bay(d, a, b, c, rng)
	aft._runs(c, e, b, rng)
	_add(2, [[d, tile], [b, alloy], [e, hose], [c, brass], [a, plate]])
	# The nose.
	a = kit.call(); b = kit.call(); c = kit.call(); d = kit.call(); e = kit.call()
	var f: Prime.Kit = kit.call()
	front._drum(f)
	front._collars(b, c)
	front._plates(a, d, c, rng)
	front._runs(c, e, b, rng)
	front._boxes(b, a, c, rng)
	b.turned([Vector3(0.40, Prime.FRONT + 0.012, 0), Vector3(0.700, Prime.FRONT + 0.012, 0), Vector3(0.735, Prime.FRONT + 0.030, 1)], 0.45)
	_add(3, [[f, recess], [d, tile], [a, plate], [b, alloy], [e, hose], [c, brass]], at_nose)
	_add(3, _eye(), at_nose)
	# The engine.
	a = kit.call(); b = kit.call(); c = kit.call(); d = kit.call(); e = kit.call()
	aft._drive(a, b, c, e, rng)
	_add(4, [[a, plate], [b, alloy], [e, hose], [c, brass]])
	a = kit.call(); b = kit.call(); c = kit.call()
	aft._nozzle(b, a, c)
	_add(4, [[a, recess], [b, alloy], [c, brass]])
	if built_for == "engine":
		_add(4, _more_engine())
	fire = MainEngine.new()
	body.add_child(fire)
	aft.free()
	front.free()
	_fans()
	_lights()

## Its eye, and beside it, for the one that was to see better, a second in gold for warmth.
func _eye() -> Array:
	var dark := Prime.Kit.new()
	var brass := Prime.Kit.new()
	var glass := Prime.Kit.new()
	var gold := Prime.Kit.new()
	dark.turned([Vector3(0.690, -0.965, 0), Vector3(0.690, -1.060, 0), Vector3(0.640, -1.150, 1), Vector3(0.600, -1.236, 1), Vector3(0.556, -1.244, 1), Vector3(0.520, -1.180, 0), Vector3(0.470, -1.120, 0), Vector3(0.470, -1.060, 0)], 0.6)
	for k in range(4):
		dark.turned([Vector3(0.470 - 0.02*k, -1.135 + 0.03*k, 0), Vector3(0.440 - 0.03*k, -1.128 + 0.03*k, 1), Vector3(0.440 - 0.03*k, -1.118 + 0.03*k, 0)], 0.25)
	for i in range(24):
		brass.bolt(Prime.on(TAU*i/24.0, 0.578, -1.240), Vector3.FORWARD, 0.010, 0.007)
	for i in range(3):
		var a := TAU*i/3.0 + 0.5
		dark.box(Prime.on(a, 0.690, -1.080), Vector3(0.135, 0.090, 0.130), Prime.lie(a), 0.7, 0.012)
	glass.turned(_dome(0.470, -1.120, 0.075), 0.5, 72)
	if built_for == "eye":
		var at := Prime.on(PI*0.5, 0.96, 0.0)
		gold.frame = Transform3D(Basis.IDENTITY, at)
		gold.turned([Vector3(0.0, -0.40, 0), Vector3(0.24, -0.42, 0), Vector3(0.29, -0.52, 0), Vector3(0.315, -1.16, 1), Vector3(0.335, -1.20, 1), Vector3(0.335, -1.23, 1), Vector3(0.290, -1.23, 1), Vector3(0.265, -1.10, 0)], 0.6, 56)
		for z in [-0.60, -0.82, -1.04]:
			brass.frame = gold.frame
			brass.turned([Vector3(0.30, z - 0.02, 0), Vector3(0.335, z - 0.016, 1), Vector3(0.335, z + 0.016, 1), Vector3(0.30, z + 0.02, 0)], 0.6, 56)
			brass.frame = Transform3D.IDENTITY
		glass.frame = gold.frame
		glass.turned(_dome(0.268, -1.14, 0.045), 0.5, 48)
		glass.frame = Transform3D.IDENTITY
		for z in [-0.55, -1.0]:
			for x in [-1.0, 1.0]:
				dark.pipe([Vector3(x*0.30, 0.68, z), Vector3(x*0.27, 0.78, z), Vector3(x*0.18, 0.86, z)], 0.030, 0.6, 8)
	iris = ShaderMaterial.new()
	iris.shader = Shader.new()
	iris.shader.code = """
shader_type spatial;
uniform float awake = 0.0;
void fragment() {
	float face = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = mix(vec3(0.012, 0.016, 0.030), vec3(0.030, 0.020, 0.050), pow(1.0 - face, 2.0));
	METALLIC = 0.2;
	ROUGHNESS = 0.06;
	SPECULAR = 0.8;
	EMISSION = vec3(0.62, 0.86, 1.0)*awake*(0.18 + 1.5*pow(face, 14.0));
}
"""
	var out: Array = [[dark, _fresh_alloy()], [brass, Prime.bronze()], [glass, iris]]
	if built_for == "eye":
		out.append([gold, _gold()])
	return out

static func _dome(r: float, z: float, rise: float) -> Array:
	var line: Array = []
	for i in range(11):
		var t := i/10.0
		line.append(Vector3(r*(1.0 - t), z - rise*(1.0 - pow(1.0 - t, 2.0)), 0))
	return line

## Two long bays on the flanks, with doors that open outward.
func _bays() -> Array:
	var skin := Prime.Kit.new()
	var frame := Prime.Kit.new()
	var brass := Prime.Kit.new()
	for x in [-1.0, 1.0]:
		skin.box(Vector3(x*1.06, -0.02, -2.05), Vector3(0.62, 0.94, 2.70), Basis.IDENTITY, 0.6, 0.10)
		for z in [-3.30, -2.68, -2.05, -1.42, -0.80]:
			frame.box(Vector3(x*1.06, -0.02, z), Vector3(0.66, 0.98, 0.075), Basis.IDENTITY, 0.5, 0.02)
			for y in [-0.38, 0.34]:
				brass.bolt(Vector3(x*1.392, y, z), Vector3(x, 0, 0), 0.016, 0.012)
		for k in range(2):
			frame.box(Vector3(x*1.378, -0.02, -2.37 + 0.63*k), Vector3(0.03, 0.70, 0.50), Basis.IDENTITY, 0.35, 0.012)
			brass.pipe([Vector3(x*1.39, -0.20, -2.37 + 0.63*k), Vector3(x*1.44, -0.16, -2.37 + 0.63*k), Vector3(x*1.44, 0.12, -2.37 + 0.63*k), Vector3(x*1.39, 0.16, -2.37 + 0.63*k)], 0.014, 0.6, 8)
	return [[frame, _fresh_alloy()], [skin, _fresh_plate()], [brass, Prime.bronze()]]

## Three more chambers round the great bell.
func _more_engine() -> Array:
	var bell := Prime.Kit.new()
	var well := Prime.Kit.new()
	var brass := Prime.Kit.new()
	for i in range(3):
		var a := TAU*i/3.0 + PI/6.0
		var at := Prime.on(a, 0.70, 0.0)
		for kit in [bell, well, brass]:
			kit.frame = Transform3D(Basis.IDENTITY, at)
		bell.turned([Vector3(0.0, 2.62, 0), Vector3(0.15, 2.64, 1), Vector3(0.17, 2.72, 0), Vector3(0.17, 2.98, 0), Vector3(0.09, 3.06, 0), Vector3(0.13, 3.20, 0), Vector3(0.20, 3.38, 0), Vector3(0.245, 3.56, 1), Vector3(0.232, 3.565, 1)], 0.6, 40)
		well.turned([Vector3(0.232, 3.560, 0), Vector3(0.185, 3.38, 0), Vector3(0.115, 3.20, 0), Vector3(0.0, 3.12, 0)], 0.35, 40, 0.0, TAU, 0.4)
		brass.turned([Vector3(0.17, 2.80, 0), Vector3(0.195, 2.81, 1), Vector3(0.195, 2.87, 1), Vector3(0.17, 2.88, 0)], 0.6, 40)
		for kit in [bell, well, brass]:
			kit.frame = Transform3D.IDENTITY
		brass.pipe([Prime.on(a, 0.70, 2.66), Prime.on(a, 0.66, 2.50), Prime.on(a, 0.56, 2.42)], 0.034, 0.6, 10)
	return [[well, Prime.recess()], [bell, _fresh_alloy()], [brass, _gold()]]

## Thirty petals, folded upright until it wakes.
func _fans() -> void:
	const ARC := PI/PETALS
	var half := ARC*0.5
	var cells := ShaderMaterial.new()
	cells.shader = Shader.new()
	cells.shader.code = Prime.PETAL.replace("vec3(0.022,0.013,0.013)", "vec3(0.105,0.058,0.046)").replace("vec3(0.050,0.027,0.022)", "vec3(0.190,0.100,0.074)")
	cells.set_shader_parameter("grain_map", preload("res://earned_eye/rock_material.gd").map("grain"))
	var sheet := Prime.Kit.new()
	var ribs := Prime.Kit.new()
	var at := func(r: float, a: float) -> Vector3: return Vector3(0, cos(a)*r, sin(a)*r)
	for k in range(5):
		var r0 := lerpf(FAN_IN, FAN_OUT, k/5.0) + 0.010
		var r1 := lerpf(FAN_IN, FAN_OUT, (k + 1)/5.0) - 0.010
		for s in range(3):
			var a0 := lerpf(-half + 0.006, half - 0.006, s/3.0)
			var a1 := lerpf(-half + 0.006, half - 0.006, (s + 1)/3.0)
			sheet.quad(at.call(r0, a0), at.call(r0, a1), at.call(r1, a1), at.call(r1, a0), Vector3.RIGHT, Color.BLACK, 1)
	for s in [-1.0, 1.0]:
		var lean := Basis(Vector3.RIGHT, s*(half - 0.003))
		ribs.box(lean*Vector3(0, (FAN_IN + FAN_OUT)*0.5, 0), Vector3(0.032, FAN_OUT - FAN_IN, 0.018), lean, 0.6, 0.004)
	for k in range(6):
		var r := lerpf(FAN_IN, FAN_OUT, k/5.0)
		ribs.box(Vector3(0, r*cos(half*0.6), 0), Vector3(0.028, 0.020, 2.0*r*sin(half)), Basis.IDENTITY, 0.8 if k == 5 else 0.45, 0.004)
	ribs.box(Vector3(0, FAN_IN*0.55, 0), Vector3(0.024, FAN_IN*0.90, 0.050), Basis.IDENTITY, 0.6, 0.005)
	var sheet_mesh := sheet.done()
	var rib_mesh := ribs.done()
	var brass := Prime.metal(Color(0.42, 0.285, 0.17), 0.9, 0.34, 0.3, Color(0.78, 0.58, 0.37))
	while parts.size() <= 5:
		parts.append([])
	for flip in [0.0, PI]:
		for i in range(PETALS):
			var petal := Node3D.new()
			petal.position = Vector3(0.009 if i % 2 == 0 else -0.009, 0, FAN_AT)
			petal.set_meta("open", (i - (PETALS - 1)*0.5)*ARC)
			petal.set_meta("base", flip)
			body.add_child(petal)
			petals.append(petal)
			parts[5].append(petal)
			for pair in [[sheet_mesh, cells], [rib_mesh, brass]]:
				var node := MeshInstance3D.new()
				node.mesh = pair[0]
				node.material_override = pair[1]
				petal.add_child(node)

func _open_fans(amount: float) -> void:
	for i in range(petals.size()):
		var k := absf(float(petals[i].get_meta("open")))/(PI*0.5)
		# The outermost start first and draw the rest out after them.
		var ease := smoothstep(0.0, 1.0, clampf(amount*1.35 - 0.35*(1.0 - k), 0.0, 1.0))
		petals[i].rotation.x = float(petals[i].get_meta("base")) + float(petals[i].get_meta("open"))*maxf(ease, 0.04)

func _lights() -> void:
	bulbs = StandardMaterial3D.new()
	bulbs.albedo_color = Color(0.3, 0.3, 0.3)
	bulbs.emission_enabled = true
	bulbs.emission = Color(1.0, 0.86, 0.62)
	bulbs.emission_energy_multiplier = 0.0
	for spot in [Vector3(0, 0.79, -3.30), Vector3(0, -0.79, -3.30), Vector3(0.79, 0, 1.76), Vector3(-0.79, 0, 1.76)]:
		var ball := SphereMesh.new()
		ball.radius = 0.028
		ball.height = 0.056
		var node := MeshInstance3D.new()
		node.mesh = ball
		node.material_override = bulbs
		node.position = spot
		body.add_child(node)
		var lamp := OmniLight3D.new()
		lamp.position = spot*Vector3(1.32, 1.32, 1.0)
		lamp.light_color = Color(1.0, 0.86, 0.62)
		lamp.omni_range = 4.5
		body.add_child(lamp)
		lamps.append(lamp)
	arc = OmniLight3D.new()
	arc.light_color = Color(0.72, 0.84, 1.0)
	arc.omni_range = 7.0
	body.add_child(arc)
	var spark := MeshInstance3D.new()
	var dot := SphereMesh.new()
	dot.radius = 0.030
	dot.height = 0.060
	spark.mesh = dot
	var white := StandardMaterial3D.new()
	white.emission_enabled = true
	white.emission = Color(0.85, 0.93, 1.0)
	white.emission_energy_multiplier = 34.0
	spark.material_override = white
	spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arc.add_child(spark)

func _glance() -> void:
	glance = SpotLight3D.new()
	glance.light_color = Color(1.0, 0.95, 0.86)
	glance.spot_range = 90.0
	glance.spot_angle = 17.0
	glance.spot_attenuation = 0.35
	glance.spot_angle_attenuation = 0.8
	glance.shadow_enabled = true
	glance.hide()
	add_child(glance)

## Four arms from the ring that hold it, until it leaves.
func _hold(ring_m: float) -> void:
	cradle = Node3D.new()
	add_child(cradle)
	var iron := Prime.metal(Color(0.330, 0.262, 0.215), 0.80, 0.46, 0.8, Color(0.66, 0.58, 0.50), 0.5)
	for x in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(x*(ring_m - 2.98), 0, 0)
		arm.set_meta("side", x)
		cradle.add_child(arm)
		var kit := Prime.Kit.new()
		var reach := ring_m - 2.98 - 0.83
		for z in [-1.0, 1.0]:
			kit.pipe([Vector3(0, 0.12, z*0.24), Vector3(-x*reach*0.5, 0.20, z*0.55), Vector3(-x*reach, 0.0, z*0.72)], 0.050, 0.5, 8)
			kit.pipe([Vector3(0, -0.30, z*0.20), Vector3(-x*reach*0.55, 0.10, z*0.50)], 0.030, 0.6, 8)
			kit.box(Vector3(-x*(reach + 0.02), 0.0, z*0.72), Vector3(0.07, 0.42, 0.24), Basis.IDENTITY, 0.35, 0.02)
		var node := MeshInstance3D.new()
		node.mesh = kit.done()
		node.material_override = iron
		arm.add_child(node)

## All of it at once, awake: the body the player has moved into (docs/CHANGE_OF_BODY_MK1.md).
func wear(better: String) -> void:
	info = {"better":better}
	_build()
	for piece in parts:
		for node in piece:
			node.show()
	arc.hide()
	iris.set_shader_parameter("awake", 1.0)
	bulbs.emission_energy_multiplier = 14.0
	for lamp in lamps:
		lamp.light_energy = 0.55
	_open_fans(1.0)
	_glance()

# ------------------------------------------------------------------------- showing

## Where it is and how it is turned, in the dock's axes, seconds after it was let go.
func way(t: float, up: float) -> Transform3D:
	var from := Vector3(0, up, 0)
	var ahead := Vector3(0, 0, 1)
	var slid := DRIFT*(t - 6.0*(1.0 - exp(-t/6.0)))            # a soft start
	var over := Vector3(side*0.62, 0.74, 0.26).normalized()
	var turned := smoothstep(CLEAR_S, CLEAR_S + TURN_S, t)
	var nose := ahead.slerp(over, turned)
	var at := from + ahead*minf(slid, DRIFT*(CLEAR_S - 6.0*(1.0 - exp(-CLEAR_S/6.0))))
	if t > CLEAR_S:
		var after := t - CLEAR_S
		at += ahead*DRIFT*8.0*(1.0 - exp(-after/8.0)) + over*0.5*0.035*minf(after, TURN_S)*minf(after, TURN_S)
		at += over*0.035*TURN_S*maxf(after - TURN_S, 0.0)
	if t > LIGHT_S:
		at += over*0.5*3.2*(t - LIGHT_S)*(t - LIGHT_S)
	# It rolls so that whoever watches from the rock sees its fans, not their edge.
	var flat := (seen_from - from).normalized().cross(over).normalized()
	flat = flat if flat.y > 0.0 else -flat
	var roll := Vector3.UP.slerp(flat, turned)
	return Transform3D(Basis.looking_at(nose, roll), at)

## child: get_successor; dock: the dock's node; ship: the player's stern, for the side it leaves on.
func follow(child: Dictionary, dock: Node3D, up: float, ring_m: float, ship: Vector3, delta: float) -> void:
	info = child
	clock += delta
	visible = bool(child.get("begun", false)) and dock != null
	if not visible:
		was_awake = -1
		woke_s = -1.0
		looking = 0.0
		return
	if body != null and built_for != String(child["better"]):
		body.queue_free()
		cradle.queue_free()
		glance.queue_free()
		body = null
		parts.clear()
		petals.clear()
		lamps.clear()
	if body == null:
		_build()
		_hold(ring_m)
		_glance()
	var gone_s := float(child["gone_s"])
	if leaving() and gone_s > AWAY_S:
		visible = false
		looking = 0.0
		return
	global_transform = dock.global_transform
	cradle.position = Vector3(0, up, 0)
	var awake := bool(child["awake"])
	if awake and was_awake == 0:             # just now, before our eyes
		woke_s = 0.0
		looking = LOOK_S
	elif awake and woke_s < 0.0:
		woke_s = 1000.0
	was_awake = 1 if awake else 0
	if not awake:
		woke_s = -1.0
	else:
		woke_s += delta
		looking = maxf(0.0, looking - delta)
	if not leaving():
		side = -1.0 if (dock.global_transform.affine_inverse()*ship).x > 0.0 else 1.0
	var place := way(gone_s, up) if leaving() else Transform3D(Basis.looking_at(Vector3(0, 0, 1), Vector3.UP), Vector3(0, up, 0))
	body.transform = place*Transform3D(Basis.IDENTITY, Vector3(0, 0, -MIDDLE))
	_grow()
	_open_fans(clampf((woke_s - LOOK_S*0.55)/UNFOLD_S, 0.0, 1.0) if awake else 0.0)
	var on := smoothstep(0.0, 1.6, woke_s)*(1.0 if woke_s > 1.6 else 0.6 + 0.4*sin(woke_s*31.0)) if awake else 0.0
	iris.set_shader_parameter("awake", on)
	bulbs.emission_energy_multiplier = 14.0*on
	for lamp in lamps:
		lamp.visible = on > 0.01
		lamp.light_energy = 0.55*on
	for arm in cradle.get_children():      # the arms let go and fold back
		var open := smoothstep(0.0, 5.0, gone_s) if leaving() else 0.0
		arm.rotation.y = float(arm.get_meta("side"))*open*1.25
		arm.visible = int(child["pieces"]) > 0 or float(child["piece_share"]) > 0.0
	fire.follow(bool(child["whole"]), leaving() and gone_s > LIGHT_S, delta)
	# It finds its maker in the shade of the rock, and lights it up to see it better.
	var since := LOOK_S - looking
	glance.visible = looking > 0.0 and since > 4.4
	if glance.visible:
		var from := body.global_transform*Vector3(0.42, 0.42, NOSE - 1.20)
		glance.look_at_from_position(from, ship, global_basis.y)
		glance.light_energy = GLANCE*smoothstep(4.4, 6.4, since)*(1.0 if since > 5.2 else 0.75 + 0.25*sin(since*47.0))

func _grow() -> void:
	var on := int(info["pieces"])
	var share := float(info["piece_share"])
	for k in range(parts.size()):
		var many: int = parts[k].size()
		for i in range(many):
			parts[k][i].visible = k < on or k == on and share > (i + 0.35)/float(many + 1)
	arc.visible = on < parts.size() and share > 0.0 and sin(clock*3.0) > -0.6
	if arc.visible:
		var z: float = [-0.4, -2.2, 0.4, -4.6, 2.6, FAN_AT][on]
		var a := share*TAU*2.0
		arc.position = Prime.on(a, 0.86, z + 0.9*sin(share*17.0))
		arc.light_energy = 3.0 + 4.0*absf(sin(clock*61.0)*sin(clock*23.0))

# ---------------------------------------------------------------------- through its eye

func viewing() -> bool:
	return visible and looking > 0.0

## From the middle of its nose, turned to its maker as soon as it can see.
func eye(ship: Vector3) -> Transform3D:
	var at := body.global_transform*Vector3(0, 0, NOSE - 1.35)
	var still := body.global_basis.orthonormalized().get_rotation_quaternion()
	var to := Basis.looking_at(ship - at, global_basis.y).get_rotation_quaternion()
	return Transform3D(Basis(still.slerp(to, smoothstep(1.5, 5.0, LOOK_S - looking))), at)

## How far its eye has opened: 0 black, 1 clear.
func opened() -> float:
	return smoothstep(0.4, 3.4, LOOK_S - looking)
