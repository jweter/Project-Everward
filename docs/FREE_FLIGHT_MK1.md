# Free Flight Mk I (design note)

Status: **built.** Not yet tried by a person or on a real graphics card.

The launch ([Departure Mk I](DEPARTURE_MK1.md)) flies itself. When its engine stops, in orbit,
the controls become the player's: real thrust, spin and drift, and something to fly to. It is
the first playable part of the owner's direction in
[Selectable flight control schemes](FLIGHT_CONTROL_SCHEMES.md).

All numbers are a versioned gameplay balance proposal (v1).

## The flight (`free_flight.hpp`)

- 60 fixed steps a second. Position and speed are relative to the orbit; attitude is a
  quaternion. Body axes: x forward, y left, z up.
- Main nozzles 600 N along the hull, side jets 240 N, turning torque 320 Nm. Push and turn
  act on the real mass, gas included: a heavier probe answers more slowly.
- Everything costs gas, at 660 m/s of exhaust speed. A launch takes 40 kg more than its burn
  needs (`load_kg`), so that there is gas to steer with. No gas, no push.
- Let go and the probe goes on. Nothing in space stops it.
- The flight computer needs its processor. Without it the probe only drifts.
- Orbit is above the night: the fragment, the collector and the fans have full sun, whatever
  the clock on the ground says.

| Scheme | Turning | Drift |
| --- | --- | --- |
| **Flight Assist** (default) | stops when the key is let go | sideways drift is stopped; speed ahead stays, so coasting is free |
| **Six Degrees** | goes on until it is countered | nothing is stopped, as in Descent |

The brake stops spin and drift in both. The assist pays for its help in gas.

## Keys

W S push, A D turn, arrow keys tip the nose (left and right also turn), Q E roll, Z C sideways,
R F up and down, **Space** stop (hold), **V** change scheme, **B** flight log, **H** call the
hauler when the tank is empty ([No Lost Progress](NO_LOST_PROGRESS.md)).

**Mouse:** hold the left button and the nose turns toward the pointer, faster the further it is from
the middle; at the middle it stops turning. Let go and the scheme takes over again. It sets how
fast to turn, not how hard, so it feels the same in both schemes, and a key wins on its own axis.
The pointer is never captured, so the panels and F6 stay within reach.

## What there is to find

The wreck is the front of the probe. The rest of it (storage, tanks, instrument bay, fans,
engine) stayed in orbit, 235 m ahead. `aft_hull.gd` builds it from the
[canonical sheets](PROBE_FORM_MK1.md) with the parts of `prime_hull.gd`. Its torn end matches
the wreck's lugs, some fan petals are gone, and one lamp still blinks. It can be bumped.

Reached means within 5 m of the torn end at 0.4 m/s or less. Once the player has stopped, or
20 s later, a card says what this is and how to join it.

## What the player is told

- One line in the picture says what to do now ("Hold A to turn left 12°"). It stands until that
  is done, with separate limits for starting and ending, so nobody taps a key at the edge of
  one. A turn is called off early, because it carries on.
- A bracket marks the stern, or an arrow at the edge shows the way. A ring marks where the
  probe is really going, which is not always where it points.
- The line under the picture: distance, closing speed, gas.

## Limits and open points

- Two of the ten schemes. No remapping, and no sensitivity setting for the mouse.
- The stern does not turn. Joining it, and saving in orbit, came with [Whole Again Mk I](WHOLE_AGAIN_MK1.md).
- Hull damage does not weaken the jets yet; rule 4 of the schemes document asks for it.
- The world below is a backdrop. There is no way down.

## Tests

`free_flight_tests.cpp`, `specimen_native_smoke.cpp`, `test_free_flight.gd` (keys, directions,
words, hand-over) and `test_guided_start.gd`, which flies to the stern with real key events and
only by the words in the picture: with the assist in the plain run, without it in `--resume`.
