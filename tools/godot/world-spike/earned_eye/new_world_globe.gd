extends "res://earned_eye/living_globe.gd"
## A world made by rules, seen from the ship (docs/NEW_WORLDS_MK1.md): a point of light on the way,
## a globe with its own colours from the orbit, and the fall of the lander toward its place.
const New := preload("res://earned_eye/new_world_shaders.gd")
const Looks := preload("res://earned_eye/new_world_looks.gd")
const Ring := preload("res://earned_eye/swarm_ring.gd")
const GreatShip := preload("res://earned_eye/new_world_ship.gd")

var world: Dictionary
var looks: Dictionary
var ring := Ring.new()                   # of the swarm (docs/SWARM_MK1.md)
var ship := GreatShip.new()              # the one the player travels in (docs/GREAT_SHIPS_MK1.md)
var chart := ""                          # the map that is on the globe

func begin(quality: String) -> void:
	mount(null, quality)
	name = "NewGlobe"
	var lumps: Variant = space.get_shader_parameter("noise")
	paint = Shaders.material(New.GLOBE)
	ball.material_override = paint
	air = Shaders.material(New.RIM)
	rim.material_override = air
	space = Shaders.material(New.SPACE)
	space.set_shader_parameter("noise", lumps)
	environment.sky.sky_material = space
	add_child(ring)
	add_child(ship)

## The map a swarm has drawn lies over the ground, 48 squares round and 24 from end to end.
func lay_chart(which: String, cells: PackedByteArray) -> void:
	if which == chart:
		return
	chart = which
	paint.set_shader_parameter("charted", 0.0 if cells.is_empty() else 1.0)
	if not cells.is_empty():
		paint.set_shader_parameter("chart", ImageTexture.create_from_image(Image.create_from_data(48, 24, false, Image.FORMAT_R8, cells)))

## Nobody knows its seas before somebody was there; from far off it is only a dot of its own colour.
func dress(here: Dictionary) -> void:
	world = here
	looks = Looks.of(here)
	var known: bool = int(here["visits"]) > 0
	for key in ["land_a", "land_b", "land_c", "line_c", "pits", "lines", "glow"]:
		paint.set_shader_parameter(key, looks[key])
	paint.set_shader_parameter("own", float(int(here.get("seed", 0)) % 977)/9.77)
	paint.set_shader_parameter("sea", float(here.get("sea_share", 0.0)) if here["kind"] != "haze" else 0.0)
	paint.set_shader_parameter("sea_c", looks["abyss"])
	var thick: float = looks["thick"]
	paint.set_shader_parameter("air", 0.0 if thick <= 0.0 else thick*0.9)
	paint.set_shader_parameter("air_c", looks["low"])
	paint.set_shader_parameter("veil", {"haze":0.80, "salt":0.34}.get(here["kind"], 0.0))
	paint.set_shader_parameter("cloud", {"sleeper":0.75, "salt":0.45, "rust":0.12 + 0.55*float(here.get("thaw", 0.0))}.get(here["kind"], 0.0))
	paint.set_shader_parameter("caps", clampf(0.72 + float(here.get("mean_c", 0.0))*0.014, 0.66 if here["kind"] == "rust" else 0.42, 1.3) if known and here["kind"] in ["sleeper", "rust"] else 2.0)
	air.set_shader_parameter("air", thick*0.9)
	air.set_shader_parameter("air_c", looks["low"])
	rim.visible = thick > 0.0
	var c: Vector3 = (looks["land_a"] as Vector3).lerp(looks["low"], 0.5*thick)
	spark.material_override.set_shader_parameter("tint", c/maxf(0.01, maxf(c.x, maxf(c.y, c.z))))
	space.set_shader_parameter("sun_r", Looks.sun_r(here))
	space.set_shader_parameter("sun_ink", Looks.sun_ink(here))
	paint.set_shader_parameter("sun_ink", Looks.sun_ink(here))
	space.set_shader_parameter("great_r", Looks.great_r(here)*0.8)
	space.set_shader_parameter("ringed", int(here["parent"]) == 2)
	space.set_shader_parameter("great_a", looks["great_a"])
	space.set_shader_parameter("great_b", looks["great_b"])

## Where one of its places is now, seen from its middle.
func place_of(sky: Dictionary, site: int) -> Vector3:
	var q: Dictionary = world["sites"][site]
	return spot(deg_to_rad(float(q["lat_deg"])), (float(sky["turn"]) + float(q["lon"]) - 0.5)*TAU)

func show_world(sky: Dictionary, eye: Camera3D, away: float, fall: float, sway: Vector2, site: int, t: float) -> void:
	camera = eye
	var sun := spot(float(sky.get("sun_lat", 0.0)), 0.0)
	paint.set_shader_parameter("sun", sun)
	paint.set_shader_parameter("turned", float(sky.get("turn", 0.0))*TAU)
	paint.set_shader_parameter("clock", fposmod(t, 72000.0))
	air.set_shader_parameter("sun", sun)
	# What the player grew can be seen from here: a stain round the place, drawn larger than it is.
	var bloomed := Vector3.ZERO
	for k in range(world.get("sites", []).size()):
		var tide := float(world["sites"][k].get("sea_green", 0.0))
		bloomed[k] = 0.0 if tide < 0.01 else 0.06 + 0.20*sqrt(tide)
		var green := float(world["sites"][k].get("green", 0.0))
		var p := place_of(sky, k).normalized()
		paint.set_shader_parameter("grown_%d" % k, Vector4(p.x, p.y, p.z, 0.0 if green < 0.004 else 0.035 + 0.16*sqrt(green)))
	paint.set_shader_parameter("bloomed", bloomed)
	space.set_shader_parameter("sun", sun)
	space.set_shader_parameter("moon_at", Looks.moons(world, t))
	var at := spot(0.34 + 0.45*sway.y, 0.62 + sway.x)*off(away)
	# Behind it and to one side, where it is in the picture when the ship arrives.
	space.set_shader_parameter("great_at", (-spot(0.34, 0.62)).rotated(Vector3.UP, 0.40).rotated(Vector3.RIGHT, 0.06).normalized())
	var look := Vector3.ZERO
	if fall > 0.0:
		var f := smoothstep(0.0, 1.0, fall)
		var place := place_of(sky, site)
		var over := place.rotated(place.cross(Vector3.UP).normalized(), 0.16)*lerpf(ORBIT, 1.045, pow(f, 0.45))
		at = at.slerp(over, smoothstep(0.0, 0.25, fall))
		look = Vector3.ZERO.lerp(place*0.995, smoothstep(0.05, 0.4, fall))
	var far := at.length()
	spark.visible = far > 24.0
	spark.scale = Vector3.ONE*far*0.16*tan(deg_to_rad(eye.fov)*0.5)*2.0
	spark.material_override.set_shader_parameter("amount", smoothstep(24.0, 160.0, far))
	eye.near = 0.002 if fall > 0.0 else 0.05
	eye.far = 6000.0
	eye.look_at_from_position(at, look, Vector3.UP)
	eye.rotate_object_local(Vector3.FORWARD, deg_to_rad(float(world.get("tilt_deg", 0.0)))*0.6*(1.0 - smoothstep(0.0, 0.3, fall)))

func show_ship(carrier: Dictionary, sky: Dictionary, left: float, shown: bool, t: float) -> void:
	var c: Vector3 = (looks["land_a"] as Vector3).lerp(looks["low"], 0.5*float(looks["thick"]))
	ship.follow(carrier, camera, spot(float(sky.get("sun_lat", 0.0)), 0.0), Color(c.x, c.y, c.z), left, shown, t)
