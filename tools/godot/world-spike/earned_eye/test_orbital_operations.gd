extends SceneTree
## Standalone projection + real Control interactions; native integration is separate.
const Model = preload("res://earned_eye/orbital_operations_model.gd")
const OpsPanel = preload("res://earned_eye/orbital_operations.gd")
var checks := 0
var failures := 0
var control_card := ""

class ReadOnlySim extends RefCounted:
	var data: Dictionary
	var reads := 0
	func _init(snapshot: Dictionary):
		data = snapshot
	func get_departure() -> Dictionary:
		reads += 1
		return data.get("departure", {})
	func get_flight() -> Dictionary:
		reads += 1
		return data.get("flight", {})
	func get_dock() -> Dictionary:
		reads += 1
		return data.get("dock", {})
	func get_works() -> Dictionary:
		reads += 1
		return data.get("works", {})
	func get_hauler() -> Dictionary:
		reads += 1
		return data.get("hauler", {})
	func get_voyage() -> Dictionary:
		reads += 1
		return data.get("voyage", {})
	func get_legacy() -> Dictionary:
		reads += 1
		return data.get("legacy", {})
	func get_tick() -> int:
		reads += 1
		return data.get("tick", 1)

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("ORBITAL_OPS_FAIL ", why)

func row(model: Dictionary, id: String) -> Dictionary:
	for item in model.get("assets", []):
		if item["id"] == id:
			return item
	return {}

func fixture() -> Dictionary:
	return {
		"departure":{"in_orbit":true}, "tick":123,
		"flight":{"gas_kg":125.0, "tank_kg":400.0},
		"dock":{"done":true, "builder":true, "pieces":8, "pieces_all":8, "store_gas_kg":10.0, "store_gas_max_kg":400.0, "store_iron_kg":30.0, "store_iron_max_kg":600.0, "beside":true},
		"works":{"heavy_kg":7.0, "dig_kgps":0.2, "order":"iron", "fuel_kg":20.0, "surveying":true, "all_seen":false,
			"making":"silo", "make_share":0.5,
			"bodies":[{"id":"ahead","seen":false}, {"id":"low","seen":true}, {"id":"high","seen":true}],
			"fleet":[{"seam":"iron"}], "probes":[{"at":-1,"to":0,"left_s":600.0},{"at":1,"to":-1,"left_s":0.0}],
			"freighters":[{"leg":"home","bound":2,"body":-1},{"leg":"back","bound":-1,"body":1,"home_in_s":60.0},{"leg":"home","bound":-1,"body":-1}],
			"factory":{"built":true,"working":true,"missing":"digger","waits_for":"Need iron","silos_built":1}},
		"hauler":{"ordered":true,"state":"up","gas_kg":1.0,"tank_kg":4.0,"hold_kg":15.0,"hold_max_kg":60.0,"cargo":"rock","trips":3},
		"voyage":{"home":true,"under_way":false}, "legacy":{"digs":false,"gas_kg":9.0}
	}

func run() -> void:
	var sim := ReadOnlySim.new({"departure":{"in_orbit":false}})
	check(Model.capture(sim).is_empty() and sim.reads == 1, "surface does not read or expose orbital assets")
	check(Model.capture(null).is_empty(), "absent simulator safe")
	var early := Model.project({"departure":{"in_orbit":true,"gas_on_board_kg":10.0}})
	check(early["assets"].size() == 1 and row(early,"probe")["state"] == "Unknown", "first orbit does not invent dock or operational flight telemetry")
	check("No completed dock" in early["overview"], "not-yet-built dock clearly absent")
	var print_only := Model.project({"departure":{"in_orbit":true},"dock":{"working":true,"builder":false,"print_share":0.3,"pieces":0,"pieces_all":8}})
	check(row(print_only,"dock").is_empty() and "30%" in row(print_only,"builder")["detail"], "builder printing is not a built station")
	var partial := Model.project({"departure":{"in_orbit":true},"dock":{"working":true,"builder":true,"pieces":2,"pieces_all":8,"blocker":"Need iron"}})
	check(row(partial,"dock")["state"] == "Attention" and "Need iron" in row(partial,"dock")["detail"], "construction blockage visible even with order active")
	check(not "Dock gas" in row(partial,"dock")["detail"], "unfinished dock does not claim stores")
	var data := fixture()
	sim = ReadOnlySim.new(data)
	var before := var_to_str(data)
	var projected := Model.capture(sim)
	check(sim.reads == 8 and var_to_str(data) == before, "capture only native reads; leaves source immutable")
	check(projected["tick"] == 123 and projected["assets"].size() == 12, "real present asset slots only")
	check("125.0 kg / 400.0 kg" in row(projected,"probe")["detail"], "vessel fuel separate")
	check("Beside the dock" in row(projected,"probe")["location"], "current ship location")
	check("10.0 kg / 400.0 kg" in row(projected,"dock")["detail"] and "30.0 kg / 600.0 kg" in row(projected,"dock")["detail"], "exact dock mass and capacity, not pooled")
	check("50%" in row(projected,"dock")["detail"], "native manufacturing share")
	check(row(projected,"builder")["state"] == "Idle" and row(projected,"builder")["controls"] == "", "completed builder not confused with active construction")
	check(row(projected,"factory")["state"] == "Attention" and "Need iron" in row(projected,"factory")["detail"], "native factory wait")
	check("Iron first" in row(projected,"digger:0")["detail"], "digger order uses actual source")
	check(row(projected,"survey:0")["location"] == "En route to Unsurveyed target 1" and not "Snow heap" in var_to_str(projected), "no unearned target names")
	check(row(projected,"survey:1")["location"] == "Bare stone", "surveyed place known")
	check(row(projected,"freighter:0")["state"] == "Attention" and "20.0 kg" in row(projected,"freighter:0")["detail"], "fuel shortage grounded in native wait")
	check(row(projected,"freighter:1")["location"] == "Returning from Bare stone" and "Rest at dock" in row(projected,"freighter:1")["detail"], "current leg distinct from standing order")
	check(row(projected,"freighter:2")["state"] == "Idle", "rest not a blocker")
	check("Cargo amount not reported" in row(projected,"freighter:1")["detail"], "no fictional per-freighter cargo")
	check("15.0 kg / 60.0 kg" in row(projected,"hauler")["detail"], "native hauler cargo")
	check(row(projected,"other-body")["state"] == "Idle", "unoccupied body distinct")
	data["dock"]["store_gas_kg"] = 20.0
	data["voyage"] = {"home":false,"under_way":true,"to":2,"left_s":900,"stranded":true,"relief_s":30}
	var later := Model.capture(sim)
	check(row(later,"freighter:0")["state"] == "Operational", "refuel clears projected blocker")
	check(row(later,"probe")["state"] == "Attention" and "En route to Great rock" == row(later,"probe")["location"] and "Relief" in row(later,"probe")["detail"].capitalize(), "voyage and relief reflect current state")
	root.size = Vector2i(800, 600)
	var panel := OpsPanel.new()
	root.add_child(panel)
	panel.size.x = 520
	panel.controls_requested.connect(func(card): control_card = card)
	panel.present(projected)
	await process_frame
	check(panel.visible and panel.picker.item_count == projected["assets"].size(), "UI displays all actual asset slots")
	check(panel.observed.text.contains("123") and panel.observed.text.contains("not reported"), "snapshot tick and unknown link explicit")
	var freight_index := panel.displayed_ids.find("freighter:1")
	panel.picker.select(freight_index)
	panel.picker.item_selected.emit(freight_index)
	check(panel.selected_id == "freighter:1" and "Returning from Bare stone" in panel.detail.text, "player can select current freighter")
	panel.controls.pressed.emit()
	check(control_card == "works", "selection navigates to existing order card only")
	panel.present(later)
	check(panel.selected_id == "freighter:1", "native refresh preserves slot selection")
	panel.filter.select(1)
	panel.filter.item_selected.emit(1)
	check(panel.displayed_ids == ["probe","factory"], "attention filter respects updated fuel and voyage")
	check(panel.selected_id == "probe" and not panel.controls.visible, "no order link for current ship")
	panel.filter.select(2)
	panel.filter.item_selected.emit(2)
	check(panel.displayed_ids == ["dock","factory"], "station filter")
	panel.present(early)
	check(panel.displayed_ids.is_empty() and panel.empty.visible and panel.picker.disabled and panel.detail.text.is_empty(), "empty filter clears old detail")
	panel.present({})
	check(not panel.visible and panel.selected_id == "" and panel.picker.item_count == 0, "surface reset removes stale orbital details")
	panel.present(projected)
	check(panel.filter.selected == 0 and panel.selected_id == "probe", "return to orbit starts with fresh registry")
	check(panel.get_combined_minimum_size().x <= 520.0, "overview fits bounded content width")
	var requests: Array[String] = []
	panel.rest_requested.connect(func(id): requests.append(id))
	var freight_at := panel.displayed_ids.find("freighter:0")
	panel.picker.select(freight_at)
	panel.picker.item_selected.emit(freight_at)
	check(panel.rest.visible and panel.rest.disabled, "active factory blocks manual freight")
	panel.rest.pressed.emit()
	check(requests.is_empty(), "disabled rest signal cannot issue command")
	var manual := projected.duplicate(true)
	for asset in manual["assets"]:
		if asset["id"] == "freighter:0":
			asset["command_blocker"] = ""
	panel.present(manual)
	check(not panel.rest.disabled, "manual freight available after authority released")
	panel.rest.pressed.emit()
	check(requests == ["freighter:0"], "rest signal targets selected slot")
	panel.show_command_result("Native order accepted")
	check(panel.command_result.text == "Native order accepted", "receipt displayed")
	panel.present({})
	check(panel.command_result.text.is_empty(), "leaving orbit clears receipt")
	var production_model := projected.duplicate(true)
	production_model["production"] = [{"kind":"digger","body":-1,"label":"Diggers","max":3,"count":1}]
	panel.present(production_model)
	var factory_at := panel.displayed_ids.find("factory")
	panel.picker.select(factory_at)
	panel.picker.item_selected.emit(factory_at)
	check(panel.production_apply.visible and panel.production_apply.disabled, "current production target cannot duplicate")
	var production_requests: Array = []
	panel.production_requested.connect(func(kind, body, count): production_requests.append([kind,body,count]))
	panel.production_count.value = 2
	check(not panel.production_apply.disabled, "changed production target actionable")
	panel.production_apply.pressed.emit()
	check(production_requests == [["digger",-1,2]], "production signal carries exact target")
	var logistics_model := projected.duplicate(true)
	logistics_model["logistics"] = {"gas":{"label":"Send for gas","blocker":""},"rock":{"label":"Mine rock","blocker":"Need fuel"}}
	panel.present(logistics_model)
	var hauler_at := panel.displayed_ids.find("hauler")
	panel.picker.select(hauler_at)
	panel.picker.item_selected.emit(hauler_at)
	var logistics_requests: Array = []
	panel.logistics_requested.connect(func(action, repeat): logistics_requests.append([action,repeat]))
	check(panel.logistics_buttons["gas"].visible and not panel.logistics_buttons["gas"].disabled, "hauler gas action available")
	check(panel.logistics_buttons["rock"].disabled, "native blocker disables rock action")
	panel.logistics_buttons["rock"].pressed.emit()
	panel.logistics_repeat.button_pressed = true
	panel.logistics_buttons["gas"].pressed.emit()
	check(logistics_requests == [["gas",true]], "only eligible haul dispatches with repeat flag")
	panel.queue_free()
	await process_frame
	print("ORBITAL_OPS_", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
