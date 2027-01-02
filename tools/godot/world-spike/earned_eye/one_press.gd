extends RefCounted
## One press in Research does a whole stage: it loads the sample, fits or takes
## off the tool, switches the circuits and runs the tests one after another
## (owner, Dec 26: "there are entirely too many steps"). It uses the same
## commands and gates as the buttons, so it can do nothing a player could not.
## After each result it asks the goal what comes next and stops when that is
## another sample or another stage. Not saved: after a load, press again.
const Plain = preload("res://earned_eye/plain_words.gd")
const Guide = preload("res://earned_eye/purpose_guidance.gd")
const Consumption = preload("res://earned_eye/consumption_warnings.gd")

## Tests that belong together, with the words on the button: at the start and
## when some of them are done already.
const STAGES := {
	"look": {"tests":["inspect","electrical","thermal","bias_pulse","drop_test","tap_test","measure_density","scan_xrf"],"start":"Run the harmless tests","go_on":"Run the harmless tests"},
	"press": {"tests":["crush","higher_load"],"start":"Press it until it breaks or holds","go_on":"Press it harder"},
	"part": {"tests":["melt","refine","qualify_electrical","form_electrical","inspect_electrical"],"start":"Melt it and make the part","go_on":"Go on making the part"},
	"glass": {"tests":["melt","cast_blank","qualify_lens","measure_filter"],"start":"Melt it and cast the glass","go_on":"Go on with the glass"},
	"lens": {"tests":["form_lens","inspect_lens","install_lens"],"start":"Make and fit the lens","go_on":"Go on with the lens"},
	"colour": {"tests":["coat_filters"],"start":"Coat the glass and see in colour","go_on":"Coat the glass and see in colour"},
	"filter": {"tests":["cut_filter","install_filter"],"start":"Cut and fit the filter","go_on":"Fit the filter"},
	"collector": {"tests":["qualify_pv","form_collector","inspect_collector","install_collector"],"start":"Make and fit the collector","go_on":"Go on with the collector"},
	"drive": {"tests":["qualify_drive","install_drive"],"start":"Test the part and build the drive","go_on":"Build the drive"},
	"gas": {"tests":["outgas_test","capture_gas"],"start":"Warm it and catch the gas","go_on":"Catch the gas"},
	"thruster": {"tests":["form_thruster","test_thruster","install_thruster"],"start":"Make, fire and fit the thruster","go_on":"Go on with the thruster"},
	"scanner": {"tests":["install_xrf","calibrate_xrf"],"start":"Build and check the scanner","go_on":"Check the scanner"},
}
const SHORT := {"inspect":"look at it","electrical":"resistance","thermal":"heat","bias_pulse":"bias pulse","drop_test":"timed drop","tap_test":"tap","measure_density":"density","scan_xrf":"X-ray scan",
	"crush":"250 N","higher_load":"more force","melt":"melt","refine":"refine","qualify_electrical":"check the current","form_electrical":"form","inspect_electrical":"check the part",
	"cast_blank":"cast","qualify_lens":"check how clear it is","measure_filter":"check its colour","form_lens":"grind","inspect_lens":"check the lens","install_lens":"fit","cut_filter":"cut","install_filter":"fit","coat_filters":"coat it for red, green and blue",
	"qualify_pv":"check its light response","form_collector":"form","inspect_collector":"check its power","install_collector":"fit","qualify_drive":"check its pull","install_drive":"build",
	"outgas_test":"warm it and weigh the gas","capture_gas":"heat it and keep the gas","form_thruster":"machine","test_thruster":"fire","install_thruster":"fit","install_xrf":"build","calibrate_xrf":"check"}
## Goals that need glass; every other goal that melts a rock wants an electrical part.
const GLASS_GOALS := ["optics","lens","fine-eye","colour-eye"]
const SINGLE := "Run this test"
const CELL_TESTS := "Run all the cell tests"
## So that each result can be read before the next test starts.
const PAUSE_S := 2.5
const SETUPS := 12
## A made part goes straight on into what it was made for.
const GOES_ON := {"part":["collector","drive","thruster"], "glass":["lens"], "look":["gas"]}

var t: CanvasLayer
var active := false
var lot := ""
var id := ""
var stage := ""
var goal := ""
var cell := ""             # a battery cell on the bench instead of a sample
var running := false       # the test was accepted and its work is going on
var wait := 0.0
var setups := 0
var charged := false       # slept for this test already
var log: Array[String] = []
var note := ""

func _init(terminal: CanvasLayer) -> void:
	t = terminal

static func stage_of(test: String, for_goal: String) -> String:
	if test == "melt":
		return "glass" if for_goal in GLASS_GOALS else "part"
	for key in STAGES:
		if test in STAGES[key]["tests"]:
			return key
	return ""

## The goal the card is working on, when the chosen sample and test are its next step.
func goal_here() -> String:
	var g: Dictionary = t.card
	var target: Dictionary = g.get("target", {})
	if target.get("lot", "") != t.research_lot or target.get("question_id", "") != t.research_id:
		return ""
	return goal_of(g)

func goal_of(g: Dictionary) -> String:
	if g.has("alternative_reason"):
		return ""
	return String(g.get("suggested_project", {}).get("id", t.chosen_id))

static func label(test: String, for_goal: String) -> String:
	var key := stage_of(test, for_goal)
	if for_goal.is_empty() or key.is_empty():
		return SINGLE
	if key == "look" and for_goal == "battery":
		return "Run the four tests on every rock"
	return STAGES[key]["start" if test == STAGES[key]["tests"][0] or key == "look" else "go_on"]

## What the press will do, and what it uses up, before it is pressed.
static func promise(test: String, for_goal: String) -> String:
	var key := stage_of(test, for_goal)
	if for_goal.is_empty() or key.is_empty():
		return "One press sets everything up and runs it."
	var tests: Array = STAGES[key]["tests"]
	if key == "look":
		return "One press runs every harmless test your goal needs on this sample, and sets each one up." if for_goal != "battery" else "One press looks at each rock and measures its resistance, heat and bias pulse. None of it harms them."
	var ahead: Array = tests.slice(tests.find(test))
	var text := "One press does all of it: %s%s. It sleeps first when the battery is low, and stops if a result changes the plan." % [", ".join(ahead.map(func(one): return SHORT[one])), ", then builds it in" if GOES_ON.has(key) else ""]
	if ahead.any(func(one): return Consumption.WARNINGS.has(one)):
		text += " It uses the material up."
	elif ahead.any(func(one): return Consumption.CHANGES.has(one)):
		text += " It may break the sample."
	return text

## The chosen test can run now, or everything it lacks is something one press can do.
func possible(q: Dictionary) -> bool:
	if active or q.is_empty() or not t.research_available():
		return false
	return q["state"] == "ready" or q["state"] == "blocked" and not setup_for(q).is_empty()

func setup_for(q: Dictionary) -> String:
	return t.research_setup_step({"state":q["state"],"reason":q["explanation"],"lot":t.research_lot if not active else lot,"question_id":q["id"]})

func start(for_lot: String, test: String, for_goal: String) -> void:
	lot = for_lot
	goal = for_goal
	stage = stage_of(test, goal) if not goal.is_empty() else ""
	cell = ""
	begin(test)

func start_cell(lot_of_cell: String) -> void:
	lot = ""
	cell = lot_of_cell
	begin("")

func begin(test: String) -> void:
	id = test
	active = true
	running = false
	wait = 0.0
	setups = 0
	log = []
	note = ""

func stop(why: String) -> void:
	if not active:
		return
	active = false
	running = false
	note = Plain.tidy(why)
	if cell.is_empty():
		t.research_message = note
	else:
		t.cell_lab.last_result = note
	t.refresh()

func question() -> Dictionary:
	for q in t.host.sim.get_research_questions(lot):
		if q["id"] == id:
			return q
	return {}

## Called with every step of the game, menu open or not.
func advance(delta: float) -> void:
	if not active:
		return
	var sim: Object = t.host.sim
	if not t.research_available():
		stop("Stopped: the computer is off.")
		return
	if not sim.get_phase_cycle().is_empty():
		return
	wait -= delta
	if wait > 0.0:
		return
	if t.recovery != null and t.recovery.state not in ["idle","complete"]:
		stop("Stopped: the arm is needed for another job.")
		return
	if not cell.is_empty():
		advance_cell()
		return
	var arm: Dictionary = sim.get_arm_state(0)
	if arm.get("deploying", false) or arm.get("stowing", false):
		return
	var q := question()
	if q.is_empty():
		stop("Stopped: that test is no longer possible.")
	elif q["state"] == "investigated" or running and q["state"] != "ready":
		# A sample that stood 750 N can be pressed harder still, so its question stays open.
		finish_test(q)
	elif running:
		stop("Stopped: %s was cut short. Press again to repeat it." % String(q["question"]).trim_suffix("?"))
	elif charge_first(q):
		pass
	elif q["state"] == "ready":
		charged = false
		var result: Dictionary = sim.run_research_question(lot, id)
		if not result["accepted"]:
			stop("Stopped. Refused: " + String(result["refusal"]))
			return
		running = true
		t.refresh()
	else:
		set_up(q)

## Heating on a low battery stops half done, so the press sleeps first and wakes
## the same circuits, as the button in Power does. Once for each test.
func charge_first(q: Dictionary) -> bool:
	if charged or not Guide.needs_charge({"question_id":id, "reason":q["explanation"], "work_j":q.get("work_j", 0.0)}, t.host.survival_energy()):
		return false
	if not String(t.host.sim.get_campaign_crusher_lot()).is_empty():
		return t.host.sim.release_campaign_crusher()
	var before: float = t.host.sim.get_stored_energy_j()
	var from: int = t.host.sim.get_tick()
	t.power_screen.sleep_to_target()
	charged = true
	if t.host.sim.get_stored_energy_j() <= before:
		return false
	var words := "✓ Slept %s in the sun: the battery is at %.0f%%." % [t.power_screen.minutes(float(t.host.sim.get_tick() - from)/1.0e6), 100.0*t.host.sim.get_stored_energy_j()/t.host.sim.get_energy_capacity_j()]
	log.append(words)
	t.research_message = words
	wait = PAUSE_S
	t.refresh()
	return true

func set_up(q: Dictionary) -> void:
	setups += 1
	var next := setup_for(q)
	var ok := false
	if setups <= SETUPS and not next.is_empty():
		match next:
			"Unfold arm": ok = t.host.sim.toggle_arm(0)
			"Fit tool", "Remove tool":
				var fitted: bool = t.host.sim.get_arm_state(0).get("tool_attached", false)
				t.recovery.fit_tool()
				ok = t.host.sim.get_arm_state(0).get("tool_attached", false) != fitted
			_: ok = t.quick_setup(next, lot)
	if not ok:
		stop("Stopped before \"%s\": %s" % [q["question"], Plain.reason(String(q["explanation"]))])

func finish_test(q: Dictionary) -> void:
	running = false
	setups = 0
	wait = PAUSE_S
	var found := String(q["explanation"]) if q["state"] == "investigated" else "It held."
	log.append("✓ %s%s %s" % [q["question"], "" if String(q["question"]).ends_with("?") else ":", Plain.tidy(found)])
	t.refresh()
	var told: String = t.hunches.verdict(lot) if id == "electrical" else ""
	if not told.is_empty():
		log[-1] = log[-1].trim_suffix(".") + ". " + told
	t.research_message = log[-1]
	t.refresh()
	t.press_asking = true
	var g: Dictionary = t.guidance_state()
	t.press_asking = false
	var target: Dictionary = g.get("target", {})
	# 750 N is as far as it goes by itself: a sample that held may be wanted whole.
	if goal.is_empty() or stage.is_empty() or id == "higher_load":
		stop("Done. " + log[-1])
	elif g.get("module", "") == "goal_research" and goal_of(g) == goal and next_stage(target) \
			and (target["lot"] == lot or goal == "battery" and stage == "look"):
		lot = target["lot"]
		id = target["question_id"]
		t.research_lot = lot
		t.research_id = id
		t.refresh()
	else:
		stop("Done: %d test%s. %s" % [log.size(), "" if log.size() == 1 else "s", log[-1]] if g.get("module", "") != "Power" else String(g["text"]))

func next_stage(target: Dictionary) -> bool:
	var key := stage_of(String(target.get("question_id", "")), goal)
	if key in GOES_ON.get(stage, []) and lot == target.get("lot", ""):
		stage = key
	return key == stage

## Measure, two rounds of charging, then the heat check; or fitting a finished battery.
static func next_cell_test(c: Dictionary) -> String:
	if c.get("module_manufactured", false):
		return "" if c.get("module_installed", false) else "install_battery"
	if int(c.get("measured_tick", 0)) <= 0:
		return "measure"
	if int(c.get("cycles", 0)) < 2:
		return "discharge" if c.get("charged", false) else "charge"
	return "" if c.get("thermal_tested", false) else "thermal"

func advance_cell() -> void:
	var record := {}
	for c in t.host.sim.get_test_cells():
		if c["lot"] == cell:
			record = c
	id = next_cell_test(record) if not record.is_empty() else ""
	if id.is_empty():
		var fitted: bool = record.get("module_installed", false)
		stop("The battery is fitted." if fitted else "Done: this cell qualifies for a battery." if record.get("qualified_candidate", false) else "Done, but this cell failed. Build another from other rocks.")
		return
	var why: String = t.host.sim.get_cell_step_blocker(cell, id)
	if not why.is_empty() or not t.host.sim.run_cell_step(cell, id):
		stop("Stopped before \"%s\": %s" % [id.replace("_", " "), Plain.reason(why)])
		return
	log.append("✓ " + id.replace("_", " ").capitalize())
	t.cell_lab.last_result = "\n".join(log)
	wait = PAUSE_S
	t.refresh()
