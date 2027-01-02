extends CanvasLayer
## The drawing board (docs/SHIP_DESIGN_MK1.md): parts on the left, the ship in the middle, what it
## would be able to do on the right. The simulation checks every drawing and works out the numbers.
const Look := preload("res://earned_eye/interface_theme.gd")
const Studio := preload("res://earned_eye/upgrade_studio.gd")
const DrawnShip := preload("res://earned_eye/drawn_ship.gd")
const DockWorks := preload("res://earned_eye/dock_works.gd")
const LEFT := 236.0
const RIGHT := 292.0
const STRIP := 104.0
const FOV := 30.0
## Squares under the ship, so that its size can be seen: one metre for small craft, five for ships.
const FLOOR := """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float square = 1.0;
uniform float reach = 20.0;
varying vec2 at;
float lines(vec2 p) {
	vec2 w = fwidth(p);
	vec2 d = abs(fract(p - 0.5) - 0.5)/max(w, vec2(1e-5));
	return (1.0 - min(min(d.x, d.y), 1.0))*clamp(0.6/max(w.x, w.y) - 0.6, 0.0, 1.0);
}
void vertex() { at = (MODEL_MATRIX*vec4(VERTEX, 1.0)).xz; }
void fragment() {
	float fade = smoothstep(1.0, 0.15, length(at)/reach);
	ALBEDO = vec3(0.30, 0.62, 0.78);
	ALPHA = clamp(lines(at/square)*0.30 + lines(at/(square*5.0))*0.35, 0.0, 0.6)*fade*fade;
}"""
const WORDS := {
	"head":["Sensor head", "One large eye. The lightest nose there is."],
	"cabin":["Bridge", "Windows all round, and lamps for close work."],
	"mind":["Computer", "Somebody has to be home. Every ship needs one."],
	"reactor":["Reactor", "Makes power day and night, and more than twice as much heat."],
	"frame":["Short frame", "Open lattice: light, with two rows of small collars."],
	"spine":["Long frame", "Four rows of small collars for little mass."],
	"tank":["Tank", "Gas for the engine and the jets."],
	"hold":["Cargo hold", "Four containers in a cage."],
	"garden":["Greenhouse", "Earth, light and leaves under glass."],
	"lab":["Water lab", "A tank of living water to study."],
	"engine":["Engine", "One bell. It pushes, and it runs hot."],
	"twin":["Twin engine", "Two bells: twice the push, twice the heat."],
	"dish":["Dish", "Talks to those who are far away."],
	"radiator":["Radiator", "Gives heat away to the dark."],
	"solar":["Solar panel", "Power from sunlight. Enough for small ships."],
	"arm":["Arm", "Three joints and a claw."],
	"bay":["Drone bay", "Two drones wait in it, with room for what they bring."],
	"guard":["Launcher", "Six tubes. Good to have, even if you never need them."],
	"leg":["Landing leg", "Three or more stand firmly."],
	"jets":["Small jets", "Turn the ship. The farther from its middle, the better."],
	"pod":["Gas pod", "A little more gas, hung outside."]}
const FORMS := {
	"line":["Line", "Every part behind the one before, as in the probe. The lightest way to join them, and it pushes straight."],
	"cage":["Cage", "The part behind the nose is the heart. Four edges stand round it, and it grows backward. Opposite edges should weigh the same."],
	"ring":["Ring", "The part behind the nose is the heart. The others close a ring round it. Opposite parts should weigh the same."],
	"star":["Star", "The part behind the nose is the heart. Up to six arms stand out from it. Small jets far out on them turn it quickly."],
	"wedge":["Wedge", "The part behind the nose is the heart. Pairs of wings spread out and back. An odd one goes behind the heart."]}
const ROUND := [[0], [0, 2], [0, 1, 2, 3]]
const ROUND_WORDS := ["on one collar", "on both sides", "all the way round"]
const SIZES := [0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0, 1.2, 1.4, 1.6, 1.8, 2.0, 2.5, 3.0]

var host: Node
var shade: Control                        # what achievement_show.gd asks for
var view: SubViewport
var camera: Camera3D
var ship: DrawnShip
var floor_: MeshInstance3D                # squares to measure it by
var square := 1.0
var over: Control                         # the picture: turn it, zoom it, point at things
var parts_box: VBoxContainer
var part_buttons: Dictionary = {}         # id -> Button
var said: Label                           # about the part under the pointer
var round_button: Button
var strip: HBoxContainer
var form_buttons: Dictionary = {}         # id -> Button
var chips: Array[Button] = []
var acts: Dictionary = {}                 # fore, aft, off, undo -> Button
var name_edit: LineEdit
var begin: OptionButton
var size_slider: HSlider
var size_label: Label
var figures: Dictionary = {}              # id -> Label
var bars: Dictionary = {}                 # power, heat -> {bar, label}
var faults: VBoxContainer
var keep_button: Button
var drop_button: Button
var build_button: Button
var swarm_button: Button                  # many of a very small one (docs/SWARM_MK1.md)
var answer: Label

var title: Label
var makes: Dictionary = {}                # kind of part -> {known, built, next}: what the yard has worked out
var refitting := -1                       # which of the ships that fly is being rebuilt, -1 for none
var refit: Dictionary = {}                # what that takes
var ship_before: Dictionary = {}          # that ship as it flies now
var left_lying: Array = []                # the drawing that was on the board before
var drawing: Dictionary = {}
var was := ""                             # the name it is kept under; "" when it is new
var kept_as: Dictionary = {}              # as it was kept last
var checked: Dictionary = {}              # what check_drawing said
var past: Array[Dictionary] = []
var on_body := -1                         # the body part that is picked
var on_collar: Dictionary = {}            # {on, row, side} that is picked
var around := 1                           # of ROUND
var yaw := 0.75
var pitch := 0.28
var pull := 1.0
var distance := 40.0
var focus_before: Control
var sources: Array = []                   # what the list to begin from holds

func mount(eye: Node) -> void:
	name = "DesignDesk"
	host = eye
	layer = 41
	shade = Control.new()
	shade.theme = Look.theme()
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hall()
	over = Control.new()
	shade.add_child(over)
	over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	over.gui_input.connect(on_picture)
	over.draw.connect(draw_marks)
	_left()
	_right()
	_bottom()
	_top()
	hide()

func _exit_tree() -> void:
	DrawnShip.forget()

# ------------------------------------------------------------------ the furniture

func _hall() -> void:
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.add_child(holder)
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view = SubViewport.new()
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.use_debanding = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	holder.add_child(view)
	camera = Camera3D.new()
	camera.fov = FOV
	camera.far = 2000.0
	camera.environment = Studio.hall_light()
	view.add_child(camera)
	camera.current = true
	for lamp in [[Vector3(-38, -42, 0), Color(1.0, 0.92, 0.80), 2.6, true], [Vector3(-16, 148, 0), Color(0.62, 0.80, 1.0), 1.9, false], [Vector3(30, 40, 0), Color(0.70, 0.80, 1.0), 0.45, false]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = lamp[0]
		light.light_color = lamp[1]
		light.light_energy = lamp[2]
		light.shadow_enabled = lamp[3]
		light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		light.directional_shadow_max_distance = 260.0
		view.add_child(light)
	floor_ = MeshInstance3D.new()
	floor_.mesh = PlaneMesh.new()
	floor_.material_override = Studio.painted(FLOOR)
	floor_.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.add_child(floor_)
	ship = DrawnShip.new()
	view.add_child(ship)

func _panel(preset: int, wide: float) -> VBoxContainer:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", Look.box(Color(Look.BASALT, 0.92), 14, 12, 0, Look.LINE))
	box.custom_minimum_size.x = wide
	shade.add_child(box)
	box.set_anchors_and_offsets_preset(preset)
	if preset == Control.PRESET_RIGHT_WIDE:
		box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	box.add_child(column)
	return column

func _button(under: Node, words: String, act: Callable) -> Button:
	var button := Button.new()
	button.text = words
	button.pressed.connect(act)
	under.add_child(button)
	return button

func _left() -> void:
	parts_box = _panel(Control.PRESET_LEFT_WIDE, LEFT)
	title = Look.text("DRAWING BOARD", Look.HEADING)
	title.theme_type_variation = "HeadingLabel"
	parts_box.add_child(title)
	for group in [["Along the body", ["head", "cabin", "mind", "reactor", "frame", "spine", "tank", "hold", "garden", "lab", "engine", "twin"]], ["On the small collars", ["jets", "radiator", "solar", "dish", "arm", "pod", "leg", "bay", "guard"]]]:
		parts_box.add_child(Look.text(group[0], Look.SMALL, Look.ICE))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 4)
		grid.add_theme_constant_override("v_separation", 3)
		parts_box.add_child(grid)
		for id in group[1]:
			var button := _button(grid, WORDS[id][0], add_part.bind(id))
			button.add_theme_font_size_override("font_size", 12)
			button.clip_text = true
			button.custom_minimum_size = Vector2((LEFT - 34.0)*0.5, 29)
			button.mouse_entered.connect(tell.bind(id))
			button.focus_entered.connect(tell.bind(id))
			part_buttons[id] = button
		if group[0].begins_with("On"):
			round_button = _button(parts_box, "", func() -> void:
				around = (around + 1) % ROUND.size()
				refresh())
			round_button.add_theme_font_size_override("font_size", 12)
	said = Look.text("", Look.SMALL, Look.MUTED)
	said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	said.custom_minimum_size = Vector2(LEFT - 30, 92)
	parts_box.add_child(said)

func _figure(under: Node, id: String, words: String) -> void:
	var line := HBoxContainer.new()
	under.add_child(line)
	var label := Look.text(words, Look.SMALL, Look.MUTED)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(label)
	figures[id] = Look.text("", Look.BODY)
	line.add_child(figures[id])

func _right() -> void:
	var column := _panel(Control.PRESET_RIGHT_WIDE, RIGHT)
	begin = OptionButton.new()
	begin.clip_text = true
	begin.item_selected.connect(func(i: int) -> void: begin_from(i))
	column.add_child(begin)
	name_edit = LineEdit.new()
	name_edit.placeholder_text = "Its name"
	name_edit.max_length = 24
	name_edit.text_changed.connect(func(t: String) -> void:
		drawing["name"] = t.strip_edges()
		check()
		refresh())
	column.add_child(name_edit)
	size_label = Look.text("", Look.SMALL, Look.MUTED)
	column.add_child(size_label)
	size_slider = HSlider.new()
	size_slider.max_value = SIZES.size() - 1
	size_slider.step = 1
	size_slider.value_changed.connect(func(v: float) -> void: resize(SIZES[int(v)]))
	column.add_child(size_slider)
	_figure(column, "mass", "Mass, tanks full")
	_figure(column, "speed", "Speed it can gain")
	_figure(column, "push", "Push of its engine")
	_figure(column, "about", "To turn round")
	_figure(column, "stores", "Room for cargo")
	for kind in [["power", "Power", Look.ICE], ["heat", "Heat", Look.AMBER]]:
		var label := Look.text("", Look.SMALL, Look.MUTED)
		column.add_child(label)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.max_value = 1.0
		bar.step = 0.0
		bar.custom_minimum_size.y = 8
		bar.add_theme_stylebox_override("background", Look.box(Look.RAISED, 0, 0, 3))
		bar.add_theme_stylebox_override("fill", Look.box(kind[2], 0, 0, 3))
		column.add_child(bar)
		bars[kind[0]] = {"bar":bar, "label":label, "words":kind[1], "ink":kind[2]}
	_figure(column, "iron", "Iron")
	_figure(column, "heavy", "Heavy metal")
	_figure(column, "work", "Work for the builder bot")
	faults = VBoxContainer.new()
	faults.custom_minimum_size.y = 118
	faults.add_theme_constant_override("separation", 2)
	column.add_child(faults)
	answer = Look.text("", Look.SMALL, Look.MUTED)
	answer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	answer.custom_minimum_size = Vector2(RIGHT - 30, 34)
	column.add_child(answer)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	column.add_child(line)
	keep_button = _button(line, "Keep the drawing", keep)
	keep_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drop_button = _button(line, "Throw away", drop)
	line = HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	column.add_child(line)
	build_button = _button(line, "Have it built", build)
	build_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	build_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	swarm_button = _button(line, "Make a swarm", make_swarm)
	swarm_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(column, "Close [Esc]", close)

func _bottom() -> void:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", Look.box(Color(Look.BASALT, 0.80), 10, 8, 8, Look.LINE))
	shade.add_child(box)
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.anchor_right = 1.0
	box.offset_left = LEFT + 12
	box.offset_right = -RIGHT - 12
	box.offset_top = -STRIP
	box.offset_bottom = -10
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	box.add_child(column)
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.custom_minimum_size.y = 40
	column.add_child(scroll)
	strip = HBoxContainer.new()
	strip.add_theme_constant_override("separation", 3)
	scroll.add_child(strip)
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 8)
	column.add_child(line)
	acts["fore"] = _button(line, "Move forward", move_part.bind(-1))
	acts["aft"] = _button(line, "Move back", move_part.bind(1))
	acts["off"] = _button(line, "Take it off [Del]", take_off)
	acts["undo"] = _button(line, "Undo [Ctrl+Z]", undo)
	acts["make"] = _button(line, "Change its make", change_make)
	acts["newest"] = _button(line, "Newest makes", all_newest)
	for b in acts.values():
		b.add_theme_font_size_override("font_size", 13)

## How the parts are joined, with a small drawing of each way.
func _top() -> void:
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 6)
	shade.add_child(line)
	line.anchor_right = 1.0
	line.offset_left = LEFT + 12
	line.offset_right = -RIGHT - 12
	line.offset_top = 10
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for id in FORMS:
		var button := _button(line, "       " + FORMS[id][0], reform.bind(id))
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(98, 40)
		button.add_theme_font_size_override("font_size", 13)
		button.mouse_entered.connect(tell_form.bind(id))
		button.focus_entered.connect(tell_form.bind(id))
		button.draw.connect(_sign.bind(button, id))
		form_buttons[id] = button

static func _sign(on: Button, id: String) -> void:
	var c := Vector2(22, on.size.y*0.5)
	var ink := Look.AMBER if on.button_pressed else Look.ICE
	var r := 11.0
	match id:
		"line":
			on.draw_line(c - Vector2(r, 0), c + Vector2(r, 0), ink, 5.0, true)
		"ring":
			on.draw_arc(c, r, 0, TAU, 32, ink, 3.0, true)
		"star":
			for i in range(6):
				on.draw_line(c, c + Vector2.from_angle(TAU*i/6.0 + PI*0.5)*r, ink, 2.5, true)
		"wedge":
			on.draw_polyline([c + Vector2(-9, 9), c + Vector2(0, -9), c + Vector2(9, 9)], ink, 3.0, true)
		"cage":
			on.draw_rect(Rect2(c - Vector2(9, 9), Vector2(18, 18)), ink, false, 2.5)
	on.draw_circle(c, 3.5, ink)

func tell_form(id: String) -> void:
	said.text = "%s. %s" % FORMS[id]

func reform(id: String) -> void:
	tell_form(id)
	if String(drawing["form"]) != id:
		_try(func() -> void: drawing["form"] = id)
	refresh()

# ------------------------------------------------------------------ opening and closing

func open() -> bool:
	if not host.sim.has_method("get_drawing_parts") or not host.sim.get_yard().get("bot", false):
		return false
	focus_before = get_viewport().gui_get_focus_owner()
	ship.learn(host.sim)
	makes = host.sim.get_drawing_makes()
	show()
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	host.feed.render_target_update_mode = SubViewport.UPDATE_DISABLED      # the dock is not seen behind the board
	answer.text = ""
	_list_sources()
	if drawing.is_empty():
		begin_from(0)
	else:
		_changed()
	part_buttons["tank"].grab_focus()
	return true

func close() -> void:
	if not visible:
		return
	hide()
	if refitting >= 0:
		refitting = -1
		drawing = left_lying[0]
		was = left_lying[1]
		kept_as = left_lying[2]
		past.clear()
		name_edit.editable = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	host.feed.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if is_instance_valid(focus_before) and focus_before.is_visible_in_tree():
		focus_before.grab_focus()

## The same board for a ship that flies already (docs/SHIP_MAKES_MK1.md): it comes back into the berth,
## keeps the parts that stay, and leaves as its next version.
func open_refit(which: int) -> bool:
	var ships: Array = host.sim.get_own_ships()
	if which < 0 or which >= ships.size() or host.sim.get_yard().is_empty():
		return false
	left_lying = [drawing, was, kept_as]
	refitting = which
	ship_before = ships[which]
	drawing = ship_before["drawing"].duplicate(true)
	was = ""
	kept_as = drawing.duplicate(true)
	past.clear()
	on_body = -1
	on_collar = {}
	pull = 1.0
	name_edit.text = drawing["name"]
	name_edit.editable = false
	return open()

## The player's own drawings first, then the ready-made ones.
func _list_sources() -> void:
	sources = []
	begin.clear()
	for d in host.sim.get_drawings():
		sources.append({"drawing":d, "own":true})
		begin.add_item(d["name"])
	for d in host.sim.get_drawing_starts():
		sources.append({"drawing":d, "own":false})
		begin.add_item("Begin from: " + String(d["name"]))
	for i in range(sources.size()):
		if sources[i]["own"] and sources[i]["drawing"]["name"] == was:
			begin.select(i)

func begin_from(i: int) -> void:
	var from: Dictionary = sources[i]
	if not drawing.is_empty():
		_remember()
	drawing = from["drawing"].duplicate(true)
	was = drawing["name"] if from["own"] else ""
	kept_as = drawing.duplicate(true) if from["own"] else {}
	begin.select(i)
	on_body = -1
	on_collar = {}
	pull = 1.0
	_changed()

# ------------------------------------------------------------------ changing the drawing

func _remember() -> void:
	past.append({"drawing":drawing.duplicate(true), "was":was})
	if past.size() > 60:
		past.pop_front()

func undo() -> void:
	if past.is_empty():
		return
	var back: Dictionary = past.pop_back()
	drawing = back["drawing"]
	# Kept or thrown away since: what the yard holds does not go back with the drawing.
	var held: Array = host.sim.get_drawings().filter(func(d): return d["name"] == back["was"])
	was = back["was"] if not held.is_empty() else ""
	kept_as = held[0].duplicate(true) if not held.is_empty() else {}
	on_body = -1
	on_collar = {}
	_changed()

## Makes a change, unless the yard says that it is no drawing any more.
func _try(change: Callable) -> bool:
	var picked := [on_body, on_collar.duplicate()]
	_remember()
	change.call()
	var says: Dictionary = host.sim.check_drawing(drawing, was)
	if String(says["refused"]) != "":
		drawing = past.pop_back()["drawing"]
		on_body = picked[0]
		on_collar = picked[1]
		answer.text = String(says["refused"]) + "."
		check()
		refresh()
		return false
	answer.text = ""
	_changed()
	return true

func _changed() -> void:
	check()
	on_body = mini(on_body, drawing["body"].size() - 1)
	ship.show_drawing(drawing)
	var big := float(drawing["size"])
	var whole := maxf(maxf(ship.long, ship.wide*2.0)*big, 1.0)
	square = 0.5 if whole < 5.0 else 1.0 if whole < 25.0 else 5.0
	floor_.scale = Vector3(whole*2.4, 1.0, whole*2.4)
	floor_.position.y = -(ship.tall + 0.4)*big
	floor_.material_override.set_shader_parameter("square", square)
	floor_.material_override.set_shader_parameter("reach", whole*1.15)
	name_edit.text = drawing["name"] if name_edit.text.strip_edges() != drawing["name"] else name_edit.text
	refresh()

func check() -> void:
	checked = host.sim.check_drawing(drawing, was)
	refit = host.sim.check_refit(refitting, drawing) if refitting >= 0 else {}

func _place(i: int) -> String:
	return ship.kinds[drawing["body"][i]]["place"]

## The newest make of this kind of part that the yard knows.
func newest(id: String) -> String:
	var known := int(makes.get(DrawnShip.base(id), {}).get("known", 1))
	return DrawnShip.base(id) + (str(known) if known > 1 else "")

static func called(id: String) -> String:
	return WORDS[DrawnShip.base(id)][0] + (" %d" % DrawnShip.make_of(id) if DrawnShip.make_of(id) > 1 else "")

## The picked part in its next make, and after the newest in its first again.
func change_make() -> void:
	var at := _at(on_collar["on"], on_collar["row"], on_collar["side"]) if not on_collar.is_empty() else -1
	if at < 0 and on_body < 0:
		return
	var id: String = drawing["outside"][at]["part"] if at >= 0 else drawing["body"][on_body]
	var make := DrawnShip.make_of(id) % int(makes[DrawnShip.base(id)]["known"]) + 1
	var to := DrawnShip.base(id) + (str(make) if make > 1 else "")
	_try(func() -> void:
		if at < 0:
			drawing["body"][on_body] = to
			return
		for step in ROUND[around]:           # those opposite as well, when they are the same
			var i := _at(on_collar["on"], on_collar["row"], (int(on_collar["side"]) + int(step)) % 4)
			if i >= 0 and drawing["outside"][i]["part"] == id:
				drawing["outside"][i]["part"] = to)
	tell(to)

func _older() -> bool:
	return drawing["body"].any(func(id): return newest(id) != id) or drawing["outside"].any(func(f): return newest(f["part"]) != f["part"])

func all_newest() -> void:
	_try(func() -> void:
		drawing["body"] = drawing["body"].map(newest)
		for f in drawing["outside"]:
			f["part"] = newest(f["part"]))

func add_part(id: String) -> void:
	id = newest(id)
	tell(id)
	if ship.kinds[id]["place"] == "outside":
		_hang(id)
		return
	_try(func() -> void:
		var body: Array = drawing["body"]
		match ship.kinds[id]["place"]:
			"nose":
				if not body.is_empty() and _place(0) == "nose":
					body[0] = id
				else:
					_open_gap(0, id)
				on_body = 0
			"stern":
				if not body.is_empty() and _place(body.size() - 1) == "stern":
					body[body.size() - 1] = id
				else:
					body.append(id)
				on_body = body.size() - 1
			_:
				var last := body.size() - 1 if not body.is_empty() and _place(body.size() - 1) == "stern" else body.size()
				var at := clampi(on_body + 1, 0, last) if on_body >= 0 else last
				_open_gap(at, id)
				on_body = at
		on_collar = {})

func _open_gap(at: int, id: String) -> void:
	drawing["body"].insert(at, id)
	for f in drawing["outside"]:
		if int(f["on"]) >= at:
			f["on"] = int(f["on"]) + 1

func _at(on: int, row: int, side: int) -> int:
	for i in range(drawing["outside"].size()):
		var f: Dictionary = drawing["outside"][i]
		if int(f["on"]) == on and int(f["row"]) == row and int(f["side"]) == side:
			return i
	return -1

## A part goes on the picked collar and those opposite, or on the first that are free.
func _hang(id: String) -> void:
	var to := on_collar
	if to.is_empty():
		to = _free_collar()
	if to.is_empty():
		answer.text = "Every small collar is taken. A frame brings more."
		return
	_try(func() -> void:
		for step in ROUND[around]:
			var side := (int(to["side"]) + int(step)) % 4
			var there := _at(to["on"], to["row"], side)
			if there >= 0 and around > 0 and step != 0 and to != on_collar:
				continue
			if there >= 0:
				drawing["outside"].remove_at(there)
			drawing["outside"].append({"on":to["on"], "row":to["row"], "side":side, "part":id}))

func _free_collar() -> Dictionary:
	var order: Array = range(drawing["body"].size())
	if on_body >= 0:             # the picked part first
		order.erase(on_body)
		order.push_front(on_body)
	for on in order:
		for row in range(int(ship.kinds[drawing["body"][on]]["collars"])):
			for side in range(4):
				if ROUND[around].all(func(step): return _at(on, row, (side + step) % 4) < 0):
					return {"on":on, "row":row, "side":side}
	return {}

func move_part(way: int) -> void:
	var i := on_body
	var j := i + way
	if i < 0 or j < 0 or j >= drawing["body"].size() or _place(i) != "body" or _place(j) != "body":
		return
	_try(func() -> void:
		var id: String = drawing["body"][i]
		drawing["body"][i] = drawing["body"][j]
		drawing["body"][j] = id
		for f in drawing["outside"]:
			f["on"] = j if int(f["on"]) == i else i if int(f["on"]) == j else f["on"]
		on_body = j
		on_collar = {})

func take_off() -> void:
	if not on_collar.is_empty():
		if _at(on_collar["on"], on_collar["row"], on_collar["side"]) < 0:
			return
		_try(func() -> void:
			for step in ROUND[around]:
				var i := _at(on_collar["on"], on_collar["row"], (int(on_collar["side"]) + int(step)) % 4)
				if i >= 0:
					drawing["outside"].remove_at(i))
		return
	if on_body < 0:
		return
	_try(func() -> void:
		var gone := on_body
		drawing["body"].remove_at(gone)
		drawing["outside"] = drawing["outside"].filter(func(f): return int(f["on"]) != gone)
		for f in drawing["outside"]:
			if int(f["on"]) > gone:
				f["on"] = int(f["on"]) - 1
		on_body = mini(gone, drawing["body"].size() - 1))

func resize(to: float) -> void:
	if drawing.is_empty() or is_equal_approx(float(drawing["size"]), to):
		return
	_try(func() -> void: drawing["size"] = to)

func keep() -> void:
	if host.sim.keep_drawing(drawing, was):
		was = drawing["name"]
		kept_as = drawing.duplicate(true)
		answer.text = "%s is in the drawer." % was
	check()
	_list_sources()
	refresh()

func drop() -> void:
	if was == "" or not host.sim.drop_drawing(was):
		return
	answer.text = "%s is gone from the drawer. It stays on the board until you leave it." % was
	was = ""
	kept_as = {}
	check()
	_list_sources()
	refresh()

## The builder bot's helpers begin in the berth beside the yard, and the player sees it grow.
func build() -> void:
	if not (host.sim.refit_ship(refitting, drawing) if refitting >= 0 else host.sim.begin_ship(was)):
		refresh()
		return
	host.free_flight.read_yard(host.sim)
	close()
	host.yard_desk.refresh()
	host.free_flight.want_berth = true

## As many as the rack under the ship can carry.
func make_swarm() -> void:
	if not host.sim.begin_swarm(was, int(checked.get("swarm_fits", 0))):
		refresh()
		return
	host.free_flight.read_yard(host.sim)
	close()
	host.yard_desk.refresh()
	host.free_flight.want_rack = true

func pick_body(i: int) -> void:
	on_body = i
	on_collar = {}
	tell(drawing["body"][i])
	refresh()

func pick_collar(c: Dictionary) -> void:
	on_collar = c
	on_body = c["on"]
	var i := _at(c["on"], c["row"], c["side"])
	if i >= 0:
		tell(drawing["outside"][i]["part"])
	refresh()

# ------------------------------------------------------------------ what is said of it

func tell(id: String) -> void:
	var k: Dictionary = ship.kinds.get(id, {})
	if k.is_empty():
		return
	var facts: Array[String] = ["%.0f kg" % (float(k["iron_kg"]) + float(k["heavy_kg"]))]
	if float(k["gas_kg"]) > 0.0:
		facts.append("holds %.0f kg of gas" % float(k["gas_kg"]))
	if float(k["stores_kg"]) > 0.0:
		facts.append("room for %.0f kg" % float(k["stores_kg"]))
	if float(k["power_w"]) > 0.0 or float(k["sun_w"]) > 0.0:
		facts.append("makes " + watts(float(k["power_w"]) + float(k["sun_w"])))
	elif float(k["power_w"]) < 0.0:
		facts.append("uses " + watts(-float(k["power_w"])))
	if float(k["shed_w"]) > 0.0:
		facts.append("gives away %s of heat" % watts(float(k["shed_w"])))
	elif float(k["heat_w"]) > 1000.0:
		facts.append("%s of heat" % watts(float(k["heat_w"])))
	if float(k["thrust_n"]) > 0.0:
		facts.append("pushes with %.0f kN" % (float(k["thrust_n"])/1000.0))
	said.text = "%s. %s\n%s at size 1.%s" % [called(id), WORDS[DrawnShip.base(id)][1], ", ".join(facts), learnt(id)]

## How far the yard is with the next make of it.
func learnt(id: String) -> String:
	var m: Dictionary = makes.get(DrawnShip.base(id), {})
	if m.is_empty() or float(m["next"]) <= 0.0:
		return ""
	return "\nBuilt so far: %s of %d, and the yard works out make %d." % [String.num(float(m["built"]), 1).trim_suffix(".0"), int(m["next"]), int(m["known"]) + 1]

static func watts(w: float) -> String:
	return "%.1f kW" % (w/1000.0) if w >= 1000.0 else "%.0f W" % w

static func weight(kg: float) -> String:
	return "%.1f t" % (kg/1000.0) if kg >= 1000.0 else "%.0f kg" % kg

func refresh() -> void:
	if drawing.is_empty() or checked.is_empty():
		return
	var again := refitting >= 0
	title.text = "REFIT  %s %s" % [String(drawing["name"]).to_upper(), ship_before["version"]] if again else "DRAWING BOARD"
	title.add_theme_font_size_override("font_size", Look.HEADING if not again or title.text.length() < 20 else Look.BODY)
	for id in part_buttons:
		part_buttons[id].text = called(newest(id))
	round_button.text = "Hang it " + ROUND_WORDS[around]
	_chips()
	for id in form_buttons:
		form_buttons[id].set_pressed_no_signal(id == drawing["form"])
		form_buttons[id].queue_redraw()
	var can_move := func(way: int) -> bool:
		var j := on_body + way
		return on_body >= 0 and on_collar.is_empty() and j >= 0 and j < drawing["body"].size() and _place(on_body) == "body" and _place(j) == "body"
	acts["fore"].disabled = not can_move.call(-1)
	acts["aft"].disabled = not can_move.call(1)
	acts["off"].disabled = on_body < 0 if on_collar.is_empty() else _at(on_collar["on"], on_collar["row"], on_collar["side"]) < 0
	acts["undo"].disabled = past.is_empty()
	var picked := ""
	if not on_collar.is_empty():
		var there := _at(on_collar["on"], on_collar["row"], on_collar["side"])
		picked = drawing["outside"][there]["part"] if there >= 0 else ""
	elif on_body >= 0:
		picked = drawing["body"][on_body]
	var any_newer: bool = makes.values().any(func(m): return int(m["known"]) > 1)
	acts["make"].visible = any_newer
	acts["make"].disabled = picked == "" or int(makes[DrawnShip.base(picked)]["known"]) < 2
	acts["newest"].visible = any_newer
	acts["newest"].disabled = not _older()
	size_slider.set_value_no_signal(SIZES.find(SIZES.reduce(func(a, b): return b if absf(b - float(drawing["size"])) < absf(a - float(drawing["size"])) else a)))
	size_label.text = "Size %.1f:  %.1f m long.  A square is %s m" % [float(drawing["size"]), float(checked.get("long_m", 0.0)), str(square).trim_suffix(".0")]
	figures["mass"].text = weight(float(checked["dry_kg"]) + float(checked["gas_kg"]))
	figures["speed"].text = "%.0f m/s" % float(checked["speed_mps"])
	figures["push"].text = "%.1f m/s²" % float(checked["push_mps2"])
	figures["about"].text = "%.0f s" % float(checked["about_s"]) if float(checked["about_s"]) > 0.0 else "it cannot"
	figures["stores"].text = weight(float(checked["stores_kg"]))
	var cost: Dictionary = refit if again and refit.has("work_s") else checked
	figures["iron"].text = weight(float(cost["iron_kg"]))
	figures["heavy"].text = weight(float(cost["heavy_kg"]))
	figures["work"].text = DockWorks.span(float(cost["work_s"]))
	_bar("power", float(checked["power_used_w"]), float(checked["power_made_w"]) + float(checked["sun_w"]), "%s used of %s")
	_bar("heat", float(checked["heat_w"]), float(checked["shed_w"]), "%s made, %s given away")
	for n in faults.get_children():
		n.queue_free()
	for f in checked["faults"].slice(0, 4):
		faults.add_child(_wrapped(String(f["words"]) + ".", Look.RED))
	if checked["faults"].is_empty():
		faults.add_child(_wrapped("This ship would fly.", Look.GREEN))
	var changed: bool = was == "" or drawing != kept_as
	keep_button.disabled = String(checked["blocker"]) != "" or not changed
	keep_button.text = "Keep the drawing" if changed else "Kept"
	keep_button.tooltip_text = String(checked["blocker"])
	drop_button.visible = was != ""
	var why := String(host.sim.get_ship_blocker(was)) if was != "" and not changed else "Keep the drawing first"
	build_button.disabled = why != ""
	build_button.text = "Have it built" if why == "" or why.begins_with("Keep") or not checked["faults"].is_empty() else why
	swarm_button.visible = host.sim.has_method("get_swarm") and float(drawing["size"]) <= float(checked.get("swarm_size", 0.0)) + 0.001
	if swarm_button.visible:
		var not_now := String(host.sim.get_swarm_blocker(was)) if was != "" and not changed else "Keep the drawing first"
		swarm_button.disabled = not_now != ""
		swarm_button.tooltip_text = not_now
		swarm_button.text = "A swarm of %d" % int(checked["swarm_fits"])
	begin.visible = not again
	keep_button.visible = not again
	if again:
		drop_button.visible = false
		swarm_button.visible = false
		var stop := String(refit["blocker"])
		build_button.disabled = stop != ""
		build_button.text = "Rebuild it as %s %s" % [drawing["name"], refit.get("version", "")] if stop == "" else stop
		if stop == "" and answer.text == "":
			answer.text = "Parts that stay are kept. The old ones are melted down for the new."
		over.queue_redraw()
		return
	if answer.text == "" and String(checked["blocker"]) != "" and changed:
		answer.text = String(checked["blocker"]) + "."
	elif String(checked["blocker"]) == "" and answer.text.begins_with("Give it a name") or answer.text.begins_with("Another drawing") and String(checked["blocker"]) == "":
		answer.text = ""
	over.queue_redraw()

func _bar(id: String, used: float, most: float, words: String) -> void:
	bars[id]["label"].text = "%s:  %s" % [bars[id]["words"], words % [watts(used), watts(most)]]
	bars[id]["label"].add_theme_color_override("font_color", Look.RED if used > most else Look.MUTED)
	bars[id]["bar"].value = clampf(used/maxf(most, 1.0), 0.0, 1.0)
	bars[id]["bar"].modulate = Color(1.0, 0.55, 0.5) if used > most else Color.WHITE

func _wrapped(words: String, ink: Color) -> Label:
	var label := Look.text(words, Look.SMALL, ink)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = RIGHT - 30
	return label

## The line of body parts, nose first.
func _chips() -> void:
	var body: Array = drawing["body"]
	while chips.size() < body.size():
		var i := chips.size()
		var chip := _button(strip, "", func() -> void: pick_body(i))
		chip.toggle_mode = true
		chip.add_theme_font_size_override("font_size", 12)
		chips.append(chip)
	for i in range(chips.size()):
		chips[i].visible = i < body.size()
		if i < body.size():
			chips[i].text = called(body[i])
			chips[i].set_pressed_no_signal(i == on_body and on_collar.is_empty())

# ------------------------------------------------------------------ the picture

func _process(delta: float) -> void:
	if not visible:
		return
	if host.free_flight == null or host.free_flight.away() or not host.free_flight.yard.get("bot", false):
		close()
		return
	aim(delta)
	over.queue_redraw()

## The whole ship fits between the panels, from wherever it is looked at.
func aim(delta: float) -> void:
	var all := Vector2(maxf(shade.size.x, 1.0), maxf(shade.size.y, 1.0))
	var free := Vector2(maxf(all.x - LEFT - RIGHT - 60.0, 200.0), maxf(all.y - STRIP - 104.0, 200.0))
	var half := maxf(ship.long*0.5, 2.5)*float(drawing.get("size", 1.0))
	var thick := ship.wide*float(drawing.get("size", 1.0))
	var up := ship.tall*float(drawing.get("size", 1.0))
	var tall := tan(deg_to_rad(FOV*0.5))
	var wide := half*absf(cos(yaw)) + thick*absf(sin(yaw))
	var high := (half*absf(sin(yaw)) + thick*absf(cos(yaw)))*absf(sin(pitch)) + up*cos(pitch)
	var need := maxf(wide/(tall*free.x/all.y), high/(tall*free.y/all.y)) + half*absf(sin(yaw))*0.55
	distance = lerpf(distance, need/pull, 1.0 if delta <= 0.0 else 1.0 - exp(-7.0*delta))
	var from := Vector3(cos(pitch)*cos(yaw), sin(pitch), -cos(pitch)*sin(yaw))*distance
	camera.transform = Transform3D(Basis.looking_at(-from, Vector3.UP), from)
	camera.near = maxf(distance*0.02, 0.02)
	camera.h_offset = tall*distance*(RIGHT - LEFT)/all.y
	camera.v_offset = -tall*distance*(STRIP - 54.0)/all.y

func screen(at: Vector3) -> Vector2:
	return camera.unproject_position(at)*over.size/Vector2(view.size)

## Every small collar that faces the eye: [{on, row, side, at, taken}].
func collars() -> Array:
	var all: Array = []
	for on in range(drawing["body"].size()):
		for row in range(int(ship.kinds[drawing["body"][on]]["collars"])):
			for side in range(4):
				var t := ship.global_transform*ship.collar(on, row, side)
				if t.basis.y.normalized().dot((camera.global_position - t.origin).normalized()) > -0.15 and not _behind(on, t.origin):
					all.append({"on":on, "row":row, "side":side, "at":screen(t.origin), "taken":_at(on, row, side) >= 0})
	return all

## In a ring or a star other parts can stand before it.
func _behind(on: int, at: Vector3) -> bool:
	if drawing["form"] == "line":
		return false
	for i in range(ship.seats.size()):
		if i != on:
			var t := ship.global_transform*ship.seats[i]
			var near := Geometry3D.get_closest_points_between_segments(camera.global_position, at, t.origin, t*Vector3(0, 0, _long(i)))
			if near[0].distance_to(near[1]) < DrawnShip.R*0.9*ship.scale.x:
				return true
	return false

func _long(i: int) -> float:
	return float(ship.kinds[drawing["body"][i]]["long_m"])

## The nearest one.
func body_under(at: Vector2) -> int:
	var order: Array = range(drawing["body"].size())
	var far := order.map(func(i): return camera.global_position.distance_to(ship.global_transform*ship.seats[i]*Vector3(0, 0, _long(i)*0.5)))
	order.sort_custom(func(i, j): return far[i] < far[j])
	for i in order:
		var t := ship.global_transform*ship.seats[i]
		var a := screen(t.origin)
		var b := screen(t*Vector3(0, 0, _long(i)))
		var r := screen(t.origin + camera.global_basis.y*DrawnShip.R*ship.scale.x).distance_to(a)
		if a.distance_to(b) < r*0.5:             # seen from its end
			if at.distance_to((a + b)*0.5) < r:
				return i
			continue
		if Geometry2D.get_closest_point_to_segment(at, a, b).distance_to(at) < r and absf((at - (a + b)*0.5).dot((b - a).normalized())) <= a.distance_to(b)*0.5 + 2.0:
			return i
	return -1

var pressed_at := Vector2.ZERO
func on_picture(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		yaw = wrapf(yaw - event.relative.x*0.008, -PI, PI)
		pitch = clampf(pitch + event.relative.y*0.006, -1.3, 1.3)
	elif event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			pull = clampf(pull*(1.12 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 0.89), 0.5, 4.0)
		elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			pressed_at = event.position
		elif event.button_index == MOUSE_BUTTON_LEFT and pressed_at.distance_to(event.position) < 6.0:
			point_at(event.position)
	over.accept_event()

func point_at(at: Vector2) -> void:
	var best := {}
	for c in collars():
		if at.distance_to(c["at"]) < 15.0 and (best.is_empty() or at.distance_to(c["at"]) < at.distance_to(best["at"])):
			best = c
	if not best.is_empty():
		pick_collar({"on":best["on"], "row":best["row"], "side":best["side"]})
		return
	var i := body_under(at)
	if i >= 0:
		pick_body(i)
	else:
		on_body = -1
		on_collar = {}
		refresh()

func draw_marks() -> void:
	if drawing.is_empty() or ship.seats.size() != drawing["body"].size():
		return
	for c in collars():
		var mine: bool = not on_collar.is_empty() and c["on"] == on_collar["on"] and c["row"] == on_collar["row"] and ROUND[around].any(func(step): return (int(on_collar["side"]) + int(step)) % 4 == c["side"])
		if mine:
			over.draw_arc(c["at"], 11.0, 0, TAU, 28, Look.AMBER, 2.5, true)
		elif not c["taken"]:
			over.draw_arc(c["at"], 6.0, 0, TAU, 20, Color(Look.ICE, 0.75), 1.5, true)
	if on_body >= 0 and on_collar.is_empty():      # a bracket under the picked part
		var t := ship.global_transform*ship.seats[on_body]
		var a := screen(t*Vector3(0, -DrawnShip.R*1.15, 0))
		var b := screen(t*Vector3(0, -DrawnShip.R*1.15, _long(on_body)))
		over.draw_line(a, b, Look.AMBER, 2.5, true)
		for p in [a, b]:
			over.draw_line(p, p - Vector2(0, 9), Look.AMBER, 2.5, true)
	if ship.long > 0.0 and checked.has("middle_m"):    # the centre of mass
		var m := screen(ship.global_transform*((Vector3(0, 0, float(checked["middle_m"])) + (checked["aside"] as Vector3))/maxf(float(drawing["size"]), 0.01) - Vector3(0, 0, ship.long*0.5)))
		over.draw_arc(m, 7.0, 0, TAU, 24, Look.INK, 1.5, true)
		over.draw_line(m - Vector2(11, 0), m + Vector2(11, 0), Look.INK, 1.0, true)
		over.draw_line(m - Vector2(0, 11), m + Vector2(0, 11), Look.INK, 1.0, true)

func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed:
		return
	var typing := name_edit.has_focus()
	if event.keycode == KEY_ESCAPE:
		close()
	elif event.keycode == KEY_Z and event.ctrl_pressed and not typing:
		undo()
	elif event.keycode in [KEY_DELETE, KEY_BACKSPACE] and not typing:
		take_off()
	elif typing and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		name_edit.release_focus()
		keep_button.grab_focus()
	elif typing or event.keycode in [KEY_TAB, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
		return
	get_viewport().set_input_as_handled()
