# Factory Mk I (design note)

The third piece of the industry the owner asked for on December 25, 2026, after the [recycler](RECYCLER_MK1.md) and the [laboratory](LABORATORY_MK1.md): "programmable", and the start of making fleets. It grows out of the [dock works](DOCK_WORKS_MK1.md) and [freight](FREIGHT_MK1.md).

Not yet tried by a person. All numbers are a versioned gameplay balance proposal (v1).

## Player view
- With the main engine mended, the Workers screen offers a factory hall under THE DOCK, and the card mentions it.
- The hall stands on the side of the ring. With it the dock makes everything in half the time, and there are berths for eight freighters instead of two.
- You write one list: how many diggers and survey probes to keep, and how many freighters to keep on the way to each place you have seen. Then you start it. The factory makes what is missing and sends each freighter where the list wants it.
- **T** passes the time until everything on the list is there.

## Rules (`dock_works.hpp`)
- The hall takes 300 kg of iron, 24 kg of heavy metal and 15 minutes. The heavy metal is one more freighter load.
- Order of work: diggers, survey probes, freighters, store rooms. One thing at a time, from the dock's own stores. While something is missing, the dock keeps back what it takes, also when the probe lies beside it.
- Most: three diggers, two survey probes, eight freighters in all, four store rooms.
- A store room takes 120 kg of iron and 10 minutes, or 5 in the hall. It holds as much again as the dock did at first, 400 kg of gas and 600 kg of iron. With one, the store holds the iron for a whole next probe.
- While the factory works, its list decides where the freighters go. One too many finishes its trip and rests. Rest the factory, and each freighter takes orders again.
- Started with an empty list, it takes over what is already there.
- The next probe comes first: while one grows in the ring, the factory leaves the iron to it, and says so.

## Saving
`works` in `orbit_v1` has gained an optional `factory`. Older saves load unchanged. A save is refused when the hall was built from metal nobody fetched, when the list names a place nobody has seen, or when there are more freighters than berths.

## Tests
- `dock_works_tests.cpp`: costs, the order of work, the list, forged states.
- `factory_check.hpp`, in `docking_native_smoke.cpp`: the same on a real game, saved half way, in one step and in many.
- `test_factory.gd`: from a finished chart to a fleet of four, through the Workers screen, with a save in the middle.

## Known limits
- With four store rooms the dock holds 3000 kg of iron and 2000 kg of gas. What a fleet brings beyond that is thrown away.
- It cannot be told to make other probes by itself: each of those is somebody (`FIRST_SUCCESSOR_MK1.md`).
