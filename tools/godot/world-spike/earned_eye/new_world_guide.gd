extends "res://earned_eye/living_guide.gd"
## What to do next on a world made by rules (docs/NEW_WORLDS_MK1.md): one step, with where and why.
const New := preload("res://earned_eye/new_world_notes.gd")
const Colony := preload("res://earned_eye/lost_colony_words.gd")
const Kin := preload("res://earned_eye/other_people_words.gd")
const KINDS_ := ["iron", "crystals", "pillars", "arch", "spring", "layers", "vent", "glass"]

## Time was let go on the ground: it stops when the sun comes up.
func open_now() -> Array:
	if not v.on_ground():
		return above()
	return (["sun"] if v.sky.has("sun") and (v.sky["sun"] as Vector3).y > 0.10 else []) + (v.tide.open_now() if v.diving() else v.grow.open_now() + v.heat.open_now())

## From the orbit: a place wholly seen, the whole map, or a ring that has nothing more to show.
func above() -> Array:
	var out := []
	if v.swarm.is_empty():
		return out
	for k in range(3):
		if float(v.world["sites"][k]["scanned"]) >= 1.0:
			out.append("seen-%d" % k)
	if float(v.swarm["charted"]) >= float(v.info["charted_at"]):
		out.append("charted")
	if v.worn():
		out.append("worn")
	if v.swarm["stage"] == "aboard":
		out.append("aboard")
	return out

func event(one: String) -> String:
	if one.begins_with("seen-"):
		return "Place %d is wholly seen from above." % (int(one.trim_prefix("seen-")) + 1)
	if one == "charted":
		return "You have a map of this world now."
	if one == "worn":
		return "A whole day brought nothing new. This ring has shown all it can."
	if one == "aboard":
		return "All of them are back on board."
	if one in ["water", "lake"] or one.begins_with("mill-"):
		return v.heat.event(one)
	return "The sun is up." if one == "sun" else v.tide.event(one) if "sea" in one else v.grow.event(one)

func side(at: Vector2) -> String:
	var here: Vector3 = v.standing()
	var angle := atan2(-(at.y - here.z), at.x - here.x)
	var off := rad_to_deg(wrapf(angle - v.facing() - v.gaze.x, -PI, PI))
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
	if v.flight.on():
		return v.flight.line()
	if v.under_way():
		if info.has("carrier"):
			var left := float(info["left_s"])/float(v.world["way_s"])
			return "%s gains speed. Half the way it pushes, half the way it brakes." % info["carrier"]["name"] if left > 0.54 else "The whole ship turns round, to brake." if left > 0.46 else "It brakes, with its engines ahead."
		return "The engine is off. There is nothing to do but watch."
	if v.falling():
		var left := float(info["fall_s"])
		if not v.world["has_air"]:
			return "No air to brake on. It falls, and will stand on its jets at the end." if left > 30.0 else "On its jets now."
		return "The air in front of the shell glows." if left > v.CHUTE_S + 6.0 else "The chute is open." if left > 6.0 else "On its own jets now."
	if not v.on_ground():
		return "The lander waits for light over the place, in %s." % v.DockWorks.span(float(info["light_in_s"])) if String(info["lander"]) == "waiting" else ""
	if v.fast:
		return "Time goes by. It stops when the sun is up%s." % (", or when something else can be sown" if (v.tide if v.diving() else v.grow).here().get("sown", false) else "")
	if String(info["stopped"]) != "":
		return String(info["stopped"])
	var strange := Colony.line(info) + Kin.line(info)
	if strange != "":
		return strange
	if String(info["reading"]) != "":
		return {"air":"Measuring the air. Hold still.", "ground":"Tasting the ground. Hold still.", "deep":"Listening to what lies under the ground. Hold still."}[String(info["reading"])]
	if v.diving() and not info["lamp"] and v.sky.has("sun") and (v.sky["sun"] as Vector3).y < 0.02:
		return "It is dark down here. Press L for your lamp."
	var i := int(info["target"])
	if i >= 0:
		var what: Array = New.sight(KINDS_[int(v.sights[i*7])], v.world["kind"])
		var share := float(info["sights"][i])
		return "Keep it in the picture: %.0f more seconds." % ceilf((1.0 - share)*6.0) if share < 1.0 else String(what[0]) + "."
	return ""

## What the swarm wants next, seen from the ship. Empty when it has nothing to do here.
func swarm() -> Array:
	var s: Dictionary = v.swarm
	if s.is_empty():
		return []
	var left := range(3).filter(func(k): return float(v.world["sites"][k]["scanned"]) < 1.0)
	var done: bool = left.is_empty() and float(s["charted"]) >= float(v.info["charted_at"])
	match String(s["stage"]):
		"back":
			return ["The swarm is on its way back to you.", "look, or press T to let time pass faster"]
		"out":
			if done:
				return ["You know this world from above now, better than any world but your own.", "press R to call the swarm back"]
			if v.worn():
				return ["They have passed over all that this ring can show them.", "lean it with A or D and press F, or press R to call them back"]
			return ["The world turns below them, and every round draws new strips on the map.", "press T to let time pass faster"]
	if done or note() != "":
		return []
	if left.is_empty():
		return []
	var far: Array = left.map(func(k): return absf(float(v.world["sites"][k]["lat_deg"])))
	return ["Your swarm can look at this world from close by before anyone lands. The farthest place lies %.0f° from the middle, and a ring sees about as far as it leans." % far.max(), "lean the ring with A and D, then press F to let them go"]

## Why the swarm can do nothing here, "" when it can.
func note() -> String:
	var s: Dictionary = v.swarm
	if s.is_empty() or s["stage"] != "aboard":
		return ""
	if s["hazy"] and not s["radar"]:
		return "Its haze hides the ground. Craft with a dish see through it by radar."
	if float(s["reach_deg"]) < 0.0:
		return "Their tanks hold too little for this world. Draw them with more tanks."
	return ""

func next() -> Array:
	var info: Dictionary = v.info
	var world: Dictionary = v.world
	if v.under_way():
		return ["Nobody has been there before you. What it is like, only going there will tell." if String(info["stage"]) == "out" and int(world["visits"]) == 0 else "It is the same way as before." if String(info["stage"]) == "out" else "Back, with what you saw.", "look, or press T to let time pass faster"]
	if v.falling():
		return ["The lander is on its way down, and nothing can help it now.", "look"]
	if v.flight.on():
		return v.flight.next()
	if int(info["site"]) < 0:
		var flying := swarm()
		if not flying.is_empty():
			return flying
		var down: Array = world["sites"].filter(func(s): return s["down"])
		var what := String(New.KINDS[world["kind"]][1])
		if world.has("people") and not world["people_woken"] and String(world["sites"][int(world["people_site"])]["blocker"]) == "":
			return ["%s knows this world. What it means lies near place %d." % [Colony.WORDS[world["people"]]["told"], int(world["people_site"]) + 1], "press %d to go there" % (int(world["people_site"]) + 1)]
		if world.has("kin_site") and not world["kin"] and String(world["sites"][int(world["kin_site"])]["blocker"]) == "":
			return ["Near place %d something stands in straight lines. Neither wind nor water draws those." % (int(world["kin_site"]) + 1), "press %d to go there" % (int(world["kin_site"]) + 1)]
		if int(info["aboard"]) > 0:
			return [what + (" Your lander can go down to one of three places." if int(info["aboard"]) == 1 else " There are %d landers in the halls, one for each place." % int(info["aboard"])), "press 1, 2 or 3 to choose where" + v.flight.offer()]
		for k in range(3):
			if world["sites"][k]["down"] and int(world["sites"][k]["known"]) < int(world["sites"][k]["most"]):
				return ["Your rover stands at place %d and waits. You have %d of %d notes from there." % [k + 1, int(world["sites"][k]["known"]), int(world["sites"][k]["most"])], "press %d to look through its eye" % (k + 1)]
		if down.size() < 3 and world["sites"].any(func(s): return not s["down"] and String(s["blocker"]) == ""):
			return ["You have iron enough on board to make another lander, for %.0f kg." % float(info["lander_iron_kg"]), "press the number of a new place, or press H to fly back"]
		return ["You have seen what there was to see from here.", "press H to fly back"]
	if String(info["lander"]) == "waiting":
		return ["It is night down there. The lander goes when there is light to land by.", "press T to let time pass faster"]
	if v.diving():
		var step: Array = v.tide.next()
		if step.is_empty():
			step = v.tide.waits()
		return step if not step.is_empty() else ["Nothing can be done in this water for now.", "press X to go back to your rover"]
	var readings: Dictionary = info["readings"]
	if float(readings["air"]) < 1.0 or float(readings["ground"]) < 1.0:
		return ["You are the first to stand here. Begin with what is all round you.", "hold still for a moment"]
	var strange := Colony.next(self) + Kin.next(self)
	if not strange.is_empty():
		return strange
	if String(world["name"]) == "" and int(info["site_known"]) >= 3:
		return ["On the chart it is called %s. You have been there, so you may call it what you like." % world["call"], "press N to open your notes and give it a name"]
	if not v.heat.here().is_empty() and float(readings["deep"]) < 1.0:
		return ["This world is cold, and it was not always so. What became of its water? Beside the lander its own hum is in the way.", "drive %.0f m away from the lander and hold still" % float(info["deep_m"])]
	var warming: Array = v.heat.next()
	if not warming.is_empty():
		return warming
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
	var sea: Array = v.tide.calls()
	if not sea.is_empty():
		return sea
	var cold: Array = v.heat.waits()
	if not cold.is_empty():
		return cold
	var waits: Array = v.grow.waits()
	if not waits.is_empty():
		return waits
	return ["You have found everything that stands out at this place. The rover stays, and you can come back to it.", "stay as long as you like, press V for the ship, or press H to fly back"]
