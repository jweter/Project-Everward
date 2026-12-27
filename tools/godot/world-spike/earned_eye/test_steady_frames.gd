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
	print("STEADY_FRAMES checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)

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
