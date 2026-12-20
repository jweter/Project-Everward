extends RefCounted
## Presentation of the optical feed resolution (Optical Lens Mk I, slice 2).
## The native simulation measures and owns the installed lens resolution;
## this only turns it into a render size and a status label. A lens sharpens
## the feed but the surviving sensor stays monochrome.

const BASELINE := Vector2i(160, 90)

## Render size for the feed: the measured horizontal resolution at 16:9.
## Anything missing, non-finite or below the old optic falls back to 160 x 90.
static func feed_size(lens: Dictionary) -> Vector2i:
	if not bool(lens.get("installed", false)):
		return BASELINE
	var px: Variant = lens.get("resolution_px")
	if not (px is float or px is int) or not is_finite(float(px)) or float(px) < BASELINE.x:
		return BASELINE
	var w := int(round(float(px)))
	return Vector2i(w, int(round(w * 9.0 / 16.0)))

static func phase_label(lens: Dictionary) -> String:
	var size := feed_size(lens)
	var optic := "LENS MK I" if size != BASELINE else "FIRST EYE"
	return "%s // %d x %d MONOCHROME" % [optic, size.x, size.y]

## One-time notice when the feed changes size; empty when nothing changed.
static func upgrade_notice(before: Vector2i, after: Vector2i) -> String:
	if before == after or after == BASELINE:
		return ""
	return "Lens Mk I fitted. Optical feed now %d x %d (was %d x %d): finer detail, still monochrome." % [after.x, after.y, before.x, before.y]
