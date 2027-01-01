extends Node3D
## The three dead sections still hanging on the wreck (docs/HULL_BURDEN_MK1.md): the
## engine bell, the crushed shield and the burst tank. While one is cut free its
## mounts glow and it sags; then it drops in the thin gravity, tumbles to the place
## on the basin floor where the salvage finds it, and the hull is that much leaner.
## Presentation only: native state says what is cut, and where it came to lie.
const HullDust := preload("res://earned_eye/hull_dust.gd")
const HullDetail := preload("res://earned_eye/hull_detail.gd")
const FLOOR_Y := -3.75
const GRAVITY := 0.35          # the real 0.12 m/s2 takes seven seconds: long for one look
const SETTLE_S := 0.9
## Where each one hangs, about the hull's centre: x starboard, y up, z aft.
## "turn" in degrees, "sag" is how far its cut end drops before it lets go.
const HUNG := {
	"main-engine":{"at":Vector3(0.05, -0.16, 1.50), "turn":Vector3(13, 184, 24), "sag":Vector3(0.0, -0.10, 0.10), "nod":14.0,
		"mounts":[Vector3(0.32, 0.20, 1.02), Vector3(-0.24, 0.20, 1.02), Vector3(0.04, -0.34, 1.02)]},
	"debris-shield":{"at":Vector3(1.02, 0.14, 0.20), "turn":Vector3(-8, 78, -11), "sag":Vector3(0.10, -0.08, 0.0), "nod":10.0,
		"mounts":[Vector3(0.80, 0.42, -0.25), Vector3(0.80, 0.38, 0.62), Vector3(0.80, -0.18, 0.58)]},
	"main-tankage":{"at":Vector3(0.02, 0.56, 1.37), "turn":Vector3(6, 84, 4), "sag":Vector3(0.0, -0.06, 0.12), "nod":9.0,
		"mounts":[Vector3(-0.34, 0.50, 1.02), Vector3(0.40, 0.50, 1.02)]},
}
var hull: Node3D
var salvage: Node3D
var parts := {}                # section id -> {"node", "state", "glow", "from", "t"}
var known := false
var cutting := ""
var progress := 0.0
var sparks: GPUParticles3D
var arc: OmniLight3D
var clock := 0.0

func mount(on: Node3D, wreck_salvage: Node3D) -> void:
	name = "HullBurden"
	hull = on
	salvage = wreck_salvage
	hull.add_child(self)
	for id in HUNG:
		var body: Node3D = salvage.hulks[id]["root"].get_child(0).duplicate()
		add_child(body)
		_weather(body)
		var glow := StandardMaterial3D.new()
		glow.albedo_color = Color(0.10, 0.08, 0.07)
		glow.metallic = 0.6
		glow.roughness = 0.6
		glow.emission_enabled = true
		glow.emission = Color(1.0, 0.36, 0.08)
		glow.emission_energy_multiplier = 0.0
		parts[id] = {"node":body, "state":"hung", "glow":glow, "stubs":_stubs(id, glow), "from":Transform3D.IDENTITY, "t":0.0}
		body.transform = hung(id, 0.0)
	sparks = salvage.sparks.duplicate()
	sparks.name = "ShedSparks"
	sparks.emitting = false
	add_child(sparks)
	arc = salvage.arc.duplicate()
	arc.light_energy = 0.0
	add_child(arc)

## Up here it wears the soot and dust of the hull it hangs on, not that of the basin floor.
static func _weather(body: Node3D) -> void:
	var worn := {}
	for m in body.find_children("*", "MeshInstance3D", true, false):
		var base := m.material_override as StandardMaterial3D
		if base != null:
			if not worn.has(base):
				worn[base] = base.duplicate()
				worn[base].albedo_color = Color(base.albedo_color.r*0.52, base.albedo_color.g*0.50, base.albedo_color.b*0.48)
			m.material_override = worn[base]
		if m.material_overlay != null:
			m.material_overlay = HullDust.coat(Transform3D.IDENTITY, 0.65, 1.7, 0.6)

## The struts it hung on. Cut short, they stay on the hull.
func _stubs(id: String, glow: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for at in HUNG[id]["mounts"]:
		var out := Vector3(at.x - 0.03, at.y, 0.0).normalized() if absf(at.z) < 0.98 else Vector3.BACK
		var side := out.cross(Vector3.UP).normalized()
		HullDetail._box(st, at, Vector3(0.05, 0.05, 0.13), Basis(side, out.cross(side), out), 0.006)
	st.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = glow
	add_child(node)
	return node

static func hung(id: String, loose: float) -> Transform3D:
	var h: Dictionary = HUNG[id]
	var turn: Vector3 = h["turn"] + Vector3(h["nod"]*loose, 0, h["nod"]*0.4*loose)
	return Transform3D(Basis.from_euler(Vector3(deg_to_rad(turn.x), deg_to_rad(turn.y), deg_to_rad(turn.z))), h["at"] + h["sag"]*loose)

## watched: somebody can look at the picture, so a piece waits to be seen falling.
func sync(core: Dictionary, watched: bool) -> void:
	cutting = String(core.get("cutting", ""))
	progress = float(core.get("progress", 0.0))
	for section in core.get("sections", []):
		var id := String(section["id"])
		if not parts.has(id):
			continue
		var p: Dictionary = parts[id]
		if not section["stripped"]:
			p["state"] = "hung"
			p["node"].show()
			p["node"].transform = hung(id, 0.0)
			p["glow"].emission_energy_multiplier = 0.0
			salvage.falling.erase(id)
		elif p["state"] == "hung":
			# One cut before this game was loaded has long come to rest.
			if known and watched and salvage.hulks[id]["at"].is_finite():
				p["state"] = "loose"
				p["t"] = 0.0
				p["glow"].emission_energy_multiplier = 3.6
				p["node"].transform = hung(id, 1.0)
				salvage.falling[id] = true
				salvage.hulks[id]["root"].hide()
			else:
				rest(id)
	known = not core.is_empty()

func waiting() -> String:
	for id in parts:
		if parts[id]["state"] == "loose":
			return id
	return ""

func let_go(id: String) -> void:
	parts[id]["from"] = parts[id]["node"].global_transform
	parts[id]["state"] = "falling"

## After a load nothing is on its way down.
func forget() -> void:
	known = false
	for id in parts:
		if parts[id]["state"] in ["falling", "loose"]:
			rest(id)

func rest(id: String) -> void:
	parts[id]["state"] = "gone"
	parts[id]["node"].hide()
	if salvage.falling.erase(id):
		salvage.hulks[id]["root"].show()

func _process(delta: float) -> void:
	clock += delta
	var hot: bool = cutting != "" and parts.has(cutting) and parts[cutting]["state"] == "hung"
	sparks.emitting = hot
	arc.light_energy = 0.0
	if hot:
		var p: Dictionary = parts[cutting]
		# It hangs firm until the last mount, then leans away from the hull.
		p["node"].transform = hung(cutting, smoothstep(0.55, 1.0, progress))
		p["glow"].emission_energy_multiplier = 0.6 + 3.0*progress
		var mounts: Array = HUNG[cutting]["mounts"]
		var at: Vector3 = mounts[mini(int(progress*mounts.size()), mounts.size() - 1)]
		sparks.position = at
		arc.position = at*1.12
		arc.light_energy = 1.1 + 0.25*sin(clock*7.0)
	for id in parts:
		var p: Dictionary = parts[id]
		if p["state"] in ["gone", "falling"] and p["glow"].emission_energy_multiplier > 0.0:
			p["glow"].emission_energy_multiplier = maxf(0.0, p["glow"].emission_energy_multiplier - delta*0.5)
		if p["state"] == "falling":
			fall(id, delta)

func fall(id: String, delta: float) -> void:
	var p: Dictionary = parts[id]
	p["t"] += delta
	var from: Transform3D = p["from"]
	var to: Transform3D = salvage.hulks[id]["root"].global_transform*salvage.hulks[id]["root"].get_child(0).transform
	var time := sqrt(2.0*maxf(from.origin.y - to.origin.y, 0.1)/GRAVITY)
	var u := clampf(p["t"]/time, 0.0, 1.0)
	var at := from.origin.lerp(to.origin, u)
	at.y = from.origin.y - (from.origin.y - to.origin.y)*u*u
	# It clears the hull sideways before it turns over.
	var turned := smoothstep(0.12, 1.0, u)
	var axis := Vector3(0.6, 0.2, 0.77).normalized()
	p["node"].global_transform = Transform3D(Basis(Quaternion(axis, TAU*turned))*Basis(Quaternion(from.basis.orthonormalized()).slerp(Quaternion(to.basis.orthonormalized()), turned)), at)
	if p["t"] >= time:
		rest(id)
