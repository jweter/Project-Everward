extends Node3D
## A worker that was just told to go: for a moment the pictures show it setting
## out (docs/WHERE_AND_WHAT_NOW.md). It reads the state of the workers and changes
## nothing, so every way of sending one is seen: its card, a team, or Recovery.
const CrashSite := preload("res://earned_eye/crash_site.gd")
const WorkerView := preload("res://earned_eye/worker_view.gd")
const WATCH_S := 14.0      # how long it is shown once it rolls
const NEWS_S := 7.0        # how long an order is shown while it still charges
const LIFE_S := 600.0      # an order this old is no news when it finally rolls
const HOME := ["docked", "parked"]
var host: Node
var view: SubViewport
var camera: Camera3D
var known: Dictionary = {}     # id -> was it ordered out
var id := ""
var left_s := 0.0
var age_s := 0.0
var rolling := false
var post := Vector3.INF        # where the camera stands

func _init() -> void:
	name = "SendOff"

func mount(eye: Node) -> void:
	host = eye
	view = SubViewport.new()
	view.size = Vector2i(480, 270)
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.world_3d = eye.get_world_3d()
	add_child(view)
	camera = Camera3D.new()
	camera.fov = 30.0
	camera.near = 0.05
	camera.current = true
	view.add_child(camera)

## {ordered, state} of a worker; empty when it is not built.
func worker(who: String) -> Dictionary:
	if who == WorkerView.FLYER:
		var craft: Dictionary = host.sim.get_flyer()
		return {} if craft.is_empty() else {"ordered": bool(craft["ordered"]), "state": String(craft["state"])}
	var info: Dictionary = host.sim.get_tender(0) if who == WorkerView.TENDER else host.sim.get_bot(who)
	return {} if info.is_empty() or not info.get("built", true) else {"ordered": bool(info.get("working", false)), "state": String(info.get("state", ""))}

func body(who: String) -> Node3D:
	if who == WorkerView.FLYER:
		return host.flyer
	if who == WorkerView.TENDER:
		return host.furnace_tender.bot
	return host.crash_site.scout_visual if who == CrashSite.SCOUT["id"] else host.crash_site.bot_parts[who]["root"]

## True while there is something to look at.
func showing() -> bool:
	return not id.is_empty() and left_s > 0.0

## Another game was loaded: what its workers do is not news.
func forget() -> void:
	known.clear()
	id = ""
	left_s = 0.0

func sync(delta: float) -> void:
	if host.sim == null or not host.ready_for_boot or not host.sim.has_method("get_flyer"):
		return
	for who in WorkerView.NAMES:
		var now := worker(who)
		var ordered: bool = now.get("ordered", false)
		if ordered and not known.get(who, true):
			id = who
			left_s = NEWS_S
			age_s = 0.0
			rolling = false
			post = Vector3.INF
		known[who] = ordered
	if not id.is_empty():
		var now := worker(id)
		age_s += delta
		left_s = maxf(left_s - delta, 0.0)
		if not now.get("ordered", false) or age_s > LIFE_S or rolling and left_s <= 0.0:
			id = ""
		elif not rolling and not now["state"] in HOME:
			rolling = true
			left_s = WATCH_S
	var on: bool = showing() and host.eye_online
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if on:
		aim()

## The camera stands on the open side of the worker, away from the wreck, and
## turns after it as it leaves.
func aim() -> void:
	var at := body(id).global_position + Vector3(0, 0.15, 0)
	if not post.is_finite():
		var p: PackedFloat64Array = host.sim.get_position()
		var out := at - Vector3(p[1], at.y, -p[0])
		out.y = 0.0
		out = out.normalized() if out.length() > 0.1 else Vector3.RIGHT
		post = at + out.rotated(Vector3.UP, 0.6)*1.7 + Vector3(0, 0.65, 0)
	camera.look_at_from_position(post, at)

## For work_now.gd, in the same shape as any other work.
func read() -> Dictionary:
	if not showing():
		return {}
	var who: String = WorkerView.NAMES[id]
	var charging: bool = not rolling or worker(id).get("state", "") in ["to_dock", "retracing"]
	return {"key": "send_off", "title": "%s %s" % [who, "sets out" if rolling else "has its orders"],
		"does": ("It flies off to search the basin." if id == WorkerView.FLYER else "It drives home to charge, then goes to work." if charging else "It leaves its dock and drives to work.") if rolling else "It charges at its dock first, then it leaves.",
		"share": -1.0, "left_s": -1.0, "scene": "worker", "site": ""}
