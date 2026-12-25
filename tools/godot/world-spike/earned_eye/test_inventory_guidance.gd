extends SceneTree
const Planner = preload("res://earned_eye/engineering_planner.gd")

func _initialize() -> void:
	var lot := {"lot":"crash-crag-j-portion-01","provenance":"physical intake receipt","collected_mass_kg":0.1,"intact_mass_kg":0.1,"optical_observation":true,"resistance_ohm":1.0}
	var gate := {"id":"thermal","state":"blocked","explanation":"sample not in inventory"}
	if not Planner.research_project(lot,[gate]).is_empty():
		quit(1)
		return
	gate.explanation = "Powered computation and thermal circuits required"
	if Planner.research_project(lot,[gate]).get("question_id") != "thermal":
		quit(2)
		return
	print("Inventory guidance PASS")
	quit(0)
