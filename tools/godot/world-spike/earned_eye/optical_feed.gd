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
float speck(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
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
	COLOR = vec4(mix(p, clamp(bent, 0.0, 1.0), grade), 1.0);
}"""

## One-time notice when the feed changes size; empty when nothing changed.
static func upgrade_notice(before: Vector2i, after: Vector2i, mirror: int = 0) -> String:
	if before == after or after == BASELINE:
		return ""
	if mirror == 1:
		return "Scan mirror mounted. The eye now builds each picture from a grid of steps: %d x %d (was %d x %d), half that while driving. It can survey much farther." % [after.x, after.y, before.x, before.y]
	if mirror == 2:
		return "Fine crystal stage mounted. The eye now resolves %d x %d (was %d x %d), the most this sensor can give." % [after.x, after.y, before.x, before.y]
	return "Lens Mk I fitted. Optical feed now %d x %d (was %d x %d): finer detail, still black and white. Colour comes with the colour filters, later steps of the same project." % [after.x, after.y, before.x, before.y]
