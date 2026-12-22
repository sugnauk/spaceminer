"""Vharr faction warships (enemy), after concept sheet factions_b.png.
Run from the repo root:

    python3 art/voxel/pipeline/vharr.py [name ...] [--fast]

--fast skips the Blender .blend and preview render. Everything faces +x.
Colour language: deep red armour plates (red / red2) with dark seams over
near-black structure (gunmetal2 / dark / red_dark), curved blade claws and
raked spine blades, glowing red slits, grills and engine bells (red_glow),
red beam lances.

  vx_vharr_outpost   hive fortress: ring of inward-curving blades, red core

The ships themselves are in fine_vharr.py.

Anchors: engine (one per bell, rear face), muzzle (weapon tips), lights (red
glow points); outpost: lights, dock, core.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
import lived_in  # noqa: E402
import kit_ships as K  # noqa: E402
import kit_hulls as H  # noqa: E402
import kit_vharr as X  # noqa: E402
from kit_hulls import rect  # noqa: E402


# ---------------------------------------------------------------- outpost


def outpost():
    m = V.Model(70, 70, 36)
    x, y = m.xy()
    rr = np.hypot(x, y)
    a = np.arctan2(y, x)
    # octagonal base platform
    oct_ = [(24 * np.cos(k * np.pi / 4 + np.pi / 8), 24 * np.sin(k * np.pi / 4 + np.pi / 8)) for k in range(8)]
    X.slab(m, oct_, 0, 6, "gunmetal2", rim="dark")
    sect = np.mod(np.floor((a + np.pi) / (np.pi / 4)), 2) == 0
    m.paint_top((rr > 15) & (rr < 22) & sect, "red")
    m.paint_top((rr > 15) & (rr < 22) & ~sect, "gunmetal")
    m.paint_top((np.abs(rr - 15.5) < 0.6) | (np.abs(rr - 22.2) < 0.5), "red_dark")
    # radial seams
    m.paint_top((rr > 15) & (rr < 23) & (np.mod(a + np.pi, np.pi / 4) < 0.05), "dark")
    # stepped hive tiers
    for (r, z0, z1, top) in ((15, 6, 11, "gunmetal"), (10.5, 11, 16, "red"), (6.5, 16, 21, "gunmetal")):
        poly = [(r * np.cos(k * np.pi / 4 + np.pi / 8), r * np.sin(k * np.pi / 4 + np.pi / 8)) for k in range(8)]
        X.slab(m, poly, z0, z1, "gunmetal2", top=top, rim="red_dark")
    m.paint_top((rr > 11) & (rr < 14) & (np.mod(np.floor((a + np.pi) / (np.pi / 12)), 3) == 0), "red_glow_dim")
    # glowing core eye on the summit
    X.eye(m, 0, 0, 21, 6.5, rings=3)
    m.anchor("core", 0, 0)
    # ring of inward-curving blades (rise from the rim, hook over the core)
    nb = 6
    for k in range(nb):
        a0 = k * 2 * np.pi / nb + np.pi / 6
        pts = []
        for (r, da, z) in ((22, 0.0, 4), (34, 0.18, 15), (24, 0.36, 28), (11, 0.42, 31)):
            pts.append((r * np.cos(a0 + da), r * np.sin(a0 + da), z))
        X.sweep(m, pts, (3.4, 3.4, 2.0), (0.6, 0.6, 0.6), mode="flat", seg=6, glow="red_glow_dim",
                glow_every=4, power=0.9)
    # short outward spikes along the rim between the blades
    for k in range(12):
        aa = k * 2 * np.pi / 12
        c, s_ = np.cos(aa), np.sin(aa)
        X.claw(m, (21 * c, 21 * s_, 3), (26 * c, 26 * s_, 3), (31 * c - 2 * s_, 31 * s_ + 2 * c, 2),
               w=(1.6, 0.5), h=(1.0, 0.5), seg=0)
    # glowing slits on tier walls (all around)
    xg, yg, zg = m._grid()
    rg = np.hypot(xg, yg)
    ag = np.arctan2(yg, xg)
    shell = (m.g == V.M["gunmetal2"]) & (np.mod(np.floor((ag + np.pi) / (np.pi / 16)), 2) == 0)
    edge = np.zeros_like(shell)
    occ = m.g != 0
    for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        nb_ = np.roll(occ, d, (0, 1))
        edge |= ~nb_
    m.fill(shell & edge & ((np.floor(zg) == 3) | (np.floor(zg) == 8) | (np.floor(zg) == 13) | (np.floor(zg) == 18)),
           "red_glow_dim")
    # docking arm on +x
    X.slab(m, [(20, -3.5), (34, -3), (34, 3), (20, 3.5)], 1, 5, "gunmetal2", top="red", rim="red2")
    for s in (1, -1):
        X.claw(m, (30, 3 * s, 3), (35, 7 * s, 3), (34.5, 3.5 * s, 4), w=(1.0, 0.5), h=(0.8, 0.5), seg=0)
        K.stack(m, 33.5, 2.5 * s, "red_glow")
    m.paint_top(rect(m, 22, 33, -1, 1) & H.grid_mod(m, "x", 3), "red_glow_dim")
    m.anchor("dock", 34, 0)
    # beacon lamps
    for k in range(4):
        aa = k * np.pi / 2 + np.pi / 4
        X.lamp(m, 19 * np.cos(aa), 19 * np.sin(aa))
    X.lamp(m, 0, 0, None, anchor=True)
    return m


MODELS = {
    "vx_vharr_outpost": outpost,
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
