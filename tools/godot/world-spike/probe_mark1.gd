extends RefCounted

# The Generation-1 Prime probe, built from the owner's canonical reference sheets in
# assets/reference/probe/gen1-prime/canonical/ (the sheets themselves are not committed: this is a PUBLIC
# repo, so only derived figures live in code).
#
# The first version of this builder was a pale smooth capsule with four flat plates for radiators, and the
# owner rightly called it laughable. Four things were wrong, and they are the four things this file exists to
# get right:
#
#   1. VALUE. Sheet 07 is a near-black machine: machined alloy sits near 0.10 albedo, with bronze only on
#      fasteners and joints. The old palette ran 0.33-0.62 and read as white plastic in daylight.
#   2. THE LATTICE. The mid-body is an OPEN carbon-composite truss (sheet 07 panel 4) -- thin struts with
#      bronze nodes that you see straight through. The old version drew a solid box with four corner rails,
#      which is the one thing a truss is not.
#   3. THE FANS. The radiators are umbrella fans of radial mesh panels with metallic traces (sheet 07 panel
#      5), rear-mounted and swept back. The old version put four flat slabs amidships at the wrong angle --
#      the probe's most recognisable feature, and the one most worth getting right.
#   4. DENSITY. The drawing is covered in hardware. Bare primitives read as a toy at any palette, so modules
#      carry collar flanges, surface plates, conduit runs and greebles, all placed deterministically.
#
# Geometry is code rather than a mesh file so a dimension change is a reviewable diff that cannot drift from
# the drawing, and every run builds the same probe. build() returns named sockets, so gameplay attaches to a
# socket and never reaches into the node tree.
#
# This is still the BLOCKOUT gate of docs/MODELING_CHECKLIST.md. It is a far better blockout, not a production
# mesh: the panel breaks and surface language of sheet 07 need real texture work, which primitives cannot do.

# ------------------------------------------------------------------------------ canonical figures (sheet 03)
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

# +Z is rearward, so the nose sits at -7.90 and the tail at +7.90. This matches the collision envelope in
# types.hpp, which works in the simulation frame where +X is forward: sim +X maps to Godot -Z.
const NOSE_Z := -LENGTH_M * 0.5
const TAIL_Z := LENGTH_M * 0.5

# Modules interlock at their collars on the drawing, so they are laid out with a small overlap to land on
# 15.80 m exactly. Lengths are the sheet's own dimension table.
# Modelled parts take precedence over the procedural ones. Every build step below asks ProbeParts first and
# only draws primitives when no .glb is there, so art can land one file at a time.
const ProbeParts = preload("res://probe_parts.gd")

# Order is the exploded view's, sheet DSRP-01: telescope, computation core, REACTOR, instrument payload
# truss, material storage, propulsion, engine. The reactor used to sit AFT of the truss here, which put
# the truss amidships instead of behind the reactor and therefore put the radiator arrays -- which key
# design note 2 mounts to the central truss -- in the wrong place along the body.
const MODULES := [
	{"name": "optical_telescope", "length": 2.70, "radius": 0.60, "kind": "barrel"},
	{"name": "computation_core", "length": 2.10, "radius": 1.10, "kind": "drum"},
	{"name": "reactor_module", "length": 2.30, "radius": 1.10, "kind": "drum"},
	{"name": "instrument_payload", "length": 4.20, "radius": 1.05, "kind": "lattice"},
	{"name": "material_storage", "length": 2.40, "radius": 1.05, "kind": "drum"},
	{"name": "propulsion_module", "length": 2.80, "radius": 1.05, "kind": "engine"},
]

# Material families from canonical/07_materials_and_surface_detail.jpeg, assigned by physical family rather
# than by colour so a later production pass can swap a family wholesale. These are DARK on purpose.
# A note on the numbers, because they are NOT the sheet's own PBR values and should not be "corrected" back.
# Sheet 07 describes near-pure metals, and a metal has no diffuse response: all its light is reflected
# environment. The sheet's panels were rendered with full image-based lighting, which this spike does not
# have -- there is no reflection probe and the sky is a procedural gradient. Dropping the sheet's values in
# literally gives a probe that renders BLACK in every shot no matter how many lights are added, which cost a
# round of chasing light energies that were never the problem.
#
# So these keep the sheet's HUE and relative value order while lifting albedo and easing metallic far enough
# that diffuse shading carries the form. The probe still reads as dark machined alloy with bronze fittings,
# which is the point; when a reflection probe exists, these should move back toward sheet 07.
const FAMILY := {
	"machined_alloy": {"albedo": Color(0.190, 0.196, 0.208), "metallic": 0.62, "roughness": 0.44},
	"blasted_panel": {"albedo": Color(0.235, 0.240, 0.250), "metallic": 0.46, "roughness": 0.60},
	"ceramic_tile": {"albedo": Color(0.105, 0.106, 0.115), "metallic": 0.06, "roughness": 0.84},
	"composite": {"albedo": Color(0.130, 0.132, 0.145), "metallic": 0.22, "roughness": 0.55},
	"radiator_mesh": {"albedo": Color(0.330, 0.182, 0.112), "metallic": 0.40, "roughness": 0.66},
	"optics": {"albedo": Color(0.055, 0.050, 0.095), "metallic": 0.70, "roughness": 0.10},
	"engine_metal": {"albedo": Color(0.215, 0.180, 0.150), "metallic": 0.66, "roughness": 0.36},
	"bronze_accent": {"albedo": Color(0.520, 0.330, 0.150), "metallic": 0.70, "roughness": 0.36},
	"steel_joint": {"albedo": Color(0.270, 0.275, 0.285), "metallic": 0.60, "roughness": 0.32},
}


static func _material(family: String) -> StandardMaterial3D:
	var spec: Dictionary = FAMILY.get(family, FAMILY["machined_alloy"])
	var mat := StandardMaterial3D.new()
	mat.albedo_color = spec["albedo"]
	mat.metallic = float(spec["metallic"])
	mat.roughness = float(spec["roughness"])
	return mat


# --------------------------------------------------------------------------------------------- mesh helpers
static func _box_mesh(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


static func _cyl_mesh(radius: float, height: float, segments: int = 16) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = segments
	return m


static func _cone_mesh(top_r: float, bottom_r: float, height: float, segments: int = 18) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bottom_r
	m.height = height
	m.radial_segments = segments
	return m


static func _sphere_mesh(radius: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 10
	m.rings = 6
	return m


# Place a mesh. Rotation is in degrees. A CylinderMesh stands along +Y, so anything running along the spine
# is pitched 90 degrees about X; forgetting that fact caused most of the old builder's odd angles.
static func _put(parent: Node3D, mesh: Mesh, pos: Vector3, family: String,
		rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	inst.mesh = mesh
	inst.material_override = _material(family)
	inst.position = pos
	if rot_deg != Vector3.ZERO:
		inst.rotation_degrees = rot_deg
	parent.add_child(inst)
	return inst


# A strut between two points: trusses, ribs, booms and bracing. This is the workhorse, because the sheet's
# structure is overwhelmingly thin members running between nodes.
static func _strut(parent: Node3D, a: Vector3, b: Vector3, radius: float, family: String) -> void:
	var delta: Vector3 = b - a
	var length: float = delta.length()
	if length < 1e-4:
		return
	var inst := MeshInstance3D.new()
	inst.mesh = _cyl_mesh(radius, length, 6)
	inst.material_override = _material(family)
	var mid: Vector3 = a + delta * 0.5
	var dir: Vector3 = delta / length
	# Build a basis whose +Y runs down the strut, since that is the cylinder's own axis.
	var helper := Vector3.UP
	if absf(dir.dot(helper)) > 0.999:
		helper = Vector3.FORWARD
	var x_axis: Vector3 = helper.cross(dir).normalized()
	var z_axis: Vector3 = dir.cross(x_axis).normalized()
	inst.transform = Transform3D(Basis(x_axis, dir, z_axis), mid)
	parent.add_child(inst)


# Deterministic pseudo-random in 0..1. Greebles must land in the same place every run, or two playtest frames
# from the same seed would differ and the visual evidence would be worthless.
static func _rand(seed_value: int, index: int) -> float:
	var h: int = (seed_value * 73856093) ^ (index * 19349663)
	h = (h ^ (h >> 13)) * 1274126177
	return float(absi(h) % 100000) / 100000.0


# ------------------------------------------------------------------------------------------------ assemblies

# A collar flange where two modules meet: a raised ring with bolt heads. Sheet 01 shows one at every joint.
static func _collar(parent: Node3D, z: float, radius: float) -> void:
	_put(parent, _cyl_mesh(radius + 0.07, 0.14, 20), Vector3(0, 0, z), "machined_alloy", Vector3(90, 0, 0))
	for i in 12:
		var a: float = TAU * float(i) / 12.0
		_put(parent, _cyl_mesh(0.035, 0.06, 5),
			Vector3(cos(a) * (radius + 0.07), sin(a) * (radius + 0.07), z), "bronze_accent", Vector3(90, 0, 0))


# Surface hardware on a module's skin. Without it a module reads as a bare tube at any palette.
static func _greeble_drum(parent: Node3D, z0: float, length: float, radius: float, seed_value: int) -> void:
	var count: int = int(maxf(6.0, length * 7.0))
	for i in count:
		var a: float = _rand(seed_value, i * 3) * TAU
		var z: float = z0 + 0.12 + _rand(seed_value, i * 3 + 1) * maxf(0.01, length - 0.24)
		var w: float = 0.12 + _rand(seed_value, i * 3 + 2) * 0.30
		var h: float = 0.05 + _rand(seed_value, i * 7) * 0.09
		var fam: String = "blasted_panel" if _rand(seed_value, i * 11) > 0.33 else "ceramic_tile"
		var inst := _put(parent, _box_mesh(Vector3(w, h, w * 0.8)),
			Vector3(cos(a) * (radius + h * 0.5), sin(a) * (radius + h * 0.5), z), fam)
		inst.rotation_degrees = Vector3(0, 0, rad_to_deg(a))
	# Longitudinal conduit runs, which the sheet uses heavily to tie the modules together.
	for k in 3:
		var a2: float = TAU * (float(k) / 3.0) + 0.4
		_put(parent, _cyl_mesh(0.045, length * 0.9, 6),
			Vector3(cos(a2) * (radius + 0.05), sin(a2) * (radius + 0.05), z0 + length * 0.5),
			"bronze_accent", Vector3(90, 0, 0))


# An open carbon-composite truss: longerons, X-bracing and bronze nodes (sheet 07 panel 4). You can see
# through it, which is the point, and exactly what the old solid box destroyed.
static func _lattice(parent: Node3D, z0: float, length: float, radius: float) -> void:
	var bays: int = 7
	var bay: float = length / float(bays)
	var corners: Array = []
	for i in 4:
		var a: float = TAU * float(i) / 4.0 + PI * 0.25
		corners.append(Vector2(cos(a) * radius, sin(a) * radius))
	# Inner spine: the modules still need something to bolt to, but it is slim, not a filled section.
	_put(parent, _cyl_mesh(0.22, length, 10), Vector3(0, 0, z0 + length * 0.5), "ceramic_tile",
		Vector3(90, 0, 0))
	for b in bays + 1:
		var z: float = z0 + float(b) * bay
		for i in 4:
			var c: Vector2 = corners[i]
			var n: Vector2 = corners[(i + 1) % 4]
			_strut(parent, Vector3(c.x, c.y, z), Vector3(n.x, n.y, z), 0.035, "composite")
			_put(parent, _sphere_mesh(0.075), Vector3(c.x, c.y, z), "bronze_accent")
			_strut(parent, Vector3(c.x, c.y, z), Vector3(0, 0, z), 0.025, "composite")
		if b == bays:
			continue
		var z2: float = z + bay
		for i2 in 4:
			var c2: Vector2 = corners[i2]
			var n2: Vector2 = corners[(i2 + 1) % 4]
			_strut(parent, Vector3(c2.x, c2.y, z), Vector3(c2.x, c2.y, z2), 0.045, "composite")
			# Alternating hand, so the bracing reads as a real zig-zag rather than a repeated lean.
			if (b + i2) % 2 == 0:
				_strut(parent, Vector3(c2.x, c2.y, z), Vector3(n2.x, n2.y, z2), 0.028, "composite")
			else:
				_strut(parent, Vector3(n2.x, n2.y, z), Vector3(c2.x, c2.y, z2), 0.028, "composite")
	# Instrument packages slung inside the frame, as on sheet 04.
	for p in 3:
		var z3: float = z0 + bay * (1.4 + float(p) * 1.9)
		_put(parent, _box_mesh(Vector3(0.64, 0.46, 0.80)), Vector3(0.0, -0.44, z3), "blasted_panel")
		_put(parent, _cyl_mesh(0.13, 0.26, 10), Vector3(0.0, -0.72, z3), "optics")


# An umbrella radiator: radial mesh panels with bronze rib traces and arc stiffeners, on a swept spar.
# Sheet 05 deploys these at the rear. This is the probe's signature and was the worst of the old build.
# `roll_deg` tips the fan's plane about the body axis. That matters more than it sounds: built flat, the fans
# are broad from above and INVISIBLE from the side, while the sheet shows them broad in the side views and
# the top view both, and narrow only from the front. That is only true of a plane containing the long axis,
# canted roughly forty-five degrees -- the two fans forming a shallow V.
static func _fan_radiator(parent: Node3D, hub: Vector3, sweep_deg: float, roll_deg: float) -> void:
	var fan := Node3D.new()
	fan.position = hub
	fan.rotation_degrees = Vector3(0.0, sweep_deg, roll_deg)
	parent.add_child(fan)

	var span: float = RADIATOR_LENGTH_M * 0.5     # hub to rim
	var panels: int = 11
	var arc: float = deg_to_rad(166.0)            # a fan, not a full disc
	var start: float = -arc * 0.5

	_put(fan, _cyl_mesh(0.22, 0.30, 12), Vector3.ZERO, "machined_alloy", Vector3(0, 0, 90))
	_strut(fan, Vector3.ZERO, Vector3(-0.90, 0, 0), 0.08, "machined_alloy")

	for i in panels:
		var a0: float = start + arc * float(i) / float(panels)
		var a1: float = start + arc * float(i + 1) / float(panels)
		var mid: float = (a0 + a1) * 0.5
		var chord: float = span * (a1 - a0)
		var inst := _put(fan, _box_mesh(Vector3(span * 0.94, 0.012, chord * 0.92)),
			Vector3(cos(mid) * span * 0.5, 0.0, sin(mid) * span * 0.5), "radiator_mesh")
		inst.rotation_degrees = Vector3(0, -rad_to_deg(mid), 0)
		# The radial rib between panels: the metallic trace carrying the heat pipes.
		_strut(fan, Vector3(cos(a0) * 0.18, 0.0, sin(a0) * 0.18),
			Vector3(cos(a0) * span, 0.0, sin(a0) * span), 0.022, "bronze_accent")
	# Closing rib and two arc stiffeners, so the rim does not read as a torn edge.
	var last: float = start + arc
	_strut(fan, Vector3(cos(last) * 0.18, 0.0, sin(last) * 0.18),
		Vector3(cos(last) * span, 0.0, sin(last) * span), 0.022, "bronze_accent")
	for ring in [0.55, 0.88]:
		var r: float = span * float(ring)
		var steps: int = 14
		for s in steps:
			var b0: float = start + arc * float(s) / float(steps)
			var b1: float = start + arc * float(s + 1) / float(steps)
			_strut(fan, Vector3(cos(b0) * r, 0.0, sin(b0) * r), Vector3(cos(b1) * r, 0.0, sin(b1) * r),
				0.014, "bronze_accent")


# Solar collectors are NOT the thermal radiator fans. These two separate
# replaceable assemblies share the simulation's collision centres, which the
# existing coordinate bridge maps from sim (-0.94,0,+/-2.35) to Godot
# (0,+/-2.35,+0.94). The collar rotates around the PROBE axis, not the
# collector centre; otherwise the rendered panel would stay in place as its
# authoritative collision sphere orbits the hull.
#
# This is a deliberately compact procedural BLOCKOUT: real art and a complete
# panel-shaped collision envelope remain independent acceptance gates. Each
# panel section, roll motor and tilt motor has its own socket for upgrades.
static func _solar_collector(parent: Node3D, side: String, radial_y: float) -> Node3D:
	var module := Node3D.new()
	module.name = "solar_array_" + side
	module.position = Vector3(0, 0, 0.94)
	parent.add_child(module)

	var roll := Node3D.new()
	roll.name = "solar_tracker_roll"
	module.add_child(roll)
	var roll_socket := Node3D.new()
	roll_socket.name = "socket_roll_motor"
	roll.add_child(roll_socket)

	var tilt := Node3D.new()
	tilt.name = "solar_tracker_tilt"
	tilt.position = Vector3(0.0, radial_y, 0.0)
	roll.add_child(tilt)
	var tilt_socket := Node3D.new()
	tilt_socket.name = "socket_tilt_motor"
	tilt.add_child(tilt_socket)

	# This sparse collector fits approximately within each current 1 m
	# collision sample. Area and silhouette remain preliminary; the solver's
	# effective solar area is not inferred from these display primitives.
	_put(tilt, _cyl_mesh(0.16, 0.20, 12), Vector3.ZERO,
		"steel_joint", Vector3(90, 0, 0))
	for i in 4:
		var section := Node3D.new()
		section.name = "solar_panel_section_%02d" % i
		section.position = Vector3(-0.57 + 0.38 * float(i), 0.0, 0.0)
		tilt.add_child(section)
		var socket := Node3D.new()
		socket.name = "socket_component_panel_%02d" % i
		section.add_child(socket)
		_put(section, _box_mesh(Vector3(0.34, 0.025, 1.25)),
			Vector3.ZERO, "ceramic_tile")
		_put(section, _box_mesh(Vector3(0.035, 0.038, 1.28)),
			Vector3(0.0, 0.02, 0.0), "bronze_accent")
	_strut(tilt, Vector3(-0.76, 0, -0.67), Vector3(0.76, 0, -0.67),
		0.025, "machined_alloy")
	_strut(tilt, Vector3(-0.76, 0, 0.67), Vector3(0.76, 0, 0.67),
		0.025, "machined_alloy")
	return module


# A parabolic mesh dish on a mast, with a feed horn on a tripod (sheet 01, "RADIO ANTENNA").
static func _dish(parent: Node3D, base: Vector3) -> Vector3:
	var r: float = DISH_DIAMETER_M * 0.5
	var mast_h: float = 1.35
	_strut(parent, base, base + Vector3(0, mast_h, 0), 0.055, "machined_alloy")
	var centre: Vector3 = base + Vector3(0, mast_h + r * 0.35, -0.15)
	var hub := Node3D.new()
	hub.position = centre
	hub.rotation_degrees = Vector3(-62, 0, 0)
	parent.add_child(hub)
	var petals: int = 14
	for i in petals:
		var a0: float = TAU * float(i) / float(petals)
		var a1: float = TAU * float(i + 1) / float(petals)
		var mid: float = (a0 + a1) * 0.5
		var chord: float = r * (a1 - a0)
		var inst := _put(hub, _box_mesh(Vector3(r * 0.95, 0.015, chord * 0.9)),
			Vector3(cos(mid) * r * 0.5, 0.06, sin(mid) * r * 0.5), "ceramic_tile")
		inst.rotation_degrees = Vector3(0, -rad_to_deg(mid), 0)
		_strut(hub, Vector3(0, 0.02, 0), Vector3(cos(a0) * r, 0.10, sin(a0) * r), 0.012, "bronze_accent")
	_put(hub, _cyl_mesh(0.16, 0.16, 10), Vector3.ZERO, "machined_alloy")
	for i3 in 3:
		var a3: float = TAU * float(i3) / 3.0
		_strut(hub, Vector3(cos(a3) * r * 0.8, 0.05, sin(a3) * r * 0.8), Vector3(0, -0.78, 0), 0.013,
			"machined_alloy")
	_put(hub, _cyl_mesh(0.10, 0.22, 8), Vector3(0, -0.80, 0), "bronze_accent")
	return centre


# One manipulator: shoulder yoke, two bronze-jointed segments and a tool head (sheet 06).
static func _arm(parent: Node3D, root: Vector3, yaw_deg: float, down_deg: float) -> Vector3:
	var arm := Node3D.new()
	arm.position = root
	arm.rotation_degrees = Vector3(0, yaw_deg, 0)
	parent.add_child(arm)

	var seg: float = ARM_SEGMENT_M * 0.5
	_put(arm, _cyl_mesh(0.17, 0.26, 10), Vector3.ZERO, "steel_joint", Vector3(0, 0, 90))
	_put(arm, _sphere_mesh(0.13), Vector3.ZERO, "bronze_accent")

	var elbow := Vector3(seg * cos(deg_to_rad(down_deg)), -seg * sin(deg_to_rad(down_deg)), 0.0)
	_strut(arm, Vector3.ZERO, elbow, 0.075, "machined_alloy")
	_put(arm, _sphere_mesh(0.12), elbow, "bronze_accent")

	var wrist: Vector3 = elbow + Vector3(seg * 0.80, -seg * 0.86, 0.0)
	_strut(arm, elbow, wrist, 0.060, "machined_alloy")
	_put(arm, _sphere_mesh(0.10), wrist, "steel_joint")
	# Tool head: the drill cluster the mining tool attaches to.
	_put(arm, _cyl_mesh(0.11, 0.34, 10), wrist + Vector3(0.0, -0.20, 0.0), "steel_joint")
	_put(arm, _cone_mesh(0.03, 0.10, 0.22, 8), wrist + Vector3(0.0, -0.46, 0.0), "bronze_accent")
	return arm.position + wrist


# The inactive stations can use the real model's independent pivots. Keep
# the two native simulation-owned manipulators on the existing dynamic route.
static func _stowed_arm(parent: Node3D, root: Vector3, yaw_deg: float, down_deg: float) -> void:
	var part := ProbeParts.instance_part(parent, "manipulator_arm", root, Vector3(0, yaw_deg, 0))
	if part == null:
		_arm(parent, root, yaw_deg, down_deg)
		return
	var joints: Dictionary = ProbeParts.articulated_arm_nodes(part)
	var shoulder: Node3D = joints["shoulder"]
	var elbow: Node3D = joints["elbow"]
	var wrist: Node3D = joints["wrist"]
	# The model's first link rises ~10 degrees in its neutral pose.
	shoulder.rotate_z(deg_to_rad(-down_deg - 10.0))
	elbow.rotate_z(deg_to_rad(25.0))
	wrist.rotate_z(deg_to_rad(-20.0))

# The shoulder hardware at a manipulator station: yoke, bearing race and power feed. Always present, whether
# or not an arm is fitted there.
static func _arm_mount(parent: Node3D, root: Vector3) -> void:
	_put(parent, _cyl_mesh(0.21, 0.30, 12), root, "machined_alloy", Vector3(0, 0, 90))
	_put(parent, _cyl_mesh(0.24, 0.07, 12), root + Vector3(0, 0, 0.14), "bronze_accent", Vector3(0, 0, 90))
	_put(parent, _box_mesh(Vector3(0.30, 0.22, 0.26)), root + Vector3(0, 0.22, -0.10), "blasted_panel")


# The two arms the simulation owns. first_loop.gd stretches links 0..2 between the joint points the core
# solves for and plants mesh 3 on the tool tip, so this returns exactly four instances per arm and poses
# none of them. Materials follow sheet 07 panel 8: hardened steel links, bronze bearings.
static func build_manipulators(parent: Node3D) -> Array:
	var arms: Array = [[], []]
	for arm in 2:
		for i in 3:
			var link_r: float = 0.105 if i == 0 else (0.085 if i == 1 else 0.07)
			arms[arm].append(_put(parent, _cyl_mesh(link_r, 1.0, 10), Vector3.ZERO, "steel_joint"))
		arms[arm].append(_put(parent, _sphere_mesh(0.15), Vector3.ZERO, "bronze_accent"))
	return arms


# ------------------------------------------------------------------------------------------------- the build
# Builds the probe under `parent` and returns named sockets, so gameplay attaches to a socket rather than
# reaching into the node tree.
static func build(parent: Node3D) -> Dictionary:
	# The manifest reports what this build instanced, so the record starts empty for every build.
	ProbeParts.begin_build()
	var sockets: Dictionary = {}
	var z: float = NOSE_Z
	var overlap: float = 0.12
	var idx: int = 0

	# Where the module chain actually ends, accumulated as it is laid out. measured_extent() below returns
	# the canon constants and measures nothing -- comparing those to themselves is a check that cannot fail,
	# so the capture modes need a number that comes from the build itself (Codex #472).
	var hull_end: float = z
	for m in MODULES:
		var length: float = float(m["length"])
		var radius: float = float(m["radius"])
		var centre := Vector3(0, 0, z + length * 0.5)
		hull_end = z + length
		var module_name: String = String(m["name"])
		# A modelled module's origin sits on its forward mating face (docs/PROBE_MODEL_IMPORT.md), so it is
		# placed at the joint rather than at the centre the primitives use.
		if ProbeParts.instance_part(parent, module_name, Vector3(0, 0, z)) != null:
			sockets[module_name] = centre
			z += length - overlap
			idx += 1
			continue
		match String(m["kind"]):
			"barrel":
				# The optical telescope: a shrouded barrel with a coated aperture.
				_put(parent, _cyl_mesh(radius, length, 20), centre, "ceramic_tile", Vector3(90, 0, 0))
				_put(parent, _cyl_mesh(radius * 1.12, 0.22, 20), Vector3(0, 0, z + 0.14), "machined_alloy",
					Vector3(90, 0, 0))
				_put(parent, _cyl_mesh(radius * 0.86, 0.06, 20), Vector3(0, 0, z + 0.02), "optics",
					Vector3(90, 0, 0))
				_greeble_drum(parent, z, length, radius, 11)
			"lattice":
				_lattice(parent, z, length, radius)
			"engine":
				_put(parent, _cyl_mesh(radius, length * 0.72, 20), centre + Vector3(0, 0, -0.2),
					"engine_metal", Vector3(90, 0, 0))
				_greeble_drum(parent, z, length * 0.6, radius, 23)
			_:
				_put(parent, _cyl_mesh(radius, length, 20), centre, "blasted_panel", Vector3(90, 0, 0))
				_greeble_drum(parent, z, length, radius, 31 + idx * 7)
		_collar(parent, z, radius)
		sockets[String(m["name"])] = centre
		z += length - overlap
		idx += 1
	_collar(parent, TAIL_Z - 0.9, 1.05)

	# Forward optics cluster and the long particle sensor boom (sheet 01).
	sockets["optics"] = Vector3(0, 0, NOSE_Z)
	_put(parent, _cyl_mesh(0.26, 0.40, 12), Vector3(0.42, 0.34, NOSE_Z + 0.9), "optics", Vector3(90, 0, 0))
	_put(parent, _cyl_mesh(0.20, 0.34, 12), Vector3(-0.44, 0.30, NOSE_Z + 1.1), "optics", Vector3(90, 0, 0))
	var boom_root := Vector3(-0.55, 0.45, NOSE_Z + 0.6)
	var boom_tip := Vector3(-1.95, 1.30, NOSE_Z - 3.60)
	# docs/PROBE_MODEL_IMPORT.md advertises parts/particle_boom.glb as a drop-in replacement, and until now
	# nothing read it: the boom was always the two primitives below (Codex #472). A modelled boom is placed
	# at its ROOT, where it meets the hull, not at the tip -- the tip is where the sensor ends up, which is
	# a consequence of the part's own length, not a mounting point.
	if ProbeParts.instance_part(parent, "particle_boom", boom_root) == null:
		_strut(parent, boom_root, boom_tip, 0.035, "machined_alloy")
		_put(parent, _cyl_mesh(0.09, 0.26, 8), boom_tip, "bronze_accent")
	sockets["particle_boom"] = boom_tip

	# Radio dish on its mast, above the computation core.
	var dish_base := Vector3(0.0, 1.05, NOSE_Z + 3.4)
	if ProbeParts.instance_part(parent, "radio_dish", dish_base) != null:
		sockets["radio_dish"] = dish_base
	else:
		sockets["radio_dish"] = _dish(parent, dish_base)

	# The two umbrella radiators, rear-mounted and swept back, standing at the same places as the collision
	# envelope's radiator samples in types.hpp, so the picture and the physics describe one machine.
	var rad_z: float = 3.30
	sockets["radiator_port"] = Vector3(-1.20, 0.0, rad_z)
	sockets["radiator_starboard"] = Vector3(1.20, 0.0, rad_z)
	# Swept REARWARD, as the drawing has them: a yaw that turns the fan's opening direction toward +Z. An
	# earlier pass had them opening forward, which put the heat rejection surface in front of the reactor.
	if ProbeParts.instance_part(parent, "radiator_fan", Vector3(-1.20, -0.10, rad_z),
			Vector3(0.0, 205.0, 48.0)) == null:
		_fan_radiator(parent, Vector3(-1.20, -0.10, rad_z), 205.0, 48.0)
	if ProbeParts.instance_part(parent, "radiator_fan", Vector3(1.20, -0.10, rad_z),
			Vector3(0.0, -25.0, -48.0)) == null:
		_fan_radiator(parent, Vector3(1.20, -0.10, rad_z), -25.0, -48.0)
	sockets["radiator_hub"] = Vector3(0, 0, rad_z)

	# Independent SOLAR collectors, not aliases of the thermal radiators
	# above. These centres agree with #491's simulated top/bottom array
	# collision spheres at rest after (sim x,y,z)->Godot(y,z,-x).
	# Each module has a hull-spine roll bearing, an independently replaceable
	# tilt bearing and four replaceable collector section sockets.
	_solar_collector(parent, "dorsal", 2.35)
	_solar_collector(parent, "ventral", -2.35)
	sockets["solar_dorsal"] = Vector3(0, 2.35, 0.94)
	sockets["solar_ventral"] = Vector3(0, -2.35, 0.94)

	# The sheet shows four manipulator stations. The simulation owns TWO of them -- Port and Starboard -- and
	# draws those from its own joint solution every frame (build_manipulators below), so nothing static may be
	# drawn there or the probe would appear to have two arms in two places at once. The other two stations get
	# their shoulder hardware and a stowed arm folded against the hull: honest about what currently works, and
	# the obvious place for the upgrade that brings them online.
	var arm_z: float = NOSE_Z + 2.9
	for station in [Vector3(-0.95, -0.25, arm_z), Vector3(0.95, -0.25, arm_z)]:
		_arm_mount(parent, station)
	sockets["arm_port"] = Vector3(-0.95, -0.25, arm_z)
	sockets["arm_starboard"] = Vector3(0.95, -0.25, arm_z)
	_stowed_arm(parent, Vector3(-0.80, -0.30, arm_z + 1.5), 214.0, 68.0)
	_stowed_arm(parent, Vector3(0.80, -0.30, arm_z + 1.5), -34.0, 68.0)

	# Engine bell and the attitude thruster cluster around it.
	var bell_z: float = TAIL_Z - 0.55
	if ProbeParts.instance_part(parent, "engine_bell", Vector3(0, 0, bell_z)) == null:
		_put(parent, _cone_mesh(ENGINE_DIAMETER_M * 0.5, ENGINE_DIAMETER_M * 0.34, 1.10, 22),
			Vector3(0, 0, bell_z), "engine_metal", Vector3(90, 0, 0))
		_put(parent, _cyl_mesh(ENGINE_DIAMETER_M * 0.46, 0.10, 22), Vector3(0, 0, TAIL_Z - 0.02),
			"ceramic_tile", Vector3(90, 0, 0))
		for i4 in 6:
			var a4: float = TAU * float(i4) / 6.0
			_put(parent, _cyl_mesh(0.10, 0.30, 8),
				Vector3(cos(a4) * 1.18, sin(a4) * 1.18, TAIL_Z - 1.45), "bronze_accent", Vector3(90, 0, 0))
	sockets["engine"] = Vector3(0, 0, TAIL_Z)
	# Laid-out length of the module chain, for acceptance to hold against LENGTH_M. Not the probe's full
	# extent: the sensor boom reaches well forward of the nose, which is why this is the hull specifically.
	sockets["hull_length_m"] = hull_end - NOSE_Z

	return sockets


# What the built probe measures, for the visual test to hold against the sheet.
# The CANON figures, not measurements -- the name is historical. Acceptance must not compare these against
# LENGTH_M and call it a check: that compares a constant to itself. Use sockets["hull_length_m"], which the
# build produces, for anything that is meant to be able to fail.
static func measured_extent() -> Dictionary:
	return {
		"length_m": LENGTH_M,
		"body_width_m": MAX_BODY_WIDTH_M,
		"deployed_width_m": DEPLOYED_WIDTH_M,
		"height_m": MAX_HEIGHT_M,
	}
