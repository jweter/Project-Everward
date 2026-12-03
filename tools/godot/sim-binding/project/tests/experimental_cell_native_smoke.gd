extends SceneTree
# Genesis III/7: integrated native extension regression. Every specimen is
# acquired through the real grasp/delivery loop; no developer fixture or free
# inventory and no experimental load returns energy to the probe.
func _check(ok: bool, reason: String) -> bool:
	if not ok:
		printerr("CELL_GODOT_FAIL: " + reason)
		quit(1)
	return ok

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	if not _check(ClassDB.class_exists("EverwardSim"), "GDExtension not registered"):
		return
	var sim: Object = ClassDB.instantiate("EverwardSim")
	for name in ["assemble_test_cell", "get_cell_assembly_blocker", "get_test_cells", "run_cell_step", "get_cell_step_blocker"]:
		if not _check(sim.has_method(name), "missing native ABI " + name):
			return
	if not _check(sim.call("get_test_cells").is_empty() and not sim.call("assemble_test_cell","x","x","x","x"), "no free cell"):
		return
	var roles: PackedStringArray = ["cell-pos","cell-neg","cell-ion","cell-sep"]
	var sources: PackedStringArray = ["cell-body-pos","cell-body-neg","cell-body-ion","cell-body-sep"]
	if not _check(sim.call("toggle_arm",0) and sim.call("advance_ticks",5000000), "deploy physical collection arm"):
		return
	if not _check(sim.call("allocate_power",0,50.0) and sim.call("allocate_power",2,25.0) and sim.call("allocate_power",3,25.0), "allocate real instrument power"):
		return
	for i in range(4):
		if not _check(sim.call("set_joint_targets",0,0.0,0.0,0.0) and sim.call("advance_ticks",10000000), "return arm to staging"):
			return
		var w: PackedFloat64Array = sim.call("get_arm_points",0)[2]
		if not _check(sim.call("add_specimen",sources[i],w[0],w[1],w[2],0.06,roles[i],0.42), "physical specimen registration"):
			return
		if not _check(sim.call("grasp_specimen",0,sources[i]), "physical grasp"):
			return
		var path: Dictionary = sim.call("plan_specimen_delivery",0)
		if not _check(path.get("ok",false) and not path["waypoints"].is_empty(), "physical delivery path"):
			return
		for step in path["waypoints"]:
			if not _check(sim.call("set_joint_targets",0,step[0],step[1],step[2]) and sim.call("advance_ticks",10000000), "follow delivery waypoints"):
				return
		if not _check(sim.call("deliver_specimen",0), "physical delivery receipt"):
			return
		if not _check(sim.call("stage_campaign_optics",roles[i]) and sim.call("run_research_question",roles[i],"inspect")["accepted"], "physical optical evidence"):
			return
	if not _check(not sim.call("assemble_test_cell",roles[0],roles[1],roles[2],roles[3]), "do not shortcut screening"):
		return
	if not _check(sim.call("attach_tool",0), "contact fixture attached"):
		return
	for lot in roles:
		for step in ["electrical","thermal","bias_pulse"]:
			if not _check(sim.call("seat_campaign_crusher",lot), "seat contact fixture " + step):
				return
			if not _check(sim.call("run_research_question",lot,step)["accepted"], "genuine screening " + step):
				return
	if not _check(not sim.call("assemble_test_cell",roles[0],roles[0],roles[2],roles[3]), "distinct roles required"):
		return
	var energy: float = sim.call("get_stored_energy_j")
	if not _check(sim.call("assemble_test_cell",roles[0],roles[1],roles[2],roles[3]), "assembled cell"):
		return
	if not _check(sim.call("get_stored_energy_j") == energy-80.0 and abs(sim.call("get_inventory_kg","campaign-cell:"+roles[0])-.08)<0.000001, "native energy and mass conservation"):
		return
	var id: String = "campaign-cell:"+roles[0]
	var assembled: String = sim.call("save_json")
	if not _check(not assembled.is_empty() and sim.call("load_json",assembled) and sim.call("save_json")==assembled, "assembled save roundtrip"):
		return
	if not _check(sim.call("advance_ticks",16667) and sim.call("run_cell_step",id,"measure"), "voltage and internal load test"):
		return
	for cycle in range(2):
		if not _check(sim.call("advance_ticks",16667), "advance before charging"):
			return
		energy = sim.call("get_stored_energy_j")
		if not _check(sim.call("run_cell_step",id,"charge") and sim.call("get_stored_energy_j") == energy-200.0, "charge consumes source energy"):
			return
		var charged: String = sim.call("save_json")
		if not _check(sim.call("load_json",charged) and sim.call("save_json")==charged, "charged save roundtrip"):
			return
		if not _check(sim.call("advance_ticks",16667), "advance before discharge"):
			return
		energy = sim.call("get_stored_energy_j")
		if not _check(sim.call("run_cell_step",id,"discharge") and sim.call("get_stored_energy_j")==energy, "load output not returned to spacecraft"):
			return
	if not _check(sim.call("advance_ticks",16667) and sim.call("run_cell_step",id,"thermal"), "thermal stability test"):
		return
	var cell: Dictionary = sim.call("get_test_cells")[0]
	if not _check(cell["cycles"] == 2 and cell["thermal_tested"] and not cell["charged"] and cell["buffered_j"]==0.0 and cell["charge_input_j"]==400.0, "bounded two-cycle evidence"):
		return
	if not _check(cell.has("qualified_candidate") and cell["load_output_j"]>0 and cell["load_output_j"]<=cell["charge_input_j"], "no fabricated battery capacity"):
		return
	var final_save: String = sim.call("save_json")
	if not _check(sim.call("load_json",final_save) and sim.call("save_json")==final_save and sim.call("get_test_cells").size()==1, "completed saved cell"):
		return
	print("CELL_GODOT_PASS")
	quit()
