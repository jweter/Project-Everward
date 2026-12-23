extends SceneTree

func _initialize() -> void:
	var card = preload("res://earned_eye/guidance_card.gd").new()
	root.add_child(card)
	card.source.text = "Purpose\n  BLOCKED: power\n  NEXT: recover"
	card.present()
	var labels = card.stack.get_children()
	var ok = labels.size() == 3 and labels[0].text == "  NEXT: recover" and labels[1].text == "  BLOCKED: power" and labels[2].text == "Purpose"
	card.free()
	quit(0 if ok else 1)
