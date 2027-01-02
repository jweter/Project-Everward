extends Node3D
## The yard behind the dock (docs/SHIPYARD_MK1.md): a gantry with a rail deck on it, the builder
## bot that drives there, and the heavy ship under it. Native says what is ordered, paid and how
## far it is; this draws it. Axes: +x away from the dock, +y up from the rock, -z where the nose points.
const Parts := preload("res://earned_eye/yard_parts.gd")
const HeavyShip := preload("res://earned_eye/heavy_ship.gd")
const BuilderBot := preload("res://earned_eye/builder_bot.gd")
const DrawnShip := preload("res://earned_eye/drawn_ship.gd")
const SwarmRack := preload("res://earned_eye/swarm_rack.gd")
const MODULES := HeavyShip.ORDER
const WORDS := {"bot":"Builder bot", "spine":"Spine", "hold":"Cargo containers", "port":"Port drill arm", "starboard":"Starboard drill arm", "cooler":"Radiators", "refinery":"Refinery", "bridge":"Bridge", "engine":"Engine"}
const SHORT := {"bot":"the builder bot", "spine":"the spine", "hold":"the cargo containers", "port":"the port drill arm", "starboard":"the starboard drill arm", "cooler":"the radiators", "refinery":"the refinery", "bridge":"the bridge", "engine":"the engine"}
const DECK := 3.45                        # the top of the rails
const DECK_Z := Vector2(-6.6, 11.4)
const RACK_Z := 9.6                       # where its tools hang
const LOOKS := ["the whole yard", "the builder bot", "what its bridge sees", "the ship you designed", "your swarm"]
const FIRE_S := 14.0                      # the first burn

var info: Dictionary = {}                 # get_yard
var ship: HeavyShip
var bot: BuilderBot
var gantry: Node3D
var arc: OmniLight3D
var spark: MeshInstance3D
var beam: MeshInstance3D                  # the inspection light
var hoist: MeshInstance3D
var lamps: Array[OmniLight3D] = []
var rack: SwarmRack                      # many very small ones of one drawing (docs/SWARM_MK1.md)
var own: DrawnShip                        # the player's own design, in the berth beside the yard
var helpers: Array[Node3D] = []           # what the bot sends over there
var pick := ""                            # the module that the desk shows as a drawing in light
var look := 0                             # 0 the whole yard, 1 the bot, 2 out of the bridge
var clock := 0.0
var doing := ""                           # what the bot is at, in a word or two
var burn := 0.0                           # seconds left of the first burn
var was_whole := false
var fresh := true
var _shown: Dictionary = {}
var _grounded := false

func _init() -> void:
	name = "Shipyard"

func laid_out() -> bool:
	return bool(info.get("laid_out", false))

func on(id: String) -> bool:
	for p in info.get("parts", []):
		if p["id"] == id:
			return bool(p["on"])
	return false

static func part(yard: Dictionary, id: String) -> Dictionary:
	for p in yard.get("parts", []):
		if p["id"] == id:
			return p
	return {}

static func ship_name(yard: Dictionary) -> String:
	return String(yard.get("name", "")) if String(yard.get("name", "")) != "" else "the heavy ship"

static func berth_line(yard: Dictionary) -> String:
	var b: Dictionary = yard.get("berth", {})
	if b.is_empty():
		return ""
	var name_ := String(b["drawing"]["name"])
	if b["ready"]:
		return "%s %s is ready in its berth" % [name_, b["version"]] if b["refit"] else "%s is ready in its berth" % name_
	return "%s%s: %.0f%%%s" % [name_, " becomes %s" % b["version"] if b["refit"] else ", your own design", 100.0*float(b["share"]), ".  " + String(b["waits_for"]) if String(b["waits_for"]) != "" else ""]

static func swarm_line(yard: Dictionary) -> String:
	var s: Dictionary = yard.get("swarm", {})
	if s.is_empty():
		return ""
	var name_ := "Swarm of %d × %s" % [int(s["count"]), String(s["drawing"]["name"])]
	if s["ready"]:
		return name_ + (", tanks %.0f%% full" % floorf(100.0*float(s["gas"])) if float(s["gas"]) < 0.995 else ", ready to go along")
	return "%s: %.0f%%%s" % [name_, 100.0*float(s["share"]), ".  " + String(s["waits_for"]) if String(s["waits_for"]) != "" else ""]

## What goes on there, in a sentence; "" when nothing does.
static func line(yard: Dictionary) -> String:
	if yard.is_empty():
		return ""
	if String(yard["making"]) != "":
		return "%s, %.0f%%" % [WORDS[yard["making"]], 100.0*float(yard["make_share"])]
	if String(yard["next"]) != "":
		return "%s waits. %s" % [WORDS[yard["next"]], yard["waits_for"]]
	return ""

func follow(yard: Dictionary, sim: Object, place_: int, rock: Node3D, axes: Basis, delta: float) -> void:
	info = yard
	if not on("bot") and bot != null:
		bot.hide()
		bot.queue_free()
		bot = null
		doing = ""
		look = 0
		arc.hide()
		beam.hide()
		hoist.hide()
	visible = laid_out()
	if not visible:
		return
	if gantry == null:
		_gantry(sim, place_, rock, axes)
	if ship == null:
		ship = HeavyShip.new()
		add_child(ship)
	clock += delta
	var making := String(info["making"])
	if on("bot") and bot == null:
		bot = BuilderBot.new()
		add_child(bot)
		bot.position = Vector3(0, DECK, RACK_Z - 2.0)
		bot.goals = [bot.position + Vector3(-1.2, 2.0, -1.8), bot.position + Vector3(1.2, 2.0, -1.8)]
	var there := {}
	for id in MODULES:
		there[id] = on(id)
		var share := 1.0 if there[id] else float(info["make_share"]) if making == id else 0.0
		var drawn: bool = pick == id and not there[id] and making != id
		if share > 0.0 or drawn or ship.has(id):
			var mark := [snappedf(share, 0.0001), drawn]
			if _shown.get(id, []) != mark:
				ship.show_module(id, share, drawn)
				_shown[id] = mark
	if not _grounded:
		for id in ["port", "starboard"]:
			ship.tips[id] = _ground(sim, place_, rock, axes, Vector3(-3.9 if id == "port" else 3.9, 0, -8.2))
		_grounded = true
	var whole := bool(info["whole"])
	if whole and not was_whole and not fresh:
		burn = FIRE_S
	was_whole = whole
	fresh = false
	burn = maxf(0.0, burn - delta)
	ship.fired = smoothstep(0.0, 2.5, FIRE_S - burn)*smoothstep(0.0, 3.0, burn) if burn > 0.0 else 0.0
	ship.step(there, delta)
	if bot != null:
		_work(making, delta)
	_berth(sim, delta)
	_rack(sim)

## The rack hangs between the yard and the berth, above both.
func _rack(sim: Object) -> void:
	var s: Dictionary = info.get("swarm", {})
	if s.is_empty() or s["stage"] != "dock":
		if rack != null:
			rack.queue_free()
			rack = null
			if look == 4:
				look = 0
		return
	if rack == null:
		rack = SwarmRack.new()
		add_child(rack)
	if rack.drawing != s["drawing"] or rack.count != int(s["count"]):
		rack.show_swarm(sim, s["drawing"], int(s["count"]), float(s["long_m"]))
		rack.position = Vector3(7.4, 8.2 + 0.5*rack.size.y, 0.0)
	rack.grow(floori(float(s["share"])*rack.count + 1.0e-6))

## The berth lies on the far side of the yard from the dock, higher and farther out for a large ship.
func _berth(sim: Object, delta: float) -> void:
	var b: Dictionary = info.get("berth", {})
	if b.is_empty():
		if own != null:
			own.queue_free()
			own = null
			for h in helpers:
				h.queue_free()
			helpers.clear()
			if look == 3:
				look = 0
		return
	if own == null:
		own = DrawnShip.new()
		add_child(own)
		own.learn(sim)
		for i in range(2):
			helpers.append(_helper())
	if own.drawing != b["drawing"] or own.get_meta("fresh", []) != b["fresh"]:
		own.set_meta("fresh", b["fresh"])
		own.show_drawing(b["drawing"])
		own.position = Vector3(float(b["side_m"]), float(b["up_m"]), 0.0)
	own.grow(float(b["share"]), b["fresh"], not b["new_form"])
	var part := own.in_hand()
	var busy := part != null and String(b["waits_for"]) == ""
	for i in range(helpers.size()):
		var h := helpers[i]
		h.visible = part != null
		if part == null:
			continue
		var big := own.scale.x
		var turn := clock*0.35 + PI*i
		var middle := own.transform*(part.transform*Vector3(0, 0, 0.9))
		var want := middle + Vector3(cos(turn)*(2.3*big + 0.9), sin(turn)*(2.3*big + 0.9), 0.7*sin(clock*0.5 + i*2.0))
		h.position = h.position.lerp(want, 1.0 - exp(-1.6*delta)) if delta < 0.5 and h.position != Vector3.ZERO else want
		h.transform.basis = Basis.looking_at((middle - h.position).normalized(), Vector3.BACK).scaled(Vector3.ONE*1.7)
		var weld: OmniLight3D = h.get_node("Weld")
		weld.visible = busy and sin(clock*(1.7 + i*0.6)) > -0.3
		weld.light_energy = 2.0 + 4.0*absf(sin(clock*53.0 + i)*sin(clock*19.0))

## A small flyer with a lamp and a welding arm.
func _helper() -> Node3D:
	var n := Parts.node(self, "Helper")
	var l := Parts.Lump.new()
	l.box("plate", Vector3.ZERO, Vector3(0.42, 0.30, 0.55), Basis.IDENTITY, 0.06)
	l.box("gold", Vector3(0, 0.16, 0.05), Vector3(0.30, 0.05, 0.34), Basis.IDENTITY, 0.02)
	l.drum("dark", Vector3(0, 0, -0.30), Vector3.FORWARD, 0.11, 0.08, 16)
	l.bar("bare", Vector3(0.14, -0.10, -0.2), Vector3(0.05, -0.14, -0.78), 0.028, 8)
	for s in [-1.0, 1.0]:
		l.box("dark", Vector3(s*0.30, 0, 0.1), Vector3(0.14, 0.14, 0.3), Basis.IDENTITY, 0.03)
		l.box("lamp", Vector3(s*0.15, 0.06, -0.285), Vector3(0.05, 0.05, 0.02))
	l.done(n)
	var weld := OmniLight3D.new()
	weld.name = "Weld"
	weld.position = Vector3(0.05, -0.14, -0.84)
	weld.light_color = Color(0.72, 0.84, 1.0)
	weld.omni_range = 6.0
	var ball := SphereMesh.new()
	ball.radius = 0.045
	ball.height = 0.09
	var dot := MeshInstance3D.new()
	dot.mesh = ball
	dot.material_override = Parts.light(Color(0.85, 0.93, 1.0), 40.0)
	dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	weld.add_child(dot)
	n.add_child(weld)
	return n

## The point of the ground straight below a place of the yard, in the yard's axes.
func _ground(sim: Object, place_: int, rock: Node3D, axes: Basis, at: Vector3) -> Vector3:
	var far := global_transform*at - rock.global_position
	var way := (axes.inverse()*far).normalized()
	var deep: PackedFloat32Array = sim.get_place_surface(place_, PackedVector3Array([way]))
	# Once more, straight down from there rather than towards the rock's middle.
	var hit := global_transform.affine_inverse()*(rock.global_position + axes*way*deep[0])
	far = global_transform*Vector3(at.x, hit.y, at.z) - rock.global_position
	way = (axes.inverse()*far).normalized()
	deep = sim.get_place_surface(place_, PackedVector3Array([way]))
	return global_transform.affine_inverse()*(rock.global_position + axes*way*deep[0])

## Two portals with their feet in the rock, and the deck that lies on them.
func _gantry(sim: Object, place_: int, rock: Node3D, axes: Basis) -> void:
	gantry = Parts.node(self, "Gantry")
	var l := Parts.Lump.new()
	var long := DECK_Z.y - DECK_Z.x
	var mid := (DECK_Z.x + DECK_Z.y)*0.5
	for s in [-1.0, 1.0]:
		l.box("plate", Vector3(s*0.58*BuilderBot.SIZE, DECK - 0.08, mid), Vector3(0.46, 0.16, long), Basis.IDENTITY, 0.03)
		l.box("gold", Vector3(s*(0.58*BuilderBot.SIZE + 0.28), DECK - 0.04, mid), Vector3(0.07, 0.26, long), Basis.IDENTITY, 0.02)
		l.box("dark", Vector3(s*0.58*BuilderBot.SIZE, DECK - 0.30, mid), Vector3(0.22, 0.30, long), Basis.IDENTITY, 0.03)
	for i in range(13):
		var z := lerpf(DECK_Z.x + 0.2, DECK_Z.y - 0.2, i/12.0)
		l.box("dark", Vector3(0, DECK - 0.34, z), Vector3(2.3, 0.14, 0.16), Basis.IDENTITY, 0.02)
		if i % 3 == 1:
			l.box("lamp", Vector3(1.42, DECK - 0.10, z), Vector3(0.04, 0.08, 0.34))
			l.box("lamp", Vector3(-1.42, DECK - 0.10, z), Vector3(0.04, 0.08, 0.34))
	for z in [0.6, 9.4]:
		for s in [-1.0, 1.0]:
			var top := Vector3(s*5.7, DECK + 0.1, z)
			Parts.lattice(l, Vector3(s*1.2, DECK - 0.45, z), Vector3(s*5.9, DECK - 0.45, z), 0.55, 0.62, 5, "plate", 0.07)
			var foot := _ground(sim, place_, rock, axes, Vector3(s*6.4, 0, z))
			Parts.lattice(l, top, foot + Vector3(0, -0.4, 0), 0.62, 0.62, 12, "plate", 0.075)
			l.box("gold", top + Vector3(0, 0.12, 0), Vector3(1.0, 0.26, 1.0), Basis.IDENTITY, 0.05)
			l.box("dark", foot + Vector3(0, 0.15, 0), Vector3(1.9, 0.5, 1.9), Basis.IDENTITY, 0.12)
			for a in [0.0, PI*0.5, PI, PI*1.5]:
				l.bar("bare", foot + Vector3(cos(a + 0.78)*1.1, 0.5, sin(a + 0.78)*1.1), foot + Vector3(cos(a + 0.78)*1.3, -1.2, sin(a + 0.78)*1.3), 0.08, 8)
			l.box("lamp", top + Vector3(-s*0.52, 0.02, 0), Vector3(0.05, 0.16, 0.5))
		# What the ship hangs from.
		for s in [-1.0, 1.0]:
			l.bar("bare", Vector3(s*1.25, DECK - 0.7, z - 1.2), Vector3(s*1.05, 1.0, z - 1.2), 0.035, 7)
	# The rack where the tools hang, at the stern's end.
	l.box("dark", Vector3(1.75, DECK + 0.9, RACK_Z), Vector3(0.22, 1.9, 2.6), Basis.IDENTITY, 0.05)
	l.box("orange", Vector3(1.62, DECK + 1.78, RACK_Z), Vector3(0.10, 0.10, 2.6), Basis.IDENTITY, 0.02)
	l.done(gantry)
	for i in range(BuilderBot.TOOLS.size()):
		var n := Parts.node(gantry, "Spare")
		n.transform = Transform3D(Basis(Vector3.RIGHT, -PI*0.5).scaled(Vector3.ONE*BuilderBot.SIZE*1.25), Vector3(1.40, DECK + 1.62, RACK_Z - 1.0 + 0.5*i))
		BuilderBot._tool(BuilderBot.TOOLS[i], n)
	for at in [Vector3(-5.2, 3.2, 0.6), Vector3(5.2, 3.2, 0.6), Vector3(-5.0, 3.2, 9.4), Vector3(0, 5.6, -5.0)]:
		var lamp := OmniLight3D.new()
		lamp.position = at
		lamp.light_color = Color(1.0, 0.94, 0.86)
		lamp.light_energy = 2.6
		lamp.omni_range = 15.0
		gantry.add_child(lamp)
		lamps.append(lamp)
	arc = OmniLight3D.new()
	arc.light_color = Color(0.72, 0.84, 1.0)
	arc.omni_range = 7.0
	arc.hide()
	add_child(arc)
	var ball := SphereMesh.new()
	ball.radius = 0.055
	ball.height = 0.11
	spark = MeshInstance3D.new()
	spark.mesh = ball
	spark.material_override = Parts.light(Color(0.85, 0.93, 1.0), 40.0)
	spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arc.add_child(spark)
	arc.add_child(_sparks())
	var sheet := CylinderMesh.new()
	sheet.top_radius = 0.02
	sheet.bottom_radius = 0.34
	sheet.height = 1.0
	beam = MeshInstance3D.new()
	beam.mesh = sheet
	var ray := StandardMaterial3D.new()
	ray.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ray.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ray.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ray.albedo_color = Color(0.25, 0.65, 0.95, 0.35)
	beam.material_override = ray
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.hide()
	add_child(beam)
	var rope := CylinderMesh.new()
	rope.top_radius = 0.03
	rope.bottom_radius = 0.03
	rope.height = 1.0
	hoist = MeshInstance3D.new()
	hoist.mesh = rope
	hoist.material_override = Parts.dress("bare")
	hoist.hide()
	add_child(hoist)

static func _sparks() -> GPUParticles3D:
	var out := GPUParticles3D.new()
	out.amount = 60
	out.lifetime = 0.9
	var motion := ParticleProcessMaterial.new()
	motion.direction = Vector3(0, 1, 0)
	motion.spread = 75.0
	motion.initial_velocity_min = 1.0
	motion.initial_velocity_max = 4.5
	motion.gravity = Vector3.ZERO          # next to no weight here: they fly on
	motion.scale_min = 0.4
	motion.scale_max = 1.0
	out.process_material = motion
	var crumb := SphereMesh.new()
	crumb.radius = 0.014
	crumb.height = 0.028
	crumb.radial_segments = 5
	crumb.rings = 2
	crumb.material = Parts.light(Color(1.0, 0.72, 0.38), 22.0)
	out.draw_pass_1 = crumb
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out

## Lump by lump: it fetches one, lowers it in, fastens and welds it, and looks it over.
func _work(making: String, delta: float) -> void:
	var at := bot.position
	var goal_z := RACK_Z - 2.0
	var hands: Array[Vector3] = [Vector3(-1.15, 2.0 + 0.05*sin(clock*0.7), -2.3), Vector3(1.15, 2.2 + 0.05*cos(clock*0.6), -2.3)]
	var busy := false
	arc.hide()
	beam.hide()
	hoist.hide()
	doing = "rests" if making == "" else ""
	if making in MODULES:
		var all: Array = ship.lumps[making]
		var t := clampf(float(info["make_share"]), 0.0, 0.9999)*all.size()
		var i := int(t)
		var into := t - i
		var lump: Node3D = all[i]
		var spot: Vector3 = ship.work[making][i]
		goal_z = clampf(spot.z, DECK_Z.x + 1.5, DECK_Z.y - 1.5)
		var high := 0.0
		if into < 0.14:
			doing = "fetches the next piece"
			goal_z = RACK_Z - 1.2
			bot.take(0, "gripper")
			bot.take(1, "gripper")
			hands = [Vector3(1.6, 1.3, -0.4), Vector3(1.9, 1.3, 0.9)]
		else:
			busy = true
			ship.show_lump(making, i)
			high = 4.6*(1.0 - smoothstep(0.14, 0.34, into))
			if making in ["port", "starboard"]:
				high = 0.0
			elif spot.y < 2.0:
				high = -high*0.9
			lump.position = Vector3(0, high, 0)
			var near := spot - Vector3(at.x, DECK, at.z)
			var sway := Vector3(sin(clock*1.1)*0.45, 0.0, cos(clock*0.8)*0.45)
			hands = [near + Vector3(-0.45, 0.25, 0.35), near + sway*0.5]
			if into < 0.34:
				doing = "lowers it into place" if high >= 0.0 else "draws it up into place"
				bot.take(0, "gripper")
				bot.take(1, "gripper")
				hands = [near + Vector3(-0.6, 0.8, 0), near + Vector3(0.6, 0.8, 0)]
				if absf(high) > 0.1 and high > 0.0:
					hoist.show()
					_stretch(hoist, Vector3(spot.x, DECK + 6.0, spot.z), spot + Vector3(0, high, 0))
			elif into < 0.52:
				doing = "bolts it down"
				bot.take(0, "gripper")
				bot.take(1, "fastener")
			elif into < 0.64:
				doing = "trims the edges"
				bot.take(0, "gripper")
				bot.take(1, "cutter")
			elif into < 0.88:
				doing = "welds the seams"
				bot.take(0, "gripper")
				bot.take(1, "welder")
				arc.visible = sin(clock*2.3) > -0.7 and absf(at.z - goal_z) < 0.6
				arc.light_energy = 3.0 + 5.0*absf(sin(clock*61.0)*sin(clock*23.0))
			else:
				doing = "checks the work"
				bot.take(0, "gripper")
				bot.take(1, "eye")
				beam.visible = absf(at.z - goal_z) < 0.6
	if burn > 0.0:
		doing = "stands clear of the engine"
		goal_z = DECK_Z.x + 1.5
	# Time may jump: then it simply stands where it should.
	var moved := move_toward(at.z, goal_z, delta*(2.2 if delta < 0.5 else 1e6)) - at.z
	bot.position.z += moved
	var still := absf(bot.position.z - goal_z) < 0.05
	for k in range(2):
		var want: Vector3 = hands[k] if still or not busy else Vector3(-1.15 + 2.3*k, 2.1, -2.2)
		bot.goals[k] = bot.goals[k].lerp(bot.position + want, 1.0 - exp(-3.0*delta))
	bot.step(delta, busy and still, moved)
	var tip := bot.tip(1)
	if arc.visible:
		arc.position = tip
	if beam.visible:
		var way := (bot.goals[1] - bot.position).normalized()
		_stretch(beam, tip, tip + (way + Vector3(0, -1.2, 0)).normalized()*1.5)

## Lays an upright cylinder of length one between two points.
static func _stretch(n: Node3D, a: Vector3, b: Vector3) -> void:
	var way := b - a
	var up := -way.normalized()
	var x := up.cross(Vector3.BACK if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	n.transform = Transform3D(Basis(x, up*way.length(), x.cross(up)), (a + b)*0.5)

# ------------------------------------------------------------------- the yard's eye

## The ship from ahead and to port, as it was first drawn; the whole of it, or the bot at its work.
func eye(aside := 0.0) -> Transform3D:
	var at := Vector3(-16.5 + 0.7*sin(clock*0.05), 4.0 + 0.4*sin(clock*0.037), -18.5)
	var to := Vector3(0.6, -2.7, -0.6)
	if look == 3 and own != null:
		var far := maxf(own.long*own.scale.x, 7.0*own.scale.x + 2.0)
		if own.beams != null:          # round, and not long
			far = (own.long + 2.2*maxf(own.wide, own.tall))*own.scale.x + 1.0
		var way := Vector3(0.80 + 0.05*sin(clock*0.05), 0.34, -0.72)
		at = own.position + way*far*0.95
		to = own.position
	elif look == 4 and rack != null:
		at = rack.position + Vector3(0.86 + 0.05*sin(clock*0.05), 0.22, -0.62)*(maxf(1.5*rack.size.y, rack.size.z)*0.98 + 0.5)
		to = rack.position
	elif look == 2:
		at = Vector3(0.0, -1.75, -7.7)
		to = Vector3(0.0, -8.0, -12.5)
	elif look == 1 and bot != null:
		var b := bot.position
		at = b + Vector3(-5.6, 3.4 + 0.15*sin(clock*0.06), -6.4)
		to = b + Vector3(0.2, 1.4, 0.3)
	elif burn > 0.0:
		var t := smoothstep(0.0, 4.0, FIRE_S - burn)*smoothstep(0.0, 2.0, burn)
		at = at.lerp(Vector3(-17.0, 5.0, 19.0), t)
		to = to.lerp(Vector3(0, 0, 5.0), t)
	var from := global_transform*at
	var basis_ := Basis.looking_at(global_transform*to - from, global_basis.y)
	return Transform3D(basis_*Basis(Vector3.UP, aside), from)

func fov() -> float:
	return 80.0 if look == 2 else 46.0 if look == 1 and bot != null else 50.0

func next_look() -> int:
	var there := [true, bot != null, bot != null and on("bridge"), own != null, rack != null]
	for k in range(1, 5):
		if there[(look + k) % 5]:
			return (look + k) % 5
	return 0
