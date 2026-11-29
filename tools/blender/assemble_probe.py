"""Assemble the WHOLE probe in Blender, for looking at.

This is not a part generator. The pipeline discovers `build_<part>.py` files and stages what they
produce; this file is deliberately named outside that convention because it produces nothing the game
loads. Its only job is to put the complete machine in front of a human.

Why it exists: the probe has no .blend. `probe_mark1.gd` draws it at runtime from primitives, so Blender
has only ever seen individual parts, one at a time, floating with no machine around them. That makes the
shape impossible to judge, and judging the shape is the thing a modeller actually needs to do.

Why it reads the game's source instead of carrying its own numbers: a hand-copied probe drifts from the
game within a week and becomes a confident lie -- the exact failure the parts manifest had. Every constant
below is parsed out of probe_mark1.gd at run time, and a missing one is a hard error rather than a
fallback, so this breaks loudly when the game changes shape instead of quietly disagreeing with it.

Headless:
    blender --background --factory-startup --python-exit-code 1 \
            --python tools/blender/assemble_probe.py -- --output <dir>

Live, inside a Blender you already have open (this is what MCP is good for):
    import sys; sys.path.insert(0, "<repo>/tools/blender")
    import assemble_probe; assemble_probe.build()
"""

from __future__ import annotations

import math
import re
import sys
from pathlib import Path

import bpy  # noqa: F401  (Blender's own module; absent outside Blender)

sys.path.insert(0, str(Path(__file__).resolve().parent))
import everward_build as eb  # noqa: E402


PROBE_GD = Path(__file__).resolve().parents[2] / "tools" / "godot" / "world-spike" / "probe_mark1.gd"

SCALARS = (
    "LENGTH_M", "BODY_DIAMETER_M", "MAX_BODY_WIDTH_M", "ENGINE_DIAMETER_M",
    "DISH_DIAMETER_M", "RADIATOR_LENGTH_M", "RADIATOR_WIDTH_M", "ARM_SEGMENT_M", "SAMPLE_ARM_M",
)


class CanonError(RuntimeError):
    """probe_mark1.gd did not contain something this assembly depends on."""


def read_canon(path: Path = PROBE_GD) -> dict:
    """Pull the probe's defining numbers straight out of the game script.

    Anything missing raises. A default here would let the Blender probe and the game disagree silently,
    which is worse than not building at all.
    """
    if not path.exists():
        raise CanonError("cannot find the game's probe script at %s" % path)
    src = path.read_text(encoding="utf-8")

    canon: dict = {}
    for name in SCALARS:
        hit = re.search(r"^const %s *:= *([0-9.]+)" % name, src, re.M)
        if not hit:
            raise CanonError("probe_mark1.gd no longer defines %s" % name)
        canon[name] = float(hit.group(1))

    modules = []
    block = re.search(r"^const MODULES *:= *\[(.*?)^\]", src, re.M | re.S)
    if not block:
        raise CanonError("probe_mark1.gd no longer defines MODULES")
    for row in re.finditer(
        r'\{"name": *"([a-z_]+)", *"length": *([0-9.]+), *"radius": *([0-9.]+), *"kind": *"([a-z]+)"\}',
        block.group(1),
    ):
        modules.append({"name": row.group(1), "length": float(row.group(2)),
                        "radius": float(row.group(3)), "kind": row.group(4)})
    if not modules:
        raise CanonError("MODULES is present but no module rows parsed; the format changed")
    canon["MODULES"] = modules

    families = {}
    fam_block = re.search(r"^const FAMILY *:= *\{(.*?)^\}", src, re.M | re.S)
    if not fam_block:
        raise CanonError("probe_mark1.gd no longer defines FAMILY")
    for row in re.finditer(
        r'"([a-z_]+)": *\{"albedo": *Color\(([0-9.]+), *([0-9.]+), *([0-9.]+)\), *'
        r'"metallic": *([0-9.]+), *"roughness": *([0-9.]+)\}',
        fam_block.group(1),
    ):
        # Same shape everward_build.FAMILIES uses: ((r, g, b), metallic, roughness).
        families[row.group(1)] = (
            (float(row.group(2)), float(row.group(3)), float(row.group(4))),
            float(row.group(5)),
            float(row.group(6)),
        )
    if not families:
        raise CanonError("FAMILY is present but no rows parsed; the format changed")
    canon["FAMILY"] = families

    canon["NOSE_Z"] = -canon["LENGTH_M"] * 0.5
    canon["TAIL_Z"] = canon["LENGTH_M"] * 0.5
    return canon


def g(gx: float, gy: float, gz: float):
    """Godot (x, y, z) to Blender (x, y, z).

    Godot is Y-up with the probe lying along Z; Blender is Z-up. Mapping (x, y, z) -> (x, z, y) stands the
    probe upright in the viewport with its nose towards -Y, so what you orbit here is the same machine in
    the same proportions as the game draws, not a transposed one you have to correct for in your head.
    """
    return (gx, gz, gy)


def _palette_into_helpers(families: dict) -> list:
    """Point everward_build's materials at the game's palette, and report any that disagreed.

    The generators and the procedural fallback are supposed to share one palette; this is the cheapest
    place to notice they have come apart.
    """
    drift = []
    for name, spec in families.items():
        existing = eb.FAMILIES.get(name)
        if existing is not None:
            was = tuple(round(c, 3) for c in existing[0])
            now = tuple(round(c, 3) for c in spec[0])
            if was != now:
                drift.append("%s albedo %s in the generators, %s in the game" % (name, was, now))
        eb.FAMILIES[name] = spec
    return drift


def _fan(canon: dict, tag: str, origin, yaw_deg: float, roll_deg: float, vanes: int = 11) -> None:
    """One umbrella radiator: vanes swept from a hub, rolled out of plane so it reads from the side."""
    length = canon["RADIATOR_LENGTH_M"]
    width = canon["RADIATOR_WIDTH_M"]
    yaw = math.radians(yaw_deg)
    roll = math.radians(roll_deg)
    eb.disc("%s_hub" % tag, origin, 0.28, 0.18, "machined_alloy")
    for i in range(vanes):
        # Fanned across the sweep, then rolled: flat fans are broad from above and invisible from the side,
        # which is how an earlier pass produced radiators you could not see in six of seven views.
        spread = (i / max(1, vanes - 1) - 0.5) * math.radians(118.0)
        a = yaw + spread
        reach = length * 0.5
        tip = (origin[0] + math.sin(a) * reach * math.cos(roll),
               origin[1] + math.cos(a) * reach,
               origin[2] + math.sin(roll) * reach * 0.42 + math.sin(spread) * 0.10)
        eb.rod("%s_vane_%02d" % (tag, i), origin, tip, width * 0.016, "radiator_mesh", sides=4)


def build(canon: dict | None = None) -> dict:
    """Build the probe into the current Blender scene. Returns what it measured, for checking."""
    canon = canon or read_canon()
    drift = _palette_into_helpers(canon["FAMILY"])
    eb.new_scene()

    nose = canon["NOSE_Z"]
    z = nose
    overlap = 0.12
    hull_end = nose
    for mod in canon["MODULES"]:
        length, radius = mod["length"], mod["radius"]
        hull_end = z + length
        a = g(0.0, 0.0, z)
        b = g(0.0, 0.0, z + length)
        family = {"barrel": "ceramic_tile", "engine": "engine_metal"}.get(mod["kind"], "machined_alloy")
        eb.rod(mod["name"], a, b, radius, family, sides=20)
        if mod["kind"] == "lattice":
            # The open truss amidships. Drawn as rings and longerons rather than a solid tube, because the
            # sheet's probe is visibly see-through here and a closed cylinder is what made the first
            # attempt read as a smooth toy.
            for ring in range(5):
                rz = z + length * (ring + 0.5) / 5.0
                eb.disc("%s_ring_%d" % (mod["name"], ring), g(0.0, 0.0, rz), radius * 0.98, 0.05,
                        "machined_alloy")
            for spar in range(6):
                ang = math.tau * spar / 6.0
                ox, oy = math.cos(ang) * radius * 0.92, math.sin(ang) * radius * 0.92
                eb.rod("%s_spar_%d" % (mod["name"], spar), g(ox, oy, z), g(ox, oy, z + length), 0.045,
                       "machined_alloy", sides=6)
        z += length - overlap

    # Radio dish on its mast, above the computation core.
    dish_base = g(0.0, 1.05, nose + 3.4)
    eb.rod("dish_mast", dish_base, (dish_base[0], dish_base[1], dish_base[2] + 1.35), 0.055,
           "machined_alloy")
    eb.disc("dish", (dish_base[0], dish_base[1], dish_base[2] + 1.40), canon["DISH_DIAMETER_M"] * 0.5,
            0.10, "blasted_panel", sides=24)

    # The two umbrella radiators, rear-mounted and swept BACKWARD, standing where the collision envelope's
    # radiator samples sit in types.hpp so the picture and the physics describe one machine.
    rad_z = 3.30
    _fan(canon, "radiator_port", g(-1.20, -0.10, rad_z), 205.0, 48.0)
    _fan(canon, "radiator_starboard", g(1.20, -0.10, rad_z), -25.0, -48.0)

    # Manipulator stations and the long particle sensor boom.
    arm_z = nose + 2.9
    for side, sx in (("port", -1.0), ("starboard", 1.0)):
        mount = g(sx * 0.95, -0.25, arm_z)
        eb.disc("arm_mount_%s" % side, mount, 0.34, 0.22, "steel_joint")
        elbow = g(sx * 1.9, -0.95, arm_z + 1.3)
        eb.rod("arm_%s_upper" % side, mount, elbow, 0.12, "machined_alloy")
        eb.rod("arm_%s_fore" % side, elbow, g(sx * 2.4, -1.5, arm_z + 3.0), 0.10, "machined_alloy")

    boom_root = g(-0.55, 0.45, nose + 0.6)
    boom_tip = g(-1.95, 1.30, nose - 3.60)
    eb.rod("particle_boom", boom_root, boom_tip, 0.035, "machined_alloy", sides=6)
    eb.disc("particle_sensor", boom_tip, 0.09, 0.26, "bronze_accent")

    # Engine bell.
    bell_z = canon["TAIL_Z"] - 0.55
    eb.rod("engine_bell", g(0.0, 0.0, bell_z - 0.55), g(0.0, 0.0, bell_z + 0.55),
           canon["ENGINE_DIAMETER_M"] * 0.5, "engine_metal", sides=22)

    measured = measure()
    measured["palette_drift"] = drift
    # The HULL, laid out exactly as probe_mark1.gd lays it out. This is what canon LENGTH_M describes; the
    # probe's full extent is larger because the sensor boom reaches well forward of the nose, so comparing
    # the overall span against LENGTH_M reports a mismatch that is not one.
    measured["hull_length_m"] = hull_end - nose
    return measured


def measure() -> dict:
    """What the assembly actually measures, so it can be held against the canon rather than eyeballed."""
    xs, ys, zs = [], [], []
    for obj in eb.meshes():
        for corner in obj.bound_box:
            world = obj.matrix_world @ __import__("mathutils").Vector(corner)
            xs.append(world.x)
            ys.append(world.y)
            zs.append(world.z)
    if not xs:
        return {"objects": 0}
    return {
        "objects": len(eb.meshes()),
        # Blender Y is the game's Z, so the probe's LENGTH is the Y span here.
        "length_m": max(ys) - min(ys),
        "width_m": max(xs) - min(xs),
        "height_m": max(zs) - min(zs),
    }


def _take_probe_script_arg() -> Path:
    """--probe-script overrides which probe_mark1.gd is read, and is REMOVED from sys.argv.

    The default is this repository's own. That matters while the probe rebuild and the asset pipeline are
    separate branches: on a branch without the rebuild, the default reads the PRE-rebuild probe and this
    would faithfully assemble the old machine. Point it at the checkout you mean.

    It is taken out of sys.argv because everward_build.parse_output() uses a strict parser shared with
    every part generator, and an unknown flag would make it exit. Stripping one argument here is better
    than loosening the parser that guards all of them.
    """
    if "--" not in sys.argv or "--probe-script" not in sys.argv:
        return PROBE_GD
    i = sys.argv.index("--probe-script")
    if i + 1 >= len(sys.argv):
        raise CanonError("--probe-script needs a path")
    chosen = Path(sys.argv[i + 1]).resolve()
    del sys.argv[i:i + 2]
    return chosen


def main() -> int:
    script = _take_probe_script_arg()
    out = eb.parse_output()
    print("CANON_SOURCE %s" % script)
    canon = read_canon(script)
    measured = build(canon)

    print("PROBE_ASSEMBLED objects=%d hull=%.2f m full_extent=%.2f m width=%.2f m height=%.2f m"
          % (measured["objects"], measured["hull_length_m"], measured["length_m"],
             measured["width_m"], measured["height_m"]))
    print("CANON length=%.2f m max_body_width=%.2f m"
          % (canon["LENGTH_M"], canon["MAX_BODY_WIDTH_M"]))
    for line in measured["palette_drift"]:
        print("PALETTE_DRIFT %s" % line)

    # A reference assembly that silently stops matching the game is worse than none, so say so loudly.
    slack = 0.35
    if abs(measured["hull_length_m"] - canon["LENGTH_M"]) > slack:
        print("MISMATCH: assembled hull %.2f m against canon %.2f m (slack %.2f)"
              % (measured["hull_length_m"], canon["LENGTH_M"], slack))
        return 1

    out.mkdir(parents=True, exist_ok=True)
    blend = out / "probe_reference.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend))
    print("WROTE %s" % blend)
    return 0


if __name__ == "__main__":
    sys.exit(main())
