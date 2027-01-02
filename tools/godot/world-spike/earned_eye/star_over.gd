extends "res://earned_eye/living_over.gd"
## Laid over the picture between the stars: the years that go by, and the name of a sun on arrival.
var title_s := 0.0

func mount(view: Node) -> void:
	super(view)
	name = "StarOver"

func present(delta: float) -> void:
	super(delta)
	title_s = maxf(0.0, title_s - delta)

func arrive() -> void:
	title_s = 9.0

func _draw() -> void:
	if v == null or not v.busy():
		return
	var font := get_theme_default_font()
	if not v.bare:
		if v.under_way():
			var year := "YEAR %d" % v.year()
			var of := "of about %d" % int(round(float(v.info["trip_years"])))
			var high := size.y*0.20
			for one in [[year, 46, Color(Look.INK, 0.95), 0.0], [of, 16, Look.MUTED, 26.0]]:
				var wide := font.get_string_size(one[0], HORIZONTAL_ALIGNMENT_LEFT, -1, one[1]).x
				draw_string_outline(font, Vector2((size.x - wide)*0.5, high + one[3]), one[0], HORIZONTAL_ALIGNMENT_LEFT, -1, one[1], 6, Color(0, 0, 0, 0.45))
				draw_string(font, Vector2((size.x - wide)*0.5, high + one[3]), one[0], HORIZONTAL_ALIGNMENT_LEFT, -1, one[1], one[2])
			var bar := Rect2(size.x*0.5 - 150, high + 42, 300, 2)
			draw_rect(bar, Color(Look.LINE, 0.7))
			draw_rect(Rect2(bar.position, Vector2(bar.size.x*v.share(), 2)), Look.AMBER)
		elif title_s > 0.0:
			var a := smoothstep(0.0, 1.5, title_s)*smoothstep(9.0, 7.6, title_s)
			var lines := [[v.called().to_upper(), 54, Color(Look.INK, a), 0.0], [v.arrival_line(), 18, Color(Look.ICE, a), 34.0]]
			for one in lines:
				var wide := font.get_string_size(one[0], HORIZONTAL_ALIGNMENT_LEFT, -1, one[1]).x
				draw_string_outline(font, Vector2((size.x - wide)*0.5, size.y*0.30 + one[3]), one[0], HORIZONTAL_ALIGNMENT_LEFT, -1, one[1], 8, Color(0, 0, 0, 0.5*a))
				draw_string(font, Vector2((size.x - wide)*0.5, size.y*0.30 + one[3]), one[0], HORIZONTAL_ALIGNMENT_LEFT, -1, one[1], one[2])
	if v.blink > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, smoothstep(0.0, 0.3, v.blink)))
