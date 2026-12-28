extends SceneTree
## Rock comes back (docs/ROCK_COMES_BACK_MK1.md): a day after a specimen is
## taken in, the next piece of the same rock lies in its place; it can be
## collected, tested and saved like the first. Outcrops refill the same way.
const Scene = preload("res://earned_eye/awakening.tscn")
const DAY := 600000000
var failures := 0
var eye: Node

func check(ok: bool, label: String) -> bool:
	if not ok:
		failures+=1
		printerr("ROCK_RETURNS_FAIL ",label)
	return ok

func _initialize() -> void:
	run()

func pass_time(ticks: int) -> void:
	var end: int=eye.sim.get_tick()+ticks
	while eye.sim.get_tick()<end:
		if not check(eye.sim.advance_ticks(mini(10000000,end-eye.sim.get_tick())),"time passes"):
			return
	eye.step(0.05)

func sleep_until(joules: float) -> void:
	for i in 4:
		eye.sim.allocate_power(i,0.0)
	for n in 400:
		if eye.sim.get_stored_energy_j()>=joules:
			break
		pass_time(10000000)
	eye.sim.allocate_power(2,25.0)
	if not check(eye.route_optical_power(true) and eye.eye_online,"the eye is on"):
		print(eye.sim.get_stored_energy_j()," ",eye.sim.get_power_allocations()," ",eye.last_command," ",eye.sim.get_integrity())

func collect(r,index: int) -> bool:
	r.select_source(index)
	r.refresh()
	if r.action.disabled:
		print("cannot collect: ",r.message," / ",r.status.text)
		return false
	r.action.pressed.emit()
	for n in 6000:
		eye.step(0.1)
		if r.delivered():
			break
	for n in 200:
		eye.step(0.1)
	return r.delivered()

func run() -> void:
	root.size=Vector2i(1280,720)
	eye=Scene.instantiate()
	eye.running=false
	root.add_child(eye)
	await process_frame
	await process_frame
	var r=eye.terminal.recovery
	eye.terminal.menu.show()
	eye.terminal.show_module("Recovery")
	var first: Dictionary=r.SOURCES[0]
	sleep_until(60000.0)
	check(r.sources().size()==r.SOURCES.size(),"the ledge starts with its authored specimens")
	check(collect(r,0),"the first specimen is collected")
	check(eye.sim.get_body_center(first["id"]).is_empty() and eye.sim.get_specimen_pieces(first["id"])==1,"its place is empty")
	pass_time(DAY/2)
	check(eye.sim.get_specimen_pieces(first["id"])==1,"nothing comes loose within half a day")
	pass_time(DAY/2+20000000)
	r.watch_ledge()
	var piece: Dictionary=r.fresh_piece(first,2)
	check(eye.sim.get_specimen_pieces(first["id"])==2 and eye.sim.get_body_center(piece["id"]).size()==3,"a day later a fresh piece lies there")
	check(r.sources().size()==r.SOURCES.size()+1 and r.sources()[-1]["lot"]==piece["lot"],"Recovery lists it: "+piece["lot"])
	pass_time(DAY)
	check(eye.sim.get_specimen_pieces(first["id"])==2,"one piece at a time")
	# Use the actual picker, not a fabricated selection: the fresh piece is
	# a dynamic entry beyond the authored source array.
	sleep_until(60000.0)
	r.select_source(r.sources().size()-1)
	check(r.target()==piece["id"] and r.hand_pick==r.selected,"player selects the fresh piece")
	var saved: String=eye.capture_opening_checkpoint()
	check(not saved.is_empty() and eye.restore_opening_checkpoint(saved),"saves and loads with the piece lying there")
	r=eye.terminal.recovery
	check(r.target()==piece["id"] and r.hand_pick==r.selected,"reload preserves the exact picked fresh piece")
	var invalid_choice: Dictionary=JSON.parse_string(saved)
	invalid_choice["selected_source_id"]="missing-rock:fresh-02"
	var before_invalid: String=eye.sim.save_json()
	r.lookout=Vector2(0.25,0.5)
	check(not eye.restore_opening_checkpoint(JSON.stringify(invalid_choice)),"unknown saved selection is refused")
	check(r.target()==piece["id"] and r.lookout==Vector2(0.25,0.5) and eye.sim.save_json()==before_invalid,"refused save leaves current selection, lookout and native state")
	var legacy: Dictionary=JSON.parse_string(saved)
	legacy.erase("selected_source_id")
	legacy.erase("source_pinned")
	legacy["selected_source"]=0
	check(eye.restore_opening_checkpoint(JSON.stringify(legacy)),"legacy authored index still loads")
	check(eye.restore_opening_checkpoint(saved),"return to fresh piece checkpoint")
	r=eye.terminal.recovery
	# Native general registration knows distinct IDs but not the authored
	# one-piece-per-site rule. A second live piece at the site is impossible.
	var forged: Object=ClassDB.instantiate("EverwardSim")
	check(forged.load_json(JSON.parse_string(saved)["native"]),"isolated candidate loads")
	var next_piece: Dictionary=r.fresh_piece(first,3)
	var pos: Array=next_piece["position"]
	if check(forged.add_specimen(next_piece["id"],pos[0],pos[1],pos[2],0.06,next_piece["lot"],next_piece["mass"]),"general native registration accepts isolated fixture"):
		check(not eye.checkpoint_world_matches(forged),"checkpoint refuses two live pieces at one site")
	# A pathological numeric suffix has no legitimate provenance and must
	# be rejected before an unbounded source enumeration.
	var huge: Dictionary=r.fresh_piece(first,1000000)
	if check(forged.add_specimen(huge["id"],pos[0],pos[1],pos[2],0.06,huge["lot"],huge["mass"]),"isolated fixture has out-of-range identity"):
		check(not eye.checkpoint_world_matches(forged),"checkpoint rejects out-of-range piece sequence")
	sleep_until(60000.0)
	check(collect(r,r.sources().size()-1),"the fresh piece is collected like the first")
	var lots: Array=eye.sim.get_research_knowledge().map(func(k): return k.get("lot",""))
	check(first["lot"] in lots and piece["lot"] in lots,"both are banked")
	for question in ["inspect","electrical"]:
		for lot in [first["lot"],piece["lot"]]:
			if question=="inspect":
				check(eye.sim.stage_campaign_optics(lot),"the fixture takes "+lot)
			else:
				eye.sim.attach_tool(0)
				check(eye.sim.seat_campaign_crusher(lot),"contacts on "+lot)
			var told: Dictionary=eye.sim.run_research_question(lot,question)
			check(told.get("accepted",false),question+" on "+lot+": "+str(told))
			eye.sim.release_campaign_crusher()
	var ohms: Array=[]
	for k in eye.sim.get_research_knowledge():
		if k.get("lot","") in [first["lot"],piece["lot"]]:
			ohms.append(k.get("resistance_ohm",-1.0))
	check(ohms.size()==2 and ohms[0]==ohms[1],"it is the same rock: "+str(ohms))
	saved=eye.capture_opening_checkpoint()
	check(not saved.is_empty() and eye.restore_opening_checkpoint(saved),"saves and loads with both banked")
	# A forged piece without the one before it is refused.
	var data: Dictionary=JSON.parse_string(saved)
	data["native"]=String(data["native"]).replace(":fresh-02",":fresh-05").replace("-fresh-02","-fresh-05")
	check(not eye.restore_opening_checkpoint(JSON.stringify(data)),"a piece with no earlier ones is refused")
	pass_time(DAY+20000000)
	eye.terminal.recovery.watch_ledge()
	check(eye.sim.get_specimen_pieces(first["id"])==3,"and the next one comes")
	# Outcrop A: mined out in a save, it fills again and never beyond its size.
	var id: String=eye.terminal.recovery.CrashSite.OUTCROP["id"]
	var native: Dictionary=JSON.parse_string(eye.sim.save_json())
	for d in native["probes"][0]["world_deposits"]:
		if d["body_id"]==id:
			d["extracted_kg"]=float(d["extracted_kg"])+float(d["remaining_kg"])
			d["remaining_kg"]=0.0
	if check(eye.sim.load_json(JSON.stringify(native)),"an emptied outcrop loads"):
		pass_time(DAY)
		check(is_equal_approx(eye.sim.get_outcrop(id)["remaining_kg"],8.0),"a fifth is back after a day: "+str(eye.sim.get_outcrop(id)["remaining_kg"]))
		saved=eye.capture_opening_checkpoint()
		check(not saved.is_empty() and eye.restore_opening_checkpoint(saved),"a half filled outcrop saves and loads")
		pass_time(6*DAY)
		check(is_equal_approx(eye.sim.get_outcrop(id)["remaining_kg"],40.0),"full after five days, and no more")
	print("ROCK_RETURNS_GODOT failures=",failures)
	quit(1 if failures else 0)
