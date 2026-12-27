extends RefCounted
## Keeps play smooth on whatever draws it: when frames come too slowly for a while,
## the scene is drawn with fewer pixels and scaled up; when there is time to spare
## again, it gets them back. It moves one step at a time and rarely, because a
## change every moment would be seen. Presentation only.
const STEPS: Array[float] = [1.0, 0.85, 0.72, 0.60]
const SLOW := 1.0/40.0     # below forty pictures a second it gives way
const EASY := 1.0/57.0
const PATIENCE := 1.5      # seconds of slow frames before a step down
const TRUST := 12.0        # seconds of easy ones before a step up, twice as long after each step down
const WIDE := 900          # narrower pictures cost too little to matter

var step := 0
var slow := 0.0
var easy := 0.0
var trust := TRUST

## The scale to draw at, given how long the last frame took.
func follow(delta: float, width: int) -> float:
	if width < WIDE:
		step = 0
		slow = 0.0
		easy = 0.0
		return 1.0
	# A single long frame is a load or a window being moved, not a slow machine.
	if delta > 0.25:
		return STEPS[step]
	slow = slow + delta if delta > SLOW else maxf(0.0, slow - delta*2.0)
	easy = easy + delta if delta < EASY else 0.0
	if slow > PATIENCE and step < STEPS.size() - 1:
		step += 1
		trust *= 2.0
		slow = 0.0
		easy = 0.0
	elif easy > trust and step > 0:
		step -= 1
		easy = 0.0
	return STEPS[step]

func apply(view: Viewport, delta: float) -> void:
	var scale := follow(delta, view.size.x)
	if view.size.x >= WIDE and not is_equal_approx(view.scaling_3d_scale, scale):
		view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
		view.scaling_3d_scale = scale
