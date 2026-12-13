# FL Studio production companion — Everward

The owner approved this direction on 2026-12-09 Central. [Opening diagnostics and controls](GENESIS_IV_OPENING_FEEDBACK.md) landed in [#634](https://github.com/jweter/Project-Everward/pull/634). A local FL Studio session, plugin inventory and FLP render remain unverified. Supplement [Audio Direction](AUDIO_DIRECTION.md), [Generative Audio Production Plan](GENERATIVE_AUDIO_PRODUCTION_PLAN.md) and [A0 #355](https://github.com/jweter/Project-Everward/issues/355). Follow active Godot runtime and authoritative simulation; older Unreal-specific instructions are historical, not a mandate to switch engines. Cross-repo capability roadmap: https://github.com/jweter/project-orchestrator/blob/main/docs/FL_STUDIO_AUDIO_ROADMAP.md (proposed companion, pending PR review).

## Outcome
Produce original, reusable game audio and music using optional local FL Studio Producer Edition and deterministic source generators. The game and CI must run without FL Studio. Audio reflects earned perception; it does not determine gameplay outcomes.

## Work sequence
1. **EA-0, preflight (depends on Iron God AUDIO-0/1):** verify installed edition, plugins and render from a saved original fixture. Confirm provenance and redistribution rights. No installation/activation by agents.
2. **EA-1, A0 first:** Gen-1 near silence, no continuous music by default, no fake vacuum propulsion, safety/interface alerts with visual/text alternatives regardless of perception. Produce small original alert and diagnostics bank and integrate only through current authoritative event/seed/bus contract. Verify event dedup, mute/settings, save/load, pause, interrupted loops and absent capability.
3. **EA-2, A1 machinery:** render original relay, charge, motor, contact and manipulator sounds. Use real event/capability state; no unearned motors/propulsion, fake environmental sound or fabricated observations. Test one real opening-scene event through native Godot capture; inspect mix, fatigue and latency.
4. **EA-3, earned perception (A2):** map simulation telemetry and scientific observations to intentional sonification (frequency, amplitude, rhythm); captions/visuals remain independent. Gate by actual sensor and interpretation capability. Use deterministic generated fixtures to prove monotonic mapping, input ranges and missing-data behavior.
5. **EA-4, music (A3+):** propose an original four-note Fix_It motif and variations from sparse to richer electronic/orchestral arrangements, optional owner-recorded guitar. The First Awakening theme can be authored now but must not override Gen-1 silence; use only when canon permits (e.g. later earned composition, menu or trailer subject to owner review). Develop adaptive layers keyed to simulation and preserve musical continuity. Later A4/A5 lineage creativity is not an immediate requirement.

## Asset and acceptance rules
Use original MIDI/PCM source, optional saved FLP templates, WAV masters and Godot-compatible derivatives. Record exact source/render/plugin versions, hashes, author, rights, sample rate/channels/duration, clipping, silence and loop boundaries. Only publish redistributable assets; no proprietary plugin binaries, private recordings, unlicensed samples or commercial stems. Respect repository size/storage policy. Keep editable source locally when rights/dependencies restrict publication. CI validates deterministic fixtures and runtime event/capability gating without DAW. Actual native auditory review and capture are separate from passing unit tests; mark planned, implemented, merged, native-verified separately.

First slice: EA-1 design/fixture aligned to #355; do not close existing audio gates solely because a WAV exists. Keep owner settings, resource budgets, and existing A0–A5 order intact.

## Export and audition • 2026-12-13

Run the exporter from the repository root. Choose an unused output folder outside the checkout. Python 3.10+ and Godot 4.7.2 are sufficient.

```powershell
python tools/godot/audio/export_opening.py --godot "C:\IronGod\Everward\runtime\godot.windows.editor.x86_64.exe" --out "$HOME\EverwardAudio\FirstMix"
python tools/godot/audio/verify_kit.py "$HOME\EverwardAudio\FirstMix"
```

- **EA-1 source**. The exporter uses the same seven cue scores and the same Godot synthesis as the opening. Diagnostics includes short mono WAV masters before gameplay gain and pitch variation, plus 120 BPM MIDI for editing.
- **EA-4 study**. *Return Signal* opens on A, E, B, G. Across twelve bars, a second line, bass and short answering notes join the melody. Audition the reference mix or place the four stereo stems at bar one. For new instruments, import the four MIDI tracks at 80 BPM. The extra bar in the WAV files holds the releases.
- **Evidence**. The export measures format, duration, peak sample and boundaries and rejects a silent or clipped master. The manifest records hashes and tool versions. Verification parses MIDI back into notes, checks the mix package and exercises refusal to overwrite an existing directory. Generated files stay outside Git. No FL Studio installation, sample pack, license activation or DAW project is required by the exporter or the game.

The musical study is offline only. Keep First Awakening silent by default. The score needs listening review and an approved destination before any game integration. This work does not close EA-0, A0, EA-2 or EA-3.
