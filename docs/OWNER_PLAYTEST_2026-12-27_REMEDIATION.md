# Owner playtest, December 27: nine reports and what was done

Four F6 files, played on commit 7b16620 on a laptop with Intel Iris Xe graphics, 2560x1494, high.
The files and their pictures stay out of this public repository. Tracked in #777, the frame rate in #776.

| # | Report | Done |
|---|--------|------|
| 1 | The planned storage bin is drawn as a box | The outline comes from the building's own model (`building_outline.gd`) |
| 2 | Likes seeing what comes next | Kept |
| 3 | The hull should visibly change when dead parts are cut off | `HULL_BURDEN_MK1.md` |
| 4 | Serious lag, 1 picture a second on the Power screen | See below |
| 5 | Beside an ore, but it can be neither found nor drilled | F and G work the crag beside the hull, and Recovery shows the crags around it with a button. Saves from before PR 773, where a mining bot took the probe's drill bit, get it back |
| 6 | Stuck at the sun furnace | The gas on board was full, so nothing could be unloaded. Now as much is taken as fits, the rest keeps in the jar, and the hearth always clears |
| 7 | Space went back to an old save | PR 774; checked again here |
| 8 | See the hauler at work, and let José stay by the rock | The picture follows the hauler (L changes eyes). U lets José fly to the rock and hold 8 to 32 m from it; any flying key takes over |
| 9 | The music in space repeats | Six more pieces, shuffled (`SOUND_AND_MUSIC_MK1.md`) |

Seen in the pictures: square edges in the clouds of the night sky. The noise used a sine that some graphics chips
compute differently on either side of a cell. It uses whole numbers now, so the clouds and stars have moved.

## The lag

- The list of loose rock was built again about a hundred times for each picture, longer with every piece taken. It is now
  kept until a piece really comes loose or is taken in (`get_piece_stamp`). One step of the report's own game went from
  about 25 ms to 5 ms, and the once-a-second refresh of an open screen from about 90 ms to 55 ms (cloud processor).
- Behind the open onboard computer the world was still drawn for every picture, to be shown only as a dark blur. It is
  now drawn twice a second there, or ten times while the rail shows running work.

Not proven: the frame rate on the laptop itself, and the lost graphics device of #776, which could not be reproduced
without that hardware. Nobody has listened to the new music yet.

Checked by `test_dec27_playtest.gd`, `specimen_native_smoke.cpp` and `test_music.gd`.
