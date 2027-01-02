extends SceneTree
## Old Wrecks Mk I in the game (docs/OLD_WRECKS_MK1.md): the card alone leads from the great rock up
## to the two old ships, to everything that can be found there, and through both records.
const Scene = preload("res://earned_eye/awakening.tscn")
const Notes = preload("res://earned_eye/old_wreck_notes.gd")
const Achievements = preload("res://earned_eye/achievements.gd")
var checks := 0
var failures := 0
var eye: Node

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("OLD_WRECKS_FAIL ", label)

func press(code: int, down := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	eye._unhandled_key_input(event)

func wait(seconds: float) -> void:
	for i in range(int(seconds*10.0)):
		eye.step(0.1)
		eye.sync_hull()

func next() -> String:
	eye.terminal.refresh()
	return eye.terminal.guidance.text

## The picture is what the hull meets: nothing bigger than the torn lips round the heart stands out of it, and no solid part is missing.
func same_wrecks(ones: Node3D) -> void:
	var limbs: Array = eye.sim.get_wreck_limbs()
	var worst := 0.0
	var where := ""
	var corners := 0
	for part in ["Grown", "Pale", "Clear", "Core", "Gold"]:
		var at: PackedVector3Array = ones.get_node(part).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in range(0, at.size(), 7):
			var gap := INF
			for l in limbs:
				for k in range(l["points"].size() - 1):
					var a: Vector4 = l["points"][k]
					var b: Vector4 = l["points"][k + 1]
					var from := Vector3(a.x, a.y, a.z)
					var way := Vector3(b.x, b.y, b.z) - from
					var u := clampf((at[i] - from).dot(way)/way.length_squared(), 0.0, 1.0)
					gap = minf(gap, at[i].distance_to(from + way*u) - lerpf(a.w, b.w, u))
			if gap > worst:
				worst = gap
				where = "%s at %s" % [part, at[i]]
			corners += 1
	check(worst < 3.0 and corners > 3000, "the picture stands %.2f m out of what is solid: %s (%d corners)" % [worst, where, corners])

## As often as the record knocks or shines, seen from outside.
func count_beats(light: OmniLight3D) -> int:
	var most := 0
	for turn in range(2):
		var n := 0
		var high := false
		var dark := 0.0
		for i in range(400):
			eye.step(0.02)
			eye.sync_hull()
			var bright := light.light_energy > 1.6
			if bright and not high:
				n += 1
				dark = 0.0
			high = bright
			dark += 0.02
			if dark > 1.6:
				break
		most = maxi(most, n)
		if n == 0:
			wait(0.5)
	return most

var words := RegEx.create_from_string("press (Y|J|T|H)\\b|[Hh]old (W|A|D|Z|C|R|F|Space|the up arrow|the down arrow)")
var codes := {"Y":KEY_Y, "J":KEY_J, "T":KEY_T, "H":KEY_H, "W":KEY_W, "A":KEY_A, "D":KEY_D, "Z":KEY_Z, "C":KEY_C, "R":KEY_R, "F":KEY_F, "Space":KEY_SPACE, "the up arrow":KEY_UP, "the down arrow":KEY_DOWN}
var order: Array = []
## Does what the card says until this is so.
func as_told(done: Callable, most := 900.0) -> float:
	var clock := 0.0
	var hits := 0.0
	var flight = eye.free_flight
	while clock < most:
		var text := next()
		eye.terminal.menu.hide()
		if done.call():
			break
		if "--talk" in OS.get_cmdline_user_args() and absf(fposmod(clock, 12.0)) < 0.3:
			print("%.0f  %s | %s" % [clock, text.get_slice("NOW: ", 1), flight.prompt()])
		hits = maxf(hits, float(eye.flying_free["bump_mps"]))
		if "count, then press Y" in text:
			var id: String = flight.old_goal
			if not id in order:
				order.append(id)
				if order.size() == 1:          # a wrong number first: it asks again, and nothing is lost
					press(KEY_Y)
					wait(2.6)
					check("not its number" in next(), "a wrong answer is told: " + next())
					eye.terminal.menu.hide()
			var n := count_beats(flight.old_ones.heart_light if id == "heart" else flight.old_ones.core_light)
			check(n == int(flight.trace(id)["beats"]), "%s can be counted: %d" % [id, n])
			for i in range(n):
				press(KEY_Y)
				wait(0.5)
			wait(2.4)
			clock += 20.0
			continue
		var told := words.search(text)
		if told == null:
			wait(0.5)
			clock += 0.5
			continue
		if told.get_string(2) != "":
			press(codes[told.get_string(2)])
			wait(0.3)
			press(codes[told.get_string(2)], false)
			clock += 0.3
			continue
		press(codes[told.get_string(1)])
		wait(0.3)
		clock += 0.3
		for i in range(6000):
			if not eye.time_lapse.active:
				break
			eye.step(0.1)
			if i % 20 == 0:
				eye.sync_hull()
	check(clock < most, "the card led there: " + next())
	check(hits < 0.6, "it never strikes anything hard: %.2f m/s" % hits)
	return clock

## Floating Ring Mk I (docs/FLOATING_RING_MK1.md): what the pale ship knew, made, tried and trusted, led by the card.
func ring_for_the_engine() -> void:
	var sim = eye.sim
	var flight = eye.free_flight
	check("press O" in next() and flight.ring()["can"], "the card says that something can be built: " + next())
	eye.terminal.menu.hide()
	var plain_need := float(sim.get_voyage()["places"][0]["need_kg"])
	press(KEY_O)
	var notes: CanvasLayer = eye.wreck_notes
	check(notes.build_button != null and eye.get_viewport().gui_get_focus_owner() == notes.build_button, "its button is ready under the hand")
	notes.build_button.pressed.emit()
	check(notes.build_button == null and sim.get_old_wrecks()["ring"]["asked"], "one press orders it")
	notes.close()
	wait(1.0)
	check("press J" in next() and ("dock has iron" in next() or "being made" in next()), "and the card goes on: " + next())
	eye.terminal.menu.hide()
	press(KEY_J)
	eye.voyage_desk.rows[0]["go"].pressed.emit()
	wait(0.2)
	as_told(func(): return sim.get_voyage()["home"])
	as_told(func(): return flight.ring()["made"])
	check(flight.ring()["made"], "at home it is made")
	wait(0.5)
	check(flight.float_ring != null and flight.float_ring.visible and flight.float_ring.get_parent() == flight.aft, "and it floats round the engine")
	if not flight.ring()["proven"]:
		as_told(func(): return flight.ring()["proven"])
		check(flight.ring_watched, "the dock's eye watched its first fire")
	press(KEY_SPACE)
	wait(8.0)
	press(KEY_SPACE, false)
	check(int(Achievements.read(eye)["float-ring"]["n"]) == 1 and not "ring" in next(), "it counts as won, and the card moves on: " + next())
	eye.terminal.menu.hide()
	# The line under the picture, the heat, letting go and rising again.
	press(KEY_W)
	wait(2.0)
	check(flight.ring()["holds"] and "% hot" in flight.prompt() and flight.float_ring.hold > 0.9, "it holds while W is down: " + flight.prompt())
	for i in range(200):
		if flight.ring()["dropped"]:
			break
		wait(0.1)
	wait(1.0)
	check(flight.ring()["dropped"] and "Ring down" in flight.prompt() and flight.float_ring.up < 0.1 and flight.fire.strength > 0.9, "too hot, it lies down, and the engine burns on: " + flight.prompt())
	press(KEY_W, false)
	press(KEY_SPACE)
	wait(70.0)
	press(KEY_SPACE, false)
	check(not flight.ring()["dropped"] and flight.float_ring.up > 0.9, "cool again, it rises")
	var kept: String = sim.save_json()
	if "--keep" in OS.get_cmdline_user_args():
		FileAccess.open("user://ring_save.json", FileAccess.WRITE).store_string(kept)
	check(sim.load_json(kept) and sim.save_json() == kept and sim.get_old_wrecks()["ring"]["proven"], "and the save keeps it")
	check(plain_need > 0.0, "the ways have a price")

func run() -> void:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	var sim = eye.sim
	check(sim.load_json(FileAccess.get_file_as_string("res://earned_eye/told_save.json")), "the game saved with the family's news loads")
	check(sim.get_old_wrecks().is_empty() and not "\"wrecks\"" in sim.save_json(), "nothing is known of them, and nothing is saved")
	eye.departure_view.resumed = true
	eye.route_optical_power(true)
	eye.terminal.menu.hide()
	for key in ["shown_lit", "shown_awake", "shown_gone"]:
		eye.departure_view.set(key, true)
	wait(3.0)
	var flight = eye.free_flight
	press(KEY_Y)
	check("yard" in eye.last_command and not flight.to_old, "at home Y belongs to the shipyard")
	eye.last_command = ""
	# Gas for the way there and back first.
	sim.keep_station(true)
	for i in range(4000):
		if String(sim.get_voyage()["places"][3]["blocker"]).is_empty():
			break
		sim.advance_ticks(20000000)
	sim.keep_station(false)
	wait(0.2)
	press(KEY_J)
	check("two glints" in eye.voyage_desk.note.text, "the list of places hints at them: " + eye.voyage_desk.note.text)
	eye.voyage_desk.rows[3]["go"].pressed.emit()
	wait(0.2)
	as_told(func(): return int(sim.get_voyage()["at"]) == 2 and not sim.get_voyage()["under_way"])
	wait(1.0)
	check("Two long shapes" in next() and "press Y" in eye.terminal.guidance.text, "there they are, on the card: " + eye.terminal.guidance.text)
	eye.terminal.menu.hide()
	check(flight.old_ones != null and flight.old_ones.visible and sim.get_old_wrecks()["here"], "and in the sky")
	same_wrecks(flight.old_ones)
	check(flight.flying_keys().any(func(k): return k[0] == "Y") and not flight.flying_keys().any(func(k): return k[0] == "O"), "Y is in the row of keys, and there are no notes yet")
	press(KEY_Y)
	wait(0.2)
	check(flight.to_old and not flight.arrived(), "Y takes them for the goal")
	press(KEY_Y)
	wait(0.2)
	check(not flight.to_old, "and gives them up again")
	var took := as_told(func(): return int(sim.get_old_wrecks()["known"]) > 0)
	check("sixty thousand" in next() or sim.get_old_wrecks()["traces"].any(func(q): return q["done"]), "the card tells what was found: " + next())
	eye.terminal.menu.hide()
	check(int(Achievements.read(eye)["old-wrecks"]["n"]) == 1, "and it counts as a great find")
	press(KEY_O)
	check(eye.wreck_notes.visible and eye.wreck_notes.list.get_child_count() > 0 and eye.get_viewport().gui_get_focus_owner() == eye.wreck_notes.close_button, "O opens the notes")
	eye.wreck_notes.close_button.pressed.emit()
	check(not eye.wreck_notes.visible, "and its button closes them")
	# A save in the middle keeps what is known, and is the same when loaded.
	var half: String = sim.save_json()
	check(sim.load_json(half) and sim.save_json() == half, "the game saves and loads among them")
	eye.departure_view.resumed = true
	flight.to_old = false
	wait(1.0)
	took += as_told(func(): return sim.get_old_wrecks()["all"])
	check(order.size() == 2, "both records asked, and were answered: " + str(order))
	wait(0.5)
	check("Both records end" in next(), "and the card ends with what neither says: " + next())
	eye.terminal.menu.hide()
	var notes := Notes.entries(sim.get_old_wrecks())
	check(notes.size() == 10, "ten notes: %d" % notes.size())
	# What the owner has not decided, the game does not tell.
	var all := " ".join(notes.map(func(e): return " ".join(e))).to_lower()
	check("nobody has told you" in all and not "because of the war" in all and not "began the war" in all and not "offspring" in all and not "children" in all, "the cause of the war stays open, and so do the Veyrith's young")
	check("veyrith" in all and "aethren" in all and not "evil" in all and not "enem" in all, "both have a name, and neither is the villain")
	check(int(Achievements.read(eye)["old-record"]["n"]) == 2 and int(Achievements.read(eye)["old-whole"]["n"]) == 1, "the finds are counted")
	check(not flight.to_old and not flight.flying_keys().any(func(k): return k[0] == "Y"), "there is nothing left to fly to")
	ring_for_the_engine()
	# The thinking in a frame must stay small.
	var t0 := Time.get_ticks_usec()
	for i in range(50):
		eye.step(1.0/60.0)
	print("OLD_WRECKS_DONE %d checks, %d failures; %.0f s among them, %.1f ms a step" % [checks, failures, took, (Time.get_ticks_usec() - t0)/50000.0])
	eye.queue_free()
	await process_frame
	quit(1 if failures > 0 else 0)
