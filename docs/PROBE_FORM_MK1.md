# Probe form Mk I

The probe in the game builds toward the owner's Generation-1 sheets (`assets/reference/probe/gen1-prime/canonical/`, `PRIME_PROBE_ACCEPTANCE.md`). Canon holds: the sheets show the first *working* version. What crashed is a damaged part of it, and each upgrade the player earns takes the form it has on the sheets.

## What each upgrade becomes

| Earned in the game | Drawn as |
| --- | --- |
| Start | The forward end of the hull: round body, bolted collars, blasted plates, dark tile, bronze conduit, one flank torn open, sheared lugs at the stern (sheets 04, 07) |
| Lens Mk I | The lens cell with violet and green coated glass (sheet 07, panel 6) |
| Scan mirror | The toothed drive ring and its three motors |
| Fine stage | The hood and two small guide eyes |
| Colour filters | The filter wheel's housing, one pane per filter |
| Port arm | Dark tubes inside a light cage, round bearing drums at shoulder, elbow and wrist, hoses that bend past each joint, and a three-finger hand (sheet 06) |
| Sample head, drill | The tools that seat on that wrist |
| Repaired starboard arm | The same arm mirrored, with a broad foot in place of the hand. It folds when idle and stands on the rock while the port arm works |
| Fan array | The upper fan: fourteen petals on bronze ribs, unfolding over the hull (sheets 01 to 04) |

Still to come: lower fan, radio dish, two more arms, sensor boom, reactor, instrument bay, storage, main propulsion. Nothing in the game claims to grant them yet.

## Port arm

Only the look changed. Reach, joint positions, collision and what the arm can pick up still come from the native arm, and every part is placed from its joints. The mount runs from the hull to the native shoulder. Each hinge turns about the line square to the two parts it joins; when they are straight, the native roll of the arm's plane decides, so nothing snaps round as the arm folds.

## Fan array

A third part to cast at the sun furnace: 18 kg of the wreck's metal, 6000 J, 150 s. It adds up to 24 W in full light, as much as three collectors at their limit. The torn strip that stood there is replaced. The sheets call these fans radiators; the repository's model of the probe tracks the sun with them, and the game follows the model.

The rating is saved as `awakening_fan_peak_w` and refused on load unless `salvage_v1` holds the casting, and the other way round. Older saves load unchanged.

## Hardware screen

The Hardware screen opens with a side view of the whole probe. Green parts work, amber parts are part way, grey ones are not built. Any part can be chosen, by clicking the drawing or with the buttons below it, which the keyboard reaches too. The report beside the drawing says what the part does, what you have, and what comes next, with numbers from native receipts. If a casting cannot be started, it gives the native reason. It stays on the chosen part.

A part gained while playing is marked "new" until it is looked at, and its report then shows what was there before. The first look and a restored checkpoint announce nothing.

Colour filters, the hand with its tools, and the ground drive have their own places. The ground drive is not on the sheets: it is what the wreck stands on. The cast gas bottle belongs to the furnace tender, so it is not shown as part of the probe.

It reads native state only. Issue #642 stays open until the owner says the screen reads clearly.

## Night sky

A generated nebula, denser stars and a few bright ones stand over the basin at night, behind the ranges. The owner's reference photos set the mood and are not used or stored. It adds no light to the ground and names no real object. The eye shows it in colour only once colour is earned.

## Where it is

`prime_hull.gd` (hull, eye, fan), `prime_arm.gd` (arm parts), `native_arm_visual.gd` (placing them), `probe_plan.gd` (the drawing), `opening_sky.gd` (`nebula`). The hull stays inside the native outline and its collision is unchanged. Tests: `test_player_experience.gd` (arm), `test_probe_plan.gd` (the drawing and its report), `test_salvage.gd` and `specimen_native_smoke.cpp` (`FAN_ARRAY_NATIVE_PASS`).
