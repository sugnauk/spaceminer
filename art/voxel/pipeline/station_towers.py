"""The towers of single stations, as you meet them on the deck: each in place
of its faction's shared one (station_marks.py build_core), on the same round
foot and with the same porch, so halls, lifts and paths stay as they are.

    python3 art/voxel/pipeline/station_towers.py [KEY ...] [--fast]

Writes vx_sm_core_l, _m, _r with _<key>: 78x234x176 each (station_deck.gd
_tower_hall), and the same tower from space, vx_xs_<look>_tower_<key>
(exchange_dock.gd tower_name). 16 voxels to a tile, a storey is 20, a person 26.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_int as KI  # noqa: E402
import kit_rough as KR  # noqa: E402
import kit_station as K  # noqa: E402
import spacedock as SD  # noqa: E402
import station_marks as SM  # noqa: E402
import voxlib as V  # noqa: E402
from depth import STYLES, name_seed  # noqa: E402

M = V.M


# what roof gear is made of: vent, hatch lid, tank, chest, flue
GEAR = {"clan": ("opt_iron", "ochre2", "olive", "rusty", "rust_streak"), "white": ("rock2", "gold2", "ivory", "rock3", "ivory2")}


class Tower:
    def __init__(self, st, key):
        self.st, self.key, self.s = st, key, STYLES[st]
        self.m = V.Model(234, 234, 176)
        self.rnd = random.Random(name_seed(key) + 5)
        self.X, self.Y = K.xy(self.m)
        self.R = np.hypot(self.X, self.Y)
        self.a = np.arctan2(self.Y, self.X)
        s = self.s
        KI.disc_slab(self.m, 0, 0, 116, 0, 3, s["dark"])
        KI.disc_slab(self.m, 0, 0, 115, 3, 4, s["trim"], r0=112)
        KI.disc_slab(self.m, 0, 0, 111, 3, 5, s["slab"][0])
        self.m.g[(self.R < 111) & self.seams(), 4] = M[s["dark"]]

    # what a tier can be cut to: how far out a column is, and how far along the wall
    def round(self, cx=0.0, cy=0.0):
        x, y = self.X - cx, self.Y - cy
        r = np.hypot(x, y)
        return r, np.arctan2(y, x), True

    def sided(self, n, turn=0.0, cx=0.0, cy=0.0):
        x, y = self.X - cx, self.Y - cy
        far, along = np.full(x.shape, -1e9), np.zeros(x.shape)
        for k in range(n):
            q = turn + k * math.tau / n
            d = x * math.cos(q) + y * math.sin(q)
            on = d > far
            far[on] = d[on]
            along[on] = (-x * math.sin(q) + y * math.cos(q))[on]
        return far, along, False

    def lens(self, long):
        """A hull's plan: bows east and west."""
        x = np.abs(self.X) / long
        w = np.clip(1 - x ** 2.4, 1e-3, 1)
        return np.where(x < 1, np.abs(self.Y) / w, 999), self.X, False

    def oblong(self, hx, hy):
        """A block hx by hy (half sizes); its tiers take r 0."""
        ex, ey = np.abs(self.X) - hx, np.abs(self.Y) - hy
        return np.maximum(ex, ey), np.where(ex > ey, self.Y, self.X), False

    def wing(self, q, long, half):
        """A round-ended wing running out from the middle towards q."""
        u, v = self.X * math.cos(q) + self.Y * math.sin(q), -self.X * math.sin(q) + self.Y * math.cos(q)
        over = np.maximum(u - (long - half), 0)
        d = np.where(u < 0, np.maximum(np.abs(v) - half, -u), np.hypot(over, v) - half)
        return d, np.where(over > 0, long - half + np.arctan2(over, np.abs(v) + 0.01) * half, u), False

    def tier(self, shape, r, z0, z1, body=None, step=14.0, half=5.0, wall=9, taper=0.0, rows=True, cap=True):
        """A storeyed block: lit rows of windows, a sill and a band of light
        to each storey, a floor and parapet on top."""
        s, g = self.s, self.m.g
        far, along, turned = shape
        body = body or s["body"]
        for z in range(z0, z1):
            q = r - taper * (z - z0) / float(z1 - z0)
            in_ = far < q
            g[in_ & (far > q - wall), z] = M[body]
            if not rows:
                continue
            skin = in_ & (far > q - 2.2)
            f = (z - z0) % 20
            u = along * q if turned else along
            cell = np.floor(u / step + 0.5)
            w = np.abs(u / step + 0.5 - np.floor(u / step + 0.5) - 0.5) * step < half
            if 8 <= f < 16 and z < z1 - 5:
                lit = (cell * 7 + (z - z0) // 20 * 3 + z0) % 5
                bar = (np.floor(self.X) + np.floor(self.Y)) % 7 == 0
                g[skin & w, z] = M[s["dark"]]
                g[skin & w & ~bar & (lit > 0.5), z] = M[s["dim"]]
                g[skin & w & ~bar & (lit > 3.5) & (f < 14), z] = M[s["glow"]]
            elif f in (17, 19):
                g[skin, z] = M[s["trim"]]
            elif f == 18:
                g[skin, z] = M[s["dim"]]
        if cap:
            q = r - taper
            g[far < q + 3, z1 - 3:z1] = M[s["dark"]]
            g[far < q + 3, z1 - 1] = M[s["slab"][0]]
            g[(far < q + 3) & self.seams(), z1 - 1] = M[s["dark"]]
            g[(far < q + 4) & (far > q + 1.5), z1 - 3:z1 + 3] = M[s["trim"]]

    def seams(self):
        """The joints between a floor's plates, laid in bond."""
        row = np.floor(self.Y / 15)
        return (np.floor(self.Y) % 15 == 0) | (np.floor(self.X + (row % 2) * 11) % 22 == 0)

    def fit(self, kind, x, y, z):
        """What a working roof carries: a grilled vent, a hatch, a water tank
        on its side, a chest of tools."""
        m, s, gear = self.m, self.s, GEAR[self.st]
        if kind == "vent":
            KI.round_box(m, x - 7, y - 6, z, x + 7, y + 6, z + 8, gear[0])
            for u in range(-4, 5, 3):
                m.box(x - 5, y + u, z + 7, x + 5, y + u + 1.2, z + 8, "soot")
            m.box(x - 5, y - 6.6, z + 2, x + 5, y - 5, z + 6, "soot")
        elif kind == "hatch":
            KI.round_box(m, x - 6, y - 6, z, x + 6, y + 6, z + 3, s["dark"])
            KI.round_box(m, x - 4, y - 4, z + 3, x + 4, y + 4, z + 4, gear[1], r=0)
        elif kind == "tank":
            m.cylinder((x - 10, y, z + 6), 5.5, 20, "x", gear[2])
            for u in (-6, 5):
                m.box(x + u, y - 6, z, x + u + 2, y + 6, z + 12, s["dark"])
        elif kind == "chest":
            KI.round_box(m, x - 6, y - 4, z, x + 6, y + 4, z + 6, gear[3])
            m.box(x - 6, y - 4.4, z + 3, x + 6, y + 4.4, z + 4, s["dark"])
        elif kind == "flue":
            m.cylinder((x, y, z), 3.4, 13, "z", gear[4])
            KI.disc_slab(m, x, y, 4.6, z + 12, z + 14, "soot")

    def fits(self, z, *things):
        for kind, x, y in things:
            self.fit(kind, x, y, z)

    def patch(self, n, z0, z1, mats=("olive", "rusty", "ochre2", "opt_iron")):
        """Plates of another colour, let into the walls."""
        g = self.m.g
        for i in range(n):
            q, z, w, h = self.rnd.uniform(-math.pi, math.pi), self.rnd.randint(z0, z1), self.rnd.uniform(5, 9), self.rnd.randint(5, 10)
            col = (np.abs(np.angle(np.exp(1j * (self.a - q)))) * self.R < w) & (self.R > 25)
            for k in range(z, min(z + h, z1)):
                on = col & np.isin(g[:, :, k], (M[self.s["body"]],))
                g[on, k] = M[mats[i % len(mats)]]

    def stack(self, x, y, r, z0, z1, mat="rusty", glow=True, band=14):
        """A chimney: hooped, sooty at the lip, fire down inside."""
        m = self.m
        KI.disc_slab(m, x, y, r, z0, z1, mat)
        for z in range(z0 + 6, z1 - 4, band):
            KI.disc_slab(m, x, y, r + 1.2, z, z + 2, self.s["dark"])
        KI.disc_slab(m, x, y, r + 1.6, z1 - 6, z1 - 3, self.s["trim"])
        KI.disc_slab(m, x, y, r, z1 - 3, z1, "soot")
        m.g[K.disc_mask(m, x, y, r - 3.5), z1 - 20:z1] = 0
        KI.disc_slab(m, x, y, r - 3.5, z1 - 21, z1 - 20, "soot")
        if glow:
            KI.disc_slab(m, x, y, r * 0.5, z1 - 20, z1 - 19, self.s["dim"])
        for z in range(z1 - 20, z1 - 3):
            KI.disc_slab(m, x, y, r - 3, z, z + 1, "soot" if z > z1 - 15 else "rust_streak", r0=r - 4.5)

    def dome(self, cx, cy, r, z, high, skin, ribs=12, rib=None, eye=0.0):
        """A half dome of panes in ribs, open at the eye onto the light inside."""
        g, d = self.m.g, np.hypot(self.X - cx, self.Y - cy)
        a = np.arctan2(self.Y - cy, self.X - cx)
        near = np.abs(((a * ribs / math.tau) % 1.0) - 0.5) * d * math.tau / ribs < 1.4
        for k in range(high):
            q = r * math.sqrt(max(1 - (k / high) ** 2, 0))
            on = d < q
            g[on, z + k] = M[skin]
            g[on & (near if k % 9 else True) & (d > q - 3), z + k] = M[rib or self.s["trim"]]
            if eye:
                g[d < eye, z + k] = 0
        if eye:
            KI.disc_slab(self.m, cx, cy, eye, z + 2, z + 4, self.s["glow"])
            KI.disc_slab(self.m, cx, cy, eye + 4, z + int(high * math.sqrt(max(1 - ((eye + 3) / r) ** 2, 0))) - 2, z + high, rib or self.s["trim"], r0=eye)

    def hedge(self, pts, z, r=5.0):
        for x, y in pts:
            SM.bush(self.m, x, y, z, r, self.rnd)

    def lamp(self, x, y, z):
        self.m.box(x - 1, y - 1, z, x + 1, y + 1, z + 3, "lamp_amber")

    def crate(self, x, y, z, mat="ochre2"):
        KI.round_box(self.m, round(x) - 5, round(y) - 4, z, round(x) + 5, round(y) + 4, z + 7, mat)


def clan_hold(t):
    """The council's keep: square and battlemented, a round bastion at each
    corner, long war banners down the front."""
    m, s = t.m, t.s
    sq = t.sided(4)
    t.tier(sq, 70, 5, 68, taper=3)
    t.tier(sq, 52, 68, 122, taper=2)
    t.tier(sq, 32, 122, 164)
    for x in (-1, 1):
        for y in (-1, 1):
            b = t.round(x * 68, y * 68)
            t.tier(b, 21, 5, 88, step=13, half=3.5, taper=2)
            KI.disc_slab(m, x * 68, y * 68, 9, 88, 94, "opt_iron")     # a watch light on each
            KI.disc_slab(m, x * 68, y * 68, 6, 94, 101, s["dark"])
            KI.disc_slab(m, x * 68, y * 68, 7, 96, 99, s["dim"])
            KI.disc_slab(m, x * 68, y * 68, 7.5, 101, 104, s["trim"])
    for r, z, step in ((67, 68, 27), (50, 122, 25), (32, 164, 32)):    # armour hung on the parapets
        for u in range(-(r // step) * step // 2 * 2, r, step):
            if abs(u) > r - 10:
                continue
            for a, b, w, d in ((u, -r - 2, 9, 2.5), (u, r + 2, 9, 2.5), (-r - 2, u, 2.5, 9), (r + 2, u, 2.5, 9)):
                KI.round_box(m, a - w, b - d, z - 9, a + w, b + d, z + 6, s["dark"])
                m.box(a - w + 1, b - d - 0.6, z - 6, a + w - 1, b + d + 0.6, z + 3, "rust_streak" if (u // step) % 2 else "opt_iron")
    t.fits(68, ("vent", -60, 0), ("tank", 0, 60), ("hatch", 60, 14), ("flue", 60, -8), ("chest", -36, -59), ("chest", 38, -59), ("flue", -60, 22))
    t.fits(122, ("vent", 41, 10), ("flue", -42, 0), ("flue", -42, 12), ("chest", 16, -41), ("hatch", -20, -41))
    for x, y, z0, z1 in ((-58, -71.5, 12, 66), (58, -71.5, 12, 66), (0, -54, 74, 118)):
        m.box(x - 9, y - 2, z0, x + 9, y + 1, z1, "banner")
        KI.disc_xz(m, x, (z0 + z1) / 2, 6, y - 3, y + 1, "ochre")
        KI.disc_xz(m, x, (z0 + z1) / 2, 3, y - 3.5, y + 1, "banner")
    KI.round_box(m, -17, -15, 164, 17, 15, 170, s["dark"])           # the moot hall's skylight
    m.box(-14, -12, 169, 14, 12, 171, s["dim"])
    for u in range(-14, 15, 7):
        m.box(u - 1, -13, 169, u + 1, 13, 173, s["trim"])
    m.box(-15, -1, 169, 15, 1, 173, s["trim"])
    t.patch(14, 10, 60)


def anvil(t):
    """The great blast furnace: a brick bottle in iron hoops, tapped at the
    foot, a gallery round its waist and a fat gas main down each side."""
    m, s = t.m, t.s
    for z in range(5, 160):                          # hearth, belly, throat
        r = float(np.interp(z, [5, 40, 66, 88, 128, 160], [74, 78, 88, 82, 52, 46]))
        KI.disc_slab(m, 0, 0, r, z, z + 1, "rusty" if z % 6 else "soot", r0=max(r - 9, 0))
        if z % 24 < 3:
            KI.disc_slab(m, 0, 0, r + 2.5, z, z + 1, "opt_iron", r0=r - 6)
    skin = t.R > 40
    for z in range(6, 158):                          # brick courses
        n = 40
        on = skin & (np.abs(((t.a * n / math.tau + 0.5 * ((z // 6) % 2)) % 1.0) - 0.5) < 0.05) & (m.g[:, :, z] == M["rusty"])
        m.g[on, z] = M["soot"]
    KI.disc_slab(m, 0, 0, 100, 60, 63, s["dark"], r0=80)              # the gallery
    KI.disc_slab(m, 0, 0, 101, 63, 64, "rust_streak", r0=80)
    KI.disc_slab(m, 0, 0, 101, 63, 72, s["trim"], r0=99)
    for k in range(48):
        q = k * math.tau / 48
        m.box(math.cos(q) * 100 - 1, math.sin(q) * 100 - 1, 64, math.cos(q) * 100 + 1, math.sin(q) * 100 + 1, 71, s["dark"]) if k % 2 else None
    for q in (0.0, 1.57, 3.14):
        t.fit("vent", round(math.cos(q) * 105), round(math.sin(q) * 105), 5)
    for k in range(16):
        q = (k + 0.5) * math.tau / 16
        if not (math.sin(q) < -0.5 and abs(math.cos(q)) < 0.6):
            m.cylinder((math.cos(q) * 94, math.sin(q) * 94, 5), 3, 55, "z", s["dark"])
        if k % 2:
            t.lamp(math.cos(q) * 100, math.sin(q) * 100, 72)
    for k in range(10):                              # tap holes, white hot
        q = (k + 0.5) * math.tau / 10
        if math.sin(q) < -0.8:
            continue
        x, y = math.cos(q), math.sin(q)
        m.box(x * 78 - 8, y * 78 - 8, 8, x * 78 + 8, y * 78 + 8, 32, s["dark"])
        m.box(x * 82 - 6, y * 82 - 6, 11, x * 82 + 6, y * 82 + 6, 27, s["dim"])
    for q in (0.55, math.pi - 0.55, 2.2, 0.94):       # gas mains: up from the foot and in at the throat
        x, y = math.cos(q), math.sin(q)
        m.cylinder((x * 98, y * 98, 5), 10, 116, "z", "opt_iron")
        for z in (24, 48, 80, 104):
            KI.disc_slab(m, x * 98, y * 98, 11.5, z, z + 3, s["trim"])
        SM.line3(m, (x * 98, y * 98, 118), (x * 44, y * 44, 142), "opt_iron", r=9)
    KI.disc_slab(m, 0, 0, 52, 158, 163, s["dark"])
    KI.disc_slab(m, 0, 0, 53, 160, 168, s["trim"], r0=49)
    m.g[t.R < 38, 150:176] = 0
    KI.disc_slab(m, 0, 0, 38, 148, 151, "soot")                       # the charge: a dark crust, the melt between
    for _ in range(46):
        q, d = t.rnd.uniform(0, math.tau), 34 * math.sqrt(t.rnd.random())
        m.ellipsoid((math.cos(q) * d, math.sin(q) * d, 150), (t.rnd.uniform(3, 6), t.rnd.uniform(3, 6), 1.6), s["dim"] if _ % 3 else "opt_iron")
    KI.disc_slab(m, 0, 0, 41, 150, 170, "soot", r0=37)
    for k in range(3):                               # charging beams over the mouth
        q = k * math.pi / 3 + 0.3
        SM.line3(m, (math.cos(q) * 48, math.sin(q) * 48, 170), (-math.cos(q) * 48, -math.sin(q) * 48, 170), s["dark"], r=2.4)
    KI.disc_slab(m, 0, 0, 8, 168, 174, s["trim"])


def cinder(t):
    """A refinery's heart: four fat stacks of different heights round a
    burning core, tied together by galleries."""
    m, s = t.m, t.s
    t.tier(t.sided(8, math.pi / 8), 88, 5, 48, taper=4)
    for k in range(8):
        q = (k + 0.5) * math.tau / 8
        t.crate(math.cos(q) * 78, math.sin(q) * 78, 48, ("ochre2", "opt_iron", "olive")[k % 3])
    t.tier(t.round(), 34, 48, 120, step=13, half=4)
    KI.disc_slab(m, 0, 0, 30, 118, 122, s["dark"])
    m.ellipsoid((0, 0, 122), (24, 24, 15), s["dim"])
    for k in range(10):
        q = k * math.tau / 10
        SM.line3(m, (math.cos(q) * 31, math.sin(q) * 31, 120), (math.cos(q) * 7, math.sin(q) * 7, 141), s["dark"], r=2)
    KI.disc_slab(m, 0, 0, 9, 138, 143, s["trim"])
    t.fits(48, ("vent", 0, -62), ("tank", -4, 66), ("hatch", -74, 8), ("flue", 74, 10), ("flue", 74, -4), ("chest", 20, -70), ("chest", -22, -70))
    tops = ((0.72, 168), (2.42, 150), (3.75, 126), (5.6, 138))
    for i, (q, z1) in enumerate(tops):
        x, y = math.cos(q) * 56, math.sin(q) * 56
        t.stack(x, y, 24, 46, z1, ("rusty", "opt_iron", "rust_streak", "rusty")[i], band=18)
        for z in range(62, z1 - 22, 36):             # a gallery, and a bridge to the core
            KI.disc_slab(m, x, y, 28, z, z + 3, s["dark"], r0=20)
            KI.disc_slab(m, x, y, 29, z + 2, z + 7, s["trim"], r0=27)
            SM.line3(m, (x, y, z + 1), (0, 0, z + 1), s["dark"], r=3)
        for k in range(5):
            t.lamp(x + math.cos(k * 1.26 + q) * 28, y + math.sin(k * 1.26 + q) * 28, 69)
    for k in range(12):                              # pipes down the foot
        q = 0.1 + k * math.tau / 12
        if math.sin(q) > -0.7:
            m.cylinder((math.cos(q) * 96, math.sin(q) * 96, 3), 3.6, 40, "z", "copper" if k % 2 else "opt_iron")
            SM.line3(m, (math.cos(q) * 96, math.sin(q) * 96, 42), (math.cos(q) * 80, math.sin(q) * 80, 42), "copper" if k % 2 else "opt_iron", r=3.2)


def ironwake(t):
    """A pithead: raking legs over the old shaft, two winding wheels turned to
    the sky, the camp's cabins stacked up between them."""
    m, s = t.m, t.s
    t.tier(t.sided(6), 74, 5, 46, taper=2)
    rnd = t.rnd
    for x, y, w, d, z0, h, mat in ((-34, 30, 26, 18, 46, 26, "olive"), (30, 34, 24, 20, 46, 40, "rusty"), (44, -14, 18, 22, 46, 26, "ochre2"), (-44, -16, 20, 20, 46, 40, "rust_streak"),
                                   (-28, 34, 20, 14, 72, 22, "ochre2"), (34, 30, 18, 16, 86, 22, "olive"), (0, -34, 22, 12, 46, 24, "ochre2")):
        KI.round_box(m, x - w, y - d, z0, x + w, y + d, z0 + h, mat)
        m.box(x - w - 2, y - d - 2, z0 + h, x + w + 2, y + d + 2, z0 + h + 3, s["dark"])
        for u in range(int(x - w) + 5, int(x + w) - 8, 13):
            m.box(u, y - d - 0.9, z0 + 8, u + 8, y - d + 1, z0 + 17, s["glow"] if (u // 13) % 3 else s["dim"])
        t.fit("flue", x + w - 7, y + d - 7, z0 + h + 3)
        t.fit("hatch", x - w + 9, y, z0 + h + 3)
    KI.disc_slab(m, 0, 0, 20, 46, 150, s["dark"], r0=15)
    for z in range(52, 148, 16):
        KI.disc_slab(m, 0, 0, 21, z, z + 3, s["trim"], r0=15)
        KI.disc_slab(m, 0, 0, 20.5, z + 7, z + 9, s["dim"], r0=18)
    for x in (-1, 1):                                # legs, braced
        for y in (-1, 1):
            SM.line3(m, (x * 82, y * 70, 4), (x * 24, y * 22, 152), s["trim"], r=5)
            KI.round_box(m, x * 82 - 9, y * 70 - 9, 3, x * 82 + 9, y * 70 + 9, 13, s["dark"])
        for z, f in ((60, 0.38), (104, 0.68)):
            w, d = 82 - 58 * f, 70 - 48 * f
            SM.line3(m, (x * w, -d, z), (x * w, d, z), s["trim"], r=2.6)
            SM.line3(m, (-w, x * d, z), (w, x * d, z), s["trim"], r=2.6)
    KI.round_box(m, -46, -28, 150, 46, 28, 156, s["dark"])
    KI.round_box(m, -44, -26, 156, 44, 26, 157, "rust_streak", r=0)
    for x in (-23, 23):                              # the wheels lie nearly flat, to be read from above
        KI.disc_slab(m, x, 0, 22, 160, 166, s["trim"], r0=17)
        KI.disc_slab(m, x, 0, 23, 162, 164, "opt_iron", r0=20)
        for k in range(6):
            q = k * math.pi / 3
            SM.line3(m, (x, 0, 163), (x + math.cos(q) * 18, math.sin(q) * 18, 163), "ochre2", r=1.5)
        KI.disc_slab(m, x, 0, 5, 156, 169, s["dark"])
        KI.disc_slab(m, x, 0, 2.5, 169, 171, s["glow"])
    t.fits(46, ("chest", -36, -52), ("vent", 34, -52), ("tank", 0, 60))
    t.fits(5, ("tank", 92, 6), ("vent", -92, 0), ("chest", 92, 24), ("chest", -92, 18))
    for x, y in ((-44, -26), (44, -26), (-44, 26), (44, 26)):
        t.lamp(x, y, 157)
    t.patch(12, 8, 44)


def foundry(t):
    """The shipwrights' hall: a warship's bridge set down on the deck, bows
    east and west, decks stepping up to the wheelhouse and its two funnels."""
    m, s = t.m, t.s
    for long, r, z0, z1 in ((112, 80, 5, 46), (96, 62, 46, 86), (74, 44, 86, 126)):
        t.tier(t.lens(long), r, z0, z1, step=13, half=4.2, taper=-4 if z0 == 5 else 0)
        for u in range(-int(long * 0.7), int(long * 0.7) + 1, 26):       # ribs up her sides
            w = (1 - (abs(u) / long) ** 2.4)
            for y in (-1, 1):
                if not (y < 0 and z0 == 5 and abs(u) < 52):
                    m.box(u - 2, y * r * w - 3.5, z0, u + 2, y * r * w + 3.5, z1 + 2, s["trim"])
    KI.round_box(m, -40, -30, 126, 40, 22, 146, s["body"])                # wheelhouse, glazed in front
    m.box(-38, -31, 131, 38, -29, 141, s["glow"])
    for u in range(-38, 39, 11):
        m.box(u - 1, -32, 129, u + 1, -29, 143, s["dark"])
    KI.round_box(m, -45, -36, 146, 45, 26, 150, s["dark"])
    KI.round_box(m, -43, -34, 149, 43, 24, 151, "rust_streak", r=0)
    for x in (-58, 58):
        t.stack(x, 4, 15, 84, 158, "banner")
        KI.disc_slab(m, x, 4, 15.6, 132, 142, "ochre2")
    m.cylinder((0, 6, 150), 3, 24, "z", s["trim"])
    SM.line3(m, (-26, 6, 164), (26, 6, 164), s["trim"], r=1.6)
    m.box(-2, 4, 171, 2, 8, 175, "lamp_red")
    t.fits(86, ("vent", -46, -28), ("vent", 46, -28), ("chest", 0, -48))
    t.fits(151, ("vent", -28, -12), ("hatch", 26, -14), ("flue", 34, 12), ("flue", -34, 12))
    for x in (-90, 90):                              # anchors and hawse at the bows
        KI.disc_slab(m, x, 0, 8, 46, 54, "opt_iron")
        KI.disc_slab(m, x, 0, 10, 52, 55, s["trim"])
    for k in range(7):                               # lifeboats on the boat deck
        x = -66 + k * 22
        w = 62 * (1 - (abs(x) / 96) ** 2.4)
        for y in (-1, 1):
            m.ellipsoid((x, y * (w - 9), 90), (9, 4.5, 4.5), "olive" if k % 2 else "ochre2")
    t.patch(16, 8, 84)


def ember(t):
    """Miners in a Concord hull: the ore house. White silos in a rank behind a
    square sorting hall, a covered belt climbing to their heads."""
    m, s = t.m, t.s
    t.tier(t.sided(4), 78, 5, 48)
    for x in (-54, 0, 54):                           # the silos, lids off the working ones
        KI.disc_slab(m, x, 40, 26, 48, 140, s["body"])
        for z in range(58, 136, 20):
            KI.disc_slab(m, x, 40, 27, z, z + 2, s["trim"])
        for q in range(12):
            m.cylinder((x + math.cos(q * math.tau / 12) * 26, 40 + math.sin(q * math.tau / 12) * 26, 48), 1.6, 90, "z", s["trim"])
        KI.disc_slab(m, x, 40, 28.5, 134, 142, s["trim"])
        m.g[K.disc_mask(m, x, 40, 23), 128:142] = 0
        KI.disc_slab(m, x, 40, 23, 126, 128, "rock1")
        mat = {-54: "copper", 0: "rock2", 54: "ochre"}[x]
        for _ in range(34):                          # what they hold
            q, d = t.rnd.uniform(0, math.tau), 19 * math.sqrt(t.rnd.random())
            m.ellipsoid((x + math.cos(q) * d, 40 + math.sin(q) * d, 131 - d * 0.1), (5, 5, 4), mat if t.rnd.random() < 0.75 else "rock1")
    KI.round_box(m, -80, 34, 146, 80, 46, 158, s["dark"])                 # the belt house over them
    KI.round_box(m, -82, 32, 156, 82, 48, 160, s["trim"])
    for x in range(-74, 75, 12):
        m.box(x, 33, 149, x + 7, 35, 154, s["glow"] if x % 5 else s["dim"])
    for x in (-54, 0, 54):
        for y in (22, 58):
            m.box(x - 2, y - 2, 140, x + 2, y + 2, 150, s["dark"])
        m.box(x - 2, 20, 148, x + 2, 60, 150, s["dark"])
    for k in range(4):                               # the climbing belt, in its glazed tunnel
        SM.line3(m, (-60 + k * 4, -52, 52), (62 + k * 4, 28, 150), s["body"] if k in (0, 3) else s["dark"], r=4)
    for f in np.linspace(0.05, 0.95, 13):
        x, y, z = -54 + 122 * f, -52 + 80 * f, 57 + 98 * f
        m.box(x - 3, y - 3, z - 2, x + 3, y + 3, z + 1, s["glow"] if f < 0.99 else s["dim"])
    for f in (0.35, 0.68):
        x, y = -54 + 122 * f, -52 + 80 * f
        m.box(x - 3, y - 3, 48, x + 3, y + 3, 48 + 98 * f, s["trim"])
    KI.round_box(m, -70, -68, 48, -40, -38, 70, "ochre2")                 # the hopper at its foot
    m.box(-66, -64, 66, -44, -42, 70, 0)
    m.box(-66, -64, 62, -44, -42, 66, "copper")
    t.fits(48, ("vent", 20, -62), ("tank", 48, -60), ("hatch", 66, -36), ("chest", 0, -64), ("chest", -20, -64), ("vent", 24, -20))
    t.hedge([(x, y) for x in (-100, 100) for y in (-22, -2, 18)] + [(-92, 44), (92, 44)], 6, 6)


def glacier(t):
    """The winter garden: a cross of glass halls lit from within, planted, a
    lantern where they meet. The one warm place on a run of ice."""
    m, s, g = t.m, t.s, t.m.g
    t.tier(t.round(), 88, 5, 26, step=12)
    for axis in (0, 1):
        A, B = (t.X, t.Y) if axis == 0 else (t.Y, t.X)
        for z in range(26, 106):
            w = 30.0 if z < 62 else 30 * math.sqrt(max(1 - ((z - 62) / 44) ** 2, 0))
            on = (np.abs(A) < 84) & (np.abs(B) < w)
            shell = on & ((np.abs(B) > w - 2.4) | (np.abs(A) > 81.5) | (z > 102))
            end = np.abs(A) > 81.5
            rib = (~end & (np.floor(np.abs(A)) % 12 < 1.5)) | (end & (np.floor(np.abs(B)) % 9 < 1.5)) | (z % 16 < 2) | (end & (np.abs(B) > w - 4))
            g[on & ~shell, z] = 0
            g[shell & rib, z] = M[s["trim"]]
            # panes: lamplight low down, the green of the beds behind, sky on the crown
            pane = np.floor(np.where(end, B / 9, A / 12))
            g[shell & ~rib, z] = M["glass" if z > 78 else s["dim"]]
            if 44 < z < 78:
                g[shell & ~rib & ((pane * 5 + z // 16 * 3) % 7 < 2), z] = M[s["glow"]]
            if z < 58:                               # palms and vines against the glass
                leaf = (z - 26) < 14 + 9 * np.sin(A * 0.55 + B * 0.7) + 5 * np.sin(A * 1.7 + B * 1.3)
                g[shell & ~rib & leaf, z] = M["leaf1" if z % 5 else "leaf3"]
    for x, y in ((-1, 0), (1, 0), (0, 1), (0, -1)):  # stone ends, and the way in below
        cx, cy = x * 84, y * 84
        w, d = (4, 34) if x else (34, 4)
        KI.round_box(m, cx - w, cy - d, 5, cx + w, cy + d, 30, s["body"])
        m.box(cx - w - 1, cy - d - 1, 28, cx + w + 1, cy + d + 1, 31, s["trim"])
    KI.disc_slab(m, 0, 0, 42, 26, 118, s["body"], r0=36)
    for k in range(12):
        q = (k + 0.5) * math.tau / 12
        m.box(math.cos(q) * 39 - 4, math.sin(q) * 39 - 4, 88, math.cos(q) * 39 + 4, math.sin(q) * 39 + 4, 112, s["glow"] if k % 3 else s["dim"])
    KI.disc_slab(m, 0, 0, 45, 114, 122, s["trim"], r0=34)
    t.dome(0, 0, 40, 120, 42, "glass", ribs=16)
    KI.disc_slab(m, 0, 0, 10, 158, 166, s["trim"])
    KI.disc_slab(m, 0, 0, 7, 164, 170, s["glow"])
    KI.disc_slab(m, 0, 0, 9, 170, 173, s["trim"])
    for x in (-1, 1):                                # ponds and trees between the halls
        for y in (-1, 1):
            KI.disc_slab(m, x * 58, y * 56, 20, 26, 29, s["trim"])
            KI.disc_slab(m, x * 58, y * 56, 17, 27, 29, "liq_water")
            t.hedge([(x * 58 + math.cos(q) * 24, y * 56 + math.sin(q) * 24) for q in np.arange(0, 6.2, 1.05) if np.hypot(x * 58 + math.cos(q) * 24, y * 56 + math.sin(q) * 24) < 82
                     and min(abs(x * 58 + math.cos(q) * 24), abs(y * 56 + math.sin(q) * 24)) > 36], 27, 6)
    t.hedge([(math.cos(q) * 103, math.sin(q) * 103) for q in np.arange(-0.6, 3.8, 0.26)], 6, 6)


def highbank(t):
    """The bank: a long marble block behind a colonnade, a gold-ribbed dome on
    its drum, strongroom towers at the back."""
    m, s = t.m, t.s
    KI.round_box(m, -96, -62, 5, 96, 56, 12, s["trim"])
    KI.round_box(m, -100, -56, 5, 100, 50, 9, s["body"])
    sq = t.oblong(88, 50)
    t.tier(sq, 0, 12, 72, step=16, half=5)
    for y in (-56, 53):                              # columns, front and back
        for u in range(-84, 85, 14):
            if y > 0 or abs(u) > 50 or True:
                m.cylinder((u, y, 12), 4, 50, "z", s["trim"])
                KI.disc_slab(m, u, y, 5.5, 12, 15, s["body"])
                KI.disc_slab(m, u, y, 5.5, 58, 62, "gold2")
        KI.round_box(m, -92, y - 7, 62, 92, y + 7, 74, s["body"])
        m.box(-92, y - 7.8, 66, 92, y + 7.8, 69, "gold2")
        KI.round_box(m, -94, y - 8, 73, 94, y + 8, 77, s["trim"])
    for x in (-88, 88):
        for y in (-36, -18, 0, 18, 36):
            m.cylinder((x + (4 if x > 0 else -4), y, 12), 4, 58, "z", s["trim"])
    t.tier(t.oblong(56, 40), 0, 72, 96, step=14)
    KI.disc_slab(m, 0, 0, 46, 96, 100, s["trim"])
    t.tier(t.round(), 42, 100, 128, step=11, half=3.6)
    for k in range(20):
        q = k * math.tau / 20
        m.cylinder((math.cos(q) * 45, math.sin(q) * 45, 100), 2.2, 26, "z", s["trim"])
    t.dome(0, 0, 43, 128, 38, s["body"], ribs=20, rib="gold2", eye=12)
    for x in (-68, 68):                              # strongrooms: windowless, banded
        KI.round_box(m, x - 17, 12, 72, x + 17, 46, 104, "rock2")
        for z in (78, 88, 98):
            m.box(x - 18, 11, z, x + 18, 47, z + 3, "gold2")
        KI.round_box(m, x - 19, 10, 104, x + 19, 48, 108, s["trim"])
        KI.disc_slab(m, x, 29, 10, 108, 111, s["dark"])
        KI.disc_slab(m, x, 29, 6, 110, 112, "gold2")
    t.hedge([(x, y) for x in (-74, 74) for y in (-34, -18, -2)], 73, 5.5)
    t.hedge([(math.cos(q) * 103, math.sin(q) * 103) for q in np.arange(0.75, 2.5, 0.22)], 6, 6)
    t.fits(5, ("vent", -30, 78), ("vent", 30, 78))


def aurora(t):
    """The grand hotel: three terraced wings round a slim tower, a pool on
    every roof and gardens between."""
    m, s = t.m, t.s
    for k, (top, long) in enumerate(((86, 84), (66, 90), (66, 90))):
        q = math.pi / 2 + k * math.tau / 3
        c, d = math.cos(q), math.sin(q)
        for z0, z1, ln, w in ((5, 46, long, 34), (46, 66, long - 18, 28), (66, 86, long - 40, 24)):
            t.tier(t.wing(q, ln, w), 0, z0, z1, step=11, half=3.6)
        for z, a0, a1, w in ((46, long - 14, long - 5, 22), (66, long - 34, long - 23, 17)):           # pools on the setbacks
            u, v = t.X * c + t.Y * d, -t.X * d + t.Y * c
            deck = (u > a0 - 2) & (u < a1 + 2) & (np.abs(v) < w + 2)
            m.g[deck, z] = M[s["trim"]]
            m.g[(u > a0) & (u < a1) & (np.abs(v) < w), z] = M["liq_water"]
            for e in (-1, 1):
                t.hedge([(c * (a0 + a1) / 2 - d * e * (w + 6), d * (a0 + a1) / 2 + c * e * (w + 6))], z, 4.5)
    t.tier(t.round(), 34, 46, 146, step=10, half=3.4)
    for z in range(65, 146, 20):                     # balconies wound round the tower
        KI.disc_slab(m, 0, 0, 38, z, z + 2, s["trim"], r0=30)
    KI.disc_slab(m, 0, 0, 40, 144, 148, s["trim"])
    KI.disc_slab(m, 0, 0, 37, 147, 149, "wood_warm2")
    KI.disc_slab(m, 0, 0, 40, 148, 152, s["trim"], r0=38)
    KI.disc_slab(m, -8, -6, 21, 148, 151, s["trim"])
    KI.disc_slab(m, -8, -6, 18, 149, 151, "liq_water")
    KI.disc_slab(m, 20, 16, 11, 149, 162, s["body"])
    KI.disc_slab(m, 20, 16, 14, 162, 165, "gold2")
    KI.disc_slab(m, 20, 16, 4, 165, 168, s["glow"])
    t.hedge([(math.cos(q) * 31, math.sin(q) * 31) for q in (1.6, 2.2, 2.8, 3.4, 5.4, 5.9)], 149, 5)
    for k in range(3):                               # gardens in the corners
        q = -math.pi / 2 + k * math.tau / 3
        if k == 0:
            continue
        x, y = math.cos(q) * 80, math.sin(q) * 80
        KI.disc_slab(m, x, y, 17, 5, 7, s["trim"])
        KI.disc_slab(m, x, y, 14, 6, 8, "liq_water")
        t.hedge([(x + math.cos(a) * 21, y + math.sin(a) * 21) for a in np.arange(0, 6.2, 0.8)], 6, 6)


# station: its halls' style (depth.py STYLES), its kit from space (spacedock.py LOOKS), the tower
TOWERS = {f.__name__: ("clan", "clans", f) for f in (clan_hold, anvil, cinder, ironwake, foundry)}
TOWERS.update({f.__name__: ("white", "concord", f) for f in (ember, glacier, highbank, aurora)})


def inside(key, fast=False):
    st, _, draw = TOWERS[key]
    t = Tower(st, key)
    draw(t)
    SM.porch(t.m, st, t.rnd, t.s["trim"], t.s["body"])
    m = KR.finish(t.m, seed=name_seed(key) % 89, dapple=0.1, light=0.45)
    m.extra["true_shade"] = True
    SM.strips(m, "vx_sm_core_" + key.replace("_", ""), "lmr", fast)


def outside(key):
    """The same tower as its station wears it from space: the one drawn for the
    deck, taken down to the space model's size and stretched to its height."""
    st, look, draw = TOWERS[key]
    t = Tower(st, key)
    draw(t)
    g = t.m.g
    p = SD.Piece(look, 112, 112, 122, SD.CORE_K, 41)
    ix, iz = np.arange(112), np.arange(116)
    for dx, dy, dz in ((1, 1, 1), (0, 1, 1), (1, 0, 1), (1, 1, 0), (0, 0, 0)):     # thin rails and legs survive
        i = np.clip((ix + 0.25 + dx * 0.5) * 2.3 - 11.8, 0, 233).astype(int)
        j = np.clip((ix + 0.25 + dy * 0.5) * 2.3 - 11.8, 0, 233).astype(int)
        k = np.clip((iz + 0.25 + dz * 0.5) * 1.52, 0, 175).astype(int)
        cut = g[np.ix_(i, j, k)]
        room = p.g[:, :, :116]
        room[room == 0] = cut[room == 0]
    p.g[p.r > 51] = 0
    h = p.h()
    i, j = np.unravel_index(np.argmax(h), h.shape)
    p.anchor("beacon", p.x[i, j], p.y[i, j])
    p.anchor("blink", p.x[i, j], p.y[i, j], int(h.max()) - 1)
    for k in range(6):
        q = k * math.tau / 6
        p.anchor("lights", 40 * math.cos(q), 40 * math.sin(q))
    p.dirt(0.7)
    p.export("tower_" + key.replace("_", ""))


def main():
    args = sys.argv[1:]
    for key in [a for a in args if not a.startswith("--")] or list(TOWERS):
        inside(key, "--fast" in args)
        outside(key)


if __name__ == "__main__":
    main()
