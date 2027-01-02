extends SceneTree
## Teach and Send Mk I (docs/TEACH_AND_SEND_MK1.md). First the native rules in one game:
## only true lessons, no gram made or lost, and a save that holds it. Then two real copies
## of the game: this one starts the second, they find each other on the network, one lets
## the other in, and they teach, send, refuse, lose the line and pick it up again.
const Scene = preload("res://earned_eye/awakening.tscn")
const Link = preload("res://earned_eye/play_link.gd")
const FAB := "crash-fab-a"
const HARD := "crash-outcrop-b"
const METAL := "metal:hull-alloy"
const ID := "parcel-0001"
const WHO := "player-0001"
var checks := 0
var failures := 0
var eye: Node
var role := "teacher"
var dir := ""

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--role="):
			role = a.trim_prefix("--role=")
		elif a.begins_with("--dir="):
			dir = a.trim_prefix("--dir=")
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("TOGETHER_FAIL ", role, ": ", label)

func same(a: float, b: float) -> bool:
	return absf(a - b) < 1e-6

static func saved(name: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://earned_eye/%s_save.json" % name))

## A game with a cache and a fabricator that never pressed a rock at 750 N, made from one that did.
static func untaught() -> String:
	var save := saved("team")
	var p: Dictionary = save["probes"][0]
	p.erase("opening_upgrades")
	for r in p["specimen_provenance"]:
		if r.has("crush_trials"):
			r["crush_trials"] = r["crush_trials"].filter(func(t): return t["force_n"] < 700.0)
	for s in p["opening_structures"]:
		if s["kind"] == "cache":
			s["capacity_kg"] = 30.0
	return text(save)

static func text(save: Dictionary) -> String:
	return JSON.stringify(save, "", true, true)

func rock_in_cache(rock: String) -> float:
	return float(eye.sim.get_parcel_stock().get("bulk:" + rock, 0.0))

func reloads(words: String) -> bool:
	var other = ClassDB.instantiate("EverwardSim")
	var ok: bool = other.load_json(words)
	if not other is RefCounted:
		other.free()
	return ok

## The save, with one thing in it changed.
func forged(change: Callable) -> String:
	var save: Dictionary = JSON.parse_string(eye.sim.save_json())
	change.call(save["probes"][0])
	return text(save)

func run() -> void:
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	eye.play_link.player_path = "user://test_player_%s.json" % role
	eye.play_link.my_id = Link.random_id()
	if role == "pupil":
		await pupil()
	else:
		native_rules()
		dock_rules()
		await teacher()
	print("TOGETHER %s %d checks, %d failures" % [role, checks, failures])
	eye.queue_free()
	await process_frame
	quit(1 if failures > 0 else 0)

func native_rules() -> void:
	var sim = eye.sim
	check(sim.load_json(FileAccess.get_file_as_string("res://earned_eye/recycler_save.json")), "the teacher's save loads")
	check(not JSON.parse_string(sim.save_json())["probes"][0].has("neighbour_v1"), "a game played alone writes nothing new")
	var lessons: Dictionary = sim.get_lessons()
	check(lessons.has("cache-wall") and lessons.has("fine-scan") and not lessons.has("recycler"), "it can teach what it has built, and nothing else")
	check(Array(lessons["cache-wall"][HARD]) == ["hard"], "the lesson names the rock and what is known of it")

	check(sim.load_json(untaught()), "the pupil's save loads")
	check(sim.get_known_recipes().is_empty(), "the pupil knows no recipe")
	check("Prove the rock hard" in sim.get_fabricate_blocker(0, FAB, "cache-wall", HARD), "and the bench refuses the rock")
	check(not sim.learn("cache-wall", {"crash-outcrop-a": ["hard"]}), "a lesson that is not true is refused")
	check(not sim.learn("cache-wall", {}) and not sim.learn("cache-wall", {HARD: 7}) and not sim.learn("cache-wall", {HARD: ["magic"]}) and not sim.learn("warp-drive", {HARD: ["hard"]}), "nonsense is refused")
	check(sim.get_neighbour()["taught"].is_empty(), "and leaves nothing behind")
	check(sim.learn("cache-wall", lessons["cache-wall"]), "a true lesson is taken")
	check(not sim.learn("cache-wall", lessons["cache-wall"]), "once")
	check(sim.get_fabricator(FAB)["rock_proven_hard"][HARD] and not "Prove" in sim.get_fabricate_blocker(0, FAB, "cache-wall", HARD), "the bench takes the rock now")
	check("starboard-arm" in sim.get_known_recipes() and not "insulated-lead" in sim.get_known_recipes(), "it opens what the same rock makes, not what needs another")
	check(eye.terminal.recovery.fab_rock("cache-wall") == HARD or sim.get_fabricator(FAB)["rock_proven_hard"][eye.terminal.recovery.fab_rock("cache-wall")], "the game picks a rock from the lesson")
	check(reloads(sim.save_json()), "a taught save loads")
	check(not reloads(forged(func(p): p["neighbour_v1"]["proofs"]["crash-outcrop-a"] = ["hard"])), "a save cannot claim a false lesson")

	# Rock and metal, gram by gram.
	var before := rock_in_cache(HARD)
	var room: float = 30.0 - sim.get_parcel_stock().values().reduce(func(a, b): return a + b, 0.0)
	check(sim.receive_parcel(ID, "bulk:" + HARD, 2.0) and same(rock_in_cache(HARD), before + 2.0), "a parcel lands in the cache")
	check(sim.receive_parcel(ID, "bulk:" + HARD, 2.0) and same(rock_in_cache(HARD), before + 2.0), "the same parcel twice adds nothing")
	check(not sim.receive_parcel("parcel-0002", "bulk:" + HARD, room) and "no room" in sim.get_receive_blocker("parcel-0002", "bulk:" + HARD, room), "what does not fit is refused")
	check(not sim.receive_parcel("parcel-0003", "bulk:crash-crag-z", 1.0) and not sim.receive_parcel("parcel-0003", "campaign-cell:x", 1.0) and not sim.receive_parcel("parcel-0003", "bulk:" + HARD, NAN) and not sim.receive_parcel("parcel-0003", "bulk:" + HARD, -1.0), "so is what is no parcel")
	check(sim.receive_parcel("parcel-0004", METAL, 12.0) and same(sim.get_inventory_kg(METAL), 12.0), "metal goes on board")
	check(reloads(sim.save_json()), "a save with gifts loads")
	check(not reloads(forged(func(p): p["neighbour_v1"]["received_kg"].erase(METAL))), "metal from nowhere is still refused")
	check(sim.send_parcel("parcel-0005", WHO, "bulk:" + HARD, 3.0) and same(rock_in_cache(HARD), before - 1.0), "a parcel leaves the cache")
	check(not sim.send_parcel("parcel-0005", WHO, "bulk:" + HARD, 1.0) and not sim.send_parcel("parcel-0006", WHO, "bulk:" + HARD, 500.0) and not sim.send_parcel("Bad Id!", WHO, "bulk:" + HARD, 1.0), "not twice, not more than there is, not under a bad name")
	check(reloads(sim.save_json()), "a save with a parcel on its way loads")
	check(not reloads(forged(func(p): p["neighbour_v1"]["outbox"][0]["kg"] = 150.0)), "a parcel cannot hold rock nobody dug")
	check(sim.settle_parcel("parcel-0005", false) and same(rock_in_cache(HARD), before + 2.0) and sim.get_neighbour()["outbox"].is_empty(), "refused, it comes back whole")
	check(sim.send_parcel("parcel-0007", WHO, METAL, 12.0) and sim.settle_parcel("parcel-0007", true) and same(sim.get_inventory_kg(METAL), 0.0), "taken, it is gone")

	# What the other game may have is not taken back by hand, or it would be in both.
	check(sim.send_parcel("parcel-0008", WHO, "bulk:" + HARD, 1.0) and sim.tell_parcel("parcel-0008"), "a parcel is told of")
	check(not sim.take_back_parcel("parcel-0008") and not eye.play_link.take_back("parcel-0008") and same(rock_in_cache(HARD), before + 1.0), "it waits for its answer")
	check(sim.load_json(sim.save_json()) and not sim.take_back_parcel("parcel-0008"), "also after a load")
	check(sim.settle_parcel("parcel-0008", false) and same(rock_in_cache(HARD), before + 2.0), "the answer settles it")
	check(sim.send_parcel("parcel-0009", WHO, "bulk:" + HARD, 1.0) and eye.play_link.take_back("parcel-0009") and same(rock_in_cache(HARD), before + 2.0), "one nobody heard of comes straight back")

	# A refused parcel finds no room, and comes home later, with nobody else there.
	var full: float = 30.0 - sim.get_parcel_stock().values().reduce(func(a, b): return a + b, 0.0)
	check(sim.send_parcel("parcel-0010", WHO, "bulk:" + HARD, 2.0) and sim.receive_parcel("parcel-0011", "bulk:crash-outcrop-a", full + 1.5), "the cache fills up meanwhile")
	check(not sim.settle_parcel("parcel-0010", false) and sim.get_neighbour()["outbox"].size() == 1, "no room: it waits outside")
	eye.play_link.bring_back(1.0)
	check(sim.get_neighbour()["outbox"].size() == 1, "and goes on waiting")
	check(sim.send_parcel("parcel-0012", WHO, "bulk:crash-outcrop-a", full + 1.5) and sim.settle_parcel("parcel-0012", true), "room is made")
	eye.play_link._process(1.0)
	check(eye.play_link.state == "off" and sim.get_neighbour()["outbox"].is_empty() and same(rock_in_cache(HARD), before + 2.0), "it comes home while playing alone")
	var words: String = sim.save_json()
	check(sim.load_json(words) and sim.get_neighbour()["received_kg"].size() == 3 and Array(sim.get_neighbour()["taught"]) == ["cache-wall"], "the save remembers it all")
	check(sim.receive_parcel(ID, "bulk:" + HARD, 2.0) and same(rock_in_cache(HARD), before + 2.0), "and that the parcel was unpacked")

	# The point of it all: the pupil builds the part, and never pressed a rock at 750 N.
	var route = eye.terminal.recovery
	eye.set_survival_circuit(2, true)
	eye.step(0.05)
	eye.route_optical_power(true)
	for i in range(400):
		if route.fab_request_blocker("fabricate", "cache-wall").is_empty() and route.state != "blocked":
			break
		eye.step(1.0)
	route.start_fab_job("fabricate", "cache-wall")
	for i in range(4000):
		if sim.get_fabricator(FAB)["cache_wall"]:
			break
		eye.step(0.25)
	check(sim.get_fabricator(FAB)["cache_wall"], "the taught part is built: " + route.message)
	check(sim.get_lessons().has("cache-wall"), "and can be taught onwards")
	check(reloads(sim.save_json()), "a save with a taught part loads")
	check(not reloads(forged(func(p): p.erase("neighbour_v1"))), "but not without the lesson")

	# The shapes of the wire.
	var box := PackedByteArray([3, 0, 0, 0, 97, 98, 99])
	check(Link.take_messages(StreamPeerTCP.new(), box) == null, "words that are no message end the talk")
	check(Link.take_messages(StreamPeerTCP.new(), PackedByteArray([255, 255, 255, 255, 0])) == null, "so does one that is far too long")
	check(Link.take_messages(StreamPeerTCP.new(), PackedByteArray([9, 0, 0, 0, 1])) == [], "half a message waits")
	check(Link.is_id("abc-12345") and not Link.is_id("../../etc") and not Link.is_id("ABCDEFGH") and not Link.is_id(12345678), "names of parcels and players are plain")

func works() -> Dictionary:
	return eye.sim.get_works()

## Better Together Mk I (docs/BETTER_TOGETHER_MK1.md): charge, the dock's stores and studying with a friend.
func dock_rules() -> void:
	var sim = eye.sim
	check(sim.load_json(untaught()), "on the ground again")
	var full: float = sim.get_stored_energy_j()
	check(not sim.get_parcel_stock().has("charge") and "beside each other" in sim.get_send_blocker("charge", 1.0) and not sim.send_parcel("parcel-1001", WHO, "charge", 1.0), "charge needs somebody beside you")
	sim.set_company(true, 1.0)
	check(sim.send_parcel("parcel-1001", WHO, "charge", 2.0) and same(sim.get_stored_energy_j(), full - 2000.0), "side by side it leaves the battery")
	check(reloads(sim.save_json()) and sim.settle_parcel("parcel-1001", false) and same(sim.get_stored_energy_j(), full), "refused, it comes back")
	check(not sim.send_parcel("parcel-1002", WHO, "charge", full / 1000.0 - 1.0), "nobody can give the last of it")
	check("dock" in sim.get_receive_blocker("parcel-1003", "dock:iron", 5.0), "without a dock nothing for a dock comes in")
	check(not sim.puff_hand(), "no drill, no puff")

	check(sim.load_json(FileAccess.get_file_as_string("res://earned_eye/star_save.json")), "a control center in orbit")
	check(not sim.get_parcel_stock().keys().any(func(k): return k.begins_with("bulk:")) and sim.get_parcel_stock().has("dock:gas"), "the dock's stores can be sent, the cache on the ground cannot")
	var gas: float = sim.get_parcel_stock()["dock:gas"]
	check(sim.receive_parcel("parcel-1004", "dock:iron", 200.0) and same(sim.get_parcel_stock()["dock:iron"], 200.0), "iron arrives in the dock")
	check(reloads(sim.save_json()) and not reloads(forged(func(p): p["neighbour_v1"]["received_kg"]["dock:iron"] = 5.0; p["orbit_v1"]["dock"]["iron_kg"] = 1.0e5)), "a save with it loads, and iron from nowhere does not")
	check(sim.send_parcel("parcel-1005", WHO, "dock:gas", 50.0) and same(sim.get_parcel_stock()["dock:gas"], gas - 50.0) and reloads(sim.save_json()) and sim.settle_parcel("parcel-1005", true), "gas leaves it")

	# A step of a program takes 900 s alone. A friend who knows it makes that a quarter.
	check(sim.study_program("dig"), "a program is taken up: " + str(works()["center"]["programs"]))
	var start: String = sim.save_json()
	var alone := study_s()
	check(sim.load_json(start), "again")
	sim.set_company(false, 4.0)
	var taught := study_s()
	check(absf(alone / taught - 4.0) < 0.2, "taught, it takes a quarter of the time: %.0f and %.0f s" % [alone, taught])
	check(reloads(sim.save_json()), "and the save is believed")
	check(not reloads(forged(func(p): p["neighbour_v1"]["lent_s"] = 1.0e9)), "but not one that claims more help than there was time for")

	# Seen from this game: the other one beside the same dock.
	eye.route_optical_power(true)
	eye.step(0.02)
	var link = eye.play_link
	link.state = "linked"
	link.other = {"id": WHO, "name": "Kim"}
	link.theirs = {"center": 2, "steps": {"dig": 9}}
	link.hear_here(JSON.parse_string(JSON.stringify(link.my_place())))
	check(same(link.apart(), 0.0), "the same place is found again: %s" % [link.here])
	link.met = [WHO]
	link.keep_company(0.1)
	check(link.near and link.companion.visible and link.companion.aft != null and link.companion.front.global_position.distance_to(eye.wreck_model.global_position) > 8.0, "the other ship is drawn whole, and not inside this one")
	link.hear_here({"place": "orbit:3", "p": [0, 0, 0], "q": [0, 0, 0, 1]})
	link.keep_company(0.1)
	check(not link.near and not link.companion.visible, "at another rock it is not here")
	for bad in [{}, {"place": 7}, {"place": "ground", "p": [1, 2], "q": [0, 0, 0, 1]}, {"place": "ground", "p": [1, 2, "x"], "q": [0, 0, 0, 1]}, {"place": "ground", "p": [1, 2, 3], "q": [0, 0, 0, 0]}]:
		link.hear_here(bad)
		check(link.here.is_empty(), "nonsense places are nowhere: %s" % bad)
	link.state = "off"
	link.other = {}
	link.theirs = {}
	link.keep_company(0.1)

func study_s() -> float:
	var before := int(works()["center"]["programs"][0]["done"])
	var t := 0.0
	while int(works()["center"]["programs"][0]["done"]) == before and t < 2000.0:
		eye.sim.advance_ticks(5_000_000)
		t += 5.0
	return t

func until(what: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not what.call():
		if Time.get_ticks_msec() > end:
			return false
		await process_frame
	return true

func screen() -> Node:
	eye.terminal.menu.show()
	eye.terminal.show_module("Together")
	return eye.terminal.together

func told(name: String) -> bool:
	return FileAccess.file_exists(dir.path_join(name))

func tell(name: String, words := "") -> void:
	var f := FileAccess.open(dir.path_join(name + ".part"), FileAccess.WRITE)
	f.store_string(words)
	f.close()
	DirAccess.rename_absolute(dir.path_join(name + ".part"), dir.path_join(name))

func teacher() -> void:
	var link = eye.play_link
	check(eye.sim.load_json(FileAccess.get_file_as_string("res://earned_eye/recycler_save.json")), "the teacher's world is back")
	eye.route_optical_power(true)
	check(link.server == null and link.ear == null, "the network is untouched until the player asks")
	var s = screen()
	check(s.visible and s.start_button.is_visible_in_tree() and not s.stop_button.visible, "the screen offers to begin")
	s.name_edit.text = " "
	s.start()
	check(link.state == "off" and "name" in s.note.text, "it wants a name first")
	s.name_edit.text = "Jo"
	s.start()
	check(link.state == "open" and s.searching.is_visible_in_tree(), "it looks for the other player")

	# Somebody else's program knocks and talks nonsense.
	var stranger := StreamPeerTCP.new()
	stranger.connect_to_host("127.0.0.1", link.port)
	await until(func(): stranger.poll(); return stranger.get_status() == StreamPeerTCP.STATUS_CONNECTED, 5.0)
	stranger.put_data("GET / HTTP/1.1\r\n\r\n".to_utf8_buffer())
	check(await until(func(): stranger.poll(); return stranger.get_status() != StreamPeerTCP.STATUS_CONNECTED, 5.0) and link.state == "open", "a stranger is shown the door")

	dir = OS.get_cache_dir().path_join("everward-together-%s" % Link.random_id())
	DirAccess.make_dir_recursive_absolute(dir)
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://earned_eye/test_play_together.gd", "--log-file", dir.path_join("log.txt"), "--", "--role=pupil", "--dir=" + dir])
	check(pid > 0, "the second game starts")
	check(await until(func(): return link.state == "asked", 90.0), "the other game finds this one and knocks")
	s.refresh()
	check("Sam" in s.asking.text and s.let_in_button.is_visible_in_tree() and "Sam" in eye.last_command, "the player is asked, by name")
	check(link.theirs.is_empty(), "nothing is said before the answer")
	s.let_in_button.pressed.emit()
	check(await until(func(): return link.state == "linked" and not link.theirs.is_empty(), 10.0), "they are linked")
	check(await until(func(): return link.theirs.get("playing", false), 20.0) and link.theirs["knows"] == [], "it shows what the other can do: nothing yet")

	s.refresh()
	check(s.lesson_buttons.has("cache-wall") and not s.lesson_buttons["cache-wall"].disabled, "the cache wall can be taught")
	s.lesson_buttons["cache-wall"].pressed.emit()
	check(await until(func(): return "cache-wall" in link.theirs.get("knows", []), 15.0), "the other learned it")
	check(eye.achievement_show.waiting.any(func(w): return w["id"] == "lesson-cache-wall" and "YOU TAUGHT SAM" == w["kicker"]) or eye.achievement_show.showing, "there is a fanfare here")
	s.refresh()
	check(s.lesson_buttons["cache-wall"].disabled and s.lesson_buttons["cache-wall"].text == "They know how", "and it need not be taught twice")

	var had := rock_in_cache(HARD)
	s.cargo.select(s.cargo_keys.find("bulk:" + HARD))
	s.fit_amount()
	s.amount.value = 3.0
	s.send()
	check(same(rock_in_cache(HARD), had - 3.0), "three kilograms leave the cache")
	check(await until(func(): return eye.sim.get_neighbour()["outbox"].is_empty(), 15.0) and same(rock_in_cache(HARD), had - 3.0), "and are taken in")
	s.amount.value = 25.0
	s.send()
	check(same(rock_in_cache(HARD), had - 28.0), "far too much leaves as well")
	check(await until(func(): return eye.sim.get_neighbour()["outbox"].is_empty(), 15.0) and same(rock_in_cache(HARD), had - 3.0), "and comes back whole")
	check("no room" in link.log[0], "with the reason: " + link.log[0])

	# The line drops with a parcel half way, and the other game walks back in by itself.
	link.peer.disconnect_from_host()
	eye.sim.send_parcel("parcel-in-the-dark", link.other["id"], "bulk:" + HARD, 0.5)
	check(await until(func(): return link.state == "lost", 10.0), "a dropped line is noticed")
	check(await until(func(): return link.state == "linked", 20.0), "and picked up again without asking")
	check(await until(func(): return eye.sim.get_neighbour()["outbox"].is_empty(), 15.0) and same(rock_in_cache(HARD), had - 3.5), "the parcel arrives after all")
	check(reloads(eye.sim.save_json()), "the teacher's game can be saved and loaded")

	# Both stand at the crash site: they meet, and work goes faster.
	check(await until(func(): return link.near, 15.0), "the two are side by side")
	check(link.companion.visible and link.tag.text.begins_with("Sam") and link.companion.front.global_position.distance_to(eye.wreck_model.global_position) > 3.0, "the other probe stands beside this one")
	check(link.other["id"] in link.met and link.bonuses().size() == 1, "the meeting is remembered")
	eye.terminal.menu.hide()
	tell("sent")
	check(await until(func(): return not link.their_drill().is_empty(), 90.0), "the other one drills, and it is seen here")
	var e := InputEventKey.new()
	e.keycode = KEY_E
	e.pressed = true
	check(await until(func(): return eye.hand_drill.visible and eye.hand_drill.helping, 5.0) or eye.hand_drill.press(true), "the gauge of the other drill is here")
	root.push_input(e)
	check(link.here.get("hand", {}).get("wait", 0.0) > 0.0, "E sends a puff")
	check(await until(func(): return told("result"), 30.0), "the other game reports")
	check(await until(func(): return link.state == "open", 10.0) and "stopped" in link.note, "it says goodbye, and the door stays open")
	link.close_door()
	check(link.state == "off" and not link.server.is_listening(), "closed, nothing listens")
	var result: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("result"))) if told("result") else null
	check(result is Dictionary and result["failures"] == 0, "the other game is content")
	if failures > 0:
		print(FileAccess.get_file_as_string(dir.path_join("log.txt")))
	await until(func(): return not OS.is_process_running(pid), 15.0)
	if OS.is_process_running(pid):
		OS.kill(pid)
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)

func pupil() -> void:
	var link = eye.play_link
	var fresh: String = eye.sim.save_json()
	check(eye.sim.load_json(untaught()), "the pupil's save loads")
	eye.route_optical_power(true)
	var had := rock_in_cache(HARD)
	var s = screen()
	s.name_edit.text = "Sam"
	s.start()
	check(await until(func(): return link.found.values().any(func(f): return f["name"] == "Jo"), 20.0), "it finds the other game by itself")
	s.refresh()
	check(s.found_rows.get_child_count() > 0 and "Jo" in s.found_rows.get_child(0).text, "and lists it by name")
	s.found_rows.get_child(0).pressed.emit()
	check(await until(func(): return link.state == "linked", 20.0), "it is let in")
	check(await until(func(): return "cache-wall" in eye.sim.get_known_recipes(), 30.0), "it learns the cache wall")
	check(eye.achievement_show.waiting.any(func(w): return w["kicker"] == "JO TAUGHT YOU") or eye.achievement_show.showing, "with a fanfare here too")
	check(await until(func(): return told("sent"), 60.0), "the other side is done")
	check(same(rock_in_cache(HARD), had + 3.5), "exactly what was sent is here: %.3f" % (rock_in_cache(HARD) - had))
	check(same(eye.sim.get_neighbour()["received_kg"].get("bulk:" + HARD, 0.0), 3.5), "and written down")
	check(reloads(eye.sim.save_json()), "the pupil's game can be saved and loaded")
	# A first sample, cut with the other one beside it.
	check(eye.sim.load_json(fresh), "a new game")
	eye.route_optical_power(true)
	eye.terminal.show_module("Recovery")
	eye.terminal.recovery.outcrop_button.pressed.emit()
	eye.terminal.menu.hide()
	check(await until(func(): eye.step(0.05); return bool(eye.sim.get_hand()["fits"]), 60.0), "the arm goes to work: " + eye.terminal.recovery.message)
	check(await until(func(): eye.step(0.002); return link.puffs > 0 or "blew" in eye.hand_drill.news, 30.0), "and the other one's puff arrives")
	tell("result", JSON.stringify({"checks": checks, "failures": failures}))
	s.stop_button.pressed.emit()
	check(link.state == "off", "it stops")
	check(await until(func(): return link.leaving.is_empty(), 10.0), "and hangs up once the goodbye is heard")
