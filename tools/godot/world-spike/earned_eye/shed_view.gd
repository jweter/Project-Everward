extends CanvasLayer
## A few seconds from outside when a dead section drops off the hull: the one change
## to your own body the eye in its nose can never see. The clock stands still for it,
## and any key ends it.
const Look = preload("res://earned_eye/interface_theme.gd")
const VisualQuality = preload("res://earned_eye/visual_quality.gd")
const LEAD_S := 1.4
const AFTER_S := 2.2
const SEEN_FROM := {"main-engine":Vector3(-4.6, 1.5, 5.6), "debris-shield":Vector3(5.4, 1.4, -3.4), "main-tankage":Vector3(-3.4, 2.4, 6.4)}
var host: Node
var burden: Node3D
var camera: Camera3D
var line: Label
var bar: PanelContainer
var hidden_layers: Array = []
var id := ""
var clock := 0.0
var ends := INF
var was_running := true
var weighs := 0.0

func mount(eye: Node, hull_burden: Node3D) -> void:
	host = eye
	burden = hull_burden
	layer = 21
	bar = PanelContainer.new()
	bar.theme = Look.theme()
	add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	line = Label.new()
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(line)
	hide()

## Nothing else may be in front of it: a menu, a picture, a reveal or the time-lapse.
func free_to_show() -> bool:
	return host.running and host.eye_online and not host.terminal.menu.visible and not host.time_lapse.active and not host.photo_mode.active \
		and host.flying_free.is_empty() and not host.departing.get("flying", false) and burden.is_visible_in_tree()

func _process(delta: float) -> void:
	if id.is_empty():
		var next: String = burden.waiting()
		if not next.is_empty() and free_to_show():
			start(next)
		return
	clock += delta
	if clock > LEAD_S and burden.parts[id]["state"] == "loose":
		burden.let_go(id)
	if burden.parts[id]["state"] == "gone" and ends == INF:
		ends = clock + AFTER_S
		line.text = "%s is off. You weigh %.0f kg now." % [called(id), weighs]
	follow()
	if clock > ends:
		stop()

func called(section: String) -> String:
	return {"main-engine":"The dead engine", "debris-shield":"The crushed shield", "main-tankage":"The burst tank"}[section]

func start(section: String) -> void:
	id = section
	clock = 0.0
	ends = INF
	weighs = float(host.sim.get_flight_core()["mass_kg"])
	was_running = host.running
	host.running = false
	for child in host.get_children():
		if child is CanvasLayer and child != self and child.visible:
			hidden_layers.append(child)
			child.hide()
	camera = Camera3D.new()
	camera.fov = 46.0
	camera.near = 0.05
	camera.far = 900.0
	host.add_child(camera)
	# A cut may end at night, and the arm carries a lamp.
	var lamp := SpotLight3D.new()
	lamp.light_color = Color(1.0, 0.93, 0.84)
	lamp.light_energy = 5.0
	lamp.spot_range = 16.0
	lamp.spot_angle = 32.0
	camera.add_child(lamp)
	camera.make_current()
	VisualQuality.smooth(get_viewport(), host.graphics_preset, true)
	line.text = "%s comes away.   Any key: go on" % called(id)
	show()
	follow()

func follow() -> void:
	var hull: Transform3D = burden.global_transform.orthonormalized()
	var at: Vector3 = hull*SEEN_FROM[id]
	at.y = maxf(at.y, host.crash_ground.ground_y(at.x, at.z) + 0.5)
	# The eye stays on the hull and glances down after the piece.
	var look: Vector3 = hull.origin.lerp(burden.parts[id]["node"].global_position, 0.35)
	camera.look_at_from_position(at, look)

func stop() -> void:
	if id.is_empty():
		return
	burden.rest(id)
	id = ""
	hide()
	for child in hidden_layers:
		child.show()
	hidden_layers.clear()
	camera.queue_free()
	camera = null
	VisualQuality.smooth(get_viewport(), "low", true)
	host.running = was_running

func _input(event: InputEvent) -> void:
	if id.is_empty():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode != KEY_F11 or event is InputEventMouseButton and event.pressed:
		get_viewport().set_input_as_handled()
		stop()
