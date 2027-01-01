# CHAOS-12 — offline development evidence dashboard

Goal: inspect validated CHAOS runs, replay receipt timelines, evidence
hashes, objective defect proposals, guidance friction and fleet activity
in a single portable page. The developer chooses explicit existing artifact
directories and the full reported build ID. Preserve original red gates.

Approaches: a live web server or Godot overlay would add attack surface,
runtime dependencies and player-facing code. A report-only JSON file is
safe but hard to review. Choose a Python standard-library CLI producing
self-contained HTML and a machine-readable JSON index in a new disjoint
output directory. No server, network, execution buttons, credentials,
external resources, published issues, save reads or source edits.

Reuse CHAOS-08's strict raw-receipt Collector and deduplication builder
for opening, guided/novice, adversarial, save UI and native record/replay.
Show verified action/tick/energy/storage and native checks rather than raw
engine text or commands. For newer evidence, verify fleet receipts against
their raw log, exact reported build, runtime metadata and budget; show
worker observations, transfers, extraction, idle and checkpoint metrics.
Verify exploration's per-trial plan/log/receipt hashes and recompute
observed successful edges; campaign-level claims must stay distinct from
verified individual traces. Reparse rendered evidence against bounded
copies of its fixed PNGs; show validated capture/check summaries without
exporting images, renderer strings or admission references. Actual GPU
admission, authenticity and subjective acceptance are not attested.

Use existing stable fingerprint/deduplication semantics for CHAOS-08
families; newer families display failed audit IDs as review-only unless
their existing proof supports more. Do not invent issue proposals or
auto-execute replays. Local instructions are inert text, use safe
placeholders; keep linked original evidence by digest rather than private
path. Show source/confirmation separate and failure/inconclusive never
green. A recording manifest mismatch or nonmatching replay must be
review-required even if its raw trace passed. Reject invalid campaign
aggregates as input-level invalid (no partial aggregate credit). Exact replay depends on existing source/summary/oracle validation.

Constraints: explicit inputs only, max 40 groups and 128 MiB total read,
16 MiB per file and existing stricter owning parser limits. Cap timeline
rows at 4,000 total with visible truncation; HTML and JSON each <= 8 MiB.
Escaped HTML, local CSS and no scripts or network requests; native details
and section links support exploration even offline. Output exclusive and
disjoint from all inputs, no symbolic-link traversal under the existing
reader checks; concurrent hostile filesystem mutation not a sandbox
guarantee. No absolute/local paths or raw logs in output. Original
classification and release gates unchanged; CLI success means report
generated, not gameplay/CI pass. Keep Godot 4.3 compatibility, owner
controls, resources, schedules and budgets unchanged.

Acceptance: tests for raw evidence versus tampered report, failed
reproduced/invalid receipts, duplicate inputs/fingerprints, timeline
limits, escaping/privacy, fleet identity and log hash, exploration
coverage, rendered receipts and explicit output refusal. Existing CI
generates dashboard from real native record/replay plus fleet receipts;
retains artifact in existing orbit job, no new job. Verify exact draft
on Azathoth and record shared outcome. CHAOS-13 remains existing DevLink
coordination integration, no new admission or schedule.
