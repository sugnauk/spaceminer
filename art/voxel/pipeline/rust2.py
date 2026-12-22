"""Rustbanner warships, second wave (scavenger clans, concept sheet
factions_d.png). Run from the repo root:

    python3 art/voxel/pipeline/rust2.py [name ...] [--fast]

--fast skips the Blender .blend and preview render. Same colour language as
rustbanner.py: patched gunmetal / rust hulls with olive, ochre and rust
plates, hazard stripes, green cloth banners with ochre chevrons, ochre
lattice cranes with hanging crates, mismatched containers, green thrusters.

  vx_rust_shipyard     scrapyard: cradle with a half-built hull, gantry, junk piles

The ships themselves are in fine_rust.py.

Anchors: engine (one per thruster, rear face), muzzle (weapon tips), lights
(red port, green starboard, white tail); carrier: bays; repair: repair;
shipyard: lights, berth, sparks.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
import lived_in  # noqa: E402
import kit_ships as K  # noqa: E402
import kit_hulls_t45 as C  # noqa: E402
import kit_rust as R  # noqa: E402
import kit_rust2 as R2  # noqa: E402
from kit_hulls import blk, rect  # noqa: E402


def wedge(m, pts, z0, z1, mat, **kw):
    m.polygon(pts, z0, z1 - 0.01, mat, **kw)
    return C.poly2d(m, pts)


# ------------------------------------------------------------------ shipyard


def shipyard():
    m = V.Model(92, 72, 36)
    x, y = m.xy()
    # junk-built platform of overlapping plates (dark, so the hull reads)
    wedge(m, [(-42, -26), (30, -30), (44, -18), (44, 22), (24, 32), (-36, 30), (-44, 8)], 0, 4, "gunmetal")
    R.plate(m, -42, 44, -18, 12, 3, 5, base="gunmetal2", seed=701, patch=0.5)
    R.plate(m, -36, 10, 12, 30, 3, 7, base="hazard_k", seed=702, patch=0.6)
    R.plate(m, 10, 40, 12, 28, 3, 6, base="gunmetal2", seed=703, patch=0.6)
    R.plate(m, -30, 24, -29, -18, 3, 7, base="hazard_k", seed=704, patch=0.6)
    R.skin(m, -46, 46, seed=705, ports=(4,), hazard_rows=(2,), hazard_x=(-46, 0))
    # sunken berth floor with hazard lane edges
    yc = -3.0
    bay = rect(m, -38, 42, yc - 13, yc + 12)
    K.cut_above(m, bay, 3)
    m.paint_top(bay, "deck2")
    lane = bay & ((np.abs(y - (yc - 12)) < 1.0) | (np.abs(y - (yc + 11)) < 1.0))
    m.paint_top(lane, "hazard_k")
    m.paint_top(lane & (np.mod(np.floor(x + m.cx), 4) < 2), "hazard")
    m.paint_top(bay & (np.abs(y - yc) < 0.6) & (np.mod(np.floor(x + m.cx), 6) == 0), "green_glow_dim")
    # cradles
    for xc in (-30, -18, -6, 6, 18, 30):
        R2.cradle(m, xc, yc, 3, 11, 11)
    # half-built salvaged hull: finished bow, skeleton aft
    wedge(m, [(-4, yc - 8), (26, yc - 8), (38, yc - 3), (38, yc + 3), (26, yc + 8), (-4, yc + 8)],
          8, 10, "gunmetal")
    bow = wedge(m, [(-4, yc - 9), (26, yc - 9), (40, yc - 2.5), (40, yc + 2.5), (26, yc + 9), (-4, yc + 9)],
                10, 20, "olive2")
    R.patchwork(m, bow & (m.heights() == 20), seed=706, density=1.4)
    m.paint_top(bow & (x > 33), "ochre")
    K.chevrons(m, 30, yc - 6, 38, yc + 6, yc=yc, period=2)
    R.plate(m, 6, 22, yc - 5, yc + 5, 19, 24, base="rusty", seed=707, patch=0.5, under=None)
    cut = rect(m, 18, 22, yc - 4, yc + 4)
    K.cut_above(m, cut, 23)
    R.windscreen(m, cut)
    R.skin(m, -4, 40, seed=708, ports=(15,), only=("olive2", "gunmetal"), hazard_rows=(11, 12), hazard_x=(-4, 30))
    # unplated end of the bow: dark cavity
    blk(m, -4, -2, yc - 7, yc + 7, 11, 19, "dark")
    R2.ribs(m, -34, -4, yc, 7, 9, 12, step=3, mat="ochre", alt="rusty", sparks=(-29, -20, -11), seed=709)
    # a couple of plates already welded onto the ribs
    blk(m, -14, -7, yc + 7.5, yc + 9, 13, 19, "olive")
    blk(m, -23, -17, yc - 9, yc - 7.5, 12, 18, "rusty")
    # welding arms reaching in from the berth edge
    R2.weld_arm(m, (-24, yc + 13, 5), (-22, yc + 13, 14), (-15, yc + 10, 17), anchor="sparks")
    R2.weld_arm(m, (10, yc - 14, 5), (12, yc - 14, 14), (14, yc - 10, 17), anchor="sparks")
    m.anchor("berth", 2, yc)
    # gantry crane over the skeleton and a lattice crane lifting a plate
    R2.gantry(m, -19, yc - 15, yc + 14, 4, 30, yc + 2, cable=6)
    R.crane(m, (34, -22), (10, -14), 30, 24, cable=6, crate_size=4, crate_body="olive", seed=710)
    R.crane(m, (-38, 22), (-26, 6), 26, 19, cable=12, claw=True, seed=711)
    # junk piles
    R2.junk_pile(m, 26, 22, 13, 7, 6, 8, seed=712)
    R2.junk_pile(m, -10, 22, 10, 6, 7, 7, seed=713)
    R2.junk_pile(m, -30, -24, 8, 5, 7, 6, seed=714, girders=2)
    # control shack with green windows and a dish
    R.plate(m, 30, 42, -30, -18, 6, 14, base="olive2", seed=715, patch=0.7, under=None)
    R.skin(m, 30, 42, seed=716, ports=(10, 11), port_step=2, only=("olive2", "dark"))
    R.dish(m, 36, -24, 14, r=3.0)
    # banners
    R.banner(m, 12, 20, 1, 22, 28.6, drop=5, seed=717)
    R.banner(m, -24, -16, 1, 22, 30.6, drop=5, seed=718, cloth="ochre", trim="ochre2", emblem="rusty")
    R.banner(m, 0, 8, -1, -22, -30, drop=5, seed=719)
    R.flag_pole(m, 42, 10, 5, 10, length=5)
    R.flag_pole(m, -40, -10, 5, 9, length=5)
    R.flag_pole(m, 4, 12, 7, 8, length=4)
    # strut legs with lamps
    for (x0, y0, x1, y1) in ((-40, -24, -44, -33), (-34, 28, -42, 34), (40, 20, 44, 32), (28, -28, 32, -34)):
        R.leg(m, x0, y0, x1, y1, 4, 0)
        m.anchor("lights", x1, y1)
    for (lx, ly) in ((43, -4), (-43, 0), (0, 30), (12, -28)):
        K.stack(m, lx, ly, "steel2")
        K.paint(m, lx, ly, "green_glow")
        m.anchor("lights", lx, ly)
    return m


MODELS = {
    "vx_rust_shipyard": shipyard,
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
