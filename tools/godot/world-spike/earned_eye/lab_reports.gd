extends RefCounted
## One readable report for each finished experiment, written from the simulation's own
## log and specimen record. Nothing here is stored: a loaded save gives the same reports,
## and a specimen that has been used up keeps its own.
const Catalog = preload("res://earned_eye/material_catalog.gd")
const Known = preload("res://earned_eye/engineering_planner.gd")

## Kind: "keeps" leaves the specimen as it was, "changes" alters it, "uses" consumes it.
## test name: [title, instrument or fixture, conditions, kind, limits]
const TESTS := {
	"inspect": ["Visual inspection", "Optical head, first eye", "Staged in front of the camera, no contact", "keeps", "Shape and colour do not show what it is made of."],
	"electrical": ["Two-terminal DC resistance test", "Zero-load fixture contacts and bench supply", "1 V between two contacts on the intact specimen", "keeps", "Contact and shape are part of the reading. It is not bulk conductivity."],
	"thermal": ["Controlled heat-pulse test", "Sealed thermal fixture", "One measured heat pulse into the intact specimen", "keeps", "This is not DSC. Heat lost to the fixture is not separated out."],
	"phase cycle": ["Controlled heating and cooling (melting test)", "Sealed thermal fixture", "Heated to its limit, then cooled back to the start temperature, zero load", "changes", "Shows whether it melted, not its exact melting point."],
	"crush": ["Compression test to fracture", "Port tool press", "Slow load at one calibrated step", "uses", "Force alone is not strength or hardness: the contact area was not measured."],
	"manufacturing": ["Casting", "Sealed mold", "Melted and cooled in the mold", "uses", "Purity and strength of the blank are unknown."],
	"refinement": ["Melt separation", "Sealed thermal fixture", "Melted, then parted into two fractions", "uses", "The purity is a modeled balance, not a chemical assay."],
	"electrical qualification": ["Electrical feed qualification", "Zero-load fixture contacts", "1 V across the refined feed", "keeps", "Valid at 1 V in this fixture only. It is not a current or voltage rating."],
	"electrical forming": ["Forming of an electrical part", "Fixture", "Refined feed pressed to the part's shape", "uses", "A formed part still needs its quality check."],
	"electrical QC": ["Electrical part quality check", "Zero-load fixture contacts", "1 V across the finished part", "keeps", "Valid at 1 V in this fixture only."],
	"photovoltaic screening": ["Photovoltaic response test", "Reference lamp and 10 ohm load", "1000 W/m² of light, checked against darkness", "keeps", "Not a measured cell efficiency."],
	"collector forming": ["Forming of a solar collector", "Fixture", "The electrical part shaped into a collector", "uses", "The collector still needs its load check."],
	"collector load QC": ["Solar collector load check", "Reference lamp and 10 ohm load", "1000 W/m² of light", "keeps", "Peak figure. Real output follows the light on the hull."],
	"collector installation": ["Solar collector installation", "Hull mount", "Wired to the power bus", "uses", "Real output follows the light on the hull."],
	"actuator force test": ["Actuator force test", "Zero-load fixture", "Force at the drive current", "keeps", "Ground traction only. It says nothing about flight."],
	"ground drive installation": ["Ground drive installation", "Hull mount", "Actuator fitted to the running gear", "uses", "Ground traction only."],
	"XRF (X-ray fluorescence spectroscopy)": ["XRF: X-ray fluorescence spectroscopy", "XRF prototype", "Characteristic lines counted by energy", "keeps", "Shows which elements answer, not how much of each, and not which compound or crystal."],
	"XRF reference check": ["XRF reference check", "XRF prototype", "Known Fe 6.40 keV and Cu 8.05 keV lines", "keeps", "Checks the energy scale only, not amounts."],
	"XRF prototype installation": ["XRF prototype installation", "Fixture mount", "The conductor becomes part of the instrument", "uses", "No spectrum yet."],
	"fragment screen": ["Fragment screen installation", "Fixture mount", "The conductor becomes part of the screen", "uses", "No fragments sorted yet."],
	"fragment classification": ["Sieve classification", "Primitive fragment screen", "Fragments sorted into two sizes", "changes", "Size says nothing about what the grains are made of."],
	"metrology": ["Dimensional metrology", "Quantitative metrology attachment", "Volume taken from the measured shape", "keeps", "Apparent density: pores inside are counted as material."],
	"bias": ["Bipolar DC voltage-pulse test", "Zero-load fixture contacts", "Voltage applied one way, then reversed", "keeps", "This is not impedance spectroscopy (EIS). It does not give capacity."],
	"outgas": ["Evolved gas test", "Sealed thermal fixture", "Warmed gently, and the gas given off collected", "keeps", "The gas itself is not identified."],
	"tap": ["Tap test (acoustic resonance)", "Vibration sensor", "One light tap on the intact specimen", "keeps", "A clear ring suggests few flaws. It is not a strength test."],
	"reaction": ["Controlled oxidation test (thermogravimetry)", "Reaction cell", "A 1 g spot heated to 900 K in vacuum, then in 2 g of rock gas, mostly steam", "keeps", "Resolves changes of 1 mg/g. It shows that something reacts, not which compound forms."],
	"drop": ["Timed drop", "Optical head and clock", "The specimen dropped over a known height", "keeps", "Measures the gravity here, not the specimen."],
}
const KINDS := {"keeps": "Keeps the specimen (nondestructive)", "changes": "Changes the specimen", "uses": "Uses the specimen up (destructive)"}

static func when(tick: int) -> String:
	var minutes := int(tick/60000000.0)
	return "%d h %02d min after waking" % [floori(minutes/60.0), minutes % 60]

static func amount(value: Variant, unit: String, digits: int = 3) -> String:
	if not (value is float or value is int):
		return ""
	var x := float(value)
	if x != 0.0 and (absf(x) >= 1.0e5 or absf(x) < 0.001):
		var power := floori(log(absf(x))/log(10.0))
		return "%.2f × 10^%d %s" % [x/pow(10.0, power), power, unit]
	return "%s %s" % [String.num(x, digits), unit]

## The log, plus the tests that only leave their mark on the specimen's record.
static func rows_for(record: Dictionary, observations: Array) -> Array[Dictionary]:
	var lot := String(record.get("lot", ""))
	var out: Array[Dictionary] = []
	for row in observations:
		if row.get("lot", "") == lot:
			out.append(row)
	for extra in [["bias_pulse_tick", "bias"], ["outgas_test_tick", "outgas"], ["tap_test_tick", "tap"], ["reaction_test_tick", "reaction"], ["drop_test_tick", "drop"]]:
		if record.has(extra[0]):
			out.append({"lot": lot, "test": extra[1], "tick": int(record[extra[0]])})
	out.sort_custom(func(a, b): return a.get("tick", 0) < b.get("tick", 0))
	return out

static func reports_for(record: Dictionary, observations: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row in rows_for(record, observations):
		out.append(report(record, row))
	return out

static func report(record: Dictionary, row: Dictionary) -> Dictionary:
	var test := String(row.get("test", ""))
	var about: Array = TESTS.get(test, [test.capitalize(), "Fixture", "See the notes", "keeps", String(row.get("detail", ""))])
	var measured: Array[String] = []
	var calculated: Array[String] = []
	var meaning := ""
	var uses := ""
	var criteria := ""
	var mass: float = float(row.get("mass_kg", 0.0))
	match test:
		"inspect":
			measured.append(String(record.get("optical_observation", row.get("detail", ""))))
			meaning = "The first look every other test builds on."
		"electrical":
			var ohm := float(row.get("resistance_ohm", 0.0))
			measured.append("Resistance: " + amount(ohm, "ohm"))
			calculated.append("Current at %s: %s" % [amount(row.get("test_voltage_v", 1.0), "V"), amount(row.get("current_a"), "A")])
			meaning = "Current passes easily." if ohm <= 1.0 else "Almost no current passes." if ohm >= 1.0e6 else "Some current passes: neither a good conductor nor a good insulator."
			uses = "Refine it and qualify it as a conductor for wiring, collectors or instruments." if ohm <= 1.0 else "Refine it and qualify it as an insulator, or try it as a cell separator." if ohm >= 1.0e6 else "Refining may bring out a conductor or an insulator. Untreated, it may suit a role in a battery cell."
		"thermal":
			measured.append("Temperature rise: %s from %s" % [amount(row.get("temperature_rise_k"), "K"), amount(row.get("initial_temperature_k"), "K", 2)])
			measured.append("Heat put in: " + amount(row.get("heat_input_j"), "J"))
			var rise := float(row.get("temperature_rise_k", 0.0))
			if rise > 0.0 and mass > 0.0 and row.has("heat_input_j"):
				calculated.append("Apparent specific heat: %.0f J/(kg·K), heat ÷ (mass × rise)" % (float(row["heat_input_j"])/(mass*rise)))
			meaning = "How much heat this specimen takes up for each degree. Compare specimens by the specific heat, not by the rise, because their masses differ."
			uses = "Tells you how much energy a melt or a gas run will take."
		"phase cycle":
			var melted: bool = record.get("phase_melted", false)
			measured.append("Peak temperature: " + amount(row.get("peak_temperature_k"), "K", 2))
			measured.append("Melting seen: " + ("yes" if melted else "no"))
			meaning = "It melts within reach of this fixture." if melted else "It stayed solid up to this temperature. It may still melt at a higher one."
			uses = "Casting, or refining into two purer fractions." if melted else "Parts that must stand heat. It cannot be cast or refined with this fixture."
		"crush":
			var broke := String(row.get("outcome", "")) == "fractured"
			measured.append("Load: %s, %s" % [amount(row.get("force_n"), "N"), "it fractured" if broke else "no fracture"])
			meaning = "It breaks at or below this load." if broke else "It stands this load. It may break at a higher one."
			uses = "Fragments can be sorted and tested by size, or baked for gas if this rock holds any." if broke else "At 750 N or more: ground into a drill bit."
		"reaction":
			var gain := float(record.get("reaction_gain_mg", 0.0))
			measured.append("In vacuum: lost %.0f mg/g" % float(record.get("reaction_loss_mg", 0.0)))
			measured.append("In rock gas: " + ("gained %.0f mg/g, starting at %.0f K" % [gain, float(record.get("reaction_onset_k", 0.0))] if gain > 0.0 else "no further change"))
			if gain > 0.0:
				measured.append("Heat given off: %.0f J/g" % float(record.get("reaction_heat_j", 0.0)))
				calculated.append("Heat per gram of weight gained: %.1f kJ" % (float(record.get("reaction_heat_j", 0.0))/gain))
			meaning = ("It changed chemically: it took up weight from the gas and gave off heat, most likely by taking oxygen from steam." if gain > 0.0 else "Nothing reacted. The weight lost in vacuum was gas leaving the rock, which is a physical change.")
			uses = ("Expect metal in it: refine it for a conductor, and keep hot steam away from parts made of it." if gain >= 40.0 else "Mostly oxidized already, with a little left that reacts." if gain > 0.0 else "It stays the same in hot steam, so it suits linings and parts near a flame.")
		"refinement":
			measured.append("Refined fraction: %s. Residue: %s" % [amount(float(record.get("refined_mass_kg", 0.0))*1000.0, "g"), amount(float(record.get("residue_mass_kg", 0.0))*1000.0, "g")])
			calculated.append("Purity: %.1f %% before, %.1f %% after. Recovery: %.1f %%" % [100.0*float(record.get("feed_purity", 0.0)), 100.0*float(record.get("refined_purity", 0.0)), 100.0*float(record.get("target_recovery", 0.0))])
			meaning = "The useful part is now more concentrated. The residue is kept."
			uses = "Electrical parts, or a storage tray. One lot can take only one of the two routes."
		"electrical qualification", "electrical QC":
			var checked := test == "electrical QC"
			measured.append("Resistance: " + amount(record.get("electrical_qc_ohm" if checked else "refined_resistance_ohm"), "ohm"))
			var kind := String(record.get("electrical_kind", ""))
			if checked:
				var passed: bool = record.get("electrical_qc_pass", false)
				criteria = "The finished part must still behave as the feed did. Result: " + ("PASSED" if passed else "FAILED")
				meaning = ("A working %s part." % kind) if passed else "Forming spoiled the part. Do not build with it."
			else:
				criteria = "Conductor or insulator limits at 1 V. Result: " + (kind.to_upper() if kind != "neither" else "NEITHER")
				meaning = "Good enough to form into a %s." % kind if kind != "neither" else "Not useful for an electrical part."
			uses = {"conductor": "Solar collector, ground drive, battery wiring or an instrument.", "insulator": "Battery insulation and other parts that must block current."}.get(kind, "")
		"photovoltaic screening", "collector load QC":
			var volts: Variant = record.get("pv_loaded_voltage_v" if test == "photovoltaic screening" else "collector_qc_voltage_v")
			measured.append("Voltage across 10 ohm: " + amount(volts, "V"))
			if volts is float:
				calculated.append("Power into the load: " + amount(volts*volts/10.0, "W"))
			if test == "collector load QC":
				criteria = "It must deliver power under load. Result: " + String(row.get("outcome", "")).to_upper()
				calculated.append("Peak rating when installed: " + amount(record.get("collector_peak_w"), "W"))
			meaning = "Light on it makes a current." if volts is float and volts > 0.0 else "Light makes no useful current in it."
			uses = "Solar collector."
		"actuator force test":
			measured.append("Force: " + amount(record.get("drive_force_proxy_n"), "N"))
			criteria = "At least 125 N. Result: " + ("PASSED" if float(record.get("drive_force_proxy_n", 0.0)) >= 125.0 else "FAILED")
			meaning = "Enough pull to move the wreck on the ground." if float(record.get("drive_force_proxy_n", 0.0)) >= 125.0 else "Too weak to move the wreck."
			uses = "Ground drive."
		"XRF (X-ray fluorescence spectroscopy)":
			for channel in record.get("xrf_channels", []):
				measured.append("%s at %.2f keV: %s counts" % [channel["element"], float(channel["energy_kev"]), String.num(float(channel["counts"]), 0)])
			meaning = "The elements with clear counts are in there. The full spectrum is under Knowledge."
			uses = "Choosing which specimen to refine for a wanted metal."
		"fragment classification":
			measured.append("Fine: %s. Coarse: %s" % [amount(float(record.get("fragment_fine_kg", 0.0))*1000.0, "g"), amount(float(record.get("fragment_coarse_kg", 0.0))*1000.0, "g")])
			calculated.append("Mass in: %s. Nothing was lost." % amount(mass*1000.0, "g"))
			meaning = "Two lots that can be tested apart."
			uses = "Electrical and heat tests on each size, then pressing into coupons."
		"metrology":
			if String(row.get("outcome", "")) == "instrument installed":
				meaning = "Density can now be measured."
			else:
				measured.append("Mass: %s. Volume: %s" % [amount(mass*1000.0, "g"), amount(record.get("volume_proxy_cm3"), "cm³")])
				calculated.append("Apparent density: %.0f kg/m³" % float(record.get("density_proxy_kg_m3", 0.0)))
				meaning = "Heavy for its size." if float(record.get("density_proxy_kg_m3", 0.0)) > 4000.0 else "In the range of ordinary rock, or lighter."
				uses = "Together with an XRF spectrum, density narrows down what a rock can be."
		"bias":
			measured.append("Current one way: %s, reversed: %s, at %s" % [amount(record.get("bias_pulse_positive_microamp"), "µA"), amount(record.get("bias_pulse_negative_microamp"), "µA"), amount(record.get("bias_pulse_voltage_v"), "V")])
			measured.append("Voltage left after the pulse: " + amount(record.get("bias_pulse_relaxation_mv"), "mV"))
			meaning = "Voltage that stays behind, or a current that differs by direction, can mean that charge has moved inside the specimen."
			uses = "Needed before an untreated specimen can take a role in a test cell."
		"outgas":
			var share := float(record.get("volatile_fraction", 0.0))
			measured.append("Gas given off: %.1f %% of the mass" % (100.0*share))
			calculated.append("From the whole specimen as recovered: " + amount(share*float(record.get("collected_mass_kg", 0.0))*1000.0, "g"))
			meaning = "Rich in gas." if share >= 0.04 else "Little gas in it."
			uses = "Propellant, by capturing the gas. That dries the specimen, so it can no longer go into a battery cell." if share >= 0.04 else "Keep it for other tests: a gas run would yield little."
		"tap":
			measured.append("Ring: %s, quality factor Q %s" % [amount(record.get("tap_frequency_hz"), "Hz", 0), String.num(float(record.get("tap_quality", 0.0)), 1)])
			meaning = "The higher Q is, the longer it rings and the fewer flaws it is likely to have."
			uses = "Choosing sound rock before a crushing test."
		"drop":
			measured.append("Gravity: %s ± %s" % [amount(record.get("gravity_mps2"), "m/s²"), amount(record.get("gravity_uncertainty_mps2"), "m/s²")])
			meaning = "How hard this place pulls. Every hop and landing depends on it."
			uses = "Planning a thruster."
		_:
			meaning = String(row.get("outcome", "")).capitalize() + "."
	return {"title": about[0], "test": test, "tick": int(row.get("tick", 0)), "when": when(int(row.get("tick", 0))), "lot": record.get("lot", ""),
		"instrument": about[1], "conditions": about[2], "kind": about[3], "mass_kg": mass, "energy_j": row.get("energy_j"),
		"outcome": String(row.get("outcome", "")), "result": row.get("resulting_lot", ""), "measured": measured, "calculated": calculated,
		"meaning": meaning, "uses": uses, "criteria": criteria, "limits": about[4]}

static func text(r: Dictionary, record: Dictionary = {}) -> String:
	var lines: Array[String] = [String(r["title"]).to_upper(), "%s | %s" % [r["lot"], r["when"]], ""]
	if record.has("source_body_id"):
		lines.append("Taken from: " + String(record["source_body_id"]))
	lines.append("Instrument: " + String(r["instrument"]))
	lines.append("Conditions: " + String(r["conditions"]))
	if float(r["mass_kg"]) > 0.0:
		lines.append("Sample: " + amount(float(r["mass_kg"])*1000.0, "g"))
	if Known.known_number(r["energy_j"]):
		lines.append("Energy used: " + amount(r["energy_j"], "J", 1))
	lines.append("Effect on it: " + String(KINDS[r["kind"]]))
	for part in [["MEASURED", r["measured"]], ["CALCULATED FROM THAT", r["calculated"]]]:
		if not part[1].is_empty():
			lines.append("")
			lines.append(part[0])
			lines.append_array(part[1])
	for part in [["PASS OR FAIL", r["criteria"]], ["WHAT IT MEANS", r["meaning"]], ["WHAT IT COULD BE GOOD FOR", r["uses"]], ["WHAT IT DOES NOT SHOW", r["limits"]]]:
		if not String(part[1]).is_empty():
			lines.append("")
			lines.append(part[0])
			lines.append(part[1])
	return "\n".join(lines)
