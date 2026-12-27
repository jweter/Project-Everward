extends RefCounted
## The baked landform, ground and rock surfaces (made by ../bake/bake.py).
## Presentation only: colours and relief are artistic, never evidence about
## composition, and nothing here is native collision.
const FOLDER := "res://earned_eye/"
static var _textures := {}
static var _land := {}
static var _rocks := {}
## Halved by the low preset.
static var shrink := 0

static func _bytes(name: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(FOLDER + name + ".surf")

static func texture(name: String) -> ImageTexture:
	if not _textures.has(name):
		var image := Image.new()
		if image.load_webp_from_buffer(_bytes(name)) != OK:
			push_error("Missing baked surface: " + name)
			image = Image.create(4, 4, false, Image.FORMAT_RGBA8)
			image.fill(Color(0.5, 0.5, 0.9, 1.0))
		if shrink > 0 and name != "land_mask":
			image.resize(image.get_width() >> shrink, image.get_height() >> shrink, Image.INTERPOLATE_BILINEAR)
		image.generate_mipmaps()
		_textures[name] = ImageTexture.create_from_image(image)
	return _textures[name]

## {size, cell, center: Vector2(x, z), low, span, data, texture}: a square of
## 16-bit heights in metres above the basin floor.
static func land() -> Dictionary:
	if _land.is_empty():
		var raw := _bytes("land")
		var size := raw.decode_u32(0)
		var data := raw.slice(24).decompress(size*size*2, FileAccess.COMPRESSION_DEFLATE)
		_land = {"size":size, "cell":raw.decode_float(4), "center":Vector2(raw.decode_float(8), raw.decode_float(12)),
			"low":raw.decode_float(16), "span":raw.decode_float(20) - raw.decode_float(16), "data":data,
			"texture":ImageTexture.create_from_image(Image.create_from_data(size, size, false, Image.FORMAT_R16, data))}
	return _land

static func land_height(x: float, z: float) -> float:
	var l := land()
	var size: int = l["size"]
	var data: PackedByteArray = l["data"]
	var u := clampf((x - l["center"].x)/l["cell"] + size*0.5, 0.0, size - 1.001)
	var v := clampf((z - l["center"].y)/l["cell"] + size*0.5, 0.0, size - 1.001)
	var i := (int(v)*size + int(u))*2
	var fu := u - floorf(u)
	var fv := v - floorf(v)
	var top := lerpf(data.decode_u16(i), data.decode_u16(i + 2), fu)
	var bottom := lerpf(data.decode_u16(i + size*2), data.decode_u16(i + size*2 + 2), fu)
	return ledge(l["low"] + lerpf(top, bottom, fv)/65535.0*l["span"], x, z)

## Hard beds weather out of the ranges as cliffs with a bench at their foot; soft
## ones slump. Height in, height out; ground_material.gd does the same per pixel.
static func ledge(h: float, x: float, z: float) -> float:
	var k := smoothstep(9.0, 24.0, h)
	if k <= 0.0:
		return h
	# Broken and uneven, or the beds draw zigzags across every gully.
	var dip := 3.0*sin(x*0.043 + 1.7*sin(z*0.031)) + 2.2*sin(z*0.057 + x*0.019) + 1.5*sin(x*0.17 + 2.1*sin(z*0.13)) + 1.1*sin(z*0.23 + 1.9*sin(x*0.19))
	var out := h
	for bed: Vector2 in [Vector2(17.0, 0.50), Vector2(6.5, 0.16)]:
		var f := fposmod((h + dip)/bed.x, 1.0)
		out += (smoothstep(0.5, 1.0, f) - f)*bed.y*bed.x*k
	return out

const KINDS := 8
## A fractured rock whose furthest point is at 1 m. detail 0-3: 128 to 8,192
## faces, with the coarser cuts built in as distance levels.
## The same stones with a quarter of the coarsest faces, for pebbles seen from a few metres off.
static func pebble(kind: int) -> ArrayMesh:
	var key := "pebble%d" % kind
	if _rocks.has(key):
		return _rocks[key]
	var source: PackedVector3Array = rock(kind, 0).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var points := PackedVector3Array()
	var known := {}
	var corner := func(way: Vector3) -> int:
		if known.has(way):
			return known[way]
		var best := source[0]
		for q in source:
			if q.normalized().dot(way.normalized()) > best.normalized().dot(way.normalized()):
				best = q
		points.append(best)
		known[way] = points.size() - 1
		return points.size() - 1
	var list := PackedInt32Array()
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var a := Vector3(sx, 0, 0)
				var b := Vector3(0, sy, 0)
				var c := Vector3(0, 0, sz)
				for face in [[a, a + b, a + c], [b, b + c, a + b], [c, a + c, b + c], [a + b, b + c, a + c]]:
					var f := [corner.call(face[0]), corner.call(face[1]), corner.call(face[2])]
					list.append_array(PackedInt32Array([f[0], f[2], f[1]] if sx*sy*sz > 0.0 else f))
	var normals := PackedVector3Array()
	normals.resize(points.size())
	for i in range(0, list.size(), 3):
		var n := (points[list[i + 2]] - points[list[i]]).cross(points[list[i + 1]] - points[list[i]])
		for k in range(3):
			normals[list[i + k]] += n
	for i in range(normals.size()):
		normals[i] = normals[i].normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = list
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_rocks[key] = mesh
	return mesh

static func rock(kind: int, detail: int) -> ArrayMesh:
	var key := kind*4 + detail
	if _rocks.has(key):
		return _rocks[key]
	if not _rocks.has("raw"):
		var file := _bytes("boulders")
		_rocks["raw"] = file.slice(4).decompress(file.decode_u32(0), FileAccess.COMPRESSION_DEFLATE)
	var raw: PackedByteArray = _rocks["raw"]
	var total := raw.decode_u32(4)
	var levels := raw.decode_u32(8)
	var at := 12
	var faces: Array[PackedInt32Array] = []
	for level in range(levels):
		var count := raw.decode_u32(at)*3
		at += 4
		if level <= detail:
			var list := PackedInt32Array()
			list.resize(count)
			for i in range(0, count, 3):
				# Godot's front faces wind clockwise.
				list[i] = raw.decode_u16(at + i*2)
				list[i + 1] = raw.decode_u16(at + i*2 + 4)
				list[i + 2] = raw.decode_u16(at + i*2 + 2)
			faces.append(list)
		at += count*2
	at += (kind % KINDS)*total*6
	var used: int = {0:66, 1:258, 2:1026, 3:4098}[detail]
	var points := PackedVector3Array()
	points.resize(used)
	for i in range(used):
		points[i] = Vector3(raw.decode_u16(at + i*6), raw.decode_u16(at + i*6 + 2), raw.decode_u16(at + i*6 + 4))/32767.5 - Vector3.ONE
	var normals := PackedVector3Array()
	normals.resize(used)
	var fine := faces[detail]
	for i in range(0, fine.size(), 3):
		var a := points[fine[i]]
		var n := (points[fine[i + 2]] - a).cross(points[fine[i + 1]] - a)
		for k in range(3):
			normals[fine[i + k]] += n
	for i in range(used):
		normals[i] = normals[i].normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = fine
	var lods := {}
	for level in range(detail):
		lods[0.55/float(1 << level)] = faces[level]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
	_rocks[key] = mesh
	return mesh
