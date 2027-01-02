extends Node3D
## What the finished dock makes (docs/DOCK_WORKS_MK1.md): diggers that crawl over the rock
## beside it, and survey probes, each with an eye of its own. Native says what there is and
## where each probe has come to; this draws it, and what a probe sees when it is there.
const Prime := preload("res://earned_eye/prime_hull.gd")
const SpaceRock := preload("res://earned_eye/space_rock.gd")
const Freighters := preload("res://earned_eye/freighters.gd")
const ControlRoom := preload("res://earned_eye/control_room.gd")
const StationBoom := preload("res://earned_eye/station_boom.gd")
const SunSwarm := preload("res://earned_eye/sun_swarm.gd")
const PHASES: Array[float] = [-4.6, 5.2, 0.8]          # no two go in step
const FAR := Vector3(0, 9000, 0)          # the visited bodies are drawn out here, one at a time
const AWAY_S := 260.0                     # how long a probe can be seen leaving
const MADE := {"digger":"a digger", "survey":"a survey probe", "freighter":"a freighter", "engine":"a new throat for the main engine", "factory":"the factory hall", "silo":"a store room", "ear":"a dish to listen with", "center":"the control center",
	"foundry":"a foundry", "laboratory":"a laboratory", "hangar":"a hangar", "observatory":"an observatory", "receiver":"a sun station", "seed":"a seed for the sun"}
const NAMES := {"ahead":"the snow heap", "low":"the bare stone", "high":"the great rock", "steep":"the iron splinter"}
## How each differs from the rock beside the dock. Its shape is native's (get_place_lobes).
## phase: degrees between the sun and the eye. away: from the middle, in half its width.
const LOOKS := {
	"ahead":{"tint":Vector3(1.05, 1.17, 1.29), "ice":3.6, "metal":0.0, "phase":74.0, "roll":0.6, "away":1.75},
	"low":{"tint":Vector3(0.68, 0.69, 0.71), "ice":0.0, "metal":0.0, "phase":82.0, "roll":2.3, "away":1.95},
	"high":{"tint":Vector3(0.66, 0.58, 0.52), "ice":0.8, "metal":0.0, "phase":88.0, "roll":-0.7, "away":1.55},
	"steep":{"tint":Vector3(1.0, 1.0, 1.0), "ice":0.0, "metal":1.0, "phase":66.0, "roll":1.4, "away":1.65}}

var info: Dictionary = {}                 # get_works
var diggers: Array[Dictionary] = []
var leaving: Node3D                       # a survey probe on its way out
var at_work: Node3D                       # the one whose eye is open
var body: Node3D
var body_id := ""
var looking := -1                         # which probe's eye, -1 for none
var sun := Vector3.UP                     # the way to it
var eye_at := Vector3.INF
var newest := 0                           # the digger the low eye follows
var at_wheel: Dictionary = {}             # get_digger_drive: the one the player drives
var field: Dictionary = {}                # get_dock_field
var clock := 0.0
var freighters: Freighters
var dish: Node3D
var hall: Node3D              # the factory
var hall_glow: OmniLight3D
var silos: Array[Node3D] = []   # the store rooms under it
var room: ControlRoom           # the control center on top
var boom: StationBoom           # and the station that grows out at its side (docs/STATION_MODULES_MK1.md)
var swarm: SunSwarm             # the mirrors that send it light (docs/SUN_COLLECTORS_MK1.md)
var at_tug: Dictionary = {}     # get_tug: the player flies a module in
var tug_ask := Vector3i.ZERO
const HALL_MID := Vector3(-3.0, -3.8, 1.4)   # from the ring's left side
var held_on: Variant = null                # where one holds on, in the axes of the body
var _machines: Dictionary = {}

func _init() -> void:
	name = "DockWorks"

## The ones that are somewhere to be looked at.
func eyes() -> Array:
	var out: Array = []
	var probes: Array = info.get("probes", [])
	for i in range(probes.size()):
		if int(probes[i]["at"]) >= 0 and int(probes[i]["to"]) < 0:
			out.append(i)
	return out

## Opens the eye of the probe that came to its goal last.
func look_newest(before: Array) -> void:
	var bodies: Array = info.get("bodies", [])
	for i in eyes():
		var at := int(info["probes"][i]["at"])
		if at < before.size() and not before[at] and bodies[at]["seen"]:
			looking = i

func viewing() -> bool:
	return looking in eyes()

static func seen(works: Dictionary) -> Array:
	return works.get("bodies", []).map(func(b): return bool(b["seen"]))

## One line on what a visited body is.
static func tell(b: Dictionary) -> String:
	var parts: Array = []
	for what in [["ice", "ice"], ["iron", "iron"], ["heavy", "heavy metal"]]:
		if float(b[what[0]]) > 0.0:
			parts.append("%.0f%% %s" % [100.0*float(b[what[0]]), what[1]])
	return "%s: %.0f m across, %s" % [String(NAMES[b["id"]]).left(1).to_upper() + String(NAMES[b["id"]]).substr(1), float(b["across_m"]), ", ".join(parts)]

static func road(b: Dictionary) -> String:
	var up := float(b["up_km"])
	return "%.0f° round from here, %.1f km %s" % [float(b["round_deg"]), absf(up), "higher" if up > 0.0 else "lower"]

func line() -> String:
	return tell(info["bodies"][int(info["probes"][looking]["at"])]) if viewing() else ""

## What the dock is at, for the prompt and the card.
static func doing(w: Dictionary) -> String:
	if w["making"] != "":
		return "The dock makes %s, %.0f%%" % [MADE[w["making"]], 100.0*float(w["make_share"])]
	var s: Dictionary = w.get("station", {})
	if String(s.get("adrift", "")) != "" and float(s["tow_share"]) >= 0.0:
		return "The tug brings %s to its place, %.0f%%" % [MADE[s["adrift"]], 100.0*float(s["tow_share"])]
	var c: Dictionary = w.get("child", {})
	if c.get("begun", false) and not c["whole"] and float(c["piece_share"]) > 0.0:
		return "The dock builds %s, piece %d of %d, %.0f%%" % [c["name"], int(c["pieces"]) + 1, int(c["pieces_all"]), 100.0*float(c["piece_share"])]
	var least := INF
	for p in w["probes"]:
		if int(p["to"]) >= 0:
			least = minf(least, float(p["left_s"]))
	for p in w["probes"]:
		if w["surveying"] and not w["all_seen"] and int(p["to"]) < 0 and int(p["at"]) >= 0 and least == INF:
			return "Survey: %d of %d seen. The probe looks at %s, then goes on" % [int(w["seen"]), w["bodies"].size(), NAMES[w["bodies"][int(p["at"])]["id"]]]
	if least < INF:
		return "Survey: %d of %d seen, next in %.0f min" % [int(w["seen"]), w["bodies"].size(), ceilf(least/60.0)]
	for i in range(w["freighters"].size()):
		var line := freighter(w, i)
		if line != "":
			return line
	if String(s.get("adrift", "")) != "":
		return "%s is out of the dock and waits to be put in its place: K" % MADE[s["adrift"]].replace("a ", "A ")
	return ""

## Nothing goes on but that a module waits for somebody: no time needs to pass for that.
static func only_adrift(w: Dictionary) -> bool:
	return doing(w).contains(" waits to be put in its place")

## Where a freighter is and when it is back, "" when it rests.
static func freighter(w: Dictionary, i: int) -> String:
	var f: Dictionary = w["freighters"][i]
	var who := "The freighter" if w["freighters"].size() == 1 else "Freighter %d" % (i + 1)
	if f["leg"] == "home":
		return "" if int(f["bound"]) < 0 else "%s takes on gas for the way to %s" % [who, NAMES[w["bodies"][int(f["bound"])]["id"]]]
	var place := String(NAMES[w["bodies"][int(f["body"])]["id"]])
	var home := "home in %s" % span(float(f["home_in_s"]))
	return {"out":"%s is on its way to %s, %s", "dig":"%s breaks metal and stone off %s, %s", "back":"%s comes back loaded from %s, %s"}[f["leg"]] % [who, place, home]

## What the factory is at, in a sentence.
static func factory(w: Dictionary) -> String:
	var f: Dictionary = w["factory"]
	if not f["working"]:
		return "The factory rests."
	if String(w["making"]) != "":
		return doing(w) + "."
	if String(f["waits_for"]) != "":
		return "The factory waits. %s." % f["waits_for"]
	return "Everything on the factory's list is there."

static func span(seconds: float) -> String:
	return "%.1f h" % (seconds/3600.0) if seconds >= 5400.0 else "%.0f min" % ceilf(seconds/60.0)

## The visited body with the most of the metal the main engine needs, or -1.
static func richest(w: Dictionary) -> int:
	var best := -1
	for i in range(w["bodies"].size()):
		var b: Dictionary = w["bodies"][i]
		if b["seen"] and float(b["heavy"]) > (float(w["bodies"][best]["heavy"]) if best >= 0 else 0.0):
			best = i
	return best

# ------------------------------------------------------------------- the machines

func _part(under: Node3D, kit: Prime.Kit, dress: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = kit.done()
	node.material_override = dress
	under.add_child(node)
	return node

static func _light(tint: Color, power: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint*0.4
	m.emission_enabled = true
	m.emission = tint
	m.emission_energy_multiplier = power
	return m

## A low hull on two tracks, a toothed drum in front, and a chute that throws back to the dock.
func _digger() -> Dictionary:
	var root := Node3D.new()
	root.name = "Digger"
	root.scale = Vector3.ONE*1.25
	add_child(root)
	var hull := Prime.Kit.new()
	var dark := Prime.Kit.new()
	var bare := Prime.Kit.new()
	var lamp := Prime.Kit.new()
	hull.box(Vector3(0, 0.62, 0.10), Vector3(0.84, 0.34, 1.30), Basis.IDENTITY, 0.5, 0.07)
	hull.box(Vector3(0, 0.86, 0.32), Vector3(0.58, 0.20, 0.70), Basis.IDENTITY, 0.35, 0.05)
	hull.box(Vector3(0, 0.80, -0.38), Vector3(0.66, 0.10, 0.34), Basis(Vector3.RIGHT, 0.45), 0.4, 0.03)
	for x in [-1.0, 1.0]:
		# Tracks: a belt of plates round two wheels.
		var loop: Array = []
		for i in range(26):
			var a := TAU*i/26.0
			loop.append(Vector3(x*0.56, 0.27 + sin(a)*0.22, 0.10 + cos(a)*0.24 + signf(cos(a))*0.44))
		for i in range(loop.size()):
			var here: Vector3 = loop[i]
			var next: Vector3 = loop[(i + 1) % loop.size()]
			var along := (next - here).normalized()
			dark.box((here + next)*0.5, Vector3(0.24, 0.05, here.distance_to(next)*0.90), Basis(Vector3.RIGHT, along.cross(Vector3.RIGHT), -along).orthonormalized(), 0.3, 0.008)
		bare.box(Vector3(x*0.56, 0.27, 0.10), Vector3(0.10, 0.18, 1.02), Basis.IDENTITY, 0.35, 0.03)
		hull.box(Vector3(x*0.56, 0.56, 0.10), Vector3(0.28, 0.05, 1.36), Basis.IDENTITY, 0.6, 0.015)
		# The arms that hold the drum.
		bare.pipe([Vector3(x*0.36, 0.58, -0.45), Vector3(x*0.44, 0.50, -0.80), Vector3(x*0.44, 0.27, -1.02)], 0.050, 0.5, 8)
		bare.pipe([Vector3(x*0.28, 0.74, -0.42), Vector3(x*0.38, 0.52, -0.84)], 0.024, 0.8, 8)
		lamp.box(Vector3(x*0.24, 0.89, -0.52), Vector3(0.13, 0.075, 0.03), Basis.IDENTITY, 0.5, 0.01)
		dark.box(Vector3(x*0.24, 0.89, -0.47), Vector3(0.17, 0.11, 0.09), Basis.IDENTITY, 0.4, 0.015)
	# The chute, bent up over the back.
	dark.pipe([Vector3(0, 0.60, -0.55), Vector3(0, 1.02, -0.10), Vector3(0, 1.12, 0.45), Vector3(0, 1.42, 0.92)], 0.085, 0.4, 10)
	bare.pipe([Vector3(0.30, 0.95, 0.55), Vector3(0.30, 1.72, 0.55)], 0.012, 0.6, 6)
	_part(root, hull, Prime.metal(Color(0.52, 0.36, 0.12), 0.35, 0.55, 1.0, Color(0.62, 0.56, 0.48)))
	_part(root, dark, Prime.hose())
	_part(root, bare, Prime.alloy())
	_part(root, lamp, _light(Color(1.0, 0.86, 0.62), 11.0))
	var drum := Node3D.new()
	drum.position = Vector3(0, 0.27, -1.02)
	root.add_child(drum)
	var core := Prime.Kit.new()
	core.pipe([Vector3(-0.40, 0, 0), Vector3(0.40, 0, 0)], 0.17, 0.4, 16)
	for i in range(30):
		var a := i*2.4
		var way := Vector3(0, sin(a), cos(a))
		core.box(Vector3(-0.38 + 0.76*i/29.0, 0, 0) + way*0.21, Vector3(0.045, 0.045, 0.10), Basis.looking_at(way, Vector3.RIGHT), 0.8, 0.006)
	_part(drum, core, Prime.alloy())
	var beam := SpotLight3D.new()
	beam.position = Vector3(0, 0.92, -0.56)
	beam.rotation.x = -0.42
	beam.light_color = Color(1.0, 0.88, 0.68)
	beam.light_energy = 0.8
	beam.spot_range = 9.0
	beam.spot_angle = 38.0
	root.add_child(beam)
	# Grit off the drum. Next to no weight here, so it flies straight and far.
	var grit := GPUParticles3D.new()
	grit.amount = 90
	grit.lifetime = 2.6
	grit.position = Vector3(0, 0.25, -1.15)
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = Vector3(0.36, 0.03, 0.05)
	motion.direction = Vector3(0, 0.75, -0.65)
	motion.spread = 24.0
	motion.initial_velocity_min = 0.5
	motion.initial_velocity_max = 1.7
	motion.gravity = Vector3.ZERO
	motion.scale_min = 0.3
	motion.scale_max = 1.0
	grit.process_material = motion
	var crumb := SphereMesh.new()
	crumb.radius = 0.016
	crumb.height = 0.026
	crumb.radial_segments = 5
	crumb.rings = 2
	var dust := StandardMaterial3D.new()
	dust.albedo_color = Color(0.17, 0.14, 0.115)
	dust.roughness = 1.0
	crumb.material = dust
	grit.draw_pass_1 = crumb
	root.add_child(grit)
	return {"root":root, "drum":drum, "grit":grit}

## A box of instruments under a dish, two long wings, and an eye on a stalk.
func _surveyor() -> Node3D:
	var root := Node3D.new()
	root.name = "SurveyProbe"
	add_child(root)
	var hull := Prime.Kit.new()
	var bare := Prime.Kit.new()
	var cells := Prime.Kit.new()
	var dark := Prime.Kit.new()
	hull.box(Vector3.ZERO, Vector3(0.50, 0.50, 0.72), Basis.IDENTITY, 0.5, 0.06)
	hull.box(Vector3(0, 0, 0.42), Vector3(0.34, 0.34, 0.14), Basis.IDENTITY, 0.3, 0.03)
	for i in range(4):   # tanks in the corners
		var a := TAU*(i + 0.5)/4.0
		bare.pipe([Vector3(cos(a)*0.33, sin(a)*0.33, -0.28), Vector3(cos(a)*0.33, sin(a)*0.33, 0.28)], 0.095, 0.6, 14)
	# A shallow dish, open away from the body, with a rolled rim.
	var line: Array[Vector2] = []           # radius and depth: out along the face, home along the back
	for i in range(13):
		var r := 0.03 + 0.40*i/12.0
		line.append(Vector2(r, -0.40 - 0.75*r*r))
	line.append(Vector2(0.445, line[12].y + 0.008))
	for i in range(12, -1, -1):
		line.append(line[i] + Vector2(0, 0.018))
	for k in range(line.size() - 1):
		for i in range(48):
			var a := TAU*i/48.0
			var b := TAU*(i + 1)/48.0
			var on := func(angle: float, p: Vector2) -> Vector3: return Vector3(cos(angle)*p.x, sin(angle)*p.x, p.y)
			hull.quad(on.call(a, line[k]), on.call(b, line[k]), on.call(b, line[k + 1]), on.call(a, line[k + 1]), Vector3(0, 0, -1) if k < 12 else on.call(a, Vector2(1, 0)) if k < 14 else Vector3(0, 0, 1), Color(0.0, 0.62, 0.0), 1 if k < 12 else 2)
	for i in range(3):
		var a := TAU*i/3.0
		bare.pipe([Vector3(cos(a)*0.38, sin(a)*0.38, -0.56), Vector3(0, 0, -0.86)], 0.009, 0.7, 5)
	dark.box(Vector3(0, 0, -0.87), Vector3(0.07, 0.07, 0.07), Basis.IDENTITY, 0.4, 0.015)
	for x in [-1.0, 1.0]:
		bare.pipe([Vector3(x*0.25, 0, 0.05), Vector3(x*0.62, 0, 0.05)], 0.022, 0.7, 8)
		for panel in range(3):
			var mid := Vector3(x*(0.92 + 0.62*panel), 0, 0.05)
			cells.box(mid, Vector3(0.58, 0.016, 0.62), Basis.IDENTITY, 0.35, 0.004)
			for i in range(1, 5):
				bare.box(mid + Vector3((i - 2.5)*0.116, 0.010, 0), Vector3(0.006, 0.006, 0.60), Basis.IDENTITY, 0.6, 0.001)
			for z in [-0.31, 0.0, 0.31]:
				bare.box(mid + Vector3(0, 0.010, z), Vector3(0.59, 0.012, 0.012), Basis.IDENTITY, 0.6, 0.002)
	bare.pipe([Vector3(0, 0.25, 0.10), Vector3(0, 0.62, 0.02), Vector3(0, 0.70, -0.10)], 0.018, 0.6, 8)
	dark.pipe([Vector3(0, 0.70, -0.08), Vector3(0, 0.70, -0.26)], 0.055, 0.4, 14)
	_part(root, hull, Prime.metal(Color(0.50, 0.485, 0.46), 0.45, 0.46, 0.35, Color(0.70, 0.68, 0.64)))
	_part(root, bare, Prime.bronze())
	_part(root, cells, Prime.metal(Color(0.022, 0.030, 0.070), 0.55, 0.24, 0.1, Color(0.2, 0.2, 0.25)))
	_part(root, dark, Prime.hose())
	var jet := OmniLight3D.new()
	jet.name = "Jet"
	jet.position = Vector3(0, 0, 0.62)
	jet.light_color = Color(0.70, 0.84, 1.0)
	jet.omni_range = 3.0
	root.add_child(jet)
	var ball := SphereMesh.new()
	ball.radius = 0.05
	ball.height = 0.22
	var flame := MeshInstance3D.new()
	flame.mesh = ball
	flame.rotation.x = PI/2.0
	flame.material_override = _light(Color(0.75, 0.88, 1.0), 14.0)
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jet.add_child(flame)
	return root

## The factory hall on the ring's side: a ribbed shed, open at both ends, with a crane under
## its roof and work light inside (docs/FACTORY_MK1.md).
func _hall(ring_m: float) -> Node3D:
	var root := Node3D.new()
	root.name = "FactoryHall"
	var iron := Prime.Kit.new()
	var skin := Prime.Kit.new()
	var brass := Prime.Kit.new()
	var lamp := Prime.Kit.new()
	var mid := HALL_MID - Vector3(ring_m, 0, 0)
	const SIZE := Vector3(3.6, 3.0, 5.6)
	for y in [-0.5, 0.5]:
		skin.box(mid + Vector3(0, y*SIZE.y, 0), Vector3(SIZE.x, 0.10, SIZE.z), Basis.IDENTITY, 0.45, 0.02)
	skin.box(mid + Vector3(-SIZE.x*0.5, 0, 0), Vector3(0.10, SIZE.y, SIZE.z), Basis.IDENTITY, 0.4, 0.02)
	skin.box(mid + Vector3(SIZE.x*0.5, 0, -0.8), Vector3(0.10, SIZE.y, SIZE.z - 1.6), Basis.IDENTITY, 0.4, 0.02)
	for k in range(5):
		var z := lerpf(-SIZE.z*0.5, SIZE.z*0.5, k/4.0)
		for y in [-0.5, 0.5]:
			iron.box(mid + Vector3(0, y*(SIZE.y + 0.16), z), Vector3(SIZE.x + 0.34, 0.16, 0.18), Basis.IDENTITY, 0.5, 0.02)
		for x in [-0.5, 0.5]:
			iron.box(mid + Vector3(x*(SIZE.x + 0.16), 0, z), Vector3(0.16, SIZE.y + 0.30, 0.18), Basis.IDENTITY, 0.5, 0.02)
	# Arms to the ring.
	for z in [-0.22, 0.22]:
		iron.pipe([mid + Vector3(SIZE.x*0.5, 0.6, 1.2 + z), Vector3(-ring_m*0.92, -ring_m*0.32, z)], 0.07, 0.5, 8)
		iron.pipe([mid + Vector3(SIZE.x*0.5, -0.9, 1.2 + z), Vector3(-ring_m*0.80, -ring_m*0.58, z)], 0.07, 0.5, 8)
	# The crane on its rails, and what it holds.
	for x in [-1.5, 1.5]:
		brass.box(mid + Vector3(x, 1.25, 0.1), Vector3(0.10, 0.10, SIZE.z - 0.4), Basis.IDENTITY, 0.6, 0.015)
	brass.box(mid + Vector3(0, 1.12, 1.4), Vector3(3.2, 0.16, 0.30), Basis.IDENTITY, 0.6, 0.02)
	brass.pipe([mid + Vector3(0.3, 1.05, 1.4), mid + Vector3(0.3, 0.1, 1.4)], 0.03, 0.6, 6)
	iron.box(mid + Vector3(0.3, -0.15, 1.4), Vector3(1.1, 0.45, 1.6), Basis.IDENTITY, 0.4, 0.05)
	iron.box(mid + Vector3(0, -1.0, 0.6), Vector3(2.4, 0.5, 3.6), Basis.IDENTITY, 0.3, 0.04)
	for x in [-0.4, 0.4]:
		lamp.box(mid + Vector3(x*SIZE.x, 1.42, 1.0), Vector3(0.10, 0.04, 3.4), Basis.IDENTITY, 0.5, 0.01)
	_part(root, iron, Prime.metal(Color(0.330, 0.262, 0.215), 0.80, 0.46, 0.8, Color(0.66, 0.58, 0.50), 0.5))
	_part(root, skin, Prime.tile())
	_part(root, brass, Prime.bronze())
	_part(root, lamp, _light(Color(1.0, 0.82, 0.55), 9.0))
	hall_glow = OmniLight3D.new()
	hall_glow.position = mid + Vector3(0, 0.7, -0.6)
	hall_glow.light_color = Color(1.0, 0.80, 0.52)
	hall_glow.light_energy = 0.9
	hall_glow.omni_range = 11.0
	root.add_child(hall_glow)
	return root

## A store room: a tank with round ends and hoops, slung under the hall's floor.
func _silo(ring_m: float, place: int) -> Node3D:
	var root := Node3D.new()
	root.name = "StoreRoom"
	var skin := Prime.Kit.new()
	var iron := Prime.Kit.new()
	var at := HALL_MID + Vector3(-ring_m, -2.55, -2.1 + 1.4*place)
	skin.frame = Transform3D(Basis(Vector3.UP, PI*0.5), at)
	iron.frame = skin.frame
	skin.turned([[0.02, -1.75], [0.36, -1.66], [0.55, -1.45], [0.62, -1.15], [0.62, 1.15], [0.55, 1.45], [0.36, 1.66], [0.02, 1.75]].map(func(p): return Vector3(p[0], p[1], 0)), 0.45, 28)
	for z in [-0.95, 0.0, 0.95]:
		iron.turned([Vector3(0.61, z - 0.06, 0), Vector3(0.66, z - 0.05, 1), Vector3(0.66, z + 0.05, 1), Vector3(0.61, z + 0.06, 0)], 0.5, 28)
	iron.frame = Transform3D.IDENTITY
	for x in [-0.95, 0.95]:
		iron.pipe([at + Vector3(x, 0.55, 0), at + Vector3(x, 1.05, 0)], 0.06, 0.5, 8)
	_part(root, skin, Prime.tile())
	_part(root, iron, Prime.bronze())
	return root

## The dish that hears those who left (docs/FAR_FAMILY_MK1.md): a paraboloid of ribs and
## skin on a mast from the ring, its horn on three legs where the light comes together.
func _dish(ring_m: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Dish"
	var skin := Prime.Kit.new()
	var iron := Prime.Kit.new()
	var brass := Prime.Kit.new()
	const WIDE := 2.3        # half across
	const DEEP := 0.95       # from the bowl's floor to its rim
	var foot := Vector3(ring_m*0.80, ring_m*0.58, 0)
	var at := foot + Vector3(1.9, 1.7, 0)
	var way := Vector3(0.55, 0.72, 0.42).normalized()
	var stand := Transform3D(Basis.looking_at(-way, Vector3.BACK), at)     # +z is where it listens
	for kit in [skin, iron, brass]:
		kit.frame = stand
	var line: Array = []
	for i in range(15):
		var r := lerpf(0.004, WIDE, i/14.0)
		line.append(Vector3(r, DEEP*r*r/(WIDE*WIDE), 0))
	for i in range(14, -1, -1):
		line.append(line[i] + Vector3(0, -0.05, 0))
	skin.turned(line, 0.4, 72)
	iron.turned([Vector3(WIDE - 0.03, DEEP - 0.07, 0), Vector3(WIDE + 0.05, DEEP - 0.05, 1), Vector3(WIDE + 0.05, DEEP + 0.04, 1), Vector3(WIDE - 0.03, DEEP + 0.05, 0)], 0.6, 72)
	for i in range(16):
		var a := TAU*i/16.0
		var rib: Array = []
		for k in range(8):
			var r := lerpf(0.22, WIDE - 0.04, k/7.0)
			rib.append(Vector3(cos(a)*r, sin(a)*r, DEEP*r*r/(WIDE*WIDE) - 0.10 - 0.16*(1.0 - k/7.0)))
		iron.pipe(rib, 0.026, 0.5, 6)
	iron.turned([Vector3(0.02, -0.62, 0), Vector3(0.30, -0.58, 1), Vector3(0.34, -0.20, 1), Vector3(0.24, -0.05, 0)], 0.5, 28)
	var focus := WIDE*WIDE/(4.0*DEEP)
	for i in range(3):
		var a := TAU*(i + 0.25)/3.0
		brass.pipe([Vector3(cos(a)*WIDE*0.86, sin(a)*WIDE*0.86, DEEP*0.74), Vector3(cos(a)*0.10, sin(a)*0.10, focus + 0.05)], 0.024, 0.6, 8)
	brass.turned([Vector3(0.02, focus + 0.28, 0), Vector3(0.12, focus + 0.24, 1), Vector3(0.14, focus + 0.02, 1), Vector3(0.20, focus - 0.10, 1), Vector3(0.13, focus - 0.02, 0)], 0.6, 24)
	for kit in [skin, iron, brass]:
		kit.frame = Transform3D.IDENTITY
	var back := stand*Vector3(0, 0, -0.45)
	iron.pipe([foot, foot + Vector3(0.7, 0.35, 0), back], 0.11, 0.5, 12)
	iron.pipe([foot + Vector3(0.25, -0.75, 0), back], 0.05, 0.5, 8)
	for z in [-0.6, 0.6]:
		iron.pipe([foot + Vector3(-0.1, 0.1, z), back], 0.05, 0.5, 8)
	_part(root, skin, Prime.metal(Color(0.62, 0.60, 0.56), 0.30, 0.52, 0.35, Color(0.74, 0.72, 0.68)))
	_part(root, iron, Prime.metal(Color(0.330, 0.262, 0.215), 0.80, 0.46, 0.8, Color(0.66, 0.58, 0.50), 0.5))
	_part(root, brass, Prime.bronze())
	var lamp := OmniLight3D.new()          # by its light the bowl can be seen in the shade
	lamp.position = stand*Vector3(0, 0, focus - 0.35)
	lamp.light_color = Color(1.0, 0.80, 0.55)
	lamp.light_energy = 0.5
	lamp.omni_range = 4.0
	root.add_child(lamp)
	return root

# ------------------------------------------------------------------------- drawing

func _shine(light: Dictionary, dock: Node3D, delta: float) -> void:
	if swarm == null:
		if int(light["collectors"]) == 0:
			return
		swarm = SunSwarm.new()
		dock.add_child(swarm)
	swarm.position = boom.position
	var way := (dock.global_basis.inverse()*sun).normalized()
	swarm.follow(int(light["collectors"]), boom.cups(), way, delta)
	boom.aim = swarm.middle

## dock: the dock's node; rock: the rock's; building: get_dock.
func follow(works: Dictionary, sim: Object, light: Vector3, dock: Node3D, rock: Node3D, building: Dictionary, delta: float) -> void:
	info = works
	sun = light
	clock += delta
	visible = not works.is_empty() and dock != null and rock != null
	if not visible:
		looking = -1
		return
	if not viewing():
		looking = -1
	while diggers.size() < int(works["diggers"]):
		diggers.append(_digger())
	for i in range(diggers.size()):
		diggers[i]["root"].visible = i < int(works["diggers"])
		if diggers[i]["root"].visible:
			_crawl(i, sim, dock, rock, delta)
	_leave(dock, building)
	_visit(sim, rock)
	if dish == null and bool(works.get("ear", false)):
		dish = _dish(float(building["ring_m"]))
		dock.add_child(dish)
		dish.position = Vector3(0, float(building["ring_up_m"]), 0)
	if dish != null:
		dish.visible = bool(works.get("ear", false))
	if hall == null and bool(works.get("factory", {}).get("built", false)) and dock != null:
		hall = _hall(float(building["ring_m"]))
		dock.add_child(hall)
		hall.position = Vector3(0, float(building["ring_up_m"]), 0)
	if hall != null:
		var stand := int(works["factory"].get("silos_built", 0))
		while silos.size() < stand:
			silos.append(_silo(float(building["ring_m"]), silos.size()))
			hall.add_child(silos[-1])
		for i in range(silos.size()):
			silos[i].visible = i < stand
		hall.visible = bool(works.get("factory", {}).get("built", false))
		hall_glow.light_energy = 3.2 + 1.6*absf(sin(clock*7.0)*sin(clock*2.3)) if works["making"] != "" else 2.0
	if room == null and int(works.get("center", {}).get("level", 0)) > 0:
		room = ControlRoom.new()
		dock.add_child(room)
	if room != null:
		room.position = Vector3(0, float(building["ring_up_m"]), 0)
		room.follow(works["center"], works, float(building["ring_m"]), delta)
	if boom == null and int(works.get("station", {}).get("places", 0)) > 0:
		boom = StationBoom.new()
		dock.add_child(boom)
	if boom != null:
		boom.position = Vector3(0, float(building["ring_up_m"]), 0)
		boom.follow(works["station"], at_tug, tug_ask, float(building["ring_m"]), delta)
		_shine(works["station"]["sun"], dock, delta)
	if freighters == null:
		freighters = Freighters.new()
		add_child(freighters)
	freighters.follow(works, dock, float(building["ring_up_m"]), body_id if viewing() else "", _beside(), delta)

## To and fro over its own patch, square to the ground under it. On its way, or under the
## player's hand, it is exactly where native has it.
func _crawl(i: int, sim: Object, dock: Node3D, rock: Node3D, delta: float) -> void:
	var m := diggers[i]
	var one: Dictionary = info["fleet"][i]
	var way: Vector3 = one["way"]
	var driven := int(at_wheel.get("which", -1)) == i
	var works := not driven and not bool(one["away"])
	m["busy"] = move_toward(float(m.get("busy", 1.0)), 1.0 if works else 0.0, delta*0.7)
	var busy := smoothstep(0.0, 1.0, float(m["busy"]))
	var phase := clock*0.045 + PHASES[i]
	var home := rock.global_transform.affine_inverse()
	var middle: PackedFloat32Array = sim.get_rock_surface(PackedVector3Array([way]))
	var on := way*middle[0]
	var here := rock.global_transform*on + (dock.global_basis.x*sin(phase)*1.5 + dock.global_basis.z*sin(phase*0.37)*0.6)*busy*_room(i, on, sim)
	var ahead := dock.global_basis.x*signf(cos(phase))
	var was: Vector3 = m.get("was", on)
	m["was"] = on
	if driven:
		ahead = (rock.global_basis*(at_wheel["nose"] as Vector3)).normalized()
	elif not works and on.distance_to(was) > 0.001:
		ahead = (rock.global_basis*(on - was)).normalized()
	var ways := PackedVector3Array()
	var side := ahead.cross(dock.global_basis.y)
	for off in [ahead*0.6, -ahead*0.6 + side*0.5, -ahead*0.6 - side*0.5]:
		ways.append((home*(here + off)).normalized())
	var r: PackedFloat32Array = sim.get_rock_surface(ways)
	var a := rock.global_transform*(ways[0]*r[0])
	var b := rock.global_transform*(ways[1]*r[1])
	var c := rock.global_transform*(ways[2]*r[2])
	var up := (b - a).cross(c - a).normalized()
	if up.dot(dock.global_basis.y) < 0.0:
		up = -up
	var to := (a - (b + c)*0.5).normalized()
	var root: Node3D = m["root"]
	var want := Basis.looking_at(to, up)
	var turn := want.get_rotation_quaternion()
	if root.has_meta("set"):
		turn = root.global_basis.get_rotation_quaternion().slerp(turn, clampf(delta*(6.0 if driven else 2.0 if not works else 0.8), 0.0, 1.0))
	root.set_meta("set", true)
	root.global_transform = Transform3D(Basis(turn).scaled(Vector3.ONE*1.25), (a + b*0.5 + c*0.5)/2.0 - up*0.05)
	if works:
		(m["drum"] as Node3D).rotation.x -= delta*3.2
	(m["grit"] as GPUParticles3D).emitting = works

## How much of its patch it has to itself: boulders may stand close by.
func _room(i: int, on: Vector3, sim: Object) -> float:
	var m := diggers[i]
	if m.get("room_at", Vector3.INF).distance_to(on) > 0.3:
		m["room_at"] = on
		var clear := 9.0
		var ways := PackedVector3Array()
		for b in _field(sim)["boulders"]:
			ways.append(b["way"])
		var far: PackedFloat32Array = sim.get_rock_surface(ways)
		for k in range(ways.size()):
			clear = minf(clear, on.distance_to(ways[k]*far[k]) - float(field["boulders"][k]["size_m"]) - 1.0)
		m["room"] = clampf(clear/1.6, 0.0, 1.0)
	return float(m["room"])

func _field(sim: Object) -> Dictionary:
	if field.is_empty():
		field = sim.get_dock_field()
	return field

## On a mast behind its lamps, over the drum.
func digger_eye(i: int) -> Transform3D:
	var root: Node3D = diggers[i]["root"]
	var frame := root.global_basis.orthonormalized()
	var at := root.global_transform*Vector3(0.24, 1.62, 0.55)
	return Transform3D(Basis.looking_at(frame*Vector3(-0.03, -0.30, -1.0), frame.y), at)

## Low on the dock, turned to a digger at work.
func foot_eye(dock: Node3D, rock: Node3D, sim: Object) -> Transform3D:
	var m: Node3D = diggers[mini(newest, diggers.size() - 1)]["root"]
	var on := dock.global_transform.affine_inverse()*m.global_position
	var side := signf(on.x) if absf(on.x) > 1.0 else 1.0
	var ahead := dock.global_basis.inverse()*-m.global_basis.z.normalized()
	# In front of it and to one side, so that the drum shows.
	var off := (ahead*2.5 + Vector3(0, 0, 1.9)) if absf(ahead.x) > 0.3 else Vector3(-side*2.9, 0, 1.4)
	var at := dock.global_transform*(on + Vector3(off.x, 1.35, off.z))
	# Never lower than 1.3 m over the ground there.
	var out := rock.global_transform.affine_inverse()*at
	var ground: PackedFloat32Array = sim.get_rock_surface(PackedVector3Array([out.normalized()]))
	at = rock.global_transform*(out.normalized()*maxf(out.length(), ground[0] + 1.3))
	at = dock.global_transform.affine_inverse()*at      # the dock moves, so the place is kept in its axes
	if not eye_at.is_finite() or eye_at.distance_to(at) > 12.0:
		eye_at = at
	eye_at = eye_at.lerp(at, 0.01)          # it swings round after a turn, and never jumps
	at = dock.global_transform*eye_at
	return Transform3D(Basis.looking_at(m.global_position + dock.global_basis.y*0.75 - at, dock.global_basis.y), at)

## The first minutes of the way out, up from between the dock's arms.
func _leave(dock: Node3D, building: Dictionary) -> void:
	var gone := INF
	for p in info["probes"]:
		if int(p["at"]) < 0 and int(p["to"]) >= 0:
			gone = minf(gone, float(p["way_s"]) - float(p["left_s"]))
	var waits: bool = info["probes"].any(func(p): return int(p["at"]) < 0 and int(p["to"]) < 0)
	if gone > AWAY_S and not waits:
		if leaving != null:
			leaving.hide()
		return
	if leaving == null:
		leaving = _surveyor()
	leaving.show()
	var t := gone if gone <= AWAY_S else 0.0
	var from := Vector3(0, float(building["ring_up_m"]), 0.2)
	var out := Vector3(0.10, 0.62, 1.0).normalized()
	leaving.global_transform = Transform3D(dock.global_basis*Basis.looking_at(Vector3(0, 0, 1).slerp(out, smoothstep(0.0, 14.0, t)), Vector3.UP), dock.global_transform*(from + out*0.03*t*t))
	var jet: OmniLight3D = leaving.get_node("Jet")
	jet.visible = t > 0.5 and t < 60.0
	jet.light_energy = 2.0 + 0.5*sin(clock*37.0)

## The ground of a place, in flight axes round its middle: the same lumps the hull touches.
static func ground(sim: Object, rock: Node3D, place: int, id: String) -> Node3D:
	var look: Dictionary = LOOKS[id]
	var out := Node3D.new()
	out.name = "Visited"
	for lobe in sim.get_place_lobes(place):
		var lump: Node3D = (rock as SpaceRock).like(lobe["stretch"], look["tint"], float(look["ice"]), float(look["metal"]))
		lump.transform = Transform3D(lobe["turn"], lobe["middle_m"])
		out.add_child(lump)
	return out

func _visit(ways_of: Object, rock: Node3D) -> void:
	if not viewing():
		if body != null:
			body.hide()
			at_work.hide()
		return
	var b: Dictionary = info["bodies"][int(info["probes"][looking]["at"])]
	var look: Dictionary = LOOKS[b["id"]]
	if body == null or body_id != b["id"]:
		if body != null:
			body.queue_free()
			held_on = null
		body_id = b["id"]
		body = ground(ways_of, rock, int(info["probes"][looking]["at"]), body_id)
		add_child(body)
	if at_work == null:
		at_work = _surveyor()
		at_work.get_node("Jet").hide()
	body.show()
	at_work.show()
	var span: float = 0.5*float(b["across_m"])
	# Lit from the side, where ground shows its shape. The body turns under the eye.
	var level := sun.cross(Vector3.UP).normalized().rotated(sun, float(look["roll"]))
	var way := sun.rotated(level, deg_to_rad(float(look["phase"])))
	body.global_transform = Transform3D(Basis(sun.cross(way).normalized(), clock*0.006 + 0.8), FAR)
	var at := FAR + way*span*float(look["away"])
	at_work.global_transform = Transform3D(Basis.looking_at(FAR - at, sun.cross(way).normalized()), at)

## Where a freighter works on the body in view: nose to the ground, on the side the eye sees when
## it comes there. From then on it holds on, and goes round with the body.
func _beside() -> Transform3D:
	var working: bool = viewing() and at_work != null and info["freighters"].any(func(f): return f["leg"] == "dig" and info["bodies"][int(f["body"])]["id"] == body_id)
	if not working:
		held_on = null
		return Transform3D.IDENTITY
	if held_on == null:
		var eye := at_work.global_transform
		var toward := (eye.origin - FAR).normalized()
		var way := body.global_basis.inverse()*(toward*0.80 - eye.basis.x*0.16 + eye.basis.y*0.62).normalized()
		var up := body.global_basis.inverse()*eye.basis.x
		held_on = Transform3D(Basis.looking_at(-way.slerp(-up, 0.12), up), way*(_ground_at(way) + 5.2))
	return body.global_transform*(held_on as Transform3D)

## Metres from the middle of the body to its ground, this way.
func _ground_at(way: Vector3) -> float:
	var best := -1.0
	var out := 0.0
	for lump in body.get_children():
		for part in lump.get_children():
			if not part is MeshInstance3D:
				continue
			var set_by: Transform3D = lump.transform*part.transform
			for s in range(part.mesh.get_surface_count()):
				for v in part.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
					var at: Vector3 = set_by*v
					var near := at.normalized().dot(way)
					if near > best:
						best = near
						out = at.length()
	return out

## From its stalk, over one wing.
func eye() -> Transform3D:
	var t := at_work.global_transform
	var at := t*Vector3(-0.95, 0.80, 1.35)
	return Transform3D(Basis.looking_at(FAR - at + t.basis*Vector3(0.10, -0.13, 0)*at.distance_to(FAR), t.basis.y), at)
