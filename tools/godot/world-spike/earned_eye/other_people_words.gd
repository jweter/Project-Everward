extends RefCounted
## What is said about a people of another sun (docs/OTHER_PEOPLES_MK1.md). Everything is put together
## from the few facts native made them of. What was seen and what is guessed are kept apart, and how
## they spoke is never told: the player can read it from their likeness and from their air.
const Look := preload("res://earned_eye/interface_theme.gd")
const Colony := preload("res://earned_eye/lost_colony_words.gd")
const COUNT := ["no", "one", "two", "three", "four", "five", "six", "seven", "eight"]
const WAYS := ["knock", "light", "hum"]
const BODY := {"low":"Low", "tall":"Tall", "coiled":"Shell", "hung":"Drifting"}
const VOICE := {"knock":"Drummers", "light":"Lanterns", "hum":"Singers"}
const HOUSE := {
	"laid":["Hives of stone", "A great hive of stones stands in the middle, and %s small ones round it. Nothing holds the stones together but their own weight.", "The doors come up to your wheels. Whoever went in and out here was low, and where things weigh this much nobody lifts a stone higher than needed."],
	"spun":["A town of threads", "A mast stands in the middle, and %s more lean away from it. Threads and torn web hang between them, and high up in the web hang pods, open below.", "There is no stair and no ladder. They were at home up there. Where things weigh so little, a thread is enough to live on."],
	"cast":["Flasks of glass", "One great flask of dark glass stands in the middle, and %s round it, all joined by pipes. The glass has run down and lies in pools at their feet.", "It was poured where it stands. The heat here would make any other wall useless, so they built with what the heat itself gave them."],
	"shell":["Shells to live in", "One great shell winds up into the sky, and %s smaller ones lie round it. Each chamber is larger than the one before.", "Nobody built these. They grew them, chamber after chamber, as small things in the sea do. Then they came ashore and took the idea along."]}
const SHAPE := {
	"low":["It is low and round, on %s short legs, and it has %s arms.", "For a world of this size it pulls hard, with %s of the weight on Earth. So a body lies close to the ground and shares its weight among many legs."],
	"tall":["It stands on %s long thin legs, taller than your rover, and it has %s arms.", "Things weigh only %s of what they do on Earth. Here a body can be tall and thin, and nothing breaks when it falls."],
	"coiled":["It has no legs%s. It looks out of a wound shell, and %s arms reach out in front.", "It pulled itself along, as things in shallow water do. They came out of that sea, and never left it far behind."],
	"hung":["It has no legs%s. It hangs under a great bag, with %s arms below, and the stand only holds it up for show.", "The air here is so thick and everything so light that a bag of lighter gas carries a whole body. They never needed the ground."]}
const ORGAN := {
	"knock":"Its limbs end in heavy knobs. There is nothing on it like an eye, and nothing like an ear.",
	"light":"Three great round eyes sit close together in front, clear as lenses. There is nothing like an ear.",
	"hum":"Two wide horns open to both sides of it. There is nothing on it like an eye."}
const PATTERN := {"steps":"Each row has as many more as they had arms.", "double":"Each row has twice as many as the one before.", "more":"The rows grow by one, then by two. The next one must grow by three."}
const TALE := {
	"sky":["Pictures run over the walls. Many small lights rise from the ground, one after another, for years. Then the pictures go on, and show only the empty place.", "So they left, and had time to. The one who made the last pictures stayed behind to make them."],
	"few":["Pictures run over the walls. There are many of them, then fewer, then seven, then one. Nothing falls on them, and nothing burns.", "It does not say why. Perhaps the one who was left did not know either."],
	"water":["Pictures run over the walls. The sea comes nearer, house by house. They carry everything up here, and then the sea stops.", "The water did not end them, then. This was their last place, and they lived here for long after."],
	"cold":["Pictures run over the walls. The sun is smaller in each of them, and they sit closer together.", "Your numbers for this star say nothing of the kind. Either it changed long ago, or they drew how it felt."],
	"deep":["Pictures run over the walls. A door opens in the ground, and all of them go down through it, one after another. It closes.", "You have listened to this ground. It is silent now. How far down they went, nobody has drawn."]}
const SPEAK := "press K to knock, L to flash your lamp, or U to hum"

static func of(info: Dictionary) -> Dictionary:
	return info.get("kin", {})

static func called(k: Dictionary) -> String:
	return "the %s %s" % [BODY[k["body"]], VOICE[k["way"]]] if int(k["greeted"]) > 0 else "they"

static func weight(k: Dictionary) -> String:
	return "%.0f%%" % (100.0*float(k["gravity_g"]))

static func air(k: Dictionary) -> String:
	var bar := float(k["air_bar"])
	return "There is no air here." if bar < 0.001 else "There is hardly any air here." if bar < 0.3 else "There is air here, thinner than on Earth." if bar < 0.9 else "The air here is thick."

static func star(k: Dictionary) -> String:
	var s: Dictionary = k["star"]
	return "" if s.is_empty() else String(s["call"]) if String(s["name"]) == "" else String(s["name"])

## Everything known of them: [heading, seen, thought].
static func entries(info: Dictionary) -> Array:
	var k := of(info)
	var out := []
	if k.is_empty():
		return out
	if float(k["looks"][0]) >= 1.0:
		var h: Array = HOUSE[k["build"]]
		out.append([h[0], h[1] % COUNT[int(k["arms"])], h[2]])
	if float(k["looks"][1]) >= 1.0:
		var s: Array = SHAPE[k["body"]]
		var legs: String = COUNT[int(k["legs"])] if int(k["legs"]) > 0 else ""
		var thought: String = s[1] % weight(k) if "%s" in String(s[1]) else s[1]
		out.append(["One of them", "%s %s" % [s[0] % [legs, COUNT[int(k["arms"])]], ORGAN[k["way"]]], thought])
	if float(k["looks"][2]) >= 1.0:
		out.append(["Their marks", "Three rows of studs on a slab: %d, %d and %d. Where a fourth row was, the stone is broken off." % [int(k["numbers"][0]), int(k["numbers"][1]), int(k["numbers"][2])], String(PATTERN[k["row_kind"]])])
	if int(k["greeted"]) > 0:
		var how: String = {"knock":"a knock", "light":"a flash of light", "hum":"a low note"}[k["way"]]
		out.append(["You greeted it, and it opened", "It opened at %s. %s" % [how, "You knew it at once." if k["right"] else "It took you %d tries." % int(k["greeted"])], "So that is how they spoke. In your notes they are called %s now." % called(k)])
	if k["answered"]:
		var t: Array = TALE[k["tale"]]
		out.append(["What %s left" % called(k), t[0], t[1]])
		if star(k) != "":
			out.append(["They point to a star", "A thin light stands up out of the house. It points to %s, and something passes in front of that star again and again." % star(k), "There is a world there. It is on your map of the stars now. What they wanted with it, the light does not say."])
	return out

static func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)

## One step: [where and why, what to do]. Empty when all is done here.
static func next(guide: RefCounted) -> Array:
	var info: Dictionary = guide.v.info
	var k := of(info)
	if k.is_empty() or k["answered"]:
		return []
	var dark: bool = (guide.v.sky["sun"] as Vector3).y < 0.0 and not info["lamp"]
	var go := "press L for your lamp, or T to wait for the sun" if dark else "drive there, and keep it in the picture"
	if k["near"]:
		if int(k["greeted"]) == 0:
			if int(k["wrong"]) == 0:
				return ["Something sleeps here. It waits to be greeted the way they greeted each other. %s %s" % [air(k), "What did their likeness have to speak with?" if float(k["looks"][1]) >= 1.0 else "You have not seen yet what they looked like."], SPEAK]
			return ["It did not stir. %s %s" % [air(k), "Think of their likeness: eyes, horns or heavy hands?" if float(k["looks"][1]) >= 1.0 else "Their likeness stands near here, and would tell you more."], SPEAK]
		var key: String = {"knock":"K", "light":"L", "hum":"U"}[k["way"]]
		if int(k["tries"]) == 0:
			return ["It is awake. It says four numbers over and over, and leaves one of them out.", "count, then press %s once for each that is missing" % key]
		if int(k["tries"]) > 1 and float(k["looks"][2]) < 1.0:
			return ["It was not %d. Their marks may show how their numbers go: %s." % [int(k["last"]), guide.side(_flat(k["marks"]))], "look at the marks, or press %s and try again" % key]
		return ["It was not %d. %s" % [int(k["last"]), PATTERN[k["row_kind"]].replace("row has", "number is").replace("rows grow", "numbers grow") if int(k["tries"]) > 1 else "Look how each number grows out of the one before."], "press %s once for each that is missing" % key]
	if float(k["looks"][0]) < 1.0:
		return ["Somebody built here, and it was not you: %s." % guide.side(_flat(k["at"])), go]
	if int(k["greeted"]) == 0 and float(k["looks"][1]) < 1.0:
		return ["Three things stand round the house. One of them is a likeness of whoever lived here: %s." % guide.side(_flat(k["likeness"])), go]
	if int(k["greeted"]) == 0 and float(k["looks"][2]) < 1.0:
		return ["They left marks on a slab of stone: %s." % guide.side(_flat(k["marks"])), go]
	return ["%s: %s." % ["Something like a bud stands by the house, closed" if int(k["greeted"]) == 0 else "It is awake, and waits for your answer", guide.side(_flat(k["caller"]))], "stop close to it, and hold still"]

## Under the picture.
static func line(info: Dictionary) -> String:
	var k := of(info)
	if k.is_empty():
		return ""
	if k["near"] and not k["answered"]:
		if float(k["quiet_s"]) > 0.0:
			return "It keeps still. Wait a moment before you try another way."
		if int(k["greeted"]) == 0:
			return "It sleeps."
		if int(k["taps"]) > 0:
			return "%d so far. Wait, and it takes that for your answer." % int(k["taps"])
		return "Silence, where a number should be." if k["gap"] else {"knock":"It knocks.", "light":"It shines.", "hum":"It hums."}[k["way"]] if int(k["beat"]) > 0 else "It begins again."
	var look := int(k["look"])
	var share := float(k["looks"][look]) if look >= 0 else 1.0
	return "Keep it in the picture: %.0f more seconds." % ceilf((1.0 - share)*6.0) if share < 1.0 else ""

## What a call was good for. heard: what call_kin says.
static func told(heard: String, way: String) -> String:
	match heard:
		"no_air":
			return "You hum, and there is no air to carry it."
		"not_so":
			return {"knock":"You knock. It does not stir.", "light":"Your lamp flashes. It does not stir.", "hum":"You hum. It does not stir."}[way]
		"quiet":
			return "It keeps still. Wait a moment."
	return ""

static func draw(on: Control, v: Node) -> void:
	var k := of(v.info)
	if k.is_empty() or v.bare or v.fast or not v.on_ground():
		return
	if k["near"] and not k["answered"]:
		if int(k["greeted"]) == 0:
			return
		var at := Vector2(on.size.x*0.5, on.size.y*0.30)
		on.draw_rect(Rect2(at - Vector2(270, 32), Vector2(540, 64)), Color(Look.BASALT, 0.72))
		if int(k["taps"]) > 0:
			Colony._dots(on, at, int(k["taps"]), Look.AMBER)
			return
		for i in range(4):
			Colony._cell(on, k, i, at + Vector2((i - 1.5)*130.0, 0), v.land.house.ink if v.land != null and v.land.house != null else Look.ICE)
		return
	var look := int(k["look"])
	if look < 0 or int(v.info.get("target", -1)) >= 0:
		return
	var spot: Vector3 = k[["at", "likeness", "marks"][look]]
	var share := float(k["looks"][look])
	Colony._mark(on, v, spot + Vector3.UP*(1.5 if look > 0 else 3.6), 1.8 if look > 0 else 9.0, [HOUSE[k["build"]][0], "One of them", "Their marks"][look] if share >= 1.0 else "Not seen before", share)
