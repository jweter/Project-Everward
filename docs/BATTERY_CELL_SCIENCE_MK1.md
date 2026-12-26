# Battery Cell Science Mk I

Two problems with the battery came out of the Christmas playtest.

**The player's tests did not matter.** Whether four specimens made a working cell was
decided by a number derived from their hidden names. Every test the game asked for
said nothing about it, and the only way to find a working order was to try them all.

**The battery did nothing.** A finished module added 64.5 J to a probe that wakes
with 120,000 J.

## The rule

A cell's readings follow from the resistance test and the bias pulse of its four parts
(`cell_response_v2`, `save_data.hpp`; the same sums in `cell_rule.gd` for the screens):

| Reading | Follows from | Limit |
|---|---|---|
| Voltage | What the positive electrode kept after its pulse, less what the negative kept, times 100 | 0.5 V, so 5 mV apart |
| Resistance | Both electrodes (ohm / 8 when under 1000 ohm, otherwise 25 ohm) plus 4000 / the microamps the electrolyte let through its weaker way | 65 ohm |
| Heat when run hard | 295 K plus 0.35 K per ohm | 320 K |
| Share returned | An electrolyte that passes electrons leaks 50 J of 200, a separator 70 J; resistance costs a little more | 55 % |

These are simplified versions of real ideas: a cell's voltage is the difference
between its electrodes, resistance turns into heat, and an electrolyte or separator
that conducts electrons lets the cell drain itself. The rocks and numbers are fictional.
The rule claims nothing about composition.

The Cell lab shows for each slot what the tests say about that specimen in that job,
works out the four readings before anything is spent, and can fill in the best four
tested specimens. Small specimens go first, so the large ones stay free for cast
parts. The dry trial still checks the sum for 5 J, and the sealed cell still has to
qualify by its own tests. If no four tested specimens work, the lab and NEXT say what
is missing and send the player to test or collect another rock.

## The capacity

The two bench cycles measure the share of its charge the cell gives back. The packed
module weighs a little over half a kilogram and holds 80 kJ charged right up, about
100 J per gram, as a lead-acid battery does. The measured share of that is usable:
52 to 58 kJ, close to half as much again as the probe wakes with. It arrives empty.

## Saves

A cell sealed before this change keeps the readings it was sealed with
(`version` 1 in the save, 2 for new ones). A module already installed is brought up to
the new capacity when the save is loaded.

## Tests

`experimental_cell_native_smoke.cpp` (rule, older cells, older modules, tampering),
`test_integrated_progression.gd` (the screen's sum equals the dry trial and the sealed
cell), `engineering_plan_checks.gd` (four specimens that cannot work send the player
on), and `test_plan_walk.gd -- --project=battery` (new game to installed battery).

## Solar collectors, for the same reason

The load test measures one coupon of the refined lot across 10 ohm. The installed
collector used to be rated as that single coupon, so the first one gave 1.4 W beside
a fragment that peaks at 50 W and a load of 75 W. It is now a panel of coupons from
the same lot (`collector_coupons`), which brings the best rock to the 8 W the mount is
rated for, and the first collector to 3.9 W. Collectors installed earlier are brought
up to date when the save is loaded.
