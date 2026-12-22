"""Helpers for small coarse-voxel dressing: crates, drums, lumpy blobs and
leafy masses, shared by city.py and depth.py. The clutter models themselves
(vx_int_clut_*) are built in fine voxels by props.py.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_int as KI  # noqa: E402
import kit_lm as KL  # noqa: E402
import kit_rough as KR  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M
line3 = KL.line3


# ================================================================ helpers


def _tone_name(name, dark):
    t = KR.TONE.get(name)
    return name if t is None else (t[0] if dark else t[1])


def crate(m, x0, y0, z0, x1, y1, z1, body, edge, rnd, strap=None, slats=False):
    """A crate with edge trim, an inset lid and, sometimes, a strap; a
    random corner knocked off."""
    m.box(x0, y0, z0, x1, y1, z1, body)
    X, Y = K.xy(m)
    ring = K.ring_of_rect(m, x0, y0, x1, y1)
    zi0, zi1 = int(round(z0)), int(round(z1))
    m.g[ring & (m.g[:, :, zi1] != 0), zi1] = M[edge]
    m.g[ring & (m.g[:, :, zi0] != 0), zi0] = M[edge]
    corner = ((np.abs(X - x0 - 0.5) < 0.6) | (np.abs(X - x1 + 0.5) < 0.6)) & \
             ((np.abs(Y - y0 - 0.5) < 0.6) | (np.abs(Y - y1 + 0.5) < 0.6))
    for z in range(zi0, zi1 + 1):
        m.g[corner & (m.g[:, :, z] != 0), z] = M[edge]
    if slats:
        for z in range(zi0 + 1, zi1):
            if (z - zi0) % 2 == 0:
                sel = ring & (m.g[:, :, z] != 0)
                m.g[sel, z] = KR._tone(M[body], dark=True)
    if strap:
        sx = rnd.uniform(x0 + 1.5, x1 - 1.5)
        sel = (np.abs(X - sx) < 0.6) & (Y >= y0) & (Y <= y1)
        for z in range(zi0, zi1 + 1):
            m.g[sel & (m.g[:, :, z] != 0), z] = M[strap]
    # knock a corner off
    cx = x0 + 0.5 if rnd.random() < 0.5 else x1 - 0.5
    cy = y0 + 0.5
    i, j = K.idx(m, cx, cy)
    if 0 <= i < m.sx and 0 <= j < m.sy:
        m.g[i, j, zi1] = 0
        if rnd.random() < 0.5 and zi1 - 1 > zi0:
            m.g[i, j, zi1 - 1] = 0


def drum(m, cx, cy, r, z0, h, body, band, rnd, lid=True, dent=0.2):
    """An upright drum: rings, a dented side, a lid with a bung."""
    m.cylinder((cx, cy, z0), r, h, "z", body)
    for bz in (z0 + 1, z0 + h // 2, z0 + h - 2):
        sel = K.disc_mask(m, cx, cy, r - 0.8, r + 0.5)
        if 0 <= bz < m.sz:
            m.g[sel & (m.g[:, :, bz] != 0), bz] = M[band]
    X, Y = K.xy(m)
    d = np.hypot(X - cx, Y - cy)
    ang = np.arctan2(Y - cy, X - cx)
    # dents: knock out rim voxels on the camera side
    for z in range(z0 + 1, z0 + h - 1):
        sel = (d > r - 1.0) & (d <= r + 0.5) & (np.sin(ang) < -0.2) & (np.random.RandomState(abs(z * 7 + int(cx * 13) + 100)).rand(m.sx, m.sy) < dent)
        m.g[sel & (m.g[:, :, z] != 0), z] = 0
    top = z0 + h
    if lid and top < m.sz:
        KI.disc_slab(m, cx, cy, r - 0.6, top - 1, top, _tone_name(band, False))
        K.vox(m, cx + r * 0.4, cy + r * 0.3, top, "steel")


def blob(m, c, r, mat, seed, carve=0.18):
    """A lumpy ellipsoid (sack, tarp fold) with carved dents."""
    before = m.g.copy()
    m.ellipsoid(c, r, mat)
    new = (m.g != before)
    noise = np.random.RandomState(seed).rand(*m.g.shape)
    x, y, z = m._grid()
    shell = new & (noise < carve) & (z > 1)
    m.g[shell] = 0


def finish(m, seed, chip=0.04, bump=0.03, dapple=0.25, south=0.25, light=0.4):
    return KR.roughen(m, seed=seed, chip=chip, bump=bump, dapple=dapple, south=south, light=light)


def foliage(m, blobs, seed, carve=0.2, zmin=0):
    """Leafy mass like the hall tree: ellipsoids, carved holes, dapple,
    sunlit tops (same recipe as interior.build_planter_big)."""
    before = m.g.copy()
    for (c, r) in blobs:
        m.ellipsoid(c, r, "banner", only_empty=True)
    leaf = (m.g != before) & (m.g == M["banner"])
    x, y, z = m._grid()
    noise = np.random.RandomState(seed).rand(*m.g.shape)
    m.g[leaf & (noise < carve) & (z > zmin)] = 0
    leaf &= m.g != 0
    m.g[leaf & (noise > 0.7)] = M["olive"]
    m.g[leaf & (noise < carve + 0.07) & (noise >= carve)] = M["olive2"]
    m.g[leaf & (noise > 0.94)] = M["atlas_green"]
    h = m.heights()
    rs = np.random.RandomState(seed + 5)
    for (i, j) in zip(*np.nonzero(h)):
        k = h[i, j] - 1
        if leaf[i, j, k] and rs.rand() < 0.4:
            m.g[i, j, k] = M["olive"]
    return leaf
