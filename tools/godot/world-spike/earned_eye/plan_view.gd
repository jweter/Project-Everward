extends Node3D
## Your station as it will be (docs/BUILD_LIST_MK1.md): what stands is solid, what is on the build
## list hangs in its place as a drawing in light. Made of the same pieces as the real one.
const SpaceDock := preload("res://earned_eye/space_dock.gd")
const DockWorks := preload("res://earned_eye/dock_works.gd")
const ControlRoom := preload("res://earned_eye/control_room.gd")
const StationBoom := preload("res://earned_eye/station_boom.gd")
const SwarmView := preload("res://earned_eye/swarm_view.gd")
const PANEL_PX := 466.0
const LIGHT := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec3 ink = vec3(0.45, 0.80, 1.0);
uniform float force = 1.0;
varying vec3 at;
void vertex() { at = (MODEL_MATRIX*vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float edge = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 1.6);
	float line = smoothstep(0.80, 1.0, sin(at.y*16.0 - TIME*1.8));
	ALBEDO = ink;
	ALPHA = force*(0.035 + 0.34*edge + 0.07*line);
}
"""
static var _code: Shader

var camera: Camera3D
var ring: SpaceDock
var real: Node3D
var room: ControlRoom
var boom: StationBoom
var drawn: Array = []            # of the list: {at, dress} or {} for what has no place here
var signature := []
var clock := 0.0
var yaw := 0.35
var near := 1.0
var chosen := -1
var aim := Vector3.ZERO
var reach := 0.0
var points: Array[Vector3] = []  # what has to be in the picture
var ring_m := 4.0
var ring_up_m := 6.0
var works: Dictionary = {}

func _ready() -> void:
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color(0.012, 0.017, 0.026)
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color(0.46, 0.58, 0.78)
	sky.environment.ambient_light_energy = 0.55
	sky.environment.glow_enabled = true
	sky.environment.glow_intensity = 0.5
	sky.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(sky)
	add_child(SwarmView.far_stars())
	for way in [[Vector3(-0.5, -0.55, -0.7), Color(1.0, 0.90, 0.76), 2.6], [Vector3(0.7, 0.2, 0.6), Color(0.45, 0.62, 0.95), 0.9]]:
		var sun := DirectionalLight3D.new()
		sun.look_at_from_position(Vector3.ZERO, way[0], Vector3.UP)
		sun.light_color = way[1]
		sun.light_energy = way[2]
		add_child(sun)
	camera = Camera3D.new()
	camera.fov = 38.0
	camera.far = 300.0
	add_child(camera)

static func light(ink: Color, force := 1.0) -> ShaderMaterial:
	if _code == null:
		_code = Shader.new()
		_code.code = LIGHT
	var out := ShaderMaterial.new()
	out.shader = _code
	out.set_shader_parameter("ink", Vector3(ink.r, ink.g, ink.b))
	out.set_shader_parameter("force", force)
	return out

static func draw_in(node: Node, dress: Material) -> void:
	if node is Light3D:
		node.visible = false
	elif node is MeshInstance3D:
		node.material_override = dress
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		draw_in(child, dress)

static func middle(node: Node3D) -> Vector3:
	var box := AABB()
	var any := false
	for m in node.find_children("*", "MeshInstance3D", true, false):
		var one: AABB = node.global_transform.affine_inverse()*m.global_transform*m.get_aabb()
		box = box.merge(one) if any else one
		any = true
	return node.transform*box.get_center() if any else node.position

func read(dock: Dictionary, now: Dictionary) -> void:
	works = now
	ring_m = float(dock["ring_m"])
	ring_up_m = float(dock["ring_up_m"])
	if ring == null:
		ring = SpaceDock.new()
		ring.info = dock
		add_child(ring)
		aim = Vector3(0, ring_up_m, 0)
	ring.follow(dock, Vector3.ZERO, 0.0)
	var station: Dictionary = now["station"]
	var is_now := [now["build_list"]["items"].map(func(x): return x["what"]), station["modules"], station["adrift"], station["places"], now["center"]["level"], now["factory"]["built"], now["factory"]["silos_built"], now["making"]]
	if is_now != signature:
		signature = is_now.duplicate(true)
		_build()

func _build() -> void:
	if real != null:
		real.queue_free()
	real = Node3D.new()
	real.position.y = ring_up_m
	add_child(real)
	drawn.clear()
	var station: Dictionary = works["station"]
	var list: Array = signature[0]
	var making := String(works["making"])
	var level := int(works["center"]["level"])
	var stands := level
	level += int(making == "center")
	var all: int = level + list.count("center")
	# The control center, its later levels in light.
	room = ControlRoom.new()
	real.add_child(room)
	var center: Dictionary = works["center"].duplicate()
	center["level"] = all
	room.follow(center, works, ring_m, 0.0)
	for i in range(stands, room.parts.size()):
		draw_in(room.parts[i], light(Color(1.0, 0.72, 0.36)))
	# The boom, as long as the list makes it.
	var open := int(station["places"])
	var taken: Array = station["modules"]
	boom = StationBoom.new()
	real.add_child(boom)
	var longer := station.duplicate()
	longer["places"] = clampi(all, open, int(station["places_most"]))
	longer["adrift"] = ""
	boom.follow(longer, {}, Vector3i.ZERO, ring_m, 0.0)
	for i in range(boom.rims.size()):
		if i >= open:
			draw_in(boom.rims[i]["root"], light(Color(0.45, 0.80, 1.0), 0.6))
	for i in range(boom.trusses.size()):
		if i*2 >= open:
			draw_in(boom.trusses[i], light(Color(0.45, 0.80, 1.0), 0.6))
	var place := taken.size()
	for kind in [String(station["adrift"]), making if making in works["station"]["blockers"] else ""]:
		if kind != "":
			_module(kind, place, Color(1.0, 0.72, 0.36))
			place += 1
	var maker := DockWorks.new()
	var silos := int(works["factory"]["silos_built"])
	if works["factory"]["built"]:
		real.add_child(maker._hall(ring_m))
		for i in range(silos):
			real.add_child(maker._silo(ring_m, i))
	silos += int(making == "silo")
	for what in list:
		if what == "center":
			level += 1
			var at := Vector3(0, ControlRoom.height(ring_m), 0)
			var dress: ShaderMaterial = null
			if level <= room.parts.size():
				dress = light(Color(0.45, 0.80, 1.0))
				draw_in(room.parts[level - 1], dress)
				at += middle(room.parts[level - 1])
			drawn.append({"at":at, "dress":dress})
		elif what == "silo":
			var tank: Node3D = maker._silo(ring_m, silos)
			silos += 1
			real.add_child(tank)
			var dress := light(Color(0.45, 0.80, 1.0))
			draw_in(tank, dress)
			drawn.append({"at":middle(tank), "dress":dress})
		elif what == "seed" or place >= int(station["places_most"]):
			drawn.append({})
		else:
			drawn.append(_module(what, place, Color(0.45, 0.80, 1.0)))
			place += 1
	maker.free()
	points.clear()
	for p in [Vector3(ring_m, 0, 0), Vector3(-ring_m, 0, 0), Vector3(0, -ring_m, 0), Vector3(0, ring_m + 4.0 + minf(all, 5)*0.7, 0)]:
		points.append(real.position + p)
	if works["factory"]["built"]:
		points.append(real.position + Vector3(-ring_m - 5.0, -7.5, 1.4))
	for i in range(maxi(place, longer["places"])):
		for side in [Vector3(1.6, 0, 4.4), Vector3(-1.6, 0, 4.4), Vector3.ZERO]:
			points.append(real.position + StationBoom.place(i, ring_m)*side)

func _module(kind: String, place: int, ink: Color) -> Dictionary:
	var node := boom.build(kind)
	node.transform = StationBoom.place(place, ring_m)
	boom.add_child(node)
	var dress := light(ink)
	draw_in(node, dress)
	return {"at":node.transform*Vector3(0, 0, 1.9), "dress":dress}

## Where on the screen the thing with this number on the list hangs, or INF.
func seen(i: int) -> Vector2:
	if i < 0 or i >= drawn.size() or drawn[i].is_empty():
		return Vector2.INF
	var at: Vector3 = real.global_transform*drawn[i]["at"]
	return Vector2.INF if camera.is_position_behind(at) else camera.unproject_position(at)

func follow(delta: float) -> void:
	if real == null:
		return
	clock += delta
	for i in range(drawn.size()):
		if drawn[i].get("dress") != null:
			var on := i == chosen
			var ink := Color(1.0, 0.80, 0.42) if on else Color(0.45, 0.80, 1.0)
			drawn[i]["dress"].set_shader_parameter("ink", Vector3(ink.r, ink.g, ink.b))
			drawn[i]["dress"].set_shader_parameter("force", 1.9 + 0.5*sin(clock*3.0) if on else 1.0)
	# All of it in the part the panel leaves free, whichever way it is turned.
	var turn := yaw + 0.10*sin(clock*0.12)
	var way := Vector3(sin(turn), 0.30, cos(turn)).normalized()
	var right := Vector3.UP.cross(way).normalized()
	var up := way.cross(right)
	var low := Vector3.ONE*INF
	var high := -Vector3.ONE*INF
	for p in points:
		var q := Vector3(p.dot(right), p.dot(up), p.dot(way))
		low = low.min(q)
		high = high.max(q)
	var mid := (low + high)*0.5
	var want := right*mid.x + up*mid.y + way*mid.z
	var size := camera.get_viewport().get_visible_rect().size
	var free := clampf((size.x - PANEL_PX)/size.x, 0.3, 1.0)
	var tall := tan(deg_to_rad(camera.fov*0.5))
	var wide := tall*size.x/size.y
	# Above it stands the title, below it nothing.
	var far := maxf((high.x - low.x)*0.5/(wide*free*0.92), (high.y - low.y)*0.5/(tall*0.80)) + (high.z - low.z)*0.5
	var k := 1.0 if delta <= 0.0 or reach <= 0.0 else minf(1.0, delta*2.5)
	aim = aim.lerp(want, k)
	reach = lerpf(reach, far, k)
	camera.h_offset = reach*near*wide*(1.0 - free)
	camera.v_offset = reach*near*tall*0.08
	camera.look_at_from_position(aim + way*reach*near, aim, Vector3.UP)
