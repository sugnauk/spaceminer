"""The giants you killed as toy figures, each on a display stand in your armoury
(godot/src/planets/giants/giants.gd draw_figure). Run from the repo root:

    godot --headless --path godot -s res://tools/trophy_pose.gd -- /tmp/poses
    python3 art/voxel/pipeline/trophies.py /tmp/poses [names...] [--fast]

  vx_gb_trophy_stand, _gold   the stand, and the one for an Elite kill
  vx_gb_trophy_<kind>         the whole beast in small, on a piece of its country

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

import voxlib  # noqa: E402
from finer import V, noise3  # noqa: E402

CELL = 0.4                     # a figure's cells, in voxels
WORLD = 1.5                    # units of the game to a voxel (voxel.gd VOXEL)
LOOKS = 3                      # looks into a cell each way
_parts = {}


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

    def axes(self):
        return [(np.arange(n) + 0.5) * CELL - h for n, h in zip(self.g.shape, self.half)]

    def grid(self):
        x, y, z = self.axes()
        return x[:, None, None], y[None, :, None], z[None, None, :]

    def pose(self, path):
        with open(path) as f:
            for p in json.load(f)["parts"]:
                self.put(*p)

    def put(self, name, at, bx, by, bz, pivot, only, low, upto):
        src, cell, book = part(name)
        if book:
            assert self.book in (0, book), "two books of colours in one figure"
            self.book = book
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

    def land(self, rx, ry, h, mats, seed, cut="ter"):
        """A round piece of country under it: h (x, y) -> height; mats from the
        top down, the last for the cut edge."""
        X, Y, Z = self.grid()
        n = noise3(self.g.shape[:2] + (1,), 12, seed)
        fine = noise3(self.g.shape[:2] + (1,), 3.2, seed + 1)
        r = (np.abs(X / rx) ** 2.6 + np.abs(Y / ry) ** 2.6) ** (1 / 2.6)
        top = h(X, Y, n, fine)
        on = (r < 1) & (Z < top - 1.4 * np.clip((r - 0.93) / 0.07, 0, 1) ** 2)
        t = n * 0.6 + fine * 0.4
        self.fill(on, mats[0])
        ground = on & (self.g == V.M[mats[0]])
        self.fill(ground & (t > 0.52), mats[1], True)
        self.fill(ground & (t < 0.36), mats[2], True)
        self.fill(ground & (Z < top - 1.6) & (r > 0.9), mats[3], True)
        self.fill(ground & (Z < top - 1.6) & (r > 0.9) & (np.sin(Z * 3.4 + n * 5) > 0.6), mats[4], True)
        return r, top

    def done(self):
        g = self.g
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
    f = Figure(0.19, (80, 72, 72), (0, 14), 3.4)
    f.pose(pose)
    X, Y, Z = f.grid()
    r, top = f.land(23, 17, lambda x, y, n, q: 3.2 + 0.5 * (n > 0.5), ("ice_white", "ice_top", "ice_blue", "ice_deep", "ice_blue"), 5)
    hole = np.hypot(X / 1.1, Y - 0.5) + noise3(f.g.shape[:2] + (1,), 5, 9) * 3        # broken open round it
    g = np.isin(f.g, [V.M[q] for q in ("ice_white", "ice_top", "ice_blue")])
    f.g[g & np.broadcast_to((hole < 11.5) & (Z > 2.2), g.shape)] = 0
    f.fill((hole < 13) & (Z < 2.2), "ice_water", True)
    a = np.arctan2(Y, X)
    crack = np.abs(np.sin(a * 3.5 + noise3(f.g.shape[:2] + (1,), 7, 11) * 3)) < 0.07
    f.fill(g & (f.g > 0) & crack & (hole >= 11.5) & (Z > top - 0.9), "ice_deep", True)
    return f.done()


def worm(pose):
    f = Figure(0.155, (96, 80, 72), (12, 14), 3.6)
    f.pose(pose)

    def dune(x, y, n, q):
        hill = sum(h * np.exp(-((x - a) ** 2 + (y - b) ** 2) / w) for a, b, h, w in ((-2, -4, 2.8, 34), (-13, 4, 2.2, 20), (17, -9, 1.6, 20)))
        return 3.4 + hill + 0.35 * np.sin(x * 1.1 + y * 0.5 + n * 7)
    f.land(26, 17, dune, ("wm_crust", "wood_warm", "wm_sheen", "wm_hide", "wm_sheen"), 21)
    return f.done()


def hill(pose):
    f = Figure(0.18, (90, 80, 60), (30, 22), 3.4)
    f.pose(pose)
    f.land(27, 18, lambda x, y, n, q: 3.0 + 0.9 * (q > 0.55) + 0.5 * n, ("hb_turf", "banner", "st_moss3", "bark2", "bark"), 31)
    return f.done()


def ray(pose):
    f = Figure(0.168, (90, 84, 60), (0, 0), 6.0)
    f.pose(pose)
    X, Y, Z = f.grid()
    f.land(19, 15, lambda x, y, n, q: 2.6 + 7.0 * np.exp(-((x + 2) ** 2 + (y + 1) ** 2) / 34.0) * (0.7 + 0.6 * n) + 1.2 * n + 0.5 * (q > 0.6),
           ("ry_rock", "ry_rock2", "ry_rock4", "ry_rock3", "ry_rock2"), 41)
    f.fill((np.hypot(X, Y) < 0.75) & (Z < 22), "ry_glass")            # the rod it flies on
    return f.done()


def crab(pose):
    f = Figure(0.142, (92, 80, 56), (4, 22), 3.4)
    f.pose(pose)
    for a, b in (("cr_rim", "cr_rock2"), ("cr_rock4", "cr_rock3")):    # its seams are finer than a cell: fewer tones, or it is all specks
        f.g[f.g == V.M[a]] = V.M[b]
    X, Y, Z = f.grid()
    r, top = f.land(27, 18, lambda x, y, n, q: 3.0 + 0.7 * n + 0.6 * (q > 0.6), ("cr_ash3", "cr_bone3", "cr_ash", "cr_rock2", "cr_rim"), 51)
    g = np.isin(f.g, [V.M[q] for q in ("cr_ash", "cr_ash3", "cr_bone3")]) & (Z > top - 1.2)
    n = noise3(f.g.shape[:2] + (1,), 24, 53) + 0.12 * noise3(f.g.shape[:2] + (1,), 5, 54)
    pool = np.minimum(np.hypot((X - 1) / 1.7, Y - 14.5) + 1.6, np.hypot((X - 16) / 1.3, Y + 10)) + 5 * n         # lava, darker than the beast's own light
    for wide, mat in ((7.6, "cr_rim"), (6.7, "cr_glow4"), (5.6, "cr_glow3")):
        f.fill(g & (pool < wide) & (r < 0.95), mat, True)
    return f.done()


def stilt(pose):
    f = Figure(0.135, (108, 96, 80), (0, 0), 3.4)
    f.pose(pose)
    f.land(27, 18, lambda x, y, n, q: 3.0 + 0.8 * n + 0.6 * (q > 0.6), ("sw_leaf4", "sw_leaf4", "sw_moss2", "sw_soil", "sw_rim"), 61)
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


FIGURES = {"kraken": kraken, "worm": worm, "hill": hill, "ray": ray, "crab": crab, "stilt": stilt}


def make(n, poses):
    return stand(n == "gold") if n in ("stand", "gold") else FIGURES[n](os.path.join(poses, n + ".json"))


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    slow = "--fast" not in sys.argv
    poses = args.pop(0) if args and os.path.isdir(args[0]) else ""
    for n in args or ["stand", "gold"] + (list(FIGURES) if poses else []):
        m = make(n, poses)
        w = (m.sx + 2) * (m.sz + 1)
        assert w <= 16384, "%s: a sheet of %d is too wide" % (n, w)
        m.export("vx_gb_trophy_" + n, blend=slow, preview=slow)
        print(n, m.g.shape, "sheet", w)


if __name__ == "__main__":
    main()
