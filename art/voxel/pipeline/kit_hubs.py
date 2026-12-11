"""Hub kit: helpers for the hub station variants and connector styles
(hubs.py). Same conventions as kit_station: centred voxel coords, integer
values are voxel edges, z1 of a fill is the resulting column height.
"""
import math
import random

import numpy as np

import kit_station as K
import kit_station2 as K2
import voxlib as V

M = V.M
TAU = math.tau
DOCK_R = 31.0          # vx_station docking ring radius (dock_lights anchors)


def polar(m, cx=0.0, cy=0.0):
    X, Y = K.xy(m)
    return X, Y, np.hypot(X - cx, Y - cy), np.arctan2(Y - cy, X - cx)


def seg_dist(m, p0, p1):
    """Distance of every column centre to the 2D segment p0-p1, and the
    position t (voxels) along it."""
    X, Y = K.xy(m)
    dx, dy = p1[0] - p0[0], p1[1] - p0[1]
    L = math.hypot(dx, dy) or 1e-6
    ux, uy = dx / L, dy / L
    t = (X - p0[0]) * ux + (Y - p0[1]) * uy
    tc = np.clip(t, 0, L)
    d = np.hypot(X - (p0[0] + ux * tc), Y - (p0[1] + uy * tc))
    return d, t, L


def seg_mask(m, p0, p1, w, caps=False):
    d, t, L = seg_dist(m, p0, p1)
    msk = d < w / 2.0
    if not caps:
        msk &= (t >= 0) & (t <= L)
    return msk


def bar(m, p0, p1, w, z0, z1, mat, caps=False):
    msk = seg_mask(m, p0, p1, w, caps)
    K2.extrude(m, msk, z0, z1, mat)
    return msk


def polar_pt(r, a):
    return (r * math.cos(a), r * math.sin(a))


def line_windows(m, p0, p1, w=1.0, pane=3, lit_every=3, frame="gunmetal2"):
    """Sunk window panes along a straight line (any direction) on the roof:
    window_dim panes between mullions, every lit_every-th pane bright."""
    d, t, L = seg_dist(m, p0, p1)
    band = (d < w / 2.0 + 0.01) & (t >= 0.5) & (t <= L - 0.5)
    k = np.floor(t / (pane + 1))
    f = t - k * (pane + 1)
    mull = band & (f >= pane)
    pane_m = band & ~mull
    lit = pane_m & (k % lit_every == 0) & (np.abs(f - pane / 2.0) < 0.75)
    m.paint_top(mull, frame)
    K.sink(m, pane_m & ~lit, "window_dim")
    K.sink(m, lit, "window")
    return ((p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2)


def top_z(m, x, y):
    i, j = K.idx(m, x, y)
    if not K.inside(m, i, j):
        return 0
    return int(m.heights()[i, j])


def lamp_on_top(m, x, y, mat, dz=0):
    z = top_z(m, x, y) + dz
    K.vox(m, x, y, z, mat)
    return (x, y)


def dock_lights(m, lamp="lamp_green", clamp=("orange", "orange2"), r=DOCK_R, halo=None, clamp_r=1.8):
    """12 dock lamps at k*TAU/12 from +x, radius r (the vx_station order),
    each on an orange clamp pad painted on whatever is under it."""
    pts = []
    for k in range(12):
        a = k * TAU / 12
        lx, ly = polar_pt(r, a)
        if clamp:
            cm = K.disc_mask(m, lx, ly, clamp_r) & (m.heights() > 0)
            m.paint_top(cm, clamp[0])
            m.paint_top(cm & ~K.disc_mask(m, lx, ly, clamp_r - 0.6), clamp[1])
        z = top_z(m, lx, ly)
        if halo:
            for (dx, dy) in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                K.top_paint(m, lx + dx, ly + dy, halo)
        K.vox(m, lx, ly, z, lamp)
        m.anchor("dock_lights", lx, ly)
        pts.append((lx, ly))
    return pts


def ring_band(m, r0, r1, cx=0.0, cy=0.0):
    return K.disc_mask(m, cx, cy, r0, r1)


def profile_ring(m, r0, r1, z0, h, mat, cx=0.0, cy=0.0, flat=0.35):
    """Rounded (half-pipe) ring: column height follows an ellipse across the
    ring's width, so the camera sees a soft torus rather than a slab."""
    X, Y, R, A = polar(m, cx, cy)
    rm, hw = (r0 + r1) / 2.0, (r1 - r0) / 2.0
    u = np.clip(np.abs(R - rm) / hw, 0, 1)
    hh = z0 + np.round(h * np.sqrt(np.clip(1 - u ** 2, 0, 1)) * (1 - flat) + h * flat).astype(int)
    msk = (R >= r0) & (R < r1)
    mm = M[mat]
    for (i, j) in zip(*np.nonzero(msk)):
        m.g[i, j, :hh[i, j]] = mm
    return msk


def capsule(m, p0, p1, r, zc, mat, z_floor=0):
    """Horizontal capsule (cylinder with round ends) between 2D points p0,p1
    with its axis at height zc; columns are filled down to z_floor."""
    d, t, L = seg_dist(m, p0, p1)
    X, Y, Z = m._grid()
    msk2 = d < r
    zz = Z[0, 0, :]
    hh = np.sqrt(np.clip(r * r - d ** 2, 0, None))
    top = zc + hh
    for (i, j) in zip(*np.nonzero(msk2)):
        z1 = int(round(top[i, j]))
        m.g[i, j, z_floor:z1] = M[mat]
    return msk2


def pod(m, cx, cy, r, z0, h, mat="white"):
    """Rounded module: short drum with a soft domed roof."""
    m.cylinder((cx, cy, z0), r, max(h * 0.45, 1), "z", mat)
    m.ellipsoid((cx, cy, z0 + h * 0.45), (r, r, h * 0.55), mat)
    return K.disc_mask(m, cx, cy, r)


def quilt(m, mask, a="white", b="white2", seam="rock_ice", cell=3, seed=1, ice=0.0, ice_mat="rock_ice",
          sink=False):
    """Insulated quilted panels: cells of two whites with painted (or sunk)
    seams, plus patchy frost."""
    X, Y = K.xy(m)
    ci, cj = np.floor(X / cell), np.floor(Y / cell)
    chk = (ci + cj) % 2 == 0
    m.paint_top(mask & chk, a)
    m.paint_top(mask & ~chk, b)
    lu, lv = np.floor(X) % cell, np.floor(Y) % cell
    if seam:
        sm = mask & ((lu == 0) | (lv == 0))
        K.sink(m, sm, seam) if sink else m.paint_top(sm, seam)
    if ice:
        rnd = np.random.RandomState(seed)
        n = rnd.rand(*mask.shape)
        m.paint_top(mask & (n < ice), ice_mat)


def foliage(m, mask, seed=3, mats=("teal2", "banner", "teal", "olive2"), lamps=0.01):
    """Garden canopy pattern: blobs of greens under glass, a few garden lamps."""
    X, Y = K.xy(m)
    rnd = random.Random(seed)
    base = np.zeros(mask.shape, int)
    for _ in range(140):
        cx, cy = rnd.uniform(-30, 30), rnd.uniform(-30, 30)
        rr = rnd.uniform(1.2, 3.2)
        base[np.hypot(X - cx, Y - cy) < rr] = rnd.randrange(len(mats))
    for k, mat in enumerate(mats):
        m.paint_top(mask & (base == k), mat)
    nr = np.random.RandomState(seed)
    pick = mask & (nr.rand(*mask.shape) < lamps)
    m.paint_top(pick, "lamp_green")
    return list(zip(X[pick].tolist(), Y[pick].tolist()))


def turret(m, x, y, z, a, r=2.6, body="gunmetal", dome="white2", barrel="steel", blen=5.0, twin=True):
    """Gun turret seen from above: round armoured base, a low cupola, twin
    barrels pointing at angle a (radians)."""
    m.cylinder((x, y, z), r, 2, "z", body)
    m.ellipsoid((x, y, z + 2), (r - 0.4, r - 0.4, 1.8), dome)
    m.paint_top(K.disc_mask(m, x, y, r - 0.6, r + 0.1), body)
    ux, uy = math.cos(a), math.sin(a)
    nx, ny = -uy, ux
    for s in ((-0.75, 0.75) if twin else (0.0,)):
        p0 = (x + nx * s, y + ny * s)
        p1 = (x + nx * s + ux * (r + blen), y + ny * s + uy * (r + blen))
        bar(m, p0, p1, 1.0, z + 2, z + 3, barrel)
        K.vox(m, p1[0] - ux * 0.5, p1[1] - uy * 0.5, z + 2, "gunmetal2")
    K.vox(m, x - ux * 1.0, y - uy * 1.0, z + 4, "orange")
    return (x, y)


def crenellate(m, mask, h=1, period=3, mat="gunmetal"):
    """Merlons on a wall-top band: every other `period` cells raised."""
    X, Y = K.xy(m)
    s = (np.floor(X) + np.floor(Y)) % (2 * period) < period
    for _ in range(h):
        K.top_layer(m, mask & s, mat, 0)


def stripe_band(m, mask, a="hazard", b="hazard_k", period=4):
    K.hazard(m, mask, period)
