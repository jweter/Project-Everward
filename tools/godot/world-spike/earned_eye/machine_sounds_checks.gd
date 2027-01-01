extends RefCounted
## Deterministic checks for the synthesized machine sounds (audio plan A1).
const Machine = preload("res://earned_eye/machine_sounds.gd")
const Files = preload("res://earned_eye/sound_files.gd")
const Music = preload("res://earned_eye/music.gd")

static func verify() -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var format_ok := true
	var bounded := true
	var repeat := true
	var loops_ok := true
	for cue in Machine.SPEC:
		var a := Machine.render(cue)
		var b := Machine.render(cue)
		repeat = repeat and a.data == b.data
		format_ok = format_ok and a.mix_rate == 48000 and not a.stereo and a.format == AudioStreamWAV.FORMAT_16_BITS
		var peak := 0
		for i in range(0, a.data.size(), 2):
			peak = maxi(peak, absi(a.data.decode_s16(i)))
		bounded = bounded and peak > 800 and peak <= int(0.8 * 32767.0) + 1 and a.get_length() <= 0.5
		var looping: bool = Machine.SPEC[cue][1]
		if looping:
			loops_ok = loops_ok and a.loop_mode == AudioStreamWAV.LOOP_FORWARD and a.loop_end == a.data.size() / 2
		else:
			loops_ok = loops_ok and a.loop_mode == AudioStreamWAV.LOOP_DISABLED and a.data.decode_s16(0) == 0 and absi(a.data.decode_s16(a.data.size() - 2)) < 200
	results.append({"name":"machine sounds are 48 kHz mono 16-bit","ok":format_ok})
	results.append({"name":"machine sounds are audible, never clip, and stay short","ok":bounded})
	results.append({"name":"machine sounds render byte-identically every time","ok":repeat})
	results.append({"name":"heater, forming and drive loop; seat, release and thump are one-shots with smooth ends","ok":loops_ok})
	var idle := {"arm_moving":false,"seated":"","process":"","driving":false,"burning":false,"arm_loaded":false,"great":false}
	var quiet := Machine.events(idle, idle)
	results.append({"name":"an idle probe makes no machine sound","ok":quiet["once"].is_empty() and not quiet["loops"].values().has(true)})
	var seated := idle.duplicate()
	seated["seated"] = "lot-11"
	results.append({"name":"seating a lot clunks once, releasing it clicks once","ok":Machine.events(idle, seated)["once"] == ["clunk"] and Machine.events(seated, seated)["once"].is_empty() and Machine.events(seated, idle)["once"] == ["release"]})
	var heating := seated.duplicate()
	heating["process"] = "heat"
	var h := Machine.events(seated, heating)
	results.append({"name":"the heater hum plays only while a sealed cycle heats","ok":h["loops"]["heater"] and not h["loops"]["work"] and not Machine.events(heating, seated)["loops"]["heater"]})
	var moving := idle.duplicate()
	moving["arm_moving"] = true
	moving["driving"] = true
	var m := Machine.events(idle, moving)
	results.append({"name":"arm motion and a ground trial run their own loops; the drive starts with a thump","ok":m["loops"]["arm"] and not m["loops"]["arm_heavy"] and m["loops"]["drive"] and m["once"] == ["thump"]})
	moving["arm_loaded"] = true
	var h2 := Machine.events(idle, moving)
	results.append({"name":"an arm with a load in it strains instead","ok":h2["loops"]["arm_heavy"] and not h2["loops"]["arm"]})
	var drilling := idle.duplicate()
	drilling["process"] = "drill"
	var d := Machine.events(idle, drilling)
	results.append({"name":"a drill pass runs only the drill loop and stops with it","ok":d["loops"]["drill"] and not d["loops"]["work"] and not d["loops"]["cutter"] and not Machine.events(drilling, idle)["loops"]["drill"]})
	var flying := idle.duplicate()
	flying["burning"] = true
	var f := Machine.events(idle, flying)
	results.append({"name":"a small thruster hisses and stops with it","ok":f["loops"]["jets"] and not f["loops"]["engine"] and not Machine.events(flying, idle)["loops"]["jets"]})
	flying["great"] = true
	f = Machine.events(idle, flying)
	results.append({"name":"the launch and the main engine roar instead","ok":f["loops"]["engine"] and not f["loops"]["jets"] and not Machine.events(flying, idle)["loops"]["engine"]})
	var sawing := idle.duplicate()
	sawing["process"] = "cut"
	var c := Machine.events(idle, sawing)
	results.append({"name":"sawing at arm's length is not a drill pass","ok":c["loops"]["cutter"] and not c["loops"]["drill"]})
	var every := {}
	for cue in Files.LOOPS:
		every[cue] = true
		for tail in ["start", "stop"]:
			if Files.LOOPS[cue].has(tail):
				every[Files.LOOPS[cue][tail]] = false
	for alert in Files.ALERTS.values():
		every[alert] = false
	for piece in ["music_liftoff"] + Music.ORBIT:
		every[piece] = false
	var there := true
	for cue in every:
		var made := Files.stream(cue, every[cue])
		there = there and made.loop == every[cue] and made.get_length() > (4.0 if every[cue] else 0.4)
	results.append({"name":"every sound file is there, and only the running machines repeat","ok":there and every.size() == 22})
	var known := true
	for loop in m["loops"]:
		known = known and (Machine.SPEC.has(loop) or Files.LOOPS.has(loop))
	results.append({"name":"every machine that can sound has a sound","ok":known})
	results.append({"name":"no simulation reads as silence","ok":Machine.observe(null) == idle})
	return results
