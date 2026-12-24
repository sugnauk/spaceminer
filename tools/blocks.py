"""The graffiti of tools/graffiti.py as the game draws it, in two layers. The
pictures are in the walls' own blocks: the same pieces run on a Wall whose
brushes work in whole cells with the 31 flat colours of the advert books
(voxlib.py AD_COLOURS), stepped edges, a line one cell wide, light and shade a
step each. The writing, the names behind and round a picture, runs and
overspray are in cells half as wide, so a quick hand still shows. The game has
real walls (godot/src/art/wall_paint.gd), so none are painted here."""
import math
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as nd

import letters as L
import spray as S

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art", "voxel", "pipeline"))
import voxlib as V  # noqa: E402

INK = [(n, S.can(tuple(int(h[i : i + 2], 16) for i in (1, 3, 5)))) for n, h in V.AD_COLOURS] if not isinstance(V.AD_COLOURS, dict) else [(n, S.can(tuple(int(h[i : i + 2], 16) for i in (1, 3, 5)))) for n, h in V.AD_COLOURS.items()]
TABLE = np.stack([c for _n, c in INK])
NAME = {n: i for i, (n, _c) in enumerate(INK)}
NONE = 255
WIDE, HIGH = 66, 50              # cells a piece fills at most, and one that runs along a wall
WIDE2, HIGH2 = 98, 36
ROOM, ROOM2 = (76, 56), (106, 41)   # and with the names, mist and runs round it
OLD = np.array((62, 56, 72), np.float32) / 255     # what an old name has faded toward


def near(c):
    """The ink nearest a colour (rgb 0..1, any shape of array)."""
    c = np.asarray(c, np.float32)
    d = ((c[..., None, :] - TABLE) * (0.9, 1.2, 0.7)) ** 2
    return d.sum(-1).argmin(-1)


class Cells(S.Wall):
    """A Wall kept in cells. org: the first one's corner, cell: how wide."""

    org, cell, fine, tagging, most = (0.0, 0.0), 18.0, False, False, (9999, 9999)

    def __init__(self, w, h, sd=1):
        super().__init__(w, h, sd)
        self.nx, self.ny = int((self.w - self.org[0]) / self.cell), int((self.h - self.org[1]) / self.cell)
        self.nx, self.ny = min(self.nx, self.most[0]), min(self.ny, self.most[1])
        self.ink = np.full((self.ny, self.nx), NONE, np.uint8)
        self.hand = np.zeros_like(self.ink, bool)     # cells written or sprayed over the picture
        self.said = []

    def lay(self, on, c):
        """Paint of the small cells."""
        self.ink[on] = c[on] if np.ndim(c) else c
        self.hand[on] = True

    def small(self, a):
        x, y = self.org
        return np.asarray(Image.fromarray(np.asarray(a, np.float32)).resize((self.nx, self.ny), Image.BOX, (x, y, x + self.nx * self.cell, y + self.ny * self.cell)))

    def put(self, mask, col, k=1.0, over=0.45):
        if k < 0.5:
            return
        on = self.small(mask) > over
        self.hand[on] = False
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
        ys, xs = np.nonzero(self.ink != NONE)
        box = [(np.array([xs.min(), ys.min()]), np.array([xs.max() + 1, ys.max() + 1]))] if len(xs) and not self.fine else []
        lo, hi = zip(*(box + self.said))
        self.box = (*np.maximum(np.min(lo, 0), 0), *np.minimum(np.max(hi, 0), (self.nx, self.ny)))
        if self.fine:
            mist(self, (self.ink != NONE) & ~self.hand)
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
        w.hand[on] = False
        if line:
            outline(w, on, line)
    return L.signed(mask)


def outline(w, on, col="black"):
    w.ink[edge(on)] = near(S.can(col))
    w.hand[edge(on)] = False


def can_line(w, runs, col, r, soft=0.35, speckle=1.0, drip=0, k=0.96, nib=None, long=120):
    if w.tagging:                             # tag() draws it
        w.runs_ += runs
        return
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
                w.hand[max(0, y) : max(0, y + n), max(0, x) : max(0, x + n)] = False
        ends.append(q[-1])
    for x, y in ends[: drip // 4]:
        for z in range(int(y), int(y) + int(w.rng.integers(2, 5))):
            if 0 <= z < w.ny and 0 <= int(x) < w.nx and w.ink[z, int(x)] == NONE:
                w.ink[z, int(x)] = c


def tag(w, text, x, y, high, col, k=0.96, marker=False, r=None, **how):
    """The same hand as in the painting (letters.py), in small cells: a fat cap
    for a name behind the picture, faded, and a thin one for what it says."""
    old = k < 0.85
    w.tagging, w.runs_ = True, []
    try:
        TAG(w, text, x, y, high, col, r=r, marker=marker, **how)
    finally:
        w.tagging = False
    runs = [w.at(q) for q in w.runs_]
    pts = np.concatenate(runs)
    if not old:
        w.said.append((pts.min(0), pts.max(0)))
    if not w.fine:
        return
    big = 1 if old else min(max(1, 19 * w.cell / high), (w.nx - 6) / np.ptp(pts[:, 0]))
    if big > 1:                               # small writing, as big as can be read
        mid = (pts.min(0) + pts.max(0)) / 2
        runs = [(q - mid) * big + mid for q in runs]
        pts, high = np.concatenate(runs), high * big
    lo, hi = pts.min(0) - 2, pts.max(0) + 3   # all of it on the wall
    by = np.clip(0, -lo, np.maximum(-lo, np.array([w.nx, w.ny]) - hi))
    c = np.asarray(S.can(col), np.float32)[:3]
    if old:
        c = c * 0.6 + OLD * 0.4
    elif c @ (0.3, 0.59, 0.11) < 0.45:        # thin letters on a dark wall
        c = c * 0.6 + 0.4
    on = stroke(w, [q + by for q in runs], 3 if high / w.cell > (17 if old else 26) else (2 if high / w.cell > 15 else 1))
    if not old:                               # over the picture it needs an edge to be read
        w.lay(edge(on) & (w.ink != NONE) & ~w.hand, near(S.can("black")))
    w.lay(on, near(c))
    ends = [(q[-1] + by).astype(int) for q in runs]
    for i in w.rng.permutation(len(ends))[: 2 if old else 5]:
        run_down(w, *ends[i], near(c), int(w.rng.integers(3, 13)))
    dust(w, on, near(c), 0.028)


def stroke(w, runs, n):
    on = np.zeros_like(w.ink, bool)
    for q in runs:
        for a, b in zip(q[:-1], q[1:]):
            for t in np.linspace(0, 1, int(max(1, np.ceil(np.abs(b - a).max() * 2))) + 1):
                x, y = np.floor(a + (b - a) * t - (n - 1) / 2).astype(int)
                on[max(0, y) : max(0, y + n), max(0, x) : max(0, x + n)] = True
    return on


def run_down(w, x, y, c, long):
    for z in range(max(0, y), min(w.ny, y + long)):
        if 0 <= x < w.nx:
            w.ink[z, x], w.hand[z, x] = c, True


def dust(w, on, c, k, far=4):
    """Specks round a stroke, thinner the further out."""
    d = nd.distance_transform_edt(~on)
    w.lay((d > 0) & (w.rng.random(on.shape) < k * np.exp(-d / far) * 2) & (d < far * 3), c)


def mist(w, on):
    """What went past the edge of a picture: a haze of its own colours in small
    cells, and runs off its foot."""
    black = near(S.can("black"))
    lit = on & (w.ink != black)
    if not lit.any():
        return
    d, (yy, xx) = nd.distance_transform_edt(~lit, return_indices=True)
    k = 0.32 * np.exp(-np.maximum(d - 3, 0) / 2.6) * (S.cloudy(w.nx, w.ny, 26, w.sd + 77) > 0.46)
    hit = ~on & (w.ink == NONE) & (d < 13) & (w.rng.random(on.shape) < k)
    w.lay(hit, w.ink[yy, xx])
    xs = np.nonzero(on.any(0))[0]
    for x in w.rng.choice(xs, min(len(xs), 7), replace=False):
        y = np.nonzero(on[:, x])[0].max()
        up = np.nonzero(lit[:, x])[0]
        if len(up) and y - up.max() < 6:
            run_down(w, x, y + 1, w.ink[up.max(), x], int(w.rng.integers(4, 18)))


def stencil(w, m, x, y, tones, card=26, mist="white", k=0.95, levels=None, soft=1.6):
    a = w.place(m["a"].astype(np.float32), x, y)
    v = w.place(m["rgb"].mean(-1) * (0.4 + 0.8 * m["lit"] if m["far"] is not None else 1), x, y)
    on = w.small(a) > 0.45
    v = w.small(v) / np.maximum(w.small(a), 0.1)
    cuts = np.quantile(v[on], np.linspace(0, 1, len(tones) + 1)[1:-1])
    w.ink[on] = np.array([near(S.can(c or "black")) for c in tones])[np.searchsorted(cuts, v)][on]
    w.hand[on] = False
    outline(w, on)


def paper(w, x, y, wide, high, col="cream", turn=0.0, torn=0.35, sd=0):
    m = S.step(wide / 2 - np.abs(w.xx - x), -1, 1) * S.step(high / 2 - np.abs(w.yy - y), -1, 1) * (S.cloudy(w.w, w.h, 90, w.sd + sd + 55) < 1 - torn)
    w.put(m, col)
    return m


TAG = L.tag


def run(fn):
    """A piece: (the picture in the wall's cells, the writing in cells half as
    wide), ink numbers with NONE where nothing was sprayed. The second is twice
    as wide and high as the first."""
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
        Cells.org, Cells.cell, Cells.fine = (0.0, 0.0), 14.0, False
        Cells.most = (9999, 9999)
        for _ in range(3):                    # the size that fills the cells there are
            w = fn()
            x0, y0, x1, y1 = w.box
            c = Cells.cell
            long = (x1 - x0) / (y1 - y0) > 2.1
            across, up = (WIDE2, HIGH2) if long else (WIDE, HIGH)
            room = ROOM2 if long else ROOM
            box = [w.org[0] + x0 * c, w.org[1] + y0 * c, w.org[0] + x1 * c, w.org[1] + y1 * c]
            Cells.cell = c = max((box[2] - box[0]) / across, (box[3] - box[1]) / up)
            # the room round it, in whole cells, as far as there is canvas
            org = [(box[i] + box[i + 2]) / 2 - room[i] * c / 2 for i in (0, 1)]
            off = [max(0, math.ceil(-q / c)) for q in org]
            Cells.org = tuple(q + o * c for q, o in zip(org, off))
        w = fn()
        Cells.cell, Cells.fine = c / 2, True
        Cells.most = ((room[0] - off[0]) * 2, (room[1] - off[1]) * 2)
        f = fn()
    finally:
        S.Wall = wall
        fn.__globals__["T"] = was
        for k, q in kept.items():
            setattr(L, k, q)

    def fit(a, k):
        out = np.full((room[1] * k, room[0] * k), NONE, np.uint8)
        a = a[: (room[1] - off[1]) * k, : (room[0] - off[0]) * k]
        out[off[1] * k : off[1] * k + a.shape[0], off[0] * k : off[0] * k + a.shape[1]] = a
        return out

    return fit(w.ink, 1), fit(np.where(f.hand, f.ink, NONE), 2)


def picture(ink, back=(40, 36, 48)):
    pic, hand = (np.asarray(a) for a in ink)
    a = np.where(hand == NONE, np.kron(pic, np.ones((2, 2), np.uint8)), hand)
    rgb = np.concatenate([(TABLE * 255).astype(np.uint8), np.zeros((NONE + 1 - len(TABLE), 3), np.uint8)])
    rgb[NONE] = back
    return Image.fromarray(rgb[a])


def _one(job):
    return job[0], run(job[1])


def main():
    """python3 tools/blocks.py [PIECE ...]: godot/assets/graffiti.json, every
    piece as two layers of rows of letters, A for the first ink, a dot for none."""
    import json
    from multiprocessing import Pool

    import graffiti as G

    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot")
    path = os.path.join(root, "assets", "graffiti.json")
    if "const BOOK := %d " % V.BOOK_NO["spray"] not in open(os.path.join(root, "src", "art", "wall_paint.gd")).read():
        sys.exit("wall_paint.gd BOOK should be %d, voxlib.py's number of the book spray" % V.BOOK_NO["spray"])
    jobs = [("%s_%d" % (who, i), fn) for who, fns in G.PIECES.items() for i, fn in enumerate(fns) if len(sys.argv) < 2 or fn.__name__ in sys.argv[1:]]
    old = json.load(open(path)) if len(sys.argv) > 1 and os.path.exists(path) else {}
    with Pool(4) as p:
        for name, ink in p.imap(_one, jobs, 1):
            old[name] = [["".join("." if n == NONE else chr(65 + n) for n in row) for row in layer] for layer in ink]
    with open(path, "w") as f:
        json.dump(old, f, indent=0, sort_keys=True)
        f.write("\n")


if __name__ == "__main__":
    main()
