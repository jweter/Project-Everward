extends Node
## Optional non-diegetic interface tones, not an environmental audio sensor.
## Silence by default. No loop, external samples, native writes or ambient sound.
var enabled:=false
var player: AudioStreamPlayer
var cues: Dictionary={}
var previous_online:=false
var previous_phase:="idle"
var previous_holding:=false
var last_event:=""
var event_count:=0
var played_count:=0

func _ready() -> void:
	player=AudioStreamPlayer.new()
	player.volume_db=-18.0
	add_child(player)
	cues["eye"]=make_tone(220.0,330.0,0.24)
	cues["grasp"]=make_tone(185.0,150.0,0.12)
	cues["intake"]=make_tone(330.0,495.0,0.26)
	cues["interrupted"]=make_tone(180.0,95.0,0.19)

static func make_tone(start_hz: float,end_hz: float,seconds: float) -> AudioStreamWAV:
	var rate:=22050
	var n:=int(seconds*rate)
	var data:=PackedByteArray()
	data.resize(n*2)
	var phase:=0.0
	for i in range(n):
		var t:=float(i)/float(n)
		phase+=TAU*lerpf(start_hz,end_hz,t)/rate
		var envelope:=minf(t*20.0,1.0)*pow(1.0-t,2.0)
		var sample:=int(sin(phase)*envelope*10000.0)
		data.encode_s16(i*2,sample)
	var wav:=AudioStreamWAV.new()
	wav.format=AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate=rate
	wav.stereo=false
	wav.data=data
	return wav

func _exit_tree() -> void:
	if player!=null:
		player.stop()
		player.stream=null
	cues.clear()

func set_enabled(value: bool) -> void:
	enabled=value
	if not enabled:
		player.stop()

func observe(online: bool,phase: String,holding: bool) -> void:
	var event:=""
	if online:
		if not previous_online:
			event="eye"
		elif phase=="complete" and previous_phase=="delivery":
			event="intake"
		elif phase=="blocked" and previous_phase not in ["idle","blocked","complete"]:
			event="interrupted"
		elif holding and not previous_holding:
			event="grasp"
	else:
		player.stop()
	previous_online=online
	previous_phase=phase
	previous_holding=holding
	if event.is_empty():
		return
	last_event=event
	event_count+=1
	if enabled:
		player.stream=cues[event]
		player.play()
		played_count+=1
