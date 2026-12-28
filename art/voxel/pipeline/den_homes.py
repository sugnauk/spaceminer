"""What stands at the homes of the Hillback, the Volcano crab and the giant stag
(godot/src/planets/giants/den_home.gd). Cells are half a voxel, but for the first two.

    cold_shell, cold_cone_0.._4, cold_core_x   the Volcano crab's shell once it is dead: its lava has set
    scored_0, _1    a great tree of the meadow (vx_gb_stag_tree) with three gashes in the bark, over your head
    bend, straight  a road sign, before and after the road goes round something
    map             a survey map of a lava lake, its volcano crossed out and drawn in again
    flag            a surveyor's flag, where the volcano stood last time
    tally_0, _1     the rangers' board for counting the herds: nothing, and a lot

    python3 art/voxel/pipeline/den_homes.py [part ...]
"""
import json
import os
import sys

import numpy as np

import voxlib as V
from finer import Model

M = V.M
HERE = os.path.dirname(os.path.abspath(__file__))


def book_of(book):
    return {q[0]: V.BOOK0 + i for i, q in enumerate(V.BOOKS[book])}


def again(src, dst, book, change):
    """A model that is there already, with something changed."""
    m = V.Model(1, 1, 1)
    m.g = change(V.read_vox(os.path.join(HERE, "..", "source", src + ".vox")), book_of(book))
    m.sx, m.sy, m.sz = m.g.shape
    with open(os.path.join(V.OUT, src + ".json")) as f:
        was = json.load(f)
    m.extra.update({k: was[k] for k in ("fine", "true_shade") if k in was})
    m.anchors, m.book = was["anchors"], book
    print(dst, m.g.shape, m.export(dst, blend=False, preview=False)["w"])


def cold(g, c):
    out = g.copy()
    for a, b in (("cr_glow", "cr_sulph2"), ("cr_glow2", "cr_rock4"), ("cr_glow3", "cr_rock3"), ("cr_glow4", "cr_rim")):
        out[g == c[a]] = c[b]
    return out


def scored(seed):
    """Three gashes side by side, drawn down and across, through the bark, and its light comes out."""
    def f(g, c):
        r = np.random.default_rng(seed)
        sx, _, sz = g.shape
        for k in range(3):
            x0 = sx / 2 - 9 + k * 9 + r.uniform(-.8, .8)
            top, low = sz * r.uniform(.54, .60), sz * r.uniform(.27, .33)      # below its crown
            for z in range(int(low), int(top)):
                t = (z - low) / (top - low)
                wide = 2.7 * np.sin(np.pi * min(1, t * .9 + .08)) ** .6
                x = x0 + (t - .5) * 9 + .4 * np.sin(z * .35 + k)
                for i in range(int(np.floor(x - wide)), int(np.ceil(x + wide)) + 1):
                    ys = np.nonzero(g[i, :, z])[0]
                    if len(ys) == 0:
                        continue
                    d = abs(i - x) / max(wide, .1)
                    y = ys[0]                          # the side you see: a dark lip, and light in the cut
                    g[i, y:y + 2, z] = c["mk4"] if d > .62 else c["ml4"] if d < .3 else c["mr3"]
        return g
    return f


def board(m, x0, x1, z0, z1, y=0., face="wood_warm", rim="wood_warm2"):
    m.box(x0, y - .5, z0, x1, y + 1., z1, rim)
    m.box(x0 + 1, y - 1., z0 + 1, x1 - 1, y + .5, z1 - 1, face)


def dots(m, y, pts, mat, r=.5):
    for x, z in pts:
        m.box(x - r, y - .5, z - r, x + r, y + .5, z + r, mat)


def line(*q):
    out = []
    for (x0, z0), (x1, z1) in zip(q, q[1:]):
        n = max(2, int(max(abs(x1 - x0), abs(z1 - z0)) * 2))
        out += [(x0 + (x1 - x0) * i / n, z0 + (z1 - z0) * i / n) for i in range(n + 1)]
    return out


def sign(bent):
    m = Model(26, 10, 38)
    for x in (-6, 6):
        m.box(x - .75, 0, 0, x + .75, 1.5, 22, "steel2")
    m.box(-11, -.5, 16, 11, 1., 35, "gunmetal2")
    m.box(-10, -1, 17, 10, .5, 34, "opt_yellow" if bent else "atlas_green")
    ink = "gunmetal2" if bent else "white"
    if bent:
        way = line((-8, 22), (-4, 22), (-3, 23), (-2, 28), (0, 30), (2, 28), (3, 23), (4, 22), (7, 22))
        dots(m, -1.2, way, ink, .8)
        dots(m, -1.2, line((5, 24.5), (7.5, 22), (5, 19.5)), ink, .8)
    else:
        dots(m, -1.2, line((-8, 25.5), (7, 25.5)), ink, .8)
        dots(m, -1.2, line((4, 28.5), (7.5, 25.5), (4, 22.5)), ink, .8)
    return m


def survey_map():
    m = Model(40, 14, 38)
    for x in (-13, 13):
        for y in range(8):
            m.box(x - .75, y - 1, 18 - y * 2.4, x + .75, y + .5, 21 - y * 2.4, "wood_warm2")
        m.box(x - .75, -.5, 0, x + .75, 1, 34, "wood_warm2")
    m.box(-18, -.5, 11, 18, 1., 36, "wood_warm")
    m.box(-17, -1, 12, 17, .5, 35, "atlas_cream")
    for x in np.arange(-14, 15, .5):                          # the lake
        for z in np.arange(15, 33, .5):
            e = (x / 13.) ** 2 + ((z - 26) / 6.) ** 2 + .16 * np.sin(x * .8) + .1 * np.cos(z * 1.3 + x)
            if e < 1:
                m.box(x, -1.5, z, x + .5, -.5, z + .5, "orange2" if e > .78 else "orange")
    dots(m, -1.4, line((-16, 33), (-10, 31)) + line((8, 16), (14, 14.5)), "atlas_cream2")
    for x, z, out in ((-8, 25, 1), (6, 28, 1), (0, 23, 0)):
        for i in np.arange(0, 4, .5):                          # a little mountain
            m.box(x - (4 - i) * .75, -2, z + i, x + (4 - i) * .75 + .5, -1, z + i + .5, "gunmetal2")
        if out:
            dots(m, -2.2, line((x - 3.5, z - 1), (x + 4, z + 5)) + line((x - 3.5, z + 5), (x + 4, z - 1)), "lamp_red", .5)
    return m


def flag():
    m = Model(18, 8, 38)
    m.cyl(0, 0, 0, 1.5, 3, "gunmetal2") if hasattr(m, "cyl") else m.box(-2, -2, 0, 2, 2, 1.5, "gunmetal2")
    m.box(-.5, -.5, 0, .5, .5, 36, "white2")
    for i in range(14):
        z = 5.5 - i * .36
        s = .8 * np.sin(i * .6)
        m.box(.5 + i * .5, s - .5, 30 - z, 1. + i * .5, s + .5, 30 + z, "orange" if (i // 4) % 2 == 0 else "white")
    m.box(-2.5, -1.5, 9, 2.5, -.5, 14, "white")
    dots(m, -1.7, line((-1, 11), (1, 13), (1, 10)), "gunmetal2")
    return m


def tally(full):
    m = Model(38, 10, 36)
    for x in (-14, 14):
        m.box(x - 1, 0, 0, x + 1, 2, 33, "wood_warm2")
    m.box(-17, -.5, 10, 17, 1, 33, "wood_warm")
    m.box(-16, -1, 11, 16, .5, 30, "gunmetal2")
    m.box(-18, -1.5, 33, 18, 3, 34.5, "wood_warm2")             # a little roof
    if full:
        for row in range(3):
            for f in range(4 if row < 2 else 3):
                x, z = -14 + f * 7.2, 13 + row * 5.7
                for i in range(4):
                    dots(m, -1.2, line((x + i * 1.4, z), (x + i * 1.4, z + 3.6)), "white", .3)
                dots(m, -1.2, line((x - .7, z + .4), (x + 5, z + 3.4)), "white", .3)
    else:
        a = np.linspace(0, 2 * np.pi, 40)
        dots(m, -1.2, [(4 * np.cos(q), 20.5 + 6.2 * np.sin(q)) for q in a], "white", .6)
    return m


NEW = {"bend": lambda: sign(True), "straight": lambda: sign(False), "map": survey_map, "flag": flag, "tally_0": lambda: tally(False), "tally_1": lambda: tally(True)}
OLD = {"scored_%d" % k: ("vx_gb_stag_tree_%d" % k, "vx_dh_scored_%d" % k, "meadow", scored(40 + k)) for k in range(2)}
OLD.update({"cold_" + n: ("vx_gb_crab_" + n, "vx_gb_crab_cold_" + n, "crab", cold) for n in ["shell", "core_x"] + ["cone_%d" % i for i in range(5)]})

if __name__ == "__main__":
    for n in sys.argv[1:] or list(NEW) + list(OLD):
        if n in OLD:
            again(*OLD[n])
            continue
        m = NEW[n]()
        m.soft = False
        m.extra["true_shade"] = True
        print(n, m.export("vx_dh_" + n)["w"])
