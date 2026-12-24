#!/usr/bin/env python3
"""Painted graffiti: sprayed pictures with thin, runny writing round them, some
for the fun of it, some political. Hung on walls (or laid on the ground) by
godot/src/art/banners.gd like the posters, but with no sheet: the wall shows
round the paint.

    python3 tools/graffiti.py [name ...]       # graf_any_3, or a piece: koi

Writes godot/assets/posters/graf_<who>_<n>.webp; who sprays it: any, concord
(against the Concord, in its own streets), rust (Clan country), outlaw. The
wall and the cans are in spray.py, letters and shading in letters.py. A new
piece is a function here and a place in PIECES. Needs pillow, numpy and scipy.
font(), flat(), noise(), drips() and CAN serve tools/murals.py too.
"""

import math
import multiprocessing
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import letters as L  # noqa: E402
import spray as S  # noqa: E402

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "godot", "assets", "posters")
FONTS = os.path.join(ROOT, "tools", "fonts")
SIZE = 640  # the longer side of a finished one
CAN = {
    "pink": (255, 60, 170),
    "cyan": (40, 230, 255),
    "lime": (150, 255, 70),
    "yellow": (255, 224, 60),
    "orange": (255, 130, 40),
    "red": (255, 44, 60),
    "violet": (160, 80, 255),
    "white": (246, 246, 250),
    "navy": (24, 22, 66),
    "black": (14, 12, 20),
    "teal": (20, 170, 170),
    "cream": (255, 236, 200),
    "blue": (50, 110, 255),
    "plum": (92, 20, 96),
}


def font(name, size):
    return ImageFont.truetype(os.path.join(FONTS, name + ".woff"), size)


def noise(w, h, cell, sd):
    rng = np.random.default_rng(sd)
    n = Image.fromarray((rng.random((h // cell + 2, w // cell + 2)) * 255).astype(np.uint8), "L")
    return np.asarray(n.resize((w, h), Image.BICUBIC)).astype(np.float32) / 255


def flat(mask, col):
    lay = Image.new("RGBA", mask.size, col + (0,))
    lay.putalpha(mask)
    return lay


def drips(mask, n, sd, long=90):
    """Runs of paint from the lower edges of a shape."""
    rng = np.random.default_rng(sd)
    a = np.asarray(mask)
    dr = ImageDraw.Draw(mask)
    xs = np.nonzero(a.max(0) > 128)[0]
    xs = xs[: int(len(xs) * 0.94)]
    for x in rng.choice(xs, min(n, len(xs)), replace=False):
        y = int(np.nonzero(a[:, x] > 128)[0].max())
        z = y + int(rng.uniform(0.25, 1) * long)
        w = int(rng.integers(2, 5))
        dr.line([x, y - 6, x, z], fill=255, width=w * 2)
        dr.ellipse([x - w - 1, z - w, x + w + 1, z + w + 2], fill=255)
    return mask


# ------------------------------------------- street pieces (spray.py, letters.py)

CAST = os.path.join(ROOT, "art", "brand", "graffiti", "")  # portraits four times the size: godot/tools/cast_portraits.gd, BIG=4 OUT=art/brand/graffiti
CUT_LAMP = [(0, 0), (222, 0), (235, 88), (205, 120), (190, 165), (185, 470), (100, 540), (100, 768), (0, 768)]
T = L.tag


def koi():
    """Two koi going round each other."""
    w = S.Wall(1500, 900, 8)
    T(w, "OMEN", 60, 290, 210, "violet", k=0.75)
    T(w, "RATS", 1090, 870, 130, "steel", k=0.8)
    X, Y = 750, 450
    for i, (r, c) in enumerate(((395, "teal"), (330, "blue"), (265, "cyan"))):
        for a in (0.3 + i * 0.5, 3.4 + i * 0.5):
            t = np.linspace(a, a + 2.1, 40)
            L.can_line(w, [np.stack([X + np.cos(t) * r * 1.35, Y + np.sin(t) * r * 0.92 + 12 * np.sin(t * 9)], 1)], c, 9, drip=1)
    for s, cols in ((1, ("cream", "red", "red")), (-1, ("cream", "white", "orange"))):
        at = lambda a, b: (X + s * (a - 40), Y + s * (b * 0.74 - 135))
        q = lambda pts: w.poly(S.curve([at(a, b) for a, b in pts]))
        tail = q([(150, 205), (215, 235), (330, 330), (290, 235), (400, 200), (270, 180), (180, 150)])
        fins = [q([(-150, -150), (-215, -290), (-90, -255), (-60, -190)]), q([(-120, -30), (-150, 70), (-60, 45), (-40, -15)]), q([(60, -90), (130, -200), (150, -90), (120, -30)])]
        body = q([(-385, -70), (-345, -145), (-240, -180), (-90, -190), (40, -120), (130, 10), (195, 205), (160, 195), (50, 90), (-70, 5), (-210, -20), (-330, -25)])
        for i, f in enumerate([tail] + fins):
            L.paint(w, f, (cols[1], cols[2]), sd=i, r=7)
        D = L.paint(w, body, cols[0], sd=6, r=9, shine=None)
        spots = (S.cloudy(w.w, w.h, 100, 50 + s) > 0.56) * body
        w.put(L.rough(w, spots * (D > 8), 2, 9), cols[2], 0.95)
        ys = np.sin((w.xx * 0.7 + w.yy * 0.7) / 11) * np.sin((w.xx * 0.7 - w.yy * 0.7) / 11)
        w.put((np.abs(ys) < 0.1) * S.step(D, 14, 26) * (S.cloudy(w.w, w.h, 80, 61) > 0.45), "black", 0.35)
        L.sketch(w, D, 6, 6)
        ex, ey = at(-325, -95)
        w.put(w.disc(ex, ey, 15), "black")
        w.put(w.disc(ex - 4, ey - 5, 5), "white")
        L.can_line(w, [L.through([at(a, b) for a, b in p]) for p in ([(-375, -60), (-430, -40), (-450, 5)], [(-380, -95), (-440, -110), (-480, -80)])], "black", 5, speckle=0.3)
    T(w, "KESH", 1180, 200, 110, "white", marker=True, extra="halo")
    return w.done()


def bloom():
    """A helmet somebody left, full of flowers."""
    w = S.Wall(1200, 1200, 15)
    T(w, "VOX", 40, 470, 240, "teal", k=0.75)
    T(w, "MOTH", 720, 1060, 160, "violet", k=0.8)
    L.buff(w, 980, 350, 330, 240, (100, 92, 104))
    X, Y, rng = 600, 720, np.random.default_rng(4)
    flowers = [(-250, -330, 86, "pink"), (-120, -470, 98, "yellow"), (60, -400, 110, "red"), (230, -480, 84, "pink"), (290, -300, 90, "red"), (-20, -560, 66, "yellow")]
    L.can_line(w, [L.through([(X + a * 0.3, Y - 170), (X + a * 0.75, Y - 260 + b * 0.1), (X + a, Y + b)]) for a, b, r, c in flowers], "green", 11, speckle=0.4)
    for a, b in ((-300, -190), (320, -170), (-60, -270), (170, -260)):
        leaf = w.poly(S.curve([(X + a * 0.5, Y - 170), (X + a * 0.9 - 30, Y + b - 40), (X + a * 1.15, Y + b - 60), (X + a, Y + b + 20)]))
        L.paint(w, leaf, ("lime", "green"), r=6, sd=abs(a) % 7)
    for i, (a, b, r, c) in enumerate(flowers):
        x, y, t0 = X + a, Y + b, rng.uniform(0, 6)
        for j in range(6):
            t = t0 + j * math.pi / 3
            pet = w.poly(
                S.curve(
                    [
                        (x, y),
                        (x + math.cos(t - 0.5) * r * 0.75, y + math.sin(t - 0.5) * r * 0.75),
                        (x + math.cos(t) * r * 1.12, y + math.sin(t) * r * 1.12),
                        (x + math.cos(t + 0.5) * r * 0.75, y + math.sin(t + 0.5) * r * 0.75),
                    ]
                )
            )
            L.paint(w, pet, c, r=5, sd=j, shine="white" if j < 3 else None, edge=2)
        L.paint(w, w.disc(x, y, r * 0.3), "yellow" if c != "yellow" else "rust", r=5, shine=None)
    neck = w.poly(S.curve([(X - 215, Y + 190), (X + 215, Y + 190), (X + 265, Y + 300), (X, Y + 330), (X - 265, Y + 300)]))
    L.paint(w, neck, ("steel", "navy"), r=10, sd=2)
    dome = w.poly(S.curve([(X - 290, Y + 40), (X - 235, Y - 150), (X, Y - 215), (X + 235, Y - 150), (X + 290, Y + 40), (X + 215, Y + 210), (X, Y + 245), (X - 215, Y + 210)]))
    L.paint(w, dome, ("white", "cream", "steel"), r=11, sd=3)
    vis = w.poly(S.curve([(X - 215, Y + 30), (X - 165, Y - 90), (X, Y - 125), (X + 165, Y - 90), (X + 215, Y + 30), (X + 140, Y + 140), (X, Y + 165), (X - 140, Y + 140)]))
    D = L.paint(w, vis, ("night", "violet", "pink"), r=9, sd=4, patch=0.9)
    pts = [(X + rng.uniform(-190, 190), Y + rng.uniform(-100, 140), rng.uniform(1.5, 5)) for _ in range(60)]
    w.put(w.draw(lambda d: [d.dot(*p) for p in pts]) * (D > 14), "white", 0.95)
    L.can_line(w, [L.through([(X - 150, Y + 5), (X - 125, Y - 50), (X - 70, Y - 82)])], "white", 12, speckle=0.2)
    w.runs(dome, "steel", 6, 160, (4, 8))
    T(w, "STILL HERE", 290, 1160, 120, "white", r=8, to=930, gap=0.06, climb=0.02)
    return w.done()


def moth():
    """A moth, the same card turned over for its other wing."""
    w = S.Wall(1500, 1000, 27)
    T(w, "KESH", 50, 330, 210, "steel", k=0.7)
    T(w, "NOVA", 1060, 930, 160, "red", k=0.75)
    X, Y = 750, 470
    both = lambda pts: np.maximum(w.poly(S.curve([(X + a, Y + b) for a, b in pts])), w.poly(S.curve([(X - a, Y + b) for a, b in pts])))
    disc = lambda a, b, r: np.maximum(w.disc(X + a, Y + b, r), w.disc(X - a, Y + b, r))
    L.can_line(w, [np.array([(X + math.cos(t) * 400, Y + math.sin(t) * 400) for t in np.linspace(0.2, 6.1, 90)])], "yellow", 9, drip=8, long=230)
    low = both([(25, 60), (190, 55), (330, 130), (345, 270), (250, 370), (190, 300), (120, 330), (50, 220)])
    L.paint(w, low, ("orange", "pink", "plum"), r=10, sd=1)
    top = both([(20, 40), (70, -90), (260, -250), (520, -320), (575, -250), (520, -90), (420, 50), (240, 110), (90, 90)])
    D = L.paint(w, top, ("cyan", "blue", "violet"), r=11, sd=2, way=(0, 1))
    w.put(L.ring(w, D, 50, 4, 5), "white", 0.8)
    for a, b, r in ((340, -120, 78), (215, 195, 54)):
        for k, c in ((1, "black"), (0.82, "yellow"), (0.58, "red"), (0.32, "black")):
            w.put(L.rough(w, disc(a, b, r * k), 1.8, int(k * 9)), c, 0.97)
        w.put(disc(a - 12, b - 14, r * 0.13), "white")
    veins = [L.through([(X + s * 60, Y + 20), (X + s * a * 0.6, Y + b * 0.4), (X + s * a, Y + b)]) for s in (1, -1) for a, b in ((470, -270), (510, -160), (400, 0))]
    L.can_line(w, veins, "navy", 5, speckle=0.2, k=0.8)
    body = w.poly(S.curve([(X - 40, Y - 60), (X, Y - 95), (X + 40, Y - 60), (X + 42, Y + 90), (X + 22, Y + 250), (X, Y + 300), (X - 22, Y + 250), (X - 42, Y + 90)]))
    L.paint(w, body, ("cream", "gold", "rust"), r=9, sd=3)
    L.can_line(w, [np.array([(X - 34, Y + y), (X, Y + y + 12), (X + 34, Y + y)]) for y in (20, 70, 120, 170, 215)], "black", 6, speckle=0.2)
    L.can_line(w, [L.through([(X + s * 14, Y - 85), (X + s * 60, Y - 190), (X + s * 150, Y - 245)]) for s in (1, -1)], "black", 7, speckle=0.4)
    w.runs(low, "plum", 7, 170, (4, 9))
    T(w, "RATS", 80, 930, 120, "lime", marker=True, extra="crown")
    return w.done()


def eye():
    """An eye with a world in it: long and low."""
    w = S.Wall(2000, 640, 33)
    T(w, "OMEN", 50, 300, 230, "teal", k=0.75)
    T(w, "VOX", 1610, 330, 230, "violet", k=0.75)
    L.buff(w, 1690, 480, 420, 200, (96, 92, 108))
    X, Y = 1000, 320
    ball = w.poly(S.curve([(X - 560, Y + 20), (X - 340, Y - 150), (X, Y - 225), (X + 340, Y - 150), (X + 560, Y + 20), (X + 320, Y + 165), (X, Y + 205), (X - 320, Y + 165)]))
    L.paint(w, ball, ("cream", "white", "peach"), r=13, sd=1, shine=None)
    D = L.signed(ball)
    L.can_line(w, [L.through([(X + s * 470, Y + 10 + b), (X + s * 370, Y + b * 2), (X + s * 270, Y + b * 1.4 + 12)]) for s in (1, -1) for b in (-26, 4, 34)], "red", 4, speckle=0.2)
    ir = w.disc(X, Y - 10, 178) * (D > 6)
    L.paint(w, ir, ("cyan", "blue", "navy"), r=10, sd=2, patch=1.0)
    w.put(L.rough(w, ir * (S.cloudy(w.w, w.h, 100, 71) > 0.56) * (np.hypot(w.xx - X, w.yy - Y + 10) < 160), 2, 5), "lime", 0.95)
    w.put(L.rough(w, w.disc(X, Y - 10, 68), 2, 6), "black")
    w.put(w.disc(X + 58, Y - 72, 26), "white")
    L.can_line(w, [np.array([(X + math.cos(t) * 275 * 1.0, Y - 10 + math.sin(t) * 60 - math.cos(t) * 55) for t in np.linspace(0.35, 2.9, 40)])], "yellow", 13, drip=2)
    lid = [L.through([(X - 590, Y - 20), (X - 340, Y - 205), (X, Y - 282), (X + 340, Y - 205), (X + 590, Y - 20)], 14)]
    L.can_line(w, lid, "pink", 17, drip=4)
    L.can_line(w, [L.through([(X + a, Y - 236 + abs(a) ** 1.9 / 1300), (X + a * 1.13, Y - 300 + abs(a) ** 1.85 / 1200)]) for a in range(-420, 421, 105)], "black", 11, speckle=0.3)
    w.runs(ball * (w.yy > Y), "cyan", 9, 210, (5, 11))
    T(w, "LOOK UP", 230, 610, 120, "white", r=8, gap=0.05, wide=0.6, climb=0.03)
    T(w, "PIP", 1380, 610, 110, "lime", marker=True, extra="crown")
    return w.done(size=1024)


def tolls():
    """A toll barrier that is not there any more."""
    w = S.Wall(2000, 760, 31)
    T(w, "VOX", 1560, 330, 220, "violet", k=0.75)
    L.buff(w, 1080, 270, 560, 240, (100, 92, 104))
    T(w, "KESH", 560, 300, 200, "steel", k=0.7)

    def boom(x, y, long, ang, sd):
        c, s = math.cos(ang), math.sin(ang)
        q = lambda u, v: (x + u * c - v * s, y + u * s + v * c)
        full = w.poly([q(0, -40), q(long, -40), q(long + 38, -14), q(long - 8, 4), q(long + 26, 40), q(0, 40)])
        L.paint(w, full, ("white", "cream"), r=9, sd=sd, shine=None)
        st = w.draw(lambda d: [d.poly([q(k * 124 + 20, -40), q(k * 124 + 84, -40), q(k * 124 + 48, 40), q(k * 124 - 16, 40)]) for k in range(int(long / 124) + 1)])
        w.put(L.rough(w, st * full, 1.8, sd), "red", 0.95)
        L.sketch(w, L.signed(full), 6, sd)

    boom(330, 520, 520, -0.50, 1)
    boom(1330, 560, 420, math.pi + 0.72, 3)
    post = w.poly([(205, 420), (375, 420), (390, 720), (190, 720)])
    L.paint(w, post, ("yellow", "gold", "rust"), r=11, sd=5)
    lamp = w.poly(S.curve([(235, 415), (240, 330), (290, 300), (340, 330), (345, 415)]))
    L.paint(w, lamp, ("red", "blood"), r=10, sd=6)
    L.can_line(w, [np.array([(290 + math.cos(a) * 130, 350 + math.sin(a) * 130), (290 + math.cos(a) * 185, 350 + math.sin(a) * 185)]) for a in (-2.7, -2.1, -1.57, -1.0, -0.45)], "red", 10)
    star = [(955 + math.cos(i * math.pi / 8) * (150 if i % 2 else 66), 215 + math.sin(i * math.pi / 8) * (130 if i % 2 else 58)) for i in range(16)]
    L.paint(w, w.poly(star), ("yellow", "orange"), r=9, sd=7)
    for i, (x, y, r) in enumerate(((760, 520, 40), (900, 440, 32), (1010, 545, 44), (1130, 470, 30), (850, 640, 30))):
        L.paint(w, w.disc(x, y, r), ("yellow", "gold"), r=7, sd=i, shine=None)
        L.can_line(w, [np.array([(x - 2, y - r * 0.45), (x + 2, y + r * 0.45)])], "black", 5, speckle=0.1)
    T(w, "NO TOLLS", 1180, 700, 190, "cyan", r=12, to=1890, gap=0.08, drip=12, slant=0.12, climb=0.03)
    T(w, "RATS", 470, 740, 110, "lime", marker=True)
    return w.done(size=1024)


def soil():
    """A fist with a seedling in it."""
    w = S.Wall(1300, 1250, 22)
    T(w, "KESH", 50, 330, 200, "violet", k=0.75)
    T(w, "MOTH", 850, 760, 170, "teal", k=0.75)
    L.buff(w, 1010, 380, 360, 260, (100, 92, 104))
    X, Y = 620, 640
    arm = w.poly(S.curve([(X - 130, Y + 130), (X + 135, Y + 130), (X + 160, Y + 400), (X - 150, Y + 400)]))
    L.paint(w, arm, ("orange", "red", "blood"), r=12, sd=1)
    L.can_line(w, [L.through([(X, Y - 130), (X - 15, Y - 260), (X + 10, Y - 400)])], "black", 24, speckle=0.2)
    L.can_line(w, [L.through([(X, Y - 130), (X - 15, Y - 260), (X + 10, Y - 400)])], "green", 15, speckle=0.2)
    for i, (s, dy, k) in enumerate(((1, -270, 1.0), (-1, -320, 1.1), (1, -400, 0.8), (-1, -420, 0.66))):
        lf = w.poly(S.curve([(X, Y + dy), (X + s * 90 * k, Y + dy - 110 * k), (X + s * 235 * k, Y + dy - 125 * k), (X + s * 200 * k, Y + dy - 15 * k), (X + s * 90 * k, Y + dy + 25 * k)]))
        L.paint(w, lf, ("lime", "green", "teal"), r=9, sd=i)
        L.can_line(w, [L.through([(X + s * 10, Y + dy - 5), (X + s * 90 * k, Y + dy - 45 * k), (X + s * 190 * k, Y + dy - 85 * k)])], "black", 5, speckle=0.1)
    for i in range(4):  # fingers, then the thumb over them
        x = X - 165 + i * 110
        f = w.poly(S.curve([(x - 54, Y - 110 + 10 * abs(i - 1)), (x, Y - 160 + 10 * abs(i - 1)), (x + 54, Y - 110 + 10 * abs(i - 1)), (x + 56, Y + 60), (x, Y + 100), (x - 56, Y + 60)]))
        L.paint(w, f, ("yellow", "orange", "red"), r=11, sd=i + 5)
    palm = w.poly(S.curve([(X - 215, Y + 50), (X - 60, Y + 25), (X + 120, Y + 60), (X + 215, Y + 40), (X + 215, Y + 160), (X + 110, Y + 235), (X - 110, Y + 235), (X - 205, Y + 170)]))
    L.paint(w, palm, ("orange", "red"), r=11, sd=10)
    th = w.poly(S.curve([(X + 225, Y + 130), (X + 90, Y + 135), (X - 60, Y + 110), (X - 100, Y + 45), (X - 40, Y - 5), (X + 90, Y + 20), (X + 215, Y - 10), (X + 245, Y + 60)]))
    L.paint(w, th, ("yellow", "orange"), r=11, sd=11)
    w.runs(arm, "red", 7, 150, (5, 10))
    T(w, "OUR SOIL", 40, 1030, 170, "white", r=11, to=560, gap=0.08, climb=0.02, under=False, drip=9)
    T(w, "OUR SAY", 660, 1190, 170, "lime", r=11, to=1190, gap=0.08, climb=0.02, drip=9)
    return w.done()


def cats():
    """The same card three times: a street cat."""
    w = S.Wall(1700, 700, 19)
    T(w, "MOTH", 80, 330, 230, "violet", k=0.75)
    L.buff(w, 1200, 380, 700, 330, (92, 96, 104))
    m = S.model("an_cat", 400, -46, 8)
    for i, (x, c) in enumerate(((330, ("black", "orange", "yellow")), (830, ("black", "pink", "white")), (1330, ("black", "cyan", "white")))):
        L.stencil(w, m, x, 390 + (-1) ** i * 18, c, mist=("yellow", "pink", "cyan")[i], card=22)
    T(w, "NINE LIVES", 240, 150, 120, "white", r=9, gap=0.05, extra="crown", climb=0.01, under=False)
    T(w, "RATS", 1240, 690, 110, "lime", marker=True)
    return w.done()


def tags():
    """A wall nobody has cleaned in years."""
    w = S.Wall(1700, 620, 23)
    L.buff(w, 600, 330, 760, 300, (100, 92, 104))
    L.buff(w, 1250, 260, 420, 260, (84, 92, 108))
    for t, x, y, h, c, m, e in (
        ("KESH", 30, 300, 240, "steel", 0, ""),
        ("VOX", 930, 560, 260, "violet", 0, "arrow"),
        ("MOTH", 620, 260, 170, "teal", 0, "halo"),
        ("RATS", 120, 560, 180, "red", 0, "star"),
        ("58", 1330, 300, 220, "orange", 0, ""),
        ("OMEN", 560, 560, 150, "yellow", 1, "quotes"),
        ("PIP", 420, 190, 130, "pink", 1, "crown"),
        ("NOVA", 1180, 560, 130, "cyan", 1, "star"),
        ("HI MUM", 1080, 170, 100, "white", 1, ""),
        ("ZERO", 830, 400, 90, "lime", 1, ""),
    ):
        T(w, t, x, y, h, c, marker=bool(m), extra=e)
    return w.done()


def knows():
    """The Lamplighter, stencilled."""
    w = S.Wall(1150, 1150, 9)
    T(w, "OMEN", 40, 300, 190, "violet", k=0.8)
    L.buff(w, 880, 250, 380, 260, (92, 96, 104))
    m = S.picture(CAST + "lamplighter.png", 760, CUT_LAMP)
    L.stencil(w, m, 570, 470, ("black", "green", "lime", "yellow"), mist="lime")
    T(w, "HE KNOWS", 110, 1070, 200, "yellow", r=13, drip=12, slant=0.12, to=960, gap=0.08, climb=0.02, extra="arrow")
    T(w, "PAY UP", 800, 190, 90, "white", marker=True)
    return w.done()


def clan():
    """The Clans' crown in flames."""
    w = S.Wall(1500, 1150, 12)
    T(w, "RATS", 40, 330, 220, "teal", k=0.75)
    T(w, "VOX", 1160, 360, 190, "violet", k=0.75)
    X, Y = 740, 480

    def flames(k, sd):
        q = np.random.default_rng(sd)
        pts = []
        for i in range(15):
            t = math.pi + math.pi * i / 14
            r = (390 if i % 2 else 270) * k * q.uniform(0.88, 1.12)
            pts.append((X + math.cos(t + (0 if i % 2 else 0.1)) * r, Y + 160 + math.sin(t + (0 if i % 2 else 0.1)) * r * 1.15))
        return w.poly(S.curve(pts + [(X + 250 * k, Y + 300), (X - 250 * k, Y + 300)]))

    for k, c, sd in ((1, "red", 1), (0.76, "orange", 4), (0.5, "yellow", 6)):
        f = flames(k, sd)
        w.put(L.rough(w, f, 4, sd), c, 0.95)
        if k == 1:
            L.sketch(w, L.signed(f), 6, 2)
    P = [(-235, 150), (-275, -60), (-135, 45), (-85, -135), (0, 30), (95, -150), (140, 45), (275, -75), (235, 150)]
    cr = w.poly([(X + x, Y + 80 + y) for x, y in P])
    L.paint(w, cr, ("cream", "yellow", "gold"), sd=7)
    for x, y in P[1:8:2]:
        d = w.disc(X + x, Y + 72 + y, 27)
        w.put(L.rough(w, d, 2, int(x) % 9), "red")
        L.sketch(w, L.signed(d), 5, int(x) % 7)
    L.can_line(w, [np.array([(X - 215, Y + 185), (X, Y + 195), (X + 220, Y + 180)])], "black", 8, drip=3)
    T(w, "ONE CLAN", 140, 1000, 190, "white", r=12, to=860, gap=0.08, climb=0.02, under=False, drip=10)
    T(w, "MANY FIRES", 560, 1120, 150, "yellow", r=10, to=1330, gap=0.08, climb=0.02, drip=8)
    return w.done()


def haul():
    """The miners' guild: bills pasted up."""
    w = S.Wall(2150, 900, 14)
    T(w, "MOTH", 60, 330, 260, "teal", k=0.75)
    for i, (x, c) in enumerate(((330, "cream"), (800, "yellow"), (1270, "cream"))):
        L.paper(w, x, 330, 430, 590, c, turn=(-3, 2, -1)[i], torn=(0.2, 0.26, 0.3)[i], sd=i * 7)

        def picks(d):
            for s in (-1, 1):
                q = lambda u, v: (x + s * (u * 0.72 - v * 0.69), 310 + (u * 0.69 + v * 0.72))
                d.line([q(0, -215), q(0, 225)], 27)
                d.poly([q(-24, -200), q(24, -200), q(24, -160), q(-24, -160)])
                d.poly(S.curve([q(-165, -120), q(-90, -190), q(0, -212), q(90, -190), q(165, -120), q(85, -158), q(0, -172), q(-85, -158)]))

        k = w.draw(picks)
        n = S.cloudy(w.w, w.h, 60, i + 3)
        ro = np.roll(np.roll(k, 9, 1), 9, 0)
        w.put(S.blur(ro, 1.5) * (n < 0.75), "red", 0.95)
        w.put(S.blur(k, 1.2) * (n < 0.8), "black", 0.95)
        g = w.disc(x, 310, 70)
        w.put(L.rough(w, g, 1.6, i), "red" if i != 1 else "black")
        L.tag(w, "58", x - 42, 345, 72, "white", r=6, under=False, drip=0, climb=0, slant=0, wide=0.55)
    T(w, "WHOSE HAUL?", 130, 860, 230, "red", r=15, drip=14, to=1500, gap=0.1, slant=0.08, climb=0.0, under=False)
    T(w, "OURS", 1520, 560, 230, "yellow", r=15, drip=8, wide=0.5, extra="crown")
    return w.done()


def senate():
    """The Senate's dinner: one small world on a plate."""
    w = S.Wall(1700, 1000, 6)
    T(w, "VOX", 50, 300, 220, "teal", k=0.75)
    T(w, "MOTH", 1130, 880, 160, "violet", k=0.75)
    X, Y = 850, 510
    plate = w.disc(X, Y, 330)
    D = L.paint(w, plate, ("cream", "white", "steel"), r=10, sd=1, shine=None, shade=0.4)
    w.put(L.ring(w, D, 82, 4, 2), "steel", 0.9)
    world = w.disc(X, Y, 165)
    L.paint(w, world, ("cyan", "blue", "navy"), r=9, sd=3)
    w.put(L.rough(w, world * (S.cloudy(w.w, w.h, 90, 3) > 0.55), 2, 4), "lime", 0.9)
    fork = np.maximum(
        w.poly([(X - 497, Y - 40), (X - 463, Y - 40), (X - 455, Y + 290), (X - 505, Y + 290)]),
        w.poly(S.curve([(X - 550, Y - 110), (X - 410, Y - 110), (X - 425, Y - 30), (X - 480, Y + 5), (X - 535, Y - 30)])),
    )
    for i in (-1, 0, 1):
        fork = np.maximum(fork, w.poly([(X - 480 + i * 58 - 11, Y - 270), (X - 480 + i * 58 + 11, Y - 270), (X - 480 + i * 58 + 13, Y - 90), (X - 480 + i * 58 - 13, Y - 90)]))
    L.paint(w, fork, ("white", "steel"), r=8, sd=5)
    knife = np.maximum(
        w.poly([(X + 455, Y + 20), (X + 500, Y + 20), (X + 505, Y + 290), (X + 450, Y + 290)]),
        w.poly(S.curve([(X + 445, Y + 30), (X + 440, Y - 150), (X + 455, Y - 280), (X + 510, Y - 190), (X + 515, Y + 30)])),
    )
    L.paint(w, knife, ("white", "steel"), r=8, sd=6)
    T(w, "THE SENATE", 390, 190, 160, "white", r=10, to=1330, gap=0.1, slant=0.08, climb=0.0, under=False, drip=8)
    T(w, "EATS FIRST", 400, 965, 160, "yellow", r=10, to=1290, gap=0.1, slant=0.08, climb=0.0, drip=8)
    return w.done()


def whale():
    """A whale with the night in it: long and low."""
    w = S.Wall(2000, 720, 41)
    T(w, "KESH", 40, 300, 210, "steel", k=0.7)
    T(w, "PIP", 1640, 660, 190, "violet", k=0.75)
    X, Y = 960, 370
    q = lambda pts: w.poly(S.curve([(X + a, Y + b) for a, b in pts]))
    fluke = q([(560, -20), (680, -120), (800, -270), (850, -180), (980, -190), (860, -60), (680, 30), (580, 60)])
    L.paint(w, fluke, ("cyan", "blue"), r=10, sd=1)
    body = q([(-640, 40), (-620, -90), (-460, -190), (-180, -215), (150, -165), (430, -75), (640, -45), (650, 25), (420, 90), (120, 185), (-220, 225), (-500, 170)])
    D = L.paint(w, body, ("cyan", "blue", "violet", "navy"), r=12, sd=2)
    belly = q([(-650, 60), (-440, 70), (-200, 105), (60, 130), (200, 165), (-100, 260), (-420, 240), (-620, 160)]) * (D > 10)
    w.put(L.rough(w, belly, 2.5, 3), "cream", 0.92)
    L.can_line(w, [L.through([(X - 560 + i * 25, Y + 88 + i * 24), (X - 330 + i * 20, Y + 105 + i * 23), (X - 60 - i * 25, Y + 140 + i * 16)]) for i in range(4)], "steel", 5, speckle=0.2)
    rng = np.random.default_rng(4)
    pts = [(X + rng.uniform(-560, 620), Y + rng.uniform(-200, 90), rng.uniform(1.5, 6)) for _ in range(120)]
    w.put(w.draw(lambda d: [d.dot(*p) for p in pts]) * (D > 18) * (belly < 0.5), "white", 0.95)
    L.can_line(w, [np.array([(X + a, Y + b) for a, b in ((-60, -120), (60, -60), (190, -90), (300, -10), (420, -20))])], "white", 3, speckle=0)
    fin = q([(-260, 90), (-130, 100), (-60, 230), (-30, 330), (-140, 300), (-240, 200)])
    L.paint(w, fin, ("blue", "violet"), r=10, sd=5)
    w.put(w.disc(X - 455, Y + 10, 17), "black")
    w.put(w.disc(X - 460, Y + 4, 6), "white")
    L.can_line(w, [L.through([(X - 300, Y - 225), (X - 310, Y - 290), (X - 300 + s * 90, Y - 330), (X - 300 + s * 130, Y - 270)]) for s in (1, -1)], "cyan", 9, drip=3)
    w.runs(body * (w.yy > Y), "violet", 8, 150, (4, 9))
    T(w, "BREATHE", 170, 690, 120, "white", r=8, wide=0.6, gap=0.06, climb=0.02)
    return w.done(size=1024)


def birds():
    """Swallows off a wire: long and low."""
    w = S.Wall(2000, 620, 43)
    T(w, "RATS", 60, 330, 220, "teal", k=0.7)
    T(w, "OMEN", 1290, 560, 200, "violet", k=0.7)
    L.can_line(w, [L.through([(20, 500), (500, 560), (1000, 555), (1500, 520), (1980, 420)], 20), L.through([(20, 545), (500, 600), (1000, 600), (1980, 470)], 20)], "black", 6, speckle=0.2)
    for i, (x, y, s, a, c) in enumerate(
        (
            (330, 400, 0.8, 0.1, ("orange", "red")),
            (700, 300, 1.0, -0.35, ("yellow", "orange")),
            (1090, 210, 1.15, -0.15, ("pink", "red")),
            (1480, 250, 0.95, -0.5, ("cyan", "blue")),
            (1790, 130, 0.7, -0.4, ("lime", "teal")),
        )
    ):
        ca, sa = math.cos(a) * s, math.sin(a) * s
        q = lambda pts: w.poly(S.curve([(x + u * ca - v * sa, y + u * sa + v * ca) for u, v in pts]))
        far = q([(20, -10), (60, -90), (20, -210), (-60, -120), (-60, -15)])
        L.paint(w, far, c[1], r=8, sd=i)
        tail = q([(-90, -15), (-180, -45), (-290, -70), (-180, -5), (-285, 45), (-170, 40), (-80, 25)])
        L.paint(w, tail, c, r=8, sd=i + 5)
        body = q([(-110, 0), (-20, -45), (90, -50), (140, -22), (185, -12), (135, 12), (70, 45), (-30, 45)])
        L.paint(w, body, ("navy", "blue") if i % 2 else ("plum", "violet"), r=8, sd=i + 9)
        w.put(L.rough(w, q([(-20, 30), (80, 5), (132, -2), (115, 22), (60, 42)]), 1.8, i), "cream", 0.95)
        wing = q([(40, -15), (10, 70), (-90, 160), (-210, 200), (-130, 90), (-70, -10)])
        L.paint(w, wing, c, r=8, sd=i + 13)
        ex, ey = x + 118 * ca + 24 * sa, y + 118 * sa - 24 * ca
        w.put(w.disc(ex, ey, 8 * s), "white")
        w.put(w.disc(ex + 1, ey, 4 * s), "black")
    T(w, "ANYWHERE BUT HERE", 420, 540, 100, "white", r=7, gap=0.06, wide=0.62, climb=0.01, under=False)
    return w.done(size=1024)


def jelly():
    """A jellyfish, its arms running down the wall."""
    w = S.Wall(1100, 1250, 45)
    T(w, "VOX", 30, 420, 220, "steel", k=0.7)
    T(w, "KESH", 690, 760, 130, "teal", k=0.75)
    X, Y = 550, 330
    for i in range(7):
        t = np.linspace(0, 1, 60)
        x0 = X - 210 + i * 70
        L.can_line(
            w,
            [np.stack([x0 + np.sin(t * 9 + i * 1.7) * (18 + 46 * t) + (i - 3) * 22 * t, Y + 60 + t * (560 + 150 * math.sin(i * 2.1))], 1)],
            ("pink", "violet", "cyan")[i % 3],
            10 if i % 2 else 6,
            drip=1,
        )
    for i in (-1, 0, 1):
        t = np.linspace(0, 1, 40)[:, None]
        mid = np.concatenate([X + i * 85 + np.sin(t * 8 + i) * 34, Y + 60 + t * 420], 1)
        fat = (1 - t[:, 0]) * 40 + 8 + 9 * np.sin(t[:, 0] * 40)
        arm = w.poly([(a - f, b) for (a, b), f in zip(mid, fat)] + [(a + f, b) for (a, b), f in list(zip(mid, fat))[::-1]])
        L.paint(w, arm, ("cream", "pink", "violet"), r=8, sd=i + 3)
    bell = w.poly(
        S.curve(
            [
                (X - 330, Y + 80),
                (X - 300, Y - 120),
                (X - 150, Y - 260),
                (X, Y - 290),
                (X + 150, Y - 260),
                (X + 300, Y - 120),
                (X + 330, Y + 80),
                (X + 220, Y + 120),
                (X + 110, Y + 85),
                (X, Y + 125),
                (X - 110, Y + 85),
                (X - 220, Y + 120),
            ]
        )
    )
    D = L.paint(w, bell, ("cyan", "violet", "pink"), r=12, sd=7)
    for a, b, r in ((-140, -90, 44), (30, -150, 56), (170, -50, 38), (-20, -10, 30)):
        w.put(L.rough(w, w.disc(X + a, Y + b, r) * (D > 9), 2, r), "cream", 0.8)
        w.put(L.rough(w, w.disc(X + a, Y + b, r * 0.6), 2, r + 1), "yellow", 0.9)
    T(w, "DRIFTING", 80, 1200, 130, "lime", r=8, to=700, gap=0.07, climb=0.02)
    return w.done()


def comet():
    """A comet somebody threw along a wall: long and low."""
    w = S.Wall(2000, 600, 47)
    T(w, "OMEN", 60, 300, 220, "steel", k=0.7)
    T(w, "MOTH", 1340, 560, 190, "teal", k=0.7)
    X, Y = 1480, 230
    rng = np.random.default_rng(7)
    for i in range(20):
        v = -130 + i * 13.7
        t = np.linspace(0, 1, 40)
        long = rng.uniform(700, 1400) * (1 - abs(v) / 260)
        L.can_line(
            w,
            [np.stack([X - 20 - t * long, Y + v + t * (120 + v * 0.8) + np.sin(t * 5 + i) * 16 * t], 1)],
            ("yellow", "orange", "pink", "violet", "cyan")[int((v + 130) / 53) % 5],
            rng.uniform(6, 13),
            drip=int(i > 12),
            long=150,
        )
    rock = w.poly(S.curve([(X - 150, Y - 20), (X - 100, Y - 125), (X + 20, Y - 160), (X + 130, Y - 100), (X + 165, Y + 15), (X + 90, Y + 130), (X - 40, Y + 150), (X - 130, Y + 80)]))
    D = L.paint(w, rock, ("cream", "steel", "plum"), r=11, sd=2)
    for a, b, r in ((30, -70, 36), (80, 40, 44), (-50, 50, 30), (-70, -50, 20)):
        L.paint(w, w.disc(X + a, Y + b, r) * (D > 6), ("navy", "steel"), r=6, sd=r, shine=None)
    for x, y, s in ((250, 480, 26), (700, 90, 20), (1800, 140, 30), (1780, 440, 18)):
        L.can_line(w, [np.array([(x - s, y), (x + s, y)]), np.array([(x, y - s), (x, y + s)])], "white", 5)
    T(w, "MAKE A WISH", 430, 560, 130, "white", r=9, gap=0.06, wide=0.62, climb=0.02)
    return w.done(size=1024)


def shrooms():
    """Mushrooms that come up where the pipes leak."""
    w = S.Wall(1250, 1000, 49)
    T(w, "RATS", 40, 330, 210, "violet", k=0.75)
    T(w, "PIP", 960, 420, 190, "steel", k=0.75)
    for i, (x, y, s, c) in enumerate(
        (
            (330, 560, 0.75, ("yellow", "orange")),
            (930, 540, 0.85, ("cyan", "blue", "violet")),
            (620, 400, 1.25, ("pink", "red", "blood")),
            (450, 720, 0.45, ("lime", "teal")),
            (830, 740, 0.4, ("orange", "red")),
        )
    ):
        q = lambda pts: w.poly(S.curve([(x + a * s, y + b * s) for a, b in pts]))
        base = 850 - y
        stem = w.poly(S.curve([(x - 45 * s, y), (x + 45 * s, y), (x + 38 * s, y + base * 0.6), (x + 70 * s, y + base), (x - 70 * s, y + base), (x - 34 * s, y + base * 0.6)]))
        L.paint(w, stem, ("white", "cream", "steel"), r=9, sd=i)
        L.paint(w, q([(-190, 0), (0, -25), (190, 0), (90, 50), (0, 58), (-90, 50)]), ("cream", "peach"), r=7, sd=i + 5, shine=None)
        cap = q([(-225, 10), (-190, -130), (-70, -225), (70, -225), (190, -130), (225, 10), (120, -8), (0, -2), (-120, -8)])
        D = L.paint(w, cap, c, r=10, sd=i + 9)
        for a, b, r in ((-110, -80, 32), (0, -150, 40), (110, -90, 30), (-10, -55, 22), (165, -30, 18)):
            w.put(L.rough(w, w.disc(x + a * s, y + b * s, r * s) * (D > 6), 1.8, r), "cream", 0.95)
    L.can_line(w, [L.through([(180, 860), (450, 850), (700, 868), (1100, 850)], 20)], "green", 13, drip=7)
    T(w, "GROW ANYWAY", 330, 985, 95, "white", r=7, gap=0.07, wide=0.62, climb=0.01, under=False)
    return w.done()


def cage():
    """An open cage, and the bird well away from it."""
    w = S.Wall(1500, 1000, 51)
    T(w, "OMEN", 700, 330, 200, "teal", k=0.7)
    T(w, "RATS", 1010, 850, 160, "violet", k=0.75)
    X, Y = 400, 480
    L.paint(w, w.poly([(X - 230, Y + 250), (X + 230, Y + 250), (X + 215, Y + 320), (X - 215, Y + 320)]), ("yellow", "gold", "rust"), r=9, sd=1)
    bars = [L.through([(X + a, Y + 250), (X + a, Y - 60), (X + a * 0.72, Y - 220), (X, Y - 310)]) for a in (-205, -125, -45, 205)]
    bars += [np.array([(X - 208, Y + 40), (X - 40, Y + 40)]), np.array([(math.cos(t) * 32 + X, math.sin(t) * 32 + Y - 345) for t in np.linspace(0, 6.3, 30)])]
    L.can_line(w, bars, "black", 14, speckle=0.3)
    L.can_line(w, [b + (-3, -3) for b in bars], "gold", 8, speckle=0.3, drip=3)
    door = [(X + 205, Y - 60), (X + 350, Y - 110), (X + 350, Y + 200), (X + 205, Y + 240)]  # swung wide
    gate = [np.array(door + door[:1])] + [np.array([(X + 205 + 145 * k, Y - 60 - 50 * k), (X + 205 + 145 * k, Y + 240 - 40 * k)]) for k in (0.33, 0.66)]
    L.can_line(w, gate, "black", 12, speckle=0.3)
    L.can_line(w, [b + (-3, -3) for b in gate], "gold", 6, speckle=0.3)
    x, y = 1010, 400
    q = lambda pts: w.poly(S.curve([(x + a, y + b) for a, b in pts]))
    L.paint(w, q([(-10, -20), (-110, -150), (-90, -300), (30, -200), (90, -30)]), ("blue", "violet"), r=9, sd=2)
    L.paint(w, q([(-120, 20), (-260, 60), (-330, 150), (-230, 130), (-250, 200), (-110, 90)]), ("cyan", "blue"), r=9, sd=3)
    L.paint(w, q([(-150, 40), (-40, -45), (90, -75), (160, -110), (230, -80), (225, -20), (130, 60), (0, 95)]), ("white", "cyan", "blue"), r=10, sd=4)
    L.paint(w, w.poly([(x + 222, y - 72), (x + 290, y - 45), (x + 224, y - 28)]), ("yellow", "orange"), r=6, sd=5, shine=None)
    L.paint(w, q([(60, -40), (40, -190), (130, -330), (-30, -260), (-110, -110), (-60, 10)]), ("cream", "cyan", "blue"), r=10, sd=6)
    w.put(w.disc(x + 178, y - 66, 11), "black")
    w.put(w.disc(x + 174, y - 70, 4), "white")
    T(w, "OPEN THE LANES", 150, 965, 150, "yellow", r=10, to=1130, gap=0.1, slant=0.1, climb=0.02, drip=9)
    return w.done()


def chain():
    """A chain with one link gone: long and low."""
    w = S.Wall(2000, 640, 53)
    T(w, "KESH", 60, 290, 210, "violet", k=0.7)
    T(w, "OMEN", 1420, 600, 210, "teal", k=0.7)

    def link(x, y, a, flat, sd, cut=False):
        c, s = math.cos(a), math.sin(a)
        u, v = (w.xx - x) * c + (w.yy - y) * s, -(w.xx - x) * s + (w.yy - y) * c
        if flat:
            m = S.step(24 - np.hypot(np.maximum(np.abs(u) - 90, 0), v), -1, 1)
        else:
            d = np.hypot(np.maximum(np.abs(u) - 60, 0), v)
            m = S.step(20 - np.abs(d - 58), -1, 1)
            if cut:
                m = m * ((u < 45 + 16 * np.sin(v / 7)) if cut > 0 else (u > -45 + 16 * np.sin(v / 7)))
        L.paint(w, m.astype(np.float32), ("cream", "gold", "rust"), r=8, sd=sd)

    for i, (x, y, a) in enumerate(((130, 190, 0.05), (290, 205, 0.1), (450, 232, 0.2), (610, 275, 0.3))):
        link(x, y, a, i % 2 == 1, i, 1 if i == 3 else False)
    link(790, 330, 0.36, False, 4, 1)
    for i, (x, y, a) in enumerate(((1870, 180, -0.05), (1710, 195, -0.1), (1550, 222, -0.2), (1390, 262, -0.3), (1215, 325, -0.36))):
        link(x, y, a, i % 2 == 1, i + 6, -1 if i == 4 else False)
    X, Y = 1003, 330
    for i in range(9):
        a = i * 0.7 + 0.2
        L.can_line(w, [np.array([(X + math.cos(a) * 62, Y + math.sin(a) * 55), (X + math.cos(a) * (120 + 30 * (i % 2)), Y + math.sin(a) * (110 + 30 * (i % 2)))])], ("yellow", "orange")[i % 2], 9)
    T(w, "OWNED BY NOBODY", 470, 590, 140, "white", r=10, to=1500, gap=0.1, slant=0.1, climb=0.01, drip=9)
    return w.done(size=1024)


def mend():
    """A wrench with a flower tied to it."""
    w = S.Wall(1300, 1100, 55)
    T(w, "MOTH", 40, 360, 200, "steel", k=0.7)
    T(w, "VOX", 900, 700, 180, "violet", k=0.75)
    X, Y, a = 640, 470, -0.8
    c, s = math.cos(a), math.sin(a)
    u, v = (w.xx - X) * c + (w.yy - Y) * s, -(w.xx - X) * s + (w.yy - Y) * c
    bar = S.step(np.minimum(330 - np.abs(u), 42 + 6 * np.cos(u / 100) - np.abs(v)), -1, 1)
    head = S.step(118 - np.hypot(u - 380, v), -1, 1) * (1 - S.step(np.minimum(46 - np.abs(v), u - 370), -1, 1))
    eye = S.step(92 - np.hypot(u + 380, v), -1, 1) * (1 - S.step(46 - np.hypot(u + 380, v), -1, 1))
    m = np.maximum(np.maximum(bar * (np.hypot(u + 380, v) > 46), head), eye).astype(np.float32)
    L.paint(w, m, ("white", "steel", "navy"), r=11, sd=1)
    L.paint(w, (S.step(np.minimum(190 - np.abs(u), 17 - np.abs(v)), -1, 1)).astype(np.float32), ("steel", "navy"), r=5, sd=2, shine=None)
    stem = L.through([(X - 190, Y + 330), (X - 60, Y + 110), (X - 60, Y - 60), (X - 170, Y - 210)])
    L.can_line(w, [stem], "black", 17, speckle=0.2)
    L.can_line(w, [stem], "green", 10, speckle=0.2)
    for k, (x, y) in enumerate(((X - 60, Y + 60), (X - 120, Y + 215))):
        q = 1 if k == 0 else -1
        L.paint(w, w.poly(S.curve([(x, y), (x + q * 60, y - 60), (x + q * 160, y - 60), (x + q * 90, y + 10)])), ("lime", "green"), r=7, sd=k)
    x, y = X - 180, Y - 225
    for j in range(9):
        t = j * math.pi * 2 / 9
        L.paint(
            w,
            w.poly(
                S.curve([(x, y), (x + math.cos(t - 0.3) * 80, y + math.sin(t - 0.3) * 80), (x + math.cos(t) * 145, y + math.sin(t) * 145), (x + math.cos(t + 0.3) * 80, y + math.sin(t + 0.3) * 80)])
            ),
            ("orange", "red") if j % 2 else ("yellow", "orange"),
            r=6,
            sd=j,
        )
    L.paint(w, w.disc(x, y, 46), ("rust", "plum"), r=7, sd=3, shine=None)
    for d in (-24, 0, 24):  # the string round both
        L.can_line(w, [np.array([(X - 125, Y + 5 + d), (X + 10, Y + 45 + d), (X + 70, Y + 25 + d)])], "red", 7, speckle=0.2)
    w.runs(m, "steel", 6, 130, (4, 8))
    T(w, "MEND IT", 90, 1000, 170, "orange", r=11, to=640, gap=0.1, climb=0.02, under=False, drip=8)
    T(w, "KEEP IT", 660, 1070, 170, "white", r=11, to=1180, gap=0.1, climb=0.02, drip=8)
    return w.done()


def mug():
    """A tin mug that is never empty in Clan country."""
    w = S.Wall(1300, 1100, 57)
    T(w, "RATS", 40, 420, 200, "teal", k=0.7)
    T(w, "KESH", 840, 330, 150, "violet", k=0.7)
    X, Y = 600, 560
    t = np.linspace(-1.35, 1.35, 40)
    ear = np.stack([X + 215 + np.cos(t) * 150, Y + 30 + np.sin(t) * 135], 1)
    L.can_line(w, [ear], "black", 46, speckle=0.2)
    L.can_line(w, [ear], "orange", 26, speckle=0.2)
    cup = w.poly([(X - 230, Y - 170), (X + 230, Y - 170), (X + 205, Y + 240), (X + 160, Y + 268), (X - 160, Y + 268), (X - 205, Y + 240)])
    D = L.paint(w, cup, ("yellow", "orange", "red"), r=12, sd=1)
    for a, b, r in ((-150, 170, 34), (120, -60, 26), (165, 190, 20)):
        w.put(L.rough(w, w.disc(X + a, Y + b, r) * (D > 5) * (S.cloudy(w.w, w.h, 24, r) > 0.4), 2, r), "steel", 0.9)
    k = w.poly([(X + a * 0.62, Y + 50 + b * 0.62) for a, b in ((-150, 95), (-172, -45), (-85, 25), (0, -95), (85, 25), (172, -45), (150, 95))])
    w.put(L.rough(w, k, 2, 5), "black", 0.95)
    foam = np.zeros((w.h, w.w), np.float32)
    for a, b, r in ((-190, -190, 62), (-100, -225, 78), (10, -235, 84), (115, -220, 74), (200, -185, 58), (-215, -120, 40), (-130, -140, 60), (0, -140, 66), (120, -140, 58), (-205, -60, 26)):
        foam = np.maximum(foam, w.disc(X + a, Y + b, r))
    L.paint(w, foam, ("white", "cream"), r=10, sd=3, shine=None, shade=0.4)
    h = np.linspace(0, 1, 40)
    L.can_line(w, [np.stack([X + a + np.sin(h * 7 + a) * 34, Y - 340 - h * 170], 1) for a in (-120, 0, 120)], "steel", 10, k=0.8)
    w.runs(cup, "red", 7, 150, (5, 10))
    T(w, "ALWAYS A SEAT", 130, 1030, 170, "white", r=11, to=1130, gap=0.1, climb=0.02, drip=9)
    return w.done()


def dice():
    """Two dice, thrown."""
    w = S.Wall(1300, 950, 59)
    T(w, "PIP", 60, 380, 230, "violet", k=0.75)
    T(w, "NOVA", 790, 300, 160, "teal", k=0.7)
    L.buff(w, 960, 640, 420, 260, (92, 96, 104))

    def die(x, y, r, a, cols, faces, sd):
        e = lambda k: np.array([math.cos(a + k), math.sin(a + k) * 0.62]) * r
        o, up = np.array([x, y], float), np.array([0, -r * 1.05])
        p, q = e(0.35), e(0.35 + math.pi / 2)
        for i, pips in enumerate(faces):
            if i == 0:
                c, f, g = o + up * 0.5, p * 0.5, q * 0.5
            elif i == 1:
                c, f, g = o + q * 0.5, p * 0.5, up * 0.5
            else:
                c, f, g = o + p * 0.5, q * 0.5, up * 0.5
            m = w.poly([c - f - g, c + f - g, c + f + g, c - f + g])
            L.paint(w, m, cols[i], r=9, sd=sd + i, shine=None if i else "white")
            for s, t in {
                1: ((0, 0),),
                2: ((-0.5, -0.5), (0.5, 0.5)),
                3: ((-0.55, -0.55), (0, 0), (0.55, 0.55)),
                5: ((-0.5, -0.5), (0.5, 0.5), (-0.5, 0.5), (0.5, -0.5), (0, 0)),
                6: ((-0.5, -0.6), (-0.5, 0), (-0.5, 0.6), (0.5, -0.6), (0.5, 0), (0.5, 0.6)),
            }[pips]:
                z = c + f * s + g * t
                ring = [tuple(z + f * 0.2 * math.cos(k) + g * 0.2 * math.sin(k)) for k in np.linspace(0, 6.28, 20)]
                w.put(L.rough(w, w.poly(ring), 1.5, 3), "black", 0.97)

    die(420, 500, 270, 0.1, ("cream", "red", "blood"), (5, 3, 6), 1)
    die(850, 590, 235, 0.55, ("yellow", "lime", "green"), (1, 6, 2), 5)
    for x, y, k in ((160, 640, 0.5), (650, 300, -0.6), (1130, 520, -0.4)):
        L.can_line(w, [np.array([(x + i * 22, y - 40 + i * 9), (x + i * 22 + 60 * math.cos(k), y - 40 + i * 9 - 60 * math.sin(k))]) for i in range(3)], "white", 6)
    T(w, "ROLL AGAIN", 190, 920, 150, "yellow", r=10, to=1040, gap=0.1, climb=0.02, drip=9)
    return w.done()


def crow():
    """A crow with a badge it took off somebody."""
    w = S.Wall(1300, 1150, 61)
    T(w, "OMEN", 40, 330, 190, "steel", k=0.7)
    T(w, "RATS", 860, 880, 150, "violet", k=0.75)
    X, Y = 620, 520
    q = lambda pts: w.poly(S.curve([(X + a, Y + b) for a, b in pts]))
    w.put(L.rough(w, w.disc(X + 30, Y - 60, 370), 4, 2) * (0.55 + 0.6 * S.cloudy(w.w, w.h, 90, 5)), "lime", 0.85)
    L.can_line(
        w,
        [np.array([(X + a, Y + 270), (X + a - 10, Y + 400)]) for a in (-40, 60)] + [np.array([(X + a - 10, Y + 400), (X + a + b, Y + 425)]) for a in (-40, 60) for b in (-60, 5, 60)],
        "black",
        12,
        speckle=0.2,
    )
    L.paint(w, q([(-150, 150), (-330, 330), (-420, 470), (-290, 440), (-240, 480), (-80, 270)]), ("navy", "black"), r=9, sd=1)
    body = q([(-230, 170), (-210, -20), (-60, -170), (30, -290), (130, -340), (225, -290), (235, -200), (190, -80), (180, 100), (70, 270), (-90, 290)])
    L.paint(w, body, ("violet", "navy", "black"), r=11, sd=2)
    L.paint(w, q([(-60, -60), (60, 20), (30, 190), (-140, 330), (-300, 400), (-230, 180), (-170, 30)]), ("blue", "navy", "black"), r=10, sd=3)
    L.can_line(w, [L.through([(X - 150 + i * 45, Y + 60 + i * 12), (X - 170 + i * 45, Y + 170), (X - 230 + i * 40, Y + 280 - i * 12)]) for i in range(4)], "cyan", 5, speckle=0.2, k=0.8)
    L.paint(w, w.poly([(X + 215, Y - 290), (X + 400, Y - 215), (X + 225, Y - 205)]), ("gold", "rust"), r=8, sd=4)
    w.put(w.disc(X + 160, Y - 255, 22), "yellow")
    w.put(w.disc(X + 164, Y - 255, 10), "black")
    star = [(X + 385 + math.sin(i * math.pi / 5) * (70 if i % 2 == 0 else 32), Y - 105 - math.cos(i * math.pi / 5) * (70 if i % 2 == 0 else 32)) for i in range(10)]
    L.can_line(w, [np.array([(X + 375, Y - 215), (X + 385, Y - 165)])], "white", 5)
    L.paint(w, w.poly(star), ("white", "yellow", "gold"), r=8, sd=5)
    T(w, "NO BADGES", 130, 1085, 190, "white", r=12, to=1010, gap=0.1, climb=0.02, drip=10)
    return w.done()


def key():
    """A key that fits everything: long and low."""
    w = S.Wall(1900, 640, 63)
    T(w, "MOTH", 60, 320, 220, "teal", k=0.7)
    T(w, "VOX", 1480, 580, 220, "violet", k=0.7)
    X, Y = 520, 270
    r = np.hypot(w.xx - X, w.yy - Y)
    m = np.maximum(S.step(170 - r, -1, 1) * S.step(r - 92, -1, 1), S.step(np.minimum(np.minimum(w.xx - X - 140, X + 960 - w.xx), 32 - np.abs(w.yy - Y)), -1, 1))
    for a, b, h in ((700, 70, 110), (800, 50, 80), (880, 70, 130)):
        m = np.maximum(m, w.poly([(X + a, Y), (X + a + b, Y), (X + a + b, Y + h), (X + a, Y + h)]))
    m = np.maximum(m, w.poly([(X + 180, Y - 62), (X + 225, Y - 62), (X + 225, Y + 62), (X + 180, Y + 62)])).astype(np.float32)
    L.paint(w, m, ("yellow", "gold", "rust"), r=11, sd=1)
    L.can_line(w, [np.array([(X + math.cos(t) * 132, Y + math.sin(t) * 132) for t in np.linspace(3.3, 5.4, 30)])], "cream", 8, speckle=0.3)
    w.runs(m, "gold", 9, 160, (5, 10))
    for i in range(3):
        L.can_line(w, [np.array([(X + 1010 + i * 12, Y - 60 + i * 55), (X + 1090 + i * 12, Y - 85 + i * 75)])], "red", 9)
    T(w, "DOORS ARE A SUGGESTION", 330, 600, 120, "white", r=9, to=1500, gap=0.1, slant=0.1, climb=0.01, drip=9)
    return w.done(size=1024)


def snail():
    """A snail with a ringed world for a shell."""
    w = S.Wall(1500, 1000, 67)
    T(w, "NOVA", 40, 330, 190, "teal", k=0.7)
    T(w, "VOX", 1070, 420, 190, "steel", k=0.7)
    X, Y = 690, 430
    foot = w.poly(
        S.curve(
            [
                (X - 480, Y + 330),
                (X - 260, Y + 230),
                (X, Y + 200),
                (X + 230, Y + 190),
                (X + 300, Y + 40),
                (X + 380, Y - 60),
                (X + 480, Y - 40),
                (X + 500, Y + 80),
                (X + 430, Y + 250),
                (X + 330, Y + 335),
                (X, Y + 345),
            ]
        )
    )
    for a, b in ((455, -230), (560, -190)):
        L.can_line(w, [L.through([(X + 430, Y - 40), (X + a - 15, Y - 130), (X + a, Y + b)])], "black", 15, speckle=0.2)
        L.can_line(w, [L.through([(X + 430, Y - 40), (X + a - 15, Y - 130), (X + a, Y + b)])], "lime", 8, speckle=0.2)
        w.put(w.disc(X + a, Y + b, 26), "black")
        w.put(w.disc(X + a, Y + b, 19), "white")
        w.put(w.disc(X + a + 6, Y + b, 9), "black")
    L.paint(w, foot, ("yellow", "lime", "teal"), r=11, sd=1)
    shell = w.disc(X - 40, Y, 255)
    L.paint(w, shell, ("orange", "pink", "violet"), r=12, sd=2)
    t = np.linspace(0.4, 15.5, 160)
    L.can_line(w, [np.stack([X - 40 + np.cos(t) * t * 14.5, Y + np.sin(t) * t * 14.5], 1)], "plum", 10, speckle=0.3)
    ring = np.linspace(-0.35, 3.5, 60)
    L.can_line(w, [np.stack([X - 40 + np.cos(ring) * 390 + np.sin(ring) * 20, Y + np.sin(ring) * 95 - np.cos(ring) * 110], 1)], "cyan", 15, drip=4)
    L.can_line(w, [L.through([(X + 445, Y + 70), (X + 465, Y + 90), (X + 488, Y + 75)])], "black", 6, speckle=0.1)
    w.runs(foot, "teal", 6, 120, (5, 9))
    T(w, "NO RUSH", 200, 960, 140, "white", r=9, gap=0.07, wide=0.66, climb=0.02)
    return w.done()


# who sprays it, and what: a place shows a few in a row of each list (ad_picks.gd
# graf()), so long and square ones take turns
PIECES = {
    "any": [moth, eye, jelly, tags, koi, whale, bloom, birds, shrooms, cats, snail, comet],
    "concord": [tolls, senate, soil, haul, cage],
    "rust": [clan, chain, mend, mug],
    "outlaw": [knows, key, dice, crow],
}


def make(job):
    nm, fn = job
    im = fn()
    k = min(1.0, SIZE / max(im.size))
    im = im.resize((int(im.width * k), int(im.height * k)), Image.LANCZOS)
    im.save(os.path.join(OUT, nm + ".webp"), quality=78)
    return nm, fn.__name__, im.size


if __name__ == "__main__":
    jobs = [("graf_%s_%d" % (who, i), fn) for who, fs in PIECES.items() for i, fn in enumerate(fs)]
    with multiprocessing.Pool(4) as pool:
        for done in pool.imap(make, [j for j in jobs if not sys.argv[1:] or j[0] in sys.argv[1:] or j[1].__name__ in sys.argv[1:]]):
            print(*done)
