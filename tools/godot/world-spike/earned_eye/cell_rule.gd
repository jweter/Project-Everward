extends RefCounted
## Which tested specimen suits which part of a battery cell, worked out from the
## player's own resistance and bias tests. The same sums as cell_response_v2 in
## save_data.hpp; test_integrated_progression compares the two.
const Planner = preload("res://earned_eye/engineering_planner.gd")
const NEEDS := {"volts":0.5, "ohm":65.0, "kelvin":320.0, "returned":0.55}
const APART_MV := 5.0
## A larger specimen can still become a cast part, so it has to earn its place.
const LARGE_COST := 0.03

static func tested(r: Dictionary) -> bool:
	return r.has("resistance_ohm") and r.has("bias_pulse_relaxation_mv") and r.has("bias_pulse_positive_microamp") and r.has("bias_pulse_negative_microamp")

static func conducts(r: Dictionary) -> bool:
	return float(r["resistance_ohm"]) < 1000.0

static func keeps_mv(r: Dictionary) -> float:
	return float(r["bias_pulse_relaxation_mv"])

## What it lets through in its weaker direction.
static func weaker_ua(r: Dictionary) -> float:
	return minf(float(r["bias_pulse_positive_microamp"]), -float(r["bias_pulse_negative_microamp"]))

static func electrode_ohm(r: Dictionary) -> float:
	return float(r["resistance_ohm"]) / 8.0 if conducts(r) else 25.0

static func electrolyte_ohm(r: Dictionary) -> float:
	return 4000.0 / weaker_ua(r)

static func tested_all(four: Array) -> bool:
	return four.size() == 4 and four.all(func(r): return tested(r))

## The reading a dry trial or a sealed cell of these four will give.
static func expect(four: Array) -> Dictionary:
	if not tested_all(four):
		return {}
	var volts := maxf(0.0, roundf(10.0 * (keeps_mv(four[0]) - keeps_mv(four[1]))) / 100.0)
	var ohm := electrode_ohm(four[0]) + electrode_ohm(four[1]) + electrolyte_ohm(four[2])
	var kept := 170.0 - (50.0 if conducts(four[2]) else 0.0) - (70.0 if conducts(four[3]) else 0.0)
	var d := {"ocv_v":volts, "internal_ohm":ohm, "peak_k":295.0 + 0.35 * ohm, "efficiency":(kept - 20.0 - 0.2 * minf(ohm, 100.0)) / 200.0}
	d["ocv_ok"] = d["ocv_v"] >= NEEDS["volts"]
	d["ohm_ok"] = d["internal_ohm"] <= NEEDS["ohm"]
	d["heat_ok"] = d["peak_k"] <= NEEDS["kelvin"]
	d["efficiency_ok"] = d["efficiency"] >= NEEDS["returned"]
	d["pass"] = d["ocv_ok"] and d["ohm_ok"] and d["heat_ok"] and d["efficiency_ok"]
	return d

## The four best tested specimens in role order, or an empty list when no four
## of them would make a working cell.
static func best(records: Array) -> Array:
	var usable := records.filter(func(r): return tested(r))
	var by_flow := usable.duplicate()
	by_flow.sort_custom(func(a, b): return electrolyte_ohm(a) + (250.0 if conducts(a) else 0.0) < electrolyte_ohm(b) + (250.0 if conducts(b) else 0.0))
	var by_block := usable.duplicate()
	by_block.sort_custom(func(a, b): return _separator_cost(a) < _separator_cost(b))
	var found: Array = []
	var found_score := -INF
	for a in usable:
		for b in usable:
			if a["lot"] == b["lot"] or keeps_mv(a) - keeps_mv(b) < APART_MV - 0.1:
				continue
			for separator_first in [false, true]:
				var four := [a, b, null, null]
				for role in ([3, 2] if separator_first else [2, 3]):
					for r in (by_block if role == 3 else by_flow):
						if not four.any(func(x): return x != null and x["lot"] == r["lot"]):
							four[role] = r
							break
				if four.has(null):
					continue
				var reading := expect(four)
				var score: float = reading["efficiency"] - LARGE_COST * four.filter(func(r): return not Planner.too_small_for_part(r)).size()
				if reading["pass"] and score > found_score:
					found = four
					found_score = score
	return found

static func _separator_cost(r: Dictionary) -> float:
	return (10.0 if conducts(r) else 0.0) + (0.0 if Planner.too_small_for_part(r) else 1.0)

## Why no four of these work, as something the player can go and look for.
static func missing(records: Array) -> String:
	var usable := records.filter(func(r): return tested(r))
	var low := INF
	var high := -INF
	for r in usable:
		low = minf(low, keeps_mv(r))
		high = maxf(high, keeps_mv(r))
	if high - low < APART_MV - 0.1:
		return "The electrodes need two rocks whose bias tests kept voltages at least %.0f mV apart. Yours are %.1f mV apart at most." % [APART_MV, maxf(0.0, high - low)]
	if usable.filter(func(r): return not conducts(r)).size() < 2:
		return "The electrolyte and the separator both need a rock that blocks current, over 1000 ohm. You have %d tested." % usable.filter(func(r): return not conducts(r)).size()
	return "The cell's resistance would be too high. Look for a rock that passes current for an electrode, or one that lets more through in the bias test for the electrolyte."

## What the tests say about one specimen in one role: a sentence, and whether it is good.
static func fit(role: int, r: Dictionary, other: Dictionary = {}) -> Dictionary:
	if not tested(r):
		return {}
	if role < 2:
		var text := "Kept %.1f mV after the bias pulse. %s" % [keeps_mv(r), "Passes current well (%.0f ohm)." % float(r["resistance_ohm"]) if conducts(r) else "Passes current poorly, which adds 25 ohm to the cell."]
		if other.is_empty() or not tested(other):
			return {"text":text, "good":true}
		var apart := keeps_mv(r) - keeps_mv(other) if role == 0 else keeps_mv(other) - keeps_mv(r)
		var good := apart >= APART_MV - 0.05
		if not good:
			text += " The positive one must keep at least %.0f mV more than the negative one; this pair has %.1f." % [APART_MV, apart]
		return {"text":text, "good":good}
	if conducts(r):
		return {"text":"Passes electrons (%.0f ohm), so charge would leak through it." % float(r["resistance_ohm"]), "good":false}
	if role == 2:
		return {"text":"Blocks electrons. Let %.0f microamps through its weaker way, which adds %.0f ohm to the cell." % [weaker_ua(r), electrolyte_ohm(r)], "good":electrolyte_ohm(r) < 40.0}
	return {"text":"Blocks electrons (%s ohm), so it can keep the electrodes apart." % String.num(float(r["resistance_ohm"]), 0), "good":true}
