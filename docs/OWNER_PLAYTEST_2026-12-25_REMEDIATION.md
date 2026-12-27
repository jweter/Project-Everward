# Owner playtest, December 25, 2026: remediation register

Sources: 18 in-game F6 reports from one session, 13 from a second player, and longer
lists of notes on the battery route, research, guidance, power and the Engineering
screen. They are merged here into one list, blockers first. The report zips and their
pictures are not in this repository (it is public).

A row is **fixed** only when a test in the repository fails without the change and
passes with it. "Fixed" is still not a human playtest.

## What was actually wrong with the battery

- Three of the four specimens chosen for the cell (lots 05, 07 and 08) had already
  had their gas captured. A dried specimen is no longer untreated, so it can never
  go in a cell. The lab said only that "each role requires its own bias observation".
- Engineering said the four specimens were screened because four *others* were
  (lots 06, 10, 11 and the first cut from outcrop A). Neither screen named them.
- The order matters. Only 11 of the 24 ways to arrange those four give a cell that
  qualifies, and nothing in the game said so before it used the material.
- NEXT was not following the battery plan at all: it kept pointing at a polarization
  test on lot 01, which had been crushed.

Slice 1 left the rules of the cell alone (slice 8 changed them, see B11). What changed was that the game says which rule
blocks which specimen, and a dry trial measures an order before anything is used.

## Register

| # | Report | State |
|---|---|---|
| B1 | Battery cell cannot be assembled, no reason given | Fixed in slice 1 |
| B2 | Battery slots do not say which specimen suits which job | Fixed in slice 1 |
| B3 | Specimens cannot be loaded, seen or unseated | Fixed in slice 1 |
| B4 | NEXT recommends a test on a spent specimen | Fixed in slice 1 |
| B5 | Gas capture runs the battery flat before it finishes, and takes very long | Fixed in slice 1 |
| B6 | Cannot save while a specimen is loaded | Fixed in slice 1 |
| B7 | Observe is blank during gas capture; show heat source and gauge | Fixed in slice 1 |
| B8 | "Run selected experiment" sometimes needs two clicks | Changed in slice 1, not reproduced by a test |
| B10 | A test takes up to five setup clicks before it can run | Fixed, slice 7: "Set up for this test" does every quick step at once; the test stays a separate press (`test_awakening.gd`) |
| B11 | The cell's order was a guess: the tests did not decide it | Fixed, slice 8: the tests decide it, and the lab says why (`BATTERY_CELL_SCIENCE_MK1.md`, native smoke, `test_integrated_progression.gd`) |
| B12 | The finished battery added 0.06 kJ to 120 | Fixed, slice 8: about 55 kJ, and older installed ones are brought up to date |
| B9 | Is drilling 400 times expected? | Fixed: one press drills enough for the next building; the outcrop's 40 kg is no goal |
| B14 | Long waits | A new game followed on NEXT alone reaches orbit in 935 steps, about 577 of them real actions (the rest is keeping on driving or watching). Pure waiting was about 32 minutes at 60 to 150 times; waits of hours now build up to 300 times (`test_time_lapse.gd`) |
| B15 | Time held while reading froze machines and the cell lab, and a sleep could spoil a bake | Fixed (Codex review of PR 739): Workers and Recovery keep time running while a machine works, each cell step is followed by the next at once, and no sleep starts during a bake, cut or scan (`test_outcrop_mining.gd`, `test_integrated_progression.gd`) |
| B13 | Too many presses on the way to orbit | Slice 8: recharging is one press instead of four, about twenty times (`test_guided_start.gd`, `test_power_screen.gd`), and one press cuts all the scrap the next part needs (`test_salvage.gd`) |
| C1 | Esc does nothing; no pause, no quit | Fixed in slice 2 |
| C2 | Reading menus drains the battery | Fixed in slice 2 |
| C3 | José cannot take the wheel from the basin | Fixed in slice 2 |
| C4 | NEXT is not visible on the camera feed | Fixed in slice 2 |
| C5 | Guidance swings back and forth to the crash site | Eased in slice 2 (marker, José drives it). Measured in slice 8: a followed NEXT card finishes one goal before the next, and makes four round trips between the crash site and the basin in the first 620 steps |
| C6 | The survey spin sees the probe's own head and hull | Fixed in slice 2 |
| C7 | Show on screen where to drive: just ahead, to the left, or behind | Fixed in slice 2 |
| C8 | Zoom buttons in Observe do nothing; turn the view with the mouse | Fixed in slice 2 |
| C9 | No sign that a button did anything; the pointed-at button needs a stronger glow | Fixed in slice 2 |
| C10 | Unlabelled power meter, question list and switches; figures unexplained | Fixed in slice 2 |
| C11 | "Seat / test contacts" does nothing | Fixed in slice 1 (it was switched off for a moment at every refresh) |
| D1 | Engineering list too narrow, titles cut off, tooltips in the way | Fixed in slice 3 |
| D2 | Nearly everything is red; no groups, search or sorting | Fixed in slice 3 |
| D4 | Many projects wait for the same step, above all a conductor | Slice 8: the Engineering list names the step that helps the most projects at once, and which (`test_engineering_terminal.gd`) |
| D5 | A page that grew while it opened could not be scrolled to its end, so its button stayed hidden | Fixed, slice 8. Found by the playthrough; `test_guided_start.gd` checks every page it opens |
| D3 | Panes cannot be resized and run together | Fixed in slice 3 |
| E1 | Materials need a sortable table, filters and comparison | Fixed in slice 4 |
| E2 | Each experiment needs a readable, permanent report | Fixed in slice 4 |
| E3 | Warn before a test uses the last untreated material | Fixed in slice 4 |
| F1 | Say what every circuit draws and every collector gives | Fixed in slice 5 |
| F2 | Wait for sunlight; recharge to a target | Fixed in slice 5 |
| F3 | A map with what was found and where | Built: the Map screen, with the player's own notes in the save (`map_screen.gd`, `test_map_screen.gd`) |
| F4 | A different picture for each kind of test | Built, slice 6: Observe shows the last finished test, and each report in Materials opens its own (`test_bench.gd`) |
| G1 | Fragment separation is marked "not in this build" | Fixed, slice 6. Sorting was in the game; the plan now leads to the fragment screen (`engineering_plan_checks.gd`) |
| G2 | Higher-force mechanical fixture | Built, slice 6: 1500 N press from the fabricator (`STRONG_PRESS_AND_REACTION_CELL_MK1.md`, native smoke, `test_outcrop_mining.gd`, and its plan walked to the end) |
| G3 | Reaction observation fixture | Built, slice 6: reaction cell, vacuum then rock gas (same note and tests) |
| G4 | Damaged arm repair | Fixed in #740 |
| H1 | Battery, solar, metrology, XRF and vibration plans played to the end, with saves | Done by test: each plan, and the fragment screen, is chosen in a new game and followed on the NEXT card alone, with and without saving and reloading (`test_plan_walk.gd`, CI job `plans`) |
| H2 | Specimens and rock come back after collecting | Fixed, see ROCK_COMES_BACK_MK1.md |
| H3 | Old parts recycled | Fixed: the recycler (RECYCLER_MK1.md) takes failed cells, castings, scrap and part-used samples. Crushed leftovers can still be baked for gas, and wreckage is cut up and cast |

## Evidence for slice 1

- `specimen_native_smoke.cpp`: gas capture is refused, with the charge it needs, when
  the battery cannot finish it; when it starts, it finishes on that battery.
- `test_integrated_progression.gd`, `check_playtest_reports`: slot eligibility and
  reasons, the lab and the plan agreeing on the four specimens, NEXT leading to the
  cell lab, three rounds of load and swap, a save and restore while loaded, the
  reason for each refusal, and every Observe stage.
- The session's last save was also loaded by hand in a throwaway script: it restores,
  NEXT goes to the cell lab, and the dry trial finds an order that qualifies.

## Evidence for slice 2

- `test_pause_menu.gd`: Esc on every screen, time and battery stand still, save and
  quit checks the save, unsaved play asks first, title screen, window close button.
- `test_drive_marker.gd`: the mark stands on the spot when it is in view, becomes an
  arrow on the correct edge when it is not, and goes away on arrival.
  `test_guided_start.gd` checks that every "drive N m" step has a marked spot.
- `test_integrated_progression.gd`: José drives from the ramp foot to outcrop E and
  parks within arm reach, hands the wheel back on a key, then climbs home and
  squares up. Zoom changes the picture.
- `jose_ground_checks.gd`: his turns, stops and stowing. In the reported save he now
  parks in reach; before, "in reach" was remembered from while he was still rolling.

## Evidence for slice 3

- `test_engineering_terminal.gd`, `browser_checks`: full wrapped names, status on a
  badge, only a real emergency red, specimen research under its method, search,
  filter, sorting, folded quiet groups, selection and list kept through a refresh,
  long tooltips wrapped. `order_checks`: the list keeps its groups only under "Grouped
  by type"; every other order is one plain list, so choosing it visibly reorders the
  projects (Jeremy, Dec 26: the menu never changed the order).
- `project_browser.gd` reads the plan for each status. It never decides what is
  possible: the simulation's own reasons do.

## Evidence for slice 4

- `test_materials.gd`: one row per receipt, stock told apart from history, sorting
  with unmeasured values last, filters, search, a report for each finished test,
  measured kept apart from calculated, two specimens side by side.
- `consumption_warnings_checks.gd` and `test_integrated_progression.gd`: melting,
  crushing and gas capture now say which routes they close, and the last untreated
  specimen is pointed out before any of them runs.
- `lab_reports.gd` stores nothing. It reads the simulation's own research log, which
  is already saved, so tests done before this change get their reports too.

## Evidence for slice 5 (power)

- `test_power_screen.gd`: the forecast is compared with what the simulation then does
  over more than 200 s of day and night; sleeping until light and until a target,
  waking with the same circuits on; a moving arm is refused and nothing changes.
- The screen explains the numbers in the reports: all circuits on use 100 W, while the
  surviving fragment gives 50 W only in full light and 12.5 W averaged over a day.
  One earned collector added 1.4 W, so storage alone never closes the gap (3.9 W since slice 8).
