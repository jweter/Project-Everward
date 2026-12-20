extends RefCounted
## Deterministic checks for the optical feed presentation (Lens Mk I slice 2).
const Feed = preload("res://earned_eye/optical_feed.gd")

static func verify() -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	results.append({"name":"no lens keeps the 160 x 90 first-eye feed","ok":Feed.feed_size({}) == Vector2i(160, 90) and Feed.phase_label({}) == "FIRST EYE // 160 x 90 MONOCHROME"})
	var lens := {"installed":true,"resolution_px":285.0,"baseline_px":160}
	results.append({"name":"an installed 285 px lens renders the feed at 285 x 160","ok":Feed.feed_size(lens) == Vector2i(285, 160) and Feed.phase_label(lens) == "LENS MK I // 285 x 160 MONOCHROME"})
	var bad_ok := true
	for bad in [{"installed":true}, {"installed":true,"resolution_px":NAN}, {"installed":true,"resolution_px":90.0}, {"installed":false,"resolution_px":400.0}, {"installed":true,"resolution_px":"285"}]:
		bad_ok = bad_ok and Feed.feed_size(bad) == Vector2i(160, 90)
	results.append({"name":"missing, invalid or uninstalled lens data never enlarges the feed","ok":bad_ok})
	var notice := Feed.upgrade_notice(Vector2i(160, 90), Vector2i(285, 160))
	results.append({"name":"the upgrade notice names old and new resolution once","ok":notice.contains("285 x 160") and notice.contains("was 160 x 90") and Feed.upgrade_notice(Vector2i(285, 160), Vector2i(285, 160)).is_empty()})
	return results
