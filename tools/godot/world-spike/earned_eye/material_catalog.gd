extends RefCounted
## D15: read-only presentation of recovered-lot status for the Materials
## module. Reuses exactly the per-lot fields Planner.prototype_goal() already
## relies on (tray_stage_count, electrical_stage_count, electrical_kind,
## electrical_qc_pass, refined_lot/refined_available_kg, phase_melted,
## intact_mass_kg, collector_available_kg, electrical_available_kg); adds no
## new simulation state and no new data source.
const Planner = preload("res://earned_eye/engineering_planner.gd")

static func row_text(record: Dictionary) -> String:
	var lot: String=String(record.get("lot",""))
	var parts: Array[String]=[lot+" | "+String(record.get("provenance","unknown provenance"))]
	if record.get("tray_stage_count",0)>0:
		parts.append("committed to tray fabrication")
	elif record.get("electrical_stage_count",0)>0:
		var kind: String=String(record.get("electrical_kind",""))
		if record.get("electrical_stage_count",0)>=3:
			parts.append("electrical QC "+("passed" if record.get("electrical_qc_pass",false) else "failed"))
		elif not kind.is_empty():
			parts.append(("qualified conductor (candidate for electrical use)" if kind=="conductor" else "qualified "+kind+" (not usable for electrical use)"))
		else:
			parts.append("electrical qualification pending")
	elif record.has("refined_lot"):
		var refined_kg: float=float(record.get("refined_available_kg",0.0))
		parts.append(("%.3f g refined feed on hand"%(1000.0*refined_kg)) if refined_kg>0.0 else "refined feed fully consumed")
	elif record.has("phase_melted"):
		parts.append("melted, not yet refined" if record["phase_melted"] else "did not melt under the available phase test")
	elif Planner.positive_value(record.get("intact_mass_kg")):
		parts.append("%.3f kg intact, not yet processed"%float(record["intact_mass_kg"]))
	else:
		parts.append("fully consumed; no remaining form")
	if Planner.positive_value(record.get("collector_available_kg")):
		parts.append("%.6f kg formed collector on hand"%float(record["collector_available_kg"]))
	if Planner.positive_value(record.get("electrical_available_kg")) and record.get("electrical_stage_count",0)>=1:
		parts.append("%.6f kg formed electrical part on hand"%float(record["electrical_available_kg"]))
	return " | ".join(parts)

static func catalog_text(records: Array) -> String:
	var physical: Array=[]
	for record in records:
		if record.get("provenance")=="physical intake receipt" and not String(record.get("lot","")).is_empty():
			physical.append(record)
	physical.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return String(a.get("lot",""))<String(b.get("lot","")))
	var lines: Array[String]=["RECOVERED MATERIAL CATALOG | %d specimen(s)"%physical.size()]
	if physical.is_empty():
		lines.append("No physically recovered specimens yet.")
	else:
		for record in physical:
			lines.append(row_text(record))
		lines.append("\"Qualified\" means native-verified for that specific use; a candidate for one route may be unusable for another. Consumed material is never resurrected; comparisons across lots with different starting conditions are not ranked here.")
	return "\n".join(lines)
