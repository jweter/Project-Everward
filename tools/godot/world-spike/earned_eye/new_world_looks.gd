extends RefCounted
## The colours of a world made by rules (docs/NEW_WORLDS_MK1.md): what its kind is made of, leaned one
## way or the other by its own two numbers, so that no two of a kind look alike.
## world: get_new_world(). Everything here is only for the eye.

const Star := preload("res://earned_eye/star_shaders.gd")

static func _lean(c: Color, hue: float, tone: float, far := 0.035) -> Vector3:
	var out := Color.from_hsv(fposmod(c.h + (hue - 0.5)*far*2.0, 1.0), clampf(c.s*lerpf(0.75, 1.25, tone), 0.0, 1.0), c.v)
	return Vector3(out.r, out.g, out.b)

const KINDS := {
	"ember":{"dust":[Color(0.30, 0.25, 0.23), Color(0.17, 0.155, 0.15)], "rock":[Color(0.42, 0.36, 0.33), Color(0.24, 0.20, 0.19)], "crack":Color(0.05, 0.03, 0.025), "glow":5.0, "gloss":0.35,
		"globe":[Color(0.17, 0.145, 0.13), Color(0.085, 0.078, 0.078), Color(0.23, 0.16, 0.12)], "pits":0.55, "lines":1.0, "line":Color(0.25, 0.06, 0.02)},
	"salt":{"dust":[Color(1.75, 1.66, 1.50), Color(1.50, 1.28, 1.04)], "rock":[Color(1.25, 0.86, 0.54), Color(0.88, 0.50, 0.30)], "plates":1.0, "seam":Color(1.95, 1.92, 1.85),
		"globe":[Color(0.58, 0.50, 0.40), Color(0.40, 0.27, 0.18), Color(0.70, 0.66, 0.59)], "pits":0.10, "sky":[Color(0.30, 0.34, 0.36), Color(0.82, 0.69, 0.50), Color(1.0, 0.45, 0.15)], "cloud":Color(1.0, 0.93, 0.80)},
	"sleeper":{"dust":[Color(0.92, 0.80, 0.66), Color(0.58, 0.53, 0.50)], "rock":[Color(0.72, 0.64, 0.58), Color(0.44, 0.41, 0.42)],
		"globe":[Color(0.27, 0.21, 0.155), Color(0.155, 0.135, 0.12), Color(0.34, 0.27, 0.20)], "sky":[Color(0.075, 0.225, 0.44), Color(0.46, 0.63, 0.72), Color(1.0, 0.42, 0.18)], "cloud":Color(1, 1, 1), "water":[Color(0.05, 0.22, 0.25), Color(0.006, 0.045, 0.085)]},
	"rust":{"dust":[Color(1.42, 0.72, 0.38), Color(1.05, 0.47, 0.25)], "rock":[Color(1.02, 0.56, 0.36), Color(0.56, 0.30, 0.23)],
		"globe":[Color(0.46, 0.215, 0.105), Color(0.24, 0.115, 0.07), Color(0.55, 0.32, 0.18)], "pits":0.35, "sky":[Color(0.34, 0.235, 0.17), Color(0.76, 0.53, 0.35), Color(0.32, 0.52, 0.85)], "cloud":Color(0.90, 0.88, 0.90)},
	"ice":{"dust":[Color(1.72, 1.84, 1.98), Color(1.38, 1.54, 1.76)], "rock":[Color(1.30, 1.52, 1.78), Color(0.82, 1.02, 1.30)], "crack":Color(0.36, 0.17, 0.09), "plates":0.55, "seam":Color(0.85, 1.15, 1.50), "gloss":0.6,
		"globe":[Color(0.66, 0.70, 0.74), Color(0.50, 0.57, 0.65), Color(0.78, 0.79, 0.79)], "pits":0.16, "lines":1.0, "line":Color(0.34, 0.17, 0.10)},
	"haze":{"dust":[Color(0.72, 0.46, 0.24), Color(0.44, 0.29, 0.17)], "rock":[Color(0.98, 0.80, 0.58), Color(0.56, 0.42, 0.30)],
		"globe":[Color(0.35, 0.22, 0.10), Color(0.17, 0.11, 0.065), Color(0.44, 0.30, 0.16)], "sky":[Color(0.40, 0.225, 0.065), Color(0.74, 0.46, 0.17), Color(1.0, 0.45, 0.12)], "cloud":Color(0.95, 0.74, 0.46), "water":[Color(0.10, 0.060, 0.022), Color(0.020, 0.013, 0.007)]}}

static func vec(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)

static func of(world: Dictionary) -> Dictionary:
	var k: Dictionary = KINDS[world["kind"]]
	var hue := float(world["hue"])
	var tone := float(world["tone"])
	var out := {"glow":k.get("glow", 0.0), "gloss":k.get("gloss", 0.0), "plates":k.get("plates", 0.0), "pits":k.get("pits", 0.0), "lines":k.get("lines", 0.0)}
	for one in [["dust_a", "dust", 0], ["dust_b", "dust", 1], ["rock_a", "rock", 0], ["rock_b", "rock", 1], ["land_a", "globe", 0], ["land_b", "globe", 1], ["land_c", "globe", 2]]:
		# What is brighter than white here only means: brighter than the picture of the stone it is laid on.
		var c: Color = k[one[1]][one[2]]
		var bright := maxf(1.0, maxf(c.r, maxf(c.g, c.b)))
		out[one[0]] = _lean(Color(c.r/bright, c.g/bright, c.b/bright), hue, tone)*bright
	out["crack_c"] = vec(k.get("crack", Color.BLACK))
	out["seam_c"] = vec(k.get("seam", Color.WHITE))
	out["line_c"] = vec(k.get("line", Color.BLACK))
	out["cloud_c"] = vec(k.get("cloud", Color.WHITE))
	var sky: Array = k.get("sky", [Color.BLACK, Color.BLACK, Color(1, 0.8, 0.6)])
	out["zenith"] = _lean(sky[0], 1.0 - hue, tone, 0.045)
	out["low"] = _lean(sky[1], 1.0 - hue, tone, 0.030)
	out["dusk_c"] = vec(sky[2])
	# A world that thaws: its dust lies still and wet, and its sky turns from sand to blue.
	var thaw := float(world.get("thaw", 0.0))
	if thaw > 0.0:
		var clear: Array = KINDS["sleeper"]["sky"]
		var blue := smoothstep(0.0, 0.60, thaw)      # wet dust falls out of the air long before the last ice is gone
		out["zenith"] = (out["zenith"] as Vector3).lerp(vec(clear[0]), blue)
		out["low"] = (out["low"] as Vector3).lerp(vec(clear[1]), 0.80*blue)
		out["dusk_c"] = (out["dusk_c"] as Vector3).lerp(vec(clear[2]), blue)
		for one in ["dust_a", "dust_b"]:
			out[one] = (out[one] as Vector3)*lerpf(1.0, 0.68, thaw)
		for one in ["land_a", "land_b", "land_c"]:
			out[one] = (out[one] as Vector3)*lerpf(1.0, 0.80, thaw)
	var bar := float(world.get("air_bar", 0.0))
	out["thick"] = 0.0 if not world["has_air"] else clampf(0.42 + 0.30*log(1.0 + 9.0*bar), 0.42, 1.0)
	out["veil"] = 1.0 if world["kind"] == "haze" else 0.25 if world["kind"] == "salt" else 0.0
	var water: Array = k.get("water", [Color(0.05, 0.25, 0.25), Color(0.01, 0.05, 0.08)])
	out["shallow"] = _lean(water[0], hue, tone)
	out["abyss"] = _lean(water[1], hue, tone)
	out["great_a"] = _lean(Color(0.80, 0.64, 0.46), fposmod(hue*3.7, 1.0), tone, 0.28)
	out["great_b"] = _lean(Color(0.48, 0.34, 0.26), fposmod(hue*3.7, 1.0), tone, 0.28)
	return out

## Half the sun's width seen from there, in radians. Drawn a little larger than it is, as everywhere in the game.
static func sun_r(world: Dictionary) -> float:
	return clampf(0.0075/float(world["orbit_au"]), 0.0026, 0.030)*float(world.get("sun", {}).get("wide", 1.0))

## The colour of its light beside that of our own sun.
static func sun_ink(world: Dictionary) -> Vector3:
	return Star.ink(float(world.get("sun", {}).get("heat_k", 5772.0)))

## As seen from the ground the great planet stands still: one side of this world always faces it.
static func great_way(world: Dictionary) -> Vector3:
	var up := deg_to_rad(float(world.get("parent_up", 30.0)))
	var way := deg_to_rad(float(world.get("parent_way", 0.0)))
	return Vector3(cos(up)*sin(way), sin(up), -cos(up)*cos(way))

static func great_r(world: Dictionary) -> float:
	return sin(deg_to_rad(float(world.get("parent_deg", 0.0))*0.5)) if int(world["parent"]) > 0 else 0.0

static func moons(world: Dictionary, t: float) -> Array:
	var out := []
	for i in range(3):
		if i >= int(world.get("moons", 0)):
			out.append(Vector4.ZERO)
			continue
		var own := fposmod(float(world["hue"])*(3.1 + i*2.7) + i*0.37, 1.0)
		var a := TAU*(own + t/(2600.0*(1.0 + i*1.7)))
		var way := Vector3(sin(a), cos(a)*0.86, -0.25 + 0.5*own).normalized()
		out.append(Vector4(way.x, way.y, way.z, lerpf(0.010, 0.026, fposmod(own*7.0, 1.0))))
	return out
