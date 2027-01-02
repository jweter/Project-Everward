extends Node3D
## Opt-in, stationary first-eye vertical slice. Uses real native energy and
## allocations; never creates energy, repairs, motion or environmental readings.
## The legacy sensor scan floor is a provisional optical power proxy.

const SampleLook = preload("res://earned_eye/sample_look.gd")
const InterfaceTheme = preload("res://earned_eye/interface_theme.gd")
const CameraHud = preload("res://earned_eye/camera_hud.gd")
const DustAir = preload("res://earned_eye/dust_air.gd")
const MovingAir = preload("res://earned_eye/moving_air.gd")
const HullDust = preload("res://earned_eye/hull_dust.gd")
const PhotoMode = preload("res://earned_eye/photo_mode.gd")
const SuccessorDesign = preload("res://earned_eye/successor_design.gd")
const FamilyDesk = preload("res://earned_eye/family_desk.gd")
const WreckNotes = preload("res://earned_eye/old_wreck_notes.gd")
const YardDesk = preload("res://earned_eye/yard_desk.gd")
const DesignDesk = preload("res://earned_eye/design_desk.gd")
const ShipHistory = preload("res://earned_eye/ship_history.gd")
const VoyageDesk = preload("res://earned_eye/voyage_desk.gd")
const LivingView = preload("res://earned_eye/living_view.gd")
const NewWorldView = preload("res://earned_eye/new_world_view.gd")
const StarView = preload("res://earned_eye/star_view.gd")
const StarDesk = preload("res://earned_eye/star_desk.gd")
const NewWorldDesk = preload("res://earned_eye/new_world_desk.gd")
const WakingDesk = preload("res://earned_eye/waking_desk.gd")
const CenterDesk = preload("res://earned_eye/center_desk.gd")
const SwarmDesk = preload("res://earned_eye/swarm_desk.gd")
const GreatDesk = preload("res://earned_eye/great_desk.gd")
const PlanDesk = preload("res://earned_eye/plan_desk.gd")
const BugReport = preload("res://earned_eye/bug_report.gd")
const WindowFit = preload("res://earned_eye/window_fit.gd")
const PauseMenu = preload("res://earned_eye/pause_menu.gd")
const PlayLink = preload("res://earned_eye/play_link.gd")
const AchievementShow = preload("res://earned_eye/achievement_show.gd")
const SENSOR_W := 50.0
const COMPUTATION_W := 25.0
const WRECK := "res://wreck_preview/awakening_wreck_power.glb"

const StationTools = preload("res://earned_eye/station_tools.gd")
const InstalledHardware = preload("res://earned_eye/installed_hardware.gd")
const OpticalFeed = preload("res://earned_eye/optical_feed.gd")
var installed_hardware: Node3D
var station_tools: Node3D          # what the fabricator adds to the research station
const EngineeringTerminal = preload("res://earned_eye/engineering_terminal.gd")
@export var integrated_awakening := false
var terminal: CanvasLayer
var sim: Object
var feed: SubViewport
var image: TextureRect
var blackout: ColorRect
var status: Label
var hud: VBoxContainer
var photo_mode: CanvasLayer
var bug_report: CanvasLayer
var pause_menu: CanvasLayer
var play_link: Node               # the other player, once asked for
## Mission time of the last save or load, so a quit can say what it would lose.
var saved_at_s := 0.0
## Reading costs nothing (docs/PAUSE_AND_READING.md). On in the launched game only.
var hold_while_reading := false
## "Let time run" on the onboard computer, until it is closed.
var hold_waived := false
## Something was done whose next step needs a later moment: one step passes even while time is held.
var moment_owed := false
const MOMENT_S := 0.017
var saved_graphics := ""
var successor_design: CanvasLayer
var voyage_desk: CanvasLayer
var yard_desk: CanvasLayer
var design_desk: CanvasLayer
var ship_history: CanvasLayer
var living_view: Node
var new_view: Node                # of the worlds made by rules (docs/NEW_WORLDS_MK1.md)
var new_world_desk: CanvasLayer
var star_view: Node               # between the stars and beside other suns (docs/OTHER_STARS_MK1.md)
var star_desk: CanvasLayer
var family_desk: CanvasLayer
var wreck_notes: CanvasLayer
var letters_heard:=-1           # -1: not looked at yet
var waking_desk: CanvasLayer
var center_desk: CanvasLayer
var swarm_desk: CanvasLayer
var great_desk: CanvasLayer
var plan_desk: CanvasLayer
var achievement_show: CanvasLayer
var ground_bounce: DirectionalLight3D
var night_sky_light: DirectionalLight3D
var time_lapse := TimeLapse.new()
## The circuits Hibernate turned off, for the button that turns them back on.
var loads_before_sleep := PackedFloat64Array()
var hop_jet: HopJet
var frame_delta := 0.0
var status_panel: PanelContainer
var optical_axis: Vector3
var work_view := false
const InterfaceCues=preload("res://earned_eye/interface_cues.gd")
var interface_cues: Node
var camera: Camera3D
var wreck_model: Node3D
var specimen_markers: Dictionary = {}
var survey_view: Node3D
const CrashSite=preload("res://earned_eye/crash_site.gd")
var crash_site: Node3D
const Surfaces=preload("res://earned_eye/surfaces.gd")
const HandDrill = preload("res://earned_eye/hand_drill.gd")
const RockMarkers=preload("res://earned_eye/rock_markers.gd")
var hand_drill: HandDrill
var markers: Control
const SiteGuide=preload("res://earned_eye/site_guide.gd")
const SendOff=preload("res://earned_eye/send_off.gd")
var send_off: Node3D
var site_guide: Control
const SunFurnace = preload("res://earned_eye/sun_furnace.gd")
const MirrorField = preload("res://earned_eye/mirror_field.gd")
const LaunchGear = preload("res://earned_eye/launch_gear.gd")
const DepartureView = preload("res://earned_eye/departure_view.gd")
const FurnaceTender = preload("res://earned_eye/furnace_tender.gd")
const Flyer = preload("res://earned_eye/flyer.gd")
var flyer: Flyer               # the worker on gas jets
const WorkerView = preload("res://earned_eye/worker_view.gd")
var worker_view: WorkerView     # the player at a worker's controls
const WreckSalvage = preload("res://earned_eye/wreck_salvage.gd")
const ShedView = preload("res://earned_eye/shed_view.gd")
const HullBurden = preload("res://earned_eye/hull_burden.gd")
var hull_burden: HullBurden
const CrashGround=preload("res://earned_eye/crash_ground.gd")
const HullMaterials=preload("res://earned_eye/hull_materials.gd")
const HullDetail=preload("res://earned_eye/hull_detail.gd")
var hull_detail: Node3D
var fan_known := -1      # -1 until a game is running, then whether its fan array is cast
var crash_ground: Node3D
const NativeArmVisual=preload("res://earned_eye/native_arm_visual.gd")
var native_arm: Node3D
const BraceArmVisual=preload("res://earned_eye/brace_arm_visual.gd")
var brace_arm: Node3D
var initial_optical_position: Vector3
var initial_hull_basis: Basis
## Answer to the last drive or turn order, kept on the optical view until another key.
var drive_notice := ""
var world_sun: DirectionalLight3D
var sun_furnace: Node3D
var mirror_field: Node3D
var launch_gear: Node3D
var departure_view: Node3D
var departing: Dictionary = {}
var free_flight: FreeFlight   # the controls, once in orbit
var flying_free: Dictionary = {}
var drive_delta := 0.0
var furnace_tender: Node3D
var wreck_salvage: Node3D
var tender_way:=PackedFloat64Array()
var world_environment: Environment
const OpeningSky=preload("res://earned_eye/opening_sky.gd")
var opening_sky: RefCounted
const VisualQuality = preload("res://earned_eye/visual_quality.gd")
const TimeLapse = preload("res://earned_eye/time_lapse.gd")
const HopJet = preload("res://earned_eye/hop_jet.gd")
const FreeFlight = preload("res://earned_eye/free_flight.gd")
const TrackMarks = preload("res://earned_eye/track_marks.gd")
var graphics_preset := VisualQuality.DEFAULT
var ready_for_boot := false
var running := true
var last_command := "O: route power to the damaged optical head. X: disconnect optics."
var eye_online := false
var research_demo := "--research-demo" in OS.get_cmdline_user_args()

func _ready() -> void:
	if "--verify-opening-startup" in OS.get_cmdline_user_args():
		# Deferred so every early boot refusal is checked too.
		call_deferred("_verify_opening_startup")
	# Build the opaque interface before importing geometry or starting simulation.
	_build_interface()
	if integrated_awakening and not research_demo:
		interface_cues = InterfaceCues.new()
		add_child(interface_cues)
		if get_tree().current_scene == self:
			interface_cues.load_preferences(InterfaceCues.MIX_PATH)
			if DisplayServer.get_name() != "headless":
				add_child(WindowFit.new())
	_mount_terminal()
	if integrated_awakening and not research_demo and get_tree().current_scene==self:
		terminal.landing="Ship"
	if not ClassDB.class_exists("EverwardSim"):
		last_command = "Native simulation unavailable. Optical boot refused."
		_refresh()
		return
	sim = ClassDB.instantiate("EverwardSim")
	if sim == null:
		_refresh()
		return
	for method in ["enable_fix_it", "allocate_power", "get_power_allocations",
			"get_integrity", "get_stored_energy_j", "advance_ticks"]:
		if not sim.has_method(method):
			last_command = "Native capability unavailable: " + method
			sim = null
			_refresh()
			return
	if research_demo:
		if not sim.has_method("setup_research_bench") or not sim.setup_research_bench():
			last_command = "Research bench initialization refused."
			_refresh()
			return
	else:
		sim.enable_fix_it(true)
	# Existing test runtime is not the final wreck configuration. Do not enable
	# its propulsion, full solar arrays, or any movement input in this scene.
	if integrated_awakening and not research_demo:
		if not sim.has_method("configure_awakening_energy") or not sim.configure_awakening_energy():
			last_command = "Opening energy configuration refused."
			_refresh()
			return
	var optics_off: bool = sim.allocate_power(0, 0.0)
	var drive_off: bool = sim.allocate_power(1, 0.0)
	if not (optics_off and drive_off):
		last_command = "Initial power isolation refused."
		_refresh()
		return
	ready_for_boot = _build_world()
	if ready_for_boot and integrated_awakening and not research_demo:
		ready_for_boot = terminal.recovery.seed_world() and crash_site.seed_native(sim) and CrashSite.seed_outcrop(sim) and CrashSite.seed_destination(sim)
		if not ready_for_boot:
			last_command = "Native opening specimen registration refused."
		else:
			last_command = "Restore optics through Engineering or O; then open Recovery."
	elif not ready_for_boot:
		last_command = "Optical housing or camera unavailable. Boot refused."
	_refresh()
	terminal.refresh()
	# The very first start goes straight into the dark. After that there is something to choose.
	if ready_for_boot and pause_menu != null and pause_menu.live and (PauseMenu.show_title or not pause_menu.newest().is_empty()):
		PauseMenu.show_title = false
		pause_menu.open(true)

# Explicit developer smoke of the real scene launch, not a replacement scene.
func _verify_opening_startup() -> void:
	var ok:=integrated_awakening and not research_demo and ready_for_boot and sim!=null
	ok=ok and get_tree().current_scene==self and scene_file_path=="res://earned_eye/awakening.tscn"
	if ok:
		ok=not eye_online and not image.visible and terminal.menu.visible and terminal.guidance_button.text=="Restore eye"
		ok=ok and interface_cues.preference_path == InterfaceCues.MIX_PATH
		ok=ok and sim.get_storage_used_kg()==0.0 and not sim.get_awakening_energy()["ground_trial_active"]
	print("OPENING_STARTUP_", "PASS" if ok else "FAIL", " scene=",scene_file_path)
	get_tree().quit(0 if ok else 1)

# Presentation-only framing of the existing optical head. It never moves the
# camera origin, changes sensor power, reads new native data, or runs the clock.
func set_work_view(enabled: bool) -> bool:
	if not integrated_awakening or research_demo or not eye_online or camera==null:
		return false
	work_view=enabled
	camera.fov=100.0 if enabled else 82.0
	_refresh()
	return true

## The hull's native heading as a scene rotation. Native yaw turns +X (scene -Z)
## toward +Y (scene +X), which is a negative turn about the scene's up axis.
func hull_turn() -> Basis:
	var power:=survival_energy()
	var turn:=Basis(Vector3.UP,-deg_to_rad(float(power.get("heading_degrees",0.0))))
	# On the ramp the hull leans with the ground (native rise per metre toward +Y, scene +x).
	var slope: float=float(power.get("ground_slope",0.0))
	return turn if slope==0.0 else Basis(Quaternion(Vector3.UP,Vector3(-slope,1.0,0.0).normalized()))*turn

# The eye is bolted to the hull: it moves and turns with the native probe.
func sync_hull() -> void:
	var native_position: PackedFloat64Array=sim.get_position()
	var offset:=Vector3(native_position[1],native_position[2],-native_position[0])
	var turn:=hull_turn()
	departing=sim.get_departure() if departure_view!=null and sim.has_method("get_departure") else {}
	var leaving: bool=departing.get("flying",false)
	if departure_view!=null:
		offset=departure_view.sync(departing,offset,turn)
		flying_free=sim.get_flight() if leaving and sim.has_method("get_flight") else {}
		departing["found"]=flying_free.get("stern_found",false)
		departing["still"]=free_flight.settled(flying_free)
		free_flight.hauling=sim.get_hauler() if not flying_free.is_empty() and sim.has_method("get_hauler") else {}
		free_flight.building=sim.get_dock() if not flying_free.is_empty() and sim.has_method("get_dock") else {}
		departing["dock_done"]=free_flight.building.get("done",false)
		free_flight.works=sim.get_works() if departing["dock_done"] and sim.has_method("get_works") else {}
		if not free_flight.works.is_empty() and sim.has_method("get_successor"):
			free_flight.works["child"]=sim.get_successor()
		free_flight.read_yard(sim)
		free_flight.family=sim.get_family() if free_flight.works.get("engine",false) and sim.has_method("get_family") else {}
		departing["family"]=free_flight.family.get("children",[]).size()
		var heard:=int(free_flight.family.get("heard",0))
		if heard>letters_heard and letters_heard>=0 and not time_lapse.active and not family_desk.visible:
			last_command="A letter has come in. I opens it."
		letters_heard=heard
		free_flight.voyage=sim.get_voyage() if free_flight.works.get("engine",false) and sim.has_method("get_voyage") else {}
		free_flight.old=sim.get_old_wrecks() if free_flight.works.get("engine",false) and sim.has_method("get_old_wrecks") else {}
		free_flight.legacy=sim.get_legacy() if free_flight.works.get("engine",false) and sim.has_method("get_legacy") else {}
		departing["child"]=free_flight.heir()
		departing["legacy"]=free_flight.legacy if free_flight.arriving<=FreeFlight.TURN_BACK_S and not free_flight.moving_in else {}
		free_flight.told=departure_view.shown_moved and not departure_view.asking()
		departing["child_met"]=free_flight.child_met()
		departing["all_seen"]=free_flight.works.get("all_seen",false)
		departing["engine"]=free_flight.works.get("engine",false)
		departing["lit"]=free_flight.lit_s>1.5 and free_flight.fire.strength<=0.0
		departing["welded"]=free_flight.hauling.get("welded",false)
		departing["at_rock"]=free_flight.whole() and free_flight.at_rock()
		departing["rock_found"]=flying_free.get("rock_found",false)
		for key in ["docking","docked","stern_fan_w"]:
			departing[key]=flying_free.get(key,false)
		offset=free_flight.sync(flying_free,offset,turn*Vector3.FORWARD,frame_delta)
		var down:=looking_down()
		departure_view.visible=leaving and not down
		free_flight.visible=not flying_free.is_empty() and not down
		leave_ground(DepartureView.space(offset.y-departure_view.home.y) if leaving else 0.0,leaving and not down)
	if hop_jet!=null and sim.has_method("get_hop"):
		hop_jet.sync(departure_view.burning(departing) if leaving else sim.get_hop(),frame_delta,offset,turn)
		frame_delta=0.0
		# The hull leans into a hop and back to stop; native keeps it level.
		turn=turn*Basis(Vector3.RIGHT,deg_to_rad(hop_jet.pitch()))
	var ground_turn:=turn
	if not flying_free.is_empty():
		turn=free_flight.hull()
	var moved: bool=not flying_free.is_empty() and free_flight.moved()
	if moved:     # the wreck stays where the player left it
		turn=free_flight.old_front().basis
		offset=free_flight.old_front().origin
	# The picture of a survey leaves out the hull that carries the eye (playtest reports).
	var sweeping: bool=integrated_awakening and not research_demo and not leaving and terminal!=null and terminal.recovery!=null and terminal.recovery.survey_progress()>=0.0
	wreck_model.visible=not (moved and free_flight.away()) and not sweeping
	for own in [hull_detail,installed_hardware]:
		if own!=null and own.visible==sweeping:
			own.visible=not sweeping
	if native_arm!=null:
		native_arm.visible=wreck_model.visible
	if brace_arm!=null and not wreck_model.visible:
		brace_arm.hide()
	wreck_model.transform=Transform3D(turn*initial_hull_basis,offset)
	if hull_detail!=null:
		var driving: bool=installed_hardware!=null and installed_hardware.installed.has("drive")
		if hull_detail.tracks.visible!=driving:
			hull_detail.fit_drive(driving)
			# The drive lifts the hull off the rocks it landed on; they are cleared away.
			if crash_ground!=null:
				crash_ground.clear_cradle(driving)
		hull_detail.follow(Transform3D(turn,offset))
	camera.global_position=turn*initial_optical_position+offset
	if crash_ground!=null and crash_ground.grit!=null and not leaving:
		crash_ground.grit.follow(camera.global_position)
	if leaving:
		var level:=ground_turn*optical_axis
		camera.global_basis=departure_view.gaze(Vector3(level.x,0,level.z).normalized(),camera.global_position)
		if not flying_free.is_empty():
			camera.global_basis=free_flight.gaze(camera.global_basis)
			if moved:
				camera.global_transform=free_flight.own_eye(camera.global_basis)
			# The card that says so leaves the whole probe in the picture.
			if not free_flight.docked() or moved:
				free_flight.admired=0.0
			elif departure_view.asking() or not departure_view.shown_whole and not departure_view.resumed:
				free_flight.admired=move_toward(free_flight.admired,1.0,maxf(free_flight.passed,0.001)*0.5)
			else:
				free_flight.admired=0.0
			if free_flight.stern_view():
				camera.global_transform=free_flight.stern_eye()
			if free_flight.hauler_view():
				camera.global_transform=free_flight.hauler_sight()
			if free_flight.center_view():
				camera.global_transform=free_flight.center_eye()
			if free_flight.rock_view():
				camera.global_transform=free_flight.rock_eye()
			if free_flight.yard_view():
				camera.global_transform=free_flight.yard_eye()
			if free_flight.craft_view():
				camera.global_transform=free_flight.fleet.eye()
			if free_flight.foot_view():
				camera.global_transform=free_flight.foot_eye()
			if free_flight.far_view():
				camera.global_transform=free_flight.far_eye()
			if free_flight.tug_view():
				camera.global_transform=free_flight.tug_eye()
			if free_flight.child_view():
				camera.global_transform=free_flight.child_eye()
		camera.fov=free_flight.eye_fov(82.0) if not flying_free.is_empty() else 82.0
	elif integrated_awakening and not research_demo:
		var direction:=optical_axis.rotated(Vector3.UP,deg_to_rad(40.0)) if work_view else optical_axis
		# Tipped down over the work floor from the crest; level with the horizon out on the basin.
		var tilt:=lerpf(0.42,0.16,smoothstep(0.0,1.0,clampf(-offset.y/2.75,0.0,1.0)))
		if hop_jet!=null:
			tilt=lerpf(tilt,0.86,clampf(hop_jet.look.x,0.0,1.0))
		# A survey turns the eye once round to the right, easing in and out.
		var sweep: float=terminal.recovery.survey_progress() if terminal!=null and terminal.recovery!=null else -1.0
		if sweep>=0.0:
			direction=direction.rotated(Vector3.UP,-TAU*smoothstep(0.0,1.0,sweep))
		camera.look_at(camera.global_position+turn*(direction-Vector3.UP*(1.1 if work_view else tilt)))
		hold_on_rock()
		if hand_drill!=null:
			hand_drill.watch_tool(camera)
	if flyer!=null and sim.has_method("get_flyer"):
		flyer.follow(sim.get_flyer(),drive_delta,eye_online)
	if worker_view!=null:
		worker_view.sync(camera,drive_delta)
		drive_delta=0.0
		if worker_view.driving() and crash_ground!=null and crash_ground.grit!=null:
			crash_ground.grit.follow(camera.global_position)

## The probe is in orbit, and the picture comes from a worker at the crash site
## (docs/CONTROL_CENTER_MK1.md).
func looking_down() -> bool:
	return not flying_free.is_empty() and worker_view!=null and worker_view.driving()

## What the picture shows is off the ground.
func aloft() -> bool:
	return departing.get("flying",false) and not looking_down()

## The control center's desk. Before there is one, it says what it takes.
func open_center() -> bool:
	if free_flight.works.is_empty():
		last_command="A control center stands on a dock: finish that first."
		return false
	free_flight.let_go()
	last_command=""
	yard_desk.close()
	center_desk.open()
	return true

## Above the basin there is no dust to look through, and much farther to see.
var ground_fog: Dictionary = {}
func leave_ground(space: float, leaving: bool) -> void:
	# From orbit the basin is far under the horizon; its flat model would hang in the sky.
	var below:=leaving and not flying_free.is_empty()
	for place in [crash_ground,crash_site]:
		if place!=null and place.visible==below:
			place.visible=not below
	if leaving==ground_fog.is_empty():
		if leaving:
			ground_fog={"end":world_environment.fog_depth_end,"dense":world_environment.fog_density,"thin":world_environment.volumetric_fog_density,"volume":world_environment.volumetric_fog_enabled,"far":camera.far}
		else:
			world_environment.fog_depth_end=ground_fog["end"]
			world_environment.fog_density=ground_fog["dense"]
			world_environment.volumetric_fog_density=ground_fog["thin"]
			world_environment.volumetric_fog_enabled=ground_fog["volume"]
			camera.far=ground_fog["far"]
			ground_fog={}
			opening_sky.rise(0.0)
	if not leaving:
		return
	camera.far=60000.0
	world_environment.fog_depth_end=lerpf(float(ground_fog["end"]),40000.0,smoothstep(0.0,0.10,space))
	world_environment.fog_density=float(ground_fog["dense"])*(1.0-smoothstep(0.0,0.8,space))
	world_environment.volumetric_fog_density=float(ground_fog["thin"])*(1.0-smoothstep(0.0,0.2,space))
	world_environment.volumetric_fog_enabled=bool(ground_fog["volume"]) and space<0.2
	var over_plain:=maxf(0.0,camera.global_position.y-DepartureView.PLAIN_Y)
	opening_sky.rise(space,acos(DepartureView.RADIUS/(DepartureView.RADIUS+over_plain)))

## The stern's cargo lander goes down for hull plates or for gas (docs/HAULER_MK1.md).
func order_dock() -> bool:
	if free_flight.away():
		last_command="Your dock is far from here. The Workers screen still reaches it."
		return false
	var plan: Dictionary=sim.get_dock()
	if plan.get("done",false) and sim.has_method("get_works"):
		return work_dock(free_flight.next_work())
	if plan.is_empty():
		last_command="There is nothing to build from yet: fly to the rock."
		return false
	var begin: bool=not plan["working"]
	if sim.order_dock(begin):
		free_flight.let_go()
		free_flight.watch_dock=begin
		last_command=("The builder goes on with the dock." if plan["builder"] else "The stern's workshop makes a builder.") if begin else "The builder finishes the piece it has and stops."
		return true
	last_command=String(plan["blocker"])+"."
	return false

## The finished dock makes workers, and its survey probes go where they are sent (docs/DOCK_WORKS_MK1.md).
func work_dock(what: String) -> bool:
	var plan: Dictionary=sim.get_works()
	match what:
		"send":
			if sim.order_survey(true):
				free_flight.look_at_dock()
				last_command="It goes to what is nearest first, and on from there until all is seen."
				return true
		"haul":
			var where: int=free_flight.DockWorks.richest(plan)
			# A working factory decides where they go, so it is told instead.
			var hall: Dictionary=plan["factory"]
			if where>=0 and (sim.order_factory("freighter",where,maxi(1,int(hall["routes"][where]))) if hall["working"] else sim.order_freight(0,where)):
				free_flight.look_at_dock()
				last_command="It goes to "+free_flight.DockWorks.NAMES[plan["bodies"][where]["id"]]+" and back until you tell it to rest."
				return true
			last_command="Nobody has found that metal yet."
			return false
		"digger","survey","freighter","engine","factory","ear":
			if sim.make_at_dock(what):
				free_flight.look_at_dock()
				last_command="The dock makes "+free_flight.DockWorks.MADE[what]+"."
				return true
			last_command=String(plan[what+"_blocker"])+"."
			return false
		"design":
			free_flight.let_go()
			successor_design.open()
			return true
		"wake","choose":
			if not free_flight.at_rock():
				last_command="Be beside it when it wakes: fly back to the rock."
				return false
			if what=="choose" and String(sim.get_successor()["wake_blocker"]).is_empty():
				free_flight.let_go()
				waking_desk.open()
				return true
			if sim.wake_successor():
				last_command=""
				return true
			last_command=String(plan["child"]["wake_blocker"] if plan.has("child") else sim.get_successor()["wake_blocker"])+"."
			return false
		"release":
			var who:=String(sim.get_successor()["name"])
			if sim.release_successor():
				free_flight.look_at_dock()
				last_command="The arms of the dock let go of %s."%who
				return true
			return false
	last_command="The dock has nothing to make now. The Workers screen has more orders for it."
	return false

## Into the body in the ring (docs/CHANGE_OF_BODY_MK1.md). The game is saved first: it cannot be woken after that.
func move_in() -> bool:
	var why:=String(sim.get_successor()["body_blocker"])
	if not why.is_empty():
		last_command=why+"."
		return false
	if String(terminal.saves.library.save("Just before the new body")).is_empty():
		last_command="You stay where you are: the save before it could not be written."
		return false
	free_flight.let_go()
	free_flight.moving_in=true
	if not sim.move_in():
		free_flight.moving_in=false
		last_command="The move was refused."
		return false
	last_command=""
	return true

## From one body into the other, as often as the player likes.
func change_body() -> bool:
	var two: Dictionary=sim.get_legacy() if sim.has_method("get_legacy") else {}
	if two.is_empty():
		last_command="You have only the one body."
		return false
	if not String(two["switch_blocker"]).is_empty():
		last_command=String(two["switch_blocker"])+"."
		return false
	free_flight.let_go()
	free_flight.moving_in=true
	if not sim.switch_body():
		free_flight.moving_in=false
		last_command="The change was refused."
		return false
	terminal.hardware_view.forget_news()
	last_command="You are in %s."%("your old body" if not two["first"] else String(two["name"]))
	return true

## What the children wrote (docs/FAR_FAMILY_MK1.md).
func read_letters() -> bool:
	if free_flight.family.is_empty():
		last_command="Nobody has left yet who could write to you."
		return false
	free_flight.let_go()
	last_command=""
	family_desk.open()
	return true

## The list of places the whole probe can go (docs/VOYAGE_MK1.md).
func where_to() -> bool:
	if not free_flight.can_voyage():
		last_command="You are on your way." if free_flight.under_way() else "Try the main engine first." if free_flight.mended() else "The small jets are too weak to go far: the main engine has to be mended."
		return false
	free_flight.let_go()
	voyage_desk.open()
	return true

## The heavy ship and the bot that builds it (docs/SHIPYARD_MK1.md).
## To the controls of a ship the player designed. which: see free_flight.take_craft.
func fly_craft(which: int) -> bool:
	last_command=free_flight.take_craft(which)
	if last_command=="" and yard_desk.visible:
		yard_desk.close()
	_refresh()
	return last_command==""

func open_yard() -> bool:
	if free_flight==null or free_flight.yard.is_empty():
		last_command="A yard for a great ship needs the factory hall first. It is on the Workers screen."
		return false
	if free_flight.away():
		last_command="Your yard is at the dock, far from here."
		return false
	free_flight.let_go()
	last_command=""
	if center_desk.visible:
		center_desk.close()
	yard_desk.open()
	return true

func send_hauler(cargo: String, keep_going: bool = false) -> bool:
	if sim.send_hauler(cargo,keep_going):
		if cargo=="rock":
			free_flight.look_at_hauler()
		last_command="The hauler goes for %s."%{"plates":"hull plates","gas":"gas","rock":"ice and iron, and goes on until you call it home"}[cargo]
		return true
	last_command=String(sim.get_hauler().get({"gas":"gas_blocker","rock":"rock_blocker"}.get(cargo,"blocker"),"Join the probe to its stern first"))+"."
	return false

## What was reached in space is saved by itself, so nothing up there has to be done twice
## (docs/NO_LOST_PROGRESS.md). In the order of the road; each makes one new save and replaces none.
const SPACE_MARKS:=["Reached orbit","Joined the main ship","One hull again","Reached the asteroid","The dock stands","The main engine burns","Your first child is awake"]
const JUST_LOADED := -2
var progress_kept := -1

func space_mark() -> int:
	if flying_free.is_empty() or not bool(departing.get("in_orbit",false)):
		return -1
	var reached:=[true,departing.get("docked",false),departing.get("welded",false),departing.get("rock_found",false),departing.get("dock_done",false),departing.get("engine",false),departing.get("child",{}).get("awake",false)]
	return reached.rfind(true)

func keep_progress() -> void:
	var mark:=space_mark()
	if mark<0:
		progress_kept=-1
		return
	# What a game loaded up here had reached is in its own save.
	if progress_kept==JUST_LOADED or progress_kept<0 and mark>0:
		progress_kept=mark
	if mark<=progress_kept or not opening_checkpoint_blocker().is_empty():
		return
	# One that cannot be written is tried again at the next mark, not sixty times a second.
	progress_kept=mark
	if terminal.saves.library.save(SPACE_MARKS[mark]).is_empty():
		last_command="The game could not save by itself. Open Saves [F5] to do it."
	else:
		last_command="Saved: %s."%SPACE_MARKS[mark]

const BEFORE_LAUNCH:="Just before the launch"

## The save that leads from orbit back to the basin. A game that was closed up
## there finds it again among the saves, by its name and the moment of the launch.
func way_back() -> String:
	if not bool(sim.get_departure().get("in_orbit",false)):
		return ""
	var left_at:=float(sim.get_tick())/1000000.0-float(sim.get_departure()["seconds"])
	for entry in terminal.saves.library.entries():
		if entry["readable"] and entry["name"]==BEFORE_LAUNCH and absf(float(entry["played_s"])-left_at)<2.0:
			return entry["path"]
	return ""

## Leaves the crash site. The game is saved first: a launch is never part of a save.
func launch() -> bool:
	var why: String=terminal.recovery.launch_blocker() if terminal!=null and terminal.recovery!=null else "Unavailable"
	if not why.is_empty():
		last_command="Cannot launch: "+why+"."
		return false
	if fold_arms("launch"):
		return false
	if not String(sim.get_departure()["blocker"]).is_empty():
		last_command="Cannot launch: "+String(sim.get_departure()["blocker"])+"."
		return false
	var path: String=terminal.saves.library.save(BEFORE_LAUNCH)
	if path.is_empty():
		last_command="Cannot launch: the save before it could not be written."
		return false
	if not sim.start_departure():
		last_command="The launch was refused."
		return false
	departure_view.saved=path
	drive_notice=""
	release_drive()
	last_command=""
	set_work_view(false)
	return true

## While a rock's light is read, the eye turns to it, closes in, holds, and lets go.
func hold_on_rock() -> void:
	var wide:=100.0 if work_view else 82.0
	var read: float=terminal.recovery.light_progress() if terminal!=null and terminal.recovery!=null else -1.0
	if read<0.0:
		camera.fov=wide
		return
	var held:=smoothstep(0.0,0.22,read)*(1.0-smoothstep(0.86,1.0,read))
	var native: Array=terminal.recovery.light_rock["native"]
	var to:=CrashSite.point(native)-camera.global_position
	var radius:=0.5
	var aim:=Basis.looking_at(to)
	camera.global_basis=Basis(camera.global_basis.get_rotation_quaternion().slerp(aim.get_rotation_quaternion(),held))
	# Close enough that the rock fills a third of the picture.
	var close:=clampf(rad_to_deg(2.0*atan(radius/to.length()))*3.2,3.0,wide)
	camera.fov=exp(lerpf(log(wide),log(close),held))

const DRIVE_KEYS := {KEY_W:"forward",KEY_UP:"forward",KEY_S:"back",KEY_DOWN:"back",KEY_A:"left",KEY_LEFT:"left",KEY_D:"right",KEY_RIGHT:"right"}
## Drive keys held now, and those let go since the last step (a tap still moves one step).
var held_drive: Dictionary = {}
var released_drive: Array = []
## Set when the ground stopped a held drive: the same keys do not push again.
var drive_spent := false
## The arms are folding because a drive or hop key asked; held keys then drive.
var folding_arms := false
## Space folded them: "hop" or "launch" follows by itself once they are stowed.
var take_off := ""

## Hold W/S to drive and A/D to turn from the optical feed. True when the key belongs to the drive.
func drive_key(keycode: Key) -> bool:
	if not keycode in DRIVE_KEYS:
		return false
	if float(survival_energy().get("drive_force_n",0.0))<=0.0:
		drive_notice="No way to move yet: install the ground drive (Engineering → Propulsion and ground mobility)."
		last_command=drive_notice
		_refresh()
	elif terminal.take_wheel():
		held_drive[keycode]=true
		released_drive.erase(keycode)
		drive_spent=false
		if fold_arms("drive"):
			return true
		var order:=held_order()
		terminal.report_pulse(sim.set_ground_drive(order.x,order.y),order_text(order))
	return true

## The arms must be stowed to move. When that is all that is missing, the key
## that asked folds them. True while they fold.
func fold_arms(why: String) -> bool:
	var blocker:=String(survival_energy().get("ground_trial_blocker","")) if why=="drive" else String(sim.get_departure()["blocker"]) if why=="launch" else String(sim.get_hop_blocker(int(signf(terminal.recovery.rift_hop())),absf(terminal.recovery.rift_hop())))
	if blocker!="Stow both arms":
		return folding_arms and arms_moving()
	if not arms_moving():
		terminal.stow_for_trial(true)
		if not arms_moving():
			return false
	folding_arms=true
	take_off="" if why=="drive" else why
	drive_notice="Stowing both arms first. "+{"drive":"Keep holding to drive.","hop":"Then the hop starts.","launch":"Then the launch begins."}[why]
	last_command=drive_notice
	_refresh()
	return true

func arms_moving() -> bool:
	for i in [0,1]:
		var arm: Dictionary=sim.get_arm_state(i)
		if arm.get("stowing",false) or arm.get("deploying",false):
			return true
	return false

## Throttle and steer from the held keys; opposite keys cancel out.
func held_order() -> Vector2i:
	var on:=held_drive.keys().map(func(k): return DRIVE_KEYS[k])
	return Vector2i(int("forward" in on)-int("back" in on),int("right" in on)-int("left" in on))

static func order_text(order: Vector2i) -> String:
	var words: Array[String]=[]
	if order.x!=0:
		words.append("Driving %s"%("forward" if order.x>0 else "back"))
	if order.y!=0:
		words.append("turning %s"%("right" if order.y>0 else "left"))
	var text:=", ".join(words)
	return text.left(1).to_upper()+text.substr(1)+"." if not text.is_empty() else "Stopped."

func release_drive() -> void:
	held_drive.clear()
	released_drive.clear()
	drive_spent=false
	if sim!=null and sim.has_method("set_ground_drive"):
		sim.set_ground_drive(0,0)

## Repeats the held order to the native drive, which stops by itself if this stops.
func hold_drive() -> void:
	if folding_arms:
		if arms_moving():
			return
		folding_arms=false
		if not held_drive.is_empty():
			drive_spent=false
			drive_notice=order_text(held_order())
		else:
			drive_notice=""
			var wanted:=take_off
			take_off=""
			# Whoever opened the computer meanwhile has something else in mind.
			if not terminal.menu.visible and eye_online:
				if wanted=="launch":
					launch()
				elif wanted=="hop":
					terminal.recovery.hop_rift()
				_refresh()
	if held_drive.is_empty():
		return
	if terminal.menu.visible or not eye_online:
		release_drive()
	elif not drive_spent and not sim.set_ground_drive(held_order().x,held_order().y):
		drive_spent=true

func settle_drive() -> void:
	if held_drive.is_empty():
		return
	if held_order()!=Vector2i.ZERO and not survival_energy().get("ground_drive_held",false):
		drive_spent=true
	if released_drive.is_empty():
		return
	for k in released_drive:
		held_drive.erase(k)
	released_drive.clear()
	var order:=held_order()
	if order==Vector2i.ZERO:
		# Keep the native reason on screen if the ground ended the drive.
		if not drive_spent:
			drive_notice="Stopped."
		sim.set_ground_drive(0,0)
	elif not drive_spent:
		drive_notice=order_text(order)

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and hand_drill!=null:
		hand_drill.down=false
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and free_flight!=null:
		free_flight.let_go()
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and not held_drive.is_empty():
		release_drive()

## Off the spine, the way back: distance and direction to the foot of the ramp.
func ramp_hint() -> String:
	var p: PackedFloat64Array=sim.get_position()
	var to_foot:=Vector2(-p[0],CrashGround.RAMP_FOOT+0.6-p[1])
	if p[1]<CrashGround.RAMP_FOOT and absf(p[0])<=CrashGround.RAMP_HALF:
		return "ON THE RAMP"
	return "RAMP "+direction_text(to_foot)

## Distance and direction from the hull to a native x, y offset.
func direction_text(offset: Vector2) -> String:
	var bearing:=wrapf(rad_to_deg(atan2(offset.y,offset.x))-float(survival_energy().get("heading_degrees",0.0)),-180.0,180.0)
	return "%.0f m, %s" % [offset.length(),"AHEAD" if absf(bearing)<10.0 else "%.0f° %s"%[absf(bearing),"RIGHT" if bearing>0.0 else "LEFT"]]

func _mount_terminal() -> void:
	play_link = PlayLink.new()
	add_child(play_link)
	play_link.mount(self)
	terminal = EngineeringTerminal.new()
	add_child(terminal)
	terminal.mount(self)
	if integrated_awakening and not research_demo:
		terminal.menu.visibility_changed.connect(_sync_hud_visibility)
		_sync_hud_visibility()
		photo_mode = PhotoMode.new()
		add_child(photo_mode)
		photo_mode.mount(self)
		# Last, so F6 reaches it before anything else that listens for keys.
		successor_design = SuccessorDesign.new()
		add_child(successor_design)
		successor_design.mount(self)
		voyage_desk = VoyageDesk.new()
		add_child(voyage_desk)
		voyage_desk.mount(self)
		yard_desk = YardDesk.new()
		add_child(yard_desk)
		yard_desk.mount(self)
		design_desk = DesignDesk.new()
		add_child(design_desk)
		design_desk.mount(self)
		ship_history = ShipHistory.new()
		add_child(ship_history)
		ship_history.mount(self)
		living_view = LivingView.new()
		add_child(living_view)
		living_view.mount(self)
		new_view = NewWorldView.new()
		add_child(new_view)
		new_view.mount(self)
		new_world_desk = NewWorldDesk.new()
		add_child(new_world_desk)
		new_world_desk.mount(self)
		star_view = StarView.new()
		add_child(star_view)
		star_view.mount(self)
		star_desk = StarDesk.new()
		add_child(star_desk)
		star_desk.mount(self)
		family_desk = FamilyDesk.new()
		add_child(family_desk)
		family_desk.mount(self)
		wreck_notes = WreckNotes.new()
		add_child(wreck_notes)
		wreck_notes.mount(self)
		waking_desk = WakingDesk.new()
		add_child(waking_desk)
		waking_desk.mount(self)
		center_desk = CenterDesk.new()
		add_child(center_desk)
		center_desk.mount(self)
		swarm_desk = SwarmDesk.new()
		add_child(swarm_desk)
		swarm_desk.mount(self)
		great_desk = GreatDesk.new()
		add_child(great_desk)
		great_desk.mount(self)
		plan_desk = PlanDesk.new()
		add_child(plan_desk)
		plan_desk.mount(self)
		achievement_show = AchievementShow.new()
		add_child(achievement_show)
		achievement_show.mount(self)
		hold_while_reading = get_tree().current_scene == self
		pause_menu = PauseMenu.new()
		add_child(pause_menu)
		pause_menu.mount(self)
		bug_report = BugReport.new()
		add_child(bug_report)
		bug_report.mount(self)

func set_graphics(name: String) -> void:
	graphics_preset = name
	VisualQuality.apply(world_environment, world_sun, name)
	VisualQuality.smooth(feed, name, feed.size.x >= 480)
	_refresh()

func _sync_hud_visibility() -> void:
	hold_waived = false
	status_panel.visible=not terminal.menu.visible

func _build_interface() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	blackout = ColorRect.new()
	blackout.color = Color.BLACK
	blackout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(blackout)
	blackout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	feed = SubViewport.new()
	feed.use_debanding = true  # night skies are slow, dark ramps
	feed.name = "OpticalSensorFeed"
	feed.size = Vector2i(160, 90)
	feed.render_target_update_mode = SubViewport.UPDATE_DISABLED
	feed.world_3d = get_world_3d()
	add_child(feed)
	image = TextureRect.new()
	image.texture = feed.get_texture()
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_SCALE
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = OpticalFeed.SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("grade", 1.0 if integrated_awakening and not research_demo else 0.0)
	image.material = mat
	layer.add_child(image)
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	image.hide()
	if integrated_awakening and not research_demo:
		markers = RockMarkers.new()
		layer.add_child(markers)
		markers.mount(self)
		send_off = SendOff.new()
		add_child(send_off)
		send_off.mount(self)
		site_guide = SiteGuide.new()
		layer.add_child(site_guide)
		site_guide.mount(self)
		hand_drill = HandDrill.new()
		layer.add_child(hand_drill)
		hand_drill.mount(self)
	var panel := PanelContainer.new()
	status_panel=panel
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.015, 0.025, 0.03, 0.92)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", style)
	layer.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_top = -146
	if integrated_awakening and not research_demo:
		panel.offset_top=-96
		panel.grow_vertical=Control.GROW_DIRECTION_BEGIN
		image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	status = Label.new()
	status.add_theme_color_override("font_color", Color(0.67, 0.90, 0.78))
	status.add_theme_font_size_override("font_size", 16 if integrated_awakening and not research_demo else 18)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(status)
	if integrated_awakening and not research_demo:
		# The label keeps the complete plain text; the HUD lays it out.
		status.hide()
		panel.theme = InterfaceTheme.theme()
		panel.add_theme_stylebox_override("panel", CameraHud.scrim())
		hud = CameraHud.new()
		panel.add_child(hud)

## Colour Filter Wheel Mk I: shader settings from the native filters; colour
## only while the probe is stationary (one exposure per filter).
var colour_bands_seen := -1
## What F does at a rock, for the list of keys.
const ROCK_KEYS := {"line_up":"line up with the rock","bit":"grind a drill bit","drill":"drill the rock"}
var feed_full_size := OpticalFeed.BASELINE
func probe_moving() -> bool:
	if sim == null or not ready_for_boot:
		return false
	var v: PackedFloat64Array = sim.get_velocity()
	var spin: bool = survival_energy().get("ground_trial_active", false)
	return spin or (v.size() >= 3 and Vector3(v[0], v[1], v[2]).length() > 1e-6)

func feed_colour(lens: Dictionary, moving: bool) -> Dictionary:
	var filters: Dictionary = sim.get_colour_filters() if sim != null and ready_for_boot and sim.has_method("get_colour_filters") and bool(lens.get("installed", false)) else {}
	var colour := OpticalFeed.colour_mode(filters, moving, int(lens.get("mirror", 0)))
	var mat := image.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("band_mask", colour["mask"] if colour["active"] else Vector3.ZERO)
		mat.set_shader_parameter("saturation", colour["saturation"] if colour["active"] else 0.0)
	if colour_bands_seen >= 0 and eye_online:
		var notice := OpticalFeed.colour_notice(colour_bands_seen, colour)
		if not notice.is_empty():
			last_command = notice
	colour_bands_seen = int(colour["bands"])
	return colour

func _build_world() -> bool:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	# By its project path: in a packaged copy the file lives inside the game's own archive.
	if doc.append_from_file(WRECK, state) != OK:
		return false
	var wreck := doc.generate_scene(state)
	if wreck == null:
		return false
	add_child(wreck)
	wreck_model = wreck
	initial_hull_basis = wreck.transform.basis
	var hardware := InstalledHardware.new()
	if hardware.mount_to(wreck):
		installed_hardware = hardware
	else:
		hardware.free()
	var eye := wreck.find_child("OpticsSocket", true, false) as Node3D
	var core := wreck.find_child("CoreSocket", true, false) as Node3D
	if eye == null or core == null:
		return false
	var facing := eye.global_position - core.global_position
	if facing.length_squared() < 0.01:
		return false
	facing = facing.normalized()
	optical_axis=facing
	# Actual model socket, not a third-person camera. A provisional low-res
	# sensor points outward along the core-to-optics axis.
	camera = Camera3D.new()
	camera.fov = 82.0 if integrated_awakening and not research_demo else 53.0
	camera.near = 0.05
	camera.far = 900.0
	feed.add_child(camera)
	camera.global_position = eye.global_position + facing * 0.4
	camera.look_at(camera.global_position + facing - Vector3.UP * (0.55 if integrated_awakening and not research_demo else 0.15))
	camera.current = true
	initial_optical_position = camera.global_position
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = VisualQuality.HAZE
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.65, 0.68, 0.73)
	env.environment.ambient_light_energy = 0.65
	add_child(env)
	world_environment = env.environment
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-27, -42, 0) if integrated_awakening and not research_demo else Vector3(-35, -35, 0)
	sun.light_energy = 1.2
	if integrated_awakening and not research_demo:
		sun.shadow_enabled=true
		sun.directional_shadow_max_distance=70.0
	add_child(sun)
	time_lapse.setup(self)
	world_sun = sun
	graphics_preset = VisualQuality.preset_from_args(OS.get_cmdline_user_args(), VisualQuality.suggested() if saved_graphics.is_empty() else saved_graphics)
	var preset_settings := VisualQuality.apply(world_environment, world_sun, graphics_preset)
	VisualQuality.smooth(feed, graphics_preset, false)
	if integrated_awakening and not research_demo:
		opening_sky = OpeningSky.new()
		opening_sky.mount(world_environment)
		ground_bounce = VisualQuality.bounce_light(world_sun)
		night_sky_light = VisualQuality.star_light()
		add_child(night_sky_light)
		add_child(ground_bounce)
		HullDust.apply(wreck_model)
		hull_detail=HullDetail.new()
		hull_detail.marks=TrackMarks.new()
		hull_detail.marks.setup(Array(HullDetail.TRACK_X,TYPE_FLOAT,"",null),0.25,HullDetail._loop_length()/HullDetail.TRACK_PLATES,240)
		# The crest is bare rock, and nothing prints in flight.
		hull_detail.on_dust=func(at: Vector3) -> bool: return at.y<-0.05 and not (sim!=null and sim.has_method("get_hop") and sim.get_hop().get("in_flight",false))
		add_child(hull_detail.marks)
		hull_detail.mount(wreck_model)
	HullMaterials.apply(wreck_model, preset_settings)
	if integrated_awakening and not research_demo:
		hop_jet=HopJet.new()
		add_child(hop_jet)
		native_arm=NativeArmVisual.new()
		native_arm.name="NativePortManipulator"
		add_child(native_arm)
		if not native_arm.mount(wreck):
			return false
		Surfaces.shrink=preset_settings["surfaces"]
		brace_arm=BraceArmVisual.new()
		brace_arm.name="StarboardBraceArm"
		add_child(brace_arm)
		if not brace_arm.mount(wreck):
			return false
		crash_site=CrashSite.new()
		crash_site.name="OpeningCrashSite"
		add_child(crash_site)
		crash_site.build(terminal.recovery.SOURCES)
		sun_furnace=SunFurnace.new()
		add_child(sun_furnace)
		mirror_field=MirrorField.new()
		add_child(mirror_field)
		launch_gear=LaunchGear.new()
		add_child(launch_gear)
		flyer=Flyer.new()
		add_child(flyer)
		worker_view=WorkerView.new()
		add_child(worker_view)
		worker_view.mount(self)
		departure_view=DepartureView.new()
		free_flight=FreeFlight.new()
		add_child(free_flight)
		free_flight.mount(self,image.get_parent())
		free_flight.marks.get_parent().move_child(free_flight.marks,markers.get_index()+1)
		add_child(departure_view)
		furnace_tender=FurnaceTender.new()
		add_child(furnace_tender)
		wreck_salvage=WreckSalvage.new()
		add_child(wreck_salvage)
		if hull_detail!=null:
			hull_burden=HullBurden.new()
			hull_burden.mount(hull_detail,wreck_salvage)
			var shed_view:=ShedView.new()
			add_child(shed_view)
			shed_view.mount(self,hull_burden)
		crash_ground=CrashGround.new()
		hull_detail.marks.press=crash_ground.press
		hull_detail.marks.release=crash_ground.release
		crash_ground.name="OpeningCrashGround"
		add_child(crash_ground)
		crash_ground.build(crash_site,terminal.recovery.SOURCES,preset_settings)
		if preset_settings["dust"] > 0.0:
			var dust_air := DustAir.new()
			add_child(dust_air)
			dust_air.mount(crash_ground.floor_y,preset_settings["dust"])
			moving_air=MovingAir.new()
			add_child(moving_air)
			moving_air.mount(crash_ground.floor_y)
			crash_site.air=moving_air
		return true
	var floor_mesh := BoxMesh.new()
	floor_mesh.size = Vector3(80, 0.4, 80)
	_surface(floor_mesh, Vector3(0, -1.2, 0), Color(0.39, 0.33, 0.27))
	# Local placeholder terrain: not a claim about the canonical crash world.
	var lateral := facing.cross(Vector3.UP).normalized()
	for i in range(9):
		var rock := SphereMesh.new()
		rock.radial_segments = 7
		rock.rings = 4
		rock.radius = 0.35 + float(i % 3) * 0.3
		rock.height = rock.radius * 1.5
		var pos := eye.global_position + facing * (3.5 + float(i) * 1.7) + lateral * (float(i % 3) - 1.0) * 2.3
		pos.y = -1.0 + rock.height * 0.5
		_surface(rock, pos, Color(0.24 + float(i % 3) * 0.08, 0.23, 0.22))
	return true

# Actual native coordinates, same convention as the main world adapter.
static func native_point(p: PackedFloat64Array) -> Vector3:
	return Vector3(p[1],p[2],-p[0])

func sync_specimens() -> void:
	if not integrated_awakening or research_demo or terminal.recovery==null:
		return
	if not eye_online and terminal.recovery.plot!=null and terminal.recovery.plot.online:
		var empty: Array[Dictionary]=[]
		terminal.recovery.plot.set_readout(false,PackedFloat64Array(),empty)
	if survey_view==null:
		survey_view=Node3D.new()
		survey_view.name="NativeSpecimenGeometry"
		add_child(survey_view)
	for source in terminal.recovery.sources():
		var id: String=source["id"]
		if not specimen_markers.has(id):
			var part:=MeshInstance3D.new()
			part.name=id
			# The same rock the test pictures show, no larger than its native sphere.
			part.mesh=SampleLook.mesh_of(source["lot"],2)
			part.scale=SampleLook.size_of(source["lot"],0.06)
			part.rotation.y=float(String(source["id"]).hash()%360)
			part.material_override=SampleLook.material_of(source["lot"])
			part.material_override.set_shader_parameter("size",SampleLook.look_of(source["lot"])["size"]*7.0)
			survey_view.add_child(part)
			specimen_markers[id]=part
		var marker: MeshInstance3D=specimen_markers[id]
		var center: PackedFloat64Array=sim.get_body_center(id) if ready_for_boot and eye_online else PackedFloat64Array()
		marker.visible=center.size()==3
		if marker.visible:
			marker.global_position=native_point(center)

func _surface(mesh: Mesh, pos: Vector3, color: Color) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	instance.material_override = mat
	add_child(instance)
	instance.position = pos

func _process(delta: float) -> void:
	# Hurried work is the simulation's load, not the picture's.
	if running and work_rate<=1.0 and not time_lapse.active:
		# The 3D world is rendered by the root viewport at monitor resolution,
		# even while the optical feed is only a few hundred pixels wide. Scale
		# that expensive view separately; do not degrade the readable UI.
		world_frames.apply(get_viewport(),delta)
		if feed!=null and feed.render_target_update_mode==SubViewport.UPDATE_ALWAYS:
			steady_frames.apply(feed,delta)
	if running:
		work_rate=work_rate_after(delta)
		var began:=Time.get_ticks_usec()
		step(held_step() if time_held() else delta)
		if send_off!=null:
			send_off.sync(delta)
		if time_lapse.active:
			time_lapse.pace_to_machine((Time.get_ticks_usec()-began)/1e6,delta)
	pace_feed(delta)

## The onboard computer covers the whole picture and shows it only as a dark blur. Drawing the
## world sixty times a second behind it took most of a laptop's graphics chip, so there it is
## drawn now and then: a little oftener while the rail shows the work going on.
const BEHIND_MENU_S := 0.5
const BEHIND_WORK_S := 0.1
var feed_wait := 0.0
var feed_paced := false
func pace_feed(delta: float) -> void:
	if terminal==null or terminal.menu==null or not eye_online:
		feed_paced=false
		return
	# While the game stands still (photo mode, an upgrade shown) others say when the eye draws.
	if not running or not terminal.menu.visible:
		if feed_paced:
			feed.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		feed_paced=false
		return
	if feed.render_target_update_mode==SubViewport.UPDATE_DISABLED:
		return   # the far world has put the eye to rest
	feed_wait-=delta
	var due:=feed_wait<=0.0 or not feed_paced
	feed_paced=true
	if due:
		feed_wait=BEHIND_WORK_S if terminal.work_panel!=null and terminal.work_panel.visible and terminal.work_panel.screen.visible else BEHIND_MENU_S
	feed.render_target_update_mode=SubViewport.UPDATE_ONCE if due else SubViewport.UPDATE_DISABLED

## Work that needs nothing from the player goes faster the longer it runs: a cut
## of eight minutes takes well under one to watch. The simulation still takes every
## one of its own steps, and the work costs the same energy.
const WORK_RATE := 12.0
const ARM_RATE := 3.0          # an arm on its way is worth watching, and is steered as it goes
const WORK_REAL_S := 1.5       # at true speed first, so it is clear what began
const WORK_RAMP := 4.0         # times faster, more each second
var moving_air: Node3D
var steady_frames: RefCounted = preload("res://earned_eye/steady_frames.gd").new()
var world_frames: RefCounted = preload("res://earned_eye/steady_frames.gd").new()
var work_rate := 1.0
var work_seen_s := 0.0

## How fast the work going on now may run: 1 when the player has a hand in it.
func work_pace() -> float:
	if not opening_available() or time_lapse.active or departing.get("flying",false) or not flying_free.is_empty():
		return 1.0
	var route=terminal.recovery
	if route.jose_engaged or probe_moving() or route.surveying or sim.get_hop().get("in_flight",false):
		return 1.0
	var power:=survival_energy()
	if power.is_empty() or power["critical"] or power["hibernate"]:
		return 1.0
	if hand_drill!=null and hand_drill.busy():
		return 1.0
	var phase: Dictionary=sim.get_phase_cycle()
	if not phase.is_empty() or not sim.get_outcrop_job().is_empty() or not String(sim.get_flight_core().get("cutting","")).is_empty():
		return WORK_RATE
	return ARM_RATE if route.state not in ["idle","complete","blocked"] else 1.0

## José's drives go by faster too, but never in steps so long that he would miss his mark.
const JOSE_RATE := 3.0
const JOSE_STEP_S := 0.1

func work_rate_after(delta: float) -> float:
	if terminal.recovery.jose_engaged and not time_lapse.active:
		return clampf(JOSE_STEP_S/maxf(delta,0.001),1.0,JOSE_RATE)
	var pace:=work_pace()
	work_seen_s=work_seen_s+delta if pace>1.0 else 0.0
	return clampf(1.0+WORK_RAMP*(work_seen_s-WORK_REAL_S),1.0,pace)

## Time stands still while the onboard computer is open, the battery is draining
## and nothing the player started is running. Charging, experiments, arm work and
## driving carry on, so nothing is ever waited for in vain.
func time_held() -> bool:
	return hold_while_reading and not hold_waived and terminal.menu.visible and could_hold()

## The screens where the machines are watched at work. Reading anywhere else stays free.
const MACHINE_SCREENS := ["Workers", "Recovery"]

func held_step() -> float:
	var passes := MOMENT_S if moment_owed else 0.0
	moment_owed = false
	return passes

func machines_working() -> bool:
	if time_lapse.furnace_baking() or time_lapse.tender_busy():
		return true
	for id in [CrashSite.BOT["id"], CrashSite.BOT2["id"], CrashSite.SCOUT["id"]]:
		if sim.get_bot(id).get("working", false):
			return true
	if not String(sim.get_recycler().get("lot", "")).is_empty() or sim.get_laboratory().get("busy", false):
		return true
	return sim.get_hauler().get("ordered", false) or sim.get_dock().get("working", false) or sim.get_flyer().get("ordered", false)

func could_hold() -> bool:
	if not opening_available() or time_lapse.active or departing.get("flying",false):
		return false
	var power := survival_energy()
	if power.is_empty() or power["hibernate"] or power["depleted"] or float(power["net_w"]) >= 0.0:
		return false
	if terminal.press!=null and terminal.press.active or terminal.active_module in MACHINE_SCREENS and machines_working():
		return false
	var route = terminal.recovery
	if route.jose_engaged or route.state not in ["idle","complete","blocked"] or folding_arms or arms_moving() or probe_moving():
		return false
	if not sim.get_phase_cycle().is_empty() or not sim.get_outcrop_job().is_empty() or sim.is_scanning() or sim.get_hop().get("in_flight",false):
		return false
	return not sim.get_propellant_run().get("active",false) and String(sim.get_flight_core().get("cutting","")).is_empty() and not CrashSite.rock_ids().any(func(rock): return sim.get_bulk_degas(rock).get("baking",false))

## The long middle of a launch is shown faster than it happens.
func flight_rate() -> float:
	return DepartureView.rate(float(departing["seconds"]),float(departing["burn_s"])) if departing.get("flying",false) else 1.0

## The sample changer keeps its hands off while the player uses the arm or the Research screen.
func share_the_lab() -> void:
	if sim.has_method("set_laboratory_clear"):
		sim.set_laboratory_clear(terminal.recovery != null and terminal.recovery.state in ["idle","complete"] and not (terminal.menu.visible and terminal.active_module=="Research") and not (terminal.press!=null and terminal.press.active))

## The ship is away to another world, or looks at it: another picture, other keys, its own pace of time.
func at_living_world() -> bool:
	return away_view()!=null

## Whose picture that is. None while the ship is at home.
## The first that is busy has the picture. Those after it rest.
func _sync_away() -> bool:
	if living_view.sync() or new_view.sync():
		star_view.rest()
		return true
	return star_view.sync()

func away_view() -> Node:
	return new_view if new_view!=null and new_view.busy() else living_view if living_view!=null and living_view.busy() else star_view if star_view!=null and star_view.busy() else null

func step(delta: float) -> void:
	frame_delta=delta if is_finite(delta) else 0.0
	if ready_for_boot and sim != null and is_finite(delta) and delta > 0:
		hold_drive()
		drive_delta=delta
		if worker_view!=null:
			worker_view.steer()
		if not flying_free.is_empty():
			if terminal.menu.visible or not eye_online or departure_view.asking():
				free_flight.let_go()
			free_flight.wheel.steer(sim,terminal.menu.visible or not eye_online)
			free_flight.tug.steer(sim,terminal.menu.visible or not eye_online)
			free_flight.steer(sim)
		share_the_lab()
		if hand_drill!=null:
			hand_drill.before(sim)
		var advanced: bool = away_view().step(delta) if at_living_world() else time_lapse.step(delta) if time_lapse.active else sim.advance_ticks(int(round(minf(delta, 0.25) * flight_rate() * work_rate * 1_000_000.0)))
		if not advanced:
			ready_for_boot = false
			last_command = "Native simulation tick refused. Optical feed disabled."
		settle_drive()
		if hand_drill!=null and ready_for_boot:
			hand_drill.after(sim,delta)
	_refresh()
	if interface_cues!=null:
		interface_cues.observe_flight(departing if ready_for_boot else {},free_flight.voyage if free_flight!=null else {},delta if is_finite(delta) else 0.0)
	if departure_view!=null:
		departure_view.show_dock=free_flight.look_at_dock
		departure_view.ending(departing,self)
		keep_progress()
	if terminal.fix_it != null and ready_for_boot and not research_demo:
		terminal.fix_it.program.sample(sim)
	if integrated_awakening and not research_demo and terminal.recovery != null:
		var previous_state: String=terminal.recovery.state
		terminal.recovery.advance_route()
		terminal.recovery.advance_strip()
		terminal.recovery.advance_take()
		terminal.recovery.advance_survey()
		terminal.recovery.watch_ledge()
		terminal.press.advance(delta if is_finite(delta) else 0.0)
		if terminal.recovery.state!=previous_state:
			_refresh()

func route_optical_power(enable: bool) -> bool:
	if not ready_for_boot or sim == null:
		return false
	var accepted: bool = sim.allocate_power(0, SENSOR_W if enable else 0.0)
	last_command = ("Optical power request accepted." if accepted else "Native runtime refused optical power.") if enable else ("Optical power disconnected." if accepted else "Power disconnect refused.")
	_refresh()
	return accepted

func survival_energy() -> Dictionary:
	if sim == null or not ready_for_boot or not sim.has_method("get_awakening_energy"):
		return {}
	var power: Dictionary = sim.get_awakening_energy()
	# An older installed binding can still show critical telemetry during an update.
	if not power.is_empty() and not power.has("warning"):
		power["warning"] = "Critical reserve." if power.critical else ""
	return power

func set_survival_circuit(subsystem: int, enabled: bool) -> bool:
	if survival_energy().is_empty() or subsystem not in [0,2,3]:
		return false
	var watts := 50.0 if subsystem == 0 else 25.0
	var accepted: bool = sim.allocate_power(subsystem,watts if enabled else 0.0)
	last_command = "Circuit request accepted." if accepted else "Circuit refused: reserve or subsystem unavailable."
	_refresh()
	terminal.refresh()
	return accepted

# Native saves alone are not a player scene checkpoint. Scope this envelope to
# the authored opening, at a quiescent boundary only.
func opening_available() -> bool:
	return integrated_awakening and not research_demo and ready_for_boot and sim!=null and terminal.recovery!=null

func opening_checkpoint_blocker() -> String:
	if not opening_available():
		return "Opening campaign unavailable."
	if sim.has_method("get_departure") and sim.get_departure().get("flying",false) and sim.get_flight().is_empty():
		return "A launch cannot be saved. The game kept a save from just before the launch."
	# An order that failed ("blocked") is over: nothing runs, so it must never
	# keep the player from saving. After a load the arm is simply free again.
	if terminal.recovery.state not in ["idle","complete","blocked"]:
		return "The arm is working. Wait for it to finish, or stop the job."
	for arm_index in [0,1]:
		if not sim.get_held_specimen(arm_index).is_empty():
			return "The arm is holding a specimen. Finish bringing it in first: Recovery, Retry."
	if survival_energy().get("ground_trial_active",false):
		return "Stop ground movement first."
	# A specimen that only sits in the fixture is no obstacle (playtest report 6):
	# it is saved with the checkpoint. A running job is.
	if not sim.get_phase_cycle().is_empty():
		return "Wait for the experiment in the fixture to finish, or abort it."
	for arm_index in [0,1]:
		var arm: Dictionary=sim.get_arm_state(arm_index)
		if arm.get("deploying",false) or arm.get("stowing",false):
			return "Wait for arm motion to settle."
	return ""

func capture_opening_checkpoint() -> String:
	if not opening_checkpoint_blocker().is_empty():
		return ""
	# The native save has no seated specimen, so it is unloaded for the instant
	# of the save and loaded again. No simulation time passes in between.
	var seated: String=sim.get_campaign_crusher_lot()
	var step: int=[0.0,250.0,750.0,1500.0].find(sim.get_campaign_crusher_load_n()) if not seated.is_empty() else 0
	if not seated.is_empty():
		sim.release_campaign_crusher()
	var native: String=sim.save_json()
	if not seated.is_empty() and sim.seat_campaign_crusher(seated) and step>0:
		sim.set_campaign_crusher_load(step)
	if native.is_empty():
		return ""
	var waypoint: String=terminal.recovery.navigation.selected_id if terminal.recovery.navigation != null else ""
	if not terminal.recovery.accepts_navigation(sim,waypoint):
		waypoint=""
	var sources: Array=terminal.recovery.sources()
	var selected: int=clampi(terminal.recovery.selected,0,sources.size()-1)
	var checkpoint: Dictionary={"version":1,"scene":"genesis-opening-v1","native":native,
		"selected_source":selected if selected<terminal.recovery.SOURCES.size() else 0,"reserve_target":terminal.recovery.recharge_target_picker.selected,
		"selected_source_id":sources[selected]["id"],"source_pinned":terminal.recovery.hand_pick==selected,
		"active_project":terminal.chosen_id,"basin_waypoint":waypoint}
	if not seated.is_empty():
		checkpoint["seated_specimen"]=seated
	if not terminal.map_screen.notes.is_empty():
		checkpoint["map_notes"]=terminal.map_screen.notes
	if not terminal.hunches.calls.is_empty():
		checkpoint["hunches"]=terminal.hunches.calls
	if not terminal.crossroads.taken.is_empty():
		checkpoint["crossroads"]=terminal.crossroads.taken
	return JSON.stringify(checkpoint)

## The station cuts two sizes: a test portion and a large sample.
static func portion_mass_ok(value: Variant, station: Dictionary) -> bool:
	return checkpoint_scalar_matches(value,float(station["portion_kg"])) or checkpoint_scalar_matches(value,float(station["large_portion_kg"]))

static func checkpoint_scalar_matches(value: Variant, expected: float) -> bool:
	if not (value is float or value is int):
		return false
	return is_finite(float(value)) and absf(float(value)-expected)<=1e-12

func checkpoint_world_matches(probe: Object) -> bool:
	# Native load has already validated and canonicalized this save. The
	# opening scene additionally requires its fixed authored source contract.
	# A general native save can legitimately contain other masses or lots;
	# those must not replace the opening's remaining acquisition targets.
	var native_save: Variant=JSON.parse_string(probe.save_json())
	if not native_save is Dictionary or not native_save.get("probes") is Array:
		return false
	var probes: Array=native_save["probes"]
	if probes.size()!=1 or not probes[0] is Dictionary or not probes[0].get("static_bodies") is Array:
		return false
	var bodies: Dictionary={}
	for body in probes[0]["static_bodies"]:
		if not body is Dictionary or not body.get("body_id") is String or bodies.has(body["body_id"]):
			return false
		bodies[body["body_id"]]=body
	var receipts: Dictionary={}
	for rec in probe.get_research_knowledge():
		if rec.get("provenance")=="physical intake receipt":
			receipts[rec["lot"]]=rec
	var expected: Dictionary={}
	var expected_bodies: Dictionary={}
	# Every specimen of the ledge, and each piece that came loose after it: all
	# but the last must have been taken in.
	var ledge: Array=[]
	for source in terminal.recovery.SOURCES:
		var count: int=probe.get_specimen_pieces(source["id"])
		# A forged numerical suffix must not turn a checkpoint into an
		# unbounded loop. Native return_specimen never issues more than 99.
		if count<1 or count>terminal.recovery.MAX_SPECIMEN_PIECES:
			return false
		for n in range(1,count+1):
			var piece: Dictionary=terminal.recovery.fresh_piece(source,n)
			if n<count and not receipts.has(piece["lot"]):
				return false
			ledge.append(piece)
	for source in ledge:
		expected[source["lot"]]=true
		var center: PackedFloat64Array=probe.get_body_center(source["id"])
		var receipt: Dictionary=receipts.get(source["lot"],{})
		if center.size()==3:
			if not receipt.is_empty() or not bodies.has(source["id"]):
				return false
			expected_bodies[source["id"]]=true
			var body: Dictionary=bodies[source["id"]]
			if body.get("material_id")!=source["lot"]:
				return false
			# Godot's JSON reader may round a canonical native double by
			# one ULP (e.g. 0.059999999999999998). Allow only a tiny
			# serialization tolerance, not a physically different source.
			if not checkpoint_scalar_matches(body.get("sample_mass_kg"),float(source["mass"])) or not checkpoint_scalar_matches(body.get("radius_m"),CrashSite.RADIUS):
				return false
			var velocity: Variant=body.get("velocity_mps")
			if not velocity is Dictionary or velocity.get("x")!=0.0 or velocity.get("y")!=0.0 or velocity.get("z")!=0.0:
				return false
			for axis in range(3):
				if not is_equal_approx(center[axis],float(source["position"][axis])):
					return false
		elif receipt.get("source_body_id")!=source["id"] or not is_equal_approx(float(receipt.get("collected_mass_kg",-1.0)),float(source["mass"])):
			return false
	# Mine slice 1: the outcrop is optional only so checkpoints saved before
	# it existed still load; when present it must be the authored knob, and
	# every cut sample must be loose at the pickup point or banked.
	var outcrop: Dictionary=probe.get_outcrop(CrashSite.OUTCROP["id"])
	if outcrop.is_empty():
		if bodies.has(CrashSite.OUTCROP["id"]):
			return false
	else:
		var knob: PackedFloat64Array=probe.get_body_center(CrashSite.OUTCROP["id"])
		if knob.size()!=3 or not bodies.has(CrashSite.OUTCROP["id"]) or not checkpoint_scalar_matches(bodies[CrashSite.OUTCROP["id"]].get("radius_m"),float(CrashSite.OUTCROP["radius"])):
			return false
		for axis in range(3):
			if not is_equal_approx(knob[axis],float(CrashSite.OUTCROP["native"][axis])):
				return false
		expected_bodies[CrashSite.OUTCROP["id"]]=true
		var cuts: int=int(outcrop.get("cuts",0))
		var outcrop_total: float=float(outcrop["remaining_kg"])+float(outcrop["extracted_kg"])
		if cuts<0 or not (outcrop_whole(outcrop) or is_equal_approx(outcrop_total,float(CrashSite.OUTCROP["legacy_kg"]))):
			return false
		# Drilled rock is whatever the outcrop gave up beyond its cut samples.
		if float(outcrop.get("drilled_kg",0.0))<-1e-9 or float(outcrop.get("bulk_stock_kg",0.0))>float(outcrop.get("drilled_kg",0.0))+1e-6:
			return false
		var loose: int=0
		for cut in range(1,cuts+1):
			var suffix: String="%02d"%cut
			var chip_id: String=CrashSite.OUTCROP["id"]+":cut-"+suffix
			var chip_lot: String=CrashSite.OUTCROP["id"]+"-cut-"+suffix
			expected[chip_lot]=true
			var receipt: Dictionary=receipts.get(chip_lot,{})
			if bodies.has(chip_id):
				loose+=1
				var chip: Dictionary=bodies[chip_id]
				var chip_center: PackedFloat64Array=probe.get_body_center(chip_id)
				if not receipt.is_empty() or chip.get("material_id")!=chip_lot or chip_center.size()!=3 or not checkpoint_scalar_matches(chip.get("sample_mass_kg"),float(outcrop["chip_kg"])):
					return false
				for axis in range(3):
					if not is_equal_approx(chip_center[axis],float(CrashSite.OUTCROP["pickup"][axis])):
						return false
				expected_bodies[chip_id]=true
			elif receipt.get("source_body_id")!=chip_id or not is_equal_approx(float(receipt.get("collected_mass_kg",-1.0)),float(outcrop["chip_kg"])):
				return false
		if loose>1:
			return false
	# Mine slice 3: a built cache must be the authored site; its rock comes
	# from the outcrop (native load validation checks the mass balance).
	var cache: Dictionary=probe.get_cache(CrashSite.CACHE["id"]) if probe.has_method("get_cache") else {}
	if cache.is_empty():
		if bodies.has(CrashSite.CACHE["id"]):
			return false
	else:
		var bin: PackedFloat64Array=probe.get_body_center(CrashSite.CACHE["id"])
		if bin.size()!=3 or outcrop.is_empty() or not bodies.has(CrashSite.CACHE["id"]) or not checkpoint_scalar_matches(bodies[CrashSite.CACHE["id"]].get("radius_m"),float(CrashSite.CACHE["radius"])):
			return false
		for axis in range(3):
			if not is_equal_approx(bin[axis],float(CrashSite.CACHE["native"][axis])):
				return false
		if float(cache.get("stored_kg",0.0))<0.0 or float(cache.get("stored_kg",0.0))>float(cache.get("capacity_kg",0.0))+1e-6:
			return false
		expected_bodies[CrashSite.CACHE["id"]]=true
	# Mine slice 4: a built research station must be the authored site, built
	# after the cache; each test portion is loose on its bench or banked.
	var station: Dictionary=probe.get_station(CrashSite.STATION["id"]) if probe.has_method("get_station") else {}
	if station.is_empty():
		if bodies.has(CrashSite.STATION["id"]):
			return false
	else:
		var plinth: PackedFloat64Array=probe.get_body_center(CrashSite.STATION["id"])
		if plinth.size()!=3 or cache.is_empty() or not bodies.has(CrashSite.STATION["id"]) or not checkpoint_scalar_matches(bodies[CrashSite.STATION["id"]].get("radius_m"),float(CrashSite.STATION["radius"])):
			return false
		for axis in range(3):
			if not is_equal_approx(plinth[axis],float(CrashSite.STATION["native"][axis])):
				return false
		expected_bodies[CrashSite.STATION["id"]]=true
	# Mine slice 8: a built fabricator must be the authored site, built after
	# the station (native load validation checks its upgrades and proof).
	# The sun furnace stands wherever the player put it; native load has checked the rest.
	if probe.has_method("get_furnace") and bool(probe.get_furnace(0)["built"]):
		for part in ["basin-furnace","basin-furnace-dish"]:
			if not bodies.has(part):
				return false
			expected_bodies[part]=true
	if probe.has_method("get_tender") and bool(probe.get_tender(0).get("built",false)):
		if not bodies.has("basin-tender"):
			return false
		expected_bodies["basin-tender"]=true
	# Sections cut off the wreck lie where native put them, and only native-checked ones load.
	if probe.has_method("get_salvage"):
		for hulk in probe.get_salvage(0).get("hulks",[]):
			if not bodies.has(hulk["body"]):
				return false
			expected_bodies[hulk["body"]]=true
	var fab: Dictionary=probe.get_fabricator(CrashSite.FAB["id"]) if probe.has_method("get_fabricator") else {}
	if not bool(fab.get("exists",false)):
		if bodies.has(CrashSite.FAB["id"]):
			return false
	else:
		var bench_center: PackedFloat64Array=probe.get_body_center(CrashSite.FAB["id"])
		if bench_center.size()!=3 or station.is_empty() or not bodies.has(CrashSite.FAB["id"]) or not checkpoint_scalar_matches(bodies[CrashSite.FAB["id"]].get("radius_m"),float(CrashSite.FAB["radius"])):
			return false
		for axis in range(3):
			if not is_equal_approx(bench_center[axis],float(CrashSite.FAB["native"][axis])):
				return false
		expected_bodies[CrashSite.FAB["id"]]=true
	# Mine slice 6: outcrop B exists only once the survey bot found it; then
	# it must be the authored survey site with its full rock budget, and the
	# arm cannot reach it, so it has no cut samples.
	var site: Dictionary=CrashSite.SCOUT["site"]
	var outcrop_b: Dictionary=probe.get_outcrop(site["id"])
	var scout: Dictionary=probe.get_bot(CrashSite.SCOUT["id"]) if probe.has_method("get_bot") else {}
	if outcrop_b.is_empty():
		if bodies.has(site["id"]):
			return false
	else:
		var b_center: PackedFloat64Array=probe.get_body_center(site["id"])
		if scout.is_empty() or b_center.size()!=3 or not bodies.has(site["id"]) or not checkpoint_scalar_matches(bodies[site["id"]].get("radius_m"),float(site["radius"])):
			return false
		for axis in range(3):
			if not is_equal_approx(b_center[axis],float(site["native"][axis])):
				return false
		if int(outcrop_b.get("cuts",0))!=0 or not outcrop_whole(outcrop_b):
			return false
		expected_bodies[site["id"]]=true
	# Mine slice 10: outcrop C likewise exists only once the scout found it.
	var site_c: Dictionary=CrashSite.SCOUT["next_site"]
	var outcrop_c: Dictionary=probe.get_outcrop(site_c["id"])
	if outcrop_c.is_empty():
		if bodies.has(site_c["id"]):
			return false
	else:
		var c_center: PackedFloat64Array=probe.get_body_center(site_c["id"])
		if scout.is_empty() or outcrop_b.is_empty() or c_center.size()!=3 or not bodies.has(site_c["id"]) or not checkpoint_scalar_matches(bodies[site_c["id"]].get("radius_m"),float(site_c["radius"])):
			return false
		for axis in range(3):
			if not is_equal_approx(c_center[axis],float(site_c["native"][axis])):
				return false
		if int(outcrop_c.get("cuts",0))!=0 or not outcrop_whole(outcrop_c):
			return false
		expected_bodies[site_c["id"]]=true
	if scout.is_empty():
		if bodies.has(CrashSite.SCOUT["id"]):
			return false
	else:
		if station.is_empty() or cache.is_empty() or not bodies.has(CrashSite.SCOUT["id"]) or not checkpoint_scalar_matches(bodies[CrashSite.SCOUT["id"]].get("radius_m"),float(CrashSite.SCOUT["radius"])):
			return false
		expected_bodies[CrashSite.SCOUT["id"]]=true
	var portion_loose: int=0
	var portion_counts: Dictionary=station.get("rock_portions",{})
	for key in portion_counts:
		if not (key in CrashSite.rock_ids()):
			return false
	for portion_rock in CrashSite.rock_ids():
		for n in range(1,int(portion_counts.get(portion_rock,0))+1):
			var suffix: String="%02d"%n
			var portion_id: String=portion_rock+":portion-"+suffix
			var portion_lot: String=portion_rock+"-portion-"+suffix
			expected[portion_lot]=true
			var portion_receipt: Dictionary=receipts.get(portion_lot,{})
			if bodies.has(portion_id):
				portion_loose+=1
				var portion_center: PackedFloat64Array=probe.get_body_center(portion_id)
				if not portion_receipt.is_empty() or bodies[portion_id].get("material_id")!=portion_lot or portion_center.size()!=3 or not portion_mass_ok(bodies[portion_id].get("sample_mass_kg"),station):
					return false
				for axis in range(3):
					if not is_equal_approx(portion_center[axis],float(CrashSite.STATION["bench"][axis])):
						return false
				expected_bodies[portion_id]=true
			elif portion_receipt.get("source_body_id")!=portion_id or not portion_mass_ok(portion_receipt.get("collected_mass_kg"),station):
				return false
	if portion_loose>1:
		return false
	# Mine slice 5: a built mining bot drives its authored route (native load
	# validation checks its bit, cargo and structures).
	var bot: Dictionary=probe.get_bot(CrashSite.BOT["id"]) if probe.has_method("get_bot") else {}
	if bot.is_empty():
		if bodies.has(CrashSite.BOT["id"]):
			return false
	else:
		if station.is_empty() or cache.is_empty() or not bodies.has(CrashSite.BOT["id"]) or not checkpoint_scalar_matches(bodies[CrashSite.BOT["id"]].get("radius_m"),float(CrashSite.BOT["radius"])):
			return false
		expected_bodies[CrashSite.BOT["id"]]=true
	# Mine slice 12: the second miner needs the first, the station and outcrop C.
	var bot2: Dictionary=probe.get_bot(CrashSite.BOT2["id"]) if probe.has_method("get_bot") else {}
	if bot2.is_empty():
		if bodies.has(CrashSite.BOT2["id"]):
			return false
	else:
		if bot.is_empty() or outcrop_c.is_empty() or station.is_empty() or cache.is_empty() or not bodies.has(CrashSite.BOT2["id"]) or not checkpoint_scalar_matches(bodies[CrashSite.BOT2["id"]].get("radius_m"),float(CrashSite.BOT2["radius"])):
			return false
		expected_bodies[CrashSite.BOT2["id"]]=true
	for lot in receipts:
		if not expected.has(lot):
			return false
	# Flight slice 5E: outcrops D and E, the aft ridge and the surveyed crags are
	# optional, but when present they are exactly the authored spheres, never cut.
	for extra in [CrashSite.DEST,CrashSite.RIDGE]+CrashSite.floor_rocks():
		if not bodies.has(extra["id"]):
			if extra!=CrashSite.RIDGE and not probe.get_outcrop(extra["id"]).is_empty():
				return false
			continue
		var extra_center: PackedFloat64Array=probe.get_body_center(extra["id"])
		if extra_center.size()!=3 or not checkpoint_scalar_matches(bodies[extra["id"]].get("radius_m"),float(extra["radius"])):
			return false
		for axis in range(3):
			if not is_equal_approx(extra_center[axis],float(extra["native"][axis])):
				return false
		if extra!=CrashSite.RIDGE:
			var outcrop_d: Dictionary=probe.get_outcrop(extra["id"])
			if outcrop_d.is_empty() or int(outcrop_d.get("cuts",0))!=0 or not outcrop_whole(outcrop_d,float(extra["remaining_kg"])):
				return false
		elif not probe.get_outcrop(extra["id"]).is_empty():
			return false
		expected_bodies[extra["id"]]=true
	for rock in CrashSite.ROCKS:
		var center: PackedFloat64Array=probe.get_body_center(rock["id"])
		if center.size()!=3 or not bodies.has(rock["id"]):
			return false
		# Visible geometry uses the authored radius, so a native save must
		# not introduce a different collision sphere at the same center.
		expected_bodies[rock["id"]]=true
		var rock_body: Dictionary=bodies[rock["id"]]
		if not checkpoint_scalar_matches(rock_body.get("radius_m"),float(rock["radius"])):
			return false
		for axis in range(3):
			if not is_equal_approx(center[axis],float(rock["native"][axis])):
				return false
	# Every native collision body must have corresponding scene geometry.
	if bodies.size()!=expected_bodies.size():
		return false
	for body_id in bodies:
		if not expected_bodies.has(body_id):
			return false
	return true

## Rock comes back a little every day, so an outcrop never holds more than its
## full amount, and what is left plus what was taken is never less.
static func outcrop_whole(info: Dictionary,full:=float(CrashSite.OUTCROP["remaining_kg"])) -> bool:
	var left:=float(info["remaining_kg"])
	return left<=full+1e-6 and left+float(info["extracted_kg"])>=full-1e-6

## A save must come back exactly as it was written. One number may differ: the
## collector's peak is worked out anew from its measured lots, and saves from
## before Dec 26 hold the smaller figure of that time. Empty when anything else does.
static func as_written_now(saved: String, now: String) -> String:
	if saved==now:
		return saved
	var before:=saved.split("\n")
	var after:=now.split("\n")
	if before.size()!=after.size():
		return ""
	for i in before.size():
		if before[i]!=after[i] and not (before[i].strip_edges().begins_with("\"awakening_collector_peak_w\":") and after[i].strip_edges().begins_with("\"awakening_collector_peak_w\":")):
			return ""
	return now

func restore_opening_checkpoint(checkpoint: String) -> bool:
	# Loading replaces the whole game, so unlike saving it needs no quiet moment:
	# a stuck arm or a dead battery must never lock the player out of a save.
	if not opening_available() or checkpoint.is_empty() or checkpoint.to_utf8_buffer().size()>CHECKPOINT_MAX_BYTES:
		return false
	var data: Variant=JSON.parse_string(checkpoint)
	if not data is Dictionary or data.get("version")!=1 or data.get("scene")!="genesis-opening-v1" or not data.get("native") is String:
		return false
	var active_project: Variant=data.get("active_project","")
	var waypoint: Variant=data.get("basin_waypoint","")
	var seated: Variant=data.get("seated_specimen","")
	var map_notes: Variant=data.get("map_notes",[])
	if not EngineeringTerminal.MapScreen.valid_notes(map_notes):
		return false
	var hunches: Variant=data.get("hunches",[])
	if not EngineeringTerminal.Hunches.valid(hunches):
		return false
	var crossroads: Variant=data.get("crossroads",{})
	if not EngineeringTerminal.Crossroads.valid(crossroads):
		return false
	if not waypoint is String or waypoint.length()>128 or not seated is String or seated.length()>128:
		return false
	if not active_project is String or active_project.length()>128:
		return false
	var source: Variant=data.get("selected_source")
	var source_id: Variant=data.get("selected_source_id","")
	var source_pinned: Variant=data.get("source_pinned",false)
	if not source_pinned is bool or not source_id is String or source_id.length()>128 or (data.has("selected_source_id") and source_id.is_empty()):
		return false
	var goal: Variant=data.get("reserve_target")
	if not (source is int or source is float) or not (goal is int or goal is float) or not is_finite(float(source)) or not is_finite(float(goal)):
		return false
	if source!=floorf(source) or source<0 or source>=terminal.recovery.SOURCES.size() or goal!=floorf(goal) or goal<0 or goal>=terminal.recovery.RECHARGE_TARGETS.size():
		return false
	var native: String=data["native"]
	var candidate: Object=ClassDB.instantiate("EverwardSim")
	if candidate==null or not candidate.load_json(native):
		return false
	native=as_written_now(native,candidate.save_json())
	if native.is_empty() or candidate.get_awakening_energy().is_empty() or not checkpoint_world_matches(candidate):
		return false
	if not terminal.recovery.accepts_navigation(candidate,waypoint):
		return false
	# Legacy version-1 checkpoints contain only an authored index. New
	# checkpoints also carry the stable body ID, including dynamic samples.
	var restored_source: int=int(source)
	if not source_id.is_empty():
		restored_source=terminal.recovery.source_index(terminal.recovery.sources_for(candidate),source_id)
		if restored_source<0:
			return false
	# Reject invalid saves before clearing any live presentation state.
	if send_off!=null:
		send_off.forget()
	terminal.recovery.empty_surveys.clear()
	terminal.recovery.lookout=Vector2.INF
	fan_known=-1
	if hull_burden!=null:
		hull_burden.forget()
	loads_before_sleep=PackedFloat64Array()
	if not sim.load_json(native):
		# The live simulation refuses while a job is running. The candidate has
		# just accepted this exact save on a fresh simulation: continue on it.
		candidate.enable_fix_it(false)
		sim=candidate
	var restored_exactly: bool=sim.save_json()==native
	# Checkpoints saved before mine slice 1 gain the untouched outcrop.
	if not CrashSite.seed_outcrop(sim) or not CrashSite.seed_destination(sim):
		return false
	# A miner from before they had their own drills gives the probe its bit back.
	if sim.has_method("reclaim_drill_bit"):
		sim.reclaim_drill_bit()
	# If it no longer fits (an edited save), it simply stays in storage.
	if not String(seated).is_empty():
		sim.seat_campaign_crusher(seated)
	# A test run belongs to the game it was started in.
	if terminal.press != null:
		terminal.press.active=false
		terminal.press.log.clear()
		terminal.press.note=""
	if interface_cues != null:
		interface_cues.stop()
	terminal.map_screen.load_notes(map_notes)
	terminal.hunches.load_calls(hunches)
	terminal.crossroads.load_taken(crossroads)
	terminal.refit.asked=false
	var panel=terminal.recovery
	panel.selected=restored_source
	panel.hand_pick=restored_source if source_pinned else -1
	panel.ledge_checked=-1
	if panel.navigation != null:
		panel.navigation.selected_id=waypoint
	panel.state="idle"
	panel.route.clear()
	panel.index=0
	panel.commanded=false
	panel.command_tick=0
	panel.paused=false
	panel.resume_state=""
	panel.message="Checkpoint restored. Verify systems before continuing."
	panel.select_recharge_target(int(goal))
	last_command="Opening checkpoint restored."
	if living_view!=null:
		living_view.reset()
		new_view.reset()
		star_view.reset()
		star_desk.hide()
	terminal.research_lot=""
	terminal.research_id=""
	terminal.research_message=""
	terminal.comparison_lot=""
	terminal.chosen_id=active_project
	# "Your goal is done" belongs to the game that was just left.
	terminal.chosen_title=""
	terminal.goal_closed=""
	folding_arms=false
	take_off=""
	terminal.seen_question_states.clear()
	terminal.newly_ready_questions.clear()
	if terminal.recovery!=null:
		terminal.recovery.jose_engaged=false
		terminal.recovery.jose_stowed=false
		terminal.recovery.jose_was_driving=false
		terminal.recovery.jose_message=""
	terminal.unlock_causes.clear()
	terminal.last_completed.clear()
	terminal.ever_ready.clear()
	terminal.inspected_id=""
	if terminal.fix_it!=null:
		terminal.fix_it.clear_session()
	terminal.last_energy=null
	terminal.observed_delta=null
	_refresh()
	set_work_view(false) if eye_online else false
	terminal.show_module("Recovery")
	terminal.refresh()
	terminal.hardware_view.forget_news()
	if achievement_show!=null:
		achievement_show.forget()
	if free_flight!=null:
		free_flight.known_old.clear()
	saved_at_s=float(sim.get_tick())/1000000.0
	if departure_view!=null:
		departure_view.saved=way_back()
	progress_kept=JUST_LOADED
	return restored_exactly

const CHECKPOINT_MAX_BYTES:=8388608
static func read_checkpoint_file(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var file:=FileAccess.open(path,FileAccess.READ)
	if file==null or file.get_length()<=0 or file.get_length()>CHECKPOINT_MAX_BYTES:
		return ""
	return file.get_as_text()

static func write_checkpoint_file(path: String,checkpoint: String) -> bool:
	if checkpoint.is_empty() or checkpoint.to_utf8_buffer().size()>CHECKPOINT_MAX_BYTES:
		return false
	var temp: String=path+".stage-"+str(Time.get_ticks_usec())
	if FileAccess.file_exists(temp):
		return false
	var file:=FileAccess.open(temp,FileAccess.WRITE)
	if file==null:
		return false
	file.store_string(checkpoint)
	file.flush()
	var ok: bool=file.get_error()==OK
	file.close()
	if not ok or read_checkpoint_file(temp)!=checkpoint:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
		return false
	# Never remove the existing checkpoint to make a replacement succeed.
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(path))!=OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
		return false
	return read_checkpoint_file(path)==checkpoint

func hibernate() -> bool:
	if survival_energy().is_empty():
		return false
	var ok := true
	if sim.has_method("stop_ground_trial") and survival_energy().get("ground_trial_active",false):
		sim.stop_ground_trial()
	if float(survival_energy()["load_w"])>0.0:
		loads_before_sleep=sim.get_power_allocations()
	for circuit in [0,3,2]:
		if not sim.allocate_power(circuit,0.0):
			ok = false
	last_command = "Passive recharge: powered workloads suspended." if ok else "Load isolation refused."
	_refresh()
	terminal.refresh()
	return ok

## Holding the button takes the nose. Presses reach this only where no panel is in the way;
## what follows is caught early, so a release over a panel still lets go.
func _unhandled_input(event: InputEvent) -> void:
	if at_living_world():
		if event is InputEventMouse and eye_online and not terminal.menu.visible:
			away_view().mouse(event,true)
		return
	if event is InputEventMouseButton and event.pressed and not flying_free.is_empty() and eye_online and not time_lapse.active and not terminal.menu.visible and not departure_view.asking():
		free_flight.mouse(event,markers.feed_rect())

func _input(event: InputEvent) -> void:
	for away in [living_view,new_view,star_view]:
		if away!=null and away.dragging and event is InputEventMouseButton and not event.pressed:
			away.mouse(event,false)
	if free_flight!=null and free_flight.aim!=null and event is InputEventMouse:
		free_flight.mouse(event,markers.feed_rect())

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode==HandDrill.KEY and hand_drill!=null and not event.echo:
		if hand_drill.press(event.pressed) and event.pressed:
			return
	if event is InputEventKey and at_living_world() and eye_online and not event.echo and not (terminal.menu.visible and event.pressed) and away_view().key(event.keycode,event.pressed):
		if event.pressed:
			_refresh()
		return
	if event is InputEventKey and worker_view!=null and worker_view.driving() and not event.echo and not (terminal.menu.visible and event.pressed) and worker_view.key(event.keycode,event.pressed):
		if event.pressed:
			_refresh()
		return
	if event is InputEventKey and not flying_free.is_empty() and free_flight.wheel.driving() and not event.echo and not (terminal.menu.visible and event.pressed) and event.keycode not in [KEY_P,KEY_M]:
		var told: String=free_flight.wheel.key(sim,event.keycode,event.pressed,free_flight.dug)
		if event.pressed:
			last_command=told if told!="" else last_command
			_refresh()
		return
	if event is InputEventKey and not flying_free.is_empty() and free_flight.tug.flying() and not event.echo and not (terminal.menu.visible and event.pressed) and event.keycode not in [KEY_P,KEY_M]:
		var answered: String=free_flight.tug.key(sim,event.keycode,event.pressed)
		if event.pressed:
			last_command=answered
			_refresh()
		return
	# At the controls of a ship of their own, every key is for it, apart from the ones for the game itself.
	if event is InputEventKey and event.pressed and not event.echo and not flying_free.is_empty() and free_flight.craft_view() and not terminal.menu.visible and event.keycode not in [KEY_P,KEY_M]:
		if event.keycode==KEY_V:
			sim.set_flight_scheme("six-degrees" if flying_free["scheme"]=="flight-assist" else "flight-assist")
		elif not free_flight.fleet.key(sim,event.keycode):
			free_flight.key(event.keycode,true)
		_refresh()
		return
	if event is InputEventKey and not event.pressed and not flying_free.is_empty():
		free_flight.key(event.keycode,false)
		return
	if event is InputEventKey and not event.pressed and event.keycode in held_drive:
		released_drive.append(event.keycode)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if time_lapse.active:
			time_lapse.stop("Back to normal time.")
			_refresh()
			return
		if integrated_awakening and not research_demo and eye_online and not terminal.menu.visible:
			var route = terminal.recovery
			if not flying_free.is_empty():
				# A card says "press G": the key does it and the card has been read.
				if event.keycode!=KEY_B and departure_view.asking():
					departure_view.card.hide()
				if event.keycode==KEY_B:
					departure_view.show_card()
				elif event.keycode==KEY_H and free_flight.adrift():
					if sim.call_tow():
						free_flight.let_go()
						last_command="The hauler is on its way to you."
				# It joins and it welds, and never takes the two apart again (docs/NO_LOST_PROGRESS.md).
				elif event.keycode==KEY_G and not free_flight.whole():
					if sim.start_weld():
						last_command=""
					elif free_flight.docked() and not free_flight.welding():
						last_command=String(free_flight.hauling.get("weld_blocker","You are joined already"))+"."
					elif not sim.start_docking():
						last_command=("The break is welded: you are one probe." if free_flight.hauling.get("welded",false) else String(free_flight.hauling.get("weld_blocker","")) if free_flight.welding() else String(flying_free["dock_blocker"]))+("." if not free_flight.hauling.get("welded",false) else "")
					free_flight.let_go()
				elif event.keycode==KEY_G:
					order_dock()
				elif event.keycode==KEY_H and free_flight.docked():
					if free_flight.hauling.get("ordered",false) and free_flight.hauling["cargo"]=="rock":
						sim.recall_hauler()
						last_command="The hauler comes home and stays."
					else:
						send_hauler(free_flight.next_cargo(),free_flight.next_cargo()=="rock")
				elif event.keycode==KEY_T and free_flight.docked() and (free_flight.moored() or free_flight.held_still() or free_flight.works_wait()):
					time_lapse.start()
				elif event.keycode==KEY_Q and free_flight.moored() or event.keycode==KEY_L and free_flight.whole():
					if free_flight.whole():
						free_flight.next_eye()
					else:
						free_flight.from_stern=not free_flight.from_stern
				elif event.keycode==KEY_X and free_flight.sharp() and free_flight.own_view():
					free_flight.closer=not free_flight.closer
				elif event.keycode==KEY_X and free_flight.yard_view():
					free_flight.next_yard_look()
				elif event.keycode==KEY_Y and free_flight.at_old():      # the yard is far off here
					last_command=free_flight.old_key()
				elif event.keycode==KEY_Y and not free_flight.works.is_empty():
					open_yard()
				elif event.keycode==KEY_J:
					where_to()
				elif event.keycode==KEY_U and not free_flight.moored():
					last_command=free_flight.jose.toggle(free_flight)
				elif event.keycode==KEY_K:
					open_center()
				elif event.keycode==KEY_I:
					read_letters()
				elif event.keycode==KEY_O and not free_flight.old.is_empty():
					free_flight.let_go()
					last_command=""
					wreck_notes.open()
				elif event.keycode==KEY_N and free_flight.skin!=null:
					change_body()
				elif event.keycode==KEY_F and free_flight.ready_craft():
					fly_craft(-1)
				elif event.keycode==KEY_F and free_flight.foot_view():
					last_command=free_flight.take_digger()
				elif event.keycode==KEY_V:
					sim.set_flight_scheme("six-degrees" if flying_free["scheme"]=="flight-assist" else "flight-assist")
				else:
					free_flight.key(event.keycode,true)
				_refresh()
				return
			if event.keycode == KEY_N:
				route.cycle_local()
				return
			if event.keycode == KEY_Z:
				site_guide.next_range()
				return
			if event.keycode == KEY_Q and worker_view!=null and not worker_view.built().is_empty():
				if not worker_view.next():
					last_command=worker_view.blocker(worker_view.built()[0])+"."
					route.survey_result=last_command
				_refresh()
				return
			if event.keycode == KEY_J and route.jose_available():
				terminal.ask_jose()
				_refresh()
				return
			if event.keycode == KEY_G and route.state == "complete" and route.wanted_rock() >= 0:
				route.select_source(route.wanted_rock())
			if event.keycode == KEY_G and route.state == "idle" and route.acquisition_allowed():
				route.start_or_retry()
				set_work_view(true)
				return
			# Collecting means the rock beside the probe when no loose specimen is meant.
			if event.keycode == KEY_G and not route.rock_order().is_empty():
				if route.take_rock_order(route.rock_order()):
					set_work_view(true)
				_refresh()
				return
			if drive_key(event.keycode):
				route.survey_result=""
				return
			drive_notice=""
			if event.keycode == KEY_B:
				route.start_survey()
				set_work_view(false)
				_refresh()
				return
			if departing.get("flying",false):
				return
			if event.keycode == KEY_SPACE:
				if route.launch_ready():
					launch()
				else:
					route.hop_rift()
				_refresh()
				return
			if event.keycode == KEY_T:
				route.survey_result=""
				if time_lapse.start():
					set_work_view(false)
				_refresh()
				return
			if event.keycode == KEY_F:
				if route.work_furnace():
					set_work_view(true)
				_refresh()
				return
			if event.keycode == KEY_R:
				route.read_light()
				set_work_view(false)
				_refresh()
				return
			route.survey_result=""
		if event.keycode == KEY_O:
			route_optical_power(true)
		elif event.keycode == KEY_X:
			route_optical_power(false)
		elif event.keycode == KEY_V and not terminal.menu.visible:
			set_work_view(not work_view)
		elif event.keycode == KEY_P and photo_mode!=null and not terminal.menu.visible:
			photo_mode.enter()
		elif event.keycode == KEY_M and interface_cues!=null:
			interface_cues.set_enabled(not interface_cues.enabled)
			_refresh()
		elif event.keycode == KEY_H:
			hibernate()
		elif event.keycode == KEY_C:
			set_survival_circuit(2,true)

static func eligible(energy: Variant, allocations: Variant, integrity: Variant) -> bool:
	if not (energy is float or energy is int) or not is_finite(float(energy)) or float(energy) <= 0.0:
		return false
	if not allocations is PackedFloat64Array or allocations.size() != 4:
		return false
	if not integrity is Dictionary:
		return false
	for value in [allocations[0], allocations[2], integrity.get("sensors"), integrity.get("computation")]:
		if not (value is float or value is int) or not is_finite(float(value)) or float(value) <= 0:
			return false
	# A scan-floor proxy until the native runtime has dedicated camera hardware.
	return allocations[0] >= SENSOR_W and allocations[2] >= COMPUTATION_W

func _refresh() -> void:
	var energy: Variant = null
	var allocation: Variant = null
	var integrity: Variant = null
	if sim != null and ready_for_boot:
		energy = sim.get_stored_energy_j()
		allocation = sim.get_power_allocations()
		integrity = sim.get_integrity()
	eye_online = ready_for_boot and (eligible(energy, allocation, integrity) or time_lapse.active)
	image.visible = eye_online
	sync_specimens()
	if crash_site!=null:
		crash_site.sync(sim if ready_for_boot else null,eye_online)
		if station_tools==null and crash_site.station_visual!=null:
			station_tools=StationTools.new()
			station_tools.mount(crash_site)
		if station_tools!=null and ready_for_boot:
			station_tools.sync(sim)
		if sun_furnace!=null and ready_for_boot and eye_online and sim.has_method("get_furnace"):
			var kiln_now: Dictionary=sim.get_furnace(0)
			var metal_now: Dictionary=sim.get_salvage(0) if sim.has_method("get_salvage") else {}
			kiln_now["melt"]=metal_now.get("melt",{})
			wreck_salvage.sync(metal_now,sim.get_outcrop_job(),native_arm.tool_tip,sim.get_tick())
			if hull_burden!=null and sim.has_method("get_flight_core"):
				hull_burden.sync(sim.get_flight_core(),running)
			if hull_detail!=null:
				var cast_now: Array=metal_now.get("parts",[]).filter(func(p): return p["cast"]).map(func(p): return p["id"])
				hull_detail.fit_wheels("road-wheels" in cast_now)
				var fan_now: bool="fan-array" in cast_now
				# It unfolds in front of you only when it was cast just now, not on loading a save.
				hull_detail.hull.fit_fan(fan_now,fan_known==0 and fan_now)
				fan_known=int(fan_now)
			sun_furnace.sync(kiln_now,sim.get_outcrop_job(),world_sun.global_basis.z,clampf(float(survival_energy().get("irradiance_w_m2",0.0))/1000.0,0.0,1.0))
			var made: Array=metal_now.get("parts",[]).filter(func(p): return p["cast"]).map(func(p): return p["id"])
			mirror_field.sync(kiln_now,made,world_sun.global_basis.z,clampf(float(survival_energy().get("irradiance_w_m2",0.0))/1000.0,0.0,1.0))
			if sim.has_method("get_tender"):
				var bot_now: Dictionary=sim.get_tender(0)
				var way: PackedFloat64Array=bot_now.get("route",PackedFloat64Array())
				if way!=tender_way:
					tender_way=way
					var lane:=PackedVector2Array()
					for i in range(0,way.size(),2):
						lane.append(Vector2(way[i+1],-way[i]))
					crash_ground.clear_lane(lane,0.23)
				furnace_tender.sync(bot_now,kiln_now,sim.get_outcrop_job(),sim.get_body_center(String(bot_now.get("rock",""))),CrashSite.crag_colour(String(bot_now.get("rock",""))),sim.get_tick())
				launch_gear.sync(kiln_now,bot_now,made,furnace_tender.bot.global_transform,CrashSite.crag_colour(String(bot_now.get("rock",""))))
	feed.render_target_update_mode = SubViewport.UPDATE_ALWAYS if eye_online else SubViewport.UPDATE_DISABLED
	var lens: Dictionary = sim.get_optical_lens() if sim != null and ready_for_boot and sim.has_method("get_optical_lens") else {}
	if hull_detail != null and not lens.is_empty() and eye_online:
		var panes: Dictionary = sim.get_colour_filters() if sim.has_method("get_colour_filters") else {}
		hull_detail.hull.fit_eye(1 + int(lens.get("mirror", 0)) if lens.get("installed", false) else 0, Array(panes.get("bands", [])))
	var moving := probe_moving()
	var feed_size := OpticalFeed.feed_size(lens, moving)
	if feed.size != feed_size:
		feed.size = feed_size
		VisualQuality.smooth(feed, graphics_preset, feed_size.x >= 480)
		image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if image.material is ShaderMaterial and integrated_awakening and not research_demo:
		# A coarse picture is rebuilt smoothly from its own few pixels; the first eye also shows its damage.
		image.material.set_shader_parameter("coarse", 1.0 if feed_size.x < 960 else 0.0)
		image.material.set_shader_parameter("hurt", 1.0 if feed_size == OpticalFeed.BASELINE else 0.0)
	var full_size := OpticalFeed.feed_size(lens)
	if full_size != feed_full_size:
		var notice := OpticalFeed.upgrade_notice(feed_full_size, full_size, int(lens.get("mirror", 0)))
		feed_full_size = full_size
		if not notice.is_empty() and eye_online:
			last_command = notice
	var telemetry := "BATTERY / POWER TELEMETRY UNAVAILABLE"
	if allocation is PackedFloat64Array and allocation.size() == 4 and energy is float:
		telemetry = "TEST FIXTURE | BAT %.2f kJ | SENSORS %.0f W | CPU %.0f W" % [energy / 1000.0, allocation[0], allocation[2]]
	var power := survival_energy()
	if not power.is_empty():
		if wreck_model != null and camera != null:
			sync_hull()
		var light_fraction := clampf(float(power["irradiance_w_m2"])/1000.0,0.0,1.0)
		var sky_seconds := float(sim.get_tick())/1_000_000.0
		if aloft():
			sky_seconds = DepartureView.sun_time(sky_seconds-float(departing["seconds"]),float(departing["seconds"]))
			light_fraction = VisualQuality.daylight(sky_seconds)
		if world_sun != null:
			world_sun.light_energy = VisualQuality.SUN_ENERGY*light_fraction
			if integrated_awakening and not research_demo:
				world_sun.rotation = VisualQuality.sun_rotation(sky_seconds)
				world_sun.light_color = VisualQuality.sun_colour(light_fraction)
		if ground_bounce != null:
			# From orbit the lit ground fills half the sky, and metal mirrors it.
			var high := DepartureView.space(float(departing.get("height_m",0.0))) if aloft() else 0.0
			ground_bounce.light_energy = lerpf(VisualQuality.BOUNCE_ENERGY,1.6,high)*light_fraction
			ground_bounce.light_specular = 0.9*high
			# Low down it comes back off the far slopes; up here it comes from right below.
			ground_bounce.rotation = Vector3(deg_to_rad(lerpf(35.0,72.0,high)),world_sun.rotation.y+PI,0.0)
		if night_sky_light != null:
			night_sky_light.light_energy = VisualQuality.starlight(light_fraction)
		var sun_at: Vector3 = world_sun.global_basis.z if world_sun != null else Vector3.UP
		if image != null and image.material is ShaderMaterial:
			if world_environment != null and integrated_awakening and not research_demo:
				world_environment.tonemap_exposure = VisualQuality.eye_exposure(light_fraction, sun_at.y)
			image.material.set_shader_parameter("night", VisualQuality.nightfall(sun_at.y) if integrated_awakening and not research_demo else 0.0)
			if camera != null and integrated_awakening and not research_demo:
				# Light only shows in dust, and there is none up high.
				var air := 1.0-DepartureView.space(float(departing.get("height_m",0.0))) if aloft() else 1.0
				OpticalFeed.aim_shafts(image.material, camera, Vector2(feed.size), sun_at, light_fraction*air, int(VisualQuality.PRESETS.get(graphics_preset, VisualQuality.PRESETS[VisualQuality.DEFAULT])["shafts"]))
		if world_environment != null:
			world_environment.ambient_light_energy = VisualQuality.ambient(light_fraction)
			var glow := VisualQuality.afterglow(sun_at.y) if integrated_awakening and not research_demo else Color.BLACK
			VisualQuality.apply_light(world_environment, light_fraction, glow)
			if integrated_awakening and not research_demo:
				# Presentation only: no world is identified and no sensor data added.
				world_environment.background_color=Color(0.012,0.015,0.018).lerp(VisualQuality.HAZE,light_fraction)
				opening_sky.sync(world_environment.background_color,light_fraction,sun_at,glow)
			if crash_site!=null:
				crash_site.daylight=light_fraction
			if moving_air!=null:
				moving_air.sync(camera.global_position,light_fraction,get_process_delta_time(),crash_ground.ground_y)
		telemetry = "RESERVE %.2f kJ | SOLAR %.1f W | LOAD %.1f W | NET %+.1f W%s" % [energy/1000.0,power["generation_w"],power["load_w"],power["net_w"]," | CRITICAL" if power["critical"] else ""]
	if native_arm!=null:
		native_arm.sync(sim if ready_for_boot else null,eye_online)
	if brace_arm!=null:
		brace_arm.sync(sim if ready_for_boot else null,eye_online)
	var colour := feed_colour(lens, moving)
	var phase := OpticalFeed.phase_label(lens, colour, moving) if eye_online else "FIX_IT // OPTICAL FEED OFFLINE // LOCATION UNKNOWN"
	if eye_online and integrated_awakening and not research_demo:
		phase += " // WORK VIEW" if work_view else " // FORWARD VIEW"
		if work_rate>1.5:
			phase += " // TIME × %.0f" % work_rate
		if float(power.get("drive_force_n",0.0))>0.0 and not departing.get("flying",false):
			phase += " // HEADING "+EngineeringTerminal.heading_text(float(power.get("heading_degrees",0.0))).to_upper()
			if power.get("off_spine",false) and not departing.get("flying",false):
				phase += " // "+ramp_hint()
				if terminal.recovery!=null and terminal.recovery.on_floor():
					var rock: Dictionary=terminal.recovery.floor_rock()
					phase += " // "+CrashSite.rock_name(rock["id"]).to_upper()+" "+terminal.recovery.rock_hint(rock)
	var action_feedback:=last_command
	if integrated_awakening and not research_demo and terminal.recovery!=null and eye_online:
		var recovery=terminal.recovery
		if recovery.state=="blocked":
			action_feedback="Recovery interrupted. "+recovery.message
		elif recovery.paused:
			action_feedback="Recovery paused. Open Recovery to resume."
		elif recovery.state=="deploy":
			action_feedback="Recovery: deploying manipulator."
		elif recovery.state=="approach":
			action_feedback="Recovery: approaching selected specimen."
		elif recovery.state=="delivery":
			action_feedback="Recovery: carrying specimen to intake."
		elif recovery.state in ["idle", "complete"]:
			action_feedback = recovery.optical_prompt()
			if not drive_notice.is_empty():
				# Native reason for a pulse cut short, otherwise the order itself.
				var result: String=power.get("ground_result","")
				action_feedback=result if not power.get("ground_trial_active",false) and not result.is_empty() else drive_notice
				if colour["moving"]:
					action_feedback+=" "+OpticalFeed.MOVING_NOTE
			var turned: float=recovery.survey_progress()
			if turned>=0.0:
				action_feedback="Surveying the basin: %.0f%% of the circle done." % (100.0*turned)
			elif recovery.light_progress()>=0.0:
				action_feedback="Reading %s through the filters: %.0f%% done. Hold still." % [CrashSite.rock_name(recovery.light_rock["id"]),100.0*recovery.light_progress()]
			elif drive_notice.is_empty() and not recovery.survey_result.is_empty():
				action_feedback=recovery.survey_result
	var at_worker: bool=worker_view!=null and worker_view.driving()
	if at_worker:
		phase=worker_view.phase()
		action_feedback=worker_view.prompt()
	if time_lapse.active:
		action_feedback = time_lapse.text()
	var at_world: bool=living_view!=null and _sync_away()
	var away: Node=away_view() if at_world else null
	if away!=null:
		phase=away.phase()
		action_feedback=away.prompt()
	if interface_cues!=null:
		var route=terminal.recovery
		interface_cues.observe(sim if ready_for_boot else null, eye_online, route.state == "blocked", route.recharge_target_fraction)
		interface_cues.observe_machine(sim if ready_for_boot else null,free_flight!=null and free_flight.fire!=null and free_flight.fire.strength>0.02)
		terminal.reserve_strip.present(power, route.recharge_target_fraction)
		if not power.is_empty() and power.critical:
			telemetry = "%s  %.2f kJ | NET %+.1f W | Tab: computer" % [power.warning, energy / 1000.0, power.net_w]
		elif not power.is_empty() and power.hibernate and power.reserve_j >= power.capacity_j * route.recharge_target_fraction:
			action_feedback = "Reserve target reached. Open Power to restart the CPU."
		phase += " // UI TONES ON" if interface_cues.enabled else " // UI TONES OFF"
	if markers!=null:
		markers.refresh()
		markers.visible=not aloft() and not at_world
		site_guide.refresh(flying_free.is_empty() and markers.visible and not at_worker)
		if not flying_free.is_empty():
			free_flight.marks.visible=not at_world and not at_worker and not center_desk.visible and eye_online and not terminal.menu.visible and not departure_view.asking()
			free_flight.marks.queue_redraw()
	if hud!=null:
		hud.reserve.modulate.a=0.0 if star_view!=null and star_view.under_way() else 1.0   # no sun to live from out there
		if not flying_free.is_empty():
			status_panel.visible=not terminal.menu.visible and not center_desk.visible and not free_flight.child_view() and not yard_desk.visible and not (away!=null and away.bare)   # nothing of yours in its picture
		# What can be done here and now, first; the computer and camera last. Out on the
		# basin the switches stay in Power (their keys still work): the row is for driving.
		var key_list: Array=[]
		var basin: bool=terminal.recovery!=null and terminal.recovery.off_spine()
		if eye_online:
			# Specimens and the arm view belong to the crash site, not the open basin.
			if not basin:
				key_list.append_array([["N","next"],["G","acquire"],["V","switch view"]])
			if float(power.get("drive_force_n",0.0))>0.0:
				key_list.append_array([["W S","drive"],["A D","turn"],["J","José drives"],["B","survey"]])
			if worker_view!=null and not worker_view.built().is_empty():
				key_list.append(["Q","drive a worker"])
			if terminal.recovery!=null and not terminal.recovery.readable_rocks().is_empty() and int(terminal.recovery.rock_light(CrashSite.OUTCROP["id"]).get("bands",0))>0:
				key_list.append(["R","read rock"])
			if hand_drill!=null and not hand_drill.kind.is_empty():
				key_list.push_front(["E","hold to lean on the "+HandDrill.WORDS[hand_drill.kind]])
			elif hand_drill!=null and hand_drill.helping:
				key_list.push_front(["E","blow the chips from %s's drill"%play_link.other_name()])
			if terminal.recovery!=null and terminal.recovery.launch_ready():
				key_list.push_front(["Space","launch"])
			elif terminal.recovery!=null and terminal.recovery.rift_ready():
				key_list.push_front(["Space","hop the rift"])
			var kiln: Dictionary=terminal.recovery.furnace_info() if terminal.recovery!=null else {}
			if not kiln.is_empty() and String(terminal.recovery.furnace_order(kiln)["blocker"]).is_empty():
				key_list.append(["F","furnace"])
			elif terminal.recovery!=null and not terminal.recovery.hulk_in_reach().is_empty():
				key_list.append(["F","cut it up"])
			elif terminal.recovery!=null and terminal.recovery.off_spine():
				var order: Dictionary=terminal.recovery.rock_order()
				if not order.is_empty() and String(order["blocker"]).is_empty():
					key_list.append(["F",ROCK_KEYS[order["job"]]])
			key_list.append_array([["T","time-lapse"],["P","photo mode"]])
			if not basin:
				key_list.append(["X","optics off"])
		else:
			key_list.append(["O","optics on"])
		if not power.is_empty() and (not basin or not eye_online):
			key_list.append_array([["C","CPU"],["H","hibernate"]])
		if interface_cues!=null and not basin:
			key_list.append(["M","turn sound off" if interface_cues.enabled else "turn sound on"])
		key_list.append_array([["Tab","onboard computer"],["F6","report a problem"],["Esc","menu"]])
		if at_worker:
			key_list=worker_view.key_list()
		# Nothing else works while time runs fast or the probe is in the air.
		if time_lapse.active:
			key_list=[["Any key","stop"]]
		elif not at_worker and (departing.get("flying",false) or sim!=null and sim.has_method("get_hop") and sim.get_hop().get("in_flight",false)):
			key_list=[["Tab","onboard computer"]]
			if interface_cues!=null:
				key_list.append(["M","turn sound off" if interface_cues.enabled else "turn sound on"])
			if not flying_free.is_empty():
				key_list=free_flight.joined_keys() if free_flight.moored() else [["Any key","take the controls"],["Tab","onboard computer"]] if free_flight.docking() or free_flight.latched() and not free_flight.whole() else [["G","join your stern"],["B","flight log"],["Tab","onboard computer"]] if free_flight.can_dock() else free_flight.flying_keys()
		if away!=null and eye_online:
			key_list=away.key_list()
		var waypoint: String="" if at_world else terminal.recovery.navigation_hint() if terminal.recovery!=null and eye_online and not at_worker and not time_lapse.active and not (sim!=null and sim.has_method("get_hop") and sim.get_hop().get("in_flight",false)) else ""
		hud.present(phase.replace(" // UI TONES ON","").replace(" // UI TONES OFF",""),power,terminal.recovery.recharge_target_fraction if terminal.recovery!=null else 0.0,action_feedback,key_list,waypoint,away.next_line() if away!=null and eye_online else "" if at_worker or time_lapse.active or departing.get("flying",false) or terminal.recovery==null else CameraHud.next_step(terminal.guidance_card.source.text,terminal.recovery!=null and terminal.recovery.g_takes_wanted()))
	status.text = phase + "\n" + telemetry + "\n" + action_feedback + "\nTab: onboard computer   O: optics on   X: optics off" + ("   C: CPU   H: hibernate" if not power.is_empty() else "") + ("   V: switch view" if eye_online and integrated_awakening and not research_demo else "") + ("   P: photo mode" if photo_mode!=null and eye_online else "") + ("   F6: report a problem" if bug_report!=null else "") + ("   M: sound" if interface_cues!=null else "")
