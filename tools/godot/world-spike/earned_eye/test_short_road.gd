extends "res://earned_eye/test_guided_start.gd"
## The parts of the short road to orbit (docs/TWO_HOURS_TO_ORBIT.md) that a
## person got stuck in, each from a save the automatic new game made there.
const STRIP_SAVE := "res://earned_eye/strip_save.json"   # the thruster is fitted, the wreck still whole
const TANK_SAVE := "res://earned_eye/tank_save.json"     # every launch part cast, the tank empty

func load_save(text: String, what: String) -> bool:
	if not eye.restore_opening_checkpoint(text):
		fail("cannot load the save: "+what)
		return false
	eye.route_optical_power(true)
	t.menu.show()
	t.refresh()
	return true

## Does what the NEXT card says until `done`, and answers how many presses it took.
func follow(limit: int, done: Callable) -> int:
	var presses:=0
	while failures==0 and not done.call():
		presses+=1
		if presses>limit:
			fail("not there after %d steps: %s"%[limit,t.guidance.text])
			break
		t.menu.show()
		t.refresh()
		var said: String=t.guidance.text
		var module: String=t.guidance_state()["module"]
		if t.guidance_button.disabled:
			fail("a dead button: "+said)
			break
		t.guidance_button.pressed.emit()
		for frame in 3:
			t.refresh()
			await process_frame
		if not on_screen(module):
			fail("%s opens with its button out of view: %s"%[module,said])
			break
		print("  %d [%s] %s -> %s"%[presses,module,said.replace("\n"," / "),obey(module,said)])
		settle(1.0)
	return presses

func sections_left() -> int:
	return eye.sim.get_flight_core()["sections"].filter(func(one): return not one["stripped"]).size()

func run() -> void:
	root.size=Vector2i(1280,720)
	eye=Scene.instantiate()
	eye.running=false
	root.add_child(eye)
	await process_frame
	await process_frame
	t=eye.terminal
	r=t.recovery

	# One press sheds all the dead weight: the arm goes on to the next section by
	# itself and sleeps when the battery runs low.
	if load_save(FileAccess.get_file_as_string(STRIP_SAVE),"the whole wreck"):
		await follow(60,func(): return not String(eye.sim.get_flight_core().get("cutting","")).is_empty())
		if sections_left()!=3:
			fail("the save should start with all three sections on: %d left"%sections_left())
		for i in 8000:
			if sections_left()==0 or failures>0:
				break
			eye.step(0.5)
		if sections_left()>0:
			fail("one press leaves %d sections on: %s"%[sections_left(),r.message])

	# Scrap nobody needs stays on board. In the hearth it would keep the ice out,
	# and the card would ask for rock for ever (a real playtest, Dec 26).
	var text:=FileAccess.get_file_as_string(TANK_SAVE)
	var extra:=text.replace('\\"metal:hull-alloy\\":','\\"scrap:hull\\": 5.0, \\"metal:hull-alloy\\":')
	extra=extra.replace('\\"main-tankage\\": 54','\\"main-tankage\\": 59')   # it was cut from the tank
	extra=extra.replace('storage_used_kg\\": 4.39','storage_used_kg\\": 9.39')
	# Written the way the game writes it, or the save is refused as tampered with.
	var data: Dictionary=JSON.parse_string(extra)
	var clean=ClassDB.instantiate("EverwardSim")
	if clean.load_json(data["native"]):
		data["native"]=clean.save_json()
	extra=JSON.stringify(data)
	if not extra.contains("scrap:hull"):
		fail("the save has no metal to put scrap beside")
	if failures==0 and load_save(extra,"scrap left over"):
		if float(r.salvage_info()["scrap_kg"])<4.9:
			fail("the scrap is not on board")
		var order: Dictionary=r.furnace_order(r.furnace_info())
		if order["job"]!="furnace_service":
			fail("leftover scrap goes into the hearth before the ice: "+str(order))
		var had:=float(eye.sim.get_flight_readiness()["propellant_kg"])
		await follow(25,func(): return float(eye.sim.get_flight_readiness()["propellant_kg"])>had+20.0)
		if float(r.salvage_info()["scrap_kg"])<4.9:
			fail("the leftover scrap was melted anyway")

	print("SHORT_ROAD_","PASS" if failures==0 else "FAIL")
	eye.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
