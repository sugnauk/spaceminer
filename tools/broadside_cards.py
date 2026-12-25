#!/usr/bin/env python3
"""Broadside's command cards, drawn pixel by pixel: godot/assets/ui/broadside_cards.png.

13 columns (2 to ace) by 4 rows (hearts, diamonds, clubs, spades), 64 x 92 a
card with 3 px of side below, then a row with the backs. Read by
godot/src/broadside/card.gd (W, H, SIDE). Run it from the repo root.
"""
import math
import sys

import numpy as np
from PIL import Image, ImageDraw

W, H, SIDE = 64, 92, 3
OUT = "godot/assets/ui/broadside_cards.png"
FONT = {
    "2": ["01110", "11011", "00011", "00110", "01100", "11000", "11111"],
    "3": ["01110", "11011", "00011", "00110", "00011", "11011", "01110"],
    "4": ["00110", "01110", "11110", "11010", "11111", "00010", "00010"],
    "5": ["11111", "11000", "11110", "00011", "00011", "11011", "01110"],
    "6": ["01110", "11000", "11000", "11110", "11011", "11011", "01110"],
    "7": ["11111", "11011", "00011", "00110", "00110", "01100", "01100"],
    "8": ["01110", "11011", "11011", "01110", "11011", "11011", "01110"],
    "9": ["01110", "11011", "11011", "01111", "00011", "00011", "01110"],
    "10": ["1100110", "1101111", "1101001", "1101001", "1101001", "1101111", "1100110"],
    "J": ["00111", "00011", "00011", "00011", "11011", "11011", "01110"],
    "Q": ["01110", "11011", "11011", "11011", "11011", "11110", "01111"],
    "K": ["11011", "11011", "11110", "11100", "11110", "11011", "11011"],
    "A": ["01110", "11011", "11011", "11111", "11011", "11011", "11011"]}
RANKS = ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"]
# body, light, dark: reactors, shields, weapons, engines
INK = [((192, 54, 44), (238, 118, 84), (124, 26, 34)), ((196, 120, 20), (244, 190, 82), (128, 72, 14)),
       ((30, 124, 92), (92, 192, 144), (14, 74, 60)), ((52, 78, 168), (118, 150, 232), (28, 42, 104))]
FACE, LITE, EDGE, LOW = (230, 219, 192), (246, 238, 216), (172, 155, 124), (112, 98, 80)


def shape(suit, n):
    """A suit's sign as n x n of 0 clear, 1 body, 2 light, 3 dark."""
    k = 8
    y, x = np.mgrid[0:n * k, 0:n * k]
    u = (x + .5) / (n * k) * 2 - 1
    v = (y + .5) / (n * k) * 2 - 1
    stem = (np.abs(u) < .1 + .3 * np.clip((v - .45) / .55, 0, 1) ** 2) & (v > .1) & (v < .96)

    def heart(v):
        lobes = (np.hypot(np.abs(u) - .47, v + .4) < .5)
        return lobes | ((v > -.4) & (np.abs(u) < .94 * np.clip((.95 - v) / 1.2, 0, 1) ** .82) & (v < .95))
    if suit == 0:
        m = heart(v)
    elif suit == 1:
        m = np.abs(u) / .78 + np.abs(v) / .98 < 1
    elif suit == 2:
        m = (np.hypot(u, v + .5) < .43) | (np.hypot(np.abs(u) - .5, v - .12) < .43) | (np.hypot(u, v) < .25) | stem
    else:
        m = heart(-v * 1.12 - .1) | stem
    c = m.reshape(n, k, n, k).mean((1, 3)) > .5
    o = c.astype(int)
    p = np.zeros((n + 2, n + 2), bool)
    p[1:-1, 1:-1] = c
    if n > 8:
        o[c & ~(p[:-2, 1:-1] & p[1:-1, :-2])] = 2
        o[c & ~(p[2:, 1:-1] & p[1:-1, 2:])] = 3
    return o


def put(a, o, x, y, ink):
    for i, col in ((1, ink[0]), (2, ink[1]), (3, ink[2])):
        yy, xx = np.nonzero(o == i)
        a[yy + y, xx + x, :3] = col


def blank(face, lite, side, low):
    im = Image.new("RGBA", (W, H + SIDE))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((0, SIDE, W - 1, H + SIDE - 1), 4, fill=side + (255,))
    d.line((4, H + SIDE - 1, W - 5, H + SIDE - 1), fill=low + (255,))
    d.rounded_rectangle((0, 0, W - 1, H - 1), 4, fill=lite + (255,))
    d.rounded_rectangle((1, 1, W - 1, H - 1), 4, fill=face + (255,))
    return np.array(im)


def wear(a, seed):
    """Handled for years: a few scuffs near the edges and corners."""
    r = np.random.default_rng(seed)
    for _ in range(26):
        x, y = int(r.integers(2, W - 3)), int(r.integers(2, H - 3))
        if min(x, W - x, y, H - y) < 9 and tuple(a[y, x, :3]) == FACE:
            a[y, x:x + int(r.integers(1, 4)), :3] = (216, 203, 174)


# --- the people on the picture cards -----------------------------------------
SKIN = [((226, 176, 138), (186, 128, 96)), ((150, 98, 70), (108, 66, 48)), ((206, 150, 108), (160, 104, 74)), ((112, 74, 58), (78, 48, 40))]


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def person(suit, kind):
    """A bust, 46 x 58: kind 0 a captain, 1 an admiral, 2 the head of the fleet."""
    ink, lit, dark = INK[suit]
    im = Image.new("RGBA", (46, 58))
    d = ImageDraw.Draw(im)
    gold, gold2 = (232, 184, 74), (160, 108, 36)
    navy = mix(dark, (20, 24, 40), .45)
    coat = [mix(ink, (40, 44, 60), .35), navy, mix(dark, (60, 30, 30), .2)][kind]
    coat2 = mix(coat, (0, 0, 0), .35)
    skin, shade = SKIN[(suit + kind) % 4]
    hair = [(58, 40, 34), (206, 202, 196), (34, 32, 40), (150, 74, 36)][(suit * 2 + kind) % 4]
    cx = 23
    # shoulders and coat
    d.polygon([(2, 57), (4, 45), (12, 39), (34, 39), (42, 45), (44, 57)], fill=coat)
    d.polygon([(30, 39), (34, 39), (42, 45), (44, 57), (33, 57)], fill=coat2)
    d.polygon([(17, 39), (29, 39), (23, 50)], fill=mix(coat, (255, 255, 255), .78))
    d.polygon([(21, 40), (25, 40), (24, 49), (22, 49)], fill=ink)
    d.line((17, 39, 23, 51), fill=lit)
    d.line((29, 39, 23, 51), fill=mix(lit, (0, 0, 0), .25))
    d.line((23, 51, 23, 57), fill=gold2)
    for y in (53, 56):
        d.point((21, y), fill=gold)
        d.point((25, y), fill=gold)
    if kind:                                       # epaulettes
        for x in (4, 34):
            d.rectangle((x, 42, x + 8, 44), fill=gold)
            d.line((x, 45, x + 8, 45), fill=gold2)
            for q in range(x, x + 9, 2):
                d.point((q, 46), fill=gold)
    if kind == 2:                                  # a cape and a chain of office
        d.polygon([(2, 57), (4, 44), (10, 41), (11, 57)], fill=ink)
        d.polygon([(44, 57), (42, 44), (36, 41), (35, 57)], fill=dark)
        d.line((13, 43, 23, 54, 33, 43), fill=gold)
        d.rectangle((21, 52, 25, 56), fill=gold)
        d.point((23, 54), fill=lit)
    else:                                          # medals
        for i in range(1 + kind * 2):
            d.rectangle((30 + i * 3, 48, 31 + i * 3, 49), fill=[lit, gold, (220, 220, 226)][i])
            d.point((30 + i * 3, 50), fill=gold)
    # neck, head
    d.rectangle((19, 33, 27, 40), fill=shade)
    d.rounded_rectangle((14, 13, 32, 35), 6, fill=skin)
    d.polygon([(27, 14), (32, 17), (32, 31), (28, 35), (25, 35)], fill=shade)
    d.rectangle((12, 22, 13, 26), fill=skin)
    d.rectangle((33, 22, 34, 26), fill=shade)
    # hair behind and around
    long_ = (suit + kind) % 2 == 1
    d.rounded_rectangle((13, 9, 33, 18), 5, fill=hair)
    d.rectangle((13, 15, 15, 22 if not long_ else 34), fill=hair)
    d.rectangle((31, 15, 33, 22 if not long_ else 34), fill=mix(hair, (0, 0, 0), .3))
    d.line((16, 11, 26, 10), fill=mix(hair, (255, 255, 255), .25))
    # face
    ey = 23
    for x in (18, 26):
        d.line((x, ey - 3, x + 3, ey - 3), fill=mix(hair, (0, 0, 0), .3))
        d.rectangle((x, ey, x + 2, ey + 1), fill=(244, 240, 230))
        d.rectangle((x + 1, ey, x + 2, ey + 1), fill=(34, 34, 48))
    d.line((23, 23, 23, 27), fill=shade)
    d.point((22, 27), fill=shade)
    d.line((20, 31, 26, 31), fill=mix(shade, (90, 20, 30), .45))
    if (suit * 3 + kind) % 4 in (0, 3) and not long_:
        beard = mix(hair, (0, 0, 0), .1)
        d.polygon([(14, 27), (16, 29), (30, 29), (32, 27), (31, 35), (23, 38), (15, 35)], fill=beard)
        d.line((20, 31, 26, 31), fill=mix(shade, (90, 20, 30), .45))
    # what each branch wears
    if suit == 0 and kind == 0:                    # reactor goggles pushed up
        d.rectangle((13, 13, 33, 17), fill=(56, 50, 54))
        for x in (16, 25):
            d.rectangle((x, 12, x + 5, 18), fill=gold2)
            d.rectangle((x + 1, 13, x + 4, 17), fill=(250, 150, 70))
            d.point((x + 1, 13), fill=(255, 230, 180))
    if suit == 1 and kind == 0:                    # a headset
        d.arc((11, 6, 35, 30), 180, 360, fill=(70, 74, 86), width=2)
        d.rectangle((10, 20, 13, 27), fill=(70, 74, 86))
        d.line((12, 27, 18, 32), fill=(70, 74, 86))
        d.point((19, 32), fill=lit)
    if suit == 2 and kind in (0, 2):               # a patch and a scar
        d.rectangle((25, 21, 30, 26), fill=(30, 28, 34))
        d.line((14, 18, 32, 24), fill=(30, 28, 34))
        d.line((17, 26, 18, 30), fill=mix(shade, (150, 40, 40), .4))
    if suit == 3 and kind == 0:                    # a flight helmet
        d.rounded_rectangle((11, 6, 35, 20), 8, fill=mix(ink, (230, 230, 240), .5))
        d.rectangle((11, 15, 14, 29), fill=mix(ink, (230, 230, 240), .5))
        d.rectangle((32, 15, 35, 29), fill=ink)
        d.rectangle((14, 14, 32, 18), fill=(30, 40, 64))
        d.line((16, 15, 24, 15), fill=(120, 210, 236))
        d.line((23, 6, 23, 12), fill=lit)
    if kind == 1:                                  # a peaked cap
        cap = mix(coat, (255, 255, 255), .1)
        d.polygon([(9, 9), (14, 3), (32, 3), (37, 9), (34, 13), (12, 13)], fill=cap)
        d.polygon([(28, 3), (32, 3), (37, 9), (34, 13), (28, 13)], fill=coat2)
        d.rectangle((13, 13, 33, 15), fill=ink)
        d.line((13, 13, 33, 13), fill=gold)
        d.polygon([(13, 16), (33, 16), (30, 19), (16, 19)], fill=(24, 24, 34))
        d.line((16, 17, 24, 17), fill=(84, 88, 108))
        d.rectangle((21, 6, 25, 11), fill=gold)
        d.point((23, 8), fill=lit)
    if kind == 2:                                  # a command crown: a ring with points
        for i, x in enumerate((13, 18, 23, 28, 33)):
            h = (8, 5, 2, 5, 8)[i]
            d.line((x, h, x, 12), fill=gold)
            d.point((x, h), fill=(255, 240, 190))
        d.rectangle((13, 9, 33, 13), fill=gold)
        d.line((13, 13, 33, 13), fill=gold2)
        for x in (17, 23, 29):
            d.rectangle((x, 10, x + 1, 11), fill=lit if x == 23 else dark)
    # a dark line round all of it
    a = np.array(im)
    m = a[..., 3] > 0
    p = np.pad(m, 1)
    ring = (p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]) & ~m
    a[ring] = mix(dark, (20, 16, 24), .6) + (255,)
    return a


def system(suit, n):
    """The ship system a suit stands for, as a faint print: (x, y) mask n x n."""
    im = Image.new("L", (n, n))
    d = ImageDraw.Draw(im)
    c = n // 2
    if suit == 0:                                  # a reactor: a core in its rings
        d.ellipse((3, 3, n - 4, n - 4), outline=255, width=2)
        d.ellipse((c - 5, c - 5, c + 4, c + 4), fill=255)
        for i in range(6):
            t = i * math.pi / 3 + .52
            d.line((c + 8 * math.cos(t), c + 8 * math.sin(t), c + (c - 4) * math.cos(t), c + (c - 4) * math.sin(t)), fill=255, width=2)
    elif suit == 1:                                # a shield
        d.polygon([(4, 6), (c, 2), (n - 5, 6), (n - 6, c + 3), (c, n - 3), (5, c + 3)], outline=255, width=2)
        d.polygon([(10, 11), (c, 8), (n - 11, 11), (n - 12, c + 1), (c, n - 10), (11, c + 1)], fill=255)
    elif suit == 2:                                # a gun sight
        d.ellipse((5, 5, n - 6, n - 6), outline=255, width=2)
        for q in ((c - 1, 0, c, 10), (c - 1, n - 11, c, n - 1), (0, c - 1, 10, c), (n - 11, c - 1, n - 1, c)):
            d.rectangle(q, fill=255)
        d.rectangle((c - 2, c - 2, c + 1, c + 1), fill=255)
    else:                                          # an engine and its flame
        d.polygon([(c - 5, 2), (c + 4, 2), (c + 9, c - 2), (c - 10, c - 2)], fill=255)
        for q in ((0, n - 2, 5), (-7, n - 9, 2), (7, n - 9, 2)):
            d.polygon([(c + q[0] - q[2], c + 1), (c + q[0] + q[2], c + 1), (c + q[0], q[1])], fill=255)
    return np.array(im) > 0


PIPS = {2: [(1, 0), (1, 6)], 3: [(1, 0), (1, 3), (1, 6)], 4: [(0, 0), (2, 0), (0, 6), (2, 6)]}
PIPS[5] = PIPS[4] + [(1, 3)]
PIPS[6] = PIPS[4] + [(0, 3), (2, 3)]
PIPS[7] = PIPS[6] + [(1, 1.5)]
PIPS[8] = PIPS[7] + [(1, 4.5)]
PIPS[9] = [(i, j) for i in (0, 2) for j in (0, 2, 4, 6)] + [(1, 3)]
PIPS[10] = PIPS[9][:8] + [(1, 1), (1, 5)]


def face(suit, r):
    a = blank(FACE, LITE, EDGE, LOW)
    ink = INK[suit]
    if r >= 9:
        a[4:H - 5, 17:W - 4, :3] = mix(FACE, ink[1], .22)
        a[4:H - 5, 17, :3] = a[4:H - 5, W - 5, :3] = ink[2]
        a[4, 17:W - 4, :3] = a[H - 6, 17:W - 4, :3] = ink[2]
    # the system, printed faintly
    n = 36
    m = system(suit, n)
    y, x = np.nonzero(m)
    ox, oy = 22, 28 if r < 9 or r == 12 else 12
    if r < 9:
        pass
    else:
        a[y + oy, x + ox, :3] = mix(FACE, ink[1], .5)
    g = np.array([[int(c) for c in row] for row in FONT[RANKS[r]]])
    g = np.kron(g, np.ones((2, 2), int))
    put(a, g, 2 if r == 8 else 4, 5, ink)
    put(a, shape(suit, 11), 3, 22, ink)
    if r < 9:
        s = shape(suit, 11)
        for i, j in PIPS[r + 2]:
            q = s if j <= 3 else s[::-1]
            put(a, q, 19 + int(14 * i), 6 + int(round(11.4 * j)), ink)
    elif r == 12:
        put(a, shape(suit, 35), 23, 28, ink)
        for x in (26, 40, 54):
            put(a, shape(suit, 5), x - 2, 10, ink)
            put(a, shape(suit, 5)[::-1], x - 2, H - 16, ink)
    else:
        p = person(suit, r - 9)
        h, w = p.shape[:2]
        w2 = min(w, W - 6 - 18)
        off = (w - w2) // 2
        p = p[:, off:off + w2]
        m = p[..., 3] > 0
        a[H - 6 - h:H - 6, 18:18 + w2][m] = p[m]
        for i in range(r - 8):                     # stripes of rank
            a[H - 14 - i * 4:H - 12 - i * 4, 4:14, :3] = (206, 150, 44)
            a[H - 12 - i * 4, 4:14, :3] = (128, 84, 28)
    wear(a, suit * 13 + r)
    return a


def back():
    a = blank((30, 40, 62), (84, 108, 136), (18, 24, 40), (8, 12, 22))
    im = Image.fromarray(a)
    d = ImageDraw.Draw(im)
    amber, teal, dim = (232, 166, 66, 255), (64, 150, 158, 255), (46, 62, 92, 255)
    d.rectangle((4, 4, W - 5, H - 5), outline=amber)
    d.rectangle((6, 6, W - 7, H - 7), outline=dim)
    for y in range(8, H - 8):
        for x in range(8, W - 8):
            if (x + y) % 8 == 0 or (x - y) % 8 == 0:
                d.point((x, y), fill=(38, 50, 78, 255))
    cx, cy = W // 2, H // 2
    # two ships side on to one another, firing: the game's own mark
    d.ellipse((cx - 20, cy - 20, cx + 19, cy + 19), fill=(24, 32, 52, 255), outline=amber)
    d.ellipse((cx - 17, cy - 17, cx + 16, cy + 16), outline=dim)
    for s, col in ((-1, teal), (1, amber)):
        x = cx + s * 9
        d.polygon([(x, cy - 12 * -s), (x - 3, cy + 6 * -s), (x + 3, cy + 6 * -s)], fill=col)
        d.rectangle((x - 3, cy - 5, x + 3, cy + 6), fill=col)
        d.line((x, cy - 4, x, cy + 5), fill=(240, 240, 230, 255))
    for y in (-4, 1, 6):
        d.line((cx - 4, cy + y, cx + 3, cy + y), fill=(255, 236, 170, 255))
    for x, y in ((9, 9), (W - 11, 9), (9, H - 11), (W - 11, H - 11)):
        d.rectangle((x, y, x + 1, y + 1), fill=amber)
    return np.array(im)


def more_back(kind):
    """The backs you earn with a collection (album.gd BACKS), in its order."""
    G = {"ore": ((58, 40, 22), (120, 88, 48), (236, 170, 60, 255), (98, 66, 34, 255)),
         "raider": ((34, 14, 18), (92, 40, 44), (226, 70, 66, 255), (74, 26, 32, 255)),
         "navy": ((214, 206, 184), (246, 240, 224), (176, 128, 44, 255), (186, 176, 150, 255)),
         "brood": ((70, 10, 26), (140, 34, 54), (250, 120, 150, 255), (110, 20, 42, 255)),
         "nebula": ((26, 18, 54), (78, 58, 128), (190, 160, 255, 255), (52, 38, 96, 255)),
         "gold": ((150, 104, 28), (240, 200, 104), (255, 236, 168, 255), (118, 78, 18, 255))}[kind]
    ground, light, line, dim = G
    a = blank(ground, light, tuple(c // 2 for c in ground), tuple(c // 4 for c in ground))
    im = Image.fromarray(a)
    d = ImageDraw.Draw(im)
    rng = np.random.default_rng(len(kind) * 31 + ord(kind[0]))
    if kind == "nebula":
        px = np.array(im)
        yy, xx = np.mgrid[0:H, 0:W]
        for cx, cy, r, col in ((16, 24, 30, (190, 60, 170)), (50, 62, 34, (40, 120, 210)), (36, 40, 20, (240, 140, 200))):
            g = np.clip(1 - np.hypot(xx - cx, yy - cy) / r, 0, 1)[..., None] * 0.6
            g = np.round(g * 6) / 6
            px[7:H - 7, 7:W - 7, :3] = (px[:H, :W, :3] * (1 - g) + np.array(col) * g)[7:H - 7, 7:W - 7]
        im = Image.fromarray(px)
        d = ImageDraw.Draw(im)
        for _ in range(46):
            c = int(rng.integers(150, 255))
            d.point((int(rng.integers(8, W - 8)), int(rng.integers(8, H - 8))), fill=(c, c, 255, 255))
    d.rectangle((4, 4, W - 5, H - 5), outline=line)
    d.rectangle((6, 6, W - 7, H - 7), outline=dim)
    if kind != "nebula":
        for y in range(8, H - 8):
            for x in range(8, W - 8):
                on = {"ore": (x // 4 + y // 4) % 2 == 0 and (x % 4 in (1, 2)) and y % 4 == 1,
                      "raider": (x + y) % 10 < 2, "navy": (abs(x - W // 2) + y) % 12 < 2,
                      "brood": (x * x // 9 + y * 3) % 17 < 3,
                      "gold": (x + y) % 6 == 0 or (x - y) % 6 == 0}[kind]
                if on:
                    d.point((x, y), fill=dim)
    cx, cy = W // 2, H // 2
    d.ellipse((cx - 20, cy - 20, cx + 19, cy + 19), fill=tuple(int(c * 0.6) for c in ground) + (255,), outline=line)
    white = (250, 246, 232, 255)
    if kind == "ore":                     # a cut stone
        d.polygon([(cx, cy - 14), (cx + 11, cy - 4), (cx, cy + 14), (cx - 11, cy - 4)], fill=line)
        d.polygon([(cx, cy - 14), (cx, cy + 14), (cx - 11, cy - 4)], fill=(255, 214, 120, 255))
        d.line((cx - 11, cy - 4, cx + 11, cy - 4), fill=(150, 96, 28, 255))
        d.line((cx - 4, cy - 4, cx, cy + 14), fill=white)
    elif kind == "raider":                # two blades crossed
        for s in (-1, 1):
            for o in range(3):
                d.line((cx - s * 12 + o, cy + 12, cx + s * 10 + o, cy - 13), fill=line if o < 2 else white)
            d.line((cx - s * 13, cy + 5, cx - s * 5, cy + 11), fill=(236, 190, 96, 255), width=2)
    elif kind == "navy":                  # a star of eight over chevrons
        for i in range(8):
            t = np.pi * i / 4
            n = 14 if i % 2 == 0 else 8
            p = [(cx + n * np.sin(t), cy - 2 - n * np.cos(t)), (cx + 3 * np.sin(t + 0.6), cy - 2 - 3 * np.cos(t + 0.6)), (cx + 3 * np.sin(t - 0.6), cy - 2 - 3 * np.cos(t - 0.6))]
            d.polygon(p, fill=line if i % 2 == 0 else white)
    elif kind == "brood":                 # the flower on their hulls
        for i in range(6):
            t = np.pi * i / 3
            x, y = cx + 9 * np.sin(t), cy - 9 * np.cos(t)
            d.ellipse((x - 5, y - 5, x + 4, y + 4), fill=line)
            d.ellipse((x - 2, y - 2, x + 1, y + 1), fill=(255, 196, 210, 255))
        d.ellipse((cx - 4, cy - 4, cx + 3, cy + 3), fill=(255, 226, 120, 255))
    elif kind == "nebula":                # a world with a ring
        d.ellipse((cx - 9, cy - 9, cx + 8, cy + 8), fill=(110, 90, 220, 255))
        d.ellipse((cx - 9, cy - 9, cx + 3, cy + 3), fill=(160, 140, 250, 255))
        d.arc((cx - 17, cy - 6, cx + 16, cy + 5), 160, 380, fill=white)
        d.arc((cx - 16, cy - 5, cx + 15, cy + 4), 160, 380, fill=line)
    else:                                 # a crown
        d.polygon([(cx - 13, cy + 9), (cx - 14, cy - 8), (cx - 6, cy), (cx, cy - 13), (cx + 6, cy), (cx + 14, cy - 8), (cx + 13, cy + 9)], fill=(255, 220, 120, 255))
        d.rectangle((cx - 13, cy + 7, cx + 13, cy + 10), fill=white)
        for x in (-8, 0, 8):
            d.rectangle((cx + x - 1, cy + 3, cx + x, cy + 4), fill=(200, 50, 60, 255))
    for x, y in ((9, 9), (W - 11, 9), (9, H - 11), (W - 11, H - 11)):
        d.rectangle((x, y, x + 1, y + 1), fill=line)
    return np.array(im)


BACKS = ("ore", "raider", "navy", "brood", "nebula", "gold")


def main():
    a = np.zeros((5 * (H + SIDE), 13 * W, 4), np.uint8)
    for s in range(4):
        for r in range(13):
            a[s * (H + SIDE):(s + 1) * (H + SIDE), r * W:(r + 1) * W] = face(s, r)
    a[4 * (H + SIDE):, :W] = back()
    x = W                                          # and the signs alone: 11, 15 and 23 px
    for s in range(4):
        for n, y in ((9, 0), (13, 12), (23, 28)):
            put(b := a[4 * (H + SIDE) + y:4 * (H + SIDE) + y + n, x + s * 24:x + s * 24 + n], o := shape(s, n), 0, 0, INK[s])
            b[o > 0, 3] = 255
    for i, k in enumerate(BACKS):                  # from the fourth place on: card.gd BACK_AT
        a[4 * (H + SIDE):, (3 + i) * W:(4 + i) * W] = more_back(k)
    out = sys.argv[1] if len(sys.argv) > 1 else OUT
    Image.fromarray(a).save(out)


if __name__ == "__main__":
    main()
