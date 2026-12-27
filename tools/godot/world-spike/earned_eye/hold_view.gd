extends ScrollContainer
## The hold, as things you can see: every rock, everything made from one, the loose
## rock for building, and what is in the tanks. The same records as the table.
const Look = preload("res://earned_eye/interface_theme.gd")
const Icons = preload("res://earned_eye/icons.gd")
const Plain = preload("res://earned_eye/plain_words.gd")
const Catalog = preload("res://earned_eye/material_catalog.gd")
const Identity = preload("res://earned_eye/material_identity.gd")
const Models = preload("res://earned_eye/item_models.gd")
const Pictures = preload("res://earned_eye/item_pictures.gd")
const Tile = preload("res://earned_eye/item_tile.gd")
signal picked(item: Dictionary)

const FORM_NAMES := {"Fragments": "Crushed", "Fine fraction": "Fine grains", "Coarse fraction": "Coarse grains", "Fine coupon": "Fine test disc", "Coarse coupon": "Coarse test disc", "Cast": "Cast blank", "Refined feed": "Refined",
	"Residue": "Waste from refining", "Tray": "Storage tray", "Electrical part": "Electrical part", "Collector": "Solar collector"}
const STONE := Color("8f9aa0")
const CLAY := Color("b98a63")
const ICE := Color("9fdcff")
const METAL := Color("88a7bd")
## The label colours of the metals: strong enough to tell apart at a glance.
const LABELS := {"titanium": Color("a9b8c9"), "manganese": Color("c08bb0"), "iron": Color("d0694a"), "nickel": Color("d8c27a"), "copper": Color("e58a4e"), "zinc": Color("7fb4d8")}
var list: VBoxContainer
var shown := ""
var tiles: Array[Node] = []
var chosen := ""

func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size.y = 200
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	add_child(list)
	resized.connect(fit)

## The tiles share the width of a row between them, so no row ends in a gap.
func fit() -> void:
	var room := size.x - 18.0
	var across := maxi(int((room + 10.0)/(Tile.SIZE.x + 10.0)), 1)
	for tile in tiles:
		tile.custom_minimum_size.x = floorf((room - 10.0*(across - 1))/across)

## The colour that stands for what a rock turned out to be, or null while nobody knows.
static func tint_of(rock: String, seen: Dictionary) -> Variant:
	var ore := Identity.leading(seen)
	if not ore.is_empty():
		return LABELS.get(ore[0], METAL)
	var called := Identity.name_of(rock, seen)
	return null if called.is_empty() else ICE if called == "Dirty ice" else CLAY if called.begins_with("Clay") else METAL if called.begins_with("Metal") else STONE

static func grams(kg: float) -> String:
	return "%.0f g" % (1000.0*kg) if kg < 1.0 and kg >= 0.01 else "%.1f g" % (1000.0*kg) if kg < 0.01 else "%.1f kg" % kg if kg < 100.0 else "%.0f kg" % kg

static func metal_of(seen: Dictionary) -> String:
	var ore := Identity.leading(seen)
	return "" if ore.is_empty() else ore[0]

## Pictures of rocks the tests have named may show their colour.
static func show_named(known: Dictionary) -> void:
	Pictures.set_named(known.keys().filter(func(rock): return tint_of(rock, known[rock]) != null))

## What the shape of a made thing is: insulation is not wire.
static func shape_of(label: String, r: Dictionary) -> String:
	return "bead" if label == "Electrical part" and r.get("electrical_kind", "") == "insulator" else Models.FORMS.get(label, "ingot")

## Everything on board and in the cache as groups of tiles: [[title, note, [item, ...]], ...]
static func groups(now: Array, all: Array, stores: Dictionary) -> Array:
	var known := Identity.evidence(all)
	var rocks := {}
	for r in now:
		rocks.get_or_add(Identity.rock_of(String(r["lot"])), []).append(r)
	show_named(known)
	var whole: Array[Dictionary] = []
	var made: Array[Dictionary] = []
	var gone: Array[Dictionary] = []
	for rock: String in rocks:
		var pieces: Array = rocks[rock]
		var seen: Dictionary = known.get(rock, {})
		var left := pieces.filter(func(r): return float(r.get("intact_mass_kg", 0.0)) > 0.0)
		var first: Dictionary = pieces[0] if left.is_empty() else left[0]
		var tint: Variant = tint_of(rock, seen)
		var done := 0
		for field in Catalog.BASIC_TESTS:
			done += int(pieces.any(func(r): return r.has(field)))
		var item := {"key": rock, "lot": String(first["lot"]), "form": "rock", "picture": Pictures.of(rock), "name": Plain.known.get(rock, Plain.lot(rock)), "tint": tint, "unknown": tint == null, "tests": [done, Catalog.BASIC_TESTS.size()],
			"tip": "%s\n%d of the %d basic tests are done." % [Plain.lot(rock), done, Catalog.BASIC_TESTS.size()]}
		if left.is_empty():
			item["gone"] = true
			item["amount"] = "used up"
			gone.append(item)
		else:
			item["count"] = left.size()
			item["amount"] = grams(left.reduce(func(sum, r): return sum + float(r["intact_mass_kg"]), 0.0))
			whole.append(item)
		for r in pieces:
			for form in r.get("catalog_lineage", []):
				if float(form.get("available_kg", 0.0) if form.get("available_kg") != null else 0.0) <= 0.0:
					continue
				var shape := shape_of(form["label"], r)
				var metal := metal_of(seen)
				made.append({"key": String(form["lot"]), "lot": String(r["lot"]), "form": shape, "metal": metal, "picture": Pictures.of(rock, shape, metal), "name": FORM_NAMES.get(form["label"], form["label"]) + (" " + metal if form["label"] == "Refined feed" and not metal.is_empty() else ""),
					"amount": grams(float(form["available_kg"])), "tint": tint, "tip": "From " + Plain.lot(String(r["lot"]))})
	var loose: Array[Dictionary] = []
	for rock in stores.get("bulk_rock", []):
		var kg := float(rock.get("stock_kg", 0.0)) + float(rock.get("cached_kg", 0.0))
		if kg <= 0.0:
			continue
		var id := String(rock["source"])
		loose.append({"key": "bulk:" + id, "lot": "", "source": id, "form": "heap", "picture": Pictures.of(id, "heap"), "name": Plain.known.get(id, String(rock["label"]).trim_suffix(" rock")), "amount": "%.1f kg" % kg, "tint": tint_of(id, known.get(id, {})), "unknown": tint_of(id, known.get(id, {})) == null,
			"level": kg/maxf(float(stores.get("cache_capacity_kg", 0.0)), 50.0), "tip": "%.1f kg on board, %.1f kg in the cache" % [float(rock.get("stock_kg", 0.0)), float(rock.get("cached_kg", 0.0))],
			"text": "Drilled rock for building.\nOn board: %.1f kg\nIn the storage cache: %.1f kg\nDrilled so far: %.1f kg\nLeft in the ground: %.1f kg" % [float(rock.get("stock_kg", 0.0)), float(rock.get("cached_kg", 0.0)), float(rock.get("drilled_kg", 0.0)), float(rock.get("remaining_kg", 0.0))]})
	var other: Array[Dictionary] = []
	var gas := float(stores.get("propellant_run", {}).get("tank_kg", 0.0))
	if gas > 0.0:
		other.append({"key": "gas", "lot": "", "form": "gas", "picture": Pictures.of("", "gas"), "name": "Rock gas", "amount": grams(gas), "tint": ICE, "text": "Gas baked out of rock. The thruster blows it out to push the probe.\nIn the tank: %s" % grams(gas)})
	var scrap: Dictionary = stores.get("salvage", {})
	if float(scrap.get("scrap_kg", 0.0)) > 0.0:
		other.append({"key": "scrap", "lot": "", "form": "scrap", "picture": Pictures.of("", "scrap"), "name": "Wreck scrap", "amount": grams(float(scrap["scrap_kg"])), "tint": METAL, "text": "Metal cut off the wreck. Melt it in the sun furnace, then cast parts from it.\nOn board: %s" % grams(float(scrap["scrap_kg"]))})
	if float(scrap.get("metal_kg", 0.0)) > 0.0:
		other.append({"key": "metal", "lot": "", "form": "ingot", "picture": Pictures.of("", "ingot"), "name": "Clean metal", "amount": grams(float(scrap["metal_kg"])), "tint": METAL, "text": "Melted from the wreck, ready to cast into parts.\nOn board: %s" % grams(float(scrap["metal_kg"]))})
	var cells: Array = stores.get("experimental_cells", []).filter(func(c): return not c.get("module_installed", false))
	if not cells.is_empty():
		other.append({"key": "cells", "lot": "", "form": "cell", "picture": Pictures.of("", "cell"), "name": "Battery cell", "count": cells.size(), "amount": "%d built" % cells.size(), "tint": Color(Look.GREEN), "text": "Built and tested in the cell lab, at the foot of Research."})
	var bit := String(stores.get("drill_bit", ""))
	if not bit.is_empty():
		other.append({"key": "bit", "lot": "", "form": "bit", "source": bit, "picture": Pictures.of(bit, "bit"), "name": "Drill bit", "amount": "on the arm", "tint": Color(Look.GREEN), "text": "Set with teeth of %s. It sits on the arm, so it takes no room here." % Plain.lot(bit)})
	var out := []
	for group in [["Rock samples", "Whole pieces, for testing", whole], ["Made from them", "What the fixture made", made], ["Rock for building", "Loose rock, by the kilogram", loose], ["Tanks, metal and tools", "", other], ["Used up", "Only their test results are left", gone]]:
		if not group[2].is_empty():
			out.append(group)
	return out

func present(all_groups: Array) -> void:
	var key := var_to_str([all_groups.map(func(g): return [g[0], g[2].map(func(i): return [i["key"], i["name"], i["amount"], i.get("count", 1), i.get("tests", []), i.get("tint"), i.get("level", -1.0)])])])
	if key == shown:
		return
	shown = key
	var at := scroll_vertical
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	tiles.clear()
	for group in all_groups:
		var head := HBoxContainer.new()
		list.add_child(head)
		head.add_child(Look.text(group[0], 19, Look.INK, true))
		var note := Look.text(group[1], 13, Look.MUTED)
		note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(note)
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 10)
		flow.add_theme_constant_override("v_separation", 10)
		list.add_child(flow)
		for item in group[2]:
			var tile := Tile.new(item)
			tile.pressed.connect(func(): picked.emit(item))
			flow.add_child(tile)
			tiles.append(tile)
	if all_groups.is_empty():
		var none := Look.text("Nothing here. Try another filter, or pick up a specimen in Recovery.", 15, Look.MUTED)
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list.add_child(none)
		var places := HFlowContainer.new()
		places.add_theme_constant_override("h_separation", 10)
		places.add_theme_constant_override("v_separation", 10)
		list.add_child(places)
		for i in 8:
			var free := Panel.new()
			free.add_theme_stylebox_override("panel", Look.box(Color(Look.PANEL, 0.35), 0, 0, 10, Color(Look.LINE, 0.4)))
			free.custom_minimum_size = Tile.SIZE
			places.add_child(free)
			tiles.append(free)
	fit()
	mark(chosen)
	set_deferred("scroll_vertical", at)

func mark(key: String) -> void:
	chosen = key
	for tile in tiles.filter(func(t): return t is Tile):
		tile.set_pressed_no_signal(tile.item["key"] == key)
		tile.queue_redraw()
