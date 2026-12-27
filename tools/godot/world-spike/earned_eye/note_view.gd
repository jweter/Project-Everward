extends VBoxContainer
## Shows a plain report the way it is read: its title large, its state as a chip, and
## each "KEY: words" line with a sign in place of the key. The words stay in `source`,
## which the panels write and the tests read; this view hides it and follows it.
const Look = preload("res://earned_eye/interface_theme.gd")
const Icons = preload("res://earned_eye/icons.gd")
## Key as written -> [sign, what the sign means, colour].
const KEYS := {"LIMIT": ["warning", "What holds you back", Look.INK], "WHY NOW": ["question", "Why now", Look.INK], "GAIN": ["star", "What you gain", Look.GREEN], "NEEDS": ["parts", "What it needs", Look.INK], "TRADE-OFF": ["net", "What it costs you", Look.MUTED], "OTHER WAYS": ["arrow", "Other ways", Look.MUTED],
	"WAITING ON": ["clock", "Waiting for", Look.AMBER], "PURPOSE": ["target", "What it is for", Look.ICE], "MATERIAL": ["rock", "Material", Look.MUTED], "WHERE": ["Map", "Where", Look.ICE], "WHY": ["question", "Why", Look.MUTED], "NOW": ["ready", "Now", Look.INK], "WHAT": ["ready", "What happens", Look.MUTED]}
const STATES := {"investigated": ["Done", Look.GREEN], "ready": ["Ready", Look.AMBER], "blocked": ["Something is missing", Look.RED], "future instrument": ["Not in the game yet", Look.MUTED]}

var source: Label
var shown := "-"
var with_title := true

func follow(label: Label, titled := true) -> void:
	source = label
	with_title = titled
	source.hide()
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 5)
	source.add_sibling(self)

func _process(_delta: float) -> void:
	if is_visible_in_tree() and source.text != shown:
		present()

static func chip(words: String, ink: Color) -> Control:
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", Look.box(Color(ink, 0.15), 9, 1, 9, Color(ink, 0.55)))
	plate.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plate.add_child(Look.text(words, 13, ink))
	return plate

## The native record's own wording for a look at a specimen, said plainly.
static func plain(line: String) -> String:
	const PROXY := "Native spherical geometry proxy: diameter "
	if not line.begins_with(PROXY):
		return line
	return "About %.0f cm across. A look alone does not tell what it is made of." % (100.0*line.trim_prefix(PROXY).to_float())

func present() -> void:
	shown = source.text
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var first := with_title
	for raw in shown.split("\n"):
		var line := plain(raw.strip_edges())
		if line.is_empty():
			continue
		if first:
			first = false
			var state := line.get_slice("[", 1).get_slice("]", 0) if line.ends_with("]") else ""
			_title(Look.calm((line.get_slice("  [", 0) if not state.is_empty() else line).replace(" //", ",")).replace("Fix_it", "Fix_It"), state)
			continue
		if STATES.has(line):
			add_child(chip(STATES[line][0], STATES[line][1]))
			continue
		var key := line.get_slice(":", 0).to_upper()
		var words := line.substr(key.length() + 1).strip_edges()
		if KEYS.has(key) and not words.is_empty():
			add_child(row(KEYS[key][0], words.left(1).to_upper() + words.substr(1), KEYS[key][2], KEYS[key][1]))
		else:
			var text := Look.text(line, 15, Look.INK)
			text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			add_child(text)

func _title(words: String, state: String) -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	add_child(head)
	var title := Look.text(words, 21, Look.INK, true)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	if not state.is_empty():
		head.add_child(chip(state.capitalize(), {"CRITICAL": Look.RED, "LIMITING": Look.AMBER, "NEXT": Look.INK, "IMPROVE": Look.ICE}.get(state, Look.MUTED)))

static func row(sign_name: String, words: String, ink: Color, meaning := "") -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 9)
	line.tooltip_text = meaning
	line.mouse_filter = Control.MOUSE_FILTER_PASS
	var mark := Icons.mark(sign_name, 19, ink)
	mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	line.add_child(mark)
	var text := Look.text(words, 15, ink)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	line.add_child(text)
	return line
