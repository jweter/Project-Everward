extends VBoxContainer
## The rocks round the probe once it has left the crash point, and one button for the
## nearest. It stands in Recovery where the plot of loose specimens was: out here
## those are out of reach, and the crag beside the hull is what matters.
const Pictures = preload("res://earned_eye/item_pictures.gd")
const Look = preload("res://earned_eye/interface_theme.gd")
const Marks = preload("res://earned_eye/map_marks.gd")
const CrashSite = preload("res://earned_eye/crash_site.gd")
const GRID := Color("#3a4652")
const MUTED := Color("#9aa6ad")
const GOLD := Color("#e8a95f")
const RINGS := [5.0, 10.0]
const SHOWN_M := 14.0
var panel: Node
var chart: Control
var words: Label
var button: Button
## Right and ahead of the hull, in metres.
var near: Array[Dictionary] = []

func mount(recovery: Node) -> void:
	panel = recovery
	chart = Control.new()
	chart.custom_minimum_size = Vector2(0, 220)
	chart.clip_contents = true
	chart.draw.connect(draw_chart)
	add_child(chart)
	words = Label.new()
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(words)
	button = Button.new()
	button.theme_type_variation = "PrimaryButton"
	button.pressed.connect(work)
	add_child(button)

func refresh() -> void:
	visible = panel.on_floor() and panel.optical_online()
	near.clear()
	if not visible:
		return
	var nose := deg_to_rad(float(panel.heading()))
	var closest: Dictionary = panel.floor_rock()
	for rock in panel.known_floor_rocks():
		var way: Vector2 = panel.rock_offset(rock)
		if way.length() > SHOWN_M:
			continue
		# Native X is forward at heading 0 and Y is to the right.
		var ahead := way.x*cos(nose) + way.y*sin(nose)
		var right := -way.x*sin(nose) + way.y*cos(nose)
		near.append({"id":rock["id"], "at":Vector2(right, -ahead), "radius":float(rock["radius"]), "closest":rock["id"] == closest["id"], "metres":way.length(), "name":CrashSite.rock_name(rock["id"]).capitalize()})
	var order: Dictionary = panel.rock_order()
	var name_text: String = CrashSite.rock_name(closest["id"]).capitalize()
	var left := float(panel.host.sim.get_outcrop(closest["id"]).get("remaining_kg", 0.0))
	words.text = "%s: %s. %.0f kg of rock left in it." % [name_text, panel.rock_hint(closest).to_lower(), left]
	if order.is_empty():
		words.text += " Drive within %.0f m of a rock to drill it." % panel.ROCK_NEAR_M if panel.rock_offset(closest).length() > panel.ROCK_NEAR_M else " Stop and let the arm finish to drill it."
		button.text = "No rock within reach"
	else:
		if not String(order["blocker"]).is_empty():
			words.text += " " + String(order["blocker"])
		elif order["job"] == "line_up":
			words.text += " José turns the probe until the arm can reach it. Then drill."
		button.text = String(order["text"]) + " [F]"
	button.disabled = order.is_empty() or not String(order["blocker"]).is_empty()
	chart.queue_redraw()

func work() -> void:
	var order: Dictionary = panel.rock_order()
	if order.is_empty():
		return
	var arm_works: bool = panel.take_rock_order(order)
	panel.host.terminal.menu.hide()
	panel.host.set_work_view(arm_works)
	panel.host._refresh()

func draw_chart() -> void:
	var size := chart.size
	chart.draw_rect(Rect2(Vector2.ZERO, size), Color("#141b22"))
	var mid := size*0.5
	var step := (size.y*0.5 - 14.0)/RINGS[-1]
	for r in RINGS:
		chart.draw_arc(mid, r*step, 0.0, TAU, 64, GRID, 1.0, true)
		Marks.words(chart, mid + Vector2(r*step + 5.0, 4.0), "%.0f m" % r, MUTED, 13)
	var named: Array[Dictionary] = []
	for rock in near:
		var at: Vector2 = mid + rock["at"]*step
		var side := maxf(rock["radius"]*2.0*step, 34.0)
		var ink := GOLD if rock["closest"] else MUTED
		chart.draw_circle(at, side*0.5, Look.BASALT, true, -1.0, true)
		chart.draw_circle(at, side*0.5, ink, false, 2.5 if rock["closest"] else 1.3, true)
		chart.draw_texture_rect(Pictures.of(String(rock["id"])), Rect2(at - Vector2.ONE*side*0.5, Vector2.ONE*side), false)
		named.append({"text":"%s  %.0f m" % [rock["name"], rock["metres"]], "at":at + Vector2(side*0.5 + 7.0, 5.0), "ink":ink})
	Marks.dart(chart, mid, 0.0, 12.0)
	for one in named:
		Marks.words(chart, one["at"], one["text"], one["ink"], 14)
