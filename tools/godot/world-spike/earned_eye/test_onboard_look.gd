extends SceneTree
## The onboard computer as pictures: every sign exists, every screen speaks plainly,
## the first screen fits, and the drawn views follow the words they stand for.
const Icons = preload("res://earned_eye/icons.gd")
const Terminal = preload("res://earned_eye/engineering_terminal.gd")
const Recovery = preload("res://earned_eye/recovery_panel.gd")
const Ship = preload("res://earned_eye/ship_screen.gd")
const Hold = preload("res://earned_eye/hold_view.gd")
const Book = preload("res://earned_eye/rock_book.gd")
const Hud = preload("res://earned_eye/camera_hud.gd")
const Note = preload("res://earned_eye/note_view.gd")
const Models = preload("res://earned_eye/item_models.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("ONBOARD_LOOK_FAIL ", label)

func _initialize() -> void:
	run.call_deferred()

func settle(frames := 4) -> void:
	for i in frames:
		await process_frame

func lot(id: String, more: Dictionary) -> Dictionary:
	return {"lot": id, "provenance": "physical intake receipt", "source_body_id": "rock-" + id, "collected_mass_kg": 0.42, "intact_mass_kg": 0.42}.merged(more, true)

## Every word a player can see under `node`.
func words_of(node: Node, out: Array[String]) -> void:
	if node is CanvasItem and not node.visible or node is Window:
		return
	if node is Label or node is Button:
		out.append(node.text)
	if node is ItemList:
		for i in node.item_count:
			out.append(node.get_item_text(i))
	for child in node.get_children():
		words_of(child, out)

func signs() -> void:
	var used: Array = Terminal.RAIL.duplicate()
	used.append_array(Terminal.TEST_SIGNS.values())
	for stop in Ship.ROAD:
		used.append(stop[1])
	for pair in Recovery.BUTTON_SIGNS:
		used.append(pair[1])
	for use in Book.USES:
		used.append(use[1])
	for key in Note.KEYS:
		used.append(Note.KEYS[key][0])
	var missing := used.filter(func(s): return not Icons.has(s))
	check(missing.is_empty(), "every sign that a screen asks for is drawn: %s" % [missing])

func hold() -> void:
	var records := [lot("awakening-lot-01", {"resistance_ohm": 45.0}), lot("awakening-lot-01-fresh-02", {}), lot("awakening-lot-02", {}), lot("awakening-lot-03", {"intact_mass_kg": 0.0})]
	var groups := Hold.groups(records, records, {"bulk_rock": [{"source": "crash-outcrop-a", "label": "Outcrop A rock", "stock_kg": 2.0, "cached_kg": 3.0}]})
	check(groups.map(func(g): return g[0]) == ["Rock samples", "Rock for building", "Used up"], "the hold in groups: %s" % [groups.map(func(g): return g[0])])
	var first: Dictionary = groups[0][2][0]
	check(first["count"] == 2 and first["amount"] == "840 g" and not first["unknown"], "pieces of one rock are one tile with their weight together: %s" % [first])
	check(groups[0][2][1]["unknown"], "an untested rock wears a question mark")
	check(groups[1][2][0]["amount"] == "5.0 kg", "loose rock on board and in the cache together")

func book() -> void:
	var records := [lot("awakening-lot-01", {"resistance_ohm": 45.0, "electrical_kind": "conductor", "electrical_qc_pass": true}), lot("awakening-lot-02", {}), lot("crash-outcrop-a-cut-01", {"no_fracture_at_n": 750.0})]
	var pages := Book.read(records, [{"id": "crash-crag-g", "kind": "rock", "name": "Crag G"}, {"id": "crash-outcrop-a", "kind": "rock", "name": "Outcrop A"}])
	var by := {}
	for page in pages:
		by[page["rock"]] = page
	check(by["awakening-lot-01"]["uses"][0] == Book.GOOD, "a rock that made a good wire says so")
	check(by["awakening-lot-02"]["uses"] == [Book.OPEN, Book.OPEN, Book.OPEN, Book.OPEN], "an untested rock promises nothing: %s" % [by["awakening-lot-02"]["uses"]])
	check(by["crash-outcrop-a"]["uses"][3] == Book.GOOD, "a rock that stood 750 N is good for drill teeth")
	check(pages.size() == 4 and by["crash-crag-g"]["lot"] == "", "a rock without a specimen has its page too, once")
	check(pages[-1]["rock"] == "crash-crag-g", "and it comes last")
	check(not pages.any(func(p): return String(p["name"]).contains("crash-") or String(p["place"]).contains("crash-")), "no page shows a stored id")

func hud() -> void:
	root.size = Vector2i(1280, 720)
	var bar := Hud.new()
	root.add_child(bar)
	bar.present("FORWARD VIEW", {}, 0.9, "", [["N", "next"], ["H", "hibernate"]], "", "NEXT (2/5): Research → Outcrop A → Run the harmless tests   [Tab]")
	var said: Array[String] = []
	words_of(bar.next_row, said)
	check(said == ["Run the harmless tests", "Tab", "Research, Outcrop A"], "the step first, then where: %s" % [said])
	check(bar.keys.get_child_count() == 1 and bar.quiet_keys.get_child_count() == 1, "switches stand on their own line")
	bar.free()

func screens() -> void:
	root.size = Vector2i(1280, 720)
	var eye: Node3D = load("res://earned_eye/awakening.tscn").instantiate()
	root.add_child(eye)
	eye.running = false
	await settle()
	check(eye.sim.load_json(FileAccess.get_file_as_string("res://earned_eye/workers_save.json")), "a save from later in the game loads")
	eye.step(0.05)
	var t: CanvasLayer = eye.terminal
	t.menu.show()
	for module: String in Terminal.RAIL:
		t.show_module(module)
		t.refresh()
		await settle()
		var said: Array[String] = []
		words_of(t.menu, said)
		var ids := said.filter(func(w): return w.contains("awakening-lot-") or w.contains("crash-outcrop-") or w.contains("crash-crag-"))
		check(ids.is_empty(), "%s shows no stored id: %s" % [module, ids.slice(0, 3)])
	t.show_module("Ship")
	t.refresh()
	await settle(8)
	var bar: VScrollBar = t.module_scroll.get_v_scroll_bar()
	check(bar.max_value <= bar.page + 1.0, "the Ship screen fits a 1280 x 720 window: %.0f of %.0f" % [bar.max_value, bar.page])
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	t.ship.strip.get_child(1).gui_input.emit(press)
	check(t.active_module == "Materials" and t.material_browser.hold.chosen == t.material_browser.hold.tiles[1].item["key"], "a picture in the hold opens that very thing in Materials: %s" % t.material_browser.hold.chosen)
	# Nothing may reach past the edge of the smallest window.
	root.size = Vector2i(960, 540)
	for module: String in Terminal.RAIL:
		t.show_module(module)
		t.refresh()
		await settle()
		var wide: float = t.menu.get_combined_minimum_size().x
		check(wide <= 960.0, "%s fits a window 960 wide: it wants %.0f" % [module, wide])
	# The top line at its fullest: time held while reading, a long warning, any window.
	eye.running = false
	for wide in [960, 1100, 1280, 1366, 1440, 1600]:
		root.size = Vector2i(wide, 720)
		await settle()
		for held in ["Time held", "Time is running"]:
			for said in ["About 12.1 min to empty.", "Critical reserve.  About 12.1 min to empty.", "Target reached. Restart CPU in Power."]:
				eye.hold_waived = held != "Time held"
				t.reserve_strip.advice.text = said
				t.show_hold(true)
				var needs: float = t.header_line.get_combined_minimum_size().x + 36.0
				check(needs <= wide, "the top line fits a window %d wide with \"%s\" and \"%s\": it wants %.0f" % [wide, held, said, needs])
				check(t.hold_button.visible and t.hold_button.text.begins_with(held), "and still says so: " + t.hold_button.text)
	eye.free()

func run() -> void:
	signs()
	hold()
	book()
	hud()
	await screens()
	print("ONBOARD_LOOK_%s checks=%d failures=%d" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
