extends SceneTree
## The Materials table and the test reports, on authored records.
const Browser = preload("res://earned_eye/material_browser.gd")
const Catalog = preload("res://earned_eye/material_catalog.gd")
const Reports = preload("res://earned_eye/lab_reports.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("MATERIALS_FAIL ", label)

func _initialize() -> void:
	run.call_deferred()

func lot(id: String, more: Dictionary) -> Dictionary:
	return {"lot": id, "provenance": "physical intake receipt", "source_body_id": "rock-" + id, "collected_mass_kg": 0.42}.merged(more)

func shown(b: Browser) -> Array:
	return b.table.get_root().get_children().map(func(item): return item.get_text(0))

func run() -> void:
	var records: Array = [
		lot("lot-01", {"intact_mass_kg": 0.0, "fracture_at_n": 750.0, "resistance_ohm": 755168.0, "optical_observation": "dull grey", "catalog_lineage": [{"label": "Fragments", "lot": "f", "available_kg": 0.42}]}),
		lot("lot-02", {"intact_mass_kg": 0.31, "resistance_ohm": 0.4, "phase_melted": true, "cell_status": {"ready": false, "reason": "Heated in the melt test: no longer untreated", "test": ""}}),
		lot("lot-06", {"intact_mass_kg": 0.04, "no_fracture_at_n": 750.0, "resistance_ohm": 5.0e8, "temperature_rise_k": 1.8, "optical_observation": "pale", "bias_pulse_tick": 9, "bias_pulse_voltage_v": 0.5, "bias_pulse_positive_microamp": 3.0, "bias_pulse_negative_microamp": -2.5, "bias_pulse_relaxation_mv": 12.0, "cell_status": {"ready": true, "reason": "", "test": ""}}),
		lot("lot-07", {"intact_mass_kg": 0.04, "cell_status": {"ready": false, "reason": "Its gas was captured: no longer untreated", "test": ""}}),
		lot("lot-09", {"intact_mass_kg": 0.0}),
		{"lot": "bench-1", "provenance": "research bench fixture", "intact_mass_kg": 1.0}]
	var log_rows: Array = [
		{"lot": "lot-01", "test": "crush", "outcome": "fractured", "tick": 7200000000, "mass_kg": 0.42, "energy_j": 100.0, "force_n": 750.0},
		{"lot": "lot-01", "test": "electrical", "outcome": "observed", "tick": 3600000000, "mass_kg": 0.42, "energy_j": 5.0, "resistance_ohm": 755168.0, "test_voltage_v": 1.0, "current_a": 0.0000013242},
		{"lot": "lot-06", "test": "thermal", "outcome": "observed", "tick": 5, "mass_kg": 0.04, "energy_j": 45.0, "temperature_rise_k": 1.8, "initial_temperature_k": 293.15, "heat_input_j": 40.0}]
	var b := Browser.new()
	root.add_child(b)
	b.present(records, log_rows, "In storage: 2 kg")
	check(shown(b) == ["lot-01", "lot-02", "lot-06", "lot-07", "lot-09"], "every recovered specimen has a row, bench samples have none")
	check(b.count_label.text.contains("4 still hold material"), "history is told apart from stock: " + b.count_label.text)
	b.sort_by(1)
	check(shown(b)[0] == "lot-02", "original stock sorts largest first")
	b.sort_by(4)
	check(shown(b).slice(0, 3) == ["lot-06", "lot-01", "lot-02"], "resistance sorts, unmeasured last: %s" % [shown(b)])
	b.sort_by(4)
	check(shown(b).slice(0, 3) == ["lot-02", "lot-01", "lot-06"], "and unmeasured stays last the other way round: %s" % [shown(b)])
	b.sort_by(0)
	var kept := func(key):
		b.set_filter(key)
		return shown(b)
	check(kept.call("original") == ["lot-02", "lot-06", "lot-07"], "original stock filter")
	check(kept.call("processed") == ["lot-01"], "processed stock filter")
	check(kept.call("gone") == ["lot-09"], "history filter")
	check(kept.call("cell") == ["lot-06"], "only what the simulation lets into a cell")
	check(kept.call("conductor") == ["lot-02"] and kept.call("insulator") == ["lot-06"], "possible uses")
	check(Catalog.FILTER_KEYS.size() == Catalog.FILTER_LABELS.size(), "every filter has a name")
	b.set_filter("all")
	b.search.text = "rock-lot-07"
	b.rebuild()
	check(shown(b) == ["lot-07"] and Catalog.condition(records[3]) == "dried", "search finds a source")
	b.search.text = ""
	b.rebuild()
	b.select("lot-01")
	check(b.report_picker.item_count == 3 and b.report_picker.get_item_text(1).contains("resistance") and b.report_picker.get_item_text(2).contains("2 h 00 min"), "a report for each test, oldest first, kept after the specimen is gone")
	b.report_picker.select(2)
	b.show_detail()
	check(b.left_text.shown.contains("it fractured") and b.left_text.shown.contains("destructive") and b.left_text.shown.contains("not strength or hardness"), "a report says what was measured, what it did and what it does not show")
	b.report_picker.select(1)
	b.show_detail()
	b.toggle_compare()
	b.select("lot-06")
	check(b.right_box.visible and b.right_head.text == "lot-01", "two specimens side by side")
	b.toggle_compare()
	check(not b.right_box.visible, "comparing ends")
	var heat := Reports.reports_for(records[2], log_rows)
	check(heat.size() == 2 and heat[0]["calculated"][0].contains("556 J/(kg·K)"), "calculated values are kept apart from measured ones: %s" % [heat[0]["calculated"]])
	check(Reports.text(heat[1], records[2]).contains("3.0 µA") and Reports.text(heat[1]).contains("not impedance spectroscopy"), "tests that only mark the record get a report too")
	print("MATERIALS_%s checks=%d failures=%d" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
