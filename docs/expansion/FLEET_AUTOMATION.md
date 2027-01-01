# FLT — Autonomous fleets, gathering and logistics

Status: proposal, Phase 4–6/10. Existing [worker teams](../WORKER_TEAMS_MK1.md), [dock works](../DOCK_WORKS_MK1.md), [freight](../FREIGHT_MK1.md), [unbounded control](../UNBOUNDED_MACHINE_CONTROL_AND_INDUSTRY.md). [Program](README.md) / [OPS](REMOTE_OPERATIONS_CENTER.md) / [STA](ORBITAL_STATION.md).

## Player experience
Delegate familiar actions after learning them, not to eliminate meaningful decisions. Choose a project, target stock, priority, home, operating area and reserve policy; workers gather, mine, survey, transport, fabricate, build, maintain and recycle where their installed tools permit. Keep independent descendants distinct from task workers; later machines have local autonomy and consent/doctrine as designed. Direct control, task, operational and doctrine levels are complementary.

## Rules and systems
- Reusable order templates: survey targets, mine a known source with compatible drill, gather/haul stock to facility, deliver reserved material, build qualified module, tend production, repair/replace/salvage, recharge or return. Resource identities and source knowledge preserved. No drill bit disappears solely because installed; wear if and when native model supports it.
- Dispatch demand-driven: compare stockpile target to on-hand minus commitments and inbound reservation; respect capacity, energy/fuel reserves, worker capabilities, route risk, comms and dependencies. Existing local team scheduling reused. Deterministic ID tie-break. No double-reservation, no duplicate work on finite demand, no infinite loops if all blocked.
- Task progress: planned → waiting for feasible worker → reserved → travelling → working → returning/delivering → complete or clear reason. In-flight cargo belongs to carrier; cannot be present at both stores. Pause, reroute, cancel with safe return; interrupted or destroyed cargo treatment follows native rules.
- Player sees why idle: target reached, storage full, exhausted/depleted, tool missing, unreachable, reserve too low, station offline, communication unavailable. Suggest a concrete next option, don't auto-spend beyond policy. Event batching and alerts only when actionable.
- Scale local detailed physics; phase-appropriate deterministic event/aggregate simulation for distant units. Transfer between fidelities without changing total stock, time, IDs/history or consequential outcomes; retain ability to inspect individual relevant workers.

## Slices
| Slice | Deliverable | Evidence |
|---|---|---|
| FLT-01 | One existing miner/hauler and one stock demand at real dock | No idle grind, single reservation and exact delivery; wrong tool/full depot/refusal/recovery |
| FLT-02 | Reusable two-worker route/team and priorities | Disjoint assignments, no deadlock or double credit, competing requests and depleted source fallback |
| FLT-03 | Construction/tender/repair integration | Real materials transferred to station project; reserve and cancel; obsolete stock returns only via permitted recycler |
| FLT-04 | Multiple routes/facilities and home assignments | Source/target IDs, outbound/inbound capacity, out-of-range last-known status, save in transit |
| FLT-05 | Policies for distributed operations / scalability | Latency/local authority, deterministic replay, stress tests across fidelity boundaries, no permanent arbitrary cap |

Compare manually repeating a known task with delegation: fewer compulsory inputs, visible meaningful tradeoffs and no invisible income. Invalidate forged saves/reservations, test duplicated commands, worker loss, route changes, power interruption, no available worker, and save/reload while carrying.
