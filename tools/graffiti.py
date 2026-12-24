#!/usr/bin/env python3
"""Painted graffiti: spray-can pieces, murals of the story's people, stencils
and marker scrawls, many in paint that glows. Hung on walls (or laid on the
ground) by godot/src/art/banners.gd like the posters, but with no sheet: the
wall shows round the paint.

    python3 tools/graffiti.py [name ...]

Writes godot/assets/posters/graf_<who>_<n>.webp; who sprays it: any, concord
(against the Concord, in its own streets), rust (Clan country), outlaw. Needs
pillow and numpy only. Lettering: tools/fonts.
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import letters as L  # noqa: E402
import spray as S  # noqa: E402

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "godot", "assets", "posters")
FONTS = os.path.join(ROOT, "tools", "fonts")
UP = 2                           # painted at twice the size
CAN = {"pink": (255, 60, 170), "cyan": (40, 230, 255), "lime": (150, 255, 70), "yellow": (255, 224, 60), "orange": (255, 130, 40), "red": (255, 44, 60), "violet": (160, 80, 255),
       "white": (246, 246, 250), "navy": (24, 22, 66), "black": (14, 12, 20), "teal": (20, 170, 170), "cream": (255, 236, 200), "blue": (50, 110, 255), "plum": (92, 20, 96)}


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


def fade(size, cols):
    """Colours blended down the sheet."""
    w, h = size
    t = np.linspace(0, len(cols) - 1, h)
    a = np.array([CAN[c] for c in cols], np.float32)
    i = np.clip(t.astype(int), 0, len(cols) - 2) if len(cols) > 1 else np.zeros(h, int)
    k = (t - i)[:, None]
    row = a[i] * (1 - k) + a[np.minimum(i + 1, len(cols) - 1)] * k
    return Image.fromarray(np.repeat(row[:, None], w, 1).astype(np.uint8), "RGB")


def glow(im, mask, col, r=26, k=0.8):
    """Paint that gives light: a haze of its colour on the wall round it."""
    m = mask.resize((mask.width // 4, mask.height // 4)).filter(ImageFilter.GaussianBlur(r / 4)).resize(mask.size, Image.BILINEAR)
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    out.alpha_composite(flat(m.point(lambda v: int(v * k)), col))
    out.alpha_composite(im)
    return out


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


def finish(im, sd, worn=0.35):
    """The wall coming through, and nothing wasted round it."""
    w, h = im.size
    n = noise(w, h, 5, sd) * 0.55 + noise(w, h, 38, sd + 1) * 0.45
    a = np.asarray(im).copy()
    a[..., 3] = (a[..., 3] * np.clip(1.12 - np.clip((n - 0.62) * 3.2, 0, 1) * worn, 0, 1)).astype(np.uint8)
    im = Image.fromarray(a, "RGBA")
    im = im.crop(im.getchannel("A").point(lambda v: 255 if v > 6 else 0).getbbox())
    return im.resize((im.width // UP, im.height // UP), Image.LANCZOS)


def splat(size, box, col, sd, n=26):
    """A cloud of paint behind a piece, with flecks."""
    rng = np.random.default_rng(sd)
    m = Image.new("L", size, 0)
    dr = ImageDraw.Draw(m)
    x0, y0, x1, y1 = box
    for _ in range(n):
        x, y, r = rng.uniform(x0, x1), rng.uniform(y0 + (y1 - y0) * 0.2, y1 - (y1 - y0) * 0.1), rng.uniform(0.18, 0.42) * (y1 - y0)
        dr.ellipse([x - r * 1.3, y - r, x + r * 1.3, y + r], fill=210)
    m = m.filter(ImageFilter.GaussianBlur(9))
    dr = ImageDraw.Draw(m)
    for _ in range(90):
        x, y, r = rng.uniform(x0 - 70, x1 + 70), rng.uniform(y0 - 40, y1 + 40), rng.uniform(1, 6)
        dr.ellipse([x - r, y - r, x + r, y + r], fill=230)
    return flat(m, col)


def piece(text, cols, line="black", halo="white", cloud=None, sd=1, face="bangers", lit=True):
    """A piece: fat letters jostling, blended fill, bubbles, a deep block
    shadow, an outline and a halo."""
    def f():
        S = 300
        fnt = font(face, S)
        rng = np.random.default_rng(sd)
        W, H = int(sum(fnt.getlength(c) for c in text) * 1.25) + 420, S + 330
        full = Image.new("L", (W, H), 0)
        each = []
        x = 120.0
        for i, c in enumerate(text):
            if c == " ":
                x += S * 0.2
                continue
            s = int(S * rng.uniform(0.94, 1.14))
            g = font(face, s)
            bb = g.getbbox(c)
            lay = Image.new("L", (s * 2, s * 2), 0)
            ImageDraw.Draw(lay).text((s // 2 - bb[0], s // 2 - bb[1]), c, font=g, fill=255, stroke_width=7)
            lay = lay.rotate(rng.uniform(-9, 9), Image.BICUBIC)
            m = Image.new("L", (W, H), 0)
            m.paste(lay, (int(x) - s // 2, int(120 + rng.uniform(-16, 26)) - s // 2))
            each.append(m)
            full = Image.fromarray(np.maximum(np.asarray(full), np.asarray(m)), "L")
            x += (bb[2] - bb[0]) * 0.93 + 8
        grow = lambda m, n: m.filter(ImageFilter.MaxFilter(n))
        im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        if cloud:
            im.alpha_composite(splat((W, H), full.getbbox(), CAN[cloud], sd))
        rim = grow(full, 41).filter(ImageFilter.GaussianBlur(2))
        im.alpha_composite(flat(rim, CAN[halo]))
        deep = np.zeros((H, W), np.uint8)
        thick = np.asarray(grow(full, 17))
        for k in range(0, 34, 2):
            deep = np.maximum(deep, np.roll(np.roll(thick, k, 0), -int(k * 0.8), 1))
        deep = drips(Image.fromarray(deep, "L"), 9, sd)
        im.alpha_composite(flat(deep, CAN[line]))
        fill = fade((W, 420), cols).resize((W, H)).convert("RGBA")
        for m in each:                        # each letter over the last, its own outline round it
            im.alpha_composite(flat(grow(m, 17), CAN[line]))
            lay = fill.copy()
            n = noise(W, H, 60, sd + 3)
            spots = Image.new("L", (W, H), 0)
            dr = ImageDraw.Draw(spots)
            for _ in range(46):
                a, b, r = rng.uniform(0, W), rng.uniform(H * 0.4, H * 0.75), rng.uniform(5, 22)
                dr.ellipse([a - r, b - r, a + r, b + r], fill=100)
            lay.alpha_composite(flat(spots, CAN["white"]))
            lay = Image.fromarray(np.clip(np.asarray(lay).astype(np.float32) * np.concatenate([np.repeat((0.86 + 0.3 * n)[..., None], 3, 2), np.ones((H, W, 1))], 2), 0, 255).astype(np.uint8), "RGBA")
            lay.putalpha(m)
            im.alpha_composite(lay)
            up = np.asarray(m).astype(int) - np.asarray(Image.fromarray(np.roll(np.roll(np.asarray(m), 11, 0), 8, 1))).astype(int)      # a shine along the upper left
            im.alpha_composite(flat(Image.fromarray((np.clip(up, 0, 255) * 0.85).astype(np.uint8), "L"), CAN["white"]))
        if lit:
            im = glow(im, rim, CAN[cols[0]], 60, 0.75)
        return finish(im, sd)
    return f


def scrawl(text, col, sd=1, face="permanent-marker", lit=False):
    """A line in one go, off the level, with an underline and runs."""
    def f():
        fnt = font(face, 150)
        lines = text.split("|")
        long = int(max(fnt.getlength(t) for t in lines))
        W = int(long * 1.1) + 320
        H = 190 * len(lines) + 260
        m = Image.new("L", (W, H), 0)
        dr = ImageDraw.Draw(m)
        rng = np.random.default_rng(sd)
        for i, t in enumerate(lines):
            dr.text((110 + rng.uniform(-20, 40) * i, 60 + i * 175), t, font=fnt, fill=255)
        y = 60 + len(lines) * 175 + 26
        pts = [(110 + long * k / 12, y + 9 * math.sin(k * 0.9 + sd) - k) for k in range(13)]
        dr.line(pts, fill=255, width=11, joint="curve")
        m = drips(m, 7, sd, 80).rotate(rng.uniform(2, 5), Image.BICUBIC, expand=True)
        im = Image.new("RGBA", m.size, (0, 0, 0, 0))
        soft = m.filter(ImageFilter.GaussianBlur(5)).point(lambda v: int(v * 0.5))
        im.alpha_composite(flat(soft, CAN[col]))
        im.alpha_composite(flat(m, CAN[col]))
        if lit:
            im = glow(im, m, CAN[col], 34, 0.9)
        return finish(im, sd)
    return f


def mural(who, cols, words="", sd=1, tint=("pink", "cyan")):
    """A big face in four sprayed tones cut like a stencil, on a cloud of
    colour, a ring of glowing paint behind the head."""
    def f():
        p = Image.open(os.path.join(ROOT, "godot", "assets", "cast", who + ".png")).convert("RGBA")
        p = p.crop(p.getbbox())
        s = 900 / p.height
        p = p.resize((int(p.width * s), 900), Image.LANCZOS).filter(ImageFilter.MedianFilter(9))
        W, H = p.width + 700, 1330
        al = Image.new("L", (W, H), 0)
        al.paste(p.getchannel("A"), (350, 160))
        lum = Image.new("L", (W, H), 0)
        lum.paste(p.convert("L"), (350, 160))
        g = np.asarray(lum.filter(ImageFilter.GaussianBlur(3))).astype(np.float32)
        A = np.asarray(al) > 128
        cuts = np.quantile(g[A], [0.22, 0.5, 0.78])
        im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        im.alpha_composite(splat((W, H), (300, 300, W - 300, 960), CAN[tint[0]], sd, 34))
        ring = Image.new("L", (W, H), 0)
        cx, cy, r = W / 2, 520, p.width * 0.62
        ImageDraw.Draw(ring).ellipse([cx - r, cy - r, cx + r, cy + r], outline=255, width=26)
        ring = drips(ring, 6, sd + 2, 130)
        im = Image.alpha_composite(im, glow(flat(ring, CAN[tint[1]]), ring, CAN[tint[1]], 60, 0.9))
        body = np.zeros((H, W, 4), np.uint8)
        for k in range(4):
            q = A & (g >= (0 if k == 0 else cuts[k - 1]))
            body[q] = (*CAN[cols[k]], 255)
        edge = Image.fromarray((A * 255).astype(np.uint8), "L")
        out = drips(edge.filter(ImageFilter.MaxFilter(19)), 10, sd, 150)
        im.alpha_composite(flat(out, CAN[cols[0]]))
        im.alpha_composite(Image.fromarray(body, "RGBA"))
        if words:
            fnt = font("bangers", 190)
            bb = fnt.getbbox(words)
            x, y = W / 2 - (bb[0] + bb[2]) / 2, 1000
            m = Image.new("L", (W, H), 0)
            ImageDraw.Draw(m).text((x, y), words, font=fnt, fill=255, stroke_width=20)
            im.alpha_composite(flat(drips(m, 6, sd + 5, 70), CAN["black"]))
            m = Image.new("L", (W, H), 0)
            ImageDraw.Draw(m).text((x, y), words, font=fnt, fill=255)
            lay = fade((W, H), [tint[1], tint[1], tint[0]]).convert("RGBA")
            lay.putalpha(m)
            im.alpha_composite(lay)
        return finish(im, sd, 0.3)
    return f


def stencil(hull, col, words, sd=1, under="white"):
    """A ship cut out of card and sprayed through, words under it."""
    def f():
        import importlib
        sys.path.insert(0, os.path.join(ROOT, "art", "voxel", "pipeline"))
        V = importlib.import_module("voxlib")
        g = V.read_vox(os.path.join(ROOT, "art", "voxel", "source", "vx_ship_%s.vox" % hull))
        up = np.where(g.any(2), g.shape[2] - np.argmax((g > 0)[:, :, ::-1], 2), 0)
        up = np.rot90(up, 1)
        k = 700 / max(up.shape)
        im = Image.fromarray((up / up.max() * 255).astype(np.uint8), "L").resize((int(up.shape[1] * k), int(up.shape[0] * k)), Image.LANCZOS)
        fnt = font("permanent-marker", 130)
        bb = fnt.getbbox(words)
        W, H = max(im.width, bb[2]) + 300, im.height + 470
        x0 = (W - im.width) // 2
        lum = np.zeros((H, W), np.float32)
        lum[110:110 + im.height, x0:x0 + im.width] = np.asarray(im)
        on = lum > 12
        m = Image.fromarray(((on & (lum < np.quantile(lum[on], 0.62))) * 255).astype(np.uint8), "L").filter(ImageFilter.MedianFilter(5))
        body = Image.fromarray((on * 255).astype(np.uint8), "L").filter(ImageFilter.MaxFilter(9))
        out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        mist = body.filter(ImageFilter.GaussianBlur(26)).point(lambda v: int(v * 0.6))
        out.alpha_composite(flat(mist, CAN[col]))
        out.alpha_composite(flat(drips(body, 6, sd, 90), CAN["black"]))
        out.alpha_composite(flat(m, CAN[col]))
        t = Image.new("L", (W, H), 0)
        ImageDraw.Draw(t).text((W / 2 - (bb[0] + bb[2]) / 2, im.height + 150), words, font=fnt, fill=255)
        out.alpha_composite(glow(flat(t, CAN[under]), t, CAN[col], 30, 0.9))
        return finish(out, sd)
    return f


# ------------------------------------------- street pieces (spray.py, letters.py)

CAST = os.path.join(ROOT, "art", "brand", "graffiti", "")      # portraits four times the size: godot/tools/cast_portraits.gd, BIG=4 OUT=art/brand/graffiti
CUT_LAMP = [(0, 0), (222, 0), (235, 88), (205, 120), (190, 165), (185, 470), (100, 540), (100, 768), (0, 768)]
T = L.tag


def drift():
    """Wildstyle, long."""
    w = S.Wall(1900, 700, 3)
    T(w, "KESH", 60, 270, 170, "steel", k=0.7)
    T(w, "58", 1600, 220, 150, "violet", k=0.75)
    L.wild(w, "DRIFT", 300, 540, 360, ("yellow", "orange", "pink", "violet"), "black", "blue", "white", arrows=((0, 1, 0), (4, 0, -1), (2, 0, 0)), cloud="teal")
    T(w, "PIP", 1500, 610, 110, "white", extra="crown")
    T(w, "OMEN", 90, 610, 100, "lime", marker=True)
    return w.done(size=1024)


def nova():
    """A throw-up in two colours."""
    w = S.Wall(1650, 680, 5)
    T(w, "VOX", 60, 220, 190, "red", k=0.8)
    L.buff(w, 1250, 200, 520, 240, (96, 92, 110))
    L.throw(w, "NOVA", 190, 540, 380, "cyan", "navy", outer="pink", second="violet")
    T(w, "RATS", 1150, 200, 130, "yellow", extra="star")
    T(w, "KESH", 1130, 650, 110, "white", marker=True, extra="halo")
    return w.done()


def void():
    """A silver throw-up."""
    w = S.Wall(1700, 640, 6)
    T(w, "MOTH", 1080, 240, 180, "pink", k=0.8)
    T(w, "RATS", 40, 560, 140, "teal", k=0.8)
    L.throw(w, "VOID", 190, 520, 380, (196, 202, 214), "black", deep="red", shine="white", gaps=0.9, drip=14, fat=0.19, gap=0.1)
    T(w, "PIP", 60, 200, 110, "orange", marker=True)
    T(w, "58 CREW", 1050, 630, 90, "lime", extra="arrow")
    return w.done()


def kepler():
    """Wildstyle: COMET."""
    w = S.Wall(2100, 760, 17)
    T(w, "VOX", 1760, 300, 180, "orange", k=0.8)
    L.wild(
        w, "COMET", 300, 560, 360, ("lime", "teal", "cyan", "lime"), "black", "plum", "yellow", arrows=((0, 0, -1), (4, 0, 0), (4, 0, -1), (2, 0, 0)), cloud="violet", bars=2, tilt=9, gap=-0.1, to=1620
    )
    T(w, "NOVA", 60, 640, 110, "pink")
    T(w, "KESH", 1560, 650, 110, "white", marker=True, extra="quotes")
    return w.done(size=1024)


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


def tolls():
    """Wildstyle against the gate tolls."""
    w = S.Wall(2300, 760, 31)
    T(w, "KESH", 60, 260, 170, "steel", k=0.7)
    L.buff(w, 1900, 300, 520, 320, (100, 92, 104))
    L.wild(w, "NO TOLLS", 260, 550, 360, ("white", "yellow", "orange", "red"), "black", "blood", "cyan", arrows=((0, 0, 0), (6, 0, -1), (2, 0, 0)), cloud="navy", bars=2, gap=-0.12, to=1960)
    T(w, "BREAK THE GATE", 1130, 735, 110, "white", r=8, gap=0.04, climb=0.01, to=2000)
    T(w, "RATS", 70, 660, 110, "lime", marker=True)
    return w.done(size=1024)


def senate():
    """A mouth with a world in it."""
    w = S.Wall(1500, 1060, 6)
    T(w, "VOX", 40, 260, 210, "teal", k=0.75)
    T(w, "MOTH", 1060, 900, 170, "violet", k=0.75)
    X, Y = 750, 560

    def lump(pts):
        return w.poly(S.curve([(X + a, Y + b) for a, b in pts]))

    lips = lump([(-520, -20), (-310, -225), (-100, -275), (0, -225), (100, -275), (310, -225), (520, -20), (330, 240), (0, 310), (-330, 240)])
    hole = lump([(-420, -20), (-230, -140), (0, -150), (230, -140), (420, -20), (240, 150), (0, 190), (-240, 150)])
    c2 = S.cloudy(w.w, w.h, 120, 8)
    w.put(L.rough(w, lips, 3), S.blend(("pink", "red", "blood"), (w.yy - Y + 300) / 600 + (c2 - 0.5) * 0.6), 0.95)
    w.runs(lips, "red", 12, 230, (5, 11))
    w.put(L.rough(w, hole, 2, 3), "black", 0.96)
    pl = w.disc(X, Y + 10, 150)
    w.put(L.rough(w, pl, 2, 4), S.blend(("cyan", "blue"), (w.yy - Y + 140) / 280 + (c2 - 0.5)), 0.95)
    w.put(L.rough(w, pl, 2, 4) * (S.cloudy(w.w, w.h, 90, 3) > 0.55), "lime", 0.9)
    for up in (1, 0):
        for i in range(8):
            x = -370 + i * 740 / 7
            u = x / 420
            y = (-148 + 135 * u * u) if up else (188 - 175 * u * u)
            t = 106 * (1 - 0.3 * abs(u))
            q = (140 - 45 * abs(u)) if up else -(108 - 35 * abs(u))
            th = lump([(x - t / 2, y), (x + t / 2, y), (x + t * 0.42, y + q * 0.8), (x, y + q), (x - t * 0.42, y + q * 0.8)])
            gold = (up, i) in ((1, 2), (0, 5), (1, 6))
            w.put(L.rough(w, th, 1.6, i), "yellow" if gold else "cream", 0.97)
            w.put(L.ring(w, L.signed(th), 0, 5, i + up * 9), "black", 0.96)
    D = L.signed(lips)
    w.put(L.ring(w, D, 0, 10, 1), "black", 0.97)
    w.put(L.ring(w, L.signed(hole), 0, 8, 2), "black", 0.97)
    w.put(L.ring(w, D, -32, 7, 3), "white", 0.9)
    gy, gx = np.gradient(L.nd.gaussian_filter(D, 3))
    w.put(L.ring(w, D, 34, 8, 5) * S.step(gy * 0.8 + gx * 0.5, 0.6, 0.85) * (c2 > 0.42), "white", 0.92)
    T(w, "THE SENATE", 170, 235, 210, "white", r=14, under=False, drip=10, long=150, slant=0.08, to=1330, gap=0.1, climb=0.0)
    T(w, "EATS FIRST", 240, 1010, 200, "yellow", r=14, under=True, drip=12, long=120, slant=0.08, to=1270, gap=0.1, climb=0.0)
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
    c2 = S.cloudy(w.w, w.h, 110, 8)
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
            w.put(L.ring(w, L.signed(f), 0, 9), "black", 0.96)
    P = [(-235, 150), (-275, -60), (-135, 45), (-85, -135), (0, 30), (95, -150), (140, 45), (275, -75), (235, 150)]
    cr = w.poly([(X + x, Y + 80 + y) for x, y in P])
    w.put(L.rough(w, cr, 2, 7), S.blend(("cream", "yellow", "gold"), (w.yy - Y + 60) / 290 + (c2 - 0.5) * 0.5), 0.97)
    D = L.signed(cr)
    w.put(L.ring(w, D, 0, 10, 2), "black", 0.97)
    w.put(L.ring(w, D, 24, 4, 3) * (c2 > 0.45), "white", 0.9)
    for x, y in P[1:8:2]:
        d = w.disc(X + x, Y + 72 + y, 27)
        w.put(L.rough(w, d, 2, int(x) % 9), "red")
        w.put(L.ring(w, L.signed(d), 0, 7, int(x) % 7), "black")
    L.can_line(w, [np.array([(X - 215, Y + 185), (X, Y + 195), (X + 220, Y + 180)])], "black", 8, drip=3)
    L.throw(w, "ONE CLAN", 70, 1060, 290, "yellow", "black", second="red", deep="blood", drip=12, to=1440, fat=0.175, gap=0.06)
    T(w, "MANY FIRES", 960, 190, 110, "white", marker=True, to=1470)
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


def soil():
    """The colonies: what grows there, and whose it is."""
    w = S.Wall(2000, 860, 22)
    T(w, "KESH", 60, 280, 190, "violet", k=0.75)
    L.buff(w, 1600, 260, 560, 300, (100, 92, 104))
    for i, (n, x, h) in enumerate((("fl_bloom", 400, 360), ("fl_shroom", 760, 360), ("fl_bloom", 1130, 360), ("fl_lumen", 1480, 430))):
        L.stencil(w, S.model(n, h, 20 + i * 50, 10), x, 300, ("black", ("pink", "orange", "yellow", "cyan")[i], "cream"), mist=("pink", "orange", "yellow", "cyan")[i], card=12, levels=(0.42, 0.82))
    L.throw(w, "OUR SOIL", 170, 790, 310, "lime", "black", second="green", outer="yellow", drip=14, to=1640, fat=0.19)
    T(w, "OUR SAY", 1480, 480, 190, "white", r=12, extra="crown", to=2080, gap=0.06)
    return w.done(size=1024)


NEW = {"any": [drift, nova, tags, void, cats, kepler], "concord": [soil, senate, haul, tolls], "rust": [clan], "outlaw": [knows]}


PIECES = {
    "any": [piece("DRIFT", ("pink", "orange", "yellow"), "navy", "white", "violet", 3), piece("VOID", ("cyan", "blue", "violet"), "black", "cyan", "plum", 5),
            piece("KEPLR", ("lime", "teal", "blue"), "navy", "white", None, 8), piece("ZERO G", ("white", "cyan", "blue"), "navy", "pink", None, 12),
            piece("LOST KIDS", ("yellow", "orange", "red"), "black", "white", "teal", 15), piece("LOOK UP", ("violet", "pink", "orange"), "black", "yellow", None, 19),
            mural("pip", ("navy", "violet", "pink", "yellow"), "KEEP DIGGING", 21, ("cyan", "pink")), mural("solune", ("plum", "violet", "cyan", "white"), "LISTEN", 22, ("violet", "lime")),
            mural("okafor", ("black", "blue", "teal", "yellow"), "", 23, ("orange", "cyan")), stencil("sparrow", "cyan", "fly anyway", 24), stencil("dreadminer", "yellow", "it eats worlds", 25),
            scrawl("gravity|is a lie", "cyan", 1, lit=True), scrawl("call your|mother", "yellow", 2), scrawl("who ate my|rations", "pink", 4, lit=True), scrawl("sell high,|dig deep", "lime", 6, "sedgwick-ave-display", True)],
    "concord": [piece("NO TOLLS", ("white", "red", "plum"), "black", "red", None, 31), piece("FREE BELT", ("yellow", "orange", "pink"), "navy", "white", "blue", 33),
                mural("tarrant", ("black", "red", "orange", "cream"), "WHOSE HAUL?", 34, ("red", "yellow")), scrawl("the Senate|eats first", "red", 7, lit=True), scrawl("customs owes|me a ship", "yellow", 8)],
    "rust": [piece("OUR ROCK", ("yellow", "orange", "red"), "black", "orange", None, 41), piece("HOLD FAST", ("cream", "orange", "red"), "plum", "white", "red", 43),
             mural("vosk", ("black", "red", "orange", "cream"), "ONE CLAN", 44, ("orange", "yellow")), scrawl("no kings,|no tolls", "orange", 9, lit=True), scrawl("share|the ale", "yellow", 10)],
    "outlaw": [piece("SNITCH", ("red", "pink", "white"), "black", "red", None, 51), piece("PAY UP", ("lime", "yellow", "white"), "black", "lime", None, 53),
               mural("lamplighter", ("black", "navy", "lime", "yellow"), "HE KNOWS", 54, ("lime", "yellow")), stencil("ghostrunner", "red", "not on any scan", 55), scrawl("debts|float", "red", 11, lit=True), scrawl("no badges|past here", "white", 12)],
}

if __name__ == "__main__":
    for who, fs in PIECES.items():
        for i, fn in enumerate(fs):
            nm = "graf_%s_%d" % (who, i)
            if sys.argv[1:] and nm not in sys.argv[1:]:
                continue
            im = fn()
            k = min(1.0, 560 / im.width, 560 / im.height)
            im = im.resize((int(im.width * k), int(im.height * k)), Image.LANCZOS)
            im.save(os.path.join(OUT, nm + ".webp"), quality=88)
            print(nm, im.size)
