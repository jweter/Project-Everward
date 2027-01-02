extends "res://earned_eye/living_guide.gd"
## What to do next on a world made by rules (docs/NEW_WORLDS_MK1.md): one step, with where and why.
const New := preload("res://earned_eye/new_world_notes.gd")
const Colony := preload("res://earned_eye/lost_colony_words.gd")
const KINDS_ := ["iron", "crystals", "pillars", "arch", "spring", "layers", "vent", "glass"]

## Time was let go on the ground: it stops when the sun comes up.
func open_now() -> Array:
	if not v.on_ground():
		return []
	return (["sun"] if v.sky.has("sun") and (v.sky["sun"] as Vector3).y > 0.10 else []) + v.grow.open_now()

func event(one: String) -> String:
	return "The sun is up." if one == "sun" else v.grow.event(one)

func side(at: Vector2) -> String:
	var here: Vector3 = v.info["rover"]
	var angle := atan2(-(at.y - here.z), at.x - here.x)
	var off := rad_to_deg(wrapf(angle - float(v.info["rover_yaw"]) - v.gaze.x, -PI, PI))
	return "%.0f m, %s" % [Vector2(at.x - here.x, at.y - here.z).length(), "straight ahead" if absf(off) < 14.0 else "behind you" if absf(off) > 150.0 else "to the left" if off > 0.0 else "to the right"]

## The nearest thing that is not in the notes: its number, or -1.
func unseen() -> int:
	var here: Vector3 = v.info["rover"]
	var best := -1
	var least := 1.0e9
	for i in range(v.info["sights"].size()):
		var d := Vector2(v.sights[i*7 + 1] - here.x, v.sights[i*7 + 3] - here.z).length()
		if float(v.info["sights"][i]) < 1.0 and d < least:
			least = d
			best = i
	return best

func line() -> String:
	var info: Dictionary = v.info
	if v.under_way():
		return "The engine is off. There is nothing to do but watch."
	if v.falling():
		var left := float(info["fall_s"])
		if not v.world["has_air"]:
			return "No air to brake on. It falls, and will stand on its jets at the end." if left > 30.0 else "On its jets now."
		return "The air in front of the shell glows." if left > v.CHUTE_S + 6.0 else "The chute is open." if left > 6.0 else "On its own jets now."
	if not v.on_ground():
		return "The lander waits for light over the place, in %s." % v.DockWorks.span(float(info["light_in_s"])) if String(info["lander"]) == "waiting" else ""
	if v.fast:
		return "Time goes by. It stops when the sun is up%s." % (", or when something else can be sown" if v.info.get("growth", {}).get("sown", false) else "")
	if String(info["stopped"]) != "":
		return String(info["stopped"])
	var strange := Colony.line(info)
	if strange != "":
		return strange
	if String(info["reading"]) != "":
		return {"air":"Measuring the air. Hold still.", "ground":"Tasting the ground. Hold still.", "deep":"Listening to what lies under the ground. Hold still."}[String(info["reading"])]
	var i := int(info["target"])
	if i >= 0:
		var what: Array = New.sight(KINDS_[int(v.sights[i*7])], v.world["kind"])
		var share := float(info["sights"][i])
		return "Keep it in the picture: %.0f more seconds." % ceilf((1.0 - share)*6.0) if share < 1.0 else String(what[0]) + "."
	return ""

func next() -> Array:
	var info: Dictionary = v.info
	var world: Dictionary = v.world
	if v.under_way():
		return ["Nobody has been there before you. What it is like, only going there will tell." if String(info["stage"]) == "out" and int(world["visits"]) == 0 else "It is the same way as before." if String(info["stage"]) == "out" else "Home, with what you saw.", "look, or press T to let time pass faster"]
	if v.falling():
		return ["The lander is on its way down, and nothing can help it now.", "look"]
	if int(info["site"]) < 0:
		var down: Array = world["sites"].filter(func(s): return s["down"])
		var what := String(New.KINDS[world["kind"]][1])
		if world.has("people") and not world["people_woken"] and String(world["sites"][int(world["people_site"])]["blocker"]) == "":
			return ["%s knows this world. What it means lies near place %d." % [Colony.WORDS[world["people"]]["told"], int(world["people_site"]) + 1], "press %d to go there" % (int(world["people_site"]) + 1)]
		if int(info["aboard"]) > 0:
			return [what + " Your lander can go down to one of three places.", "press 1, 2 or 3 to choose where"]
		for k in range(3):
			if world["sites"][k]["down"] and int(world["sites"][k]["known"]) < int(world["sites"][k]["most"]):
				return ["Your rover stands at place %d and waits. You have %d of %d notes from there." % [k + 1, int(world["sites"][k]["known"]), int(world["sites"][k]["most"])], "press %d to look through its eye" % (k + 1)]
		if down.size() < 3 and world["sites"].any(func(s): return not s["down"] and String(s["blocker"]) == ""):
			return ["You have iron enough on board to make another lander, for %.0f kg." % float(info["lander_iron_kg"]), "press the number of a new place, or press H to fly home"]
		return ["You have seen what there was to see from here.", "press H to fly home"]
	if String(info["lander"]) == "waiting":
		return ["It is night down there. The lander goes when there is light to land by.", "press T to let time pass faster"]
	var readings: Dictionary = info["readings"]
	if float(readings["air"]) < 1.0 or float(readings["ground"]) < 1.0:
		return ["You are the first to stand here. Begin with what is all round you.", "hold still for a moment"]
	var strange := Colony.next(self)
	if not strange.is_empty():
		return strange
	if String(world["name"]) == "" and int(info["site_known"]) >= 3:
		return ["On the chart it is called %s. You have been there, so you may call it what you like." % world["call"], "press N to open your notes and give it a name"]
	var sowing: Array = v.grow.next()
	if not sowing.is_empty():
		return sowing
	var i := unseen()
	if i >= 0:
		var at := Vector2(v.sights[i*7 + 1], v.sights[i*7 + 3])
		if (v.sky["sun"] as Vector3).y < 0.0 and not info["lamp"]:
			return ["It is night, and the next thing worth finding is %s." % side(at), "press L for your lamp, or T to wait for the sun"]
		return ["%s: %s." % [New.sight(KINDS_[int(v.sights[i*7])], world["kind"])[1], side(at)], "drive there, and keep it in the picture"]
	if float(readings["deep"]) < 1.0:
		return ["You do not know yet what lies under the ground. Beside the lander its own hum is in the way.", "drive %.0f m away from the lander and hold still" % float(info["deep_m"])]
	var waits: Array = v.grow.waits()
	if not waits.is_empty():
		return waits
	return ["You have found everything that stands out at this place. The rover stays, and you can come back to it.", "stay as long as you like, press V for the ship, or press H to fly home"]
