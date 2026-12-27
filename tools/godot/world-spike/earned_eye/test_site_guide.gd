extends SceneTree
## Plain words, what the probe is doing now, and the little map.
const Plain = preload("res://earned_eye/plain_words.gd")
const WorkNow = preload("res://earned_eye/work_now.gd")
const Guide = preload("res://earned_eye/purpose_guidance.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("SITE_GUIDE_FAIL ", label)

func _initialize() -> void:
	run.call_deferred()

func words() -> void:
	check(Plain.lot("awakening-lot-02-fresh-04") == "Specimen 2, piece 4", "a piece of a specimen: " + Plain.lot("awakening-lot-02-fresh-04"))
	check(Plain.lot("awakening-lot-11") == "Specimen 11", "a specimen")
	check(Plain.lot("crash-outcrop-a-cut-01") == "Outcrop A, sample 1" and Plain.lot("crash-crag-w-portion-12") == "Crag W, portion 12", "samples from the big rocks")
	check(Plain.lot("lot-02") == "lot-02", "an unknown name stays as it is")
	check(Plain.tidy("awakening-lot-02 and awakening-lot-02-fresh-04") == "Specimen 2 and Specimen 2, piece 4", "two in one sentence: " + Plain.tidy("awakening-lot-02 and awakening-lot-02-fresh-04"))
	check(Plain.reason("Seat the processed lot at the fixture") == "The refined material has to sit in the test fixture first.", "the step Jeremy asked about")
	check(Plain.reason("Shortfall: 0.400 g") == "Shortfall: 0.400 g", "an unknown reason is shown as it came")
	check(Plain.row("7. [BLOCKED] Title — Research • awakening-lot-02", "Blocked: Seat the processed lot at the fixture\nWhy") == "7. [SET UP FIRST] Title — Research • Specimen 2", "a step that only needs setting up is not called blocked")
	check(Plain.row("7. [BLOCKED] Title", "Blocked: Not enough rock").contains("[BLOCKED]"), "a step that lacks something stays blocked")
	var card: String = Guide.describe({"module":"goal_research","where":"Over there.","target":{"lot":"awakening-lot-02","question":"Does it conduct?","state":"blocked","reason":"Seat the processed lot at the fixture","stage":7,"total":12}}, {}, true, Guide.SET_UP)
	check(card.contains("FIRST: The refined material has to sit in the test fixture first. The button \"Set up for this test\" does it in one press."), "the card says what is missing and which button puts it right: " + card)
	check(card.contains("NEXT (7/12): Research → Specimen 2 → Does it conduct? → Set up for this test") and card.ends_with("WHERE: Over there."), "and what to press, and where: " + card)

	Plain.known = {"awakening-lot-02":"Nickel ore", "crash-outcrop-a":"Iron ore"}
	check(Plain.lot("awakening-lot-02-fresh-04") == "Nickel ore (specimen 2), piece 4", "a known rock is called by its material: " + Plain.lot("awakening-lot-02-fresh-04"))
	check(Plain.lot("crash-outcrop-a-portion-01") == "Iron ore (outcrop A), portion 1" and Plain.lot("awakening-lot-03") == "Specimen 3", "and an unknown one is not")
	check(Plain.lot("campaign-refined:awakening-lot-02") == "Refined part of Nickel ore (specimen 2)", "what is made from it says so: " + Plain.lot("campaign-refined:awakening-lot-02"))
	check(Plain.place("crash-outcrop-a", "Outcrop A") == "Outcrop A (iron ore)" and Plain.place("crash-outcrop-b", "Outcrop B") == "Outcrop B", "places say what lies there")
	Plain.known = {}

func work() -> void:
	var melt: Dictionary = WorkNow.fixture({"lot":"awakening-lot-02","operation":"phase research","state":"heating","temperature_k":773.15,"liquid_fraction":0.0})
	check(melt["title"] == "Melting test" and melt["does"].ends_with("Now 500 °C.") and melt["lot"] == "Specimen 2" and melt["scene"] == "fixture", "a melt shows its temperature: %s" % melt)
	var cut: Dictionary = WorkNow.fixture({"lot":"x","operation":"optical lens","state":"working","work_fraction":0.25})
	check(cut["share"] == 0.25, "work that knows its share shows it")
	check(WorkNow.left_text(45.0) == "45 s left" and WorkNow.left_text(240.0) == "4 min left", "time left in words")

func run() -> void:
	words()
	work()
	var eye: Node = load("res://earned_eye/awakening.tscn").instantiate()
	root.add_child(eye)
	eye.running = false
	root.size = Vector2i(1280, 720)
	for i in 3:
		await process_frame
	var g: Control = eye.site_guide
	check(not g.visible and eye.markers.places.is_empty(), "the blind probe shows neither map nor places")
	check(eye.route_optical_power(true), "eye on")
	eye.terminal.menu.hide()
	eye.step(0.1)
	await process_frame
	check(g.visible and g.work.is_empty() and not g.spots.is_empty(), "the eye's picture has the little map, and no work to show")
	check(not g.spots.any(func(s): return s["kind"] == "planned"), "no building is marked before there is rock for one")
	check(g.pixel(g.here()) == g.map_rect().get_center() and g.pixel(g.here() + Vector2(1, 0)).y < g.map_rect().get_center().y and g.pixel(g.here() + Vector2(0, 1)).x > g.map_rect().get_center().x, "ahead is up, right is right")
	var first: Dictionary = g.with_share({"key":"build","left_s":60.0})
	var later: Dictionary = g.with_share({"key":"build","left_s":15.0})
	check(first["share"] == 0.0 and is_equal_approx(later["share"], 0.75), "the bar fills as the time left runs down")
	check(g.with_share({"key":"build","left_s":60.0})["share"] == 0.0, "the next job starts from nothing")
	var t: Node = eye.terminal
	t.menu.show()
	t.work_panel.present({"key":"build","title":"Building","does":"It builds.","share":0.5,"left_s":30.0,"scene":"eye","site":""})
	for i in 3:
		await process_frame
	var panel: Rect2 = t.work_panel.get_global_rect()
	check(t.work_panel.visible and t.module_tabs.get_children().all(func(b): return not b.get_global_rect().intersects(panel)), "the job panel lies clear of the screen buttons")
	check(not panel.intersects(t.module_scroll.get_global_rect()) and not panel.intersects(t.guidance_card.get_global_rect()), "and clear of the screen beside them")
	t.work_panel.present({})
	check(not t.work_panel.visible, "it goes away when the job is done")
	print("SITE_GUIDE_%s checks=%d failures=%d" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
