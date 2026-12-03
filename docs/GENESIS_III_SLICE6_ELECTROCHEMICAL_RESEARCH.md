# Genesis III / Slice 6 — Electrochemical Research (scoped precursor)

## Implemented vertical step

A physically acquired sample can now be tested with an **instrumented two-polarity contact bias pulse** after optical, resistance and thermal screening. The zero-load fixture must hold an intact sample; operational computation, sensing and thermal regulation and **20 J of stored energy** are required. Execution belongs to native simulation authority, not a Godot-only reward. Each sample can be tested once; duplicate/rejected experiments debit **zero** energy and create no evidence.

The provisional deterministic bias-pulse-v1 response is independently seeded from the **physical source body ID** (not the player's guessed identity). Existing contact metrology applies modeled **+0.5 V and -0.5 V**, records forward/reverse contact currents (microamperes) and post-bias relaxation (millivolts), and debits 20 J. This is **not** an energy generator. The observation is stored in an additive, versioned specimen receipt. Older saves without the field still load. The loader verifies the model, expected values, required preceding tests, temporal ordering and tick range. Invalid tampered saves are rejected without replacing the live state.

## Scientific limitations

Two-terminal polarization includes electronic and interface/contact effects. It **does not by itself measure ionic conductivity**, prove mobile ions, identify electrolyte chemistry, establish spontaneous cell voltage, demonstrate rechargeability or measure usable capacity. This is deliberately fictional, versioned metrology with explicit test conditions and uncertainty.

The Engineering terminal still marks battery chemistry as **INSTRUMENT REQUIRED** after this evidence. Subsequent slices must experimentally qualify two compatible electrodes, electrolyte and separator, open-circuit voltage, load response, repeatable charge/discharge efficiency, stability, self-discharge and thermal safety. Slice 7 must not award free battery capacity from a polarization reading alone.

## Reproducible verification

- Native: compile/run tools/godot/sim-binding/src/specimen_native_smoke.cpp against src/simulation/include, checking physical intake, refusal, debited stored energy, no duplicates, per-lot isolation, save/load equivalence, and tamper/future-tick rejection.
- Godot: rebuild the production GDExtension and run tools/godot/world-spike/earned_eye/test_research_terminal.gd headless. This checks Research/Engineering UI, evidence, native energy and dependencies.
- Standard quality: run python tools/quality_preflight.py and the repository's exact-head CI parity gates.
- Godot rendering and artistic asset acceptance are **not** implied by native tests.

## Integration boundaries

No changed starting wreck hardware, battery capacity, propulsion, speculative chemical identification, free resources, or Fix_It repair engine. All evidence belongs to a physically acquired lot; the Research and Engineering tabs present earned knowledge, never hidden properties.
