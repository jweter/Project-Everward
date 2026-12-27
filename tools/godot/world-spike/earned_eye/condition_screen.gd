extends Control
## The Diagnostics screen: the four systems the crash hurt, how whole each still is, what
## that means, and what you have built since that helps it out. Read only.
const Look = preload("res://earned_eye/interface_theme.gd")
const Icons = preload("res://earned_eye/icons.gd")
const Health = preload("res://earned_eye/health_view.gd")
const Achievements = preload("res://earned_eye/achievements.gd")
## Integrity key -> what it does, the words above what helps it, the achievements that do,
## and what to say while there is none.
const CARE := {
	"sensors": ["Your own eye came through half blind.", "Sees for you now", ["lens", "full-colour", "filter-red", "filter-green", "filter-blue", "scan-mirror", "fine-scan"], "A lens is the first thing that helps."],
	"computation": ["It thinks slowly, and forgets nothing.", "Finds things out for you", ["metrology", "xrf", "vibration", "screen", "strong-press", "reaction-cell", "sample-changer"], "Instruments you build measure what it cannot."],
	"thermal": ["It holds, as long as you let it.", "Feeds and rests you", ["collector", "battery", "fan-array"], "More sun and a second battery take the strain off."],
	"propulsion": ["It will not burn again as it is.", "Carries you now", ["drive", "road-wheels", "thruster", "gas-bottle", "launch-tank", "launch-nozzle", "engine"], "A ground drive gets you moving first."]}
const STATES := [[0.75, "In good shape"], [0.3, "It limps along"], [0.0, "Badly hurt"]]
var host: Node
var integrity: Dictionary = {}
## Integrity key -> names of what was built.
var built: Dictionary = {}

func _init() -> void:
	custom_minimum_size.y = 310
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	resized.connect(queue_redraw)

static func state_of(share: float) -> String:
	for step in STATES:
		if share >= step[0]:
			return step[1]
	return STATES[-1][1]

func present(now: Dictionary) -> void:
	if not visible:
		return
	var next := {}
	var all: Dictionary = Achievements.read(host) if host != null else {}
	for key in CARE:
		next[key] = CARE[key][2].filter(func(id): return int(all.get(id, {}).get("n", 0)) > 0).map(func(id): return all[id]["title"])
	if now != integrity or next != built:
		integrity = now.duplicate()
		built = next
		queue_redraw()

func _draw() -> void:
	var font := Look.lettering()
	var head := Look.lettering(0.4)
	var gap := 12.0
	var card := Vector2((size.x - gap)*0.5, minf((size.y - gap)*0.5, 185.0))
	for i in Health.SYSTEMS.size():
		var key: String = Health.SYSTEMS[i][0]
		var share := clampf(float(integrity.get(key, 0.0)), 0.0, 1.0)
		var ink: Color = Health.ink_of(share)
		var plate := Rect2(Vector2(i % 2, i / 2)*(card + Vector2.ONE*gap), card)
		draw_style_box(Look.box(Look.PANEL, 0, 0, 10, Color(Look.LINE, 0.5)), plate)
		var r := 44.0
		var at := plate.position + Vector2(66.0, 68.0)
		draw_arc(at, r, PI*0.75, PI*2.25, 64, Look.RAISED, 9.0, true)
		if share > 0.0:
			draw_arc(at, r, PI*0.75, PI*0.75 + PI*1.5*share, 64, ink, 9.0, true)
		draw_texture_rect(Icons.get_icon(Health.SYSTEMS[i][2], 34, Look.INK), Rect2(at - Vector2(17, 21), Vector2.ONE*34.0), false)
		var number := "%.0f%%" % (share*100.0)
		draw_string(head, at + Vector2(-font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x*0.5, r), number, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Look.INK)
		var x := plate.position.x + 132.0
		var room := plate.end.x - x - 12.0
		var y := plate.position.y
		draw_string(head, Vector2(x, y + 31.0), Health.SYSTEMS[i][1], HORIZONTAL_ALIGNMENT_LEFT, room, 19, Look.INK)
		draw_string(font, Vector2(x, y + 53.0), state_of(share), HORIZONTAL_ALIGNMENT_LEFT, room, 15, ink)
		draw_string(font, Vector2(x, y + 73.0), CARE[key][0], HORIZONTAL_ALIGNMENT_LEFT, room, 14, Look.MUTED)
		_helpers(font, built.get(key, []), CARE[key], Rect2(x, y + 86.0, room, plate.end.y - y - 94.0))

## What helps, as small green tags. What finds no place is counted.
func _helpers(font: Font, names: Array, care: Array, area: Rect2) -> void:
	if names.is_empty():
		draw_multiline_string(font, area.position + Vector2(0, 15), care[3], HORIZONTAL_ALIGNMENT_LEFT, area.size.x, 14, 2, Look.ICE)
		return
	draw_string(font, area.position + Vector2(0, 13), care[1], HORIZONTAL_ALIGNMENT_LEFT, area.size.x, 13, Look.MUTED)
	var at := area.position + Vector2(0, 21)
	for i in names.size():
		var wide := font.get_string_size(names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 18.0
		if at.x + wide > area.end.x:
			at = Vector2(area.position.x, at.y + 26.0)
		var last_line := at.y + 48.0 > area.end.y
		if i < names.size() - 1 and last_line and at.x + wide + 76.0 > area.end.x:
			draw_string(font, at + Vector2(2, 16), "and %d more" % (names.size() - i), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Look.GREEN)
			return
		draw_style_box(Look.box(Color(Look.GREEN, 0.12), 0, 0, 6, Color(Look.GREEN, 0.45)), Rect2(at, Vector2(wide, 22)))
		draw_string(font, at + Vector2(9, 16), names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Look.INK)
		at.x += wide + 6.0
