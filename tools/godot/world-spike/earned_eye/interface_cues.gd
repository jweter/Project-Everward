extends Node
## Read-only presentation of native opening events. No sound by default.
const Bank = preload("res://earned_eye/opening_tones.gd")
const Machine = preload("res://earned_eye/machine_sounds.gd")
const Files = preload("res://earned_eye/sound_files.gd")
const Music = preload("res://earned_eye/music.gd")
const Upgrades = preload("res://earned_eye/upgrade_sounds.gd")
const MIX_PATH := "user://genesis_interface_v1.json"
const DEFAULT_LEVEL := 3
var enabled := false
var interface_level := DEFAULT_LEVEL
var alert_level := DEFAULT_LEVEL
## Machine sounds: arms, fixture, heater, drills, drive, engine and jets.
## Gated by the same master switch, so a fresh start stays silent.
const MACHINE_DEFAULT := 2
var machine_level := MACHINE_DEFAULT
var machine_players: Dictionary = {}
var machine_state: Dictionary = {}
var machine_heard: Dictionary = {}
var machine_played := 0
## After a stop, restore or first frame, the next observation only resyncs:
## it never replays a seat or drive change that the player did not just cause.
var machine_resync := true
var machine_picker: OptionButton
var running: Dictionary = {}     # loop from a file: {power 0..1, on, held_s, db}
const MUSIC_DEFAULT := 3
var music_level := MUSIC_DEFAULT
var music: Node
var music_picker: OptionButton
## Fanfares, for what the player has built (docs/ACHIEVEMENTS_MK1.md). They are the one
## sound a fresh start makes unasked: only a player who has turned sound off never hears them.
const WINS_DEFAULT := 3
var wins_level := WINS_DEFAULT
var wins: AudioStreamPlayer
var wins_picker: OptionButton
var wins_style := Upgrades.DEFAULT
var style_picker: OptionButton
var trial: AudioStreamPlayer     # a sound the player asks to hear, also while the game is paused
var trials := 0
var wins_heard := 0
var chosen := false              # the player has made a choice about sound
var preference_path := ""
var save_failed := false
var player: AudioStreamPlayer
var cues: Dictionary = {}
var last_event := ""
var last_delivery: Dictionary = {}
var event_count := 0
var played_count := 0
var master: Button
var levels: HFlowContainer
var interface_picker: OptionButton
var alert_picker: OptionButton

func _ready() -> void:
	player = AudioStreamPlayer.new()
	add_child(player)
	for cue in Bank.SCORE:
		cues[cue] = Bank.render(cue)
	for cue in Machine.SPEC:
		var p := AudioStreamPlayer.new()
		p.stream = Machine.render(cue)
		add_child(p)
		machine_players[cue] = p
	for cue in Files.LOOPS:
		var p := AudioStreamPlayer.new()
		p.stream = Files.stream(cue, true)
		add_child(p)
		machine_players[cue] = p
		running[cue] = {"power":0.0, "on":false, "held_s":0.0, "db":0.0}
		for tail in ["start", "stop"]:
			var name: String = Files.LOOPS[cue].get(tail, "")
			if not name.is_empty() and not machine_players.has(name):
				var end := AudioStreamPlayer.new()
				end.stream = Files.stream(name)
				add_child(end)
				machine_players[name] = end
	music = Music.new()
	add_child(music)
	wins = AudioStreamPlayer.new()
	add_child(wins)
	trial = AudioStreamPlayer.new()
	trial.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(trial)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and player != null:
		stop()

func _exit_tree() -> void:
	stop()
	cues.clear()

func stop() -> void:
	player.stop()
	player.stream = null
	wins.stop()
	trial.stop()
	stop_machine()

func stop_machine() -> void:
	machine_resync = true
	for p in machine_players.values():
		p.stop()
	for r in running.values():
		r["power"] = 0.0
		r["on"] = false

## Motors take a moment to come up to speed and to run out.
func _process(delta: float) -> void:
	for cue in running:
		var r: Dictionary = running[cue]
		var p: AudioStreamPlayer = machine_players[cue]
		if not r["on"] and r["power"] <= 0.0:
			if p.playing:      # switched on and off again within one frame
				p.stop()
			continue
		var how: Dictionary = Files.LOOPS[cue]
		r["power"] = move_toward(r["power"], 1.0 if r["on"] else 0.0, delta / float(how["up"] if r["on"] else how["down"]))
		if r["on"]:
			r["held_s"] += delta
		if r["power"] <= 0.0:
			p.stop()
			continue
		p.volume_db = float(r["db"]) + linear_to_db(r["power"])
		p.pitch_scale = lerpf(how["low"], 1.0, r["power"]) * (strain if cue in ["drill", "cutter"] else 1.0)

## A hand on the tool is heard: it labours lower the harder it is pressed, and whines as it runs hot.
var strain := 1.0
func lean(bite: float, heat: float) -> void:
	strain = 1.0 - 0.22 * clampf(bite, 0.0, 1.2) + 0.45 * clampf(heat, 0.0, 1.0)

## One short machine sound, for something the simulation just reported.
func tap(cue: String) -> void:
	if not enabled or machine_level == 0 or get_tree().paused:
		return
	machine_players[cue].volume_db = -16.0 + linear_to_db(0.25 * machine_level)
	machine_players[cue].play()

func switch_loop(cue: String, on: bool, db: float) -> void:
	var r: Dictionary = running[cue]
	var how: Dictionary = Files.LOOPS[cue]
	r["db"] = db + float(how["db"])
	if on == r["on"]:
		return
	r["on"] = on
	if on:
		r["held_s"] = 0.0
		if not machine_players[cue].playing:
			machine_players[cue].volume_db = -80.0
			machine_players[cue].pitch_scale = how["low"]
			machine_players[cue].play()
			if how.has("start"):
				play_tail(how["start"], r["db"])
		machine_played += 1
		machine_heard[cue] = int(machine_heard.get(cue, 0)) + 1
	elif how.has("stop") and r["held_s"] >= Files.TAIL_AFTER_S:
		play_tail(how["stop"], r["db"])

func play_tail(name: String, db: float) -> void:
	machine_players[name].volume_db = db
	machine_players[name].play()

# Preferences belong to the player, never to a campaign. Only the launched
# scene attaches a real path. Automated fixtures can inject an isolated one.
func load_preferences(path: String) -> void:
	stop()
	preference_path = path
	enabled = false
	chosen = false
	save_failed = false
	interface_level = DEFAULT_LEVEL
	alert_level = DEFAULT_LEVEL
	machine_level = MACHINE_DEFAULT
	music_level = MUSIC_DEFAULT
	wins_level = WINS_DEFAULT
	wins_style = Upgrades.DEFAULT
	if FileAccess.file_exists(path):
		var file := FileAccess.open(path, FileAccess.READ)
		if file != null and file.get_length() <= 1024:
			var document := JSON.new()
			var saved: Variant = document.data if document.parse(file.get_as_text()) == OK else null
			# Version 2 added the machine level, version 3 the music, version 4 the fanfares, version 5 which
			# of them, and whether sound was ever switched: before, every file meant it was.
			if saved is Dictionary and saved.get("enabled") is bool and valid_level(saved.get("interface")) and valid_level(saved.get("alerts")) \
					and (saved.get("version") == 1 or (saved.get("version") in [2.0, 3.0, 4.0, 5.0] and valid_level(saved.get("machine")) and (saved.version == 2 or valid_level(saved.get("music"))) and (saved.version < 4 or valid_level(saved.get("wins"))))):
				enabled = saved.enabled
				chosen = saved.get("chosen") != false
				interface_level = int(saved.interface)
				alert_level = int(saved.alerts)
				if saved.version >= 2:
					machine_level = int(saved.machine)
				if saved.version >= 3:
					music_level = int(saved.music)
				if saved.version >= 4:
					wins_level = int(saved.wins)
				if Upgrades.valid(saved.get("style")):
					wins_style = saved.style
	sync_controls()

static func valid_level(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(value) and value >= 0 and value <= 4 and value == floorf(value)

func save_preferences() -> void:
	stop()
	if not preference_path.is_empty():
		var data := JSON.stringify({"version":5, "enabled":enabled, "chosen":chosen, "style":wins_style, "interface":interface_level, "alerts":alert_level, "machine":machine_level, "music":music_level, "wins":wins_level})
		save_failed = not get_parent().write_checkpoint_file(preference_path, data)
	sync_controls()

func set_enabled(value: bool) -> void:
	enabled = value
	chosen = true
	save_preferences()

func add_controls(header: HBoxContainer, content: VBoxContainer) -> void:
	master = Button.new()
	master.toggle_mode = true
	master.pressed.connect(func(): set_enabled(master.button_pressed))
	header.add_child(master)
	levels = HFlowContainer.new()      # a narrow window gives them two rows
	content.add_child(levels)
	levels.hide()
	interface_picker = add_level("Interface")
	alert_picker = add_level("Power alerts")
	machine_picker = add_level("Machine")
	machine_picker.tooltip_text = "Machine sounds: arms, drills, fixture, heater, drive, engine and jets. The master switch controls every channel."
	music_picker = add_level("Music")
	music_picker.tooltip_text = "Music, from the launch on. The master switch controls every channel."
	wins_picker = add_level("Upgrades")
	wins_picker.tooltip_text = "What you hear when you have built something. Heard on a fresh start too, until you turn sound off."
	wins_picker.item_selected.connect(set_wins_level)
	style_picker = OptionButton.new()
	style_picker.tooltip_text = "The sound of a finished upgrade. Choosing one plays it."
	Upgrades.fill(style_picker)
	style_picker.item_selected.connect(set_wins_style)
	wins_picker.get_parent().add_child(style_picker)
	interface_picker.item_selected.connect(func(index: int): interface_level = index; save_preferences())
	machine_picker.item_selected.connect(func(index: int): machine_level = index; save_preferences())
	music_picker.item_selected.connect(func(index: int): music_level = index; save_preferences())
	alert_picker.item_selected.connect(func(index: int): alert_level = index; save_preferences())
	sync_controls()

func add_level(title: String) -> OptionButton:
	var label := Label.new()
	label.text = title
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 5)
	levels.add_child(pair)
	pair.add_child(label)
	var picker := OptionButton.new()
	for choice in ["Muted", "25%", "50%", "75%", "100%"]:
		picker.add_item(choice)
	picker.tooltip_text = title + " volume. The master switch controls every channel."
	pair.add_child(picker)
	return picker

func sync_controls() -> void:
	if master == null:
		return
	master.set_pressed_no_signal(enabled)
	master.text = "[M]" + (" (unsaved)" if save_failed else "")
	master.icon = preload("res://earned_eye/icons.gd").get_icon("sound" if enabled else "silent", 24, Color.WHITE)
	master.tooltip_text = ("Turn sound off. " if enabled else "Turn sound on. ") + "Interface tones, machine sounds and music. Adjust levels in Power. Text warnings stay on."
	interface_picker.select(interface_level)
	alert_picker.select(alert_level)
	machine_picker.select(machine_level)
	music_picker.select(music_level)
	wins_picker.select(wins_level)
	style_picker.select(Upgrades.index(wins_style))

func observe(sim: Object, online: bool, blocked: bool, target: float) -> void:
	if sim == null or not sim.has_method("poll_opening_cue"):
		stop()
		return
	if not online and last_event not in ["empty", "critical", "charged"] and player.playing:
		stop()
	var scale := 0.25 if enabled else 0.0
	var delivery: Dictionary = sim.poll_opening_cue(blocked, target, interface_level * scale, alert_level * scale)
	if delivery.is_empty():
		return
	last_delivery = delivery
	last_event = delivery.name
	event_count += 1
	if delivery.gain <= 0.0 or not cues.has(last_event) or get_tree().paused:
		return
	# The two that matter most have a voice of their own.
	var alert: String = Files.ALERTS.get(last_event, "")
	player.stream = cues[last_event] if alert.is_empty() else Files.stream(alert)
	player.volume_db = (-18.0 if alert.is_empty() else -6.0) + linear_to_db(delivery.gain)
	# A very small, repeatable detune keeps repeated actions from sounding identical.
	player.pitch_scale = 1.0 + float(int(delivery.seed) % 9 - 4) * 0.001
	player.play()
	played_count += 1

## Machine sounds follow observed native state only: a motor sound plays only
## while an arm joint is actually moving, the heater only while a sealed cycle
## is heating, and so on. Nothing here changes the simulation.
func observe_machine(sim: Object, main_engine := false) -> void:
	var now := Machine.observe(sim, main_engine)
	var plan := Machine.events(now if machine_resync else machine_state, now)
	machine_state = now
	machine_resync = false
	var gain := 0.25 * machine_level * (MAKE_ROOM if wins.playing else 1.0) if enabled else 0.0
	if gain <= 0.0 or get_tree().paused:
		stop_machine()
		return
	var db := -16.0 + linear_to_db(gain)
	for cue in plan["once"]:
		var p: AudioStreamPlayer = machine_players[cue]
		p.volume_db = db
		p.play()
		machine_played += 1
		machine_heard[cue] = int(machine_heard.get(cue, 0)) + 1
	for cue in plan["loops"]:
		if running.has(cue):
			switch_loop(cue, plan["loops"][cue], -4.0 + linear_to_db(gain))
			continue
		var p: AudioStreamPlayer = machine_players[cue]
		if plan["loops"][cue]:
			p.volume_db = db
			if not p.playing:
				p.play()
				machine_played += 1
				machine_heard[cue] = int(machine_heard.get(cue, 0)) + 1
		elif p.playing:
			p.stop()

func observe_flight(departure: Dictionary, voyage: Dictionary, delta: float) -> void:
	music.follow(departure, voyage, 0.25 * music_level * (MAKE_ROOM if wins.playing else 1.0) if enabled else 0.0, delta)

## Everything else steps back while a fanfare plays.
const MAKE_ROOM := 0.4
func fanfare(great: bool, turn: int) -> void:
	if wins_level == 0 or not enabled and chosen or get_tree().paused:
		return
	trial.stop()
	wins.stream = Files.stream(Upgrades.pick(wins_style, great, turn))
	wins.volume_db = linear_to_db(0.25 * wins_level)
	wins.play()
	wins_heard += 1

func set_wins_level(level: int) -> void:
	wins_level = level
	save_preferences()

## Choosing a sound plays it.
func set_wins_style(index: int) -> void:
	wins_style = Upgrades.STYLES.keys()[index]
	save_preferences()
	try_out()

## Heard because the player asked, so also with sound off or muted.
func try_out(great := false) -> void:
	wins.stop()
	trial.stream = Files.stream(Upgrades.pick(wins_style, great, trials))
	trial.volume_db = linear_to_db(0.25 * (wins_level if wins_level > 0 else WINS_DEFAULT))
	trial.play()
	trials += 1

## Why an upgrade would be silent in the game, or nothing.
func wins_silenced() -> String:
	if chosen and not enabled:
		return "Sound is off, so the game itself stays silent."
	return "Upgrades are muted, so the game itself stays silent." if wins_level == 0 else ""
