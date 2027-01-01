extends Node3D
## The hauler at work on the rock, and the eye it leaves standing there to watch: chips and
## dust while it cuts, and a lamp on the ground it digs. It sits in the stern's axes, like
## the hauler itself.
const EYE := Vector3(3.1, 0.0, 3.6)     # beside the pit, in the axes of the site: y is up
const EYE_UP := 1.5
var hauler: Node3D
var chips: GPUParticles3D
var dust: GPUParticles3D
var lamp: SpotLight3D

func mount(on: Node3D) -> void:
	name = "HaulerEye"
	hauler = on
	on.add_child(self)
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.50, 0.49, 0.48)
	stone.roughness = 0.9
	var chip := BoxMesh.new()
	chip.size = Vector3(0.035, 0.022, 0.028)
	chip.material = stone
	chips = _spray(64, 3.2, chip, 0.35, 1.1, 42.0)
	var haze := StandardMaterial3D.new()
	haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	haze.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	haze.vertex_color_use_as_albedo = true
	haze.albedo_color = Color(0.72, 0.70, 0.68, 0.22)
	haze.albedo_texture = _puff()
	haze.roughness = 1.0
	var sheet := QuadMesh.new()
	sheet.size = Vector2(0.9, 0.9)
	sheet.material = haze
	dust = _spray(36, 4.5, sheet, 0.12, 0.40, 70.0)
	lamp = SpotLight3D.new()
	lamp.light_color = Color(1.0, 0.94, 0.84)
	lamp.light_energy = 0.0
	lamp.spot_range = 9.0
	lamp.spot_angle = 38.0
	add_child(lamp)

static func _puff() -> GradientTexture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	return t

func _spray(count: int, life: float, mesh: Mesh, slow: float, fast: float, spread: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = count
	p.lifetime = life
	p.emitting = false
	p.local_coords = true
	p.visibility_aabb = AABB(Vector3(-6, -1, -6), Vector3(12, 8, 12))
	var toss := ParticleProcessMaterial.new()
	toss.direction = Vector3.UP
	toss.spread = spread
	toss.initial_velocity_min = slow
	toss.initial_velocity_max = fast
	toss.gravity = Vector3.ZERO          # the rock hardly pulls: what flies up is gone
	toss.angular_velocity_min = -220.0
	toss.angular_velocity_max = 220.0
	toss.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	toss.emission_sphere_radius = 0.25
	var fade := Curve.new()
	fade.add_point(Vector2(0, 0.3))
	fade.add_point(Vector2(0.15, 1))
	fade.add_point(Vector2(1, 0))
	var by := CurveTexture.new()
	by.curve = fade
	toss.scale_curve = by
	p.process_material = toss
	p.draw_pass_1 = mesh
	add_child(p)
	return p

func follow() -> void:
	var digging: bool = hauler.shown.get("digging", false)
	chips.emitting = digging
	dust.emitting = digging
	lamp.light_energy = move_toward(lamp.light_energy, 4.0 if digging else 0.0, 0.1)
	if not digging and lamp.light_energy <= 0.0:
		return
	var foot: Transform3D = hauler.site
	var at := Transform3D(foot.basis, foot.origin - foot.basis.y*0.35)
	chips.transform = at
	dust.transform = at
	var stand := foot*Vector3(-1.6, 2.2, 2.4)
	lamp.transform = Transform3D(Basis.looking_at(foot.origin - stand, foot.basis.y), stand)

## Where the picture is taken from, in the world. `stand_on` finds the ground along a way from the rock's middle.
func look(stand_on: Callable) -> Transform3D:
	var site: Transform3D = hauler.get_parent().global_transform*hauler.site
	var at: Vector3 = stand_on.call(site*EYE) + site.basis.y*EYE_UP
	var to: Vector3 = hauler.body.global_position
	var up := site.basis.y
	if absf((to - at).normalized().dot(up)) > 0.97:
		up = site.basis.x
	return Transform3D(Basis.looking_at(to - at, up), at)
