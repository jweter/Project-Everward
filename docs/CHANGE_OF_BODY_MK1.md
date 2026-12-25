# Change of Body Mk I (design note)

Status: **built.** Not yet tried by a person or on a real graphics card. The rule about identity is
ADR-0017 in `DECISION_LOG.md`. The owner asked for free switching on 2026-12-25.

The second probe hangs in the ring of the dock, whole and dark. Until now the only thing to do was to
wake it, and then it was somebody else. The player can also move into it.

All numbers are a versioned gameplay balance proposal (v1).

## Player view

- Beside the rock, with the second probe whole and a full tank ready for it, the NEXT card says
  **press G to wake it, or to move into it yourself**. G opens a choice with both sides written out.
  Nothing is chosen beforehand, and Esc leaves it for later.
- Moving saves the game first, as "Just before the new body".
- It goes dark. The new eye opens, finds the old body, and its lamp lights it. A card says what
  happened. Then the eye turns back to where its nose points, and the card leads out of the ring.
- The new body is lighter and livelier, and has the one better thing it was built with:
  - *How far it goes*: a hotter engine, so voyages take less gas.
  - *What it makes out*: **X** looks closer, and the place at the end of a voyage comes into view twice as early.
  - *What it carries*: its hauler digs 120 kg at a time instead of 60.
- The old body stays where it was left. Its lander digs for the dock, or rests, as told on the
  Workers screen. It is solid, and nobody is in it.
- Once out of the ring, **N** takes the player from one body to the other, as often as they like. So
  does the button on the Workers screen. It goes dark for a moment and the other eye opens. Each body
  keeps its place, its gas, its engine and its hauler's hold. The one nobody is in works for the dock.
- It needs both bodies at the dock's rock, the one being left almost still and out of the ring, no
  road drawn and the hauler home. The game says which of these is missing.
- There is one new body. The ring is free again; the next probe in it can only be woken.

## Rules (`change_of_body.hpp`)

- The same conditions as waking: whole, beside the rock, holding still, 200 kg of gas for its tank.
- A probe that is awake cannot be moved into. It is somebody.
- The new body weighs 972 kg empty and holds 200 kg of gas. Its main engine gives 6000 N, its spin
  torque is 800 Nm.
- The body nobody is in keeps its gas and digs 0.2 kg of rock a second for the dock.
- Voyages, their gas and the hauler's load are worked out for the body the player is in.

## Saving

`works` in `orbit_v1` has gained an optional `body`, and `orbit_v1` an optional `legacy`: the body nobody is in. Its optional `first` says that the player is back in the old one and this is the new one. Older saves
load unchanged. A save is refused when it has one without the other, when the old body lies inside
the rock or the new one, or when the gas on board and left behind is more than was ever fetched.

## Tests

- `change_of_body_tests.cpp`: when it can be done, what the new body is, how close two hulls are.
- `change_of_body_check.hpp`, in `docking_native_smoke.cpp`: the same on a real game, for two kinds
  of body, saved and loaded.
- `test_change_of_body.gd`: by the card's words to the choice, through the move and out of the ring
  without touching anything, the old body's orders, and an older save loaded afterwards.

## Known limits

- The arm belongs to the old body. The Hardware screen draws the body the player is in; the small
  picture under it is always the old one.
- Nobody can change bodies over a distance: with one of them away on a voyage it has to come home first.
- Battery and solar figures are carried over; the new body has none of its own yet.
- The body nobody is in cannot be sent on voyages, and its lander's trips are drawn, not simulated one by one.
- A probe let go from the ring flies straight out at first, and is drawn passing through a body parked right in
  front of it.
