extends Node3D
## Presentation only. Installed receipts, not inventory or capacity, grant geometry.
## Mounts are attached to actual rear-facing triangles of the existing wreck core; the
## parts themselves (probe_fittings.gd) stand where there is room for them on the hull.
const Fittings := preload("res://earned_eye/probe_fittings.gd")
## What stands once for each one built, and what no mount was ever planned for.
const MANY := {"collector":Fittings.MOST_COLLECTORS, "battery":Fittings.MOST_BATTERIES}
const EXTRA := {"vibration":"InstalledGeophone", "thruster":"InstalledThruster", "launch-nozzle":"InstalledLaunchNozzle"}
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
		place(part, kind)
		part.hide()
	for kind in EXTRA:
		var part := Node3D.new()
		part.name = EXTRA[kind]
		add_child(part)
		parts[kind] = part
		place(part, kind)
		part.hide()
	return true

## Parts are drawn in the hull's own frame, whichever mount answers for them.
func place(part: Node3D, kind: String) -> void:
	part.global_transform = Transform3D(Basis.IDENTITY, Vector3(Fittings.PrimeHull.AXIS_X, 0, 0))
	if not MANY.has(kind):
		Fittings.build(kind, part)
		return
	for n in MANY[kind]:
		var one := Node3D.new()
		one.name = "%s%d" % [kind.capitalize(), n + 1]
		part.add_child(one)
		Fittings.build(kind, one, n)

## The one of its kind that was fitted last.
func newest(kind: String) -> Node3D:
	var last: Node3D = null
	for one in parts[kind].get_children():
		if one.visible:
			last = one
	return last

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
	var extra := extras(sim)
	for kind in EXTRA:
		parts[kind].visible = kind in extra
	for kind in MANY:
		var n: int = count(sim, kind)
		for i in MANY[kind]:
			parts[kind].get_child(i).visible = i < maxi(n, 1)
	for kind in mounts:
		var part: Node3D = parts[kind]
		part.visible=installed.has(kind)
		if installed.has(kind):
			part.set_meta("installed_lot",installed[kind]["lot"])
		elif part.has_meta("installed_lot"):
			part.remove_meta("installed_lot")

func usable(sim: Object) -> bool:
	return sim != null and sim.has_method("get_research_knowledge") and sim.has_method("get_test_cells") and not sim.is_research_bench()

func count(sim: Object, kind: String) -> int:
	if not usable(sim):
		return 0
	if kind == "battery":
		return sim.get_test_cells().filter(func(c): return c.get("module_installed", false)).size()
	return sim.get_research_knowledge().filter(func(r): return r.get(kind + "_installed", false)).size()

func extras(sim: Object) -> Array:
	var out := []
	if not usable(sim):
		return out
	for r in sim.get_research_knowledge():
		if r.has("vibration_install_tick"):
			out.append("vibration")
		if r.get("thruster_installed", false):
			out.append("thruster")
	if sim.has_method("get_salvage"):
		for part in sim.get_salvage(0).get("parts", []):
			if String(part["id"]) == "launch-nozzle" and part["cast"]:
				out.append("launch-nozzle")
	return out
