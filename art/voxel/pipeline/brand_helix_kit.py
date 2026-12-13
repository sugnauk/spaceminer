"""Helix Dynamics kit (brand_helix.py): smooth lofted hulls, slim nacelles,
bubble canopies, raked sensor fins, tilted sensor dishes, rescue light bars
and the Lifeline medical mark.

Coordinates follow voxlib / kit_hulls: centred voxel coords, x forward
(nose +x), y port, z up from 0. Brand colours: `helix_white` gloss hull,
`helix_white2` seams and shade, `helix_cyan` trim, `helix_glow` lit accents,
`glass` canopies, `engine` thrusters (see BRANDS.md).
"""
import bisect
import math

import numpy as np

import voxlib as V
import kit_ships as K
import kit_hulls as H
from kit_hulls import blk, rect

WHITE = ("helix_white",)
WHITES = ("helix_white", "helix_white2")


# ------------------------------------------------------------- profiles


def pchip(keys, x):
    """Monotone cubic (Fritsch-Carlson) through (x, v) keys; clamped outside.
    Smooth curves without overshoot, so hull outlines stay clean."""
    xs = [k[0] for k in keys]
    vs = [k[1] for k in keys]
    if x <= xs[0]:
        return vs[0]
    if x >= xs[-1]:
        return vs[-1]
    n = len(xs)
    d = [(vs[i + 1] - vs[i]) / (xs[i + 1] - xs[i]) for i in range(n - 1)]
    t = [0.0] * n
    t[0], t[-1] = d[0], d[-1]
    for i in range(1, n - 1):
        if d[i - 1] * d[i] <= 0:
            t[i] = 0.0
        else:
            h0, h1 = xs[i] - xs[i - 1], xs[i + 1] - xs[i]
            w1, w2 = 2 * h1 + h0, h1 + 2 * h0
            t[i] = (w1 + w2) / (w1 / d[i - 1] + w2 / d[i])
    i = bisect.bisect_right(xs, x) - 1
    h = xs[i + 1] - xs[i]
    s = (x - xs[i]) / h
    h00 = 2 * s ** 3 - 3 * s ** 2 + 1
    h10 = s ** 3 - 2 * s ** 2 + s
    h01 = -2 * s ** 3 + 3 * s ** 2
    h11 = s ** 3 - s ** 2
    return h00 * vs[i] + h10 * h * t[i] + h01 * vs[i + 1] + h11 * h * t[i + 1]


def col(keys, j):
    return [(k[0], k[j]) for k in keys]


def loft(m, x0, x1, sec, mat, **kw):
    """Fill a lofted solid along x. sec(x) -> None or (yc, zc, ry, rz_top,
    rz_bot, p): a superellipse cross-section (p = 2 ellipse, larger =
    squarer) centred at (yc, zc)."""
    Y = (np.arange(m.sy) + 0.5 - m.cy)[:, None]
    Z = (np.arange(m.sz) + 0.5)[None, :]
    mask = np.zeros(m.g.shape, bool)
    for i in range(m.sx):
        xc = i + 0.5 - m.cx
        if not (x0 <= xc <= x1):
            continue
        s = sec(xc)
        if s is None:
            continue
        yc, zc, ry, rzt, rzb, p = s
        if ry < 0.3 or rzt + rzb < 0.3:
            continue
        dz = Z - zc
        rz = np.where(dz > 0, max(rzt, 0.3), max(rzb, 0.3))
        mask[i] = (np.abs(Y - yc) / ry) ** p + (np.abs(dz) / rz) ** p <= 1.0
    return m.fill(mask, mat, **kw)


def body(m, keys, mat="helix_white", p=2.2, yc=0.0, **kw):
    """Smooth hull from keys (x, half_width, z_bottom, z_mid, z_top), sorted
    by x (tail first). The outline between keys is a monotone cubic."""
    W, B, Mi, T = col(keys, 1), col(keys, 2), col(keys, 3), col(keys, 4)

    def sec(x):
        zm = pchip(Mi, x)
        return (yc, zm, pchip(W, x), pchip(T, x) - zm, zm - pchip(B, x), p)
    return loft(m, keys[0][0], keys[-1][0], sec, mat, **kw)


def bezier(p0, p1, p2, n=12):
    """Quadratic bezier points (for curved wing outlines)."""
    out = []
    for k in range(n + 1):
        t = k / n
        out.append(((1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0],
                    (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1]))
    return out


def poly2d(m, pts):
    xs, ys = m.xy()
    inside = np.zeros((m.sx, m.sy), bool)
    n = len(pts)
    for i in range(n):
        x1, y1 = pts[i]
        x2, y2 = pts[(i + 1) % n]
        cond = ((y1 > ys) != (y2 > ys)) & (xs < (x2 - x1) * (ys - y1) / (y2 - y1 + 1e-9) + x1)
        inside ^= cond
    return inside


def mir(pts, s):
    return [(px, py * s) for (px, py) in pts]


def layers(m, mask2d, z0, z1, mat, **kw):
    z = np.arange(m.sz)
    return m.fill(mask2d[:, :, None] & ((z >= z0) & (z < z1))[None, None, :], mat, **kw)


def wing(m, s, pts, z0, z1, mat="helix_white", lead="helix_white2", taper=True):
    """Curved wing plate on side s from a +y outline. Thicker at the root:
    the inner part gets an extra layer (taper), the rim is a seam colour."""
    msk = poly2d(m, mir(pts, s))
    layers(m, msk, z0, z1, mat)
    if taper:
        x, y = m.xy()
        ay = np.broadcast_to(np.abs(y), msk.shape)
        ys = ay[msk]
        if ys.size:
            ymid = ys.min() + (ys.max() - ys.min()) * 0.45
            inner = msk & (ay < ymid) & ~H.ring(msk)
            layers(m, inner & ~H.ring(inner), z1, z1 + 1, mat)
    m.paint_top(H.ring(msk), lead)
    return msk


def stripe(m, x0, x1, yfn, mat, width=1.0, mask=None):
    """Paint a top stripe following y = yfn(x) between x0 and x1."""
    x, y = m.xy()
    yv = np.vectorize(lambda xx: yfn(xx) if x0 <= xx <= x1 else 1e9)(x[:, 0])[:, None]
    sel = (np.abs(y - yv) < width * 0.5) & (x >= x0) & (x <= x1)
    if mask is not None:
        sel &= mask
    m.paint_top(sel, mat)
    return sel


def edge_mask(mask, axis, sign):
    """Cells of a 3D mask whose neighbour along axis (+sign) is outside."""
    nb = np.roll(mask, -sign, axis)
    if sign > 0:
        sl = [slice(None)] * 3
        sl[axis] = -1
        nb[tuple(sl)] = False
    else:
        sl = [slice(None)] * 3
        sl[axis] = 0
        nb[tuple(sl)] = False
    return mask & ~nb


# ------------------------------------------------------------- parts


def fin(m, pts_xz, yc, thick=1.0, mat="helix_white", edge="helix_cyan", cant=0.0, z_root=0.0,
        tip=None):
    """Thin vertical fin from an (x, z) outline at y = yc, canted outward by
    `cant` voxels of y per layer above z_root. Leading edge and cap in
    `edge`; optional lamp on the highest cell."""
    x, y, z = m._grid()
    xs = x[:, 0, 0]
    zs = z[0, 0, :]
    X, Zp = np.meshgrid(xs, zs, indexing="ij")
    inside = np.zeros(X.shape, bool)
    n = len(pts_xz)
    for i in range(n):
        x1, z1 = pts_xz[i]
        x2, z2 = pts_xz[(i + 1) % n]
        cond = ((z1 > Zp) != (z2 > Zp)) & (X < (x2 - x1) * (Zp - z1) / (z2 - z1 + 1e-9) + x1)
        inside ^= cond
    yy = yc + cant * (z - z_root)
    msk = inside[:, None, :] & (np.abs(y - yy) <= thick * 0.5 + 0.01)
    m.fill(msk, mat)
    if edge:
        lead = edge_mask(msk, 0, 1)
        kk = np.nonzero(msk)[2]
        zmax = kk.max() if len(kk) else 0
        capm = msk & (np.arange(m.sz)[None, None, :] >= zmax)
        m.fill(lead | capm, edge)
    if tip:
        ii, jj, kk = np.nonzero(msk)
        if len(kk):
            k = np.argmax(kk + ii * 0.001)
            m.g[ii[k], jj[k], kk[k]] = V.M[tip]
    return msk


def nacelle(m, x0, x1, y, zc, r, body_mat="helix_white", band="helix_cyan", rear_r=None,
            bell=True, intake="dark", glow="helix_glow", bands=(0.3, 0.55), anchor=True):
    """Slim tapered nacelle along x (rear x0, nose x1): round lofted body,
    proud cyan bands, a dark intake lip with a glowing core at the nose and
    a thruster bell at the rear (one engine anchor)."""
    L = x1 - x0
    keys = [(x0, r * 0.88), (x0 + 0.25 * L, r), (x0 + 0.7 * L, r * 0.96), (x1 - 1, r * 0.66), (x1, r * 0.5)]

    def sec(xx):
        rr = pchip(keys, xx)
        return (y, zc, rr, rr, rr, 2.0)
    loft(m, x0, x1, sec, body_mat)
    for f in bands:
        xb = x0 + f * L
        rr = pchip(keys, xb)
        m.cylinder((xb, y, zc), rr + 0.45, 1.0, "x", band)
    if intake:
        m.cylinder((x1 - 1.2, y, zc), r * 0.62, 1.4, "x", intake)
        m.cylinder((x1 - 1.0, y, zc), max(r * 0.3, 0.7), 1.6, "x", glow)
    # top highlight seam and a glow slit
    xg, yg = m.xy()
    m.paint_top((np.abs(yg - y) < 0.5) & (xg > x0 + 0.62 * L) & (xg < x1 - 2), "helix_white2")
    if bell:
        H.bell(m, x0 - 2, y, zc, (rear_r or r * 0.88), length=3, housing="helix_white2",
               rim="engine_rim", lip="gunmetal2")
        if anchor:
            m.anchor("engine", x0 - 2, y)


def canopy(m, xc, yc, zb, rx, ry, rz, frame="helix_white2", glass="glass", ribs=(), shade=True,
           glow_cells=0.18, seed=0):
    """Bubble canopy: the upper half of an ellipsoid of glass sitting on layer
    zb, framed by a white sill, a centre spine and cross ribs at the given
    x offsets. A few cells pick up engine-blue reflections."""
    x, y, z = m._grid()
    d = ((x - xc) / rx) ** 2 + ((y - yc) / ry) ** 2 + ((z - zb) / rz) ** 2
    shell = (d <= 1.0) & (z >= zb)
    m.fill(shell, glass)
    xx, yy = m.xy()
    d2 = ((xx - xc) / rx) ** 2 + ((yy - yc) / ry) ** 2
    foot = d2 <= 1.0
    sill = foot & (d2 > (1 - 1.6 / min(rx, ry)) ** 2)
    m.paint_top(sill, frame)
    m.paint_top(foot & (np.abs(yy - yc) < 0.5) & (xx < xc + rx * 0.55), frame)
    for rxo in ribs:
        m.paint_top(foot & (np.abs(xx - (xc + rxo)) < 0.5), frame)
    rng = np.random.default_rng(seed)
    if glow_cells:
        g = foot & ~sill & ~(np.abs(yy - yc) < 0.5)
        for (i, j) in zip(*np.nonzero(g)):
            if (i + 2 * j) % 3 == 0 and rng.random() < glow_cells:
                h = m.heights()[i, j]
                if h:
                    m.g[i, j, h - 1] = V.M["engine_dim"]
    if shade:
        # dark lower glass band on the side walls (reads as a tinted visor)
        lower = shell & (z < zb + rz * 0.35)
        m.fill(lower & (np.abs(y - yc) > ry * 0.55), "dark", only_solid=True)
    return foot


def dish(m, c, R, n=(0.0, 0.0, 1.0), depth=None, mat="helix_white", inner="helix_white2",
         rim="helix_cyan", feed="steel", tip="helix_glow", pylon_to=None, ribs=4):
    """Parabolic sensor dish centred at c, opening along unit-ish vector n:
    white shell, shaded inner face, cyan rim, radial ribs, a feed mast to a
    glowing horn, and an optional pylon down to layer pylon_to."""
    n = np.array(n, float)
    n /= np.linalg.norm(n)
    depth = R * 0.32 if depth is None else depth
    x, y, z = m._grid()
    dx, dy, dz = x - c[0], y - c[1], z - c[2]
    a = dx * n[0] + dy * n[1] + dz * n[2]
    rr = np.sqrt(np.maximum(dx * dx + dy * dy + dz * dz - a * a, 0))
    surf = depth * (rr / R) ** 2
    shell = (rr <= R) & (a >= surf - 0.55) & (a <= surf + 0.75)
    if pylon_to is not None:
        m.cylinder((c[0], c[1], pylon_to), 1.2, c[2] - pylon_to, "z", "helix_white2")
        m.cylinder((c[0], c[1], c[2] - 2), 1.8, 1.5, "z", "gunmetal")
    m.fill(shell, mat)
    # concave face: shaded concentric bands, darker toward the centre
    face = shell & (rr < R - 1.0)
    m.fill(face, inner)
    m.fill(face & (rr < R * 0.62), "radiator")
    m.fill(face & (rr < R * 0.62) & (np.mod(np.floor(rr / 1.8), 2) == 1), inner)
    m.fill(shell & (rr < min(2.2, R * 0.3)), "gunmetal")
    m.fill(shell & (rr >= R - 1.0), rim)
    # radial ribs across the bowl
    u = np.cross(n, [0, 1, 0] if abs(n[1]) < 0.9 else [1, 0, 0])
    u /= np.linalg.norm(u)
    w = np.cross(n, u)
    pu = dx * u[0] + dy * u[1] + dz * u[2]
    pw = dx * w[0] + dy * w[1] + dz * w[2]
    ang = np.arctan2(pw, pu)
    for k in range(ribs):
        a0 = k * math.pi / ribs * 2 + math.pi / ribs
        rib = shell & (np.abs(np.sin(ang - a0)) * rr < 0.55) & (np.cos(ang - a0) > 0) & (rr > 1.5)
        m.fill(rib, "helix_white")
    if feed:
        f = min(R * R / (4 * depth), R * 0.9)
        for t in np.arange(0.5, f, 0.5):
            K.v(m, c[0] + n[0] * t, c[1] + n[1] * t, int(round(c[2] + n[2] * t - 0.5)), feed)
        K.v(m, c[0] + n[0] * f, c[1] + n[1] * f, int(round(c[2] + n[2] * f - 0.5)), tip)
        K.v(m, c[0], c[1], int(round(c[2] + 0.2)), "dark")
    return shell


def light_bar(m, x0, x1, y, z, axis="x", pattern=("lamp_red", "lamp_white", "lamp_blue", "lamp_white"),
              base="gunmetal2", cap="helix_white2"):
    """Rescue light bar: a low housing with alternating red / white / blue
    lamps on top and white end caps."""
    if axis == "x":
        blk(m, x0, x1, y - 1, y + 1, z, z + 1, base)
        for k, xx in enumerate(np.arange(x0 + 1.5, x1 - 1, 1.0)):
            K.v(m, xx, y - 0.5, z + 1, pattern[k % len(pattern)])
            K.v(m, xx, y + 0.5, z + 1, pattern[k % len(pattern)])
        for ex in (x0 + 0.5, x1 - 0.5):
            K.v(m, ex, y - 0.5, z + 1, cap)
            K.v(m, ex, y + 0.5, z + 1, cap)
    else:
        blk(m, x0 - 1, x0 + 1, min(y, x1), max(y, x1), z, z + 1, base)
        lo, hi = min(y, x1), max(y, x1)
        for k, yy in enumerate(np.arange(lo + 1.5, hi - 1, 1.0)):
            K.v(m, x0 - 0.5, yy, z + 1, pattern[k % len(pattern)])
            K.v(m, x0 + 0.5, yy, z + 1, pattern[k % len(pattern)])
        for ey in (lo + 0.5, hi - 0.5):
            K.v(m, x0 - 0.5, ey, z + 1, cap)
            K.v(m, x0 + 0.5, ey, z + 1, cap)


def med_mark(m, xc, yc, r=6.0, cross="red", ring="helix_cyan", field="helix_white", core="lamp_red"):
    """Lifeline rescue mark (our own design, painted on top): a white disc in
    a cyan ring broken by eight notches, carrying a red cross with chamfered
    arm ends and a glowing red heart."""
    x, y = m.xy()
    dx, dy = x - xc, y - yc
    rr = np.hypot(dx, dy)
    disc = rr <= r
    m.paint_top(disc, field)
    m.paint_top(disc & (rr > r - 0.9), "helix_white2")
    ringm = disc & (rr > r - 2.0) & (rr <= r - 0.9)
    notch = (np.abs(dx) < 0.6) | (np.abs(dy) < 0.6) | (np.abs(np.abs(dx) - np.abs(dy)) < 0.6)
    m.paint_top(ringm & ~notch, ring)
    a = r - 2.6            # arm reach
    t = max(r * 0.24, 1.0)  # arm half-width
    adx, ady = np.abs(dx), np.abs(dy)
    arm = ((adx <= t) & (ady <= a)) | ((ady <= t) & (adx <= a))
    # chamfered arm ends and a rounded inner crotch (not a square cross)
    cham = ((ady > a - 1.0) & (adx > t - 1.0)) | ((adx > a - 1.0) & (ady > t - 1.0))
    m.paint_top(arm & ~cham, cross)
    m.paint_top((adx < 1.0) & (ady < 1.0), core)
    return disc


def skin(m, x0, x1, stripe_z=None, seams=6, lit=None, lit_step=3, only=WHITE, seed=0,
         low=None, stripe_mat="helix_cyan", lit_mats=("helix_glow", "cyan_dim", "glass"),
         sides=(1, -1), extra=None):
    """Side-wall treatment: panel seams every `seams` cells, a cyan stripe
    at layer stripe_z, a gunmetal band at layer `low`, a row of portholes at
    layer `lit` and an optional extra(x, z) -> material hook."""
    rng = np.random.default_rng(seed)
    memo = {}

    def fn(xx, z):
        c = int(np.floor(xx))
        if extra is not None:
            e = extra(xx, z)
            if e:
                return e
        if stripe_z is not None and z == stripe_z:
            return stripe_mat
        if low is not None and z == low:
            return "helix_white2"
        if lit is not None and z == lit and c % lit_step == 0:
            if c not in memo:
                memo[c] = rng.random()
            v = memo[c]
            return lit_mats[0] if v < 0.25 else (lit_mats[1] if v < 0.8 else lit_mats[2])
        if seams and c % seams == 0:
            return "helix_white2"
        return None
    H.walls(m, x0, x1, fn, only=only, sides=sides)


def top_seams(m, xs, mat="helix_white2", only=WHITE):
    """Panel seams across the top surface at the given x values."""
    h = m.heights()
    ii, jj = np.nonzero(h)
    topm = np.zeros(h.shape, bool)
    ids = [V.M[o] for o in only]
    tm = m.g[ii, jj, h[ii, jj] - 1]
    topm[ii, jj] = np.isin(tm, ids)
    K.seam_x(m, xs, topm, mat)
    return topm


def white_top(m, only=WHITE):
    h = m.heights()
    ii, jj = np.nonzero(h)
    topm = np.zeros(h.shape, bool)
    topm[ii, jj] = np.isin(m.g[ii, jj, h[ii, jj] - 1], [V.M[o] for o in only])
    return topm


def blister(m, xc, yc, r, mat="helix_white2", glow="helix_glow", n=1):
    """Small round sensor blister on top with a glowing eye."""
    x, y = m.xy()
    rr = np.hypot(x - xc, y - yc)
    K.raise_top(m, rr < r, mat, n)
    K.paint(m, xc, yc, glow)


def laser(m, x0, x1, y, zc, r=0.9, housing="helix_white2", tip="helix_glow"):
    """Slim Helix pulse emitter along x: white shroud, cyan ring, dark barrel,
    glowing tip. Returns the tip x."""
    m.cylinder((x0, y, zc), r + 0.6, (x1 - x0) * 0.45, "x", housing)
    m.cylinder((x0, y, zc), r, x1 - x0, "x", "gunmetal")
    m.cylinder((x0 + (x1 - x0) * 0.45, y, zc), r + 0.5, 1.0, "x", "helix_cyan")
    K.v(m, x1 - 0.5, y, int(zc), tip)
    return x1


def hatch(m, x0, x1, s, y_wall, z0, z1, frame="helix_cyan", door="helix_white2", lamp="helix_glow"):
    """Boarding hatch outline on the side wall (side s): cyan frame, grey
    door, a glowing handle cell."""
    def fn(xx, z):
        if not (x0 < xx < x1) or not (z0 <= z <= z1):
            return None
        if z in (z0, z1) or xx < x0 + 1 or xx > x1 - 1:
            return frame
        if z == (z0 + z1) // 2 and xx > x1 - 2:
            return lamp
        return door
    H.walls(m, x0, x1, fn, only=WHITES, sides=(s,))
