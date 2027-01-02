# Ship Forms Mk I

The same parts, joined in another way than one behind the other. Asked for by the owner on January 1, 2027: upgraded ships "should look nothing like a simple probe". The pictures in `concept_art/2027-01-01/titan-redesign.jpg` (a cage, rings, a solid of plates, wedges) are where this leads, at far larger sizes.

## What the player does
Five buttons stand over the picture on the drawing board, each with a small sign of its form. Changing the form keeps every part and all that hangs on it. Four new ready-made drawings show the forms: Halo (ring), Polaris (star), Bastion (cage) and Manta (wedge). The names are provisional.

In every form but the line the part behind the nose is the **heart**. The stern is joined to the heart, and the others stand round it, in the order of the list:

| Form | Where the others go | Good at | What it costs |
| --- | --- | --- | --- |
| Line | one behind the other | light, the engine pushes through the middle | long, so it turns slowly when it is heavy at both ends |
| Cage | four edges, two opposite ones first; then another four behind them | many collars close together | the most beams |
| Ring | end to end round the heart | room for many parts at a short length | turns slowly, and opposite parts must weigh the same |
| Star | up to six arms, then farther out on the same arms | jets far out: it turns quickly | sticks out far to all sides |
| Wedge | pairs of wings, each farther out and back; an odd one goes behind the heart | nods quickly | wide |

## What follows from it
- Beams hold the parts. They weigh 30 kg for each metre at a thickness of half a metre, and their mass goes with the square of the thickness.
- The centre of mass and the spin inertia come from where the parts really are. The mark on the drawing board shows the centre, also when it lies beside the engine's line. A ship that is too heavy on one side is refused by the yard, as before.
- Small jets turn the ship by their distance from its middle, ahead or behind, or out to the side. Jets to the side count for 0.7 of that, because they help about only two of the three ways round. This is the one number here that stands for a longer calculation.
- Beams and wings knock against things like the rest of the ship. A wide ship gets more room in the berth and at its mooring, and its hoops are wider.

- A form with nothing beside its heart would only be a line by another name. The drawing board says so, and the yard does not build it.

## Code
- `drawing_frame` in `ship_drawing.hpp` is the only place that knows where a part goes. Mass, touching, the berth and the picture all ask it. A new form is one more branch in it, and its name in `drawing_forms`.
- `get_drawing_frame` hands it to Godot: a place for every part, and the beams. `drawn_ship.gd` draws beams by their thickness, and puts a lid on every end that nothing is joined to.
- Saves: a drawing has an optional `form`. Without one it is a line, so older saves load unchanged. An unknown form is refused.

## Checked
- `ship_drawing_tests.cpp`: every ready-made drawing in every form, no part standing in another, the mass of the beams, balance.
- `own_flight_tests.cpp`: the four new ships have room in the berth and at their moorings at every size, and get round the hoops on their own gas.
- `yard_check.hpp`, `test_design.gd`: saving, refusing, the buttons, and that every part can be seen and picked in every form.
- Not checked: nobody has flown one yet. Look and speed were checked with software rendering only.
