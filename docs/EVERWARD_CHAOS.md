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

## CHAOS-03: adversarial native scenarios (P0)

```sh
python tools/godot/playtest/run_chaos.py --godot /path/to/godot --project /path/to/prepared/project --out /path/to/new/adversarial-run --profile adversarial --seed 42 --timeout 600
```

A test-only driver uses fresh awakening scenes and only the checked-in `team_save.json`, `workers_save.json` and `orbit_save.json` fixtures for later stages. It accepts a bounded integer seed which shuffles cases, the initial refusal burst and the conflicting movement keys. No external save paths, arbitrary actions, live sessions, paid AI, or networking are used. The zero-energy case modifies an in-memory copy of a fresh test save to construct the boundary, then asks the native save validator to load it; it does not emulate an entire discharge cycle.

| Case | Required native evidence |
|---|---|
| Missing prerequisites | Eight refused starts/orders; the protected position, energy, inventory, job, drill and flight projection does not change. |
| Interrupted excavation | Start cut; duplicate and save refused while busy; cancel with no credit/refund; retry once for a single loose chip. |
| Factory and lab | Start manufacturing; reject second start; cancel without consuming rock or producing an upgrade; retry; disable cutting/fetching and stop the lab program. |
| Full cache | Fill via a native local parcel, refuse overflow, acknowledge a duplicate without mass gain, make room and retry. No peer, network or player data. |
| Conflicting remote commands | Reject invalid worker demand, select remote worker, conflicting keys plus terminal clearing without probe movement, disconnect optics and reject remote control. |
| Zero energy | Native-validated zero-energy test fixture; no free optics/stock; hibernate and advance bounded passive recharge with loads off. |
| Orbit | Orbit fixture active; relaunch refused; Space remains a flight input; B is a review and staying preserves orbit. |

The driver records an attempt before each grouped action and a result afterwards, with case/check identifiers, native tick, energy, inventory, details and success. A fully successful run requires every named check in all seven cases (32 total), matching seed, ordered case-local checks and final receipt. Explicit assertions classify FAIL; missing/incomplete/malformed evidence, timeout or refused environment never pass; engine errors require review. The report preserves last attempted/completed check and failing assertion details. The existing orbit CI job reuses its prepared native project for one run; uploads only the synthetic engine log and report (seven days). No more than 600 wall-clock seconds, fixed scenario loops and fixed assertions; no added long walk or parallel build. Headless/fixture checks are not rendered acceptance. Exact-build replay and broader resource-conservation oracles remain CHAOS-04/05. Persistent source identity and remote-control mechanics are separate product tasks; no changes to those systems in this slice.

## CHAOS-04: explicit opening replay and bounded failure reduction (P0)

Record a fresh **prepared test project**, then replay its exact action-and-wait plan in a new isolated process:

```sh
python tools/godot/playtest/replay_chaos.py record --godot /path/to/godot --project /path/to/prepared/project --out /path/to/new/source --build-id FULL_COMMIT_SHA --profile rebel --seed 42 --steps 24
python tools/godot/playtest/replay_chaos.py replay --godot /path/to/godot --project /path/to/prepared/project --source /path/to/new/source --out /path/to/new/replay --build-id FULL_COMMIT_SHA
python tools/godot/playtest/replay_chaos.py replay --godot /path/to/godot --project /path/to/prepared/project --source /path/to/new/failing-source --out /path/to/new/reduction --build-id FULL_COMMIT_SHA --reduce --max-trials 16 --total-timeout 600
```

* Uses the same real opening input executor and fixed step clock. The explicit allowlist admits 1–200 recorded actions with waits of 1–60 ticks; no arbitrary scripts, input paths, saves, or commands from a trace. Each trial has its own new home and marker. Seeded normal/rebel execution and its original limits are retained. Replay never falls back to seed generation.
* Source log and report are preserved. The manifest contains SHA-256 digests of both, the supplied full build commit, actual Godot executable and prepared project contents (including the native extension; derived `.godot` cache excluded). Identity is checked before and after execution. This is local provenance, not a signed attestation or a guarantee that the supplied commit was used to compile the runtime. A changed/mismatched bundle or legacy trace without the new manifest is not silently replayed.
* Ordered, paired native action/results, stable oracle IDs, receipt counts, native tick, observations, and final goals are validated. Exact replay requires the same outcome, action sequence, assertion IDs, receipt and tick; energy/inventory are compared with absolute tolerances of 1e-6 J and 1e-9 kg. A mismatch is not a replay success. Engine errors, timeouts, missing and corrupt traces remain inconclusive rather than automatically becoming gameplay defect fingerprints.
* A stable failure fingerprint combines the oracle ID with the triggering action, not its step index. The reducer starts only after the complete baseline reproduces and removes chunks of actions, retaining a shorter candidate only when a fresh native execution identifies the same first step-level oracle and triggering action. Final normal-player objectives (such as missing a specimen after shortening the route) are deliberately not reducible. The final candidate is independently rerun; unconfirmed or exhausted searches are explicitly reported. “ONE_MINIMAL” means no single action can be removed from the nonempty candidate with observed evidence, not a proof of globally shortest sequence.
* Reduction is bounded to 32 trial candidates, 300 seconds per process, 600 seconds of shared native trial budget, and a fresh confirmation if time remains. Stop on inconclusive evidence. Outputs are exclusive new directories; engine logs and per-trial reports plus `replay-summary.json` preserve attempts, matching fingerprints and the best candidate. A reproduced defect still exits nonzero. A disposable Godot smoke uses the unchanged driver with a tiny stub scene to verify a healthy replay, rejection of five invalid admissions, and deterministic reduction/confirmation of an injected failure; it never changes the real gameplay scene.
* CI keeps the two existing seeded rebel runs and adds one explicit native replay against the same built test project, with synthetic evidence only retained seven days. No autonomous issue creation, real campaign save, paid call, schedule, or visual acceptance. Adversarial cases are separate grouped scenario checks, not yet granular input sequences; guided and adversarial replay/reduction remain future extensions. Broader conservation/recovery/softlock oracles are the following milestone.

## CHAOS-05: native conservation and recovery (P0)

From the repository root, compile the test-only standalone executable against the same simulation core used by the Godot extension. Use new output directories:

```sh
g++ -std=c++20 -O0 -I src/simulation/include tools/godot/sim-binding/src/chaos_conservation_native.cpp -o /tmp/chaos-conservation-native
python tools/godot/playtest/run_conservation.py record --binary /tmp/chaos-conservation-native --repo . --out /tmp/conservation-source --build-id FULL_COMMIT_SHA
python tools/godot/playtest/run_conservation.py replay --binary /tmp/chaos-conservation-native --repo . --source /tmp/conservation-source --out /tmp/conservation-replay --build-id FULL_COMMIT_SHA
```

The six isolated native scenarios have 53 grouped commands and 338 required audits, including continuous energy/storage bounds. A refusal is not inherently a failure; the command's expected effect and its measured state changes are both checked.

| Case | Scoped ledger and recovery |
|---|---|
| Mining | Prepaid cut/drill energy, busy duplicate/checkpoint refusal, cancellation without credit/refund, two collected lots from the same source with matching material properties, fitted bit mass, two bulk drill passes against one source key with no new specimen IDs, solar recharge, and explicit daily rock replenishment. |
| Parcels | Local cache and outbound escrow, imported/exported receipts, blocked returns, duplicate receive and settlement, recovery exactly once after making room. |
| Manufacturing | Proven source stays proven, prepaid energy, no early rock debit, cancellation without material consumption, exactly one recipe debit and upgrade on retry, duplicate refused. |
| Mining bots | Existing worker fixture parked in memory at the station; cancel/retry assembly, exact independent cutter recipe mass, retention of the probe's own drill bit, duplicate bot refused. |
| Power | Native fixed-step solar/load balance, night, an explicitly native-validated 1 J fixture, depletion, refused power request, passive recharge with loads off, restart CPU. |
| Orbit | Native orbital fixture, refused relaunch, neutral coast, a single bounded thrust tick with expected gas debit, mirrored gas stock, neutral release while still in orbit. |

* Only the three bundled team/worker/orbit fixtures are read; cuts and drill work use a fresh native simulation. No arbitrary file input or save is written. The worker pause/parking and near-empty boundary are in-memory fixtures validated by the core; not full playthroughs. The parcel scenario uses local receipt APIs, not a network peer.
* Resource mass is reconciled per tested operation and scoped ledger; weather renewal is an explicit source term based on the authored return share and full node mass. It is not classified as duplication. This does not claim globally closed-world mass or change persistent node names, sample rules, replenishment, drill recipes, or other gameplay systems. The source-proven check concerns an existing native material proof, not an assertion of complete UI naming behavior.
* Each fresh subprocess admits only the exact declared case and a nonempty canonical prefix; no arbitrary reordering or generalized deeper minimization. The Python reader requires each cataloged oracle in order, recomputes numeric equality and bounds, validates receipt/ticks and distinguishes FAIL from INCONCLUSIVE. Failure fingerprints identify the case, action and oracle; a reproduced failure remains red. Successful shortened prefixes do not qualify as a whole-case pass.
* Record/replay preserves native log and report hashes, binary and bundled fixture SHA-256, supplied full build identifier, exact measured observations and failed-oracle fingerprints. Runtime identity must remain unchanged. The build identifier is supplied provenance, not signed compile attestation. The original is never overwritten. Replay is limited to a 120-second subprocess and 300-second shared budget; new outputs only. Optional repeated `--case` selects declared cases.
* CI reuses the orbit job and compiler; uploads synthetic manifests, logs and reports for seven days. Both recording and replay must pass. Existing real Godot control tests remain independent. Native headless evidence is not visual acceptance, a live-save migration, or proof the whole game is softlock-free. CHAOS-06 extends save/load and malformed-save recovery.

## CHAOS-06: persistence, corruption and recovery (P0)

Keep existing native and real Godot save semantics intact: a raw native load is refused during a busy arm job, while the real Save menu can restore a valid checkpoint by replacing that busy simulation. The test layer deliberately exercises both contracts; it does not introduce a new schema, modify resource identities, alter drill ownership or change existing saves.

```sh
g++ -std=c++20 -O0 -I src/simulation/include tools/godot/sim-binding/src/chaos_conservation_native.cpp -o /tmp/chaos-native
python tools/godot/playtest/run_conservation.py record --binary /tmp/chaos-native --repo . --out /tmp/persistence-source --build-id FULL_COMMIT_SHA --persistence
python tools/godot/playtest/run_conservation.py replay --binary /tmp/chaos-native --repo . --source /tmp/persistence-source --out /tmp/persistence-replay --build-id FULL_COMMIT_SHA --persistence
python tools/godot/playtest/run_chaos.py --godot /path/to/godot --project /path/to/prepared/project --out /path/to/new/save-ui --profile persistence-ui --build-id FULL_COMMIT_SHA
```

The native persistence selection adds six fresh-process cases, 40 grouped commands and 273 required audits. Record without `--persistence` still selects the original six conservation cases. The runner retains its canonical-prefix-only admission, shared 300-second and per-case 120-second limits and immutable hashed evidence.

| Case | Required evidence |
|---|---|
| Opening | Capture without mutation; advance; restore earlier exact canonical state in live and fresh cores; three repeat advance/restore cycles; stable resource mass; v1/v2 migration with empty generated-region registry. |
| Interrupted mining | Native save and load refused while cutting, with prepaid energy, job, clock and material unchanged; cancel; restore original checkpoint; mine and physically collect one lot, rewind and repeat with same exact state and no duplicated receipt or material. |
| Workers | Checked-in worker fixture; miner and scout identities, worker cutter, probe bit, source proof and upgrades retained; change real standing orders and restore three times. |
| Parcels | Save while a return is blocked by a full cache; retain native outbound escrow and receipt IDs; duplicate import acknowledged without credit; export to make room, return once; restore and repeat exact outcome. Local receipt API only, no network peer. |
| Orbit | Save before a real thrust tick; consume expected gas, restore in orbit and reproduce the same burn and full canonical native state. |
| Corruption | Eleven distinct malformed/invalid payloads (truncation, missing envelope/current field, future version, duplicate probe/deposit/worker, negative energy/inventory, future worker/proof). Reject each in both live and fresh cores; exact previously captured state stays unchanged, then a valid load and real tick recover. No external or player saves. |

Only explicitly cataloged restore actions may rewind time, and each restored-tick audit must match the earlier captured checkpoint and emitted result. Other tick regressions, forged/bad evidence, unsupported plans, missing receipts and timeouts cannot pass. Both SHA-256 identity and exact native observations must match on replay. Canonical native state comparison is byte-exact in this runtime; it is not a cross-platform or full-game determinism claim. Tests use three fixed bundled native fixtures and generated in-memory payloads; save payloads are not emitted or uploaded.

The Godot `persistence-ui` profile **reuses the full existing named-save script**, starts it in a new launcher-owned data home, and independently checks the actual home, marker and absence of campaign saves before scene construction. It adds seven ordered receipts: later named checkpoint, three repeat loads, new-session restoration, truncated outer file refusal, truncated embedded native save refusal, future native schema refusal, and preservation/use of valid neighboring files. Original UI assertions remain (names, duplicate filenames, confirmation/cancel, load while busy, save after failed order, legacy slot, damaged saves, deletion, collector compatibility); receipt requires original suite result and at least 76 original checks plus seven new checks. Only the single expected Godot JSON parser error during the deliberate truncated-outer test is admitted; other engine errors require review. No arbitrary external paths or live campaign. Direct historical test invocation remains supported; CI uses the guarded profile instead of running it twice.

The existing orbit job reuses its compiled native test binary and records/replays the added suite; the existing earned component test job replaces the direct save script invocation with the guarded launcher. Only synthetic logs/reports/manifests are retained for seven days, no fixture payload, player save or sandbox. Local native acceptance and hosted Godot integration are distinct; no rendered acceptance or proof against all possible save corruption. CHAOS-07 next: novice guidance driven by visible NEXT and detecting stalled or ambiguous actions.

## CHAOS-07: novice-player visible guidance and friction evidence (P1)

Use the existing guarded guided player with opt-in novice presentation mode. The
workshop CI walk uses it; the road and resume CI walks retain their existing
baseline behavior. There is no second long native test, new build or paid model.

```sh
python tools/godot/playtest/run_chaos.py --godot /path/to/godot --project /path/to/prepared/project --out /path/to/new/novice-workshop --profile guided-workshop --novice
```

The player reads the actual visible NEXT route from the guidance card's
HFlowContainer/Label tree, not the hidden source label. It presses the real
guide control and follows the rendered action text through the existing
deterministic keyboard/focused-control route adapter. Internal route module
identity is retained for dispatch and diagnostics, not as a substitute for
missing visible direction. This is a bounded scripted novice, not a
general-purpose language model, mouse/vision agent or human comprehension
study. Earlier chosen-goal, detour, resume and post-orbit subroutines retain
their original CHAOS-02 assertions; novice presentation receipts cover the
main guided decision loop, not every nested interaction.

| Finding | Evidence and meaning |
|---|---|
| NEXT missing, ambiguous, stale or disabled | Actual visible path list, separately captured authored path (display oracle only), card and button visibility/label/disabled state. Missing or multiple paths, inconsistent presentation or unusable guide button fail closed. |
| Focus/navigation problem | Opened screen and actual focused button, disabled state, hint, panel visibility. Missing/offscreen required focus is an objective failure. A disabled target or no recognized action is a review candidate; an unimplemented adapter is not necessarily a game bug. |
| Unexplained blocker or missing acquisition guidance | Button/card tooltip and visible NEED, WHERE, FIRST, BLOCKED icon topics/text. A disabled guide with no reason/setup/need is an objective failure. Missing part/material language without a visible location or acquisition action is a conservative candidate, not proof that no alternative path exists. |
| Stall and action oscillation | Four consecutive identical action/path pairs or eight alternating pairs without a scoped progress witness. Tick advance and energy drain alone are not progress. Meaningful changes in storage, gas, position/heading, fixture state/load, research receipts, phase work/temperature progress, eye or achieved milestones are recognized, plus energy gain during named recharge. These bounded witnesses can miss other progress; friction candidates remain reviewable even on a successful route. |

Every step records a card before the guide action, target after navigation
and result after acting, correlated by step, tick, action and milestone
counts with the existing guided receipts. The independent Python validator
rejects forged/missing/extra/incomplete receipts, wrong source routes and
mismatched outcomes. A complete legacy PASS cannot mask an objective novice
failure, and engine errors/timeouts remain non-passes. The report contains
underlying guided classification, novice classification, counters, last
observation, deduplicated SHA-256 finding identifiers, first/last step and
concrete before/result evidence. Finding summaries cap at 100 unique keys;
all occurrences are counted, including overflow. Candidate findings are
not automatically asserted failures or filed as issues, nor proof of a
non-recoverable softlock. CHAOS-08 will consume verified defect evidence.

Limits remain the existing 1,600 decisions and 3,600-second wall clock with
the same launcher-owned fresh-home marker and external-save refusal. The
script refuses novice mode without guarded guided mode. CI retains synthetic
engine/report evidence for seven days, and runs a small independent real
GuidanceCard node test with nine synthetic assertions (no native scene or
save). Headless node visibility is not pixel-level legibility or graphical
acceptance; no resource identity, inventory, drill ownership, remote-control
or production gameplay mechanics are changed. No automatic issue creation,
merge, release, schedule or resource admission change. Next CHAOS-08:
deduplicated, evidence-backed defect proposals and regression links.

## CHAOS-08: evidence-backed defect proposals

`tools/godot/playtest/triage_chaos.py` is an offline, proposal-only consumer
of original CHAOS evidence. It never launches the game or reads saves, talks
to GitHub, creates issues, merges, or changes release gates. Supply an exact
full reported commit ID, explicit original run directories and (where
available) original/replay pairs. Example (replace uppercase placeholders):

```sh
python tools/godot/playtest/triage_chaos.py --build-id FULL_COMMIT_SHA --out NEW_TRIAGE_DIR \
  --opening OPENING_SOURCE OPENING_REPLAY \
  --native NATIVE_SOURCE NATIVE_REPLAY \
  --run ADVERSARIAL_RUN --run GUIDED_RUN --run PERSISTENCE_UI_RUN
```

It writes only a **new**, disjoint directory containing `triage.json` and
`proposals.md`. Each proposal has a stable versioned SHA-256 key based on
the validated oracle and scope, grouping repeated source evidence by its
log digest (not by a timestamp, random seed or sandbox path). Original
logs and reports are reparsed using the owning CHAOS contracts; source
manifests, runtime identities and exact baseline replay are cross-checked.
Missing, corrupt or engine-error evidence remains diagnostic rather than a
gameplay defect. An objective failure with no exact replay is
`REPRODUCTION_REQUIRED`, never a reproduced defect. Complete exact replay
is `REVIEW_REPRODUCED_DEFECT`, not a declaration of root cause. Legacy
unkeyed assertion failures are diagnostics; novice heuristic friction
(e.g. unclear acquisition hints or repeated attempts without progress)
stays `FRICTION_REVIEW_ONLY`, not a defect issue. No pixel/rendered evidence
is claimed. Receipts are not cryptographic attestation of a running process.

GitHub deduplication is opt-in and read-only. An authorized reviewer can
export open **and closed** issues (include all pages) and supply the snapshot:

```sh
gh api --paginate --slurp 'repos/jweter/Project-Everward/issues?state=all&per_page=100' > issue-snapshot.json
python tools/godot/playtest/triage_chaos.py --build-id FULL_COMMIT_SHA --out NEW_TRIAGE_DIR \
  --opening OPENING_SOURCE OPENING_REPLAY --issues-json issue-snapshot.json
```

The snapshot is hashed; pull requests are ignored, issue URLs must match
this repository, and published reviewer-approved proposals can retain their
`<!-- everward-chaos-fingerprint: ... -->` marker for later lookup. Exact
open matches are link/update candidates, exact closed matches require review
for regression, multiple markers or exact title matches require human
deduplication. An absent marker is **not** proof no issue exists; without
a snapshot the result is `LOOKUP_REQUIRED`. Manually verify a fresh complete
issue list before any publication. No automatic GitHub writes exist.

Each objective proposal contains a scoped summary, safe placeholder
reproduction command, expected/observed assertion, reported build and hashes,
and regression acceptance criteria. The existing oracle is linked by its
name and, where available, original fingerprint; this is not evidence that
a fix or a new regression already exists. Private raw text, arguments, file
paths, screenshots, campaign saves and raw issue contents are excluded from
proposals. Follow [the established bug-report process](BUG_REPORTS.md) and
review/redact any attachments before manually promoting a proposal.

CI emits these two small reports alongside existing seven-day synthetic
opening, native conservation, native persistence, adversarial and guided
artifacts, including on earlier failures. Opening normal/rebel records retain
source hashes; an initial failed record attempts at most one bounded exact
replay (180-second shared budget) before propagating its original nonzero
exit. Existing healthy rebel deterministic comparison and replay remain.
A green triage report cannot turn a failed test gate green. Workflow
permissions stay contents-read, with no issue-write token, schedules, paid
work or production game changes.

Next CHAOS-09: rendered controls, UI readability and collision/graphics
evidence on an admitted idle machine; keep GPU acceptance distinct from
headless evidence.

## CHAOS-09: rendered opening evidence (admitted worker only)

The existing earned-eye opening scene is the test subject, not a staging
scene or mock UI. The opt-in `run_rendered_chaos.py` launcher creates a new
disposable home and invokes `chaos_rendered_probe.gd` with a bounded,
real-window scenario. It refuses regular headless execution before loading
the native scene. Run **only after the existing owner-authorized worker has
admitted the idle machine**; the explicit admission reference identifies an
external decision but does not grant, verify, or replace it. No schedule,
worker policy or automatic GPU session is added. Example (replace paths and
the existing admission reference; do not use a live player project or save):

```sh
python tools/godot/playtest/run_rendered_chaos.py --godot GODOT --project PREPARED_PROJECT \
  --build-id FULL_COMMIT_SHA --out NEW_DISJOINT_DIR --preset low --resolution 960x540 \
  --execute-rendered --admission-ref EXISTING_ADMISSION_REFERENCE
```

The prepared project must be imported with the matching native extension.
Choose low/medium/high and 960x540 or 1280x720; do not change the installed
engine pin. A fresh run has a 180-second maximum engine-process budget,
a strictly capped stdout transcript and a polled duplicate engine-log cap
(overshoot between polls is possible). The launcher does not start the
process without explicit execution and external-admission reference.
It fingerprints the executable and actual prepared source/assets before
and after. Derived import cache and runtime hashes are not signed
attestation. Headless, timeout, crash/device-loss, invalid/incomplete
receipts, or changed runtime fail closed as infrastructure evidence.

Five fixed captures show the blind terminal, powered view, Power page
with refused drive control, work view during specimen acquisition, and
post-acquisition. Real keyboard events exercise O, Tab, W, V and G, and
the actual Power module and native arm are observed. The bounded route
checks visible NEXT versus hidden source, named control, actual clipped
rectangles/font-size floor, disabled drive buttons, explained drive refusal
and unchanged native position, camera toggle without tick/energy spend,
and recovery with real storage credit. Shared existing mesh-triangle
occlusion math measures visible/held/clear pose counts using the original
absolute and fractional thresholds; verify a nonempty mesh set and joint
alignment to the native points within 0.01 m. This scopes evidence to camera
visibility and opening no-drive behavior, **not** exhaustive terrain or
physical collision detection.

The parser independently validates RGB/RGBA8 PNG structure, chunk CRCs,
bounded decompression, dimensions, capture-receipt SHA-256, sample diversity
and distinct frame samples. Ordered assertion and geometry counts must
agree with the original exit. Missing, corrupt, swapped, or forged metadata
is not a successful render. Uniform or duplicate frames are scoped objective
capture failures, not automatically an identified root cause. Reported
software or unknown adapters require review even with otherwise green
evidence. Adapter identity is engine-reported, not hardware attestation.
Capture-wait observations include event-loop/draw settling, not dedicated
GPU or steady-state frame-time benchmarks.

Output is `report.json`, `engine.log`, and five original PNGs in
`sandbox/frames`; do not publish raw screenshots without privacy review.
`PASS` on complete objective receipts is only scoped rendered evidence.
No OCR, text contrast, artistic quality, real-world collision certification,
frame-rate guarantee, device-loss fix, or G3/G4/R5/release acceptance is
inferred. Review the actual images for subjective readability and gameplay
feel; headless receipts never qualify as rendered evidence. No automatic
issue creation or merge.

The existing Godot parity component stage runs a small real Godot mesh
fixture (shared ray math) and explicitly requires the rendered runner to
refuse headless. The Python CHAOS regression suite validates synthetic
image/receipt contracts, PNG hashes/corruption, software/unknown renderer,
geometry, admission and process guards. It launches **no GPU sessions**
in hosted CI. The existing authoritative occlusion probe is retained with
unchanged thresholds and now uses the same extracted math. No production
gameplay, resource identity, drill ownership, saved-state format, or
remote-control behavior changes. Actual rendered evidence remains pending
until an admitted idle GPU worker executes the prepared runtime.

Next CHAOS-10: coverage-guided exploration and evolving action strategies
within existing budgets.

## CHAOS-10: bounded coverage-guided opening exploration

An opt-in headless campaign evolves legal action sequences from **observed**
opening replay receipts. It is independent of production AI and mining,
resource identity, inventory, drill ownership, remote controls or saves.
Use a prepared, imported test project with the matching native extension,
not a live player project. No external corpus/model or GPU is required.

```sh
python tools/godot/playtest/run_chaos_exploration.py --godot GODOT --project PREPARED_PROJECT \
  --build-id FULL_COMMIT_SHA --out NEW_DISJOINT_DIR --seed 42 --trials 8 \
  --steps 32 --total-steps 128 --total-timeout 180 --process-timeout 45
```

The initial legal route attempts specimen recovery and a checkpoint,
truncating the sequence if the action budget requires. Subsequent trials choose a previously witnessed prefix and an
unobserved outgoing action/wait class, favoring less-explored states then
longer prefixes; ties use a deterministic seed-derived SHA-256 ordering.
Only complete strict native replay receipts in unchanged prepared runtime
can contribute coverage. The finite abstraction uses last result, tick
and energy direction, storage empty/nonempty and observed checkpoint
availability. The initial state is a distinct sentinel. Waits are grouped
as short (1–3), medium (4–15), or long (16–60); generated representatives
are 1, 12 and 60 ticks. Exact planned actions and observations are retained
even when two transitions share an abstract edge. This is a scoped
**behavioral exploration proxy**, not source-line coverage, a guarantee
of every reachable state, a general language agent, or full progression.

Each attempt uses a fresh isolated data home and the existing guarded
explicit replay driver, rebel goals (no forced normal-route end objective)
and bounded launcher. Output is a new disjoint directory. The CLI caps at
16 trials, 32 actions/trial, 256 total planned actions, 600 seconds total
deadline, 120 seconds per child. Planned actions are reserved before
execution, even if a fault happens early. Runtime fingerprints are checked
before and after every trial. The deadline limits new process admission
and execution; hashing/cleanup can complete after it. Stdout is capped
at 8 MiB per trial and the duplicate Godot log monitored (short overshoot
possible). Sandbox save count depends on attempted actions; not a hard
filesystem quota. The existing driver never loads a campaign save.
Coverage is not credited on incomplete, invalid or changed-runtime receipts.
A mutated plan must re-observe the selected abstract state before its
appended action; witness drift stops the campaign as inconclusive.

`campaign.json` retains exact decisions (parent witness, chosen state and
action class), per-trial exit/validated trace, runtime identity, log
SHA-256, observed transition set, total reserved steps and stop reason.
Each `trial-XX/trial.json` and `engine.log` preserves its own evidence.
The first objective failure stops exploration; only if another full plan
fits the remaining trial/action/time budget, attempt an exact confirmation
using the same seed and plan in a new home. Compare the existing strict
ordered observations/oracle fingerprint with the original. A confirmed or
unconfirmed original defect remains nonzero; invalid/incomplete execution
is inconclusive and nonzero, not a defect. A PASS means only the executed
trials passed their scoped oracles, not that the frontier is exhausted.
Use `--minimum-trials N` to make early budget/frontier exhaustion nonzero
when fewer than N trials passed; CI requires all three planned trials.
No automatic issue creation, merge or owner admission changes.

Existing parity runs a three-trial bounded headless real opening campaign
and retains only synthetic test evidence (not live save contents), with
the existing job timeout and artifact retention. Python regressions include
deterministic selection, finite coverage, malformed/changed-runtime
refusal, budgets, fresh homes and failure confirmation. No new paid work,
worker schedule, engine pin, CI permission or release acceptance.

Next CHAOS-11: long-duration fleet and industrial-network scenarios with
explicit memory, runtime and size ceilings.

## CHAOS-11: bounded native fleet and industrial-network soak

Run actual native SimCore (same class as the Godot extension), using only
the checked-in `team_save.json` fixture. The existing two-miner team and
surveyor are exercised through native commands; surveyed sites may
legitimately refuse additional work. Two separate in-memory SimCore peers
exchange cached rock with the native parcel APIs. The fixture has legacy
worker bits: verify they stay owned by their respective worker; do not
rewrite them or grant a drill. The normal gameplay rules and saves are
unchanged. This is not a real network/socket, rendered, or large empire
stress test.

```sh
g++ -std=c++20 -O1 -I src/simulation/include tools/godot/sim-binding/src/chaos_fleet_soak.cpp -o /tmp/chaos-fleet
python tools/godot/playtest/run_fleet_soak.py --binary /tmp/chaos-fleet --repo . \
  --out NEW_DISJOINT_DIRECTORY --build-id FULL_COMMIT_SHA --epochs 120 --timeout 180 --memory-mib 512
```

Each epoch advances the fleet by 1,800 native fixed steps (30.0006
simulated seconds). The 120-epoch maximum covers about an hour of simulated
game time, not an hour of physical runtime. Team pause/restart happens
periodically; audits check native tick, actual observed changes in worker
state/cargo/position, exact team membership, physical worker bodies,
worker identities and drill bits, finite source capacity, extraction monotonicity and retained proof, energy/cargo/storage/cache bounds. Weather
renewal is allowed. Idle periods and extraction gain are recorded, not
automatically labeled softlocks; no claim of uninterrupted throughput or
that the surveyor finds a fresh site. A passing run needs at least one
observed worker-state/cargo/position change and all requested epochs.

Peers fill one cache using legitimate native transfers, refuse an additional
parcel, settle the refusal to its origin, then restore the transferred
stock. Subsequent 0.5 kg transfers alternate **successful** deliveries,
not raw epoch parity (every fourth epoch cancels an untold parcel). Each
accepted exchange verifies native sender debit, receipt ledger, duplicate
idempotency, told parcel cannot be unilaterally taken back, ack settlement,
and exact scoped settled cache-mass reconciliation. The outbox of an
already delivered parcel is a claim, not second physical mass; reconcile
settled boundaries only. Both peers serialize and re-load their bounded
state each epoch; fleet serializes without disrupting its continuous
simulation. No input save paths, persisted checkpoints, networking,
paid work or new schedules.

The Linux-only launcher enforces hard child RLIMIT_AS 128–1024 MiB
(default 512), RLIMIT_FSIZE 2 MiB raw log, disables core dumps, and a
1–300s process wall timeout. It refuses other platforms for execution
rather than silently omitting hard limits; offline parsing/tests are
portable. A fixed 4 MiB fixture-read and serialized-checkpoint acceptance ceiling
and 120-epoch cap bound evidence and workload; the three native contexts are fixed.
No allocation grants or external transport. The fingerprint of actual
binary, fixture and reported build identifier is checked before/after;
not signed build attestation. Hashing/cleanup overhead is outside the
child timeout. Native stdout and `report.json` are retained in a new
disjoint directory. Strict ordered receipt/required-audit validation, duplicate-key rejection
and fixed fixture capacity checks prevent incomplete or malformed evidence becoming green; objective
failure, resource exhaustion, invalid evidence or runtime change
all return nonzero with distinct trace classifications where possible.

Hosted Godot parity's existing orbit job executes and repeats 20 epochs
(10 simulated minutes) with 90s per process and 512 MiB address-space
ceilings; compares actual raw deterministic logs byte-for-byte and retains
both reports and logs for seven days. No new job or permission. This scoped
native evidence does not certify actual rendered gameplay, unrestricted
industrial scaling, a globally conserved economy, or G3/G4 release gates.

Next CHAOS-12: development-only replay and defect-triage dashboard.

## CHAOS-12: development-only offline replay and triage dashboard

Create one portable report for a single exact reported build from explicit
existing artifacts. Download/extract the relevant CI artifacts or use
local disposable test-run outputs. No server, dependencies beyond Python,
runtime launches, player saves, issue publication or credential access.

```sh
python tools/godot/playtest/dashboard_chaos.py --build-id FULL_COMMIT_SHA \
  --out NEW_DISJOINT_DIRECTORY \
  --opening OPENING_SOURCE OPENING_REPLAY \
  --native NATIVE_SOURCE NATIVE_REPLAY \
  --fleet FLEET_RUN --campaign EXPLORATION_CAMPAIGN \
  --rendered RENDERED_RUN
```

All input flags are optional/repeatable; supply at least one group.
`--run` accepts single normal/rebel, guided/novice, adversarial or UI
persistence launcher outputs. Optional `--issues-json` is the same
read-only issue inventory as CHAOS-08. Use only artifacts with the same
reported Git commit; a build mismatch is invalid evidence. For native
and opening pairs, the source and replay are independently parsed,
and exact reproduction is only credited by the CHAOS-08 receipt
checks. A raw PASS whose record manifest is missing or disagrees is
review-required when supplied as an opening pair; standalone raw runs
remain scoped receipts. Nonmatching replay/confirmation timelines are
review-required, not green confirmation. Open `index.html` locally; expand source/replay timelines,
review action/results/ticks/energy/storage, native audits, fleet
epochs/activity and validated rendered capture summaries. The page
links sections internally and has no scripts, remote dependencies
or execution controls. Original receipts stay untouched; hashes rather
than filesystem paths identify them. `dashboard.json` is the machine
readable index. Existing defect fingerprints and issue-snapshot
deduplication are preserved; copy inert reproduction text for manual
review, not a command executed by the dashboard. Newer fleet,
exploration and rendered audit failures are displayed as review
evidence, not automatically issued bug proposals. Exploration edges
are recomputed from validated receipts, not planned actions. Invalid
campaign aggregates invalidate the whole group; use explicit intact
artifacts rather than treating partial receipt coverage as a pass.
Rendered PNGs are checked in bounded temporary copies, not included
in the report. GPU admission, provenance and subjective acceptance
are not attested.

Bounded explicit input only: max 40 groups, 128 MiB total read,
16 MiB per file (owning parsers may be stricter), 4,000 projected
timeline rows with visible omission counts, and 8 MiB per output.
Invalid/missing input is recorded separately; report generation
exit zero does not mean that game tests passed. No original data,
release gates, engine pins or gameplay changed. The existing orbit
job generates its native conservation/persistence/fleet dashboard
even when earlier steps fail and retains both files for seven days.
No new job or schedule. This report complements the other existing
CHAOS artifacts and does not replace their checks.

Next CHAOS-13: existing Iron God/DevLink coordination integration.
No automatic admission, new schedules, changed budgets or paid AI.

### CHAOS-13 operational handoff (offline)

After the existing admitted worker has produced isolated evidence, the operator
can prepare a compact, path-free report for the existing SQLite/MCP mailbox:

```text
python tools/godot/playtest/operational_chaos.py --build-id FULL_COMMIT_SHA --normal NORMAL_DIR --novice NOVICE_DIR --rebel REBEL_RECORD_DIR --replay REBEL_REPLAY_DIR
```

The report reuses strict dashboard verification of raw logs. It refuses to
credit a different build, missing or wrong profile, plain guided mode as novice,
or an unconfirmed rebel replay. A friction candidate is review-only, not a
reproduced defect. Non-clear dispositions return exit 1; the JSON stays available
for the operator to review and transmit manually through the existing channel.
No new scheduler, mailbox, admission, game execution or release permission is
created. Exact-main gameplay and owner admission remain separate obligations.


## Milestone roadmap

| Milestone | Acceptance evidence |
|---|---|
| 01 (P0) | Real opening normal and rebel modes; repeated rebel seed produces identical action records; isolated saves; bounded process; regression coverage for missing or corrupt evidence. |
| 02 (P0) | Guided progression from fresh/resumed opening through mining, research, manufacturing and orbit; link existing guided-start harness rather than duplicate. |
| 03 (P0) | Adversarial interrupted jobs, conflicting control input, blocked storage, depleted power and transition scenarios; reject invalid actions without unintended state changes. |
| 04 (P0) | Explicit opening replay, bounded failure reduction and stable failure fingerprint; preserve original evidence. |
| 05 (P0) | Native material/energy conservation, prerequisites, critical inventory and recovery/softlock oracles, plus extend replay to deeper scenario actions. |
| 06 (P0) | Save/load during permitted and blocked states, corrupted saves and repeat restoration in disposable homes. |
| 07 (P1) | Novice bot driven by visible NEXT guidance, detects stalled or ambiguous actionable steps. |
| 08 (P1) | Deduplicated GitHub defect proposals containing reproducibility and regression evidence; no automatic merges. |
| 09 (P1) | Rendered controls, UI readability and collision/graphics evidence on an admitted idle machine. |
| 10 (P1) | Coverage-guided exploration and evolving action strategies within budgets. |
| 11 (P2) | Long-duration fleets/industrial networks with explicit memory, runtime and size ceilings. |
| 12 (P2) | Development-only replay and triage dashboard. |
| 13 (P1) | Existing Iron God/DevLink coordination integration; separate owner authorization for any schedule/resource change. |

Preserve the existing G3/G4 and R5 acceptance gates; do not substitute headless results for rendered GPU or subjective game-feel acceptance. Never run paid Aura or Claude sessions. CI and exact-head review remain authoritative.
