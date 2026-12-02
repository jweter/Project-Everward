extends Node3D
## Stationary MAPS demonstration. No campaign state, inventory or physics in GDScript.
const SAMPLE := "preview-specimen"
const LOT := "opaque-preview-lot"
const CHECKPOINT_PATH := "user://maps_research_checkpoint.json"
const CAPTURE_POSE := Vector3(20, 20, 20)
const TICK := 16667
const WAYPOINT_LIMIT := 600

var sim: Object
var arm := 0
var state := "idle"
var links: Array[MeshInstance3D] = []
var sample_mesh: MeshInstance3D
var fixture: Node3D
var fixture_jaw: MeshInstance3D
var fixture_ram: MeshInstance3D
var fixture_sample: MeshInstance3D
var fixture_fragments: Array[MeshInstance3D] = []
var fixture_readout: Label3D
var preview_camera: Camera3D
var closeup := false
const FIXTURE_CENTRE := Vector3(-1.85, -1.6, -1.82)
const JAW_OPEN_Y := 0.22
const JAW_SEATED_Y := 0.08
var status: Label
var buttons: Dictionary = {}
var path: Array = []
var waypoint := 0
var elapsed := 0
var accumulator := 0.0
var messages := ""

func _ready() -> void:
	preview_camera = Camera3D.new()
	add_child(preview_camera)
	_set_camera(false)
	preview_camera.current = true
	var light := DirectionalLight3D.new()
	add_child(light)
	light.rotation_degrees = Vector3(-45, -30, 0)
	light.light_energy = 1.8
	var fill := OmniLight3D.new()
	add_child(fill)
	fill.position = Vector3(-5, 3, -4)
	fill.light_energy = 2.0
	fill.omni_range = 25.0
	var hull := BoxMesh.new()
	hull.size = Vector3(2.2, 2.2, 11.0)
	_mesh(hull, Color(0.25, 0.29, 0.34), Vector3.ZERO)
	for side in [-1.0, 1.0]:
		var chamber := CylinderMesh.new()
		chamber.top_radius = 0.25
		chamber.bottom_radius = 0.25
		chamber.height = 0.45
		_mesh(chamber, Color(0.48, 0.33, 0.16), Vector3(side*1.4422, -1.598, -1.8198))
	for i in range(4):
		var link := CylinderMesh.new()
		link.top_radius = 0.085
		link.bottom_radius = 0.085
		link.height = 1.0
		links.append(_mesh(link, Color(0.65, 0.68, 0.72), Vector3.ZERO))
	var sphere := SphereMesh.new()
	sphere.radius = 0.06
	sphere.height = 0.12
	sample_mesh = _mesh(sphere, Color(0.95, 0.63, 0.18), Vector3.ZERO)
	sample_mesh.scale = Vector3.ONE
	_build_fixture()
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	layer.add_child(panel)
	panel.position = Vector2(12, 12)
	panel.custom_minimum_size = Vector2(350, 0)
	var column := VBoxContainer.new()
	panel.add_child(column)
	var heading := Label.new()
	heading.text = "MAPS | Stationary engineering preview"
	column.add_child(heading)
	status = Label.new()
	status.custom_minimum_size = Vector2(340, 96)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(status)
	_add_button(column, "port", "Reset / port arm", func(): reset_preview(0))
	_add_button(column, "starboard", "Reset / starboard arm", func(): reset_preview(1))
	_add_button(column, "deploy", "Deploy manipulator", deploy)
	_add_button(column, "approach", "Select specimen and approach", approach)
	_add_button(column, "grasp", "Grasp aligned specimen", grasp)
	_add_button(column, "transport", "Transport to intake", transport)
	_add_button(column, "deliver", "Deliver into storage", deliver)
	_add_button(column, "inspect", "What does it look like?", inspect_sample)
	_add_button(column, "seat", "Prepare port tool / secure sample", prepare_crusher)
	_add_button(column, "low", "Set low load (250 N)", func(): set_crusher_load(1))
	_add_button(column, "high", "Set high load (750 N)", func(): set_crusher_load(2))
	_add_button(column, "crush", "Can I crush it?", func(): experiment("crush"))
	_add_button(column, "higher_load", "Can I apply more force?", func(): experiment("higher_load"))
	_add_button(column, "unseat", "Release fixture", release_crusher)
	_add_button(column, "cancel", "Cancel approach / release", cancel)
	_add_button(column, "camera", "Toggle fixture close-up", func(): _set_camera(not closeup))
	_add_button(column, "save", "Save research checkpoint", func(): save_checkpoint())
	_add_button(column, "load", "Load research checkpoint", func(): load_checkpoint())
	reset_preview(0)

func _mesh(mesh: Mesh, color: Color, centre: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.7
	node.material_override = mat
	add_child(node)
	node.position = centre
	return node

func _fixture_box(dim: Vector3, centre: Vector3, tint: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dim
	var part := _mesh(mesh, tint, Vector3.ZERO)
	part.reparent(fixture, false)
	part.position = centre
	return part

func _build_fixture() -> void:
	# Diagnostic geometry, not the accepted DSRP-01 production asset.
	fixture = Node3D.new()
	add_child(fixture)
	fixture.position = FIXTURE_CENTRE
	var steel := Color(0.30, 0.35, 0.40)
	var bronze := Color(0.60, 0.40, 0.19)
	_fixture_box(Vector3(0.50, 0.06, 0.38), Vector3(0, -0.10, 0), steel)
	for x in [-0.20, 0.20]:
		_fixture_box(Vector3(0.05, 0.40, 0.05), Vector3(x, 0.12, -0.12), steel)
	_fixture_box(Vector3(0.50, 0.06, 0.10), Vector3(0, 0.35, -0.12), steel)
	_fixture_box(Vector3(0.20, 0.02, 0.20), Vector3(0, -0.07, 0), bronze)
	fixture_jaw = _fixture_box(Vector3(0.19, 0.04, 0.19), Vector3(0, JAW_OPEN_Y, 0), bronze)
	fixture_ram = _fixture_box(Vector3(0.09, 0.06, 0.09), Vector3(0, 0.29, 0), steel)
	var specimen := SphereMesh.new()
	specimen.radius = 0.06
	specimen.height = 0.12
	fixture_sample = _mesh(specimen, Color(0.95, 0.63, 0.18), Vector3.ZERO)
	fixture_sample.reparent(fixture, false)
	fixture_sample.visible = false
	for i in range(4):
		var fragment := _fixture_box(Vector3(0.036, 0.027, 0.035), Vector3(-0.045 + 0.03 * i, -0.045, 0.02 * (-1 if i % 2 else 1)), Color(0.95, 0.63, 0.18))
		fragment.rotation_degrees = Vector3(11 * i, 33 * i, 19 * i)
		fragment.visible = false
		fixture_fragments.append(fragment)
	fixture_readout = Label3D.new()
	fixture.add_child(fixture_readout)
	fixture_readout.position = Vector3(0, 0.46, 0)
	fixture_readout.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	fixture_readout.font_size = 42
	fixture_readout.pixel_size = 0.0018
	fixture_readout.modulate = Color(0.85, 0.93, 1.0)

func _set_camera(near_fixture: bool) -> void:
	closeup = near_fixture
	if closeup:
		preview_camera.position = FIXTURE_CENTRE + Vector3(-1.12, 0.68, 0.86)
		preview_camera.look_at(FIXTURE_CENTRE + Vector3(0.25, 0.10, 0))
		preview_camera.fov = 48.0
	else:
		preview_camera.position = Vector3(8, 5, 8)
		preview_camera.look_at(Vector3(0, -0.5, -1.0))
		preview_camera.fov = 75.0

func _draw_fixture() -> void:
	# Only native state decides whether a lot or load exists. The specimen
	# representation in the tray is not a second physical body or inventory.
	var seated: bool = sim.is_preview_crusher_seated()
	var travel: float = sim.get_preview_crusher_travel_m()
	var force: float = sim.get_preview_crusher_force_n()
	var intact: bool = sim.get_inventory_kg(LOT) > 0.0
	var fractured: bool = sim.get_inventory_kg(LOT + "-F") > 0.0
	fixture_jaw.position.y = JAW_SEATED_Y if seated else JAW_OPEN_Y
	# Spring compression moves the ram, not through the intact specimen.
	fixture_ram.position.y = 0.29 - travel
	fixture_sample.visible = intact
	for fragment in fixture_fragments:
		fragment.visible = fractured
	fixture_readout.text = "%.0f N | %.0f mm" % [force, travel * 1000.0] if seated else ("FRAGMENTS" if fractured else ("INTAKE READY" if intact else "EMPTY"))

func _add_button(parent: VBoxContainer, key: String, title: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = title
	b.pressed.connect(cb)
	parent.add_child(b)
	buttons[key] = b

func _point(p: PackedFloat64Array) -> Vector3:
	return Vector3(p[1], p[2], -p[0])

func reset_preview(which: int) -> void:
	path.clear()
	accumulator = 0.0
	_set_camera(false)
	arm = which
	state = "error"
	if not ClassDB.class_exists("EverwardSim"):
		_report("Native extension is missing.")
		return
	# Author a deterministic reachable fixture in a separate simulation.
	# The collecting rig remains stowed and never authors its own target.
	var reference: Object = ClassDB.instantiate("EverwardSim")
	if not reference.toggle_arm(arm) or not reference.advance_ticks(5000000) or not reference.set_joint_targets(arm, 20.0, 20.0, 20.0) or not reference.advance_ticks(10000000):
		_report("Fixture could not be prepared.")
		return
	var target: PackedFloat64Array = reference.get_arm_points(arm)[2]
	sim = ClassDB.instantiate("EverwardSim")
	if not sim.setup_specimen_research_preview(target[0], target[1], target[2]):
		_report("Native specimen registration failed.")
		return
	state = "idle"
	_report("Deploy the selected arm. Specimen is already registered in the world.")
	_draw()

func _report(message: String) -> void:
	messages = message
	var mass: float = sim.get_inventory_kg(LOT) if sim != null else 0.0
	var fragments: float = sim.get_inventory_kg(LOT + "-F") if sim != null else 0.0
	var force: float = sim.get_preview_crusher_force_n() if sim != null else 0.0
	status.text = "%s | %s\n%s\nIntact: %.2f kg | Fragments: %.2f kg | Load: %.0f N" % ["PORT" if arm == 0 else "STARBOARD", state.to_upper(), message, mass, fragments, force]
	for key in buttons:
		buttons[key].disabled = not (
			key in ["port", "starboard", "camera", "load"] or
			(key == "save" and state == "delivered" and not sim.is_preview_crusher_seated()) or
			(key == "deploy" and state == "idle") or
			(key == "approach" and state == "deployed") or
			(key == "grasp" and state == "aligned") or
			(key == "transport" and state == "held") or
			(key == "deliver" and state == "at_intake") or
			(key in ["inspect", "crush", "higher_load"] and state == "delivered" and _question_ready(key)) or
			(key == "seat" and state == "delivered" and mass > 0.0 and not sim.is_preview_crusher_seated()) or
			(key in ["low", "high", "unseat"] and state == "delivered" and sim.is_preview_crusher_seated()) or
			(key == "cancel" and state in ["approaching", "aligned", "held", "transporting", "at_intake", "blocked"])
		)
	if sim != null:
		_draw()

func save_checkpoint(file_path: String = CHECKPOINT_PATH) -> bool:
	if sim == null:
		return false
	var payload: String = sim.save_research_checkpoint()
	if payload.is_empty():
		_report("Save refused: deliver and release the specimen first.")
		return false
	var temporary := file_path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		_report("Checkpoint write could not start.")
		return false
	file.store_string(payload)
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK or DirAccess.rename_absolute(temporary, file_path) != OK:
		_report("Checkpoint write failed; previous save retained.")
		return false
	_report("Research checkpoint saved.")
	return true

func load_checkpoint(file_path: String = CHECKPOINT_PATH) -> bool:
	if not FileAccess.file_exists(file_path):
		_report("No research checkpoint found.")
		return false
	var candidate: Object = ClassDB.instantiate("EverwardSim")
	if not candidate.load_research_checkpoint(FileAccess.get_file_as_string(file_path)):
		_report("Checkpoint invalid; current session retained.")
		return false
	sim = candidate
	path.clear()
	accumulator = 0.0
	state = "delivered"
	_set_camera(true)
	_report("Research checkpoint restored.")
	return true

func deploy() -> void:
	if state != "idle" or not sim.toggle_arm(arm):
		return
	state = "deploying"
	_report("Deploying under native control.")

func approach() -> void:
	if state != "deployed":
		return
	if not sim.begin_specimen_acquisition(arm, SAMPLE):
		_report("Native acquisition refused.")
		return
	_start_path(sim.plan_arm_path(arm, CAPTURE_POSE.x, CAPTURE_POSE.y, CAPTURE_POSE.z), "approaching")

func grasp() -> void:
	if state != "aligned":
		return
	if sim.grasp_specimen(arm, SAMPLE):
		state = "held"
		_report("Specimen captured. Storage unchanged.")
	else:
		_report("Native grasp refused.")

func transport() -> void:
	if state == "held":
		_start_path(sim.plan_specimen_delivery(arm), "transporting")

func deliver() -> void:
	if state != "at_intake":
		return
	if sim.deliver_specimen(arm):
		state = "delivered"
		_set_camera(true)
		_report("Intake accepted the physical specimen.")
		_draw()
	else:
		_report("Native intake refused delivery.")

func _question_ready(id: String) -> bool:
	if sim == null:
		return false
	for question in sim.get_research_questions(LOT):
		if question["id"] == id:
			return question["state"] == "ready"
	return false

func prepare_crusher() -> void:
	if state != "delivered":
		return
	if not sim.get_arm_state(0)["deployed"]:
		if not sim.toggle_arm(0):
			_report("Port deployment refused.")
			return
		state = "crusher_deploying"
		_report("Deploying port tool for the diagnostic crusher.")
		return
	_seat_crusher()

func _seat_crusher() -> void:
	state = "delivered"
	if not sim.get_arm_state(0)["tool_attached"] and not sim.attach_tool(0):
		_report("Port tool attachment refused.")
		return
	_report("Sample restrained in diagnostic intake fixture." if sim.seat_preview_crusher() else "Restraint refused.")

func set_crusher_load(step_index: int) -> void:
	if state == "delivered":
		_report("Calibrated spring detent selected." if sim.set_preview_crusher_load(step_index) else "Load selection refused.")

func release_crusher() -> void:
	if state == "delivered":
		_report("Fixture released." if sim.release_preview_crusher() else "Release refused.")

func experiment(id: String) -> void:
	if state != "delivered":
		return
	var result: Dictionary = sim.run_research_question(LOT, id)
	if result.get("accepted", false):
		var observation: Dictionary = result["observation"]
		_report("%s | %.0f J" % [observation["detail"], observation["energy_j"]])
	else:
		_report(str(result.get("refusal", "Experiment refused.")))

func inspect_sample() -> void:
	if state != "delivered":
		return
	var result: Dictionary = sim.run_research_question(LOT, "inspect")
	if result.get("accepted", false):
		var observation: Dictionary = result["observation"]
		_report("%s | %.0f J. Secure the sample to test fracture." % [observation["detail"], observation["energy_j"]])
	else:
		_report(str(result.get("refusal", "Inspection refused.")))

func cancel() -> void:
	if state not in ["approaching", "aligned", "held", "transporting", "at_intake", "blocked"]:
		return
	path.clear()
	var a: PackedFloat64Array = sim.get_arm_state(arm)["angles"]
	sim.set_joint_targets(arm, a[0], a[1], a[2])
	if sim.get_held_specimen(arm) != "":
		sim.release_specimen(arm)
	else:
		sim.cancel_specimen_acquisition(arm)
	state = "cancelled"
	_report("Cancelled; specimen stays in world. Reset preview to retry.")

func _start_path(result: Dictionary, phase: String) -> void:
	if not result.get("ok", false):
		state = "blocked"
		_report("Native planner found no safe path. Cancel or reset.")
		return
	path = result["waypoints"]
	waypoint = 0
	elapsed = 0
	state = phase
	if path.is_empty():
		_finish_path()
		return
	if not _command():
		state = "blocked"
		path.clear()
	_report("Following native joint waypoints." if state != "blocked" else "Native joint command refused.")

func _command() -> bool:
	var a: PackedFloat64Array = path[waypoint]
	return sim.set_joint_targets(arm, a[0], a[1], a[2])

func _finish_path() -> void:
	path.clear()
	state = "aligned" if state == "approaching" else "at_intake"
	_report("Aligned. Confirm grasp." if state == "aligned" else "At intake. Confirm delivery.")

func step() -> void:
	if sim == null or state in ["error", "cancelled"]:
		return
	if state == "delivered":
		_draw_fixture()
		return
	if not sim.advance_ticks(TICK):
		state = "blocked"
		path.clear()
		_report("Native step failed.")
		return
	if state == "crusher_deploying" and sim.get_arm_state(0)["deployed"]:
		_seat_crusher()
	if state == "deploying" and sim.get_arm_state(arm)["deployed"]:
		state = "deployed"
		_report("Arm deployed. Select the specimen.")
	if state == "transporting" and sim.get_held_specimen(arm) != SAMPLE:
		state = "blocked"
		path.clear()
		_report("Native transport lost its grasp. Cancel or reset.")
	if not path.is_empty():
		var a: PackedFloat64Array = sim.get_arm_state(arm)["angles"]
		var target: PackedFloat64Array = path[waypoint]
		elapsed += 1
		if abs(a[0]-target[0])+abs(a[1]-target[1])+abs(a[2]-target[2]) < 0.001:
			waypoint += 1
			elapsed = 0
			if waypoint == path.size():
				_finish_path()
			elif not _command():
				state = "blocked"
				path.clear()
				_report("Native waypoint refused.")
		elif elapsed >= WAYPOINT_LIMIT:
			state = "blocked"
			path.clear()
			_report("Waypoint blocked or timed out. Cancel or reset.")
	_draw()

func _process(delta: float) -> void:
	accumulator += minf(delta, 0.1)
	while accumulator >= 1.0 / 60.0:
		accumulator -= 1.0 / 60.0
		step()

func _draw() -> void:
	if sim == null:
		return
	for side in [0, 1]:
		var points: Array = sim.get_arm_points(side)
		var arm_state: Dictionary = sim.get_arm_state(side)
		for i in range(2):
			var link := links[side * 2 + i]
			link.visible = arm_state["deployment_fraction"] > 0.0
			var a := _point(points[i])
			var b := _point(points[i+1])
			var direction := b-a
			if direction.length() > 0.0001:
				var up := direction.normalized()
				var right := up.cross(Vector3.FORWARD)
				if right.length() < 0.001:
					right = up.cross(Vector3.RIGHT)
				right = right.normalized()
				var forward := right.cross(up).normalized()
				link.transform = Transform3D(Basis(right, up*direction.length(), forward), (a+b)*0.5)
	_draw_fixture()
	var p: PackedFloat64Array = sim.get_body_center(SAMPLE)
	sample_mesh.visible = p.size() == 3
	if sample_mesh.visible:
		sample_mesh.position = _point(p)
