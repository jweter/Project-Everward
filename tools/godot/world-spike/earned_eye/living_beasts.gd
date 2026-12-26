extends Node3D
## The bodies of the seven kinds of animals on the living world (docs/LIVING_WORLD_MK1.md). Where each
## one is, how fast it goes, how wide it is open and how brightly it glows is native
## (living_beasts.hpp); the shapes and their movement are made here.
const Shaders := preload("res://earned_eye/living_shaders.gd")
const Shapes := preload("res://earned_eye/living_shapes.gd")
const KINDS := ["drifter", "table", "ribbon", "plume", "crab", "kite", "longback"]
const EACH := 12       # numbers for each in get_world_beasts()
## Metres one round of its gait takes it.
const STRIDE := [3.0, 2.6, 1.3, 1.0, 0.34, 9.0, 11.0]

var swarms: Array[MultiMeshInstance3D] = []
var paints: Array[ShaderMaterial] = []
var gait := PackedFloat32Array()
var now := PackedFloat32Array()

## COLOR.a is which part it is, in sixteenths. UV2 is where that part hangs on.
const CODE := """
uniform int kind = 0;
uniform vec3 sun = vec3(0.0, 1.0, 0.0);
varying float part;
varying vec4 state;       // open, glow, gait, own
varying float mine;       // the one the player is in
varying vec3 skin;
varying vec3 rest;
varying vec3 at;
vec3 turn_out(vec3 p, vec3 hub, vec3 axis, float a) { vec3 v = p - hub; return hub + v*cos(a) + cross(axis, v)*sin(a) + axis*dot(axis, v)*(1.0 - cos(a)); }
void vertex() {
	state = INSTANCE_CUSTOM; mine = step(1.5, state.w); state.w -= 2.0*mine; part = floor(COLOR.a*16.0 + 0.5); skin = COLOR.rgb; rest = VERTEX;
	vec3 v = VERTEX; float open = state.x, own = state.w, g = state.z*6.2832;
	if (kind == 0) {
		float beat = 0.5 + 0.5*sin(clock*1.15 + own*30.0);
		if (part < 2.5) { float low = smoothstep(1.2, -0.7, v.y); v.xz *= 1.0 + (0.16*beat - 0.10)*low; v.y += 0.12*beat*low; }
		if (part > 2.5) {
			float d = max(0.0, 0.3 - v.y);
			v.x += 0.09*d*sin(clock*0.8 + d*0.9 + UV2.x*6.0 + own*20.0); v.z += 0.09*d*cos(clock*0.67 + d*1.1 + UV2.x*9.0 + own*20.0);
			v.xz += v.xz*0.10*beat*exp(-d);
		}
	} else if (kind == 1) {
		float bob = 0.05*sin(g*3.0);
		if (part > 0.5 && part < 1.5) {
			float t = UV2.x, p = g + UV2.y*6.2832, reach = clamp(state.y, 0.0, 1.0);   // state.y: how fast it walks
			float swing = sin(p), lift = max(0.0, cos(p));
			v.x += t*t*0.62*swing*reach; v.y += t*0.42*lift*reach + (1.0 - t)*bob;
			v.x += 0.10*sin(t*3.14159)*cos(p)*reach;
		} else v.y += bob;
		if (part > 1.5 && part < 2.5) {
			// Petals of the back: laid out to the light, or shut into a bud.
			float a = UV2.x; vec3 out_ = vec3(cos(a), 0.0, sin(a)), axis = vec3(-sin(a), 0.0, cos(a));
			float shut = mix(1.18, -0.06, open) + 0.03*sin(clock*0.7 + own*20.0 + a);
			vec3 hub = out_*0.42 + vec3(0.0, 2.72 + bob, 0.0);
			v = turn_out(v, hub, axis, -shut); NORMAL = turn_out(NORMAL, vec3(0.0), axis, -shut);
			vec3 to = transpose(mat3(MODEL_MATRIX))*sun; vec2 lean = to.xz/max(0.35, to.y);
			v.y -= dot(v.xz, clamp(lean, vec2(-1.0), vec2(1.0)))*0.26*open;
			v.y = max(v.y, 1.2);
		}
		if (part > 2.5) { float d = max(0.0, 2.3 - v.y)*step(0.5, v.x); v.z += 0.16*d*sin(clock*0.55 + own*9.0); v.x += 0.10*d*sin(clock*0.8 + own*5.0); }
		if (open < 0.25 && part < 0.5) v.y -= 0.0;
	} else if (kind == 2) {
		float s = (1.2 - v.x)/2.4;
		v.z += 0.20*s*sin(v.x*3.6 + clock*4.2 + own*20.0) + 0.03*sin(clock*2.0 + own*9.0);
		if (part > 0.5) v.y += 0.06*sin(v.x*9.0 + clock*9.0 + own*7.0)*abs(rest.z)*6.0;
	} else if (kind == 3) {
		if (part > 0.5) {
			// Drawn down into its tube, or fanned out over it.
			float t = UV2.x, a = UV2.y, out_ = open*open;
			vec3 dir = vec3(cos(a), 0.0, sin(a));
			v = vec3(0.0, 0.24, 0.0) + dir*(0.03 + t*t*0.44*out_) + vec3(0.0, t*0.56*open*(1.0 - 0.30*t*out_) - 0.16*(1.0 - open), 0.0) + (VERTEX)*mix(0.15, 1.0, open);
			v.xz += t*t*0.05*vec2(sin(clock*1.3 + own*30.0 + a), cos(clock*1.1 + own*20.0 + a)) + wind*t*t*0.02;
		}
	} else if (kind == 4) {
		float low = 1.0 - open;
		if (part > 0.5 && part < 1.5) { float p = g + UV2.y*6.2832; v.y += UV2.x*0.07*max(0.0, sin(p)); v.x += UV2.x*0.07*cos(p); }
		else v.y += 0.012*sin(g*2.0);
		if (part > 1.5 && part < 2.5) v.y -= 0.16*low;
		v.y -= 0.07*low;
	} else if (kind == 5) {
		float s = abs(rest.z)/3.25, flap = sin(clock*1.7 + own*30.0)*smoothstep(0.55, 0.95, sin(clock*0.23 + own*11.0));
		v.y += s*s*(0.55 + 0.85*flap)*open + 0.05*sin(rest.x*3.0 + clock*2.0)*s;
		v.y += (1.0 - open)*s*2.1; v.z *= mix(0.24, 1.0, open); v.x -= (1.0 - open)*s*0.7;
		if (part > 0.5) { v.z += 0.10*max(0.0, -1.0 - rest.x)*sin(clock*1.6 + rest.x*1.4 + own*20.0); }
	} else {
		float s = (rest.x + 19.0)/38.0;
		v.y += 0.9*(1.0 - s)*(1.0 - s)*sin(clock*0.9 - s*2.0);
		v.z += 0.7*(1.0 - s)*sin(clock*0.55 + s*3.0);
		if (part > 1.5) { float puff = fract(clock/7.0); v.y = 2.0 + rest.y*(0.4 + 2.6*sqrt(puff))*open; v.xz = vec2(11.0, 0.0) + (rest.xz - vec2(11.0, 0.0))*(0.5 + 1.9*puff) + wind*puff*3.0; }
	}
	VERTEX = v;
	at = (MODEL_MATRIX*vec4(v, 1.0)).xyz;
}
void fragment() {
	// Whichever way round a face was built, the side that is seen is the one the light falls on.
	if (dot(NORMAL, VIEW) < 0.0) NORMAL = -NORMAL;
	float open = state.x, glow_ = state.y, own = state.w;
	vec3 c = skin, light = vec3(0.0); float rough = 0.6, shine = 0.0, thin = 0.0;
	float edge = 1.0 - clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0);
	vec4 n = texture(noise, rest.xz*0.37 + rest.y*0.21 + own), f = texture(noise, rest.xy*1.9 + own);
	vec3 up = (INV_VIEW_MATRIX*vec4(NORMAL, 0.0)).xyz;
	float lies = 0.0;
	BLEND_MODE_ALPHA
}
"""
const SKINS := [
	# drifters: a bell of clear skin with a lamp of living light in it
	"""
	vec3 warm = mix(vec3(1.0, 0.50, 0.20), vec3(1.0, 0.36, 0.42), own);
	float ribs = smoothstep(0.80, 1.0, abs(sin(atan(rest.z, rest.x)*8.0)));
	if (part < 1.5) {
		c = mix(vec3(0.86, 0.62, 0.52), vec3(0.70, 0.52, 0.74), own)*mix(0.8, 1.1, n.r);
		ALPHA = clamp(0.20 + 0.62*pow(edge, 1.6) + 0.30*ribs + 0.35*smoothstep(-0.35, -0.75, rest.y), 0.0, 0.94);
		light = warm*glow_*(0.42*exp(-max(0.0, rest.y + 0.2)*1.1) + 0.55*ribs*(0.5 + 0.5*sin(clock*1.4 - rest.y*4.0)))*(0.10 + night);
		light += c*0.10*(1.0 - night);
	} else if (part < 2.5) { c = warm; light = warm*(0.35 + 5.0*glow_*(0.8 + 0.2*sin(clock*2.0 + own*9.0))*(0.08 + night)); ALPHA = 0.95; }
	else { c = mix(vec3(0.90, 0.68, 0.58), vec3(0.72, 0.56, 0.78), own); ALPHA = 0.70*smoothstep(-5.2, -2.6, rest.y); light = warm*glow_*night*0.55*pow(0.5 + 0.5*sin(rest.y*3.2 + clock*2.4), 4.0) + c*0.06; }
	rough = 0.22; thin = 0.9;
	""",
	# tables: hide like slate, and a back the colour of the leaves it competes with
	"""
	if (part > 1.5 && part < 2.5) {
		float vein = smoothstep(0.12, 0.0, abs(fract(UV.x*5.0) - 0.5)) + smoothstep(0.10, 0.0, abs(UV.x - 0.5))*1.4;
		vec3 face = mix(vec3(0.030, 0.105, 0.095), vec3(0.055, 0.165, 0.105), n.r);
		c = FRONT_FACING ? mix(face, vec3(0.30, 0.42, 0.20), clamp(vein, 0.0, 1.0)*0.45*(1.0 - 0.6*UV.y)) : vec3(0.36, 0.25, 0.22)*mix(0.8, 1.15, n.g);
		c = mix(c, vec3(0.80, 0.50, 0.16), smoothstep(0.86, 0.97, UV.y));
		rough = 0.34; thin = 0.65;
	} else {
		c = mix(vec3(0.115, 0.115, 0.135), vec3(0.260, 0.215, 0.205), smoothstep(0.35, 0.65, n.r))*mix(0.65, 1.2, f.g);
		c = mix(c, vec3(0.55, 0.42, 0.33), smoothstep(0.62, 0.72, n.b)*0.6);
		if (part > 2.5 && part < 3.5) c = mix(c, vec3(0.42, 0.20, 0.20), 0.5);
		if (part > 3.5) { c = vec3(0.012, 0.014, 0.018); rough = 0.04; }
		else rough = 0.72;
	}
	lies = smoothstep(0.03, 0.14, snow)*smoothstep(0.15, 0.75, up.y + 0.3*(n.b - 0.5))*(1.0 - open);
	""",
	# ribbons
	"""
	float band = 0.5 + 0.5*sin(rest.x*7.0 + clock*3.4);
	c = mix(vec3(0.72, 0.80, 0.80), vec3(0.20, 0.46, 0.58), smoothstep(0.3, 0.7, n.r))*0.7;
	if (part > 0.5) { c = 0.55 + 0.45*cos(6.2832*(vec3(0.0, 0.33, 0.67) + rest.x*0.8 + clock*0.25 + edge)); c *= 0.6; }
	light = mix(vec3(0.05, 0.85, 0.95), vec3(0.35, 0.50, 1.0), own)*glow_*(0.6 + 2.4*pow(band, 3.0))*(part > 0.5 ? 1.8 : 0.8);
	rough = 0.12; thin = 0.6;
	""",
	# plumes
	"""
	if (part > 0.5) {
		float barb = 0.5 + 0.5*sin(UV.y*70.0);
		vec3 tip = mix(vec3(0.16, 0.56, 0.72), vec3(0.95, 0.66, 0.20), step(0.5, fract(own*5.0)));
		c = mix(vec3(0.92, 0.84, 0.66), tip, smoothstep(0.25, 0.85, UV2.x + 0.12*sin(UV2.x*30.0)))*mix(0.75, 1.1, barb);
		light = tip*0.05; thin = 0.9; rough = 0.55;
		if (abs(UV.x - 0.5) > 0.10 && barb < 0.25) discard;
	} else { c = mix(vec3(0.24, 0.17, 0.13), vec3(0.52, 0.42, 0.32), f.r); rough = 0.9; lies = smoothstep(0.03, 0.10, snow)*smoothstep(0.2, 0.7, up.y); }
	""",
	# mirror crabs: plates polished so well that the meadow hides them
	"""
	if (part < 0.5 || (part > 1.5 && part < 2.5 && rest.y > 9.0)) {
		vec2 h = rest.xz*7.0; vec2 q = vec2(h.x + h.y*0.577, h.y*1.155); vec2 cell = fract(q) - 0.5;
		float seam = smoothstep(0.42, 0.49, max(abs(cell.x), abs(cell.y)));
		c = mix(vec3(0.86, 0.88, 0.90), vec3(0.10, 0.08, 0.08), seam);
		shine = 1.0 - seam; rough = mix(0.04, 0.6, seam) + 0.05*f.r;
		NORMAL = normalize(NORMAL + 0.10*vec3(floor(q.x)*0.37 - floor(floor(q.x)*0.37) - 0.5, floor(q.y)*0.53 - floor(floor(q.y)*0.53) - 0.5, 0.0));
		// The lower half of what it mirrors is the meadow, which the sky's own light does not hold.
		vec3 back = (INV_VIEW_MATRIX*vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
		float below = smoothstep(0.06, -0.04, back.y)*(1.0 - seam);
		vec3 meadow = mix(vec3(0.36, 0.12, 0.17), vec3(0.72, 0.76, 0.82), smoothstep(0.02, 0.10, snow))*mix(0.55, 1.15, texture(noise, back.xz*0.9 + own).r)*mix(1.0, 0.45, smoothstep(-0.2, -0.9, back.y));
		light = meadow*below*(0.02 + 0.85*smoothstep(-0.08, 0.5, sun.y));
		shine *= 1.0 - below; c = mix(c, vec3(0.03), below);
	} else if (part < 1.5) { c = mix(vec3(0.30, 0.11, 0.06), vec3(0.62, 0.30, 0.13), f.r); rough = 0.45; }
	else { c = vec3(0.01); rough = 0.03; light = vec3(0.10, 0.35, 0.40)*night; }
	lies = smoothstep(0.05, 0.16, snow)*smoothstep(0.75, 0.95, up.y)*(1.0 - open)*0.8;
	""",
	# knife kites
	"""
	float white = smoothstep(0.03, 0.10, snow);
	vec3 top = mix(mix(vec3(0.060, 0.050, 0.070), vec3(0.40, 0.17, 0.07), smoothstep(0.45, 0.62, n.r + 0.25*abs(rest.z)/3.2 - 0.15)), vec3(0.78, 0.82, 0.86)*mix(0.85, 1.0, n.g), white);
	vec3 under = mix(vec3(0.62, 0.50, 0.38), vec3(0.84, 0.87, 0.90), white)*mix(0.8, 1.05, n.b);
	c = up.y > 0.0 ? top : under;
	c = mix(c, vec3(0.05, 0.04, 0.05), smoothstep(0.90, 0.98, abs(rest.z)/3.25)*(1.0 - white));
	if (part > 1.5) { c = vec3(0.01); rough = 0.05; } else rough = 0.55;
	thin = 0.45;
	""",
	# the long one
	"""
	if (part > 1.5) {
		float puff = fract(clock/7.0);
		c = vec3(0.90, 0.94, 0.96); ALPHA = open*(1.0 - puff)*smoothstep(0.38, 0.62, texture(noise, UV*vec2(1.0, 1.4) + vec2(own, -clock*0.10)).r)*smoothstep(0.0, 0.3, UV.x)*smoothstep(1.0, 0.7, UV.x)*0.7; rough = 1.0;
	} else {
		c = mix(vec3(0.030, 0.055, 0.075), vec3(0.115, 0.165, 0.185), smoothstep(0.35, 0.7, n.r + 0.2*f.g));
		c = mix(c, vec3(0.46, 0.42, 0.34), smoothstep(0.63, 0.72, texture(noise, rest.xz*0.11 + 0.4).g)*0.8*step(part, 0.5));
		if (part > 0.5) { c = mix(vec3(0.42, 0.14, 0.12), vec3(0.75, 0.38, 0.20), UV.y)*mix(0.8, 1.1, abs(sin(UV.x*22.0))); thin = 0.9; }
		float lamps = smoothstep(0.86, 0.97, sin(rest.x*2.2))*smoothstep(0.20, 0.0, abs(rest.y - 0.35))*step(part, 0.5);
		light = vec3(0.2, 0.8, 1.0)*lamps*(0.15 + night)*1.6; rough = 0.22; ALPHA = 1.0;
	}
	"""]
const LAST := """
	// A call shows on those who have no lamp of their own, and what was built and not born has a warm edge.
	if (kind == 4 || kind == 5) light += vec3(0.45, 0.80, 1.0)*glow_*glow_*0.55;
	if (kind == 6) light += vec3(0.2, 0.8, 1.0)*glow_*smoothstep(0.80, 0.97, sin(rest.x*2.2))*smoothstep(0.6, 0.0, abs(rest.y - 0.35))*2.5;
	light += vec3(1.0, 0.56, 0.20)*mine*(0.03 + 0.55*edge*edge*edge)*(0.35 + 0.65*(1.0 - night));
	ALBEDO = mix(c*mix(1.0, 0.75, wet*(1.0 - shine)), vec3(0.80, 0.85, 0.92), clamp(lies, 0.0, 1.0));
	EMISSION = light; ROUGHNESS = mix(rough, 0.7, lies); METALLIC = shine*(1.0 - lies); SPECULAR = 0.45;
	BACKLIGHT = c*thin;
"""

static func code(kind: int) -> String:
	var clear := kind in [0, 6]
	return "shader_type spatial;\nrender_mode cull_disabled, diffuse_burley%s;\n" % (", depth_draw_always" if clear else "") + Shaders.SEASON + CODE.replace("BLEND_MODE_ALPHA", SKINS[kind] + LAST)

func mount(land: Node3D) -> void:
	name = "LivingBeasts"
	for kind in range(KINDS.size()):
		var paint := Shaders.material(code(kind))
		land._tell(paint)
		paint.set_shader_parameter("kind", kind)
		paints.append(paint)
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.mesh = call("_" + KINDS[kind])
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.material_override = paint
		node.name = KINDS[kind].capitalize()
		many.custom_aabb = AABB(Vector3(-900, -60, -900), Vector3(1800, 400, 1800))
		if kind in [0, 2, 3]:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if kind == 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(node)
		swarms.append(node)

## all: get_world_beasts(). passed: seconds of the world's time since the last call.
func present(all: PackedFloat32Array, passed: float, sun: Vector3) -> void:
	now = all
	var count := all.size()/EACH
	if gait.size() != count:
		gait.resize(count)
	var at := PackedInt32Array()
	at.resize(KINDS.size())
	var many := PackedInt32Array()
	many.resize(KINDS.size())
	for i in range(count):
		many[int(all[i*EACH])] += 1
	for kind in range(KINDS.size()):
		if swarms[kind].multimesh.instance_count != many[kind]:
			swarms[kind].multimesh.instance_count = many[kind]
		paints[kind].set_shader_parameter("sun", sun)
	for i in range(count):
		var o := i*EACH
		var kind := int(all[o])
		var n := at[kind]
		at[kind] += 1
		var here := all[o + 1] > 0.5
		gait[i] = fposmod(gait[i] + all[o + 6]*minf(passed, 0.5)/STRIDE[kind], 1.0)
		var own := fposmod(n*0.618034 + 0.13, 1.0)
		var turn := Basis(Vector3.UP, all[o + 5])
		if kind == 5:
			turn = turn*Basis(Vector3.RIGHT, -0.30*all[o + 7])   # it leans into its circle
		var size := Vector3.ONE*lerpf(0.82, 1.18, own) if kind != 6 else Vector3.ONE
		swarms[kind].multimesh.set_instance_transform(n, Transform3D(turn.scaled_local(size), Vector3(all[o + 2], all[o + 3], all[o + 4])) if here else Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*0.001), Vector3(0, -500, 0)))
		var second := all[o + 8] if kind != 1 else clampf(all[o + 6]*2.2, 0.0, 1.0)
		swarms[kind].multimesh.set_instance_custom_data(n, Color(all[o + 7], second, gait[i], own))

## The last one is the player, who leans as they fly.
func lean(turn: Basis) -> void:
	var o := now.size() - EACH
	var kind := int(now[o])
	var n := swarms[kind].multimesh.instance_count - 1
	if now[o + 1] > 0.5:
		var paint := swarms[kind].multimesh.get_instance_custom_data(n)
		swarms[kind].multimesh.set_instance_custom_data(n, Color(paint.r, paint.g, paint.b, fposmod(paint.a, 1.0) + 2.0))
		swarms[kind].multimesh.set_instance_transform(n, Transform3D(turn, Vector3(now[o + 2], now[o + 3], now[o + 4])))

static func tint(c: Color, part: int) -> Color:
	return Color(c.r, c.g, c.b, part/16.0)

func _drifter() -> ArrayMesh:
	var b := Shapes.new()
	b.turned(14, 26, func(t): return Vector2(1.62*sin(minf(t*1.12, 1.0)*PI*0.56), 1.18 - 2.0*t*t + 0.12*t), tint(Color.WHITE, 1))
	b.turned(9, 14, func(t): return Shapes.round_(t, 0.42, 0.50), tint(Color.WHITE, 2), Vector2.ZERO, Vector3(0, 0.30, 0))
	for i in range(13):
		var a := TAU*i/13.0
		var r := 1.25 if i < 10 else 0.25
		var long := 3.0 + 1.7*fposmod(i*0.618, 1.0) if i < 10 else 4.6
		var side := Vector3(-sin(a), 0, cos(a))*(0.075 if i < 10 else 0.05)
		var first := b.at.size()
		for s in range(13):
			var t := s/12.0
			var p := Vector3(cos(a)*r, (-0.62 if i < 10 else -0.10) - t*long, sin(a)*r)
			for e in [-1.0, 1.0]:
				b.point(p + side*e*(1.0 - 0.75*t)*(1.0 + 0.5*sin(t*16.0)), Vector3(cos(a), 0, sin(a)), Vector2(e*0.5 + 0.5, t), Vector2(i/13.0, 0), tint(Color.WHITE, 3))
		for s in range(12):
			b.quad(first + s*2, first + s*2 + 1, first + s*2 + 2, first + s*2 + 3)
	return b.mesh()

func _table() -> ArrayMesh:
	var b := Shapes.new()
	var hide := tint(Color.WHITE, 0)
	b.turned(12, 16, func(t): return Vector2(sin(t*PI)*0.74*(1.0 + 0.12*sin(t*9.0)), -cos(t*PI)*0.46), hide, Vector2.ZERO, Vector3(0, 2.32, 0))
	# Three legs, each set down in its own third of the step.
	for i in range(3):
		var a := TAU*i/3.0
		var out := Vector3(cos(a), 0, sin(a))
		var first := b.at.size()
		var path := PackedVector3Array([out*0.40 + Vector3.UP*2.30, out*0.86 + Vector3.UP*2.42, out*1.20 + Vector3.UP*1.90, out*1.22 + Vector3.UP*1.30, out*1.16 + Vector3.UP*0.72, out*1.30 + Vector3.UP*0.22, out*1.36 + Vector3.UP*0.06, out*1.40 + Vector3.UP*0.0])
		b.tube(path, PackedFloat32Array([0.27, 0.29, 0.19, 0.13, 0.115, 0.13, 0.23, 0.25]), 10, tint(Color.WHITE, 1))
		for v in range(first, b.at.size()):
			b.uv2[v] = Vector2(clampf((2.35 - b.at[v].y)/2.35, 0.0, 1.0), i/3.0)
	# The back: nine petals round a crown.
	for i in range(9):
		var a := TAU*i/9.0
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-sin(a), 0, cos(a))
		var first := b.at.size()
		for s in range(8):
			var t := s/7.0
			var wide := 1.02*sin(PI*(0.13 + 0.80*pow(t, 0.8)))
			for e in range(7):
				var u := e/6.0
				var x := (u*2.0 - 1.0)*wide
				b.point(out*(0.40 + 2.30*t) + side*x + Vector3.UP*(2.74 + 0.16*sin(t*PI) - 0.20*t*t + 0.10*(x*x) + (0.02 if i % 2 == 0 else 0.0)), Vector3.UP + side*(-0.2*x) + out*0.2*t, Vector2(u, t), Vector2(a, 0), tint(Color.WHITE, 2))
		for s in range(7):
			for e in range(6):
				var p := first + s*7 + e
				b.quad(p, p + 7, p + 1, p + 8)
	# A soft trunk to feel and drink with, and eyes on short stalks round the front.
	b.tube(PackedVector3Array([Vector3(0.62, 2.24, 0), Vector3(0.98, 2.16, 0), Vector3(1.18, 1.72, 0), Vector3(1.20, 1.20, 0), Vector3(1.30, 0.80, 0), Vector3(1.46, 0.66, 0)]), PackedFloat32Array([0.23, 0.18, 0.12, 0.09, 0.075, 0.095]), 9, tint(Color.WHITE, 3))
	for i in range(5):
		var a := -0.9 + 0.45*i
		var out := Vector3(cos(a), 0.24, sin(a)).normalized()
		b.tube(PackedVector3Array([out*0.55 + Vector3.UP*2.34, out*0.86 + Vector3.UP*2.44]), PackedFloat32Array([0.055, 0.045]), 6, hide)
		b.turned(6, 9, func(t): return Shapes.round_(t, 0.075, 0.075), tint(Color.WHITE, 4), Vector2.ZERO, out*0.90 + Vector3.UP*2.46)
	return b.mesh()

func _ribbon() -> ArrayMesh:
	var b := Shapes.new()
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in range(19):
		var t := i/18.0
		path.append(Vector3(1.2 - 2.4*t, 0, 0))
		radii.append(0.125*pow(sin(PI*(0.10 + 0.88*pow(t, 0.62))), 0.8) + 0.004)
	b.tube(path, radii, 8, tint(Color.WHITE, 0))
	for side: float in [-1.0, 1.0]:
		var first := b.at.size()
		for i in range(19):
			var t := i/18.0
			b.point(Vector3(1.2 - 2.4*t, 0, side*radii[i]*0.8), Vector3.UP, Vector2(t, 0), Vector2.ZERO, tint(Color.WHITE, 1))
			b.point(Vector3(1.15 - 2.4*t, 0.02, side*(radii[i] + 0.20*sin(PI*t))), Vector3.UP, Vector2(t, 1), Vector2.ZERO, tint(Color.WHITE, 1))
		for i in range(18):
			b.quad(first + i*2, first + i*2 + 1, first + i*2 + 2, first + i*2 + 3)
	return b.mesh()

func _plume() -> ArrayMesh:
	var b := Shapes.new()
	b.turned(6, 10, func(t): return Vector2(0.085 + 0.075*exp(-t*5.0) + 0.03*t*t, 0.30*t - 0.04), tint(Color.WHITE, 0))
	for i in range(13):
		var a := TAU*i/13.0
		var side := Vector3(-sin(a), 0, cos(a))
		var first := b.at.size()
		for s in range(9):
			var t := s/8.0
			var wide := 0.115*sin(PI*(0.05 + 0.90*pow(t, 0.75)))
			for e in range(3):
				b.point(side*(e - 1.0)*wide + Vector3.UP*absf(e - 1.0)*0.03, Vector3(cos(a), 0.8, sin(a)), Vector2(e/2.0, t), Vector2(t, a), tint(Color.WHITE, 1))
		for s in range(8):
			for e in range(2):
				var p := first + s*3 + e
				b.quad(p, p + 1, p + 3, p + 4)
	return b.mesh()

func _crab() -> ArrayMesh:
	var b := Shapes.new()
	b.turned(8, 20, func(t): return Vector2(0.35*sin(PI*0.5*minf(1.0, t*1.06)), 0.34 - 0.20*t*t), tint(Color.WHITE, 0))
	b.turned(5, 14, func(t): return Vector2(0.29*(1.0 - t*0.6), 0.16 - 0.06*t), tint(Color.WHITE, 1))
	for i in range(8):
		var way := -1.0 if i < 4 else 1.0
		var a := way*(0.62 + 0.52*(i % 4))
		var out := Vector3(cos(a), 0, sin(a))
		var first := b.at.size()
		b.tube(PackedVector3Array([out*0.22 + Vector3.UP*0.13, out*0.42 + Vector3.UP*0.23, out*0.55 + Vector3.UP*0.12, out*0.60]), PackedFloat32Array([0.034, 0.030, 0.022, 0.008]), 6, tint(Color.WHITE, 1))
		for v in range(first, b.at.size()):
			b.uv2[v] = Vector2(clampf((Vector2(b.at[v].x, b.at[v].z).length() - 0.2)/0.4, 0.0, 1.0), fposmod(i*0.5 + (i/4)*0.25, 1.0))
	for side: float in [-1.0, 1.0]:
		b.tube(PackedVector3Array([Vector3(0.27, 0.20, side*0.09), Vector3(0.36, 0.38, side*0.11)]), PackedFloat32Array([0.018, 0.014]), 6, tint(Color.WHITE, 1))
		b.turned(6, 9, func(t): return Shapes.round_(t, 0.042, 0.050), tint(Color.WHITE, 2), Vector2.ZERO, Vector3(0.365, 0.41, side*0.112))
	return b.mesh()

func _kite() -> ArrayMesh:
	var b := Shapes.new()
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in range(13):
		var t := i/12.0
		path.append(Vector3(1.15 - 2.5*t, 0.02, 0))
		radii.append(0.24*pow(sin(PI*(0.06 + 0.86*pow(t, 0.7))), 1.1) + 0.012)
	b.tube(path, radii, 9, tint(Color.WHITE, 0))
	for side: float in [-1.0, 1.0]:
		var first := b.at.size()
		for s in range(15):
			var t := s/14.0
			var front := 0.72 - 0.35*t - 1.15*t*t
			var back := -0.98 + 0.62*sin(t*PI*0.5) - 1.05*t*t + 0.09*sin(t*22.0)*(1.0 - t)
			for e in range(4):
				b.point(Vector3(lerpf(front, minf(back, front - 0.02), e/3.0), 0.03*sin(PI*e/3.0)*(1.0 - t), side*3.25*t), Vector3.UP, Vector2(t, e/3.0), Vector2.ZERO, tint(Color.WHITE, 0))
		for s in range(14):
			for e in range(3):
				var p := first + s*4 + e
				if side > 0.0:
					b.quad(p, p + 1, p + 4, p + 5)
				else:
					b.quad(p, p + 4, p + 1, p + 5)
		b.turned(5, 8, func(t): return Shapes.round_(t, 0.045, 0.045), tint(Color.WHITE, 2), Vector2.ZERO, Vector3(0.86, 0.10, side*0.13))
	b.tube(PackedVector3Array([Vector3(-1.2, 0, 0), Vector3(-2.2, 0, 0), Vector3(-3.4, 0, 0), Vector3(-4.4, 0, 0)]), PackedFloat32Array([0.05, 0.03, 0.02, 0.05]), 5, tint(Color.WHITE, 1))
	return b.mesh()

func _longback() -> ArrayMesh:
	var b := Shapes.new()
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in range(41):
		var t := i/40.0
		path.append(Vector3(19.0 - 38.0*t, 0.4*sin(t*PI), 0))
		radii.append(2.9*pow(sin(PI*(0.05 + 0.92*pow(t, 0.72))), 0.9) + 0.05)
	b.tube(path, radii, 22, tint(Color.WHITE, 0))
	# Sails along its back, one behind the other.
	for i in range(9):
		var x := 7.5 - 2.5*i
		var tall := 2.9*sin(PI*(0.16 + 0.76*i/8.0))
		var foot := 2.2*sin(PI*clampf((19.0 - x)/38.0, 0.05, 0.95)) + 0.35
		var first := b.at.size()
		for s in range(7):
			var t := s/6.0
			b.point(Vector3(x + 1.2 - 2.4*t, foot - 0.4, 0), Vector3.BACK, Vector2(t, 0), Vector2.ZERO, tint(Color.WHITE, 1))
			b.point(Vector3(x + 0.5 - 2.6*t, foot + tall*sin(PI*(0.22 + 0.66*t)), 0.12*sin(t*9.0)), Vector3.BACK, Vector2(t, 1), Vector2.ZERO, tint(Color.WHITE, 1))
		for s in range(6):
			b.quad(first + s*2, first + s*2 + 1, first + s*2 + 2, first + s*2 + 3)
	# Its breath.
	for i in range(3):
		var a := PI*i/3.0
		var side := Vector3(cos(a), 0, sin(a))
		var first := b.at.size()
		for s in range(5):
			var t := s/4.0
			for e in range(4):
				b.point(Vector3(11.0, 0, 0) + side*(e/1.5 - 1.0)*(0.35 + 1.0*t) + Vector3.UP*2.4*t, Vector3.UP, Vector2(e/3.0, t), Vector2.ZERO, tint(Color.WHITE, 2))
		for s in range(4):
			for e in range(3):
				b.quad(first + s*4 + e, first + s*4 + e + 1, first + s*4 + e + 4, first + s*4 + e + 5)
	return b.mesh()
