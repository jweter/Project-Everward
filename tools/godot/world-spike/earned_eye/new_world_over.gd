extends "res://earned_eye/living_over.gd"
## Laid over the picture of a world made by rules: the three places on it, seen from the ship, and
## the mark round what is being looked at (docs/NEW_WORLDS_MK1.md).
const New := preload("res://earned_eye/new_world_notes.gd")
const Sights := preload("res://earned_eye/new_world_sights.gd")
const Colony := preload("res://earned_eye/lost_colony_words.gd")
const Kin := preload("res://earned_eye/other_people_words.gd")

const Bar := preload("res://earned_eye/new_growth_bar.gd")
const SeaBar := preload("res://earned_eye/new_sea_bar.gd")
const WarmBar := preload("res://earned_eye/new_warm_bar.gd")
var warm_bar: Control
var bar: Control
var sea_bar: Control

func mount(view: Node) -> void:
	super(view)
	name = "NewWorldOver"
	bar = Bar.new()
	add_child(bar)
	bar.mount(view)
	sea_bar = SeaBar.new()
	add_child(sea_bar)
	sea_bar.mount(view)
	warm_bar = WarmBar.new()
	add_child(warm_bar)
	warm_bar.mount(view)

func present(delta: float) -> void:
	super(delta)
	bar.present(delta)
	sea_bar.present(delta)
	warm_bar.present(delta)
	if not v.world.get("has_air", false):
		fire.hide()
	elif fire.visible:
		# The thinner the air, the fainter the fire.
		fire.material.set_shader_parameter("hot", fire.material.get_shader_parameter("hot")*(0.55 if v.world["kind"] == "rust" else 1.0))

func _draw() -> void:
	super()
	if v != null and v.busy() and v.choosing() and not v.bare and v.blink <= 0.0:
		_places()
		_swarm()
		v.flight.draw_list(self)
	if v != null and v.busy() and v.flight.on() and not v.bare and v.blink <= 0.0:
		v.flight.draw(self)
	if v != null and v.busy() and v.blink <= 0.0:
		Colony.draw(self, v)
		Kin.draw(self, v)

func _danger() -> void:
	pass

func _fall() -> void:
	if v.world.get("has_air", false):
		super()
		return
	var dust := smoothstep(3.0, 0.0, float(v.info["fall_s"]))
	if dust > 0.0:
		var c: Vector3 = v.land.looks["dust_a"]*0.3 if v.land != null else Vector3(0.4, 0.4, 0.4)
		draw_rect(Rect2(Vector2.ZERO, size), Color(c.x, c.y, c.z, dust*0.7))

## Where a place is in the picture. Empty while it is on the far side.
func place_at(k: int) -> Array:
	var p: Vector3 = v.globe.place_of(v.sky, k)
	var to: Vector3 = (v.camera.position - p).normalized()
	if p.normalized().dot(to) < 0.06 or v.camera.is_position_behind(p):
		return []
	return [v.camera.unproject_position(p)*size/Vector2(v.view.size)]

const STEP := 62.0
func _list() -> Rect2:
	return Rect2(26, size.y*0.5 - 130, 318, 260)

## The swarm: how far its ring leans, how far it could, what is left in the tanks, and the map.
func _swarm() -> void:
	var s: Dictionary = v.swarm
	if s.is_empty():
		return
	var font := get_theme_default_font()
	var box := Rect2(size.x - 26 - 286, size.y*0.5 - 92, 286, 222)
	draw_rect(box, Color(Look.BASALT, 0.80))
	var at := box.position + Vector2(16, 27)
	draw_string(font, at, "%d × %s" % [int(s["count"]), String(s["drawing"]["name"]).to_upper()], HORIZONTAL_ALIGNMENT_LEFT, 254, 17, Look.INK)
	var wide := float(s["eye_deg"])*2.0
	var state: String = {"aboard":"In the rack under the ship", "out":"Each sees a strip %.0f° wide" % wide, "back":"On their way back, %s" % v.DockWorks.span(float(s["back_s"]))}[s["stage"]]
	draw_string(font, at + Vector2(0, 20), state, HORIZONTAL_ALIGNMENT_LEFT, 254, 13, Look.MUTED)
	# A quarter of a circle: flat along the middle of the world, upright over its ends.
	var mid := box.position + Vector2(20, 148)
	var big := 84.0
	var reach := deg_to_rad(maxf(0.0, float(s["reach_deg"]))) if s["stage"] == "aboard" else PI*0.5
	draw_arc(mid, big, -PI*0.5, 0.0, 32, Color(Look.LINE, 0.9), 2.0, true)
	if s["stage"] == "aboard" and reach > 0.0:
		var least := maxf(0.0, 2.0*deg_to_rad(float(s["ship_tilt_deg"])) - reach)
		draw_arc(mid, big, -reach, -least, 32, Color(Look.ICE, 0.75), 4.0, true)
	for k in range(3):        # the three places, as far from the middle as they lie
		var a := deg_to_rad(absf(float(v.world["sites"][k]["lat_deg"])))
		var near := range(k).filter(func(j): return absf(absf(float(v.world["sites"][j]["lat_deg"])) - rad_to_deg(a)) < 9.0).size()
		var p := mid + Vector2(cos(a), -sin(a))*(big + 12.0 + 11.0*near)
		draw_string(font, p + Vector2(-4, 5), str(k + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Look.GREEN if float(v.world["sites"][k]["scanned"]) >= 1.0 else Look.MUTED)
	if s["stage"] != "aboard":
		var is_ := deg_to_rad(float(s["tilt_deg"]))
		draw_line(mid, mid + Vector2(cos(is_), -sin(is_))*big, Look.ICE, 2.0, true)
	var fine := String(s["ring_blocker"]) == ""
	if s["stage"] != "back":
		var a := deg_to_rad(v.ring)
		var ink: Color = Look.AMBER if fine else Look.RED
		draw_line(mid, mid + Vector2(cos(a), -sin(a))*(big + 3.0), ink, 2.0, true)
		draw_string(font, box.position + Vector2(146, 84), "%.0f°" % v.ring, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, ink)
		draw_string(font, box.position + Vector2(146, 102), "the ring leans", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Look.MUTED)
	for q in [["Tanks", float(s["gas"]), Look.AMBER, 118.0], ["Map %.0f%%" % (100.0*float(s["charted"])), float(s["charted"]), Look.ICE, 142.0]]:
		draw_string(font, box.position + Vector2(146, q[3] + 6.0), q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Look.MUTED)
		draw_rect(Rect2(box.position + Vector2(210, q[3] - 1.0), Vector2(60, 6)), Look.RAISED)
		draw_rect(Rect2(box.position + Vector2(210, q[3] - 1.0), Vector2(60.0*clampf(q[1], 0.0, 1.0), 6)), q[2])
	var words: String = v.guide.note()
	if words == "" and not fine and s["stage"] != "back":
		words = String(s["ring_blocker"]) + "."
	if words != "":
		draw_multiline_string(font, box.position + Vector2(16, 176), words, HORIZONTAL_ALIGNMENT_LEFT, 254, 13, 3, Look.AMBER)

func _places() -> void:
	var font := get_theme_default_font()
	# Listed at the side too, so that one on the far side can be chosen as well.
	var box := _list()
	draw_rect(box, Color(Look.BASALT, 0.80))
	draw_string(font, box.position + Vector2(16, 27), New.called(v.world).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, 290, 17, Look.INK)
	draw_string(font, box.position + Vector2(16, 47), New.KINDS[v.world["kind"]][0], HORIZONTAL_ALIGNMENT_LEFT, 290, 13, Look.MUTED)
	for k in range(3):
		var q: Dictionary = v.world["sites"][k]
		var can: bool = String(q["blocker"]) == ""
		var ink: Color = Look.AMBER if can else Look.MUTED
		var row := box.position + Vector2(16, 78 + k*STEP)
		draw_circle(row + Vector2(10, -5), 12.0, Color(ink, 0.22))
		draw_string(font, row + Vector2(5, 1), str(k + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)
		draw_string(font, row + Vector2(34, 0), "%s, %.0f °C" % [New.FORMS[q["form"]], float(q["mean_c"])], HORIZONTAL_ALIGNMENT_LEFT, 262, 15, Look.INK)
		var hint: bool = int(v.world.get("people_site", -1)) == k and not v.world["people_woken"]
		var state: String = "An old record knows this place" if hint and can else ("Your rover is there, and %.0f%% of it is green" % (100.0*float(q["green"])) if float(q["green"]) >= 0.005 else "Your rover is there, %d of %d notes" % [int(q["known"]), int(q["most"])]) if q["down"] else String(q["blocker"]) if not can else ("It is light there now" if q["light"] and float(q["light_in_s"]) <= 0.0 else "Light in %s" % v.DockWorks.span(float(q["light_in_s"])))
		if not (hint and can) and float(q.get("sea_green", 0.0)) >= 0.005:
			state = "%.0f%% of its land is green, and %.0f%% of its sea" % [100.0*float(q["green"]), 100.0*float(q["sea_green"])]
		if int(v.world.get("kin_site", -1)) == k and not v.world["kin"] and can:
			state = "Something straight and even stands there"
		draw_string(font, row + Vector2(34, 19), state, HORIZONTAL_ALIGNMENT_LEFT, 262, 12, Look.MUTED)
		var above := float(q.get("scanned", 0.0))
		if above > 0.0:
			draw_string(font, row + Vector2(34, 35), v.finds_short(k) if above >= 1.0 else "Seen from above: %.0f%%" % (100.0*above), HORIZONTAL_ALIGNMENT_LEFT, 262, 12, Look.ICE)
		var at := place_at(k)
		if at.is_empty():
			continue
		var p: Vector2 = at[0]
		draw_arc(p, 15.0, 0.0, TAU, 32, ink, 2.0, true)
		draw_circle(p, 12.0, Color(Look.BASALT, 0.55))
		draw_string(font, p + Vector2(-4, 6), str(k + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)

## The place a click is meant for, or -1.
func place_hit(at: Vector2) -> int:
	at -= global_position
	for k in range(3):
		if Rect2(26, _list().position.y + 54 + k*STEP, 318, STEP - 2).has_point(at):
			return k
		var p := place_at(k)
		if not p.is_empty() and (p[0] as Vector2).distance_to(at) < 20.0:
			return k
	return -1

func _target() -> void:
	var i := int(v.info.get("target", -1))
	if i < 0:
		return
	var kind: String = Sights.KINDS[int(v.sights[i*7])]
	var big: float = v.sights[i*7 + 5]
	var at := Vector3(v.sights[i*7 + 1], v.sights[i*7 + 2] + float(Sights.TALL[kind])*big, v.sights[i*7 + 3])
	if v.camera.is_position_behind(at):
		return
	var p: Vector2 = v.camera.unproject_position(at)*size/Vector2(v.view.size)
	var r := clampf(float(Sights.WIDE[kind])*big/maxf(v.camera.position.distance_to(at), 0.5)/tan(deg_to_rad(v.camera.fov)*0.5)*size.y*0.5, 26.0, size.y*0.38)
	var share := float(v.info["sights"][i])
	var ink := Color(0.94, 0.95, 0.92, 0.85)
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var c: Vector2 = p + corner*r
		draw_line(c, c - Vector2(corner.x*minf(14.0, r*0.4), 0), ink, 1.6, true)
		draw_line(c, c - Vector2(0, corner.y*minf(14.0, r*0.4)), ink, 1.6, true)
	var font := get_theme_default_font()
	var base := p + Vector2(-r, minf(r + 20.0, size.y - p.y - 150.0))
	var text: String = New.sight(kind, v.world["kind"])[0] if share >= 1.0 else "Not seen before"
	draw_string_outline(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color(0, 0, 0, 0.6))
	draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ink)
	var bar := Rect2(base + Vector2(0, 8), Vector2(100, 4))
	draw_rect(bar, Color(0, 0, 0, 0.55))
	draw_rect(Rect2(bar.position, Vector2(100.0*share, 4)), Look.GREEN if share >= 1.0 else ink)
