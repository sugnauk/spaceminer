"""Galaxy at Large: MURALS in blocks, what goes up after your deeds
(godot/src/art/aftermath.gd), built the way the adverts are (ad_signs.py): the
outlaw or giant you beat stands out of the wall in the pose of the fight, the
place it happened behind them, and a few big raised letters.

  vx_as_mural_<boss>     a named outlaw (bosses.gd) or a giant beast
  vx_as_you_<deed>       what you are known for; aftermath.gd puts you in it
  vx_as_after_<deed>     a poster put up after something you did
  vx_as_mem_<who>        the picture in a memorial
  vx_as_tube_spoiled_<poster>, _relief_   an advert sprayed over

Run from the repo root: python3 art/voxel/pipeline/mural_boards.py [names...] [--look out_dir]

--look draws a rough picture without the game and exports nothing. Poses come
from godot/tools/pose_dump.gd, so Godot has to be on the path (they are kept in
art/brand/posters/). banners.gd knows the boards by godot/assets/ad_boards.json,
which this adds to. A new one: a row in MURALS,
YOU, POSTERS, DEAD or SPOILED.
"""
import fcntl
import json
import math
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.append(os.path.join(HERE, "../../../tools"))

import numpy as np  # noqa: E402
from PIL import Image, ImageDraw  # noqa: E402

import ad_signs as D  # noqa: E402
import buildkit  # noqa: E402
import finer as F  # noqa: E402
import graffiti as G  # noqa: E402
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


def shade(i):
    """What colour a block is."""
    return L.hex_rgb((L.MATERIALS[i] if i < L.BOOK0 else L.BOOKS["calm"][i - L.BOOK0])[1])


_read = {}
SKIN = {"roake": "#eac0a0", "corran": "#d49a70", "fenn": "#6e4428", "marr": "#f1d0b4", "teague": "#e0b08a", "sorrel": "#eac0a0", "brandt": "#573420"}      # cast.gd, wardrobe.gd


def read(name):
    """A model of the game in the colours a mural has: what glows stays as it
    is, the rest is the nearest of the common blocks and the calm book."""
    if name not in _read:
        g = L.read_vox(os.path.join(L.SOURCE, name + ".vox"))
        g[g == 239] = 0
        no = int(np.asarray(Image.open(os.path.join(L.OUT, name + ".png")))[0, 0, 3])
        book = {n: L.BOOKS[k] for k, n in L.BOOK_NO.items()}.get(no, L.MATERIALS[L.BOOK0:])
        to = np.arange(256, dtype=np.uint8)
        for i in np.unique(g):
            if i >= L.BOOK0 and i - L.BOOK0 < len(book):
                to[i] = near(book[i - L.BOOK0][1])
        who = name.split("_c_")[-1].split("_")[0]
        if "folk_" in name and who in SKIN:                      # the two rows the game tints
            to[L.M["orange"]], to[L.M["orange2"]] = near(SKIN[who]), near(mix(L.hex_rgb(SKIN[who]), (90, 40, 20), 0.35))
        _read[name] = to[g]
    return _read[name]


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
        g = read(name)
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


def raster(p, w, col, k, x0, z0, nx, nz):
    """What of the voxels faces you, k cells to a unit: colour and distance."""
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
    return np.where(lone & (round_[0] > 0), round_[0], pic), far


ONE = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]


def person(*layers):
    """Somebody made of layers (folk.gd, oruun.gd), as rows for figure()."""
    out = []
    for n in layers:
        q = json.load(open(os.path.join(L.OUT, "vx_" + n + ".json")))
        out.append(["vx_" + n, (0, 0, float(q.get("base", 0)) * float(q.get("fine", 1.0)) * VOX), ONE, (0, 0, 0), 1])
    return out


def oruun(r, pose="clasp"):
    tone, head = [("lilac", "lilac"), ("orchid", "orchid"), ("pale", "pale"), ("plum", "deep"), ("violet", "violet")][r.integers(5)]
    role = ["kin", "singer", "tuner"][r.integers(3)]
    return person("chr_oruun_%s_%s" % (role, pose), "chr_oruun_hands_%s_%s" % (tone, pose), "chr_oruun_head_" + head)


def drawn(who, name, heat, yaw, tilt, box, size, title):
    """The figure as [across, out of the wall, up] cells. box: (left, right,
    foot, crown), what of it is shown as parts of its own size, all of it
    being (0, 1, 0, 1)."""
    p, w, col = figure(person(*name) if who == "person" else pose(who, name, heat), yaw, tilt)
    lo, hi = p.min(0), p.max(0)
    span = hi - lo
    x0, x1 = lo[0] + span[0] * box[0], lo[0] + span[0] * box[1]
    z0, z1 = lo[2] + span[2] * box[2], lo[2] + span[2] * box[3]
    high = size[1] - 2 * title
    k = min(high / (z1 - z0), (size[0] - 4) / (x1 - x0))
    nx, nz = int((x1 - x0) * k), int((z1 - z0) * k)
    pic, far = raster(p, w, col, k, x0, z0, nx, nz)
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

    def __init__(self, sky, seed, size=(NX, NZ), title=TITLE):
        NX, NZ = size
        TITLE = title
        self.nx, self.nz = size
        self.line_ = 2 * title + 8                               # where the ground meets the sky
        self.x, self.z = np.meshgrid(np.arange(NX) - NX / 2.0 + 0.5, np.arange(NZ) + 0.5, indexing="ij")
        self.r = np.random.default_rng(seed)
        self.sky = sky                                           # colours from the top down
        t = np.clip(1 - (self.z - 2 * TITLE) / (NZ - 2 * TITLE), 0, 1) * (len(sky) - 1)
        t = t + (self.r.random((NX, NZ)) - 0.5) * 0.22           # bands with a rough seam
        i = np.clip(np.round(t), 0, len(sky) - 1).astype(int)
        self.pic = np.array([near(c) for c in sky], np.uint8)[i]
        self.out = np.zeros((NX, NZ), int)

    def lay(self, on, c, out):
        self.pic[on] = near(c) if isinstance(c, tuple) or str(c)[0] == "#" else L.M.get(c, c)
        self.out[on] = out

    def stars(self, n):
        for _ in range(n):
            self.lay((np.abs(self.x - self.r.integers(-self.nx // 2, self.nx // 2) - 0.5) < 0.6) & (np.abs(self.z - self.r.integers(self.nz // 2, self.nz) - 0.5) < 0.6), L.M["fire_white"], 0)

    def moon(self, x, z, r, c, dark):
        """A moon with seas and craters, lit from the left."""
        d = np.hypot(self.x - x, self.z - z)
        self.lay(d < r, c, 1)
        n = F.noise3((self.nx, self.nz, 1), r * 0.5, 3)[:, :, 0]
        self.lay((d < r) & (n > 0.58), mix(L.hex_rgb(c), L.hex_rgb(dark), 0.35), 1)
        self.lay((d < r) & (np.hypot(self.x - x + r * 0.35, self.z - z - r * 0.25) > r * 1.05), mix(L.hex_rgb(c), L.hex_rgb(dark), 0.6), 1)
        for _ in range(5):
            a, b, q = self.r.uniform(-0.6, 0.5) * r, self.r.uniform(-0.5, 0.6) * r, self.r.uniform(0.07, 0.15) * r
            self.lay(np.hypot(self.x - x - a, self.z - z - b) < q, mix(L.hex_rgb(c), L.hex_rgb(dark), 0.5), 0)

    def hills(self, z, tall, c, out, rough=22, seed=1):
        """A line of ground from side to side, higher at the sides."""
        n = F.noise3((self.nx, 1, 1), rough, seed)[:, :1, 0]
        self.lay(self.z < z + n * tall + np.abs(self.x) / self.nx * tall * 0.6, c, out)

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


    def prop(self, what, x, z, high, yaw=0, haze=0.0, out=2, nod=6.0, flip=False):
        """A model of the game standing at x, its foot at z, `high` cells tall.
        haze: how much of the sky's own colour is on it. what: its name or
        the rows of somebody (person())."""
        rows = [["vx_" + what, (0, 0, 0), ONE, (0, 0, 0), 1]] if isinstance(what, str) else what
        p, w, col = figure(rows, yaw + (90 if isinstance(what, str) else 0), 0, nod)
        lo, hi = p.min(0), p.max(0)
        k = high / (hi[2] - lo[2])
        nx, nz = max(1, int((hi[0] - lo[0]) * k)), int(high)
        pic, far = raster(p, w, col, k, lo[0], lo[2], nx, nz)
        if flip:
            pic = pic[::-1]
        if haze:
            air = L.hex_rgb(self.sky[len(self.sky) // 2])
            pal = {c: near(mix(shade(c), air, haze)) for c in np.unique(pic) if c}
            pic = np.vectorize(lambda c: pal.get(c, 0))(pic)
        i0, k0 = int(round(x + self.nx / 2.0 - nx / 2.0)), int(round(z))
        i = np.arange(nx) + i0
        j = np.arange(nz) + k0
        i, j = i[(i >= 0) & (i < self.nx)], j[(j >= 0) & (j < self.nz)]
        part = pic[np.ix_(i - i0, j - k0)]
        on = part > 0
        ix = np.ix_(i, j)
        a, b = self.pic[ix], self.out[ix]
        a[on], b[on] = part[on], out
        self.pic[ix], self.out[ix] = a, b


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


def b_dax(b):
    """The gate at the Narrows, among his crates."""
    b.stars(16)
    b.hills(SKYLINE + 6, 5, "#12304a", 1, seed=6)
    b.prop("dax_gate", -2, SKYLINE - 2, 46, haze=0.25, out=2)
    for sd in (-1, 1):
        for x, n in ((68, 3), (47, 2)):
            for k in range(n):
                b.prop("dax_crate_%d" % b.r.integers(3), sd * (x - 3 * k), SKYLINE - 4 + 15 * k, 17, b.r.uniform(-10, 10), 0.3 if n == 3 else 0.12, 3 if n == 3 else 5)
    b.hills(SKYLINE - 7, 3, "#1c4058", 4, seed=2)


def b_tinman(b):
    """The mouth of the furnace."""
    b.prop("tin_mouth", 0, SKYLINE - 6, 84, haze=0.1, out=1)
    for sd in (-1, 1):
        b.prop("tin_ladle", sd * 40, 82, 24, out=3)
        b.box(sd * 40 - 1, sd * 40 + 1, 104, NZ, "#2a1a16", 3)
        b.prop("tin_pillar", sd * 65, SKYLINE - 10, 90, haze=0.12, out=5)
    for x, h in ((-46, 14), (44, 16), (-24, 9), (26, 10)):
        b.prop("tin_scrap_%d" % (h % 4), x, SKYLINE - 10, h + 6, x, out=6)
    b.lay((b.z < SKYLINE - 4 + np.sin(b.x * 0.2)) & (b.out < 5), "ember", 2)


def b_vesna(b):
    """Masts of floodlights over the wall she listened from."""
    b.stars(22)
    b.moon(-38, 92, 22, "#e0b088", "#8a5a50")
    b.hills(SKYLINE + 6, 9, "#4a3560", 1, seed=5)
    for x, h in ((-60, 62), (-27, 50), (31, 52), (62, 64)):
        b.prop("vk_mast_0", x, SKYLINE, h, haze=0.15, out=2)
    b.prop("dw_tent_c", 44, SKYLINE - 3, 18, haze=0.15, out=3)
    b.hills(SKYLINE - 1, 6, "#8a5a58", 3, seed=8)
    for x in (-58, -32, 34, 60):
        b.prop("vk_slab_%d" % (abs(x) % 2), x, SKYLINE - 9, 15, x * 0.3, out=6)


def b_keeper(b):
    """The bell between his graves."""
    b.stars(24)
    b.moon(34, 90, 24, "#b8dce0", "#406a78")
    b.hills(SKYLINE + 6, 8, "#16404a", 1, seed=3)
    b.prop("keep_bell", -44, SKYLINE - 2, 54, haze=0.15, out=2)
    for i, x in enumerate((-66, -22, 24, 45, 66)):
        b.prop("keep_rack" if i % 3 == 0 else "keep_slab", x, SKYLINE + 1, 24 if i % 3 == 0 else 12, haze=0.35, out=3)
    b.hills(SKYLINE - 3, 3, "#1e4c52", 4, seed=4)
    for x in (-62, -38, 38, 62):
        b.prop("keep_slab", x, SKYLINE - 9, 16, x * 0.2, out=6)
    for x in (-49, 50):
        b.prop("keep_candles_1", x, SKYLINE - 9, 8, out=7)


def b_malo(b):
    """Both flags he fought under, over the same camp."""
    b.moon(40, 92, 17, "#e8b088", "#94503c")
    b.hills(SKYLINE + 12, 12, "#8a4438", 1, 30, 4)
    b.hills(SKYLINE + 3, 9, "#a4583e", 2, 26, 7)
    for sd, n in ((-1, "holt_flag"), (1, "rm_pole_r")):
        b.prop(n, sd * 52, SKYLINE - 4, 72, out=4)
    for x, h in ((-30, 12), (34, 14), (0, 10)):
        b.prop("rm_heap", x, SKYLINE - 2, h, x, 0.15, 4)
    for x in (-62, 62, -36, 38):
        b.prop("rm_wall_%d" % (abs(x) // 2 % 2), x, SKYLINE - 9, 18, x * 0.2, out=6)
    b.hills(SKYLINE - 8, 3, "#c47c4c", 6, seed=2)


def b_vale(b):
    """His vault, and his money on its way down."""
    b.box(-NX, NX, SKYLINE + 58, SKYLINE + 61, "#8a6c34", 1)
    for x in range(-66, 67, 22):
        b.box(x - 1, x + 1, SKYLINE, NZ, "#2c3c2c", 1)
    for x in (-64, -38, 38, 64):
        b.prop("vale_safe_0", x, SKYLINE - 3, 46, haze=0.12, out=2)
    b.box(-NX, NX, 0, SKYLINE - 3, "#3a2c20", 3)
    for x in (-53, 53):
        b.prop("vale_lamp_1", x, SKYLINE - 8, 34, out=6)
    for _ in range(26):
        x, z = b.r.uniform(-70, 70), b.r.uniform(SKYLINE + 6, NZ - 6)
        w = b.r.uniform(2.5, 5)
        on = (np.abs(b.x - x) / w) ** 2 + ((b.z - z) / 1.9) ** 2 < 1
        b.lay(on, "gold2", 6)
        b.lay(on & (b.z > z), "gold", 6)
    for _ in range(9):
        x = b.r.uniform(-70, 70)
        for k in range(b.r.integers(1, 5)):
            b.box(x - 4, x + 4, SKYLINE - 8 + 2 * k, SKYLINE - 6 + 2 * k, "gold" if k % 2 else "gold2", 7)


def b_marshal(b):
    """The lens house, all its panes turned to the one who came."""
    b.moon(32, 90, 25, "#d4ecf6", "#6c9cb8")
    b.hills(SKYLINE + 8, 10, "#78aac6", 1, seed=5)
    for x in (-30, 33):
        b.prop("marsh_flag", x, SKYLINE, 58, haze=0.1, out=2)
    b.hills(SKYLINE - 1, 5, "#a8cee0", 2, seed=8)
    for x, w, h, out in ((-24, 9, 34, 3), (26, 9, 36, 3), (-55, 16, 50, 5), (56, 16, 48, 5)):      # panes in frames
        z = SKYLINE - 8 if out == 5 else SKYLINE - 2
        b.box(x - w, x + w, z, z + h, "#2a3c58", out)
        b.box(x - w + 2, x + w - 2, z + 4, z + h - 2, "#3f86b4", out)
        u = (b.x - x) + (b.z - z) * 0.6
        b.lay((np.abs(b.x - x) < w - 2) & (b.z > z + 4) & (b.z < z + h - 2) & (((u > 6) & (u < 13)) | ((u > 16) & (u < 19))), "#a6dcf0", out)
        b.box(x - w, x + w, z + h, z + h + 1.5, "gold2", out)


def b_greenwing(b):
    """The trees of the dust bank, her lures lit between them."""
    b.prop("green_trunk_0", -20, SKYLINE - 2, 100, 30, 0.45, 1)
    b.prop("green_trunk_1", 24, SKYLINE - 2, 100, 200, 0.45, 1)
    b.hills(SKYLINE + 2, 6, "#1d5c3a", 2, seed=6)
    for x, y in ((-56, 0), (58, 120)):
        b.prop("green_trunk_2", x, SKYLINE - 8, 110, y, 0.1, 4)
    b.hills(SKYLINE - 5, 4, "#3c7a3c", 5, seed=3)
    for x, h, y in ((-34, 26, 20), (36, 22, -20), (-66, 20, 0), (69, 24, 10)):
        b.prop("green_lure_%d" % (abs(x) % 3), x, SKYLINE - 8, h, y, out=6)
    for _ in range(34):
        b.lay(np.maximum(np.abs(b.x - b.r.uniform(-70, 70)), np.abs(b.z - b.r.uniform(SKYLINE, NZ))) < 0.9, "green_glow", 6)


def b_thorn(b):
    """The hedge she hunted in, under a red moon."""
    b.moon(-26, 90, 24, "#e07058", "#7c2834")
    b.hills(SKYLINE + 8, 8, "#5c1c2c", 1, seed=4)
    for x, h, y in ((-60, 74, 0), (34, 60, 80), (64, 78, 160)):
        b.prop("tt_tree", x, SKYLINE - 4, h, y, 0.15, 2)
    for i, x in enumerate(range(-68, 69, 17)):
        b.prop("tt_hedge" if i % 3 else "tt_briar", x, SKYLINE - 3, 18 + (i * 7) % 6, x, 0.22, 4)
    for i, x in enumerate((-64, -42, 42, 65)):
        b.prop("tt_briar" if i % 2 else "tt_hedge", x, SKYLINE - 9, 15, x * 3, out=6)


def b_warden(b):
    """The nest it kept, egg beside egg."""
    b.prop("hw_nest", 0, SKYLINE - 2, 66, haze=0.35, out=1)
    for x, h in ((-44, 66), (46, 66), (-65, 78), (66, 78)):
        b.prop("hw_rib", x, SKYLINE - 6, h, 0 if x < 0 else 180, 0.1, 3)
    for row, (z, h, hz, out) in enumerate(((SKYLINE, 13, 0.3, 4), (SKYLINE - 9, 18, 0.0, 6))):
        for i in range(8 - row):
            x = (i - (7 - row) / 2.0) * 20 + b.r.uniform(-2, 2)
            b.prop("hw_egg_%d" % (i % 2), x, z, h + b.r.uniform(-2, 2), i * 70, hz, out)


def b_hill(b):
    """The green country it lay down in."""
    b.moon(50, 98, 13, "#e8f0f0", "#8cb4c0")
    b.hills(SKYLINE + 14, 14, "#7cae94", 1, 34, 3)
    b.hills(SKYLINE + 5, 11, "#5c9464", 2, 28, 6)
    for x, h in ((-60, 34), (44, 26), (66, 38)):
        b.prop("fl_acacia", x, SKYLINE - 1, h, x, 0.1, 4)
    b.hills(SKYLINE - 6, 6, "#7cae58", 5, 24, 8)
    for _ in range(30):
        x, z = b.r.uniform(-73, 73), b.r.uniform(38, SKYLINE - 3)
        b.box(x - 0.6, x + 0.6, z, z + 3, "#a8cc6c", 6)


def b_kraken(b):
    """The lake, broken, with the pines round it."""
    b.stars(24)
    b.lay((np.abs(b.z - 92 - 7 * np.sin(b.x * 0.06)) < 3.5), "#3cb898", 0)      # northern light
    b.lay((np.abs(b.z - 102 - 5 * np.sin(b.x * 0.05 + 2)) < 2), "#2c8c98", 0)
    b.hills(SKYLINE + 12, 14, "#5c98ac", 1, 26, 3)
    for i, x in enumerate((-68, -54, -40, 42, 55, 69)):
        b.prop("fl_snowpine", x, SKYLINE + 2, 34 + (i * 11) % 13, i * 50, 0.15, 3)
    b.box(-NX, NX, 0, SKYLINE + 3, "#8ccadc", 3)
    b.lay((b.z < SKYLINE + 3) & (np.abs(b.x) < 50 + 6 * np.sin(b.z)), "#1c4a68", 1)       # the hole
    for i, x in enumerate((-58, -42, 43, 60)):
        b.prop("gb_krak_shard_%d" % i, x, SKYLINE - 9, 16 + 3 * (i % 2), i * 40, out=6)


def b_ray(b):
    """Its high rock, the weather breaking over it."""
    for x, lean, n in ((-46, 6, 2), (52, -5, 1)):                 # lightning
        z = float(NZ)
        while z > SKYLINE + 24:
            q = (x + b.r.uniform(-7, 7) + lean, z - b.r.uniform(8, 13))
            b.line((x, z), q, 1.5, 1.2, "#b8a4ff", 1)
            b.line((x, z), q, 0.7, 0.6, "fire_white", 1)
            x, z = q
    b.hills(SKYLINE + 8, 12, "#4c4880", 1, 24, 5)
    for x, h, y in ((-62, 58, 0), (-38, 34, 90), (40, 38, 50), (65, 62, 140)):
        b.prop("gb_ray_spire_%d_ch" % (h % 2), x, SKYLINE - 3, h, y, 0.12, 3)
    b.hills(SKYLINE - 3, 5, "#6c6498", 4, 16, 2)
    for i, x in enumerate((-56, -24, 28, 58)):
        b.prop("gb_ray_shard_%d" % i, x, SKYLINE - 9, 13, i * 60, out=6)


def b_stilt(b):
    """The wood it stood in, counting itself among the trees."""
    b.moon(0, 102, 9, "#fff0d0", "#c8b48c")
    b.hills(SKYLINE + 12, 8, "#4c9480", 1, seed=2)
    for x, h, y in ((-34, 60, 0), (36, 58, 100)):
        b.prop("gb_stilt_tree_0", x, SKYLINE, h, y, 0.45, 2)
    b.hills(SKYLINE - 1, 5, "#7ca45c", 3, seed=5)
    for x, h, y in ((-64, 84, 40), (65, 80, 200)):
        b.prop("gb_stilt_tree_1", x, SKYLINE - 6, h, y, 0.1, 4)
    b.hills(SKYLINE - 7, 4, "#a8bc64", 5, seed=9)
    for x in (-58, -44, -26, 30, 47, 60):
        b.prop("fl_fern", x, SKYLINE - 9, 9, x * 5, out=6)


def b_crab(b):
    """Basalt and burning ground."""
    b.stars(10)
    b.moon(44, 92, 17, "#e88c68", "#8c3434")
    b.hills(SKYLINE + 10, 10, "#6c2824", 1, 20, 6)
    for i, x in enumerate((-66, -52, -37, 36, 51, 67)):
        b.prop("gb_crab_col_%d" % (i % 2), x, SKYLINE - 3, 56 - (abs(x) - 67) ** 2 * 0.03 - (i % 2) * 9, i * 60, 0.15, 3)
    b.hills(SKYLINE - 3, 5, "#3c2028", 4, 18, 3)
    n = F.noise3((NX, NZ, 1), 12, 5)[:, :, 0]
    b.lay((b.out == 4) & (np.abs(n - 0.5) < 0.035), "ember", 4)
    for _ in range(30):
        b.lay(np.maximum(np.abs(b.x - b.r.uniform(-70, 70)), np.abs(b.z - b.r.uniform(SKYLINE, NZ - 8))) < 0.9, "ember", 5)


# ------------------------------------------- you, and what else goes up


def crowd(b, wide, z, high, n, out, pose="clasp", clear=0, haze=0.0):
    """Oruun side by side, nobody within `clear` of the middle."""
    for i in range(n):
        x = (i - (n - 1) / 2.0) * wide / max(1, n - 1)
        if abs(x) >= clear:
            b.prop(oruun(b.r, pose), x, z + b.r.uniform(-1, 1), high + b.r.uniform(-2, 2), -x * 0.5, haze, out)


def beams(b, x, z, turns, c, out=1):
    """Light thrown out from a point."""
    a = np.degrees(np.arctan2(b.z - z, b.x - x))
    d = np.hypot(b.x - x, b.z - z)
    for t in turns:
        b.lay((np.abs((a - t + 180) % 360 - 180) < 3.4) & (d > 7), c, out)


def ring(b, haze=0.25):
    """The towers of a ring, seen across its deck."""
    n = b.nx / 148.0
    for x, h in ((-62, 60), (62, 64), (-38, 42), (38, 44)):
        b.prop("lane_spire_concord", x * n, b.line_ - 4, h * (0.6 + 0.4 * n), 30, haze + (0.2 if abs(x) < 50 else 0), 2)


def b_home(b):
    """The sixth ship back over Crossroads, and everybody out to see it."""
    b.stars(20)
    b.moon(-34, 88, 22, "#d8a0a8", "#6c3c70")
    ring(b)
    b.prop("sixth_ship", 4, 84, 26, 90, 0.05, 4, 0)
    b.hills(b.line_ - 1, 2, "#5c4c78", 3, seed=3)
    for x in (-46, 46):
        b.prop("or_banner", x, b.line_ - 4, 44, out=5)
    crowd(b, 132, b.line_ - 7, 23, 10, 7, "clasp", 26)


def b_lure(b):
    """The sixth ship drawing the swarm away, burning."""
    b.stars(22)
    b.prop("sixth_ship", 0, 78, 26, 90, 0.05, 3, 0)
    for x, z, r in ((-34, 100, 6), (-8, 90, 7), (26, 92, 7), (44, 82, 5)):
        d = np.hypot(b.x - x, b.z - z) + b.r.random((b.nx, b.nz)) * 2.5
        for q, c in ((r + 2, "ember"), (r, "#e8783c"), (r * 0.5, "#ffdc90")):
            b.lay(d < q, c, 5)
    for x, z in ((-58, 88), (58, 100), (-52, 72), (60, 74)):
        b.prop("vharr_interceptor", x, z, 8, 90, 0.05, 4, 40)
    b.hills(b.line_ + 6, 6, "#7c3044", 1, 20, 5)
    b.hills(b.line_ - 1, 2, "#5c3044", 3, seed=3)
    crowd(b, 132, b.line_ - 7, 23, 10, 7, "clasp", 26)


def b_trade(b):
    """The Light handed to the Vharr, forty lives handed back."""
    b.stars(8)
    n = np.hypot(b.x / 1.25, b.z - b.line_)
    b.lay((n < 58) & (b.z > b.line_ - 4), "#5c1424", 1)
    b.lay((n < 58) & (np.abs(np.sin(np.arctan2(b.z - b.line_, b.x / 1.25) * 7)) > 0.93), "#2c0c18", 1)
    b.lay((n < 26) & (b.z > b.line_ - 4), "#1c0810", 2)
    for x in (-62, -44, 44, 62):
        b.prop("md_vharr_column", x, b.line_ - 5, 68 if abs(x) > 50 else 56, 0, 0.12, 4)
    b.hills(b.line_ - 1, 2, "#6c2434", 3, seed=3)
    crowd(b, 132, b.line_ - 7, 23, 10, 7, "clasp", 26)
    b.prop("light_lamp", 25, b.line_ - 7, 30, out=6)


def b_light(b):
    """The Light on over Highbank, every ship steering by it."""
    b.stars(16)
    b.moon(48, 94, 15, "#c8d4f0", "#6478a8")
    beams(b, 0, 99, (18, 52, 128, 162, 200, 340), "#ecdc98")
    ring(b, 0.15)
    b.prop("lane_spire_concord", 0, b.line_ - 4, 62, 30, 0.0, 3)
    b.prop("light_lamp", 0, 90, 20, out=5)
    for n, x, z, h, y in (("ship_sparrow", -52, 98, 8, 0), ("ship_teamster", 50, 78, 9, 0), ("oruun_skiff", -46, 78, 8, 180)):
        b.prop(n, x, z, h, y, 0.0, 5, 30)
    b.hills(b.line_ - 1, 2, "#4c608c", 3, seed=3)
    crowd(b, 132, b.line_ - 7, 23, 10, 7, "wave0", 26)


def b_after_home(b):
    b.stars(20)
    ring(b)
    b.prop("sixth_ship", 0, 112, 18, 90, 0.05, 4, 0)
    crowd(b, 84, b.line_ + 6, 30, 5, 4, "clasp", 0, 0.3)
    crowd(b, 78, b.line_ - 6, 42, 3, 6)
    for x in (-20, 20):
        b.prop("or_lantern", x, b.line_ - 6, 30, out=7)


def b_after_bells(b):
    b.stars(24)
    for x, h, z in ((-32, 34, 96), (32, 34, 96), (-22, 26, 104), (22, 26, 104)):
        b.prop("keep_bell", x, z - 34, h, 0, 0.4, 2)
    b.prop("keep_bell", 0, b.line_ + 6, 62, out=4)
    crowd(b, 80, b.line_ - 6, 26, 5, 6)
    for x in (-10, 10):
        b.prop("mem_lights_0", x, b.line_ - 6, 9, out=7)


def b_after_nolight(b):
    b.prop("light_door", 0, b.line_ - 2, 84, 0, 0.1, 2)
    for x in (-36, 36):
        b.prop("holt_flag", x, b.line_ - 2, 74, 0, 0.1, 3)
    b.prop("light_cradle", 0, b.line_ - 6, 26, out=5)
    for x in (-27, 27):
        b.prop(person("folk_c_brandt_idle", "folk_c_brandt_a_fold", "folk_head_c_brandt"), x, b.line_ - 6, 46, -x * 0.4, out=7)


def b_after_light(b):
    b.stars(20)
    beams(b, 0, 122, (10, 48, 90, 132, 170, 208, 332), "#ecdc98")
    b.prop("lane_spire_concord", 0, b.line_ - 8, 72, 30, 0, 3)
    b.prop("light_lamp", 0, 108, 28, out=5)
    for n, x, z, h, y in (("ship_sparrow", -28, 92, 9, 0), ("ship_teamster", 28, 78, 9, 0), ("oruun_skiff", -28, 66, 8, 180)):
        b.prop(n, x, z, h, y, 0.0, 5, 30)


def ribbon(b):
    """The black ribbon over one corner."""
    q = b.x + b.nx / 2.0 + b.z - (b.nx + b.nz - 25)
    b.lay((q > -9) & (q < 2), "umbra_black", 7)
    b.lay(((q > -9) & (q < -7)) | ((q > 0) & (q < 2)), "gold2", 7)
    for x in (-32, 32):
        b.prop("mem_lights_0", x, b.line_ - 9, 16, x, 0, 7)


def b_roake(b):
    b.stars(14)
    for x, h, y in ((-26, 40, 30), (28, 46, -30)):
        b.prop("lm_megadish", x, b.line_ - 4, h, y, 0.25, 2)
    ribbon(b)


def b_corran(b):
    b.stars(14)
    b.moon(24, 76, 13, "#d89c78", "#7c4434")
    b.prop("ship_teamster", -18, 78, 14, 90, 0.2, 3, 10)
    b.hills(b.line_, 6, "#5c3034", 2, 12, 4)
    ribbon(b)


def b_fenn(b):
    for x in (-32, 32):
        b.prop("bd_truss", x, b.line_ - 4, 54, 90, 0.2, 2)
    b.hills(b.line_ + 2, 10, "#1c4c4c", 1, 10, 4)
    ribbon(b)


def b_marr(b):
    b.stars(12)
    b.moon(-22, 74, 15, "#c8706c", "#5c1c2c")
    for x in (-34, 34):
        b.prop("ter_lamp", x, b.line_ - 4, 46, 0, 0.1, 3)
    b.hills(b.line_, 5, "#4c1828", 2, 14, 4)
    ribbon(b)


def b_teague(b):
    b.prop("rust_capital", 0, 66, 22, 90, 0.2, 2, 20)
    for x, z, r in ((-22, 80, 5), (8, 76, 6), (27, 72, 4)):
        d = np.hypot(b.x - x, b.z - z) + b.r.random((b.nx, b.nz)) * 2
        for q, c in ((r + 1.5, "ember"), (r, "#e8783c"), (r * 0.5, "#ffdc90")):
            b.lay(d < q, c, 4)
    b.hills(b.line_, 5, "#5c2418", 2, 14, 4)
    ribbon(b)


def b_sorrel(b):
    for x, h in ((-32, 58), (32, 58)):
        b.prop("sf_relic_spire", x, b.line_ - 4, h, 0 if x < 0 else 180, 0.1, 3)
    b.prop("light_case_0", 0, b.line_ - 2, 62, 0, 0.3, 2)
    ribbon(b)


# --------------------------------------------------------------------- all

# name: who, their pose, how far on in the fight, turned, tilted, what of them
# shows; sky from the top; what is behind; words; the ink of each; the tube
MURALS = {
    "ivy": (("ivy", "rage", 0, -16, 0, (0, 1, 0.30, 1)), ["#0b1a26", "#123038", "#1f4c50", "#3f7a6c"], b_ivy, ["IVY SORROW", "DUG HER OWN GRAVE"], ("fire_white", "red"), "neon_red"),
    "king": (("king", "rage", 1, -10, 0, (0, 1, 0.24, 1)), ["#120a20", "#1a0f30", "#241640"], b_king, ["THE CROWNLESS KING", "NOBODY KNELT"], ("fire_white", "red"), "neon_violet"),
    "dax": (("dax", "aim", 1, 62, 0, (0, 1, 0.26, 1)), ["#081624", "#0e2438", "#173a56", "#2a5f80"], b_dax, ["DAX HOLLOW", "PAID THE TOLL"], ("fire_white", "orange"), "neon_cyan"),
    "tinman": (("tinman", "rage", 2, -14, 0, (0, 1, 0.28, 1)), ["#1e0d0a", "#3a1810", "#6a2c14", "#a84c1c"], b_tinman, ["THE TINMAN", "SOLD FOR SCRAP"], ("fire_white", "orange"), "neon_amber"),
    "vesna": (("vesna", "glide", 0, -12, 0, (0, 1, 0.20, 1)), ["#14122c", "#2c2450", "#5c4070", "#a86c68"], b_vesna, ["SANNA KROLL", "HEARD YOU LAND"], ("fire_white", "orange"), "neon_violet"),
    "keeper": (("keeper", "toll_up", 1, -14, 0, (0, 1, 0.22, 1)), ["#081420", "#102c44", "#1c4a68", "#3c7088"], b_keeper, ["THE GRAVEKEEPER", "PLOT FILLED"], ("fire_white", "orange"), "neon_cyan"),
    "malo": (("malo", "stalk", 0, 14, 0, (0, 1, 0.26, 1)), ["#3c1c34", "#74343c", "#b45c44", "#e8a068"], b_malo, ["TWO-COAT MALO", "OUT OF COATS"], ("fire_white", "red"), "neon_amber"),
    "vale": (("vale", "bow", 0, -18, 0, (0, 1, 0.24, 1)), ["#0a100e", "#14201a", "#223626", "#3c4c30"], b_vale, ["ORRIN VALE", "PAID IN FULL"], ("fire_white", "orange"), "neon_amber"),
    "marshal": (("marshal", "salute", 0, 24, 0, (0, 1, 0.24, 1)), ["#1c4870", "#3874a0", "#64a0c4", "#a0cce0"], b_marshal, ["THE GLASS MARSHAL", "NEVER SAW IT"], ("fire_white", "red"), "neon_cyan"),
    "greenwing": (("greenwing", "wings", 0, -12, 0, (0, 1, 0.22, 1)), ["#06180f", "#0c2c1c", "#16482c", "#2c6c38"], b_greenwing, ["GREENWING", "LIGHTS OUT"], ("fire_white", "orange"), "green_glow"),
    "thorn": (("thorn", "rage", 0, -16, 0, (0, 1, 0.24, 1)), ["#1c0816", "#481424", "#842c30", "#c05c40"], b_thorn, ["THORNMOTHER", "CALLED OFF THE HUNT"], ("fire_white", "orange"), "neon_red"),
    "warden": (("warden", "sing", 0, -14, 0, (0, 1, 0.24, 1)), ["#14040e", "#340a1c", "#5c142c", "#8c2c34"], b_warden, ["THE BROOD WARDEN", "SLEEPS AT LAST"], ("fire_white", "orange"), "neon_pink"),
    "worm": (("worm", "mouth", 0, 90, 0, (-0.1, 1.1, 0.34, 1)), ["#4a3568", "#8a4f6c", "#c8745c", "#f0b478"], b_worm, ["THE GREAT WORM", "BIT OFF TOO MUCH"], ("fire_white", "orange"), "neon_amber"),
    "hill": (("hill", "roar", 0, -34, 0, (0, 1, 0, 1)), ["#3c74a8", "#649cbc", "#98bcbc", "#dccc9c"], b_hill, ["THE HILLBACK", "OVER THE HILL"], ("fire_white", "orange"), "green_glow"),
    "kraken": (("krak", "rise", 0, 0, 0, (0, 1, 0, 1)), ["#08142c", "#123450", "#1c6070", "#4c9c98"], b_kraken, ["THE ICE KRAKEN", "ON THE ROCKS"], ("fire_white", "cyan"), "neon_cyan"),
    "ray": (("ray", "stone-up", 0, 30, 26, (0, 1, 0, 1)), ["#0e0c24", "#241f4c", "#40387c", "#7468a4"], b_ray, ["THE STORM RAY", "BROUGHT TO EARTH"], ("fire_white", "orange"), "neon_violet"),
    "stilt": (("stilt", "walk", 0, 20, 0, (0, 1, 0, 1)), ["#143450", "#286870", "#64a08c", "#dcc084"], b_stilt, ["THE STILTWALKER", "CUT DOWN TO SIZE"], ("fire_white", "orange"), "green_glow"),
    "crab": (("crab", "smash", 0, 14, 8, (0, 1, 0, 1)), ["#200c1c", "#541c20", "#983c24", "#e07c3c"], b_crab, ["THE VOLCANO CRAB", "BOILED OVER"], ("fire_white", "orange"), "neon_red"),
}


# name: the same, with nobody in it: the game stands you there (aftermath.gd)
YOU = {
    "home": (None, ["#1c1240", "#48286c", "#8c4c84", "#dc9484"], b_home, ["BROUGHT HER HOME", "AND ALL FORTY SANG"], ("fire_white", "orange"), "neon_amber"),
    "lure": (None, ["#180a24", "#481830", "#8c3038", "#d87848"], b_lure, ["SHE SANG THEM IN", "FORTY GOT OUT"], ("fire_white", "orange"), "neon_amber"),
    "trade": (None, ["#14040e", "#380a18", "#701828", "#a83c38"], b_trade, ["ONE LIGHT", "FOR FORTY LIVES"], ("fire_white", "red"), "neon_red"),
    "light": (None, ["#101c44", "#28407c", "#5878a8", "#dcb884"], b_light, ["LIT IT FOR ALL", "STEER BY IT"], ("fire_white", "orange"), "neon_amber"),
}
TALL = (48, 78, 24)              # a poster
POSTERS = {
    "after_home": (None, ["#1c1240", "#48286c", "#8c4c84", "#dc9484"], b_after_home, ["SHE'S", "HOME"], ("fire_white", "orange"), "neon_violet", TALL),
    "after_bells": (None, ["#0c1434", "#1c2c5c", "#3c5088", "#7078a8"], b_after_bells, ["SIX", "BELLS"], ("fire_white", "orange"), "neon_cyan", TALL),
    "after_nolight": (None, ["#14161c", "#2c1c24", "#4c2028", "#6c2c30"], b_after_nolight, ["WHAT", "LIGHT?"], ("fire_white", "red"), "neon_red", TALL),
    "after_light": (None, ["#101c44", "#28407c", "#5878a8", "#dcb884"], b_after_light, ["THE LIGHT", "IS ON"], ("fire_white", "orange"), "neon_amber", TALL),
}
SMALL = (44, 56, 16)             # the picture in a shrine


def dead(who, arms, sky, behind, first, last, tube):
    row = ("person", ("folk_c_%s_idle" % who, "folk_c_%s_a_%s" % (who, arms), "folk_head_c_%s" % who), 0, -12, 0, (0, 1, 0.34, 1.02))
    return (row, sky, behind, [first, last], ("fire_white", "orange"), tube, SMALL)


DEAD = {
    "roake": dead("roake", "fold", ["#100c28", "#281c4c", "#4c3068", "#885078"], b_roake, "SELA", "ROAKE", "neon_violet"),
    "corran": dead("corran", "hips", ["#140c1c", "#381c2c", "#6c3438", "#b8704c"], b_corran, "GIL", "CORRAN", "neon_amber"),
    "fenn": dead("fenn", "fold", ["#081c24", "#143c44", "#2c6464", "#7c9478"], b_fenn, "IDRIS", "FENN", "neon_cyan"),
    "marr": dead("marr", "fold", ["#10060e", "#30101c", "#5c1c2c", "#8c3c40"], b_marr, "YSOLDE", "MARR", "neon_red"),
    "teague": dead("teague", "hips", ["#1c0c0c", "#4c1c14", "#8c3c1c", "#d08444"], b_teague, "HALVARD", "TEAGUE", "neon_amber"),
    "sorrel": dead("sorrel", "fold", ["#0c1c3c", "#1c3c68", "#40689c", "#90a8b8"], b_sorrel, "BENEDEK", "SORREL", "neon_cyan"),
}
# a board of ad_signs.py somebody has been at with a spray can, in both its looks
SPOILED = {
    "vote_concord_3": ("vote_concord_3", "WHAT WAS|IN THE|VAULT?", "green_glow", [("20 YEARS IN A BOX", 0.84, 0.9, "neon_pink"), ("ASK HOLT", 0.11, 0.56, "neon_cyan")]),
    "lit_concord_3": ("vote_concord_3", "SHE READ|IT ALL|OUT", "fire_white", [("STEER BY IT", 0.84, 0.9, "neon_cyan"), ("HIGHBANK", 0.11, 0.6, "neon_pink")]),
}
ALL = {**{"mural_" + k: v for k, v in MURALS.items()}, **{"you_" + k: v for k, v in YOU.items()}, **POSTERS, **{"mem_" + k: v for k, v in DEAD.items()}}


def say(s, cap):
    """The word in blocks, its letters one by one, so an O stays round on both
    sides however small it is."""
    out = []
    for c in s:
        a = np.zeros((int(round(cap * 2)), max(2, int(cap * 0.7))), bool) if c == " " else S.word(c, cap, "bold")
        if c in "OD0":
            a = a.copy()
            n = 2 if cap >= 7 else 1
            for k in range(n):
                for r in (k, -1 - k):
                    a[r, :n - k] = a[r, a.shape[1] - n + k:] = False
                    if c == "D":
                        a[r, :n - k] = True
        out += [a, np.zeros((a.shape[0], 2 if cap >= 7 else 1), bool)]
    return np.concatenate(out[:-1], 1)


def fit(s, wide, cap):
    while cap > 3 and say(s, cap).shape[1] / 2.0 > wide:
        cap -= 0.5
    return cap


def build(key):
    """The board, standing upright."""
    who, sky, behind, rows, inks, tube, *more = ALL[key]
    W, H, TITLE = more[0] if more else (78, 62, 18)
    NX, NZ = W * 2 - 8, H * 2 - 8
    m = V.Model(W + 4, 34, H + 2)
    m.book = "calm"
    m.block(-W / 2, -1.5, 0, W / 2, 2, H, "umbra_black", 1.0)
    m.box(-W / 2 + 1, -2, 1, W / 2 - 1, -1.5, H - 1, "opt_iron2")
    b = Back(sky, sum(map(ord, key)), (NX, NZ), TITLE)
    behind(b)
    foot = b.z < 2 * TITLE - 1 + 1.5 * np.sin(b.x * 0.35)        # a dark foot for the words
    b.lay(foot, mix(L.hex_rgb(sky[0]), (0, 0, 0), 0.45), 0)
    face = int(round((-1.5 + m.sy / 4.0) * 2))                   # the row of cells just before the slab is face - 1
    i0, k0 = (m.sx - NX) // 2, 4
    flat = (b.out + 1) // 3                                      # seen from above whatever stands out hides what is under it
    for y in range(4):
        on = flat >= y
        m.g[i0:i0 + NX, face - 1 - y, k0:k0 + NZ][on] = b.pic[on]
    if who:
        g = figure_of(who, (NX, NZ), TITLE)
        x0, z0 = (m.sx - g.shape[0]) // 2, k0 + 2 * TITLE
        for y in range(g.shape[1]):
            part = m.g[x0:x0 + g.shape[0], face - 2 - OUT + y, z0:z0 + g.shape[2]]
            q = g[:part.shape[0], y, :part.shape[1]]
            part[q > 0] = q[q > 0]
        for y in range(face - 2, face - 1):                      # and what carries it, back to the wall
            part = m.g[x0:x0 + g.shape[0], y, z0:z0 + g.shape[2]]
            q = g[:part.shape[0], -1, :part.shape[1]]
            part[(q > 0) & (part == 0)] = q[(q > 0) & (part == 0)]
    m.g[i0:i0 + NX, :face - 1, k0:k0 + 2 * TITLE + 1] = 0       # nothing hangs before the words
    most = (8.5, 7.0) if TITLE == 18 else [(TITLE - 3) * q for q in ((0.45, 0.45) if len(rows) == 2 else (0.3, 0.3, 0.3))]
    caps = [fit(s, W - (9 if W > 60 else 6), cap) for s, cap in zip(rows, most)]
    gap = (TITLE - sum(caps)) / (len(rows) + 1.0)
    z = float(TITLE) + 2.0
    for s, ink, cap in zip(rows, inks, caps):
        a = say(s, cap)
        z -= cap + gap
        pad = np.pad(a, 1)
        halo = pad | np.roll(pad, 1, 0) | np.roll(pad, -1, 0) | np.roll(pad, 1, 1) | np.roll(pad, -1, 1)
        S.letters(m, halo, 0, z - 0.5, -2.0, 1.0, "umbra_black2")
        S.letters(m, a, 0, z, -3.0, 1.0, ink, {"red": "red_dark", "orange": "orange2"}.get(ink, "steel2"))
    edge(m, W, H, tube)
    return m


def edge(m, W, H, tube):
    """A line of light round it, in two lengths, as on the painted ones."""
    x1, z1 = W / 2 - 0.5, H - 0.5
    for box in ((-x1, H * 0.36, 0.8 - x1, z1), (-x1, z1 - 0.8, W * 0.18, z1), (x1 - 0.8, 1, x1, H * 0.64), (-W * 0.18, 1, x1, 1.8)):
        m.box(box[0], -2.5, box[1], box[2], -1.5, box[3], tube)


_fig = {}


def figure_of(who, size, title):
    if who not in _fig:
        _fig[who] = drawn(*who, size, title)
    return _fig[who]


def sprayed(key, kind):
    """The board as it hangs, its front painted over where the letters run."""
    under, text, col, more = SPOILED[key]
    name = "vx_as_%s_%s" % (kind, under)
    g = L.read_vox(os.path.join(L.SOURCE, name + ".vox"))
    m = V.Model(g.shape[0] / 2.0, g.shape[1] / 2.0, g.shape[2] / 2.0)
    m.g[:] = g
    no = int(np.asarray(Image.open(os.path.join(L.OUT, name + ".png")))[0, 0, 3])
    m.book = {n: k for k, n in L.BOOK_NO.items()}.get(no)
    w, h = g.shape[0], g.shape[2]
    r = np.random.default_rng(len(text))
    rows = [(t, 0.27 + 0.2 * i, 0.86, 0.19, col, True) for i, t in enumerate(text.split("|"))]
    rows += [(t, y, wide, 0.1, c, False) for t, y, wide, c in more]
    for t, y, wide, tall, c, big in rows:
        a = np.zeros((h, w), bool)
        if big:                                                  # with a fat marker, or small and neat
            im = Image.new("L", (w * 4, h * 4), 0)
            size = 200
            while True:
                f = G.font("permanent-marker", size)
                q = f.getbbox(t)
                if q[2] - q[0] <= w * 4 * wide and q[3] - q[1] <= h * 4 * tall:
                    break
                size -= 2
            ImageDraw.Draw(im).text((w * 2 - (q[0] + q[2]) / 2, h * 4 * y - (q[1] + q[3]) / 2), t, font=f, fill=255)
            a = np.asarray(im.resize((w, h), Image.BOX)) > 118
        else:
            q = say(t, fit(t, w / 2.0 * wide, 6.0))
            j, i = int(h * y) - q.shape[0] // 2, (w - q.shape[1]) // 2
            a[j:j + q.shape[0], i:i + q.shape[1]] = q
        for x in r.choice(np.nonzero(a.any(0))[0], 5 if big else 2):      # runs of paint
            z = np.nonzero(a[:, x])[0].max()
            a = a.copy()
            a[z:z + r.integers(3, 11), x] = True
        halo = a | np.roll(a, 1, 0) | np.roll(a, -1, 0) | np.roll(a, 1, 1) | np.roll(a, -1, 1)
        for on, mat in ((halo, "umbra_black2"), (a, c)):
            on = on[::-1].T & (m.g > 0).any(1)
            i, k = np.nonzero(on)
            j = (m.g > 0).argmax(1)[i, k]
            m.g[i, j, k] = L.M[mat]
    return m


def look(m, path, k=5):
    """A rough picture of the front, lit from the upper left."""
    g = m.g
    on = g > 0
    d = np.where(on.any(1), on.argmax(1), 99)
    c = np.take_along_axis(g, np.minimum(d, g.shape[1] - 1)[:, None], 1)[:, 0]
    pal = np.zeros((256, 3))
    for i, q in enumerate(L.MATERIALS):
        pal[i] = L.hex_rgb(q[1])
    for i, q in enumerate(L.BOOKS.get(m.book, [])):
        pal[L.BOOK0 + i] = L.hex_rgb(q[1])
    up, left = np.roll(d, -1, 1), np.roll(d, 1, 0)
    lit = 1.0 + 0.10 * np.clip(up - d, -3, 3) + 0.08 * np.clip(left - d, -3, 3)
    im = np.clip(pal[c] * np.clip(lit, 0.5, 1.4)[..., None] * (d < 99)[..., None], 0, 255).astype(np.uint8)
    im = im.transpose(1, 0, 2)[::-1]
    Image.fromarray(im).resize((im.shape[1] * k, im.shape[0] * k), Image.NEAREST).save(path)


def main():
    a = sys.argv[1:]
    out = a[a.index("--look") + 1] if "--look" in a else None
    want = [q for q in a if q in ALL or q in SPOILED] or list(ALL) + list(SPOILED)
    spoiled = [(q, kind) for q in want if q in SPOILED for kind in ("tube", "relief")]
    want = [q for q in want if q in ALL]
    if out:
        for key, kind in spoiled:
            look(sprayed(key, kind), os.path.join(out, "%s_%s.png" % (kind, key)))
        for key in want:
            look(build(key), os.path.join(out, key + ".png"))
        return
    path = os.path.join(L.REPO, "godot", "assets", "ad_boards.json")
    size = {}
    for key, kind in spoiled:
        size["%s_spoiled_%s" % (kind, key)] = json.load(open(path))["%s_%s" % (kind, SPOILED[key][0])]
        sprayed(key, kind).export("vx_as_%s_spoiled_%s" % (kind, key), blend=False, preview=False)
    for key in want:
        m = build(key)
        W, H = (ALL[key][6] if len(ALL[key]) > 6 else (78, 62))[:2]
        size[key] = [W, H] + [int(q) for q in L.hex_rgb(L.MATERIALS[V.M[ALL[key][5]]][1])]
        m = S.lean(m, W, H)
        m.book = "calm"
        top = int(m.heights().max()) + 1
        b = buildkit.Build(m.sx, m.sy, top, m.book)              # too wide for one sheet: in slabs, like a house
        b.g[:] = m.g[:, :, :top]
        b.extra["fine"] = 0.5
        b.hollow = True
        b.most = 26                                              # it leans: low slabs are much shallower
        print(key, m.g.shape, "%.1f MB, %d slabs" % (lambda r: (r[0], len(r[1])))(b.save("vx_as_" + key)))
    with open(path + ".lock", "w") as lock:                      # several of these may run side by side
        fcntl.flock(lock, fcntl.LOCK_EX)
        listed = json.load(open(path))
        listed.update(size)
        with open(path, "w") as f:
            f.write("{\n" + ",\n".join('"%s": %s' % (k, json.dumps(v)) for k, v in listed.items()) + "\n}\n")
    os.remove(path + ".lock")


if __name__ == "__main__":
    main()
