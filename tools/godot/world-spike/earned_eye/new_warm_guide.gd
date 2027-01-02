extends RefCounted
## Warming in words (docs/WARMING_MK1.md): what the mills do, where the next one can stand, and how
## far a cold world has come. Nothing here decides anything; the native world does.
const NOTES := [
	["Rust in the wind", "Your first mill grinds red dust into rods, each thinner than a hair is wide by a thousand times, and blows them into the sky.", "Sunlight passes between them. The warmth that the ground sends back does not get out so easily."],
	["The ground breathes out", "White plumes stand over cold hollows where there was only sand.", "Carbon lay frozen in there since the air of this world grew thin. It comes out by itself now, and it keeps the warmth in better than your rods do."],
	["Water", "Dark stains creep down the slopes, and this morning there were clouds.", "The ice under the sand has melted. It waited longer than there has been anybody to wait for it."],
	["The low ground", "Every gully ran, and all of them ran to the same place. Now it lies still, and the sky is in it.", "A lake has a shore again. Perhaps the same one as before."]]

var v: Node                  # new_world_view.gd

func _init(view: Node) -> void:
	v = view

## The mills of this place, and how warm the world is. Empty where no mill is of any use.
func here() -> Dictionary:
	return v.info.get("mills_here", {})

func world() -> Dictionary:
	return v.world.get("warm", {})

func deep() -> bool:
	return float(v.info.get("readings", {}).get("deep", 0.0)) >= 1.0

func enough() -> bool:
	return int(world()["mills"]) >= int(world()["full"])

func next() -> Array:
	var m := here()
	if m.is_empty() or not deep() or enough():
		return []
	var n := int(world()["mills"])
	var why: String = "It is %.0f °C here on average, and the ice under the sand would melt at 0. Mills can blow iron dust into the air that keeps the warmth in" % float(v.world["mean_c"]) if n == 0 else "%d of %d mills stand. With too few of them it hardly gets warmer; with %d, the ground itself begins to help" % [n, int(world()["full"]), int(world()["full"])]
	if int(m["sets"]) < 1:
		return []
	if String(m["why"]) == "":
		return [why + ".", "press B to build a mill here"]
	if m.has("next"):
		return ["%s. The next good ground for one: %s." % [why, v.guide.side(m["next"])], "drive there and press B for a mill"]
	return []

## Is a lake still filling at this place? (docs/LAKES_MK1.md)
func rising() -> bool:
	return bool(v.info.get("seas", {}).get("rising", false))

func waits() -> Array:
	var m := here()
	if rising():
		return [state() + " It fills by itself, and when it lies still the lander's diver can go in.", "press T to let time pass"]
	if m.is_empty() or not deep() or world()["open"]:
		return []
	if not enough():
		return ["The rover makes the parts of a mill out of the red dust by itself. The next set is ready in %s." % v.DockWorks.span(float(m["next_s"])), "press T to let time pass"]
	return [state() + " That goes on by itself, also when you are far away.", "press T to let time pass, or press H to fly home and come back later"]

func state() -> String:
	var w := world()
	if rising():
		return "Meltwater runs together in the low ground. It is %.0f%% of the way up." % (100.0*float(w["risen"]))
	if w["open"]:
		return "The ice has melted." if float(w["thaw"]) >= 0.5 else "It is freezing again. %d mills are too few to keep it warm." % int(w["mills"]) if not enough() else "It is thawing again."
	if int(w["mills"]) == 0:
		return "Cold, and dry as far as you can see."
	if float(w["thaw"]) > 0.02:
		return "The ice under the sand begins to melt."
	if float(w["freed"]) > 0.05:
		return "Gas comes out of the ground and makes it warmer still."
	return "The rods spread through the air."

func open_now() -> Array:
	var out := []
	var m := here()
	if m.is_empty():
		return out
	if deep() and not enough() and int(m["sets"]) >= 1:
		out.append("mill-%d" % int(world()["mills"]))
	if world()["open"]:
		out.append("water")
		if v.info.get("seas", {}).get("lake", false) and not rising():
			out.append("lake")
	return out

static func event(one: String) -> String:
	if one == "lake":
		return "The water has stopped rising. This is a lake now."
	return "There is water in the ground. Something could grow here now." if one == "water" else "The parts for a mill are ready."

static func entries(w: Dictionary, lake := false) -> Array:
	var warm: Dictionary = w.get("warm", {})
	var out := []
	if warm.is_empty() or int(warm["mills"]) < 1:
		return out
	out.append(NOTES[0])
	if float(warm["freed"]) >= 0.3 or warm["open"]:
		out.append(NOTES[1])
	if warm["open"]:
		out.append(NOTES[2])
	if float(warm.get("risen", 0.0)) >= 1.0 and lake:
		out.append(NOTES[3])
	return out
