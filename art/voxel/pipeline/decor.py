"""Beltbreaker v0.25 SHOPFRONTS of the decor shops: Garden, Lumen, Timber.
The plants, furniture and wall pieces they sell are in furnish.py.

Run from the repo root:
    python3 art/voxel/pipeline/decor.py [names...] [--fast]
--fast skips Blender (.blend + preview renders). Same grid and axes as
interior.py; fronts face -y.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer as F  # noqa: E402
import hall_bits as HB  # noqa: E402


# ================================================================ shopfronts
# Same footprint as characters.py build_shopfront (112 x 12 x 46): "orange"
# is the sector livery the game recolours.


def _shopfront_base(m, z=38):
    m.box(-52, -1, 0, 52, 1, 0.5, "gunmetal2")
    m.box(-52, -1, 0.5, 52, 1, 1, "orange2")
    for x in (-40.5, 0.5, 40.5):
        m.box(x - 1, -1, z - 1, x + 1, 1, z, "gunmetal2")
        m.box(x - 0.5, -0.5, z - 1.5, x + 0.5, 0.5, z - 1, "lamp_amber")
        m.anchor("lights", x, -1.5)


def build_shopfront_garden():
    """Garden arch: two timber trellis posts wound with flowering vines,
    planters at their feet and a leafy header beam with a lit sign band."""
    m = F.Model(112, 12, 46)
    m.soft = False
    rnd = random.Random(12)
    bloom = ("war_red", "white", "opt_yellow")
    for x0 in (-56, 49):
        m.block(x0, -2, 0, x0 + 7, 3, 3, "white2", r=0.5)            # planter
        m.block(x0, -2.5, 2.5, x0 + 7, 3, 3.5, "white", r=0.5)
        m.box(x0 + 1, -1.5, 3, x0 + 6, 2, 3.5, "bark2")
        for xx in (x0 + 1, x0 + 5):
            m.box(xx, -1, 3, xx + 1, 1, 40, "rusty")
            m.box(xx + 0.5, -1, 5, xx + 1, -0.5, 38, "rust2")
        for k in range(9):                                            # a crossed lattice between the posts
            z = 5 + k * 4
            m.bar((x0 + 1.5, -0.5, z), (x0 + 5.5, -0.5, z + 3.6), 0.35, "ochre2")
            m.bar((x0 + 5.5, 0, z), (x0 + 1.5, 0, z + 3.6), 0.35, "ochre2")
        on = HB.leaves(m, [((x0 + 3.5 + 2.6 * math.sin(z * 0.45), -1.2 + 0.5 * math.cos(z * 0.45), z), (1.7, 1.0, 1.5)) for z in np.arange(4.5, 39, 1.3)],
                       seed=20 + x0, tones=("atlas_green2", "banner", "olive"), rag=0.6)
        HB.flowers(m, on, 16, rnd, bloom)
    # header: beam and a trough of greenery along the top
    m.box(-56, -2, 38, 56, 2, 42, "rusty")
    for x0, x1, z in ((-55, -20, 38.5), (-16, 20, 41), (24, 54, 38.5)):
        m.box(x0, -2, z, x1, -1.5, z + 0.5, "rust2")
    m.box(-50.5, -2.5, 38.5, 50.5, -2, 41.5, "orange2")
    m.box(-50, -2.5, 39, 50, -2, 41, "orange")
    for x in range(-48, 48, 6):
        m.box(x, -2.5, 39.5, x + 3, -2, 40.5, "window")
    on = HB.leaves(m, [((x, 0, 43.2 + 0.4 * math.sin(x)), (4.4, 2.9, 2.1)) for x in range(-54, 56, 6)], seed=5,
                   tones=("atlas_green2", "banner", "olive"), rag=0.45, zmin=42)
    HB.flowers(m, on, 46, rnd, bloom)
    for x in range(-50, 52, 5):                                       # strands hanging from the beam
        HB.vine(m, x + rnd.uniform(0, 2), -2.3, 38 - rnd.randint(3, 9), 38, rnd, ("banner", "olive", "atlas_green2"), rnd.choice(bloom))
    _shopfront_base(m)
    return m


def build_shopfront_lumen():
    """Living wall front: dark frames packed with glowing alien plants,
    violet tube lights and a neon header."""
    m = F.Model(112, 12, 46)
    m.soft = False
    rnd = random.Random(4)
    for x0 in (-56, 46):
        m.box(x0, -1, 0, x0 + 10, 3, 44, "umbra_black")
        m.box(x0 + 0.5, -2, 0, x0 + 9.5, -1, 1.5, "gunmetal2")
        m.box(x0 + 0.5, -1.5, 1.5, x0 + 9.5, -1, 43, "umbra_black2")
        for q in range(120):                                          # leaves of one tone each, overlapping
            x, z = x0 + rnd.uniform(1.2, 8.8), rnd.uniform(2.5, 41.5)
            m.ellipsoid((x, -1.5 - rnd.uniform(0, 0.4), z), (rnd.uniform(0.6, 1.3), 0.7, rnd.uniform(0.7, 1.7)),
                        rnd.choice(("teal2", "atlas_green2", "umbra_violet", "banner")))
        for q in range(16):
            x, z = x0 + rnd.uniform(1.2, 8.8), rnd.uniform(3, 41)
            m.dot(x, -2.1, z, rnd.choice(("umbra_seam", "teal_glow")), 0.55)
            if q % 4 == 0:
                m.anchor("lights", x, -2)
        m.box(x0 + 4.5, -2.5, 0.5, x0 + 5.5, -2, 44, "umbra_seam")
        for z in (6, 18, 30, 41):
            m.box(x0 + 4, -2.5, z, x0 + 6, -2, z + 0.5, "gunmetal")
        for x in (x0, x0 + 9.5):
            m.box(x, -2, 0, x + 0.5, -1, 44, "gunmetal2")
    m.box(-56, -1, 40, 56, 2, 46, "umbra_black")
    m.box(-56, -1.5, 40, 56, -1, 40.5, "gunmetal2")
    m.box(-56, -1.5, 45.5, 56, -1, 46, "gunmetal2")
    m.box(-46, -2, 41, 46, -1.5, 42, "orange")
    m.box(-46, -2, 44, 46, -1.5, 45, "umbra_seam")
    for x in range(-42, 42, 10):
        m.box(x - 0.5, -1.5, 42.5, x + 5.5, -1, 43.5, "gunmetal")
        m.box(x, -2, 42.5, x + 5, -1.5, 43.5, "teal_glow")
    _shopfront_base(m, 40)
    return m


def build_shopfront_timber():
    """Timber front: heavy beams, a hanging painted sign board on chains and
    a row of potted plants along the sill."""
    m = F.Model(112, 12, 46)
    m.soft = False
    rnd = random.Random(8)

    def grain(x0, x1, z0, z1, y, n, up=False):
        for _ in range(n):                                            # long dark lines in the wood
            a = rnd.uniform(z0, z1 - 1) if up else rnd.uniform(x0, x1 - 3)
            b = rnd.uniform(x0 + 0.5, x1 - 0.5) if up else rnd.uniform(z0 + 0.5, z1 - 0.5)
            q = rnd.uniform(3, 9)
            if up:
                m.box(b, y, a, b + 0.5, y + 0.5, min(a + q, z1), "rust2", only_solid=True)
            else:
                m.box(a, y, b, min(a + q, x1), y + 0.5, b + 0.5, "rust2", only_solid=True)

    for x0 in (-56, 50):
        m.block(x0, -2, 0, x0 + 6, 2, 42, "rusty", r=0.5)
        grain(x0, x0 + 6, 3, 38, -2, 12, True)
        m.block(x0, -3, 0, x0 + 6, 3, 2, "gunmetal", r=0.5)
        for z in (3, 34):                                             # iron straps
            m.box(x0, -2.5, z, x0 + 6, 2, z + 1, "gunmetal2")
            HB.dots(m, [(x0 + q, -2.5, z + 0.25) for q in (1, 4.5)], "steel")
        s = 1 if x0 < 0 else -1
        m.bar((x0 + 3 + s * 2, 0, 29), (x0 + 3 + s * 9, 0, 38), 1.0, "rusty")     # a knee brace
    m.box(-56, -3, 38, 56, 3, 43, "rusty")
    grain(-56, 56, 38, 43, -3, 34)
    m.box(-56, -3.5, 43, 56, 3, 44, "ochre2")
    for x in range(-54, 56, 8):
        m.box(x, -3.5, 39, x + 1, -3, 42, "rust2")                    # beam ends, pegged
        m.box(x + 0.25, -3.5, 40, x + 0.75, -3, 40.5, "ochre2")
    # hanging sign board
    for x in (-18, 17):
        for k in range(5):
            w = 0.5 if k % 2 else 0.25
            m.box(x + 0.5 - w, -2.25, 33 + k, x + 0.5 + w, -1.75, 34 + k, "steel")
    m.box(-22, -2.5, 25, 22, -1, 33, "rust2")
    m.box(-21.5, -3, 25.5, 21.5, -2.5, 32.5, "ochre2")
    m.box(-21, -3, 26, 21, -2.5, 32, "orange")
    m.box(-19, -3.5, 28, 19, -3, 30, "atlas_cream")
    m.box(-19, -3.5, 27, 19, -3, 27.5, "orange2")
    m.box(-19, -3.5, 30.5, 19, -3, 31, "orange2")
    # sill planters
    for x in (-46, -38, 38, 46):
        m.block(x - 3, -2.5, 0, x + 3, 2.5, 2.5, "white", r=1)
        m.block(x - 3, -2.5, 2.5, x + 3, 2.5, 3, "white2", r=1)
        on = HB.leaves(m, [((x, 0, 4.4), (3.2, 2.5, 2.2)), ((x - 1, 0.4, 5.6), (1.8, 1.6, 1.8))], seed=x + 60, tones=("atlas_green2", "banner", "olive"), rag=0.45, zmin=3)
        HB.flowers(m, on, 5, rnd, ("war_red", "opt_yellow"))
    _shopfront_base(m)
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
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", *F.save(m, n, fast))


if __name__ == "__main__":
    main()
