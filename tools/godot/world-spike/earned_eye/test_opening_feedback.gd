extends SceneTree
## Real opening, real GDExtension. All preferences and restores are isolated.
const Scene = preload("res://earned_eye/awakening.tscn")
var checks := 0
var failures := 0

## Desktop playtest mode "feedbacktest" (tools/godot/playtest/run_playtest.py).
const PlaytestEvidence = preload("res://earned_eye/playtest_evidence.gd")
var playtest: RefCounted = PlaytestEvidence.open("feedbacktest")
func finish_playtest(code: int) -> void:
	if playtest != null:
		playtest.finish(code)
	quit(code)
func check(ok: bool, label: String) -> void:
	checks += 1
	if playtest != null:
		playtest.check(label, ok)
	if not ok:
		failures += 1
		printerr("OPENING_FEEDBACK_FAIL ", label)

func _initialize() -> void:
	call_deferred("run")

func spawn_eye() -> Node:
	var eye := Scene.instantiate()
	eye.running = false
	root.add_child(eye)
	return eye

func run() -> void:
	var path := "user://test-opening-mix-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var eye = spawn_eye()
	if not eye.ready_for_boot or not eye.sim.has_method("poll_opening_cue"):
		printerr("OPENING_FEEDBACK_FAIL native binding unavailable")
		finish_playtest(1)
		return
	var t = eye.terminal
	var cues = eye.interface_cues
	var meter = t.reserve_strip
	var sim = eye.sim
	var initial: String = eye.capture_opening_checkpoint()
	check(not initial.is_empty() and cues.preference_path.is_empty(), "isolated launch")
	cues.load_preferences(path)
	check(not cues.enabled and cues.played_count == 0 and cues.cues.size() == 7, "fresh starts silent")
	check(meter.visible and meter.caption.text.contains("20%") and meter.caption.text.contains("90% target"), "true reserve and goal")
	for id in cues.cues:
		var wav: AudioStreamWAV = cues.cues[id]
		var pcm := wav.data
		var peak := 0
		for i in range(0, pcm.size(), 2):
			peak = maxi(peak, absi(pcm.decode_s16(i)))
		check(wav.mix_rate == 48000 and not wav.stereo and wav.loop_mode == AudioStreamWAV.LOOP_DISABLED, id + " one-shot format")
		check(peak > 1000 and peak < 32767 and pcm.decode_s16(0) == 0 and pcm.decode_s16(pcm.size() - 2) == 0, id + " audible PCM, no clipping, smooth ends")
		check(wav.get_length() < 0.3 and pcm == cues.Bank.render(id).data, id + " repeatable and bounded")
	t.show_module("Power")
	cues.master.button_pressed = true
	cues.master.pressed.emit()
	cues.interface_picker.item_selected.emit(0)
	cues.alert_picker.item_selected.emit(2)
	check(cues.enabled and cues.interface_level == 0 and cues.alert_level == 2 and not cues.save_failed, "two independent levels")
	check(eye.capture_opening_checkpoint() == initial, "editing audio leaves checkpoint identical")
	for dimensions in [Vector2i(960, 540), Vector2i(1280, 720)]:
		root.size = dimensions
		await process_frame
		await process_frame
		t.module_scroll.ensure_control_visible(cues.wins_picker)
		await process_frame
		var bounds := Rect2(Vector2.ZERO, Vector2(dimensions))
		check(bounds.encloses(t.menu.get_global_rect()) and bounds.encloses(meter.get_global_rect()), "pinned power readout fits " + str(dimensions))
		check(t.module_scroll.get_global_rect().encloses(cues.levels.get_global_rect()), "mix controls reachable " + str(dimensions))
	var restart = spawn_eye()
	restart.interface_cues.load_preferences(path)
	var prefs = restart.interface_cues
	cues.machine_picker.item_selected.emit(1)
	cues.music_picker.item_selected.emit(2)
	restart.interface_cues.load_preferences(path)
	check(prefs.enabled and prefs.master.button_pressed and prefs.interface_picker.selected == 0 and prefs.alert_picker.selected == 2 and prefs.machine_level == 1 and prefs.machine_picker.selected == 1 and prefs.music_level == 2 and prefs.music_picker.selected == 2, "fresh scene reads saved choices, machine and music levels included")
	check(eye.write_checkpoint_file(path, '{"version":1,"enabled":true,"interface":1,"alerts":2}'), "prepare a version 1 preference")
	restart.interface_cues.load_preferences(path)
	check(prefs.enabled and prefs.interface_level == 1 and prefs.machine_level == prefs.MACHINE_DEFAULT, "older preferences still load, machine sounds at the default level")
	check(eye.write_checkpoint_file(path, '{"version":2,"enabled":true,"interface":1,"alerts":2,"machine":4}'), "prepare a version 2 preference")
	restart.interface_cues.load_preferences(path)
	check(prefs.enabled and prefs.machine_level == 4 and prefs.music_level == prefs.MUSIC_DEFAULT, "preferences from before the music still load, music at the default level")
	check(eye.write_checkpoint_file(path, '{"version":4,"enabled":false,"interface":1,"alerts":2,"machine":4,"music":1,"wins":2}'), "prepare a version 4 preference")
	prefs.load_preferences(path)
	check(prefs.chosen and not prefs.enabled and prefs.wins_level == 2 and prefs.wins_style == "cheer", "preferences from before the choice of upgrade sounds keep sound off, and the horns")
	check(DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK, "a player who never chose anything")
	prefs.load_preferences(path)
	prefs.style_picker.item_selected.emit(prefs.Upgrades.index("piano"))
	prefs.load_preferences(path)
	check(prefs.wins_style == "piano" and prefs.style_picker.selected == prefs.Upgrades.index("piano") and not prefs.chosen, "picking an upgrade sound is remembered, and does not count as turning sound off")
	check(eye.write_checkpoint_file(path, '{"version":5,"enabled":true,"interface":1,"alerts":2,"machine":4,"music":1,"wins":2,"style":"kazoo"}'), "prepare an unknown sound")
	prefs.load_preferences(path)
	check(prefs.enabled and prefs.wins_style == "cheer", "a sound this copy does not have falls back to the horns")
	prefs.interface_picker.item_selected.emit(0)
	prefs.machine_picker.item_selected.emit(1)
	restart.queue_free()
	await process_frame
	check(eye.route_optical_power(true), "restore optical feed")
	var restored: String = eye.capture_opening_checkpoint()
	check(cues.last_event == "eye" and cues.played_count == 0, "muted confirmation is consumed")
	check(meter.caption.text.contains("if net draw holds"), "conditional draw estimate")
	check(eye.restore_opening_checkpoint(initial) and not eye.eye_online, "load blind checkpoint")
	check(eye.restore_opening_checkpoint(restored) and eye.eye_online, "load sighted checkpoint")
	check(cues.event_count == 1 and cues.enabled, "no replay or preference rollback")
	# The authored solar cycle and real 75 W draw cross the 10% floor.
	check(sim.advance_ticks(350000000), "run into darkness")
	eye.step(0.0)
	t.refresh()
	var warning: Dictionary = cues.last_delivery
	check(eye.survival_energy().critical and not eye.survival_energy().depleted, "critical reserve reached")
	check(warning.name == "critical" and warning.bus == "essential_alerts" and warning.gain == 0.5 and cues.played_count == 1 and cues.player.stream == cues.Files.stream("chime"), "the chime is heard with confirmations muted")
	check(warning.tick == sim.get_tick() and warning.id.ends_with(str(warning.tick)), "native occurrence identity")
	check(meter.caption.text.contains(warning.text) and eye.status.text.contains(warning.text), "same essential text in both views")
	check(t.guidance_state().module == "Power" and sim.get_storage_used_kg() == 0.0, "critical precedes empty inventory guidance")
	var before: String = sim.save_json()
	for i in 5:
		eye.step(0.0)
		t.refresh()
	check(cues.event_count == 2 and before == sim.save_json(), "no replay and no gameplay writes")
	var low: String = eye.capture_opening_checkpoint()
	check(eye.restore_opening_checkpoint(low) and not cues.player.playing and cues.event_count == 2, "restore stops active tone without replay")
	check(eye.route_optical_power(false) and t.guidance_state().module == "Power", "do not advise spending last reserve on camera")
	cues.set_enabled(false)
	check(sim.advance_ticks(80000000), "native CPU drains remaining charge")
	eye.step(0.0)
	check(cues.last_event == "empty" and not eye.eye_online and cues.played_count == 1, "blind depletion remains muted")
	check(meter.caption.text.contains("Battery empty") and eye.status.text.contains("Battery empty"), "offline text survives mute")
	cues.set_enabled(true)
	cues.interface_picker.item_selected.emit(4)
	t.recovery.select_recharge_target(0)
	check(cues.event_count == 3 and meter.caption.text.contains("50% target"), "changing target is silent")
	t.recovery.wait_to_target()
	check(not eye.eye_online and eye.survival_energy().hibernate and eye.survival_energy().charge_fraction >= 0.5, "earn recharge while blind")
	check(cues.last_event == "charged" and cues.played_count == 2 and meter.caption.text.contains("Target reached"), "one target receipt and visible restart advice")
	paused = true
	check(not cues.player.playing, "pause stops playback")
	paused = false
	eye.step(0.0)
	check(cues.played_count == 2, "unpause does not replay")
	for malformed in ["{", '{"version":2,"enabled":true,"interface":2,"alerts":3}', '{"version":3,"enabled":true,"interface":2,"alerts":3,"machine":2}', '{"version":2,"enabled":true,"interface":2,"alerts":3,"machine":7}', '{"version":1,"enabled":true,"interface":0.5,"alerts":3}']:
		check(eye.write_checkpoint_file(path, malformed), "prepare malformed preference")
		cues.load_preferences(path)
		check(not cues.enabled and not cues.master.button_pressed, "invalid preferences default to silence")
	check(DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK, "remove isolated fixture")
	eye.queue_free()
	await create_timer(0.5).timeout
	print("OPENING_FEEDBACK_", "PASS" if failures == 0 else "FAIL", " checks=", checks)
	finish_playtest(0 if failures == 0 else 1)
