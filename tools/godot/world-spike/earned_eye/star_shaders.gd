extends RefCounted
## Other suns and the sail (docs/OTHER_STARS_MK1.md).
const Living := preload("res://earned_eye/living_shaders.gd")

## The colour of a sun's light beside that of our own, from its heat. Held back: an eye gets used to it.
static func ink(heat_k: float) -> Vector3:
	var t := clampf(heat_k, 2400.0, 30000.0)
	if t < 5772.0:
		var cool := clampf((5772.0 - t)/3000.0, 0.0, 1.0)
		return Vector3(1.0, lerpf(1.0, 0.60, cool), lerpf(1.0, 0.33, cool))
	var hot := clampf(log(t/5772.0)/log(4.0), 0.0, 1.0)
	return Vector3(lerpf(1.0, 0.66, hot), lerpf(1.0, 0.82, hot), 1.0)

## A sun as a disc with a crown. The quad is four times as wide as the disc.
const SUN := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform vec3 ink = vec3(1.0);
uniform float clock = 0.0;
uniform float near = 0.0;        // 0: only a point of light, 1: a face that can be looked at
uniform float cool = 0.0;        // faint red suns have great dark spots
uniform float bright = 1.0;
""" + Living.LUMPS + """
void fragment() {
	vec2 p = (UV - 0.5)*8.0; float r = length(p), a = atan(p.y, p.x);
	vec3 deep = ink*ink, c = vec3(0.0);
	if (near > 0.0 && r < 1.0) {
		vec3 n = vec3(p, sqrt(1.0 - r*r)); float s = clock*0.004; n.xz = mat2(vec2(cos(s), sin(s)), vec2(-sin(s), cos(s)))*n.xz;
		float grain = lumps(n*13.0 + clock*0.010, 4), slow = lumps(n*2.6 + 3.0, 4), web = abs(lumps(n*6.0 + vec3(0.0, clock*0.006, 0.0), 4) - 0.47);
		float limb = pow(1.0 - r*r, 0.28), spot = smoothstep(0.60, 0.68, slow)*mix(0.45, 0.85, cool);
		c = mix(deep*vec3(1.0, 0.55, 0.28), ink*vec3(1.0, 0.95, 0.88), limb)*(0.78 + 0.9*(grain - 0.45))*(1.0 - spot)*3.2;
		c += ink*smoothstep(0.035, 0.0, web)*0.9*limb*(1.0 - spot);
	}
	float out_ = max(r - 1.0, 0.0), rays = 0.75 + 0.5*lumps(vec3(cos(a)*2.2, sin(a)*2.2, clock*0.010), 4);
	vec3 crown = mix(deep, ink, 0.5)*(1.1*exp(-out_*5.5)*rays + 0.22*exp(-out_*1.5)*rays*rays)*step(1.0, r + (1.0 - near));
	float edge = smoothstep(4.0, 2.2, r);
	vec3 point = ink*(2.6*exp(-r*r*5.0) + 0.30*exp(-r*1.7) + 0.5*exp(-abs(p.x)*1.4 - abs(p.y)*26.0) + 0.5*exp(-abs(p.y)*1.4 - abs(p.x)*26.0));
	ALBEDO = (mix(point, c + crown, near))*edge*bright;
}
"""

## Six petals of iron film. CUSTOM: none; COLOR.r is the petal's own angle, UV goes along and across it.
const SAIL := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform float open = 1.0;
uniform vec3 sun_way = vec3(0.0, 0.0, 1.0);   // to the light, in the world
uniform vec3 ink = vec3(1.0);
uniform float lit = 1.0;
uniform float clock = 0.0;
uniform float inner = 4.0;
varying vec2 at;
""" + Living.LUMPS + """
void vertex() {
	float a = COLOR.r*6.2831853; vec2 way = vec2(cos(a), sin(a)), side = vec2(-way.y, way.x);
	float along = dot(VERTEX.xy, way) - inner, across = dot(VERTEX.xy, side);
	float shut = (1.0 - open)*1.42, far = along/56.0;
	// Folded it lies along the ship; open it is a shallow bowl that the light leans into.
	vec2 flat_ = way*(inner + along*cos(shut)) + side*across*mix(0.16, 1.0, smoothstep(0.1, 0.9, open));
	float shiver = 0.25*sin(clock*0.9 + along*0.35 + a*3.0)*far*mix(1.0, 0.2, open);
	VERTEX = vec3(flat_, along*sin(shut) - 7.0*far*far*open - 1.6*far*cos(across*0.16)*open + shiver);
	at = vec2(along, across);
}
void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	vec2 cell = at*vec2(0.25, 0.25); vec2 g = abs(fract(cell) - 0.5);
	float seam = smoothstep(0.485, 0.497, max(g.x, g.y))*(1.0 - smoothstep(0.15, 0.6, length(fwidth(cell))));
	float fold = lumps(vec3(at*0.55, floor(cell.x) + 7.0*floor(cell.y)), 4) - 0.47, tone = h3(vec3(floor(cell), 2.0));
	n = normalize(n + 0.55*fold*vec3(dFdx(at.x), dFdy(at.x), 0.0)/max(length(fwidth(at)), 1e-4)*0.35);
	if (dot(n, VIEW) < 0.0) n = -n;
	NORMAL = n;
	vec3 film = mix(vec3(0.62, 0.55, 0.47), vec3(0.74, 0.70, 0.66), tone);
	ALBEDO = film*(1.0 - 0.6*seam); METALLIC = 0.35; ROUGHNESS = 0.30 + 0.25*tone; SPECULAR = 0.7;
	// So thin that a little of the light comes through it.
	vec3 to = normalize((VIEW_MATRIX*vec4(sun_way, 0.0)).xyz);
	float through = max(-dot(n, to), 0.0), ahead = pow(max(dot(-VIEW, to), 0.0), 6.0);
	EMISSION = ink*ink*vec3(1.0, 0.62, 0.34)*lit*(0.10*through + 0.55*through*ahead)*(0.7 + 1.2*(fold + 0.4))*(1.0 - 0.7*seam);
}
"""
## The stone the ship lives from, far from any dock: ice with dark iron in it.
const STONE := """
shader_type spatial;
varying vec3 rest;
""" + Living.LUMPS + """
void vertex() { rest = VERTEX; }
void fragment() {
	vec3 p = rest;
	float a = lumps(p*0.35, 5), b = lumps(p*1.7 + 4.0, 5), iron = smoothstep(0.50, 0.60, lumps(p*0.16 + 9.0, 4) + 0.25*(b - 0.47));
	vec3 bump = vec3(dFdx(b), dFdy(b), 0.0)*14.0;
	ALBEDO = mix(mix(vec3(0.42, 0.50, 0.58), vec3(0.74, 0.80, 0.85), a), vec3(0.085, 0.070, 0.062), iron)*(0.6 + 0.8*b);
	ROUGHNESS = mix(0.45, 0.85, iron); NORMAL = normalize(NORMAL - bump*0.10);
	BACKLIGHT = vec3(0.02, 0.05, 0.08)*(1.0 - iron);
}
"""
