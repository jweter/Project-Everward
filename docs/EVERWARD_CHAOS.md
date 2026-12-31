# Everward CHAOS — autonomous gameplay testing

Owner direction, 2026-12-29: make local autonomous players exercise the real game, including deliberately unhelpful and out-of-order choices. This extends the existing guided-start and seeded controls exploration, not an AI service or a new simulation authority.

## CHAOS-01: opening sandbox and evidence (P0)

Run from the repository root with a prepared world-spike/earned-eye project and its compatible native extension:

```sh
python tools/godot/playtest/run_chaos.py --godot /path/to/godot --project /path/to/prepared/project --out /path/to/new/chaos-run --profile normal --seed 1 --steps 24
python tools/godot/playtest/run_chaos.py --godot /path/to/godot --project /path/to/prepared/project --out /path/to/new/rebel-run --profile rebel --seed 42 --steps 40
```

Windows: supply the Godot executable and prepared project as absolute paths. The runner sets isolated process data-home variables, and the Godot driver refuses to instantiate the scene unless its actual user data path is inside the new sandbox. Do not run against an open editor project; use a prepared test copy. No paid service, model, live campaign, network, release or scheduler is invoked. The test project needs the same native extension and scene assets as the existing earned-eye CI test.

* Normal: restore optics, close the computer, recover a specimen, wait, save, hibernate, restore; check actual inventory and checkpoint recovery.
* Rebel: attempt premature flight/drive, save, hibernate, restore, disconnect optics, then seeded random real controls and guidance. Rejected actions are not inherently failures. Energy and storage bounds are checked after each action. Native authority remains unchanged.
* Fixed step size 0.25 s, 17–200 decisions, at most 300 seconds wall-clock. Default 24 decisions and 120 seconds. No fabricated progression, arbitrary code injection or file paths from the bot.
* `engine.log` records each planned action before execution and result afterwards (index, action, wait ticks, native tick, energy, inventory, failure count); `report.json` records profile, seed, command, classification, process exit. Keep both and the isolated sandbox for triage. Use a new output path with identical seed/profile/steps and build to repeat the action sequence. A timeout, missing report or isolation refusal cannot pass; engine errors require review. Visual acceptance is NOT_RUN.
* Current scope is the opening only. The seed controls the action sequence, not a promise of cross-engine bitwise state replay. Real graphical/physics behavior, deeper progression, minimization, deduplication and autonomous defect filing are not yet delivered.

## CHAOS-02: guided progression and evidence (P0)

Use the same bounded launcher against the prepared native earned-eye project. No alternate gameplay driver, direct grants, external save inputs or changes to the resource/bot authorities are added.

```sh
python tools/godot/playtest/run_chaos.py --godot /path/to/godot --project /path/to/prepared/project --out /path/to/new/road-run --profile guided-road
python tools/godot/playtest/run_chaos.py --godot /path/to/godot --project /path/to/prepared/project --out /path/to/new/resume-run --profile guided-resume
python tools/godot/playtest/run_chaos.py --godot /path/to/godot --project /path/to/prepared/project --out /path/to/new/workshop-run --profile guided-workshop
```

* The real existing `test_guided_start.gd` follows the NEXT card. Road starts blind and goes through launch, orbit and existing post-orbit assertions. Workshop additionally requires the storage cache, research station, mining bot, independent retained probe drill, working bot, fabricator, survey bot and upgrades. Resume uses the harness's repeated in-memory checkpoints and new scene restoration, plus its orbital save checks; it must record actual reloads and at least 20 total loads. It does not load a player's external save.
* The launcher creates a new data home and marker; the script refuses before scene creation on a mismatched home, absent marker, external save flag or existing named/legacy saves. Keep the prepared test copy and output separate from the active game. The existing 1,600 decision cap is unchanged; guided wall-clock timeout defaults to and cannot exceed 3,600 seconds. Opening profiles retain the original limits.
* `engine.log` contains ordered `CHAOS_GUIDED` JSON events (decision before action, observed result, milestone, checkpoint reload, explicit failure, post-orbit phase, final receipt). `report.json` includes the last attempted guidance/module, last completed action, milestone list, counts, failures, exact reported build, exit and classification. It rejects missing, misordered, incomplete or inconsistent evidence, wrong routes and missing post-orbit/resume checks. Engine errors require review; a timeout is not a pass. First-filter ordering matches the existing native harness. It preserves the partial trace for debugging, not an exact full replay.
* The existing three hosted walk jobs use these profiles instead of running another set of long native tests. Each uploads only the synthetic engine log and report for seven days; no save payload. Legacy direct calls still work. Visual acceptance remains NOT_RUN. A successful road run alone cannot stand in for workshop/resume evidence.
* This slice does not implement persistent surveyed-node identity, additional remote-control features or new resource mechanics; those belong to product code and their own targeted QA. Rebellious deeper progression, interruptions and minimization remain later milestones.

## Milestone roadmap

| Milestone | Acceptance evidence |
|---|---|
| 01 (P0) | Real opening normal and rebel modes; repeated rebel seed produces identical action records; isolated saves; bounded process; regression coverage for missing or corrupt evidence. |
| 02 (P0) | Guided progression from fresh/resumed opening through mining, research, manufacturing and orbit; link existing guided-start harness rather than duplicate. |
| 03 (P0) | Adversarial interrupted jobs, conflicting control input, blocked storage, depleted power and transition scenarios; reject invalid actions without unintended state changes. |
| 04 (P0) | Native material/energy conservation, prerequisites, critical inventory and recovery/softlock oracles, with legitimate refusals distinguished from defects. |
| 05 (P0) | Exact-build replay, smallest failing action sequence, stable failure fingerprint; preserve original evidence. |
| 06 (P0) | Save/load during permitted and blocked states, corrupted saves and repeat restoration in disposable homes. |
| 07 (P1) | Novice bot driven by visible NEXT guidance, detects stalled or ambiguous actionable steps. |
| 08 (P1) | Deduplicated GitHub defect proposals containing reproducibility and regression evidence; no automatic merges. |
| 09 (P1) | Rendered controls, UI readability and collision/graphics evidence on an admitted idle machine. |
| 10 (P1) | Coverage-guided exploration and evolving action strategies within budgets. |
| 11 (P2) | Long-duration fleets/industrial networks with explicit memory, runtime and size ceilings. |
| 12 (P2) | Development-only replay and triage dashboard. |
| 13 (P1) | Existing Iron God/DevLink coordination integration; separate owner authorization for any schedule/resource change. |

Preserve the existing G3/G4 and R5 acceptance gates; do not substitute headless results for rendered GPU or subjective game-feel acceptance. Never run paid Aura or Claude sessions. CI and exact-head review remain authoritative.
