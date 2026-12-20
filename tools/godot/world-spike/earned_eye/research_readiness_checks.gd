extends RefCounted
## Deterministic checks for the Research readiness checklist. Synthetic
## read-only telemetry, not gameplay saves.
const Readiness = preload("res://earned_eye/research_readiness.gd")

static func unmet(rows: Array) -> Array:
	var out: Array = []
	for r in rows:
		if not r["ok"]:
			out.append(r["label"])
	return out

static func verify() -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var good := {"lot":"lot-11","cpu_on":true,"optics_on":true,"thermal_on":true,"reserve_j":100000.0,"inventory_kg":0.12,"tool_fitted":true,"fixture_lot":"lot-11","fixture_load_n":0.0}
	# D10: every setup row is green, only the simulation's recipe shortfall remains, and it is shown.
	var short := Readiness.checks({"id":"qualify_electrical","state":"blocked","explanation":"Recipe needs 100.000 g; 99.600 g refined. Shortfall: 0.400 g.","work_j":100.0}, good)
	results.append({"name":"near-threshold refusal: setup is green and the 0.400 g shortfall is the one unmet row","ok":unmet(short) == ["Simulation check"] and String(short[-1]["detail"]).contains("0.400 g")})
	# D09: a different lot occupying the fixture is named with a release fix.
	var held := good.duplicate()
	held["lot"] = "lot-02"
	var occupied := Readiness.checks({"id":"electrical","state":"blocked","explanation":"seat intact specimen at zero load for electrical contacts","work_j":50.0}, held)
	var fixture_row: Dictionary = {}
	for r in occupied:
		if r["label"] == "Fixture free for this specimen":
			fixture_row = r
	results.append({"name":"occupied fixture names the seated lot and points to Release","ok":not fixture_row.is_empty() and String(fixture_row["detail"]).contains("lot-11") and fixture_row["fix"] == "release"})
	# D02/D06: several missing pieces are listed together, not one at a time.
	var bare := {"lot":"lot-11","cpu_on":false,"thermal_on":false,"reserve_j":10.0,"inventory_kg":0.12,"tool_fitted":false,"fixture_lot":"","fixture_load_n":0.0}
	var many := Readiness.checks({"id":"thermal","state":"blocked","explanation":"computation unavailable","work_j":125.0}, bare)
	var missing := unmet(many)
	results.append({"name":"all missing setup is listed at once","ok":missing.has("CPU powered") and missing.has("Thermal circuit powered") and missing.has("Stored energy for this work") and missing.has("Port tool fitted") and missing.has("This specimen seated in the fixture") and Readiness.summary(many).begins_with("READINESS — 6 of ")})
	results.append({"name":"energy row states needed and stored joules with the shortfall","ok":str(many).contains("125 J needed, 10 J stored (short 115 J)")})
	var ready := Readiness.checks({"id":"electrical","state":"ready","explanation":"","work_j":50.0}, good)
	results.append({"name":"ready question shows every requirement met","ok":unmet(ready).is_empty() and Readiness.summary(ready) == "READINESS — all requirements met"})
	results.append({"name":"investigated questions show no checklist","ok":Readiness.checks({"id":"electrical","state":"investigated"}, good).is_empty()})
	var crush := Readiness.checks({"id":"crush","state":"blocked","explanation":"working port tool and secured sample required","work_j":100.0}, good)
	results.append({"name":"load test seated at zero load asks for a load","ok":unmet(crush).has("Load applied")})
	var hidden := Readiness.checks({"id":"inspect","state":"blocked","explanation":"powered optics and sample visibility required","work_j":25.0}, good)
	results.append({"name":"inspection without sample visibility points to staging","ok":unmet(hidden).has("Specimen staged in view") and not str(hidden).contains("fixture")})
	results.append({"name":"a green checklist never overrides a blocked simulation gate","ok":not unmet(short).is_empty() and short[-1]["fix"] == ""})
	return results
