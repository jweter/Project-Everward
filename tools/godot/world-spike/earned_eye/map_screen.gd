extends VBoxContainer
## The Map screen: a plain chart of the ground around the wreck. It fills itself
## with what the probe has found and built, says what is known of each rock, and
## takes the player's own notes. It shows nothing the probe has not seen.
const Plain = preload("res://earned_eye/plain_words.gd")
const Look = preload("res://earned_eye/interface_theme.gd")
const CrashSite = preload("res://earned_eye/crash_site.gd")
const Catalog = preload("res://earned_eye/material_catalog.gd")
const Rift = preload("res://earned_eye/rift.gd")
const Navigation = preload("res://earned_eye/survey_navigation.gd")

const Marks = preload("res://earned_eye/map_marks.gd")
const Icons = preload("res://earned_eye/icons.gd")
const Relief = preload("res://earned_eye/relief.gd")
const NOTES_MAX := 40
const NOTE_LENGTH := 60
const SCALE_MIN := 4.0
const SCALE_MAX := 160.0
const HIT_PX := 16.0
const INK := {"you": Color("#ffd27a"), "wreck": Color("#c9d2d8"), "ledge": Color("#e8a95f"), "rock": Color("#d8956a"), "ice": Color("#9fdcff"),
	"built": Color("#8fd6a8"), "planned": Color("#e8a95f"), "salvage": Color("#d4c06a"), "worker": Color("#8fc7d6"), "note": Color("#f0a6d8")}
const LEGEND := [["you", "You"], ["ledge", "Specimens"], ["rock", "Rock"], ["ice", "Ice"], ["built", "Built"], ["planned", "Goes here"], ["salvage", "Wreck pieces"], ["worker", "Workers"], ["note", "Your notes"]]

var host: Node
var chart: Control
var relief: ColorRect
var title: Label
var detail: Label
var drive: Button
var waypoint: Button
var send: Button
var sender := ""
var forget: Button
var words: LineEdit
var add: Button
var tell: Label
var spots: Array[Dictionary] = []
var notes: Array = []
var chosen := ""
## Where on the ground the player clicked, when it was not on anything.
var pointed := Vector2.INF
var centre := Vector2.ZERO
var zoom := 0.0
var dragging := false
var dragged := 0.0

func mount(eye: Node) -> void:
	host = eye
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)
	title = _label("HeadingLabel")
	detail = _label("")
	var row := HFlowContainer.new()
	add_child(row)
	drive = _button(row, "Let José drive there", send_jose)
	send = _button(row, "Send a mining bot", send_miner)
	waypoint = _button(row, "Mark it in the camera view", set_waypoint)
	forget = _button(row, "Remove this note", remove_note)
	words = LineEdit.new()
	words.max_length = NOTE_LENGTH
	words.custom_minimum_size.x = 280
	words.placeholder_text = "Your note for this place"
	words.text_submitted.connect(func(_text): add_note())
	words.text_changed.connect(func(_text): refresh_buttons())
	row.add_child(words)
	add = _button(row, "Add note", add_note)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	for tool in [["whole", "Show everything", show_all], ["target", "Centre on me", func(): centre = here(); chart.queue_redraw()], ["zoom_in", "Zoom in", func(): magnify(1.5)], ["zoom_out", "Zoom out", func(): magnify(1.0 / 1.5)]]:
		var button := _button(row, "", tool[2])
		button.icon = Icons.get_icon(tool[0], 22, Look.INK)
		button.tooltip_text = tool[1]
	tell = _label("MutedLabel")
	chart = Control.new()
	chart.custom_minimum_size = Vector2(0, 240)
	chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chart.clip_contents = true
	chart.tooltip_text = "Click a mark to read about it, or an empty place to put a note there. Drag to move, wheel to zoom."
	chart.draw.connect(_draw_chart)
	chart.gui_input.connect(_chart_input)
	chart.resized.connect(func(): if zoom <= 0.0: show_all())
	add_child(chart)
	relief = Relief.new()
	relief.show_behind_parent = true
	relief.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	chart.add_child(relief)
	var key := HFlowContainer.new()
	add_child(key)
	for entry in LEGEND:
		var mark := HBoxContainer.new()
		mark.add_theme_constant_override("separation", 5)
		var round_sign := Control.new()
		round_sign.custom_minimum_size = Vector2(18, 18)
		round_sign.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		round_sign.draw.connect(func():
			if entry[0] == "you":
				Marks.dart(round_sign, Vector2(9, 9), 0.0, 8.0)
			else:
				Marks.badge(round_sign, Vector2(9, 9), {"id": "", "kind": entry[0]}, INK[entry[0]], 7.5))
		mark.add_child(round_sign)
		mark.add_child(Look.text(entry[1], 13, Look.MUTED))
		key.add_child(mark)

func _button(row: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	row.add_child(button)
	return button

func _label(kind: String) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.theme_type_variation = kind
	add_child(label)
	return label

func recovery() -> Node:
	return host.terminal.recovery

func here() -> Vector2:
	var at: PackedFloat64Array = host.sim.get_position()
	return Vector2(at[0], at[1])

func body(id: String) -> Vector2:
	var at: PackedFloat64Array = host.sim.get_body_center(id)
	return Vector2(at[0], at[1]) if at.size() == 3 else Vector2.INF

## Everything the probe knows of, in the order it is drawn. Positions are metres
## ahead of and to the right of where the wreck came down.
func collect() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var panel := recovery()
	out.append({"id": "wreck", "kind": "wreck", "name": "Crash site", "at": Vector2.ZERO})
	var lying := 0
	var middle := Vector2.ZERO
	for source in panel.SOURCES:
		middle += Vector2(source["position"][0], source["position"][1]) / panel.SOURCES.size()
		if not host.sim.get_body_center(panel.fresh_piece(source, maxi(1, host.sim.get_specimen_pieces(source["id"])))["id"]).is_empty():
			lying += 1
	out.append({"id": "ledge", "kind": "ledge", "name": "Specimen ledge", "at": middle, "lying": lying})
	for id in CrashSite.rock_ids():
		var info: Dictionary = host.sim.get_outcrop(id)
		if info.is_empty() or not seen(id, info):
			continue
		var at := body(id)
		if at != Vector2.INF:
			out.append({"id": id, "kind": "ice" if id == CrashSite.SEAM["id"] else "rock", "name": CrashSite.rock_name(id).capitalize(), "at": at, "info": info})
	for built in [[CrashSite.CACHE["id"], "Storage cache"], [CrashSite.STATION["id"], "Research station"], [CrashSite.FAB["id"], "Fabricator"], ["basin-furnace", "Sun furnace"]]:
		var stands := body(built[0])
		if stands != Vector2.INF:
			out.append({"id": built[0], "kind": "built", "name": built[1], "at": stands})
	var planned: Dictionary = host.terminal.planned_building()
	if not planned.is_empty():
		out.append({"id": "planned", "kind": "planned", "name": "%s goes here" % planned["name"], "at": Vector2(planned["native"][0], planned["native"][1])})
	for piece in panel.salvage_info().get("hulks", []):
		out.append({"id": piece["body"], "kind": "salvage", "name": String(panel.HULK_NAMES[piece["section"]]).capitalize(), "at": Vector2(piece["center"][0], piece["center"][1]), "tag": panel.hulk_tag(piece)})
	if host.worker_view != null:
		for id in host.worker_view.built():
			var now := body(id)
			if now != Vector2.INF:
				out.append({"id": id, "kind": "worker", "name": String(host.worker_view.NAMES[id]).capitalize(), "at": now})
	for i in notes.size():
		out.append({"id": "note:%d" % i, "kind": "note", "name": String(notes[i]["text"]), "at": Vector2(notes[i]["x"], notes[i]["y"])})
	return out

## Two rocks are registered from the start but only noticed later: D from the
## place the hop lands, and E from the basin floor.
func seen(id: String, info: Dictionary) -> bool:
	if float(info.get("extracted_kg", 0.0)) > 0.0 or not samples_of(id).is_empty():
		return true
	if id == CrashSite.DEST["id"]:
		return here().x < -0.5
	if id == CrashSite.FLOOR["id"]:
		return recovery().off_spine() or recovery().known_floor_rocks().size() > 1
	return true

func samples_of(id: String) -> Array:
	return host.sim.get_research_knowledge().filter(func(r): return r.has("lot") and Catalog.source_rock(r) == id)

func spot(id: String) -> Dictionary:
	for s in spots:
		if s["id"] == id:
			return s
	return {}

func refresh() -> void:
	if host.sim == null or not host.ready_for_boot:
		return
	spots = collect()
	if not chosen.is_empty() and spot(chosen).is_empty():
		chosen = ""
	if zoom <= 0.0:
		show_all()
	describe()
	refresh_buttons()
	chart.queue_redraw()

func describe() -> void:
	var s := spot(chosen)
	if s.is_empty():
		if pointed != Vector2.INF:
			title.text = "Empty ground, " + way_to(pointed)
			detail.text = "Write a note for this place, or click a mark."
		else:
			title.text = "What you have found so far"
			var rocks := spots.filter(func(p): return p["kind"] in ["rock", "ice"]).size()
			detail.text = "%d rock%s to dig, %d thing%s built, %d note%s. Turning around in the basin (Recovery, Survey) finds more rocks. Click a mark to read about it." % [
				rocks, "" if rocks == 1 else "s", count("built"), "" if count("built") == 1 else "s", notes.size(), "" if notes.size() == 1 else "s"]
		return
	title.text = "%s, %s" % [s["name"], way_to(s["at"])]
	match String(s["kind"]):
		"wreck": detail.text = "Where the wreck came down, on a ridge of rock. The specimens and the first buildings are around it."
		"ledge": detail.text = "%d of %d specimens lie here now. A day after you take one, another piece of the same rock comes loose." % [s["lying"], recovery().SOURCES.size()]
		"rock", "ice": detail.text = rock_text(s) + miners_text(chosen)
		"built": detail.text = built_text(String(s["id"]))
		"planned": detail.text = "This is where the arm will build it. The place is fixed: it has to be in reach of the arm while the probe is parked at the crash site."
		"salvage": detail.text = "You cut this off the wreck, and it slid down here. " + ("Nothing is left in it to melt." if s["tag"] == "stripped" else "It holds %s. Park beside it and press F to cut it up." % s["tag"])
		"worker": detail.text = String(host.sim.get_tender(0)["status"] if s["id"] == host.terminal.workers.TENDER else host.sim.get_bot(s["id"]).get("status", "")) if s["id"] != host.terminal.workers.FLYER else "It flies where you send it."
		_: detail.text = "Your own note."
	if detail.text.is_empty():
		detail.text = "Nothing to report."

func count(kind: String) -> int:
	return spots.filter(func(p): return p["kind"] == kind).size()

func built_text(id: String) -> String:
	if id == CrashSite.CACHE["id"]:
		var cache: Dictionary = host.sim.get_cache(id)
		return "Holds %.1f of %.1f kg of rock." % [float(cache.get("stored_kg", 0.0)), float(cache.get("capacity_kg", 0.0))]
	if id == CrashSite.STATION["id"]:
		return "Cuts samples of any rock in the cache for testing."
	if id == CrashSite.FAB["id"]:
		return "Makes upgrades from rock and tested parts."
	return "Bakes rock with sunlight to get its gas."

## What is left to dig, and what tests of its samples have shown.
func rock_text(s: Dictionary) -> String:
	var info: Dictionary = s["info"]
	var text := "%.1f kg to dig%s. A fifth of it comes back every day." % [float(info["remaining_kg"]), "" if float(info["extracted_kg"]) <= 0.0 else ", %.1f kg taken so far" % float(info["extracted_kg"])]
	var tested := samples_of(String(s["id"]))
	var facts: Array[String] = []
	for record in tested:
		for tag in Catalog.categories(record):
			if not tag in facts and tag != "Untested":
				facts.append(tag)
	if Plain.known.has(s["id"]):
		text = "%s. %s" % [Plain.known[s["id"]], text]
	if facts.is_empty() and not Plain.known.has(s["id"]):
		return text + " Nothing is known of what it is made of. Test a sample to find out."
	return text if facts.is_empty() else text + " Tests of its samples: " + ", ".join(facts) + "."

func way_to(at: Vector2) -> String:
	var off := at - here()
	if off.length() < 1.0:
		return "right here"
	var turn := Navigation.bearing(off, float(host.survival_energy().get("heading_degrees", 0.0)))
	var side := "ahead" if absf(turn) < 20.0 else "behind you" if absf(turn) > 160.0 else "to the right" if turn > 0.0 else "to the left"
	return "%.0f m %s" % [off.length(), side]

func jose_place(id: String) -> int:
	var known := {"wreck": 0, "ledge": 0, "basin-furnace": recovery().jose_index("furnace")}
	return known.get(id, recovery().jose_index(id))

func refresh_buttons() -> void:
	var s := spot(chosen)
	var note: bool = not s.is_empty() and s["kind"] == "note"
	var place := -1 if s.is_empty() or note else jose_place(chosen)
	drive.visible = place >= 0
	var why: String = "" if place < 0 else recovery().jose_refusal(recovery().jose_places()[place])
	drive.disabled = not why.is_empty() or recovery().jose_engaged
	drive.tooltip_text = why
	offer_miner(s)
	waypoint.visible = not s.is_empty() and s["kind"] in ["rock", "ice"] and recovery().navigation != null and chosen in recovery().navigation.ids
	waypoint.disabled = waypoint.visible and recovery().navigation.selected_id == chosen
	forget.visible = note
	words.visible = not note
	add.visible = not note
	add.disabled = words.text.strip_edges().is_empty() or notes.size() >= NOTES_MAX
	tell.text = why if drive.visible and not why.is_empty() else ""
	if send.visible and send.disabled:
		tell.text = (tell.text + "\n" if not tell.text.is_empty() else "") + "Mining bots: %s." % send.tooltip_text
	tell.visible = not tell.text.is_empty()

func send_jose() -> void:
	recovery().select_jose_place(jose_place(chosen))
	recovery().toggle_jose()
	tell.text = "José has the wheel."
	tell.visible = true
	drive.disabled = true

## The miner that is free goes first, then one that digs somewhere else.
func offer_miner(s: Dictionary) -> void:
	var miners: Array = host.terminal.workers.MINERS.filter(func(id): return not host.sim.get_bot(id).is_empty())
	send.visible = not s.is_empty() and s["kind"] in ["rock", "ice"] and not miners.is_empty() and (recovery().has_rollers() or not recovery().miner_reaches(chosen)) and not miners.all(func(id): return digs(id, chosen))
	if not send.visible:
		return
	sender = ""
	var why := ""
	miners.sort_custom(func(a, b): return int(host.sim.get_bot(a)["working"]) < int(host.sim.get_bot(b)["working"]))
	for id in miners:
		if digs(id, chosen):
			continue
		var refusal: String = host.sim.get_send_miner_blocker(id, chosen)
		if refusal.is_empty():
			sender = id
			break
		why = refusal
	send.disabled = sender.is_empty()
	send.tooltip_text = why if sender.is_empty() else ""
	send.text = "Send a mining bot" if sender.is_empty() else "Send the %s" % String(host.worker_view.NAMES[sender]).to_lower()

func digs(id: String, rock: String) -> bool:
	return bool(host.sim.get_bot(id)["working"]) and recovery().digs_at(id) == rock

func miners_text(rock: String) -> String:
	var text := ""
	for id in host.terminal.workers.MINERS:
		var info: Dictionary = host.sim.get_bot(id)
		if info.is_empty() or not digs(id, rock):
			continue
		var there: bool = info["state"] == "drilling" and String(info["next_rock"]).is_empty()
		text += "\n%s %s" % [String(host.worker_view.NAMES[id]), "is drilling here" if there else "works here"]
		if String(info["next_rock"]).is_empty():
			text += ", %.0f m from the cache, about %.0f min of driving there and back" % [float(info["haul_m"]), maxf(1.0, 2.0 * float(info["haul_m"]) / float(info["speed_mps"]) / 60.0)]
		text += "."
	return text

func send_miner() -> void:
	var said: String = recovery().send_miner(sender, chosen)
	refresh()
	tell.text = said
	tell.visible = true

func set_waypoint() -> void:
	recovery().navigation.selected_id = chosen
	refresh_buttons()

func add_note() -> void:
	var text := words.text.strip_edges().left(NOTE_LENGTH)
	if text.is_empty() or notes.size() >= NOTES_MAX:
		return
	var s := spot(chosen)
	var at: Vector2 = s["at"] if not s.is_empty() else pointed if pointed != Vector2.INF else here()
	notes.append({"x": snappedf(at.x, 0.01), "y": snappedf(at.y, 0.01), "text": text})
	words.clear()
	words.release_focus()
	refresh()
	choose("note:%d" % (notes.size() - 1))

func remove_note() -> void:
	if chosen.begins_with("note:"):
		notes.remove_at(int(chosen.trim_prefix("note:")))
		chosen = ""
		refresh()

func choose(id: String) -> void:
	chosen = id
	pointed = Vector2.INF
	refresh()

## Notes travel in the save. Anything else that claims to be one is refused.
static func valid_notes(value: Variant) -> bool:
	if not value is Array or value.size() > NOTES_MAX:
		return false
	for note in value:
		if not note is Dictionary or not note.get("text") is String or note["text"].strip_edges().is_empty() or note["text"].length() > NOTE_LENGTH:
			return false
		for axis in ["x", "y"]:
			if not (note.get(axis) is float or note.get(axis) is int) or not is_finite(float(note[axis])) or absf(float(note[axis])) > 1000.0:
				return false
	return true

func load_notes(value: Array) -> void:
	notes = value.duplicate(true)
	chosen = ""
	pointed = Vector2.INF
	zoom = 0.0

# The chart. Ahead of the wreck is up, its right hand is to the right.
func pixel(at: Vector2) -> Vector2:
	return chart.size * 0.5 + Vector2(at.y - centre.y, centre.x - at.x) * zoom

func ground(at: Vector2) -> Vector2:
	var off := (at - chart.size * 0.5) / zoom
	return Vector2(centre.x - off.y, centre.y + off.x)

func magnify(by: float, about := Vector2.INF) -> void:
	var hold := chart.size * 0.5 if about == Vector2.INF else about
	var under := ground(hold)
	zoom = clampf(zoom * by, SCALE_MIN, SCALE_MAX)
	centre += under - ground(hold)
	chart.queue_redraw()

func show_all() -> void:
	if chart.size.x < 40.0 or chart.size.y < 40.0:
		return
	var box := Rect2(here(), Vector2.ZERO)
	for s in spots:
		box = box.expand(s["at"])
	box = box.grow(2.5)
	centre = box.get_center()
	zoom = clampf(minf(chart.size.y / box.size.x, chart.size.x / box.size.y), SCALE_MIN, SCALE_MAX)
	chart.queue_redraw()

func _chart_input(event: InputEvent) -> void:
	if zoom <= 0.0:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		magnify(1.2 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.2, event.position)
		chart.accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			dragging = true
			dragged = 0.0
		elif dragging:
			dragging = false
			if dragged < 5.0:
				pick(event.position)
		chart.accept_event()
	elif event is InputEventMouseMotion and dragging:
		dragged += event.relative.length()
		centre += Vector2(event.relative.y, -event.relative.x) / zoom
		chart.queue_redraw()

func pick(at: Vector2) -> void:
	var best := HIT_PX
	var id := ""
	for s in spots:
		var gap := pixel(s["at"]).distance_to(at)
		if gap <= best:
			best = gap
			id = s["id"]
	choose(id)
	if id.is_empty():
		pointed = ground(at)
		describe()
		chart.queue_redraw()

## The probe as large as it is, seen from above with its nose up: what stands
## beside the hull must look so on a map. Metres; the battery bulges to the left.
const HULL := Rect2(-1.21, -1.17, 1.98, 2.16)

static func draw_hull(on: CanvasItem, at: Vector2, turned: float, scale_px: float) -> void:
	if HULL.size.y * scale_px < 20.0:
		return   # smaller than the arrow that marks it
	var corners := PackedVector2Array()
	for c in [HULL.position, Vector2(HULL.end.x, HULL.position.y), HULL.end, Vector2(HULL.position.x, HULL.end.y), HULL.position]:
		corners.append(at + (c * scale_px).rotated(turned))
	on.draw_colored_polygon(corners.slice(0, 4), Color(INK["you"], 0.16))
	on.draw_polyline(corners, Color(INK["you"], 0.75), 1.5, true)

func _draw_chart() -> void:
	relief.visible = zoom > 0.0 and host.sim != null
	if not relief.visible:
		return
	relief.show_ground(centre, zoom, 0.0, host.site_guide.seen_ground(spots), knows_rift())
	var font := Look.lettering(0.2)
	var step := 1.0
	for size_m in [1.0, 2.0, 5.0, 10.0, 20.0, 50.0]:
		step = size_m
		if size_m * zoom >= 48.0:
			break
	var low := ground(Vector2(0.0, chart.size.y))
	var high := ground(Vector2(chart.size.x, 0.0))
	for i in range(floori(low.x / step), ceili(high.x / step) + 1):
		var y := pixel(Vector2(i * step, 0)).y
		chart.draw_line(Vector2(0, y), Vector2(chart.size.x, y), Color(1, 1, 1, 0.035))
	for i in range(floori(low.y / step), ceili(high.y / step) + 1):
		var x := pixel(Vector2(0, i * step)).x
		chart.draw_line(Vector2(x, 0), Vector2(x, chart.size.y), Color(1, 1, 1, 0.035))
	if knows_rift():
		# At the foot of the chart, away from the names of the rocks.
		var foot := low.x + 20.0 / zoom
		var at_rift := pixel(Vector2(foot, Navigation.RIFT_MIDDLE_M + Rift.bend_x(-foot)))
		Marks.words(chart, at_rift + Vector2(12, 0), "The rift", Look.MUTED)
	draw_roads()
	var taken: Array[Rect2] = []
	var turned := deg_to_rad(float(host.survival_energy().get("heading_degrees", 0.0)))
	draw_hull(chart, pixel(here()), turned, zoom)
	for s in spots:
		var r := badge_px(s)
		Marks.badge(chart, pixel(s["at"]), s, INK[s["kind"]], r, s["id"] == chosen)
	if pointed != Vector2.INF:
		var p := pixel(pointed)
		chart.draw_line(p - Vector2(7, 0), p + Vector2(7, 0), Color.WHITE, 1.5)
		chart.draw_line(p - Vector2(0, 7), p + Vector2(0, 7), Color.WHITE, 1.5)
	var me := pixel(here())
	Marks.dart(chart, me, turned, 13.0)
	taken.append(Rect2(me - Vector2.ONE * 10.0, Vector2.ONE * 20.0))
	# Names go where there is room. A crowded one is left out until the player zooms in.
	var order := spots.duplicate()
	order.sort_custom(func(a, b): return a["id"] == chosen and b["id"] != chosen)
	for s in order:
		var at := pixel(s["at"])
		var wide := font.get_string_size(s["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
		for corner in [Vector2(16, -9), Vector2(-16 - wide.x, -9), Vector2(-wide.x * 0.5, 13), Vector2(-wide.x * 0.5, -31)]:
			var plate := Rect2(at + corner, Vector2(wide.x, 18))
			if taken.any(func(t): return t.intersects(plate)) or not Rect2(Vector2.ZERO, chart.size).encloses(plate):
				continue
			taken.append(plate)
			chart.draw_string_outline(font, plate.position + Vector2(0, 14), s["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 6, Color("#141b22"))
			Marks.words(chart, plate.position + Vector2(0, 14), s["name"], Color.WHITE if s["id"] == chosen else INK[s["kind"]].lerp(Look.INK, 0.45), 14)
			break
	var bar := Vector2(16, chart.size.y - 16)
	chart.draw_line(bar, bar + Vector2(step * zoom, 0), Color.WHITE, 2.0)
	chart.draw_string(font, bar - Vector2(0, 7), "%.0f m" % step, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)

func badge_px(s: Dictionary) -> float:
	return maxf(11.0 if s["kind"] in ["rock", "ice", "ledge", "built"] else 9.0, minf(CrashSite.rock_radius(s["id"]) * zoom * 0.6, 20.0) if s["kind"] == "rock" else 0.0)

## The way each miner at work drives, dashed, from its dock to its rock. The chosen rock's stands out.
func draw_roads() -> void:
	for id in host.terminal.workers.MINERS:
		var info: Dictionary = host.sim.get_bot(id)
		if info.is_empty() or not info["working"]:
			continue
		var ink: Color = INK["worker"]
		ink.a = 1.0 if String(info["outcrop_id"]) == chosen else 0.45
		var road: PackedVector2Array = info["road"]
		for i in range(1, road.size()):
			var from := pixel(road[i - 1])
			var to := pixel(road[i])
			if from.distance_to(to) > 1.0:
				chart.draw_dashed_line(from, to, ink, 2.0, 7.0, true, true)

## The rift is drawn once a rock on its far side is known, or the probe is close to it.
func knows_rift() -> bool:
	return here().y > Navigation.RIFT_MIDDLE_M - 15.0 or spots.any(func(s): return s["kind"] in ["rock", "ice"] and s["at"].y > Navigation.RIFT_MIDDLE_M)
