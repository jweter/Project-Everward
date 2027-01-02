extends Node3D
## The swarm round another world, seen from the ship (docs/SWARM_MK1.md): the ring they fly, each
## of them as a point of light with its trail, and their way down from the ship and back up to it.
## Where they are follows from the same numbers as in the simulation.
const Globe := preload("res://earned_eye/living_globe.gd")
const LIGHT := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
void fragment() { ALBEDO = COLOR.rgb*COLOR.a; }
"""
const SPOT := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
void vertex() {
	vec4 mid = VIEW_MATRIX*MODEL_MATRIX*vec4(0.0, 0.0, 0.0, 1.0);
	// Never smaller than a few points of the picture.
	float big = max(length(MODEL_MATRIX[0].xyz), -mid.z*0.0055);
	MODELVIEW_MATRIX = mat4(vec4(big, 0.0, 0.0, 0.0), vec4(0.0, big, 0.0, 0.0), vec4(0.0, 0.0, big, 0.0), mid);
}
void fragment() {
	float r = length(UV - 0.5)*2.0;
	ALBEDO = mix(vec3(0.35, 0.75, 1.0), vec3(1.0), exp(-r*r*18.0))*(exp(-r*r*22.0)*3.0 + 0.35*exp(-r*r*5.0))*smoothstep(1.0, 0.7, r);
}
"""
const ICE := Color(0.45, 0.80, 1.0)
const AMBER := Color(1.0, 0.70, 0.28)
const RED := Color(1.0, 0.32, 0.22)
const TAIL := 22
const DOWN_S := 16.0                     # a craft's way from the ship to the ring, as it is drawn
const AFTER_S := 0.55                    # one after another

var lines := ImmediateMesh.new()
var points := MultiMesh.new()
var heart: ShaderMaterial

func _init() -> void:
	name = "SwarmRing"
	var ribbon := MeshInstance3D.new()
	ribbon.mesh = lines
	ribbon.material_override = _paint(LIGHT)
	ribbon.extra_cull_margin = 10.0
	add_child(ribbon)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	points.transform_format = MultiMesh.TRANSFORM_3D
	points.mesh = quad
	var node := MultiMeshInstance3D.new()
	node.multimesh = points
	node.material_override = _paint(SPOT)
	node.extra_cull_margin = 10.0
	add_child(node)

static func _paint(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = code
	return m

## On a ring that leans so far, this angle after it crosses the middle going north.
static func on_ring(tilt: float, node: float, a: float, r: float) -> Vector3:
	var east: Vector3 = Globe.spot(0.0, node + PI*0.5)
	return (Globe.spot(0.0, node)*cos(a) + (east*cos(tilt) + Vector3.UP*sin(tilt))*sin(a))*r

## How far craft k is on its way down from the ship: 0 there, 1 in its ring.
static func down(s: Dictionary, k: int) -> float:
	if s["stage"] == "back":
		return smoothstep(0.0, 1.0, clampf((float(s["back_s"]) - 0.8*k)/(float(s["back_all_s"]) - 24.0), 0.0, 1.0))
	return smoothstep(0.0, 1.0, clampf((float(s["age_s"]) - AFTER_S*k)/DOWN_S, 0.0, 1.0))

func show_swarm(s: Dictionary, wanted_deg: float, choosing: bool, eye: Camera3D) -> void:
	lines.clear_surfaces()
	var away: bool = not s.is_empty() and s["stage"] in ["out", "back"] and s.has("node")
	points.visible_instance_count = 0
	visible = away or choosing and not s.is_empty() and s.has("node") and s["stage"] == "aboard"
	if not visible:
		return
	var r := float(s["low_r"])
	var node := float(s["node"])
	var tilt := deg_to_rad(float(s["tilt_deg"]))
	lines.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	if away:
		_ring(tilt, node, r, Color(ICE, 0.10), 0.0022, 0)
	if choosing and s["stage"] != "back" and (not away or absf(wanted_deg - float(s["tilt_deg"])) > 0.4):
		_ring(deg_to_rad(wanted_deg), node, r, Color(AMBER if String(s.get("ring_blocker", "")) == "" else RED, 0.75), 0.0042, 4)
	if away:
		var n := int(s["count"])
		if points.instance_count != n:
			points.instance_count = n
		points.visible_instance_count = n
		var from := eye.position + eye.basis*Vector3(0.0, -0.10, -0.42)
		var turn := TAU*float(s["age_s"])/float(s["round_s"])
		var gap := minf(TAU/n*0.72, 0.62)/TAIL
		for k in range(n):
			var u := down(s, k)
			var a := turn + TAU*k/n
			var was := Vector3.ZERO
			for j in range(TAIL):
				# Behind it lies where it was: round the ring, or up the way it came from.
				var uj := clampf(u - j*0.014, 0.0, 1.0) if s["stage"] == "out" else clampf(u + j*0.014, 0.0, 1.0)
				var at := _between(from, on_ring(tilt, node, a - j*gap, r), uj)
				if j == 0:
					points.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE*lerpf(0.006, 0.020, u)), at))
				elif u > 0.0:
					_piece(was, at, 0.0055*(1.0 - float(j)/TAIL), Color(ICE, 0.85*pow(1.0 - float(j - 1)/TAIL, 1.6)), Color(ICE, 0.85*pow(1.0 - float(j)/TAIL, 1.6)), eye.position)
				was = at
	# A surface needs something in it.
	_piece(Vector3.ZERO, Vector3(0.001, 0, 0), 0.0001, Color(0, 0, 0, 0), Color(0, 0, 0, 0), Vector3.UP)
	lines.surface_end()

static func _between(ship: Vector3, place: Vector3, u: float) -> Vector3:
	if u >= 1.0:
		return place
	# Never through the ground: the way bends out to where the place lies.
	var mid := (ship.normalized() + place.normalized()*1.05).normalized()*lerpf(ship.length(), place.length(), 0.62) if (ship.normalized() + place.normalized()*1.05).length() > 0.05 else Vector3.UP*1.8
	return ship.lerp(mid, u).lerp(mid.lerp(place, u), u)

func _ring(tilt: float, node: float, r: float, ink: Color, wide: float, dashes: int) -> void:
	var n := 180
	var eye: Vector3 = get_viewport().get_camera_3d().position if is_inside_tree() and get_viewport().get_camera_3d() != null else Vector3.UP*3.0
	for i in range(n):
		if dashes > 0 and i % dashes == dashes - 1:
			continue
		var a := on_ring(tilt, node, TAU*i/n, r)
		var b := on_ring(tilt, node, TAU*(i + 1)/n, r)
		_piece(a, b, wide, ink, ink, eye)

## A flat piece of light from a to b that turns its broad side to the eye.
func _piece(a: Vector3, b: Vector3, wide: float, ink_a: Color, ink_b: Color, eye: Vector3) -> void:
	var side := (b - a).cross(eye - a).normalized()*wide*0.5
	for v in [[a - side, ink_a], [a + side, ink_a], [b + side, ink_b], [a - side, ink_a], [b + side, ink_b], [b - side, ink_b]]:
		lines.surface_set_color(v[1])
		lines.surface_add_vertex(v[0])
