extends Node3D
## The other player's probe, where it stands in their world (docs/BETTER_TOGETHER_MK1.md). Both
## worlds are the same place, so it is drawn at the same spot in this one. It is a picture of a
## message: nothing collides with it and the simulation does not know it.
const HullDetail := preload("res://earned_eye/hull_detail.gd")
const AftHull := preload("res://earned_eye/aft_hull.gd")
const BESIDE := {"ground": 5.0, "orbit": 16.0}   # both may be on the same spot: then it is shown elsewhere:
const ASIDE := {"ground": Vector3(3.6, 0, -8.5), "orbit": Vector3(16.0, 0, 0)}   # right and ahead, out of reach of the arm
const STANDS := 1.0                              # the hull's centre above the ground
const SMOOTH := 6.0                               # per second, toward the last place it told
const JUMP := 60.0                                # further than this it did not drive

var front: Node3D
var hull: Node3D
var aft: Node3D
var lamp: OmniLight3D
var at := Transform3D.IDENTITY
var aft_at := Transform3D.IDENTITY
var shown_place := ""

func _init() -> void:
	name = "Companion"
	hide()

func build() -> void:
	front = Node3D.new()
	add_child(front)
	hull = HullDetail.new()
	hull.mount(front)
	hull.process_mode = Node.PROCESS_MODE_DISABLED
	lamp = OmniLight3D.new()
	lamp.light_color = Color(0.62, 0.84, 1.0)
	lamp.light_energy = 5.0
	lamp.omni_range = 9.0
	add_child(lamp)

## `place` is "ground" or "orbit"; `own` is this player's hull as it is drawn, `ground_y` the height of
## the ground; `stern` is null while the other probe has none.
func follow(place: String, told: Transform3D, stern: Variant, own: Transform3D, ground_y: Callable, delta: float) -> void:
	if front == null:
		build()
	var push := Vector3.ZERO
	if told.origin.distance_to(own.origin) < float(BESIDE[place]):
		var stand: Vector3 = own*(ASIDE[place] as Vector3)
		if place == "ground" and ground_y.is_valid():
			stand.y = ground_y.call(stand.x, stand.z) + STANDS
		push = stand - told.origin
	var goal := told.translated(push)
	var fresh := shown_place != place or not visible or at.origin.distance_to(goal.origin) > JUMP
	shown_place = place
	var share := 1.0 if fresh else 1.0 - exp(-SMOOTH*delta)
	at = at.interpolate_with(goal, share)
	front.global_transform = at
	hull.tracks.visible = place == "ground"
	if stern is Transform3D:
		if aft == null:
			aft = AftHull.new()
			add_child(aft)
		aft_at = aft_at.interpolate_with((stern as Transform3D).translated(push), share)
		aft.global_transform = aft_at
	if aft != null:
		aft.visible = stern is Transform3D
	lamp.global_position = at.origin + (own.origin - at.origin).normalized()*2.2 + Vector3.UP*1.6   # lit on the side that is seen
	show()
