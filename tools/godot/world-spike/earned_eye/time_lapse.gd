extends RefCounted
## Watching time pass (docs/TIME_LAPSE_MK1.md). The probe idles and the eye
## opens for a frame now and then, so a day goes by in seconds. The simulation
## still runs every one of its own steps; only the wait is shorter.
const RATE := 60.0
const RAMP := 1.2          # seconds to reach full speed
const EYE_W := 3.0         # 50 W optics, open about one second in seventeen
const RESERVE_J := 5000.0  # wake before the battery is really empty

var host: Node
var active := false
var rate := 1.0
var loads: PackedFloat64Array
var below_target := false
var baking := false
var tending := false
var metal := false
## Waiting for daylight because the next step (docs/BASIN_SURVEY.md) needs it.
var for_light := false

func setup(owner: Node) -> void:
	host = owner

func furnace_baking() -> bool:
	if not host.sim.has_method("get_furnace"):
		return false
	if metal_melting():
		return true
	var load_now: Dictionary = host.sim.get_furnace(0).get("load", {})
	return not load_now.is_empty() and not bool(load_now.get("done", false))

func metal_melting() -> bool:
	return host.sim.has_method("get_salvage") and not bool(host.sim.get_salvage(0).get("melt", {"done":true})["done"])

## The tender reloads by itself, so there is nothing to stop for until it cannot go on.
func tender_busy() -> bool:
	if not host.sim.has_method("get_tender"):
		return false
	var bot: Dictionary = host.sim.get_tender(0)
	return bool(bot.get("working", false)) and not bool(bot.get("jar_full", false))

func target_j() -> float:
	return host.terminal.recovery.recharge_target_fraction*host.sim.get_energy_capacity_j()

## Empty when time can be let go, otherwise what to finish first.
func blocker() -> String:
	if not host.eye_online:
		return "Turn the optics on first."
	if host.probe_moving():
		return "Stop the probe first."
	if not host.sim.get_outcrop_job().is_empty():
		return "Finish the current job first."
	if host.sim.get_stored_energy_j() <= 2.0*RESERVE_J:
		return "The battery is too low to watch. Hibernate instead."
	return ""

func start() -> bool:
	var why := blocker()
	if why.is_empty():
		loads = host.sim.get_power_allocations()
		host.hibernate()
		why = host.terminal.recovery.recharge_blocker()
		if why == "Battery reserve is full.":
			why = ""
		if not why.is_empty():
			restore()
	if not why.is_empty():
		host.last_command = "Time-lapse: "+why
		return false
	host.sim.allocate_power(0, EYE_W)
	active = true
	rate = 1.0
	below_target = host.sim.get_stored_energy_j() < target_j()
	tending = tender_busy()
	# The tender waits while metal melts, so that is what to watch for.
	metal = metal_melting()
	tending = tending and not metal
	baking = furnace_baking() and not tending
	for_light = too_dark() and not host.terminal.first_outing(host.survival_energy()).is_empty()
	host.last_command = ""
	return true

## The native survey refuses to look round below this light (kSurveyMinIrradiance).
const SURVEY_LIGHT := 150.0
func too_dark() -> bool:
	return float(host.survival_energy().get("irradiance_w_m2", 0.0)) < SURVEY_LIGHT

func restore() -> void:
	for circuit in range(loads.size()):
		host.sim.allocate_power(circuit, loads[circuit])

func stop(why: String) -> void:
	if not active:
		return
	active = false
	restore()
	host.last_command = why

## One screen frame. False when the simulation refuses to advance.
func step(delta: float) -> bool:
	rate = minf(RATE, rate+(RATE-1.0)*delta/RAMP)
	if not host.sim.advance_ticks(int(round(minf(delta, 0.1)*rate*1_000_000.0))):
		return false
	var energy: float = host.sim.get_stored_energy_j()
	if baking and not furnace_baking():
		stop("The metal has melted: pour it at the furnace." if metal else "The furnace is done: the gas is ready to collect.")
	elif tending and not tender_busy():
		stop("The tender has stopped: "+String(host.sim.get_tender(0).get("status", "")))
	elif for_light and not too_dark():
		stop("It is light again.")
	elif energy <= RESERVE_J:
		stop("Time-lapse stopped: the battery is nearly empty. Hibernate until daylight.")
	elif below_target and energy >= target_j():
		stop("Time-lapse stopped: the battery reached its target.")
	return true

func text() -> String:
	return "%.0f times faster%s" % [rate, ", tender at work" if tending else ", metal melting" if metal else ", furnace baking" if baking else ""]
