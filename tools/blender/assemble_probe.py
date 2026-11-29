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
    "LENGTH_M", "BODY_DIAMETER_M", "MAX_BODY_WIDTH_M", "MAX_HEIGHT_M", "DEPLOYED_WIDTH_M",
    "ENGINE_DIAMETER_M", "DISH_DIAMETER_M", "RADIATOR_LENGTH_M", "RADIATOR_WIDTH_M",
    "ARM_SEGMENT_M", "ARM_REACH_M", "SAMPLE_ARM_M",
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


def g_size(sx: float, sy: float, sz: float):
    """Convert a Godot X/Y/Z box extent into Blender X/Y/Z axes.

    eb.box() takes Blender-local dimensions; placing its centre with g()
    without also permuting its size silently exchanges longitudinal and
    transverse extents, creating overlapping fins rather than corrugation.
    """
    return (sx, sz, sy)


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


def _greeble_box(tag: str, z: float, length: float, half: float, count: int = 22) -> None:
    """Surface detail for a BOXY module.

    _greeble() places fittings round a circle of radius r. On a cylinder every one of those lands on the
    skin; on a box only four of them do and the rest are buried inside the faces, which is why the boxy
    modules came out bare. A flat face needs its clutter placed IN THE PLANE of that face.

    The dorsal and ventral faces get the most, because port and starboard carry the radiators.
    """
    faces = (
        ("port", (-1.0, 0.0)),
        ("stbd", (1.0, 0.0)),
        ("top", (0.0, 1.0)),
        ("bot", (0.0, -1.0)),
    )
    # Seams run round the box as four straight members rather than a hoop.
    for k in range(2):
        sz = z + length * (k + 1) / 3.0
        for name, (fx, fy) in faces:
            if fx != 0.0:
                eb.box("%s_seam_%s_%d" % (tag, name, k), g(fx * half * 1.01, 0.0, sz),
                       g_size(0.03, half * 2.0, 0.05), "blasted_panel")
            else:
                eb.box("%s_seam_%s_%d" % (tag, name, k), g(0.0, fy * half * 1.01, sz),
                       g_size(half * 2.0, 0.03, 0.05), "blasted_panel")

    for i in range(count):
        name, (fx, fy) = faces[i % len(faces)]
        # Position across the face, and along the module.
        across = (-0.55 + 1.10 * (((i * 5) % 7) / 6.0)) * half
        frac = 0.12 + 0.76 * (((i * 3) % count) / count)
        gz = z + length * frac
        if fx != 0.0:
            at = g(fx * half * 1.02, across, gz)
            pipe_a, pipe_b = g(fx * half * 1.03, across, gz - 0.30), g(fx * half * 1.03, across, gz + 0.30)
        else:
            at = g(across, fy * half * 1.02, gz)
            pipe_a, pipe_b = g(across, fy * half * 1.03, gz - 0.30), g(across, fy * half * 1.03, gz + 0.30)
        kind = i % 4
        if kind == 0:
            eb.box("%s_hatch_%02d" % (tag, i), at, g_size(0.24, 0.24, 0.05), "machined_alloy")
        elif kind == 1:
            eb.box("%s_box_%02d" % (tag, i), at, g_size(0.18, 0.15, 0.22), "composite")
        elif kind == 2:
            eb.rod("%s_pipe_%02d" % (tag, i), pipe_a, pipe_b, 0.04, "bronze_accent", sides=6)
        else:
            eb.sphere("%s_boss_%02d" % (tag, i), at, 0.07, "steel_joint")


def _frame_box(tag: str, z: float, length: float, half: float, family: str,
               bays: int = 3, tube: float = 0.055) -> None:
    """A boxy module as an OPEN PIPE FRAME around an inset equipment core.

    Owner direction 2026-11-29: make the box a frame of little pipes rather than a solid box. It reads
    far better and it is also more honest about the machine -- a solid slab says "milled from billet",
    a frame says serviceable hardware with its guts reachable, which is what the modularity rule is
    about. The sheet's midsection is visibly structure-and-panel, not a smooth block.

    Four longerons at the corners, a square ring at every bay division, and diagonal bracing on each
    bay: a ladder of parallel rings reads as a crate, a braced bay reads as a frame that carries load.
    The equipment core is inset so the frame stands proud of it and you can see past it.
    """
    corners = ((-1.0, -1.0), (1.0, -1.0), (1.0, 1.0), (-1.0, 1.0))

    # Longerons: the four edges that run the length of the module.
    for i, (cx, cy) in enumerate(corners):
        eb.rod("%s_longeron_%d" % (tag, i), g(cx * half, cy * half, z),
               g(cx * half, cy * half, z + length), tube, "machined_alloy", sides=6)

    # Square rings at each bay division, plus a diagonal across one face of every bay.
    for b in range(bays + 1):
        rz = z + length * b / bays
        for i, (cx, cy) in enumerate(corners):
            nx, ny = corners[(i + 1) % 4]
            eb.rod("%s_ring_%d_%d" % (tag, b, i), g(cx * half, cy * half, rz),
                   g(nx * half, ny * half, rz), tube * 0.85, "machined_alloy", sides=4)
        if b < bays:
            nz = z + length * (b + 1) / bays
            for i, (cx, cy) in enumerate(corners):
                nx, ny = corners[(i + 1) % 4]
                eb.rod("%s_brace_%d_%d" % (tag, b, i), g(cx * half, cy * half, rz),
                       g(nx * half, ny * half, nz), tube * 0.6, "machined_alloy", sides=4)

    # The equipment inside the frame, inset so the frame reads as a frame.
    core = half * 0.70
    eb.box("%s_core" % tag, g(0.0, 0.0, z + length * 0.5),
           g_size(core * 2.0, core * 2.0, length * 0.94), family)
    _greeble_box("%s_core" % tag, z, length, core)


def _radiator_faces(tag: str, z: float, length: float, radius: float, fins: int = 14) -> None:
    """Gen-1 heat rejection: finned panels on a module's PORT and STARBOARD faces.

    Not a separately addressable MODULE at this tier (owner direction 2026-11-29): the first radiator is
    plumbing run across the structure rather than a unit with its own mounting and socket. It becomes one
    when the upgrade arrives -- "you now have a dedicated radiator unit, not just a cheap one".

    That is a statement about Gen-1 packaging, NOT about permanence. Owner canon is that every component
    is repairable, replaceable and upgradable at some point, fittings and plumbing included. An earlier
    version of this comment said the panels were bonded to the hull and could not be unbolted, which
    overstated it and contradicted that rule.

    Why these faces. A radiator wants the shortest fluid run from the heat source, a view of cold space,
    and above all to be EDGE-ON to the sun, because a sun-facing radiator absorbs more than it emits. The
    flanks give all three: the reactor and computation core are the heat, and the solar arrays swing
    through the dorsal and ventral positions on the truss collar, so panels there would be shadowed by
    the arrays and would radiate into their backs.
    """
    for side in (-1.0, 1.0):
        x = side * radius * 1.015
        # The panel itself: thin, flush, spanning most of the face.
        # Dark backing, copper FINS. The first pass had it the other way round and the panel read as
        # copper plating bolted to the hull. The eye needs the fine corrugation to carry the colour,
        # because that is the surface actually doing the radiating.
        eb.box("%s_radiator_%s" % (tag, "port" if side < 0 else "stbd"),
               g(x, 0.0, z + length * 0.5), g_size(0.04, radius * 1.5, length * 0.82), "ceramic_tile")
        # Fins. Fine, closely spaced, and the reason a radiator reads as a radiator rather than a plate:
        # the area that does the work is in the corrugation, not the backing.
        for i in range(fins):
            fz = z + length * (0.12 + 0.76 * i / max(1, fins - 1))
            eb.box("%s_fin_%s_%02d" % (tag, "port" if side < 0 else "stbd", i),
                   g(side * radius * 1.075, 0.0, fz), g_size(0.11, radius * 1.42, 0.045), "radiator_mesh")
        # Header pipes top and bottom of the panel: fluid in one end, out the other.
        for end in (-1.0, 1.0):
            eb.rod("%s_header_%s_%d" % (tag, "port" if side < 0 else "stbd", int(end)),
                   g(x, end * radius * 0.78, z + length * 0.10),
                   g(x, end * radius * 0.78, z + length * 0.90), 0.045, "bronze_accent", sides=6)


def _greeble(tag: str, z: float, length: float, radius: float, count: int = 20) -> None:
    """Surface detail around a module: panel seams, conduit runs, tanks, boxes, hatches and bosses.

    Not decoration. A bare cylinder carries no scale cues and reads as a toy whatever size it is, because
    the eye judges how big a machine is from the small parts bolted to it. The reference sheet's probe is
    covered in this, and its absence was the largest remaining difference from the drawing.
    """
    # Panel seams. Two per module and hairline: at four per module and 0.022 thick these stopped reading
    # as plating and turned the hull into a corrugated drum -- a ribbed hose, not a spacecraft. The
    # reference's hull has fine lines between large plates, so the detail has to come from the hatches
    # and boxes below, with the seams only hinting at the divisions.
    for k in range(2):
        _hoop("%s_seam_%d" % (tag, k), z + length * (k + 1) / 3.0, radius * 1.002, 0.010,
              "blasted_panel", segments=24)

    # Conduit runs down the length of the module.
    for k in range(3):
        a = math.tau * k / 3.0 + 0.37
        ox, oy = math.cos(a) * radius * 1.035, math.sin(a) * radius * 1.035
        eb.rod("%s_run_%d" % (tag, k), g(ox, oy, z + 0.16), g(ox, oy, z + length - 0.16), 0.032,
               "bronze_accent", sides=4)

    for i in range(count):
        ang = math.tau * i / count + 0.21 * (i % 3)
        frac = 0.12 + 0.76 * ((i * 7) % count) / count
        gz = z + length * frac
        ox, oy = math.cos(ang) * radius, math.sin(ang) * radius
        kind = i % 5
        if kind == 0:
            eb.box("%s_box_%02d" % (tag, i), g(ox * 1.02, oy * 1.02, gz), g_size(0.20, 0.16, 0.26), "composite")
        elif kind == 1:
            eb.rod("%s_tank_%02d" % (tag, i), g(ox * 1.04, oy * 1.04, gz - 0.22),
                   g(ox * 1.04, oy * 1.04, gz + 0.22), 0.11, "blasted_panel", sides=8)
        elif kind == 2:
            eb.rod("%s_pipe_%02d" % (tag, i), g(ox * 1.01, oy * 1.01, gz - 0.42),
                   g(ox * 1.01, oy * 1.01, gz + 0.42), 0.042, "bronze_accent", sides=6)
        elif kind == 3:
            # A hatch: shallow and flush, small enough that an axis-aligned box sits fine on the curve.
            eb.box("%s_hatch_%02d" % (tag, i), g(ox * 1.012, oy * 1.012, gz), g_size(0.26, 0.26, 0.05),
                   "machined_alloy")
        else:
            eb.sphere("%s_boss_%02d" % (tag, i), g(ox * 1.03, oy * 1.03, gz), 0.075, "steel_joint")


def _unit(v):
    n = math.sqrt(sum(c * c for c in v)) or 1.0
    return tuple(c / n for c in v)


def _cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _ring(name: str, gz: float, thickness: float, radius: float, family: str, sides: int = 24) -> None:
    """A ring/plate whose axis runs ALONG THE BODY.

    eb.disc builds a cylinder with its axis on Blender Z, i.e. vertical. Stacking those along the body
    gives horizontal plates threaded on a skewer, not rings facing aft -- the engine bell came out as a
    pile of saucers and the module collars as flat frisbees around the hull. eb.rod orients between two
    points, so a short rod along the axis is the honest way to say "ring".
    """
    eb.rod(name, g(0.0, 0.0, gz - thickness * 0.5), g(0.0, 0.0, gz + thickness * 0.5), radius,
           family, sides=sides)


def _hoop(name: str, gz: float, radius: float, tube: float, family: str, segments: int = 16) -> None:
    """An OPEN ring at a station along the body -- a hoop with a hole, not a filled plate.

    _ring() draws a short rod of the ring's full radius, which is a solid disc. That is right for a
    collar and wrong for a truss frame: filled rings leave opaque cross-sections and the bay stops being
    see-through, which is the whole point of drawing a truss (Codex #475).
    """
    pts = [(math.cos(math.tau * i / segments) * radius, math.sin(math.tau * i / segments) * radius)
           for i in range(segments)]
    for i in range(segments):
        a, b = pts[i], pts[(i + 1) % segments]
        eb.rod("%s_%02d" % (name, i), g(a[0], a[1], gz), g(b[0], b[1], gz), tube, family, sides=4)


def _mesh_from(name: str, verts: list, faces: list, family: str):
    """Build one object from explicit geometry, with a sheet-07 material on it.

    everward_build's helpers cover rods, discs, boxes and spheres, and none of those can make an
    arbitrarily oriented flat quad: eb.box is axis-aligned. That limitation is what forced the solar
    wings to be built from spokes, and spokes with gaps between them are a hand fan, not a sail.
    """
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.validate()
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(eb.material(family))
    return obj


def _solar_wing(canon: dict, tag: str, origin, outward, rows: int = 4, cols: int = 14) -> None:
    """One solar wing: a flat panelled sail on a boom, not a bladed fan.

    Owner direction: "less of a Chinese air fan, more like a solar sail". The difference is continuous
    SURFACE versus radiating spokes. This lays a grid of flat cells over a sector, each cell its own quad
    with a hairline gap, which is what gives a sail its panelled read instead of a spoked one.

    The sail is FLAT, lying in the plane that contains its own radial direction and the body axis. That
    is also what explains the dimension sheet: the port and starboard wings lie in the horizontal plane,
    so they are broad from above and edge-on from the side, while the dorsal and ventral pair are the
    other way round. A fan standing proud in BOTH views can only be four wings in a cross.

    `outward` is the radial direction in BLENDER space; the aft rake is added here.
    """
    length = canon["RADIATOR_LENGTH_M"]
    width = canon["RADIATOR_WIDTH_M"]
    out = _unit(outward)

    # The sheet gives two dimensions, 4.90 m long and 4.40 m across, on DIFFERENT axes: length runs along
    # the body, across runs radially. Treating 4.90 m as a radius made a circular fan that blew the
    # 6.70 m height envelope by a metre, so the reach is anisotropic.
    aft_reach = length * 0.5
    radial_reach = width * 0.5

    # In-plane basis. Blender +Y is the game's +Z, which is aft, so the sail's bisector leans aft as well
    # as outboard and the wing sweeps back rather than standing square to the hull.
    bisector = _unit((out[0] * 0.78, 0.62, out[2] * 0.78))
    normal = _unit(_cross(out, (0.0, 1.0, 0.0)))
    across = _unit(_cross(normal, bisector))

    root = tuple(origin[k] + out[k] * 0.10 for k in range(3))
    eb.rod("%s_boom" % tag, origin, root, 0.11, "machined_alloy", sides=8)
    eb.sphere("%s_hub" % tag, root, 0.26, "steel_joint")

    arc = math.radians(168.0)
    inner = 0.17            # fraction of reach where the panelled area starts, clear of the hub

    def point(rho: float, phi: float):
        d = tuple(math.cos(phi) * bisector[k] + math.sin(phi) * across[k] for k in range(3))
        # X and Z are radial, Y is aft: stretch them separately so the wing is long along the body and
        # shorter across it, as the two sheet dimensions describe.
        return (root[0] + d[0] * rho * radial_reach,
                root[1] + d[1] * rho * aft_reach,
                root[2] + d[2] * rho * radial_reach)

    verts: list = []
    faces: list = []
    gap_r = 0.012           # hairline gaps, so the cells read as separate panels rather than one slab
    gap_a = math.radians(0.9)
    # Each cell is a thin SLAB, not a single-sided quad. A zero-thickness sail is invisible edge-on, so
    # the arrays disappeared completely in a top view -- measured 0.00 m across. Panels have a back.
    half_t = 0.022
    off = tuple(normal[k] * half_t for k in range(3))
    for r in range(rows):
        r0 = inner + (1.0 - inner) * r / rows + gap_r
        r1 = inner + (1.0 - inner) * (r + 1) / rows - gap_r
        for c in range(cols):
            a0 = -arc * 0.5 + arc * c / cols + gap_a
            a1 = -arc * 0.5 + arc * (c + 1) / cols - gap_a
            corners = [point(r0, a0), point(r1, a0), point(r1, a1), point(r0, a1)]
            b = len(verts)
            verts.extend([tuple(p[k] + off[k] for k in range(3)) for p in corners])
            verts.extend([tuple(p[k] - off[k] for k in range(3)) for p in corners])
            faces.append((b, b + 1, b + 2, b + 3))
            faces.append((b + 7, b + 6, b + 5, b + 4))
            for i in range(4):
                j = (i + 1) % 4
                faces.append((b + i, b + 4 + i, b + 4 + j, b + j))
    _mesh_from("%s_sail" % tag, verts, faces, "composite")

    # A spar along each edge and a rim across the tips: the frame the sail is stretched on. Without it
    # the panels float with nothing holding them, which is the other half of why spokes looked wrong.
    for phi in (-arc * 0.5, arc * 0.5):
        eb.rod("%s_spar_%d" % (tag, int(math.degrees(phi))), root, point(1.0, phi), width * 0.016,
               "machined_alloy", sides=4)
    rim = [point(1.0, -arc * 0.5 + arc * c / cols) for c in range(cols + 1)]
    for i in range(len(rim) - 1):
        eb.rod("%s_rim_%02d" % (tag, i), rim[i], rim[i + 1], width * 0.012, "machined_alloy", sides=4)


def _manipulator(canon: dict, tag: str, station_ang: float, arm_z: float, hull_r: float,
                 scale: float = 1.0) -> None:
    """One segmented manipulator: yoke, upper arm, elbow, forearm, wrist and a two-finger gripper.

    The sheet shows four of these clustered forward, splayed out and AHEAD of the nose, which is what
    gives the probe its spider silhouette in the front view. Two straight tubes stuck on the flank, which
    is what the first pass drew, reads as an afterthought and loses that read entirely.
    """
    seg = canon["ARM_SEGMENT_M"] * scale
    ca, sa = math.cos(station_ang), math.sin(station_ang)

    # Proportioned to the sheet's 7.80 m DEPLOYED WIDTH, not to whatever looked right: at these 45-degree
    # stations the tips have to stand about 3.9 m off the centreline for the front view to read. The first
    # pass spent the arm's length going forward instead of outboard and spanned 5.15 m, so the spider
    # silhouette simply was not there.
    shoulder_g = (ca * hull_r, sa * hull_r, arm_z)
    elbow_g = (ca * (hull_r + seg * 0.70), sa * (hull_r + seg * 0.70), arm_z - seg * 0.46)
    wrist_g = (ca * (hull_r + seg * 1.24), sa * (hull_r + seg * 1.24), arm_z - seg * 0.98)

    shoulder, elbow, wrist = g(*shoulder_g), g(*elbow_g), g(*wrist_g)
    eb.sphere("%s_yoke" % tag, shoulder, 0.26 * scale, "steel_joint")
    eb.rod("%s_upper" % tag, shoulder, elbow, 0.105 * scale, "machined_alloy", sides=8)
    eb.sphere("%s_elbow" % tag, elbow, 0.17 * scale, "steel_joint")
    eb.rod("%s_fore" % tag, elbow, wrist, 0.082 * scale, "machined_alloy", sides=8)
    eb.sphere("%s_wrist" % tag, wrist, 0.12 * scale, "steel_joint")
    # Actuator running alongside the upper arm: the sheet's arms are mechanisms, not pipes.
    eb.rod("%s_ram" % tag, g(ca * (hull_r + 0.22), sa * (hull_r + 0.22), arm_z - 0.10),
           g(ca * (hull_r + seg * 0.58), sa * (hull_r + seg * 0.58), arm_z - seg * 0.40),
           0.045 * scale, "bronze_accent", sides=6)
    for k in (-1.0, 1.0):
        tip_g = (wrist_g[0] + ca * 0.16 - sa * 0.10 * k,
                 wrist_g[1] + sa * 0.16 + ca * 0.10 * k,
                 wrist_g[2] - seg * 0.26)
        eb.rod("%s_finger_%+d" % (tag, int(k)), wrist, g(*tip_g), 0.038 * scale, "bronze_accent", sides=6)


def build(canon: dict | None = None) -> dict:
    """Build the probe into the current Blender scene. Returns what it measured, for checking."""
    canon = canon or read_canon()
    drift = _palette_into_helpers(canon["FAMILY"])
    eb.new_scene()

    nose = canon["NOSE_Z"]
    z = nose
    overlap = 0.12
    hull_end = nose
    truss_span = None
    for mod in canon["MODULES"]:
        length, radius = mod["length"], mod["radius"]
        hull_end = z + length
        a = g(0.0, 0.0, z)
        b = g(0.0, 0.0, z + length)
        family = {"barrel": "ceramic_tile", "engine": "engine_metal"}.get(mod["kind"], "machined_alloy")
        if mod["kind"] == "lattice":
            truss_span = (z, z + length)
            # The open truss amidships: rings and longerons and NO skin. The first pass drew the solid
            # hull here as well, which buried the structure inside a closed cylinder and made the whole
            # probe read as one smooth tube. The sheet's probe is visibly see-through along this section.
            for ring in range(6):
                rz = z + length * (ring + 0.5) / 6.0
                _hoop("%s_ring_%d" % (mod["name"], ring), rz, radius * 0.92, 0.045,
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
        elif mod["kind"] == "drum":
            # BOXY, not cylindrical. The sheet's dimension table gives these modules a W and an H where
            # the fore and aft ones get a diameter: computation core and reactor are 2.20 x 2.20,
            # payload and storage 2.10 x 2.10. Those are exactly twice the canon radii, so the shape was
            # always implied by the data -- the model simply drew every module as a tube.
            #
            # It matters beyond silhouette: flat faces are what body-mounted radiators mount on, and the
            # boxy modules are precisely the heat producers and their neighbours.
            _frame_box(mod["name"], z, length, radius, family)
            if mod["name"] in ("reactor_module", "computation_core"):
                _radiator_faces(mod["name"], z, length, radius)
        else:
            eb.rod(mod["name"], a, b, radius, family, sides=20)
            _greeble(mod["name"], z, length, radius)
        # A collar at every joint: the sheet's probe is a stack of segments, not a single extrusion.
        _ring("%s_collar" % mod["name"], z + length - overlap * 0.5, 0.16, radius * 1.10,
              "steel_joint")
        z += length - overlap

    # Radio dish on its mast, above the computation core.
    dish_base = g(0.0, 1.05, nose + 3.4)
    eb.rod("dish_mast", dish_base, (dish_base[0], dish_base[1], dish_base[2] + 1.35), 0.055,
           "machined_alloy")
    # A REFLECTOR, which is a bowl: narrow at the vertex, widening to the rim, opening upward. The first
    # version had the radii the other way round -- widest at the bottom, closing to a point at the top --
    # which is a parasol, not an antenna. It is an easy sign error to make and an obvious one to see.
    dish_r = canon["DISH_DIAMETER_M"] * 0.5
    dish_depth = 0.46
    vertex_z = dish_base[2] + 1.34
    # Enough rings that the steps disappear. A coarse stack reads as a staircase; the silhouette has to
    # be a curve. r proportional to sqrt(depth) is the parabola, so the rings crowd near the rim.
    rings = 18
    for i in range(rings):
        t = i / float(rings - 1)
        eb.disc("dish_ring_%02d" % i, (dish_base[0], dish_base[1], vertex_z + t * dish_depth),
                dish_r * math.sqrt(t), 0.028, "blasted_panel", sides=28)

    # The feed horn sits at the FOCUS, above the mouth of the bowl, on a tripod off the rim -- which is
    # what makes it read as a receiving antenna rather than a decorated plate. For a paraboloid,
    # f = D^2 / (16 * depth), measured up from the vertex.
    focal = (canon["DISH_DIAMETER_M"] ** 2) / (16.0 * dish_depth)
    feed = (dish_base[0], dish_base[1], vertex_z + focal)
    eb.disc("dish_feed_horn", feed, 0.12, 0.20, "bronze_accent", sides=10)
    eb.disc("dish_vertex_hub", (dish_base[0], dish_base[1], vertex_z - 0.04), 0.18, 0.12, "steel_joint")
    rim_z = vertex_z + dish_depth
    for i in range(3):
        a = math.tau * i / 3.0
        rim = (dish_base[0] + math.cos(a) * dish_r * 0.94,
               dish_base[1] + math.sin(a) * dish_r * 0.94,
               rim_z)
        eb.rod("dish_strut_%d" % i, rim, feed, 0.022, "machined_alloy", sides=4)
        # A rib from the rim down to the vertex hub, on the back of the dish, carrying the load into the
        # mast rather than leaving the reflector floating on its edge.
        eb.rod("dish_rib_%d" % i, rim, (dish_base[0], dish_base[1], vertex_z - 0.04), 0.020,
               "machined_alloy", sides=4)

    # TWO arrays, top and bottom, mounted on the central truss. Sheet DSRP-01 item 6 is explicit:
    # "RADIATOR ARRAY ASSEMBLIES (x2) ... FOLDING SEGMENT ARRAY (TOP AND BOTTOM)", and key design note 2
    # says they mount to the central truss and deploy after launch.
    #
    # Two, vertically, is also the only arrangement whose arithmetic closes. Each array lies in the plane
    # containing the body axis and its own mount direction, so it stands up and aft from a short pylon.
    # The hull is 1.05 m in radius, the pylon 0.10 m, and the array's half-width is 4.40 / 2 = 2.20 m:
    #
    #     (1.05 + 0.10 + 2.20) * 2  =  6.70 m   exactly the sheet's MAXIMUM HEIGHT
    #
    # So the 6.70 m figure IS the radiator span, which means the arrays reach it, which means they are
    # vertical. A horizontal pair would come nowhere near it. That is the drawing checking itself.
    truss_z = (truss_span[0] + truss_span[1]) * 0.5 if truss_span else 0.0
    for tag, gy, out in (("solar_wing_dorsal", 1.05, (0.0, 0.0, 1.0)),
                         ("solar_wing_ventral", -1.05, (0.0, 0.0, -1.0))):
        _solar_wing(canon, tag, g(0.0, gy, truss_z), out)

    # Four manipulators clustered forward and splayed ahead of the nose -- the spider silhouette in the
    # sheet's front view -- plus the shorter sample acquisition arm beneath them.
    arm_z = nose + 2.9
    hull_r = 1.05
    # Stations at 35 degrees off horizontal, not 45. The sheet's probe is 7.80 m across the arms but only
    # 6.70 m tall, so the splay has to be wide and shallow; at 45 degrees an arm adds as much height as
    # width and the envelope cannot hold both.
    for name, deg in (("port_upper", 145.0), ("starboard_upper", 35.0),
                      ("starboard_lower", 325.0), ("port_lower", 215.0)):
        _manipulator(canon, "arm_%s" % name, math.radians(deg), arm_z, hull_r)
    _manipulator(canon, "sample_arm", math.radians(270.0), arm_z + 0.9, hull_r * 0.92,
                 scale=canon["SAMPLE_ARM_M"] / canon["ARM_SEGMENT_M"])

    # Forward optics: the sheet's nose is a large coated aperture, not a blank cap.
    _ring("telescope_aperture", nose + 0.06, 0.10, 0.52, "optics", sides=28)
    _ring("telescope_shroud", nose + 0.20, 0.22, 0.66, "machined_alloy", sides=28)

    boom_root = g(-0.55, 0.45, nose + 0.6)
    boom_tip = g(-1.95, 1.30, nose - 3.60)
    eb.rod("particle_boom", boom_root, boom_tip, 0.035, "machined_alloy", sides=6)
    eb.sphere("particle_sensor", boom_tip, 0.11, "bronze_accent")

    # Primary engine, sheet DSRP-01 item 10: a bell nozzle 1.60 m across the exit plane, not the plain
    # cylinder that stood here. A rocket engine's silhouette is the flare -- chamber, a hard pinch at the
    # throat, then a bell that opens fast and straightens. A tube of constant radius reads as a tank.
    exit_r = canon["ENGINE_DIAMETER_M"] * 0.5
    throat_r = exit_r * 0.26
    chamber_r = exit_r * 0.44
    mount_z = hull_end - 0.10
    chamber_len, bell_len = 0.52, 1.18
    throat_z = mount_z + chamber_len

    # The aft skirt, tapering the 2.10 m hull down to the chamber. Without it the bell sits flush against
    # a full-width tube and reads as a stub however correct its own diameter is -- an engine reads by
    # CONTRAST with what it is bolted to, which is why the sheet necks the propulsion module down first.
    skirt_len = 0.46
    skirt_steps = 7
    for i in range(skirt_steps):
        t = i / float(skirt_steps - 1)
        _ring("engine_skirt_%d" % i, mount_z - skirt_len + t * skirt_len,
              skirt_len / skirt_steps * 1.4, 1.05 + (chamber_r * 1.30 - 1.05) * t,
              "machined_alloy", sides=24)

    eb.rod("engine_chamber", g(0.0, 0.0, mount_z), g(0.0, 0.0, throat_z), chamber_r,
           "machined_alloy", sides=20)
    _ring("engine_injector_flange", mount_z + 0.05, 0.11, chamber_r * 1.28, "steel_joint")
    _ring("engine_throat", throat_z, 0.10, throat_r * 1.18, "engine_metal", sides=24)

    # The flare. r grows as t**0.55, so most of the opening happens just past the throat and the last
    # third is nearly parallel -- which is what makes a bell look like a bell rather than a cone.
    steps = 22
    for i in range(steps):
        t = (i + 1) / float(steps)
        r = throat_r + (exit_r - throat_r) * (t ** 0.55)
        _ring("engine_bell_%02d" % i, throat_z + t * bell_len, bell_len / steps * 1.35, r,
              "engine_metal", sides=28)
    _ring("engine_exit_lip", throat_z + bell_len, 0.08, exit_r * 1.05, "steel_joint", sides=28)
    # Cooling hoops banding the bell, as the drawing shows: a bare cone has no scale, a banded one does.
    for pct in (28, 52, 78):
        t = pct / 100.0
        r = throat_r + (exit_r - throat_r) * (t ** 0.55)
        _ring("engine_hoop_%d" % pct, throat_z + t * bell_len, 0.05, r * 1.06, "bronze_accent",
              sides=28)

    # Thrust structure carrying the chamber into the propulsion module, and the attitude thruster ring.
    for i in range(6):
        a = math.tau * i / 6.0
        eb.rod("engine_thrust_strut_%d" % i,
               g(math.cos(a) * 0.88, math.sin(a) * 0.88, mount_z - 0.52),
               g(math.cos(a) * chamber_r * 0.92, math.sin(a) * chamber_r * 0.92, mount_z + 0.22),
               0.05, "machined_alloy", sides=4)
        b = a + 0.52
        eb.rod("engine_rcs_%d" % i,
               g(math.cos(b) * 1.00, math.sin(b) * 1.00, mount_z - 0.82),
               g(math.cos(b) * 1.20, math.sin(b) * 1.20, mount_z - 0.66),
               0.075, "bronze_accent", sides=6)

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

    # A reference assembly that silently stops matching the sheet is worse than none, so every dimension
    # the sheet actually calls out is checked, not just the length. Height was 8.15 m against a stated
    # 6.70 m envelope before this existed, and nothing said so -- it just looked plausible.
    #
    # The envelope is a CEILING: a part may sit inside it, but nothing may stick out past it.
    envelope = (
        ("hull length", measured["hull_length_m"], canon["LENGTH_M"], 0.35, "about"),
        ("height", measured["height_m"], canon["MAX_HEIGHT_M"], 0.30, "ceiling"),
        ("deployed width", measured["width_m"], canon["DEPLOYED_WIDTH_M"], 0.30, "ceiling"),
    )
    failed = []
    for name, got, want, slack, kind in envelope:
        over = (got - want) > slack if kind == "ceiling" else abs(got - want) > slack
        print("%-15s %6.2f m   canon %5.2f m   %s" % (name, got, want, "OVER" if over else "ok"))
        if over:
            failed.append("%s %.2f m against %.2f m" % (name, got, want))
    if failed:
        print("MISMATCH: " + "; ".join(failed))
        return 1

    out.mkdir(parents=True, exist_ok=True)
    blend = out / "probe_reference.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend))
    print("WROTE %s" % blend)
    return 0


if __name__ == "__main__":
    sys.exit(main())
