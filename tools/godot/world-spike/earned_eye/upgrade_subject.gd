extends RefCounted
## Which built thing an upgrade belongs to, and which pieces of it are new
## (docs/UPGRADE_REVEAL_MK1.md). It copies the geometry that already stands in the world,
## so what is shown is what is there. Reads only; the world is not touched.
const CrashSite := preload("res://earned_eye/crash_site.gd")
## Where the mirror field gains its rows: how many mirrors stood before each.
const FIELD := preload("res://earned_eye/mirror_field.gd").ROWS

## Nothing on a probe is farther from its middle than this. In orbit the arm's native points
## stay behind where it lifted off, and so does its drawing.
const REACH := 9.0

## id -> {whole: [nodes], fresh: [nodes], frame: Transform3D, name}. Empty when there is nothing to show.
static func find(host: Node, id: String) -> Dictionary:
	var ground: Node3D = host.crash_site
	var out := {}
	match id:
		"cache": out = built(ground.cache_visual, "Storage cache")
		"cache-wall": out = added(ground.cache_visual, [ground.cache_wall_visual], "Storage cache")
		"station": out = built(ground.station_visual, "Research station")
		"strong-press": out = added(ground.station_visual, [host.station_tools.press] if host.station_tools != null else [], "Research station").merged({"yaw":-2.75, "pitch":0.30})
		"reaction-cell": out = added(ground.station_visual, [host.station_tools.cell] if host.station_tools != null else [], "Research station")
		"sample-changer": out = added(ground.station_visual, [ground.changer_visual], "Research station")
		"fabricator": out = built(ground.fab_visual, "Fabricator")
		"recycler": out = added(ground.fab_visual, [ground.recycler_visual], "Fabricator")
		"bot": out = built(ground.bot2_visual if ground.bot2_visual.visible else ground.bot_visual, "Mining bot")
		"wide-tray": out = added(ground.bot_visual, [ground.bot_parts[CrashSite.BOT["id"]]["tray"]], "Mining bot")
		"track-rollers": out = added(ground.bot_visual, [ground.bot_parts[CrashSite.BOT["id"]].get("rollers")], "Mining bot")
		"insulated-lead": out = built(ground.lead_visual, "Charging lead")
		"scout": out = built(ground.scout_visual, "Survey bot")
		"furnace": out = built(host.sun_furnace, "Sun furnace")
		"tender": out = built(host.furnace_tender.bot, "Furnace tender")
		"gas-bottle": out = added(host.furnace_tender.jar, [host.furnace_tender.bottle], "Gas store")
		"tender-sled":
			out = added(host.furnace_tender.bot, [host.launch_gear.sled], "Furnace tender")
			out["whole"].append(host.launch_gear.sled)
		"launch-tank": out = built(host.launch_gear.tank, "Launch tank")
		"flyer": out = built(host.flyer, "Flyer")
		"weld", "float-ring", "builder", "dock", "digger", "probe", "freighter", "silo", "engine", "factory", "center", "module-foundry", "module-laboratory", "module-hangar", "module-observatory", "module-receiver", "ear", "child", "body": out = _orbit(host, id)
		"mirror-row-1", "mirror-row-2", "mirror-row-3", "mirror-row-4", "mirror-row-5": return _mirrors(host, int(id.right(1)))
		"yard-bot", "yard-spine", "yard-hold", "yard-port", "yard-starboard", "yard-cooler", "yard-refinery", "yard-bridge", "yard-engine", "yard-own", "refit", "makes", "swarm": out = _orbit(host, id)
		_:
			var fresh := on_probe(host, id)
			if not fresh.is_empty():
				out = probe(host, fresh)
				if out["fresh"].is_empty() and fresh.size() == 1 and fresh[0] != null:
					# The arm was not drawn here just now: show what it carries by itself.
					out = built(fresh[0], "On the arm")
			if id == "thruster" and not out.is_empty():
				# Its lines run round the whole hull: look at the tanks, from behind.
				out["spot"] = AABB(Vector3(-0.60, 0.50, 0.62), Vector3(1.26, 0.55, 0.36))
				out["tag"] = Vector3(0.48, 0.92, 0.785)
			if id == "launch-nozzle" and not out.is_empty():
				# Its pipes climb the hull: look at the bell, from low down.
				out["spot"] = AABB(Vector3(-0.30, -0.98, 0.04), Vector3(0.60, 0.36, 0.52))
				out["tag"] = Vector3(0.10, -0.80, 0.32)
				out["pitch"] = 0.02
			if id == "collector" and not out.is_empty() and not out["fresh"].is_empty():
				# A wing is seen from its own side, and from above, where its cells are.
				var wing := AABB()
				for item in meshes(out["fresh"][0], out["frame"]):
					var box := bounds(item)
					wing = box if wing.size == Vector3.ZERO else wing.merge(box)
				var side := signf(wing.get_center().x)
				out["yaw"] = side*PI*0.5 - side*(0.55 if wing.get_center().z > 0.0 else -0.55)
				out["pitch"] = 0.62
	if out.is_empty() or out["whole"].is_empty() or out["whole"][0] == null:
		return {}
	out["fresh"] = out["fresh"].filter(func(n): return n != null and n.is_inside_tree())
	return out if not out["fresh"].is_empty() or out.has("spot") else {}

## All the pieces to draw: {node, at, fresh}, and for a mirror field its mesh.
static func pieces(subject: Dictionary) -> Array[Dictionary]:
	if subject.has("items"):
		return subject["items"]
	var out: Array[Dictionary] = []
	var seen := {}
	for root in subject["fresh"]:
		for item in meshes(root, subject["frame"], subject.get("reach", INF)):
			item["fresh"] = true
			seen[item["node"]] = true
			out.append(item)
	for root in subject["whole"]:
		for item in meshes(root, subject["frame"], subject.get("reach", INF)):
			if not seen.has(item["node"]):
				item["fresh"] = false
				out.append(item)
	return out

static func built(root: Node3D, name: String) -> Dictionary:
	return {} if root == null else {"whole":[root], "fresh":[root], "frame":root.global_transform, "name":name}

static func added(root: Node3D, fresh: Array, name: String) -> Dictionary:
	return {} if root == null else {"whole":[root], "fresh":fresh, "frame":root.global_transform, "name":name}

## The probe as it stands, with its arms, and its stern once that is joined.
static func probe(host: Node, fresh: Array) -> Dictionary:
	var whole: Array = [host.wreck_model, host.native_arm]
	if host.brace_arm != null and host.sim != null and host.brace_arm.repaired(host.sim):
		whole.append(host.brace_arm)
	if host.free_flight != null and host.free_flight.aft != null and host.free_flight.docked():
		whole.append(host.free_flight.aft)
	var at: Transform3D = host.wreck_model.global_transform
	var frame := Transform3D(at.basis*host.initial_hull_basis.inverse(), at.origin).orthonormalized()
	var here := func(node: Node) -> bool: return node != null and not meshes(node, frame, REACH).is_empty()
	return {"whole":whole.filter(here), "fresh":fresh.filter(here), "frame":frame, "reach":REACH, "name":"Your probe"}

## The nodes on the probe that an upgrade gave it.
static func on_probe(host: Node, id: String) -> Array:
	var detail: Node3D = host.hull_detail
	var hardware: Node3D = host.installed_hardware
	if detail == null or detail.hull == null:
		return []
	var hull: Node3D = detail.hull
	match id:
		"drive": return [detail.tracks]
		"road-wheels": return detail.wheels.duplicate()
		"lens": return hull.eye_of(1)
		"scan-mirror": return hull.eye_of(2)
		"fine-scan": return hull.eye_of(3)
		"filter-red", "filter-green", "filter-blue": return hull.pane_of(id.trim_prefix("filter-"))
		"full-colour": return hull.eye_of(4)
		"fan-array": return [hull.fan]
		"starboard-arm": return [host.brace_arm]
		"bit", "hard-bit": return [host.native_arm.drill_head]
		"xrf": return [host.native_arm.xrf_attachment]
		"tray", "metrology", "screen", "vibration", "thruster", "launch-nozzle":
			return [hardware.parts.get(id)] if hardware != null and hardware.parts.has(id) else []
		"collector", "battery":
			return [hardware.newest(id)] if hardware != null else []
	return []

## The field is three clouds of copies; its rows are told apart by their place in the order.
static func _mirrors(host: Node, row: int) -> Dictionary:
	var field: Node3D = host.mirror_field
	var before := 0
	for n in range(row - 1):
		before += int(FIELD[n])
	var frame := Transform3D(Basis.IDENTITY, field.hearth)
	var items := meshes(host.sun_furnace, frame)
	for item in items:
		item["fresh"] = false
	for i in range(mini(field.standing(), before + int(FIELD[row - 1]))):
		for cloud in [field.posts, field.frames, field.glass]:
			var many: MultiMesh = cloud.multimesh
			items.append({"node":cloud, "mesh":many.mesh, "at":frame.affine_inverse()*cloud.global_transform*many.get_instance_transform(i), "fresh":i >= before})
	if field.standing() <= before:
		return {}
	# Seen past the furnace, so that the mirrors turn their bright faces to you.
	var way := Vector3.ZERO
	var beams: Array[Vector3] = []
	for item in items:
		if item["fresh"] and item["node"] == field.glass:
			var at: Vector3 = (item["at"] as Transform3D).origin
			beams.append(at)
			way += at
	return {"whole":[field], "fresh":[field], "items":items, "frame":frame, "name":"Mirror field", "yaw":atan2(-way.x, -way.z) + 0.5, "pitch":0.30, "beams":beams, "beam_to":Vector3(0, 0.17, 0)}

static func _orbit(host: Node, id: String) -> Dictionary:
	var fly: Node3D = host.free_flight
	if fly == null:
		return {}
	match id:
		"weld": return probe(host, fly.straps.duplicate()) if fly.aft != null else {}
		"float-ring":
			if fly.float_ring == null:
				return {}
			var it := added(fly.aft, [fly.float_ring], "Your engine").merged({"yaw":0.7, "pitch":0.22})
			it["spot"] = AABB(Vector3(-1.1, -1.1, 2.9), Vector3(2.2, 2.2, 1.9))
			return it
		"engine":
			if fly.aft == null:
				return {}
			var out := probe(host, [])
			# The bell was there all along: only its throat is new.
			out["spot"] = (out["frame"] as Transform3D).affine_inverse()*fly.aft.global_transform*AABB(Vector3(-0.6, -0.6, 2.9), Vector3(1.2, 1.2, 0.95))
			return out
		"dock": return built(fly.dock, "Space dock").merged({"yaw":-3.45, "pitch":0.16})
		"builder": return built(fly.dock.builder, "Builder") if fly.dock != null else {}
		"child": return built(fly.child.body, "A new probe") if fly.child != null else {}
		"body": return built(fly.skin.body, "Your new body") if fly.skin != null else {}
	if id == "swarm":
		return built(fly.shipyard.rack, "Your swarm").merged({"yaw":2.2, "pitch":0.14}, true) if fly.shipyard != null and fly.shipyard.rack != null else {}
	if id.begins_with("yard-"):
		var yard: Node3D = fly.shipyard
		if id in ["yard-own", "refit", "makes"]:
			return built(yard.own, "What the yard built" if id == "makes" else "Your own design").merged({"yaw":2.45, "pitch":0.16}, true) if yard != null and yard.own != null else {}
		if yard == null or yard.ship == null:
			return {}
		if id == "yard-bot":
			return built(yard.bot, "Builder bot").merged({"yaw":2.5, "pitch":0.12}, true)
		var lumps: Array = yard.ship.lumps.get(id.trim_prefix("yard-"), [])
		return added(yard.ship, lumps, "The heavy ship").merged({"yaw":2.45, "pitch":0.16}, true) if not lumps.is_empty() else {}
	var works: Node3D = fly.workers
	if works == null:
		return {}
	match id:
		"digger": return built(works.diggers[-1]["root"] if not works.diggers.is_empty() and works.diggers[-1].has("root") else null, "Digger")
		"probe": return built(works.leaving if works.leaving != null else works.at_work, "Survey probe")
		"factory": return built(works.hall, "Factory")
		"silo": return added(works.hall, [works.silos[-1]], "Factory") if works.hall != null and not works.silos.is_empty() else {}
		"center": return added(works.room, [works.room.parts[-1]], "Control center") if works.room != null and not works.room.parts.is_empty() else {}
		"module-foundry", "module-laboratory", "module-hangar", "module-observatory", "module-receiver":
			var at: int = works.boom.kinds.rfind(id.trim_prefix("module-")) if works.boom != null else -1
			return built(works.boom.standing[at], id.trim_prefix("module-").capitalize()) if at >= 0 else {}
		"ear": return built(works.dish, "Listening dish")
	return {}

## Every drawn mesh under a node, as {node, mesh or multimesh, at}: at is its place in frame.
## A node that is hidden inside what stands is left out; the outermost one is taken as shown.
static func meshes(root: Node, frame: Transform3D, reach := INF, top := true) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if root is Node3D and not top and not (root as Node3D).visible:
		return out
	if root is MeshInstance3D and (root as MeshInstance3D).mesh != null or root is MultiMeshInstance3D and (root as MultiMeshInstance3D).multimesh != null:
		if not (root as GeometryInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			var at := frame.affine_inverse()*(root as Node3D).global_transform
			if at.origin.length() < reach:
				out.append({"node":root, "at":at})
	for child in root.get_children():
		out.append_array(meshes(child, frame, reach, false))
	return out

static func bounds(item: Dictionary) -> AABB:
	var box: AABB = (item["mesh"] as Mesh).get_aabb() if item.has("mesh") else (item["node"] as GeometryInstance3D).get_aabb()
	return (item["at"] as Transform3D)*box

static func copy(item: Dictionary) -> GeometryInstance3D:
	var from: GeometryInstance3D = item["node"]
	var to: GeometryInstance3D
	if item.has("mesh"):
		to = MeshInstance3D.new()
		(to as MeshInstance3D).mesh = item["mesh"]
	elif from is MultiMeshInstance3D:
		to = MultiMeshInstance3D.new()
		(to as MultiMeshInstance3D).multimesh = (from as MultiMeshInstance3D).multimesh
	else:
		to = MeshInstance3D.new()
		(to as MeshInstance3D).mesh = (from as MeshInstance3D).mesh
		for i in (from as MeshInstance3D).get_surface_override_material_count():
			(to as MeshInstance3D).set_surface_override_material(i, (from as MeshInstance3D).get_surface_override_material(i))
	to.material_override = from.material_override
	to.material_overlay = from.material_overlay
	to.cast_shadow = from.cast_shadow
	to.transform = item["at"]
	return to
