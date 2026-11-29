"""Blender smoke test for the Godot-to-Blender BOX DIMENSION transform.

Run after assemble_probe.py has written probe_reference.blend:

    blender --background /tmp/probe_reference.blend --python-exit-code 1 \
        --python tools/blender/test_assemble_probe_box_axes.py

The ordinary overall-envelope validation cannot detect wrongly transposed
radiator fins: the probe can remain within global bounds while individual
1.5 m corrugation strips overlap over 0.13 m centres.
"""

from __future__ import annotations

import math
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from assemble_probe import g_size, read_canon


def _expected_box(name: str, godot_dims: tuple[float, float, float]) -> None:
    box = bpy.data.objects.get(name)
    if box is None or box.type != "MESH":
        raise AssertionError("missing generated box: " + name)
    intended = g_size(*godot_dims)
    got = tuple(float(v) for v in box.dimensions)
    if any(not math.isclose(v, e, rel_tol=0.0, abs_tol=1e-3)
           for v, e in zip(got, intended)):
        raise AssertionError(f"{name}: Blender XYZ {got}, wanted {intended}")


def verify() -> None:
    bpy.context.view_layer.update()
    canon = read_canon()
    modules = [m for m in canon["MODULES"]
               if m["name"] in ("computation_core", "reactor_module")]
    if len(modules) != 2:
        raise AssertionError("expected 2 boxy radiator-bearing modules")
    checks = 0
    for mod in modules:
        name = mod["name"]
        length = float(mod["length"])
        radius = float(mod["radius"])
        core = radius * 0.70
        _expected_box(name + "_core",
                      (2.0 * core, 2.0 * core, length * 0.94))
        checks += 1
        spacing = (0.76 * length) / 13.0
        for side in ("port", "stbd"):
            _expected_box(f"{name}_radiator_{side}",
                          (0.04, radius * 1.5, length * 0.82))
            checks += 1
            for i in (0, 7, 13):
                key = f"{name}_fin_{side}_{i:02d}"
                _expected_box(key, (0.11, radius * 1.42, 0.045))
                fin = bpy.data.objects[key]
                # This is the physical root cause of Codex's P2 finding:
                # each fin must be much thinner axially than the distance
                # to the next; we must not form a fused overlapping slab.
                if float(fin.dimensions.y) >= spacing:
                    raise AssertionError(
                        f"{key} longitudinal size {fin.dimensions.y} "
                        f"overlaps {spacing:.4f} metre fin pitch"
                    )
                checks += 1
    print(f"BOX_AXIS_GEOMETRY_PASS modules={len(modules)} checked_boxes={checks}")


if __name__ == "__main__":
    verify()
