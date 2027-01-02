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
const Look := preload("res://earned_eye/interface_theme.gd")
const Companion := preload("res://earned_eye/companion.gd")
const METAL := "metal:hull-alloy"
const CHARGE := "charge"         # the three below are neighbour.hpp's
const DOCK_IRON := "dock:iron"
const DOCK_GAS := "dock:gas"
const STUDY_PACE := 1.5
const TAUGHT_PACE := 4.0
const NEAR := {"ground": 30.0, "orbit": 150.0}   # metres: near enough to lend a hand
const HERE_EVERY_S := 0.2
const HERE_BUSY_S := 0.08        # while one of them drills beside the other
const HERE_OLD_S := 3.0
const GAME := "everward"
## Both games must speak the same version of this; raise it when a message changes.
const PROTOCOL := 2
const GOODBYE_LIMIT_S := 3.0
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
var leaving := []
var clock := 0.0
var quiet := 0.0
var since := {"call": 0.0, "status": 0.0, "picture": 0.0, "settle": 0.0, "return": 0.0, "here": 0.0}
var lost_for := 0.0
var room_look := 0.0             # seconds since it last looked for room for what came back
var here := {}                   # where their probe is, and what its drill does
var here_age := 0.0
var near := false
var companion: Node3D
var tag: Label                   # their name over the picture, where they stand
var met := []                    # players this one has stood beside before
var puffs := 0                   # of the other player, in the pass being drilled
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
	met = data["met"].filter(func(i): return is_id(i)) if data is Dictionary and data.get("met") is Array else []

func save_player() -> void:
	var file := FileAccess.open(player_path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"id": my_id, "name": my_name, "met": met}))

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
		# The line stays up until the other game has read this: shutting it with words still unread
		# here throws the goodbye away, and the other game would wait for us to come back.
		leaving.append({"peer": peer, "outgoing": outgoing.duplicate(), "left_s": GOODBYE_LIMIT_S})
		peer = null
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
	here = {}
	puffs = 0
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

## Lines that said goodbye and wait for the other game to hang up.
func see_off(delta: float) -> void:
	for l in leaving.duplicate():
		var line: StreamPeerTCP = l["peer"]
		line.poll()
		l["left_s"] -= delta
		if line.get_status() != StreamPeerTCP.STATUS_CONNECTED or l["left_s"] <= 0.0:
			line.disconnect_from_host()
			leaving.erase(l)
			continue
		if line.get_available_bytes() > 0:
			line.get_partial_data(line.get_available_bytes())
		if not l["outgoing"].is_empty():
			var sent := line.put_partial_data(l["outgoing"].slice(0, 65536))
			if sent[0] == OK:
				l["outgoing"] = l["outgoing"].slice(sent[1])

func _process(delta: float) -> void:
	see_off(delta)
	if host == null:
		return
	bring_back(delta)
	keep_company(delta)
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
		"here": hear_here(m)
		"puff": hear_puff()
		"thanks": hear_thanks(m)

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
			remember("The %s is back." % cargo_words(p["key"], p["kg"]))

func tell(delta: float) -> void:
	if since["status"] >= STATUS_EVERY_S:
		since["status"] = 0.0
		say(my_status())
	if since["picture"] >= PICTURE_EVERY_S:
		since["picture"] = 0.0
		say_picture()
	if not playing():
		return
	if since["here"] >= (HERE_BUSY_S if near and host.hand_drill != null and not host.hand_drill.kind.is_empty() else HERE_EVERY_S):
		since["here"] = 0.0
		say(my_place())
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
	var center := my_center()
	out["center"] = int(center.get("level", 0))
	out["steps"] = steps_of(center)
	return out

func hear_status(m: Dictionary) -> void:
	var share := func(v: Variant) -> float: return clampf(float(v), 0.0, 1.0) if v is float and is_finite(v) else 0.0
	var knows := []
	if m.get("knows") is Array:
		knows = m["knows"].slice(0, 32).filter(func(k): return k is String)
	theirs = {"playing": m.get("playing") is bool and m["playing"], "doing": clean(m.get("doing"), 60), "battery": share.call(m.get("battery")),
		"hours": clampf(SaveLibrary.number(m.get("hours"), 0.0), 0.0, 1.0e6), "built": whole(m.get("built"), 0, 9999), "knows": knows,
		"center": whole(m.get("center"), 0, 50), "steps": {}}
	if m.get("steps") is Dictionary:
		for id in my_programs():
			theirs["steps"][id] = whole(m["steps"].get(id), 0, 1000)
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
	if key in [CHARGE, DOCK_IRON, DOCK_GAS]:
		return {CHARGE: "battery charge", DOCK_IRON: "iron from the dock", DOCK_GAS: "gas from the dock"}[key]
	return "hull metal" if key == METAL else "rock from " + CrashSite.rock_name(key.trim_prefix("bulk:"))

static func cargo_words(key: String, much: float) -> String:
	return "%.1f %s of %s" % [much, "kJ" if key == CHARGE else "kg", cargo_name(key)]

func send(key: String, kg: float) -> String:
	if state != "linked" or not playing():
		return "Nobody is there to send it to"
	var why: String = host.sim.get_send_blocker(key, kg)
	if not why.is_empty():
		return why
	if not host.sim.send_parcel(random_id(), other["id"], key, kg):
		return "It could not be sent"
	since["settle"] = 0.5
	remember("%s is on its way to %s." % [cargo_words(key, kg), other_name()])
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
		remember("%s sent you %s." % [other_name(), cargo_words(key, kg)])
	say({"t": "unpacked", "id": id, "why": why})

func parcel_answered(m: Dictionary) -> void:
	if not is_id(m.get("id")) or not playing():
		return
	var why := clean(m.get("why"), 90)
	for p in host.sim.get_neighbour()["outbox"]:
		if p["id"] == m["id"] and not p["refused"]:
			sending.erase(p["id"])
			host.sim.settle_parcel(p["id"], why.is_empty())
			remember("%s has the %s." % [other_name(), cargo_words(p["key"], p["kg"])] if why.is_empty() else "The %s came back. %s." % [cargo_words(p["key"], p["kg"]), why])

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

# ------------------------------------------------------------------ beside each other (docs/BETTER_TOGETHER_MK1.md)
func my_center() -> Dictionary:
	return host.free_flight.works.get("center", {}) if host.free_flight != null and not host.flying_free.is_empty() else {}

func my_programs() -> Array:
	return ["dig", "build", "freight", "stores", "study"]

static func steps_of(center: Dictionary) -> Dictionary:
	var out := {}
	for p in center.get("programs", []):
		out[p["id"]] = int(p["done"])
	return out

## "ground", "orbit:<which rock>", or "" where nobody can come along yet.
func where() -> String:
	if not playing() or host.at_living_world():
		return ""
	if not host.flying_free.is_empty():
		return "" if host.free_flight.under_way() else "orbit:%d" % host.free_flight.place()
	return "" if host.departing.get("flying", false) else "ground"

static func numbers(v: Variant, count: int, most: float) -> Array:
	if not v is Array or v.size() != count:
		return []
	for x in v:
		if not (x is float or x is int) or not is_finite(float(x)) or absf(float(x)) > most:
			return []
	return v

static func listed(v: Vector3) -> Array:
	return [v.x, v.y, v.z]

static func as_vector(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func my_place() -> Dictionary:
	var out := {"t": "here", "place": where()}
	if out["place"] == "":
		return out
	if out["place"] == "ground":
		var p: PackedFloat64Array = host.sim.get_position()
		var q: Quaternion = host.hull_turn().get_rotation_quaternion()
		out["p"] = [p[1], p[2], -p[0]]
		out["q"] = [q.x, q.y, q.z, q.w]
	else:
		var f: Dictionary = host.flying_free
		var q: Quaternion = f["attitude"]
		out["p"] = listed(f["position_m"])
		out["q"] = [q.x, q.y, q.z, q.w]
		if f.get("whole", false):
			out["s"] = listed(f["stern_m"])
	var h: Dictionary = host.sim.get_hand()
	if h["fits"]:
		out["hand"] = {"force": h["force"], "founder": h["founder"], "heat": h["heat"], "done": h["done"], "wait": h["puff_wait"], "bound": h["bound"], "clean": h["clean_hole"]}
	return out

func hear_here(m: Dictionary) -> void:
	here_age = 0.0
	var place: Variant = m.get("place")
	var p := numbers(m.get("p"), 3, 1.0e6)
	var q := numbers(m.get("q"), 4, 1.001)
	here = {}
	if not place is String or place != "ground" and not place.begins_with("orbit:") or p.is_empty() or q.is_empty():
		return
	var turn := Quaternion(q[0], q[1], q[2], q[3])
	if turn.length() < 0.5:
		return
	here = {"place": place.left(16), "p": as_vector(p), "q": turn.normalized()}
	var s := numbers(m.get("s"), 3, 1.0e6)
	if not s.is_empty():
		here["s"] = as_vector(s)
	if m.get("hand") is Dictionary:
		var hand := {"bound": m["hand"].get("bound") is bool and m["hand"]["bound"], "clean": m["hand"].get("clean") is bool and m["hand"]["clean"]}
		for key in ["force", "founder", "heat", "done", "wait"]:
			hand[key] = clampf(SaveLibrary.number(m["hand"].get(key), 0.0), 0.0, 10.0 if key == "wait" else 1.0)
		here["hand"] = hand

## Metres between the two probes, or -1 while they are not in the same place.
func apart() -> float:
	if state != "linked" or here.is_empty() or here_age > HERE_OLD_S or here["place"] != where():
		return -1.0
	if here["place"] == "ground":
		var p: PackedFloat64Array = host.sim.get_position()
		return Vector3(p[1], p[2], -p[0]).distance_to(here["p"])
	return (host.flying_free["position_m"] as Vector3).distance_to(here["p"])

func study_pace() -> float:
	var center := my_center()
	var what := String(center.get("study", ""))
	if state != "linked" or what.is_empty() or int(theirs.get("center", 0)) < 1:
		return 1.0
	return TAUGHT_PACE if int(theirs["steps"].get(what, 0)) > int(steps_of(center).get(what, 0)) else STUDY_PACE

func keep_company(delta: float) -> void:
	here_age += delta
	if not playing():
		near = false
		if companion != null:
			companion.hide()
			tag.hide()
		return
	var far := apart()
	var was := near
	near = far >= 0.0 and far <= float(NEAR[String(here["place"]).get_slice(":", 0)])
	host.sim.set_company(near, study_pace())
	if near and not was:
		meet()
	show_companion(far >= 0.0, delta)
	show_tag(far)

func meet() -> void:
	remember("You and %s are side by side. Every arm job goes faster for both of you." % other_name())
	if other["id"] in met:
		return
	met.append(other["id"])
	met = met.slice(-32)
	save_player()
	if host.achievement_show != null:
		host.achievement_show.waiting.append({"id": "met", "n": 1, "title": "Side by side", "line": "Two probes, one rock. Arm jobs take a third less time while you are near, and you can blow the chips from each other's drill.",
			"part": "", "what": "", "value": "", "was": "", "great": false, "kicker": "YOU AND %s" % other_name().to_upper()})

func show_companion(there: bool, delta: float) -> void:
	if not there or host.wreck_model == null:
		if companion != null:
			companion.hide()
		return
	if companion == null:
		companion = Companion.new()
		host.add_child(companion)
		tag = Look.text("", Look.SMALL, Look.ICE)
		tag.add_theme_constant_override("outline_size", 6)
		tag.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		host.markers.add_child(tag)
	if here["place"] == "ground":
		var ground: Callable = host.crash_ground.ground_y if host.crash_ground != null else Callable()
		companion.follow("ground", Transform3D(Basis(here["q"]), here["p"]), null, Transform3D(host.hull_turn(), host.wreck_model.global_position), ground, delta)
		return
	var flight: Node3D = host.free_flight
	if not flight.visible:
		companion.hide()
		return
	var front: Transform3D = flight._placed(here["p"], here["q"])
	var stern: Variant = null
	if here.has("s"):
		stern = Transform3D(front.basis, flight.origin + flight.axes*(here["s"] as Vector3))
	var own: Transform3D = flight._placed(host.flying_free["position_m"], host.flying_free["attitude"])
	companion.follow("orbit", front, stern, own, Callable(), delta)

## The eye is coarse: the name is written over its picture, not into it.
func show_tag(far: float) -> void:
	if companion == null:
		return
	var at: Vector3 = companion.at.origin + Vector3.UP*1.6
	var camera: Camera3D = host.camera
	tag.text = "%s, %.0f m" % [other_name(), maxf(far, companion.at.origin.distance_to(host.wreck_model.global_position))]
	tag.visible = companion.visible and host.eye_online and not host.terminal.menu.visible and not camera.is_position_behind(at)
	if not tag.visible:
		return
	var area: Rect2 = host.markers.feed_rect()
	var spot: Vector2 = camera.unproject_position(at)/Vector2(host.feed.size)
	tag.reset_size()
	tag.position = area.position + spot*area.size - Vector2(tag.size.x*0.5, tag.size.y)
	tag.visible = area.has_point(tag.position + tag.size*0.5)

## Their drill, while this player could help with it.
func their_drill() -> Dictionary:
	return here.get("hand", {}) if near else {}

func puff() -> bool:
	var drill := their_drill()
	if drill.is_empty() or float(drill["wait"]) > 0.0:
		return false
	drill["wait"] = 1.0          # until their answer says how long
	say({"t": "puff"})
	flush()
	return true

func hear_puff() -> void:
	if playing() and near and host.sim.puff_hand():
		puffs += 1
		if host.hand_drill != null:
			host.hand_drill.tell("%s blew the hole clean. Press harder!" % other_name(), host.hand_drill.Look.ICE)
		if host.interface_cues != null:
			host.interface_cues.tap("clunk")

## A pass is over in which the other player helped: both are told what it brought.
func pass_done(kg: float) -> void:
	if puffs > 0 and state == "linked":
		say({"t": "thanks", "kg": kg})
	puffs = 0

func hear_thanks(m: Dictionary) -> void:
	var kg := clampf(SaveLibrary.number(m.get("kg"), 0.0), 0.0, 100.0)
	if host.hand_drill != null and playing():
		host.hand_drill.tell("Good work! Together you brought up %.2f kg." % kg if kg > 0.0 else "Good work! The piece is free.", host.hand_drill.Look.GREEN)

## What playing together gives just now, one line each.
func bonuses() -> Array:
	var out := []
	var far := apart()
	if near:
		out.append("Side by side: every arm job takes a third less time, for both. When %s drills, press E to blow the chips away." % other_name())
	elif far >= 0.0:
		out.append("%s is %.0f m away. Within %.0f m you work faster and can help each other." % [other_name(), far, NEAR[String(here["place"]).get_slice(":", 0)]])
	var pace: float = study_pace()
	if pace >= TAUGHT_PACE:
		out.append("%s has already worked this program out: you study it four times as fast." % other_name())
	elif pace > 1.0:
		out.append("Two control centers on it: your studies go one and a half times as fast.")
	return out
