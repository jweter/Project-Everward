extends CanvasLayer
## DL-01: local-only feedback capture. No network or input telemetry.
const QUEUE := "user://devlink/pending"
var panel: PanelContainer
var note: TextEdit
var status: Label
var screenshot: Image
var busy := false
var prior_pause := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100
	if not OS.is_debug_build() or not "--devlink" in OS.get_cmdline_user_args():
		set_process_input(false)
		queue_free()
		return
	panel = PanelContainer.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(420, 230)
	var layout := VBoxContainer.new()
	panel.add_child(layout)
	var heading := Label.new()
	heading.text = "DevLink — local playtest feedback"
	layout.add_child(heading)
	note = TextEdit.new()
	note.placeholder_text = "Describe the problem or improvement"
	note.custom_minimum_size = Vector2(400, 120)
	layout.add_child(note)
	status = Label.new()
	layout.add_child(status)
	var buttons := HBoxContainer.new()
	layout.add_child(buttons)
	var submit := Button.new()
	submit.text = "Save feedback"
	submit.pressed.connect(_submit)
	buttons.add_child(submit)
	var cancel := Button.new()
	cancel.text = "Cancel"
	cancel.pressed.connect(_close)
	buttons.add_child(cancel)
	panel.hide()

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_F1 and not busy and not panel.visible:
		get_viewport().set_input_as_handled()
		_open()
	elif panel.visible and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_close()
	elif panel.visible and event.keycode == KEY_ENTER and not event.shift_pressed:
		get_viewport().set_input_as_handled()
		_submit()

func _open() -> void:
	busy = true
	prior_pause = get_tree().paused
	get_tree().paused = true
	await RenderingServer.frame_post_draw
	screenshot = get_viewport().get_texture().get_image()
	note.clear()
	status.text = "Saved locally only."
	panel.show()
	note.grab_focus()
	busy = false

func _close() -> void:
	panel.hide()
	screenshot = null
	get_tree().paused = prior_pause

func _submit() -> void:
	if note.text.strip_edges().is_empty():
		status.text = "Enter a note first."
		return
	if screenshot == null or screenshot.is_empty():
		status.text = "Screenshot unavailable. Cancel and retry."
		return
	var result := persist_feedback(QUEUE, note.text, screenshot)
	if result != OK:
		status.text = "Save failed (%s). Your note is retained." % result
		return
	_close()

static func persist_feedback(queue: String, message: String, frame: Image) -> Error:
	if message.strip_edges().is_empty() or frame == null or frame.is_empty():
		return ERR_INVALID_PARAMETER
	var id := Crypto.new().generate_random_bytes(16).hex_encode()
	var staging := queue.path_join("." + id + ".partial")
	var final_path := queue.path_join(id)
	var err := DirAccess.make_dir_recursive_absolute(staging)
	if err != OK:
		return err
	err = frame.save_png(staging.path_join("screenshot.png"))
	if err != OK:
		return err
	var file := FileAccess.open(staging.path_join("feedback.json"), FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify({"schema_version": 1, "id": id, "created_utc": Time.get_datetime_string_from_system(true), "note": message, "screenshot": "screenshot.png"}))
	file.flush()
	err = file.get_error()
	file.close()
	if err != OK:
		return err
	return DirAccess.rename_absolute(staging, final_path)
