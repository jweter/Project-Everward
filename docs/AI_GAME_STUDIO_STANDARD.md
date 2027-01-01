# Everward AI Game Studio Development Standard
Version 1.0 — 2026-11-29. Owner-approved direction; effective on reviewed merge. Source: owner-supplied Ramza Engine developer guide and Everward discussion.
## Authority
Supplement AGENTS.md, PRODUCTION_QUALITY_GATES.md, UNATTENDED_VERIFICATION.md, GODOT_PATH_PLAN.md and CONTINUOUS_VISUAL_QUALITY.md. Godot is active; native C++ owns simulation truth. Existing CI, reviews, owner control, resource, licensing, spending and scheduling restrictions remain unchanged. Do not import the article's manual-push-only rule.
## Director and team
Owner decides lore, major mechanics, difficulty philosophy, artistic direction and subjective acceptance. Agents implement, diagnose, measure, test and coordinate. Record owner-approved decisions and rejections with date, scope and reason; never generalize narrow preferences. Propose unapproved features rather than building them.
## Deepen before adding
Prioritize earliest incomplete player outcome; one coherent loop before new breadth. Current focus: damaged awakening, scan, mine, Fix_It, restored ability and persistent state. Parallel art, HUD, audio and QA must serve that outcome. Preserve existing R0–R6 and G0–G5 gates. Each slice defines intent, constraints, failure/recovery, dependencies, scope exclusions and measurable exit criteria.
**Whole-game design review (owner direction, 2027-01-01):** use [Whole-Game Design Evaluation](WHOLE_GAME_DESIGN_EVALUATION.md) for each existing and planned player-facing system. Review experience, clarity/agency, challenge/tradeoffs, learning/mastery, meaningful consequences, game feel/feedback, voluntary curiosity/reward, and accessibility/scale. Record evidence, risks and unknowns in the existing issue/PR/design note; re-evaluate on new evidence. This is additive to existing R/G gates, not a new backlog, execution permission, or substitute for human experience acceptance.
## Architecture
One authoritative command path for manual, automated and test actions. Separate tuning/data where practical; use focused modules, stable entity IDs, fixed steps, independent seeded random streams and versioned world generation/save schemas. Preserve discovered geography and modifications. Test resets and historical save migration; use justified physics tolerances rather than claiming cross-platform bitwise determinism.
## Evidence
Bug: reproduce on baseline then verify fix through real path; disclose non-reproduction. Feature: real commands, cause/effect, refusal, persistence and workload counters; no direct outcome injection. Refactor: comparable state fingerprints or justified tolerances. Visual: same camera, scene, preset, build, relevant poses, underside/contact/gameplay distance; inspect actual captures. Performance: measure before changing, comparable alternating runs, cold/warm routes, workload, resolution, target hardware, median/p95/p99/max frame times, memory and transient spikes. Every test records exact SHA, command, seed, environment, explicit verdict and assertions; zero exit without proof is not PASS. Preserve unrelated failures; don't delete tests to pass.
Distinguish implementation, native verification, GODOT_VERIFIED, integrated runtime/visual verification, PRODUCT_ACCEPTED. Merge is not experience acceptance. Objective checks machine-owned; human reviews only meaningful subjective questions. Use existing R1 novice study targets, not invented results.
## Routines
Before work: read short AGENTS entry, current status, relevant design/lessons, PRs and SQLite/MCP handoffs; check ownership; choose bounded change and proof. During: isolate worktree/branch; stage named files; avoid unrelated rewrites/shared stash/concurrent edits. Finish: relevant tests, exact-head preflight/CI, review threads, version/changelog according to existing conventions, PR through protected workflow, explicit gaps and current status when material.
Visual: preserve references; compare reversible alternatives, archive obsolete switches through review; keep large captures outside git. Handoff: existing SQLite/MCP only; include objective, owner, scope, dependency, immutable PR/SHA, acceptance and disposition; delivery is not acceptance or completion. Notion durable context; GitHub code/evidence.
## Learning
Turn reproduced mistakes into regression tests or focused routine updates; record failed approaches. Owner approves new broad rules. Keep startup context compact and task-specific references indexed. Separate independent sessions; use stronger models only within approved budget. No paid Claude/Aura launches. Verify asset licenses at file level and disclose AI use where required. Preserve historical saves and release artifacts under existing retention policy.
## Order
1. G3/R0 lived awakening and real recovery loop.
2. Exact-build autonomous playtest, replay, save fixtures.
3. Ruined starting variant vs clean first-working DSRP-01; real visual/audio and accessible controls.
4. Measured laptop performance improvements.
5. First worker, then successor, after prior loop is coherent.
No future item is represented as verified. See LIVED_AWAKENING_PLAN.md and NARRATIVE_BIBLE.md.
