# Sun Collectors Mk I (design note)

Status: **built.** Not yet tried by a person or on a real graphics card.

The owner's far goal is to build round a whole star and live on its light ("Solaris",
docs/BEYOND_PRIME_AND_ALIEN_CIVILIZATIONS.md). This is the near end of that road: the first mirrors,
beside the dock. It serves STA-02 in docs/expansion/ORBITAL_STATION.md. All numbers are a versioned
gameplay balance proposal (v1).

## Player view

- The **sun station** is a module for the station's boom (docs/STATION_MODULES_MK1.md), made and
  brought to its place like the others.
- On its card in the control center (**K**), one press has it make mirrors by itself. Each takes 80 kg
  of iron and ten minutes. The factory's list and the next level of the control center keep their iron.
- The player chooses where the light goes: **Digging**, **Building** or **Thinking**. Every mirror
  makes that work 3% faster, and the choice can change at any time.
- One sun station takes the light and the heat of 12 mirrors. More light needs another sun station,
  and that is a place no foundry, laboratory, hangar or observatory can have.
- The mirrors can be seen from the eye behind the dock (**L**): each is thirty metres wide, and a new one
  unfolds on its way out. The card says how much more the star gives off than they catch.

## The science, and where it is bent

- A mirror of 700 m² in 1361 W/m² catches 0.95 MW. 42% of it arrives as useful work, so 0.4 MW each.
- The share of the star is the mirrors' area over that of a sphere one astronomical unit in radius.
- The mirrors stand off to the side of the sun, where a flat mirror can turn its light to the dock.
- Bent: light has no visible beam where there is no dust, and the swarm does not pass through night.

## Rules

- `station.hpp` holds the numbers, `dock_works.hpp` the work (`collectors_step_v1`). Each sun station has
  its own spindle, so two make mirrors twice as fast.
- `station` in `works` gains a `sun` object when there is a sun station. Older saves load unchanged. A
  save is refused when it has more mirrors than its sun stations can take or had time to make, or when
  they took more iron than there has been.

## Tests

`station_tests.cpp` (rules), `station_check.hpp` in the docking smoke test (orders, saving, forged saves)
and `test_station.gd` (the card, the mirrors in the picture, the gain).

## Next slices (proposed)

1. A swarm with its own orbit round the sun, and a yard out there that makes mirrors from asteroids.
2. Milestones of the star's light: a millionth, a thousandth, a hundredth. New kinds of work open at each.
3. Waste heat, wear and mirrors that need looking after, once there are crews of bots to do it.
