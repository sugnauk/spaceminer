"""Vharr faction warships, second pass (concept sheet factions_b.png).
Run from the repo root:

    python3 art/voxel/pipeline/vharr2.py [name ...] [--fast]

--fast skips the Blender .blend and preview render. Everything faces +x.
Same colour language as vharr.py, with more near-black structure showing:
charcoal hulls (gunmetal / gunmetal2 / dark / red_dark) carrying red armour
accents and red curved blades, glowing red slits and cells, red thrusters.

  vx_vharr_shipyard     hive spawning cradle with a half-grown ship, claws

The ships themselves are in fine_vharr.py.

Anchors: engine (one per bell, rear face), muzzle (weapon tips), lights (red
glow points); carrier also bays; shipyard: lights, berth, sparks.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
import lived_in  # noqa: E402
import kit_ships as K  # noqa: E402
import kit_vharr as X  # noqa: E402
import kit_vharr2 as Y  # noqa: E402
from kit_hulls import blk, rect  # noqa: E402
from kit_hulls_t45 import poly2d, mir  # noqa: E402


def top_mat(m):
    h = m.heights()
    ii, jj = np.nonzero(h)
    t = np.zeros(h.shape, np.uint8)
    t[ii, jj] = m.g[ii, jj, h[ii, jj] - 1]
    return t


def hullpanels(m, seed, region=None, **kw):
    """Charcoal panelling on every plain gunmetal deck (optionally inside a
    region mask)."""
    t = top_mat(m)
    msk = (t == V.M["gunmetal"]) | (t == V.M["gunmetal2"])
    if region is not None:
        msk &= region
    Y.panels(m, msk, seed=seed, **kw)


# --------------------------------------------------------------- shipyard


def shipyard():
    m = V.Model(90, 70, 32)
    x, y = m.xy()
    rr = np.hypot(x + 30, y)
    # cradle bed: long trough, dark floor with a glowing amniotic channel
    X.slab(m, [(-30, -17), (28, -15), (38, -11), (38, 11), (28, 15), (-30, 17)], 0, 4, "gunmetal2",
           top="gunmetal", rim="dark")
    hullpanels(m, 40, lx=(3, 6), ly=(2, 4))
    bed = poly2d(m, [(-26, -11), (28, -9.5), (34, -6), (34, 6), (28, 9.5), (-26, 11)])
    K.cut_above(m, bed, 2)
    m.paint_top(bed, "red_dark")
    m.paint_top(bed & (np.abs(y) < 7.5) & (x < 30), "red_glow_dim")
    m.paint_top(bed & (np.abs(y) < 7.5) & (np.mod(np.floor(x + 100), 5) == 0), "red_dark")
    # hive mass at the rear: stepped organic dome with the reactor eye
    m.ellipsoid((-31, 0, 0), (13, 22, 12), "gunmetal2")
    m.ellipsoid((-33, 0, 0), (10, 15, 17), "gunmetal2")
    a = np.arctan2(y, x + 31)
    h0 = m.heights()
    hive = (rr > 8) & (h0 > 4) & (x < -18)
    m.paint_top(hive, "gunmetal")
    m.paint_top(hive & (np.mod(np.floor((a + np.pi) / (np.pi / 9)), 2) == 0), "gunmetal2")
    m.paint_top(hive & (np.mod(np.floor((a + np.pi) / (np.pi / 9)), 4) == 0) & (rr < 15), "red2")
    m.paint_top(hive & (np.mod(a + np.pi, np.pi / 9) < 0.12), "dark")
    X.eye(m, -34, 0, 15, 5.5, rings=3)
    # brood cells on the hive flanks
    flank = (h0 > 3) & (h0 < 9) & (x < -22) & (np.abs(y) > 12)
    Y.cells(m, flank, w=2, h=2, seed=41, hot_every=6, dark_frac=0.45)
    # the half-grown ship: armoured bow, then a skeleton of rib frames over
    # a glowing womb floor toward the hive
    X.slab(m, [(8, -6), (20, -5.5), (30, -2), (30, 2), (20, 5.5), (8, 6)], 2, 10, "gunmetal2",
           top="gunmetal", rim="dark")
    for s in (1, -1):
        X.plate(m, mir([(10, 2), (19, 2), (26, 1.5), (20, 5), (10, 5.5)], s), "red", rim="red2")
    m.paint_top(rect(m, 10, 27, -0.5, 0.5), "dark")
    K.paint(m, 27, 0, "red_glow")
    blk(m, -20, 8, -1.5, 1.5, 2, 5, "gunmetal2")                 # exposed keel
    blk(m, -20, 8, -0.5, 0.5, 4, 5, "red_glow")
    for rx in (5, 1, -3, -7, -11, -15, -19):
        hw = 6 if rx > -8 else 5
        Y.rib_frame(m, rx, hw, 2, 10 if rx > -8 else 8)
    X.spine(m, 16, 0, 10, 6, 4, base=2.5, thick=0.5, glow="red_glow_dim")
    X.spine(m, 4, 0, 5, 4, 3, base=1.5, thick=0.5)
    # cradle claws: big hooked fingers out from the trough rim, rising and
    # curling back over the growing hull
    for s in (1, -1):
        for (cx, hh, lean) in ((24, 20, 3), (11, 24, 2), (-2, 25, 1), (-14, 21, 0)):
            X.sweep(m, [(cx, 15 * s, 3), (cx + lean, 31 * s, 5), (cx + lean * 2, 30 * s, hh + 2),
                        (cx + lean * 3, 10 * s, hh)],
                    (2.8, 2.8, 1.6), (0.6, 0.6, 0.6), mode="flat", seg=4, side="red_dark", power=0.9,
                    glow="red_glow_dim", glow_every=6)
        # mouth claws hooking forward-in at the cradle entrance
        X.claw(m, (32, 12 * s, 3), (46, 24 * s, 5), (44, 7 * s, 7), w=(2.6, 0.6), h=(1.4, 0.6), seg=4,
               side="red_dark")
        # outer spikes on the hive
        for k, ang in enumerate((1.5, 2.0, 2.5)):
            c, sn = np.cos(ang), np.sin(ang) * s
            X.claw(m, (-31 + 20 * c, 21 * sn, 3), (-31 + 26 * c, 27 * sn, 4),
                   (-31 + 29 * c - 3, 33 * sn, 3), w=(1.8, 0.5), h=(1.0, 0.5), seg=0, side="red_dark")
        # umbilical feeds from the hive to the growing hull
        Y.glow_line(m, [(-20, 7 * s), (-12, 8.5 * s), (0, 8.5 * s), (8, 6.5 * s)], 3,
                    nodes=[(-12, 8.5 * s), (0, 8.5 * s)])
    m.anchor("berth", 4, 0)
    for (sx_, sy_, sz_) in ((5, 5.5, 10), (5, -5.5, 10), (-3, 5.5, 10), (-11, -4.5, 8), (-15, 4.5, 8),
                            (8, 0, 10)):
        K.v(m, sx_, sy_, sz_, "red_glow")
        m.anchor("sparks", sx_, sy_)
    for (lx, ly) in ((44, 7), (44, -7), (37, 0)):
        X.lamp(m, lx, ly)
    for s in (1, -1):
        X.lamp(m, -31 + 29 * np.cos(2.5) - 3, 33 * np.sin(2.5) * s)
    X.slits(m, -30, 38, [1, 2], seed=42, every=5, only=("gunmetal2", "dark"))
    return m


MODELS = {
    "vx_vharr_shipyard": shipyard,
}


def main(args):
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")]
    for n in names or MODELS:
        m = MODELS[n]()
        lived_in.finish(m, n)
        man = m.export(n, blend=not fast, preview=not fast)
        h = m.heights()
        print("%-22s %dx%dx%d voxels, max h %d, anchors %s" % (
            n, m.sx, m.sy, m.sz, h.max(), {k: len(a) for k, a in man["anchors"].items()}))


if __name__ == "__main__":
    main(sys.argv[1:])
