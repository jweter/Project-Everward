extends SceneTree
## What the Dec 26 playtest reports asked for, through the real scene
## (docs/OWNER_PLAYTEST_2026-12-26_REMEDIATION.md).
const Scene = preload("res://earned_eye/awakening.tscn")
const CrashSite = preload("res://earned_eye/crash_site.gd")
const SampleLook = preload("res://earned_eye/sample_look.gd")
const OpticalFeed = preload("res://earned_eye/optical_feed.gd")
const Sounds = preload("res://earned_eye/machine_sounds.gd")
const Lab = preload("res://earned_eye/cell_lab_panel.gd")
const WorkNow = preload("res://earned_eye/work_now.gd")
const BOT := "crash-bot-01"
var checks := 0
var failures := 0
var eye: Node

## Stands in for the native side where only one answer matters.
class Job extends RefCounted:
	var kind := ""
	func get_outcrop_job() -> Dictionary:
		return {} if kind.is_empty() else {"kind": kind, "remaining_s": 5.0}

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("DECEMBER_PLAYTEST_FAIL ", label)

func run() -> void:
	rocks()
	colours()
	sounds()
	eye = Scene.instantiate()
	eye.running = false
	root.size = Vector2i(1600, 900)
	root.add_child(eye)
	check(eye.route_optical_power(true), "optics on")
	bench()
	battery()
	check(eye.sim.load_json(FileAccess.get_file_as_string("res://earned_eye/workers_save.json")), "the saved game loads")
	eye.set_survival_circuit(2, true)
	eye.step(0.05)
	eye.route_optical_power(true)
	await send_off()
	survey()
	line_up()
	eye.queue_free()
	print("DECEMBER_PLAYTEST_", "PASS" if failures == 0 else "FAIL", " checks=", checks)
	quit(0 if failures == 0 else 1)

func rocks() -> void:
	var looks := {}
	for n in range(1, 12):
		var lot := "awakening-lot-%02d" % n
		looks[str(SampleLook.look_of(lot))] = true
		check(SampleLook.look_of(lot + "-fresh-02") == SampleLook.look_of(lot), "a new piece looks like its source: " + lot)
	check(looks.size() == 11, "every specimen has a look of its own")
	check(SampleLook.look_of("crash-outcrop-a-cut-01") != SampleLook.look_of("crash-outcrop-b-cut-01"), "and so do the big rocks")

func colours() -> void:
	var filters := {"bands": ["red"], "selectivity": {"red": 0.4}}
	var driving: Dictionary = OpticalFeed.colour_mode(filters, true)
	check(driving["moving"] and OpticalFeed.colour_suffix(driving).ends_with("MONOCHROME WHILE MOVING"), "one filter gives no colour on the move")
	check(OpticalFeed.MOVING_NOTE.contains("one picture for each colour"), "and there are words for why")

func sounds() -> void:
	var job := Job.new()
	for pair in [["", ""], ["survey", ""], ["reading", ""], ["drill", "drill"], ["cut", "cut"], ["bot", "work"], ["furnace", "work"], ["fabricate", "work"], ["cast_part", "work"]]:
		job.kind = pair[0]
		check(Sounds.observe(job)["process"] == pair[1], "the sound of '%s'" % pair[0])
	check(Sounds.events({}, {"arm_moving": true})["loops"]["arm"] and Sounds.events({}, {"arm_moving": true, "arm_loaded": true})["loops"]["arm_heavy"], "fetching a specimen is heard, empty and loaded")

func bench() -> void:
	var b = eye.terminal.process_view.bench
	b.show_test("crush", {"lot": "awakening-lot-02", "fractured_at_n": 500.0}, {"outcome": "fractured", "tick": 7})
	check(b.shards.visible and not b.rock.visible, "a finished test shows how it ended")
	b.pose(0.0)
	check(b.rock.visible and not b.shards.visible, "played again, the rock is whole at first")
	b.pose(1.0)
	check(b.shards.visible and not b.rock.visible, "and broken at the end")

func battery() -> void:
	var lab = eye.terminal.cell_lab
	var cell := {"lot": "campaign-cell:awakening-lot-07", "thermal_tested": true, "cycles": 2, "qualified_candidate": true, "module_manufactured": false, "module_installed": false}
	lab.fold([])
	check(lab.assembly.visible and not lab.built_note.visible, "without a cell the four slots are open")
	lab.fold([cell])
	check(not lab.assembly.visible and lab.built_note.text.contains("passed its tests"), "with a good cell they are folded away: " + lab.built_note.text)
	lab.building_another = true
	lab.fold([cell])
	check(lab.assembly.visible and lab.built_note.text.contains("second one"), "until another is wanted")
	cell["qualified_candidate"] = false
	lab.fold([cell])
	check(lab.assembly.visible and not lab.built_note.visible, "a failed cell leaves them open")
	var list := OptionButton.new()
	Lab.add_lot(list, "awakening-lot-07-fresh-04")
	check(list.get_item_text(0) == "Specimen 7, piece 4" and lab._selected_text(list) == "awakening-lot-07-fresh-04", "lists show plain names and keep the stored one")
	list.free()

func send_off() -> void:
	var s = eye.send_off
	eye.sim.set_bot_working(BOT, false)
	s.forget()
	s.sync(0.1)
	check(not s.showing(), "nobody was sent")
	check(eye.sim.set_bot_working(BOT, true), "the bot takes the order")
	s.sync(0.1)
	check(s.showing() and WorkNow.read(eye)["scene"] == "worker" and WorkNow.read(eye)["title"].begins_with("Mining bot"), "sending it is shown: " + str(s.read()))
	check(s.view.render_target_update_mode == SubViewport.UPDATE_ALWAYS and s.camera.global_position.distance_to(eye.crash_site.bot_visual.global_position) < 4.0, "with a picture of the bot itself")
	var t = eye.terminal
	t.menu.show()
	t.show_module("Workers")
	t.work_panel.present(WorkNow.read(eye))
	for i in 4:
		await process_frame
	t.work_panel.present(WorkNow.read(eye))
	check(t.work_panel.screen.texture == s.view.get_texture(), "in the job panel, clear of every button")
	eye.sim.set_bot_working(BOT, false)
	s.sync(0.1)
	check(not s.showing() and s.view.render_target_update_mode == SubViewport.UPDATE_DISABLED, "calling it back ends it")
	eye.sim.set_bot_working(BOT, true)
	s.forget()
	s.sync(0.1)
	check(not s.showing(), "a loaded game brings no old news")

func survey() -> void:
	var r = eye.terminal.recovery
	r.empty_surveys.clear()
	r.lookout = Vector2.INF
	check(not r.next_lookout().is_finite(), "an unsearched place is worth a survey")
	r.empty_surveys.append(r.here())
	# The mark stays through the whole drive, not only until the searched ground ends.
	var first: Vector2 = r.next_lookout()
	r.empty_surveys = [first + r.here().direction_to(first) * 10.0] as Array[Vector2]
	r.lookout = first
	check(r.here().distance_to(r.empty_surveys[0]) > 9.0 and r.next_lookout() == first, "the mark stays until the probe is there")
	r.lookout = r.here() + Vector2(1.0, 0.0)
	check(not r.next_lookout().is_finite(), "once there, it is time to survey")
	r.lookout = Vector2.INF
	r.empty_surveys = [r.here()] as Array[Vector2]
	var seen: Array[Vector2] = []
	while r.next_lookout().is_finite() and seen.size() < 20:
		seen.append(r.next_lookout())
		check(seen[-1].distance_to(r.here()) > 2.0, "the next place is somewhere else")
		r.empty_surveys.append(seen[-1])
	check(not seen.is_empty(), "an empty survey names the next place")
	for crag in CrashSite.CRAGS:
		var at := Vector2(crag["native"][0], crag["native"][1])
		if at.y < 48.0:
			check(r.LOOKOUTS.any(func(spot): return spot.distance_to(at) < 7.5), "some place sees " + crag["id"])
			check(r.LOOKOUTS.all(func(spot): return spot.distance_to(at) > 2.5), "none stands on " + crag["id"])

## Standing right on a crag with the hull turned the wrong way, José said "You are
## here" and nothing told how to mine it. One key does it now.
func line_up() -> void:
	var g: Dictionary = CrashSite.CRAGS[0]
	var place := RegEx.create_from_string("\"position_m\":\\s*\\{[^}]*\\}")
	var text := FileAccess.get_file_as_string("res://earned_eye/workers_save.json")
	check(eye.sim.load_json(place.sub(text, "\"position_m\":{\"x\":%f,\"y\":%f,\"z\":-2.75}" % [g["native"][0] + 2.7, g["native"][1] - 1.4])), "the probe can stand beside the crag")
	eye.set_survival_circuit(2, true)
	eye.step(0.05)
	eye.route_optical_power(true)
	var r = eye.terminal.recovery
	eye.terminal.menu.hide()
	eye._refresh()
	check(r.rock_offset(g).length() < 3.2 and not r.floor_in_reach() and r.rock_order().get("job", "") == "line_up", "beside a crag it cannot reach, F lines up: " + str(r.rock_order()))
	check(eye.status.text.contains("F: Line up with crag G") and eye.hud.shown_keys.has(["F", "line up with the rock"]), "the screen says so: " + eye.status.text)
	var key := InputEventKey.new()
	key.keycode = KEY_F
	key.pressed = true
	eye._unhandled_key_input(key)
	check(r.jose_engaged, "F starts it: " + r.message)
	for i in 6000:
		eye.step(0.05)
		if not r.jose_engaged:
			break
	check(not r.jose_engaged and r.floor_in_reach(), "it ends with the crag in the arm's reach: " + r.jose_message)
	check(r.rock_order().get("job", "") == "drill", "and F drills next: " + str(r.rock_order()))
