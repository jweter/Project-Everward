# What a sample is called

Jeremy, December 26, 2026: "we shouldn't have to have a billion versions of sample 01
... we need to label these samples as what they are once we can identify the material."

## One line for each rock

Every piece of one rock is the same material (`docs/ROCK_COMES_BACK_MK1.md`), so the lists
show the rock and not each piece.

- Research: the Sample list has one row for each rock, with how many pieces are left. A second
  list, Piece, is there when a rock has more than one. Pieces that are used up, with nothing
  made from them left, are only counted. `choose_lot(lot)` selects any lot by its stored name.
- Materials: a rock with several pieces is one line that opens. The line adds up the weights and
  shows what the tests on any of its pieces found.

## The name is earned

`material_identity.gd` turns measurements into a name, and `Plain.known` carries the names to
every screen that already uses `plain_words.gd`. Nothing is stored and the simulation is unchanged.

| What was measured | Name |
| --- | --- |
| nothing that tells | Specimen 2, Outcrop A |
| carries current (under 1 kΩ) or not | Metal-bearing rock, Stony rock |
| 2% or more gas and water driven out by heat | Claystone, Claystone with metal |
| 30% or more, or the ice seam in plain sight | Dirty ice |
| X-ray (XRF) lines | Iron ore, Titanium and zinc ore, Plain stone |

The strongest X-ray line names the ore; a second metal shares the name at 90% of it. Line
strength is not a concentration. "Iron metal" or "iron oxide" for the refined part comes from
whether it conducts. XRF does not see carbon or other light elements, as in reality, so no
name mentions carbon.

## Why refine

Under the Sample list the terminal says what the rock is, how that is known, which test would
tell more, and why refining is worth it: a rock is a mix, and parts need the pure mineral.

## Tests

`test_materials.gd` (names, grouped lines), `test_site_guide.gd` (names in sentences),
`test_plan_walk.gd -- --project=instrument:xrf` (a new game to the first X-ray scan).
