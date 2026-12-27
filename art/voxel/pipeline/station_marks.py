"""Galaxy at Large: the biggest LANDMARKS on the stations' decks, in whole
blocks: the foot of the tower (each station's own is station_towers.py, on the
porch and the calm() of this file) and the listening dish. Everything smaller
is in half-size blocks: deck_marks.py (landmarks) and deck_homes.py (housing,
trams, the tube).

Run from the repo root:
    python3 art/voxel/pipeline/station_marks.py [names...] [--fast]

Grid as in interior.py: 16 voxels to a floor tile, x = east, +y = NORTH,
z = up; the camera sees top and SOUTH (-y) faces. The tower's foot comes in
the hall kits' looks (depth.py STYLES).

| Model | Size | What |
|---|---|---|
| vx_sm_core_l, _m, _r | 78x234x176 each | the tower's foot: three drums, terraces, a porch with lift doors |
| vx_sm_dish_l, _r | 102x182x118 each | listening dish on its mount |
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
from depth import LEAF, STYLES, name_seed, vine, vox  # noqa: E402

M = V.M
line3 = KL.line3
LEAVES = ("leaf1", "leaf2", "leaf3", "leaf2")


class Big:
    """Draws on a model with every length times f: a crane or a vat at its
    real size, its curves cut in the same fine voxels as everything else."""

    def __init__(self, m, f):
        self.m, self.f = m, f

    def box(self, x0, y0, z0, x1, y1, z1, mat, **kw):
        f = self.f
        self.m.box(x0 * f, y0 * f, z0 * f, x1 * f, y1 * f, z1 * f, mat, **kw)

    def round_box(self, x0, y0, z0, x1, y1, z1, mat):
        f = self.f
        KI.round_box(self.m, *(round(v * f) for v in (x0, y0, z0, x1, y1, z1)), mat)

    def slab(self, x, y, r, z0, z1, mat, r0=0.0):
        f = self.f
        KI.disc_slab(self.m, x * f, y * f, r * f, round(z0 * f), round(z1 * f), mat, r0=r0 * f)

    def line(self, a, b, mat, r=0.5):
        line3(self.m, tuple(v * self.f for v in a), tuple(v * self.f for v in b), mat, r=r * self.f)

    def ball(self, c, r, mat, **kw):
        self.m.ellipsoid(tuple(v * self.f for v in c), tuple(v * self.f for v in r), mat, **kw)


def bush(m, x, y, z, r, rnd, mats=LEAVES):
    for _ in range(4):
        m.ellipsoid((x + rnd.uniform(-r, r) * 0.4, y + rnd.uniform(-r, r) * 0.4, z + rnd.uniform(0, r) * 0.6),
                    (r * rnd.uniform(0.55, 0.85), r * rnd.uniform(0.5, 0.8), r * rnd.uniform(0.5, 0.8)), rnd.choice(mats), only_empty=True)


# ============================================================ the five looks


SOFT = {"lamp_amber": "window_dim", "lamp_white": "fabric_oat", "furnace": "fire_orange", "red_glow": "neon_red", "ember": "fire_deep",
        "red_glow_dim": "neon_red2", "cyan": "neon_cyan", "teal_glow": "teal_glow_dim", "opt_yellow": "opt_yellow2"}


def calm(m, seed):
    """These stay in whole voxels (in halves the towers alone would take 80 MB
    of graphics memory), so they are kept quiet instead: lamps no brighter
    than a window, a third of the rooms dark, and no speckle: weather lies on them in
    broad patches, a shade darker or lighter."""
    rnd = np.random.RandomState(seed)
    g = m.g
    was = g.copy()
    for a, b in SOFT.items():
        g[was == M[a]] = M[b]
    i, j, k = np.nonzero(was == M["window_dim"])         # the other rooms
    room = rnd.rand(64, 64, 64)[i // 9 % 64, j // 9 % 64, k // 10 % 64]
    g[i, j, k] = np.where(room < 0.34, M["glass"], M["neon_amber2"])
    small = rnd.rand(*(n // 11 + 3 for n in g.shape))        # patches: smooth noise from a coarse grid
    for ax, n in enumerate(g.shape):
        at = np.arange(n) / 11.0
        lo = at.astype(int)
        t = at - lo
        t = (t * t * (3 - 2 * t)).reshape([-1 if q == ax else 1 for q in range(3)])
        small = np.take(small, lo, ax) * (1 - t) + np.take(small, lo + 1, ax) * t
    keep = set(KR.KEEP) | set(KR._LIV_ID)
    was = g.copy()
    for mat in np.unique(was):
        if mat and int(mat) not in keep:
            q = was == mat
            g[q & (small < 0.33)] = KR._tone(int(mat), dark=True)
            g[q & (small > 0.72)] = KR._tone(int(mat), dark=False)
    return m


def porch(m, st, rnd, rib_a, rib_b):
    """The tower's way in."""
    s = STYLES[st]
    # the way in, to the south: a porch two storeys high, four lift doors
    m.box(-44, -106, 3, 44, -80, 42, s["body"])
    m.box(-48, -113, 38, 48, -80, 43, s["dark"])
    KI.shell_paint(m, 38, 43, s["trim"])
    for x in range(-42, 43, 12):                             # its roof is planted, or patched
        if st in ("white", "gilt"):
            bush(m, x, -98, 43, 4.5, rnd)
        else:
            KI.round_box(m, x - 4, -103, 43, x + 4, -92, 46 + (x // 12) % 2 * 2, rib_b if x % 24 else rib_a)
    KI.face_paint(m, -47, 47, 39, 41, s["dim"])
    m.box(-34, -107, 27, 34, -105, 36, s["dark"])            # its board
    for x in range(-30, 31, 6):
        m.box(x, -107.9, 29, x + 3.4, -106, 34, s["glow"] if x % 4 else s["dim"])
    for x in (-32, -11, 11, 32):
        m.box(x - 8, -107, 5, x + 8, -104, 26, s["dark"])
        m.box(x - 6.5, -106, 5, x - 0.5, -103, 24, "steel")
        m.box(x + 0.5, -106, 5, x + 6.5, -103, 24, "steel")
        m.box(x - 0.6, -107, 9, x + 0.6, -105, 20, s["glow"])
    for x in (-46, 46):                                      # pillars of the porch
        m.box(x - 3, -112, 3, x + 3, -106, 39, rib_a)
        m.box(x - 1, -112.9, 8, x + 1, -111, 34, s["glow"])


def build_core(st):
    """The tower's foot, as wide as the tower is from space: three drums, each
    set back from the one below, terraces on the setbacks, rows of lit
    storeys (a storey is 20 voxels, a person 26), a shaft that runs on up."""
    s = STYLES[st]
    m = V.Model(234, 234, 176)
    rnd = random.Random(name_seed(st) + 5)
    X, Y = K.xy(m)
    a = np.arctan2(Y, X)
    R = np.hypot(X, Y)
    KI.disc_slab(m, 0, 0, 116, 0, 3, s["dark"])
    KI.disc_slab(m, 0, 0, 115, 3, 4, s["trim"], r0=112)
    KI.disc_slab(m, 0, 0, 111, 3, 5, s["slab"][0])
    n = {"": 16, "white": 24, "clan": 13, "hive": 15, "gilt": 20, "oruun": 20}[st]
    rib_a, rib_b = (s["body"], s["trim"]) if st == "gilt" else (s["trim"], s["body"])
    near = np.abs(((a * n / math.tau) % 1.0) - 0.5) * R * math.tau / n
    mid = np.abs((((a + math.pi / n) * n / math.tau) % 1.0) - 0.5) * R * math.tau / n
    drums = ((5, 68, 92), (68, 124, 68), (124, 170, 46))
    for d, (z0, z1, r1) in enumerate(drums):
        for z in range(z0, z1):
            t = (z - z0) / float(z1 - z0)
            r = {"": r1, "white": r1 - 5 * math.sin(t * math.pi), "clan": r1 + 3 - 8 * t,
                 "hive": r1 - 7 + 10 * abs(2 * t - 0.9) ** 1.4, "gilt": r1 - 3 * (int(t * 4) % 2), "oruun": r1 - 3 * math.sin(t * math.pi)}[st]
            KI.disc_slab(m, 0, 0, r, z, z + 1, s["body"], r0=max(r - 9, 0))
            skin = (R < r) & (R > r - 2)
            f = (z - z0) % 20                                # storeys: a lit row, a sill, a band of light
            if 8 <= f < 16 and z < z1 - 6:
                w = mid < (6.5 if st != "clan" else 5)
                lit = (np.floor((a + math.pi) * n / math.tau + 0.5) * 7 + d * 5 + (z - z0) // 20 * 3) % 5
                bar = (np.floor(X) + np.floor(Y)) % 7 == 0
                m.g[skin & w, z] = M[s["dark"]]
                m.g[skin & w & ~bar & (lit > 0.5), z] = M[s["dim"]]
                m.g[skin & w & ~bar & (lit > 3.5) & (f < 14), z] = M[s["glow"]]
            elif f in (17, 19):
                m.g[skin, z] = M[s["trim"]]
            elif f == 18:
                m.g[skin, z] = M[s["dim"]]
            out = r1 + (18 - 13 * t if st != "hive" else 14 - 12 * math.sin(t * math.pi) + 2 * math.sin(z)) * (1.0 if d == 0 else 0.55)
            rib = (near < (3.4 if d == 0 else 2.6)) & (R < out) & (R > r - 4) & ~((Y < 0) & (np.abs(X) < 52) & (z < 44))
            m.g[rib, z] = M[rib_a if z % 20 > 1 else rib_b]
        # the setback: a floor, a parapet, something growing (or stacked) on it
        KI.disc_slab(m, 0, 0, r1 + 3, z1 - 3, z1, s["dark"])
        KI.disc_slab(m, 0, 0, r1 + 3, z1 - 1, z1, s["slab"][0])
        KI.disc_slab(m, 0, 0, r1 + 4, z1 - 3, z1 + 3, s["trim"], r0=r1 + 2)
        if d < 2:
            for k in range(n):
                aa = (k + 0.5) * math.tau / n
                q = r1 - 8
                if st in ("clan", ""):
                    if k % 3 == 0:
                        KI.round_box(m, round(math.cos(aa) * q) - 5, round(math.sin(aa) * q) - 4, z1, round(math.cos(aa) * q) + 5, round(math.sin(aa) * q) + 4, z1 + 6, s["trim"])
                    elif k % 3 == 1:
                        m.cylinder((math.cos(aa) * q, math.sin(aa) * q, z1), 3.2, 9, "z", "copper" if st == "" else "opt_iron")
                elif st == "hive":
                    m.ellipsoid((math.cos(aa) * q, math.sin(aa) * q, z1), (5, 5, rnd.uniform(5, 9)), "red2" if k % 3 else "red_glow_dim")
                else:
                    bush(m, math.cos(aa) * q, math.sin(aa) * q, z1 + 1, 5.5, rnd)
                if k % 2 == 0:
                    vox(m, math.cos(aa) * (r1 + 3), math.sin(aa) * (r1 + 3), z1 + 3, "lamp_amber" if st != "hive" else "red_glow")
    KI.disc_slab(m, 0, 0, 30, 168, 171, s["dark"])
    KI.disc_slab(m, 0, 0, 34, 168, 175, rib_a, r0=26)        # it runs on up out of sight
    KI.disc_slab(m, 0, 0, 34, 174, 175, s["trim"], r0=32)
    KI.disc_slab(m, 0, 0, 20, 170, 172, s["dim"], r0=16)
    KI.disc_slab(m, 0, 0, 8, 170, 173, s["glow"], r0=5)
    porch(m, st, rnd, rib_a, rib_b)
    if st == "clan":                                         # patched plate, banners, trophies
        for _ in range(60):
            aa, z = rnd.uniform(0, math.tau), rnd.randint(8, 160)
            q = next(r1 for z0, z1, r1 in drums if z < z1)
            m.ellipsoid((math.cos(aa) * q, math.sin(aa) * q, z), (6, 6, 5), rnd.choice(("olive", "rusty", "ochre2", "opt_iron")), only_solid=True)
        for x in (-64, 64):
            m.box(x - 9, -88, 14, x + 9, -84, 62, "banner")
            KI.disc_xz(m, x, 44, 6, -89, -84, "ochre")
            KI.disc_xz(m, x, 44, 3, -89.5, -84, "banner")
    elif st in ("white", "gilt"):
        for k in range(n):
            aa = (k + 0.5) * math.tau / n
            if not -2.25 < math.atan2(math.sin(aa), math.cos(aa)) < -0.9:
                bush(m, math.cos(aa) * 104, math.sin(aa) * 104, 6, 7, rnd)
                vox(m, math.cos(aa) * 104, math.sin(aa) * 104 - 2, 14, LEAF[st][0])
        for k in range(0, n, 2):
            aa = k * math.tau / n
            if math.sin(aa) < 0.2:
                vine(m, math.cos(aa) * 70, math.sin(aa) * 70, 84, 122, rnd, st)
    elif st == "":
        for k in range(9):
            aa = 0.35 + k * math.tau / 9
            m.cylinder((math.cos(aa) * 97, math.sin(aa) * 97, 3), 3.4, 64, "z", "copper" if k % 2 else "pipe")
        K.hazard(m, (R < 116) & (R > 113))
    else:
        for k in range(26):
            aa = k * math.tau / 26
            m.ellipsoid((math.cos(aa) * 104, math.sin(aa) * 104, 6), (6, 6, rnd.uniform(6, 12)), "red2" if k % 3 else "red_glow_dim")
    return calm(m, name_seed(st) % 89)


def build_dish():
    F = 1.75
    m = V.Model(204, 182, 118)
    x, y, z = (q / F for q in m._grid())
    b = Big(m, F)
    b.slab(0, 4, 40, 0, 3, "gunmetal2")
    b.slab(0, 4, 40, 3, 4, "steel2", r0=38)
    b.slab(0, 4, 34, 3, 5, "gunmetal", r0=30)       # its turning ring
    m.cylinder((0, 4 * F, 3 * F), 24 * F, 9 * F, "z", "opt_iron", r2=17 * F)
    m.cylinder((0, 4 * F, 12 * F), 13 * F, 12 * F, "z", "gunmetal", r2=10 * F)
    for k in range(10):
        a = k * math.tau / 10
        b.box(math.cos(a) * 21 - 2, 4 + math.sin(a) * 21 - 2, 3, math.cos(a) * 21 + 2, 4 + math.sin(a) * 21 + 2, 9, "opt_yellow2")
    # the bowl: a paraboloid that looks up and to the south
    n = np.array([0.12, -0.55, 0.83])
    n /= np.linalg.norm(n)
    c = np.array([0.0, 12.0, 25.0])
    d = (x - c[0]) * n[0] + (y - c[1]) * n[1] + (z - c[2]) * n[2]
    r2 = (x - c[0]) ** 2 + (y - c[1]) ** 2 + (z - c[2]) ** 2 - d ** 2
    r = np.sqrt(np.maximum(r2, 0))
    R = 48.0
    curve = r2 / 130.0
    bowl = (r < R) & (d >= curve - 1.6) & (d < curve + 1.3)
    m.fill(bowl, "ter_conc")
    m.fill(bowl & (d < curve - 0.4), "steel2")               # its ribbed back
    u = np.cross(n, [0, 0, 1.0])
    u /= np.linalg.norm(u)
    w = np.cross(n, u)
    a = np.arctan2((x - c[0]) * w[0] + (y - c[1]) * w[1] + (z - c[2]) * w[2], (x - c[0]) * u[0] + (y - c[1]) * u[1] + (z - c[2]) * u[2])
    face = bowl & (d >= curve - 0.4)
    m.fill(face & ((np.abs(((a * 24 / math.tau) % 1) - 0.5) * r * math.tau / 24 < 0.4) | (np.abs(r % 8 - 4) < 0.3)), "steel")
    m.fill(face & (r > R - 2.4), "rust2")
    m.fill(face & (r < 7), "gunmetal")
    m.fill(face & (np.abs(r - 9) < 1), "cyan_dim")
    f = c + n * 36.0                                         # the horn on its three struts
    for k in range(3):
        aa = k * math.tau / 3 + 0.5
        q = c + (u * math.cos(aa) + w * math.sin(aa)) * 34 + n * (34 * 34 / 130.0)
        b.line(tuple(q), tuple(f), "steel", r=0.9)
    b.ball(tuple(f), (4.5, 4.5, 4.5), "opt_iron")
    b.ball(tuple(f - n * 4), (2.4, 2.4, 2.4), "cyan_dim")
    for sx in (-1, 1):                                       # yoke
        b.line((sx * 14, 6, 14), (sx * 17, 17, 34), "opt_yellow", r=2.6)
    b.box(-34, -30, 4, -22, -22, 12, "gunmetal")             # control cabin by the steps
    b.box(-33, -31, 7, -23, -29, 11, "window_dim")
    b.box(-35, -31, 12, -21, -21, 13, "steel2")
    b.box(20, -30, 4, 30, -24, 9, "opt_iron")
    b.box(21, -31, 6, 29, -29, 8, "lamp_green_dim")
    for k in range(9):                                       # the way up to the mount
        b.box(-6, -34 + k * 1.6, 3 + k, 6, -32 + k * 1.6, 4 + k, "steel2")
    for sx in (-1, 1):
        for q in range(4):
            m.box(sx * 11 - 0.6, (-34 + q * 4.2) * F, (4 + q * 2.6) * F, sx * 11 + 0.6, (-34 + q * 4.2) * F + 1.2, (4 + q * 2.6) * F + 14, "opt_yellow2")
    return calm(m, 12)


MODELS = {"vx_sm_dish": build_dish}
for _st in STYLES:
    MODELS["vx_sm_core%s" % ("_" + _st if _st else "")] = lambda s=_st: build_core(s)


def strips(m, name, ends, fast):
    """Too wide for one texture (16384 texels, w x layers): cut from west to
    east into equal strips that stand side by side (station_deck.gd add_big)."""
    base, _, look = name[len("vx_sm_"):].partition("_")
    w = m.sx // len(ends)
    for i, e in enumerate(ends):
        q = V.Model(w, m.sy, m.sz)
        q.g[:] = m.g[i * w:(i + 1) * w]
        q.extra.update(m.extra)
        n = "vx_sm_%s_%s%s" % (base, e, "_" + look if look else "")
        man = q.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (q.sx, q.sy, q.sz), "img", man["w"], man["h"])


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    names = [n for n in MODELS if not want or n in want or any(n.startswith("vx_sm_" + a) for a in want)]
    if not names:
        sys.exit("unknown model (choose from %s)" % ", ".join(MODELS))
    for n in names:
        m = MODELS[n]()
        m.extra["true_shade"] = True                         # arms and crowns: light passes under them
        strips(m, n, "lmr" if "core" in n else "lr", fast)


if __name__ == "__main__":
    main()
