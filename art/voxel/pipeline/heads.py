"""Galaxy at Large: the grid and helpers heads are drawn with. A quarter of a
body cell to a voxel (manifest "fine": 0.25), x forward, y left, z up; long
hair and hats reach past the body's grid.

faces.py draws every human head with these, folk.py puts whole crowd heads
together, and oruun_people.py builds the Oruun's on skull().

Every layer of a face carries the head (and long hair the trunk) as an
invisible stand-in, MASK, so layers stack in one order from any side. crop()
cuts a model down to what it fills; its "base" is the height of the lowest
slice.
"""
import functools
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import figure as F  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M
MASK = 239                       # kept in step with voxel.gdshader MASK
SX, SY, SZ = F.SX * 2, F.SY * 2, F.SZ * 2
_x = np.arange(SX) + 0.5 - SX / 2.0
_y = np.arange(SY) + 0.5 - SY / 2.0
_z = np.arange(SZ) + 0.5
X, Y, Z = np.meshgrid(_x, _y, _z, indexing="ij")
AY = np.abs(Y)

# colour: (iris, its lower, brighter half); "odd" has one of each
EYES = {
    "brown": ("wood_warm2", "wood_warm"), "dark": ("umbra_black", "wood_warm2"), "hazel": ("wood_warm", "ochre"),
    "honey": ("wood_warm", "gold"), "green": ("atlas_green2", "atlas_green"), "moss": ("olive2", "leaf2"),
    "teal": ("teal2", "teal"), "blue": ("blue2", "blue"), "ice": ("blue", "rock_ice"), "grey": ("steel2", "steel"),
    "violet": ("umbra_violet", "umbra_seam"), "crimson": ("war_red2", "red"), "odd": ("blue2", "blue", "wood_warm", "gold"),
    "amber": ("wood_warm2", "opt_yellow"), "cyan": ("teal2", "cyan_dim"), "red": ("red_dark", "red_glow_dim"),
    "neon": ("atlas_green2", "green_glow_dim"),
}

# ------------------------------------------------------------- the skull


def model():
    m = V.Model(SX, SY, SZ)
    m.extra["facing"] = "+x"
    m.extra["fine"] = 0.25
    m.extra["true_shade"] = True
    return m


def put(m, sel, mat, only=None):
    """Fill cells. only: just where this material (or any, True) already is."""
    if only is True:
        sel = sel & (m.g != 0)
    elif only is not None:
        sel = sel & (m.g == M[only])
    m.g[sel] = 0 if mat in (0, None) else (M[mat] if isinstance(mat, str) else mat)


def box(x0, x1, y0, y1, z0, z1):
    return (X > x0) & (X < x1) & (Y > y0) & (Y < y1) & (Z > z0) & (Z < z1)


def both(x0, x1, y0, y1, z0, z1):
    """A box and its mirror (y measured outward from the nose)."""
    return (X > x0) & (X < x1) & (AY > y0) & (AY < y1) & (Z > z0) & (Z < z1)


def ball(c, r):
    r = (r, r, r) if np.isscalar(r) else r
    return ((X - c[0]) / r[0]) ** 2 + ((Y - c[1]) / r[1]) ** 2 + ((Z - c[2]) / r[2]) ** 2 <= 1.0


def rod(pts, r, r1=None):
    """Cells within r of a line through points (tapering to r1)."""
    r1 = r if r1 is None else r1
    s = np.zeros(X.shape, bool)
    n = len(pts) - 1
    for i in range(n):
        a, b = np.array(pts[i], float), np.array(pts[i + 1], float)
        d = b - a
        t = np.clip(((X - a[0]) * d[0] + (Y - a[1]) * d[1] + (Z - a[2]) * d[2]) / max(d @ d, 1e-6), 0, 1)
        q = (X - a[0] - d[0] * t) ** 2 + (Y - a[1] - d[1] * t) ** 2 + (Z - a[2] - d[2] * t) ** 2
        rr = r + (r1 - r) * (i + t) / n
        s |= q <= rr * rr
    return s


# height: half width of the jaw below the cheekbones, by head shape
JAW = {
    "round": ((55, 57, 59, 61, 63), (4.0, 5.6, 6.9, 7.6, 8.0)),
    "square": ((55, 56.4, 57, 59, 63), (5.0, 6.8, 7.6, 8.0, 8.0)),
    "long": ((53, 54, 57, 60, 63), (3.2, 4.4, 5.6, 6.8, 8.0)),
    "slim": ((55, 56, 58, 60, 63), (2.4, 3.4, 4.8, 6.2, 8.0)),
    "broad": ((55, 56, 57, 59, 63), (5.6, 7.0, 8.0, 8.8, 8.4)),
    "rugged": ((54, 55, 57, 59, 63), (4.6, 6.0, 7.6, 8.0, 8.0)),
    "oval": ((54, 55.4, 58, 60, 63), (3.6, 5.0, 6.6, 7.4, 7.9)),
    "heart": ((55, 56, 58, 60.5, 63), (2.0, 3.2, 5.2, 7.2, 8.4)),
    "diamond": ((54, 55, 57.5, 60, 63), (2.6, 3.6, 5.2, 7.0, 8.6)),
    "chiselled": ((54, 55, 56.5, 58, 63), (4.8, 6.4, 7.6, 8.0, 7.9)),
    "heavy": ((54, 55, 57, 59, 63), (6.2, 7.6, 8.9, 9.2, 8.6)),
    "gaunt": ((54, 55, 57, 60, 63), (3.4, 4.6, 5.6, 6.2, 8.0)),
}
FOOT = {"round": 56, "square": 56, "long": 54, "slim": 55, "broad": 56, "rugged": 55, "oval": 54, "heart": 55, "diamond": 54, "chiselled": 54,
        "heavy": 54, "gaunt": 54}


@functools.lru_cache(maxsize=None)
def skull(g=0.0, jaw="round", power=3.6):
    """The head's volume, grown by g all round."""
    zs, ws = JAW[jaw]
    top = 76.0
    hw = np.interp(Z, zs + (71.0, 73.0, 74.5, top), ws + (8.0, 7.6, 6.9, 5.6))
    front = np.interp(Z, (FOOT[jaw], 58, 62, 72, 74, top), (7.0, 7.9, 8.0, 8.0, 7.4, 5.8))
    back = np.interp(Z, (55, 58, 62, 66, 72, 74, top), (3.0, 5.0, 7.0, 8.0, 8.0, 7.4, 5.8))
    if g:                         # above the crown the shell keeps closing in
        over = np.clip((Z - top) / max(g, 0.5), 0, 1)
        k = np.sqrt(np.clip(1 - over ** 2, 0, 1)) * 0.75 + 0.25
        hw, front, back = (hw + g) * k, (front + g) * k, (back + g) * k
    hx = np.where(X > 0, front, back)
    s = (np.abs(X) / hx) ** power + (AY / hw) ** power < 1.0
    return s & (Z > FOOT[jaw] - g) & (Z < top + g)


@functools.lru_cache(maxsize=None)
def trunk():
    t = F.figure("idle").torso(13, 26.9)
    return t.repeat(2, 0).repeat(2, 1).repeat(2, 2)


def crop(m, body=False):
    """Cut the grid down to what is drawn, keeping the pivot in the middle."""
    solid = (m.g != 0) & (m.g != MASK)
    ii, jj, kk = np.nonzero(solid)
    hx = int(np.ceil(np.abs(_x[[ii.min(), ii.max()]]).max())) + 1
    hy = int(np.ceil(np.abs(_y[[jj.min(), jj.max()]]).max())) + 1
    if body:                      # enough of the chest to hide what hangs behind
        hx, hy = max(hx, 9), max(hy, 13)
    hx, hy = min(hx, SX // 2), min(hy, SY // 2)
    # the stand-in in front of or over a layer still has to hide it
    z0, z1 = int(kk.min()), min(SZ, int(max(kk.max() + 1, 78 if (m.g == MASK).any() else 0)))
    if (m.g == MASK).any():
        hx, hy = max(hx, 11), max(hy, 10)
    cx, cy = SX // 2, SY // 2
    out = V.Model(hx * 2, hy * 2, z1 - z0)
    out.g = m.g[cx - hx:cx + hx, cy - hy:cy + hy, z0:z1].copy()
    out.extra = dict(m.extra, base=z0)
    out.book = m.book
    return out


def crown(g, z0, power=2.6, top=None):
    s = skull(g, "round", power) & (Z > z0)
    return s if top is None else s & (Z < top)
