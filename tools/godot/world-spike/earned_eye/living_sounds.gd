extends Node
## The voices of the living world, made from sine waves: each kind's call, the player's answer in the
## same voice, the rover's low note and the long song that comes back. Silent while sound is off (M).
const RATE := 22050
## Pitch of the call in Hz, how far it slides, and how rough it is.
const VOICES := {"drifter":[392.0, 0.12, 0.0], "table":[96.0, -0.20, 0.5], "ribbon":[880.0, 0.30, 0.0], "plume":[1320.0, -0.10, 0.1], "crab":[1980.0, 0.0, 0.7], "kite":[720.0, 0.55, 0.2], "longback":[73.0, 0.35, 0.05]}

var made := {}
var once: Array[AudioStreamPlayer] = []
var hum: AudioStreamPlayer
var song: AudioStreamPlayer
var turn := 0
var was_pulse := false

func _init() -> void:
	name = "LivingSounds"
	for i in range(3):
		once.append(AudioStreamPlayer.new())
		add_child(once[i])
	hum = AudioStreamPlayer.new()
	song = AudioStreamPlayer.new()
	add_child(hum)
	add_child(song)

static func tone(hz: float, slide: float, rough: float, long: float, loop := false) -> AudioStreamWAV:
	var n := int(long*RATE)
	var pcm := PackedByteArray()
	pcm.resize(n*2)
	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(hz)
	var low := 0.0
	for i in range(n):
		var u := float(i)/n
		phase += TAU*hz*(1.0 + slide*u + (0.0 if loop else 0.012*sin(TAU*5.5*u*long)))/RATE
		low += 0.25*(rng.randf_range(-1.0, 1.0) - low)
		var s := 0.62*sin(phase) + 0.22*sin(phase*2.0) + 0.10*sin(phase*3.0) + rough*0.5*low
		if not loop:
			s *= smoothstep(0.0, 0.06, u)*pow(1.0 - u, 1.3)
		pcm.encode_s16(i*2, int(clampf(s*0.42, -0.9, 0.9)*32767.0))
	var out := AudioStreamWAV.new()
	out.format = AudioStreamWAV.FORMAT_16_BITS
	out.mix_rate = RATE
	out.data = pcm
	if loop:
		out.loop_mode = AudioStreamWAV.LOOP_FORWARD
		out.loop_end = n
	return out

func _get_tone(id: String, build: Callable) -> AudioStreamWAV:
	if not made.has(id):
		made[id] = build.call()
	return made[id]

func call_of(kind: String, own: bool, far_m := 0.0) -> void:
	var voice: Array = VOICES[kind]
	var player := once[turn]
	turn = (turn + 1) % once.size()
	player.stream = _get_tone(kind, func(): return tone(voice[0], voice[1], voice[2], 0.55 if kind != "longback" else 1.1))
	player.pitch_scale = 0.94 if own else 1.0
	player.volume_db = -9.0 if own else -8.0 - minf(20.0, far_m*0.12)
	player.play()

func present(on: bool, info: Dictionary, humming: bool) -> void:
	if not on:
		quiet()
		return
	if humming != hum.playing:
		hum.stream = _get_tone("hum", func(): return tone(62.0, 0.0, 0.0, 1.0, true))
		hum.volume_db = -10.0
		if humming:
			hum.play()
		else:
			hum.stop()
	var singing := float(info.get("sing_s", 0.0)) > 0.0
	if singing and not song.playing and float(info["sing_s"]) > 3.0:
		song.stream = _get_tone("song", func(): return tone(66.0, 0.9, 0.02, 4.5))
		song.volume_db = -7.0
		song.play()
	if info.has("body"):
		var pulse := float(info["body"]["pulse"]) > 0.5
		if pulse and not was_pulse:
			call_of(["drifter", "table", "ribbon", "plume", "crab", "kite", "longback"][int(info["in_body"])], false, float(info["body"]["near_m"]))
		was_pulse = pulse

func quiet() -> void:
	for player in once + [hum, song]:
		player.stop()
