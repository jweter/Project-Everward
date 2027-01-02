# Teach and Send Mk I

The first step of playing Everward together. The owner asked for it on December 26, 2026: each player has "our own probe", they share resources, and one can teach the other an upgrade "without her probe doing the work". On December 27 they chose this step first. Linking the two probes into one machine comes later. Meeting, helping and the other bonuses are in [Better Together](BETTER_TOGETHER_MK1.md).

## For the players
Two computers on the same Wi-Fi. Each player opens their own game, then **Together** in the onboard computer, types a name and presses **Play together**. One picks the other from the list; the other presses **Let them in**.

- **See**: what the other probe is doing, its battery, and a small picture from its eye every ten seconds.
- **Teach**: any part you have built at the fabricator. Both computers play the fanfare. The pupil still builds the part from their own rock, but skips the tests.
- **Send**: rock from your storage cache and hull metal on board. What does not fit comes back, with the reason.

What was taught or given belongs to the save and stays when you play alone. Save the game to keep it.

## Two games, not one world
Each computer runs its own simulation with its own clock, so nobody waits when the other speeds up time. The core holds one probe and refuses a save with two; one shared world would be a far larger change. Both games start at the same crash site with the same rocks, which is why a lesson from one is true in the other.

## What a lesson is
A fabricator recipe asks for rock that is proven hard, and for some parts also insulating or clear. A lesson carries those proofs for the rocks the teacher knows. So one lesson opens every part made from the same kind of rock, and the screen says so. Everything else a part needs (a lens before the scan mirror, a mining bot before its trays) stays. A drill bit still needs a hard sample of one's own.

The simulation checks each lesson against the world itself. A false one is refused, from the network and from a save.

## Mass
A parcel leaves the cache when it is sent and waits in the sender's `outbox` until the other game answers. The receiver writes down the parcel's id, so a repeated message adds nothing. If the line drops, the parcel goes again when both are back. Once the other game may have heard of a parcel, only its answer settles it, so the same rock is never in both; one that was never sent out can be taken back by hand. A refused parcel comes home when there is room, also when playing alone.

`neighbour_v1` in the save holds lessons, received kilograms, ids of unpacked parcels and the outbox. Every existing mass check now allows for what was received and counts what is still on its way. A game played alone writes no such field.

**Known limit:** each player can load an older save. Loading a save from before a parcel was sent, or from before it arrived, can double or lose that parcel. Two separate saves cannot prevent this.

## The network
`play_link.gd`. TCP 47310-47313 for talk, UDP 47320-47323 for finding each other. Nothing is open until the player presses Play together, and everything closes with Stop.

- One other game at a time, let in by hand. It gets a random word with which it may return after a dropped line.
- Messages are length-prefixed JSON of at most 256 KB, checked field by field. No objects are decoded. The picture is plain points of one fixed size.
- Both games must have the same `PROTOCOL` number. Raise it when a message changes.
- The talk is not encrypted. It carries the players' chosen names, the state of the probe and its picture, and is meant for a home network.

## Tests
`test_play_together.gd`: the native rules, forged saves, building a taught part, and then two real processes that find each other, teach, send, refuse, lose the line and pick it up again.

Not tested: two real laptops, home Wi-Fi, the Windows firewall, and whether two people enjoy it.

## Not in this version
- Teaching the lens, drive or batteries. These are proven on one particular specimen, not on a kind of rock.
- Playing from two houses.
- Linking up in orbit.
