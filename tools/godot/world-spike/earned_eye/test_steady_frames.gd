extends SceneTree
## Fewer pixels when frames come slowly, more again when they do not, and never a flutter.
const Steady := preload("res://earned_eye/steady_frames.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	var s = Steady.new()
	check(run_for(s, 1.0/60.0, 30.0) == 1.0, "smooth play keeps every pixel")
	check(run_for(s, 0.05, 1.0) == 1.0, "a short stumble changes nothing")
	check(run_for(s, 0.05, 1.2) == 0.85, "slow frames cost one step")
	check(run_for(s, 0.05, 60.0) == 0.60, "it stops at the last step")
	check(run_for(s, 1.0/60.0, 20.0) == 0.60, "it is slow to ask for more after failing")
	check(s.follow(2.0, 1920) == 0.60, "one long frame says nothing")
	check(run_for(s, 1.0/60.0, 400.0) > 0.60, "time to spare gives pixels back")
	check(s.follow(0.05, 384) == 1.0, "a coarse eye is never cut")
	var stalls := Steady.new()
	check(stalls.follow(1.0, 1920) == 1.0, "one 1 FPS frame is a temporary stall")
	check(stalls.follow(1.0, 1920) == 0.85, "two consecutive 1 FPS frames reduce resolution")
	check(stalls.follow(1.0, 1920) == 0.85, "third stall holds its setting")
	check(stalls.follow(1.0, 1920) == 0.72, "repeated stalls reduce resolution again")
	check(stalls.follow(1.0, 1920) == 0.72, "avoid changing resolution every frame")
	check(stalls.follow(1.0, 1920) == 0.60, "slow GPU reaches bounded minimum")
	var wide_view := SubViewport.new()
	wide_view.size = Vector2i(2560, 1494)
	var scaling := Steady.new()
	scaling.apply(wide_view, 1.0)
	check(wide_view.scaling_3d_scale == 1.0, "initial stalled root frame leaves scale alone")
	scaling.apply(wide_view, 1.0)
	check(is_equal_approx(wide_view.scaling_3d_scale, 0.85), "wide root viewport downscales after persistent stall")
	# A previously wide viewport can become narrow when the player resizes.
	wide_view.size = Vector2i(800, 600)
	scaling.apply(wide_view, 1.0/60.0)
	check(is_equal_approx(wide_view.scaling_3d_scale, 1.0), "shrinking restores controller-owned resolution")
	check(wide_view.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR, "shrinking restores normal scaling mode")
	check(scaling.trust == Steady.TRUST, "shrinking resets adaptive recovery history")
	wide_view.size = Vector2i(2560, 1494)
	scaling.apply(wide_view, 1.0)
	check(is_equal_approx(wide_view.scaling_3d_scale, 1.0), "new wide session ignores first stall")
	scaling.apply(wide_view, 1.0)
	check(is_equal_approx(wide_view.scaling_3d_scale, 0.85), "new wide session adapts normally")
	var optical_view := SubViewport.new()
	optical_view.size = Vector2i(384, 216)
	var optical := Steady.new()
	optical.apply(optical_view, 1.0)
	optical.apply(optical_view, 1.0)
	check(optical_view.scaling_3d_scale == 1.0, "small optical feed remains pixel-accurate")
	wide_view.free()
	# An independently configured small viewport must not be overwritten.
	optical_view.scaling_3d_scale = 0.77
	optical.apply(optical_view, 1.0)
	check(is_equal_approx(optical_view.scaling_3d_scale, 0.77), "independent narrow scale is preserved")
	optical_view.free()
	var isolated := Steady.new()
	isolation_check(isolated)

	print("STEADY_FRAMES checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)

func isolation_check(s: RefCounted) -> void:
	check(s.follow(1.0, 1920) == 1.0, "first stall ignored")
	check(s.follow(1.0/60.0, 1920) == 1.0, "healthy frame resets stall streak")
	check(s.follow(1.0, 1920) == 1.0, "isolated second stall ignored")
	check(s.follow(1.0, 1920) == 0.85, "a persistent stall eventually adapts")
	check(s.follow(1.0, 384) == 1.0, "coarse feed stays unchanged after stalls")

func run_for(s, frame: float, seconds: float) -> float:
	var out := 1.0
	for i in range(int(seconds/frame)):
		out = s.follow(frame, 1920)
	return out

func check(good: bool, what: String) -> void:
	checks += 1
	if not good:
		failures += 1
		push_error("STEADY_FRAMES_FAIL "+what)
		print("STEADY_FRAMES_FAIL "+what)
