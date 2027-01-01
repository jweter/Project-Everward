# STA — Modular orbital station and shipyard

Status: proposed; [Space Dock Mk I](../SPACE_DOCK_MK1.md) and [Dock Works Mk I](../DOCK_WORKS_MK1.md) describe bounded built foundations, not human-accepted free-orbit station. Phase 4–5 facilities; Phase 16 large structures. [Program](README.md), [OPS](REMOTE_OPERATIONS_CENTER.md), [FLT](FLEET_AUTOMATION.md), [RND](TECHNOLOGY_RESEARCH.md).

## Fantasy
The first dock becomes a recognizable home base. Build a ring, storage, power, antennas, manufacturing and later berths; watch builder drones assemble visible pieces from inventory, then feel the new capability. Return later to a materially changed station. The original anchored dock remains useful; a free-flying orbital station is a new infrastructure type only after native orbital/docking mechanics can support it. No conversion by label alone.

## Infrastructure rules
A facility identity has location/orbit or anchored body, supported attachment ports, commissioned modules, inventories and actual power/thermal/communication limits. A module revision has geometry/connectors, mass, material BOM, energy/time, tools and tests, capacity/rates and failure/recovery. Build order reserves stock; work consumes only on authoritative commit, tracks in-flight cargo and unfinished pieces. Cancellation returns only unspent or physically salvageable stock; incomplete modules are not operational. Construction collision/clearance, power readiness and connected networks determine operation, not graphic presence. Integrate existing dock builder and framework rather than replace; no inventory teleportation.

| Module family | Capability & meaningful choice |
|---|---|
| Frame/berth, clamps | physical access, size class, safe approach vs construction mass |
| Power/storage/heat | supply, reserve, charging, thermal budget, competing load priority |
| Cargo/logistics | segregated stock, loading rates, reservations and transfer routes |
| Antenna/relay/control | modeled range, availability, tracking and bandwidth vs power |
| Refinery/fabricator/recycler | real feed, yields, residue, throughput, maintenance |
| Laboratory/calibration | sample handling, quality, reproducibility and qualification |
| Construction/repair/shipyard | build, diagnose, replace modules/ships, tooling and clearance |
| Future habitat/stellar structures | defer until applicable biological/megascale science/phase gates |

## Slices
| Slice | Working result | Exit evidence |
|---|---|---|
| STA-01 | Inventory and attachment-facing module plan on existing dock; one data-driven functional addition | Actual available stock, clear prerequisite, native construction/refusal, visible new module, before/after capability |
| STA-02 | Power/storage/communications interconnected upgrades | Load shedding, no power or full stock blocker, physically transferred materials, save/reload mid-construction |
| STA-03 | Refining/fabrication/repair queue plus recycler | Recipe conservation, wear and waste, cancel and reclaim; multiple concurrent demand priorities |
| STA-04 | Safe docking and berth/ship service | Native contact/clearance/motion and valid fallback; headless and rendered flight/docking, no collision regression |
| STA-05 | Independently orbiting station and second facility only after native trajectory support | Stable identity/orbit, travel and transfers require actual resources/time, migration from existing dock |
| STA-06 | Modular shipyard/large structures as later phase permits | Qualification, construction milestones, scalable visible topology, deterministic aggregation stress tests |

Balance is a measured hypothesis. Do not hard-code a new permanent facility cap or remove existing bounded validators prematurely. Test real flows, lost connection, power interruption, limited stock, partial builds, save/restore, obsolete module recycling and comparable low/high quality experience.
