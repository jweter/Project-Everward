# Owner playtest, December 25, 2026: remediation register

Sources: 18 in-game F6 reports from one session, then two longer lists of notes on
the battery route, research, guidance, power and the Engineering screen. They are
merged here into one list, blockers first. The report zip and its pictures are not
in this repository (it is public).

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

The rules of the cell are unchanged. What changed is that the game says which rule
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
| B9 | Is drilling 400 times expected? | Wording in slice 1: a handful of cuts is enough |
| C1 | Esc does nothing; no pause, no quit | Open, slice 2 |
| C2 | Reading menus drains the battery | Open, slice 2 |
| C3 | José cannot take the wheel from the basin | Open, slice 2 |
| C4 | NEXT is not visible on the camera feed | Open, slice 2 |
| C5 | Guidance swings back and forth to the crash site | Open, slice 2 |
| C6 | The survey spin sees the probe's own head and hull | Open, slice 2 |
| D1 | Engineering list too narrow, titles cut off, tooltips in the way | Open, slice 3 |
| D2 | Nearly everything is red; no groups, search or sorting | Open, slice 3 |
| D3 | Panes cannot be resized and run together | Open, slice 3 |
| E1 | Materials need a sortable table, filters and comparison | Open, slice 4 |
| E2 | Each experiment needs a readable, permanent report | Open, slice 4 |
| E3 | Warn before a test uses the last untreated material | Open, slice 4 |
| F1 | Say what every circuit draws and every collector gives | Open, slice 5 |
| F2 | Wait for sunlight; recharge to a target | Open, slice 5 |
| G1 | Fragment separation is marked "not in this build" | Open, slice 6 |
| G2 | Higher-force mechanical fixture | Open, slice 6 |
| G3 | Reaction observation fixture | Open, slice 6 |
| G4 | Damaged arm repair | Open, slice 6 |
| H1 | Battery, solar, metrology, XRF and vibration plans played to the end, with saves | Open |
| H2 | Resources never run out for good; old parts recycled | Open |

## Evidence for slice 1

- `specimen_native_smoke.cpp`: gas capture is refused, with the charge it needs, when
  the battery cannot finish it; when it starts, it finishes on that battery.
- `test_integrated_progression.gd`, `check_playtest_reports`: slot eligibility and
  reasons, the lab and the plan agreeing on the four specimens, NEXT leading to the
  cell lab, three rounds of load and swap, a save and restore while loaded, the
  reason for each refusal, and every Observe stage.
- The session's last save was also loaded by hand in a throwaway script: it restores,
  NEXT goes to the cell lab, and the dry trial finds an order that qualifies.
