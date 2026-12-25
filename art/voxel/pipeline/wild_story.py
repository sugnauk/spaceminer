"""Wrecks that belong to one story each (godot/src/planets/wildsites/story.gd).

    python3 wild_story.py [name ...]     then import in Godot

    vx_wy_hunter            the hunting party's Mule on its back at Stormbreak:
                            the hull is fine_small.py mule(), turned over
    vx_wy_choir_<0..1>      Choir Fall: a ship twenty years in the jungle, in two
                            halves (a section() of wild_wrecks.py, overgrown)
"""
import math
import random
import sys

import numpy as np

import finer as V
import wild_wrecks as W
from fine_small import mule
from settlement import patch

SNOW = ("ter_dust", "ter_dust", "rock_ice")


def hunter():
    """Belly up: her keel plates, the cargo hatch, four legs in the air, two still out."""
    hull = mule()
    a = hull.g
    z = np.nonzero(a.sum(axis=(0, 1)) > 900)[0]                          # from her keel to the top of her drums
    hi = int(z.max()) + 1 - int(z.min())
    a = a[:, ::-1, int(z.min()):int(z.max()) + 1][:, :, ::-1]
    m = V.Model(a.shape[0] / 2 + 16, a.shape[1] / 2 + 20, hi / 2 + 24)
    i, j = (m.g.shape[0] - a.shape[0]) // 2, (m.g.shape[1] - a.shape[1]) // 2
    m.g[i:i + a.shape[0], j:j + a.shape[1], :hi - 5] = a[:, :, 5:]       # she lies in the snow to her drums
    lit = [i for name, i in V.voxlib.M.items() if name.startswith("engine") or name in ("corv_glow", "helix_cyan")]
    m.g[np.isin(m.g, lit)] = V.mat_id("soot")                            # her drives are out
    X, Y, Z = np.broadcast_arrays(*m._grid())
    top = (hi - 5) / 2
    x2, y2 = X[:, :, 0], Y[:, :, 0]
    lid = np.where(m.g.any(axis=2), m.g.shape[2] - np.argmax(m.g[:, :, ::-1] > 0, axis=2), 0)
    keel = lid > hi - 5 - 9
    n = V.noise3(m.g.shape, 9.0, 51)[:, :, 0] * 0.6 + V.noise3(m.g.shape, 3.0, 52)[:, :, 0] * 0.4
    face = np.zeros(m.g.shape, bool)
    k = np.arange(m.g.shape[2])[None, None, :]
    face[:] = keel[:, :, None] & (k < lid[:, :, None]) & (k >= lid[:, :, None] - 3)
    row = np.floor((y2 + 40) / 6.5)
    seam = (np.mod(x2 + row * 5.0, 15) < 0.6) | (np.mod(y2 + 40, 6.5) < 0.6)
    tone = np.mod(np.floor((x2 + row * 5.0) / 15) * 5 + row * 3, 7)
    m.fill(face, "atlas_green2")
    m.fill(face & (tone == 2)[:, :, None], "gunmetal")
    m.fill(face & (tone == 5)[:, :, None], "steel2")
    m.fill(face & seam[:, :, None], "opt_iron2")
    m.fill(face & ((np.abs(y2) < 1.6) & (np.abs(x2) < 44))[:, :, None], "opt_iron")
    hatch = (np.abs(x2 + 6) < 11) & (np.abs(y2) < 7.5) & keel            # the belly hatch, sprung
    m.fill(face & hatch[:, :, None], "dark")
    m.fill(face & (hatch & ((np.abs(np.abs(x2 + 6) - 10.2) < 1) | (np.abs(np.abs(y2) - 6.8) < 1)))[:, :, None], "opt_yellow2")
    m.fill((np.abs(X + 6) < 10) & (np.abs(Y - 8.4 - (Z - top) * 0.45) < 0.8) & (Z > top - 0.5) & (Z < top + 10), "atlas_cream2")
    for x0 in (27, -29):                                                 # gear bays, a leg folded out of each
        for s in (-1, 1):
            bay = (np.abs(x2 - x0) < 5.5) & (np.abs(y2 - s * 10.5) < 3.2) & keel
            m.fill(face & bay[:, :, None], "dark")
            up = 13 if (x0, s) != (27, -1) else 5
            knee = (x0 + (3 if x0 > 0 else -3), s * 15, top + up * 0.55)
            foot = (x0 + (5 if x0 > 0 else -5), s * 17, top + up)
            m.bar((x0, s * 10.5, top - 1), knee, 1.7, "steel2")
            m.bar(knee, foot, 1.2, "bare_metal")
            m.bar((x0 - 3, s * 10.5, top - 1), (knee[0] - 1, knee[1], knee[2] - 1), 0.8, "opt_iron")
            m.block(foot[0] - 3.6, foot[1] - 2.8, foot[2] - 0.6, foot[0] + 3.6, foot[1] + 2.8, foot[2] + 1.2, "gunmetal", 0.8)
            m.block(foot[0] - 2.8, foot[1] - 2.0, foot[2] + 0.9, foot[0] + 2.8, foot[1] + 2.0, foot[2] + 1.7, "ter_dust", 0.6)
    for q in range(3):                                                   # what turned her over took hold here
        yy = -3 + q * 4.4
        cut = (np.abs(y2 - yy - (x2 - 12) * 0.24 - 1.2 * np.sin(x2 * 0.16)) < 0.95 * np.clip((x2 - 1) / 6, 0, 1) * np.clip((37 - x2) / 9, 0, 1)) & keel
        m.fill(face & cut[:, :, None], "dark")
    deep = np.clip((n - 0.6) * 26, 0, 4)[:, :, None]                     # snow has settled on her since
    m.fill((m.g == 0) & (keel & ~hatch)[:, :, None] & (k >= lid[:, :, None]) & (k < lid[:, :, None] + deep), "ter_dust")
    W.bank(m, 53, 7.0, 13.0, SNOW)
    return m


def overgrow(m, seed):
    """Twenty wet years: moss on every flat, creepers down the sides, ferns in the holes."""
    g = m.g
    X, Y, Z = np.broadcast_arrays(*m._grid())
    n = V.noise3(g.shape, 21.0, seed) * 0.8 + V.noise3(g.shape, 4.0, seed + 1) * 0.2
    burnt = np.isin(g, [V.mat_id(k) for k in W.BURNT])
    g[burnt & (n > 0.5)] = V.mat_id("ter_moss")
    g[burnt & (n > 0.62)] = V.mat_id("leaf2")
    solid = g > 0
    above = np.zeros_like(solid)
    above[:, :, :-1] = solid[:, :, 1:]
    lid = solid & ~above & (Z > 5)
    m.fill(lid & (n > 0.49), "ter_moss")
    m.fill(lid & (n > 0.57), "leaf1")
    m.fill(lid & (n > 0.68), "leaf2")
    m.fill(solid & (n < 0.27) & (Z > 3), "rusty")
    rnd = random.Random(seed)
    tops = np.argwhere(lid)
    for _ in range(18):                                                  # creepers down the side you see, on the plates
        i = rnd.randrange(12, g.shape[0] - 12)
        was = None
        if not solid[i].any():
            continue
        for k in range(int(np.nonzero(solid[i].any(axis=0))[0].max()), 2, -7):
            row = np.nonzero(solid[i, :, k])[0]
            if len(row):
                at = (i / 2 - m.sx / 4, row.min() / 2 - m.sy / 4 - 0.4, k / 2)
                if was:
                    m.bar(was, at, 0.6, "pine2")
                    m.dot(at[0] + rnd.uniform(-1, 1), at[1] - 0.4, at[2], rnd.choice(("leaf1", "leaf3", "leaf1")), rnd.uniform(0.9, 1.7))
                was = at
            i = min(max(i + rnd.randrange(-4, 6), 4), g.shape[0] - 5)
    for _ in range(34):                                                  # tufts
        i, j, k = tops[rnd.randrange(len(tops))]
        x, y, z = i / 2 - m.sx / 4, j / 2 - m.sy / 4, k / 2
        for q in range(6):
            a = q * math.tau / 6 + rnd.random()
            r = rnd.uniform(2.6, 4.4)
            m.bar((x, y, z), (x + r * math.cos(a), y + r * math.sin(a), z + rnd.uniform(1.5, 4)), 0.6, rnd.choice(("leaf1", "leaf3", "leaf2")), 0.3)
    return m


def choir(i):
    was = W.SHIPS["war"]
    W.SHIPS["war"] = (230, ("steel2", "war_gun2", "steel2"), "teal2", 5)
    try:
        m = W.section("war", *((0.0, 0.50), (0.46, 1.0))[i], 640 + i * 20, 50, 46, (-0.14, 0.2)[i], (0.44, 0.40)[i], i > 0, i < 1)
    finally:
        W.SHIPS["war"] = was
    return overgrow(m, 660 + i * 10)


PARTS = {"hunter": (hunter, 0), "choir": (choir, 2)}


def todo(want=()):
    for k, (fn, n) in PARTS.items():
        for i in range(max(1, n)):
            if not want or k in want:
                yield "vx_wy_" + k + ("_%d" % i if n else ""), (lambda f=fn, j=i, a=n: f(j) if a else f())


if __name__ == "__main__":
    for name, make in todo(sys.argv[1:]):
        W.export(make(), name)
