extends Node
## The music (docs/SOUND_AND_MUSIC_MK1.md). None on the ground. "Lift-off" is laid
## over the launch so that it breaks off with the engine; in orbit two pieces take
## turns with long silences between. It listens to the flight and changes nothing.
const Files := preload("res://earned_eye/sound_files.gd")
const View := preload("res://earned_eye/departure_view.gd")
const BREAK_S := 42.0          # where Lift-off breaks off
const FADE_S := 2.5
const FIRST_REST_S := 40.0     # after the launch, or a save loaded up here
const REST_S := 100.0
const MOMENT_REST_S := 3.0     # something worth the voices has just happened
var player: AudioStreamPlayer
var piece := ""
var rest := FIRST_REST_S
var next := "music_piano"
var fade := 0.0                # above 0 while a piece is being taken away
var climbing := false
var played := false            # Lift-off has begun on this launch
var moments := {}              # what had already happened when last looked
var up := false

func _ready() -> void:
	player = AudioStreamPlayer.new()
	add_child(player)

## Seconds the player still has to watch before the engine stops.
static func watched_left(at: float, burn: float) -> float:
	var left := 0.0
	while at < burn:
		at += 0.05*View.rate(at, burn)
		left += 0.05
	return left

func start(name: String, from := 0.0) -> void:
	piece = name
	fade = 0.0
	player.stream = Files.stream(name)
	player.play(from)

func hush() -> void:
	player.stop()
	piece = ""
	fade = 0.0

## departure: get_departure, with "found"; voyage: get_voyage. gain 0 is off.
func follow(departure: Dictionary, voyage: Dictionary, gain: float, delta: float) -> void:
	var flying: bool = departure.get("flying", false)
	var orbit: bool = flying and departure.get("in_orbit", false)
	var now := {"found":bool(departure.get("found", false)), "voyage":bool(voyage.get("under_way", false))}
	if not flying:
		played = false
		if not piece.is_empty() and fade <= 0.0:
			fade = FADE_S
	elif not orbit and not climbing:
		played = false
		if piece != "music_liftoff":
			hush()
	if orbit and not up:
		rest = FIRST_REST_S
		next = "music_piano"
		moments = now
	climbing = flying and not orbit
	up = orbit
	if gain <= 0.0:
		hush()
		played = false
		return
	if fade > 0.0:
		fade -= delta
		if fade <= 0.0:
			hush()
	player.volume_db = linear_to_db(gain*(clampf(fade/FADE_S, 0.0, 1.0) if fade > 0.0 else 1.0))
	if not piece.is_empty() and not player.playing:
		piece = ""
	if climbing and not played:
		var left := watched_left(float(departure["seconds"]), float(departure["burn_s"]))
		if left <= BREAK_S:
			played = true
			start("music_liftoff", BREAK_S - left)
	elif orbit:
		for what in now:
			if now[what] and not moments.get(what, false):
				next = "music_voices"
				rest = minf(rest, MOMENT_REST_S)
		moments = now
		if piece.is_empty():
			rest -= delta
			if rest <= 0.0:
				start(next)
				next = "music_voices" if next == "music_piano" else "music_piano"
				rest = REST_S
