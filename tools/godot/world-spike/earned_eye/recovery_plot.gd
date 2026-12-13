extends Control
## Metric plan view of registered sources. Selection never dispatches the arm.
signal source_clicked(index: int)
const GRID := Color("#223f47")
const MUTED := Color("#9abfc4")
const GOLD := Color("#ffce79")
const MINT := Color("#7cebd1")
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
	return minf((size.x - 32.0) / 8.0, (size.y - 32.0) / 5.0)

func pixel_of(coord: Vector2) -> Vector2:
	return Vector2(size.x * 0.5, size.y - 14.0) + Vector2(coord.y, -coord.x) * grid_scale()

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
	draw_rect(Rect2(Vector2.ZERO, size), Color("#0a151c"))
	if not online:
		label(Vector2(16, 32), "Optical feed offline")
		return
	if grid_scale() <= 0:
		return
	for x in range(6):
		draw_line(pixel_of(Vector2(x, -4)), pixel_of(Vector2(x, 4)), GRID)
	for z in range(-4, 5):
		draw_line(pixel_of(Vector2(0, z)), pixel_of(Vector2(5, z)), Color("#3d656b") if z == 0 else GRID)
	var wide := size.x >= 720.0
	if wide:
		label(Vector2(20, 33), "NATIVE X / Z    •    1 m grid")
		label(Vector2(20, 58), "Plan view    /    +X up, +Z right")
		var edge := size.x - 196.0
		label(Vector2(edge, 34), "Select a point" if selectable else "Route in progress")
		label(Vector2(edge, 60), "N    Next local specimen" if selectable else "Selection locked")
		label(Vector2(edge, 125), "◆    Probe", MINT)
		label(Vector2(edge, 149), "●    At this station", Color.WHITE)
		label(Vector2(edge, 173), "○    Other station", MUTED)
	else:
		label(Vector2(8, 13), "X / Z    •    1 m grid", MUTED, 11)
	var p := pixel_of(probe)
	draw_colored_polygon(PackedVector2Array([p + Vector2.UP * 7, p + Vector2(6, 5), p + Vector2(0, 3), p + Vector2(-6, 5)]), MINT)
	for item in points:
		var coord: Vector2 = item.point
		var pixel := pixel_of(coord)
		var ink := GOLD if item.selected else Color.WHITE if item.nearby else MUTED
		draw_circle(pixel, 4, ink, item.nearby, -1.0 if item.nearby else 1.5, true)
		if item.selected:
			draw_arc(pixel, 8, 0, TAU, 32, GOLD, 1.5, true)
			if wide:
				label(Vector2(20, 121), "SPECIMEN   %02d" % (item.index + 1), GOLD, 17)
				label(Vector2(20, 150), "X   %+.2f m      Z   %+.2f m" % [coord.x, coord.y])
