# Vibration Sensor Mk I (tap test)

Status: **implemented in the native recipe, save data and Research terminal. Not human-playtested.** Owner direction 2026-12-22: keep building every Engineering step that said "NOT IN THIS BUILD YET". This is the "Vibration sensor" project.

## Physical mechanism

The probe taps an intact specimen with its tool and a contact transducer records how it rings. This is impact-acoustic non-destructive testing, the old "tap test" used on castings, tiles and composites. A sound, stiff body rings at a clear frequency for many cycles. Cracks and voids add friction and scatter, so the ring dies quickly.

- **Transducer:** a QC-passed conductor part becomes the sensing element and lead (a coil and strain element). Making the sensor consumes that part, like the XRF, metrology and fragment screen do.
- **Measured quantities:** the dominant ring frequency *f* (Hz) and the quality factor *Q*, the number of cycles the ring takes to decay by e^π. Both are recorded per specimen.

## Limits and noise

- *f* depends on size, shape and stiffness together. On its own it does not identify a material.
- *Q* is a screen, not a strength measurement. A high *Q* means no evidence of large flaws, and it does **not** prove the specimen survives 750 N. Only the crush test proves that.
- The model adds a small fixed per-source scatter (±2 in *Q*).
- The test needs a stationary probe (no ground trial), CPU and sensor power, an intact specimen in storage (not melted, not fractured) and 30 J.

## Gameplay decision

Before this, the only way to learn whether a rock was tough enough for a drill bit, a hard-faced bit or other "proven hard" recipes was a destructive crush test. A tap test costs 30 J and keeps the specimen intact, so the player can choose which specimen is worth committing to a crush test or a recipe. It does not replace the proof: recipes still need the native "no fracture at 750 N" result.

## Values (balance hypotheses, versioned `_v1`)

| Step | Work | Needs | Result |
|---|---|---|---|
| `install_vibration` | 300 J | an available QC-passed conductor seated in the zero-load fixture, powered CPU and optics | sensor installed; conductor consumed |
| `tap_test` | 30 J | installed sensor; intact specimen in storage; stationary and powered | *f* = 1500–6000 Hz; *Q* = 5–50 |

*Q* rises with the source's hidden toughness (fracture threshold 350–1000 N maps to *Q* 5–50, ±2). The interpretation bands shown to the player are: *Q* < 15 "rings dull: likely internal flaws", 15–30 "inconclusive", > 30 "rings clear: no evidence of large flaws".

## Classical fallback

This is entirely classical. Without the sensor, the destructive crush test remains the route.

## Save data

The new additive fields per specimen are `vibration_install_v1` (tick) and `tap_test_v1` (tick). Older saves load unchanged. Validation refuses a duplicate installation, a tap test before installation, a reused conductor, future ticks and a tap on a melted or already fractured specimen.
