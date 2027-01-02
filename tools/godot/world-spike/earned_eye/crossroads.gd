extends VBoxContainer
## The place on the way to orbit where the player says what comes first
## (docs/CROSSROADS_MK1.md). Both ways lead to the launch and neither closes the other:
## what was left out comes later. Until the first piece of a way is built, it can be
## chosen again, and nothing that was begun is lost by that.
const Look = preload("res://earned_eye/interface_theme.gd")
const ROADS := {
	"first": {"title": "See first, or move first?", "ways": ["eye", "drive"]}}
const WAYS := {
	"eye": {"title": "See first", "does": "Cast a lens, then coat glass for full colour.",
		"gain": "The first look down into the basin is sharp and in colour, and one look round finds rock far away.",
		"price": "You stay where you crashed a while longer.", "button": "See first"},
	"drive": {"title": "Move first", "does": "Build the ground drive and roll down the ramp.",
		"gain": "You are out of the wreck one big upgrade sooner, on ground nobody has seen.",
		"price": "You go half blind: a grey, coarse picture that only finds rock close by. The lens comes after.", "button": "Move first"}}
const AGAIN := "again"         # taken back, and waiting for a new answer

signal taken_way

var taken := {}                # road -> way; travels in the save
var open := ""                 # the road asked about now
var head: Label
var row: HBoxContainer
var buttons := {}
var shown := ""

func _init() -> void:
	add_theme_constant_override("separation", 10)
	hide()
	head = Look.text("", Look.HEADING, Look.INK, true)
	add_child(head)
	row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	add_child(row)

static func valid(value: Variant) -> bool:
	if not value is Dictionary or value.size() > ROADS.size():
		return false
	for road: Variant in value:
		if not road is String or not ROADS.has(road) or not (value[road] is String and (value[road] == AGAIN or value[road] in ROADS[road]["ways"])):
			return false
	return true

func load_taken(value: Dictionary) -> void:
	taken = value.duplicate()
	present("", false)

func way(road: String) -> String:
	return String(taken.get(road, ""))

func asks(road: String) -> bool:
	return way(road) in ["", AGAIN]

func take(chosen: String) -> void:
	for road: String in ROADS:
		if chosen in ROADS[road]["ways"]:
			taken[road] = chosen
	taken_way.emit()

func take_back(road: String) -> void:
	taken[road] = AGAIN
	taken_way.emit()

## The step the NEXT card shows at a crossroads.
func step(road: String) -> Dictionary:
	return {"text": "Two ways lead on from here. Both reach orbit, and what you leave out now comes later.",
		"label": "Choose", "module": "choice", "choice": road, "enabled": true, "control": "Ship → Choose what comes first",
		"suggested_project": {"id": "crossroads", "title": ROADS[road]["title"].trim_suffix("?"), "why": "You decide what comes first."}}

func present(road: String, on_screen: bool) -> void:
	open = road
	visible = on_screen and not open.is_empty()
	if open == shown or open.is_empty():
		return
	shown = open
	head.text = ROADS[open]["title"]
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()
	buttons.clear()
	for id: String in ROADS[open]["ways"]:
		row.add_child(tile(id))

func first_button() -> Button:
	return buttons[ROADS[open]["ways"][0]]

func tile(id: String) -> Control:
	var it: Dictionary = WAYS[id]
	var plate := PanelContainer.new()
	plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plate.add_theme_stylebox_override("panel", Look.plate(Color(Look.RAISED, 0.62), 12, 10, 12))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	plate.add_child(column)
	var picture := Control.new()
	picture.custom_minimum_size.y = 92
	picture.clip_contents = true
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.draw.connect(paint.bind(picture, id))
	column.add_child(picture)
	column.add_child(Look.text(it["title"], 18, Look.AMBER, true))
	for line: Array in [[it["does"], Look.INK], [it["gain"], Look.GREEN], [it["price"], Look.MUTED]]:
		var words := Look.text(line[0], Look.BODY, line[1])
		words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(words)
	var room := Control.new()
	room.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(room)
	var button := Button.new()
	button.theme_type_variation = "PrimaryButton"
	button.text = it["button"]
	button.pressed.connect(take.bind(id))
	column.add_child(button)
	buttons[id] = button
	return plate

# ------------------------------------------------------------------- the pictures
func paint(on: Control, id: String) -> void:
	var w := on.size.x
	var h := on.size.y
	var colour := id == "eye"
	var sky := Color("1c2a3a") if colour else Color("20242a")
	on.draw_rect(Rect2(0, 0, w, h), sky)
	var sun := Vector2(w*0.80, h*0.24)
	var light := Color("ffd08a") if id != "drive" else Color("9a9a9a")
	for ring in 4:
		on.draw_circle(sun, 9.0 + 9.0*ring, Color(light, 0.20 - 0.04*ring), true, -1.0, true)
	on.draw_circle(sun, 8.0, light, true, -1.0, true)
	match id:
		"eye":
			ridge(on, 0.52, Color("6b4a5c"), 1.7)
			ridge(on, 0.68, Color("a8613f"), 4.1)
			on.draw_rect(Rect2(0, h*0.84, w, h*0.16), Color("c98a4f"))
			for rock in [[0.16, "5fb0a0"], [0.34, "8fc7d6"], [0.57, "d9b45f"]]:
				on.draw_circle(Vector2(w*rock[0], h*0.86), 6.0, Color(rock[1]), true, -1.0, true)
				on.draw_arc(Vector2(w*rock[0], h*0.86), 11.0, 0.0, TAU, 32, Color(Look.INK, 0.8), 1.5, true)
		"drive":
			ridge(on, 0.55, Color("3a3d42"), 1.7)
			on.draw_colored_polygon(PackedVector2Array([Vector2(0, h*0.46), Vector2(w*0.22, h*0.46), Vector2(w*0.70, h*0.88), Vector2(w, h*0.88), Vector2(w, h), Vector2(0, h)]), Color("595d62"))
			var slope := Vector2(w*0.48, h*0.42).normalized()
			var up := Vector2(slope.y, -slope.x)
			var at := Vector2(w*0.46, h*0.67)
			for wheel in [-16.0, 0.0, 16.0]:
				on.draw_circle(at + slope*wheel + up*6.0, 6.0, Color("15181c"), true, -1.0, true)
			on.draw_colored_polygon(PackedVector2Array([at - slope*26 + up*11, at + slope*26 + up*11, at + slope*18 + up*25, at - slope*22 + up*25]), Color("b9bcc0"))
			for line in int(h/4.0):
				on.draw_line(Vector2(0, line*4.0), Vector2(w, line*4.0), Color(0, 0, 0, 0.22), 1.0)

## A line of hills, the same one every time.
func ridge(on: Control, height: float, ink: Color, seed_at: float) -> void:
	var line := PackedVector2Array([Vector2(0, on.size.y)])
	for i in 25:
		var x := i/24.0
		line.append(Vector2(x*on.size.x, on.size.y*(height + 0.07*sin(x*9.0 + seed_at) + 0.035*sin(x*23.0 + seed_at*2.0))))
	line.append(on.size)
	on.draw_colored_polygon(line, ink)
