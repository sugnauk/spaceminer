"""Picture frames for the photos you hang at your base (vx_ph_*).

    python3 art/voxel/pipeline/photo_frames.py [names...]

vx_ph_<look>_<shape>_<s|l>: oak, brass and dark steel; the photo itself is laid
in the opening by godot/src/stations/album.gd, whose SHAPES are these openings.
The large ones have a small brass lamp over them. Half voxels, foot on z = 0,
front on -y, hung like the posters in furnish.py.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import voxlib as V  # noqa: E402
from atelier import model  # noqa: E402

RIM = 3                          # the moulding, cells; album.gd RIM
SHAPES = {                       # the opening, cells: small, large
    "wide": ((26, 15), (56, 32)),
    "pano": ((54, 24), (84, 38)),
    "square": ((22, 22), (36, 36)),
    "tall": ((20, 25), (28, 35)),
}
# outer moulding, its lit top edge, the inner lip, corners
LOOKS = {
    "oak": ("wood_warm2", "wood_warm", "gold", None),
    "brass": ("brass", "gold", "gold2", "gold"),
    "steel": ("gunmetal2", "gunmetal", "steel2", "steel"),
}


def frame(look, w, h, lamp):
    body, top, lip, stud = LOOKS[look]
    W, H = w + RIM * 2, h + RIM * 2
    m = model(W + 4, 18, H + 14)
    x = W / 2
    m.box(-x, -3, 0, x, 1, H, body)
    m.box(-x, -3, H - 1, x, 1, H, top)                       # light catches the upper edge
    m.box(-x + 1, -3, 1, x - 1, -2, H - 1, top)              # a step in the moulding
    m.box(-x + 2, -3, 2, x - 2, -2, H - 2, lip)
    m.box(-x + RIM, -3, RIM, x - RIM, -1, H - RIM, 0)
    m.box(-x + RIM, -1, RIM, x - RIM, 0, H - RIM, "dark")
    if stud:
        for sx in (-x, x - 3):
            for z in (0, H - 3):
                m.box(sx, -4, z, sx + 3, -3, z + 3, stud)
    if lamp:                                                 # high enough to stay clear of the picture from above
        half = max(5, w // 7)
        for ax in (-2, 1):
            m.box(ax, -6, H + 7, ax + 1, 0, H + 8, "brass")
            m.box(ax, -1, H, ax + 1, 0, H + 8, "brass")
        m.box(-half, -7, H + 7, half, -4, H + 9, "brass")
        m.box(-half, -7, H + 8, half, -4, H + 9, "gold")
        m.box(-half + 1, -7, H + 6, half - 1, -5, H + 7, "lamp_amber")
    return m


MODELS = {"vx_ph_%s_%s_%s" % (k, s, "sl"[i]): (k, SHAPES[s][i][0], SHAPES[s][i][1], i == 1) for k in LOOKS for s in SHAPES for i in (0, 1)}


if __name__ == "__main__":
    for n in [a for a in sys.argv[1:] if not a.startswith("--")] or list(MODELS):
        man = frame(*MODELS[n]).export(n, preview=False)
        print(n, man["w"], man["h"])
