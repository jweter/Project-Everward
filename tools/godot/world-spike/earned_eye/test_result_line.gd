extends SceneTree
## What the last button did is told at the foot of the onboard computer. It must
## never lie over anything the player can click, on any screen or window size, and
## nothing may move when it comes or goes (owner playtest, December 26).
const Scene = preload("res://earned_eye/awakening.tscn")
const SIZES := [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1366, 700)]
const SHORT := "Circuit updated."
const LONG := "Refused: the arm cannot reach this rock from here.\nDrive closer first, stow both arms, and wait until the probe has stopped. Then choose the rock again in Recovery and press Acquire. The battery holds enough energy for one more try before the sun is up again, and nothing was used."
var checks := 0
var failures := 0
var eye: Node
var t: CanvasLayer

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("RESULT_LINE_FAIL ", label)

func _initialize() -> void:
	call_deferred("run")

func frames(count: int) -> void:
	for i in count:
		await process_frame

## The part of a control that can be seen: scroll areas cut off the rest.
func seen(c: Control) -> Rect2:
	var r := c.get_global_rect()
	var up := c.get_parent()
	while up is Control:
		if up is ScrollContainer or up.clip_contents:
			r = r.intersection(up.get_global_rect())
		up = up.get_parent()
	return r

## Everything on the computer that takes a click, with where it is.
func clickable() -> Dictionary:
	var out := {}
	for c: Control in t.menu.find_children("*", "Control", true, false):
		if c.is_visible_in_tree() and (c is BaseButton or c is ItemList or c is Slider or c is LineEdit or c is TextEdit or c is Tree) and seen(c).has_area():
			out[c] = seen(c)
	return out

func covered(box: Control, targets: Dictionary) -> String:
	for c: Control in targets:
		if c != box and box.get_global_rect().intersects(targets[c]):
			return "%s '%s'" % [c.get_class(), c.text if c is Button else c.name]
	return ""

func run() -> void:
	eye = Scene.instantiate()
	root.add_child(eye)
	if not eye.ready_for_boot:
		check(false, "native binding unavailable")
		finish()
		return
	t = eye.terminal
	eye.route_optical_power(true)
	t.menu.show()
	for size in SIZES:
		root.size = size
		for module in ["Fix_It"] + t.MODULES + ["Map", "Recovery", "Workers", "Together", "Saves"]:
			t.show_module(module)
			await frames(4)
			t.answer_left = 0.0
			await frames(3)
			var before := clickable()
			check(before.size() > 10, "%s has buttons at %s" % [module, size])
			for words in [SHORT, LONG]:
				eye.last_command = ""
				await frames(1)
				eye.last_command = words
				await frames(3)
				var where := "%s at %s (%d letters)" % [module, size, words.length()]
				check(t.answer_box.is_visible_in_tree(), "the result shows on " + where)
				var under := covered(t.answer_box, clickable())
				check(under.is_empty(), "the result covers %s on %s" % [under, where])
				check(Rect2(Vector2.ZERO, root.get_visible_rect().size).encloses(t.answer_box.get_global_rect()), "the result is on the screen on " + where)
				var after := clickable()
				var moved := ""
				for c: Control in before:
					if not after.has(c) or not after[c].is_equal_approx(before[c]):
						moved = "%s '%s'" % [c.get_class(), c.text if c is Button else c.name]
				check(moved.is_empty(), "the result moves %s on %s" % [moved, where])
			check(t.answer_text.tooltip_text == LONG, "a result that is too long can be read in full on " + module)
	t.answer_left = 0.0
	await frames(2)
	check(not t.answer_box.visible and t.selected_label.visible, "the active project comes back")
	# The receipt of a bug report is laid over whichever screen is open.
	eye.bug_report.receipt_text.text = "Report 12 saved. Keep playing."
	eye.bug_report.show()
	eye.bug_report.receipt.show()
	eye.bug_report.receipt_left = 100.0
	for size in SIZES:
		root.size = size
		await frames(3)
		check(eye.bug_report.receipt.is_visible_in_tree(), "the receipt shows")
		var under := covered(eye.bug_report.receipt, clickable())
		check(under.is_empty(), "the bug report receipt covers %s at %s" % [under, size])
	finish()

func finish() -> void:
	print("RESULT_LINE checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
