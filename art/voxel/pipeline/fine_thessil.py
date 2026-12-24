"""The Thessil's two ships, in the fine style (fine_kit.py): grown hulls of
wood, copper and leaf, with pink engines. Built, mounted and exported by
fine_hulls.py.

  vx_ship_samara   S  scout: a winged seed, two long leaf wings raked forward
  vx_ship_arbour   M  garden freighter: three open gardens under copper ribs

Earned, never sold (content.json HULLS "earned"). Colours: the "thessil" book.
"""
import numpy as np

import fine_wear as FW
import voxlib as V
from fine_kit import pchip
from fine_works import Rig

LEAF, LEAF2, DARK, DARK2 = "th_deep", "th_deep2", "th_dark", "th_dark2"
LIME, LIME2, CU, CU2 = "th_lime", "th_lime2", "th_copper", "th_copper2"
WOOD, WOOD2, BARK, BARK2 = "wood_warm", "wood_warm2", "th_bark", "th_bark2"
GLOW = ("th_petal2", "th_petal", "th_bloom", "lamp_white")
# how grown things age (fine_wear.py): leaves darken and copper goes green.
# Only rows of their own book, so no other hull is touched.
DIRT = {
    LEAF: (LEAF2, DARK, LEAF2), LEAF2: (DARK, DARK2, LEAF), DARK: (DARK2, DARK2, LEAF2),
    LIME: (LIME2, LEAF2, LEAF), LIME2: (LEAF2, DARK, LEAF),
    CU: (CU2, BARK, "th_teal"), CU2: (BARK, BARK2, "th_teal"),
}
for _a, _t in DIRT.items():
    FW.DIRT[_a] = _t
    FW.KNOWN[V.M[_a]] = True
    for _k in range(3):
        FW.TABLE[_k, V.M[_a]] = V.M[_t[_k]]


def cargo(m, pts):
    for x, y in pts:
        for s in (1, -1):
            m.anchor("cargo", x, y * s)


def leaf(m, a, b, w, z0, z1, bow=0.0, lift=2.0, thick=2.2, full=0.4, veins=7, rim=None, blade=(LEAF, LEAF2), rib=CU, both=True):
    """A leaf lying from its stem a to its point b (x, |y|), w to each side,
    z0 at the stem and z1 at the point, arched up by `lift` between them and
    drooping to its edges. `bow` bends the midrib. Copper midrib and veins."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    L = np.hypot(*(b - a))
    d, n = (b - a) / L, np.array([-(b - a)[1], (b - a)[0]]) / L
    y2 = m.a2 if both else m.y2
    t = ((m.x2 - a[0]) * d[0] + (y2 - a[1]) * d[1]) / L
    tc = np.clip(t, 0, 1)
    u = (m.x2 - a[0]) * n[0] + (y2 - a[1]) * n[1] - bow * np.sin(np.pi * tc)
    wide = w * np.where(tc < full, np.sin(np.minimum(tc / full, 1) * np.pi / 2) ** 0.75, np.cos(np.maximum(tc - full, 0) / (1 - full) * np.pi / 2) ** 0.85)
    on = (t > 0) & (t < 1) & (np.abs(u) < wide)
    top = z0 + (z1 - z0) * tc + lift * np.sin(np.pi * tc) - 1.6 * (np.abs(u) / w) ** 2
    th = thick * (1 - 0.45 * tc)
    body = on[:, :, None] & (m.Z < top[:, :, None]) & (m.Z > (top - th)[:, :, None])
    m.fill(body, blade[0])
    # side veins sweep towards the point; the blade darkens on one side of each
    q = np.mod(tc * veins - np.abs(u) / w * 1.15, 1.0)
    m.ink(on & (q > 0.62), blade[1], only=(blade[0],))
    m.ink(on & (q < 0.36 / L * veins * 1.6) & (np.abs(u) < wide * 0.86), rib, only=blade)
    m.ink(on & (wide - np.abs(u) < 0.9), rim or blade[0], only=(*blade, rib))
    spine = (t > -0.02) & (t < 0.985) & (np.abs(u) < 1.5 - 0.95 * tc)
    m.fill(spine[:, :, None] & (m.Z < (top + 0.7)[:, :, None]) & (m.Z > (top - th)[:, :, None]), rib)
    m.keep |= (np.abs(u) < 2.4) & (t > 0) & (t < 1)
    return on


def leaf_fin(m, x0, x1, z0, z1, w, thick=1.6):
    """The tail leaf, on edge over the stern: stem at (x0, z0), point at (x1, z1)."""
    L = np.hypot(x1 - x0, z1 - z0)
    d = ((x1 - x0) / L, (z1 - z0) / L)
    t = ((m.X - x0) * d[0] + (m.Z - z0) * d[1]) / L
    u = (m.X - x0) * -d[1] + (m.Z - z0) * d[0]
    tc = np.clip(t, 0, 1)
    wide = w * np.sin(np.pi * np.clip(tc * 0.9 + 0.1, 0, 1) ** 0.8) ** 0.8
    on = (t > 0) & (t < 1) & (np.abs(u) < wide)
    m.fill(on & (m.AY < thick / 2), LEAF)
    m.fill(on & (m.AY < thick / 2) & (np.mod(tc * 6 - np.abs(u) / w, 1) > 0.66), LEAF2)
    m.fill(on & (m.AY < thick / 2 + 0.3) & (wide - np.abs(u) < 1.3), LIME)
    m.fill((t > 0) & (t < 0.95) & (np.abs(u) < 0.6) & (m.AY < thick / 2 + 0.5), CU)


def husk(m, st, top=2.2, bot=2.2):
    """The hull itself: planks of warm wood from bow to stern. Returns its
    mask; q says how far round it a voxel sits."""
    body = m.loft(st, WOOD, top=top, bot=bot)
    st = np.asarray(st, float)
    zm = pchip(st[:, 0], st[:, 3], m.X[:, 0, 0])[:, None, None]
    hw = np.maximum(pchip(st[:, 0], st[:, 1], m.X[:, 0, 0]), 0.6)[:, None, None]
    up = np.maximum(pchip(st[:, 0], st[:, 4] - st[:, 3], m.X[:, 0, 0]), 0.6)[:, None, None]
    ang = np.arctan2((m.Z - zm) / up, m.AY / hw)
    grain = np.mod(ang * 5.6 + 0.12 * np.sin(m.X * 0.31), 1)
    m.paint(body & (grain < 0.16), WOOD2, only=(WOOD,))
    m.paint(body & (m.Z < zm - 3.4), BARK, only=(WOOD, WOOD2))
    return body, zm


def scales(m, mask, x0, x1, step=4.6, wave=0.9):
    """Leaves lapping back over the shoulders like a pangolin's."""
    k = np.floor(m.AY / 4.6)
    s = np.abs(np.mod(m.AY / 4.6, 1) - 0.5) * 2
    q = np.mod(m.X / step + s ** 2 * wave * 0.5 + 0.5 * np.mod(k, 2), 1)
    on = mask & (m.X > x0) & (m.X < x1)
    m.paint(on, LEAF)
    m.paint(on & (q < 0.2), DARK)
    m.paint(on & (q > 0.8), LEAF2)


def hoop(m, st, x, w, mat, out=0.9, zlo=None):
    """A band round the hull at x, standing `out` proud of it."""
    st = np.asarray(st, float)
    hw, z0, zm, z1 = (float(pchip(st[:, 0], st[:, k], x)) for k in range(1, 5))
    up = m.Z >= zm
    r = (m.AY / (hw + out)) ** 2.2 + (np.abs(m.Z - zm) / np.where(up, z1 - zm + out, zm - z0 + 0.2)) ** 2.2
    m.fill((np.abs(m.X - x) < w / 2) & (r < 1) & (m.Z > (z0 if zlo is None else zlo)), mat)


def arms(m, key, x, y, z, k=1.0):
    """The two copper arms it holds on with, curling in ahead of the bow.
    They close on whatever its tractor brings in."""
    m.pair("vx_wk_%s_arm" % key, (x, y, z), lambda: arm(m, x, y, z, k), flip=("sweep",), move="turn", axis="z", drive=["tractor", "salvage"], sweep=0.34, side=True)


def arm(m, x, y, z, k):
    P = [(x, y, z), (x + 9 * k, y + 5.2 * k, z + 0.6), (x + 17 * k, y + 5.6 * k, z + 0.2), (x + 26 * k, y + 0.6 * k, z - 1.0)]
    for i, (r, r2) in enumerate(((2.4, 2.3), (2.3, 2.1), (2.1, 0.7))):
        m.tube(P[i], P[i + 1], r * k, CU, r2=r2 * k)
    for p in P[1:3]:
        m.tube((p[0] - 0.9, p[1], p[2]), (p[0] + 0.9, p[1], p[2]), 2.8 * k, CU2)


def bloom_bell(m, x0, y, z, r, length):
    """An engine like a trumpet flower: copper outside, petals at the mouth."""
    m.bell(x0, y, z, r, length, shell=CU, lip="th_petal2", band=CU2, glow=GLOW, rim="th_petal")
    rr = np.hypot((m.AY if y else m.Y) - y, m.Z - z)
    an = np.arctan2(m.Z - z, (m.AY if y else m.Y) - y)
    t = (m.X - x0) / length
    m.fill((t >= 0) & (t < 0.34) & (rr <= r + 0.7 * np.abs(np.cos(an * 4))) & (rr > r - 0.9), "th_petal")
    m.fill((t >= 0.12) & (t < 0.34) & (rr <= r + 0.7 * np.abs(np.cos(an * 4))) & (rr > r - 0.4), "th_petal2")


def lamps(m, body, zl, x0, x1, step=6.0, on=3.2):
    """The lit seam under the flanks."""
    m.paint(body & (np.abs(m.Z - zl) < 0.75) & (m.X > x0) & (m.X < x1) & (np.mod(m.X, step) < on), "th_bloom", only=(WOOD, WOOD2, BARK))


# ------------------------------------------------------------------ samara


def samara():
    """A maple key with a pilot in it: a fat seed of a hull, two leaves twice
    its width raked ahead of it, two more behind, and one on edge for a tail."""
    m = Rig(104, 82, 35, 0.5)
    m.book = "thessil"
    st = [(-41, 6.0, 4.6, 9.4, 14.4), (-30, 8.6, 2.8, 9.4, 17.6), (-14, 11.6, 1.4, 9.2, 20.4), (2, 12.0, 1.0, 9.0, 20.6),
          (16, 9.8, 1.4, 8.4, 17.0), (28, 6.4, 2.2, 7.4, 12.2), (37, 3.0, 3.2, 6.2, 8.4), (42, 0.8, 4.2, 5.6, 6.6)]
    # rear leaves first: the hull grows over their stems
    leaf(m, (-21, 6), (-43, 29), 7.4, 9.0, 8.6, bow=-2.4, lift=2.0, veins=6)
    body, zm = husk(m, st)
    scales(m, body & (m.Z > zm - 0.4 + np.maximum(m.X - 6, 0) * 0.22), -14, 17)
    # the wings, on copper shoulders
    leaf(m, (-9, 8), (35, 40.4), 9.4, 11.6, 9.2, bow=3.8, lift=3.6, thick=2.8, full=0.44, veins=9)
    m.tube((-10, 7.6, 11), (-2, 15.6, 13.0), 2.6, CU, r2=1.6)
    m.tube((-20, 6, 9.4), (-26, 13, 10.0), 2.2, CU, r2=1.2)
    for x in (-14.4, 3.4):
        hoop(m, st, x, 2.0, LIME, zlo=6.0)
    hoop(m, st, -31, 1.6, LIME2, 0.7, zlo=6.0)
    hoop(m, st, -37.6, 1.6, CU, 0.7)
    lamps(m, body, 5.8, -32, 38)
    # cockpit: blue glass in a copper frame, low over the bow
    m.canopy([(11, 6.4, 11, 14.4, 18.6), (16, 7.4, 10, 13.0, 19.0), (23, 6.0, 8.6, 11.2, 16.4), (30, 3.6, 7, 9.2, 12.4), (35, 1.2, 6, 7.6, 8.8)],
             CU, bows=(17, 25.4), rim=0.8)
    m.anchor("seat", 20.5, 0)
    leaf_fin(m, -18, -47, 17.5, 33.0, 4.4)
    arms(m, "samara", 30, 5.2, 4.6, 0.8)
    for s in (1, -1):
        m.anchor("muzzle", 51, 5.4 * s)
    # flowers for engines: one in the middle, one under each shoulder
    m.tube((-28, 8.6, 8.4), (-41, 8.8, 8.0), 3.7, CU, r2=3.2)
    m.paint((np.hypot(m.AY - 8.7, m.Z - 8.2) < 4.2) & (np.mod(m.X, 3) < 1) & (m.X < -30), CU2, only=(CU,))
    bloom_bell(m, -49, 0, 9.6, 5.2, 9)
    bloom_bell(m, -48, 8.8, 8.0, 3.8, 8)
    m.anchor("door", 1, 9.5)
    m.anchor("tractor", 0, 0)
    m.lamp(1, 11.0, "lamp_amber", 0.5)
    m.edges({DARK: LEAF2, CU2: CU, WOOD2: WOOD}, 1.0)
    m.nav(31.6, 38.0, -44.6)
    cargo(m, [(-24, 7), (-8, 9), (8, 8)])
    return m


# ------------------------------------------------------------------ arbour


def bed(m, x0, x1, hw, z, seed):
    """An open garden sunk into the back: soil, paths of water, bushes, a few
    flowers and fruit. Every one is planted differently."""
    rng = np.random.default_rng(seed)
    cx, hl = (x0 + x1) / 2, (x1 - x0) / 2
    pit = (np.abs((m.x2 - cx) / hl) ** 4 + np.abs(m.y2 / hw) ** 4) < 1
    lip = ((np.abs((m.x2 - cx) / (hl + 1.1)) ** 4 + np.abs(m.y2 / (hw + 1.1)) ** 4) < 1) & ~pit
    P = pit[:, :, None]
    m.fill(P & (m.Z > z), "empty")
    m.fill(P & (m.Z <= z) & (m.Z > z - 2.5), BARK2)
    m.fill(lip[:, :, None] & (m.Z > z - 2) & (m.Z < z + 5.0), CU, only_solid=True)
    m.keep |= pit | lip
    greens = (LEAF, LEAF2, LIME, LIME2, "th_sage", "th_sage2")
    spots = []
    for _ in range(300):
        if len(spots) >= 9:
            break
        x, y = cx + rng.uniform(-0.8, 0.8) * hl, rng.uniform(-0.78, 0.78) * hw
        r = rng.uniform(1.7, 3.2)
        if all(np.hypot(x - a, y - b) > (r + c) * 0.72 for a, b, c in spots):
            spots.append((x, y, r))
    for i, (x, y, r) in enumerate(spots):
        g = greens[rng.integers(len(greens))]
        h = z + r * rng.uniform(0.7, 1.7)
        dark = {LEAF: DARK, LEAF2: DARK2, LIME: LIME2, LIME2: LEAF2, "th_sage": "th_sage2", "th_sage2": LEAF2}[g]
        e = ((m.X - x) ** 2 + (m.Y - y) ** 2) / r ** 2 + ((m.Z - h) / (r * 0.95)) ** 2
        lump = 0.22 * np.sin(m.X * 2.1 + i) * np.sin(m.Y * 2.3 + 2 * i) * np.sin(m.Z * 1.9)
        m.fill((np.hypot(m.X - x, m.Y - y) < 0.55) & (m.Z > z) & (m.Z < h), BARK)
        m.fill((e + lump < 1), g)
        m.fill((e + lump < 1) & (np.sin(m.X * 1.7 + m.Y * 1.3 + m.Z * 2.2 + i) > 0.55), dark)
        if i % 2 == 0:                                                 # in flower, or in fruit
            col = ("th_bloom", "th_petal", "th_petal2", "th_eye")[rng.integers(4)]
            for _ in range(5):
                a, b = rng.uniform(0, 2 * np.pi), rng.uniform(0.3, 1.2)
                q = (x + r * np.cos(a) * np.cos(b), y + r * np.sin(a) * np.cos(b), h + r * 0.95 * np.sin(b))
                m.fill((m.X - q[0]) ** 2 + (m.Y - q[1]) ** 2 + (m.Z - q[2]) ** 2 < 0.8, col)


def rib(m, x, hw, z, h, r=1.0, y0=0.0):
    """A copper rib from flank to flank over a garden."""
    q = np.hypot(m.Y / hw, (m.Z - z) / h)
    d = np.abs(q - 1) * min(hw, h)
    m.fill((np.hypot(m.X - x, d) < r) & (m.Z > z - 5), CU)
    m.fill((np.hypot(m.X - x, d) < r) & (m.Z > z - 5) & (np.mod(np.degrees(np.arctan2(m.Z - z, m.Y)), 30) < 5), CU2)


def arbour():
    """A garden that flies: a long wooden boat with three beds open to the sky
    under a trellis of copper ribs, small leaves at the bow and the stern."""
    m = Rig(138, 78, 36, 0.58)
    m.book = "thessil"
    st = [(-52, 8.0, 4.6, 10.4, 16.4), (-40, 12.0, 2.4, 10.4, 19.6), (-14, 14.4, 1.2, 10.2, 21.0), (16, 14.0, 1.0, 10.0, 21.0),
          (32, 11.0, 1.4, 9.4, 18.6), (46, 7.0, 2.4, 8.2, 13.4), (55, 3.4, 3.4, 6.8, 9.2), (60, 0.9, 4.6, 6.2, 7.2)]
    leaf(m, (-34, 9), (-57, 37), 8.0, 10.4, 9.6, bow=-2.4, lift=2.0, veins=6)
    leaf(m, (29, 8), (50, 37), 8.4, 9.6, 8.6, bow=2.8, lift=2.8, veins=6)
    body, zm = husk(m, st, top=2.5)
    scales(m, body & (m.Z > zm - 0.6 + np.maximum(m.X - 24, 0) * 0.3), -48, 36, 5.2)
    m.tube((-32, 9, 10.4), (-39, 16.5, 11.8), 2.4, CU, r2=1.3)
    m.tube((27, 8, 9.6), (33, 15.0, 11.6), 2.6, CU, r2=1.5)
    lamps(m, body, 6.4, -44, 54)
    # three gardens, two ribs over each and a pair of rails along the top
    for i, x in enumerate((-33, -11, 11)):
        bed(m, x - 9.4, x + 9.4, 9.4, 15.8, 40 + i * 7)
    for x in (-33, -11, 11):
        for q in (-6.2, 6.2):
            rib(m, x + q, 13.4, 15.5, 15.4, 1.05)
        for a in (np.radians(58), np.radians(122)):
            y, z = 13.4 * np.cos(a), 15.5 + 15.4 * np.sin(a)
            m.fill((np.hypot(m.Y - y, m.Z - z) < 0.75) & (np.abs(m.X - x) < 8.4), CU)
        for q in (-6.2, 6.2):
            m.fill((np.abs(m.X - x - q) < 0.9) & (np.abs(m.Z - 30.8) < 0.9) & (m.Y ** 2 < 0.8), "th_bloom")
    for x in (-44.4, 23.2):
        hoop(m, st, x, 1.8, LIME, zlo=6.4)
    hoop(m, st, -49.4, 1.7, CU, 0.7)
    m.canopy([(28, 6.8, 13, 16.6, 20.6), (33, 8.0, 12, 15.0, 21.4), (40, 6.8, 9.6, 12.8, 18.6), (47, 4.4, 8, 10.4, 14.2), (53, 1.6, 7, 8.4, 9.8)],
             CU, bows=(34, 43), rim=0.8)
    m.anchor("seat", 38, 0)
    arms(m, "arbour", 46, 6.0, 5.0, 0.8)
    for s in (1, -1):
        m.anchor("muzzle", 67, 6.0 * s)
    m.tube((-38, 11.0, 8.4), (-53, 11.0, 8.2), 4.2, CU, r2=3.8)
    m.paint((np.hypot(m.AY - 11, m.Z - 8.2) < 4.8) & (np.mod(m.X, 3.4) < 1.1) & (m.X < -41), CU2, only=(CU,))
    bloom_bell(m, -64, 0, 11.0, 6.2, 12)
    bloom_bell(m, -61, 11.0, 8.2, 4.6, 9)
    m.anchor("door", 22, 11.5)
    m.anchor("tractor", 0, 0)
    m.lamp(22, 13.0, "lamp_amber", 0.6)
    m.edges({DARK: LEAF2, CU2: CU, WOOD2: WOOD}, 1.0)
    m.nav(48, 34.6, -57)
    cargo(m, [(-40, 10), (0, 13), (20, 12)])
    return m


MODELS = {"vx_ship_samara": samara, "vx_ship_arbour": arbour}
USED = {"samara": (26, dict(dirt=0.8, chips=0.7, rust=0.0)), "arbour": (40, dict(dirt=0.8, chips=0.7, rust=0.0))}
