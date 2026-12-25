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
GEAR = {"clan": ("opt_iron", "ochre2", "olive", "rusty", "rust_streak"), "white": ("rock2", "gold2", "ivory", "rock3", "ivory2"),
        "hive": ("umbra_black2", "red_dark", "red2", "umbra_black2", "umbra_violet"),
        "": ("steel2", "brass", "copper", "wood_warm2", "copper")}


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


def limb(m, pts, r0, r1, mat, tip=None):
    """A tapering limb grown along a curve (points of a spline)."""
    n = 70
    pts = [np.array(p, float) for p in pts]
    for k in range(n + 1):
        f = k / n
        row = pts
        while len(row) > 1:
            row = [a + (b - a) * f for a, b in zip(row, row[1:])]
        r = r0 + (r1 - r0) * f
        m.ellipsoid(tuple(row[0]), (r, r, r), tip if tip and f > 0.86 else mat)


def shard(t, x, y, z0, high, r, lean, mats, n=6, turn=0.0):
    """One grown crystal: a leaning prism with a cut point, a face to a shade."""
    m = t.m
    for z in range(z0, min(z0 + high, 176)):
        f = (z - z0) / float(high)
        q = r * (1.0 if f < 0.72 else max((1 - f) / 0.28, 0.02)) * (0.8 + 0.2 * min(f * 4, 1))
        far, along, _ = t.sided(n, turn, x + lean[0] * f * high, y + lean[1] * f * high)
        on = far < q
        if not on.any():
            continue
        a = np.arctan2(t.Y - y - lean[1] * f * high, t.X - x - lean[0] * f * high)
        face = np.floor((a - turn) * n / math.tau + 0.5).astype(int) % n
        for k in range(n):
            m.g[on & (face == k), z] = M[mats[k % len(mats)]]
        if r > 9 and f < 0.72 and (z - z0) % 13 in (5, 6, 7, 8, 9):
            slit = on & (far > q - 2) & (np.abs(along) < q * 0.4) & (np.floor(along) % 5 > 1)
            m.g[slit, z] = M[t.s["glow"] if ((z - z0) // 13 * 3 + int(x)) % 4 == 0 else t.s["dim"]]
        edge = on & (np.abs(along) > q * math.tan(math.pi / n) - 1.3) & (far > q - 2)
        m.g[edge, z] = M["umbra_seam" if r > 9 and f > 0.93 else t.s["trim"]]


def hive_foot(t, r=88, high=30):
    """The swollen foot every Vharr tower grows from, veined and lit."""
    g, s = t.m.g, t.s
    for z in range(5, high):
        f = (z - 5) / float(high - 5)
        q = r * (1 - 0.16 * f ** 2) * (1 + 0.02 * np.cos(t.a * 15))
        on = t.R < q
        g[on & (t.R > q - 9), z] = M[s["body"]]
        ridge = np.cos(t.a * 15 + z * 0.05) > 0.8
        g[on & (t.R > q - 2.5) & ridge, z] = M[s["trim"]]
        cell = np.cos(t.a * 15 + z * 0.05) < -0.45
        if 9 <= z < high - 8:
            g[on & (t.R > q - 2) & cell, z] = M[s["dim"] if z % 9 > 1 else s["dark"]]
    q = r * 0.84
    g[t.R < q, high - 3:high] = M[s["dark"]]
    vein = np.abs(np.sin(t.a * 7.5 + 3.2 * np.sin(t.R * 0.09))) < 0.06
    g[(t.R < q) & vein, high - 1] = M[s["dim"]]


def vharr_hive(t):
    """The crown of the Swarm: twelve great ribs bend in over a burning heart
    and hold it, a gallery hung round them."""
    m, s = t.m, t.s
    hive_foot(t, 90, 32)
    for z in range(32, 126):                         # the heart, in its shell
        f = (z - 32) / 94.0
        q = 33 + 13 * math.sin(f * math.pi) - 8 * f
        on = t.R < q
        open_ = np.cos(t.a * 6 + f * 2.4) > 0.3
        m.g[on & (t.R > q - 6), z] = M[s["dark"]]
        m.g[on & (t.R > q - 3) & open_, z] = M["red_glow" if (np.floor(z / 5) % 3) else "red_glow_dim"]
        m.g[on & (t.R > q - 2) & (z % 15 < 2), z] = M[s["trim"]]
    m.ellipsoid((0, 0, 126), (25, 25, 17), "red_glow")
    for z in (72, 104):
        KI.disc_slab(m, 0, 0, 62 if z == 72 else 55, z, z + 3, s["dark"], r0=38)
        KI.disc_slab(m, 0, 0, 64 if z == 72 else 57, z, z + 6, s["trim"], r0=61 if z == 72 else 54)
    for k in range(12):
        q = (k + 0.5) * math.tau / 12
        c, d = math.cos(q), math.sin(q)
        top = 172 if k % 2 else 156
        limb(m, [(c * 82, d * 82, 12), (c * 92, d * 92, 92), (c * 56, d * 56, 158), (c * (16 if k % 2 else 26), d * (16 if k % 2 else 26), top)], 8.5, 1.8, s["body"], "umbra_violet")
        limb(m, [(c * 90, d * 90, 14), (c * 100, d * 100, 92), (c * 62, d * 62, 164), (c * (20 if k % 2 else 30), d * (20 if k % 2 else 30), top + 1)], 2.6, 1.0, "umbra_violet")
        for z in (72, 104):
            m.ellipsoid((c * 63, d * 63, z + 7), (3, 3, 4), "red_glow")


def keth(t):
    """The works hive: six-sided cells stacked like basalt, vats burning in the
    open ones, all stepping up to the master cell."""
    m, s = t.m, t.s
    KI.disc_slab(m, 0, 0, 96, 5, 14, s["dark"])
    size = 17.0
    rows = []
    for i in range(-3, 4):
        for j in range(-3, 4):
            x, y = size * 1.76 * (i + j * 0.5), size * 1.76 * j * 0.866
            d = math.hypot(x, y)
            if d < 84:
                rows.append((-y, x, y, d))
    for n, (_, x, y, d) in enumerate(sorted(rows)):
        h = int(156 - d * 1.36 + ((n * 37) % 7) * 6 - 18)
        far, along, _ = t.sided(6, math.pi / 6, x, y)
        on = far < size * 0.86
        for z in range(5, h):
            m.g[on & (far > size * 0.86 - 6), z] = M[s["body"]]
            if z % 22 in (0, 1):
                m.g[on & (far > size * 0.86 - 1.6), z] = M[s["trim"]]
            elif 8 < z % 22 < 16:
                w = (far > size * 0.86 - 1.6) & on & (np.abs(along) < 4.5)
                m.g[w, z] = M[s["dim"] if (n + z // 22) % 3 else s["glow"]]
        m.g[on, h - 4:h] = M[s["dark"]]
        m.g[on & (far > size * 0.86 - 2.4), h - 4:h + 2] = M[s["trim"]]
        if n % 3 == 0 or d < 5:                      # a vat
            m.g[far < size * 0.86 - 5, h - 4:h + 2] = 0
            m.g[far < size * 0.86 - 5, h - 6:h - 4] = M["red_glow_dim"]
            m.g[far < size * 0.86 - 9, h - 6:h - 4] = M["red_glow"]
        elif n % 3 == 1:
            KI.disc_slab(m, x, y, 6, h, h + 3, s["body"])
            KI.disc_slab(m, x, y, 4, h + 2, h + 5, "umbra_violet")
        else:
            t.fit("vent", round(x), round(y), h)


def silith(t):
    """Grown crystal: great leaning prisms burst from a dark geode, light
    caught in their roots."""
    m, s = t.m, t.s
    hive_foot(t, 90, 34)
    mats = ("umbra_black", "umbra_violet", "umbra_black2", "umbra_black", "umbra_violet", "umbra_black2")
    t.dome(0, 0, 60, 32, 26, s["body"], ribs=9, rib="red_glow_dim")
    for x, y, h, r, lx, ly, n in ((0, 6, 138, 25, 0.0, 0.0, 6), (-34, 14, 104, 17, -0.2, 0.06, 6), (36, 20, 114, 18, 0.18, 0.1, 6), (-20, -30, 78, 14, -0.18, -0.22, 6), (28, -28, 90, 15, 0.16, -0.18, 6),
                                  (4, 44, 96, 14, 0.02, 0.22, 6), (-58, -8, 62, 11, -0.3, -0.06, 5), (60, -4, 58, 11, 0.32, -0.08, 5), (-46, 46, 66, 11, -0.24, 0.24, 5), (50, 50, 60, 10, 0.24, 0.24, 5)):
        shard(t, x, y, 32, h, r, (lx, ly), mats, n, turn=x * 0.07 + 0.3)
        KI.disc_slab(m, x, y, r + 4, 32, 36, "red_glow_dim")
        for k in range(7):                           # small ones round each root
            q = k * math.tau / 7 + x
            shard(t, x + math.cos(q) * (r + 4), y + math.sin(q) * (r + 4), 30, 12 + (k * 5) % 14, 3.6, (math.cos(q) * 0.4, math.sin(q) * 0.4), mats, 5)


def broodfall(t):
    """The nursery: glowing cradles climb a spiral ramp round a tall stem and
    a moat of feed lies at its foot."""
    m, s = t.m, t.s
    KI.disc_slab(m, 0, 0, 100, 5, 8, s["trim"], r0=72)
    moat = (t.R < 97) & (t.R > 76) & ~((t.Y < -30) & (np.abs(t.X) < 60))
    m.g[moat, 6:8] = M["red_glow_dim"]
    m.g[moat & (np.sin(t.X * 0.21 + np.sin(t.Y * 0.16) * 2) > 0.75), 7] = M["red_glow"]
    for z in range(5, 160):                          # the stem, fluted and waisted
        f = (z - 5) / 155.0
        q = (72 - 46 * f ** 0.6 + 12 * max(f - 0.8, 0) * 5) * (1 + 0.035 * np.cos(t.a * 11 + z * 0.045))
        on = t.R < q
        m.g[on & (t.R > q - 8), z] = M[s["body"]]
        m.g[on & (t.R > q - 2) & (np.cos(t.a * 11 + z * 0.045) > 0.75), z] = M[s["trim"]]
        m.g[on & (t.R > q - 2) & (np.cos(t.a * 11 + z * 0.045) < -0.6) & (z % 17 > 6), z] = M[s["dim"]]
    turns, n = 2.6, 420
    for k in range(n):                               # the ramp
        f = k / float(n)
        q = -math.pi / 2 + 0.7 + f * turns * math.tau
        z = 18 + 118 * f
        r = 80 - 40 * f
        x, y = math.cos(q) * r, math.sin(q) * r
        KI.disc_slab(m, x, y, 13 - 4 * f, int(z), int(z) + 4, s["dark"])
        m.ellipsoid((math.cos(q) * (r + 12 - 4 * f), math.sin(q) * (r + 12 - 4 * f), z + 5), (1.8, 1.8, 2.5), s["trim"])
    for k in range(17):                              # the cradles
        f = (k + 0.4) / 17.0
        q = -math.pi / 2 + 0.7 + f * turns * math.tau
        z, r, e = 22 + 118 * f, 80 - 40 * f, 10.5 - 4 * f
        x, y = math.cos(q) * r, math.sin(q) * r
        m.ellipsoid((x, y, z + e), (e, e, e * 1.35), "red_glow" if k % 3 else "red_glow_dim")
        for j in range(5):
            a = j * math.tau / 5 + k
            limb(m, [(x + math.cos(a) * e, y + math.sin(a) * e, z), (x + math.cos(a) * e * 1.5, y + math.sin(a) * e * 1.5, z + e * 1.3), (x, y, z + e * 2.5)], 1.8, 1.0, s["body"])
    KI.disc_slab(m, 0, 0, 36, 156, 161, s["dark"])
    KI.disc_slab(m, 0, 0, 38, 158, 164, s["trim"], r0=35)
    m.ellipsoid((0, 0, 161), (25, 25, 12), "red_glow")
    for k in range(8):
        q = k * math.tau / 8
        limb(m, [(math.cos(q) * 34, math.sin(q) * 34, 158), (math.cos(q) * 30, math.sin(q) * 30, 172), (math.cos(q) * 8, math.sin(q) * 8, 174)], 3.4, 1.6, s["body"])


def vharr_gate(t):
    """The one tower strangers see: a square shaft that turns a quarter as it
    climbs, four fins of shell wound up its corners."""
    m, s = t.m, t.s
    hive_foot(t, 90, 26)
    for z in range(24, 168):
        f = (z - 24) / 144.0
        turn = f * math.pi / 2 + math.pi / 4 * 0
        half = 58 - 26 * f + 4 * math.sin(f * math.pi)
        far, along, _ = t.sided(4, turn)
        on = far < half
        m.g[on & (far > half - 9), z] = M[s["body"]]
        skin = on & (far > half - 2.4)
        k = (z - 24) % 16
        if 5 <= k < 12:
            pane = np.floor(along / 9)
            w = skin & (np.abs(along / 9 - pane - 0.5) < 0.36) & (np.abs(along) < half - 7)
            m.g[w, z] = M[s["dim"]]
            m.g[w & ((pane * 3 + (z - 24) // 16 * 5) % 7 < 2), z] = M[s["glow"]]
        elif k in (14, 15):
            m.g[(far < half + 2.5) & (far > half - 4), z] = M[s["trim"]]
        for e in range(4):                           # fins on the turning corners
            q = turn + math.pi / 4 + e * math.pi / 2
            r = half * 1.414
            for j in range(5):
                x, y = math.cos(q) * (r - 4 + j * 3), math.sin(q) * (r - 4 + j * 3)
                m.g[K.disc_mask(m, x, y, 4.4 - j * 0.65), z] = M[s["dark"] if j < 4 else "umbra_violet"]
    far, along, _ = t.sided(4, math.pi / 2)
    m.g[far < 32, 164:168] = M[s["dark"]]
    m.g[(far < 34) & (far > 30), 164:172] = M[s["trim"]]
    KI.disc_slab(m, 0, 0, 19, 167, 171, s["body"])
    KI.disc_slab(m, 0, 0, 15, 169, 172, "red_glow_dim")
    KI.disc_slab(m, 0, 0, 8, 170, 173, "red_glow")
    for k in range(4):
        q = k * math.pi / 2 + 0.785
        KI.disc_slab(m, math.cos(q) * 76, math.sin(q) * 76, 7, 24, 40, s["body"])
        KI.disc_slab(m, math.cos(q) * 76, math.sin(q) * 76, 5, 38, 42, "red_glow")


def kepler(t):
    """The flight school: two crescent towers face each other over an open
    court, tied by glazed bridges, one a third taller than the other."""
    m, s, g = t.m, t.s, t.m.g
    t.tier(t.round(), 88, 5, 26, step=12)
    for side, top in ((-1, 166), (1, 126)):
        cx = side * 8
        d_out, d_in = np.hypot(t.X - cx, t.Y), np.hypot(t.X + side * 22, t.Y)
        for z in range(24, top):
            f = (z - 24) / 142.0
            far = np.maximum(d_out - (74 - 10 * f), 54 - d_in)
            on = (far < 0) & (t.X * side > 6)
            skin = on & (far > -2.4)
            g[on & (far > -8), z] = M[s["body"]]
            u = t.a * 74 / 9.0
            k = (z - 24) % 18
            if 4 <= k < 14:
                w = skin & (np.abs(u - np.floor(u) - 0.5) < 0.38)
                cell = np.floor(u) * 5 + (z - 24) // 18 * 3
                g[w, z] = M[s["dim"]]
                g[w & (cell % 7 < 2), z] = M[s["glow"]]
                g[w & (cell % 7 == 4), z] = M[s["dark"]]
            elif k in (15, 16):
                g[(far < 2) & (far > -3) & (t.X * side > 5), z] = M[s["trim"]]
        roof = (np.maximum(d_out - (74 - 10 * (top - 24) / 142.0), 54 - d_in) < 2) & (t.X * side > 5)
        edge = roof & (np.maximum(d_out - (74 - 10 * (top - 24) / 142.0), 54 - d_in) > -1.5)
        g[roof, top - 2:top] = M["wood_warm2"]
        g[edge, top - 2:top + 3] = M[s["trim"]]
        for q in (-0.5, 0.0, 0.5):
            x, y = cx + side * math.cos(q) * 52, math.sin(q) * 52
            t.fit(("vent", "tank", "flue")[int(q * 2 + 1)], round(x), round(y), top)
        t.lamp(cx + side * 60, 18, top)
    for z, w in ((58, 34), (94, 30)):                # bridges over the court
        KI.round_box(m, -w, -7, z, w, 7, z + 14, s["dark"])
        for u in range(-w + 2, w - 5, 9):
            m.box(u, -8, z + 4, u + 6, 8, z + 11, s["glow"] if u % 2 else s["dim"])
        m.box(-w, -9, z + 13, w, 9, z + 16, s["trim"])
    KI.disc_slab(m, 0, -44, 21, 26, 29, s["trim"])
    KI.disc_slab(m, 0, -44, 18, 27, 30, "leaf1")
    t.hedge([(math.cos(q) * 11, -44 + math.sin(q) * 11) for q in np.arange(0, 6.2, 1.05)], 30, 5)


def haven(t):
    """The old colony's town hall: brick wings under copper roofs, a clock
    tower over the square with four lit faces."""
    m, s, g = t.m, t.s, t.m.g
    t.tier(t.oblong(84, 44), 0, 5, 46, body="rusty", step=14)
    for z in range(46, 78):                          # the long roof, hipped, seamed copper
        f = (z - 46) / 32.0
        far, _, _ = t.oblong(88 - 34 * f, 48 * (1 - f) + 2)
        g[far < 0, z] = M["copper"]
        g[(far < 0) & (far > -2) & (np.floor(t.X) % 12 < 2), z] = M["bark"]
    for x in (-60, -30, 30, 60):                     # dormers
        KI.round_box(m, x - 7, -44, 46, x + 7, -16, 62, "rusty")
        m.box(x - 4, -45, 49, x + 4, -43, 58, s["glow"])
        m.box(x - 9, -46, 61, x + 9, -14, 65, s["dark"])
    for x in (-74, 74):
        for y in (-18, 18):
            KI.round_box(m, x - 5, y - 5, 46, x + 5, y + 5, 84, "rusty")
            KI.round_box(m, x - 6, y - 6, 80, x + 6, y + 6, 84, s["dark"])
    c = (0, -30)
    KI.round_box(m, -24, -54, 5, 24, -6, 132, "rusty")
    for x in (-24, 24):                              # stone quoins
        for y in (-54, -6):
            for z in range(6, 130, 10):
                KI.round_box(m, x - 4, y - 4, z, x + 4, y + 4, z + 6, s["trim"])
    for z in (50, 88, 130):
        KI.round_box(m, -27, -57, z, 27, -3, z + 4, s["trim"])
    for z in (58, 72):
        for u in (-14, 0, 14):
            m.box(u - 4, -55, z, u + 4, -53, z + 9, s["glow"] if u else s["dim"])
            m.box(-25, c[1] + u - 4, z, 25, c[1] + u + 4, z + 9, s["dim"])
    for y, f in ((-55, -1), (-5, 1)):                # the clock
        KI.disc_xz(m, 0, 109, 17, y - 1, y + 1, s["trim"])
        KI.disc_xz(m, 0, 109, 14.5, y - 2, y + 2, s["glow"])
    for k in range(12):
        q = k * math.tau / 12
        m.box(math.cos(q) * 12 - 1, -58, 109 + math.sin(q) * 12 - 1, math.cos(q) * 12 + 1, -56, 109 + math.sin(q) * 12 + 1, "soot")
    SM.line3(m, (0, -58, 109), (0, -58, 119), "soot", r=1.2)
    SM.line3(m, (0, -58, 109), (7, -58, 105), "soot", r=1.2)
    for x in (-25, 25):
        for z in range(95, 124):
            w = math.sqrt(max(14.5 ** 2 - (z - 109) ** 2, 0))
            m.box(x - 1.5, c[1] - w, z, x + 1.5, c[1] + w, z + 1, s["glow"])
    for x in (-18, 18):                              # the open belfry and its spire
        for y in (-48, -12):
            KI.round_box(m, x - 4, y - 4, 134, x + 4, y + 4, 150, s["trim"])
    m.ellipsoid((0, c[1], 143), (9, 9, 8), "brass")
    for z in range(150, 175):
        far, _, _ = t.sided(4, 0, *c)
        q = 26 * (1 - (z - 150) / 26.0) ** 0.9
        g[far < q, z] = M["copper" if z % 6 else "bark"]
    KI.round_box(m, -27, -57, 148, 27, -3, 151, s["dark"])
    t.hedge([(x, y) for x in (-96, 96) for y in (-14, 4, 22)] + [(x, 62) for x in (-60, -30, 0, 30, 60)], 6, 6)


def eidolon(t):
    """The relic order's abbey: a tall nave with flying buttresses, a round
    chapel at its head, and an open lantern of ribs over the crossing."""
    m, s, g = t.m, t.s, t.m.g
    for z in range(5, 104):                          # the nave, north to south, steep roof
        w = 25.0 if z < 70 else 25 * (1 - (z - 70) / 34.0) + 1.5
        on = (np.abs(t.X) < w) & (t.Y > -80) & (t.Y < 62)
        g[on, z] = M[s["body"] if z < 70 else "bark"]
        if z >= 70:
            g[on & (np.floor(t.Y) % 9 < 1.5), z] = M[s["trim"]]
    for y in list(range(-66, -10, 19)) + list(range(22, 62, 19)):          # tall windows and buttresses
        for e in (-1, 1):
            m.box(e * 25 - 1.5, y + 5, 40, e * 25 + 1.5, y + 14, 62, s["dim"])
            m.box(e * 25 - 1.5, y + 7, 60, e * 25 + 1.5, y + 12, 67, s["glow"])
            KI.round_box(m, e * 54 - 5, y - 4, 5, e * 54 + 5, y + 4, 52, s["trim"])
            KI.disc_slab(m, e * 54, y, 3, 52, 62, s["trim"])
            limb(m, [(e * 54, y, 46), (e * 44, y, 66), (e * 24, y, 66)], 3, 3, s["trim"])
    t.tier(t.oblong(46, 78), 0, 5, 30, step=19, half=4)                    # aisles under them
    m.box(-25, -78, 28, 25, 62, 34, s["body"])
    for x in (-34, 34):                              # west front: two spires and the rose
        KI.round_box(m, x - 13, -84, 5, x + 13, -58, 96, s["body"])
        for z in (30, 60, 92):
            KI.round_box(m, x - 14.5, -85.5, z, x + 14.5, -56.5, z + 4, s["trim"])
        for z in (40, 70):
            m.box(x - 5, -85, z, x + 5, -57, z + 16, s["dim"])
        for z in range(96, 142):
            far, _, _ = t.sided(8, 0.39, x, -71)
            g[far < 13 * (1 - (z - 96) / 47.0), z] = M["bark" if z % 8 else "brass"]
        KI.disc_slab(m, x, -71, 1.5, 140, 148, "brass")
    KI.disc_xz(m, 0, 64, 17, -83, -78, s["trim"])
    KI.disc_xz(m, 0, 64, 14, -84, -78, s["dim"])
    for k in range(8):
        q = k * math.tau / 8
        SM.line3(m, (0, -84, 64), (math.cos(q) * 15, -84, 64 + math.sin(q) * 15), s["trim"], r=1)
    KI.disc_xz(m, 0, 64, 5, -85, -78, s["glow"])
    t.tier(t.round(0, 58), 36, 5, 58, step=11, half=3.5)                   # the chapel
    t.dome(0, 58, 34, 58, 26, "bark", ribs=14, eye=7)
    t.tier(t.sided(8, 0.39, 0, 4), 31, 60, 112, step=13, half=3.6)         # crossing tower
    for k in range(8):                               # its open crown
        q = 0.39 + k * math.tau / 8
        c, d = math.cos(q), math.sin(q)
        limb(m, [(c * 32, 4 + d * 32, 108), (c * 33, 4 + d * 33, 146), (c * 5, 4 + d * 5, 172)], 3.6, 2, s["trim"])
        KI.disc_slab(m, c * 32, 4 + d * 32, 2, 112, 128, "brass")
    m.ellipsoid((0, 4, 124), (13, 13, 13), s["glow"])
    KI.disc_slab(m, 0, 4, 17, 112, 115, s["dark"])
    t.hedge([(e * 78, y) for e in (-1, 1) for y in (-40, -20, 0, 20, 40)], 6, 6)


def farwatch(t):
    """The listening post: one great dish, tipped to the south sky, carried on
    a drum of dark rooms by a cradle of struts."""
    m, s, g = t.m, t.s, t.m.g
    t.tier(t.sided(12), 84, 5, 28, step=15, half=4)
    t.tier(t.round(), 40, 28, 64, step=13, half=4)
    for k in range(12):                              # the cradle
        q = k * math.tau / 12
        c, d = math.cos(q), math.sin(q)
        SM.line3(m, (c * 38, d * 38, 62), (c * 66, d * 66, 108 + d * 22), s["trim"], r=2.8)
        SM.line3(m, (c * 38, d * 38, 62), (math.cos(q + 0.52) * 66, math.sin(q + 0.52) * 66, 108 + math.sin(q + 0.52) * 22), s["dark"], r=1.8)
    KI.disc_slab(m, 0, 0, 32, 60, 74, s["dark"])
    n = np.array([0, -0.32, 1.0]) / math.hypot(0.32, 1)                    # the way it looks
    zz = np.arange(176)
    P = (t.X[:, :, None] * n[0] + t.Y[:, :, None] * n[1] + (zz[None, None, :] - 74) * n[2])
    D = np.sqrt(np.maximum(t.X[:, :, None] ** 2 + t.Y[:, :, None] ** 2 + (zz[None, None, :] - 74.0) ** 2 - P ** 2, 0))
    bowl = 38 * (D / 92.0) ** 2
    dish = (D < 92) & (P > bowl) & (P < bowl + 4)
    g[(D < 91) & (P >= bowl + 4)] = 0                # nothing of the cradle comes through
    g[dish] = M[s["dark"]]
    front = (D < 92) & (P >= bowl + 2.6) & (P < bowl + 4)
    ang = np.arctan2((t.Y[:, :, None] * n[2] - (zz[None, None, :] - 74) * n[1]), np.broadcast_to(t.X[:, :, None], D.shape))
    g[front] = M["white2"]
    g[front & (((ang * 24 / math.tau) % 1.0) < 0.07 + 1.2 / np.maximum(D, 8))] = M[s["trim"]]
    g[front & (D % 23 < 1.6)] = M[s["trim"]]
    g[(D > 89) & (D < 93.5) & (P > bowl - 2) & (P < bowl + 7)] = M["orange"]
    f = np.array([0, 0, 74.0]) + n * 78              # the feed, on three legs
    for k in range(3):
        q = math.pi / 2 + k * math.tau / 3
        e = np.array([math.cos(q), math.sin(q) * n[2], -math.sin(q) * n[1]]) * 78 + np.array([0, 0, 74.0]) + n * 30
        SM.line3(m, tuple(e), tuple(f), s["trim"], r=2)
    m.ellipsoid(tuple(f), (9, 9, 8), s["dark"])
    m.ellipsoid(tuple(f + n * 5), (6, 6, 5), "lamp_red")
    m.ellipsoid(tuple(np.array([0, 0, 74.0]) + n * 6), (10, 10, 7), "orange")
    t.fits(28, ("vent", -64, -30), ("vent", 64, -30), ("tank", -4, -66), ("chest", 26, -68), ("chest", -30, -68))


def abandoned_works(t):
    """A dead plant's cooling tower, one side fallen in: people have built
    their lit timber homes up the inside of it."""
    m, s, g = t.m, t.s, t.m.g
    rnd = t.rnd
    t.tier(t.sided(10), 92, 5, 18, rows=False)
    for z in range(18, 168):
        f = (z - 18) / 150.0
        q = 84 - 62 * f + 48 * f * f                 # waisted
        gap = np.abs(np.angle(np.exp(1j * (t.a + math.pi / 2 - 0.12)))) < 0.95 * max(f - 0.13, 0) ** 0.6 + 0.09 * np.sin(z * 0.45) + 0.05 * np.sin(z * 1.3)
        on = (t.R < q) & (t.R > q - 6) & ~gap
        g[on, z] = M["steel2"]
        g[on & (np.floor(t.a * 40 / math.tau) % 5 == 0), z] = M["steel"]
        g[on & (z % 24 < 2), z] = M[s["body"]]
        if z > 160:
            g[on, z] = M["orange" if (np.floor(z / 4) % 2) else "white2"]
    for k, (z0, r) in enumerate(((18, 66), (44, 56), (70, 49), (96, 44), (122, 42))):      # floors of homes, open to the gap
        back = t.R < r
        front = t.Y > -r * 0.62 + k * 13
        fl = back & front
        g[fl, z0:z0 + 3] = M["wood_warm2"]
        room = fl & (t.Y > -r * 0.62 + k * 13 + 15)
        g[room, z0 + 3:z0 + 22] = M["bark" if k % 2 else "rusty"]
        lip = room & (t.Y < -r * 0.62 + k * 13 + 17)
        for u in range(-r + 8, r - 8, 14):
            kind = rnd.random()
            on = lip & (t.X > u) & (t.X < u + 8)
            g[on, z0 + 7:z0 + 16] = M[s["glow"] if kind < 0.4 else s["dim"] if kind < 0.85 else s["dark"]]
        rail = fl & (t.Y < -r * 0.62 + k * 13 + 1.6)
        g[rail & (np.floor(t.X) % 5 == 0), z0 + 3:z0 + 8] = M[s["trim"]]
        g[rail, z0 + 8:z0 + 9] = M[s["trim"]]
        y = -r * 0.62 + k * 13 + 7
        for u in (-r * 0.45, r * 0.3):
            if k % 2:
                t.fit("chest", round(u), round(y), z0 + 3)
            else:
                SM.bush(m, u, y, z0 + 4, 4.5, rnd)
        SM.line3(m, (-r * 0.6, y - 5, z0 + 20), (r * 0.6, y - 5, z0 + 17), "bark", r=0.8)           # a string of lamps
        for u in np.linspace(-r * 0.55, r * 0.55, 7):
            t.lamp(u, y - 5, int(z0 + 15))
    g[(t.R < 40) & (t.Y > 14), 144:147] = M["wood_warm2"]
    KI.disc_slab(m, 10, 26, 9, 147, 160, "copper")
    for x, y, k in ((-46, -70, 11), (-34, -78, 7), (52, -66, 12), (62, -54, 7), (40, -76, 6)):     # what fell
        m.ellipsoid((x, y, 18), (k, k * 0.8, k * 0.7), "steel2")
    t.fits(5, ("tank", 100, 10), ("chest", -100, 8))


def crossroads(t):
    """The junction: four great legs sweep up from the four avenues and meet
    under a glazed look-out, open street beneath them."""
    m, s, g = t.m, t.s, t.m.g
    KI.disc_slab(m, 0, 0, 96, 5, 7, "wood_warm2")
    for k in range(4):
        q = math.pi / 4 + k * math.pi / 2
        c, d = math.cos(q), math.sin(q)
        for z in range(5, 132):                      # each leg a lit building in itself, leaning in
            f = (z - 5) / 127.0
            r = 84 - 66 * f ** 0.62
            w = 23 - 9 * f
            u = (t.X - c * r) * c + (t.Y - d * r) * d
            v = -(t.X - c * r) * d + (t.Y - d * r) * c
            far = np.maximum(np.abs(u) - (w - 4), np.abs(v) - w)
            on = far < 0
            g[on, z] = M[s["body"]]
            skin = on & (far > -2)
            if z % 16 in (6, 7, 8, 9, 10, 11):
                al = np.where(np.abs(v) - w > np.abs(u) - w + 4, u, v)
                g[skin & (np.floor(al) % 9 > 2), z] = M[s["glow"] if (z // 16 + k) % 3 == 0 else s["dim"]]
            corner = on & (np.abs(u) > w - 7) & (np.abs(v) > w - 3)
            g[corner, z] = M["orange" if z % 32 < 16 else s["trim"]]
    for z, w in ((58, 44), (96, 33)):                # ring streets between the legs
        KI.disc_slab(m, 0, 0, w + 9, z, z + 4, s["dark"], r0=w - 8)
        KI.disc_slab(m, 0, 0, w + 10, z + 3, z + 9, s["trim"], r0=w + 8)
        for k in range(16):
            q = k * math.tau / 16
            t.lamp(math.cos(q) * (w + 9), math.sin(q) * (w + 9), z + 9)
    for z in range(128, 158):                        # the look-out, flared glass
        q = 30 + 16 * math.sin((z - 128) / 30.0 * math.pi * 0.62)
        on = t.R < q
        g[on, z] = M[s["dark"]]
        if 134 < z < 152:
            pane = (np.floor(t.a * 32 / math.tau * 1.0) % 2 > 0) | (((t.a * 32 / math.tau) % 1.0) > 0.16)
            g[on & (t.R > q - 2.5), z] = M[s["trim"]]
            g[on & (t.R > q - 2.5) & pane, z] = M[s["glow"] if (z // 6) % 2 else s["dim"]]
    KI.disc_slab(m, 0, 0, 49, 156, 160, s["trim"])
    KI.disc_slab(m, 0, 0, 46, 158, 161, "wood_warm2")
    KI.disc_slab(m, 0, 0, 20, 160, 168, s["body"])
    KI.disc_slab(m, 0, 0, 22, 167, 170, s["trim"])
    KI.disc_slab(m, 0, 0, 12, 169, 172, s["glow"])
    for k in range(8):
        q = k * math.tau / 8 + 0.2
        SM.bush(m, math.cos(q) * 34, math.sin(q) * 34, 161, 5, t.rnd)


def pale_reach(t):
    """The lighthouse, last lamp before the dark: a tapering banded shaft, a
    gallery, a lantern room you can see from anywhere, cottages at its foot."""
    m, s, g = t.m, t.s, t.m.g
    for z in range(5, 20):                           # the rock it stands on
        q = 90 - (z - 5) * 0.9 + 3 * np.sin(t.a * 7) + 2 * np.sin(t.a * 17 + z)
        g[t.R < q, z] = M["gunmetal2" if z % 5 else s["body"]]
    for z in range(20, 126):
        f = (z - 20) / 106.0
        q = 46 - 20 * f ** 0.75 + 0.0
        on = t.R < q
        g[on, z] = M["ivory" if int(f * 6) % 2 == 0 else "rust"]
        if z % 26 in (12, 13, 14, 15, 16, 17, 18):
            for k in range(8):
                a = np.angle(np.exp(1j * (t.a - k * math.tau / 8 - (z // 26) * 0.4)))
                w = on & (t.R > q - 2) & (np.abs(a) * q < 3.4)
                g[w, z] = M[s["glow"]]
                g[on & (t.R > q - 1.4) & (np.abs(a) * q < 5) & ~w, z] = M[s["dark"]]
    for k in range(16):                              # brackets, then the gallery
        q = k * math.tau / 16
        SM.line3(m, (math.cos(q) * 25, math.sin(q) * 25, 112), (math.cos(q) * 39, math.sin(q) * 39, 126), s["dark"], r=1.8)
    KI.disc_slab(m, 0, 0, 42, 125, 129, s["dark"])
    KI.disc_slab(m, 0, 0, 43, 135, 137, s["trim"], r0=41)
    for k in range(32):
        q = k * math.tau / 32
        m.box(math.cos(q) * 42 - 0.8, math.sin(q) * 42 - 0.8, 128, math.cos(q) * 42 + 0.8, math.sin(q) * 42 + 0.8, 136, s["trim"])
    KI.disc_slab(m, 0, 0, 25, 129, 133, s["body"])
    KI.disc_slab(m, 0, 0, 22, 133, 156, s["glow"])
    for k in range(12):                              # the lantern's bars
        q = k * math.tau / 12
        m.cylinder((math.cos(q) * 22, math.sin(q) * 22, 131), 1.6, 26, "z", s["dark"])
        q += math.tau / 24
        SM.line3(m, (math.cos(q) * 23, math.sin(q) * 23, 144), (math.cos(q) * 23, math.sin(q) * 23, 146), s["dark"], r=1.4)
    for z in range(156, 172):
        g[t.R < 27 * math.sqrt(max(1 - ((z - 156) / 17.0) ** 2, 0)), z] = M["copper" if z % 5 else "bark"]
    KI.disc_slab(m, 0, 0, 4, 170, 176, "brass")
    for q, w, mat in ((0.1, 17, "wood_warm2"), (0.95, 14, "rusty"), (2.2, 16, "wood_warm2"), (3.05, 14, "rusty"), (3.9, 13, "wood_warm2"), (5.52, 13, "rusty")):
        x, y = round(math.cos(q) * 66), round(math.sin(q) * 66)              # keepers' cottages
        KI.round_box(m, x - w, y - 11, 18, x + w, y + 11, 40, mat)
        for u in (-w + 5, w - 12):
            m.box(x + u, y - 12, 25, x + u + 7, y - 10, 34, s["glow"])
        m.box(x - 2, y - 12, 19, x + 3, y - 10, 33, s["dark"])
        for z in range(40, 54):
            m.box(x - w - 2, y - 13 + (z - 40), z, x + w + 2, y + 13 - (z - 40), z + 1, "copper" if z % 4 else "bark")
        t.fit("flue", x + w - 5, y + 5, 44)


def narrows(t):
    """The toll house: two sheer slabs with a slot of light between, joined
    high up by the customs hall that spans it."""
    m, s, g = t.m, t.s, t.m.g
    t.tier(t.oblong(86, 60), 0, 5, 26, step=14)
    for side in (-1, 1):
        for z in range(24, 170 if side < 0 else 156):
            f = (z - 24) / 146.0
            hx, hy = 25 - 3 * f, 52 - 16 * f         # raked end walls
            ex, ey = np.abs(t.X - side * 46) - hx, np.abs(t.Y - 4) - hy
            far = np.maximum(ex, ey)
            on = far < 0
            g[on, z] = M[s["body"]]
            skin = on & (far > -2.2)
            k = (z - 24) % 16
            if 4 <= k < 12:
                al = np.where(ex > ey, t.Y, t.X - side * 46)
                pane = np.floor(al / 8)
                w = skin & (np.abs(al / 8 - pane - 0.5) < 0.3)
                cell = (pane * 5 + (z - 24) // 16 * 3 + side) % 7
                g[w, z] = M[s["dim"]]
                g[w & (cell < 2), z] = M[s["glow"]]
                g[w & (cell > 5), z] = M[s["dark"]]
            elif k == 14:
                g[skin, z] = M[s["trim"]]
            slot = on & (ex > -2.2) & ((t.X - side * 46) * side < 0) & (np.abs(t.Y - 4) < 9)      # the lit slot, face to face
            g[slot, z] = M["lamp_amber" if z % 16 < 11 else s["dark"]]
            g[on & (np.abs(t.X - side * 46) > hx - 4) & (np.abs(t.Y - 4) > hy - 4), z] = M[s["trim"]]
        top = 170 if side < 0 else 156
        far = np.maximum(np.abs(t.X - side * 46) - 22, np.abs(t.Y - 4) - 36)
        g[far < 0, top - 3:top] = M[s["dark"]]
        g[(far < 1) & (far > -2.5), top - 3:min(top + 4, 176)] = M["orange"]
        if side > 0:
            t.fits(top, ("vent", 46, 20), ("tank", 46, -12), ("flue", 58, 28))
        else:
            KI.disc_slab(m, -46, 4, 15, top - 1, top + 2, s["trim"])
            KI.disc_slab(m, -46, 4, 11, top, top + 3, s["glow"])
    KI.round_box(m, -34, -26, 104, 34, 34, 134, s["dark"])                # the hall across
    for z in (109, 121):
        for u in range(-22, 20, 9):
            m.box(u, -27, z, u + 6, 35, z + 8, s["glow"] if (u // 9 + z) % 3 else s["dim"])
    KI.round_box(m, -30, -29, 132, 30, 37, 137, s["trim"])
    KI.round_box(m, -26, -25, 136, 26, 33, 138, "wood_warm2", r=0)
    for x in (-14, 14):
        SM.bush(m, x, -12, 138, 6, t.rnd)
    KI.round_box(m, -21, -38, 26, 21, 42, 28, s["dark"])                  # the toll lanes below, each with its lamps
    for x in (-14, 0, 14):
        KI.round_box(m, x - 2, -34, 28, x + 2, 38, 33, s["trim"])
        for y in range(-30, 38, 11):
            t.lamp(x, y, 33)
    for y in (-44, 48):
        KI.round_box(m, -21, y - 5, 26, 21, y + 5, 44, s["body"])
        m.box(-17, y - 5.6, 31, 17, y + 5.6, 38, s["dim"])
    t.fits(5, ("vent", -40, 82), ("vent", 40, 82), ("chest", 98, -8), ("tank", -100, 6))


# station: its halls' style (depth.py STYLES), its kit from space (spacedock.py LOOKS), the tower
TOWERS = {f.__name__: ("clan", "clans", f) for f in (clan_hold, anvil, cinder, ironwake, foundry)}
TOWERS.update({f.__name__: ("white", "concord", f) for f in (ember, glacier, highbank, aurora)})
TOWERS.update({f.__name__: ("hive", "swarm", f) for f in (vharr_hive, keth, silith, broodfall, vharr_gate)})
TOWERS.update({f.__name__: ("", "colony", f) for f in (kepler, haven, eidolon, farwatch, abandoned_works, crossroads, pale_reach, narrows)})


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
