extends VBoxContainer
## A manual waypoint, never a movement order. All selectable positions come
## from registered native deposits; an authored candidate is not a discovery.
const Look := preload("res://earned_eye/interface_theme.gd")
const RIFT_MIDDLE_M := 48.2 # Approximate centre; the native hop gate owns crossing.
var selected_id := ""
var picker: OptionButton
var detail: Label
var ids: Array[String] = []
var labels: Array[String] = []

func _init() -> void:
	var title := Label.new()
	title.text = "Navigation waypoint"
	title.theme_type_variation = "HeadingLabel"
	add_child(title)
	picker = OptionButton.new()
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.tooltip_text = "Select a known rock for navigation and optical reading; clear the waypoint to use the nearest readable rock."
	picker.item_selected.connect(select_index)
	add_child(picker)
	detail = Label.new()
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(detail)

static func registered(sim: Object, allowed: Array, id: String) -> Dictionary:
	if sim == null or id.is_empty() or not allowed.has(id):
		return {}
	var deposit: Dictionary = sim.get_outcrop(id)
	if deposit.is_empty():
		return {}
	var p: PackedFloat64Array = sim.get_body_center(id)
	if p.size() != 3 or not is_finite(p[0]) or not is_finite(p[1]):
		return {}
	return {"id": id, "position": Vector2(p[0], p[1]), "exhausted": float(deposit.get("remaining_kg", 0.0)) <= 0.0}

static func target_name(id: String) -> String:
	return "Outcrop E" if id == "crash-outcrop-e" else "Crag " + id.right(1).to_upper()

## Aspect-cover projection may run past the actual Control. Edge arrows belong
## to what the player can see, not the uncropped render texture.
static func visible_feed(feed: Rect2, control_size: Vector2) -> Rect2:
	return feed.intersection(Rect2(Vector2.ZERO,control_size))

## Search for a non-overlapping edge label within the readable picture.
static func edge_slot(plate: Rect2, rows: Array[Rect2], top: float, bottom: float) -> Rect2:
	if bottom-top < plate.size.y:
		return Rect2()
	var preferred := clampf(plate.position.y,top,bottom-plate.size.y)
	for step in range(ceili((bottom-top)/34.0)+1):
		for direction in [1.0,-1.0] if step > 0 else [1.0]:
			var y: float = preferred+float(step)*34.0*direction
			if y < top or y+plate.size.y > bottom:
				continue
			var candidate := Rect2(Vector2(plate.position.x,y),plate.size)
			if not rows.any(func(r): return r.intersects(candidate)):
				return candidate
	return Rect2()

static func bearing(offset: Vector2, heading_deg: float) -> float:
	return wrapf(rad_to_deg(atan2(offset.y, offset.x)) - heading_deg, -180.0, 180.0)

static func hint(target: Dictionary, position: Vector2, heading_deg: float, off_spine: bool, level: bool, in_reach: bool = false) -> String:
	if target.is_empty():
		return ""
	var at: Vector2 = target["position"]
	var offset := at - position
	var metres := offset.length()
	var turn := bearing(offset, heading_deg)
	var direction := "at recorded position" if metres < 0.05 else ("ahead" if absf(turn) < 10.0 else "turn %.0f° %s" % [absf(turn), "right" if turn > 0.0 else "left"])
	var line := "WAYPOINT: %s | %.1f m | %s" % [target_name(target["id"]), metres, direction]
	if target.get("exhausted", false):
		line += " | deposit exhausted; choose another for mining."
	elif not off_spine or not level:
		line += " | reach level basin floor via the ramp first."
	elif in_reach:
		line += " | in arm reach; open Recovery to drill."
	elif (position.y < RIFT_MIDDLE_M) != (at.y < RIFT_MIDDLE_M):
		line += " | across the rift: a native-authorized hop is required, with gas for return."
	else:
		line += " | manual bearing, not a cleared route. Stop with the rock 2–4 m ahead and 1–2 m left of the hull; check Recovery for actual reach."
	return line

func select_index(index: int) -> void:
	if not is_visible_in_tree() or picker.disabled or index < 0 or index >= ids.size():
		return
	selected_id = ids[index]

func present(sim: Object, allowed: Array, online: bool, position: Vector2, heading_deg: float, off_spine: bool, level: bool) -> void:
	# A loss of optics hides guidance but preserves the chosen waypoint. A
	# missing registration (e.g. an older loaded save) invalidates selection.
	var next: Array[String] = [""]
	var next_labels: Array[String] = ["No waypoint"]
	if sim != null:
		for id: String in allowed:
			# Outcrop E is preseeded, but the existing eye reveals it only
			# after leaving the spine. Keep a previously selected E on return.
			if id == "crash-outcrop-e" and not off_spine and selected_id != id:
				continue
			var entry := registered(sim,allowed,id)
			if not entry.is_empty():
				next.append(id)
				next_labels.append(target_name(id) + (" (exhausted)" if entry["exhausted"] else ""))
		if not next.has(selected_id):
			selected_id = ""
	visible = online and next.size() > 1
	picker.disabled = not visible
	if not visible:
		return
	if next != ids or next_labels != labels:
		ids = next
		labels = next_labels
		picker.clear()
		for label in labels:
			picker.add_item(label)
	picker.select(ids.find(selected_id))
	detail.text = hint(registered(sim, allowed, selected_id), position, heading_deg, off_spine, level)
	if detail.text.is_empty():
		detail.text = "Choose a known rock to keep its bearing visible and target its optical reading. Clear the waypoint to use facing-based selection. This does not steer or start work."
