# Better Together Mk I

The second step of playing Everward together, after [Teach and Send](TEACH_AND_SEND_MK1.md). On January 2, 2027 the owner asked for "bonuses for playing together": learning bonuses, sending resources, and perhaps "meeting up and helping each other".

## For the players
- **Meet.** The other player's probe is drawn in your world, where it stands in theirs, with its name and distance. Both worlds start as the same place. When both are on the same spot, as at the very start, it is shown a few metres off.
- **Side by side** (30 m on the ground, 150 m in orbit, at the same rock): every arm job takes a third less time, for both.
- **Help with the drill.** While the other one drills or cuts, their gauge appears on your screen and **E** blows the chips out of their hole. It cools the bit, frees it when it is stuck, and for 1.6 seconds the rock can be pressed harder before it chokes. A new puff takes 2.4 seconds, so timing counts. A pass cut that way brings up as much as 2.5 times the rock; alone the best is 2.
- **Share charge.** Side by side, battery charge can be sent like any parcel. The giver always keeps 5 kJ.
- **Trade between docks.** Iron and gas go from one dock's stores to the other's. Before this, sending ended the moment a probe left the ground.
- **Study together.** While both have a control center, programs are worked out one and a half times as fast. A step that the other has already worked out goes four times as fast. The metal is still paid.

Nothing needs a second player, and nothing is taken from one who plays alone.

## Why it is true
Drillers flush the hole because cuttings left in it choke the bit. A clean hole moves the founder point up, so more weight still makes chips.

## Rules
- It is still two games with two clocks. A place is a message (`here`, five times a second, twelve while drilling); the picture of the other probe collides with nothing and the simulation does not know it.
- `set_company` tells the simulation each frame whether the other is near and how fast to study. It is never saved and ends with the line.
- A parcel of charge counts kilojoules where others count kilograms.
- `neighbour_v1` gains an optional `lent_s`: the study time the other player saved. A save is held to it: no more than three seconds for each second there was. Iron and gas from the other dock are counted in the dock's own balance.
- `PROTOCOL` is 2, so both players need the same copy of the game.

## Tests
`hand_drill_tests.cpp` (the puff) and `test_play_together.gd`: charge, dock parcels, forged saves, study times, the ship drawn in orbit, and two real processes that meet and help with a cut.

Not tested: two real laptops, how it feels with the delay of a home network, and whether two people enjoy it. The other ship in orbit was checked by position, not by eye.

## Not in this version
- Linking the two probes into one machine, with two eyes and the electric blade.
- Seeing the other one's arm, fans and upgrades on their probe, or meeting on other worlds.
