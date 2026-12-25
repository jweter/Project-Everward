# Time-lapse Mk I

Waiting is part of living on sunlight: a furnace load takes most of an hour and the battery fills only by day. **T** lets the player watch that time go by.

- The probe idles. CPU and thermal loads are cut and the eye opens for one frame now and then: 3 W on average instead of 50 W.
- Time runs 60 times faster, reached over about a second. A ten-minute light cycle passes in ten seconds. While the tender hauls ice for the launch it is 150 times, so a cycle takes four.
- The simulation still runs each of its own fixed steps. Only the wait is shorter, so a result never depends on whether it was watched.
- Any key stops it and restores the circuits exactly as they were. That key does nothing else.
- It stops by itself when the furnace load is done, when the jar holds the gas the NEXT card is waiting for, when the battery reaches the recharge target, or at a 5 kJ reserve. A battery that starts within 5% of the target does not stop it.
- It needs the optics on, the probe still and no job running. The battery must hold 10 kJ.

## The sun

The sun crosses the sky once per native light cycle. It is highest at tick 0, where the opening was composed, and meets the horizon exactly when the native irradiance reaches zero. Direction and colour are presentation only; brightness, solar power and furnace heat still come from the native light.

The eye lengthens its exposure as the light goes, and after dark the picture turns grainy. Starlight gives the night just enough shape to drive by. High dust holds an afterglow for a while after the sun has set, and the night sky keeps a faint glow, so the range never loses its outline.

Evidence: `test_time_lapse.gd`. How it feels at 60 times on a real display has not been checked by a person.
