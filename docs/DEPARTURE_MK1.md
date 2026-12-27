# Departure Mk I (design note)

Status: **built (slices 1 to 5).** Not yet tried by a person or on a real graphics card.

The canonical opening ends when the player "has restored the probe completely
enough to leave under its own power" ([Starter awakening](STARTER_AWAKENING_AND_SELF_REPAIR.md#departure-readiness)).
After the fan array the NEXT card says that the basin is the player's, and there
is no goal left. This is that goal, and the reason to build industry (roadmap
Phase 4): a launch takes far more gas than one furnace can make.

All numbers are a versioned gameplay balance proposal (v1).

## What a launch takes

- The world: 0.12 m/s² at the crash site, as measured by the drop test. Radius
  90 km (new, v1). That makes orbital speed 104 m/s and a mean density of about
  4800 kg/m³, a dense, metal-rich body.
- The ascent: climb 60 m to clear the basin rim, then fly level, tilting the
  thruster so that it just carries the weight that speed does not carry yet.
- The gas has to be lifted too. A 1500 kg wreck with the gas on board needs about
  240 to 350 kg of it on one thruster, and the weakest cannot lift their own gas.
  So a launch flies on two nozzles, the installed thruster and one cast to match:
  232 to 316 kg for every thruster the game can make.
- For comparison: a hop over the rift takes under 4 kg.

## Why it needs industry

- The basin's crags hold 40 kg of rock each, a few kilograms of gas. Launch gas
  needs one large body of ice.
- One 4 m² dish averages 600 W over a light cycle. Baking 300 kg of gas out of
  ice takes roughly 850 MJ: about 16 days.
- The wreck holds 594 kg of metal that the furnace can melt. Wheels, bottle and
  fan use 36 kg, the launch parts about 53 kg.

## Player view

1. Once the probe has flown for the first time, the NEXT card sets the goal:
   leave this world ([Two hours to orbit](TWO_HOURS_TO_ORBIT.md)). A survey (**B**) finds the **ice seam**, which a
   monochrome eye takes for a swell of sand. It holds 900 kg, 55% of it ice.
2. **Mirrors.** The furnace casts rows of 4, 8, 16, 32 and 36 m² from the wreck's
   metal. They stand round the hearth, follow the sun and light it. More light
   bakes and melts faster, and it melts a larger charge at once (up to 54 kg).
3. **Tender sled** (4 kg of metal). The tender hauls 9 kg a trip instead of 3,
   and the arm cuts wreckage 12 kg at a time instead of 6. The card casts it after
   two rows of mirrors: with a single dish it would take six minutes to melt.
4. **Launch nozzle** (8 kg), which doubles the thrust, and **launch tank** (12 kg,
   400 kg of gas), which stands at the furnace.
5. The tender works the seam until there is gas enough. The player takes it on
   board, waits for light, and presses **Space**. This is the longest wait, so
   time-lapse runs at 150x for it instead of 60x: about six minutes.

The buttons for these parts appear in Recovery when the seam has been found, and
not before. The same screen has a line with what the launch still lacks.

## The flight

- It takes 200 to 300 s of burn, shown in about a minute and a half: the first
  seconds and the last in real time, the long middle faster.
- The eye tips down over the mirrors, then keeps the horizon in the picture. The
  basin's rim falls away, the plain beyond it shows its curve, and the sky goes black.
- A launch is only offered between mid-morning and early afternoon. The drawn sun is
  slowed in flight, so there is light all the way up.
- It is one way and never part of a save. The game writes "Just before the
  launch" by itself, and the last card loads it. **B** brings that card up.
- In orbit the player takes the controls: [Free Flight Mk I](FREE_FLIGHT_MK1.md).
  A launch carries 40 kg of gas for that on top of the burn.
- `departure_view.gd` draws it from the native state (`departure_state_v1`). The
  picture never feeds back into the simulation.

## Time budget (v1, estimated at 60x time-lapse)

- Mirror rows of 4, 8, 16, 32 and 36 m², cast at 0.3 kg of metal per m²: 29 kg
  of metal, under 3 minutes of melting. It used to be 1.5 kg per m² and 14 minutes.
- With 100 m², baking 300 kg of gas out of the seam (0.55 water) takes about
  15 minutes.
- The tender's 3 kg tray would need about 180 trips, one per light cycle: 30
  minutes, longer than the bake. A cast sled (4 kg of metal) brings 9 kg a trip, one full hearth.
- Total at 60x: about 17 minutes, against the 40 minute target. With the haul at 150x it is shorter still.

## Limits and open points

- A furnace built beyond the rift cannot reach the seam. There is foil for one.
- On the way up the Solar reading follows the simulation's own clock, not the slowed sun.

## Tests

`ascent_tests.cpp`, `mirror_field_tests.cpp`, `specimen_native_smoke.cpp`,
`test_mirror_field.gd`, `test_launch_gear.gd`, `test_departure_view.gd` and, from a
new game to orbit and back, `test_guided_start.gd`.
