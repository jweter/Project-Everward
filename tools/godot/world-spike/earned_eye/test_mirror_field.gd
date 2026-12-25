extends SceneTree
## The mirror field (docs/DEPARTURE_MK1.md): rows stand clear of everything on the
## basin floor, and every mirror really throws the sun onto the hearth.
const MirrorField := preload("res://earned_eye/mirror_field.gd")
const CrashSite := preload("res://earned_eye/crash_site.gd")
const CrashGround := preload("res://earned_eye/crash_ground.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("MIRROR_FIELD_FAIL ", label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	# Furnaces the player might build: the reference save's, one farther out, one by the edge.
	for at in [[Vector2(1.98, 18.32), Vector2(3.89, 18.79)], [Vector2(17.0, 36.5), Vector2(17.0, 34.6)], [Vector2(-9.0, 26.0), Vector2(-7.1, 26.4)]]:
		var hearth := Vector3(at[0].y, -3.75, -at[0].x)
		var dish := Vector3(at[1].y, -2.55, -at[1].x)
		var spots := MirrorField.layout(hearth, dish)
		check(spots.size() == MirrorField.TOTAL, "every mirror finds a place (%d of %d)" % [spots.size(), MirrorField.TOTAL])
		var clear := true
		var apart := true
		for i in range(spots.size()):
			var p: Vector2 = spots[i]
			clear = clear and CrashGround.ROAM.grow(-0.5).has_point(p) and not CrashGround.on_ramp_footprint(Vector3(p.x, 0, p.y), 1.0)
			for rock in CrashSite.floor_rocks():
				var c := CrashSite.point(rock["native"])
				clear = clear and Vector2(c.x, c.z).distance_to(p) > float(rock["radius"]) + 1.0
			for rest in MirrorField.HULKS:
				clear = clear and Vector2(rest[1], -rest[0]).distance_to(p) > 1.5
			for j in range(i):
				apart = apart and p.distance_to(spots[j]) > 1.6
			clear = clear and p.distance_to(Vector2(hearth.x, hearth.z)) > 4.0
		check(clear, "no mirror stands in a rock, a wreck, the ramp or the working space")
		check(apart, "no two mirrors touch")
		check(spots == MirrorField.layout(hearth, dish), "the same furnace always gets the same field")
	# Rows appear as they are cast, and never before.
	var field: Node3D = MirrorField.new()
	root.add_child(field)
	var info := {"built":true, "hearth":PackedFloat64Array([1.98, 18.32, -3.80]), "dish":PackedFloat64Array([3.89, 18.79, -2.55])}
	var sun := Vector3(0.35, 0.8, 0.2).normalized()
	field.sync(info, [], sun)
	check(field.standing() == 0 and not field.visible, "no mirrors before the first is cast")
	for step in [[1, 2], [2, 6], [3, 14], [4, 30], [5, 48]]:
		var cast := range(1, step[0] + 1).map(func(n): return "mirror-row-%d" % n)
		field.sync(info, cast, sun)
		check(field.standing() == step[1], "%d rows are %d mirrors of 2 m2" % step)
	var hits := true
	for i in range(field.standing()):
		var pose: Transform3D = field.mirror(i)
		var normal := pose.basis.z.normalized()
		var out := (-sun).bounce(normal).normalized()
		var target: Vector3 = field.focus()
		var along := (target - pose.origin).normalized()
		hits = hits and out.dot(along) > 0.9999 and normal.y > 0.0
	check(hits, "sunlight off every mirror lands on the hearth")
	print("MIRROR_FIELD checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
