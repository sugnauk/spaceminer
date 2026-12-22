"""Beltbreaker player-faction warships (concept sheet factions_a): fighter,
gunship, frigate, carrier, battleship and a point-defence turret, in the
player hull style (hulls.py / hulls_t45.py) but darker and more armoured:
white / light-grey plates over gunmetal structure, orange livery bands,
blue thruster bells, blue and amber lit ports. Run from the repo root:

    python3 art/voxel/pipeline/warships.py [name ...] [--fast]

--fast skips the Blender .blend and preview render. Everything faces +x;
port (+y) carries the red lamp, starboard (-y) the green, white at the tail.

  vx_war_pdturret    14 x 14   point-defence turret (base + twin barrel)

The ships themselves are in fine_war.py.

Manifest anchors (game px, sprite-local):
  engine   one per thruster bell, on the rear face
  muzzle   weapon tips (main guns first, at most 8)
  lights   nav lamps: port red, starboard green, white tail
  bays     (carrier) launch points
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
import lived_in  # noqa: E402
import kit_ships as K  # noqa: E402
import kit_hulls as H  # noqa: E402
from kit_hulls import blk, rect  # noqa: E402


# ------------------------------------------------------------- PD turret


def pdturret():
    m = V.Model(14, 14, 9)
    # gunmetal octagonal base, white housing ring, gun block, twin barrels
    m.cylinder((0, 0, 0), 5.3, 2.0, "z", "gunmetal")
    m.cylinder((0, 0, 1), 5.6, 1.0, "z", "gunmetal2")
    m.cylinder((0, 0, 2), 4.4, 2.0, "z", "white")
    x, y = m.xy()
    rr = np.hypot(x, y)
    a = np.arctan2(y, x)
    m.paint_top((rr < 4.4) & (rr > 3.4), "white2")
    m.paint_top((rr < 4.4) & (rr > 3.4) & (np.mod(np.floor(a / (np.pi / 4)), 2) == 0), "orange")
    m.paint_top((rr > 4.6) & (np.mod(np.floor(a / (np.pi / 6)), 2) == 0), "steel2")
    # gun block
    H.armour(m, -3, 3, -2.5, 2.5, 4, 7, under=None)
    K.cut_above(m, rect(m, 1.5, 3, -2.5, 2.5), 6)
    m.paint_top(rect(m, 1.5, 3, -2.5, 2.5), "white2")
    blk(m, -3, -1.5, -2, 2, 7, 8, "gunmetal")
    m.paint_top(rect(m, -1, 1, 1.5, 2.5), "orange")
    K.paint(m, 2.5, -1.5, "lamp_blue")
    for s in (1, -1):
        K.line(m, [(2, 1.0 * s), (6.6, 1.0 * s)], 5, "steel")
        K.v(m, 3.5, 1.0 * s, 5, "gunmetal")
        K.v(m, 5.5, 1.0 * s, 5, "gunmetal2")
        K.v(m, 6.5, 1.0 * s, 5, "ember")
        m.anchor("muzzle", 7.0, 1.0 * s)
    return m


MODELS = {
    "vx_war_pdturret": pdturret,
}


def main(args):
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")]
    for n in names or MODELS:
        m = MODELS[n]()
        lived_in.finish(m, n)
        man = m.export(n, blend=not fast, preview=not fast)
        h = m.heights()
        print("%-20s %dx%dx%d voxels, max h %d, anchors %s" % (
            n, m.sx, m.sy, m.sz, h.max(), {k: len(a) for k, a in man["anchors"].items()}))


if __name__ == "__main__":
    main(sys.argv[1:])
