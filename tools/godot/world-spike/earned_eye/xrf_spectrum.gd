extends Control
# Three discrete diagnostic channels only; no interpolated or measured continuum.
var channels: Array[Dictionary]=[]
var scope: String=""
const SYMBOLS=["Fe","Cu","Zn"]
const ENERGIES=[6.40,8.05,8.64]
const V2_SYMBOLS=["Ti","Mn","Fe","Ni","Cu","Zn"]
const V2_ENERGIES=[4.51,5.90,6.40,7.48,8.05,8.64]
const ELEMENT_NAMES={"Ti":"Titanium","Mn":"Manganese","Fe":"Iron","Ni":"Nickel","Cu":"Copper","Zn":"Zinc"}

func _ready() -> void:
	custom_minimum_size=Vector2(0,144)
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	mouse_filter=Control.MOUSE_FILTER_IGNORE

static func validated_channels(record: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary]=[]
	var tick: Variant=record.get("xrf_scan_tick")
	var data: Variant=record.get("xrf_channels")
	var delivery: Variant=record.get("delivery_tick")
	if String(record.get("lot","")).is_empty() or String(record.get("source_body_id","")).is_empty() or not delivery is int or delivery<0 or not tick is int or tick<delivery:
		return result
	var version: Variant=record.get("xrf_model_version")
	if not version is int or version not in [1,2]:
		return result
	var symbols: Array=V2_SYMBOLS if version==2 else SYMBOLS
	var energies: Array=V2_ENERGIES if version==2 else ENERGIES
	if record.get("provenance")!="physical intake receipt" or not tick is int or tick<=0 or record.get("xrf_scan_scope") not in ["intact","fragments"] or not data is Array or data.size()!=symbols.size():
		return result
	for i in range(symbols.size()):
		if not data[i] is Dictionary:
			return []
		var row: Dictionary=data[i]
		var e: Variant=row.get("energy_kev")
		var count: Variant=row.get("counts")
		if row.get("element")!=symbols[i] or not (e is float or e is int) or not is_finite(float(e)) or not is_equal_approx(float(e),energies[i]) or not count is int or count<0 or count>1000:
			return []
		result.append({"element":symbols[i],"energy_kev":energies[i],"counts":count})
	return result

# Compare earned evidence by element; absent channels are not zero counts.
static func comparison_text(left: Dictionary,right: Dictionary) -> String:
	if String(left.get("lot","")).is_empty() or left.get("lot")==right.get("lot"):
		return ""
	var a:=validated_channels(left)
	var b:=validated_channels(right)
	if a.is_empty() or b.is_empty():
		return "XRF comparison: UNKNOWN until both specimens have earned scans."
	var lines: Array[String]=["XRF diagnostic counts (A / B) | modeled v%d / v%d"%[left["xrf_model_version"],right["xrf_model_version"]],
		"Acquired form: "+String(left["xrf_scan_scope"])+" / "+String(right["xrf_scan_scope"])]
	var av: Dictionary={}
	var bv: Dictionary={}
	for row in a:
		av[row["element"]]=row["counts"]
	for row in b:
		bv[row["element"]]=row["counts"]
	for symbol in V2_SYMBOLS:
		if av.has(symbol) or bv.has(symbol):
			lines.append("%s: %s / %s"%[symbol,str(av[symbol]) if av.has(symbol) else "UNKNOWN",str(bv[symbol]) if bv.has(symbol) else "UNKNOWN"])
	if left["xrf_scan_scope"]!=right["xrf_scan_scope"]:
		lines.append("Different specimen forms; preparation and geometry can confound counts.")
	lines.append("Counts are not concentrations or proof of enrichment, purity, or compound identity.")
	return "\n".join(lines)

# The native reference check is a separate earned receipt, not a certified calibration.
static func reference_summary(record: Dictionary) -> String:
	var install: Variant=record.get("xrf_install_tick")
	if record.get("provenance")!="physical intake receipt" or not install is int or install<=0:
		return ""
	var tick: Variant=record.get("xrf_calibration_tick")
	var peaks: Variant=record.get("xrf_reference_kev")
	if tick==null:
		return "Reference check required. Installation alone does not establish analytical readiness."
	if not tick is int or tick<install or not peaks is PackedFloat64Array or peaks.size()!=2 or not is_equal_approx(peaks[0],6.40) or not is_equal_approx(peaks[1],8.05):
		return "Reference receipt unavailable or invalid."
	return "Synthetic energy-axis reference: Fe %.2f keV | Cu %.2f keV | recorded tick %d.\nNot concentration calibration; no certified standard, matrix correction or uncertainty estimate."%[peaks[0],peaks[1],tick]

static func energy_preview(id: String,state: String,reserve: Variant) -> String:
	var costs: Dictionary={"install_xrf":500.0,"calibrate_xrf":100.0,"scan_xrf":150.0}
	if not costs.has(id) or state not in ["ready","blocked"]:
		return ""
	var cost: float=costs[id]
	if not (reserve is float or reserve is int) or not is_finite(float(reserve)) or reserve<0.0:
		return "Transaction: %.0f J | current reserve unknown."%cost
	if float(reserve)<cost:
		return "Transaction: %.0f J | reserve %.1f J | shortfall %.1f J. Native gates apply."%[cost,reserve,cost-reserve]
	return "Transaction: %.0f J | reserve after transaction %.1f J (excludes other loads and charging). Native gates apply."%[cost,float(reserve)-cost]

static func receipt_feedback(id: String,lot: String,records: Array) -> String:
	var fields: Dictionary={"install_xrf":"xrf_install_tick","calibrate_xrf":"xrf_calibration_tick","scan_xrf":"xrf_scan_tick"}
	var labels: Dictionary={"install_xrf":"XRF installation","calibrate_xrf":"XRF synthetic reference check","scan_xrf":"XRF diagnostic spectrum"}
	if not fields.has(id):
		return ""
	for record in records:
		if record.get("provenance")!="physical intake receipt" or record.get("lot")!=lot:
			continue
		var tick: Variant=record.get(fields[id])
		if tick is int and tick>0:
			return "Recorded: %s | %s | tick %d."%[labels[id],lot,tick]
	return "Native command accepted; XRF receipt not yet visible. Do not infer completion."

static func scope_summary(record: Dictionary,current_mass: Variant) -> String:
	if validated_channels(record).is_empty():
		return ""
	var mass: Variant=record.get("collected_mass_kg")
	if not (mass is int or mass is float) or not is_finite(float(mass)) or mass<=0.0:
		return ""
	var lines: Array[String]=["Specimen "+String(record["lot"])+" | source "+String(record["source_body_id"]),
		"Acquired "+String(record["xrf_scan_scope"])+" | %.6f kg original | scan tick %d"%[mass,record["xrf_scan_tick"]]]
	if not (current_mass is int or current_mass is float) or not is_finite(float(current_mass)) or current_mass<0.0:
		lines.append("Current matching-form inventory: UNKNOWN.")
	else:
		lines.append("Current matching-form inventory: %.6f kg."%current_mass)
		if not is_equal_approx(float(current_mass),float(mass)):
			lines.append("Historical scope only; processed or missing material cannot inherit this spectrum.")
	return "\n".join(lines)

static func catalog_text(records: Array) -> String:
	var entries: Array[String]=[]
	for record in records:
		var measured:=validated_channels(record)
		if measured.is_empty():
			continue
		entries.append("%s | %s | model v%d | %d channels | tick %d"%[record["lot"],record["xrf_scan_scope"],record["xrf_model_version"],measured.size(),record["xrf_scan_tick"]])
	entries.sort()
	var lines: Array[String]=["EARNED XRF EVIDENCE | %d specimen scans"%entries.size()]
	if entries.is_empty():
		lines.append("No verified specimen spectra recorded.")
	else:
		lines.append_array(entries)
		lines.append("Select a specimen in Research to inspect its recorded channel counts. No concentration or chemical identity inferred.")
	return "\n".join(lines)

static func report_text(record: Dictionary) -> String:
	var measured:=validated_channels(record)
	if measured.is_empty():
		return ""
	var mass: Variant=record.get("collected_mass_kg")
	if not (mass is float or mass is int) or not is_finite(float(mass)) or mass<=0.0:
		return ""
	var lines: Array[String]=["XRF — X-RAY FLUORESCENCE SPECTROSCOPY",
		"%s | source %s | %s | %.6f kg"%[record["lot"],record["source_body_id"],record["xrf_scan_scope"],mass],
		"Model v%d | scan tick %d | 150 J, nondestructive."%[record["xrf_model_version"],record["xrf_scan_tick"]],
		"Characteristic K-alpha energy (keV) / fictional channel counts"]
	for peak in measured:
		lines.append("%s (%s): %.2f keV / %d counts"%[ELEMENT_NAMES[peak["element"]],peak["element"],peak["energy_kev"],peak["counts"]])
	lines.append("Synthetic energy-axis reference only. No validated detection limit, uncertainty interval or concentration calibration. Low or zero counts do not prove absence. Geometry and matrix effects are not resolved. Compound identity and unmodeled elements remain unknown.")
	return "\n".join(lines)

func present(record: Dictionary) -> void:
	var next:=validated_channels(record)
	var next_scope: String=String(record.get("xrf_scan_scope","")) if not next.is_empty() else ""
	if channels!=next or scope!=next_scope:
		channels=next
		scope=next_scope
		queue_redraw()
	visible=not channels.is_empty()

func _draw() -> void:
	if channels.is_empty() or size.x<150.0:
		return
	var font:=ThemeDB.fallback_font
	var ink:=Color(0.82,0.92,0.94)
	var trace:=Color(0.28,0.82,0.78)
	draw_rect(Rect2(Vector2.ZERO,size),Color(0.065,0.10,0.12))
	draw_string(font,Vector2(10,16),"XRF | modeled K-alpha channels",HORIZONTAL_ALIGNMENT_LEFT,-1,13,ink)
	var left: float=44.0
	var right: float=size.x-25.0
	var top: float=36.0
	var bottom: float=size.y-40.0
	var width: float=right-left
	var low: float=4.0 if channels.size()==6 else 6.0
	var span: float=5.2 if channels.size()==6 else 3.2
	for count in [0,500,1000]:
		var y: float=bottom-(bottom-top)*float(count)/1000.0
		draw_line(Vector2(left,y),Vector2(right,y),Color(0.28,0.34,0.38),1.0)
		draw_string(font,Vector2(3,y+4),str(count),HORIZONTAL_ALIGNMENT_LEFT,-1,11,ink)
	for row in channels:
		var x: float=left+width*(float(row["energy_kev"])-low)/span
		var y: float=bottom-(bottom-top)*float(row["counts"])/1000.0
		draw_line(Vector2(x,bottom),Vector2(x,y),trace,3.0)
		draw_circle(Vector2(x,y),3.0,trace)
		var label: String=String(row["element"]) if channels.size()==6 else "%s %d"%[row["element"],row["counts"]]
		draw_string(font,Vector2(clampf(x-20,left,right-48),maxf(top,y-6)),label,HORIZONTAL_ALIGNMENT_LEFT,-1,11,ink)
		draw_string(font,Vector2(x-12,bottom+14),"%.2f"%row["energy_kev"],HORIZONTAL_ALIGNMENT_LEFT,-1,10,ink)
	draw_string(font,Vector2(left,size.y-9),"Photon energy (keV) | counts, not wt%",HORIZONTAL_ALIGNMENT_LEFT,-1,11,ink)
