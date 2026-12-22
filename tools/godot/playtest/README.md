# Everward Godot playtest runner (developer only)

One command plays the game's acceptance scenarios through the real Godot world spike (real key handler, the
simulation decides everything, nothing is edited to make a check pass) and writes one report.

```
python tools/godot/playtest/run_playtest.py --godot <godot editor exe>              # headless, the default suite
python tools/godot/playtest/run_playtest.py --godot <exe> --rendered --exclusive   # plus a windowed run with frames
```

Output (default `C:/IronGod/TestTemp/playtest/<UTC>/`): `playtest.json` (schema `everward.godot.playtest/1`),
`playtest.md`, `playtest.html`, and per run its `report.json` (exact commit, dirty state, extension MD5, engine,
timed events, checks; see `tools/godot/world-spike/evidence.gd`), `metrics.txt`, `engine.log` and any frames.

| Result | Meaning |
|---|---|
| PASS | the mode's report says PASS and the engine log has no script errors |
| FAIL | a check failed while every precondition held, or every check passed but the game exited abnormally (a crash on the way out is still a finding): the report lists the failed checks and the exact command to reproduce |
| REVIEW_REQUIRED | mechanics passed but a person must look: script errors, or rendered frames (never machine-passed) |
| ENVIRONMENT_FAILURE | the run could not establish its situation: report INCONCLUSIVE, no fresh report, timeout, too little RAM, or a rendered run that saved fewer frames than its mode takes (`openingtest` 8, `campaigntest` 9; legacy `visualtest` 3, `firstloop` 5) |

The runner decides whether a playtest is believed, so its own reading of the evidence is tested:
`python tools/godot/playtest/test_run_playtest.py` (no dependencies, seconds, no Godot) drives the real command line
against a stand-in executable that writes the evidence of a crashed run, a stale directory, a short rendered run, and
so on, and asserts the classification. Every runner defect found in review has a case here.

Evidence is never shared between runs: only a `report.json` and frames written after the run started count, and a run directory that already holds evidence stops that run instead of mixing the two.

Headless runs record the visual status `NOT_RUN`; only `--rendered` renders. Exit code 0 for PASS or
REVIEW_REQUIRED overall, 1 for FAIL, 2 for ENVIRONMENT_FAILURE.

### The default suite: the game as it ships

The game starts in `res://earned_eye/awakening.tscn`: the probe wakes blind and immobile and earns its eye, its arm
and later its drive. The default suite plays that opening. Every mode except `openingtest` and `planstest` is one of
the earned-eye test scripts run as a playtest (`--script res://earned_eye/<test>.gd -- --playtest=<mode> --out=DIR`,
see `earned_eye/playtest_evidence.gd`), so its own checks land in `report.json`. Without `--playtest` the same
scripts are ordinary headless tests, as in CI.

| Mode | What it plays |
|---|---|
| `openingtest` | the opening from blind to hibernation through the real control path (`test_player_experience.gd`) |
| `controltest` | every opening key in the real key handler (O, X, V, M, Tab, F5, N, G, H, C) with the effect each must have, and that the probe never moves: no drive is installed (`test_playtest_controls.gd`) |
| `exploretest` | seeded random keys, module switches, guidance buttons, recoveries and waits; after each one energy stays in range, storage never shrinks or overflows, the probe stays put, every Engineering plan passes its audit, and a save reloads identically. `--seed` and `--explore-steps` (default 40) replay the same trace |
| `researchtest` | the research terminal and its experiments (`test_research_terminal.gd`) |
| `miningtest` | outcrop recovery and storage (`test_outcrop_mining.gd`) |
| `savetest` | named save games: save under a typed name, list, load any save (also mid-job), delete, damaged files. Uses its own folder, never the player's saves (`test_save_games.gd`) |
| `feedbacktest` | what the player is told after each action (`test_opening_feedback.gd`) |
| `engineeringtest` | the Engineering terminal and its plans (`test_engineering_terminal.gd`) |
| `planstest` | the Engineering plan smoke check, below |
| `campaigntest` | rendered only: the whole campaign in a window, photographing the battery bench at four checkpoints and the metrology screen (9 frames, REVIEW_REQUIRED) |

`--rendered --exclusive` adds the rendered `openingtest` (8 frames) and `campaigntest` (9 frames). Both are
REVIEW_REQUIRED: a person looks at the frames.

`planstest` is the Engineering plan smoke check. It plays the whole earned-eye campaign headless
(`res://earned_eye/test_integrated_progression.gd -- --planstest`) and, before every experiment and after each
install, checks every Engineering project's plan: it is not empty, has one NEXT step, that step exists in Research
(or opens a real module or project) and is not a dead end the native gates can never clear, finished hardware has no
open install step, and "Go to step" opens exactly that step without changing the save. It always runs headless.

### Legacy voxel prototype modes

`main.tscn`, the free-flying voxel prototype from the Unreal-era design, still has its own modes. They are no longer
in the default suite and run only by name, e.g. `--modes firstloop,visualtest --rendered --exclusive`:
`firstloop`, `powertest`, `hudtest`, `approachtest`, `contacttest`, `visualtest` (machine-judged frames, the only
mode that can report VERIFIED), and `legacy-exploretest` / `legacy-controltest` (the prototype's own exploration and
flight controls). `--mode-arg` passes an argument to every mode, e.g. `--mode-arg=--selftest-fail=noclear` to prove
a FAIL is reported. An unknown mode name is refused.

**Laptop protection:** headless by default (no window, no input capture); `--rendered` is refused without
`--exclusive`; every run first needs `--min-free-ram-gb` (default 2) free or is an ENVIRONMENT_FAILURE. No network,
no paid services, no permission to merge, push, or change owner controls.

**Release builds:** the scenarios run only with explicit command-line flags in the world spike, a developer tool
that is not shipped. A shipped game must exclude `main.gd`'s test modes (planned: gate them behind a `playtest`
export feature tag).

## Next slices (planned, not built yet)
1. ~~Runner, classification, reports~~.
2. ~~Machine-verified rendered checks~~: `--visualtest` compares drawn-vs-simulated arm geometry, probe and arm
   placement, HUD fit and simulation agreement, frame variety, frame rate and memory on real rendered frames.
3. ~~Seeded exploratory player foundation~~: bounded random real-input sequences, interrupted mining and recovery,
   conservation, no-contact, HUD and replay trace are implemented in `--exploretest`. **Still pending:** save/load
   mid-operation, moving-target exploration and a persisted failing-seed regression corpus.
4. Optional local vision review through Ollama, advisory only, if it runs acceptably on Azathoth.
5. Iron God: run the headless suite unattended under worker authority and post `playtest.json` summaries through the
   approved mailbox; repair handoffs cite the failing run's reproduction command.


## Genesis opening launch and visual review

The player opening is `res://earned_eye/awakening.tscn`, not the legacy world-spike default with `--sim`.
Launch explicitly with `godot --path tools/godot/world-spike res://earned_eye/awakening.tscn`.
For actual scene startup verification add `--headless` before `--path` and `-- --verify-opening-startup`
after the scene. A PASS confirms the scene is current, native boot succeeded, optics are off, empty inventory
and the Restore eye guidance is visible. It does not test the renderer.

```
python tools/godot/playtest/run_playtest.py --godot <exe> --modes openingtest
python tools/godot/playtest/run_playtest.py --godot <exe> --modes openingtest --rendered --exclusive
```

Openingtest is also part of the default headless suite. The exclusive rendered invocation is for an
authorized idle graphical session only. It captures eight unedited root viewport PNGs from the real
awakening scene, through the same control-path regression: blind, first eye, recovery terminal,
approach, carry, intake, research, hibernation. Each is labeled in the evidence report. It records
exact build identity, extension identity, wall time and native ticks, but a render remains REVIEW_REQUIRED,
not proof of aesthetic quality. Missing frames, stale directories and failed renderer preconditions
are not passes. The normal 160x90 optical render target and the HUD remain unchanged.


### Inspect a verified Windows candidate before activation

The existing updater creates a verified manifest only after its native build,
parity, clean import and headless playtest gates. Its explicit owner promotion
prompt remains authoritative. A retained candidate can be checked without a
production active pointer:

```powershell
powershell.exe -NoProfile -File tools/godot/playtest/launch_everward.ps1 -Root C:/IronGod/Everward -CandidateRepo <candidate-repo> -Check
powershell.exe -NoProfile -File tools/godot/playtest/launch_everward.ps1 -Root C:/IronGod/Everward -CandidateRepo <candidate-repo> -Smoke
```

Candidate mode accepts only one of Check or Smoke, never normal or legacy play.
It validates the updater manifest, source identity, clean checkout, native
DLL hash, engine path and opening scene; Smoke then launches the real headless
scene with a 30-second timeout. Neither command writes an active pointer,
installs launch scripts, approves promotion or claims rendered quality.

### Desktop launch: update then play (Windows)

After an owner-approved verified activation, run the existing
`install_everward_launcher.ps1 -Root C:/IronGod/Everward -Install` from that
activated repository. The current desktop shortcut continues to target
`C:/IronGod/Everward/play_everward.cmd`. No shortcut, updater, active pointer,
game saves, or schedules need to be recreated.

- Normal double-click checks the canonical Project-Everward `main` revision.
  If the activated SHA matches, it skips the updater and validates the manifest,
  clean source, native DLL hash and opening scene before play.
- If newer source is present (or nothing is activated), it delegates to the
  **existing local** `update_everward.ps1` in the same directory. Its resource
  guard, mutex, native build/parity/gameplay checks and explicit owner promotion
  prompt are unchanged. The launcher then verifies the actual activated
  revision against current main and the same manifest checks. It never promotes
  a candidate itself, executes PR branches, or silently launches older versions.
- Failed/missing updater, unreachable main, cancelled promotion, or a new main
  revision arriving during the build stops the launch with an explanation. The
  last activated build is left intact; `play_everward.cmd --offline` explicitly
  allows playing that build, subject to existing verification.
- `--update-only` checks/updates/validates without graphical launch; `--check`,
  `--smoke`, `--legacy` and candidate inspection retain their original behavior.

Windows contract tests use disposable synthetic local Git repositories and
updaters. They do not touch Azathoth's production pointer/launcher, run a real
game, or grant promotion authority. The Windows launcher contract CI runs on
launcher changes only; actual laptop activation must still use the existing
installer and verification.

### Compare steady rendered frames (#358)

The rendered `visualtest` records wall-clock microseconds between Godot process
frames in its existing steady-arm window. Keep the raw `report.json` beside the
rest of each capture. After two rendered runs, supply each visualtest report
directly. Omit the baseline to summarize a single capture.

```sh
python tools/godot/playtest/frame_pacing.py current/visualtest-rendered/report.json --baseline previous/visualtest-rendered/report.json
```

The comparison reports nearest-rank p50, p95 and p99, the longest interval,
average FPS, the reciprocal of the mean of the slowest 1% of frames, and peak
sampled Godot static memory. Deltas are current minus baseline. A slower result
is a prompt to repeat the test under matching conditions. It sets no new
hardware budget. The original simulation-delta checks and verdict remain intact.

A failing visualtest returns 1. Missing evidence, dirty builds, a headless
session or different recorded hardware, engine and timing settings return 2.
Check driver versions, power mode, competing work and graphical settings
before interpreting a difference. This measures the steady diagnostic scene.
GPU presentation, audio underruns, whole-process memory, the full campaign and
cross-preset mechanical equivalence still need separate measurements.
