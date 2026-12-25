extends RefCounted
## Pure checks for the D11 consumption warning text.
const Consumption = preload("res://earned_eye/consumption_warnings.gd")

static func verify() -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var refine := Consumption.warning("refine", "lot-01")
	results.append({"name":"D11 refine warning names the lot and what is lost","ok":refine.begins_with("WARNING — lot-01:") and refine.contains("intact specimen")})
	var drive := Consumption.warning("install_drive", "lot-02", "solar", "Solar collector extension")
	results.append({"name":"D11 drive install warns it works against the active solar project","ok":drive.contains("solar collector") and drive.contains("works against your active project (Solar collector extension)")})
	var aligned := Consumption.warning("form_collector", "lot-02", "solar", "Solar collector extension")
	results.append({"name":"D11 step that serves the active project has no conflict note","ok":not aligned.is_empty() and not aligned.contains("works against")})
	results.append({"name":"D11 non-consuming step has no warning","ok":Consumption.warning("inspect", "lot-02").is_empty() and not Consumption.consumes("inspect")})
	results.append({"name":"D11 run label marks consuming steps but keeps the guided button name","ok":Consumption.run_label("refine").begins_with("Run selected experiment") and Consumption.run_label("refine").contains("uses up material") and Consumption.run_label("inspect")=="Run selected experiment"})
	results.append({"name":"a test that ends the untreated state says which route it closes","ok":Consumption.warning("melt","lot-03").contains("battery cell") and Consumption.run_label("crush").contains("changes the specimen")})
	results.append({"name":"the last untreated specimen is pointed out","ok":Consumption.warning("refine","lot-03","","",true).contains("last untreated") and not Consumption.warning("refine","lot-03").contains("last untreated")})
	var every_conflict_is_warned := true
	for project in Consumption.CONFLICTS:
		for step in Consumption.CONFLICTS[project]:
			every_conflict_is_warned = every_conflict_is_warned and Consumption.consumes(step)
	results.append({"name":"D11 every conflicting step also carries a warning","ok":every_conflict_is_warned})
	return results
