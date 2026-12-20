extends RefCounted
## Read-only setup checklist for the selected Research question (D02, D05,
## D06, D09, D10). It lists every common setup requirement at once with its
## live state, so a player sees all missing pieces instead of one native
## refusal at a time. The simulation's own gate stays the authority and is
## always the last row: a green checklist never enables a blocked run.
## Rows come only from live telemetry passed in `ctx`; no hidden material
## property or predicted result is used.

const BASIC := ["inspect","electrical","thermal","crush","higher_load","melt","bias_pulse"]
const CONTACT := ["electrical","bias_pulse"]
const THERMAL := ["thermal","melt","refine","cast_blank"]
const LOADED := ["crush","higher_load"]
const TOOL := ["electrical","bias_pulse","thermal","crush","higher_load"]

static func row(label: String, ok: bool, detail: String = "", fix: String = "") -> Dictionary:
	return {"label":label,"ok":ok,"detail":detail,"fix":"" if ok else fix}

## ctx keys (all optional): lot, cpu_on, optics_on, thermal_on, depleted,
## reserve_j, inventory_kg, tool_fitted, fixture_lot, fixture_load_n.
static func checks(q: Dictionary, ctx: Dictionary) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var id := String(q.get("id",""))
	var state := String(q.get("state",""))
	if state == "investigated":
		return rows
	var reason := String(q.get("explanation",""))
	var lot := String(ctx.get("lot",""))
	if id in BASIC:
		var kg := float(ctx.get("inventory_kg",0.0))
		rows.append(row("Specimen in storage", kg > 0.0, "%.3f kg on hand" % kg if kg > 0.0 else "Recover it first", "recovery"))
	rows.append(row("CPU powered", bool(ctx.get("cpu_on",false)), "", "cpu"))
	if id == "inspect" or not id in BASIC:
		rows.append(row("Optics powered", bool(ctx.get("optics_on",false)), "", "optics"))
	if id in THERMAL:
		rows.append(row("Thermal circuit powered", bool(ctx.get("thermal_on",false)), "", "thermal"))
	var reserve := float(ctx.get("reserve_j",0.0))
	if q.has("work_j") and (q["work_j"] is float or q["work_j"] is int):
		var work := float(q["work_j"])
		rows.append(row("Stored energy for this work", reserve >= work, "%.0f J needed, %.0f J stored" % [work, reserve] if reserve >= work else "%.0f J needed, %.0f J stored (short %.0f J)" % [work, reserve, work - reserve], "recharge"))
	else:
		rows.append(row("Stored energy", reserve > 0.0 and not bool(ctx.get("depleted",false)), "This work's energy varies; %.0f J stored" % reserve, "recharge"))
	if id == "inspect":
		var hidden := reason.contains("visibility")
		rows.append(row("Specimen staged in view", not hidden, "", "stage"))
	if id in TOOL:
		rows.append(row("Port tool fitted", bool(ctx.get("tool_fitted",false)), "", "tool"))
	if id != "inspect":
		var fixture := String(ctx.get("fixture_lot",""))
		if not fixture.is_empty() and fixture != lot:
			rows.append(row("Fixture free for this specimen", false, "Holds %s; release it first" % fixture, "release"))
		else:
			rows.append(row("This specimen seated in the fixture", fixture == lot and not lot.is_empty(), "", "seat"))
		var load := float(ctx.get("fixture_load_n",0.0))
		if fixture == lot and not lot.is_empty():
			if id in LOADED:
				rows.append(row("Load applied", load > 0.0, "%.0f N" % load if load > 0.0 else "Choose 250 N or 750 N", "load"))
			else:
				rows.append(row("Fixture at zero load", load <= 0.0, "%.0f N applied" % load if load > 0.0 else "", "release"))
	# The simulation gate is the final authority; it also names recipe
	# limits such as a mass shortfall that this checklist cannot see.
	rows.append(row("Simulation check", state == "ready", "Ready to run" if state == "ready" else reason, ""))
	return rows

static func summary(rows: Array) -> String:
	if rows.is_empty():
		return ""
	var unmet := 0
	for r in rows:
		if not r["ok"]:
			unmet += 1
	return "READINESS — all requirements met" if unmet == 0 else "READINESS — %d of %d not met" % [unmet, rows.size()]

static func row_text(r: Dictionary) -> String:
	return "[%s] %s%s" % ["OK" if r["ok"] else "NEEDED", r["label"], (" — " + String(r["detail"])) if not String(r["detail"]).is_empty() else ""]

static func color(r: Dictionary) -> Color:
	return Color("6bcf7f") if r["ok"] else Color("ff6b6b")
