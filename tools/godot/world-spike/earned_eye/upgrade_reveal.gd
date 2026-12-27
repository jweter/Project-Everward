extends Control
## The upgrade screen (docs/UPGRADE_REVEAL_MK1.md): the probe, or whatever was built on, stands
## in a dark hall; the new part flies in and locks on with the horns; then what it changed is
## drawn beside it, before and after. Time in the game stands still meanwhile. It fills the
## screen, so it never lies over a button that could still be pressed.
signal closed_all
const Look := preload("res://earned_eye/interface_theme.gd")
const Studio := preload("res://earned_eye/upgrade_studio.gd")
const Subject := preload("res://earned_eye/upgrade_subject.gd")
const Facts := preload("res://earned_eye/upgrade_facts.gd")
const Compare := preload("res://earned_eye/upgrade_compare.gd")
const GOLD := Color("ffd98a")
const DESIGN := Vector2(1280, 720)
const GUARD_S := 0.35          # a click meant for what was here before does not count
const SIDE := 392.0            # the column of words, in design pixels
const EDGE := 44.0
## Darkens the side the words stand on, and the corners.
const VEIL := """
shader_type canvas_item;
uniform float words = 0.66;
uniform float open = 1.0;
void fragment() {
	float side = smoothstep(words - 0.13, words + 0.03, UV.x)*0.93;
	vec2 q = UV - 0.5;
	float corner = smoothstep(0.35, 0.85, length(q))*0.55;
	COLOR = vec4(0.030, 0.042, 0.056, max(side, corner)*open);
}
"""

var host: Node
var studio: Studio
var active := false
var time := 0.0
var lock_s := 1.41
var hits: Array = [1.41]
var wins: Array = []
var at := 0                    # which of the wins is shown
var win := {}
var subject := {}
var before := false            # the player holds the view without the part
var skipped := false
var was_running := true
var feed_picture: Texture2D
var feed_gain := 1.0
var unit := 1.0
var pull := 0.0                # how much of the way back to the whole thing
var dragging := false
var on_next: Callable          # tells the show to play the fanfare for the next one
var screen: TextureRect
var veil: ColorRect
var marks: Control
var column: VBoxContainer
var kicker: Label
var title: Label
var line: Label
var rule: ColorRect
var compare_title: Label
var compare: Compare
var now_text: Label
var try_box: HBoxContainer
var try_tag: Label
var try_text: Label
var buttons: HBoxContainer
var go_on: Button
var look_before: Button
var labels: Array[Label] = []

func mount(eye: Node) -> void:
	host = eye
	name = "UpgradeReveal"
	theme = Look.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	studio = Studio.new()
	add_child(studio)
	var back := ColorRect.new()
	back.color = Color("0a0e13")
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen = TextureRect.new()
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.stretch_mode = TextureRect.STRETCH_SCALE
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil = ColorRect.new()
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.material = Studio.painted(VEIL)
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	marks = Control.new()
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marks.draw.connect(draw_marks)
	add_child(marks)
	marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column = VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	kicker = text(15, GOLD)
	title = text(46, Color.WHITE, true)
	line = text(18, Look.INK)
	rule = ColorRect.new()
	rule.color = Color(GOLD, 0.55)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(rule)
	compare_title = text(15, Look.MUTED)
	compare = Compare.new()
	column.add_child(compare)
	now_text = text(18, Look.INK, true)
	try_box = HBoxContainer.new()
	try_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(try_box)
	try_tag = text(14, Look.BASALT, true, try_box)
	try_tag.autowrap_mode = TextServer.AUTOWRAP_OFF
	try_tag.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	try_tag.text = "TRY IT"
	try_text = text(17, Look.AMBER, false, try_box)
	try_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons = HBoxContainer.new()
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(buttons)
	look_before = Button.new()
	look_before.text = "Without it   B"
	look_before.focus_mode = Control.FOCUS_NONE
	look_before.toggle_mode = true
	look_before.toggled.connect(func(on: bool): set_before(on))
	buttons.add_child(look_before)
	go_on = Button.new()
	go_on.theme_type_variation = "PrimaryButton"
	go_on.focus_mode = Control.FOCUS_NONE
	go_on.pressed.connect(advance)
	buttons.add_child(go_on)
	resized.connect(lay_out)
	lay_out.call_deferred()
	hide()
	set_process(false)

func text(pixels: int, color: Color, strong := false, into: Control = null) -> Label:
	var out := Label.new()
	out.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	out.add_theme_color_override("font_color", color)
	if strong:
		out.add_theme_font_override("font", Look.bold())
	out.set_meta("pixels", pixels)
	labels.append(out)
	(into if into != null else column).add_child(out)
	return out

## Everything is measured in design pixels and drawn at the screen's own size, so that
## letters stay sharp on a large screen and fit on a small one.
func lay_out() -> void:
	if size.x < 8.0 or size.y < 8.0:
		return
	unit = clampf(minf(size.x/DESIGN.x, size.y/DESIGN.y), 0.6, 4.0)
	for label in labels:
		label.add_theme_font_size_override("font_size", roundi(float(label.get_meta("pixels"))*unit))
		if label.get_parent() == column:
			label.custom_minimum_size.x = SIDE*unit      # or it asks for one letter a line
	column.add_theme_constant_override("separation", roundi(9*unit))
	column.position = Vector2(size.x - (SIDE + EDGE)*unit, 46.0*unit)
	rule.custom_minimum_size = Vector2(64.0*unit, 2.0*unit)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	compare.unit = unit
	compare.custom_minimum_size = Vector2(SIDE, compare.tall())*unit
	compare.visible = compare.tall() > 0.0
	try_box.add_theme_constant_override("separation", roundi(10*unit))
	var tag := Look.box(Look.AMBER, 8.0*unit, 2.0*unit, roundi(3*unit))
	try_tag.add_theme_stylebox_override("normal", tag)
	for button in [look_before, go_on]:
		button.add_theme_font_size_override("font_size", roundi(17*unit))
		button.custom_minimum_size = Vector2(0, 44.0*unit)
	go_on.custom_minimum_size.x = 196.0*unit
	buttons.add_theme_constant_override("separation", roundi(12*unit))
	buttons.reset_size()
	buttons.position = Vector2(size.x - EDGE*unit - buttons.size.x, size.y - 34.0*unit - buttons.size.y)
	var share := clampf((SIDE + EDGE)*unit/size.x, 0.2, 0.6)
	veil.material.set_shader_parameter("words", 1.0 - share)
	studio.aside = Vector2(-share, 0.0)
	studio.room = Vector2(1.0 - share, 0.90)
	studio.view.size = Vector2i(size) if size.x <= 2560.0 else Vector2i(size*2560.0/size.x)

## Only what deserves a screen of its own, and only when nothing is under way that the
## player would lose sight of.
func fits(id: String) -> bool:
	return not id in Facts.SMALL and not (id.begins_with("idea-") or id.begins_with("body-")) and not Subject.find(host, id).is_empty()

## list: the wins, great ones first. hits: when the horns land.
func open(list: Array, horns: Array) -> void:
	wins = list
	at = 0
	if not active:
		was_running = host.running
		host.running = false
		active = true
		feed_picture = frozen_feed()
	begin(horns)
	show()

func frozen_feed() -> Texture2D:
	if DisplayServer.get_name() == "headless" or host.feed == null or not host.eye_online:
		return null
	var shot: Image = host.feed.get_texture().get_image()
	if shot == null or shot.is_empty():
		return null
	# As bright as the eye shows it: the display shader lifts a dark evening.
	var look: ShaderMaterial = host.image.material as ShaderMaterial
	var exposure: Variant = look.get_shader_parameter("exposure") if look != null else null
	feed_gain = clampf(float(exposure) if exposure != null else 1.0, 0.5, 3.0)
	return ImageTexture.create_from_image(shot)

func begin(horns: Array) -> void:
	win = wins[at]
	hits = horns
	lock_s = hits[0]
	time = 0.0
	skipped = false
	pull = 0.0
	before = false
	look_before.set_pressed_no_signal(false)
	studio.modest(host.graphics_preset == "low")
	subject = Subject.find(host, win["id"])
	studio.put(subject)
	screen.texture = studio.view.get_texture()
	studio.run(true)
	studio.pitch = 0.20
	studio.near = 0.0
	var facts := Facts.of(win["id"])
	kicker.text = String(win.get("kicker", "NEW"))
	title.text = win["title"]
	line.text = win["line"]
	compare_title.text = String(facts["label"]).to_upper()
	compare_title.visible = not compare_title.text.is_empty()
	var shown: Dictionary = win.merged({"gain":feed_gain, "colour":sees_colour()})
	compare.present(shown, feed_picture)
	if compare.chart:
		compare_title.text += "  (A TEST CHART: IT IS DARK OUTSIDE)"
	now_text.text = facts["now"]
	now_text.visible = not now_text.text.is_empty()
	try_text.text = facts["go"]
	try_box.visible = not try_text.text.is_empty()
	go_on.text = "Continue   Space" if at >= wins.size() - 1 else "Next new part   Space"
	look_before.visible = not studio.pieces.is_empty() and not whole_is_new()
	lay_out()
	pose()

func whole_is_new() -> bool:
	return studio.all_new

func sees_colour() -> bool:
	if host.sim == null or not host.sim.has_method("get_colour_filters"):
		return false
	return host.sim.get_colour_filters().get("bands", []).size() == 3

func play(delta: float) -> void:
	if not active:
		return
	# The eye waits too: nobody can see its picture now, and it is the dearest thing to draw.
	host.feed.render_target_update_mode = SubViewport.UPDATE_DISABLED
	host.running = false
	time += delta
	pose()

static func ease_out(t: float) -> float:
	return 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 3.0)

func pose() -> void:
	var since := time - lock_s
	studio.pose(time, lock_s)
	if before:
		studio.show_before(true)
	# In: from the whole thing to where the part goes. After the lock: a slow walk round it,
	# then back far enough to see it as a part of the whole.
	var push := smoothstep(0.10, 0.92, time/lock_s)
	var back := smoothstep(2.2, 5.5, since)
	studio.near = push*(1.0 - 0.52*back) if not whole_is_new() else 0.0
	var start: float = studio.facing()
	studio.yaw = start - 0.95*(1.0 - ease_out(time/(lock_s*1.05))) + (0.10*since if since > 0.0 and not dragging else 0.0)
	studio.pitch = lerpf(0.34, studio.lean(), ease_out(time/lock_s))
	var shake := exp(-since*7.0)*sin(since*61.0) if since > 0.0 else 0.0
	studio.aim(shake)
	screen.modulate.a = smoothstep(0.0, 0.30, time)
	modulate.a = smoothstep(0.0, 0.18, time + (1.0 if at > 0 else 0.0))
	# The words come with the horns: the name on the first, the rest right after.
	column.size = Vector2(SIDE*unit, size.y - 150.0*unit)
	appear(kicker, since, 0.0)
	appear(title, since, 0.0)
	appear(line, since, 0.22)
	appear(rule, since, 0.40)
	var second: float = hits[1] - lock_s - 0.9 if hits.size() > 1 else 0.55
	appear(compare_title, since, second)
	appear(compare, since, second)
	appear(now_text, since, second + 0.55)
	appear(try_box, since, second + 0.90)
	appear(buttons, since, 0.6)
	if since > second:
		compare.step(get_process_delta_time() if is_inside_tree() else 0.016)
	title.pivot_offset = Vector2(0, title.size.y*0.5)
	title.scale = Vector2.ONE*(1.0 + 0.30*exp(-maxf(since, 0.0)*11.0))
	marks.queue_redraw()

func appear(what: Control, since: float, after: float) -> void:
	what.modulate.a = ease_out((since - after)/0.35) if since > after else 0.0

func set_before(on: bool) -> void:
	before = on
	studio.show_before(on)

## Lines and a name in the picture: "goes here" while it is a drawing in light, then what it is.
func draw_marks() -> void:
	if not studio.filled or studio.pieces.is_empty() and not subject.has("spot"):
		return
	var u := unit
	var since := time - lock_s
	var centre := studio.on_picture(studio.spot.get_center())*size
	var font := Look.bold()
	var small := roundi(15*u)
	if since < 0.0:
		var a := smoothstep(0.12, 0.35, time)*smoothstep(-0.05, -0.30, since)
		var r := (54.0 + 10.0*sin(time*9.0))*u
		for k in 4:
			var turn := TAU*k/4.0 + PI*0.25
			marks.draw_arc(centre, r, turn - 0.35, turn + 0.35, 12, Color(Look.ICE, a), 2.5*u, true)
		return
	if subject.has("beams") and not before:
		_beams(since)
	if whole_is_new():
		return
	# From the part to a tag above it, inside the free side of the screen.
	var top := studio.on_picture(studio.named)*size
	var show_a := ease_out((since - 0.5)/0.5)
	var free := size.x - (SIDE + EDGE*1.6)*u
	var text_now := "without it" if before else String(win["title"])
	var wide := font.get_string_size(text_now, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x + 24.0*u
	var tag := Vector2(clampf(top.x + 34.0*u, 20.0*u, free - wide), clampf(top.y - 92.0*u, 26.0*u, size.y - 120.0*u))
	var tone := Look.ICE if before else GOLD
	var foot := Vector2(tag.x + 12.0*u, tag.y + 30.0*u)
	marks.draw_line(top, top.lerp(foot, show_a), Color(tone, 0.9), 1.5*u, true)
	marks.draw_circle(top, 4.0*u, Color(tone, show_a), true, -1.0, true)
	marks.draw_style_box(Look.box(Color(Look.BASALT, 0.88*show_a), 0, 0, roundi(4*u), Color(tone, 0.7*show_a)), Rect2(tag, Vector2(wide, 30.0*u)))
	marks.draw_string(font, tag + Vector2(12.0, 20.5)*u, text_now, HORIZONTAL_ALIGNMENT_LEFT, -1, small, Color(tone, show_a))

## Each new mirror throws its light on the hearth.
func _beams(since: float) -> void:
	var u := unit
	var to: Vector2 = studio.on_picture(subject["beam_to"])*size
	var list: Array = subject["beams"]
	var all := 0.0
	for i in list.size():
		var on := ease_out((since - 0.35 - 0.9*i/list.size())/0.4)
		all += on/list.size()
		if on <= 0.0:
			continue
		var from: Vector2 = studio.on_picture(list[i])*size
		var tip := from.lerp(to, on)
		for layer: Vector2 in [Vector2(9.0, 0.07), Vector2(4.0, 0.14), Vector2(1.4, 0.55)]:
			marks.draw_polyline_colors(PackedVector2Array([from, tip]), PackedColorArray([Color(GOLD, layer.y*0.35), Color(1.0, 0.93, 0.76, layer.y)]), layer.x*u, true)
	for k in 6:
		var r := (6.0 + 7.0*k)*u*(1.0 + 0.05*sin(time*11.0 + k))
		marks.draw_circle(to, r, Color(1.0, 0.88, 0.62, 0.16*all*(1.0 - k/7.0)), true, -1.0, true)

## Where the words are, 0..1 of the screen's width: paper does not fall there.
func words_at() -> float:
	return 1.0 - (SIDE + EDGE*1.4)*unit/maxf(size.x, 1.0)

func advance() -> void:
	if time < lock_s:
		skip()
		return
	if at < wins.size() - 1:
		at += 1
		begin(on_next.call(wins[at]) if on_next.is_valid() else [1.41])
	else:
		close()

## Straight to the part in its place.
func skip() -> void:
	skipped = true
	time = lock_s
	pose()

func close() -> void:
	if not active:
		return
	active = false
	hide()
	studio.run(false)
	studio.clear()
	feed_picture = null
	host.running = was_running
	if host.eye_online:
		host.feed.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	closed_all.emit()

func _input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventMouseMotion:
		if dragging:
			studio.turned += Vector2(-event.relative.x*0.007, event.relative.y*0.005)
			studio.turned.y = clampf(studio.turned.y, -0.24, 0.9)
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if not event.pressed:
				dragging = false
				return
			if time < GUARD_S:
				get_viewport().set_input_as_handled()
			elif time < lock_s:
				skip()
				get_viewport().set_input_as_handled()
			elif not buttons.get_global_rect().has_point(event.position):
				dragging = true
				get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		# No game key may act while its screen is covered.
		get_viewport().set_input_as_handled()
		if event.keycode == KEY_B:
			if time > lock_s and not event.echo and look_before.visible:
				look_before.button_pressed = event.pressed
			return
		if event.pressed and not event.echo and time >= GUARD_S and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE, KEY_TAB]:
			if event.keycode == KEY_ESCAPE:
				close()
			else:
				advance()
