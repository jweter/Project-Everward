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
- **Footing:** the wreck stands on a narrow rock spine, so its centre stays between 0.25 m left and 0.80 m right of the drive line. A pulse stops at that edge; the next one that way is refused before it is paid for.
- **Square work:** the arm's authored routes need the probe on the drive line within 0.05°. The panel says so, and hops are refused until the probe is square and on the line.
- **Controls:** Power has Turn left, Turn right and Square up. In the optical view W/S (or up/down) drive and A/D (or left/right) turn. The view shows the heading and says why an order was refused.
- **José:** from any reachable heading or offset, José turns toward the stop, drives there and squares up.

Evidence: `GROUND_TURN_NATIVE_PASS` in `specimen_native_smoke.cpp`, José checks in `jose_ground_checks.gd`, and `verify_turning` in `test_integrated_progression.gd`.

Not included: driving out across the open basin. That needs terrain contact the simulation does not have yet.
