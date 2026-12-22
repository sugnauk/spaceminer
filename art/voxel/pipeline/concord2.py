"""Concord warship line, round 2 (concept sheet factions_c), extending
concord.py in the same style: ivory / cream armour (warmed toward ivory2 for
the game shader's cool light), gold trim and ribs, teal emissive windows,
rings and engines, crescent blades, halo rings, spires, shield domes.

    python3 art/voxel/pipeline/concord2.py [name ...] [--fast]

--fast skips the Blender .blend and preview render. Ships face +x; port
(+y) carries the red lamp, starboard (-y) the green, white at the tail.

  vx_concord_shipyard     90x76   oval ring yard, three standing arches,
                                  gold gantries, half-built hull in a teal
                                  construction field

The ships themselves are in fine_concord.py.

Anchors: engine (one per bell, rear face), muzzle (weapon tips),
lights; carrier also bays; shipyard lights, berth, sparks.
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
import kit_concord as Q  # noqa: E402
import kit_concord2 as Q2  # noqa: E402
from kit_hulls import blk, rect  # noqa: E402
from hulls import sym  # noqa: E402


# ---------------------------------------------------------------- shipyard


def shipyard():
    m = V.Model(90, 76, 30)
    x, y = m.xy()
    rr = np.sqrt((x / 42.0) ** 2 + (y / 35.0) ** 2)
    ang = np.arctan2(y / 35.0, x / 42.0)
    # construction field under the berth: teal grid plane with emitter posts
    field = rect(m, -32, 32, -13, 13)
    C.layers(m, field, 0, 1, "teal2")
    fx = np.mod(np.floor(x + m.cx), 6) == 0
    fy = np.mod(np.floor(y + m.cy) + 1, 6) == 0
    m.paint_top(field & (fx | fy), "teal_glow_dim")
    m.paint_top(field & fx & fy, "teal_glow")
    m.paint_top(H.ring(field), "gold2")
    # oval ring frame
    ring = (rr > 0.86) & (rr < 1.0)
    Q.slab(m, ring, 2, 8, "ivory", "gold", under="gunmetal2")
    lane = (rr > 0.9) & (rr < 0.96)
    K.cut_above(m, lane, 7)
    seg = np.mod(np.floor((ang + np.pi) / (2 * np.pi / 64)), 4)
    m.paint_top(lane, "ivory2")
    m.paint_top(lane & (seg == 0), "gold2")
    m.paint_top(lane & (seg == 2), "teal_glow_dim")
    # ring nodes on the diagonals
    for a in (np.pi / 4, 3 * np.pi / 4, -np.pi / 4, -3 * np.pi / 4):
        px, py = 38.5 * np.cos(a), 32 * np.sin(a)
        node = np.hypot(x - px, y - py) < 4.5
        Q.slab(m, node, 1, 10, "ivory", "gold", under="gunmetal2")
        m.paint_top(node & (np.hypot(x - px, y - py) < 2.0), "teal_glow_dim")
        K.paint(m, px, py, "teal_glow")
    # gantry rails along the berth, meeting the ring
    for s in (1, -1):
        Q.plate(m, -35, 35, *sym(s, 15.5, 20), 0, 6)
        m.paint_top(rect(m, -35, 35, *sym(s, 17.2, 18.4)), "gold2")
        Q.lit_walls(m, -35, 35, rows=[3], step=3, seed=90 + s, sides=(s, -s), band=1)
        for k in range(-32, 33, 8):
            K.paint(m, k + 0.5, 17.75 * s, "teal_glow")
    # the half-built hull: finished plated bow, ribbed skeleton aft
    for cx in range(-24, 27, 8):
        blk(m, cx, cx + 2, -4, 4, 1, 3, "gunmetal")              # cradle blocks
    blk(m, -28, 30, -1.5, 1.5, 3, 5, "gunmetal2")               # keel
    Q.pslab(m, [(31, 1), (25, 5.5), (12, 7.5), (4, 7.5), (4, 0)], 3, 12, under="gunmetal2")
    Q.pslab(m, [(24, 0), (20, 3.5), (6, 3.5), (6, 0)], 12, 14)
    Q.channel(m, 8, 20, -1, 1, seed=93)
    Q.lit_walls(m, 4, 31, rows=[6, 9], step=3, seed=92, band=4)
    for s in (1, -1):
        Q.glyph(m, 16, 5.5 * s)
    blk(m, 2, 4, -7.5, 7.5, 3, 12, "gold2")                      # open bulkhead
    blk(m, 3, 4, -5, 5, 5, 11, "teal_glow_dim")
    for xb in range(-26, 2, 4):
        blk(m, xb, xb + 1, -7.5, 7.5, 3, 4, "gold2")              # rib floor
        for s in (1, -1):
            blk(m, xb, xb + 1, *sym(s, 6.5, 7.5), 3, 11, "gold")   # rib sides
            blk(m, xb, xb + 1, *sym(s, 3.5, 7.5), 11, 12, "gold2")  # rib shoulders
    for s in (1, -1):
        blk(m, -14, 2, *sym(s, 6.5, 7.5), 3, 8, "ivory")          # first plates
    blk(m, -10, 2, -6.5, 6.5, 3, 4, "ivory")
    # scanning lines of the construction field over the open frame
    for xb in (-24, -16, -8):
        K.v(m, xb + 2.5, 0, 6, "teal_glow")
    # three standing arches over the berth
    for xa in (-22, 0, 22):
        Q2.overlay(m, lambda t, xa=xa: Q.halo(t, xa, 5, 14.5, 18.5, 3, lean=0.0, seg=14),
                   lambda xx, yy, zz: zz >= 5)
    # gold gantries spanning the rails with welding heads
    for gx in (-11, 11):
        tops = {wy: max(K.top(m, gx - 0.5, wy + 0.5), 4) + 2 for wy in (-6, -2, 2, 6)}
        Q2.girder(m, gx - 1, gx + 1, -16, 16, 14, 17)
        for wy, top in tops.items():
            for z in range(top + 1, 14):
                K.v(m, gx - 0.5, wy + 0.5, z, "gunmetal")
            K.v(m, gx - 0.5, wy + 0.5, top, "teal_glow")
            m.anchor("sparks", gx - 0.5, wy)
    m.anchor("berth", 0, 0)
    # control spire at the stern node of the ring, docking lamps
    Q.spire(m, -39.5, 0.5, 8, 8, r=1.5)
    Q.spire(m, 39.5, 0.5, 8, 4, r=1.0)
    for (lx, ly, core, dim) in ((0.5, 32.5, "lamp_red", "lamp_red_dim"), (0.5, -32.5, "lamp_green", "lamp_green_dim")):
        K.stack(m, lx, ly, "gold2")
        K.glow(m, lx, ly, core, dim)
        m.anchor("lights", lx, ly)
    K.stack(m, -38.5, -5.5, "lamp_white")
    m.anchor("lights", -38.5, -5.5)
    Q2.warm(m, 0.3, tile=(6, 4), seed=7)
    return m


MODELS = {
    "vx_concord_shipyard": shipyard,
}


def main(args):
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")]
    for n in names or MODELS:
        m = MODELS[n]()
        lived_in.finish(m, n)
        man = m.export(n, blend=not fast, preview=not fast)
        h = m.heights()
        print("%-24s %dx%dx%d voxels, max h %d, anchors %s" % (
            n, m.sx, m.sy, m.sz, h.max(), {k: len(a) for k, a in man["anchors"].items()}))


if __name__ == "__main__":
    main(sys.argv[1:])
