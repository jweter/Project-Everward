# CIV: other peoples

Lane for species, civilizations and what they left behind. It holds section 9 to 12 of the handoff
the owner passed on, on January 1, 2027. The look and the full descriptions are in
[Beyond Prime and alien civilizations](../BEYOND_PRIME_AND_ALIEN_CIVILIZATIONS.md). This page says in
which order they are built and on which existing system each step stands.

[Roadmap](../ROADMAP.md) phase 17 places civilizations after the machine game works. What is built
ahead of it is small and optional, and stands on finished systems. Present fixes and gates go first.

## Rules

- **Nobody is the evil side.** Each people has scientists, workers, diplomats and factions. The
  Ravager is a Veyrith fighting form or faction, and not the whole people.
- **No forced side and no war story in a fixed order.** Looking, helping, trading, staying out of it
  and fighting are all allowed. Fighting is never needed to go on.
- **Seen and guessed are kept apart**, and accounts may contradict each other.
- **Form follows life.** Body, home world, way of speaking, buildings and ships of a people follow
  from one record. A people is never a human shape with another skin.
- **Light is still the limit** in the home universe, for their messages and ships too.

## Steps

| Step | What the player gets | Stands on | State |
|---|---|---|---|
| 1 | [Two old wrecks](../OLD_WRECKS_MK1.md), seven finds, two records that disagree | voyages, free flight | built |
| 2 | Something learned becomes something made: [a ring that holds the engine's jet without touching it](../FLOATING_RING_MK1.md). Needs power, gets hot, lets go. A skin that heals, from the other ship, comes later | the main engine; later ship parts (SHP) | built |
| 3 | [Lost colonies on generated worlds](../LOST_COLONIES_MK1.md): a house of each people, more accounts of the same events | generated worlds | built |
| 4 | [Other peoples](../OTHER_PEOPLES_MK1.md), one made from the seed of every other star: their own body, speech, way of counting and ruins | step 3, [other stars](../OTHER_STARS_MK1.md) | in review |
| 5 | A living ship: a first meeting by signals, then a small shared vocabulary | the signals of step 1, the talking step of [Living World Mk II](../LIVING_WORLD_MK2.md) | proposed |
| 6 | Veyra and Aetheris, as worlds to visit, with more than one landscape each | generated worlds, steps 3 and 5 | proposed |
| 7 | Factions, trust, trade, alliances, and optional fighting | step 5, phase 18 | proposed |

**Where a ruin lies.** The worlds work gives each world a lasting address
(`worlds:v1/seed:…/home/world:n`) and each landing place a seed of its own. Step 3 takes both from
there and keeps no second list of places. A home world is a world of its own, beside the generated
ones. Ruins never stand where the worlds work has placed something already, and `lost_colonies.hpp` checks it.

**From record to generator.** `civilizations.hpp` has the record of the two peoples of the story.
Step 4 makes a smaller one, `Kin`, from a seed: first the surroundings, then a body that can live
there, then how it speaks and counts, then how it builds. It has no name, factions or ships yet; a
later step grows it towards the full record once one of them can be met alive. Saves hold what the
player did and not the people, which the seed gives back the same each time.

## The whole handoff, and where each part lives

| Section | Owner of the work |
|---|---|
| 2 Philosophy, 14 order of work | [Vision](../VISION.md), [Roadmap](../ROADMAP.md), [expansion index](README.md) |
| 3 Prime, 4 families, 5 sizes and titans | SHP: [ship evolution plan](../SHIP_EVOLUTION_PLAN.md), [heavy ship](../SHIPYARD_MK1.md) |
| 6 Star harvesting (Solaris) | STA and GAL: [control center](../CONTROL_CENTER_MK1.md) and the station after it |
| 7 Generated universe | SCI and GAL: [galactic expansion](GALACTIC_EXPANSION.md) |
| 8 Growing and restoring life | LIF: [owner plan, section 4](OWNER_PLAN_2027-01-01.md#4-order-of-work) |
| 9 to 12 Peoples and their conflict | CIV: this page |
| 13 Art | [concept art index](../concept_art/2027-01-01/README.md); game models are made in code, piece by piece |
| 15 Ways of working | [AGENTS.md](../../AGENTS.md), [gates](../PRODUCTION_QUALITY_GATES.md) |

Gaps found while fitting it in, which no lane had: how recovered technology becomes a part of the
ship (step 2), and what happens to a generated people between two visits. The second is undecided.

The handoff asks to read "GitHub issue #810". In this repository that number is the control center
pull request, so nothing was taken from it as an instruction.

## For the owner to decide

1. Where the war came from. Until then every account in the game stays a claim.
2. How the Veyrith have children.
3. Whether the names Veyrith, Veyra, Aethren, Aetheris and Lumen Ark stay.
