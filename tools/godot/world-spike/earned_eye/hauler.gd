extends Node3D
## The hauler (docs/HAULER_MK1.md): the stern's own cargo lander, folded against the aft bay.
## Native flies the trips and says how far along they are; this draws it leaving and coming
## back beside the stern. Stands in the stern's axes: torn end at -Z, the moon below.
const Prime := preload("res://earned_eye/prime_hull.gd")
const HopJet := preload("res://earned_eye/hop_jet.gd")
const HullDetail := preload("res://earned_eye/hull_detail.gd")
const SpaceRock := preload("res://earned_eye/space_rock.gd")
const STOW := Vector3(-1.02, -1.02, -1.75)
const DRIFT_S := 9.0          # springs only, until it is clear of the hull
const NEAR_S := 62.0          # as long as it is worth drawing
const PUSH := 0.30            # m/s2 as seen from here
## Back along the orbit and down: what a braking burn looks like from the stern.
const BACK := Vector3(0.8, 0.0, -0.6)

var body: Node3D
var jet: MeshInstance3D
var glare: OmniLight3D
var beacon: StandardMaterial3D
var plates: MeshInstance3D
var info: Dictionary = {}
var site := Transform3D()      # where it digs on the rock, feet down, in the stern's axes
var ore: MultiMeshInstance3D
var shown: Dictionary = {}    # {"leaving"} or {"coming"} while it can be seen under way
var clock := 0.0

func _ready() -> void:
	name = "Hauler"
	body = Node3D.new()
	add_child(body)
	var frame := Prime.Kit.new()
	var hull := Prime.Kit.new()
	var tiles := Prime.Kit.new()
	var brass := Prime.Kit.new()
	var black := Prime.Kit.new()
	_deck(frame, hull, brass)
	_tanks(tiles, brass, black)
	_legs(frame, brass)
	_nozzle(frame, brass, black)
	_claw(frame, black)
	for pair in [["Frame", frame, Prime.alloy()], ["Hull", hull, Prime.blasted()], ["Tanks", tiles, Prime.metal(Color(0.62, 0.47, 0.26), 0.95, 0.34, 0.4)], ["Bronze", brass, Prime.bronze()], ["Hoses", black, Prime.hose()]]:
		_mesh("Hauler"+pair[0], (pair[1] as Prime.Kit).done(), pair[2])
	var stack := Prime.Kit.new()
	for i in range(5):
		stack.box(Vector3(0.012*(i % 2), 0.265 + 0.022*i, 0.010*(i % 3)), Vector3(0.50 - 0.03*(i % 2), 0.014, 0.44), Basis(Vector3.UP, 0.05*(i - 2)), 0.3 + 0.12*i, 0.003)
	plates = _mesh("HaulerPlates", stack.done(), Prime.blasted())
	plates.hide()
	_ore()
	var kit := HopJet.new()
	var cone := CylinderMesh.new()
	cone.bottom_radius = 0.52
	cone.top_radius = 0.075
	cone.height = 3.0
	cone.radial_segments = 24
	cone.cap_top = false
	cone.cap_bottom = false
	jet = _mesh("HaulerJet", cone, kit._shaded(HopJet.JET))
	(jet.material_override as ShaderMaterial).set_shader_parameter("fade", 2.0)
	jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jet.position = Vector3(0, -1.95, 0)
	jet.hide()
	kit.free()
	glare = OmniLight3D.new()
	glare.position = Vector3(0, -0.75, 0)
	glare.light_color = Color(0.80, 0.90, 1.0)
	glare.omni_range = 5.0
	glare.shadow_enabled = false
	glare.hide()
	body.add_child(glare)
	var bulb := SphereMesh.new()
	bulb.radius = 0.020
	bulb.height = 0.040
	beacon = StandardMaterial3D.new()
	beacon.albedo_color = Color(0.5, 0.25, 0.1)
	beacon.emission_enabled = true
	beacon.emission = Color(1.0, 0.55, 0.20)
	_mesh("HaulerBeacon", bulb, beacon).position = Vector3(0.26, 0.44, 0.24)

## What it brings from the rock: dirty ice and dark lumps, heaped in the tray.
func _ore() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x0E
	var field := MultiMesh.new()
	field.transform_format = MultiMesh.TRANSFORM_3D
	field.use_colors = true
	field.mesh = SpaceRock.stone(SpaceRock.blows(rng))
	field.instance_count = 46
	for i in range(46):
		var size := rng.randf_range(0.035, 0.085)
		var at := Vector3(rng.randf_range(-0.24, 0.24), 0.0, rng.randf_range(-0.21, 0.21))
		at.y = 0.25 + 0.14*(1.0 - 3.2*maxf(absf(at.x), absf(at.z)))*rng.randf_range(0.3, 1.0) + size*0.4
		field.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf())*TAU).scaled(Vector3.ONE*size), at))
		field.set_instance_color(i, Color(0.42, 0.49, 0.54) if rng.randf() < 0.45 else Color(0.11, 0.085, 0.07).lerp(Color(0.20, 0.12, 0.07), rng.randf()))
	ore = MultiMeshInstance3D.new()
	ore.name = "HaulerOre"
	ore.multimesh = field
	var dirt := StandardMaterial3D.new()
	dirt.vertex_color_use_as_albedo = true
	dirt.roughness = 0.8
	ore.material_override = dirt
	ore.hide()
	body.add_child(ore)

func _mesh(title: String, mesh: Mesh, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = title
	node.mesh = mesh
	node.material_override = material
	body.add_child(node)
	return node

## An open tray between two frames, with ribs to lash cargo to.
func _deck(frame: Prime.Kit, hull: Prime.Kit, brass: Prime.Kit) -> void:
	hull.box(Vector3(0, 0.20, 0), Vector3(0.64, 0.050, 0.58), Basis.IDENTITY, 0.55, 0.010)
	for x in [-0.33, 0.33]:
		frame.box(Vector3(x, 0.215, 0), Vector3(0.045, 0.100, 0.68), Basis.IDENTITY, 0.65, 0.008)
		for z in [-0.31, 0.31]:
			frame.box(Vector3(x, 0.33, z), Vector3(0.036, 0.20, 0.036), Basis.IDENTITY, 0.75, 0.006)
			brass.bolt(Vector3(x, 0.43, z), Vector3.UP, 0.016, 0.012)
		frame.pipe([Vector3(x, 0.42, -0.31), Vector3(x, 0.42, 0.0), Vector3(x, 0.42, 0.31)], 0.012, 0.8, 8)
	for z in [-0.32, 0.32]:
		frame.box(Vector3(0, 0.215, z), Vector3(0.62, 0.080, 0.040), Basis.IDENTITY, 0.6, 0.008)
	for i in range(4):
		hull.box(Vector3(-0.21 + 0.14*i, 0.231, 0), Vector3(0.020, 0.014, 0.52), Basis.IDENTITY, 0.8, 0.003)
	# Its computer and radio, on the end that faces the hull.
	hull.box(Vector3(0, 0.33, 0.40), Vector3(0.30, 0.17, 0.13), Basis.IDENTITY, 0.35, 0.012)
	for k in range(5):
		frame.box(Vector3(0, 0.27 + 0.028*k, 0.470), Vector3(0.24, 0.008, 0.012), Basis.IDENTITY, 0.85, 0.002)

func _tanks(tiles: Prime.Kit, brass: Prime.Kit, black: Prime.Kit) -> void:
	for x in [-0.185, 0.185]:
		for z in [-0.165, 0.165]:
			var at := Vector3(x, 0.02, z)
			tiles.frame = Transform3D(Basis.IDENTITY, at)
			for k in range(16):
				var a := PI*k/16.0
				var b := PI*(k + 1)/16.0
				tiles.turned([Vector3(sin(a)*0.155, -cos(a)*0.155, 0), Vector3(sin(b)*0.155, -cos(b)*0.155, 0)], 0.5, 32)
			tiles.frame = Transform3D.IDENTITY
			brass.frame = Transform3D(Basis.IDENTITY, at)
			brass.turned([Vector3(0.153, -0.012, 1), Vector3(0.160, -0.009, 1), Vector3(0.160, 0.009, 1), Vector3(0.153, 0.012, 1)], 0.6, 32)
			brass.frame = Transform3D.IDENTITY
			black.pipe([at + Vector3(0, -0.15, 0), Vector3(x*0.7, -0.20, z*0.7), Vector3(x*0.25, -0.24, z*0.25)], 0.012, 0.5, 8)

func _legs(frame: Prime.Kit, brass: Prime.Kit) -> void:
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			var hip := Vector3(x*0.33, 0.17, z*0.32)
			var foot := Vector3(x*0.60, -0.62, z*0.56)
			var knee := hip.lerp(foot, 0.55)
			frame.pipe([hip, knee, foot], 0.022, 0.6, 10)
			brass.pipe([knee, knee.lerp(foot, 0.5), foot], 0.014, 0.8, 8)
			frame.pipe([Vector3(x*0.30, -0.06, z*0.10), knee.lerp(foot, 0.35)*0.5 + Vector3(x*0.15, -0.05, z*0.07), knee.lerp(foot, 0.35)], 0.012, 0.7, 8)
			brass.box(foot + Vector3(0, -0.015, 0), Vector3(0.15, 0.022, 0.15), Basis.IDENTITY, 0.4, 0.006)

func _nozzle(frame: Prime.Kit, brass: Prime.Kit, black: Prime.Kit) -> void:
	frame.box(Vector3(0, -0.20, 0), Vector3(0.20, 0.080, 0.20), Basis.IDENTITY, 0.5, 0.012)
	# Turned about its own length, which points down.
	var down := Transform3D(Basis(Vector3.RIGHT, PI*0.5), Vector3(0, -0.23, 0))
	for kit in [frame, black]:
		kit.frame = down
	frame.turned([Vector3(0.045, 0.0, 0), Vector3(0.038, 0.06, 1), Vector3(0.085, 0.16, 2), Vector3(0.118, 0.25, 0), Vector3(0.110, 0.25, 1)], 0.75, 40)
	black.turned([Vector3(0.110, 0.25, 0), Vector3(0.076, 0.16, 1), Vector3(0.030, 0.06, 0)], 0.3, 40)
	for kit in [frame, black]:
		kit.frame = Transform3D.IDENTITY
	for x in [-0.37, 0.37]:
		brass.box(Vector3(x, 0.10, 0), Vector3(0.05, 0.07, 0.09), Basis.IDENTITY, 0.6, 0.008)

## The cutter, folded along one side.
func _claw(frame: Prime.Kit, black: Prime.Kit) -> void:
	frame.pipe([Vector3(-0.40, 0.24, -0.26), Vector3(-0.42, 0.27, 0.0), Vector3(-0.40, 0.24, 0.24)], 0.026, 0.55, 10)
	frame.pipe([Vector3(-0.42, 0.16, 0.24), Vector3(-0.44, 0.15, 0.0), Vector3(-0.42, 0.13, -0.18)], 0.020, 0.7, 10)
	frame.box(Vector3(-0.41, 0.20, 0.25), Vector3(0.07, 0.13, 0.07), Basis.IDENTITY, 0.6, 0.010)
	for s in [-1.0, 1.0]:
		frame.box(Vector3(-0.42 + 0.022*s, 0.12, -0.25), Vector3(0.014, 0.05, 0.13), Basis(Vector3.UP, 0.16*s), 0.85, 0.004)
	black.pipe([Vector3(-0.40, 0.20, 0.20), Vector3(-0.47, 0.18, 0.05), Vector3(-0.44, 0.17, -0.12)], 0.008, 0.5, 6)

## Where it is, this many seconds after letting go of the bay (or before touching it).
static func away(s: float) -> Vector3:
	var burn := maxf(0.0, s - DRIFT_S)
	return STOW + Vector3(-0.10, -0.30, 0.0)*(minf(s, DRIFT_S)*minf(s, DRIFT_S)/DRIFT_S*0.5 + burn) + course()*0.5*PUSH*burn*burn

static func course() -> Vector3:
	return (BACK*0.78 + Vector3.DOWN*0.62).normalized()

func under_way() -> float:
	var state := String(info.get("state", "docked"))
	return float(info["leg_s"]) if state == "down" else float(info["leg_left_s"]) if state == "up" else -1.0

## seconds: what the picture's clock moved.
func follow(now: Dictionary, seconds: float) -> void:
	info = now
	clock += seconds
	var state := String(info.get("state", "docked"))
	var s := under_way()
	shown = {}
	visible = state == "docked" or s >= 0.0 and s < NEAR_S
	plates.visible = String(info.get("cargo", "")) == "plates" and float(info.get("hold_kg", 0.0)) > 0.0
	beacon.emission_energy_multiplier = 9.0 if s >= 0.0 and fposmod(clock, 1.1) < 0.12 else 0.2
	var full := float(info.get("hold_kg", 0.0))/60.0
	ore.visible = String(info.get("cargo", "")) == "rock" and full > 0.02
	if ore.visible:
		ore.multimesh.visible_instance_count = int(ceilf(46.0*minf(full, 1.0)))
	if state == "docked":
		body.transform = Transform3D(Basis(Vector3.BACK, -PI*0.25), STOW)
		jet.hide()
		glare.hide()
		return
	if String(info.get("cargo", "")) == "rock":
		_to_rock(state, s)
		return
	if not visible:
		return
	shown = {"leaving":state == "down", "coming":state == "up"}
	# It turns its nozzle ahead before it burns, and folds back in at the end.
	var t := smoothstep(2.0, DRIFT_S, s)
	var stowed := Basis(Vector3.BACK, -PI*0.25).get_rotation_quaternion()
	var side := course().cross(Vector3.BACK).normalized()
	var burning := Basis(side, course(), side.cross(course())).get_rotation_quaternion()
	body.transform = Transform3D(Basis(stowed.slerp(burning, t)), away(s))
	var strength := smoothstep(DRIFT_S, DRIFT_S + 1.2, s)
	jet.visible = strength > 0.0
	glare.visible = strength > 0.0
	glare.light_energy = 1.6*strength
	(jet.material_override as ShaderMaterial).set_shader_parameter("strength", 1.5*strength*(0.93 + 0.07*sin(clock*47.0)))

## The short hop to the rock beside the ship and back: out from under the hull, then over.
func _to_rock(state: String, s: float) -> void:
	visible = true
	var way := float(info["way_s"])
	var there := state in ["loading", "below"]
	var t := 1.0 if there else clampf(s/way, 0.0, 1.0)
	var eased := t*t*(3.0 - 2.0*t)
	var aside := STOW + Vector3(-3.5, -4.5, 0.0)
	var high := site.origin + site.basis.y*7.0
	body.transform = Transform3D(Basis(Basis(Vector3.BACK, -PI*0.25).get_rotation_quaternion().slerp(site.basis.get_rotation_quaternion(), smoothstep(0.05, 0.75, t))),
		STOW.bezier_interpolate(aside, high, site.origin, eased))
	if there:   # it rocks a little as the cutter bites
		body.rotate_object_local(Vector3.RIGHT, 0.012*sin(clock*3.1)*sin(clock*0.7))
	shown = {"digging":true} if there else {"leaving":state == "down", "coming":state == "up"}
	# Small puffs to get going and to stop, nothing between.
	var strength := 0.0 if there else 0.55*maxf(smoothstep(0.06, 0.10, t)*(1.0 - smoothstep(0.20, 0.25, t)), smoothstep(0.76, 0.80, t)*(1.0 - smoothstep(0.95, 0.99, t)))
	jet.visible = strength > 0.0
	glare.visible = strength > 0.0
	glare.light_energy = 1.6*strength
	(jet.material_override as ShaderMaterial).set_shader_parameter("strength", strength*(0.93 + 0.07*sin(clock*47.0)))

## 0..1: how much the stern's eye turns to watch it.
func watched() -> float:
	if String(info.get("cargo", "")) == "rock":
		return 0.0
	var s := under_way()
	return smoothstep(0.0, 5.0, s)*(1.0 - smoothstep(38.0, 50.0, s)) if s >= 0.0 else 0.0
