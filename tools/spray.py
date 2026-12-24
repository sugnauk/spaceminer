"""The wall and the cans of tools/graffiti.py: a Wall is a sheet of numpy RGBA
floats that paint goes on one layer after another, with the brushes to do it,
and the game's own voxel models or a portrait flattened for a stencil. Needs
numpy, scipy and pillow.
"""
import math
import os
import struct

import numpy as np
from PIL import Image, ImageDraw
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
