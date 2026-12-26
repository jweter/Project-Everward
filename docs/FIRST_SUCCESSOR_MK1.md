# First Successor Mk I (design note)

Status: **built.** Not yet tried by a person or on a real graphics card.

The first thing the probe makes that is not a tool. The player decides what the next probe does
better, what it is told first and what it is called, watches it grow inside the ring of the dock,
wakes it, and lets it go.

All numbers are a versioned gameplay balance proposal (v1).

## Player view

- With the main engine mended, the NEXT card says to press **G** to design the next one. Nothing on
  that screen is chosen beforehand, and it cannot begin without a name.
- One thing it does better: how far it goes, what it makes out, or what it carries. Each shows on
  its hull. Its first task is to look, to build a dock where it arrives, or to go on and make others.
- It grows in six pieces while time passes. Whole, it hangs in the ring with its lights out until the
  player, beside the rock, wakes it. Its fans open, its eye lights, and the first thing it sees is
  its maker: the player looks through it this once, and never again.
- **G** lets it go. It backs out of the ring, turns, and burns away among the stars.

## Rules (`first_successor.hpp`)

- One at a time, and only after the main engine burns. When it has left, the ring is free again.
- Six pieces, each 150 kg of iron, 12 kg of heavy metal and 8 minutes. That is 900 kg and 72 kg:
  two trips of a freighter to the iron splinter. The dock's iron goes first, then the probe's own
  if it lies beside the rock.
- It wakes with 200 kg of gas, taken the same way.
- A full tank gives it 842 m/s, or 1216 m/s with the better engine.
- What it does better and what it is told decide what becomes of it: `FAR_FAMILY_MK1.md`.
- The design has a version name and a number, beside the name of the probe itself.

## What it is

It starts with its maker's plans and knowledge and is somebody else from the moment it wakes. The
game does not let the player steer it, see through it or call it back.

## Saving

`works` in `orbit_v1` has gained an optional `successor`. Older saves load unchanged. A save is
refused when the child is older than its dock, was built from metal nobody fetched, or is awake
before it is whole.

## Tests

- `first_successor_tests.cpp`: costs, order of steps, names, forged states.
- `successor_check.hpp`, in `docking_native_smoke.cpp`: the same on a real game.
- `test_successor.gd`: by the card's words from a mended engine to its leaving, and that it touches
  nothing on its way out.
- `test_guided_start.gd`: the same at the end of the whole game.

## Known limits

- What it does after it has left is told in letters, not seen.
- Once awake it cannot be moved into. Before that it can: `CHANGE_OF_BODY_MK1.md`.
