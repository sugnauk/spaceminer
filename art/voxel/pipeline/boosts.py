"""Galaxy at Large BOOSTS: the combat consumables of the consumables floor
(godot/src/onfoot/boosts.gd): stims, throwables and shield cells.

Run from the repo root:
    python3 art/voxel/pipeline/boosts.py [names...] [--fast]

  vx_boost_<key>       the item on its shop stand, its card and your belt:
                       stims rush, redline, ironskin, steady, sidestep; frag, shock,
                       smoke; cell. Fine voxels, the same grid as food.py.
  vx_foot_nade_shock   the shock and smoke grenades in flight, to the grain
  vx_foot_nade_smoke   of vx_foot_grenade (foot_combat.py).

The side you see is -x, with +y on your left.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import food as F  # noqa: E402
import voxlib as V  # noqa: E402
from foot_combat import blank  # noqa: E402
from foot_combat import lever as spoon  # noqa: E402
from food import R, TH, X, Y, Z, box, disc, put, rod  # noqa: E402


def stim(fluid, glow, band, mark):
    """An auto-injector standing in its charging cradle: a lit tube of fluid
    in a steel cage, a thumb button on top and the drug's mark in front."""
    m = F.model()
    disc(m, 0, 0, 8, 0, 1, "dark")
    disc(m, 0, 0, 7.4, 1, 3, "gunmetal2")
    put(m, (R < 7.4) & (R > 6.2) & (Z > 2) & (Z < 3), band)
    disc(m, 0, 0, 4.6, 3, 5, "steel2")
    disc(m, 0, 0, 3.6, 5, 15, fluid)
    put(m, (R < 3.6) & (np.sin(TH * 2 + Z * 0.9) > 0.55) & (Z > 5) & (Z < 14), glow, only_solid=True)
    for k in range(4):                                    # the cage round the tube
        a = math.pi / 4 + k * math.pi / 2
        rod(m, (4.2 * math.cos(a), 4.2 * math.sin(a), 4), (4.2 * math.cos(a), 4.2 * math.sin(a), 16), 0.75, "steel")
    disc(m, 0, 0, 4.8, 9, 10, "steel")
    disc(m, 0, 0, 3.6, 9, 10, fluid)
    disc(m, 0, 0, 5, 15, 18, "white")
    put(m, (R < 5) & (R > 4) & (Z > 16) & (Z < 17), band)
    disc(m, 0, 0, 2.6, 18, 19, "steel2")
    disc(m, 0, 0, 2, 19, 21, band)
    for r, row in enumerate(mark):                        # the mark, on a plate in front
        for c, ch in enumerate(row):
            box(m, -7, 2 - c, 9 - r, -5, 3 - c, 10 - r, "dark" if ch == "." else band)
    return m


def b_rush():
    return stim("helix_cyan", "helix_white", "helix_cyan", ("#.#..", ".#.#.", "..#.#", ".#.#.", "#.#.."))


def b_redline():
    return stim("war_red", "orange", "war_red", ("..#..", ".###.", "#####", "..#..", "..#.."))


def b_ironskin():
    return stim("gold", "opt_yellow", "corv_gold", ("#####", "#####", "#####", ".###.", "..#.."))


def b_steady():
    return stim("leaf3", "atlas_cream", "leaf3", ("..#..", "..#..", "##.##", "..#..", "..#.."))


def b_sidestep():
    return stim("umbra_violet", "ad_lilac", "neon_violet", ("..#..", ".##..", "#####", ".##..", "..#.."))


def lever(m, z, mat="steel"):
    """A grenade's neck, spoon and ring."""
    disc(m, 0, 0, 2.4, z, z + 3, "gunmetal2")
    box(m, -1, -1, z + 2, 6, 1, z + 4, mat)
    box(m, 5, -1, z - 6, 6, 1, z + 3, mat)
    d = np.hypot(Y + 4.4, Z - (z + 1.6))
    put(m, (np.abs(X) < 0.6) & (d < 2.6) & (d > 1.5), "brass", only_empty=True)


# Slake's own four, and the illegal goods, are in drug_packs.py


def b_frag():
    """The frag grenade: a cast iron pineapple with a red cap."""
    m = F.model()
    F.ball(m, 0, 0, 8, 6.4, "olive", h=7.6)
    put(m, ((np.floor(TH * 8 / math.tau) != np.floor((TH + 0.16) * 8 / math.tau)) | (np.floor(Z) % 4 == 0)) & (Z < 15), "olive2", only_solid=True)
    put(m, (np.abs(Z - 8.5) < 1) & (R > 5), "hazard", only_solid=True)
    lever(m, 14)
    disc(m, 0, 0, 1.6, 18, 20, "war_red")
    return m


def b_shock():
    """The shock grenade: two steel shells round a live blue core, prongs
    top and bottom."""
    m = F.model()
    disc(m, 0, 0, 6, 1, 6, "gunmetal")
    disc(m, 0, 0, 4.4, 6, 10, "helix_cyan")
    put(m, (R < 4.4) & (np.sin(TH * 3 + Z * 2) > 0.3) & (Z > 6) & (Z < 10), "helix_white", only_solid=True)
    disc(m, 0, 0, 6, 10, 15, "gunmetal")
    for z in (2, 13):
        put(m, (R < 6) & (R > 5) & (Z > z) & (Z < z + 1), "blue")
    for k in range(6):
        a = k * math.tau / 6
        rod(m, (5.6 * math.cos(a), 5.6 * math.sin(a), 5), (5.6 * math.cos(a), 5.6 * math.sin(a), 11), 0.7, "brass")
    lever(m, 15, "steel2")
    return m


def b_smoke():
    """The smoke grenade: a tall painted can with vents round the top."""
    m = F.model()
    disc(m, 0, 0, 5.4, 0, 16, "helix_white2")
    for z in (0, 15):
        disc(m, 0, 0, 5.9, z, z + 1, "steel2")
    put(m, (R < 5.4) & (Z > 4) & (Z < 8), "teal", only_solid=True)
    put(m, (R < 5.4) & (R > 4) & (Z > 11) & (Z < 13) & (np.floor(TH * 10 / math.tau) % 2 == 0), "dark", only_solid=True)
    lever(m, 16)
    return m


def b_cell():
    """The shield cell: a hexagon battery with a lit window either side and
    the clip that locks it to your helmet's collar."""
    m = F.model()
    hx = np.maximum(np.abs(Y), np.abs(Y) * 0.5 + np.abs(X) * 0.866)
    put(m, (hx < 7.6) & (Z < 2), "gunmetal2")
    put(m, (hx < 6.8) & (Z > 2) & (Z < 14), "white")
    put(m, (hx < 6.8) & (Z > 3) & (Z < 13) & (np.abs(Y) < 3), "helix_cyan", only_solid=True)
    put(m, (hx < 6.8) & (Z > 3) & (Z < 13) & (np.abs(Y) < 3) & (np.floor(Z) % 3 == 0), "blue", only_solid=True)
    put(m, (hx < 7.6) & (Z > 14) & (Z < 16), "gunmetal2")
    put(m, (hx < 7.6) & (hx > 6.4) & (Z > 15) & (Z < 16), "corv_gold")
    for y in (-3, 3):
        rod(m, (0, y, 16), (0, y, 19), 1.0, "brass")
    rod(m, (0, -3, 19), (0, 3, 19), 1.0, "steel")
    return m


# the same in the air, small (foot_combat.py)


def fly_shock():
    m, X, Y, Z, r, a = blank()
    m.cylinder((0, 0, 0), 2.2, 1.9, "z", "gunmetal")
    m.cylinder((0, 0, 1.9), 1.6, 1.3, "z", "helix_cyan")
    m.fill((r < 1.7) & (Z > 1.9) & (Z < 3.2) & (np.mod(a * 3 + Z * 0.5, 1) < 0.4), "helix_white", only_solid=True)
    m.cylinder((0, 0, 3.1), 2.2, 1.9, "z", "gunmetal")
    m.fill((r < 2.3) & (r > 1.6) & ((np.abs(Z - 0.75) < 0.3) | (np.abs(Z - 4.25) < 0.3)), "blue", only_solid=True)
    m.fill((r < 2.3) & (r > 1.7) & (np.mod(a * 6, 1) < 0.3) & (Z > 1.4) & (Z < 3.6), "brass")
    spoon(m, 5, mat="steel2")
    return m


def fly_smoke():
    m, X, Y, Z, r, a = blank()
    m.cylinder((0, 0, 0), 1.9, 5.5, "z", "helix_white2")
    m.fill((r < 2) & (Z > 1.4) & (Z < 2.6), "teal", only_solid=True)
    m.fill((r < 2) & (r > 1.2) & (Z > 3.9) & (Z < 4.6) & (np.mod(a * 6, 1) < 0.5), "dark", only_solid=True)
    m.cylinder((0, 0, 0), 2.1, 0.5, "z", "steel2")
    m.cylinder((0, 0, 5), 2.1, 0.5, "z", "steel2")
    spoon(m, 5.5)
    return m


MODELS = {"vx_boost_" + k[2:]: (lambda k=k, f=f: F._finish(f(), k)) for k, f in list(globals().items()) if k.startswith("b_")}
MODELS["vx_foot_nade_shock"] = fly_shock
MODELS["vx_foot_nade_smoke"] = fly_smoke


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
