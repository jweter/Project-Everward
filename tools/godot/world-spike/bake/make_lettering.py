#!/usr/bin/env python3
"""Draws the onboard computer's own lettering and writes it as a TrueType file.

    pip install fonttools shapely
    python make_lettering.py            # writes ../earned_eye/lettering.surf

Original work made for Everward: every letter is a centre line drawn below and
given one even stroke, like the lettering engraved on instruments. No outline,
metric or file of any other typeface was used. The result keeps a .surf name so
Godot does not try to import it (docs/BAKED_SURFACES.md); interface_theme.gd reads it.
Characters that are not here fall back to the engine's own font.
"""
import math
import os
import sys

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
from shapely.geometry import LineString, Point, Polygon
from shapely.geometry.polygon import orient
from shapely.ops import unary_union

UNITS = 1000
CAP = 700
XH = 520
DESC = -190
STROKE = 94
SIDE = 62


def line(points, closed=False, steps=10):
    """A centre line. A point is (x, y) or (x, y, radius) for a rounded corner."""
    pts = [(p + (0,))[:3] if len(p) == 2 else p for p in points]
    n = len(pts)
    out = []
    for i, (x, y, r) in enumerate(pts):
        if r <= 0 or (not closed and i in (0, n - 1)):
            out.append((x, y))
            continue
        ax, ay, _ = pts[i - 1]
        bx, by, _ = pts[(i + 1) % n]
        la, lb = math.hypot(ax - x, ay - y), math.hypot(bx - x, by - y)
        ua, ub = ((ax - x) / la, (ay - y) / la), ((bx - x) / lb, (by - y) / lb)
        d = min(r, la * 0.5 if closed or i > 1 else la, lb * 0.5 if closed or i < n - 2 else lb)
        p0, p1 = (x + ua[0] * d, y + ua[1] * d), (x + ub[0] * d, y + ub[1] * d)
        for k in range(steps + 1):
            t = k / steps
            # A little squarer than a circle: the control points sit near the corner.
            c0 = (p0[0] + (x - p0[0]) * 0.62, p0[1] + (y - p0[1]) * 0.62)
            c1 = (p1[0] + (x - p1[0]) * 0.62, p1[1] + (y - p1[1]) * 0.62)
            a, b, c, e = (1 - t) ** 3, 3 * t * (1 - t) ** 2, 3 * t * t * (1 - t), t ** 3
            out.append((a * p0[0] + b * c0[0] + c * c1[0] + e * p1[0], a * p0[1] + b * c0[1] + c * c1[1] + e * p1[1]))
    if closed:
        out.append(out[0])
    return out


def build(s):
    """Every glyph as (advance, shape). `s` is the stroke."""
    h = s / 2
    T, B = CAP - h, h          # centre lines of a capital's top and bottom
    X, D = XH - h, DESC + h    # and of a small letter's top and tail
    M = (T + B) / 2 + 8
    glyphs = {}

    def ink(points, closed=False, cap="flat", join="mitre"):
        path = line(points, closed)
        shape = LineString(path).buffer(h, cap_style=cap, join_style=join, mitre_limit=2.6, quad_segs=8)
        return shape

    def put(ch, w, *shapes, left=SIDE, right=SIDE):
        shape = unary_union([x for x in shapes if x is not None])
        glyphs[ch] = (round(w + s + left + right), shape, left + h)

    def dot(x, y, k=0.62):
        r = s * k
        return Polygon([(x - r, y - r), (x + r, y - r), (x + r, y + r), (x - r, y + r)])

    def flat(y0, y1, *polys):
        box = Polygon([(-2000, y0), (3000, y0), (3000, y1), (-2000, y1)])
        return unary_union(polys).intersection(box)

    R = 175
    # Capitals
    W = 410
    put("A", 470, flat(0, CAP, ink([(-h * .2, -40), (235 - 14, CAP + 30)]), ink([(470 + h * .2, -40), (235 + 14, CAP + 30)])), ink([(70, 200), (400, 200)]), left=22, right=22)
    put("B", W, ink([(0, B), (0, T), (W - 25, T, 150), (W - 25, M), (0, M)]), ink([(0, M), (W, M, 160), (W, B, 160), (0, B)]), ink([(0, 0), (0, CAP)]))
    put("C", W, ink([(W, T - 165), (W, T, R), (0, T, R), (0, B, R), (W, B, R), (W, B + 165)]))
    put("D", W + 15, ink([(0, 0), (0, CAP)]), ink([(0, T), (W + 15, T, 205), (W + 15, B, 205), (0, B)]))
    put("E", 345, ink([(345 + h, T), (0, T), (0, B), (345 + h, B)]), ink([(0, M), (315, M)]))
    put("F", 335, ink([(335 + h, T), (0, T), (0, 0)]), ink([(0, M - 15), (305, M - 15)]), right=34)
    put("G", W + 10, ink([(W + 10, T - 150), (W + 10, T, R), (0, T, R), (0, B, R), (W + 10, B, R), (W + 10, M - 20), (225, M - 20)]))
    put("H", W + 5, ink([(0, 0), (0, CAP)]), ink([(W + 5, 0), (W + 5, CAP)]), ink([(0, M), (W + 5, M)]))
    put("I", 0, ink([(0, 0), (0, CAP)]))
    put("J", 300, ink([(300, CAP), (300, B, R), (0, B, R), (0, B + 170)]), left=34)
    put("K", 400, ink([(0, 0), (0, CAP)]), flat(0, CAP, ink([(0, 275), (400, T + 70)]), ink([(155, 395), (425, -50)])), right=20)
    put("L", 325, ink([(0, CAP), (0, B), (325 + h, B)]), right=26)
    put("M", 540, flat(0, CAP, ink([(0, -10), (0, CAP + 10)]), ink([(540, -10), (540, CAP + 10)]), ink([(-6, CAP + 25), (270, 190), (546, CAP + 25)])))
    put("N", W + 20, flat(0, CAP, ink([(0, -10), (0, CAP + 10)]), ink([(W + 20, -10), (W + 20, CAP + 10)]), ink([(-12, CAP + 25), (W + 32, -25)])))
    put("O", W + 40, ink([(0, T, 200), (W + 40, T, 200), (W + 40, B, 200), (0, B, 200)], True))
    put("P", W - 15, ink([(0, 0), (0, CAP)]), ink([(0, T), (W - 15, T, 165), (W - 15, M - 60, 165), (0, M - 60)]), right=40)
    put("Q", W + 40, ink([(0, T, 200), (W + 40, T, 200), (W + 40, B, 200), (0, B, 200)], True), ink([(280, 190), (W + 75, -35)]), right=40)
    put("R", W - 10, ink([(0, 0), (0, CAP)]), ink([(0, T), (W - 15, T, 165), (W - 15, M - 45, 165), (0, M - 45)]), flat(0, CAP, ink([(195, M - 45), (W + 5, -50)])), right=34)
    put("S", W - 10, ink([(W - 10, T - 150), (W - 10, T, 160), (0, T, 160), (0, M, 150), (W - 10, M, 150), (W - 10, B, 160), (0, B, 160), (0, B + 150)]))
    put("T", 430, ink([(-h, T), (430 + h, T)]), ink([(215, 0), (215, T)]), left=30, right=30)
    put("U", W + 5, ink([(0, CAP), (0, B, 190), (W + 5, B, 190), (W + 5, CAP)]))
    put("V", 460, flat(0, CAP, ink([(-12, CAP + 40), (230, -10 + h * .2)]), ink([(472, CAP + 40), (230, -10 + h * .2)])), left=20, right=20)
    put("W", 700, flat(0, CAP, ink([(-12, CAP + 40), (168, 10)]), ink([(168, 10), (350, CAP - 110)]), ink([(350, CAP - 110), (532, 10)]), ink([(712, CAP + 40), (532, 10)])), left=20, right=20)
    put("X", 440, flat(0, CAP, ink([(-22, -40), (462, CAP + 40)]), ink([(462, -40), (-22, CAP + 40)])), left=24, right=24)
    put("Y", 440, flat(0, CAP, ink([(-18, CAP + 40), (220, 290)]), ink([(458, CAP + 40), (220, 290)])), ink([(220, 0), (220, 310)]), left=18, right=18)
    put("Z", 390, ink([(-h + 8, T), (390, T)]), ink([(0, B), (390 + h, B)]), flat(0, CAP, ink([(395, T + 30), (-5, B - 30)])), left=40, right=40)

    # Small letters
    w = 335
    r = 150
    bowl = lambda x0=0, x1=w: ink([(x0, X, r), (x1, X, r), (x1, B, r), (x0, B, r)], True)
    put("o", w + 10, bowl(0, w + 10))
    put("a", w, bowl(), ink([(w, 0), (w, XH)]))
    put("b", w, bowl(), ink([(0, 0), (0, CAP + 20)]))
    put("d", w, bowl(), ink([(w, 0), (w, CAP + 20)]))
    put("p", w, bowl(), ink([(0, DESC), (0, XH)]))
    put("q", w, bowl(), ink([(w, DESC), (w, XH)]))
    put("c", w - 25, ink([(w - 25, X - 120), (w - 25, X, r), (0, X, r), (0, B, r), (w - 25, B, r), (w - 25, B + 120)]), right=46)
    mid = (X + B) / 2
    put("e", w, ink([(0, mid - 4), (w, mid - 4), (w, X, r), (0, X, r), (0, B, r), (w - 8, B, r), (w - 8, B + 95)]))
    put("f", 205, ink([(205 + h, CAP - h + 20), (62, CAP - h + 20, 130), (62, 0)]), ink([(-20, X), (195, X)]), left=30, right=14)
    put("g", w, bowl(), ink([(w, XH), (w, D, r), (12, D, r), (12, D + 45)]))
    put("h", w - 5, ink([(0, 0), (0, CAP + 20)]), ink([(0, X), (w - 5, X, r), (w - 5, 0)]))
    put("n", w - 5, ink([(0, 0), (0, XH)]), ink([(0, X), (w - 5, X, r), (w - 5, 0)]))
    put("m", 560, ink([(0, 0), (0, XH)]), ink([(0, X), (280, X, 125), (280, 0)]), ink([(270, X), (560, X, 125), (560, 0)]))
    put("u", w - 5, ink([(w - 5, 0), (w - 5, XH)]), ink([(0, XH), (0, B, r), (w - 5, B)]))
    put("r", 190, ink([(0, 0), (0, XH)]), ink([(0, X), (190 + h, X)]), right=8)
    put("i", 0, ink([(0, 0), (0, XH)]), dot(0, CAP - 30))
    put("j", 70, ink([(70, XH), (70, D, 90), (-20, D)]), dot(70, CAP - 30), left=20)
    put("l", 70, ink([(0, CAP + 20), (0, B, 90), (70 + h * .6, B)]), right=26)
    put("t", 205, ink([(62, CAP - 50), (62, B, 110), (205 + h * .6, B)]), ink([(-20, X), (200, X)]), left=30, right=24)
    put("k", 310, ink([(0, 0), (0, CAP + 20)]), flat(0, XH, ink([(0, 190), (320, XH + 45)]), ink([(120, 285), (335, -45)])), right=18)
    put("s", w - 40, ink([(w - 40, X - 90), (w - 40, X, 125), (0, X, 125), (0, mid, 118), (w - 40, mid, 118), (w - 40, B, 125), (0, B, 125), (0, B + 90)]))
    put("v", 350, flat(0, XH, ink([(-10, XH + 40), (175, -5)]), ink([(360, XH + 40), (175, -5)])), left=18, right=18)
    put("w", 540, flat(0, XH, ink([(-8, XH + 40), (132, 5)]), ink([(132, 5), (270, XH - 60)]), ink([(270, XH - 60), (408, 5)]), ink([(548, XH + 40), (408, 5)])), left=18, right=18)
    put("x", 330, flat(0, XH, ink([(-20, -40), (350, XH + 40)]), ink([(350, -40), (-20, XH + 40)])), left=22, right=22)
    put("y", 350, flat(DESC, XH, ink([(-10, XH + 40), (180, 5)]), ink([(360, XH + 40), (92, DESC - 60)])), left=18, right=18)
    put("z", 290, ink([(-h + 8, X), (290, X)]), ink([(0, B), (290 + h, B)]), flat(0, XH, ink([(297, X + 30), (-7, B - 30)])), left=38, right=38)

    # Figures: all one width, so a running number does not jump.
    F = 380
    def fig(ch, *shapes, w=F):
        shape = unary_union(shapes)
        x0, _, x1, _ = shape.bounds
        glyphs[ch] = (F + s + 100, shape, (F + s + 100 - (x1 - x0)) / 2 - x0)
    fig("0", ink([(0, T, 180), (F, T, 180), (F, B, 180), (0, B, 180)], True))
    fig("1", ink([(0, T - 135), (165, T), (165, 0)]), ink([(165, 0), (165, CAP)]))
    fig("2", ink([(0, T - 145), (0, T, 165), (F, T, 165), (F, M + 10, 130), (0, B + 60), (0, B), (F + h, B)], join="round"))
    fig("3", ink([(0, T - 120), (0, T, 160), (F - 8, T, 160), (F - 8, M, 150), (110, M)]), ink([(110, M), (F, M, 150), (F, B, 160), (0, B, 160), (0, B + 120)]))
    fig("4", ink([(255, CAP + 20), (0, 190), (F + h, 190)]).intersection(Polygon([(-200, 0), (900, 0), (900, CAP), (-200, CAP)])), ink([(280, 0), (280, 400)]))
    fig("5", ink([(F, T), (15, T), (8, M + 32), (F, M + 32, 170), (F, B, 170), (0, B, 170), (0, B + 110)]))
    fig("6", ink([(F - 10, T - 110), (F - 10, T, 170), (0, T, 180), (0, B, 180), (F, B, 170), (F, M + 25, 160), (0, M + 25)]))
    fig("7", ink([(-h + 6, T), (F, T), (110, -20)]).intersection(Polygon([(-200, 0), (900, 0), (900, CAP), (-200, CAP)])))
    fig("8", ink([(12, T, 150), (F - 12, T, 150), (F - 12, M, 150), (12, M, 150)], True), ink([(0, M, 155), (F, M, 155), (F, B, 160), (0, B, 160)], True))
    fig("9", ink([(10, B + 110), (10, B, 170), (F, B, 180), (F, T, 180), (0, T, 170), (0, M - 25, 160), (F, M - 25)]))

    # Signs
    put(" ", 90, None) if False else None
    glyphs[" "] = (250, None, 0)
    put(".", 0, dot(0, s * .6), left=48, right=48)
    put(",", 0, dot(0, s * .6), ink([(18, s * .5), (-28, -95)]), left=48, right=48)
    put(":", 0, dot(0, s * .6), dot(0, XH - s * .6), left=48, right=48)
    put("-", 190, ink([(0, 285), (190, 285)]), left=44, right=44)
    put("+", 290, ink([(0, 330), (290, 330)]), ink([(145, 185), (145, 475)]), left=50, right=50)
    put("/", 270, ink([(-12, -60), (282, CAP + 40)]), left=20, right=20)
    ring = lambda x, y, a, b: ink([(x, y + b, 80), (x + a, y + b, 80), (x + a, y, 80), (x, y, 80)], True)
    put("%", 520, ring(0, CAP - h - 215, 150, 215), ring(370, h, 150, 215), ink([(90, -20), (430, CAP + 20)]), left=50, right=50)
    put("(", 90, ink([(90, CAP + 50), (0, CAP - 120, 200), (0, 20, 200), (90, -150)]), left=54, right=20)
    put(")", 90, ink([(0, CAP + 50), (90, CAP - 120, 200), (90, 20, 200), (0, -150)]), left=20, right=54)
    put("!", 0, ink([(0, 200), (0, CAP)]), dot(0, s * .6))
    put("?", 320, ink([(0, T - 130), (0, T, 155), (320, T, 155), (320, M + 10, 150), (150, M - 30, 60), (150, 195)]), dot(150, s * .6), left=40, right=40)
    put("'", 0, ink([(0, 480), (0, CAP + 10)]), left=44, right=44)
    put("\u2019", 0, ink([(0, 480), (0, CAP + 10)]), left=44, right=44)
    put("\u00b0", 130, ring(0, CAP - h - 130, 130, 130), left=44, right=44)
    put("\u00d7", 240, ink([(0, 170), (240, 410)]), ink([(240, 170), (0, 410)]), left=46, right=46)
    accent = lambda x, y: ink([(x - 40, y), (x + 60, y + 130)])
    for base, made in (("e", "\u00e9"), ("a", "\u00e1"), ("o", "\u00f3"), ("u", "\u00fa")):
        a, shape, off = glyphs[base]
        glyphs[made] = (a, unary_union([shape, accent(w / 2, XH + 70)]), off)
    return glyphs


def write(path, stroke, name):
    glyphs = build(stroke)
    order = [".notdef"] + ["u%04X" % ord(c) for c in glyphs]
    cmap = {ord(c): "u%04X" % ord(c) for c in glyphs}
    cmap[0xA0] = "u0020"
    drawn, metrics = {}, {}
    empty = TTGlyphPen(None)
    drawn[".notdef"], metrics[".notdef"] = empty.glyph(), (400, 0)
    for c, (advance, shape, shift) in glyphs.items():
        pen = TTGlyphPen(None)
        key = "u%04X" % ord(c)
        left = 0
        if shape is not None:
            shape = shape.simplify(0.6)
            parts = list(shape.geoms) if hasattr(shape, "geoms") else [shape]
            left = round(shape.bounds[0] + shift)
            for poly in parts:
                poly = orient(poly, -1.0)      # TrueType: outside clockwise, holes the other way
                for ring in [poly.exterior, *poly.interiors]:
                    pts = [(round(x + shift), round(y)) for x, y in list(ring.coords)[:-1]]
                    pts = [p for i, p in enumerate(pts) if p != pts[i - 1]]
                    if len(pts) < 3:
                        continue
                    pen.moveTo(pts[0])
                    for p in pts[1:]:
                        pen.lineTo(p)
                    pen.closePath()
        drawn[key] = pen.glyph()
        metrics[key] = (round(advance), left)
    fb = FontBuilder(UNITS, isTTF=True)
    fb.setupGlyphOrder(order)
    fb.setupCharacterMap(cmap)
    fb.setupGlyf(drawn)
    fb.setupHorizontalMetrics(metrics)
    fb.setupHorizontalHeader(ascent=940, descent=-260)
    fb.setupNameTable({"familyName": name, "styleName": "Regular", "uniqueFontIdentifier": name,
                       "fullName": name, "psName": name.replace(" ", ""), "version": "Version 1.0",
                       "copyright": "Made for Everward."})
    fb.setupOS2(sTypoAscender=940, sTypoDescender=-260, usWinAscent=940, usWinDescent=260, sCapHeight=CAP, sxHeight=XH)
    kern(fb, metrics)
    fb.setupPost()
    # The same file every time it is made.
    fb.font["head"].created = fb.font["head"].modified = 0
    fb.font.recalcTimestamp = False
    fb.save(path)


def kern(fb, metrics):
    pairs = {"AV": -55, "VA": -55, "AT": -60, "TA": -60, "AW": -40, "WA": -40, "AY": -60, "YA": -60, "LT": -70, "LV": -70, "LY": -80,
             "To": -60, "Te": -60, "Ta": -60, "Tu": -45, "Tr": -45, "Ty": -45, "Vo": -35, "Ve": -35, "Va": -35, "Yo": -55, "Ye": -55,
             "Ya": -55, "Wo": -25, "We": -25, "Wa": -25, "Fo": -20, "Fa": -25, "Pa": -25, "P.": -80, "F.": -70, "ro": -14, "re": -14,
             "ra": -14, "Ro": -10, "Kn": -10, "ty": -8, "ry": 8, "ov": -8, "ve": -10, "ay": -8}
    from fontTools.feaLib.builder import addOpenTypeFeaturesFromString
    rows = "\n".join("pos u%04X u%04X %d;" % (ord(p[0]), ord(p[1]), v) for p, v in pairs.items())
    addOpenTypeFeaturesFromString(fb.font, "feature kern {\n%s\n} kern;" % rows)


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "earned_eye")
    write(os.path.join(out, "lettering.surf"), STROKE, "Everward Instrument")
