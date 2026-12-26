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
	for name in ["assemble_test_cell", "get_cell_assembly_blocker", "get_test_cells", "run_cell_step", "get_cell_step_blocker","get_energy_capacity_j","get_battery_manufacture_blocker","manufacture_battery"]:
		if not _check(sim.has_method(name), "missing native ABI " + name):
			return
	if not _check(sim.call("get_test_cells").is_empty() and not sim.call("assemble_test_cell","x","x","x","x"), "no free cell"):
		return
	var roles: PackedStringArray = ["cell-pos","cell-neg","cell-ion","cell-sep"]
	var sources: PackedStringArray = ["cast-source","awakening-specimen-08","cell-body-ion","cell-body-sep-1"]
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
	if not _check(cell["qualified_candidate"] and not sim.call("manufacture_battery",id,"missing","missing"), "qualified cell alone insufficient"):
		return
	if not _check(not sim.call("run_cell_step",id,"install_battery"), "cannot install experimental cell"):
		return
	if not _check(sim.call("detach_tool",0), "return collection tool"):
		return
	var part_lots: PackedStringArray = ["pack-conductor","pack-insulator"]
	var part_sources: PackedStringArray = ["second-low","electrical-candidate-3"]
	for i in range(2):
		if not _check(sim.call("set_joint_targets",0,0.0,0.0,0.0) and sim.call("advance_ticks",10000000), "return arm to staging"):
			return
		var w: PackedFloat64Array = sim.call("get_arm_points",0)[2]
		if not _check(sim.call("add_specimen",part_sources[i],w[0],w[1],w[2],0.06,part_lots[i],0.31) and sim.call("grasp_specimen",0,part_sources[i]), "acquire actual part feed"):
			return
		var path: Dictionary = sim.call("plan_specimen_delivery",0)
		if not _check(path.get("ok",false) and not path["waypoints"].is_empty(), "delivery path"):
			return
		for step in path["waypoints"]:
			if not _check(sim.call("set_joint_targets",0,step[0],step[1],step[2]) and sim.call("advance_ticks",10000000), "follow delivery"):
				return
		if not _check(sim.call("deliver_specimen",0) and sim.call("stage_campaign_optics",part_lots[i]) and sim.call("run_research_question",part_lots[i],"inspect")["accepted"], "deliver and inspect"):
			return
	if not _check(sim.call("attach_tool",0), "fit processing tool"):
		return
	for lot in part_lots:
		if not _check(sim.call("seat_campaign_crusher",lot) and sim.call("run_research_question",lot,"thermal")["accepted"], "thermal screen"):
			return
		for step in ["melt","refine","qualify_electrical","form_electrical","inspect_electrical"]:
			if not _check(sim.call("seat_campaign_crusher",lot) and sim.call("run_research_question",lot,step)["accepted"] and sim.call("advance_ticks",300000000), "earn part: "+step):
				return
	var conductor: String = "campaign-electrical:"+part_lots[0]
	var insulator: String = "campaign-electrical:"+part_lots[1]
	var capacity: float = sim.call("get_energy_capacity_j")
	var mass: float = 0.08+sim.call("get_inventory_kg",conductor)+sim.call("get_inventory_kg",insulator)
	energy = sim.call("get_stored_energy_j")
	if not _check(not sim.call("manufacture_battery",id,insulator,conductor) and sim.call("manufacture_battery",id,conductor,insulator), "native packaging gate"):
		return
	cell = sim.call("get_test_cells")[0]
	var module: String = cell["module_lot"]
	if not _check(cell["module_manufactured"] and not cell["module_installed"] and sim.call("get_inventory_kg",module)==mass and sim.call("get_inventory_kg",id)==0.0 and sim.call("get_inventory_kg",conductor)==0.0 and sim.call("get_inventory_kg",insulator)==0.0, "mass and module lineage"):
		return
	if not _check(sim.call("get_stored_energy_j")==energy-150.0 and sim.call("get_energy_capacity_j")==capacity, "packaging consumes energy but adds no capacity"):
		return
	var banked: String = sim.call("save_json")
	if not _check(sim.call("load_json",banked) and sim.call("save_json")==banked and sim.call("advance_ticks",16667), "banked save"):
		return
	energy = sim.call("get_stored_energy_j")
	if not _check(sim.call("run_cell_step",id,"install_battery") and sim.call("get_energy_capacity_j")==capacity+cell["module_capacity_j"] and sim.call("get_stored_energy_j")==energy-50.0, "explicit empty module installation"):
		return
	if not _check(sim.call("get_inventory_kg",module)==0.0 and not sim.call("run_cell_step",id,"install_battery") and sim.call("get_test_cells")[0]["module_installed"], "no duplicate installation"):
		return
	var installed: String = sim.call("save_json")
	if not _check(sim.call("load_json",installed) and sim.call("save_json")==installed, "installed save roundtrip"):
		return
	# Optional test evidence for the world-spike presentation regression.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--hardware-fixture-dir="):
			var directory := arg.trim_prefix("--hardware-fixture-dir=")
			for entry in [["banked.json",banked],["installed.json",installed]]:
				var output := FileAccess.open(directory.path_join(entry[0]),FileAccess.WRITE)
				if not _check(output != null,"hardware fixture output"):
					return
				output.store_string(entry[1])
				output.close()
	print("BATTERY_GODOT_PASS capacity_added_j=%.2f module_mass_kg=%.6f" % [cell["module_capacity_j"],mass])
	print("CELL_GODOT_PASS")
	quit()
