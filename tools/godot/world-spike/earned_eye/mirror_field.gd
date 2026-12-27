extends Node3D
## Mirrors cast from the wreck's metal (docs/DEPARTURE_MK1.md). They stand in arcs
## behind the furnace's dish, two square metres each, and turn with the sun so that
## every one of them lights the same hearth. Drawn only: the heat is native.
const CrashSite := preload("res://earned_eye/crash_site.gd")
const CrashGround := preload("res://earned_eye/crash_ground.gd")
const HullDetail := preload("res://earned_eye/hull_detail.gd")
const ROWS := [2, 4, 8, 16, 18]   # 4, 8, 16, 32 and 36 m2, as in salvage.hpp
const TOTAL := 48
const SIDE := 1.414
const HUB := 1.08                 # height of a mirror's middle over the ground
const GROUND := -3.75
## Every place a fallen section can come to rest (salvage_rests in salvage.hpp).
const HULKS := [[-7.6, 9.8], [12.4, 8.6], [-11.4, 13.2], [-6.2, 15.4], [14.6, 11.8], [-14.2, 8.8], [18.6, 9.2], [10.8, 15.0]]

## What a mirror shows. A probe of the scene would cost more than the field is worth,
## so the reflected ray is followed by hand: down to the sand, out to the cliffs, or
## up into the sky.
const REFLECT := """shader_type spatial;
render_mode cull_disabled, unshaded;
uniform vec3 sun = vec3(0.0, 1.0, 0.0);
uniform float light = 1.0;       // how much sun the basin gets, as everywhere else
uniform float floor_y = -3.75;
const vec3 GIANT = vec3(0.2602, 0.3256, -0.9090);   // as in opening_sky.gd
varying vec3 at;
varying vec3 out_way;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233)))*43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f*f*(3.0 - 2.0*f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() {
	at = (MODEL_MATRIX*vec4(VERTEX, 1.0)).xyz;
	out_way = normalize(mat3(MODEL_MATRIX)*NORMAL);
}
void fragment() {
	vec3 look = normalize(at - CAMERA_POSITION_WORLD);
	vec3 n = normalize(out_way);
	float day = light;
	vec3 sand = vec3(0.36, 0.215, 0.130);
	if (dot(n, look) > 0.0) {
		ALBEDO = vec3(0.055, 0.056, 0.060)*(0.12 + 0.88*day)*(0.7 + 0.5*clamp(-n.y, 0.0, 1.0));
	} else {
		// Cast plate is not optical glass: slow waves bend the picture a little.
		vec2 wave = vec2(noise(at.xy*3.1 + at.z*2.0), noise(at.zy*3.3 + at.x*2.0)) - 0.5;
		n = normalize(n + vec3(wave.x, 0.0, wave.y)*0.018);
		vec3 r = reflect(look, n);
		vec3 haze = vec3(0.32, 0.26, 0.20);
		vec3 seen;
		float ridge = 0.14 + 0.11*noise(vec2(atan(r.x, r.z)*7.0, 1.0)) + 0.03*noise(vec2(atan(r.x, r.z)*31.0, 4.0));
		if (r.y < -0.004) {
			float far = (at.y - floor_y)/-r.y;
			vec2 hit = (at + r*far).xz;
			float soft = 1.0/(1.0 + far*0.06);
			float grain = mix(0.5, noise(hit*2.3)*0.6 + noise(hit*9.0)*0.4, soft);
			seen = mix(sand*(0.72 + 0.56*grain), haze, 1.0 - exp(-far*0.012));
		} else if (r.y < ridge) {
			float strata = noise(vec2(r.y*90.0, atan(r.x, r.z)*3.0));
			seen = mix(sand*(0.55 + 0.45*strata), haze, 0.45);
		} else {
			// The same sky as overhead: dust low down, then nearly space, and the giant in it.
			float dust = (1.0 - exp(-0.062/(r.y + 0.030)))/0.8734;
			seen = haze*dust + vec3(0.012, 0.026, 0.062)*(1.0 - dust);
			float off = dot(r, GIANT);
			if (off > 0.9801) {
				vec3 round_it = normalize((r - GIANT*off)*5.03 - GIANT*sqrt(max(1.0 - (1.0 - off*off)*25.3, 0.0)));
				float lit = smoothstep(-0.10, 0.65, dot(round_it, sun));
				float belts = 0.62 + 0.38*noise(vec2(dot(round_it, vec3(0.42, 0.90, 0.10))*9.0, 2.0));
				seen += vec3(0.42, 0.33, 0.27)*belts*lit*(1.0 - dust);
			}
			seen += haze*0.8*pow(max(dot(r, sun), 0.0), 6.0);
		}
		float glare = max(dot(r, sun), 0.0);
		seen = seen*(0.035 + 0.965*day) + vec3(1.0, 0.90, 0.74)*day*(pow(glare, 60.0)*1.2 + pow(glare, 1800.0)*40.0);
		// Dust settles on the plate, most along its lower edge.
		float film = 0.10 + 0.16*noise(at.xz*2.7 + at.y*3.0) + 0.22*smoothstep(0.35, 0.0, UV.y);
		seen = mix(seen, sand*(0.10 + 0.90*max(dot(n, sun), 0.0))*day, film);
		ALBEDO = seen*0.46;
	}
}
"""

var glass: MultiMeshInstance3D
var frames: MultiMeshInstance3D
var posts: MultiMeshInstance3D
var spots := PackedVector2Array()
var hearth := Vector3.INF
var shown := 0
var seen_sun := Vector3.ZERO

func _ready() -> void:
	name = "MirrorField"
	var metal := ShaderMaterial.new()
	metal.shader = Shader.new()
	metal.shader.code = REFLECT
	var strut := HullDetail._metal(Color(0.30, 0.305, 0.31), 0.85, 0.45)
	glass = _many("Mirrors", _panel(), metal)
	frames = _many("Frames", _frame(), strut)
	posts = _many("Posts", _post(), strut)
	hide()

func _many(label: String, mesh: Mesh, mat: Material) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.mesh = mesh
	node.multimesh.instance_count = TOTAL
	node.multimesh.visible_instance_count = 0
	node.material_override = mat
	add_child(node)
	return node

# Cast plate, slightly dished by hand: four facets a few millimetres out of true.
func _panel() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var h := SIDE/4.0
	for ix in [-1, 1]:
		for iy in [-1, 1]:
			var c := Vector3(ix*h, iy*h, 0.0)
			var e := h - 0.012
			var tilt := Vector3(ix*0.006, iy*0.006, 0.0)
			var corner := func(x: float, y: float) -> Vector3: return c + Vector3(x*e, y*e, tilt.x*x + tilt.y*y)
			for v in [corner.call(-1, -1), corner.call(1, 1), corner.call(1, -1), corner.call(-1, -1), corner.call(-1, 1), corner.call(1, 1)]:
				st.set_uv(Vector2(v.x, v.y)/SIDE + Vector2(0.5, 0.5))
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()

func _beam(st: SurfaceTool, a: Vector3, b: Vector3, r: float, sides := 6) -> void:
	var up := (b - a).normalized()
	var x := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	var z := x.cross(up)
	for i in range(sides):
		var p := (x*cos(TAU*i/sides) + z*sin(TAU*i/sides))*r
		var q := (x*cos(TAU*(i + 1)/sides) + z*sin(TAU*(i + 1)/sides))*r
		for v in [a + p, b + q, b + p, a + p, a + q, b + q]:
			st.add_vertex(v)

func _frame() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var h := SIDE/2.0
	for s in [-1.0, 1.0]:
		_beam(st, Vector3(-h, s*h, -0.02), Vector3(h, s*h, -0.02), 0.014)
		_beam(st, Vector3(s*h, -h, -0.02), Vector3(s*h, h, -0.02), 0.014)
		_beam(st, Vector3(s*h*0.98, -h*0.98, -0.03), Vector3(0, 0, -0.10), 0.010)
		_beam(st, Vector3(s*h*0.98, h*0.98, -0.03), Vector3(0, 0, -0.10), 0.010)
	_beam(st, Vector3(-0.16, 0, -0.10), Vector3(0.16, 0, -0.10), 0.035, 8)
	st.generate_normals()
	return st.commit()

func _post() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	_beam(st, Vector3(0, -0.15, 0), Vector3(0, HUB - 0.05, 0), 0.030, 8)
	for i in range(3):
		var a := TAU*i/3.0 + 0.5
		_beam(st, Vector3(cos(a)*0.34, -0.03, sin(a)*0.34), Vector3(0, 0.42, 0), 0.014)
	st.generate_normals()
	return st.commit()

static func _open(p: Vector2, taken: PackedVector2Array, hearth_at: Vector2) -> bool:
	if not CrashGround.ROAM.grow(-0.8).has_point(p) or CrashGround.on_ramp_footprint(Vector3(p.x, 0, p.y), 1.6):
		return false
	for rest in HULKS:
		if Vector2(rest[1], -rest[0]).distance_to(p) < 2.0:
			return false
	for rock in CrashSite.floor_rocks():
		var c := CrashSite.point(rock["native"])
		var at := Vector2(c.x, c.z)
		if at.distance_to(p) < float(rock["radius"]) + 1.4:
			return false
		# The tender's road to any rock in its range stays open.
		if at.distance_to(hearth_at) < 30.0 and Geometry2D.get_closest_point_to_segment(p, hearth_at, at).distance_to(p) < 1.25:
			return false
	for q in taken:
		if q.distance_to(p) < 1.95:
			return false
	return true

## Where the mirrors stand, scene x and z, nearest first. The wreck works from the
## hearth's open side, so the field fans out on the dish's side.
static func layout(hearth_at: Vector3, dish_at: Vector3) -> PackedVector2Array:
	var h := Vector2(hearth_at.x, hearth_at.z)
	var out := (Vector2(dish_at.x, dish_at.z) - h).normalized()
	var found := PackedVector2Array()
	for ring in range(12):
		var r := 6.0 + 2.3*ring
		var step := 2.15/r
		for i in range(int(1.75/step)*2 + 1):
			# Middle first, then left and right in turn; every second ring is staggered.
			@warning_ignore("integer_division")
			var a := step*((i + 1)/2)*(1.0 if i % 2 else -1.0) + (step*0.5 if ring % 2 else 0.0)
			var p := h + out.rotated(a)*r
			if _open(p, found, h):
				found.append(p)
				if found.size() == TOTAL:
					return found
	return found

func focus() -> Vector3:
	return hearth + Vector3.UP*0.17

func standing() -> int:
	return shown

func mirror(i: int) -> Transform3D:
	var at := Vector3(spots[i].x, GROUND + HUB, spots[i].y)
	# A mirror faces halfway between the sun and what it lights.
	var face := (seen_sun + (focus() - at).normalized()).normalized()
	return Transform3D(Basis.looking_at(-face, Vector3.UP), at)

## info: get_furnace; cast: ids of cast parts; toward_sun: unit vector.
func sync(info: Dictionary, cast: Array, toward_sun: Vector3, light: float = 1.0) -> void:
	var count := 0
	if bool(info.get("built", false)):
		for n in range(ROWS.size()):
			if "mirror-row-%d" % (n + 1) in cast:
				count += ROWS[n]
	visible = count > 0
	if not visible:
		shown = 0
		return
	glass.material_override.set_shader_parameter("sun", toward_sun.normalized())
	glass.material_override.set_shader_parameter("light", light)
	var h: PackedFloat64Array = info["hearth"]
	var at := Vector3(h[1], GROUND, -h[0])
	var moved := at != hearth
	if moved:
		var d: PackedFloat64Array = info["dish"]
		hearth = at
		spots = layout(at, Vector3(d[1], d[2], -d[0]))
		for i in range(spots.size()):
			posts.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, i*1.9), Vector3(spots[i].x, GROUND, spots[i].y)))
	count = mini(count, spots.size())
	var turned := toward_sun.y > 0.02 and toward_sun.normalized().distance_squared_to(seen_sun) > 0.00002
	if not moved and not turned and count == shown:
		return
	if toward_sun.y > 0.02:   # they stay as they were when the sun set
		seen_sun = toward_sun.normalized()
	elif seen_sun == Vector3.ZERO:
		seen_sun = Vector3.UP
	shown = count
	for i in range(count):
		var pose := mirror(i)
		glass.multimesh.set_instance_transform(i, pose)
		frames.multimesh.set_instance_transform(i, pose)
	for node in [glass, frames, posts]:
		node.multimesh.visible_instance_count = count
