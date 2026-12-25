extends SceneTree
## Sled and launch tank (docs/DEPARTURE_MK1.md): drawn only once cast, the sled
## follows its tender, and the tank stands clear of every road and rock.
const LaunchGear := preload("res://earned_eye/launch_gear.gd")
const CrashSite := preload("res://earned_eye/crash_site.gd")
const MirrorField := preload("res://earned_eye/mirror_field.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("LAUNCH_GEAR_FAIL ", label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	for at in [[Vector2(1.98, 18.32), Vector2(3.89, 18.79)], [Vector2(17.0, 36.5), Vector2(17.0, 34.6)], [Vector2(-9.0, 26.0), Vector2(-7.1, 26.4)]]:
		var hearth := Vector3(at[0].y, -3.75, -at[0].x)
		var dish := Vector3(at[1].y, -2.55, -at[1].x)
		var stand: Vector3 = LaunchGear.tank_place(hearth, dish)
		var p := Vector2(stand.x, stand.z)
		var h := Vector2(hearth.x, hearth.z)
		var out := (Vector2(dish.x, dish.z) - h).normalized()
		check(p.distance_to(h) > 2.0 and p.distance_to(h) < 4.5, "the tank stands at the furnace: %.1f m" % p.distance_to(h))
		check((p - h).normalized().dot(-out) < 0.75, "the wreck's side of the hearth stays open")
		check(p.distance_to(Vector2(dish.x, dish.z)) > LaunchGear.TANK_R + 1.13, "tank and dish do not touch")
		for q in MirrorField.layout(hearth, dish):
			check(q.distance_to(p) > LaunchGear.TANK_R + 0.8, "tank and mirrors do not touch")
		for rock in CrashSite.floor_rocks():
			var c := CrashSite.point(rock["native"])
			var r := Vector2(c.x, c.z)
			check(r.distance_to(p) > LaunchGear.TANK_R + float(rock["radius"]), "tank clear of "+rock["id"])
			if r.distance_to(h) < 30.0:
				check(Geometry2D.get_closest_point_to_segment(p, h, r).distance_to(p) > LaunchGear.TANK_R + 0.15, "the tender's road to %s stays open" % rock["id"])
	var gear: Node3D = LaunchGear.new()
	root.add_child(gear)
	var info := {"built":true, "hearth":PackedFloat64Array([1.98, 18.32, -3.80]), "dish":PackedFloat64Array([3.89, 18.79, -2.55])}
	var bot := {"built":true, "jar_kg":0.0, "jar_max_kg":10.0, "cargo_kg":0.0, "cargo_max_kg":3.0}
	var here := Transform3D(Basis.IDENTITY, Vector3(18, -3.75, -2))
	gear.sync(info, bot, [], here, Color.WHITE)
	check(not gear.sled.visible and not gear.tank.visible, "nothing is drawn before it is cast")
	bot["cargo_max_kg"] = 9.0
	bot["jar_max_kg"] = 400.0
	bot["jar_kg"] = 100.0
	bot["cargo_kg"] = 9.0
	gear.sync(info, bot, ["tender-sled", "launch-tank"], here, Color.WHITE)
	check(gear.sled.visible and gear.tank.visible, "both are drawn once cast")
	check(is_equal_approx(gear.fill, 0.25), "the frost line shows how full the tank is")
	var piled: int = gear.stones.get_children().filter(func(n): return n.visible).size()
	bot["cargo_kg"] = 3.0
	gear.sync(info, bot, ["tender-sled", "launch-tank"], here, Color.WHITE)
	check(piled == gear.stones.get_child_count() and gear.stones.get_children().filter(func(n): return n.visible).size() == 0, "the tray fills first, the sled takes the rest")
	# Round a bend the sled is towed, never pushed or teleported.
	var worst := 0.0
	var last: Vector3 = gear.sled.position
	for i in range(80):
		here = Transform3D(Basis(Vector3.UP, -i*0.03), here.origin - Basis(Vector3.UP, -i*0.03).z*0.03)
		gear.sync(info, bot, ["tender-sled", "launch-tank"], here, Color.WHITE)
		worst = maxf(worst, gear.sled.position.distance_to(last))
		last = gear.sled.position
	check(worst < 0.05, "the sled moves no faster than its tender: %.3f" % worst)
	check(gear.sled.position.distance_to(here.origin) < 0.75, "and stays on its bar")
	print("LAUNCH_GEAR checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
