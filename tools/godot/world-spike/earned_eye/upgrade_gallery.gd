extends VBoxContainer
## Your probe, as it stands now (docs/UPGRADE_REVEAL_MK1.md): turn it, and every part the
## player has fitted is named on it. Beside it is a picture of everything built so far. A
## picture opens that part: where it sits, and what it changed. What is not built yet is a
## drawing in light, in the place where it will go. Reads only.
const Look := preload("res://earned_eye/interface_theme.gd")
const Studio := preload("res://earned_eye/upgrade_studio.gd")
const Subject := preload("res://earned_eye/upgrade_subject.gd")
const Facts := preload("res://earned_eye/upgrade_facts.gd")
const Compare := preload("res://earned_eye/upgrade_compare.gd")
const Achievements := preload("res://earned_eye/achievements.gd")
const GOLD := Color("ffd98a")
const THUMB := Vector2i(184, 112)
const LIST_WIDTH := 412.0
const TURN_S := 46.0           # once round, when nobody has a hand on it
## In the order the road to orbit takes them. The rest follow as they come.
const ON_PROBE := ["lens", "scan-mirror", "fine-scan", "full-colour", "filter-red", "filter-green", "filter-blue", "collector", "battery", "drive", "road-wheels", "bit", "hard-bit", "starboard-arm", "xrf", "tray", "metrology", "screen", "vibration", "thruster", "fan-array", "launch-nozzle"]
const ON_GROUND := ["furnace", "tender", "tender-sled", "gas-bottle", "mirror-row-1", "mirror-row-2", "mirror-row-3", "mirror-row-4", "mirror-row-5", "launch-tank", "station", "strong-press", "reaction-cell", "sample-changer", "cache", "cache-wall", "fabricator", "recycler", "bot", "wide-tray", "track-rollers", "insulated-lead", "scout", "flyer"]
const IN_ORBIT := ["weld", "builder", "dock", "engine", "digger", "freighter", "probe", "silo", "factory", "center", "module-foundry", "module-laboratory", "module-hangar", "module-observatory", "module-receiver", "starlight", "star-beam", "great-heart", "great-ship", "great-voyage", "yard-bot", "yard-spine", "yard-hold", "yard-port", "yard-starboard", "yard-cooler", "yard-refinery", "yard-bridge", "yard-engine", "yard-own", "refit", "makes", "swarm", "ear", "child", "body"]

var host: Node
var studio: Studio
var camera_room: Studio        # makes the small pictures, one at a time
var picture: TextureRect
var over: Control
var list: ScrollContainer
var groups: VBoxContainer
var tally: Label
var detail: PanelContainer
var name_label: Label
var line_label: Label
var compare: Compare
var compare_title: Label
var now_label: Label
var again: Button
var without: Button
var back: Button
var offline: Label
var open_details: Button
var cards := {}                # id -> Button
var thumbs := {}               # id -> [n, Texture2D]
var states := {}
var tags: Array[Dictionary] = []
var selected := ""
var signature := "never"
var active := false
var queue: Array = []
var shooting := ""
var shot_wait := 0
var time := 0.0
var idle := 0.0
var pulled := 1.0              # the player's zoom

func mount(eye: Node) -> void:
	host = eye
	name = "UpgradeGallery"
	add_theme_constant_override("separation", 8)
	studio = Studio.new()
	add_child(studio)
	camera_room = Studio.new()
	add_child(camera_room)
	camera_room.view.size = THUMB*2
	offline = Label.new()
	offline.text = "The probe cannot be shown while the eye is off. Turn the optics on first."
	add_child(offline)
	var row := HBoxContainer.new()
	row.name = "Row"
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	picture = TextureRect.new()
	picture.texture = studio.view.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picture.custom_minimum_size = Vector2(300, 300)
	picture.clip_contents = true
	row.add_child(picture)
	over = Control.new()
	picture.add_child(over)
	over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	over.draw.connect(draw_tags)
	over.gui_input.connect(on_picture)
	picture.resized.connect(func():
		if picture.size.x > 4.0 and picture.size.y > 4.0:
			studio.view.size = Vector2i(picture.size*get_viewport().get_screen_transform().get_scale()))
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = LIST_WIDTH
	side.add_theme_constant_override("separation", 8)
	row.add_child(side)
	tally = Label.new()
	tally.theme_type_variation = "HeadingLabel"
	side.add_child(tally)
	_make_detail(side)
	list = ScrollContainer.new()
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(list)
	groups = VBoxContainer.new()
	groups.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	groups.add_theme_constant_override("separation", 10)
	list.add_child(groups)
	open_details = Button.new()
	open_details.text = "Mounts and plan"
	open_details.tooltip_text = "The drawing of every system and the six mounts on the stern"
	open_details.toggle_mode = true
	open_details.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_child(open_details)
	present(false)

func _make_detail(into: Control) -> void:
	detail = PanelContainer.new()
	into.add_child(detail)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	detail.add_child(box)
	name_label = Label.new()
	name_label.add_theme_font_override("font", Look.bold())
	name_label.add_theme_font_size_override("font_size", 24)
	box.add_child(name_label)
	line_label = _wrapped(box)
	compare_title = Label.new()
	compare_title.theme_type_variation = "MutedLabel"
	box.add_child(compare_title)
	compare = Compare.new()
	box.add_child(compare)
	now_label = _wrapped(box)
	now_label.add_theme_color_override("font_color", GOLD)
	var row := HBoxContainer.new()
	box.add_child(row)
	back = _button(row, "All parts", func(): choose(""))
	without = _button(row, "Without it", func(): pass)
	without.toggle_mode = true
	without.toggled.connect(func(on: bool): studio.show_before(on) if on else studio.settle())
	again = _button(row, "Watch it again", func(): host.achievement_show.replay(selected))
	detail.hide()

func _wrapped(into: Control) -> Label:
	var out := Label.new()
	out.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	into.add_child(out)
	return out

func _button(into: Control, words: String, press: Callable) -> Button:
	var out := Button.new()
	out.text = words
	out.pressed.connect(press)
	into.add_child(out)
	return out

## The other half of the Hardware screen: the older drawing and the mounts.
func details_open() -> bool:
	return open_details.button_pressed

func present(on: bool) -> void:
	var sees: bool = on and host != null and host.ready_for_boot and host.sim != null and host.eye_online and host.hull_detail != null and not host.sim.is_research_bench()
	offline.visible = on and not sees
	get_node("Row").visible = sees and not details_open()
	open_details.visible = on
	if sees != active:
		active = sees
		studio.modest(host.graphics_preset == "low")
		studio.run(sees and not covered())
		if not sees:
			signature = "never"
			queue.clear()
			shooting = ""
			camera_room.run(false)
	if active:
		refresh()

func covered() -> bool:
	return details_open() or host.achievement_show != null and host.achievement_show.reveal.active

func refresh() -> void:
	states = Achievements.read(host)
	var now := ""
	for id in states:
		if int(states[id]["n"]) > 0:
			now += "%s%d " % [id, states[id]["n"]]
	if now == signature:
		return
	signature = now
	_fill()
	choose(selected)

func built(id: String) -> bool:
	return states.has(id) and int(states[id]["n"]) > 0

func shown(ids: Array) -> Array:
	return ids.filter(func(id): return states.has(id) and Facts.WORDS.has(id))

func _fill() -> void:
	for child in groups.get_children():
		groups.remove_child(child)
		child.queue_free()
	cards.clear()
	queue.clear()
	var have := 0
	var all := 0
	var flying: bool = IN_ORBIT.any(func(id): return built(id)) or not host.flying_free.is_empty()
	for group in [["On your probe", ON_PROBE], ["On the ground", ON_GROUND], ["In orbit", IN_ORBIT if flying else []]]:
		var ids := shown(group[1])
		if ids.is_empty():
			continue
		var mine := ids.filter(built)
		var newest: String = host.achievement_show.newest().get("id", "")
		if newest in mine:            # what was just built is the first thing to be seen
			mine.erase(newest)
			mine.push_front(newest)
		have += mine.size()
		all += ids.size()
		var head := Label.new()
		head.text = "%s   %d of %d" % [group[0], mine.size(), ids.size()]
		head.add_theme_color_override("font_color", Look.MUTED)
		groups.add_child(head)
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		groups.add_child(grid)
		for id in mine + ids.filter(func(i): return not built(i)):
			grid.add_child(_card(id))
	# What is built comes first; the drawings of the rest can follow.
	queue = queue.filter(built) + queue.filter(func(i): return not built(i))
	tally.text = "%d of %d built" % [have, all]

func _card(id: String) -> Button:
	var card := Button.new()
	var yes := built(id)
	card.custom_minimum_size = Vector2(THUMB.x + 8, THUMB.y + 34)
	card.toggle_mode = true
	card.clip_contents = true
	card.set_meta("id", id)
	card.tooltip_text = String(states[id]["line"]) if yes else "Not built yet: see where it will go"
	card.pressed.connect(func(): choose("" if selected == id else id))
	card.draw.connect(func(): _draw_card(card, id, yes))
	cards[id] = card
	if not (thumbs.has(id) and thumbs[id][0] == states[id]["n"]):
		queue.append(id)
	return card

func _draw_card(card: Button, id: String, yes: bool) -> void:
	var room := Rect2(Vector2(4, 4), Vector2(card.size.x - 8, THUMB.y))
	if thumbs.has(id) and (thumbs[id][0] > 0) == yes:
		card.draw_texture_rect(thumbs[id][1], room, false)
	else:
		card.draw_rect(room, Look.BASALT)
		if not yes:
			# A lock, drawn: this is still to come.
			var c := room.get_center()
			card.draw_arc(c - Vector2(0, 6), 8.0, PI, TAU, 16, Look.LINE, 3.0, true)
			card.draw_rect(Rect2(c - Vector2(12, 6), Vector2(24, 18)), Look.LINE)
	var font := Look.bold() if yes else ThemeDB.fallback_font
	if host.achievement_show.newest().get("id", "") == id:
		card.draw_rect(room, GOLD, false, 2.0)
		card.draw_rect(Rect2(room.end.x - 46, room.position.y, 46, 20), GOLD)
		card.draw_string(Look.bold(), Vector2(room.end.x - 46, room.position.y + 15), "NEW", HORIZONTAL_ALIGNMENT_CENTER, 46, 13, Look.BASALT)
	card.draw_string(font, Vector2(8, THUMB.y + 23), String(states.get(id, {}).get("title", id)), HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 16, 14, Look.INK if yes else Look.MUTED.darkened(0.2))

func choose(id: String) -> void:
	selected = id
	idle = 0.0
	time = 0.0
	pulled = 1.0
	for key in cards:
		cards[key].set_pressed_no_signal(key == id)
	without.set_pressed_no_signal(false)
	detail.visible = not id.is_empty()
	tags.clear()
	if id.is_empty():
		var everything := Subject.probe(host, [])
		studio.put(everything, false)
		studio.near = 0.0
		studio.yaw = 0.9
		studio.pitch = 0.22
		_find_tags(everything["frame"])
	else:
		var subject := Subject.find(host, id)
		if subject.is_empty():
			studio.put(Subject.probe(host, []), false)
		else:
			studio.put(subject)
		var yes := built(id)
		if yes:
			studio.settle()
		else:
			studio.show_before(true)
		studio.near = 0.0
		studio.pitch = studio.lean()
		var facts := Facts.of(id)
		var win: Dictionary = states[id].merged({"id":id, "unknown":not host.achievement_show.recent.has(id), "was":host.achievement_show.recent.get(id, {}).get("was", "")})
		name_label.text = win["title"]
		line_label.text = win["line"] if yes else ""
		line_label.visible = yes
		compare_title.text = facts["label"]
		compare.present(win, host.feed.get_texture())
		if compare.chart:
			compare_title.text += " (a test chart: it is dark outside)"
		compare.custom_minimum_size.y = compare.tall()
		compare.visible = compare.tall() > 0.0
		if not yes:
			compare.hide()
			compare_title.text = "NOT BUILT YET.  WHAT IT WILL GIVE YOU:"
		compare_title.visible = compare.visible or not yes
		now_label.text = facts["now"]
		without.visible = yes and not studio.pieces.is_empty() and not studio.all_new
		again.visible = yes and not subject.is_empty()
	studio.aim()
	over.queue_redraw()

## Where each part's name points on the whole probe.
func _find_tags(frame: Transform3D) -> void:
	for id in ON_PROBE:
		if not built(id) or id in ["road-wheels", "hard-bit", "filter-red", "filter-green"]:
			continue
		var best := AABB()
		for node in Subject.on_probe(host, id):
			if node == null:
				continue
			for item in Subject.meshes(node, frame, Subject.REACH):
				var box := Subject.bounds(item)
				if box.size.length() > best.size.length():
					best = box
		if best.size.length() > 0.0:
			tags.append({"id":id, "at":best.get_center() + Vector3(0, best.size.y*0.35, 0), "y":0.0, "x":0.0})

func _process(delta: float) -> void:
	if not active or not is_visible_in_tree():
		return
	var hidden := covered()
	studio.run(not hidden)
	if hidden:
		return
	time += delta
	idle += delta
	if selected.is_empty():
		if idle > 1.5:
			studio.turned.x += delta*TAU/TURN_S
	else:
		studio.near = move_toward(studio.near, clampf(0.78*pulled, 0.0, 1.0) if not studio.all_new else 0.0, delta*1.1)
		if idle > 1.5:
			studio.turned.x = 0.30*sin((time - 1.5)*0.4) if absf(studio.turned.x) < 0.35 else studio.turned.x
		compare.step(delta)
	studio.pull = pulled
	studio.aim()
	over.queue_redraw()
	_shoot()

## One small picture at a time, so that opening the screen costs nothing one can feel.
func _shoot() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if shooting.is_empty():
		if queue.is_empty():
			return
		shooting = queue.pop_front()
		if not camera_room.put(Subject.find(host, shooting)):
			shooting = ""
			return
		camera_room.near = 0.0
		camera_room.pitch = camera_room.lean()
		camera_room.portrait()
		if not built(shooting):
			camera_room.show_before(true)
		camera_room.aim()
		camera_room.view.render_target_update_mode = SubViewport.UPDATE_ONCE
		shot_wait = 2
		return
	shot_wait -= 1
	if shot_wait > 0:
		return
	var shot := camera_room.view.get_texture().get_image()
	if shot != null and not shot.is_empty():
		shot.resize(THUMB.x*2, THUMB.y*2, Image.INTERPOLATE_LANCZOS)
		thumbs[shooting] = [states[shooting]["n"], ImageTexture.create_from_image(shot)]
		if cards.has(shooting):
			cards[shooting].queue_redraw()
	camera_room.clear()
	shooting = ""

func on_picture(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		studio.turned += Vector2(-event.relative.x*0.008, event.relative.y*0.006)
		studio.turned.y = clampf(studio.turned.y, -0.30, 1.0)
		idle = 0.0
		over.accept_event()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			pulled = clampf(pulled*(1.12 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 0.89), 0.6, 2.4)
			over.accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			for tag in tags:
				if tag.has("box") and (tag["box"] as Rect2).has_point(event.position):
					choose(tag["id"])
					over.accept_event()
					return

## Names stand in two columns beside the probe, in the order of their parts from top to
## bottom, so that no two lines cross and no two names meet.
func draw_tags() -> void:
	if not active:
		return
	var font := Look.bold()
	var area := over.size
	over.draw_rect(Rect2(0, area.y - 28, area.x, 28), Color(Look.BASALT, 0.78))
	over.draw_string(ThemeDB.fallback_font, Vector2(12, area.y - 10), "Drag to turn, wheel to come closer. A drawing by the onboard computer, not a camera.", HORIZONTAL_ALIGNMENT_LEFT, area.x - 24, 12, Look.MUTED)
	if not selected.is_empty() or not studio.filled:
		return
	var columns := {-1:[], 1:[]}
	for tag in tags:
		var at := studio.on_picture(tag["at"])*area
		tag["on"] = at
		# A name keeps its side until its part is well across the middle.
		var side: int = tag.get("side", 0)
		if side == 0 or (at.x - area.x*0.5)*side < -area.x*0.06:
			side = -1 if at.x < area.x*0.5 else 1
		tag["side"] = side
		columns[side].append(tag)
	var boxes: Array[Callable] = []      # names go on top of every line
	for side: int in columns:
		var column: Array = columns[side]
		column.sort_custom(func(a, b): return a["on"].y < b["on"].y)
		var step := minf(38.0, (area.y - 60.0)/maxf(column.size(), 1))
		var tall := step*column.size()
		var top := clampf(area.y*0.46 - tall*0.5, 14.0, area.y)
		for i in column.size():
			var tag: Dictionary = column[i]
			var text: String = states[tag["id"]]["title"]
			var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 20.0
			var want := Vector2(12.0 if side < 0 else area.x - 12.0 - wide, top + i*step)
			var here: Vector2 = tag.get("place", want)
			here = here.lerp(want, 0.16) if here.distance_to(want) < area.x*0.4 else want
			tag["place"] = here
			var box := Rect2(here, Vector2(wide, 26.0))
			tag["box"] = box
			var hot := box.has_point(over.get_local_mouse_position())
			var tone := GOLD if hot else Look.ICE
			var from := Vector2(box.end.x if side < 0 else box.position.x, box.get_center().y)
			var bend := from + Vector2(-side*18.0, 0)
			over.draw_polyline(PackedVector2Array([from, bend, tag["on"]]), Color(tone, 0.95 if hot else 0.45), 1.5, true)
			over.draw_circle(tag["on"], 3.5, tone, true, -1.0, true)
			boxes.append(func():
				over.draw_style_box(Look.box(Color(Look.BASALT, 0.96), 0, 0, 4, Color(tone, 0.9 if hot else 0.35)), box)
				over.draw_string(font, box.position + Vector2(10, 18), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, tone if hot else Look.INK))
	for draw_box in boxes:
		draw_box.call()
