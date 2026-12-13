"""Beltbreaker v0.29 CLUTTER: small chunky set dressing for the on-foot
areas (exchange floors, hangars, the sales hall, home base, ship decks).

The hall's planter tree is the quality bar: lots of small, uneven voxel
bits with holes, steps and two or three tones, so a piece reads as a solid
3D object under the 65 degree camera instead of flat paint. Every model
here is built a little crooked on purpose (offsets, mixed sizes, dents,
loose bits) and finished with kit_rough.roughen().

Run from the repo root:
    python3 art/voxel/pipeline/clutter.py [names...] [--fast]
names: any model below (or the short form without vx_int_clut_); none = all.

Same grid as interior.py: a floor tile is 16 x 16 voxels, x = east,
+y voxel = NORTH, z = up; people are 20 voxels tall. The camera sees top
and SOUTH (-y) faces, so fronts face -y. Models stand at z = 0. Names start
vx_int_ so the loader warms them with the rest of the interior kit.

| Model | Size | What |
|---|---|---|
| vx_int_clut_crates | 18x14x16 | a crooked stack of three crates, straps, a chipped corner |
| vx_int_clut_barrels | 16x12x13 | three drums of different heights, dents, rust, a loose lid |
| vx_int_clut_pipes | 32x7x16 | pipe bundle that stands against a wall: flanges, valves, brackets |
| vx_int_clut_cables | 14x12x6 | coiled cable heap round a junction box |
| vx_int_clut_junk | 16x12x9 | toolbox, a gas bottle, loose parts and a small crate |
| vx_int_clut_sacks | 16x12x8 | lumpy sacks and a tarp over a crate |
| vx_int_clut_bush | 14x14x18 | a dense leafy bush in a battered tub (the tree's little cousin) |
| vx_int_clut_grass | 12x12x16 | a clump of tall reeds and grass in a square planter |
| vx_int_clut_vent | 14x8x12 | a grimy fan unit with a cage, ducting and a warning plate |
| vx_int_clut_canisters | 12x10x12 | a rack of gas canisters with valves and hazard bands |
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_int as KI  # noqa: E402
import kit_lm as KL  # noqa: E402
import kit_rough as KR  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M
line3 = KL.line3


# ================================================================ helpers


def _tone_name(name, dark):
    t = KR.TONE.get(name)
    return name if t is None else (t[0] if dark else t[1])


def crate(m, x0, y0, z0, x1, y1, z1, body, edge, rnd, strap=None, slats=False):
    """A crate with edge trim, an inset lid and, sometimes, a strap; a
    random corner knocked off."""
    m.box(x0, y0, z0, x1, y1, z1, body)
    X, Y = K.xy(m)
    ring = K.ring_of_rect(m, x0, y0, x1, y1)
    zi0, zi1 = int(round(z0)), int(round(z1))
    m.g[ring & (m.g[:, :, zi1] != 0), zi1] = M[edge]
    m.g[ring & (m.g[:, :, zi0] != 0), zi0] = M[edge]
    corner = ((np.abs(X - x0 - 0.5) < 0.6) | (np.abs(X - x1 + 0.5) < 0.6)) & \
             ((np.abs(Y - y0 - 0.5) < 0.6) | (np.abs(Y - y1 + 0.5) < 0.6))
    for z in range(zi0, zi1 + 1):
        m.g[corner & (m.g[:, :, z] != 0), z] = M[edge]
    if slats:
        for z in range(zi0 + 1, zi1):
            if (z - zi0) % 2 == 0:
                sel = ring & (m.g[:, :, z] != 0)
                m.g[sel, z] = KR._tone(M[body], dark=True)
    if strap:
        sx = rnd.uniform(x0 + 1.5, x1 - 1.5)
        sel = (np.abs(X - sx) < 0.6) & (Y >= y0) & (Y <= y1)
        for z in range(zi0, zi1 + 1):
            m.g[sel & (m.g[:, :, z] != 0), z] = M[strap]
    # knock a corner off
    cx = x0 + 0.5 if rnd.random() < 0.5 else x1 - 0.5
    cy = y0 + 0.5
    i, j = K.idx(m, cx, cy)
    if 0 <= i < m.sx and 0 <= j < m.sy:
        m.g[i, j, zi1] = 0
        if rnd.random() < 0.5 and zi1 - 1 > zi0:
            m.g[i, j, zi1 - 1] = 0


def drum(m, cx, cy, r, z0, h, body, band, rnd, lid=True, dent=0.2):
    """An upright drum: rings, a dented side, a lid with a bung."""
    m.cylinder((cx, cy, z0), r, h, "z", body)
    for bz in (z0 + 1, z0 + h // 2, z0 + h - 2):
        sel = K.disc_mask(m, cx, cy, r - 0.8, r + 0.5)
        if 0 <= bz < m.sz:
            m.g[sel & (m.g[:, :, bz] != 0), bz] = M[band]
    X, Y = K.xy(m)
    d = np.hypot(X - cx, Y - cy)
    ang = np.arctan2(Y - cy, X - cx)
    # dents: knock out rim voxels on the camera side
    for z in range(z0 + 1, z0 + h - 1):
        sel = (d > r - 1.0) & (d <= r + 0.5) & (np.sin(ang) < -0.2) & (np.random.RandomState(abs(z * 7 + int(cx * 13) + 100)).rand(m.sx, m.sy) < dent)
        m.g[sel & (m.g[:, :, z] != 0), z] = 0
    top = z0 + h
    if lid and top < m.sz:
        KI.disc_slab(m, cx, cy, r - 0.6, top - 1, top, _tone_name(band, False))
        K.vox(m, cx + r * 0.4, cy + r * 0.3, top, "steel")


def blob(m, c, r, mat, seed, carve=0.18):
    """A lumpy ellipsoid (sack, tarp fold) with carved dents."""
    before = m.g.copy()
    m.ellipsoid(c, r, mat)
    new = (m.g != before)
    noise = np.random.RandomState(seed).rand(*m.g.shape)
    x, y, z = m._grid()
    shell = new & (noise < carve) & (z > 1)
    m.g[shell] = 0


def finish(m, seed, chip=0.04, bump=0.03, dapple=0.25, south=0.25, light=0.4):
    return KR.roughen(m, seed=seed, chip=chip, bump=bump, dapple=dapple, south=south, light=light)


def foliage(m, blobs, seed, carve=0.2, zmin=0):
    """Leafy mass like the hall tree: ellipsoids, carved holes, dapple,
    sunlit tops (same recipe as interior.build_planter_big)."""
    before = m.g.copy()
    for (c, r) in blobs:
        m.ellipsoid(c, r, "banner", only_empty=True)
    leaf = (m.g != before) & (m.g == M["banner"])
    x, y, z = m._grid()
    noise = np.random.RandomState(seed).rand(*m.g.shape)
    m.g[leaf & (noise < carve) & (z > zmin)] = 0
    leaf &= m.g != 0
    m.g[leaf & (noise > 0.7)] = M["olive"]
    m.g[leaf & (noise < carve + 0.07) & (noise >= carve)] = M["olive2"]
    m.g[leaf & (noise > 0.94)] = M["atlas_green"]
    h = m.heights()
    rs = np.random.RandomState(seed + 5)
    for (i, j) in zip(*np.nonzero(h)):
        k = h[i, j] - 1
        if leaf[i, j, k] and rs.rand() < 0.4:
            m.g[i, j, k] = M["olive"]
    return leaf


# ================================================================ models


def build_crates():
    m = V.Model(18, 14, 16)
    rnd = random.Random(11)
    # floor scuff plate under the stack
    m.box(-9, -7, 0, 9, 7, 0, "floor2")
    crate(m, -8, -6, 1, 1, 3, 8, "rusty", "rust2", rnd, strap="gunmetal", slats=True)
    crate(m, 2, -5, 1, 8, 2, 6, "opt_iron", "opt_iron2", rnd, strap="hazard")
    crate(m, -6, -4, 9, 0, 2, 14, "olive", "olive2", rnd, strap="gunmetal2", slats=True)    # offset on top
    crate(m, 3, 2, 1, 7, 6, 4, "gunmetal", "gunmetal2", rnd)
    # stencil marks on the fronts
    KI.face_cells(m, -6, -3, 4, 5, "ivory2", j=1)
    KI.face_cells(m, 4, 6, 3, 4, "hazard_k", j=2)
    # loose bits round the base
    for (x, y) in ((-8.5, -6.5), (8.5, -4.5), (1.5, -6.5), (-2.5, 5.5)):
        K.vox(m, x, y, 1, rnd.choice(["steel2", "rust2", "ore_grey"]))
    return finish(m, 12)


def build_barrels():
    m = V.Model(16, 12, 14)
    rnd = random.Random(21)
    drum(m, -4, 1, 3.4, 0, 11, "rusty", "rust2", rnd)
    drum(m, 3.5, 2, 3.0, 0, 9, "opt_iron", "hazard", rnd)
    drum(m, 0, -3.5, 2.6, 0, 7, "atlas_green2", "gunmetal", rnd, dent=0.3)
    # a lid leaning against them and a puddle of something dark
    m.box(5, -5, 0, 7, -4, 4, "gunmetal")
    KI.disc_slab(m, -5, -4, 2.2, 0, 1, "dark")
    K.vox(m, -6, -4.5, 1, "umbra_black")
    return finish(m, 22, chip=0.03, bump=0.02)


def build_pipes():
    """Pipe bundle that stands against a back wall, room side facing -y."""
    m = V.Model(32, 7, 16)
    rnd = random.Random(31)
    # brackets
    for x in (-13, -3, 7):
        m.box(x, 1, 0, x + 1, 3, 15, "gunmetal2")
        m.box(x - 1, 0, 0, x + 2, 3, 1, "dark")
    # three pipes at different heights and sizes, one stepping down
    m.cylinder((-16, 1.5, 12), 1.8, 32, "x", "pipe")
    m.cylinder((-16, -0.5, 7.5), 1.4, 32, "x", "copper")
    m.cylinder((-16, 2.0, 3.5), 1.1, 20, "x", "steel2")
    m.cylinder((4, 2.0, 3.5), 1.1, 1, "z", "steel2")                 # elbow up
    m.box(3, 1, 3, 5, 3, 7, "steel2")
    # flanges every few voxels
    for x in range(-15, 16, 6):
        for (y, z, r, mat) in ((1.5, 12, 2.4, "steel2"), (-0.5, 7.5, 2.0, "rust2")):
            m.cylinder((x, y, z), r, 0.9, "x", mat)
    # a valve wheel and a gauge
    m.cylinder((-6, -2.8, 7.5), 0.6, 2, "y", "steel")
    KI.ring_xz(m, -6, 7.5, 1.2, 2.2, -3.5, -2.5, "red")
    m.box(9, -2, 11, 11, -1, 14, "gunmetal")
    K.vox(m, 10, -2.5, 12, "lamp_green")
    # drips of grime and a leak stain under the copper line
    for x in (-10, 2, 12):
        m.box(x, -1, 0, x + 1, 0, 0, "umbra_black")
    m.anchor("lights", 10, -2.5)
    return finish(m, 32, chip=0.03, bump=0.02, dapple=0.3)


def build_cables():
    m = V.Model(14, 12, 6)
    rnd = random.Random(41)
    # junction box
    m.box(2, 0, 0, 6, 4, 5, "gunmetal")
    m.box(2, -0.5, 1, 6, 0, 4, "gunmetal2")
    K.vox(m, 3, -0.6, 3, "lamp_amber")
    K.vox(m, 5, -0.6, 3, "hazard")
    # coil: concentric rings at offsets, stacked a little crooked
    for k, (r, z, ox) in enumerate(((4.2, 0, 0), (3.4, 1, 0.4), (2.6, 2, 0.2), (3.8, 1, -0.3))):
        KI.disc_slab(m, -2.5 + ox, -1 + 0.3 * k, r, z, z + 1, "dark" if k % 2 else "corv_navy2", r0=r - 1.0)
    # loose cable ends snaking out
    pts = [(-6, -5, 0.5), (-3, -6, 0.5), (1, -4.5, 0.5), (4, -5.5, 0.5), (6.5, -4, 0.5)]
    for a, b in zip(pts, pts[1:]):
        line3(m, a, b, "rust2")
    line3(m, (2, 2, 0.5), (-1, 5, 0.5), "dark")
    line3(m, (-1, 5, 0.5), (-6, 4.5, 0.5), "dark")
    return finish(m, 42, chip=0.02, bump=0.03, dapple=0.2)


def build_junk():
    m = V.Model(16, 12, 9)
    rnd = random.Random(51)
    # toolbox
    m.box(-7, -5, 0, -1, -1, 4, "war_red2")
    m.box(-7, -5, 4, -1, -1, 4, "war_red")
    m.box(-5, -3.5, 5, -3, -2.5, 6, "gunmetal")
    m.box(-7, -5.5, 2, -1, -5, 2, "steel2")
    # gas bottle lying down
    m.cylinder((0, -3.5, 1.5), 1.5, 7, "x", "atlas_green")
    m.cylinder((7, -3.5, 1.5), 0.8, 1, "x", "brass")
    # small crate behind
    crate(m, -6, 1, 0, 0, 5, 6, "gunmetal", "gunmetal2", rnd, strap="hazard")
    # spare parts: a wheel, a plate, bolts
    KI.disc_slab(m, 4, 3, 2.4, 0, 2, "dark", r0=1.0)
    m.box(1, 0, 0, 3, 1, 1, "steel")
    for k in range(7):
        K.vox(m, rnd.uniform(-7, 7), rnd.uniform(-5.5, 5.5), 0, rnd.choice(["steel2", "brass", "steel", "rust2"]))
    return finish(m, 52, chip=0.03, bump=0.02)


def build_sacks():
    m = V.Model(16, 12, 8)
    rnd = random.Random(61)
    crate(m, 1, 0, 0, 7, 5, 4, "rusty", "rust2", rnd)
    # tarp draped over the crate
    blob(m, (4, 2.5, 3.5), (4.4, 3.4, 2.6), "olive2", 62, carve=0.12)
    # sacks, fat and slumped
    for k, (x, y, rx, ry, rz) in enumerate(((-5, -2, 3.2, 2.6, 2.6), (-1.5, -3.5, 2.8, 2.2, 2.2), (-4, 2.5, 2.8, 2.4, 3.0))):
        blob(m, (x, y, rz - 0.4), (rx, ry, rz), "atlas_cream2" if k != 1 else "ochre2", 63 + k)
        K.vox(m, x, y, int(rz * 2 - 0.5), "rust2")                    # tie
    return finish(m, 64, chip=0.0, bump=0.02, dapple=0.3, south=0.3)


def build_bush():
    m = V.Model(14, 14, 18)
    rnd = random.Random(71)
    # battered tub: uneven rim, dents, a rust band
    for z in range(5):
        rr = 5.2 - 0.6 + 0.6 * z / 4
        KI.disc_slab(m, 0, 0, rr, z, z + 1, "opt_iron")
    KI.disc_slab(m, 0, 0, 5.6, 4, 5, "opt_iron2", r0=4.4)
    KI.disc_slab(m, 0, 0, 4.4, 3, 4, "rust2")
    KI.shell_paint(m, 1, 2, "rusty")
    # stems
    for (x, y, z1) in ((0, 0, 9), (1.5, -1, 8), (-1.5, 1, 8)):
        m.cylinder((x, y, 4), 0.6, z1 - 4, "z", "rusty")
    blobs = [((0, 0, 10.5), (5.6, 5.4, 4.2)), ((2.8, -2.0, 9), (3.4, 3.2, 3.0)),
             ((-3.0, 1.8, 9.5), (3.2, 3.4, 3.0)), ((0.6, 1.2, 14), (3.8, 3.6, 2.8)),
             ((-1.8, -3.0, 8.5), (2.8, 2.6, 2.4)), ((3.4, 2.6, 11.5), (2.4, 2.4, 2.2))]
    foliage(m, blobs, 72, carve=0.2, zmin=7)
    # a few flowers and fallen leaves
    h = m.heights()
    for k in range(5):
        i, j = rnd.randrange(m.sx), rnd.randrange(m.sy)
        if h[i, j] > 10:
            m.g[i, j, h[i, j] - 1] = M[rnd.choice(["ochre", "war_red", "ivory"])]
    for (x, y) in ((-6, -5.5), (5.5, -6), (6, 4)):
        K.vox(m, x, y, 0, "olive2")
    return finish(m, 73, chip=0.0, bump=0.0, dapple=0.1, south=0.2)


def build_grass():
    m = V.Model(12, 12, 16)
    rnd = random.Random(81)
    KI.round_box(m, -5, -5, 0, 5, 5, 4, "gunmetal2", r=0)
    m.g[K.ring_of_rect(m, -5, -5, 5, 5) & (m.g[:, :, 3] != 0), 3] = M["steel2"]
    inner = K.rect_mask(m, -4, -4, 4, 4)
    m.g[inner, 3] = 0
    m.g[inner, 2] = M["rust2"]
    # blades: thin leaning lines of varying height and green
    for k in range(34):
        x, y = rnd.uniform(-3.8, 3.8), rnd.uniform(-3.8, 3.8)
        hgt = rnd.uniform(5, 11.5)
        lean = rnd.uniform(0, math.tau)
        lx, ly = math.cos(lean) * hgt * 0.25, math.sin(lean) * hgt * 0.25
        mat = rnd.choice(["banner", "olive", "olive2", "atlas_green", "banner"])
        line3(m, (x, y, 3), (x + lx, y + ly, 3 + hgt), mat)
        if rnd.random() < 0.2:
            K.vox(m, x + lx, y + ly, int(3 + hgt), rnd.choice(["ochre", "ivory2"]))
    return finish(m, 82, chip=0.0, bump=0.0, dapple=0.15, south=0.2)


def build_vent():
    m = V.Model(14, 8, 12)
    m.box(-6, -2, 0, 6, 4, 10, "gunmetal")
    m.box(-7, -3, 0, 7, 4, 1, "dark")
    # fan cage on the front
    KI.disc_xz(m, -1, 5.5, 3.6, -3, -2, "dark")
    KI.ring_xz(m, -1, 5.5, 2.8, 3.6, -3, -2, "steel2")
    for a in range(4):
        ang = a * math.pi / 2 + 0.4
        line3(m, (-1, -2.6, 5.5), (-1 + math.cos(ang) * 2.8, -2.6, 5.5 + math.sin(ang) * 2.8), "steel")
    K.vox(m, -1, -2.6, 5, "steel")
    # duct going up into the wall
    m.box(2, 1, 10, 5, 4, 12, "steel2")
    # warning plate and grime streaks
    m.box(3, -2.5, 6, 5, -2, 8, "hazard")
    m.box(3.5, -2.6, 6.5, 4.5, -2.5, 7.5, "hazard_k")
    for x in (-5, 4):
        m.box(x, -2.5, 0, x, -2, 3, "umbra_black")
    return finish(m, 92, chip=0.03, bump=0.02, dapple=0.3, south=0.35)


def build_canisters():
    m = V.Model(12, 10, 12)
    rnd = random.Random(101)
    m.box(-6, -1, 0, 6, 5, 1, "gunmetal2")                       # rack base
    m.box(-6, 4, 0, 6, 5, 11, "gunmetal2")                       # back frame
    m.box(-6, 3, 8, 6, 5, 9, "steel2")                           # strap rail
    for k, x in enumerate((-4, 0, 4)):
        h = rnd.choice((8, 9, 10))
        mat = ("war_red", "atlas_green", "opt_yellow")[k]
        m.cylinder((x, 1.5, 1), 1.7, h - 1, "z", mat)
        KI.disc_slab(m, x, 1.5, 1.9, 3, 4, "hazard_k")
        m.cylinder((x, 1.5, h), 0.7, 1.5, "z", "brass")
    # a spare one fallen over in front
    m.cylinder((-5, -3, 1.6), 1.6, 8, "x", "war_red2")
    m.cylinder((3, -3, 1.6), 0.7, 1.5, "x", "brass")
    return finish(m, 102, chip=0.03, bump=0.02)


MODELS = {
    "vx_int_clut_crates": build_crates,
    "vx_int_clut_barrels": build_barrels,
    "vx_int_clut_pipes": build_pipes,
    "vx_int_clut_cables": build_cables,
    "vx_int_clut_junk": build_junk,
    "vx_int_clut_sacks": build_sacks,
    "vx_int_clut_bush": build_bush,
    "vx_int_clut_grass": build_grass,
    "vx_int_clut_vent": build_vent,
    "vx_int_clut_canisters": build_canisters,
}


def resolve(a):
    if a in MODELS:
        return a
    if "vx_int_clut_" + a in MODELS:
        return "vx_int_clut_" + a
    sys.exit("unknown model %s (choose from %s)" % (a, ", ".join(MODELS)))


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [resolve(a) for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
