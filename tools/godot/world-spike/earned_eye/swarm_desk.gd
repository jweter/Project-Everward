extends CanvasLayer
## Your star, and the yards that turn stones into mirrors round it (docs/STAR_SWARM_MK1.md). The player
## picks where a seed goes, watches its yards double, and says when they begin to make mirrors.
const Look := preload("res://earned_eye/interface_theme.gd")
const SwarmView := preload("res://earned_eye/swarm_view.gd")
## name, what is special about it
const STONES := {
	"pebble":["The Pebble", "Small and close to the sun. A quick first try."],
	"anvil":["The Anvil", "Nearly all metal, but far out, where the light is weaker."],
	"cinder":["The Cinder", "Black and hot. Yards double fast here."],
	"hollow":["The Hollow", "A loose heap, and a big one. It takes patience."],
	"kiln":["The Kiln", "Closest to the sun of all. Nothing grows faster."],
	"shoal":["The Shoal", "Fifteen kilometers of rubble in the dark."],
	"forge":["The Forge", "A mountain of metal in strong light."],
	"elder":["The Elder", "Ninety kilometers of old stone, far out and in no hurry."],
	"ember":["The Ember", "A small world that glows at night. So much metal, and no way to cool it."],
	"hermit":["The Hermit", "A world of its own. All of it as mirrors would be the most anybody ever built."]}
const MARKS := ["All that Earth uses", "A billionth", "A millionth", "A thousandth", "A hundredth"]

var host: Node
var shade: ColorRect
var world: SubViewport
var view: SwarmView
var overlay: Over
var line: Label
var gain: Label
var scale_bar: Scale
var seed_line: Label
var make: Button
var wait_seed: Button
var name_line: Label
var about: Label
var facts: Label
var pips: Doublings
var ore: Ore
var ore_line: Label
var send: Button
var orders: HBoxContainer
var copy: Button
var turn: Button
var fins: Button
var advice: Label
var let_go: Button
var leave: Button
var beam_card: VBoxContainer     # the lens that pushes a star sail (docs/STAR_BEAM_MK1.md)
var lens_pic: Lens
var lens_line: Label
var lens_cost: Label
var lens_make: Button
var beam: Button
var ships: Button                # what so much light is for (docs/GREAT_SHIPS_MK1.md)
var told: Label
var far: Dictionary = {}
var chosen := 0
var since := 0.0
var focus_before: Control

func mount(eye: Node) -> void:
	name = "SwarmDesk"
	host = eye
	layer = 41
	shade = ColorRect.new()
	shade.color = Color.BLACK
	shade.theme = Look.theme()
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var window := SubViewportContainer.new()
	window.stretch = true
	shade.add_child(window)
	window.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world = SubViewport.new()
	world.own_world_3d = true
	world.msaa_3d = Viewport.MSAA_2X
	world.render_target_update_mode = SubViewport.UPDATE_DISABLED
	window.add_child(world)
	view = SwarmView.new()
	world.add_child(view)
	overlay = Over.new()
	overlay.desk = self
	shade.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var left := VBoxContainer.new()
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.add_child(left)
	left.anchor_right = 1.0
	left.offset_left = 26.0
	left.offset_right = -464.0
	left.offset_top = 18.0
	left.add_child(Look.text("YOUR STAR", Look.TITLE, Look.INK, true))
	line = _label(left, "", "")
	gain = _label(left, "", "")
	gain.add_theme_color_override("font_color", Look.GREEN)
	scale_bar = Scale.new()
	scale_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.add_child(scale_bar)
	scale_bar.anchor_top = 1.0
	scale_bar.anchor_bottom = 1.0
	scale_bar.anchor_right = 1.0
	scale_bar.offset_left = 26.0
	scale_bar.offset_right = -470.0
	scale_bar.offset_top = -84.0
	scale_bar.offset_bottom = -14.0
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", Look.box(Color(Look.BASALT, 0.90), 18, 14, 6, Look.LINE))
	shade.add_child(box)
	box.anchor_left = 1.0
	box.anchor_right = 1.0
	box.anchor_bottom = 1.0
	box.offset_left = -444.0
	box.offset_right = -14.0
	box.offset_top = 14.0
	box.offset_bottom = -14.0
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	box.add_child(column)
	_label(column, "A seed for the sun", "HeadingLabel")
	seed_line = _label(column, "", "")
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 8)
	column.add_child(pair)
	make = _button(pair, "", make_seed)
	wait_seed = _button(pair, "Wait for it", func(): close(); host.center_desk.wait_for("seed"))
	column.add_child(HSeparator.new())
	name_line = _label(column, "", "HeadingLabel")
	about = _label(column, "", "")
	facts = _label(column, "", "MutedLabel")
	send = _button(column, "", send_seed)
	pips = Doublings.new()
	pips.custom_minimum_size = Vector2(0, 30)
	column.add_child(pips)
	ore = Ore.new()
	ore.custom_minimum_size = Vector2(0, 20)
	column.add_child(ore)
	ore_line = _label(column, "", "")
	orders = HBoxContainer.new()
	orders.add_theme_constant_override("separation", 8)
	column.add_child(orders)
	var group := ButtonGroup.new()
	copy = _button(orders, "Yards make yards", order.bind(true))
	turn = _button(orders, "Yards make mirrors", order.bind(false))
	for b in [copy, turn]:
		b.toggle_mode = true
		b.button_group = group
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fins = _button(column, "", grow_fins)
	advice = _label(column, "", "")
	beam_card = VBoxContainer.new()
	beam_card.add_theme_constant_override("separation", 8)
	column.add_child(beam_card)
	lens_pic = Lens.new()
	lens_pic.custom_minimum_size = Vector2(0, 120)
	beam_card.add_child(lens_pic)
	lens_line = _label(beam_card, "", "")
	lens_cost = _label(beam_card, "", "MutedLabel")
	lens_make = _button(beam_card, "", grow_lens)
	let_go = _button(column, "", pass_time)
	var room := Control.new()
	room.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(room)
	told = _label(column, "", "")
	told.add_theme_color_override("font_color", Look.ICE)
	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", 8)
	column.add_child(last)
	leave = _button(last, "Back [Esc]", close)
	beam = _button(last, "Sail beam", show_beam)
	ships = _button(last, "Great ships", func(): host.great_desk.open())
	hide()

func _label(under: Node, text: String, kind: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = kind
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	under.add_child(label)
	return label

func _button(under: Node, text: String, act: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(act)
	under.add_child(button)
	return button

func swarm() -> Dictionary:
	var works: Dictionary = host.sim.get_works() if host.sim.has_method("get_works") else {}
	return works.get("station", {}).get("sun", {}).get("swarm", {})

func open() -> bool:
	far = swarm()
	if not far.get("open", false):
		return false
	focus_before = get_viewport().gui_get_focus_owner()
	# Where there is something to do: a stone at work, or the next one a seed can go to.
	var busy: int = far["stones"].find_custom(func(s): return s["sent"] and not s["done"])
	var next: int = far["stones"].find_custom(func(s): return not s["sent"])
	choose(busy if busy >= 0 else next if next >= 0 else 0)
	told.text = ""
	show()
	world.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	refresh()
	(make if make.visible and not make.disabled else send if send.visible and not send.disabled else leave).grab_focus()
	return true

func close() -> void:
	if watching():
		host.time_lapse.stop("Back to normal time.")
	world.render_target_update_mode = SubViewport.UPDATE_DISABLED
	hide()
	if is_instance_valid(focus_before) and focus_before.is_visible_in_tree():
		focus_before.grab_focus()

func choose(i: int) -> void:
	chosen = posmod(i, STONES.size())
	view.chosen = chosen
	if visible:
		refresh()

func make_seed() -> void:
	if host.sim.make_at_dock("seed"):
		told.text = "The dock begins on a seed."
	refresh()

func send_seed() -> void:
	var id := String(far["stones"][chosen]["id"])
	if host.sim.send_seed(id):
		told.text = "It is on its way to %s." % named(id)
		let_go.grab_focus()
	refresh()

func order(copying: bool) -> void:
	host.sim.order_yards(String(far["stones"][chosen]["id"]), copying)
	refresh()

## The card of your station: a lens of mirrors, and what it does for a sail.
func show_beam() -> void:
	chosen = -1
	view.chosen = -1
	refresh()
	(lens_make if lens_make.visible and not lens_make.disabled else leave).grab_focus()

func grow_lens() -> void:
	if host.sim.grow_lens():
		let_go.show()
		let_go.grab_focus()
	refresh()

func _beam(l: Dictionary) -> void:
	var rings := int(l["rings"])
	var left := float(l["left_s"])
	var full: bool = rings >= int(l["most"])
	name_line.text = "A beam for your star sail"
	lens_pic.read(rings, 1.0 - left/float(l["make_s"]) if left > 0.0 else 0.0)
	lens_line.text = "Sunlight spreads, and far out it is too thin to push. A lens of mirrors holds it together." if rings == 0 else \
		"Your lens is %s wide. To and from your sun, the sail makes %.0f%% of the speed of light, and reaches stars %.0f light years away." % [wide(float(l["wide_m"])), 100.0*float(l["share"]), float(l["reach_ly"])]
	var why := String(l["blocker"])
	lens_cost.visible = not full
	lens_cost.text = "%s: the sail makes %.0f%% of the speed of light, and reaches %.0f light years." % ["With it" if rings == 0 else "%s wide" % wide(float(l["next_m"])), 100.0*float(l["next_share"]), float(l["next_reach_ly"])]
	lens_make.visible = not full
	lens_make.disabled = why != ""
	lens_make.text = "The mirrors gather: %s left" % span(left) if left > 0.0 else "Gather mirrors for it: %s of your light, %s" % [_percent(float(l["costs"])).replace("almost nothing", "a tiny part"), span(float(l["make_s"]))] if why == "" else \
		"One stone has %s of the mirrors it takes" % _percent(float(l["mirrors_have"])) if why.begins_with("It takes more mirrors") else why

## Fins first; then the yards go on with what they did (docs/STAR_HEAT_MK1.md).
func grow_fins() -> void:
	if host.sim.order_fins(String(far["stones"][chosen]["id"])):
		let_go.grab_focus()
	refresh()

func watching() -> bool:
	return host.time_lapse.active and host.time_lapse.asked == "sun"

## Time goes by with the star in sight, and the orders can change while it does.
func pass_time() -> void:
	if watching():
		host.time_lapse.stop("Back to normal time.")
	elif host.time_lapse.start_for("sun"):
		told.text = ""
	else:
		told.text = host.last_command
	refresh()

static func named(id: String) -> String:
	return String(STONES[id][0]).replace("The ", "the ")

## "one part in 14 billion"
static func part(share: float) -> String:
	return "nothing" if share <= 0.0 else "one part in " + big(1.0/share)

static func big(n: float) -> String:
	for step in [[1e18, "billion billion"], [1e15, "million billion"], [1e12, "trillion"], [1e9, "billion"], [1e6, "million"]]:
		if n >= step[0]*0.9995:
			var x: float = n/step[0]
			return ("%.1f %s" if x < 9.95 else "%.0f %s") % [x, step[1]]
	return String.num_int64(roundi(n)) if n < 999.5 else "%d,%03d" % [roundi(n)/1000, roundi(n) % 1000]

static func watts(w: float) -> String:
	for step in [[1e24, "million billion GW"], [1e21, "trillion GW"], [1e18, "billion GW"], [1e15, "million GW"], [1e12, "thousand GW"], [1e9, "GW"]]:
		if w >= step[0]*0.9995:
			var x: float = w/step[0]
			return ("%.1f %s" if x < 9.95 else "%.0f %s") % [x, step[1]]
	return "%.1f MW" % (w/1e6)

static func span(s: float) -> String:
	return "%.0f s" % ceilf(s) if s < 90.0 else "%.0f min" % ceilf(s/60.0) if s < 5400.0 else "%.1f h" % (s/3600.0) if s < 172800.0 else big(s/86400.0) + " days"

static func wide(m: float) -> String:
	return "%.0f m" % m if m < 1000.0 else big(m/1000.0) + " km" if m >= 1e6 else ("%.1f km" % (m/1000.0)).replace(".0 km", " km")

func refresh() -> void:
	far = swarm()
	if not far.get("open", false):
		close()
		return
	view.read(far)
	var share := float(far["share"])
	line.text = "You catch %s, %s of all it gives." % [watts(float(far["watts"])), part(share)] if share > 0.0 else "It gives off %s. Nobody catches any of it yet." % watts(float(far["star_w"]))
	gain.text = "All work at your station goes %.0f%% faster for it." % (100.0*float(far["gain"])) if float(far["gain"]) > 0.0 else ""
	gain.visible = gain.text != ""
	scale_bar.read(share, far["marks"])
	var works: Dictionary = host.sim.get_works()
	var making: bool = String(works["making"]) == "seed"
	var why := String(far["blocker"])
	var all_sent: bool = int(far["sent"]) >= far["stones"].size()
	seed_line.text = "The dock makes it: %.0f%%." % (100.0*float(works["make_share"])) if making else "It is ready at the dock. Choose a stone for it." if far["seed"] else "You have yards at every stone." if all_sent else \
		"A small yard that makes another like itself, out of stone and sunlight. Then there are four, then eight." + ("\n" + why + "." if why != "" else "")
	seed_line.add_theme_color_override("font_color", Look.GREEN if far["seed"] else Look.ICE if making else Look.INK)
	make.visible = not making and not far["seed"] and not all_sent
	make.text = "Make a seed: %.0f kg of iron, %.0f kg of heavy metal, %s" % [float(far["iron_kg"]), float(far["heavy_kg"]), span(float(far["make_s"]))]
	make.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	make.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	make.disabled = why != ""
	wait_seed.visible = make.visible and host.center_desk.only_waiting(why)
	for part in [about, facts, send, pips, ore, ore_line, orders, fins, advice]:
		part.visible = false
	beam_card.visible = chosen < 0
	if chosen < 0:
		_beam(far["lens"])
	else:
		about.visible = true
		_stone(far["stones"][chosen])
	var work: bool = making or float(far["lens"]["left_s"]) > 0.0 or far["stones"].any(func(s): return s["sent"] and not s["done"])
	let_go.visible = work or watching()
	let_go.text = "Stop: normal time" if watching() else "Let time pass"
	told.visible = told.text != ""
	beam.visible = float(far["share"]) > 0.0 or int(far["lens"]["rings"]) > 0
	beam.disabled = chosen < 0
	ships.visible = host.great_desk != null and bool(host.great_desk.great().get("open", false))

func _stone(s: Dictionary) -> void:
	var id := String(s["id"])
	var sent: bool = s["sent"]
	var there: bool = sent and float(s["way_share"]) >= 1.0
	name_line.text = STONES[id][0]
	about.text = STONES[id][1]
	about.visible = not there
	facts.text = "%s across. Yards double every %s. All of it as mirrors: %s of your star." % [wide(float(s["across_m"])), span(float(s["double_s"])), part(float(s["share_most"]))]
	if s["heats"]:
		facts.text += " So much stone holds its heat: many yards need fins to stay cool."
	facts.visible = not there or bool(s["done"])
	var why := String(s["blocker"])
	send.visible = not sent
	send.disabled = why != ""
	send.text = "Send the seed here, %s on the way" % span(float(far["way_s"])) if why == "" else why if not why.begins_with("It takes more light") else "First catch %s of your star" % part(float(s["needs"]))
	pips.visible = there and not s["done"]
	ore.visible = there
	ore_line.visible = sent
	orders.visible = there and not s["done"]
	advice.visible = orders.visible
	fins.visible = orders.visible and bool(s["heats"])
	if not sent:
		return
	if not there:
		ore_line.text = "The seed is on its way: %s left." % span(float(s["way_s"]))
		return
	var mirrors := float(s["mirrors_share"])
	ore.read(float(s["yards_share"]), mirrors, float(s["fins_share"]))
	if s["done"]:
		ore_line.text = "Every bit of it is used. %.0f%% of it flies as mirrors, and they catch %s of your star." % [100.0*mirrors, part(float(s["share"]))]
		return
	var yards := float(s["yards"])
	pips.read(log(yards)/log(2.0), log(0.5*float(s["metal_kg"])/20000.0)/log(2.0))
	ore_line.text = "%s yard%s, and the next doubling takes %s. They are %s of the stone." % [big(yards), "" if yards < 1.5 else "s", span(float(s["double_s"])), _percent(float(s["yards_share"]))] if s["copying"] else \
		"%s yards make mirrors. %s of the stone flies already." % [big(yards), _percent(mirrors)]
	copy.set_pressed_no_signal(s["copying"])
	turn.set_pressed_no_signal(not s["copying"])
	copy.disabled = not s["can_copy"]
	var hot: bool = s["hot"]
	fins.disabled = not s["can_fin"]
	fins.text = "The yards grow fins: %s left" % span(float(s["fins_in_s"])) if s["finning"] else "Grow fins: %s of the stone, %s" % [_percent(float(s["fins_cost"])).replace("almost nothing", "a tiny part"), span(float(s["fins_in_s"]))] if s["can_fin"] else \
		"Cool enough for %s yards" % big(float(s["cool_yards"])) if not hot else "Not enough stone left for fins"
	advice.add_theme_color_override("font_color", Color(1.0, 0.56, 0.36) if hot and not s["finning"] else Look.INK)
	if s["finning"]:
		ore_line.text = "%s yards make fins that carry their heat away. Then they go on." % big(yards)
	var left := float(s["mirrors_in_s"])
	if hot and not s["finning"]:
		advice.text = "Too hot: the yards work at %s of their speed. Fins carry the heat away, but fins are never mirrors. All mirrors from now on: done in %s." % [_percent(float(s["pace"])), span(left)]
		return
	advice.text = "If they all made mirrors from now on: done in %s. After one more doubling: %s." % [span(left), span(float(s["double_s"]) + left*0.5)] if s["copying"] else "Done in %s. What is still a yard at the end never becomes a mirror." % span(left)

static func _percent(x: float) -> String:
	return "%.0f%%" % (100.0*x) if x >= 0.095 else "%.1f%%" % (100.0*x) if x >= 0.0005 else "almost nothing"

func _process(delta: float) -> void:
	if not visible:
		return
	view.follow(delta)
	overlay.queue_redraw()
	since += delta
	if since > (0.05 if watching() else 0.25):
		since = 0.0
		refresh()

func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode in [KEY_ESCAPE, KEY_K]:
		close()
		host._refresh()
	elif event.keycode in [KEY_PAGEUP, KEY_PAGEDOWN]:
		choose(chosen + (1 if event.keycode == KEY_PAGEDOWN else -1))
	elif event.keycode == KEY_T and let_go.visible:
		pass_time()
	else:
		return
	get_viewport().set_input_as_handled()

## Names on the stones, and what can be clicked.
class Over extends Control:
	var desk: CanvasLayer
	var last := Vector2.ZERO
	var hover := -1
	func _at(p: Vector2) -> int:
		var best := -2 if desk.beam.visible and desk.view.seen(-1).distance_to(p) < 24.0 else -1
		var most := 42.0 if best == -1 else 12.0
		for i in range(desk.view.stones.size()):
			var d: float = desk.view.seen(i).distance_to(p)
			if d < most:
				most = d
				best = i
		return best
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
				desk.view.yaw += event.relative.x*0.004
			hover = _at(event.position)
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hover != -1 else Control.CURSOR_ARROW
		elif event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT:
				var hit := _at(event.position)
				if hit >= 0:
					desk.choose(hit)
				elif hit == -2:
					desk.show_beam()
			elif event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				desk.view.near = clampf(desk.view.near*(0.92 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.08), 0.45, 1.2)
	func _draw() -> void:
		if desk.view.stones.is_empty() or desk.far.is_empty():
			return
		var font := Look.bold()
		var h: Vector2 = desk.view.seen(-1)
		draw_string(font, h + Vector2(12, 5), "Your station", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Look.ICE)
		for i in range(desk.view.stones.size()):
			var at: Vector2 = desk.view.seen(i)
			var s: Dictionary = desk.far["stones"][i]
			var open := not String(s["blocker"]).begins_with("It takes more light")
			var ink: Color = Look.GREEN if s.get("done", false) else Look.AMBER if s["sent"] else Look.INK if open else Color(Look.MUTED, 0.55)
			var on: bool = i == desk.chosen
			draw_arc(at, 15.0 if on else 11.0, 0, TAU, 32, Look.ICE if on else Color(ink, 0.9 if i == hover else 0.45), 2.5 if on else 1.3, true)
			var words: String = STONES[s["id"]][0]
			if s["sent"] and float(s["way_share"]) < 1.0:
				draw_arc(at, 20.0, -PI/2, -PI/2 + TAU*float(s["way_share"]), 32, Look.AMBER, 2.5, true)
			draw_string_outline(font, at + Vector2(20, 5), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0, 0, 0, 0.7))
			draw_string(font, at + Vector2(20, 5), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink)

## The lens from the front, ring by ring, and a small sail that rides on its light.
class Lens extends Control:
	var rings := 0
	var growing := 0.0
	func read(n: int, next: float) -> void:
		if n != rings or next != growing:
			rings = n
			growing = next
			queue_redraw()
	func _draw() -> void:
		var at := Vector2(64, size.y*0.5)
		var gold := Color(1.0, 0.84, 0.46)
		var sail := Vector2(size.x - 46.0, size.y*0.5)
		if rings > 0:
			var half := 5.0 + 9.0*rings
			draw_colored_polygon(PackedVector2Array([at - Vector2(0, half), sail - Vector2(0, 20), sail + Vector2(0, 20), at + Vector2(0, half)]), Color(gold, 0.10 + 0.05*rings))
		for i in range(4):
			var r := 13.0 + 13.0*i
			draw_arc(at, r, 0, TAU, 64, Color(gold, 0.95) if i < rings else Color(Look.MUTED, 0.35), 7.0 if i < rings else 1.2, true)
			if i == rings and growing > 0.0:
				draw_arc(at, r, -PI/2, -PI/2 + TAU*growing, 64, Color(gold, 0.6), 7.0, true)
		for i in range(6):
			var a := TAU*i/6.0
			draw_colored_polygon(PackedVector2Array([sail + Vector2.from_angle(a)*5.0, sail + Vector2.from_angle(a - 0.42)*30.0, sail + Vector2.from_angle(a + 0.42)*30.0]), Color(0.72, 0.84, 0.90, 0.9) if rings > 0 else Color(Look.MUTED, 0.45))

## One pip for each doubling there is room for.
class Doublings extends Control:
	var done := 0.0
	var most := 1.0
	func read(n: float, room: float) -> void:
		done = n
		most = room
		queue_redraw()
	func _draw() -> void:
		var n := ceili(most)
		var step := minf((size.x - 2.0)/n, 22.0)
		for i in range(n):
			var cell := Rect2(1.0 + i*step, 15.0, step - 3.0, 12.0)
			draw_rect(cell, Look.RAISED)
			var fill := clampf(done - i, 0.0, 1.0)
			if fill > 0.0:
				draw_rect(Rect2(cell.position, Vector2(cell.size.x*fill, cell.size.y)), Color(1.0, 0.52, 0.22))
		draw_string(Look.bold(), Vector2(1, 10), "Doubled %d times, room for %d" % [floori(done + 0.001), floori(most)], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Look.MUTED)

## The stone: yards, mirrors, and what is still stone.
class Ore extends Control:
	var yards := 0.0
	var mirrors := 0.0
	var fins := 0.0
	func read(y: float, m: float, f: float) -> void:
		yards = y
		mirrors = m
		fins = f
		queue_redraw()
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.30, 0.26, 0.23))
		draw_rect(Rect2(0, 0, size.x*yards, size.y), Color(1.0, 0.52, 0.22))
		draw_rect(Rect2(size.x*yards, 0, size.x*mirrors, size.y), Color(1.0, 0.86, 0.46))
		if fins > 0.0:
			var wide := maxf(3.0, size.x*fins)
			draw_rect(Rect2(size.x - wide, 0, wide, size.y), Look.ICE)
		draw_rect(Rect2(Vector2.ZERO, size), Look.LINE, false, 1.0)

## The light caught, every step ten times the one before, with the marks worth a party.
class Scale extends Control:
	var share := 0.0
	var marks: Array = []
	const FROM := -14.0
	const TO := -0.9
	func read(now: float, all: Array) -> void:
		if now != share or marks.is_empty():
			share = now
			marks = all
			queue_redraw()
	func _x(s: float) -> float:
		return size.x*clampf((log(maxf(s, 1e-30))/log(10.0) - FROM)/(TO - FROM), 0.0, 1.0)
	func _draw() -> void:
		var y := size.y - 12.0
		draw_line(Vector2(0, y), Vector2(size.x, y), Look.LINE, 4.0)
		if share > 0.0:
			draw_line(Vector2(0, y), Vector2(_x(share), y), Color(1.0, 0.84, 0.36), 6.0)
		for i in range(marks.size()):
			var x := _x(float(marks[i]))
			var got: bool = share >= float(marks[i])
			draw_circle(Vector2(x, y), 7.0, Color(1.0, 0.84, 0.36) if got else Look.BASALT)
			draw_arc(Vector2(x, y), 7.0, 0, TAU, 24, Color(1.0, 0.84, 0.36) if got else Look.MUTED, 1.5, true)
			var room := size.x*0.19
			# The last two stand close together: one is written to the left of its mark, one to the right.
			var end: bool = i == marks.size() - 2
			var from := x + 10.0 - room if end else x - 10.0 if i == marks.size() - 1 else clampf(x - room*0.5, 0.0, size.x - room)
			draw_multiline_string(Look.bold(), Vector2(from, y - 16.0 if i >= marks.size() - 2 else y - 32.0), MARKS[i], HORIZONTAL_ALIGNMENT_RIGHT if end else HORIZONTAL_ALIGNMENT_LEFT if x < room*0.5 or i == marks.size() - 1 else HORIZONTAL_ALIGNMENT_CENTER, room, 13, 2, Look.INK if got else Look.MUTED)
