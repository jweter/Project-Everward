extends Node3D
## The launch as the probe's own eye sees it (docs/DEPARTURE_MK1.md). The native
## core flies it and says how high, how far and how fast; this draws the world
## falling away: the high plain round the basin, its curve, and a black sky.
const Look := preload("res://earned_eye/interface_theme.gd")
const RADIUS := 90000.0        # crash_world_radius_m in ascent.hpp
const PLAIN_Y := 78.0          # the plain the basin is sunk into
const REACH := 42000.0
const RINGS := 110
const SPOKES := 288
const BASIN := Rect2(-352, -376, 744, 736)
const LAND := """shader_type spatial;
render_mode cull_disabled;
uniform float plain = 78.0;
uniform float world_r = 90000.0;
uniform vec4 basin = vec4(-352.0, -376.0, 392.0, 360.0);
uniform vec2 run = vec2(0.0); // how far the ground has gone by since the ship reached orbit
varying vec3 at;
varying float far;
float hash(vec2 p) { p = fract(p*vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y)*p.x); }
// Value noise with its slope.
vec3 noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f*f*(3.0 - 2.0*f); vec2 du = 6.0*f*(1.0 - f);
	float a = hash(i), b = hash(i + vec2(1.0, 0.0)), c = hash(i + vec2(0.0, 1.0)), d = hash(i + vec2(1.0, 1.0));
	return vec3(a + (b - a)*u.x + (c - a)*u.y + (a - b - c + d)*u.x*u.y,
		du*(vec2(b - a, c - a) + (a - b - c + d)*u.yx));
}
// Two octaves, each turned its own way, so the lattice never lines up into rows.
vec3 dust(vec2 p, float size, float turn) {
	mat2 a = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
	mat2 b = mat2(vec2(cos(turn + 1.1), sin(turn + 1.1)), vec2(-sin(turn + 1.1), cos(turn + 1.1)));
	vec3 one = noise(a*p/size), two = noise(b*p/(size*0.57) + 9.0);
	return vec3(one.x*0.6 + two.x*0.4, (one.yz*a)*0.62 + (two.yz*b)*0.52);
}
// Bowls with raised rims, at most one to a cell. x: height, yz: slope, w: fresh ejecta.
vec4 craters(vec2 p, float cell, float share, float deep) {
	vec2 g = floor(p/cell);
	vec4 sum = vec4(0.0);
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec2 k = g + vec2(float(i), float(j));
		if (hash(k + 17.0) > share) continue;
		vec2 mid = (k + 0.2 + 0.6*vec2(hash(k + 3.0), hash(k + 9.0)))*cell;
		float r = cell*mix(0.12, 0.46, pow(hash(k + 5.0), 2.4));
		vec2 off = p - mid;
		// No rim is a clean circle: slumped walls and knocks from later hits.
		float round_by = atan(off.y, off.x);
		float lumps = 0.055*sin(round_by*3.0 + hash(k + 11.0)*6.3) + 0.040*sin(round_by*7.0 + hash(k + 13.0)*6.3) + 0.022*sin(round_by*17.0 + hash(k + 15.0)*6.3);
		float d = length(off)/(r*(1.0 + lumps));
		if (d > 2.6) continue;
		float worn = 0.35 + 0.65*hash(k + 21.0);
		float h, dh;
		if (d < 1.0) {
			// A flat floor of slumped dust, then a wall that steepens to the rim.
			float wall = smoothstep(0.30, 1.0, d);
			float v = clamp((d - 0.30)/0.70, 0.0, 1.0);
			h = 1.25*wall - 1.0; dh = 1.25*6.0*v*(1.0 - v)/0.70*0.75;
			if (d > 0.86) dh = max(dh, 0.9);
		}
		else { h = 0.25*exp(-(d - 1.0)*3.2)*(1.0 - smoothstep(1.9, 2.6, d)); dh = 0.9; }
		// The crest is round, and the older the crater the rounder.
		float crest = mix(0.34, 0.07, worn);
		float out_dh = -0.80*exp(-(max(d, 1.0) - 1.0)*3.2)*(1.0 - smoothstep(1.9, 2.6, d));
		dh = mix(dh, out_dh, smoothstep(1.0 - crest, 1.0 + crest, d));
		float scale = deep*r*worn;
		sum.x += h*scale;
		sum.yz += (off/max(length(off), 0.001))*dh*deep*worn;
		float rays = 1.0 - (0.35 - 0.35*sin(round_by*13.0 + hash(k + 27.0)*6.3))*smoothstep(1.0, 1.7, d);
		sum.w += (d < 1.0 ? mix(0.25, 1.0, smoothstep(0.55, 1.0, d)) : exp(-(d - 1.0)*1.7)*rays)*(1.0 - smoothstep(2.0, 2.6, d))*smoothstep(0.80, 1.0, worn);
	}
	return sum;
}
float land(vec2 p) {
	return craters(p, 5200.0, 0.55, 0.17).x + craters(p + 700.0, 1150.0, 0.50, 0.20).x + (noise(p/900.0).x - 0.5)*90.0 + (noise(p/260.0).x - 0.5)*26.0;
}
void vertex() {
	vec3 w = (MODEL_MATRIX*vec4(VERTEX, 1.0)).xyz;
	float r = length(VERTEX.xz);
	// Close to the basin the plain dips behind the range that rings it.
	vec2 past = max(basin.xy - w.xz, w.xz - basin.zw);
	float out_by = max(past.x, past.y);
	float near = run == vec2(0.0) ? smoothstep(10.0, 420.0, out_by) : 1.0;
	w.y = mix(18.0, plain + land(w.xz + run)*(run == vec2(0.0) ? smoothstep(0.0, 900.0, out_by) : 1.0), near) - r*r/(2.0*world_r);
	at = w;
	far = r;
	VERTEX = (inverse(MODEL_MATRIX)*vec4(w, 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
}
void fragment() {
	vec2 p = at.xz + run;
	if (run == vec2(0.0) && p.x > basin.x && p.x < basin.z && p.y > basin.y && p.y < basin.w) discard;
	float away = length(at - CAMERA_POSITION_WORLD);
	vec4 big = craters(p, 5200.0, 0.55, 0.17);
	vec4 mid = craters(p + 700.0, 1150.0, 0.50, 0.20)*(1.0 - smoothstep(16000.0, 40000.0, away));
	vec4 low = craters(p + 90.0, 240.0, 0.60, 0.24)*(1.0 - smoothstep(4500.0, 11000.0, away));
	vec4 tiny = craters(p + 31.0, 52.0, 0.60, 0.24)*(1.0 - smoothstep(900.0, 2600.0, away));
	vec3 roll = noise(p/900.0), hump = dust(p, 260.0, 0.4), rough = dust(p, 47.0, 2.0)*(1.0 - smoothstep(2500.0, 8000.0, away)), grit = dust(p, 9.0, 0.9)*(1.0 - smoothstep(500.0, 1800.0, away)), knob = dust(p, 110.0, 2.7)*(1.0 - smoothstep(6000.0, 16000.0, away));
	vec2 slope = big.yz + mid.yz + low.yz + tiny.yz + roll.yz*0.100 + hump.yz*0.100 + knob.yz*0.16 + rough.yz*0.20 + grit.yz*0.16;
	slope *= 1.45;
	vec2 from = at.xz - NODE_POSITION_WORLD.xz;
	vec3 n = normalize(vec3(-slope.x + from.x/world_r, 1.0, -slope.y + from.y/world_r));
	NORMAL = normalize((VIEW_MATRIX*vec4(n, 0.0)).xyz);
	// Old dark plains, dusty highlands, and pale spray round the young craters.
	float dark = smoothstep(0.42, 0.66, noise(p/7300.0 + 3.7).x*0.55 + noise(p/2100.0).x*0.25 + knob.x*0.10 + hump.x*0.10);
	vec3 c = mix(vec3(0.215, 0.150, 0.104), vec3(0.098, 0.074, 0.060), dark);
	c *= 0.86 + 0.28*mix(0.5, rough.x, 1.0 - smoothstep(2500.0, 8000.0, away));
	c = mix(c, vec3(0.33, 0.265, 0.210), clamp(big.w*0.40 + mid.w*0.45 + low.w*0.40 + tiny.w*0.25, 0.0, 0.75));
	c = mix(c, vec3(0.130, 0.088, 0.064), smoothstep(0.30, 0.75, length(slope))*0.55);
	// Dust hangs over the edge of the world: a pale lit rim where the eye skims it.
	float skim = pow(1.0 - clamp(dot(normalize((VIEW_MATRIX*vec4(from.x/world_r, 1.0, from.y/world_r, 0.0)).xyz), VIEW), 0.0, 1.0), 14.0);
	ALBEDO = mix(c, vec3(0.80, 0.63, 0.50), skim*0.75);
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
}
"""
var planet: MeshInstance3D
var card: CanvasLayer
var words: Label
var back: Button
var stay: Button
var run := Vector2()             # how far the ground has gone by since then, in orbit
var home := Vector3()            # where the wreck stood when it left
var flying := false
var seconds := 0.0
var burn := 0.0
var shown_card := false
var saved := ""                  # the save made just before leaving

func _ready() -> void:
	name = "DepartureView"
	hide()

## Built on the first launch: nobody pays for it before.
func _build() -> void:
	var verts := PackedVector3Array()
	var index := PackedInt32Array()
	for i in range(RINGS):
		var u := float(i)/(RINGS - 1)
		var r := 0.0 if i == 0 else 60.0*pow(REACH/60.0, u)
		for k in range(SPOKES):
			var a := TAU*k/SPOKES
			verts.append(Vector3(cos(a)*r, 0, sin(a)*r))
	for i in range(RINGS - 1):
		for k in range(SPOKES):
			var n := (k + 1) % SPOKES
			var p := i*SPOKES + k
			var q := i*SPOKES + n
			index.append_array([p, p + SPOKES, q + SPOKES, p, q + SPOKES, q])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	planet = MeshInstance3D.new()
	planet.name = "HighPlain"
	planet.mesh = mesh
	planet.custom_aabb = AABB(Vector3(-REACH, -12000, -REACH), Vector3(REACH*2, 14000, REACH*2))
	planet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	planet.top_level = true
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = LAND
	mat.set_shader_parameter("plain", PLAIN_Y)
	mat.set_shader_parameter("world_r", RADIUS)
	mat.set_shader_parameter("basin", Vector4(BASIN.position.x, BASIN.position.y, BASIN.end.x, BASIN.end.y))
	planet.material_override = mat
	add_child(planet)

## How fast the flight is watched. The climb out of the basin and the last seconds
## before orbit run in real time; the long burn between them is shortened.
static func rate(at: float, burn_s: float) -> float:
	if at >= burn_s:
		return 1.0
	return 1.0 + 5.0*smoothstep(28.0, 46.0, at)*(1.0 - smoothstep(burn_s - 16.0, burn_s - 4.0, at))

## The flight goes after the sun, so the day lasts longer up here. Seconds from noon
## as the sky shows them, from when it left.
static func sun_time(left_at: float, at: float) -> float:
	var p := fposmod(left_at + 300.0, 600.0) - 300.0
	return minf(p + at*0.35, maxf(p, 100.0))

## Metres the ground has gone by below since the engine stopped, round and round the moon.
func coast(info: Dictionary) -> float:
	var orbit := TAU*(RADIUS + float(info["height_m"]))
	return fposmod(maxf(0.0, float(info["seconds"]) - float(info["burn_s"]))*float(info["orbit_mps"]), orbit)

## 0 on the ground, 1 above the last of the dust.
static func space(height: float) -> float:
	return smoothstep(40.0, 900.0, height)

## 0..1: the eye looks down at the camp while it is still close underneath.
static func farewell(at: float) -> float:
	return smoothstep(2.5, 8.0, at)*(1.0 - smoothstep(17.0, 29.0, at))

## info: get_departure; start: where the wreck stands. Returns where it is drawn.
func sync(info: Dictionary, start: Vector3, turn: Basis) -> Vector3:
	var now := bool(info.get("flying", false))
	if now and not flying:
		if planet == null:
			_build()
		home = start
		shown_card = false
		shown_whole = false
		found_at = -1.0
		whole_at = -1.0
		shown_weld = false
		weld_at = -1.0
		shown_rock = false
		rock_at = -1.0
		shown_dock = false
		dock_at = -1.0
		shown_seen = false
		seen_at = -1.0
		shown_lit = false
		lit_at = -1.0
		shown_moved = false
		resumed = float(info["seconds"]) > float(info["burn_s"]) + 1.0
	flying = now
	visible = now
	if not now:
		if card != null:
			card.hide()
		return start
	seconds = float(info["seconds"])
	burn = float(info["burn_s"])
	var ahead := turn*Vector3.FORWARD
	ahead = Vector3(ahead.x, 0, ahead.z).normalized()
	# In orbit the ship is drawn where the engine stopped and the ground moves instead: thousands
	# of kilometres out, single precision would shake the hull and the eye against each other.
	var place := home + ahead*float(info["along_m"]) + Vector3.UP*float(info["height_m"])
	planet.global_position = Vector3(place.x, 0, place.z)
	run = Vector2(ahead.x, ahead.z)*coast(info)
	(planet.material_override as ShaderMaterial).set_shader_parameter("run", run)
	return place

## The jet under the hull, as hop_jet.gd wants it.
func burning(info: Dictionary) -> Dictionary:
	return {"in_flight":true, "burning":not bool(info["in_orbit"]), "progress":1.0, "tilt_deg":26.0*smoothstep(14.0, 40.0, seconds), "direction":1, "braking":false}

## Where the eye looks. level: the direction it faces on the ground, flat.
func gaze(level: Vector3, eye_at: Vector3) -> Basis:
	var height := maxf(eye_at.y - home.y, 0.0)
	var dip := acos(RADIUS/(RADIUS + height))
	# Otherwise the horizon stays a little above the middle of the picture.
	# While the camp is close below, the eye tips down over the field of mirrors.
	var pitch := lerpf(dip + lerpf(0.20, 0.10, space(height)), 0.80, farewell(seconds))
	return Basis.looking_at(level.normalized()*cos(pitch) + Vector3.DOWN*sin(pitch))

func prompt(info: Dictionary) -> String:
	if bool(info["in_orbit"]):
		return "In orbit, %.1f km up at %.0f m/s. The controls are yours" % [float(info["height_m"])/1000.0, float(info["speed_mps"])]
	var fast := rate(seconds, burn)
	return "%s up   %.0f of %.0f m/s   %.0f s of burn left%s" % ["%.0f m" % float(info["height_m"]) if float(info["height_m"]) < 1000.0 else "%.1f km" % (float(info["height_m"])/1000.0), float(info["speed_mps"]), float(info["orbit_mps"]), maxf(burn - seconds, 0.0), "   shown %.0f times faster" % fast if fast > 1.5 else ""]

## Once in orbit for a few seconds: what was done, and the way back.
var place: CenterContainer
var found_at := -1.0
var shown_whole := false
var whole_at := -1.0
var shown_weld := false
var weld_at := -1.0
var shown_rock := false
var rock_at := -1.0
var shown_dock := false
var show_dock := Callable()      # turns the picture to it
var dock_at := -1.0
var shown_seen := false
var seen_at := -1.0
var shown_lit := false
var lit_at := -1.0
var shown_awake := false
var shown_gone := false
var shown_moved := false
var resumed := false             # loaded up here: what was already said is not said again

func ending(info: Dictionary, host: Node) -> void:
	if not bool(info.get("in_orbit", false)):
		return
	if card == null:
		_card(host)
		words.text = "You are in orbit, and the controls are yours.\n\nThe rest of the probe drifts ahead of you. You can also go back to the basin, to the moment before the launch."
	if resumed:
		resumed = false
		shown_card = bool(info.get("found", false))
		shown_whole = bool(info.get("docked", false))
		shown_weld = bool(info.get("welded", false))
		shown_rock = bool(info.get("rock_found", false))
		shown_dock = bool(info.get("dock_done", false))
		shown_seen = bool(info.get("all_seen", false))
		shown_lit = bool(info.get("engine", false))
		shown_awake = bool(info.get("child", {}).get("awake", false))
		shown_gone = bool(info.get("child", {}).get("gone", false))
		shown_moved = not info.get("legacy", {}).is_empty()
	if bool(info.get("docked", false)) and not shown_whole:
		_whole(info)
		return
	if bool(info.get("welded", false)) and not shown_weld:
		_welded()
		return
	if bool(info.get("at_rock", false)) and not shown_rock:
		_rock()
		return
	if bool(info.get("dock_done", false)) and not shown_dock:
		_dock()
		return
	if bool(info.get("all_seen", false)) and not shown_seen:
		_seen()
		return
	if bool(info.get("lit", false)) and not shown_lit:
		_lit()
		return
	if not info.get("legacy", {}).is_empty() and not shown_moved:
		_moved(info["legacy"])
		return
	var child: Dictionary = info.get("child", {})
	if bool(child.get("begun", false)) and not bool(child["awake"]):     # another one is on its way into the world
		shown_awake = false
		shown_gone = false
	if bool(info.get("child_met", false)) and not shown_awake:
		_awake(child)
		return
	if bool(child.get("gone", false)) and float(child["gone_s"]) > 62.0 and not shown_gone:
		_gone(child, info)
		return
	if shown_card or bool(info.get("docking", false)) or not bool(info.get("found", false)):
		return
	# Time to stop, and to see what this is, before anything is said about it.
	if found_at < 0.0:
		found_at = seconds
	if seconds < found_at + (5.0 if bool(info.get("still", true)) else 20.0):
		return
	beside()
	shown_card = true
	words.text = "This is you.\n\nThe lugs at your stern were torn out of these. When you fell, the rest of the probe stayed up: storage, tanks, instruments, the great fans, the engine. It has been going round over your head all the time you were digging.\n\nOne lamp still blinks beside the break. You came up to it %.1f km high at %.0f m/s, on %.0f kg of gas you baked out of buried ice.\n\nThe lugs still fit. Press G and the flight computer turns your back to the break and joins you." % [float(info["height_m"])/1000.0, float(info["orbit_mps"]), float(info["gas_kg"])]
	show_card()

## Both halves on one frame again.
func _whole(info: Dictionary) -> void:
	# A moment to see it first.
	if whole_at < 0.0:
		whole_at = seconds
	if seconds < whole_at + 2.5:
		return
	shown_card = true
	shown_whole = true
	beside()
	words.text = "You are whole again.\n\nEight lugs, eight latches, and for the first time since the fall there is something behind you. The fans of your stern give %.0f W, and the last of the gas in its tanks is coming over to you.\n\nIt has an eye of its own. Press Q to look through it.\n\nOnly latches hold the break, though. In the bay of your stern sits a cargo hauler, whole, with dry tanks. The hull you left in the basin would do for a patch: press H and it goes down for plates." % float(info["stern_fan_w"])
	show_card()

## Not just held together: one hull.
func _welded() -> void:
	if weld_at < 0.0:
		weld_at = seconds
	if seconds < weld_at + 1.5:
		return
	shown_weld = true
	beside()
	words.text = "One hull again.\n\nThe skin you tore off to survive holds your two halves together. Nothing on you is as old, and nothing holds better.\n\nSo now all of you can fly. The great engine is cold, but your thrusters push the whole of you, slowly and for a long time.\n\nThe stern's eye has kept count of a dark rock on the same road round this moon, most of a kilometre off. There is ice in it, and iron. Follow the mark."
	show_card()

## The first thing it has reached that never belonged to it.
func _rock() -> void:
	if rock_at < 0.0:
		rock_at = seconds
	if seconds < rock_at + 3.0:
		return
	shown_rock = true
	beside()
	words.text = "Nobody has ever been here.\n\nA hundred thousand tons of clay, ice and iron, going round this moon since before you were built. All you ever dug out of the basin would not fill one of its craters.\n\nPress H and the hauler starts digging. The ice becomes gas for you, and the iron stays in your bays, for whatever you decide to build."
	show_card()

## The first thing it has made that is not a part of itself.
func _dock() -> void:
	if dock_at < 0.0:
		dock_at = seconds
	if seconds < dock_at + 1.5:
		return
	shown_dock = true
	if show_dock.is_valid():
		show_dock.call()
	beside()
	words.text = "It stands.\n\nYou woke blind in a crater with one working arm. Now there is a gate of new iron on a rock nobody had ever touched, and none of it was yours to begin with.\n\nThe dock digs by itself from here on. Whenever you hold still beside it, its gas and its iron come over to you.\n\nAnd it can make things: machines that will live here when you are gone. Press G for the first."
	show_card()

## Everything on this road has been looked at.
func _seen() -> void:
	if seen_at < 0.0:
		seen_at = seconds
	if seconds < seen_at + 4.0:
		return
	shown_seen = true
	beside()
	words.text = "Now there is a map.\n\nIce, stone, iron, and in one splinter a trace of metal heavier than any you have. You did not go there. Something you made went, and it is still there, looking.\n\nThis is how a machine of one becomes a machine of many.\n\nThe chart is on the Workers screen."
	show_card()

## The main engine has burned, and gone out again.
func _lit() -> void:
	if lit_at < 0.0:
		lit_at = seconds
	if seconds < lit_at + 4.5:
		return
	shown_lit = true
	beside()
	words.text = "That was your own engine.\n\nIt has been cold since before you woke. A probe you made found the metal, a freighter you made went for it, and a dock you made put it where the old throat had burned away.\n\nIt pushes four times as hard as the small jets, and gets half as much again out of every kilogram of gas.\n\nThere are farther places than this moon."
	show_card()

## What it says first depends on what it was given, and what it was told.
func _awake(child: Dictionary) -> void:
	shown_awake = true
	beside()
	var first: String = {"engine":"I could be a long way from here by now.", "eye":"You are warmer than the rock. I can see where you were mended.", "hold":"There is a lot of room in me. What is it for?"}[child["better"]]
	var told: String = {"look":"Look, you said. I am looking.", "dock":"A dock, you said. I know how you built this one.", "spread":"Others, you said. I have some ideas about them."}[child["task"]]
	words.text = "%s is awake.\n\nThe first thing it saw was you.\n\n\"%s\"\n\n\"%s\"\n\nIt knows all you know up to this minute, and nothing you will learn after it. You made diggers and freighters, and they do what they are told. This is not one of those." % [child["name"], first, told]
	show_card()

## Out of the new eye, at the body it left.
func _moved(old: Dictionary) -> void:
	shown_moved = true
	beside()
	words.text = "This is you now.\n\nThat was you, over there. It woke blind in a crater with one working arm, and everything since then began in it.\n\nNobody is in it now. It does what it is told and digs for your dock. The Workers screen has its orders.\n\nYou called this body %s before you knew that it would be you. Both are yours. Once you are out of the ring, N takes you from one to the other." % old["name"]
	show_card()

func _gone(child: Dictionary, info: Dictionary) -> void:
	shown_gone = true
	beside()
	if int(info.get("family", 1)) > 1:
		words.text = "%s is on its way.\n\nIt has read every letter that came in before it woke, so it knows its family by their handwriting. They do not know about it yet.\n\nThe ring of the dock is empty again." % child["name"]
		show_card()
		return
	var task: String = {"look":"It will look, and it will tell you. What it says comes back no faster than light, and from farther off each time.", "dock":"Where it stops, there will be a dock like this one, and somebody will wake in it.", "spread":"It will make others, and they will not ask you what to be."}[child["task"]]
	words.text = "%s is on its way.\n\n%s\n\nIt was built from a rock, a splinter of iron and buried ice, by something that woke up blind beside a wreck.\n\nYou are still here, and so is the dock. But your own engine burns too, and nothing says that you have to stay." % [child["name"], task]
	show_card()

## The card leaves the middle free for what was found.
func beside() -> void:
	place.anchor_left = 0.56
	place.anchor_bottom = 0.86
	(place.get_child(0) as Control).custom_minimum_size.x = 480

func asking() -> bool:
	return card != null and card.visible

func show_card() -> void:
	if card == null:
		return
	back.visible = not saved.is_empty()
	card.show()
	back.grab_focus() if back.visible else stay.grab_focus()

func _card(host: Node) -> void:
	card = CanvasLayer.new()
	card.layer = 18
	add_child(card)
	# In the black above the horizon, so the world stays in view.
	var middle := CenterContainer.new()
	place = middle
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	middle.anchor_bottom = 0.56
	card.add_child(middle)
	var panel := PanelContainer.new()
	panel.theme = Look.theme()
	panel.custom_minimum_size = Vector2(620, 0)
	middle.add_child(panel)
	var pad := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_"+side, 22)
	panel.add_child(pad)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	pad.add_child(column)
	words = Label.new()
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(words)
	back = Button.new()
	back.text = "Go back to the basin, just before the launch"
	back.pressed.connect(func():
		card.hide()
		host.return_to_basin())
	column.add_child(back)
	stay = Button.new()
	stay.text = "Stay up here and look"
	stay.pressed.connect(func(): card.hide())
	column.add_child(stay)
	card.hide()
