# OPS-02 — Local orbital command adapter

Draft implementation handoff, 2027-01-01. Depends on OPS-01 (#803). This is not a shipped feature.

## First playable increment
Expose one existing native dock-worker order directly from the selected orbital asset. Prefer survey or dig, whichever has a stable target and existing native refusal/result contract. Keep existing worker cards operational. Do not invent a second simulation, remote link, or new resource ledger.

## Implementation sequence
1. Inspect earned_eye/orbital_operations.gd, orbital_operations_model.gd, workers_panel.gd and test_orbital_operations_native.gd. Trace existing worker order from UI to native binding and authoritative state. Record actual method, arguments, result and target identity before wiring.
2. Write native fixture regression tests first: eligible selected worker accepts order; wrong or missing target refuses without mutation; unsupported action refuses; repeated submission cannot create a second order or consume resources twice; native refusal is visible. Run existing focused suite and capture expected failure before implementation.
3. Add a narrow adapter to the existing workers panel, using fresh native state at submission. Resolve selected asset identity again, reject stale selection, and route only allowlisted existing actions. Preserve native result and existing order semantics. Do not treat delivery as acceptance. Guard reentrant clicks; use native active-order state to reject duplicate work, not a permanent client-side lock.
4. Add contextual button and reason label to orbital_operations.gd. Keep unsupported actions disabled with explanation. Refresh from authoritative snapshot after attempt; do not show fabricated success or progress. Keep focus-existing-controls fallback. Surface gameplay remains unchanged.
5. Verify save/reload, selection changes, existing controls, native refusal, repeated clicks, and low-spec layout. Use existing Godot parity workflow and native fixture; preserve pinned engine/API and exact-head independent review gates.

## Acceptance matrix
| Scenario | Expected |
|---|---|
| Eligible worker | Exactly one native order, actual result shown |
| Missing or stale target | No mutation; explicit reason |
| Unsupported asset/action | Disabled or refused; no mutation |
| Native refusal | Actual refusal displayed; no ghost progress |
| Double submission | No duplicate order or resource debit |
| Save/load | Correct target and authoritative order state |
| Surface context | Existing controls unchanged |

## Out of scope
Communications delays, persistent cross-site identities, remote autonomous doctrine, new native order types, new save schema, and fleet-wide dispatch. These belong to subsequent OPS/FLT slices. No fixed time-to-orbit requirement or game ending.

## Review handoff
Claude/maintainer: implement the first native-backed action, run RED/GREEN focused tests and full applicable parity checks, inspect actual UI, and review exact head before merge. No tests executed for this documentation-only starter. No claim of runtime completion.
