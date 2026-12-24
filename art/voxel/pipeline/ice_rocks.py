"""The game's own asteroids (asteroids.py) cast in ice: the same shapes, with
their plates, pits and loose stones but no ore, for the rings of the gas giant
where the Ring eel lives. Angus: "more like our current asteroids".

    cast(grid, middle, radius, rng, [plain, dark, hollow, edge])
"""
import os
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numba as nb  # noqa: E402
import numpy as np  # noqa: E402
from scipy.ndimage import distance_transform_edt, gaussian_filter  # noqa: E402

KINDS = (0, 3, 4, 5, 7, 8)     # the worn ones: none of the split, angular kinds
_lumps = []


def lumps():
    """[(how solid 0..1, tone 0..3, radius in voxels), ...], kept between runs."""
    if _lumps:
        return _lumps
    import asteroids
    import kit_rocks
    src = b"".join(open(m.__file__, "rb").read() for m in (asteroids, kit_rocks))
    import hashlib
    path = os.path.join(tempfile.gettempdir(), "ice_rocks_%s.npz" % hashlib.sha1(src).hexdigest()[:10])
    if not os.path.exists(path):
        out = {}
        for k in KINDS:
            vol, _ = asteroids.build(k, bare=True)
            vol = np.pad(vol, 3)
            tone = np.zeros(vol.shape, np.uint8)
            for i, names in enumerate((("rock1", "rock_ice"), ("rock2", "rock_metal"), ("rock3",), ("rock4",))):
                for q in names:
                    tone[vol == asteroids.M[q]] = i
            near = distance_transform_edt(vol == 0, return_distances=False, return_indices=True)
            out["f%d" % k] = (gaussian_filter((vol != 0).astype(np.float32), 0.8) * 255).astype(np.uint8)
            out["t%d" % k] = tone[near[0], near[1], near[2]]
        np.savez_compressed(path, **out)
    z = np.load(path)
    for k in KINDS:
        f = z["f%d" % k]
        cols = (f > 127).any(axis=2).sum()
        _lumps.append((f, z["t%d" % k], float(np.sqrt(cols / np.pi))))
    return _lumps


def _cast(G, F, T, c, A, k, reach, m, seed):
    h = np.array(F.shape) / 2.0
    lo = np.floor(c - reach).astype(np.int64)
    hi = np.ceil(c + reach).astype(np.int64) + 1
    rough = min(0.16, 0.012 / max(k, 1e-6) - 0.012) if k < 1.0 else 0.0
    for x in nb.prange(max(lo[0], 0), min(hi[0], G.shape[0])):
        for y in range(max(lo[1], 0), min(hi[1], G.shape[1])):
            for z in range(max(lo[2], 0), min(hi[2], G.shape[2])):
                if G[x, y, z]:
                    continue
                dx, dy, dz = (x + 0.5 - c[0]) * k, (y + 0.5 - c[1]) * k, (z + 0.5 - c[2]) * k
                u = A[0, 0] * dx + A[1, 0] * dy + A[2, 0] * dz + h[0] - 0.5
                v = A[0, 1] * dx + A[1, 1] * dy + A[2, 1] * dz + h[1] - 0.5
                w = A[0, 2] * dx + A[1, 2] * dy + A[2, 2] * dz + h[2] - 0.5
                i, j, l = int(np.floor(u)), int(np.floor(v)), int(np.floor(w))
                if i < 0 or j < 0 or l < 0 or i >= F.shape[0] - 1 or j >= F.shape[1] - 1 or l >= F.shape[2] - 1:
                    continue
                a, b, e = u - i, v - j, w - l
                s = 0.0
                for q in range(8):
                    s += (a if q & 1 else 1 - a) * (b if q & 2 else 1 - b) * (e if q & 4 else 1 - e) * F[i + (q & 1), j + ((q >> 1) & 1), l + ((q >> 2) & 1)]
                n = 0.0
                if rough > 0:                                        # a big one needs grain of its own
                    n = (_vn(x / 7.0, y / 7.0, z / 7.0, seed) - 0.5) * rough * 2
                if s / 255.0 + n < 0.5:
                    continue
                G[x, y, z] = m[T[int(round(u)), int(round(v)), int(round(w))]]


@nb.njit(cache=True)
def _h(i, j, k, s):
    n = (i * 374761393 + j * 668265263 + k * 2147483647 + s * 1274126177) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


@nb.njit(cache=True)
def _vn(x, y, z, s):
    i, j, k = int(np.floor(x)), int(np.floor(y)), int(np.floor(z))
    a, b, c = x - i, y - j, z - k
    a, b, c = a * a * (3 - 2 * a), b * b * (3 - 2 * b), c * c * (3 - 2 * c)
    o = 0.0
    for q in range(8):
        o += (a if q & 1 else 1 - a) * (b if q & 2 else 1 - b) * (c if q & 4 else 1 - c) * _h(i + (q & 1), j + ((q >> 1) & 1), k + ((q >> 2) & 1), s)
    return o


_cast_all = nb.njit(cache=True, parallel=True)(_cast)
_cast_one = nb.njit(_cast)          # (uncached: a cache would hand it the parallel one)


def cast(G, c, r, rg, mats, kind=None, turn=None):
    """turn: 3x3 axes, else any way round, more flat than on edge."""
    L = lumps()
    F, T, R = L[int(rg.integers(len(L))) if kind is None else kind % len(L)]
    if turn is None:
        a, b, g = rg.uniform(0, 6.283), rg.normal(0, 0.55), rg.normal(0, 0.55)
        ca, sa, cb, sb, cg, sg = np.cos(a), np.sin(a), np.cos(b), np.sin(b), np.cos(g), np.sin(g)
        turn = np.array([[ca, -sa, 0], [sa, ca, 0], [0, 0, 1.0]]) @ np.array([[cb, 0, sb], [0, 1, 0], [-sb, 0, cb]]) @ np.array([[1, 0, 0], [0, cg, -sg], [0, sg, cg]])
    (_cast_all if r > 30 else _cast_one)(G, F, T, np.asarray(c, float), np.asarray(turn, float), R / float(r), r * 1.35, np.array(mats, np.int64), int(rg.integers(1, 90)))
