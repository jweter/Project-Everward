extends SceneTree
## Hunches (docs/HUNCHES_MK1.md): say before a test what it will show. Right ones
## teach the computer, wrong ones cost nothing, and nobody has to make one.
const Scene = preload("res://earned_eye/awakening.tscn")
const Hunches = preload("res://earned_eye/hunches.gd")
var eye: Node
var t: CanvasLayer
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", what)

func settle(seconds: float) -> void:
	for i in int(seconds * 10.0):
		eye.step(0.1)

func state_of(lot: String, id: String) -> String:
	for q in eye.sim.get_research_questions(lot):
		if q["id"] == id:
			return q["state"]
	return ""

func open(lot: String) -> void:
	t.show_module("Research")
	t.research_lot = lot
	t.research_id = "electrical"
	t.refresh()

func test_current() -> void:
	for id in ["inspect", "electrical"]:
		t.press.start(t.research_lot, id, "")
		settle(30.0)
	t.refresh()

func run() -> void:
	eye = Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	await process_frame
	await process_frame
	t = eye.terminal
	var h: Hunches = t.hunches
	t.menu.show()
	eye.route_optical_power(true)
	for n in 2:
		t.show_module("Recovery")
		t.recovery.cycle_local()
		t.recovery.action.pressed.emit()
		settle(90.0)
	var lots: PackedStringArray = eye.sim.get_research_samples()
	check(lots.size() == 2, "two samples to work with: %s" % [lots])
	check(eye.sim.get_streak("no-such-lot").is_empty(), "no streak without a sample")
	open(lots[0])
	check(h.is_visible_in_tree() and h.row.visible and h.look in Hunches.STREAKS, "the question stands above the test: " + h.clue.text)
	check(not h.expects.visible, "the computer keeps quiet until it has learned")
	var plain: String = eye.capture_opening_checkpoint()
	check(not JSON.parse_string(plain).has("hunches"), "a save without hunches is as it always was")
	# Changing one's mind, and taking it back.
	h.picks["carries"].pressed.emit()
	check(h.calls.size() == 1 and h.calls[0]["says"] == "carries" and h.picks["carries"].button_pressed, "a hunch is noted")
	h.picks["blocks"].pressed.emit()
	check(h.calls.size() == 1 and h.calls[0]["says"] == "blocks" and not h.picks["carries"].button_pressed, "and can be changed")
	h.picks["blocks"].pressed.emit()
	check(h.calls.is_empty(), "and taken back")
	# The first hunch is made to be right, the second to be wrong: read the truth from a twin.
	h.picks["blocks"].pressed.emit()
	var save: String = eye.capture_opening_checkpoint()
	test_current()
	check(state_of(lots[0], "electrical") == "investigated", "the test ran: " + t.press.note)
	var came := Hunches.truth(t.rock_evidence[lots[0]])
	check(h.calls[0]["came"] == (Hunches.RIGHT if came == "blocks" else Hunches.WRONG), "the answer is compared: " + came)
	check(h.verdict(lots[0]) in t.press.log[-1], "the log says how it came out: " + t.press.log[-1])
	check(h.visible and not h.row.visible, "the answer stays, the question goes: " + h.ask.text)
	h.say("carries")
	check(h.calls.size() == 1 and h.calls[0]["says"] == "blocks", "no hunch after the fact")
	# The same game, and this time the other answer.
	check(eye.restore_opening_checkpoint(save) and h.calls.size() == 1 and h.calls[0]["came"] == Hunches.OPEN, "an open hunch comes back with the save")
	open(lots[0])
	h.picks["carries"].pressed.emit()
	test_current()
	check(h.calls[0]["came"] == (Hunches.RIGHT if came == "carries" else Hunches.WRONG), "the other answer comes out the other way")
	check(state_of(lots[0], "electrical") == "investigated" and not t.press.active, "a hunch changes nothing about the test")
	var scored: String = eye.capture_opening_checkpoint()
	check(eye.restore_opening_checkpoint(scored) and h.record().begins_with("Your hunches: "), "the record comes back: " + h.record())
	t.show_module("Knowledge")
	t.refresh()
	check(h.record() in t.rock_book.count.text, "Knowledge keeps the count: " + t.rock_book.count.text)
	# No hunch: the test runs all the same and nothing is asked afterwards.
	open(lots[1])
	check(h.visible, "the next rock asks again")
	test_current()
	check(state_of(lots[1], "electrical") == "investigated" and not h.visible and h.calls.size() == 1, "nobody has to have a hunch")
	# The third right one teaches the computer.
	check(eye.restore_opening_checkpoint(scored), "back to one rock measured")
	h.load_calls([{"rock": "a", "says": "blocks", "look": "white", "came": 1}, {"rock": "b", "says": "blocks", "look": "white", "came": 1.0}])
	open(lots[1])
	check(not h.learned() and not h.expects.visible, "two are not enough")
	h.load_calls(h.calls + [{"rock": "c", "says": "carries", "look": "black", "came": 1}])
	t.refresh()
	var like: bool = eye.sim.get_streak(lots[0]) == eye.sim.get_streak(lots[1])
	check(h.learned() and h.expects.visible == like, "then it says what it expects, from rocks it has seen: " + h.expects.text)
	check("learned" in h.verdict("c"), "and says that it learned: " + h.verdict("c"))
	check(Hunches.expectation({"carries": 1, "blocks": 3}, "white") == "The computer expects that it blocks current: 3 of 4 rocks with a white streak did.", "it counts what it has seen")
	check(Hunches.expectation({"carries": 0, "blocks": 0}, "black").is_empty() and "cannot tell" in Hunches.expectation({"carries": 1, "blocks": 1}, "black"), "and never pretends to know")
	# Nonsense is refused and changes nothing.
	var before: Array = h.calls.duplicate(true)
	var good := {"rock": "a", "says": "blocks", "look": "white", "came": 1}
	for bad in ["x", [1], [good, good], [good.merged({"says": "maybe"}, true)], [good.merged({"look": "pink"}, true)], [good.merged({"came": 3}, true)], [good.merged({"rock": ""}, true)], [good.merged({"rock": "r".repeat(129)}, true)]]:
		var data: Dictionary = JSON.parse_string(save)
		data["hunches"] = bad
		check(not eye.restore_opening_checkpoint(JSON.stringify(data)), "a broken record is refused: %s" % [bad])
	check(h.calls == before, "a refused save changes nothing")
	check(eye.restore_opening_checkpoint(plain) and h.calls.is_empty(), "an old save has no hunches")
	print("HUNCHES_%s checks=%d" % ["PASS" if failures == 0 else "FAIL", checks])
	quit(1 if failures else 0)
