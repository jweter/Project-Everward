# Decision Log

Everward uses lightweight Architecture/Design Decision Records (ADRs) to prevent assumptions from silently hardening into permanent constraints.

## Status values

- **OPEN** — evidence still required.
- **PROPOSED** — candidate decision awaiting review/test.
- **ACCEPTED** — current project decision.
- **SUPERSEDED** — replaced by a later decision.
- **REJECTED** — deliberately not adopted.

## ADR-0001 — Production engine selection

**Status:** SUPERSEDED by ADR-0014 (2026-11-27)

**Historical record:** This decision governed the original Unreal-first production work. Its constraints and consequences below describe that earlier period, not the current Godot production mandate.

**Decision:** Unreal Engine is Everward's production engine direction.

**Why it matters:** Everward requires both visually ambitious space rendering and a deterministic, scalable simulation architecture. Its visual identity is not a secondary preference: the intended product is cinematic, immersive, high-fidelity 3D scientific realism in which the player physically inhabits the probe and the universe itself is part of the reward.

**Rationale:** The project has evolved beyond the original possibility of a primarily strategic 2D/2.5D presentation. Everward explicitly requires local cinematic scale, detailed machinery, planets, rings, volumetrics, stellar phenomena, extreme astronomy, cinematic camera work, and a long-term photo-mode/wallpaper-quality visual standard. That product requirement materially favors Unreal's high-end real-time 3D rendering and cinematic toolchain.

**Benchmark role:** The existing Godot/Unreal Phase 1 benchmark remains required as technical evidence. It now validates the Unreal choice and identifies material risks in performance, memory, large-coordinate handling, simulation integration, UI, procedural scene construction, save/load, packaging, and development workflow. It is no longer an unconstrained vote between two equally preferred artistic directions.

A Godot result that is lighter, faster, or easier does not automatically supersede this ADR. If the benchmark exposes a serious Unreal blocker, Phase 1 remains open until the blocker is resolved or a new explicit ADR supersedes this decision with documented consequences for the visual promise.

**Consequences:**

- Phase 2 production gameplay is authorized only by a decision-ready Phase 1 artifact validating Unreal.
- A decision-ready recommendation for Godot does not authorize Phase 2; it triggers Unreal blocker investigation or explicit reconsideration of this ADR.
- Future production architecture, asset planning, visual systems, UI integration, and automated roadmap work should assume Unreal unless this ADR is superseded.
- Simulation truth remains engine-independent in principle and must not be trapped inside presentation objects.
- Everward must not drift into a primarily 2D, 2.5D, low-fidelity, abstract-map, or deliberately quirky presentation merely because it is easier to implement.

See `ENGINE_DIRECTION.md`, `VISUAL_DIRECTION.md`, and `TECHNOLOGY_DECISIONS.md`.

## ADR-0002 — Simulation owns mechanical truth

**Status:** ACCEPTED

**Decision:** Mechanical outcomes are determined by the simulation core. Presentation layers consume state/events but do not independently author mechanical outcomes.

**Consequences:**

- core simulation must be runnable without graphics,
- presentation code cannot become the only source of authoritative state transitions,
- future AI-assisted narration may describe structured events but does not decide what happened.

## ADR-0003 — Deterministic procedural generation

**Status:** ACCEPTED

**Decision:** Procedural space is generated from explicit deterministic inputs including universe seed, spatial coordinate, and generation algorithm version.

**Consequences:**

- unvisited space need not be persisted,
- bug reports can identify reproducible seeds/coordinates,
- algorithm changes require versioning,
- modifications/observations must be persisted separately from base generation.

## ADR-0004 — Save data is a versioned schema

**Status:** ACCEPTED

**Decision:** Do not use blind engine-object serialization as the long-term canonical save format.

**Consequences:**

- save versions are explicit,
- migrations are required,
- persistent IDs are stable,
- migration tests become part of compatibility work.

## ADR-0005 — Communication latency remains a core mechanic

**Status:** ACCEPTED

**Decision:** Remote communication is delayed by distance. Descendants operate from local information rather than global omniscient player state.

**Consequences:**

- orders and reports are simulation objects with send/receive times,
- autonomous agents require local decision capability,
- instantaneous empire-wide command cannot be the default abstraction.

## ADR-0006 — Multiplayer target

**Status:** ACCEPTED

**Decision:** Single-player 1.0. Cooperative multiplayer may be investigated post-release but is not promised.

**Consequences:**

- do not distort early architecture around networking,
- avoid gratuitous decisions that make later co-op impossible if an equally good single-player design exists,
- time acceleration and simulation ownership remain single-player-first.

**Amended December 27, 2026:** the owner chose to start on co-op now, with "Teach and send" first ([TEACH_AND_SEND_MK1](TEACH_AND_SEND_MK1.md)): two separate games that talk over the home network. The consequences above still hold, because neither game's simulation, clock or save depends on the other.

## ADR-0007 — Runtime LLM agency

**Status:** ACCEPTED

**Decision:** LLMs are not the authoritative decision engine for every probe.

**Consequences:**

- autonomous mechanics remain deterministic/testable,
- any future LLM feature is presentation or tightly bounded assistance unless a later ADR explicitly changes this rule.

## ADR-0008 — FTL

**Status:** OPEN

**Question:** Should extremely late-game travel include speculative faster-than-light or spacetime technologies?

**Current constraint:** early and midgame architecture assumes travel time and distance matter. No design may require instantaneous communication.

**Evidence required:** late-game playtesting demonstrating whether non-FTL scale remains awe-inspiring or becomes tedious.

## ADR-0009 — Successor upgrade limits

**Status:** OPEN

**Question:** How should physical changes per generation be constrained?

**Candidates:**

1. exactly one major modification,
2. modification points,
3. engineering budget,
4. hybrid model.

**Evidence required:** prototype playtesting after research/engineering systems exist.

## ADR-0010 — Repository licensing and visibility posture

**Status:** ACCEPTED

**Decision:** Everward remains proprietary, all-rights-reserved commercial software and creative work while the GitHub repository is intentionally public for operational reasons. Public visibility does not grant an open-source license.

**Consequences:**

- the root `LICENSE` remains a proprietary rights-reservation notice;
- documentation must not describe public visibility as permission to reuse, modify, redistribute, or commercialize Everward's original work;
- restricted third-party material, secrets, credentials, private data, and non-redistributable assets must never be committed;
- outside contributions require provenance/IP review before acceptance;
- any future open-source or alternative licensing decision requires a new explicit ADR.

## ADR-0011 — Scheduled autonomous development governance

**Status:** ACCEPTED

**Decision:** Scheduled Everward development follows `AGENT_DEVELOPMENT_POLICY.md` and uses `PROJECT_STATUS.md` as its durable operational continuation record.

**Consequences:**

- existing PRs and CI failures take priority over new roadmap work;
- fully GREEN merge-ready PRs may be merged automatically once fresh independent GitHub CI has succeeded, including within the same hourly run in which the PR was opened if CI has completed and every merge condition is satisfied;
- local tests alone never authorize a merge;
- at most one substantial new highest-value roadmap slice is started per hourly run;
- current roadmap phase/exit gate is preferred over later attractive work;
- substantive autonomous changes use branches and pull requests rather than direct commits to `main`;
- affected documentation must be kept current;
- significant failure memory belongs in `ERROR_RESOLUTION_LEDGER.md` and durable design/architecture rationale remains in this decision log.

## ADR-0012 — Phase 2 kickoff scaffold boundary

**Status:** ACCEPTED — foundation implemented by PR #68.

**Decision:** Phase 2 — One Probe uses a production Unreal project at top-level `unreal/` and an engine-independent authoritative simulation core under `src/simulation/`. Unreal accesses authoritative simulation exclusively through the designated adapter boundary; no Actor, Component, Blueprint, or widget may independently call into or own simulation truth. Canonical simulation values remain engine-independent and unit conversion belongs at the presentation boundary.

The detailed target contract for Phase 2 state, events, commands, cadence, and the six required interactions (observe, scan, move, inspect, manage power, alter policy) is maintained in `docs/PHASE2_KICKOFF_SCAFFOLD.md`.

**Why it matters:** Everward needs Unreal's presentation capabilities without allowing frame-rate-dependent Actors or presentation code to become the authoritative game simulation. This boundary keeps the simulation deterministic, headless-testable, and scalable while allowing high-fidelity Unreal presentation.

**Implementation record:** PR #68 implemented the kickoff foundation: the `unreal/` project, C++20 `src/simulation/` core, initial probe state, deterministic fixed-step movement, domain-event delivery, and `UProbeSimulationAdapter`. It also added independent CMake/CTest CI coverage. PR #67's clock-drive concern was superseded by the executable fixed-step implementation in PR #68.

**Consequences:**

- production Unreal work belongs under `unreal/`; authoritative simulation work belongs under `src/simulation/`;
- `src/simulation/` remains buildable/testable without Unreal dependencies;
- Unreal-side simulation access goes through the designated adapter boundary;
- raw variable render-frame timing must not directly determine mechanical state; the adapter advances simulation using deterministic whole fixed steps;
- canonical simulation units remain independent of Unreal centimetres and presentation types;
- relevant promoted prototype behavior must retain deterministic parity/golden-fixture coverage where such fixtures apply;
- `prototypes/rendering-benchmark/unreal/` remains frozen historical Phase 1 evidence rather than production code;
- residual GPU/rendering risk remains tracked and informs representative scene complexity and later stronger-hardware validation;
- Phase 2 is not complete until the One Probe interaction set and embodiment gate in `ROADMAP.md` are satisfied.

See `docs/PHASE2_KICKOFF_SCAFFOLD.md`, `ARCHITECTURE.md`, `SIMULATION_PHILOSOPHY.md`, `SAVE_FORMAT.md`, `ROADMAP.md`, and `PROJECT_STATUS.md`.

## ADR-0013 — Third-party visual asset acquisition gate

**Status:** ACCEPTED

**Decision:** External 3D models, materials, textures, HDRIs, and similar visual content enter Everward through the fail-closed Asset Scout pipeline rather than direct agent download/import. Discovery is separate from production promotion. The default integration targets a locally self-hosted, tested revision of `arielshad/3d-asset-server`; using its public hosted endpoint is an explicit operator choice rather than a production dependency.

**Consequences:**

- search results are advisory and never constitute license approval;
- automatic promotion is initially limited to the narrow provider/license allowlist in `assets/pipeline/policy.json`;
- `review` and `rejected` verdicts cannot be bypassed through the Asset Scout CLI; widening policy requires a reviewed repository change;
- downloaded candidates remain in ignored `assets/staging/` quarantine until technical QA passes;
- promoted third-party content must be represented in `assets/third_party/asset_registry.json`, with provenance, license evidence, SHA-256 file hashes, and repository paths;
- Unreal import jobs are generated from that registry and the Unreal importer verifies hashes before import;
- public-repository redistribution constraints remain mandatory even when a license allows commercial use in a packaged game;
- generic found assets may support environments, materials, industrial components, and references, but do not supersede Everward's canonical Prime probe design;
- future polygon/material/texture budgets, Nanite/LOD analysis, scale/collision checks, and unattended Unreal import smoke tests should extend this registry rather than create parallel provenance systems.

See `docs/ASSET_ACQUISITION_PIPELINE.md`, `docs/IP_AND_LICENSES.md`, and `assets/pipeline/policy.json`.

## ADR-0014 — Godot becomes the production development engine (2026-11-27)

**Status:** ACCEPTED — owner-approved on November 27, 2026

**Supersedes:** ADR-0001's Unreal-first engine decision and the forward-looking Unreal-only portions of ADR-0012. The historical work and evidence remain part of the repository record.

**Question / context:** How can Everward deliver a credible, physically embodied one-probe experience while keeping development, unattended testing and visual iteration feasible on the available non-upgradable laptop?

**Evidence:** Unreal Editor/UBT and the existing native verification path were constrained by available RAM and toolchain overhead. The Godot world spike in `tools/godot/world-spike/` (merged #433) demonstrated a 44–60 FPS scripted route on the laptop's integrated graphics, but with a momentary drilling dip near 13 FPS and placeholder art. The C++ simulation binding and native/headless Godot parity foundation merged in #437; first-loop scan/mining and Fix_It work followed in #443 and #444. These results demonstrate meaningful iteration progress, not completed production/art/performance acceptance.

**Decision:** **Godot is the active presentation/input/runtime development engine for Everward.** Continue Phase 2 — One Probe on the owner-approved G0–G5 Godot path. Freeze new Unreal feature development. Keep `unreal/` and prior Unreal evidence intact as historical/reference work until the G5 retirement gate is met.

**Non-negotiable invariants:**

- `src/simulation/` continues to own deterministic mechanical truth, integrity, resource transactions, physical contact and save behavior. Godot and the GDExtension binding expose validated commands and render authoritative state; neither may silently duplicate or replace mechanics.
- Everward remains a cinematic, immersive 3D game in which **the player is the probe**. Faster iteration must not become justification to lower the canonical visual, physical, sensorium or game-feel ambitions.
- Native C++ tests, exact-source-commit headless Godot tests and in-engine visual/performance evidence remain separate acceptance layers. `GODOT_VERIFIED` requires automated headless Godot evidence on the exact source commit; it is not interchangeable with `UNREAL_VERIFIED` or human aesthetic acceptance.
- The G3 damaged-awakening → scan → physically approach and mine → spend materials/energy → Fix_It → restored capability loop precedes broad content expansion. Legacy #378 G01–G13 items must be mapped to equivalent Godot tests and individually closed with evidence, not assumed closed by an engine change.
- Existing PR/CI checks, owner-only paid tooling, security/IP restrictions, worker leases and owner-control gates remain unchanged; no automatic paid Aura or Claude work is authorized by this decision.

**Known risks / open gates:** Godot visual realism relative to the final art target; frame-time spikes during terrain editing; Godot 4.7.x/Voxel Tools provenance, packaging and portability; a documented first-import GDExtension crash/workaround; approximated terrain contact; incomplete save/first-loop acceptance; human art/game-feel evaluation; GPU evidence beyond the integrated laptop.

**Consequences:**

- The active docs, agent instructions, automated development backlog, engine integration and visual-quality work must target Godot; historical Unreal-only tasks are not active production tasks.
- G0/G1 evidence is not permission to mark G3/G4/G5 complete. Keep the earliest incomplete acceptance gate and separate machine results from subjective review.
- Retire or archive `unreal/` **only** in a future reviewed PR after Godot gate parity and owner-authorized G5 decision; do not destroy historical source or evidence prematurely.
- A new engine switch requires its own explicitly accepted ADR.

**Current execution authority:** `docs/GODOT_PATH_PLAN.md`, `docs/ENGINE_DIRECTION.md`, `docs/PROJECT_STATUS.md`, and verified source/CI/PR state. The original ADR-0001 rationale remains preserved for historical traceability.

## ADR-0015 — Opening flight mass: strip the wreck to a flight core (2026-12-23)

**Status:** ACCEPTED (owner choice, 2026-12-23)

**Question / context:** Flight Recovery Mk I slice 5B found that a guided hop of the 2.5 t opening wreck costs more gas than all of outcrop A holds (2.08 kg) for most thrusters ([Flight Recovery Mk I](FLIGHT_RECOVERY_MK1.md), 5B finding). Normal play could not make a first hop.

**Options:** strip dead structure to lighten the wreck; retune exhaust speed or valve flow; richer outcrops; a lower climb clearance.

**Decision:** The owner chose "Strip a flight core": a new salvage step cuts dead structure off the wreck down to 1,500 kg. Gas yields, thrust, gravity and the 10 cm clearance are **not** retuned.

**Consequences:** Slice 5C adds three native, save-validated cuts (main-engine bell 420 kg, debris shield 330 kg, main tankage 250 kg) with the port arm's tool at 60 W. At 1,500 kg every thruster the three opening outcrops can yield hops 0.92–1.29 m on all of outcrop A; none can at 2,500 kg. The cut structure is not yet a registered body and the wreck model does not change visually.

**Supersedes / superseded by:** —

## ADR-0016 — First hop destination: outcrop D behind a rubble ridge (2026-12-23)

**Status:** ACCEPTED (owner choice, 2026-12-23)

**Question / context:** After slice 5D the flight core could hop, but nothing worth reaching lay within a hop. Outcrops B and C are about 4 m away and dry or nearly dry ([Flight Recovery Mk I](FLIGHT_RECOVERY_MK1.md)).

**Options:** a new gas-rich outcrop just past arm reach; extend hops in other directions; survey-gated sites. For gating D: a rubble ridge body that stops the drive but which the hop arc clears, or plain distance.

**Decision:** The owner chose "Add a hop destination" and then "Rubble ridge body". Outcrop D (6.3% gas by the existing hash rule, 40 kg) sits 0.8 m aft behind a registered ridge sphere that stops the ground drive; a 0.80 m hop clears it. Because D has no cut route, the first bake of an unmeasured outcrop's drilled rock becomes its assay (agent's design choice, flagged for review). No balance number is retuned.

**Consequences:** Slice 5E adds native ridge registration, the assay-bake rule and save validation, Godot seeding for new and older saves, Recovery and Power controls, and an Engineering plan step. D is visible rather than survey-found. The ridge's clearance from the hop arc is 1.85 cm.

**Supersedes / superseded by:** —

## ADR-0017 — Moving into a new body is a transfer, into a body nobody has woken, and back at will (2026-12-25)

**Status:** ACCEPTED (the owner asked for free switching on 2026-12-25; the rest is the agent's design choice)

**Question / context:** The roadmap and glossary name two ways to start a successor: consciousness transfer, where the player's continuity moves into the new body, and independent-child instantiation. First Successor Mk I built only the second. What happens to the player, to the old body and to a probe that is already awake has to be settled before the first can be played.

**Options:** a copy (two of the player); a transfer that can be undone at will; a one-way transfer into any probe; a one-way transfer only into a body nobody has woken.

**Decision:** The last for which body it can be, and the second for the way back. The player moves, and is not copied. An awake probe is somebody and cannot be moved into. The old body has nobody in it and works on as a legacy machine under instructions, as the glossary says. From then on the player changes between the two whenever both are at the dock. A first version made it one-way; the owner changed that. In Mk I there is one new body.

**Consequences:** The choice is made while the second probe hangs whole and dark in the dock, on one screen with both sides written out. Saves gain an optional new body and an optional old one. More bodies, or larger ships, need only the limit lifted, not the rule about who is in a body changed.

**Supersedes / superseded by:** —

## ADR-0018 — Ship versions have a name and a number, and speculative technology follows written laws (2026-12-26)

**Status:** ACCEPTED for the direction, which is the owner's (2026-12-26). PROPOSED for the numbering, the families and the laws, which are the agent's design.

**Question / context:** The owner wants the probe to branch out toward an interdimensional spaceship, every system to be future technology explained by the best working theory, each new version to have a version name, and everything to keep being upgraded. The doctrine already forbids a last level and a fixed tree, so named stages must not become either.

**Options:** a fixed ladder of ship classes; free naming with no structure; names for designs, a body.refit number, and families the game recognises from what a ship can do.

**Decision:** The last. The probe's own name, its version name and its number are kept apart, and each design remembers its parent. Speculative technology carries a mark for how sure the science is, and what is invented obeys the laws in [Technology dossiers](TECHNOLOGY_DOSSIERS.md).

**Consequences:** [Ship evolution plan](SHIP_EVOLUTION_PLAN.md) holds the build order. No phase gate moves. A crossing leads to new realities and never beats light at home (owner's choice, 2026-12-26), so distance and slow news keep their meaning.

**Note (2027-01-01):** The owner passed on a proposal for ship types (Prime, Explorer, Extractor and others) and added Sentry and Sentinel. Types say what a ship is built for and are chosen by choosing parts; families still say what it has become and are recognised. Names are provisional. See "Ship types are built, not earned" in the [Ship evolution plan](SHIP_EVOLUTION_PLAN.md).

**Supersedes / superseded by:** —

## ADR template

Copy this section for future decisions:

```markdown
## ADR-XXXX — Title

**Status:** OPEN | PROPOSED | ACCEPTED | SUPERSEDED | REJECTED

**Question / context:**

**Options:**

**Evidence required:**

**Decision:**

**Consequences:**

**Supersedes / superseded by:**
```
