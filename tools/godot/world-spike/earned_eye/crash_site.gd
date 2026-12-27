extends Node3D
## Bounded opening environment. Native collision spheres are authoritative.
## The surrounding shelf/ground meshes remain visual context, not a terrain solver.
const RADIUS:=0.06
const ROCKS := [
	{"id":"crash-rock-01","native":[7.8,-3.3,-2.6],"radius":0.85},
	{"id":"crash-rock-02","native":[8.6,2.4,-2.8],"radius":0.65},
	{"id":"crash-rock-03","native":[11.0,-4.0,-2.2],"radius":1.1},
	{"id":"crash-rock-04","native":[12.4,3.8,-2.9],"radius":0.75},
	{"id":"crash-rock-05","native":[15.0,-1.2,-2.7],"radius":0.9}
]
## Mine slice 1: one fixed bedrock knob the port processing tool can cut
## loose 0.100 kg samples from. Native deposit state is authoritative; the
## poses were verified against the native planner (tool-tip gap ~0.03 m at
## CUT_ANGLES, gripper wrist on the pickup point at PICKUP_ANGLES).
const OUTCROP := {
	"id":"crash-outcrop-a","native":[1.646,-2.033,-3.801],"radius":0.30,"remaining_kg":40.0,"legacy_kg":1.2,
	"cut_angles":[70.0,60.0,60.0],"pickup":[2.071,-1.578,-3.594],"pickup_angles":[85.0,60.0,20.0],
}
## Flight Recovery Mk I slice 5E: the hop destination. Outcrop D lies just
## past arm reach aft of the wreck (best tool-tip gap from the start pose
## 0.644 m against 0.55 m working reach), behind a rubble ridge under the tail
## that stops the ground drive at x ~ -0.164 m. A 0.80 m hop toward -X clears
## the ridge (1.85 cm at the start and landing poses, every array angle) and
## lands with D's face at the port tool tip at DEST.angles (gap ~0.03 m). Its
## gas is unknown until its first bake. Verified in specimen_native_smoke.cpp.
const DEST := {
	"id":"crash-outcrop-d","native":[-0.55,-2.00,-3.80],"radius":0.30,"remaining_kg":40.0,
	"angles":[90.0,90.0,20.0],"hop_x":-0.8,
}
## Outcrop E stands on the open basin floor, off the foot of the ramp. The wreck
## drives to it; the port arm's pose is worked out natively for wherever it
## parks (get_tool_work_pose). Its gas is unknown until its first bake.
const FLOOR := {
	"id":"crash-outcrop-e","native":[8.0,11.0,-3.80],"radius":0.35,"remaining_kg":40.0,
}
## Crags beyond the crash site, unknown until a basin survey resolves them
## (docs/BASIN_SURVEY.md). Native registers them only then; these copies draw
## the rock and check saves.
const CRAGS := [
	{"id":"crash-crag-g","native":[-9.0,20.5,-3.75],"radius":0.45,"remaining_kg":40.0,"glass":"blue"},
	{"id":"crash-crag-f","native":[20.0,40.0,-3.70],"radius":0.50,"remaining_kg":40.0,"glass":"green"},
	{"id":"crash-crag-h","native":[16.0,16.0,-3.75],"radius":0.50,"remaining_kg":40.0},
	{"id":"crash-crag-j","native":[6.0,27.0,-3.75],"radius":0.42,"remaining_kg":40.0,"glass":"green"},
	{"id":"crash-crag-k","native":[-12.0,37.0,-3.75],"radius":0.48,"remaining_kg":40.0,"glass":"blue"},
	# Beyond the rift: only a hop gets there (docs/RIFT_HOP_MK1.md).
	{"id":"crash-crag-m","native":[3.0,58.0,-3.75],"radius":0.52,"remaining_kg":40.0},
	{"id":"crash-crag-p","native":[18.0,62.0,-3.75],"radius":0.46,"remaining_kg":40.0},
	{"id":"crash-crag-u","native":[-5.0,61.0,-3.75],"radius":0.50,"remaining_kg":40.0,"glass":"red"},
]
## Sunk in the sand up to their tops: only the flyer, looking down, finds these
## (docs/FLYER_MK1.md). They are never counted among the rocks still to be found.
const SUNK := [
	{"id":"crash-crag-z","native":[25.0,27.0,-3.88],"radius":0.44,"remaining_kg":40.0,"glass":"green"},
	{"id":"crash-crag-x","native":[10.5,60.0,-3.88],"radius":0.44,"remaining_kg":40.0},
]
## Buried ice, the gas for a launch (docs/DEPARTURE_MK1.md). It is no crag: only
## an eye with all three filters tells it from the ground, so it is never counted
## among the rocks still to be found.
const SEAM := {"id":"crash-crag-w","native":[-3.0,30.0,-3.75],"radius":0.55,"remaining_kg":900.0}
## Tint of the coloured glass in a crag, to match what the survey reports.
## Invisible to a monochrome eye; plain once all three filters are mounted.
const GLASS_COLOUR := {"red":Color(0.42,0.25,0.19),"green":Color(0.29,0.34,0.255),"blue":Color(0.275,0.315,0.375)}
const RIDGE := {"id":"crash-ridge-aft","native":[-6.80,0.0,-2.79],"radius":1.30}
## Mine slice 3: the storage cache site. Built natively from drilled rock;
## the tool tip sits ~0.03 m from its sphere at CACHE_ANGLES (verified in
## specimen_native_smoke.cpp).
const CACHE := {
	"id":"crash-cache-a","native":[2.737,-2.095,-3.845],"radius":0.30,"angles":[55.0,60.0,40.0],
}
## Mine slice 4: the research station, built beside the cache from cache rock.
## The tool tip sits ~0.03 m from its sphere at ANGLES and the gripper wrist
## is on the bench point at BENCH_ANGLES (both verified natively in
## specimen_native_smoke.cpp). Test portions rest on the bench.
const STATION := {
	"id":"crash-station-a","native":[3.153,-1.294,-3.746],"radius":0.25,"angles":[65.0,30.0,60.0],
	"bench":[3.263,-1.355,-3.332],"bench_angles":[75.0,30.0,0.0],
}
## Mine slice 5: the first worker bot, a small tracked miner. It is built at
## the station (same arm pose) and drives dock -> cache stop -> outcrop stop.
## The route clears every body by the native rule (verified in
## specimen_native_smoke.cpp).
const BOT := {
	"id":"crash-bot-01","radius":0.12,
	"route":[2.86,-2.93,-3.65, 2.80,-2.53,-3.65, 1.70,-2.49,-3.65],
	## Mine slice 7: its stop at outcrop B (north side, clear of the scout's routes).
	"b_stop":[5.45,-3.40,-3.65],
	## Mine slice 10: its stop at outcrop C (south side, clear of the scout's stop).
	"c_stop":[6.3,-2.52,-3.65],
}
## Mine slice 12: a second miner with its own dock, cache stop (north-east
## side of the cache) and a stop on the north side of outcrop C. It starts
## at C, so the first miner can keep working A or B. Verified in
## specimen_native_smoke.cpp.
const BOT2 := {
	"id":"crash-bot-02","radius":0.12,
	"route":[3.55,-1.45,-3.65, 3.113,-1.813,-3.65, 6.3,-1.50,-3.65],
}
## Mine slice 6: a light survey bot. It is built at the station, needs no
## drill bit, and makes one trip: dock -> cache stop -> survey stop beside an
## unseen site. Native state registers the site as outcrop B only once the
## survey finishes; until then nothing here is drawn or known. Route and site
## verified in specimen_native_smoke.cpp. The site stays on the open floor on
## the arm's side, clear of the rock spine under the wreck.
const SCOUT := {
	"id":"crash-scout-01","radius":0.12,
	"route":[3.75,-2.20,-3.65, 3.07,-2.40,-3.65, 5.153,-3.635,-3.65],
	"site":{"id":"crash-outcrop-b","native":[5.6,-3.9,-3.80],"radius":0.35},
	## Mine slice 10: once B is found, the parked scout can be sent farther
	## to a second unseen site (same dock and cache stop, a new survey stop).
	"next_site":{"id":"crash-outcrop-c","native":[6.3,-2.0,-3.80],"radius":0.35},
	"next_stop":[5.784,-2.064,-3.65],
}
## Mine slice 8: the fabricator, built beside the station from cache rock.
## It turns rock proven hard (a lot that survived the 750 N crush) into
## upgrades. The tool tip sits ~0.03 m from its sphere at ANGLES (verified in
## specimen_native_smoke.cpp); the site is clear of every route and pickup.
const FAB := {
	"id":"crash-fab-a","native":[2.451,-1.324,-3.773],"radius":0.25,"angles":[75.0,40.0,60.0],
}
var collision_visuals: Dictionary={}
var fab_visual: Node3D
var recycler_visual: Node3D
var recycler_jaw: MeshInstance3D
var lead_visual: Node3D
var fab_ram: MeshInstance3D
var fab_lamp: MeshInstance3D
var cache_wall_visual: Node3D
var scout_visual: Node3D
var scout_dish: Node3D
var scout_load: MeshInstance3D
var scout_lamp: MeshInstance3D
var scout_heading: float=0.0
var outcrop_b_visual: MeshInstance3D
var scout_light: OmniLight3D
var survey_beacon: Node3D
var beam: OmniLight3D
# Bright enough to be found from the wreck. Seen from a worker's mast, right beside them, they are turned down.
## The three buildings of the crash site in the order they are built, with the
## Recovery button that starts each. Their places are fixed: the arm must reach them.
const BUILDINGS := [
	{"id":"crash-cache-a","name":"Storage cache","job":"Build the storage cache","kind":"build","button":"cache_build_button","native":CACHE["native"],"radius":CACHE["radius"],"seconds":60.0},
	{"id":"crash-station-a","name":"Research station","job":"Build the research station","kind":"station","button":"station_build_button","native":STATION["native"],"radius":STATION["radius"],"seconds":90.0},
	{"id":"crash-fab-a","name":"Fabricator","job":"Build the fabricator","kind":"fabricator","button":"fab_build_button","native":FAB["native"],"radius":FAB["radius"],"seconds":120.0},
]
const SCOUT_LIGHT := 1.4
const BEACON_LIGHT := 0.8
const UP_CLOSE := 0.08
var outcrop_c_visual: MeshInstance3D
var bot_visual: Node3D
var bot_drill: Node3D
var bot_load: MeshInstance3D
var bot_lamp: MeshInstance3D
var bot_heading: float=0.0
var bot_parts: Dictionary={}
var bot2_visual: Node3D
var station_visual: Node3D
var changer_visual: Node3D
var station_lamp: MeshInstance3D
var cache_visual: Node3D
var cache_fill: MeshInstance3D
var outcrop_visual: MeshInstance3D
var shelves: Dictionary={}
## The natural arch every shelf grows out of.
var arch: MeshInstance3D
var ice_seam: Node3D
var floor_surface_y: float=-3.75
var from_air:=false   # the player looks down from the flyer

## Rock on the basin floor the wreck drives to: worked from wherever it parks.
static func floor_rocks() -> Array:
	return [FLOOR]+CRAGS+SUNK+[SEAM]

## Every rock the drill can work, in the order the game meets them.
static func rock_ids() -> Array:
	return [OUTCROP["id"],SCOUT["site"]["id"],SCOUT["next_site"]["id"],DEST["id"]]+floor_rocks().map(func(r): return r["id"])

## "outcrop E", "crag F": the plain name of a registered rock.
static func rock_name(id: String) -> String:
	if id==SEAM["id"]:
		return "the ice seam"
	for kind in ["outcrop","crag"]:
		if id.begins_with("crash-%s-"%kind):
			return kind+" "+id.right(1).to_upper()
	return id

## Metres, for a rock on the basin floor; 0 for any other.
static func rock_radius(id: String) -> float:
	for rock in floor_rocks():
		if rock["id"]==id:
			return float(rock["radius"])
	return 0.0

static func glass_of(id: String) -> String:
	for rock in CRAGS+SUNK:
		if rock["id"]==id:
			return String(rock.get("glass",""))
	return ""

static func crag_colour(id: String) -> Color:
	if id==SEAM["id"]:
		return Color(0.44,0.47,0.49)
	return GLASS_COLOUR.get(glass_of(id),Color(0.35,0.315,0.29))

## The building to put up next, or empty. The cache is only named once NEXT asks for it.
static func next_building(sim: Object) -> Dictionary:
	for site in BUILDINGS:
		if sim.get_body_center(site["id"]).is_empty():
			return {} if site["id"]==CACHE["id"] else site
	return {}

static func point(p: Array) -> Vector3:
	return Vector3(p[1],p[2],-p[0])

func seed_native(sim: Object) -> bool:
	for rock in ROCKS:
		var p: Array=rock["native"]
		if not sim.add_sphere_body(rock["id"],p[0],p[1],p[2],rock["radius"]):
			return false
	return true

# New games, and checkpoints saved before the outcrop existed, gain the same
# untouched outcrop. A save that already has it keeps its own native state.
## Mine slice 2 authors the outcrop at bulk size; a slice-1 save's 1.2 kg
## outcrop grows once to it, keeping every cut already taken.
static func seed_outcrop(sim: Object) -> bool:
	var existing: Dictionary=sim.get_outcrop(OUTCROP["id"])
	if not existing.is_empty():
		var total: float=float(existing["remaining_kg"])+float(existing["extracted_kg"])
		if is_equal_approx(total,float(OUTCROP["legacy_kg"])):
			return sim.grow_opening_outcrop(OUTCROP["id"],OUTCROP["remaining_kg"])
		return true
	var p: Array=OUTCROP["native"]
	return sim.add_opening_outcrop(OUTCROP["id"],p[0],p[1],p[2],OUTCROP["radius"],OUTCROP["remaining_kg"])

## Slice 5E: new games, and checkpoints saved before it, gain outcrop D and
## the aft ridge. Each is registered only where it fits: an older save whose
## probe already sits on the ridge keeps going without it (native refuses the
## overlap), and a save that has them keeps its own native state.
static func seed_destination(sim: Object) -> bool:
	if sim.get_outcrop(DEST["id"]).is_empty():
		var d: Array=DEST["native"]
		sim.add_opening_outcrop(DEST["id"],d[0],d[1],d[2],DEST["radius"],DEST["remaining_kg"])
	if sim.get_outcrop(FLOOR["id"]).is_empty():
		var e: Array=FLOOR["native"]
		sim.add_opening_outcrop(FLOOR["id"],e[0],e[1],e[2],FLOOR["radius"],FLOOR["remaining_kg"])
	if sim.get_body_center(RIDGE["id"]).size()!=3:
		var r: Array=RIDGE["native"]
		sim.add_opening_ridge(RIDGE["id"],r[0],r[1],r[2],RIDGE["radius"])
	return true

# One shared rock surface (rock_material.gd). Procedural colour is artistic,
# not scientific evidence, and never changes collision.
const Surfaces=preload("res://earned_eye/surfaces.gd")
const HullMaterials=preload("res://earned_eye/hull_materials.gd")
const HullDust=preload("res://earned_eye/hull_dust.gd")
const HullDetail=preload("res://earned_eye/hull_detail.gd")
const RockMaterial=preload("res://earned_eye/rock_material.gd")
const RockArch=preload("res://earned_eye/rock_arch.gd")
const IceSeam=preload("res://earned_eye/ice_seam.gd")
func material(color: Color, dust: float=0.8, carve: float=0.0, carve_scale: float=1.0) -> ShaderMaterial:
	return RockMaterial.make(color,dust,carve,carve_scale)

# Worker machines are made, not mined: plain machined or painted metal, so
# they read apart from the rock they stand on.
static func machined(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=color
	m.metallic=metallic
	m.roughness=roughness
	# Plates, seams, fasteners and handling wear, then the basin's dust on top.
	m=HullMaterials.detailed(m,"machine",256)
	m.next_pass=_grime()
	return m

static var _grime_coat: ShaderMaterial
static func _grime() -> ShaderMaterial:
	if _grime_coat==null:
		_grime_coat=HullDust.coat(Transform3D.IDENTITY,0.0,6.0)
	return _grime_coat

## A box with worn edges: nothing machined has a knife edge for long.
static func edged_box(size: Vector3) -> ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	HullDetail._box(st,Vector3.ZERO,size,Basis.IDENTITY,minf(0.006,minf(size.x,minf(size.y,size.z))*0.18))
	st.generate_normals()
	return st.commit()

## One crawler track: a rounded loop with a cleat every couple of centimetres.
static func crawler_mesh(size: Vector3) -> ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var r:=size.y*0.5-0.004
	var flat:=size.z-size.y
	var length:=2.0*flat+TAU*r
	var cleats:=roundi(length/0.021)
	for i in range(cleats):
		var s:=length*i/cleats
		var at:=Vector3.ZERO
		var turn:=0.0
		if s<flat:
			at=Vector3(0,-r,s-flat*0.5)
		elif s<flat+PI*r:
			turn=(s-flat)/r
			at=Vector3(0,-r*cos(turn),flat*0.5+r*sin(turn))
		elif s<2.0*flat+PI*r:
			turn=PI
			at=Vector3(0,r,flat*0.5-(s-flat-PI*r))
		else:
			turn=PI+(s-2.0*flat-PI*r)/r
			at=Vector3(0,-r*cos(turn),-flat*0.5+r*sin(turn))
		var basis:=Basis(Vector3.RIGHT,-turn)
		HullDetail._box(st,at,Vector3(size.x,0.005,0.019),basis,0.001)
		HullDetail._box(st,at+basis*Vector3(0,-0.004,0),Vector3(size.x*0.92,0.005,0.005),basis,0.001)
	HullDetail._box(st,Vector3.ZERO,Vector3(size.x*0.6,size.y*0.62,flat+r),Basis.IDENTITY,0.004)
	st.generate_normals()
	return st.commit()

func box_mesh(parent: Node3D, label: String, center: Vector3, dimensions: Vector3, mat: Material) -> MeshInstance3D:
	var node:=MeshInstance3D.new()
	node.name=label
	node.mesh=edged_box(dimensions)
	node.material_override=mat
	parent.add_child(node)
	node.position=center
	return node

# A closed, faceted rock prism, constrained to the previously verified box.
# Rings are ordered clockwise from above (Godot front-face convention).
# Flat caps retain exact contact planes; the intermediate ring gives a
# fractured profile without expanding into the native acquisition path.
func fracture_ring(half: Vector3, y: float, cut: float, waist: float) -> PackedVector3Array:
	var x:=half.x
	var z:=half.z
	var a:=x*cut
	var b:=z*cut
	return PackedVector3Array([
		Vector3(-x+a,y,-z*waist),Vector3(x-a,y,-z),
		Vector3(x,y,-z+b),Vector3(x,y,z-b),
		Vector3(x-a,y,z*waist),Vector3(-x+a,y,z),
		Vector3(-x,y,z-b),Vector3(-x,y,-z+b)
	])

func triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)

func fractured_mesh(label: String, center: Vector3, dimensions: Vector3, mat: Material) -> MeshInstance3D:
	var half:=dimensions*0.5
	var rings: Array[PackedVector3Array]=[
		fracture_ring(half,-half.y,0.21,0.78),
		fracture_ring(half*Vector3(1.0,1.0,0.83),half.y*0.19,0.32,0.91),
		fracture_ring(half,half.y,0.35,0.70)
	]
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in range(8):
		var j: int=(i+1)%8
		triangle(st,Vector3(0,-half.y,0),rings[0][j],rings[0][i])
		triangle(st,Vector3(0,half.y,0),rings[2][i],rings[2][j])
		for k in range(2):
			triangle(st,rings[k][i],rings[k][j],rings[k+1][j])
			triangle(st,rings[k][i],rings[k+1][j],rings[k+1][i])
	st.generate_normals()
	var node:=MeshInstance3D.new()
	node.name=label
	node.mesh=st.commit()
	node.material_override=mat
	add_child(node)
	node.position=center
	return node

func build(sources: Array) -> void:
	var ground:=material(Color(0.24,0.215,0.19),1.0)
	var shelf_mat:=material(Color(0.38,0.33,0.285),0.35)
	# Keep the visual basin below the lowest authored specimen, rather than
	# intersecting the original native coordinate volume.
	for source in sources:
		floor_surface_y=minf(floor_surface_y,point(source["position"]).y-RADIUS-0.18)
	box_mesh(self,"BasinFloor",Vector3(0,floor_surface_y-0.20,0),Vector3(80,0.4,80),ground)
	# A stepped fractured outcrop. Each fixed shelf supports the original
	# specimen sphere at its exact lower tangent. These shelves are not
	# native collision geometry; don't use them to claim physical support.
	for source in sources:
		var center:=point(source["position"])
		var shelf:=fractured_mesh("Shelf_"+source["id"],center+Vector3(-0.15,-RADIUS-0.03,0),Vector3(0.34,0.06,0.08),shelf_mat)
		shelves[source["id"]]=shelf
	# One grounded rock mass behind every shelf, outside the specimen volume.
	# Never shift the native specimen to make the artwork fit.
	arch=RockArch.new()
	add_child(arch)
	var arch_rock:=material(Color(0.37,0.325,0.295),0.75)
	arch_rock.set_shader_parameter("beds",0.7)
	arch.build(floor_surface_y,arch_rock)

	# The outcrop is visible native collision geometry, like the rocks: a
	# partly buried bedrock knob whose sphere is the authoritative envelope.
	outcrop_visual=MeshInstance3D.new()
	outcrop_visual.name="CrashOutcropA"
	var knob:=SphereMesh.new()
	knob.radius=OUTCROP["radius"]
	knob.height=2.0*OUTCROP["radius"]
	knob.radial_segments=24
	knob.rings=12
	outcrop_visual.mesh=knob
	outcrop_visual.material_override=material(Color(0.40,0.30,0.20),0.25,0.05,5.0)
	add_child(outcrop_visual)
	outcrop_visual.position=point(OUTCROP["native"])
	outcrop_visual.hide()
	build_cache_visual()
	build_station_visual()
	build_fab_visual()
	build_bot_visual()
	build_scout_visual()
	# Outcrop B: drawn only once native state has registered it.
	outcrop_b_visual=MeshInstance3D.new()
	outcrop_b_visual.name="SurveyedOutcropB"
	var knob_b:=SphereMesh.new()
	knob_b.radius=SCOUT["site"]["radius"]
	knob_b.height=2.0*SCOUT["site"]["radius"]
	knob_b.radial_segments=24
	knob_b.rings=12
	outcrop_b_visual.mesh=knob_b
	outcrop_b_visual.material_override=material(Color(0.25,0.28,0.33),0.25,0.06,5.0)
	add_child(outcrop_b_visual)
	outcrop_b_visual.position=point(SCOUT["site"]["native"])
	outcrop_b_visual.hide()
	# Outcrop C (mine slice 10): a pale, glassy-grey insulator rock.
	outcrop_c_visual=MeshInstance3D.new()
	outcrop_c_visual.name="SurveyedOutcropC"
	var knob_c:=SphereMesh.new()
	knob_c.radius=SCOUT["next_site"]["radius"]
	knob_c.height=2.0*SCOUT["next_site"]["radius"]
	knob_c.radial_segments=20
	knob_c.rings=8
	outcrop_c_visual.mesh=knob_c
	outcrop_c_visual.material_override=material(Color(0.62,0.60,0.56))
	add_child(outcrop_c_visual)
	outcrop_c_visual.position=point(SCOUT["next_site"]["native"])
	outcrop_c_visual.scale=Vector3(1.0,0.8,1.15)
	outcrop_c_visual.hide()
	for rock in ROCKS+[DEST,RIDGE,FLOOR]+CRAGS+SUNK+[SEAM]:
		var node:=MeshInstance3D.new()
		node.name=rock["id"]
		# A fractured boulder whose furthest point touches the native sphere,
		# never past it.
		var kind:=collision_visuals.size()%3
		node.mesh=Surfaces.rock(kind,3)
		node.basis=Basis(Vector3(0.3,1.0,0.2).normalized(),2.4*collision_visuals.size()).scaled(Vector3.ONE*float(rock["radius"]))
		node.material_override=material(crag_colour(rock["id"]),0.6)
		add_child(node)
		node.position=point(rock["native"])
		collision_visuals[rock["id"]]=node
		node.hide()
		if rock["id"]==SEAM["id"]:
			node.mesh=null   # ice_seam.gd draws it, found or not
	ice_seam=IceSeam.new()
	add_child(ice_seam)
	ice_seam.build(float(SEAM["radius"]))
	ice_seam.position=point(SEAM["native"])
	ice_seam.rotation.y=0.6
	ice_seam.hide()

# A low ring of packed rubble blocks around a sunken bin. Drawn only once
# the native cache body exists; the fill disc rises with the stored mass.
func build_cache_visual() -> void:
	cache_visual=Node3D.new()
	cache_visual.name="CrashCacheA"
	add_child(cache_visual)
	var r: float=CACHE["radius"]
	var wall:=material(Color(0.47,0.41,0.34))
	for i in range(10):
		var a:=TAU*i/10.0
		var block:=MeshInstance3D.new()
		block.name="RubbleBlock%d"%i
		var box:=BoxMesh.new()
		box.size=Vector3(0.17,0.16+0.03*float(i%3),0.09)
		block.mesh=box
		block.material_override=wall
		cache_visual.add_child(block)
		block.position=Vector3(cos(a)*r*0.92,0.0,sin(a)*r*0.92)
		block.rotation=Vector3(0.0,-a+PI*0.5,0.04*float(i%2))
	var floor_disc:=MeshInstance3D.new()
	floor_disc.name="CacheFloor"
	var base:=CylinderMesh.new()
	base.top_radius=r*0.85
	base.bottom_radius=r*0.85
	base.height=0.02
	floor_disc.mesh=base
	floor_disc.material_override=material(Color(0.20,0.18,0.16))
	cache_visual.add_child(floor_disc)
	floor_disc.position=Vector3(0,-0.07,0)
	cache_fill=MeshInstance3D.new()
	cache_fill.name="CacheFill"
	var fill:=CylinderMesh.new()
	fill.top_radius=r*0.80
	fill.bottom_radius=r*0.82
	fill.height=1.0
	cache_fill.mesh=fill
	cache_fill.material_override=material(Color(0.42,0.36,0.29))
	cache_visual.add_child(cache_fill)
	# Mine slice 8: the fabricated wall, a second course of dark hard-rock
	# blocks on the rim. Shown only once native state has the upgrade.
	cache_wall_visual=Node3D.new()
	cache_wall_visual.name="CacheWall"
	cache_visual.add_child(cache_wall_visual)
	var hard:=material(Color(0.30,0.31,0.34))
	for i in range(12):
		var a2:=TAU*(i+0.5)/12.0
		var course:=MeshInstance3D.new()
		course.name="WallBlock%d"%i
		var brick:=BoxMesh.new()
		brick.size=Vector3(0.15,0.09,0.08)
		course.mesh=brick
		course.material_override=hard
		cache_wall_visual.add_child(course)
		course.position=Vector3(cos(a2)*r*0.95,0.12,sin(a2)*r*0.95)
		course.rotation=Vector3(0.0,-a2+PI*0.5,0.0)
	cache_wall_visual.hide()
	cache_visual.hide()

func sync_cache(sim: Object, online: bool) -> void:
	if cache_visual==null:
		return
	var center: PackedFloat64Array=sim.get_body_center(CACHE["id"]) if sim!=null and online else PackedFloat64Array()
	var info: Dictionary=sim.get_cache(CACHE["id"]) if center.size()==3 and sim.has_method("get_cache") else {}
	cache_visual.visible=not info.is_empty()
	if not cache_visual.visible:
		return
	# The bin's rim sits at the top of the native sphere, clamped to the floor.
	var top: float=maxf(center[2]+0.5*float(CACHE["radius"]),floor_surface_y+0.08)
	cache_visual.global_position=Vector3(center[1],top,-center[0])
	var level: float=clampf(float(info.get("stored_kg",0.0))/maxf(float(info.get("capacity_kg",1.0)),0.001),0.0,1.0)
	cache_fill.visible=level>0.0
	cache_fill.scale=Vector3(1.0,maxf(0.14*level,0.001),1.0)
	cache_fill.position=Vector3(0,-0.07+0.07*level,0)
	var fab: Dictionary=sim.get_fabricator(FAB["id"]) if sim.has_method("get_fabricator") else {}
	cache_wall_visual.visible=bool(fab.get("cache_wall",false))

# A squat rubble-walled instrument plinth with a sample bench on a post at
# the native bench point and a small status lamp. Drawn only once the native
# station body exists. Visual only: the native sphere is the collision.
## The sample changer: a wheel of cups on the station's deck. It turns while a sample is put in.
func build_changer_visual(at: Vector3, metal: Material, dark: Material) -> void:
	changer_visual=Node3D.new()
	changer_visual.name="SampleChanger"
	station_visual.add_child(changer_visual)
	changer_visual.position=at
	for part in [["ChangerWheel",0.075,0.012,Vector3(0,0.05,0),metal],["ChangerAxle",0.012,0.10,Vector3(0,0.05,0),dark]]:
		changer_visual.add_child(changer_cup(part[0],part[1],part[2],part[3],part[4]))
	for i in range(6):
		changer_visual.add_child(changer_cup("ChangerCup%d"%i,0.017,0.03,Vector3(0.055,0.07,0).rotated(Vector3.UP,TAU*i/6.0),dark))
	changer_visual.hide()

func changer_cup(title: String, radius: float, height: float, at: Vector3, look: Material) -> MeshInstance3D:
	var cup:=MeshInstance3D.new()
	cup.name=title
	var tube:=CylinderMesh.new()
	tube.top_radius=radius
	tube.bottom_radius=radius
	tube.height=height
	cup.mesh=tube
	cup.material_override=look
	cup.position=at
	return cup

func build_station_visual() -> void:
	station_visual=Node3D.new()
	station_visual.name="CrashStationA"
	add_child(station_visual)
	var c: Vector3=point(STATION["native"])
	var bench: Vector3=point(STATION["bench"])
	var top: float=c.y+0.5*float(STATION["radius"])
	var base_y: float=floor_surface_y
	var wall:=material(Color(0.45,0.40,0.34))
	var metal:=machined(Color(0.62,0.64,0.66),0.85,0.42)
	var dark:=machined(Color(0.16,0.17,0.18),0.35,0.7)
	var plinth:=MeshInstance3D.new()
	plinth.name="StationPlinth"
	var box:=BoxMesh.new()
	box.size=Vector3(0.38,maxf(top-base_y,0.10),0.32)
	plinth.mesh=box
	plinth.material_override=wall
	station_visual.add_child(plinth)
	plinth.position=Vector3(c.x,base_y+0.5*box.size.y,c.z)
	var deck:=MeshInstance3D.new()
	deck.name="StationDeck"
	var plate:=BoxMesh.new()
	plate.size=Vector3(0.42,0.025,0.36)
	deck.mesh=plate
	deck.material_override=metal
	station_visual.add_child(deck)
	deck.position=Vector3(c.x,top+0.012,c.z)
	# Bench: a post from the deck up to a shallow tray under the portion.
	var tray_y: float=bench.y-float(RADIUS)-0.012
	var post:=MeshInstance3D.new()
	post.name="BenchPost"
	var rod:=CylinderMesh.new()
	rod.top_radius=0.015
	rod.bottom_radius=0.02
	rod.height=maxf(tray_y-top,0.02)
	post.mesh=rod
	post.material_override=metal
	station_visual.add_child(post)
	post.position=Vector3(bench.x,top+0.5*rod.height,bench.z)
	var tray:=MeshInstance3D.new()
	tray.name="BenchTray"
	var pan:=CylinderMesh.new()
	pan.top_radius=0.09
	pan.bottom_radius=0.075
	pan.height=0.02
	tray.mesh=pan
	tray.material_override=dark
	station_visual.add_child(tray)
	tray.position=Vector3(bench.x,tray_y,bench.z)
	var mast:=MeshInstance3D.new()
	mast.name="StationMast"
	var pole:=CylinderMesh.new()
	pole.top_radius=0.01
	pole.bottom_radius=0.012
	pole.height=0.22
	mast.mesh=pole
	mast.material_override=metal
	station_visual.add_child(mast)
	var mast_base:=Vector3(c.x-0.14,top+0.025,c.z+0.11)
	mast.position=mast_base+Vector3(0,0.11,0)
	station_lamp=MeshInstance3D.new()
	station_lamp.name="StationLamp"
	var bulb:=SphereMesh.new()
	bulb.radius=0.022
	bulb.height=0.044
	station_lamp.mesh=bulb
	var glow:=StandardMaterial3D.new()
	glow.albedo_color=Color(0.35,0.85,0.55)
	glow.emission_enabled=true
	glow.emission=Color(0.35,0.85,0.55)
	glow.emission_energy_multiplier=1.5
	station_lamp.material_override=glow
	station_visual.add_child(station_lamp)
	station_lamp.position=mast_base+Vector3(0,0.23,0)
	build_changer_visual(Vector3(c.x-0.12,top+0.025,c.z+0.08),metal,dark)
	station_visual.hide()

func sync_station(sim: Object, online: bool) -> void:
	if station_visual==null:
		return
	var center: PackedFloat64Array=sim.get_body_center(STATION["id"]) if sim!=null and online else PackedFloat64Array()
	station_visual.visible=center.size()==3 and sim.has_method("get_station") and not sim.get_station(STATION["id"]).is_empty()
	if station_visual.visible and sim.has_method("get_laboratory"):
		var lab: Dictionary=sim.get_laboratory()
		changer_visual.visible=not lab.is_empty()
		if lab.get("busy",false):
			changer_visual.rotation.y=float(sim.get_tick())*1e-6*TAU/20.0
	if station_visual.visible and sim.has_method("get_outcrop_job"):
		# Lamp shows amber while a portion is being prepared.
		var busy: bool=String(sim.get_outcrop_job().get("kind",""))=="portion"
		var glow: StandardMaterial3D=station_lamp.material_override
		var color:=Color(0.95,0.65,0.20) if busy else Color(0.35,0.85,0.55)
		glow.albedo_color=color
		glow.emission=color

# A squat press bench: a hard-rock base, two side cheeks, a crossbeam and a
# ram that strokes while the native fabricate job runs, plus a status lamp.
# Visual only: the native sphere is the collision.
func build_fab_visual() -> void:
	fab_visual=Node3D.new()
	fab_visual.name="CrashFabA"
	add_child(fab_visual)
	var c: Vector3=point(FAB["native"])
	var top: float=c.y+0.5*float(FAB["radius"])
	var base_y: float=floor_surface_y
	var stone:=material(Color(0.33,0.33,0.36))
	var metal:=machined(Color(0.58,0.60,0.63),0.85,0.42)
	var dark:=machined(Color(0.14,0.15,0.16),0.35,0.7)
	box_mesh(fab_visual,"FabBase",Vector3(c.x,base_y+0.5*maxf(top-base_y,0.08),c.z),Vector3(0.40,maxf(top-base_y,0.08),0.34),stone)
	box_mesh(fab_visual,"FabAnvil",Vector3(c.x,top+0.02,c.z),Vector3(0.20,0.04,0.16),dark)
	for side in [-1.0,1.0]:
		box_mesh(fab_visual,"FabCheekL" if side<0.0 else "FabCheekR",Vector3(c.x+0.15*side,top+0.13,c.z),Vector3(0.04,0.26,0.12),metal)
	box_mesh(fab_visual,"FabBeam",Vector3(c.x,top+0.27,c.z),Vector3(0.34,0.05,0.12),metal)
	fab_ram=box_mesh(fab_visual,"FabRam",Vector3(c.x,top+0.19,c.z),Vector3(0.10,0.10,0.10),dark)
	fab_lamp=MeshInstance3D.new()
	fab_lamp.name="FabLamp"
	var bulb:=SphereMesh.new()
	bulb.radius=0.02
	bulb.height=0.04
	fab_lamp.mesh=bulb
	var glow:=StandardMaterial3D.new()
	glow.albedo_color=Color(0.35,0.85,0.55)
	glow.emission_enabled=true
	glow.emission=Color(0.35,0.85,0.55)
	glow.emission_energy_multiplier=1.5
	fab_lamp.material_override=glow
	fab_visual.add_child(fab_lamp)
	fab_lamp.position=Vector3(c.x+0.15,top+0.32,c.z)
	build_recycler_visual(c,top,metal,dark)
	fab_visual.hide()
	build_lead_visual()

## The recycler: a hopper over two jaws on the side of the bench, with a chute below.
## One jaw swings while native has a lot in it.
func build_recycler_visual(c: Vector3, top: float, metal: Material, dark: Material) -> void:
	recycler_visual=Node3D.new()
	recycler_visual.name="Recycler"
	fab_visual.add_child(recycler_visual)
	var x: float=c.x-0.29
	box_mesh(recycler_visual,"RecyclerFrame",Vector3(x,floor_surface_y+0.06,c.z),Vector3(0.18,0.12,0.24),dark)
	for side in [-1.0,1.0]:
		box_mesh(recycler_visual,"RecyclerCheek",Vector3(x,floor_surface_y+0.22,c.z+0.11*side),Vector3(0.17,0.22,0.02),metal)
	box_mesh(recycler_visual,"RecyclerFixedJaw",Vector3(x-0.06,floor_surface_y+0.23,c.z),Vector3(0.03,0.18,0.18),dark)
	recycler_jaw=box_mesh(recycler_visual,"RecyclerJaw",Vector3(x+0.05,floor_surface_y+0.23,c.z),Vector3(0.03,0.18,0.18),metal)
	for side in [-1.0,1.0]:
		var lip:=box_mesh(recycler_visual,"RecyclerHopper",Vector3(x+0.085*side,floor_surface_y+0.37,c.z),Vector3(0.015,0.12,0.24),metal)
		lip.rotation.z=-0.5*side
	recycler_visual.hide()

## Mine slice 11: the insulated charging lead. A dark cable runs along the
## floor from the bots' dock toward the wreck, sleeved in pale beads of hard,
## insulating rock. Visual only; native state holds the upgrade.
func build_lead_visual() -> void:
	lead_visual=Node3D.new()
	lead_visual.name="InsulatedLead"
	add_child(lead_visual)
	var route: Array=BOT["route"]
	var start: Vector3=point([route[0]+0.10,route[1],route[2]])
	var end: Vector3=point([route[0]+0.10,-0.70,route[2]])
	start.y=floor_surface_y+0.025
	end.y=floor_surface_y+0.025
	var length: float=start.distance_to(end)
	var cable:=MeshInstance3D.new()
	cable.name="LeadCable"
	var tube:=CylinderMesh.new()
	tube.top_radius=0.012
	tube.bottom_radius=0.012
	tube.height=length
	cable.mesh=tube
	cable.material_override=material(Color(0.10,0.10,0.11))
	lead_visual.add_child(cable)
	cable.position=(start+end)*0.5
	cable.rotation=Vector3(0.0,0.0,PI*0.5) if absf(end.x-start.x)>absf(end.z-start.z) else Vector3(PI*0.5,0.0,0.0)
	var sleeve:=material(Color(0.62,0.60,0.56))
	var beads: int=int(length/0.12)
	for i in range(beads):
		var bead:=MeshInstance3D.new()
		bead.name="LeadSleeve%d"%i
		var ring:=CylinderMesh.new()
		ring.top_radius=0.022
		ring.bottom_radius=0.022
		ring.height=0.07
		bead.mesh=ring
		bead.material_override=sleeve
		lead_visual.add_child(bead)
		bead.position=start.lerp(end,(i+0.5)/float(beads))
		bead.rotation=cable.rotation
	box_mesh(lead_visual,"LeadPost",Vector3(start.x,floor_surface_y+0.09,start.z),Vector3(0.06,0.18,0.06),material(Color(0.58,0.60,0.63)))
	lead_visual.hide()

func sync_fab(sim: Object, online: bool) -> void:
	if fab_visual==null:
		return
	var info: Dictionary=sim.get_fabricator(FAB["id"]) if sim!=null and online and sim.has_method("get_fabricator") else {}
	if lead_visual!=null:
		lead_visual.visible=bool(info.get("insulated_lead",false))
	fab_visual.visible=bool(info.get("exists",false))
	if not fab_visual.visible:
		return
	var recycler: Dictionary=sim.get_recycler() if sim.has_method("get_recycler") else {}
	recycler_visual.visible=not recycler.is_empty()
	recycler_jaw.rotation.z=0.18*sin(float(sim.get_tick())*1e-6*TAU) if String(recycler.get("status","")).begins_with("Crushing") else 0.0
	var job: Dictionary=sim.get_outcrop_job() if sim.has_method("get_outcrop_job") else {}
	var busy: bool=String(job.get("kind",""))=="fabricate"
	# The ram strokes with native time while a job runs; rests up otherwise.
	var c: Vector3=point(FAB["native"])
	var top: float=c.y+0.5*float(FAB["radius"])
	var stroke: float=0.0
	if busy:
		stroke=0.5+0.5*sin(float(sim.get_tick())*1e-6*TAU/2.0) if sim.has_method("get_tick") else 0.5
	fab_ram.position.y=top+0.19-0.08*stroke
	var glow: StandardMaterial3D=fab_lamp.material_override
	var color:=Color(0.95,0.65,0.20) if busy else Color(0.35,0.85,0.55)
	glow.albedo_color=color
	glow.emission=color

# A low tracked chassis with a forward drill boom, an open cargo tray whose
# load rises with the carried mass, and a status lamp. Visual only; the
# native sphere is the collision and the native route is the motion.
func make_bot_parts(label: String, hull_color: Color) -> Dictionary:
	var root:=Node3D.new()
	root.name=label
	add_child(root)
	var hull:=machined(hull_color,0.25,0.55)
	var track:=machined(Color(0.14,0.14,0.15),0.35,0.7)
	var metal:=machined(Color(0.66,0.68,0.70),0.85,0.42)
	var body:=MeshInstance3D.new()
	body.name="BotChassis"
	body.mesh=edged_box(Vector3(0.16,0.07,0.22))
	body.material_override=hull
	root.add_child(body)
	body.position=Vector3(0,0.075,0)
	for side in [-1.0,1.0]:
		var t:=MeshInstance3D.new()
		t.name="BotTrack%s"%("L" if side<0 else "R")
		t.mesh=crawler_mesh(Vector3(0.045,0.06,0.25))
		t.material_override=track
		root.add_child(t)
		t.position=Vector3(side*0.10,0.03,0)
	var tray:=MeshInstance3D.new()
	tray.name="BotTray"
	tray.mesh=edged_box(Vector3(0.13,0.03,0.10))
	tray.material_override=track
	root.add_child(tray)
	tray.position=Vector3(0,0.125,0.04)
	var load_node:=MeshInstance3D.new()
	load_node.name="BotLoad"
	var load_box:=BoxMesh.new()
	load_box.size=Vector3(0.11,1.0,0.085)
	load_node.mesh=load_box
	load_node.material_override=material(Color(0.42,0.36,0.29))
	root.add_child(load_node)
	var drill:=Node3D.new()
	drill.name="BotDrill"
	root.add_child(drill)
	drill.position=Vector3(0,0.07,-0.13)
	var boom:=MeshInstance3D.new()
	boom.name="BotDrillBit"
	var cone:=CylinderMesh.new()
	cone.top_radius=0.028
	cone.bottom_radius=0.004
	cone.height=0.12
	boom.mesh=cone
	boom.material_override=metal
	drill.add_child(boom)
	boom.rotation=Vector3(PI*0.5,0,0)   # the point goes into the rock
	boom.position=Vector3(0,0,-0.05)
	var lamp:=MeshInstance3D.new()
	lamp.name="BotLamp"
	var bulb:=SphereMesh.new()
	bulb.radius=0.015
	bulb.height=0.03
	lamp.mesh=bulb
	var glow:=StandardMaterial3D.new()
	glow.emission_enabled=true
	lamp.material_override=glow
	root.add_child(lamp)
	lamp.position=Vector3(0.05,0.13,-0.07)
	root.hide()
	return {"root":root,"drill":drill,"load":load_node,"lamp":lamp,"tray":tray,"heading":0.0,"rollers":make_rollers(root)}

## Track rollers (docs/FAR_MINING_MK1.md): pale stone wheels standing proud of the tracks.
## Each has a dark hub and one bright bolt, so that it can be seen to turn.
func make_rollers(root: Node3D) -> Node3D:
	var stone:=machined(Color(0.86,0.80,0.68),0.05,0.45)
	var hub:=machined(Color(0.20,0.20,0.22),0.7,0.4)
	var bolt:=machined(Color(0.95,0.62,0.20),0.6,0.35)
	var rollers:=Node3D.new()
	rollers.name="BotRollers"
	root.add_child(rollers)
	rollers.hide()
	for side in [-1.0,1.0]:
		for at in [-0.096,-0.032,0.032,0.096]:
			var axle:=Node3D.new()
			axle.name="BotRoller%s%d"%["L" if side<0 else "R",rollers.get_child_count()%4+1]
			rollers.add_child(axle)
			axle.position=Vector3(side*0.127,0.031,at)
			for part in [[0.029,0.014,stone,0.0,0.0],[0.012,0.019,hub,0.0,0.0],[0.0045,0.018,bolt,0.020,0.0]]:
				var disc:=MeshInstance3D.new()
				var drum:=CylinderMesh.new()
				drum.top_radius=part[0]
				drum.bottom_radius=part[0]
				drum.height=part[1]
				drum.radial_segments=20
				drum.rings=1
				disc.mesh=drum
				disc.material_override=part[2]
				disc.rotation=Vector3(0,0,PI*0.5)
				disc.position=Vector3(0,part[3],0)
				axle.add_child(disc)
	return rollers

func build_bot_visual() -> void:
	var one:=make_bot_parts("CrashBot01",Color(0.58,0.55,0.48))
	bot_visual=one["root"]
	bot_drill=one["drill"]
	bot_load=one["load"]
	bot_lamp=one["lamp"]
	bot_parts[BOT["id"]]=one
	# Mine slice 12: the second miner, a darker hull so the two read apart.
	bot_parts[BOT2["id"]]=make_bot_parts("CrashBot02",Color(0.40,0.44,0.50))
	bot2_visual=bot_parts[BOT2["id"]]["root"]

static func held(sim: Object, id: String) -> bool:
	return sim.has_method("get_driven_worker") and String(sim.get_driven_worker().get("id",""))==id

## With the player at its controls a worker faces the way it is steered, also when it backs up.
static func held_heading(sim: Object, id: String, otherwise: float) -> float:
	return -deg_to_rad(float(sim.get_driven_worker()["heading_deg"])) if held(sim,id) else otherwise

func sync_bot(sim: Object, online: bool) -> void:
	if bot_visual==null:
		return
	for id in bot_parts:
		sync_bot_parts(sim,online,id,bot_parts[id])
	bot_heading=float(bot_parts[BOT["id"]]["heading"])

func sync_bot_parts(sim: Object, online: bool, id: String, parts: Dictionary) -> void:
	var p_visual: Node3D=parts["root"]
	var fitted: bool=bool(sim.get_fabricator(FAB["id"]).get("track_rollers",false)) if sim!=null and online and sim.has_method("get_fabricator") else false
	var p_drill: Node3D=parts["drill"]
	var p_load: MeshInstance3D=parts["load"]
	var p_lamp: MeshInstance3D=parts["lamp"]
	var p_heading: float=float(parts["heading"])
	var info: Dictionary=sim.get_bot(id) if sim!=null and online and sim.has_method("get_bot") else {}
	p_visual.visible=not info.is_empty()
	if not p_visual.visible:
		return
	var p: PackedFloat64Array=info["position"]
	var at:=Vector3(p[1],floor_surface_y,-p[0])
	var moved:=at-p_visual.global_position
	moved.y=0.0
	var state:=String(info.get("state",""))
	# Face the rock while drilling and the bin while unloading; else face travel.
	var rock_center: PackedFloat64Array=sim.get_body_center(String(info.get("outcrop_id",OUTCROP["id"])))
	var rock_at: Vector3=Vector3(rock_center[1],rock_center[2],-rock_center[0]) if rock_center.size()==3 else point(OUTCROP["native"])
	var face: Vector3=rock_at-at if state=="drilling" else point(CACHE["native"])-at if state=="unloading" else moved
	face.y=0.0
	if face.length()>1e-4:
		p_heading=atan2(-face.x,-face.z)
	p_heading=held_heading(sim,id,p_heading)
	p_visual.global_position=at
	p_visual.rotation=Vector3(0,p_heading,0)
	parts["heading"]=p_heading
	# Too far in one look is a load, not a drive.
	var rolled: float=moved.dot(-p_visual.global_basis.z)/0.029 if moved.length()<1.0 else 0.0
	parts["rollers"].visible=fitted
	if fitted:
		for axle: Node3D in parts["rollers"].get_children():
			axle.rotate_x(-rolled)
	var level: float=clampf(float(info.get("cargo_kg",0.0))/maxf(float(info.get("cargo_capacity_kg",1.0)),0.001),0.0,1.0)
	# Mine slice 13: a widened tray (1.5 kg) is drawn half as wide again.
	var wide: float=1.5 if float(info.get("cargo_capacity_kg",1.0))>1.0+1e-6 else 1.0
	(parts["tray"] as Node3D).scale=Vector3(wide,1,1)
	p_load.visible=level>0.0
	p_load.scale=Vector3(wide,maxf(0.05*level,0.001),1)
	p_load.position=Vector3(0,0.14+0.025*level,0.04)
	if state=="drilling":
		p_drill.rotation.z=fmod(float(sim.get_tick())*1e-6*18.0,TAU) if sim.has_method("get_tick") else p_drill.rotation.z+0.3
	p_lamp.visible=not held(sim,id)  # seen from its own mast it would glare
	var glow: StandardMaterial3D=p_lamp.material_override
	var color:=Color(0.95,0.65,0.20) if state in ["drilling","unloading"] else Color(0.35,0.85,0.55) if bool(info.get("working",false)) else Color(0.45,0.50,0.60)
	glow.albedo_color=color
	glow.emission=color

func build_scout_visual() -> void:
	scout_visual=Node3D.new()
	scout_visual.name="CrashScout01"
	add_child(scout_visual)
	var hull:=machined(Color(0.70,0.64,0.42),0.25,0.55)
	var track:=machined(Color(0.14,0.14,0.15),0.35,0.7)
	var metal:=machined(Color(0.66,0.68,0.70),0.85,0.42)
	var body:=MeshInstance3D.new()
	body.name="ScoutChassis"
	var box:=BoxMesh.new()
	box.size=Vector3(0.14,0.06,0.20)
	body.mesh=box
	body.material_override=hull
	scout_visual.add_child(body)
	body.position=Vector3(0,0.07,0)
	for side in [-1.0,1.0]:
		var t:=MeshInstance3D.new()
		t.name="ScoutTrack%s"%("L" if side<0 else "R")
		var tb:=BoxMesh.new()
		tb.size=Vector3(0.04,0.055,0.23)
		t.mesh=tb
		t.material_override=track
		scout_visual.add_child(t)
		t.position=Vector3(side*0.09,0.028,0)
	# Sensor mast with a small dish that sweeps while it surveys.
	var mast:=MeshInstance3D.new()
	mast.name="ScoutMast"
	var rod:=CylinderMesh.new()
	rod.top_radius=0.008
	rod.bottom_radius=0.010
	rod.height=0.16
	mast.mesh=rod
	mast.material_override=metal
	scout_visual.add_child(mast)
	mast.position=Vector3(0,0.18,-0.05)
	scout_dish=Node3D.new()
	scout_dish.name="ScoutDish"
	scout_visual.add_child(scout_dish)
	scout_dish.position=Vector3(0,0.27,-0.05)
	var dish:=MeshInstance3D.new()
	var cup:=CylinderMesh.new()
	cup.top_radius=0.045
	cup.bottom_radius=0.012
	cup.height=0.025
	dish.mesh=cup
	dish.material_override=metal
	scout_dish.add_child(dish)
	dish.rotation=Vector3(-PI*0.35,0,0)
	# Core tube on the nose, and a small bin for the core.
	var corer:=MeshInstance3D.new()
	corer.name="ScoutCorer"
	var tube:=CylinderMesh.new()
	tube.top_radius=0.012
	tube.bottom_radius=0.012
	tube.height=0.10
	corer.mesh=tube
	corer.material_override=metal
	scout_visual.add_child(corer)
	corer.rotation=Vector3(-PI*0.5,0,0)
	corer.position=Vector3(0,0.05,-0.14)
	scout_load=MeshInstance3D.new()
	scout_load.name="ScoutCore"
	var core_box:=BoxMesh.new()
	core_box.size=Vector3(0.08,1.0,0.06)
	scout_load.mesh=core_box
	scout_load.material_override=material(Color(0.30,0.32,0.35))
	scout_visual.add_child(scout_load)
	scout_lamp=MeshInstance3D.new()
	scout_lamp.name="ScoutLamp"
	var bulb:=SphereMesh.new()
	bulb.radius=0.013
	bulb.height=0.026
	scout_lamp.mesh=bulb
	var glow:=StandardMaterial3D.new()
	glow.emission_enabled=true
	scout_lamp.material_override=glow
	scout_visual.add_child(scout_lamp)
	scout_lamp.position=Vector3(-0.045,0.115,0.06)
	# A small work light: it surveys past the probe's reach, often at night.
	scout_light=OmniLight3D.new()
	scout_light.name="ScoutWorkLight"
	scout_light.light_color=Color(1.0,0.93,0.82)
	scout_light.light_energy=SCOUT_LIGHT
	scout_light.omni_range=1.8
	scout_light.shadow_enabled=false
	scout_visual.add_child(scout_light)
	scout_light.position=Vector3(0,0.30,-0.12)
	scout_visual.hide()
	# The scout leaves a survey beacon at a site it has registered.
	survey_beacon=Node3D.new()
	survey_beacon.name="SurveyBeaconB"
	add_child(survey_beacon)
	var post:=MeshInstance3D.new()
	var stake:=CylinderMesh.new()
	stake.top_radius=0.006
	stake.bottom_radius=0.010
	stake.height=0.30
	post.mesh=stake
	post.material_override=metal
	survey_beacon.add_child(post)
	post.position=Vector3(0,0.15,0)
	var tip:=MeshInstance3D.new()
	var tip_ball:=SphereMesh.new()
	tip_ball.radius=0.018
	tip_ball.height=0.036
	tip.mesh=tip_ball
	var beacon_glow:=StandardMaterial3D.new()
	beacon_glow.emission_enabled=true
	beacon_glow.albedo_color=Color(0.40,0.75,1.0)
	beacon_glow.emission=Color(0.40,0.75,1.0)
	beacon_glow.emission_energy_multiplier=2.0
	tip.material_override=beacon_glow
	survey_beacon.add_child(tip)
	tip.position=Vector3(0,0.31,0)
	beam=OmniLight3D.new()
	beam.light_color=Color(0.55,0.80,1.0)
	beam.light_energy=BEACON_LIGHT
	beam.omni_range=1.4
	survey_beacon.add_child(beam)
	beam.position=Vector3(0,0.35,0)
	survey_beacon.hide()

func sync_scout(sim: Object, online: bool) -> void:
	if scout_visual==null:
		return
	var info: Dictionary=sim.get_bot(SCOUT["id"]) if sim!=null and online and sim.has_method("get_bot") else {}
	scout_visual.visible=not info.is_empty()
	if not scout_visual.visible:
		return
	var p: PackedFloat64Array=info["position"]
	var at:=Vector3(p[1],floor_surface_y,-p[0])
	var moved:=at-scout_visual.global_position
	moved.y=0.0
	var state:=String(info.get("state",""))
	var surveyed: Dictionary=SCOUT["next_site"] if String(info.get("outcrop_id",""))==SCOUT["next_site"]["id"] else SCOUT["site"]
	var face: Vector3=point(surveyed["native"])-at if state=="surveying" else point(CACHE["native"])-at if state=="unloading" else moved
	face.y=0.0
	if face.length()>1e-4:
		scout_heading=atan2(-face.x,-face.z)
	scout_heading=held_heading(sim,SCOUT["id"],scout_heading)
	scout_visual.global_position=at
	scout_visual.rotation=Vector3(0,scout_heading,0)
	var level: float=clampf(float(info.get("cargo_kg",0.0))/maxf(float(info.get("cargo_capacity_kg",0.5)),0.001),0.0,1.0)
	scout_load.visible=level>0.0
	scout_load.scale=Vector3(1,maxf(0.04*level,0.001),1)
	scout_load.position=Vector3(0,0.10+0.02*level,0.05)
	if state=="surveying":
		scout_dish.rotation.y=fmod(float(sim.get_tick())*1e-6*0.8,TAU) if sim.has_method("get_tick") else scout_dish.rotation.y+0.05
	scout_light.visible=bool(info.get("working",false)) or state!="docked"
	scout_lamp.visible=not held(sim,SCOUT["id"])
	var glow: StandardMaterial3D=scout_lamp.material_override
	var color:=Color(0.95,0.65,0.20) if state in ["surveying","unloading"] else Color(0.35,0.85,0.55) if bool(info.get("working",false)) else Color(0.45,0.50,0.60)
	glow.albedo_color=color
	glow.emission=color

func sync(sim: Object, online: bool) -> void:
	sync_cache(sim,online)
	sync_station(sim,online)
	sync_fab(sim,online)
	sync_bot(sim,online)
	sync_scout(sim,online)
	var close: float=UP_CLOSE if online and sim!=null and sim.has_method("get_driven_worker") and not sim.get_driven_worker().is_empty() else 1.0
	scout_light.light_energy=SCOUT_LIGHT*close
	beam.light_energy=BEACON_LIGHT*close
	if outcrop_c_visual!=null:
		var c_center: PackedFloat64Array=sim.get_body_center(SCOUT["next_site"]["id"]) if sim!=null and online else PackedFloat64Array()
		outcrop_c_visual.visible=c_center.size()==3
		if outcrop_c_visual.visible:
			outcrop_c_visual.global_position=Vector3(c_center[1],c_center[2],-c_center[0])
	if outcrop_b_visual!=null:
		var b_center: PackedFloat64Array=sim.get_body_center(SCOUT["site"]["id"]) if sim!=null and online else PackedFloat64Array()
		outcrop_b_visual.visible=b_center.size()==3
		if outcrop_b_visual.visible:
			outcrop_b_visual.global_position=Vector3(b_center[1],b_center[2],-b_center[0])
		# Beacon on the floor beside the site, on the side the scout stops.
		survey_beacon.visible=outcrop_b_visual.visible
		if survey_beacon.visible:
			var stop: Array=SCOUT["route"].slice(6,9)
			var side:=point(stop)-outcrop_b_visual.global_position
			side.y=0.0
			survey_beacon.global_position=outcrop_b_visual.global_position+side.normalized().rotated(Vector3.UP,0.9)*(float(SCOUT["site"]["radius"])+0.08)
			survey_beacon.global_position.y=floor_surface_y
	if outcrop_visual!=null:
		var knob_center: PackedFloat64Array=sim.get_body_center(OUTCROP["id"]) if sim!=null and online else PackedFloat64Array()
		outcrop_visual.visible=knob_center.size()==3
		if outcrop_visual.visible:
			outcrop_visual.global_position=Vector3(knob_center[1],knob_center[2],-knob_center[0])
	if ice_seam!=null:
		ice_seam.visible=sim!=null and online and sim.has_method("get_furnace")
		ice_seam.sync(ice_seam.visible and sim.get_body_center(SEAM["id"]).size()==3)
	for id in collision_visuals:
		var node: MeshInstance3D=collision_visuals[id]
		var center: PackedFloat64Array=sim.get_body_center(id) if sim!=null and online else PackedFloat64Array()
		# From the air every crag shows, whether the survey has named it or not.
		if from_air and center.is_empty():
			for rock in CRAGS+SUNK:
				if rock["id"]==id:
					center=PackedFloat64Array(rock["native"])
		node.visible=center.size()==3
		if node.visible:
			node.global_position=Vector3(center[1],center[2],-center[0])
