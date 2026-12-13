"""Kit for the fighter pack (brand_fighters.py): small shared helpers on
top of the WarTech, Corvane / Umbra and Helix kits.

Coordinates follow kit_hulls: centred voxel coords, x forward, y port,
z up; `blk` / `rect` take cell edges, z0..z1 are layers [z0, z1).
"""
import numpy as np

import voxlib as V
import kit_ships as K
import kit_hulls as H


def sympoly(pts):
    """+y half outline (x, y >= 0) from nose to tail -> full mirrored polygon."""
    return list(pts) + [(px, -py) for (px, py) in reversed(pts)]


def lead_edge(m, mask, p0, p1, s, width, mat):
    """Paint a band `width` deep behind the leading edge p0 -> p1 (+y
    coords, mirrored by s) of a wing mask. Returns (band mask, edge x)."""
    x, y = m.xy()
    ay = y * s
    (x0, y0), (x1, y1) = p0, p1
    xe = x0 + (ay - y0) * (x1 - x0) / (y1 - y0)
    band = mask & (x > xe - width)
    if width > 0:
        m.paint_top(band, mat)
    return band, xe


def trail_edge(m, mask, p0, p1, s, width, mat):
    """Band `width` deep in front of a trailing edge p0 -> p1 (+y coords)."""
    x, y = m.xy()
    ay = y * s
    (x0, y0), (x1, y1) = p0, p1
    xe = x0 + (ay - y0) * (x1 - x0) / (y1 - y0)
    band = mask & (x < xe + width)
    m.paint_top(band, mat)
    return band


def paint_bottom(m, mask2d, mat):
    """Repaint the lowest voxel of each masked column (belly markings)."""
    occ = m.g != 0
    has = occ.any(axis=2)
    low = np.argmax(occ, axis=2)
    for (i, j) in zip(*np.nonzero(mask2d & has)):
        m.g[i, j, low[i, j]] = V.M[mat]


def missile(m, x0, x1, y, z, body="steel2", tip="war_red", fin="dark", band="white2"):
    """One-voxel-wide missile along +x at layer z on a short pylon."""
    for xx in np.arange(x0 + 0.5, x1, 1.0):
        K.v(m, xx, y, z, body)
    K.v(m, x1 - 0.5, y, z, tip)
    K.v(m, x1 - 1.5, y, z, band)
    K.v(m, x0 + 0.5, y, z, fin)
    K.v(m, x0 + 0.5, y + 1, z, fin)
    K.v(m, x0 + 0.5, y - 1, z, fin)
    K.v(m, (x0 + x1) / 2.0, y, z - 1, "gunmetal2")


def chevron_paint(m, mask, xt, yc=0.0, period=4, width=1.5, mat="war_red"):
    """Forward-pointing chevrons painted on a top mask."""
    x, y = m.xy()
    i = np.floor(xt - x + np.abs(y - yc))
    m.paint_top(mask & (np.mod(i, period) < width), mat)


def dashed(m, mask, axis="x", period=3, mat="gunmetal2"):
    m.paint_top(mask & H.grid_mod(m, axis, period), mat)


def top_of(m, mats):
    """2D mask of columns whose top voxel is one of mats."""
    h = m.heights()
    ii, jj = np.nonzero(h)
    out = np.zeros(h.shape, bool)
    out[ii, jj] = np.isin(m.g[ii, jj, h[ii, jj] - 1], [V.M[q] for q in mats])
    return out


def check(m, man):
    a = {k: len(v) for k, v in man["anchors"].items()}
    errs = []
    if m.sx * (m.sz + 1) > 16384:
        errs.append("texture too wide")
    if m.sz > 44:
        errs.append("too tall")
    for k in ("muzzle", "engine", "lights", "tractor", "seat", "door"):
        if not a.get(k):
            errs.append("missing " + k)
    if a.get("cargo") != 6:
        errs.append("cargo != 6")
    if a.get("lights") != 3:
        errs.append("lights != 3")
    return errs
