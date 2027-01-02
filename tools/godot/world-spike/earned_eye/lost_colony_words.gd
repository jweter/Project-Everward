extends RefCounted
## What is said about the lost colonies (docs/LOST_COLONIES_MK1.md): the notes, the next step, the
## line under the picture, and the row of numbers as it is heard. Seen and guessed are kept apart.
## Why the two peoples went to war and who began stays open here, and a test holds these words to it.
const Look := preload("res://earned_eye/interface_theme.gd")
const WORDS := {
	"veyrith":{
		"told":"The dark ship's record",
		"house":["A house that grew", "Ribs of dark metal stand in two rows, twice as high as your lander, and meet overhead. There is no bolt in them, and no seam.", "Nobody built this. It was planted, and it grew. The last two ribs never closed, so it was still growing when something stopped it."],
		"guest":["A crystal in the dark", "In the middle of the hall stands a clear crystal. Three dark arms have grown round it, and they fit to a hair.", "That is Aethren work in a Veyrith house. It was a gift, a guest or a trophy. The arms grew slowly, so it stood here for many years, and nobody moved it."],
		"record":["What the house remembers", "It shakes off its dust, and pictures run along the ribs: small dark ships come down, ribs rise, lamps are lit. Then a pale ship stands in the sky for many days. Then everybody leaves, in one night.", "It does not say who sent them away, or if anybody did. In the record at the wreck there is a fight. In this one nobody lifts a hand."],
		"end":"root", "ends":"Three roots run out from the house, each to a knot in the ground.", "dead":"Nothing. This root is dead.", "hears":"Something knocks, deep in the root. It is alive.", "beat":"It knocks.", "one":"knock", "say":"Your wheels knock back.",
		"into":"drive in between the ribs, and keep it in the picture"},
	"aethren":{
		"told":"The pale ship's record",
		"house":["A garden for crystals", "Four pale bows stand round a low table. In it are twelve seats of gold, each cut for something the size of a hand. All of them are empty, and none is broken.", "It is a nursery. Their young begin as crystals, and here they were to grow. Somebody took them along, and took care in doing it."],
		"guest":["A dark rib that holds", "One of the bows is cracked through. A dark rib has grown up beside it and holds it with four fingers.", "That is Veyrith work at an Aethren house, and it takes years to grow. Whoever did that had not come to break anything."],
		"record":["What the garden remembers", "The bows rise, and pictures run through the ice: pale ships come down, twelve small lights are set in a ring. Then a dark ship stands in the sky for many days. Then everybody leaves, with the lights, in one night.", "It looks like a flight. But nothing in it chases them, and the rib that holds the bow is in none of the pictures."],
		"end":"crystal", "ends":"Three threads of gold run out from the garden, each to a crystal in the ice.", "dead":"Nothing. This crystal is dark all through.", "hears":"Far inside, a light goes on. It is alive.", "beat":"It shines.", "one":"flash", "say":"Your lamp flashes back.",
		"into":"drive in between the bows, and keep it in the picture"}}
const BOTH := ["Two houses, one night each", "Both houses were left in a single night, each with a ship of the others in the sky. Neither was harmed, and each holds something the others made.", "So they knew each other before the wreck, and for a long time. Perhaps each was afraid of the other. Of what, nobody has told you."]

static func of(info: Dictionary) -> Dictionary:
	return info.get("colony", {})

## Everything known of it: [heading, seen, thought].
static func entries(info: Dictionary) -> Array:
	var c := of(info)
	var out := []
	if c.is_empty():
		return out
	var w: Dictionary = WORDS[c["people"]]
	if float(c["house"]) >= 1.0:
		out.append(w["house"])
	if c["answered"]:
		out.append(w["record"])
	if float(c["guest_look"]) >= 1.0:
		out.append(w["guest"])
	if c["both"]:
		out.append(BOTH)
	return out

static func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)

## The end to drive to: the living one once it is known, else the nearest nobody has listened at.
static func end_for(c: Dictionary, here: Vector3) -> int:
	if int(c["alive"]) >= 0:
		return int(c["alive"])
	var best := -1
	for i in range(3):
		if float(c["hear"][i]) < 1.0 and (best < 0 or _flat(c["ends"][i]).distance_to(_flat(here)) < _flat(c["ends"][best]).distance_to(_flat(here))):
			best = i
	return best

## One step: [where and why, what to do]. Empty when nature comes first, or all is done here.
static func next(guide: RefCounted) -> Array:
	var info: Dictionary = guide.v.info
	var c := of(info)
	if c.is_empty():
		return []
	var w: Dictionary = WORDS[c["people"]]
	var here: Vector3 = info["rover"]
	var dark: bool = (guide.v.sky["sun"] as Vector3).y < 0.0 and not info["lamp"]
	if float(c["house"]) < 1.0:
		if not c["told"] and info["sights"].filter(func(q): return float(q) >= 1.0).size() < 2 and _flat(c["at"]).distance_to(_flat(here)) > 90.0:
			return []
		var why: String = (w["told"] + " knows this world. Something" if c["told"] else "Something") + " stands out there that no weather made: %s." % guide.side(_flat(c["at"]))
		return [why, "press L for your lamp, or T to wait for the sun" if dark else "drive there, and keep it in the picture"]
	if not c["answered"]:
		var e := end_for(c, here)
		var side: String = guide.side(_flat(c["ends"][e]))
		if int(c["alive"]) < 0:
			return ["%s Perhaps one of them is still alive. The nearest: %s." % [w["ends"], side], "stop close to it, and hold still"]
		if not c["talking"]:
			return ["One %s is still alive, and it waits for something: %s." % [w["end"], side], "stop close to it, and hold still"]
		if int(c["tries"]) == 0:
			return ["It says three numbers over and over, and leaves one of them out.", "count, then press K once for each %s that is missing" % w["one"]]
		return ["It was not %d. %s" % [int(c["last"]), "Each number is larger than the one before, always by as much." if int(c["tries"]) == 1 else "Each number is %d more than the one before. They count by their arms." % int(c["step"])], "press K once for each %s that is missing" % w["one"]]
	if float(c["guest_look"]) < 1.0:
		return ["The house is awake. Something stands in it that is not like the rest: %s." % guide.side(_flat(c["guest"])), w["into"]]
	return []

## Under the picture.
static func line(info: Dictionary) -> String:
	var c := of(info)
	if c.is_empty():
		return ""
	var w: Dictionary = WORDS[c["people"]]
	var e := int(c["end"])
	if c["talking"] and not c["answered"]:
		if int(c["taps"]) > 0:
			return "%s %d so far. Wait, and it takes that for your answer." % [w["say"], int(c["taps"])]
		return "Silence, where a number should be." if c["gap"] else w["beat"] if int(c["beat"]) > 0 else "It begins again."
	if e >= 0 and float(info["still_s"]) > 0.0 and not c["answered"]:
		return "Listening. Hold still." if float(c["hear"][e]) < 1.0 else w["hears"] if e == int(c["alive"]) else w["dead"]
	var look := int(c["look"])
	var share := float(c[["house", "guest_look"][look]]) if look >= 0 else 1.0
	return "Keep it in the picture: %.0f more seconds." % ceilf((1.0 - share)*6.0) if share < 1.0 else ""

## The row as it is heard, in dots, so that it can be counted without sound; under it the answer.
static func draw(on: Control, v: Node) -> void:
	var c := of(v.info)
	if c.is_empty() or v.bare or v.fast or not v.on_ground():
		return
	var tint: Color = Color(1.0, 0.55, 0.25) if c["people"] == "veyrith" else Color(0.55, 0.85, 1.0)
	if c["talking"] and not c["answered"]:
		var at := Vector2(on.size.x*0.5, on.size.y*0.30)
		on.draw_rect(Rect2(at - Vector2(230, 30), Vector2(460, 60)), Color(Look.BASALT, 0.72))
		if int(c["taps"]) > 0:
			_dots(on, at, int(c["taps"]), Look.AMBER)
			return
		for k in range(3):
			_cell(on, c, k, at + Vector2((k - 1)*150.0, 0), tint)
		return
	var look := int(c["look"])
	if look < 0 or int(v.info.get("target", -1)) >= 0:
		return
	var share := float(c["guest_look" if look == 1 else "house"])
	_mark(on, v, (c["guest"] if look == 1 else c["at"]) + Vector3.UP*(1.2 if look == 1 else 3.6), 1.8 if look == 1 else 8.0, WORDS[c["people"]]["guest" if look == 1 else "house"][0] if share >= 1.0 else "Not seen before", share)

## Corners round something in the picture, with its name, and how much of it was seen.
static func _mark(on: Control, v: Node, at: Vector3, wide: float, text: String, share: float) -> void:
	var ink := Color(0.94, 0.95, 0.92, 0.9)
	if v.camera.is_position_behind(at):
		return
	var p: Vector2 = v.camera.unproject_position(at)*on.size/Vector2(v.view.size)
	var r := clampf(wide/maxf(v.camera.position.distance_to(at), 0.5)/tan(deg_to_rad(v.camera.fov)*0.5)*on.size.y*0.5, 26.0, on.size.y*0.36)
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var q: Vector2 = p + corner*r
		on.draw_line(q, q - Vector2(corner.x*minf(14.0, r*0.4), 0), ink, 1.6, true)
		on.draw_line(q, q - Vector2(0, corner.y*minf(14.0, r*0.4)), ink, 1.6, true)
	var font := on.get_theme_default_font()
	var base := p + Vector2(-r, minf(r + 20.0, on.size.y - p.y - 150.0))
	on.draw_string_outline(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color(0, 0, 0, 0.6))
	on.draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ink)
	on.draw_rect(Rect2(base + Vector2(0, 8), Vector2(100, 4)), Color(0, 0, 0, 0.55))
	on.draw_rect(Rect2(base + Vector2(0, 8), Vector2(100.0*share, 4)), Look.GREEN if share >= 1.0 else ink)

## One number of the row: still to come, sounding now, left out, or already heard.
static func _cell(on: Control, c: Dictionary, k: int, here: Vector2, tint: Color) -> void:
	var font := on.get_theme_default_font()
	if k > int(c["number"]):
		on.draw_line(here - Vector2(14, 0), here + Vector2(14, 0), Color(0.94, 0.95, 0.92, 0.22), 2.0)
	elif k < int(c["number"]):
		_known(on, c, k, here, font, tint)
	elif c["gap"]:
		on.draw_string(font, here + Vector2(-7, 9), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 27, Look.AMBER)
	else:
		_dots(on, here, int(c["beat"]), tint)

## A number already heard in this round. The dots stay, so nobody has to keep it in mind.
static func _known(on: Control, c: Dictionary, k: int, at: Vector2, font: Font, tint: Color) -> void:
	var n := int(c["row"][k])
	if n > 0:
		_dots(on, at, n, Color(tint, 0.75))
	else:
		on.draw_string(font, at + Vector2(-7, 9), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 27, Look.AMBER)

static func _dots(on: Control, at: Vector2, n: int, ink: Color) -> void:
	var across := mini(n, 5)
	for i in range(n):
		var line := i/5
		on.draw_circle(at + Vector2((i % 5 - (across - 1)*0.5)*16.0, (line - (n - 1)/5*0.5)*16.0), 5.0, ink)
