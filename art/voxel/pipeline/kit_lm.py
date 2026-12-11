"""Landmark / decor kit: helpers for the settlement landmarks and decor props
(landmarks.py). Builds on kit_station / kit_station2 / kit_bld: same centred
voxel coordinates (integer values are voxel edges, box z1 = column height).
Adds lit side walls (the 40-degree camera reads the side faces from the
volume slices), 3D lines, glass domes with crops, tilted dishes and a light
tracker that writes the "lights" and "beacon" anchors.
"""
import math
import random

import numpy as np

import kit_station as K
import kit_station2 as K2
import voxlib as V

M = V.M
EMISSIVE = {i for i, (_n, _c, e, _m) in enumerate(V.MATERIALS) if e > 0}


# ------------------------------------------------------------ lights


class Lights:
    """Collects lamp voxels; finish() anchors those still glowing as 'lights'
    and the highest one as 'beacon'."""

    def __init__(self):
        self.pts = []

    def add(self, m, x, y, z, mat="lamp_amber"):
        K.vox(m, x, y, int(z), mat)
        self.pts.append((x, y, int(z)))
        return (x, y)

    def top(self, m, x, y, mat="lamp_amber", dz=0):
        """Lamp on top of the column at (x, y)."""
        i, j = K.idx(m, x, y)
        if not K.inside(m, i, j):
            return None
        return self.add(m, x, y, int(m.heights()[i, j]) + dz, mat)

    def finish(self, m, beacon=True):
        live = []
        for (x, y, z) in self.pts:
            i, j = K.idx(m, x, y)
            if K.inside(m, i, j, z) and int(m.g[i, j, z]) in EMISSIVE and (x, y, z) not in live:
                live.append((x, y, z))
        for (x, y, z) in live:
            m.anchor("lights", x, y)
        if beacon and live:
            x, y, z = max(live, key=lambda p: (p[2], -abs(p[0]) - abs(p[1])))
            m.anchor("beacon", x, y)
            m.extra["beacon_z"] = z
        return live


# ------------------------------------------------------------ geometry


def top(m, x, y):
    i, j = K.idx(m, x, y)
    return int(m.heights()[i, j]) if K.inside(m, i, j) else 0


def line3(m, p0, p1, mat, r=0.0, only_empty=False):
    """3D line of voxels from p0 to p1 (centred x, y, z layer coords), radius r."""
    L = math.dist(p0, p1)
    n = max(int(L * 2.5), 1)
    mm = M[mat] if isinstance(mat, str) else mat
    offs = [(0, 0, 0)]
    if r > 0.5:
        ri = int(math.ceil(r))
        offs = [(a, b, c) for a in range(-ri, ri + 1) for b in range(-ri, ri + 1) for c in range(-ri, ri + 1)
                if a * a + b * b + c * c <= r * r + 0.01]
    for s in range(n + 1):
        t = s / n
        x = p0[0] + (p1[0] - p0[0]) * t
        y = p0[1] + (p1[1] - p0[1]) * t
        z = p0[2] + (p1[2] - p0[2]) * t
        for (a, b, c) in offs:
            i, j = K.idx(m, x + a, y + b)
            k = int(math.floor(z + c))
            if K.inside(m, i, j, k) and (not only_empty or m.g[i, j, k] == 0):
                m.g[i, j, k] = mm


def rot_rect(cx, cy, L0, L1, W, ang):
    """Rectangle points from L0..L1 along direction ang, W wide, about (cx, cy)."""
    ux, uy = math.cos(ang), math.sin(ang)
    nx, ny = -uy, ux
    h = W / 2.0
    return [(cx + ux * a + nx * b, cy + uy * a + ny * b) for (a, b) in ((L0, -h), (L1, -h), (L1, h), (L0, h))]


def shell_windows(m, mask2d, z0, z1, key, every=3, lit_every=3, dim="window_dim", lit="window", frame=None,
                  row_every=0):
    """Windows on the outer side faces: on the columns of mask2d (the outer
    one-voxel shell of a block or drum) repaint layers z0..z1-1 where solid.
    key (2D array) runs along the wall; panes where floor(key) % every !=
    every - 1, every lit_every-th pane bright. row_every > 0 leaves a frame
    layer every row_every layers."""
    k = np.floor(key).astype(int)
    pane = mask2d & (k % every != every - 1)
    litm = pane & ((k // every) % lit_every == 0)
    fr = mask2d & ~pane
    for z in range(int(z0), int(z1)):
        solid = m.g[:, :, z] != 0
        if row_every and (z - z0) % row_every == row_every - 1:
            continue
        m.g[pane & ~litm & solid, z] = M[dim]
        m.g[litm & solid, z] = M[lit]
        if frame:
            m.g[fr & solid, z] = M[frame]


def rect_windows(m, x0, y0, x1, y1, z0, z1, **kw):
    X, Y = K.xy(m)
    ring = K.ring_of_rect(m, x0, y0, x1, y1)
    corner = ((np.abs(X - x0 - 0.5) < 0.6) | (np.abs(X - x1 + 0.5) < 0.6)) & \
             ((np.abs(Y - y0 - 0.5) < 0.6) | (np.abs(Y - y1 + 0.5) < 0.6))
    shell_windows(m, ring & ~corner, z0, z1, np.floor(X) + np.floor(Y), **kw)


def drum_windows(m, cx, cy, r, z0, z1, n=24, **kw):
    X, Y = K.xy(m)
    shell = K.disc_mask(m, cx, cy, r) & ~K.disc_mask(m, cx, cy, r - 1.25)
    key = (np.arctan2(Y - cy, X - cx) + math.pi) / math.tau * n
    shell_windows(m, shell, z0, z1, key, **kw)


def side_band(m, mask2d, z0, z1, mat):
    """Paint layers z0..z1-1 of the outer shell of mask2d (accent band)."""
    shell = mask2d & ~K.erode(mask2d, 1)
    for z in range(int(z0), int(z1)):
        sel = shell & (m.g[:, :, z] != 0)
        m.g[sel, z] = M[mat]


def frost(m, mask2d, frac=0.45, seed=1, mat="rock_ice"):
    """Patchy frost on top voxels: value noise blobs."""
    X, Y = K.xy(m)
    rnd = random.Random(seed)
    v = np.zeros(X.shape)
    for _ in range(14):
        cx, cy = rnd.uniform(X.min(), X.max()), rnd.uniform(Y.min(), Y.max())
        r = rnd.uniform(4, 11)
        v += np.clip(1 - np.hypot(X - cx, Y - cy) / r, 0, 1)
    v += np.sin(X * 1.7 + Y * 0.6) * 0.15
    thr = np.quantile(v[mask2d], 1 - frac) if mask2d.any() else 0
    m.paint_top(mask2d & (v >= thr), mat)


# ------------------------------------------------------------ crops and domes


def crops(m, mask2d, z, seed=3, along="x", lit="green_glow_dim"):
    """Crop beds on layer z: rows of leafy banner/olive voxels (1-2 high) with
    deck paths every third row, a few lit leaves (grow light glints)."""
    X, Y = K.xy(m)
    rnd = np.random.RandomState(seed)
    a = np.floor(Y if along == "x" else X)
    path = mask2d & (a % 3 == 2)
    bed = mask2d & ~path
    m.g[path, z] = M["deck2"]
    hh = rnd.randint(1, 3, size=X.shape)
    for (i, j) in zip(*np.nonzero(bed)):
        m.g[i, j, z] = M["olive2"]
        for k in range(1, hh[i, j] + 1):
            if z + k < m.sz:
                m.g[i, j, z + k] = M["banner"] if (i + j + k) % 3 else M["olive"]
    glint = bed & (rnd.rand(*X.shape) < 0.2)
    for (i, j) in zip(*np.nonzero(glint)):
        zz = z + hh[i, j]
        if zz < m.sz:
            m.g[i, j, zz] = M[lit]


def glass_dome(m, cx, cy, r, z0, h, n_ribs=12, rings=4, open_above=0.42, seed=1, rib="white2",
               glass="glass", lights=None, crop=True):
    """Greenhouse dome: crop beds inside, a ribbed shell; panes below
    `open_above` (fraction of h) are glass, the upper panes are left open so
    the green crops and grow lamps read from above. Collar ring at the foot."""
    X, Y, Z = m._grid()
    Xb, Yb = K.xy(m)
    d2 = ((X - cx) / r) ** 2 + ((Y - cy) / r) ** 2 + ((Z - z0) / h) ** 2
    d2i = ((X - cx) / (r - 1.15)) ** 2 + ((Y - cy) / (r - 1.15)) ** 2 + ((Z - z0) / (h - 1.15)) ** 2
    shell = (d2 <= 1.0) & (d2i > 1.0) & (Z >= z0)
    ang = np.arctan2(Y - cy, X - cx)
    rib_m = np.abs(np.sin(n_ribs / 2 * ang)) * np.hypot(X - cx, Y - cy) < 0.62
    ring_m = np.abs((Z - z0) - round(h * open_above)) < 0.6
    ribs = shell & (rib_m | ring_m)
    pane = shell & ~ribs
    openp = pane & (Z - z0 > h * open_above)
    floor = K.disc_mask(m, cx, cy, r - 1.2)
    if crop:
        crops(m, floor & K.erode(floor, 1), int(z0), seed=seed)
    m.g[ribs] = M[rib]
    m.g[pane & ~openp] = M[glass]
    # grow-lit panes: the lower glass glows green in alternate sectors
    sect = np.floor((ang + math.pi) / math.tau * n_ribs) % 2 == 0
    m.g[pane & ~openp & sect] = M["green_glow_dim"]
    # top cap hub + vent
    cap = K.disc_mask(m, cx, cy, 1.6)
    for (i, j) in zip(*np.nonzero(cap)):
        m.g[i, j, int(z0 + h - 1):int(z0 + h + 1)] = M["white"]
    # collar
    col = K.disc_mask(m, cx, cy, r + 0.6) & ~K.disc_mask(m, cx, cy, r - 1.0)
    m.g[col, max(int(z0) - 1, 0):int(z0) + 1] = M["white"]
    m.g[col & (np.floor((np.arctan2(Yb - cy, Xb - cx) + math.pi) / math.tau * 16) % 2 == 0),
        int(z0)] = M["orange"]
    if lights is not None:
        # grow lamps hung over the beds (seen through the open crown)
        for k in range(3):
            a = k * math.tau / 3 + 0.4
            lights.add(m, cx + r * 0.33 * math.cos(a), cy + r * 0.33 * math.sin(a), int(z0 + h * 0.55),
                       "lamp_white")
        lights.top(m, cx, cy, "lamp_green")
    return K.disc_mask(m, cx, cy, r)


def vault_hall(m, x0, x1, cy, r, z0, ribs_every=4, open_above=0.55, seed=2, lights=None):
    """Barrel-vault greenhouse along x: half-cylinder shell with arched ribs,
    glass lower panes, open crown over crop rows, white end walls."""
    X, Y, Z = m._grid()
    Xb, Yb = K.xy(m)
    inx = (X >= x0) & (X <= x1)
    rr = np.hypot(Y - cy, Z - z0)
    shell = inx & (rr <= r) & (rr > r - 1.15) & (Z >= z0)
    ribs = shell & ((np.floor(X - x0) % ribs_every == 0) | (np.abs(Y - cy) < 0.6))
    pane = shell & ~ribs
    openp = pane & (Z - z0 > r * open_above)
    floor = K.rect_mask(m, x0 + 1, cy - r + 1.2, x1 - 1, cy + r - 1.2)
    crops(m, floor, int(z0), seed=seed, along="x")
    m.g[ribs] = M["white2"]
    m.g[pane & ~openp] = M["glass"]
    ends = (~inx) & ((np.abs(X - x0 + 0.5) < 1.1) | (np.abs(X - x1 - 0.5) < 1.1)) & (rr <= r) & (Z >= z0)
    m.g[ends] = M["white"]
    base = K.rect_mask(m, x0 - 1.5, cy - r - 0.5, x1 + 1.5, cy + r + 0.5) & ~floor
    m.g[base, max(int(z0) - 1, 0):int(z0) + 1] = M["white"]
    if lights is not None:
        for x in np.arange(x0 + 3, x1 - 2, 8):
            lights.add(m, x + 0.5, cy + 0.5, int(z0 + r * 0.6), "lamp_white")


# ------------------------------------------------------------ dish


def tilted_dish(m, c, R, f, tilt, az, thick=1.6, mat="white", seam="white2", back="steel2", n_seams=12,
                hub="gunmetal"):
    """Paraboloid reflector: vertex c (x, y, z), aperture radius R, focal
    length f, axis tilted `tilt` rad from vertical toward azimuth az. Inner
    surface white with radial / ring seams, back steel truss tone. Returns
    (focus point, axis n, basis u, v)."""
    n = np.array([math.sin(tilt) * math.cos(az), math.sin(tilt) * math.sin(az), math.cos(tilt)])
    u = np.array([math.cos(tilt) * math.cos(az), math.cos(tilt) * math.sin(az), -math.sin(tilt)])
    v = np.cross(n, u)
    X, Y, Z = m._grid()
    px, py, pz = X - c[0], Y - c[1], Z - c[2]
    w = px * n[0] + py * n[1] + pz * n[2]
    a = px * u[0] + py * u[1] + pz * u[2]
    b = px * v[0] + py * v[1] + pz * v[2]
    rr = np.hypot(a, b)
    w0 = rr * rr / (4 * f)
    dw = w - w0
    sh = (rr <= R) & (dw <= 0.55) & (dw > -thick)
    inner = sh & (dw > -0.75)
    m.g[sh] = M[back]
    m.g[inner] = M[mat]
    th = np.arctan2(b, a)
    seams = inner & ((np.abs(np.sin(n_seams / 2 * th)) * rr < 0.55) | (np.abs(rr - R * 0.5) < 0.5) |
                     (np.abs(rr - R * 0.78) < 0.5))
    m.g[seams] = M[seam]
    rim = sh & (rr > R - 1.1)
    m.g[rim] = M["orange"]
    m.g[sh & (rr < 3.2)] = M[hub]
    focus = (c[0] + n[0] * f, c[1] + n[1] * f, c[2] + n[2] * f)
    return focus, n, u, v


def dish_point(c, n, u, v, f, rr, th):
    """Point on the paraboloid at radius rr, angle th."""
    w = rr * rr / (4 * f)
    a, b = rr * math.cos(th), rr * math.sin(th)
    return tuple(c[k] + n[k] * w + u[k] * a + v[k] * b for k in range(3))


# ------------------------------------------------------------ small pieces


def floodlight(m, x, y, z0, h, lights, mat="lamp_white", pole="steel"):
    """Light mast: gunmetal foot, steel pole, a 2x1 lamp head."""
    m.box(x - 1, y - 1, z0, x + 1, y + 1, z0 + 1, "gunmetal2")
    K.column(m, x + 0.5, y + 0.5, z0, z0 + h, pole)
    K.vox(m, x - 0.5, y + 0.5, z0 + h, "gunmetal")
    lights.add(m, x + 0.5, y + 0.5, z0 + h, mat)
    return (x + 0.5, y + 0.5)


def shuttle(m, cx, cy, z, ang, L=12, W=7, body="white", stripe="orange", lights=None):
    """Small parked shuttle seen from above: chamfered body along ang, stub
    wings, amber cockpit, cyan engine glow at the stern, landing lamps."""
    ux, uy = math.cos(ang), math.sin(ang)
    nx, ny = -uy, ux

    def P(a, b):
        return (cx + ux * a + nx * b, cy + uy * a + ny * b)
    hull = [P(L / 2, 0), P(L / 2 - 3, W * 0.25), P(-L / 2, W * 0.28), P(-L / 2, -W * 0.28),
            P(L / 2 - 3, -W * 0.25)]
    wing = [P(1, W * 0.25), P(-L / 2 + 1, W / 2), P(-L / 2, W / 2), P(-L / 2, -W / 2), P(-L / 2 + 1, -W / 2),
            P(1, -W * 0.25)]
    K2.prism(m, wing, z, z + 2, "white2")
    K2.prism(m, hull, z, z + 4, body)
    hm = K2.poly_mask(m, hull)
    st = K2.poly_mask(m, [P(-1, W * 0.3), P(0.6, W * 0.3), P(0.6, -W * 0.3), P(-1, -W * 0.3)])
    m.paint_top(st & hm, stripe)
    ck = K2.poly_mask(m, [P(L / 2 - 1.2, 0.2), P(L / 2 - 3.2, 1.2), P(L / 2 - 3.2, -1.2)])
    K.sink(m, ck & hm, "window")
    eng = K2.poly_mask(m, [P(-L / 2, 1.4), P(-L / 2 + 1.2, 1.4), P(-L / 2 + 1.2, -1.4), P(-L / 2, -1.4)])
    m.paint_top(eng, "engine")
    if lights is not None:
        for s in (1, -1):
            x, y = P(-L / 2 + 0.6, s * (W / 2 - 0.5))
            lights.top(m, x, y, "lamp_red" if s > 0 else "lamp_green", dz=-1)


def neon_sign(m, x0, y0, x1, y1, z0, z1, face="cyan", frame="gunmetal2", seed=1, glyph="dark", lights=None,
              legs=True):
    """Upright sign board (thin along y): dark frame, glowing face with a few
    dark glyph cells; on two legs down to z=0. Lights anchor at its centre."""
    rnd = random.Random(seed)
    m.box(x0, y0, z0, x1, y1, z1, frame)
    X, Y = K.xy(m)
    face_m = K.rect_mask(m, x0 + 1, y0, x1 - 1, y1)
    for z in range(int(z0) + 1, int(z1) - 1):
        sel = face_m & (m.g[:, :, z] != 0)
        m.g[sel, z] = M[face]
        for (i, j) in zip(*np.nonzero(sel)):
            if rnd.random() < 0.22:
                m.g[i, j, z] = M[glyph]
    m.paint_top(K.rect_mask(m, x0, y0, x1, y1), frame)
    m.paint_top(face_m, face)
    if legs:
        for lx in (x0 + 1, x1 - 2):
            m.box(lx, (y0 + y1) / 2 - 0.5, 0, lx + 1, (y0 + y1) / 2 + 0.5, z0, "steel2", only_empty=True)
    if lights is not None:
        lights.pts.append(((x0 + x1) / 2, (y0 + y1) / 2, int(z1) - 1))


def stall(m, x0, y0, x1, y1, z0, cols, lights=None, h=5):
    """Market stall: counter block, four poles, striped canopy with a raised
    ridge, a hanging lamp at the front corners."""
    a, b = cols
    m.box(x0 + 1, y0 + 1, z0, x1 - 1, y1 - 1, z0 + 2, "gunmetal")
    m.paint_top(K.rect_mask(m, x0 + 1, y0 + 1, x1 - 1, y1 - 1), "brass")
    for (px, py) in ((x0 + 0.5, y0 + 0.5), (x1 - 0.5, y0 + 0.5), (x0 + 0.5, y1 - 0.5), (x1 - 0.5, y1 - 0.5)):
        K.column(m, px, py, z0, z0 + h, "steel2")
    X, Y = K.xy(m)
    can = K.rect_mask(m, x0, y0, x1, y1)
    along_x = (x1 - x0) >= (y1 - y0)
    s = (np.floor(X if not along_x else X) % 2 == 0) if not along_x else (np.floor(X) % 2 == 0)
    m.g[can & s, z0 + h] = M[a]
    m.g[can & ~s, z0 + h] = M[b]
    ridge = can & (np.abs((Y if along_x else X) - ((y0 + y1) / 2 if along_x else (x0 + x1) / 2)) < 1.0)
    m.g[ridge & s, z0 + h + 1] = M[a]
    m.g[ridge & ~s, z0 + h + 1] = M[b]
    if lights is not None:
        lights.add(m, x0 + 0.5, y0 - 0.5, z0 + h - 1, "lamp_amber")
        lights.add(m, x1 - 0.5, y0 - 0.5, z0 + h - 1, "lamp_amber")
