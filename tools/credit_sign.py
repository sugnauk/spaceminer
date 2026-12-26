#!/usr/bin/env python3
"""The credits sign: an open box with a long line running up from its right
side and down from its left, and both bars poking out a little.

Draws it into the game's three text fonts at U+20A2, so any string can say
"₢%s" % g.fmt(x) (always before the number). Safe to run again: the glyph is
replaced. Afterwards re-import the fonts. Needs `pip install fonttools`.
The advert lettering has its own copy in cells: art/voxel/pipeline/adverts.py
(`credit()`, `python3 adverts.py credit`).

    python3 tools/credit_sign.py
"""
import os

from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont

FONTS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "assets", "fonts")
CODE = 0x20A2
NAME = "credits"
# font file: height of a capital. The sign stands upright in the slanted font too
FACES = {"Rajdhani-Bold.ttf": 643, "Rajdhani-SemiBold.ttf": 643, "Exo2-Italic.ttf": 690}
# all below in heights of a capital, up from the baseline
UP, ACROSS = 0.175, 0.15     # strokes: as heavy as the numbers
WIDE = 0.58                  # the box
LOW, HIGH = 0.21, 0.79
POKE = 0.10                  # how far a bar sticks out past the box
FOOT, HEAD = -0.14, 1.14     # the long lines reach past the numbers
BEFORE, AFTER = 45, 65       # font units: room before the sign, and between it and the number


def outline():
    """The outer line clockwise, then the hole the other way."""
    u, a, w = UP, ACROSS, WIDE
    outer = [(0, FOOT), (0, LOW), (-POKE, LOW), (-POKE, LOW + a), (0, LOW + a), (0, HIGH),
             (w - u, HIGH), (w - u, HEAD), (w, HEAD), (w, HIGH), (w + POKE, HIGH), (w + POKE, HIGH - a),
             (w, HIGH - a), (w, LOW), (u, LOW), (u, FOOT)]
    hole = [(u, LOW + a), (w - u, LOW + a), (w - u, HIGH - a), (u, HIGH - a)]
    return [outer, hole]


def add(path, cap):
    f = TTFont(path, recalcTimestamp=False)
    f.ensureDecompiled()
    name = f.getBestCmap().get(CODE, NAME)      # the fonts keep no glyph names, so go by the code
    pen = TTGlyphPen(None)
    for ring in outline():
        pts = [(round(BEFORE + (x + POKE) * cap), round(y * cap)) for x, y in ring]
        pen.moveTo(pts[0])
        for p in pts[1:]:
            pen.lineTo(p)
        pen.closePath()
    glyph = pen.glyph()
    order = f.getGlyphOrder()
    if name not in order:
        f.setGlyphOrder(order + [name])
    f["glyf"][name] = glyph
    glyph.recalcBounds(f["glyf"])
    f["hmtx"][name] = (glyph.xMax + AFTER, glyph.xMin)
    if "gvar" in f:                       # the sign does not change with the weight
        f["gvar"].variations[name] = []
        if "HVAR" in f:                   # widths then come from gvar, which knows the new glyph
            del f["HVAR"]
    for t in f["cmap"].tables:
        if t.isUnicode():
            t.cmap[CODE] = name
    f.save(path)
    print(os.path.basename(path), f["hmtx"][name])


if __name__ == "__main__":
    for face, height in FACES.items():
        add(os.path.join(FONTS, face), height)
