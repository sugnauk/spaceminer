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
