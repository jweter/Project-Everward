extends SceneTree
## Furnace tender Mk I through the real scene and the real Recovery panel: F
## builds it beside a baking furnace, it goes to work by itself, keeps going
## while the wreck is away, and F brings its gas on board. Only the rock on
## board, the charge and the wreck's place are fixtures.
const Scene = preload("res://earned_eye/awakening.tscn")
const CrashSite = preload("res://earned_eye/crash_site.gd")
const Grit = preload("res://earned_eye/grit.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FURNACE_TENDER_FAIL ", label)

func run_until(eye: Node, done: Callable, seconds: float) -> bool:
	var elapsed := 0.0
	while elapsed < seconds:
		if done.call():
			return true
		eye.step(0.05)
		elapsed += 0.05
	return done.call()

func press(eye: Node, code: int) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.pressed = true
	eye._unhandled_key_input(key)

func placed(eye: Node, x: float, y: float, yaw: float, rock_kg: float) -> bool:
	# The native parser keeps every digit; Godot's own would not.
	return eye.sim.load_json(edit(eye.sim.save_json(), x, y, yaw, rock_kg))

func edit(text: String, x: float, y: float, yaw: float, rock_kg: float) -> String:
	var save: Dictionary = JSON.parse_string(text)
	var probe: Dictionary = save["probes"][0]
	var body: Dictionary = probe["probe"]
	body["position_m"] = {"x":x, "y":y, "z":-2.75}
	body["attitude_degrees"] = {"yaw":yaw, "pitch":0.0, "roll":0.0}
	body["stored_energy_j"] = 110000.0
	for d in probe["world_deposits"]:
		if d["body_id"] == CrashSite.FLOOR["id"]:
			d["remaining_kg"] -= rock_kg
			d["extracted_kg"] += rock_kg
	var key := "bulk:"+String(CrashSite.FLOOR["id"])
	if rock_kg > 0.0:
		body["material_inventory_kg"][key] = float(body["material_inventory_kg"].get(key, 0.0)) + rock_kg
		body["storage_used_kg"] += rock_kg
	return JSON.stringify(save, "", true, true)

func wake(eye: Node) -> void:
	eye.set_survival_circuit(2, true)
	eye.step(0.05)
	eye.route_optical_power(true)
	eye.terminal.menu.hide()
	eye._refresh()

# A synthetic Recovery panel isolates dispatch/refusal feedback from the native
# route solver. The real scene below continues to verify native movement and gas.
class TenderDispatchSim extends RefCounted:
	var rocks: Array = []
	var accept := false
	var attempts := 0
	func get_tender_rocks() -> Array:
		return rocks
	func send_tender(_rock: String) -> bool:
		attempts += 1
		return accept

class TenderDispatchHost extends Node:
	var sim := TenderDispatchSim.new()

class TenderDispatchPanel extends "res://earned_eye/recovery_panel.gd":
	func tender_info() -> Dictionary:
		return {"built":true,"working":false,"status":"idle","range_m":45.0,
			"battery_j":1000.0,"battery_max_j":14000.0,"cargo_kg":0.0,
			"cargo_max_kg":3.0,"jar_kg":0.0,"jar_max_kg":4.0}
	func furnace_info() -> Dictionary:
		return {}
	func refresh() -> void:
		refresh_tender()

func check_tender_recovery() -> void:
	var panel := TenderDispatchPanel.new()
	var mock_host := TenderDispatchHost.new()
	panel.host = mock_host
	panel.add_child(mock_host)
	panel.furnace_button = Button.new()
	panel.tender_button = Button.new()
	panel.tender_rock_button = Button.new()
	panel.tender_status = Label.new()
	for control in [panel.furnace_button,panel.tender_button,panel.tender_rock_button,panel.tender_status]:
		panel.add_child(control)
	panel.refresh_tender()
	check(panel.tender_button.disabled, "empty native candidate list is disabled")
	check(panel.tender_status.text.contains("Survey a crag within 45 m") and panel.tender_status.text.contains("load the furnace manually"), "no-crag recovery is visible without a tooltip")
	check(panel.tender_status.text.contains(panel.tender_button.tooltip_text), "visible and tooltip recovery agree")
	panel.message = "stale successful dispatch"
	panel.order_tender()
	check(panel.message.contains("No eligible crag") and mock_host.sim.attempts == 0, "empty list replaces stale feedback without sending")
	mock_host.sim.rocks = [CrashSite.FLOOR["id"]]
	panel.refresh_tender()
	check(not panel.tender_button.disabled and panel.tender_button.tooltip_text.is_empty() and not panel.tender_status.text.contains("No eligible crag"), "eligible crag clears obsolete blocker")
	panel.order_tender()
	check(panel.message.contains("could not start work") and panel.message.contains("retry") and mock_host.sim.attempts == 1, "native rejection gives actionable feedback, not stale success")
	mock_host.sim.accept = true
	panel.order_tender()
	check(panel.message.contains("The tender works") and mock_host.sim.attempts == 2, "accepted dispatch preserves success feedback")
	panel.free()

func run() -> void:
	check_tender_recovery()
	var eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	# One press at a time, as on the long road: the chained presses are in test_short_road.gd.
	eye.terminal.workshop_first = true
	var panel = eye.terminal.recovery
	check(eye.route_optical_power(true), "optics on")
	eye.terminal.menu.hide()
	check(eye.sim.get_tender(0).is_empty() and not eye.furnace_tender.visible, "no furnace, no tender")
	check(placed(eye, 14.0, 22.0, 30.0, 20.0), "stand on the basin floor with 20 kg")
	eye._refresh()
	press(eye, KEY_F)
	check(run_until(eye, func(): return bool(eye.sim.get_furnace(0)["built"]) and panel.state == "idle", 300.0), "furnace built: "+panel.message)
	press(eye, KEY_F)
	check(run_until(eye, func(): return eye.sim.get_furnace(0).has("load") and panel.state == "idle", 120.0), "furnace loaded: "+panel.message)
	eye._refresh()
	panel.refresh()
	check(panel.tender_status.text.contains("bring 3 kg") and not panel.tender_button.visible, "the panel explains the tender: "+panel.tender_status.text)
	check(panel.basin_prompt() == "F: build a furnace tender", "with 3 kg left the view offers it: "+panel.basin_prompt())
	press(eye, KEY_F)
	check(run_until(eye, func(): return String(eye.sim.get_outcrop_job().get("kind","")) == "furnace_tender", 120.0), "the arm starts on it: "+panel.message)
	for i in range(800):
		eye.step(0.05)
	eye._refresh()
	check(eye.furnace_tender.visible and eye.furnace_tender.jar.visible and not eye.furnace_tender.parts[-1].visible, "it goes together piece by piece")
	check(run_until(eye, func(): return bool(eye.sim.get_tender(0)["built"]) and panel.state == "idle", 120.0), "built: "+panel.message)
	var bot: Dictionary = eye.sim.get_tender(0)
	check(bot["working"] and bot["rock"] == CrashSite.FLOOR["id"], "it goes to work on the rock in the hearth: "+panel.message)
	eye._refresh()
	panel.refresh()
	check(eye.furnace_tender.parts.all(func(p): return p.visible), "drawn complete")
	check(panel.tender_button.text == "Call the tender home" and panel.tender_status.text.contains("Gas in the jar: 0.00 of 4 kg"), "the panel follows it: "+panel.tender_status.text)
	check(eye.checkpoint_world_matches(eye.sim), "a checkpoint with a tender validates")
	var kept: String = eye.capture_opening_checkpoint()
	check(not kept.is_empty() and eye.restore_opening_checkpoint(kept) and eye.sim.get_tender(0)["working"], "it survives saving and loading")
	panel.order_tender()
	check(not eye.sim.get_tender(0)["working"], "the button calls it home")
	panel.refresh()
	check(panel.tender_button.text == "Send the tender to outcrop E", "and offers to send it out: "+panel.tender_button.text)
	panel.order_tender()
	check(eye.sim.get_tender(0)["working"], "sent out again")
	# The wreck leaves. Nobody helps it from here on.
	check(placed(eye, -10.0, 30.0, 0.0, 0.0), "drive away")
	eye.hibernate()
	var seen := {}
	var rolled_before: float = eye.furnace_tender.rolled[0]
	for i in range(3600):
		eye.sim.advance_ticks(2000000)
		seen[eye.sim.get_tender(0)["state"]] = true
		if float(eye.sim.get_tender(0)["jar_kg"]) > 1.2 and eye.sim.get_tender(0)["state"] == "to_rock":
			break
	bot = eye.sim.get_tender(0)
	check(seen.size() == 5, "it drives, chisels, comes home and serves: "+str(seen.keys()))
	check(float(bot["jar_kg"]) > 1.2 and int(eye.sim.get_furnace(0)["loads_done"]) >= 2, "loads go through with nobody there: %.2f kg" % float(bot["jar_kg"]))
	for i in range(300):
		if float(eye.survival_energy()["irradiance_w_m2"]) > 700.0:
			break
		eye.sim.advance_ticks(2000000)
	wake(eye)
	for i in range(1200):
		if eye.sim.get_tender(0)["state"] == "to_rock":
			break
		eye.step(0.5)
	eye.furnace_tender.placed = false
	for i in range(40):
		eye.step(0.05)
		eye._refresh()
	eye.markers.refresh()
	check(eye.markers.marks.any(func(m): return m["name"] == "TENDER" and not String(m["tag"]).is_empty()), "out on its round it has a mark of its own")
	var native: PackedFloat64Array = eye.sim.get_tender(0)["position"]
	check(eye.furnace_tender.bot.position.distance_to(Vector3(native[1], -3.75, -native[0])) < 0.001, "it is drawn where native has it")
	check(eye.furnace_tender.rolled[0] != rolled_before, "its tracks turn as it drives")
	var road: int = eye.furnace_tender.marks.laid.size()
	check(road > 8 and road <= 230, "its belts print the dust: %d pieces" % road)
	var prints = eye.hull_detail.marks
	prints.clear()
	var from := Transform3D(Basis(), Vector3(30, -3.75, -30))
	for i in range(41):
		prints.follow(from.translated(Vector3(0, 0, -0.1*i)), true)
	var once: int = prints.laid.size()
	for i in range(41):
		prints.follow(from.translated(Vector3(0, 0, -4.0 + 0.1*i)), true)
	check(once == 12 and prints.laid.size() <= once + 4, "4 m of driving prints both belts, and backing over it does not print twice: %d, %d" % [once, prints.laid.size()])
	var under_belt := 0
	for list in eye.crash_ground.stones:
		for stone: Transform3D in list:
			if stone.origin.z < -30.0 and stone.origin.z > -33.9 and absf(stone.origin.x - 29.5) < 0.12 and stone.origin.y > -3.75 and stone.basis.x.length() < 0.3:
				under_belt += 1
	check(under_belt == 0 and not eye.crash_ground.pressed.is_empty() and not eye.crash_ground._sunk.is_empty(), "loose stones under a belt are pressed in: %d" % eye.crash_ground._sunk.size())
	prints.follow(from.translated(Vector3(9, 0, 0)), true)
	check(prints.laid.is_empty() and eye.crash_ground.pressed.is_empty(), "another place starts on clean dust")
	check(placed(eye, 14.0, 22.0, 30.0, 0.0), "back beside the furnace")
	eye._refresh()
	var way: PackedFloat64Array = eye.sim.get_tender(0)["route"]
	var blocked := 0
	for list in eye.crash_ground.stones:
		for stone: Transform3D in list:
			var size := stone.basis.x.length()
			var near := Geometry2D.get_closest_point_to_segment(Vector2(stone.origin.x, stone.origin.z), Vector2(way[3], -way[2]), Vector2(way[5], -way[4]))
			if size > 0.025 and near.distance_to(Vector2(stone.origin.x, stone.origin.z)) < 0.2 + size:
				blocked += 1
	check(blocked == 0 and (eye.crash_ground.scatter.is_empty() or not eye.crash_ground._lane.is_empty()), "no loose stone lies on its way: %d of %d moved" % [blocked, eye.crash_ground._lane.size()])
	var under := 0
	for tx in range(12, 15):
		for tz in range(-8, -4):
			for pebble in Grit.layout(Vector2i(tx, tz), 400, eye.crash_ground.grit.patches, eye.crash_ground.grit.clear, eye.crash_ground.ground_y):
				under += int(pebble.basis.x.length() > 0.025 and not eye.crash_ground.off_lane(pebble.origin, 0.0))
	check(under == 0 and not eye.crash_ground.off_lane(Vector3(way[5], 0, -way[4]), 0.0), "nor any pebble laid round the eye: %d" % under)
	var pebbles: Node3D = eye.crash_ground.grit
	pebbles.follow(eye.camera.global_position)
	check(pebbles.triangles() < 8000000, "the pebble field stays affordable: %d triangles" % pebbles.triangles())
	eye.markers.refresh()
	check(eye.markers.marks.any(func(m): return m["name"] == "FURNACE" and String(m["tag"]).contains("ready")), "the furnace's mark says gas is ready")
	var jar: float = eye.sim.get_tender(0)["jar_kg"]
	check(panel.basin_prompt().begins_with("F: collect"), "the view says what to do: "+panel.basin_prompt())
	press(eye, KEY_F)
	check(run_until(eye, func(): return float(eye.sim.get_tender(0)["jar_kg"]) == 0.0 and panel.state == "idle", 180.0), "collected: "+panel.message)
	check(panel.message.contains("from the tender's jar") and jar > 1.2, "the gas is on board: "+panel.message)
	check(eye.sim.get_tender(0)["working"], "and it carries on")
	print("FURNACE_TENDER_GODOT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
