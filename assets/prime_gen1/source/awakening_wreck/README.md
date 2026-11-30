# Opening wreck dismantling candidates
Owner direction 2026-11-30: work backward from the first working probe, saving each stage. Minimum is one wing, one arm, CPU, with first-eye optics retained from existing canon.
Source: ../probe_reference_boxy.blend (byte-identical stage 00 is reproducible; not duplicated here).
01 through 05 remove existing components; 06 preserves 05 and adds a provisional Blender procedural damage material. These are editable art candidates, not production models or verified capabilities. The retained box is not a verified battery. The surviving arm is composed of eight independent meshes and is not yet rigged. Solar attachment, material baking, collision, sockets, battery design and Godot integration require follow-up. No inferred crash cause or new physics.
Reproduce in a NEW output directory:
blender -b assets/prime_gen1/source/probe_reference_boxy.blend -t 2 --python-exit-code 1 --python tools/blender/dismantle_probe.py -- OUTPUT
Manifest records source hash, exact saved stage hashes and retained/removed names. Blender 4.5.17 LTS run exit 0; 05 and 06 renders inspected. The clean first-working probe is untouched.