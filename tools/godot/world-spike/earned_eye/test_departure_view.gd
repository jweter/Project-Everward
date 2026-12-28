extends SceneTree
## The launch as it is shown (docs/DEPARTURE_MK1.md): what the eye sees follows the
## native flight, keeps the horizon in the picture and keeps flight milestones safe.
const View := preload("res://earned_eye/departure_view.gd")
const Recovery := preload("res://earned_eye/recovery_panel.gd")
const VisualQuality := preload("res://earned_eye/visual_quality.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("DEPARTURE_VIEW_FAIL ", label)

## The same curve as departure_state_v1 in ascent.hpp.
func info(at: float, burn := 240.0) -> Dictionary:
	var u := clampf(at/burn, 0.0, 1.0)
	return {"flying":true, "seconds":at, "burn_s":burn, "orbit_mps":104.0, "gas_kg":271.0, "speed_mps":104.0*u,
		"height_m":160.0*smoothstep(0.0, 0.16, u) + 1840.0*u*u, "along_m":104.0*burn*u*u/2.0, "in_orbit":u >= 1.0}

class Host extends Node:
	var returned := false
	func return_to_basin() -> bool:
		returned = true
		return true

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var host := Host.new()
	root.add_child(host)
	var ship = preload("res://earned_eye/ship_screen.gd").new()
	host.add_child(ship)
	ship.mount(host)
	var works := {"diggers":3, "probes":[{}, {}], "bodies":[{}, {}, {}, {}], "seen":2,
		"surveying":true, "all_seen":false, "engine":false, "heavy_kg":0.0,
		"engine_heavy_kg":30.0, "freighters":[]}
	ship.show_command(true, works)
	check(not ship.launch_panel.visible and not ship.ground_panel.visible and ship.bridge.is_visible_in_tree(), "orbit replaces surface roadmap and map")
	check("2 of 4" in ship.fleet_summary.text and "Survey running" in ship.dock_summary.text, "dock reports running survey")
	var pages := []
	ship.opened.connect(func(page): pages.append(page))
	ship.surface_toggle.get_parent().get_child(0).pressed.emit()
	check(pages == ["Workers"], "fleet orders open the worker controls")
	works["all_seen"] = true
	works["seen"] = 4
	ship.show_command(true, works)
	check("freighter" in ship.dock_summary.text, "completed survey offers freight")
	ship.show_command(false, {})
	check(ship.launch_panel.visible and ship.ground_panel.visible and not ship.bridge.is_visible_in_tree(), "surface dashboard restored")
	ship.free()
	var desk = preload("res://earned_eye/successor_design.gd").new()
	host.add_child(desk)
	desk.mount(host)
	desk.show()
	for variant in ["eye", "engine", "hold"]:
		desk.chosen["better"] = variant
		desk.inspect_hull()
		var stage = desk.preview.get_child(1).get_child(0)
		var hull = stage.get_child(0).get_child(0)
		check(hull.built_for == variant and hull.shown() > 0, "assembled preview " + variant)
		desk.end_preview()
		check(desk.preview == null and desk.form.visible and desk.chosen["better"] == variant, "return to design " + variant)
	desk.free()
	var view: Node3D = View.new()
	host.add_child(view)
	var start := Vector3(18, -2.75, -2)
	check(view.sync({"flying":false}, start, Basis.IDENTITY) == start and not view.visible and view.planet == null, "on the ground nothing is moved, drawn or built")
	var turn := Basis(Vector3.UP, 0.9)
	var last: Vector3 = view.sync(info(0.0), start, turn)
	check(last.is_equal_approx(start), "the flight starts where the wreck stands")
	var level := turn*Vector3.FORWARD
	var watched := 0.0
	var at := 0.0
	var worst_turn := 0.0
	var worst_step := 0.0
	var look: Basis = view.gaze(level, last)
	var in_view := true
	while at < 262.0:
		var step := 0.05*View.rate(at, 240.0)
		at += step
		watched += 0.05
		var place: Vector3 = view.sync(info(at), start, turn)
		worst_step = maxf(worst_step, place.distance_to(last)/step)
		check(place.y >= last.y - 1e-4, "it never sinks") if place.y < last.y - 1e-4 else null
		last = place
		var now: Basis = view.gaze(level, place)
		worst_turn = maxf(worst_turn, rad_to_deg(look.get_rotation_quaternion().angle_to(now.get_rotation_quaternion()))/0.05)
		look = now
		if View.farewell(at) <= 0.0:
			var dip := acos(View.RADIUS/(View.RADIUS + maxf(place.y - start.y, 0.0)))
			var to_horizon := rad_to_deg(asin(clampf(-now.z.y, -1.0, 1.0)))  # how far the eye looks up
			in_view = in_view and absf(to_horizon + rad_to_deg(dip)) < 20.0
	check(worst_step < 115.0, "no jump along the way: %.0f m/s" % worst_step)
	check(worst_turn < 45.0, "the eye never whips round: %.0f degrees a second" % worst_turn)
	check(in_view, "the horizon stays in the picture")
	check(watched > 60.0 and watched < 130.0, "about a minute and a half to watch: %.0f s" % watched)
	check(absf(last.distance_to(start) + view.run.length() - Vector2(104.0*240.0/2.0, 2000.0).length() - 104.0*(at - 240.0)) < 5.0, "it coasts on once the engine stops")
	# Hours later the ground has gone round many times below, and nothing is drawn so far out
	# that the hull and the eye shake against each other.
	var later: Vector3 = view.sync(info(400000.0), start, turn)
	check(later.is_equal_approx(view.sync(info(300.0), start, turn)) and later.length() < 20000.0, "the ship is drawn close to where it left: %.0f m out" % later.length())
	view.sync(info(400000.0), start, turn)
	check(view.run.length() < TAU*(View.RADIUS + 2000.0) and view.run.length() > 1000.0 and absf(view.run.normalized().dot(Vector2(level.x, level.z))) > 0.999, "and the ground passes below it instead: %.0f m" % view.run.length())
	check((view.planet.material_override.get_shader_parameter("run") as Vector2).is_equal_approx(view.run), "as the picture shows")
	check((last - start).normalized().dot(level) > 0.9, "it flies the way it faces")
	for left_at in [-85.0, 0.0, 80.0]:
		check(Recovery.light_to_launch(int((600.0 + left_at)*1e6)) and VisualQuality.daylight(View.sun_time(600.0 + left_at, 500.0)) > 0.3, "there is light to the end, leaving at %.0f" % left_at)
	check(not Recovery.light_to_launch(int(300e6)) and not Recovery.light_to_launch(int(480e6)) and not Recovery.light_to_launch(int(140e6)), "no launch into the night")
	check(View.space(0.0) == 0.0 and View.space(2000.0) == 1.0, "the sky goes from dusty to black")
	view.saved = "somewhere"
	view.sync(info(250.0), start, turn)
	view.ending(info(250.0), host)
	check(view.card != null and not view.asking(), "reaching orbit is not the end")
	view.show_card()
	check(view.asking() and view.words.text.contains("controls are yours"), "the log is there when asked for")
	view.stay.pressed.emit()
	var found := info(255.0)
	found["found"] = true
	view.ending(found, host)
	check(not view.asking(), "first there is time to look at it")
	view.sync(info(261.0), start, turn)
	found["still"] = false
	view.ending(found, host)
	check(not view.asking(), "and to stop")
	found["still"] = true
	view.ending(found, host)
	check(view.card != null and view.card.visible and view.stay.has_focus() and view.words.text.contains("271 kg"), "reaching the stern says what was done")
	view.stay.pressed.emit()
	check(not view.card.visible, "staying puts the card away")
	view.ending(found, host)
	check(not view.card.visible, "and it stays away")
	view.show_card()
	check(view.card.visible, "until it is asked for again")
	view.stay.pressed.emit()
	view.ending(found, host)
	check(not view.card.visible, "staying puts the card away for good")
	view.show_card()
	for down in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_SPACE
		key.pressed = down
		root.push_input(key)
	check(not host.returned and not view.asking(), "Space dismisses the log without restoring the surface")
	check(view.card.find_children("*", "Button", true, false).size() == 1, "the only milestone action is continue")
	check(view.sync({"flying":false}, start, Basis.IDENTITY) == start and not view.visible, "after that the basin is as it was")
	print("DEPARTURE_VIEW checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
