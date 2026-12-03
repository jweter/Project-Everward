# Genesis III, Slice 7 — Experimental Electrochemical Cells

The native simulation and Godot Research UI support a **reproducible, fictional experimental cell**, not a qualified, installed probe battery.

## Earned experiment and provenance

1. Physically collect **four different specimens** through real manipulator grasp, transport, and delivery. The four roles are positive electrode, negative electrode, electrolyte and separator. A role name is a *hypothesis* and not proof of compatible chemistry.
2. Perform optical, electrical, thermal and +/-0.5 V polarization screening on **each lot**. The two-terminal bias evidence alone never establishes ionic conductivity, chemistry or energy capacity.
3. Use the new Research → Experimental Cell panel to select all four roles. Reject duplicate, processed or previously committed specimens. Native assembly consumes **0.02 kg per lot** into a single **0.08 kg sealed test-cell inventory object**, and debits **80 J**; neither mass nor energy appears from nowhere. No live ship battery capacity changes.
4. Run the **20 J** open-circuit-voltage and load-characterization stage. The native deterministic source-specific fictional model records voltage and internal resistance, without identifying electrolyte chemistry.
5. Run **two charge/discharge cycles**. Each charge debits **200 J** of already-stored spacecraft energy; a portion is buffered within the experimental cell. Each discharge transfers its measured output to a **separate calibration sink**, not back into the spacecraft. The remainder is modeled as losses; there is no energy-generator or battery-power exploit.
6. Test thermal response after two complete cycles, costing **25 J**. The candidate's recorded voltage, load resistance, cycle ratio and thermal peak determine a **bounded experimental candidate qualification**; this does not establish real-world chemical safety, calendar life, self-discharge, abuse tolerance, reliability, or installation readiness.

## Native physics and integration boundaries

The deterministic `cell_response_v1` is **game-fiction metrology**, independently seeded by four physical source body IDs with explicit role delimiters. Fixed data constants permit save verification: no inferred physical chemistry, no automatic rechargeable-cell technology discovery, no installed battery. The qualification thresholds are a provisional toy fixture's criteria, not laboratory acceptance for practical cells.

The experiment's `experimental_cells_v1` field is additive to old campaign saves. The loader checks role identity, evidence, duplicate allocation, source-response consistency, component mass bookkeeping, charge/discharge ledger, chronological state transition, and future-tick fraud. Failed imports do not mutate an active session. Existing unmodified saves still load.

The Engineering prerequisite advisor distinguishes *qualified test candidate* from **battery design/install required**. A viable first practical battery needs an approved manufacturing recipe, proven electrolyte and separator identity/compatibility, isolation and protective electronics, repeated aging/self-discharge/safety trials, rated capacity, mounting, and real hookup to native energy systems. Slice 7 makes **no** change to starting wreckage, free energy, propulsion, solar generation, or installed capacity.

## Reproduction

- `cmake -S src/simulation -B build/genesis3-slice7`
- `cmake --build build/genesis3-slice7 --config Debug --parallel 3`
- `ctest --test-dir build/genesis3-slice7 -C Debug --output-on-failure --parallel 3` includes `everward_experimental_cell_native_smoke`, a four-specimen physics/persistence/anti-cheat exercise.
- `python tools/quality_preflight.py` and `git diff --check`.
- The exact-head `Godot parity` GitHub workflow compiles the native smoke separately and runs `tools/godot/sim-binding/project/tests/experimental_cell_native_smoke.gd` against a compiled real GDExtension (not a fake UI object). The separate custom-godot-voxel world-spike acceptance, visual QA, performance and hardware-specific rendering remain independent gates.

## Further work

Next manufacturing slice: validated practical prototype cell materials and processes, electrical protection/circuit interface, physical mounting and rated pack testing; only then connect manufactured hardware to authoritative battery capacity and usable onboard energy.
