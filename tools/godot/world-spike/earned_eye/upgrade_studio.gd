extends Node
## A dark hall with one lit thing in it (docs/UPGRADE_REVEAL_MK1.md): the probe, a bot or a
## building, copied out of the world, with the new pieces apart from the rest. New pieces are
## first a drawing in light where they will go, then they come in and lock on. It has a world
## of its own, so nothing here lights, hides or moves anything in the game.
const Look := preload("res://earned_eye/interface_theme.gd")
const Subject := preload("res://earned_eye/upgrade_subject.gd")
const GOLD := Color("ffd98a")
const FOV := 30.0
const STANDOFF := 0.10         # of the thing's size: where a piece waits before it snaps in
const COOL_S := 2.4            # how long a weld glows

## The place of a part not built yet: edges in cold light, with lines that climb.
const GHOST := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;
uniform vec4 tint : source_color = vec4(0.56, 0.78, 0.84, 1.0);
uniform float strength = 1.0;
uniform float pitch = 40.0;
varying vec3 at;
void vertex() { at = (MODEL_MATRIX*vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float edge = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 1.6);
	float line = smoothstep(0.35, 0.5, abs(fract(at.y*pitch - TIME*0.8) - 0.5));
	ALBEDO = tint.rgb*(0.05 + 0.75*edge + 0.16*line)*strength;
}
"""
## Laid over a new piece: hot from the weld, then a thin gold edge that says "this one".
const HEAT := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;
uniform float heat = 0.0;
uniform float mark = 0.0;
void fragment() {
	float edge = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 4.0);
	vec3 hot = mix(vec3(1.0, 0.16, 0.02), vec3(1.0, 0.72, 0.34), heat);
	ALBEDO = hot*heat*heat*(0.06 + 1.25*edge) + vec3(1.0, 0.72, 0.32)*edge*mark;
}
"""
## Soft boxes round the hall: only metal sees them, as streaks of light.
const HALL := """
shader_type sky;
float panel(vec3 d, vec3 at, vec2 size) {
	vec3 n = normalize(at);
	vec3 u = normalize(cross(vec3(0.0, 1.0, 0.001), n));
	vec3 v = cross(n, u);
	float f = dot(d, n);
	if (f <= 0.0) return 0.0;
	vec2 q = abs(vec2(dot(d, u), dot(d, v))/f) - size;
	return smoothstep(0.10, -0.06, max(q.x, q.y));
}
void sky() {
	vec3 d = EYEDIR;
	vec3 c = mix(vec3(0.010, 0.012, 0.016), vec3(0.045, 0.056, 0.070), smoothstep(-0.3, 0.9, d.y));
	c += vec3(1.0, 0.90, 0.76)*2.6*panel(d, vec3(-0.7, 0.75, 0.6), vec2(0.62, 0.22));
	c += vec3(0.62, 0.80, 1.0)*1.7*panel(d, vec3(0.95, 0.35, -0.35), vec2(0.16, 0.75));
	c += vec3(1.0, 0.72, 0.42)*0.8*panel(d, vec3(0.1, 0.18, 1.0), vec2(0.9, 0.05));
	c += vec3(0.75, 0.88, 1.0)*0.9*panel(d, vec3(-0.4, 0.5, -1.0), vec2(0.8, 0.12));
	COLOR = c;
}
"""
const FLOOR := """
shader_type spatial;
render_mode cull_back, shadows_disabled;
uniform float size = 1.0;
uniform float pulse = -1.0;
varying vec2 at;
float ring(float r, float to, float w) { return smoothstep(w, 0.0, abs(r - to)); }
void vertex() { at = VERTEX.xz; }
void fragment() {
	float r = length(at)/size;
	float a = atan(at.y, at.x);
	float w = max(fwidth(r)*1.4, 0.0025);
	float lines = 0.55*ring(r, 1.0, w) + 0.22*ring(r, 0.5, w) + 0.16*ring(r, 1.5, w) + 0.10*ring(r, 2.0, w);
	float tick = smoothstep(0.46, 0.5, abs(fract(a/6.28318*72.0) - 0.5))*step(1.0, r)*step(r, 1.035);
	float long_tick = smoothstep(0.485, 0.5, abs(fract(a/6.28318*12.0) - 0.5))*step(1.0, r)*step(r, 1.09);
	float wave = pulse >= 0.0 ? exp(-pow((r - pulse*2.6)/0.05, 2.0))*exp(-pulse*1.6) : 0.0;
	float fade = smoothstep(2.7, 0.7, r);
	ALBEDO = vec3(0.010, 0.012, 0.015);
	ROUGHNESS = 0.42; METALLIC = 0.0; SPECULAR = 0.07;
	EMISSION = (vec3(0.56, 0.78, 0.84)*0.30*lines + vec3(0.91, 0.66, 0.37)*0.55*max(tick, long_tick) + vec3(1.0, 0.72, 0.36)*1.3*wave)*fade;
	ALPHA = fade;
}
"""

var view: SubViewport
var camera: Camera3D
var rig: Node3D                # lights that keep their side of the picture
var key: DirectionalLight3D
var floor_disc: MeshInstance3D
var flash: OmniLight3D
var sparks: CPUParticles3D
var old_parts: Node3D
var asked := {}                # a view the subject wants: yaw, pitch
var pieces: Array[Dictionary] = []     # {node, ghost, home, from, at_s, heat, size}
var ghost_look: ShaderMaterial
var whole := AABB()            # all of it, in the hall
var spot := AABB()             # the new pieces
var named := Vector3.ZERO      # where a line from the part's name ends
var filled := false
var yaw := 0.0
var pitch := 0.2
var near := 0.0                # 0 the whole thing, 1 the new part
var turned := Vector2.ZERO     # by the player's hand
var aside := Vector2.ZERO      # how far right and up of the middle the free room is, -1..1
var room := Vector2.ONE        # the share of the picture that is free for it
var pull := 1.0                # the player's own zoom
var all_new := false           # nothing in the hall stood there before

## What lights metal in a hall like this. The drawing board uses it as well.
static func hall_light() -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0a0e13")
	env.sky = Sky.new()
	var sky := ShaderMaterial.new()
	sky.shader = _shader(HALL)
	env.sky.sky_material = sky
	env.sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.10
	env.ssao_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.05
	return env

func _init() -> void:
	name = "UpgradeStudio"

func _ready() -> void:
	view = SubViewport.new()
	view.own_world_3d = true
	view.size = Vector2i(1280, 720)
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.msaa_3d = Viewport.MSAA_4X
	view.use_debanding = true
	add_child(view)
	camera = Camera3D.new()
	camera.fov = FOV
	camera.environment = hall_light()
	view.add_child(camera)
	camera.current = true
	rig = Node3D.new()
	view.add_child(rig)
	key = _lamp(Vector3(-38, -42, 0), Color(1.0, 0.92, 0.80), 2.6)
	key.shadow_enabled = true
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_lamp(Vector3(-16, 148, 0), Color(0.62, 0.80, 1.0), 2.2)
	_lamp(Vector3(-8, 62, 0), Color(0.80, 0.86, 1.0), 0.55)
	floor_disc = MeshInstance3D.new()
	floor_disc.mesh = PlaneMesh.new()
	var ground := ShaderMaterial.new()
	ground.shader = _shader(FLOOR)
	floor_disc.material_override = ground
	view.add_child(floor_disc)
	flash = OmniLight3D.new()
	flash.light_color = Color(1.0, 0.74, 0.42)
	flash.light_energy = 0.0
	view.add_child(flash)
	sparks = _sparks()
	view.add_child(sparks)
	ghost_look = ShaderMaterial.new()
	ghost_look.shader = _shader(GHOST)
	old_parts = Node3D.new()
	view.add_child(old_parts)

## For a slow computer: the same hall with fewer costly touches.
func modest(on: bool) -> void:
	view.msaa_3d = Viewport.MSAA_DISABLED if on else Viewport.MSAA_4X
	camera.environment.ssao_enabled = not on
	camera.environment.glow_enabled = not on
	view.scaling_3d_scale = 0.75 if on else 1.0

## The code goes in before the material is used: a node keeps drawing white otherwise.
static func painted(code: String) -> ShaderMaterial:
	var out := ShaderMaterial.new()
	out.shader = _shader(code)
	return out

static func _shader(code: String) -> Shader:
	var out := Shader.new()
	out.code = code
	return out

func _lamp(turn: Vector3, color: Color, energy: float) -> DirectionalLight3D:
	var out := DirectionalLight3D.new()
	out.rotation_degrees = turn
	out.light_color = color
	out.light_energy = energy
	rig.add_child(out)
	return out

func _sparks() -> CPUParticles3D:
	var out := CPUParticles3D.new()
	out.emitting = false
	out.one_shot = true
	out.explosiveness = 0.96
	out.amount = 90
	out.lifetime = 0.9
	out.direction = Vector3.UP
	out.spread = 88.0
	out.local_coords = false
	var bit := BoxMesh.new()
	bit.size = Vector3(0.05, 1.0, 0.05)
	out.mesh = bit
	out.particle_flag_align_y = true
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	hot.vertex_color_use_as_albedo = true
	out.material_override = hot
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(3.0, 2.2, 1.2), Color(2.0, 0.8, 0.2), Color(0.3, 0.03, 0.0)])
	ramp.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	out.color_ramp = ramp
	var thin := Curve.new()
	thin.add_point(Vector2(0, 1))
	thin.add_point(Vector2(1, 0.15))
	out.scale_amount_curve = thin
	return out

func clear() -> void:
	for piece in pieces:
		piece["node"].queue_free()
		piece["ghost"].queue_free()
	pieces.clear()
	old_parts.show()
	floor_disc.show()
	for child in old_parts.get_children():
		child.queue_free()
	filled = false

## Puts a subject in the hall. with_new: its new pieces are kept apart, to be flown in.
func put(subject: Dictionary, with_new := true) -> bool:
	clear()
	if subject.is_empty():
		return false
	asked = subject
	var items := Subject.pieces(subject)
	if items.is_empty():
		return false
	var first := true
	var first_new := true
	all_new = with_new and items.all(func(item): return item["fresh"])
	for item in items:
		var box := Subject.bounds(item)
		if not box.is_finite() or box.size.length() < 0.0001:
			continue
		whole = box if first else whole.merge(box)
		first = false
		var node := Subject.copy(item)
		node.layers = 1
		if not (with_new and item["fresh"]):
			old_parts.add_child(node)
			continue
		spot = box if first_new else spot.merge(box)
		first_new = false
		view.add_child(node)
		var ghost := Subject.copy(item)
		ghost.layers = 1
		ghost.material_overlay = null
		ghost.material_override = ghost_look
		ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		view.add_child(ghost)
		var hot := ShaderMaterial.new()
		hot.shader = _shader(HEAT) if pieces.is_empty() else (pieces[0]["hot"] as ShaderMaterial).shader
		node.material_overlay = hot
		pieces.append({"node":node, "ghost":ghost, "home":node.transform, "middle":box.get_center(), "box":box, "size":box.size.length(), "hot":hot, "locked":false})
	if first:
		return false
	if first_new or subject.has("spot"):
		spot = subject.get("spot", whole)
	var r := size()
	(floor_disc.mesh as PlaneMesh).size = Vector2.ONE*r*6.0
	floor_disc.position = Vector3(whole.get_center().x, whole.position.y - r*0.002, whole.get_center().z)
	floor_disc.material_override.set_shader_parameter("size", r*0.95)
	key.directional_shadow_max_distance = r*14.0
	key.shadow_normal_bias = clampf(r, 0.2, 2.0)
	camera.environment.ssao_radius = r*0.18
	camera.near = r*0.02
	camera.far = r*40.0
	ghost_look.set_shader_parameter("pitch", 26.0/maxf(spot.size.length()*0.5, 0.01)*0.5)
	_order()
	filled = true
	named = subject.get("tag", top_of(pieces[0]) if not pieces.is_empty() else spot.get_center())
	yaw = facing()
	turned = Vector2.ZERO
	return true

## The top of the largest new piece; the middle of all of them can be empty air.
func top_of(piece: Dictionary) -> Vector3:
	var box: AABB = piece["box"]
	return box.get_center() + Vector3(0, box.size.y*0.42, 0)

## Half across the whole thing.
func size() -> float:
	return maxf(whole.size.length()*0.5, 0.01)

## Which piece comes when, and from where: outward from the middle, larger ones first.
func _order() -> void:
	pieces.sort_custom(func(a, b): return a["size"] > b["size"])
	var middle := whole.get_center()
	var alone := spot.size.length() > whole.size.length()*0.8    # the whole thing is new
	for i in pieces.size():
		var piece := pieces[i]
		var out: Vector3 = piece["middle"] - (spot.get_center() if alone else middle)
		out = (out + Vector3.UP*size()*0.25).normalized() if out.length() > size()*0.05 else Vector3.UP
		if alone:
			out = (out*0.5 + Vector3.UP).normalized()
		piece["out"] = out
		piece["turn"] = Basis(out.cross(Vector3.UP).normalized() if absf(out.y) < 0.9 else Vector3.RIGHT, 0.7*(1.0 if i % 2 == 0 else -1.0))
		piece["share"] = 1.0 if pieces.size() < 2 else float(i)/(pieces.size() - 1)

## The side from which the new part is seen best.
func facing() -> float:
	if asked.has("yaw"):
		return asked["yaw"]
	var way := spot.get_center() - whole.get_center()
	way.y = 0.0
	if way.length() < size()*0.10:
		return -2.45
	return atan2(way.x, way.z) + 0.42

## From above for what lies on top, from low down for what hangs beneath.
func lean() -> float:
	if asked.has("pitch"):
		return asked["pitch"]
	var up := (spot.get_center().y - whole.get_center().y)/size()
	var flat := spot.size.y < maxf(spot.size.x, spot.size.z)*0.6
	return clampf(0.20 + up*0.9 + (0.16 if flat and up > -0.35 else 0.0), 0.03, 0.52)

## seconds: the picture's own time. lock_s: when the last piece is home.
func pose(seconds: float, lock_s: float) -> void:
	var began := lock_s*0.30
	# When all of it is new there is nothing to tell apart, and gold on everything hides the thing.
	var alone := all_new
	var fade := (1.0 - smoothstep(lock_s + 0.6, lock_s + 2.0, seconds))*0.35 if alone else 1.0 - 0.65*smoothstep(lock_s + 3.0, lock_s + 6.0, seconds)
	for piece in pieces:
		var home_s: float = lerpf(lerpf(began, lock_s, 0.55), lock_s, piece["share"])
		var start_s := home_s - lock_s*0.42
		var t := clampf((seconds - start_s)/maxf(home_s - start_s, 0.001), 0.0, 1.0)
		var node: Node3D = piece["node"]
		var r := size()
		# In fast, a short wait just off its place, then home.
		var off := r*STANDOFF + r*1.5*pow(1.0 - minf(t/0.72, 1.0), 3.0)
		if t > 0.88:
			off = r*STANDOFF*(1.0 - pow((t - 0.88)/0.12, 2.0))
		var turn := Basis.IDENTITY.slerp(piece["turn"], 1.0 - smoothstep(0.0, 0.8, t))
		var at: Vector3 = piece["middle"]
		node.transform = piece["home"] if t >= 1.0 else Transform3D(Basis.IDENTITY, at + piece["out"]*off)*Transform3D(turn, Vector3.ZERO)*Transform3D(Basis.IDENTITY, -at)*(piece["home"] as Transform3D)
		node.visible = seconds > start_s
		var after := seconds - home_s
		piece["hot"].set_shader_parameter("heat", clampf(1.0 - after/(COOL_S*(0.5 if alone else 1.0)), 0.0, 1.0)*(0.6 if alone else 1.0) if after >= 0.0 else 0.0)
		piece["hot"].set_shader_parameter("mark", (0.50 + 0.22*sin(seconds*2.6))*fade if after >= 0.0 else 0.0)
		piece["ghost"].visible = t < 1.0
		if t >= 1.0 and not piece["locked"]:
			piece["locked"] = true
			_strike(piece)
		elif t < 1.0:
			piece["locked"] = false
	ghost_look.set_shader_parameter("strength", smoothstep(0.0, lock_s*0.3, seconds)*(0.75 + 0.25*sin(seconds*9.0)))
	var since := seconds - lock_s
	flash.light_energy = 0.0 if since < 0.0 else 9.0*exp(-since*6.0)*flash.omni_range*flash.omni_range*0.06
	floor_disc.material_override.set_shader_parameter("pulse", since)

func _strike(piece: Dictionary) -> void:
	var r := size()
	var small: float = clampf(piece["size"]*0.5, r*0.08, r*0.7)
	sparks.position = piece["middle"]
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = small*0.55
	sparks.initial_velocity_min = r*0.5
	sparks.initial_velocity_max = r*2.2
	sparks.gravity = Vector3.DOWN*r*2.6
	sparks.scale_amount_min = r*0.010
	sparks.scale_amount_max = r*0.034
	sparks.restart()
	sparks.emitting = true
	flash.position = piece["middle"] + (piece["out"] as Vector3)*small
	flash.omni_range = maxf(small*5.0, r*0.8)

## The new part is home and cool: the way it stands from now on.
func settle() -> void:
	for piece in pieces:
		piece["node"].transform = piece["home"]
		piece["node"].show()
		piece["ghost"].hide()
		piece["locked"] = true
		piece["hot"].set_shader_parameter("heat", 0.0)
		piece["hot"].set_shader_parameter("mark", 0.0)
	flash.light_energy = 0.0
	floor_disc.material_override.set_shader_parameter("pulse", -1.0)

## Before: the thing without what is new, which is left as a drawing in light.
func show_before(before: bool) -> void:
	for piece in pieces:
		piece["node"].visible = not before
		piece["ghost"].visible = before
	ghost_look.set_shader_parameter("strength", 0.8)

## Only the new part, large, for its small picture in a list.
func portrait() -> void:
	settle()
	if pieces.is_empty() or all_new:
		return
	# The largest piece and what belongs to it. A second mirror ten metres on would only make both small.
	whole = pieces[0]["box"]
	var reach: float = pieces[0]["size"]*1.1
	for piece in pieces:
		var near_it: bool = (piece["middle"] as Vector3).distance_to(pieces[0]["middle"]) < reach
		piece["node"].visible = near_it
		if near_it:
			whole = whole.merge(piece["box"])
	spot = whole
	old_parts.hide()
	floor_disc.hide()
	near = 0.0
	pitch = 0.32

func aim(shake := 0.0) -> void:
	if not filled:
		return
	var around := yaw + turned.x
	var up := clampf(pitch + turned.y, -0.05, 1.3)
	var across := Vector2(view.size)
	var tall := tan(deg_to_rad(FOV)*0.5)
	var wide := tall*across.x/maxf(across.y, 1.0)
	# What has to fit: a ball round the whole thing, or round the new part with some of its surroundings.
	var far_r := size()*0.80
	var near_r := clampf(spot.size.length()*0.5*1.45, size()*0.20, size()*0.98)
	var r := far_r*pow(near_r/far_r, near)
	var away := r/minf(tall*room.y, wide*room.x)/pull
	var middle := whole.get_center().lerp(spot.get_center(), smoothstep(0.0, 1.0, near))
	var way := Vector3(sin(around)*cos(up), sin(up), cos(around)*cos(up))
	var at := middle + way*away
	at.y = maxf(at.y, whole.position.y + size()*0.05)
	camera.look_at_from_position(at, middle)
	camera.h_offset = -aside.x*away*wide + shake*r*0.02
	camera.v_offset = -aside.y*away*tall + shake*r*0.015
	rig.rotation.y = around + 0.25

## Where a point in the hall is in the picture, 0..1.
func on_picture(at: Vector3) -> Vector2:
	return camera.unproject_position(at)/Vector2(view.size)

func run(on: bool) -> void:
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
