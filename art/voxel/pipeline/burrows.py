"""Where the wild animals live (vx_bu_*), in fine voxels (see finer.py):
godot/src/planets/dens.gd puts them down and says who lives in which.

Run from the repo root:
    python3 art/voxel/pipeline/burrows.py [names...] [--fast]

| Model | What |
|---|---|
| burrow | a hole under a hump of dug earth, its mouth to the south: hoppers, lizards, foxes |
| lair | slabs of rock leaning over a dark way in, old bones before it: the hunters |
| mound | a clay chimney with holes in it: beetles |
| nest | a ring of pebbles and twigs with eggs in it: waddlers |

burrow and lair have a `_sand`, `_ash` and `_snow` one for that ground (the
names of nature.py STONE). The ground's own palette rows are used, so each
biome colours them (planets/biomes.gd).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from finer import V  # noqa: E402
from nature import STONE, facets, noise, tops  # noqa: E402

# hump, thrown-out earth, a lighter fleck, what grows over the top
EARTH = {"": ("ter_dirt", "ter_dirt2", "ter_gravel", ("ter_grass1", "ter_grass3", "ter_tip")),
         "sand": ("ter_sand", "ter_dirt", "ter_gravel", ("ter_sand", "ter_dirt", "ter_sand")),
         "ash": ("ter_basalt", "ter_scorch", "ter_dust", ("ter_dust", "ter_basalt", "ter_dust")),
         "snow": ("ter_rego2", "ter_dirt2", "ter_rego1", ("ter_dust", "ter_rego1", "ter_dust"))}


def burrow(style=""):
    m = V.Model(34, 30, 11)
    X, Y, Z = m._grid()
    n, n2 = noise(m, 4.0, 5), noise(m, 1.2, 6)
    soil, dark, fleck, top = EARTH[style]
    # y runs south, toward the camera: the hump lies behind the mouth
    hump = 7.6 * np.clip(1 - (X / 12.5) ** 2 - ((Y + 4.0) / 9.5) ** 2, 0, 1) ** 0.6 + (n - 0.5) * 2.2
    fan = 2.3 * np.clip(1 - (X / 9.5) ** 2 - ((Y - 6.5) / 7.0) ** 2, 0, 1) ** 0.7 + (n - 0.5) * 1.2
    hump = np.where((X / 13.5) ** 2 + ((Y + 4.0) / 10.5) ** 2 < 1, hump, 0)
    fan = np.where((X / 10.5) ** 2 + ((Y - 6.5) / 7.8) ** 2 < 1, fan, 0)
    m.fill(Z < fan, soil)
    m.fill((Z < fan) & (n2 > 0.62), dark)
    m.fill(Z < hump, soil)
    m.fill((Z < hump) & (n2 > 0.6), dark)
    skin = tops(m.g > 0) & (Z < hump) & (Y < 1.5 + (n - 0.5) * 4)
    m.fill(skin, top[0])
    m.fill(skin & (n > 0.55), top[1])
    m.fill(skin & (n2 > 0.7), top[2])
    # the mouth: an arch cut back into the hump, black inside, its lip worn smooth
    arch = (X / 4.6) ** 2 + ((Z - 0.4) / 4.9) ** 2
    m.fill((arch < 1.75) & (Y > -4) & (Y < 4.5) & (m.g > 0), dark)
    m.fill((arch < 1) & (Y > -6.5) & (Y < 9), 0)
    m.fill((arch < 1.25) & (Y <= -4.5) & (Y > -8.5) & (Z < hump), "dark")
    m.fill((arch < 1.0) & (Z < 0.6) & (Y > -6.5) & (Y < 3.0), "dark")
    m.fill((arch < 1.0) & (Z < 0.6) & (Y >= 3.0) & (Y < 9.0), dark)
    for k in range(3):                                      # roots, or stones, over the way in
        a = -0.75 + k * 0.72
        m.bar((math.sin(a) * 5.4, 2.6, 5.4 * math.cos(a) + 1.0), (math.sin(a) * 4.4 + 0.6, 4.2, 5.4 * math.cos(a) - 1.8), 0.5, "bark2" if style in ("", "snow") else fleck, r2=0.34)
    rng = np.random.default_rng(4)
    for _ in range(16):                                     # crumbs it has kicked out
        a, r = rng.uniform(-0.4, math.pi + 0.4), rng.uniform(6, 12)
        m.dot(math.cos(a) * r, 4 + math.sin(a) * r * 0.75, 0.5, (soil, dark, fleck)[rng.integers(3)], rng.uniform(0.5, 0.95))
    m.soft = False
    return m


def lair(style=""):
    m = V.Model(60, 46, 27)
    X, Y, Z = m._grid()
    n, n2 = noise(m, 5.0, 15), noise(m, 1.3, 16)
    body, cover, much = STONE[style]
    lumps = [((-14.5, -4, 5.0), (11.0, 11.5, 14.5)), ((14.0, -5, 4.5), (11.5, 11.0, 12.5)), ((-1.0, -12, 7.0), (17.0, 9.0, 13.5)),
             ((1.0, -3.0, 17.2), (17.5, 9.5, 4.6)), ((-22.5, 6.5, 0.8), (4.6, 4.0, 4.6)), ((22.0, 6.0, 0.6), (3.6, 3.4, 3.8))]
    solid = np.zeros(m.g.shape, bool)
    for k, (c, r) in enumerate(lumps):
        d = facets(m, c, r, 40 + k * 7, 15) + (n - 0.5) * 0.10 + (n2 - 0.5) * 0.06
        on = d < 0
        solid |= on
        m.fill(on, body[(2, 1, 1, 2, 1, 2)[k]])
        band = np.mod(Z + X * 0.18 + (n - 0.5) * 3 + k * 2, 6.4)
        m.fill(on & (band < 0.6), body[0])
        m.fill(on & (band > 4.6) & (n > 0.45), body[3])
        m.fill(on & (Z < 1.4 + n * 1.6), body[0])
    # the way in, going back under the slab
    way = (X / 6.8) ** 2 + ((Z - 1.0) / 11.0) ** 2
    m.fill((way < 1) & (Y > -9.5), 0)
    m.fill((way < 1.35) & (Y <= -7.5) & (Y > -12), "dark")
    m.fill((way < 1.0) & (Z < 0.7) & (Y > -9.5) & (Y < 2), "dark")
    solid = m.g > 0
    top = tops(solid) & (Z > 2.0) & ~(m.g == V.M["dark"])
    lie = top & (n * 0.65 + n2 * 0.35 > much)
    m.fill(lie, cover)
    if style == "snow":
        m.fill(np.roll(lie & (n2 > 0.3), 1, axis=2) & ~solid, cover)
    elif style == "":
        m.fill(lie & (n2 > 0.62), "ter_grass3")
    # trodden earth and what is left of old meals
    soil = EARTH[style][1]
    yard = ((X / 13.0) ** 2 + ((Y - 7.0) / 9.0) ** 2 < 1 + (n - 0.5) * 0.7) & (Z < 0.6) & (m.g == 0)
    m.fill(yard & (n2 > 0.32), soil)
    for k in range(4):                                      # ribs
        x = -8.6 + k * 2.0
        m.bar((x, 9.0, 0.6), (x + 0.5, 11.4, 3.6 - 0.4 * k), 0.5, "ivory2", r2=0.42)
        m.bar((x + 0.5, 11.4, 3.6 - 0.4 * k), (x + 1.0, 14.0, 2.6 - 0.4 * k), 0.42, "ivory", r2=0.34)
    m.bar((-10, 8.8, 0.6), (-1.0, 9.4, 0.6), 0.6, "ivory2")
    m.ellipsoid((9.2, 11.0, 1.6), (2.5, 1.7, 1.5), "ivory")             # a skull, one horn gone
    m.bar((11.2, 11.0, 1.2), (13.6, 11.4, 0.7), 1.0, "ivory2", r2=0.6)
    for sd in (-1, 1):
        m.dot(10.6, 11 + sd * 1.1, 2.0, "dark", 0.55)
    m.bar((7.8, 9.8, 2.4), (5.4, 7.6, 4.2), 0.55, "ivory2", r2=0.34)
    m.bar((3.0, 13.6, 0.6), (6.4, 15.0, 0.6), 0.6, "ivory2")
    m.soft = False
    return m


def mound():
    m = V.Model(24, 22, 25)
    X, Y, Z = m._grid()
    n, n2 = noise(m, 3.0, 25), noise(m, 1.1, 26)
    solid = np.zeros(m.g.shape, bool)
    for (x, y, h, r) in ((0, -1, 23, 5.2), (-5.4, 1.4, 14, 3.9), (5.2, 0.6, 17, 3.9), (2.2, 5.0, 9, 3.4), (-3.0, 5.2, 6, 3.0)):
        q = np.hypot(X - x - (Z / h) * x * -0.18, Y - y)
        w = r * np.clip(1 - Z / h, 0, 1) ** 0.55 + 0.7 + (n - 0.5) * 2.2
        solid |= (q < w) & (Z < h)
    solid |= (np.hypot(X, Y - 1) < 10 * np.clip(1 - Z / 3.4, 0, 1) ** 0.6 + (n - 0.5) * 2) & (Z < 3)
    m.fill(solid, "ter_dirt")
    m.fill(solid & (np.mod(Z + (n - 0.5) * 3, 3.2) < 0.7), "ter_dirt2")
    m.fill(solid & (n2 > 0.66), "ter_gravel")
    for (x, z) in ((0.4, 8.6), (-5.2, 5.0), (4.8, 6.4), (0.2, 15.0), (2.6, 2.6)):
        hole = ((X - x) / 1.5) ** 2 + ((Z - z) / 1.7) ** 2 < 1
        south = np.where(solid.any(1, keepdims=True), solid.shape[1] - 1 - solid[:, ::-1].argmax(1)[:, None, :], 0)      # its face there
        deep = south - np.arange(solid.shape[1])[None, :, None]
        m.fill(hole & (deep < 2), 0)
        m.fill(hole & (deep >= 2) & (deep < 5) & solid, "dark")
    m.soft = False
    return m


def nest():
    m = V.Model(20, 18, 7)
    X, Y, Z = m._grid()
    rng = np.random.default_rng(8)
    m.fill((np.hypot(X, Y * 1.12) < 6.4) & (Z < 0.6), "ter_dirt2")
    for k in range(26):
        a = k * 2.399
        r = 6.2 + rng.uniform(-0.8, 1.0)
        m.ellipsoid((math.cos(a) * r, math.sin(a) * r * 0.88, 0.8 + rng.uniform(0, 0.7)), (rng.uniform(1.0, 1.6), rng.uniform(0.9, 1.3), rng.uniform(0.9, 1.3)),
                    ("rock2", "rock3", "ter_rego1")[k % 3])
    for k in range(9):
        a = k * 1.7
        m.bar((math.cos(a) * 5.0, math.sin(a) * 4.4, 1.9), (math.cos(a + 0.9) * 6.2, math.sin(a + 0.9) * 5.4, 2.2), 0.4, "bark2")
    for (x, y) in ((-1.6, -0.6), (1.7, 0.5), (0.0, 2.2)):
        m.ellipsoid((x, y, 1.9), (1.5, 1.25, 1.6), "helix_white")
        m.dot(x + 0.5, y + 0.7, 2.6, "helix_white2", 0.5)
    m.soft = False
    return m


MODELS = {"mound": mound, "nest": nest}
for _s in EARTH:
    _t = "_" + _s if _s else ""
    MODELS["burrow" + _t] = lambda s=_s: burrow(s)
    MODELS["lair" + _t] = lambda s=_s: lair(s)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    kw = dict(blend="--fast" not in sys.argv, preview="--fast" not in sys.argv)
    for n, make in MODELS.items():
        if args and n not in args:
            continue
        m = make()
        m.g = m.g[:, ::-1].copy()                           # drawn here with y to the south; the game's models have it to the north
        m.extra["true_shade"] = True
        m.export("vx_bu_" + n, **kw)
        print(n, m.g.shape)


if __name__ == "__main__":
    main()
