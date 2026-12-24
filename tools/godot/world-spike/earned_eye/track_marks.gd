extends Node3D
## The prints a pair of belts leaves in the dust: short decals laid end to end
## along the ground each belt has covered, the oldest taken up first. Drawn on
## the land alone, never on rocks or hulls. Presentation only and not saved: a
## loaded game starts on clean ground.
const LAND_LAYER := 1 << 10
const LUGS := 8          # lug prints in one piece

var belts: Array[float] = []    # belt centres, across the hull
var width := 0.25
var piece := 0.6                # metres of ground one decal covers
var limit := 160                # pieces kept
var laid: Array[Decal] = []
var next := 0
var press: Callable            # (from, to, half width): stones under a belt go down
var release: Callable          # ... and come back with clean ground
var last: Array = []            # where each belt's newest print ends, null when off the ground

func setup(centres: Array[float], belt_width: float, lug_pitch: float, most: int) -> void:
	name = "TrackMarks"
	top_level = true
	belts = centres
	width = belt_width
	piece = lug_pitch*LUGS
	limit = most
	last.resize(belts.size())

## place: the vehicle's ground point and turn. Off the dust (rock, flight) nothing is printed.
func follow(place: Transform3D, on_dust: bool) -> void:
	for b in range(belts.size()):
		var at := place*Vector3(belts[b], 0, 0)
		if not on_dust:
			last[b] = null
			continue
		if last[b] != null and at.distance_to(last[b]) > 2.5:
			# Not driven: another save, or a skip. These prints belong to somewhere else.
			clear()
		if last[b] == null:
			last[b] = at
			continue
		var from: Vector3 = last[b]
		while from.distance_to(at) >= piece:
			var to := from + (at - from).normalized()*piece
			_print(from, to, place.basis.y)
			from = to
		last[b] = from

func clear() -> void:
	for mark in laid:
		mark.queue_free()
	laid.clear()
	next = 0
	last.fill(null)
	if release.is_valid():
		release.call()

## Prints a whole stretch at once, for a road already worn.
func wear(path: PackedVector2Array, floor_y: float) -> void:
	for k in range(path.size() - 1):
		var way := path[k + 1] - path[k]
		if way.length() < piece:
			continue
		var ahead := Vector3(way.x, 0, way.y).normalized()
		for x in belts:
			var from := Vector3(path[k].x, floor_y, path[k].y) + ahead.cross(Vector3.UP)*x
			for i in range(floori(way.length()/piece)):
				_print(from + ahead*piece*i, from + ahead*piece*(i + 1), Vector3.UP)

func _print(from: Vector3, to: Vector3, up: Vector3) -> void:
	var middle := (from + to)*0.5
	var ahead := (to - from).normalized()
	# A belt running in its own ruts does not dig them darker.
	for mark in laid:
		if mark.position.distance_squared_to(middle) < piece*piece*0.36 and absf(mark.basis.z.normalized().dot(ahead)) > 0.985 and absf((middle - mark.position).dot(mark.basis.x.normalized())) < width*0.2:
			return
	if press.is_valid():
		press.call(from, to, width*0.5)
	var decal: Decal
	if laid.size() < limit:
		decal = Decal.new()
		decal.size = Vector3(width*1.5, 0.5, piece)
		decal.texture_albedo = _sheet(0)
		decal.texture_normal = _sheet(1)
		decal.albedo_mix = 0.62
		decal.upper_fade = 0.02
		decal.lower_fade = 0.02
		decal.cull_mask = LAND_LAYER
		decal.distance_fade_enabled = true
		decal.distance_fade_begin = 26.0
		decal.distance_fade_length = 10.0
		add_child(decal)
		laid.append(decal)
	else:
		decal = laid[next]
		next = (next + 1) % limit
	# Firm ground takes a fainter print than loose dust.
	decal.modulate.a = 0.70 + 0.28*clampf(sin(middle.x*1.7 + 0.8*sin(middle.z*2.3)) + sin(middle.z*1.3 + middle.x*0.6), -1.0, 1.0)
	decal.transform = Transform3D(Basis.looking_at(ahead, up), middle)

static var _sheets: Array[Texture2D] = []
# 0 colour and cover, 1 slope. Across: a pressed bed with a low shoulder each
# side. Along: one groove a lug, broken where the dust fell back in.
static func _sheet(which: int) -> Texture2D:
	if _sheets.is_empty():
		var w := 96
		var l := 256
		var noise := FastNoiseLite.new()
		noise.seed = 0x7AC
		noise.frequency = 0.045
		noise.fractal_octaves = 3
		var crumbs: Image = noise.get_seamless_image(l, l)
		var height := PackedFloat32Array()
		height.resize(w*l)
		var colour := Image.create_empty(w, l, true, Image.FORMAT_RGBA8)
		for y in range(l):
			var turn := fposmod(float(y)/l*LUGS, 1.0)
			var groove := smoothstep(0.0, 0.12, turn)*(1.0 - smoothstep(0.24, 0.42, turn))
			for x in range(w):
				var u := absf((x + 0.5)/w*2.0 - 1.0)*1.5   # 1 at the belt's edge
				var rough := crumbs.get_pixel(x, y).r - 0.5
				var bed := 1.0 - smoothstep(0.90 + rough*0.16, 1.03 + rough*0.16, u)
				var shoulder := exp(-pow((u - 1.12)/0.10, 2.0))
				var cut := groove*bed*smoothstep(-0.28, 0.05, rough + 0.10)
				height[y*w + x] = 0.55*shoulder*(0.7 + rough) - 0.45*bed - 0.75*cut + rough*0.25
				var shade := 0.27 - 0.06*bed - 0.055*cut + 0.05*shoulder + rough*0.05
				var cover := clampf(bed*(0.74 + rough*0.9) + 0.55*shoulder*(0.7 + rough), 0.0, 0.95)*(1.0 - smoothstep(1.25, 1.48, u))
				colour.set_pixel(x, y, Color(shade*1.25, shade*0.95, shade*0.72, cover))
		var slope := Image.create_empty(w, l, true, Image.FORMAT_RGBA8)
		for y in range(l):
			for x in range(w):
				var dx := height[y*w + mini(x + 1, w - 1)] - height[y*w + maxi(x - 1, 0)]
				var dy := height[((y + 1) % l)*w + x] - height[posmod(y - 1, l)*w + x]
				var n := Vector3(-dx*2.2, dy*2.2, 1.0).normalized()
				slope.set_pixel(x, y, Color(n.x*0.5 + 0.5, n.y*0.5 + 0.5, n.z*0.5 + 0.5, 1.0))
		colour.generate_mipmaps()
		slope.generate_mipmaps()
		_sheets = [ImageTexture.create_from_image(colour), ImageTexture.create_from_image(slope)]
	return _sheets[which]
