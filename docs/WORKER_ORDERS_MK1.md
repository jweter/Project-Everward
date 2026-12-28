# Worker Orders and Worker Drive Mk I (design note)

Status: **built.** Not yet tried by a person or on a real graphics card.

The mining bots, the survey bot and the furnace tender each did one fixed job. Now every worker
follows standing orders the player sets, and the player can take its controls. It is the first
step of the owner's direction of Dec 24: "We can switch control and setup the working
instructions for each drone and worker." Teams, flying drones, builders and defence come later
(roadmap Phase 4 and [Drone ecology](FIX_IT_UPGRADE_AND_DRONE_ECOLOGY.md)).

All numbers are a versioned gameplay balance proposal (v1).

## Orders (`worker_orders.hpp`)

| Order | Miners | Furnace tender |
| --- | --- | --- |
| Keep in store | kg of its rock in the cache | kg of gas in the jar |
| Once that is there | rest and top it up, or stop | the same |
| Leave in your battery | 20 to 80 kJ | it charges itself from the sun |

- Nothing set means the old behaviour, to the tick: work until the store is full.
- "Rest and top it up" fills to the amount, rests until a whole load is missing, then works again.
- The survey bot only has the battery order.
- Orders are saved, and written only when set: older saves load unchanged, and a save in which
  nobody was given orders looks as before.

## Taking the controls (`worker_drive.hpp`, `worker_view.gd`)

- **Q** in the optical view, or "Remote control" on the Workers screen (no need to approach the worker; availability and blockers are visible on the card). The picture then comes
  from the worker's own mast. It is no free camera: you see what that machine can see.
- **W S** drive (0.30 m/s), **A D** turn, **F** work the rock beside it from now on, **Q** next
  worker, **E** back to the probe.
- It lays a crumb every 0.40 m. Let go and it follows them back to its route by itself. It stops
  before its battery could no longer bring it home, and at anything solid.
- F pulls the crumbs straight where nothing stands between them, and that is its route from then
  on. A miner takes outcrops, the tender takes crags. The view says why a rock is refused.
- A long route costs battery: such a worker leaves with enough for the way there, the work and
  the way home.
- The probe must have its optics running. Being at the controls is not part
  of a save: a loaded worker finds its own way back.
- Distances on the rock marks count from the worker. The survey bot's work light and the survey
  beacon are turned down while the player is that close to them.

## Workers screen (`workers_panel.gd`)

One card for each machine that was built: what it does now, battery and load, its orders in one
sentence, start and stop, choice of rock, the three orders, and its controls. The buttons in
Recovery stay, because the NEXT card leads to them.

## Tests

- `worker_orders_tests.cpp`, `worker_drive_tests.cpp`: the rules by themselves.
- `worker_orders_check.hpp` in the native smoke: a miner and a tender with orders, both driven to
  a rock nobody told them about, let go on the way, saved and loaded.
- `test_worker_orders.gd`: the real scene, from a saved game (`workers_save.json`): the screen,
  the keys, a drive to outcrop D and its rock in the cache.

## Known limits

- The first two outcrops run dry. A miner then stands idle until it is driven to outcrop D or
  given another rock. Its card on the Workers screen says so,
  and the NEXT card offers to send it on.
- One order set per worker. Teams have a list of their own: [Worker Teams](WORKER_TEAMS_MK1.md).
- A worker cannot be driven over the rift or up to the ledge.
