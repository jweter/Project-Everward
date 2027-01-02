extends CanvasLayer
## Esc: the game stops, and this menu saves, loads, changes settings or quits.
## The same panel is the title screen. See docs/PAUSE_AND_READING.md.
const Look = preload("res://earned_eye/interface_theme.gd")
const SaveLibrary = preload("res://earned_eye/save_library.gd")
const VisualQuality = preload("res://earned_eye/visual_quality.gd")
const Upgrades = preload("res://earned_eye/upgrade_sounds.gd")
const SETTINGS := "user://everward_settings.json"
## Leaving with less than this much play since the last save asks nothing.
const UNSAVED_S := 5.0
const KEYS := [
	["Esc", "pause menu"], ["Tab", "open or close the onboard computer"], ["F5", "saves"], ["F6", "report a problem"], ["F11", "full screen or window"],
	["W S A D", "drive and turn, once a drive is fitted (arrow keys work too)"], ["J", "let JosÃ© drive you somewhere, or take the wheel back"], ["B", "survey the basin"], ["R", "read a rock's light"], ["F", "furnace, or cut up wreckage"], ["E", "hold to lean on the drill or cutter while it works"],
	["N   G", "choose the next specimen, acquire it"], ["V", "switch between the forward and work view"], ["I", "letters, once somebody has left"], ["O   X", "optics on, optics off"],
	["C   H", "computer on, hibernate"], ["T", "speed up time"], ["Space", "hop or launch, once you can"], ["P", "photo mode"], ["M", "sound on or off"]]

## Set by "Quit to main menu", read by the scene that loads next.
static var show_title := false

var host: Node
## Only the launched game leaves the program or loads scenes; a test reads `left`.
var live := false
var left := ""
var settings_path := ""
var shade: ColorRect
var heading: Label
var body: VBoxContainer
var note: Label
var page := ""
var title := false
var focus_before: Control
## What a quit does once the question about unsaved play is answered.
var leaving := ""

func mount(eye: Node) -> void:
	host = eye
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	live = get_tree().current_scene == eye and DisplayServer.get_name() != "headless"
	shade = ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.theme = Look.theme()
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", Look.box(Look.BASALT, 24, 18, 6, Look.LINE))
	center.add_child(box)
	var rows := VBoxContainer.new()
	rows.custom_minimum_size.x = 380
	rows.add_theme_constant_override("separation", 10)
	box.add_child(rows)
	heading = Label.new()
	heading.theme_type_variation = "HeadingLabel"
	heading.add_theme_font_size_override("font_size", 22)
	rows.add_child(heading)
	note = Label.new()
	note.theme_type_variation = "MutedLabel"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(note)
	body = VBoxContainer.new()
	rows.add_child(body)
	shade.hide()
	if live:
		get_tree().auto_accept_quit = false
		settings_path = SETTINGS
		load_settings()

func _notification(what: int) -> void:
	# The window's own close button. A second press never argues.
	if what == NOTIFICATION_WM_CLOSE_REQUEST and live:
		if shade.visible and page == "leave":
			leave("desktop")
		else:
			ask_to_leave("desktop")

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or event.keycode != KEY_ESCAPE:
		return
	if not shade.visible:
		# Fast time has its own any-key stop.
		if host.time_lapse.active or host.photo_mode.active:
			return
		open()
	elif page != "main":
		show_page("main")
	elif not title:
		close()
	get_viewport().set_input_as_handled()

func open(as_title := false) -> void:
	if shade.visible:
		return
	title = as_title
	if not host.held_drive.is_empty():
		host.release_drive()
	if host.free_flight != null:
		host.free_flight.let_go()
	focus_before = get_viewport().gui_get_focus_owner()
	get_tree().paused = true
	shade.color.a = 1.0 if title else 0.55
	shade.show()
	show_page("main")

func close() -> void:
	hush()
	shade.hide()
	leaving = ""
	title = false
	get_tree().paused = false
	if is_instance_valid(focus_before) and focus_before.is_visible_in_tree():
		focus_before.grab_focus()

func button(text: String, action: Callable, why_not := "", primary := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 34
	b.disabled = not why_not.is_empty()
	b.tooltip_text = why_not
	if primary:
		b.theme_type_variation = "PrimaryButton"
	b.pressed.connect(action)
	body.add_child(b)
	return b

func unsaved_s() -> float:
	if host.sim == null or not host.opening_available():
		return 0.0
	return absf(float(host.sim.get_tick()) / 1000000.0 - host.saved_at_s)

func save_blocker() -> String:
	return host.opening_checkpoint_blocker()

func library() -> RefCounted:
	return host.terminal.saves.library

func newest() -> Dictionary:
	for entry in library().entries():
		if entry["readable"]:
			return entry
	return {}

## A sound being tried out ends with the page it was asked for on.
func hush() -> void:
	if host.interface_cues != null:
		host.interface_cues.trial.stop()

func show_page(which: String, message := "") -> void:
	hush()
	page = which
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	call("_page_" + which)
	if not message.is_empty():
		note.text = message
	note.visible = not note.text.is_empty()
	for child in body.get_children():
		if child is Button and not child.disabled:
			child.grab_focus()
			break

func _page_main() -> void:
	leaving = ""
	if title:
		heading.text = "EVERWARD"
		var last := newest()
		note.text = "" if last.is_empty() else "Last save: %s, %s." % [last["name"], SaveLibrary.stamp(last["unix"])]
		if not last.is_empty():
			button("Continue", load_game.bind(last["path"]), "", true)
		button("New game", close, "", last.is_empty())
		button("Load game", show_page.bind("load"), "" if not last.is_empty() else "There are no saves yet.")
	else:
		heading.text = "PAUSED"
		var blocker := save_blocker()
		note.text = "Time has stopped: nothing drains the battery."
		if not blocker.is_empty():
			note.text += "\nSaving has to wait: " + blocker
		button("Resume [Esc]", close, "", true)
		button("Save game", save_game, blocker)
		button("Load game", show_page.bind("load"))
	button("Settings", show_page.bind("settings"))
	button("Controls", show_page.bind("controls"))
	if title:
		button("Quit to desktop", leave.bind("desktop"))
		return
	button("Report a problem [F6]", report)
	button("Save and quit", save_and_quit, save_blocker())
	button("Quit to main menu", ask_to_leave.bind("menu"))
	button("Quit to desktop", ask_to_leave.bind("desktop"))

func _page_load() -> void:
	heading.text = "LOAD GAME"
	note.text = "Choose a save." if title else "Choose a save. Anything since your last save is lost."
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(460, 260)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for entry in library().entries():
		var b := button("%s    %s" % [entry["name"], SaveLibrary.stamp(entry["unix"])], load_game.bind(entry["path"]), "" if entry["readable"] else "This file is damaged and cannot be loaded.")
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.reparent(list)
	button("Back [Esc]", show_page.bind("main"))

func _page_controls() -> void:
	heading.text = "CONTROLS"
	note.text = "The keys that work right now are always listed under the camera picture."
	var grid := GridContainer.new()
	grid.columns = 2
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(460, 260)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.focus_mode = Control.FOCUS_ALL
	body.add_child(scroll)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	for pair in KEYS:
		var key := Label.new()
		key.text = pair[0]
		key.add_theme_color_override("font_color", Look.AMBER)
		grid.add_child(key)
		var what := Label.new()
		what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		what.text = pair[1]
		grid.add_child(what)
	button("Back [Esc]", show_page.bind("main"))

func _page_settings() -> void:
	heading.text = "SETTINGS"
	note.text = ""
	var graphics := OptionButton.new()
	var names: Array = VisualQuality.PRESETS.keys()
	for name in names:
		graphics.add_item("Graphics: " + String(name))
	graphics.select(names.find(host.graphics_preset))
	graphics.item_selected.connect(func(i: int):
		host.set_graphics(names[i])
		save_settings()
		note.text = "The picture changes now. Stones and dust follow when the game is next started."
		note.show())
	body.add_child(graphics)
	var switches := [["Full screen [F11]", get_window().mode == Window.MODE_FULLSCREEN, func(on: bool): get_window().mode = Window.MODE_FULLSCREEN if on else Window.MODE_MAXIMIZED],
		["Hold time while I read the onboard computer", host.hold_while_reading, func(on: bool): host.hold_while_reading = on; save_settings()]]
	if host.interface_cues != null:
		switches.append(["Sound (levels are in Power)", host.interface_cues.enabled, func(on: bool): host.interface_cues.set_enabled(on)])
	for entry in switches:
		var b := CheckButton.new()
		b.text = entry[0]
		b.set_pressed_no_signal(entry[1])
		b.toggled.connect(entry[2])
		body.add_child(b)
	if host.interface_cues != null:
		upgrade_sounds(host.interface_cues)
	button("Back [Esc]", show_page.bind("main"))

## Which sound a finished upgrade makes. Choosing one plays it.
func upgrade_sounds(cues: Node) -> void:
	var style := OptionButton.new()
	Upgrades.fill(style, "Upgrade sound: ")
	style.select(Upgrades.index(cues.wins_style))
	style.item_selected.connect(func(i: int): cues.set_wins_style(i); heard(cues))
	body.add_child(style)
	var level := OptionButton.new()
	for words in ["muted", "25%", "50%", "75%", "100%"]:
		level.add_item("Upgrade volume: " + words)
	level.select(cues.wins_level)
	level.item_selected.connect(func(i: int): cues.set_wins_level(i); heard(cues, i > 0))
	body.add_child(level)
	var row := HBoxContainer.new()
	body.add_child(row)
	for great in [false, true]:
		var b := button("Hear a great achievement" if great else "Hear an upgrade", func(): heard(cues, true, great))
		b.reparent(row)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func heard(cues: Node, play := false, great := false) -> void:
	if play:
		cues.try_out(great)
	note.text = (Upgrades.STYLES[cues.wins_style]["says"] + " " + cues.wins_silenced()).strip_edges()
	note.show()

func _page_leave() -> void:
	heading.text = "QUIT WITHOUT SAVING?"
	var blocker := save_blocker()
	note.text = "%s of play since your last save would be lost." % span(unsaved_s())
	if not blocker.is_empty():
		note.text += "\nSaving has to wait: " + blocker
	button("Save and quit", save_and_quit, blocker, blocker.is_empty())
	button("Quit without saving", func(): leave(leaving))
	button("Keep playing [Esc]", close)

static func span(seconds: float) -> String:
	if seconds < 90.0:
		return "%.0f seconds" % seconds
	return "%.0f minutes" % (seconds / 60.0) if seconds < 5400.0 else "%.1f hours" % (seconds / 3600.0)

func report() -> void:
	close()
	host.bug_report.open()

func save_game() -> void:
	var path: String = library().save("")
	show_page("main", "Not saved. Your other saves are unchanged." if path.is_empty() else "Saved as \"%s\"." % library().describe(path, "")["name"])

func load_game(path: String) -> void:
	if not library().load_save(path):
		show_page(page, "That save could not be loaded. Nothing has changed.")
		return
	close()

func save_and_quit() -> void:
	var where := leaving if not leaving.is_empty() else "desktop"
	# The library reads the file back before it says it was written.
	if library().save("").is_empty():
		show_page("main", "Not saved, so the game stays open. Your other saves are unchanged.")
		return
	leave(where)

func ask_to_leave(where: String) -> void:
	if title or unsaved_s() < UNSAVED_S:
		leave(where)
		return
	open()
	leaving = where
	show_page("leave")

func leave(where: String) -> void:
	left = where
	if not live:
		return
	get_tree().paused = false
	if where == "menu":
		show_title = true
		get_tree().auto_accept_quit = true
		get_tree().reload_current_scene()
	else:
		get_tree().quit()

func load_settings() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(settings_path)) if FileAccess.file_exists(settings_path) else null
	if not data is Dictionary:
		return
	if data.get("hold_while_reading") is bool:
		host.hold_while_reading = data["hold_while_reading"]
	# A choice on the command line wins.
	if data.get("graphics") is String and VisualQuality.PRESETS.has(data["graphics"]) and VisualQuality.preset_from_args(OS.get_cmdline_user_args(), "").is_empty():
		host.saved_graphics = data["graphics"]

func save_settings() -> void:
	if settings_path.is_empty():
		return
	var file := FileAccess.open(settings_path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"graphics": host.graphics_preset, "hold_while_reading": host.hold_while_reading}))
