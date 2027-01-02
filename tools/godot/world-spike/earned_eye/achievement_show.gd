extends CanvasLayer
## Something the player has built is finished: horns, cymbals, a cheer, light and paper
## (docs/ACHIEVEMENTS_MK1.md). It watches achievements.gd and changes nothing. It never takes
## a click, it keeps to the half of the screen the pointer is not in, and it is gone at the
## next click or key while the onboard computer is open, so no button is ever out of reach.
const Look := preload("res://earned_eye/interface_theme.gd")
const Achievements := preload("res://earned_eye/achievements.gd")
const ProbePlan := preload("res://earned_eye/probe_plan.gd")
const Reveal := preload("res://earned_eye/upgrade_reveal.gd")
const LOOK_EVERY_S := 0.5
## How long a new part waits for the probe to stand still before a banner has to do.
const PATIENCE_S := 8.0
## Where the horns land in each fanfare, in seconds: the first brings the banner in.
const FANFARES := {"fanfare_1":[1.41], "fanfare_2":[1.41], "fanfare_3":[1.41], "fanfare_grand":[1.47, 3.39, 4.83]}
const SHOWN_S := 5.5           # the banner, from the moment it lands
const GREAT_SHOWN_S := 9.0
const FADE_S := 0.5
const HOVER := 0.10            # what is left of the banner under the pointer
const GOLD := Color("ffd98a")
const PAPER := [Look.AMBER, Look.ICE, Look.GREEN, Look.INK, GOLD, Look.RED]
const MOST_NAMED := 3
## Warm light from behind the banner: fine uneven rays, a bloom and a ring for each hit.
## It is added to the picture, so words stay readable under it.
const LIGHT := """
shader_type canvas_item;
render_mode blend_add, unshaded;
uniform vec2 room = vec2(1280.0, 720.0);
uniform vec2 middle = vec2(640.0, 180.0);
uniform vec3 tint : source_color = vec3(1.0, 0.85, 0.54);
uniform float strength = 0.0;
uniform float clock = 0.0;
uniform vec3 since = vec3(99.0);      // seconds since each hit
float ray(float a, float n, float drift) {
	return pow(0.5 + 0.5 * sin(a * n + drift), 5.0);
}
void fragment() {
	vec2 way = UV * room - middle;
	float far = length(way) / room.y;
	float a = atan(way.y, way.x);
	float rays = 0.55 * ray(a, 9.0, clock * 0.23) + 0.40 * ray(a, 14.0, 1.7 - clock * 0.17) + 0.30 * ray(a, 23.0, 4.0 + clock * 0.31);
	float light = strength * (rays * 0.34 * exp(-far * 1.9) + 0.22 * exp(-far * far * 5.0));
	for (int i = 0; i < 3; i++) {
		float t = since[i];
		if (t < 0.0 || t > 4.0) continue;
		light += 0.16 * exp(-t * 4.5) * exp(-far * 0.8);
		light += 0.38 * exp(-t * 2.6) * exp(-pow((far - t * 1.25) / (0.012 + 0.02 * t), 2.0));
	}
	COLOR = vec4(tint * light, 1.0);
}
"""

var host: Node
var known := false
var states := {}
var best := {}
var last_tick := -1
var since_look := 0.0
var waiting: Array[Dictionary] = []
var turn := 0                  # which of the short fanfares is next
var showing := false
var closed := false            # the banner has been clicked away; the paper still falls
var landed := 0                # how many of the hits have been
var time := 0.0
var hits: Array = [1.41]
var great := false
var part := ""
var paper: Array[Dictionary] = []
var shown_count := 0
var pointer := Vector2.ZERO
var low := false              # at the foot of the screen
var light: ColorRect
var falling: Control
var banner: PanelContainer
var plan: VBoxContainer
var medal: Control
var kicker: Label
var title: Label
var line: Label
var stat: Label
var also: Label
var hint: Label
var reveal: Reveal            # the screen on which the new part locks onto the probe
var up_close := false         # only in a game that is really being played, or when a test asks
var waited := 0.0
var recent := {}              # id -> what was won in this sitting, with what it was before
var random := RandomNumberGenerator.new()

func mount(eye: Node) -> void:
	host = eye
	layer = 60                    # over the desks, under the menu and the problem report
	reveal = Reveal.new()
	add_child(reveal)
	reveal.mount(eye)
	reveal.on_next = next_horns
	reveal.closed_all.connect(stop)
	up_close = get_tree().current_scene == eye
	light = ColorRect.new()
	light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = LIGHT
	light.material = ShaderMaterial.new()
	light.material.shader = shader
	add_child(light)
	light.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	falling = Control.new()
	falling.draw.connect(draw_paper)
	falling.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(falling)
	falling.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	banner = PanelContainer.new()
	banner.theme = Look.theme()
	var box := Look.box(Color(Look.BASALT, 0.94), 26, 18, 10, GOLD)
	box.set_border_width_all(2)
	box.shadow_color = Color(GOLD, 0.22)
	box.shadow_size = 26
	banner.add_theme_stylebox_override("panel", box)
	add_child(banner)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	banner.add_child(row)
	plan = ProbePlan.new()
	for extra in [plan.get_child(1), plan.pair.get_child(1)]:      # its buttons and its report
		extra.hide()
	plan.canvas.custom_minimum_size = Vector2(390, 186)
	plan.canvas.draw.connect(draw_part)
	plan.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	plan.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(plan)
	medal = Control.new()
	medal.custom_minimum_size = Vector2(150, 150)
	medal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	medal.draw.connect(draw_medal)
	row.add_child(medal)
	var words := VBoxContainer.new()
	words.custom_minimum_size.x = 400
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 4)
	row.add_child(words)
	kicker = text(words, 15, Look.AMBER)
	title = text(words, 40, Color.WHITE)
	title.add_theme_font_override("font", Look.bold())
	line = text(words, 18, Look.INK)
	stat = text(words, 22, GOLD)
	also = text(words, 15, Look.ICE)
	hint = text(words, Look.SMALL, Look.MUTED)
	pass_clicks(banner)
	banner.hide()
	hide()

func text(into: Control, size: int, color: Color) -> Label:
	var out := Label.new()
	out.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	out.add_theme_font_size_override("font_size", size)
	out.add_theme_color_override("font_color", color)
	into.add_child(out)
	return out

static func pass_clicks(control: Control) -> void:
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	control.focus_mode = Control.FOCUS_NONE
	for child in control.get_children():
		if child is Control:
			pass_clicks(child)

## A restored save is not a new achievement.
func forget() -> void:
	known = false
	waiting.clear()
	recent.clear()
	stop()

func stop() -> void:
	showing = false
	if reveal != null:
		reveal.close()
	paper.clear()
	banner.hide()
	hide()

func _process(delta: float) -> void:
	since_look += delta
	if since_look >= LOOK_EVERY_S:
		since_look = 0.0
		look()
	if showing:
		play(delta)
	elif not waiting.is_empty() and has_the_floor():
		waited += delta
		if not wants_screen() or stands_still():
			begin()
		elif waited > PATIENCE_S:
			begin(false)

## What has been built since the last look.
func look() -> void:
	if not host.ready_for_boot or host.sim == null:
		return
	var tick: int = host.sim.get_tick()
	if tick < last_tick:              # another game, or an earlier moment of this one
		forget()
	last_tick = tick
	var now := Achievements.read(host)
	if now.is_empty():
		return
	if not known:
		best.clear()
		Achievements.gained({}, now, best)
	else:
		for win in Achievements.gained(states, now, best):
			waiting.append(win)
			recent.erase(win["id"])
			recent[win["id"]] = win.duplicate()   # the newest is last
	known = true
	states = now

## A story card, the camera and the problem report are not talked over.
func has_the_floor() -> bool:
	if host.departure_view != null and host.departure_view.asking():
		return false
	return not (host.photo_mode != null and host.photo_mode.active) and not (host.bug_report != null and host.bug_report.shade.visible)

func wants_screen() -> bool:
	return up_close and waiting.any(func(w): return reveal.fits(w["id"]))

## Nobody is at the wheel of anything, so a screen of its own takes nothing away.
func stands_still() -> bool:
	if host.terminal.menu.visible:
		return true
	if host.probe_moving() or not host.held_drive.is_empty() or host.time_lapse.active and host.time_lapse.for_launch:
		return false
	if host.worker_view != null and host.worker_view.driving() or host.at_living_world():
		return false
	return host.flying_free.is_empty() or not (host.free_flight.busy() or host.free_flight.tug_view())

## The last thing built in this sitting: id, title, line. Empty when there is none.
func newest() -> Dictionary:
	return {} if recent.is_empty() else recent.values()[-1]

## Seen again from the Hardware screen, whenever the player likes.
func replay(id: String) -> void:
	var now := Achievements.read(host)
	if showing or not now.has(id) or not reveal.fits(id) and Reveal.Subject.find(host, id).is_empty():
		return
	var win: Dictionary = now[id].merged({"id":id, "great":id in Achievements.GREAT, "was":recent.get(id, {}).get("was", ""), "unknown":not recent.has(id), "kicker":"SEEN AGAIN"})
	show_up_close([win])

func horns(win: Dictionary) -> Array:
	great = win["great"]
	var name := "fanfare_grand" if great else "fanfare_%d" % (turn % 3 + 1)
	if not great:
		turn += 1
	hits = FANFARES[name]
	if host.interface_cues != null:
		host.interface_cues.fanfare(name)
	return hits

## The next of several new parts: its own horns, and the paper starts again.
func next_horns(win: Dictionary) -> Array:
	time = 0.0
	landed = 0
	paper.clear()
	return horns(win)

func begin(close_up := true) -> void:
	waited = 0.0
	waiting.sort_custom(func(a, b): return a["great"] and not b["great"])
	if close_up and wants_screen():
		var big := waiting.filter(func(w): return reveal.fits(w["id"]))
		waiting = waiting.filter(func(w): return not w in big)
		var number := Achievements.count(best) - big.size() - waiting.size()
		for win in big:
			number += 1
			win["kicker"] = "%s   NUMBER %d" % ["A GREAT ACHIEVEMENT" if win["great"] else "NEW PART", number]
		show_up_close(big)
		return
	var win: Dictionary = waiting[0]
	var others := waiting.slice(1)
	waiting = []
	great = win["great"]
	part = win["part"]
	kicker.text = win.get("kicker", "%s   NUMBER %d" % ["A GREAT ACHIEVEMENT" if great else "ACHIEVEMENT", Achievements.count(best)])
	title.text = win["title"]
	line.text = win["line"]
	stat.text = "" if String(win["value"]).is_empty() else "%s: %s" % [win["what"], win["value"]] if String(win["was"]).is_empty() or win["was"] == win["value"] else "%s: %s → %s" % [win["what"], win["was"], win["value"]]
	stat.visible = not stat.text.is_empty()
	var names: Array = others.slice(0, MOST_NAMED).map(func(w): return w["title"])
	also.text = "" if names.is_empty() else "Also new: " + ", ".join(names) + (" and %d more" % (others.size() - names.size()) if others.size() > names.size() else "")
	also.visible = not names.is_empty()
	var cues: Node = host.interface_cues
	hint.text = "M turns on the rest of the game's sound. Fanfares have their own volume in Power." if cues != null and not cues.chosen and not cues.enabled else ""
	hint.visible = not hint.text.is_empty()
	plan.visible = not part.is_empty()
	medal.visible = part.is_empty()
	if plan.visible:
		plan.present(host)
		plan.selected = part
		plan.fresh.clear()
	horns(win)
	time = 0.0
	landed = 0
	closed = false
	showing = true
	shown_count += 1
	paper.clear()
	# Laid out unseen, so that it has its true size when it lands.
	banner.modulate.a = 0.0
	banner.show()
	show()
	shine()

func show_up_close(big: Array) -> void:
	time = 0.0
	landed = 0
	closed = false
	showing = true
	shown_count += 1
	paper.clear()
	banner.hide()
	show()
	reveal.open(big, horns(big[0]))
	shine()

func play(delta: float) -> void:
	time += delta
	if reveal.active:
		if reveal.skipped and time < reveal.time:
			time = reveal.time
		reveal.play(delta)
	while landed < hits.size() and time >= hits[landed]:
		land()
	for p in paper:
		p["v"] += Vector2(sin(time*p["sway"] + p["spin"])*60.0, 330.0)*delta
		p["v"] *= pow(0.22, delta)
		p["at"] += p["v"]*delta
		p["turn"] += p["spin"]*delta
	if banner.visible and landed > 0:
		carry(delta)
	if time >= ends() and not reveal.active:
		stop()
		return
	shine()
	falling.queue_redraw()
	plan.canvas.queue_redraw()
	medal.queue_redraw()

func ends() -> float:
	return hits[0] + (GREAT_SHOWN_S if great else SHOWN_S)

func land() -> void:
	landed += 1
	if landed == 1:
		pointer = banner.get_global_mouse_position()
		low = not reveal.active and host.terminal.menu.visible and pointer.y < get_viewport().get_visible_rect().size.y*0.5
	burst()

## With the computer open, in the half of the screen where the pointer is not.
func place() -> float:
	banner.reset_size()
	var room := get_viewport().get_visible_rect().size
	if host.swarm_desk != null and (host.swarm_desk.visible or host.great_desk.visible or host.plan_desk.visible):      # its buttons are all at the right
		room.x = maxf(room.x - 460.0, 320.0)
	var fit := minf(1.0, minf((room.x - 40.0)/banner.size.x, room.y*0.46/banner.size.y))
	banner.pivot_offset = banner.size*0.5
	var tall := banner.size.y*fit
	var middle := room.y - 34.0 - tall*0.5 if low else 34.0 + tall*0.5
	banner.position = Vector2(room.x*0.5, middle) - banner.pivot_offset
	return fit

func carry(delta: float) -> void:
	var age: float = time - hits[0]
	var fit := place()
	# In from large, a little too small, and still; then a nudge at each later hit.
	var size := 1.0 + 0.55*exp(-age*13.0) - 0.05*exp(-age*5.0)*sin(age*17.0)
	for hit in hits.slice(1):
		if time > hit:
			size += 0.05*exp(-(time - hit)*7.0)
	banner.scale = Vector2.ONE*fit*size
	var here := banner.get_global_mouse_position()
	var over := here.distance_to(pointer) > 4.0 and Rect2(banner.position + banner.pivot_offset*(1.0 - fit), banner.size*fit).grow(10.0).has_point(here)
	var clear := 0.0 if closed or not has_the_floor() else HOVER if over else clampf((ends() - time)/FADE_S, 0.0, 1.0)
	banner.modulate.a = move_toward(banner.modulate.a, clear, delta*9.0)
	if closed and banner.modulate.a <= 0.0:
		banner.hide()

## Any click, and any key while there are buttons on the screen. The event goes on to
## whatever it was meant for.
func _input(event: InputEvent) -> void:
	if not showing or closed or reveal.active or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventMouseButton or event is InputEventKey and buttons_shown():
		closed = true

func buttons_shown() -> bool:
	if host.terminal.menu.visible:
		return true
	return [host.successor_design, host.voyage_desk, host.yard_desk, host.design_desk, host.ship_history, host.family_desk, host.waking_desk, host.center_desk, host.swarm_desk, host.great_desk, host.plan_desk, host.new_world_desk, host.star_desk].any(func(desk): return desk != null and desk.visible and desk.shade.visible)

func burst() -> void:
	var room := get_viewport().get_visible_rect().size
	var many := (120 if great else 90) if host.graphics_preset != "low" else 40
	if reveal.active:
		many /= 2                 # the part is what is to be looked at
	for i in many:
		var side := -1.0 if i % 2 == 0 or reveal.active else 1.0
		var lean := random.randf_range(0.10, 0.62)
		paper.append({
			"at":Vector2(room.x*(0.5 + side*0.52), room.y*random.randf_range(0.80, 1.0)),
			"v":Vector2(-side*sin(lean), -cos(lean))*room.y*random.randf_range(1.3, 2.9),
			"turn":random.randf()*TAU, "spin":random.randf_range(3.0, 11.0)*(1.0 if i % 3 else -1.0), "sway":random.randf_range(2.0, 5.0),
			"size":Vector2(random.randf_range(5.0, 9.0), random.randf_range(9.0, 17.0)), "color":PAPER[i % PAPER.size()], "spark":i % 5 == 0})

func strength() -> float:
	return clampf(time/hits[0], 0.0, 1.0)*clampf((ends() - time)/1.2, 0.0, 1.0)

func shine() -> void:
	var room := light.size
	var since := Vector3.ONE*99.0
	for i in landed:
		since[i] = time - hits[i]
	var show_light := {"room":room, "middle":room*Vector2(0.34, 0.5) if reveal.active else banner.position + banner.pivot_offset if landed > 0 else room*Vector2(0.5, 0.24), "strength":strength()*(0.45 if reveal.active else 1.0), "clock":time, "since":since}
	for name in show_light:
		light.material.set_shader_parameter(name, show_light[name])

func draw_paper() -> void:
	var fade := clampf((ends() - time)/1.2, 0.0, 1.0)
	var words: float = reveal.words_at()*falling.size.x if reveal.active else INF
	for p in paper:
		# It never falls over the words of the upgrade screen.
		var clear_of := clampf((words - p["at"].x)/(falling.size.x*0.05), 0.0, 1.0)
		if clear_of <= 0.0:
			continue
		var color := Color(p["color"], fade*clear_of)
		if p["spark"]:
			falling.draw_line(p["at"], p["at"] - p["v"]*0.035, color.lightened(0.3), 2.0, true)
			continue
		# Paper tumbles: it is thin when seen from its edge.
		falling.draw_set_transform(p["at"], p["turn"]*0.35, Vector2(1.0, absf(cos(p["turn"]))*0.9 + 0.1))
		falling.draw_rect(Rect2(-p["size"]*0.5, p["size"]), color.darkened(0.25 if cos(p["turn"]) < 0.0 else 0.0))
	falling.draw_set_transform(Vector2.ZERO)

## The new part lights up on the drawing of the probe.
func draw_part() -> void:
	if part.is_empty() or not showing:
		return
	var at: Vector2 = plan.spot(part)
	for i in 3:
		var u := fposmod((time - hits[0])*0.7 + i/3.0, 1.0)
		plan.canvas.draw_arc(at, 6.0 + 34.0*u, 0.0, TAU, 40, Color(GOLD, 0.9*(1.0 - u)), 2.5, true)
	plan.canvas.draw_circle(at, 5.0, GOLD)

## For what is not a part of the probe: a gear with a star in it.
func draw_medal() -> void:
	var at := medal.size*0.5
	var gear := PackedVector2Array()
	for i in 48:
		var a := TAU*i/48.0 + time*0.25
		gear.append(at + Vector2.from_angle(a)*(66.0 if i % 4 < 2 else 56.0))
	medal.draw_colored_polygon(gear, Look.AMBER.darkened(0.15))
	medal.draw_circle(at, 48.0, Look.BASALT)
	medal.draw_arc(at, 48.0, 0.0, TAU, 64, GOLD, 2.0, true)
	var star := PackedVector2Array()
	for i in 10:
		star.append(at + Vector2.from_angle(TAU*i/10.0 - PI*0.5)*(36.0 if i % 2 == 0 else 15.0))
	medal.draw_colored_polygon(star, GOLD)
