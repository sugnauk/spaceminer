"""Galaxy at Large: MURALS in blocks, what goes up after your deeds
(godot/src/art/aftermath.gd), built the way the adverts are (ad_signs.py): the
outlaw or giant you beat stands out of the wall in the pose of the fight, the
place it happened behind them, and a few big raised letters.

  vx_as_mural_<boss>     a named outlaw (bosses.gd) or a giant beast

Run from the repo root: python3 art/voxel/pipeline/mural_boards.py [names...] [--look out_dir]

--look draws a rough picture without the game and exports nothing. Poses come
from godot/tools/pose_dump.gd, so Godot has to be on the path (they are kept in
art/brand/posters/). banners.gd knows the boards by godot/assets/ad_boards.json,
which this adds to. A new one: a row in MURALS.
"""
import json
import math
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.append(os.path.join(HERE, "../../../tools"))

import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402

import ad_signs as D  # noqa: E402
import buildkit  # noqa: E402
import finer as F  # noqa: E402
import shop_signs as S  # noqa: E402
import voxlib as L  # noqa: E402

V = F.V
KEEP = os.path.join(L.REPO, "art", "brand", "posters")
VOX = 1.5                        # limbs.gd: a voxel in the game's units
W, H = 78, 62                    # voxels, two cells to each
NX, NZ = W * 2 - 8, H * 2 - 8    # the picture's cells
TITLE = 18                       # voxels the words get at the foot
OUT = 8                          # cells the figure stands out

# ------------------------------------------------------------------ colours

_plain = [(i, L.hex_rgb(q[1])) for i, q in enumerate(L.MATERIALS) if 4 < i < L.BOOK0 and not q[2] and q[3] < 0.2]
_own = [(L.BOOK0 + i, L.hex_rgb(q[1])) for i, q in enumerate(L.BOOKS["calm"])]


def near(c, own=False):
    """The block colour nearest to (r, g, b) or "#rrggbb"."""
    c = L.hex_rgb(c) if isinstance(c, str) else c
    return min(_own if own else _plain + _own, key=lambda p: sum(w * (a - b) ** 2 for w, a, b in zip((2, 4, 3), p[1], c)))[0]


def mix(a, b, t):
    return tuple(p + (q - p) * t for p, q in zip(a, b))


# ------------------------------------------------------------------- figure


def pose(who, name, heat):
    path = os.path.join(KEEP, "pose_%s_%s_%d.json" % (who, name, heat))
    if not os.path.exists(path):
        os.makedirs(KEEP, exist_ok=True)
        subprocess.run(["godot", "--headless", "--path", os.path.join(L.REPO, "godot"), "-s", "res://tools/pose_dump.gd", "--", path, who, name, str(heat)],
                       check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return json.load(open(path))


def bent(v, b):
    """Points of a model bent across its y, as godot/src/art/bent.gd bends it."""
    k = np.array(b["knots"])
    to = b["from"] + b["step"] * np.arange(len(k))
    y = -v[:, 1]
    at = np.interp(y, k[:, 0], np.arange(len(k)))
    up, tilt, back = (np.interp(at, np.arange(len(k)), k[:, i]) for i in (1, 2, 3))
    v = v.copy()
    v[:, 2] += up + tilt * v[:, 0]
    v[:, 0] += back
    v[:, 1] = -np.interp(at, np.arange(len(k)), to)
    return v


def figure(rows, yaw, tilt=0.0, nod=12.0):
    """Every part's open voxels, seen from the front and `nod` degrees above:
    (across, away, up) in the game's units, how wide each is, its colour."""
    pts, wide, col = [], [], []
    a = math.radians(yaw - 90)
    c, s = math.cos(a), math.sin(a)
    cn, sn = math.cos(math.radians(nod)), math.sin(math.radians(nod))
    ct, st = math.cos(math.radians(tilt)), math.sin(math.radians(tilt))
    for name, p, way, pivot, size, *b in rows:
        g = D.read(name)
        f = float(json.load(open(os.path.join(L.OUT, name + ".json"))).get("fine", 1.0))
        q = np.pad(g > 0, 1)
        shut = q[2:, 1:-1, 1:-1] & q[:-2, 1:-1, 1:-1] & q[1:-1, 2:, 1:-1] & q[1:-1, :-2, 1:-1] & q[1:-1, 1:-1, 2:] & q[1:-1, 1:-1, :-2]
        at = np.argwhere((g > 0) & ~shut)
        v = at + 0.5 - np.array([g.shape[0] / 2.0, g.shape[1] / 2.0, 0.0])
        if b:
            v = bent(v, b[0])
        v = v * (1, -1, 1) * f - np.array(pivot)                  # the game's y runs towards the camera
        v = np.array(p) + size * VOX * (v @ np.array(way))
        v = v * (1, -1, 1)
        x, z = v[:, 0] * ct + v[:, 2] * st, v[:, 2] * ct - v[:, 0] * st
        x, y = x * c - v[:, 1] * s, x * s + v[:, 1] * c
        pts.append(np.stack([x, y * cn + z * sn, z * cn - y * sn], 1))
        wide.append(np.full(len(at), size * VOX * f))
        col.append(g[tuple(at.T)])
    return np.concatenate(pts), np.concatenate(wide), np.concatenate(col)


def drawn(who, name, heat, yaw, tilt, box):
    """The figure as [across, out of the wall, up] cells. box: (left, right,
    foot, crown), what of it is shown as parts of its own size, all of it
    being (0, 1, 0, 1)."""
    p, w, col = figure(pose(who, name, heat), yaw, tilt)
    lo, hi = p.min(0), p.max(0)
    span = hi - lo
    x0, x1 = lo[0] + span[0] * box[0], lo[0] + span[0] * box[1]
    z0, z1 = lo[2] + span[2] * box[2], lo[2] + span[2] * box[3]
    high = NZ - 2 * TITLE
    k = min(high / (z1 - z0), (NX - 4) / (x1 - x0))
    nx, nz = int((x1 - x0) * k), int((z1 - z0) * k)
    order = np.argsort(-p[:, 1])                                 # nearest last, so it stays
    p, w, col = p[order], w[order], col[order]
    pic = np.zeros((nx, nz), np.uint8)
    far = np.zeros((nx, nz))
    n = max(1, int(math.ceil(float(w.max()) * k)))
    ij = np.stack([(p[:, 0] - x0) * k, (p[:, 2] - z0) * k], 1)
    for a in range(n):
        for b in range(n):
            q = np.floor(ij + (np.array([a, b]) + 0.5 - n / 2.0)).astype(int)
            on = (q >= 0).all(1) & (q[:, 0] < nx) & (q[:, 1] < nz)
            pic_, far_ = np.zeros_like(pic), np.full_like(far, np.inf)
            pic_[tuple(q[on].T)], far_[tuple(q[on].T)] = col[on], p[on, 1]
            new = (pic_ > 0) & ((pic == 0) | (far_ < far))
            pic[new], far[new] = pic_[new], far_[new]
    # a lone cell of another colour is only noise at this size
    q = np.pad(pic, 1)
    round_ = np.stack([q[2:, 1:-1], q[:-2, 1:-1], q[1:-1, 2:], q[1:-1, :-2]])
    lone = (pic > 0) & ~(round_ == pic).any(0)
    pic = np.where(lone & (round_[0] > 0), round_[0], pic)
    on = pic > 0
    near_, back = np.quantile(far[on], 0.01), np.quantile(far[on], 0.985)
    d = np.clip((far - near_) / max(back - near_, 1e-6), 0, 1) * (OUT - 3)
    g = np.zeros((nx, OUT, nz), np.uint8)
    y = np.arange(OUT)[None, :, None]
    return np.where(on[:, None] & (y >= np.round(d)[:, None]), pic[:, None], 0).astype(np.uint8)


# ----------------------------------------------------------- what is behind


class Back:
    """What a figure stands before, flat shapes laid on one another: pic is
    the colour and out how many cells it stands off the wall, both [x][z]."""

    def __init__(self, sky, seed):
        self.x, self.z = np.meshgrid(np.arange(NX) - NX / 2.0 + 0.5, np.arange(NZ) + 0.5, indexing="ij")
        self.r = np.random.default_rng(seed)
        self.sky = sky                                           # colours from the top down
        t = np.clip(1 - (self.z - 2 * TITLE) / (NZ - 2 * TITLE), 0, 1) * (len(sky) - 1)
        t = t + (self.r.random((NX, NZ)) - 0.5) * 0.22           # bands with a rough seam
        i = np.clip(np.round(t), 0, len(sky) - 1).astype(int)
        self.pic = np.array([near(c) for c in sky], np.uint8)[i]
        self.out = np.zeros((NX, NZ), int)

    def lay(self, on, c, out):
        self.pic[on] = near(c) if isinstance(c, (str, tuple)) else L.M.get(c, c)
        self.out[on] = out

    def stars(self, n):
        for _ in range(n):
            self.lay((np.abs(self.x - self.r.integers(-NX // 2, NX // 2) - 0.5) < 0.6) & (np.abs(self.z - self.r.integers(NZ // 2, NZ) - 0.5) < 0.6), L.M["fire_white"], 0)

    def moon(self, x, z, r, c, dark):
        """A moon with seas and craters, lit from the left."""
        d = np.hypot(self.x - x, self.z - z)
        self.lay(d < r, c, 1)
        n = F.noise3((NX, NZ, 1), r * 0.5, 3)[:, :, 0]
        self.lay((d < r) & (n > 0.58), mix(L.hex_rgb(c), L.hex_rgb(dark), 0.35), 1)
        self.lay((d < r) & (np.hypot(self.x - x + r * 0.35, self.z - z - r * 0.25) > r * 1.05), mix(L.hex_rgb(c), L.hex_rgb(dark), 0.6), 1)
        for _ in range(5):
            a, b, q = self.r.uniform(-0.6, 0.5) * r, self.r.uniform(-0.5, 0.6) * r, self.r.uniform(0.07, 0.15) * r
            self.lay(np.hypot(self.x - x - a, self.z - z - b) < q, mix(L.hex_rgb(c), L.hex_rgb(dark), 0.5), 0)

    def hills(self, z, tall, c, out, rough=22, seed=1):
        """A line of ground from side to side, higher at the sides."""
        n = F.noise3((NX, 1, 1), rough, seed)[:, :1, 0]
        self.lay(self.z < z + n * tall + np.abs(self.x) / NX * tall * 0.6, c, out)

    def box(self, x0, x1, z0, z1, c, out):
        self.lay((self.x > x0) & (self.x < x1) & (self.z > z0) & (self.z < z1), c, out)

    def line(self, a, b, r0, r1, c, out):
        d = np.array(b, float) - a
        t = np.clip(((self.x - a[0]) * d[0] + (self.z - a[1]) * d[1]) / max(d @ d, 1e-9), 0, 1)
        self.lay(np.hypot(self.x - a[0] - t * d[0], self.z - a[1] - t * d[1]) < r0 + (r1 - r0) * t, c, out)

    def tree(self, x, z, tall, c, out, lean=0.0):
        """A dead tree: a trunk that keeps forking."""
        def grow(p, a, n, r):
            q = (p[0] + math.sin(a) * n, p[1] + math.cos(a) * n)
            self.line(p, q, r, r * 0.7, c, out)
            if n > 4:
                for s in (-1, 1):
                    grow(q, a + s * self.r.uniform(0.3, 0.75), n * self.r.uniform(0.6, 0.78), r * 0.68)
        grow((x, z), lean, tall * 0.36, tall * 0.055)


SKYLINE = 2 * TITLE + 8           # where the ground meets the sky


def b_ivy(b):
    """Her graveyard by moonlight."""
    b.stars(26)
    b.moon(30, 92, 25, "#b9d8c8", "#3f6a6c")
    b.hills(SKYLINE + 4, 10, "#1c4646", 1, seed=4)
    b.tree(-60, SKYLINE, 64, "#17302f", 2, 0.12)
    b.tree(63, SKYLINE - 2, 52, "#17302f", 2, -0.16)
    for k, (z, n, c, lit) in enumerate(((SKYLINE + 4, 9, "#38605a", "#4d7c70"), (SKYLINE - 5, 6, "#577d72", "#7ba394"))):
        for i in range(n):
            x = (i - (n - 1) / 2.0) * (NX / n) + b.r.uniform(-3, 3)
            w, h = 4.0 + 2 * k, 11 + 5 * k + b.r.uniform(-2, 2)
            on = (np.abs(b.x - x) < w) & (b.z > z - 12) & ((b.z < z + h - w) | (np.hypot(b.x - x, b.z - z - h + w) < w))
            b.lay(on, c, 3 + 2 * k)
            b.lay(on & (np.abs(b.x - x) < w - 1.5) & (b.z < z + h - 2.5), lit, 3 + 2 * k)
            b.box(x - 0.6, x + 0.6, z + h - 10, z + h - 4, c, 3 + 2 * k)
            b.box(x - 2, x + 2, z + h - 7, z + h - 5.8, c, 3 + 2 * k)
        b.hills(z - 3, 4, "#23504a" if k == 0 else "#2f5c4c", 3 + 2 * k, 14, 8 + k)
    for x in (-50, 47):                                          # her lanterns
        b.box(x - 3, x + 3, SKYLINE - 7, SKYLINE + 1, "#22302c", 7)
        b.box(x - 2, x + 2, SKYLINE - 6, SKYLINE, L.M["neon_amber"], 7)
        b.box(x - 1, x + 1, SKYLINE + 1, SKYLINE + 3, "#22302c", 7)


def b_king(b):
    """The hall of the last throne."""
    b.box(-40, 40, SKYLINE - 6, NZ, "#2a1a48", 1)
    b.lay((np.abs(b.x) < 26 - np.maximum(0, b.z - 84) * 0.7) & (b.z > SKYLINE - 6), "#22143c", 2)      # the throne's back
    b.lay((np.abs(b.x) < 22 - np.maximum(0, b.z - 80) * 0.7) & (b.z > SKYLINE - 6), "#5b3fa0", 2)
    for x, w, out, c, lit in ((-46, 7, 3, "#2c2838", "#453d58"), (46, 7, 3, "#2c2838", "#453d58"), (-66, 11, 6, "#383344", "#5a5170"), (66, 11, 6, "#383344", "#5a5170")):
        b.box(x - w, x + w, 0, NZ, c, out)
        for q in range(3):                                       # fluted, banded with iron
            u = x - w + (q + 0.5) * w * 2 / 3.0
            b.box(u - w * 0.16, u + w * 0.16, 0, NZ, lit, out + 1)
        for z in (SKYLINE + 14, SKYLINE + 44):
            b.box(x - w - 1, x + w + 1, z, z + 5, "#1b1722", out + 1)
            b.box(x - 1.5, x + 1.5, z + 1.5, z + 3.5, L.M["ember"], out + 1)
    b.hills(SKYLINE - 6, 1, "#241a38", 4)
    for x in (-37, 37):                                          # braziers
        b.box(x - 1, x + 1, SKYLINE - 10, SKYLINE + 4, "#16121e", 7)
        b.lay((np.abs(b.x - x) < 6 - (SKYLINE + 9 - b.z) * 0.6) & (b.z > SKYLINE + 3) & (b.z < SKYLINE + 9), "#16121e", 8)
        b.lay((np.abs(b.x - x) < 4.5 - (b.z - SKYLINE - 9) * 0.32 + np.sin(b.z * 1.1) * 0.8) & (b.z >= SKYLINE + 9), L.M["neon_violet"], 7)
        b.lay((np.abs(b.x - x) < 2 - (b.z - SKYLINE - 9) * 0.25) & (b.z >= SKYLINE + 9), L.M["fire_white"], 8)


def b_worm(b):
    """Dunes and a low sun."""
    d = np.hypot(b.x + 42, b.z - 86)
    b.lay(d < 17, "#ffe2a0", 1)
    b.lay((d < 17) & (b.z % 6 < 1.6) & (b.z < 84), "#f0a868", 1)
    b.hills(SKYLINE + 10, 16, "#b4684e", 1, 40, 3)
    for x, w, h in ((46, 15, 26), (58, 8, 34), (33, 5, 13)):     # rocks that stand, in bands
        on = (np.abs(b.x - x) < w + np.where(b.z > SKYLINE + h - 5, 1.5, 0) - (b.z % 9 < 2) * 1.2) & (b.z < SKYLINE + h) & (b.z > SKYLINE)
        b.lay(on, "#8f4c44", 2)
        b.lay(on & (b.z % 9 > 6), "#a65c4c", 2)
        b.lay(on & (b.x > x + w * 0.45), "#6f3a3e", 2)
    b.hills(SKYLINE, 13, "#cf8656", 3, 34, 5)
    b.hills(SKYLINE - 8, 12, "#e6ae6e", 5, 30, 9)
    n = F.noise3((NX, NZ, 1), 9, 2)[:, :, 0]
    b.lay((b.out == 5) & (np.abs((b.z + n * 10) % 6 - 3) < 0.5), "#c98d58", 5)      # ripples
    for _ in range(26):                                          # sand thrown up
        x, z = b.r.uniform(-34, 34), b.r.uniform(SKYLINE, SKYLINE + 30)
        b.lay(np.maximum(np.abs(b.x - x), np.abs(b.z - z)) < b.r.uniform(0.6, 1.8), "#f0c688", 6)


# --------------------------------------------------------------------- all

# name: who, their pose, how far on in the fight, turned, tilted, what of them
# shows; sky from the top; what is behind; words; the ink of each; the tube
MURALS = {
    "ivy": (("ivy", "rage", 0, -16, 0, (0, 1, 0.30, 1)), ["#0b1a26", "#123038", "#1f4c50", "#3f7a6c"], b_ivy, ["IVY SORROW", "DUG HER OWN GRAVE"], ("fire_white", "red"), "neon_red"),
    "king": (("king", "rage", 1, -10, 0, (0, 1, 0.24, 1)), ["#120a20", "#1a0f30", "#241640"], b_king, ["THE CROWNLESS KING", "NOBODY KNELT"], ("fire_white", "red"), "neon_violet"),
    "worm": (("worm", "mouth", 0, 90, 0, (-0.1, 1.1, 0.34, 1)), ["#4a3568", "#8a4f6c", "#c8745c", "#f0b478"], b_worm, ["THE GREAT WORM", "BIT OFF TOO MUCH"], ("fire_white", "orange"), "neon_amber"),
}


def build(key):
    """The board, standing upright."""
    who, sky, behind, rows, inks, tube = MURALS[key]
    m = V.Model(W + 4, 34, H + 2)
    m.book = "calm"
    m.block(-W / 2, -1.5, 0, W / 2, 2, H, "umbra_black", 1.0)
    m.box(-W / 2 + 1, -2, 1, W / 2 - 1, -1.5, H - 1, "opt_iron2")
    b = Back(sky, sum(map(ord, key)))
    behind(b)
    foot = b.z < 2 * TITLE - 1 + 1.5 * np.sin(b.x * 0.35)        # a dark foot for the words
    b.lay(foot, mix(L.hex_rgb(sky[0]), (0, 0, 0), 0.45), 0)
    face = int(round((-1.5 + m.sy / 4.0) * 2))                   # the row of cells just before the slab is face - 1
    i0, k0 = (m.sx - NX) // 2, 4
    flat = (b.out + 1) // 3                                      # seen from above whatever stands out hides what is under it
    for y in range(4):
        on = flat >= y
        m.g[i0:i0 + NX, face - 1 - y, k0:k0 + NZ][on] = b.pic[on]
    g = figure_of(who)
    x0, z0 = (m.sx - g.shape[0]) // 2, k0 + 2 * TITLE
    for y in range(g.shape[1]):
        part = m.g[x0:x0 + g.shape[0], face - 2 - OUT + y, z0:z0 + g.shape[2]]
        q = g[:part.shape[0], y, :part.shape[1]]
        part[q > 0] = q[q > 0]
    for y in range(face - 2, face - 1):                          # and what carries it, back to the wall
        part = m.g[x0:x0 + g.shape[0], y, z0:z0 + g.shape[2]]
        q = g[:part.shape[0], -1, :part.shape[1]]
        part[(q > 0) & (part == 0)] = q[(q > 0) & (part == 0)]
    m.g[i0:i0 + NX, :face - 1, k0:k0 + 2 * TITLE + 1] = 0       # nothing hangs before the words
    caps = [S.fit(s, W - 9, cap, "bold")[1] for s, cap in zip(rows, (8.5, 7.0))]
    gap = (TITLE - sum(caps)) / 3.0
    z = float(TITLE) + 2.0
    for s, ink, cap in zip(rows, inks, caps):
        a = S.word(s, cap, "bold")
        z -= cap + gap
        pad = np.pad(a, 1)
        halo = pad | np.roll(pad, 1, 0) | np.roll(pad, -1, 0) | np.roll(pad, 1, 1) | np.roll(pad, -1, 1)
        S.letters(m, halo, 0, z - 0.5, -2.0, 1.0, "umbra_black2")
        S.letters(m, a, 0, z, -3.0, 1.0, ink, {"red": "red_dark", "orange": "orange2"}.get(ink, "steel2"))
    # a line of light round it, in two lengths, as on the painted ones
    x1, z1 = W / 2 - 0.5, H - 0.5
    for box in ((-x1, 22, 0.8 - x1, z1), (-x1, z1 - 0.8, 14, z1), (x1 - 0.8, 1, x1, H - 22), (-14, 1, x1, 1.8)):
        m.box(box[0], -2.5, box[1], box[2], -1.5, box[3], tube)
    return m


_fig = {}


def figure_of(who):
    if who not in _fig:
        _fig[who] = drawn(*who)
    return _fig[who]


def look(m, path, k=5):
    """A rough picture of the front, lit from the upper left."""
    g = m.g
    on = g > 0
    d = np.where(on.any(1), on.argmax(1), 99)
    c = np.take_along_axis(g, np.minimum(d, g.shape[1] - 1)[:, None], 1)[:, 0]
    pal = np.zeros((256, 3))
    for i, q in enumerate(L.MATERIALS):
        pal[i] = L.hex_rgb(q[1])
    for i, q in enumerate(L.BOOKS[m.book]):
        pal[L.BOOK0 + i] = L.hex_rgb(q[1])
    up, left = np.roll(d, -1, 1), np.roll(d, 1, 0)
    lit = 1.0 + 0.10 * np.clip(up - d, -3, 3) + 0.08 * np.clip(left - d, -3, 3)
    im = np.clip(pal[c] * np.clip(lit, 0.5, 1.4)[..., None] * (d < 99)[..., None], 0, 255).astype(np.uint8)
    im = im.transpose(1, 0, 2)[::-1]
    Image.fromarray(im).resize((im.shape[1] * k, im.shape[0] * k), Image.NEAREST).save(path)


def main():
    a = sys.argv[1:]
    out = a[a.index("--look") + 1] if "--look" in a else None
    want = [q for q in a if q in MURALS] or list(MURALS)
    path = os.path.join(L.REPO, "godot", "assets", "ad_boards.json")
    listed = json.load(open(path))
    for key in want:
        m = build(key)
        if out:
            look(m, os.path.join(out, "mural_%s.png" % key))
            continue
        tube = [int(q) for q in L.hex_rgb(L.MATERIALS[V.M[MURALS[key][5]]][1])]
        listed["mural_" + key] = [W, H] + tube
        m = S.lean(m, W, H)
        m.book = "calm"
        top = int(m.heights().max()) + 1
        b = buildkit.Build(m.sx, m.sy, top, m.book)              # too wide for one sheet: in slabs, like a house
        b.g[:] = m.g[:, :, :top]
        b.extra["fine"] = 0.5
        b.hollow = True
        b.most = 26                                              # it leans: low slabs are much shallower
        print(key, m.g.shape, "%.1f MB, %d slabs" % (lambda r: (r[0], len(r[1])))(b.save("vx_as_mural_" + key)))
    if not out:
        with open(path, "w") as f:
            f.write("{\n" + ",\n".join('"%s": %s' % (k, json.dumps(v)) for k, v in listed.items()) + "\n}\n")


if __name__ == "__main__":
    main()
