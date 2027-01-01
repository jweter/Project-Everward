extends Node3D
## Worker Drive Mk I (docs/WORKER_ORDERS_MK1.md): the player at one worker's controls,
## looking out of the camera on its mast. Native drives it, remembers its way home and
## decides what stops it; this only asks, shows and says what the keys do.
const CrashSite := preload("res://earned_eye/crash_site.gd")
const TENDER := "basin-tender"
const NAMES := {"crash-bot-01":"Mining bot", "crash-bot-02":"Second mining bot", "crash-scout-01":"Survey bot", "basin-tender":"Furnace tender", "basin-flyer":"Flyer"}
const KEYS := {KEY_W:Vector2i(1, 0), KEY_UP:Vector2i(1, 0), KEY_S:Vector2i(-1, 0), KEY_DOWN:Vector2i(-1, 0),
	KEY_A:Vector2i(0, -1), KEY_LEFT:Vector2i(0, -1), KEY_D:Vector2i(0, 1), KEY_RIGHT:Vector2i(0, 1)}
## The flyer goes up and down as well, and turns and pushes with the same keys.
const FLYER := "basin-flyer"
const FLY_KEYS := {KEY_W:Vector3i(1, 0, 0), KEY_S:Vector3i(-1, 0, 0), KEY_A:Vector3i(0, -1, 0), KEY_LEFT:Vector3i(0, -1, 0), KEY_D:Vector3i(0, 1, 0), KEY_RIGHT:Vector3i(0, 1, 0),
	KEY_SPACE:Vector3i(0, 0, 1), KEY_UP:Vector3i(0, 0, 1), KEY_C:Vector3i(0, 0, -1), KEY_DOWN:Vector3i(0, 0, -1)}
## Where the camera sits on each, over the tracks and behind whatever it works with.
const MAST := {"basin-tender":Vector3(0, 0.62, 0.34)}
const MAST_SMALL := Vector3(0, 0.36, 0.26)

var host: Node
var held: Dictionary = {}
var info: Dictionary = {}
var last := ""        # the one to go back to
var said := ""        # what just happened, until the next key
var sway := 0.0

func _init() -> void:
	name = "WorkerView"

func mount(eye: Node) -> void:
	host = eye

func able() -> bool:
	return host.sim != null and host.sim.has_method("get_driven_worker")

func driving() -> bool:
	return not info.is_empty()

func flying() -> bool:
	return driving() and info["id"] == FLYER

## Every worker that has been built, in the order the game meets them.
func built() -> Array:
	if not able():
		return []
	return NAMES.keys().filter(func(id): return not (host.sim.get_flyer() if id == FLYER else host.sim.get_worker_orders(id)).is_empty())

## Why the player cannot take this one's controls now; empty when they can.
func blocker(id: String) -> String:
	if not able() or not host.eye_online:
		return "Bring the eye and its circuits online first"
	if host.departing.get("flying", false) and not linked():
		return "The probe is in the air" if host.free_flight == null or host.free_flight.works.is_empty() else "Too far for a bare wire. A control center on your dock reaches the crash site"
	if host.sim.get_hop().get("in_flight", false):
		return "The probe is in the air"
	if host.survival_energy().get("ground_trial_active", false):
		return "Stop the probe first"
	if host.terminal.recovery.state not in ["idle", "complete"]:
		return "Finish or recover the acquisition first"
	return "" if driving() and info["id"] != id else String(host.sim.get_take_wheel_blocker(id))

## From orbit it takes the control center's aerial, and its relays round the moon.
func linked() -> bool:
	return host.free_flight != null and not host.flying_free.is_empty() and host.free_flight.has_center()

func take(id: String) -> bool:
	if not blocker(id).is_empty():
		return false
	if driving():
		host.sim.let_go_wheel()
	if host.time_lapse.active:
		host.time_lapse.stop("Back to normal time.")
	host.release_drive()
	host.set_work_view(false)
	host.terminal.recovery.jose_cancel("You took a worker's controls.")
	if not host.sim.take_wheel(id, -rad_to_deg(facing(id))):
		info = {}
		return false
	held.clear()
	last = id
	said = ""
	host.terminal.menu.hide()
	info = host.sim.get_driven_worker()
	return true

func let_go() -> void:
	if able():
		host.sim.let_go_wheel()
	held.clear()
	info = {}
	said = ""

## Q goes from the probe to the worker driven last, then to the next one along.
func next() -> bool:
	var all := built()
	if all.is_empty():
		return false
	var at := all.find(last)
	if driving():
		at = all.find(info["id"]) + 1
	for i in range(all.size()):
		var id: String = all[(maxi(at, 0) + i) % all.size()]
		if not (driving() and id == info["id"]) and take(id):
			return true
	return false

## The way it faces on screen, as a turn about the scene's up axis.
func facing(id: String) -> float:
	if id == TENDER:
		return host.furnace_tender.heading
	if id == FLYER:
		return host.flyer.heading
	if id == CrashSite.SCOUT["id"]:
		return host.crash_site.scout_heading
	return float(host.crash_site.bot_parts[id]["heading"])

## True when the key was meant for the worker. Every key is, apart from the ones for the game itself.
func key(code: int, pressed: bool) -> bool:
	if code in (FLY_KEYS if flying() else KEYS):
		if pressed:
			held[code] = true
			said = ""
		else:
			held.erase(code)
		return true
	if not pressed or code in [KEY_P, KEY_M]:
		return false
	match code:
		KEY_E, KEY_BACKSPACE:
			var up := flying()
			let_go()
			host.last_command = ("Back in orbit. " if linked() else "Back at the probe. ")+("The flyer comes home by itself." if up else "The worker drives home and carries on.")
		KEY_Q:
			if not next():
				said = "There is no other worker to take over."
		KEY_F:
			work_here()
	return true

func work_here() -> void:
	var rock := String(info["rock"])
	var id := String(info["id"])
	if not String(info["work_blocker"]).is_empty():
		said = String(info["work_blocker"]) + "."
		return
	if host.sim.work_here():
		held.clear()
		info = {}
		host.last_command = "%s now works %s. It knows the way." % [NAMES[id], CrashSite.rock_name(rock)]
		host.terminal.recovery.survey_result = host.last_command

func steer() -> void:
	if not driving():
		return
	if not host.eye_online:
		let_go()
		return
	if host.terminal.menu.visible:
		held.clear()
	if flying():
		var go := Vector3i.ZERO
		for code in held:
			go += FLY_KEYS.get(code, Vector3i.ZERO)
		host.sim.steer_flyer(clampi(go.x, -1, 1), clampi(go.y, -1, 1), clampi(go.z, -1, 1))
		return
	var ask := Vector2i.ZERO
	for code in held:
		ask += KEYS.get(code, Vector2i.ZERO)
	host.sim.steer_worker(clampi(ask.x, -1, 1), clampi(ask.y, -1, 1))

## Reads native again and puts the eye on the worker's mast. Called after the probe's own eye is placed.
func sync(camera: Camera3D, delta: float) -> void:
	var flew := flying()
	info = host.sim.get_driven_worker() if able() else {}
	host.crash_site.from_air = flying()
	if not driving():
		# Low on gas it takes itself home, and says so.
		if flew:
			held.clear()
			host.last_command = "Back at the probe. "+String(host.sim.get_flyer().get("status", ""))
		return
	if flying():
		camera.global_transform = host.flyer.eye_view()
		camera.fov = 82.0
		return
	var p: PackedFloat64Array = info["position"]
	var turn := Basis(Vector3.UP, -deg_to_rad(float(info["heading_deg"])))
	var at := Vector3(p[1], host.crash_ground.floor_y, -p[0])
	sway = lerpf(sway, float(info["speed_mps"]), clampf(delta*6.0, 0.0, 1.0))
	camera.global_position = at + turn*(MAST.get(info["id"], MAST_SMALL) as Vector3)
	# It leans back a touch as it pulls away, and settles.
	camera.global_basis = turn*Basis(Vector3.RIGHT, -0.20 + (float(info["speed_mps"]) - sway)*0.12)
	camera.fov = 78.0

func phase() -> String:
	return "%s // YOU HAVE ITS CONTROLS // HEADING %s" % [String(NAMES[info["id"]]).to_upper(), host.EngineeringTerminal.heading_text(float(info["heading_deg"])).to_upper()]

func battery() -> float:
	return float(info["battery_j"])/maxf(float(info["battery_max_j"]), 1.0)

## The line in the middle: what stops it, what can be done here, or how things stand.
func prompt() -> String:
	if not said.is_empty():
		return said
	var rock := String(info["rock"])
	if not rock.is_empty() and info["id"] != CrashSite.SCOUT["id"]:
		var why := String(info["work_blocker"])
		return "Press F: it works %s from now on." % CrashSite.rock_name(rock) if why.is_empty() else "%s: %s." % [CrashSite.rock_name(rock).capitalize(), why.left(1).to_lower() + why.substr(1)]
	if not String(info["note"]).is_empty():
		return String(info["note"])
	if flying():
		var craft: Dictionary = host.sim.get_flyer()
		if craft["standing"]:
			return "On its legs, tank %.0f%% full. Hold Space to take off." % (100.0*battery())
		var left := maxf(float(craft["gas_kg"]) - float(craft["reserve_kg"]), 0.0)/float(craft["hover_kgps"])
		return "%.0f m up, %.0f m from its pad. Gas for about %.0f more minutes, then it flies home." % [float(craft["height_m"]), float(info["home_m"]), left/60.0] if left > 90.0 else "%.0f m up, %.0f m from its pad. Gas for about %.0f more seconds, then it flies home." % [float(craft["height_m"]), float(info["home_m"]), left]
	return "Its battery %.0f%%, %.0f m out. Press E: it drives back by itself." % [100.0*battery(), float(info["home_m"])]

func key_list() -> Array:
	var keys := [["W S", "drive"], ["A D", "turn"]] if not flying() else [["Space", "up"], ["C", "down"], ["W S", "fly"], ["A D", "turn"]]
	if not String(info["rock"]).is_empty() and String(info["work_blocker"]).is_empty():
		keys.push_front(["F", "work this rock"])
	if built().size() > 1:
		keys.append(["Q", "next worker"])
	keys.append_array([["E", "back to orbit" if linked() else "back to the probe"], ["P", "photo mode"], ["Tab", "onboard computer"], ["F6", "report a problem"]])
	return keys
