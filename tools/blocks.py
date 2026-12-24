"""The graffiti of tools/graffiti.py as the game draws it: in the walls' own
blocks. The same pieces are run on a Wall whose brushes work in whole cells
with the 31 flat colours of the advert books (voxlib.py AD_COLOURS): stepped
edges, a line one cell wide, light and shade a step each, lettering of its
own. What was only wall behind a piece (older names, mist, rollered patches)
is left out: the game has a real wall there (godot/src/art/wall_paint.gd)."""
import math
import os
import sys

import numpy as np
from PIL import Image

import letters as L
import spray as S

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art", "voxel", "pipeline"))
import voxlib as V  # noqa: E402

INK = [(n, S.can(tuple(int(h[i : i + 2], 16) for i in (1, 3, 5)))) for n, h in V.AD_COLOURS] if not isinstance(V.AD_COLOURS, dict) else [(n, S.can(tuple(int(h[i : i + 2], 16) for i in (1, 3, 5)))) for n, h in V.AD_COLOURS.items()]
TABLE = np.stack([c for _n, c in INK])
NAME = {n: i for i, (n, _c) in enumerate(INK)}
NONE = 255
WIDE, HIGH = 72, 56              # cells a piece fills at most; a long one runs on
FONT = {
    "A": "01110 10001 10001 11111 10001 10001 10001", "B": "11110 10001 10001 11110 10001 10001 11110", "C": "01111 10000 10000 10000 10000 10000 01111",
    "D": "11110 10001 10001 10001 10001 10001 11110", "E": "11111 10000 10000 11110 10000 10000 11111", "F": "11111 10000 10000 11110 10000 10000 10000",
    "G": "01111 10000 10000 10011 10001 10001 01111", "H": "10001 10001 10001 11111 10001 10001 10001", "I": "1 1 1 1 1 1 1", "J": "00111 00010 00010 00010 00010 10010 01100",
    "K": "10001 10010 10100 11000 10100 10010 10001", "L": "1000 1000 1000 1000 1000 1000 1111", "M": "10001 11011 10101 10101 10001 10001 10001", "N": "10001 11001 11001 10101 10011 10011 10001",
    "O": "01110 10001 10001 10001 10001 10001 01110", "P": "11110 10001 10001 11110 10000 10000 10000", "R": "11110 10001 10001 11110 10100 10010 10001", "S": "01111 10000 10000 01110 00001 00001 11110",
    "T": "11111 00100 00100 00100 00100 00100 00100", "U": "10001 10001 10001 10001 10001 10001 01110", "V": "10001 10001 10001 10001 01010 01010 00100", "W": "10001 10001 10001 10101 10101 11011 10001",
    "X": "10001 10001 01010 00100 01010 10001 10001", "Y": "10001 10001 01010 00100 00100 00100 00100", "Z": "11111 00001 00010 00100 01000 10000 11111",
    "?": "01110 10001 00001 00110 00100 00000 00100", "5": "11111 10000 11110 00001 00001 10001 01110", "8": "01110 10001 10001 01110 10001 10001 01110", " ": "00 00 00 00 00 00 00",
}


def near(c):
    """The ink nearest a colour (rgb 0..1, any shape of array)."""
    c = np.asarray(c, np.float32)
    d = ((c[..., None, :] - TABLE) * (0.9, 1.2, 0.7)) ** 2
    return d.sum(-1).argmin(-1)


class Cells(S.Wall):
    """A Wall kept in cells. org: the first one's corner, cell: how wide."""

    org, cell = (0.0, 0.0), 18.0

    def __init__(self, w, h, sd=1):
        super().__init__(w, h, sd)
        self.nx, self.ny = int((self.w - self.org[0]) / self.cell), int((self.h - self.org[1]) / self.cell)
        self.ink = np.full((self.ny, self.nx), NONE, np.uint8)
        self.words = []

    def small(self, a):
        x, y = self.org
        return np.asarray(Image.fromarray(np.asarray(a, np.float32)).resize((self.nx, self.ny), Image.BOX, (x, y, x + self.nx * self.cell, y + self.ny * self.cell)))

    def put(self, mask, col, k=1.0, over=0.45):
        if k < 0.5:
            return
        on = self.small(mask) > over
        if isinstance(col, np.ndarray) and col.ndim == 3:
            self.ink[on] = near(np.stack([self.small(col[..., i]) for i in range(3)], -1))[on]
        else:
            self.ink[on] = near(S.can(col))

    def under(self, mask, col, k=1.0):
        on = (self.small(mask) > 0.45) & (self.ink == NONE)
        self.ink[on] = near(S.can(col))

    def runs(self, mask, col, n=9, long=90, wide=(4, 9)):
        on = self.small(mask) > 0.45
        xs = np.nonzero(on.any(0))[0]
        for x in self.rng.choice(xs, min(len(xs), max(2, n // 3)), replace=False):
            y = np.nonzero(on[:, x])[0].max() + 1
            for z in range(y, min(self.ny, y + int(self.rng.integers(2, 6)))):
                if self.ink[z, x] in (NONE, NAME["black"]):
                    self.ink[z, x] = near(S.can(col))

    def at(self, p):
        return (np.asarray(p, float) + S.RIM - np.array(self.org)) / self.cell

    def done(self, worn=0.3, size=768):
        for text, x, y, col, under in self.words:
            write(self, text, x, y, col, under)
        ys, xs = np.nonzero(self.ink != NONE)
        self.box = (xs.min(), ys.min(), xs.max() + 1, ys.max() + 1)
        return self


def edge(on):
    out = np.zeros_like(on)
    out[1:] |= on[:-1]
    out[:-1] |= on[1:]
    out[:, 1:] |= on[:, :-1]
    out[:, :-1] |= on[:, 1:]
    return out & ~on


def paint(w, mask, cols, line="black", r=8, shine="white", sd=0, patch=0.7, shade=0.6, way=(0, 1), edge_=3.0, edge=None):
    """Flat steps of the colours, a cell of light along the upper left and of
    shade along the lower right, a line one cell wide round it."""
    on = w.small(mask) > 0.45
    if on.any():
        cols = cols if isinstance(cols, tuple) else (cols,)
        yy, xx = np.mgrid[0 : w.ny, 0 : w.nx]
        p = xx * way[0] + yy * way[1]
        lo, hi = p[on].min(), p[on].max() + 1
        i = np.clip(((p - lo) / (hi - lo) * len(cols)).astype(int), 0, len(cols) - 1)
        rgb = np.stack([S.can(c) for c in cols])[i]
        ink = near(rgb)
        n = min(on.any(0).sum(), on.any(1).sum())
        if n > 6:
            gone = lambda dx, dy: ~np.roll(np.roll(on, dy, 0), dx, 1)
            low = on & (gone(0, -1) | gone(-1, 0) | (gone(-1, -1) & (n > 14)) | (gone(0, -2) & (n > 20)))
            ink = np.where(low, near(rgb * 0.62), ink)
            if shine:
                ink = np.where(on & ~low & (gone(0, 1) | gone(1, 0)), near(np.clip(rgb * 0.55 + 0.45, 0, 1)), ink)
        w.ink[on] = ink[on]
        if line:
            outline(w, on, line)
    return L.signed(mask)


def outline(w, on, col="black"):
    w.ink[edge(on)] = near(S.can(col))


def can_line(w, runs, col, r, soft=0.35, speckle=1.0, drip=0, k=0.96, nib=None, long=120):
    n = max(1, int(round(r * 2 / w.cell)))
    c = near(S.can(col))
    ends = []
    for run in runs:
        q = w.at(run)
        for a, b in zip(q[:-1], q[1:]):
            m = int(max(1, np.ceil(np.abs(b - a).max() * 1.5)))
            for t in np.linspace(0, 1, m + 1):
                x, y = a + (b - a) * t - (n - 1) / 2
                x, y = int(math.floor(x)), int(math.floor(y))
                w.ink[max(0, y) : max(0, y + n), max(0, x) : max(0, x + n)] = c
        ends.append(q[-1])
    for x, y in ends[: drip // 4]:
        for z in range(int(y), int(y) + int(w.rng.integers(2, 5))):
            if 0 <= z < w.ny and 0 <= int(x) < w.nx and w.ink[z, int(x)] == NONE:
                w.ink[z, int(x)] = c


def write(w, text, x, y, col, under):
    """Thin capitals seven cells high, off the level, a line under them."""
    rows = [FONT[c].split() for c in text]
    long = sum(len(r[0]) + 1 for r in rows) - 1
    x = int(np.clip(x, 0, max(0, w.nx - long)))
    y = int(np.clip(y, 8, w.ny - 3))
    c = np.asarray(S.can(col), np.float32)[:3]
    if c @ (0.3, 0.59, 0.11) < 0.62:           # thin letters on a dark wall: a pale one of the same colour
        c = c * 0.45 + 0.55
    c = near(c)
    dark = near(S.can("black"))
    on = np.zeros_like(w.ink, bool)
    at = x
    for i, r in enumerate(rows):
        up = (0, 1, 0, 0, 1)[i % 5]
        for j, s in enumerate(r):
            for k, b in enumerate(s):
                if b == "1" and 0 <= at + k < w.nx:
                    on[y - 7 + j - up, at + k] = True
        at += len(r[0]) + 1
    if under:
        on[y + 1, x : x + long + 1] = True
    back = edge(on) & (w.ink != NONE)         # over the picture it needs an edge to be read
    w.ink[back] = dark
    w.ink[on] = c


def tag(w, text, x, y, high, col, r=None, marker=False, under=True, extra="", drip=5, slant=0.22, climb=0.05, k=0.96, gap=0.02, wide=0.74, long=120, to=None):
    if k < 0.85 or marker:                    # somebody else's name: only wall
        return
    long_ = sum(len(FONT[c].split()[0]) + 1 for c in text)
    a, b = w.at((x, y)), w.at((to or x + high * wide * len(text) * 0.95, y))
    w.words.append((text, (a[0] + b[0] - long_) / 2, a[1], col, under))


def stencil(w, m, x, y, tones, card=26, mist="white", k=0.95, levels=None, soft=1.6):
    a = w.place(m["a"].astype(np.float32), x, y)
    v = w.place(m["rgb"].mean(-1) * (0.4 + 0.8 * m["lit"] if m["far"] is not None else 1), x, y)
    on = w.small(a) > 0.45
    v = w.small(v) / np.maximum(w.small(a), 0.1)
    cuts = np.quantile(v[on], np.linspace(0, 1, len(tones) + 1)[1:-1])
    w.ink[on] = np.array([near(S.can(c or "black")) for c in tones])[np.searchsorted(cuts, v)][on]
    outline(w, on)


def paper(w, x, y, wide, high, col="cream", turn=0.0, torn=0.35, sd=0):
    m = S.step(wide / 2 - np.abs(w.xx - x), -1, 1) * S.step(high / 2 - np.abs(w.yy - y), -1, 1) * (S.cloudy(w.w, w.h, 90, w.sd + sd + 55) < 1 - torn)
    w.put(m, col)
    return m


def run(fn):
    """A piece in cells: rows of ink numbers, NONE where nothing was sprayed."""
    kept = {k: getattr(L, k) for k in ("paint", "sketch", "can_line", "tag", "rough", "ring", "buff", "stencil", "paper")}
    wall, was = S.Wall, fn.__globals__["T"]
    L.paint, L.can_line, L.tag, L.stencil, L.paper = paint, can_line, tag, stencil, paper
    L.rough = lambda w, mask, r=2.0, sd=0: mask
    L.ring = lambda w, d, at, r, sd=0: (np.abs(d - at) < w.cell * 0.55).astype(np.float32)
    L.sketch = lambda w, D, r, sd=0, col="black", k=0.95: outline(w, w.small(D > 0) > 0.45, col)
    L.buff = lambda *a, **k: None
    S.Wall = Cells
    fn.__globals__["T"] = tag
    try:
        Cells.org, Cells.cell = (0.0, 0.0), 14.0
        for _ in range(3):                    # the size that fills the cells there are
            w = fn()
            x0, y0, x1, y1 = w.box
            c = Cells.cell
            long = (x1 - x0) / (y1 - y0) > 2.1
            org = (w.org[0] + x0 * c, w.org[1] + y0 * c)
            Cells.cell = max((x1 - x0) * c / ((WIDE if not long else 104) - 1), (y1 - y0) * c / ((HIGH if not long else 44) - 1))
            Cells.org = (max(0, org[0] - Cells.cell), max(0, org[1] - Cells.cell))
        Cells.org, Cells.cell = w.org, w.cell
    finally:
        S.Wall = wall
        fn.__globals__["T"] = was
        for k, f in kept.items():
            setattr(L, k, f)
    x0, y0, x1, y1 = w.box
    return w.ink[y0:y1, x0:x1]


def picture(ink):
    out = np.zeros(ink.shape + (4,), np.uint8)
    on = ink != NONE
    out[on, :3] = (TABLE[ink[on]] * 255).astype(np.uint8)
    out[on, 3] = 255
    return Image.fromarray(out)


def _one(job):
    return job[0], run(job[1])


def main():
    """python3 tools/blocks.py [NAME ...]: godot/assets/graffiti.json, every
    piece as rows of letters, A for the first ink, a dot for bare wall."""
    import json
    from multiprocessing import Pool

    import graffiti as G

    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "assets", "graffiti.json")
    jobs = [("%s_%d" % (who, i), fn) for who, fns in G.PIECES.items() for i, fn in enumerate(fns) if len(sys.argv) < 2 or fn.__name__ in sys.argv[1:]]
    old = json.load(open(path)) if len(sys.argv) > 1 and os.path.exists(path) else {}
    with Pool(4) as p:
        for name, ink in p.imap(_one, jobs, 1):
            old[name] = ["".join("." if n == NONE else chr(65 + n) for n in row) for row in ink]
    with open(path, "w") as f:
        json.dump(old, f, indent=0, sort_keys=True)
        f.write("\n")


if __name__ == "__main__":
    main()
