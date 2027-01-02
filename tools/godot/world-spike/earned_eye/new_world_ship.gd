extends Node3D
## The great ship the player travels in, as they see it from a mast on its hull: its towns below
## them, and ahead the world it goes to (docs/GREAT_SHIPS_MK1.md, "Travelling aboard").
const Hull := preload("res://earned_eye/great_hull.gd")
const SMALL := 0.030             # of the globe's scene, for 100 m of hull
## Where the hull lies before the eye, for each form: aside, down and ahead, in units of 100 m.
const LIES := [Vector3(6.4, -6.6, -13.0), Vector3(7.0, -7.0, -13.5), Vector3(8.0, -6.6, -14.5)]

var hull: Hull
var lamp: DirectionalLight3D
var glow: DirectionalLight3D
var turned := 0.0                # 0 its bow ahead, 1 its engines: it brakes

func _init() -> void:
	hull = Hull.new()
	add_child(hull)
	lamp = DirectionalLight3D.new()
	lamp.light_color = Color(1.0, 0.95, 0.88)
	lamp.light_energy = 1.7
	lamp.shadow_enabled = true
	lamp.directional_shadow_max_distance = 2.0
	add_child(lamp)
	glow = DirectionalLight3D.new()          # the world's own shine on the side that looks at it
	glow.light_energy = 0.7
	add_child(glow)

## carrier: as native tells it, empty when the probe goes by itself. left: the share of this way still
## to go, below zero when it is there. shown: not while the lander falls.
func follow(carrier: Dictionary, eye: Camera3D, sun: Vector3, ink: Color, left: float, shown: bool, clock: float) -> void:
	visible = shown and not carrier.is_empty()
	if not visible:
		return
	hull.follow(carrier, 1)
	# Half the way it gains speed, half the way it brakes: the whole ship turns round in between.
	turned = smoothstep(0.54, 0.46, left) if left >= 0.0 else 0.0
	var lean := Basis.from_euler(Vector3(0.16 + 0.01*sin(clock*0.11), -0.42 + PI*turned, -0.05 + 0.008*sin(clock*0.07)))
	var lies: Vector3 = LIES[int(carrier["form"])]
	# The eye's own frame, without the lens: the ship stays where it is when the player looks about.
	global_transform = Transform3D(eye.global_basis.orthonormalized()*Basis.from_scale(Vector3.ONE*SMALL), eye.global_position)
	hull.transform = Transform3D(lean, lies)
	lamp.look_at_from_position(Vector3.ZERO, -sun, Vector3.UP if absf(sun.y) < 0.95 else Vector3.RIGHT)
	lamp.top_level = true
	glow.top_level = true
	glow.light_color = ink
	var away := eye.global_position.normalized()
	glow.look_at_from_position(Vector3.ZERO, away, Vector3.UP if absf(away.y) < 0.95 else Vector3.RIGHT)
	glow.visible = left < 0.0
