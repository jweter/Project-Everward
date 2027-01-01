extends Node
## The music (docs/SOUND_AND_MUSIC_MK1.md). None on the ground. "Lift-off" is laid
## over the launch so that it breaks off with the engine; in orbit the pieces below come
## in a new order each round, with silences between. It listens to the flight and changes nothing.
const Files := preload("res://earned_eye/sound_files.gd")
const View := preload("res://earned_eye/departure_view.gd")
const BREAK_S := 42.0          # where Lift-off breaks off
const FADE_S := 2.5
const FIRST_REST_S := 40.0     # after the launch, or a save loaded up here
const REST_S := [45.0, 110.0]  # the silence between two pieces, never the same length twice
const MOMENT_REST_S := 3.0     # something worth the voices has just happened
const ORBIT := ["music_piano", "music_voices", "music_far", "music_orrery", "music_tide", "music_workshop", "music_cello", "music_lanterns"]
var player: AudioStreamPlayer
var bag: Array = []            # what has not been heard in this round
var heard: Array = []          # the last few, which do not open the next round
var dice := RandomNumberGenerator.new()
var piece := ""
var rest := FIRST_REST_S
var next := "music_piano"
var fade := 0.0                # above 0 while a piece is being taken away
var climbing := false
var played := false            # Lift-off has begun on this launch
var moments := {}              # what had already happened when last looked
var up := false

func _ready() -> void:
	dice.randomize()
	player = AudioStreamPlayer.new()
	add_child(player)

## The next piece out of the bag. Every piece is heard once before any comes again, and the
## last three of one round are never the first of the next.
func draw() -> String:
	if bag.is_empty():
		bag = ORBIT.duplicate()
	var open := bag.filter(func(name): return name not in heard)
	var pick: String = open[dice.randi_range(0, open.size() - 1)] if not open.is_empty() else bag[0]
	return pick

## Counts whatever is played, also what a moment in the game called for.
func count(name: String) -> void:
	bag.erase(name)
	heard.append(name)
	if heard.size() > 3:
		heard.pop_front()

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
		bag = ORBIT.duplicate()
		heard = []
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
				count(next)
				next = draw()
				rest = dice.randf_range(REST_S[0], REST_S[1])
