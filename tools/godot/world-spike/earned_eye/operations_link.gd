extends RefCounted
## Pure communications policy. Never infer a remote link from local asset presence.
const MAX_PENDING := 64
const TERMINAL := ["refused", "succeeded", "failed", "cancelled"]

static func assess(link: Dictionary, now: int, stale_after: int) -> Dictionary:
	var observed: Variant = link.get("observed_tick")
	var age: Variant = null
	if observed is int and observed >= 0 and observed <= now:
		age = now - observed
	var state := String(link.get("state", "unknown"))
	if state not in ["local", "connected", "disconnected", "out_of_range", "relay_unavailable"]:
		state = "unknown"
	var fresh: bool = age != null and age <= maxi(0, stale_after)
	var delay: Variant = link.get("delay_ticks")
	var valid_delay: bool = delay is int and delay >= 0
	var eligible: bool = fresh and state in ["local", "connected"] and valid_delay
	return {"state":state, "age_ticks":age, "fresh":fresh, "eligible":eligible, "delay_ticks":delay if valid_delay else null}

static func submit(queue: Dictionary, request: Dictionary, link: Dictionary, now: int, stale_after: int) -> Dictionary:
	var id := String(request.get("id", ""))
	var target := String(request.get("target", ""))
	if id.is_empty() or target.is_empty() or String(request.get("action", "")).is_empty():
		return {"state":"refused", "reason":"Invalid request identity"}
	if queue.has(id):
		var previous: Dictionary = queue[id]
		if previous["target"] != target or previous["action"] != String(request["action"]):
			return {"state":"refused", "reason":"Request identity collision"}
		return previous.duplicate(true)
	if queue.size() >= MAX_PENDING:
		return {"state":"refused", "reason":"Command ledger full"}
	var entry := {"id":id, "target":target, "action":String(request["action"]), "state":"awaiting_delivery", "submitted_tick":now}
	queue[id] = entry
	return advance(entry, link, now, stale_after)

static func advance(entry: Dictionary, link: Dictionary, now: int, stale_after: int) -> Dictionary:
	if entry.get("state") not in ["awaiting_delivery", "in_transit"]:
		return entry.duplicate(true)
	if now < int(entry.get("submitted_tick", now)):
		return entry.duplicate(true)
	var status := assess(link, now, stale_after)
	if not status["eligible"]:
		entry["state"] = "awaiting_delivery"
		entry.erase("due_tick")
		entry["reason"] = "Awaiting confirmed fresh communications"
	elif entry["state"] == "awaiting_delivery":
		entry["state"] = "in_transit"
		entry["due_tick"] = now + int(status["delay_ticks"])
		entry.erase("reason")
	if entry["state"] == "in_transit" and now >= int(entry["due_tick"]):
		entry["state"] = "delivered"
	return entry.duplicate(true)

static func receipt(entry: Dictionary, accepted: bool, reason: String) -> bool:
	if entry.get("state") != "delivered":
		return false
	entry["state"] = "accepted" if accepted else "refused"
	entry["reason"] = reason
	return true

static func finish(entry: Dictionary, succeeded: bool, reason: String) -> bool:
	if entry.get("state") != "accepted":
		return false
	entry["state"] = "succeeded" if succeeded else "failed"
	entry["reason"] = reason
	return true

static func cancel(entry: Dictionary) -> bool:
	if entry.get("state") not in ["awaiting_delivery", "in_transit"]:
		return false
	entry["state"] = "cancelled"
	entry.erase("due_tick")
	entry["reason"] = "Cancelled before delivery"
	return true

static func local_link(tick: int) -> Dictionary:
	return {"state":"local", "observed_tick":tick, "delay_ticks":0}

## Dispatch only a delivered command. The adapter must return an explicit receipt.
static func dispatch(entry: Dictionary, adapter: Callable) -> bool:
	if entry.get("state") != "delivered" or not adapter.is_valid():
		return false
	# Mark before calling to prevent reentrant dispatch.
	entry["state"] = "dispatching"
	var result: Variant = adapter.call(String(entry["target"]), String(entry["action"]))
	entry["state"] = "delivered"
	if not result is Dictionary or not result.get("accepted") is bool:
		return receipt(entry, false, "Adapter did not provide an explicit receipt")
	return receipt(entry, result["accepted"], String(result.get("reason", "")))
