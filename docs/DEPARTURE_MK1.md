# Departure Mk I (design note)

Status: **design, with the ascent physics (slice 1) built and unit-tested. Not playable yet.**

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
  240 to 350 kg of it, depending on the thruster the player made. The weakest
  ones cannot lift their own tank, and a second thruster fixes that.
- For comparison: a hop over the rift takes under 4 kg.

## Why it needs industry

- The basin's crags hold 40 kg of rock each, a few kilograms of gas. Launch gas
  needs one large body of ice.
- One 4 m² dish averages 600 W over a light cycle. Baking 300 kg of gas out of
  ice takes roughly 850 MJ: about 16 days.
- The wreck holds 594 kg of metal that the furnace can melt. Wheels, bottle and
  fan use 36 kg.

## Slices

1. **Ascent physics** (`ascent.hpp`): gas, burn time and speed for a launch, from
   measured thrust, gas flow, mass and gravity. *Built.*
2. **The ice seam:** a large deposit in the basin that the survey can find once
   the eye sees in colour, and a tender that can work it.
3. **The mirror field:** cast mirrors from the wreck's metal. Each adds a dish to
   the furnace, so every mirror makes the next one sooner.
4. **The launch tank:** cast from the burst tank. Gas for a launch does not fit in
   the tender's bottle.
5. **Readiness and launch:** the departure checklist on Hardware, the NEXT card
   through all of it, and the flight itself, seen through the probe's own eye.

A slice reaches players only when the card can lead through it. The launch goal
is not announced before it can be reached.

## Open points

- Total waiting time at full time-lapse. The target is under 40 minutes for the
  whole chapter, most of it with something else to do. Slice 3 sets it.
- What the player finds in orbit (roadmap Phase 3).
