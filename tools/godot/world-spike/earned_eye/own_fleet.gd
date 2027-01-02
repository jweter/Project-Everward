extends Node3D
## The ships the player drew and had built, out of their berth (docs/SHIP_DESIGN_MK1.md): how they
## look out there, the one that is flown, the eye behind it, and the hoops round the rock.
## Native flies them. This node sits in the flight's own axes: ahead, left, up.
const DrawnShip := preload("res://earned_eye/drawn_ship.gd")
const MainEngine := preload("res://earned_eye/main_engine.gd")
const BELLS := {"engine":[Vector3.ZERO, 1.12], "twin":[Vector3(0, 0.92, 0), 0.84]}     # where on the part, and how wide
const NEXT := Color(1.0, 0.66, 0.24)
const LATER := Color(0.40, 0.78, 0.95)
const GreatHull := preload("res://earned_eye/great_hull.gd")
const TURN_IN := 3.2              # how fast the eye comes round behind the ship

class Ship:
	var body: DrawnShip
	var fires: Array = []          # MainEngine, one for each bell
	var puffs: Array = []          # {node, glow, at, push}: the small jets, in the ship's flight axes
	var long := 1.0
	var wide := 1.0
	var arms: Node3D               # of a hall, that hold it
	var reach := 0.0               # how far they have come, 0 to 1
	var held: Dictionary = {}      # where
	var held_at := Vector3.ZERO

var ships: Array = []
var all: Array = []               # get_own_ships
var wheel: Dictionary = {}        # get_own_wheel, empty while nobody flies one
var hoops: Array[MeshInstance3D] = []
var clock := 0.0
var behind := Basis.IDENTITY      # which way the eye looks, in the world
var fresh := true
var said := ""                    # what the last key came to, for a while
var said_s := 0.0
var flash := 0.0                  # just through a hoop
var was_passed := 0
var was_last := 0.0
var knock_s := 0.0
var was_bump := 0.0
var lamp: SpotLight3D             # of the small craft that carries the eye
var hall_lights: Array[OmniLight3D] = []
var unit := 1.0                   # of the scene round it, for a metre: another world is drawn small
var abroad := false               # at another world, where only what came along is near

func _init() -> void:
	name = "OwnFleet"

func flying() -> bool:
	return not wheel.is_empty()

func which() -> int:
	return int(wheel.get("which", -1))

func mine() -> Dictionary:
	return all[which()] if flying() and which() < all.size() else {}

func named(i: int) -> String:
	return String(all[i]["drawing"]["name"])

func say(words: String) -> void:
	said = words
	said_s = 4.0

func read(sim: Object) -> void:
	all = sim.get_own_ships() if sim.has_method("get_own_ships") else []
	wheel = sim.get_own_wheel() if not all.is_empty() else {}

## A lamp falls off with the scene's own measure, so a small scene needs a fainter one.
func _lit(l: Light3D, far_m: float, falls: float, power: float) -> void:
	l.light_energy = power*pow(unit, falls)
	if l is OmniLight3D:
		l.omni_range = far_m*unit
	else:
		l.spot_range = far_m*unit

func take(sim: Object, one: int) -> bool:
	var ok: bool = sim.fly_own_ship(one)
	read(sim)
	if ok:
		fresh = true
		said = ""
		was_passed = 0
		was_last = 0.0
		was_bump = 0.0
	return ok

# ------------------------------------------------------------------- how they look

func _make(sim: Object, d: Dictionary) -> Ship:
	var s := Ship.new()
	s.body = DrawnShip.new()
	add_child(s.body)
	s.body.learn(sim)
	s.body.show_drawing(d["drawing"])
	s.long = float(d["long_m"])
	s.wide = float(d["wide_m"])
	var kind: String = d["drawing"]["body"][-1]
	var last := DrawnShip.base(kind)
	if BELLS.has(last):
		var at: Vector3 = BELLS[last][0]
		var big := float(BELLS[last][1])/0.57
		for side in ([-1.0, 1.0] if at != Vector3.ZERO else [1.0]):
			var fire := MainEngine.new()
			s.body.body[-1].add_child(fire)
			fire.scale = Vector3.ONE*big
			fire.position = at*side + Vector3(0, 0, float(s.body.kinds[kind]["long_m"]) - MainEngine.MOUTH*big)
			fire.liner.hide()                # the drawn bell has its own
			fire.shine.omni_range = 26.0*float(d["drawing"]["size"])
			s.fires.append(fire)
	for k in range(s.body.outside.size()):
		if DrawnShip.base(d["drawing"]["outside"][k]["part"]) == "jets":
			for way in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
				s.puffs.append(_puff(s.body, s.body.outside[k], way))
	return s

static var _cone: ArrayMesh
func _puff(body: Node3D, jet: Node3D, way: Vector3) -> Dictionary:
	if _cone == null:
		_cone = MainEngine._cone(0.07, 0.42, 1.7)
	var n := MeshInstance3D.new()
	n.mesh = _cone
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow := ShaderMaterial.new()
	glow.shader = Shader.new()
	glow.shader.code = MainEngine.FIRE
	glow.set_shader_parameter("power", 1.5)
	glow.set_shader_parameter("edge", 1.5)
	n.material_override = glow
	jet.add_child(n)
	n.transform = Transform3D(Basis.looking_at(-way, Vector3.UP), Vector3.UP*0.36 + way*0.42)
	n.hide()
	var out: Vector3 = jet.basis.orthonormalized()*way
	return {"node":n, "glow":glow, "at":_flight(jet.position), "push":_flight(-out), "on":0.0}

## From the drawn ship's axes (right, up, back) to flight axes (ahead, left, up).
static func _flight(v: Vector3) -> Vector3:
	return Vector3(-v.z, -v.x, v.y)

func _hoop() -> MeshInstance3D:
	var hoop := MeshInstance3D.new()
	hoop.mesh = TorusMesh.new()
	hoop.mesh.rings = 96
	hoop.mesh.ring_segments = 8
	var dress := StandardMaterial3D.new()
	dress.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dress.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dress.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	dress.disable_fog = true
	hoop.material_override = dress
	hoop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hoop)
	return hoop

func follow(sim: Object, ask: Array, delta: float) -> void:
	read(sim)
	clock += delta
	said_s = maxf(0.0, said_s - delta)
	flash = maxf(0.0, flash - delta)
	knock_s = maxf(0.0, knock_s - delta)
	# Another save can hold another ship anywhere in the row: what stands from there on is made anew.
	var same := 0
	while same < mini(ships.size(), all.size()) and ships[same].body.drawing == all[same]["drawing"]:
		same += 1
	while ships.size() > same:
		var gone: Ship = ships.pop_back()
		gone.body.queue_free()
		if gone.arms != null:
			gone.arms.queue_free()
	while ships.size() < all.size():
		ships.append(_make(sim, all[ships.size()]))
	for i in range(ships.size()):
		var s: Ship = ships[i]
		var d: Dictionary = all[i]
		var turn := Basis(d["attitude"] as Quaternion)
		s.body.transform = Transform3D(Basis(-turn.y, turn.z, -turn.x)*float(d["drawing"]["size"]), d["centre_m"])
		var here := flying() and which() == i
		s.body.visible = not abroad or d["along"]
		_hold(s, d, s.body.visible and d.has("hall") and bool(d["still"]) and (not here or bool(wheel["held"])), delta)
		var push: Vector3 = ask[0] if here else Vector3.ZERO
		var spin: Vector3 = ask[1] if here else Vector3.ZERO
		if here and bool(ask[2]) or not here and not bool(d["still"]) and not bool(d["towed"]):
			push = (turn.inverse()*(d["velocity_mps"] as Vector3)*-1.0).limit_length(1.0)
			push.x = minf(push.x, 0.0) if not here else push.x
			spin = ((d["rate_rps"] as Vector3)*-8.0).limit_length(1.0)
		var gas := float(d["gas_kg"]) > 0.0
		for f in s.fires:
			f.follow(true, gas and push.x > 0.05, delta)
			f.glow.set_shader_parameter("heat", f.heat*0.5)      # the eye is right behind it
			if unit != 1.0:
				_lit(f.shine, 26.0*float(d["drawing"]["size"]), f.shine.omni_attenuation, f.shine.light_energy)
				_lit(f.wash, 90.0, f.wash.spot_attenuation, f.wash.light_energy)
		for p in s.puffs:
			var want := (p["push"] as Vector3).dot(Vector3(minf(push.x, 0.0), push.y, push.z)) + 0.6*(p["at"] as Vector3).normalized().cross(p["push"]).dot(spin)
			p["on"] = move_toward(p["on"], 1.0 if gas and want > 0.15 else 0.0, delta*9.0)
			p["node"].visible = p["on"] > 0.02
			if p["node"].visible:
				p["glow"].set_shader_parameter("strength", p["on"]*(0.85 + 0.15*sin(clock*71.0)))
				p["glow"].set_shader_parameter("beat", clock*3.0)
	_course()
	_light_hall()
	_watch(delta)

## The hall before the ship that is flown, or round one that lies there, is lit.
func _light_hall() -> void:
	var d := mine()
	if not d.has("hall_floor_m") or float(d["mouth_off_m"]) > 700.0:
		d = {}
		for one in all:
			if one.has("hall") and (not abroad or one["along"]):
				d = one
	while not d.is_empty() and hall_lights.size() < 2:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.86, 0.66)
		l.omni_range = 95.0
		l.omni_attenuation = 0.9
		l.light_energy = 5.0
		add_child(l)
		hall_lights.append(l)
	for i in range(hall_lights.size()):
		hall_lights[i].visible = not d.is_empty()
		_lit(hall_lights[i], 95.0, 0.9, 9.0 if abroad else 5.0)      # no glow of the rock comes in there
		if not d.is_empty():
			var size: Vector3 = d["hall_size_m"]
			hall_lights[i].position = (d["hall_floor_m"] as Vector3) + (d["hall_up"] as Vector3)*(size.y - 8.0) + (d["hall_through"] as Vector3)*size.x*(0.5 if i == 0 else -0.5)

## Four arms out of the floor of the hall, two at its bow and two at its stern.
func _hold(s: Ship, d: Dictionary, on: bool, delta: float) -> void:
	if not on:
		if s.arms != null:
			s.reach = move_toward(s.reach, 0.0, delta/1.2)
			if s.reach > 0.0 and d.has("hall_floor_m"):
				_arms(s)
			else:
				s.arms.queue_free()
				s.arms = null
		return
	if s.arms == null:
		s.arms = Node3D.new()
		add_child(s.arms)
		for i in range(4):
			for what in ["hull", "bronze", "pad", "pad", "lamp"]:
				var n := MeshInstance3D.new()
				n.mesh = _rod_mesh()
				n.material_override = GreatHull.dress(what) if what != "pad" else _pad()
				s.arms.add_child(n)
		s.reach = 0.0 if flying() and ships[which()] == s else 1.0
	elif s.reach >= 1.0 and s.held_at == d["centre_m"]:
		return
	s.reach = move_toward(s.reach, 1.0, delta/2.4)
	s.held = d
	s.held_at = d["centre_m"]
	_arms(s)

## They come up beside the ship, and then close on it.
func _arms(s: Ship) -> void:
	var d := s.held
	var up: Vector3 = d["hall_up"]
	var floor_m: Vector3 = d["hall_floor_m"]
	var nose := (Basis(d["attitude"] as Quaternion).x).normalized()
	var side := nose.cross(up).normalized() if absf(nose.dot(up)) < 0.95 else (d["hall_through"] as Vector3)
	var big := float(d["drawing"]["size"])
	var rise := smoothstep(0.0, 0.6, s.reach)
	var shut := smoothstep(0.55, 1.0, s.reach)
	var i := 0
	for a in [-1.0, 1.0]:
		for b in [-1.0, 1.0]:
			var end: Vector3 = (d["centre_m"] as Vector3) + nose*a*0.28*s.long + side*b*1.5*big
			var high := maxf((end - floor_m).dot(up), 0.5)
			var foot: Vector3 = end - up*high + side*b*(1.5 + 0.35*high)
			var open: Vector3 = end + side*b*(1.2 + 0.25*high)
			var tip := foot.lerp(open, rise).lerp(end, shut)
			var knee: Vector3 = foot.lerp(tip, 0.55) + side*b*(0.6 + 0.12*high)*rise
			var thick := 0.16 + 0.14*big
			var bits := [[foot, knee, thick*1.4], [knee, tip, thick], [tip - side*b*0.1, tip + side*b*0.16, thick*1.7], [foot, foot + up*0.4, thick*3.2], [foot + up*0.4, foot + up*0.46, thick*2.6]]
			for bit in bits:
				var way: Vector3 = bit[1] - bit[0]
				var long := maxf(way.length(), 0.01)
				var turn := Basis(Quaternion(Vector3.UP, way/long)) if way.length() > 0.01 else Basis.IDENTITY
				(s.arms.get_child(i) as Node3D).transform = Transform3D(turn*Basis.from_scale(Vector3(bit[2], long, bit[2])), ((bit[0] as Vector3) + bit[1])*0.5)
				i += 1

static var _soft: StandardMaterial3D
static func _pad() -> Material:
	if _soft == null:
		_soft = StandardMaterial3D.new()
		_soft.albedo_color = Color(0.025, 0.026, 0.03)
		_soft.roughness = 0.85
	return _soft

static var _round: CylinderMesh
static func _rod_mesh() -> CylinderMesh:
	if _round == null:
		_round = CylinderMesh.new()
		_round.top_radius = 1.0
		_round.bottom_radius = 1.0
		_round.height = 1.0
		_round.radial_segments = 16
		_round.rings = 1
	return _round

## The hoops: the next one is warm and bright, the others show where the course goes.
func _course() -> void:
	var on := flying() and int(wheel["gate"]) >= 0
	while on and hoops.size() < int(wheel["gates"]):
		hoops.append(_hoop())
	for i in range(hoops.size()):
		var h := hoops[i]
		h.visible = on
		if not on:
			continue
		var r := float(wheel["gate_r_m"])
		var mesh: TorusMesh = h.mesh
		if absf(mesh.outer_radius - r - 0.35) > 0.01:
			mesh.inner_radius = r
			mesh.outer_radius = r + 0.35
		var way: Vector3 = wheel["gate_way"][i]
		h.transform = Transform3D(Basis(Quaternion(Vector3.UP, way)), wheel["gate_m"][i])
		var next: bool = i == int(wheel["gate"])
		var after: bool = i == (int(wheel["gate"]) + 1) % hoops.size()
		var tone := NEXT if next else LATER
		h.material_override.albedo_color = Color(tone*(2.2 + 0.5*sin(clock*5.0) if next else 1.0), 0.95 if next else 0.5 if after else 0.16)

func _watch(delta: float) -> void:
	if not flying():
		was_passed = 0
		if lamp != null:
			lamp.hide()
		return
	if int(wheel["passed"]) > was_passed:
		flash = 0.6
	was_passed = int(wheel["passed"])
	if float(wheel["last_s"]) != was_last:
		was_last = float(wheel["last_s"])
		var best := float(mine()["best_s"])
		say("Round in %.1f s%s" % [was_last, ", your best with this ship" if is_equal_approx(best, was_last) else ". Your best is %.1f s" % best])
		said_s = 8.0
		flash = 1.2
	var b: Node3D = ships[which()].body
	var want := b.global_basis.orthonormalized()
	behind = want if fresh else Basis(behind.get_rotation_quaternion().slerp(want.get_rotation_quaternion(), 1.0 - exp(-TURN_IN*delta)))
	fresh = false
	if float(wheel["bump_mps"]) != was_bump:
		was_bump = float(wheel["bump_mps"])
		knock_s = 3.0 if was_bump > 0.2 else 0.0
	if lamp == null:
		lamp = SpotLight3D.new()
		lamp.light_color = Color(1.0, 0.95, 0.88)
		lamp.spot_angle = 34.0
		lamp.spot_attenuation = 0.4
		add_child(lamp)
	lamp.show()
	lamp.global_transform = eye()
	var far := lamp.global_position.distance_to(b.global_position)
	_lit(lamp, far/unit*2.2, 0.4, 2.4)

## Behind the ship and a little above, far enough away for all of it.
func eye() -> Transform3D:
	var s: Ship = ships[which()]
	var far := (maxf(s.long*0.95, s.wide*3.4) + 3.0)*unit
	var at := s.body.global_position + behind*Vector3(far*0.16, far*0.40, far)
	var to := s.body.global_position + behind*Vector3(far*0.02, -far*0.13, -far*0.15)      # so that it is clear of the panels below
	at = _in_hall(at)
	return Transform3D(Basis.looking_at(to - at, behind.y), at)

## The eye stays between the walls, the floor and the roof of a hall.
func _in_hall(at: Vector3) -> Vector3:
	var d := mine()
	if not d.has("hall"):
		return at
	var up: Vector3 = d["hall_up"]
	var through: Vector3 = d["hall_through"]
	var turn := global_transform*Transform3D(Basis(through, up, through.cross(up)), d["hall_floor_m"])
	var size: Vector3 = d["hall_size_m"]
	var p := turn.affine_inverse()*at
	if absf(p.x) > size.x:
		return at
	return turn*Vector3(p.x, clampf(p.y, 2.5, size.y - 3.0), clampf(p.z, 3.0 - size.z, size.z - 3.0))

# ------------------------------------------------------------------- what to tell the pilot

func speed() -> float:
	return (mine()["velocity_mps"] as Vector3).length() if flying() else 0.0

func line() -> String:
	var d := mine()
	return "%.1f m/s   %.0f of %.0f kg of gas   %s%s" % [speed(), float(d["gas_kg"]), float(d["tank_kg"]), "%.0f m from the hull of %s" % [float(d["great_m"]), d["great"]] if d.has("great") else "%.0f m from the rock" % maxf(0.0, float(d["far_m"]) - 20.0), "   knocked at %.1f m/s" % float(wheel["bump_mps"]) if knock_s > 0.0 else ""]

func order() -> String:
	if said_s > 0.0:
		return said
	var d := mine()
	if bool(wheel["weak"]):
		return "The signal is growing weak: come back. At %.0f m the tug takes over" % float(wheel["lost_m"])
	if abroad and float(d["gas_kg"]) <= 0.0:
		return "Its tanks are empty: H, and the tug of %s brings it in" % d["great"]
	if float(d["gas_kg"]) <= 0.0:
		return "Its tanks are empty: H, and the tug brings it home"
	if bool(wheel["held"]):
		return "%s holds you. W takes you out again, L leaves the ship here" % d["great"]
	if d.has("hall"):
		return "L: its arms take hold of you, and fill the tanks" if bool(d["arms_ready"]) else "You are in a hall of %s. Space stops you" % d["great"]
	if d.has("great") and float(d["great_m"]) < 6.0*speed() and speed() > 3.0:
		return "%s is close. Space stops you" % d["great"]
	if float(d["gas_kg"]) < 0.1*float(d["tank_kg"]) and float(d["gas_kg"]) < 60.0:
		return "Little gas left. G fills it up, near the dock" + (" or before a hangar" if d.has("great") else "")
	if d.get("at_hangar", false) and float(d["gas_kg"]) < 0.9*float(d["tank_kg"]):
		return "You are before a hangar of %s. G fills the tanks, or fly in between the lights" % d["great"]
	if int(wheel["gate"]) >= 0:
		return "Through the first hoop, and the clock starts" if int(wheel["passed"]) == 0 else "Hoop %d of %d   %.1f s" % [int(wheel["passed"]) + 1, int(wheel["gates"]) + 1, float(wheel["trial_s"])]
	return ""

## Returns true when the key was for this ship. Flying itself goes by the keys of free flight.
func key(sim: Object, code: int) -> bool:
	match code:
		KEY_T when abroad:
			say("The hoops hang round the rock at home")
		KEY_T:
			sim.start_trial(int(wheel["gate"]) < 0)
			read(sim)
			was_last = 0.0
			was_passed = 0
			if int(wheel["gate"]) < 0:
				say("The hoops go out")
		KEY_G:
			var kg: float = sim.fill_own_ship()
			say("%.0f kg of gas came aboard" % kg if kg >= 0.5 else "It is full" if float(mine()["gas_kg"]) > float(mine()["tank_kg"]) - 0.5 else ("Too far from its hangars" if mine().has("great") else "Too far from the dock's hoses") if not mine()["near_hoses"] else "The probe has no gas to spare" if abroad else "The dock has no gas to spare")
		KEY_H:
			sim.tow_own_ship(which())
			read(sim)
		KEY_L when sim.hold_own_ship():
			read(sim)
			if abroad:
				say("The arms take hold. %.0f kg of gas aboard. L again, and you are back at the window" % float(mine()["gas_kg"]))
				return true
			say("The arms take hold. %.0f kg of gas aboard. From now on %s can take you to other worlds" % [float(mine()["gas_kg"]), mine()["hall"]])
		KEY_L, KEY_BACKSPACE:
			sim.let_go_own_ship()
			read(sim)
		_:
			return false
	return true

func keys(scheme: String) -> Array:
	if abroad:
		return [["W S", "push"], ["A D", "turn"], ["↑ ↓", "nose"], ["Q E", "roll"], ["Mouse", "hold to steer"], ["Z C", "sideways"], ["R F", "up, down"], ["Space", "stop"], ["V", scheme], ["G", "fill the tanks"], ["H", "a tug brings it in"],
			["L", "back to the window" if bool(wheel["held"]) else "arms take hold" if mine().has("hall") else "let go"]]
	return [["W S", "push"], ["A D", "turn"], ["↑ ↓", "nose"], ["Q E", "roll"], ["Mouse", "hold to steer"], ["Z C", "sideways"], ["R F", "up, down"], ["Space", "stop"], ["V", scheme],
		["T", "fly the hoops" if int(wheel["gate"]) < 0 else "hoops off"], ["G", "fill the tanks"], ["H", "tug brings it home"], ["L", "leave it here" if bool(wheel["held"]) else "arms take hold" if mine().has("hall") else "let go"]]

## One of them in a line, for the yard's desk.
static func about(d: Dictionary) -> String:
	if bool(d["towed"]):
		return "%s %s: the tug brings it home, %.0f s" % [d["drawing"]["name"], d["version"], ceilf(float(d["tow_left_s"]))]
	return "%s %s: %s%.0f kg of gas%s" % [d["drawing"]["name"], d["version"], "in a hall of %s, " % d["hall"] if d.has("hall") else "", float(d["gas_kg"]), ", best round %.1f s" % float(d["best_s"]) if float(d["best_s"]) > 0.0 else ""]
