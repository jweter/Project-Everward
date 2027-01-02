extends VBoxContainer
## Player-operated first acquisition. Native planner and inventory remain authoritative.
## The route follower submits one waypoint at a time; only the host advances time.
const Look = preload("res://earned_eye/interface_theme.gd")
const Icons = preload("res://earned_eye/icons.gd")
const TARGET := "awakening-specimen-01"
const LOT := "awakening-lot-01"
const TARGET_POSITION := [4.397281894227165,-1.25866818744088,-0.373935691844637]
const TARGET_ANGLES := [20.0,20.0,20.0]
# Finite authored crash-site sources; IDs/poses are fixed before any acquisition.
const SOURCES := [
	{"id":TARGET,"lot":LOT,"position":TARGET_POSITION,"angles":TARGET_ANGLES,"mass":0.42},
	{"id":"second-low","lot":"awakening-lot-02","position":[4.391227195517988,-1.25866818744088,-1.5004022108679833],"angles":[40.0,20.0,20.0],"mass":0.31},
	{"id":"cast-source","lot":"awakening-lot-03","position":[3.29825665678332,-1.25866818744088,1.5534827151323554],"angles":[-20.0,20.0,20.0],"mass":0.42},
	{"id":"awakening-specimen-29","lot":"awakening-lot-04","position":[4.017697209637329,-1.25866818744088,0.6866674125642974],"angles":[0.0,20.0,20.0],"mass":0.25},
	{"id":"cell-body-pos","lot":"awakening-lot-05","position":[2.3257353841510637,-1.2586681874408798,2.1219594975384366],"angles":[-40.0,20.0,20.0],"mass":0.04},
	{"id":"cell-body-neg","lot":"awakening-lot-06","position":[3.6958951893830738,-1.2586681874408798,1.1515465100761006],"angles":[-10.0,20.0,20.0],"mass":0.04},
	{"id":"cell-body-ion","lot":"awakening-lot-07","position":[4.2538849260003389,-1.2586681874408798,0.17297053873466772],"angles":[10.0,20.0,20.0],"mass":0.04},
	{"id":"cell-body-sep-1","lot":"awakening-lot-08","position":[4.4435310700006028,-1.2586681874408798,-0.93743381010536919],"angles":[30.0,20.0,20.0],"mass":0.04},
	{"id":"awakening-specimen-08","lot":"awakening-lot-09","position":[4.2419594975384367,-1.2586681874408798,-2.0457353841510639],"angles":[50.0,20.0,20.0],"mass":0.25},
	{"id":"awakening-specimen-54","lot":"awakening-lot-10","position":[4.0002633995319599,-1.2586681874408798,-2.5568636574363044],"angles":[60.0,20.0,20.0],"mass":0.25},
	{"id":"survey-specimen-01","lot":"awakening-lot-11","position":[3.4495465100761012,-1.25866818744088,-3.415895189383074],"angles":[80.0,20.0,20.0],"mass":0.12,"station_x":0.178}
]
var selected := 0
var picker: OptionButton
var next_source: Button
var plot: Control
const RecoveryPlot = preload("res://earned_eye/recovery_plot.gd")
const BesideRock = preload("res://earned_eye/beside_rock.gd")
var beside: BesideRock
const Jose = preload("res://earned_eye/jose_ground.gd")
const Planner = preload("res://earned_eye/engineering_planner.gd")
const FixIt = preload("res://earned_eye/fix_it_program.gd")
const Plain = preload("res://earned_eye/plain_words.gd")
## José Take the Wheel: places the probe has been, by native X (y=z=0 track).
const JOSE_PLACES := [
	{"name":"Crash site (specimens 01–10)","x":0.0},
	{"name":"Survey station (specimen 11)","x":0.178},
	{"name":"Outcrop D landing (beyond the ridge)","x":-0.8},
]
## José out in the basin: where he is bound, how near he got and when.
var jose_spot := ""
var jose_nearest := INF
var jose_nearest_s := 0.0
var jose_goal := Vector2.INF
var jose_engaged := false
var jose_place := 1
var jose_pulses := 0
var jose_pulse_start := Vector3.ZERO  # x, y, heading
var jose_last_progress := 1.0
var jose_last_turn := 0.0
var jose_was_driving := false
## José stowed the arms for the drive and owes the port arm back on arrival.
var jose_stowed := false
var jose_message := ""
var jose_status: Label
var jose_picker: OptionButton
var jose_button: Button
const CrashSite = preload("res://earned_eye/crash_site.gd")
const SurveyNavigation = preload("res://earned_eye/survey_navigation.gd")
const SurveyEvidence = preload("res://earned_eye/survey_evidence.gd")
var navigation_report: Label
var navigation: VBoxContainer
## Authored specimens followed by every outcrop sample the native simulation
## has cut so far (loose or already banked). Cut samples are never invented
## here: each entry is read back from native deposit and receipt state.
## The list grows with every piece that comes loose, and one picture asks for it about a
## hundred times: it is built again only when something in it has changed.
var source_key: Array=[]
var source_list: Array=[]
func sources() -> Array:
	var probe: Object=host.sim if ready_native() else null
	var key: Array=[0]
	if probe!=null:
		key=[probe.get_instance_id(),probe.get_piece_stamp()]
	if key!=source_key or source_list.is_empty():
		source_key=key
		source_list=sources_for(probe)
		source_list.make_read_only()
	return source_list

## The same source list can be projected from a validated candidate save,
## without changing the current game or trusting a saved list index.
static func sources_for(probe: Object) -> Array:
	var all: Array=SOURCES.duplicate()
	if probe==null:
		return all
	var outcrop: Dictionary=probe.get_outcrop(CrashSite.OUTCROP["id"])
	for cut in range(1,int(outcrop.get("cuts",0))+1):
		var suffix: String="%02d"%cut
		all.append({"id":CrashSite.OUTCROP["id"]+":cut-"+suffix,"lot":CrashSite.OUTCROP["id"]+"-cut-"+suffix,
			"position":CrashSite.OUTCROP["pickup"],"angles":CrashSite.OUTCROP["pickup_angles"],
			"mass":float(outcrop.get("chip_kg",0.1)),"outcrop_cut":cut})
	# Mine slice 4: test portions prepared at the research station.
	var station: Dictionary=probe.get_station(CrashSite.STATION["id"]) if probe.has_method("get_station") else {}
	# Mine slice 6: portions of every known outcrop.
	var rocks: Dictionary=station.get("rock_portions",{})
	for rock in CrashSite.rock_ids():
		for n in range(1,int(rocks.get(rock,0))+1):
			var suffix: String="%02d"%n
			all.append({"id":rock+":portion-"+suffix,"lot":rock+"-portion-"+suffix,
				"position":CrashSite.STATION["bench"],"angles":CrashSite.STATION["bench_angles"],
				"mass":float(station["loose_portion_kg"] if String(station.get("loose_portion",""))==rock+":portion-"+suffix else station.get("portion_kg",0.1)),"portion":n,"rock":rock})
	for source in SOURCES:
		for n in range(2,mini(MAX_SPECIMEN_PIECES,int(probe.get_specimen_pieces(source["id"])))+1):
			all.append(fresh_piece(source,n))
	return all

## Match the native kOutcropMaxCuts bound used by return_specimen.
const MAX_SPECIMEN_PIECES := 99

static func source_index(list: Array, body_id: String) -> int:
	for i in list.size():
		if list[i]["id"]==body_id:
			return i
	return -1

## The rock a specimen came from sheds another piece a day after it was taken.
static func fresh_piece(source: Dictionary,n: int) -> Dictionary:
	var piece: Dictionary=source.duplicate()
	if n>1:
		piece["id"]+=":fresh-%02d"%n
		piece["lot"]+="-fresh-%02d"%n
		piece["fresh"]=n
	return piece

func newest_piece(source: Dictionary) -> String:
	for first in SOURCES:
		if source["id"]==first["id"] or String(source["id"]).begins_with(String(first["id"])+":"):
			return fresh_piece(first,host.sim.get_specimen_pieces(first["id"]))["id"]
	return ""

## Lets the ledge shed its next pieces. The simulation decides whether a day has
## gone by and the place is clear.
var ledge_checked := -1
func watch_ledge() -> void:
	if not ready_native() or state not in ["idle","complete"]:
		return
	var moment:=int(host.sim.get_tick()/5000000)
	if moment==ledge_checked:
		return
	ledge_checked=moment
	var before: Array=sources()
	var selected_id: String=before[selected]["id"] if selected>=0 and selected<before.size() else ""
	var picked_id: String=before[hand_pick]["id"] if hand_pick>=0 and hand_pick<before.size() else ""
	var changed:=false
	for source in SOURCES:
		var p: Array=source["position"]
		if host.sim.return_specimen(source["id"],p[0],p[1],p[2],0.06,source["lot"],source["mass"]):
			changed=true
	if changed:
		var after: Array=sources()
		selected=maxi(0,source_index(after,selected_id))
		hand_pick=source_index(after,picked_id)

func target() -> String:
	return sources()[selected]["id"]
func lot() -> String:
	return sources()[selected]["lot"]

var host: Node
var state := "idle"
var route: Array = []
var index := 0
var commanded := false
var command_tick := 0
var paused := false
const INITIAL_MESSAGE := "Restore the optical feed before requesting a local sample."
var message := INITIAL_MESSAGE
var status: Label
var action: Button
var pause_button: Button
var research_button: Button
var recharge_status: Label
var recharge_button: Button
var recharge_batch_button: Button
var recharge_target_button: Button
var recharge_target_picker: OptionButton
var saves_button: Button
var recharge_target_fraction: float=0.90
const RECHARGE_TARGETS: Array[float]=[0.50,0.75,0.90,1.0]
const RECHARGE_CYCLE_TICKS:=600000000
const RECHARGE_TARGET_LIMIT:=16
var tool_button: Button
var outcrop_button: Button
var outcrop_cancel_button: Button
var outcrop_status: Label
## Mine slice 2: drill bit and bulk drilling share the cut route.
var drill_button: Button
var keep_drilling: CheckBox
var bit_button: Button
var cut_job: String="cut"
## Mine slice 3: storage cache controls (same arm route, cache pose).
var cache_build_button: Button
var cache_store_button: Button
var cache_take_button: Button
var cache_status: Label
## Flight Recovery Mk I slice 5A: bake drilled rock for propellant.
var bake_button: Button
var bake_stop_button: Button
var keep_baking: CheckBox
var bake_status: Label
## Slice 5D: unattended propellant run (drill, bake, hibernate and recharge).
var run_short_button: Button
var run_long_button: Button
var run_stop_button: Button
var run_wait_button: Button
const RUN_WAIT_CHUNKS := 144   # 10-minute native chunks: at most 24 simulated h per press
## Flight Recovery Mk I slice 5C: strip dead structure to a flight core.
var strip_buttons: Dictionary={}
var strip_stop_button: Button
var strip_status: Label
const CACHE_JOBS := ["build","store","take"]
## Mine slice 4: research station controls (same arm route, station pose).
var station_build_button: Button
var portion_button: Button
## A made part needs more rock than a test, so the station also cuts 0.3 kg samples.
var large_button: Button
var portion_large := false
var station_status: Label
const STATION_JOBS := ["station","portion","bot","scout","bot2"]
## Mine slice 6: which outcrop's cache rock the next portion uses ("" = most).
var portion_rock := ""
var portion_rock_button: Button
## The rock the NEXT card is asking for: one press goes straight to it.
var wanted_portion_rock := ""
var passed_portion_rock := ""   # ... unless the player has just moved on from it
## Mine slice 9: bank each new test portion with the arm as soon as it is ready.
var bank_portion: CheckBox
## Mine slice 6: the survey bot (built at the station; one trip to a new site).
var scout_build_button: Button
var scout_send_button: Button
var scout_status: Label
## Mine slice 8: the fabricator (beside the station) and its recipes.
const FAB_JOBS := ["fabricator","fabricate"]
## Native job name for each furnace order.
const FURNACE_JOBS := {"furnace_build":"furnace","furnace_service":"furnace_service","furnace_tender":"furnace_tender","salvage":"salvage","metal_service":"metal_service","cast_part":"cast_part"}
const FAB_RECIPES := {"cache-wall":"Raise cache wall","hard-faced-bit":"Hard-face drill bit","insulated-lead":"Insulate bot charging lead","starboard-arm":"Repair starboard arm","wide-tray":"Widen bot cargo trays","track-rollers":"Track rollers for the bots","scan-mirror":"Scan mirror for the eye","fine-scan":"Fine crystal stage for the eye","strong-press":"Strong press for the lab","reaction-cell":"Reaction cell for the lab","recycler":"Recycler for lab waste","sample-changer":"Sample changer for the lab"}
var fab_recipe := ""
var fab_build_button: Button
var fab_wall_button: Button
var fab_bit_button: Button
var fab_lead_button: Button
var fab_tray_button: Button
var fab_roller_button: Button
## The eye's own upgrades (docs/SCAN_MIRROR_MK1.md): recipe -> button.
var fab_eye_buttons: Dictionary={}
## Lab parts (docs/STRONG_PRESS_AND_REACTION_CELL_MK1.md): recipe -> button.
var fab_lab_buttons: Dictionary={}
var fab_arm_button: Button
var fab_status: Label
## Why the grey buttons are grey, above them, and the way back when the place is wrong.
var fab_why: Label
var fab_home_button: Button
## Mine slice 7: which outcrop the mining bot works.
var bot_target_button: Button
## Mine slice 5: the mining bot (built at the station; works on its own).
var bot_build_button: Button
var bot_work_button: Button
var bot_status: Label
var bot2_build_button: Button
var bot2_work_button: Button
var bot2_status: Label
## Mine slice 1 route states: cut_deploy -> cut_approach -> cutting.
const CUT_STATES := ["cut_deploy","cut_approach","cutting"]

## Section title -> its collapsible group.
var sections: Dictionary={}

func mount(eye: Node) -> void:
	host = eye
	var heading := Label.new()
	heading.text = "Recovery and site work"
	heading.theme_type_variation = "HeadingLabel"
	add_child(heading)
	var sources := HBoxContainer.new()
	add_child(sources)
	picker=OptionButton.new()
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sources.add_child(picker)
	next_source = Button.new()
	next_source.text = "Next local [N]"
	next_source.pressed.connect(cycle_local)
	sources.add_child(next_source)
	picker.item_selected.connect(select_source)
	plot=RecoveryPlot.new()
	plot.source_clicked.connect(select_plot_source)
	add_child(plot)
	beside=BesideRock.new()
	add_child(beside)
	beside.mount(self)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var commands:=section("Specimen recovery")
	recharge_status=Label.new()
	recharge_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	action = Button.new()
	action.pressed.connect(start_or_retry)
	action.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(action)
	pause_button = Button.new()
	pause_button.pressed.connect(toggle_pause)
	pause_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(pause_button)
	tool_button = Button.new()
	tool_button.text = "Fit processing tool"
	tool_button.pressed.connect(fit_tool)
	tool_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(tool_button)
	research_button = Button.new()
	research_button.text = "Open Research"
	research_button.pressed.connect(inspect_delivery)
	research_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(research_button)
	commands=section("Recharge")
	recharge_button=Button.new()
	recharge_button.text="Wait 10 min (one day here)"
	recharge_button.pressed.connect(wait_for_recharge)
	recharge_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(recharge_button)
	recharge_batch_button=Button.new()
	recharge_batch_button.text="Wait up to 40 min (four days here)"
	recharge_batch_button.pressed.connect(wait_for_recharge.bind(4))
	recharge_batch_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(recharge_batch_button)
	recharge_target_button=Button.new()
	recharge_target_button.text="Recharge toward selected reserve"
	recharge_target_picker=OptionButton.new()
	for fraction in RECHARGE_TARGETS:
		recharge_target_picker.add_item("%.0f%% reserve"%(fraction*100.0))
	recharge_target_picker.select(2)
	recharge_target_picker.item_selected.connect(select_recharge_target)
	commands.add_child(recharge_target_picker)
	recharge_target_button.pressed.connect(wait_to_target)
	recharge_target_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(recharge_target_button)
	note("Recharge",recharge_status)
	commands=section("Outcrop: cut and drill")
	outcrop_button=Button.new()
	outcrop_button.text="Cut outcrop sample"
	outcrop_button.pressed.connect(start_outcrop_cut)
	outcrop_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(outcrop_button)
	drill_button=Button.new()
	drill_button.text="Drill outcrop"
	drill_button.pressed.connect(start_outcrop_drill)
	drill_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(drill_button)
	keep_drilling=CheckBox.new()
	keep_drilling.text="Keep drilling"
	keep_drilling.tooltip_text="One press drills pass after pass up to the amount on the button. When the battery falls to a quarter it sleeps in the sun, then goes on."
	keep_drilling.button_pressed=true
	commands.add_child(keep_drilling)
	bit_button=Button.new()
	bit_button.text="Grind drill bit"
	bit_button.pressed.connect(start_drill_bit)
	bit_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(bit_button)
	commands=section("Basin survey")
	survey_button=Button.new()
	survey_button.pressed.connect(start_survey)
	survey_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(survey_button)
	light_button=Button.new()
	light_button.pressed.connect(read_light)
	light_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(light_button)
	survey_status=Label.new()
	note("Basin survey",survey_status)
	navigation=SurveyNavigation.new()
	navigation.picker.item_selected.connect(func(_index):
		refresh_navigation()
		refresh_light())
	var survey_stack: VBoxContainer=sections["Basin survey"].get_child(0)
	survey_stack.add_child(navigation)
	survey_stack.move_child(navigation,survey_status.get_index())
	navigation_report=Label.new()
	navigation_report.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	navigation_report.hide()
	survey_stack.add_child(navigation_report)
	survey_stack.move_child(navigation_report,navigation.get_index()+1)
	commands=section("Sun furnace")
	furnace_button=Button.new()
	furnace_button.pressed.connect(work_furnace)
	furnace_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(furnace_button)
	tender_button=Button.new()
	tender_button.pressed.connect(order_tender)
	tender_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(tender_button)
	tender_rock_button=Button.new()
	tender_rock_button.pressed.connect(next_tender_rock)
	tender_rock_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(tender_rock_button)
	furnace_status=Label.new()
	furnace_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note("Sun furnace",furnace_status)
	tender_status=Label.new()
	tender_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note("Sun furnace",tender_status)
	commands=section("Salvage")
	salvage_steps=SalvageSteps.new()
	var salvage_stack: VBoxContainer=sections["Salvage"].get_child(0)
	salvage_stack.add_child(salvage_steps)
	salvage_stack.move_child(salvage_steps,0)
	salvage_lead_button=Button.new()
	salvage_lead_button.text="Lead me through these steps"
	salvage_lead_button.tooltip_text="The NEXT card takes you through them one by one, and says where to drive."
	salvage_lead_button.pressed.connect(func(): host.terminal.lead_salvage())
	salvage_lead_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(salvage_lead_button)
	salvage_button=Button.new()
	salvage_button.pressed.connect(work_salvage)
	salvage_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(salvage_button)
	melt_button=Button.new()
	melt_button.pressed.connect(work_metal.bind("metal_service"))
	melt_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(melt_button)
	for part in ["road-wheels","gas-bottle","fan-array","mirror-row-1","mirror-row-2","tender-sled","mirror-row-3","mirror-row-4","mirror-row-5","launch-nozzle","launch-tank","flyer"]:
		var cast:=Button.new()
		cast.pressed.connect(work_metal.bind("cast_part",part))
		cast.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		commands.add_child(cast)
		cast_buttons[part]=cast
	salvage_status=Label.new()
	salvage_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note("Salvage",salvage_status)
	commands=section("Storage cache")
	cache_build_button=Button.new()
	cache_build_button.text="Build storage cache"
	cache_build_button.pressed.connect(start_cache_job.bind("build"))
	cache_build_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(cache_build_button)
	cache_store_button=Button.new()
	cache_store_button.text="Store rock in cache"
	cache_store_button.tooltip_text="Moves drilled rock from probe storage into the cache, one arm load at a time, until it is all stored or the cache is full."
	cache_store_button.pressed.connect(start_cache_job.bind("store"))
	cache_store_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(cache_store_button)
	cache_take_button=Button.new()
	cache_take_button.text="Take rock from cache"
	cache_take_button.pressed.connect(start_cache_job.bind("take"))
	cache_take_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(cache_take_button)
	commands=section("Propellant: bake drilled rock")
	bake_button=Button.new()
	bake_button.text="Bake drilled rock for gas"
	bake_button.tooltip_text="Heats a batch of drilled rock from probe storage to 373 K in the sealed fixture; its gas goes to the propellant tank."
	bake_button.pressed.connect(start_bake)
	bake_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(bake_button)
	bake_stop_button=Button.new()
	bake_stop_button.text="Stop bake"
	bake_stop_button.tooltip_text="Stops the bake; the rock is unchanged and energy already used is lost."
	bake_stop_button.pressed.connect(stop_bake)
	bake_stop_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(bake_stop_button)
	run_short_button=Button.new()
	run_short_button.pressed.connect(start_run.bind(false))
	run_short_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(run_short_button)
	run_long_button=Button.new()
	run_long_button.pressed.connect(start_run.bind(true))
	run_long_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(run_long_button)
	run_wait_button=Button.new()
	run_wait_button.text="Fast-forward the run (up to 24 simulated h)"
	run_wait_button.tooltip_text="Advances native time in 10-minute steps until the run ends or 24 simulated hours pass."
	run_wait_button.pressed.connect(wait_for_run)
	run_wait_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(run_wait_button)
	run_stop_button=Button.new()
	run_stop_button.text="Stop propellant run"
	run_stop_button.tooltip_text="Ends the run; a batch already baking finishes, and power it isolated is restored."
	run_stop_button.pressed.connect(stop_run)
	run_stop_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(run_stop_button)
	keep_baking=CheckBox.new()
	keep_baking.text="Keep baking"
	keep_baking.tooltip_text="Start the next batch when one finishes, whenever rock is in storage and the battery can cover a whole batch."
	commands.add_child(keep_baking)
	commands=section("Flight core: strip the wreck")
	for sec in [["main-engine","Cut off the dead main engine"],["debris-shield","Cut off the crushed debris shield"],["main-tankage","Cut off the ruptured main tankage"]]:
		var b:=Button.new()
		b.text=sec[1]
		b.pressed.connect(start_strip.bind(sec[0]))
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		commands.add_child(b)
		strip_buttons[sec[0]]=b
	strip_stop_button=Button.new()
	strip_stop_button.text="Stop cut"
	strip_stop_button.tooltip_text="Stops the cut; the section stays attached and energy already used is lost."
	strip_stop_button.pressed.connect(stop_strip)
	strip_stop_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(strip_stop_button)
	commands=section("Research station")
	station_build_button=Button.new()
	station_build_button.text="Build research station"
	station_build_button.pressed.connect(start_station_job.bind("station"))
	station_build_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(station_build_button)
	portion_button=Button.new()
	portion_button.text="Prepare test portion"
	portion_button.pressed.connect(start_portion_job.bind(false))
	portion_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(portion_button)
	large_button=Button.new()
	large_button.text="Prepare large sample (0.3 kg)"
	large_button.pressed.connect(start_portion_job.bind(true))
	large_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(large_button)
	portion_rock_button=Button.new()
	portion_rock_button.text="Portion rock: largest stock"
	portion_rock_button.pressed.connect(cycle_portion_rock)
	portion_rock_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(portion_rock_button)
	bank_portion=CheckBox.new()
	bank_portion.text="Bank portion when ready"
	bank_portion.tooltip_text="When a test portion is ready on the bench, the arm picks it up and banks it through the intake right away."
	bank_portion.button_pressed=true
	commands.add_child(bank_portion)
	commands=section("Mining bot")
	bot_build_button=Button.new()
	bot_build_button.text="Build mining bot"
	bot_build_button.pressed.connect(start_station_job.bind("bot"))
	bot_build_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(bot_build_button)
	bot_work_button=Button.new()
	bot_work_button.text="Start mining bot"
	bot_work_button.pressed.connect(toggle_bot_work)
	bot_work_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(bot_work_button)
	bot_target_button=Button.new()
	bot_target_button.text="Mining bot: work outcrop B"
	bot_target_button.pressed.connect(toggle_bot_target)
	bot_target_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(bot_target_button)
	bot2_build_button=Button.new()
	bot2_build_button.text="Build second mining bot"
	bot2_build_button.pressed.connect(start_station_job.bind("bot2"))
	bot2_build_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(bot2_build_button)
	bot2_work_button=Button.new()
	bot2_work_button.text="Start second mining bot"
	bot2_work_button.pressed.connect(toggle_bot2_work)
	bot2_work_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(bot2_work_button)
	commands=section("Survey bot")
	scout_build_button=Button.new()
	scout_build_button.text="Build survey bot"
	scout_build_button.pressed.connect(start_station_job.bind("scout"))
	scout_build_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(scout_build_button)
	scout_send_button=Button.new()
	scout_send_button.text="Send survey bot"
	scout_send_button.pressed.connect(toggle_scout)
	scout_send_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(scout_send_button)
	commands=section("Fabricator")
	fab_why=Label.new()
	fab_why.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	commands.get_parent().add_child(fab_why)
	commands.get_parent().move_child(fab_why,0)
	fab_home_button=Button.new()
	fab_home_button.text="José, take me back to the crash site"
	fab_home_button.pressed.connect(jose_home)
	commands.get_parent().add_child(fab_home_button)
	commands.get_parent().move_child(fab_home_button,1)
	fab_build_button=Button.new()
	fab_build_button.text="Build fabricator"
	fab_build_button.pressed.connect(start_fab_job.bind("fabricator",""))
	fab_build_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(fab_build_button)
	fab_wall_button=Button.new()
	fab_wall_button.text="Fabricate: "+FAB_RECIPES["cache-wall"]
	fab_wall_button.pressed.connect(start_fab_job.bind("fabricate","cache-wall"))
	fab_wall_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(fab_wall_button)
	fab_bit_button=Button.new()
	fab_bit_button.text="Fabricate: "+FAB_RECIPES["hard-faced-bit"]
	fab_bit_button.pressed.connect(start_fab_job.bind("fabricate","hard-faced-bit"))
	fab_bit_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(fab_bit_button)
	fab_lead_button=Button.new()
	fab_lead_button.text="Fabricate: "+FAB_RECIPES["insulated-lead"]
	fab_lead_button.pressed.connect(start_fab_job.bind("fabricate","insulated-lead"))
	fab_lead_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(fab_lead_button)
	fab_tray_button=Button.new()
	fab_tray_button.text="Fabricate: "+FAB_RECIPES["wide-tray"]
	fab_tray_button.pressed.connect(start_fab_job.bind("fabricate","wide-tray"))
	fab_tray_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(fab_tray_button)
	fab_roller_button=Button.new()
	fab_roller_button.text="Fabricate: "+FAB_RECIPES["track-rollers"]
	fab_roller_button.pressed.connect(start_fab_job.bind("fabricate","track-rollers"))
	fab_roller_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(fab_roller_button)
	for recipe in ["scan-mirror","fine-scan"]:
		var b:=Button.new()
		b.text="Fabricate: "+FAB_RECIPES[recipe]
		b.pressed.connect(start_fab_job.bind("fabricate",recipe))
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		commands.add_child(b)
		fab_eye_buttons[recipe]=b
	for recipe in ["strong-press","reaction-cell","sample-changer","recycler"]:
		var b:=Button.new()
		b.text="Fabricate: "+FAB_RECIPES[recipe]
		b.pressed.connect(start_fab_job.bind("fabricate",recipe))
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		commands.add_child(b)
		fab_lab_buttons[recipe]=b
	fab_arm_button=Button.new()
	fab_arm_button.text="Fabricate: "+FAB_RECIPES["starboard-arm"]
	fab_arm_button.pressed.connect(start_fab_job.bind("fabricate","starboard-arm"))
	fab_arm_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(fab_arm_button)
	outcrop_cancel_button=Button.new()
	outcrop_cancel_button.text="Stop arm job"
	outcrop_cancel_button.pressed.connect(stop_outcrop_cut)
	outcrop_cancel_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	add_child(outcrop_cancel_button)
	commands=section("Save games")
	saves_button=Button.new()
	saves_button.text="Save or load game [F5]"
	saves_button.pressed.connect(func(): host.terminal.open_saves())
	saves_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	commands.add_child(saves_button)
	# José Take the Wheel: drive back to a place the probe has been.
	outcrop_status=Label.new()
	outcrop_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note("Outcrop: cut and drill",outcrop_status)
	cache_status=Label.new()
	cache_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note("Storage cache",cache_status)
	bake_status=Label.new()
	bake_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note("Propellant: bake drilled rock",bake_status)
	strip_status=Label.new()
	strip_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note("Flight core: strip the wreck",strip_status)
	station_status=Label.new()
	station_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note("Research station",station_status)
	bot_status=Label.new()
	bot_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note("Mining bot",bot_status)
	bot2_status=Label.new()
	bot2_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note("Mining bot",bot2_status)
	fab_status=Label.new()
	fab_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note("Fabricator",fab_status)
	scout_status=Label.new()
	scout_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note("Survey bot",scout_status)
	jose_status=Label.new()
	jose_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	section("José: drive to a known place").columns=1
	note("José: drive to a known place",jose_status)
	var jose_row:=HBoxContainer.new()
	(sections["José: drive to a known place"].get_child(0) as VBoxContainer).add_child(jose_row)
	jose_picker=OptionButton.new()
	for place in JOSE_PLACES:
		jose_picker.add_item(place["name"])
	jose_picker.select(jose_place)
	jose_picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	jose_picker.item_selected.connect(select_jose_place)
	jose_row.add_child(jose_picker)
	jose_button=Button.new()
	jose_button.text="José, take the wheel"
	jose_button.pressed.connect(toggle_jose)
	jose_row.add_child(jose_button)
	note("Specimen recovery",status)
	# The stop control stays beside the specimen commands it can interrupt.
	move_child(outcrop_cancel_button,sections["Specimen recovery"].get_index()+1)
	move_child(sections["José: drive to a known place"],sections["Recharge"].get_index()+1)
	dress_buttons(self)
	refresh()

## A sign for each command, by what it does. The first word that fits decides.
const BUTTON_SIGNS := [["Stop", "close"], ["Pause", "clock"], ["Resume", "clock"], ["Wait", "clock"], ["Fast-forward", "clock"], ["Recharge", "battery"], ["José", "wheel"], ["Lead me", "flag"], ["Open Research", "Research"], ["Save", "Saves"], ["Fabricate", "fabricator"], ["Build storage", "cache"], ["Store rock", "cache"], ["Take rock", "cache"], ["Build research", "station"], ["Build fabricator", "fabricator"],
	["Build", "Workers"], ["Start mining", "drill"], ["Start second", "drill"], ["Mining bot", "Workers"], ["Send", "Workers"], ["Call", "Workers"], ["Drill", "drill"], ["Grind", "drill"], ["Cut", "crush"], ["Bake", "gas"], ["Melt", "melt"], ["Cast", "cast"], ["Prepare", "box"], ["Portion", "rock"], ["Survey", "look"], ["Read", "look"], ["Select", "target"], ["Remove proc", "arm"], ["Fit proc", "arm"], ["Acquire", "arm"], ["Recovered", "done"], ["Next", "arrow"]]

func dress_buttons(node: Node) -> void:
	for child in node.get_children():
		if child is OptionButton:
			child.fit_to_longest_item=false
			child.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		if child is Button and not child is OptionButton and child.icon == null:
			for pair in BUTTON_SIGNS:
				if child.text.begins_with(pair[0]):
					child.icon=Icons.get_icon(pair[1],20,Look.MUTED)
					child.alignment=HORIZONTAL_ALIGNMENT_LEFT
					break
		# Two of them share a row in the smallest window too.
		if child is Button and child.get_parent() is GridContainer:
			child.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		dress_buttons(child)

## A titled, collapsible group. Returns the grid that holds its controls.
func section(title: String) -> GridContainer:
	var group:=FoldableContainer.new()
	group.title=title
	add_child(group)
	sections[title]=group
	var stack:=VBoxContainer.new()
	group.add_child(stack)
	var grid:=GridContainer.new()
	grid.columns=2
	stack.add_child(grid)
	return grid

func note(title: String, label: Label) -> void:
	(sections[title].get_child(0) as VBoxContainer).add_child(label)

## A group with nothing to show yet would be an empty box.
func refresh_sections() -> void:
	for group in sections.values():
		var used:=false
		for part in group.get_child(0).get_children():
			if part == navigation:
				used=used or part.visible
				continue
			if part is Label:
				used=used or (part.visible and not part.text.is_empty())
			else:
				for control in part.get_children():
					used=used or control.visible
		group.visible=used

func ready_native() -> bool:
	return host != null and host.ready_for_boot and host.sim != null and host.integrated_awakening and not host.research_demo

func optical_online() -> bool:
	return ready_native() and host.eye_online and host.eligible(host.sim.get_stored_energy_j(),host.sim.get_power_allocations(),host.sim.get_integrity())

func seed_world() -> bool:
	# Called once for a new explicit opening scene, never on a save/load or a
	# player action. Fixed authored position, not the current wrist position.
	for source in sources():
		var p: Array=source["position"]
		if not host.sim.add_specimen(source["id"],p[0],p[1],p[2],0.06,source["lot"],source["mass"]):
			return false
	return true

## The fixture tool can change hands once any specimen has been taken in; it
## does not matter which rock the picker happens to be on.
func tool_change_allowed() -> bool:
	return ready_native() and optical_online() and state in ["idle","complete"] and host.sim.get_phase_cycle().is_empty() and host.sim.get_campaign_crusher_lot().is_empty() and host.sim.get_research_knowledge().any(func(r): return r.get("provenance")=="physical intake receipt")

func delivered() -> bool:
	if not ready_native():
		return false
	for r in host.sim.get_research_knowledge():
		if r.get("lot") == lot() and r.get("provenance") == "physical intake receipt":
			return true
	return false

# Authored survey stations use the actual native position; no resource is
# spawned by movement. The existing grasp distance and collision checks still
# decide whether a physical intake is possible.
func heading() -> float:
	return float(host.survival_energy().get("heading_degrees",0.0))

func squared_up() -> bool:
	return absf(heading())<=Jose.SQUARE_DEG

const OFF_SPINE := "The probe is off the rock spine. Drive back up the ramp first: this arm job is reached from the top."

func off_spine() -> bool:
	return bool(host.survival_energy().get("off_spine",false))

const SQUARE_UP_FIRST := "The probe is turned %.1f° off the drive line, so the arm cannot line up. Square up in Power, or let José drive you to a known place."

func at_source_station(i: int) -> bool:
	if not ready_native() or i<0 or i>=sources().size():
		return false
	var pos: PackedFloat64Array=host.sim.get_position()
	var vel: PackedFloat64Array=host.sim.get_velocity()
	return squared_up() and absf(pos[0]-float(sources()[i].get("station_x",0.0)))<=0.025 and absf(pos[1])<=0.005 and absf(pos[2])<=0.005 and absf(vel[0])+absf(vel[1])+absf(vel[2])<0.000001 and not host.survival_energy().get("ground_trial_active",false)

## The rock the player chose, or -1 while the guide's is taken (engineering_terminal.gd, aim_at).
var hand_pick := -1
func select_source(i: int) -> void:
	if not optical_online() or state not in ["idle","complete"] or i<0 or i>=sources().size():
		return
	selected=i
	hand_pick=i
	state="complete" if delivered() else "idle"
	paused=false
	message="Selected local specimen."
	refresh()

# Cycling is a selection only. Use current bodies, station and motion, never
# the placement list alone. Acquisition still needs a separate order.
func next_index() -> int:
	if not optical_online() or state not in ["idle", "complete"]:
		return -1
	var all:=sources()
	for step in range(1, all.size()):
		var i := (selected + step) % all.size()
		# A piece already taken needs no search for the place to reach it from.
		if host.sim.get_body_center(all[i]["id"]).size() == 3 and at_source_station(i):
			return i
	return -1

## The rock the guide asks for, if it is not the one already picked up.
func wanted_rock() -> int:
	if host.terminal == null or host.terminal.card.get("module", "") != "goal_recovery":
		return -1
	var wanted := int(host.terminal.card.get("index", -1))
	return -1 if state == "complete" and wanted == selected else wanted

## With G the arm takes the rock the guide asks for: it is chosen already, or one was just picked up.
func g_takes_wanted() -> bool:
	return optical_online() and wanted_rock() >= 0 and not off_spine() and at_source_station(wanted_rock()) and (state == "complete" or state == "idle" and wanted_rock() == selected)

func cycle_local() -> void:
	var i := next_index()
	# With one just picked up, the next is the one the guide asks for.
	if state == "complete" and wanted_rock() >= 0:
		i = wanted_rock()
	if i >= 0:
		select_source(i)
		host._refresh()

func select_plot_source(i: int) -> void:
	if optical_online() and state in ["idle", "complete"] and i >= 0 and i < sources().size():
		if host.sim.get_body_center(sources()[i]["id"]).size() == 3:
			select_source(i)
			host._refresh()

func source_name(i: int) -> String:
	var source: Dictionary=sources()[i]
	if source.has("outcrop_cut"):
		return Plain.place(CrashSite.OUTCROP["id"],"Outcrop cut sample %02d" % int(source["outcrop_cut"]))
	if source.has("portion"):
		var rock_id: String=String(source.get("rock",""))
		return "Station test portion %02d" % int(source["portion"]) + (" (outcrop B)" if rock_id==CrashSite.SCOUT["site"]["id"] else " (outcrop C)" if rock_id==CrashSite.SCOUT["next_site"]["id"] else "")
	if source.has("fresh"):
		for first in SOURCES.size():
			if String(source["id"]).begins_with(String(SOURCES[first]["id"])+":"):
				return "%s, fresh piece %d"%[source_name(first),int(source["fresh"])]
	return Plain.place(String(source["lot"]),"Survey station at X=%.3f m - specimen %02d" % [float(source["station_x"]), i + 1] if source.has("station_x") else "Local specimen %02d" % [i + 1])

func acquisition_allowed() -> bool:
	if not optical_online() or state not in ["idle", "blocked"]:
		return false
	if not host.sim.get_phase_cycle().is_empty() or not host.sim.get_campaign_crusher_lot().is_empty():
		return false
	return (state == "blocked" or at_source_station(selected)) and host.sim.get_body_center(target()).size() == 3 and not delivered()

func optical_prompt() -> String:
	if not optical_online():
		return ""
	if off_spine():
		return basin_prompt()
	if state == "complete":
		return "Specimen recovered. Tab: open computer" + ("   G: pick up the next one" if wanted_rock() >= 0 else "   N: next one" if next_index() >= 0 else "")
	var name_text := source_name(selected)
	var center: PackedFloat64Array = host.sim.get_body_center(target())
	if center.size() != 3:
		return "This rock is used up for today.   N: next one"
	if not at_source_station(selected):
		return name_text + "   Out of reach from here.   N: next one"
	if not host.sim.get_phase_cycle().is_empty() or not host.sim.get_campaign_crusher_lot().is_empty():
		return name_text + "   Finish or release the fixture before acquisition."
	var arm: Array = host.sim.get_arm_points(0)
	if arm.size() == 4:
		var gap: float = host.native_point(arm[2]).distance_to(host.native_point(center))
		name_text += "   Wrist to center %.2f m" % gap
	return name_text + "   N: next   G: acquire"

## What to do next out on the basin floor, in one line.
## The rift (docs/RIFT_HOP_MK1.md). The hop that clears it from here, in metres
## and signed along the hull; 0 when the wreck is not at the edge facing it.
func rift_hop() -> float:
	if not ready_native() or not host.sim.has_method("get_hop"):
		return 0.0
	var d: float=host.sim.get_hop().get("rift_hop_m",0.0)
	if is_zero_approx(d) or absf(d)>4.9:
		return 0.0
	return signf(d)*minf(ceilf(absf(d)*20.0+0.5)/20.0,4.9)

## A tank that only reaches the far side is worth a second thought.
var one_way_ok := false
func one_way() -> bool:
	return not bool(host.sim.get_hop().get("beyond_rift",false)) and float(host.sim.get_flight_readiness()["propellant_kg"])+1e-6<2.0*return_hop_kg()

func return_hop_kg() -> float:
	return float(host.sim.get_hop_plan(4.9).get("gas_kg",0.0))

func rift_ready() -> bool:
	var d:=rift_hop()
	return d!=0.0 and String(host.sim.get_hop_blocker(int(signf(d)),absf(d))).is_empty()

func hop_rift() -> bool:
	var d:=rift_hop()
	if d==0.0:
		return false
	var why: String=host.sim.get_hop_blocker(int(signf(d)),absf(d))
	jose_cancel("You took the wheel back.")
	if host.fold_arms("hop"):
		return false
	if why.is_empty() and one_way() and not one_way_ok:
		one_way_ok=true
		host.last_command="This tank gets you over the rift but not back. Press Space again to go anyway."
		return false
	if why.is_empty() and host.sim.start_hop(int(signf(d)),absf(d)):
		one_way_ok=false
		host.last_command=""
		host.set_work_view(false)
		return true
	host.last_command="Cannot hop: "+why+"."
	return false

func rift_prompt() -> String:
	var hop: Dictionary=host.sim.get_hop() if ready_native() and host.sim.has_method("get_hop") else {}
	if hop.get("in_flight",false):
		return "In flight: %.1f m up, %.0f%% across" % [float(hop.get("height_m",0.0)),100.0*float(hop["progress"])] if float(hop.get("height_m",0.0))>=0.05 else ("Lifting off" if float(hop["progress"])<0.5 else "Touching down")
	var d:=rift_hop()
	if d==0.0:
		one_way_ok=false
		return ""
	var why: String=host.sim.get_hop_blocker(int(signf(d)),absf(d))
	var gas: float=host.sim.get_hop_plan(absf(d)).get("gas_kg",0.0)
	return "Space: hop the rift. %.2f m on %.1f kg of gas%s" % [absf(d),gas,", too little left to come back" if one_way() else ""] if why.is_empty() else "The rift. "+why

func departure_info() -> Dictionary:
	return host.sim.get_departure() if ready_native() and host.sim.has_method("get_departure") else {}

## The eye needs light on the way up. The flight follows the sun, so any time from
## mid-morning to early afternoon will do. Seconds from noon; 300 of them are lit.
static func light_to_launch(tick: int) -> bool:
	var p:=fposmod(float(tick)/1_000_000.0+300.0,600.0)-300.0
	return p>=-85.0 and p<=80.0

func launch_blocker() -> String:
	var info:=departure_info()
	if info.is_empty():
		return "Unavailable"
	# Space folds the arms first, as it does for a hop.
	if not String(info["blocker"]).is_empty() and not (info["blocker"]=="Stow both arms" and off_spine()):
		return info["blocker"]
	return "" if light_to_launch(host.sim.get_tick()) else "Wait for morning light: the eye needs it on the way up"

func launch_ready() -> bool:
	return not departure_info().is_empty() and launch_blocker().is_empty()

## What F does here and now, for when something bigger has the first word. Empty when it does nothing.
func arm_prompt() -> String:
	var wreckage:=hulk_in_reach()
	var order: Dictionary=salvage_order(wreckage) if not wreckage.is_empty() else {}
	var kiln:=furnace_info()
	if order.is_empty() and not kiln.is_empty() and kiln["built"] and furnace_in_reach(kiln):
		order=furnace_order(kiln)
	if order.is_empty() or not String(order["blocker"]).is_empty():
		order=rock_order()
	return "F: "+String(order["text"]).left(1).to_lower()+String(order["text"]).substr(1) if not order.is_empty() and String(order["blocker"]).is_empty() else ""

func basin_prompt() -> String:
	var away:=departure_info()
	if away.get("flying",false):
		return host.free_flight.prompt() if not host.flying_free.is_empty() and host.free_flight.since>4.0 else host.departure_view.prompt(away)
	if launch_ready():
		var job:=arm_prompt()
		return "Space: launch. %.0f kg of gas, %.0f s of burn, one way" % [float(away["load_kg"]),float(away["burn_s"])]+("" if job.is_empty() else "   "+job)
	if away.get("valid",false) and String(away["blocker"]) in ["","Stow both arms"] and off_spine():
		var job:=arm_prompt()
		return launch_blocker()+". T: speed up time"+("" if job.is_empty() else "   "+job)
	var rift:=rift_prompt()
	if not rift.is_empty():
		return rift
	var wreckage:=hulk_in_reach()
	if not wreckage.is_empty():
		var cut:=salvage_order(wreckage)
		return "F: "+String(cut["text"]).to_lower() if String(cut["blocker"]).is_empty() else String(cut["blocker"])
	var kiln:=furnace_info()
	if not kiln.is_empty():
		var order:=furnace_order(kiln)
		if String(order["blocker"]).is_empty() and (kiln["built"] or not floor_in_reach()):
			return "F: "+String(order["text"]).to_lower()
	var known:=known_floor_rocks()
	if known.is_empty():
		return "Open ground. B: survey the basin for rock"
	var rock:=floor_rock()
	var name_text: String=CrashSite.rock_name(rock["id"]).capitalize()+"  "+rock_hint(rock).to_lower()
	var order:=rock_order()
	if not order.is_empty():
		return name_text+"   "+("F: "+String(order["text"]) if String(order["blocker"]).is_empty() else String(order["blocker"]))
	if floor_in_reach():
		return name_text
	return name_text+("   R: read %s's light" % CrashSite.rock_name(light_target()["id"]) if light_blocker().is_empty() else "   W A S D: drive")

func inspect_delivery() -> void:
	if not delivered() or not host.sim.get_research_samples().has(lot()):
		host.terminal.show_module("Research")
		return
	var terminal = host.terminal
	if terminal.research_lot != lot():
		terminal.research_lot = lot()
		terminal.research_id = ""
		terminal.research_message = ""
	terminal.show_module("Research")

func recharge_blocker() -> String:
	if not ready_native():
		return "Native opening unavailable."
	if state not in ["idle","complete"]:
		return "Finish or recover the active acquisition."
	var power: Dictionary=host.survival_energy()
	if power.is_empty():
		return "Native power telemetry unavailable."
	if power.get("ground_trial_active",false):
		return "Stop ground motion first."
	if not power.get("hibernate",false):
		return "Isolate powered circuits in Power (Hibernate)."
	if power["reserve_j"]>=power["capacity_j"]:
		return "Battery reserve is full."
	var process: Dictionary=host.sim.get_phase_cycle()
	if not process.is_empty():
		return "Active process: %s (%s). Restore required power and finish work in Research; do not abort unless intended." % [str(process.get("operation","processing")),str(process.get("lot","unknown lot"))]
	var seated: String=host.sim.get_campaign_crusher_lot()
	if not seated.is_empty():
		return "Fixture occupied by %s. Restart CPU in Power, open Research and select Release, then Hibernate." % seated
	for i in [0,1]:
		var arm: Dictionary=host.sim.get_arm_state(i)
		if arm.get("deploying",false) or arm.get("stowing",false):
			return "Wait for arm deployment or stow to finish."
	return ""

func can_wait_for_recharge() -> bool:
	return recharge_blocker().is_empty()

func select_recharge_target(index: int) -> void:
	if index<0 or index>=RECHARGE_TARGETS.size():
		return
	recharge_target_fraction=RECHARGE_TARGETS[index]
	recharge_target_picker.select(index)
	if host.interface_cues != null and host.ready_for_boot:
		host._refresh()
	refresh()

func can_wait_to_target() -> bool:
	return can_wait_for_recharge() and host.sim.get_stored_energy_j()<recharge_target_fraction*host.sim.get_energy_capacity_j()

func wait_to_target() -> void:
	if not can_wait_to_target() or host.sim.save_json().is_empty():
		message="Target recharge refused: reserve reached or active work/circuits prevent waiting."
	else:
		var before: float=host.sim.get_stored_energy_j()
		var tick_before: int=host.sim.get_tick()
		var completed:=0
		for cycle in range(RECHARGE_TARGET_LIMIT):
			if not can_wait_to_target() or not host.sim.advance_ticks(RECHARGE_CYCLE_TICKS):
				break
			completed+=1
		message="Target wait: %d cycles, %.2f simulated min, reserve change %+.2f kJ. Restart circuits explicitly."%[completed,float(host.sim.get_tick()-tick_before)/60000000.0,(host.sim.get_stored_energy_j()-before)/1000.0]
	host._refresh()
	host.terminal.refresh()
	refresh()

func wait_for_recharge(cycles: int=1) -> void:
	if cycles not in [1,4] or not can_wait_for_recharge() or host.sim.save_json().is_empty():
		message="Recharge wait refused: finish active work and isolate powered circuits."
	else:
		var before: float=host.sim.get_stored_energy_j()
		var tick_before: int=host.sim.get_tick()
		var completed:=0
		for i in range(cycles):
			# Recheck native safety and capacity at every bounded cycle.
			if not can_wait_for_recharge():
				break
			if not host.sim.advance_ticks(600000000):
				break
			completed+=1
		var elapsed: float=float(host.sim.get_tick()-tick_before)/60000000.0
		message="%d/%d cycles completed (%.2f simulated min); reserve change %+.2f kJ. Restart circuits explicitly." % [completed,cycles,elapsed,(host.sim.get_stored_energy_j()-before)/1000.0]
	host._refresh()
	host.terminal.refresh()

func refresh() -> void:
	if action == null:
		return
	var valid := ready_native()
	var done := delivered()
	var online := optical_online()
	if valid and state in ["idle","complete"]:
		state="complete" if done else "idle"
	recharge_button.disabled=not can_wait_for_recharge()
	recharge_batch_button.disabled=recharge_button.disabled
	recharge_target_button.disabled=not can_wait_to_target()
	recharge_target_button.text="Recharge toward %.0f%% reserve"%(100.0*recharge_target_fraction)
	var blocker:=recharge_blocker()
	var charge_text: String="ACCELERATED RECHARGE: Ready" if blocker.is_empty() else "ACCELERATED RECHARGE: Blocked — "+blocker
	if valid:
		var power: Dictionary=host.survival_energy()
		if not power.is_empty():
			var reserve: float=float(power["reserve_j"])
			var capacity: float=float(power["capacity_j"])
			var net: float=float(power["net_w"])
			var progress: float=0.0 if capacity<=0.0 else 100.0*reserve/capacity
			charge_text+="\nReserve %.2f / %.2f kJ (%.0f%%) | Net %+.1f W" % [reserve/1000.0,capacity/1000.0,progress,net]
			if power.get("hibernate",false):
				charge_text+=" | Passive charging when sunlight is available."
			if net>0.0:
				var target_fraction: float=recharge_target_fraction if recharge_target_picker!=null else 1.0
				for seconds_to in [[capacity-reserve,100.0],[target_fraction*capacity-reserve,target_fraction*100.0]]:
					if seconds_to[0]<=0.0:
						continue
					charge_text+=" | ETA %.0f%%: ~%.1f min" % [seconds_to[1],(seconds_to[0]/net)/60.0]
				charge_text+=" (assumes current generation holds; actual rate varies with sun exposure, not yet a day/night forecast)"
			elif reserve<capacity:
				charge_text+=" | No net charge at the current rate; ETA unavailable."
	recharge_status.text=charge_text
	recharge_button.tooltip_text=blocker
	recharge_batch_button.tooltip_text=blocker
	recharge_target_button.tooltip_text=blocker if not blocker.is_empty() else "Selected reserve reached." if not can_wait_to_target() else "At most sixteen native cycles; stops at selected reserve."
	picker.clear()
	var plot_points: Array[Dictionary]=[]
	if online:
		var all:=sources()
		for i in range(all.size()):
			var source: Dictionary=all[i]
			var center: PackedFloat64Array=host.sim.get_body_center(source["id"])
			var present: bool=center.size()==3
			var nearby:=present and at_source_station(i)
			var name: String=source_name(i)
			if present:
				plot_points.append({"point":Vector2(center[0],center[2]),"selected":i==selected,"index":i,"nearby":nearby,"lot":String(source["id"]),"name":name})
			picker.add_item("%s — %s" % [name,"recovered; another comes loose within a day" if not present and not source.has("outcrop_cut") and not source.has("portion") and source["id"]==newest_piece(source) else "recovered" if not present else "available" if nearby else "outside current survey station"])
		picker.select(selected)
	else:
		picker.add_item("Optical feed offline")
	plot.set_readout(online,host.sim.get_position() if online else PackedFloat64Array(),plot_points,state in ["idle", "complete"])
	beside.refresh()
	plot.visible=not beside.visible
	picker.disabled=not online or state not in ["idle","complete"]
	next_source.disabled = next_index() < 0
	next_source.tooltip_text = "Select another uncollected specimen at this station. No arm motion." if not next_source.disabled else "No other local target available while stationary, with optics on and the arm idle."
	action.text = "Recovered" if done else "Acquire local specimen" if state == "idle" else "Retry current native route"
	action.disabled = not acquisition_allowed()
	action.tooltip_text = "Finish or release the fixture first." if valid and (not host.sim.get_phase_cycle().is_empty() or not host.sim.get_campaign_crusher_lot().is_empty()) else ""
	pause_button.text = "Resume acquisition" if paused else "Pause after current waypoint"
	pause_button.disabled = not valid or done or state in ["idle","blocked"]
	var attached: bool=valid and host.sim.get_arm_state(0).get("tool_attached",false)
	tool_button.text="Remove processing tool" if attached else "Fit processing tool"
	tool_button.disabled = not tool_change_allowed()
	research_button.disabled = not done
	var location := "Pick a specimen in the picture, then let the arm fetch it." if online else "The eye is off, so the arm cannot see the specimens."
	if online and not done and host.sim.get_body_center(target()).is_empty():
		location = "This specimen is not lying here any more."
	elif online and not done and not at_source_station(selected):
		var pos: PackedFloat64Array=host.sim.get_position()
		var station_x: float=float(sources()[selected].get("station_x",0.0))
		location=OFF_SPINE if off_spine() else SQUARE_UP_FIRST % absf(heading()) if not squared_up() else "%s is outside this station. Its survey station is at X=%.3f m; you are at X=%.3f m (%.3f m %s). Choose it below and let José take the wheel, or drive with the Power mobility controls and stop there." % [source_name(selected),station_x,pos[0],absf(station_x-pos[0]),"+X" if station_x>pos[0] else "-X"]

	if done:
		location = "You have this one on board. Open Research to test it."
	refresh_jose()
	refresh_outcrop()
	var feedback:=message
	if message==INITIAL_MESSAGE and online:
		feedback="Select Acquire local specimen. The arm will approach, grasp and deliver the sample."
	var lines: Array[String]=[location]
	if paused:
		lines.append("The arm is paused.")
	elif not state in ["idle","blocked"] and not done:
		lines.append("The arm is at work: %s." % state.replace("_"," "))
	if not feedback.is_empty() and feedback != location:
		lines.append(feedback)
	status.text = "\n".join(lines)
	refresh_sections()

func start_or_retry() -> void:
	if not acquisition_allowed():
		return
	paused = false
	if state == "blocked":
		# Native rejected a route or command. Do not re-register the sample,
		# discard a held object, or invent a new joint state.
		if resume_state in CUT_STATES:
			state = "cut_deploy"
			message = "Retrying the outcrop cut route."
			refresh()
			return
		if host.sim.get_held_specimen(0) == target():
			begin_delivery()
		elif resume_state == "approach":
			begin_approach(false)
		else:
			state = "deploy"
	else:
		state = "deploy"
		message = "Acquisition requested; native port arm deployment."
	refresh()

var resume_state := ""
func block(reason: String) -> void:
	if went_on:
		# Nobody asked for this load just now, so nobody has to clear it away.
		went_on = false
		state = "idle"
		resume_state = ""
		message = "The arm left the rest of the furnace rock in the cache."
		refresh()
		return
	resume_state = state
	state = "blocked"
	message = reason
	refresh()

func toggle_pause() -> void:
	paused = not paused
	refresh()

func fit_tool() -> void:
	if tool_change_allowed():
		if host.sim.get_arm_state(0).get("tool_attached",false):
			message="Tool removed." if host.sim.detach_tool(0) else "Native tool removal refused."
		else:
			message = "Tool attached." if host.sim.attach_tool(0) else "Native tool attachment refused."
	refresh()

func begin_approach(select_target: bool = true) -> void:
	state = "approach"
	if select_target and not host.sim.begin_specimen_acquisition(0,target()):
		block("Native acquisition selection refused.")
		resume_state = "deploy"
		return
	var path: Dictionary = host.sim.plan_arm_path(0,sources()[selected]["angles"][0],sources()[selected]["angles"][1],sources()[selected]["angles"][2])
	if not path.get("ok",false):
		block("Native approach planner refused; retry or inspect equipment.")
		return
	route = path.get("waypoints",[])
	index = 0
	commanded = false
	message = "Following native collision-aware approach."

func begin_delivery() -> void:
	state = "delivery"
	var path: Dictionary = host.sim.plan_specimen_delivery(0)
	if not path.get("ok",false):
		block("Native delivery planner refused; specimen remains held.")
		return
	route = path.get("waypoints",[])
	index = 0
	commanded = false
	message = "Carrying specimen to the native intake."

## The stops on the drive line, then every place the probe knows in the basin.
func jose_places() -> Array:
	var all: Array=JOSE_PLACES.duplicate()
	if not ready_native() or not host.sim.has_method("get_basin_survey"):
		return all
	if known_floor_rocks().is_empty():
		return all
	all.append({"id":"foot","name":"Basin floor, at the foot of the ramp"})
	for rock in known_floor_rocks():
		all.append({"id":rock["id"],"name":CrashSite.rock_name(rock["id"]).capitalize()+" (basin)"})
	if furnace_info().get("built",false):
		all.append({"id":"furnace","name":"Sun furnace"})
	return all

func jose_index(id: String) -> int:
	var all:=jose_places()
	for i in all.size():
		if String(all[i].get("id",""))==id:
			return i
	return -1

func select_jose_place(i: int) -> void:
	if i<0 or i>=jose_places().size():
		return
	# Changing the destination never lets José keep driving blindly.
	if jose_engaged:
		jose_cancel("Destination changed; José released the wheel. Engage again to go there.")
	jose_place=i
	jose_spot=String(jose_places()[i].get("id",""))
	refresh()

## Where the hull has to stand for this place, on the native ground plane.
func jose_target(place: Dictionary) -> Vector2:
	match String(place.get("id","")):
		"":
			return Vector2(float(place["x"]),0.0)
		"foot":
			return host.terminal.RAMP_FOOT+Vector2(0,0.5)
		"furnace":
			return host.terminal.furnace_stop(furnace_info())
	var at: PackedFloat64Array=host.sim.get_body_center(place["id"])
	return host.terminal.arm_stop(Vector2(at[0],at[1])) if at.size()==3 else Vector2.INF

## What the arm works at this place, INF where there is nothing to work.
func jose_thing(place: Dictionary) -> Vector2:
	match String(place.get("id","")):
		"", "foot":
			return Vector2.INF
		"furnace":
			return Vector2(furnace_info()["hearth"][0],furnace_info()["hearth"][1])
	var at: PackedFloat64Array=host.sim.get_body_center(place["id"])
	return Vector2(at[0],at[1]) if at.size()==3 else Vector2.INF

func jose_in_reach(place: Dictionary) -> bool:
	match String(place.get("id","")):
		"", "foot":
			return false
		"furnace":
			return furnace_in_reach(furnace_info())
	return on_floor() and floor_rock()["id"]==place["id"] and floor_in_reach()

## True while the way there is not simply along the drive line.
func jose_roams(place: Dictionary) -> bool:
	return place.has("id") or off_spine()

## The leg José drives now: down the ramp, across the floor, or up again.
func jose_leg(place: Dictionary) -> Vector2:
	var t=host.terminal
	var here: Vector2=t.expedition.here()
	var foot: Vector2=t.RAMP_FOOT
	var in_lane:=absf(here.x)<0.9 and here.y<=foot.y+1.0
	if place.has("id"):
		# Already level with the floor: the ramp is behind, wherever he stands beside it.
		if not off_spine() or not host.survival_energy().get("on_level_ground",true):
			return foot+Vector2(0,0.5)
		return t.expedition.way_round(jose_target(place))
	return Vector2.ZERO if in_lane else t.expedition.way_round(foot)

## Why José cannot go there from here, "" when he can.
func jose_refusal(place: Dictionary) -> String:
	if not jose_available():
		return "Needs the installed ground drive."
	var pos: PackedFloat64Array=host.sim.get_position()
	if not jose_roams(place):
		if ridge_between(pos[0],float(place["x"])):
			return "The rubble ridge blocks the ground drive to there. Hop over it (Power)."
		return "You are here." if Jose.at_place(pos[0],pos[1],heading(),float(place["x"])) else ""
	var here:=Vector2(pos[0],pos[1])
	var to:=jose_target(place)
	if to==Vector2.INF:
		return "That place is not known."
	if not off_spine() and pos[0]<RIDGE_SPLIT_X:
		return "The rubble ridge is in the way. Hop back over it first (Power)."
	if host.terminal.expedition.beyond(here)!=host.terminal.expedition.beyond(to):
		return "The rift is in the way. Only a hop gets across."
	# Standing on the mark is not enough: the arm's side has to face the work.
	if jose_in_reach(place) or here.distance_to(to)<=Jose.REACHED_M and jose_turned(place):
		return "You are here."
	# Turning into the parking spot at the top costs him several pulses more.
	if host.terminal.low_for_drive(jose_distance(place) if place.has("id") else 1.5*jose_distance(place)+8.0):
		return "The battery is too low for the way there (about %.0f m). Recharge first." % jose_distance(place)
	return ""

func jose_turned(place: Dictionary) -> bool:
	var thing:=jose_thing(place)
	return thing==Vector2.INF or absf(angle_difference(deg_to_rad(heading()),host.terminal.arm_ahead(thing).angle()))<=deg_to_rad(Jose.FACE_DEG)

func jose_distance(place: Dictionary) -> float:
	var here: Vector2=host.terminal.expedition.here()
	var foot: Vector2=host.terminal.RAMP_FOOT
	if place.has("id") and (not off_spine() or not host.survival_energy().get("on_level_ground",true)):
		return here.distance_to(foot)+foot.distance_to(jose_target(place))
	if not place.has("id"):
		return here.length() if here.y<=foot.y+1.0 and absf(here.x)<0.9 else here.distance_to(foot)+foot.length()
	return here.distance_to(jose_target(place))

func jose_available() -> bool:
	return ready_native() and float(host.survival_energy().get("drive_force_n",0.0))>0.0

## The aft rubble ridge stops the ground drive, so a stop on its far side needs a hop.
func ridge_between(x: float, dest_x: float) -> bool:
	return host.sim.get_body_center(CrashSite.RIDGE["id"]).size()==3 and (x<RIDGE_SPLIT_X)!=(dest_x<RIDGE_SPLIT_X)
const RIDGE_SPLIT_X := -0.48

func toggle_jose() -> void:
	if jose_engaged:
		jose_cancel("You took the wheel back.")
		return
	if not jose_refusal(jose_places()[jose_place]).is_empty():
		return
	jose_engaged=true
	jose_nearest=INF
	jose_nearest_s=float(host.sim.get_tick())/1000000.0
	jose_goal=Vector2.INF
	jose_pulses=0
	jose_last_progress=1.0
	jose_last_turn=0.0
	jose_was_driving=false
	jose_message=""
	host.last_command="José has the wheel: "+String(jose_places()[jose_place]["name"])+"."
	refresh()

## Any manual drive control, Brake, or a lost destination releases José at once.
func jose_cancel(reason: String) -> void:
	if not jose_engaged:
		return
	jose_engaged=false
	if host.sim!=null and (host.survival_energy().get("ground_trial_targeted",false) or jose_roams(jose_places()[jose_place]) and host.survival_energy().get("ground_trial_active",false)):
		host.sim.stop_ground_trial()
	jose_message=reason
	host.last_command="José released the wheel. "+reason
	host.drive_notice=host.last_command
	refresh()

func advance_jose() -> void:
	if not jose_engaged:
		return
	if not jose_available():
		jose_cancel("Ground drive unavailable.")
		return
	var p: Dictionary=host.survival_energy()
	var pos: PackedFloat64Array=host.sim.get_position()
	var x: float=pos[0]
	var y: float=pos[1]
	var driving: bool=p.get("ground_trial_active",false)
	if jose_was_driving and not driving:
		jose_last_progress=Vector2(x-jose_pulse_start.x,y-jose_pulse_start.y).length()
		jose_last_turn=absf(rad_to_deg(angle_difference(deg_to_rad(jose_pulse_start.z),deg_to_rad(heading()))))
	jose_was_driving=driving
	var place: Dictionary=jose_places()[jose_place]
	if jose_roams(place):
		advance_roaming(place,p,Vector2(x,y),driving)
		return
	var d: Dictionary=Jose.decide({"x":x,"dest_x":float(place["x"]),"trial_active":driving,
		"blocker":String(p.get("ground_trial_blocker","")),"energy_j":float(p.get("reserve_j",0.0)),
		"critical_j":float(p.get("critical_reserve_j",0.0)),"pulses":jose_pulses,"last_progress_m":jose_last_progress,
		"y":y,"heading":heading(),"last_turn_deg":jose_last_turn})
	match d["action"]:
		"wait":
			return
		"arrived":
			jose_engaged=false
			jose_message="Arrived at %s after %d drive pulse%s. Control is yours." % [place["name"],jose_pulses,"" if jose_pulses==1 else "s"]
			# Put back what José changed: the port arm it stowed, so staging and
			# acquisition work as before the drive. Same native arm command.
			if jose_stowed and not host.sim.get_arm_state(0).get("deployed",false):
				jose_message+=" Port arm redeploying." if host.sim.toggle_arm(0) else " Port arm stays stowed (native refusal)."
			jose_stowed=false
			# D12: point at what is now in reach; selection only, never acquisition.
			for i in range(sources().size()):
				if at_source_station(i) and host.sim.get_body_center(sources()[i]["id"]).size()==3 and not (i==selected and delivered()):
					if state in ["idle","complete"]:
						select_source(i)
					jose_message+=" Now in reach: %s. Select Acquire to recover it." % source_name(i)
					break
			host.last_command="José arrived. Control is yours."
		"stow":
			var arm_busy:=false
			for i in [0,1]:
				var arm: Dictionary=host.sim.get_arm_state(i)
				arm_busy=arm_busy or arm.get("deploying",false) or arm.get("stowing",false)
			if not arm_busy and host.terminal!=null:
				host.terminal.stow_for_trial(true)
				jose_stowed=true
			jose_message=d["reason"]
		"pulse","turn":
			jose_pulse_start=Vector3(x,y,heading())
			if host.sim.start_ground_turn_to(d["heading"]) if d["action"]=="turn" else host.sim.start_ground_trial_to(float(place["x"])):
				jose_pulses+=1
				jose_was_driving=true
				jose_message=d["reason"]
			else:
				var why: String=host.survival_energy().get("ground_result","")
				jose_cancel(why if not why.is_empty() else "The simulation refused the drive pulse.")
				return
		"stop":
			jose_cancel(d["reason"])
			return
	refresh()

## Across the basin: the same turn pulses and held drive as the player's keys.
func advance_roaming(place: Dictionary, p: Dictionary, here: Vector2, driving: bool) -> void:
	var now:=float(host.sim.get_tick())/1000000.0
	var leg:=jose_leg(place)
	var final: bool=place.has("id") and leg.distance_to(jose_target(place))<0.01
	# A new leg starts its own clock.
	if jose_goal.distance_to(leg)>1.0:
		jose_goal=leg
		jose_nearest=INF
	if here.distance_to(leg)<jose_nearest-0.02 or p.get("ground_turn_active",false) or arms_busy():
		jose_nearest=minf(jose_nearest,here.distance_to(leg))
		jose_nearest_s=now
	var held: bool=p.get("ground_drive_held",false)
	var ctx:={"close":Jose.MARK_M if final and place["id"]!="foot" else Jose.REACHED_M,"here":here,"to":leg,"heading":heading(),"turning":driving and not held,"driving":held,
		"in_reach":jose_in_reach(place),"on_ramp":not bool(p.get("on_level_ground",true)),"blocker":String(p.get("ground_trial_blocker","")),
		"energy_j":float(p.get("reserve_j",0.0)),"floor_j":float(p.get("critical_reserve_j",0.0))+1000.0,"stuck_s":now-jose_nearest_s}
	if final and jose_thing(place)!=Vector2.INF:
		ctx["face"]=rad_to_deg(host.terminal.arm_ahead(jose_thing(place)).angle())
	var d: Dictionary=Jose.roam(ctx)
	match d["action"]:
		"arrived":
			host.sim.stop_ground_trial()
			# A waypoint round a rock, or the foot of the ramp: carry on from it.
			if final or jose_in_reach(place):
				jose_engaged=false
				jose_message="Arrived at %s. Control is yours." % place["name"]
				host.last_command="José arrived. Control is yours."
				host.drive_notice=jose_message
				refresh()
		"stow":
			if not arms_busy() and host.terminal!=null:
				host.terminal.stow_for_trial(true)
				jose_stowed=true
			jose_message=d["reason"]
		"brake":
			host.sim.stop_ground_trial()
		"turn":
			if not host.sim.start_ground_turn_to(d["heading"]):
				jose_cancel(ground_reason("The simulation refused the turn."))
		"drive":
			if not host.sim.set_ground_drive(int(d["throttle"]),0):
				jose_cancel(ground_reason("The simulation refused the drive."))
		"stop":
			jose_cancel(d["reason"])
	if jose_engaged:
		host.drive_notice="José is driving to %s, %.0f m to go. Any drive key takes the wheel back." % [place["name"],jose_distance(place)]

func ground_reason(fallback: String) -> String:
	var why:=String(host.survival_energy().get("ground_result",""))
	return why if not why.is_empty() else fallback

func arms_busy() -> bool:
	return [0,1].any(func(i): return host.sim.get_arm_state(i).get("deploying",false) or host.sim.get_arm_state(i).get("stowing",false))

func refresh_jose() -> void:
	if jose_status==null:
		return
	var available:=jose_available()
	var all:=jose_places()
	# A newly found crag may shift the list; the choice stays with its place.
	if not jose_spot.is_empty():
		jose_place=maxi(0,jose_index(jose_spot))
	if jose_picker.item_count!=all.size() or jose_picker.get_item_text(all.size()-1)!=all[-1]["name"]:
		jose_picker.clear()
		for spot in all:
			jose_picker.add_item(spot["name"])
	jose_picker.select(jose_place)
	var place: Dictionary=all[jose_place]
	var refusal:=jose_refusal(place)
	var pos: PackedFloat64Array=host.sim.get_position() if available else PackedFloat64Array([0.0,0.0,0.0])
	var lines: Array[String]=[Jose.header(jose_engaged,String(place["name"]))]
	if not available:
		lines.append("Needs the installed ground drive.")
	elif not jose_engaged and not refusal.is_empty():
		lines.append(refusal)
	elif not jose_engaged and jose_roams(place):
		lines.append("About %.0f m. José drives there and stops within reach, at the same cost as driving yourself. Brake or any drive key takes the wheel back." % jose_distance(place))
	elif not jose_engaged:
		lines.append(Jose.preview(pos[0],float(place["x"]),pos[1],heading()))
	if not jose_message.is_empty():
		lines.append(jose_message)
	jose_status.text="\n".join(lines)
	jose_button.text="Take back the wheel" if jose_engaged else "José, take the wheel"
	jose_button.disabled=not jose_engaged and not refusal.is_empty()
	jose_picker.disabled=not available

func advance_route() -> void:
	advance_jose()
	if not ready_native() or state in ["idle","blocked","complete"]:
		return
	if paused or not optical_online():
		command_tick = host.sim.get_tick()
		return
	var arm: Dictionary = host.sim.get_arm_state(0)
	if state in CUT_STATES and advance_cut(arm):
		return
	if state == "deploy":
		if arm.get("deploying",false) or arm.get("stowing",false):
			return
		if not arm.get("deployed",false):
			if not host.sim.toggle_arm(0):
				block("Native arm deployment refused.")
			return
		if arm.get("tool_attached",false):
			if not host.sim.detach_tool(0):
				block("Native tool removal refused.")
			return
		begin_approach()
		return
	if index < route.size():
		var waypoint: PackedFloat64Array = route[index]
		if not commanded:
			if not host.sim.set_joint_targets(0,waypoint[0],waypoint[1],waypoint[2]):
				block("Native joint command refused.")
				return
			commanded = true
			command_tick = host.sim.get_tick()
			return
		var angles: PackedFloat64Array = arm["angles"]
		if absf(angles[0]-waypoint[0])+absf(angles[1]-waypoint[1])+absf(angles[2]-waypoint[2]) > 0.001:
			if host.sim.get_tick()-command_tick > 15000000:
				block("Waypoint did not converge; native inventory and arm state preserved.")
			return
		index += 1
		commanded = false
		return
	if state == "cut_approach" and cut_job=="drill":
		if not begin_drill_pass():
			return
	elif state == "cut_approach" and cut_job in CACHE_JOBS:
		if not begin_cache_job():
			return
	elif state == "cut_approach" and cut_job in STATION_JOBS:
		if not begin_station_job():
			return
	elif state == "cut_approach" and cut_job in FAB_JOBS:
		if not begin_fab_job():
			return
	elif state == "cut_approach" and cut_job in FURNACE_JOBS:
		if not begin_furnace_job():
			return
	elif state == "cut_approach":
		var pickup: Array=CrashSite.OUTCROP["pickup"]
		var refusal: String=host.sim.get_outcrop_cut_blocker(0,CrashSite.OUTCROP["id"],pickup[0],pickup[1],pickup[2])
		if not refusal.is_empty() or not host.sim.start_outcrop_cut(0,CrashSite.OUTCROP["id"],pickup[0],pickup[1],pickup[2]):
			block("Native cut refused: "+(refusal if not refusal.is_empty() else "start rejected")+". No energy spent.")
			resume_state="cut_deploy"
			return
		state="cutting"
		message="Cutting: prepaid %.0f J; the tool must stay on the face for %.0f simulated seconds." % [float(outcrop_info().get("cut_energy_j",0.0)),float(outcrop_info().get("cut_seconds",0.0))]
	elif state == "approach":
		if not host.sim.grasp_specimen(0,target()):
			block("Native grasp refused; no inventory awarded.")
			return
		begin_delivery()
	elif state == "delivery":
		if not host.sim.deliver_specimen(0):
			block("Native intake refused; specimen remains held.")
			return
		state = "complete"
		message = "Sample banked through physical intake. Inspect it in Research."
	refresh()


# ------------------------------------------------------------------ mine slice 1: crash-site outcrop
func outcrop_info() -> Dictionary:
	return host.sim.get_outcrop(work_outcrop()["id"]) if ready_native() else {}

## Flight slice 5E: landed at outcrop D (the hop destination), the port arm
## works D instead of A. Native gates still decide at the face.
const NO_CUT_AT_DEST := "No cut route at outcrop D: the gripper cannot reach a loose sample there. Drill it for bulk rock instead."
func at_destination() -> bool:
	if not ready_native() or host.sim.get_outcrop(CrashSite.DEST["id"]).is_empty():
		return false
	var pos: PackedFloat64Array=host.sim.get_position()
	return squared_up() and absf(pos[0]-float(CrashSite.DEST["hop_x"]))<=0.025 and absf(pos[1])<=0.005 and absf(pos[2])<=0.005

func work_outcrop() -> Dictionary:
	return floor_rock() if on_floor() else CrashSite.DEST if at_destination() else CrashSite.OUTCROP

## Down on the basin floor the port arm works whichever rock the wreck stands
## beside, so reach is the native pose search, not an authored spot.
const NO_CUT_ON_FLOOR := "No cut route out here: drill this rock for bulk instead."
var floor_key: Array=[]
var floor_reached:=false
func on_floor() -> bool:
	return off_spine() and ready_native() and not known_floor_rocks().is_empty()

func known_floor_rocks() -> Array:
	return CrashSite.floor_rocks().filter(func(r): return not host.sim.get_outcrop(r["id"]).is_empty())

func rock_offset(rock: Dictionary) -> Vector2:
	var pos: PackedFloat64Array=host.sim.get_position()
	return Vector2(float(rock["native"][0])-pos[0],float(rock["native"][1])-pos[1])

## The nearest known rock on the basin floor (they stand many metres apart).
func floor_rock() -> Dictionary:
	var best: Dictionary=CrashSite.FLOOR
	var gap:=INF
	for rock in known_floor_rocks():
		var d:=rock_offset(rock).length()
		if d<gap:
			gap=d
			best=rock
	return best

func floor_in_reach() -> bool:
	var rock:=floor_rock()
	var key: Array=[host.sim.get_position(),heading(),host.probe_moving(),host.sim.get_instance_id(),host.sim.get_arm_state(0).get("deployed",false),rock["id"]]
	if key!=floor_key:
		floor_key=key
		# The search is only worth its cost beside the rock.
		floor_reached=rock_offset(rock).length()<8.0 and not host.sim.get_tool_work_pose(0,rock["id"]).is_empty()
	return floor_reached

func rock_hint(rock: Dictionary) -> String:
	if rock["id"]==floor_rock()["id"] and not host.survival_energy().get("ground_trial_active",false) and floor_in_reach():
		return "IN ARM REACH"
	return host.direction_text(rock_offset(rock))

func floor_blocker() -> String:
	if not on_floor():
		return OFF_SPINE
	if not host.survival_energy().get("on_level_ground",false):
		return "Drive off the ramp onto the level floor first."
	if host.survival_energy().get("ground_trial_active",false):
		return "Stop the probe first."
	if not floor_in_reach():
		var rock:=floor_rock()
		return "%s is out of arm reach: %s. Stop with it 2 to 4 m ahead and 1 to 2 m to the hull's left." % [CrashSite.rock_name(rock["id"]).capitalize(),host.direction_text(rock_offset(rock)).to_lower()]
	return ""

# ------------------------------------------------------------------ basin survey (docs/BASIN_SURVEY.md)
var survey_button: Button
var survey_status: Label
var surveying:=false
## What the last survey found, shown in the optical view until the next order.
var survey_result:=""

func survey_info() -> Dictionary:
	return host.sim.get_basin_survey() if ready_native() and host.sim.has_method("get_basin_survey") else {}

func survey_blocker() -> String:
	if not optical_online():
		return "Restore the optical feed first."
	if state not in ["idle","complete"]:
		return "Finish the current arm route first."
	return String(survey_info().get("blocker","No survey instrument."))

func start_survey() -> bool:
	var refusal:=survey_blocker()
	survey_result=""
	if not refusal.is_empty() or not host.sim.start_basin_survey():
		message="Survey refused: "+(refusal if not refusal.is_empty() else "start rejected")+". No energy spent."
		survey_result=message
		refresh()
		return false
	surveying=true
	var info:=survey_info()
	message="Surveying the basin: the eye turns a full circle in %.0f simulated seconds. This eye can tell rock from ground out to %.0f m." % [float(info["seconds"]),float(info["range_m"])]
	refresh()
	return true

## 0 to 1 while the eye turns, else -1.
func survey_progress() -> float:
	if not ready_native():
		return -1.0
	var job: Dictionary=host.sim.get_outcrop_job()
	if String(job.get("kind",""))!="survey":
		return -1.0
	surveying=true
	return clampf(1.0-float(job["remaining_s"])/maxf(float(survey_info().get("seconds",24.0)),0.001),0.0,1.0)

# ---- reading a rock's light (docs/ROCK_LIGHT_MK1.md)
var light_button: Button
## The rock whose light is being read, while the eye holds on it.
var light_rock: Dictionary={}

func rock_light(id: String) -> Dictionary:
	return host.sim.get_rock_light(id) if ready_native() and host.sim.has_method("get_rock_light") else {}

## Every rock the probe knows, wherever it stands.
func readable_rocks() -> Array:
	if not ready_native():
		return []
	return CrashSite.rock_ids().filter(func(id): return not host.sim.get_outcrop(id).is_empty() and host.sim.get_body_center(id).size()==3).map(func(id): return {"id":id,"native":Array(host.sim.get_body_center(id))})

## The rock nearest to where the hull faces, taking one that can be read now first.
func light_target() -> Dictionary:
	var known:=readable_rocks()
	if navigation!=null and not navigation.selected_id.is_empty():
		return SurveyEvidence.preferred_light_target(known,navigation.selected_id)
	var best: Dictionary={}
	var least:=INF
	for rock in known:
		var offset:=rock_offset(rock)
		var turn:=absf(wrapf(rad_to_deg(atan2(offset.y,offset.x))-heading(),-180.0,180.0))
		if not String(rock_light(rock["id"]).get("blocker","")).is_empty():
			turn+=1000.0
		if turn<least:
			least=turn
			best=rock
	return best

func light_blocker() -> String:
	if not optical_online():
		return "Restore the optical feed first."
	if state not in ["idle","complete"]:
		return "Finish the current arm route first."
	var rock:=light_target()
	if rock.is_empty():
		return "Selected waypoint is unavailable. Clear or choose another in Recovery." if navigation!=null and not navigation.selected_id.is_empty() else "No rock known yet: survey the basin first."
	return String(rock_light(rock["id"]).get("blocker","No reading instrument."))

func read_light() -> bool:
	var refusal:=light_blocker()
	var rock:=light_target()
	survey_result=""
	if not refusal.is_empty() or not host.sim.start_rock_reading(rock["id"]):
		message="Reading refused: "+(refusal if not refusal.is_empty() else "start rejected")+". No energy spent."
		survey_result=message
		refresh()
		return false
	light_rock=rock
	message="Reading %s through each filter: hold still for %.0f simulated seconds." % [CrashSite.rock_name(rock["id"]),float(rock_light(rock["id"])["seconds"])]
	refresh()
	return true

## 0 to 1 while the filters step over a rock, else -1.
func light_progress() -> float:
	if light_rock.is_empty() or not ready_native():
		return -1.0
	var job: Dictionary=host.sim.get_outcrop_job()
	if String(job.get("kind",""))!="reading":
		return -1.0
	return clampf(1.0-float(job["remaining_s"])/maxf(float(rock_light(light_rock["id"]).get("seconds",6.0)),0.001),0.0,1.0)

## Short form for the mark over a rock in the feed.
func light_tag(id: String) -> String:
	var reading: Dictionary=rock_light(id).get("reading",{})
	return "" if reading.is_empty() else "gas %.0f%% ±%.0f  clear %.0f%% ±%.0f" % [100.0*float(reading["gas"]),ceilf(100.0*float(reading["gas_error"])),100.0*float(reading["clear"]),100.0*float(reading["clear_error"])]

func refresh_light() -> void:
	light_button.visible=survey_button.visible and not readable_rocks().is_empty()
	if not light_button.visible:
		return
	var refusal:=light_blocker()
	var rock:=light_target()
	if rock.is_empty():
		light_button.text="Select a registered optical target"
		light_button.disabled=true
		light_button.tooltip_text=refusal
		return
	var info:=rock_light(rock["id"])
	light_button.text="Read %s's light (%.0f J, %.0f s)" % [CrashSite.rock_name(rock["id"]),float(info["energy_j"]),float(info["seconds"])] if refusal.is_empty() else "Read %s's light (blocked)" % CrashSite.rock_name(rock["id"])
	light_button.disabled=not refusal.is_empty()
	light_button.tooltip_text=refusal if not refusal.is_empty() else "Looks at the rock through every mounted filter and estimates its frozen gas and clarity. Strength and conduction never show in light: those take a sample."

# ---- sun furnace (docs/SUN_FURNACE_MK1.md)
const FURNACE_ID := "basin-furnace"
var furnace_button: Button
var furnace_status: Label

func furnace_info() -> Dictionary:
	return host.sim.get_furnace(0) if ready_native() and host.sim.has_method("get_furnace") else {}

func furnace_offset(info: Dictionary) -> Vector2:
	var pos: PackedFloat64Array=host.sim.get_position()
	return Vector2(float(info["hearth"][0])-pos[0],float(info["hearth"][1])-pos[1])

var furnace_key: Array=[]
var furnace_reached:=false
func furnace_in_reach(info: Dictionary) -> bool:
	var key: Array=[host.sim.get_position(),heading(),host.probe_moving(),host.sim.get_instance_id(),host.sim.get_arm_state(0).get("deployed",false),info.get("built",false)]
	if key!=furnace_key:
		furnace_key=key
		furnace_reached=furnace_offset(info).length()<8.0 and not failed_here(FURNACE_ID) and not host.sim.get_tool_work_pose(0,FURNACE_ID).is_empty()
	return furnace_reached

## Where the arm set out for something on the floor and could not get there. The
## hull has to move before it is worth another try, whatever the reach says.
var no_way: Array=[]
func failed_here(body: String) -> bool:
	if no_way.is_empty() or no_way[0]!=body or no_way[1]!=host.sim.get_instance_id():
		return false
	var at: PackedFloat64Array=host.sim.get_position()
	return Vector2(at[0],at[1]).distance_to(no_way[2])<0.3 and absf(angle_difference(deg_to_rad(heading()),deg_to_rad(no_way[3])))<deg_to_rad(4.0)

func no_way_there(what: String) -> void:
	var at: PackedFloat64Array=host.sim.get_position()
	no_way=[arm_target,host.sim.get_instance_id(),Vector2(at[0],at[1]),heading()]
	furnace_key=[]
	hulk_key=[]
	route.clear()
	state="idle"
	message="The arm cannot reach the %s from here. Move the probe a little: NEXT says where to." % what
	survey_result=message
	refresh()

## The one thing the furnace needs from the arm now, and why it cannot be done yet.
func furnace_order(info: Dictionary) -> Dictionary:
	var load: Dictionary=info.get("load",{})
	var melt: Dictionary=salvage_info().get("melt",{})
	var order:={"job":"furnace_service" if info["built"] else "furnace_build","text":"Build the sun furnace","blocker":""}
	if info["built"]:
		var next:=String(info["next_rock"])
		order["text"]="Load the furnace" if load.is_empty() else "Collect the gas and reload" if not next.is_empty() else "Collect the gas"
	var bot:=tender_info() if info["built"] else {}
	# What one visit can take: a jar that fits nowhere on board must not keep the arm off the hearth.
	var jar:=float(bot.get("jar_collect_kg",bot.get("jar_kg",0.0)))
	var baking: bool=not load.is_empty() and not load["done"]
	if jar>0.0:
		order["text"]="Collect %.1f kg of gas" % jar if jar>=0.95 else "Collect %.0f g of gas" % (1000.0*jar)
	elif (baking or load.is_empty() and not host.terminal.workshop_first) and not bot.is_empty() and not bot["built"] and float(info["rock_on_board_kg"])+1e-9>=float(bot["build_kg"]):
		order["job"]="furnace_tender"
		order["text"]="Build a furnace tender"
	# Metal: cast what there is enough for, pour what has melted, melt what was cut.
	var metal:=metal_order(info,jar>0.0 or not load.is_empty())
	if not metal.is_empty() and order["job"]!="furnace_tender" and jar<=0.0 and (load.is_empty() or metal["job"]=="cast_part" and baking):
		order.merge(metal,true)
	if not optical_online():
		order["blocker"]="Restore the optical feed first."
	elif state not in ["idle","complete","blocked"] or not host.sim.get_outcrop_job().is_empty():
		order["blocker"]="Finish the current arm job first."
	elif host.survival_energy().get("ground_trial_active",false):
		order["blocker"]="Stop the probe first."
	elif not host.sim.get_phase_cycle().is_empty() or not host.sim.get_campaign_crusher_lot().is_empty():
		order["blocker"]="Finish or release the fixture first."
	elif not info["built"] and not String(info["site_blocker"]).is_empty():
		order["blocker"]=String(info["site_blocker"])+"."
	elif not info["built"] and float(info["rock_on_board_kg"])+1e-9<float(info["build_kg"]):
		order["blocker"]="Needs %.0f kg of drilled rock on board (%.1f kg now)." % [float(info["build_kg"]),float(info["rock_on_board_kg"])]
	elif bot.get("state","")=="serving":
		order["blocker"]="The tender is at the hearth. It takes a moment."
	elif order["job"]=="metal_service" and not melt.is_empty() and not melt["done"]:
		order["blocker"]="Still melting: %.0f%% done." % floorf(100.0*float(melt["melted"]))
	elif info["built"] and baking and jar<=0.0 and order["job"] not in ["furnace_tender","cast_part"]:
		order["blocker"]="Still baking: %.0f%% done." % floorf(100.0*float(load["baked"]))
	elif order["job"]=="furnace_service" and load.is_empty() and jar<=0.0 and String(info["next_rock"]).is_empty() and float(bot.get("jar_kg",0.0))>0.0:
		order["blocker"]="No room on board for more gas. It keeps in the jar."
	elif order["job"]=="furnace_service" and load.is_empty() and jar<=0.0 and String(info["next_rock"]).is_empty():
		order["blocker"]="Bring at least 0.5 kg of drilled rock that is not known to be dry."
	elif not furnace_in_reach(info):
		order["blocker"]="The furnace is out of arm reach: %s. Stop with it 2 to 4 m ahead and 1 to 2 m to the hull's left." % host.direction_text(furnace_offset(info)).to_lower() if info["built"] else "The arm cannot reach the spot off the port bow. Turn or move a little."
	else:
		var cost:=float(order["energy_j"] if order.has("energy_j") else bot["build_energy_j"] if order["job"]=="furnace_tender" else info["service_energy_j"] if info["built"] else info["build_energy_j"])
		if host.sim.get_stored_energy_j()<cost+1.0:
			order["blocker"]="Needs %.0f J stored; recharge first." % cost
	return order

func work_furnace() -> bool:
	var wreckage:=hulk_in_reach()
	if not wreckage.is_empty():
		return take_order(salvage_order(wreckage))
	var info:=furnace_info()
	var kiln: Dictionary={} if info.is_empty() else furnace_order(info)
	if not kiln.is_empty() and String(kiln["blocker"]).is_empty() and (info["built"] or not floor_in_reach()):
		return take_order(kiln)
	var rock:=rock_order()
	if not rock.is_empty():
		return take_rock_order(rock)
	return false if kiln.is_empty() else take_order(kiln)

## What F does with the rock the wreck stands beside: line the hull up, grind a
## bit, or drill. Empty when no rock is near enough to be meant.
const ROCK_NEAR_M := 8.0
func rock_order() -> Dictionary:
	if not optical_online() or not on_floor() or jose_engaged or host.probe_moving() or state not in ["idle","complete","blocked"]:
		return {}
	var rock:=floor_rock()
	if rock_offset(rock).length()>ROCK_NEAR_M:
		return {}
	var known: String=CrashSite.rock_name(rock["id"])
	if not floor_in_reach():
		var place:=jose_index(rock["id"])
		if place<0 or not jose_available():
			return {}
		return {"job":"line_up","place":place,"text":"Line up with "+known,"blocker":jose_refusal(jose_places()[place])}
	if host.sim.get_fitted_drill_bit().is_empty():
		var bit:=drill_bit_candidate()
		if not String(bit["lot"]).is_empty():
			return {"job":"bit","text":"Grind a drill bit, then drill "+known,"blocker":""}
		return {"job":"bit","text":"Drill "+known,"blocker":"In reach, but the probe has no drill bit. "+bit_whereabouts()}
	return {"job":"drill","text":"Drill "+known,"blocker":drill_request_blocker()}

## Where the bit went, and what gets this rock drilled.
func bit_whereabouts() -> String:
	var candidate:=drill_bit_candidate()
	var advice: String = "Recovery → Grind drill bit from %s." % Plain.lot(candidate["lot"]) if not String(candidate["lot"]).is_empty() else String(candidate["reason"])
	if not bot_info().is_empty():
		advice += " Alternatively, open Workers and remotely control a mining bot; it can work rocks within its reachable terrain."
	return advice

func take_rock_order(order: Dictionary) -> bool:
	survey_result=""
	if not String(order["blocker"]).is_empty():
		message=order["blocker"]
		survey_result=message
		refresh()
		return false
	match String(order["job"]):
		"line_up":
			select_jose_place(order["place"])
			toggle_jose()
			return false
		"bit":
			start_drill_bit()
		"drill":
			start_outcrop_drill()
	return true

func take_order(order: Dictionary) -> bool:
	survey_result=""
	if not String(order["blocker"]).is_empty():
		message=order["blocker"]
		survey_result=message
		refresh()
		return false
	paused=false
	cut_job=order["job"]
	arm_target=String(order.get("target",FURNACE_ID))
	cast_part=String(order.get("part",""))
	metal_reload=bool(order.get("reload",true))
	arm_job_text=String(order["text"])
	state="cut_deploy"
	if cut_job=="salvage":
		salvage_goal_kg=float(salvage_info()["scrap_kg"])+maxf(float(salvage_info()["pass_kg"]),host.terminal.refit.metal_short())
	message=String(order["text"])+": deploy the port arm, fit the tool and reach over."
	refresh()
	return true

func begin_furnace_job() -> bool:
	var info:=furnace_info()
	var refusal: String
	var started:=false
	match cut_job:
		"furnace_build":
			refusal=info["build_blocker"]
			started=refusal.is_empty() and host.sim.start_furnace_build(0)
			message="Building the furnace: %.0f simulated seconds. Stay put." % float(info["build_seconds"])
		"furnace_tender":
			refusal=tender_info().get("build_blocker","")
			started=refusal.is_empty() and host.sim.start_tender_build(0)
			message="Building the tender: %.0f simulated seconds. Stay put." % float(tender_info()["build_seconds"])
		"salvage":
			var found: Array=salvage_info()["hulks"].filter(func(h): return h["body"]==arm_target)
			refusal=found[0]["blocker"] if not found.is_empty() else "nothing here to cut"
			started=refusal.is_empty() and host.sim.start_salvage(0,found[0]["section"])
			message="Cutting it up: %.0f simulated seconds a pass." % float(salvage_info()["pass_seconds"])
		"metal_service":
			refusal=salvage_info()["service_blocker"]
			started=refusal.is_empty() and host.sim.start_metal_service(0,metal_reload)
			message="Working the hearth: %.0f simulated seconds." % float(info["service_seconds"])
		"cast_part":
			var part:=cast_info(cast_part)
			refusal=part.get("blocker","unknown part")
			started=refusal.is_empty() and host.sim.start_cast(0,cast_part)
			message="Casting: %.0f simulated seconds. Stay put." % float(part.get("seconds",0.0))
		_:
			refusal=info["service_blocker"]
			started=refusal.is_empty() and host.sim.start_furnace_service(0)
			message="Working the hearth: %.0f simulated seconds." % float(info["service_seconds"])
	if not started:
		block("Native %s job refused: " % ("salvage" if cut_job=="salvage" else "furnace")+(refusal if not refusal.is_empty() else "start rejected")+". No energy spent.")
		resume_state="cut_deploy"
		return false
	state="cutting"
	return true

# ---- salvage (docs/SALVAGE_MK1.md)
const HULK_NAMES := {"main-engine":"engine bell","debris-shield":"debris shield","main-tankage":"burst tank"}
const SalvageSteps = preload("res://earned_eye/salvage_steps.gd")
var salvage_steps: VBoxContainer
var salvage_lead_button: Button
var salvage_button: Button
var melt_button: Button
var cast_buttons:={}
const REFIT_PARTS := ["road-wheels","gas-bottle","fan-array"]

func seam_found() -> bool:
	return survey_info().get("found",[]).any(func(rock): return rock["id"]==CrashSite.SEAM["id"])

## The parts for the launch mean nothing before there is ice to launch on.
func part_wanted(id: String) -> bool:
	if id=="flyer":
		return bool(cast_info("fan-array").get("cast",false))
	return id in REFIT_PARTS or seam_found()

## What the launch still lacks, in one line. Empty before the ice is found.
func launch_text() -> String:
	var away:=departure_info()
	if away.is_empty() or not away["valid"] or not seam_found():
		return ""
	var have:=float(away["gas_on_board_kg"])+float(away["gas_at_furnace_kg"])
	var parts: Array=["%.0f of %.0f kg of gas" % [minf(floorf(have),ceilf(float(away["load_kg"]))),ceilf(float(away["load_kg"]))]]
	for id in ["launch-nozzle","launch-tank"]:
		parts.append(String(cast_info(id)["name"]).to_lower()+(" ready" if cast_info(id)["cast"] else " missing"))
	return "LAUNCH: %s." % ", ".join(parts)
var salvage_status: Label
var arm_target:=FURNACE_ID
var cast_part:=""
var metal_reload:=true
var arm_job_text:=""   # what the button said when the arm set out

func salvage_info() -> Dictionary:
	return host.sim.get_salvage(0) if ready_native() and host.sim.has_method("get_salvage") else {}

## A furnace stands, so the wreck's metal can be worked.
func can_melt() -> bool:
	return bool(furnace_info().get("built",false)) and not salvage_info().is_empty()

func hulk_offset(hulk: Dictionary) -> Vector2:
	var pos: PackedFloat64Array=host.sim.get_position()
	return Vector2(float(hulk["center"][0])-pos[0],float(hulk["center"][1])-pos[1])

func nearest_hulk() -> Dictionary:
	var best:={}
	for hulk in salvage_info().get("hulks",[]):
		if float(hulk["left_kg"])>0.0 and (best.is_empty() or hulk_offset(hulk).length()<hulk_offset(best).length()):
			best=hulk
	return best

var hulk_key: Array=[]
var hulk_reached:=false
## The fallen section the arm can work from here, if any.
func hulk_in_reach() -> Dictionary:
	if not optical_online() or not off_spine():
		return {}
	var hulk:=nearest_hulk()
	if hulk.is_empty() or hulk_offset(hulk).length()>=8.0 or host.survival_energy().get("ground_trial_active",false):
		return {}
	var key: Array=[host.sim.get_position(),heading(),host.probe_moving(),host.sim.get_instance_id(),host.sim.get_arm_state(0).get("deployed",false),hulk["body"]]
	if key!=hulk_key:
		hulk_key=key
		hulk_reached=not failed_here(hulk["body"]) and not host.sim.get_tool_work_pose(0,hulk["body"]).is_empty()
	return hulk if hulk_reached else {}

func arm_busy() -> String:
	if state not in ["idle","complete","blocked"] or not host.sim.get_outcrop_job().is_empty():
		return "Finish the current arm job first."
	if not host.sim.get_phase_cycle().is_empty() or not host.sim.get_campaign_crusher_lot().is_empty():
		return "Finish or release the fixture first."
	return ""

func salvage_order(hulk: Dictionary) -> Dictionary:
	var info:=salvage_info()
	var order:={"job":"salvage","text":"Cut up the %s" % HULK_NAMES[hulk["section"]],"target":hulk["body"],"blocker":arm_busy()}
	if String(order["blocker"]).is_empty() and host.sim.get_stored_energy_j()<float(info["pass_energy_j"])+1.0:
		order["blocker"]="Needs %.0f J stored; recharge first." % float(info["pass_energy_j"])
	return order

func cast_info(id: String) -> Dictionary:
	for part in salvage_info().get("parts",[]):
		if part["id"]==id:
			return part
	return {}

## What the furnace can do with metal now, or nothing. Wheels come before the bottle.
func metal_order(info: Dictionary, hearth_taken: bool) -> Dictionary:
	var metal:=salvage_info()
	if metal.is_empty() or not info["built"]:
		return {}
	var melt: Dictionary=metal.get("melt",{})
	# The hop waits for gas: empty the hearth, and put no scrap back in.
	var gas_first: bool=host.terminal.refit.gas_first()
	if gas_first and melt.is_empty():
		return {}
	if not gas_first and (melt.is_empty() or not melt["done"]):
		var part: Dictionary=host.terminal.refit.part_now()
		if part.is_empty():
			# Off the main road F still casts whatever extra there is metal for.
			for id in REFIT_PARTS:
				if part.is_empty() and not cast_info(id)["cast"] and not String(cast_info(id)["blocker"]).begins_with("Build the furnace tender"):
					part=cast_info(id)
		if not part.is_empty():
			if float(metal["metal_kg"])+1e-9>=float(part["metal_kg"]) and not String(part["blocker"]).begins_with("Build"):
				return cast_order(part)
	if not melt.is_empty() or (not hearth_taken and float(metal["scrap_kg"])+1e-9>=float(metal["min_melt_kg"])):
		# Scrap nobody needs stays on board: in the hearth it would keep the ice out.
		var covered: bool=host.terminal.refit.metal_covered()
		if melt.is_empty() and covered:
			return {}
		var more:=not gas_first and not covered and float(metal["scrap_kg"])+1e-9>=float(metal["min_melt_kg"])
		return {"job":"metal_service","reload":more or melt.is_empty(),"text":"Melt the scrap" if melt.is_empty() else "Pour the metal and reload" if more else "Pour the metal","energy_j":info["service_energy_j"]}
	return {}

func cast_order(part: Dictionary) -> Dictionary:
	return {"job":"cast_part","part":part["id"],"text":"Cast "+String(part["name"]).to_lower(),"energy_j":part["energy_j"]}

## The panel's own buttons: this job and no other.
func metal_blocker(order: Dictionary, native: String) -> String:
	var info:=furnace_info()
	var busy:=arm_busy()
	if not busy.is_empty():
		return busy
	if info.is_empty() or not info["built"]:
		return "Build the sun furnace first."
	if host.survival_energy().get("ground_trial_active",false):
		return "Stop the probe first."
	# Native also asks for the arm to be there already; the route takes it there.
	if native.begins_with("Deploy") or native.begins_with("Fit the") or native.begins_with("Move the tool"):
		native=""
	if not native.is_empty():
		return native+"."
	if not furnace_in_reach(info):
		return "The furnace is out of arm reach: %s." % host.direction_text(furnace_offset(info)).to_lower()
	return "" if host.sim.get_stored_energy_j()>=float(order["energy_j"])+1.0 else "Needs %.0f J stored; recharge first." % float(order["energy_j"])

func work_metal(job: String, id: String="") -> bool:
	var info:=furnace_info()
	var metal:=salvage_info()
	if info.is_empty() or metal.is_empty():
		return false
	var order: Dictionary=cast_order(cast_info(id)) if job=="cast_part" else {"job":job,"text":melt_button.text,"energy_j":info["service_energy_j"]}
	order["blocker"]=metal_blocker(order,cast_info(id)["blocker"] if job=="cast_part" else metal["service_blocker"])
	return take_order(order)

func work_salvage() -> bool:
	var hulk:=hulk_in_reach()
	return false if hulk.is_empty() else take_order(salvage_order(hulk))

func hulk_tag(hulk: Dictionary) -> String:
	return "%.0f kg of metal" % float(hulk["left_kg"]) if float(hulk["left_kg"])>0.0 else "stripped"

func refresh_salvage() -> void:
	if salvage_button==null:
		return
	var info:=salvage_info()
	var hulks: Array=info.get("hulks",[])
	var plan:=SalvageSteps.read(self)
	salvage_steps.present(plan)
	salvage_lead_button.visible=not plan.is_empty() and not host.terminal.refit.wheels_first() and not cast_info("road-wheels").get("cast",false)
	var shown: bool=optical_online() and not hulks.is_empty()
	salvage_button.visible=shown
	melt_button.visible=shown
	for id in cast_buttons:
		cast_buttons[id].visible=shown and part_wanted(id) and not cast_info(id)["cast"]
	if not shown:
		salvage_status.text=""
		return
	var near:=hulk_in_reach()
	var next:=nearest_hulk()
	var order:=salvage_order(near) if not near.is_empty() else {"text":"Cut up the wreckage","blocker":"Nothing left to cut." if next.is_empty() else "The %s is out of arm reach: %s. Stop with it 2 to 4 m ahead and 1 to 2 m to the hull's left." % [HULK_NAMES[next["section"]],host.direction_text(hulk_offset(next)).to_lower()]}
	salvage_button.text=order["text"]
	salvage_button.tooltip_text=order["blocker"]
	salvage_button.disabled=not String(order["blocker"]).is_empty()
	var kiln:=furnace_info()
	var melt: Dictionary=info.get("melt",{})
	melt_button.text="Melt the scrap" if melt.is_empty() else "Pour the metal"
	melt_button.tooltip_text=metal_blocker({"energy_j":kiln["service_energy_j"]},info["service_blocker"])
	melt_button.disabled=not melt_button.tooltip_text.is_empty()
	for id in cast_buttons:
		var part:=cast_info(id)
		cast_buttons[id].text="Cast %s (%.0f kg)" % [String(part["name"]).to_lower(),float(part["metal_kg"])]
		cast_buttons[id].tooltip_text=metal_blocker(part,part["blocker"])
		cast_buttons[id].disabled=not cast_buttons[id].tooltip_text.is_empty()
	var text:="On board: %.1f kg of scrap, %.1f kg of metal." % [float(info["scrap_kg"]),float(info["metal_kg"])]
	for hulk in hulks:
		text+="\n%s: %s, %s." % [String(HULK_NAMES[hulk["section"]]).capitalize(),hulk_tag(hulk),host.direction_text(hulk_offset(hulk)).to_lower()]
	if not melt.is_empty():
		text+="\n%.1f kg in the hearth: %s." % [float(melt["kg"]),"melted, ready to pour" if melt["done"] else "%.0f%% melted, about %s to go" % [floorf(100.0*float(melt["melted"])),minutes(float(melt["seconds_left"]))]]
	text+="\nRoad wheels take the drive from 0.75 to %.1f m/s. The gas bottle lets the furnace tender store 10 kg of gas instead of 4. The fan array unfolds over the hull and adds up to %.0f W." % [float(info["wheels_mps"]),float(info.get("fan_w",0.0))]
	if seam_found():
		text+="\nEach row of mirrors puts more sunlight on the hearth: %.0f m² now. The sled lets the tender haul 9 kg a trip and cuts wreckage 12 kg at a time. The launch nozzle and the launch tank are for leaving this world." % float(kiln["area_m2"])
		text+="\n"+launch_text()
	salvage_status.text=text

# ---- furnace tender (docs/FURNACE_TENDER_MK1.md)
var tender_button: Button
var tender_rock_button: Button
var tender_status: Label
var tender_choice:=""

func tender_info() -> Dictionary:
	return host.sim.get_tender(0) if ready_native() and host.sim.has_method("get_tender") else {}

## The rock it would work: the player's pick, else the ice seam, else its last one, else what is baking now, else the nearest.
func tender_target(info: Dictionary, rocks: Array) -> String:
	for id in [tender_choice,CrashSite.SEAM["id"],String(info.get("rock","")),String(furnace_info().get("load",{}).get("outcrop",""))]:
		if id in rocks:
			return id
	return rocks[0] if not rocks.is_empty() else ""

func next_tender_rock() -> void:
	var rocks: Array=host.sim.get_tender_rocks()
	if rocks.size()>1:
		tender_choice=rocks[(rocks.find(tender_target(tender_info(),rocks))+1)%rocks.size()]
	refresh()

## Visible recovery advice when the native candidate list is empty.
func tender_no_crag_advice(info: Dictionary) -> String:
	return "No eligible crag. Survey a crag within %.0f m of the furnace, on this side of the rift, over open ground. Then return to Recovery and send the tender. You can also load the furnace manually with drilled rock not known to be dry." % float(info["range_m"])

func order_tender() -> void:
	var info:=tender_info()
	if not bool(info.get("built",false)):
		return
	if info["working"]:
		host.sim.recall_tender()
		message="Tender called home. It brings back whatever it is carrying."
	else:
		var rock:=tender_target(info,host.sim.get_tender_rocks())
		if rock.is_empty():
			message=tender_no_crag_advice(info)
		elif host.sim.send_tender(rock):
			message="The tender works %s now. It feeds the furnace while you explore." % CrashSite.rock_name(rock)
		else:
			message="Tender could not start work on %s. Recheck the available crags in Recovery and retry; collect any ready gas at the furnace." % CrashSite.rock_name(rock)
	refresh()

func refresh_tender() -> void:
	var info:=tender_info() if furnace_button.visible else {}
	var built:=bool(info.get("built",false))
	tender_button.visible=built
	var rocks: Array=host.sim.get_tender_rocks() if built and not bool(info["working"]) else []
	tender_rock_button.visible=rocks.size()>1
	if info.is_empty():
		tender_status.text=""
		return
	if not built:
		tender_status.text="FURNACE TENDER: a small crawler that does the fetching. It chisels rock from one crag, loads the hearth and stores up to %.0f kg of gas for you to collect, all from its own solar panel. Once the furnace is baking, bring %.0f kg of drilled rock and press F: %.0f J and %.0f simulated s." % [float(info["jar_max_kg"]),float(info["build_kg"]),float(info["build_energy_j"]),float(info["build_seconds"])]
		return
	var working:=bool(info["working"])
	var rock:=tender_target(info,rocks) if not working else String(info["rock"])
	tender_button.text="Call the tender home" if working else "Send the tender to %s" % CrashSite.rock_name(rock) if not rock.is_empty() else "No crag for the tender"
	tender_button.disabled=not working and rock.is_empty()
	tender_button.tooltip_text=tender_no_crag_advice(info) if tender_button.disabled else ""
	tender_rock_button.text="Choose another crag (%d in range)" % rocks.size()
	var text:="FURNACE TENDER: %s" % info["status"]
	text+="\nBattery %.1f of %.0f kJ, carrying %.1f of %.0f kg." % [float(info["battery_j"])/1000.0,float(info["battery_max_j"])/1000.0,float(info["cargo_kg"]),float(info["cargo_max_kg"])]
	text+=" Gas in the jar: %.2f of %.0f kg." % [float(info["jar_kg"]),float(info["jar_max_kg"])]
	if working:
		text+=" It works %s, %.0f m away." % [CrashSite.rock_name(rock),float(info["route_m"])]
	elif tender_button.disabled:
		text+="\n"+tender_button.tooltip_text
	tender_status.text=text

static func minutes(seconds: float) -> String:
	return "under a minute" if seconds<60.0 else "%.0f min" % ceilf(seconds/60.0)

## Short form for its mark in the feed.
func furnace_tag(info: Dictionary) -> String:
	var load: Dictionary=info.get("load",{})
	var melt: Dictionary=salvage_info().get("melt",{})
	if not melt.is_empty():
		return "metal ready" if melt["done"] else "melting %.0f%%" % floorf(100.0*float(melt["melted"]))
	var jar:=float(tender_info().get("jar_kg",0.0))
	if jar>0.0:
		return "%.1f kg of gas ready" % jar if jar>=0.95 else "%.0f g of gas ready" % (1000.0*jar)
	return "empty" if load.is_empty() else "gas ready" if load["done"] else "baking %.0f%%" % floorf(100.0*float(load["baked"]))

func refresh_furnace() -> void:
	if furnace_button==null:
		return
	var info:=furnace_info()
	furnace_button.visible=not info.is_empty() and optical_online() and (info["built"] or off_spine() or float(info["rock_on_board_kg"])>0.0)
	if not furnace_button.visible:
		furnace_status.text=""
		refresh_tender()
		return
	var order:=furnace_order(info)
	var refusal:=String(order["blocker"])
	furnace_button.text=order["text"]
	furnace_button.disabled=not refusal.is_empty()
	furnace_button.tooltip_text=refusal
	if not info["built"]:
		furnace_status.text="SUN FURNACE: a stone hearth under %.0f m² of the wreck's own foil. It bakes gas out of rock with sunlight instead of your battery, and keeps going while you drive away. Takes %.0f kg of drilled rock, %.0f J and %.0f simulated s, on level ground of your choosing. There is foil for one, so put it near rock with gas in it." % [float(info["dish_m2"]),float(info["build_kg"]),float(info["build_energy_j"]),float(info["build_seconds"])]
	else:
		var load: Dictionary=info.get("load",{})
		var text:="SUN FURNACE: %s. " % ("in arm reach" if furnace_in_reach(info) else host.direction_text(furnace_offset(info)).to_lower())
		if salvage_info().has("melt"):
			text+="Metal from the wreck is in the hearth. "
		elif load.is_empty():
			text+="Empty. It takes up to %.0f kg of drilled rock at a time." % float(info["max_load_kg"])
		elif load["done"]:
			text+="%.1f kg from %s is baked. Collect the gas." % [float(load["rock_kg"]),CrashSite.rock_name(load["outcrop"])]
		else:
			text+="%.1f kg from %s, %.0f%% baked, about %s to go. Sunlight on the rock now: %.0f W." % [float(load["rock_kg"]),CrashSite.rock_name(load["outcrop"]),floorf(100.0*float(load["baked"])),minutes(float(load["seconds_left"])),float(info["heat_w"])]
		if float(load.get("gas_kg",-1.0))>0.0:
			text+=" It holds %.0f g of gas." % (1000.0*float(load["gas_kg"]))
		if int(info["loads_done"])>0:
			text+="\n%.2f kg of gas so far from %.1f kg of rock." % [float(info["gas_made_kg"]),float(info["rock_baked_kg"])]
		furnace_status.text=text
	if not refusal.is_empty():
		furnace_status.text+="\n"+refusal
	refresh_tender()

func advance_survey() -> void:
	if not light_rock.is_empty() and light_progress()<0.0:
		message=host.sim.get_last_outcrop_result() if ready_native() else INITIAL_MESSAGE
		survey_result=CrashSite.rock_name(light_rock["id"]).capitalize()+". "+message
		light_rock={}
		refresh()
		return
	if not light_rock.is_empty():
		return
	if surveying and survey_progress()<0.0:
		surveying=false
		message=host.sim.get_last_outcrop_result() if ready_native() else INITIAL_MESSAGE
		survey_result=message
		lookout=Vector2.INF
		if message.contains("nothing new"):
			empty_surveys.append(here())
		refresh()

## Places on this side of the rift that, between them, see the whole basin floor
## with the first eye. They are laid out evenly and say nothing about the rocks.
const LOOKOUTS := [Vector2(14.0,10.0),Vector2(13.0,21.0),Vector2(2.0,22.0),Vector2(-7.0,15.0),Vector2(-9.0,27.0),Vector2(3.0,33.0),Vector2(17.0,35.0),Vector2(-8.0,36.0)]
## Where a survey found nothing since the game was opened.
var empty_surveys: Array[Vector2]=[]
## The place the probe is on its way to for the next survey; INF for none.
var lookout:=Vector2.INF
const LOOKOUT_NEAR_M := 2.0

func here() -> Vector2:
	var at: PackedFloat64Array=host.sim.get_position()
	return Vector2(at[0],at[1])

## The nearest place still worth a survey while this one has been searched; INF when
## the player may as well survey here.
func next_lookout() -> Vector2:
	var reach: float=0.6*minf(float(survey_info().get("range_m",8.0)),15.0)
	var searched:=func(spot: Vector2) -> bool: return empty_surveys.any(func(done): return done.distance_to(spot)<reach)
	# Once named it stays marked until the probe is there or has surveyed elsewhere.
	if lookout.is_finite() and not searched.call(lookout):
		return Vector2.INF if here().distance_to(lookout)<LOOKOUT_NEAR_M else lookout
	lookout=Vector2.INF
	if not searched.call(here()):
		return Vector2.INF
	var best:=Vector2.INF
	for spot in LOOKOUTS:
		if not searched.call(spot) and here().distance_to(spot)<here().distance_to(best):
			best=spot
	lookout=best
	return best

static func navigation_ids() -> Array:
	return CrashSite.floor_rocks().map(func(rock): return rock["id"])

func accepts_navigation(candidate: Object,id: String) -> bool:
	return id.is_empty() or not SurveyNavigation.registered(candidate,navigation_ids(),id).is_empty()

func navigation_hint() -> String:
	if navigation == null or not optical_online():
		return ""
	var target:=SurveyNavigation.registered(host.sim,navigation_ids(),navigation.selected_id)
	var pos: PackedFloat64Array=host.sim.get_position()
	var power: Dictionary=host.survival_energy()
	var in_reach: bool=not target.is_empty() and on_floor() and bool(power.get("on_level_ground",false)) and not power.get("ground_trial_active",false) and floor_rock()["id"]==target["id"] and floor_in_reach()
	return SurveyNavigation.hint(target,Vector2(pos[0],pos[1]),heading(),off_spine(),bool(power.get("on_level_ground",false)),in_reach)

func refresh_navigation() -> void:
	if navigation == null:
		return
	var sim: Object=host.sim if ready_native() else null
	var pos: PackedFloat64Array=sim.get_position() if sim != null else PackedFloat64Array([0,0,0])
	var power: Dictionary=host.survival_energy() if sim != null else {}
	navigation.present(sim,navigation_ids(),optical_online(),Vector2(pos[0],pos[1]),heading() if sim != null else 0.0,bool(power.get("off_spine",false)),bool(power.get("on_level_ground",false)))
	if navigation_report != null:
		navigation_report.text=SurveyEvidence.report(sim,navigation.ids,navigation.selected_id) if navigation.visible else ""
		navigation_report.visible=not navigation_report.text.is_empty()

func refresh_survey() -> void:
	if survey_button==null:
		return
	var info:=survey_info()
	survey_button.visible=not info.is_empty() and optical_online()
	refresh_navigation()
	refresh_light()
	refresh_furnace()
	refresh_salvage()
	if not survey_button.visible:
		survey_status.text=""
		return
	var refusal:=survey_blocker()
	survey_button.text="Survey the basin (%.0f J, %.0f s)" % [float(info["energy_j"]),float(info["seconds"])]
	survey_button.disabled=not refusal.is_empty()
	survey_button.tooltip_text=refusal if not refusal.is_empty() else "Turns the eye through a full circle and picks out rock worth driving to."
	var text:="BASIN SURVEY: this eye can tell rock from ground out to %.0f m. A sharper eye sees farther." % float(info["range_m"])
	var progress:=survey_progress()
	if progress>=0.0:
		text+="\nTurning the eye: %.0f%% of the circle done." % (100.0*progress)
	for site in info["found"]:
		var rock:={"native":Array(site["position"])}
		text+="\n%s: %s from here. It looks %s." % [CrashSite.rock_name(site["id"]).capitalize(),host.direction_text(rock_offset(rock)).to_lower(),site["appearance"]]
	for rock in readable_rocks():
		var reading: Dictionary=rock_light(rock["id"]).get("reading",{})
		if not reading.is_empty():
			text+="\n%s by its light: gas %.1f%% ± %.1f, clear %.0f%% ± %.0f. In short: %s." % [CrashSite.rock_name(rock["id"]).capitalize(),100.0*float(reading["gas"]),100.0*float(reading["gas_error"]),100.0*float(reading["clear"]),100.0*float(reading["clear_error"]),reading["words"]]
	survey_status.text=text

## Why a cut cannot be requested from here. The native blocker still decides
## at the face; this only covers what is knowable before the arm moves.
const OUTCROP_EMPTY := "The outcrop is worked down for today. More rock comes loose at daybreak."
func outcrop_blocker() -> String:
	if not optical_online():
		return "Restore the optical feed first."
	var info: Dictionary=outcrop_info()
	if info.is_empty():
		return "No registered outcrop in this world."
	if state not in ["idle","complete","blocked"]:
		return "Finish the current arm route first."
	if bool(info.get("cutting",false)) or bool(info.get("drilling",false)) or not host.sim.get_outcrop_job().is_empty():
		return "A cut, drill or bit job is already running."
	if float(info.get("remaining_kg",0.0))+1e-9<float(info.get("chip_kg",0.1)):
		return OUTCROP_EMPTY
	if not String(info.get("loose_chip","")).is_empty():
		return "Pick up the loose cut sample first."
	var pos: PackedFloat64Array=host.sim.get_position()
	var vel: PackedFloat64Array=host.sim.get_velocity()
	var at_d:=at_destination()
	var on_basin:=off_spine()
	if on_basin:
		var why:=floor_blocker()
		if not why.is_empty():
			return why
	elif not squared_up():
		return SQUARE_UP_FIRST % absf(heading())
	elif (absf(pos[0])>0.025 and not at_d) or absf(pos[1])>0.005 or absf(pos[2])>0.005 or absf(vel[0])+absf(vel[1])+absf(vel[2])>=0.000001 or host.survival_energy().get("ground_trial_active",false):
		return "Return to the crash site (X=0.000 m) and stop; the outcrop is only in reach there." if host.sim.get_outcrop(CrashSite.DEST["id"]).is_empty() else "Stop at the crash site (X=0.000 m, outcrop A) or land at outcrop D (X=%.3f m); an outcrop is only in reach there." % float(CrashSite.DEST["hop_x"])
	if not host.sim.get_phase_cycle().is_empty() or not host.sim.get_campaign_crusher_lot().is_empty():
		return "Finish or release the fixture first."
	if on_basin:
		return NO_CUT_ON_FLOOR
	if at_d:
		return NO_CUT_AT_DEST
	if host.sim.get_stored_energy_j()<float(info.get("cut_energy_j",600.0))+1.0:
		return "Needs %.0f J stored; recharge first." % float(info.get("cut_energy_j",600.0))
	return ""

func start_outcrop_cut() -> void:
	var refusal:=outcrop_blocker()
	if not refusal.is_empty():
		message=refusal
		refresh()
		return
	paused=false
	cut_job="cut"
	state="cut_deploy"
	message="Outcrop cut requested: deploy the port arm, fit the processing tool and move it to the face."
	refresh()

func stop_outcrop_cut() -> void:
	if state not in CUT_STATES and host.sim.get_outcrop_job().get("kind","")=="bit" and host.sim.cancel_outcrop_cut():
		message=host.sim.get_last_outcrop_result()
	elif state=="cutting" and host.sim.cancel_outcrop_cut():
		state="idle"
		message=host.sim.get_last_outcrop_result()
	elif state in ["cut_deploy","cut_approach"]:
		state="idle"
		route.clear()
		message="Cut route stopped before cutting; no energy was prepaid."
	refresh()

# Returns true when it handled this frame of a cut route.
func advance_cut(arm: Dictionary) -> bool:
	if state=="cut_deploy":
		if arm.get("deploying",false) or arm.get("stowing",false):
			return true
		if not arm.get("deployed",false):
			if not host.sim.toggle_arm(0):
				block("Native arm deployment refused.")
				resume_state="cut_deploy"
			return true
		if not arm.get("tool_attached",false):
			if not host.sim.attach_tool(0):
				block("Native tool attachment refused.")
				resume_state="cut_deploy"
			return true
		var angles: Array=[] if cut_job in FURNACE_JOBS else CrashSite.FAB["angles"] if cut_job in FAB_JOBS else CrashSite.STATION["angles"] if cut_job in STATION_JOBS else CrashSite.CACHE["angles"] if cut_job in CACHE_JOBS else work_outcrop().get("cut_angles",work_outcrop().get("angles",[]))
		if angles.is_empty():
			# The basin floor has no authored pose: the native arm finds one from here.
			angles=Array(host.sim.get_tool_work_pose(0,arm_target if cut_job in FURNACE_JOBS else work_outcrop()["id"]).get("angles",PackedFloat64Array()))
			if angles.is_empty() and cut_job in FURNACE_JOBS:
				no_way_there("wreckage" if cut_job=="salvage" else "furnace")
				return true
			if angles.is_empty():
				block("The arm cannot reach the %s from here. Stow it, move the probe and try again." % "outcrop face")
				resume_state="cut_deploy"
				return true
		var site: String="wreckage." if cut_job=="salvage" else "furnace site." if cut_job in FURNACE_JOBS else "fabricator site." if cut_job in FAB_JOBS else "research station." if cut_job in STATION_JOBS else "cache site." if cut_job in CACHE_JOBS else "outcrop face."
		var path: Dictionary=host.sim.plan_arm_path(0,angles[0],angles[1],angles[2])
		if not path.get("ok",false) and cut_job in FURNACE_JOBS:
			no_way_there("wreckage" if cut_job=="salvage" else "furnace")
			return true
		if not path.get("ok",false):
			block("Native planner found no clear path to the "+site)
			resume_state="cut_deploy"
			return true
		state="cut_approach"
		route=path.get("waypoints",[])
		index=0
		commanded=false
		message="Moving the processing tool to the "+site
		return true
	if state=="cutting":
		var info: Dictionary=outcrop_info()
		var running: String=String(host.sim.get_outcrop_job().get("kind",""))
		if bool(info.get("cutting",false)) or bool(info.get("drilling",false)) or running in CACHE_JOBS or running in STATION_JOBS or running in FAB_JOBS or running in FURNACE_JOBS.values():
			return true
		var result: String=host.sim.get_last_outcrop_result()
		# One press cuts all the metal the next parts need, like the drill.
		if cut_job=="salvage" and result.begins_with("Cut ") and not result.begins_with("Cut stopped") and salvage_left_kg()>1e-6:
			if not rested():
				result+=" The battery is down to a quarter: recharge, then cut again."
			elif salvage_info()["hulks"].any(func(h): return h["body"]==arm_target and String(h["blocker"]).is_empty()):
				if begin_furnace_job():
					message=result+" The next cut has started by itself."
				return true
		if cut_job in FAB_JOBS or cut_job in FURNACE_JOBS:
			state="idle"
			message=result
			if cut_job=="furnace_tender" and bool(tender_info().get("built",false)):
				order_tender()
				if bool(tender_info()["working"]):
					message="Furnace tender built. "+message
			elif cut_job in ["cast_part","metal_service"] and not host.terminal.workshop_first:
				# One press casts everything there is metal for, and puts the next scrap in.
				var next:=furnace_order(furnace_info())
				if next["job"] in ["cast_part","metal_service"] and String(next["blocker"]).is_empty() and not host.terminal.low_for_arm_job():
					take_order(next)
					message=result+" "+String(next["text"])+" follows by itself."
					return true
			refresh()
			return true
		if cut_job in STATION_JOBS:
			state="idle"
			message=result
			if cut_job=="portion" and result.begins_with("Test portion"):
				# Select the new portion so Acquire picks it up from the bench.
				var all:=sources()
				for i in range(all.size()):
					if all[i]["id"]==String(station_info().get("loose_portion","")):
						selected=i
						message=result+" Select Acquire local specimen to pick it up from the bench and bank it for Research."
				# The same physical route as Acquire: the arm fetches it from the
				# bench and delivers it through the intake, which writes the receipt.
				if bank_portion!=null and bank_portion.button_pressed and acquisition_allowed() and target()==String(station_info().get("loose_portion","")):
					start_or_retry()
					message=result+" Banking it now: the arm fetches it from the bench."
					return true
			refresh()
			return true
		if cut_job in CACHE_JOBS:
			if host.sim.get_outcrop_job().is_empty() and cut_job=="store" and result.begins_with("Stored") and host.sim.get_cache_transfer_blocker(0,CrashSite.CACHE["id"],true).is_empty():
				begin_cache_job()
				message=result+" Next load started."
				return true
			state="idle"
			message=result
			refresh()
			return true
		if cut_job=="drill":
			# Keep drilling: the next pass starts only if the native gate allows it now.
			if keep_drilling.button_pressed and result.begins_with("Drill pass complete"):
				var drilled:=float(info.get("drilled_kg",0.0))-drill_from_kg
				var short: bool=drilled+1e-6<drill_goal_kg
				var charged: bool=not short or rested()
				if short and charged and host.sim.get_drill_blocker(0,work_outcrop()["id"]).is_empty():
					begin_drill_pass()
					message="Drilled %.1f of %.1f kg. The next pass has started by itself."%[drilled,drill_goal_kg]
					return true
				result+=" Drilled %.1f of %.1f kg."%[drilled,drill_goal_kg]
				if short and not charged:
					result+=" The battery is down to a quarter: recharge, then press Drill again."
			state="idle"
			message=result
			refresh()
			return true
		var chip: String=String(info.get("loose_chip",""))
		state="idle"
		if chip.is_empty():
			message=result
		else:
			var all:=sources()
			for i in all.size():
				if all[i]["id"]==chip:
					selected=i
			message=result+" Select Acquire local specimen to pick it up and bank it for Research."
		refresh()
		return true
	return false

## Common reasons first; the native drill gate decides at the face.
func drill_request_blocker() -> String:
	var refusal:=outcrop_blocker()
	if refusal==OUTCROP_EMPTY and float(outcrop_info().get("remaining_kg",0.0))>1e-9:
		refusal=""
	if refusal=="Pick up the loose cut sample first." or refusal in [NO_CUT_AT_DEST,NO_CUT_ON_FLOOR]:
		refusal=""
	if not refusal.is_empty() and not refusal.begins_with("Needs "):
		return refusal
	if host.sim.get_fitted_drill_bit().is_empty():
		return "Grind a drill bit first. "+bit_whereabouts()
	if host.sim.get_stored_energy_j()<float(outcrop_info().get("drill_energy_j",1500.0))+1.0:
		return "Needs %.0f J stored; recharge first." % float(outcrop_info().get("drill_energy_j",1500.0))
	return ""

## Metal still wanted from the wreckage by this press of the button.
var salvage_goal_kg := 0.0
func salvage_left_kg() -> float:
	return salvage_goal_kg-float(salvage_info().get("scrap_kg",0.0))

func salvage_progress() -> String:
	if state!="cutting" or cut_job!="salvage" or salvage_left_kg()<=1e-6:
		return ""
	return "Cutting up the wreckage: %.0f kg still to go. The arm carries on by itself."%ceilf(salvage_left_kg())

## A long job sleeps through a flat battery by itself, in the sun, and goes on afterwards.
func rested() -> bool:
	if host.sim.get_stored_energy_j()>=DRILL_FLOOR*host.sim.get_energy_capacity_j():
		return true
	var doing:=state
	state="idle"
	host.terminal.power_screen.sleep_to_target()
	state=doing
	return host.sim.get_stored_energy_j()>=DRILL_FLOOR*host.sim.get_energy_capacity_j()

## The share of a full battery at which drilling stops by itself.
const DRILL_FLOOR := 0.25
var drill_goal_kg := 0.0
var drill_from_kg := 0.0

## How much rock is wanted now and what for. An outcrop holds 40 kg, but nobody
## has to drill it out: a building needs a few kilograms, and then a bot digs.
func drill_need() -> Dictionary:
	if on_floor() or at_destination():
		return {"kg":2.5,"why":"a load to take home"}
	var stored:=float(cache_info().get("stored_kg",0.0))
	var held:=bulk_in_probe_kg()
	# On the short road to orbit the first building is the furnace, with its crawler.
	var kiln:=furnace_info()
	if cache_info().is_empty() and not kiln.is_empty() and not kiln["built"] and host.terminal!=null and not host.terminal.workshop_first:
		var total:=float(kiln["build_kg"])+float(tender_info().get("build_kg",3.0))+0.5
		return {"kg":maxf(0.5,total-held),"why":"the sun furnace and its crawler","total":total,"enough":total-held<=1e-6}
	for need in [[cache_info().is_empty(),FixIt.BUILD["cache"]["kg"],0.0,"the storage cache"],[station_info().is_empty(),FixIt.BUILD["station"]["kg"],stored,"the research station"],[bot_info().is_empty(),FixIt.BUILD["miner"]["kg"],stored,"the mining bot"]]:
		if need[0]:
			var short: float=float(need[1])-float(need[2])-held
			return {"kg":maxf(0.5,short),"why":need[3],"total":need[1],"enough":short<=1e-6}
	return {"kg":2.0,"why":"the cache"}

## What the arm is busy with, for the card. Empty for a plain pick-up.
func arm_job_now() -> String:
	for line in [drill_progress(),salvage_progress()]:
		if not line.is_empty():
			return line
	if not cut_job in FURNACE_JOBS or not state in ["cut_deploy","cut_approach","cutting"] or arm_job_text.is_empty():
		return ""
	if state!="cutting":
		return arm_job_text+": the arm is reaching over."
	return "%s: %.0f s of arm work to go, and it carries on by itself."%[arm_job_text,ceilf(float(host.sim.get_outcrop_job().get("remaining_s",0.0)))]

## How far the running drill job has come, for the card.
func drill_progress() -> String:
	if state!="cutting" or cut_job!="drill" or not keep_drilling.button_pressed:
		return ""
	return "Drilled %.1f of %.1f kg. The drill carries on by itself. Hold E to lean on it: quicker, and up to twice the rock a pass."%[maxf(0.0,float(outcrop_info().get("drilled_kg",0.0))-drill_from_kg),drill_goal_kg]

func drill_passes(kg: float) -> int:
	return ceili(kg/maxf(0.01,float(outcrop_info().get("drill_pass_kg",0.5)))-1e-6)

func start_outcrop_drill() -> void:
	var refusal:=drill_request_blocker()
	if not refusal.is_empty():
		message=refusal
		refresh()
		return
	paused=false
	cut_job="drill"
	state="cut_deploy"
	drill_goal_kg=float(drill_need()["kg"])
	drill_from_kg=float(outcrop_info().get("drilled_kg",0.0))
	message="Drilling requested: deploy the port arm, fit the drill-tipped tool and move it to the face."
	refresh()

func begin_drill_pass() -> bool:
	var outcrop_id: String=work_outcrop()["id"]
	var refusal: String=host.sim.get_drill_blocker(0,outcrop_id)
	if not refusal.is_empty() or not host.sim.start_drill_pass(0,outcrop_id):
		block("Native drill refused: "+(refusal if not refusal.is_empty() else "start rejected")+". No energy spent.")
		resume_state="cut_deploy"
		return false
	state="cutting"
	var info:=outcrop_info()
	message="Drilling: prepaid %.0f J; the bit must stay on the face for %.0f simulated seconds." % [float(info.get("drill_energy_j",0.0)),float(info.get("drill_seconds",0.0))]
	return true

## The first banked lot the native gate accepts for a bit, else the best reason.
func drill_bit_candidate() -> Dictionary:
	var reason:="Bank a sample and crush-test it first."
	if not ready_native() or not host.sim.has_method("get_research_knowledge"):
		return {"lot":"","reason":reason}
	var records: Array=host.sim.get_research_knowledge()
	var soft:=""
	for record in records:
		var lot:=String(record.get("lot",""))
		if lot.is_empty():
			continue
		var why: String=host.sim.get_drill_bit_blocker(lot)
		if why.is_empty() and float(record.get("no_fracture_at_n",0.0))>=750.0:
			return {"lot":lot,"reason":""}
		if why.is_empty():
			soft=lot
			why="It stood 250 N. Rock that stands 750 N makes a bit that cuts twice as fast, so test for that first."
		if why!="Choose a banked lot":
			reason=why
	if not soft.is_empty() and not hard_rock_possible():
		return {"lot":soft,"reason":"","soft":true}
	if reason!="A drill bit is already fitted" and reason!="A cut, drill or bit job is already running":
		var how:=bit_help(records)
		if not how.is_empty():
			reason=how
	return {"lot":"","reason":reason}

## Rocks with a sample that stood 750 N, of the kind the bench can cut another piece from.
func proven_hard_rocks(records: Array) -> Array:
	var out: Array=[]
	for record in records:
		var rock:=Planner.rock_of(String(record.get("lot","")))
		if rock.begins_with("crash-") and float(record.get("no_fracture_at_n",0.0))>=750.0 and not rock in out:
			out.append(rock)
	return out

## No sample can become a bit right now: what to do about it, or "" when no rock is known to be hard.
func bit_help(records: Array) -> String:
	var seated: String=host.sim.get_campaign_crusher_lot()
	if records.any(func(r): return r["lot"]==seated and float(r.get("no_fracture_at_n",0.0))>=750.0):
		return "The hard sample is still in the fixture. Take it out first: Research, Release."
	var hard:=proven_hard_rocks(records)
	if hard.is_empty():
		return ""
	var stocked: Array=hard.filter(func(rock): return portion_rocks().has(rock))
	if stocked.is_empty():
		var help: String = "Send the mining bot for some." if not bot_info().is_empty() else "Recover a loose specimen with the arm, or cut a reachable outcrop sample without a drill."
		return "Every hard sample is used up. A bit needs a new piece of %s, and the cache has none. %s" % [rock_label(hard[0]),help]
	return "Every hard sample is used up. Make a new piece of %s: Prepare test portion, under Research station. Then in Research look at it and press it at 250 N and 750 N." % rock_label(stocked[0])

## Whether a specimen in storage or lying about may still stand 750 N.
func hard_rock_possible() -> bool:
	var records: Array=host.terminal.latest_snapshot.get("campaign_research",[]) if host.terminal!=null else []
	return Planner.hard_lot_in(records) or not Planner.hard_rock_steps(records).is_empty() or loose_hard_rock(records)>=0

## The first loose specimen big enough for a bit that is not known to be soft.
func loose_hard_rock(records: Array) -> int:
	var all: Array=sources()
	for i in all.size():
		if float(all[i]["mass"])>=0.05-1e-9 and host.sim.get_body_center(all[i]["id"]).size()==3 and not Planner.known_soft({"lot":all[i]["lot"]},records):
			return i
	return -1

func start_drill_bit() -> void:
	var c:=drill_bit_candidate()
	if String(c["lot"]).is_empty():
		message="Drill bit unavailable: "+String(c["reason"])
	elif host.sim.start_drill_bit(c["lot"]):
		message="Grinding a drill bit from %s: prepaid %.0f J, %.0f simulated seconds. The whole lot becomes the bit." % [c["lot"],float(host.sim.get_outcrop_job().get("bit_energy_j",400.0)),job_s(20.0)]
	else:
		message="Native bit grinding refused; no energy spent."
	refresh()

# ------------------------------------------------------------------ mine slice 3: storage cache
func cache_info() -> Dictionary:
	return host.sim.get_cache(CrashSite.CACHE["id"]) if ready_native() and host.sim.has_method("get_cache") else {}

## Rock from any outcrop or crag counts: the cache and its walls take them all.
func bulk_in_probe_kg() -> float:
	if not ready_native():
		return 0.0
	return CrashSite.rock_ids().reduce(func(sum,id): return sum+float(host.sim.get_outcrop(id).get("bulk_stock_kg",0.0)),0.0)

## What is knowable before the arm moves; the native gate decides at the cache.
func cache_request_blocker(job: String) -> String:
	if not optical_online():
		return "Restore the optical feed first."
	if outcrop_info().is_empty():
		return "No registered outcrop in this world."
	if state not in ["idle","complete","blocked"]:
		return "Finish the current arm route first."
	if not host.sim.get_outcrop_job().is_empty():
		return "A cut, drill or bit job is already running."
	var pos: PackedFloat64Array=host.sim.get_position()
	var vel: PackedFloat64Array=host.sim.get_velocity()
	if off_spine():
		return OFF_SPINE
	if not squared_up():
		return SQUARE_UP_FIRST % absf(heading())
	if absf(pos[0])>0.025 or absf(pos[1])>0.005 or absf(pos[2])>0.005 or absf(vel[0])+absf(vel[1])+absf(vel[2])>=0.000001 or host.survival_energy().get("ground_trial_active",false):
		return "Return to the crash site (X=0.000 m) and stop; the cache site is only in reach there."
	if not host.sim.get_phase_cycle().is_empty() or not host.sim.get_campaign_crusher_lot().is_empty():
		return "Finish or release the fixture first."
	var info:=cache_info()
	match job:
		"build":
			if not info.is_empty():
				return "The cache is built."
			if bulk_in_probe_kg()+1e-9<5.0:
				return "Needs 5.0 kg of drilled rock in storage (%.1f kg now)." % bulk_in_probe_kg()
			if host.sim.get_stored_energy_j()<3001.0:
				return "Needs 3000 J stored; recharge first."
		"store":
			if info.is_empty():
				return "Build the storage cache first."
			if bulk_in_probe_kg()<=1e-9:
				return "No drilled rock in probe storage."
			if not info["takes_load"]:
				return "The cache is full."
		"take":
			if info.is_empty():
				return "Build the storage cache first."
			if float(info["stored_kg"])<=1e-9:
				return "The cache is empty."
	if job!="build" and host.sim.get_stored_energy_j()<float(info.get("transfer_energy_j",200.0))+1.0:
		return "Needs %.0f J stored; recharge first." % float(info.get("transfer_energy_j",200.0))
	return ""

## One press takes on all the rock the furnace needs: the arm goes back to the
## cache for the next scoop by itself.
var take_on := false
## The load on its way is one the arm went on to by itself.
var went_on := false
func furnace_rock_short() -> float:
	var kiln:=furnace_info()
	if host.terminal==null or host.terminal.workshop_first or kiln.is_empty() or kiln["built"]:
		return 0.0
	return host.terminal.rock_to_load(kiln)

func advance_take() -> void:
	if state in ["idle","complete"]:
		went_on=false
	if not take_on or state not in ["idle","complete"]:
		return
	take_on=false
	if furnace_rock_short()>1e-6 and cache_request_blocker("take").is_empty():
		start_cache_job("take")
		went_on=state not in ["idle","complete","blocked"]

func start_cache_job(job: String) -> void:
	var refusal:=cache_request_blocker(job)
	if not refusal.is_empty():
		message=refusal
		refresh()
		return
	paused=false
	cut_job=job
	take_on=job=="take" and furnace_rock_short()>0.0
	state="cut_deploy"
	message={"build":"Building the storage cache","store":"Storing rock in the cache","take":"Taking rock from the cache"}[job]+": deploy the port arm, fit the tool and move it to the cache site."
	refresh()

func begin_cache_job() -> bool:
	var c: Dictionary=CrashSite.CACHE
	var p: Array=c["native"]
	var refusal: String
	var ok:=false
	if cut_job=="build":
		refusal=host.sim.get_cache_build_blocker(0,c["id"],p[0],p[1],p[2],c["radius"])
		ok=refusal.is_empty() and host.sim.start_cache_build(0,c["id"],p[0],p[1],p[2],c["radius"])
	else:
		refusal=host.sim.get_cache_transfer_blocker(0,c["id"],cut_job=="store")
		ok=refusal.is_empty() and host.sim.start_cache_transfer(0,c["id"],cut_job=="store")
	if not ok:
		block("Native cache job refused: "+(refusal if not refusal.is_empty() else "start rejected")+". No energy spent.")
		if state=="blocked":
			resume_state="cut_deploy"
		return false
	state="cutting"
	message="Building the cache: prepaid 3000 J; the tool must stay at the site for 60 simulated seconds." if cut_job=="build" else "Moving up to 2.0 kg of rock: prepaid 200 J, %.0f simulated seconds." % job_s(15.0)
	return true

func refresh_cache() -> void:
	if cache_build_button==null:
		return
	var info:=cache_info()
	for pair in [[cache_build_button,"build"],[cache_store_button,"store"],[cache_take_button,"take"]]:
		var refusal:=cache_request_blocker(pair[1])
		pair[0].disabled=not refusal.is_empty() or state=="blocked"
		pair[0].tooltip_text=refusal
	cache_build_button.visible=info.is_empty()
	cache_store_button.visible=not info.is_empty()
	cache_take_button.visible=not info.is_empty()
	if not optical_online() or outcrop_info().is_empty():
		cache_status.text=""
		return
	if info.is_empty():
		cache_status.text="CACHE: not built. A rubble-walled bin beside the outcrop takes 5.0 kg of drilled rock, 3000 J and 60 simulated s; it holds 30 kg."
	else:
		cache_status.text="CACHE: %.1f of %.0f kg stored. Each arm load moves up to %.1f kg for %.0f J and %.0f s; Store keeps going until the rock is stored. A full cache makes room for a rock it has less of." % [float(info["stored_kg"]),float(info["capacity_kg"]),float(info["transfer_kg"]),float(info["transfer_energy_j"]),float(info["transfer_seconds"])]
	var kind:=String(host.sim.get_outcrop_job().get("kind",""))
	if kind in CACHE_JOBS:
		cache_status.text+="\n%s: %.1f s left. Stop arm job forfeits the prepaid energy." % ["Building" if kind=="build" else "Transferring",float(host.sim.get_outcrop_job().get("remaining_s",0.0))]

# ------------------------------------------------------------------ mine slice 4: research station
func station_info() -> Dictionary:
	return host.sim.get_station(CrashSite.STATION["id"]) if ready_native() and host.sim.has_method("get_station") else {}

## What is knowable before the arm moves; the native gate decides at the station.
func station_request_blocker(job: String) -> String:
	var shared:=cache_request_blocker("take")
	if shared in ["Restore the optical feed first.","No registered outcrop in this world.","Finish the current arm route first.","A cut, drill or bit job is already running.","Finish or release the fixture first."] or shared==OFF_SPINE or shared.begins_with("The probe is turned") or shared.begins_with("Return to the crash site"):
		return shared.replace("the cache site is","the station is")
	var cache:=cache_info()
	var info:=station_info()
	if cache.is_empty():
		return "Build the storage cache first."
	match job:
		"station":
			if not info.is_empty():
				return "The research station is built."
			if float(cache["stored_kg"])+1e-9<8.0:
				return "Needs 8.0 kg of rock stored in the cache (%.1f kg now)." % float(cache["stored_kg"])
			if host.sim.get_stored_energy_j()<4001.0:
				return "Needs 4000 J stored; recharge first."
		"bot":
			if info.is_empty():
				return "Build the research station first."
			if not bot_info().is_empty():
				return "The mining bot is built."
			if float(cache["stored_kg"])+1e-9<4.0:
				return "Needs 4.0 kg of rock stored in the cache (%.1f kg now)." % float(cache["stored_kg"])
			if host.sim.get_stored_energy_j()<6001.0:
				return "Needs 6000 J stored; recharge first."
		"bot2":
			if info.is_empty():
				return "Build the research station first."
			if bot_info().is_empty():
				return "Build the first mining bot first."
			if not bot2_info().is_empty():
				return "The second mining bot is built."
			if host.sim.get_outcrop(CrashSite.SCOUT["next_site"]["id"]).is_empty():
				return "Find outcrop C first: the second bot works it."
			if float(cache["stored_kg"])+1e-9<4.0:
				return "Needs 4.0 kg of rock stored in the cache (%.1f kg now)." % float(cache["stored_kg"])
			if host.sim.get_stored_energy_j()<6001.0:
				return "Needs 6000 J stored; recharge first."
		"scout":
			if info.is_empty():
				return "Build the research station first."
			if not scout_info().is_empty():
				return "The survey bot is built."
			if float(cache["stored_kg"])+1e-9<3.0:
				return "Needs 3.0 kg of rock stored in the cache (%.1f kg now)." % float(cache["stored_kg"])
			if host.sim.get_stored_energy_j()<4001.0:
				return "Needs 4000 J stored; recharge first."
		"portion","portion_large":
			var takes:=float(info.get("large_portion_kg",0.3) if job=="portion_large" else info.get("portion_kg",0.1))
			if info.is_empty():
				return "Build the research station first."
			if not String(info.get("loose_portion","")).is_empty():
				return "Acquire the test portion on the bench first."
			if float(cache["stored_kg"])+1e-9<float(info.get("portion_kg",0.1)):
				return "No rock in the cache; store some drilled rock first."
			if portion_rock.is_empty() and not info.get("rock_cache_kg",{}).values().any(func(kg): return float(kg)+1e-9>=takes):
				return "A large sample needs 0.3 kg of one rock in the cache."
			if not portion_rock.is_empty() and float(info.get("rock_cache_kg",{}).get(portion_rock,0.0))+1e-9<takes:
				return "No %s in the cache." % rock_label(portion_rock) if job=="portion" else "A large sample needs 0.3 kg of %s in the cache." % rock_label(portion_rock)
			if host.sim.get_stored_energy_j()<float(info.get("portion_energy_j",300.0))+1.0:
				return "Needs %.0f J stored; recharge first." % float(info.get("portion_energy_j",300.0))
	return ""

func start_portion_job(large: bool) -> void:
	portion_large=large
	if station_request_blocker("portion_large" if large else "portion").is_empty():
		start_station_job("portion")
	else:
		refresh()

func start_station_job(job: String) -> void:
	var refusal:=station_request_blocker(job)
	if not refusal.is_empty():
		message=refusal
		refresh()
		return
	paused=false
	cut_job=job
	state="cut_deploy"
	message={"station":"Building the research station","portion":"Preparing a test portion","bot":"Assembling the mining bot","scout":"Assembling the survey bot","bot2":"Assembling the second mining bot"}[job]+": deploy the port arm, fit the tool and move it to the station site."
	refresh()

func begin_station_job() -> bool:
	var c: Dictionary=CrashSite.STATION
	var p: Array=c["native"]
	var b: Array=c["bench"]
	var refusal: String
	var ok:=false
	if cut_job=="bot" or cut_job=="bot2":
		var spec: Dictionary=CrashSite.BOT if cut_job=="bot" else CrashSite.BOT2
		var route:=PackedFloat64Array(spec["route"])
		refusal=host.sim.get_bot_build_blocker(0,spec["id"],c["id"],route)
		ok=refusal.is_empty() and host.sim.start_bot_build(0,spec["id"],c["id"],route)
	elif cut_job=="scout":
		var sroute:=PackedFloat64Array(CrashSite.SCOUT["route"])
		var site: Dictionary=CrashSite.SCOUT["site"]
		var sp: Array=site["native"]
		var where:=PackedFloat64Array([sp[0],sp[1],sp[2],site["radius"]])
		refusal=host.sim.get_scout_build_blocker(0,CrashSite.SCOUT["id"],c["id"],sroute,site["id"],where)
		ok=refusal.is_empty() and host.sim.start_scout_build(0,CrashSite.SCOUT["id"],c["id"],sroute,site["id"],where)
	elif cut_job=="station":
		refusal=host.sim.get_station_build_blocker(0,c["id"],p[0],p[1],p[2],c["radius"])
		ok=refusal.is_empty() and host.sim.start_station_build(0,c["id"],p[0],p[1],p[2],c["radius"])
	else:
		refusal=host.sim.get_portion_blocker(0,c["id"],b[0],b[1],b[2],portion_rock,portion_large)
		ok=refusal.is_empty() and host.sim.start_portion(0,c["id"],b[0],b[1],b[2],portion_rock,portion_large)
		passed_portion_rock=""
	if not ok:
		block("Native station job refused: "+(refusal if not refusal.is_empty() else "start rejected")+". No energy spent.")
		resume_state="cut_deploy"
		return false
	state="cutting"
	message={"station":"Building the research station: prepaid 4000 J; the tool must stay at the site for 90 simulated seconds.","portion":"Preparing a %s from cache rock: prepaid 300 J, %.0f simulated seconds." % ["0.300 kg large sample" if portion_large else "0.100 kg test portion",job_s(20.0)],"bot":"Assembling the mining bot from 4.0 kg of cache rock including its own drill bit: prepaid 6000 J, %.0f simulated seconds." % job_s(120.0),"scout":"Assembling the survey bot from 3.0 kg of cache rock: prepaid 4000 J, %.0f simulated seconds." % job_s(90.0),"bot2":"Assembling the second mining bot from 4.0 kg of cache rock including its own drill bit: prepaid 6000 J, %.0f simulated seconds." % job_s(120.0)}[cut_job]
	return true

func refresh_station() -> void:
	if station_build_button==null:
		return
	var info:=station_info()
	for pair in [[station_build_button,"station"],[portion_button,"portion"],[large_button,"portion_large"]]:
		var refusal:=station_request_blocker(pair[1])
		pair[0].disabled=not refusal.is_empty() or state=="blocked"
		pair[0].tooltip_text=refusal
	station_build_button.visible=info.is_empty()
	portion_button.visible=not info.is_empty()
	large_button.visible=portion_button.visible
	bank_portion.visible=portion_button.visible
	# The rock choice matters only once the cache holds more than one rock.
	var stocked: Array=portion_rocks()
	if not portion_rock.is_empty() and not stocked.has(portion_rock):
		portion_rock=""
	portion_rock_button.visible=not info.is_empty() and stocked.size()>1
	portion_rock_button.text=portion_rock_words()
	if not optical_online() or outcrop_info().is_empty() or cache_info().is_empty():
		station_status.text=""
		station_build_button.visible=false
		bank_portion.visible=false
		large_button.visible=false
		return
	if info.is_empty():
		station_status.text="RESEARCH STATION: not built. An instrument plinth beside the cache takes 8.0 kg of cache rock, 4000 J and 90 simulated s. It prepares test portions of cache rock for Research."
	else:
		var loose:=String(info.get("loose_portion",""))
		var counts: Array=[]
		for rock in info.get("rock_portions",{}):
			if int(info["rock_portions"][rock])>0 or float(info.get("rock_cache_kg",{}).get(rock,0.0))>0.0:
				counts.append("%s: %d portion%s, %.2f kg cached" % [rock_label(rock),int(info["rock_portions"][rock]),"" if int(info["rock_portions"][rock])==1 else "s",float(info.get("rock_cache_kg",{}).get(rock,0.0))])
		station_status.text="RESEARCH STATION: %d test portion%s prepared. Each portion is %.3f kg of cache rock for %.0f J and %.0f s, the same material as the outcrop. A large sample is 0.3 kg: enough to make a part from.%s" % [int(info.get("portions",0)),"" if int(info.get("portions",0))==1 else "s",float(info["portion_kg"]),float(info["portion_energy_j"]),float(info["portion_seconds"]),(" "+loose.get_slice(":",1)+" is on the bench: select it and Acquire.") if not loose.is_empty() else ""]
		if counts.size()>1:
			station_status.text+="\n"+"; ".join(counts)+"."
	var kind:=String(host.sim.get_outcrop_job().get("kind",""))
	if kind in STATION_JOBS:
		station_status.text+="
%s: %.1f s left. Stop arm job forfeits the prepaid energy." % ["Building" if kind=="station" else "Preparing",float(host.sim.get_outcrop_job().get("remaining_s",0.0))]

# ------------------------------------------------------------------ mine slice 5: mining bot
func bot_info() -> Dictionary:
	return host.sim.get_bot(CrashSite.BOT["id"]) if ready_native() and host.sim.has_method("get_bot") else {}

func bot2_info() -> Dictionary:
	return host.sim.get_bot(CrashSite.BOT2["id"]) if ready_native() and host.sim.has_method("get_bot") else {}

func toggle_bot2_work() -> void:
	var info:=bot2_info()
	if info.is_empty():
		return
	host.sim.set_bot_working(CrashSite.BOT2["id"],not bool(info.get("working",false)))
	message="Second mining bot started: it charges at its dock, then drills outcrop C and hauls rock to the cache." if not bool(info.get("working",false)) else "Second mining bot stopped: it returns to its dock with whatever it carries."
	refresh()

## Mine slice 12: the second miner has its own dock and works outcrop C.
func refresh_bot2() -> void:
	if bot2_build_button==null:
		return
	var info:=bot2_info()
	var first:=not bot_info().is_empty()
	var c_known: bool=not host.sim.get_outcrop(CrashSite.SCOUT["next_site"]["id"]).is_empty() if ready_native() and host.sim.has_method("get_outcrop") else false
	var refusal:=station_request_blocker("bot2")
	bot2_build_button.disabled=not refusal.is_empty() or state=="blocked"
	bot2_build_button.tooltip_text=refusal
	bot2_build_button.visible=info.is_empty() and first and c_known and optical_online()
	bot2_work_button.visible=not info.is_empty() and optical_online()
	if info.is_empty():
		bot2_status.text="SECOND MINING BOT: not built. Same cost as the first (4.0 kg of cache rock including its own drill bit, 6000 J, %.0f s); it has its own dock and works outcrop C, so both bots can drill at once." % job_s(120.0) if bot2_build_button.visible else ""
		return
	bot2_work_button.text="Stop second mining bot" if bool(info.get("working",false)) else "Start second mining bot"
	var line:="SECOND MINING BOT (%s): %s. Battery %.1f of %.0f kJ, carrying %.2f of %.1f kg." % [rock_label(String(info.get("outcrop_id",""))).trim_suffix(" rock"),BOT_STATES.get(String(info["state"]),String(info["state"])),float(info["battery_j"])/1000.0,float(info["battery_capacity_j"])/1000.0,float(info["cargo_kg"]),float(info["cargo_capacity_kg"])]
	if float(info.get("job_remaining_s",0.0))>0.0:
		line+=" %.0f s left." % float(info["job_remaining_s"])
	if not String(info.get("status","")).is_empty():
		line+="\n"+String(info["status"])
	line+="\nIt charges from the probe at %.0f W while working; both bots share the probe's charge above 20 kJ." % float(info["charge_w"])
	bot2_status.text=line

func toggle_bot_work() -> void:
	var info:=bot_info()
	if info.is_empty():
		return
	host.sim.set_bot_working(CrashSite.BOT["id"],not bool(info.get("working",false)))
	message="Mining bot started: it charges at its dock, then drills the outcrop and hauls rock to the cache." if not bool(info.get("working",false)) else "Mining bot stopped: it returns to its dock with whatever it carries."
	refresh()

## The next known outcrop the mining bot could work (A -> B -> C -> A),
## with its stop there.
## The outcrops found so far up on the ledge, each with the first bot's stop beside it.
func miner_stops() -> Array:
	var known: Array=[[CrashSite.OUTCROP["id"],PackedFloat64Array(CrashSite.BOT["route"].slice(6,9))]]
	for pair in [[CrashSite.SCOUT["site"]["id"],CrashSite.BOT["b_stop"]],[CrashSite.SCOUT["next_site"]["id"],CrashSite.BOT["c_stop"]]]:
		if not host.sim.get_outcrop(pair[0]).is_empty():
			known.append([pair[0],PackedFloat64Array(pair[1])])
	return known

func miner_reaches(rock: String) -> bool:
	return miner_stops().any(func(stop): return stop[0]==rock)

## With track rollers: every known rock a miner can drive to. The rift stops tracks, and ice melts on the way.
func far_rocks() -> Array:
	if not has_rollers():
		return []
	var noticed:=known_floor_rocks().size()>1 or off_spine()
	return known_floor_rocks().map(func(r): return r["id"]).filter(func(id): return id!=CrashSite.SEAM["id"] and not stands_beyond_rift(id) and (id!=CrashSite.FLOOR["id"] or noticed))

func has_rollers() -> bool:
	return bool(fab_info().get("track_rollers",false))

func stands_beyond_rift(rock: String) -> bool:
	return CrashSite.floor_rocks().any(func(r): return r["id"]==rock and float(r["native"][1])>SurveyNavigation.RIFT_MIDDLE_M)

## Sends a miner to any rock it can drive to, and says what comes of it.
func send_miner(id: String, rock: String) -> String:
	var why: String=host.sim.get_send_miner_blocker(id,rock)
	if not why.is_empty():
		return why+"."
	var called:=String(host.worker_view.NAMES[id]).to_lower()
	var place:=CrashSite.rock_name(rock)
	if not host.sim.send_miner(id,rock):
		return "The %s finds no clear way to %s. If the probe is parked beside it, drive away and try again." % [called,place]
	var info: Dictionary=host.sim.get_bot(id)
	if String(info["next_rock"]).is_empty() or info["state"]=="docked":
		return "The %s is on its way to %s, and brings the rock home to the cache by itself." % [called,place]
	return "The %s brings home what it has first. Then it goes to %s." % [called,place]

## The rock a miner works, or is about to.
func digs_at(id: String) -> String:
	var info: Dictionary=host.sim.get_bot(id)
	return String(info["outcrop_id"]) if String(info["next_rock"]).is_empty() else String(info["next_rock"])

## Every rock a miner can be sent to: the ones beside the crash site, and with rollers the basin's.
func minable() -> Array:
	return miner_stops().map(func(stop): return stop[0])+far_rocks()

func bot_other_target() -> Array:
	var info:=bot_info()
	if info.is_empty():
		return []
	var known:=miner_stops()
	if known.size()<2:
		return []
	var at:=0
	for i in known.size():
		if known[i][0]==String(info.get("outcrop_id","")):
			at=i
	return known[(at+1)%known.size()]

func toggle_bot_target() -> void:
	var other:=bot_other_target()
	if other.is_empty():
		return
	var refusal: String=host.sim.get_bot_target_blocker(CrashSite.BOT["id"],other[0],other[1])
	if refusal.is_empty() and host.sim.set_bot_target(CrashSite.BOT["id"],other[0],other[1]):
		message="Mining bot now works %s. Start it to drill there." % rock_label(other[0]).trim_suffix(" rock")
	else:
		message="Mining bot target unchanged: "+refusal+"."
	refresh()

const BOT_STATES := {"docked":"at its dock","to_outcrop":"driving to the outcrop","drilling":"drilling the outcrop","to_cache":"driving to the cache","unloading":"unloading into the cache","to_dock":"driving to its dock","retracing":"on its way back to its route"}

func refresh_bot() -> void:
	if bot_build_button==null:
		return
	var info:=bot_info()
	var refusal:=station_request_blocker("bot")
	bot_build_button.disabled=not refusal.is_empty() or state=="blocked"
	bot_build_button.tooltip_text=refusal
	bot_build_button.visible=info.is_empty() and not station_info().is_empty() and optical_online()
	bot_work_button.visible=not info.is_empty() and optical_online()
	# Never hide a button only to show it again: that drops its focus.
	var other:=bot_other_target() if not info.is_empty() else []
	bot_target_button.visible=not other.is_empty() and optical_online()
	if info.is_empty():
		bot_status.text="MINING BOT: not built. Assembled at the station from 4.0 kg of cache rock including its own drill bit (your fitted bit stays with you), 6000 J and %.0f simulated s." % job_s(120.0) if bot_build_button.visible else ""
		return
	bot_work_button.text="Stop mining bot" if bool(info.get("working",false)) else "Start mining bot"
	if bot_target_button.visible:
		var target_refusal: String=host.sim.get_bot_target_blocker(CrashSite.BOT["id"],other[0],other[1])
		bot_target_button.text="Mining bot: work %s" % rock_label(other[0]).trim_suffix(" rock")
		bot_target_button.disabled=not target_refusal.is_empty()
		bot_target_button.tooltip_text=target_refusal
	var line:="MINING BOT (%s): %s. Battery %.1f of %.0f kJ, carrying %.2f of %.1f kg." % [rock_label(String(info.get("outcrop_id",""))).trim_suffix(" rock"),BOT_STATES.get(String(info["state"]),String(info["state"])),float(info["battery_j"])/1000.0,float(info["battery_capacity_j"])/1000.0,float(info["cargo_kg"]),float(info["cargo_capacity_kg"])]
	if float(info.get("job_remaining_s",0.0))>0.0:
		line+=" %.0f s left." % float(info["job_remaining_s"])
	if not String(info.get("status","")).is_empty():
		line+="\n"+String(info["status"])
	line+="\nIt charges from the probe at %.0f W while working and never takes the probe below 20 kJ." % float(info["charge_w"])
	bot_status.text=line

# ------------------------------------------------------------------ mine slice 6: survey bot
static func rock_label(rock: String) -> String:
	return "%s from %s"%[String(Plain.known[rock]).to_lower(),CrashSite.rock_name(rock)] if Plain.known.has(rock) else CrashSite.rock_name(rock)+" rock"

func portion_rocks(large: bool=false) -> Array:
	var out: Array=[]
	var kg: Dictionary=station_info().get("rock_cache_kg",{})
	for rock in kg:
		if float(kg[rock])+1e-9>=float(station_info().get("large_portion_kg",0.3) if large else station_info().get("portion_kg",0.1)):
			out.append(rock)
	return out

func portion_rock_asked() -> bool:
	return not wanted_portion_rock.is_empty() and not wanted_portion_rock in [portion_rock,passed_portion_rock] and portion_rocks().has(wanted_portion_rock)

func portion_rock_words() -> String:
	if portion_rock_asked():
		return "Portion rock: change to "+rock_label(wanted_portion_rock)
	return "Portion rock: "+(rock_label(portion_rock) if not portion_rock.is_empty() else "largest stock")

func cycle_portion_rock() -> void:
	var options: Array=[""]+portion_rocks()
	if portion_rock_asked():
		portion_rock=wanted_portion_rock
	else:
		passed_portion_rock=portion_rock
		portion_rock=options[(options.find(portion_rock)+1)%options.size()]
	wanted_portion_rock=""
	refresh()

func scout_info() -> Dictionary:
	return host.sim.get_bot(CrashSite.SCOUT["id"]) if ready_native() and host.sim.has_method("get_bot") else {}

func toggle_scout() -> void:
	var info:=scout_info()
	if info.is_empty():
		return
	var going:=not bool(info.get("working",false))
	# Mine slice 10: once its site is found, send it farther to the next one.
	var farther:=going and bool(info.get("site_found",false)) and next_survey_site_open()
	if farther:
		var site: Dictionary=CrashSite.SCOUT["next_site"]
		var sp: Array=site["native"]
		var where:=PackedFloat64Array([sp[0],sp[1],sp[2],site["radius"]])
		var stop:=PackedFloat64Array(CrashSite.SCOUT["next_stop"])
		var refusal: String=host.sim.get_scout_site_blocker(CrashSite.SCOUT["id"],site["id"],where,stop)
		if not refusal.is_empty() or not host.sim.set_scout_site(CrashSite.SCOUT["id"],site["id"],where,stop):
			message="Survey bot not sent farther: "+refusal+"."
			refresh()
			return
	var ok: bool=host.sim.set_bot_working(CrashSite.SCOUT["id"],going)
	if going:
		message=("Survey bot sent farther: it charges at its dock, then drives out to a second unseen site." if farther else "Survey bot sent: it charges at its dock, then drives past the arm's reach to survey a site.") if ok else String(scout_info().get("status","The survey bot refused."))
	else:
		message="Survey bot recalled: it returns to its dock."
	refresh()

## A second survey site is still unknown (outcrop C not yet registered).
func next_survey_site_open() -> bool:
	return host.sim.get_outcrop(CrashSite.SCOUT["next_site"]["id"]).is_empty()

const SCOUT_STATES := {"docked":"at its dock","to_outcrop":"driving to the survey site","surveying":"surveying the site","to_cache":"driving to the cache","unloading":"unloading its core into the cache","to_dock":"driving to its dock","retracing":"on its way back to its route"}

func refresh_scout() -> void:
	if scout_build_button==null:
		return
	var info:=scout_info()
	var refusal:=station_request_blocker("scout")
	scout_build_button.disabled=not refusal.is_empty() or state=="blocked"
	scout_build_button.tooltip_text=refusal
	scout_build_button.visible=info.is_empty() and not station_info().is_empty() and optical_online()
	scout_send_button.visible=not info.is_empty() and optical_online()
	if info.is_empty():
		scout_status.text="SURVEY BOT: not built. A light scout assembled at the station from 3.0 kg of cache rock, 4000 J and %.0f simulated s. No drill bit needed. It drives past the arm's reach to look for new rock." % job_s(90.0) if scout_build_button.visible else ""
		return
	var found:=bool(info.get("site_found",false))
	var can_go_farther:=found and next_survey_site_open()
	scout_send_button.text="Recall survey bot" if bool(info.get("working",false)) else "Send survey bot farther" if can_go_farther else "Send survey bot"
	scout_send_button.disabled=found and not can_go_farther and not bool(info.get("working",false)) and float(info.get("cargo_kg",0.0))<=0.0
	scout_send_button.tooltip_text="Survey done: no other site in range." if scout_send_button.disabled else ""
	var line:="SURVEY BOT: %s. Battery %.1f of %.0f kJ%s." % [SCOUT_STATES.get(String(info["state"]),String(info["state"])),float(info["battery_j"])/1000.0,float(info["battery_capacity_j"])/1000.0,(", carrying a %.2f kg core" % float(info["cargo_kg"])) if float(info.get("cargo_kg",0.0))>0.0 else ""]
	if float(info.get("job_remaining_s",0.0))>0.0:
		line+=" %.0f s left." % float(info["job_remaining_s"])
	if not String(info.get("status","")).is_empty():
		line+="\n"+String(info["status"])
	if not found:
		line+="\nA survey costs %.0f J from its own battery and takes %.0f s. It leaves the dock once it holds %.1f kJ." % [float(info.get("survey_energy_j",0.0)),float(info.get("survey_seconds",0.0)),float(info.get("leave_j",0.0))/1000.0]
	else:
		var found_label: String=rock_label(String(info.get("outcrop_id",""))).trim_suffix(" rock")
		line+="\n%s found. Its core is in the cache: choose it with Portion rock at the station and test it in Research." % found_label.capitalize()
		if can_go_farther:
			line+=" Send it farther to survey a second site."
	scout_status.text=line

# ------------------------------------------------------------------ mine slice 8: fabricator
func fab_info() -> Dictionary:
	return host.sim.get_fabricator(CrashSite.FAB["id"]) if ready_native() and host.sim.has_method("get_fabricator") else {}

## Simulated seconds an arm job takes now: a repaired starboard arm braces the
## wreck and shortens every job the port arm does.
func job_s(base: float) -> float:
	return base*float(fab_info().get("arm_job_time_factor",1.0))

## The rock a recipe uses: the proven-hard rock with the most cache stock.
## The insulated lead also needs the rock measured as an insulator.
func fab_rock(recipe: String) -> String:
	var info:=fab_info()
	var station:=station_info()
	var proof:=String(info.get("recipes",{}).get(recipe,{}).get("proof",""))
	var needs_insulator:=proof in ["insulator","crystal"]
	var needed:=float(info.get("recipes",{}).get(recipe,{}).get("rock_kg",0.0))
	var best:=""
	var best_kg:=-INF
	for rock in info.get("rock_proven_hard",{}):
		var kg: float=float(station.get("rock_cache_kg",{}).get(rock,0.0))
		# Too little of it, and the mining bot cannot fetch more: only if nothing else will do.
		if kg+1e-6<needed and not miner_reaches(rock):
			kg-=1000.0
		if needs_insulator and not bool(info.get("rock_proven_insulator",{}).get(rock,false)):
			continue
		if proof=="crystal" and not bool(info.get("rock_proven_clear",{}).get(rock,false)):
			continue
		if bool(info["rock_proven_hard"][rock]) and kg>best_kg:
			best=rock
			best_kg=kg
	return best

## What is knowable before the arm moves; the native gate decides at the bench.
func fab_request_blocker(job: String, recipe: String) -> String:
	var shared:=station_request_blocker("portion")
	if shared in ["Restore the optical feed first.","No registered outcrop in this world.","Finish the current arm route first.","A cut, drill or bit job is already running.","Finish or release the fixture first.","Build the storage cache first.","Build the research station first."] or shared.begins_with("Return to the crash site"):
		return shared.replace("the station is","the fabricator is")
	# Being off the spine is quickly put right, so what is missing comes first:
	# nobody should climb home only to learn that there is no rock for the job.
	var missing:=fab_job_blocker(job,recipe)
	if (shared==OFF_SPINE or shared.begins_with("The probe is turned")) and (missing.is_empty() or missing.contains("J stored")):
		return shared
	return missing

func fab_job_blocker(job: String, recipe: String) -> String:
	var info:=fab_info()
	var cache:=cache_info()
	if job=="fabricator":
		if bool(info.get("exists",false)):
			return "The fabricator is built."
		if float(cache.get("stored_kg",0.0))+1e-9<float(info.get("build_kg",6.0)):
			return "Needs %.1f kg of rock stored in the cache (%.1f kg now)." % [float(info.get("build_kg",6.0)),float(cache.get("stored_kg",0.0))]
		if host.sim.get_stored_energy_j()<float(info.get("build_energy_j",5000.0))+1.0:
			return "Needs %.0f J stored; recharge first." % float(info.get("build_energy_j",5000.0))
		return ""
	if not bool(info.get("exists",false)):
		return "Build the fabricator first."
	var r: Dictionary=info.get("recipes",{}).get(recipe,{})
	if recipe=="wide-tray":
		if bool(info.get("wide_tray",false)):
			return "The cargo trays are already widened."
		if bot_info().is_empty() and bot2_info().is_empty():
			return "Build a mining bot first."
	if recipe=="track-rollers":
		if bool(info.get("track_rollers",false)):
			return "The bots already drive on rollers."
		if bot_info().is_empty() and bot2_info().is_empty():
			return "Build a mining bot first."
	if recipe=="insulated-lead":
		if bool(info.get("insulated_lead",false)):
			return "The charging lead is already insulated."
		if bot_info().is_empty() and scout_info().is_empty():
			return "Build a worker bot first."
	if recipe in fab_lab_buttons and bool(info.get(recipe.replace("-","_"),false)):
		return "Already fitted to the lab fixture."
	if recipe in fab_eye_buttons:
		if bool(info.get(recipe.replace("-","_"),false)):
			return "Already mounted on the eye."
		if not bool(host.sim.get_optical_lens().get("installed",false)):
			return "Install Lens Mk I first: the mirror steps its image."
		if recipe=="fine-scan" and not bool(info.get("scan_mirror",false)):
			return "Mount the scan mirror first."
	if recipe=="starboard-arm" and bool(info.get("starboard_arm",false)):
		return "The starboard arm is already repaired."
	var rock:=fab_rock(recipe)
	if rock.is_empty():
		if String(r.get("proof",""))=="crystal":
			return "Needs a crystal proven hard, insulating and clear: survey the basin and read its pale rocks by their light, then crush a banked lot at 750 N, measure its resistance and pass light through a cast blank of it in Research (at least 75%)."
		if String(r.get("proof",""))=="insulator":
			return "Needs rock that is hard and insulating: crush a banked lot at 750 N without a fracture, then measure its resistance in Research (at least 10 kohm)."
		return "Prove a rock hard first: bank a test portion and crush it at 750 N in Research without a fracture."
	if recipe=="cache-wall" and bool(info.get("cache_wall",false)):
		return "The cache wall is already raised."
	if recipe=="hard-faced-bit":
		if String(info.get("facing_bit","")).is_empty():
			return "Fit a drill bit to the probe, or park the mining bot, first."
		if bool(info.get("facing_bit_hard_faced",false)):
			return "That drill bit is already hard-faced."
	var have: float=float(station_info().get("rock_cache_kg",{}).get(rock,0.0))
	if have+1e-9<float(r.get("rock_kg",0.0)):
		return "Needs %.1f kg of %s in the cache (%.1f kg now)." % [float(r.get("rock_kg",0.0)),rock_label(rock),have]
	if host.sim.get_stored_energy_j()<float(r.get("energy_j",0.0))+1.0:
		return "Needs %.0f J stored; recharge first." % float(r.get("energy_j",0.0))
	return ""

func start_fab_job(job: String, recipe: String) -> void:
	var refusal:=fab_request_blocker(job,recipe)
	if not refusal.is_empty():
		message=refusal
		refresh()
		return
	paused=false
	cut_job=job
	fab_recipe=recipe
	state="cut_deploy"
	message=("Building the fabricator" if job=="fabricator" else "Fabricating: "+FAB_RECIPES[recipe])+": deploy the port arm, fit the tool and move it to the fabricator site."
	refresh()

func begin_fab_job() -> bool:
	var c: Dictionary=CrashSite.FAB
	var p: Array=c["native"]
	var refusal: String
	var ok:=false
	var rock:=fab_rock(fab_recipe)
	if cut_job=="fabricator":
		refusal=host.sim.get_fabricator_build_blocker(0,c["id"],p[0],p[1],p[2],c["radius"])
		ok=refusal.is_empty() and host.sim.start_fabricator_build(0,c["id"],p[0],p[1],p[2],c["radius"])
	else:
		refusal=host.sim.get_fabricate_blocker(0,c["id"],fab_recipe,rock)
		ok=refusal.is_empty() and host.sim.start_fabricate(0,c["id"],fab_recipe,rock)
	if not ok:
		block("Native fabricator job refused: "+(refusal if not refusal.is_empty() else "start rejected")+". No energy spent.")
		resume_state="cut_deploy"
		return false
	state="cutting"
	var info:=fab_info()
	if cut_job=="fabricator":
		message="Building the fabricator from %.1f kg of cache rock: prepaid %.0f J; the tool must stay at the site for %.0f simulated seconds." % [float(info["build_kg"]),float(info["build_energy_j"]),float(info["build_seconds"])]
	else:
		var r: Dictionary=info["recipes"][fab_recipe]
		message="%s from %.1f kg of %s: prepaid %.0f J, %.0f simulated seconds." % [FAB_RECIPES[fab_recipe],float(r["rock_kg"]),rock_label(rock),float(r["energy_j"]),float(r["seconds"])]
	return true

## Standing in the wrong place turns every button grey at once, so that is said first and once.
func away_from_fabricator() -> bool:
	var shared:=station_request_blocker("portion")
	return shared==OFF_SPINE or shared.begins_with("The probe is turned") or shared.begins_with("Return to the crash site")

func jose_home() -> void:
	if not jose_engaged:
		select_jose_place(0)
	toggle_jose()

func refresh_fab_why(shown: bool, jobs: Array) -> void:
	var lines: Array=[]
	var away:=shown and away_from_fabricator()
	if away:
		lines.append("José is driving you back." if jose_engaged else "Everything here is grey because you are not parked at the crash site. The arm reaches the fabricator only from there.")
	var grey:=0
	for job in jobs if shown else []:
		if not job[0].visible or not job[0].disabled:
			continue
		grey+=1
		var why:=fab_job_blocker(job[1],job[2])
		if not why.is_empty():
			lines.append("%s: %s" % [job[0].text.trim_prefix("Fabricate: "),why])
	if grey>0 and lines.is_empty():
		lines.append(fab_request_blocker("fabricate" if bool(fab_info().get("exists",false)) else "fabricator","cache-wall") if state!="blocked" else "The arm is stopped. Retry or finish what it was doing under Specimen recovery.")
	fab_why.text="\n".join(lines)
	fab_why.visible=not fab_why.text.is_empty()
	var refusal:=jose_refusal(jose_places()[0]) if away else ""
	fab_home_button.visible=away
	fab_home_button.text="Take back the wheel" if jose_engaged else "José, take me back to the crash site"
	fab_home_button.disabled=not jose_engaged and not refusal.is_empty()
	fab_home_button.tooltip_text=refusal
	if away and not jose_engaged and not refusal.is_empty():
		fab_why.text+="\nJosé: "+refusal

func refresh_fab() -> void:
	if fab_build_button==null:
		return
	var info:=fab_info()
	var built:=bool(info.get("exists",false))
	var shown:=optical_online() and not station_info().is_empty() and not cache_info().is_empty()
	fab_build_button.visible=shown and not built
	fab_wall_button.visible=shown and built and not bool(info.get("cache_wall",false))
	fab_bit_button.visible=shown and built
	fab_lead_button.visible=shown and built and not bool(info.get("insulated_lead",false))
	fab_arm_button.visible=shown and built and not bool(info.get("starboard_arm",false))
	fab_tray_button.visible=shown and built and not bool(info.get("wide_tray",false))
	fab_roller_button.visible=shown and built and not bool(info.get("track_rollers",false))
	for recipe in fab_eye_buttons:
		fab_eye_buttons[recipe].visible=shown and built and not bool(info.get(recipe.replace("-","_"),false)) and (recipe=="scan-mirror" or bool(info.get("scan_mirror",false)))
	for recipe in fab_lab_buttons:
		fab_lab_buttons[recipe].visible=shown and built and not bool(info.get(recipe.replace("-","_"),false))
	var fab_jobs: Array=[[fab_build_button,"fabricator",""],[fab_wall_button,"fabricate","cache-wall"],[fab_bit_button,"fabricate","hard-faced-bit"],[fab_lead_button,"fabricate","insulated-lead"],[fab_tray_button,"fabricate","wide-tray"],[fab_roller_button,"fabricate","track-rollers"],[fab_arm_button,"fabricate","starboard-arm"]]+fab_eye_buttons.keys().map(func(r): return [fab_eye_buttons[r],"fabricate",r])+fab_lab_buttons.keys().map(func(r): return [fab_lab_buttons[r],"fabricate",r])
	for pair in fab_jobs:
		var refusal:=fab_request_blocker(pair[1],pair[2])
		pair[0].disabled=not refusal.is_empty() or state=="blocked"
		pair[0].tooltip_text=refusal
	refresh_fab_why(shown,fab_jobs)
	if not shown:
		fab_status.text="FABRICATOR: not built. The storage cache and the research station come first; it stands right beside them. Its button appears here then." if optical_online() and not outcrop_info().is_empty() else ""
		return
	if not built:
		fab_status.text="FABRICATOR: not built. A press bench beside the station takes %.1f kg of cache rock, %.0f J and %.0f simulated s. It turns rock proven hard into upgrades." % [float(info.get("build_kg",6.0)),float(info.get("build_energy_j",5000.0)),float(info.get("build_seconds",120.0))]
	else:
		var proven: Array=[]
		for rock in info.get("rock_proven_hard",{}):
			if bool(info["rock_proven_hard"][rock]):
				proven.append(rock_label(rock))
		var recipes: Dictionary=info.get("recipes",{})
		var wall: Dictionary=recipes.get("cache-wall",{})
		var bit: Dictionary=recipes.get("hard-faced-bit",{})
		var line:="FABRICATOR: built. Proven-hard rock: %s." % (", ".join(proven) if not proven.is_empty() else "none yet (bank a test portion and crush it at 750 N without a fracture)")
		line+="
Cache wall: %s (%.1f kg rock, %.0f J, %.0f s; cache 30 to 45 kg)." % ["raised" if bool(info.get("cache_wall",false)) else "not raised",float(wall.get("rock_kg",0.0)),float(wall.get("energy_j",0.0)),float(wall.get("seconds",0.0))]
		var target:=String(info.get("facing_bit",""))
		line+="
Hard-faced bit (%.1f kg rock, %.0f J, %.0f s): a drill pass takes %.0f J and %.0f s instead of 1500 J and 60 s. %s" % [float(bit.get("rock_kg",0.0)),float(bit.get("energy_j",0.0)),float(bit.get("seconds",0.0)),float(info.get("hard_faced_pass_energy_j",900.0)),float(info.get("hard_faced_pass_seconds",36.0)),("Bit %s is hard-faced." % target) if bool(info.get("facing_bit_hard_faced",false)) else ("Next bit: %s." % target) if not target.is_empty() else "No bit to face: fit one or park the mining bot."]
		var lead: Dictionary=recipes.get("insulated-lead",{})
		var insulating: Array=[]
		for rock in info.get("rock_proven_insulator",{}):
			if bool(info["rock_proven_insulator"][rock]) and bool(info.get("rock_proven_hard",{}).get(rock,false)):
				insulating.append(rock_label(rock))
		line+="
Insulated charging lead (%.1f kg rock, %.0f J, %.0f s): bots charge at %.0f W instead of 40 W. Needs hard, insulating rock: %s." % [float(lead.get("rock_kg",0.0)),float(lead.get("energy_j",0.0)),float(lead.get("seconds",0.0)),float(info.get("insulated_charge_w",80.0)),"done" if bool(info.get("insulated_lead",false)) else (", ".join(insulating) if not insulating.is_empty() else "none proven yet (measure resistance in Research)")]
		var tray: Dictionary=recipes.get("wide-tray",{})
		line+="
Wide cargo trays (%.1f kg hard rock, %.0f J, %.0f s): each mining bot carries %.1f kg (three drill passes) per trip instead of 1.0 kg. %s" % [float(tray.get("rock_kg",0.0)),float(tray.get("energy_j",0.0)),float(tray.get("seconds",0.0)),float(info.get("wide_tray_kg",1.5)),"Done." if bool(info.get("wide_tray",false)) else "Not yet."]
		var rollers: Dictionary=recipes.get("track-rollers",{})
		line+="\nTrack rollers (%.1f kg hard rock, %.0f J, %.0f s): the bots drive three times as fast and far on the same power, and find their own way to any rock on this side of the rift. %s" % [float(rollers.get("rock_kg",0.0)),float(rollers.get("energy_j",0.0)),float(rollers.get("seconds",0.0)),"Fitted: choose a rock on the Map or in Workers." if bool(info.get("track_rollers",false)) else "Not yet."]
		var eye_info: Dictionary=host.sim.get_optical_lens()
		var mirror: Dictionary=recipes.get("scan-mirror",{})
		line+="\nScan mirror (%.1f kg hard rock, %.0f J, %.0f s): steps the eye's image across its sensor for three times the detail. %s" % [float(mirror.get("rock_kg",0.0)),float(mirror.get("energy_j",0.0)),float(mirror.get("seconds",0.0)),"Mounted." if bool(info.get("scan_mirror",false)) else "Not yet."]
		if bool(info.get("scan_mirror",false)):
			var fine: Dictionary=recipes.get("fine-scan",{})
			line+="\nFine crystal stage (%.1f kg clear crystal, %.0f J, %.0f s): smaller, steadier mirror steps, up to 1920 px across. %s" % [float(fine.get("rock_kg",0.0)),float(fine.get("energy_j",0.0)),float(fine.get("seconds",0.0)),"Mounted; the eye resolves %.0f px."%float(eye_info.get("feed_px",0.0)) if bool(info.get("fine_scan",false)) else "Not yet."]
		for part in [["strong-press","Strong press","the lab fixture also presses with 1500 N"],["reaction-cell","Reaction cell","shows whether a hot rock reacts with rock gas"],["sample-changer","Sample changer","runs your list of tests by itself, on the program you give it in Workers"],["recycler","Recycler","crushes lab waste into building rock, on the orders you give it in Workers"]]:
			var r: Dictionary=recipes.get(part[0],{})
			line+="\n%s (%.1f kg hard rock, %.0f J, %.0f s): %s. %s" % [part[1],float(r.get("rock_kg",0.0)),float(r.get("energy_j",0.0)),float(r.get("seconds",0.0)),part[2],"Fitted." if bool(info.get(String(part[0]).replace("-","_"),false)) else "Not yet."]
		var arm: Dictionary=recipes.get("starboard-arm",{})
		line+="\nStarboard arm: "+("repaired. It braces the wreck, so every arm job takes a third less time for the same energy." if bool(info.get("starboard_arm",false)) else "seized. New hard-rock bearings (%.1f kg rock, %.0f J, %.0f s) free it to brace the wreck: every arm job then takes a third less time." % [float(arm.get("rock_kg",0.0)),float(arm.get("energy_j",0.0)),float(arm.get("seconds",0.0))])
		fab_status.text=Plain.tidy(line)
	var kind:=String(host.sim.get_outcrop_job().get("kind",""))
	if kind in FAB_JOBS:
		fab_status.text+="
%s: %.1f s left. Stop arm job forfeits the prepaid energy." % ["Building" if kind=="fabricator" else "Fabricating",float(host.sim.get_outcrop_job().get("remaining_s",0.0))]

## The first outcrop the native gate would bake now, else the one with most
## rock in storage (for its reason), else outcrop A.
func bake_target() -> Dictionary:
	var best: Dictionary={}
	# Rock drilled where the wreck stands goes first: out here that is the nearest crag.
	var order: Array=CrashSite.rock_ids()
	var here: String=work_outcrop()["id"]
	order.erase(here)
	order.push_front(here)
	for id in order:
		var b: Dictionary=host.sim.get_bulk_degas(id)
		if bool(b.get("baking",false)) or String(b.get("blocker","x")).is_empty():
			return b
		if id==here and here!=CrashSite.OUTCROP["id"] and float(b.get("rock_in_storage_kg",0.0))+1e-9>=float(b.get("batch_kg",0.25)):
			return b
		if best.is_empty() or float(b.get("rock_in_storage_kg",0.0))>float(best.get("rock_in_storage_kg",0.0)):
			best=b
	return best

func start_bake() -> void:
	var b:=bake_target()
	var refusal:=String(b.get("blocker",""))
	if not refusal.is_empty() or not host.sim.start_bulk_degas(String(b.get("outcrop",""))):
		message="Bake refused: "+(refusal if not refusal.is_empty() else "start rejected")+". No energy spent."
	else:
		message="Baking %s kg of %s: %.1f kJ over at least %.0f simulated s." % [String.num(float(b["batch_kg"]),3),rock_label(String(b["outcrop"])),float(b["batch_energy_j"])/1000.0,float(b["batch_seconds"])]
	refresh()

func stop_bake() -> void:
	if host.sim.has_method("stop_propellant_run"):
		host.sim.stop_propellant_run()
	if host.sim.stop_bulk_degas():
		keep_baking.button_pressed=false
		message=String(host.sim.get_bulk_degas(String(bake_target().get("outcrop",""))).get("last_result",""))
	refresh()

## Slice 5D: gas targets come from native flight readiness; the core gates the run.
func run_target_kg(long: bool) -> float:
	var tank:=float(host.sim.get_propellant_run().get("tank_kg",0.0))
	var f: Dictionary=host.sim.get_flight_readiness() if host.sim.has_method("get_flight_readiness") else {}
	var hop:=float(f.get("reference_hop_kg" if long else "min_hop_kg",0.0))
	if bool(f.get("thruster_installed",false)) and hop>0.0:
		return return_hop_kg()+0.05 if long and beyond_rift() else hop
	return tank+(0.5 if long else 0.1)

func beyond_rift() -> bool:
	return host.sim.has_method("get_hop") and bool(host.sim.get_hop().get("beyond_rift",false))

func run_target_label(long: bool) -> String:
	if long and beyond_rift():
		return "the hop back over the rift"
	var f: Dictionary=host.sim.get_flight_readiness() if host.sim.has_method("get_flight_readiness") else {}
	if bool(f.get("thruster_installed",false)) and float(f.get("reference_hop_kg" if long else "min_hop_kg",0.0))>0.0:
		return "a %.2f m hop" % float(f.get("reference_hop_m" if long else "min_hop_m",1.0))
	return "+%.0f g" % (500.0 if long else 100.0)

func start_run(long: bool) -> void:
	var outcrop:=String(bake_target().get("outcrop",""))
	var target:=run_target_kg(long)
	var refusal:=String(host.sim.get_propellant_run_blocker(outcrop,target))
	if not refusal.is_empty() or not host.sim.start_propellant_run(outcrop,target):
		message="Propellant run refused: "+(refusal if not refusal.is_empty() else "start rejected")+"."
	else:
		message="Propellant run started: bank %.2f kg of gas from %s. The probe drills, bakes and hibernates to recharge by itself; fast-forward to let it work." % [target,rock_label(outcrop)]
	refresh()

func stop_run() -> void:
	if host.sim.stop_propellant_run():
		message=String(host.sim.get_propellant_run().get("last_result",""))
	refresh()

func wait_for_run() -> void:
	if not bool(host.sim.get_propellant_run().get("active",false)):
		message="No propellant run is active."
	else:
		var tick_before: int=host.sim.get_tick()
		for i in range(RUN_WAIT_CHUNKS):
			if not bool(host.sim.get_propellant_run().get("active",false)) or not host.sim.advance_ticks(600000000):
				break
		var hours: float=float(host.sim.get_tick()-tick_before)/3600000000.0
		var r: Dictionary=host.sim.get_propellant_run()
		if bool(r.get("active",false)):
			message="Fast-forwarded %.1f simulated h. Run: %d batch%s, tank %.3f kg of %.3f kg." % [hours,int(r["batches"]),"" if int(r["batches"])==1 else "es",float(r["tank_kg"]),float(r["target_kg"])]
		else:
			message="Fast-forwarded %.1f simulated h. %s" % [hours,String(r.get("last_result",""))]
	host._refresh()
	host.terminal.refresh()

func refresh_bake() -> void:
	if bake_button==null:
		return
	if not ready_native() or not host.sim.has_method("get_bulk_degas"):
		bake_status.text=""
		bake_button.visible=false
		bake_stop_button.visible=false
		keep_baking.visible=false
		for b in [run_short_button,run_long_button,run_stop_button,run_wait_button]:
			b.visible=false
		return
	var b:=bake_target()
	var baking:=bool(b.get("baking",false))
	var refusal:=String(b.get("blocker",""))
	var result:=String(b.get("last_result",""))
	# Keep baking: the next batch starts only when the native gate allows it now.
	if keep_baking.button_pressed and not baking and refusal.is_empty() and (result.begins_with("Baked") or result.begins_with("Assay bake")):
		if host.sim.start_bulk_degas(String(b["outcrop"])):
			message=result+" Next batch started."
			b=bake_target()
			baking=true
			refusal=""
	bake_button.visible=true
	bake_stop_button.visible=baking
	keep_baking.visible=true
	bake_button.disabled=baking or not refusal.is_empty()
	bake_button.tooltip_text=refusal if not refusal.is_empty() else "Heats %s kg of drilled rock in the sealed fixture; the gas goes to the propellant tank." % String.num(float(b.get("batch_kg",0.25)),3)
	bake_button.text="Bake %s kg of rock (%.1f kJ, %.0f s)" % [String.num(float(b.get("batch_kg",0.25)),3),float(b.get("batch_energy_j",0.0))/1000.0,float(b.get("batch_seconds",0.0))] if bool(b.get("measured",false)) else "Assay bake: bake drilled rock to measure its gas"
	var text:=""
	if bool(b.get("measured",false)):
		text="PROPELLANT: %s is %.1f%% gas; %.2f kg of it in probe storage. Each %s kg batch gives %.1f g of gas. Tank: %.1f g." % [rock_label(String(b["outcrop"])),100.0*float(b["gas_fraction"]),float(b["rock_in_storage_kg"]),String.num(float(b["batch_kg"]),3),1000.0*float(b["batch_gas_kg"]),1000.0*float(b["propellant_kg"])]
		if int(b.get("batches",0))>0:
			text+=" Baked so far: %d batch%s, %.2f kg of rock, %.1f g of gas." % [int(b["batches"]),"" if int(b["batches"])==1 else "es",float(b["baked_kg"]),1000.0*float(b["gas_made_kg"])]
	else:
		text="PROPELLANT: %s's gas is unmeasured. Outgas-test a sample cut from its outcrop in Research, or bake one batch of drilled rock: that assay bake weighs the rock before and after and measures it." % rock_label(String(b.get("outcrop","")))
	if host.sim.has_method("get_flight_readiness"):
		var f: Dictionary=host.sim.get_flight_readiness()
		if bool(f.get("thruster_installed",false)):
			text+="\nA %.0f m hop needs about %.2f kg of gas." % [float(f.get("reference_hop_m",1.0)),float(f.get("reference_hop_kg",0.0))]
	if baking:
		text+="\nBaking: %.0f%% done. Stop bake forfeits the energy used; the rock is kept." % (100.0*float(b.get("progress",0.0)))
	elif not refusal.is_empty():
		text+="\nBake unavailable: "+refusal
	if not result.is_empty():
		text+="\n"+result
	if host.sim.has_method("get_propellant_run"):
		var r: Dictionary=host.sim.get_propellant_run()
		var running:=bool(r.get("active",false))
		var outcrop:=String(b.get("outcrop",""))
		for long in [false,true]:
			var btn: Button=run_long_button if long else run_short_button
			var why:=String(host.sim.get_propellant_run_blocker(outcrop,run_target_kg(long)))
			btn.visible=bool(b.get("measured",false)) and not running
			btn.disabled=not why.is_empty()
			btn.text="Propellant run: bank gas for %s (%.2f kg)" % [run_target_label(long),run_target_kg(long)]
			btn.tooltip_text=why if not why.is_empty() else "Drills (with an arm and tool at the face), bakes and hibernates to recharge until the tank holds this much."
		run_stop_button.visible=running
		run_wait_button.visible=running
		if running:
			var phase: String="hibernating to %.0f kJ" % (float(r["charge_target_j"])/1000.0) if bool(r["charging"]) else "working"
			text+="\nPROPELLANT RUN: %s; tank %.3f of %.3f kg; %d batch%s, %d drill pass%s, %.1f simulated h so far." % [phase,float(r["tank_kg"]),float(r["target_kg"]),int(r["batches"]),"" if int(r["batches"])==1 else "es",int(r["passes"]),"" if int(r["passes"])==1 else "es",float(r["elapsed_s"])/3600.0]
		elif not String(r.get("last_result","")).is_empty():
			text+="\n"+String(r["last_result"])
	bake_status.text=text

## One press cuts every dead section off, one after the other, and sleeps for the
## charge between them. "Stop cut" ends it.
var strip_on := false
func advance_strip() -> void:
	if not strip_on or state not in ["idle","complete"] or not String(host.sim.get_flight_core().get("cutting","")).is_empty():
		return
	for section in host.sim.get_flight_core().get("sections",[]):
		if bool(section["stripped"]):
			continue
		if String(section["blocker"]).begins_with("Charge to "):
			host.terminal.power_screen.sleep_to_target()
		strip_on=false
		if String(host.sim.get_strip_blocker(section["id"])).is_empty():
			start_strip(section["id"])
		return
	strip_on=false

## Slice 5C: the native core gates every cut; this only shows its answer.
func start_strip(id: String) -> void:
	var refusal:=String(host.sim.get_strip_blocker(id))
	if not refusal.is_empty() or not host.sim.start_strip(id):
		message="Cut refused: "+(refusal if not refusal.is_empty() else "start rejected")+". No energy spent."
	else:
		strip_on=not host.terminal.workshop_first
		for e in host.sim.get_flight_core().get("sections",[]):
			if e["id"]==id:
				message="Cutting free the %s (%.0f kg): %.0f kJ over at least %.0f simulated s." % [String(e["name"]).to_lower(),float(e["mass_kg"]),float(e["energy_j"])/1000.0,float(e["seconds"])]
	refresh()

func stop_strip() -> void:
	strip_on=false
	if host.sim.stop_strip():
		message=String(host.sim.get_flight_core().get("last_result",""))
	refresh()

func refresh_strip() -> void:
	if strip_stop_button==null:
		return
	var shown: bool=ready_native() and host.sim.has_method("get_flight_core")
	var f: Dictionary=host.sim.get_flight_readiness() if shown else {}
	shown=shown and bool(f.get("gravity_measured",false))
	for b in strip_buttons.values():
		b.visible=shown
	if not shown:
		strip_stop_button.visible=false
		strip_status.text=""
		return
	var c: Dictionary=host.sim.get_flight_core()
	var cutting:=String(c.get("cutting",""))
	strip_stop_button.visible=not cutting.is_empty()
	var text:="FLIGHT CORE: the wreck has %.0f kg to lift (%.0f N at %.3f m/s²)." % [float(c["mass_kg"]),float(f.get("weight_n",0.0)),float(f.get("gravity_mps2",0.0))]
	for e in c.get("sections",[]):
		var b: Button=strip_buttons.get(String(e["id"]))
		if b==null:
			continue
		var why:=String(e["blocker"])
		b.disabled=not why.is_empty()
		if bool(e["stripped"]):
			b.text="%s: cut free" % String(e["name"])
			b.tooltip_text="Already cut free. It slid down to the basin floor, where you can cut it up for metal."
		else:
			b.text="Cut free %s: -%.0f kg (%.0f kJ, %.0f s)" % [String(e["name"]).to_lower(),float(e["mass_kg"]),float(e["energy_j"])/1000.0,float(e["seconds"])]
			b.tooltip_text=why if not why.is_empty() else "The port arm's tool cuts at %.0f W. Needs %.0f kJ in the battery including CPU and sensor load." % [float(c["power_w"]),float(e["reserve_j"])/1000.0]
	if bool(f.get("thruster_installed",false)):
		if float(f.get("reference_hop_kg",0.0))>0.0:
			text+=" A %.0f m hop needs about %.2f kg of gas now." % [float(f.get("reference_hop_m",1.0)),float(f["reference_hop_kg"])]
		else:
			text+=" The installed thruster cannot hop this mass yet."
	if float(c["mass_kg"])<=float(c["core_mass_kg"]):
		text+=" Stripped to the flight core."
	if salvage_info().get("hulks",[]).is_empty():
		text+="\nEach piece you cut off slides down to the basin floor by itself. You use its metal down there, so there is nothing to carry."
	else:
		text+="\nThe pieces you cut off are on the basin floor. The steps under Salvage say what to do with them."
	if not cutting.is_empty():
		text+="\nCutting: %.0f%% done. Stop cut forfeits the energy used; the section stays attached." % (100.0*float(c.get("progress",0.0)))
	var result:=String(c.get("last_result",""))
	if not result.is_empty():
		text+="\n"+result
	strip_status.text=text

func refresh_outcrop() -> void:
	refresh_cache()
	refresh_bake()
	refresh_survey()
	refresh_strip()
	refresh_station()
	refresh_fab()
	refresh_bot()
	refresh_bot2()
	refresh_scout()
	if outcrop_button==null:
		return
	var info: Dictionary=outcrop_info()
	var refusal:=outcrop_blocker()
	var drill_refusal:=drill_request_blocker() if not info.is_empty() else "No registered outcrop in this world."
	var bit: String=host.sim.get_fitted_drill_bit() if ready_native() else ""
	var job: Dictionary=host.sim.get_outcrop_job() if ready_native() else {}
	drill_button.disabled=not drill_refusal.is_empty() or state=="blocked"
	drill_button.tooltip_text=drill_refusal
	if not info.is_empty():
		var need:=drill_need()
		var passes:=drill_passes(float(need["kg"])) if keep_drilling.button_pressed else 1
		drill_button.text="Drill %.1f kg (%d × %.0f J)" % [float(need["kg"]),passes,float(info.get("drill_energy_j",0.0))] if keep_drilling.button_pressed else "Drill outcrop once (%.0f J, %.0f s, %.1f kg)" % [float(info.get("drill_energy_j",0.0)),float(info.get("drill_seconds",0.0)),float(info.get("drill_pass_kg",0.0))]
	var candidate:=drill_bit_candidate() if bit.is_empty() and job.is_empty() else {"lot":"","reason":"A drill bit is fitted." if not bit.is_empty() else "A job is running."}
	bit_button.visible=bit.is_empty()
	bit_button.disabled=String(candidate["lot"]).is_empty() or not optical_online()
	bit_button.tooltip_text=String(candidate["reason"])
	bit_button.text="Grind drill bit from %s (400 J, %.0f s)" % [candidate["lot"],job_s(20.0)] if not String(candidate["lot"]).is_empty() else "Grind drill bit"
	outcrop_button.disabled=not refusal.is_empty() or state=="blocked"
	outcrop_button.tooltip_text=refusal
	if not info.is_empty():
		outcrop_button.text="Cut outcrop sample (%.0f J, %.0f s)" % [float(info.get("cut_energy_j",0.0)),float(info.get("cut_seconds",0.0))]
	outcrop_cancel_button.disabled=state not in CUT_STATES and String(job.get("kind",""))!="bit"
	if info.is_empty() or not optical_online():
		outcrop_status.text="OUTCROP: telemetry withheld while the optical feed is offline." if not info.is_empty() else ""
		return
	var text:=(CrashSite.rock_name(floor_rock()["id"]).to_upper()+" (basin floor, no cut route; drill only): " if on_floor() else "OUTCROP D (hop destination, no cut route; drill only): " if at_destination() else "OUTCROP: ")+"holds %.2f kg of rock, %d cut%s taken. Each cut frees %.3f kg for %.0f J and %.0f simulated s; composition unknown until tested." % [
		float(info["remaining_kg"]),int(info["cuts"]),"" if int(info["cuts"])==1 else "s",float(info["chip_kg"]),float(info["cut_energy_j"]),float(info["cut_seconds"])]
	if not on_floor() and not at_destination():
		text+="\nOne cut is one whole specimen for tests. A handful is plenty: there is no need to empty the outcrop. Heat by day and frost by night crack it, so a fifth of it comes back every day."
		var need:=drill_need()
		if need.has("total"):
			text+="\nNEEDED: %.1f kg for %s%s. A drill bit brings in 0.5 kg a pass and carries on by itself; later a mining bot does the digging." % [float(need["total"]),need["why"],", and you have it" if need["enough"] else ", %.1f kg still to drill"%float(need["kg"])]
	text+="\nDRILL: "+("bit ground from %s fitted; %.1f kg drilled, %.1f kg of outcrop rock in storage." % [bit,float(info.get("drilled_kg",0.0)),float(info.get("bulk_stock_kg",0.0))] if not bit.is_empty() else "no bit. "+drill_bit_candidate()["reason"] if job.is_empty() else "no bit yet.")
	if String(job.get("kind",""))=="bit":
		text+="\nGrinding drill bit: %.1f s left. Stop forfeits the prepaid energy; the lot is kept." % float(job.get("remaining_s",0.0))
	if bool(info.get("drilling",false)):
		text+="\nDrilling: %.1f s left. Stop forfeits this pass's prepaid energy." % float(info["cut_remaining_s"])
	elif bool(info.get("cutting",false)):
		text+="\nCutting: %.1f s left. Stop cut forfeits the prepaid energy." % float(info["cut_remaining_s"])
	elif not String(info.get("loose_chip","")).is_empty():
		text+="\nA loose cut sample is waiting at the outcrop foot."
	elif not refusal.is_empty():
		text+="\nCut unavailable: "+refusal
	outcrop_status.text=Plain.tidy(text)
