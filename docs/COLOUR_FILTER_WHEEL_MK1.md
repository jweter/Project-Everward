# Colour Filter Wheel Mk I

Status: **slice 1 implemented (native recipe, save/load, tests). Slice 2 (colour feed, Engineering plan) not yet. Not human-playtested.** Follows [Optical Lens Mk I](OPTICAL_LENS_MK1.md), whose plan lists "Colour imaging sensor" as the next optical step, and the "spectral" branch in [Generation Origin and Evolution](GENERATION_ORIGIN_AND_EVOLUTION.md).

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
- In the current opening, the meltable sources that qualify are `survey-specimen-01` (red, 0.51) and `awakening-specimen-08` (blue, 0.44). No green source qualifies yet, so full true colour is a future goal.

## Save data (`filter_v1`)

- `SpecimenProvenance.filter_stages`, saved as `filter_v1`: start/end tick, energy and measurement per stage.
- The cast blank's stored mass accounts for both the lens feed (20 g) and the filter feed (5 g).
- Loading rejects: stages out of order, too fast or with the wrong energy; a measurement that differs from the model; a stage after a failed screen; an install without an earlier installed lens; two filters in one band; mismatched filter inventory; orphan `campaign-filter:` stock; evidence from the future.

## Native interface

- `get_research_questions(lot)` lists the three stages once a cast blank exists.
- `get_colour_filters()` returns `{bands: [...], selectivity: {band: value}}` for installed filters.

## Slice 2 (presentation)

The optical feed shows colour from the installed bands while stationary, and Engineering plans the route.
