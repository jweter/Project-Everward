extends RefCounted
## Presentation of the optical feed resolution (Optical Lens Mk I, slice 2)
## and colour (Colour Filter Wheel Mk I, slice 2). The native simulation owns
## the installed lens resolution and filter bands; this only turns them into a
## render size, shader settings and a status label. The detector is monochrome:
## colour comes from one exposure per filter, so it is only valid while the
## probe is stationary.

const BASELINE := Vector2i(160, 90)

## Render size for the feed: the measured horizontal resolution at 16:9.
## Anything missing, non-finite or below the old optic falls back to 160 x 90.
## The scan mirror (docs/SCAN_MIRROR_MK1.md) raises it; a moving probe has time
## for only half the mirror's steps.
static func feed_size(lens: Dictionary, moving: bool = false) -> Vector2i:
	if not bool(lens.get("installed", false)):
		return BASELINE
	var px: Variant = lens.get("moving_px" if moving else "feed_px", lens.get("resolution_px"))
	if not (px is float or px is int) or not is_finite(float(px)) or float(px) < BASELINE.x:
		return BASELINE
	var w := int(round(float(px)))
	return Vector2i(w, int(round(w * 9.0 / 16.0)))

const BANDS := ["red", "green", "blue"]
const MAX_SELECTIVITY := 0.60

## Shader settings from native filter data. mask has 1.0 for each installed
## band (red, green, blue); saturation follows the mean measured selectivity.
## No filters, unknown data or a moving probe give the monochrome feed.
## With all three filters, the scan mirror takes the three exposures inside one
## sweep, so colour holds while moving.
static func colour_mode(filters: Dictionary, moving: bool, mirror: int = 0) -> Dictionary:
	var mask := Vector3.ZERO
	var count := 0
	var total := 0.0
	var installed: Array = filters.get("bands", []) if filters.get("bands") is Array else []
	var sel: Dictionary = filters.get("selectivity", {}) if filters.get("selectivity") is Dictionary else {}
	for i in BANDS.size():
		var band: String = BANDS[i]
		var s: Variant = sel.get(band)
		if band in installed and (s is float or s is int) and is_finite(float(s)) and float(s) > 0.0:
			mask[i] = 1.0
			count += 1
			total += clampf(float(s), 0.0, MAX_SELECTIVITY)
	var saturation := 0.0 if count == 0 else 0.45 + 0.55 * (total / count) / MAX_SELECTIVITY
	var mode := "mono" if count == 0 else ("two-tone" if count == 1 else ("estimated" if count == 2 else "true"))
	var steady := not moving or (mirror > 0 and count == 3)
	return {"mask":mask,"bands":count,"saturation":saturation,"mode":mode,"active":count > 0 and steady,"moving":count > 0 and not steady}

## Why the colours go while the probe drives.
const MOVING_NOTE := "Grey while moving: the eye takes one picture for each colour, and they only fit together when it stands still."

static func colour_suffix(colour: Dictionary) -> String:
	match String(colour.get("mode", "mono")):
		"mono":
			return "MONOCHROME"
	var letters := ""
	for i in BANDS.size():
		if colour["mask"][i] > 0.0:
			letters += String(BANDS[i]).substr(0, 1).to_upper()
	if bool(colour.get("moving", false)):
		return "FILTERS %s // MONOCHROME WHILE MOVING" % letters
	return "FILTERS %s // %s" % [letters, {"two-tone":"TWO-TONE","estimated":"COLOUR (GREEN ESTIMATED)","true":"COLOUR"}[colour["mode"]]]

static func phase_label(lens: Dictionary, colour: Dictionary = {}, moving: bool = false) -> String:
	var size := feed_size(lens, moving)
	var optic: String = "FIRST EYE" if size == BASELINE else ["LENS MK I", "SCAN MIRROR", "FINE SCAN"][clampi(int(lens.get("mirror", 0)), 0, 2)]
	return "%s // %d x %d %s" % [optic, size.x, size.y, colour_suffix(colour) if not colour.is_empty() else "MONOCHROME"]

## One-time notice when the installed filter count changes; empty otherwise.
static func colour_notice(before_bands: int, colour: Dictionary) -> String:
	var after := int(colour.get("bands", 0))
	if after <= before_bands:
		return ""
	match String(colour["mode"]):
		"two-tone":
			return "Colour filter mounted. Standing still, the feed now shows one colour band against grey; drive and it falls back to monochrome."
		"estimated":
			return "Second colour filter mounted. Standing still, the feed now shows colour; green is estimated until a green filter is earned."
	return "Third colour filter mounted. Standing still, the feed now shows measured red, green and blue."

## The canvas shader: luminance, then each installed band's own channel;
## with two bands the third is estimated from luminance.
const SHADER := """shader_type canvas_item;
uniform vec3 band_mask = vec3(0.0);
uniform float saturation = 0.0;
// Tone of the finished picture: deeper shadows, a held sky, a little lens falloff.
uniform float grade = 0.0;
// As the light goes the eye holds each exposure longer: brighter, and after dark, grainy.
uniform float exposure = 1.0;
uniform float night = 0.0;
// 1 while the eye is too coarse to fill the screen: its pictures are then drawn the way
// a recording is put back together, as smooth light instead of as tiles.
uniform float coarse = 0.0;
// Damage in the first eye: rows that drop out, a cracked corner, a slow read-out.
uniform float hurt = 0.0;
// Shafts of sunlight: where the sun stands in the picture, how strong they are, and how
// many looks towards it each point takes (0: none). Whatever stands before the bright sky cuts them.
uniform vec2 sun_at = vec2(0.5);
uniform vec3 sun_tint = vec3(1.0, 0.80, 0.56);
uniform float shafts = 0.0;
uniform int shaft_steps = 0;
uniform float shaft_from = 0.52;   // only what is brighter than this throws a shaft
float speck(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 look = UV;
	vec2 cells = 1.0 / TEXTURE_PIXEL_SIZE;
	float slip = 0.0;
	if (hurt > 0.0) {
		// Now and then a band of rows is read a moment late and slides aside.
		float beat = floor(TIME * 5.0);
		float band = floor(UV.y * 18.0);
		slip = step(0.972, speck(vec2(band, beat))) * hurt;
		look.x += slip * (speck(vec2(beat, band + 3.0)) - 0.5) * 0.035;
	}
	vec3 c;
	if (coarse > 0.5) {
		// Catmull-Rom in nine bilinear reads: as sharp as the samples allow, with no steps.
		vec2 texel = TEXTURE_PIXEL_SIZE;
		vec2 at = look / texel;
		vec2 mid = floor(at - 0.5) + 0.5;
		vec2 f = at - mid;
		vec2 w0 = f * (-0.5 + f * (1.0 - 0.5 * f));
		vec2 w1 = 1.0 + f * f * (-2.5 + 1.5 * f);
		vec2 w2 = f * (0.5 + f * (2.0 - 1.5 * f));
		vec2 w3 = f * f * (-0.5 + 0.5 * f);
		vec2 w12 = w1 + w2;
		vec2 p0 = (mid - 1.0) * texel; vec2 p3 = (mid + 2.0) * texel; vec2 p12 = (mid + w2 / w12) * texel;
		vec3 sum = texture(TEXTURE, vec2(p12.x, p0.y)).rgb * w12.x * w0.y;
		sum += (texture(TEXTURE, vec2(p0.x, p12.y)).rgb * w0.x + texture(TEXTURE, p12).rgb * w12.x + texture(TEXTURE, vec2(p3.x, p12.y)).rgb * w3.x) * w12.y;
		sum += texture(TEXTURE, vec2(p12.x, p3.y)).rgb * w12.x * w3.y;
		float w = w12.x * w0.y + (w0.x + w12.x + w3.x) * w12.y + w12.x * w3.y;
		c = max(sum / w, vec3(0.0));
	} else {
		c = texture(TEXTURE, look).rgb;
	}
	if (shafts > 0.001 && shaft_steps > 0) {
		vec2 way = sun_at - look;
		float near = smoothstep(1.15, 0.0, length(way * vec2(1.78, 1.0)));
		vec2 stride = way * 0.92 / float(shaft_steps);
		vec2 q = look + stride * speck(look * cells + fract(TIME) * 7.0);
		float light = 0.0;
		float left = 1.0;
		for (int i = 0; i < shaft_steps; i++) {
			// Past the edge of the picture nobody knows what stands there: count none of it.
			float inside = step(0.0, q.x) * step(q.x, 1.0) * step(0.0, q.y) * step(q.y, 1.0);
			float seen = dot(textureLod(TEXTURE, q, 0.0).rgb, vec3(0.2126, 0.7152, 0.0722));
			light += smoothstep(shaft_from, shaft_from + 0.40, seen) * left * inside;
			left *= 0.955;
			q += stride;
		}
		c += sun_tint * (light / float(shaft_steps)) * shafts * near * (vec3(1.0) - min(c, vec3(1.0)) * 0.8);
	}
	float y = dot(c, vec3(0.2126, 0.7152, 0.0722));
	vec3 out_c = mix(vec3(y), c, band_mask);
	float bands = band_mask.r + band_mask.g + band_mask.b;
	if (bands > 1.5 && bands < 2.5) {
		vec3 missing = vec3(1.0) - band_mask;
		vec3 w = vec3(0.2126, 0.7152, 0.0722);
		float known = dot(c * band_mask, w);
		float est = clamp((y - known) / max(dot(w, missing), 0.0001), 0.0, 1.0);
		out_c = mix(out_c, vec3(est), missing);
	}
	vec3 p = mix(vec3(y), out_c, saturation);
	p *= exposure;
	const vec3 W = vec3(0.2126, 0.7152, 0.0722);
	vec2 dot_at = floor(UV / TEXTURE_PIXEL_SIZE);
	p += night * 0.055 * (speck(dot_at + floor(TIME * 8.0) * 17.0) - 0.5);
	// The curve bends each colour on its own, so nothing bright can turn into another hue.
	float toe = mix(0.030, 0.004, night);
	vec3 s = clamp((p - toe) / (0.97 - toe), 0.0, 1.0);
	vec3 bent = mix(s, s * s * (3.0 - 2.0 * s), mix(0.42, 0.10, night));
	// Shadows lean to the sky that fills them, light to the sun that throws it.
	float l = dot(bent, W);
	vec3 split = mix(vec3(0.90, 0.985, 1.12), vec3(1.035, 1.0, 0.955), smoothstep(0.04, 0.62, l));
	bent *= mix(vec3(1.0), split, saturation * 0.75);
	bent = mix(vec3(dot(bent, W)), bent, 1.0 + 0.14 * saturation);
	vec2 q = UV - 0.5;
	bent *= 1.0 - 0.30 * smoothstep(0.16, 0.62, dot(q, q));
	if (coarse > 0.5) {
		// The grid of the detector itself, just visible, and the noise of too few photons.
		vec2 g = abs(fract(UV * cells) - 0.5) * 2.0;
		float grid = 1.0 - (0.012 + 0.020 * hurt) * smoothstep(0.78, 1.0, max(g.x, g.y));
		bent *= grid;
		bent += (0.022 + 0.030 * hurt) * (speck(dot_at + floor(TIME * 12.0) * 31.0) - 0.5) * (0.35 + 0.65 * sqrt(max(l, 0.0)));
	}
	if (hurt > 0.0) {
		// Columns that died in the crash, a sweep of the read-out, and one corner where the glass broke.
		float column = floor(UV.x * cells.x);
		float dead = step(0.984, speck(vec2(column, 5.0)));
		bent *= 1.0 - hurt * dead * 0.34;
		float sweep = fract(UV.y - TIME * 0.11);
		bent *= 1.0 + hurt * 0.10 * smoothstep(0.05, 0.0, sweep) - hurt * 0.05 * smoothstep(0.0, 0.5, sweep) * (1.0 - sweep);
		bent += hurt * slip * 0.05;
		vec2 away = (UV - vec2(0.93, 0.10)) * vec2(1.78, 1.0);
		float round_it = atan(away.y, away.x);
		float r = length(away);
		float ray = abs(fract(round_it * 1.432 + 0.10 * sin(r * 21.0) + 0.06 * speck(vec2(floor(round_it * 1.432), 2.0))) - 0.5);
		float line = smoothstep(0.018 / max(r * 5.0, 0.25), 0.0, abs(ray - 0.23)) * smoothstep(0.42, 0.05, r);
		float ringed = smoothstep(0.004, 0.0, abs(r - 0.115 - 0.018 * sin(round_it * 5.0))) * step(0.2, speck(vec2(floor(round_it * 2.4), 7.0)));
		bent = mix(bent, bent * 0.35 + 0.42, hurt * 0.55 * max(line, ringed * 0.8));
		bent *= 1.0 - hurt * 0.30 * smoothstep(0.30, 0.0, r);
	}
	COLOR = vec4(mix(p, clamp(bent, 0.0, 1.0), grade), 1.0);
}"""

## Tell the picture where the sun stands. steps comes from the graphics setting.
static func aim_shafts(mat: ShaderMaterial, camera: Camera3D, size: Vector2, to_sun: Vector3, light: float, steps: int) -> void:
	var ahead := -(camera.global_basis.inverse()*to_sun).z
	var strength := 0.95*smoothstep(0.0, 0.35, light)*smoothstep(0.15, 0.45, ahead) if steps > 0 and to_sun.y > -0.02 else 0.0
	mat.set_shader_parameter("shafts", strength)
	mat.set_shader_parameter("shaft_steps", steps if strength > 0.001 else 0)
	if strength > 0.001:
		# A low sun behind the peaks is dimmer than sand at noon, and is when shafts show best.
		mat.set_shader_parameter("shaft_from", lerpf(0.24, 0.56, smoothstep(0.1, 0.5, light)))
		mat.set_shader_parameter("sun_at", camera.unproject_position(camera.global_position + to_sun*200.0)/size)

## One-time notice when the feed changes size; empty when nothing changed.
static func upgrade_notice(before: Vector2i, after: Vector2i, mirror: int = 0) -> String:
	if before == after or after == BASELINE:
		return ""
	if mirror == 1:
		return "Scan mirror mounted. The eye now builds each picture from a grid of steps: %d x %d (was %d x %d), half that while driving. It can survey much farther." % [after.x, after.y, before.x, before.y]
	if mirror == 2:
		return "Fine crystal stage mounted. The eye now resolves %d x %d (was %d x %d), the most this sensor can give." % [after.x, after.y, before.x, before.y]
	return "Lens Mk I fitted. Optical feed now %d x %d (was %d x %d): finer detail, still black and white. Colour comes with the colour filters, later steps of the same project." % [after.x, after.y, before.x, before.y]
