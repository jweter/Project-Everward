extends RefCounted
## Every surface of the living world (docs/LIVING_WORLD_MK1.md): land, sea, sky, grass, trees,
## animals, weather, and the planet from space. Presentation only; what the season is, where the
## land lies and what an animal does come from the native world through the uniforms.
const VisualQuality := preload("res://earned_eye/visual_quality.gd")

## What every one of them is told about the time of the year and the weather.
const SEASON := """
uniform float snow = 0.0;        // metres
uniform float leaf = 1.0;        // 0 bare, 1 full
uniform float turn = 0.0;        // 0 green season, 1 all turned
uniform float wet = 0.0;
uniform float ice = 0.0;
uniform float bloom = 0.0;
uniform float night = 0.0;
uniform float clock = 0.0;       // the world's own seconds, wrapped
uniform vec2 wind = vec2(0.4, 0.2);
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D map : repeat_disable, filter_linear, hint_default_black;
uniform float map_m = 1280.0;
vec4 land_at(vec2 p) { return textureLod(map, clamp(p/map_m + 0.5, vec2(0.002), vec2(0.998)), 0.0); }
float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)))*43758.5453); }
// Under them lives what makes do with the light they leave: blue-green, as at home.
vec3 moss_colour(float own) { return mix(vec3(0.115, 0.105, 0.070), mix(vec3(0.030, 0.092, 0.060), vec3(0.022, 0.070, 0.078), own), 0.25 + 0.75*leaf); }
// The plants here take in green light and throw back red and violet.
vec3 blade_colour(float own) {
	vec3 young = mix(vec3(0.300, 0.105, 0.085), vec3(0.235, 0.135, 0.070), own);
	vec3 full = mix(vec3(0.125, 0.030, 0.052), vec3(0.070, 0.028, 0.070), own);
	vec3 old = mix(vec3(0.420, 0.165, 0.025), vec3(0.330, 0.060, 0.022), own);
	vec3 dead = mix(vec3(0.225, 0.165, 0.095), vec3(0.150, 0.108, 0.070), own);
	vec3 c = mix(young, full, smoothstep(0.35, 1.0, leaf));
	c = mix(c, old, smoothstep(0.0, 0.8, turn + 0.4*(own - 0.5))*step(0.001, turn));
	return mix(dead, c, smoothstep(0.0, 0.30, leaf));
}
"""

const LAND := "shader_type spatial;\nrender_mode diffuse_burley;\n" + SEASON + """
uniform sampler2D rock_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sand_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sand_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dirt_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dirt_n : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 at;
varying vec3 up;
void vertex() { at = VERTEX; up = NORMAL; }
vec3 grey(vec3 c, vec3 tint) { return dot(c, vec3(0.35, 0.45, 0.2))*tint; }
void fragment() {
	vec3 n = normalize(up);
	float far = length(VERTEX);
	vec4 m = land_at(at.xz);
	float inside = step(max(abs(at.x), abs(at.z)), map_m*0.497);
	float inland = mix(400.0, m.g, inside), wood = mix(smoothstep(900.0, 60.0, at.y), m.b, inside), brook = mix(400.0, m.a, inside);
	vec4 big = texture(noise, at.xz*0.0031), mid = texture(noise, at.xz*0.021), fine = texture(noise, at.xz*0.17);
	float steep = 1.0 - n.y;
	// Rock from the side it faces, so no cliff is smeared.
	vec3 w = pow(abs(n) + 1e-3, vec3(4.0)); w /= w.x + w.y + w.z;
	vec3 r = at*0.21;
	vec3 rock = texture(rock_c, r.zy).rgb*w.x + texture(rock_c, r.xz).rgb*w.y + texture(rock_c, r.xy).rgb*w.z;
	rock = mix(rock, texture(rock_c, at.zy*0.031).rgb*w.x + texture(rock_c, at.xz*0.031).rgb*w.y + texture(rock_c, at.xy*0.031).rgb*w.z, 0.5);
	float bed = texture(noise, vec2(at.y*0.020 + mid.r*0.10, 0.37)).g;
	rock = grey(rock, mix(vec3(0.86, 0.76, 0.66), vec3(0.52, 0.49, 0.53), bed))*mix(0.62, 1.12, bed);
	vec3 sand = grey(texture(sand_c, at.xz*0.31).rgb, vec3(2.05, 1.78, 1.40))*mix(0.88, 1.10, mid.g);
	vec3 dirt = grey(texture(dirt_c, at.xz*0.27).rgb, vec3(0.62, 0.44, 0.37));
	// Turf: many small plants, seen as one from a few metres on.
	vec3 turf = blade_colour(clamp(0.5 + 1.6*(big.r - 0.5) + 0.8*(mid.g - 0.5), 0.0, 1.0))*mix(0.55, 1.22, fine.r)*mix(0.80, 1.15, mid.b);
	turf = mix(turf, dirt*0.8, smoothstep(0.60, 0.78, mid.a)*0.55*(1.0 - smoothstep(60.0, 200.0, far)));
	vec3 litter = mix(dirt*0.62, moss_colour(mid.g)*mix(0.6, 1.5, fine.g), smoothstep(0.30, 0.52, mid.r + 0.25*(fine.r - 0.5)));
	vec3 crown = mix(blade_colour(clamp(0.2 + 1.2*(mid.r - 0.2), 0.0, 1.0))*mix(0.30, 1.05, fine.b), dirt*0.55, 0.45*(1.0 - leaf));
	float shore = smoothstep(26.0 + 8.0*(mid.r - 0.5), 14.0, inland);
	vec3 c = mix(turf, litter, wood*0.85*(1.0 - smoothstep(120.0, 420.0, far)));
	// Far off, the trees themselves are the ground.
	c = mix(c, crown, wood*smoothstep(260.0, 700.0, far));
	c = mix(c, sand, shore*step(at.y, 16.0));
	c = mix(c, litter, smoothstep(19.0, 8.0, brook + 9.0*(mid.b - 0.5))*step(20.0, inland)*0.9);
	c = mix(c, dirt*0.8, smoothstep(6.0, 4.0, brook + 2.0*(fine.r - 0.5))*step(1.0, inland));
	float bare = smoothstep(0.20, 0.36, steep + 0.16*(mid.g - 0.5) + 0.0002*max(0.0, at.y - 60.0));
	bare = max(bare, smoothstep(330.0, 560.0, at.y + 160.0*(big.g - 0.5)));
	c = mix(c, rock, bare);
	// Below the tide line and by the brook it is dark and shiny.
	float damp = max(smoothstep(0.75, 0.18, at.y + 0.25*(mid.b - 0.5)), wet*0.65);
	damp = max(damp, smoothstep(6.2, 4.0, brook)*step(1.0, inland));
	c *= mix(1.0, 0.52, damp);
	// Snow lies on what is level, first on the heights.
	float cap = snow*3.2 + smoothstep(430.0, 760.0, at.y + 240.0*(big.b - 0.5) + 900.0*(snow - 0.10));
	float lies = clamp(cap*1.6 - 0.75*(1.0 - fine.b*0.7 - mid.r*0.3)*(1.0 - smoothstep(0.10, 0.30, snow)), 0.0, 1.0);
	lies *= smoothstep(0.52, 0.30, steep + 0.10*(mid.g - 0.5))*smoothstep(0.30, 0.75, at.y);
	lies = smoothstep(0.25, 0.60, lies);
	c = mix(c, vec3(0.80, 0.85, 0.92)*mix(0.92, 1.04, fine.g), lies);
	ALBEDO = c;
	ROUGHNESS = mix(mix(0.93, 0.35, damp*(1.0 - lies)), 0.62, lies);
	SPECULAR = mix(0.25, 0.5, max(damp, lies));
	float close = 1.0 - smoothstep(30.0, 160.0, far);
	vec2 g = mix(texture(dirt_n, at.xz*0.27).xy, texture(sand_n, at.xz*0.31).xy, shore);
	g = mix(g, texture(rock_n, abs(n.x) > abs(n.z) ? r.zy : r.xy).xy, bare)*2.0 - 1.0;
	vec3 bent = n + vec3(g.x, 0.0, g.y)*mix(0.10, 0.65, close)*mix(1.0, 0.22, lies) + vec3(mid.r - 0.5, 0.0, mid.g - 0.5)*mix(0.10, 0.75, bare)*0.7;
	NORMAL = normalize((VIEW_MATRIX*vec4(normalize(bent), 0.0)).xyz);
	if (at.y < 0.0) {
		// Water takes the red first. What the waves gather of the sun runs over the bottom in a net.
		float deep = -at.y, far = CAMERA_POSITION_WORLD.y < 0.0 ? distance(at, CAMERA_POSITION_WORLD) : 0.0;
		vec3 kept = exp(-vec3(0.42, 0.055, 0.075)*(1.2*deep + 0.6*far + 0.8));
		vec2 q = at.xz*0.55 + 0.25*vec2(sin(at.z*0.9 + clock*0.7), cos(at.x*0.8 - clock*0.6));
		float one = texture(noise, q*0.21 + vec2(clock*0.011, 0.0)).r, two = texture(noise, q*0.23 - vec2(0.0, clock*0.013)).g;
		float net = pow(clamp(1.0 - 5.0*abs(one - two), 0.0, 1.0), 3.0)*smoothstep(0.0, 0.5, deep)*exp(-deep*0.22);
		ALBEDO *= kept*(0.62 + 1.5*net*(1.0 - night));
	}
}
"""

const WATER := "shader_type spatial;\nrender_mode cull_disabled, specular_schlick_ggx, depth_draw_always;\n" + SEASON + """
uniform float glow = 0.0;        // what lives in it, at night
uniform vec3 shallow = vec3(0.055, 0.260, 0.250);
uniform vec3 abyss = vec3(0.006, 0.050, 0.075);
uniform vec3 rover = vec3(0.0);
uniform bool brook = false;
uniform float still = 0.0;       // 1 on a lake: small waves, and only a thin line of foam
varying vec3 at;
varying float deep;
const vec4 A = vec4(0.83, 0.55, 23.0, 0.22);
const vec4 B = vec4(-0.35, 0.94, 14.0, 0.13);
const vec4 C = vec4(0.10, 0.99, 7.5, 0.065);
const vec4 D = vec4(0.70, 0.71, 4.1, 0.030);
void wave(vec4 w, vec2 p, float calm, inout vec3 move, inout vec3 bend) {
	float k = 6.2832/w.z, speed = sqrt(4.6/k), f = k*(dot(w.xy, p) + speed*clock), a = w.w*calm;
	move += vec3(-w.x*a*0.8*cos(f), a*sin(f), -w.y*a*0.8*cos(f));
	bend += vec3(-w.x*k*a*cos(f), 0.0, -w.y*k*a*cos(f));
}
varying vec3 slope;
void vertex() {
	at = (MODEL_MATRIX*vec4(VERTEX, 1.0)).xyz;
	vec4 m = land_at(at.xz);
	bool inside = max(abs(at.x), abs(at.z)) < map_m*0.497;
	deep = brook ? 0.25 : inside ? at.y - m.r : 30.0;
	slope = vec3(0.0);
	if (!brook) {
		vec3 move = vec3(0.0);
		float calm = smoothstep(-0.2, 5.0, deep)*(1.0 - ice)*(0.45 + 0.16*length(wind))*(1.0 - smoothstep(500.0, 1600.0, length(at.xz)))*(1.0 - 0.75*still);
		wave(A, at.xz, calm, move, slope); wave(B, at.xz, calm, move, slope); wave(C, at.xz, calm, move, slope); wave(D, at.xz, calm, move, slope);
		// It runs up the sand and back.
		move.y += (1.0 - smoothstep(0.0, 2.5, deep))*0.10*sin(clock*0.55 + at.x*0.05)*(1.0 - ice)*(1.0 - 0.75*still);
		VERTEX += move; at += move; deep += move.y;
	}
}
void fragment() {
	float far = length(VERTEX);
	vec2 drift = wind*clock*0.012;
	vec2 a = texture(noise, at.xz*0.045 + drift).rg - 0.5, b = texture(noise, at.xz*0.13 - drift*1.7 + 0.3).ba - 0.5, c = texture(noise, at.xz*0.51 + drift*3.0).rg - 0.5;
	if (brook) { a = texture(noise, vec2(at.x*0.4, at.z*0.10 - clock*0.09)).rg - 0.5; b = texture(noise, vec2(at.x*0.9, at.z*0.22 - clock*0.16)).ba - 0.5; }
	float fade = 1.0 - smoothstep(60.0, 900.0, far);
	vec3 n = normalize(vec3(0.0, 1.0, 0.0) + slope + (1.0 - ice)*vec3(a.x*0.35 + b.x*0.30 + c.x*0.22*fade, 0.0, a.y*0.35 + b.y*0.30 + c.y*0.22*fade)*mix(0.35, 1.0, fade));
	float d = max(deep, 0.0);
	vec3 col = mix(shallow, abyss, 1.0 - exp(-d*0.30));
	float solid = 1.0 - exp(-d*(brook ? 2.2 : 0.75));
	// Foam where it breaks: a line that comes in, and lace behind it.
	float lace = texture(noise, at.xz*0.11 + drift).r*0.6 + texture(noise, at.xz*0.33 - drift).g*0.4;
	float run = fract(d*0.55 + clock*0.07 + 0.35*texture(noise, at.xz*0.012).b);
	float foam = smoothstep(0.62, 0.16, d*(1.0 + 7.0*still) + 0.55*(lace - 0.5))*(1.0 - 0.5*still);
	foam = max(foam, smoothstep(0.80, 0.98, run)*smoothstep(1.7, 0.3, d)*smoothstep(0.40, 0.56, lace)*(1.0 - still));
	foam *= smoothstep(0.34, 0.60, lace + 0.22*foam)*(1.0 - ice);
	if (brook) foam = 0.45*smoothstep(0.60, 0.74, texture(noise, vec2(at.x*0.55, at.z*0.16 - clock*0.13)).r);
	// Ice grows out from the shore, cracked where the sea lifts it.
	float edge = ice*1.5 - smoothstep(0.0, 26.0, d)*0.75 + 0.35*(texture(noise, at.xz*0.018).g - 0.5);
	float sheet = smoothstep(0.42, 0.55, edge);
	float crack = smoothstep(0.035, 0.0, abs(texture(noise, at.xz*0.014 + 0.2).r - 0.5)) + 0.6*smoothstep(0.022, 0.0, abs(texture(noise, at.xz*0.047).b - 0.5));
	float drifted = smoothstep(0.42, 0.62, texture(noise, at.xz*0.026).a + snow*0.55 - 0.05);
	vec3 frozen = mix(mix(vec3(0.16, 0.36, 0.40), vec3(0.34, 0.52, 0.56), lace), vec3(0.80, 0.86, 0.92), drifted);
	frozen = mix(frozen, vec3(0.50, 0.70, 0.74), clamp(crack, 0.0, 1.0)*0.7*(1.0 - 0.6*drifted));
	col = mix(mix(col, vec3(0.78, 0.84, 0.86), foam), frozen, sheet);
	ALBEDO = col;
	ALPHA = clamp(max(max(solid*0.94 + 0.05, foam), sheet*0.985), 0.0, 1.0)*smoothstep(-0.02, 0.06, deep);
	ROUGHNESS = mix(mix(0.045 + 0.10*(1.0 - fade), 0.75, foam), mix(0.16, 0.70, drifted), sheet);
	SPECULAR = mix(0.5, 0.35, sheet);
	NORMAL = normalize((VIEW_MATRIX*vec4(mix(n, normalize(vec3(0.0, 1.0, 0.0) + 0.08*vec3(a.x, 0.0, a.y)), sheet), 0.0)).xyz);
	// Small things in it answer every touch with light.
	float stir = max(foam*0.9, 0.7*smoothstep(7.0, 0.0, distance(at.xz, rover.xz)));
	float specks = smoothstep(0.62, 0.80, texture(noise, at.xz*0.9 + drift*4.0).r);
	EMISSION = vec3(0.05, 0.75, 0.85)*glow*night*(1.0 - sheet)*(stir*(0.05 + 0.22*lace*lace*1.6) + 0.10*smoothstep(0.66, 0.84, lace)*fade + 0.30*specks*stir);
	BACKLIGHT = col*0.35*(1.0 - sheet);
	if (CAMERA_POSITION_WORLD.y < 0.0 && !brook) {
		// From below: straight up lies a round window with all of the sky in it. Outside it the surface is a mirror of the deep.
		vec3 look = normalize(at - CAMERA_POSITION_WORLD);
		vec3 bend = normalize(vec3(slope.x + a.x*0.55 + b.x*0.35 + c.x*0.25, 1.0, slope.z + a.y*0.55 + b.y*0.35 + c.y*0.25));
		float up = dot(look, bend), window = smoothstep(0.60, 0.72, up);
		vec3 sky_ = mix(vec3(0.010, 0.020, 0.040), vec3(0.42, 0.72, 0.80), 1.0 - night), dark = mix(vec3(0.002, 0.010, 0.018), vec3(0.020, 0.145, 0.165), 1.0 - night);
		ALBEDO = vec3(0.0); ROUGHNESS = 0.4; SPECULAR = 0.0; BACKLIGHT = vec3(0.0); ALPHA = 1.0;
		EMISSION = mix(dark*(0.75 + 0.9*lace), sky_*(0.75 + 0.5*pow(clamp(up, 0.0, 1.0), 6.0)), window*(1.0 - 0.85*sheet));
		EMISSION += sky_*0.30*smoothstep(0.66, 0.80, lace)*(1.0 - sheet) + vec3(0.05, 0.75, 0.85)*glow*night*0.35*smoothstep(0.62, 0.84, specks*lace*1.6);
	}
}
"""

const GRASS := "shader_type spatial;\nrender_mode cull_disabled, diffuse_burley, specular_disabled;\n" + SEASON + """
uniform vec3 eye = vec3(0.0);
uniform float span = 60.0;       // the patch that goes along with the eye
uniform vec3 rover = vec3(0.0);
uniform bool flower = false;
varying float high;
varying float own;
varying float pale;
void vertex() {
	vec2 seat = INSTANCE_CUSTOM.xy*span;
	vec2 p = seat + span*floor((eye.xz - seat)/span + 0.5);
	vec2 cell = floor(p*0.5);
	own = INSTANCE_CUSTOM.z;
	vec4 m = land_at(p);
	vec4 n = textureLod(noise, p*0.021, 0.0), big = textureLod(noise, p*0.0031, 0.0);
	float away = distance(p, eye.xz)/(span*0.5);
	float rocky = abs(land_at(p + vec2(1.5, 0.0)).r - land_at(p - vec2(1.5, 0.0)).r) + abs(land_at(p + vec2(0.0, 1.5)).r - land_at(p - vec2(0.0, 1.5)).r);
	float grows = smoothstep(17.0, 27.0, m.g + 9.0*(n.r - 0.5))*smoothstep(1.7, 0.9, rocky)*smoothstep(4.4, 6.2, m.a)*(1.0 - 0.72*m.b);
	grows *= 1.0 - smoothstep(0.62, 0.80, n.a)*0.75;
	grows *= smoothstep(1.9, 2.8, length(p));      // the lander's feet
	float size = (0.55 + 0.9*own*own)*mix(0.45, 1.0, smoothstep(0.0, 0.5, max(leaf, 0.5*turn)))*mix(0.75, 1.35, n.g);
	size *= 1.0 - smoothstep(0.70, 1.0, away);
	if (flower) { grows *= bloom*smoothstep(0.50, 0.66, big.g + 0.35*(n.b - 0.5)); size = 0.8 + 0.5*own; size *= 1.0 - smoothstep(0.6, 0.95, away); }
	// Under the snow only the tips are left.
	float sunk = min(snow*0.9, 0.42);
	size *= step(1.0 - grows, 0.02 + 0.98*fract(own*7.31));
	high = UV.y;
	vec3 v = VERTEX*size;
	float gust = textureLod(noise, p*0.012 - wind*clock*0.018, 0.0).r;
	vec2 lean = wind*(0.030 + 0.13*gust*gust)*high*high*size;
	lean += 0.03*high*vec2(sin(clock*2.3 + own*40.0), cos(clock*1.9 + own*31.0));
	vec2 from = p + v.xz - rover.xz; float d = length(from);
	lean += from/max(d, 0.1)*smoothstep(0.95, 0.45, d)*high*0.55;
	v.y *= mix(1.0, 0.55, wet*0.4 + 0.5*step(0.02, snow));
	pale = smoothstep(0.02, 0.10, snow)*smoothstep(0.35, 0.95, high);
	VERTEX = vec3(p.x + v.x + lean.x, m.r + v.y - 0.02 - sunk*0.35 - 0.35*length(lean), p.y + v.z + lean.y);
	NORMAL = normalize(vec3(NORMAL.x*0.45, 1.0, NORMAL.z*0.45));
	if (size <= 0.001) VERTEX = vec3(p.x, m.r - 5.0, p.y);
	MODELVIEW_MATRIX = VIEW_MATRIX;
	MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX);
	COLOR = vec4(mix(blade_colour(clamp(0.5 + 1.6*(big.r - 0.5) + 0.8*(n.g - 0.5) + 0.4*(own - 0.5), 0.0, 1.0)), moss_colour(own)*1.6, clamp(smoothstep(0.25, 0.7, m.b + 0.5*(own - 0.5)) + smoothstep(18.0, 8.0, m.a + 9.0*(n.b - 0.5)), 0.0, 1.0)), 1.0);
}
void fragment() {
	vec3 c = COLOR.rgb*mix(0.30, 1.45, high);
	if (flower) {
		vec3 petal = mix(vec3(0.92, 0.86, 0.72), vec3(0.42, 0.66, 0.95), step(0.6, own));
		c = mix(vec3(0.20, 0.13, 0.10), petal, step(0.78, high));
		EMISSION = petal*step(0.78, high)*0.10*night;
	}
	ALBEDO = mix(c, vec3(0.80, 0.85, 0.92), pale*0.75);
	BACKLIGHT = c*0.55*high;
	ROUGHNESS = 0.85;
	// A blade has no dark side: both faces take the light of the meadow.
	if (!FRONT_FACING) NORMAL = -NORMAL;
	AO = mix(0.35, 1.0, high); AO_LIGHT_AFFECT = 0.5;
}
"""

## Parasol trees shut like umbrellas for the winter; bladder trees are held up by what is in their bladders, and sag.
const TREE := "shader_type spatial;\nrender_mode cull_disabled, diffuse_burley;\n" + SEASON + """
uniform int kind = 0;
uniform vec3 eye = vec3(0.0);
varying vec3 at;
varying float own;
varying float part;      // 0 wood, 1 leaf or bladder
varying float rib;
varying float sky;
void vertex() {
	own = INSTANCE_CUSTOM.x;
	part = COLOR.a;
	rib = UV.x;
	float size = INSTANCE_CUSTOM.y;
	float full = clamp(leaf*1.25 - 0.25*own, 0.0, 1.0);
	vec3 v = VERTEX;
	if (kind == 0 && part > 0.5) {
		// COLOR.r height of the hub, UV.y share of the way out, UV2.x reach, UV2.y angle.
		float hub = COLOR.r*10.0, out_m = UV.y*UV2.x, a = UV2.y;
		float drop = mix(1.42, 0.12 + 0.30*UV.y*UV.y, smoothstep(0.0, 1.0, full)) + 0.05*sin(a*3.0 + own*20.0 + clock*0.8)*UV.y;
		float r = out_m*cos(drop) + 0.10, y = hub - out_m*sin(drop)*0.92;
		v = vec3(cos(a)*r, y + VERTEX.y, sin(a)*r);
		vec3 radial = vec3(cos(a), 0.0, sin(a));
		NORMAL = normalize(radial*sin(drop) + vec3(0.0, cos(drop), 0.0) + 0.35*cos(a*14.0)*vec3(-sin(a), 0.0, cos(a)));
	}
	if (kind == 1 && part > 0.5) {
		// The middle of each bladder is in UV2 (out, up) and COLOR.r (round); filled, it stands up on its cord.
		float a = COLOR.r*6.2832; vec3 mid = vec3(cos(a)*UV2.x, UV2.y, sin(a)*UV2.x), foot = mid - vec3(0.0, COLOR.g*3.0, 0.0);
		float fill = mix(0.42, 1.0, full);
		vec3 q = VERTEX - mid;
		q *= vec3(fill, mix(0.75, 1.0, full), fill);
		v = mix(foot - vec3(0.0, COLOR.g*1.4, 0.0), mid, full) + q + 0.05*size*vec3(sin(clock*1.1 + a*3.0 + own*9.0), 0.4*sin(clock*1.7 + a), cos(clock*0.9 + a*2.0));
	}
	float lean = v.y*v.y*0.0016*(kind == 1 ? 2.4 : 1.0);
	v.xz += wind*lean*(0.55 + 0.45*sin(clock*0.9 + own*17.0 + v.y*0.3));
	VERTEX = v;
	at = (MODEL_MATRIX*vec4(v, 1.0)).xyz;
	sky = clamp(v.y/9.0, 0.0, 1.0);
}
void fragment() {
	vec3 bark = mix(vec3(0.17, 0.125, 0.115), vec3(0.30, 0.235, 0.20), texture(noise, vec2(rib*2.0, at.y*0.35 + own)).r);
	vec3 crown = blade_colour(clamp(0.15 + 0.85*own, 0.0, 1.0));
	crown = mix(crown, crown.bgr*vec3(0.7, 0.6, 1.1), 0.55*step(0.72, own)*(1.0 - turn));
	vec4 n = texture(noise, at.xz*0.31 + at.y*0.17);
	vec3 c = bark, glow = vec3(0.0);
	if (part > 0.5 && kind == 0) {
		float veins = smoothstep(0.10, 0.0, abs(fract(rib*14.0) - 0.5) - 0.03);
		c = crown*mix(0.80, 1.60, UV.y)*mix(0.75, 1.2, n.r);
		c = mix(c, vec3(0.62, 0.42, 0.38), veins*0.30);
		c = mix(c, vec3(0.78, 0.52, 0.42), smoothstep(0.90, 1.0, UV.y)*0.5);
		if (UV.y > 0.72 && n.g*0.75 + 0.25*n.r > 0.40 + 0.9*(1.0 - UV.y) + 0.5*leaf*(1.0 - 0.35*turn)) discard;
		BACKLIGHT = c*vec3(1.35, 0.85, 1.05);
	} else if (part > 0.5) {
		float thin = clamp(1.0 - abs(NORMAL.z), 0.0, 1.0);
		c = mix(vec3(0.70, 0.36, 0.24), vec3(0.62, 0.44, 0.52), own)*mix(0.55, 1.0, n.r);
		c = mix(c, crown, 0.40);
		c = mix(c, vec3(0.95, 0.74, 0.56), pow(thin, 2.5)*0.7);
		BACKLIGHT = vec3(0.85, 0.42, 0.30);
		glow = vec3(1.0, 0.50, 0.22)*0.10*night*leaf*(0.6 + 0.4*sin(clock*0.4 + own*20.0));
	}
	vec3 up = (INV_VIEW_MATRIX*vec4(NORMAL, 0.0)).xyz;
	float lies = smoothstep(0.03, 0.16, snow)*smoothstep(0.25, 0.70, up.y + 0.4*(n.b - 0.5))*(FRONT_FACING ? 1.0 : 0.0);
	ALBEDO = mix(c*mix(1.0, 0.72, wet), vec3(0.80, 0.85, 0.92), lies);
	EMISSION = glow;
	ROUGHNESS = part > 0.5 && kind == 1 ? 0.28 : mix(0.80, 0.45, wet);
	SPECULAR = 0.3;
	AO = mix(0.45, 1.0, sky); AO_LIGHT_AFFECT = 0.25;
}
"""

const STONE := "shader_type spatial;\n" + SEASON + """
uniform sampler2D rock_c : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D rock_n : repeat_enable, filter_linear_mipmap;
varying vec3 at;
varying vec3 way;
void vertex() { at = (MODEL_MATRIX*vec4(VERTEX, 1.0)).xyz; way = normalize((MODEL_MATRIX*vec4(NORMAL, 0.0)).xyz); }
void fragment() {
	vec3 w = pow(abs(normalize(way)) + 1e-3, vec3(4.0)); w /= w.x + w.y + w.z;
	vec3 r = at*0.45;
	vec3 c = texture(rock_c, r.zy).rgb*w.x + texture(rock_c, r.xz).rgb*w.y + texture(rock_c, r.xy).rgb*w.z;
	c = dot(c, vec3(0.35, 0.45, 0.2))*vec3(1.05, 0.98, 0.93);
	vec4 n = texture(noise, at.xz*0.23 + at.y*0.1);
	// Crusts of something that grows, on the side away from the sun.
	float crust = smoothstep(0.50, 0.66, n.r + 0.18*(-way.z))*smoothstep(-0.3, 0.4, way.y);
	c = mix(c, mix(vec3(0.62, 0.36, 0.10), vec3(0.20, 0.36, 0.34), step(0.52, n.g))*mix(0.6, 1.1, n.b), crust*0.8);
	float lies = smoothstep(0.03, 0.14, snow)*smoothstep(0.30, 0.65, way.y + 0.4*(n.b - 0.5));
	ALBEDO = mix(c*mix(1.0, 0.62, wet), vec3(0.80, 0.85, 0.92), lies);
	ROUGHNESS = mix(mix(0.92, 0.45, wet), 0.7, lies);
	SPECULAR = 0.3;
	vec2 g = (texture(rock_n, r.xz).xy*w.y + texture(rock_n, r.zy).xy*w.x + texture(rock_n, r.xy).xy*w.z)*2.0 - 1.0;
	NORMAL = normalize((VIEW_MATRIX*vec4(normalize(normalize(way) + vec3(g.x, 0.0, g.y)*0.6*(1.0 - lies)), 0.0)).xyz);
}
"""

const STARS := """
// Whole numbers only. A sine blown up forty thousand times comes out differently on either
// side of a cell on some graphics chips, and then the cells show as squares in the sky.
float hash(vec3 p) {
	uvec3 q=uvec3(ivec3(floor(p*16.0+0.5)))*uvec3(1597334673u,3812015801u,2798796415u);
	uint n=q.x^q.y^q.z; n=(n^(n>>15u))*2246822519u; n=(n^(n>>13u))*3266489917u; n^=n>>16u;
	return float(n>>8u)/16777216.0;
}
vec3 stars(vec3 d, float cells, float size, float share, float rarity) {
	vec3 a = abs(d); vec2 p; float side;
	if (a.x >= a.y && a.x >= a.z) { p = d.yz/a.x; side = d.x > 0.0 ? 1.0 : 2.0; }
	else if (a.y >= a.z) { p = d.xz/a.y; side = d.y > 0.0 ? 3.0 : 4.0; }
	else { p = d.xy/a.z; side = d.z > 0.0 ? 5.0 : 6.0; }
	vec2 cell = floor(p*cells); vec3 key = vec3(cell, side*7.0 + cells);
	if (hash(key + 0.7) > share) return vec3(0.0);
	vec2 at = (cell + 0.15 + 0.7*vec2(hash(key + 3.1), hash(key + 5.3)))/cells;
	float r = length(p - at)/size;
	return mix(vec3(1.0, 0.80, 0.62), vec3(0.74, 0.85, 1.0), smoothstep(0.1, 0.5, hash(key + 12.7)))*exp(-r*r)*(0.012 + pow(hash(key + 8.9), rarity))*0.9;
}
"""

const SKY := """
shader_type sky;
uniform vec3 sun = vec3(0.0, 1.0, 0.0);
uniform float cloud = 0.3;
uniform float wet = 0.0;
uniform float clock = 0.0;
uniform vec2 wind = vec2(0.3, 0.1);
uniform vec3 pole = vec3(0.0, 0.7, -0.7);   // what the stars turn round
uniform float turned = 0.0;
uniform float cold = 0.0;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
""" + STARS + """
vec3 around(vec3 v, vec3 k, float a) { return v*cos(a) + cross(k, v)*sin(a) + k*dot(k, v)*(1.0 - cos(a)); }
vec3 air(vec3 d, float high) {
	float h = max(d.y, 0.0), day = smoothstep(-0.10, 0.28, high), dusk = smoothstep(-0.24, 0.02, high)*(1.0 - smoothstep(0.06, 0.42, high));
	float thin = exp(-h*3.4);
	vec3 noon = mix(vec3(0.075, 0.235, 0.440), vec3(0.440, 0.640, 0.700), thin);
	vec3 low = mix(vec3(0.050, 0.090, 0.200), vec3(0.42, 0.27, 0.25), exp(-h*4.2));
	vec3 dark = mix(vec3(0.0035, 0.0055, 0.012), vec3(0.008, 0.013, 0.020), exp(-h*3.0));
	vec3 c = mix(dark, noon, day);
	c = mix(c, low*mix(0.30, 1.0, smoothstep(-0.16, 0.05, high)), dusk);
	// Thick air: the low sun sets a broad band of it alight.
	float near = max(dot(normalize(vec3(d.x, 0.0, d.z) + 1e-4), normalize(vec3(sun.x, 0.0, sun.z) + 1e-4)), 0.0);
	c += dusk*vec3(1.05, 0.36, 0.13)*exp(-h*6.5)*pow(near, 3.0)*0.95;
	c += dusk*vec3(0.55, 0.14, 0.24)*exp(-abs(h - 0.22)*6.0)*pow(near, 1.5)*0.30;
	return c;
}
void sky() {
	vec3 d = EYEDIR;
	float high = sun.y, up = smoothstep(-0.06, 0.02, high);
	vec3 c = air(d, high);
	float ahead = max(dot(d, sun), 0.0);
	vec3 tint = mix(vec3(1.0, 0.42, 0.16), vec3(1.0, 0.93, 0.80), smoothstep(0.0, 0.35, high));
	c += tint*up*(pow(ahead, 9.0)*0.16 + pow(ahead, 90.0)*0.35);
	float night = 1.0 - smoothstep(-0.20, -0.02, high);
	if (night > 0.0 && d.y > -0.02) {
		vec3 s = around(d, pole, turned);
		vec3 lights = stars(s, 42.0, 0.0016, 0.55, 9.0) + stars(s, 110.0, 0.0011, 0.45, 14.0);
		float band = exp(-pow(dot(s, normalize(vec3(0.5, 0.6, 0.35))), 2.0)*16.0);
		lights += vec3(0.030, 0.034, 0.048)*band*smoothstep(0.35, 0.8, texture(noise, s.xz*0.7 + s.y).r + 0.3*texture(noise, s.zy*1.9).g);
		c += lights*night*smoothstep(-0.02, 0.16, d.y);
		// Its field catches what the sun throws out: curtains low in the north, on cold clear nights.
		float north = smoothstep(0.1, 0.9, -d.z)*smoothstep(0.04, 0.16, d.y)*smoothstep(0.75, 0.25, d.y);
		float fold = texture(noise, vec2(d.x*0.55 + 0.10*sin(clock*0.021), clock*0.0011)).r, ray = texture(noise, vec2(d.x*5.0 + fold*2.0, clock*0.004)).g;
		float curtain = smoothstep(0.10, 0.0, abs(d.y - 0.20 - 0.38*(fold - 0.5)) - 0.05*ray);
		c += mix(vec3(0.06, 0.62, 0.36), vec3(0.42, 0.12, 0.52), smoothstep(0.22, 0.46, d.y))*curtain*north*(0.35 + 0.9*ray)*0.26*night*cold;
	}
	if (d.y > 0.0) {
		vec2 p = d.xz/(d.y + 0.10);
		vec2 q = p*0.11 + wind*clock*0.00055;
		float lump = texture(noise, q).r*0.55 + texture(noise, q*2.7 + 0.31).g*0.28 + texture(noise, q*7.3 - wind*clock*0.0009).b*0.17;
		vec2 to = normalize(sun.xz + 1e-4)*0.035;
		float lit = texture(noise, q + to).r*0.55 + texture(noise, (q + to)*2.7 + 0.31).g*0.28 + texture(noise, (q + to)*7.3 - wind*clock*0.0009).b*0.17;
		float line = mix(0.70, 0.30, cloud);
		float thick = smoothstep(line, line + 0.20, lump);
		float shade = clamp(0.62 + (lump - lit)*4.5, 0.0, 1.25)*mix(1.0, 0.55, smoothstep(line + 0.05, line + 0.38, lump));
		float day = smoothstep(-0.14, 0.25, high);
		vec3 lamp = mix(mix(vec3(0.95, 0.34, 0.20), vec3(1.0, 0.72, 0.52), smoothstep(-0.05, 0.12, high)), vec3(1.0, 0.98, 0.95), smoothstep(0.08, 0.40, high));
		lamp = mix(vec3(0.42, 0.52, 0.72), lamp, smoothstep(-0.26, -0.10, high));
		vec3 body = lamp*shade*mix(0.012, 0.92, day)*mix(1.0, 0.45, wet) + air(vec3(0.0, 0.5, 0.0), high)*0.35;
		body += tint*up*pow(ahead, 14.0)*(1.0 - thick)*1.6;
		c = mix(c, body, thick*smoothstep(0.0, 0.10, d.y)*0.96);
		float veil = texture(noise, p*0.05*vec2(1.0, 2.6) + wind*clock*0.0002).a;
		c += lamp*day*smoothstep(0.52, 0.82, veil)*(1.0 - thick)*0.12*smoothstep(0.02, 0.2, d.y);
		c = mix(c, vec3(dot(c, vec3(0.3, 0.5, 0.2)))*vec3(0.92, 1.0, 1.06)*mix(0.5, 0.72, day), wet*0.75);
		float disc = smoothstep(0.99988, 0.99994, dot(d, sun));
		if (!AT_CUBEMAP_PASS) c += tint*disc*14.0*(1.0 - thick)*up;
	} else c = mix(c, air(vec3(d.x, 0.0, d.z), high), 1.0)*mix(1.0, 0.55, smoothstep(0.0, -0.3, d.y));
	COLOR = c;
}
"""

## Rain and snow as thin quads that travel with the eye, so they also fall right in fast time.
const FALLING := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform float amount = 0.0;
uniform bool flakes = false;
uniform vec3 eye = vec3(0.0);
uniform vec2 wind = vec2(0.0);
uniform float clock = 0.0;
uniform vec3 light = vec3(0.6);
varying float show;
void vertex() {
	vec3 box = vec3(26.0, 16.0, 26.0);
	float speed = flakes ? 1.1 : 8.5;
	vec3 p = INSTANCE_CUSTOM.xyz*box;
	p.y -= clock*speed*(0.85 + 0.3*INSTANCE_CUSTOM.w);
	p.xz += wind*clock*(flakes ? 0.55 : 0.8);
	if (flakes) p.xz += 0.5*vec2(sin(clock*0.9 + INSTANCE_CUSTOM.w*40.0), cos(clock*0.7 + INSTANCE_CUSTOM.w*30.0));
	p += box*floor((eye - p)/box + 0.5);
	vec3 to = eye - p; float d = length(to);
	vec3 fall = normalize(vec3(wind.x*0.8, -speed, wind.y*0.8));
	vec3 side = normalize(cross(fall, to));
	vec3 along = flakes ? normalize(cross(side, to)) : fall;
	vec2 size = flakes ? vec2(0.014, 0.014) : vec2(0.0035, 0.26);
	VERTEX = p + side*VERTEX.x*size.x*2.0 + along*VERTEX.y*size.y*2.0;
	show = step(INSTANCE_CUSTOM.w, amount)*smoothstep(0.6, 2.0, d)*smoothstep(12.5, 8.0, d);
	MODELVIEW_MATRIX = VIEW_MATRIX;
}
void fragment() {
	float round_ = flakes ? smoothstep(0.5, 0.15, length(UV - 0.5)) : smoothstep(0.5, 0.0, abs(UV.x - 0.5))*smoothstep(0.5, 0.2, abs(UV.y - 0.5));
	ALBEDO = light;
	ALPHA = show*round_*(flakes ? 0.85 : 0.30);
}
"""

static func material(code: String) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = code
	var m := ShaderMaterial.new()
	m.shader = shader
	return m

## What stands behind the world while the ship is out there: stars, their band, and the sun.
const SPACE := """
shader_type sky;
uniform vec3 sun = vec3(1.0, 0.0, 0.0);
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
""" + STARS + """
void sky() {
	vec3 d = EYEDIR;
	vec3 c = stars(d, 42.0, 0.0011, 0.55, 9.0) + stars(d, 110.0, 0.0008, 0.45, 14.0);
	float band = exp(-pow(dot(d, normalize(vec3(0.5, 0.6, 0.35))), 2.0)*16.0);
	c += vec3(0.020, 0.023, 0.033)*band*smoothstep(0.15, 1.2, texture(noise, d.xz*0.7 + d.y).r + 0.3*texture(noise, d.zy*1.9).g);
	float ahead = max(dot(d, sun), 0.0);
	c += vec3(1.0, 0.95, 0.86)*(smoothstep(0.99985, 0.99993, ahead)*18.0 + pow(ahead, 2200.0)*0.9 + pow(ahead, 90.0)*0.05);
	COLOR = c;
}
"""

const LUMPS := """
float h3(vec3 p) { p = fract(p*0.3183099 + 0.1); p *= 17.0; return fract(p.x*p.y*p.z*(p.x + p.y + p.z)); }
float lump(vec3 x) {
	vec3 i = floor(x), f = fract(x); f = f*f*(3.0 - 2.0*f);
	return mix(mix(mix(h3(i), h3(i + vec3(1,0,0)), f.x), mix(h3(i + vec3(0,1,0)), h3(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h3(i + vec3(0,0,1)), h3(i + vec3(1,0,1)), f.x), mix(h3(i + vec3(0,1,1)), h3(i + vec3(1,1,1)), f.x), f.y), f.z);
}
float lumps(vec3 p, int n) { float s = 0.0, a = 0.5; for (int i = 0; i < n; i++) { s += a*lump(p); p = p*2.03 + vec3(1.7, 9.2, 3.1); a *= 0.5; } return s; }
"""

## The whole world from outside. Its own light is worked out here: the sun is a uniform, so the
## picture is right whatever else is lit. warmth: the mean of the season for every latitude, south to north.
const GLOBE := """
shader_type spatial;
render_mode unshaded, cull_back;
uniform vec3 sun = vec3(1.0, 0.0, 0.0);     // in the world's own frame, its axis up
uniform vec3 site = vec3(0.7, 0.7, 0.0);    // turns with the ground
uniform float turned = 0.0;
uniform float clock = 0.0;
uniform float turn = 0.0;                   // the leaves of the northern half
uniform float turn_south = 0.0;
uniform sampler2D warmth : filter_linear, repeat_disable;
varying vec3 rest;
""" + LUMPS + """
vec3 spun(vec3 v, float a) { return vec3(v.x*cos(a) - v.z*sin(a), v.y, v.x*sin(a) + v.z*cos(a)); }
float land_of(vec3 g) {
	vec3 w = g + 0.35*vec3(lump(g*2.1 + 4.0), lump(g*2.1 + 9.0), lump(g*2.1 + 17.0)) - 0.17;
	float l = lumps(w*1.55 + 2.3, 7) - 0.492;
	// The bay opens south.
	float near = smoothstep(0.42, 0.06, distance(g, site));
	return mix(l, clamp((g.y - site.y)*0.8, -0.2, 0.055) + 0.004 + 0.10*(lumps(g*11.0, 4) - 0.47), near);
}
void vertex() { rest = normalize(VERTEX); }
void fragment() {
	vec3 n = normalize(rest), g = spun(n, turned);
	vec3 seen = normalize((inverse(MODEL_MATRIX)*vec4((INV_VIEW_MATRIX*vec4(0.0,0.0,0.0,1.0)).xyz, 1.0)).xyz - rest);
	float l = land_of(g), up = dot(n, sun);
	float c = texture(warmth, vec2(asin(clamp(n.y, -1.0, 1.0))/3.14159 + 0.5, 0.5)).r;
	float rough = lumps(g*9.0, 5) - 0.48;
	float high = smoothstep(0.02, 0.22, l)*(0.35 + 1.6*max(rough, 0.0)*2.0);
	float ground_c = c - 26.0*high*high + 5.0*rough;
	// Sea: deep teal, shallows bright, ice where it stays under what salt water bears.
	float shore = smoothstep(-0.055, 0.0, l);
	vec3 sea = mix(vec3(0.006, 0.036, 0.062), vec3(0.030, 0.185, 0.185), shore*shore);
	float ice = smoothstep(-1.5, -5.5, c + 7.0*(lumps(g*6.0 + 3.0, 4) - 0.47));
	float wetland = lumps(g*3.1 + 7.0, 4) + 0.12*smoothstep(0.45, 0.1, distance(g, site));
	vec3 bare = mix(vec3(0.30, 0.215, 0.150), vec3(0.150, 0.120, 0.110), smoothstep(0.35, 0.60, wetland));
	vec3 plum = mix(vec3(0.245, 0.055, 0.105), vec3(0.150, 0.045, 0.130), smoothstep(0.40, 0.60, lumps(g*7.0, 3)));
	vec3 rust = vec3(0.330, 0.110, 0.035);
	float t = n.y > 0.0 ? turn : turn_south;
	plum = mix(plum, rust, t*smoothstep(0.35, 0.65, abs(n.y))*smoothstep(0.98, 0.85, abs(n.y)));
	float grows = smoothstep(1.0, 9.0, ground_c)*smoothstep(0.34, 0.50, wetland + 0.10*smoothstep(0.3, 0.7, abs(n.y)))*smoothstep(0.95, 0.35, high);
	float hot = smoothstep(26.0, 33.0, ground_c);
	vec3 ground = mix(mix(bare, vec3(0.42, 0.29, 0.17), hot), plum, grows*(1.0 - 0.8*hot));
	float snow = smoothstep(1.0, -4.0, ground_c);
	ground = mix(ground, vec3(0.80, 0.84, 0.90), snow);
	float is_land = smoothstep(-0.002, 0.003, l);
	float slope = lumps((g + spun(sun, turned)*0.012)*9.0, 5) - 0.48 - rough;
	ground *= clamp(1.0 - 5.0*slope*smoothstep(0.0, 0.1, l), 0.45, 1.6);
	vec3 low = mix(mix(sea, vec3(0.62, 0.74, 0.80)*(0.8 + 0.4*rough), ice), ground, is_land);
	// Clouds drawn out by the winds of each band, wound up round the lows.
	float lat = n.y; vec3 w = spun(g, 0.25*sin(lat*9.0) + 0.16*sin(clock*0.0006 + lat*4.0));
	vec3 q = w*vec3(3.4, 6.6, 3.4); q += 1.3*vec3(lump(w*3.0 + 5.0), lump(w*3.0 + 11.0), lump(w*3.0 + 1.0));
	float lumpy = lumps(q, 6);
	float damp = 0.030*cos(lat*9.5) + 0.022*smoothstep(0.5, 0.9, abs(lat)) - 0.10*smoothstep(0.75, 0.15, distance(g, site));
	float cloud = smoothstep(0.50, 0.66, lumpy + damp);
	float over = lumps(q + spun(sun, turned)*0.10, 4) + damp;
	float day = smoothstep(-0.06, 0.20, up), lit = max(up, 0.0);
	vec3 sunny = mix(vec3(1.0, 0.44, 0.20), vec3(1.0, 0.97, 0.92), smoothstep(-0.02, 0.32, up));
	vec3 light = sunny*(0.06*day + 1.55*pow(lit, 0.85));
	vec3 half_way = normalize(seen + sun);
	float gleam = pow(max(dot(n, half_way), 0.0), 420.0)*0.55 + pow(max(dot(n, half_way), 0.0), 40.0)*0.035;
	vec3 col = low*light*(1.0 - 0.45*smoothstep(0.52, 0.68, over)) + sunny*gleam*(1.0 - is_land)*(1.0 - ice)*lit;
	vec3 white = vec3(0.86, 0.88, 0.90)*light*clamp(1.0 - 2.6*(over - lumpy - damp), 0.55, 1.15);
	col = mix(col, white, cloud*0.90);
	// At night the water along the coasts answers the waves.
	float dark = 1.0 - smoothstep(-0.16, -0.02, up);
	float bloom = smoothstep(0.52, 0.70, lumps(g*13.0 + 2.0, 4))*shore*(1.0 - is_land)*(1.0 - ice);
	col += vec3(0.02, 0.42, 0.50)*bloom*dark*(1.0 - 0.8*cloud)*0.55;
	// Thick air, thicker toward the rim.
	float rim = 1.0 - max(dot(n, seen), 0.0);
	vec3 air = mix(vec3(0.85, 0.32, 0.14), vec3(0.24, 0.52, 0.66), smoothstep(-0.04, 0.30, up));
	col = mix(col, air*smoothstep(-0.16, 0.25, up)*(0.75 + 0.5*lit), clamp(0.07 + 0.80*pow(rim, 2.6), 0.0, 0.92)*smoothstep(-0.2, 0.05, up));
	ALBEDO = col;
}
"""

## The air standing over its edge.
const RIM := """
shader_type spatial;
render_mode unshaded, cull_front, blend_add, depth_draw_never;
uniform vec3 sun = vec3(1.0, 0.0, 0.0);
uniform float across = 1.06;    // this shell, in radii of the world
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	vec3 eye = (inverse(MODEL_MATRIX)*vec4((INV_VIEW_MATRIX*vec4(0.0,0.0,0.0,1.0)).xyz, 1.0)).xyz;
	vec3 ray = normalize(at - eye);
	vec3 near = eye - ray*dot(eye, ray);
	float b = length(near), h = max(b - 1.0, 0.0)/(across - 1.0);
	float up = dot(near/max(b, 0.001), sun);
	float thick = exp(-h*4.6)*(1.0 - smoothstep(0.80, 1.0, h));
	vec3 c = mix(vec3(0.95, 0.30, 0.10), vec3(0.22, 0.56, 0.78), smoothstep(-0.06, 0.28, up));
	ALBEDO = c*thick*smoothstep(-0.24, 0.16, up)*0.95;
}
"""

## The blue light before it is a world: a point with a little glare, never smaller than the eye can make out.
const SPARK := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled;
uniform float amount = 1.0;
uniform vec3 tint = vec3(0.20, 0.56, 1.0);
void vertex() { MODELVIEW_MATRIX = VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0]*length(MODEL_MATRIX[0].xyz), INV_VIEW_MATRIX[1]*length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2]*length(MODEL_MATRIX[2].xyz), MODEL_MATRIX[3]); }
void fragment() {
	vec2 q = (UV - 0.5)*2.0; float r = length(q);
	float ray = exp(-abs(q.x)*38.0)*exp(-abs(q.y)*5.0) + exp(-abs(q.y)*38.0)*exp(-abs(q.x)*5.0);
	ALBEDO = (vec3(0.75, 0.92, 1.0)*exp(-r*r*380.0)*2.4 + tint*0.78*(exp(-r*9.0)*0.55 + ray*0.5))*amount*smoothstep(1.0, 0.6, r);
}
"""

## The air in front of the falling shell, alight; laid over the picture.
const PLASMA := """
shader_type canvas_item;
uniform float hot = 0.0;
uniform float t = 0.0;
""" + LUMPS + """
void fragment() {
	vec2 q = (UV - vec2(0.5, 0.56))*vec2(1.78, 1.0); float r = length(q), a = atan(q.y, q.x);
	float tongue = lumps(vec3(cos(a)*2.6, sin(a)*2.6, r*2.2 - t*3.4), 5);
	float streak = lumps(vec3(cos(a)*11.0, sin(a)*11.0, r*1.3 - t*7.0), 4);
	float edge = smoothstep(0.10, 0.85, r + 0.55*(tongue - 0.45));
	float f = clamp(edge*(0.75 + 0.7*(streak - 0.4)), 0.0, 1.0)*(0.92 + 0.08*sin(t*41.0));
	vec3 c = mix(vec3(0.90, 0.16, 0.10), mix(vec3(1.0, 0.50, 0.16), vec3(1.0, 0.88, 0.72), smoothstep(0.55, 1.0, f)), smoothstep(0.1, 0.6, f));
	COLOR = vec4(c, hot*clamp(f*1.25 + 0.05, 0.0, 0.97));
}
"""
