extends SceneTree
const Scene = preload("res://earned_eye/awakening.tscn")
var checks := 0
var failures := 0
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("SURVIVAL_ENERGY_FAIL "+label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var eye = Scene.instantiate()
	eye.running = false
	get_root().add_child(eye)
	if not eye.ready_for_boot:
		check(false,"opening boot")
		quit(1)
		return
	var t: CanvasLayer=eye.terminal
	var p: Dictionary=eye.survival_energy()
	check(p.get("generation_w")==50.0 and p.get("capacity_j")==120000.0 and p.get("reserve_j")==24000.0,"native initial fragment and charge")
	check(not eye.sim.configure_awakening_energy(),"no refill by repeated configuration")
	t.show_module("Power")
	check(t.survival_buttons.visible and t.data_label.text.contains("Total solar generation"),"Power controls and measured readout")
	check(not eye.eye_online and eye.sim.get_power_allocations()[2]==25.0,"blind CPU startup")
	t.sensor_button.pressed.emit()
	check(eye.eye_online and eye.survival_energy()["net_w"]==-25.0,"optics creates real deficit")
	var before: float=eye.sim.get_stored_energy_j()
	eye.step(0.25)
	check(eye.sim.get_stored_energy_j()<before and eye.survival_energy().has("seconds_at_current_load"),"actual drain and conditional estimate")
	t.thermal_button.pressed.emit()
	check(eye.sim.get_power_allocations()[3]==25.0,"thermal circuit command")
	t.sleep_button.pressed.emit()
	check(not eye.eye_online and eye.survival_energy()["hibernate"],"hibernate sheds native loads")
	before=eye.sim.get_stored_energy_j()
	eye.step(0.25)
	check(eye.sim.get_stored_energy_j()>before,"passive daylight recharge")
	t.cpu_button.pressed.emit()
	t.sensor_button.pressed.emit()
	check(eye.eye_online,"explicit CPU and optics restart")
	check(eye.sim.advance_ticks(160000000),"advance into authored darkness")
	eye.step(0.0)
	t.refresh()
	check(eye.survival_energy()["generation_w"]==0.0 and is_zero_approx(eye.world_sun.light_energy),"darkness removes generation and direct light")
	var saved: String=eye.sim.save_json()
	check(not saved.is_empty() and eye.sim.load_json(saved) and eye.sim.save_json()==saved,"native illumination phase and reserve persist")
	check(eye.survival_energy()["generation_w"]==0.0,"reload cannot reset daylight")
	var depleted: Dictionary=JSON.parse_string(saved)
	depleted["probes"][0]["probe"]["stored_energy_j"]=1.0
	check(eye.sim.load_json(JSON.stringify(depleted)),"test-only near-empty checkpoint")
	eye.sim.advance_ticks(1000000)
	eye.step(0.0)
	t.refresh()
	check(eye.survival_energy()["depleted"] and eye.survival_energy()["hibernate"] and not eye.eye_online,"native empty battery shuts down loads")
	check(not eye.set_survival_circuit(2,true),"no powered restart while empty")
	check(t.entries[0]["id"]=="endurance" and t.entries[0]["state"]=="CRITICAL","Fix_It prioritizes survival")
	check(eye.sim.advance_ticks(310000000),"advance to dawn")
	eye.step(0.0)
	t.refresh()
	check(eye.sim.get_stored_energy_j()>0 and eye.survival_energy()["hibernate"] and not eye.eye_online,"dawn recharges without automatic reboot")
	t.cpu_button.pressed.emit()
	t.sensor_button.pressed.emit()
	check(eye.eye_online and eye.sim.get_power_allocations()[1]==0.0,"player restarts perception without propulsion")
	# Dec 26 playtest: the goal to save power ended without a word.
	t.chosen_id="endurance"
	t.chosen_title="Save battery power"
	t.entries=t.entries.filter(func(item): return item["id"]!="endurance")
	t.close_finished_goal()
	check(t.goal_closed.contains("is done") and t.goal_closed.contains("%"),"a power goal that is met says so: "+t.goal_closed)
	eye.queue_free()
	print("SURVIVAL_ENERGY_", "PASS" if failures==0 else "FAIL"," checks=",checks)
	quit(0 if failures==0 else 1)
