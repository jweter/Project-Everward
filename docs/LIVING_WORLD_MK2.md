# Living World Mk II (design note)

Status: **built.** Not yet tried by a person or on a real graphics card.

The animals of the first living world ([Mk I](LIVING_WORLD_MK1.md)) notice the player, the player
learns something useful from them, and then goes among them in a body like theirs.

## The plan it belongs to

Agreed with the owner on December 26. Creatures are something the player builds a relationship with.
They are neither targets nor a resource.

1. **Watch them.** Mk I.
2. **They notice you.** This note.
3. **You learn from them.** This note, with the remote bodies as its reward.
4. **You affect them.** Later: mining, noise and landing sites disturb a world, the player can choose
   to protect it, and worlds recover over time.
5. **You talk.** Much later: a rare intelligent species answers a signal, and its language is worked
   out by experiment. It may become an ally, a rival or something stranger. The bodies are a way to
   meet it. The first traces of two such peoples are in [Old Wrecks Mk I](OLD_WRECKS_MK1.md).

Combat, if it comes, is against hostile machines or a rare hostile species. Wildlife never becomes
shooting practice.

## They notice you

The rover shows itself by light, sound, warmth and movement. Each kind answers in its own way.

| | What the player does | What it does |
|---|---|---|
| Drifter | stops in the dark with the lamp on (**L**) | comes down and hangs over the rover |
| Walking table | comes within ten metres | one stands up to the rover and stamps. Who stays is kicked |
| Ribbon | flashes the lamp two to six times at night | the whole school flashes back the same number, twice |
| Plume | opens the heater (**K**) beside a shut one in the cold | opens its lid in the middle of winter |
| Mirror crab | opens the heater in the dark | all of them come and sit in a ring round it |
| Knife kite | drives fast over open ground by day | falls on the rover. If it stops, the kite pulls up |
| Longback | hums (**U**) at the edge of the water | sings back |

A kick or a stoop costs the rover some of its play: it drives slower. It mends while it
stands still, four times as fast beside the lander, and it can never be stranded. The NEXT card says for each kind how to find out, and the edge of the picture
glows red before anything hits. Who does what the card says is not hit.

## You learn from them

Knowing how a kind looks, lives and answers gives an idea, which is built on the notes page (**N**).

| From | Idea | What it does |
|---|---|---|
| Drifter | Balloon (Mk I) | looks from 46 m up |
| Walking table | Sprung legs | half as fast again, steeper ground, half the harm |
| Ribbon | Night eye | sees by the moon |
| Plume | Soft feet | animals notice the rover from less than half as far |
| Mirror crab | Mirror skin, for the ship | a quarter more power from the stern fans |
| Knife kite | Folding sail, for the ship | a third less gas for each crossing |
| Longback | Long voice | the ship hears the rover from 600 m |

The two for the ship cost 40 kg of iron each. They stay useful everywhere else.

## Among them

The same knowledge lets the lander build a body in the animal's likeness (**X**). The player stays in
the ship and drives it by radio. There is one for every kind, large or small, on land, in the sea and
in the air, at its own size and with its own way of moving: walking, swimming, hovering, gliding.

- **Being accepted.** They call one to four times, with light or voice. The player calls back as often
  with **U**. Four right answers and they take the player for one of their own.
- **Manners.** Rushing about among them, a wrong number or silence raise doubt. Too much doubt and one
  of them challenges the body, which damages it.
- **A poor copy.** Without having seen what the cold does to the animal the body is less exact, and
  is doubted sooner.
- **Losing it** costs the machine. The player is back in the rover at once, and the lander can build
  another.
- **Accepted,** they travel with the player, that kind no longer minds the rover, and a note tells
  what can only be learned among them.

The ship has to be in orbit over the bay, because a signal takes time.

### Adding a species

All seven share `living_bodies.hpp`. A new animal needs one line in `world_ways_v1` (how it moves, how
fast, how near is near, what bad manners are, what a challenge costs), its shape in `living_beasts.gd`
and its words in `living_notes.gd`.

## The science it stands on

- Fireflies and ponyfish signal with light, and some fireflies answer a counted flash.
- Many large grazers face a threat and warn before they strike. Running sets off the chase in many
  hunters, and standing still can end it.
- Low notes carry farthest in water, which is how the great whales are heard across a sea.
- Structural colour comes from stacked thin layers, and the same layers make the best mirrors.
- Aerobraking on the upper air saves fuel, as probes at Mars have done.
- Robot animals that are accepted by real ones exist: fish, bees and cockroaches among them.
- Under water red light goes first, and from below the sky shows in a round window overhead.

## Honest simplifications

- The heater is the warmth of the rover's own source, and never runs out.
- A body is ready in half a minute, and weighs nothing in the books.
- The delay of the radio is short from orbit and is not simulated. It is why the ship has to stay.
- Calls are counts. That is a game, and not a claim about animal language.
- Crabs make way for the wheels, and what the rover meets at the side it slides past. Nothing alive
  can be run over.

## Saves

`world` gains an optional `met` with what they answered, ideas, wear and bodies. It is written only
once there is any of it, so older games load and save as before. Moods are not saved. Ideas or bodies
without the notes for them, iron nobody paid and bodies where they cannot be are refused.

## Checks

- `living_bodies_tests.cpp`: every reaction, both hits, ideas, all seven bodies, refused saves.
- `living_world_check.hpp` in the docking smoke test: in a whole game.
- `test_living_world.gd`: a year by what the card says, with all seven answers and no hit left over.
- `test_living_bodies.gd`: the workshop, hits, being accepted by each kind, and losing a body.

## Not built

- Steps 4 and 5 and combat, as above.
- Other worlds and other species.
- Frame rate on a real graphics card is unmeasured, and nobody has judged the made sounds by ear.
