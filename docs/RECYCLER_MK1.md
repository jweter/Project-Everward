# Recycler Mk I

The first piece of the industry the owner asked for on December 25, 2026: a recycling center, an analyst laboratory and a factory, "all programmable", that "start small and grow into galactic proportions". The laboratory and the factory come next and take orders the same way: on the Workers screen, once, and then they work by themselves.

## What it is
Two hard-rock jaws beside the fabricator. It takes what the laboratory and the workshop leave behind and returns it to the cache as building rock.

| | |
|---|---|
| Built from | 2 kg of proven hard rock, 4000 J, 120 s at the fabricator |
| Energy | 40 W while it crushes, 10 kJ per kg, at least 400 J a lot |
| Gives back | 90% of the mass as reclaimed rock; the rest is dust |
| Leaves alone | the last 30% of the battery |

Crushing and sorting is what real mineral recycling starts with. 10 kJ/kg is a few times what industrial crushers use, which is fair for a small, hand-fed machine. The numbers are game balance.

## Orders
- **Take waste by itself.** Failed test cells, electrical parts that failed their check, refining residue, lens scrap and thruster scrap. All of these are spent for good.
- **Tick a lot.** Castings, fragments, sieved grains, coupons and part-used specimens can still be useful, so the player chooses each one.
- Whole specimens, installed parts, battery modules, gas and drilled rock are never offered.

It works while the probe stands within 8 m, because the waste is on board. It waits, and says why, when the battery is low, the cache is full, the laboratory is busy or the probe is away. A lot stays whole until its last joule is in, so an order can be taken back.

## Reclaimed rock
Nobody can prove which rock it was. It counts for the cache, the station, the bots and the fabricator, and it is spent first. It is no use for test portions, gas or upgrades, which need proven rock. The test reports of a recycled lot stay.

## Saves
`recycler_v1` holds the orders, the lot in the jaws and every lot taken, with its weight. On loading, each taken lot is put back on the shelf while the older mass checks run, and is then taken off again. So a save is refused if a lot never existed, weighed something else, was still usable (a cell that did not fail), or if there is more reclaimed rock than 90% of what went in. Older saves load unchanged.

## Tests
`test_recycler.gd` starts from `recycler_save.json`, made by the automatic player: it builds the recycler, gives orders through the panel, follows the mass, and saves and loads half way.

## Not in this version
- Taking apart retired bots and the wreck's machines, and getting conductors back from them.
- More than one lot at a time, and conveyors for the orbital dock's scrap.
