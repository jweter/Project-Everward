extends Node
## Read-only presentation of native opening events. No sound by default.
const Bank = preload("res://earned_eye/opening_tones.gd")
const MIX_PATH := "user://genesis_interface_v1.json"
const DEFAULT_LEVEL := 3
var enabled := false
var interface_level := DEFAULT_LEVEL
var alert_level := DEFAULT_LEVEL
var preference_path := ""
var save_failed := false
var player: AudioStreamPlayer
var cues: Dictionary = {}
var last_event := ""
var last_delivery: Dictionary = {}
var event_count := 0
var played_count := 0
var master: Button
var levels: HBoxContainer
var interface_picker: OptionButton
var alert_picker: OptionButton

func _ready() -> void:
	player = AudioStreamPlayer.new()
	add_child(player)
	for cue in Bank.SCORE:
		cues[cue] = Bank.render(cue)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and player != null:
		stop()

func _exit_tree() -> void:
	stop()
	cues.clear()

func stop() -> void:
	player.stop()
	player.stream = null

# Preferences belong to the player, never to a campaign. Only the launched
# scene attaches a real path. Automated fixtures can inject an isolated one.
func load_preferences(path: String) -> void:
	stop()
	preference_path = path
	enabled = false
	save_failed = false
	interface_level = DEFAULT_LEVEL
	alert_level = DEFAULT_LEVEL
	if FileAccess.file_exists(path):
		var file := FileAccess.open(path, FileAccess.READ)
		if file != null and file.get_length() <= 1024:
			var document := JSON.new()
			var saved: Variant = document.data if document.parse(file.get_as_text()) == OK else null
			if saved is Dictionary and saved.get("version") == 1 and saved.get("enabled") is bool \
					and valid_level(saved.get("interface")) and valid_level(saved.get("alerts")):
				enabled = saved.enabled
				interface_level = int(saved.interface)
				alert_level = int(saved.alerts)
	sync_controls()

static func valid_level(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(value) and value >= 0 and value <= 4 and value == floorf(value)

func save_preferences() -> void:
	stop()
	if not preference_path.is_empty():
		var data := JSON.stringify({"version":1, "enabled":enabled, "interface":interface_level, "alerts":alert_level})
		save_failed = not get_parent().write_checkpoint_file(preference_path, data)
	sync_controls()

func set_enabled(value: bool) -> void:
	enabled = value
	save_preferences()

func add_controls(header: HBoxContainer, content: VBoxContainer) -> void:
	master = Button.new()
	master.toggle_mode = true
	master.pressed.connect(func(): set_enabled(master.button_pressed))
	header.add_child(master)
	levels = HBoxContainer.new()
	content.add_child(levels)
	levels.hide()
	interface_picker = add_level("Interface")
	alert_picker = add_level("Power alerts")
	interface_picker.item_selected.connect(func(index: int): interface_level = index; save_preferences())
	alert_picker.item_selected.connect(func(index: int): alert_level = index; save_preferences())
	sync_controls()

func add_level(title: String) -> OptionButton:
	var label := Label.new()
	label.text = title
	levels.add_child(label)
	var picker := OptionButton.new()
	for choice in ["Muted", "25%", "50%", "75%", "100%"]:
		picker.add_item(choice)
	picker.tooltip_text = title + " volume. The master switch controls both channels."
	levels.add_child(picker)
	return picker

func sync_controls() -> void:
	if master == null:
		return
	master.set_pressed_no_signal(enabled)
	master.text = ("Tones on [M]" if enabled else "Tones off [M]") + (" (unsaved)" if save_failed else "")
	master.tooltip_text = "Optional interface tones. Adjust levels in Power. Text warnings stay on."
	interface_picker.select(interface_level)
	alert_picker.select(alert_level)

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
	player.stream = cues[last_event]
	player.volume_db = -18.0 + linear_to_db(delivery.gain)
	# A very small, repeatable detune keeps repeated actions from sounding identical.
	player.pitch_scale = 1.0 + float(int(delivery.seed) % 9 - 4) * 0.001
	player.play()
	played_count += 1
