extends VBoxContainer
## The Knowledge screen: every rock the probe has found, as a page in a book. A page
## says what the rock is and, first of all, what can be made from it. Read only: it
## shows earned results and leaves open what nobody has tested.
const Look = preload("res://earned_eye/interface_theme.gd")
const Icons = preload("res://earned_eye/icons.gd")
const Plain = preload("res://earned_eye/plain_words.gd")
const Identity = preload("res://earned_eye/material_identity.gd")
const Pictures = preload("res://earned_eye/item_pictures.gd")
const Hold = preload("res://earned_eye/hold_view.gd")
const Needs = preload("res://earned_eye/part_needs.gd")
const Planner = preload("res://earned_eye/engineering_planner.gd")
const CrashSite = preload("res://earned_eye/crash_site.gd")
const Plan = preload("res://earned_eye/engineering_plan.gd")
## Somebody pressed a page: show this specimen in Research.
signal asked(lot: String)

const GOOD := 1
const BAD := -1
const OPEN := 0
## [kind, sign, what it is used for]
const USES := [["conductor", "wire", "Wire"], ["insulator", "bias", "Insulation"], ["clear", "lens", "Clear glass"], ["hard", "drill", "Drill teeth"]]
const METALS := ["titanium", "manganese", "iron", "nickel", "copper", "zinc"]
const PAGE := Vector2(330, 118)

var method_toggle: Button
var count: Label
var metals: HBoxContainer
var pages: HFlowContainer
var room: ScrollContainer
var shown := ""
var hunches := ""      # how often the player's hunches came true

func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	add_child(head)
	head.add_child(Look.text("Rocks you know", 21, Look.INK, true))
	count = Look.text("", 15, Look.MUTED)
	count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(count)
	method_toggle = Button.new()
	method_toggle.toggle_mode = true
	method_toggle.text = "How the instruments work"
	method_toggle.icon = Icons.get_icon("Knowledge", 20, Look.INK)
	head.add_child(method_toggle)
	metals = HBoxContainer.new()
	metals.add_theme_constant_override("separation", 8)
	add_child(metals)
	room = ScrollContainer.new()
	room.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	room.size_flags_vertical = Control.SIZE_EXPAND_FILL
	room.custom_minimum_size.y = 180
	add_child(room)
	pages = HFlowContainer.new()
	pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pages.add_theme_constant_override("h_separation", 10)
	pages.add_theme_constant_override("v_separation", 10)
	room.add_child(pages)
	room.resized.connect(fit)
	method_toggle.toggled.connect(func(on: bool): room.visible = not on; metals.visible = not on)

func fit() -> void:
	var wide := room.size.x - 14.0
	var across := maxi(int((wide + 10.0)/(PAGE.x + 10.0)), 1)
	for page in pages.get_children():
		page.custom_minimum_size.x = floorf((wide - 10.0*(across - 1))/across)

## What tests on any piece of the rock say about one use.
static func verdict(kind: String, records: Array, rock: String) -> int:
	var same := Planner.same_rock(records, rock)
	match kind:
		"conductor", "insulator":
			return GOOD if Planner.rock_makes(records, rock, kind) else BAD if Planner.rock_never_makes(records, rock, kind) else OPEN
		"clear":
			return GOOD if same.any(Needs.made_clear) else BAD if same.any(Plan.lens_dead) else OPEN
	if same.any(func(r): return Planner.positive_value(r.get("no_fracture_at_n")) and float(r["no_fracture_at_n"]) >= 750.0):
		return GOOD
	return BAD if same.any(func(r): return Planner.positive_value(r.get("fracture_at_n")) and float(r["fracture_at_n"]) <= 750.0) else OPEN

## One page for each rock with a specimen, and one for each rock seen but never sampled.
static func read(records: Array, places: Array) -> Array[Dictionary]:
	var known := Identity.evidence(records)
	Hold.show_named(known)
	var out: Array[Dictionary] = []
	for rock: String in known:
		var lot := ""
		for r in records:
			if Identity.rock_of(String(r.get("lot", ""))) == rock and (lot.is_empty() or float(r.get("intact_mass_kg", 0.0)) > 0.0):
				lot = String(r["lot"])
		var uses := USES.map(func(u): return verdict(u[0], records, Planner.rock_of(lot)))
		var tint: Variant = Hold.tint_of(rock, known[rock])
		var place: String = CrashSite.rock_name(rock).capitalize() if rock.begins_with("crash-") else Plain.lot(rock)
		if place.contains("("):
			place = place.get_slice("(", 1).trim_suffix(")").capitalize()
		out.append({"rock": rock, "lot": lot, "name": Plain.known.get(rock, place), "place": place, "tint": tint, "uses": uses, "metals": Identity.elements(known[rock])})
	# What is useful comes first, then what is named, then the open questions.
	out.sort_custom(func(a, b): return _rank(a) > _rank(b) if _rank(a) != _rank(b) else String(a["name"]).naturalnocasecmp_to(b["name"]) < 0)
	for place in places:
		if place["kind"] in ["rock", "ice"] and not known.has(place["id"]):
			out.append({"rock": place["id"], "lot": "", "name": place["name"], "place": "Seen, but no specimen of it yet", "tint": null, "uses": [], "metals": []})
	return out

static func _rank(page: Dictionary) -> int:
	return 10*page["uses"].count(GOOD) + 2*int(page["tint"] != null) + int(page["uses"].count(BAD) > 0)

func present(s: Dictionary, places: Array) -> void:
	var all := read(s.get("campaign_research", []), places)
	var key := var_to_str(all) + hunches
	if key == shown:
		return
	shown = key
	var named := all.filter(func(p): return p["tint"] != null).size()
	count.text = "%d of %d named by your tests" % [named, all.size()] if not all.is_empty() else ""
	if not hunches.is_empty():
		count.text += ". " + hunches
	var found := {}
	for page in all:
		for metal in page["metals"]:
			found[metal] = page["name"]
	for child in metals.get_children() + pages.get_children():
		child.get_parent().remove_child(child)
		child.queue_free()
	metals.add_child(Look.text("Metals found", 15, Look.MUTED))
	for metal: String in METALS:
		var ink: Color = Hold.LABELS[metal] if found.has(metal) else Look.MUTED.darkened(0.3)
		var plate := PanelContainer.new()
		plate.add_theme_stylebox_override("panel", Look.box(Color(ink, 0.18 if found.has(metal) else 0.05), 12, 4, 7, Color(ink, 0.8 if found.has(metal) else 0.3)))
		plate.tooltip_text = "In %s" % found[metal] if found.has(metal) else "Not found yet. The X-ray instrument shows which metals a rock holds."
		plate.add_child(Look.text(metal.capitalize(), 15, Look.INK if found.has(metal) else Look.MUTED, true))
		metals.add_child(plate)
	for page in all:
		pages.add_child(_page(page))
	if all.is_empty():
		pages.add_child(Look.text("Nothing yet. Pick up a specimen in Recovery, then test it in Research.", 16, Look.MUTED))
	fit()

func _page(page: Dictionary) -> Control:
	var sampled: bool = not String(page["lot"]).is_empty()
	var card := Button.new()
	card.custom_minimum_size = PAGE
	card.clip_contents = true
	card.disabled = not sampled
	card.tooltip_text = "Open %s in Research" % page["name"] if sampled else "Drive there and take a specimen to learn more."
	card.pressed.connect(func(): asked.emit(page["lot"]))
	var tint: Color = page["tint"] if page["tint"] is Color else Look.MUTED
	card.add_theme_stylebox_override("normal", Look.box(Look.PANEL.lightened(0.015), 0, 0, 10))
	card.add_theme_stylebox_override("hover", Look.box(Look.PANEL.lightened(0.07), 0, 0, 10))
	card.add_theme_stylebox_override("disabled", Look.box(Color(Look.PANEL, 0.45), 0, 0, 10))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	card.add_child(row)
	var well := Control.new()
	well.custom_minimum_size = Vector2(102, 102)
	well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	well.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var picture: Texture2D = Pictures.of(page["rock"]) if sampled else null
	well.draw.connect(func():
		var full := Rect2(Vector2.ZERO, well.size)
		well.draw_style_box(Look.box(Look.BASALT.darkened(0.12), 0, 0, 7), full)
		if picture != null:
			well.draw_texture_rect(picture, Rect2(full.get_center() - Vector2(50, 50), Vector2(100, 100)), false)
		else:
			well.draw_texture_rect(Icons.get_icon("rock", 44, Look.LINE), Rect2(full.get_center() - Vector2(22, 22), Vector2(44, 44)), false)
		if page["tint"] is Color:
			well.draw_style_box(Look.box(tint, 0, 0, 2), Rect2(6, full.end.y - 6.0, full.size.x - 12.0, 3)))
	row.add_child(well)
	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 2)
	row.add_child(words)
	var title := Look.text(page["name"], 18, Look.INK if sampled else Look.MUTED, true)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	words.add_child(title)
	if page["place"] != page["name"]:
		var place := Look.text(page["place"], 13, Look.MUTED)
		place.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		words.add_child(place)
	if page["uses"].is_empty():
		return card
	var grid := GridContainer.new()
	grid.columns = 2
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	words.add_child(grid)
	for i in USES.size():
		var state: int = page["uses"][i]
		var ink := Look.GREEN if state == GOOD else Look.MUTED.darkened(0.25) if state == BAD else Look.MUTED
		var use := HBoxContainer.new()
		use.mouse_filter = Control.MOUSE_FILTER_IGNORE
		use.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		use.add_theme_constant_override("separation", 5)
		use.add_child(Icons.mark({GOOD: "done", BAD: "close", OPEN: "question"}[state], 15, ink))
		use.add_child(Look.text(USES[i][2], 14, Look.INK if state == GOOD else ink))
		grid.add_child(use)
	return card
