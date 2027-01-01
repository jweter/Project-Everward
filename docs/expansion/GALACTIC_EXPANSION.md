# GAL — Distributed exploration and galactic expansion

Status: future design grounded in [Roadmap](../ROADMAP.md) Phases 7–8, 10–20; [unbounded control](../UNBOUNDED_MACHINE_CONTROL_AND_INDUSTRY.md), [voyage](../VOYAGE_MK1.md), [vision](../VISION.md). Existing bounded local flight is not full-system or interstellar simulation. [Program](README.md), [OPS](REMOTE_OPERATIONS_CENTER.md), [FLT](FLEET_AUTOMATION.md), [SCI](EXPLORATION_DISCOVERY.md), [SHP](SHIP_EVOLUTION.md).

## Fantasy
The player leaves home but never loses the history of what was built. A remote operations network grows from one station to multiple systems. Every distant discovery creates a new choice: visit personally, dispatch a probe/worker, establish another hub, investigate, settle, protect or continue. Time and distance matter; continued existence is self-directed rather than conquest or mandatory victory. The galaxy offers ongoing scientific and engineering challenges, not endless analogous map icons.

## Proposed architecture and play
- Region/system/body stable seeded identity, hierarchical coordinates and local render origins; lazy procedural generation with persistent observed/extracted changes and deterministic source records. Use canonical coordinate/time model; no precision workaround that alters authoritative motion. Travel consumes modeled resources, time and risk; different propulsion offers meaningful route and payload decisions.
- Locations and hubs have stores, infrastructure/roles, authority, local policies, last observation and confirmed messages. Asset state remains local. Communications respect propagation and network capability; messages carry issue time, arrival, acceptance and result; delayed local autonomy uses last received policy, not omniscience. Distinguish stale telemetry from confirmed events; optional bounded alert digests, prioritizable.
- Multi-hub industry: physical shipping, reservations, production, restart and repair; no instantly pooled galaxy inventory. Distant branches and descendants have persistent identities and meaningful choices; direct control when physically/communicatively possible, task/operational/doctrine as distance grows. Existing station and surface remain available for visits when reachable.
- Deterministic simulation detail tiers follow existing doctrine: detailed relevant local entities, event-based distant activity, aggregate ancient/remote branches, preserve balances and consequential history across transitions. Test migration and invariants; don't remove prototype guards or implement infinite active entities.
- Late-stage science: extreme astronomy, megastructures, high-generation design and speculative physics only at approved phase gates; new regions bring different questions and physical constraints. Avoid pseudo-scientific claims of actual FTL engineering. Neither a hard campaign endpoint nor limitless hardware resources is promised.

## Slices
| Slice | Deliverable | Proof |
|---|---|---|
| GAL-01 | Bounded second location with reproducible travel, retained dock identity and last-known status | Real route/fuel/return, correct scene context, saved location and untouched home stock |
| GAL-02 | One delayed command and report across bounded regions | No early result, duplicate suppression, link loss and recontact, local safe policy, save in transit |
| GAL-03 | Second operational hub and legitimate inter-site logistics | Separate ledger/ownership, physical route and cargo, no teleportation, local recovery and resume |
| GAL-04 | First genuinely interstellar journey after travel/propulsion phase requirements | Native trajectory and arrival, meaningful discovery, time and communications consequences, stable persistent identity |
| GAL-05 | Fidelity transition and large distributed network | Same seed/replay, conservation, history/ID preservation, load/CPU budgets below measured limits; no permanent arbitrary gameplay cap |
| GAL-06 | Long-run high-generation and extreme-science expansion | Large-scale numerical stability, diverse self-chosen long goals, continued discovery, visual scope/quality across graphics settings |

Evaluate actual enjoyment across long and short sessions: agency, discoveries worth investigating, infrastructure that continues usefully, understandable communication gaps, and no mandatory busywork. Human acceptance and test evidence must precede claims of galaxy-scale fun or performance.
