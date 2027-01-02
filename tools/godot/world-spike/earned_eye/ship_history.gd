extends CanvasLayer
## What a ship was before (docs/SHIP_MAKES_MK1.md): each of its versions side by side, as it looked
## then, with what was new about it and since when.
const Look := preload("res://earned_eye/interface_theme.gd")
const Studio := preload("res://earned_eye/upgrade_studio.gd")
const DrawnShip := preload("res://earned_eye/drawn_ship.gd")
const DesignDesk := preload("res://earned_eye/design_desk.gd")
const CARD := Vector2(300, 250)

var host: Node
var shade: Control                        # what achievement_show.gd asks for
var title: Label
var cards: HBoxContainer
var close_button: Button
var focus_before: Control

func mount(eye: Node) -> void:
	name = "ShipHistory"
	host = eye
	layer = 42
	shade = Control.new()
	shade.theme = Look.theme()
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = Color(Look.BASALT, 0.97)
	shade.add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	shade.add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 40)
	title = Look.text("", Look.HEADING)
	title.theme_type_variation = "HeadingLabel"
	column.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	cards = HBoxContainer.new()
	cards.add_theme_constant_override("separation", 14)
	scroll.add_child(cards)
	close_button = Button.new()
	close_button.text = "Close [Esc]"
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	close_button.pressed.connect(close)
	column.add_child(close_button)
	hide()

func open(which: int) -> bool:
	var ships: Array = host.sim.get_own_ships()
	if which < 0 or which >= ships.size():
		return false
	focus_before = get_viewport().gui_get_focus_owner()
	var s: Dictionary = ships[which]
	title.text = "%s, FROM THE FIRST TO %s" % [String(s["drawing"]["name"]).to_upper(), s["version"]]
	var all: Array = s["past"] + [s]
	for i in range(all.size()):
		_card(all[i], all[i - 1] if i > 0 else {}, i == all.size() - 1)
	show()
	close_button.grab_focus()
	return true

func close() -> void:
	if not visible:
		return
	hide()
	for c in cards.get_children():
		c.queue_free()
	if is_instance_valid(focus_before) and focus_before.is_visible_in_tree():
		focus_before.grab_focus()

static func when(since_s: float) -> String:
	return "Nobody wrote down when" if since_s < 0.0 else "Since day %d in orbit" % (floori(since_s/86400.0) + 1)

## What this version had that the one before it had not.
static func news(now: Dictionary, before: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	if before.is_empty():
		out.append("As it was first built")
		return out
	if now["form"] != before["form"]:
		out.append("Now a %s" % String(DesignDesk.FORMS[now["form"]][0]).to_lower())
	if not is_equal_approx(float(now["size"]), float(before["size"])):
		out.append("Size %.1f, it was %.1f" % [float(now["size"]), float(before["size"])])
	var left: Array = before["body"] + before["outside"].map(func(f): return f["part"])
	var more: Dictionary = {}
	for id in now["body"] + now["outside"].map(func(f): return f["part"]):
		if id in left:
			left.erase(id)
		else:
			more[id] = int(more.get(id, 0)) + 1
	for id in more:
		out.append("New: %s%s" % [DesignDesk.called(id), " × %d" % more[id] if more[id] > 1 else ""])
	if more.is_empty() and not left.is_empty():
		out.append("%d parts fewer" % left.size() if left.size() > 1 else "One part fewer")
	elif out.is_empty():
		out.append("The same parts in other places")
	return out

func _card(c: Dictionary, before: Dictionary, now: bool) -> void:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", Look.box(Look.RAISED if now else Color(Look.RAISED, 0.5), 12, 10, 8, Look.AMBER if now else Look.LINE))
	box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	cards.add_child(box)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(CARD.x, 500)
	box.add_child(column)
	column.add_child(_picture(c["drawing"]))
	column.add_child(Look.text("%s%s" % [c["version"], "   now" if now else ""], Look.HEADING, Look.AMBER if now else Look.INK))
	column.add_child(Look.text(when(float(c["since_s"])), Look.SMALL, Look.MUTED))
	var says: Dictionary = host.sim.check_drawing(c["drawing"], "")
	column.add_child(Look.text("%.1f m long,  gains %.0f m/s" % [float(says["long_m"]), float(says["speed_mps"])], Look.SMALL))
	if float(c["best_s"]) > 0.0:
		column.add_child(Look.text("Round the hoops in %.1f s" % float(c["best_s"]), Look.SMALL, Look.GREEN))
	var new := news(c["drawing"], before.get("drawing", {}))
	for i in range(mini(new.size(), 7)):
		column.add_child(Look.text(new[i] if i < 6 or new.size() == 7 else "and %d more" % (new.size() - 6), Look.SMALL, Look.ICE))

func _picture(d: Dictionary) -> Control:
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.custom_minimum_size = CARD
	holder.mouse_filter = Control.MOUSE_FILTER_PASS
	var view := SubViewport.new()
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ONCE      # it stands still
	holder.add_child(view)
	var ship := DrawnShip.new()
	view.add_child(ship)
	ship.learn(host.sim)
	ship.show_drawing(d)
	ship.scale = Vector3.ONE
	var camera := Camera3D.new()
	camera.fov = 30.0
	camera.environment = Studio.hall_light()
	view.add_child(camera)
	var half := maxf(ship.long*0.5, 2.5)
	var tall := tan(deg_to_rad(15.0))
	var yaw := 0.85
	var far := maxf((half*cos(yaw) + ship.wide*sin(yaw))/(tall*CARD.x/CARD.y), (half + ship.wide)*0.35/tall + ship.tall/tall*0.9)*0.86 + half*0.15
	var from := Vector3(cos(0.34)*cos(yaw), sin(0.34), -cos(0.34)*sin(yaw))*far
	camera.transform = Transform3D(Basis.looking_at(-from, Vector3.UP), from)
	for lamp in [[Vector3(-38, -42, 0), Color(1.0, 0.92, 0.80), 2.6], [Vector3(-16, 148, 0), Color(0.62, 0.80, 1.0), 1.9]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = lamp[0]
		light.light_color = lamp[1]
		light.light_energy = lamp[2]
		view.add_child(light)
	return holder

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
