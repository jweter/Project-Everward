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
	var valid_delay: bool = delay is int and delay >= 0 and now >= 0 and delay <= 9223372036854775807 - now
	var eligible: bool = fresh and state in ["local", "connected"] and valid_delay
	return {"state":state, "age_ticks":age, "fresh":fresh, "eligible":eligible, "delay_ticks":delay if valid_delay else null}

static func submit(queue: Dictionary, request: Dictionary, link: Dictionary, now: int, stale_after: int) -> Dictionary:
	var id := String(request.get("id", ""))
	var target := String(request.get("target", ""))
	if now < 0 or id.is_empty() or target.is_empty() or String(request.get("action", "")).is_empty():
		return {"state":"refused", "reason":"Invalid request identity"}
	if queue.has(id):
		var previous: Dictionary = queue[id]
		if previous["target"] != target or previous["action"] != String(request["action"]) or previous.get("expires_tick") != request.get("expires_tick"):
			return {"state":"refused", "reason":"Request identity collision"}
		return previous.duplicate(true)
	if queue.size() >= MAX_PENDING:
		return {"state":"refused", "reason":"Command ledger full"}
	var expiry: Variant = request.get("expires_tick")
	if expiry != null and (not expiry is int or expiry <= now):
		return {"state":"refused", "reason":"Invalid or expired deadline"}
	var entry := {"id":id, "target":target, "action":String(request["action"]), "state":"awaiting_delivery", "submitted_tick":now}
	if expiry != null:
		entry["expires_tick"] = expiry
	queue[id] = entry
	return advance(entry, link, now, stale_after)

static func advance(entry: Dictionary, link: Dictionary, now: int, stale_after: int) -> Dictionary:
	if entry.get("state") not in ["awaiting_delivery", "in_transit"]:
		return entry.duplicate(true)
	if now < int(entry.get("submitted_tick", now)):
		return entry.duplicate(true)
	if entry.has("expires_tick") and now >= int(entry["expires_tick"]):
		entry["state"] = "cancelled"
		entry["reason"] = "Expired before delivery"
		entry.erase("due_tick")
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
		entry["state"] = "uncertain"
		entry["reason"] = "Adapter did not provide an explicit receipt"
		return false
	return receipt(entry, result["accepted"], String(result.get("reason", "")))

## Local native bridge only. No antenna or remote path is inferred.
static func native_local(sim: Object, target: String, action: String) -> Dictionary:
	if not is_instance_valid(sim) or not sim.get_departure().get("in_orbit", false):
		return {"accepted":false,"reason":"Local orbital controls unavailable"}
	if target != "dock" or action not in ["both", "ice", "iron"]:
		return {"accepted":false,"reason":"Unsupported local command"}
	if not sim.get_dock().get("done", false):
		return {"accepted":false,"reason":"Complete the orbital dock first"}
	var info: Dictionary = sim.get_works()
	if not info.has("order"):
		return {"accepted":false,"reason":"Native order status unavailable"}
	if String(info["order"]) == action:
		return {"accepted":true,"reason":"Priority already assigned"}
	if not sim.order_digging(action):
		return {"accepted":false,"reason":"Native mining order refused"}
	return {"accepted":String(sim.get_works().get("order", "")) == action,"reason":"Native mining priority readback"}

static func execute_local_mining(sim: Object, priority: String) -> Dictionary:
	if not is_instance_valid(sim):
		return {"state":"refused","reason":"Native simulation unavailable"}
	var tick: int = sim.get_tick()
	var queue := {}
	var submitted := submit(queue, {"id":"local-mining","target":"dock","action":priority}, local_link(tick), tick, 0)
	if not queue.has("local-mining"):
		return submitted
	var entry: Dictionary = queue["local-mining"]
	dispatch(entry, func(target: String, action: String): return native_local(sim, target, action))
	return entry.duplicate(true)

## Only project player-visible communications fields already exposed by the family UI.
## Hardware and incoming messages are evidence, not proof of a bidirectional command path.
static func family_status(family: Dictionary) -> Dictionary:
	var dish := "unknown"
	if family.get("ear") is bool:
		dish = "installed" if family["ear"] else "not installed"
	var heard: Variant = family.get("heard")
	var coming: Variant = family.get("coming")
	var unread: Variant = family.get("unread")
	return {"dish":dish,"heard":heard if heard is int and heard >= 0 else null,
		"coming":coming if coming is int and coming >= 0 else null,
		"unread":unread if unread is int and unread >= 0 else null,
		"state":"unknown","observed_tick":null,"delay_ticks":null}

static func family_summary(status: Dictionary) -> String:
	var result := "Listening dish: " + String(status.get("dish", "unknown"))
	for key in ["heard", "coming", "unread"]:
		var value: Variant = status.get(key)
		result += " · %s: %s" % [key.capitalize(), str(value) if value != null else "Not reported"]
	return result + "\nRemote command path and last contact: not reported."

## Versioned checkpoint contract; caller owns durable storage.
static func checkpoint(queue: Dictionary) -> Dictionary:
	return {"version":1,"entries":queue.duplicate(true)}

static func restore(data: Dictionary) -> Dictionary:
	if data.get("version") != 1 or not data.get("entries") is Dictionary:
		return {"ok":false,"reason":"Unsupported ledger checkpoint"}
	var entries: Dictionary = data["entries"]
	if entries.size() > MAX_PENDING:
		return {"ok":false,"reason":"Ledger exceeds capacity"}
	var restored := {}
	for id in entries:
		var raw: Variant = entries[id]
		if not raw is Dictionary or raw.get("id") != id or String(raw.get("target", "")).is_empty() or String(raw.get("action", "")).is_empty() or not raw.get("submitted_tick") is int:
			return {"ok":false,"reason":"Invalid ledger entry"}
		var state := String(raw.get("state", ""))
		if state not in ["awaiting_delivery","in_transit","delivered","dispatching","accepted","refused","succeeded","failed","cancelled","uncertain"]:
			return {"ok":false,"reason":"Unknown command state"}
		if int(raw["submitted_tick"]) < 0:
			return {"ok":false,"reason":"Invalid submission tick"}
		if raw.has("expires_tick") and (not raw["expires_tick"] is int or raw["expires_tick"] <= raw["submitted_tick"]):
			return {"ok":false,"reason":"Invalid deadline"}
		var entry: Dictionary = raw.duplicate(true)
		if state == "in_transit":
			entry["state"] = "awaiting_delivery"
			entry.erase("due_tick")
		elif state in ["dispatching","delivered"]:
			entry["state"] = "uncertain"
			entry["reason"] = "Reconcile native receipt before any retry"
		restored[id] = entry
	return {"ok":true,"entries":restored}

## Reconcile uncertain delivery only with a trusted native receipt.
static func reconcile(entry: Dictionary, native_receipt: Dictionary) -> bool:
	if entry.get("state") != "uncertain":
		return false
	if native_receipt.get("id") != entry.get("id") or native_receipt.get("target") != entry.get("target") or native_receipt.get("action") != entry.get("action"):
		return false
	if not native_receipt.get("accepted") is bool:
		return false
	entry["state"] = "accepted" if native_receipt["accepted"] else "refused"
	entry["reason"] = String(native_receipt.get("reason", "Native receipt reconciled"))
	return true

## Advance only using observations keyed to the exact target.
## No shared/global link is assumed for distinct remote assets.
static func advance_pending(queue: Dictionary, links_by_target: Dictionary, now: int, stale_after: int) -> Array[Dictionary]:
	var delivered: Array[Dictionary] = []
	for id in queue:
		var entry: Dictionary = queue[id]
		if entry.get("state") not in ["awaiting_delivery", "in_transit"]:
			continue
		var target := String(entry["target"])
		var link: Dictionary = links_by_target.get(target, {})
		var result := advance(entry, link, now, stale_after)
		if result["state"] == "delivered":
			delivered.append(result)
	return delivered

static func ledger_summary(queue: Dictionary) -> Dictionary:
	var counts := {}
	for entry in queue.values():
		var state := String(entry.get("state", "unknown"))
		counts[state] = int(counts.get(state, 0)) + 1
	return {"capacity":MAX_PENDING,"used":queue.size(),"states":counts}
