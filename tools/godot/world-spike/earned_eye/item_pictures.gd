extends Node
## Pictures of what the probe carries. Each thing is modelled once in a small dark
## studio, photographed, and kept; `of` answers at once with an empty picture that
## fills in a moment later. A rock is grey until its tests have shown what it is, or
## until colour filters are fitted; what the probe made or carries is always in colour. Without a screen (tests, servers) an icon stands in.
const Models = preload("res://earned_eye/item_models.gd")
const SampleLook = preload("res://earned_eye/sample_look.gd")
const Icons = preload("res://earned_eye/icons.gd")
const SIDE := 288
## Icons for the forms, when nothing can be photographed.
const SIGNS := {"heap": "rock", "rubble": "rock", "dust": "rock", "ingot": "ingot", "cast": "ingot", "coupon": "ingot", "slag": "rock", "tray": "box", "coil": "wire", "bead": "parts", "solar": "solar", "cell": "cell", "gas": "gas", "scrap": "parts", "bit": "drill"}

static var _desk: Node
static var _kept := {}
static var _waiting: Array[Dictionary] = []
static var _colour := false
static var _named := {}
static var _bodies := {}
var view: SubViewport
var table: Node3D
var current := {}
var wait := 0

static func _blind() -> bool:
	return DisplayServer.get_name() == "headless"

## Colour comes with the filters. Every picture is then taken again.
static func set_colour(on: bool) -> void:
	if on == _colour:
		return
	_colour = on
	for key: String in _kept:
		_ask(key)

## The rocks whose tests have named them. A newly named one is photographed again, in colour.
static func set_named(rocks: Array) -> void:
	for rock: String in rocks:
		rock = SampleLook.source_of(rock)
		if not _named.has(rock):
			_named[rock] = true
			for key: String in _kept:
				if key.get_slice("|", 1) == rock:
					_ask(key)

static func in_colour(lot := "") -> bool:
	return _colour or lot.is_empty() or _named.has(SampleLook.source_of(lot))

## A picture of one thing. `form` is a shape of item_models.gd, `metal` an element's name.
static func of(lot: String, form := "rock", metal := "") -> Texture2D:
	var rock := SampleLook.source_of(lot) if form in ["rock", "heap", "rubble", "dust", "coupon", "slag", "bit"] else ""
	var key := "%s|%s|%s" % [form, rock, metal]
	if not _kept.has(key):
		if _blind():
			_kept[key] = Icons.get_icon(SIGNS.get(form, "rock"), 64, Color(0.7, 0.72, 0.74))
		else:
			_kept[key] = ImageTexture.create_from_image(Image.create(SIDE, SIDE, false, Image.FORMAT_RGBA8))
			_ask(key)
	return _kept[key]

## A picture of something that stands in the world, taken from a copy of it. `body` gives
## the node to copy, and is asked again for each picture.
static func of_body(id: String, body: Callable) -> Texture2D:
	var key := "body||" + id
	if not _kept.has(key):
		if _blind():
			return Icons.get_icon("Workers", 64, Color(0.7, 0.72, 0.74))
		_bodies[key] = body
		_kept[key] = ImageTexture.create_from_image(Image.create(SIDE, SIDE, false, Image.FORMAT_RGBA8))
		_ask(key)
	return _kept[key]

static func _copy(node: Node3D) -> Node3D:
	var out := Node3D.new()
	for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if not part.is_visible_in_tree() and node.is_visible_in_tree() or part.mesh == null:
			continue
		var twin := MeshInstance3D.new()
		twin.mesh = part.mesh
		twin.material_override = part.material_override
		for i in part.get_surface_override_material_count():
			twin.set_surface_override_material(i, part.get_surface_override_material(i))
		twin.transform = node.global_transform.affine_inverse()*part.global_transform
		out.add_child(twin)
	return out

static func _ask(key: String) -> void:
	if _blind() or _waiting.any(func(w): return w["key"] == key):
		return
	_waiting.append({"key": key})
	if not is_instance_valid(_desk):
		_desk = load("res://earned_eye/item_pictures.gd").new()
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_desk)

## The lamps and the dark room, shared with the turning model beside the list.
static func studio(into: SubViewport, clear: bool) -> Camera3D:
	into.own_world_3d = true
	into.transparent_bg = clear
	into.msaa_3d = Viewport.MSAA_4X
	var world := WorldEnvironment.new()
	var env := SampleLook.studio()
	env.fog_enabled = false
	if clear:
		env.background_mode = Environment.BG_CLEAR_COLOR
		env.glow_enabled = false
	env.ambient_light_energy = 1.25
	world.environment = env
	into.add_child(world)
	for lamp in [[Vector3(-0.85, -0.6, 0.0), 2.3, Color(1.0, 0.96, 0.90), true], [Vector3(-0.35, 2.5, 0.0), 1.1, Color(0.70, 0.84, 1.0), false], [Vector3(-0.15, 1.2, 0.0), 0.5, Color(1.0, 0.9, 0.8), false]]:
		var light := DirectionalLight3D.new()
		light.rotation = lamp[0]
		light.light_energy = lamp[1]
		light.light_color = lamp[2]
		light.shadow_enabled = lamp[3]
		light.directional_shadow_max_distance = 8.0
		into.add_child(light)
	var camera := Camera3D.new()
	camera.fov = 26.0
	into.add_child(camera)
	return camera

## How much of its box a shape really fills, seen from where the camera stands.
const FILLS := {"rock": 0.70, "heap": 0.80, "coupon": 0.84, "solar": 0.86, "gas": 0.84, "cell": 0.86, "bit": 0.86, "coil": 0.90, "scrap": 0.84}

static func aim(camera: Camera3D, thing: Node3D, form: String) -> void:
	var box := AABB()
	var first := true
	for part: MeshInstance3D in thing.find_children("*", "MeshInstance3D", true, false):
		var to_top := Transform3D()
		var node: Node3D = part
		while node != thing:
			to_top = node.transform*to_top
			node = node.get_parent()
		var one := to_top*part.get_aabb()
		box = one if first else box.merge(one)
		first = false
	var middle := box.get_center()
	var reach := box.size.length()*0.5
	var from := Vector3(0.0, 0.52, 1.0).normalized()
	camera.look_at_from_position(middle + from*(reach/sin(deg_to_rad(13.0)))*float(FILLS.get(form, 0.94)), middle)

func _ready() -> void:
	view = SubViewport.new()
	view.size = Vector2i(SIDE, SIDE)
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	studio(view, true)
	table = Node3D.new()
	view.add_child(table)

func _process(_delta: float) -> void:
	if not current.is_empty():
		wait -= 1
		if wait <= 0:
			_keep()
		return
	if _waiting.is_empty():
		return
	current = _waiting.pop_front()
	for old in table.get_children():
		table.remove_child(old)
		old.queue_free()
	var parts: PackedStringArray = String(current["key"]).split("|")
	var thing: Node3D
	if parts[0] == "body":
		var node: Node3D = _bodies[current["key"]].call() if (_bodies[current["key"]] as Callable).is_valid() else null
		if node == null:
			_kept.erase(current["key"])   # asked for again the next time it is shown
			current = {}
			return
		thing = _copy(node)
	else:
		thing = Models.build(parts[0], parts[1], parts[2])
	thing.rotation.y = 2.5 if parts[0] == "body" else 0.45
	table.add_child(thing)
	aim(view.get_camera_3d(), thing, parts[0])
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	wait = 3

func _keep() -> void:
	var shot := view.get_texture().get_image()
	if shot != null and not shot.is_empty():
		shot.convert(Image.FORMAT_RGBA8)
		if not in_colour(String(current["key"]).get_slice("|", 1)):
			shot.adjust_bcs(1.0, 1.0, 0.0)
		var kept: ImageTexture = _kept[current["key"]]
		kept.set_image(shot)
	current = {}
