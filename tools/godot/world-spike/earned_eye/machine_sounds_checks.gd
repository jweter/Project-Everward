extends RefCounted
## Deterministic checks for the synthesized machine sounds (audio plan A1).
const Machine = preload("res://earned_eye/machine_sounds.gd")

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
	results.append({"name":"motor, heater, forming and drive loop; seat, release and thump are one-shots with smooth ends","ok":loops_ok})
	var idle := {"arm_moving":false,"seated":"","process":"","driving":false,"burning":false}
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
	results.append({"name":"arm motion and a ground trial run their own loops; the drive starts with a thump","ok":m["loops"]["servo"] and m["loops"]["drive"] and m["once"] == ["thump"]})
	var drilling := idle.duplicate()
	drilling["process"] = "drill"
	var d := Machine.events(idle, drilling)
	results.append({"name":"a drill pass runs only the drill loop and stops with it","ok":d["loops"]["drill"] and not d["loops"]["work"] and not Machine.events(drilling, idle)["loops"]["drill"]})
	var flying := idle.duplicate()
	flying["burning"] = true
	var f := Machine.events(idle, flying)
	results.append({"name":"the jet roars while the thruster burns and stops with it","ok":f["loops"].get("jet", false) and f["once"] == ["thump"] and not Machine.events(flying, idle)["loops"]["jet"]})
	var jet := Machine.samples("jet") if Machine.SPEC.has("jet") else PackedFloat32Array([0.0, 1.0])
	results.append({"name":"the jet loop has no click at its seam","ok":absf(jet[0] - jet[jet.size() - 1]) < 0.03})
	results.append({"name":"no simulation reads as silence","ok":Machine.observe(null) == idle})
	return results
