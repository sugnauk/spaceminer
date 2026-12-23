"""Small stories left behind in places (godot/src/stations/site_tale.gd): what
people left on a table, a wall or a floor, set out so you can work out what
happened there. The words are in tools/content_tales.py.

    python3 art/voxel/pipeline/tales.py [names...] [--fast]

  vx_tl_<story>_<thing>   a piece in the room. Wall pieces hang: they start
                          above the floor and stand on nothing.
  vx_tc_<story>_<clue>    the same thing close up, turned towards you, for the
                          card you read it on (ui/tale_card.gd)

Coordinates are fine voxels centred on the footprint like props.py: x = east,
+y = north, z = up, a person is 40 tall, the walls of a site 26. You see the
top and the south face. Pictures and writing are drawn on a small canvas
(Page) once, at any size, then pressed onto a wall or a sheet.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402
from PIL import Image, ImageDraw  # noqa: E402

import voxlib as V  # noqa: E402
from atelier import model  # noqa: E402
from contract_hub import FONT as HUB_FONT  # noqa: E402
from props import block, crate, local  # noqa: E402

FONT = dict(HUB_FONT)
FONT.update({
    "G": "01111 10000 10000 10111 10001 10001 01111", "H": "10001 10001 10001 11111 10001 10001 10001",
    "K": "10001 10010 10100 11000 10100 10010 10001", "L": "10000 10000 10000 10000 10000 10000 11111",
    "M": "10001 11011 10101 10101 10001 10001 10001", "P": "11110 10001 10001 11110 10000 10000 10000",
    "Q": "01110 10001 10001 10001 10101 10010 01101", "U": "10001 10001 10001 10001 10001 10001 01110",
    "V": "10001 10001 10001 10001 10001 01010 00100", "Y": "10001 10001 01010 00100 00100 00100 00100",
    "Z": "11111 00001 00010 00100 01000 10000 11111",
    "0": "01110 10001 10011 10101 11001 10001 01110", "1": "010 110 010 010 010 010 111",
    "2": "01110 10001 00001 00110 01000 10000 11111", "3": "11110 00001 00001 01110 00001 00001 11110",
    "4": "00010 00110 01010 10010 11111 00010 00010", "5": "11111 10000 11110 00001 00001 10001 01110",
    "6": "01110 10000 10000 11110 10001 10001 01110", "7": "11111 00001 00010 00100 01000 01000 01000",
    "8": "01110 10001 10001 01110 10001 10001 01110", "9": "01110 10001 10001 01111 00001 00001 01110",
    ":": "0 0 1 0 1 0 0", ".": "0 0 0 0 0 0 1", "'": "1 1 0 0 0 0 0", ",": "00 00 00 00 00 01 10"})


# ================================================================ helpers


class Page:
    """A small picture in materials. Empty cells keep what is under them."""

    def __init__(self, w, h, paper=None):
        self.mats = [None]
        self.im = Image.new("L", (int(w), int(h)), 0)
        self.d = ImageDraw.Draw(self.im)
        self.w, self.h = int(w), int(h)
        if paper:
            self.d.rectangle((0, 0, w, h), fill=self.ink(paper))

    def ink(self, mat):
        if mat not in self.mats:
            self.mats.append(mat)
        return self.mats.index(mat)

    def line(self, pts, mat, w=1):
        self.d.line([tuple(p) for p in pts], fill=self.ink(mat), width=max(1, int(round(w))))

    def rect(self, x0, y0, x1, y1, mat):
        self.d.rectangle((x0, y0, x1, y1), fill=self.ink(mat))

    def oval(self, cx, cy, rx, ry, mat):
        self.d.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=self.ink(mat))

    def poly(self, pts, mat):
        self.d.polygon([tuple(p) for p in pts], fill=self.ink(mat))

    def write(self, s, x, y, mat, px=1, wobble=None):
        """Capitals, px cells a dot. wobble: a child's or a hurried hand."""
        for ch in s:
            rows = FONT[ch].split() if ch in FONT else ["000"] * 7
            dy = wobble.choice((-1, 0, 0, 1)) if wobble else 0
            for r, bits in enumerate(rows):
                for c, b in enumerate(bits):
                    if b == "1":
                        self.rect(x + c * px, y + dy + r * px, x + (c + 1) * px - 1, y + dy + (r + 1) * px - 1, mat)
            x += (len(rows[0]) + 1) * px
        return x

    def centre(self, s, y, mat, px=1, wobble=None):
        self.write(s, (self.w - width(s, px)) // 2, y, mat, px, wobble)

    def cells(self):
        a = np.array(self.im)
        out = np.zeros(a.shape, np.uint16)
        for i, mat in enumerate(self.mats):
            if mat:
                out[a == i] = V.M[mat]
        return out                       # [row from the top][column]


def width(s, px=1):
    return sum((len(FONT[c].split()[0]) if c in FONT else 3) + 1 for c in s) * px - px


def hang(m, page, x0, z1, j, tilt=0.0):
    """Press a page onto the south face: left edge x0, top edge z1, in voxel
    row j from the south. tilt drops its right end (cells per cell)."""
    c = page.cells()
    ix = int(round(x0 + m.sx / 2))
    for r in range(c.shape[0]):
        for k in range(c.shape[1]):
            z = int(round(z1 - 1 - r - k * tilt))
            if c[r, k] and 0 <= ix + k < m.sx and 0 <= z < m.sz:
                m.g[ix + k, j, z] = c[r, k]


def lay(m, page, cx, cy, z, ang=0.0):
    """Lay a page flat, face up, turned by ang degrees."""
    c = page.cells()
    u, v, zz = (np.broadcast_to(a, m.g.shape) for a in local(m, cx, cy, ang))
    k = np.floor(u + c.shape[1] / 2).astype(int)
    r = np.floor(c.shape[0] / 2 - v).astype(int)
    on = (k >= 0) & (k < c.shape[1]) & (r >= 0) & (r < c.shape[0]) & (zz >= z) & (zz < z + 1)
    got = np.zeros(m.g.shape, np.uint16)
    got[on] = c[r[on], k[on]]
    m.g[got > 0] = got[got > 0]


def sheet(page, name_back="ivory2", curl=2):
    """A sheet of paper standing up to be read, a corner curling forward."""
    m = model(page.w + 6, 14, page.h + 4)
    x, y, z = m._grid()
    hw = page.w / 2
    top = page.h + 1
    m.fill((np.abs(x) <= hw) & (z >= 1) & (z < top) & (y > 1) & (y < 3), name_back)
    hang(m, page, -hw, top, 7)
    corner = (x + z) > hw + top - 8
    m.fill(corner & (y > 0) & (y < 3), 0)
    m.fill(corner & ((x + z) < hw + top - 4) & (np.abs(x) <= hw) & (z < top) & (y > -curl - 1) & (y < -curl + 1), name_back)
    return m


def cyl(m, cx, cy, r, z0, z1, mat, hole=0.0):
    x, y, z = m._grid()
    q = np.hypot(x - cx, y - cy)
    m.fill((q <= r) & (q >= hole) & (z >= z0) & (z < z1), mat)


def rod(m, a, b, r, mat):
    x, y, z = m._grid()
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = b - a
    t = np.clip(((x - a[0]) * d[0] + (y - a[1]) * d[1] + (z - a[2]) * d[2]) / max(float(d @ d), 1e-9), 0, 1)
    m.fill((x - a[0] - t * d[0]) ** 2 + (y - a[1] - t * d[1]) ** 2 + (z - a[2] - t * d[2]) ** 2 <= r * r, mat)


def chair(m, cx, cy, ang, cloth="fabric_sage"):
    """A mess chair, its back towards +y before turning by ang."""
    u, v, z = local(m, cx, cy, ang)
    au = np.abs(u)
    m.fill((au <= 6) & (np.abs(v) <= 6) & (z >= 8) & (z < 10), "steel2")
    m.fill((au <= 5.4) & (np.abs(v) <= 5.4) & (z >= 10) & (z < 11), cloth)
    for s in (-1, 1):
        for t in (-1, 1):
            m.fill((np.abs(u - s * 5) < 0.9) & (np.abs(v - t * 5) < 0.9) & (z < 9), "gunmetal")
        m.fill((np.abs(u - s * 5) < 0.9) & (np.abs(v - 5.6) < 0.9) & (z < 21), "gunmetal")
    m.fill((au <= 6) & (np.abs(v - 5.6) < 1.2) & (z >= 15) & (z < 21), cloth)


def fallen_chair(m, cx, cy, ang, cloth="fabric_sage"):
    """The same chair on its back."""
    u, v, z = local(m, cx, cy, ang)
    au = np.abs(u)
    m.fill((au <= 6) & (z >= 1) & (z < 13) & (np.abs(v + 1) < 1), "steel2")
    m.fill((au <= 5.4) & (z >= 1.5) & (z < 12.5) & (v > 0) & (v < 1), cloth)
    for s in (-1, 1):
        for h in (1.5, 11.5):
            m.fill((np.abs(u - s * 5) < 0.9) & (np.abs(z - h) < 0.9) & (v < 0) & (v > -10), "gunmetal")
        m.fill((np.abs(u - s * 5) < 0.9) & (z < 1.8) & (v > 0) & (v < 12), "gunmetal")
    m.fill((au <= 6) & (z < 2) & (v > 5) & (v < 12), cloth)


def bowl(m, cx, cy, z0, r, full=True, k=1.0):
    """A tin bowl with stew in the bottom half."""
    x, y, z = m._grid()
    q = np.hypot(x - cx, y - cy)
    h = max(3.0, r * 0.8)
    wall = r * np.clip(0.55 + 0.45 * (z - z0) / h, 0, 1)
    m.fill((q <= wall) & (z >= z0) & (z < z0 + h), "white2")
    m.fill((q <= r - max(1.0, 0.18 * r)) & (z >= z0 + h * 0.6) & (z < z0 + h), 0)
    if full:
        m.fill((q <= r - max(1.0, 0.18 * r)) & (z >= z0 + h * 0.45) & (z < z0 + h * 0.62), "ochre2")
        rnd = random.Random(int(cx * 7 + cy * 3))
        for _ in range(int(3 * k)):
            a, e = rnd.random() * 6.28, rnd.random() * r * 0.55
            m.fill((np.hypot(x - cx - math.cos(a) * e, y - cy - math.sin(a) * e) < 0.8 + 0.09 * r) & (z >= z0 + h * 0.5) & (z < z0 + h * 0.72), rnd.choice(("rust", "ivory2", "olive")))


def cup(m, cx, cy, z0, r, h, mat, tea=False):
    cyl(m, cx, cy, r, z0, z0 + h, mat)
    cyl(m, cx, cy, r - max(0.8, r * 0.25), z0 + h - max(1, h * 0.35), z0 + h, 0)
    cyl(m, cx, cy, r - max(0.8, r * 0.25), z0 + h - max(1, h * 0.35) - 1, z0 + h - max(1, h * 0.35), "bark2" if tea else "ivory2")
    rod(m, (cx + r, cy, z0 + h * 0.3), (cx + r + max(0.8, r * 0.45), cy, z0 + h * 0.5), max(0.6, r * 0.16), mat)
    rod(m, (cx + r, cy, z0 + h * 0.75), (cx + r + max(0.8, r * 0.45), cy, z0 + h * 0.5), max(0.6, r * 0.16), mat)


def cake(m, cx, cy, z0, r, h):
    """Iced, with a ring of berries, one slice gone (towards the south)."""
    x, y, z = m._grid()
    dx, dy = x - cx, y - cy
    q = np.hypot(dx, dy)
    a = np.degrees(np.arctan2(dy, dx))
    left = ~((a > -110) & (a < -62))
    cyl(m, cx, cy, r * 1.35, z0, z0 + 1, "helix_white")
    m.fill(left & (q <= r) & (z >= z0 + 1) & (z < z0 + h), "ivory")
    m.fill(left & (q <= r - max(1, r * 0.12)) & (z >= z0 + 1) & (z < z0 + h - max(1, h * 0.15)), "wood_warm")
    m.fill(left & (q <= r - max(1, r * 0.12)) & (np.abs(z - z0 - h * 0.45) < max(0.6, h * 0.07)), "red")
    for k in range(9):
        b = math.radians(k * 40 + 20)
        if not (-110 < math.degrees(math.atan2(math.sin(b), math.cos(b))) < -62):
            px, py = cx + math.cos(b) * r * 0.76, cy + math.sin(b) * r * 0.76
            m.fill((np.hypot(x - px, y - py) < max(0.8, r * 0.13)) & (z >= z0 + h) & (z < z0 + h + max(1, r * 0.16)), "red")


def lamp():
    """A hand lamp still burning beside it all."""
    m = model(14, 14, 20)
    cyl(m, 0, 0, 5, 0, 3, "gunmetal")
    cyl(m, 0, 0, 3.4, 3, 11, "window")
    for a in range(4):
        b = math.radians(45 + a * 90)
        rod(m, (math.cos(b) * 4.2, math.sin(b) * 4.2, 3), (math.cos(b) * 4.2, math.sin(b) * 4.2, 11), 0.7, "steel2")
    cyl(m, 0, 0, 5, 11, 13, "gunmetal")
    cyl(m, 0, 0, 3, 13, 14, "steel2")
    rod(m, (-4, 0, 13), (0, 0, 18), 0.7, "steel")
    rod(m, (4, 0, 13), (0, 0, 18), 0.7, "steel")
    return m


# ================================================== 1: the fourth place


def late_table():
    m = model(104, 76, 28)
    # two pushed back, one over, and the fourth square to the table
    chair(m, -15, 26, 14)
    chair(m, 15, 29, -24)
    fallen_chair(m, -42, -8, 118)
    chair(m, 41, 0, -90, "fabric_rust")
    block(m, 0, 0, 66, 32, 14, 17, "wood_warm2", top="wood_warm")
    for s in (-1, 1):
        for t in (-1, 1):
            block(m, s * 29, t * 12, 3, 3, 0, 14, "gunmetal", soft=0)
    lay(m, Page(60, 10, "fabric_oat"), 0, 0, 17)
    for cx, cy, sp in ((-15, 9.5, 0.4), (13, 10, 2.6), (-26, -4, 1.2)):
        bowl(m, cx, cy, 17, 4.6)
        rod(m, (cx, cy, 20.5), (cx + math.cos(sp) * 6.5, cy + math.sin(sp) * 6.5, 21.5), 0.7, "steel")
    # hers: clean, the napkin folded, the spoon straight
    cyl(m, 25, 0, 5, 17, 18, "helix_white")
    block(m, 25, 0, 5, 4, 18, 19, "red2", soft=0)
    block(m, 25, 7, 6, 1.2, 17, 18, "steel", soft=0)
    cake(m, 2, -3, 17, 6.4, 6)
    block(m, 9, -10.5, 7, 4.4, 17, 18, "ivory", 14, soft=0)
    # a cup knocked over, long dry
    x, y, z = m._grid()
    m.fill((np.hypot((x + 10) / 1.7, y + 9) < 3.2) & (z >= 17) & (z < 18), "bark2")
    rod(m, (-15, -10, 19), (-11.5, -9, 19), 1.9, "teal2")
    cup(m, 17, -8, 17, 2, 4, "teal2", True)
    return m


def late_banner():
    s = "WELCOME HOME ILSE"
    step = 8
    w = len(s) * step
    m = model(w + 10, 6, 30)
    cols = ("ivory", "opt_yellow", "ivory", "teal")
    inks = ("war_red", "corv_navy", "teal2", "ivory")
    def sag(x):
        return 27.0 - 4.0 * (1 - (x / (w / 2 + 3)) ** 2)
    for i in range(-w // 2 - 3, w // 2 + 3):
        rod(m, (i, 1.5, sag(i)), (i + 1, 1.5, sag(i + 1)), 0.75, "ivory2")
    n = 0
    for i, ch in enumerate(s):
        x0 = -w / 2 + i * step
        if ch == " ":
            continue
        p = Page(7, 10, cols[n % 4])
        p.rect(0, 9, 1, 9, cols[n % 4])
        p.write(ch, (7 - width(ch)) // 2, 1, inks[n % 4])
        hang(m, p, x0, int(sag(x0 + 3)), 2, 0.0 if i != 14 else 0.2)     # one has come loose
        n += 1
    return m


def board_page(k):
    """The duty board at k cells a dot."""
    p = Page(62 * k, 40 * k, "helix_white")
    p.rect(0, 0, 62 * k, 8 * k, "corv_navy")
    p.write("ILSE", 3 * k, 1 * k, "ivory", k) if k > 1 else p.rect(3, 3, 20, 5, "ivory")
    for i, s in enumerate(("18:10", "19:00", "20:30")):
        y = (10 + i * 9) * k
        if k > 1:
            p.write(s, 4 * k, y, "corv_navy", k)
        else:
            p.write(s, 4, y, "corv_navy", 1)
        p.line([(2 * k, y + 5 * k), (32 * k, y + 2 * k)], "war_red", k)
    p.write("GO", 38 * k, 13 * k, "war_red", 2 * k)
    p.line([(36 * k, 31 * k), (59 * k, 29 * k)], "war_red", 1.5 * k)
    return p


def late_board():
    m = model(46, 6, 28)
    block(m, 0, 1, 44, 2, 4, 27, "steel2", soft=0)
    p = Page(40, 20, "helix_white")
    p.rect(0, 0, 40, 3, "corv_navy")
    for i in range(3):
        y = 5 + i * 5
        for k in range(4):
            p.rect(2 + k * 4 + (1 if k > 1 else 0), y, 4 + k * 4 + (1 if k > 1 else 0), y + 2, "corv_navy")
        p.line([(1, y + 2), (19, y)], "war_red")
    p.write("GO", 23, 8, "war_red", 1)
    p.line([(22, 17), (36, 16)], "war_red")
    hang(m, p, -20, 25, 2)
    block(m, 8, -1, 8, 1.4, 4, 5, "war_red", soft=0)
    return m


def close_board():
    p = board_page(2)
    m = model(134, 12, 92)
    block(m, 0, 2, 132, 4, 0, 90, "steel2")
    hang(m, p, -62, 85, 5)
    m.g[m.sx // 2 - 62:m.sx // 2 + 62, 5, 2:4] = V.M["gunmetal"]
    return m


def close_bowl():
    m = model(64, 50, 26)
    lay(m, Page(58, 44, "fabric_oat"), 0, 0, 0)
    bowl(m, -5, 2, 1, 17, True, 4)
    rod(m, (-2, 4, 9), (16, 17, 18), 1.5, "steel")
    m.ellipsoid((-6, 1, 8), (4, 3, 1.5), "steel")
    m.ellipsoid((20, -10, 3), (7, 5, 4), "wood_warm")
    m.ellipsoid((15.5, -12, 4), (3.5, 4, 3.5), "ivory")
    return m


def close_cake():
    m = model(76, 58, 24)
    cake(m, -9, 4, 0, 20, 17)
    p = Page(30, 20, "ivory")
    for i, w in enumerate((22, 24, 17, 23, 5)):
        p.line([(3, 3 + i * 3), (3 + w, 3 + i * 3)], "corv_navy")
    lay(m, p, 19, -16, 1, 11)
    lay(m, Page(30, 20, "ivory2"), 19, -16, 0, 11)
    return m


# ==================================================== 2: one bag each


def cat(p, x, y, s, mat="orange", face=True):
    """A child's cat, s cells to the unit, feet at y."""
    p.oval(x, y - 3.2 * s, 3.4 * s, 2.0 * s, mat)
    p.oval(x + 3.4 * s, y - 5.4 * s, 1.9 * s, 1.7 * s, mat)
    for e in (2.2, 4.0):
        p.poly([(x + e * s, y - 6.3 * s), (x + (e + 0.4) * s, y - 8.4 * s), (x + (e + 1.2) * s, y - 6.3 * s)], mat)
    for l in (-2.6, -1.0, 1.0, 2.6):
        p.line([(x + l * s, y - 2 * s), (x + l * s, y)], mat, 0.8 * s)
    p.line([(x - 3 * s, y - 3.6 * s), (x - 5 * s, y - 6 * s), (x - 4.2 * s, y - 8 * s)], mat, 0.8 * s)
    if face and s >= 2:
        for e in (2.7, 4.2):
            p.oval(x + e * s, y - 5.7 * s, 0.3 * s, 0.35 * s, "dark")
        p.line([(x + 2.9 * s, y - 4.7 * s), (x + 3.5 * s, y - 4.4 * s), (x + 4.1 * s, y - 4.7 * s)], "dark", 0.3 * s)


def person(p, x, y, h, mat, hair="bark2", s=1.0):
    """A child's person: a triangle or a block with a round head."""
    p.poly([(x, y - h * 0.72), (x - h * 0.2, y - h * 0.2), (x + h * 0.2, y - h * 0.2)], mat)
    for l in (-0.1, 0.1):
        p.line([(x + l * h, y - h * 0.22), (x + l * h, y)], "dark", 0.8 * s)
    p.oval(x, y - h * 0.84, h * 0.14, h * 0.15, "fabric_oat")
    p.line([(x - h * 0.13, y - h * 0.95), (x + h * 0.13, y - h * 0.95)], hair, 1.4 * s)


def picture(k, i=0):
    """The drawings, 24 x 17 units at k cells a unit."""
    p = Page(24 * k, 17 * k, "ivory")
    g = 15 * k
    if i == 0:                    # home: everyone and the cat, hand in hand
        p.line([(0, g + k * 0.6), (24 * k, g + k * 0.6)], "leaf3", 1.2 * k)
        p.oval(21 * k, 3 * k, 2 * k, 2 * k, "opt_yellow")
        for x, h, mat in ((3, 10, "blue"), (7.4, 9, "red"), (11.2, 6.5, "teal"), (14.2, 5, "opt_yellow2")):
            person(p, x * k, g, h * k, mat, s=k * 0.5)
        for a, b, z in ((3.8, 6.6, 4.6), (8.2, 10.6, 4), (11.8, 13.6, 3)):
            p.line([(a * k, g - z * k), (b * k, g - z * k)], "dark", 0.4 * k)
        cat(p, 18.4 * k, g, 0.62 * k)
    elif i == 1:                  # the ship that is coming
        p.poly([(3 * k, 11 * k), (15 * k, 7 * k), (21 * k, 11 * k), (15 * k, 14 * k)], "blue")
        p.oval(15 * k, 10.5 * k, 1.6 * k, 1.4 * k, "opt_yellow")
        p.poly([(3 * k, 9.5 * k), (0, 11 * k), (3 * k, 13 * k)], "red")
        cat(p, 9 * k, 7.4 * k, 0.6 * k)
        for x, y in ((3, 3), (20, 4), (13, 2)):
            p.oval(x * k, y * k, 0.4 * k, 0.4 * k, "dark")
    elif i == 2:                  # just the cat
        cat(p, 11 * k, g, 1.35 * k)
    else:                         # the cat in a helmet
        cat(p, 11 * k, g, 1.2 * k)
        p.d.ellipse((12 * k, 3.4 * k, 18.6 * k, 10.6 * k), outline=p.ink("blue2"), width=max(1, int(0.6 * k)))
        p.oval(3 * k, 4 * k, 2 * k, 2 * k, "ochre")
    return p


def biscuit_wall():
    """Drawings at a child's height, a height chart, and a door cut for a cat."""
    m = model(116, 8, 30)
    x, y, z = m._grid()
    block(m, 0, 2, 114, 2, 0, 27, "gunmetal", soft=0)
    for px in (-38, 0, 38):
        m.fill((np.abs(x - px) < 0.8) & (y < 1.2) & (y > 0) & (z < 27), "gunmetal2")
    m.fill((z >= 25) & (z < 27) & (y < 1.2) & (y > 0) & (np.abs(x) < 57), "steel2")
    for (i, px, top, t) in ((0, -54, 24, 0.04), (2, -28, 17, -0.05), (1, -26, 25, 0.0), (3, 2, 24, -0.04)):
        if i == 2:
            continue
        hang(m, picture(1, i), px, top, 3, t)
        for e in (1, 22):
            hang(m, Page(3, 2, "opt_yellow"), px + e - 1, top + 1 - e * t, 2)
    # heights, a line for every birthday
    for k, h in enumerate((9, 11, 14, 17)):
        hang(m, Page(6, 1, "ivory"), 30, h, 3)
        hang(m, Page(2, 1, ("red", "teal", "opt_yellow", "blue")[k]), 37, h, 3)
    # the door: cut with a torch, its edge burnt, a rag for a curtain
    hole = (np.abs(x - 47) < 6) & (z < 11)
    m.fill((np.abs(x - 47) < 7.6) & (z < 12.6) & (y < 1.2) & (y > 0), "rust2")
    m.fill(hole & (y < 2.5), 0)
    m.fill(hole & (y >= 2.5), "dark")
    m.fill((x > 41) & (x < 46) & (z > 3) & (z < 11) & (y > 0) & (y < 1.4), "fabric_rust")
    p = Page(11, 5)
    cat(p, 4, 4.5, 0.55, "orange", False)
    hang(m, p, 42, 19, 3)
    return m


def biscuit_bed():
    """A small cot, the blanket trodden into a round nest, a note pinned on."""
    m = model(46, 68, 24)
    x, y, z = m._grid()
    block(m, 0, 0, 40, 62, 3, 7, "steel2")
    for s in (-1, 1):
        for t in (-1, 1):
            block(m, s * 18, t * 29, 3, 3, 0, 4, "gunmetal", soft=0)
    block(m, 0, 30.5, 40, 2.4, 3, 19, "wood_warm2")
    block(m, 0, 0, 37, 58, 7, 11, "ivory2", soft=1.5)
    m.ellipsoid((0, 21, 11), (12, 6, 4), "ivory")
    # the blanket: a wavy top, then the hollow with its raised rim
    q = np.hypot(x + 3, (y + 5) * 1.05)
    top = 13 + 0.7 * np.sin(x * 0.5 + y * 0.2) + 0.7 * np.sin(y * 0.45) + 3.0 * np.exp(-((q - 12) / 2.6) ** 2) - 2.2 * (q < 10)
    over = (np.abs(x) < 20) & (y < 13) & (y > -30.5)
    m.fill(over & (z >= np.where(np.abs(x) > 18, 6, 10)) & (z < top), "teal2")
    m.fill(over & (z >= top - 1.1) & (z < top) & (np.floor((y + 40) / 5) % 3 == 0), "ivory2", only_solid=True)
    # orange hairs in the hollow
    rnd = random.Random(3)
    for _ in range(26):
        a, e = rnd.random() * 6.28, rnd.random() * 9
        cx, cy = -3 + math.cos(a) * e, -5 + math.sin(a) * e
        m.fill((np.abs(x - cx) < 1.1) & (np.abs(y - cy) < 0.6) & (z >= top - 1.1) & (z < top + 0.1), "orange", only_solid=True)
    p = Page(15, 11, "ivory")
    p.write("BE", 2, 2, "war_red")
    lay(m, p, 9, -21, 15, 8)
    lay(m, Page(15, 11, "ivory2"), 9, -21, 14, 8)
    # a ball under the end of it
    m.ellipsoid((14, -31, 3), (3, 3, 3), "red")
    return m


def tin(m, cx, cy, z0, r, h, band):
    cyl(m, cx, cy, r, z0, z0 + h, "steel")
    cyl(m, cx, cy, r + 0.1, z0 + h * 0.22, z0 + h * 0.8, band)
    cyl(m, cx, cy, r - max(0.9, 0.18 * r), z0 + h - max(1, h * 0.3), z0 + h, 0)
    cyl(m, cx, cy, r - max(0.9, 0.18 * r), z0 + h - max(1, h * 0.3) - 1, z0 + h - max(1, h * 0.3), "dark")


def sack(m, cx, cy, w, d, h, tear=True):
    """A paper sack of dry food, slumped, clawed open at the bottom."""
    x, y, z = m._grid()
    u, v = np.abs(x - cx), np.abs(y - cy)
    k = np.clip(z / h, 0, 1)
    slump = 1 - 0.18 * np.abs(k - 0.35) - 0.10 * np.sin(k * 9 + x * 0.3)
    m.fill((u < w / 2 * slump) & (v < d / 2 * slump) & (z < h * (0.92 + 0.08 * np.sin(x * 0.7))), "fabric_oat2")
    front = y < cy - d / 2 * slump + 1.2
    solid = m.g > 0
    m.fill(solid & front & (u < w * 0.44) & (k > 0.5) & (k < 0.85), "orange2")
    p = Page(int(w * 0.5), int(h * 0.26))
    cat(p, p.w * 0.4, p.h - 1, p.h / 9.0, "ivory", False)
    c = p.cells()
    for r in range(c.shape[0]):
        for q in range(c.shape[1]):
            if c[r, q]:
                i = int(cx - p.w / 2 + q + m.sx / 2)
                kz = int(h * 0.8) - r
                col = np.nonzero(m.g[i, :, kz])[0]
                if len(col):
                    m.g[i, col[0], kz] = c[r, q]
    if tear:
        jag = h * (0.26 + 0.09 * np.sin(x * 1.9) + 0.06 * np.sin(x * 0.8))
        m.fill((np.abs(x - cx - w * 0.06) < w * 0.33) & (z < jag) & (y < cy + d * 0.15), 0)
        m.fill((np.abs(x - cx - w * 0.06) < w * 0.33) & (z < 1) & (y < cy + d * 0.15) & (y > cy - d * 0.45), "bark2")


def biscuit_food():
    m = model(58, 34, 30)
    sack(m, -14, 5, 22, 14, 26)
    bands = ("red", "blue", "opt_yellow", "teal")
    n = 0
    for z0, row in ((0, ((4, 8), (12, 9), (20, 7), (8, 1), (17, 0))), (6, ((8, 8), (16, 8)))):
        for cx, cy in row:
            tin(m, cx, cy, z0, 3.6, 6, bands[n % 4])
            n += 1
    x, y, z = m._grid()
    rod(m, (24, -8, 3.5), (24, -3, 3.5), 3.4, "steel")
    cyl(m, -2, -9, 6, 0, 3, "blue")
    cyl(m, -2, -9, 4.8, 1, 3, 0)
    cyl(m, 13, -10, 6, 0, 3, "blue")
    cyl(m, 13, -10, 4.8, 1, 3, 0)
    cyl(m, 13, -10, 4.8, 1, 2, "ivory2")
    rnd = random.Random(5)
    for _ in range(14):
        px, py = rnd.uniform(-26, 4), rnd.uniform(-15, -4)
        m.fill((np.hypot(x - px, y - py) < 0.9) & (z < 1), "wood_warm2")
    return m


def close_picture():
    return sheet(picture(4, 0))


def close_sack():
    m = model(84, 44, 52)
    sack(m, -12, 6, 42, 24, 49)
    tin(m, 22, 8, 0, 8, 14, "red")
    tin(m, 32, -6, 0, 8, 14, "teal")
    cyl(m, 8, -13, 9, 0, 5, "blue")
    cyl(m, 8, -13, 7.4, 1, 5, 0)
    x, y, z = m._grid()
    rnd = random.Random(6)
    for _ in range(16):
        px, py = rnd.uniform(-36, 0), rnd.uniform(-20, -8)
        m.fill((np.hypot(x - px, y - py) < 1.3) & (z < 2), "wood_warm2")
    return m


def close_note():
    r = random.Random(8)
    p = Page(100, 78, "ivory")
    p.centre("BISCUIT", 5, "war_red", 2, r)
    p.centre("BE GOOD", 25, "blue", 1, r)
    p.centre("I WILL COME BACK", 37, "blue", 1, r)
    p.centre("WHEN I AM BIG", 49, "blue", 1, r)
    cat(p, 78, 76, 1.7)
    for i in range(3):
        p.write("X", 8 + i * 9, 65, "war_red", 1, r)
    return sheet(p)


# =================================================== 3: talking them in


def strokes(p, n, x, y, h, gap, mat, last=None):
    """A tally in fives."""
    k = 0
    while n > 0:
        c = min(5, n)
        for i in range(min(4, c)):
            p.line([(x + i * gap, y), (x + i * gap, y + h)], last if last and n <= 1 else mat, max(1, gap // 3))
        if c == 5:
            p.line([(x - gap, y + h * 0.8), (x + 4 * gap, y + h * 0.2)], mat, max(1, gap // 3))
        x += gap * 7
        n -= c
        k += 1
        if k % 5 == 0:
            x -= gap * 35
            y += h * 1.7
    return p


def radio(m, cx, cy, z0, k, lit=True):
    """The set: a slanted grey box, a lit dial, a speaker, knobs, a mast."""
    x, y, z = m._grid()
    w, d, h = 30 * k, 11 * k, 14 * k
    block(m, cx, cy, w, d, z0, z0 + h, "olive", top="olive2")
    f = cy - d / 2
    face = (y > f - 0.01) & (y < f + 1)
    m.fill(face & (np.abs(x - cx) < w * 0.46) & (z > z0 + h * 0.1) & (z < z0 + h * 0.9), "olive2")
    m.fill(face & (x > cx - w * 0.4) & (x < cx + w * 0.05) & (z > z0 + h * 0.52) & (z < z0 + h * 0.82), "lamp_amber" if lit else "dark")
    m.fill(face & (np.abs(x - cx + w * 0.12) < 0.35 * k + 0.2) & (z > z0 + h * 0.52) & (z < z0 + h * 0.82), "war_red")
    q = np.hypot(x - cx - w * 0.27, z - z0 - h * 0.5)
    m.fill(face & (q < h * 0.33), "gunmetal2")
    m.fill(face & (q < h * 0.28) & (np.floor(z / max(1, round(k))) % 2 == 0), "steel2")
    for i in range(4):
        kx = cx - w * 0.36 + i * w * 0.13
        m.fill((np.hypot(x - kx, z - z0 - h * 0.28) < 1.3 * k) & (y > f - 1.6 * k) & (y < f + 1), "steel" if i else "red")
    rod(m, (cx + w * 0.4, cy + d * 0.2, z0 + h), (cx + w * 0.48, cy + d * 0.3, z0 + h * 2.1), 0.55 * k, "steel")


def headset(m, cx, cy, z0, k):
    for s in (-1, 1):
        m.ellipsoid((cx + s * 4.4 * k, cy, z0 + 1.6 * k), (1.7 * k, 2.2 * k, 1.8 * k), "dark")
    last = None
    for i in range(13):
        a = math.pi * i / 12
        p = (cx + math.cos(a) * 4.6 * k, cy + math.sin(a) * 5.4 * k, z0 + 1.6 * k)
        if last:
            rod(m, last, p, 0.7 * k, "steel2")
        last = p


def signal_desk():
    m = model(76, 46, 34)
    chair(m, 12, -13, 154, "olive")
    block(m, 0, 10, 72, 22, 14, 17, "steel2", top="steel")
    for s in (-1, 1):
        block(m, s * 31, 10, 7, 20, 0, 14, "gunmetal")
    radio(m, -8, 13, 17, 1.0)
    headset(m, 14, 7, 17, 0.9)
    rod(m, (24, 14, 17), (24, 14, 23), 0.7, "steel")
    rod(m, (24, 14, 23), (20, 11, 25), 1.4, "dark")
    p = Page(13, 9, "ivory")
    for i in range(3):
        p.line([(2, 2 + i * 2), (10, 2 + i * 2)], "corv_navy")
    lay(m, p, 28, 5, 17, -9)
    lay(m, p, -28, 4, 17, 12)
    return m


def signal_wall():
    m = model(62, 5, 27)
    block(m, 0, 1, 60, 2, 6, 27, "steel2", soft=0)
    p = Page(58, 19, "gunmetal")
    x = 2
    for i in range(41):
        g, k = divmod(i, 5)
        gx, gy = 4 + (g % 5) * 11, 2 + (g // 5) * 9
        if k < 4:
            p.line([(gx + k * 2, gy), (gx + k * 2, gy + 5)], "ivory" if i < 40 else "lamp_white")
        else:
            p.line([(gx - 1, gy + 4), (gx + 7, gy + 1)], "ivory")
    hang(m, p, -29, 26, 1)
    return m


def bottle_end(m, cx, cz, r, y0, y1, mat):
    x, y, z = m._grid()
    q = np.hypot(x - cx, z - cz)
    m.fill((q <= r) & (y >= y0) & (y <= y1), mat)
    m.fill((q <= r) & (q > r - 1) & (y >= y0) & (y < y0 + 1), "steel2")
    m.fill((q <= 1.1) & (y >= y0 - 2) & (y < y0), "brass")


def signal_air():
    """Forty empties stacked like logs, and one full bottle by itself."""
    m = model(84, 32, 34)
    block(m, -11, 4, 58, 22, 0, 2, "gunmetal", soft=0)
    for s in (-1, 1):
        block(m, -11 + s * 28.5, 4, 2, 22, 0, 25, "gunmetal2", soft=0)
    for r in range(4):
        for c in range(10):
            bottle_end(m, -11 - 24.3 + c * 5.4, 4.8 + r * 5.4, 2.7, -4, 14, "white2" if (r * 3 + c) % 4 else "steel")
    x, y, z = m._grid()
    q = np.hypot(x - 31, y - 1)
    m.fill((q <= 5) & (z < 21), "blue")
    m.fill((np.sqrt(q ** 2 + np.maximum(z - 21, 0) ** 2) <= 5) & (z >= 21), "blue")
    m.fill((q <= 5) & (q > 4) & (z >= 14) & (z < 17), "ivory")
    cyl(m, 31, 1, 1.4, 25, 29, "brass")
    cyl(m, 31, 1, 2.6, 28, 30, "red")
    p = Page(6, 8, "opt_yellow")
    p.line([(1, 2), (4, 2)], "dark")
    p.line([(1, 4), (4, 4)], "dark")
    block(m, 33, -5.5, 6, 1, 14, 22, "opt_yellow", soft=0)
    rod(m, (31, -1, 27), (33, -5.5, 22), 0.6, "ivory2")
    return m


def signal_cups():
    """Twenty cups on a crate lid, and the kettle."""
    m = model(60, 38, 26)
    crate(m, 0, 0, 52, 32, 0, 13, "olive", "olive2", 0, "case")
    mats = ("white2", "teal2", "ochre", "red2", "blue2", "ivory2")
    rnd = random.Random(12)
    for i in range(20):
        cup(m, -20 + (i % 5) * 7.4 + rnd.uniform(-0.6, 0.6), 10.5 - (i // 5) * 7 + rnd.uniform(-0.5, 0.5), 13, 2.3, 4.6, mats[rnd.randrange(6)], i % 3 != 0)
    m.ellipsoid((19, 3, 17), (6, 6, 5), "steel")
    cyl(m, 19, 3, 5, 13, 15, "steel2")
    cyl(m, 19, 3, 1.4, 21, 23, "dark")
    rod(m, (23, -1, 17), (27, -5, 21), 1.1, "steel")
    return m


def close_tally():
    m = model(120, 10, 62)
    block(m, 0, 2, 118, 4, 0, 60, "gunmetal")
    p = Page(112, 54, "gunmetal")
    p.rect(0, 0, 112, 54, "gunmetal")
    for i in range(41):
        g, k = divmod(i, 5)
        gx, gy = 6 + (g % 5) * 21, 5 + (g // 5) * 25
        if k < 4:
            p.line([(gx + k * 4, gy), (gx + k * 4 + (i % 2), gy + 17)], "ivory" if i < 40 else "lamp_white", 2)
        else:
            p.line([(gx - 3, gy + 14), (gx + 15, gy + 3)], "ivory", 2)
    hang(m, p, -56, 57, 5)
    return m


def close_radio():
    m = model(92, 52, 66)
    radio(m, -4, 8, 0, 2.3)
    headset(m, 8, -15, 0, 2.0)
    return m


def close_bottle():
    m = model(54, 40, 64)
    x, y, z = m._grid()
    q = np.hypot(x + 6, y - 4)
    m.fill((q <= 13) & (z < 42), "blue")
    m.fill((np.sqrt(q ** 2 + np.maximum(z - 42, 0) ** 2) <= 13) & (z >= 42), "blue")
    m.fill((q <= 13.6) & (z >= 26) & (z < 31), "ivory")
    cyl(m, -6, 4, 3, 53, 59, "brass")
    cyl(m, -6, 4, 6, 58, 61, "red")
    block(m, 11, -13, 25, 2, 13, 36, "opt_yellow", soft=0)
    p = Page(23, 20)
    for i, w in enumerate((15, 18, 13, 16)):
        p.line([(3, 4 + i * 4), (3 + w, 4 + i * 4)], "dark", 1)
    hang(m, p, 0, 34, 6)
    rod(m, (-6, 1, 56), (9, -13, 36), 0.8, "ivory2")
    return m


def close_cups():
    m = model(92, 74, 24)
    block(m, 0, 0, 88, 68, 0, 4, "olive", top="olive2")
    mats = ("white2", "teal2", "ochre", "red2", "blue2", "ivory2")
    rnd = random.Random(12)
    for i in range(20):
        cup(m, -36 + (i % 5) * 17 + rnd.uniform(-1, 1), 25 - (i // 5) * 16.5 + rnd.uniform(-1, 1), 4, 5.6, 11, mats[rnd.randrange(6)], i % 3 != 0)
    return m


# ======================================================= 4: your move


def shell(m, cx, cy, z0, r, h, mat):
    cyl(m, cx, cy, r, z0, z0 + h * 0.72, mat)
    cyl(m, cx, cy, r * 0.62, z0 + h * 0.72, z0 + h, mat)


def board(m, cx, cy, z0, s, tall):
    """Six by six, scratched into the lid; brass at the south, steel north."""
    x, y, z = m._grid()
    i, j = np.floor((x - cx) / s + 3), np.floor((y - cy) / s + 3)
    on = (i >= 0) & (i < 6) & (j >= 0) & (j < 6) & (z >= z0 - 1) & (z < z0)
    m.fill(on & ((i + j) % 2 == 0), "ivory2")
    m.fill(on & ((i + j) % 2 == 1), "olive2")
    for a, b, mat in ((0, 0, "brass"), (2, 0, "brass"), (4, 0, "brass"), (1, 1, "brass"), (3, 2, "brass"), (5, 1, "brass"),
                      (1, 5, "radiator"), (3, 5, "radiator"), (5, 5, "radiator"), (2, 4, "radiator"), (4, 3, "radiator")):
        shell(m, cx + (a - 2.5) * s, cy + (b - 2.5) * s, z0, max(1.2, s * 0.32), tall, mat)


def truce_crate():
    m = model(96, 44, 26)
    crate(m, 0, 0, 38, 32, 0, 14, "olive", "olive2", 0, "case")
    board(m, 0, 0, 15, 4.6, 5)
    # what was taken stands beside the board, on the side that took it
    for i in range(3):
        shell(m, -17 + i * 0.4, 10 - i * 4, 14, 1.3, 5, "radiator")
    for i in range(2):
        shell(m, 17, -2 - i * 4, 14, 1.3, 5, "brass")
    crate(m, -36, 1, 17, 17, 0, 11, "wood_warm2", "bark2", 11, "slat")
    block(m, -36, 1, 14, 13, 10, 12, "steel2", 11, soft=1)           # a folded grey blanket
    crate(m, 36, -1, 17, 17, 0, 11, "wood_warm2", "bark2", -8, "slat")
    block(m, 36, -1, 14, 13, 10, 12, "banner", -8, soft=1)
    cup(m, -13, -11, 14, 2.2, 4.5, "white2", True)
    cup(m, 14, 10, 14, 2.2, 4.5, "white2", True)
    return m


def helmet(m, cx, cy, z0, r, mat, band):
    x, y, z = m._grid()
    e = ((x - cx) / r) ** 2 + ((y - cy) / (r * 1.08)) ** 2 + ((z - z0) / (r * 1.12)) ** 2
    m.fill((e <= 1) & (z >= z0), mat)
    m.fill((((x - cx) / (r * 1.1)) ** 2 + ((y - cy) / (r * 1.24)) ** 2 <= 1) & (z >= z0 - max(1, r * 0.1)) & (z < z0 + max(1, r * 0.12)), mat)
    m.fill((e <= 1.0) & (z >= z0 + r * 0.14) & (z < z0 + r * 0.34) & (e > 0.72), band)


def truce_helmets():
    """Both on the one nail, by their straps."""
    m = model(42, 16, 28)
    block(m, 0, 6, 38, 2, 17, 21, "bark2", soft=0)
    rod(m, (0, 6, 20), (0, 1, 21), 0.9, "steel")
    helmet(m, -8, 1, 7, 7, "steel2", "gunmetal2")
    helmet(m, 8, 0, 5, 7, "banner", "olive2")
    rod(m, (-8, 0, 13), (0, 1, 21), 0.7, "bark")
    rod(m, (8, 0, 11), (0, 1, 21), 0.7, "bark")
    return m


def score_page(k, wall="ter_conc2"):
    p = Page(56 * k, 20 * k, wall)
    p.oval(4 * k, 5 * k, 2.4 * k, 2.4 * k, "radiator")
    p.oval(4 * k, 14 * k, 2.4 * k, 2.4 * k, "banner")
    for row, n in enumerate((31, 29)):
        for i in range(n):
            g, q = divmod(i, 5)
            gx, gy = (9 + g * 6.8) * k, (3 + row * 9) * k
            if q < 4:
                p.line([(gx + q * 1.3 * k, gy), (gx + q * 1.3 * k, gy + 4.5 * k)], "ivory", 0.5 * k)
            else:
                p.line([(gx - 0.8 * k, gy + 3.6 * k), (gx + 4.8 * k, gy + 1 * k)], "ivory", 0.5 * k)
    return p


def truce_score():
    m = model(62, 5, 28)
    block(m, 0, 1, 60, 2, 5, 28, "ter_conc2", soft=0)
    hang(m, score_page(1), -28, 27, 1)
    return m


def close_board_game():
    m = model(76, 66, 26)
    block(m, 0, 0, 74, 62, 0, 5, "olive", top="olive2")
    board(m, 0, 0, 5, 9, 13)
    for i in range(3):
        shell(m, -32, 18 - i * 9, 5, 2.8, 13, "radiator")
    for i in range(2):
        shell(m, 32, -6 - i * 9, 5, 2.8, 13, "brass")
    return m


def close_helmets():
    m = model(84, 46, 52)
    helmet(m, -20, 2, 6, 17, "steel2", "gunmetal2")
    helmet(m, 20, -2, 6, 17, "banner", "olive2")
    x, y, z = m._grid()
    m.fill((np.hypot(x - 24, z - 14) < 2.4) & (y < -14) & (m.g > 0), "dark")     # one of them has been hit before
    return m


def close_score():
    p = Page(132, 92, "gunmetal2")
    s = score_page(2, "gunmetal2")
    p.mats = s.mats
    p.im.paste(s.im, (10, 2))
    r = random.Random(4)
    p.ink("ivory")
    p.write("YOUR MOVE.", 6, 44, "white", 1, r)
    p.write("NOT THURSDAY.", 6, 55, "white", 1, r)
    p.write("WE'RE SHELLING.", 6, 66, "white", 1, r)
    p.write("FRIDAY THEN.", 56, 80, "opt_yellow", 1, r)
    m = model(138, 10, 98)
    block(m, 0, 2, 136, 4, 0, 96, "ter_conc2")
    hang(m, p, -66, 94, 5)
    return m


MODELS = {
    "vx_tl_lamp": lamp,
    "vx_tl_late_table": late_table, "vx_tl_late_banner": late_banner, "vx_tl_late_board": late_board,
    "vx_tc_late_bowl": close_bowl, "vx_tc_late_board": close_board, "vx_tc_late_cake": close_cake,
    "vx_tl_biscuit_wall": biscuit_wall, "vx_tl_biscuit_bed": biscuit_bed, "vx_tl_biscuit_food": biscuit_food,
    "vx_tc_biscuit_picture": close_picture, "vx_tc_biscuit_sack": close_sack, "vx_tc_biscuit_note": close_note,
    "vx_tl_signal_desk": signal_desk, "vx_tl_signal_wall": signal_wall, "vx_tl_signal_air": signal_air, "vx_tl_signal_cups": signal_cups,
    "vx_tc_signal_tally": close_tally, "vx_tc_signal_radio": close_radio, "vx_tc_signal_bottle": close_bottle, "vx_tc_signal_cups": close_cups,
    "vx_tl_truce_crate": truce_crate, "vx_tl_truce_helmets": truce_helmets, "vx_tl_truce_score": truce_score,
    "vx_tc_truce_board": close_board_game, "vx_tc_truce_helmets": close_helmets, "vx_tc_truce_score": close_score,
}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    pick = [a for a in args if not a.startswith("--")]
    for n, make in MODELS.items():
        if pick and not any(p in n for p in pick):
            continue
        m = make()
        top = int(m.heights().max()) + 1
        if top < m.sz:                                     # one empty layer over the roof, no more
            g = m.g[:, :, :top + 1]
            m.g, m.sz = g, g.shape[2]
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
