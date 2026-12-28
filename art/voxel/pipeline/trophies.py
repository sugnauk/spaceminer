"""The giants you killed as toy figures, each on a display stand in your armoury
(godot/src/planets/giants/giants.gd draw_figure). Run from the repo root:

    godot --headless --path godot -s res://tools/trophy_pose.gd -- /tmp/poses
    python3 art/voxel/pipeline/trophies.py /tmp/poses [names...] [--fast]

  vx_gb_trophy_stand, _gold   the stand, and the one for an Elite kill
  vx_gb_trophy_<kind>         (seven of the planets, nine of space) the whole beast in small, in a scene of its country
                              that fills the stand's top; its water and lava move
  vx_gb_toy_<bit>             what drifts through the scenes (BITS)

A figure is the beast itself: trophy_pose.gd poses it with the code that draws
it in its fight and lists its parts; here they are put together and cut into
one small model at one voxel size. Run both again after changing a giant.
Without /tmp/poses only the stands can be made.

Places here are the game's: x east, y south (towards you), z up. A model's own
y runs the other way, so grids are turned over going in and coming out.
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402
from scipy.ndimage import distance_transform_edt, uniform_filter  # noqa: E402

import voxlib  # noqa: E402
from finer import V, noise3  # noqa: E402

CELL = 0.4                     # a figure's cells, in voxels
WORLD = 1.5                    # units of the game to a voxel (voxel.gd VOXEL)
LOOKS = 3                      # looks into a cell each way
_parts = {}
_skins = {}


def part(name):
    """A model as the game has it: its grid with y the game's way, its cell and its book."""
    if name not in _parts:
        with open(os.path.join(voxlib.OUT, name + ".json")) as f:
            man = json.load(f)
        a = np.asarray(Image.open(os.path.join(voxlib.OUT, name + ".png")).convert("RGBA"))
        w, h, d, pad = int(man["w"]), int(man["h"]), int(man["depth"]), int(man["pad"])
        g = a[:, w:w * (1 + d)].reshape(h, d, w, 4)
        g = np.where(g[..., 3] > 0, g[..., 0], 0).transpose(2, 0, 1)[pad:w - pad, pad:h - pad]
        _parts[name] = (g, float(man.get("fine", 1.0)), int(a[0, 0, 3]))
    return _parts[name]


def skin(name):
    """The same grid with all its inside in the colours of its skin: small as a toy, a dark core shows through a painted hide."""
    if name not in _skins:
        src = part(name)[0]
        p = np.pad(src, 1) > 0
        deep = p[1:-1, 1:-1, 1:-1] & p[:-2, 1:-1, 1:-1] & p[2:, 1:-1, 1:-1] & p[1:-1, :-2, 1:-1] & p[1:-1, 2:, 1:-1] & p[1:-1, 1:-1, :-2] & p[1:-1, 1:-1, 2:]
        at = distance_transform_edt((src == 0) | deep, return_distances=False, return_indices=True)
        _skins[name] = np.where(deep, src[tuple(at)], src)
    return _skins[name]


TOP = (23.6, 16.6)                                             # half the stand's top


def rim(x, y, half=TOP, r=3.6):
    """How far outside the stand's top a place is (less than 0: on it)."""
    a, b = np.abs(x) - half[0] + r, np.abs(y) - half[1] + r
    return np.hypot(np.maximum(a, 0), np.maximum(b, 0)) + np.minimum(np.maximum(a, b), 0) - r


def near(on, n):
    """on, n cells wider all round."""
    for _ in range(n):
        p = np.pad(on, 1)
        on = p[1:-1, 1:-1] | p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]
    return on


def bump(x, y, at, h, w):
    return h * np.exp(-((x - at[0]) ** 2 + (y - at[1]) ** 2) / w ** 2)


def track(x, y, pts):
    """How far a place is from a line through pts, and how far along it, 0 to 1."""
    best, along = np.full(np.broadcast(x, y).shape, 1e9), np.zeros(np.broadcast(x, y).shape)
    n = len(pts) - 1
    for i in range(n):
        (ax, ay), (bx, by) = pts[i], pts[i + 1]
        u = np.clip(((x - ax) * (bx - ax) + (y - ay) * (by - ay)) / ((bx - ax) ** 2 + (by - ay) ** 2), 0, 1)
        d = np.hypot(x - ax - u * (bx - ax), y - ay - u * (by - ay))
        along = np.where(d < best, (i + u) / n, along)
        best = np.minimum(best, d)
    return best, along


class Figure:
    def __init__(self, k, size, mid, ground):
        """k: how much smaller than life. size: the box, in voxels. mid: the
        place in the pose that stands over the middle. ground: how high the
        ground it stands on is above the foot of the model."""
        self.k, self.ground = k / WORLD, ground
        self.g = np.zeros([int(round(q / CELL / 2)) * 2 for q in size], np.uint8)
        self.half = np.array([self.g.shape[0], self.g.shape[1], 0]) * CELL / 2
        self.mid = np.array([mid[0], mid[1], 0.0])
        self.book = 0
        self.beast = None                                      # what the beast itself fills
        self.skinned = False                                   # whether its parts are looked at skin only (skin())
        self.clear = {}                                        # {model: materials of it that are glass: left out, so you see in}

    def axes(self):
        return [(np.arange(n) + 0.5) * CELL - h for n, h in zip(self.g.shape, self.half)]

    def grid(self):
        x, y, z = self.axes()
        return x[:, None, None], y[None, :, None], z[None, None, :]

    def pose(self, path, half=TOP, feet=7.0, change=None):
        with open(path) as f:
            parts = json.load(f)["parts"]
        if change:
            change(parts)
        self.fitted(lambda: [self.put(*p) for p in parts], half, feet)

    def fitted(self, draw, half=TOP, feet=7.0):
        """Let draw() put the beast down so that nothing hangs off its stand (Angus): moved over the middle, and
        smaller where that is not enough. Only what is well up in the air (over feet) may reach out at the back, where you
        see it above the scene, not beside it."""
        draw()
        on = self.g > 0
        x, y, z = self.axes()
        low = on[:, :, z < self.ground + feet].any((0, 2))
        wide, deep = x[on.any((1, 2))], y[on.any((0, 2))]
        back = y[low][0] if low.any() else deep[0]
        room = [2 * (h - 0.6) for h in half]
        s = min(1.0, room[0] / (wide[-1] - wide[0]), room[1] / (deep[-1] - back))
        move = []
        for lo, hi, h in ((wide[0] * s, wide[-1] * s, half[0] - 0.6), (back * s, deep[-1] * s, half[1] - 0.6)):
            move.append(max(-h - lo, 0) + min(h - hi, 0))
        if s < 1 or any(move):
            self.k *= s
            self.mid[:2] -= np.array(move) / self.k
            self.g[:] = 0
            draw()
            print("  %.2f as big, moved %.1f, %.1f" % (s, *move))
        self.beast = self.g > 0

    def put(self, name, at, bx, by, bz, pivot, only, low, upto):
        src, cell, book = part(name)
        if book:
            assert self.book in (0, book), "two books of colours in one figure"
            self.book = book
        if self.skinned:
            src = skin(name)
        at = (np.asarray(at, float) - self.mid) * self.k + (0, 0, self.ground)
        b = np.stack([bx, by, bz], 1) * self.k
        size = np.array(src.shape) * cell
        foot = np.array([-size[0] / 2, -size[1] / 2, 0.0])
        lo, hi, pivot = foot.copy(), foot + size, np.asarray(pivot, float)
        if only:
            lo[1], hi[1] = max(lo[1], only[0]), min(hi[1], only[1])
        hi[0] = min(hi[0], upto)
        if (hi <= lo).any():
            return
        c = at + (np.array([[(lo, hi)[i >> a & 1][a] for a in range(3)] for i in range(8)]) - pivot) @ b.T
        a = np.maximum(np.floor((c.min(0) + self.half) / CELL), 0).astype(int)
        z = np.minimum(np.ceil((c.max(0) + self.half) / CELL), self.g.shape).astype(int)
        if (z <= a).any():
            return
        inv = np.linalg.inv(b)
        votes = np.zeros((*(z - a), 256), np.uint8) if np.prod(z - a) < 4e6 else None
        assert votes is not None, name + " is too big"
        o = (np.arange(LOOKS) + 0.5) / LOOKS
        ax = [((np.arange(p, q)[:, None] + o) * CELL - h).ravel() for p, q, h in zip(a, z, self.half)]
        P = np.stack(np.meshgrid(*ax, indexing="ij"), -1)
        q = (P - at) @ inv.T + pivot
        i = np.floor((q - foot) / cell).astype(int)
        ok = ((i >= 0) & (i < src.shape)).all(-1) & ((q >= lo) & (q < hi)).all(-1) & (P[..., 2] >= (low - 1e-6) * self.k + self.ground)
        v = np.zeros(ok.shape, np.uint8)
        v[ok] = src[tuple(i[ok].T)]
        if name in self.clear:
            v[np.isin(v, [V.M[q] for q in self.clear[name]])] = 0
        w = np.stack(np.nonzero(v), 1)
        if len(w) == 0:
            return
        np.add.at(votes, (*(w // LOOKS).T, v[tuple(w.T)]), 1)
        full = votes.sum(-1, dtype=int)
        on = full >= LOOKS ** 3 * 0.26
        view = self.g[tuple(slice(p, r) for p, r in zip(a, z))]
        view[on] = votes.argmax(-1)[on]

    def fill(self, on, mat, over=False):
        on = np.broadcast_to(on, self.g.shape)
        self.g[on if over else on & (self.g == 0)] = V.M[mat]

    def flat_noise(self, scale, seed):
        return noise3(self.g.shape[:2] + (1,), scale, seed)

    def on(self, *mats):
        return np.isin(self.g, [V.M[q] for q in mats])

    def land(self, h, mats, cut, seed):
        """A block of country that fills the stand's top from edge to edge, cut
        off square like a slice of cake. h (x, y, n, fine) -> how high the
        ground is; mats: the ground and its two other tones; cut: the layers
        seen in the cut sides from the top down, [how deep it goes, material, seam]."""
        X, Y, Z = self.grid()
        n, fine = self.flat_noise(12, seed), self.flat_noise(3.2, seed + 1)
        edge = rim(X, Y)
        top = np.broadcast_to(h(X, Y, n, fine), n.shape)
        self.top, self.edge = top, edge
        land = (edge < 0) & (Z < top - 0.8 * np.clip(1 + edge / 0.8, 0, 1)) & (self.g == 0)
        t = np.broadcast_to(n * 0.6 + fine * 0.4, self.g.shape)
        self.g[land] = V.M[mats[0]]
        self.g[land & (t > 0.52)] = V.M[mats[1]]
        self.g[land & (t < 0.36)] = V.M[mats[2]]
        deep = top - Z + (self.flat_noise(7, seed + 2) - 0.5) * 1.6
        side = land & (edge > -1.3)
        last = 0.9
        for to, mat, seam in cut:
            band = side & (deep >= last) & (deep < to)
            self.g[band] = V.M[mat]
            self.g[band & (np.sin(Z * 3.1 + n * 9) > 0.72)] = V.M[seam]
            last = to
        return top

    def pour(self, where, level, mat, bank=None):
        """Liquid lying at one height (or a height a place) in a bed cut out of
        the land: it runs over the edge of the stand where the bed does."""
        Z = self.grid()[2]
        where = np.broadcast_to(where, self.g.shape[:2] + (1,)) & (self.edge < 0)
        ground = self.g > 0
        if self.beast is not None:
            ground = ground & ~self.beast
        self.g[ground & where & (Z >= level)] = 0
        self.g[where & (Z < level) & (Z >= level - 1.2) & (ground | (self.g == 0))] = V.M[mat]
        if bank:
            wide = near(where[..., 0], 2)[..., None] & ~where & (self.edge < 0)
            self.g[ground & wide & (Z > level - 1.5) & (Z < self.top)] = V.M[bank]

    def spike(self, x, y, h, r, mats, seed, lean=(0.0, 0.0), foot=0.0, sharp=1.0):
        """A crag, a tree or a tooth of ice: wide below, a point above."""
        X, Y, Z = self.grid()
        u = np.clip((Z - foot) / h, 0, 1)
        n = noise3(self.g.shape, 4.0, seed)
        cx, cy = X - x - lean[0] * u * h, Y - y - lean[1] * u * h
        a = np.arctan2(cy, cx)
        wide = r * (1 - u ** sharp) * (0.78 + 0.45 * n + 0.12 * np.sin(a * 5 + seed))
        on = (np.hypot(cx, cy) < wide) & (Z >= foot) & (Z < foot + h) & (self.edge < -0.2) & (self.g == 0)
        lit = np.broadcast_to(np.sin(a * 5 + seed + n * 4), on.shape)
        self.g[on] = V.M[mats[0]]
        self.g[on & (lit > 0.45)] = V.M[mats[1]]
        self.g[on & (lit < -0.55)] = V.M[mats[2]]

    def slab(self, at, r, thick, tilt, mats, seed):
        """A broken plate (ice, crust) lying at a slant: mats top and side."""
        X, Y, Z = self.grid()
        x, y = X - at[0], Y - at[1]
        rng = np.random.default_rng(seed)
        far = np.max([(x * math.cos(q) + y * math.sin(q)) / w for q, w in
                      [(k * math.tau / 6 + rng.uniform(-0.35, 0.35), r * rng.uniform(0.75, 1.1)) for k in range(6)]], 0)
        z = Z - at[2] - x * tilt[0] - y * tilt[1]
        on = (far < 1) & (z < 0) & (z > -thick) & (self.edge < 0) & (self.g == 0)
        self.g[on] = V.M[mats[1]]
        self.g[on & (z > -0.55)] = V.M[mats[0]]

    def columns(self, where, h, size, mats, seed):
        """Basalt: six-sided columns that stand to their own heights. h (x, y) at a column's middle."""
        X, Y, Z = self.grid()
        i, j = np.meshgrid(np.arange(-24, 25), np.arange(-24, 25), indexing="ij")
        rng = np.random.default_rng(seed)
        px, py = ((i + 0.5 * (j % 2)) * size).ravel(), (j * size * 0.866).ravel()
        x, y = (np.broadcast_to(q[..., 0], self.g.shape[:2]) for q in (X, Y))
        d = np.hypot(x[..., None] - px, y[..., None] - py)
        o = np.argsort(d, -1)[..., :2]
        near1, near2 = (np.take_along_axis(d, o[..., k:k + 1], -1)[..., 0] for k in (0, 1))
        k = o[..., 0]
        tall = np.round((h(px, py) + rng.uniform(-1.4, 1.4, len(px))) / 0.8) * 0.8
        top, seam = tall[k][..., None], (near2 - near1 < 0.42)[..., None]
        on = where & (Z < top - 0.8 * seam) & (self.edge < 0) & (self.g == 0)
        tone = rng.integers(0, 2, len(px))[k][..., None]
        self.g[on] = V.M[mats[0]]
        self.g[on & (tone == 1)] = V.M[mats[1]]
        self.g[on & seam] = V.M[mats[2]]
        self.g[on & ~seam & (Z > top - 0.5)] = V.M[mats[3]]

    def done(self, half=TOP):
        g = self.g
        X, Y, _ = self.grid()
        out = (np.abs(X) > half[0] + 0.2) | (np.abs(Y) > half[1] + 0.2)
        g[np.broadcast_to(out, g.shape) & ~(self.beast if self.beast is not None else False)] = 0      # its scene ends where the stand does
        x, y, z = (np.nonzero((g > 0).any(tuple(q for q in range(3) if q != a)))[0] for a in range(3))
        if g[0].any() or g[-1].any() or g[:, 0].any() or g[:, -1].any() or g[:, :, -1].any():
            print("  cut off at the edge of its box")
        nx, ny = (max(m - int(q[0]), int(q[-1]) + 1 - m) + 1 for q, m in ((x, g.shape[0] // 2), (y, g.shape[1] // 2)))
        g = np.pad(g, ((1, 1), (1, 1), (0, 2)))                        # no more box than it fills: a sheet has only so much room
        cx, cy = g.shape[0] // 2, g.shape[1] // 2
        g = g[cx - nx:cx + nx, cy - ny:cy + ny, :int(z[-1]) + 3]
        m = voxlib.Model(1, 1, 1)
        m.g = g[:, ::-1].copy()
        m.sx, m.sy, m.sz = m.g.shape
        m.extra.update({"fine": CELL, "true_shade": True})
        m.book = {i: n for n, i in voxlib.BOOK_NO.items()}.get(self.book)
        return m


# ---------------------------------------------------------------- the figures


def kraken(pose):
    """Up through the ice of its lake: broken plates round it, a pressure ridge
    behind, and the dark water under the ice in the cut sides."""
    f = Figure(0.174, (80, 72, 84), (0, 14), 7.2)
    f.pose(pose)
    X, Y, Z = f.grid()
    f.land(lambda x, y, n, q: 6.9 + 1.0 * (n > 0.42) + 0.9 * (n > 0.62) + 1.6 * np.clip((-y - 8) / 8, 0, 1) * (0.4 + n),
           ("ice_white", "ice_top", "ice_blue"), ((1.9, "ice_top", "ice_white"), (2.9, "ice_blue", "ice_white"), (4.2, "ice_deep", "ice_blue"), (99, "ice_dark", "ice_deep")), 5)
    hole = np.hypot(X / 1.22, Y - 0.5) + f.flat_noise(5, 9) * 4
    f.pour(hole < 13.0, 4.8, "liq_water", "ice_blue")
    a = np.arctan2(Y, X)
    crack = (np.abs(np.sin(a * 3.5 + f.flat_noise(7, 11) * 3)) < 0.07) & (hole >= 13)
    f.g[f.on("ice_white", "ice_top", "ice_blue") & ~f.beast & crack & (Z > f.top - 1.3)] = 0
    for i, (x, y, r, tx, ty) in enumerate(((-12.5, 8.8, 4.4, -0.55, 0.45), (12.0, 10.8, 4.0, 0.60, 0.40), (1.0, 13.4, 3.4, 0.15, 0.75), (-15.5, -4.0, 4.0, -0.75, 0.10), (16.4, -2.5, 4.0, 0.70, -0.1), (7.0, 13.6, 2.2, 0.3, 0.3), (-6.5, 13.4, 2.0, -0.3, 0.1))):
        f.slab((x, y, 8.6), r, 1.5, (tx, ty), ("ice_top", "ice_blue"), 60 + i)
    for i, (x, y, h, r, l) in enumerate(((-20.5, -12.5, 14, 4.0, 0.12), (-16.5, -14.0, 9.5, 3.4, 0.2), (-21, -6.5, 7, 2.8, 0.2), (19.5, -12.8, 11, 3.8, -0.16), (14.5, -14.2, 7.5, 3.0, -0.2), (21.3, -7.0, 6, 2.4, -0.2), (-21.3, 11.5, 4, 2.0, 0.2), (21.0, 12.5, 5, 2.2, -0.15))):
        f.spike(x, y, h, r, ("ice_white", "ice_top", "ice_blue"), 70 + i, (l, 0.05), 7.0, 1.7)
    f.g[(np.hypot(X - 18.2, Y - 6.0) < 0.35) & (Z < 16.5) & (Z > 7) & (f.g == 0)] = V.M["kr_beak"]          # someone marked thin ice
    f.g[(np.abs(Y - 6.0) < 0.3) & (X > 18.2) & (X < 21.4) & (np.abs(Z - 15.2) < 1.3 - (X - 18.2) * 0.3) & (f.g == 0)] = V.M["lamp_red"]
    return f.done()


def worm(pose):
    """Out of the side of a dune: a sunk ring where it broke the sand, wind-cut
    rock behind, and old bones in the layers below."""
    f = Figure(0.148, (96, 80, 84), (12, 14), 7.2)
    f.pose(pose)
    X, Y, Z = f.grid()

    def dune(x, y, n, q):
        crest = -7.5 + 3.0 * np.sin(x * 0.16 + 0.8)
        back = np.where(y < crest, np.exp(-((y - crest) / 9.0) ** 2), np.exp(-((y - crest) / 4.6) ** 2)) * (4.6 + 2.4 * np.sin(x * 0.19 + 2.2))
        ring = np.hypot(x + 2, (y + 3) * 1.15)
        pit = 1.9 * np.exp(-((ring - 9.5) / 2.2) ** 2) - 1.6 * np.exp(-(ring / 6.5) ** 2)
        tail = np.hypot(x + 17, y - 7)
        pit = pit + 1.3 * np.exp(-((tail - 5.5) / 1.4) ** 2)
        return 6.4 + back + pit + bump(x, y, (17, 13), 5.0, 6) + bump(x, y, (-5, 16), 1.8, 6) - bump(x, y, (6, 16), 1.6, 4) + 0.38 * np.sin(x * 0.9 + y * 1.5 + n * 6)
    f.land(dune, ("wm_crust", "wood_warm", "wm_sheen"), ((1.8, "wood_warm", "wm_crust"), (3.6, "wm_crust", "wm_sheen"), (5.0, "wm_sheen", "wood_warm"), (99, "wm_hide", "wm_sheen")), 21)
    rock = ("rust", "wood_warm", "wm_sheen")
    for i, (x, y, h, r, l) in enumerate(((20.0, -12.0, 15, 4.2, -0.10), (15.2, -14.0, 9.5, 3.2, 0.06), (21.5, -6.8, 6.5, 2.4, -0.1), (-21.0, -13.0, 13, 3.4, 0.12), (-20.4, 12.6, 6.5, 2.8, 0.1), (-16.4, 14.8, 3.2, 1.8, 0.1))):
        f.spike(x, y, h, r, rock, 80 + i, (l, 0.0), 5.0, 3.0)
    tall = f.on(*rock) & (Z > f.top + 0.4) & ~f.beast & (np.sin(Z * 1.7) > 0.55)       # its layers
    f.g[tall] = V.M["wm_hide"]
    burrow = np.hypot(X + 9.0, (Z - 2.9) * 1.1)                                         # its old tunnel, and what it ate
    front = (Y > 14.2) & ~f.beast & (f.g > 0)
    f.g[front & (burrow < 3.1)] = V.M["wm_hide2"]
    f.g[front & (burrow < 2.4)] = 0
    f.fill((burrow < 3.1) & (Y > 13.0) & (Y < 14.6), "wm_rim", True)
    for i in range(7):
        rib = np.abs(X - 4.0 - i * 1.6 - 0.12 * (4 - Z) ** 2) < 0.45
        f.g[front & (Y > 15.6) & rib & (Z > 0.9 + 0.15 * i) & (Z < 4.0)] = V.M["wm_bone2"]
    f.g[front & (Y > 15.6) & (np.abs(Z - 4.0 + 0.1 * (X - 3)) < 0.42) & (X > 2.6) & (X < 14.6)] = V.M["wm_bone"]
    return f.done()


def tuck(parts):
    """Its tail trails far behind it on a walk: here it is held up and short, or the stand would have to be twice as deep."""
    tail = [p for p in parts if "_tail" in p[0] or "_tuft" in p[0]]
    root = np.array(tail[0][1])
    for p in tail:
        d = (np.array(p[1]) - root) * 0.62
        p[1] = list(root + d * (1, 1, 0.1))
        for i in (2, 3, 4):
            p[i] = list(np.array(p[i]) * 0.72)


def hill(pose):
    """Out for a walk in its own valley: a rock step behind it, a stream that
    falls off the step and runs round to the front, pines, and roots below."""
    f = Figure(0.18, (90, 80, 72), (30, 22), 7.4)
    f.pose(pose, feet=2.5, change=tuck)
    X, Y, Z = f.grid()
    line = ((17.5, -17), (17.5, -9.5), (20.5, -1), (19.5, 6), (13, 10.5), (10, 18))
    d, u = track(X, Y, line)

    def valley(x, y, n, q):
        lip = -9.5 + 2.2 * np.sin(x * 0.35) + 2 * n
        step = 6.4 * np.clip((lip - y) / 0.9, 0, 1) * np.clip((x - 4) / 4, 0, 1) + 3.6 * np.clip((-10 + 2 * n - y) / 1.0, 0, 1) * np.clip((-x - 2) / 4, 0, 1)
        return 6.7 + step + bump(x, y, (-15, 14), 2.6, 7) + bump(x, y, (20, 15), 1.8, 5) + 0.8 * (q > 0.55) + 0.5 * n - 1.0 * np.clip(1 - (d - 1.6) / 2.2, 0, 1)
    f.land(valley, ("hb_turf", "ter_grass2", "ter_grass3"), ((1.7, "bark", "ter_dirt"), (4.2, "ter_dirt2", "bark"), (99, "rock3", "rock2")), 31)
    cliff = f.on("hb_turf", "ter_grass2", "ter_grass3") & ~f.beast & (Z < f.top - 1.2) & (Z > 6)
    f.g[cliff] = V.M["rock2"]
    f.g[cliff & (np.sin(Z * 2.6 + f.flat_noise(5, 33) * 6) > 0.5)] = V.M["rock3"]
    upper = Y < -9.5
    f.pour((d < 1.9) & upper, 12.2, "liq_water", "rock4")
    f.pour((d < 1.7 + 0.5 * np.sin(u * 20)) & ~upper, 6.2, "liq_water", "rock4")
    f.g[(d < 1.9) & (np.abs(Y + 9.4) < 0.7) & (Z < 12.2) & (Z > 5) & ~f.beast] = V.M["liq_water"]                # the fall
    f.fill((np.hypot(X - 17.5, Y + 8.2) < 2.4) & (Z < 6.6) & (Z > 5.8) & (f.flat_noise(1.5, 35) > 0.5), "vapour", True)
    front = (d < 2.0) & (Y > 16.0) & (Z < 6.2) & (f.edge < 0) & (f.g > 0)
    f.g[front] = V.M["liq_water"]
    for i, (x, y, h, r) in enumerate(((11.5, -13.5, 11, 2.7), (22.0, -13.2, 9, 2.2), (-20.8, -13.3, 12, 2.8), (-15.6, -14.4, 9, 2.3), (-21.6, 5.5, 8.5, 2.3), (-20.6, 12.8, 7, 2.1), (22.0, 13.0, 8, 2.2), (17.6, 14.4, 5.5, 1.7), (-12.8, 15.0, 4.5, 1.5))):
        gx, gy = int((x + f.half[0]) / CELL), int((y + f.half[1]) / CELL)
        foot = float(f.top[gx, gy, 0]) - 0.4
        f.fill((np.hypot(X - x, Y - y) < 0.55) & (Z >= foot) & (Z < foot + 2.4), "bark")
        for k in range(3):
            f.spike(x, y, h * 0.46, r * (1 - 0.24 * k), ("pine1", "leaf2", "pine2"), 90 + i * 3 + k, (0, 0), foot + 1.6 + h * 0.24 * k, 1.0)
    for i, (x, y, h, r) in enumerate(((14.5, 14.6, 3.2, 1.9), (-7.0, 14.6, 2.6, 1.7), (22.0, 3.0, 3.4, 1.7), (13.6, -6.6, 3.0, 1.8))):
        f.spike(x, y, h, r, ("rock4", "ore_grey", "rock2"), 120 + i, (0, 0), 6.0, 3.0)
    dots = f.flat_noise(1.2, 37)
    grass = f.on("hb_turf", "ter_grass2") & ~f.beast & (Z > f.top - 1.0) & (f.edge < -1)
    f.g[grass & (dots > 0.86)] = V.M["ter_flower"]
    f.g[grass & (dots < 0.10)] = V.M["hb_tip"]
    return f.done()


def ray(pose):
    """The stone stingray with its barb up, over the ash: crags that stand out of
    lying smoke, storm glass where the lightning struck, and a hunter's copper rod."""
    f = Figure(0.168, (90, 84, 72), (0, 0), 11.0)
    f.pose(pose)
    X, Y, Z = f.grid()

    def crags(x, y, n, q):
        return 4.6 + bump(x, y, (-1, 1), 8.0, 5.5) * (0.75 + 0.5 * n) + bump(x, y, (-19, -12), 6, 6) + bump(x, y, (19, 11), 4.5, 6) + bump(x, y, (-19, 12), 3, 5) + 1.6 * n + 0.6 * (q > 0.6)
    f.land(crags, ("ter_basalt", "ter_scorch", "rs_hide"), ((2.0, "ter_basalt", "rs_hide"), (3.6, "ter_scorch", "ter_basalt"), (99, "rs_dark", "ter_basalt")), 41)
    rock = ("ter_basalt", "rs_hide", "ter_scorch")
    for i, (x, y, h, r, l) in enumerate(((-19.5, -12.0, 23, 4.6, 0.05), (-14.0, -13.6, 15, 3.4, 0.10), (-21.4, -5.5, 11, 2.8, 0.1), (19.8, -12.6, 13, 4.0, -0.08), (14.6, -14.4, 8.5, 2.8, 0), (20.4, 11.0, 9.5, 3.4, -0.06), (15.6, 14.0, 5, 2.4, 0.1), (-20.2, 12.4, 7.5, 3.0, 0.08), (-3.5, 13.6, 4.5, 2.4, 0.0))):
        f.spike(x, y, h, r, rock, 130 + i, (l, 0.0), 3.5, 1.9)
    puff = f.flat_noise(5.5, 45) * 0.65 + f.flat_noise(2.4, 46) * 0.35                    # cloud, lying in every hollow
    cloud = 5.4 + 3.6 * np.clip(puff - 0.34, 0, 1)
    in_it = (f.edge < 0) & (Z < cloud - 1.2 * np.clip(1 + f.edge / 1.2, 0, 1)) & (Z > 3.6) & (f.g == 0) & (puff > 0.36)
    f.g[in_it] = V.M["vapour2"]
    f.g[in_it & (Z > cloud - 0.9)] = V.M["vapour"]
    f.g[in_it & (puff < 0.44)] = V.M["vapour2"]
    for i, (x, y, h, r, l) in enumerate(((8.6, 9.5, 5.5, 1.1, 0.25), (10.6, 10.6, 3.8, 0.9, 0.5), (7.0, 11.0, 3.4, 0.9, -0.4), (-9.4, 8.0, 4.0, 0.9, -0.3), (-8.0, 9.4, 3.0, 0.8, 0.3))):
        f.spike(x, y, h, r, ("rs_eye2", "rs_halo1", "rs_hide2"), 150 + i, (l, 0.1), 4.6, 1.2)
    f.g[(np.hypot(X - 19.8, Y - 11.0) < 0.38) & (Z < 20.5) & (Z > 10) & (f.g == 0)] = V.M["copper"]
    for z in (15.0, 17.2, 19.4):
        f.g[(np.hypot(X - 19.8, Y - 11.0) < 1.0) & (np.abs(Z - z) < 0.3) & (f.g == 0)] = V.M["copper"]
    f.fill((np.hypot(X, Y) < 0.75) & (Z < 27), "rs_dark")                                # the rod it flies on
    return f.done()


def prism(f, x, y, h, r, lean, seed, foot=4.5):
    """A six-sided crystal with a cut point, a tone to each face."""
    X, Y, Z = f.grid()
    u = (Z - foot) / h
    dx, dy = X - x - lean[0] * u * h, Y - y - lean[1] * u * h
    faces = np.stack(np.broadcast_arrays(*[dx * math.cos(a) + dy * math.sin(a) for a in seed + np.arange(6) * math.tau / 6]))
    k, far = faces.argmax(0), faces.max(0)
    on = (far < r * np.clip((1 - u) / 0.24, 0, 1)) & (u >= 0) & (u < 1) & (f.edge < -0.2) & (f.g == 0)
    for i, mat in enumerate(("oru_lilac", "oru_lilac2", "oru_plum", "oru_plum2", "oru_plum", "oru_lilac2")):
        f.g[on & (k == i)] = V.M[mat]
    f.g[on & (u > 0.76) & (far > r * np.clip((1 - u) / 0.24, 0, 1) - 0.45)] = V.M["oru_pale"]


def spotted(pose):
    """The spotted eagle ray over the crystal gardens: violet crystals in black
    glass, and a still pool with its own stars lying in it."""
    f = Figure(0.158, (92, 86, 72), (0, 0), 11.0)
    f.pose(pose)
    X, Y, Z = f.grid()

    def glass(x, y, n, q):
        return 5.2 + 1.7 * n + 0.5 * (q > 0.6) + bump(x, y, (-18, -11), 3.6, 6) + bump(x, y, (19, -11), 3.0, 6) + bump(x, y, (-19, 11), 1.8, 5)
    f.land(glass, ("oru_indigo2", "oru_plum3", "oru_indigo"), ((1.8, "oru_plum3", "oru_plum2"), (4.0, "oru_indigo2", "oru_indigo"), (99, "umbra_black", "oru_plum3")), 91)
    pool = np.hypot((X - 7.5) / 1.5, Y - 10.5) + 2.2 * f.flat_noise(5, 94)
    f.pour(pool < 6.0, 5.2, "rp_black", "oru_plum")
    rng = np.random.default_rng(95)
    for x, y in zip(rng.uniform(0, 15, 14), rng.uniform(6.5, 15, 14)):
        f.g[f.on("rp_black") & (np.hypot(X - x, Y - y) < 0.32) & (Z > 4.6)] = V.M["rp_star2"]
    for i, (x, y, h, r, lx, ly) in enumerate(((-18.5, -11.0, 24, 2.7, 0.06, 0), (-14.6, -12.8, 15, 2.0, 0.16, 0), (-21.0, -6.6, 12, 1.8, -0.06, 0.12), (-17.4, -7.2, 7, 1.4, 0.2, 0.3),
                                                (18.8, -11.8, 18, 2.4, -0.05, 0), (14.8, -13.2, 11, 1.7, -0.2, 0), (21.2, -7.4, 9, 1.6, 0.02, 0.15), (-19.6, 11.2, 9, 1.8, 0.05, 0.05), (-16.4, 13.2, 5.5, 1.3, 0.28, 0.1),
                                                (-21.4, 7.4, 4.5, 1.1, -0.05, -0.2), (20.6, 3.6, 5.5, 1.3, 0.05, 0.1), (-6.5, 13.8, 3.6, 1.0, -0.25, 0.1), (20.6, 13.6, 4.5, 1.2, -0.1, 0.0), (2.5, -13.4, 5.0, 1.3, 0.2, 0.0))):
        prism(f, x, y, h, r, (lx, ly), i * 0.7)
    f.fill((np.hypot(X, Y) < 0.75) & (Z < 27), "rp_black")                               # the rod it flies on
    return f.done()


def crab(pose):
    """Home: basalt steps, a vent that pours a river of lava round it and over the front."""
    f = Figure(0.142, (92, 80, 68), (4, 22), 7.4)
    f.pose(pose)
    for a, b in (("cr_rim", "cr_rock2"), ("cr_rock4", "cr_rock3")):    # its seams are finer than a cell: fewer tones, or it is all specks
        f.g[f.g == V.M[a]] = V.M[b]
        f.beast = f.g > 0
    X, Y, Z = f.grid()
    line = ((-18.5, -11.5), (-21, -4), (-20, 5), (-14, 12), (-4, 13.6), (2, 18))
    d, u = track(X, Y, line)
    wide = 1.9 + 0.7 * np.sin(u * 17) + 1.4 * f.flat_noise(6, 52)

    def slag(x, y, n, q):
        return 6.6 + 1.2 * n + bump(x, y, (11, 16), 1.8, 6) + 0.6 * (q > 0.6) + bump(x, y, (-18.5, -12), 9.5, 5.0) + 0.9 * np.clip(1 - np.abs(d - wide - 1.0) / 1.4, 0, 1)
    f.land(slag, ("cr_ash3", "cr_bone3", "cr_ash"), ((1.8, "cr_rock3", "cr_ash"), (4.0, "cr_rock", "cr_rock2"), (99, "cr_rim", "cr_rock2")), 51)
    veins = (np.abs(f.flat_noise(6, 58) - 0.5) < 0.035) | (np.abs(noise3(f.g.shape, 5, 57) - 0.5) < 0.03)
    f.g[(f.edge > -1.0) & (Z < 4.6) & (f.g > 0) & ~f.beast & veins] = V.M["cr_glow3"]                       # still hot below
    level = 6.2 + 8.0 * np.clip(1 - u * 4.2, 0, 1)
    f.pour(d < wide, np.round(level / 0.8) * 0.8, "liq_lava", "cr_rim")
    f.g[(d < wide) & (Y > 16.0) & (Z < 6.2) & (f.edge < 0) & ~f.beast] = V.M["liq_lava"]                     # over the front
    f.pour(np.hypot((X - 19.5) / 1.1, Y - 11.5) + 2.0 * f.flat_noise(5, 54) < 4.4, 6.2, "liq_lava", "cr_rim")
    for x, y, r in ((-20, 1, 1.0), (-9.5, 13.4, 1.1), (18.6, 11.0, 1.2), (20.4, 13.0, 0.8)):              # crust afloat on it
        f.slab((x, y, 6.9), r, 0.9, (0.06, 0.04), ("cr_ash2", "cr_rim"), int(x * 3 + 200))
    f.columns((X > 5) & (Y < -8.5 + 0.22 * (X - 14)) | (X > 19.0) & (Y < 3),
              lambda x, y: 7.0 + 9.0 * np.clip((x - 4) / 16, 0, 1) * np.clip((-y - 1) / 13, 0, 1) + 1.0, 2.3, ("cr_rock", "cr_rock2", "cr_char", "cr_rock3"), 55)
    f.columns((X < -10) & (X > -23) & (Y > 14.2) | (X < -21.8) & (Y > 7), lambda x, y: 8.4 + 0 * x, 2.0, ("cr_rock", "cr_rock2", "cr_char", "cr_rock3"), 56)
    for i, (x, y, h, r) in enumerate(((11.6, 14.4, 2.4, 1.3), (13.6, 13.6, 1.8, 1.0))):
        f.spike(x, y, h, r, ("cr_sulph", "cr_sulph", "cr_sulph2"), 160 + i, (0, 0), 6.6, 2.0)
    return f.done()


def stilt(pose):
    """A glade in old woodland: it steps over a pool and a fallen trunk, great
    trees behind it, roots and buried stones in the cut sides."""
    f = Figure(0.135, (108, 96, 84), (0, 0), 7.4)
    f.pose(pose)
    X, Y, Z = f.grid()

    def glade(x, y, n, q):
        return 6.6 + 0.9 * n + 0.6 * (q > 0.6) + bump(x, y, (-19, -13), 4.6, 7) + bump(x, y, (19, -13), 3.4, 7) + bump(x, y, (-19, 14), 2.4, 6)
    f.land(glade, ("sw_leaf4", "sw_moss2", "sw_leaf2"), ((1.5, "sw_soil", "sw_soil2"), (3.8, "sw_soil2", "sw_soil"), (99, "sw_rim", "sw_soil2")), 61)
    pool = np.hypot((X - 8) / 1.5, Y - 10.5) + 2.6 * f.flat_noise(6, 62)
    d, u = track(X, Y, ((12, 11), (15, 14), (16, 18)))
    f.pour((pool < 5.0) | (d < 1.5), 6.0, "liq_water", "rock3")
    f.g[(d < 1.5) & (Y > 16.0) & (Z < 6.0) & (f.edge < 0) & ~f.beast] = V.M["liq_water"]
    bark = ("sw_bark", "sw_bark3", "sw_rim")
    leaf = ("sw_leaf", "sw_leaf3", "sw_leaf2")
    for i, (x, y, h, r) in enumerate(((-20.0, -13.0, 17, 4.2), (-13.8, -14.4, 12, 3.2), (20.4, -13.2, 14, 3.9), (14.4, -14.6, 10, 2.9), (-21.4, -4.0, 9, 2.6), (22.0, -4.5, 8, 2.4))):
        foot = float(f.top[int((x + f.half[0]) / CELL), int((y + f.half[1]) / CELL), 0]) - 0.5
        f.spike(x, y, h * 0.9, 1.7, bark, 170 + i, (0.02, 0), foot, 2.2)
        for k, (a, up, big) in enumerate(((0.4, 0.62, 0.72), (2.5, 0.70, 0.78), (4.4, 0.78, 0.66), (1.2, 0.92, 0.6))):     # leaves in loose clumps
            n = noise3(f.g.shape, 2.6, 180 + i * 4 + k)
            cx, cy, cz = x + math.cos(a) * r * 0.55, y + math.sin(a) * r * 0.55, foot + h * up
            on = (np.sqrt((X - cx) ** 2 + (Y - cy) ** 2 + ((Z - cz) * 1.35) ** 2) < r * big * (0.55 + 0.9 * n)) & (f.edge < -0.2) & (f.g == 0)
            f.g[on] = V.M[leaf[0]]
            f.g[on & (n > 0.62)] = V.M[leaf[1]]
            f.g[on & (n < 0.42)] = V.M[leaf[2]]
    x0, y0, x1, y1 = -20.0, 9.0, -8.5, 14.0                                             # a trunk that came down
    way = math.atan2(y1 - y0, x1 - x0)
    along = (X - x0) * math.cos(way) + (Y - y0) * math.sin(way)
    off = np.hypot((Y - y0) * math.cos(way) - (X - x0) * math.sin(way), Z - 8.8)
    log = (along > 0) & (along < 12.5) & (off < 1.75) & (f.g == 0)
    f.g[log] = V.M["sw_bark"]
    f.g[log & (np.sin(along * 0.4 + off * 9 + Z * 4) > 0.55)] = V.M["sw_bark2"]
    f.g[log & (Z > 9.9) & (f.flat_noise(2.5, 63) > 0.42)] = V.M["sw_moss3"]
    f.g[log & (along > 12.0)] = V.M["sw_wood"]
    f.g[log & (along > 12.0) & (np.abs(off - 0.9) < 0.25)] = V.M["sw_wood2"]
    for i, (x, y, h, r) in enumerate(((1.0, 14.6, 2.6, 1.7), (21.6, 8.0, 3.2, 1.9), (20.6, 14.2, 2.4, 1.6))):
        f.spike(x, y, h, r, ("rock4", "sw_moss", "rock2"), 210 + i, (0, 0), 6.4, 3.0)
    for x, y, s in ((-6.0, 13.2, 1.0), (-4.6, 14.4, 0.75), (17.6, 9.0, 0.9), (-15.6, 14.8, 0.8)):          # toadstools
        f.fill((np.hypot(X - x, Y - y) < 0.4 * s) & (Z > 6) & (Z < 8.6 + s), "sw_bone")
        f.fill((np.hypot(X - x, Y - y) < 1.4 * s) & (np.abs(Z - 8.9 - s) < 0.5), "sw_fungus")
    root = np.minimum(*(np.abs(Z - 5.6 + 0.10 * (X - a) ** 2 / w - 0.5 * np.sin(X * 0.9 + a)) for a, w in ((-10, 2.6), (3, 3.4))))
    f.g[(f.edge > -1.0) & (f.g > 0) & ~f.beast & (Y > 15) & (Z < 5.4) & (Z > 0.8) & (root < 0.45)] = V.M["sw_bark3"]
    ground = f.on("sw_leaf4", "sw_moss2", "sw_leaf2") & ~f.beast & (Z > f.top - 1.0) & (Z < f.top) & (f.edge < -1)
    dots = f.flat_noise(1.2, 64)
    f.g[ground & (dots > 0.80)] = V.M["sw_moss3"]
    f.g[ground & (dots < 0.09)] = V.M["sw_bloom"]
    return f.done()


# the giants of space (godot/src/careers/deep_hunts.gd BEASTS): each over a piece of where it lives


def foot_of(f, x, y):
    return float(f.top[int((x + f.half[0]) / CELL), int((y + f.half[1]) / CELL), 0])


def stag(pose):
    """On a rise in its meadow, dark blue-green grass under it so that it shines, flowers in drifts along the edges, and one
    of the old trees behind it. Its colours are its own book's, so the country is made of those and the common ones."""
    f = Figure(0.169, (112, 92, 100), (12, -4), 7.4)
    f.skinned = True
    f.pose(pose)
    X, Y, Z = f.grid()
    hide = f.on(*("st_c%d" % i for i in range(7)), "st_v0", "st_v1", "st_v2", "st_v3", "st_rose")
    tone = noise3(f.g.shape, 7, 85) + (Z - 24) * 0.012        # at this size its coat is few tones, and lighter than life
    for low, mat in ((-9, "st_c5"), (0.42, "st_c6"), (0.66, "st_c7")):
        f.g[hide & (tone > low)] = V.M[mat]
    f.g[hide & (noise3(f.g.shape, 9, 86) > 0.68)] = V.M["st_b1"]
    coat = np.stack(np.nonzero(np.isin(f.g, [V.M[q] for q in ("st_c3", "st_c4", "st_c5", "st_c6", "st_v2", "st_v3", "st_rose")]) & (Z > 21) & (Z < 34) & (X < 4)), 1)
    rng, dots = np.random.default_rng(82), []
    for i in rng.permutation(coat):                          # its spots, fewer and larger than life
        if all(np.hypot(*((i - q)[[0, 2]])) > 7.5 or abs(i[1] - q[1]) > 16 for q in dots):
            dots.append(i)
            q = i * CELL + CELL / 2 - f.half
            f.g[(f.g > 0) & (np.sqrt((X - q[0]) ** 2 + (Y - q[1]) ** 2 + (Z - q[2]) ** 2) < rng.uniform(0.55, 0.9))] = V.M["st_p3"]

    def rise(x, y, n, q):
        return 6.2 + 0.8 * n + 0.4 * (q > 0.6) + bump(x, y, (0, -2), 1.0, 9) + bump(x, y, (-17, -13), 4.0, 6) + bump(x, y, (21, -14), 2.0, 5)
    f.land(rise, ("glass", "pine2", "corv_navy2"), ((1.6, "st_c0", "st_v0"), (4.0, "st_v0", "st_c0"), (99, "st_c0", "st_v1")), 81)

    def foot(x, y):
        return float(f.top[int((x + f.half[0]) / CELL), int((y + f.half[1]) / CELL), 0]) - 0.5
    tx, ty = -17.6, -11.4
    f.spike(tx, ty, 22, 2.6, ("st_v1", "st_v2", "st_v0"), 170, (0.06, 0), foot(tx, ty), 2.6)
    rng = np.random.default_rng(83)
    up, n = foot(tx, ty) + 15, noise3(f.g.shape, 2.2, 84)
    tones = ("st_v2", "st_v3", "st_b2", "st_rose")
    for k in range(9):                                       # its crown: clouds of blossom, and tassels hanging out of them
        a = k * math.tau / 8
        x, y, z, r = (tx, ty, up + 4.4, 3.4) if k == 8 else (tx + math.cos(a) * 3.6, ty + math.sin(a) * 2.6, up + rng.uniform(0, 2.4), rng.uniform(2.1, 2.9))
        on = (np.sqrt((X - x) ** 2 + (Y - y) ** 2 + ((Z - z) * 1.25) ** 2) < r * (0.72 + 0.5 * n)) & (f.edge < -0.2) & ~f.beast
        f.g[on] = V.M["st_v2"]
        f.g[on & (n > 0.5)] = V.M["st_v3"]
        f.g[on & (n > 0.64)] = V.M["st_b2"]
        for i in range(3):
            b, long = a + rng.uniform(-0.5, 0.5), rng.uniform(2.4, 5.0)
            hx, hy = x + math.cos(b) * r * 0.6, y + math.sin(b) * r * 0.6
            on = (np.hypot(X - hx, Y - hy) < 0.75 * np.clip((Z - z + long + 1) / 2.0, 0, 1)) & (Z < z) & (Z > z - long - 1) & (f.edge < -0.2) & (f.g == 0)
            f.g[on] = V.M[tones[(k + i) % 4]]
    for k in range(260):                                     # and the flowers, low, thick at the edges and none at its feet
        x, y = rng.uniform(-23, 23), rng.uniform(-16, 16)
        i, j = int((x + f.half[0]) / CELL), int((y + f.half[1]) / CELL)
        if f.edge[i, j, 0] > -0.7 or f.edge[i, j, 0] < -5.5 - 2.5 * math.sin(x * 0.5 + y * 0.3) or y < 0 and abs(x) < 17:
            continue
        z, h = float(f.top[i, j, 0]), rng.uniform(0.6, 1.5)
        c = (("st_b4", "st_g4"), ("st_v3", "st_b2"), ("st_rose", "st_b3"), ("st_c5", "st_c7"))[int(2 + 2 * math.sin(x * 0.23 + 1.3 * math.sin(y * 0.3))) % 4]
        f.fill((np.hypot(X - x, Y - y) < 0.3) & (Z >= z - 0.6) & (Z < z + h), "st_c4")
        f.fill(np.sqrt((X - x) ** 2 + (Y - y) ** 2 + ((Z - z - h) * 1.4) ** 2) < rng.uniform(0.5, 0.85), c[k % 2])
    return f.done()


def moon(pose):
    """The Moon worm out of its own moon: a grey plain of craters, the hole it
    broke, and the blue crystals it eats, that go on down in the cut sides."""
    f = Figure(0.120, (108, 88, 84), (62, 22), 7.2)
    f.pose(pose)
    X, Y, Z = f.grid()
    craters = ((9.0, 10.5, 4.6), (19.0, 12.6, 2.6), (-18.6, 11.0, 3.4), (-6.5, 13.6, 2.2), (0.5, 3.0, 2.4))

    def plain(x, y, n, q):
        h = 6.2 + 0.9 * n + 0.5 * (q > 0.62)
        for cx, cy, r in craters:
            d = np.hypot(x - cx, y - cy) / r
            h = h + 1.5 * np.exp(-((d - 1) / 0.28) ** 2) - 1.8 * (d < 0.86)
        for cx, cy, r in ((-11.6, -5.4, 7.4), (8.0, -9.0, 6.6)):                         # where it came up and where it went in
            d = np.hypot(x - cx, y - cy) / r
            h = h + 3.4 * np.exp(-((d - 1) / 0.24) ** 2) * (0.6 + 0.8 * q)
        return h + bump(x, y, (-22, -14), 6, 6)
    f.land(plain, ("mr_d", "mr_e", "mr_c"), ((1.6, "mr_c", "mr_d"), (3.4, "mr_a", "mr_c"), (99, "mr_b", "mr_f")), 71)
    f.g[f.on("mr_d", "mr_e", "mr_c") & ~f.beast & (Z < f.top - 1.3) & (f.edge < -1.3)] = V.M["mr_a"]
    for i, (x, y, h, r, l) in enumerate(((-20.8, -13.4, 14, 3.6, 0.10), (-15.4, -14.6, 8.0, 2.8, 0.0), (21.0, -13.0, 9.0, 3.0, -0.08), (-21.8, 2.2, 4.5, 2.0, 0.1), (21.6, 5.0, 3.6, 1.9, 0.0))):
        f.spike(x, y, h, r, ("mr_c", "mr_e", "mr_a"), 230 + i, (l, 0), 5.0, 2.4)
    for i, (x, y, h, r, a, b) in enumerate(((16.6, 5.4, 9.5, 1.5, 0.15, 0.0), (18.4, 6.6, 6.5, 1.2, 0.55, 0.2), (14.8, 6.6, 5.6, 1.1, -0.5, 0.25), (-20.6, 6.2, 6.5, 1.2, 0.2, 0.0), (-19.0, 7.0, 4.4, 1.0, 0.6, 0.3), (-1.8, 14.4, 4.2, 1.0, 0.3, 0.2))):
        f.spike(x, y, h, r, ("cx_a", "cx_c", "cx_b"), 240 + i, (a, b), 5.6, 1.6)
    front = (f.edge > -1.2) & (Z < 4.8) & (f.g > 0) & ~f.beast                              # a seam of it runs through the rock below
    seam = np.abs(Z - 2.6 - 1.1 * np.sin(X * 0.16 + 1) - 0.8 * np.sin(Y * 0.3)) - 0.9 * f.flat_noise(4, 75)
    f.g[front & (seam < 0.12)] = V.M["cx_a"]
    f.g[front & (seam < -0.28)] = V.M["cx_c"]
    return f.done()


def lumps(f, scale, seed):
    """Cloud piled up: rounded heaps, not hills."""
    a, b = f.flat_noise(scale, seed), f.flat_noise(scale * 0.42, seed + 1)
    return np.sqrt(np.clip(1 - (np.abs(a - 0.5) * 2.6) ** 2, 0, 1)) * 0.65 + np.sqrt(np.clip(1 - (np.abs(b - 0.5) * 2.6) ** 2, 0, 1)) * 0.35


def nebula(pose):
    """The leviathan up out of its cloud: heaps of it, violet below and lit gold
    where they stand up, and in the cut sides the lights of others down there."""
    f = Figure(0.112, (108, 92, 84), (62, 22), 9.4)
    f.pose(pose)
    X, Y, Z = f.grid()
    puff = lumps(f, 8.0, 81)

    def cloud(x, y, n, q):
        return 4.6 + 5.6 * puff + bump(x, y, (-19, -12), 9, 7) * (0.4 + puff) + bump(x, y, (18, -14), 6, 6) * (0.4 + puff) + bump(x, y, (-19, 13), 4, 5) * puff
    f.land(cloud, ("le_cloud3", "le_cloud3", "le_cloud"), ((2.4, "le_cloud3", "le_cloud"), (5.2, "le_cloud", "le_cloud2"), (99, "le_cloud2", "le_cloud")), 82)
    sky = f.on("le_cloud3", "le_cloud", "le_cloud2") & ~f.beast
    high = Z + 1.2 * f.flat_noise(3, 84)
    top = sky & (Z > f.top - 1.1)
    f.g[top & (high < 7.6)] = V.M["le_cloud"]
    f.g[top & (high > 10.8)] = V.M["le_veil3"]
    f.g[top & (high > 12.6)] = V.M["le_veil4"]
    f.g[top & (high > 14.6)] = V.M["le_veil5"]
    side = sky & (f.edge > -1.0) & (Z < 6)
    spot = noise3(f.g.shape, 2.2, 85)
    f.g[side & (spot > 0.83)] = V.M["le_dim"]
    f.g[side & (spot > 0.88)] = V.M["le_gold"]
    return f.done()


def ring(pose):
    """The Ring eel wound through the ice of its ring: bergs big and small that
    hang over the pale face of the world they go round."""
    f = Figure(0.120, (100, 88, 84), (0, 34), 6.0)
    f.pose(pose)
    X, Y, Z = f.grid()
    band = np.sin(Y * 0.62 + 0.10 * X + 2.2 * f.flat_noise(14, 91))

    def world(x, y, n, q):
        return 4.4 + 0.5 * (band > 0)
    f.land(world, ("re_ice3", "re_ice3", "re_ice3"), ((1.2, "re_ice2", "re_ice"), (2.6, "re_ice5", "re_ice2"), (99, "re_cfin2", "re_ice5")), 92)
    face = f.on("re_ice3") & ~f.beast & (Z > f.top - 1.0)
    f.g[face & (band > 0.35)] = V.M["re_ice4"]
    f.g[face & (band < -0.30)] = V.M["re_ice"]
    f.g[face & (band < -0.78)] = V.M["re_ice2"]
    rng = np.random.default_rng(9)
    for i, (x, y, z, r) in enumerate(((-19.5, -12.0, 15.0, 5.2), (19.0, -12.5, 21.0, 4.6), (20.0, 9.5, 10.0, 4.0), (-20.0, 10.5, 9.5, 3.6), (0.0, 1.0, 10.0, 4.4), (8.5, 13.6, 8.0, 2.4), (-9.0, -13.0, 10.0, 3.0), (10.0, -14.2, 10.0, 2.6), (-22.0, -1.0, 12.0, 2.0), (22.4, -2.0, 13.0, 2.2), (-13.5, 14.6, 7.6, 1.6), (15.0, 14.6, 12.0, 1.4), (13.0, -9.0, 27.0, 1.6))):
        d = [rng.normal(size=3) for _ in range(13)]
        far = np.max([np.broadcast_to((X - x) * a[0] + (Y - y) * a[1] + (Z - z) * a[2], f.g.shape) / np.linalg.norm(a) / rng.uniform(0.55, 0.9) for a in d]
                     + [np.sqrt((X - x) ** 2 + (Y - y) ** 2 + (Z - z) ** 2)], 0) / r
        n = noise3(f.g.shape, 3.0, 300 + i)
        on = (far < 1) & (f.g == 0)
        f.g[on] = V.M["re_ice3"]
        f.g[on & (n > 0.6)] = V.M["re_ice4"]
        f.g[on & (n < 0.36)] = V.M["re_ice"]
        f.g[on & (far > 0.9) & (Z > z + r * 0.35)] = V.M["re_ice4"]
        post = (np.hypot(X - x, Y - y) < 0.4) & (Z < z) & (Z > 4) & (f.g == 0)              # the rod it hangs on
        f.g[post] = V.M["re_ice5"]
    return f.done()


def storm(pose):
    """The Storm cloud ray over the storm that never moves: walls of cloud wound
    round an eye you can see down, and lightning in the cut sides."""
    f = Figure(0.140, (100, 88, 72), (0, -20), 9.0)
    f.pose(pose)
    X, Y, Z = f.grid()
    r, a = np.hypot(X / 1.35, Y) + 1e-6, np.arctan2(Y, X / 1.35)
    arm = 0.5 + 0.5 * np.sin(a * 3 + 5.2 * np.log(r + 2.0) + 1.6 * f.flat_noise(9, 101))
    puff = lumps(f, 5.0, 102)
    eye = np.clip((r - 4.6) / 3.0, 0, 1)

    def wall(x, y, n, q):
        return 1.4 + eye * (4.0 + 2.6 * arm + 2.0 * puff + 4.2 * np.exp(-((r - 7.5) / 3.0) ** 2))
    f.land(wall, ("rc_dark", "rc_dark", "rc_heart"), ((2.2, "rc_dark", "rc_cloud"), (4.4, "rc_heart", "rc_dark"), (99, "rc_heart", "rc_dark")), 103)
    top = f.on("rc_dark", "rc_heart") & ~f.beast & (Z > f.top - 1.0) & (f.edge < -0.4)
    f.g[top & (arm + 0.5 * puff > 0.95)] = V.M["rc_cloud"]
    f.g[top & (np.abs(arm - 0.62) < 0.06) & (puff > 0.5)] = V.M["rc_cloud2"]
    f.g[top & (arm < 0.25)] = V.M["rc_heart"]
    f.g[top & (r < 5.4)] = V.M["rc_eye2"]
    side = (f.edge > -1.0) & (f.g > 0) & ~f.beast & (Z < f.top - 1.6)
    along = np.where(np.abs(X) > np.abs(Y) * 1.3, Y, X)
    fork = np.min([np.abs(along - c - 1.4 * np.sin(Z * 1.5 + c) - 0.9 * np.sin(Z * 3.7 + c * 2)) for c in (-15.0, 3.5, 17.0)], 0)
    f.g[side & (fork < 0.7)] = V.M["rc_eye2"]
    f.g[side & (fork < 0.3)] = V.M["rc_eye"]
    f.fill((np.hypot(X, Y + 4.0) < 0.6) & (Z < 25) & (Z > 1), "rc_eye2")                  # the bolt it flies on
    return f.done()


def hole(pose):
    """The nautilus over its black hole: rings of light that wind down into a
    dark with no floor, and the broken world it lives off."""
    f = Figure(0.150, (92, 88, 92), (0, 24), 7.0)
    f.pose(pose)
    X, Y, Z = f.grid()
    r, a = np.hypot(X / 1.36, Y - 1.0) + 1e-6, np.arctan2(Y - 1.0, X / 1.36)

    def well(x, y, n, q):
        return 1.0 + 5.6 * np.clip((r - 4.0) / 11.0, 0, 1) ** 0.6 * (r > 4.0) + 0.5 * n
    f.land(well, ("nt_dead", "nt_dead", "nt_dead2"), ((99, "nt_dead", "nt_dead2"),), 111)
    wind = np.sin(r * 2.1 - a * 2 + 2.4 * f.flat_noise(6, 112))
    face = f.on("nt_dead", "nt_dead2") & ~f.beast & (Z > f.top - 1.1)
    near_ = np.clip(1 - (r - 4.4) / 12.0, 0, 1)
    f.g[face & (wind > 0.5 - 0.9 * near_)] = V.M["nt_dim"]
    f.g[face & (wind > 0.9 - 0.8 * near_)] = V.M["nt_dim2"]
    f.g[face & (wind > 1.25 - 1.0 * near_)] = V.M["nt_glow"]
    f.g[face & (r < 5.6)] = V.M["nt_hot"]
    f.g[face & (r < 4.4)] = V.M["ink" if "ink" in V.M else "nt_eye"]
    side = f.on("nt_dead", "nt_dead2") & ~f.beast & (f.edge > -1.0) & (Z < f.top - 1.0)
    f.g[side & (noise3(f.g.shape, 1.3, 113) > 0.90)] = V.M["nt_hot"]                           # stars
    for i, (x, y, z, q) in enumerate(((-18.5, -10.5, 13.0, 5.4), (19.5, 10.5, 10.5, 3.6), (-20.0, 11.5, 9.0, 2.4), (20.5, -12.0, 12.0, 2.8), (12.5, 14.0, 8.0, 1.6), (-12.0, 14.5, 8.4, 1.3))):
        n = noise3(f.g.shape, 3.0, 320 + i)
        d = np.sqrt((X - x) ** 2 + (Y - y) ** 2 + (Z - z) ** 2) / q
        bite = (Y - y) * 0.75 + (Z - z) * 0.45 - (X - x) * 0.45 > q * 0.62
        on = (d + 0.5 * n < 1.15) & ~bite & (f.g == 0)
        f.g[on] = V.M["nt_rock"]
        f.g[on & (n > 0.55)] = V.M["nt_crust"]
        f.g[on & (n < 0.38)] = V.M["nt_rock2"]
        vein = np.abs(noise3(f.g.shape, 4.5, 330 + i) - 0.5)                             # still molten down its cracks
        f.g[on & (vein < 0.035) & (n < 0.7)] = V.M["nt_lava"]
        f.g[on & (d < 0.50)] = V.M["nt_lava"]
        f.fill((np.hypot(X - x, Y - y) < 0.4) & (Z < z) & (Z > 3), "nt_dim")
    return f.done()


def sun(pose):
    """The Sunwing low over its star: fire in grains with dark lanes between
    them, a spot, and arches of it that stand up at the back."""
    f = Figure(0.108, (108, 84, 72), (0, 30), 9.5)
    f.pose(pose)
    X, Y, Z = f.grid()
    puff = lumps(f, 6.5, 121)
    big = f.flat_noise(13, 123)
    spot = np.hypot((X - 14.5) / 1.3, Y - 10.0) + 2.2 * f.flat_noise(4, 124)

    def face_(x, y, n, q):
        return 4.8 + 1.7 * puff + 1.2 * big - 1.2 * (spot < 4.4)
    f.land(face_, ("su_gold", "su_gold", "su_gold"), ((1.8, "su_gold", "su_pale"), (3.6, "su_ember", "su_gold"), (99, "su_rose", "su_ember")), 125)
    top = f.on("su_gold") & ~f.beast & (Z > f.top - 1.2) & (f.edge < -0.3)
    f.g[top & (puff > np.quantile(puff, 0.62))] = V.M["su_pale"]
    f.g[top & (puff < np.quantile(puff, 0.16))] = V.M["su_ember"]
    f.g[top & (spot < 5.4)] = V.M["su_ember"]
    f.g[top & (spot < 4.2)] = V.M["su_rose"]
    f.g[top & (spot < 2.6)] = V.M["su_plum"]
    for i, (x, y, w, h, t) in enumerate(((-15.0, -12.5, 6.4, 15.0, 1.15), (16.0, -13.0, 5.0, 11.0, 1.0), (-18.6, 12.6, 3.0, 6.0, 0.8))):      # arches
        u, z = (X - x) / w, (Z - 5.0) / h
        d = np.abs(np.sqrt(u ** 2 + np.maximum(z, 0) ** 2) - 1) * min(w, h)
        off = np.hypot(d, Y - y - 1.2 * np.sin(u * 2))
        n = noise3(f.g.shape, 2.2, 340 + i)
        on = (off < t * (0.65 + 0.8 * n)) & (Z > 5.0) & (f.g == 0) & (f.edge < 0)
        f.g[on] = V.M["su_gold"]
        f.g[on & (off < t * 0.55)] = V.M["su_pale"]
        f.g[on & (n < 0.4)] = V.M["su_ember"]
    f.fill((np.hypot(X, Y + 3.0) < 0.6) & (Z < 24) & (Z > 4), "su_ember")
    return f.done()


def grave(pose):
    """The Ship eater over its graveyard: broken hulls that lie across each
    other, a keel with its ribs up, and everything it has sucked dry."""
    f = Figure(0.106, (100, 84, 84), (0, 24), 7.0)
    f.clear = {"vx_dp_eater_bell_f": ("je_skin", "je_skin2", "je_skin3", "je_skin4")}
    f.pose(pose)
    X, Y, Z = f.grid()
    f.land(lambda x, y, n, q: 4.4 + 1.8 * n + 0.8 * (q > 0.55) + bump(x, y, (-18, -12), 5, 7) + bump(x, y, (18, -13), 4, 6),
           ("gunmetal", "gunmetal", "gunmetal2"), ((1.8, "gunmetal2", "rust"), (3.4, "gunmetal", "steel2"), (99, "umbra_black2", "gunmetal")), 131)
    for i, (x, y, z, r, tx, ty, m) in enumerate(((-13, 9, 8.6, 5.0, 0.25, 0.25, "steel2"), (12, 11.5, 8.4, 4.6, -0.3, 0.2, "rust"), (17, 1, 9.0, 4.4, -0.25, -0.2, "steel"), (-19, 1.5, 9.0, 3.8, 0.35, -0.1, "rust"), (0.5, 14, 7.4, 3.0, 0.05, 0.4, "steel"))):
        f.slab((x, y, z), r, 1.0, (tx, ty), (m, "gunmetal2"), 350 + i)
    along, u = track(X, Y, ((-21, -10), (-2, -14)))                                       # a keel, and the ribs it still has
    f.g[(along < 0.9) & (np.abs(Z - 7.6) < 1.0) & (f.g == 0) & (f.edge < 0)] = V.M["steel2"]
    for k in range(7):
        x, y = -20 + k * 2.9, -10.2 - k * 0.6
        h = 9.0 * math.sin(0.5 + k * 0.36)
        arc = np.abs(np.hypot((Y - y) / 3.6, np.maximum(Z - 7.0, 0) / h) - 1) * 3.6
        f.g[(np.abs(X - x) < 0.5) & (arc < 0.7) & (Z > 7.0) & (Z < 7.0 + h * (0.85 + 0.15 * math.sin(k * 2.1))) & (f.g == 0)] = V.M["steel" if k % 2 else "rust"]
    for i, (x, y, h, l) in enumerate(((19.5, -12.5, 14, -0.14), (14.2, -14.0, 9, 0.16), (21.2, 12.0, 7, -0.2))):      # masts
        cx = X - x - l * (Z - 5)
        f.g[(np.abs(cx) < 0.6) & (np.abs(Y - y) < 0.6) & (Z > 5) & (Z < 5 + h) & (f.g == 0)] = V.M["steel2"]
        f.g[(np.abs(cx) < 2.2 - 0.5 * i) & (np.abs(Y - y) < 0.35) & (np.abs(Z - 3 - h) < 0.5) & (f.g == 0)] = V.M["rust"]
    dots = f.flat_noise(1.3, 137)
    deck = f.on("gunmetal", "gunmetal2") & ~f.beast & (Z > f.top - 1.0) & (Z < f.top) & (f.edge < -1)
    f.g[deck & (dots > 0.93)] = V.M["lamp_red"]                                           # a light or two still on
    f.g[deck & (f.flat_noise(5, 138) > 0.62)] = V.M["steel2"]
    return f.done()


def wound(pose):
    """The Moon drinker over the moon it has opened: grey crust in plates, the
    melt in the cracks between them, and more of it the deeper you look."""
    f = Figure(0.120, (92, 84, 88), (0, 18), 7.2)
    f.clear = {"vx_dp_drinker_dome_f": ("md_skin", "md_skin2", "md_skin3")}
    f.pose(pose)
    X, Y, Z = f.grid()
    rng = np.random.default_rng(14)
    px, py = rng.uniform(-26, 26, 26), rng.uniform(-19, 19, 26)
    x, y = (np.broadcast_to(q[..., 0], f.g.shape[:2]) for q in (X, Y))
    d = np.sort(np.hypot(x[..., None] - px + 2 * (f.flat_noise(5, 141) - 0.5), y[..., None] - py), -1)
    k = np.argmin(np.hypot(x[..., None] - px, y[..., None] - py), -1)
    crack = (d[..., 1] - d[..., 0])[..., None]
    wide = 0.9 + 2.4 * np.exp(-(np.hypot(X / 1.3, Y) / 9.0) ** 2)
    tall = rng.uniform(-0.9, 1.1, 26)[k][..., None]

    def crust(x_, y_, n, q):
        return 6.0 + tall + 0.6 * n + bump(x_, y_, (-20, -13), 3.4, 6) + bump(x_, y_, (20, -12), 2.4, 6)
    f.land(crust, ("mg_a", "mg_c", "mg_b"), ((1.6, "mg_b", "mg_a"), (3.0, "mg_d", "mg_b"), (99, "mg_e", "mg_d")), 142)
    land = f.on("mg_a", "mg_b", "mg_c", "mg_d", "mg_e") & ~f.beast
    f.g[land & (crack < wide) & (Z > 4.6)] = 0
    bed = land & (crack < wide) & (Z <= 4.6)
    f.g[bed & (Z > 1.2)] = V.M["md_fire"]
    f.g[bed & (Z > 3.0)] = V.M["md_glow"]
    f.g[bed & (Z > 3.4) & (crack < wide * 0.4)] = V.M["md_hot"]
    f.g[land & (crack >= wide) & (crack < wide + 0.6) & (Z > 4.0)] = V.M["md_crust"]
    for i, (x0, y0, h, r, l) in enumerate(((-20.5, -13.0, 10, 3.4, 0.12), (20.6, -12.6, 8, 3.0, -0.1), (-21.4, 12.4, 5, 2.2, 0.15), (21.6, 9.0, 4, 1.8, -0.1))):
        f.spike(x0, y0, h, r, ("mg_b", "mg_c", "mg_d"), 360 + i, (l, 0), 5.0, 2.2)
    return f.done()


def ram(pose):
    """The Old Ram in a leap over its whaling ground: the fleet it holed lies in
    green fog, with their floats still up and a mast or two."""
    f = Figure(0.076, (100, 92, 84), (10, 30), 7.4)
    f.pose(pose)
    X, Y, Z = f.grid()
    night = f.on("om_night")                             # a toy's stars are painted on
    glitter = np.random.default_rng(5).random(f.g.shape)
    f.g[night & (glitter < 0.10)] = V.M["om_star3"]
    f.g[night & (glitter < 0.05)] = V.M["om_star2"]
    f.g[night & (glitter < 0.022)] = V.M["om_star"]
    puff = lumps(f, 7.0, 151)
    f.land(lambda x, y, n, q: 4.4 + 4.2 * puff + bump(x, y, (-19, -13), 5, 7) * (0.4 + puff) + bump(x, y, (19, -14), 4, 6) * (0.4 + puff),
           ("om_dead2", "om_dead2", "om_dead"), ((2.0, "om_dead2", "om_dead"), (4.4, "om_dead", "om_dead2"), (99, "umbra_black2", "om_dead")), 152)
    fog = f.on("om_dead", "om_dead2") & ~f.beast & (Z > f.top - 1.1)
    high = Z + 1.2 * f.flat_noise(3, 153)
    f.g[fog] = V.M["om_dead"]
    f.g[fog & (high > 8.6)] = V.M["om_dead2"]
    f.g[fog & (f.flat_noise(1.4, 154) > 0.93)] = V.M["om_dim"]
    for i, (x, y, z, r, tx, ty, m) in enumerate(((13, 10.5, 9.4, 5.2, -0.30, 0.25, "om_iron2"), (18, 3, 9.6, 4.4, -0.25, -0.2, "om_rust"), (-14, 11.5, 8.8, 4.6, 0.30, 0.25, "om_rust2"), (0, 13.5, 8.0, 3.2, 0.05, 0.4, "om_iron"), (-19, 2, 9.0, 3.6, 0.3, -0.1, "om_iron2"))):
        f.slab((x, y, z), r, 1.1, (tx, ty), (m, "gunmetal2"), 370 + i)
    for i, (x, y, h, l) in enumerate(((-19.5, -12.5, 12, 0.12), (17.0, -14.0, 11, -0.16))):                  # masts
        cx = X - x - l * (Z - 5)
        f.g[(np.abs(cx) < 0.55) & (np.abs(Y - y) < 0.55) & (Z > 5) & (Z < 5 + h) & (f.g == 0)] = V.M["om_rust2"]
        f.g[(np.abs(cx) < 2.4 - 0.6 * i) & (np.abs(Y - y) < 0.35) & (np.abs(Z - 2.6 - h) < 0.5) & (f.g == 0)] = V.M["om_rust"]
    for x, y, z in ((-6, 14.0, 10.0), (21.0, 12.5, 9.6), (-21, 9.5, 10.2)):                                   # whalers' floats, a lamp on each
        d = np.hypot(X - x, Y - y)
        drum = (d < 1.5) & (np.abs(Z - z) < 1.7) & ((f.g == 0) | ~f.beast)
        f.g[drum] = V.M["om_paint"]
        f.g[drum & (np.abs(Z - z) < 0.5)] = V.M["om_bone"]
        f.g[(d < 0.6) & (Z > z + 1.6) & (Z < z + 2.7) & (f.g == 0)] = V.M["om_lamp"]
    return f.done()


def squat(pose):
    """The Squatter with its ship reared up behind it, on the deck of its
    outlaw base: worn plates, a corner of the landing pad's ring, and the rock behind it with a red strip along its foot."""
    f = Figure(0.081, (96, 84, 100), (30, 60), 9.6)
    f.pose(pose)
    for a, b in (("sq_hull2", "sq_hull"), ("sq_steel", "sq_hull"), ("sq_steel2", "sq_hull3"), ("sq_dark", "sq_hull3"), ("sq_rust2", "sq_rust")):
        f.g[f.g == V.M[a]] = V.M[b]                      # a toy's plates are painted in fewer tones ...
    ship = [f.on(q) for q in ("sq_hull", "sq_hull3", "sq_rust")]
    share = np.stack([uniform_filter(q.astype(np.float32), 7) * w for q, w in zip(ship, (1.0, 0.9, 2.0))])
    for q, m in enumerate(("sq_hull", "sq_hull3", "sq_rust")):
        f.g[(ship[0] | ship[1] | ship[2]) & (share.argmax(0) == q)] = V.M[m]      # ... and in patches, not specks
    X, Y, Z = f.grid()
    f.land(lambda x, y, n, q: 6.0 + 0.0 * n, ("sq_dark", "sq_steel2", "sq_dark"), ((99, "sq_steel2", "sq_steel2"),), 171)
    deck = (f.edge < -0.4) & ~f.beast
    top = deck & (Z > 5) & (Z < 6)
    n = f.flat_noise(5, 172)
    plate = np.floor((X + 60) / 8.0) * 3 + np.floor((Y + 60) / 6.5) * 5
    f.g[top & (np.mod(plate, 7) < 2)] = V.M["sq_steel"]
    f.g[top & ((np.mod(X + 60, 8.0) < 0.6) | (np.mod(Y + 60, 6.5) < 0.6))] = V.M["sq_dark"]
    ring = np.hypot(X - 6, Y + 7)
    f.g[top & (np.abs(ring - 17.5) < 0.8) & (n < 0.60)] = V.M["sq_hull"]
    f.g[top & (np.abs(ring - 15.4) < 0.7) & (np.mod(np.arctan2(Y + 7, X - 6) * 7, 1) < 0.5) & (n < 0.60)] = V.M["sq_stripe"]
    f.g[top & (n > 0.80)] = V.M["sq_rust2"]
    f.g[deck & (np.hypot(X + 17, Y + 9) + 3 * (n - 0.5) < 3.6) & (Z > 3) & (Z < 6)] = V.M["sq_dark"]      # a hole in it
    m, small = f.flat_noise(7, 173), f.flat_noise(2.5, 174)
    high = np.floor((8.0 + 9.0 * m + 3.0 * small + 0.5 * np.clip(Y - 14, 0, 9)) / 1.5) * 1.5
    rock = (Y + 5 * (m - 0.5) > 13.6 - 0.10 * np.clip(-X, 0, 30)) & (X < -3 + 6 * small) & (Z > 5) & (Z < high) & (f.g == 0) & (f.edge < -0.4)
    for q, name in enumerate(("ds_rock3", "ds_rock2", "ds_rock")):                                       # the asteroid it lives in
        f.g[rock & (np.floor(np.clip(small * 3.4 - 0.2, 0, 2.9)) == q)] = V.M[name]
    front = rock & ~np.roll(rock, 1, 1)
    f.g[front & (Z > 7.2) & (Z < 8.4) & (np.mod(X, 4.0) < 2.9)] = V.M["ds_neon"]
    return f.done()


# ------------------------------------------------------------------ the stand


def stand(gold=False):
    """A round-cornered block of dark timber between two steel lips, its top lit
    round the edge, a name plate in front. y here is a model's own: front is -y."""
    m = V.Model(56, 42, 25)
    X, Y, Z = m._grid()
    trim, trim2, body, body2 = ("gold2", "gold", "umbra_black2", "umbra_black") if gold else ("gunmetal2", "steel2", "bark2", "bark")
    m.block(-26, -19, 0, 26, 19, 3, trim, r=6)
    m.block(-25, -18, 3, 25, 18, 4, trim2, r=4.5)
    m.block(-23, -16, 4, 23, 16, 19, body, r=4)
    grain = np.broadcast_to(np.sin(Z * 1.5 + noise3(m.g.shape, 12, 3) * 6 + X * 0.1), m.g.shape)
    m.fill((m.g == V.M[body]) & (grain > 0.4), body2)
    m.block(-25, -18, 19, 25, 18, 20, trim2, r=4.5)
    m.block(-26, -19, 20, 26, 19, 23, trim, r=5)
    m.block(-24.5, -17.5, 22.5, 24.5, 17.5, 23.5, "lamp_amber" if gold else "lamp_white", r=4)
    m.block(-23.5, -16.5, 22.5, 23.5, 16.5, 24, "smoke_dark", r=3.5)
    m.box(-12, -17, 7, 12, -15.5, 15, trim2)                           # the name plate
    m.box(-11, -17.5, 8, 11, -16.5, 14, "gold" if not gold else "umbra_black")
    for z, w in ((12, 7.5), (9.6, 5)):
        m.box(-w, -18, z - 0.4, w, -17, z + 0.4, "bark2" if not gold else "gold")
    m.soft = False
    m.extra["true_shade"] = True
    return m


def bits(name):
    """What moves in the scenes (giants.gd _figure_air): a flake, a grain, a
    spark, a puff in three sizes, a bird with its wings up and down, two bolts."""
    m = V.Model(12, 12, 26 if name.startswith("bolt") else 8)
    X, Y, Z = m._grid()
    m.soft = False
    if name in ("snow", "sand", "ember", "leaf", "firefly"):
        m.box(-0.5, -0.5, 0, 0.5, 0.5, 1, {"snow": "white", "sand": "ter_sand", "ember": "fire_yellow", "leaf": "leaf3", "firefly": "window"}[name])
    elif name.startswith(("smoke", "mist")):
        r = (1.3, 2.0, 2.7)[int(name[-1])]
        n = noise3(m.g.shape, 3, 7 + int(name[-1]))
        flat = (1.0, 1.0) if name[0] == "s" else (1.7, 2.0)            # mist lies in a sheet
        m.fill(np.sqrt((X / flat[0]) ** 2 + Y ** 2 + ((Z - 3) * flat[1]) ** 2) < r * (0.35 + 1.2 * n), "smoke" if name[0] == "s" else "vapour")
    elif name.startswith("bird"):
        up = 0.8 if name[-1] == "0" else -0.5
        m.box(-0.5, -1, 1.5, 0.5, 1, 2, "ivory")
        for s in (-1, 1):
            m.box(min(s * 0.5, s * 1.5), -0.5, 1.5 + up * 0.5, max(s * 0.5, s * 1.5), 0.5, 2 + up * 0.5, "ivory")
            m.box(min(s * 1.5, s * 2.5), -0.5, 1.5 + up, max(s * 1.5, s * 2.5), 0.5, 2 + up, "ivory2")
    else:
        rng = np.random.default_rng(3 + int(name[-1]))
        x, y = 0.0, 0.0
        for z in range(0, 26, 3):
            nx, ny = float(rng.uniform(-2.6, 2.6)) + z * 0.08, float(rng.uniform(-1, 1))
            m.bar((x, y, z), (nx, ny, min(z + 3, 25.5)), 0.55, "engine_hot")
            x, y = nx, ny
    m.extra["true_shade"] = True
    return m


BITS = ["snow", "sand", "ember", "leaf", "firefly", "smoke0", "smoke1", "smoke2", "mist0", "mist1", "mist2", "bird0", "bird1", "bolt0", "bolt1"]
FIGURES = {"kraken": kraken, "worm": worm, "hill": hill, "ray": ray, "spotted": spotted, "crab": crab, "stilt": stilt, "stag": stag,
           "moon": moon, "nebula": nebula, "ring": ring, "storm": storm, "hole": hole, "sun": sun, "grave": grave, "wound": wound, "ram": ram, "squat": squat}


def make(n, poses):
    if n in BITS:
        return bits(n)
    return stand(n == "gold") if n in ("stand", "gold") else FIGURES[n](os.path.join(poses, n + ".json"))


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    slow = "--fast" not in sys.argv
    poses = args.pop(0) if args and os.path.isdir(args[0]) else ""
    for n in args or ["stand", "gold"] + BITS + (list(FIGURES) if poses else []):
        m = make(n, poses)
        w = (m.sx + 2) * (m.sz + 1)
        assert w <= 16384, "%s: a sheet of %d is too wide" % (n, w)
        m.export(("vx_gb_toy_" if n in BITS else "vx_gb_trophy_") + n, blend=slow, preview=slow)
        print(n, m.g.shape, "sheet", w)


if __name__ == "__main__":
    main()
