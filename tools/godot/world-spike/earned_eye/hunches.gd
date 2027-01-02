extends VBoxContainer
## Before a rock is tested for current, the player may say what will come out
## (docs/HUNCHES_MK1.md). The clue is its streak, the mark it leaves on a white tile:
## ores tend to mark it black and plain stone white, though some rocks break the rule.
## A wrong hunch costs nothing. Nobody has to make one. After three right ones the
## computer has learned to look too, and says what it expects of a new rock.
const Look = preload("res://earned_eye/interface_theme.gd")
const Identity = preload("res://earned_eye/material_identity.gd")
const SAYS := ["carries", "blocks"]
const STREAKS := {"black": Color(0.10, 0.10, 0.11), "brown": Color(0.50, 0.28, 0.15), "white": Color(0.80, 0.78, 0.73)}
const LEARNS_AT := 3
const MOST := 400
enum {OPEN, RIGHT, WRONG}

signal called

var calls: Array = []          # {rock, says, look, came}, oldest first; travels in the save
var sim: Object
var rock := ""
var chip: Control
var look := ""
var clue: Label
var ask: Label
var row: HFlowContainer
var picks := {}
var expects: Label

func _init() -> void:
	add_theme_constant_override("separation", 6)
	hide()
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	add_child(top)
	chip = Control.new()
	chip.custom_minimum_size = Vector2(96, 72)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.draw.connect(draw_chip)
	top.add_child(chip)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(words)
	ask = Look.text("", 17, Look.INK, true)
	clue = Look.text("", 15, Look.MUTED)
	expects = Look.text("", 15, Look.ICE)
	for label: Label in [ask, clue, expects]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.add_child(label)
	row = HFlowContainer.new()
	add_child(row)
	for says: String in SAYS:
		var pick := Button.new()
		pick.toggle_mode = true
		pick.text = "It carries current" if says == "carries" else "It blocks current"
		pick.tooltip_text = "Your hunch, before the test. A wrong one costs nothing, and you can change it until the test has run."
		pick.pressed.connect(say.bind(says))
		row.add_child(pick)
		picks[says] = pick

static func truth(seen: Dictionary) -> String:
	if not seen.has("resistance_ohm"):
		return ""
	return "carries" if float(seen["resistance_ohm"]) < Identity.CONDUCTS_OHM else "blocks"

func call_on(a_rock: String) -> Dictionary:
	for c in calls:
		if c["rock"] == a_rock:
			return c
	return {}

## Pressing the same answer again takes it back.
func say(says: String) -> void:
	var c := call_on(rock)
	if not c.is_empty():
		if int(c["came"]) != OPEN:
			return
		calls.erase(c)
	if (c.is_empty() or c["says"] != says) and calls.size() < MOST:
		calls.append({"rock": rock, "says": says, "look": look, "came": OPEN})
	called.emit()

## Compares open hunches with whatever has been measured since, by any means.
func settle(evidence: Dictionary) -> void:
	for c in calls:
		if int(c["came"]) == OPEN:
			var came := truth(evidence.get(c["rock"], {}))
			if not came.is_empty():
				c["came"] = RIGHT if came == c["says"] else WRONG

func right() -> int:
	return calls.filter(func(c): return int(c["came"]) == RIGHT).size()

func record() -> String:
	var settled := calls.filter(func(c): return int(c["came"]) != OPEN).size()
	return "Your hunches: %d right of %d" % [right(), settled] if settled > 0 else ""

func learned() -> bool:
	return right() >= LEARNS_AT

## One sentence on how the hunch about this sample came out, for the test log.
func verdict(lot: String) -> String:
	var c := call_on(Identity.rock_of(lot))
	if c.is_empty() or int(c["came"]) == OPEN:
		return ""
	if int(c["came"]) == WRONG:
		return "Not what you expected! " + surprise(c)
	var text := "You called it. %s." % record()
	# Told once: on the hunch that completes the lesson.
	if right() == LEARNS_AT:
		text += " The computer has learned to look the way you do. From now on it tells you what it expects of a new rock."
	return text

static func surprise(c: Dictionary) -> String:
	if c["says"] == "blocks":
		return "It left a %s streak, and it carries current." % c["look"]
	return "It left a %s streak, and it blocks current." % c["look"]

## What the measured rocks that look the same have done: {carries, blocks}.
func tally(evidence: Dictionary, streak: String) -> Dictionary:
	var out := {"carries": 0, "blocks": 0}
	var counted := {}
	for r in sim.get_research_knowledge():
		var known := Identity.rock_of(String(r.get("lot", "")))
		var came := truth(evidence.get(known, {}))
		if not counted.has(known) and not came.is_empty() and sim.get_streak(r["lot"]) == streak:
			counted[known] = true
			out[came] += 1
	return out

static func expectation(seen: Dictionary, streak: String) -> String:
	var all: int = seen["carries"] + seen["blocks"]
	if all == 0:
		return ""
	var kind := "rock%s with a %s streak" % ["" if all == 1 else "s", streak]
	if seen["carries"] == seen["blocks"]:
		return "The computer cannot tell: of %d %s, half carried current." % [all, kind]
	var likely := "carries" if seen["carries"] > seen["blocks"] else "blocks"
	return "The computer expects that it %s current: %d of %d %s did." % [likely, seen[likely], all, kind]

func present(from: Object, lot: String, evidence: Dictionary, busy: bool) -> void:
	sim = from
	rock = Identity.rock_of(lot)
	look = sim.get_streak(lot) if sim.has_method("get_streak") else ""
	var seen: Dictionary = evidence.get(rock, {})
	var c := call_on(rock)
	var came := truth(seen)
	# A rock measured without a hunch has nothing to say here.
	visible = not look.is_empty() and evidence.has(rock) and (came.is_empty() or not c.is_empty())
	if not visible:
		return
	var open := came.is_empty()
	row.visible = open and not busy
	clue.text = "Rubbed on a white tile, it leaves a %s streak." % look
	if open:
		ask.text = "Your hunch: does current run through this rock?" if c.is_empty() or not busy else "Your hunch: it %s current" % c["says"]
	else:
		ask.text = "You called it: it %s current" % came if int(c["came"]) == RIGHT else "A surprise: it %s current" % came
	ask.add_theme_color_override("font_color", Look.INK if open else Look.GREEN if int(c["came"]) == RIGHT else Look.AMBER)
	expects.text = expectation(tally(evidence, look), look) if open and learned() else "" if open else record() + "."
	expects.visible = not expects.text.is_empty()
	for says: String in picks:
		picks[says].set_pressed_no_signal(c.get("says", "") == says)
	chip.queue_redraw()

## The tile, and the mark on it: many thin scratches, thicker where the stone pressed.
func draw_chip() -> void:
	var full := Rect2(Vector2.ZERO, chip.size)
	chip.draw_style_box(Look.box(Color("d9d5cc"), 0, 0, 5), full)
	chip.draw_line(Vector2(5, 3), Vector2(full.size.x - 5.0, 3), Color(1, 1, 1, 0.7), 2.0)
	chip.draw_line(Vector2(5, full.size.y - 2.0), Vector2(full.size.x - 5.0, full.size.y - 2.0), Color(0, 0, 0, 0.25), 3.0)
	var ink: Color = STREAKS.get(look, Color.TRANSPARENT)
	if look == "white":
		ink = ink.darkened(0.10)
	var noise := RandomNumberGenerator.new()
	noise.seed = rock.hash()
	for i in 46:
		var across := noise.randfn(0.0, 0.33)
		var from := full.size * Vector2(0.14, 0.72) + Vector2(4.0, 11.0) * across + Vector2(noise.randf_range(-3.0, 9.0), 0)
		var to := full.size * Vector2(0.86, 0.30) + Vector2(4.0, 11.0) * across - Vector2(noise.randf_range(-3.0, 14.0), 0)
		chip.draw_line(from, to, Color(ink, noise.randf_range(0.2, 0.75)), noise.randf_range(0.8, 2.2), true)

## Hunches travel in the save. Anything else that claims to be one is refused.
static func valid(value: Variant) -> bool:
	if not value is Array or value.size() > MOST:
		return false
	var rocks := {}
	for c in value:
		if not c is Dictionary or not c.get("rock") is String or c["rock"].is_empty() or c["rock"].length() > 128 or rocks.has(c["rock"]):
			return false
		if not c.get("says") in SAYS or not c.get("look") in STREAKS:
			return false
		if not (c.get("came") is float or c.get("came") is int) or not float(c["came"]) in [0.0, 1.0, 2.0]:
			return false
		rocks[c["rock"]] = true
	return true

func load_calls(value: Array) -> void:
	calls = value.duplicate(true)
	for c in calls:
		c["came"] = int(c["came"])
