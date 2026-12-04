extends Node3D
## Presentation only. Installed receipts, not inventory or capacity, grant geometry.
## Mounts are attached to actual rear-facing triangles of the existing wreck core.
var mounts: Dictionary = {}
var parts: Dictionary = {}
var installed: Dictionary = {}
var core: Node3D

func mount_to(wreck: Node3D) -> bool:
	core = wreck.find_child("CoreSocket",true,false) as Node3D
	if core == null:
		return false
	var mesh := core.find_child("CoreMesh",true,false) as MeshInstance3D
	if mesh == null or mesh.mesh == null:
		return false
	var faces := mesh.mesh.get_faces()
	var locations := {"tray": Vector2(-0.30,0.05),"battery": Vector2(0.30,0.05),"metrology": Vector2(0.0,0.05),"collector": Vector2(0.0,-0.22),"drive": Vector2(0.30,-0.24),"screen": Vector2(-0.30,-0.24)}
	var hits := {}
	for kind in locations:
		var xy: Vector2 = locations[kind]
		var origin := Vector3(xy.x,xy.y,-4.0)
		var nearest := INF
		var hit_point := Vector3.ZERO
		for i in range(0,faces.size(),3):
			var a := core.to_local(mesh.to_global(faces[i]))
			var b := core.to_local(mesh.to_global(faces[i+1]))
			var c := core.to_local(mesh.to_global(faces[i+2]))
			var hit: Variant = Geometry3D.ray_intersects_triangle(origin,Vector3.BACK,a,b,c)
			if hit is Vector3 and origin.distance_to(hit)<nearest:
				nearest=origin.distance_to(hit)
				hit_point=hit
		if not is_finite(nearest):
			return false
		hits[kind]=hit_point
	# Create only after all attachment positions were found.
	core.add_child(self)
	for kind in hits:
		var socket := Marker3D.new()
		socket.name = {"tray":"AuxiliaryTraySocket","battery":"AuxiliaryBatterySocket","metrology":"MetrologySocket","collector":"CollectorSocket","drive":"DriveSocket","screen":"FragmentScreenSocket"}[kind]
		add_child(socket)
		socket.position = hits[kind]
		mounts[kind]=socket
		var part := Node3D.new()
		part.name = {"tray":"InstalledTray","battery":"InstalledBattery","metrology":"InstalledMetrology","collector":"InstalledCollector","drive":"InstalledDrive","screen":"InstalledFragmentScreen"}[kind]
		socket.add_child(part)
		parts[kind]=part
		if kind=="tray":
			build_tray(part)
		elif kind=="battery":
			build_battery(part)
		elif kind=="metrology":
			build_metrology(part)
		elif kind=="collector":
			build_collector(part)
		elif kind=="screen":
			build_screen(part)
		else:
			build_drive(part)
		part.hide()
	return true

func material(color: Color, metallic: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color=color
	m.metallic=metallic
	m.roughness=0.48
	return m

func box(parent: Node3D,pos: Vector3,dimensions: Vector3,mat: Material) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size=dimensions
	item.mesh=shape
	item.material_override=mat
	parent.add_child(item)
	item.position=pos
	return item

func build_tray(part: Node3D) -> void:
	var alloy := material(Color(0.64,0.69,0.73),0.65)
	var dark := material(Color(0.16,0.19,0.21),0.5)
	# 100 mm nominal tray length along x; provisional depth/width.
	box(part,Vector3(0,0,0),Vector3(0.12,0.075,0.016),dark)
	box(part,Vector3(0,0,-0.041),Vector3(0.10,0.08,0.008),alloy)
	for x in [-0.046,0.046]:
		box(part,Vector3(x,0,-0.024),Vector3(0.008,0.08,0.035),alloy)
	for y in [-0.036,0.036]:
		box(part,Vector3(0,y,-0.024),Vector3(0.084,0.008,0.035),alloy)

func build_battery(part: Node3D) -> void:
	var alloy := material(Color(0.35,0.41,0.46),0.7)
	var housing := material(Color(0.16,0.21,0.25),0.4)
	var copper := material(Color(0.72,0.33,0.12),0.65)
	box(part,Vector3.ZERO,Vector3(0.25,0.16,0.018),alloy)
	box(part,Vector3(0,0,-0.071),Vector3(0.22,0.14,0.13),housing)
	for x in [-0.077,0.077]:
		box(part,Vector3(x,0,-0.073),Vector3(0.022,0.15,0.14),alloy)
	for x in [-0.05,0.05]:
		box(part,Vector3(x,0.078,-0.07),Vector3(0.024,0.018,0.025),copper)

func build_metrology(part: Node3D) -> void:
	var metal := material(Color(0.53,0.58,0.62),0.65)
	var dark := material(Color(0.14,0.18,0.22),0.4)
	box(part,Vector3.ZERO,Vector3(0.18,0.16,0.018),metal)
	box(part,Vector3(0,-0.055,-0.035),Vector3(0.16,0.035,0.06),metal)
	for x in [-0.065,0.065]:
		box(part,Vector3(x,0,-0.045),Vector3(0.026,0.12,0.07),metal)
	box(part,Vector3(0,0.055,-0.05),Vector3(0.16,0.035,0.08),dark)
	box(part,Vector3(0,0.027,-0.065),Vector3(0.06,0.02,0.03),dark)

func build_collector(part: Node3D) -> void:
	var frame := material(Color(0.54,0.57,0.60),0.65)
	var cells := material(Color(0.08,0.16,0.27),0.3)
	box(part,Vector3.ZERO,Vector3(0.22,0.22,0.018),frame)
	for x in [-0.05,0.05]:
		for y in [-0.05,0.05]:
			box(part,Vector3(x,y,-0.022),Vector3(0.092,0.092,0.012),cells)

# Provisional actuator housing, not a validated terrain contact mechanism.
func build_drive(part: Node3D) -> void:
	var frame := material(Color(0.46,0.49,0.52),0.65)
	var dark := material(Color(0.14,0.17,0.19),0.4)
	box(part,Vector3.ZERO,Vector3(0.23,0.20,0.018),frame)
	box(part,Vector3(0,0,-0.065),Vector3(0.16,0.15,0.12),dark)
	for x in [-0.085,0.085]:
		box(part,Vector3(x,0,-0.075),Vector3(0.035,0.18,0.14),frame)
	for y in [-0.055,0.055]:
		box(part,Vector3(0,y,-0.14),Vector3(0.13,0.025,0.04),frame)

# Compact two-bin screen housing. Provisional visual envelope, no new collision geometry.
func build_screen(part: Node3D) -> void:
	var metal:=material(Color(0.53,0.58,0.62),0.65)
	var dark:=material(Color(0.16,0.19,0.21),0.45)
	box(part,Vector3.ZERO,Vector3(0.18,0.16,0.018),metal)
	box(part,Vector3(0,0,-0.05),Vector3(0.16,0.13,0.08),dark)
	for x in [-0.066,0.0,0.066]:
		box(part,Vector3(x,-0.022,-0.096),Vector3(0.012,0.072,0.045),metal)
	box(part,Vector3(0,-0.06,-0.096),Vector3(0.145,0.012,0.045),metal)
	for x in range(7):
		box(part,Vector3(-0.063+0.021*x,0.037,-0.096),Vector3(0.008,0.034,0.012),metal)

func sync(sim: Object) -> void:
	var next := {}
	if sim != null and sim.has_method("get_research_knowledge") and sim.has_method("get_test_cells") and not sim.is_research_bench():
		for r in sim.get_research_knowledge():
			if r.get("provenance")=="physical intake receipt" and r.get("tray_installed",false):
				next["tray"]={"lot":r["tray_lot"],"mass_kg":r["tray_mass_kg"],"capacity_kg":0.5}
			if r.get("provenance")=="physical intake receipt" and r.get("fragment_screen_installed",false) and r.has("electrical_lot") and r.has("electrical_mass_kg"):
				next["screen"]={"lot":r["electrical_lot"],"mass_kg":r["electrical_mass_kg"]}
			if r.get("metrology_installed",false):
				next["metrology"]={"lot":r["electrical_lot"],"mass_kg":r["electrical_mass_kg"]}
			if r.get("collector_installed",false):
				next["collector"]={"lot":r["collector_lot"],"mass_kg":r["collector_mass_kg"],"peak_w":r["collector_peak_w"]}
			if r.get("drive_installed",false):
				next["drive"]={"lot":r["electrical_lot"],"mass_kg":r["electrical_mass_kg"],"force_n":r["drive_force_proxy_n"]}
		for c in sim.get_test_cells():
			if c.get("module_installed",false):
				next["battery"]={"lot":c["module_lot"],"mass_kg":c["module_mass_kg"],"capacity_j":c["module_capacity_j"]}
	installed=next
	for kind in parts:
		var part: Node3D = parts[kind]
		part.visible=installed.has(kind)
		if installed.has(kind):
			part.set_meta("installed_lot",installed[kind]["lot"])
		elif part.has_meta("installed_lot"):
			part.remove_meta("installed_lot")
