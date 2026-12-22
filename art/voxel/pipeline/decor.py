"""Beltbreaker v0.25 SHOPFRONTS of the decor shops: Garden, Lumen, Timber.
The plants, furniture and wall pieces they sell are in furnish.py.

Run from the repo root:
    python3 art/voxel/pipeline/decor.py [names...] [--fast]
--fast skips Blender (.blend + preview renders). Same grid and axes as
interior.py; fronts face -y.
"""
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_lm as KL  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402
from kit_rough import finish  # noqa: E402

M = V.M
line3 = KL.line3


# ================================================================ helpers


def foliage(m, blobs, seed=1, base="banner", hi="olive", lo="olive2", carve=0.16, zmin=0, only_empty=True,
            tip=None, tip_frac=0.0):
    """Leafy crown from ellipsoid blobs, with holes and two-tone dapple; the
    sun-facing tops get the light tone."""
    before = m.g.copy()
    for (c, r) in blobs:
        m.ellipsoid(c, r, base, only_empty=only_empty)
    new = (m.g != before) & (m.g == M[base])
    x, y, z = m._grid()
    noise = np.random.RandomState(seed).rand(*m.g.shape)
    m.g[new & (noise < carve) & (z > zmin)] = 0
    new &= m.g != 0
    m.g[new & (noise > 0.72)] = M[hi]
    m.g[new & (noise < carve + 0.08) & (noise >= carve)] = M[lo]
    # sunlit tops
    h = m.heights()
    rs = np.random.RandomState(seed + 7)
    for (i, j) in zip(*np.nonzero(h)):
        k = h[i, j] - 1
        if new[i, j, k] and rs.rand() < 0.45:
            m.g[i, j, k] = M[hi]
        if tip and new[i, j, k] and rs.rand() < tip_frac:
            m.g[i, j, k] = M[tip]
    return new


# ================================================================ shopfronts
# Same footprint as characters.py build_shopfront (112 x 12 x 46): "orange"
# is the sector livery the game recolours.


def _shopfront_base(m, L):
    m.box(-52, -1, 0, 52, 1, 1, "orange2")
    for x in (-40.5, 0.5, 40.5):
        L.add(m, x, -1.5, 45, "lamp_amber")


def build_shopfront_garden():
    """Garden arch: two timber trellis posts wound with flowering vines,
    planters at their feet and a leafy header beam with a lit sign band."""
    m = V.Model(112, 12, 46)
    L = KL.Lights()
    rnd = random.Random(12)
    for x0 in (-56, 49):
        m.box(x0, -2, 0, x0 + 7, 3, 3, "white2")                    # planter
        m.box(x0 + 1, -1, 3, x0 + 6, 2, 4, "rust2")
        for xx in (x0 + 1, x0 + 5):
            m.box(xx, -1, 3, xx + 1, 1, 40, "rusty")
        for z in range(5, 40, 4):
            m.box(x0 + 1, -1, z, x0 + 6, 1, z + 1, "ochre2")
        # vines spiralling up
        for k in range(70):
            z = rnd.uniform(4, 40)
            x = x0 + rnd.uniform(0, 7)
            y = rnd.choice((-2, -1.5, 1.5))
            K.vox(m, x, y, int(z), rnd.choice(["banner", "banner", "olive", "atlas_green"]))
        for k in range(10):
            K.vox(m, x0 + rnd.uniform(0, 7), -2, int(rnd.uniform(6, 38)), rnd.choice(["war_red", "white", "opt_yellow"]))
    # header: beam and a trough of greenery along the top
    m.box(-56, -2, 38, 56, 2, 42, "rusty")
    m.box(-50, -2.5, 39, 50, -2, 41, "orange")
    for x in range(-48, 48, 6):
        m.box(x, -2.5, 39.5, x + 3, -2, 40.5, "window")
    foliage(m, [((x, 0, 43.5), (4.5, 3.0, 2.2)) for x in range(-54, 56, 7)], seed=5, carve=0.18)
    h = m.heights()
    rs = np.random.RandomState(9)
    for (i, j) in zip(*np.nonzero(h > 42)):
        if rs.rand() < 0.1:
            m.g[i, j, h[i, j] - 1] = M[rs.choice(["war_red", "white", "opt_yellow"])]
    # draping vine strands from the beam
    for x in range(-50, 52, 5):
        ln = rnd.randint(3, 9)
        for z in range(38 - ln, 38):
            K.vox(m, x + rnd.uniform(0, 2), -2.5, z, "banner" if z % 2 else "olive")
    _shopfront_base(m, L)
    L.finish(m, beacon=False)
    return m


def build_shopfront_lumen():
    """Living wall front: dark frames packed with glowing alien plants,
    violet tube lights and a neon header."""
    m = V.Model(112, 12, 46)
    L = KL.Lights()
    rnd = random.Random(4)
    for x0 in (-56, 46):
        m.box(x0, -1, 0, x0 + 10, 3, 44, "umbra_black")
        m.box(x0 + 1, -2, 1, x0 + 9, -1, 43, "umbra_black2")
        for z in range(2, 42):
            for x in range(x0 + 1, x0 + 9):
                r = rnd.random()
                if r < 0.55:
                    K.vox(m, x + 0.5, -2, z, rnd.choice(["teal2", "atlas_green2", "umbra_violet", "banner"]))
                elif r < 0.6:
                    K.vox(m, x + 0.5, -2, z, rnd.choice(["umbra_seam", "teal_glow"]))
                    if rnd.random() < 0.25:
                        L.pts.append((x + 0.5, -2, z))
        m.box(x0 + 4, -2.5, 0, x0 + 5, -2, 44, "umbra_seam")
    m.box(-56, -1, 40, 56, 2, 46, "umbra_black")
    m.box(-46, -2, 41, 46, -1, 42, "orange")
    m.box(-46, -2, 44, 46, -1, 45, "umbra_seam")
    for x in range(-42, 42, 10):
        m.box(x, -2, 42, x + 5, -1, 44, "teal_glow")
    _shopfront_base(m, L)
    L.finish(m, beacon=False)
    return m


def build_shopfront_timber():
    """Timber front: heavy beams, a hanging painted sign board on chains and
    a row of potted plants along the sill."""
    m = V.Model(112, 12, 46)
    L = KL.Lights()
    for x0 in (-56, 50):
        m.box(x0, -2, 0, x0 + 6, 2, 42, "rusty")
        m.box(x0 + 1, -2.5, 2, x0 + 2, -2, 40, "rust2")
        m.box(x0 - 1, -3, 0, x0 + 7, 3, 2, "gunmetal")
    m.box(-56, -3, 38, 56, 3, 44, "rusty")
    m.box(-56, -3, 43, 56, 3, 44, "ochre2")
    for x in range(-54, 56, 8):
        m.box(x, -3.5, 39, x + 1, -3, 43, "rust2")
    # hanging sign board
    for x in (-18, 17):
        line3(m, (x + 0.5, -2, 38), (x + 0.5, -2, 33), "steel")
    m.box(-22, -2.5, 25, 22, -1, 33, "rust2")
    m.box(-21, -3, 26, 21, -2.5, 32, "orange")
    m.box(-19, -3.5, 28, 19, -3, 30, "atlas_cream")
    # sill planters
    for x in (-46, -38, 38, 46):
        m.box(x - 3, -2, 0, x + 3, 2, 3, "white")
        foliage(m, [((x, 0, 4.5), (3.2, 2.5, 2.0))], seed=x + 60, carve=0.1)
        K.vox(m, x + 0.5, -2.5, 5, "war_red")
    _shopfront_base(m, L)
    for x in (-40.5, 0.5, 40.5):
        L.add(m, x, -3.5, 37, "lamp_amber")
    L.finish(m, beacon=False)
    return m


# ================================================================ registry


MODELS = {
    "vx_int_shopfront_garden": build_shopfront_garden,
    "vx_int_shopfront_lumen": build_shopfront_lumen,
    "vx_int_shopfront_timber": build_shopfront_timber,
}


def resolve(a):
    if a in MODELS:
        return a
    for p in ("vx_int_shopfront_", "vx_"):
        if p + a in MODELS:
            return p + a
    sys.exit("unknown model %s (choose from %s)" % (a, ", ".join(MODELS)))


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [resolve(a) for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"],
              {k: len(v) for k, v in man["anchors"].items()})


if __name__ == "__main__":
    main()
