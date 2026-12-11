"""Vharr faction kit (concept sheet factions_b): predatory red / near-black
warships. Curved blade claws swept along Bezier curves, tall raked dorsal
spine blades, layered red armour plates over near-black structure, glowing
red slits and grills, red thruster bells, beam lances and the reactor eye.

Coordinates as in kit_hulls: centred voxel coords, x forward, y port, z up;
polygon / slab layers are [z0, z1).
"""
import math

import numpy as np

import voxlib as V
import kit_ships as K
import kit_hulls as H
from kit_hulls import blk, rect
from kit_hulls_t45 import poly2d, mir, layers


def sym(s, a, b):
    return (a, b) if s > 0 else (-b, -a)


# ------------------------------------------------------------------ curves


def bezier(ctrl, n):
    """n points along a Bezier curve with the given 3D control points."""
    ctrl = np.asarray(ctrl, float)
    out = []
    for t in np.linspace(0, 1, n):
        p = ctrl.copy()
        while len(p) > 1:
            p = p[:-1] * (1 - t) + p[1:] * t
        out.append(p[0])
    return np.array(out)


def _span(c, r, origin, size):
    lo = int(math.ceil(c - r + origin - 0.5 - 1e-6))
    hi = int(math.floor(c + r + origin - 0.5 + 1e-6))
    return max(lo, 0), min(hi, size - 1) + 1


def stamp(g, m, x, y, z, rx, ry, rz, val):
    i0, i1 = _span(x, rx, m.cx, m.sx)
    j0, j1 = _span(y, ry, m.cy, m.sy)
    k0, k1 = _span(z, rz, 0.0, m.sz)
    if i0 < i1 and j0 < j1 and k0 < k1:
        g[i0:i1, j0:j1, k0:k1] = val


def sweep(m, ctrl, r0, r1, body="red", side="red2", under="red_dark", notch="dark",
          seg=5, glow=None, glow_every=3, mode="flat", back="gunmetal2", power=1.0,
          only_empty=False, n=None):
    """Sweep an axis-aligned box cross-section (half sizes rx, ry, rz lerped
    from r0 to r1) along a Bezier curve.

    mode "flat": blade lying in xy (claws): top voxel of each column `body`,
    lower voxels `side`, the bottom one `under`; every `seg`-th sample is a
    dark segment seam; `glow` dots along the centre line.
    mode "fin": upright blade (spines): leading half `body`, trailing half
    `back`, dark seams every `seg` samples, `glow` slits on the leading half.
    Returns the list of sample points."""
    ctrl = np.asarray(ctrl, float)
    if n is None:
        L = sum(np.linalg.norm(ctrl[i + 1] - ctrl[i]) for i in range(len(ctrl) - 1))
        n = max(int(L * 2.5), 4)
    pts = bezier(ctrl, n)
    tag = np.zeros(m.g.shape, np.uint8)       # 1 body, 2 seam, 3 glow, 4 back
    for i, (x, y, z) in enumerate(pts):
        t = (i / (n - 1)) ** power
        rx, ry, rz = [a + (b - a) * t for a, b in zip(r0, r1)]
        sm = seg and i % seg == seg - 1 and i < n - 3
        if mode == "fin":
            stamp(tag, m, x, y, z, rx, ry, rz, 2 if sm else 1)
            if not sm:
                stamp(tag, m, x - rx * 0.5 - 0.25, y, z, rx * 0.5, ry, rz, 4)
                if glow and i % glow_every == 0 and 0.15 < t < 0.75:
                    stamp(tag, m, x + rx * 0.35, y, z, 0.3, ry + 0.01, 0.3, 3)
        else:
            stamp(tag, m, x, y, z, rx, ry, rz, 2 if sm else 1)
    g2 = np.zeros(m.g.shape, np.uint8)
    occ = tag > 0
    if mode == "flat":
        g2[tag == 1] = V.M[side]
        g2[tag == 2] = V.M[notch]
        # top voxel of each column: body; bottom: under
        h = np.where(occ.any(axis=2), m.sz - np.argmax(occ[:, :, ::-1], axis=2), 0)
        b = np.argmax(occ, axis=2)
        ii, jj = np.nonzero(h)
        top_t = tag[ii, jj, h[ii, jj] - 1]
        g2[ii, jj, h[ii, jj] - 1] = np.where(top_t == 2, V.M[notch], V.M[body])
        lowm = (h[ii, jj] - b[ii, jj]) > 1
        g2[ii[lowm], jj[lowm], b[ii[lowm], jj[lowm]]] = V.M[under]
        if glow:
            for i, (x, y, z) in enumerate(pts):
                if i % glow_every == 1 and 0.12 < i / (n - 1) < 0.8:
                    a, bb = K.ij(m, x, y)
                    if h[a, bb]:
                        g2[a, bb, h[a, bb] - 1] = V.M[glow]
    else:
        g2[tag == 1] = V.M[body]
        g2[tag == 2] = V.M[notch]
        g2[tag == 4] = V.M[back]
        if glow:
            g2[tag == 3] = V.M[glow]
    sel = g2 > 0
    if only_empty:
        sel &= m.g == 0
    m.g[sel] = g2[sel]
    return pts


def claw(m, root, ctrl, tip, w=(2.5, 0.5), h=(1.0, 0.5), z=None, **kw):
    """Flat curved claw blade in (mostly) the xy plane: points are (x, y, z)."""
    return sweep(m, [root, ctrl, tip], (w[0], w[0], h[0]), (w[1], w[1], h[1]), mode="flat", **kw)


def spine(m, x, y, z0, height, rake, base=4.0, thick=0.5, curl=0.45, tip=0.5, **kw):
    """Upright dorsal spine blade rooted at (x, y, z0), rising `height`
    layers and curving back by `rake` (positive = tip aft). Leading edge red,
    trailing half near-black."""
    ctrl = [(x, y, z0), (x - rake * curl * 0.3, y, z0 + height * 0.75),
            (x - rake, y, z0 + height)]
    kw.setdefault("seg", 4)
    return sweep(m, ctrl, (base, thick, 0.8), (tip, thick, 0.6), mode="fin", power=0.8, **kw)


# ------------------------------------------------------------------ armour


def slab(m, pts, z0, z1, mat="gunmetal2", top=None, rim=None, bevel=True, **kw):
    """Extrude a polygon over layers [z0, z1): `mat` body, top layer painted
    `top`, its rim stepped down a voxel and painted `rim`."""
    msk = poly2d(m, pts)
    layers(m, msk, z0, z1, mat, **kw)
    if top:
        m.paint_top(msk, top)
    if bevel and z1 - z0 > 1:
        e = H.ring(msk)
        K.cut_above(m, e & (m.heights() == z1), z1 - 1)
        if rim:
            m.paint_top(e & (m.heights() == z1 - 1), rim)
    elif rim:
        m.paint_top(H.ring(msk), rim)
    return msk


def plate(m, pts, mat="red", rim="red2", n=1, seams=None, seam_mat="red_dark"):
    """Raised armour plate (n voxels) on whatever lies below."""
    msk = poly2d(m, pts)
    K.raise_top(m, msk, mat, n)
    if rim:
        m.paint_top(H.ring(msk) & H.grid_mod(m, "x", 2), rim)
    if seams:
        x, _ = m.xy()
        for s in seams:
            m.paint_top(msk & (np.abs(x - s) < 0.5), seam_mat)
    return msk


def grill(m, xc, yc, nx=2, ny=3, hot="red_glow_dim", frame="dark", raise_=False):
    """Small grid of glowing dots on the top face (the concept's lit ports)."""
    x0 = xc - nx + 0.5
    y0 = yc - ny + 0.5
    r = rect(m, x0 - 1.5, x0 + 2 * nx - 0.5, y0 - 1.5, y0 + 2 * ny - 0.5)
    if raise_:
        K.raise_top(m, r, frame)
    m.paint_top(r, frame)
    for a in range(nx):
        for b in range(ny):
            K.paint(m, x0 + 2 * a, y0 + 2 * b, hot)


def slits(m, x0, x1, rows, only=("gunmetal2", "dark"), every=3, on=2, hot="red_glow",
          dim="red_glow_dim", sides=(1, -1), seed=0):
    """Glowing slit rows on the side walls (the 40 degree camera sees them)."""
    rng = np.random.default_rng(seed)
    rows = set(rows)
    memo = {}

    def fn(xx, z):
        if z not in rows:
            return None
        c = int(np.floor(xx))
        if c % every >= on:
            return None
        key = c // every
        if key not in memo:
            memo[key] = rng.random()
        v = memo[key]
        return hot if v < 0.2 else (dim if v < 0.85 else None)
    H.walls(m, x0, x1, fn, only=only, sides=sides)


def wall_bands(m, x0, x1, rows, mat, only=("gunmetal2",), every=1, sides=(1, -1)):
    rows = set(rows)
    H.walls(m, x0, x1, lambda xx, z: mat if z in rows and int(np.floor(xx)) % every == 0 else None,
            only=only, sides=sides)


# --------------------------------------------------------------- equipment


def thruster(m, x0, y, zc, r, length=5, housing="gunmetal2", band="red2"):
    """Red thruster bell facing -x, rear face at x0, one engine anchor."""
    m.cylinder((x0 + 1.0, y, zc), r + 0.45, length, "x", housing)
    m.cylinder((x0 + 1.0 + length * 0.55, y, zc), r + 0.8, 1.0, "x", band)
    m.cylinder((x0, y, zc), r + 0.2, 1.1, "x", "dark")
    m.cylinder((x0, y, zc), r - 0.5, 1.1, "x", "red_dark")
    m.cylinder((x0, y, zc), r - 1.1, 1.1, "x", "red_glow_dim")
    m.cylinder((x0, y, zc), max(r - 2.0, 0.7), 1.1, "x", "red_glow")
    x, yy = m.xy()
    mouth = (x > x0) & (x < x0 + 2.0) & (np.abs(yy - y) < r - 0.9)
    K.cut_above(m, mouth, int(zc + r - 1.6))
    m.paint_top(mouth, "red_glow_dim")
    m.paint_top(mouth & (x < x0 + 1.0) & (np.abs(yy - y) < max(r - 2.0, 0.9)), "red_glow")
    m.anchor("engine", x0, y)


def lance(m, x0, x1, y, z, r=1.0, collar=2.0, band_every=3, tip="red_glow"):
    """Beam lance pointing +x: near-black square barrel with red collar
    bands, a dark muzzle ring and a glowing tip. Returns the tip x."""
    blk(m, x0, x0 + 2, y - collar, y + collar, z - collar + 1, z + collar, "red2")
    rr = r
    blk(m, x0, x1 - 1, y - rr, y + rr, z - rr + 0.5, z + rr + 0.5, "gunmetal2") if rr >= 1 else None
    if rr < 1:
        K.line(m, [(x0, y), (x1 - 1, y)], z, "gunmetal2")
    for xb in np.arange(x0 + 3, x1 - 2, band_every):
        blk(m, xb, xb + 1, y - rr - 0.5, y + rr + 0.5, z - rr, z + rr + 1, "red")
    blk(m, x1 - 2, x1 - 1, y - rr - 0.5, y + rr + 0.5, z - rr, z + rr + 1, "dark")
    blk(m, x1 - 1, x1, y - 0.5, y + 0.5, z, z + 1, tip)
    if rr >= 1:
        blk(m, x1 - 1, x1, y - rr, y + rr, z, z + 1, tip)
    return x1


def eye(m, xc, yc, z0, r, rings=3, dome=True, housing="dark"):
    """Reactor eye seen from above: raised dark housing, red armour rim,
    concentric glowing rings, radial dark ribs and a hot pupil."""
    x, y = m.xy()
    rr = np.hypot(x - xc, y - yc)
    a = np.arctan2(y - yc, x - xc)
    xg, yg, zg = m._grid()
    rg = np.hypot(xg - xc, yg - yc)
    m.fill((rg < r + 1.5) & (zg >= z0) & (zg < z0 + 2), housing)
    m.fill((rg < r + 1.5) & (rg >= r) & (zg >= z0 + 2) & (zg < z0 + 3), "red")
    m.fill((rg < r) & (zg >= z0 + 2) & (zg < z0 + 3), "red_dark")
    if dome:
        m.fill((rg < r * 0.55) & (zg >= z0 + 3) & (zg < z0 + 4), "red_dark")
    top = rr < r
    for k in range(rings):
        rk = r * (k + 1) / (rings + 0.5)
        m.paint_top(top & (np.abs(rr - rk) < 0.55), "red_glow_dim" if k < rings - 1 or rings < 3 else "red")
    rib = np.mod(np.floor((a + np.pi) / (np.pi / 8)), 2) == 0
    m.paint_top(top & rib & (rr > r * 0.35) & (np.abs(rr - r * 2 / (rings + 0.5)) < 0.6), "dark")
    m.paint_top(rr < max(r * 0.38, 1.2), "red_glow_dim")
    m.paint_top(rr < max(r * 0.2, 0.8), "red_glow")
    m.paint_top((rr < r + 1.5) & (rr >= r) & (np.mod(np.floor((a + np.pi) / (np.pi / 10)), 2) == 0), "red2")


def turret(m, xc, yc, z0, r=2.5, barrel=6, angle=0.0):
    """Beam turret: dark ring base, red cap, twin near-black barrels with
    glowing tips. Returns the tip (x, y)."""
    m.cylinder((xc, yc, z0), r + 0.6, 1.0, "z", "dark")
    m.cylinder((xc, yc, z0 + 1), r, 2.0, "z", "red")
    m.cylinder((xc, yc, z0 + 3), r - 1.2, 1.0, "z", "red2")
    K.paint(m, xc, yc, "red_glow_dim")
    ca, sa = np.cos(angle), np.sin(angle)
    for o in (-0.8, 0.8):
        px, py = -sa * o, ca * o
        x1 = xc + ca * (r + barrel) + px
        y1 = yc + sa * (r + barrel) + py
        K.line(m, [(xc + ca * (r - 1) + px, yc + sa * (r - 1) + py), (x1, y1)], z0 + 2, "gunmetal2")
        K.v(m, x1, y1, z0 + 2, "red_glow")
    return xc + ca * (r + barrel), yc + sa * (r + barrel)


def lamp(m, x, y, z=None, core="red_glow", dim="red_glow_dim", anchor=True):
    """Red glow point (stacked on top or at layer z) with a lights anchor."""
    if z is None:
        K.stack(m, x, y, core)
    else:
        K.v(m, x, y, z, core)
    if anchor:
        m.anchor("lights", x, y)


def top_seams(m, xs, mask, mat="red_dark"):
    K.seam_x(m, xs, mask, mat)
