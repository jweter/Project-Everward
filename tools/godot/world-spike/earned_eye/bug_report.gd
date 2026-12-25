extends CanvasLayer
## F6: report something broken or confusing without leaving the game. The game
## holds still, keeps the picture the player was looking at, and takes a note.
## Each playthrough's reports go into one zip on this computer. Nothing is sent
## anywhere. See docs/BUG_REPORTS.md.
const Look = preload("res://earned_eye/interface_theme.gd")
const LOG_LINES := 80
const RECEIPT_S := 6.0

var host: Node
## Where reports go: the first of these that can be written.
var folders: Array[String] = ["user://bug-reports"]
## This playthrough's zip, once it has a report in it.
var archive := ""
var count := 0
var box: PanelContainer
var shade: ColorRect
var note: TextEdit
var status: Label
var submit_button: Button
var receipt: PanelContainer
var receipt_text: Label
var receipt_left := 0.0
var picture: Image
var facts: Dictionary = {}
var save_text := ""
var was_paused := false
var focus_before: Control

func mount(eye: Node) -> void:
	host = eye
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	var documents := OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	if not documents.is_empty():
		folders.push_front(documents.path_join("Everward bug reports"))
	shade = ColorRect.new()
	shade.color = Color(0, 0, 0, 0.45)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box = PanelContainer.new()
	box.theme = Look.theme()
	box.add_theme_stylebox_override("panel", Look.box(Look.BASALT, 16, 12, 6, Look.LINE))
	center.add_child(box)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	box.add_child(rows)
	var heading := Label.new()
	heading.theme_type_variation = "HeadingLabel"
	heading.text = "REPORT A PROBLEM"
	rows.add_child(heading)
	note = TextEdit.new()
	note.placeholder_text = "What went wrong, or what were you trying to do?"
	note.custom_minimum_size = Vector2(460, 110)
	note.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	rows.add_child(note)
	status = Label.new()
	status.theme_type_variation = "MutedLabel"
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(status)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	rows.add_child(buttons)
	submit_button = Button.new()
	submit_button.theme_type_variation = "PrimaryButton"
	submit_button.text = "Submit [Enter]"
	submit_button.pressed.connect(submit)
	buttons.add_child(submit_button)
	var cancel := Button.new()
	cancel.text = "Cancel [Esc]"
	cancel.pressed.connect(close)
	buttons.add_child(cancel)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(gap)
	var folder := Button.new()
	folder.text = "Open reports folder"
	folder.pressed.connect(open_folder)
	buttons.add_child(folder)
	receipt = PanelContainer.new()
	receipt.theme = Look.theme()
	receipt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(receipt)
	receipt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 12)
	receipt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	receipt_text = Label.new()
	receipt_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	receipt.add_child(receipt_text)
	shade.hide()
	receipt.hide()

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if not shade.visible:
		if event.keycode != KEY_F6:
			return
		open()
	elif event.keycode == KEY_ESCAPE:
		close()
	elif event.keycode in [KEY_ENTER, KEY_KP_ENTER] and not event.shift_pressed and note.has_focus():
		submit()
	elif event.keycode != KEY_F6:
		return
	get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if receipt.visible:
		receipt_left -= delta
		receipt.visible = receipt_left > 0.0

func open() -> void:
	receipt.hide()
	# The last frame drawn is the one the player pressed F6 at.
	picture = get_viewport().get_texture().get_image() if DisplayServer.get_name() != "headless" else null
	facts = describe()
	# The key's release would arrive while the game is paused and be missed.
	if not host.held_drive.is_empty():
		host.release_drive()
	save_text = capture_save()
	was_paused = get_tree().paused
	get_tree().paused = true
	focus_before = get_viewport().gui_get_focus_owner()
	note.clear()
	status.text = "The picture and your place in the game are saved with it. The game is paused."
	show()
	shade.show()
	note.grab_focus()

func close() -> void:
	shade.hide()
	picture = null
	save_text = ""
	get_tree().paused = was_paused
	if is_instance_valid(focus_before) and focus_before.is_visible_in_tree():
		focus_before.grab_focus()

func submit() -> void:
	facts["note"] = note.text.strip_edges()
	facts["commit"] = revision()
	if not write_report():
		status.text = "The report could not be saved. Your note is still here: try again, or copy it."
		return
	close()
	receipt_text.text = "Report %d saved. Keep playing." % count
	receipt.show()
	receipt_left = RECEIPT_S

func open_folder() -> void:
	for folder in ([archive.get_base_dir()] if not archive.is_empty() else folders):
		if DirAccess.dir_exists_absolute(folder) or DirAccess.make_dir_recursive_absolute(folder) == OK:
			OS.shell_open(ProjectSettings.globalize_path(folder))
			return

## Adds the report to a copy of the zip and then swaps it in, so a failure
## part-way never costs an earlier report.
func write_report() -> bool:
	var files := {}
	if picture != null and not picture.is_empty():
		files["screenshot.jpg"] = picture.save_jpg_to_buffer(0.9)
		facts["screenshot"] = "screenshot.jpg"
	else:
		facts["screenshot"] = null
	if not save_text.is_empty():
		files["save.json"] = save_text.to_utf8_buffer()
	files["log.txt"] = log_tail().to_utf8_buffer()
	facts["number"] = count + 1
	files["report.json"] = JSON.stringify(facts, "  ").to_utf8_buffer()
	for folder in ([archive.get_base_dir()] if not archive.is_empty() else folders):
		var target := archive
		if target.is_empty():
			target = folder.path_join("Everward %s.zip" % Time.get_datetime_string_from_system(false, true).replace(":", "-"))
		if pack(target, "%02d" % (count + 1), files):
			archive = target
			count += 1
			return true
	return false

func pack(target: String, name: String, files: Dictionary) -> bool:
	var folder := target.get_base_dir()
	if not DirAccess.dir_exists_absolute(folder) and DirAccess.make_dir_recursive_absolute(folder) != OK:
		return false
	var draft := target + ".partial"
	var adding := FileAccess.file_exists(target)
	if adding and DirAccess.copy_absolute(target, draft) != OK:
		return false
	var zip := ZIPPacker.new()
	var ok := zip.open(draft, ZIPPacker.APPEND_ADDINZIP if adding else ZIPPacker.APPEND_CREATE) == OK
	if ok:
		for file in files:
			ok = ok and zip.start_file(name.path_join(file)) == OK and zip.write_file(files[file]) == OK and zip.close_file() == OK
		ok = zip.close() == OK and ok
	if ok and DirAccess.rename_absolute(draft, target) == OK:
		return true
	if FileAccess.file_exists(draft):
		DirAccess.remove_absolute(draft)
	return false

## What the player was doing, in the game's own words and numbers.
func describe() -> Dictionary:
	var t = host.terminal
	var out := {"schema": 1, "when": Time.get_datetime_string_from_system(false, true),
		"screen": t.active_module if t.menu.visible else ("photo mode" if host.photo_mode.active else "arm view" if host.work_view else "optical view"),
		"next_step": t.guidance_card.source.text, "chosen_project": t.chosen_id,
		"on_screen": host.status.text, "last_command": host.last_command,
		"fps": Performance.get_monitor(Performance.TIME_FPS), "graphics": host.graphics_preset,
		"window": "%dx%d" % [get_window().size.x, get_window().size.y],
		"gpu": RenderingServer.get_video_adapter_name(), "system": OS.get_name(), "engine": Engine.get_version_info()["string"]}
	if host.sim != null and host.ready_for_boot:
		out["played_s"] = float(host.sim.get_tick()) / 1000000.0
		out["energy_j"] = host.sim.get_stored_energy_j()
		out["position"] = Array(host.sim.get_position())
		out["heading_degrees"] = host.survival_energy().get("heading_degrees", 0.0)
	return out

## An ordinary save when one can be made now, else the raw simulation state.
func capture_save() -> String:
	facts["save_blocker"] = host.opening_checkpoint_blocker()
	var text: String = host.capture_opening_checkpoint()
	facts["save_loads"] = not text.is_empty()
	if text.is_empty() and host.sim != null and host.ready_for_boot:
		text = host.sim.save_json()
	facts["save"] = "save.json" if not text.is_empty() else null
	return text

## The end of the engine's own log, without the name of the player's folder.
func log_tail() -> String:
	var path: String = ProjectSettings.get_setting("debug/file_logging/log_path", "user://logs/godot.log")
	var text := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	var lines := text.split("\n")
	text = "\n".join(lines.slice(maxi(0, lines.size() - LOG_LINES)))
	for variable in ["USERPROFILE", "HOME"]:
		var home := OS.get_environment(variable)
		if home.length() > 3:
			text = text.replace(home, "~").replace(home.replace("\\", "/"), "~")
	return text

## The exact source being played: a packaged copy carries it in a file, a checkout is asked.
func revision(stamp := "res://build.txt") -> String:
	if FileAccess.file_exists(stamp):
		return FileAccess.get_file_as_string(stamp).strip_edges()
	var source := ProjectSettings.globalize_path("res://")
	var output := []
	if source.is_empty() or OS.execute("git", ["-C", source, "rev-parse", "HEAD"], output) != 0:
		return ""
	return String(output[0]).strip_edges()
