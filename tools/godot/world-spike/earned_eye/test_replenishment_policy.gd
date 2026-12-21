extends SceneTree
const Policy = preload("res://earned_eye/replenishment_policy.gd")
func _initialize() -> void:
	var t: int = Policy.INTERVAL_TICKS
	var ok: bool = not Policy.due(t-1,0,0,true)
	ok = ok and Policy.due(t,0,0,true)
	ok = ok and not Policy.due(t,0,3,true)
	ok = ok and not Policy.due(t,0,0,false)
	ok = ok and not Policy.due(t,t+1,0,true)
	ok = ok and not Policy.due(t,0,-1,true)
	ok = ok and not Policy.due(t,t,0,true)
	ok = ok and Policy.identity(1) != Policy.identity(2)
	ok = ok and Policy.identity(0).is_empty()
	print("REPLENISHMENT_POLICY_PASS" if ok else "REPLENISHMENT_POLICY_FAIL")
	quit(0 if ok else 1)
