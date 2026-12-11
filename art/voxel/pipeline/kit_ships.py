"""Ship and drone kit: small detailing helpers on top of voxlib.Model.

All coordinates are centred voxel coordinates as in voxlib (x forward, y left
/ port, z up from 0). `v(m, x, y, z, mat)` addresses the single voxel whose
centre is nearest to (x, y, z + 0.5); helpers that take spans are inclusive.
"""
import math

import numpy as np

import voxlib as V


def ij(m, x, y):
    """Centred coords -> grid indices (clamped)."""
    i = int(math.floor(x + m.cx))
    j = int(math.floor(y + m.cy))
    return min(max(i, 0), m.sx - 1), min(max(j, 0), m.sy - 1)


def v(m, x, y, z, mat):
    """Set one voxel (centred x, y; integer z layer)."""
    i, j = ij(m, x, y)
    if 0 <= z < m.sz:
        m.g[i, j, int(z)] = V.M[mat] if isinstance(mat, str) else mat


def top(m, x, y):
    i, j = ij(m, x, y)
    return int(m.heights()[i, j])


def stack(m, x, y, mat, n=1):
    """Add n voxels on top of the column at (x, y)."""
    h = top(m, x, y)
    for k in range(n):
        v(m, x, y, h + k, mat)


def paint(m, x, y, mat):
    """Repaint the top voxel of a column."""
    i, j = ij(m, x, y)
    h = m.heights()[i, j]
    if h:
        m.g[i, j, h - 1] = V.M[mat]


def rect_mask(m, x0, y0, x1, y1):
    x, y = m.xy()
    return (x >= x0) & (x <= x1) & (y >= y0) & (y <= y1)


def hazard(m, x0, y0, x1, y1, period=2, diag=1):
    """Diagonal yellow/black hazard stripes painted on top of a rectangle."""
    x, y = m.xy()
    msk = rect_mask(m, x0, y0, x1, y1)
    i = np.floor(x + m.cx) + diag * np.floor(y + m.cy)
    yel = (np.mod(i, period * 2) < period)
    m.paint_top(msk & yel, "hazard")
    m.paint_top(msk & ~yel, "hazard_k")


def stripes(m, x0, y0, x1, y1, a, b, axis="x", period=1):
    """Alternating stripes of materials a/b across a rectangle (radiators, vents)."""
    x, y = m.xy()
    msk = rect_mask(m, x0, y0, x1, y1)
    c = np.floor((x if axis == "x" else y) + (m.cx if axis == "x" else m.cy))
    alt = np.mod(c, period * 2) < period
    m.paint_top(msk & alt, a)
    m.paint_top(msk & ~alt, b)


def line(m, pts, z, mat, thick=0):
    """Polyline of voxels at layer z (pipes, cables). pts: centred (x, y)."""
    for (x0, y0), (x1, y1) in zip(pts[:-1], pts[1:]):
        n = int(max(abs(x1 - x0), abs(y1 - y0)) * 2) + 1
        for t in np.linspace(0, 1, n):
            x = x0 + (x1 - x0) * t
            y = y0 + (y1 - y0) * t
            v(m, x, y, z, mat)
            if thick:
                v(m, x, y, z - 1, mat)


def engine_pod(m, x0, x1, y, zc, r, body="white", collar="gunmetal", rim="engine_rim",
               lip="gunmetal2", band="steel"):
    """Cylindrical engine pod along x from x0 (nozzle end) to x1. Layered from
    above: body, banded collar, flared bell, a dark lip ring and a recessed
    exhaust mouth with a 2-voxel hot `engine` core in an `engine_dim` halo."""
    m.cylinder((x0 + 3, y, zc), r, x1 - x0 - 3, "x", body)
    m.cylinder((x0 + 3, y, zc), r + 0.6, 2.0, "x", collar)          # collar ring
    m.cylinder((x0 + 6.2, y, zc), r + 0.25, 0.8, "x", band)          # thin band
    m.cylinder((x0 + 0.8, y, zc), r - 0.2, 2.2, "x", rim, r2=r - 1.2)  # flared bell
    m.cylinder((x0, y, zc), r + 0.1, 0.9, "x", lip)                  # bell lip
    # recessed mouth: drop the top of the two rear columns inside the lip
    x, yy = m.xy()
    mouth = (x < x0 + 2.0) & (np.abs(yy - y) < r - 1.6)
    cut_above(m, mouth, int(zc + r - 2))
    hot = mouth & (x < x0 + 1.0) & (np.abs(yy - y) < 1.0)
    halo = mouth & ~hot & (np.abs(yy - y) < 2.0)
    m.paint_top(halo, "engine_dim")
    m.paint_top(hot, "engine")


def cut_above(m, mask2d, h):
    """Remove voxels at layers >= h in the masked columns."""
    mask2d = np.broadcast_to(mask2d, (m.sx, m.sy))
    m.g[mask2d[:, :, None] & (np.arange(m.sz) >= h)[None, None, :]] = 0


def raise_top(m, mask2d, mat, n=1):
    """Add n voxels on top of every masked column (plates, ribs, frames)."""
    h = m.heights()
    for (i, j) in zip(*np.nonzero(mask2d & (h > 0))):
        for k in range(n):
            if h[i, j] + k < m.sz:
                m.g[i, j, h[i, j] + k] = V.M[mat]


def rivets(m, x0, y0, x1, y1, mat="steel2", step=2, inset=0):
    """Rivet dots every `step` cells along the rim of a rectangle."""
    x, y = m.xy()
    r = rect_mask(m, x0 + inset, y0 + inset, x1 - inset, y1 - inset)
    rim = r & ~(np.roll(r, 1, 0) & np.roll(r, -1, 0) & np.roll(r, 1, 1) & np.roll(r, -1, 1))
    i = np.floor(x + m.cx) + np.floor(y + m.cy)
    m.paint_top(rim & (np.mod(i, step) == 0), mat)


def seam_x(m, xs, mask2d, mat="white2"):
    """Panel seams across the hull (constant x) inside a mask."""
    x, _ = m.xy()
    for xv in xs:
        m.paint_top(mask2d & (np.abs(x - xv) < 0.5), mat)


def seam_y(m, ys, mask2d, mat="white2"):
    _, y = m.xy()
    for yv in ys:
        m.paint_top(mask2d & (np.abs(y - yv) < 0.5), mat)


def vent(m, x0, y0, x1, y1, slat="gunmetal2", gap="dark", axis="x"):
    """Louvred vent: alternate rows sink by one voxel (real relief)."""
    x, y = m.xy()
    msk = rect_mask(m, x0, y0, x1, y1)
    c = np.floor((x + m.cx) if axis == "x" else (y + m.cy))
    low = msk & (np.mod(c, 2) == 0)
    h = m.heights()
    for (i, j) in zip(*np.nonzero(low & (h > 1))):
        m.g[i, j, h[i, j] - 1] = 0
    m.paint_top(low, gap)
    m.paint_top(msk & ~low, slat)


def chevrons(m, x0, y0, x1, y1, yc=0.0, period=2, a="hazard", b="hazard_k", point=1):
    """Hazard chevrons pointing along +x (point=1) or -x, folded about y = yc."""
    x, y = m.xy()
    msk = rect_mask(m, x0, y0, x1, y1)
    i = point * np.floor(x + m.cx) + np.floor(np.abs(y - yc))
    yel = np.mod(i, period * 2) < period
    m.paint_top(msk & yel, a)
    m.paint_top(msk & ~yel, b)


def glow(m, x, y, core, dim, r=1):
    """Hot single-voxel core on top of (x, y) with a dim halo on its
    4-neighbours (keeps emissive areas small and saturated)."""
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        for k in range(1, r + 1):
            paint(m, x + dx * k, y + dy * k, dim)
    paint(m, x, y, core)


def dish(m, x, y, z, r=1.5, mat="white2", core="dark", mast="steel"):
    """Sensor dish on a short mast, facing up."""
    v(m, x, y, z, mast)
    m.cylinder((x, y, z + 1), r, 0.9, "z", mat)
    v(m, x, y, z + 1, core)
    v(m, x, y, z + 2, "steel")


def greebles(m, mask2d, mats, density=0.35, seed=1, maxh=1):
    """Scatter 1-voxel bumps on top of the masked area (machinery noise)."""
    rng = np.random.default_rng(seed)
    h = m.heights()
    for (i, j) in zip(*np.nonzero(mask2d & (h > 0))):
        if rng.random() < density:
            mat = mats[rng.integers(len(mats))]
            for k in range(int(rng.integers(1, maxh + 1))):
                if h[i, j] + k < m.sz:
                    m.g[i, j, h[i, j] + k] = V.M[mat]


def outline_top(m, mask2d, mat):
    """Paint the rim of a masked area's top (panel seams)."""
    e = mask2d & ~(np.roll(mask2d, 1, 0) & np.roll(mask2d, -1, 0) & np.roll(mask2d, 1, 1) & np.roll(mask2d, -1, 1))
    m.paint_top(e, mat)
