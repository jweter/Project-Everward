# Basin survey

Lets the player find new rock from the basin floor with the eye they have, and makes every better eye worth building.

## Player view

- In the optical view press **B**, or use Recovery → Basin survey. The eye turns once round in 24 simulated seconds for 1200 J.
- The probe must be stopped on level ground, in daylight, with CPU and optics powered.
- Newly found crags are drawn, bracketed in the feed with their distance, and listed in Recovery with direction.
- A survey says only that a rock is there, how pale it is, and its tint once colour filters are mounted. Reading its light (ROCK_LIGHT_MK1.md) says more. A sample proves it.

## Rules (`everward_sim_core.hpp`)

- Range = pixels across the still picture x 0.05 m: 8 m with the damaged eye, 17 m with a 337 px lens, 50 m with the scan mirror, 96 m with the fine stage.
- Sites are fixed: crags F, G, H, J and K on the near floor and M, P and U beyond the rift (`basin_sites`), 40 kg each. `crash_site.gd` holds matching copies for drawing and save checks.
- Losing power or moving ends the survey. Spent energy is not refunded and nothing is recorded.
- A crag is saved as an ordinary world deposit. A save naming an unknown crag is refused.

## Tests

`specimen_native_smoke.cpp` (range by eye, saves, arm reach at every site) and `test_outcrop_mining.gd` (B key, the sweep, markers, drilling crag G).

## Track prints

The wreck's belts and the furnace tender's leave prints in the dust (`track_marks.gd`): about 80 m for the wreck, then the oldest are taken up. They are drawn as decals on the land alone, change nothing in the simulation and are not saved, so a loaded game starts with only the tender's road.
