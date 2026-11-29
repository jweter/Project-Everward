# Probe origin canon

Owner, 2026-11-29. This is canon, not flavour. It constrains what the Generation-1 probe may look like,
what it may already do, and what every upgrade has to feel like.

## What the probe is

It is a **base unit pieced together from odds and ends that should not have worked.**

- It was a **failure at launch**.
- It **crashed on a random planet or moon** and was **forgotten about**.
- **Solar power and the Fix_It program are the only reasons it survived.** Neither is decoration: solar is
  the energy that kept it alive with nobody coming, and Fix_It is the thing that made a broken machine
  work at all.
- **The mining arms and sensors it has now exist because of that survival**, not because anyone shipped it
  that way.

## What that forbids

**The Gen-1 probe must never read as a finished, well-funded spacecraft.** It is a wreck that talked
itself back into service. Anything that makes it look factory-built is wrong, however handsome.

**Every upgrade must go above and beyond the starting probe.** The baseline is deliberately poor so that
an upgrade is a visible, felt step up, not a percentage. A part that arrives looking the same as what it
replaced has failed, even if its numbers are better. This is why the first radiator is plumbing bonded to
the hull and the upgraded one is a dedicated unit: the tier should be legible at a glance.

## Where it goes

Mining material is the spine of the progression. The probe mines to:

1. build **its own reactor core**,
2. buy **its own upgrades**,
3. build **other probes that actually work** -- unlike itself,
4. build **worker bots**,
5. build **storage containers**.

Point 3 is the emotional centre of the thing and should be protected: the broken one that survived
builds the ones that were supposed to work.

## What this already implies for the code

- `solar_power.hpp` is not a side system. It is the reason the probe is alive, so power scarcity is the
  clock the opening runs on, and losing the arrays should be existential rather than inconvenient.
- `fix_it.hpp` is the other half of that, and the two should be legible as a pair.
- The upgrade ladder in `evolution.hpp` wants a rung for self-manufacture, which is a different kind of
  upgrade from "improve efficiency": it unlocks building rather than improving.
- Part naming should follow the tier. A Gen-1 improvisation is not a named, replaceable part; the
  engineered replacement is. See `probe_parts.gd`.

## Open question for the owner

The reference sheets (DSRP-01) draw a clean, uniform, JPL-style spacecraft: matched modules, consistent
plating, nothing improvised. The canon above describes a wreck assembled from mismatched salvage.

Both cannot be literally true of the same object, so one of these is the reading:

1. **The sheet is the AS-DESIGNED probe** -- the one that failed at launch -- and the in-game Gen-1 is
   that design, damaged, patched and incomplete. Upgrades progressively restore and then exceed the
   drawing.
2. **The sheet is the AS-IS probe**, and "odds and ends" describes its internals and history rather than
   its outward form.

Reading 1 gives the stronger game: the drawing becomes a target the player is working back up to, and
every upgrade visibly closes the gap before overtaking it. It also means the current reference assembly
is the *clean* version, and a separate battered pass is needed for what the player actually meets.

Not decided. Do not assume either reading in new work without the owner saying so.
