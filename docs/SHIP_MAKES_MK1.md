# Ship Makes Mk I

Ships that grow. The owner asked on January 1, 2027 that "replacing a component should change both its functionality and its visible 3D representation", and for a history of generations with names and version numbers. This is for the ships of the player's own design ([Ship Design Mk I](SHIP_DESIGN_MK1.md)).

## What the player does
1. **Build.** The yard counts the parts it has built, of each kind. After three of a kind it works out the second make, after ten the third. A part at half the size counts for a quarter, and one larger than size 1 counts once. The parts of a swarm count as well. The drawing board says how far the yard is.
2. **Choose.** A new part on the drawing board is always the newest make the yard knows. "Change its make" goes through the known makes of the picked part, and "Newest makes" changes all of them.
3. **Refit.** "Rebuild it" on the yard desk opens the drawing board for a ship that lies at its mooring. Its parts, form and size can be changed, its name stays. It goes back into the berth, and the builder bot changes only what is new. Calling it off before work began puts it back as it was.
4. **Look back.** "What it was before" shows every version of the ship side by side, as it looked then, with what was new, since which day, and its best time round the hoops.

## Rules
| | First make | Second | Third |
| --- | --- | --- | --- |
| Look | warm plates, gold rings | white shells, steel rings, one line of light | black glass, smooth shoulders and ribs, two lines of light |
| Iron | 1 | 0.86 | 0.72 |
| Gas in a tank | 1 | 1.20 | 1.45 |
| Push of an engine | 1 | 1.3 | 1.6 |
| Power a reactor makes | 1 | 1.5 | 2.2 |

All factors are in `drawing_makes` in `ship_drawing.hpp`. They are game numbers, chosen so that a whole refit can be felt in flight, and not taken from real hardware. Newer makes need a little heavy metal in place of iron.

- New parts take the version from 1.0 to 1.1. Another form or size makes it 2.0.
- Iron and heavy metal in the parts that go are melted down for the new ones. Nothing is paid back beyond what the refit needs until the ship leaves the berth, then the iron left over goes to the stores.
- A refit takes at least 15 minutes of work, or a quarter of the time of a whole ship if that is less.
- A ship keeps its first version and up to six later ones. The second oldest is dropped when there are more.
- A ship from an older save has no date for its first version. The history says so and does not make one up.

## Code
- The make is part of the part's id: `tank`, `tank2`, `tank3`. `drawing_base` and `drawing_make` take it apart. Rules about a kind of part must use the base.
- `Shipyard::practice` counts parts built. `Berth::was` is the ship being rebuilt. `OwnShip` has `major`, `minor`, `since_s` and `past`.
- Saves: all of these are optional. A save without `practice` counts what stands in it.
- `drawn_ship.gd`: `WEAR` swaps the metals of a make, `_newer` adds its lines of light. `ship_history.gd` is the history page.

## Checked
- `ship_drawing_tests.cpp`: every later make is lighter or better, and never worse in what it is for.
- `yard_check.hpp`: learning, refusing unknown makes, refitting, calling off, forged saves, nine refits in a row.
- `test_refit.gd`: the whole road through the buttons, from the first order to the history page.
- Not checked: nobody has played it. Whether three and ten are the right numbers is a guess. Look and speed were seen with software rendering only.

## Next
More than three makes, and makes that come from discoveries instead of practice. Then ships too large for one berth, built section by section.
