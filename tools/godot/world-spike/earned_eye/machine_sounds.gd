extends RefCounted
## Original machine sounds for the opening, synthesized in code (no samples).
## A1 in docs/GENERATIVE_AUDIO_PRODUCTION_PLAN.md: sparse mechanical feedback
## for real native actions only. One-shots are short; loops repeat seamlessly
## (every partial completes whole cycles over the loop length) and play only
## while the native state they describe is active. Noise comes from a fixed
## LCG seed, so every render is byte-identical.
const RATE := 48000
## [length s, looping]
const SPEC := {
	"servo": [0.48, true],    # an arm joint is moving
	"clunk": [0.30, false],   # a lot is seated in the fixture
	"release": [0.22, false], # the fixture lets go
	"heater": [0.50, true],   # a sealed heat/cool cycle is running
	"work": [0.50, true],     # a fixture forming/test job is running
	"drive": [0.50, true],    # a ground trial is moving the probe
	"thump": [0.40, false],   # a drive pulse starts or the brake catches
	"drill": [0.50, true],    # a drill pass is boring into the outcrop
	"jet": [0.50, true],      # cold gas is leaving the thruster, felt through the hull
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
	if cue == "jet":
		# Run the filters through the same noise once first, so the loop closes.
		for i in n:
			lp += 0.10 * (rnd.call() - lp)
			lp2 += 0.02 * (lp - lp2)
		rnd = noise_source(hash(cue) & 0xffff)
	for i in n:
		var s := float(i) / RATE
		var u := float(i) / n
		var nz: float = rnd.call()
		var v := 0.0
		match cue:
			"servo":
				# Geared motor whine: 187.5 Hz fundamental with a 4 Hz wobble in level.
				var f := TAU * 187.5 * s
				lp += 0.08 * (nz - lp)
				v = (0.5 * sin(f) + 0.22 * sin(2.0 * f) + 0.12 * sin(3.0 * f)) * (0.8 + 0.2 * sin(TAU * 4.1666667 * s)) + 0.35 * lp
				v *= 0.30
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
			"drill":
				# Drill motor whine at 300 Hz (six turns of a 50 rev/s spindle)
				# over rock chatter pulsed at 12 Hz.
				var f := TAU * 300.0 * s
				lp += 0.20 * (nz - lp)
				v = 0.30 * sin(f) + 0.12 * sin(2.0 * f) + lp * (0.5 + 0.5 * pow(absf(sin(TAU * 6.0 * s)), 4.0)) * 1.4
				v *= 0.30
			"jet":
				# A deep rush with a flutter in the pipe. No air: it comes through the hull.
				lp += 0.10 * (nz - lp)
				lp2 += 0.02 * (lp - lp2)
				v = 5.0 * lp2 + 0.45 * lp + 0.10 * sin(TAU * 48.0 * s) * (0.7 + 0.3 * sin(TAU * 10.0 * s))
				v *= 0.42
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
## Each observation: {arm_moving: bool, seated: String, process: String
## ("heat", "work", "drill" or ""), driving: bool, burning: bool}. Returns {"once": [...],
## "loops": {servo, heater, work, drive, drill, jet}}.
static func events(before: Dictionary, now: Dictionary) -> Dictionary:
	var once: Array[String] = []
	var was_seated := String(before.get("seated", ""))
	var is_seated := String(now.get("seated", ""))
	if is_seated != was_seated:
		once.append("clunk" if not is_seated.is_empty() else "release")
	if bool(now.get("driving", false)) != bool(before.get("driving", false)) or bool(now.get("burning", false)) and not bool(before.get("burning", false)):
		once.append("thump")
	var process := String(now.get("process", ""))
	return {"once": once, "loops": {
		"servo": bool(now.get("arm_moving", false)),
		"heater": process == "heat",
		"work": process == "work",
		"drive": bool(now.get("driving", false)),
		"drill": process == "drill",
		"jet": bool(now.get("burning", false)) or bool(now.get("hovering", false)),
	}}

const HEAT_OPERATIONS := ["phase research", "refinement", "cast blank"]

## Reads the native state the cues describe. Missing methods read as idle.
static func observe(sim: Object) -> Dictionary:
	var o := {"arm_moving":false,"seated":"","process":"","driving":false,"burning":false}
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
	if sim.has_method("get_hop"):
		o["burning"] = bool(sim.get_hop().get("burning", false))
	# At the flyer's controls you hear its jets.
	if sim.has_method("get_flyer"):
		var craft: Dictionary = sim.get_flyer()
		o["hovering"] = craft.has("held_heading_deg") and float(craft["push_mps2"]) > 0.02
	if sim.has_method("get_departure"):
		var away: Dictionary = sim.get_departure()
		o["burning"] = o["burning"] or bool(away.get("flying", false)) and not bool(away.get("in_orbit", false))
	if sim.has_method("get_flight"):
		# The last whisper of the assist is too little to hear.
		o["burning"] = o["burning"] or float(sim.get_flight().get("gas_kgps", 0.0)) > 0.05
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
	# Mine slices: a drill pass has its own loop; cutting or grinding a bit is forming work.
	if sim.has_method("get_outcrop_job"):
		var kind := String(sim.get_outcrop_job().get("kind", ""))
		if kind in ["drill", "salvage"]:
			o["process"] = "drill"
		elif kind in ["cut", "bit", "build", "store", "take", "station", "portion"]:
			o["process"] = "work"
	if sim.has_method("get_awakening_energy"):
		o["driving"] = bool(sim.get_awakening_energy().get("ground_trial_active", false))
	return o
