extends SceneTree
## Run Godot --script res://basin_bench.gd with a graphical display.
## Terrain-only wall intervals, not GPU timestamps or full gameplay FPS.
const Site = preload("res://earned_eye/crash_site.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Graphical display required")
		quit(2)
		return
	var site := Site.new()
	root.add_child(site)
	var ground := preload("res://earned_eye/crash_ground.gd").new()
	site.add_child(ground)
	ground.build(site, [], {})
	var sun := DirectionalLight3D.new()
	site.add_child(sun)
	sun.rotation_degrees = Vector3(-35, 40, 0)
	sun.shadow_enabled = true
	var camera := Camera3D.new()
	site.add_child(camera)
	camera.position = Vector3(-2, 2, 4)
	camera.rotation_degrees.x = -12
	for i in 60:
		await RenderingServer.frame_post_draw
	var samples: Array[int] = []
	var last := Time.get_ticks_usec()
	for i in 180:
		camera.position.x += 0.02
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		samples.append(now - last)
		last = now
	samples.sort()
	print("BASIN ", RenderingServer.get_video_adapter_name(), " ", root.size,
		" p50/p95/p99 us ", [samples[89], samples[170], samples[178]])
	var prefix := "user://basin_%d_" % Time.get_ticks_usec()
	for i in 3:
		camera.position.x += 0.02
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		if frame == null or frame.is_empty() or frame.save_png(prefix + str(i) + ".png") != OK:
			quit(3)
			return
	print("CAPTURE ", ProjectSettings.globalize_path(prefix))
	quit()
