extends "res://earned_eye/new_growth_guide.gd"
## Bringing a dead sea to life in words (docs/SEAS_MK1.md): what goes into the water next, where and
## why. Nothing here decides anything; the native rules do.
const LIFE := ["Iron", "Plankton", "Kelp", "Reef", "Swimmers"]
const INKS := [Color(0.80, 0.42, 0.24), Color(0.46, 0.80, 0.34), Color(0.66, 0.56, 0.18), Color(0.95, 0.52, 0.56), Color(0.55, 0.82, 0.96)]
const WHY := ["This water is clear because it is starving. A little iron, thinly spread, is what it lacks", "There is iron in the water now, and light. That is all plankton asks for",
	"Light still reaches the floor in places. Kelp can hold on there, and others can hide in it", "There is plankton to eat now, and a reef builds itself out of what the water carries", "There is food, and somewhere to hide. Something can swim here"]
const MOST := [14, 9, 5, 4, 3]
const FEW := [25, 4, 0, 0, 0]          # bytes of it in a square that do not count yet
const PAGES := [
	["Nothing lives in the water", "Three places, far apart. Salt, a little gas, and silence.", "Something on the shore would prove nothing about the sea, and something in the sea nothing about the shore. Now you know both."],
	["Green water", "You can no longer see as far as you could, and that is the best news there is.", "Each drop holds thousands of them. They make their bodies out of light, and nearly everything else that will ever live here is made out of theirs."],
	["Kelp", "Brown ribbons stand up from the floor and lean with every swell.", "It grows toward the light from wherever the light still reaches. Between the stems the water is slow, and small things are safe."],
	["Reef", "A crust, a knob, a branch. It took its stone out of the water, one grain at a time.", "You saw on a mirror crab how a shell is made. This is the same trick, done by thousands living on one another's roofs."],
	["The first school", "They turned all at once, as if they had one mind.", "They are not the ribbons you know. They are simpler, and they are this sea's own now."],
	["A living sea", "Swimmers stand over the kelp and the reef wherever you look.", "What they leave behind feeds the plankton that feeds them. It goes round without you."]]
const BLOOM := ["Too much at once", "The water went thick and green, then brown, and then nothing moved in it.", "They grew faster than anything could eat them, died together, and what rots takes the air out of the water. Little and often is better. It will clear."]

func here() -> Dictionary:
	return v.info.get("seas", {})

func patches(k: int) -> int:
	var field: PackedByteArray = v.sea_field()
	var n := 0
	for i in range(k, field.size(), 8):
		n += 1 if field[i] > FEW[k] else 0
	return n

func _next(g: Dictionary) -> Array:
	if String(g["knows"][0]) != "":
		return []
	if not g["lifeless"]:
		return ["Before anything goes in, be sure that the water is empty: read it in three places far apart. You have %d." % int(g["samples"]),
			"hold still until the sample is read" if g["sample_due"] else "swim %.0f m from your last sample, then hold still" % float(g["apart_m"])]
	for k in range(5):
		if patches(k) >= MOST[k]:
			continue
		if String(g["knows"][k]) != "":
			return []
		var at: PackedVector2Array = v.host.sim.get_sea_next(k)
		if at.is_empty():
			continue
		var what := String(LIFE[k]).to_lower()
		var do: String = "%d to %s" % [k + 1, "let some iron go" if k == 0 else "set %s free" % what if k in [1, 4] else "plant %s" % what]
		if String(g["why"][k]) == "" and at[0].distance_to(_flat()) < 0.01:
			return [WHY[k] + ".", "press " + do + " here"]
		return ["%s. The next good water for it: %s." % [WHY[k], v.guide.side(at[0])], "swim there and press " + do]
	return []

func _flat() -> Vector2:
	var at: Vector3 = v.standing()
	return Vector2(at.x, at.z)

func waits() -> Array:
	var g := here()
	if g.is_empty() or not g["can"]:
		return []
	for k in range(5):
		if String(g["knows"][k]) != "" and (k == 0 or g["sown"]):
			return ["%s could live here, but you do not know how to make it yet. %s." % [LIFE[k], g["knows"][k]], "press H to fly home, and cross to the living world with J"]
	if not g["sown"]:
		return []
	if g["living"]:
		return ["This sea keeps itself going now.", "stay and watch, or press X to go back to your rover"]
	var what := "the diver to make more, one packet a minute" if int(g["packs"]) < 1 else "the water to clear" if int(g["rotten"]) > 20 else "the plankton to spread" if patches(2) + patches(3) == 0 else "the swimmers to find their way round"
	return ["What you put into the water goes on by itself, also when you are far away. Now it is waiting for %s." % what, "press T to let time pass, or X to go back to your rover"]

## From the shore: why to go into the water, if there is a reason.
func calls() -> Array:
	var g := here()
	if g.is_empty() or not g["can"] or g["living"] or String(g["knows"][0]) != "":
		return []
	if not g["sown"]:
		return ["The low ground holds a whole lake now, and as far as anyone knows nothing lives in it. The lander has a small diver on board." if g.get("lake", false) else "There is a whole sea in front of you, and as far as anyone knows it is empty. The lander has a small diver on board.", "press X to go into the water"]
	return [] if patches(4) >= MOST[4] else ["Your sea is not finished. The diver waits where you left it.", "press X to go into the water"]

func open_now() -> Array:
	var g := here()
	var out := []
	if g.is_empty() or not g["lifeless"]:
		return out
	for k in range(5):
		if patches(k) < MOST[k] and not v.host.sim.get_sea_next(k).is_empty():
			out.append("sea-%d" % k)
	if g["living"]:
		out.append("living-sea")
	return out

static func event(one: String) -> String:
	return "This sea lives." if one == "living-sea" else "%s can go into the water now." % LIFE[int(one.trim_prefix("sea-"))]

static func entries(g: Dictionary, field: PackedByteArray) -> Array:
	var out := []
	if g.is_empty() or not g.get("lifeless", false):
		return out
	out.append(PAGES[0])
	var most := [0, 0, 0, 0, 0]
	for k in range(0, field.size(), 8):
		for i in range(5):
			most[i] = maxi(most[i], field[k + i])
	for k in range(1, 5):
		if most[k] >= [0, 50, 20, 20, 12][k]:
			out.append(PAGES[k])
	if g["living"]:
		out.append(PAGES[5])
	if int(g["blooms"]) > 0:
		out.append(BLOOM)
	return out
