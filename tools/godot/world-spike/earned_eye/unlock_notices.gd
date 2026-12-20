extends RefCounted
## D03: say what a result just unlocked, where it is, and why, so the player
## does not have to rescan every list. Text and navigation only; nothing runs.

## A step is newly unlocked when a result opens it: it appears in this lot's
## list for the first time after the lot was already seen, or it is ready for the
## first time after some step on the lot has finished (first_ready_after_result).
## Readiness that later flickers with setup (seating, power, an occupied fixture)
## is not an unlock; the readiness checklist explains that. Never on first sight.
static func is_unlock(old_state: String, new_state: String, lot_seen: bool, first_ready_after_result: bool) -> bool:
	if new_state == "investigated" or not lot_seen:
		return false
	if old_state.is_empty():
		return true
	return first_ready_after_result and new_state == "ready" and old_state != "ready"

## A question finishes when it reaches investigated after being seen unfinished.
static func is_completion(old_state: String, new_state: String) -> bool:
	return new_state == "investigated" and not old_state.is_empty() and old_state != "investigated"

## Most recent steps are listed by the caller first; keep the box short.
const MAX_LINES := 3

## One line per unlocked step on the selected lot, naming its cause when known.
## unlocked: [{question, cause}] where cause is the finished step's question text or "".
static func summary(lot: String, unlocked: Array) -> String:
	if unlocked.is_empty():
		return ""
	var lines: Array[String] = ["NEW ON %s — %d step%s unlocked:" % [lot, unlocked.size(), "" if unlocked.size() == 1 else "s"]]
	for u in unlocked.slice(0, MAX_LINES):
		var cause: String = String(u.get("cause", ""))
		lines.append("• %s%s" % [u["question"], (" (unlocked by your result: %s)" % cause) if not cause.is_empty() else ""])
	if unlocked.size() > MAX_LINES:
		lines.append("• +%d more, marked NEW in the list" % (unlocked.size() - MAX_LINES))
	return "\n".join(lines)

## Tab caption: the module name, plus a count while unlocks are unacknowledged.
static func tab_label(module: String, pending: int) -> String:
	return module if pending <= 0 else "%s • %d new" % [module, pending]
