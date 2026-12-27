"""Galaxy at Large v0.47 GROUND COMBAT kit: the grenade you throw (the enemies'
own gear is in enemies.py).

Run from the repo root:
    python3 art/voxel/pipeline/foot_combat.py [names...] [--fast]

  vx_foot_grenade      a frag grenade: a cast iron pineapple with a red cap.

Fine voxels (finer.py), half the characters' grain; faces +x. The other
throwables in the air (boosts.py, boosts_regions.py) use blank() and lever().
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from finer import V  # noqa: E402

TAU = 2 * np.pi


def blank():
    """The space a throwable fills in the air, about a hand across."""
    m = V.Model(7, 6, 8)
    m.soft = False
    X, Y, Z = np.broadcast_arrays(*m._grid())
    return m, X, Y, Z, np.hypot(X, Y), np.arctan2(Y, X) / TAU


def lever(m, z, down=3.0, r=0.8, mat="steel"):
    """Its neck, the spoon down one side and the ring on the other."""
    m.cylinder((0, 0, z), r, 1.0, "z", "gunmetal2")
    m.box(-0.5, -0.5, z + 1, 2.9, 0.5, z + 1.5, mat)
    m.box(2.5, -0.5, z + 1 - down, 3, 0.5, z + 1.5, mat)
    m.box(-0.5, 0.5, z + 0.5, 0, 1.5, z + 1, "brass")
    m.box(-0.5, 1.5, z - 0.5, 0, 2, z + 0.5, "brass")


def build_grenade():
    """A cast iron pineapple with a red cap."""
    m, X, Y, Z, r, a = blank()
    body = (r / 2.35) ** 2 + ((Z - 2.6) / 2.8) ** 2 < 1
    m.fill(body, "olive")
    m.fill(body & ((np.mod(a * 8, 1) < 0.28) | (np.abs(np.mod(Z, 1.5) - 0.25) < 0.26)), "olive2")
    lever(m, 5)
    m.box(-0.5, -0.5, 6.5, 0.5, 0.5, 7, "lamp_red")
    return m


MODELS = {
    "vx_foot_grenade": build_grenade,
}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
