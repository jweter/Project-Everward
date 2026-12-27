extends VBoxContainer
## The job of the moment under the navigation rail: a small live picture, what is
## being done, and how far it is. It has the empty end of the rail to itself, so
## nothing moves or is covered when it comes and goes.
const Look = preload("res://earned_eye/interface_theme.gd")
const WorkNow = preload("res://earned_eye/work_now.gd")
const PICTURE_SHAPE := 9.0/16.0
const ROOM_FOR_PICTURE := 220.0
var host: Node
var screen: TextureRect
var title: Label
var does: Label
var bar: ProgressBar
var left: Label
var work: Dictionary = {}

func mount(eye: Node) -> void:
	host = eye
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	clip_contents = true
	add_theme_constant_override("separation", 4)
	var gap := Control.new()
	gap.custom_minimum_size.y = 10
	add_child(gap)
	screen = TextureRect.new()
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(screen)
	title = _label(Look.INK, Look.BODY)
	bar = ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 8
	add_child(bar)
	left = _label(Look.ICE, Look.SMALL)
	does = _label(Look.MUTED, Look.SMALL)
	hide()

func _label(ink: Color, size_px: int) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", ink)
	label.add_theme_font_size_override("font_size", size_px)
	add_child(label)
	return label

## The scroll area beside it sets the height; the rail never grows for this.
func _get_minimum_size() -> Vector2:
	return Vector2.ZERO

func present(now: Dictionary) -> void:
	work = now
	visible = not now.is_empty()
	if not visible:
		return
	title.text = now["title"]
	does.text = now["does"]
	bar.visible = now["share"] >= 0.0
	bar.value = 100.0*maxf(now["share"], 0.0)
	left.text = WorkNow.left_text(now["left_s"]) if now["left_s"] >= 0.0 else "%.0f%% done" % (100.0*now["share"]) if now["share"] >= 0.0 else ""
	left.visible = not left.text.is_empty()
	# The eye's own picture as it is earned, colour and all; for a test, the model of the fixture.
	var fixture: bool = now["scene"] == "fixture"
	screen.visible = host.eye_online and size.y >= ROOM_FOR_PICTURE
	if not screen.visible:
		return
	screen.custom_minimum_size.y = size.x*PICTURE_SHAPE
	var worker: bool = now["scene"] == "worker"
	screen.texture = host.terminal.process_view.feed.get_texture() if fixture else host.send_off.view.get_texture() if worker else host.feed.get_texture()
	screen.material = null if fixture or worker else host.image.material
	screen.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if fixture or worker else host.image.texture_filter
