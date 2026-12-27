extends "res://earned_eye/test_guided_start.gd"
## A player who starts a new game (or opens a save), picks one project in
## Engineering and then does only what the NEXT card says, until it is finished:
##   -- --project=<id> [--from-save=<file>] [--resume]
## With --resume the game is saved, started again and loaded every few steps.
## The card must never repeat itself without progress, name a dead end or run
## the battery flat.
const PLAN_STEPS := 420

func known(key: String) -> bool:
	return eye.sim.get_research_knowledge().any(func(record): return record.has(key))

## What the player set out to have, read from the simulation and not from the plan.
func finished(project: String) -> bool:
	match project:
		"arm": return bool(eye.sim.get_fabricator("crash-fab-1").get("starboard_arm",false))
		"battery": return eye.sim.get_test_cells().any(func(cell): return bool(cell.get("module_installed",false)))
		"solar": return int(power("collector_mounts_used"))>=int(power("collector_mounts"))
		"propulsion": return power("drive_force_n")>0.0
		"instrument:metrology": return known("density_proxy_kg_m3")
		"instrument:xrf": return known("xrf_scan_tick")
		"instrument:fragments": return known("fragment_screen_tick")
		"instrument:higher_load": return eye.sim.get_research_knowledge().any(func(record): return maxf(float(record.get("fracture_at_n",0.0)),float(record.get("no_fracture_at_n",0.0)))>750.0)
		"instrument:burn": return known("reaction_test_tick")
		"acoustics": return known("tap_test_tick")
	fail("unknown project "+project)
	return true

## The cell lab: a careful player fills in the four the tests suggest, tries
## them dry and seals them; every other step is the button that has the focus.
func obey(module: String, said: String) -> String:
	if module!="cell_step":
		return super.obey(module,said)
	var lab=t.cell_lab
	if "Assemble" in said and not lab.assembly_button.disabled:
		if not lab.use_best_button.disabled:
			lab.use_best_button.pressed.emit()
		if not lab.trial_button.disabled:
			lab.trial_button.pressed.emit()
		lab.assembly_button.pressed.emit()
		return "assembled: "+lab.last_result
	return press_focused()

func run() -> void:
	root.size=Vector2i(1280,720)
	eye=Scene.instantiate()
	eye.running=false
	root.add_child(eye)
	await process_frame
	await process_frame
	t=eye.terminal
	r=t.recovery
	var project:=""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--from-save=") and not eye.restore_opening_checkpoint(FileAccess.get_file_as_string(argument.get_slice("=",1))):
			fail("cannot load the save")
		if argument.begins_with("--project="):
			project=argument.get_slice("=",1)
	var resuming:="--resume" in OS.get_cmdline_user_args()
	var talk:="--talk" in OS.get_cmdline_user_args()
	var recent: Array[String]=[]
	var steps:=0
	while failures==0 and not finished(project):
		steps+=1
		if steps>PLAN_STEPS:
			fail("%s is not finished after %d steps"%[project,PLAN_STEPS])
			break
		t.menu.show()
		t.chosen_id=project
		t.refresh()
		var unclear: Array[String]=Stages.audit(t.entries,t.latest_snapshot)
		if not unclear.is_empty():
			fail("step %d, Engineering: %s"%[steps,"; ".join(unclear)])
			break
		var said: String=t.guidance.text
		var module: String=t.guidance_state()["module"]
		if t.guidance_button.disabled or not "NEXT" in said:
			fail("step %d leads nowhere: %s"%[steps,said])
			break
		t.guidance_button.pressed.emit()
		for frame in 3:
			t.refresh()
			await process_frame
		if not on_screen(module):
			fail("step %d opens %s with its button out of view: %s"%[steps,module,said])
			break
		if module=="goal_research" and not t.sample_picker.get_item_text(0).begins_with("NEEDED NOW: "):
			fail("step %d needs a sample that is not first in the list: %s"%[steps,t.sample_picker.get_item_text(0)])
		var did:=obey(module,said)
		settle(1.0)
		if talk:
			print("%d [%s] %s -> %s"%[steps,module,said.replace("\n"," / "),did])
		recent.append(said+did)
		if recent.size()>30:
			recent.pop_front()
		if not module in ["view","Observe"] and recent.count(said+did)>=REPEATS+2:
			fail("step %d goes round in circles, did '%s': %s"%[steps,did,said])
			break
		if resuming and steps%SAVE_EVERY==0 and not await resume(steps):
			break
	if failures==0 and project=="arm":
		t.refresh()
		if not t.chosen_id.is_empty() or not "Your goal \"Manipulator recovery\" is done" in t.guidance.text or not "NEXT" in t.guidance.text:
			fail("the repaired arm does not lead on: "+t.guidance.text)
	if lowest_j<=1.0:
		fail("following the card ran the battery flat")
	print("PLAN_WALK_","PASS" if failures==0 else "FAIL"," project=",project," steps=",steps," loads=",loads," lowest_kj=%.1f"%(lowest_j/1000.0))
	eye.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
