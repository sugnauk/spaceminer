"""Galaxy at Large v0.47 GROUND COMBAT kit: the gear the new on-foot enemy
types carry and the grenade you throw.

Run from the repo root:
    python3 art/voxel/pipeline/foot_combat.py [names...] [--fast]

  vx_foot_riot_shield  the heavy's riot shield: a tall slab of plate with a
                       vision slit, a hazard rim and a handle. The game draws
                       it in front of the heavy, turned to where it faces
                       (+x), so shots from the front spark off it.
  vx_foot_drone        a hostile combat drone: a flat four-rotor frame round
                       a gun pod with one red eye, a glow underneath. Hovers.
  vx_foot_grenade      a frag grenade: a ribbed canister with a lit fuse cap.

Same grain as the characters (1.5 world units per voxel); each faces +x.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import kit_int as KI  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402


def build_riot_shield():
    """Tall plate shield held upright, its face towards +x."""
    m = V.Model(4, 14, 18)
    m.box(-1, -6, 1, 1, 6, 17, "steel2")                 # the plate
    m.box(1, -6, 1, 2, 6, 17, "gunmetal")                # face plate
    m.box(1, -6, 1, 2, -5, 17, "hazard")                 # hazard rim
    m.box(1, 5, 1, 2, 6, 17, "hazard")
    m.box(1, -6, 16, 2, 6, 17, "hazard")
    m.box(1, -3, 12, 2, 3, 13, "window")                 # vision slit
    m.box(1, -4, 5, 2, 4, 6, "lamp_red_dim")             # warning strip
    m.box(-2, -1, 8, -1, 1, 11, "gunmetal2")             # handle at the back
    return m


def build_drone():
    """Four-rotor combat drone round a gun pod, one red eye forward."""
    m = V.Model(14, 14, 8)
    m.box(-3, -3, 2, 3, 3, 5, "gunmetal")                # body
    m.box(-2, -2, 5, 2, 2, 6, "steel2")                  # top cap
    m.box(3, -1, 3, 6, 1, 4, "gunmetal2")                # gun barrel
    K.vox(m, 3.5, 0.5, 4, "lamp_red")                    # eye
    for a in (math.pi / 4, 3 * math.pi / 4, 5 * math.pi / 4, 7 * math.pi / 4):
        ux, uy = math.cos(a), math.sin(a)
        for k in range(2, 5):
            K.vox(m, ux * k, uy * k, 4, "steel")         # arms
        cx, cy = ux * 5.0, uy * 5.0
        m.cylinder((cx, cy, 4.0), 1.8, 1.0, "z", "dark")  # rotor disc
        K.vox(m, cx, cy, 5, "steel2")                    # hub
    m.box(-1, -1, 1, 1, 1, 2, "red_glow")                # glow underneath
    m.extra["hover"] = True
    return m


def build_grenade():
    """Ribbed frag canister with a lit cap."""
    m = V.Model(4, 4, 6)
    KI.round_box(m, -2, -2, 0, 2, 2, 4, "olive2")
    m.box(-2, -2, 1, 2, 2, 2, "olive")
    m.box(-1, -1, 4, 1, 1, 5, "gunmetal2")
    K.vox(m, 0.5, 0.5, 5, "lamp_red")
    return m


MODELS = {
    "vx_foot_riot_shield": build_riot_shield,
    "vx_foot_drone": build_drone,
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
