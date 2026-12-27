extends SceneTree
## Upgrade screen Mk I (docs/UPGRADE_REVEAL_MK1.md): every upgrade has words and numbers, the
## new part is told apart from what stood there before, the game waits meanwhile and goes on
## afterwards, several wins queue up, and the Hardware screen shows what was built.
const Scene := preload("res://earned_eye/awakening.tscn")
const Achievements := preload("res://earned_eye/achievements.gd")
const Facts := preload("res://earned_eye/upgrade_facts.gd")
const Subject := preload("res://earned_eye/upgrade_subject.gd")
const Gallery := preload("res://earned_eye/upgrade_gallery.gd")
## The parts on the road from waking up to the first launch: each must have its own picture.
const MAIN_ROAD := ["lens", "filter-red", "collector", "drive", "bit", "thruster", "furnace", "tender", "mirror-row-1", "mirror-row-4", "tender-sled", "mirror-row-5", "launch-nozzle", "launch-tank"]
var checks := 0
var failures := 0
var eye: Node
var stage: Node

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("UPGRADE_FAIL ", label)

func press(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event)

func win(id: String) -> Dictionary:
	return Achievements.read(eye)[id].merged({"id":id, "great":id in Achievements.GREAT, "was":""})

func run_until(seconds: float) -> void:
	while stage.reveal.active and stage.reveal.time < seconds:
		stage.play(1.0/60.0)

func run() -> void:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	stage = eye.achievement_show
	stage.set_process(false)
	var reveal: Control = stage.reveal
	check(not stage.up_close, "a test sees the banner unless it asks for the screen")
	check(stage.wants_screen() == false, "nothing won, nothing shown")
	var first := Achievements.read(eye)
	for id in first:
		if id.begins_with("idea-") or id.begins_with("body-"):
			continue
		check(Facts.WORDS.has(id) or id in Facts.SMALL, "%s has words for what it changed" % id)
	eye.route_optical_power(true)
	eye._refresh()
	var gallery: Control = eye.terminal.upgrade_gallery
	eye.terminal.menu.show()
	eye.terminal.show_module("Hardware")
	eye.terminal.refresh_process_view()
	check(gallery.active and gallery.selected.is_empty() and gallery.tags.is_empty() and gallery.tally.text.begins_with("0 of"), "a new game's Hardware screen has the probe and no parts yet")
	gallery.cards["drive"].pressed.emit()
	check(gallery.studio.pieces.size() > 0 and not gallery.studio.pieces[0]["node"].visible and gallery.studio.pieces[0]["ghost"].visible and not gallery.again.visible, "a part not built yet is a drawing in its place")
	gallery.choose("")
	eye.terminal.menu.hide()

	# A game that has come as far as the last mirror row.
	check(eye.sim.load_json(FileAccess.get_file_as_string("res://earned_eye/workers_save.json")), "the save loads")
	eye.route_optical_power(true)
	for i in 3:
		eye._refresh()
		await process_frame
	stage.forget()
	var now := Achievements.read(eye)
	for id in now:
		if int(now[id]["n"]) > 0 and not id in Facts.SMALL and not id.begins_with("idea-") and not id.begins_with("body-"):
			check(reveal.fits(id), "%s can be shown up close" % id)
			var facts := Facts.of(id)
			check(not String(facts["now"]).is_empty() or not String(facts["label"]).is_empty(), "%s says what is better" % id)
	for id in MAIN_ROAD:
		check(Facts.WORDS.has(id) and (id in Gallery.ON_PROBE or id in Gallery.ON_GROUND), "%s has a place on the Hardware screen" % id)
		if int(now[id]["n"]) > 0:
			var subject := Subject.find(eye, id)
			check(Subject.pieces(subject).any(func(p): return p["fresh"]) or subject.has("spot"), "%s has pieces of its own" % id)

	# One win, start to finish.
	var before: String = eye.sim.save_json()
	eye.running = true
	stage.up_close = true
	stage.waiting.assign([win("collector"), win("thruster")])
	check(stage.wants_screen(), "a new part asks for the screen")
	stage.begin()
	check(reveal.active and reveal.visible and not stage.banner.visible and not eye.running, "the screen opens and the game waits")
	check(reveal.wins.size() == 2, "both wins are in the queue")
	run_until(0.6)
	check(not reveal.studio.pieces.is_empty() and reveal.studio.pieces[0]["ghost"].visible, "first the empty place is drawn in light")
	check(reveal.title.modulate.a < 0.01, "the name waits for the horns")
	run_until(reveal.lock_s + 3.0)
	for piece in reveal.studio.pieces:
		check(piece["node"].transform.is_equal_approx(piece["home"]) and not piece["ghost"].visible, "every piece is home after the horns")
	check(reveal.title.modulate.a > 0.95 and reveal.compare.modulate.a > 0.95, "name and before and after can be read")
	for i in 3:                 # letters are measured between frames
		stage.play(1.0/60.0)
		await process_frame
	var free: float = reveal.buttons.get_global_rect().position.y
	check(reveal.column.get_global_rect().position.x > 640.0 and reveal.try_box.get_global_rect().end.y <= free + 1.0, "the words stand beside the part and above the buttons: %s %s %s" % [reveal.column.get_global_rect(), reveal.try_box.get_global_rect(), reveal.buttons.get_global_rect()])
	reveal.set_before(true)
	check(not reveal.studio.pieces[0]["node"].visible and reveal.studio.pieces[0]["ghost"].visible, "without it: the part is gone")
	reveal.set_before(false)
	var first_title: String = reveal.title.text
	press(KEY_SPACE)
	check(reveal.active and reveal.at == 1 and reveal.title.text != first_title, "Space brings the next part")
	run_until(0.5)
	press(KEY_SPACE)
	check(reveal.active and reveal.time >= reveal.lock_s, "Space while it flies in puts it home at once")
	press(KEY_SPACE)
	check(not reveal.active and not stage.showing and eye.running, "then the game goes on")
	check(eye.sim.save_json() == before, "looking changed nothing in the game")
	eye.running = false

	# The Hardware screen.
	eye.terminal.menu.show()
	eye.terminal.show_module("Hardware")
	eye.terminal.refresh_process_view()
	check(gallery.tags.size() >= 5, "the parts are named on the probe: %d" % gallery.tags.size())
	gallery.cards["collector"].pressed.emit()
	check(gallery.selected == "collector" and gallery.detail.visible and gallery.again.visible, "a picture opens its part")
	gallery.again.pressed.emit()
	check(reveal.active and reveal.kicker.text == "SEEN AGAIN", "it can be watched again")
	run_until(reveal.lock_s + 0.5)
	press(KEY_ESCAPE)
	check(not reveal.active and eye.terminal.menu.visible, "Escape closes the picture and leaves the computer open")
	check(eye.sim.save_json() == before, "the Hardware screen changed nothing either")
	# A pane has the colour of its filter, whichever was cast first.
	var hull = eye.hull_detail.hull
	hull.fit_eye(1, ["green"])
	check(hull.pane_of("green").size() == 1 and hull.pane_of("red").is_empty(), "a green filter alone puts in a green pane")
	check(hull.pane_of("green")[0].material_override.albedo_color.g > 0.1, "and it is green")
	hull.fit_eye(3, ["red", "green", "blue"])
	# What was built last stands first, and still knows what it was before.
	stage.look()
	check(stage.newest().is_empty(), "a loaded game has nothing new")
	stage.states["collector"]["n"] = 0
	stage.states["collector"]["value"] = "0 W"
	stage.best["collector"] = 0
	stage.look()
	check(stage.newest().get("id", "") == "collector" and stage.recent["collector"]["was"] == "0 W", "the newest part is known: " + str(stage.newest()))
	stage.waiting.clear()
	gallery.signature = "never"
	gallery.refresh()
	check(gallery.cards.keys()[0] == "collector", "and it stands first on the Hardware screen")
	print("UPGRADE_REVEAL %s checks=%d failures=%d" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(1 if failures > 0 else 0)
