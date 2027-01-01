extends SceneTree
const Link = preload("res://earned_eye/operations_link.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void:
	var queue := {}
	var request := {"id":"one", "target":"freighter:0", "action":"rest"}
	check(Link.submit(queue, request, {}, 10, 5)["state"] == "awaiting_delivery", "unknown link queues")
	var entry: Dictionary = queue["one"]
	check(not Link.receipt(entry, true, ""), "cannot accept before delivery")
	var connected := {"state":"connected", "observed_tick":12, "delay_ticks":3}
	check(Link.advance(entry, connected, 12, 5)["state"] == "in_transit", "fresh link starts transit")
	check(Link.advance(entry, {"state":"disconnected"}, 13, 5)["state"] == "awaiting_delivery", "lost link resets transit")
	connected["observed_tick"] = 20
	check(Link.advance(entry, connected, 20, 5)["state"] == "in_transit", "reconnect resumes delivery")
	check(Link.advance(entry, connected, 23, 5)["state"] == "delivered", "delivery after delay")
	check(Link.submit(queue, request, connected, 23, 5)["state"] == "delivered" and queue.size() == 1, "duplicate request idempotent")
	check(Link.receipt(entry, false, "native refusal"), "explicit refusal")
	check(not Link.finish(entry, true, ""), "refusal cannot become success")
	check(not Link.assess(connected, 30, 5)["eligible"], "stale link blocks delivery")
	check(not Link.assess(connected, 19, 5)["eligible"], "future observation invalid")
	check(Link.submit(queue, {"id":"two","target":"dock","action":"start"}, {"state":"local","observed_tick":30,"delay_ticks":0}, 30, 5)["state"] == "delivered", "explicit local link immediate")
	check(Link.receipt(queue["two"], true, "native accepted"), "acceptance explicit")
	check(Link.finish(queue["two"], true, "native completed"), "completion explicit")
	print("OPS_LINK_", "PASS" if failures == 0 else "FAIL", " failures=", failures)
	quit(0 if failures == 0 else 1)
