extends RefCounted
## D15: a read-only catalog of physical receipts and current inventory.
## Filters select observed evidence, never infer chemistry or grant a recipe.
const Planner = preload("res://earned_eye/engineering_planner.gd")
const FILTER_KEYS := ["all","electrical","thermal","mechanical","stock"]
const FILTER_LABELS := ["All recovered","Electrical evidence","Thermal / phase evidence","Mechanical / density evidence","Available stock"]
const DERIVED_FORMS := [
	["fragment_lot","Fragments"],["fragment_fine_lot","Fine fraction"],["fragment_coarse_lot","Coarse fraction"],
	["fine_coupon_lot","Fine coupon"],["coarse_coupon_lot","Coarse coupon"],["cast_lot","Cast"],
	["refined_lot","Refined feed"],["residue_lot","Residue"],["tray_lot","Tray"],["electrical_lot","Electrical part"],["collector_lot","Collector"]
]

static func value_text(value: Variant, unit: String, scale: float=1.0) -> String:
	return "%.3f %s"%[float(value)*scale,unit] if Planner.known_number(value) else "UNKNOWN"

static func signed_value_text(value: Variant, unit: String) -> String:
	return "%+.3f %s"%[float(value),unit] if (value is int or value is float) and is_finite(float(value)) else "UNKNOWN"

## Stage 1 is a refined-contact qualification, stage 2 forms a part,
## and only stage 3 records the native part QC outcome.
static func electrical_qc_status(record: Dictionary) -> String:
	if int(record.get("electrical_stage_count",0))<3:
		return "not yet recorded"
	if not record.get("electrical_qc_pass") is bool:
		return "UNKNOWN"
	return "passed" if record["electrical_qc_pass"] else "failed"

static func row_text(record: Dictionary) -> String:
	var lot: String=String(record.get("lot",""))
	var parts: Array[String]=[lot+" | "+String(record.get("provenance","unknown provenance"))]
	if record.get("tray_stage_count",0)>0:
		parts.append("committed to tray fabrication")
	elif record.get("electrical_stage_count",0)>0:
		var kind: String=String(record.get("electrical_kind",""))
		if record.get("electrical_stage_count",0)>=3:
			parts.append("electrical QC "+electrical_qc_status(record))
		elif not kind.is_empty():
			parts.append("qualified conductor (conduction candidate)" if kind=="conductor" else "qualified insulator (insulation candidate, not a conductor)" if kind=="insulator" else "neither conductor nor insulator qualified")
		else:
			parts.append("electrical qualification pending")
	elif record.has("refined_lot"):
		var refined: Variant=record.get("refined_available_kg")
		parts.append("refined feed on hand UNKNOWN" if not Planner.known_number(refined) else (("%.3f g refined feed on hand"%(1000.0*float(refined))) if float(refined)>0.0 else "refined feed fully consumed"))
	elif record.has("phase_melted"):
		parts.append("melted, not yet refined" if record["phase_melted"] else "did not melt under the available phase test")
	elif Planner.positive_value(record.get("intact_mass_kg")):
		parts.append("%.3f kg intact, not yet processed"%float(record["intact_mass_kg"]))
	elif Planner.known_number(record.get("intact_mass_kg")):
		parts.append("no original mass on hand; see descendants")
	else:
		parts.append("available original mass UNKNOWN")
	if Planner.positive_value(record.get("collector_available_kg")):
		parts.append("%.6f kg formed collector on hand"%float(record["collector_available_kg"]))
	if Planner.positive_value(record.get("electrical_available_kg")) and record.get("electrical_stage_count",0)>=1:
		parts.append("%.6f kg formed electrical part on hand"%float(record["electrical_available_kg"]))
	return " | ".join(parts)

## Mine slice 2: evidence categories. Each tag names the measurement behind
## it; a lot with no qualifying measurement is "Untested". Tags are screening
## classes for sorting, not chemistry or engineering qualification.
const HARD_N := 750.0
static func categories(record: Dictionary) -> Array[String]:
	var tags: Array[String]=[]
	var kind: String=String(record.get("electrical_kind",""))
	if int(record.get("electrical_stage_count",0))>0 and kind in ["conductor","insulator"]:
		tags.append(kind.capitalize()+" (refined qualification; QC "+electrical_qc_status(record)+")")
	elif int(record.get("electrical_stage_count",0))>0 and kind=="neither":
		tags.append("Neither conductor nor insulator qualified")
	elif Planner.known_number(record.get("resistance_ohm")):
		var ohm:=float(record["resistance_ohm"])
		tags.append("Conductor candidate" if ohm<=1.0 else "Insulator candidate" if ohm>=1.0e6 else "Resistive")
	if Planner.known_number(record.get("no_fracture_at_n")) and float(record["no_fracture_at_n"])>=HARD_N:
		tags.append("Hard (drill-bit grade)")
	elif Planner.known_number(record.get("fracture_at_n")):
		tags.append("Brittle (broke at %.0f N)"%float(record["fracture_at_n"]))
	if record.get("phase_melted") is bool:
		tags.append("Meltable" if record["phase_melted"] else "Refractory under test")
	if tags.is_empty():
		tags.append("Untested")
	return tags

## Cut samples, test portions and drilled rock from one outcrop are the same material.
static func source_rock(record: Dictionary) -> String:
	var source: String=String(record.get("source_body_id",""))
	var cut:=source.find(":cut-")
	if cut<0:
		cut=source.find(":portion-")
	return source.substr(0,cut) if cut>=0 else source

static func has_stock(record: Dictionary) -> bool:
	for field in ["intact_mass_kg","refined_available_kg","collector_available_kg","electrical_available_kg","fragment_mass_kg","cast_mass_kg"]:
		if Planner.positive_value(record.get(field)):
			return true
	for form in record.get("catalog_lineage",[]):
		if Planner.positive_value(form.get("available_kg")):
			return true
	return false

static func matches_filter(record: Dictionary, filter: String) -> bool:
	match filter:
		"all": return true
		"electrical":
			return Planner.known_number(record.get("resistance_ohm")) or Planner.known_number(record.get("refined_resistance_ohm")) or Planner.known_number(record.get("electrical_qc_ohm")) or record.has("bias_pulse_tick") or Planner.known_number(record.get("pv_loaded_voltage_v"))
		"thermal":
			return Planner.known_number(record.get("temperature_rise_k")) or record.get("phase_melted") is bool
		"mechanical":
			return Planner.known_number(record.get("fracture_at_n")) or Planner.known_number(record.get("no_fracture_at_n")) or Planner.known_number(record.get("density_proxy_kg_m3")) or Planner.known_number(record.get("tray_deflection_mm"))
		"stock": return has_stock(record)
	return false

static func measurement_lines(record: Dictionary) -> Array[String]:
	var lines: Array[String]=[]
	if record.has("source_body_id"):
		lines.append("Source: "+String(record["source_body_id"]))
	lines.append("Category: "+", ".join(categories(record)))
	lines.append("Recovered originally: %s | original stock now: %s"%[value_text(record.get("collected_mass_kg"),"g",1000.0),value_text(record.get("intact_mass_kg"),"g",1000.0)])
	var electrical: String=value_text(record.get("resistance_ohm"),"ohm")
	lines.append("Electrical screen: %s at %s (two-terminal contact resistance; not bulk conductivity)"%[electrical,value_text(record.get("test_voltage_v"),"V")] if electrical!="UNKNOWN" else "Electrical screen: UNKNOWN")
	if record.has("electrical_kind"):
		lines.append("Refined electrical qualification: %s | resistance %s | QC %s | formed part now %s"%[
			String(record["electrical_kind"]),value_text(record.get("refined_resistance_ohm"),"ohm"),
			electrical_qc_status(record),
			value_text(record.get("electrical_available_kg"),"g",1000.0)])
	if record.has("bias_pulse_tick"):
		lines.append("Bias pulse: %s | positive %s | negative %s | relaxation %s (screening only)"%[value_text(record.get("bias_pulse_voltage_v"),"V"),signed_value_text(record.get("bias_pulse_positive_microamp"),"µA"),signed_value_text(record.get("bias_pulse_negative_microamp"),"µA"),value_text(record.get("bias_pulse_relaxation_mv"),"mV")])
	if Planner.known_number(record.get("pv_loaded_voltage_v")):
		lines.append("Photovoltaic screening: %s | %s at modeled 1000 W/m² and 10 ohm load (not installed output)"%[value_text(record.get("pv_loaded_voltage_v"),"V"),value_text(record.get("pv_loaded_current_a"),"A")])
	var pulse: Dictionary=record.get("catalog_thermal_receipt",{})
	if Planner.known_number(pulse.get("temperature_rise_k")):
		lines.append("Thermal pulse: rise %s | initial %s | tested mass %s | heat input %s"%[value_text(pulse.get("temperature_rise_k"),"K"),value_text(pulse.get("initial_temperature_k"),"K"),value_text(pulse.get("mass_kg"),"g",1000.0),value_text(pulse.get("heat_input_j"),"J")])
	else:
		lines.append("Thermal pulse: %s"%("rise "+value_text(record.get("temperature_rise_k"),"K")+"; test conditions unavailable" if Planner.known_number(record.get("temperature_rise_k")) else "UNKNOWN"))
	if record.get("phase_melted") is bool:
		lines.append("Phase: %s at peak %s | input %s"%["melted / resolidified" if record["phase_melted"] else "no melting observed",value_text(record.get("phase_peak_k"),"K"),value_text(record.get("phase_input_j"),"J")])
	else:
		lines.append("Phase: UNKNOWN")
	var mechanical: Array[String]=[]
	if Planner.known_number(record.get("no_fracture_at_n")):
		mechanical.append("no fracture at "+value_text(record["no_fracture_at_n"],"N"))
	if Planner.known_number(record.get("fracture_at_n")):
		mechanical.append("fracture at "+value_text(record["fracture_at_n"],"N"))
	lines.append("Mechanical: "+("; ".join(mechanical) if not mechanical.is_empty() else "UNKNOWN")+" | apparent density: "+value_text(record.get("density_proxy_kg_m3"),"kg/m³"))
	if Planner.known_number(record.get("tray_deflection_mm")):
		lines.append("Tray proof: deflection %s | %s"%[value_text(record["tray_deflection_mm"],"mm"),"passed" if record.get("tray_proof_pass",false) else "failed"])
	if record.has("refined_lot"):
		lines.append("Refinement: historically retained %s | residue produced %s | refined purity %s | refined stock now %s"%[value_text(record.get("refined_mass_kg"),"g",1000.0),value_text(record.get("residue_mass_kg"),"g",1000.0),value_text(record.get("refined_purity"),"%",100.0),value_text(record.get("refined_available_kg"),"g",1000.0)])
	for form in record.get("catalog_lineage",[]):
		lines.append("%s (%s): %s in inventory"%[form["label"],form["lot"],value_text(form.get("available_kg"),"g",1000.0)])
	if not has_stock(record) and Planner.known_number(record.get("intact_mass_kg")):
		lines.append("No recorded stock on hand; historical observations remain. Installed parts are not inventory.")
	return lines

static func bulk_lines(bulk: Array, physical: Array, drill_bit: String) -> Array[String]:
	var lines: Array[String]=[]
	if not drill_bit.is_empty():
		lines.append("DRILL BIT: ground from %s; that lot's mass is now the bit, not stock."%drill_bit)
	for rock in bulk:
		var tested: Array[String]=[]
		var tags: Array[String]=[]
		for record in physical:
			if source_rock(record)==String(rock["source"]):
				tested.append(String(record.get("lot","")))
				for tag in categories(record):
					if tag!="Untested" and not tags.has(tag):
						tags.append(tag)
		lines.append("BULK ROCK | %s | %s in storage | %s in the cache | %s drilled | %s left in place"%[String(rock["label"]),value_text(rock.get("stock_kg"),"kg"),value_text(rock.get("cached_kg",0.0),"kg"),value_text(rock.get("drilled_kg"),"kg"),value_text(rock.get("remaining_kg"),"kg")])
		lines.append("Same material as its cut samples and test portions%s. Category: %s"%[(" ("+", ".join(tested)+")") if not tested.is_empty() else "",", ".join(tags) if not tags.is_empty() else "Untested; bank and test a cut sample or test portion"])
	return lines

static func catalog_text(records: Array, filter: String="all", bulk: Array=[], drill_bit: String="") -> String:
	var physical: Array=[]
	for record in records:
		if record.get("provenance")=="physical intake receipt" and not String(record.get("lot","")).is_empty():
			physical.append(record)
	physical.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return String(a.get("lot",""))<String(b.get("lot","")))
	var lines: Array[String]=["RECOVERED MATERIAL CATALOG | %d specimen(s)"%physical.size()]
	var rock:=bulk_lines(bulk,physical,drill_bit)
	if not rock.is_empty() and filter in ["all","stock"]:
		lines.append("")
		lines.append_array(rock)
	var matched:=0
	for record in physical:
		if not matches_filter(record,filter):
			continue
		matched+=1
		lines.append("")
		lines.append(row_text(record))
		lines.append_array(measurement_lines(record))
	if physical.is_empty():
		lines.append("No physically recovered specimens yet.")
	elif matched==0:
		lines.append("No recovered specimens match this filter. Unknown properties do not demonstrate suitability or unsuitability.")
	lines.append("")
	lines.append("Showing %d of %d physical receipts.\nScreenings are not engineering qualification. Compare like test conditions and geometry; thermal input and sample mass differ. No automatic ranking or material identity inferred."%[matched,physical.size()])
	return "\n".join(lines)
