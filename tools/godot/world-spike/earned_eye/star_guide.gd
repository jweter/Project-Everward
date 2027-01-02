extends "res://earned_eye/living_guide.gd"
## What to do next between the stars, and beside another sun (docs/OTHER_STARS_MK1.md).

## What a mind notes down while centuries go by: from which share of the way on, and what.
const LOG := [
	[0.02, "The sail opens. Light has hardly any weight, but it never stops pushing."],
	[0.10, "Your sun is a star now, like the others."],
	[0.18, "You fold the sail half way and let your clock run slowly. One thought takes a week."],
	[0.28, "Something smaller than a grain went through the third petal. You mend it in forty years."],
	[0.38, "Nobody has ever been this far from anything."],
	[0.47, "The ship turns round, as slowly as the hand of a clock."],
	[0.58, "From here both suns are equally faint."],
	[0.68, "One star ahead has moved against the others. That is the one."],
	[0.77, "The sail opens again. Now the light in front holds you back."],
	[0.90, "It has a face."]]

func open_now() -> Array:
	return ["ready"] if ready() >= 0 else []

func event(_one: String) -> String:
	return "There is enough gas and iron on board now."

## The first world here that nobody was at and that can be gone to now, or -1.
func ready() -> int:
	for i in range(v.worlds.size()):
		if int(v.worlds[i]["visits"]) == 0 and String(v.worlds[i]["blocker"]) == "":
			return i
	return -1

func log_line(share: float) -> String:
	var out := ""
	for one in LOG:
		if share >= float(one[0]):
			out = one[1]
	return out

func line() -> String:
	if v.under_way():
		return log_line(v.share())
	return "Time goes by. It stops when there is gas and iron enough for a world here." if v.fast else ""

func next() -> Array:
	if v.under_way():
		return [log_line(v.share()), "look, or press T to let time pass faster"]
	if v.worlds.is_empty():
		return ["You are beside another sun. Nobody has looked yet what goes round it.", "press J, and search its sky"]
	var i := ready()
	for w in v.worlds:
		if w.has("kin") and not w["kin"] and String(w["blocker"]) == "":
			return ["Something on %s shines back too evenly. No rock does that." % v.WorldNotes.called(w), "press J, and go there"]
	if i >= 0:
		return ["You saw %s as a dip in the light, from light years away. Now it is near enough to go to." % v.WorldNotes.called(v.worlds[i]) if i < int(v.info["dips_here"]) else "%s is waiting, and nobody has ever been there." % v.WorldNotes.called(v.worlds[i]), "press J, and go there"]
	for w in v.worlds:
		if int(w["visits"]) == 0:
			return ["%s waits for you. %s. The stone beside you gives ice and iron." % [v.WorldNotes.called(w), String(w["blocker"])], "press T to let time pass"]
	if int(v.around["found"]) < int(v.around["most"]):
		return ["You have been to every world you know of here. There are others%s." % (", and from one of them comes a light that is too even for a rock" if v.around.get("kin_hidden", false) else ""), "press J, and search the sky"]
	return ["You know every world of this sun. There are more stars than anybody can count.", "press K, and choose another star"]
