extends "res://earned_eye/test_stars.gd"
## Other Peoples Mk I in the game (docs/OTHER_PEOPLES_MK1.md): beside another sun a world shines back
## too evenly. There the card leads to a house, to the likeness of those who built it, to their marks
## and to what sleeps there. It is greeted in the wrong way and in theirs, it counts, it is answered,
## and it points to another star. Then houses of many other suns are built, to see that all of them can
## be. With --keep, a save is written before each step.
const Words := preload("res://earned_eye/other_people_words.gd")
const Kin := preload("res://earned_eye/other_people.gd")
const KEYS := {"knock":KEY_K, "light":KEY_L, "hum":KEY_U}

var turns := 0

func kin() -> Dictionary:
	return info().get("kin", {})

func keep(what: String) -> void:
	if "--keep" in OS.get_cmdline_user_args():
		FileAccess.open("user://kin-%s.json" % what, FileAccess.WRITE).store_string(eye.sim.save_json())

func flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)

func tap(code: int) -> void:
	for on in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = on
		eye._unhandled_key_input(event)

func push(code: int, on := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = on
	eye._unhandled_key_input(event)

func still() -> void:
	for code in [KEY_W, KEY_A, KEY_D, KEY_S]:
		push(code, false)

## Drives toward a place, a moment at a time, until it is so near. Goes round what is in the way.
func drive_to(place: Vector3, near: float, most := 500.0) -> void:
	var from := clock
	while flat(place).distance_to(flat(info()["rover"])) > near and clock - from < most:
		if String(info()["stopped"]) != "":
			turns += 1
			still()
			push(KEY_S)
			wait(2.0)
			push(KEY_S, false)
			var side: int = KEY_A if (turns/3) % 2 == 0 else KEY_D
			push(side)
			wait(1.4)
			push(side, false)
			push(KEY_W)
			wait(4.0)
			push(KEY_W, false)
		var here: Vector3 = info()["rover"]
		var off := wrapf(atan2(-(place.z - here.z), place.x - here.x) - float(info()["rover_yaw"]), -PI, PI)
		push(KEY_A, off > 0.10)
		push(KEY_D, off < -0.10)
		push(KEY_W, absf(off) < 0.6)
		wait(0.2)
	still()
	wait(1.5)
	if flat(place).distance_to(flat(info()["rover"])) > near + 2.0:
		print("PEOPLE_NOTE stuck at ", info()["rover"], " on the way to ", place, ": ", info()["stopped"])

func face(place: Vector3) -> void:
	var here: Vector3 = info()["rover"]
	eye.new_view.gaze = Vector2(wrapf(atan2(-(place.z - here.z), place.x - here.x) - float(info()["rover_yaw"]), -PI, PI), 0.0)

func look(i: int, place: Vector3, near: float) -> void:
	drive_to(place, near)
	face(place)
	until(func(): return float(kin()["looks"][i]) >= 1.0, 12.0, "thing %d is seen from %.1f m: %s" % [i, flat(place).distance_to(flat(info()["rover"])), info()["stopped"]])

func run() -> void:
	root.size = Vector2i(1280, 720)
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	view = eye.star_view
	desk = eye.star_desk
	var land: Node = eye.new_view
	check(eye.sim.load_json(FileAccess.get_file_as_string("res://earned_eye/told_save.json")), "the game loads")
	settle()
	if "--saved" in OS.get_cmdline_user_args():      # only the last part, from a game an earlier run wrote down
		check(eye.sim.load_json(FileAccess.get_file_as_string("user://kin-first.json")), "the kept game loads")
		settle()
		wait(5.0)
		at_their_house()
		return
	search(2)
	visit(0, 0)
	check(not info().has("kin") and not info()["kin_hidden"], "round our own sun lived no third people")
	back()
	go_to_star()
	check(info()["kin_hidden"] or range(int(info()["found"])).any(func(i): return eye.sim.get_new_world(i).has("kin")), "somebody lived under this sun")
	search(8)
	var world := -1
	for i in range(int(info()["found"])):
		if eye.sim.get_new_world(i).has("kin"):
			world = i
	check(world >= 0 and not eye.sim.get_new_world(world).has("kin_site"), "one of its worlds is too even, and nobody knows where")
	let_pass(func(): return String(eye.sim.get_new_world(world)["blocker"]) == "", 9000, "the ship can go to it")
	wait(0.5)
	check("too evenly" in next(), "the card speaks of it: " + next())
	check(eye.sim.cross_to_new_world(world), "the ship leaves for it")
	while info()["stage"] == "out":
		eye.sim.advance_ticks(20000000)
	wait(0.5)
	var site := int(eye.sim.get_new_world(world)["kin_site"])
	check("place %d" % (site + 1) in next() and "straight lines" in next(), "from above the card names the place: " + next())
	check(eye.sim.go_to_new_site(site), "a lander goes down there")
	for i in range(8000):
		if info()["down"]:
			break
		eye.sim.advance_ticks(5000000)
	wait(12.0)
	keep("first")
	at_their_house()

func at_their_house() -> void:
	var land: Node = eye.new_view
	var k := kin()
	print("PEOPLE_NOTE ", k["body"], " ", k["legs"], " legs ", k["arms"], " arms, ", k["way"], ", ", k["build"], ", ", k["tale"], ", ", k["numbers"])
	check(land.land.house != null and land.land.house.is_inside_tree(), "their house stands there")
	check("it was not you" in next(), "the card leads to it: " + next())
	look(0, k["at"], 34.0)
	check("likeness" in next(), "then to their likeness: " + next())
	look(1, k["likeness"], 7.0)
	check("marks" in next(), "and to their marks: " + next())
	look(2, k["marks"], 7.0)
	check("bud" in next(), "and to what sleeps: " + next())
	check(Words.entries(info()).size() == 3, "three things are in the notes")
	drive_to(k["caller"], 3.8)
	wait(2.0)
	check(kin()["near"] and "K to knock" in next(), "there it can be greeted, in three ways: " + next())
	check(not String(k["way"]) in next().replace(Words.SPEAK, "") and "sleeps" in land.guide.line(), "and nobody says which")
	again("beside what sleeps")
	wait(3.0)
	check(kin()["near"], "it still sleeps there")
	keep("sleeps")
	var wrong := "light" if k["way"] == "knock" else "knock"
	tap(KEYS[wrong])
	wait(0.2)
	check(int(kin()["wrong"]) == 1 and int(kin()["greeted"]) == 0 and land.said != "", "the wrong greeting is not heard: " + land.said)
	tap(KEYS[k["way"]])
	check(int(kin()["greeted"]) == 0, "and then it keeps still")
	wait(6.5)
	check("did not stir" in next(), "the card says so: " + next())
	if float(k["air_bar"]) < 0.3:
		tap(KEY_U)
		check("no air" in land.said and int(kin()["wrong"]) == 1, "without air nobody hums: " + land.said)
	tap(KEYS[k["way"]])
	wait(0.5)
	check(int(kin()["greeted"]) == 2 and "awake" in next(), "the right one opens it: " + next())
	wait(3.0)
	check(land.land.house.open > 0.9, "the bud is open")
	var heard := [0, 0, 0, 0]
	var began := clock
	while clock - began < 50.0:
		wait(0.1, 0.05)
		if int(kin()["number"]) >= 0:
			heard[int(kin()["number"])] = maxi(heard[int(kin()["number"])], int(kin()["beat"]))
	var gap := heard.find(0)
	check(gap > 0 and range(4).all(func(i): return i == gap or heard[i] == int(k["numbers"][i])), "every number can be counted but one: %s" % str(heard))
	var lit: bool = info()["lamp"]
	answer(k, int(k["numbers"][gap]) + 1)
	check(not kin()["answered"] and "It was not" in next(), "a wrong number is told: " + next())
	answer(k, int(k["numbers"][gap]))
	check(kin()["answered"] and info()["lamp"] == lit, "the right one opens what they left")
	wait(6.0)
	check(land.land.house.wake > 0.9 and land.land.house.get_node("Beam").visible, "the house is awake, and a light points up")
	check(Words.star(kin()) != "" and Words.entries(info()).size() == 6, "all of it is in the notes, with a star")
	check(Achievements.read(eye)["star-people"]["n"] == 1 and Achievements.read(eye)["read-right"]["n"] == 0, "it is something to be proud of, and it was not read at first sight")
	tap(KEY_L)
	wait(0.2)
	check(info()["lamp"] != lit, "the lamp is only a lamp again")
	again("with their house awake")
	keep("awake")
	forged()
	back()
	var pointed: Array = stars()["stars"].filter(func(s): return s.get("pointed", false))
	check(pointed.size() == 1 and int(pointed[0]["dips"]) == 1, "the star is on the map, with a world")
	desk.open()
	check("pointed to this star" in desk._worlds(pointed[0]), "which says who pointed to it")
	desk.close()
	# What nobody decided stays open.
	for one in [Words.HOUSE, Words.SHAPE, Words.TALE, Words.ORGAN]:
		for text in str(one.values()).to_lower().split("."):
			for word in ["veyrith", "aethren", "war ", "lay eggs", "give birth"]:
				check(not word in text, "the words leave open what is open: " + text)
	many()
	print("OTHER_PEOPLES_%s checks=%d failures=%d" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(1 if failures else 0)

## A kept game with something in it that nobody could have done is refused.
func forged() -> void:
	var good: String = eye.sim.save_json()
	var at := good.find("\"kin\": {")
	var part := good.substr(at, good.find("}", at) - at + 1)
	check(at > 0 and good.count(part) == 1, "what was done at the house is kept once")
	var data: Dictionary = JSON.parse_string("{" + part + "}")["kin"]
	for change: Array in [["greeted", 5], ["greeted", 0], ["wrong", -1], ["version", 9], ["star", 200], ["answered", false], ["look_s", [99.0, 1.0, 1.0]]]:
		var bad := data.duplicate(true)
		for key in ["version", "greeted", "wrong", "star"]:
			bad[key] = str(int(data[key])) if data[key] is String else int(data[key])
		bad[change[0]] = str(change[1]) if data[change[0]] is String else change[1]
		var text := good.replace(part, "\"kin\": " + JSON.stringify(bad))
		check(text != good and not eye.sim.load_json(text), "a game with %s %s is refused" % change)
	check(eye.sim.save_json() == good and eye.sim.load_json(good), "and the game that was open stays")
	settle()
	wait(3.0)

func answer(k: Dictionary, n: int) -> void:
	for i in range(n):
		tap(KEYS[k["way"]])
		wait(0.3)
	wait(2.2)

## Everything they could be, built once.
func many() -> void:
	var looks := {"rock_a":Vector3(0.3, 0.3, 0.3), "rock_b":Vector3(0.2, 0.2, 0.2), "dust_a":Vector3(0.4, 0.3, 0.2)}
	var n := 0
	for body in ["low", "tall", "coiled", "hung"]:
		for way in ["knock", "light", "hum"]:
			for build in ["laid", "spun", "cast", "shell"]:
				n += 1
				var legs: int = {"low":6, "tall":3}.get(body, 0)
				var k := {"at":Vector3.ZERO, "turn":0.3*n, "likeness":Vector3(21, 0, 0), "marks":Vector3(-12, 0, 20), "caller":Vector3(-12, 0, -22), "seed":n, "body":body, "way":way, "build":build, "tale":"sky", "row_kind":"double", "arms":2 + n % 5, "legs":legs, "tall_m":1.4, "numbers":[1, 2, 4, 8],
					"greeted":1, "answered":true, "on":false, "gravity_g":0.3, "air_bar":1.0, "looks":[1.0, 1.0, 1.0], "right":true, "star":{}}
				var one := Kin.new()
				one.begin_kin(k, looks, func(_at): return 0.0, "low")
				root.add_child(one)
				one.follow(k, false, 0.1)
				var fine := one.find_children("*", "MeshInstance3D", true, false).all(func(m): return m.mesh.get_surface_count() > 0 if m.mesh is ArrayMesh else true)
				check(fine and one.petals.size() >= 3 and Words.entries({"kin":k}).size() == 5, "a %s people that built %s and spoke by %s" % [body, build, way])
				for e in Words.entries({"kin":k}):
					check(not "%" in String(e[1]).replace("0% of", "") and not "  " in String(e[1]) + String(e[2]), "its words are whole: %s %s" % [e[1], e[2]])
				one.free()

## A star is watched, the sail made and the way slept through: test_stars.gd has the screens for it.
func go_to_star() -> void:
	desk.open()
	for i in range(desk.stars.size()):
		desk.choose(i)
		desk.watch()
		if not desk.steady:
			desk.slider.value = fold()
			desk.mark()
			desk.back()
			if int(desk.star()["index"]) >= 0:
				break
		desk.back()
	var target: Vector4i = desk.star()["key"]
	desk.close()
	for p in range(6):
		let_pass(func(): return String(stars()["sail_blocker"]) == "", 9000, "there is iron for petal %d" % (p + 1))
		check(eye.sim.make_sail_part(), "petal %d is made" % (p + 1))
	let_pass(func(): return String(stars()["stars"].filter(func(s): return s["key"] == target)[0]["blocker"]) == "", 400, "the ship can go")
	desk.open()
	desk.go()
	desk.go()
	wait(0.5)
	while stars()["asleep"]:
		eye.sim.advance_ticks(20000000)
	wait(1.0)
	check(int(stars()["been"]) == 1, "the ship is beside another sun")
