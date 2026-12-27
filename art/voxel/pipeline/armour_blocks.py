"""Animals in the same blocks as a person's armour, 0.75 world units.

The game draws many small animals smaller than they are modelled, which would
make their blocks smaller than yours. Set `S` to that size before drawing one:
the drawing stays in fine voxels (finer.py) and comes out in cells of 0.5 / S,
so that on screen every block is the same. Importing this replaces `V.Model`
for the script that does; with S = 1 it is the plain fine Model.
"""
import math

from finer import V

S = 1.0                           # how big the game draws the one being made


class Model(V.Model):
    """A fine Model with cells of 0.5 / S: draw as ever, in fine voxels."""

    def __init__(self, sx, sy, sz):
        super().__init__(*(math.ceil(round(q * S, 3)) for q in (sx, sy, sz)))
        self.extra["fine"] = 0.5 / S

    def _grid(self):
        return tuple(q / S for q in super()._grid())

    def bar(self, a, b, r, mat, r2=None, **kw):
        if S == 1.0:
            return super().bar(a, b, r, mat, r2=r2, **kw)
        r, r2 = (None if q is None else max(q, 0.38 / S) for q in (r, r2))      # never thinner than a cell
        return super().bar(a, b, r, mat, r2=r2, only_empty=False, **kw)

    def ellipsoid(self, c, r, mat, **kw):
        return super().ellipsoid(c, [max(q, 0.3 / S) for q in r] if S < 1.0 else r, mat, **kw)

    def dot(self, x, y, z, mat, r=0.5):
        if S == 1.0 or r >= 0.5 / S:
            return super().dot(x, y, z, mat, r)
        at = [math.floor(q * 2 * S + 1e-6) + (n // 2 if i < 2 else 0) for i, (q, n) in enumerate(zip((x, y, z), self.g.shape))]
        if all(0 <= q < n for q, n in zip(at, self.g.shape)):
            self.g[tuple(at)] = V.M[mat]
        return self


V.Model = Model


def whole(do, m, *a):
    """do(m), for something that works in cells and not in voxels."""
    global S
    keep, S = S, 1.0
    out = do(m, *a)
    S = keep
    out.extra["fine"] = 0.5 / S
    return out
