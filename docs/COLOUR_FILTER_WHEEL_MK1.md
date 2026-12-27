# Colour Filter Wheel Mk I

Status: **slices 1 and 2 implemented (native recipe, save/load, colour feed, Engineering plan, tests). Not human-playtested.** Follows [Optical Lens Mk I](OPTICAL_LENS_MK1.md), whose plan lists "Colour imaging sensor" as the next optical step, and the "spectral" branch in [Generation Origin and Evolution](GENERATION_ORIGIN_AND_EVOLUTION.md).

All values are a versioned **gameplay balance proposal (v1)**, not a real optical standard.

## Why a filter wheel, not a new sensor

The surviving detector is monochrome. Making a new colour sensor (a Bayer-patterned chip) in the opening would mean semiconductor fabrication the probe cannot do yet. The honest first step is the one real space cameras use: put **colour filters** in front of the monochrome detector and take one exposure per filter, then combine them.

- **Mechanism:** coloured glass absorbs some wavelengths more than others (in real glass, from metal ions such as iron, copper or cobalt). A filter cut from a cast blank passes one band of light (red, green or blue) better than the others.
- **Measured quantity:** transmission in the three bands through a 1 mm filter; the filter's **selectivity** is its best band minus the mean of the other two.
- **Limitation:** the exposures happen one after another, so colour is only correct while the probe is **stationary**. While driving, the feed falls back to monochrome. Weak selectivity gives washed-out colour.
- **Gameplay decision:** which cast blanks go to the lens, to filters or to other recipes; which bands to earn first.
- **Classical fallback:** the monochrome feed always works.

## Route

Filters are cut from a lot's **cast blank**, the same blank the lens uses. They need the lens installed first, because the wheel mounts on the lens's optical head.

| Stage | Question id | Work | Needs | Records |
|---|---|---|---|---|
| 0 | `measure_filter` | 40 J | cast blank seated, CPU and optics powered | selectivity (0–0.60) in the blank's band |
| 1 | `cut_filter` | 300 J | selectivity ≥ 0.25, 5 g of blank left, CPU powered | 5 g of blank becomes a 5 g filter disc (`campaign-filter:<lot>`) |
| 2 | `install_filter` | 100 J | lens installed, no filter yet in that band, CPU and optics powered | the disc is consumed into the wheel |

- A blank's band is fixed per source. A blank with no preferred band ("neutral") or weak selectivity fails at stage 0 with a plain reason.
- The wheel has three slots: one each for red, green and blue.
- One band gives a two-tone false-colour view; two bands give full colour with green estimated from the unfiltered exposure; three give true colour.
- In the current opening, the meltable sources that qualify are `survey-specimen-01` (red, 0.51) and `awakening-specimen-08` (blue, 0.44). Out in the basin, crags F and J are green, G and K blue, and U red. U stands beyond the rift, so a player who spent the survey specimen on something else earns true colour with the hop.
- A survey names a crag's tint once one filter is mounted, and Engineering names every found crag whose colour the wheel still lacks. `crash_site.gd` draws the same tint, which only a colour eye shows.
- `specimen_native_smoke.cpp` mounts green, blue and red by the ordinary bench route (`TRUE_COLOUR_NATIVE_PASS`); the drilled rock itself is placed in the cache by the test. `test_true_colour.gd` then checks the picture from that save (`EVERWARD_COLOUR_SAVE`).

### Thin films (December 27)

The short road does not wait for three tinted glasses. One clear cast blank takes three
stacks of thin films, one each for red, green and blue: interference lets one band through
and turns the rest back, as in real dichroic filters. Full colour then comes at about
step 16 of a new game. Tinted glass still works, and a wheel already begun with it is
completed with films. See [Coated colour glass](COATED_COLOUR_GLASS_MK1.md).

## Save data (`filter_v1`)

- `SpecimenProvenance.filter_stages`, saved as `filter_v1`: start/end tick, energy and measurement per stage.
- The cast blank's stored mass accounts for both the lens feed (20 g) and the filter feed (5 g).
- Loading rejects: stages out of order, too fast or with the wrong energy; a measurement that differs from the model; a stage after a failed screen; an install without an earlier installed lens; two filters in one band; mismatched filter inventory; orphan `campaign-filter:` stock; evidence from the future.

## Native interface

- `get_research_questions(lot)` lists the three stages once a cast blank exists.
- `get_colour_filters()` returns `{bands: [...], selectivity: {band: value}}` for installed filters.

## Presentation (slice 2)

- `optical_feed.gd` turns `get_colour_filters()` into shader settings: each installed band shows its own channel; with two bands the third is estimated from luminance; saturation follows the mean measured selectivity (0.45 to 1.0). No filters, bad data or a moving probe (native velocity) keep the monochrome feed.
- Status line: `LENS MK I // 285 x 160 FILTERS R // TWO-TONE`, `... FILTERS RB // COLOUR (GREEN ESTIMATED)`, `... FILTERS RGB // COLOUR`, or `... MONOCHROME WHILE MOVING`. A one-time notice announces each new band.
- Engineering → Improve your view: after the lens, the plan shows the filter route on the best cast blank, skips neutral or weak glass and filled bands, counts mounted bands, and asks for more coloured glass when no blank qualifies. Research shows a purpose line for each step.
- Tests: `optical_feed_checks.gd`, `engineering_plan_checks.gd`, and the integrated journey, which now continues after the lens on the survey blank (lot 11) through measure, cut and install, then checks the red two-tone feed, shader settings, 95 g blank and save round trip.
- Not verified: how the colours look on the owner's screen.
