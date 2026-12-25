extends SceneTree
## Digger Drive Mk I in the game (docs/DIGGER_DRIVE_MK1.md): by what the screen says, from the eye
## among the diggers to the wheel of one, over the rock to a seam of clean ice, and digging there.
const Scene = preload("res://earned_eye/awakening.tscn")
var checks := 0
var failures := 0
var eye: Node
func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("DIGGER_DRIVE_FAIL ", label)

func press(code: int, down := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	eye._unhandled_key_input(event)

func wait(seconds: float) -> void:
	for i in range(int(seconds*10.0)):
		eye.step(0.1)
		eye.sync_hull()

func keys() -> String:
	return str(eye.free_flight.flying_keys())

func run() -> void:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	var sim = eye.sim
	check(sim.load_json(FileAccess.get_file_as_string("res://earned_eye/dock_save.json")), "the game saved beside its first dock loads")
	eye.departure_view.resumed = true
	eye.route_optical_power(true)
	eye.terminal.menu.hide()
	wait(2.0)
	for i in range(4000):
		if int(sim.get_works()["diggers"]) == 2:
			break
		sim.make_at_dock("digger")
		sim.advance_ticks(5000000)
	wait(1.0)
	var flight = eye.free_flight
	check(int(sim.get_works()["diggers"]) == 2 and flight.foot_view(), "a new digger is looked at from the foot of the dock")
	check("drive this digger" in keys(), "and its wheel is one key away: " + keys())
	# The stones: native's boulders stand where they say, and nothing big lies on a seam.
	var field: Dictionary = sim.get_dock_field()
	var foot: Vector3 = field["foot"]
	var stones := 0
	for part in flight.rock.get_children():
		if not part is MultiMeshInstance3D:
			continue
		for i in range(part.multimesh.instance_count):
			var at: Transform3D = part.multimesh.get_instance_transform(i)
			var size: float = at.basis.get_scale()[at.basis.get_scale().max_axis_index()]
			var way := at.origin.normalized()
			if size < 0.36 or way.angle_to(foot)*20.0 > float(field["cable_m"]) - 3.0:
				continue
			stones += 1
			var known: bool = field["boulders"].any(func(b): return (b["way"] as Vector3).angle_to(way) < 0.02)
			check(known, "a stone of %.2f m stands in the way, and the digger does not know it" % size)
	check(stones >= 12, "boulders stand round the dock: %d" % stones)
	var before := float(sim.get_works()["dig_kgps"])
	press(KEY_F)
	wait(1.0)
	check(flight.wheel.driving() and flight.wheel.which() == 1, "F takes the wheel of the one in the picture")
	var body: Node3D = flight.workers.diggers[1]["root"]
	check(eye.camera.global_position.distance_to(body.global_position) < 3.0, "the picture is its own eye")
	check(float(sim.get_works()["dig_kgps"]) < before - 0.1, "it digs nothing under the hand")
	press(KEY_Q)
	wait(0.2)
	check(flight.wheel.which() == 0, "Q goes to the next one")
	press(KEY_Q)
	wait(1.0)
	body = flight.workers.diggers[1]["root"]
	# Only what is on the screen: how far, and which way.
	var from: Vector3 = flight.rock.global_transform.affine_inverse()*body.global_position
	var worst := 0.0
	var last: Transform3D = eye.camera.global_transform
	var words: Dictionary = {}
	var turn_words := RegEx.create_from_string("(\\d+)° to the (left|right)")
	var spent := 0.0
	while spent < 120.0 and not "Press F" in flight.prompt():
		var told := turn_words.search(flight.prompt())
		words[flight.prompt().get_slice(" ", 0)] = true
		var side := 0 if told == null else KEY_A if told.get_string(2) == "left" else KEY_D
		if "behind" in flight.prompt():
			side = KEY_A
		press(KEY_W, side == 0)
		for code in [KEY_A, KEY_D]:
			press(code, code == side)
		wait(0.1)
		spent += 0.1
		var now: Transform3D = eye.camera.global_transform
		worst = maxf(worst, rad_to_deg(last.basis.get_rotation_quaternion().angle_to(now.basis.get_rotation_quaternion())))
		last = now
	for code in [KEY_W, KEY_A, KEY_D]:
		press(code, false)
	var went: float = from.distance_to(flight.rock.global_transform.affine_inverse()*body.global_position)
	print("DIGGER_DRIVE spent=%.1f went=%.1f swing=%.1f words=%s now=%s" % [spent, went, worst, words.keys(), flight.prompt()])
	check(spent < 60.0 and went > 2.0, "the words on the screen lead to a seam: " + flight.prompt())
	check(worst < 12.0, "and the picture never jumps: %.1f degrees in a tenth of a second" % worst)
	press(KEY_F)
	wait(0.5)
	check(not flight.wheel.driving() and "twice as much" in eye.last_command, "F leaves it there to dig: " + eye.last_command)
	check(flight.foot_view() or flight.rock_view(), "the eye by the dock takes over again")
	check(absf(float(sim.get_works()["dig_kgps"]) - before - 0.2) < 0.001, "and more comes up than before")
	check(String(sim.get_works()["fleet"][1]["seam"]) != "", "it stays on the seam")
	# Let go on the way, it comes home.
	flight.from_foot = true
	flight.workers.newest = 0
	press(KEY_F)
	press(KEY_W)
	wait(3.0)
	press(KEY_W, false)
	check(flight.wheel.driving(), "another one is driven")
	press(KEY_E)
	wait(0.3)
	check(not flight.wheel.driving() and bool(sim.get_works()["fleet"][0]["away"]), "E lets go of it where it is")
	wait(20.0)
	check(not bool(sim.get_works()["fleet"][0]["away"]), "and it is back at its place")
	var saved: String = sim.save_json()
	check(sim.load_json(saved) and sim.save_json() == saved and String(sim.get_works()["fleet"][1]["seam"]) != "", "a save keeps it on the seam")
	eye.queue_free()
	await process_frame
	print("DIGGER_DRIVE_", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
