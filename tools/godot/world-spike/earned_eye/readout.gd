extends VBoxContainer
## Lays out a plain-text report as headings, aligned values and paragraphs.
## The text stays the single source: this view adds and hides nothing.
const Look = preload("res://earned_eye/interface_theme.gd")
const KEY_WIDTH := 230.0
## Narrow panes set this smaller, so the values keep room.
var key_width := KEY_WIDTH
var kinds: PackedStringArray = []
var cells: Array = []
var shown := ""

static func kind_of(line: String) -> String:
	var t := line.strip_edges()
	if t.is_empty():
		return "gap"
	if t.length() <= 60 and t == t.to_upper() and t != t.to_lower() and not t.contains(": "):
		return "heading"
	var at := t.find(": ")
	if at > 0 and at <= 34 and t.length() - at <= 64:
		return "value"
	return "text"

func present(text: String) -> void:
	if text == shown:
		return
	shown = text
	var lines := text.split("\n")
	var next: PackedStringArray = []
	for line in lines:
		next.append(kind_of(line))
	if next != kinds:
		rebuild(next)
	for i in lines.size():
		var line := lines[i].strip_edges()
		match kinds[i]:
			"value":
				var at := line.find(": ")
				cells[i][0].text = line.left(at)
				cells[i][1].text = line.substr(at + 2)
				var absent := line.substr(at + 2).to_lower() in ["unknown", "unverified", "unidentified", "offline", "not currently available"]
				cells[i][1].add_theme_color_override("font_color", Look.MUTED if absent else Look.INK)
			"heading":
				cells[i][0].text = Look.calm(line)
			"text":
				cells[i][0].text = line

func rebuild(next: PackedStringArray) -> void:
	kinds = next
	cells.clear()
	for child in get_children():
		remove_child(child)
		child.queue_free()
	for kind in kinds:
		if kind == "gap":
			var gap := Control.new()
			gap.custom_minimum_size.y = 4
			add_child(gap)
			cells.append([])
		elif kind == "value":
			var row := HBoxContainer.new()
			add_child(row)
			var key := Label.new()
			key.custom_minimum_size.x = key_width
			if key_width < KEY_WIDTH:
				key.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				key.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			key.add_theme_color_override("font_color", Look.MUTED)
			var value := Label.new()
			value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			row.add_child(key)
			row.add_child(value)
			cells.append([key, value])
		else:
			var label := Label.new()
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			if kind == "heading":
				label.theme_type_variation = "HeadingLabel"
			add_child(label)
			cells.append([label])
