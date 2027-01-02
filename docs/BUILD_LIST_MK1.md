# Build List Mk I

The player decides what the station becomes, and in which order. The dock takes it up one after the
other, and the freighters fetch what the next thing needs.

Part of: [control center](CONTROL_CENTER_MK1.md), [station modules](STATION_MODULES_MK1.md),
[star swarm](STAR_SWARM_MK1.md). It is the first standing order for the whole fleet
(FLT in [the expansion](expansion/FLEET_AUTOMATION.md)).

## For the player

- **Plan your station** in the control center (K) opens a model of the real station. What stands is solid,
  what is on the list hangs in its place as a drawing in light, with its number.
- On the list: levels of the control center, every module, store rooms (with the factory) and seeds for
  the sun. Eight things at most. **Sooner** and **Remove** change it at any time.
- **Build it all** starts it. One line says what happens now, or what it needs from the player.
- **Let time pass until you are needed** stops when something has to be flown in, or the list is done.

Modules still have to be brought to their places, and seeds to be sent. The list takes away the looking
after stores, not the decisions or the flying.

## Rules

- `build_list_step_v1` begins the first thing when the dock makes nothing else and its metal is there. It pays
  as a manual order does: the dock's stores first, then the probe's, if it lies beside the dock.
- Before it come a child that grows in the ring, and the factory's own machines. Programs of the control
  center and mirrors take only what the list leaves, and the dock holds its iron back from the probe.
- `build_list_fetch`: when heavy metal is short, freighters at the dock go to the surveyed place that gives the most
  of it per hour; else the same for iron. What is already on its way home counts. Resting freighters
  help too. The routes the player gave are kept, and followed again when nothing is short.
- Something that costs more iron than the stores can hold says so: make room, or bring the probe beside.

## Saving

`works.build_list` holds `what` and `working`, only when there is something to hold. Older saves have none.
Unknown things, more than eight, or a list without a control center are refused.

## Checks

`station_tests.cpp` (rules), `station_check.hpp` in the native smoke (saving, forged saves), and
`test_build_list.gd` (through the buttons of the screen, with a resting freighter that sets off). GitHub does not run the last one.

Not tried yet by a person, and not on a real graphics card.
