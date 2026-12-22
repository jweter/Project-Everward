extends VBoxContainer
## Engineering inspection of the actual scene geometry; not a second sensor.
var host: Node
var feed: SubViewport
var screen: TextureRect
var status: Label
var camera: Camera3D
var xrf_focus: CheckButton
var zoom_in_button: Button
var zoom_out_button: Button
var reset_view_button: Button
var zoom_factor: float=1.0
const MIN_ZOOM_FACTOR: float=0.4
const MAX_ZOOM_FACTOR: float=2.5
var last_enabled: bool=false
var last_online: bool=false

func mount(eye: Node) -> void:
	host=eye
	status=Label.new()
	status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	add_child(status)
	xrf_focus=CheckButton.new()
	xrf_focus.text="Inspect port XRF attachment"
	xrf_focus.hide()
	add_child(xrf_focus)
	xrf_focus.toggled.connect(func(_enabled: bool): present(last_enabled,last_online and host.eye_online))
	feed=SubViewport.new()
	feed.name="InstalledHardwareViewport"
	feed.size=Vector2i(640,360)
	feed.render_target_update_mode=SubViewport.UPDATE_DISABLED
	feed.world_3d=host.get_world_3d()
	add_child(feed)
	camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=1.05
	camera.near=0.03
	camera.far=30.0
	feed.add_child(camera)
	camera.current=true
	screen=TextureRect.new()
	screen.texture=feed.get_texture()
	screen.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	screen.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	screen.size_flags_vertical=Control.SIZE_EXPAND_FILL
	screen.custom_minimum_size.y=230
	add_child(screen)
	# The picture leads; the mount list and notes follow it.
	move_child(screen,0)
	var zoom_row:=HBoxContainer.new()
	add_child(zoom_row)
	move_child(zoom_row,1)
	zoom_out_button=Button.new()
	zoom_out_button.text="Zoom out"
	zoom_out_button.pressed.connect(func(): adjust_zoom(1.25))
	zoom_row.add_child(zoom_out_button)
	zoom_in_button=Button.new()
	zoom_in_button.text="Zoom in"
	zoom_in_button.pressed.connect(func(): adjust_zoom(1.0/1.25))
	zoom_row.add_child(zoom_in_button)
	reset_view_button=Button.new()
	reset_view_button.text="Reset view"
	reset_view_button.pressed.connect(func():
		if reset_view_button.disabled:
			return
		zoom_factor=1.0
		present(last_enabled,last_online and host.eye_online))
	zoom_row.add_child(reset_view_button)
	var note:=Label.new()
	note.text="Engineering reconstruction of the mounted hardware, not a physical external camera. Geometry is provisional; native installation receipts alone grant capacity."
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	add_child(note)
	present(false,false)

func adjust_zoom(factor: float) -> void:
	if zoom_in_button.disabled:
		return
	zoom_factor=clampf(zoom_factor*factor,MIN_ZOOM_FACTOR,MAX_ZOOM_FACTOR)
	present(last_enabled,last_online and host.eye_online)

func present(enabled: bool,online: bool) -> void:
	# Remember refusals too: controls may not resurrect a previously authorized feed.
	last_enabled=enabled
	last_online=online
	var hardware: Node3D=host.installed_hardware
	var active:=enabled and online and hardware!=null and hardware.core!=null
	var arm: Node3D=host.native_arm
	var xrf_available: bool=active and arm!=null and arm.xrf_attachment.is_visible_in_tree()
	xrf_focus.visible=xrf_available
	if not xrf_available:
		xrf_focus.set_pressed_no_signal(false)
	screen.visible=active
	zoom_in_button.disabled=not active
	zoom_out_button.disabled=not active
	reset_view_button.disabled=not active
	feed.render_target_update_mode=SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	if not active:
		status.text="Hardware inspection unavailable: restore optics and open Hardware." if hardware!=null else "Mount geometry unavailable."
		return
	# Frame every mount, not only tray/battery: the collector/drive/screen row
	# sits well below them and was previously cropped out of view entirely.
	var min_x: float=INF
	var max_x: float=-INF
	var min_y: float=INF
	var max_y: float=-INF
	for kind in hardware.mounts:
		var p: Vector3=hardware.mounts[kind].position
		min_x=minf(min_x,p.x)
		max_x=maxf(max_x,p.x)
		min_y=minf(min_y,p.y)
		max_y=maxf(max_y,p.y)
	var center: Vector3=Vector3((min_x+max_x)*0.5,(min_y+max_y)*0.5,0.0)
	var base_size: float=maxf(max_x-min_x,max_y-min_y)*0.65+0.2
	camera.size=base_size*zoom_factor
	camera.global_position=hardware.core.to_global(center+Vector3(0,0,-2.1))
	camera.look_at(hardware.core.to_global(center),hardware.core.global_basis.y.normalized())
	var lines: Array[String]=["INSTALLED HARDWARE // REAR CORE"]
	for kind in ["tray","battery","metrology","collector","drive","screen"]:
		if not hardware.installed.has(kind):
			lines.append("%s: empty mount" % kind.capitalize())
			continue
		var item: Dictionary=hardware.installed[kind]
		lines.append("%s: %s | %.3f kg | %s" % [kind.capitalize(),item["lot"],item["mass_kg"],"+%.2f kg storage" % item["capacity_kg"] if kind=="tray" else "+%.2f J reserve capacity" % item["capacity_j"] if kind=="battery" else "+%.3f W peak" % item["peak_w"] if kind=="collector" else "%.0f N force proxy" % item["force_n"] if kind=="drive" else "fragment classification attachment" if kind=="screen" else "apparent-density instrument"])
	if xrf_available:
		lines.append("XRF (X-ray fluorescence spectroscopy): %s | %.3f kg precursor | %s"%[arm.xrf_receipt["lot"],arm.xrf_receipt["mass_kg"],"reference checked" if arm.xrf_receipt["reference_checked"] else "reference check required"])
		if xrf_focus.button_pressed:
			var target: Vector3=arm.xrf_attachment.to_global(Vector3(0.10,0,0))
			var basis: Basis=arm.xrf_attachment.global_basis
			camera.size=0.40
			camera.global_position=target+basis.x.normalized()*0.65+basis.z.normalized()*0.45+basis.y.normalized()*0.12
			camera.look_at(target,basis.y.normalized())
			lines=["PORT XRF PROTOTYPE | "+String(arm.xrf_receipt["lot"]),"Reference checked" if arm.xrf_receipt["reference_checked"] else "Reference check required","Provisional housing only; not a new native collision shape or actual instrument design."]
		else:
			camera.size=base_size*zoom_factor
	else:
		camera.size=base_size*zoom_factor
	status.text="\n".join(lines)
