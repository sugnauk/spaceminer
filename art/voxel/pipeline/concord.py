"""Concord faction ships and station (concept sheet factions_c): elegant
ivory / cream armour with gold trim and ribs, teal emissive windows,
rings and engines, flat crescent blades, tilted halo rings, spires.

    python3 art/voxel/pipeline/concord.py [name ...] [--fast]

--fast skips the Blender .blend and preview render. Ships face +x; port
(+y) carries the red lamp, starboard (-y) the green, white at the tail.

  vx_concord_outpost    72x72  ring trade station with a central spire

The ships themselves are in fine_concord.py.

Anchors: engine (one per bell, rear face), muzzle (weapon tips), lights;
the outpost has lights and dock.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
import lived_in  # noqa: E402
import kit_ships as K  # noqa: E402
import kit_hulls as H  # noqa: E402
import kit_concord as Q  # noqa: E402


# ---------------------------------------------------------------- outpost


def outpost():
    m = V.Model(72, 72, 40)
    x, y = m.xy()
    rr = np.hypot(x, y)
    ang = np.arctan2(y, x)
    # hub base and spokes
    hub = rr < 9
    Q.slab(m, hub, 4, 13, "ivory", "gold", under="gunmetal2")
    for k in range(4):
        a = k * np.pi / 2
        ca, sa = np.cos(a), np.sin(a)
        u = x * ca + y * sa
        v = -x * sa + y * ca
        spoke = (u > 6) & (u < 27) & (np.abs(v) < 2.6)
        Q.slab(m, spoke, 6, 11, "ivory", "gold", under="gunmetal2")
        m.paint_top(spoke & (np.abs(v) < 0.6) & (np.mod(np.floor(u), 4) == 0), "teal_glow_dim")
    # the ring
    ring = (rr > 25.5) & (rr < 32)
    Q.slab(m, ring, 5, 12, "ivory", "gold", under="gunmetal2")
    lane = (rr > 27.6) & (rr < 29.9)
    K.cut_above(m, lane, 11)
    seg = np.mod(np.floor((ang + np.pi) / (2 * np.pi / 48)), 4)
    m.paint_top(lane, "ivory2")
    m.paint_top(lane & (seg == 0), "gold2")
    m.paint_top(lane & (seg == 2) & (np.abs(rr - 28.75) < 0.7), "teal_glow_dim")
    m.paint_top(ring & ~lane & (np.mod(np.floor((ang + np.pi) / (2 * np.pi / 24)), 2) == 0)
                & (np.mod((ang + np.pi) / (2 * np.pi / 24), 1) < 0.15), "gold2")
    # lit inner / outer ring walls
    zz = np.arange(m.sz)
    wall = ((rr > 25.4) & (rr < 26.6)) | ((rr > 30.9) & (rr < 32))
    for z in (8,):
        lit = wall & (np.mod(np.floor((ang + np.pi) * 26 / np.pi), 3) != 0)
        sel = lit[:, :, None] & (zz == z)[None, None, :] & (m.g != 0)
        m.g[sel] = V.M["teal_glow_dim"]
    # ring modules at the four cardinal points (extend past the ring)
    for k in range(4):
        a = k * np.pi / 2
        ca, sa = np.cos(a), np.sin(a)
        u = x * ca + y * sa
        v = -x * sa + y * ca
        mod = (u > 23) & (u < 35.5) & (np.abs(v) < 4.5)
        K.cut_above(m, mod, 0)
        Q.slab(m, mod, 4, 14, "ivory", "gold", under="gunmetal2")
        m.paint_top(mod & (np.abs(v) < 1.6) & (np.abs(u - 29) < 1.6), "teal_glow_dim")
        m.paint_top(mod & (np.abs(v) < 0.6) & (np.abs(u - 29) < 0.6), "teal_glow")
        m.paint_top(mod & (np.abs(u - 33.5) < 0.6) & (np.abs(v) < 3), "ivory2")
        m.paint_top(mod & (np.abs(u - 24.5) < 0.6) & (np.abs(v) < 3), "ivory2")
        m.anchor("dock", 36 * ca, 36 * sa)
    # small teal pods on the ring diagonals
    for k in range(4):
        a = np.pi / 4 + k * np.pi / 2
        px, py = 28.7 * np.cos(a), 28.7 * np.sin(a)
        pod = np.hypot(x - px, y - py) < 2.2
        K.raise_top(m, pod, "gold2", 2)
        m.paint_top(pod & (np.hypot(x - px, y - py) < 1.2), "teal_glow")
    # hub: stepped octagon, teal core ring and the central spire
    hub2 = rr < 6.5
    Q.slab(m, hub2, 13, 17, "ivory", "gold")
    m.paint_top((rr < 8.6) & (rr > 7.0), "teal_glow_dim")
    m.paint_top((rr < 8.6) & (rr > 7.0) & (np.mod(np.floor((ang + np.pi) * 8 / np.pi), 2) == 0), "teal_glow")
    m.paint_top(hub2 & (np.abs(np.sin(4 * ang)) * rr < 0.6) & (rr > 2.5), "gold2")
    Q.spire(m, 0.5, 0.5, 17, 14, r=2.0)
    for k in range(4):
        a = np.pi / 4 + k * np.pi / 2
        Q.spire(m, 4.6 * np.cos(a), 4.6 * np.sin(a), 17, 4, r=0.7, glow=False)
    # masts on the module tips
    for k in range(4):
        a = k * np.pi / 2
        H.mast(m, 34.5 * np.cos(a), 34.5 * np.sin(a), 14, 3, lamp=None, bars=())
        K.v(m, 34.5 * np.cos(a), 34.5 * np.sin(a), 17, "gold")
    # lights: red port (+y), green starboard (-y), white aft (-x)
    for (lx, ly, core, dim) in ((0.5, 34.5, "lamp_red", "lamp_red_dim"), (0.5, -34.5, "lamp_green", "lamp_green_dim"),
                                (-34.5, 0.5, "lamp_white", "lamp_white")):
        K.stack(m, lx, ly, core)
        m.anchor("lights", lx, ly)
    return m


MODELS = {
    "vx_concord_outpost": outpost,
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
