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

## Manual survey waypoint

Select a discovered floor deposit under Recovery → Basin survey → Navigation waypoint. The optical HUD keeps the target's live native horizontal distance and relative bearing in amber, independently of current work/drive feedback. The target bracket is highlighted and has first claim on a bounded edge-marker slot; on a cramped screen the HUD is the readable fallback. Outcrop E joins the picker only on the basin floor (unless already selected). An actual native arm-reach result supersedes centre-bearing guidance. Clear with **No waypoint**. It is a bearing, not a path finder or drive command: crossing the rift still requires the existing native hop admission and sufficient gas. Exhausted deposits are identified instead of recommended for mining. Loss of optics hides guidance; a survey never changes the selected destination.

The optional `basin_waypoint` in the existing opening-scene checkpoint stores the native ID only; loading checks it against the candidate simulation's registered floor deposits before replacing live state. Older checkpoints default to no waypoint. No native save, energy, discovery, movement, harvest, or upgrade rule is changed.

Design references (principles only, no copied interface or assets): Outer Wilds' record of observed knowledge, Subnautica's scanner-to-log feedback, and Astroneer's mission/compass navigation. Everward's existing survey, native checkpoint, and earned-eye HUD/markers remain authoritative. See [Outer Wilds designer interview](https://metacast.app/podcast/the-fourth-curtain/Jp5ZMlzw/outer-wilds-alex-beachum-s-cool-weird-emotional-prototypes/IUSRYd2N), [Subnautica H2.o update](https://unknownworlds.com/en/news/h2-o-update-released), and [Astroneer compass update](https://blog.astroneer.space/p/the-mission-compass-and-power-update-patch-notes/).

Regression: `test_survey_navigation.gd` exercises the UI and native-view contract with a read-only fixture; `test_outcrop_mining.gd` exercises the actual native discovery, picker, HUD/marker, checkpoint and refusal. Human visual acceptance and real GPU timing are separate.

## Scientific field record (follow-on draft)

Select a registered floor waypoint to inspect only observed appearance, any optical estimate with its absolute uncertainty in percentage points, and any measured physical gas fraction. Compare optical gas intervals with other registered measured sites: overlapping intervals do not establish a relative order. A gas measurement is a physical assay record, not an optical estimate; the current native record cannot distinguish the exact physical assay method. Unknown or invalid fields are not inferred. This is not a composition, hardness or conductivity result.

With an explicit waypoint, Read light targets that site; it must meet existing native instrument, position and energy gates. It never silently reads another deposit. Clear the waypoint to resume nearest-facing targeting. Power loss hides the view but retains the selection. No new state, resource or scientific measurements are introduced by this record.

Regression: `test_survey_evidence.gd` checks registered sites, missing/invalid records, separated and overlapping intervals, assay/optical distinction and explicit target preference. Native outcrop integration checks cover assay evidence, target selection, refusal and power restoration.
