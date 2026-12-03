extends VBoxContainer
## Player-operated first acquisition. Native planner and inventory remain authoritative.
## The route follower submits one waypoint at a time; only the host advances time.
const TARGET := "awakening-specimen-01"
const LOT := "awakening-lot-01"
const TARGET_POSITION := [4.397281894227165,-1.25866818744088,-0.373935691844637]
const TARGET_ANGLES := [20.0,20.0,20.0]
var host: Node
var state := "idle"
var route: Array = []
var index := 0
var commanded := false
var command_tick := 0
var paused := false
var message := "Restore the optical feed before requesting a local sample."
var status: Label
var action: Button
var pause_button: Button
var research_button: Button
var tool_button: Button

func mount(eye: Node) -> void:
	host = eye
	var heading := Label.new()
	heading.text = "FIX_IT // FIRST RECOVERY"
	add_child(heading)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(status)
	action = Button.new()
	action.pressed.connect(start_or_retry)
	add_child(action)
	pause_button = Button.new()
	pause_button.pressed.connect(toggle_pause)
	add_child(pause_button)
	tool_button = Button.new()
	tool_button.text = "Fit processing tool (native fixture)"
	tool_button.pressed.connect(fit_tool)
	add_child(tool_button)
	research_button = Button.new()
	research_button.text = "Open Research"
	research_button.pressed.connect(func(): host.terminal.show_module("Research"))
	add_child(research_button)
	refresh()

func ready_native() -> bool:
	return host != null and host.ready_for_boot and host.sim != null and host.integrated_awakening and not host.research_demo

func optical_online() -> bool:
	return ready_native() and host.eye_online and host.eligible(host.sim.get_stored_energy_j(),host.sim.get_power_allocations(),host.sim.get_integrity())

func seed_world() -> bool:
	# Called once for a new explicit opening scene, never on a save/load or a
	# player action. Fixed authored position, not the current wrist position.
	return host.sim.add_specimen(TARGET,TARGET_POSITION[0],TARGET_POSITION[1],TARGET_POSITION[2],0.06,LOT,0.42)

func delivered() -> bool:
	if not ready_native():
		return false
	for r in host.sim.get_research_knowledge():
		if r.get("lot") == LOT and r.get("provenance") == "physical intake receipt":
			return true
	return false

func refresh() -> void:
	if action == null:
		return
	var valid := ready_native()
	var done := delivered()
	var online := optical_online()
	action.text = "Acquire local specimen" if state == "idle" else "Retry current native route"
	action.disabled = not valid or not online or done or not state in ["idle","blocked"] or host.sim.get_body_center(TARGET).is_empty()
	pause_button.text = "Resume acquisition" if paused else "Pause after current waypoint"
	pause_button.disabled = not valid or done or state in ["idle","blocked"]
	tool_button.disabled = not valid or not done or not online or host.sim.get_arm_state(0).get("tool_attached",false)
	research_button.disabled = not done
	var location := "Local intake target available (authored crash-site proxy)." if online else "Local target telemetry withheld: optical feed offline."
	if online and not done and host.sim.get_body_center(TARGET).is_empty():
		location = "No registered local intake target."
	if done:
		location = "Physical intake receipt recorded. Open Research to inspect the acquired lot."
	status.text = "%s\n\n%s\nState: %s | %s\n\n%s" % [location,"Deploy / approach / grasp / carry / bank / inspect",state,"paused" if paused else "active" if not state in ["idle","blocked"] and not done else "waiting",message]

func start_or_retry() -> void:
	if not optical_online() or delivered() or not state in ["idle","blocked"] or host.sim.get_body_center(TARGET).is_empty():
		return
	paused = false
	if state == "blocked":
		# Native rejected a route or command. Do not re-register the sample,
		# discard a held object, or invent a new joint state.
		if host.sim.get_held_specimen(0) == TARGET:
			begin_delivery()
		elif resume_state == "approach":
			begin_approach(false)
		else:
			state = "deploy"
	else:
		state = "deploy"
		message = "Acquisition requested; native port arm deployment."
	refresh()

var resume_state := ""
func block(reason: String) -> void:
	resume_state = state
	state = "blocked"
	message = reason
	refresh()

func toggle_pause() -> void:
	paused = not paused
	refresh()

func fit_tool() -> void:
	if delivered() and optical_online():
		message = "Tool attached." if host.sim.attach_tool(0) else "Native tool attachment refused."
	refresh()

func begin_approach(select_target: bool = true) -> void:
	state = "approach"
	if select_target and not host.sim.begin_specimen_acquisition(0,TARGET):
		block("Native acquisition selection refused.")
		resume_state = "deploy"
		return
	var path: Dictionary = host.sim.plan_arm_path(0,TARGET_ANGLES[0],TARGET_ANGLES[1],TARGET_ANGLES[2])
	if not path.get("ok",false):
		block("Native approach planner refused; retry or inspect equipment.")
		return
	route = path.get("waypoints",[])
	index = 0
	commanded = false
	message = "Following native collision-aware approach."

func begin_delivery() -> void:
	state = "delivery"
	var path: Dictionary = host.sim.plan_specimen_delivery(0)
	if not path.get("ok",false):
		block("Native delivery planner refused; specimen remains held.")
		return
	route = path.get("waypoints",[])
	index = 0
	commanded = false
	message = "Carrying specimen to the native intake."

func advance_route() -> void:
	if not ready_native() or state in ["idle","blocked","complete"]:
		return
	if paused or not optical_online():
		command_tick = host.sim.get_tick()
		return
	var arm: Dictionary = host.sim.get_arm_state(0)
	if state == "deploy":
		if arm.get("deploying",false) or arm.get("stowing",false):
			return
		if not arm.get("deployed",false):
			if not host.sim.toggle_arm(0):
				block("Native arm deployment refused.")
			return
		if arm.get("tool_attached",false):
			if not host.sim.detach_tool(0):
				block("Native tool removal refused.")
			return
		begin_approach()
		return
	if index < route.size():
		var waypoint: PackedFloat64Array = route[index]
		if not commanded:
			if not host.sim.set_joint_targets(0,waypoint[0],waypoint[1],waypoint[2]):
				block("Native joint command refused.")
				return
			commanded = true
			command_tick = host.sim.get_tick()
			return
		var angles: PackedFloat64Array = arm["angles"]
		if absf(angles[0]-waypoint[0])+absf(angles[1]-waypoint[1])+absf(angles[2]-waypoint[2]) > 0.001:
			if host.sim.get_tick()-command_tick > 15000000:
				block("Waypoint did not converge; native inventory and arm state preserved.")
			return
		index += 1
		commanded = false
		return
	if state == "approach":
		if not host.sim.grasp_specimen(0,TARGET):
			block("Native grasp refused; no inventory awarded.")
			return
		begin_delivery()
	elif state == "delivery":
		if not host.sim.deliver_specimen(0):
			block("Native intake refused; specimen remains held.")
			return
		state = "complete"
		message = "Sample banked through physical intake. Inspect it in Research."
	refresh()
