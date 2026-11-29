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


def _greeble(tag: str, z: float, length: float, radius: float, count: int = 9) -> None:
    """Surface clutter around a module: tanks, conduit and boxes.

    Not decoration. A bare cylinder carries no scale cues and reads as a toy whatever size it is, because
    the eye judges how big a machine is from the small parts bolted to it.
    """
    for i in range(count):
        ang = math.tau * i / count + 0.21 * (i % 3)
        frac = 0.18 + 0.64 * ((i * 7) % count) / count
        gz = z + length * frac
        ox, oy = math.cos(ang) * radius, math.sin(ang) * radius
        if i % 3 == 0:
            eb.box("%s_box_%02d" % (tag, i), g(ox * 1.02, oy * 1.02, gz), (0.20, 0.16, 0.26), "composite")
        elif i % 3 == 1:
            eb.rod("%s_tank_%02d" % (tag, i), g(ox * 1.04, oy * 1.04, gz - 0.22),
                   g(ox * 1.04, oy * 1.04, gz + 0.22), 0.11, "blasted_panel", sides=8)
        else:
            eb.rod("%s_conduit_%02d" % (tag, i), g(ox * 1.01, oy * 1.01, gz - 0.45),
                   g(ox * 1.01, oy * 1.01, gz + 0.45), 0.045, "bronze_accent", sides=6)


def _unit(v):
    n = math.sqrt(sum(c * c for c in v)) or 1.0
    return tuple(c / n for c in v)


def _cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _fan(canon: dict, tag: str, origin, side: float, vanes: int = 22) -> None:
    """One umbrella radiator: a half-cone of blades opening aft and outboard, tied by a rim.

    Built in Blender's frame throughout. The first attempt took the game's yaw and roll in DEGREES and
    applied them to Blender axes, but `origin` had already been through g() -- so the angles referred to
    one frame and the arithmetic to another, and 205 degrees that rakes the fan AFT in the game raked it
    forward here. Mixed frames do not announce themselves; they just quietly produce the wrong machine.
    """
    length = canon["RADIATOR_LENGTH_M"]
    width = canon["RADIATOR_WIDTH_M"]
    reach = length * 0.5

    # Blender +Y is the game's +Z, which is aft. Heat rejection goes BEHIND the reactor, never in front
    # of it, so the fan's axis leans aft and outboard with a little lift.
    axis = _unit((0.46 * side, 0.86, 0.24))
    u = _unit(_cross(axis, (0.0, 0.0, 1.0)))
    v = _unit(_cross(axis, u))

    eb.disc("%s_hub" % tag, origin, 0.34, 0.26, "machined_alloy")
    half = math.radians(56.0)    # how wide the cone opens
    arc = math.radians(215.0)    # an umbrella, not a full cone: open on the hull side
    tips = []
    for i in range(vanes):
        theta = -arc * 0.5 + arc * i / max(1, vanes - 1)
        d = tuple(math.cos(half) * axis[k]
                  + math.sin(half) * (math.cos(theta) * u[k] + math.sin(theta) * v[k])
                  for k in range(3))
        tip = tuple(origin[k] + d[k] * reach for k in range(3))
        tips.append(tip)
        # Blades only. eb.box is axis-aligned and cannot be turned to lie along a vane, so one box per
        # vane scattered unrotated slabs through the fan and read as crumpled foil. Area comes from
        # packing the blades densely instead, which is what the drawing shows anyway.
        eb.rod("%s_vane_%02d" % (tag, i), origin, tip, width * 0.038, "radiator_mesh", sides=4)
    # A rim tying the tips together: this is what makes the array read as one umbrella rather than as a
    # scatter of unrelated spikes.
    for i in range(len(tips) - 1):
        eb.rod("%s_rim_%02d" % (tag, i), tips[i], tips[i + 1], width * 0.016, "machined_alloy", sides=4)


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
        if mod["kind"] == "lattice":
            # The open truss amidships: rings and longerons and NO skin. The first pass drew the solid
            # hull here as well, which buried the structure inside a closed cylinder and made the whole
            # probe read as one smooth tube. The sheet's probe is visibly see-through along this section.
            for ring in range(6):
                rz = z + length * (ring + 0.5) / 6.0
                eb.disc("%s_ring_%d" % (mod["name"], ring), g(0.0, 0.0, rz), radius * 0.92, 0.07,
                        "machined_alloy")
            for spar in range(8):
                ang = math.tau * spar / 8.0
                ox, oy = math.cos(ang) * radius * 0.86, math.sin(ang) * radius * 0.86
                nx = math.cos(ang + math.tau / 8.0) * radius * 0.86
                ny = math.sin(ang + math.tau / 8.0) * radius * 0.86
                eb.rod("%s_spar_%d" % (mod["name"], spar), g(ox, oy, z), g(ox, oy, z + length), 0.05,
                       "machined_alloy", sides=6)
                # Diagonal bracing. Parallel rings alone read as a drum; a braced bay reads as a truss.
                eb.rod("%s_brace_%d" % (mod["name"], spar), g(ox, oy, z + 0.10),
                       g(nx, ny, z + length - 0.10), 0.028, "machined_alloy", sides=4)
        else:
            eb.rod(mod["name"], a, b, radius, family, sides=20)
            _greeble(mod["name"], z, length, radius)
        # A collar at every joint: the sheet's probe is a stack of segments, not a single extrusion.
        eb.disc("%s_collar" % mod["name"], g(0.0, 0.0, z + length - overlap * 0.5), radius * 1.10, 0.16,
                "steel_joint")
        z += length - overlap

    # Radio dish on its mast, above the computation core.
    dish_base = g(0.0, 1.05, nose + 3.4)
    eb.rod("dish_mast", dish_base, (dish_base[0], dish_base[1], dish_base[2] + 1.35), 0.055,
           "machined_alloy")
    # A stack of shrinking discs, so the dish is a paraboloid in silhouette rather than a coin on a stick.
    dish_r = canon["DISH_DIAMETER_M"] * 0.5
    # Enough rings that the steps disappear. Six read as a wedding cake, which is what a coarse stack of
    # discs always does -- the silhouette has to be a curve, not a staircase.
    rings = 18
    for i in range(rings):
        t = i / float(rings - 1)
        eb.disc("dish_ring_%02d" % i, (dish_base[0], dish_base[1], dish_base[2] + 1.34 + t * 0.46),
                dish_r * math.sqrt(max(0.0, 1.0 - t)) , 0.028, "blasted_panel", sides=28)
    eb.rod("dish_feed", (dish_base[0], dish_base[1], dish_base[2] + 1.40),
           (dish_base[0], dish_base[1], dish_base[2] + 2.05), 0.035, "bronze_accent", sides=6)

    # The two umbrella radiators, rear-mounted and swept BACKWARD, standing where the collision envelope's
    # radiator samples sit in types.hpp so the picture and the physics describe one machine.
    rad_z = 3.30
    _fan(canon, "radiator_port", g(-1.20, -0.10, rad_z), -1.0)
    _fan(canon, "radiator_starboard", g(1.20, -0.10, rad_z), 1.0)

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
