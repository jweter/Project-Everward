extends RefCounted
## Graphics pass 2, slice 2: surface detail for the wreck's hull, from the
## probe material language in LOOK_DEVELOPMENT (canon sheet 07): machined
## dark alloy and bead-blasted panels with seams and fasteners, a fine weave
## on composite, worn bronze and steel. Presentation only: base colours,
## metalness and every mesh stay as authored; only per-surface overrides are
## added, so materials the port arm shares with the hull are untouched.
## Textures are generated once with native Image calls (no per-pixel script)
## and projected in object space, so they ride along when the wreck drives.

const SEED := 0x5EA7
## GLB material name -> detail family. Anything not listed (optics, harness
## insulation, installed hardware) keeps its authored material.
const FAMILIES := {
	"PreviewPBR_Wreck_machined_alloy":"panel",
	"machined_alloy":"panel",
	"BatteryDarkAlloy":"panel",
	"PreviewPBR_Wreck_composite":"weave",
	"composite":"weave",
	"BatteryBronzeRail":"worn",
	"PreviewPBR_Wreck_bronze_accent":"worn",
	"PreviewPBR_Wreck_steel_joint":"worn",
	"HarnessOxideInsulation":"weave",
	"HarnessDarkInsulation":"weave",
}
## The port arm belongs to another workstream (native_arm_visual / drill).
const SKIP_PREFIX := "arm_"
## Metres covered by one texture tile.
const TILE := {"panel":1.7, "weave":0.3, "worn":0.6, "machine":0.42}

static var _cache := {}

static func texture_size(preset: Dictionary) -> int:
	return int(preset.get("hull_texture", 256))

## Returns how many mesh surfaces received a detailed override.
static func apply(wreck: Node, preset: Dictionary) -> int:
	var size := texture_size(preset)
	var changed := 0
	for node in wreck.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		if mesh_node.mesh == null or String(mesh_node.name).begins_with(SKIP_PREFIX):
			continue
		for i in range(mesh_node.mesh.get_surface_count()):
			var base := mesh_node.mesh.surface_get_material(i) as StandardMaterial3D
			if base == null or not FAMILIES.has(base.resource_name):
				continue
			mesh_node.set_surface_override_material(i, detailed(base, FAMILIES[base.resource_name], size))
			changed += 1
	return changed

static func detailed(base: StandardMaterial3D, family: String, size: int) -> StandardMaterial3D:
	var m := base.duplicate() as StandardMaterial3D
	m.resource_name = base.resource_name + "_detail"
	var maps: Dictionary = maps_for(family, size)
	m.albedo_texture = maps["albedo"]
	m.roughness_texture = maps["roughness"]
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	# Keep the authored mean roughness: the map averages ~0.85, so lift the factor.
	m.roughness = clampf(base.roughness/0.85, 0.0, 1.0)
	m.normal_enabled = true
	m.normal_texture = maps["normal"]
	m.normal_scale = 0.8 if family in ["panel", "machine"] else 0.5
	m.uv1_triplanar = true
	m.uv1_triplanar_sharpness = 4.0
	m.uv1_scale = Vector3.ONE/float(TILE[family])
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

static func maps_for(family: String, size: int) -> Dictionary:
	var key := "%s_%d" % [family, size]
	if not _cache.has(key):
		_cache[key] = _build(family, size)
	return _cache[key]

static func _noise_image(size: int, seed_value: int, frequency: float, octaves: int) -> Image:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = frequency
	noise.fractal_octaves = octaves
	var img := noise.get_seamless_image(size, size)
	img.convert(Image.FORMAT_RGBA8)
	return img

static func _texture(img: Image) -> ImageTexture:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func _build(family: String, size: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + family.hash()
	var albedo := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var height := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var px := float(size)/1024.0
	match family:
		"panel", "machine":
			albedo.fill(Color(0.93, 0.93, 0.93))
			height.fill(Color(0.6, 0.6, 0.6))
			_panels(albedo, height, Rect2i(0, 0, size, size), rng, 0, maxi(1, roundi(3.0*px)))
		"weave":
			albedo.fill(Color(0.9, 0.9, 0.9))
			height.fill(Color(0.5, 0.5, 0.5))
			var cell := maxi(4, size/16)
			for y in range(0, size, cell):
				for x in range(0, size, cell):
					var over := ((x/cell) + (y/cell)) % 2 == 0
					var tow := Rect2i(x, y + cell/6, cell, cell*2/3) if over else Rect2i(x + cell/6, y, cell*2/3, cell)
					height.fill_rect(tow, Color(0.72, 0.72, 0.72))
					albedo.fill_rect(tow, Color(0.97, 0.97, 0.97) if over else Color(0.86, 0.86, 0.86))
		_:
			albedo.fill(Color(0.95, 0.95, 0.95))
			height.fill(Color(0.5, 0.5, 0.5))
			# Scuffs and edge-worn flats: a few lighter, smoother patches.
			for i in range(18):
				var w := rng.randi_range(size/24, size/6)
				var h := rng.randi_range(2, maxi(3, size/40))
				var r := Rect2i(rng.randi_range(0, size - w), rng.randi_range(0, size - h), w, h)
				albedo.fill_rect(r, Color(1.05, 1.05, 1.05).clamp())
				height.fill_rect(r, Color(0.46, 0.46, 0.46))
	# Bead-blast grain and handling grime in the roughness channel.
	var rough: Image
	if family in ["panel", "machine"]:
		# Broad handled patches with finer wear inside them. One size of blotch alone reads as speckle in the sun.
		rough = _noise_image(size, SEED + family.hash() + 1, 0.008*1024.0/size, 6)
		rough.adjust_bcs(1.25, 0.24, 1.0)
	else:
		rough = _noise_image(size, SEED + family.hash() + 1, 0.06 if family != "weave" else 0.15, 4)
		rough.adjust_bcs(1.25, 0.35, 1.0)
	var normal := height.duplicate() as Image
	normal.bump_map_to_normal_map(3.0 if family in ["panel", "machine"] else 1.5)
	return {"albedo":_texture(albedo), "roughness":_texture(rough), "normal":_texture(normal)}

# Recursive panel layout: split into plates, each with a slightly different
# tone, recessed seams and corner fasteners.
static func _panels(albedo: Image, height: Image, area: Rect2i, rng: RandomNumberGenerator, depth: int, seam: int) -> void:
	var size := albedo.get_width()
	if depth < 4 and (area.size.x > size/5 or area.size.y > size/4) and (depth < 1 or rng.randf() < 0.75):
		var vertical := area.size.x >= area.size.y
		var cut := rng.randf_range(0.35, 0.65)
		if vertical:
			var w := int(area.size.x*cut)
			_panels(albedo, height, Rect2i(area.position, Vector2i(w, area.size.y)), rng, depth + 1, seam)
			_panels(albedo, height, Rect2i(area.position + Vector2i(w, 0), Vector2i(area.size.x - w, area.size.y)), rng, depth + 1, seam)
		else:
			var h := int(area.size.y*cut)
			_panels(albedo, height, Rect2i(area.position, Vector2i(area.size.x, h)), rng, depth + 1, seam)
			_panels(albedo, height, Rect2i(area.position + Vector2i(0, h), Vector2i(area.size.x, area.size.y - h)), rng, depth + 1, seam)
		return
	var tone := rng.randf_range(0.92, 1.0)
	var inner := area.grow(-seam)
	if inner.size.x <= 0 or inner.size.y <= 0:
		return
	albedo.fill_rect(inner, Color(tone, tone, tone))
	# Seams are the gaps left between plates: dark and recessed.
	albedo.fill_rect(Rect2i(area.position, Vector2i(area.size.x, seam)), Color(0.3, 0.3, 0.3))
	albedo.fill_rect(Rect2i(area.position, Vector2i(seam, area.size.y)), Color(0.3, 0.3, 0.3))
	height.fill_rect(Rect2i(area.position, Vector2i(area.size.x, seam)), Color(0.2, 0.2, 0.2))
	height.fill_rect(Rect2i(area.position, Vector2i(seam, area.size.y)), Color(0.2, 0.2, 0.2))
	# Fasteners just inside each plate corner.
	var bolt := maxi(2, seam*2)
	var inset := seam*4
	for corner in [inner.position, Vector2i(inner.end.x - inset - bolt, inner.position.y), Vector2i(inner.position.x, inner.end.y - inset - bolt), inner.end - Vector2i(inset + bolt, inset + bolt)]:
		var c: Vector2i = corner
		var r := Rect2i(c + Vector2i(inset/2, inset/2), Vector2i(bolt, bolt))
		if inner.encloses(r):
			height.fill_rect(r, Color(0.85, 0.85, 0.85))
			albedo.fill_rect(r, Color(0.7, 0.7, 0.7))
