extends SceneTree
## Regression: the visible guidance follows the current goal and urgent hints.
const Card = preload("res://earned_eye/guidance_card.gd")
var failures := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("GUIDANCE_FAIL ", label)

func words(node: Node) -> Array[String]:
	var out: Array[String] = []
	if node is Label:
		out.append(node.text)
	for child in node.get_children():
		out.append_array(words(child))
	return out

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var card = Card.new()
	root.add_child(card)
	card.source.text = "Purpose\n  BLOCKED: power\n  NEXT: recover"
	card.present()
	check(card.stack.get_child_count() == 3, "three guidance rows")
	check(words(card.stack.get_child(0)).has("recover"), "next comes first")
	check(words(card.stack.get_child(1)).has("power"), "blocker comes second")
	check(words(card.stack.get_child(2)).has("Purpose"), "purpose follows")
	check(card.button.tooltip_text == "NEXT: recover\nBLOCKED: power", "tooltip preserves action and blocker")
	card.brief = true
	card.source.text = "GOAL: build\nNEXT (2/3): Map → recover"
	card.also = "Worker idle\nFind more rock"
	card.present()
	check(card.stack.get_node_or_null("Also") == null, "ordinary hint hidden on brief card")
	check(is_equal_approx(card.share, 1.0 / 3.0) and card.sign_name == "Map", "current progress and sign")
	card.also_urgent = true
	card.present()
	var hint = card.stack.get_node_or_null("Also")
	check(hint != null, "unchanged hint appears when urgency changes")
	if hint != null:
		var label: Label = hint.get_child(hint.get_child_count() - 1)
		check(label.text.contains("Find more rock"), "urgent recovery text retained")
		check(label.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART, "urgent recovery wraps rather than truncates")
	card.also_urgent = false
	card.present()
	check(card.stack.get_node_or_null("Also") == null, "hint hides when urgency clears")
	card.brief = false
	card.present()
	check(card.stack.get_node_or_null("Also") != null, "full card keeps ordinary hints")
	card.also = ""
	card.source.text = "Goal only"
	card.present()
	check(card.share == -1.0 and card.sign_name == "target", "no stale progress or icon without next step")
	check(card.button.tooltip_text.is_empty(), "no stale tooltip")
	# The compact card must expose even a visible-but-ellipsized purpose
	# in its main tooltip, and a long final action must be allowed to wrap.
	card.brief = true
	var purpose := "NEED: Restore the working optical system to discover the composition before using the material."
	var action := "Run the full qualification experiment before attempting the next physical installation"
	card.source.text = "GOAL: Restore capability\n" + purpose + "\nNEXT: Research → Material → " + action
	card.present()
	check(card.button.tooltip_text.contains(purpose), "brief tooltip includes the visible purpose in full")
	check(card.button.tooltip_text.contains("GOAL: Restore capability"), "brief tooltip retains the goal")
	var final_step: Label = card.stack.get_child(0).get_child(2).get_child(1)
	check(final_step.text == action, "final action remains exact")
	check(final_step.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART, "long final action wraps instead of widening/clipping the card")
	card.size = Vector2(480, 200)
	for i in 5:
		await process_frame
	check(card.size.x <= 480.0, "long instruction does not widen a constrained 480px card")
	check(final_step.get_line_count() > 1, "long final action actually occupies multiple lines")
	check(card.get_global_rect().encloses(final_step.get_global_rect()), "wrapped final action stays inside the card")
	card.free()
	print("GUIDANCE checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
