"""Generate the Generation-1 Prime radio dish: reflector, mast and feed.

    blender --background --factory-startup --python-exit-code 1 \
            --python tools/blender/build_radio_dish.py -- --output ./asset-preview

Geometry follows the canonical sheets (DISH_DIAMETER_M 2.60) and the procedural fallback in
tools/godot/world-spike/probe_mark1.gd `_dish()`, so a modelled dish and the fallback are the same object
at different fidelity. Two things this adds over the fallback, which flat primitives cannot do: the
reflector is an actual dished paraboloid rather than flat petals lying in a plane, and the rim and ribs
carry real depth.

The part's origin is its MAST BASE, which is the point probe_mark1.gd positions the dish by -- not the
reflector centre. Getting that wrong floats the dish above the hull.
"""

import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import bpy  # noqa: E402  (Blender provides it; import order is forced by the sys.path line above)
from mathutils import Vector  # noqa: E402

import everward_build as eb  # noqa: E402

PART = "radio_dish"
DISH_DIAMETER_M = 2.60
MAST_HEIGHT_M = 1.35
PETALS = 18
# Depth of the reflector at its rim. A real dish is a paraboloid: z = r^2 * depth / radius^2.
DISH_DEPTH_M = 0.42


def reflector_z(radius: float, rim_radius: float) -> float:
    """Paraboloid profile, zero at the centre and DISH_DEPTH_M at the rim."""
    return DISH_DEPTH_M * (radius / rim_radius) ** 2


def build() -> None:
    out = eb.parse_output()
    eb.new_scene()

    r = DISH_DIAMETER_M * 0.5

    # Mast, rising from the origin. The part is positioned by this point.
    eb.rod("mast", (0, 0, 0), (0, 0, MAST_HEIGHT_M), 0.055, "machined_alloy", sides=12)
    eb.disc("mast_foot", (0, 0, 0.05), 0.13, 0.10, "machined_alloy", sides=16)
    # Gimbal yoke the reflector pivots in.
    eb.sphere("gimbal", (0, 0, MAST_HEIGHT_M), 0.11, "bronze_accent")

    hub_z = MAST_HEIGHT_M + 0.12
    eb.disc("reflector_hub", (0, 0, hub_z), 0.16, 0.14, "machined_alloy", sides=16)

    # The reflector: one dished quad strip per petal, built from the paraboloid profile. Flat petals would
    # read as a disc from every angle; the curve is what makes it look like a dish in a three-quarter view.
    steps = 5
    for i in range(PETALS):
        a0 = math.tau * i / PETALS
        a1 = math.tau * (i + 1) / PETALS
        inner = 0.17
        verts = []
        for step in range(steps + 1):
            rad = inner + (r - inner) * step / steps
            z = hub_z + reflector_z(rad, r)
            verts.append(eb.polar(rad, a0, z))
            verts.append(eb.polar(rad, a1, z))
        faces = []
        for step in range(steps):
            base = step * 2
            faces.append((base, base + 1, base + 3, base + 2))
        mesh = bpy.data.meshes.new("petal_%02d" % i)
        mesh.from_pydata([tuple(v) for v in verts], [], faces)
        mesh.update()
        obj = bpy.data.objects.new(mesh.name, mesh)
        bpy.context.collection.objects.link(obj)
        obj.data.materials.append(eb.material("ceramic_tile"))
        # Give the shell thickness so it is not a one-sided surface in game.
        mod = obj.modifiers.new("solidify", "SOLIDIFY")
        mod.thickness = 0.016
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=mod.name)

        # Radial rib under each petal boundary, following the same curve.
        prev = None
        for step in range(steps + 1):
            rad = inner + (r - inner) * step / steps
            point = eb.polar(rad, a0, hub_z + reflector_z(rad, r) - 0.022)
            if prev is not None:
                eb.rod("rib_%02d_%d" % (i, step), prev, point, 0.011, "bronze_accent", sides=5)
            prev = point

    # Rim hoop, so the edge reads as a built object rather than a cut.
    rim_segments = 48
    for i in range(rim_segments):
        a0 = math.tau * i / rim_segments
        a1 = math.tau * (i + 1) / rim_segments
        eb.rod("rim_%02d" % i, eb.polar(r, a0, hub_z + DISH_DEPTH_M),
               eb.polar(r, a1, hub_z + DISH_DEPTH_M), 0.013, "bronze_accent", sides=5)

    # Feed horn on its tripod, looking back into the reflector from the focus.
    focus_z = hub_z + DISH_DEPTH_M + 0.78
    for i in range(3):
        a = math.tau * i / 3.0
        eb.rod("feed_leg_%d" % i, eb.polar(r * 0.78, a, hub_z + reflector_z(r * 0.78, r)),
               Vector((0, 0, focus_z)), 0.012, "machined_alloy", sides=5)
    eb.disc("feed_horn", (0, 0, focus_z), 0.10, 0.22, "bronze_accent", sides=12)
    eb.disc("feed_aperture", (0, 0, focus_z - 0.12), 0.085, 0.03, "optics", sides=12)

    # Sockets: where the part mounts, and where the beam leaves it.
    eb.socket("socket_mount", (0.0, 0.0, 0.0))
    eb.socket("socket_boresight", (0.0, 0.0, focus_z + 0.2))

    eb.finalise(PART, out)


if __name__ == "__main__":
    build()
