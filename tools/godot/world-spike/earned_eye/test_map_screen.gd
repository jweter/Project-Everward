extends SceneTree
## The Map: it shows only what the probe knows, notes travel in the save, and
## its buttons do what the Recovery screen's do.
const Scene = preload("res://earned_eye/awakening.tscn")
const CrashSite = preload("res://earned_eye/crash_site.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("MAP_SCREEN_FAIL ", label)

func _initialize() -> void:
	run.call_deferred()

func click(m: Node, at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		m.chart.gui_input.emit(e)

func run() -> void:
	var eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	var t = eye.terminal
	var m = t.map_screen
	t.menu.show()
	t.show_module("Map")
	for i in 3:
		await process_frame
	t.refresh()
	check(m.visible and not t.data_scroll.visible and m.zoom > 0.0, "the Map opens")
	var ids: Array = m.spots.map(func(s): return s["id"])
	check(ids.has("ledge") and ids.has(CrashSite.OUTCROP["id"]), "the ledge and the first rock are on it: %s" % [ids])
	check(not ids.has(CrashSite.DEST["id"]) and not ids.has(CrashSite.FLOOR["id"]) and not ids.has("crash-crag-m"), "rocks nobody has seen are not on it: %s" % [ids])
	check(m.count("built") == 0 and m.count("worker") == 0 and not m.knows_rift(), "nothing is shown that is not there")
	for s in m.spots:
		check(Rect2(Vector2.ZERO, m.chart.size).has_point(m.pixel(s["at"])), "everything fits the chart: %s" % s["id"])
		check(m.ground(m.pixel(s["at"])).distance_to(s["at"]) < 0.001, "a place on the chart is a place on the ground")
	var ahead: Vector2 = m.here() + Vector2(3, 0)
	check(m.way_to(ahead).ends_with("ahead") and m.way_to(m.here() + Vector2(0, 4)).ends_with("to the right"), "directions are the probe's own: %s" % m.way_to(ahead))
	check(m.pixel(ahead).y < m.pixel(m.here()).y and m.pixel(m.here() + Vector2(0, 4)).x > m.pixel(m.here()).x, "ahead is up and right is right")
	click(m, m.pixel(m.spot(CrashSite.OUTCROP["id"])["at"]))
	check(m.chosen == CrashSite.OUTCROP["id"] and m.detail.text.contains("40.0 kg to dig") and m.detail.text.contains("Nothing is known"), "a click tells about the rock: " + m.detail.text)
	# A note on empty ground.
	var spare: Vector2 = Vector2(6, 6)
	m.show_all()
	click(m, m.chart.size - Vector2(20, 20))
	check(m.chosen.is_empty() and m.pointed != Vector2.INF and m.add.disabled, "empty ground can be chosen; an empty note cannot be added")
	spare = m.pointed
	m.words.text = "Odd shine here"
	m.refresh_buttons()
	m.add.pressed.emit()
	check(m.notes.size() == 1 and m.chosen == "note:0" and Vector2(m.notes[0]["x"], m.notes[0]["y"]).distance_to(spare) < 0.02, "the note stands where it was put")
	# Notes travel in the save, old saves load, and nonsense is refused.
	var save: String = eye.capture_opening_checkpoint()
	m.remove_note()
	check(m.notes.is_empty() and not m.forget.visible, "a note can be removed")
	var plain: String = eye.capture_opening_checkpoint()
	check(not JSON.parse_string(plain).has("map_notes"), "a save without notes is as it always was")
	check(eye.restore_opening_checkpoint(save) and m.notes.size() == 1 and m.notes[0]["text"] == "Odd shine here", "notes come back with the save")
	for bad in [{"x": 0, "y": 0, "text": ""}, {"x": "a", "y": 0, "text": "b"}, {"x": 1e9, "y": 0, "text": "b"}, {"x": 0, "y": 0, "text": "x".repeat(61)}, "note"]:
		var data: Dictionary = JSON.parse_string(save)
		data["map_notes"] = [bad]
		check(not eye.restore_opening_checkpoint(JSON.stringify(data)), "a broken note is refused: %s" % [bad])
	check(m.notes.size() == 1, "a refused save changes nothing")
	check(eye.restore_opening_checkpoint(plain) and m.notes.is_empty(), "a save without notes clears them")
	for i in 41:
		m.words.text = "n%d" % i
		m.add_note()
	check(m.notes.size() == m.NOTES_MAX and m.valid_notes(m.notes), "there is a limit")
	print("MAP_SCREEN_%s checks=%d" % ["PASS" if failures == 0 else "FAIL", checks])
	quit(1 if failures else 0)
