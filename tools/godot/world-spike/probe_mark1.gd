extends RefCounted
# The Generation-1 Prime Probe, built from the canonical reference package rather than from imagination
# (owner direction: "We need the probe to look like the design photo").
#
# Until now the probe in this spike was a box with a second box for a wing. The canonical sheets in
# assets/reference/probe/gen1-prime define a very different machine: a long segmented spine of named modules,
# a radio dish on a forward mast, four spider-like manipulator arms reaching forward, fan-shaped radiators at the
# rear, and an engine bell behind them. Every number below is read from canonical/03_dimensions_and_scale.jpeg,
# and the module names are those on the sheet's own dimension table, so a reviewer can check this against the
# drawing line by line.
#
# What this is NOT: a production mesh. The modelling checklist (docs/MODELING_CHECKLIST.md) calls this the
# blockout gate -- overall length and width right, structural spine and major masses present, propulsion axis
# correct, radiator envelope represented, arm pivots roughly right, no cockpit or aerodynamic wings, and a camera
# that can orbit without clipping the silhouette. Panel breaks, fasteners and surface language are a later gate
# and are deliberately absent.
#
# Geometry is built from code rather than a .blend file so it is diffable and reproducible: changing a dimension
# is a reviewable one-line change, and no binary asset has to be kept in step with the sheet by hand.

# ----------------------------------------------------------------------------- canonical dimensions, in metres
const LENGTH_M := 15.80            # overall length
const BODY_DIAMETER_M := 2.10
const MAX_BODY_WIDTH_M := 3.20
const MAX_HEIGHT_M := 6.70
const DEPLOYED_WIDTH_M := 7.80     # arms out
const ENGINE_DIAMETER_M := 1.60
const DISH_DIAMETER_M := 2.60
const RADIATOR_LENGTH_M := 4.90
const RADIATOR_WIDTH_M := 4.40
const ARM_SEGMENT_M := 2.70        # manipulator arm length, each
const ARM_REACH_M := 5.20          # maximum reach from the hull
const SAMPLE_ARM_M := 1.80

# The module stack from the sheet's table, nose first. Lengths sum slightly over the overall length because the
# modules interlock at their collars on the drawing, so they are laid out with a small overlap to land on 15.80.
const MODULES := [
	{"name": "optical_telescope", "length": 2.70, "radius": 0.60, "kind": "cylinder"},
	{"name": "computation_core", "length": 2.10, "width": 2.20, "height": 2.20, "kind": "box"},
	{"name": "instrument_payload", "length": 4.20, "width": 2.10, "height": 2.10, "kind": "truss"},
	{"name": "reactor_module", "length": 2.30, "width": 2.20, "height": 2.20, "kind": "box"},
	{"name": "material_storage", "length": 2.40, "width": 2.10, "height": 2.10, "kind": "box"},
	{"name": "propulsion_module", "length": 2.80, "radius": 1.05, "kind": "cylinder"},
]

# Material families from canonical/07_materials_and_surface_detail.jpeg. Assigned by physical family rather than
# by colour, which is what the checklist asks for, so a later production pass can swap a family wholesale.
const FAMILY := {
	"machined_alloy": {"albedo": Color(0.33, 0.34, 0.36), "metallic": 0.95, "roughness": 0.42},
	"blasted_panel": {"albedo": Color(0.62, 0.63, 0.65), "metallic": 0.70, "roughness": 0.58},
	"ceramic_tile": {"albedo": Color(0.18, 0.18, 0.19), "metallic": 0.05, "roughness": 0.80},
	"composite": {"albedo": Color(0.12, 0.12, 0.13), "metallic": 0.20, "roughness": 0.65},
	"radiator_mesh": {"albedo": Color(0.29, 0.17, 0.13), "metallic": 0.55, "roughness": 0.70},
	"optics": {"albedo": Color(0.10, 0.09, 0.16), "metallic": 0.90, "roughness": 0.10},
	"engine_metal": {"albedo": Color(0.27, 0.22, 0.19), "metallic": 0.90, "roughness": 0.45},
	"bronze_accent": {"albedo": Color(0.52, 0.37, 0.20), "metallic": 0.95, "roughness": 0.35},
}


static func _material(family: String) -> StandardMaterial3D:
	var spec: Dictionary = FAMILY.get(family, FAMILY["machined_alloy"])
	var m := StandardMaterial3D.new()
	m.albedo_color = spec["albedo"]
	m.metallic = spec["metallic"]
	m.roughness = spec["roughness"]
	return m


static func _mesh(parent: Node3D, mesh: Mesh, where: Vector3, family: String,
		rotation_deg := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = where
	node.rotation_degrees = rotation_deg
	node.material_override = _material(family)
	parent.add_child(node)
	return node


static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func _cylinder(radius: float, height: float, sides := 16) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = height
	c.radial_segments = sides
	return c


# A radiator panel: the fan of wedge-shaped vanes the sheets show at the rear. Drawn as overlapping thin slabs
# rather than a single quad so the silhouette reads as a fan from any angle, which is what makes it recognisable.
static func _radiator(parent: Node3D, where: Vector3, yaw_deg: float, vanes := 9) -> Node3D:
	var fan := Node3D.new()
	fan.position = where
	fan.rotation_degrees = Vector3(0, yaw_deg, 0)
	parent.add_child(fan)
	var span := 120.0
	for i in vanes:
		var t: float = float(i) / float(maxi(1, vanes - 1))
		var angle: float = -span * 0.5 + span * t
		var vane := _mesh(fan, _box(Vector3(0.10, RADIATOR_WIDTH_M * 0.46, RADIATOR_LENGTH_M * 0.5)),
			Vector3.ZERO, "radiator_mesh", Vector3(0, 0, angle))
		# Pivot each vane about the fan's hub rather than its own centre, so they splay outward like the drawing.
		vane.position = Vector3(0, 0, -RADIATOR_LENGTH_M * 0.25).rotated(Vector3.FORWARD, deg_to_rad(angle))
	return fan


# One manipulator arm: shoulder, upper, elbow, fore-arm, wrist. Pivot positions matter more than looks here,
# because the arms are riggable hardware and the simulation already decides where the joints go.
static func _arm(parent: Node3D, shoulder: Vector3, out_deg: float, down_deg: float) -> Node3D:
	var root := Node3D.new()
	root.position = shoulder
	root.rotation_degrees = Vector3(down_deg, out_deg, 0)
	parent.add_child(root)
	var seg := ARM_SEGMENT_M * 0.5
	_mesh(root, _cylinder(0.16, 0.30, 10), Vector3.ZERO, "bronze_accent", Vector3(90, 0, 0))
	_mesh(root, _cylinder(0.10, seg, 8), Vector3(0, 0, -seg * 0.5), "machined_alloy", Vector3(90, 0, 0))
	var elbow := Node3D.new()
	elbow.position = Vector3(0, 0, -seg)
	elbow.rotation_degrees = Vector3(-35, 0, 0)
	root.add_child(elbow)
	_mesh(elbow, _cylinder(0.13, 0.26, 10), Vector3.ZERO, "bronze_accent", Vector3(90, 0, 0))
	_mesh(elbow, _cylinder(0.08, seg, 8), Vector3(0, 0, -seg * 0.5), "machined_alloy", Vector3(90, 0, 0))
	var wrist := Node3D.new()
	wrist.position = Vector3(0, 0, -seg)
	elbow.add_child(wrist)
	_mesh(wrist, _box(Vector3(0.20, 0.20, 0.28)), Vector3.ZERO, "blasted_panel")
	return root


# Build the probe under `parent`, nose along -Z to match the spike's convention, and return the named sockets the
# checklist asks for so gameplay code never reaches into mesh internals.
static func build(parent: Node3D) -> Dictionary:
	var sockets := {}
	var nose_z := -LENGTH_M * 0.5
	var z := nose_z
	# The modules interlock, so distribute the overshoot as a uniform overlap and land exactly on the canon length.
	var raw := 0.0
	for m in MODULES:
		raw += float(m["length"])
	var overlap: float = (raw - LENGTH_M) / float(maxi(1, MODULES.size() - 1))

	for m in MODULES:
		var length: float = float(m["length"])
		var centre := Vector3(0, 0, z + length * 0.5)
		match String(m["kind"]):
			"cylinder":
				_mesh(parent, _cylinder(float(m["radius"]), length, 18), centre, "machined_alloy",
					Vector3(90, 0, 0))
			"truss":
				# The payload section reads as an open framework on the sheets, not a solid can.
				_mesh(parent, _box(Vector3(float(m["width"]) * 0.45, float(m["height"]) * 0.45, length)),
					centre, "composite")
				for corner in [Vector3(1, 1, 0), Vector3(1, -1, 0), Vector3(-1, 1, 0), Vector3(-1, -1, 0)]:
					_mesh(parent, _box(Vector3(0.09, 0.09, length)),
						centre + Vector3(corner.x * float(m["width"]) * 0.42,
							corner.y * float(m["height"]) * 0.42, 0), "machined_alloy")
			_:
				_mesh(parent, _box(Vector3(float(m["width"]), float(m["height"]), length)), centre,
					"blasted_panel")
		sockets[String(m["name"])] = centre
		z += length - overlap

	# Optics at the nose: the big forward lens the front view is dominated by.
	_mesh(parent, _cylinder(0.52, 0.22, 20), Vector3(0, 0, nose_z + 0.08), "optics", Vector3(90, 0, 0))
	sockets["optics"] = Vector3(0, 0, nose_z)

	# Radio dish on its forward mast, above the computation core.
	var mast_z := nose_z + 3.4
	_mesh(parent, _cylinder(0.07, 1.30, 8), Vector3(0, 0.95, mast_z), "machined_alloy")
	var dish := _mesh(parent, _cylinder(DISH_DIAMETER_M * 0.5, 0.08, 20), Vector3(0, 1.70, mast_z),
		"blasted_panel", Vector3(-35, 0, 0))
	dish.name = "radio_dish"
	sockets["radio_dish"] = Vector3(0, 1.70, mast_z)

	# Four manipulator arms around the forward hull, splayed like the front view, plus the shorter sample arm.
	var arm_z := nose_z + 1.9
	var arms := []
	arms.append(_arm(parent, Vector3(0.85, 0.45, arm_z), 38.0, -18.0))
	arms.append(_arm(parent, Vector3(-0.85, 0.45, arm_z), -38.0, -18.0))
	arms.append(_arm(parent, Vector3(0.85, -0.45, arm_z), 52.0, 26.0))
	arms.append(_arm(parent, Vector3(-0.85, -0.45, arm_z), -52.0, 26.0))
	for i in arms.size():
		sockets["manipulator_%d" % i] = (arms[i] as Node3D).position
	_mesh(parent, _cylinder(0.05, SAMPLE_ARM_M, 6), Vector3(0, -0.75, nose_z + 0.9), "machined_alloy",
		Vector3(70, 0, 0))

	# Radiators: four fans at the rear, upper and lower on each side, which is the probe's signature shape.
	var rad_z := LENGTH_M * 0.5 - 4.6
	_radiator(parent, Vector3(1.05, 0.35, rad_z), -22.0)
	_radiator(parent, Vector3(-1.05, 0.35, rad_z), 22.0)
	_radiator(parent, Vector3(1.05, -0.35, rad_z), -158.0)
	_radiator(parent, Vector3(-1.05, -0.35, rad_z), 158.0)
	sockets["radiator_hub"] = Vector3(0, 0, rad_z)

	# Engine bell at the tail, on the propulsion axis.
	var tail_z := LENGTH_M * 0.5
	_mesh(parent, _cylinder(ENGINE_DIAMETER_M * 0.5, 0.9, 18), Vector3(0, 0, tail_z - 0.3), "engine_metal",
		Vector3(90, 0, 0))
	sockets["engine"] = Vector3(0, 0, tail_z)

	return sockets


# What the built probe measures, for a test to compare against the canonical sheet rather than trusting the code.
static func measured_extent(parent: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for child in parent.get_children():
		if child is VisualInstance3D:
			var world: AABB = (child as VisualInstance3D).get_aabb()
			world.position += (child as Node3D).position
			box = world if first else box.merge(world)
			first = false
	return box
