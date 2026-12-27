extends Control
## Metric plan view of registered sources. Selection never dispatches the arm.
signal source_clicked(index: int)
const Pictures = preload("res://earned_eye/item_pictures.gd")
const Look = preload("res://earned_eye/interface_theme.gd")
const Marks = preload("res://earned_eye/map_marks.gd")
const GRID := Color("#27323d")
const MUTED := Color("#9aa6ad")
const GOLD := Color("#e8a95f")
const MINT := Color("#8fc7d6")
## The chart begins this far ahead of the probe: nothing lies closer.
const NEAR := 2.6
var points: Array[Dictionary] = []
var probe := Vector2.ZERO
var online := false
var selectable := false

func _ready() -> void:
	custom_minimum_size = Vector2(0, 200)
	mouse_filter = Control.MOUSE_FILTER_PASS

func set_readout(available: bool, position: PackedFloat64Array, samples: Array[Dictionary], can_pick: bool = false) -> void:
	online = available
	selectable = online and can_pick
	points.clear()
	if online:
		points.assign(samples)
	probe = Vector2(position[0], position[2]) if online and position.size() == 3 else Vector2.ZERO
	queue_redraw()

# Forward (+X) up. Use the longer axis for the full spread of sources along Z.
func grid_scale() -> float:
	return minf((size.x - 32.0) / 8.0, (size.y - 62.0) / (5.0 - NEAR))

func pixel_of(coord: Vector2) -> Vector2:
	return Vector2(size.x * 0.5, size.y - 28.0) + Vector2(coord.y, NEAR - coord.x) * grid_scale()

func nearest_source(at: Vector2) -> int:
	if not selectable or grid_scale() <= 0.0:
		return -1
	var nearest := -1
	var distance := 10.0
	for item in points:
		var d: float = pixel_of(item.point).distance_to(at)
		if d < distance:
			nearest = item.index
			distance = d
	return nearest

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if nearest_source(event.position) >= 0 else Control.CURSOR_ARROW
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var hit := nearest_source(event.position)
		if hit >= 0:
			accept_event()
			source_clicked.emit(hit)

func label(at: Vector2, caption: String, ink := MUTED, pixels := 13) -> void:
	draw_string(ThemeDB.fallback_font, at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, ink)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#141b22"))
	if not online:
		label(Vector2(16, 32), "Optical feed offline")
		return
	if grid_scale() <= 0:
		return
	for x in range(3, 6):
		draw_line(pixel_of(Vector2(x, -4)), pixel_of(Vector2(x, 4)), Color(GRID, 0.6))
	for z in range(-4, 5):
		draw_line(pixel_of(Vector2(NEAR, z)), pixel_of(Vector2(5, z)), Color("#3a4652") if z == 0 else GRID)
	# The arm's reach from where the probe is parked.
	var p := pixel_of(probe).clamp(Vector2(12, 12), size - Vector2(12, 16))
	Marks.dart(self, p, 0.0, 12.0)
	if size.x >= 720.0:
		Marks.words(self, Vector2(16, 26), "Click a specimen to choose it. N goes to the next one." if selectable else "The arm is on its way.", MUTED, 14)
	var side := clampf(grid_scale()*0.62, 26.0, 46.0)
	var rows := points.duplicate()
	rows.sort_custom(func(a, b): return int(a.selected) < int(b.selected))
	for item in rows:
		var at := pixel_of(item.point)
		var ink := GOLD if item.selected else MINT if item.nearby else MUTED
		draw_circle(at, side*0.5, Look.BASALT, true, -1.0, true)
		draw_circle(at, side*0.5, Color(ink, 0.95 if item.selected else 0.40), false, 2.5 if item.selected else 1.3, true)
		draw_texture_rect(Pictures.of(String(item.get("lot", ""))), Rect2(at - Vector2.ONE*side*0.5, Vector2.ONE*side), false, Color(1, 1, 1, 1.0 if item.nearby else 0.4))
	for item in rows:
		if item.selected and item.has("name"):
			var at := pixel_of(item.point)
			var wide := Marks.width(item.name, 15)
			Marks.words(self, Vector2(clampf(at.x - wide*0.5, 8.0, size.x - wide - 8.0), at.y + side*0.5 + 17.0), item.name, GOLD, 15)
