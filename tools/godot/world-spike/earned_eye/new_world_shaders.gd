extends RefCounted
## The looks of the worlds that are made by rules (docs/NEW_WORLDS_MK1.md): ground, stones, sky and
## the globe from above. Every colour comes in from new_world_looks.gd, so one shader serves them all.
const Living := preload("res://earned_eye/living_shaders.gd")

## The great planet a world goes round, with or without rings, and its own small moons.
const GREAT := """
uniform vec3 great_at = vec3(0.0, 1.0, 0.0);
uniform float great_r = 0.0;                // sine of half its width; 0: there is none
uniform bool ringed = false;
uniform vec3 great_a = vec3(0.72, 0.56, 0.40);
uniform vec3 great_b = vec3(0.42, 0.29, 0.22);
uniform vec4 moon_at[3];                    // way, and the sine of half its width
vec4 great(vec3 d, vec3 to_sun) {
	vec4 o = vec4(0.0);
	for (int i = 0; i < 3; i++) {
		float r = moon_at[i].w; if (r <= 0.0) continue;
		float b = dot(d, moon_at[i].xyz), q = b*b - 1.0 + r*r;
		if (q > 0.0 && b > 0.0) {
			vec3 n = (d*(b - sqrt(q)) - moon_at[i].xyz)/r;
			float spots = lumps(n*3.1 + float(i)*7.0, 5);
			o = vec4(vec3(0.55, 0.52, 0.49)*mix(0.55, 1.15, spots)*smoothstep(-0.03, 0.55, dot(n, to_sun)), smoothstep(0.0, 0.0000012 + 0.05*r*r, q));
		}
	}
	if (great_r <= 0.0) return o;
	vec3 axis = normalize(vec3(0.30, 0.90, -0.32));
	float b = dot(d, great_at), q = b*b - 1.0 + great_r*great_r, near = 1e9;
	if (q > 0.0 && b > 0.0) {
		near = b - sqrt(q);
		vec3 n = (d*near - great_at)/great_r;
		float lat = dot(n, axis), wave = 0.05*(lumps(n*vec3(4.0, 15.0, 4.0), 4) - 0.5);
		float band = 0.5 + 0.30*sin((lat + wave)*21.0) + 0.20*sin((lat - wave)*47.0 + 1.0);
		vec3 c = mix(great_b, great_a, clamp(band, 0.0, 1.0))*mix(1.0, 0.72, smoothstep(0.5, 1.0, abs(lat)));
		float lit = smoothstep(-0.06, 0.75, dot(n, to_sun));
		if (ringed) {
			// The rings throw a shadow on its clouds.
			float s = -dot(n, axis)/dot(to_sun, axis); float r = length(n + to_sun*s);
			if (s > 0.0 && r > 1.32 && r < 2.30) lit *= 0.45 + 0.4*smoothstep(0.02, 0.0, abs(r - 1.95) - 0.03);
		}
		o = vec4(c*lit*1.1, smoothstep(0.0, 0.035*great_r*great_r, q));
	}
	if (ringed) {
		float t = dot(great_at, axis)/dot(d, axis);
		vec3 p = (d*t - great_at)/great_r; float r = length(p);
		if (t > 0.0 && t < near && r > 1.28 && r < 2.34) {
			float band = smoothstep(1.28, 1.42, r)*smoothstep(2.34, 2.26, r)*(0.55 + 0.45*lump(vec3(r*38.0, 1.0, 1.0)))*mix(1.0, 0.12, smoothstep(0.05, 0.03, abs(r - 1.95)));
			// And it throws one on them.
			float along = dot(p, to_sun); float off = length(p - to_sun*along);
			float lit = along < 0.0 ? smoothstep(0.94, 1.04, off) : 1.0;
			vec4 ring = vec4(mix(great_a, vec3(0.86, 0.82, 0.74), 0.6)*lit*0.85, band*0.88);
			o.rgb = mix(o.rgb, ring.rgb, ring.a); o.a = max(o.a, ring.a);
		}
	}
	return o;
}
"""

const SKY := """
shader_type sky;
uniform vec3 sun = vec3(0.0, 1.0, 0.0);
uniform float sun_r = 0.0047;     // half its width, in radians
uniform vec3 sun_ink = vec3(1.0);  // what colour its light has beside our own sun's
uniform float thick = 1.0;        // 0: no air at all, and stars by day
uniform vec3 zenith = vec3(0.08, 0.23, 0.44);
uniform vec3 low = vec3(0.44, 0.64, 0.70);
uniform vec3 dusk_c = vec3(0.95, 0.40, 0.16);   // round a low sun
uniform float veil = 0.0;         // haze the sun does not come through as a disc
uniform float dust = 0.0;
uniform float cloud = 0.0;
uniform vec3 cloud_c = vec3(1.0);
uniform float wet = 0.0;
uniform float clock = 0.0;
uniform vec2 wind = vec2(0.3, 0.1);
uniform vec3 pole = vec3(0.0, 0.7, -0.7);
uniform float turned = 0.0;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
""" + Living.STARS + Living.LUMPS + GREAT + """
vec3 around(vec3 v, vec3 k, float a) { return v*cos(a) + cross(k, v)*sin(a) + k*dot(k, v)*(1.0 - cos(a)); }
vec3 air(vec3 d, float high) {
	float h = max(d.y, 0.0), day = smoothstep(-0.10, 0.28, high), dusk = smoothstep(-0.24, 0.02, high)*(1.0 - smoothstep(0.06, 0.42, high));
	vec3 c = mix(mix(zenith, low, exp(-h*mix(6.0, 3.0, thick)))*mix(0.35, 1.0, thick), low*0.92, clamp(dust + 0.7*veil, 0.0, 1.0)*mix(0.55, 1.0, exp(-h*1.5)));
	c *= mix(0.010, 1.0, day)*mix(1.0, 0.62, dust);
	float near = max(dot(normalize(vec3(d.x, 0.0, d.z) + 1e-4), normalize(vec3(sun.x, 0.0, sun.z) + 1e-4)), 0.0);
	c = mix(c, low*0.34, dusk*0.5*exp(-h*3.0));
	c *= mix(vec3(1.0), sun_ink, 0.55);
	return c + dusk*dusk_c*sun_ink*(exp(-h*6.5)*pow(near, 3.0)*0.9 + exp(-h*3.0)*0.07)*mix(0.45, 1.0, thick);
}
void sky() {
	vec3 d = EYEDIR;
	float high = sun.y, up = smoothstep(-0.06, 0.02, high), ahead = max(dot(d, sun), 0.0);
	float some = step(0.001, thick);
	float dark = mix(1.0, (1.0 - smoothstep(-0.20, -0.02, high))*(1.0 - 0.85*max(dust, veil)), some);
	vec3 c = vec3(0.0);
	if (dark > 0.0 && d.y > -0.05) {
		vec3 s = around(d, pole, turned);
		c = stars(s, 42.0, 0.0016, 0.55, 9.0) + stars(s, 110.0, 0.0011, 0.45, 14.0);
		float band = exp(-pow(dot(s, normalize(vec3(0.5, 0.6, 0.35))), 2.0)*16.0);
		c += vec3(0.030, 0.034, 0.048)*band*smoothstep(0.35, 0.8, texture(noise, s.xz*0.7 + s.y).r + 0.3*texture(noise, s.zy*1.9).g);
		// No eye sees faint stars beside a bright ground.
		c *= dark*mix(mix(1.0, 0.16, smoothstep(0.0, 0.25, high)), smoothstep(-0.02, 0.16, d.y), some);
	}
	vec3 body = mix(vec3(0.0), air(d, high), some);
	vec4 g = great(d, sun);
	// Through air only what it has more light than the air itself still shows.
	float through = mix(1.0, 0.75*(1.0 - 0.9*max(dust, 0.9*veil)), some)*smoothstep(-0.01, 0.05, d.y);
	c = mix(c, g.rgb, g.a*through) + body*mix(1.0, 0.75, g.a*through*some);
	vec3 tint = mix(mix(vec3(1.0), dusk_c*1.3, some), vec3(1.0, 0.95, 0.88), smoothstep(0.0, 0.35, high))*sun_ink;
	c += tint*up*some*(pow(ahead, 9.0)*0.13 + pow(ahead, 90.0)*0.30)*mix(0.5, 1.0, thick)*(1.0 - 0.5*veil);
	float hidden = 0.0;
	if (d.y > 0.0 && cloud > 0.0) {
		vec2 p = d.xz/(d.y + 0.10), q = p*0.11 + wind*clock*0.00055, to = normalize(sun.xz + 1e-4)*0.035;
		float lump_ = texture(noise, q).r*0.55 + texture(noise, q*2.7 + 0.31).g*0.28 + texture(noise, q*7.3 - wind*clock*0.0009).b*0.17;
		float lit = texture(noise, q + to).r*0.55 + texture(noise, (q + to)*2.7 + 0.31).g*0.28 + texture(noise, (q + to)*7.3 - wind*clock*0.0009).b*0.17;
		float line = mix(0.72, 0.30, cloud); hidden = smoothstep(line, line + 0.20, lump_);
		float shade = clamp(0.62 + (lump_ - lit)*4.5, 0.0, 1.25)*mix(1.0, 0.55, smoothstep(line + 0.05, line + 0.38, lump_));
		vec3 lamp = mix(mix(dusk_c, vec3(1.0, 0.76, 0.58), smoothstep(-0.05, 0.12, high)), vec3(1.0, 0.98, 0.95), smoothstep(0.08, 0.40, high));
		vec3 white = cloud_c*lamp*shade*mix(0.012, 0.92, smoothstep(-0.14, 0.25, high))*mix(1.0, 0.45, wet) + air(vec3(0.0, 0.5, 0.0), high)*0.35;
		hidden *= smoothstep(0.0, 0.10, d.y)*0.94;
		c = mix(c, white + tint*up*pow(ahead, 14.0)*(1.0 - hidden)*1.4, hidden);
		c = mix(c, vec3(dot(c, vec3(0.3, 0.5, 0.2)))*cloud_c*mix(0.5, 0.72, smoothstep(-0.14, 0.25, high)), wet*0.75);
	}
	if (!AT_CUBEMAP_PASS) {
		float away = acos(clamp(dot(d, sun), -1.0, 1.0));
		c += tint*smoothstep(sun_r*1.05, sun_r*0.95, away)*16.0*(1.0 - hidden)*(1.0 - max(0.92*veil, 0.8*dust))*mix(1.0, up, some);
		if (some < 0.5) c += vec3(1.0, 0.94, 0.84)*sun_ink*(0.22*exp(-away/(sun_r*3.5)) + 0.03*exp(-away/(sun_r*16.0)));
	}
	if (d.y < 0.0) c = mix(c, some > 0.5 ? air(vec3(d.x, 0.0, d.z), high) : vec3(0.0), 1.0)*mix(1.0, 0.55, smoothstep(0.0, -0.3, d.y));
	COLOR = c;
}
"""

const GROUND := """
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D map : repeat_disable, filter_linear, hint_default_black;   // height, metres inland, how deep in a crack
uniform float map_m = 1280.0;
uniform vec3 dust_a = vec3(1.0);
uniform vec3 dust_b = vec3(1.0);
uniform vec3 rock_a = vec3(1.0);
uniform vec3 rock_b = vec3(1.0);
uniform vec3 crack_c = vec3(0.0);
uniform float crack_glow = 0.0;
uniform float plates = 0.0;      // dried or frozen into plates
uniform vec3 seam_c = vec3(1.0);
uniform float frost = 0.0;
uniform float wet = 0.0;
uniform float clock = 0.0;
vec4 land_at(vec2 p) { return textureLod(map, clamp(p/map_m + 0.5, vec2(0.002), vec2(0.998)), 0.0); }
vec2 h2(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3))))*43758.5453); }
// How far from the seam between two plates, in plates.
float seam(vec2 p) {
	vec2 i = floor(p), f = fract(p); float a = 8.0, b = 8.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) { vec2 g = vec2(float(x), float(y)); float d = length(g + 0.15 + 0.7*h2(i + g) - f); if (d < a) { b = a; a = d; } else if (d < b) b = d; }
	return b - a;
}
"""

const LAND := "shader_type spatial;\nrender_mode diffuse_burley;\n" + GROUND + """
uniform sampler2D rock_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sand_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sand_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dirt_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dirt_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool sea = false;
uniform float level = 0.0;        // where the water stands while a lake fills (docs/LAKES_MK1.md)
uniform float ripples = 0.0;
uniform vec2 ripple_way = vec2(1.0, 0.0);
uniform float gloss = 0.0;
uniform float thaw = 0.0;         // ice that melts: stains down the slopes, damp hollows (docs/WARMING_MK1.md)
uniform sampler2D life : repeat_disable, filter_linear, hint_default_black;   // crust, moss, grass, wood (docs/GROWING_MK1.md)
uniform float alive = 0.0;
varying vec3 at;
varying vec3 up;
void vertex() { at = VERTEX; up = NORMAL; }
float light_of(vec3 c) { return dot(c, vec3(0.35, 0.45, 0.2)); }
void fragment() {
	vec3 n = normalize(up); float far = length(VERTEX), steep = 1.0 - n.y;
	float inside = step(max(abs(at.x), abs(at.z)), map_m*0.497);
	vec4 m = land_at(at.xz); float inland = mix(400.0, m.g, inside), crack = m.b*inside;
	vec4 big = texture(noise, at.xz*0.0031), mid = texture(noise, at.xz*0.021), fine = texture(noise, at.xz*0.17);
	float close = 1.0 - smoothstep(30.0, 170.0, far);
	if (crack_glow > 0.0) crack = smoothstep(0.30, 0.55, crack + 0.55*(fine.g - 0.5) + 0.3*(mid.r - 0.5));
	vec3 w = pow(abs(n) + 1e-3, vec3(4.0)); w /= w.x + w.y + w.z;
	vec3 r = at*0.21;
	float one = light_of(texture(rock_c, r.zy).rgb*w.x + texture(rock_c, r.xz).rgb*w.y + texture(rock_c, r.xy).rgb*w.z);
	float two = light_of(texture(rock_c, at.zy*0.031).rgb*w.x + texture(rock_c, at.xz*0.031).rgb*w.y + texture(rock_c, at.xy*0.031).rgb*w.z);
	// Beds of stone, thick and thin, each with its own colour.
	float bed = texture(noise, vec2(at.y*0.022 + mid.r*0.05, 0.37)).g, thin = texture(noise, vec2(at.y*0.19 + mid.g*0.10, 0.71)).r;
	vec3 rock = mix(rock_a, rock_b, smoothstep(0.34, 0.64, bed))*mix(0.72, 1.18, smoothstep(0.35, 0.65, thin))*mix(one, two, 0.5);
	float grain = mix(light_of(texture(sand_c, at.xz*0.31).rgb), light_of(texture(dirt_c, at.xz*0.27).rgb), smoothstep(0.42, 0.62, mid.g + 0.3*(big.b - 0.5))*(1.0 - 0.8*ripples));
	vec3 c = mix(dust_a, dust_b, smoothstep(0.34, 0.66, big.r*0.6 + mid.b*0.4))*grain*mix(0.86, 1.12, fine.r);
	float bare = smoothstep(0.10, 0.26, steep + 0.13*(mid.g - 0.5)*(1.0 - 0.7*ripples) + 0.00012*max(0.0, at.y - 40.0));
	// Rubble gathers where a slope lets go of it.
	c = mix(c, mix(c, rock, 0.55), smoothstep(0.03, 0.12, steep)*(1.0 - ripples));
	c = mix(c, rock, bare);
	float line = 1.0;
	if (plates > 0.0 && far < 420.0) {
		vec2 bend = at.xz + 1.4*(texture(noise, at.xz*0.05).rg - 0.5);
		line = smoothstep(0.02, 0.10, seam(bend*0.42)); float wide = smoothstep(0.01, 0.05, seam(bend*0.085));
		line = mix(1.0, min(line, mix(0.5, 1.0, wide)), plates*(1.0 - bare)*(1.0 - smoothstep(140.0, 420.0, far)));
		c = mix(seam_c*grain, c, line);
	}
	c = mix(c, crack_c*mix(0.5, 1.2, fine.g), crack*(crack_glow > 0.0 ? 1.0 : 0.85));
	if (alive > 0.0 && max(abs(at.x), abs(at.z)) < 470.0) {
		// Nothing alive ends in a straight line: the edge wanders, and it closes in spots.
		vec4 v = texture(life, (at.xz + 15.0*(mid.rg - 0.5) + 5.0*(fine.rb - 0.5))/940.0 + 0.5);
		float spots = 0.55*mid.b + 0.45*fine.g, hold = smoothstep(0.42, 0.20, steep);
		float crust = hold*smoothstep(0.62, 0.40, spots + 0.55 - 0.85*v.r), moss = hold*smoothstep(0.60, 0.42, 0.6*mid.g + 0.4*fine.r + 0.50 - 0.80*v.g)*step(0.01, v.g), turf = hold*smoothstep(0.1, 0.7, v.b);
		crust *= step(0.01, v.r);
		vec3 skin = mix(vec3(0.060, 0.038, 0.034), vec3(0.105, 0.060, 0.040), fine.b)*mix(0.7, 1.25, fine.r);
		vec3 cushion = mix(vec3(0.028, 0.082, 0.056), vec3(0.060, 0.120, 0.050), mid.r)*mix(0.55, 1.35, fine.g);
		vec3 root = mix(vec3(0.085, 0.036, 0.040), vec3(0.060, 0.030, 0.048), mid.r)*mix(0.7, 1.2, fine.r);
		c = mix(c, skin, crust*0.90); c = mix(c, cushion, moss*0.92); c = mix(c, root, turf*0.60);
		c = mix(c, vec3(0.055, 0.034, 0.026)*mix(0.7, 1.3, fine.g), 0.6*hold*smoothstep(0.3, 0.9, v.a));
	}
	float damp = sea ? smoothstep(0.75, 0.18, at.y - level + 0.25*(mid.b - 0.5)) : 0.0; damp = max(damp, wet*0.65);
	if (thaw > 0.0) {
		float across = abs(n.x) > abs(n.z) ? at.z : at.x;
		float run = smoothstep(0.52, 0.60, texture(noise, vec2(across*0.019 + 0.02*mid.r, at.y*0.006)).r + 0.10*(fine.g - 0.5))*smoothstep(0.015, 0.06, steep)*(1.0 - smoothstep(160.0, 480.0, far));
		float pool = smoothstep(0.53, 0.62, big.b*0.65 + mid.r*0.35)*smoothstep(0.05, 0.01, steep);
		damp = max(damp, max(run, pool)*smoothstep(0.05, 0.50, thaw));
	}
	c *= mix(1.0, 0.50, damp);
	float lies = frost*smoothstep(0.46, 0.20, steep + 0.16*(mid.g - 0.5))*smoothstep(0.22, 0.60, frost*0.8 + 0.5*(mid.r - 0.35) + 0.25*(big.g - 0.5) + 0.0022*max(0.0, at.y - 20.0));
	c = mix(c, vec3(0.80, 0.84, 0.90)*mix(0.92, 1.04, fine.g), lies);
	ALBEDO = clamp(c, vec3(0.0), vec3(0.92));
	ROUGHNESS = mix(mix(mix(0.94, 0.42, gloss*(0.4 + 0.6*mid.r)), 0.32, damp), 0.62, lies); SPECULAR = mix(0.22, 0.5, max(damp, max(lies, gloss)));
	vec2 g = mix(texture(dirt_n, at.xz*0.27).xy, texture(sand_n, at.xz*0.31).xy, max(ripples, 0.4));
	g = mix(g, texture(rock_n, abs(n.x) > abs(n.z) ? r.zy : r.xy).xy, bare)*2.0 - 1.0;
	vec3 bent = n + vec3(g.x, 0.0, g.y)*mix(0.10, 0.65, close)*mix(1.0, 0.25, lies) + vec3(mid.r - 0.5, 0.0, mid.g - 0.5)*mix(0.10, 0.75, bare)*0.7;
	if (ripples > 0.0) {
		float f = dot(at.xz, ripple_way)*13.0 + 5.0*(texture(noise, at.xz*0.033).r - 0.5) + 2.2*(mid.b - 0.5);
		float s = sin(f + 0.5*sin(f)); bent += vec3(ripple_way.x, 0.0, ripple_way.y)*s*0.20*ripples*(1.0 - bare)*(1.0 - smoothstep(25.0, 90.0, far));
	}
	bent += vec3(0.0, (1.0 - line)*-0.3, 0.0);
	NORMAL = normalize((VIEW_MATRIX*vec4(normalize(bent), 0.0)).xyz);
	AO = mix(1.0, mix(0.55, 1.0, line), plates); AO_LIGHT_AFFECT = 0.3;
	if (crack_glow > 0.0) {
		float crust = smoothstep(0.40, 0.50, texture(noise, at.xz*0.11 + vec2(clock*0.0011, 0.0)).r*0.45 + texture(noise, at.xz*0.43 + vec2(clock*0.0011, 0.3)).b*0.55);
		EMISSION = vec3(1.0, 0.26, 0.035)*crack*crack*crack_glow*mix(1.1, 0.035, crust)*(0.9 + 0.1*sin(clock*0.7 + big.g*30.0));
	}
	if (at.y < level && sea) ALBEDO *= exp(-vec3(0.42, 0.055, 0.075)*(1.2*(level - at.y) + 0.8))*0.7;
}
"""

const STONE := "shader_type spatial;\n" + GROUND + """
uniform sampler2D rock_c : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D rock_n : repeat_enable, filter_linear_mipmap;
uniform float metal = 0.0;
uniform float scale = 0.45;
uniform float beds = 0.0;
uniform vec3 glow_c = vec3(0.0);
varying vec3 at;
varying vec3 way;
varying float own;
void vertex() { at = (MODEL_MATRIX*vec4(VERTEX, 1.0)).xyz; way = normalize((MODEL_MATRIX*vec4(NORMAL, 0.0)).xyz); own = INSTANCE_CUSTOM.x; }
void fragment() {
	vec3 n = normalize(way), w = pow(abs(n) + 1e-3, vec3(4.0)); w /= w.x + w.y + w.z;
	vec3 r = at*scale;
	float l = dot(texture(rock_c, r.zy).rgb*w.x + texture(rock_c, r.xz).rgb*w.y + texture(rock_c, r.xy).rgb*w.z, vec3(0.35, 0.45, 0.2));
	vec4 s = texture(noise, at.xz*0.23 + at.y*0.1);
	float bed = smoothstep(0.38, 0.60, texture(noise, vec2(at.y*0.31 + s.r*0.03, 0.2)).r);
	vec3 c = mix(rock_a, rock_b, mix(smoothstep(0.2, 0.8, own*0.7 + s.g*0.3), bed, beds))*l*mix(1.0, mix(0.7, 1.2, bed), beds);
	// What the wind left on top of it.
	c = mix(c, mix(dust_a, dust_b, s.b)*l, smoothstep(0.45, 0.85, n.y + 0.5*(s.r - 0.5))*0.75*(1.0 - metal));
	float lies = frost*smoothstep(0.30, 0.65, n.y + 0.4*(s.b - 0.5));
	float pit = smoothstep(0.58, 0.46, s.a);
	c = mix(c, mix(vec3(0.42, 0.39, 0.36), vec3(0.16, 0.09, 0.06), pit), metal);
	ALBEDO = mix(c*mix(1.0, 0.62, wet), vec3(0.80, 0.85, 0.92), lies);
	METALLIC = metal*(1.0 - 0.6*pit); ROUGHNESS = mix(mix(0.92, 0.45, wet), 0.34 + 0.4*pit, metal); SPECULAR = 0.3;
	vec2 g = (texture(rock_n, r.xz).xy*w.y + texture(rock_n, r.zy).xy*w.x + texture(rock_n, r.xy).xy*w.z)*2.0 - 1.0;
	NORMAL = normalize((VIEW_MATRIX*vec4(normalize(n + vec3(g.x, 0.0, g.y)*0.6), 0.0)).xyz);
	EMISSION = glow_c*smoothstep(0.50, 0.70, s.a);
}
"""

## Small stones that go along with the eye, so that the ground near by is never a picture of a ground.
const PEBBLES := "shader_type spatial;\nrender_mode skip_vertex_transform;\n" + GROUND + """
uniform vec3 eye = vec3(0.0);
uniform float span = 40.0;
uniform float share = 0.6;
uniform bool sea = false;
uniform float level = 0.0;        // where the water stands while a lake fills (docs/LAKES_MK1.md)
varying float own;
void vertex() {
	vec2 seat = INSTANCE_CUSTOM.xy*span, p = seat + span*floor((eye.xz - seat)/span + 0.5);
	vec2 cell = floor(p*0.37);
	own = fract(INSTANCE_CUSTOM.z + h2(cell).x);
	float size = (0.018 + 0.11*pow(own, 5.0))*(1.0 - smoothstep(0.75, 1.0, distance(p, eye.xz)/(span*0.5)));
	size *= step(h2(cell + 3.0).y*0.6 + 0.4*fract(own*9.7), share)*step(2.4, length(p));
	float a = INSTANCE_CUSTOM.w*6.2832; mat2 turn = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	vec3 v = VERTEX*vec3(1.0, 0.7, 1.0), n = NORMAL; v.xz = turn*v.xz; n.xz = turn*n.xz;
	vec4 m = land_at(p); if (m.b > 0.3) size = 0.0;
	vec2 fall = vec2(land_at(p + vec2(1.0, 0.0)).r - land_at(p - vec2(1.0, 0.0)).r, land_at(p + vec2(0.0, 1.0)).r - land_at(p - vec2(0.0, 1.0)).r)*0.5;
	size *= 1.0 - smoothstep(0.30, 0.45, length(fall));
	VERTEX = (VIEW_MATRIX*vec4(vec3(p.x, m.r, p.y) + v*size + vec3(0.0, -size*0.12, 0.0), 1.0)).xyz; NORMAL = normalize(mat3(VIEW_MATRIX)*n);
}
void fragment() { ALBEDO = mix(mix(rock_a, rock_b, fract(own*5.3)), dust_b, 0.45)*mix(0.15, 0.36, fract(own*17.0))*mix(1.0, 0.6, wet); ROUGHNESS = 0.9; SPECULAR = 0.25; }
"""

const CRYSTAL := """
shader_type spatial;
render_mode cull_back;
uniform vec3 tint = vec3(0.6, 0.85, 0.95);
uniform float shine = 0.10;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float edge = pow(1.0 - max(dot(normalize(NORMAL), normalize(VIEW)), 0.0), 2.5);
	float flaw = smoothstep(0.55, 0.95, sin(at.y*5.1 + sin(at.x*9.0)*1.3)*sin(at.z*7.3 + at.y*2.0));
	ALBEDO = mix(tint*0.55, vec3(0.95), 0.35*edge + 0.25*flaw);
	ROUGHNESS = 0.07 + 0.25*flaw; SPECULAR = 0.8; CLEARCOAT = 0.6; CLEARCOAT_ROUGHNESS = 0.05;
	BACKLIGHT = tint*0.7;
	EMISSION = tint*(shine*edge + 0.02);
}
"""

## Steam, or gas that freezes as it comes out: soft cards that face the eye and rise.
const STEAM := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform;
uniform float clock = 0.0;
uniform float tall = 9.0;
uniform float wide = 1.6;
uniform float speed = 0.16;
uniform vec3 colour = vec3(0.8);
uniform vec2 wind = vec2(0.0);
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying float age; varying float own;
void vertex() {
	own = INSTANCE_CUSTOM.x; age = fract(INSTANCE_CUSTOM.y + clock*speed*(0.8 + 0.4*own));
	float up = pow(age, 0.72)*tall;
	vec3 base = (MODEL_MATRIX*vec4(0.0, 0.0, 0.0, 1.0)).xyz + vec3((own - 0.5)*wide*0.5*(0.3 + age), up, (INSTANCE_CUSTOM.z - 0.5)*wide*0.5*(0.3 + age)) + vec3(wind.x, 0.0, wind.y)*age*age*tall*0.10;
	vec3 mid = (VIEW_MATRIX*vec4(base, 1.0)).xyz;
	VERTEX = mid + vec3(VERTEX.xy*wide*(0.75 + 1.7*age), 0.0); NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	vec2 q = UV - 0.5; float puff = texture(noise, UV*0.35 + vec2(own*3.1, own*1.7 - age*0.2)).r;
	ALBEDO = colour; ALPHA = smoothstep(0.5, 0.05, length(q) + 0.35*(puff - 0.45))*smoothstep(0.0, 0.08, age)*pow(1.0 - age, 1.4)*0.34;
}
"""

const SPACE := """
shader_type sky;
uniform vec3 sun = vec3(1.0, 0.0, 0.0);
uniform float sun_r = 0.012;
uniform vec3 sun_ink = vec3(1.0);
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
""" + Living.STARS + Living.LUMPS + GREAT + """
void sky() {
	vec3 d = EYEDIR;
	vec3 c = stars(d, 42.0, 0.0011, 0.55, 9.0) + stars(d, 110.0, 0.0008, 0.45, 14.0);
	float band = exp(-pow(dot(d, normalize(vec3(0.5, 0.6, 0.35))), 2.0)*16.0);
	c += vec3(0.020, 0.023, 0.033)*band*smoothstep(0.15, 1.2, texture(noise, d.xz*0.7 + d.y).r + 0.3*texture(noise, d.zy*1.9).g);
	vec4 g = great(d, sun); c = mix(c, g.rgb, g.a);
	float away = acos(clamp(dot(d, sun), -1.0, 1.0));
	c += vec3(1.0, 0.95, 0.86)*sun_ink*(smoothstep(sun_r, sun_r*0.9, away)*18.0 + 0.9*exp(-away/(sun_r*1.6)) + 0.05*exp(-away/(sun_r*12.0)));
	COLOR = c;
}
"""

const GLOBE := """
shader_type spatial;
render_mode unshaded, cull_back;
uniform vec3 sun = vec3(1.0, 0.0, 0.0);
uniform vec3 sun_ink = vec3(1.0);
uniform float turned = 0.0;
uniform float clock = 0.0;
uniform float own = 0.0;
uniform vec3 land_a = vec3(0.4);
uniform vec3 land_b = vec3(0.2);
uniform vec3 land_c = vec3(0.3);
uniform vec3 sea_c = vec3(0.01, 0.05, 0.08);
uniform float sea = 0.0;         // share of it that lies under water
uniform float pits = 0.0;
uniform float lines = 0.0;       // cracks that run round it
uniform vec3 line_c = vec3(0.4, 0.2, 0.1);
uniform float glow = 0.0;
uniform float caps = 1.2;        // from this sine of latitude on there is ice
uniform float air = 0.0;
uniform vec3 air_c = vec3(0.3, 0.5, 0.7);
uniform float veil = 0.0;        // haze that hides the ground
uniform float cloud = 0.0;
uniform vec4 grown_0 = vec4(0.0);
uniform vec4 grown_1 = vec4(0.0);
uniform vec4 grown_2 = vec4(0.0);
uniform vec3 bloomed = vec3(0.0); // how far round each place the sea is green
varying vec3 rest;
""" + Living.LUMPS + """
vec3 spun(vec3 v, float a) { return vec3(v.x*cos(a) - v.z*sin(a), v.y, v.x*sin(a) + v.z*cos(a)); }
float pit(vec3 p, float n) {
	// Bowls with bright rims; the nearest middle of the cells around.
	vec3 q = p*n, i = floor(q); float h = 0.0;
	for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) for (int z = -1; z <= 1; z++) {
		vec3 k = i + vec3(float(x), float(y), float(z)); float r = 0.16 + 0.34*pow(h3(k + 3.3), 2.0);
		float d = length(q - k - 0.25 - 0.5*vec3(h3(k), h3(k + 7.1), h3(k + 13.7)))/r;
		h += (d < 1.0 ? -0.9 + 1.25*d*d : 0.35*max(0.0, 1.0 - (d - 1.0)/0.55))*r*step(h3(k + 21.0), 0.55)*step(d, 1.55);
	}
	return h;
}
float high(vec3 g) { return 0.9*(lumps(g*2.1 + own, 6) - 0.48) + pits*(pit(g, 3.0) + 0.45*pit(g + 5.0, 8.0)); }
void vertex() { rest = normalize(VERTEX); }
// What a swarm has seen from close by (docs/SWARM_MK1.md): west to east, south to north.
uniform sampler2D chart : filter_linear, repeat_disable, hint_default_black;
uniform float charted = 0.0;
void fragment() {
	vec3 n = normalize(rest), g = spun(n, turned);
	float known = 0.0, edge = 0.0, mesh = 0.0;
	if (charted > 0.0) {
		vec2 at = vec2(atan(-g.z, g.x)/6.2831853 + 0.5, asin(clamp(g.y, -1.0, 1.0))/3.1415927 + 0.5);
		// Across the seam the last column meets the first.
		float last = at.x*48.0 - 0.5; vec2 in_row = vec2(clamp(at.x, 0.5/48.0, 1.0 - 0.5/48.0), at.y);
		float k = textureLod(chart, in_row, 0.0).r, w = last < 0.0 ? -last : max(last - 47.0, 0.0);
		k = mix(k, textureLod(chart, vec2(last < 0.0 ? 1.0 - 0.5/48.0 : 0.5/48.0, at.y), 0.0).r, 0.5*w*2.0*step(0.0001, w));
		k += 0.35*(lumps(g*9.0 + own, 3) - 0.48);
		known = smoothstep(0.38, 0.56, k); edge = smoothstep(0.30, 0.46, k)*smoothstep(0.66, 0.48, k);
		vec2 deg = at*vec2(360.0, 180.0), off = abs(fract(deg/15.0 + 0.5) - 0.5)*15.0;
		mesh = max(smoothstep(0.34, 0.10, off.y), smoothstep(0.34, 0.10, off.x*max(0.05, sqrt(1.0 - g.y*g.y)))*step(abs(g.y), 0.97));
	}
	vec3 seen = normalize((inverse(MODEL_MATRIX)*vec4((INV_VIEW_MATRIX*vec4(0.0,0.0,0.0,1.0)).xyz, 1.0)).xyz - rest);
	float up = dot(n, sun), h = high(g), rough = lumps(g*11.0 + own, 5) - 0.48;
	float side = high(g + spun(sun - n*up, turned)*0.022);
	float tone = lumps(g*1.5 + own*2.0 + 4.0, 5), spot = lumps(g*5.0 + own + 9.0, 4);
	vec3 c = mix(land_a, land_b, smoothstep(0.38, 0.56, tone)); c = mix(c, land_c, smoothstep(0.48, 0.62, spot)*0.7)*(1.0 + 0.9*rough);
	float level = (sea - 0.5)*0.62, wet = sea > 0.0 ? smoothstep(0.004, -0.004, h - level) : 0.0;
	c *= clamp(1.0 - 9.0*(side - h)*(1.0 - wet), 0.30, 1.9);
	vec4 grown[3] = {grown_0, grown_1, grown_2};
	for (int k = 0; k < 3; k++) if (grown[k].w > 0.0) c = mix(c, mix(vec3(0.16, 0.045, 0.075), vec3(0.05, 0.13, 0.08), smoothstep(0.4, 0.6, spot)), smoothstep(grown[k].w, grown[k].w*0.45, length(n - grown[k].xyz) + grown[k].w*1.6*(rough + 0.5*(spot - 0.47)))*0.9);
	vec3 warp = g + 0.10*vec3(lump(g*4.0), lump(g*4.0 + 5.0), lump(g*4.0 + 9.0));
	float a = abs(lumps(warp*2.3 + own*3.0, 4) - 0.47), b = abs(lumps(warp*4.7 - own, 3) - 0.44), web = lines*max(smoothstep(0.013, 0.003, a), 0.6*smoothstep(0.010, 0.002, b));
	c = mix(c, line_c, web*0.8);
	c = mix(c, mix(sea_c*3.5, sea_c, smoothstep(0.0, -0.06, h - level)), wet);
	for (int k = 0; k < 3; k++) if (bloomed[k] > 0.0) c = mix(c, vec3(0.035, 0.20, 0.085), wet*0.85*smoothstep(bloomed[k], bloomed[k]*0.4, length(n - grown[k].xyz) + bloomed[k]*1.2*(rough + 0.6*(spot - 0.47))));
	float ice = smoothstep(caps - 0.05, caps + 0.04, abs(n.y) + 0.14*(spot - 0.47)); c = mix(c, vec3(0.80, 0.84, 0.88)*(1.0 + 0.5*rough), ice);
	vec3 sunny = mix(mix(vec3(1.0), air_c*1.2 + 0.25, air), vec3(1.0, 0.98, 0.95), smoothstep(-0.02, 0.32, up))*sun_ink;
	vec3 light = sunny*(1.55*pow(max(up, 0.0), 0.8) + 0.05*air*smoothstep(-0.12, 0.2, up));
	vec3 half_way = normalize(seen + sun); float gleam = pow(max(dot(n, half_way), 0.0), 300.0)*0.5 + pow(max(dot(n, half_way), 0.0), 36.0)*0.04;
	vec3 col = c*light + sunny*gleam*wet*(1.0 - ice)*max(up, 0.0);
	col += vec3(1.0, 0.25, 0.04)*web*glow*(0.25 + 0.75*smoothstep(0.1, -0.1, up));
	if (cloud > 0.0) {
		vec3 w = spun(g, 0.25*sin(n.y*9.0) + 0.16*sin(clock*0.0006 + n.y*4.0)), q = w*vec3(3.4, 6.6, 3.4); q += 1.3*vec3(lump(w*3.0 + 5.0), lump(w*3.0 + 11.0), lump(w*3.0 + 1.0));
		float l = lumps(q + own, 6), over = lumps(q + own + spun(sun, turned)*0.10, 4), thick = smoothstep(0.66 - 0.2*cloud, 0.80 - 0.2*cloud, l + 0.03*cos(n.y*9.5));
		col *= 1.0 - 0.4*cloud*smoothstep(0.52, 0.68, over); col = mix(col, vec3(0.88)*light*clamp(1.0 - 2.6*(over - l), 0.55, 1.15), thick*0.9*(1.0 - 0.7*known));
	}
	float band = 0.94 + 0.06*sin(n.y*17.0 + 2.0*lump(g*3.0));
	col = mix(col, air_c*light*band, veil*(1.0 - 0.72*known));
	if (charted > 0.0) {
		// On the night side the map itself still shows, in lines of height.
		float night = smoothstep(0.12, -0.12, up), rise = fract(h*9.0), line = smoothstep(0.10, 0.02, min(rise, 1.0 - rise));
		col *= mix(0.62, 1.0, known);
		col += charted*vec3(0.30, 0.62, 0.85)*(known*(0.055*mesh + night*(0.018 + 0.10*line)) + 0.16*edge);
	}
	float rim = 1.0 - max(dot(n, seen), 0.0);
	col = mix(col, air_c*mix(vec3(1.0), sun_ink, 0.55)*smoothstep(-0.16, 0.25, up)*(0.75 + 0.5*max(up, 0.0)), air*clamp(0.05 + 0.80*pow(rim, 2.6), 0.0, 0.92)*smoothstep(-0.2, 0.05, up));
	ALBEDO = col;
}
"""

const RIM := """
shader_type spatial;
render_mode unshaded, cull_front, blend_add, depth_draw_never;
uniform vec3 sun = vec3(1.0, 0.0, 0.0);
uniform float across = 1.06;
uniform float air = 1.0;
uniform vec3 air_c = vec3(0.3, 0.5, 0.7);
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	vec3 eye = (inverse(MODEL_MATRIX)*vec4((INV_VIEW_MATRIX*vec4(0.0,0.0,0.0,1.0)).xyz, 1.0)).xyz, ray = normalize(at - eye);
	vec3 near = eye - ray*dot(eye, ray); float b = length(near), h = max(b - 1.0, 0.0)/(across - 1.0), up = dot(near/max(b, 0.001), sun);
	ALBEDO = air_c*air*exp(-h*4.6)*(1.0 - smoothstep(0.80, 1.0, h))*smoothstep(-0.24, 0.16, up)*0.95;
}
"""
