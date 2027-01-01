# Sound and Music Mk I (design note)

Status: **built.** The sounds themselves were chosen by the owner by ear on 2026-12-25. How they
sit together in the game has not been heard by a person yet.

`tools/godot/audio/make_sounds.py` computes every sound here from nothing: no recordings, no
sample packs, no services. It writes `earned_eye/*.snd`, which are Ogg Vorbis files under a name
Godot does not try to import (as with `*.surf`), 3.3 MB in all. `sound_files.gd` reads them.

A fresh start stays silent. **M**, or the button at the top of the onboard computer, switches all
sound on and off, and the choice is remembered. Power has a level each for interface, alerts,
machine, music and fanfares. Only the fanfares for something built are heard on a fresh start,
until the player turns sound off ([Achievements](ACHIEVEMENTS_MK1.md)).

## Machines

The game reports what a machine does and the sound follows. Nothing here changes the simulation.
Motors come up to speed and run out instead of starting and stopping dead.

| Sound | Heard when |
| --- | --- |
| Arm, precise | an arm moves with nothing in its grip |
| Arm, worn and heavy | an arm moves with a specimen in its grip |
| Drill, through the hull | a drill pass bores into rock |
| Drill, close at the bit | a sample or a piece of wreck is sawn off at arm's length |
| Main engine | the launch, and later the mended engine at the stern |
| Steering jets | hops, steering in orbit, the flyer when you fly it |
| Alert, chime | the reserve is critical |
| Alert, buzzer | the battery is empty |

An arm that moves for less than 0.3 s ends without its brake, so small corrections do not clunk.

## Music (`music.gd`)

- **On the ground: none.** The near-silent opening in [Audio Direction](AUDIO_DIRECTION.md) stands.
- **The launch: Lift-off.** The piece breaks off after 42 seconds and leaves four bells. It is started
  so that this moment falls exactly on the engine's cutoff, whatever the burn takes. On a launch of
  the usual length, the first half minute belongs to the engine alone.
- **In orbit:** after 40 s of quiet, eight pieces in a new order each round: *Piano and glass*, *Strings and
  voices*, and since December 27 *Far*, *Orrery*, *Tide*, *Workshop*, *Cello* and *Lanterns*. Each is heard once
  before any comes again, with 45 to 110 s of silence between them. Finding the stern, or setting out on a
  voyage, brings the voices early.
- Going back to the basin fades it out. A game loaded in orbit starts quietly.

All pieces use or vary the *Return Signal* theme (A, E, B, G), as the chime does.

## Checks

`test_music.gd` covers when the music plays and how motors start and stop,
`machine_sounds_checks.gd` which sound belongs to which state, and `test_guided_start.gd` hears
engine and music on a real launch.

## Not built

Sounds for wheels, heater and fixture are still the first simple ones. Nothing is placed left or
right of the listener. No room is made for text warnings by turning music down.
