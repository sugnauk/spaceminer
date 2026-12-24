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


def senate():
    """A mouth with a world in it."""
    w = S.Wall(1500, 1060, 6)
    T(w, "VOX", 40, 260, 210, "teal", k=0.75)
    T(w, "MOTH", 980, 890, 170, "violet", k=0.75)
    X, Y = 750, 560

    def lump(pts):
        return w.poly(S.curve([(X + a, Y + b) for a, b in pts]))

    lips = lump([(-520, -20), (-310, -225), (-100, -275), (0, -225), (100, -275), (310, -225), (520, -20), (330, 240), (0, 310), (-330, 240)])
    hole = lump([(-420, -20), (-230, -140), (0, -150), (230, -140), (420, -20), (240, 150), (0, 190), (-240, 150)])
    c2 = S.cloudy(w.w, w.h, 120, 8)
    L.paint(w, lips, ("pink", "red", "blood"), line=None)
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
            L.sketch(w, L.signed(th), 4, i + up * 9)
    D = L.signed(lips)
    L.sketch(w, D, 6, 1)
    L.sketch(w, L.signed(hole), 5, 2)
    T(w, "THE SENATE", 170, 235, 210, "white", r=11, under=False, drip=10, long=150, slant=0.08, to=1330, gap=0.1, climb=0.0)
    T(w, "EATS FIRST", 240, 1010, 200, "yellow", r=11, under=True, drip=12, long=120, slant=0.08, to=1270, gap=0.1, climb=0.0)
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
            L.sketch(w, L.signed(f), 6, 2)
    P = [(-235, 150), (-275, -60), (-135, 45), (-85, -135), (0, 30), (95, -150), (140, 45), (275, -75), (235, 150)]
    cr = w.poly([(X + x, Y + 80 + y) for x, y in P])
    L.paint(w, cr, ("cream", "yellow", "gold"), sd=7)
    pass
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


NEW = {"any": [moth, eye, bloom, koi, cats, tags], "concord": [tolls, senate, soil, haul], "rust": [clan], "outlaw": [knows]}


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
