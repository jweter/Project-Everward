# OPS — Remote Operations Center

Status: design proposal. Phase 3–4 bootstrap; task/operational control grows in Phases 8/10. Existing foundations: [dock](../SPACE_DOCK_MK1.md), [dock works](../DOCK_WORKS_MK1.md), [freight](../FREIGHT_MK1.md), [voyage](../VOYAGE_MK1.md) and [unbounded control](../UNBOUNDED_MACHINE_CONTROL_AND_INDUSTRY.md). Do not claim existing dock is a complete remote network. [Program](README.md) / [GEN](GENESIS_CONTINUITY.md) / [STA](ORBITAL_STATION.md) / [FLT](FLEET_AUTOMATION.md).

## Player fantasy and UX
From the probe's own interface, establish a command post that can grow into a network. A contextual Orbit Operations screen has a spatial overview with asset list, selected asset details, communications/last contact, actual status and next action. Display location, power, fuel, cargo/stock, capacity, role, current task, task progress, blockers, and last confirmed tick where the native state supports each. Unknown is a value, not zero. Filter by home, role, active/idle/blocked/unknown; allow drill-down to available cameras and direct control only for accessible entities. Surface and orbit controls differ visibly; retain embodied pilot context and explicit transitions.

## Proposed model and boundaries
- First consume existing native orbit snapshot/worker fields, not a duplicate inventory or world state. Map stable identity and actual capabilities; unsupported commands are disabled with reason. Read-only first; no new network claims.
- A command lifecycle separates submitted, awaiting delivery, delivered, accepted/refused, executing, succeeded/failed/cancelled. Local immediate command still records result. Stop policy (finish safe action vs abort) is explicit. Requests are idempotent; acceptance is never inferred from send.
- Communications: sender and receiver, antenna capability, modeled path, observed tick, transit delay; local prototype may be immediate only when model permits. Distinguish no link, out of range, unavailable relay, query pending, last-known, and fresh. No FTL remote control.
- Prioritize attention: actionable blockers, actual completed events, filters and pause/safe points; no pressure notifications or mechanical obligation to micromanage. Fix_It explains an option and cost, player authorizes state-changing work.
- Proposed presentation contracts are versioned native DTOs, not independent simulation. Test target identity across save/load, selection refresh, refused commands and stale status.

## Delivery slices
| Slice | Scope | Exit evidence |
|---|---|---|
| OPS-01 | Read-only contextual orbital asset registry/control-center view using existing dock/workers | Grounded IDs/status/locations, missing telemetry labeled, controls discoverable; view updates on real state change, save/reload, low-spec readable; no new commands |
| OPS-02 | Existing native order adapter for a supported dock worker (survey/dig/stop where exposed) | Successful order/result, unsupported refusal, duplicate prevention, UI shows native reason; existing order semantics unchanged |
| OPS-03 | Communications-aware status and explicit queued/refused operations | Model link before queue; report age, disconnected/stale, resumed delivery and rejection; no ghost progress |
| OPS-04 | Multiple selectable assets/hubs, filters and notifications | Persistent identity and location, no orders to wrong asset, bounded update costs; compatibility with STA/FLT |
| OPS-05 | Authority and local doctrine handoff | Existing delayed communication and autonomy phase gates; accepted last instruction, observable local execution and safe override/return |

First implementation priority after current recovery gates: OPS-01 with real dock/worker evidence and exact-head tests, not a generic empire dashboard. Resolve possible #777 context/controls and #776 real-device issue in their existing lanes; do not declare them fixed by UI headless tests.

## OPS-01 implementation handoff — 2027-01-01

- Baseline: `dd02b59292ff799f09b90b5bb4f0063372100d3c`. The orbital Fleet page becomes the initial operations center; surface gameplay is unchanged. A read-only projection pulls live native departure, flight, dock, works, hauler, voyage, legacy and tick snapshots. It summarizes the current ship, constructed station/dock, builder, hauler, fabricator, diggers, survey probes, freighters and surveyed destinations without inventing assets or revealing undiscovered facts.
- Operators can filter by attention, station, worker or ship, inspect selection details and focus the existing local fleet controls. No remote action is executed by the new panel. Existing save formats, simulation authority, controls and CI engine/API pins remain unchanged. Asset identity is scoped to the current native slot; cross-site persistent identity, signals, link quality, per-asset power, command receipt and genuine remote telemetry age remain future work and are explicitly unknown where unavailable.
- Progression intent: preserve the crash site and make the orbital hub a meaningful next headquarters rather than an end screen. No fixed time-to-orbit target; optimize the clarity, discovery, choice and feedback of the learning loop. OPS-02 should add a validated, bounded command adapter using existing simulation authority, then subsequent slices can introduce persistent sites, network links and independently operated facilities.
- Local evidence: Godot 4.8 headless projection/UI suite reported `ORBITAL_OPS_PASS checks=38 failures=0`; native integration script parsed locally. Existing pinned CI pipeline now runs both the projection/UI suite and a native scene-backed dock/freight fixture integration test (including save/load and actual existing freighter command). Native scene-backed execution, exact-head hosted CI and independent review are required before merge; the local parser check is not a native scene execution or visual playtest.
