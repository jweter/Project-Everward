extends VBoxContainer
## Engineering inspection of the actual scene geometry; not a second sensor.
var host: Node
var feed: SubViewport
var screen: TextureRect
var status: Label
var camera: Camera3D

func mount(eye: Node) -> void:
	host=eye
	status=Label.new()
	status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	add_child(status)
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
	screen.custom_minimum_size.y=130
	add_child(screen)
	var note:=Label.new()
	note.text="Engineering reconstruction of the mounted hardware, not a physical external camera. Geometry is provisional; native installation receipts alone grant capacity."
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	add_child(note)
	present(false,false)

func present(enabled: bool,online: bool) -> void:
	var hardware: Node3D=host.installed_hardware
	var active:=enabled and online and hardware!=null and hardware.core!=null
	screen.visible=active
	feed.render_target_update_mode=SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	if not active:
		status.text="Hardware inspection unavailable: restore optics and open Hardware." if hardware!=null else "Mount geometry unavailable."
		return
	var a: Vector3=hardware.mounts["tray"].position
	var b: Vector3=hardware.mounts["battery"].position
	var center: Vector3=(a+b)*0.5
	camera.global_position=hardware.core.to_global(center+Vector3(0,0.15,-2.1))
	camera.look_at(hardware.core.to_global(center),hardware.core.global_basis.y.normalized())
	var lines: Array[String]=["INSTALLED HARDWARE // REAR CORE"]
	for kind in ["tray","battery","metrology","collector","drive","screen"]:
		if not hardware.installed.has(kind):
			lines.append("%s: empty mount" % kind.capitalize())
			continue
		var item: Dictionary=hardware.installed[kind]
		lines.append("%s: %s | %.3f kg | %s" % [kind.capitalize(),item["lot"],item["mass_kg"],"+%.2f kg storage" % item["capacity_kg"] if kind=="tray" else "+%.2f J reserve capacity" % item["capacity_j"] if kind=="battery" else "+%.3f W peak" % item["peak_w"] if kind=="collector" else "%.0f N force proxy" % item["force_n"] if kind=="drive" else "fragment classification attachment" if kind=="screen" else "apparent-density instrument"])
	status.text="\n".join(lines)
