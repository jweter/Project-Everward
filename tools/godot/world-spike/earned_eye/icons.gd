extends RefCounted
## The onboard computer's own drawn signs, one for each system, part, test and
## place. Each is a few strokes on a 24 by 24 grid, drawn for this game, and made
## into a picture at the size and colour asked for. An unknown name gives a dot,
## so a missing sign never breaks a screen.

## "path data" strokes; a leading "=" fills the shape instead.
const SIGNS := {
	# Screens
	"Ship": ["M12 3l5 5v7l-5 6-5-6V8z", "M7 10H3v5h4M17 10h4v5h-4", "M12 8.5v5"],
	"Fix_It": ["M14.5 6.5a4 4 0 0 1 5-3.2l-2.6 2.6.6 2 2 .6 2.4-2.5a4 4 0 0 1-5.4 4.7L8.300 18.900a2.300 2.300 0 0 1-3.200-3.200L14.400 8a4 4 0 0 1 .1-1.500"],
	"Engineering": ["M4 4h16v16H4z", "M4 9h16M9 9v11", "M12.500 13h4.500M12.500 16.500h3"],
	"Power": ["M13 2.500L5 13.500h6l-1 8 8-11h-6z"],
	"Materials": ["M12 3l8 4.500v9L12 21l-8-4.500v-9z", "M4 7.500l8 4.500 8-4.500M12 12v9"],
	"Diagnostics": ["M2.500 12h4l2.500-7 4.500 14 2.500-7h5.500"],
	"Knowledge": ["M12 6.500C10 4.800 7 4.500 3.500 4.500v13.500c3.500 0 6.500.3 8.500 2 2-1.700 5-2 8.500-2V4.500C17 4.500 14 4.800 12 6.500zM12 6.500V20"],
	"Research": ["M9.500 3h5M10.500 3v6L4.500 18.500A1.700 1.700 0 0 0 6 21h12a1.700 1.700 0 0 0 1.500-2.500L13.500 9V3", "M7.500 15h9"],
	"Observe": ["M2.500 12S6 5.500 12 5.500 21.500 12 21.500 12 18 18.500 12 18.500 2.500 12 2.500 12z", "M12 9a3 3 0 1 0 0 6 3 3 0 1 0 0-6z"],
	"Hardware": ["M8 8h8v8H8z", "M10 8V4M14 8V4M10 20v-4M14 20v-4M8 10H4M8 14H4M20 10h-4M20 14h-4"],
	"Map": ["M9 4.500L3.500 6.500v13L9 17.500l6 2 5.500-2v-13L15 6.500z", "M9 4.500v13M15 6.500v13"],
	"Recovery": ["M4 20.500h7M7.500 20.500v-6", "M7.500 14.500L10 6.500l7-1.500", "M17 5l3.500-1.500M17 5l3 3M17 5l1.500 3.500", "M7.500 12.700a1.800 1.800 0 1 0 0 3.600 1.800 1.800 0 1 0 0-3.600"],
	"Workers": ["M6 9h12v7H6z", "M9 9V6h6v3", "M12 6V3.500", "M5.500 19.500a1.800 1.800 0 1 0 3.600 0 1.800 1.800 0 1 0-3.600 0M14.900 19.500a1.800 1.800 0 1 0 3.600 0 1.800 1.800 0 1 0-3.600 0", "M9.500 12.500h.1M14.500 12.500h.1"],
	"Together": ["M7 4.500a3 3 0 1 0 0 6 3 3 0 1 0 0-6zM17 4.500a3 3 0 1 0 0 6 3 3 0 1 0 0-6z", "M2.500 19.500v-2a4.500 4.500 0 0 1 9 0v2M12.500 19.500v-2a4.500 4.500 0 0 1 9 0v2", "M10 7.500h4"],
	"Saves": ["M4 4h13l3 3v13H4z", "M8 4v5h7V4M8 20v-6h8v6"],
	# Power
	"sun": ["M12 7.500a4.500 4.500 0 1 0 0 9 4.500 4.500 0 1 0 0-9z", "M12 2v2.500M12 19.500V22M2 12h2.500M19.500 12H22M5 5l1.700 1.700M17.300 17.300L19 19M5 19l1.700-1.700M17.300 6.700L19 5"],
	"moon": ["M20 14.500A8.500 8.500 0 0 1 9.500 4 8.500 8.500 0 1 0 20 14.500z"],
	"battery": ["M3 7.500h15.500v9H3z", "M21 10.500v3", "M6 10.500v3M9.500 10.500v3M13 10.500v3"],
	"solar": ["M5.500 5h13l3 10h-19z", "M4 10h16M12 5v10M8.500 5l-1.500 10M15.500 5L17 15", "M12 15v5M8.500 20h7"],
	"load": ["M7 7h10v10H7z", "M10 10h4v4h-4z", "M9.500 7V4M14.500 7V4M9.500 20v-3M14.500 20v-3M7 9.500H4M7 14.500H4M20 9.500h-3M20 14.500h-3"],
	"net": ["M7 20V5M3.500 8.500L7 5l3.500 3.500", "M17 4v15M13.500 15.500L17 19l3.500-3.500"],
	"computer": ["M7 7h10v10H7z", "M10 10h4v4h-4z", "M9.500 7V4M14.500 7V4M9.500 20v-3M14.500 20v-3M7 9.500H4M7 14.500H4M20 9.500h-3M20 14.500h-3"],
	"heat": ["M12 3c.5 3.500 5.500 5.500 5.500 11a5.500 5.500 0 0 1-11 0c0-2.500 1.300-3.800 2.300-5 .4 1.500 1 2.200 2 2.500C10.500 8.500 10.300 5.500 12 3z"],
	"propulsion": ["M12 2.500c3.500 3 4.500 6.500 4 11.500H8c-.5-5 .5-8.500 4-11.500z", "M8 11l-3 4v2.500l3-1.500M16 11l3 4v2.500L16 16", "M10 17.500L12 22l2-4.500"],
	# The probe
	"lens": ["M12 3.500a8.500 8.500 0 1 0 0 17 8.500 8.500 0 1 0 0-17z", "M12 7.500a4.500 4.500 0 1 0 0 9 4.500 4.500 0 1 0 0-9z", "M10 11.200A2.200 2.200 0 0 1 11.500 10"],
	"arm": ["M4 20.500h7M7.500 20.500v-6", "M7.500 14.500L10 6.500l7-1.500", "M17 5l3.500-1.500M17 5l3 3"],
	"wheel": ["M12 3.500a8.500 8.500 0 1 0 0 17 8.500 8.500 0 1 0 0-17z", "M12 9.500a2.500 2.500 0 1 0 0 5 2.500 2.500 0 1 0 0-5z", "M12 3.500v6M12 14.500v6M3.500 12h6M14.500 12h6"],
	"hull": ["M12 3l8 3v6c0 4.500-3.500 7.500-8 9-4.500-1.500-8-4.500-8-9V6z"],
	"weight": ["M12 3.500a2.300 2.300 0 1 0 0 4.600 2.300 2.300 0 1 0 0-4.600z", "M7 8h10l3 12.500H4z"],
	"sound": ["M4 9.500v5h3.500L12 19V5L7.500 9.500z", "M15.500 9a4 4 0 0 1 0 6M18 6.500a8 8 0 0 1 0 11"],
	"silent": ["M4 9.500v5h3.500L12 19V5L7.500 9.500z", "M16 9.500l5 5M21 9.500l-5 5"],
	# Tests, by what they find out
	"look": ["M10.500 4a6.500 6.500 0 1 0 0 13 6.500 6.500 0 1 0 0-13z", "M15.200 15.200L20.500 20.500"],
	"resistance": ["M2 12h3.500l1.500-4.500 3 9 3-9 3 9 1.500-4.500H22"],
	"thermal": ["M10 14V5a2 2 0 0 1 4 0v9a4 4 0 1 1-4 0z", "M12 9v8"],
	"bias": ["M12 4v16M6 8l-3.500 4L6 16M18 8l3.500 4L18 16", "M2.500 12H8M16 12h5.500"],
	"melt": ["M4 10h16l-2 9.500H6z", "M8 6.500c0-1.500 1.500-1.500 1.500-3M12 6.500c0-1.500 1.500-1.500 1.500-3M16 6.500c0-1.500 1.500-1.500 1.500-3", "M7 14h10"],
	"crush": ["M5 3.500h14v4H5zM5 20.500h14v-3H5z", "M12 7.500v3M9.500 14.500l2-2.500 1.500 1.500 2-1.500"],
	"xray": ["M3 20h18", "M5 20v-4M8 20V9M11 20v-5M14 20V4M17 20v-8M20 20v-3"],
	"refine": ["M4 5h16l-6 7.500V19l-4 2v-8.500z", "M7 8.500h10"],
	"cast": ["M3 9.500l4-4h14l-4 4zM3 9.500h14v8H3zM17 17.500l4-4v-8"],
	"gas": ["M7.500 8.500h9v10a2 2 0 0 1-2 2h-5a2 2 0 0 1-2-2z", "M10 8.500V6h4v2.500M9 3.500h6M12 3.500V6"],
	"drop": ["M12 3v12M8 11.500l4 4 4-4M5 20h14"],
	"grind": ["M12 5a7 7 0 1 0 0 14 7 7 0 1 0 0-14z", "M12 2v3M12 19v3M2 12h3M19 12h3M9 9l6 6"],
	"wire": ["M4 7c0-4 16-4 16 0s-16 4-16 5 16 1 16 5-16 4-16 0"],
	"cell": ["M8 5h8v15H8z", "M10 5V3h4v2", "M12 9v4M10 11h4M10 16.500h4"],
	"sound_test": ["M5 5l5 7-5 7M12 7a7 7 0 0 1 0 10M16 4.500a11 11 0 0 1 0 15"],
	"weigh": ["M12 4v16M7 20h10M5 7.500h14", "M5 7.500L2.500 14h5zM19 7.500L16.500 14h5z"],
	"question": ["M8.500 9a3.500 3.500 0 1 1 5 3.200c-1 .5-1.500 1.200-1.500 2.300", "M12 18.500v.1"],
	# Things in the hold
	"rock": ["M7 5l6-1.500 6 4L21 14l-4.500 6h-9L3 14.500z", "M7 5l3.500 6 8.500-3.500M10.500 11L7.500 20M10.500 11l6 9"],
	"ingot": ["M3 17l3-7.500h12l3 7.500z", "M7.500 9.500l1-3h7l1 3M3 17v2h18v-2"],
	"parts": ["M12 3l7.800 4.500v9L12 21l-7.800-4.500v-9z", "M12 8.500a3.500 3.500 0 1 0 0 7 3.500 3.500 0 1 0 0-7z"],
	"ice": ["M12 2.500v19M3.800 7.200l16.400 9.600M20.200 7.200L3.800 16.800", "M9.500 4L12 6.500 14.500 4M9.500 20l2.500-2.500 2.500 2.500"],
	"box": ["M4 7.500h16v12H4zM3 4.500h18v3H3z", "M9.500 11h5"],
	# Places and work
	"drill": ["M8 3h8v7H8z", "M9.500 10l5 2.500-5 2.500 5 2.500-2.500 4", "M14.500 10l-1 2"],
	"station": ["M4 20h16M6 20v-7h12v7", "M4 13h16M9 13V9h6v4M12 9V5M9.500 5h5"],
	"fabricator": ["M4 20h16M6 20V6h12v14", "M6 9.500h12M12 9.500v3.500M10.500 13h3l-1.500 2.500z"],
	"furnace": ["M5 20.500h14V11a7 7 0 0 0-14 0z", "M9 20.500V15a3 3 0 0 1 6 0v5.500"],
	"cache": ["M3.500 20v-8a8.500 5 0 0 1 17 0v8z", "M3.500 14.500h17M9 14.500V20M15 14.500V20"],
	"wreck": ["M3 17l4-9 5 2 3-5 6 12z", "M12 10l-1.500 7M15 5l1 12"],
	"flag": ["M6 21V4M6 4.500h11l-2.500 4 2.500 4H6"],
	"note": ["M5 4h14v11l-5 5H5z", "M14 20v-5h5M8.500 8.500h7M8.500 12h4"],
	"target": ["M12 4.500a7.500 7.500 0 1 0 0 15 7.500 7.500 0 1 0 0-15z", "M12 2v5M12 17v5M2 12h5M17 12h5"],
	"clock": ["M12 3.500a8.500 8.500 0 1 0 0 17 8.500 8.500 0 1 0 0-17z", "M12 7.500V12l3 2"],
	"compass": ["M12 3.500a8.500 8.500 0 1 0 0 17 8.500 8.500 0 1 0 0-17z", "M15.500 8.500l-2 5-5 2 2-5z"],
	# Marks
	"done": ["M4.500 12.500l5 5 10-11"],
	"blocked": ["M6.500 11h11v9h-11z", "M8.500 11V8a3.500 3.500 0 0 1 7 0v3"],
	"ready": ["=M8 5l11 7-11 7z"],
	"setup": ["M12 4v11M8 11l4 4 4-4M5 19.500h14"],
	"warning": ["M12 4l9 16H3z", "M12 10v4.500M12 17.300v.1"],
	"star": ["M12 3.500l2.600 5.500 6 .8-4.400 4.200 1.100 6-5.300-2.900L6.700 20l1.100-6L3.400 9.800l6-.8z"],
	"whole": ["M4 9V4h5M15 4h5v5M20 15v5h-5M9 20H4v-5", "M9.500 12h5M12 9.500v5"],
	"zoom_in": ["M10.500 4a6.500 6.500 0 1 0 0 13 6.500 6.500 0 1 0 0-13z", "M15.500 15.500L20.500 20.500M7.500 10.500h6M10.500 7.500v6"],
	"zoom_out": ["M10.500 4a6.500 6.500 0 1 0 0 13 6.500 6.500 0 1 0 0-13z", "M15.500 15.500L20.500 20.500M7.500 10.500h6"],
	"grid": ["M4 4h6.500v6.500H4zM13.500 4H20v6.500h-6.500zM4 13.500h6.500V20H4zM13.500 13.500H20V20h-6.500z"],
	"list": ["M8 6h12M8 12h12M8 18h12M4 6h.1M4 12h.1M4 18h.1"],
	"arrow": ["M4 12h15M13 6l6 6-6 6"],
	"close": ["M6 6l12 12M18 6L6 18"],
}
static var _made := {}

## The sign at `px` pixels wide, drawn twice as fine so it stays crisp when scaled.
static func get_icon(name: String, px: int = 24, ink: Color = Color.WHITE) -> Texture2D:
	var key := "%s|%d|%s" % [name, px, ink.to_html()]
	if not _made.has(key):
		_made[key] = _draw(name, px, ink)
	return _made[key]

static func has(name: String) -> bool:
	return SIGNS.has(name)

static func svg(name: String, ink: Color) -> String:
	var out := "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\">"
	for shape: String in SIGNS.get(name, ["=M12 9a3 3 0 1 0 0 6 3 3 0 1 0 0-6z"]):
		var solid := shape.begins_with("=")
		var paint := "fill=\"#%s\"" % ink.to_html(false) if solid else "fill=\"none\" stroke=\"#%s\" stroke-width=\"1.7\" stroke-linecap=\"round\" stroke-linejoin=\"round\"" % ink.to_html(false)
		out += "<path d=\"%s\" %s opacity=\"%.3f\"/>" % [shape.trim_prefix("="), paint, ink.a]
	return out + "</svg>"

static func _draw(name: String, px: int, ink: Color) -> Texture2D:
	var img := Image.new()
	if img.load_svg_from_string(svg(name, ink), px/12.0) != OK:
		img = Image.create(px*2, px*2, false, Image.FORMAT_RGBA8)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

## A picture that keeps its size in a row of words.
static func mark(name: String, px: int, ink: Color) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = get_icon(name, px, ink)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rect.custom_minimum_size = Vector2(px, px)
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect
