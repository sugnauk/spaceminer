"""Rustbanner faction ships (scavenger clans, concept sheet factions_d.png).
Run from the repo root:

    python3 art/voxel/pipeline/rustbanner.py [name ...] [--fast]

--fast skips the Blender .blend and preview render. Everything faces +x;
port (+y) carries the red lamp, starboard (-y) the green, white at the tail.
Colour language: patched dark gunmetal / rust hulls with olive, ochre and
rust plates, hazard stripes, hanging green cloth banners with ochre chevron
emblems, ochre lattice cranes with hanging crates, mismatched red / blue /
green containers, green emissive thrusters and lit ports.

  vx_rust_outpost   junk-built scavenger station: pad, cranes, crates, banners

The ships themselves are in fine_rust.py.

Anchors: engine (one per bell, rear face), muzzle (weapon tips), lights
(red port, green starboard, white tail); outpost: lights, dock.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
import lived_in  # noqa: E402
import kit_ships as K  # noqa: E402
import kit_hulls as H  # noqa: E402
import kit_hulls_t45 as C  # noqa: E402
import kit_rust as R  # noqa: E402
from kit_hulls import blk, rect  # noqa: E402


def wedge(m, pts, z0, z1, mat, **kw):
    m.polygon(pts, z0, z1 - 0.01, mat, **kw)
    return C.poly2d(m, pts)


# ------------------------------------------------------------------ outpost


def outpost():
    m = V.Model(70, 64, 32)
    x, y = m.xy()
    # junk-built main platform: overlapping plates at different heights
    wedge(m, [(-24, -22), (14, -26), (26, -14), (26, 18), (8, 26), (-22, 24), (-28, 4)], 0, 4, "gunmetal")
    R.plate(m, -24, 4, -22, 24, 3, 7, base="hazard_k", seed=71)
    R.plate(m, 2, 26, -24, 2, 3, 6, base="olive2", seed=72)
    R.plate(m, 2, 24, 2, 24, 3, 8, base="rusty", seed=73)
    R.skin(m, -30, 30, seed=74, ports=(4,), hazard_rows=(2,), hazard_x=(-30, 0))
    # landing pad (starboard fore)
    px, py, pr = 14, -12, 10
    rr = np.hypot(x - px, y - py)
    m.cylinder((px, py, 6), pr, 2.0, "z", "gunmetal")
    m.paint_top(rr < pr - 0.5, "deck2")
    a = np.arctan2(y - py, x - px)
    hz = (rr < pr - 0.6) & (rr >= pr - 2.0)
    m.paint_top(hz & (np.mod(np.floor(a / 0.3), 2) == 0), "hazard")
    m.paint_top(hz & (np.mod(np.floor(a / 0.3), 2) == 1), "hazard_k")
    m.paint_top((rr < 4.5) & (rr >= 3.6), "ochre")
    m.paint_top((np.abs(x - px) < 0.6) & (rr < 3.6), "ochre")
    m.paint_top((np.abs(y - py) < 0.6) & (rr < 3.6), "ochre")
    for k in range(8):
        aa = k * np.pi / 4
        K.paint(m, px + (pr - 0.5) * np.cos(aa), py + (pr - 0.5) * np.sin(aa), "green_glow")
    m.anchor("dock", px, py)
    # hab block with green windows, draped banner and a salvage dish
    R.plate(m, -20, -2, 4, 20, 6, 17, base="olive2", seed=75, patch=0.7, under=None)
    R.plate(m, -16, -6, 7, 16, 16, 21, base="rusty", seed=76, patch=0.6, under=None)
    R.skin(m, -20, -2, seed=77, ports=(10, 13), port_step=2, only=("olive2", "dark", "rusty"))
    R.banner(m, -16, -8, -1, 14, 4.4, drop=7, seed=78)
    R.dish(m, -11, 11.5, 21, r=3.5)
    H.mast(m, -14.5, 14.5, 21, 6, lamp="green_glow", bars=((3, 1),), mat="steel2")
    # spherical olive tanks (port fore)
    for (tx, ty) in ((10, 14), (19, 9)):
        m.ellipsoid((tx, ty, 11), (5.0, 5.0, 4.5), "olive")
        m.ellipsoid((tx, ty, 11), (5.4, 5.4, 0.9), "ochre2")
        K.stack(m, tx, ty, "green_glow")
    # container yard (aft starboard)
    rng = np.random.default_rng(79)
    for ci, x0 in enumerate((-23, -15, -7)):
        for ri, (y0, y1) in enumerate(((-21, -14), (-13, -6))):
            z = 7
            for k in range(1 + int(rng.random() < 0.55)):
                body = R.CRATE_MATS[int(rng.integers(len(R.CRATE_MATS)))]
                R.crate(m, x0, x0 + 7.6, y0, y1, z, z + 5, body=body, seed=ci * 5 + ri + k * 11)
                z += 5
    # cranes: one over the yard, one over the pad
    R.crane(m, (-1, -2), (-17, -10), 26, 19, cable=7, crate_size=4, crate_body="red2", seed=80)
    R.crane(m, (24, 2), (22, -18), 24, 17, cable=10, claw=True, seed=81)
    # strut legs / docking arms out to the corners with green lamps
    for (x0, y0, x1, y1) in ((-24, -20, -32, -28), (-22, 22, -31, 29), (24, 16, 31, 27), (6, -24, 4, -31)):
        R.leg(m, x0, y0, x1, y1, 5, 0)
        m.anchor("lights", x1, y1)
    # docking arm (port aft)
    blk(m, -34, -24, 2, 6, 3, 6, "rusty")
    blk(m, -35, -33, 1, 7, 2, 7, "ochre")
    K.paint(m, -34, 4, "green_glow")
    m.anchor("dock", -34, 4)
    # banners on poles and draped over the fore deck edge
    R.banner(m, 6, 12, 1, 20, 25.6, drop=5, seed=82)
    R.banner(m, -4, 2, -1, -16, -23.2, drop=5, seed=83, cloth="ochre", trim="ochre2", emblem="rusty")
    R.flag_pole(m, 0, 8, 7, 9, length=5)
    R.flag_pole(m, -26, -2, 7, 7, length=4)
    K.greebles(m, rect(m, -1, 8, -6, 6), ["rusty", "ochre2", "gunmetal", "olive"], 0.4, seed=84, maxh=2)
    for (lx, ly) in ((25, -2), (-25, 10), (0, 22), (-10, -24)):
        K.stack(m, lx, ly, "steel2")
        K.paint(m, lx, ly, "green_glow")
        m.anchor("lights", lx, ly)
    return m


MODELS = {
    "vx_rust_outpost": outpost,
}


def main(args):
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")]
    for n in names or MODELS:
        m = MODELS[n]()
        lived_in.finish(m, n)
        man = m.export(n, blend=not fast, preview=not fast)
        h = m.heights()
        print("%-18s %dx%dx%d voxels, max h %d, anchors %s" % (
            n, m.sx, m.sy, m.sz, h.max(), {k: len(a) for k, a in man["anchors"].items()}))


if __name__ == "__main__":
    main(sys.argv[1:])
