# Updated working-probe preview

The exact November 29 box-axis-corrected Blender model is preserved at assets/prime_gen1/source/probe_reference_boxy.blend. It is distinct from probe001cl.blend and from the damaged starting wreck. The 16 separately exported GLBs retain 675 visible mesh objects (the source has 676, including the zero-face dish_ring_00). The optional sample arm is not a fifth primary arm. No private reference image is included.

Open the Godot project and run prime_preview/working_probe_preview.tscn directly, or pass res://prime_preview/working_probe_preview.tscn as the scene argument to the Godot executable. The normal game scene is unchanged. The preview uses independent module roots, original source placement and no rescaling. It does not provide articulated joints, approved flight/collision geometry, repair sockets or artistic acceptance. Source dimensions remain unresolved against the nominal 15.80 m reference.

Regenerate into an isolated checkout with Blender 4.5.17:
blender --background --factory-startup assets/prime_gen1/source/probe_reference_boxy.blend --python tools/blender/export_boxy_prime_preview.py -- tools/godot/world-spike/prime_preview

Import and verify using Godot:
godot --headless --path tools/godot/world-spike --import
godot --headless --path tools/godot/world-spike --script res://prime_preview/test_working_probe_preview.gd

The manifest records source and module checksums, counts, and placement. No production part replacement is implied.
