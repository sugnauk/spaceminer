"""The brushes of tools/graffiti.py: the game's own voxel models drawn as a
spray painter would (flat tones, inked outlines, a halo), lettering that is
bent, stacked and shaded, and the shapes that go round them.

Everything is painted on a Wall: a sheet of numpy RGBA floats that layers go on
one after another. Needs numpy, scipy and pillow.
"""
import math
import os
import struct

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
VOX = os.path.join(ROOT, "art", "voxel", "source")

# ------------------------------------------------------------------ models


def load_vox(name):
    """(cells n x 3, colours n x 3) of the faces' owners: a model's cells in its
    own colours, with the ones that glow marked by nothing."""
    data = open(os.path.join(VOX, "vx_%s.vox" % name), "rb").read()
    pos, xyzi, pal = 20, None, None
    while pos < len(data):
        cid = data[pos:pos + 4]
        n, m = struct.unpack("<ii", data[pos + 4:pos + 12])
        body = data[pos + 12:pos + 12 + n]
        if cid == b"XYZI":
            xyzi = np.frombuffer(body[4:], np.uint8).reshape(-1, 4)
        elif cid == b"RGBA":
            pal = np.frombuffer(body, np.uint8).reshape(256, 4)[:, :3]
        pos += 12 + n + m
    xyzi = xyzi[xyzi[:, 3] != 239]
    return xyzi[:, :3].astype(int), pal[xyzi[:, 3].astype(int) - 1].astype(np.float32) / 255


SIDES = [((1, 0, 0), [(1, 0, 0), (1, 1, 0), (1, 1, 1), (1, 0, 1)]), ((-1, 0, 0), [(0, 0, 0), (0, 1, 0), (0, 1, 1), (0, 0, 1)]),
         ((0, 1, 0), [(0, 1, 0), (1, 1, 0), (1, 1, 1), (0, 1, 1)]), ((0, -1, 0), [(0, 0, 0), (1, 0, 0), (1, 0, 1), (0, 0, 1)]),
         ((0, 0, 1), [(0, 0, 1), (1, 0, 1), (1, 1, 1), (0, 1, 1)]), ((0, 0, -1), [(0, 0, 0), (1, 0, 0), (1, 1, 0), (0, 1, 0)])]


def turned(yaw, pitch, roll):
    y, p, r = (math.radians(a) for a in (yaw, pitch, roll))
    rz = np.array([[math.cos(y), -math.sin(y), 0], [math.sin(y), math.cos(y), 0], [0, 0, 1]])
    rx = np.array([[1, 0, 0], [0, math.cos(p), -math.sin(p)], [0, math.sin(p), math.cos(p)]])
    ry = np.array([[math.cos(r), 0, math.sin(r)], [0, 1, 0], [-math.sin(r), 0, math.cos(r)]])
    return ry @ rx @ rz


def model(names, high, yaw=0.0, pitch=20.0, roll=0.0, wide=None, lens=2.6, light=(-0.5, -0.55, 0.75)):
    """Models seen from -y (yaw turns them, pitch tips them towards us), `high`
    pixels tall or `wide` across. names: a name, or [(name, (x, y, z)), ...].
    Gives {rgb, a, lit, far}: colours, outline, light 0..1 and depth."""
    quads, cols, norms = [], [], []
    for name, at in ([(names, (0, 0, 0))] if isinstance(names, str) else names):
        c, rgb = load_vox(name)
        g = np.zeros(c.max(0) + 3, bool)
        g[tuple((c + 1).T)] = True
        mid = np.array([(c[:, 0].min() + c[:, 0].max() + 1) / 2, (c[:, 1].min() + c[:, 1].max() + 1) / 2, c[:, 2].min()]) - np.array(at)
        for n, corners in SIDES:
            bare = ~g[tuple((c + 1 + n).T)]
            quads.append(c[bare][:, None] + np.array(corners)[None] - mid)
            cols.append(rgb[bare])
            norms.append(np.repeat(np.array(n, float)[None], bare.sum(), 0))
    q, cols, norms = np.concatenate(quads).astype(float), np.concatenate(cols), np.concatenate(norms)
    size = np.ptp(q.reshape(-1, 3), 0).max()
    q[..., 2] -= (q[..., 2].min() + q[..., 2].max()) / 2
    m = turned(yaw, pitch, roll)
    q, norms = q @ m.T, norms @ m.T
    k = lens * size / (lens * size + q[..., 1])        # things nearer are larger
    x, y = q[..., 0] * k, -q[..., 2] * k
    see = norms[:, 1] < 0.12
    q, x, y, cols, norms = q[see], x[see], y[see], cols[see], norms[see]
    s = wide / np.ptp(x) if wide else high / np.ptp(y)
    x, y = (x - x.min()) * s + 2, (y - y.min()) * s + 2
    W, H = int(x.max()) + 4, int(y.max()) + 4
    far = q[..., 1].mean(1)
    order = np.argsort(-far)
    ids = Image.new("I", (W, H), 0)
    dr = ImageDraw.Draw(ids)
    pts = np.stack([x, y], -1).reshape(len(x), 8)
    for i in order:
        dr.polygon(pts[i].tolist(), fill=int(i) + 1)
    ids = np.asarray(ids)
    on = ids > 0
    i = np.maximum(ids - 1, 0)
    l = np.array(light) / np.linalg.norm(light)
    lit = np.clip(norms @ l, 0, 1)
    out = {"rgb": cols[i].astype(np.float32), "a": on, "lit": (lit[i] * 0.85 + 0.1).astype(np.float32), "far": np.where(on, far[i], far.max() * 1.0 + size).astype(np.float32), "size": size}
    # corners and hollows are darker: how much nearer the neighbourhood is
    r = max(3.0, H * 0.02)
    near = nd.gaussian_filter(np.where(on, out["far"], 0), r) / np.maximum(nd.gaussian_filter(on.astype(np.float32), r), 1e-3)
    out["lit"] = np.clip(out["lit"] - np.clip((out["far"] - near) / size * 5, 0, 0.45), 0, 1)
    return out


def picture(path, high, cut=()):
    """A picture with a clear background (a portrait) as model() gives one."""
    im = Image.open(path).convert("RGBA")
    if cut:                               # what the painter left out: a shape on the picture
        ImageDraw.Draw(im).polygon(cut, fill=(0, 0, 0, 0))
    im = im.crop(im.getchannel("A").getbbox())
    im = im.resize((int(im.width * high / im.height), high), Image.LANCZOS)
    a = np.asarray(im).astype(np.float32) / 255
    a = np.pad(a, ((2, 2), (2, 2), (0, 0)))
    v = a[..., :3].max(-1)
    # its colour without the light on it, and the light by itself
    on = a[..., 3] > 0.5
    around = nd.gaussian_filter(np.where(on, v, 0), high * 0.05) / np.maximum(nd.gaussian_filter(on.astype(np.float32), high * 0.05), 1e-3)
    own = np.where(nd.median_filter(v, 9) < 0.16, 0.12, 0.35 + 0.65 * np.clip(nd.median_filter(v, 7), 0, 1))
    out = {"rgb": a[..., :3] / np.maximum(v, 0.05)[..., None] * own[..., None], "a": on, "lit": np.clip(0.5 + (v - around) * 1.3, 0, 1), "far": None, "size": 1}
    part, n = nd.label(out["a"])
    if n > 1:                             # and the crumbs that leaves
        out["a"] = part == 1 + int(np.argmax(nd.sum(out["a"], part, range(1, n + 1))))
    return out


# ------------------------------------------------------------------- paint

CAN = {"pink": (255, 60, 170), "cyan": (40, 230, 255), "lime": (150, 255, 70), "yellow": (255, 224, 60), "orange": (255, 130, 40), "red": (255, 44, 60), "violet": (160, 80, 255),
       "white": (246, 246, 250), "navy": (24, 22, 66), "black": (14, 12, 20), "teal": (20, 170, 170), "cream": (255, 236, 200), "blue": (50, 110, 255), "plum": (92, 20, 96),
       "gold": (240, 170, 40), "rust": (170, 60, 30), "blood": (130, 14, 40), "mint": (170, 255, 214), "sky": (130, 205, 255), "night": (10, 16, 44), "green": (40, 180, 90), "peach": (255, 180, 140), "steel": (120, 134, 160)}


def can(c):
    return np.array(CAN[c] if isinstance(c, str) else c, np.float32) / 255


def blend(cols, t):
    """Colours in a row, read at t (0..1, any shape)."""
    a = np.stack([can(c) for c in cols])
    if len(a) == 1:
        return np.broadcast_to(a[0], np.shape(t) + (3,))
    x = np.clip(t, 0, 1) * (len(a) - 1)
    i = np.clip(x.astype(int), 0, len(a) - 2)
    k = (x - i)[..., None]
    return a[i] * (1 - k) + a[i + 1] * k


def step(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def blur(a, r):
    """Wide blurs at a quarter of the size."""
    a = np.asarray(a, np.float32)
    if r < 8:
        return nd.gaussian_filter(a, r)
    h, w = a.shape
    s = np.asarray(Image.fromarray(a).resize((max(2, w // 4), max(2, h // 4)), Image.BOX))
    return np.asarray(Image.fromarray(nd.gaussian_filter(s, r / 4)).resize((w, h), Image.BILINEAR))


def cloudy(w, h, cell, sd):
    rng = np.random.default_rng(sd)
    out, amp = np.zeros((h, w), np.float32), 1.0
    for o in range(3):
        c = max(2, int(cell / 2 ** o))
        n = rng.random((h // c + 3, w // c + 3)).astype(np.float32)
        out += amp * np.asarray(Image.fromarray(n).resize((w, h), Image.BICUBIC))
        amp *= 0.5
    return out / 1.75


RIM = 150                        # bare wall kept round what is painted


class Wall:
    """A bare wall to paint on, w x h and a rim. Masks are its size, 0..1."""

    def __init__(self, w, h, sd=1):
        w, h = w + 2 * RIM, h + 2 * RIM
        self.w, self.h = w, h
        self.rgb = np.zeros((h, w, 3), np.float32)
        self.a = np.zeros((h, w), np.float32)
        self.rng = np.random.default_rng(sd)
        self.sd = sd
        self.yy, self.xx = np.mgrid[-RIM:h - RIM, -RIM:w - RIM].astype(np.float32)

    def put(self, mask, col, k=1.0):
        """col: a can's name, or h x w x 3."""
        m = np.clip(mask, 0, 1) * k
        c = can(col) if isinstance(col, (str, tuple)) else col
        keep = self.a * (1 - m)
        out = m + keep
        self.rgb = (c * m[..., None] + self.rgb * keep[..., None]) / np.maximum(out, 1e-4)[..., None]
        self.a = out

    def under(self, mask, col, k=1.0):
        """Behind all that is painted so far."""
        m = np.clip(mask, 0, 1) * k * (1 - self.a)
        c = can(col) if isinstance(col, (str, tuple)) else col
        out = self.a + m
        self.rgb = (self.rgb * self.a[..., None] + c * m[..., None]) / np.maximum(out, 1e-4)[..., None]
        self.a = out

    # masks

    def draw(self, fn):
        """What fn(ImageDraw) draws, its edges soft."""
        im = Image.new("L", (self.w * 2, self.h * 2), 0)
        fn(Pen(ImageDraw.Draw(im)))
        return np.asarray(im.resize((self.w, self.h), Image.BOX)).astype(np.float32) / 255

    def poly(self, pts):
        return self.draw(lambda d: d.poly(pts))

    def disc(self, x, y, r, inner=0.0):
        d = np.hypot(self.xx - x, self.yy - y)
        return np.clip(r - d, 0, 1) * np.clip(d - inner, 0, 1) if inner else np.clip(r - d, 0, 1)

    def place(self, a, x, y):
        """An array (h x w [x 3]) with its middle at x, y on a sheet like the wall."""
        out = np.zeros((self.h, self.w) + a.shape[2:], np.float32)
        h, w = a.shape[:2]
        x0, y0 = int(x - w / 2) + RIM, int(y - h / 2) + RIM
        u0, v0, u1, v1 = max(0, -x0), max(0, -y0), min(w, self.w - x0), min(h, self.h - y0)
        if u1 > u0 and v1 > v0:
            out[y0 + v0:y0 + v1, x0 + u0:x0 + u1] = a[v0:v1, u0:u1]
        return out

    # ways to paint

    def mist(self, mask, col, r=26, k=0.8):
        self.under(blur(mask, r) * 1.5, col, k)

    def sprayed(self, mask, col, r=11):
        """A mask with the soft, speckled edge of a can held off the wall."""
        far = blur(mask, r)
        n = np.random.default_rng(self.sd + 77).random(mask.shape).astype(np.float32)
        self.put(np.maximum(mask, np.clip(far * 1.5 - nd.gaussian_filter(n, 0.7) * 1.1, 0, 1)), col)

    def cloud(self, x, y, rx, ry, cols, n=16, line=None, puff=0.36):
        """A bank of round puffs, the colours going down it, inked if `line`."""
        rng = self.rng
        m = np.zeros((self.h, self.w), np.float32)
        for i in range(n):
            t = 2 * math.pi * i / n + rng.uniform(-0.15, 0.15)
            m = np.maximum(m, self.disc(x + math.cos(t) * rx * (1 - puff * 0.7), y + math.sin(t) * ry * (1 - puff * 0.7), ry * puff * rng.uniform(0.85, 1.35)))
        m = np.maximum(m, (((self.xx - x) / (rx * 0.82)) ** 2 + ((self.yy - y) / (ry * 0.82)) ** 2 < 1).astype(np.float32))
        n2 = cloudy(self.w, self.h, 120, self.sd + 5)
        t = (self.yy - y + ry) / (2 * ry) + (n2 - 0.5) * 0.35
        if line:
            self.put(grown(m, 9), line)
            self.put(m, blend(cols, t))
        else:
            self.sprayed(m, blend(cols, t), 18)
        d = nd.distance_transform_edt(m > 0.5)
        self.put(m * step(d, 20, 6) * step(self.yy, y + ry * 0.2, y - ry), "white", 0.45)
        return m

    def fleck(self, x, y, rx, ry, col, n=70, big=7):
        """Flecks thrown off a brush."""
        rng = self.rng
        pts = [(x + rng.normal() * rx * 0.6, y + rng.normal() * ry * 0.6, big * rng.random() ** 3 + 1.2) for _ in range(n)]
        self.put(self.draw(lambda d: [d.dot(*p) for p in pts]), col)

    def rays(self, x, y, r, cols, n=18, turn=0.0, k=1.0, inside=None):
        """Sunburst: wedges of colour round a point."""
        d = np.hypot(self.xx - x, self.yy - y)
        t = (np.arctan2(self.yy - y, self.xx - x) / (2 * math.pi) * n + turn) % 1.0
        edge = r * (0.93 + 0.1 * cloudy(self.w, self.h, 50, self.sd + 9))
        m = step(d, edge, edge - 14) if inside is None else inside
        wide = np.clip((0.25 - np.abs(t - 0.5) * 0.5) * d * 2 * math.pi / n * 2, 0, 1)
        self.put(m, cols[0], k)
        self.put(m * np.clip((0.25 - np.abs(t - 0.5)) * d * 2 * math.pi / n, 0, 1), cols[1], k)
        return m

    def dots(self, mask, col, cell=15, way=(0, 1), k=1.0):
        """Halftone, its dots growing along `way` over the mask."""
        ys, xs = np.nonzero(mask > 0.5)
        if len(xs) == 0:
            return
        p = self.xx * way[0] + self.yy * way[1]
        lo, hi = p[ys, xs].min(), p[ys, xs].max()
        t = np.clip((p - lo) / max(1, hi - lo), 0, 1)
        u, v = (self.xx + self.yy) / 1.414 / cell, (self.xx - self.yy) / 1.414 / cell
        d = np.hypot(u - np.round(u), v - np.round(v)) * cell
        self.put(mask * np.clip(t * cell * 0.62 - d, 0, 1), col, k)

    def stars(self, spots, col="white", line=None):
        """Four-pointed glints: (x, y, r)."""
        def one(d, x, y, r):
            pts = []
            for i in range(8):
                q = r if i % 2 == 0 else r * 0.2
                pts.append((x + math.sin(i * math.pi / 4) * q, y - math.cos(i * math.pi / 4) * q * 1.25))
            d.poly(pts)
        m = self.draw(lambda d: [one(d, *s) for s in spots])
        if line:
            self.put(grown(m, 6), line)
        self.put(m, col)

    def bubbles(self, spots, col="white", line="black"):
        for x, y, r in spots:
            self.put(self.disc(x, y, r + 5), line)
            self.put(self.disc(x, y, r), col)
            self.put(self.disc(x - r * 0.35, y - r * 0.4, r * 0.24), "white")

    def runs(self, mask, col, n=9, long=90, wide=(4, 9)):
        """Runs of paint from the lower edges of a shape."""
        rng = self.rng
        on = mask > 0.5
        xs = np.nonzero(on.any(0))[0]
        def go(d):
            for x in rng.choice(xs, min(n, len(xs)), replace=False):
                y = int(np.nonzero(on[:, x])[0].max())
                z, w = y + rng.uniform(0.2, 1) ** 1.6 * long, rng.uniform(*wide)
                d.line([(x - RIM, y - 14 - RIM), (x - RIM, z - RIM)], w)
                d.dot(x - RIM, z - RIM, w * 0.72)
        m = self.draw(go)
        self.under(m, col)
        return m

    def subject(self, m, x, y, tones=None, ink="black", line=5, halo=None, rim=13, sat=1.35, shadow="navy", lift=1.0, light="white", keep=1.0, plain=5, soft=2.2):
        """A model() or picture() in spray paint, its middle at x, y: three flat
        tones of its own colours (or `tones`, dark to light, in place of them),
        inked edges, a halo round it."""
        a = self.place(m["a"].astype(np.float32), x, y)
        body = blur(a, soft)
        body = np.clip((body - 0.5) * 3 + 0.5, 0, 1)
        lit = nd.gaussian_filter(nd.median_filter(m["lit"], 5), 1.6)
        rgb = np.stack([nd.median_filter(m["rgb"][..., i], plain) for i in range(3)], -1)
        grey = rgb.mean(-1, keepdims=True)
        rgb = np.clip(grey + (rgb - grey) * sat, 0, 1)
        if tones:
            v = (rgb.max(-1) * 0.55 + rgb.mean(-1) * 0.45) * (0.45 + 0.75 * lit)
            v = nd.gaussian_filter(v, 1.8)
            cuts = np.quantile(v[m["a"]], np.linspace(0, 1, len(tones) + 1)[1:-1])
            col = np.broadcast_to(can(tones[0]), rgb.shape).copy()
            for c, t in zip(cuts, tones[1:]):
                k = step(v, c - 0.02, c + 0.02)[..., None]
                col = col * (1 - k) + can(t) * k
        else:
            lo, hi = np.quantile(lit[m["a"]], [0.3, 0.8])
            dark = rgb * 0.42 * 0.75 + can(shadow) * 0.25
            top = np.clip(rgb * 1.22 + 0.10, 0, 1)
            k1, k2 = step(lit, lo - 0.05, lo + 0.05)[..., None], step(lit, hi - 0.03, hi + 0.05)[..., None]
            col = (dark * (1 - k1) + rgb * lift * k1) * (1 - k2 * 0.85) + top * k2 * 0.85
        col = np.clip(col, 0, 1)
        # ink where one thing stands before another, and where colours meet
        e = np.zeros(lit.shape, np.float32)
        if m["far"] is not None:
            f = m["far"]
            e = np.maximum(e, ((nd.maximum_filter(f, 5) - nd.minimum_filter(f, 5)) > m["size"] * 0.055).astype(np.float32))
        g = nd.gaussian_filter(rgb, (1.5, 1.5, 0))
        diff = np.hypot(np.abs(np.roll(g, 3, 1) - np.roll(g, -3, 1)).max(-1), np.abs(np.roll(g, 3, 0) - np.roll(g, -3, 0)).max(-1))
        e = np.maximum(e, (diff > 0.30).astype(np.float32) * keep) * m["a"]
        e = step(nd.gaussian_filter(e, line * 0.42), 0.30, 0.5)
        ink_in = self.place(e, x, y)
        # what is beyond the sheet's cells keeps the colour of its nearest cell
        far = nd.distance_transform_edt(~m["a"], return_distances=False, return_indices=True)
        full = self.place(col[far[0], far[1]], x, y)
        if halo:
            self.sprayed(grown(body, line + rim), halo)
        out = grown(body, line)
        self.put(out, ink)
        self.put(body, full)
        self.put(ink_in * body, ink, 0.92)
        d = nd.distance_transform_edt(body > 0.5)
        up = np.roll(np.roll(body, int(line * 1.6), 0), int(line * 1.2), 1)
        self.put(np.clip(body - up, 0, 1) * (d > 1), light, 0.8)
        return out

    def shape(self, mask, cols, ink="black", line=6, halo=None, rim=12, way=(0, 1), light=0.8, dark=None):
        """A drawn shape: blended fill, inked, lit from the upper left."""
        if halo:
            self.put(grown(mask, line + rim), halo)
        if ink:
            self.put(grown(mask, line), ink)
        ys, xs = np.nonzero(mask > 0.5)
        p = self.xx * way[0] + self.yy * way[1]
        lo, hi = p[ys, xs].min(), p[ys, xs].max()
        self.put(mask, blend(cols, (p - lo) / max(1, hi - lo)))
        n = max(4, int(line * 1.5))
        if dark:
            self.put(np.clip(mask - np.roll(np.roll(mask, -n * 2, 0), -n, 1), 0, 1), dark, 0.6)
        if light:
            self.put(np.clip(mask - np.roll(np.roll(mask, n, 0), int(n * 0.8), 1), 0, 1), "white", light)

    # letters

    def word(self, text, x, y, wide, face="bangers", cols=("yellow", "orange"), line="black", halo="white", deep="plum", deep2=None, block=34, way=(-0.7, 1.0), arch=0.0, bulge=0.0, wave=0.0, slant=0.0, jump=0.06, tilt=6.0,
             tight=0.9, high=None, cut=True, edge=8, rim=13, glow=None, runs=0, arrows=(), seams=True, shine=0.9):
        """Letters built up like a painted piece, their middle at x, y and
        `wide` across: each one its own size and lean, overlapping; bent (arch
        up, bulge in the middle, wave); a solid block behind them; blended fill
        with a second tone, shine and glints; outline, halo. arrows: which
        letters (index, side -1 or 1) end in an arrow. Gives their mask."""
        S = 260
        rng = np.random.default_rng(self.sd * 7 + len(text))
        path = os.path.join(ROOT, "tools", "fonts", face + ".woff")
        W, H = int(S * 0.95 * len(text)) + 500, S * 2 + 200
        base = H // 2 + S // 3
        each, at = [], 200.0
        for i, c in enumerate(text):
            if c == " ":
                at += S * 0.22
                continue
            f = ImageFont.truetype(path, int(S * rng.uniform(1 - jump, 1 + jump * 1.6)))
            b = f.getbbox(c, anchor="ls")
            im = Image.new("L", (W, H), 0)
            dy = rng.uniform(-jump, jump) * S * 0.6
            ImageDraw.Draw(im).text((at - b[0], base + dy), c, font=f, fill=255, anchor="ls", stroke_width=5)
            for who, side in arrows:
                if who == i:
                    ax = at if side < 0 else at + b[2] - b[0]
                    ay = base + dy - 26
                    s = side * S
                    ImageDraw.Draw(im).polygon([(ax - s * 0.12, ay - S * 0.11), (ax + s * 0.32, ay - S * 0.02), (ax + s * 0.28, ay - S * 0.17), (ax + s * 0.72, ay + S * 0.12), (ax + s * 0.22, ay + S * 0.33), (ax + s * 0.28, ay + S * 0.15), (ax - s * 0.12, ay + S * 0.10)], fill=255)
            im = im.rotate(rng.uniform(-tilt, tilt), Image.BICUBIC, center=(at + (b[2] - b[0]) / 2, base - S / 3))
            each.append(np.asarray(im).astype(np.float32) / 255)
            at += (b[2] - b[0]) * tight + 6
        full = np.max(each, 0)
        ys, xs = np.nonzero(full > 0.5)
        x0, x1, y0, y1 = xs.min(), xs.max(), ys.min(), ys.max()
        k = wide / (x1 - x0)
        tall = high or (y1 - y0) * k
        ky = tall / (y1 - y0)
        # where on the straight letters each point of the wall lies
        u = (self.xx - x) / wide                               # -0.5 .. 0.5 along the word
        lift = arch * wide * (0.25 - u * u) * 4 + wave * wide * np.sin(u * 2 * math.pi)
        grow = 1 + bulge * (0.25 - u * u) * 4
        v = (self.yy - y + lift) / grow
        sx = (self.xx - x + v * slant) / k + (x0 + x1) / 2
        sy = v / ky + (y0 + y1) / 2
        each = [nd.map_coordinates(m, [sy, sx], order=1, mode="constant", prefilter=False) for m in each]
        full = np.max(each, 0)
        fat = grown(full, edge)
        # the block behind, darker the deeper
        n = int(block)
        if n:
            solid = np.zeros_like(full)
            for i in range(n, 0, -2):
                one = np.roll(np.roll(fat, int(i * way[1]), 0), int(i * way[0]), 1)
                solid = np.maximum(solid, one)
            body = grown(solid, edge * 0.7)
        else:
            solid = body = fat
        body = np.maximum(body, fat)
        if halo:
            self.sprayed(grown(body, rim), halo)
        if glow:
            self.mist(body, glow, 34, 0.95)
        self.put(body, line)
        if n:
            t = np.clip((self.yy - (y - tall / 2)) / (tall + n), 0, 1)
            side = np.maximum(solid - fat, 0)
            self.put(side, blend((deep2 or deep, deep), t))
            cutx = np.sin((self.xx * way[1] - self.yy * way[0]) * 0.55 + 6 * cloudy(self.w, self.h, 30, self.sd))
            self.put(side * (cutx > 0.93), line, 0.35)
        self.put(fat, line)
        n1 = cloudy(self.w, self.h, 90, self.sd + 3)
        t = (v / tall + 0.5) + (n1 - 0.5) * 0.25
        for i, m in enumerate(each):
            if seams:
                self.put(grown(m, edge * 0.8) * (full > 0.02), line)
            d = nd.distance_transform_edt(m > 0.5)
            col = blend(cols, t)
            self.put(m, col)
            if cut:                       # a second tone below a wandering line
                low = step(t + 0.05 * np.sin(self.xx / 38.0 + i) + 0.03 * np.sin(self.xx / 13.0), 0.56, 0.575)
                self.put(m * low, np.clip(blend(cols[1:] + cols[-1:] if isinstance(cols, tuple) else cols, t) * 0.78, 0, 1), 0.85)
                self.put(m * (np.abs(t + 0.05 * np.sin(self.xx / 38.0 + i) + 0.03 * np.sin(self.xx / 13.0) - 0.55) < 0.012), "white", 0.7)
            self.put(m * step(d, 7, 3), np.clip(col * 1.15 + 0.12, 0, 1), 0.8)
            if shine:
                s = max(5, int(tall * 0.035))
                inner = np.clip((d - 4) / 2, 0, 1)
                up = inner * (1 - np.roll(np.roll(np.clip((d - 4) / 2, 0, 1), s, 0), int(s * 0.7), 1))
                self.put(nd.gaussian_filter(up, 0.8) * m, "white", shine)
        if runs:
            self.runs(body, line, runs, tall * 0.45)
        return body

    def line(self, text, x, y, wide, face="permanent-marker", col="white", line="black", edge=7, tilt=0.0, arch=0.0, glow=None):
        """A plain line of lettering, its middle at x, y."""
        f = ImageFont.truetype(os.path.join(ROOT, "tools", "fonts", face + ".woff"), 160)
        b = f.getbbox(text)
        im = Image.new("L", (b[2] + 80, 320), 0)
        ImageDraw.Draw(im).text((40, 40), text, font=f, fill=255)
        im = im.crop(im.getbbox())
        k = wide / im.width
        a = np.asarray(im).astype(np.float32) / 255
        u, v = self.xx - x, self.yy - y
        c, s = math.cos(math.radians(tilt)), math.sin(math.radians(tilt))
        u, v = u * c - v * s, u * s + v * c
        v = v + arch * wide * (0.25 - (u / wide) ** 2) * 4
        m = nd.map_coordinates(a, [v / k + im.height / 2, u / k + im.width / 2], order=1, prefilter=False)
        if line:
            self.put(grown(m, edge), line)
        if glow:
            self.mist(m, glow, 26, 0.9)
        self.put(m, col)
        return m

    def done(self, worn=0.3, size=768):
        """The wall coming through the paint, nothing wasted round it."""
        n = cloudy(self.w, self.h, 7, self.sd + 1) * 0.5 + cloudy(self.w, self.h, 70, self.sd + 2) * 0.5
        a = self.a * (1 - np.clip((n - 0.60) * 4, 0, 1) * worn)
        off = np.minimum(np.minimum(self.xx, self.w - 2 * RIM - self.xx), np.minimum(self.yy, self.h - 2 * RIM - self.yy)) + RIM
        a = a * step(off + (n - 0.5) * 50, 14, 50)                # nothing ends in a straight line
        rgb = self.rgb * (0.95 + 0.1 * cloudy(self.w, self.h, 3, self.sd + 4))[..., None]          # the grain of the wall
        out = (np.dstack([rgb, a]).clip(0, 1) * 255).astype(np.uint8)
        im = Image.fromarray(out, "RGBA")
        im = im.crop(im.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox())
        k = size / max(im.size)
        return im.resize((int(im.width * k), int(im.height * k)), Image.LANCZOS)


class Pen:
    """ImageDraw at twice the size."""

    def __init__(self, dr):
        self.dr = dr

    def poly(self, pts, fill=255):
        self.dr.polygon([((x + RIM) * 2, (y + RIM) * 2) for x, y in pts], fill=fill)

    def line(self, pts, wide, fill=255):
        self.dr.line([((x + RIM) * 2, (y + RIM) * 2) for x, y in pts], fill=fill, width=max(1, int(wide * 2)), joint="curve")
        for x, y in (pts[0], pts[-1]):
            self.dot(x, y, wide / 2, fill)

    def dot(self, x, y, r, fill=255):
        self.dr.ellipse([(x + RIM - r) * 2, (y + RIM - r) * 2, (x + RIM + r) * 2, (y + RIM + r) * 2], fill=fill)


def grown(mask, r):
    """A mask with r more all round, its corners round."""
    return np.clip(r + 0.5 - nd.distance_transform_edt(mask < 0.5), 0, 1).astype(np.float32) if r > 0 else mask


def curve(pts, n=14):
    """A smooth closed line through points."""
    out, k = [], len(pts)
    for i in range(k):
        p0, p1, p2, p3 = (np.array(pts[(i + j) % k], float) for j in (-1, 0, 1, 2))
        for s in range(n):
            t = s / n
            out.append(tuple(0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3)))
    return out
