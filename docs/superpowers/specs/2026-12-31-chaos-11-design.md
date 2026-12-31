# CHAOS-11 — bounded native fleet and industrial-network soak

**Goal:** Exercise sustained native fleet autonomy and repeated industrial
parcel transactions using the real SimCore, with explicit time, memory
and evidence ceilings. Scope is the current two-miner team plus surveyor
and two local simulation peers, not a new gameplay fleet or live network.

**Approaches:** A rendered multi-hour player bot would consume GPU/worker
admission and be hard to reproduce; a synthetic economy would not test
Everward. Choose a standalone native harness using the existing bundled
team fixture, real team commands, native fixed timestep, and actual parcel
API between two separate in-memory SimCores. No user saves or data grants.
The peers model synchronous delivery and lost acknowledgements, not actual
socket transport. Include blocked full-cache transfer and return, as well
as repeated accepted/duplicate/untold cancellation transactions.

**Evidence:** 1–120 epochs of exactly 1,800 native fixed steps (30.0006
simulated seconds/epoch); recommended 60–120 for sustained local tests,
20 in hosted CI. Record deterministic ordered epoch receipts, actual tick
advancement, observed worker motion/state/cargo changes, identity and
bit retention, finite power/storage/cargo/cache/source bounds, monotonic
extraction counters (renewal is not duplication), scoped two-peer material
conservation, receipt idempotency and bounded in-memory save roundtrips.
Failure stays red; a complete PASS must observe at least one worker
state, cargo or position change (not sustained mining), exercise
backpressure, and produce all required epochs. Exact repeated logs compare
only deterministic evidence, not runtime metrics. No global conservation,
all possible fleets, or rendered acceptance claim.

**Resource policy:** Opt-in Linux native child only; standard-library
RLIMIT_AS caps virtual address space at configurable 128–1024 MiB
(default 512), RLIMIT_FSIZE caps raw native log at 2 MiB, subprocess timeout
1–300s default 180. No new admission or schedule. Windows may inspect
evidence and run regression tests; execution refuses absent the Linux
hard limits. Native fixed fixture read and accepted serialized checkpoint size
limited to 4 MiB each (the child address-space limit caps allocations); 120 epochs and 3 native contexts are hard caps.
Output is a new path disjoint from repo and binary. No persistent checkpoint
files, external network or subprocess descendants. Fingerprint binary,
bundled fixture and reported full commit before/after. No signed build
attestation. Hashing/cleanup outside child deadline; log cap is per run.

**Acceptance:** strict ordered raw evidence parser, numeric bounds,
required audit IDs, duplicate-key rejection, fixed fixture capacities, explicit pass/fail/inconclusive, no successful partial
trace, objective failure nonzero and exact reproducibility, bounded
child refusal and resource limit regression, actual native repeat and
hosted smoke within existing Godot parity job. No CI gate, product,
engine pin, budget, live save, drill ownership or resource identity change.
