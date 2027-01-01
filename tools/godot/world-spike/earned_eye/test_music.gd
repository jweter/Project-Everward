extends SceneTree
## When the music plays, and how the machines start and stop (docs/SOUND_AND_MUSIC_MK1.md).
const Music := preload("res://earned_eye/music.gd")
const Cues := preload("res://earned_eye/interface_cues.gd")
const Files := preload("res://earned_eye/sound_files.gd")
const View := preload("res://earned_eye/departure_view.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("MUSIC_FAIL ", label)

func _initialize() -> void:
	run.call_deferred()

func flight(at: float, burn: float, more := {}) -> Dictionary:
	var out := {"flying":true, "seconds":at, "burn_s":burn, "in_orbit":at >= burn}
	out.merge(more, true)
	return out

func run() -> void:
	var music: Node = Music.new()
	root.add_child(music)
	music.follow({}, {}, 1.0, 0.1)
	music.follow({"flying":false, "valid":true}, {}, 1.0, 500.0)
	check(music.piece.is_empty(), "the ground has no music")
	# However long the burn, the piece breaks off when the engine does.
	for burn in [60.0, 240.0, 340.0]:
		var at := 0.0
		var from := -1.0
		var watched := 0.0
		music.follow({}, {}, 1.0, 0.1)
		music.hush()
		while at < burn:
			music.follow(flight(at, burn), {}, 1.0, 0.05)
			if from < 0.0 and not music.piece.is_empty():
				from = Music.BREAK_S - Music.watched_left(at, burn)
				watched = 0.0
				check(absf(music.player.get_playback_position() - from) < 0.2, "it starts where the launch is, at burn %.0f" % burn)
			at += 0.05*View.rate(at, burn)
			watched += 0.05
		check(from >= 0.0 and absf(from + watched - Music.BREAK_S) < 0.15 and music.piece == "music_liftoff", "it breaks off with the engine, at burn %.0f: %.2f s" % [burn, from + watched])
		check(from < 0.1, "nothing of it is lost on a launch of the length the game flies") if burn > 100.0 else null
	# In orbit: the end of it, a silence, and then by turns.
	var up := flight(341.0, 340.0)
	music.follow(up, {}, 1.0, 0.1)
	check(music.piece == "music_liftoff" and music.player.playing, "the bells ring on in orbit")
	music.player.stop()
	music.follow(up, {}, 1.0, Music.FIRST_REST_S - 1.0)
	check(music.piece.is_empty(), "then it is quiet")
	music.follow(up, {}, 1.0, 1.1)
	check(music.piece == "music_piano", "the piano comes first")
	music.player.stop()
	music.follow(up, {}, 1.0, Music.REST_S[0] - 1.0)
	check(music.piece.is_empty(), "a silence between two pieces")
	# Hours in orbit: two whole rounds, heard one after the other.
	var order: Array = ["music_piano"]
	var rests := {}
	while order.size() < 2*Music.ORBIT.size():
		music.player.stop()
		music.follow(up, {}, 1.0, 0.1)
		var waited := 0.0
		while music.piece.is_empty() and waited < 200.0:
			music.follow(up, {}, 1.0, 1.0)
			waited += 1.0
		rests[snappedf(waited, 1.0)] = true
		order.append(music.piece)
	var first := order.slice(0, Music.ORBIT.size())
	var second := order.slice(Music.ORBIT.size())
	for part in [first, second]:
		part.sort()
	var all: Array = Music.ORBIT.duplicate()
	all.sort()
	check(first == all and second == all, "every piece is heard once before any comes again: %s" % [order])
	check(range(3, order.size()).all(func(i): return order[i] not in order.slice(i - 3, i)), "none comes back within three pieces")
	check(rests.size() > 3, "the silences differ")
	music.player.stop()
	music.follow(up, {}, 1.0, 1.0)
	# What is found brings the voices early, once.
	music.next = "music_piano"
	var found := flight(400.0, 340.0, {"found":true})
	music.follow(found, {}, 1.0, 1.0)
	music.follow(found, {}, 1.0, Music.MOMENT_REST_S)
	check(music.piece == "music_voices", "finding your stern brings the voices")
	music.player.stop()
	music.follow(found, {}, 1.0, 0.1)
	music.follow(found, {}, 1.0, 10.0)
	check(music.piece.is_empty(), "but only the first time")
	music.next = "music_piano"
	music.follow(found, {"under_way":true}, 1.0, 1.0)
	music.follow(found, {"under_way":true}, 1.0, Music.MOMENT_REST_S)
	check(music.piece == "music_voices", "setting out does too")
	# Back in the basin it fades, and a second launch has its music again.
	music.follow({"flying":false}, {}, 1.0, 1.0)
	check(music.player.playing and music.player.volume_db < 0.0, "it fades when you go back down")
	music.follow({"flying":false}, {}, 1.0, Music.FADE_S)
	check(not music.player.playing and music.piece.is_empty(), "and is gone")
	music.follow(flight(1.0, 60.0), {}, 1.0, 0.1)
	music.follow(flight(30.0, 60.0), {}, 1.0, 0.1)
	check(music.piece == "music_liftoff", "a second launch has its music")
	music.follow(flight(31.0, 60.0), {}, 0.0, 0.1)
	check(not music.player.playing, "switched off is off at once")
	music.follow(flight(32.0, 60.0), {}, 0.5, 0.1)
	check(music.piece == "music_liftoff" and music.player.get_playback_position() > 1.0, "switched on again it joins in at the right place")
	# A save loaded in orbit does not celebrate what was found long ago.
	music.follow({"flying":false}, {}, 1.0, 0.1)
	music.hush()
	music.follow(found, {}, 1.0, 1.0)
	music.follow(found, {}, 1.0, 10.0)
	check(music.piece.is_empty(), "a loaded game starts quietly")

	# The machines.
	var cues: Node = Cues.new()
	root.add_child(cues)
	cues.set_process(false)
	var drill: AudioStreamPlayer = cues.machine_players["drill"]
	cues.switch_loop("drill", true, 0.0)
	cues._process(0.1)
	var slow := drill.pitch_scale
	check(drill.playing and slow < 0.5, "a drill starts slowly")
	cues._process(2.0)
	check(drill.pitch_scale == 1.0 and drill.volume_db > slow, "and comes up to speed")
	cues.switch_loop("drill", false, 0.0)
	cues._process(0.3)
	check(drill.playing and drill.pitch_scale < 1.0, "it runs out")
	cues._process(1.0)
	check(not drill.playing, "and stops")
	cues.switch_loop("arm", true, 0.0)
	cues._process(0.1)
	cues.switch_loop("arm", false, 0.0)
	check(not cues.machine_players["arm_stop"].playing, "a twitch does not clunk")
	cues.switch_loop("arm", true, 0.0)
	cues._process(1.0)
	cues.switch_loop("arm", false, 0.0)
	check(cues.machine_players["arm_stop"].playing, "a real move ends on its brake")
	cues.switch_loop("jets", true, 0.0)
	cues.switch_loop("jets", false, 0.0)
	cues._process(0.1)
	check(not cues.machine_players["jets"].playing, "on and off within one frame leaves nothing running")
	cues.switch_loop("engine", true, 0.0)
	check(cues.machine_players["engine_start"].playing, "the engine lights with a bang")
	cues._process(1.0)
	cues.stop()
	var any := false
	for p in cues.machine_players.values():
		any = any or p.playing
	check(not any, "stop is silence")
	cues._process(1.0)
	check(not cues.machine_players["engine"].playing, "and stays it")
	music.queue_free()
	cues.queue_free()
	await create_timer(0.3).timeout
	print("MUSIC_", "PASS" if failures == 0 else "FAIL", " checks=", checks)
	quit(0 if failures == 0 else 1)
