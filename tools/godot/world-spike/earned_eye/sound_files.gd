extends RefCounted
## The sounds Jeremy picked, made by ../../audio/make_sounds.py: Ogg Vorbis under
## a name Godot does not try to import, like the baked surfaces.
const FOLDER := "res://earned_eye/"
## Loops, by what the machine is doing. up, down: seconds to come up to speed and
## to run out; low: the pitch it starts and ends at, so motors spin up; db: against
## the other machine sounds; start, stop: what is heard as it begins and ends.
const LOOPS := {
	"arm":       {"up":0.30, "down":0.22, "low":0.55, "db":0.0, "stop":"arm_stop"},              # an arm moves with nothing in it
	"arm_heavy": {"up":0.40, "down":0.28, "low":0.60, "db":1.0, "stop":"arm_heavy_stop"},        # an arm moves with a load
	"drill":     {"up":0.90, "down":0.70, "low":0.35, "db":1.0},                                 # boring into rock, felt through the hull
	"cutter":    {"up":0.70, "down":0.50, "low":0.45, "db":0.0},                                 # sawing rock or wreck at arm's length
	"engine":    {"up":1.20, "down":0.12, "low":1.00, "db":6.0, "start":"engine_start", "stop":"engine_stop"},   # the launch, and the great engine
	"jets":      {"up":0.03, "down":0.09, "low":1.00, "db":0.0, "start":"valve", "stop":"valve"},                # hops, steering, the flyer
}
## A twitch is not worth a clunk.
const TAIL_AFTER_S := 0.3
const ALERTS := {"critical":"chime", "empty":"buzzer"}
static var _streams := {}

static func stream(name: String, looping := false) -> AudioStreamOggVorbis:
	if not _streams.has(name):
		var bytes := FileAccess.get_file_as_bytes(FOLDER + name + ".snd")
		var made := AudioStreamOggVorbis.load_from_buffer(bytes) if not bytes.is_empty() else null
		if made == null:
			push_error("Missing sound: " + name)
			made = AudioStreamOggVorbis.new()
		made.loop = looping
		_streams[name] = made
	return _streams[name]
