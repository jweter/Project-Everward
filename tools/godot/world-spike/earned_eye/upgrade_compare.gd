extends Control
## Before and after, drawn (docs/UPGRADE_REVEAL_MK1.md). What an upgrade gives is shown as a
## moving picture first and as a number second. upgrade_facts.gd says which picture fits.
const Look := preload("res://earned_eye/interface_theme.gd")
const Facts := preload("res://earned_eye/upgrade_facts.gd")
const GOLD := Color("ffd98a")
const OLD := Color("77848d")
const STONE := Color("8c7a66")
## The old eye's picture beside the new one's, both from the same frame of the real feed.
const PICTURE := """
shader_type canvas_item;
uniform sampler2D feed_now : filter_linear;
uniform float old_px = 96.0;
uniform float grey_before = 0.0;
uniform float grey_after = 0.0;
uniform float split = 0.5;
uniform float gain = 1.0;
uniform vec2 crop = vec2(1.0);
void fragment() {
	vec2 at = (UV - 0.5)*crop + 0.5;
	bool before = UV.x < split;
	vec2 grid = vec2(old_px, old_px*float(textureSize(feed_now, 0).y)/float(textureSize(feed_now, 0).x));
	vec3 c;
	if (before) {
		vec2 cell = (floor(at*grid) + 0.5)/grid;
		vec2 h = 0.25/grid;
		c = (texture(feed_now, cell + h).rgb + texture(feed_now, cell - h).rgb + texture(feed_now, cell + vec2(h.x, -h.y)).rgb + texture(feed_now, cell + vec2(-h.x, h.y)).rgb)*0.25;
	} else {
		c = texture(feed_now, at).rgb;
	}
	c *= gain;
	float g = dot(c, vec3(0.30, 0.59, 0.11));
	c = mix(c, vec3(g), before ? grey_before : grey_after);
	float line = smoothstep(2.0, 1.0, abs(UV.x - split)/fwidth(UV.x));
	COLOR = vec4(mix(c, vec3(1.0, 0.85, 0.54), line), 1.0);
}
"""

var id := ""
var kind := ""
var facts := {}
var amounts := {}
var lone := false
var time := 0.0
var unit := 1.0                # one design pixel on this screen
var chart := false             # it is dark outside: both eyes look at a test chart
var picture: ColorRect
var bold: Font
var plain: Font

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	bold = Look.bold()
	plain = ThemeDB.fallback_font
	picture = ColorRect.new()
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.material = preload("res://earned_eye/upgrade_studio.gd").painted(PICTURE)
	picture.hide()
	add_child(picture)

## feed: a frame of what the eye sees, for the upgrades that change the picture itself.
func present(win: Dictionary, feed: Texture2D = null) -> void:
	id = win["id"]
	facts = Facts.of(id)
	amounts = Facts.numbers(win)
	kind = facts["show"]
	lone = false
	if kind in ["bar", "race"] and amounts.is_empty():
		kind = ""
	if kind == "eye" and feed == null:
		kind = "bar" if not amounts.is_empty() and not String(win.get("was", "")).is_empty() else ""
	picture.visible = kind == "eye"
	chart = picture.visible and too_dark(feed, float(win.get("gain", 1.0)))
	if chart:
		feed = test_chart()
	if picture.visible:
		var colours := id.begins_with("filter") or id == "full-colour"
		var last := id == "full-colour" or String(win.get("value", "")).begins_with("3")
		var look: ShaderMaterial = picture.material
		look.set_shader_parameter("feed_now", feed)
		look.set_shader_parameter("old_px", float(feed.get_width()) if colours else clampf(float(amounts.get("from", 0.0)), 60.0, feed.get_width()*0.45))
		look.set_shader_parameter("grey_before", 1.0 if colours or not win.get("colour", false) else 0.0)
		look.set_shader_parameter("grey_after", 0.0 if colours and last or win.get("colour", false) else 0.35 if colours else 1.0)
		look.set_shader_parameter("gain", 1.0 if chart else win.get("gain", 1.0))
	if win.get("unknown", false) and not facts.has("to") and kind in ["bar", "race"]:
		lone = true               # seen again later: what it was before is not known any more
		kind = "bar"
	time = 0.0
	queue_redraw()

## How tall it wants to be, in design pixels.
func tall() -> float:
	if lone:
		return 58.0
	return {"eye":214.0, "bar":146.0, "race":140.0, "read":166.0, "reach":176.0, "make":136.0, "work":176.0, "hop":170.0, "lift":190.0}.get(kind, 0.0)

func step(delta: float) -> void:
	time += delta
	if picture.visible:
		var across := size.x
		picture.position = Vector2.ZERO
		picture.size = Vector2(across, size.y)
		var feed: Texture2D = picture.material.get_shader_parameter("feed_now")
		var want := size.x/maxf(size.y, 1.0)
		var have := float(feed.get_width())/feed.get_height()
		picture.material.set_shader_parameter("crop", Vector2(1.0, have/want) if want > have else Vector2(want/have, 1.0))
		# The new picture sweeps in, then the seam wanders so that the eye compares.
		var split := 1.0 - smoothstep(0.15, 1.0, time)*0.5 if time < 1.0 else 0.5 + 0.22*sin((time - 1.0)*0.7)
		picture.material.set_shader_parameter("split", split)
	queue_redraw()

func say(at: Vector2, text: String, pixels: float, color: Color, strong := false, align := HORIZONTAL_ALIGNMENT_LEFT) -> float:
	var font := bold if strong else plain
	var px := maxi(8, roundi(pixels*unit))
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var x := at.x - (wide if align == HORIZONTAL_ALIGNMENT_RIGHT else wide*0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else 0.0)
	draw_string(font, Vector2(x, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
	return wide

static func ease_out(t: float) -> float:
	return 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 3.0)

func _draw() -> void:
	match kind:
		"bar": _bars()
		"race": _race()
		"read": _read()
		"reach": _reach()
		"make": _make()
		"work": _work()
		"hop": _hop()
		"lift": _lift()

## At night, or with the eye against a rock, the feed has nothing in it to compare.
static func too_dark(feed: Texture2D, gain: float) -> bool:
	var shot := feed.get_image()
	if shot == null or shot.is_empty():
		return true
	shot = shot.duplicate()
	shot.resize(48, 27, Image.INTERPOLATE_BILINEAR)
	var bright := 0
	for y in 27:
		for x in 48:
			if shot.get_pixel(x, y).get_luminance()*gain > 0.10:
				bright += 1
	return bright < 48*27/8

## What opticians use: a star whose spokes run together where an eye gives up, bars that get
## finer, and patches of plain colour.
static var _chart: Texture2D
static func test_chart() -> Texture2D:
	if _chart != null:
		return _chart
	const W := 960
	const H := 540
	var out := Image.create(W, H, false, Image.FORMAT_RGB8)
	var tones: Array[Color] = [Color("c8452f"), Color("4c9a50"), Color("3b67c4"), Color("d9a53a"), Color("8a5ab0"), Color("3fa7a3")]
	for y in H:
		for x in W:
			var c := Color("b9b4a8")
			for k in 2:            # one star in each half, so that the seam always has one to cross
				var d := Vector2(x - W*(0.27 + 0.46*k), y - H*0.42)
				var r := d.length()
				if r < H*0.34:
					var spoke := sin(d.angle()*36.0)
					c = Color("e9e5da") if clampf(spoke*r*0.05 + 0.5, 0.0, 1.0) > 0.5 else Color("1c1f22")
				elif r < H*0.355:
					c = Color("1c1f22")
			if y > H*0.82:
				c = tones[int(x*12.0/W) % 6]
			out.set_pixel(x, y, c)
	_chart = ImageTexture.create_from_image(out)
	return _chart

func plate(box: Rect2, color: Color, radius := 6.0) -> void:
	var s := Look.box(color, 0, 0, roundi(radius*unit))
	draw_style_box(s, box)

# ---- a measured amount ------------------------------------------------------

func _bars() -> void:
	var u := unit
	var most := maxf(amounts["to"], amounts["from"])
	var from: float = amounts["from"]
	var grown := ease_out((time - 0.35)/0.9)
	var left := 64.0*u
	var room := size.x - left - 112.0*u
	for row: int in [1] if lone else [0, 1]:
		var after: bool = row == 1
		var y := (8.0 if lone else 12.0 + row*62.0)*u
		var n: float = lerpf(from, amounts["to"], grown) if after else from
		var tone := GOLD if after else OLD
		say(Vector2(0, y + 28.0*u), "Now" if after else "Before", 15, tone, after)
		plate(Rect2(left, y, room, 42.0*u), Color(Look.INK, 0.06))
		var long := room*n/maxf(most, 0.0001)
		if long > 2.0:
			plate(Rect2(left, y, maxf(long, 8.0*u), 42.0*u), Color(tone, 0.9))
			if after and from > 0.0:
				# What was gained stands apart from what was there.
				var had := room*from/most
				plate(Rect2(left, y, had, 42.0*u), Color(OLD.lerp(GOLD, 0.35), 1.0))
		say(Vector2(left + maxf(long, 0.0) + 10.0*u, y + 28.0*u), Facts.amount(n, amounts["unit"]) if n > 0.0 else "none", 19 if after else 16, tone, after)
	if not lone and from > 0.0 and amounts["to"] > from*1.04:
		var times: float = amounts["to"]/from
		var text := "%.0f times as much" % times if times >= 2.95 else "twice as much" if absf(times - 2.0) < 0.06 else "%.1f times as much" % times if times >= 1.95 else "%.0f%% more" % ((times - 1.0)*100.0)
		if grown > 0.6:
			say(Vector2(size.x, size.y - 4.0*u), text, 15, Color(Look.GREEN, ease_out((time - 1.0)*3.0)), true, HORIZONTAL_ALIGNMENT_RIGHT)

# ---- the same job, done by both ----------------------------------------------

func _race() -> void:
	var u := unit
	var timed: bool = amounts["unit"] in ["s", ""]
	var slow: float = amounts["from"]
	var quick: float = amounts["to"]
	# Both run the same course over and over: the slow one takes 3 seconds of ours.
	var laps := [1.0/3.0, minf(1.0/3.0*(slow/maxf(quick, 0.001) if timed else quick/maxf(slow, 0.001)), 3.0)]
	var left := 64.0*u
	var room := size.x - left - 96.0*u
	for row in 2:
		var after := row == 1
		var tone := GOLD if after else OLD
		var y := (28.0 + row*62.0)*u
		say(Vector2(0, y + 5.0*u), "Now" if after else "Before", 15, tone, after)
		draw_line(Vector2(left, y), Vector2(left + room, y), Color(Look.INK, 0.14), 3.0*u, true)
		for k in 9:
			var x := left + room*k/8.0
			draw_line(Vector2(x, y - 5.0*u), Vector2(x, y + 5.0*u), Color(Look.INK, 0.16), 1.0*u)
		var at := fposmod(maxf(time - 0.4, 0.0)*laps[row], 1.0)
		var x := left + room*at
		draw_line(Vector2(maxf(x - room*0.28*laps[row]*3.0*0.5, left), y), Vector2(x, y), Color(tone, 0.45), 5.0*u, true)
		draw_circle(Vector2(x, y), 9.0*u, tone, true, -1.0, true)
		draw_circle(Vector2(left + room, y), 5.0*u, Color(tone, 0.7), false, 2.0*u, true)
		if not String(amounts["unit"]).is_empty():
			say(Vector2(size.x, y + 6.0*u), Facts.amount(quick if after else slow, amounts["unit"]), 19 if after else 16, tone, after, HORIZONTAL_ALIGNMENT_RIGHT)
	var gain := slow/maxf(quick, 0.001) if timed else quick/maxf(slow, 0.001)
	if gain > 1.02 and minf(slow, quick) > 0.001:
		say(Vector2(size.x, size.y - 4.0*u), "%.0f times as fast" % gain if gain >= 2.95 else "twice as fast" if absf(gain - 2.0) < 0.06 else "%.1f times as fast" % gain, 15, Look.GREEN, true, HORIZONTAL_ALIGNMENT_RIGHT)

# ---- what a rock tells you -------------------------------------------------------

func rock(at: Vector2, r: float, color: Color, salt := 0.0) -> PackedVector2Array:
	var line := PackedVector2Array()
	for i in 11:
		var a := TAU*i/11.0
		line.append(at + Vector2(cos(a)*1.12, sin(a)*0.86)*r*(0.90 + 0.16*sin(i*2.4 + salt)))
	draw_colored_polygon(line, color)
	var lit := PackedVector2Array()
	for p in line:
		lit.append(at + (p - at)*0.62 - Vector2(r*0.16, r*0.18))
	draw_colored_polygon(lit, color.lightened(0.14))
	return line

func arrow(at: Vector2, long: float) -> void:
	var u := unit
	var slide := 4.0*u*sin(time*3.0)
	var tip := at + Vector2(long*0.5 + slide, 0)
	draw_line(at - Vector2(long*0.5 - slide, 0), tip, GOLD, 3.0*u, true)
	draw_polyline(PackedVector2Array([tip + Vector2(-9, -8)*u, tip, tip + Vector2(-9, 8)*u]), GOLD, 3.0*u, true)

func _read() -> void:
	var u := unit
	var y := size.y*0.46
	rock(Vector2(58.0*u, y), 40.0*u, STONE.darkened(0.25))
	say(Vector2(58.0*u, y + 14.0*u), "?", 38, Look.INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	say(Vector2(58.0*u, size.y - 4.0*u), "Before", 15, OLD, false, HORIZONTAL_ALIGNMENT_CENTER)
	arrow(Vector2(138.0*u, y), 36.0*u)
	var box := Rect2(180.0*u, 6.0*u, size.x - 180.0*u, size.y - 32.0*u)
	plate(box, Color(Look.INK, 0.06))
	say(Vector2(box.get_center().x, size.y - 4.0*u), "Now", 15, GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
	var grow := ease_out((time - 0.4)/1.0)
	var c := box.get_center()
	match id:
		"xrf":
			# A spectrum: each element answers at an energy of its own.
			var peaks := [["Si", 0.13, 0.55], ["Ca", 0.36, 0.40], ["Ti", 0.52, 0.22], ["Fe", 0.76, 0.95]]
			var foot := box.end.y - 26.0*u
			var line := PackedVector2Array()
			for i in 121:
				var t := i/120.0
				var h := 0.05 + 0.02*sin(i*1.9) + 0.012*sin(i*5.3 + time*9.0)
				for p in peaks:
					h += p[2]*exp(-pow((t - p[1])/0.022, 2.0))*grow
				line.append(Vector2(box.position.x + box.size.x*(0.04 + 0.92*t), foot - h*(box.size.y - 58.0*u)))
			draw_polyline(line, Look.ICE, 2.0*u, true)
			for p in peaks:
				say(Vector2(box.position.x + box.size.x*(0.04 + 0.92*p[1]), box.end.y - 7.0*u), p[0], 15, GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
		"metrology":
			var tilt := 0.26*grow + 0.02*sin(time*2.0)*grow
			var arm := Vector2(cos(tilt), sin(tilt))*box.size.x*0.34
			var pivot := Vector2(c.x, box.position.y + 26.0*u)
			draw_line(pivot, Vector2(c.x, box.end.y - 14.0*u), Color(Look.INK, 0.35), 4.0*u, true)
			draw_line(pivot - arm, pivot + arm, Look.ICE, 4.0*u, true)
			for s: float in [-1.0, 1.0]:
				var hang := pivot + arm*s
				draw_line(hang, hang + Vector2(0, 34.0*u), Color(Look.INK, 0.4), 1.5*u, true)
				rock(hang + Vector2(0, 48.0*u), 19.0*u, STONE if s < 0.0 else Color("7d4a35"), s*2.0)
				say(hang + Vector2(-s*26.0*u, 54.0*u), "light" if s < 0.0 else "heavy", 15, OLD.lightened(0.2) if s < 0.0 else GOLD, s > 0.0, HORIZONTAL_ALIGNMENT_LEFT if s < 0.0 else HORIZONTAL_ALIGNMENT_RIGHT)
		"screen":
			for i in 3:
				var at := Vector2(box.position.x + box.size.x*(0.18 + 0.32*i), box.end.y - 34.0*u)
				var r: float = [9.0, 5.5, 2.6][i]*u
				var rows: int = [3, 5, 9][i]
				for row in rows:
					for k in rows - row:
						var p := at + Vector2((k - (rows - row - 1)*0.5)*r*2.0, -row*r*1.75)
						var fall := (1.0 - ease_out((time - 0.3 - 0.05*row)/0.5))*70.0*u
						draw_circle(p - Vector2(0, fall), r*0.95, STONE.lightened(0.10*((k + row) % 3)), true, -1.0, true)
				say(at + Vector2(0, 28.0*u), ["coarse", "middle", "fine"][i], 14, GOLD, false, HORIZONTAL_ALIGNMENT_CENTER)
		"vibration":
			var line := rock(c, 52.0*u, STONE, 1.0)
			line.append(line[0])
			draw_polyline(PackedVector2Array([c + Vector2(-30, -22)*u, c + Vector2(-10, -6)*u, c + Vector2(-16, 8)*u, c + Vector2(6, 24)*u]), Color(Look.RED, grow), 3.0*u, true)
			draw_circle(c + Vector2(24, -8)*u, 11.0*u, Color(Look.BASALT, grow), true, -1.0, true)
			for i in 3:
				var t := fposmod(time*0.6 + i/3.0, 1.0)
				draw_arc(c - Vector2(68, 0)*u, (20.0 + 116.0*t)*u, -0.75, 0.75, 32, Color(Look.ICE, 0.8*(1.0 - t)), 2.5*u, true)
			say(Vector2(box.end.x - 10.0*u, box.position.y + 24.0*u), "crack", 15, Look.RED, false, HORIZONTAL_ALIGNMENT_RIGHT)
			say(Vector2(box.end.x - 10.0*u, box.end.y - 12.0*u), "hollow", 15, Look.ICE, false, HORIZONTAL_ALIGNMENT_RIGHT)
		_:
			# A rock with what is now known of it, line by line.
			rock(Vector2(box.position.x + 52.0*u, c.y), 34.0*u, STONE)
			var known: Array = ["Strength", "Water", "Heat"] if id == "station" else ["Takes gas", "Gives gas", "How much"]
			for i in known.size():
				var on := ease_out((time - 0.5 - i*0.35)/0.3)
				var at := Vector2(box.position.x + 104.0*u, box.position.y + (36.0 + 34.0*i)*u)
				draw_polyline(PackedVector2Array([at + Vector2(0, -6)*u, at + Vector2(5, 0)*u, at + Vector2(14, -12)*u]), Color(Look.GREEN, on), 3.0*u, true)
				say(at + Vector2(24.0*u, 0), known[i], 16, Color(Look.INK, 0.25 + 0.75*on))

# ---- how far -----------------------------------------------------------------------

func _reach() -> void:
	var u := unit
	var y := size.y*0.44
	var small := Vector2(62.0*u, y)
	var wide := Vector2(size.x - (size.x - 190.0*u)*0.5, y)
	var r := minf((size.x - 200.0*u)*0.5, size.y*0.43)
	for spot: Vector2 in [small, wide]:
		var far := spot == wide
		var reach := r*ease_out((time - 0.35)/1.1) if far else 11.0*u
		for i in 26:
			# The same stones lie round both: only one of them can get to them.
			var p := Vector2.from_angle(i*2.4)*r*sqrt((i + 1.5)/27.0)*(1.0 if far else 0.62)
			var got := p.length() < reach
			draw_circle(spot + p, (2.2 + i % 3)*u, (STONE.lightened(0.25) if got else Color(STONE, 0.35)), true, -1.0, true)
		draw_circle(spot, reach, Color(GOLD if far else OLD, 0.12), true, -1.0, true)
		draw_circle(spot, reach, GOLD if far else OLD, false, 2.0*u, true)
		if far:
			var sweep := time*1.1
			draw_line(spot, spot + Vector2.from_angle(sweep)*reach, Color(GOLD, 0.45), 2.0*u, true)
		draw_circle(spot, 5.0*u, Look.INK, true, -1.0, true)
	say(Vector2(small.x, size.y - 4.0*u), "Before", 15, OLD, false, HORIZONTAL_ALIGNMENT_CENTER)
	say(Vector2(wide.x, size.y - 4.0*u), "Now", 15, GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
	arrow(Vector2(150.0*u, y), 34.0*u)

# ---- what comes out ------------------------------------------------------------------

func gear(at: Vector2, r: float, color: Color, turn: float) -> void:
	var line := PackedVector2Array()
	for i in 40:
		line.append(at + Vector2.from_angle(turn + TAU*i/40.0)*(r if i % 4 < 2 else r*0.80))
	draw_colored_polygon(line, color)
	draw_circle(at, r*0.34, Look.BASALT, true, -1.0, true)

func _make() -> void:
	var u := unit
	var y := size.y*0.42
	rock(Vector2(56.0*u, y), 34.0*u, STONE.darkened(0.12))
	say(Vector2(56.0*u, size.y - 4.0*u), "Before", 15, OLD, false, HORIZONTAL_ALIGNMENT_CENTER)
	arrow(Vector2(136.0*u, y), 36.0*u)
	var many := 3
	for i in many:
		var on := ease_out((time - 0.4 - 0.28*i)/0.4)
		var at := Vector2(lerpf(206.0*u, size.x - 40.0*u, i/float(many - 1)), y)
		match i:
			0: gear(at, 28.0*u*on, GOLD, time*0.6)
			1:
				var plate_box := Rect2(at - Vector2(28, 20)*u*on, Vector2(56, 40)*u*on)
				plate(plate_box, Look.ICE.darkened(0.25))
				for k in 3:
					draw_line(plate_box.position + Vector2(plate_box.size.x*(k + 1)/4.0, 4.0*u*on), plate_box.position + Vector2(plate_box.size.x*(k + 1)/4.0, plate_box.size.y - 4.0*u*on), Color(Look.BASALT, 0.7), 2.0*u)
			2:
				var tube := Rect2(at - Vector2(15, 32)*u*on, Vector2(30, 64)*u*on)
				plate(tube, Color("c98a5a"), 14.0)
				plate(Rect2(tube.position + tube.size*Vector2(0.2, 0.08), tube.size*Vector2(0.18, 0.84)), Color(1, 1, 1, 0.22), 6.0)
	say(Vector2((206.0*u + size.x - 40.0*u)*0.5, size.y - 4.0*u), "Now", 15, GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)

# ---- who does it ------------------------------------------------------------------------

func _work() -> void:
	var u := unit
	var half := size.x*0.5 - 8.0*u
	for side in 2:
		var after := side == 1
		var box := Rect2(side*(half + 16.0*u), 0, half, size.y - 24.0*u)
		var tone := GOLD if after else OLD
		plate(box, Color(Look.INK, 0.06 if after else 0.03))
		var a := Vector2(box.position.x + 30.0*u, box.end.y - 26.0*u)
		var b := Vector2(box.end.x - 30.0*u, box.end.y - 26.0*u)
		rock(a, 17.0*u, STONE)
		plate(Rect2(b - Vector2(18, 14)*u, Vector2(36, 28)*u), Color(tone, 0.35), 4.0)
		var t := fposmod(time*(0.42 if after else 0.20), 1.0)
		var out := t < 0.5
		var along := smoothstep(0.0, 1.0, t*2.0 if out else 2.0 - t*2.0)
		var at := a.lerp(b, 0.14 + 0.70*along) - Vector2(0, 26.0*u)
		var probe_at := at if not after else Vector2(box.get_center().x, box.position.y + 24.0*u)
		_probe(probe_at, OLD.lightened(0.2) if not after else Look.INK)
		if after:
			_bot(at, GOLD)
		if out:
			draw_circle(at - Vector2(0, 16.0*u), 6.0*u, STONE.lightened(0.15), true, -1.0, true)
		say(Vector2(box.get_center().x, size.y - 4.0*u), "Now: it does" if after else "Before: you did", 15, tone, after, HORIZONTAL_ALIGNMENT_CENTER)
		if after:
			say(probe_at + Vector2(0, 32.0*u), "you are free", 13, Look.INK, false, HORIZONTAL_ALIGNMENT_CENTER)

func _probe(at: Vector2, color: Color) -> void:
	var u := unit
	plate(Rect2(at - Vector2(18, 9)*u, Vector2(36, 18)*u), color, 9.0)
	plate(Rect2(at + Vector2(-15, 11)*u, Vector2(30, 6)*u), color.darkened(0.3), 3.0)
	draw_circle(at + Vector2(14, 0)*u, 5.0*u, Look.ICE, true, -1.0, true)

func _bot(at: Vector2, color: Color) -> void:
	var u := unit
	plate(Rect2(at - Vector2(13, 6)*u, Vector2(26, 12)*u), color, 3.0)
	for x: float in [-8.0, 0.0, 8.0]:
		draw_circle(at + Vector2(x, 9)*u, 4.0*u, color.darkened(0.35), true, -1.0, true)

# ---- over, and away ------------------------------------------------------------------------

func _halves(old_word: String, new_word: String) -> Array[Rect2]:
	var u := unit
	var half := size.x*0.5 - 8.0*u
	var out: Array[Rect2] = []
	for side in 2:
		var box := Rect2(side*(half + 16.0*u), 0, half, size.y - 24.0*u)
		plate(box, Color(Look.INK, 0.06 if side == 1 else 0.03))
		say(Vector2(box.get_center().x, size.y - 4.0*u), new_word if side == 1 else old_word, 15, GOLD if side == 1 else OLD, side == 1, HORIZONTAL_ALIGNMENT_CENTER)
		out.append(box)
	return out

func _hop() -> void:
	var u := unit
	var boxes := _halves("Before: you stop", "Now: you jump")
	for side in 2:
		var box := boxes[side]
		var ground := box.end.y - 44.0*u
		var a := box.position.x + box.size.x*0.36
		var b := box.position.x + box.size.x*0.66
		# Two banks and the dark between them.
		for bank in [PackedVector2Array([Vector2(box.position.x, ground), Vector2(a, ground), Vector2(a - 7.0*u, box.end.y), Vector2(box.position.x, box.end.y)]), PackedVector2Array([Vector2(b, ground), Vector2(box.end.x, ground), Vector2(box.end.x, box.end.y), Vector2(b + 9.0*u, box.end.y)])]:
			draw_colored_polygon(bank, STONE.darkened(0.35))
		draw_line(Vector2(box.position.x, ground), Vector2(a, ground), STONE, 2.5*u, true)
		draw_line(Vector2(b, ground), Vector2(box.end.x, ground), STONE, 2.5*u, true)
		var t := fposmod(maxf(time - 0.3, 0.0)/2.8, 1.0)
		var from := box.position.x + 24.0*u
		var edge := a - 22.0*u
		if side == 0:
			var x := lerpf(from, edge, ease_out(t*2.2)) - 3.0*u*absf(sin(minf(t*6.0, PI)))
			_probe(Vector2(x, ground - 19.0*u), OLD.lightened(0.2))
			if t > 0.45:
				say(Vector2(edge + 8.0*u, ground - 44.0*u), "!", 26, Look.RED, true, HORIZONTAL_ALIGNMENT_CENTER)
			continue
		var x := lerpf(from, edge, ease_out(t/0.25))
		var up := 0.0
		if t > 0.25:
			var f := clampf((t - 0.25)/0.45, 0.0, 1.0)
			x = lerpf(edge, b + 26.0*u, f)
			up = 4.0*f*(1.0 - f)*48.0*u
			for i in 14:
				var q := i/13.0
				if q < f:
					draw_circle(Vector2(lerpf(edge, b + 26.0*u, q), ground - 19.0*u - 4.0*q*(1.0 - q)*48.0*u), 1.8*u, Color(GOLD, 0.6))
			if f < 0.55:
				_flame(Vector2(x, ground - 2.0*u - up), 26.0*u, 6.0*u)
		_probe(Vector2(x, ground - 19.0*u - up), GOLD)

func _flame(at: Vector2, long: float, wide: float) -> void:
	var flick := 1.0 + 0.18*sin(time*41.0)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-wide, 0), at + Vector2(wide, 0), at + Vector2(0, long*flick)]), Color(Look.ICE, 0.55))
	draw_colored_polygon(PackedVector2Array([at + Vector2(-wide*0.5, 0), at + Vector2(wide*0.5, 0), at + Vector2(0, long*0.6*flick)]), Color(1, 1, 1, 0.9))

func _lift() -> void:
	var u := unit
	var boxes := _halves("Before: one nozzle", "Now: two")
	for side in 2:
		var box := boxes[side]
		var ground := box.end.y - 14.0*u
		draw_line(Vector2(box.position.x, ground), Vector2(box.end.x, ground), STONE, 2.5*u, true)
		var t := fposmod(maxf(time - 0.3, 0.0)/3.2, 1.0)
		var up := pow(clampf((t - 0.15)/0.75, 0.0, 1.0), 2.0)*(box.size.y - 74.0*u) if side == 1 else 2.0*u*absf(sin(time*17.0))
		var at := Vector2(box.get_center().x, ground - 36.0*u - up)
		var tone := GOLD if side == 1 else OLD.lightened(0.2)
		for x: float in [-10.0, 10.0] if side == 1 else [0.0]:
			_flame(at + Vector2(x, 17)*u, 30.0*u, 6.0*u)
		plate(Rect2(at - Vector2(27, 14)*u, Vector2(54, 26)*u), tone, 12.0)
		draw_circle(at + Vector2(21, -1)*u, 7.0*u, Look.ICE, true, -1.0, true)
		draw_arc(at - Vector2(0, 14)*u, 22.0*u, PI, TAU, 24, tone.darkened(0.25), 3.0*u, true)
