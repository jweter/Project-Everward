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
	var none := Feed.colour_mode({}, false)
	results.append({"name":"no filters keep the monochrome feed","ok":none["mode"] == "mono" and not none["active"] and Feed.phase_label(lens, none) == "LENS MK I // 285 x 160 MONOCHROME"})
	var red := Feed.colour_mode({"bands":["red"],"selectivity":{"red":0.51}}, false)
	results.append({"name":"one red filter gives a two-tone feed while still","ok":red["mode"] == "two-tone" and red["active"] and red["mask"] == Vector3(1, 0, 0) and Feed.phase_label(lens, red) == "LENS MK I // 285 x 160 FILTERS R // TWO-TONE"})
	var rb := Feed.colour_mode({"bands":["red","blue"],"selectivity":{"red":0.51,"blue":0.44}}, false)
	results.append({"name":"red and blue give colour with green estimated","ok":rb["mode"] == "estimated" and rb["mask"] == Vector3(1, 0, 1) and rb["saturation"] > 0.45 and rb["saturation"] <= 1.0 and Feed.phase_label(lens, rb).ends_with("FILTERS RB // COLOUR (GREEN ESTIMATED)")})
	var moving := Feed.colour_mode({"bands":["red","blue"],"selectivity":{"red":0.51,"blue":0.44}}, true)
	results.append({"name":"a moving probe falls back to monochrome and says why","ok":not moving["active"] and Feed.phase_label(lens, moving).ends_with("MONOCHROME WHILE MOVING")})
	var junk := Feed.colour_mode({"bands":["red","purple"],"selectivity":{"red":NAN,"purple":0.5}}, false)
	results.append({"name":"invalid filter data never adds colour","ok":junk["mode"] == "mono" and not junk["active"]})
	results.append({"name":"the first filter announces itself once","ok":Feed.colour_notice(0, red).contains("one colour band") and Feed.colour_notice(1, red).is_empty() and Feed.colour_notice(1, rb).contains("green is estimated")})
	var mirror := {"installed":true,"resolution_px":337.0,"feed_px":1011.0,"moving_px":505.5,"mirror":1}
	results.append({"name":"the scan mirror triples the feed and halves it while driving","ok":Feed.feed_size(mirror) == Vector2i(1011, 569) and Feed.feed_size(mirror, true) == Vector2i(506, 285) and Feed.phase_label(mirror) == "SCAN MIRROR // 1011 x 569 MONOCHROME"})
	results.append({"name":"the fine stage reaches 1920 x 1080 and says so","ok":Feed.feed_size({"installed":true,"resolution_px":337.0,"feed_px":1920.0,"moving_px":960.0,"mirror":2}) == Vector2i(1920, 1080) and Feed.upgrade_notice(Vector2i(1011, 569), Vector2i(1920, 1080), 2).contains("1920 x 1080")})
	var full := {"bands":["red","green","blue"],"selectivity":{"red":0.5,"green":0.33,"blue":0.44}}
	results.append({"name":"three filters keep colour on the move only with the scan mirror","ok":Feed.colour_mode(full, true, 1)["active"] and not Feed.colour_mode(full, true, 0)["active"] and not Feed.colour_mode({"bands":["red","blue"],"selectivity":{"red":0.51,"blue":0.44}}, true, 1)["active"]})
	return results
