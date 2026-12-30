"""The lookout over the Kettle in Haven: a round floor of old paving on a stalk
of rock, where Theron Doukas makes his last stand (godot/src/planets/kettle.gd
draws it). Everything is measured in cells of 0.75 here, x east and y north.

    python3 lookout.py [name ...]     then import in Godot

  vx_kt_  floor           the round floor
          walk            the walkway to it from the cliff, along x
          par_0 .. 3      the parapet, one block (long side along y): two whole, two broken
          low_0, low_1    ... lower, for the south side, so nobody is lost behind it
          col_0 .. 3      a broken column, and col_x what a blow leaves of it
          drum            a length of one that fell, along x
          beacon          the square tower with the bronze door and the bowl on top
          blaze_0 .. 3    the fire in its bowl
          basket          an iron fire basket on three legs, and flame_0 .. 3 in it
          banner_0 .. 3   a torn red banner on its pole, moving
          gate_n, gate_s  the two pillars of the ruined gate
"""
import numba as nb
import numpy as np

import finer
from canyon import h2, vn
from finer import noise3
from kettle import export

R = 320                                      # the floor's radius
THICK = 10
ST = np.array([finer.M["kt_st%d" % i] for i in range(1, 6)], np.uint8)
DK = finer.M["kt_dk"]
SLAB = np.array([finer.M["mb_slab%d" % i] for i in range(1, 6)], np.uint8)


def new(x, y, z):
    """x, y, z in cells."""
    m = finer.Model(x / 2, y / 2, z / 2)
    m.book = "span"
    m.soft = False
    return m


def cells(m):
    """The middle of every cell, across and along."""
    NX, NY, NZ = m.g.shape
    return np.arange(NX)[:, None] + .5 - NX / 2, np.arange(NY)[None, :] + .5 - NY / 2


@nb.njit(cache=True)
def _mason(g, cx, cy, z0, z1, ax, ay, bx, by, rot, seed, cols, dk, ruin, H, L):
    c = np.cos(rot); sn = np.sin(rot); q = int(max(ax, ay) * 1.5 + 4)
    for x in range(max(0, int(cx) - q), min(g.shape[0], int(cx) + q)):
        for y in range(max(0, int(cy) - q), min(g.shape[1], int(cy) + q)):
            u = (x + .5 - cx) * c + (y + .5 - cy) * sn; v = -(x + .5 - cx) * sn + (y + .5 - cy) * c
            for z in range(max(0, z0), min(z1, g.shape[2])):
                f = (z - z0) / max(1, z1 - z0)
                hx = ax + (bx - ax) * f; hy = ay + (by - ay) * f
                dx = hx - abs(u); dy = hy - abs(v)
                if dx < 0 or dy < 0: continue
                k = (z - z0) // H
                s = v if dx < dy else u; d = min(dx, dy)
                face = (1. if u > 0 else 2.) if dx < dy else (3. if v > 0 else 4.)
                l = L * (.8 + .5 * h2(float(k), face, seed))
                a = s + l * .5 * (k % 2) + 400.; i = np.floor(a / l)
                e = h2(i, k + face * 31., seed + 1.)
                jo = (a - i * l < 1.3) or ((z - z0) % H < 1)
                bi = np.floor((u + 400) / (L * .8)); bj = np.floor((v + 400) / (L * .8))
                if ruin > 0 and h2(bi * 3 + bj, float(k), seed + 7.) < (f - 1 + ruin) / ruin * (.35 + .65 * (u / hx * .5 + .5) * (v / hy * .5 + .5) * 2.2): continue
                if d < (2.2 if jo else e * 1.8): continue
                g[x, y, z] = dk if jo and d < 4 else cols[min(4, int((e * .75 + vn(s / 14., z / 40., seed) * .35) * 4.6))]


def mason(m, x, y, z0, h, ax, ay, bx=None, by=None, rot=0., seed=1., ruin=0., H=13, L=24.):
    """Dressed stone in courses: half sizes ax, ay at the foot and bx, by at the top. ruin: how much of it has gone."""
    _mason(m.g, x + m.g.shape[0] / 2, y + m.g.shape[1] / 2, int(z0), int(z0 + h), float(ax), float(ay), float(ax if bx is None else bx), float(ay if by is None else by),
        float(rot), float(seed), ST, DK, float(ruin), H, float(L))


# ---------------------------------------------------------------- the floor

def paving():
    """The whole round floor from above: material per cell, and which stones have gone."""
    n = 2 * R
    c = np.arange(n) + .5 - R
    X, Y = c[:, None], c[None, :]
    N = lambda scale, seed: noise3((n, n, 2), scale, seed)[:, :, 0]
    r0, an = np.hypot(X, Y), np.arctan2(X, -Y)                        # 0 in the south
    rr = r0 + (N(60, 9) - .5) * 14 * np.clip((r0 - 60) / 80, 0, 1)
    ring = (rr // 31).astype(int)
    k = np.maximum(6, ring * 7)
    turn = (an + np.pi) / (2 * np.pi) * k + ring * .37
    seg = turn.astype(int) % k
    top = SLAB[(ring * 7 + seg * 3) % 5]
    top[(rr % 31 < 1.8) | (turn % 1 * rr * 6.28 / k < 1.8)] = finer.M["mb_joint"]
    top[N(10, 4) > .72] = finer.M["mb_moss"]
    top[(np.abs(rr - 155) < 3) & (N(12, 31) > .42)] = finer.M["kt_bronze"]                    # what is left of a bronze ring
    f = N(70, 77) + N(14, 78) * .16 + N(5, 79) * .05                                          # cracks, one cell wide and jagged
    gx, gy = np.gradient(f)
    top[(np.abs(f - np.median(f)) < .75 * np.hypot(gx, gy)) & (N(50, 80) > .5) & (rr > 40)] = DK
    gone = (np.abs(np.sin(ring * 12.9898 + seg * 78.233) * 43758.5453) % 1 > .9) & (rr > 250) & ~((X > 0) & (np.abs(Y) < 90))
    on = r0 < R - np.abs(np.sin(seg * 5.3 + 1)) * 14 * (ring >= 9)
    return top, on, gone


def floor():
    m = new(2 * R, 2 * R, THICK + 6)
    top, on, gone = paving()
    for z in range(THICK):
        m.g[:, :, z][on] = finer.M["kt_st1"] if z < THICK - 4 else finer.M["mb_joint"]
    m.g[:, :, THICK - 1][on] = top[on]
    m.g[:, :, THICK - 3:][on & gone] = 0
    r = np.random.default_rng(12)                                 # chips of stone along the edge
    for i in range(56):
        t, d, w = r.uniform(0, 6.28), r.uniform(256, 292), r.uniform(3, 6)
        if np.cos(t) < .95:
            mason(m, d * np.cos(t), d * np.sin(t), THICK - 2, min(7, int(w * 1.2) + 2), w, w * 1.2, w * .7, w * .8, t * 3, i + 120., 0, 30, 40.)
    return m


def walk():
    m = new(160, 100, THICK)
    X, Y = cells(m)
    n = noise3((160, 100, 2), 10, 14)[:, :, 0]
    row = np.floor((X + 200) / 27).astype(int)
    col = np.floor((Y + 100 + (row % 2) * 13) / 26).astype(int)
    on = np.abs(Y) < 48 - 5 * np.abs(np.sin(row * 4.1 + (Y > 0)))
    top = SLAB[(row * 3 + col * 7) % 5]
    top[((X + 200) % 27 < 1.8) | ((Y + 100 + (row % 2) * 13) % 26 < 1.8)] = finer.M["mb_joint"]
    top[n > .72] = finer.M["mb_moss"]
    m.g[on, :THICK - 1] = finer.M["kt_st1"]
    m.g[:, :, THICK - 1][on] = top[on]
    return m


# ---------------------------------------------------------- what stands on it

def par(k):
    m = new(20, 46, 32)
    mason(m, 0, 0, 0, (27, 30, 24, 29)[k], 8, 21, 7, 20, 0, 3. + k, (0, 0, .5, .8)[k], 11, 19.)
    return m


def low(k):
    m = new(20, 46, 18)
    mason(m, 0, 0, 0, (14, 12)[k], 8, 21, 7, 20, 0, 13. + k, (0, .6)[k], 7, 19.)
    return m


def shaft(m, x, y, z0, hh, sd):
    X, Y = cells(m)
    q, a = np.hypot(X - x, Y - y), np.arctan2(Y - y, X - x)
    cut = (X - x) * np.cos(sd) * .7 + (Y - y) * np.sin(sd) * .7
    for z in range(z0, z0 + hh + 12):
        d = z - z0
        rad = (16 if d < 4 else 13.6) - (1.6 * (np.cos(a * 14) > .35) if d >= 4 else 0) - (1 if d % 17 < 1 else 0)
        m.g[:, :, z][(q < rad) & (d < hh + cut)] = ST[2 + (d // 17 + int(sd)) % 3]


def col(k):
    hh = (44, 62, 34, 52)[k]
    m = new(44, 44, hh + 24)
    mason(m, 0, 0, 0, 7, 19, 19, 19, 19, 0, 9. + k, 0, 8, 40.)
    shaft(m, 0, 0, 6, hh, 1.3 + k * 1.9)
    return m


def col_x():
    m = new(52, 44, 16)
    r = np.random.default_rng(61)
    for i in range(16):
        w = r.uniform(3, 7)
        mason(m, r.normal() * 9, r.normal() * 7, 0, int(w * 1.6) + 1, w, w * 1.1, w * .7, w * .8, r.uniform(0, 3), 30. + i, 0, 30, 40.)
    return m


def drum():
    m = new(48, 30, 28)
    X = np.arange(48)[:, None, None] + .5 - 24
    Y = np.arange(30)[None, :, None] + .5 - 15
    Z = np.arange(28)[None, None, :] + .5 - 13
    a = np.arctan2(Z, Y)
    on = (np.hypot(Y, Z) < 13 - (np.cos(a * 12) > .5)) & (np.abs(X + Y * .3) < 18 + Z * .2)
    m.g[on] = ST[3]
    m.g[on & (np.cos(a * 12) > .5) & (np.hypot(Y, Z) > 10.5)] = ST[1]
    m.g[on & (np.abs(X + Y * .3) > 16.5)] = ST[4]
    m.g[on & (np.abs(X) < .6)] = DK
    m.g[on & (X > 9)] = ST[2]
    return m


def beacon():
    """The door and the banner are on its south side."""
    m = new(150, 170, 204)
    X, Y = cells(m)
    ty = 14                                                       # the tower's middle; the steps lie south of it
    q, a = np.hypot(X, Y - ty), np.arctan2(Y - ty, X)
    for z in range(0, 14):                                        # the rock it was built on
        rad = 70 - z * .9 + (np.floor((a + 3.15) * 3.2) * 37 % 11 - 5) * 2.2 - (z // 6) * 4
        m.g[:, :, z][q < rad] = ST[(z // 6 + 1) % 4]
    mason(m, 0, ty, 4, 28, 54, 54, 51, 51, 0, 40.)
    mason(m, 0, ty, 32, 122, 47, 47, 38, 38, 0, 41.)
    for z, w in ((30, 53), (94, 46), (146, 45), (153, 50)):
        mason(m, 0, ty, z, 7, w, w, w, w, 0, float(z), 0, 7, 30.)
    south = ty - 44
    for s in (-1, 1):                                             # buttresses
        mason(m, s * 38, south, 4, 94, 11, 13, 8, 5, 0, 50. + s, 0, 13, 20.)
    for i in range(3):                                            # the crown, one corner of it gone
        for s in (-1, 1):
            mason(m, (i - 1) * 41, ty + s * 42, 160, 18 - 4 * (i == 1), 9, 8, 9, 8, 0, 60. + s + i * 3, .6 if (i, s) == (2, -1) else 0, 9, 18.)
    hx, hy = m.g.shape[0] // 2, m.g.shape[1] // 2
    f = hy + ty - 47                                              # its south face at the door
    m.g[hx - 11:hx + 11, f - 6:f + 8, 32:68] = 0                  # a bronze door, deep in its arch
    m.g[hx - 11:hx + 11, f + 6:f + 9, 32:68] = finer.M["mb_wood3"]
    m.g[hx - 11:hx + 11, f + 6, 32:68:9] = finer.M["kt_gold"]
    m.g[hx - 1:hx + 1, f + 6, 32:68] = DK
    for s in (-1, 1):
        mason(m, s * 15, ty - 50, 30, 42, 5, 7, 5, 7, 0, 71. + s, 0, 10, 16.)
    mason(m, 0, ty - 50, 70, 9, 22, 8, 22, 8, 0, 73., 0, 9, 15.)
    for i in range(10):                                           # steps up to it
        mason(m, 0, ty - 60 - i * 3.4, 0, 31 - i * 3, 20, 2.4, 20, 2.4, 0, 80. + i, 0, 40, 20.)
    for x, z in ((-24, 106), (24, 106)):                          # light in its windows
        m.g[hx + x - 3:hx + x + 3, hy + ty - 44:hy + ty - 34, z:z + 18] = 0
        m.g[hx + x - 3:hx + x + 3, hy + ty - 36:hy + ty - 34, z:z + 18] = finer.M["mb_lamp"]
    for z in range(160, 178):                                     # the bowl
        m.g[:, :, z][q < (10 if z < 166 else 10 + (z - 166) * 1.6)] = finer.M["kt_bronze"] if z % 6 else finer.M["kt_gold"]
    for x in range(-11, 12):                                      # one long torn banner down the front
        n = int(8 * abs(np.sin(x * .9)) + 10 * abs(np.sin(x * .31)))
        y = hy + ty - 48 - int(2 * np.sin(x / 4))
        m.g[hx + x, y - 2:y, 84 + n:148] = finer.M["kt_red" if (x // 3) % 4 else "kt_red2"]
        for z in range(112, 138):
            if abs(np.hypot(x, z - 124) - 7.5) < 1.5:
                m.g[hx + x, y - 2:y, z] = finer.M["kt_gold"]
    m.g[hx - 15:hx + 16, hy + ty - 53:hy + ty - 44, 146:149] = finer.M["mb_iron3"]
    return m


def fire(w, h, k, seed):
    """Tongues of it, a frame of four: hottest at the foot."""
    m = new(w * 2 + 2, w * 2 + 2, int(h * 1.35))
    X, Y = cells(m)
    r = np.random.default_rng(seed)
    for i in range(9):
        t, d = r.uniform(0, 6.28), w * .62 * np.sqrt(i / 9)
        tall = h * (1.15 - .75 * d / w) * (.78 + .32 * np.sin(k * np.pi / 2 + i * 2.4))
        for z in range(int(min(tall, m.g.shape[2]))):
            f = z / tall
            x = d * np.cos(t) * (1 - .5 * f) + np.sin(k * np.pi / 2 + z * .28 + i) * w * .13 * f
            y = d * np.sin(t) * (1 - .5 * f)
            on = np.hypot(X - x, Y - y) < w * .46 * (1 - f) ** .7 + .4
            m.g[:, :, z][on] = np.maximum(m.g[:, :, z][on], 0)
            old = m.g[:, :, z]
            old[on & (old == 0)] = finer.M["mb_lamp2" if f < .06 else "mb_lamp" if f < .26 else "kt_fire"]
    return m


def basket():
    m = new(26, 26, 28)
    X, Y = cells(m)
    for a in (.5, 2.6, 4.7):
        m.bar((5 * np.cos(a), 5 * np.sin(a), 0), (1.5 * np.cos(a), 1.5 * np.sin(a), 10), .6, "mb_iron3")
    q = np.hypot(X, Y)
    for z in range(17, 25):
        m.g[:, :, z][q < 5 + (z - 17) * .6] = finer.M["mb_iron3"]
    m.g[:, :, 24][(q < 9.2) & (q > 8)] = finer.M["mb_iron"]
    m.g[:, :, 23:][q < 7.6] = finer.M["mb_lamp"]
    m.g[:, :, 24:][q < 7.6] = 0
    return m


def banner(k):
    """The pole stands in the middle, the cloth blows to the east."""
    m = new(76, 16, 112)
    H = m.g.shape[1] // 2
    m.bar((0, 0, 0), (0, 0, 53), .9, "mb_iron3")
    m.bar((-1, 0, 50), (16, 0, 51), .6, "mb_iron3")
    for i in range(32):
        n = int(12 * abs(np.sin(i * .8 + 2)) + 9 * abs(np.sin(i * .33 + 4)))
        for z in range(40 + n, 101):
            y = int(round(np.sin(i / 5. + z / 16. - k * np.pi / 2) * (101 - z) / 61 * 3.4))
            ring = abs(np.hypot(i - 15, z - 78) - 8) < 1.4
            m.g[39 + i, H + y - 1:H + y + 1, z] = finer.M["kt_gold" if ring else "kt_red" if (i // 4) % 4 else "kt_red2"]
    return m


def gate(side):
    """side 1: north, whole, with what is left of the arch. -1: south, broken off."""
    m = new(52, 74, 148 if side > 0 else 74)
    mason(m, 0, 14 * (side > 0), 0, 118 if side > 0 else 66, 20, 20, 16, 17, 0, 92. + side, 0 if side > 0 else .45, 14, 22.)
    if side > 0:
        mason(m, 0, 12, 118, 8, 24, 22, 24, 22, 0, 99., 0, 8, 26.)
        mason(m, 0, -14, 92, 20, 12, 20, 12, 20, 0, 101., .5, 10, 22.)
        mason(m, 0, 14, 126, 14, 12, 12, 9, 9, 0, 103., .3, 10, 18.)
    return m


PARTS = {"floor": floor, "walk": walk, "col_x": col_x, "drum": drum, "beacon": beacon, "basket": basket, "gate_n": lambda: gate(1), "gate_s": lambda: gate(-1)}
for _k in range(4):
    PARTS.update({"par_%d" % _k: (lambda k=_k: par(k)), "col_%d" % _k: (lambda k=_k: col(k)),
        "blaze_%d" % _k: (lambda k=_k: fire(22, 58, k, 5)), "flame_%d" % _k: (lambda k=_k: fire(8, 24, k, 6)), "banner_%d" % _k: (lambda k=_k: banner(k))})
PARTS.update({"low_0": lambda: low(0), "low_1": lambda: low(1)})

if __name__ == "__main__":
    import sys
    for n in sys.argv[1:] or PARTS:
        export("vx_kt_" + n, PARTS[n]())
