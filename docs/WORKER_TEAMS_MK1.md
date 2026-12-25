# Worker Teams Mk I (design note)

Status: **built.** Not yet tried by a person or on a real graphics card.

After [Worker Orders](WORKER_ORDERS_MK1.md), which are for one machine, a team shares one project
and stays on it. Owner's direction of Dec 24: "We can create teams of them and keep them working
on projects." It is the first piece of operational control in roadmap Phase 10.

All numbers are a versioned gameplay balance proposal (v1).

## The mining team (`worker_team.hpp`)

- Members are any mining bots. The project is a list: how much of each rock to hold in store.
- Parked and empty, a member takes the rock that is furthest short, as a share of what is asked.
  It goes where no teammate is, if there is such a rock.
- A rock that is used up is not the end of the work. The team moves on to the next one.
- When all is there they rest, and go out again once a whole load is missing.
- What one of them knows, all know. A route comes from a rock a bot was sent to, or was driven to
  by the player. A member goes straight or round one corner, past the docks of the others.
- While the team works, its list replaces the members' own keep orders. How much battery to leave
  the probe still counts. A bot that leaves the team stops, and has its own orders again.
- The team is saved with the game, and written only when there is something to keep.

## Nose to nose

Two bots on one path used to wait for each other for ever. Now the one later in the alphabet
backs up the way it came until the other is past, and then goes on. This only starts when each
blocks the other's next step, so ordinary waiting is as before.

## Tests

- `worker_team_tests.cpp`: which rock is next, and what a valid team is.
- `check_mining_team` in the native smoke: two miners fill a list side by side, a used-up rock,
  two bots nose to nose, saved and loaded.
- `test_worker_team.gd`: the card on the Workers screen, from a saved game (`team_save.json`).

## Known limits

- One team, of at most two mining bots, because that is how many can be built.
- The survey bot and the furnace tender cannot join. The tender does not move on by itself.
- The NEXT card does not suggest a team yet.
