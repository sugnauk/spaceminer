"""Hulls with parts that move. A hull drawn on Rig says which pieces work and
how; from that one drawing come:

  vx_ship_<key>       the whole ship with every part in place (shops, maps, icons)
  vx_ship_<key>_bare  the same ship without them, drawn in flight under the parts
  vx_wk_<key>_*       the parts, each about its own middle

and the hull's manifest gains "works", the list godot/src/art/ship_parts.gd
moves them by. Parts wear the same dirt as the hull, so nothing jumps when
one is swapped for the other.
"""
import json
import os

import numpy as np

import fine_wear
import voxlib as V
from fine_kit import Hull

PX = V.VOXEL


class Rig(Hull):
    """part() for one piece about a point, pair() for a mirrored two and
    rack() for rounds that are used up. `draw` paints the piece in place;
    **how goes to the game as it is (move, axis, drive, rate ...)."""
    bare = False
    k = 1.0

    def __init__(self, *a, **kw):
        super().__init__(*a, **kw)
        self.cut_out = []           # (name, middle, mask, voxels), a model each
        self.works = []

    def _take(self, draw):
        was = self.g.copy()
        draw()
        mask = (self.g != was) & (self.g != 0)
        got = np.where(mask, self.g, 0)
        self.keep |= mask.any(axis=2)
        if self.bare:
            self.g = was
        return mask, got

    def ring(self, r, n, turn=0.0):
        """Mouths of n guns set round a turning ring, r out: its `tips`. Only
        the one facing the target fires (hull_fit.gd turret_muzzle)."""
        a = [turn + i * 2 * np.pi / n for i in range(n)]
        return [self._px((r * np.cos(t), r * np.sin(t), 0)) for t in a]

    def resize(self, k):
        """The finished ship k times as big: call last. For a hull drawn on
        comfortable numbers that has to fit its hangar."""
        self.k = k
        self.extra["fine"] *= k
        self.anchors = {n: [[round(v * k, 2) for v in p] for p in ps] for n, ps in self.anchors.items()}
        for w in self.works:
            for key in ("at", "out", "amp"):
                if isinstance(w.get(key), list):
                    w[key] = [round(v * k, 2) for v in w[key]]
            for key in ("slots", "tips", "mouth"):
                if key in w:
                    w[key] = [[round(v * k, 2) for v in p] for p in w[key]]

    def mouth(self, *at):
        """Where a part's own mining beams leave it, from its middle: its
        `mouth` (ship_parts.gd heads)."""
        return [self._px(p) for p in at]

    def _px(self, at):
        return [round(at[0] * PX, 2), round(-at[1] * PX, 2), round(at[2] * PX, 2)]

    def part(self, model, at, draw, **how):
        mask, got = self._take(draw)
        self.cut_out.append((model, at, mask, got))
        self.works.append(dict(model=model, at=self._px(at), **how))

    def pair(self, name, at, draw, flip=(), **how):
        """`flip`: keys whose value turns round on the starboard side."""
        mask, got = self._take(draw)
        for tag, s in (("l", 1), ("r", -1)):
            side = mask & (self.Y * s > 0)
            here = (at[0], at[1] * s, at[2])
            h = {k: ([v[0], -v[1], v[2]] if isinstance(v, list) else -v) if s < 0 and k in flip else v for k, v in how.items()}
            if s < 0 and "mouth" in h:             # its beams leave the other arm mirrored
                h["mouth"] = [[x, -y, z] for x, y, z in h["mouth"]]
            self.cut_out.append((name + "_" + tag, here, side, np.where(side, got, 0)))
            self.works.append(dict(model=name + "_" + tag, at=self._px(here), **h))

    def rack(self, name, slots, draw, **how):
        """slots: middles on the port side; draw(slot) paints both sides'. They
        empty a pair at a time in the order given."""
        for i, at in enumerate(slots):
            mask, got = self._take(lambda: draw(at))
            if i == 0:
                side = mask & (self.Y > 0)
                self.cut_out.append((name, at, side, np.where(side, got, 0)))
        out = [self._px((x, y * s, z)) for x, y, z in slots for s in (1, -1)]
        self.works.append(dict(model=name, at=[0, 0, 0], move="rack", slots=out, **how))


def _piece(name, at, mask, got, full, worn, bare):
    f = full.f
    vox = np.where(mask & (bare.g == 0), worn.g, got)
    vox = np.where(mask, vox, 0)
    i = np.argwhere(mask)
    mid = np.array([at[0] / f + full.sx / 2, at[1] / f + full.sy / 2, at[2] / f])
    half = np.ceil(np.maximum(np.abs(i - mid), np.abs(i + 1 - mid)).max(axis=0)).astype(int) + 1
    m = Hull(*(2 * half * f), f)
    m.extra["fine"] *= full.k
    m.book = full.book
    o = np.round(mid).astype(int) - np.array(m.g.shape) // 2
    j = i - o
    ok = ((j >= 0) & (j < m.g.shape)).all(axis=1)
    i, j = i[ok], j[ok]
    m.g[tuple(j.T)] = vox[tuple(i.T)]
    return m


def build(name, fn, busy, wear):
    """[(model name, model)]: the hull first, then its bare body and parts."""
    full = fn()
    if not getattr(full, "works", None):
        seed = sum(map(ord, name))
        fine_wear.busy(full, seed, busy)
        fine_wear.wear(full, seed, **wear)
        return [(name, full)]
    plain = full.g.copy()
    Rig.bare = True
    try:
        bare = fn()
    finally:
        Rig.bare = False
    seed = sum(map(ord, name))
    fine_wear.busy(full, seed, busy)
    fine_wear.wear(full, seed, **wear)
    out = [(name, full)]
    pieces = [(n, _piece(n, at, mask, got, full, full, bare)) for n, at, mask, got in full.cut_out]
    bare.g = np.where(plain != bare.g, bare.g, full.g)
    return out + [(name + "_bare", bare)] + pieces


def export(name, fn, busy, wear):
    made = build(name, fn, busy, wear)
    hull = made[0][1]
    if len(made) > 1:
        hull.extra["works"] = hull.works
        hull.extra["bare"] = True          # the game draws the parts over <hull>_bare
    man = hull.done(name)
    for n, m in made[1:]:
        m.export(n, blend=False, preview=False, pad=2 if n.endswith("_bare") else 1)
    return hull, man
