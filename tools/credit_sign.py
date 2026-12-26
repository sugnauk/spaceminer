#!/usr/bin/env python3
"""The credits sign: a bar on three legs, each shorter than the last.

Draws it into the game's three text fonts at U+20A2, so any string can say
"₢%s" % g.fmt(x) (always before the number). Safe to run again: the glyph is
replaced. Afterwards re-import the fonts. Needs `pip install fonttools`.
The advert lettering has its own copy in cells: art/voxel/pipeline/adverts.py
(`credit()`, `python3 adverts.py credit`).

    python3 tools/credit_sign.py
"""
import math
import os

from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont

FONTS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "assets", "fonts")
CODE = 0x20A2
NAME = "credits"
# font file: (height of a capital, stroke, slant in degrees)
FACES = {
    "Rajdhani-Bold.ttf": (643, 80, 0),
    "Rajdhani-SemiBold.ttf": (643, 70, 0),
    "Exo2-Italic.ttf": (690, 92, 9),
}
LEGS = (1.0, 0.84, 0.68)     # how far down each leg reaches
BAR = 0.24                   # middle of the bar, from the top
PITCH = 0.28                 # leg to leg: the gap stays wider than the stroke, so three legs show when tiny
OVER = 0.07                  # the bar's overhang past the outer legs
SIDE, AFTER = 45, 65         # room before the sign, and between it and the number


def outline(cap, stroke):
    """One closed outline, clockwise, in font units from the baseline."""
    legs = [OVER * cap + i * PITCH * cap for i in range(3)]      # left edges
    right = legs[2] + stroke + OVER * cap
    top, low = cap * (1 - BAR) + stroke / 2, cap * (1 - BAR) - stroke / 2
    pts = [(0, low), (0, top)]
    for x in legs:
        pts += [(x, top), (x, cap), (x + stroke, cap), (x + stroke, top)]
    pts += [(right, top), (right, low)]
    for x, reach in reversed(list(zip(legs, LEGS))):
        end = cap * (1 - reach)
        pts += [(x + stroke, low), (x + stroke, end), (x, end), (x, low)]
    return pts


def add(path, cap, stroke, slant):
    f = TTFont(path, recalcTimestamp=False)
    f.ensureDecompiled()
    pts = outline(cap, stroke)
    lean = math.tan(math.radians(slant))
    pen = TTGlyphPen(None)
    left = min(x + y * lean for x, y in pts)
    pts = [(round(SIDE - left + x + y * lean), round(y)) for x, y in pts]
    pen.moveTo(pts[0])
    for p in pts[1:]:
        pen.lineTo(p)
    pen.closePath()
    glyph = pen.glyph()
    order = f.getGlyphOrder()
    if NAME not in order:
        f.setGlyphOrder(order + [NAME])
    f["glyf"][NAME] = glyph
    glyph.recalcBounds(f["glyf"])
    f["hmtx"][NAME] = (glyph.xMax + AFTER, glyph.xMin)
    if "gvar" in f:                       # the sign does not change with the weight
        f["gvar"].variations[NAME] = []
        if "HVAR" in f:                   # widths then come from gvar, which knows the new glyph
            del f["HVAR"]
    for t in f["cmap"].tables:
        if t.isUnicode():
            t.cmap[CODE] = NAME
    f.save(path)
    print(os.path.basename(path), f["hmtx"][NAME])


if __name__ == "__main__":
    for name, how in FACES.items():
        add(os.path.join(FONTS, name), *how)
