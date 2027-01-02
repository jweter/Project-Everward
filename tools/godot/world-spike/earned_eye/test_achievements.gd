extends SceneTree
## Achievements Mk I (docs/ACHIEVEMENTS_MK1.md): what the player builds is celebrated once, a
## restored game is not, a new player hears it, and it never stands between a click and a button.
const Scene := preload("res://earned_eye/awakening.tscn")
const Achievements := preload("res://earned_eye/achievements.gd")
const Sounds := preload("res://earned_eye/upgrade_sounds.gd")
const Files := preload("res://earned_eye/sound_files.gd")
const FabSpec := preload("res://earned_eye/crash_site.gd").FAB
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
		printerr("ACHIEVEMENTS_FAIL ", label)

func win(id: String, was := "", value := "") -> Dictionary:
	var now: Dictionary = Achievements.read(eye)
	var out: Dictionary = now[id].duplicate()
	out.merge({"id":id, "great":id in Achievements.GREAT, "was":was}, true)
	if not value.is_empty():
		out["value"] = value
	return out

## A celebration run by hand up to this moment.
func celebrate(wins: Array[Dictionary], until: float) -> void:
	stage.stop()
	stage.waiting = wins
	stage.begin()
	while stage.time < until and stage.showing:
		stage.play(1.0/60.0)

func click(at: Vector2) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = at
		event.global_position = at
		root.push_input(event)

func run() -> void:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	stage = eye.achievement_show
	stage.set_process(false)
	var cues = eye.interface_cues
	var sim = eye.sim
	var before: String = sim.save_json()
	stage.look()
	stage.look()
	check(stage.known and stage.waiting.is_empty() and Achievements.count(stage.best) == 0, "a new game has nothing to celebrate: " + str(stage.best))
	check(sim.save_json() == before, "looking changes nothing")

	# Counting.
	var best := {}
	var one := {"a":{"n":0, "value":"1 W"}, "drive":{"n":0, "value":""}}
	check(Achievements.gained({}, one, best).is_empty(), "nothing built is nothing won")
	var two := {"a":{"n":1, "value":"2 W"}, "drive":{"n":1, "value":""}}
	var wins := Achievements.gained(one, two, best)
	check(wins.size() == 2 and wins[0]["id"] == "drive" and wins[0]["great"] and wins[1]["was"] == "1 W", "both are won, the great one first, with what it was before: " + str(wins))
	check(Achievements.gained(two, two, best).is_empty() and Achievements.count(best) == 2, "each is won once")
	check(Achievements.gained(two, one, best).is_empty() and Achievements.gained(one, two, best).is_empty(), "changing bodies and back wins nothing again")
	two["a"]["n"] = 2
	check(Achievements.gained(one, two, best).size() == 1, "one more of the same is won too")

	check(Achievements.hard_faced(["cache-wall"]) == 0 and Achievements.hard_faced(["hard-faced-bit:a", "cache-wall", "hard-faced-bit:b"]) == 2, "every bit that is hard-faced counts, also a bot's")
	var hung := {"whole":true, "gone":false}
	var moved := {"first":false}
	check(Achievements.probes_born({}, 0, {}) == 0 and Achievements.probes_born(hung, 0, {}) == 1, "a finished probe counts")
	check(Achievements.probes_born({"whole":false}, 0, moved) == 1 and Achievements.probes_born({}, 0, {"first":true}) == 1, "and still does once the player lives in it, or has gone back")
	check(Achievements.probes_born(hung, 0, moved) == 2 and Achievements.probes_born(hung, 1, moved) == 3, "so the next one is won too")

	# Everything the game can make has words of its own.
	for recipe in sim.get_fabricator(FabSpec["id"])["recipes"]:
		check(recipe == "hard-faced-bit" or Achievements.FITTED.has(recipe), "the fabricator's %s has words" % recipe)
	for piece in sim.get_salvage(0)["parts"]:
		check(Achievements.CAST.has(String(piece["id"])), "the cast %s has words" % piece["id"])
	var listed := Achievements.read(eye)
	for id in Achievements.GREAT:
		check(listed.has(id), "%s is watched for" % id)
	for id in listed:
		var spot: String = listed[id]["part"]
		check(not String(listed[id]["title"]).is_empty() and not String(listed[id]["line"]).is_empty() and (spot.is_empty() or stage.ProbePlan.SPOTS.has(spot)), "%s can be shown" % id)

	# The sounds: every hit falls inside its fanfare, and a new player hears them.
	for id in Sounds.STYLES:
		for great in [false, true]:
			var forms := {}
			for turn in 12:
				forms[Sounds.pick(id, great, turn)] = true
			check(forms.size() >= (12 if id == "mix" and not great else 6 if id == "mix" else 1 if great else 2), "%s takes turns: %s" % [id, forms.keys()])
			for name in forms:
				var length := Files.stream(name).get_length()
				check(length > Sounds.hits(great)[-1] + 3.0 and length < 12.0, "%s leaves time to ring: %.1f s" % [name, length])
	check(not cues.enabled and not cues.chosen, "a fresh start has not chosen about sound")
	celebrate([win("tray", "0.0 kg", "0.5 kg")], 0.5)
	check(cues.wins_heard == 1 and cues.wins.playing, "and still hears the horns")
	check(stage.showing and stage.banner.modulate.a == 0.0, "the light rises before the banner lands")
	celebrate([win("tray", "0.0 kg", "0.5 kg")], 2.2)
	check(stage.banner.modulate.a > 0.9 and stage.title.text == "Storage tray" and stage.stat.text == "Room: 0.0 kg → 0.5 kg" and stage.hint.visible, "it says what is new and what it changed: " + stage.stat.text)
	check(stage.plan.visible and stage.plan.selected == "core" and stage.paper.size() > 50, "the part is shown on the probe, under falling paper")
	var heard: int = cues.wins_heard
	cues.set_enabled(true)
	celebrate([win("tray")], 0.1)
	check(cues.wins_heard == heard + 1 and not stage.hint.visible, "with sound on it is heard, without the hint")
	cues.set_enabled(false)
	celebrate([win("tray")], 0.1)
	check(cues.wins_heard == heard + 1 and not cues.wins.playing, "a player who turned sound off hears nothing")
	cues.set_enabled(true)
	cues.wins_picker.item_selected.emit(0)
	celebrate([win("tray")], 0.1)
	check(cues.wins_heard == heard + 1, "nor one who muted the fanfares")
	cues.wins_picker.item_selected.emit(3)
	for i in Sounds.STYLES.size():
		cues.set_wins_style(i)
		check(cues.trial.playing, "choosing a sound plays it")
		celebrate([win("tray")], 0.1)
		check(cues.wins.stream == Files.stream(Sounds.pick(Sounds.STYLES.keys()[i], false, stage.turn - 1)) and cues.wins.playing and not cues.trial.playing, "and the next upgrade is heard with it: " + cues.wins_style)
	cues.set_wins_style(0)

	# A great one, and several at once.
	celebrate([win("tray"), win("drive"), win("cache"), win("station"), win("scout"), win("tender")], 5.5)
	check(stage.great and stage.title.text == "Ground drive" and stage.landed == 3, "the great one leads, with all its hits")
	check(stage.also.visible and stage.also.text.contains("Storage tray") and stage.also.text.ends_with("and 2 more"), "the others are named with it: " + stage.also.text)

	# It never stands between a click and a button.
	var t = eye.terminal
	t.show_module("Power")
	t.menu.show()
	for size in [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = size
		await process_frame
		await process_frame
		celebrate([win("drive"), win("tray"), win("cache")], 5.0)
		for i in 3:
			await process_frame
		for i in 20:
			stage.play(1.0/60.0)
		var shown: Rect2 = Rect2(stage.banner.position + stage.banner.pivot_offset*(1.0 - stage.banner.scale.x), stage.banner.size*stage.banner.scale.x)
		check(Rect2(Vector2.ZERO, Vector2(size)).encloses(shown), "the banner fits %s: %s" % [size, shown])
		check(shown.size.y < size.y*0.5, "and leaves half of it free: %s" % shown)
	root.size = Vector2i(1280, 720)
	await process_frame
	var all := [stage.banner, stage.light, stage.falling]
	while not all.is_empty():
		var control: Control = all.pop_back()
		check(control.mouse_filter == Control.MOUSE_FILTER_IGNORE and control.focus_mode == Control.FOCUS_NONE, "%s lets clicks through" % control)
		all.append_array(control.get_children().filter(func(c): return c is Control))
	var under := Button.new()
	t.menu.add_child(under)
	var pressed := [0]
	under.pressed.connect(func(): pressed[0] += 1)
	await process_frame
	celebrate([win("drive")], 3.0)
	click(stage.banner.position + stage.banner.pivot_offset)
	check(pressed[0] == 1, "a click on the banner presses the button behind it")
	check(stage.closed, "and sends the banner away")
	for i in 30:
		stage.play(1.0/60.0)
	check(not stage.banner.visible and stage.showing and cues.wins.playing, "while the paper and the cheer go on")
	under.queue_free()
	celebrate([win("drive")], 3.0)
	var key := InputEventKey.new()
	key.keycode = KEY_TAB
	key.pressed = true
	stage._input(key)
	check(stage.closed, "a key does the same with the computer open")
	t.menu.hide()
	celebrate([win("drive")], 3.0)
	stage._input(key)
	check(not stage.closed, "driving on does not wave it away")
	celebrate([win("drive")], 60.0)
	check(not stage.showing and not stage.visible, "it ends by itself")

	# In a real game: what a saved game holds is not won again, and what is made next is.
	check(sim.load_json(FileAccess.get_file_as_string("res://earned_eye/dock_save.json")), "a game with a finished dock loads")
	stage.forget()
	stage.look()
	check(stage.waiting.is_empty() and Achievements.count(stage.best) > 10, "a loaded game celebrates nothing: %d built" % Achievements.count(stage.best))
	eye.route_optical_power(true)
	eye.departure_view.resumed = true
	var ordered := false
	for i in 3000:
		ordered = ordered or sim.make_at_dock("digger")      # once it has dug the iron for one
		sim.advance_ticks(10000000)
		stage.look()
		if not stage.waiting.is_empty():
			break
	check(ordered, "the dock starts a digger: " + String(sim.get_works()["digger_blocker"]))
	check(stage.waiting.size() == 1 and stage.waiting[0]["id"] == "digger", "the finished digger is an achievement: " + str(stage.waiting))
	stage.forget()
	stage.look()
	check(stage.waiting.is_empty(), "and not after loading the game that has it")
	eye.queue_free()
	await process_frame
	print("ACHIEVEMENTS_", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
