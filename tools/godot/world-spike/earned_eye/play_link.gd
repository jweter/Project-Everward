extends Node
## Play together (docs/TEACH_AND_SEND_MK1.md): two games on one home network, a probe each.
## Each keeps its own world, clock and save; this only carries words between them. It is
## silent until the player asks for it, talks to one other game, and only after the player
## on that side has let it in. Whatever arrives is checked here for its shape and by the
## native simulation for its truth; nothing from the wire is ever run or made into an object.
const CrashSite := preload("res://earned_eye/crash_site.gd")
const Achievements := preload("res://earned_eye/achievements.gd")
const SaveLibrary := preload("res://earned_eye/save_library.gd")
const WorkNow := preload("res://earned_eye/work_now.gd")
const METAL := "metal:hull-alloy"
const GAME := "everward"
## Both games must speak the same version of this; raise it when a message changes.
const PROTOCOL := 1
const TALK_PORT := 47310         # TCP, the first free one of PORTS
const FIND_PORT := 47320         # UDP, the same way, so that two copies on one computer also work
const PORTS := 4
const CALL_EVERY_S := 1.0        # how often it calls out "I am here"
const FORGET_AFTER_S := 6.0
const STATUS_EVERY_S := 2.0
const PICTURE_EVERY_S := 10.0
const ASK_AGAIN_S := 5.0         # an unanswered lesson or parcel is said again
const QUIET_LIMIT_S := 30.0      # dragging a window or loading a game can take a while
const CONNECT_LIMIT_S := 8.0
const RETURN_EVERY_S := 4.0
const RETURN_LIMIT_S := 300.0
const MESSAGE_MAX := 262144
const PICTURE := Vector2i(256, 144)
const NAME_MAX := 24
const FOUND_MAX := 8

signal changed
signal pictured

var host: Node
var player_path := "user://everward_player.json"
var my_id := ""
var my_name := ""
var run_id := ""                 # this start of the game, so that it does not find itself
## off, open (calling and listening), calling (waiting to be let in), asked (somebody
## waits for our answer), linked, lost (trying to get back)
var state := "off"
var note := ""
var found := {}                  # run id -> {name, address, port, heard, version}
var other := {}                  # id, name of the other player
var theirs := {}                 # their last status
var their_picture: ImageTexture
var log: Array[String] = []      # what passed between the two, newest first
var lessons := {}                # said and not answered: recipe -> {rocks, wait}
var refusals := {}               # recipe -> why the last lesson was not taken
var sending := {}                # parcel id -> seconds until it is said again

var server: TCPServer
var ear: PacketPeerUDP
var mouth: PacketPeerUDP
var peer: StreamPeerTCP
var is_host := false
var secret := ""                 # lets the same game back in after the line dropped
var address := ""
var port := 0
var inbox := PackedByteArray()
var outgoing := PackedByteArray()
var clock := 0.0
var quiet := 0.0
var since := {"call": 0.0, "status": 0.0, "picture": 0.0, "settle": 0.0, "return": 0.0}
var lost_for := 0.0
var room_look := 0.0             # seconds since it last looked for room for what came back
var strangers: Array[Dictionary] = []   # connected, but have not said who they are yet

func mount(eye: Node) -> void:
	host = eye
	process_mode = Node.PROCESS_MODE_ALWAYS
	run_id = random_id()
	load_player()

static func random_id() -> String:
	return Crypto.new().generate_random_bytes(12).hex_encode()

static func clean(words: Variant, most := NAME_MAX) -> String:
	return SaveLibrary.clean_name(words).left(most).strip_edges() if words is String else ""

func load_player() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(player_path)) if FileAccess.file_exists(player_path) else null
	my_id = data["id"] if data is Dictionary and data.get("id") is String and is_id(data["id"]) else random_id()
	my_name = clean(data.get("name")) if data is Dictionary else ""

func save_player() -> void:
	var file := FileAccess.open(player_path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"id": my_id, "name": my_name}))

## Lower-case letters, digits and dashes: the same rule the native core keeps.
static func is_id(words: Variant) -> bool:
	if not words is String or words.length() < 8 or words.length() > 64:
		return false
	for i in words.length():
		if not words[i] in "abcdefghijklmnopqrstuvwxyz0123456789-":
			return false
	return true

func linked() -> bool:
	return state == "linked"

func other_name() -> String:
	return String(other.get("name", "the other player"))

func remember(words: String) -> void:
	log.push_front(words)
	log.resize(mini(log.size(), 12))
	# With the computer closed, the line at the foot of the view says it.
	host.last_command = words
	changed.emit()

# ------------------------------------------------------------------ opening and closing
func open_door(player_name: String) -> void:
	if state != "off":
		return
	my_name = clean(player_name)
	if my_name.is_empty():
		note = "Type a name first, so that the other player knows who is calling."
		changed.emit()
		return
	save_player()
	server = TCPServer.new()
	port = first_free(func(p): return server.listen(p) == OK, TALK_PORT)
	ear = PacketPeerUDP.new()
	var hearing := first_free(func(p): return ear.bind(p) == OK, FIND_PORT)
	mouth = PacketPeerUDP.new()
	mouth.set_broadcast_enabled(true)
	if port == 0 and hearing == 0:
		close_door("This computer does not let the game use the network.")
		return
	state = "open"
	note = "" if hearing != 0 else "This computer hears nobody. The other player can still find you, or you can type their address."
	since["call"] = CALL_EVERY_S
	changed.emit()

static func first_free(try: Callable, first: int) -> int:
	for p in range(first, first + PORTS):
		if try.call(p):
			return p
	return 0

func close_door(why := "") -> void:
	if state == "linked":
		say({"t": "bye"})
		flush()
	hang_up()
	for s in strangers:
		s["peer"].disconnect_from_host()
	strangers.clear()
	if server != null:
		server.stop()
	if ear != null:
		ear.close()
	if mouth != null:
		mouth.close()
	found.clear()
	other = {}
	secret = ""
	state = "off"
	note = why
	changed.emit()

func hang_up() -> void:
	if peer != null:
		peer.disconnect_from_host()
	peer = null
	inbox.clear()
	outgoing.clear()
	theirs = {}
	their_picture = null
	lessons.clear()
	refusals.clear()
	sending.clear()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and peer != null:
		peer.disconnect_from_host()

## Addresses to show when the list stays empty: those of a home network.
static func home_addresses() -> Array:
	var out := []
	for a in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10.") or a.begins_with("172.") and int(a.get_slice(".", 1)) in range(16, 32):
			out.append(a)
	return out

# ------------------------------------------------------------------ finding each other
func call_out() -> void:
	var words := JSON.stringify({"game": GAME, "v": PROTOCOL, "run": run_id, "name": my_name, "port": port}).to_utf8_buffer()
	var places := ["255.255.255.255", "127.0.0.1"]
	for a in home_addresses():
		places.append(a.get_slice(".", 0) + "." + a.get_slice(".", 1) + "." + a.get_slice(".", 2) + ".255")
	for place in places:
		for p in range(FIND_PORT, FIND_PORT + PORTS):
			if mouth.set_dest_address(place, p) == OK:
				mouth.put_packet(words)

func listen() -> void:
	var before := found.keys()
	for i in range(32):
		if ear.get_available_packet_count() == 0:
			break
		var words := ear.get_packet()
		var from := ear.get_packet_ip()
		if words.size() > 512:
			continue
		var d: Variant = read_words(words)
		if not d is Dictionary or d.get("game") != GAME or not is_id(d.get("run")) or d["run"] == run_id:
			continue
		var at := whole(d.get("port"), 0, 65535)
		if at <= 0 or found.size() >= FOUND_MAX and not found.has(d["run"]):
			continue
		# The same game is heard at each of its addresses; the first that was heard is kept.
		var known: Dictionary = found.get(d["run"], {"address": from})
		found[d["run"]] = {"name": clean(d.get("name")), "address": known["address"], "port": at, "heard": clock, "version": whole(d.get("v"), 0, 1000000)}
	for run in found.keys():
		if clock - float(found[run]["heard"]) > FORGET_AFTER_S:
			found.erase(run)
	if found.keys() != before:
		changed.emit()

static func whole(v: Variant, least: int, most: int) -> int:
	return clampi(int(v), least, most) if (v is float or v is int) and is_finite(float(v)) else least

static func read_words(bytes: PackedByteArray) -> Variant:
	var reader := JSON.new()    # reports an error without logging it
	return reader.data if reader.parse(bytes.get_string_from_utf8()) == OK else null

func call_found(run: String) -> void:
	if state != "open" or not found.has(run):
		return
	var f: Dictionary = found[run]
	if f["version"] != PROTOCOL:
		note = "%s has another version of the game. Both need the same one." % f["name"]
		changed.emit()
		return
	call_address("%s:%d" % [f["address"], f["port"]])

func call_address(where: String) -> void:
	if state != "open" and state != "lost":
		return
	var ip := where.strip_edges().get_slice(":", 0)
	if not ip.is_valid_ip_address():
		note = "That is not an address. It looks like 192.168.1.20."
		changed.emit()
		return
	address = "%s:%s" % [ip, where.get_slice(":", 1) if ":" in where else str(TALK_PORT)]
	peer = StreamPeerTCP.new()
	is_host = false
	quiet = 0.0
	if peer.connect_to_host(ip, clampi(int(address.get_slice(":", 1)), 1, 65535)) != OK:
		peer = null
		if state == "open":
			note = "That address does not answer."
			changed.emit()
		return
	inbox.clear()
	outgoing.clear()
	say({"t": "hello", "v": PROTOCOL, "id": my_id, "name": my_name, "secret": secret})
	if state == "open":
		state = "calling"
		note = ""
	changed.emit()

func let_in(yes: bool) -> void:
	if state != "asked":
		return
	if yes:
		secret = random_id()
		welcome()
	else:
		say({"t": "no"})
		flush()
		hang_up()
		other = {}
		state = "open"
		changed.emit()

func welcome() -> void:
	say({"t": "welcome", "v": PROTOCOL, "id": my_id, "name": my_name, "secret": secret})
	begin()

func begin() -> void:
	var back := state == "lost"
	state = "linked"
	note = ""
	quiet = 0.0
	lost_for = 0.0
	since["status"] = STATUS_EVERY_S
	since["picture"] = PICTURE_EVERY_S
	remember("%s is back." % other_name() if back else "You and %s are playing together." % other_name())

# ------------------------------------------------------------------ the wire
func say(message: Dictionary) -> void:
	var words := JSON.stringify(message, "", true, true).to_utf8_buffer()
	if peer == null or words.size() > MESSAGE_MAX or outgoing.size() > 4 * MESSAGE_MAX:
		return
	var head := PackedByteArray()
	head.resize(4)
	head.encode_u32(0, words.size())
	outgoing.append_array(head)
	outgoing.append_array(words)

func flush() -> void:
	while peer != null and peer.get_status() == StreamPeerTCP.STATUS_CONNECTED and not outgoing.is_empty():
		var sent := peer.put_partial_data(outgoing.slice(0, 65536))
		if sent[0] != OK or sent[1] == 0:
			return
		outgoing = outgoing.slice(sent[1])

## The whole messages that have come in. Null when the other side does not keep to the rules.
static func take_messages(from: StreamPeerTCP, box: PackedByteArray) -> Variant:
	var ready := mini(from.get_available_bytes(), 2 * MESSAGE_MAX)
	if ready > 0:
		var got := from.get_partial_data(ready)
		if got[0] == OK:
			box.append_array(got[1])
	var out := []
	while box.size() >= 4:
		var size := box.decode_u32(0)
		if size == 0 or size > MESSAGE_MAX:
			return null
		if box.size() < 4 + size:
			break
		var d: Variant = read_words(box.slice(4, 4 + size))
		if not d is Dictionary or not d.get("t") is String:
			return null
		out.append(d)
		var rest := box.slice(4 + size)
		box.clear()
		box.append_array(rest)
	return out

func _process(delta: float) -> void:
	if host == null:
		return
	bring_back(delta)
	if state == "off":
		return
	clock += delta
	quiet += delta
	for key in since:
		since[key] += delta
	if state in ["open", "calling", "asked"]:
		if since["call"] >= CALL_EVERY_S:
			since["call"] = 0.0
			call_out()
		listen()
	answer_door()
	if peer != null:
		talk()
	if state == "lost":
		lost_for += delta
		if lost_for > RETURN_LIMIT_S:
			end_link("%s did not come back." % other_name())
		elif not is_host and peer == null and since["return"] >= RETURN_EVERY_S:
			since["return"] = 0.0
			call_address(address)
	elif state == "linked":
		tell(delta)

## Those who knock. One is asked in at a time; a friend who was cut off walks in again.
func answer_door() -> void:
	while server != null and server.is_connection_available():
		var who := server.take_connection()
		if who != null and strangers.size() < 4 and state in ["open", "lost", "linked"]:
			strangers.append({"peer": who, "box": PackedByteArray(), "since": clock})
		elif who != null:
			who.disconnect_from_host()
	for s in strangers.duplicate():
		var who: StreamPeerTCP = s["peer"]
		who.poll()
		var said: Variant = take_messages(who, s["box"])
		if said is Array and said.is_empty() and who.get_status() == StreamPeerTCP.STATUS_CONNECTED and clock - s["since"] < CONNECT_LIMIT_S:
			continue
		strangers.erase(s)
		var hello: Dictionary = said[0] if said is Array and not said.is_empty() else {}
		var friend: bool = not secret.is_empty() and is_host and hello.get("secret") is String and hello["secret"] == secret and hello.get("id") == other.get("id")
		if hello.get("t") != "hello" or not is_id(hello.get("id")) or not (friend or state == "open"):
			who.disconnect_from_host()
			continue
		if friend:
			hang_up()
		peer = who
		inbox = s["box"]
		quiet = 0.0
		is_host = true
		if whole(hello.get("v"), 0, 1000000) != PROTOCOL:
			say({"t": "version", "v": PROTOCOL})
			flush()
			hang_up()
			note = "Somebody called with another version of the game. Both need the same one."
			changed.emit()
			continue
		if friend:
			state = "lost"
			welcome()
			continue
		other = {"id": hello["id"], "name": clean(hello.get("name"))}
		if other["name"].is_empty():
			other["name"] = "Somebody"
		state = "asked"
		remember("%s wants to play together. Open the computer, Together, to let them in." % other["name"])

func talk() -> void:
	peer.poll()
	var status := peer.get_status()
	if status == StreamPeerTCP.STATUS_CONNECTING:
		if quiet > CONNECT_LIMIT_S:
			drop("That game does not answer. Is the same Wi-Fi on, and did Windows let the game through?")
		return
	if status != StreamPeerTCP.STATUS_CONNECTED:
		drop("The other game is gone.")
		return
	flush()
	var said: Variant = take_messages(peer, inbox)
	if said == null:
		drop("The other game said something this one does not understand.")
		return
	for m in said:
		quiet = 0.0
		hear(m)
		if peer == null:
			return
	if state == "linked" and quiet > QUIET_LIMIT_S or state == "lost" and quiet > CONNECT_LIMIT_S:
		drop("The other game has gone quiet.")

## The line is gone. A linked game is waited for; anything else goes back to the list.
func drop(why: String) -> void:
	var was := state
	hang_up()
	if was == "linked":
		state = "lost"
		lost_for = 0.0
		since["return"] = 0.0
		remember("The line to %s dropped. Waiting for it to come back." % other_name())
	elif was != "lost":
		state = "open"
		other = {}
		note = why
		changed.emit()

## Over for good: the door stays open for a new game.
func end_link(why: String) -> void:
	hang_up()
	secret = ""
	state = "open"
	note = why
	remember(why)
	other = {}

func hear(m: Dictionary) -> void:
	if state in ["calling", "lost"] and not is_host:
		match m["t"]:
			"welcome":
				if is_id(m.get("id")) and is_id(m.get("secret")):
					other = {"id": m["id"], "name": clean(m.get("name"))}
					if other["name"].is_empty():
						other["name"] = "The other player"
					secret = m["secret"]
					begin()
			"no":
				drop("They said not now.")
			"version":
				drop("That game is another version. Both need the same one.")
		return
	if m["t"] == "bye" and state in ["linked", "asked"]:
		end_link("%s stopped playing together." % other_name())
		return
	if state != "linked":
		return
	match m["t"]:
		"status": hear_status(m)
		"eye": hear_picture(m)
		"lesson": hear_lesson(m)
		"parcel": hear_parcel(m)
		"learned": lesson_answered(m)
		"unpacked": parcel_answered(m)

# ------------------------------------------------------------------ what passes between them
## Only a game that is being played can learn, give or take.
func playing() -> bool:
	return host.opening_available() and host.sim.has_method("get_neighbour") and not host.sim.is_research_bench()

## A refused parcel comes home as soon as there is room, also for somebody who plays alone.
func bring_back(delta: float) -> void:
	room_look += delta
	if room_look < 1.0:
		return
	room_look = 0.0
	if not playing():
		return
	for p in host.sim.get_neighbour()["outbox"]:
		if p["refused"] and host.sim.settle_parcel(p["id"], false):
			remember("The %.1f kg of %s is back." % [p["kg"], cargo_name(p["key"])])

func tell(delta: float) -> void:
	if since["status"] >= STATUS_EVERY_S:
		since["status"] = 0.0
		say(my_status())
	if since["picture"] >= PICTURE_EVERY_S:
		since["picture"] = 0.0
		say_picture()
	if not playing():
		return
	for what in lessons:
		lessons[what]["wait"] -= delta
		if lessons[what]["wait"] <= 0.0:
			lessons[what]["wait"] = ASK_AGAIN_S
			say({"t": "lesson", "what": what, "rocks": lessons[what]["rocks"]})
	if since["settle"] < 0.5:
		return
	since["settle"] = 0.0
	for p in host.sim.get_neighbour()["outbox"]:
		if not p["refused"] and p["to"] == other.get("id") and clock >= float(sending.get(p["id"], 0.0)):
			sending[p["id"]] = clock + ASK_AGAIN_S
			host.sim.tell_parcel(p["id"])
			say({"t": "parcel", "id": p["id"], "key": p["key"], "kg": p["kg"]})

func my_status() -> Dictionary:
	var out := {"t": "status", "playing": playing()}
	if not playing():
		return out
	var sim = host.sim
	var work: Dictionary = WorkNow.read(host)
	out["doing"] = String(work.get("title", ""))
	out["battery"] = sim.get_stored_energy_j() / maxf(sim.get_energy_capacity_j(), 1.0)
	out["hours"] = float(sim.get_tick()) / 3.6e9
	out["built"] = Achievements.count(host.achievement_show.best) if host.achievement_show != null else 0
	out["knows"] = Array(sim.get_known_recipes())
	return out

func hear_status(m: Dictionary) -> void:
	var share := func(v: Variant) -> float: return clampf(float(v), 0.0, 1.0) if v is float and is_finite(v) else 0.0
	var knows := []
	if m.get("knows") is Array:
		knows = m["knows"].slice(0, 32).filter(func(k): return k is String)
	theirs = {"playing": m.get("playing") is bool and m["playing"], "doing": clean(m.get("doing"), 60), "battery": share.call(m.get("battery")),
		"hours": clampf(SaveLibrary.number(m.get("hours"), 0.0), 0.0, 1.0e6), "built": whole(m.get("built"), 0, 9999), "knows": knows}
	for what in lessons.keys():
		if what in knows:
			lessons.erase(what)
	changed.emit()

func say_picture() -> void:
	var library := SaveLibrary.new()
	library.host = host
	var image := library.eye_picture(PICTURE)
	if image == null:
		return
	image.convert(Image.FORMAT_RGB8)
	say({"t": "eye", "rgb": Marshalls.raw_to_base64(image.get_data())})

## Plain points of colour of a size known beforehand: there is no file format to get wrong.
func hear_picture(m: Dictionary) -> void:
	if not m.get("rgb") is String:
		return
	var points := Marshalls.base64_to_raw(m["rgb"])
	if points.size() != PICTURE.x * PICTURE.y * 3:
		return
	their_picture = ImageTexture.create_from_image(Image.create_from_data(PICTURE.x, PICTURE.y, false, Image.FORMAT_RGB8, points))
	pictured.emit()

## The part it is about, in the words of the achievement for building it.
static func part_name(what: String) -> String:
	return "Hard-faced drill bit" if what == "hard-faced-bit" else Achievements.FITTED[what][0] if Achievements.FITTED.has(what) else what

func teach(what: String) -> bool:
	if state != "linked" or not playing() or not host.sim.get_lessons().has(what) or lessons.has(what) or what in theirs.get("knows", []):
		return false
	var rocks := {}
	var all: Dictionary = host.sim.get_lessons()[what]
	for rock in all:
		rocks[rock] = Array(all[rock])
	refusals.erase(what)
	lessons[what] = {"rocks": rocks, "wait": 0.0}
	changed.emit()
	return true

func hear_lesson(m: Dictionary) -> void:
	var what: Variant = m.get("what")
	if not what is String or not Achievements.FITTED.has(what) and what != "hard-faced-bit" or not m.get("rocks") is Dictionary or not playing():
		return
	var why := ""
	if not what in host.sim.get_known_recipes():
		why = host.sim.get_learn_blocker(what, m["rocks"])
		if why.is_empty() and host.sim.learn(what, m["rocks"]):
			celebrate(what, "%s TAUGHT YOU" % other_name().to_upper(), learned_words(what, m["rocks"]))
			remember("%s taught you: %s." % [other_name(), part_name(what)])
			since["status"] = STATUS_EVERY_S
		elif why.is_empty():
			why = "The lesson was not taken"
	say({"t": "learned", "what": what, "why": why})

static func rock_words(rocks: Array) -> String:
	return ", ".join(rocks.slice(0, 3).map(func(r): return CrashSite.rock_name(String(r)))) + (" and others" if rocks.size() > 3 else "")

static func learned_words(what: String, rocks: Dictionary) -> String:
	return "You know which rock to use now: %s. No tests needed. The fabricator can make it." % rock_words(rocks.keys())

func lesson_answered(m: Dictionary) -> void:
	var what: Variant = m.get("what")
	if not what is String or not lessons.has(what):
		return
	lessons.erase(what)
	var why := clean(m.get("why"), 90)
	if why.is_empty():
		theirs["knows"] = theirs.get("knows", []) + [what]
		celebrate(what, "YOU TAUGHT %s" % other_name().to_upper(), "%s can build it now, without doing the tests again." % other_name())
		remember("You taught %s: %s." % [other_name(), part_name(what)])
	else:
		refusals[what] = why
		remember("%s could not take the lesson: %s." % [other_name(), why])

## The same fanfare on both computers.
func celebrate(what: String, kicker: String, words: String) -> void:
	if host.achievement_show == null:
		return
	host.achievement_show.waiting.append({"id": "lesson-" + what, "n": 1, "title": part_name(what), "line": words, "part": "", "what": "", "value": "", "was": "", "great": false, "kicker": kicker})

static func cargo_name(key: String) -> String:
	return "hull metal" if key == METAL else "rock from " + CrashSite.rock_name(key.trim_prefix("bulk:"))

func send(key: String, kg: float) -> String:
	if state != "linked" or not playing():
		return "Nobody is there to send it to"
	var why: String = host.sim.get_send_blocker(key, kg)
	if not why.is_empty():
		return why
	if not host.sim.send_parcel(random_id(), other["id"], key, kg):
		return "It could not be sent"
	since["settle"] = 0.5
	remember("%.1f kg of %s is on its way to %s." % [kg, cargo_name(key), other_name()])
	return ""

func hear_parcel(m: Dictionary) -> void:
	if not is_id(m.get("id")) or not m.get("key") is String or not (m.get("kg") is float or m.get("kg") is int) or not playing():
		return
	var id: String = m["id"]
	var key: String = m["key"].left(80)
	var kg := float(m["kg"])
	var had: Dictionary = host.sim.get_neighbour()["received_kg"]
	var why := ""
	if not host.sim.receive_parcel(id, key, kg):
		why = host.sim.get_receive_blocker(id, key, kg)
		if why.is_empty():
			why = "There was no room for it"
	elif host.sim.get_neighbour()["received_kg"] != had:
		remember("%s sent you %.1f kg of %s." % [other_name(), kg, cargo_name(key)])
	say({"t": "unpacked", "id": id, "why": why})

func parcel_answered(m: Dictionary) -> void:
	if not is_id(m.get("id")) or not playing():
		return
	var why := clean(m.get("why"), 90)
	for p in host.sim.get_neighbour()["outbox"]:
		if p["id"] == m["id"] and not p["refused"]:
			sending.erase(p["id"])
			host.sim.settle_parcel(p["id"], why.is_empty())
			remember("%s has the %.1f kg of %s." % [other_name(), p["kg"], cargo_name(p["key"])] if why.is_empty() else "The %.1f kg of %s came back. %s." % [p["kg"], cargo_name(p["key"]), why])

## A parcel the other game never heard of, taken back by hand. Of any other, only that game
## knows whether it was unpacked, so it waits for the answer when both play again.
func take_back(id: String) -> bool:
	if not playing():
		return false
	if host.sim.get_neighbour()["outbox"].any(func(p): return p["id"] == id and p["told"]):
		return false
	var done: bool = host.sim.take_back_parcel(id)
	remember("The parcel is back." if done else "There is no room for it yet. It comes back when there is.")
	return done
