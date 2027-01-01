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
	check(Link.submit(queue, {"id":"one","target":"other","action":"rest"}, connected, 30, 5)["state"] == "refused", "identity collision refused")
	Link.submit(queue, {"id":"three","target":"dock","action":"start"}, {}, 30, 5)
	check(Link.cancel(queue["three"]), "undelivered command cancellable")
	check(Link.advance(queue["three"], Link.local_link(31), 31, 5)["state"] == "cancelled", "cancelled command cannot resume")
	Link.submit(queue, {"id":"four","target":"dock","action":"start"}, Link.local_link(31), 31, 5)
	var calls: Array[int] = [0]
	var adapter := func(_target: String, _action: String) -> Dictionary:
		calls[0] += 1
		return {"accepted":true,"reason":"explicit receipt"}
	check(Link.dispatch(queue["four"], adapter), "delivered command dispatched")
	check(not Link.dispatch(queue["four"], adapter) and calls[0] == 1, "dispatch cannot repeat")
	check(queue["four"]["state"] == "accepted", "dispatch does not imply completion")
	var family := Link.family_status({"ear":true,"heard":2,"coming":1,"unread":0})
	check(family["dish"] == "installed" and family["heard"] == 2, "native dish and message evidence projected")
	check(not Link.assess(family, 40, 5)["eligible"], "dish does not imply command connectivity")
	check(Link.family_status({})["heard"] == null, "missing message counts remain unknown")
	Link.submit(queue, {"id":"deadline","target":"dock","action":"start","expires_tick":45}, {}, 40, 5)
	check(Link.advance(queue["deadline"], Link.local_link(45), 45, 5)["state"] == "cancelled", "expired command cannot deliver")
	Link.submit(queue, {"id":"uncertain","target":"dock","action":"start"}, Link.local_link(40), 40, 5)
	var restored := Link.restore(Link.checkpoint(queue))
	check(restored["ok"], "valid checkpoint restores")
	check(restored["entries"]["uncertain"]["state"] == "uncertain", "delivered command requires reconciliation after reload")
	check(restored["entries"]["four"]["state"] == "accepted", "accepted receipt survives checkpoint")
	check(not Link.dispatch(restored["entries"]["uncertain"], adapter), "uncertain command cannot replay")
	check(not Link.restore({"version":99,"entries":{}})["ok"], "unsupported checkpoint rejected")
	var uncertain: Dictionary = restored["entries"]["uncertain"]
	check(not Link.reconcile(uncertain, {"id":"uncertain","target":"wrong","action":"start","accepted":true}), "wrong asset receipt rejected")
	check(Link.reconcile(uncertain, {"id":"uncertain","target":"dock","action":"start","accepted":true}), "matching native receipt reconciles")
	check(not Link.dispatch(uncertain, adapter), "reconciled command cannot replay")
	Link.submit(queue, {"id":"missing-receipt","target":"dock","action":"start"}, Link.local_link(50), 50, 5)
	check(not Link.dispatch(queue["missing-receipt"], func(_t, _a): return {}), "missing receipt is not acceptance")
	check(queue["missing-receipt"]["state"] == "uncertain", "missing receipt is not definitive refusal")
	check(not Link.dispatch(queue["missing-receipt"], adapter), "uncertain adapter result cannot replay")
	check(not Link.assess({"state":"connected","observed_tick":50,"delay_ticks":9223372036854775807}, 50, 5)["eligible"], "overflowing transit delay rejected")
	check(Link.submit(queue, {"id":"deadline","target":"dock","action":"start","expires_tick":60}, {}, 50, 5)["state"] == "refused", "changed deadline is identity collision")
	var separate := {}
	Link.submit(separate, {"id":"a","target":"site-a","action":"start"}, {}, 60, 5)
	Link.submit(separate, {"id":"b","target":"site-b","action":"start"}, {}, 60, 5)
	var delivered := Link.advance_pending(separate, {"site-a":Link.local_link(60)}, 60, 5)
	check(delivered.size() == 1 and separate["a"]["state"] == "delivered", "target-specific link delivers matching command")
	check(separate["b"]["state"] == "awaiting_delivery", "other target remains disconnected")
	check(Link.advance_pending(separate, {"site-a":Link.local_link(61)}, 61, 5).is_empty(), "delivered command not emitted twice")
	check(Link.ledger_summary(separate)["states"]["awaiting_delivery"] == 1, "ledger summary reflects actual state")
	print("OPS_LINK_", "PASS" if failures == 0 else "FAIL", " failures=", failures)
	quit(0 if failures == 0 else 1)
