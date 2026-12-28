# Miner integral tooling Mk I

Owner correction, 2026-12-27 (#770): constructing a machine must not confiscate the probe's fitted drill.
Both miner recipes now include an independent basic cutting head. The existing 4 kg mixed cache-rock
build budget is allocated 3.9 kg to the rest of the machine and 0.1 kg to its cutter; 6000 J and
120 s remain unchanged. This is the existing abstract station manufacturing recipe, not a claim
that untested rock has a measured hardness grade. A higher-performance hard-face still requires
measured hard material and a separate fabrication job. No hidden sample knowledge is granted.

Each new cutter has the persistent ID `bot-bit:<worker body ID>`, and the native save validator
requires the exact matching identity and 100 g allocation. Legacy transferred specimen bits keep
their original proof and mass rules; an older save with no probe bit is not granted free hardware.
Older releases cannot load a new integrated-bit save. The probe can grind an independent bit using
the original method. No node regeneration or resource identity changes.

Unfaced docked idle miners are eligible for the existing hard-facing recipe first; then the probe bit
can be hard-faced. No change to the basic cutting rate or energy. Interruptions before completion
leave cache and probe tooling unchanged.

The Workers screen calls the existing remote drive capability Remote control and displays its live
blocker. It does not add antenna hardware or change simulation authority. Antenna and remaining
fleet link work is tracked in #772; broader dependency-aware guide in #771; persistent material
recognition in #769.
