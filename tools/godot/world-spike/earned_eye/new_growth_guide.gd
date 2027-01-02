extends RefCounted
## Sowing in words (docs/GROWING_MK1.md): what each seed is, what takes next and where, and what the
## player has made of a place so far. Nothing here decides anything; the native field does.
const SEEDS := ["Crust", "Moss", "Grass", "Parasol tree", "Bladder tree"]
const COLOURS := [Color(0.50, 0.33, 0.28), Color(0.24, 0.62, 0.44), Color(0.78, 0.30, 0.44), Color(0.62, 0.38, 0.68), Color(0.95, 0.56, 0.34)]
const SOW := ["A thin dark crust holds bare stone together and breaks it up. Everything else needs it first", "Moss can hold on to your crust now, and it makes soil much faster",
	"There is soil enough for grass, and its roots will keep the rain from taking it", "The soil is deep enough for a tree", "The soil is deep and damp enough for a tree that lives through winter"]
const PATCHES := [9, 9, 9, 8, 8]       # squares to begin with; after that it spreads by itself
const NOTES := [
	["Nothing lives here", "Three places, far apart, and a week of warm broth for each. Not one thing in them moved.", "That had to be known first. Where something lives already, whatever you bring could be the end of it."],
	["The first living thing", "A dark skin lies on the stone where you sowed, one cell thick.", "It eats light and rock and leaves a little behind when it dies. That little is the beginning of soil."],
	["Moss", "Blue-green cushions sit on the crust, and water stands between them for days after rain.", "It keeps the ground damp. The crust broke the stone up, and the moss holds on to what came loose."],
	["Grass", "Plum coloured blades, and under each one more root than leaf.", "Rain used to run off to the sea with everything in it. Now it stays."],
	["The first tree", "It is no taller than your rover's wheel, and it has already unfolded one roof.", "You wrote its seed from what you read on another world. Its parents never stood anywhere."],
	["A forest", "Trees stand all round, and it rains more here than it did.", "They breathe out the water they drink. Farther inland the ground is getting damp too, and green follows it."]]

var v: Node                  # new_world_view.gd
var asked_at := -1.0
var told := []

func _init(view: Node) -> void:
	v = view

func here() -> Dictionary:
	return v.info.get("growth", {})

## How many squares hold any of this seed.
func patches(seed_: int) -> int:
	var field: PackedByteArray = v.field()
	var n := 0
	for k in range(seed_, field.size(), 8):
		n += 1 if field[k] > 4 else 0
	return n

## Which tree there is less of, of those the player can write.
func tree() -> int:
	var knows: Array = here()["knows"]
	if String(knows[4]) != "":
		return 3
	return 3 if String(knows[3]) == "" and patches(3) <= patches(4) else 4

## What there is to do for what grows: [why, what to do], or nothing. Asked anew twice a second at most.
func next() -> Array:
	var g := here()
	if g.is_empty() or not g["can"]:
		return []
	var now := Time.get_ticks_msec()/1000.0
	var key := [g["packs"], g["samples"], g["step"], g["cell"], g["knows"]]
	if asked_at < 0.0 or now - asked_at > 0.5 or told.is_empty() or told[0] != key:
		asked_at = now
		told = [key, _next(g)]
	return told[1]

func _next(g: Dictionary) -> Array:
	if String(g["knows"][0]) != "":
		return []
	if not g["lifeless"]:
		var n := int(g["samples"])
		var why := "You could bring life to this world. First be sure that there is none here: ask the ground in three places far apart. You have %d." % n
		return [why, "hold still until the sample is read" if g["sample_due"] else "drive %.0f m from your last sample, then hold still" % float(g["apart_m"])]
	for k in [0, 1, 2, tree()]:
		if patches(k) >= PATCHES[k] and (k < 3 or g["forest"] or int(g["packs"]) < 6):
			continue
		if String(g["knows"][k]) != "":
			return []
		var at: PackedVector2Array = v.host.sim.get_growth_next(k)
		if at.is_empty():
			continue
		var what := String(SEEDS[k]).to_lower()
		if String(g["why"][k]) == "":
			return [String(SOW[k]) + ".", "press %d to sow %s here" % [k + 1, what]]
		return ["%s. The next good ground for it: %s." % [SOW[k], v.guide.side(at[0])], "drive there and press %d for %s" % [k + 1, what]]
	return []

## When there is nothing else to do here: what it waits for.
func waits() -> Array:
	var g := here()
	if g.is_empty() or not g["can"]:
		return []
	for k in range(5):
		if String(g["knows"][k]) != "" and (k == 0 or g["sown"]) and (k < 3 or not g["forest"]):
			return ["%s could grow here, but you cannot write its seed yet. %s." % [SEEDS[k], g["knows"][k]], "press H to fly home, and cross to the living world with J"]
	if g["sown"] and not g["forest"]:
		var what := "the rover to make more seed, one packet a minute" if int(g["packs"]) < 1 else "the soil to get deeper" if patches(3) + patches(4) == 0 else "your trees to grow"
		return ["What you sowed goes on by itself, also when you are far away. Now it is waiting for %s." % what, "press T to let time pass, or press H to fly home and come back later"]
	return []

## Which seeds would take somewhere now, for time that was let go to stop at.
func open_now() -> Array:
	var g := here()
	var out := []
	if g.is_empty() or not g["lifeless"]:
		return out
	for k in range(5):
		if patches(k) < PATCHES[k] and not v.host.sim.get_growth_next(k).is_empty():
			out.append("seed-%d" % k)
	if g["forest"]:
		out.append("forest")
	return out

static func event(one: String) -> String:
	return "A forest stands here." if one == "forest" else "%s can be sown now." % SEEDS[int(one.trim_prefix("seed-"))]

## What belongs in the notes about it: as entries of new_world_notes.gd.
static func entries(g: Dictionary, field: PackedByteArray) -> Array:
	var out := []
	if g.is_empty() or not g.get("lifeless", false):
		return out
	out.append(NOTES[0])
	var most := [0, 0, 0, 0, 0]
	for k in range(0, field.size(), 8):
		for i in range(5):
			most[i] = maxi(most[i], field[k + i])
	for k in range(3):
		if most[k] >= 64:
			out.append(NOTES[k + 1])
	if maxi(most[3], most[4]) > 0:
		out.append(NOTES[4])
	if g["forest"]:
		out.append(NOTES[5])
	if int(g["sick_lost"]) > 0:
		var ill: String = SEEDS[["crust", "moss", "grass", "parasol", "bladder"].find(String(g["sick"]))].to_lower()
		out.append(["A sickness", "Something went through the %ss and took most of them, in %d squares." % [ill, int(g["sick_lost"])], "It lives on one kind only, and went from each to the next. Where other trees stood between them it did not get through. Mix them."])
	return out
