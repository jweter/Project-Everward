# Genesis IV • Opening power and interface feedback

This increment covers part of [A0](https://github.com/jweter/Project-Everward/issues/355) and the [audio production roadmap](FL_STUDIO_AUDIO_ROADMAP.md).

## In the opening scene

- Read the charge strip above the computer tabs. The white marker is the reserve target set in Recovery. The time to empty assumes the current net draw continues. Sunlight and circuit changes can alter it.
- At 10% or below, Fix_It directs an awake probe to Power before suggesting camera or specimen work. Review active work before hibernating. A hibernating probe still needs the player to choose a recharge and restart the CPU.
- Use **M** or the header button to opt into short interface tones. Power has separate volume choices for confirmations and reserve alerts. Both can be muted. Essential messages stay visible on the HUD and in the terminal.
- Preferences use `user://genesis_interface_v1.json`, separate from the opening save. Invalid settings fall back to silence. An unsuccessful write is marked in the terminal.

## Engineering and verification

The GDExtension samples EV-0001 at the native tick. A physical intake requires an increased native receipt count. The recovery controller supplies its refusal state and the player's target. The A0 gate, mix and Gen-1 policy select at most one event per observation, prioritizing reserve warnings. Equal identities in the same tick are suppressed. Alerts and recharge receipts work without a camera. Optical loss stops optical feedback. Pause and scene restoration stop playback. Loading a campaign establishes a baseline without replaying past events.

The seven short, original 48 kHz mono PCM cues are synthesized in memory. No environmental sound, score, purchased samples, audio sensor or game-state changes are included. These two mix channels use the native delivery gain on a single Godot player. The identity and seed reproduce pitch variation. All signals are provisional until listening and mix review.

Run the CMake target `everward_opening_feedback_tests` and the built Godot project with `--headless --path tools/godot/world-spike --script res://earned_eye/test_opening_feedback.gd`. The regression uses a temporary preference file, real solar cycle, checkpoint restoration, both screen sizes and generated PCM data. Also run player experience, integrated progression and research regressions. Automated dispatch and PCM checks cannot establish auditory comfort, mix latency, visual appeal or readiness for release.
