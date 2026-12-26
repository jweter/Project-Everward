extends Control
## The picture that came with a letter (docs/FAR_FAMILY_MK1.md), as far as it has come in: a line at
## a time from the top. It is drawn once from the place and from whose eye it is, never from a file.
## Whoever was given the better eye sends the second look in warmth.
const WIDE := Vector2i(960, 540)
const SCENE := """
shader_type canvas_item;
uniform int place = 0;
uniform bool near = false;      // the second, closer look
uniform bool heat = false;      // through the eye for warmth
const vec3 SUN = vec3(-0.66, 0.42, 0.24);
float hash(vec3 p) { p = fract(p*vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y)*p.z); }
float noise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f*f*(3.0 - 2.0*f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}
float fbm(vec3 p) { float s = 0.0, a = 0.5; for (int i = 0; i < 6; i++) { s += a*noise(p); p = p*2.03 + 17.1; a *= 0.5; } return s; }
vec3 stars(vec3 rd) {
	vec3 c = vec3(0.0);
	for (int k = 0; k < 2; k++) {
		vec3 q = rd*(k == 0 ? 150.0 : 290.0);
		vec3 cell = floor(q);
		float h = hash(cell + float(k)*71.0);
		if (h > 0.985) {
			float d = length(fract(q) - 0.5);
			c += mix(vec3(1.0, 0.82, 0.66), vec3(0.72, 0.84, 1.0), hash(cell + 9.0))*smoothstep(0.42, 0.0, d)*pow((h - 0.985)/0.015, 3.0)*(k == 0 ? 1.4 : 0.7);
		}
	}
	return c;
}
// Craters of one size: the rim up, the floor down.
float craters(vec3 p, float n) {
	vec3 q = p*n; vec3 i = floor(q); float s = 0.0;
	for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) for (int z = -1; z <= 1; z++) {
		vec3 c = i + vec3(float(x), float(y), float(z));
		float h = hash(c + 3.7);
		if (h < 0.45) continue;
		vec3 at = c + 0.5 + 0.7*(vec3(h, hash(c + 1.3), hash(c + 5.1)) - 0.5);
		float r = 0.18 + 0.26*hash(c + 8.8);
		float d = length(q - at)/r;
		s += (smoothstep(0.75, 1.0, d)*smoothstep(1.45, 1.0, d)*0.55 - smoothstep(1.0, 0.35, d)*0.7)*r;
	}
	return s/n;
}
float height(vec3 n) {
	if (place == 0) return 0.10*fbm(n*2.6) + 0.09*exp(-pow(n.y*7.0, 2.0)) + 0.30*craters(n, 3.0);
	if (place == 1) {
		float wave = n.y*0.9 + n.x*0.34 + 0.10*fbm(n*2.0);
		float groove = pow(abs(sin(wave*26.0)), 0.6);
		return 0.13*fbm(n*1.7) + 0.022*groove*smoothstep(0.25, 0.6, fbm(n*2.4 + 4.0) + 0.12) + 0.42*craters(n, 2.6) + 0.35*craters(n, 6.5);
	}
	if (place == 2) return 0.014*fbm(n*5.0) + 0.06*craters(n + 0.3, 4.0)*smoothstep(-0.25, 0.5, n.y);
	if (place == 3) return 0.030*fbm(n*4.0);
	return 0.05*fbm(n*3.0) + 0.45*craters(n, 3.0) + 0.4*craters(n, 8.0);
}
float cracks(vec3 n) {
	float w = 0.05*fbm(n*9.0);
	float s = 0.0;
	for (int i = 0; i < 4; i++) s = max(s, smoothstep(0.020, 0.0, abs(n.x + 0.32*n.z + w - 0.21*float(i) + 0.30))*smoothstep(0.75, 0.25, abs(n.z - 0.25*n.x)));
	return s*smoothstep(-0.55, -0.80, n.y);
}
float lava(vec3 n) {
	float a = abs(fbm(n*3.6) - 0.49);
	float web = smoothstep(0.022, 0.0, a)*0.8;
	float lakes = smoothstep(0.63, 0.67, fbm(n*2.2 + 8.0));
	float skin = smoothstep(0.045, 0.0, abs(fbm(n*15.0) - 0.48));
	return max(web, lakes*(0.25 + 0.95*skin));
}
vec3 warmth(float t) {
	return mix(mix(vec3(0.012, 0.010, 0.050), vec3(0.34, 0.05, 0.42), smoothstep(0.0, 0.35, t)), mix(vec3(0.95, 0.38, 0.12), vec3(1.0, 0.96, 0.78), smoothstep(0.65, 1.0, t)), smoothstep(0.28, 0.72, t));
}
bool globe(vec3 ro, vec3 rd, vec3 c, float r, out float t) {
	vec3 o = ro - c; float b = dot(o, rd); float h = b*b - dot(o, o) + r*r;
	t = -b - sqrt(max(h, 0.0));
	return h > 0.0 && t > 0.0;
}
// The ground by marching, so that the edge is as rough as the rest.
bool march(vec3 ro, vec3 rd, vec3 c, float r, out vec3 n) {
	float t;
	if (!globe(ro, rd, c, r*1.16, t)) return false;
	for (int i = 0; i < 90; i++) {
		vec3 p = (ro + rd*t - c)/r; float l = length(p);
		if (l > 1.17) return false;
		float d = l - 1.0 - height(p/l) + 0.04;
		if (d < 0.0012) { n = p/l; return true; }
		t += d*r*0.55;
	}
	return false;
}
vec3 slope(vec3 n, float bump) {
	vec3 a = normalize(cross(n, vec3(0.3, 1.0, 0.2))); vec3 b = cross(n, a);
	float e = 0.004; float h = height(n);
	return normalize(n - bump*(a*(height(normalize(n + a*e)) - h) + b*(height(normalize(n + b*e)) - h))/e);
}
vec3 ring(vec3 ro, vec3 rd, vec3 c, float stop_at) {
	vec3 up = normalize(near ? vec3(0.10, 1.0, 0.16) : vec3(0.16, 1.0, 0.05));
	float t = dot(c - ro, up)/dot(rd, up);
	if (t < 0.0 || t > stop_at) return vec3(0.0);
	vec3 p = ro + rd*t - c;
	float r = near ? p.x*0.62 + p.z*0.78 : p.z*0.97 + p.x*0.24;      // so wide that its lines are straight here
	float edge = near ? 2.6 : -0.9;
	if (r > edge) return vec3(0.0);
	float d = edge - r;
	float lines = 0.35 + 0.65*noise(vec3(d*9.0, 1.0, 2.0))*noise(vec3(d*31.0, 5.0, 1.0)) + 0.35*noise(vec3(d*90.0, 3.0, 3.0));
	float gap = near ? smoothstep(0.24, 0.28, abs(d - 1.9 - 0.06*sin((p.x*0.78 - p.z*0.62)*3.1)*exp(-0.16*abs(p.x*0.78 - p.z*0.62 - 1.0)))) : smoothstep(0.05, 0.07, abs(d - 0.95));
	float grain = 0.8 + 0.4*noise(p*60.0);
	float fade = exp(-0.012*max(t - 5.0, 0.0));
	float shadow = smoothstep(0.55, 0.75, length(cross(p, normalize(SUN))));
	return vec3(0.86, 0.80, 0.70)*lines*gap*grain*fade*mix(0.12, 0.85, shadow)*smoothstep(0.0, 0.05, d);
}
void fragment() {
	vec2 q = (UV - 0.5)*vec2(16.0/9.0, -1.0)*2.0;
	vec3 sun = normalize(SUN);
	vec3 ro = vec3(0.0);
	vec3 rd = normalize(vec3(q, -2.3));
	vec3 col = stars(rd);
	vec3 c = vec3(0.0); float r = 1.0; vec3 n;
	if (place == 0) {
		c = near ? vec3(1.5, 0.95, -5.6) : vec3(0.70, 0.42, -5.2); r = near ? 0.62 : 1.12;
		bool hit = march(ro, rd, c, r, n);
		vec3 under = vec3(0.0, near ? -1.25 : -0.30, -5.2);
		vec3 lit = ring(ro, rd, under, hit ? length(c) : 1e6);
		col = heat ? warmth(0.05 + 0.42*length(lit)) : col*(1.0 - min(1.0, length(lit)*1.5)) + lit;
		if (hit) {
			vec3 s = slope(n, 0.8); float day = max(dot(s, sun), 0.0);
			float snow = exp(-pow(n.y*5.0, 2.0));
			col = heat ? warmth(0.25 + 0.5*day) : mix(vec3(0.46, 0.41, 0.36), vec3(0.88, 0.86, 0.82), 0.25 + 0.7*snow)*(day*1.25 + 0.05*max(-s.y, 0.0) + 0.006);
		}
	} else if (place == 1) {
		c = near ? vec3(0.55, -0.80, -3.0) : vec3(0.25, -0.05, -4.6); r = near ? 1.45 : 1.45;
		if (march(ro, rd, c, r, n)) {
			vec3 s = slope(n, 0.9); float day = max(dot(s, sun), 0.0);
			vec3 rock = mix(vec3(0.27, 0.235, 0.21), vec3(0.47, 0.41, 0.35), fbm(n*7.0));
			float wave = n.y*0.9 + n.x*0.34 + 0.10*fbm(n*2.0);
			float floor_ = smoothstep(0.35, 0.0, abs(sin(wave*26.0)))*smoothstep(0.52, 0.66, fbm(n*5.0 + 2.0));
			col = rock*(day*1.45 + 0.006);
			if (near) col = mix(col, vec3(0.30, 0.17, 0.09)*day + vec3(0.004), floor_);
			if (heat) col = warmth(0.10 + 0.42*day + 0.75*floor_);
		} else if (heat) col = warmth(0.0);
	} else if (place == 2) {
		c = near ? vec3(0.1, 1.35, -3.6) : vec3(0.15, 0.42, -5.6); r = near ? 1.75 : 1.40;
		vec3 light = normalize(vec3(-0.90, 0.34, -0.10));
		bool hit = march(ro, rd, c, r, n);
		if (hit) {
			vec3 m = n; m.z = -m.z*0.4 + 0.2;
			vec3 s = slope(n, 0.8); float day = max(dot(s, light), 0.0);
			float stripe = cracks(normalize(vec3(n.x, n.y - 0.1, n.z - 0.2)));
			col = vec3(0.90, 0.94, 0.98)*(day*1.05 + 0.020) + vec3(0.03, 0.045, 0.065)*(0.6 + 0.4*n.y);
			col = mix(col, vec3(0.35, 0.62, 0.72)*(day*0.8 + 0.06), stripe*0.8);
			if (heat) col = warmth(0.04 + 0.22*day + 0.95*stripe);
		} else if (heat) col = warmth(0.0);
		// The jets: thin at the root and wide above it, lit from behind.
		float fan = 0.0;
		for (int i = 0; i < 7; i++) {
			float k = float(i);
			vec3 root = c + r*0.985*normalize(vec3(-0.34 + 0.11*k + 0.05*sin(k*7.0), -1.0, 0.10*sin(k*3.1)));
			vec3 dir = normalize(vec3(-0.44 + 0.145*k + 0.10*sin(k*5.0), -1.0, 0.0));
			vec2 a = root.xy/(-root.z)*2.3; vec2 d2 = normalize(dir.xy);
			vec2 w = q - a; float up = dot(w, d2); float off = abs(dot(w, vec2(-d2.y, d2.x)));
			float wide = 0.010 + (0.09 + 0.16*hash(vec3(k, 7.0, 1.0)))*max(up, 0.0);
			float reach = (near ? 1.7 : 1.1)*(0.45 + 0.9*hash(vec3(k, 2.0, 4.0)));
			fan += smoothstep(0.0, 0.02, up)*exp(-pow(off/wide, 2.0)*1.6)*exp(-up/reach*2.4)*(0.6 + 0.7*fbm(vec3(w*vec2(7.0, 3.0), k)))*(0.02/(wide + 0.02) + 0.22);
		}
		if (!hit || n.y < -0.86) col += (heat ? vec3(0.95, 0.45, 0.20) : vec3(0.72, 0.84, 1.0))*fan*1.5;
	} else if (place == 3) {
		c = near ? vec3(-0.45, -1.15, -3.0) : vec3(-0.2, -0.05, -4.5); r = near ? 1.65 : 1.45;
		vec3 light = normalize(vec3(-0.86, 0.36, 0.22));
		if (march(ro, rd, c, r, n)) {
			vec3 s = slope(n, 1.3); float day = max(dot(s, light), 0.0);
			float glow = lava(n);
			vec3 crust = mix(vec3(0.16, 0.12, 0.09), vec3(0.72, 0.56, 0.24), smoothstep(0.42, 0.66, fbm(n*3.0 + 3.0)));
			float frost = smoothstep(0.48, 0.60, fbm(n*4.5 + 11.0))*smoothstep(0.35, -0.2, dot(n, light));
			col = crust*day*1.15 + mix(vec3(0.010, 0.008, 0.010), vec3(0.050, 0.060, 0.075), frost);
			col += (vec3(2.4, 0.62, 0.09)*glow + vec3(1.2, 0.9, 0.4)*pow(glow, 5.0))*(1.0 - 0.45*day);
			if (heat) col = warmth(0.10 + 0.20*day + 0.9*glow);
		} else if (heat) col = warmth(0.0);
		else {
			float past = length(cross(rd, c))/r - 1.0;      // how far over the edge
			col += vec3(0.60, 0.24, 0.08)*0.22*exp(-max(past, 0.0)*26.0);
		}
	} else {
		// From the ground of the last one, with the sun small and low, and the light.
		vec2 here = near ? vec2(0.0, 0.18) : vec2(0.62, 0.52);
		vec2 low = vec2(-1.15, -0.06);
		if (!near) col += vec3(1.0, 0.95, 0.85)*(0.0009/pow(length(q - low), 2.0) + 0.05*exp(-length(q - low)*2.2)*0.6);
		float off = length(q - here);
		float size = near ? 0.0 : 0.013;
		if (near) {
			// The same light twice, months between: it is not the same blue.
			vec2 l = q - vec2(-0.72, 0.10); vec2 m = q - vec2(0.72, 0.10);
			float a = length(l), b = length(m);
			col *= 0.35;
			col += vec3(0.20, 0.46, 1.0)*(smoothstep(0.23, 0.17, a) + 0.030/(a*a + 0.04));
			col += vec3(0.28, 0.66, 0.82)*(smoothstep(0.23, 0.17, b) + 0.030/(b*b + 0.04));
			col += vec3(0.5)*smoothstep(0.004, 0.0, abs(q.x))*step(abs(q.y), 0.8)*0.3;
		} else {
			col += vec3(0.30, 0.58, 1.0)*(1.6*smoothstep(size, size*0.4, off) + 0.0011/(off*off + 0.0006) + 0.010/(off + 0.05));
			float hill = -0.36 + 0.42*(fbm(vec3(q.x*1.5, 3.0, 1.0)) - 0.5) + 0.05*fbm(vec3(q.x*11.0, 9.0, 2.0));
			if (q.y < hill) {
				float deep = (hill - q.y);
				vec3 g = vec3(q.x/(0.35 + deep), 0.0, 1.0/(0.35 + deep));
				float bump = fbm(g*5.0) - fbm(g*5.0 + vec3(0.12, 0.0, 0.03));
				col = vec3(0.17, 0.155, 0.145)*(0.10 + max(0.0, 0.32 + 5.0*bump)*0.62)*(0.35 + 0.65*smoothstep(1.8, -1.4, q.x)) + vec3(0.02, 0.04, 0.07)*0.20;
				col += vec3(0.75, 0.65, 0.55)*0.30*smoothstep(0.022, 0.0, deep)*smoothstep(1.2, -1.0, q.x);
			}
		}
	}
	col = 1.0 - exp(-col*(heat && near ? 1.35 : 2.1));
	COLOR = vec4(pow(col, vec3(0.88)), 1.0);
}
"""
## What the dish has so far: whole lines, the last of them still in pieces, and nothing below it.
const ARRIVING := """
shader_type canvas_item;
uniform float share = 1.0;
uniform float lines = 270.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)))*43758.5453); }
void fragment() {
	float line = floor(UV.y*lines);
	float have = share*lines;
	vec3 c = texture(TEXTURE, UV).rgb;
	float g = hash(vec2(floor(UV.x*480.0), line));
	c += (g - 0.5)*0.030;
	c *= 1.0 - 0.22*pow(length(UV - 0.5)*1.25, 3.0);
	if (share < 1.0) {
		if (line >= have) c = vec3(0.030, 0.040, 0.050) + 0.012*step(0.5, fract(UV.y*lines*0.5));
		if (line > have - 1.0 && line <= have) c = mix(c, vec3(0.91, 0.66, 0.37), step(UV.x, fract(have))*0.8);
	}
	COLOR = vec4(c, 1.0);
}
"""
var drawn: SubViewport
var scene: ColorRect
var look: ShaderMaterial
var screen: TextureRect
var frame: ShaderMaterial
var shows := ""                 # what is drawn now: place, look and eye

func _init() -> void:
	name = "FarPicture"
	custom_minimum_size = Vector2(560, 315)
	drawn = SubViewport.new()
	drawn.size = WIDE
	drawn.render_target_update_mode = SubViewport.UPDATE_DISABLED
	drawn.disable_3d = true
	add_child(drawn)
	scene = ColorRect.new()
	scene.size = Vector2(WIDE)
	look = ShaderMaterial.new()
	look.shader = Shader.new()
	look.shader.code = SCENE
	scene.material = look
	drawn.add_child(scene)
	screen = TextureRect.new()
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame = ShaderMaterial.new()
	frame.shader = Shader.new()
	frame.shader.code = ARRIVING
	screen.material = frame
	add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _ready() -> void:
	screen.texture = drawn.get_texture()

## place: 0 to 4; near: the closer look; heat: from an eye for warmth; share: how much has come in.
func show_place(place: int, near: bool, heat: bool, share: float) -> void:
	var now := "%d %s %s" % [place, near, heat]
	if now != shows:
		shows = now
		look.set_shader_parameter("place", place)
		look.set_shader_parameter("near", near)
		look.set_shader_parameter("heat", heat and near)
		drawn.render_target_update_mode = SubViewport.UPDATE_ONCE
	frame.set_shader_parameter("share", share)
