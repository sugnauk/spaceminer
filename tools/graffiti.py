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


# ------------------------------------------------- the painted pieces (spray.py)

CAST = os.path.join(ROOT, "art", "brand", "graffiti", "")      # portraits four times the size: godot/tools/cast_portraits.gd, BIG=4 OUT=art/brand/graffiti


def drift():
    """A Sparrow over the sun."""
    w = S.Wall(1500, 1000, 3)
    w.cloud(750, 560, 640, 300, ("violet", "blue", "cyan"), 18)
    pl = w.disc(1080, 330, 210)
    w.shape(pl, ("yellow", "orange", "pink"), "navy", 8, "white", 10, dark="plum")
    w.dots(pl, "red", 17, (0.5, 1), 0.8)
    w.word(
        "DRIFT",
        720,
        610,
        1080,
        "bangers",
        ("yellow", "orange", "pink"),
        "navy",
        "white",
        "blue",
        "cyan",
        46,
        arch=0.03,
        bulge=0.25,
        slant=0.12,
        glow="pink",
        runs=9,
        arrows=((0, -1), (4, 1)),
        jump=0.16,
        tilt=9,
    )
    m = S.model("ship_sparrow", 0, -32, 38, -14, wide=640)
    w.subject(m, 960, 300, halo="white", shadow="violet", plain=13, keep=0.0, line=6)
    w.stars([(220, 300, 60), (1330, 560, 44), (420, 250, 26), (1240, 800, 34)])
    w.fleck(750, 560, 700, 380, "cyan", 80)
    w.fleck(750, 560, 700, 380, "pink", 60)
    return w.done()


def vosk():
    """High Banner Vosk among flames."""
    w = S.Wall(1200, 1400, 4)
    w.rays(600, 560, 560, ("orange", "yellow"), 22)

    def flames(cx, cy, r, n, k, sd):
        rng = np.random.default_rng(sd)
        pts = []
        for i in range(n):
            t = math.pi + math.pi * i / (n - 1)
            q = r * (1 if i % 2 else 1 + k * rng.uniform(0.6, 1.2))
            lean = 0.10 if i % 2 == 0 else 0
            pts.append((cx + math.cos(t + lean) * q * 1.0, cy + math.sin(t + lean) * q))
        return S.curve(pts + [(cx + r * 0.9, cy + r * 0.7), (cx - r * 0.9, cy + r * 0.7)])

    w.shape(w.poly(flames(600, 560, 400, 19, 0.42, 1)), ("red", "blood"), "black", 8, "white", 10)
    w.shape(w.poly(flames(600, 580, 340, 17, 0.40, 5)), ("yellow", "orange", "red"), None, light=0)
    m = S.picture(
        CAST + "vosk.png",
        940,
        [
            (0, 300),
            (175, 290),
            (175, 180),
            (200, 140),
            (230, 135),
            (235, 90),
            (290, 82),
            (305, 100),
            (340, 108),
            (362, 95),
            (362, 70),
            (400, 60),
            (430, 75),
            (425, 100),
            (470, 118),
            (485, 95),
            (540, 92),
            (560, 140),
            (575, 200),
            (768, 200),
            (768, 0),
            (0, 0),
        ],
    )
    w.subject(m, 600, 560, halo="white", line=6, shadow="blood")
    w.word("ONE CLAN", 600, 1040, 1000, "chango", ("cream", "yellow", "orange"), "black", "orange", "blood", "red", 34, arch=0.05, runs=6)
    w.word("MANY FIRES", 600, 1235, 900, "bangers", ("yellow", "orange", "red"), "black", "orange", "blood", "red", 20, arch=0.04, runs=5)
    return w.done()


def koi():
    """Two koi round a sun."""
    w = S.Wall(1300, 1300, 8)
    w.sprayed(w.disc(650, 650, 560), S.blend(("navy", "blue", "teal"), (w.yy - 90) / 1120))
    for k, (r, c) in enumerate(((505, "cyan"), (455, "blue"), (405, "mint"))):
        d = np.hypot(w.xx - 650, w.yy - 650)
        a = np.arctan2(w.yy - 650, w.xx - 650)
        q = r + 16 * np.sin(a * (16 - 2 * k) + k)
        w.put(np.clip(6 - np.abs(d - q), 0, 1), c, 0.9)
    sun = w.disc(650, 650, 235)
    w.shape(sun, ("yellow", "orange", "red"), "navy", 8, None)
    w.dots(sun, "red", 19, (0, 1), 0.8)
    rng = np.random.default_rng(4)
    for i in range(7):
        t = i * 2 * math.pi / 7 + 0.5
        x, y = 650 + math.cos(t) * 545, 650 + math.sin(t) * 545
        r = rng.uniform(50, 95)
        pet = lambda d: [
            d.poly(
                S.curve(
                    [
                        (x, y),
                        (x + math.cos(b - 0.45) * r * 0.8, y + math.sin(b - 0.45) * r * 0.8),
                        (x + math.cos(b) * r * 1.1, y + math.sin(b) * r * 1.1),
                        (x + math.cos(b + 0.45) * r * 0.8, y + math.sin(b + 0.45) * r * 0.8),
                    ]
                )
            )
            for b in [t + j * 2 * math.pi / 5 for j in range(5)]
        ]
        fl = w.draw(pet)
        w.shape(fl, ("pink", "white") if i % 2 else ("white", "pink"), "navy", 6, None, light=0)
        w.shape(w.disc(x, y, r * 0.24), ("yellow", "orange"), "navy", 4, None)
    for i in range(2):
        m = S.model("cd_koi_%d" % (1 + i), 0, 38 + 180 * i, 78, 0, wide=860, light=(-0.4, -0.9, 0.3))
        w.subject(m, 650 + (-1) ** i * 70, 650 + (-1) ** i * -235, halo="white", line=7, plain=17, soft=6, keep=0.6, sat=1.6, shadow="violet")
    w.stars([(150, 200, 52), (1160, 190, 40), (1150, 1120, 56), (330, 620, 24), (960, 700, 28)])
    w.runs(w.a, "teal", 8, 110)
    return w.done()


def senate():
    """A mouth with gold teeth and a world between them."""
    w = S.Wall(1500, 1250, 6)
    w.cloud(750, 640, 660, 480, ("blood", "red", "orange"), 20)
    X, Y = 750, 650
    lips = w.poly(
        S.curve(
            [(X - 560, Y - 20), (X - 330, Y - 250), (X - 110, Y - 300), (X, Y - 250), (X + 110, Y - 300), (X + 330, Y - 250), (X + 560, Y - 20), (X + 360, Y + 260), (X, Y + 340), (X - 360, Y + 260)]
        )
    )
    w.shape(lips, ("pink", "red", "blood"), "black", 10, "white", 14, dark="plum")
    hole = w.poly(S.curve([(X - 470, Y - 20), (X - 250, Y - 175), (X, Y - 180), (X + 250, Y - 175), (X + 470, Y - 20), (X + 260, Y + 180), (X, Y + 225), (X - 260, Y + 180)]))
    w.shape(hole, ("black", "blood"), "black", 8, None, light=0)
    tong = w.poly(S.curve([(X - 230, Y + 230), (X - 150, Y + 80), (X, Y + 115), (X + 150, Y + 80), (X + 230, Y + 230)])) * hole
    w.put(tong, "pink")
    pl = w.disc(X, Y + 5, 178)
    ring = lambda f: w.draw(
        lambda d: [
            d.line([(X + math.cos(t) * 330 * c - math.sin(t) * 62 * s, Y + 5 + math.cos(t) * 330 * s + math.sin(t) * 62 * c) for t in np.linspace(f, f + math.pi, 40)], 26)
            for c, s in [(math.cos(-0.22), math.sin(-0.22))]
        ]
    )
    w.shape(ring(math.pi), ("yellow", "gold"), "black", 6, None, light=0.4)
    w.shape(pl, ("cyan", "blue", "violet"), "black", 8, None)
    w.dots(pl, "navy", 16, (0.6, 1), 0.8)
    land = w.poly(S.curve([(X - 90, Y - 70), (X - 10, Y - 90), (X + 30, Y - 40), (X - 30, Y + 10), (X - 70, Y + 0)])) + w.poly(
        S.curve([(X + 20, Y + 40), (X + 90, Y + 20), (X + 80, Y + 90), (X + 20, Y + 100)])
    )
    w.put(land * pl, "lime", 0.9)
    w.shape(ring(0), ("yellow", "gold"), "black", 6, None, light=0.5)
    crack = w.draw(lambda d: [d.line([(X - 20, Y - 150), (X + 5, Y - 95), (X - 25, Y - 60), (X + 10, Y - 20)], 7), d.line([(X + 60, Y + 145), (X + 45, Y + 100), (X + 70, Y + 70)], 7)])
    w.put(crack, "black")
    n = 8
    for up in (1, 0):
        for i in range(n):
            x = X - 390 + i * 780 / (n - 1)
            u = (x - X) / 450
            yy = (Y - 172 + 150 * u * u) if up else (Y + 215 - 190 * u * u)
            t = 112 * (1 - 0.3 * abs(u))
            L = (150 - 50 * abs(u)) if up else -(118 - 40 * abs(u))
            if up and i in (3, 4):
                L *= 1.12
            th = w.poly(S.curve([(x - t / 2, yy - 10 * (1 if up else -1)), (x + t / 2, yy - 10 * (1 if up else -1)), (x + t * 0.42, yy + L * 0.8), (x, yy + L), (x - t * 0.42, yy + L * 0.8)], 8))
            gold = (up, i) in ((1, 2), (0, 5), (1, 6))
            w.shape(th, ("yellow", "gold") if gold else ("white", "cream"), "black", 5, None, light=0.6, dark="orange" if gold else "steel")
            if gold:
                w.stars([(x + 18, yy + L * 0.35, 26)])
    w.word("THE SENATE", X, 190, 1180, "bangers", ("white", "cream", "yellow"), "black", "white", "blood", "red", 30, arch=0.07, slant=0.08)
    w.word("EATS FIRST", X, 1085, 1240, "chango", ("yellow", "orange", "red"), "black", "white", "blood", "plum", 34, arch=-0.05, runs=9)
    w.fleck(X, Y, 700, 520, "red", 90)
    return w.done()


def tolls():
    """A Prospector through a toll barrier."""
    w = S.Wall(1500, 1150, 9)
    pts = []
    rng = np.random.default_rng(3)
    for i in range(36):
        t = i * math.pi / 18
        r = (640 if i % 2 else 455) * rng.uniform(0.9, 1.08)
        pts.append((750 + math.cos(t) * r * 1.08, 480 + math.sin(t) * r * 0.72))
    b = w.poly(pts)
    w.shape(b, ("cyan", "blue", "violet"), "navy", 9, "white", 12, light=0)
    w.dots(b, "navy", 20, (0, 1), 0.55)
    pts = [(750 + (x - 750) * 0.68, 480 + (y - 480) * 0.68) for x, y in pts]
    w.shape(w.poly(pts), ("white", "yellow"), None, light=0)
    m = S.model("ship_prospector", 0, -62, 30, -6, wide=800, lens=1.5)

    def boom(x, y, L, ang):
        c, s = math.cos(ang), math.sin(ang)
        q = lambda u, v: (x + u * c - v * s, y + u * s + v * c)
        full = w.poly([q(0, -34), q(L, -34), q(L + 26, -14), q(L - 6, 2), q(L + 20, 34), q(0, 34)])
        w.shape(full, ("white", "cream"), "black", 7, "white", 9, light=0)
        st = w.draw(lambda d: [d.poly([q(k * 104 + 20, -34), q(k * 104 + 72, -34), q(k * 104 + 42, 34), q(k * 104 - 10, 34)]) for k in range(int(L / 104) + 1)])
        w.put(st * full, "red")

    boom(40, 560, 360, -0.42)
    w.subject(m, 770, 430, halo="white", line=7, plain=11, keep=0, shadow="violet")
    boom(1450, 470, 330, math.pi + 0.5)
    for x, y, r in ((330, 250, 40), (1130, 170, 46), (1000, 90, 30), (480, 130, 30), (1280, 300, 34)):
        w.shape(w.disc(x, y, r), ("yellow", "gold"), "black", 6, None)
        w.put(w.disc(x, y, r * 0.66, r * 0.5), "rust")
    w.word("NO TOLLS", 750, 880, 1300, "bangers", ("white", "yellow", "red"), "black", "white", "blood", "red", 44, arch=0.05, bulge=0.2, slant=0.1, runs=10, jump=0.12)
    w.fleck(750, 560, 760, 420, "yellow", 70)
    return w.done()


def knows():
    """The Lamplighter and all the eyes that work for him."""
    w = S.Wall(1200, 1400, 11)
    glowc = S.blend(("lime", "green", "night"), np.hypot(w.xx - 600, w.yy - 520) / 560)
    w.sprayed(w.disc(600, 560, 530), glowc)
    rng = np.random.default_rng(6)
    for i in range(17):
        t = rng.uniform(0, 2 * math.pi)
        r = rng.uniform(395, 490)
        x, y = 600 + math.cos(t) * r, 560 + math.sin(t) * r
        e = rng.uniform(26, 44)
        ey = w.poly(S.curve([(x - e, y), (x, y - e * 0.55), (x + e, y), (x, y + e * 0.55)]))
        w.shape(ey, ("yellow", "lime"), "black", 6, None, light=0)
        w.put(w.disc(x, y, e * 0.36), "black")
    m = S.picture(CAST + "lamplighter.png", 940, [(0, 0), (222, 0), (235, 88), (205, 120), (190, 165), (185, 470), (100, 540), (100, 768), (0, 768)])
    w.subject(m, 600, 560, halo="lime", line=6, shadow="night", tones=("black", "night", "green", "lime", "yellow"))
    w.word("HE KNOWS", 600, 1130, 1060, "knewave", ("white", "yellow", "lime"), "black", "lime", "night", "green", 34, arch=0.05, runs=10, glow="lime")
    w.line("pay on time", 600, 1320, 520, col="lime", tilt=3)
    return w.done()


def haul():
    """Guildmaster Tarrant for the miners."""
    w = S.Wall(1200, 1450, 12)
    w.rays(600, 600, 570, ("red", "cream"), 16)
    w.put(w.disc(600, 600, 330), "black")
    w.put(w.disc(600, 600, 316), "yellow")
    m = S.picture(CAST + "tarrant.png", 860, [(455, 0), (455, 70), (520, 90), (560, 140), (612, 210), (612, 365), (768, 365), (768, 0)])
    w.subject(m, 600, 590, halo="cream", line=6, shadow="blood", sat=1.5)
    w.word("WHOSE HAUL?", 600, 150, 900, "saira-stencil-one", ("cream", "cream"), "black", None, "black", None, 0, arch=0.10, cut=False, shine=0, jump=0, tilt=0, tight=1.05)
    w.word("OURS", 600, 1160, 1000, "chango", ("yellow", "orange", "red"), "black", "cream", "blood", "red", 50, bulge=0.2, runs=9)
    return w.done()


def cat():
    """A street cat on the moon."""
    w = S.Wall(1500, 1150, 14)
    mo = w.disc(1010, 400, 330)
    w.sprayed(mo, S.blend(("white", "yellow", "orange"), (w.yy - 70) / 660))
    for x, y, r in ((1130, 280, 52), (900, 520, 38), (1180, 470, 30), (1010, 190, 24)):
        w.put(w.disc(x, y, r), "orange", 0.7)
    w.cloud(750, 800, 680, 250, ("teal", "blue", "violet"), 18)
    m = S.model("an_cat_v2", 560, -46, 10)
    w.subject(m, 930, 380, halo="cyan", line=7, tones=("night", "plum", "violet", "pink"), shadow="violet")
    w.word("NINE LIVES", 750, 790, 1280, "chango", ("pink", "violet", "cyan"), "navy", "white", "navy", "violet", 40, arch=0.04, bulge=0.1, runs=9, jump=0.12, tilt=8, tight=0.88)
    w.bubbles([(170, 560, 34), (110, 640, 20), (1370, 600, 30), (1420, 690, 18)], "cyan", "navy")
    w.stars([(260, 330, 56), (520, 190, 34), (1380, 200, 44)], "yellow", "navy")
    return w.done()


def grow():
    """A garden snail."""
    w = S.Wall(1500, 1200, 15)
    w.cloud(750, 470, 640, 390, ("yellow", "pink", "violet"), 20)
    for n, x, y, h, yw in (
        ("fl_shroom", 330, 400, 520, 10),
        ("fl_crystal", 1230, 430, 480, 30),
        ("fl_shroom_v2", 1080, 330, 430, 60),
        ("fl_bloom", 560, 300, 400, 20),
        ("fl_bloom", 1000, 560, 330, 80),
        ("fl_bloom", 360, 620, 330, 130),
    ):
        w.subject(S.model(n, h, yw, 16), x, y, halo=None, line=7, sat=1.7, shadow="navy", lift=1.15)
    m = S.model("an_snail", 520, -28, 18)
    w.subject(m, 760, 470, halo="white", line=8, sat=1.5, shadow="navy", lift=1.2)
    w.word("NO RUSH", 750, 930, 1300, "chango", ("lime", "green", "teal"), "navy", "white", "plum", "pink", 42, arch=-0.03, bulge=0.15, runs=10, jump=0.12, tilt=8)
    w.stars([(140, 250, 50), (1370, 190, 56), (800, 120, 34)], "white", "navy")
    return w.done()


def worm():
    """The Great worm after the letters (a long, low one)."""
    w = S.Wall(2000, 640, 21)
    w.cloud(980, 350, 960, 250, ("plum", "violet", "pink"), 22)
    m = S.model("gb_worm_head", 560, -38, 14)
    w.subject(m, 1690, 320, halo="yellow", line=7, plain=9, sat=1.5, shadow="blood", lift=1.25, keep=0.5)
    w.word(
        "HUNGRY",
        800,
        350,
        1420,
        "bangers",
        ("yellow", "orange", "red"),
        "navy",
        "white",
        "plum",
        "violet",
        38,
        arch=0.02,
        slant=0.15,
        runs=10,
        jump=0.16,
        tilt=10,
        high=330,
        arrows=((0, -1),),
        tight=0.86,
    )
    w.stars([(120, 130, 44), (1330, 90, 38)], "white", "navy")
    w.fleck(1450, 350, 200, 150, "yellow", 50)
    return w.done(size=1024)


def soil():
    """The colonies: letters that flower and have roots."""
    w = S.Wall(2100, 760, 22)
    w.cloud(1050, 400, 1010, 270, ("yellow", "orange", "rust"), 24)
    rng = np.random.default_rng(5)
    names = ["fl_bloom", "fl_shroom", "fl_bloom", "fl_crystal", "fl_bloom", "fl_shroom_v2", "fl_bloom", "fl_lumen", "fl_bloom"]
    for i, n in enumerate(names):
        h = {"fl_bloom": 230, "fl_shroom": 250, "fl_shroom_v2": 220, "fl_crystal": 260, "fl_lumen": 320}[n]
        w.subject(S.model(n, h, rng.uniform(0, 180), 12), 160 + i * 222, 325 - h / 2 + rng.uniform(-5, 25), line=6, sat=1.7, lift=1.2)

    def roots(d):
        for i in range(26):
            x = 150 + i * 72 + rng.uniform(-20, 20)
            y = 520.0
            a = math.pi / 2
            pts = [(x, y)]
            for k in range(7):
                a += rng.uniform(-0.55, 0.55)
                a = min(2.5, max(0.65, a))
                x += math.cos(a) * 24
                y += math.sin(a) * 24
                pts.append((x, y))
            for k in range(6):
                d.line([pts[k], pts[k + 1]], 13 - k * 2)

    r = w.draw(roots)
    w.put(S.grown(r, 5), "black")
    w.put(r, "cream")
    w.word("OUR SOIL OUR SAY", 1050, 420, 1960, "chango", ("lime", "green", "teal"), "black", "white", "blood", "rust", 30, arch=0.0, wave=0.008, jump=0.1, tilt=5, high=250, runs=0)
    return w.done(size=1024)


NEW = {"any": [drift, worm, koi, cat, grow], "concord": [soil, senate, haul, tolls], "rust": [vosk], "outlaw": [knows]}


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
