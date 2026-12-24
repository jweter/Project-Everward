extends CanvasLayer
## Photo mode: a full-colour look at the reconstructed crash site with the HUD
## hidden. Read-only. It pauses the opening clock, spends no energy, adds no
## sensor data and shows only what the scene already draws for a working eye.
const Look = preload("res://earned_eye/interface_theme.gd")
const VisualQuality = preload("res://earned_eye/visual_quality.gd")
const TARGET := Vector3(-0.3, -1.7, 0.0)
const FOLDER := "user://photos"
var host: Node
var camera: Camera3D
var bar: PanelContainer
var hint: Label
var hidden_layers: Array = []
var was_running := true
var yaw := -2.32
var pitch := 0.20
var distance := 8.4
var active := false
var last_saved := ""

func mount(eye: Node) -> void:
	host = eye
	layer = 20
	bar = PanelContainer.new()
	bar.theme = Look.theme()
	add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint = Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bar.add_child(hint)
	hide()

func available() -> bool:
	return host != null and host.eye_online and host.integrated_awakening and not host.research_demo

func enter() -> bool:
	if active or not available():
		return false
	active = true
	was_running = host.running
	host.running = false
	hidden_layers.clear()
	for child in host.get_children():
		if child is CanvasLayer and child != self and child.visible:
			hidden_layers.append(child)
			child.hide()
	camera = Camera3D.new()
	camera.fov = 52.0
	camera.near = 0.05
	camera.far = 900.0
	host.add_child(camera)
	camera.make_current()
	VisualQuality.smooth(get_viewport(), host.graphics_preset, true)
	aim()
	say("Photo mode. The clock is paused.")
	show()
	return true

func leave() -> void:
	if not active:
		return
	active = false
	hide()
	for child in hidden_layers:
		child.show()
	hidden_layers.clear()
	camera.queue_free()
	VisualQuality.smooth(get_viewport(), "low", true)
	camera = null
	host.running = was_running

func say(text: String) -> void:
	hint.text = text + "   Drag or arrow keys: look around.   Wheel or + / -: zoom.   Enter: save picture.   P or Esc: return."

func aim() -> void:
	pitch = clampf(pitch, -0.12, 1.2)
	distance = clampf(distance, 3.5, 18.0)
	var center: Vector3 = TARGET + host.wreck_model.position
	var at := center + Vector3(sin(yaw)*cos(pitch), sin(pitch), cos(yaw)*cos(pitch))*distance
	# Stay above the ground, however low the view is dragged.
	at.y = maxf(at.y, host.crash_ground.ground_y(at.x, at.z) + 0.35)
	camera.look_at_from_position(at, center)

func save_picture() -> void:
	bar.hide()
	await RenderingServer.frame_post_draw
	var picture := get_viewport().get_texture().get_image()
	bar.show()
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var path := FOLDER + "/everward_%s.png" % Time.get_datetime_string_from_system().replace(":", "-")
	if picture != null and picture.save_png(path) == OK:
		last_saved = path
		say("Saved to " + ProjectSettings.globalize_path(path) + ".")
	else:
		say("The picture could not be saved.")

func _input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventMouseMotion:
		if event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT):
			yaw -= event.relative.x*0.006
			pitch += event.relative.y*0.006
			aim()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance *= 0.92
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance *= 1.08
		aim()
	elif event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_P, KEY_ESCAPE:
				if not event.echo:
					leave()
			KEY_ENTER, KEY_KP_ENTER:
				if not event.echo:
					save_picture()
			KEY_LEFT: yaw -= 0.06
			KEY_RIGHT: yaw += 0.06
			KEY_UP: pitch += 0.04
			KEY_DOWN: pitch -= 0.04
			KEY_EQUAL, KEY_PLUS, KEY_KP_ADD: distance *= 0.92
			KEY_MINUS, KEY_KP_SUBTRACT: distance *= 1.08
			KEY_F11: return
		if active:
			aim()
	else:
		return
	# No game key may act while the HUD that explains it is hidden.
	get_viewport().set_input_as_handled()
