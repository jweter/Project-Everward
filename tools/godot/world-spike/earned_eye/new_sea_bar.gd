extends "res://earned_eye/new_growth_bar.gd"
## The same small map and list for the water (docs/SEAS_MK1.md), while the player is in the diver.
const Sea := preload("res://earned_eye/new_sea_guide.gd")

func mount(view: Node) -> void:
	super(view)
	name = "SeaBar"

func about() -> Dictionary:
	return v.info.get("seas", {})

func wanted() -> bool:
	return v.diving() and not v.bare and not v.notes.visible and not about().is_empty() and about()["can"]

func field() -> PackedByteArray:
	return v.sea_field()

func names() -> Array:
	return Sea.LIFE

func inks() -> Array:
	return Sea.INKS

func paint(all: PackedByteArray) -> Image:
	return chart(all)

static func chart(all: PackedByteArray) -> Image:
	var out := Image.create_empty(WIDE, WIDE, false, Image.FORMAT_RGBA8)
	for k in range(all.size()/8):
		var b := k*8
		var c := Color(0.17, 0.17, 0.17)
		if all[b + 7] == 2:
			c = Color(0.20, 0.34, 0.38)
		elif all[b + 7] == 1:
			c = Color(0.13, 0.33, 0.44).lerp(Color(0.03, 0.09, 0.17), all[b + 6]/150.0)
			c = c.lerp(Sea.INKS[1]*Color(0.75, 0.75, 0.75), minf(0.85, all[b + 1]/160.0))
			for i in [2, 3, 4]:
				if all[b + i] > 4:
					c = c.lerp(Sea.INKS[i], 0.35 + 0.45*all[b + i]/255.0)
			c = c.lerp(Color(0.30, 0.17, 0.06), minf(0.95, all[b + 5]/120.0))
		out.set_pixel(k % WIDE, k/WIDE, c)
	return out

func heading(g: Dictionary) -> String:
	if not g["lifeless"]:
		return "READING THE WATER   %d of %d" % [int(g["samples"]), int(g["samples_most"])]
	return "LIVING SEA   %.1f ha" % (int(g["swimmers"])*0.04) if g["living"] else "GREEN WATER   %.1f ha" % (int(g["green"])*0.04) if g["sown"] else "NOTHING LIVES HERE"

func here_line(g: Dictionary) -> String:
	if not g.has("deep_m"):
		return ""
	if float(g["rot"]) > 0.25:
		return "Here: %.0f m deep, and the water is rotten" % float(g["deep_m"])
	return "Here: %.0f m deep, iron %.0f%%%s" % [float(g["deep_m"]), 100.0*float(g["have"][0]), ", fed by the shore" if float(g["runoff"]) > 0.05 else ""]

func asking(g: Dictionary) -> String:
	return "Hold still to read a sample. Three of them, at least %.0f m apart, tell whether anything lives in this sea." % float(g["apart_m"])

func short(g: Dictionary, k: int) -> String:
	if String(g["why"][k]) == "":
		return "Enough here. More would rot" if k == 0 and float(g["have"][0]) > 0.5 else "Would take here"
	return String(g["why"][k]) if String(g["knows"][k]) == "" else "You do not know how yet"

func good(g: Dictionary, k: int) -> bool:
	return super(g, k) and not (k == 0 and float(g["have"][0]) > 0.5)
