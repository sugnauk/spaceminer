"""What a siege does to the motherships and war bases (voxel): the hulls torn
apart, and where the parts you shoot off them stand. Run from the repo root,
after motherships.py or warbases.py (they write the json without the seats):

    python3 art/voxel/pipeline/mother_wrecks.py [mother_concord warbase_rust ...]

vx_<model>_brk_0..7  the same eight pieces torn off each other, decks open
vx_<model>.json      gains "siege": guns, shields and vents, each [x, y, z] in
                     world units from the middle (y down, z up from the keel)
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import motherships  # noqa: E402
import voxlib as V  # noqa: E402
import warbases  # noqa: E402

# About where each part goes, in voxels from the middle (x to the bow, y up);
# seat() then looks round there for level ground. Batteries go over the big
# turrets the hull already has.
SEATS = {
    "mother_concord": {"guns": [(-303, 122), (-140, 122), (25, 110), (-300, -125), (-135, -125), (30, -120)],
                       "shields": [(-350, 62), (-60, -68), (190, 78)], "vents": [(-352, 0), (-255, -72), (60, 66)]},
    "mother_vharr": {"guns": [(-245, 85), (-110, 90), (25, 85), (-245, -90), (-110, -90), (30, -85)],
                     "shields": [(-320, 0), (-40, 0), (220, -85)], "vents": [(-370, 0), (-170, -45), (60, -50)]},
    "mother_rust": {"guns": [(-275, 135), (40, 150), (315, 100), (300, -55), (-250, -162), (-60, -162)],
                    "shields": [(-300, 5), (85, 98), (380, 20)], "vents": [(-425, 5), (-150, 5), (120, 5)]},
    "warbase_concord": {"guns": [(-285, 120), (30, 120), (190, 72), (-285, -52), (-130, -137), (25, -112)],
                        "shields": [(110, 72), (385, -85), (-350, -72)], "vents": [(-410, 20), (-230, -90), (-20, -60)]},
    "warbase_vharr": {"guns": [(-60, 130), (120, 160), (330, 110), (-330, -30), (-120, -170), (200, -170)],
                      "shields": [(-290, 60), (20, -90), (280, -100)], "vents": [(-390, 20), (-190, -110), (-30, -30)]},
    "warbase_rust": {"guns": [(-395, 90), (130, 160), (360, 120), (300, -30), (-130, -10), (30, 60)],
                     "shields": [(-370, 8), (110, 30), (330, 60)], "vents": [(-260, 60), (-80, -90), (60, -60)]}}
ROOM = {"guns": 12, "shields": 9, "vents": 9}      # half the ground a part stands on
LOOK = 16


def seat(b, h, cx, cy, r):
    """The most level spot near a place that has hull all under it."""
    best = None
    ox, oy = h.shape[0] // 2, h.shape[1] // 2
    for dx in range(-LOOK, LOOK + 1, 2):
        for dy in range(-LOOK, LOOK + 1, 2):
            i, j = cx + dx + ox, cy + dy + oy
            q = h[max(0, i - r):i + r, max(0, j - r):j + r]
            if q.size < 4 * r * r or (q < 8).any():
                continue
            lo, hi = np.percentile(q, [15, 95])
            cost = hi - lo + 0.25 * np.hypot(dx, dy)
            if best is None or cost < best[0]:
                best = (cost, cx + dx, cy + dy, np.percentile(q, 80))
    if best is None:
        raise SystemExit("no ground for a part at %d, %d" % (cx, cy))
    return [round(best[1] * b.wu, 1), round(-best[2] * b.wu, 1), round(float(best[3]) * b.wu, 1)]


def build(name):
    kind, fleet = name.split("_")
    b = getattr({"mother": motherships, "warbase": warbases}[kind], fleet)()
    h = b.h()
    path = os.path.join(V.OUT, "vx_%s.json" % name)
    with open(path) as f:
        out = json.load(f)
    out["siege"] = {k: [seat(b, h, x, y, ROOM[k]) for x, y in pts] for k, pts in SEATS[name].items()}
    with open(path, "w") as f:
        json.dump(out, f, separators=(",", ":"))
    b.torn(len(fleet) + 3).export("vx_%s_brk" % name)


if __name__ == "__main__":
    for arg in sys.argv[1:] or SEATS:
        build(arg)
