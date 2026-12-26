extends RefCounted
## The one look shared by the onboard computer and the camera HUD. Colour
## carries meaning: amber = something the player can act on, ice = sensed or
## selected data, red = blocked or critical, green = done. Everything else
## stays basalt grey. Uses only the engine's built-in font.

const BASALT := Color("12181f")
const PANEL := Color("1a222b")
const RAISED := Color("27323d")
const LINE := Color("3a4855")
const INK := Color("e8e4da")
const MUTED := Color("9aa6ad")
const AMBER := Color("e8a95f")
const ICE := Color("8fc7d6")
const RED := Color("f07f6e")
const GREEN := Color("7fca8c")
const BODY := 15
const SMALL := 13
const HEADING := 17

static var _theme: Theme

static func box(color: Color, pad_x := 10.0, pad_y := 5.0, radius := 4, border := Color.TRANSPARENT) -> StyleBoxFlat:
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
	var f := FontVariation.new()
	f.base_font = ThemeDB.fallback_font
	f.variation_embolden = 0.55
	return f

static func theme() -> Theme:
	if _theme == null:
		_theme = _make()
	return _theme

static func _buttons(t: Theme, type: String) -> void:
	t.set_stylebox("normal", type, box(RAISED))
	t.set_stylebox("hover", type, box(RAISED.lightened(0.10), 10, 5, 4, AMBER.darkened(0.35)))
	t.set_stylebox("pressed", type, box(PANEL, 10, 5, 4, AMBER))
	t.set_stylebox("hover_pressed", type, box(PANEL.lightened(0.05), 10, 5, 4, AMBER))
	t.set_stylebox("disabled", type, box(PANEL.lightened(0.02), 10, 5, 4, RAISED))
	var focus := box(Color.TRANSPARENT, 10, 5, 4, ICE)
	focus.draw_center = false
	t.set_stylebox("focus", type, focus)
	t.set_color("font_color", type, INK)
	t.set_color("font_hover_color", type, Color.WHITE)
	t.set_color("font_focus_color", type, INK)
	t.set_color("font_pressed_color", type, AMBER)
	t.set_color("font_hover_pressed_color", type, AMBER)
	# Still readable: a disabled control often explains what is needed next.
	t.set_color("font_disabled_color", type, MUTED.darkened(0.14))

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
	t.set_stylebox("normal", "PrimaryButton", box(AMBER, 16, 7))
	t.set_stylebox("hover", "PrimaryButton", box(AMBER.lightened(0.18), 16, 7))
	t.set_stylebox("pressed", "PrimaryButton", box(AMBER.darkened(0.15), 16, 7))
	t.set_stylebox("disabled", "PrimaryButton", box(RAISED, 16, 7))
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		t.set_color(state, "PrimaryButton", BASALT)
	t.set_font("font", "PrimaryButton", bold())

	t.set_type_variation("NavButton", "Button")
	t.set_stylebox("normal", "NavButton", box(Color.TRANSPARENT, 12, 3, 0))
	t.set_stylebox("hover", "NavButton", box(RAISED, 12, 3, 0))
	for state in ["pressed", "hover_pressed"]:
		var here := box(RAISED, 12, 3, 0)
		here.border_color = AMBER
		here.border_width_left = 3
		t.set_stylebox(state, "NavButton", here)
	t.set_color("font_color", "NavButton", MUTED.lightened(0.15))

	t.set_type_variation("MutedLabel", "Label")
	t.set_color("font_color", "MutedLabel", MUTED)
	t.set_font_size("font_size", "MutedLabel", SMALL)
	t.set_type_variation("HeadingLabel", "Label")
	t.set_font("font", "HeadingLabel", bold())
	t.set_font_size("font_size", "HeadingLabel", HEADING)

	t.set_stylebox("panel", "PanelContainer", box(PANEL, 12, 8))
	t.set_type_variation("KeyCap", "PanelContainer")
	t.set_stylebox("panel", "KeyCap", box(RAISED, 6, 0, 3, LINE))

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

	t.set_stylebox("background", "ProgressBar", box(RAISED, 0, 0, 2))
	t.set_stylebox("fill", "ProgressBar", box(ICE, 0, 0, 2))

	var track := box(Color.TRANSPARENT, 4, 4, 4)
	t.set_stylebox("scroll", "VScrollBar", track)
	t.set_stylebox("grabber", "VScrollBar", box(LINE, 4, 4, 4))
	t.set_stylebox("grabber_highlight", "VScrollBar", box(MUTED.darkened(0.3), 4, 4, 4))
	t.set_stylebox("grabber_pressed", "VScrollBar", box(AMBER, 4, 4, 4))

	t.set_stylebox("panel", "FoldableContainer", box(PANEL, 12, 8, 4))
	for state in ["title_panel", "title_hover_panel", "title_collapsed_panel", "title_collapsed_hover_panel"]:
		t.set_stylebox(state, "FoldableContainer", box(RAISED if state.contains("hover") else PANEL.lightened(0.04), 10, 5, 4))
	t.set_font("font", "FoldableContainer", bold())
	t.set_font_size("font_size", "FoldableContainer", BODY)
	t.set_color("font_color", "FoldableContainer", INK)
	t.set_color("hover_font_color", "FoldableContainer", Color.WHITE)
	t.set_color("collapsed_font_color", "FoldableContainer", MUTED)

	t.set_stylebox("panel", "PopupMenu", box(PANEL, 6, 6, 4, LINE))
	t.set_stylebox("hover", "PopupMenu", box(RAISED, 6, 3, 3))
	t.set_color("font_color", "PopupMenu", INK)
	t.set_stylebox("panel", "TooltipPanel", box(BASALT, 10, 6, 4, LINE))
	t.set_color("font_color", "TooltipLabel", INK)
	t.set_stylebox("panel", "AcceptDialog", box(PANEL, 14, 12, 0))

	t.set_constant("separation", "HBoxContainer", 8)
	t.set_constant("separation", "VBoxContainer", 6)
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
