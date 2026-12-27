extends RefCounted
## The small ones; arms, drills, engine and jets are in sound_files.gd.
## Original machine sounds for the opening, synthesized in code (no samples).
## A1 in docs/GENERATIVE_AUDIO_PRODUCTION_PLAN.md: sparse mechanical feedback
## for real native actions only. One-shots are short; loops repeat seamlessly
## (every partial completes whole cycles over the loop length) and play only
## while the native state they describe is active. Noise comes from a fixed
## LCG seed, so every render is byte-identical.
const RATE := 48000
## [length s, looping]
const SPEC := {
	"clunk": [0.30, false],   # a lot is seated in the fixture
	"release": [0.22, false], # the fixture lets go
	"heater": [0.50, true],   # a sealed heat/cool cycle is running
	"work": [0.50, true],     # a fixture forming/test job is running
	"drive": [0.50, true],    # a ground trial is moving the probe
	"thump": [0.40, false],   # a drive pulse starts or the brake catches
}

static func noise_source(seed: int) -> Callable:
	var state := [seed]
	return func() -> float:
		state[0] = (state[0] * 1103515245 + 12345) & 0x7fffffff
		return float(state[0]) / float(0x3fffffff) - 1.0

static func samples(cue: String) -> PackedFloat32Array:
	var length: float = SPEC[cue][0]
	var n := int(round(length * RATE))
	var out := PackedFloat32Array()
	out.resize(n)
	var rnd := noise_source(hash(cue) & 0xffff)
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var s := float(i) / RATE
		var u := float(i) / n
		var nz: float = rnd.call()
		var v := 0.0
		match cue:
			"heater":
				# Mains-like element hum and a faint hiss.
				lp += 0.03 * (nz - lp)
				v = 0.55 * sin(TAU * 100.0 * s) + 0.25 * sin(TAU * 200.0 * s) + 0.5 * lp
				v *= 0.16
			"work":
				# Grinding: low-passed noise pulsed eight times a second.
				lp += 0.12 * (nz - lp)
				lp2 += 0.12 * (lp - lp2)
				v = lp2 * (0.55 + 0.45 * pow(absf(sin(TAU * 4.0 * s)), 3.0)) * 1.6
				v *= 0.30
			"drive":
				# Wheels on gravel: low crunch with a 6 Hz tread pattern.
				lp += 0.05 * (nz - lp)
				v = lp * (0.6 + 0.4 * absf(sin(TAU * 6.0 * s))) * 2.0 + 0.18 * sin(TAU * 60.0 * s)
				v *= 0.30
			"clunk":
				var body := exp(-s * 26.0) * sin(TAU * (70.0 + 50.0 * exp(-s * 40.0)) * s)
				var tick := exp(-s * 280.0) * nz
				v = 0.75 * body + 0.35 * tick
			"release":
				var body := exp(-s * 34.0) * sin(TAU * 140.0 * s)
				var tick := exp(-s * 220.0) * nz
				v = 0.45 * body + 0.30 * tick
			"thump":
				lp += 0.06 * (nz - lp)
				v = 0.7 * exp(-s * 18.0) * sin(TAU * (55.0 + 25.0 * exp(-s * 30.0)) * s) + 0.6 * exp(-s * 9.0) * lp
		# 5 ms fades on one-shots only; loops must stay continuous at the seam.
		if not SPEC[cue][1]:
			v *= smoothstep(0.0, 0.005, s) * smoothstep(0.0, 0.005, length - s)
		out[i] = clampf(v, -0.8, 0.8)
	return out

static func render(cue: String) -> AudioStreamWAV:
	var data := samples(cue)
	var pcm := PackedByteArray()
	pcm.resize(data.size() * 2)
	for i in data.size():
		pcm.encode_s16(i * 2, roundi(data[i] * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = pcm
	if SPEC[cue][1]:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = data.size()
	else:
		stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return stream

## What should sound, from two read-only observations of native state.
## Each observation: {arm_moving, arm_loaded: bool, seated: String, process: String
## ("heat", "work", "drill", "cut" or ""), driving, burning, great: bool}. burning is
## any thruster; great says it is the launch burn or the main engine. Returns
## {"once": [...], "loops": {name: bool}} with the loops of SPEC and sound_files.gd.
static func events(before: Dictionary, now: Dictionary) -> Dictionary:
	var once: Array[String] = []
	var was_seated := String(before.get("seated", ""))
	var is_seated := String(now.get("seated", ""))
	if is_seated != was_seated:
		once.append("clunk" if not is_seated.is_empty() else "release")
	if bool(now.get("driving", false)) != bool(before.get("driving", false)):
		once.append("thump")
	var process := String(now.get("process", ""))
	var moving := bool(now.get("arm_moving", false))
	var loaded := bool(now.get("arm_loaded", false))
	var burning := bool(now.get("burning", false))
	var great := bool(now.get("great", false))
	return {"once": once, "loops": {
		"arm": moving and not loaded,
		"arm_heavy": moving and loaded,
		"heater": process == "heat",
		"work": process == "work",
		"drive": bool(now.get("driving", false)),
		"drill": process == "drill",
		"cutter": process == "cut",
		"engine": burning and great,
		"jets": burning and not great or bool(now.get("hovering", false)),
	}}

const HEAT_OPERATIONS := ["phase research", "refinement", "cast blank"]

## Reads the native state the cues describe. Missing methods read as idle.
## main_engine: the mended engine at the stern is lit; the scene knows, native does not say.
static func observe(sim: Object, main_engine := false) -> Dictionary:
	var o := {"arm_moving":false,"arm_loaded":false,"seated":"","process":"","driving":false,"burning":false,"great":false}
	if sim == null:
		return o
	if sim.has_method("get_arm_state"):
		for arm in 2:
			var a: Dictionary = sim.get_arm_state(arm)
			if a.is_empty():
				continue
			var moving := bool(a.get("deploying", false)) or bool(a.get("stowing", false))
			var angles: Variant = a.get("angles")
			var commanded: Variant = a.get("commanded")
			if angles is PackedFloat64Array and commanded is PackedFloat64Array and angles.size() == commanded.size():
				for j in angles.size():
					moving = moving or absf(angles[j] - commanded[j]) > 0.002
			o["arm_moving"] = o["arm_moving"] or moving
			if moving and sim.has_method("get_held_specimen"):
				o["arm_loaded"] = o["arm_loaded"] or not String(sim.get_held_specimen(arm)).is_empty()
	if sim.has_method("get_hop"):
		o["burning"] = bool(sim.get_hop().get("burning", false))
	# At the flyer's controls you hear its jets.
	if sim.has_method("get_flyer"):
		var craft: Dictionary = sim.get_flyer()
		o["hovering"] = craft.has("held_heading_deg") and float(craft["push_mps2"]) > 0.02
	if sim.has_method("get_departure"):
		var away: Dictionary = sim.get_departure()
		o["great"] = bool(away.get("flying", false)) and not bool(away.get("in_orbit", false))
		o["burning"] = o["burning"] or o["great"]
	if sim.has_method("get_flight"):
		# The last whisper of the assist is too little to hear.
		o["burning"] = o["burning"] or float(sim.get_flight().get("gas_kgps", 0.0)) > 0.05
	if main_engine:
		o["burning"] = true
		o["great"] = true
	if sim.has_method("get_campaign_crusher_lot"):
		o["seated"] = String(sim.get_campaign_crusher_lot())
	if sim.has_method("get_phase_cycle"):
		var cycle: Dictionary = sim.get_phase_cycle()
		if not cycle.is_empty():
			var op := String(cycle.get("operation", ""))
			if op in HEAT_OPERATIONS:
				o["process"] = "heat" if String(cycle.get("state", "")) in ["heating", "separating"] else ""
			else:
				o["process"] = "work"
	# A drill pass bores deep; samples and wreckage are sawn at arm's length.
	if sim.has_method("get_outcrop_job"):
		var kind := String(sim.get_outcrop_job().get("kind", ""))
		if kind == "drill":
			o["process"] = "drill"
		elif kind in ["cut", "salvage"]:
			o["process"] = "cut"
		elif not kind in ["", "survey", "reading"]:   # those two are only looking
			o["process"] = "work"
	if sim.has_method("get_awakening_energy"):
		o["driving"] = bool(sim.get_awakening_energy().get("ground_trial_active", false))
	return o
