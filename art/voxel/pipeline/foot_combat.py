"""Galaxy at Large v0.47 GROUND COMBAT kit: the grenade you throw (the enemies'
own gear is in enemies.py).

Run from the repo root:
    python3 art/voxel/pipeline/foot_combat.py [names...] [--fast]

  vx_foot_grenade      a frag grenade: a ribbed canister with a lit fuse cap.

Same grain as the characters (1.5 world units per voxel); faces +x.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import kit_int as KI  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402


def build_grenade():
    """Ribbed frag canister with a lit cap."""
    m = V.Model(4, 4, 6)
    KI.round_box(m, -2, -2, 0, 2, 2, 4, "olive2")
    m.box(-2, -2, 1, 2, 2, 2, "olive")
    m.box(-1, -1, 4, 1, 1, 5, "gunmetal2")
    K.vox(m, 0.5, 0.5, 5, "lamp_red")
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
