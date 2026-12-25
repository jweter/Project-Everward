extends Node3D
## The flyer (docs/FLYER_MK1.md): a waist-high worker that stands on four gas jets,
## cast from the wreck's metal. Native flies it and says how hard it pushes; this
## draws it, smooths its way between two steps and raises the dust under it.
const Surfaces := preload("res://earned_eye/surfaces.gd")
const HullDetail := preload("res://earned_eye/hull_detail.gd")
const HullDust := preload("res://earned_eye/hull_dust.gd")
const HopJet := preload("res://earned_eye/hop_jet.gd")
const Rift := preload("res://earned_eye/rift.gd")
const ID := "basin-flyer"
const FLOOR_Y := -3.75
const REST := 0.28            # its middle over the ground, as in flyer.hpp
const HOVER := 0.12           # the push that only holds it up
const PODS := [Vector3(-0.19, -0.02, -0.17), Vector3(0.19, -0.02, -0.17), Vector3(-0.19, -0.02, 0.17), Vector3(0.19, -0.02, 0.17)]
const EYE := Vector3(0, 0.02, -0.30)

var body: Node3D
var jets: Array[MeshInstance3D] = []
var lamp: SpotLight3D
var beacon: StandardMaterial3D
var lens: MeshInstance3D
var dust: GPUParticles3D
var grit: GPUParticles3D
var info: Dictionary = {}
var shown := Vector3()        # where it is drawn: native's place, without the steps
var speed := Vector3()
var heading := 0.0
var lean := Vector2()         # radians, forward and to the right
var push := 0.0
var clock := 0.0
var placed := false

func _init() -> void:
	name = "Flyer"

func _ready() -> void:
	body = Node3D.new()
	add_child(body)
	var steel := HullDetail._metal(Color(0.42, 0.41, 0.40), 0.9, 0.42)
	var dark := HullDetail._metal(Color(0.13, 0.135, 0.14), 0.7, 0.55)
	var foil := HullDetail._metal(Color(0.86, 0.66, 0.34), 1.0, 0.30)
	var paint := HullDetail._metal(Color(0.47, 0.44, 0.38), 0.25, 0.58)
	_tank(foil, steel, dark)
	_frame(steel, dark, paint)
	_eye(dark, steel)
	var kit := HopJet.new()
	for at in PODS:
		jets.append(_jet(at, kit))
	dust = kit.dust
	grit = kit.grit
	for cloud in [dust, grit]:
		kit.remove_child(cloud)
		add_child(cloud)
		var how: ParticleProcessMaterial = cloud.process_material
		how.emission_ring_radius = 0.42
		how.emission_ring_inner_radius = 0.10
		how.radial_velocity_min *= 0.45
		how.radial_velocity_max *= 0.45
		how.scale_min *= 0.42 if cloud == dust else 0.6
		how.scale_max *= 0.42 if cloud == dust else 0.6
		cloud.amount = cloud.amount/3
		cloud.lifetime = 2.8
	kit.free()
	hide()

func _part(mesh: Mesh, mat: Material, at: Vector3, turn: Basis = Basis.IDENTITY, dusty := true) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.transform = Transform3D(turn, at)
	if dusty:
		node.material_overlay = HullDust.coat(Transform3D.IDENTITY, 0.45)
	body.add_child(node)
	return node

static func _tube(r0: float, r1: float, height: float, sides := 24) -> CylinderMesh:
	var shape := CylinderMesh.new()
	shape.bottom_radius = r0
	shape.top_radius = r1
	shape.height = height
	shape.radial_segments = sides
	shape.rings = 1
	return shape

## A round bar between two points.
func _bar(a: Vector3, b: Vector3, r: float, mat: Material) -> void:
	var up := (b - a).normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	_part(_tube(r, r, a.distance_to(b), 12), mat, (a + b)*0.5, Basis(side, up, side.cross(up)))

func _boxes(boxes: Array, mat: Material, bevel: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for b in boxes:
		HullDetail._box(st, b[0], b[1], b[2] if b.size() > 2 else Basis.IDENTITY, bevel)
	st.generate_normals()
	_part(st.commit(), mat, Vector3.ZERO)

## The gas is most of what it carries: one round tank, strapped into the frame.
func _tank(foil: Material, steel: Material, dark: Material) -> void:
	var ball := SphereMesh.new()
	ball.radius = 0.135
	ball.height = 0.27
	ball.radial_segments = 48
	ball.rings = 24
	_part(ball, foil, Vector3(0, 0.035, 0.02))
	for turn in [Basis(Vector3.RIGHT, PI/2.0), Basis(Vector3.BACK, PI/2.0)]:
		var strap := TorusMesh.new()
		strap.inner_radius = 0.132
		strap.outer_radius = 0.144
		strap.rings = 48
		strap.ring_segments = 8
		_part(strap, steel, Vector3(0, 0.035, 0.02), turn)
	_part(_tube(0.026, 0.020, 0.05), dark, Vector3(0, 0.190, 0.02))

func _frame(steel: Material, dark: Material, paint: Material) -> void:
	var plates := [[Vector3(0, -0.055, 0), Vector3(0.300, 0.018, 0.260)]]
	for x in [-0.150, 0.150]:
		plates.append([Vector3(x, -0.030, 0), Vector3(0.020, 0.050, 0.300)])
	_boxes(plates, dark, 0.004)
	# Boxes of electronics behind, where they balance the eye.
	_boxes([[Vector3(0, 0.000, 0.205), Vector3(0.190, 0.095, 0.080)], [Vector3(0, 0.054, 0.205), Vector3(0.150, 0.014, 0.060)]], paint, 0.008)
	for pod in PODS:
		var out := Vector3(signf(pod.x), 0, signf(pod.z))
		_bar(Vector3(pod.x*0.70, -0.050, pod.z*0.75), pod + Vector3.UP*0.012, 0.011, steel)
		_part(_tube(0.030, 0.030, 0.070), paint, pod + Vector3.UP*0.010)
		_part(_tube(0.034, 0.034, 0.010), steel, pod + Vector3.UP*0.046)
		# The bell, open below.
		var bell := _tube(0.038, 0.013, 0.052)
		bell.cap_bottom = false
		_part(bell, dark, pod + Vector3.DOWN*0.050)
		# A gas line from the tank, and a splayed leg with a pad for the dust.
		_bar(Vector3(pod.x*0.45, 0.000, pod.z*0.45), pod + Vector3(-signf(pod.x)*0.020, 0.036, 0), 0.0055, dark)
		var foot: Vector3 = pod + out*0.055
		foot.y = -REST + 0.010
		_bar(pod + Vector3(0, -0.020, 0) + out*0.022, foot, 0.0075, steel)
		_bar(Vector3(pod.x*0.62, -0.060, pod.z*0.62), foot.lerp(pod, 0.38) + out*0.012, 0.0050, steel)
		_part(_tube(0.040, 0.034, 0.014), dark, foot)

func _eye(dark: Material, steel: Material) -> void:
	_boxes([[Vector3(0, 0.010, -0.205), Vector3(0.120, 0.090, 0.085)]], dark, 0.008)
	_part(_tube(0.034, 0.034, 0.050), steel, Vector3(-0.018, 0.012, -0.262), Basis(Vector3.RIGHT, PI/2.0))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.02, 0.03, 0.05)
	glass.roughness = 0.05
	glass.metallic_specular = 0.9
	lens = _part(_tube(0.027, 0.027, 0.004), glass, Vector3(-0.018, 0.012, -0.288), Basis(Vector3.RIGHT, PI/2.0), false)
	var lit := StandardMaterial3D.new()
	lit.albedo_color = Color(0.9, 0.9, 0.85)
	lit.emission_enabled = true
	lit.emission = Color(1.0, 0.95, 0.85)
	lit.emission_energy_multiplier = 2.0
	_part(_tube(0.013, 0.013, 0.006, 16), lit, Vector3(0.036, 0.012, -0.250), Basis(Vector3.RIGHT, PI/2.0), false)
	lamp = SpotLight3D.new()
	lamp.position = Vector3(0.036, 0.0, -0.28)
	lamp.rotation.x = -0.75
	lamp.spot_angle = 46.0
	lamp.spot_range = 16.0
	lamp.light_energy = 1.6
	lamp.light_color = Color(1.0, 0.95, 0.86)
	body.add_child(lamp)
	# The aerial, and the light that tells you which speck in the sky is yours.
	_bar(Vector3(0.060, 0.050, 0.205), Vector3(0.060, 0.300, 0.205), 0.0032, steel)
	beacon = StandardMaterial3D.new()
	beacon.albedo_color = Color(0.2, 0.05, 0.03)
	beacon.emission_enabled = true
	beacon.emission = Color(1.0, 0.35, 0.15)
	var bulb := SphereMesh.new()
	bulb.radius = 0.011
	bulb.height = 0.022
	bulb.radial_segments = 12
	bulb.rings = 6
	_part(bulb, beacon, Vector3(0.060, 0.306, 0.205), Basis.IDENTITY, false)

func _jet(at: Vector3, kit: Node) -> MeshInstance3D:
	var cone := _tube(0.105, 0.026, 0.62, 20)
	cone.cap_top = false
	cone.cap_bottom = false
	var node := MeshInstance3D.new()
	node.mesh = cone
	node.material_override = kit._shaded(HopJet.JET)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = at + Vector3.DOWN*0.385
	node.hide()
	body.add_child(node)
	return node

static func scene(native: Variant) -> Vector3:
	return Vector3(native[1], native[2], -native[0])

## Called once a frame, before the eye is placed. seen: false while no picture is drawn.
func follow(now: Dictionary, delta: float, seen: bool) -> void:
	info = now
	visible = seen and not info.is_empty()
	if info.is_empty():
		placed = false
		return
	var at := scene(info["position"])
	var v := scene(info["velocity"])
	var step := clampf(delta, 0.0, 0.1)
	if not placed or shown.distance_to(at) > 1.5:
		shown = at
		speed = v
		lean = Vector2.ZERO
		if not placed:
			heading = 0.0
		placed = true
	else:
		shown = (shown + speed*step).lerp(at, 1.0 - exp(-9.0*step))
	var gain := (v - speed)/maxf(step, 0.001) if step > 0.0 else Vector3.ZERO
	speed = v
	var level := Vector2(v.x, v.z)
	if info.has("held_heading_deg"):
		heading = -deg_to_rad(float(info["held_heading_deg"]))
	elif level.length() > 0.3:
		heading = rotate_toward(heading, atan2(-v.x, -v.z), 1.8*step)
	# It tips the way it is being pushed, more than its weight here would ask: easier to read.
	var turn := Basis(Vector3.UP, heading)
	var pull := turn.inverse()*gain
	var tip := Vector2(clampf(-pull.z, -1.2, 1.2), clampf(pull.x, -1.2, 1.2))*0.24
	lean = lean.lerp(tip + Vector2(-(turn.inverse()*v).z, (turn.inverse()*v).x)*0.022, 1.0 - exp(-5.0*step))
	var burning := float(info["push_mps2"])
	push = lerpf(push, burning, 1.0 - exp(-14.0*step))
	clock = fposmod(clock + step, 1000.0)
	var alive := 0.0 if bool(info["standing"]) else 1.0
	var bob := Vector3(sin(clock*1.7)*0.010, sin(clock*2.3 + 1.0)*0.012, sin(clock*1.3 + 2.0)*0.010)*alive
	body.transform = Transform3D(turn*Basis(Vector3.RIGHT, -lean.x)*Basis(Vector3.BACK, -lean.y), shown + bob)
	var strength := clampf(0.45 + 0.55*(push - HOVER)/1.0, 0.0, 1.3) if push > 0.02 else 0.0
	for i in range(jets.size()):
		jets[i].visible = strength > 0.0
		# The pods on the low side push harder.
		var share := 1.0 + 1.6*(lean.x*signf(PODS[i].z) - lean.y*signf(PODS[i].x))
		(jets[i].material_override as ShaderMaterial).set_shader_parameter("strength", strength*clampf(share, 0.4, 1.8)*(0.92 + 0.08*sin(clock*53.0 + i*2.1)))
	beacon.emission_energy_multiplier = 6.0 if fposmod(clock, 1.4) < 0.10 else 0.25
	lamp.visible = alive > 0.0
	var high := shown.y - REST - FLOOR_Y
	var reach := (1.0 - smoothstep(0.5, 2.6, high))*clampf(push/HOVER, 0.0, 1.0)*alive
	if Rift.over(shown.x, shown.z, -0.2):
		reach = 0.0
	for cloud in [dust, grit]:
		cloud.global_position = Vector3(shown.x, FLOOR_Y + 0.05, shown.z)
		cloud.amount_ratio = clampf(reach, 0.05, 1.0)
		cloud.emitting = visible and reach > 0.10

## Where its camera sits and looks. It looks farther down the higher it flies.
func eye_view() -> Transform3D:
	var high := shown.y - REST - FLOOR_Y
	var down := lerpf(0.10, 0.52, smoothstep(0.5, 9.0, high))
	var turn := Basis(Vector3.UP, heading)
	return Transform3D(turn*Basis(Vector3.BACK, -lean.y*0.5)*Basis(Vector3.RIGHT, -down - lean.x*0.35), shown + turn*EYE)
