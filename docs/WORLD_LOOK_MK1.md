# World Look Mk I

What the crash world looks like and where each part is drawn. Presentation only: nothing here changes the simulation, collision, saves or what an instrument reports.

## The picture in one line

The crash site lies on a small moon of a ringed gas giant: warm layered cliffs and dark gravel under a near-black sky, lit from the side.

| Part | File | Rule |
| --- | --- | --- |
| Sky, giant and rings | `opening_sky.gd` | The giant hangs still. Its lit side follows the sun. |
| Sun, haze, exposure, presets | `visual_quality.gd` | `HAZE` is the one horizon colour. `NOON_AZIMUTH` keeps the sun to the side. |
| Ground | `ground_material.gd`, `crash_ground.gd`, `grit.gd` | Coloured beds run through cliffs. `feathered()` fades a mound into the ground. |
| Rocks | `rock_material.gd`, `surfaces.gd` | Dust gathers at the foot of a stone. |
| Machines | `site_kit.gd`, `site_bodies.gd` | One mesh and one palette material per main body, so one draw each. Moving parts keep their node names. |
| Air | `moving_air.gd` | Motes, a far dust whirl, dust behind workers. Never between the player and work. |
| Coarse eyes | `optical_feed.gd` | The picture is rebuilt smoothly from its own pixels. The first eye also shows its damage. |
| Launch | `departure_view.gd` | A pale line of dust along the edge of the world. |

The good view is still earned: the first eye stays 160 x 90 and grey.

## Keeping it quick

- `steady_frames.gd` lowers only the resolution of the 3D picture when frames come slowly, and raises it again after.
- Stones far off are the same stones with fewer faces (`far_scatter`, grit rings).
- `last_answers.hpp` remembers the last answers of the hop range and the launch plan. The screens asked for both every frame. The answers are bit for bit the same.
- In a late game (`new-before-launch`), one frame's script work went from 19.2 ms to 4.4 ms on the build machine. Main at 896cb01 took 6.2 ms.

## Traps

- In a shader, never multiply `TIME` by something that varies over the surface when it moves a texture: the pattern winds itself into wires.
- `MultiMesh.duplicate()` fails without a display. Fill the copy yourself.
- Loose stones need `crash_ground.clear_lane()`; see `docs/FURNACE_TENDER_MK1.md`.

## Not checked

Frame rate and look on a real graphics card. Every picture was made with software rendering.
