extends VBoxContainer
const Plain = preload("res://earned_eye/plain_words.gd")
## Read-only, camera-gated model of the logical fixture, not a physical camera
## installed on the probe. Never submits commands or advances simulation time.
const TestBench = preload("res://earned_eye/test_bench.gd")
const Reports = preload("res://earned_eye/lab_reports.gd")
const SampleLook = preload("res://earned_eye/sample_look.gd")
var bench: TestBench
var feed: SubViewport
var screen: TextureRect
var status: Label
var compact_header: Label
var compact_layout:=false
var metrology_head: Node3D
var gas_gauge: Node3D
var gas_needle: Node3D
var solid: MeshInstance3D
var liquid: MeshInstance3D
var circular_pool: CylinderMesh
var rectangular_pool: BoxMesh
var heater: Node3D
var forming_head: Node3D
var separation_channel: Node3D
var blank: MeshInstance3D
var round_mold: MeshInstance3D
var cast_mold: Node3D
var residue_tray: MeshInstance3D
var residue: MeshInstance3D
var display_state: Dictionary = {}
var process_rig: Node3D
var cell_rig: Node3D
## The rock on show: rough, cast smooth, and molten. All dressed as one lot.
var rough_rock: ShaderMaterial
var smooth_rock: ShaderMaterial
var molten_rock: ShaderMaterial
var dressed := "?"
var specimen_rig: Node3D
var specimen_sphere: MeshInstance3D
var fraction_bins: Node3D
var fraction_bars: Array[MeshInstance3D]=[]
var coupon_plates: Array[MeshInstance3D]=[]
var diameter_gauge: Node3D
var bench_top: MeshInstance3D
var mold_front: MeshInstance3D
var volume_gauge: Node3D
var cell_layers: Node3D
var cell_contacts: Node3D
var cell_case: Node3D
var cell_mount: Node3D
var fixture_camera: Camera3D
const PROCESS_FOV:=34.0
const CELL_FOV:=24.0
const GAUGE_START:=120.0
const GAUGE_SWEEP:=240.0
var inspect_bar: HBoxContainer
var inspect_buttons: Array[Button]=[]
var inspect_yaw:=0.0
var inspect_zoom:=0.0
var inspect_key:=""

func mount() -> void:
	var title := Label.new()
	title.text = "Observe the instruments"
	title.add_theme_font_size_override("font_size", 20)
	add_child(title)
	compact_header=Label.new()
	compact_header.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	add_child(compact_header)
	compact_header.hide()
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(status)
	inspect_bar=HBoxContainer.new()
	add_child(inspect_bar)
	for label in ["Rotate left","Rotate right","Zoom in","Zoom out","Reset view"]:
		var button:=Button.new()
		button.text=label
		button.pressed.connect(inspect_command.bind(label))
		inspect_bar.add_child(button)
		inspect_buttons.append(button)
	inspect_bar.hide()
	feed = SubViewport.new()
	feed.name = "FixtureModelViewport"
	feed.size = Vector2i(960, 540)
	feed.msaa_3d = Viewport.MSAA_4X
	feed.own_world_3d = true
	feed.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(feed)
	screen = TextureRect.new()
	screen.texture = feed.get_texture()
	screen.gui_input.connect(inspect_mouse)
	screen.tooltip_text = "Drag to turn the model. Mouse wheel to zoom."
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	screen.size_flags_vertical = Control.SIZE_EXPAND_FILL
	screen.custom_minimum_size = Vector2(0, 150)
	screen.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(screen)
	# The picture is as wide as its place, so no black bars stand beside it.
	screen.resized.connect(func():
		if screen.size.x > 32.0 and screen.size.y > 32.0:
			var tall := clampi(int(screen.size.y * 1.5), 300, 1080)
			feed.size = Vector2i(int(tall * clampf(screen.size.x / screen.size.y, 1.2, 4.0)), tall))
	var footer := Label.new()
	footer.theme_type_variation = "MutedLabel"
	footer.text = "Drawn from the readings, not a camera picture. Each rock has a look of its own, but a look proves nothing: only the readings do. Close or switch tabs to continue unattended; results are banked in Research."
	footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(footer)
	_build_fixture()
	clear_view("Optical feed offline.")

func material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	return m

func box(parent: Node, pos: Vector3, dimensions: Vector3, mat: Material) -> MeshInstance3D:
	return part(parent,SampleLook.block(dimensions),pos,mat)

func part(parent: Node, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = mat
	parent.add_child(item)
	item.position = pos
	return item

func _build_fixture() -> void:
	var stage := Node3D.new()
	feed.add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = SampleLook.studio()
	stage.add_child(env)
	var camera := Camera3D.new()
	fixture_camera=camera
	stage.add_child(camera)
	camera.position = Vector3(2.7,2.4,3.8)
	camera.look_at(Vector3(0,0.45,0))
	camera.fov = PROCESS_FOV
	camera.current = true
	var key := DirectionalLight3D.new()
	stage.add_child(key)
	key.rotation_degrees = Vector3(-55,-35,0)
	key.light_energy = 1.7
	key.light_color = Color(1.0,0.965,0.91)
	key.light_angular_distance = 2.0
	key.shadow_enabled = true
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 9.0
	var fill:=DirectionalLight3D.new()
	stage.add_child(fill)
	fill.rotation_degrees=Vector3(-28,125,0)
	fill.light_energy=0.35
	fill.light_color=Color(0.80,0.90,1.0)
	var steel := SampleLook.worn(Color(0.52,0.54,0.56),0.90,0.36)
	var refractory := SampleLook.worn(Color(0.42,0.38,0.32),0.0,0.90,false)
	rough_rock = SampleLook.material_of("")
	smooth_rock = SampleLook.material_of("")
	smooth_rock.set_shader_parameter("smooth_cut",1.0)
	molten_rock = SampleLook.material_of("")
	molten_rock.set_shader_parameter("melted",1.0)
	var copper:=SampleLook.worn(Color(0.78,0.43,0.26),0.92,0.34)
	var dark:=SampleLook.worn(Color(0.075,0.085,0.095),0.25,0.55,false)
	# A bench top to stand on, so nothing floats in the dark.
	var top_look:=SampleLook.worn(Color(0.085,0.09,0.095),0.15,0.42,false)
	top_look.normal_scale=0.10
	top_look.uv1_scale=Vector3.ONE*2.4
	bench_top=box(stage,Vector3.ZERO,Vector3(24.0,0.10,24.0),top_look)
	specimen_rig=Node3D.new()
	stage.add_child(specimen_rig)
	specimen_sphere=part(specimen_rig,SampleLook.mesh_of("",3),Vector3(0,0.72,0),rough_rock)
	# Schematic equal-sized bins; colored bars encode mass share, not particle geometry.
	fraction_bins=Node3D.new()
	specimen_rig.add_child(fraction_bins)
	for i in range(2):
		var x: float=-0.67+1.34*i
		box(fraction_bins,Vector3(x,0.0,0),Vector3(1.2,0.12,1.1),steel)
		for side in [-1,1]:
			box(fraction_bins,Vector3(x+0.56*side,0.30,0),Vector3(0.08,0.6,1.1),steel)
			box(fraction_bins,Vector3(x,0.30,0.51*side),Vector3(1.04,0.6,0.08),steel)
		var color:=Color(0.20,0.76,0.78) if i==0 else Color(0.72,0.53,0.30)
		fraction_bars.append(box(fraction_bins,Vector3(x,0.30,0),Vector3(0.97,0.48,0.92),material(color,0.0,0.85)))
		coupon_plates.append(box(fraction_bins,Vector3(x,0.14,0),Vector3(0.82,0.16,0.70),material(color,0.35,0.5)))
		coupon_plates[i].hide()
	fraction_bins.hide()
	# Dimension markers are a schematic overlay on the normalized proxy.
	var gauge_mat:=material(Color(0.20,0.76,0.78),0.0,0.6)
	diameter_gauge=Node3D.new()
	specimen_rig.add_child(diameter_gauge)
	diameter_gauge.position.z=0.86
	box(diameter_gauge,Vector3(0,-0.12,0),Vector3(1.44,0.025,0.035),gauge_mat)
	for i in range(11):
		var h:=0.15 if i in [0,5,10] else 0.07
		box(diameter_gauge,Vector3(-0.72+0.144*i,-0.12+h*0.5,0),Vector3(0.022,h,0.035),gauge_mat)
	volume_gauge=Node3D.new()
	specimen_rig.add_child(volume_gauge)
	# A transparent wire envelope is an illustrative metrology reference,
	# not a measurement of true bounding dimensions.
	for x in [-0.74,0.74]:
		for z in [-0.74,0.74]:
			box(volume_gauge,Vector3(x,0.72,z),Vector3(0.018,1.48,0.018),gauge_mat)
	for y in [-0.02,1.46]:
		for x in [-0.74,0.74]:
			box(volume_gauge,Vector3(x,y,0),Vector3(0.018,0.018,1.48),gauge_mat)
		for z in [-0.74,0.74]:
			box(volume_gauge,Vector3(0,y,z),Vector3(1.48,0.018,0.018),gauge_mat)
	cell_rig=Node3D.new()
	stage.add_child(cell_rig)
	build_cell_rig(steel,dark)
	bench=TestBench.new()
	stage.add_child(bench)
	bench.mount()
	bench.hide()
	process_rig=Node3D.new()
	stage.add_child(process_rig)
	stage=process_rig
	box(stage,Vector3(0,-0.12,0),Vector3(2.8,0.24,2.0),steel)
	for x in [-1.15,1.15]:
		box(stage,Vector3(x,0.57,-0.65),Vector3(0.15,1.35,0.18),steel)
	box(stage,Vector3(0,1.25,-0.65),Vector3(2.45,0.16,0.18),steel)
	box(stage,Vector3(0,0.17,0),Vector3(1.55,0.28,1.3),refractory)
	# Open-top proxy molds: geometry is presentational, never collision authority.
	round_mold = part(stage,SampleLook.pot(0.525,0.62,0.30,0.435,0.68),Vector3.ZERO,refractory)
	cast_mold = Node3D.new()
	stage.add_child(cast_mold)
	box(cast_mold,Vector3(0,0.37,0),Vector3(1.35,0.14,0.9),steel)
	for x in [-0.61,0.61]:
		box(cast_mold,Vector3(x,0.53,0),Vector3(0.12,0.32,0.9),steel)
	box(cast_mold,Vector3(0,0.53,-0.395),Vector3(1.35,0.32,0.11),steel)
	mold_front=box(cast_mold,Vector3(0,0.53,0.395),Vector3(1.35,0.32,0.11),steel)
	solid = part(stage,SampleLook.mesh_of("",3),Vector3(0,0.70,0),rough_rock)
	solid.rotation_degrees = Vector3(13,21,19)
	var pool := CylinderMesh.new()
	pool.top_radius = 0.52
	pool.bottom_radius = 0.52
	pool.height = 0.20
	circular_pool=pool
	rectangular_pool=BoxMesh.new()
	rectangular_pool.size=Vector3(1.10,0.20,0.68)
	liquid = part(stage,pool,Vector3(0,0.48,0),molten_rock)
	# Distinct logical fixtures. Heater rails and feed lines are schematic,
	# not evidence of particular installed technology or temperatures.
	heater=Node3D.new()
	stage.add_child(heater)
	for x in [-0.87,0.87]:
		box(heater,Vector3(x,0.35,0),Vector3(0.10,0.19,1.34),copper)
		for z in [-0.50,0.0,0.50]:
			box(heater,Vector3(x,0.34,z),Vector3(0.16,0.26,0.09),refractory)
	box(heater,Vector3(0,0.35,-0.74),Vector3(1.75,0.10,0.10),copper)
	forming_head=Node3D.new()
	stage.add_child(forming_head)
	box(forming_head,Vector3(0,1.14,-0.50),Vector3(0.48,0.23,0.40),dark)
	box(forming_head,Vector3(0,1.23,-0.29),Vector3(0.30,0.16,0.75),steel)
	var ram:=CylinderMesh.new()
	ram.top_radius=0.10
	ram.bottom_radius=0.10
	ram.height=0.42
	part(forming_head,ram,Vector3(0,1.02,0),steel)
	box(forming_head,Vector3(0,0.84,0),Vector3(0.75,0.12,0.54),steel)
	separation_channel=Node3D.new()
	stage.add_child(separation_channel)
	box(separation_channel,Vector3(0.69,0.38,0.34),Vector3(0.43,0.09,0.20),steel)
	for z in [0.22,0.46]:
		box(separation_channel,Vector3(0.69,0.45,z),Vector3(0.43,0.12,0.04),steel)
	blank = box(stage,Vector3(0,0.55,0),Vector3(1.1,0.22,0.68),smooth_rock)
	residue_tray = box(stage,Vector3(0.94,0.16,0.55),Vector3(0.60,0.12,0.68),steel)
	residue = box(stage,Vector3(0.94,0.29,0.55),Vector3(0.48,0.14,0.54),refractory)
	metrology_head = Node3D.new()
	stage.add_child(metrology_head)
	for x in [-0.55,0.55]:
		box(metrology_head,Vector3(x,0.6,-0.12),Vector3(0.1,0.7,0.16),steel)
	box(metrology_head,Vector3(0,0.98,-0.12),Vector3(1.2,0.14,0.22),steel)
	box(metrology_head,Vector3(0,0.85,0),Vector3(0.22,0.14,0.22),refractory)
	metrology_head.hide()
	# Sealed-fixture gas gauge: the needle sweeps from empty to all of the gas
	# this specimen holds. A reading of the job, not a pressure model.
	gas_gauge=Node3D.new()
	stage.add_child(gas_gauge)
	gas_gauge.position=Vector3(0,1.62,-0.55)
	var face:=CylinderMesh.new()
	face.top_radius=0.34
	face.bottom_radius=0.34
	face.height=0.05
	part(gas_gauge,face,Vector3.ZERO,material(Color(0.86,0.87,0.84),0.0,0.7)).rotation_degrees.x=90
	for i in range(11):
		var tick:=Node3D.new()
		gas_gauge.add_child(tick)
		tick.rotation_degrees.z=GAUGE_START-GAUGE_SWEEP*i/10.0
		box(tick,Vector3(0,0.28,0.035),Vector3(0.018 if i%5 else 0.032,0.07,0.01),dark)
	gas_needle=Node3D.new()
	gas_gauge.add_child(gas_needle)
	box(gas_needle,Vector3(0,0.11,0.05),Vector3(0.026,0.26,0.012),material(Color(0.80,0.22,0.12),0.0,0.6))
	gas_gauge.hide()

# Schematic role colors and dimensions, not inferred chemistry or hardware.
func build_cell_rig(steel: Material, dark: Material) -> void:
	cell_layers=Node3D.new()
	cell_rig.add_child(cell_layers)
	box(cell_layers,Vector3(0,0.10,0),Vector3(1.7,0.20,1.1),steel)
	var colors: Array[Color]=[Color(0.65,0.30,0.18),Color(0.24,0.43,0.68),Color(0.27,0.57,0.43),Color(0.72,0.72,0.68)]
	for i in range(4):
		var role: int=[0,3,2,1][i]
		box(cell_layers,Vector3(0,0.36+0.22*i,0),Vector3(1.35,0.12,0.84),material(colors[role],0.1,0.65))
	cell_contacts=Node3D.new()
	cell_layers.add_child(cell_contacts)
	var terminal_mat:=material(Color(0.65,0.54,0.28),0.5,0.4)
	# Contacts meet opposite electrode plates, not separator/electrolyte.
	for side in [-1,1]:
		var contact_y: float=0.36 if side==-1 else 1.02
		box(cell_contacts,Vector3(side*0.88,0.24,0),Vector3(0.24,0.22,0.34),terminal_mat)
		box(cell_contacts,Vector3(side*0.98,(0.24+contact_y)*0.5,0),Vector3(0.12,contact_y-0.24+0.12,0.13),dark)
		box(cell_contacts,Vector3(side*0.83,contact_y,0),Vector3(0.36,0.08,0.15),terminal_mat)
		box(cell_contacts,Vector3(side*0.71,contact_y,0),Vector3(0.10,0.12,0.22),terminal_mat)
	cell_case=Node3D.new()
	cell_rig.add_child(cell_case)
	box(cell_case,Vector3(0,0.47,0),Vector3(1.75,0.85,1.16),dark)
	box(cell_case,Vector3(0,0.92,0),Vector3(1.82,0.12,1.22),steel)
	for x in [-0.67,0.67]:
		box(cell_case,Vector3(x,1.04,0),Vector3(0.23,0.14,0.32),terminal_mat)
		box(cell_case,Vector3(x,0.48,0.59),Vector3(0.10,0.72,0.05),steel)
		for z in [-0.44,0.44]:
			var bolt:=CylinderMesh.new()
			bolt.top_radius=0.045
			bolt.bottom_radius=0.045
			bolt.height=0.035
			bolt.radial_segments=6
			part(cell_case,bolt,Vector3(x,0.994,z),dark)
	# Insulating terminal collars are illustrative, not claimed materials.
	for x in [-0.67,0.67]:
		box(cell_case,Vector3(x,0.99,0),Vector3(0.30,0.05,0.40),dark)
	cell_mount=Node3D.new()
	cell_case.add_child(cell_mount)
	box(cell_mount,Vector3(0,-0.02,0),Vector3(2.15,0.14,1.44),steel)
	for x in [-0.98,0.98]:
		box(cell_mount,Vector3(x,0.11,0),Vector3(0.16,0.20,1.25),steel)

## Gives the rock on show the colour, grain and shape of the lot it is.
func dress(lot: String) -> void:
	if dressed==lot:
		return
	dressed=lot
	for surface in [rough_rock,smooth_rock,molten_rock]:
		SampleLook.dress(surface,lot)
	specimen_sphere.mesh=SampleLook.mesh_of(lot,3)
	specimen_sphere.scale=SampleLook.size_of(lot,0.72)
	# It lies on the bench top beside its ruler, whatever its shape.
	specimen_sphere.position.y=SPECIMEN_TOP-SampleLook.lowest(specimen_sphere.mesh)*specimen_sphere.scale.y
	solid.mesh=SampleLook.mesh_of(lot,3)
	solid_size=SampleLook.size_of(lot,0.40)

## The rough rock's own size; the tests scale it down as it melts.
var solid_size := Vector3.ONE*0.4

## A specimen on show turns slowly, so its crystals catch the light.
const TURN_DEG_S := 9.0
const SPECIMEN_TOP := -0.135
func _process(delta: float) -> void:
	if specimen_sphere!=null and feed.render_target_update_mode!=SubViewport.UPDATE_DISABLED and specimen_sphere.is_visible_in_tree():
		specimen_sphere.rotate_y(deg_to_rad(TURN_DEG_S)*delta)

const ZOOM_IN := -16.0
const ZOOM_OUT := 16.0
var inspect_tilt := 0.0

## Drag turns the model, the wheel zooms. The buttons do the same in steps.
func inspect_mouse(event: InputEvent) -> void:
	if not inspect_bar.is_visible_in_tree() or display_state.is_empty():
		return
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		inspect_yaw=wrapf(inspect_yaw-event.relative.x*0.4,-180.0,180.0)
		inspect_tilt=clampf(inspect_tilt+event.relative.y*0.3,-25.0,40.0)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		inspect_zoom=clampf(inspect_zoom+(-2.0 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 2.0),ZOOM_IN,ZOOM_OUT)
	else:
		return
	apply_inspection()
	screen.accept_event()

# Camera-only controls; no simulation API is called here.
func inspect_command(command: String) -> void:
	if not inspect_bar.is_visible_in_tree() or not (cell_rig.visible or process_rig.visible or specimen_rig.visible) or display_state.is_empty():
		return
	match command:
		"Rotate left": inspect_yaw=wrapf(inspect_yaw-30.0,-180.0,180.0)
		"Rotate right": inspect_yaw=wrapf(inspect_yaw+30.0,-180.0,180.0)
		"Zoom in": inspect_zoom=maxf(ZOOM_IN,inspect_zoom-4.0)
		"Zoom out": inspect_zoom=minf(ZOOM_OUT,inspect_zoom+4.0)
		"Reset view":
			inspect_yaw=0.0
			inspect_tilt=0.0
			inspect_zoom=0.0
		_: return
	apply_inspection()

func inside_frame(node: Node3D, safe: Rect2) -> bool:
	if not node.is_visible_in_tree():
		return true
	if node is MeshInstance3D:
		for i in range(8):
			var point: Vector3=node.to_global(node.mesh.get_aabb().get_endpoint(i))
			if fixture_camera.is_position_behind(point) or not safe.has_point(fixture_camera.unproject_position(point)):
				return false
	for child in node.get_children():
		if child is Node3D and not inside_frame(child,safe):
			return false
	return true

func apply_inspection() -> void:
	var is_cell:=cell_rig.visible
	var installed: bool=is_cell and display_state.get("module_installed",false)
	var target_y: float=0.52 if bench.visible else (0.32 if fraction_bins.visible else 0.72 if volume_gauge.visible else 0.42) if specimen_rig.visible else ((0.38 if installed else 0.52) if is_cell else 0.45)
	var base_fov: float=(34.0 if fraction_bins.visible else 24.0) if specimen_rig.visible else ((28.5 if installed else CELL_FOV) if is_cell else PROCESS_FOV)
	var arm:=Vector3(2.7,2.4,3.8)
	arm=arm.rotated(arm.cross(Vector3.UP).normalized(),deg_to_rad(inspect_tilt))
	fixture_camera.position=arm.rotated(Vector3.UP,deg_to_rad(inspect_yaw))
	fixture_camera.look_at(Vector3(0,target_y,0))
	fixture_camera.fov=base_fov
	# The bench top meets the foot of whatever stands on it.
	bench_top.position.y=-0.055+(-0.12 if bench.visible else ((-0.06 if fraction_bins.visible else SPECIMEN_TOP) if specimen_rig.visible else ((-0.09 if installed else 0.0) if is_cell else -0.24)))
	var size:=Vector2(feed.size)
	var safe:=Rect2(size*0.04,size*0.92)
	# Widen only if necessary to keep every visible mesh envelope inside.
	var rig: Node3D=specimen_rig if specimen_rig.visible else (cell_rig if is_cell else bench if bench.visible else process_rig)
	while not inside_frame(rig,safe) and fixture_camera.fov<55.0:
		fixture_camera.fov+=0.5
	# Zoom starts from the view that shows everything, so each step can be seen.
	fixture_camera.fov=clampf(fixture_camera.fov+inspect_zoom,6.0,60.0)

func begin_inspection(next_key: String) -> void:
	if inspect_key!=next_key:
		inspect_yaw=0.0
		inspect_zoom=0.0
	inspect_key=next_key
	inspect_bar.show()
	apply_inspection()

## One finished test: the fixture as it stood, and what it told.
func present_test(record: Dictionary, row: Dictionary) -> void:
	var test:=String(row.get("test",""))
	if not bench.has_picture(test):
		clear_view("%s is finished. Its report is in Materials."%Reports.report(record,row)["title"])
		return
	set_compact_layout(false)
	var report:=Reports.report(record,row)
	process_rig.hide()
	cell_rig.hide()
	specimen_rig.hide()
	bench.show()
	dress(String(record.get("lot","")))
	bench.show_test(test,record,row)
	display_state={"test":test,"lot":record.get("lot",""),"tick":report["tick"]}
	begin_inspection("test:%s:%s:%d"%[record.get("lot",""),test,report["tick"]])
	status.text="%s | %s, %s"%[Plain.lot(String(record.get("lot",""))),report["title"],report["when"]]
	if not report["measured"].is_empty():
		status.text+="\n"+". ".join(report["measured"])
	status.text+="\n"+String(report["meaning"])
	screen.show()
	feed.render_target_update_mode=SubViewport.UPDATE_ALWAYS

func present_cell(record: Dictionary) -> void:
	var roles: Variant=record.get("roles")
	if not (roles is PackedStringArray) or roles.size()!=4 or String(record.get("lot","")).is_empty():
		clear_view("Native cell receipt unavailable.")
		return
	for role in roles:
		if role.strip_edges().is_empty():
			clear_view("Native cell receipt unavailable.")
			return
	if record.get("assembled_tick",0)<=0 or (record.get("module_installed",false) and not record.get("module_manufactured",false)):
		clear_view("Native cell receipt unavailable.")
		return
	for field in ["buffered_j","charge_input_j","load_output_j"]:
		var v: Variant=record.get(field)
		if not (v is float or v is int) or not is_finite(float(v)) or v<0:
			clear_view("Native cell receipt unavailable.")
			return
	# Never hide a valid inspection bar during refresh: BaseButton cancels
	# pending mouse presses and focus on visibility loss.
	process_rig.hide()
	specimen_rig.hide()
	bench.hide()
	display_state=record.duplicate(true)
	cell_rig.show()
	var packaged: bool=record.get("module_manufactured",false)
	var installed: bool=record.get("module_installed",false)
	# The mounting base extends lower and wider than the bare cell.
	fixture_camera.fov=28.5 if installed else CELL_FOV
	fixture_camera.look_at(Vector3(0,0.38 if installed else 0.52,0))
	cell_layers.visible=not packaged
	cell_contacts.visible=not packaged and record.get("measured_tick",0)>0
	cell_case.visible=packaged
	cell_mount.visible=installed
	begin_inspection("cell:"+String(record["lot"])+":"+str(packaged)+":"+str(installed))
	var state: String="INSTALLED" if installed else ("BANKED / NOT INSTALLED" if packaged else "SEALED CELL / exploded role schematic")
	status.text="%s | %s\nCell buffer %.1f J | cumulative input %.1f J | isolated load %.1f J"%[Plain.lot(String(record["lot"])),state,record["buffered_j"],record["charge_input_j"],record["load_output_j"]]
	if packaged:
		status.text+="\nHousing and mount are illustrative; measured capacity is in Research."
	else:
		status.text+="\nBottom to top: positive, separator, electrolyte, negative."
	screen.show()
	feed.render_target_update_mode=SubViewport.UPDATE_ALWAYS

# Keep the interactive viewport above the long, scrollable evidence readout.
# Reorder only when switching modes, never during steady-state input refresh.
func set_compact_layout(enabled: bool) -> void:
	if compact_layout==enabled:
		return
	compact_layout=enabled
	compact_header.visible=enabled
	move_child(status,screen.get_index() if enabled else compact_header.get_index()+1)
	if not enabled:
		compact_header.text=""

func clear_view(message: String) -> void:
	set_compact_layout(false)
	inspect_bar.hide()
	inspect_key=""
	inspect_tilt=0.0
	inspect_yaw=0.0
	inspect_zoom=0.0
	fixture_camera.position=Vector3(2.7,2.4,3.8)
	process_rig.hide()
	cell_rig.hide()
	specimen_rig.hide()
	bench.hide()
	cell_layers.hide()
	cell_contacts.hide()
	cell_case.hide()
	cell_mount.hide()
	display_state = {}
	screen.hide()
	feed.render_target_update_mode = SubViewport.UPDATE_DISABLED
	status.text = message
	solid.hide()
	metrology_head.hide()
	liquid.hide()
	blank.hide()
	round_mold.hide()
	cast_mold.hide()
	residue_tray.hide()
	residue.hide()
	heater.hide()
	gas_gauge.hide()
	forming_head.hide()
	separation_channel.hide()

func present_tray(telemetry: Dictionary) -> void:
	var progress: Variant = telemetry.get("work_fraction")
	var energy: Variant = telemetry.get("input_j")
	var stage := String(telemetry.get("state",""))
	var operation := String(telemetry.get("operation",""))
	var lot: Variant=telemetry.get("lot")
	var valid_stages: Dictionary={
		"tray component":["tray proof test","tray forming","tray dimensional QC","tray installation"],
		"electrical component":["electrical qualification","electrical forming","electrical QC"],
		"metrology":["instrument installation","volume measurement"],
		"solar collector":["photovoltaic screening","collector forming","collector load QC","collector installation"],
		"ground drive":["actuator force test","drive fabrication and installation"],
		"optical lens":["lens transmission test","lens forming","lens resolution QC","lens installation"],
		"gas capture":["heating the sealed specimen to 373 K"],
		"cold-gas thruster":["Machine a cold-gas nozzle and valve","Fire-test the thruster on the fixture","Install the thruster"],
		"colour filter":["Measure the cast blank's colour transmission","Cut and polish a colour filter disc","Mount the filter in the optical head's wheel"]
	}
	if not (lot is String) or lot.strip_edges().is_empty() or not (progress is float or progress is int) or not (energy is float or energy is int) or not is_finite(float(progress)) or not is_finite(float(energy)) or progress < 0.0 or progress > 1.0 or energy < 0.0 or stage not in valid_stages.get(operation,[]):
		clear_view("Native component telemetry unavailable.")
		return
	display_state = telemetry.duplicate()
	process_rig.show()
	dress(String(lot))
	var capturing := operation=="gas capture"
	heater.visible=capturing
	gas_gauge.visible=capturing
	separation_channel.hide()
	rough_rock.set_shader_parameter("melted",0.0)
	forming_head.visible=stage in ["tray forming","electrical forming","collector forming","Machine a cold-gas nozzle and valve","Cut and polish a colour filter disc"]
	# Static schematic die: don't fabricate ram travel from abstract work fraction.
	metrology_head.visible = telemetry.get("operation")=="metrology"
	round_mold.hide()
	cast_mold.show()
	mold_front.hide()
	residue_tray.hide()
	residue.hide()
	liquid.hide()
	solid.hide()
	blank.show()
	if telemetry.get("operation") == "metrology":
		blank.hide()
		solid.show()
		solid.scale = solid_size
		solid.position.y = 0.70
		metrology_head.position.y = lerpf(0.28,0.0,float(progress))
	elif capturing:
		# The whole rock sits between the heater rails; only the gauge moves.
		blank.hide()
		cast_mold.hide()
		round_mold.show()
		solid.show()
		solid.scale = solid_size
		solid.position.y = 0.70
		gas_needle.rotation_degrees.z=GAUGE_START-GAUGE_SWEEP*float(progress)
	elif operation == "cold-gas thruster":
		blank.scale = Vector3(lerpf(1.0,0.45,float(progress)) if stage.begins_with("Machine") else 0.45,0.9,0.5)
	elif operation == "colour filter":
		blank.scale = Vector3(lerpf(1.0,0.5,float(progress)) if stage.begins_with("Cut") else (1.0 if stage.begins_with("Measure") else 0.5),0.12,0.75)
	elif telemetry.get("operation") == "optical lens":
		blank.scale = Vector3(lerpf(1.0,0.7,float(progress)) if stage == "lens forming" else (0.7 if stage != "lens transmission test" else 1.0),0.25,lerpf(1.0,0.7,float(progress)) if stage == "lens forming" else (0.7 if stage != "lens transmission test" else 1.0))
	elif telemetry.get("operation") == "ground drive":
		blank.scale=Vector3(0.8,lerpf(0.2,0.75,float(progress)),0.8)
	elif telemetry.get("operation") == "solar collector":
		blank.scale = Vector3(1.2,0.18,lerpf(0.4,1.0,float(progress)) if stage=="collector forming" else 1.0)
	elif telemetry.get("operation") == "electrical component":
		blank.scale = Vector3(1.0,0.45,lerpf(1.0,0.23,float(progress)) if stage == "electrical forming" else 0.23)
	else:
		blank.scale = Vector3(1.0,lerpf(1.0,0.45,float(progress)) if stage == "tray forming" else 0.45,1.0)
	blank.position.y = 0.44+0.11*blank.scale.y
	status.text = "%s | %s\n%.1f%% work | %.1f J | modeled fixture" % [Plain.lot(String(telemetry["lot"])),stage,100.0*progress,energy]
	if capturing and telemetry.has("sample_k"):
		status.text="%s | Baking out its gas in the sealed fixture\nHeated by the two copper rails at %.0f W | sample %.0f K of 373 K\nGas gauge: %.1f of %.1f g released | %.0f%% done"%[Plain.lot(lot),telemetry["heater_w"],telemetry["sample_k"],telemetry["gas_g"],telemetry["gas_total_g"],100.0*float(progress)]
	begin_inspection("process:"+String(lot)+":"+operation)
	screen.show()
	feed.render_target_update_mode = SubViewport.UPDATE_ALWAYS

# The native campaign records a spherical diameter proxy, not a scanned mesh.
# Parse only its explicit evidence format. Never reveal hidden profile data.
static func optical_diameter(record: Dictionary) -> float:
	var observed: Variant=record.get("optical_observation")
	if not observed is String:
		return 0.0
	var prefix: String="Native spherical geometry proxy: diameter "
	if not observed.begins_with(prefix):
		return 0.0
	var tail: String=observed.substr(prefix.length())
	var end:=tail.find(" m")
	if end<=0:
		return 0.0
	var number:=tail.substr(0,end)
	if not number.is_valid_float():
		return 0.0
	var diameter:=number.to_float()
	return diameter if is_finite(diameter) and diameter>0.0 else 0.0

# Volume/density remain unavailable until an actual completed native receipt.
# Density uses ORIGINAL collected mass, never the current remainder.
static func metrology_text(record: Dictionary) -> String:
	var tick: Variant=record.get("metrology_measure_tick")
	var volume: Variant=record.get("volume_proxy_cm3")
	var density: Variant=record.get("density_proxy_kg_m3")
	var mass: Variant=record.get("collected_mass_kg")
	if not (tick is int) or tick<=0:
		return ""
	for value in [volume,density,mass]:
		if not (value is int or value is float) or not is_finite(float(value)) or value<=0.0:
			return ""
	if not is_equal_approx(float(density),float(mass)*1e6/float(volume)):
		return ""
	return "Earned metrology: %.0f cm3 spherical volume proxy | %.1f kg/m3 apparent density (original %.3f kg)"%[volume,density,mass]

static func valid_fraction_receipt(record: Dictionary) -> bool:
	if record.get("provenance")!="physical intake receipt" or String(record.get("lot","")).strip_edges().is_empty():
		return false
	var tick: Variant=record.get("fragment_screen_tick")
	if not tick is int or tick<=0:
		return false
	for key in ["fragment_screen_feed_kg","fragment_fine_kg","fragment_coarse_kg"]:
		var n: Variant=record.get(key)
		if not (n is float or n is int) or not is_finite(float(n)) or n<=0:
			return false
	var lot: String=record["lot"]
	if not is_equal_approx(float(record["fragment_fine_kg"])+float(record["fragment_coarse_kg"]),float(record["fragment_screen_feed_kg"])):
		return false
	for fraction in ["fine","coarse"]:
		if record.get("fragment_"+fraction+"_lot")!="campaign-sieve-"+fraction+":"+lot:
			return false
		var remaining: Variant=record.get(fraction+"_remaining_kg")
		var coupon: Variant=record.get(fraction+"_coupon_remaining_kg",0.0)
		var mass: float=record["fragment_"+fraction+"_kg"]
		for value in [remaining,coupon]:
			if not (value is float or value is int) or not is_finite(float(value)) or value<0.0:
				return false
		if record.has(fraction+"_compact_tick"):
			var compact: Variant=record[fraction+"_compact_tick"]
			var electrical: Variant=record.get(fraction+"_electrical_tick")
			var thermal: Variant=record.get(fraction+"_thermal_tick")
			if not compact is int or not electrical is int or not thermal is int or electrical<tick or thermal<tick or compact<electrical or compact<thermal:
				return false
			if record.get(fraction+"_coupon_lot")!="campaign-coupon-"+fraction+":"+lot or remaining!=0.0 or not is_equal_approx(float(coupon),mass):
				return false
		elif coupon!=0.0 or not is_equal_approx(float(remaining),mass):
			return false
	return true

# Derived quantities use measured mass and independently earned receipts only.
static func fraction_analysis(record: Dictionary) -> Dictionary:
	if record.get("provenance")!="physical intake receipt":
		return {}
	var tick: Variant=record.get("fragment_screen_tick")
	if not tick is int or tick<=0:
		return {}
	var result: Dictionary={}
	for fraction in ["fine","coarse"]:
		var mass: Variant=record.get("fragment_"+fraction+"_kg")
		if not (mass is float or mass is int) or not is_finite(float(mass)) or mass<=0:
			return {}
		for spec in [["electrical","resistance_ohm"],["thermal","rise_k"]]:
			var stamp: Variant=record.get(fraction+"_"+spec[0]+"_tick")
			var value: Variant=record.get(fraction+"_"+spec[1])
			if stamp is int and stamp>=tick and (value is float or value is int) and is_finite(float(value)) and value>0:
				var derived: float=1.0/float(value) if spec[0]=="electrical" else 10.0/(float(mass)*float(value))
				if is_finite(derived) and derived>0:
					result[fraction+("_conductance_s" if spec[0]=="electrical" else "_response_j_kg_k")]=derived
	return result

static func fraction_analysis_text(record: Dictionary) -> String:
	var a:=fraction_analysis(record)
	var lines: Array[String]=["Derived apparent responses (not intrinsic material properties):"]
	for fraction in ["fine","coarse"]:
		var g: String="%.3f mS"%(1000.0*a[fraction+"_conductance_s"]) if a.has(fraction+"_conductance_s") else "UNKNOWN"
		var c: String="%.1f J/(kg K)"%a[fraction+"_response_j_kg_k"] if a.has(fraction+"_response_j_kg_k") else "UNKNOWN"
		lines.append("%s: contact conductance %s | mass-normalized heat response %s"%[fraction.capitalize(),g,c])
	if a.has("fine_conductance_s") and a.has("coarse_conductance_s"):
		var ratio: float=maxf(a["fine_conductance_s"],a["coarse_conductance_s"])/minf(a["fine_conductance_s"],a["coarse_conductance_s"])
		if is_finite(ratio):
			lines.append("Contact conductance ratio %.2fx; packing/contact geometry confounds comparison."%ratio)
	if a.has("fine_response_j_kg_k") and a.has("coarse_response_j_kg_k"):
		lines.append("Normalize unequal masses before interpreting equal-pulse temperature rise; heat losses remain unknown.")
	lines.append("No chemical identity, bulk conductivity or intrinsic heat capacity established.")
	return "\n".join(lines)

# Before/after contact results are a paired experiment, not a bulk property.
static func coupon_comparison(record: Dictionary,fraction: String) -> Dictionary:
	if fraction not in ["fine","coarse"] or record.get("provenance")!="physical intake receipt":
		return {}
	var lot: String=String(record.get("lot",""))
	var classified: Variant=record.get("fragment_screen_tick")
	var powder_tick: Variant=record.get(fraction+"_electrical_tick")
	var compact_tick: Variant=record.get(fraction+"_compact_tick")
	var coupon_tick: Variant=record.get(fraction+"_coupon_electrical_tick")
	if lot.is_empty() or not classified is int or not powder_tick is int or not compact_tick is int or not coupon_tick is int:
		return {}
	if classified<=0 or powder_tick<classified or compact_tick<powder_tick or coupon_tick<compact_tick or record.get(fraction+"_coupon_lot")!="campaign-coupon-"+fraction+":"+lot:
		return {}
	var before: Variant=record.get(fraction+"_resistance_ohm")
	var after: Variant=record.get(fraction+"_coupon_resistance_ohm")
	for value in [before,after]:
		if not (value is float or value is int) or not is_finite(float(value)) or value<=0.0:
			return {}
	var ratio: float=float(after)/float(before)
	if not is_finite(ratio) or ratio<=0.0:
		return {}
	return {"powder_ohm":float(before),"coupon_ohm":float(after),"ratio":ratio}

static func coupon_comparison_text(record: Dictionary) -> String:
	var lines: Array[String]=[]
	for fraction in ["fine","coarse"]:
		if not record.has(fraction+"_compact_tick"):
			continue
		var result:=coupon_comparison(record,fraction)
		if result.is_empty():
			lines.append(fraction.capitalize()+" coupon comparison: UNKNOWN until independently measured.")
		else:
			lines.append("%s: powder %.3f ohm -> coupon %.3f ohm | after/before %.6f"%[fraction.capitalize(),result["powder_ohm"],result["coupon_ohm"],result["ratio"]])
	if not lines.is_empty():
		lines.append("Paired contact screening only: packing, contact area and geometry can affect resistance. Do not infer purity, bulk conductivity, or component qualification.")
	return "\n".join(lines)

func present_fractions(record: Dictionary) -> void:
	if not valid_fraction_receipt(record):
		clear_view("Retained fraction evidence unavailable.")
		return
	cell_rig.hide()
	process_rig.hide()
	bench.hide()
	specimen_rig.show()
	specimen_sphere.hide()
	diameter_gauge.hide()
	volume_gauge.hide()
	fraction_bins.show()
	display_state=record.duplicate(true)
	var feed_mass: float=record["fragment_screen_feed_kg"]
	for i in range(2):
		var mass: float=record["fragment_fine_kg"] if i==0 else record["fragment_coarse_kg"]
		var ratio: float=mass/feed_mass
		var fraction: String="fine" if i==0 else "coarse"
		var compacted: bool=record.has(fraction+"_compact_tick")
		fraction_bars[i].visible=not compacted
		coupon_plates[i].visible=compacted
		fraction_bars[i].scale.y=ratio
		fraction_bars[i].position.y=0.06+0.24*ratio
	var fine_form: String="coupon" if record.has("fine_compact_tick") else "loose"
	var coarse_form: String="coupon" if record.has("coarse_compact_tick") else "loose"
	set_compact_layout(true)
	compact_header.text="%s | %.1f g fine (%s) / %.1f g coarse (%s)"%[Plain.lot(String(record["lot"])),1000.0*record["fragment_fine_kg"],fine_form,1000.0*record["fragment_coarse_kg"],coarse_form]
	begin_inspection("fractions:"+String(record["lot"]))
	status.text="%s | CURRENT DESCENDANT INVENTORY\nFeed %.6f kg | Fine (cyan, %s) %.6f kg / %.1f%% | Coarse (amber, %s) %.6f kg / %.1f%%\nLoose bars encode mass share only; plates are schematic coupon proxies, not measured dimensions. Particle diameters, density and chemistry remain UNKNOWN."%[Plain.lot(String(record["lot"])),feed_mass,fine_form,record["fragment_fine_kg"],100.0*record["fragment_fine_kg"]/feed_mass,coarse_form,record["fragment_coarse_kg"],100.0*record["fragment_coarse_kg"]/feed_mass]
	for fraction in ["fine","coarse"]:
		var value: Variant=record.get(fraction+"_resistance_ohm")
		status.text+="\n%s fraction resistance (1 V contact proxy): %s"%[fraction.capitalize(),"%.3f ohm"%value if record.has(fraction+"_electrical_tick") and (value is float or value is int) else "UNKNOWN"]
		var rise: Variant=record.get(fraction+"_rise_k")
		status.text+="\n%s fraction heat response (10 J pulse): %s"%[fraction.capitalize(),"%.6f K"%rise if record.has(fraction+"_thermal_tick") and (rise is float or rise is int) else "UNKNOWN"]
		if record.has(fraction+"_compact_tick"):
			status.text+="\n%s loose-fraction results above are historical; coupon thermal, mechanical and chemical properties UNKNOWN."%fraction.capitalize()
	status.text+="\n"+fraction_analysis_text(record)
	var paired_text:=coupon_comparison_text(record)
	if not paired_text.is_empty():
		status.text+="\n"+paired_text
	screen.show()
	feed.render_target_update_mode=SubViewport.UPDATE_ALWAYS

func present_specimen(record: Dictionary) -> void:
	if record.has("fragment_screen_tick"):
		present_fractions(record)
		return
	var diameter:=optical_diameter(record)
	var mass: Variant=record.get("remaining_kg")
	if diameter<=0.0 or String(record.get("lot","")).strip_edges().is_empty() or not (mass is float or mass is int) or not is_finite(float(mass)) or mass<=0.0 or record.get("provenance")!="physical intake receipt":
		clear_view("Specimen proxy unavailable. A retained physical lot and completed optical measurement are required.")
		return
	cell_rig.hide()
	process_rig.hide()
	bench.hide()
	specimen_rig.show()
	specimen_sphere.show()
	fraction_bins.hide()
	display_state=record.duplicate(true)
	dress(String(record["lot"]))
	rough_rock.set_shader_parameter("melted",0.0)
	var measured:=metrology_text(record)
	diameter_gauge.show()
	volume_gauge.visible=not measured.is_empty()
	begin_inspection("specimen:"+String(record["lot"]))
	status.text="%s | RECORDED OPTICAL PROXY\nDiameter %.6f m | 10 gauge divisions (%.3f mm each) | remaining %.3f kg\nOnly the diameter is measured; actual shape, surface texture and composition unknown."%[Plain.lot(String(record["lot"])),diameter,diameter*100.0,mass]
	status.text+="\n"+(measured if not measured.is_empty() else "Volume and apparent density: UNKNOWN until measured with earned metrology instrument.")
	screen.show()
	feed.render_target_update_mode=SubViewport.UPDATE_ALWAYS

func present(enabled: bool, camera_online: bool, telemetry: Dictionary, cell: Dictionary={}, specimen: Dictionary={}) -> void:
	if not enabled:
		clear_view("Observation closed. Simulation continues independently.")
		return
	if not camera_online:
		clear_view("Optical feed offline. Research diagnostics remain available.")
		return
	if telemetry.is_empty() and not specimen.is_empty():
		if not specimen.has("fragment_screen_tick"):
			set_compact_layout(false)
		present_specimen(specimen)
		return
	set_compact_layout(false)
	if telemetry.is_empty() and not cell.is_empty():
		present_cell(cell)
		return
	if telemetry.is_empty():
		clear_view("No test has been run yet. Run one in Research, and its picture stands here.")
		return
	cell_rig.hide()
	specimen_rig.hide()
	bench.hide()
	if not telemetry.has("temperature_k"):
		present_tray(telemetry)
		return
	# Only public, observed values. No targets, hidden properties or estimated
	# progress. Reject malformed data instead of synthesizing a sample state.
	for key in ["temperature_k","liquid_fraction","input_j"]:
		var value: Variant = telemetry.get(key)
		if not (value is float or value is int) or not is_finite(float(value)):
			clear_view("Native process telemetry unavailable.")
			return
	var f := float(telemetry["liquid_fraction"])
	var state := String(telemetry.get("state",""))
	var operation := String(telemetry.get("operation",""))
	var temperature := float(telemetry["temperature_k"])
	var joules := float(telemetry["input_j"])
	var lot := String(telemetry.get("lot",""))
	if f < 0.0 or f > 1.0 or temperature <= 0.0 or joules < 0.0 or lot.is_empty() or state not in ["heating","cooling","aborted cooldown","separating"] or operation not in ["phase research","cast blank","refinement"]:
		clear_view("Native process telemetry invalid.")
		return
	var refining := operation == "refinement"
	var separated := 0.0
	var feed_mass := 1.0
	var separation_progress := 0.0
	if refining:
		for key in ["separated_mass_kg","feed_mass_kg","separation_fraction"]:
			var value: Variant = telemetry.get(key)
			if not (value is float or value is int) or not is_finite(float(value)):
				clear_view("Native separation telemetry unavailable.")
				return
		separated = float(telemetry["separated_mass_kg"])
		feed_mass = float(telemetry["feed_mass_kg"])
		separation_progress = float(telemetry["separation_fraction"])
		if feed_mass <= 0.0 or separated < 0.0 or separated >= feed_mass or separation_progress < 0.0 or separation_progress > 1.0:
			clear_view("Native separation telemetry invalid.")
			return
	display_state = telemetry.duplicate()
	process_rig.show()
	dress(String(lot))
	metrology_head.hide()
	gas_gauge.hide()
	var casting := operation == "cast blank"
	heater.show()
	forming_head.hide()
	separation_channel.visible=refining
	liquid.mesh=rectangular_pool if casting else circular_pool
	mold_front.visible=casting
	molten_rock.set_shader_parameter("crust",1.0-f)
	residue_tray.visible = refining
	residue.visible = refining and separated > 0.0 and state != "aborted cooldown"
	residue.scale.y = maxf(0.001,separated/feed_mass)
	residue.position.y = 0.22+0.07*residue.scale.y
	round_mold.visible = not casting
	cast_mold.visible = casting
	# No incandescent glow: the modeled temperature limit is far below visible
	# incandescence. Liquid fraction drives the representational geometry.
	var molded := casting and state == "cooling"
	solid.visible = f < 1.0 and not molded
	blank.visible = f < 1.0 and molded
	liquid.visible = f > 0.0
	var residual := pow(maxf(0.0,1.0-f),1.0/3.0)
	solid.scale = solid_size * residual
	# A rock that is melting is wet before it is gone.
	rough_rock.set_shader_parameter("melted",0.65*smoothstep(0.0,0.5,f))
	solid.position.y = 0.44 + 0.26*residual
	blank.scale = Vector3(1.0,maxf(0.001,1.0-f),1.0)
	blank.position.y = 0.44 + 0.11*(1.0-f)
	var retained_fraction := 1.0-separated/feed_mass if state != "aborted cooldown" else 1.0
	liquid.scale.y = maxf(0.001,f*retained_fraction)
	liquid.position.y = 0.44+0.10*f*retained_fraction
	# In the cooling cast, the remaining liquid rests above the formed solid.
	if molded:
		liquid.position.y+=0.22*(1.0-f)
	status.text = "%s | %s | %s\n%.2f K  |  %.1f%% liquid  |  %.1f J supplied" % [Plain.lot(lot),operation,state,temperature,100.0*f,joules]
	if refining:
		status.text += "\nSeparation work %.1f%% | %.3f kg in reject compartment (provisional until cooldown)" % [100.0*separation_progress,separated]
	begin_inspection("process:"+lot+":"+operation)
	screen.show()
	feed.render_target_update_mode = SubViewport.UPDATE_ALWAYS
