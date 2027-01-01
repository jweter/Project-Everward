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
		check(ops.model.has("communications") and ops.model.has("logistics"), "integrated fleet projection retains link and logistics evidence")
		check(ops.communications.text.contains("Local controls remain available"), "communications uncertainty preserves local controls")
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
		var link_original_priority: String = sim.get_works()["order"]
		var next_priority := "ice" if link_original_priority != "ice" else "iron"
		var receipt := OpsLink.execute_local_mining(sim, next_priority)
		check(receipt.get("state") == "accepted", "local command receives native acceptance")
		check(sim.get_works()["order"] == next_priority, "local command updates native priority")
		var after_order: String = sim.save_json()
		check(OpsLink.execute_local_mining(sim, "invalid").get("state") == "refused", "unsupported local order refused")
		check(sim.save_json() == after_order, "refused order preserves native state")
		OpsLink.execute_local_mining(sim, link_original_priority)
		var factory_state: Dictionary = sim.get_works().get("factory", {})
		if not factory_state.get("built", false):
			var no_factory: String = sim.save_json()
			check(workers.command_factory(sim, true) == "Build the factory hall first.", "unbuilt factory refuses automation")
			check(sim.save_json() == no_factory, "unbuilt factory order preserves state")
			workers.command_production(sim, "digger", -1, 1)
			check(sim.save_json() == no_factory, "unbuilt factory production target preserves state")
		else:
			var original_factory: bool = factory_state["working"]
			workers.command_factory(sim, not original_factory)
			check(bool(sim.get_works()["factory"]["working"]) != original_factory, "factory command reaches native state")
			var factory_saved: String = sim.save_json()
			workers.command_factory(sim, not original_factory)
			check(sim.save_json() == factory_saved, "duplicate factory order preserves state")
			workers.command_factory(sim, original_factory)
			var original_count: int = int(sim.get_works()["factory"]["diggers"])
			var desired := 1 if original_count == 0 else 0
			workers.command_production(sim, "digger", -1, desired)
			check(int(sim.get_works()["factory"]["diggers"]) == desired, "native desired digger count updated")
			var production_saved: String = sim.save_json()
			workers.command_production(sim, "digger", -1, desired)
			workers.command_production(sim, "digger", -1, 99)
			check(sim.save_json() == production_saved, "duplicate and invalid production targets preserve state")
			check(sim.load_json(production_saved) and int(sim.get_works()["factory"]["diggers"]) == desired, "production target survives native reload")
			workers.command_production(sim, "digger", -1, original_count)
			workers.refresh()
		# OPS-02 mining commands use the completed dock's native standing order.
		ops.filter.select(0)
		ops.filter.item_selected.emit(0)
		var dock_index: int = ops.displayed_ids.find("dock")
		check(dock_index >= 0, "dock mining controls accessible")
		if dock_index >= 0:
			ops.picker.select(dock_index)
			ops.picker.item_selected.emit(dock_index)
			var original_priority: String = sim.get_works()["order"]
			for priority in ["ice", "iron", "both"]:
				var button: Button = ops.mining_buttons[priority]
				check(button.visible, "mining priority visible: " + priority)
				if not button.disabled:
					button.pressed.emit()
				check(String(sim.get_works()["order"]) == priority, "native mining priority: " + priority)
				check(button.disabled, "current mining priority disabled")
				var mining_saved: String = sim.save_json()
				workers.command_mining(sim, priority)
				workers.command_mining(sim, "unsupported")
				check(sim.save_json() == mining_saved, "duplicate and unsupported mining orders preserve state")
			workers.command_mining(sim, original_priority)
			workers.refresh()
	if load_fixture("freight_save.json"):
		ops.filter.select(0)
		ops.filter.item_selected.emit(0)
		var w: Dictionary = sim.get_works()
		check(w["probes"].size() > 0, "freight fixture contains real survey probes")
		check(row(ops.model,"survey:0").get("title","") == "Survey probe 1", "native survey slots appear in registry")
		check(ops.model.get("tick") == sim.get_tick(), "registry tick matches simulator")
		var survey_index: int = ops.displayed_ids.find("survey:0")
		check(survey_index >= 0, "survey fleet command accessible")
		if survey_index >= 0:
			ops.picker.select(survey_index)
			ops.picker.item_selected.emit(survey_index)
			check(ops.survey_start.visible and ops.survey_pause.visible, "survey commands are visible")
			var initial: bool = sim.get_works()["surveying"]
			if initial:
				ops.survey_pause.pressed.emit()
				check(not sim.get_works()["surveying"], "pause reaches native survey fleet")
				var paused: String = sim.save_json()
				workers.command_survey(sim, false)
				check(sim.save_json() == paused, "duplicate pause preserves native state")
			if not sim.get_works()["all_seen"]:
				ops.survey_start.pressed.emit()
				check(sim.get_works()["surveying"], "start reaches native survey fleet")
			workers.command_survey(sim, initial)
			workers.refresh()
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
				# OPS-02: actual dashboard command, duplicate and invalid slot guards.
				check(ops.rest.visible, "selected freighter exposes rest command")
				ops.rest.pressed.emit()
				check(int(sim.get_works()["freighters"][0]["bound"]) == -1, "dashboard rest reaches native slot")
				check(ops.command_result.text.contains("accepted"), "native result visible beside command")
				var rested: String = sim.save_json()
				ops.rest.pressed.emit()
				check(sim.save_json() == rested, "duplicate rest leaves native save unchanged")
				check(ops.command_result.text.contains("accepted"), "disabled command does not overwrite receipt")
				workers.rest_freighter(sim, "freighter:999")
				workers.rest_freighter(sim, "survey:0")
				check(sim.save_json() == rested, "invalid asset commands leave native save unchanged")
				check(ops.rest.disabled, "rest disabled after accepted rest order")
				var destination_index: int = ops.destination_picker.get_item_index(3)
				check(destination_index >= 0, "surveyed destination appears in command picker")
				if destination_index >= 0:
					ops.destination_picker.select(destination_index)
					ops.destination_picker.item_selected.emit(destination_index)
					check(not ops.assign_route.disabled, "new route is actionable")
					ops.assign_route.pressed.emit()
					check(int(sim.get_works()["freighters"][0]["bound"]) == 3, "dashboard route reaches native slot")
					check(ops.assign_route.disabled, "duplicate route disabled")
					var routed: String = sim.save_json()
					workers.command_freighter(sim, "freighter:0", 3)
					workers.command_freighter(sim, "freighter:0", 999)
					workers.command_freighter(sim, "freighter:0", -2)
					check(sim.save_json() == routed, "duplicate and invalid destinations preserve native state")
					check(sim.load_json(routed) and int(sim.get_works()["freighters"][0]["bound"]) == 3, "dashboard route survives native reload")
	eye.queue_free()
	await process_frame
	print("ORBITAL_OPS_NATIVE_", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
