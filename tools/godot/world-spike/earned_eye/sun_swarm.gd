extends Node3D
## The mirrors of thin film that fly with the dock and send it their light (docs/SUN_COLLECTORS_MK1.md).
## Native says how many there are; this draws each of them, thirty metres wide, some way off. Lives under
## the dock, in the axes of the ring's middle.
const AWAY_M := 430.0
const WIDE_M := 15.0             # half of one
const STEP_M := 19.0             # from one to the next, in a sunflower's pattern
const TOWARD := Vector3(0.78, 0.36, 0.50)      # open sky, for the eye behind the dock too
const OUT_S := 24.0              # a new one unfolds and finds its place
const FILM := """
shader_type spatial;
render_mode cull_disabled;
varying float mine;
void vertex() { mine = fract(sin(float(INSTANCE_ID)*12.9898)*43758.5453); }
void fragment() {
	float spoke = abs(sin(atan(UV.y - 0.5, UV.x - 0.5)*3.0));
	float rim = length(UV - 0.5)*2.0;
	float line = smoothstep(0.05, 0.0, spoke*rim) + smoothstep(0.90, 0.94, rim);
	ALBEDO = mix(vec3(0.34, 0.25, 0.13), vec3(0.16, 0.12, 0.09), clamp(line, 0.0, 1.0));
	METALLIC = 0.4;
	ROUGHNESS = 0.45;
	float glint = pow(0.5 + 0.5*sin(TIME*(0.25 + 0.3*mine) + mine*40.0), 24.0);
	EMISSION = vec3(1.0, 0.78, 0.46)*(0.05 + 0.12*(1.0 - rim) + 1.6*glint)*(1.0 - 0.8*clamp(line, 0.0, 1.0));
}
"""
const LIGHT := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
void fragment() {
	float across = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.5);
	float run = 0.75 + 0.25*sin(UV.y*60.0 + TIME*5.0);
	ALBEDO = vec3(1.0, 0.72, 0.36);
	ALPHA = 0.022*across*run;
}
"""

var film: MultiMeshInstance3D
var beams: MultiMeshInstance3D
var flown := -1.0                # mirrors in their places, and a part of one on its way; -1 before the first look
var middle := Vector3.ZERO       # of the swarm
var was_sun := Vector3.ZERO
var was_to: Array = []
var was_flown := -1.0

static func sheet() -> ArrayMesh:
	var at := PackedVector3Array()
	var uv := PackedVector2Array()
	var up := PackedVector3Array()
	for k in range(6):
		for p in [Vector2.ZERO, Vector2.from_angle(TAU*k/6.0), Vector2.from_angle(TAU*(k + 1)/6.0)]:
			at.append(Vector3(p.x, p.y, 0)*WIDE_M)
			uv.append(p*0.5 + Vector2(0.5, 0.5))
			up.append(Vector3.BACK)
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = at
	all[Mesh.ARRAY_TEX_UV] = uv
	all[Mesh.ARRAY_NORMAL] = up
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	return out

static func _many(under: Node3D, mesh: Mesh, code: String) -> MultiMeshInstance3D:
	var shader := Shader.new()
	shader.code = code
	var dress := ShaderMaterial.new()
	dress.shader = shader
	var node := MultiMeshInstance3D.new()
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.mesh = mesh
	node.material_override = dress
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3.ONE*-800.0, Vector3.ONE*1600.0)
	under.add_child(node)
	return node

func _init() -> void:
	name = "SunSwarm"
	film = _many(self, sheet(), FILM)
	var ray := CylinderMesh.new()
	ray.top_radius = 1.0
	ray.bottom_radius = 0.16
	ray.height = 1.0
	ray.radial_segments = 10
	ray.rings = 1
	ray.cap_top = false
	ray.cap_bottom = false
	beams = _many(self, ray, LIGHT)

## Beside the way to the sun, so that a mirror can turn the light round the corner, and never behind the rock.
static func middle_of(sun: Vector3) -> Vector3:
	var out := TOWARD.normalized()
	var near := out.dot(sun)
	out += sun*(clampf(near, -0.6, 0.5) - near)
	out = out.normalized()
	out.y = maxf(out.y, 0.30)
	return out.normalized()*AWAY_M

static func facing(way: Vector3) -> Basis:
	return Basis.looking_at(-way, Vector3.UP if absf(way.normalized().y) < 0.97 else Vector3.RIGHT)

func place(i: int) -> Vector3:
	var face := facing(middle)
	var a := i*2.39996
	return middle + face*(Vector3(cos(a), sin(a), 0)*STEP_M*sqrt(i + 0.35) + Vector3(0, 0, 9.0*sin(i*1.7)))

## sun: the way to it, in these axes. receivers: where the light goes, one for each sun station.
func follow(count: int, receivers: Array, sun: Vector3, delta: float) -> void:
	visible = count > 0 and not receivers.is_empty()
	if flown < 0.0 or count < flown or count > flown + 3.0:     # another game, or a long time passed
		flown = count
	flown = minf(flown + delta/OUT_S, count)
	if not visible:
		return
	if is_equal_approx(flown, was_flown) and sun.distance_to(was_sun) < 0.002 and receivers == was_to:
		return
	was_flown = flown
	was_sun = sun
	was_to = receivers.duplicate()
	middle = middle_of(sun)
	film.multimesh.instance_count = maxi(film.multimesh.instance_count, count)
	beams.multimesh.instance_count = film.multimesh.instance_count
	film.multimesh.visible_instance_count = count
	beams.multimesh.visible_instance_count = int(flown)
	for i in range(count):
		var to: Vector3 = receivers[(i/12) % receivers.size()]
		var at := place(i)
		var share := clampf(flown - i, 0.0, 1.0)
		if share < 1.0:
			at = to.lerp(at, smoothstep(0.0, 1.0, share))
		var back := (to - at).normalized()
		film.multimesh.set_instance_transform(i, Transform3D(facing((sun + back).normalized())*Basis.from_scale(Vector3.ONE*lerpf(0.05, 1.0, smoothstep(0.1, 0.9, share))), at))
		if i < int(flown):
			var along := to - at          # the thin end is at the sun station
			var turn := Basis(Quaternion(Vector3.DOWN, along.normalized()))
			beams.multimesh.set_instance_transform(i, Transform3D(turn*Basis.from_scale(Vector3(5.0, along.length(), 5.0)), at + along*0.5))
