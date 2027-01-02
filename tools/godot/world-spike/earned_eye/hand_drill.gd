extends Control
## Hand on the drill (docs/HAND_ON_THE_DRILL_MK1.md): while the arm drills or cuts, holding E
## leans on the tool. The gauge shows how hard, where this rock chokes the bit, and its heat.
## The simulation decides everything; this sends the key and shows, sounds and shakes the answer.
const Look = preload("res://earned_eye/interface_theme.gd")
const KEY := KEY_E
const WORDS := {"drill":"drill", "cut":"cutter", "salvage":"cutter"}
const WIDE := 380.0
const HIGH := 92.0
const TOLD_S := 2.6
const SHAKE := 0.012        # metres the eye is moved, at the very worst
const GAZE_S := 0.5
const SEEN_M := 0.9         # how far round the tool the eye sees
const GOOD_BITE := 0.75     # hand_good_bite in hand_drill.hpp: where the green begins
var host: Node
var down := false
var hand: Dictionary = {}
var kind := ""
var told := 0              # the last result already shown
var news := ""
var news_ink := Look.GREEN
var news_s := 0.0
var in_a_row := 0
var was_bound := false
var clock := 0.0
var gauge: Dictionary = {}   # what is drawn: the own drill, or the other player's while helping
var helping := false
var gaze := 0.0            # how far the eye has turned to the tool, 0 to 1

func mount(eye: Node) -> void:
	host = eye
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()

## The player's eye is on the tool, and the key means nothing else just now.
func allowed() -> bool:
	return host.ready_for_boot and host.eye_online and not host.terminal.menu.visible and not host.time_lapse.active \
		and not host.at_living_world() and host.flying_free.is_empty() and not (host.worker_view != null and host.worker_view.driving())

func fits() -> bool:
	return allowed() and bool(host.sim.get_hand()["fits"])

## The key counts while the arm is on its way too, so a hand can be ready for the rock.
func press(pressed: bool) -> bool:
	if pressed and kind.is_empty() and allowed() and host.play_link != null and not host.play_link.their_drill().is_empty():
		if host.play_link.puff():
			tell("You blew the hole clean.", Look.ICE)
			host.interface_cues.tap("thump")
		return true
	if pressed and not (allowed() and host.terminal.recovery != null and host.terminal.recovery.cut_job in WORDS and host.terminal.recovery.state in ["cut_deploy", "cut_approach", "cutting"]):
		return false
	down = pressed
	return true

## Time runs at its own pace as long as the player is at it.
func busy() -> bool:
	return bool(hand.get("fits", false)) and (down or float(hand["force"]) > 0.0 or bool(hand["bound"]))

func before(sim: Object) -> void:
	if down and not allowed():
		down = false
	sim.set_hand(down)

func after(sim: Object, delta: float) -> void:
	hand = sim.get_hand()
	clock += delta
	kind = String(sim.get_outcrop_job().get("kind", "")) if hand["fits"] else ""
	if down and kind.is_empty() and host.terminal.recovery.state not in ["cut_deploy", "cut_approach", "cutting"]:
		down = false      # the work is done: the key starts afresh with the next
	news_s = maxf(0.0, news_s - delta)
	var bound: bool = hand["bound"]
	if bound and not was_bound:
		in_a_row = 0
		tell("The bit choked and stuck. Ease off before it runs hot.", Look.RED)
		host.interface_cues.tap("thump")
	was_bound = bound
	var last: Dictionary = hand["last"]
	if int(last["n"]) < told:
		told = int(last["n"])     # another save was loaded
	elif int(last["n"]) > told:
		told = int(last["n"])
		result(last)
	host.interface_cues.lean(float(hand["force"]) / maxf(0.01, float(hand["founder"])) if busy() else 0.0, float(hand["heat"]))
	gaze = move_toward(gaze, 1.0 if allowed() and not kind.is_empty() and busy() else 0.0, delta / GAZE_S)
	shake()
	var theirs: Dictionary = host.play_link.their_drill() if host.play_link != null and kind.is_empty() else {}
	helping = not theirs.is_empty()
	gauge = theirs if helping else hand
	visible = allowed() and (helping or not kind.is_empty() or news_s > 0.0)
	if visible:
		queue_redraw()

func result(last: Dictionary) -> void:
	in_a_row = in_a_row + 1 if last["clean"] else 0
	var row := " %d in a row!" % in_a_row if in_a_row > 1 else ""
	if host.play_link != null:
		host.play_link.pass_done(float(last["kg"]))
	match String(last["kind"]):
		"drill":
			tell(("Clean pass: +%.2f kg.%s" if last["clean"] else "+%.2f kg of rock.%s") % [last["kg"], row], Look.GREEN if last["clean"] else Look.INK)
		"cut":
			tell("Clean cut. The sample is free." + row if last["clean"] else "The sample is free.", Look.GREEN if last["clean"] else Look.INK)
		_:
			tell("Clean cut through the metal." + row if last["clean"] else "That piece is off.", Look.GREEN if last["clean"] else Look.INK)
	if last["clean"]:
		host.interface_cues.tap("clunk")

func tell(what: String, ink: Color) -> void:
	news = what
	news_ink = ink
	news_s = TOLD_S

## The eye turns to the tool and closes in while a hand is on it, and back again afterwards.
func watch_tool(camera: Camera3D) -> void:
	if gaze <= 0.0 or host.native_arm == null:
		return
	var share := smoothstep(0.0, 1.0, gaze)
	var to: Vector3 = host.native_arm.tool_tip - camera.global_position
	if to.length() < 0.1:
		return
	var aim := Basis.looking_at(to)
	camera.global_basis = Basis(camera.global_basis.get_rotation_quaternion().slerp(aim.get_rotation_quaternion(), share))
	camera.fov = lerpf(camera.fov, minf(camera.fov, rad_to_deg(2.0 * atan(SEEN_M / to.length()))), share)

## The hull carries the drill to the eye: a hum while it bites, a judder as it chokes.
func shake() -> void:
	if host.camera == null:
		return
	var much := 0.0
	if allowed() and busy():
		much = 1.0 if hand["bound"] else 0.15 * minf(1.0, float(hand["force"]) / maxf(0.01, float(hand["founder"]))) + 0.7 * float(hand["heat"])
	host.camera.h_offset = SHAKE * much * sin(clock * 91.0)
	host.camera.v_offset = SHAKE * much * sin(clock * 73.0 + 1.3)

func prompt() -> String:
	if helping:
		var who: String = host.play_link.other_name()
		if gauge["bound"]:
			return "%s is stuck! E blows the bit free." % who if float(gauge["wait"]) <= 0.0 else "%s is stuck. Gas is building up." % who
		if float(gauge["wait"]) > 0.0:
			return "The hole is clean." if gauge["clean"] else "Gas is building up for the next puff."
		return "%s drills. E blows the chips away." % who
	if hand["bound"]:
		return "Stuck: the bit is being backed out."
	if float(hand["force"]) > float(hand["founder"]) and float(hand["force"]) > 0.0:
		return "Choking: let go of E a moment!"
	if float(hand["force"]) >= GOOD_BITE * float(hand["founder"]) and float(hand["force"]) > 0.0:
		return "Biting well: big chips. Keep it there."
	if hand["touched"] or down:
		return "Hold E to press harder. Keep it in the green."
	return "Hold E to lean on the %s." % WORDS.get(kind, "drill")

func area() -> Rect2:
	var floor_y: float = host.status_panel.get_global_rect().position.y - global_position.y
	return Rect2(Vector2((size.x - WIDE) * 0.5, floor_y - HIGH - 18.0), Vector2(WIDE, HIGH))

func _draw() -> void:
	if gauge.is_empty():
		return
	var at := area()
	var font := Look.bold()
	if news_s > 0.0:
		var ink := news_ink
		ink.a = clampf(news_s / 0.5, 0.0, 1.0)
		var rise := 10.0 * (1.0 - news_s / TOLD_S)
		var wide := font.get_string_size(news, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.HEADING).x
		var spot := Vector2(size.x * 0.5 - wide * 0.5, at.position.y - 14.0 - rise)
		draw_string_outline(font, spot, news, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.HEADING, 6, Color(0, 0, 0, 0.75 * ink.a))
		draw_string(font, spot, news, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.HEADING, ink)
	if kind.is_empty() and not helping:
		return
	draw_style_box(Look.box(Color(Look.BASALT, 0.88), 10, 5, 8, Look.LINE), at)
	draw_string(font, at.position + Vector2(14, 24), prompt(), HORIZONTAL_ALIGNMENT_LEFT, WIDE - 28, Look.BODY, Look.RED if gauge["bound"] or float(gauge["heat"]) > 0.5 else Look.INK)
	var bar := Rect2(at.position + Vector2(14, 38), Vector2(WIDE - 28, 18))
	draw_rect(bar, Look.RAISED)
	var point := float(gauge["founder"])
	if point > 0.0:
		var green := Rect2(bar.position + Vector2(bar.size.x * point * GOOD_BITE, 0), Vector2(bar.size.x * point * (1.0 - GOOD_BITE), bar.size.y))
		var beyond := Rect2(Vector2(green.end.x, bar.position.y), Vector2(bar.end.x - green.end.x, bar.size.y))
		var biting: bool = float(gauge["force"]) >= GOOD_BITE * point and float(gauge["force"]) <= point
		draw_rect(green, Color(Look.GREEN, 0.95 if biting else 0.5))
		draw_rect(beyond, Color(Look.RED, 0.28 + 0.5 * float(gauge["heat"])))
	var needle := bar.position.x + bar.size.x * float(gauge["force"])
	draw_rect(Rect2(needle - 2, bar.position.y - 5, 4, bar.size.y + 10), Look.INK)
	# How far this pass is, and under it how hot the bit runs.
	var low := Rect2(bar.position + Vector2(0, 28), Vector2(bar.size.x, 5))
	draw_rect(low, Look.RAISED)
	draw_rect(Rect2(low.position, Vector2(low.size.x * float(gauge["done"]), low.size.y)), Look.ICE)
	if float(gauge["heat"]) > 0.02:
		var hot := Rect2(low.position + Vector2(0, 9), Vector2(low.size.x * float(gauge["heat"]), 5))
		draw_rect(hot, Look.AMBER.lerp(Look.RED, float(gauge["heat"])))
