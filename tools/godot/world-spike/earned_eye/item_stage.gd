extends SubViewportContainer
## The chosen thing on a slow turntable. Drag to turn it yourself. It obeys the same
## rule of colour as the pictures, and rests while its screen is closed.
const Models = preload("res://earned_eye/item_models.gd")
const Pictures = preload("res://earned_eye/item_pictures.gd")
const Look = preload("res://earned_eye/interface_theme.gd")
var view: SubViewport
var camera: Camera3D
var thing: Node3D
var shown := ""
var held := false
var grey: ShaderMaterial

func _init() -> void:
	stretch = true
	custom_minimum_size = Vector2(200, 190)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tooltip_text = "Drag to turn it."
	grey = ShaderMaterial.new()
	grey.shader = Shader.new()
	grey.shader.code = "shader_type canvas_item; uniform float colour = 0.0; void fragment(){ vec4 c=texture(TEXTURE,UV); COLOR=vec4(mix(vec3(dot(c.rgb,vec3(0.2126,0.7152,0.0722))),c.rgb,colour),c.a); }"
	material = grey
	view = SubViewport.new()
	add_child(view)
	if not Pictures._blind():
		camera = Pictures.studio(view, true)

func present(lot: String, form: String, metal := "") -> void:
	var key := "%s|%s|%s" % [lot, form, metal]
	if key == shown or camera == null:
		return
	shown = key
	if thing != null:
		view.remove_child(thing)
		thing.queue_free()
	thing = Models.build(form, lot, metal)
	thing.rotation.y = 0.45
	view.add_child(thing)
	Pictures.aim(camera, thing, form)

func _process(delta: float) -> void:
	if thing != null and is_visible_in_tree():
		grey.set_shader_parameter("colour", 1.0 if Pictures.in_colour(shown.get_slice("|", 0) if shown.get_slice("|", 1) in ["rock", "heap", "rubble", "dust", "coupon", "slag", "bit"] else "") else 0.0)
		if not held:
			thing.rotation.y += delta*0.35

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		held = event.pressed
		accept_event()
	elif event is InputEventMouseMotion and held and thing != null:
		thing.rotation.y += event.relative.x*0.012
		accept_event()
