extends RefCounted
## The one look shared by the onboard computer and the camera HUD. Colour
## carries meaning: amber = something the player can act on, ice = sensed or
## selected data, red = blocked or critical, green = done. Everything else
## stays basalt grey. Headings, buttons and figures are set in the computer's own
## lettering (bake/make_lettering.py); running text stays in the engine's font.

const BASALT := Color("12181f")
const PANEL := Color("1a232d")
const RAISED := Color("283541")
const LINE := Color("41525f")
const INK := Color("e8e4da")
const MUTED := Color("9aa6ad")
const AMBER := Color("e8a95f")
const ICE := Color("8fc7d6")
const RED := Color("f07f6e")
const GREEN := Color("7fca8c")
const BODY := 15
const SMALL := 13
const HEADING := 19
const TITLE := 28
const FIGURE := 24

static var _theme: Theme

static func box(color: Color, pad_x := 10.0, pad_y := 5.0, radius := 6, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	if border.a > 0.0:
		s.border_color = border
		s.set_border_width_all(1)
	return s

static func bold() -> Font:
	return lettering(0.35)

static var _letters: FontFile
static var _cuts := {}
## The computer's own lettering, a little heavier or airier where asked. Signs it
## does not have (arrows, accents) come from the engine's font.
## "MINING TEAM (watched)" reads as "Mining team (watched)". Short names such as CPU stay.
static func calm(words: String) -> String:
	var out := PackedStringArray()
	for word in words.split(" "):
		var letters := word.trim_prefix("(").trim_suffix(",").trim_suffix(")").trim_suffix(":")
		var loud := letters.length() > 1 and letters == letters.to_upper() and letters != letters.to_lower() and not letters in ["CPU", "XRF", "NEXT", "II", "III", "I", "X-RAY"] and not letters.left(1).is_valid_int()
		out.append((word.left(1) if out.is_empty() else word.left(1).to_lower()) + word.substr(1).to_lower() if loud else word)
	return " ".join(out)

static func lettering(weight := 0.0, spread := 0) -> Font:
	if _letters == null:
		_letters = FontFile.new()
		_letters.data = FileAccess.get_file_as_bytes("res://earned_eye/lettering.surf")
		_letters.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		_letters.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
		_letters.fallbacks = [ThemeDB.fallback_font]
	var key := "%.2f|%d" % [weight, spread]
	if not _cuts.has(key):
		var cut := FontVariation.new()
		cut.base_font = _letters
		cut.variation_embolden = weight
		cut.spacing_glyph = spread
		_cuts[key] = cut
	return _cuts[key]

## A plate with a lit upper edge, for the big surfaces of a screen.
static func plate(color := PANEL, pad_x := 16.0, pad_y := 14.0, radius := 10) -> StyleBoxFlat:
	var s := box(color, pad_x, pad_y, radius)
	s.border_width_top = 1
	s.border_color = color.lightened(0.13)
	s.border_blend = false
	return s

static func text(words: String, size_px := BODY, ink := INK, drawn := false) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", ink)
	if drawn:
		label.add_theme_font_override("font", lettering())
	return label

static func theme() -> Theme:
	if _theme == null:
		_theme = _make()
	return _theme

static func _buttons(t: Theme, type: String) -> void:
	t.set_stylebox("normal", type, box(RAISED, 12, 5))
	t.set_stylebox("hover", type, box(RAISED.lightened(0.10), 12, 5, 6, AMBER.darkened(0.35)))
	t.set_stylebox("pressed", type, box(PANEL, 12, 5, 6, AMBER))
	t.set_stylebox("hover_pressed", type, box(PANEL.lightened(0.05), 12, 5, 6, AMBER))
	t.set_stylebox("disabled", type, box(PANEL.lightened(0.02), 12, 5, 6, RAISED))
	var focus := box(Color.TRANSPARENT, 12, 5, 6, ICE)
	focus.draw_center = false
	t.set_stylebox("focus", type, focus)
	t.set_color("font_color", type, INK)
	t.set_color("font_hover_color", type, Color.WHITE)
	t.set_color("font_focus_color", type, INK)
	t.set_color("font_pressed_color", type, AMBER)
	t.set_color("font_hover_pressed_color", type, AMBER)
	# Still readable: a disabled control often explains what is needed next.
	t.set_color("font_disabled_color", type, MUTED.darkened(0.14))
	t.set_font("font", type, lettering())
	t.set_font_size("font_size", type, 17)
	t.set_constant("h_separation", type, 9)
	t.set_constant("icon_max_width", type, 22)

## The engine's own empty box is nearly black, so on these panels it could not be seen.
static func tick_box(ticked: bool, ink: Color) -> ImageTexture:
	var picture := Image.create(18, 18, false, Image.FORMAT_RGBA8)
	picture.fill_rect(Rect2i(1, 1, 16, 16), ink)
	picture.fill_rect(Rect2i(3, 3, 12, 12), BASALT)
	if ticked:
		picture.fill_rect(Rect2i(5, 5, 8, 8), ink)
	return ImageTexture.create_from_image(picture)

static func _make() -> Theme:
	var t := Theme.new()
	t.default_font_size = BODY
	t.set_color("font_color", "Label", INK)
	t.set_constant("line_spacing", "Label", 2)
	for type in ["Button", "OptionButton"]:
		_buttons(t, type)
	for type in ["CheckBox", "CheckButton"]:
		_buttons(t, type)
		t.set_stylebox("normal", type, box(Color.TRANSPARENT, 6))
		t.set_stylebox("pressed", type, box(Color.TRANSPARENT, 6))
		t.set_stylebox("hover_pressed", type, box(RAISED, 6))
		t.set_stylebox("disabled", type, box(Color.TRANSPARENT, 6))
	for ticked in [false, true]:
		var state := "checked" if ticked else "unchecked"
		t.set_icon(state, "CheckBox", tick_box(ticked, AMBER if ticked else MUTED))
		t.set_icon(state + "_disabled", "CheckBox", tick_box(ticked, MUTED.darkened(0.4)))

	t.set_type_variation("PrimaryButton", "Button")
	t.set_stylebox("normal", "PrimaryButton", box(AMBER, 20, 9, 8))
	t.set_stylebox("hover", "PrimaryButton", box(AMBER.lightened(0.18), 20, 9, 8))
	t.set_stylebox("pressed", "PrimaryButton", box(AMBER.darkened(0.15), 20, 9, 8))
	t.set_stylebox("disabled", "PrimaryButton", box(RAISED, 20, 9, 8))
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		t.set_color(state, "PrimaryButton", BASALT)
	t.set_font("font", "PrimaryButton", bold())
	t.set_font_size("font_size", "PrimaryButton", 19)

	t.set_type_variation("NavButton", "Button")
	t.set_stylebox("normal", "NavButton", box(Color.TRANSPARENT, 12, 2, 6))
	t.set_stylebox("hover", "NavButton", box(Color(RAISED, 0.7), 12, 2, 6))
	for state in ["pressed", "hover_pressed"]:
		t.set_stylebox(state, "NavButton", box(AMBER, 12, 2, 6))
		t.set_color("font_" + ("pressed" if state == "pressed" else "hover_pressed") + "_color", "NavButton", BASALT)
		t.set_color("icon_" + ("pressed" if state == "pressed" else "hover_pressed") + "_color", "NavButton", BASALT)
	t.set_color("font_color", "NavButton", INK.darkened(0.12))
	t.set_color("icon_normal_color", "NavButton", MUTED)
	t.set_color("icon_hover_color", "NavButton", INK)

	# A row in a list: quiet until it is chosen.
	t.set_type_variation("RowButton", "Button")
	t.set_stylebox("normal", "RowButton", box(Color(RAISED, 0.35), 12, 8, 8))
	t.set_stylebox("hover", "RowButton", box(Color(RAISED, 0.8), 12, 8, 8))
	for state in ["pressed", "hover_pressed"]:
		t.set_stylebox(state, "RowButton", box(RAISED, 12, 8, 8, AMBER))
	t.set_color("font_pressed_color", "RowButton", INK)
	t.set_color("font_hover_pressed_color", "RowButton", Color.WHITE)
	t.set_type_variation("BareButton", "Button")
	t.set_stylebox("normal", "BareButton", box(Color.TRANSPARENT, 10, 5, 6))

	t.set_type_variation("MutedLabel", "Label")
	t.set_color("font_color", "MutedLabel", MUTED)
	t.set_font_size("font_size", "MutedLabel", SMALL)
	t.set_type_variation("HeadingLabel", "Label")
	t.set_font("font", "HeadingLabel", bold())
	t.set_font_size("font_size", "HeadingLabel", HEADING)
	t.set_type_variation("TitleLabel", "Label")
	t.set_font("font", "TitleLabel", lettering())
	t.set_font_size("font_size", "TitleLabel", TITLE)
	t.set_type_variation("FigureLabel", "Label")
	t.set_font("font", "FigureLabel", lettering())
	t.set_font_size("font_size", "FigureLabel", FIGURE)

	t.set_stylebox("panel", "PanelContainer", plate(PANEL, 14, 10))
	t.set_type_variation("KeyCap", "PanelContainer")
	t.set_stylebox("panel", "KeyCap", box(RAISED, 7, 1, 5, LINE))

	t.set_stylebox("normal", "LineEdit", box(BASALT, 10, 5, 4, RAISED))
	t.set_stylebox("focus", "LineEdit", box(Color.TRANSPARENT, 10, 5, 4, ICE.darkened(0.3)))
	t.set_stylebox("panel", "ItemList", box(BASALT, 6, 6, 4, RAISED))
	t.set_stylebox("focus", "ItemList", box(Color.TRANSPARENT, 6, 6, 4, ICE.darkened(0.3)))
	for state in ["selected", "selected_focus", "hovered_selected", "hovered_selected_focus"]:
		t.set_stylebox(state, "ItemList", box(RAISED.lightened(0.05), 4, 2, 3))
	t.set_stylebox("hovered", "ItemList", box(PANEL, 4, 2, 3))
	t.set_color("guide_color", "ItemList", Color.TRANSPARENT)
	t.set_font_size("font_size", "ItemList", 14)
	t.set_constant("v_separation", "ItemList", 5)

	t.set_stylebox("background", "ProgressBar", box(RAISED, 0, 0, 4))
	t.set_stylebox("fill", "ProgressBar", box(ICE, 0, 0, 4))

	var track := box(Color.TRANSPARENT, 4, 4, 4)
	t.set_stylebox("scroll", "VScrollBar", track)
	t.set_stylebox("grabber", "VScrollBar", box(LINE, 4, 4, 4))
	t.set_stylebox("grabber_highlight", "VScrollBar", box(MUTED.darkened(0.3), 4, 4, 4))
	t.set_stylebox("grabber_pressed", "VScrollBar", box(AMBER, 4, 4, 4))

	t.set_stylebox("panel", "FoldableContainer", box(PANEL, 14, 10, 8))
	for state in ["title_panel", "title_hover_panel", "title_collapsed_panel", "title_collapsed_hover_panel"]:
		t.set_stylebox(state, "FoldableContainer", box(RAISED if state.contains("hover") else PANEL.lightened(0.05), 14, 8, 8))
	t.set_font("font", "FoldableContainer", bold())
	t.set_font_size("font_size", "FoldableContainer", 17)
	t.set_color("font_color", "FoldableContainer", INK)
	t.set_color("hover_font_color", "FoldableContainer", Color.WHITE)
	t.set_color("collapsed_font_color", "FoldableContainer", MUTED)

	t.set_stylebox("panel", "PopupMenu", box(PANEL, 6, 6, 4, LINE))
	t.set_stylebox("hover", "PopupMenu", box(RAISED, 6, 3, 3))
	t.set_color("font_color", "PopupMenu", INK)
	t.set_stylebox("panel", "TooltipPanel", box(BASALT, 10, 6, 4, LINE))
	t.set_color("font_color", "TooltipLabel", INK)
	t.set_stylebox("panel", "AcceptDialog", box(PANEL, 14, 12, 0))

	t.set_constant("separation", "HBoxContainer", 10)
	t.set_constant("separation", "VBoxContainer", 8)
	t.set_constant("h_separation", "GridContainer", 8)
	t.set_constant("v_separation", "GridContainer", 6)
	t.set_constant("h_separation", "HFlowContainer", 8)
	t.set_constant("v_separation", "HFlowContainer", 6)
	return t

## Godot writes a tooltip on one line however long it is. Give long ones a width to
## wrap in, so they stay on the screen and off the text beside them.
const TOOLTIP_WIDTH := 380.0
static func wrap_tooltips(tree: SceneTree) -> void:
	if not tree.node_added.is_connected(_wrap_tooltip):
		tree.node_added.connect(_wrap_tooltip)

static func _wrap_tooltip(node: Node) -> void:
	if node is Label and node.theme_type_variation == "TooltipLabel" and node.get_combined_minimum_size().x > TOOLTIP_WIDTH:
		node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		node.custom_minimum_size.x = TOOLTIP_WIDTH
		node.size.x = TOOLTIP_WIDTH
