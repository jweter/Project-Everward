extends SceneTree
## The drawing of the whole probe on the Hardware screen (docs/PROBE_FORM_MK1.md):
## every part can be chosen and read, and only native receipts fill it in.
const ProbePlan := preload("res://earned_eye/probe_plan.gd")

## Native answers a probe can give, from nothing earned to everything so far.
class Sim extends RefCounted:
	var lens := {"installed":false, "mirror":0, "lot":"", "feed_px":160.0}
	var filters := {"bands":[]}
	var parts := []
	var bit := ""
	var flight := {"thruster_installed":false, "thrust_n":0.0, "propellant_kg":0.0, "hops_flown":0}
	var power := {"drive_force_n":0.0, "fan_peak_w":0.0, "reserve_j":60000.0, "capacity_j":120000.0}
	func get_optical_lens() -> Dictionary: return lens
	func get_colour_filters() -> Dictionary: return filters
	func get_salvage(_arm: int) -> Dictionary: return {"parts":parts, "drive_mps":1.1 if not parts.is_empty() else 0.75}
	func get_fitted_drill_bit() -> String: return bit
	func get_flight_readiness() -> Dictionary: return flight
	func get_awakening_energy() -> Dictionary: return power
	var orbit := {}
	var works := {}
	var legacy := {}
	func get_flight() -> Dictionary: return orbit
	func get_works() -> Dictionary: return works
	func get_legacy() -> Dictionary: return legacy

class Arm extends Node3D:
	var xrf_receipt := {}

class Host extends Node:
	var sim: Object
	var native_arm := Arm.new()

var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("PROBE_PLAN_FAIL ", label)

func run() -> void:
	root.size = Vector2i(1280, 720)
	var host := Host.new()
	root.add_child(host)
	host.sim = Sim.new()
	var plan := ProbePlan.new()
	plan.size = Vector2(820, 700)
	root.add_child(plan)
	empty(host, plan)
	earned(host, plan)
	in_orbit(host, plan)
	restored(host, plan)
	await laid_out(plan)
	host.native_arm.free()
	await in_the_game()
	print("PROBE_PLAN_%s checks=%d" % ["PASS" if failures == 0 else "FAIL", checks])
	quit(1 if failures else 0)

func said(plan: Control) -> String:
	return "\n".join(plan.report_text())

func empty(host: Node, plan: Control) -> void:
	plan.present(host)
	var legend := plan.get_node_or_null("SchematicLegend") as Label
	check(legend != null and legend.is_visible_in_tree() and legend.text.contains("not the physical shape"), "the drawing is visibly identified as a schematic")
	var now: Dictionary = plan.states
	check(now.keys().size() == plan.picks.size(), "every part has its own button")
	check(now["filters"][0] == ProbePlan.LATER and now["wheels"][0] == ProbePlan.LATER and now["eye"][0] == ProbePlan.PART, "nothing is granted without a receipt")
	check(plan.fresh.is_empty(), "the first look announces nothing")
	for id in now:
		plan.choose(id)
		check(plan.selected == id and plan.picks[id].button_pressed, id+" stays chosen")
		var text := said(plan)
		check(text.contains(ProbePlan.title(id)) and text.contains(ProbePlan.WORDS[now[id][0]]), id+" is named with its state")
		check(text.contains("What it does") and text.contains("You have") and text.contains("Next"), id+" says what it does, what you have and what comes next: "+text)

func earned(host: Node, plan: Control) -> void:
	plan.choose("core")
	host.sim.parts = [{"id":"fan-array", "cast":false, "blocker":"18 kg of metal required; 2.0 kg on board"}, {"id":"road-wheels", "cast":false, "blocker":"Build the furnace first"}]
	host.sim.power["drive_force_n"] = 182.0
	plan.present(host)
	for want in [["dorsal", "Not yet: 18 kg of metal required"], ["wheels", "Not yet: Build the furnace first"]]:
		plan.choose(want[0])
		check(said(plan).contains(want[1]), "%s says what stops its next step: %s" % [want[0], said(plan)])
	plan.choose("core")
	host.sim.lens = {"installed":true, "mirror":0, "lot":"glass-07", "feed_px":285.0}
	plan.present(host)
	check(plan.fresh.has("eye") and plan.picks["eye"].text.contains("new"), "a new lens is marked")
	check(plan.selected == "core", "news does not take the choice away")
	plan.choose("eye")
	check(said(plan).contains("glass-07") and said(plan).contains("285") and said(plan).contains("Before"), "it shows the lens, its lot and what was there before: "+said(plan))
	check(not plan.fresh.has("eye"), "looking at it settles the news")
	host.sim.lens = {"installed":true, "mirror":2, "lot":"glass-07", "feed_px":1920.0}
	host.sim.filters = {"bands":["red", "blue"]}
	host.sim.parts = [{"id":"road-wheels", "cast":true}, {"id":"gas-bottle", "cast":true}, {"id":"fan-array", "cast":true}]
	host.sim.bit = "ore-02"
	host.sim.flight = {"thruster_installed":true, "thrust_n":410.0, "propellant_kg":3.25, "hops_flown":2}
	host.sim.power = {"drive_force_n":182.0, "fan_peak_w":24.0, "reserve_j":60000.0, "capacity_j":180000.0}
	host.native_arm.xrf_receipt = {"lot":"ore-05", "reference_checked":false}
	plan.present(host)
	var now: Dictionary = plan.states
	check(now["eye"][0] == ProbePlan.HAVE and now["filters"][0] == ProbePlan.PART and now["wheels"][0] == ProbePlan.HAVE and now["dorsal"][0] == ProbePlan.HAVE and now["drive"][0] == ProbePlan.PART, "each receipt fills in its own part")
	for want in [["filters", "red and blue"], ["filters", "green"], ["wheels", "182 N"], ["wheels", "1.10 m/s"], ["dorsal", "24 W"], ["drive", "410 N"], ["drive", "3.25 kg"], ["tools", "ore-02"], ["tools", "not checked"], ["core", "180 kJ"]]:
		plan.choose(want[0])
		check(said(plan).to_lower().contains(want[1].to_lower()), "%s reports %s: %s" % [want[0], want[1], said(plan)])
	for id in now:
		check(not (now[id][1]+now[id][2]).to_lower().contains("bottle"), "the tender's gas bottle is not claimed as part of the probe")
	host.sim.bit = ""
	host.sim.power["reserve_j"] = 50000.0
	plan.present(host)
	check(plan.fresh.is_empty(), "a part taken off, or charge used, is not news")

## The stern, the weld, the mended engine and the new body all show on the drawing.
func in_orbit(host: Node, plan: Control) -> void:
	host.sim.orbit = {"docked":false, "whole":false, "stern_fan_w":160.0, "gas_kg":60.0}
	plan.present(host)
	check(plan.states["storage"][0] == ProbePlan.LATER, "the stern is not yours before you are joined to it")
	host.sim.orbit["docked"] = true
	plan.present(host)
	for want in [["storage", "tanks"], ["payload", "hauler"], ["ventral", "160 W"], ["drive", "throat"]]:
		plan.choose(want[0])
		check(plan.states[want[0]][0] == ProbePlan.PART and said(plan).contains(want[1]), "%s came back with the stern: %s" % [want[0], said(plan)])
	host.sim.orbit["whole"] = true
	host.sim.works = {"engine":true}
	plan.present(host)
	plan.choose("drive")
	check(plan.states["drive"][0] == ProbePlan.HAVE and plan.states["storage"][0] == ProbePlan.HAVE and said(plan).contains("mended"), "the mended engine works: " + said(plan))
	for id in plan.states:
		check(not String(plan.states[id][1]).contains("lost in the crash") or plan.states[id][0] == ProbePlan.LATER, id + " is not lost and there at once")
	for better in [["engine", "drive"], ["eye", "eye"], ["hold", "storage"]]:
		host.sim.legacy = {"name":"Ada", "better":better[0]}
		plan.present(host)
		for id in plan.states:
			plan.choose(id)
			var text: String = plan.states[id][1] + plan.states[id][2]
			check(not text.contains("crash") and not text.contains("wreck") and not text.contains("Cast ") and not text.contains("ore-02"), "in the new body %s is not the old one's: %s" % [id, text])
		plan.choose(better[1])
		check(plan.states[better[1]][0] == ProbePlan.HAVE and said(plan).contains("better"), "what Ada was built to do better is told: " + said(plan))
	host.sim.legacy = {"name":"Ada", "better":"eye", "first":true}
	plan.present(host)
	check(plan.states["drive"][1].contains("mended"), "back in the old body, the old one is drawn: " + plan.states["drive"][1])
	host.sim.orbit = {}
	host.sim.works = {}
	host.sim.legacy = {}

func restored(host: Node, plan: Control) -> void:
	host.sim = Sim.new()
	plan.forget()
	plan.present(host)
	host.sim.bit = "ore-09"
	plan.forget()
	plan.present(host)
	check(plan.fresh.is_empty() and not said(plan).contains("Before"), "a loaded save announces nothing")
	host.sim = null
	plan.present(host)
	check(plan.states["eye"][0] == ProbePlan.PART, "it can be read with no simulation")

func laid_out(plan: Control) -> void:
	for width in [560.0, 820.0, 1500.0]:
		plan.size = Vector2(width, 700)
		await process_frame
		await process_frame
		var legend := plan.get_node_or_null("SchematicLegend") as Label
		check(legend != null and plan.get_global_rect().grow(1.0).encloses(legend.get_global_rect()) and legend.get_global_rect().end.y <= plan.canvas.get_global_rect().position.y, "schematic legend is readable above the drawing at %d wide" % width)
		for id in plan.picks:
			check(plan.get_global_rect().grow(1.0).encloses(plan.picks[id].get_global_rect()), "%s fits at %d wide" % [id, width])
			check(plan.picks[id].focus_mode == Control.FOCUS_ALL, id+" can be reached by keyboard")
		# What is drawn is also what a click finds.
		for id in ProbePlan.SPOTS:
			check(plan.part_at(plan.spot(id)) == id, "%s is found where it is drawn at %d wide: %s" % [id, width, plan.part_at(plan.spot(id))])
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = plan.spot("reactor")
	plan.on_canvas(click)
	check(plan.selected == "reactor", "a click on the drawing chooses the part")

func in_the_game() -> void:
	var eye: Node = load("res://earned_eye/awakening.tscn").instantiate()
	eye.running = false
	root.add_child(eye)
	await process_frame
	eye.route_optical_power(true)
	eye._refresh()
	var plan: Control = eye.terminal.probe_plan
	eye.terminal.menu.show()
	eye.terminal.show_module("Hardware")
	check(eye.terminal.upgrade_gallery.get_node("Row").is_visible_in_tree() and not plan.is_visible_in_tree(), "Hardware opens on the probe itself")
	eye.terminal.upgrade_gallery.open_details.button_pressed = true
	eye.terminal.refresh_process_view()
	check(plan.is_visible_in_tree() and plan.states.size() == plan.picks.size(), "Mounts and plan opens the drawing")
	check(plan.fresh.is_empty(), "a new game has no news")
	plan.states["eye"][3] = -1
	eye.terminal.show_module("Materials")
	eye.terminal.refresh_process_view()
	check(plan.fresh.has("eye"), "a gain is noticed while another screen is open")
	eye.terminal.hardware_view.forget_news()
	check(plan.fresh.is_empty(), "restoring a checkpoint clears the news")
	eye.queue_free()
	await process_frame
