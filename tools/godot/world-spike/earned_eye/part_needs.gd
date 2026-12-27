extends RefCounted
## Which rock a part needs, and which of the player's rocks can be it (owner, Dec 27:
## "I must test 270 more things before I can find what to use to make any part").
## The need comes first. One tested sample speaks for all of its rock, so the list
## holds rocks, never single samples. Reads earned results only.
const Planner = preload("res://earned_eye/engineering_planner.gd")
const Plan = preload("res://earned_eye/engineering_plan.gd")
const Plain = preload("res://earned_eye/plain_words.gd")

const WORDS := {
	"conductor":"rock that carries current once it is refined",
	"insulator":"rock that blocks current once it is refined",
	"clear":"rock that melts into clear glass",
	"hard":"outcrop rock that stands 750 N without breaking"}
## The stage of a plan that looks for it, or uses it up.
const STAGE_NEEDS := {"part":"conductor","conductor":"conductor","insulator":"insulator","glass":"clear","lens":"clear","hard":"hard"}
const GOAL_NEEDS := {"solar":"conductor","propulsion":"conductor","acoustics":"conductor","instrument:metrology":"conductor","instrument:xrf":"conductor",
	"instrument:fragments":"conductor","optics":"clear","lens":"clear"}

static func made_clear(record: Dictionary) -> bool:
	return Plan.question_of(record, "qualify_lens").get("state") == "investigated" and not Plan.lens_dead(record)

## {fits, left, out}: rocks (by their name) that are proven, untried and ruled out.
static func rocks(kind: String, records: Array) -> Dictionary:
	var found := {"fits":[],"left":[],"out":[]}
	var seen := {}
	for record in records:
		var lot := String(record.get("lot", ""))
		var rock := Planner.rock_of(lot)
		# Loose stones tell nothing about the outcrop the fabricator is fed with.
		if lot.is_empty() or seen.has(rock) or kind == "hard" and not lot.begins_with("crash-"):
			continue
		seen[rock] = true
		var same := Planner.same_rock(records, rock)
		var fits := false
		var out := false
		match kind:
			"conductor", "insulator":
				fits = Planner.rock_makes(records, rock, kind)
				out = Planner.rock_never_makes(records, rock, kind)
			"clear":
				fits = same.any(made_clear)
				out = same.any(Plan.lens_dead)
			"hard":
				fits = same.any(func(r): return Planner.positive_value(r.get("no_fracture_at_n")) and float(r["no_fracture_at_n"]) >= 750.0)
				out = same.any(func(r): return Planner.positive_value(r.get("fracture_at_n")) and float(r["fracture_at_n"]) <= 750.0)
		found["fits" if fits else "out" if out else "left"].append(Plain.lot(lot).get_slice(", ", 0))
	return found

static func listed(names: Array) -> String:
	return names[0] if names.size() == 1 else ", ".join(names.slice(0, -1)) + " or " + names[-1]

## What an open plan still has to find, one entry a need: {need, answer, found}.
static func of(stages: Array, records: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var asked := {}
	for one in stages:
		var kind := String(STAGE_NEEDS.get(one["key"], ""))
		if kind.is_empty() or asked.has(kind) or one["state"] == Plan.DONE:
			continue
		asked[kind] = true
		var known := rocks(kind, records)
		var answer := ""
		if not known["fits"].is_empty():
			answer = "USE: %s. It has passed the test." % listed(known["fits"])
		elif not known["left"].is_empty():
			answer = "TRY: %s. One sample of each is enough, because pieces of the same rock behave alike." % listed(known["left"])
		else:
			answer = "You have no rock left to try, so get a new one."
		if not known["out"].is_empty():
			answer += " LEAVE OUT: %s." % listed(known["out"]).replace(" or ", " and ")
		out.append({"need":String(WORDS[kind]),"answer":answer,"found":not known["fits"].is_empty()})
	return out

## The same in one line for the card, while no rock is known to fit.
static func hunt(goal: String, records: Array) -> String:
	var kind := String(GOAL_NEEDS.get(goal, ""))
	if kind.is_empty():
		return ""
	var known := rocks(kind, records)
	if not known["fits"].is_empty() or known["left"].is_empty():
		return ""
	var left: int = known["left"].size()
	return "This needs %s. %s." % [WORDS[kind], "This is the one rock left to try" if left == 1 else "You have %d rocks left to try, and one sample of each is enough" % left]
