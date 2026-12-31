# CHAOS-10 — bounded coverage-guided opening exploration

**Goal:** Adapt playtest decisions to observed gameplay transitions and retain
exact replayable witnesses, without training a model or changing gameplay.

**Approaches:** Seed-only random play already exists but wastes repeated
attempts; unbounded learned agents cannot offer deterministic evidence or
admission/budget guarantees. Choose a deterministic finite-state frontier
over the existing explicit replay driver, with fresh sandbox per trial.
The choices below are implementation defaults, not new owner policy.

**Coverage contract:** The existing strict replay receipt parser is the
authority. A bounded state abstraction uses the last result, tick direction,
energy direction, storage empty/nonempty, and checkpoint availability.
The initial state is a separate sentinel (not an inferred native state).
Record only observed transitions with allowlisted action and wait-duration
class; no formatted numeric values, raw ticks, or arbitrary strings as keys.
Coverage is an exploration proxy, not source-line, code-branch, or
full-game coverage. A validated failing trace is retained separately from
the successful corpus; a replayed selected abstract state must match its
witness, otherwise stop inconclusive. Malformed/partial/changed-runtime evidence never
increases coverage.

**Selection:** Start with the opening specimen/checkpoint sequence; mutate
a witnessed prefix by appending an untried action/wait class. Prefer states
with fewer observed outgoing actions, then longer witnessed prefixes, then
a seed-derived stable tie-break. Retain one shortest witness per abstract
state; skip already attempted plans and never invent non-allowlisted input.
All plans, parent witness, selected state/action, receipt and SHA-256 log
digest are retained. Stop on first failure or inconclusive result; attempt
an exact failure confirmation only if another trial and enough steps/time
remain, preserving original red. No external corpus, user save or model.

**Bounds:** 1–16 trials, 1–32 actions/trial, 1–256 total planned actions,
1–600 seconds total deadline, up to 120s per process; defaults 8, 32, 128,
180, 45. Reserve planned actions before running; no budget inflation on
early exit. Reuse the capped stdout and monitored duplicate engine log from
CHAOS-09. Runtime identity before/after each trial; hash source/executable,
not signed attestation. Bound candidate generation by finite states and action
catalog. Deadline governs admission and child execution; hashing/cleanup
can finish after it. Save files remain bounded by action count, not a
hard disk quota. No new schedule, paid model, owner control, release gate,
GPU or power/resource admission. Existing Godot parity exercises a tiny
three-trial real headless campaign within its existing job and artifacts;
require three passing trials, not merely a successful initial run.

**Acceptance:** deterministic seed and identical receipts yield identical
plan decisions; witnessed states change selection; no planned-only coverage;
wrong plan, log failure, changed runtime, duplicate plan, budget exhaustion,
existing/overlapping outputs fail closed or safely stop; nonzero objective
failure remains nonzero after confirmation. Report exact plans/log hashes
and stable first-oracle fingerprints. No claims of global coverage, native
fleet autonomy, GPU acceptance or reproduction without evidence.
