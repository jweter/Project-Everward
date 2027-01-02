# Shipyard Mk I (design note)

The first of the large ships the owner asked for on January 1, 2027, built from two reference pictures: a heavy industrial ship and the builder bot that makes it. It grows out of the [factory](FACTORY_MK1.md) and the [dock works](DOCK_WORKS_MK1.md), and is the first step toward ships put together from separate parts ([ship evolution plan](SHIP_EVOLUTION_PLAN.md)).

Not yet tried by a person. All numbers are a versioned gameplay balance proposal (v1). The owner's pictures are not in this repository.

## Player view
- Once the factory hall stands, **Y** opens the shipyard behind the dock. The Workers screen has a button for it, and the card mentions it.
- First comes the builder bot: four wheels on a rail, two arms, five tools. Then the ship, in eight parts, one order at a time. The chosen part hangs in the yard as a drawing in light until the bot has set it in.
- Each part works for the dock from the day it is on. Nothing waits for the whole ship.
- With the engine the ship is whole, and its first burn is shown at once.
- **X** goes round the whole yard, the bot, and the view from the ship's own bridge. **L** includes the yard's eye. **T** passes the time until the work in hand is done. The ship can be given a name.

## Rules (`shipyard.hpp`)

| Part | Iron | Heavy metal | Work | Needs | Gives |
|---|---|---|---|---|---|
| Builder bot | 260 kg | 36 kg | 30 min | factory hall | builds the rest |
| Spine | 500 kg | 36 kg | 90 min | builder bot | carries the rest |
| Cargo containers | 450 kg | none | 60 min | spine | room for 600 kg of iron and 400 kg of gas |
| Port drill arm | 400 kg | 72 kg | 2 h | spine | 0.5 kg of rock a second |
| Starboard drill arm | 400 kg | 72 kg | 2 h | spine | 0.5 kg of rock a second |
| Radiators | 300 kg | 48 kg | 60 min | spine | lets what runs hot be built |
| Refinery | 450 kg | 84 kg | 2 h | radiators | iron from 12% of all rock dug |
| Bridge | 300 kg | 60 kg | 90 min | spine | a view from the ship itself |
| Engine | 600 kg | 180 kg | 3 h | radiators | the ship is whole |

- In all 3660 kg of iron and 588 kg of heavy metal. Automatic play with a good fleet had the whole ship 18.4 game hours after the first order. No person has timed it.
- One order at a time. It waits for its metal and begins by itself. It can be called off until then; what is paid for is finished.
- The next probe in the ring comes first when both want iron.

## Saving
`works` in `orbit_v1` has gained an optional `yard`. Older saves load unchanged.

The ship is stored as a family, a name, and a list of parts, each with its slot and its design. Today there is one family (`extractor`, a working name) and design 1 of every part. Another design for a slot, or another family, adds values and does not change the layout.

A save is refused when a part hangs on nothing, when the yard used more metal than was ever fetched, or when it was built faster than it can be.

## Tests
- `shipyard_tests.cpp`: costs, order, waiting, forged states, and that the ship touches neither the dock nor the ground.
- `yard_check.hpp`, in `docking_native_smoke.cpp`: the same on a real game, saved half way, in one step and in many.
- `test_shipyard.gd`: the desk, the bot, the time-lapse, the views, and the whole ship's first burn, from two saves made by automatic play.

## Known limits
- The ship stays in the yard. It cannot be flown or moved into yet.
- One heavy ship, one design for each part.
- Look and speed were checked with software rendering only, never on a real graphics card.

## What comes next
1. A ship design tool, asked for by the owner on January 1, 2027: choose and join parts, see what they make of the ship, name it, save it as a blueprint, have the builder bot build it, and fly it. See "A ship design tool" in the [ship evolution plan](SHIP_EVOLUTION_PLAN.md). The [drawing board](SHIP_DESIGN_MK1.md) has all of this but work for the ships to do.
2. Proposals after that: dig an asteroid by hand with the ship's arms, give the builder bot other jobs, and the long ship of the owner's third picture as a second drawing.
