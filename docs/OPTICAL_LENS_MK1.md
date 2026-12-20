# Optical Lens Mk I

<<<<<<< HEAD
Status: **slices 1 and 2 implemented (native recipe, save/load, Engineering plan, Research purpose text, and a camera feed that renders at the installed resolution). Not human-playtested.** Tracks [#356](https://github.com/jweter/Project-Everward/issues/356) and the first application in [Generation Origin and Evolution](GENERATION_ORIGIN_AND_EVOLUTION.md#first-proposed-application-basic-optical-lens-mk-i).
=======
Status: **slice 1 implemented (native recipe, save/load, Godot journey test). Not human-playtested.** Slice 2, the Research/Engineering presentation and the camera that actually uses the new resolution, is not built yet. Tracks [#356](https://github.com/jweter/Project-Everward/issues/356) and the first application in [Generation Origin and Evolution](GENERATION_ORIGIN_AND_EVOLUTION.md#first-proposed-application-basic-optical-lens-mk-i).
>>>>>>> origin/main

Owner approval: 2026-12-20, the owner chose the lens as the next build and approved the new save fields. Older saves still load because the fields are additive.

All values are a versioned **gameplay balance proposal (v1)**, not a real optical manufacturing or qualification standard.

## Route

The lens is made from a lot's **cast blank** (the existing `cast_blank` step: melt evidence, then a logical mold). It reuses the existing detector and mount.

| Stage | Question id | Work | Needs | Records |
|---|---|---|---|---|
| 0 | `qualify_lens` | 50 J | cast blank seated, CPU and optics powered | transmission through a 10 mm path, measured against the open beam (0–1) |
| 1 | `form_lens` | 600 J | stage 0 ≥ 50% transmission, CPU powered | 20 g of blank becomes a 12 g lens plus 8 g recoverable scrap; mass is conserved |
| 2 | `inspect_lens` | 100 J | formed lens, CPU and optics powered | resolvable detail at the reference target, as effective horizontal pixels of the 160 px feed |
| 3 | `install_lens` | 100 J | QC ≥ 240 px, no lens installed yet | the lens is consumed into the optical head; `optical_resolution_px` becomes the QC value |

- A failed transmission screen stops the route for that blank: "screen another cast blank".
- A failed QC keeps the original optic in service. The 12 g lens and 8 g scrap stay in storage, and the work spent is not refunded.
- Only one lens can be installed.
- Every stage runs on the existing fixture job at 100 W, with the same seating, power and interruption rules as the tray, electrical and collector recipes.

## Physical model (v1, fictional per source)

- Transmission is `lens_transmission_v1(source)`, from 0.00 to 0.92.
- Resolution is `lens_resolution_px_v1(source)`, from 200 to 480 px.
- Both are fixed per source body, like the existing contact, thermal and fracture models. No material identity is revealed; the player qualifies a blank by measurement.
- In the current opening, the meltable lots that pass the transmission screen are:
  - `second-low` (75%)
  - `cast-source` (65%)
  - `awakening-specimen-29` (58%)
  - `survey-specimen-01`, lot 11 (53%, then QC 285 px)
- Lot 11's refinement dead-ends at 99.6 g against the 100 g component minimum, so casting it for a lens gives the survey specimen a real alternative use. Casting and refining are mutually exclusive on a lot.

## Save data (`lens_v1`)

- `SpecimenProvenance.lens_stages` is saved as `lens_v1`: start/end tick, energy and measurement per stage.
- Loading rejects:
  - stages out of order, too fast, or with the wrong energy
  - a measurement that differs from the model
  - a stage taken after a failed gate
  - a mismatched blank, lens or scrap inventory
  - orphan `campaign-lens:` / `campaign-lens-scrap:` stock
  - more than one installed lens
  - lens evidence from the future
- Reserved lens identities are refused in the world, in deposits and as specimen lots.

## Native interface

- `get_research_questions(lot)` lists the four stages once a cast blank exists, with blockers and results.
- `run_research_question(lot, id)` starts a stage.
- `get_optical_lens()` returns `{installed, resolution_px, baseline_px, lot, transmission}`.

## Tests

- `specimen_native_smoke.cpp`: the full route on `second-low`, checking per-stage energy, mass ledger, save/load round trip, and forged resolution, duplicated lens and unspent blank saves refused.
- `test_integrated_progression.gd`: the lot 11 alternative route through the real terminal in a resumed scene (inspect, thermal, melt, cast, then the four lens stages). Expects an installed 285 px lens, a 100 g blank remaining and 8 g of scrap.

<<<<<<< HEAD
## Presentation (slice 2)

- Engineering → Optical head recovery lists the lens route in order on the lot furthest along it: inspect, thermal, melt, cast blank, then the four lens stages, with the native blocker on the current step. A lot whose blank failed transmission or whose lens failed QC is skipped.
- Research shows a purpose line for each lens step.
- `optical_feed.gd`: the feed renders at the measured horizontal resolution at 16:9 (285 px → 285 x 160); missing or invalid data keeps 160 x 90. The status reads `LENS MK I // 285 x 160 MONOCHROME`, and a one-time notice names the old and new size.
- The feed stays monochrome: a lens adds detail, not colour. A colour sensor is listed as a future step with no recipe.
- Tests: `optical_feed_checks.gd`, `engineering_plan_checks.gd` (route order, installed state, failed-blank skip), and the integrated journey checks the feed is 160 x 90 before and 285 x 160 after installation.

## Not done yet

- A rendered readability check of the 285 px feed on the owner's hardware.
=======
## Next (slice 2)

- Engineering optics plan steps and Research purpose text for the lens.
- The camera renders at the installed `resolution_px`, with a before/after comparison against the old optic.
- Rendered readability check.
>>>>>>> origin/main
