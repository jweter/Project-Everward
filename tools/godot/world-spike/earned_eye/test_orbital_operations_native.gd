extends SceneTree
const OpsLink = preload("res://earned_eye/operations_link.gd")
## OPS-01 integration: actual awakened game, native save fixtures and Fleet screen.
## The overview itself must not change native state.
var checks := 0
var failures := 0
var eye: Node

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("ORBITAL_OPS_NATIVE_FAIL ", why)

func row(model: Dictionary, id: String) -> Dictionary:
	for item in model.get("assets", []):
		if item["id"] == id:
			return item
	return {}

func load_fixture(name: String) -> bool:
	var sim = eye.sim
	if not sim.load_json(FileAccess.get_file_as_string("res://earned_eye/" + name)):
		check(false, "load " + name)
		return false
	eye.departure_view.resumed = true
	eye.route_optical_power(true)
	eye.terminal.menu.hide()
	for i in range(30):
		eye.step(0.1)
		eye.sync_hull()
	eye.terminal.menu.show()
	eye.terminal.show_module("Workers")
	eye.terminal.workers.refresh()
	return true

func run() -> void:
	root.size = Vector2i(1280, 720)
	var scene: PackedScene = load("res://earned_eye/awakening.tscn")
	if scene == null:
		check(false, "awakening scene unavailable")
		quit(1)
		return
	eye = scene.instantiate()
	eye.running = false
	root.add_child(eye)
	var sim = eye.sim
	eye.terminal.show_module("Workers")
	var workers = eye.terminal.workers
	workers.refresh()
	var ops = workers.operations
	check(not ops.visible, "no orbital registry on the surface")
	if load_fixture("dock_save.json"):
		check(ops.is_visible_in_tree(), "Fleet page mounts real orbital operations panel")
		var dock: Dictionary = sim.get_dock()
		var dock_row := row(ops.model,"dock")
		check(dock.get("done",false) and not dock_row.is_empty(), "completed real dock is in registry")
		check(dock_row.get("detail","").contains("%.1f kg / %.1f kg" % [float(dock["store_gas_kg"]),float(dock["store_gas_max_kg"])]), "registry uses native dock gas/capacity")
		check(row(ops.model,"hauler").is_empty() == sim.get_hauler().is_empty(), "hauler presence matches native")
		var before: String = sim.save_json()
		ops.filter.select(2)
		ops.filter.item_selected.emit(2)
		ops.controls.pressed.emit()
		workers.refresh()
		check(not before.is_empty() and sim.save_json() == before, "filter, jump to controls and refresh do not mutate saved state")
		var original_priority: String = sim.get_works()["order"]
		var next_priority := "ice" if original_priority != "ice" else "iron"
		var receipt := OpsLink.execute_local_mining(sim, next_priority)
		check(receipt.get("state") == "accepted", "local command receives native acceptance")
		check(sim.get_works()["order"] == next_priority, "local command updates native priority")
		var after_order: String = sim.save_json()
		check(OpsLink.execute_local_mining(sim, "invalid").get("state") == "refused", "unsupported local order refused")
		check(sim.save_json() == after_order, "refused order preserves native state")
		OpsLink.execute_local_mining(sim, original_priority)
	if load_fixture("freight_save.json"):
		ops.filter.select(0)
		ops.filter.item_selected.emit(0)
		var w: Dictionary = sim.get_works()
		check(w["probes"].size() > 0, "freight fixture contains real survey probes")
		check(row(ops.model,"survey:0").get("title","") == "Survey probe 1", "native survey slots appear in registry")
		check(ops.model.get("tick") == sim.get_tick(), "registry tick matches simulator")
		# Existing native path from test_voyage.gd; bounded ticks, no invented stock.
		sim.keep_station(true)
		var begun := false
		for i in range(6000):
			if sim.make_at_dock("freighter"):
				begun = true
				break
			sim.advance_ticks(20000000)
		check(begun, "native stock funds a freighter")
		if begun:
			for i in range(6000):
				if not sim.get_works()["freighters"].is_empty():
					break
				sim.advance_ticks(20000000)
			var built: bool = not sim.get_works()["freighters"].is_empty()
			check(built, "native fabrication completes")
			if built:
				workers.refresh()
				check(row(ops.model,"freighter:0").get("state","") == "Idle", "built resting freighter appears without a fake order")
				var at: int = ops.displayed_ids.find("freighter:0")
				check(at >= 0, "selectable freight slot")
				if at >= 0:
					ops.picker.select(at)
					ops.picker.item_selected.emit(at)
				check(sim.order_freight(0, 3), "existing native freight order accepted")
				sim.advance_ticks(20000000)
				workers.refresh()
				var freighter := row(ops.model,"freighter:0")
				check(ops.selected_id == "freighter:0" and "Iron splinter" in freighter.get("detail",""), "selection follows real updated route")
				var f: Dictionary = sim.get_works()["freighters"][0]
				check(f["leg"] == "home" or freighter.get("state","") == "Working", "moving freight status follows native phase")
				var saved: String = sim.save_json()
				check(not saved.is_empty() and sim.load_json(saved) and sim.save_json() == saved, "native state round-trips after actual order")
				workers.refresh()
				check(ops.selected_id == "freighter:0" and row(ops.model,"freighter:0") == freighter, "registry reprojects same slot and data from restored save")
	eye.queue_free()
	await process_frame
	print("ORBITAL_OPS_NATIVE_", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
