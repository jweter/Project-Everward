extends RefCounted
## Observations, not undiscovered chemistry. A native optical screen and a
## physical bake are separate evidence methods; never rank one against the other.
const Nav := preload("res://earned_eye/survey_navigation.gd")

static func fraction(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value)) and float(value) >= 0.0 and float(value) <= 1.0

static func interval(reading: Dictionary, key: String) -> Vector2:
	var v: Variant = reading.get(key)
	var e: Variant = reading.get(key+"_error")
	if not fraction(v) or not fraction(e):
		return Vector2(-1,-1)
	return Vector2(maxf(0.0,float(v)-float(e)),minf(1.0,float(v)+float(e)))

static func read(sim: Object, allowed: Array, id: String) -> Dictionary:
	if Nav.registered(sim,allowed,id).is_empty():
		return {}
	var result := {"id":id,"appearance":"","optical":{},"optical_status":"missing","assay":null,"assay_status":"missing","blocker":""}
	if sim.has_method("get_basin_survey"):
		for site: Dictionary in sim.get_basin_survey().get("found",[]):
			if site.get("id", "") == id:
				result["appearance"] = String(site.get("appearance", ""))
				break
	if sim.has_method("get_rock_light"):
		var optical: Dictionary = sim.get_rock_light(id)
		var reading: Dictionary = optical.get("reading",{})
		if not reading.is_empty():
			var valid := {}
			for key in ["gas","clear"]:
				if interval(reading,key).x >= 0.0:
					valid[key]=reading[key]
					valid[key+"_error"]=reading[key+"_error"]
			result["optical"]=valid
			result["optical_status"]="complete" if valid.size()==4 else "partial or invalid"
		result["blocker"]=String(optical.get("blocker",""))
	if sim.has_method("get_bulk_degas"):
		var bake: Dictionary = sim.get_bulk_degas(id)
		if bake.get("measured",false):
			if fraction(bake.get("gas_fraction")):
				result["assay"]=float(bake["gas_fraction"])
				result["assay_status"]="measured"
			else:
				result["assay_status"]="invalid"
	return result

## The explicit waypoint owns the optical target if still registered/readable.
## A caller with an explicit selection must fail closed on {}; only no
## selection may enable the facing-based fallback.
static func preferred_light_target(known: Array, selected: String) -> Dictionary:
	if not selected.is_empty():
		for rock: Dictionary in known:
			if rock.get("id", "") == selected:
				return rock
	return {}

static func comparison(a: Dictionary,b: Dictionary) -> String:
	var ar:=interval(a.get("optical",{}),"gas")
	var br:=interval(b.get("optical",{}),"gas")
	if ar.x < 0.0 or br.x < 0.0:
		return ""
	if ar.x > br.y:
		return "selected site's estimated gas interval is higher"
	if ar.y < br.x:
		return "other site's estimated gas interval is higher"
	return "estimated gas intervals overlap; this screen does not establish an ordering"

static func report(sim: Object, allowed: Array, selected: String) -> String:
	var a:=read(sim,allowed,selected)
	if a.is_empty():
		return ""
	var lines: Array[String]=["FIELD RECORD // "+Nav.target_name(selected).to_upper()]
	lines.append("Survey appearance: "+(a["appearance"] if not String(a["appearance"]).is_empty() else "not recorded"))
	var o: Dictionary=a["optical"]
	if a["optical_status"]=="missing":
		lines.append("Optical screening: not measured."+(" Next gate: "+String(a["blocker"]) if not String(a["blocker"]).is_empty() else " Aim the eye at this waypoint, then read its light."))
	else:
		if a["optical_status"]!="complete":
			lines.append("Optical record partial or invalid; only valid fields shown.")
		if o.has("gas"):
			lines.append("Estimated frozen gas: %.1f%% ± %.1f percentage points." %[100.0*float(o["gas"]),100.0*float(o["gas_error"])])
			var bounds:=interval(o,"gas")
			lines.append("Optical gas range: %.1f%% to %.1f%%." % [100.0*bounds.x,100.0*bounds.y])
		if o.has("clear"):
			lines.append("Estimated apparent clarity: %.1f%% ± %.1f percentage points." %[100.0*float(o["clear"]),100.0*float(o["clear_error"])])
		if o.has("gas") and sim.has_method("get_rock_light"):
			for id: String in allowed:
				if id==selected or Nav.registered(sim,allowed,id).is_empty():
					continue
				var other: Dictionary=sim.get_rock_light(id).get("reading",{})
				var verdict:=comparison(a,{"optical":other})
				if not verdict.is_empty():
					lines.append(Nav.target_name(id)+": "+verdict+".")
	if a["assay_status"]=="measured":
		lines.append("Physical gas assay: measured gas fraction %.2f%%. Current record does not distinguish assay method." %(100.0*float(a["assay"])))
	elif a["assay_status"]=="invalid":
		lines.append("Physical gas assay: invalid measurement record; no fraction reported.")
	else:
		lines.append("Physical gas assay: not measured. Outgas-test a cut sample in Research or bake drilled rock; optical estimates are not assay results.")
	lines.append("Composition, hardness and conduction are not established by optical screening.")
	return "\n".join(lines)
