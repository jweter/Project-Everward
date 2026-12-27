# Rock comes back, Mk I

Jeremy, December 25, 2026: "respawn the specimen nodes after collecting, we are collecting a small amount of a node, not the only source of this material in the galaxy. materials need to respawn." And: "keep it grounded in science as much as possible, without being horrible to play."

## Why it happens
What sticks out of the ground is the tip of far more rock. The surface heats up every day and freezes every night. That cracks it (thermal stress weathering, seen on Earth's deserts, Mars, the Moon and asteroids), and a fresh piece works loose where the old one was taken. Real weathering takes far longer; the game runs it at one light cycle (600 s) so that nobody waits.

## Specimens on the ledge
- One light cycle after a specimen has been taken in, the next piece of the same rock lies in the same place with the same mass.
- There is one piece at a time in each place. Taking it starts the next day's wait.
- It never appears under the probe, while the probe moves, or while the arm carries something.
- Its body is `<specimen>:fresh-NN` and its lot `<lot>-fresh-NN`, counted from 02. `material_source_key` maps it to the first specimen, so every test gives the same result. Each piece keeps its own receipt and its own tests.

## Outcrops, crags and the ice seam
- At each new light cycle, everything that was dug into gets a fifth of its full amount back (8 kg for a 40 kg outcrop, 180 kg for the ice seam), up to full.
- Bots and teams that wait at a rock that ran dry go on by themselves when it has rock again.
- So the cache fills up sooner or later. A full cache makes room for a rock it has less of: some of the most plentiful kind is tipped out, for the mining bot's loads and for rock the probe carries home. When the bot brings more of the plentiful kind itself, it tips out that load and stops.
- The mining bot stays on the ledge. The card never sends it for rock from the basin, and the fabricator prefers rock that the bot can fetch.

## Saves
- No new native save fields. The pieces are ordinary receipts and bodies, and older saves load. An old save starts to get rock back at its next light cycle.
- Opening checkpoints retain the selected specimen by its stable body ID, including a fresh piece, cut sample or station portion. The previous authored index remains readable for old checkpoints. The checkpoint also preserves whether the player explicitly selected it, so guidance does not replace that selection during reload.
- A refused checkpoint leaves the current selection and lookout intact. Checkpoints reject out-of-range fresh-piece sequences and any older piece that has not been taken in before a later one exists.
- A save is refused if an outcrop holds more than its full amount, or less than its full amount without the rock having been taken, or if a piece exists without the ones before it.
- A game saved with fresh pieces does not load in an older build.

## Code and tests
- `everward_sim_core.hpp`: `weather_outcrops`, `return_specimen`, `specimen_pieces`.
- `recovery_panel.gd`: `fresh_piece`, `watch_ledge`. `earned_eye.gd`: `checkpoint_world_matches`, `outcrop_whole`.
- `test_rock_returns.gd` collects a specimen, waits a day, collects the next, tests both, saves and loads, and empties and refills an outcrop.

## Not in this version
Planets that recover, seasons and living worlds are later work.

## The furnace tender changes crag with rock on board

Called home while the hearth is full of metal, the tender parks holding its rock.
It used to refuse every other crag until that rock was baked, so on the way to a
launch it could not be sent to the ice, and NEXT had nothing left to say. Sent to
another crag from its dock, it now tips the old rock out first. Sent back to the
same crag, it keeps its load. The native sled test covers both.
