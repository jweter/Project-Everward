# Space Dock Mk I (design note)

Status: **built.** Not yet tried by a person or on a real graphics card.

The first thing the probe builds that is not a part of itself. A builder drone made from the
rock's iron welds a dock onto the rock while the hauler keeps iron coming: two workers on one
project, which is what the owner asked builder drones and teams for.

All numbers are a versioned gameplay balance proposal (v1).

## Player view

- With 40 kg of iron on board, **G** makes the builder. It takes three minutes in the stern's
  workshop.
- The builder carries one piece at a time to the rock and welds it on: a foot, six arcs of a ring,
  and a head with tanks, lamps, clamps and a digging arm. **G** stops it after the piece it has.
- The picture goes over to an eye on the rock. **L** goes round your own eye, the stern's and that.
- **T** passes the time. It stops when the dock is finished, or when the builder has no iron and
  nobody is fetching any.
- Finished, the dock digs by itself. Hold still beside it, and its gas and iron come over.
- The Workers screen has a card for the builder.

## Rules (`space_dock.hpp`, `dock_frame.hpp`)

- Builder: 40 kg of iron, 180 s, 60 W. Eight pieces of 30 kg, each 40 s over, 160 s of welding and
  40 s back. 280 kg of iron in all, about 14 loads of rock and 75 minutes with one hauler.
- Iron is spent when a piece is begun. What is begun is finished, whatever happens to the order.
- The computer holds the probe still while it is building, because it hands over the iron.
- The finished dock digs 0.2 kg of rock a second into its own stores: 400 kg of gas, 600 kg of iron.
- Beams are solid. The ring is 13 m wide, and the probe fits through it.

## Saving

`orbit_v1` has gained an optional `dock`. Older saves load unchanged. A save is refused when the
dock used more iron than was ever dug, when it dug more than it had time for, or when the ship
stands in a beam.

## Tests

- `space_dock_tests.cpp`: the builder, the pieces, the stores, and where the dock stands.
- `docking_native_smoke.cpp`: the whole dock with the hauler, saves half-way and forged saves.
- `test_whole_flight.gd`: built by the card's words, drawn piece by piece, and the eye on the rock.
- `test_guided_start.gd`: from the weld to the finished dock by the card's words alone.

## Known limits

- One dock, one plan, one place. The clamps do not hold the probe yet.
- The iron has no use beyond the dock. Making more drones there is the next step.
- The builder cannot be steered by hand, and its trips cost no gas.
