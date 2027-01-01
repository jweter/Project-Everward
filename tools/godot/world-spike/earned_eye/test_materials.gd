extends SceneTree
## The Materials table and the test reports, on authored records.
const Browser = preload("res://earned_eye/material_browser.gd")
const Catalog = preload("res://earned_eye/material_catalog.gd")
const Identity = preload("res://earned_eye/material_identity.gd")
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

func scan(counts: Array) -> Array:
	var out := []
	for i in 6:
		out.append({"element": ["Ti", "Mn", "Fe", "Ni", "Cu", "Zn"][i], "energy_kev": 6.4, "counts": counts[i]})
	return out

## A name only ever says what a test has shown.
func identity() -> void:
	var called := func(seen): return Identity.name_of("awakening-lot-02", seen)
	check(called.call({}) == "" and called.call({"no_fracture_at_n": 750.0}) == "", "no name before a test that tells")
	check(called.call({"resistance_ohm": 45.0}) == "Metal-bearing rock" and called.call({"resistance_ohm": 7.0e5}) == "Stony rock", "current tells ore from stone")
	check(called.call({"resistance_ohm": 7.0e5, "volatile_fraction": 0.065}) == "Claystone" and called.call({"resistance_ohm": 45.0, "volatile_fraction": 0.1}) == "Claystone with metal", "bound water tells clay")
	check(called.call({"volatile_fraction": 0.55}) == "Dirty ice" and Identity.name_of("crash-crag-w", {}) == "Dirty ice", "ice")
	check(called.call({"resistance_ohm": 45.0, "xrf_channels": scan([599, 2, 1, 841, 609, 640])}) == "Nickel ore", "the strongest X-ray line names the ore")
	check(called.call({"xrf_channels": scan([15, 11, 169, 5, 732, 15])}) == "Copper ore" and called.call({"xrf_channels": scan([779, 4, 379, 605, 189, 726])}) == "Titanium and zinc ore", "one metal, or two nearly as strong")
	check(called.call({"xrf_channels": scan([1, 2, 3, 4, 5, 6])}) == "Plain stone", "no line, no ore")
	var pieces := [lot("awakening-lot-02", {"resistance_ohm": 84.0}), lot("awakening-lot-02-fresh-02", {})]
	check(Identity.names(pieces) == {"awakening-lot-02": "Metal-bearing rock"}, "a test on one piece names them all")
	check(Identity.rock_of("crash-outcrop-a-cut-01") == "crash-outcrop-a" and Identity.rock_of("fracture-lot") == "fracture-lot", "which rock a piece is from")
	var words := Identity.describe("awakening-lot-02", {"xrf_channels": scan([15, 11, 969, 5, 32, 15]), "feed_purity": 0.64, "refined_purity": 0.92, "electrical_kind": "conductor"})
	check(words.contains("64% of the rock is iron mineral. Refined, it is iron metal, 92% pure"), "refining says what came out: " + words)
	check(Identity.describe("awakening-lot-02", {"resistance_ohm": 45.0}).contains("Why refine it"), "and why to do it")

func grouped(b: Browser) -> void:
	if b.sort_column != 0:
		b.sort_by(0)
	b.present([
		lot("awakening-lot-01", {"intact_mass_kg": 0.0}), lot("awakening-lot-01-fresh-02", {"intact_mass_kg": 0.42, "resistance_ohm": 45.0}),
		lot("awakening-lot-01-fresh-03", {"intact_mass_kg": 0.42}), lot("awakening-lot-02", {"intact_mass_kg": 0.31})], [], "")
	check(shown(b) == ["Specimen 1", "Specimen 2"], "one line for each rock: %s" % [shown(b)])
	var rock: TreeItem = b.table.get_root().get_child(0)
	check(rock.collapsed and rock.get_child_count() == 3 and rock.get_text(1) == "840.0 g" and rock.get_text(3) == "2 of 3 left" and rock.get_child(0).get_text(0) == "First piece" and rock.get_child(2).get_text(0) == "Piece 3" and rock.get_text(4) == "45.0 Ω", "with its pieces inside, their weight together and what any of them showed: %s" % [range(8).map(func(i): return rock.get_text(i))])
	b.select("awakening-lot-01-fresh-03")
	check(rock.is_selected(0), "a piece inside a closed line marks the line")
	rock.collapsed = false
	b.select("awakening-lot-01")
	check(b.table.get_selected() == rock.get_child(0), "and itself once it is open")
	b.present([
		lot("awakening-lot-01", {"intact_mass_kg": 0.5}), lot("awakening-lot-02", {"intact_mass_kg": 0.42}), lot("awakening-lot-02-fresh-02", {"intact_mass_kg": 0.42}),
		lot("awakening-lot-03", {"intact_mass_kg": 0.0}), lot("awakening-lot-03-fresh-02", {"intact_mass_kg": 0.0})], [], "")
	b.sort_by(1)
	check(shown(b) == ["Specimen 2", "Specimen 1", "Specimen 3"], "a rock sorts by all its pieces together: %s" % [shown(b)])
	b.sort_by(3)
	check(shown(b) == ["Specimen 2", "Specimen 1", "Specimen 3"], "most pieces left first, used up last: %s" % [shown(b)])
	b.sort_by(0)

## Earned names must find all pieces of the rock, even when only one was tested.
func earned_search(b: Browser) -> void:
	b.set_filter("all")
	b.search.text = "IRON ORE"
	b.present([
		lot("awakening-lot-01", {"intact_mass_kg": 0.0, "xrf_channels": scan([15, 11, 969, 5, 32, 15])}),
		lot("awakening-lot-01-fresh-02", {"intact_mass_kg": 0.42}),
		lot("awakening-lot-02", {"intact_mass_kg": 0.42})], [], "")
	check(b.visible_records().size() == 2, "earned rock name finds tested and untested pieces only")
	b.set_filter("stock")
	check(b.visible_records().size() == 1 and b.visible_records()[0]["lot"] == "awakening-lot-01-fresh-02", "earned name uses historical evidence while respecting stock filter")
	b.search.text = ""
	b.set_filter("all")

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
	identity()
	grouped(b)
	earned_search(b)
	print("MATERIALS_%s checks=%d failures=%d" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
