extends RefCounted
## Isolated report and layout regressions, also run by the existing scene-backed
## dock works acceptance test. No simulation commands in these checks.
const Chart := preload("res://earned_eye/orbit_chart.gd")

static func run(tree: SceneTree, check: Callable) -> void:
	var chart := Chart.new()
	chart.size = Vector2(300, 300)
	tree.root.add_child(chart)
	var unknown := {"id":"steep", "seen":false, "round_deg":303.0, "up_km":5.2, "tilt_deg":34.0,
		"across_m":99999.0, "ice":0.33, "iron":0.71, "heavy":0.09, "loads":8, "trip_s":12000.0}
	var known := {"id":"ahead", "seen":true, "round_deg":38.0, "up_km":0.4, "tilt_deg":2.0,
		"across_m":140.0, "ice":0.62, "iron":0.08, "heavy":0.0, "loads":2, "trip_s":6000.0}
	var w := {"bodies":[known, unknown], "probes":[{"at":-1, "to":1, "left_s":120.0, "way_s":300.0}], "surveying":true}
	var before := w.duplicate(true)
	chart.show_works(w)
	chart.target_picker.select(1)
	chart.target_picker.item_selected.emit(1)
	for i in range(5):
		await tree.process_frame
	check.call(chart.survey_summary.text.contains("1 of 2"), "real count of surveyed targets")
	check.call(chart.target_picker.get_item_text(1) == "Unsurveyed target 2", "unknown target hides its internal name")
	var line: String = chart.target_detail.text
	check.call("Unsurveyed" in line and "303°" in line and "+5.2 km" in line and "34.0°" in line, "known orbital coordinates")
	check.call("99999" not in line and "71%" not in line and "Iron Splinter" not in line and "Completed freight loads" not in line, "unearned data is never projected")
	check.call("Survey probe 1 en route" in line and "2 min" in line, "actual assigned probe and remaining time")
	check.call("remote link status: not reported" in line, "missing connection and observation metadata explicit")
	check.call(w == before, "report filtering/selection does not alter native input")
	check.call(chart.get_combined_minimum_size().y >= ceilf(chart.report.position.y + chart.report.size.y) - 1.0, "report fully inside chart height at narrow width")
	check.call(chart.report.size.x <= chart.size.x + 1.0, "report fits narrow chart width")
	for i in range(2):
		var point: Vector2 = chart.spot(i)
		check.call(point.x >= 25.0 and point.x <= chart.size.x - 25.0 and point.y >= 25.0 and point.y <= Chart.TALL - 25.0, "map marker fits label-safe bounds")
	unknown["seen"] = true
	unknown["across_m"] = 70.0
	w["surveying"] = false
	w["probes"] = [{"at":1, "to":-1, "left_s":0.0, "way_s":0.0}]
	chart.show_works(w)
	check.call(chart.selected_slot == 1 and "Iron Splinter" in chart.target_picker.get_item_text(1), "same selected slot gains earned name on observation")
	line = chart.target_detail.text
	check.call("70 m" in line and "71%" in line and "9%" in line and "Completed freight loads: 8" in line and "3.3 h" in line, "earned native material and freight values")
	check.call("en route" not in line and "2 of 2" in chart.survey_summary.text, "report updates real progress")
	chart.target_picker.select(0)
	chart.target_picker.item_selected.emit(0)
	check.call("140 m" in chart.target_detail.text and "62%" in chart.target_detail.text and "0%" in chart.target_detail.text, "zero composition is not unknown")
	check.call("No survey target selected" in Chart.survey_record(w, 8), "invalid slot fails closed")
	check.call("Diameter: Not reported" in Chart.survey_record({"bodies":[{"seen":true}]}, 0), "partial known record is not fabricated")
	chart.names = false
	chart.show_works(w)
	await tree.process_frame
	check.call(not chart.report.visible and chart.custom_minimum_size.y == Chart.TALL, "Where to keeps map-only mode")
	chart.names = true
	chart.show_works({})
	await tree.process_frame
	check.call(not chart.report.visible and chart.selected_slot == -1, "empty snapshot clears selection and hides report")
	chart.queue_free()
	await tree.process_frame
