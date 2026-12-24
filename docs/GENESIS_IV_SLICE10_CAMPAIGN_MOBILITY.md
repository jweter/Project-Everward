# Genesis IV, Slice 10 — Integrated mobility and resource exploration

Extends the single native opening history beyond the collector, metrology and battery to an independently qualified ground drive and one additional physical survey intake. Two fixed authored sources are registered once at world initialization: a 0.25 kg drive conductor precursor and a 0.12 kg survey sample, for eleven sources and 2.18 kg authored feedstock in total. The existing native metallurgy, QC and drive qualification/installation stages are exercised using Research controls. The installed force proxy is 139 N. Power controls stow the arms and initiate a 400 J prepaid trial, with native displacement 0.17793833404884 m. Camera translation follows the native state.

Recovery now associates each authored intake pose with a local station at native X=0 or X=0.178 m. A stopped probe must be within 0.025 m in X and 0.005 m in Y/Z of the station to initiate that route. Existing native collision-aware approach, alignment, grasp, delivery and inventory checks remain authoritative; no resource is spawned on drive installation or movement. The optical feed gates source information. Before moving, the survey request is refused without changing native state. After moving, the existing source can be physically collected and banked. The acquired source cannot be recovered twice; all installed prior components persist and the translated save roundtrips exactly. The survey position is an authored local waystation, not procedural terrain or a general inverse-kinematics navigation system.

Local INTEGRATED_PROGRESSION_PASS 346 checks, final reserve 76070.4143116163 J, tick 31921105076 (~532 simulated minutes). Two earlier survey positions failed native approach/collision checks and were replaced by the tested 80-degree port pose. No injected material, modified checkpoint or free energy. Existing native extension from merged #561; no ABI or energy model changes. Actual terrain traction, mounted drive geometry, broad exploration, procedural deposits, flight and two-hour human pacing/render acceptance remain open. The new regression extends the existing integrated parity test. Stacked on #564: require predecessors merged, retarget to main and green fresh CI/review before merge.

## Turning on the spot (December 24, 2026)

Owner request: the probe needs to turn, not only move forward and back.

- **Turn pulse:** `start_ground_turn(±1)` uses the installed ground drive with the same blockers and prepaid 400 J as a drive pulse. It turns at most 15° or for 6 s, whichever comes first. Angular acceleration comes from the drive's rated force on a 0.8 m arm against the inertia of the remaining 2.2 m fragment at its current mass, capped at 5°/s. Every accepted drive (125–200 N) reaches the 15° limit within the 6 s.
- **Aimed turn:** `start_ground_turn_to(heading)` turns the short way and stops exactly on the heading.
- **Heading:** 0° is the drive line (+X); positive is right (+Y). It is the native yaw, already part of the save. Drive pulses now follow the heading.
- **Contact:** a turn stops before the hull swings into a registered body.
- **Footing:** the wreck stands on a narrow rock spine, so its centre stays between 0.25 m left and 0.80 m right of the drive line, except down the ramp (below). A pulse stops at that edge; the next one that way is refused before it is paid for.
- **Square work:** the arm's authored routes need the probe on the drive line within 0.05°. The panel says so, and hops are refused until the probe is square and on the line.
- **Controls:** Power has Turn left, Turn right and Square up. In the optical view, hold W/S (or up/down) to drive and A/D (or left/right) to turn. The view shows the heading and says why an order was refused.
- **José:** from any reachable heading or offset, José turns toward the stop, drives there and squares up.

Evidence: `GROUND_TURN_NATIVE_PASS` in `specimen_native_smoke.cpp`, José checks in `jose_ground_checks.gd`, and `verify_turning` in `test_integrated_progression.gd`.

## The ramp and the basin floor (December 24, 2026)

Owner decision: the whole wreck drives down to the floor.

- **Ground:** `ground_level(x, y)` in `everward_sim_core.hpp` gives the wreck's height wherever it has footing: the spine crest at z 0, one ramp down the right flank (centre within 1.2 m of X=0, from Y=0.80 to 11.2 m, at most 29% grade), and a level floor at z -2.75 between X=-10 and 16 m, out to Y=18 m. Every drive step follows it. A step onto anything else is refused with a reason. `crash_ground.gd` draws the same ground.
- **Hold to drive:** `set_ground_drive(throttle, steer)` runs for half a second unless repeated, so letting go, opening the computer or a stalled screen stops the probe. The limit is 0.15 m/s on the crest and 0.5 m/s beyond it, with weight and rolling drag on the ramp. Driving and steering use energy as the probe moves (drive force times distance at 50% efficiency) and stop at the last 400 J. The Power buttons keep their prepaid 400 J pulses.
- **Hull:** turns and any drive off the line sweep the 2.2 m fragment that is left. Driving square along the line still sweeps the original hull envelope, so its authored contacts are unchanged.
- **On screen:** the hull and first eye lean with the ramp. Off the spine, the view shows the distance and direction to the ramp.
- **Limits:** the arms stay stowed on the ramp, and José cannot take over below the crest. The arm side of the spine is not reachable.

### Outcrop E: arm work wherever the wreck parks (December 24, 2026)

- **The rock:** `crash-outcrop-e`, 40 kg, radius 0.35 m, at native (8.0, 11.0, -3.80). Its gas is unknown until the first bake; the fixture measures 10.6 %, twice outcrop A.
- **The arm:** the floor has no authored arm poses. `get_tool_work_pose(arm, body)` searches a fixed 5° joint grid from the wreck's real position and heading for a pose whose tool tip is 5 to 90 mm from the rock, clear of every body and of the ground. Once the arm is out it also needs a collision-free path. The search is deterministic, and the smoke run times it at about 10 ms.
- **Where to park:** outcrop E 2 to 4 m ahead and 1 to 2 m to the hull's left. The optical view gives distance and direction, then IN ARM REACH.
- **What works there:** drilling, baking and saving. There is no cut route; test portions are made at the research station from cached rock.
- **Baking:** a full 0.25 kg batch of rock this rich needs about 152 kJ with loads, more than the 120 kJ battery. Rock whose full batch takes over 65 kJ of heat is baked in 0.125 kg batches. Outcrops A and D are unchanged, so older saves still load.
- **Evidence:** `FLOOR_ARM_NATIVE_PASS` in `specimen_native_smoke.cpp` (six parking places, refusals, save), `floor_checks` in `test_outcrop_mining.gd` (drill and assay bake through the panel) and `verify_ramp` in `test_integrated_progression.gd` (drive there and home). Not human-playtested.

Evidence: `RAMP_NATIVE_PASS` in `specimen_native_smoke.cpp` and `verify_ramp` in `test_integrated_progression.gd`.
