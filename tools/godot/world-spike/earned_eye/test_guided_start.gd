extends SceneTree
## A new player who knows nothing: read the NEXT card, press its button, then
## do only what the card names. The card alone must lead from the blind start
## to a working mining bot and the fabricator's first upgrades, never repeat itself without progress and never run
## the battery flat. No step here may use knowledge the card does not give.
##
## With -- --resume the player also saves, starts the game again and loads the
## save every few steps. The card must lead on just the same.
##
## With -- --from-save=<file> it starts from that save instead of a new game, and
## checks only what is still ahead.
const Machine := preload("res://earned_eye/machine_sounds.gd")
const Scene = preload("res://earned_eye/awakening.tscn")
const Stages := preload("res://earned_eye/plan_stages.gd")
const Novice := preload("res://earned_eye/chaos_novice_observer.gd")
const STEP_LIMIT := 1600
const REPEATS := 6
## Two steps that undo each other come up 15 times each in 30 steps. The most
## honest work repeats is ten drill passes for the first cache.
const CIRCLES := 13
const SAVE_EVERY := 4
const LOADS_WANTED := 20
var eye: Node
var t: CanvasLayer
var r: VBoxContainer
var failures := 0
var reached: Array[String] = []
var lowest_j := INF
var loads := 0
## Why time-lapses ended by themselves.
var stops: Array[String] = []
var quickest := 0.0
## The short road to orbit, which every new game leads down (docs/TWO_HOURS_TO_ORBIT.md).
const ROAD: Array[String] = ["eye","specimen","collector","lens","first filter","true colour","drive","basin","new rock","far rock","ice seam","drill bit","thruster","furnace","tender","tank filled","first flight","scrap","first mirrors","tender sled","last mirrors","launch nozzle","launch tank","launch gas","orbit","the stern"]
## With -- --workshop the card leads through everything the probe can build first.
const WORKSHOP: Array[String] = ["eye","specimen","collector","drive","basin","new rock","drill bit","storage cache","research station","mining bot","probe retains drill","bot at work","fabricator","survey bot","hard rock","cache wall","hard bit","wider trays","mended arm","lens","sharper eye","first filter","true colour","thruster","furnace","tender","tank filled","first flight","far rock","ice seam","fine eye","scrap","road wheels","gas bottle","fan array","first mirrors","tender sled","last mirrors","launch nozzle","launch tank","launch gas","orbit","the stern"]
var milestones: Array[String] = ROAD
var workshop := false
# Optional CHAOS evidence. The legacy test remains callable without this flag.
var chaos_guided := false
var chaos_novice := false

func novice_emit(kind: String, fields: Dictionary) -> void:
	if not chaos_novice:
		return
	var event := fields.duplicate()
	event["event"] = kind
	print("CHAOS_NOVICE ", JSON.stringify(event))

# Read-only progress witnesses. Clock advance or energy drain alone is not work.
# A rising reserve is only considered progress for an explicitly named recharge.
func novice_progress() -> Dictionary:
	var phase: Dictionary=eye.sim.get_phase_cycle()
	var position: PackedFloat64Array=eye.sim.get_position()
	return {"milestones":reached.size(),"storage_kg":eye.sim.get_storage_used_kg(),
		"energy_j":eye.sim.get_stored_energy_j(),"gas_kg":eye.sim.get_flight_readiness().get("propellant_kg",0.0),
		"position":[position[0],position[1],position[2]],"heading":power("heading_degrees"),
		"observations":eye.sim.get_research_observations().size(),"known_lots":eye.sim.get_research_knowledge().size(),
		"fixture":eye.sim.get_campaign_crusher_lot(),"fixture_load_n":eye.sim.get_campaign_crusher_load_n(),
		"phase":"" if phase.is_empty() else "%s | %s | %s"%[phase.get("operation",""),phase.get("state",""),phase.get("lot","")],
		"phase_progress":float(phase.get("work_fraction",phase.get("separation_fraction",phase.get("liquid_fraction",0.0)))),
		"phase_input_j":float(phase.get("input_j",0.0)),"phase_temperature_k":float(phase.get("temperature_k",0.0)),
		"eye":eye.eye_online}

func chaos_emit(kind: String, fields: Dictionary) -> void:
	if not chaos_guided:
		return
	var event := fields.duplicate()
	event["event"] = kind
	print("CHAOS_GUIDED ", JSON.stringify(event))

# The launcher makes a new data home; refuse before creating the scene if the
# real Godot user directory is not within it. Never accept an external save.
func chaos_admit(args: PackedStringArray) -> bool:
	var sandbox := ""
	var found := false
	for arg in args:
		if arg.begins_with("--sandbox=") and not found:
			found = true
			sandbox = arg.substr(10).replace("\\", "/").simplify_path()
		elif arg not in ["--chaos-guided", "--chaos-novice", "--workshop", "--resume"]:
			return false
	if sandbox.is_empty() or not sandbox.is_absolute_path() or ("--workshop" in args and "--resume" in args):
		return false
	var actual := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	if OS.get_name() == "Windows":
		actual = actual.to_lower()
		sandbox = sandbox.to_lower()
	if not actual.begins_with(sandbox + "/"):
		return false
	# The fresh launcher directory must carry its run marker. A broad path
	# such as a real home directory is not itself permission to use it.
	if FileAccess.get_file_as_string(sandbox.path_join(".everward-chaos-guided")) != "everward.chaos-guided/1\n":
		return false
	return not FileAccess.file_exists("user://genesis-opening-v1.json") and (
		not DirAccess.dir_exists_absolute("user://saves") or DirAccess.get_files_at("user://saves").is_empty())

func _initialize() -> void:
	run.call_deferred()

func settle(seconds: float) -> void:
	for i in int(round(seconds*10.0)):
		eye.step(0.1)
	lowest_j=minf(lowest_j,float(eye.sim.get_stored_energy_j()))

var light_asked:=false   # a launch that is ready in good light never waits for it
func power(key: String) -> float:
	return float(eye.survival_energy()[key])

func hold(code: Key, until: Callable, limit: float) -> void:
	press(code,true)
	for i in int(limit*10.0):
		eye.step(0.1)
		if until.call():
			break
	press(code,false)
	settle(3.0)

func press(code: Key, down: bool) -> void:
	var event:=InputEventKey.new()
	event.keycode=code
	event.pressed=down
	eye._unhandled_key_input(event)

func press_focused() -> String:
	var focus: Control=root.gui_get_focus_owner()
	if not (focus is Button) or focus.disabled:
		return "nothing to press"
	var label: String=focus.text
	focus.pressed.emit()
	return label

## What the card says to do with the driving keys, in the order it says it.
func drive_as_told(said: String) -> void:
	var turn:=RegEx.create_from_string("hold ([AD]) to turn (?:right|left) (?:to about )?(\\d+)").search(said)
	if turn!=null:
		var before:=power("heading_degrees")
		# Nobody stops a turn to the degree.
		var wanted:=float(turn.get_string(2))
		wanted-=minf(3.0,0.2*wanted)
		hold(KEY_D if turn.get_string(1)=="D" else KEY_A,func(): return absf(angle_difference(deg_to_rad(before),deg_to_rad(power("heading_degrees"))))>=deg_to_rad(wanted),90.0)
	if "hold W" in said:
		var way:=RegEx.create_from_string("hold W to drive (?:about )?(\\d+) m").search(said)
		var from: PackedFloat64Array=eye.sim.get_position()
		var metres:=float(way.get_string(1)) if way!=null else INF
		if "View eye" in said and way!=null and not "drive about" in said and metres>3.0 and not eye.terminal.drive_goal.is_finite():
			fail("the picture does not mark the spot for: "+said)
		hold(KEY_W,func():
			var at: PackedFloat64Array=eye.sim.get_position()
			return Vector2(at[0]-from[0],at[1]-from[1]).length()>=metres-0.3,12.0)
	light_asked=light_asked or "until the light is right" in said
	if "press T" in said:
		press(KEY_T,true)
		for i in 900:
			eye.step(0.1)
			quickest=maxf(quickest,eye.time_lapse.rate if eye.time_lapse.active else 0.0)
			if not eye.time_lapse.active:
				stops.append(eye.last_command)
				break
		# Any key gives time back before the menu can open.
		if eye.time_lapse.active:
			press(KEY_T,true)
	if "wait for" in said:
		settle(30.0)
	if "press B" in said:
		press(KEY_B,true)
		settle(30.0)
	if not eye.flying_free.is_empty():
		fly_as_told()
		return
	if "press Space to launch" in said:
		eye.interface_cues.enabled=true
		press(KEY_SPACE,true)
		settle(1.0)
		if not bool(eye.sim.get_departure().get("flying",false)):
			# The arms fold first, and then it goes by itself.
			settle(15.0)
			if not bool(eye.sim.get_departure().get("flying",false)):
				fail("one press of Space does not launch: "+eye.last_command+" "+eye.drive_notice)
				return
		if t.menu.visible:
			fail("the launch happens behind the onboard computer")
		for i in 3000:
			eye.step(0.1)
			if bool(eye.sim.get_departure().get("in_orbit",false)):
				break
		if int(eye.interface_cues.machine_heard.get("engine",0))==0 or eye.interface_cues.music.piece!="music_liftoff":
			fail("the launch has no engine sound or no music")
		eye.interface_cues.enabled=false
	elif "press Space" in said:
		# The first press may only fold the arms.
		var gas: float=eye.sim.get_flight_readiness()["propellant_kg"]
		for i in 2:
			if not eye.sim.get_hop()["in_flight"] and eye.sim.get_flight_readiness()["propellant_kg"]==gas:
				press(KEY_SPACE,true)
				settle(15.0)
		settle(15.0)

## The buttons the card names, by the words it uses for them.
func obey(module: String, said: String) -> String:
	match module:
		"eye":
			return "restored the eye"
		"view", "Observe":
			settle(20.0)
			# Some fixture work takes minutes; a player keeps watching.
			for i in 14:
				t.refresh()
				if module!="Observe" or t.guidance_state()["module"]!="Observe":
					break
				settle(20.0)
			return "watched"
		"look":
			drive_as_told(said)
			return "used the keys"
		"Power":
			if "Recharge to" in said:
				var before: PackedFloat64Array=eye.sim.get_power_allocations()
				if t.power_screen.to_target.disabled or not t.power_screen.to_target.text in said:
					fail("the card asks for a recharge the button does not offer: "+said)
				t.power_screen.to_target.pressed.emit()
				if eye.sim.get_power_allocations()!=before:
					fail("the same circuits did not come back on: "+t.power_screen.note.text)
				return "Recharge"
			if "CPU ON" in said:
				t.cpu_button.pressed.emit()
				return "CPU ON"
		"Recovery", "goal_recovery":
			if "Recharge toward" in said and not r.recharge_target_button.disabled:
				r.recharge_target_button.pressed.emit()
				return "Recharge"
			if "José, take the wheel" in said:
				var pressed:=press_focused()
				settle(60.0)
				return pressed
			if "Acquire local specimen" in said and not r.action.disabled:
				var pressed: String=r.action.text
				r.action.pressed.emit()
				return pressed
		"choice":
			# The first way is the short road; -- --other-ways takes the other one each time.
			var road: String=t.crossroads.open
			var pick: String=t.crossroads.ROADS[road]["ways"][1 if "--other-ways" in OS.get_cmdline_user_args() else 0]
			t.crossroads.buttons[pick].pressed.emit()
			if t.crossroads.way(road)!=pick or t.guidance_state()["module"]=="choice":
				fail("choosing '%s' leads nowhere: %s"%[pick,t.guidance.text])
			print("GUIDED took ",pick," at ",int(eye.sim.get_tick()/1000000)," s")
			return "chose "+pick
		"goal_research", "release_fixture", "arm_step":
			return press_focused()
		"power_step":
			var pressed:=press_focused()
			if not pressed in said:
				fail("the card says '%s' but the button is '%s'"%[said,pressed])
			if "Hop" in pressed and t.menu.visible:
				fail("the flight happens behind the onboard computer")
			settle(30.0)
			return pressed
		"fix_it_step":
			var pressed:=press_focused()
			settle(30.0)
			return pressed
	settle(20.0)
	return "nothing to press"

## The button a step leads to must be focused and fully inside the panel.
func on_screen(module: String) -> bool:
	if module in ["eye","view","look","Observe"]:
		return true
	var focus: Control=root.gui_get_focus_owner()
	if not (focus is Button) or not focus.is_visible_in_tree():
		return false
	return not t.module_scroll.is_ancestor_of(focus) or t.module_scroll.get_global_rect().encloses(focus.get_global_rect())

func note_milestones() -> void:
	var done: Dictionary={
		"eye":eye.eye_online,
		"specimen":eye.sim.get_storage_used_kg()>0.0,
		"collector":power("collector_peak_w")>0.0,
		"drive":power("drive_force_n")>0.0,
		"basin":eye.sim.get_position()[2]<-2.7,
		"new rock":not r.survey_info().get("found",[]).is_empty(),
		"drill bit":not eye.sim.get_fitted_drill_bit().is_empty(),
		"storage cache":not r.cache_info().is_empty(),
		"research station":not r.station_info().is_empty(),
		"mining bot":not r.bot_info().is_empty(),
		"bot at work":bool(r.bot_info().get("working",false)),
		"fabricator":bool(r.fab_info().get("exists",false)),
		"survey bot":not r.scout_info().is_empty(),
		"hard rock":r.fab_info().get("rock_proven_hard",{}).values().has(true),
		"cache wall":bool(r.fab_info().get("cache_wall",false)),
		"hard bit":Array(r.fab_info().get("upgrades",[])).any(func(u): return String(u).begins_with("hard-faced-bit")),
		"wider trays":bool(r.fab_info().get("wide_tray",false)),
		"mended arm":bool(r.fab_info().get("starboard_arm",false)),
		"lens":bool(eye.sim.get_optical_lens().get("installed",false)),
		"sharper eye":bool(r.fab_info().get("scan_mirror",false)),
		"thruster":bool(eye.sim.get_flight_readiness().get("thruster_installed",false)),
		"furnace":bool(r.furnace_info().get("built",false)),
		"tender":bool(r.tender_info().get("built",false)),
		"tank filled":float(eye.sim.get_flight_readiness().get("propellant_kg",0.0))>1.0,
		"first flight":int(eye.sim.get_flight_readiness().get("hops_flown",0))>0,
		"probe retains drill":not r.bot_info().is_empty() and not eye.sim.get_fitted_drill_bit().is_empty() and String(r.bot_info().get("drill_bit_lot","")) != eye.sim.get_fitted_drill_bit(),
		"far rock":r.survey_info().get("found",[]).size()>3,
		"fine eye":bool(r.fab_info().get("fine_scan",false)),
		"first filter":not Array(eye.sim.get_colour_filters().get("bands",[])).is_empty(),
		"across the rift":bool(eye.sim.get_hop()["rift_crossed"]),
		"true colour":Array(eye.sim.get_colour_filters().get("bands",[])).size()==3,
		"scrap":not eye.sim.get_salvage(0).is_empty() and eye.sim.get_salvage(0)["scrap_kg"]>0.0,
		"road wheels":bool(r.cast_info("road-wheels").get("cast",false)),
		"gas bottle":bool(r.cast_info("gas-bottle").get("cast",false)),
		"fan array":bool(r.cast_info("fan-array").get("cast",false)),
		"ice seam":r.survey_info().get("found",[]).any(func(rock): return rock["id"]=="crash-crag-w"),
		"first mirrors":bool(r.cast_info("mirror-row-1").get("cast",false)),
		"tender sled":bool(r.cast_info("tender-sled").get("cast",false)),
		"last mirrors":bool(r.cast_info("mirror-row-5").get("cast",false)),
		"launch nozzle":bool(r.cast_info("launch-nozzle").get("cast",false)),
		"launch tank":bool(r.cast_info("launch-tank").get("cast",false)),
		"launch gas":float(eye.sim.get_flight_readiness().get("propellant_kg",0.0))>150.0,
		"orbit":bool(eye.sim.get_departure().get("in_orbit",false)),
		"the stern":bool(eye.flying_free.get("stern_found",false))}
	for name in done:
		if done[name] and name in milestones and not name in reached:
			reached.append(name)
			print("GUIDED ",name," at ",int(eye.sim.get_tick()/1000000)," s")
			if chaos_guided:
				chaos_emit("milestone", {"name": name, "tick": eye.sim.get_tick()})

## Save, start the game again and load, as a player does between evenings. The
## game refuses to save in the middle of a job; that round is simply skipped.
func resume(step: int) -> bool:
	var saved: String=eye.capture_opening_checkpoint()
	if saved.is_empty():
		return true
	var next: Node=Scene.instantiate()
	next.running=false
	root.add_child(next)
	await process_frame
	await process_frame
	if not next.restore_opening_checkpoint(saved):
		next.queue_free()
		fail("step %d cannot load its own save"%step)
		return false
	eye.queue_free()
	eye=next
	t=eye.terminal
	t.workshop_first=workshop
	r=t.recovery
	await process_frame
	loads+=1
	if chaos_guided:
		chaos_emit("resume", {"step": step, "loads": loads, "tick": eye.sim.get_tick()})
	return true

## A player who picks one of these projects in Engineering gets the same next step.
func follow_chosen(project: String, goal: String) -> void:
	t.chosen_id=project
	t.refresh()
	var g: Dictionary=t.active_goal_guidance()
	if not (goal in String(g.get("text","")) or g.get("suggested_project",{}).get("title","")==goal):
		fail("choosing %s leads nowhere: %s"%[project,g.get("text","")])
	t.chosen_id=""
	t.refresh()

## The save the launch made by itself, loaded explicitly through Saves.
func come_back() -> void:
	eye.departure_view.stay.pressed.emit()
	join_as_told()
	if failures>0:
		return
	# Up here it can be saved, and goes on from there.
	var up: String=eye.capture_opening_checkpoint()
	if up.is_empty() or not eye.restore_opening_checkpoint(up) or not bool(eye.sim.get_flight().get("docked",false)):
		fail("the joined probe does not survive a save: "+eye.opening_checkpoint_blocker())
		return
	if eye.departure_view.saved.is_empty():
		fail("a game loaded in orbit does not know the way back to the basin")
		return
	loads+=1
	if chaos_guided:
		chaos_emit("post_orbit_reload", {"stage": "docked", "loads": loads, "tick": eye.sim.get_tick()})
	eye.route_optical_power(true)
	settle(1.0)
	weld_as_told()
	if failures>0:
		return
	mine_as_told()
	if failures>0:
		return
	t.refresh()
	# The story goes on from here, so the card names what is next. B only reviews the flight log.
	if not CROSSING in t.guidance.text or t.guidance_state()["module"]!="look":
		fail("the card does not name what comes after the voyage: "+t.guidance.text)
	t.menu.hide()
	press(KEY_B,true)
	if not eye.departure_view.asking() or not eye.sim.get_departure()["in_orbit"]:
		fail("B should review milestones in orbit")
		return
	eye.departure_view.stay.pressed.emit()
	if not t.saves.library.load_save(eye.departure_view.saved):
		fail("explicit pre-launch restore failed")
		return
	settle(1.0)
	if bool(eye.sim.get_departure()["flying"]) or eye.departure_view.visible or not r.launch_ready():
		fail("the save from before the launch does not stand ready to launch: "+r.launch_blocker())

## The card names the key, the computer does the rest.
func join_as_told() -> void:
	t.refresh()
	if not "press G" in t.guidance.text:
		fail("the card does not say how to join the stern: "+t.guidance.text)
		return
	t.menu.hide()
	press(KEY_G,true)
	var seconds:=0.0
	while seconds<120.0 and not bool(eye.sim.get_flight().get("docked",false)):
		eye.step(0.1)
		seconds+=0.1
	settle(6.0)
	print("JOINED seconds=%.0f gas=%.1f"%[seconds,float(eye.flying_free["gas_kg"])])
	if not eye.free_flight.docked() or not eye.departure_view.asking():
		fail("G does not join the halves: "+eye.free_flight.prompt()+" "+String(eye.flying_free["dock_blocker"]))
		return
	eye.departure_view.stay.pressed.emit()

## Hauler, plates, weld: one key at a time, whichever the card asks for.
func weld_as_told() -> void:
	var words:=RegEx.create_from_string("press (H|G|T)\\b")
	var pressed: Array[String]=[]
	var halfway:=false
	for turn in range(60):
		if bool(eye.sim.get_hauler()["welded"]):
			break
		t.refresh()
		var told:=words.search(t.guidance.text)
		if told==null:
			fail("the card does not say how to close the break: "+t.guidance.text)
			return
		pressed.append(told.get_string(1))
		t.menu.hide()
		press({"H":KEY_H,"G":KEY_G,"T":KEY_T}[told.get_string(1)] as Key,true)
		settle(1.0)
		var waited:=0.0
		while eye.time_lapse.active and waited<900.0:
			eye.step(0.1)
			waited+=0.1
			# The player may stop for the night while it is down there.
			if "--resume" in OS.get_cmdline_user_args() and not halfway and String(eye.sim.get_hauler()["state"])!="docked":
				halfway=true
				eye.time_lapse.stop("")
				var down: String=eye.capture_opening_checkpoint()
				if down.is_empty() or not eye.restore_opening_checkpoint(down) or String(eye.sim.get_hauler()["state"])=="docked":
					fail("a hauler on its way does not survive a save: "+eye.opening_checkpoint_blocker())
					return
				loads+=1
				if chaos_guided:
					chaos_emit("post_orbit_reload", {"stage": "hauler", "loads": loads, "tick": eye.sim.get_tick()})
				eye.route_optical_power(true)
				settle(1.0)
	settle(6.0)
	print("WELDED keys=%s trips=%d"%["".join(pressed),int(eye.sim.get_hauler()["trips"])])
	if not bool(eye.sim.get_hauler()["welded"]) or not eye.departure_view.asking():
		fail("doing what the card says never closes the break: "+t.guidance.text)
		return
	eye.departure_view.stay.pressed.emit()
	settle(1.0)

## One hull again: to the rock by the words in the view, then the keys on the card until the first dock stands.
func mine_as_told() -> void:
	t.refresh()
	if not "rock" in t.guidance.text:
		fail("the card does not say where to go with a whole probe: "+t.guidance.text)
		return
	fly_as_told("rock_found")
	if failures>0:
		return
	if not eye.departure_view.asking():
		fail("reaching the rock is worth a word: "+eye.free_flight.prompt())
		return
	eye.departure_view.stay.pressed.emit()
	settle(1.0)
	var words:=RegEx.create_from_string("press (H|G|T)\\b")
	var pressed: Array[String]=[]
	var halfway:=false
	for turn in range(40):
		if bool(eye.sim.get_dock()["done"]):
			break
		t.refresh()
		var told:=words.search(t.guidance.text)
		if told==null:
			fail("the card does not say how to mine the rock and build from it: "+t.guidance.text)
			return
		pressed.append(told.get_string(1))
		t.menu.hide()
		press({"H":KEY_H,"G":KEY_G,"T":KEY_T}[told.get_string(1)] as Key,true)
		settle(1.0)
		var waited:=0.0
		while eye.time_lapse.active and waited<600.0:
			eye.step(0.1)
			waited+=0.1
			if "--resume" in OS.get_cmdline_user_args() and not halfway and int(eye.sim.get_dock()["pieces"])==3 and float(eye.sim.get_dock()["piece_s"])>60.0:
				halfway=true
				eye.time_lapse.stop("")
				var begun: String=eye.capture_opening_checkpoint()
				if begun.is_empty() or not eye.restore_opening_checkpoint(begun) or int(eye.sim.get_dock()["pieces"])!=3:
					fail("a dock half built does not survive a save: "+eye.opening_checkpoint_blocker())
					return
				loads+=1
				if chaos_guided:
					chaos_emit("post_orbit_reload", {"stage": "dock", "loads": loads, "tick": eye.sim.get_tick()})
				eye.route_optical_power(true)
				settle(1.0)
	settle(8.0)
	print("BUILT keys=%s pieces=%d loads_of_rock=%d"%["".join(pressed),int(eye.sim.get_dock()["pieces"]),int(eye.sim.get_hauler()["trips"])-1])
	if not bool(eye.sim.get_dock()["done"]) or not eye.departure_view.asking():
		fail("doing what the card says never builds the dock: "+t.guidance.text)
		return
	eye.departure_view.stay.pressed.emit()
	settle(1.0)
	t.refresh()
	if not "press H" in t.guidance.text:
		fail("the card does not say the hauler can rest: "+t.guidance.text)
		return
	t.menu.hide()
	press(KEY_H,true)
	for i in range(9000):
		if not eye.sim.get_hauler()["ordered"]:
			break
		eye.step(0.1)
	settle(1.0)
	survey_as_told()
	engine_as_told()
	child_as_told()
	if failures==0:
		voyage_as_told()

## The dock makes a digger and a survey probe, and the probe looks at all that goes round the moon.
func survey_as_told() -> void:
	var words:=RegEx.create_from_string("press (H|G|T)\\b")
	var pressed: Array[String]=[]
	for turn in range(40):
		if bool(eye.sim.get_works()["all_seen"]):
			break
		t.refresh()
		var told:=words.search(t.guidance.text)
		if told==null:
			fail("the card does not say what the dock can make: "+t.guidance.text)
			return
		pressed.append(told.get_string(1))
		t.menu.hide()
		press({"H":KEY_H,"G":KEY_G,"T":KEY_T}[told.get_string(1)] as Key,true)
		settle(1.0)
		var waited:=0.0
		while eye.time_lapse.active and waited<600.0:
			eye.step(0.1)
			waited+=0.1
	settle(8.0)
	print("SURVEYED keys=%s seen=%d"%["".join(pressed),int(eye.sim.get_works()["seen"])])
	if not bool(eye.sim.get_works()["all_seen"]) or not eye.departure_view.asking():
		fail("doing what the card says never fills the chart: "+t.guidance.text)
		return
	eye.departure_view.stay.pressed.emit()
	settle(1.0)

## A freighter fetches heavy metal from the iron splinter, the dock mends the main engine with
## it, and the player burns it for the first time.
func engine_as_told() -> void:
	var words:=RegEx.create_from_string("press (H|G|T)\\b|hold (W|A|D|Up|Down)\\b")
	var keys:={"H":KEY_H,"G":KEY_G,"T":KEY_T,"W":KEY_W,"A":KEY_A,"D":KEY_D,"Up":KEY_UP,"Down":KEY_DOWN}
	var pressed:=""
	for turn in range(600):
		if eye.free_flight.lit_s>=1.5:
			break
		t.refresh()
		var told:=words.search(t.guidance.text)
		if told==null:
			break
		t.menu.hide()
		if told.get_string(2)!="":
			press(keys[told.get_string(2)] as Key,true)
			settle(0.3)
			press(keys[told.get_string(2)] as Key,false)
			continue
		pressed+=told.get_string(1)
		press(keys[told.get_string(1)] as Key,true)
		settle(1.0)
		var waited:=0.0
		while eye.time_lapse.active and waited<600.0:
			eye.step(0.1)
			waited+=0.1
	settle(12.0)
	print("BURNED keys=%s lit=%.1f"%[pressed,eye.free_flight.lit_s])
	if eye.free_flight.lit_s<1.5 or not eye.departure_view.asking():
		fail("doing what the card says never burns the main engine: "+t.guidance.text)
		return
	eye.departure_view.stay.pressed.emit()
	settle(1.0)

## The first child, from its design to its leaving, and back to the rock where the card says so.
func child_as_told() -> void:
	var words:=RegEx.create_from_string("press (H|G|T)\\b|[Hh]old (W|A|D|Z|C|R|F|Space|the up arrow|the down arrow)")
	var keys:={"H":KEY_H,"G":KEY_G,"T":KEY_T,"W":KEY_W,"A":KEY_A,"D":KEY_D,"Z":KEY_Z,"C":KEY_C,"R":KEY_R,"F":KEY_F,"Space":KEY_SPACE,"the up arrow":KEY_UP,"the down arrow":KEY_DOWN}
	var pressed:=""
	var seconds:=0.0
	while seconds<3000.0 and not bool(eye.sim.get_successor().get("gone",false)):
		if eye.departure_view.asking():
			eye.departure_view.stay.pressed.emit()
			settle(0.5)
			continue
		t.refresh()
		var told:=words.search(t.guidance.text)
		t.menu.hide()
		if told==null:
			settle(1.0)
			seconds+=1.0
			continue
		if told.get_string(2)!="":
			press(keys[told.get_string(2)] as Key,true)
			settle(0.3)
			press(keys[told.get_string(2)] as Key,false)
			seconds+=0.3
			continue
		pressed+=told.get_string(1)
		press(keys[told.get_string(1)] as Key,true)
		if eye.waking_desk.visible:
			eye.waking_desk.wake_button.pressed.emit()
		if eye.successor_design.visible:
			eye.successor_design.pick("better","engine")
			eye.successor_design.pick("task","spread")
			eye.successor_design.name_box.text="Second"
			eye.successor_design.refresh()
			eye.successor_design.begin_button.pressed.emit()
		settle(1.0)
		seconds+=1.0
		var waited:=0.0
		while eye.time_lapse.active and waited<600.0:
			eye.step(0.1)
			waited+=0.1
	settle(80.0)
	print("CHILD keys=%s seconds=%.0f"%[pressed,seconds])
	if not bool(eye.sim.get_successor().get("gone",false)) or not eye.departure_view.asking():
		fail("doing what the card says never sends the first child on its way: "+t.guidance.text)
		return
	eye.departure_view.stay.pressed.emit()
	settle(1.0)

## The whole ship goes to a place the survey found, mines it, comes home, and hears from everybody who
## left, by the card alone. Then the card leads to the blue light one of them told about, up to the
## crossing: test_living_world.gd goes on from there.
const CROSSING := "choose the world with air"
func voyage_as_told() -> void:
	var words:=RegEx.create_from_string("press (H|J|T|I|G)\\b|[Hh]old (W|A|D|Z|C|R|F|Space|the up arrow|the down arrow)")
	var keys:={"H":KEY_H,"J":KEY_J,"T":KEY_T,"I":KEY_I,"G":KEY_G,"W":KEY_W,"A":KEY_A,"D":KEY_D,"Z":KEY_Z,"C":KEY_C,"R":KEY_R,"F":KEY_F,"Space":KEY_SPACE,"the up arrow":KEY_UP,"the down arrow":KEY_DOWN}
	var pressed:=""
	var seconds:=0.0
	var been:=-1
	while seconds<3000.0:
		if eye.departure_view.asking():
			eye.departure_view.stay.pressed.emit()
			settle(0.5)
			continue
		been=maxi(been,int(eye.sim.get_voyage()["at"]))
		t.refresh()
		if CROSSING in t.guidance.text:
			break
		var told:=words.search(t.guidance.text)
		t.menu.hide()
		if told==null:
			settle(1.0)
			seconds+=1.0
			continue
		if told.get_string(2)!="":
			press(keys[told.get_string(2)] as Key,true)
			settle(0.3)
			press(keys[told.get_string(2)] as Key,false)
			seconds+=0.3
			continue
		pressed+=told.get_string(1)
		press(keys[told.get_string(1)] as Key,true)
		if eye.voyage_desk.visible:
			for row in eye.voyage_desk.rows:
				if row["box"].visible and not row["go"].disabled and not "look at it" in t.guidance.text:
					row["go"].pressed.emit()
					break
			var light: Dictionary=eye.voyage_desk.world_row
			if "look at it" in t.guidance.text and light["box"].visible and light["go"].text=="Look at it":
				light["go"].pressed.emit()
		if eye.family_desk!=null and eye.family_desk.visible:
			read_letters()
		if eye.successor_design.visible:
			eye.successor_design.pick("better","engine")
			eye.successor_design.pick("task","look")
			eye.successor_design.name_box.text="Third"
			eye.successor_design.refresh()
			eye.successor_design.begin_button.pressed.emit()
		if eye.waking_desk!=null and eye.waking_desk.visible:
			eye.waking_desk.wake_button.pressed.emit()
		settle(1.0)
		seconds+=1.0
		var waited:=0.0
		while eye.time_lapse.active and waited<600.0:
			eye.step(0.1)
			waited+=0.1
	print("VOYAGED keys=%s place=%d seconds=%.0f"%[pressed,been,seconds])
	var dug:=0.0
	for place in eye.sim.get_voyage()["places"]:
		dug+=float(place["dug_kg"])
	if been<0 or not bool(eye.sim.get_voyage()["home"]) or dug<100.0 or not CROSSING in t.guidance.text:
		fail("doing what the card says never takes the ship out and home, and on to the blue light: "+t.guidance.text)
	if not eye.sim.get_family().get("light_told",false):
		fail("the story ends before anybody has told about the last light")

## All that came in, and the answer to a question.
func read_letters() -> void:
	var desk=eye.family_desk
	while true:
		if desk.through.visible:
			desk.through.pressed.emit()
		if not desk.next_button.visible:
			break
		desk.next_button.pressed.emit()
	desk.close()


## Holds whatever key the view names, for as long as it names it, as a person would.
func fly_as_told(goal:="stern_found") -> void:
	var words:=RegEx.create_from_string("[Hh]old (W|A|D|Z|C|R|F|Space|the up arrow|the down arrow)")
	var keys:={"W":KEY_W,"A":KEY_A,"D":KEY_D,"Z":KEY_Z,"C":KEY_C,"R":KEY_R,"F":KEY_F,"Space":KEY_SPACE,"the up arrow":KEY_UP,"the down arrow":KEY_DOWN}
	if goal=="stern_found" and "--resume" in OS.get_cmdline_user_args():
		press(KEY_V,true)  # the other walk flies with the assist
		eye.step(0.1)
	var down:=0
	var gas:=float(eye.flying_free["gas_kg"])
	var hardest:=0.0
	var heard:=false
	var seconds:=0.0
	while seconds<600.0 and not bool(eye.flying_free.get(goal,false)):
		var told:=words.search(eye.free_flight.advice())
		var code: int=keys[told.get_string(1)] if told!=null else 0
		if code!=down:
			if down!=0:
				press(down as Key,false)
			if code!=0:
				press(code as Key,true)
			down=code
		eye.step(0.1)
		seconds+=0.1
		hardest=maxf(hardest,float(eye.flying_free["bump_mps"]))
		heard=heard or Machine.observe(eye.sim)["burning"]
	if down!=0:
		press(down as Key,false)
	press(KEY_SPACE,true)
	settle(8.0)
	press(KEY_SPACE,false)
	settle(8.0)
	hardest=maxf(hardest,float(eye.flying_free["bump_mps"]))
	print("FLOWN seconds=%.0f gas=%.1f of %.1f knock=%.2f by %s"%[seconds,gas-float(eye.flying_free["gas_kg"]),gas,hardest,eye.flying_free["scheme_name"]])
	if not bool(eye.flying_free.get(goal,false)):
		fail("doing what the view says never gets there: "+eye.free_flight.prompt())
	if not heard or Machine.observe(eye.sim)["burning"]:
		fail("the jets are not heard while they push, or heard at rest")
	if hardest>0.6:
		fail("doing what the view says rams the stern")

func fail(what: String) -> void:
	failures+=1
	printerr("GUIDED_START_FAIL ",what)
	chaos_emit("failure", {"message": what, "failures": failures})

func run() -> void:
	var args := OS.get_cmdline_user_args()
	chaos_guided = "--chaos-guided" in args
	chaos_novice = "--chaos-novice" in args
	if (chaos_novice and not chaos_guided) or (chaos_guided and not chaos_admit(args)):
		printerr("CHAOS_GUIDED_REFUSED invalid flags or isolated data home")
		quit(2)
		return
	var route := "guided-workshop" if "--workshop" in args else ("guided-resume" if "--resume" in args else "guided-road")
	chaos_emit("start", {"profile": route, "step_limit": STEP_LIMIT})
	novice_emit("start", {"profile":route,"step_limit":STEP_LIMIT,"schema":"everward.chaos-novice/1"})
	root.size=Vector2i(1280,720)
	eye=Scene.instantiate()
	eye.running=false
	root.add_child(eye)
	await process_frame
	await process_frame
	if chaos_guided and not eye.ready_for_boot:
		printerr("CHAOS_GUIDED_REFUSED native opening unavailable")
		quit(2)
		return
	t=eye.terminal
	workshop="--workshop" in OS.get_cmdline_user_args()
	milestones=WORKSHOP if workshop else ROAD
	t.workshop_first=workshop
	r=t.recovery
	if chaos_novice:
		lowest_j=float(eye.sim.get_stored_energy_j())
	var last:=""
	var repeats:=0
	var recent: Array[String]=[]
	var asked:=false
	var strayed:=false
	var steps:=0
	var before: Array[String]=[]
	var resuming:="--resume" in OS.get_cmdline_user_args()
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--from-save="):
			if not eye.restore_opening_checkpoint(FileAccess.get_file_as_string(argument.get_slice("=",1))):
				fail("cannot load "+argument)
			note_milestones()
			# Some of them only show while they happen, so count all up to the last.
			before=milestones.slice(0,milestones.find(reached.back())+1)
			reached=before.duplicate()
			asked="wider trays" in before
			strayed="tender" in before
	while failures==0 and steps<STEP_LIMIT and not "the stern" in reached:
		steps+=1
		if not t.menu.visible:
			t.menu.show()
		t.refresh()
		var source: String=t.guidance.text
		t.refresh()
		var module: String=t.guidance_state()["module"]
		var said := source
		var card: Dictionary={}
		if chaos_novice:
			# Give the presented controls a layout frame; running=false, no sim tick.
			await process_frame
			card=Novice.capture(t.guidance_card,source)
			var paths: Array=card["routes"]
			said="NEXT: "+String(paths[0]) if paths.size()==1 else ""
		if chaos_guided:
			chaos_emit("decision", {"step": steps, "guidance": said, "module": module, "tick": eye.sim.get_tick()})
		if chaos_novice:
			novice_emit("card", {"step":steps,"tick":eye.sim.get_tick(),"card":card,"before":novice_progress()})
			if not card["visible"] or card["routes"].size()!=1 or said.strip_edges()=="NEXT:" or card["routes"]!=card["source_routes"]:
				fail("step %d visible NEXT card is absent, ambiguous or disagrees with its source"%steps)
				break
			if not card["button"]["visible"] or card["button"]["disabled"] or String(card["button"]["text"]).strip_edges().is_empty():
				fail("step %d has no enabled, named visible NEXT button: %s"%[steps,said])
				break
		if t.guidance.text!=source:
			fail("step %d gives old news: %s | then: %s"%[steps,source,t.guidance.text])
			break
		var unclear: Array[String]=Stages.audit(t.entries,t.latest_snapshot) if steps%10==0 else ([] as Array[String])
		if not unclear.is_empty():
			fail("step %d, Engineering: %s"%[steps,"; ".join(unclear)])
			break
		if not "NEXT:" in said and not "NEXT (" in said:
			fail("step %d gives no next step: %s"%[steps,said])
			break
		if t.guidance_button.disabled:
			fail("step %d has a dead button: %s"%[steps,said])
			break
		t.guidance_button.pressed.emit()
		for frame in 3:
			# The screens refresh once a second, so sooner or later just now.
			t.refresh()
			await process_frame
		if chaos_novice:
			var control: Control=root.gui_get_focus_owner()
			novice_emit("target", {"step":steps,"tick":eye.sim.get_tick(),
				"focus":Novice.button(control),"on_screen":on_screen(module),
				"focus_required":not module in ["eye","view","look","Observe"],
				"screen":t.active_module})
		# A page that grew while it opened must still scroll to its end.
		var page: Control=t.module_scroll.get_child(0)
		if page.is_visible_in_tree() and t.module_scroll.get_v_scroll_bar().max_value<page.get_combined_minimum_size().y-1.0:
			fail("step %d opens %s, but the page cannot be scrolled to its end: %.0f of %.0f"%[steps,module,t.module_scroll.get_v_scroll_bar().max_value,page.get_combined_minimum_size().y])
			break
		if not on_screen(module):
			fail("step %d opens %s with its button out of view: %s"%[steps,module,said])
			break
		var did:=obey(module,said)
		settle(1.0)
		note_milestones()
		if chaos_guided:
			chaos_emit("result", {"step": steps, "action": did, "tick": eye.sim.get_tick(),
				"energy_j": eye.sim.get_stored_energy_j(), "storage_kg": eye.sim.get_storage_used_kg(),
				"failures": failures})
		if chaos_novice:
			novice_emit("result", {"step":steps,"tick":eye.sim.get_tick(),"action":did,"after":novice_progress()})
		repeats=repeats+1 if source+did==last else 0
		last=source+did
		recent.append(last)
		if recent.size()>30:
			recent.pop_front()
		if not module in ["view","Observe"] and recent.count(last)>=CIRCLES:
			fail("step %d goes round in circles, did '%s': %s"%[steps,did,said])
			break
		if repeats>=REPEATS:
			fail("step %d is stuck, did '%s': %s"%[steps,did,said])
			break
		if "wider trays" in reached and not asked:
			asked=true
			follow_chosen("optics","A better eye")
			follow_chosen("propulsion","Fly again")
		if "tender" in reached and not strayed:
			# The tender works for hours, so a player goes exploring meanwhile.
			# The card has to bring them back for the gas.
			strayed=true
			var from: PackedFloat64Array=eye.sim.get_position()
			drive_as_told("hold D to turn right 60, then hold W to drive 9 m")
			var to: PackedFloat64Array=eye.sim.get_position()
			if Vector2(to[0]-from[0],to[1]-from[1]).length()<4.0 or r.furnace_in_reach(r.furnace_info()):
				fail("the detour did not leave the furnace behind")
		# Beside the stern the story comes first; join_as_told saves up there.
		if resuming and steps%SAVE_EVERY==0 and not "the stern" in reached and not await resume(steps):
			break
	if "the stern" in reached:
		settle(10.0)
		if eye.departure_view.card==null or not eye.departure_view.card.visible:
			fail("nothing marks the end of the flight")
		else:
			chaos_emit("post_orbit_start", {})
			come_back()
			chaos_emit("post_orbit_result", {"ok": failures == 0})
	var ahead:=milestones.filter(func(name): return not name in before)
	# The first filter can be cut from tinted rock or coated with the rest. Both are a fair game.
	var free:=func(name): return name!="first filter" and not name in before
	if reached.filter(free)!=milestones.filter(free) or not "first filter" in reached:
		fail("milestones reached: "+", ".join(reached))
	if before.is_empty() and not stops.has("There is enough gas in the jar to fly."):
		fail("time ran on after there was enough gas: "+", ".join(stops))
	if not stops.has("There is enough gas in the tank to launch.") or light_asked and not stops.has("The light is right for the launch."):
		fail("time ran on past the launch: "+", ".join(stops))
	if quickest<150.0:
		fail("the long haul for the launch gas went at only %.0f times"%quickest)
	if resuming and loads<(LOADS_WANTED if before.is_empty() else 1):
		fail("only %d saves were loaded"%loads)
	if lowest_j<=1.0:
		fail("following the card ran the battery flat")
	print("GUIDED_START_","PASS" if failures==0 else "FAIL"," steps=",steps," loads=",loads," lowest_kj=%.1f"%(lowest_j/1000.0))
	chaos_emit("end", {"steps": steps, "loads": loads, "lowest_j": lowest_j,
		"reached": reached, "failures": failures})
	novice_emit("end", {"steps":steps,"failures":failures})
	eye.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
