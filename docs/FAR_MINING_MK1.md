# Far Mining Mk I (design note)

Status: **built.** Not yet tried by a person or on a real graphics card.

Owner's direction of Dec 26: "we should have the bots have a greater range, so they can mine from
everything not just the one node they were built next to."

All numbers are a versioned gameplay balance proposal (v1).

## What held them back

- Driving cost 120 J a metre from a 12 kJ battery. With wide trays that is good for about 25 m each
  way, and the basin's rocks are 27 to 54 m away by the road around the spine.
- A bot only knew the stops beside the crash site, and what it had been driven to by hand.

## Track rollers (fabricator, 1.5 kg of proven-hard rock, 3000 J, 90 s)

- Rollers of hard rock take the drag out of the tracks. The motor still draws 6 W, but the bot goes
  0.15 m/s instead of 0.05, so a metre costs 40 J. The battery is the same.
- They can be seen: four pale stone wheels stand proud of each track, and turn as it drives.
- Without the upgrade every bot behaves to the tick as before.

## Finding the way

- A miner with rollers finds its own way: one search over the level floor from its cache stop,
  0.4 m apart, around everything that stands there, the probe and the other bots' docks. The
  corners are then pulled straight. The result is an ordinary worker route.
- It must have enough in its battery for the way there, a full tray and the way home.
- If the probe has parked in the way since, the bot looks for another road before it sets out.
  When there is none it waits at its dock and says so.
- Beyond the rift is out of reach: tracks cannot cross. Ice is left to the probe and the tender.
- Only rocks the player knows of are on offer.

## Giving the order

- **Map**: choose a rock, press **Send the mining bot**. The one with nothing to do goes first.
  The Map also says who works there, how far it is and how long the drive takes, and draws the
  road of every bot at work (`get_bot(id)["road"]`).
- **Workers**: "Digs at" on each miner's card.
- The mining team's list and the laboratory's "Fetch and test everything" use the same rocks.
- Sent elsewhere while it is out, a bot brings home what it carries, and then goes. That order
  (`next_rock`) is in the save, written only while it waits.

## Tests

`test_far_mining.gd`: the rollers made at the fabricator, a load from each of the seven rocks on
this side, the Map, the Workers card, an order given mid-trip and saved, the team and the laboratory.

## Known limits

- The NEXT card does not yet send a bot for basin rock that a project needs.
- Bots do not cross the rift.
