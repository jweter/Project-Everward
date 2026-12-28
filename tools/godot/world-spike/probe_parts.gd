extends RefCounted

# Part loading for the probe, so a modelled part can replace a procedural one without a code change.
#
# Owner direction, 2026-11-28: "I hope it can be modular so we can upgrade and build new bits and replace
# bits easy."
#
# The rule is one file per part and a fallback that always works. For every part the probe builds, this
# looks for res://parts/<name>.glb first and uses it if it is there; if it is not, the procedural builder in
# probe_mark1.gd draws that part as before. So:
#
#   * parts can arrive ONE AT A TIME -- there is no import day where everything must be ready at once;
#   * a missing, broken or half-finished file costs looks, never a running game;
#   * an upgrade tier is a new file (reactor_module_mk2.glb), not a re-model;
#   * the game keeps running for anyone who has not got the art, which matters in a public repository.
#
# The conventions a .glb has to follow -- metres, applied scale, +Y up and -Z forward, origin on the forward
# mating face, socket_* empties, sheet-07 material names -- are in docs/PROBE_MODEL_IMPORT.md. They are not
# style preferences: resolve() below reads socket nodes by name, and a part authored to a different origin
# will load and sit in the wrong place.

const PARTS_DIR := "res://parts"

# Which parts the CURRENT build actually instanced. The manifest used to infer this from the file being
# present and loadable, which is a different question: three names in PART_NAMES (manipulator_arm,
# particle_boom, solar_array) had no call to instance_part anywhere, so dropping a file in for one of them
# did nothing at all while the manifest announced it as modelled. Evidence that reports geometry the build
# never drew is worse than no evidence, because it is trusted (Codex #472). Recorded at the moment of
# instancing instead, so the manifest can only ever describe what was built.
static var _instanced: Dictionary = {}


# Called once at the start of a probe build, so a rebuild does not inherit the previous build's parts.
static func begin_build() -> void:
	_instanced.clear()

# Every part the probe is made of. The name is both the file stem and the key gameplay uses.
const PART_NAMES := [
	"optical_telescope",
	"computation_core",
	"instrument_payload",
	"reactor_module",
	"material_storage",
	"propulsion_module",
	"engine_bell",
	"radiator_fan",
	"radio_dish",
	"manipulator_arm",
	"particle_boom",
	"solar_array",
]


# Where a part's file would live. Kept in one place so the layout can change without hunting for string
# concatenation scattered through the build.
static func path_for(part_name: String) -> String:
	return "%s/%s.glb" % [PARTS_DIR, part_name]


# Is a modelled part available for this name? A part is only used when the file is actually loadable, not
# merely present: a truncated or mis-exported .glb must fall back rather than fail at build time.
static func has_part(part_name: String) -> bool:
	var path: String = path_for(part_name)
	if not ResourceLoader.exists(path):
		return false
	return ResourceLoader.load(path) is PackedScene


# Only accept the authored articulated arm shape when its real pivot chain
# and tool socket survived import. A loadable but broken GLB must not mark
# the manifest as modeled or masquerade as an upgrade.
static func articulated_arm_nodes(part: Node3D) -> Dictionary:
	var shoulder := part.find_child("joint_shoulder", true, false) as Node3D
	var elbow := part.find_child("joint_elbow", true, false) as Node3D
	var wrist := part.find_child("joint_wrist", true, false) as Node3D
	var mount := part.find_child("socket_mount", true, false) as Node3D
	var tool := part.find_child("socket_tool", true, false) as Node3D
	if shoulder == null or elbow == null or wrist == null or mount == null or tool == null:
		return {}
	if elbow.get_parent() != shoulder or wrist.get_parent() != elbow or tool.get_parent() != wrist:
		return {}
	if shoulder.is_ancestor_of(mount):
		return {}
	return {"shoulder": shoulder, "elbow": elbow, "wrist": wrist, "mount": mount, "tool": tool}

# Instance a modelled part under `parent`, or return null when there is none. The caller treats null as
# "draw it procedurally", which is what keeps the fallback honest: there is exactly one place that decides.
static func instance_part(parent: Node3D, part_name: String, origin: Vector3,
		rotation_deg: Vector3 = Vector3.ZERO) -> Node3D:
	if not has_part(part_name):
		return null
	var packed: PackedScene = ResourceLoader.load(path_for(part_name)) as PackedScene
	if packed == null:
		return null
	var node := packed.instantiate()
	if not (node is Node3D):
		# A .glb that imported as something other than a 3D scene is a broken export, not a part.
		node.queue_free()
		return null
	var part := node as Node3D
	if part_name == "manipulator_arm" and articulated_arm_nodes(part).is_empty():
		part.free()
		return null
	part.name = part_name
	part.position = origin
	if rotation_deg != Vector3.ZERO:
		part.rotation_degrees = rotation_deg
	parent.add_child(part)
	_instanced[part_name] = true
	return part


# The socket empties inside a loaded part, by name, in the part's own local space. Gameplay attaches to
# these rather than reaching into mesh internals, so a replacement part with the same sockets drops in
# without touching game code.
static func sockets_of(part: Node3D) -> Dictionary:
	var found: Dictionary = {}
	if part == null:
		return found
	var pending: Array = [part]
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		for child in node.get_children():
			pending.append(child)
		if node == part:
			continue
		var n: String = String(node.name)
		if n.begins_with("socket_") and node is Node3D:
			# Blender's nested modular hierarchy is root -> tracking rotor ->
			# replaceable-slot -> component -> mesh. A socket's own .position
			# is only its PARENT-local offset, not its mating point relative
			# to the probe part. Return consistent PART-local coordinates.
			found[n.substr(7)] = part.to_local((node as Node3D).global_position)
	return found


# What the build is actually made of, for the evidence file. A rendered shot cannot tell you whether it is
# showing a modelled part or the procedural stand-in, and the difference is the whole point of the import
# work, so every run records it.
static func manifest() -> Dictionary:
	var modelled: Array = []
	var procedural: Array = []
	var ignored: Array = []
	for part_name in PART_NAMES:
		var n: String = String(part_name)
		if _instanced.has(n):
			modelled.append(n)
		elif has_part(n):
			# The file is there and loads, and the build never asked for it. That is not a modelled part,
			# it is a part the builder has no route for -- the state that made this manifest lie before.
			ignored.append(n)
		else:
			procedural.append(n)
	return {
		"modelled": modelled,
		"procedural": procedural,
		"ignored": ignored,
		"modelled_count": modelled.size(),
		"ignored_count": ignored.size(),
		"total": PART_NAMES.size(),
	}
