extends RefCounted
## Pure scheduling policy; native world registration and checkpoint integration
## are deliberately separate. Never grants inventory or advances time.
const INTERVAL_TICKS: int = 120000000
const LOCAL_CAP: int = 3

static func due(now: int, last_spawn: int, reachable_count: int, safe_to_spawn: bool) -> bool:
	if now < 0 or last_spawn < 0 or last_spawn > now or reachable_count < 0:
		return false
	return safe_to_spawn and reachable_count < LOCAL_CAP and now - last_spawn >= INTERVAL_TICKS

static func identity(sequence: int) -> Dictionary:
	if sequence <= 0:
		return {}
	return {"id": "renewable-specimen-%d" % sequence, "lot": "renewable-lot-%d" % sequence}
