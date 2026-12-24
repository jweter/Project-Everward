extends SceneTree

func _initialize() -> void:
	var card = preload("res://earned_eye/guidance_card.gd").new()
	root.add_child(card)
	card.source.text = "Purpose\n  BLOCKED: power\n  NEXT: recover"
	card.present()
	var labels = card.stack.get_children()
	var ok = labels.size() == 3 and labels[0].text == "  NEXT: recover" and labels[1].text == "  BLOCKED: power" and labels[2].text == "Purpose"
	ok = ok and labels[0].has_theme_color_override("font_color") and labels[1].has_theme_color_override("font_color")
	card.source.text = "Goal\n\nNEXT: scan\n   \nBLOCKED: energy"
	card.present()
	labels = card.stack.get_children()
	ok = ok and labels.size() == 3 and labels[0].text == "NEXT: scan" and labels[1].text == "BLOCKED: energy"
	card.source.text = "Goal only"
	card.present()
	ok = ok and card.stack.get_child_count() == 1 and not card.stack.get_child(0).has_theme_color_override("font_color")
	card.free()
	quit(0 if ok else 1)
