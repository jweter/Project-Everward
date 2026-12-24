# Reading a rock's light Mk I

Answers "is that rock worth the drive?" before the drive (roadmap Phase 3: scanning must be operationally useful).

## Player view

- Mount at least one colour filter (COLOUR_FILTER_WHEEL_MK1.md). In the optical view press **R**, or use Recovery → Basin survey.
- The eye turns to the readable rock nearest the way the hull faces, closes in, and takes one exposure per filter: 200 J + 150 J and 6 s per filter.
- The result is an estimate with its error, for example "gas 11.2% ± 0.8, clear 88% ± 5", and what that means for baking and for the fine stage. It stays over the rock in the feed and in Recovery.
- Light never shows strength or conduction. Those still take a sample.

## Model (`rock_light.hpp`)

- Physical idea: frost is brighter in blue than in red, and clear rock lets light travel inside it, so the ratio between filtered pictures separates the two. One grey picture cannot.
- Error shrinks with pixels across the rock (`6 / px`, from 1 down to 0.12) and with the square root of the number of filters. Under 3 px across, no reading is possible.
- The true value always lies inside the stated error. The offset is fixed by rock, filters and pixels, so repeating the same look teaches nothing and is refused before any energy is spent.
- From the basin floor the rock spine hides outcrops A to D.
- Values are game balance, not a calibrated instrument.

## Save

`rock_readings` (additive, written only when non-empty) keeps rock, tick, filter count and pixels. The values are worked out again on load, so they cannot be forged. Refused: an unknown or repeated rock, a reading from the future, or more colours than filters mounted.

## The five crags

Two are dry and cloudy, so reading first saves a wasted trip. One is gas-rich, clear, and tinted green, which is the filter colour the crash site lacks.

## Tests

`specimen_native_smoke.cpp` (`ROCK_LIGHT_NATIVE_PASS`) and `test_integrated_progression.gd` (`read_rock_light`).
