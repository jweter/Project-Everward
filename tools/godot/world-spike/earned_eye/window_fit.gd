extends Node
## Keeps the interface readable on any display. The layout is designed for
## 960x540 and up, so larger windows enlarge it instead of leaving tiny text.
## Attached only to the launched game, never to automated fixtures.
const DESIGN := Vector2(1280, 720)

static func scale_for(size: Vector2) -> float:
	return clampf(minf(size.x/DESIGN.x, size.y/DESIGN.y), 1.0, 3.0)

func _ready() -> void:
	var window := get_window()
	window.min_size = Vector2i(960, 540)
	if window.mode == Window.MODE_WINDOWED and window.size == Vector2i(960, 540):
		window.mode = Window.MODE_MAXIMIZED
	window.size_changed.connect(fit)
	fit()

func fit() -> void:
	get_window().content_scale_factor = scale_for(Vector2(get_window().size))

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		var window := get_window()
		window.mode = Window.MODE_MAXIMIZED if window.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
		get_viewport().set_input_as_handled()
