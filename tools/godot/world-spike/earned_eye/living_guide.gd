extends RefCounted
## What to do next on the living world (docs/LIVING_WORLD_MK1.md). It names only what can be done
## or seen at this moment, and where; for the rest it says to let time pass, which stops by itself.
const Notes := preload("res://earned_eye/living_notes.gd")
const EACH := 12
const MANY := {"drifter":"drifters", "table":"walking tables", "ribbon":"ribbons in the water", "plume":"plumes above the beach", "crab":"mirror crabs", "kite":"knife kites over the hill", "longback":"long back out in the bay"}
const EVENTS := {
	"drifter/look":"The drifters are here.", "drifter/habit":"The drifters come down to the water.", "drifter/cold":"The drifters are leaving, in a line.",
	"table/look":"The walking tables are here.", "table/habit":"The walking tables close their ring.", "table/cold":"The walking tables stand still in the cold.",
	"ribbon/look":"There are ribbons in the bay.", "ribbon/habit":"Light runs through the water of the bay.", "ribbon/cold":"Something still moves under the ice.",
	"plume/look":"The plumes have opened.", "plume/habit":"The plumes have opened.", "plume/cold":"The plumes have shut their tubes.",
	"crab/look":"The mirror crabs are about.", "crab/habit":"The mirror crabs are about.", "crab/cold":"Something sits round the feet of the lander.",
	"kite/look":"The knife kites are up.", "kite/habit":"A knife kite folds its wings.", "kite/cold":"The knife kites are up, over the snow.",
	"longback/look":"Something very large is in the bay.", "longback/habit":"Something very large breathes in the bay.", "longback/cold":"The long back is in the bay again, going the other way.",
	"drifter/answer":"It is dark, and the drifters have lit their lamps.", "table/answer":"The walking tables are awake.", "ribbon/answer":"It is dark, and light runs through the bay.",
	"plume/answer":"The plumes have shut their tubes.", "crab/answer":"It is dark and cool, and the mirror crabs are about.", "kite/answer":"The knife kites are up.", "longback/answer":"The long back is within hearing."}
const HOW := {
	"drifter/habit":"The drifters hang their threads in the bay", "drifter/cold":"The drifters are leaving in a line, high up",
	"table/habit":"The walking tables stand in a ring", "table/cold":"The walking tables stand still in the cold",
	"ribbon/habit":"Light runs through the ribbons in the bay", "ribbon/cold":"The ribbons still swim under the ice",
	"plume/habit":"Drive up to the plumes quickly and stop beside them", "plume/cold":"The plumes have shut their tubes",
	"crab/habit":"Mirror crabs like what shines. Stop near them and do nothing", "crab/cold":"The mirror crabs sit round the lander",
	"kite/habit":"The knife kites are hunting. Keep one in the picture until it falls", "kite/cold":"The knife kites hunt over the snow",
	"longback/habit":"The long back comes up to breathe", "longback/cold":"The long back is on its way south",
	"drifter/answer":"Drifters may come to a light in the dark", "table/answer":"Walking tables do not run from you. Find out what they do instead", "ribbon/answer":"Ribbons talk with light, and you have a lamp",
	"plume/answer":"The plumes are shut against the cold, and you have a heater", "crab/answer":"Mirror crabs like what is warm, and you have a heater", "kite/answer":"Knife kites hunt what runs", "longback/answer":"The long one is within hearing"}
## And how to find out what they do about the rover.
const TRY := {
	"drifter/answer":"stop, light your lamp with L, and hold still until they are over you", "table/answer":"drive up to about ten metres, keep it in the picture, and back away when it stamps",
	"ribbon/answer":"stop near the water, press L on and off to flash two or three times, then watch them", "plume/answer":"stop right beside one, open the heater with K, and hold still",
	"crab/answer":"stop near them, open the heater with K, and hold still", "kite/answer":"hold W and drive fast over open ground until one folds its wings, then stop and look up at it", "longback/answer":"stop at the edge of the water, look out at it, and hold U"}

var v: Node

func _init(view: Node) -> void:
	v = view

func missing(kind: String, part: String) -> bool:
	return float(v.info["notes"][kind][part]) < 1.0

## Nearest of its kind that is here, and doing the thing if the thing must be going on: [distance, index], or empty.
func nearest(kind: String, part: String) -> Array:
	var k := Notes.KINDS.find(kind)
	var here: Vector3 = v.info["rover"]
	var all: PackedFloat32Array = v.host.sim.get_world_beasts()
	var best := []
	var least := 1.0e9
	if part == "answer" and not _hour_for(kind):
		return best
	for i in range(0, all.size(), EACH):
		if int(all[i]) != k or all[i + 1] < 0.5:
			continue
		if part == "cold" and all[i + 11] < 0.5:
			continue
		if part == "habit" and all[i + 10] < 0.5 and not kind in ["plume", "crab", "kite"]:
			continue
		# What the winter shut shows only that.
		if part == "answer" and kind == "plume":
			if all[i + 11] < 0.5:
				continue
		elif part == "answer" and all[i + 11] > 0.5 and kind == "drifter":
			continue
		elif part != "cold" and all[i + 11] > 0.5 and kind in ["plume", "crab", "table"]:
			continue
		if part in ["habit", "answer"] and kind == "kite" and all[i + 7] < 0.9:
			continue
		var d := Vector2(all[i + 2] - here.x, all[i + 4] - here.z).length()
		# A kite that is falling this moment is the one to look at, however far.
		var score := d - 1000.0 if part == "habit" and kind == "kite" and all[i + 10] > 0.5 else d
		if score < least:
			least = score
			best = [d, i]
	return best

## The time of day at which it can do something about the rover at all.
func _hour_for(kind: String) -> bool:
	var up := (v.sky["sun"] as Vector3).y if v.sky.has("sun") else 1.0
	match kind:
		"drifter", "ribbon":
			return up < -0.03 and (kind == "drifter" or float(v.sky["ice"]) < 0.5)
		"crab":
			return up < 0.0
		"kite", "table":
			return up > 0.2
	return true

## Everything not yet in the notes that could be watched now.
func open_now() -> Array:
	var out := []
	for kind in Notes.KINDS:
		for part in Notes.PARTS:
			# Its habits mean little before one knows what it is.
			if missing(kind, part) and (part in ["look", "cold"] or part == "habit" and not missing(kind, "look") or part == "answer" and not missing(kind, "look") and not missing(kind, "habit")) and not nearest(kind, part).is_empty():
				out.append(kind + "/" + part)
	return out

func event(one: String) -> String:
	return EVENTS.get(one, "There is something new to see.")

func way_to(kind: String, part: String) -> String:
	var near := nearest(kind, part)
	if near.is_empty():
		return ""
	var all: PackedFloat32Array = v.host.sim.get_world_beasts()
	var here: Vector3 = v.info["rover"]
	var i: int = near[1]
	var angle := atan2(-(all[i + 4] - here.z), all[i + 2] - here.x)
	var off := rad_to_deg(wrapf(angle - float(v.info["rover_yaw"]) - v.gaze.x, -PI, PI))
	var side := "straight ahead" if absf(off) < 14.0 else "behind you" if absf(off) > 150.0 else "to the %s" % ("left" if off > 0.0 else "right")
	return "%.0f m, %s" % [near[0], side]

## The one to go for: what will not last first, then the nearest.
func pick() -> String:
	var best := ""
	var least := 1.0e9
	for one in open_now():
		var kind: String = one.get_slice("/", 0)
		var part: String = one.get_slice("/", 1)
		var score: float = nearest(kind, part)[0]
		if one in ["drifter/habit", "table/habit", "ribbon/habit", "longback/look", "longback/habit", "longback/cold", "drifter/cold"]:
			score -= 400.0
		if one in ["kite/habit"]:
			score += 150.0
		if part == "answer":
			score += 40.0 if one != "longback/answer" else -400.0
		if score < least:
			least = score
			best = one
	return best

func seconds_left(kind: String, part: String) -> float:
	return (1.0 - float(v.info["notes"][kind][part]))*{"look":10.0, "habit":7.0, "cold":6.0, "answer":4.0}[part]

## The line in the middle of the picture.
func line() -> String:
	var info: Dictionary = v.info
	if v.reading():
		return "Holding still on it. %.0f%% of the light it takes." % (100.0*float(info["light_share"]))
	if v.under_way():
		return "The engine is off. There is nothing to do but watch."
	if v.falling():
		var left := float(info["fall_s"])
		return "The air in front of the shell glows at five thousand degrees." if left > v.CHUTE_S + 6.0 else "The chute is open. Thick air and little weight: it comes down slowly." if left > 6.0 else "On its own jets now."
	if not v.on_ground():
		return "The lander waits for sunrise over the bay, in %s." % v.DockWorks.span(float(info["morning_in_s"])) if String(info["lander"]) == "waiting" else ""
	if v.fast:
		return "Time goes by. It stops when there is something new to see."
	if v.in_body():
		return v.body.line()
	if float(info["stoop_s"]) > 3.3:
		return "A knife kite is falling on you. Stop."
	if float(info["warned"]) > 0.08:
		return "It stands up to you. Back away."
	if float(info["sing_s"]) > 0.0:
		return "It sings back."
	if int(info["reply"]) > 1:
		return "The whole school flashes back: %d times." % int(info["reply"])
	if String(info["stopped"]) != "":
		return String(info["stopped"])
	if String(info["reading"]) != "":
		return {"air":"Tasting the air. Hold still.", "water":"Tasting the water. Hold still.", "leaf":"Looking at a leaf through every filter. Hold still."}[String(info["reading"])]
	if int(info["target"]) >= 0:
		var kind := String(info["target_kind"])
		if float(info["target_fright"]) > 0.3:
			return "It is afraid of you. Stay back and hold still."
		for part in Notes.PARTS:
			if missing(kind, part) and (part == "look" or info["target_" + part]):
				return "Keep it in the picture: %.0f more seconds." % ceilf(seconds_left(kind, part))
		return Notes.NAMES[kind] + "."
	return ""

## What can be built from what is known, and what stands ready.
func _workshop(info: Dictionary) -> Array:
	var can: Array = Notes.buildable(info)
	if not can.is_empty():
		var id: String = can[0]
		if Notes.IDEAS.has(id):
			return [String(Notes.IDEAS[id][2]) + " It gives you an idea.", "press N and have it built"]
		return ["You know how the %s live. A body like theirs could go among them, and you would drive it from the ship." % Notes.MANY[id.trim_prefix("body/")], "press N and have it built"]
	var here: Vector3 = info["rover"]
	for kind in Notes.KINDS:
		var q: Dictionary = info["notes"][kind]
		if q["idea_asked"] and not q["idea_made"] and not q["idea_ship"]:
			if Vector2(here.x, here.z).length() < 7.5:
				return ["The lander is at work on it: %s, %.0f%%." % [String(Notes.IDEAS[q["idea_id"]][0]).to_lower(), 100.0*float(q["idea_share"])], "hold still beside the lander"]
			var off := rad_to_deg(wrapf(atan2(here.z, -here.x) - float(info["rover_yaw"]) - v.gaze.x, -PI, PI))
			return ["The lander can make it: %s. It stands %.0f m away, %s." % [String(Notes.IDEAS[q["idea_id"]][0]).to_lower(), Vector2(here.x, here.z).length(), "straight ahead" if absf(off) < 14.0 else "behind you" if absf(off) > 150.0 else "to the left" if off > 0.0 else "to the right"], "drive to the lander and hold still beside it"]
	for kind in Notes.KINDS:
		var q: Dictionary = info["notes"][kind]
		if q["body_made"] and float(q["kin"]) < 1.0 and not nearest(kind, "look").is_empty():
			return ["A body like a %s stands ready." % Notes.NAMES[kind].to_lower(), "press X and step into it"]
	return []

## The step on the NEXT card: why, and which keys.
func next() -> Array:
	var info: Dictionary = v.info
	if v.reading():
		return ["Light is slow to say anything. After a while its colours come apart, and what it is made of can be read from them.", "hold still"]
	if v.under_way():
		return ["An eighth of its year goes by on the way." if String(info["stage"]) == "out" else "Home, with what you saw.", "look, or press T to let time pass faster"]
	if v.falling():
		return ["The lander is on its way down, and nothing can help it now.", "look"]
	if not info["landed"]:
		if String(info["lander"]) == "waiting":
			return ["The lander goes at sunrise, so that the first look round is by daylight.", "press T to let time pass faster"]
		return ["Seas, clouds, ice at both ends, and land in the colour of plums. Your lander carries a rover, baked for days so that nothing of yours comes along alive.", "press G to send it down"]
	if not v.on_ground():
		return ["Your rover stands in the bay and waits.", "press V to look through its eye"]
	if v.in_body():
		return v.body.next()
	var readings: Dictionary = info["readings"]
	if float(readings["air"]) < 1.0:
		return ["You are the first to stand here. Begin with what is all round you: the air.", "hold still for a moment"]
	if int(info["known"]) <= 1:
		return ["Something moves out there. Go slowly: what runs from you tells you nothing.", "press W to drive, and keep what lives in the picture"]
	if String(info["name"]) == "" and int(info["known"]) >= 4:
		return ["You have seen enough of it to call it something.", "press N to open your notes and give it a name"]
	var work := _workshop(info)
	if not work.is_empty():
		return work
	var one := pick()
	if one != "" and one.ends_with("/answer"):
		return ["%s: %s." % [HOW[one], way_to(one.get_slice("/", 0), "answer")], TRY[one]]
	if one != "":
		var kind := one.get_slice("/", 0)
		var part := one.get_slice("/", 1)
		var what: String = "You have not had a good look at the %s yet" % MANY[kind] if part == "look" else HOW[one]
		return ["%s: %s." % [what, way_to(kind, part)], "drive closer, slowly, and hold still"]
	if float(readings["water"]) < 1.0:
		return ["Nobody has tasted the sea.", "drive down to the edge of the water, to the south, and hold still"]
	if float(readings["leaf"]) < 1.0:
		return ["Everything that grows here is plum coloured, and you do not know why.", "stop close to a tree and hold still"]
	if int(info["known"]) >= int(info["known_most"]):
		return ["You have watched a whole year go round. All of this went on before you came, and it goes on when you leave.", "stay as long as you like, or press H to fly home"]
	var waits: String = "The bay will look different in another season." if info["seasons"].has(false) else "What you have not seen yet happens at another hour."
	return [waits, "press T to let time pass, or press H to fly home"]
