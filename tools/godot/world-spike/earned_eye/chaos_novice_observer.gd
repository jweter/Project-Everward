extends RefCounted
## Test-only readout of presented Godot controls. No gameplay commands.
# Read the actual presented controls, not the hidden guidance.source Label.
# The source paths are included separately solely as an independent display oracle.
static func labels_in(node: Node) -> Array[String]:
	var labels: Array[String] = []
	if node is Label and node.is_visible_in_tree():
		labels.append(node.text.strip_edges())
	for child in node.get_children():
		labels.append_array(labels_in(child))
	return labels

static func button(control: Control) -> Dictionary:
	if not (control is Button):
		return {"present":false,"visible":false,"disabled":false,"text":"","hint":""}
	return {"present":true,"visible":control.is_visible_in_tree(),
		"disabled":control.disabled,"text":control.text,"hint":control.tooltip_text}

static func capture(card: Control, source: String) -> Dictionary:
	var paths: Array[String] = []
	var notes: Array[String] = []
	var context: Array[Dictionary] = []
	var authored: Array[String] = []
	for line in source.split("\n"):
		var clean := line.strip_edges()
		if clean.begins_with("NEXT:") or clean.begins_with("NEXT ("):
			authored.append(clean.substr(clean.find(":")+1).strip_edges())
	for child in card.stack.get_children():
		if not (child is CanvasItem) or not child.is_visible_in_tree():
			continue
		var labels := labels_in(child)
		if child is HFlowContainer:
			paths.append(" → ".join(labels))
		else:
			notes.append_array(labels)
			# Semantic note icons expose their topic via a real tooltip.
			for mark in child.get_children():
				if mark is Control and mark.is_visible_in_tree() and mark.tooltip_text in ["Need","Where","First","Blocked"]:
					context.append({"topic":mark.tooltip_text,"text":" ".join(labels)})
	return {"routes":paths,"notes":notes,"context":context,"source_routes":authored,
		"visible":card.is_visible_in_tree(),
		"hint":card.tooltip_text,"button":button(card.button)}
