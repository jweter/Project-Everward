extends RefCounted
## The player's own ships at another world (docs/GREAT_SHIPS_MK1.md, "Out of the halls"). They came
## in the halls of a great ship, and from there one of them is flown: round the hull, with the world
## below, and the nose held on a place shows what is there before anybody lands.
const OwnFleet := preload("res://earned_eye/own_fleet.gd")
const FreeFlight := preload("res://earned_eye/free_flight.gd")
const Look := preload("res://earned_eye/interface_theme.gd")
const AIM_DEG := 5.0             # so near the nose has to point at a place
const NEAR_M := 1.6              # what is nearer than this is not drawn

var v: Node                      # the view
var fleet: OwnFleet
var held: Dictionary = {}
var aim: Variant = null          # where the pointer pulls the nose, as free flight has it
var all: Array = []              # get_own_ships, while a great ship is there with them
var wheel: Dictionary = {}
var scheme := ""
var last := -1                   # the one that was flown last
var place := -1                  # the nose is on this one
var toward := Vector3.ZERO       # and it lies that way, in flight axes
var hidden := false              # but the great ship stands in between

func _init(view: Node) -> void:
	v = view

func reset() -> void:
	let_go()
	all = []
	wheel = {}
	last = -1
	place = -1

func let_go() -> void:
	held.clear()
	aim = null

func read() -> void:
	var sim: Object = v.host.sim
	var was := on()
	if not v.busy() or not v.info["there"] or not v.info.has("carrier") or not sim.has_method("look_from_own_ship"):
		all = []
		wheel = {}
	else:
		all = sim.get_own_ships()
		wheel = sim.get_own_wheel()
	if was and not on():
		let_go()
		place = -1

func on() -> bool:
	return not wheel.is_empty()

func mine() -> Dictionary:
	return all[int(wheel["which"])]

func called(i: int) -> String:
	return String(all[i]["drawing"]["name"])

func named() -> String:
	return called(int(wheel["which"]))

## Those that came along, by their number.
func along() -> Array:
	return range(all.size()).filter(func(i): return all[i]["along"])

## The next one that can be flown, or -1.
func ready_one() -> int:
	var can := along().filter(func(i): return String(all[i]["blocker"]) == "")
	for i in can:
		if i > last:
			return i
	return can[0] if not can.is_empty() else -1

func offer() -> String:
	var i := ready_one()
	return ", or E to fly %s out and look first" % called(i) if i >= 0 and v.world["sites"].all(func(q): return float(q["scanned"]) < 1.0) else ""

func next_one() -> void:
	var i := ready_one()
	if i >= 0:
		take(i)
	elif not along().is_empty():
		v.said = String(all[along()[0]]["blocker"]) + "."

func take(i: int) -> void:
	if not v.host.sim.fly_own_ship(i):
		v.said = String(all[i]["blocker"]) + "."
		return
	v.let_go()
	v.gaze = Vector2.ZERO
	v.zoomed = false
	v.blink = 0.5
	v.said = ""
	last = i
	if is_instance_valid(fleet):
		fleet.fresh = true
		fleet.said_s = 0.0
	v.read_native()

# --- the controls ---

func ask() -> Array:
	if not on() or v.host.terminal.menu.visible or v.notes.visible or v.bare:
		return [Vector3.ZERO, Vector3.ZERO, false]
	var out := FreeFlight.wanted(held)
	if aim != null:
		var pull := FreeFlight.aimed(aim, mine()["rate_rps"])
		out[1] = Vector3(out[1].x, out[1].y if out[1].y != 0.0 else pull.y, out[1].z if out[1].z != 0.0 else pull.z)
	return out

func steer() -> void:
	if not on():
		return
	var all_of := ask()
	v.host.sim.steer_own_ship(all_of[0], all_of[1], all_of[2])
	hidden = not v.host.sim.look_from_own_ship(place, toward) and place >= 0

func key(code: int, pressed: bool) -> bool:
	v.said = ""
	if code == KEY_SPACE or code in FreeFlight.KEYS:
		if pressed:
			held[code] = true
		else:
			held.erase(code)
		return true
	if not pressed or not is_instance_valid(fleet):
		return true
	if code == KEY_V:
		v.host.sim.set_flight_scheme("six-degrees" if scheme == "flight-assist" else "flight-assist")
	elif fleet.key(v.host.sim, code):
		v.read_native()
		if not on():
			v.blink = 0.5
	return true

func mouse(event: InputEvent, began_here: bool) -> void:
	if event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		v.dragging = event.pressed and began_here       # so that letting go over a panel is heard too
		if not event.pressed:
			aim = null
			return
	elif not event is InputEventMouseMotion or aim == null:
		return
	elif not event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		aim = null
		return
	var area: Rect2 = v.over.get_global_rect()
	aim = ((event.position - area.get_center())/(area.size.y*0.36)).limit_length(1.0)

# --- the picture ---

## After the world and the great ship are in their places.
func show(delta: float) -> void:
	var hull: Node3D = v.globe.ship.hull
	if not v.globe.ship.visible or along().is_empty():
		if is_instance_valid(fleet):
			fleet.hide()
		return
	if not is_instance_valid(fleet):
		fleet = OwnFleet.new()
		fleet.abroad = true
		hull.add_child(fleet)
	fleet.show()
	fleet.transform = Transform3D(Basis.from_scale(Vector3.ONE*0.01), Vector3.ZERO)*(v.info["carrier"]["berth"] as Transform3D).affine_inverse()
	fleet.unit = 0.01*v.globe.ship.SMALL
	fleet.follow(v.host.sim, ask(), delta)
	v.globe.ship.lamp.directional_shadow_max_distance = 0.30 if on() else 2.0
	if not on() or not fleet.flying():
		return
	var flight: Dictionary = v.host.sim.get_flight()
	scheme = String(flight.get("scheme", ""))
	v.camera.near = NEAR_M*fleet.unit
	v.camera.global_transform = fleet.eye()
	v.camera.fov = 62.0
	_aim_at()

## Which place the nose is on. Native knows whether the great ship stands in the way of it.
func _aim_at() -> void:
	place = -1
	var body: Node3D = fleet.ships[fleet.which()].body
	var nose := -body.global_basis.orthonormalized().z
	var best := deg_to_rad(AIM_DEG)
	for k in range(3):
		if seen(k) and nose.angle_to(v.globe.place_of(v.sky, k) - body.global_position) < best:
			best = nose.angle_to(v.globe.place_of(v.sky, k) - body.global_position)
			place = k
			toward = (fleet.global_basis.orthonormalized().inverse()*(v.globe.place_of(v.sky, k) - body.global_position)).normalized()
	if mine().has("hall"):
		place = -1

## Is that place on this side of the world?
func seen(k: int) -> bool:
	return not v.over.place_at(k).is_empty() or _faces(k)

func _faces(k: int) -> bool:
	var p: Vector3 = v.globe.place_of(v.sky, k)
	return p.normalized().dot((v.camera.global_position - p).normalized()) >= 0.06

# --- words ---

func line() -> String:
	return v.flight.fleet.line() if is_instance_valid(fleet) and fleet.flying() else ""

func left() -> Array:
	return range(3).filter(func(k): return float(v.world["sites"][k]["scanned"]) < 1.0)

func next() -> Array:
	var d := mine()
	if bool(wheel["held"]):
		return ["", "press W to fly out again, or L to go back to the window"]
	if d.has("hall"):
		if left().is_empty():
			return ["", "stop, and press L: the arms take hold"]
		var nose := (Basis(d["attitude"] as Quaternion).x).dot(d["hall_through"])
		return ["", "press W to fly out between the lights" if absf(nose) > 0.94 else "turn the nose to one of the two open ends, then press W"]
	if place >= 0 and place in left() and hidden:
		return ["", "fly clear of %s: it stands between you and place %d" % [v.info["carrier"]["name"], place + 1]]
	if place >= 0 and place in left():
		return ["", "keep the nose on place %d" % (place + 1)]
	var near := left().filter(func(k): return _faces(k))
	if not near.is_empty():
		return ["", "turn the nose to place %d down there, and hold it" % (int(near[0]) + 1)]
	return ["", "fly back into a hall and press L, or press H for the tug" if left().is_empty() else "wait for place %d to come round, or fly back into a hall" % (int(left()[0]) + 1)]

func keys() -> Array:
	return fleet.keys("Flight Assist" if scheme == "flight-assist" else "Six Degrees") + [["P", "photo mode"], ["Tab", "onboard computer"]] if is_instance_valid(fleet) and fleet.flying() else []

# --- over the picture ---

const ROW := 42.0
func _box(over: Control) -> Rect2:
	var above: Rect2 = over._list()
	var high := 34.0 + ROW*along().size()
	return Rect2(above.position.x, maxf(12.0, above.position.y - 10.0 - high), above.size.x, high)

## The ships in the halls, over the list of places.
func draw_list(over: Control) -> void:
	if along().is_empty():
		return
	var font := over.get_theme_default_font()
	var box := _box(over)
	over.draw_rect(box, Color(Look.BASALT, 0.80))
	over.draw_string(font, box.position + Vector2(16, 24), "YOUR SHIPS IN ITS HALLS", HORIZONTAL_ALIGNMENT_LEFT, 290, 13, Look.MUTED)
	var n := 0
	for i in along():
		var d: Dictionary = all[i]
		var row := box.position + Vector2(16, 50 + n*ROW)
		var can := String(d["blocker"]) == ""
		var ink := Look.AMBER if can else Look.MUTED
		if i == ready_one():
			over.draw_circle(row + Vector2(10, -5), 12.0, Color(ink, 0.22))
			over.draw_string(font, row + Vector2(5, 1), "E", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)
		over.draw_string(font, row + Vector2(34, 0), called(i), HORIZONTAL_ALIGNMENT_LEFT, 262, 15, Look.INK)
		over.draw_string(font, row + Vector2(34, 17), "A tug brings it in, %.0f s" % ceilf(float(d["tow_left_s"])) if d["towed"] else String(d["blocker"]) if not can else "%.0f of %.0f kg of gas" % [float(d["gas_kg"]), float(d["tank_kg"])], HORIZONTAL_ALIGNMENT_LEFT, 262, 12, Look.MUTED)
		n += 1

## The ship a click is meant for, or -1.
func hit(over: Control, at: Vector2) -> int:
	at -= over.global_position
	var n := 0
	for i in along():
		if Rect2(_box(over).position + Vector2(0, 30 + n*ROW), Vector2(318, ROW - 2)).has_point(at):
			return i
		n += 1
	return -1

func _at(over: Control, p: Vector3) -> Vector2:
	return v.camera.unproject_position(p)*over.size/Vector2(v.view.size)

func draw(over: Control) -> void:
	if not is_instance_valid(fleet) or not fleet.flying():
		return
	var font := over.get_theme_default_font()
	var d := mine()
	var middle := over.size*0.5
	for k in range(3):
		var at: Array = over.place_at(k)
		if at.is_empty():
			continue
		var p: Vector2 = at[0]
		var share := float(v.world["sites"][k]["scanned"])
		var ink := Look.GREEN if share >= 1.0 else Look.AMBER
		over.draw_circle(p, 12.0, Color(Look.BASALT, 0.55))
		over.draw_arc(p, 15.0, 0.0, TAU, 32, Color(ink, 0.35), 2.0, true)
		if share > 0.0:
			over.draw_arc(p, 15.0, -PI*0.5, -PI*0.5 + TAU*share, 32, ink, 3.0, true)
		over.draw_string(font, p + Vector2(-4, 6), str(k + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)
		if k == place and share < 1.0:
			over.draw_arc(p, 23.0, 0.0, TAU, 40, Color(ink, 0.8), 1.5, true)
			_words(over, p + Vector2(0, 46), "Hidden by %s" % v.info["carrier"]["name"] if hidden else "Looking, %.0f%%" % (100.0*share), Look.INK, 14)
	# Where the nose points, far off.
	var body: Node3D = fleet.ships[fleet.which()].body
	var ahead := body.global_position - body.global_basis.orthonormalized().z*2.0
	if not d.has("hall") and not v.camera.is_position_behind(ahead):
		var n := _at(over, ahead)
		over.draw_line(n - Vector2(9, 0), n + Vector2(9, 0), Color(Look.ICE, 0.8), 1.5, true)
		over.draw_line(n - Vector2(0, 9), n + Vector2(0, 9), Color(Look.ICE, 0.8), 1.5, true)
	if fleet.speed() > 0.3:
		var going: Vector3 = v.camera.global_position + (fleet.global_basis*(d["velocity_mps"] as Vector3)).normalized()*2.0
		if not v.camera.is_position_behind(going):
			over.draw_arc(_at(over, going), 9.0, 0.0, TAU, 28, Look.AMBER, 1.5, true)
	if aim != null:
		var rim := over.size.y*0.36
		over.draw_arc(middle, rim, 0.0, TAU, 72, Color(Look.ICE, 0.22), 1.0, true)
		over.draw_line(middle, middle + (aim as Vector2)*rim, Color(Look.ICE, 0.55), 1.5, true)
		over.draw_circle(middle + (aim as Vector2)*rim, 4.0, Look.ICE)
	_mouth(over, d)
	# The next place to look at, when it is out of the picture.
	var near := left().filter(func(k): return _faces(k))
	if not near.is_empty() and not d.has("hall") and not place in near:
		_arrow(over, v.globe.place_of(v.sky, near[0]), "PLACE %d" % (int(near[0]) + 1), Look.AMBER)
	var order := fleet.order()
	if order != "":
		_words(over, Vector2(middle.x, over.size.y*0.63), order, Look.INK, 18)

## The way into the nearest hall.
func _mouth(over: Control, d: Dictionary) -> void:
	if not d.has("mouth_m") or d.has("hall"):
		return
	var at: Vector3 = fleet.global_transform*(d["mouth_m"] as Vector3)
	var words := "A HALL  %.0f m" % float(d["mouth_off_m"])
	var local: Vector3 = v.camera.global_basis.orthonormalized().inverse()*(at - v.camera.global_position)
	var spot := _at(over, at) if local.z < 0.0 else Vector2(-1, -1)
	if Rect2(Vector2.ZERO, over.size).grow(-40.0).has_point(spot):
		var wide := clampf(50.0*fleet.unit/local.length()/tan(deg_to_rad(v.camera.fov*0.5))*over.size.y*0.5, 9.0, 260.0)
		for x in [-1.0, 1.0]:
			for y in [-1.0, 1.0]:
				var corner := spot + Vector2(x*wide, y*wide*0.6)
				over.draw_line(corner, corner - Vector2(x*minf(14.0, wide*0.5), 0), Look.AMBER, 2.0, true)
				over.draw_line(corner, corner - Vector2(0, y*minf(14.0, wide*0.5)), Look.AMBER, 2.0, true)
		_words(over, spot - Vector2(0, wide*0.6 + 12.0), words, Look.AMBER, 13)
	else:
		_arrow(over, at, words, Look.ICE)

## Which way to turn for something that is out of the picture. It keeps off the panel below.
func _arrow(over: Control, at: Vector3, words: String, ink: Color) -> void:
	var local: Vector3 = v.camera.global_basis.orthonormalized().inverse()*(at - v.camera.global_position)
	var free := Rect2(70, 60, over.size.x - 140, over.size.y*0.60 - 60)
	if local.z < 0.0 and Rect2(Vector2.ZERO, over.size).grow(-20.0).has_point(_at(over, at)):
		return
	var way := Vector2(local.x, -local.y).normalized() if Vector2(local.x, local.y).length() > 1e-6 else Vector2.DOWN
	var room := free.size*0.5
	var edge := free.get_center() + way*minf(room.x/maxf(absf(way.x), 0.001), room.y/maxf(absf(way.y), 0.001))
	var side := way.orthogonal()
	over.draw_colored_polygon(PackedVector2Array([edge + way*18.0, edge - way*4.0 + side*11.0, edge - way*4.0 - side*11.0]), ink)
	_words(over, edge - way*Vector2(90, 34), words, ink, 13)

func _words(over: Control, at: Vector2, text: String, tone: Color, tall: int) -> void:
	var font := over.get_theme_default_font()
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x
	var from := Vector2(roundf(at.x - wide*0.5), roundf(at.y))
	over.draw_rect(Rect2(from + Vector2(-tall*0.5, -tall*1.08), Vector2(wide + tall, tall*1.5)), Color(0.02, 0.05, 0.07, 0.62))
	over.draw_string(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, tone)
