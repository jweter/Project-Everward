extends "res://earned_eye/test_new_worlds.gd"
## Lost Colonies Mk I in the game (docs/LOST_COLONIES_MK1.md): an old record names a world; there the
## card leads to a house, to its three ends, and to the one that is alive; a number is counted and
## given back, and the house wakes. Once for each of the two peoples. With --keep, a save is written
## before each house is found, before the answer, and after it.
const Words := preload("res://earned_eye/lost_colony_words.gd")

func house() -> Dictionary:
	return info().get("colony", {})

func keep(what: String) -> void:
	if "--keep" in OS.get_cmdline_user_args():
		FileAccess.open("user://colony-%s.json" % what, FileAccess.WRITE).store_string(eye.sim.save_json())

func at(place: Vector3) -> Vector2:
	return Vector2(place.x, place.z)

func far_from(place: Vector3) -> float:
	return at(place).distance_to(at(info()["rover"]))

## Both records answered, as if the player had been at the old wrecks.
func told(json: String) -> String:
	var more := '"voyage":{"at":"-1", "to":"-2", "left_s":0, "road":[0, 0, 0], "side":[0, 0, 0], "reached":false, "relief_s":0, "been":[false, false, true, false], "dug_kg":[0, 0, 0, 0]}, "wrecks":{"look_s":{"heart":5, "core":5}, "answered":["heart", "core"]}, '
	var spot := json.find("{", json.find('"orbit_v1"')) + 1
	return json.insert(spot, more)

func run() -> void:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	view = eye.new_view
	desk = eye.new_world_desk
	var start := FileAccess.get_file_as_string("res://earned_eye/told_save.json")
	check(eye.sim.load_json(start), "the game in which the family has told about the light loads")
	check(eye.sim.load_json(told(start)), "and so does one in which both old records were answered")
	eye.departure_view.resumed = true
	eye.route_optical_power(true)
	eye.terminal.menu.hide()
	for one in ["shown_lit", "shown_awake", "shown_gone"]:
		eye.departure_view.set(one, true)
	wait(1.0)
	desk.open_search()
	wait(0.2)
	while int(info()["found"]) < 3:
		check(desk.mark(moved()), "the dot that moves is a world")
		desk.open_search()
	desk.close()
	var said_words := []
	for who: String in ["veyrith", "aethren"]:
		visit(who)
	check(eye.sim.get_new_worlds()["woken"] == [true, true], "both houses are awake")
	# What nobody has decided, nobody in the game says.
	for who in Words.WORDS:
		for key in ["house", "guest", "record"]:
			said_words.append_array(Words.WORDS[who][key])
	said_words.append_array(Words.BOTH)
	for text in said_words:
		for word in ["started the war", "began the war", "war began", "because they wanted", "their mothers", "give birth", "lay eggs"]:
			check(not word in String(text).to_lower(), "the words leave open what is open: " + text)
	print("LOST_COLONIES_DONE %d checks, %d failures; %.0f s on screen" % [checks, failures, clock])
	eye.queue_free()
	await process_frame
	quit(1 if failures > 0 else 0)

func visit(who: String) -> void:
	var w: Dictionary = {}
	for i in range(3):
		if String(eye.sim.get_new_world(i).get("people", "")) == who:
			w = eye.sim.get_new_world(i)
	check(not w.is_empty() and not w["people_woken"], "the record of the %s names one of the first three worlds" % who)
	var index := int(w["index"])
	eye.sim.keep_station(true)
	for i in range(6000):
		if String(eye.sim.get_new_world(index)["blocker"]) == "":
			break
		eye.sim.advance_ticks(20000000)
	eye.sim.keep_station(false)
	desk.open()
	var rows := []
	for q in desk.list.get_child(index).find_children("*", "Label", true, false):
		rows.append(q.text)
	check(rows.any(func(q): return "names this world" in q), "the chart says so too")
	desk.go_to(index)
	wait(0.5)
	check(view.under_way(), "the ship goes there: " + String(eye.sim.get_new_world(index)["blocker"]))
	press(KEY_T)
	until(func(): return info()["there"], 120.0, "it arrives")
	wait(0.5)
	var place := int(eye.sim.get_new_world(index)["people_site"])
	check("place %d" % (place + 1) in next() and "knows this world" in next(), "the card names the place: " + next())
	press([KEY_1, KEY_2, KEY_3][place])
	wait(0.3)
	if String(info()["lander"]) == "waiting":
		press(KEY_T)
	until(func(): return view.falling(), 90.0, "there is light to land by")
	until(func(): return view.on_ground(), 90.0, "it lands")
	wait(12.0)
	var c := house()
	check(c["people"] == who and view.land.house != null and view.land.house.is_inside_tree(), "a house stands there")
	check("no weather made" in next(), "the card leads to it: " + next())
	keep(who + "-first")
	var began := clock
	while float(house()["house"]) < 1.0 and clock - began < 500.0:
		drive(at(c["at"]), 26.0)
	still()
	check(float(house()["house"]) >= 1.0, "it can be driven to and seen, from %s: %s" % [info()["rover"], info()["stopped"]])
	# Each end, as the card names them, until one of them answers.
	began = clock
	while int(house()["alive"]) < 0 and clock - began < 900.0:
		var e: int = Words.end_for(house(), info()["rover"])
		check("Perhaps one of them" in next(), "the card sends the player to listen: " + next())
		go_near(e)
		until(func(): return float(house()["hear"][e]) >= 1.0, 8.0, "end %d is listened at, from %.1f m" % [e, far_from(c["ends"][e])])
		check(view.guide.line() in [Words.WORDS[who]["hears"], Words.WORDS[who]["dead"], Words.WORDS[who]["beat"], "It begins again.", "Silence, where a number should be."], "the line says what is heard: " + view.guide.line())
	check(house()["talking"] and "three numbers" in next(), "the living one talks: " + next())
	# A knock is heard, at any frame rate, and it sounds unlike theirs.
	var built: Node3D = view.land.house
	for rate: float in [20.0, 60.0, 144.0]:
		built.voice.stop()
		built.voice.pitch_scale = 1.0
		built.tap()
		built.follow(house(), true, 1.0/rate)
		check(built.voice.playing and not is_equal_approx(built.voice.pitch_scale, 1.0), "the player's own %s sounds at %.0f frames a second" % [Words.WORDS[who]["one"], rate])
	again("while it talks")
	wait(2.0)
	keep(who + "-talks")
	# Counted as a player counts: by what is on the screen.
	var row := listen()
	var gap := row.find(0)
	var step: int = row[2] - row[1] if gap == 0 else (row[2] - row[0])/2 if gap == 1 else row[1] - row[0]
	check(step == int(house()["step"]) and gap > 0, "the numbers grow as their arms would have it: %s" % str(row))
	var answer: int = row[0] + step*gap
	knock(answer - 1)
	check(not house()["answered"] and int(house()["tries"]) == 1 and "It was not %d" % (answer - 1) in next(), "a wrong number is told: " + next())
	knock(answer)
	check(house()["answered"], "the missing number, %d, wakes the house" % answer)
	wait(6.0)
	check(view.land.house.wake > 0.9 and view.land.house.inside.light_energy > 1.0, "and it lights up")
	check("awake" in next(), "the card sends the player in: " + next())
	began = clock
	while float(house()["guest_look"]) < 1.0 and clock - began < 500.0:
		drive(at(c["guest"]), 4.5)
	still()
	check(float(house()["guest_look"]) >= 1.0, "what stands inside is seen, from %.1f m: %s" % [far_from(c["guest"]), info()["stopped"]])
	check(Words.entries(info()).size() == (4 if house()["both"] else 3), "all of it is in the notes")
	again("with the house awake")
	wait(0.3)
	check(view.land.house == null or view.land.house.wake != 0.0, "and it stays awake")
	keep(who + "-awake")
	press(KEY_V)
	wait(0.5)
	press(KEY_H)
	wait(0.2)
	press(KEY_H)
	wait(0.5)
	press(KEY_T)
	until(func(): return info()["home"], 120.0, "and home again")
	wait(1.0)

func go_near(e: int) -> void:
	var began := clock
	while far_from(house()["ends"][e]) > 3.6 and clock - began < 300.0:
		drive(at(house()["ends"][e]), 3.2)
	still()
	wait(1.5)
	check(int(house()["end"]) == e, "end %d can be driven to: %.1f m, %s" % [e, far_from(house()["ends"][e]), info()["stopped"]])

## Two rounds of it at most: the first may have begun before anybody listened.
func listen() -> Array:
	var row := [0, 0, 0]
	var began := clock
	while clock - began < 45.0:
		wait(0.1, 0.05)
		var h := house()
		if int(h["number"]) >= 0:
			row[int(h["number"])] = maxi(row[int(h["number"])], int(h["beat"]))
	return row

func knock(n: int) -> void:
	for i in range(n):
		press(KEY_K)
		press(KEY_K, false)
		wait(0.3)
	wait(2.2)
