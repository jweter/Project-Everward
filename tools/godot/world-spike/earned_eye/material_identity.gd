extends RefCounted
## What a rock is made of, as far as the player's own tests have shown it.
## Every piece of one rock is the same material, so a test on one piece names them
## all. Display only: stored ids stay as they are, and nothing here is read back by
## the simulation. A name is never given before the measurement that earns it.
const ELEMENTS := {"Ti":"titanium", "Mn":"manganese", "Fe":"iron", "Ni":"nickel", "Cu":"copper", "Zn":"zinc"}
## An X-ray line has to stand this far out of the background to count.
const LINE_COUNTS := 100
## A second element shares the name when its line is nearly as strong as the first.
const SHARE := 0.9
## The contact test at 1 V: ore minerals carry current, plain stone hardly does.
const CONDUCTS_OHM := 1000.0
## Clay holds a few percent of water in its grains; buried ice is mostly water.
const CLAY_GAS := 0.02
const ICE_GAS := 0.30
const ICE_SEAM := "crash-crag-w"

static var _piece: RegEx

## The rock a piece belongs to: "awakening-lot-02-fresh-04" is "awakening-lot-02".
static func rock_of(lot: String) -> String:
	if _piece == null:
		_piece = RegEx.create_from_string("[-:](?:fresh|cut|portion)-\\d+$")
	return _piece.sub(lot, "")

## Everything measured on any piece of each rock: {rock: evidence}.
static func evidence(records: Array) -> Dictionary:
	var out := {}
	for r in records:
		var rock := rock_of(String(r.get("lot", "")))
		if rock.is_empty():
			continue
		var seen: Dictionary = out.get_or_add(rock, {})
		for key in ["resistance_ohm", "volatile_fraction", "xrf_channels", "feed_purity", "refined_purity", "electrical_kind", "phase_melted", "fracture_at_n", "no_fracture_at_n"]:
			if r.has(key):
				seen[key] = r[key]
	return out

## The elements whose lines stand out, strongest first.
static func elements(seen: Dictionary) -> Array[String]:
	var peaks: Array = seen.get("xrf_channels", []).filter(func(p): return int(p["counts"]) >= LINE_COUNTS)
	peaks.sort_custom(func(a, b): return int(a["counts"]) > int(b["counts"]))
	var out: Array[String] = []
	for p in peaks:
		out.append(String(ELEMENTS.get(p["element"], p["element"])))
	return out

## The one or two elements that give the ore its name.
static func leading(seen: Dictionary) -> Array[String]:
	var names := elements(seen)
	if names.size() < 2:
		return names
	var counts: Array = seen["xrf_channels"].map(func(p): return int(p["counts"]))
	counts.sort()
	return names.slice(0, 2 if float(counts[-2]) >= SHARE*float(counts[-1]) else 1)

## "Iron ore", "Claystone", ... or "" while the tests do not tell.
static func name_of(rock: String, seen: Dictionary) -> String:
	# Ice is plain to see: the survey already calls the seam that.
	if rock == ICE_SEAM or float(seen.get("volatile_fraction", 0.0)) >= ICE_GAS:
		return "Dirty ice"
	if seen.has("xrf_channels"):
		var ore := leading(seen)
		return "Plain stone" if ore.is_empty() else _sentence(" and ".join(ore)) + " ore"
	var clay: bool = float(seen.get("volatile_fraction", 0.0)) >= CLAY_GAS
	if not seen.has("resistance_ohm"):
		return "Claystone" if clay else ""
	var metal: bool = float(seen["resistance_ohm"]) < CONDUCTS_OHM
	return ("Claystone with metal" if metal else "Claystone") if clay else "Metal-bearing rock" if metal else "Stony rock"

static func _sentence(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)

## {rock: name} for every rock the tests have named so far.
static func names(records: Array) -> Dictionary:
	var out := {}
	var known := evidence(records)
	for rock in known:
		var text := name_of(rock, known[rock])
		if not text.is_empty():
			out[rock] = text
	return out

## What refining pulls out: metal when it conducts, the metal's oxide when it does not.
static func product(seen: Dictionary) -> String:
	var ore := leading(seen)
	if ore.is_empty():
		return "the wanted mineral"
	if not seen.has("electrical_kind"):
		return "%s mineral" % ore[0]
	return "%s metal" % ore[0] if seen["electrical_kind"] == "conductor" else "%s oxide" % ore[0]

## Under the sample list: what it is, how that is known, and what is worth doing next.
static func describe(rock: String, seen: Dictionary) -> String:
	var known: Array[String] = []
	var metals := elements(seen)
	if not metals.is_empty():
		known.append("X-rays show %s" % ", ".join(metals))
	elif seen.has("xrf_channels"):
		known.append("X-rays show no metal")
	if seen.has("resistance_ohm"):
		known.append("it carries current" if float(seen["resistance_ohm"]) < CONDUCTS_OHM else "it hardly carries current")
	if seen.has("volatile_fraction"):
		var gas := 100.0*float(seen["volatile_fraction"])
		known.append("%.1f%% of it is gas and water that heat drives out" % gas if gas >= 0.05 else "it holds no gas")
	var called := name_of(rock, seen)
	var lines: Array[String] = []
	if called.is_empty():
		lines.append("NOT IDENTIFIED YET: look at it, then test whether it carries current. That already tells ore from stone.")
	else:
		lines.append("%s: %s." % [called.to_upper(), "; ".join(known) if not known.is_empty() else "seen from outside"])
		if not seen.has("xrf_channels") and called != "Dirty ice":
			lines.append("Which metals are in it? The X-ray instrument (XRF) shows that, and the rock then gets its real name.")
	if seen.has("feed_purity"):
		lines.append("Refining: %.0f%% of the rock is %s mineral. Refined, it is %s, %.0f%% pure. The rest is waste rock." % [100.0*float(seen["feed_purity"]), "the wanted" if leading(seen).is_empty() else leading(seen)[0], product(seen), 100.0*float(seen["refined_purity"])])
	elif seen.get("phase_melted") == false:
		lines.append("It does not melt in this fixture, so it cannot be refined here.")
	elif called != "Dirty ice" and not called.is_empty():
		lines.append("WHY REFINE IT: a rock is a mix of minerals. Refining melts it and pulls the useful one out of the waste, and wire, insulation and other parts need that pure material.")
	return "\n".join(lines)
