extends Node3D
## What the fabricator adds to the research station: a press that pushes twice as hard, on the
## deck, and a glass cell for a hot spot in gas, on a stand of its own beside it. Shown only
## once built. Drawn only: neither can be touched or bumped into.
const PrimeArm := preload("res://earned_eye/prime_arm.gd")
const CrashSite := preload("res://earned_eye/crash_site.gd")
const FABRICATOR: String = CrashSite.FAB["id"]
## The kits turn about z; here that line stands up.
const UP := Basis(Vector3.RIGHT, -PI*0.5)

var press: Node3D
var cell: Node3D

func mount(ground: Node3D) -> void:
	name = "StationTools"
	ground.station_visual.add_child(self)
	var c: Vector3 = CrashSite.point(CrashSite.STATION["native"])
	var deck := c.y + 0.5*float(CrashSite.STATION["radius"]) + 0.018
	press = _press()
	press.position = Vector3(c.x - 0.105, deck, c.z - 0.080)
	add_child(press)
	cell = _cell(deck - float(ground.floor_surface_y))
	cell.position = Vector3(c.x - 0.33, float(ground.floor_surface_y), c.z - 0.02)
	add_child(cell)
	press.hide()
	cell.hide()

func sync(sim: Object) -> void:
	var fab: Dictionary = sim.get_fabricator(FABRICATOR) if sim != null and sim.has_method("get_fabricator") else {}
	press.visible = fab.get("strong_press", false)
	cell.visible = fab.get("reaction_cell", false)

static func _press() -> Node3D:
	var root := Node3D.new()
	root.name = "StrongPress"
	var out := PrimeArm.Parts.new()
	var alloy := out.of("alloy")
	alloy.box(Vector3(0, 0.010, 0), Vector3(0.112, 0.020, 0.086), Basis.IDENTITY, 0.6, 0.004)
	alloy.box(Vector3(0, 0.168, 0), Vector3(0.112, 0.030, 0.060), Basis.IDENTITY, 0.8, 0.006)
	for s: float in [-1.0, 1.0]:
		out.of("bright").pipe([Vector3(s*0.042, 0.015, 0), Vector3(s*0.042, 0.200, 0)], 0.0075, 0.8, 16)
		for y: float in [0.026, 0.148, 0.189]:
			var nut := out.of("bronze")
			nut.frame = Transform3D(UP, Vector3(s*0.042, y, 0))
			PrimeArm.hoop(nut, 0.0, 0.006, 0.0125, 0.010, 0.7, 6)
	# The ram and its cylinder, the die it comes down on, and the oil line.
	var bright := out.of("bright")
	bright.frame = Transform3D(UP, Vector3.ZERO)
	bright.turned([Vector3(0, 0.074, 0), Vector3(0.017, 0.074, 1), Vector3(0.018, 0.078, 1), Vector3(0.018, 0.092, 1), Vector3(0.010, 0.098, 1), Vector3(0.010, 0.158, 0)], 0.8, 28)
	bright.turned([Vector3(0.026, 0.020, 0), Vector3(0.026, 0.034, 1), Vector3(0.022, 0.040, 1), Vector3(0, 0.040, 0)], 0.7, 28)
	var dark := out.of("dark")
	dark.frame = Transform3D(UP, Vector3.ZERO)
	dark.turned([Vector3(0.024, 0.182, 0), Vector3(0.024, 0.232, 1), Vector3(0.020, 0.238, 1), Vector3(0, 0.238, 0)], 0.5, 28)
	out.of("hose").pipe([Vector3(0, 0.226, 0.022), Vector3(0.010, 0.228, 0.055), Vector3(0.050, 0.150, 0.062), Vector3(0.052, 0.020, 0.050)], 0.0045, 0.5, 8)
	PrimeArm.add_parts(out, root, "Press")
	return root

static func _cell(tall: float) -> Node3D:
	var root := Node3D.new()
	root.name = "ReactionCell"
	var out := PrimeArm.Parts.new()
	var alloy := out.of("alloy")
	alloy.box(Vector3(0, 0.014, 0), Vector3(0.16, 0.028, 0.16), Basis.IDENTITY, 0.5, 0.006)
	alloy.box(Vector3(0, tall*0.5, 0), Vector3(0.060, tall, 0.060), Basis.IDENTITY, 0.6, 0.008)
	alloy.box(Vector3(0, tall, 0), Vector3(0.150, 0.016, 0.150), Basis.IDENTITY, 0.8, 0.004)
	for i in 4:
		var way := Vector3(cos(TAU*i/4.0 + PI*0.25), 0, sin(TAU*i/4.0 + PI*0.25))
		out.of("bright").pipe([way*0.095 + Vector3(0, 0.026, 0), way*0.040 + Vector3(0, tall*0.55, 0)], 0.005, 0.6, 8)
	var brass := out.of("bronze")
	brass.frame = Transform3D(UP, Vector3(0, tall, 0))
	brass.turned([Vector3(0.050, 0.008, 0), Vector3(0.058, 0.008, 1), Vector3(0.058, 0.020, 1), Vector3(0.050, 0.022, 1)], 0.7, 40)
	brass.turned([Vector3(0.006, 0.142, 0), Vector3(0.012, 0.142, 1), Vector3(0.012, 0.152, 1), Vector3(0.007, 0.158, 1), Vector3(0, 0.158, 0)], 0.7, 20)
	# The hot plate on its post, inside; the gas bottle and its line, outside.
	var dark := out.of("dark")
	dark.frame = Transform3D(UP, Vector3(0, tall, 0))
	dark.turned([Vector3(0.006, 0.008, 0), Vector3(0.006, 0.052, 1), Vector3(0.026, 0.056, 1), Vector3(0.026, 0.062, 1), Vector3(0, 0.062, 0)], 0.5, 28)
	var gas := out.of("bright")
	gas.frame = Transform3D(UP, Vector3(0.0, tall*0.40, 0.066))
	gas.turned([Vector3(0, 0, 0), Vector3(0.018, 0.004, 0), Vector3(0.026, 0.016, 0), Vector3(0.026, 0.080, 0), Vector3(0.018, 0.094, 0), Vector3(0.008, 0.100, 1), Vector3(0.008, 0.112, 1), Vector3(0, 0.112, 0)], 0.8, 24)
	out.of("hose").pipe([Vector3(0, tall*0.40 + 0.110, 0.066), Vector3(0, tall*0.40 + 0.135, 0.085), Vector3(0.020, tall - 0.03, 0.090), Vector3(0.030, tall + 0.012, 0.060)], 0.004, 0.5, 8)
	PrimeArm.add_parts(out, root, "Cell")
	var bell := MeshInstance3D.new()
	bell.name = "CellGlass"
	var kit := PrimeArm.Parts.new().of("glass")
	kit.frame = Transform3D(UP, Vector3(0, tall, 0))
	var line: Array = [Vector3(0.051, 0.014, 0), Vector3(0.051, 0.092, 0)]
	for i in 9:
		var a := PI*0.5*(i + 1)/9.0
		line.append(Vector3(0.051*cos(a), 0.092 + 0.051*sin(a), 0))
	kit.turned(line, 0.5, 40)
	bell.mesh = kit.done()
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.74, 0.88, 0.94, 0.16)
	glass.roughness = 0.04
	glass.metallic_specular = 0.9
	glass.rim_enabled = true
	glass.rim = 0.8
	bell.material_override = glass
	bell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(bell)
	var spot := MeshInstance3D.new()
	spot.name = "HotSpot"
	var bead := SphereMesh.new()
	bead.radius = 0.011
	bead.height = 0.017
	spot.mesh = bead
	spot.position = Vector3(0, tall + 0.068, 0)
	var hot := StandardMaterial3D.new()
	hot.albedo_color = Color(0.25, 0.08, 0.03)
	hot.emission_enabled = true
	hot.emission = Color(1.0, 0.36, 0.10)
	hot.emission_energy_multiplier = 2.6
	spot.material_override = hot
	root.add_child(spot)
	return root
