"""Rustbanner kit, second wave (rust2.py): thick beams and arms, salvage
claws and pincers, harpoon launcher, cable spools, heavy multi-barrel
turrets, open container hangar bays, scrap hoppers, welding arms, junk
piles, exposed hull ribs and cradles. Builds on kit_rust (same colour
language and coordinates: centred voxel coords, x forward, y port, z up).
"""
import numpy as np

import voxlib as V
import kit_ships as K
import kit_hulls as H
import kit_hulls_t45 as C
import kit_rust as R
from kit_hulls import blk, rect


# ------------------------------------------------------------------ shapes


def beam(m, p0, p1, z0, z1, mat, w=1.0, **kw):
    """Flat thick segment between 2D points p0..p1 (width w), layers [z0, z1)."""
    x, y = m.xy()
    dx, dy = p1[0] - p0[0], p1[1] - p0[1]
    L2 = dx * dx + dy * dy + 1e-9
    t = np.clip(((x - p0[0]) * dx + (y - p0[1]) * dy) / L2, 0, 1)
    d = np.hypot(x - p0[0] - t * dx, y - p0[1] - t * dy)
    mask = d <= w / 2.0
    C.layers(m, mask, z0, z1, mat, **kw)
    return mask


def rod(m, p0, p1, r, mat, caps=True, **kw):
    """3D capsule between points p0 and p1 (x, y, z centred voxel coords);
    caps=False gives a flat-ended cylinder (bands, collars)."""
    x, y, z = m._grid()
    p0 = np.asarray(p0, float)
    p1 = np.asarray(p1, float)
    d = p1 - p0
    L2 = float(d @ d) + 1e-9
    t0 = ((x - p0[0]) * d[0] + (y - p0[1]) * d[1] + (z - p0[2]) * d[2]) / L2
    t = np.clip(t0, 0, 1)
    q = (x - p0[0] - t * d[0]) ** 2 + (y - p0[1] - t * d[1]) ** 2 + (z - p0[2] - t * d[2]) ** 2
    mask = q <= r * r
    if not caps:
        mask &= (t0 >= 0) & (t0 <= 1)
    return m.fill(mask, mat, **kw)


def banded_rod(m, p0, p1, r, mat="ochre", band="hazard_k", step=3.0):
    """Rod with dark bands every `step` voxels (lattice arms, pistons)."""
    rod(m, p0, p1, r, mat)
    p0 = np.asarray(p0, float)
    p1 = np.asarray(p1, float)
    L = float(np.linalg.norm(p1 - p0))
    for s in np.arange(step, L - 0.5, step):
        c = p0 + (p1 - p0) * (s / L)
        e = c + (p1 - p0) / L * 0.9
        rod(m, c, e, r + 0.45, band, caps=False)


def joint(m, c, r=1.6, mat="rusty", lamp=True):
    m.ellipsoid(c, (r, r, r), mat)
    if lamp:
        K.v(m, c[0], c[1], int(c[2] + r), "green_glow")


# ------------------------------------------------------------------ arms


def pincer(m, x0, y, z0, z1, length, spread, seed=0):
    """Big horizontal salvage pincer opening forward (+x) from a wrist at x0:
    two curved ochre jaws with dark teeth and steel tips."""
    for s in (1, -1):
        pts = [(x0, y + 1.5 * s), (x0 + length * 0.45, y + spread * s),
               (x0 + length * 0.85, y + spread * 0.8 * s), (x0 + length, y + spread * 0.25 * s)]
        for a, b in zip(pts[:-1], pts[1:]):
            beam(m, a, b, z0, z1, "ochre", w=2.2)
            beam(m, a, b, z0, z0 + 1, "ochre2", w=2.4)
        # dark hazard band and inner teeth
        bx, by = pts[1]
        beam(m, (bx - 1, by), (bx + 1, by), z1 - 1, z1, "hazard_k", w=2.2)
        for t in np.linspace(0.25, 0.9, 4):
            px = x0 + length * t
            # inner edge of the jaw at this x: interpolate along the polyline
            yy = np.interp(px, [p[0] for p in pts], [p[1] for p in pts])
            for zz in range(z0, z1):
                K.v(m, px, yy - 1.6 * s, zz, "hazard_k")
        tx, ty = pts[-1]
        for zz in range(z0, z1):
            K.v(m, tx + 0.5, ty - 0.8 * s, zz, "steel")
            K.v(m, tx - 0.5, ty - 1.4 * s, zz, "steel2")


def hanging_claw(m, x, y, z, size=3, mat="ochre"):
    """Four-fingered grab claw hanging below (x, y) with its hub at layer z."""
    blk(m, x - 1.5, x + 1.5, y - 1.5, y + 1.5, z - 1, z + 1, "rusty")
    K.v(m, x, y, z + 1, "green_glow")
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        a = (x + dx * 1.5, y + dy * 1.5, z - 0.5)
        b = (x + dx * (1.5 + size * 0.8), y + dy * (1.5 + size * 0.8), z - size * 0.6)
        c = (x + dx * (1.0 + size * 0.5), y + dy * (1.0 + size * 0.5), z - size * 1.3)
        rod(m, a, b, 0.7, mat)
        rod(m, b, c, 0.65, mat)
        K.v(m, c[0], c[1], int(c[2]), "hazard_k")


def weld_arm(m, base, elbow, tip, r=1.0, anchor="repair", mat="ochre"):
    """Articulated welding arm: banded ochre segments, rust joints and a hot
    plasma tip in a green halo; anchor at the tip."""
    banded_rod(m, base, elbow, r, mat)
    banded_rod(m, elbow, tip, r * 0.8, "rusty", band="ochre2")
    joint(m, base, r + 0.9, lamp=False)
    joint(m, elbow, r + 0.7)
    tx, ty, tz = tip
    m.ellipsoid((tx, ty, tz), (1.2, 1.2, 1.2), "green_glow_dim")
    K.v(m, tx, ty, int(tz), "plasma")
    K.v(m, tx, ty, int(tz) + 1, "plasma")
    if anchor:
        m.anchor(anchor, tx, ty)


def spool(m, x, y, zc, r, w, cable="steel2"):
    """Cable winch drum with its axis along y: rust flanges, wound cable
    (striped steel / dark), ochre hub cap and a frame below."""
    m.cylinder((x, y - w / 2.0, zc), r, w, "y", "rusty")
    m.cylinder((x, y - w / 2.0 + 1.0, zc), r - 0.4, w - 2.0, "y", "dark")
    m.cylinder((x, y - w / 2.0 + 1.0, zc), r - 0.5, w - 2.0, "y", cable)
    xx, yy = m.xy()
    m.paint_top(rect(m, x - r, x + r, y - w / 2 + 1, y + w / 2 - 1) & (np.mod(np.floor(yy + m.cy), 2) == 0), "dark")
    for s in (-1, 1):
        m.cylinder((x, y + s * (w / 2.0) - (1.0 if s > 0 else 0.0), zc), 1.4, 1.0, "y", "ochre")
    blk(m, x - r + 1, x + r - 1, y - w / 2.0 - 0.5, y + w / 2.0 + 0.5, int(zc - r) - 1, int(zc - r) + 1, "gunmetal")


# ------------------------------------------------------------------ weapons


def harpoon(m, x0, x1, y, zc, head=9, barb=5.0):
    """Giant harpoon along +x: banded steel shaft from x0, a barbed
    arrowhead (diamond section) whose tip is at x1. Anchor at the tip."""
    xh = x1 - head
    m.cylinder((x0, y, zc), 1.9, float(xh - x0 + 1), "x", "steel2")
    for i, xb in enumerate(range(int(x0) + 2, int(xh), 4)):
        m.cylinder((xb, y, zc), 2.3, 1.0, "x", "hazard" if i % 2 else "hazard_k")
    m.cylinder((xh - 3, y, zc), 2.8, 2.0, "x", "ochre")
    for k, f in ((0, 1.0), (1, 0.62), (-1, 0.62), (2, 0.3), (-2, 0.3)):
        pts = [(x1, y), (xh + head * 0.35, y + barb * f), (xh - 1.5, y + barb * f * 1.05),
               (xh + 1.0, y + 1.5 * f), (xh + 1.0, y - 1.5 * f),
               (xh - 1.5, y - barb * f * 1.05), (xh + head * 0.35, y - barb * f)]
        mat = "steel" if abs(k) == 0 else ("steel2" if abs(k) == 1 else "gunmetal")
        m.polygon(pts, zc + k - 0.5, zc + k + 0.49, mat)
    x, yy = m.xy()
    hd = C.poly2d(m, [(x1, y), (xh + head * 0.35, y + barb * 0.6), (xh + head * 0.35, y - barb * 0.6)])
    m.paint_top(hd & (np.mod(np.floor(x + m.cx) + np.floor(yy + m.cy), 3) == 0), "ochre")
    m.paint_top(hd & (np.abs(yy - y) < 0.6), "hazard_k")
    K.v(m, x1 - 0.5, y, int(zc), "steel")
    m.anchor("muzzle", x1, y)


def coil_ring(m, x, y, zc, r, w=1.5, mat="ochre"):
    """Launcher coil / clamp ring around the x axis with a green inner glow."""
    xx, yy, zz = m._grid()
    rr = np.hypot(yy - y, zz - zc)
    sl = (xx >= x) & (xx < x + w)
    m.fill(sl & (rr <= r) & (rr >= r - 1.4), mat)
    m.fill(sl & (rr < r - 1.4) & (rr >= r - 2.0) & (np.abs(xx - x - w / 2) < 0.6), "green_glow_dim",
           only_empty=True)
    m.fill(sl & (rr <= r + 0.5) & (rr >= r - 0.3) & (np.abs(zz - zc) < 0.8), "hazard_k")


def big_turret(m, xc, yc, z0, r=5.0, barrels=3, length=14, angle=0.0, seed=0):
    """Heavy salvaged turret: gunmetal ring, rusty patched house with an
    ochre glacis and hazard roof band, `barrels` long banded guns (two layers
    high). One muzzle anchor at the centre barrel tip."""
    m.cylinder((xc, yc, z0), r + 1.0, 1.0, "z", "gunmetal2")
    m.cylinder((xc, yc, z0 + 1), r, 3.0, "z", "rusty")
    ca, sa = np.cos(angle), np.sin(angle)
    x, y = m.xy()
    u = (x - xc) * ca + (y - yc) * sa
    w = -(x - xc) * sa + (y - yc) * ca
    house = (np.abs(w) < r * 0.85) & (u > -r * 0.9) & (u < r * 0.75)
    C.layers(m, house, z0 + 1, z0 + 6, "rusty")
    H.walls(m, xc - r, xc + r, lambda xx, z: "hazard_k" if z == z0 + 5 else ("ochre2" if z == z0 + 2 else None),
            only=("rusty",), z0=z0 + 1)
    rr = np.hypot(x - xc, y - yc)
    m.paint_top(house & (u > r * 0.25), "ochre")
    m.paint_top(house & (np.abs(u + r * 0.2) < 0.6), "hazard_k")
    m.paint_top(house & (np.abs(u + r * 0.2 - 1) < 0.6) & (np.mod(np.floor(x + m.cx) + np.floor(y + m.cy), 2) == 0), "hazard")
    m.paint_top(H.ring(house), "rust2")
    R.patchwork(m, house & (u < -1), seed=seed, density=2.0, raise_frac=0.3, size=(2, 3))
    K.paint(m, xc - ca * (r * 0.6), yc - sa * (r * 0.6), "green_glow")
    sp = 2.4 if barrels > 1 else 0
    zc = z0 + 3.0
    for b in range(barrels):
        o = (b - (barrels - 1) / 2.0) * sp
        px, py = -sa * o, ca * o
        bx0, by0 = xc + ca * (r * 0.5) + px, yc + sa * (r * 0.5) + py
        bx1, by1 = xc + ca * (r + length) + px, yc + sa * (r + length) + py
        rod(m, (bx0, by0, zc), (bx1, by1, zc), 0.85, "steel2")
        for t in (0.15, 0.45):
            q = (bx0 + (bx1 - bx0) * t, by0 + (by1 - by0) * t, zc)
            rod(m, q, (q[0] + ca * 1.2, q[1] + sa * 1.2, zc), 1.25, "ochre" if b % 2 == 0 else "hazard_k",
                caps=False)
        rod(m, (bx1 - ca * 2.5, by1 - sa * 2.5, zc), (bx1 - ca * 0.6, by1 - sa * 0.6, zc), 1.3, "gunmetal",
            caps=False)
        K.v(m, bx1 - ca * 0.6, by1 - sa * 0.6, int(zc), "dark")
    m.anchor("muzzle", xc + ca * (r + length), yc + sa * (r + length))


# ------------------------------------------------------------------ cargo


def open_bay(m, x0, x1, y0, y1, z0, z1, s, body="red2", roof=0.5, seed=0, craft=True, anchor=True):
    """Container laid across the hull (long axis along y) turned into a
    hangar: the end facing side s (+1 port / -1 starboard... the *open* end)
    is cut away, the roof is torn off over `roof` of its length from the open
    end, the floor carries green lane lights and a small parked fighter."""
    rng = np.random.default_rng(seed)
    R.crate(m, x0, x1, y0, y1, z0, z1, body=body, seed=seed, lamp=False)
    # hollow it out
    blk(m, x0 + 1, x1 - 1, y0 + 1, y1 - 1, z0 + 1, z1 - 1, "empty")
    ln = y1 - y0
    if s > 0:
        blk(m, x0 + 1, x1 - 1, y1 - 1.2, y1 + 0.5, z0 + 1, z1, "empty")
        ry0, ry1 = y1 - ln * roof, y1
    else:
        blk(m, x0 + 1, x1 - 1, y0 - 0.5, y0 + 1.2, z0 + 1, z1, "empty")
        ry0, ry1 = y0, y0 + ln * roof
    blk(m, x0 + 1, x1 - 1, ry0, ry1, z1 - 1, z1, "empty")
    # ragged roof edge
    edge = ry0 if s > 0 else ry1
    for xx in np.arange(x0 + 1.5, x1 - 1, 1.0):
        if rng.random() < 0.5:
            K.v(m, xx, edge - 0.5 * s, z1 - 1, "empty")
    # floor
    x, y = m.xy()
    fl = rect(m, x0 + 0.6, x1 - 0.6, y0 + 0.6, y1 - 0.6)
    flm = fl[:, :, None] & (np.arange(m.sz) == z0)[None, None, :]
    m.g[flm] = V.M["deck2"]
    xc = (x0 + x1) / 2.0
    for yy in np.arange(y0 + 1.5, y1 - 1, 2.0):
        for xx in (x0 + 1.5, x1 - 1.5):
            K.v(m, xx, yy, z0, "green_glow" if rng.random() < 0.5 else "green_glow_dim")
    if craft:
        # parked little fighter, nose toward the open end
        yc = (y0 + y1) / 2.0 + s * ln * 0.18
        for zz in (z0 + 1,):
            for dy in range(-2, 3):
                hw = 1.5 if abs(dy) < 2 else 0.5
                for dx in np.arange(-hw, hw + 0.1, 1.0):
                    K.v(m, xc + dx, yc + dy * s, zz, "olive" if abs(dx) < 1 else "ochre")
            K.v(m, xc, yc + 2 * s, zz + 1, "green_glow_dim")
            K.v(m, xc, yc - 2 * s, zz, "green_glow")
    if anchor:
        m.anchor("bays", xc, y1 if s > 0 else y0)


def hopper(m, x0, x1, y0, y1, z0, z1, seed=0):
    """Open-topped scrap hopper: hazard-banded walls, heaped scrap inside
    and a chute lip at the front."""
    rng = np.random.default_rng(seed)
    blk(m, x0, x1, y0, y1, z0, z1, "ochre2")
    blk(m, x0 + 1, x1 - 1, y0 + 1, y1 - 1, z0 + 1, z1, "empty")
    x, y = m.xy()
    r = rect(m, x0, x1, y0, y1)
    m.paint_top(H.ring(r) & (np.mod(np.floor(x + m.cx) + np.floor(y + m.cy), 4) < 2), "hazard")
    m.paint_top(H.ring(r) & (np.mod(np.floor(x + m.cx) + np.floor(y + m.cy), 4) >= 2), "hazard_k")
    H.walls(m, x0, x1, lambda xx, z: "rusty" if z % 3 == 0 else ("hazard_k" if int(xx) % 4 == 0 else None),
            only=("ochre2",))
    # heaped scrap: higher in the middle
    xc, yc = (x0 + x1) / 2.0, (y0 + y1) / 2.0
    inner = rect(m, x0 + 1, x1 - 1, y0 + 1, y1 - 1)
    d = np.hypot((x - xc) / ((x1 - x0) / 2.0), (y - yc) / ((y1 - y0) / 2.0))
    mats = ["rusty", "rust2", "ochre2", "gunmetal", "steel2", "olive2", "hazard_k", "olive", "copper"]
    ii, jj = np.nonzero(inner)
    for i, j in zip(ii, jj):
        top = z0 + 1 + int((z1 - z0 - 1) * (1.05 - d[i, j] * 0.7) + rng.integers(-1, 2))
        top = min(top, z1)
        for k in range(z0 + 1, top):
            m.g[i, j, k] = V.M[mats[int(rng.integers(len(mats)))]]
    # a few girders sticking out
    for _ in range(3):
        a = rng.uniform(0, np.pi)
        L = rng.uniform(2, 4)
        rod(m, (xc, yc, z1 - 1), (xc + np.cos(a) * L, yc + np.sin(a) * L, z1 + 1.5), 0.5, "steel2")


def junk_pile(m, xc, yc, rx, ry, z0, hmax, seed=0, girders=3):
    """Scrapyard heap: a mound of random scrap columns (rust, ochre, olive,
    gunmetal, the odd container colour) with girders sticking out and a
    couple of green lamps."""
    rng = np.random.default_rng(seed)
    x, y = m.xy()
    d = np.hypot((x - xc) / rx, (y - yc) / ry)
    mats = ["rusty", "rust2", "ochre2", "gunmetal", "steel2", "olive2", "hazard_k", "olive",
            "ochre", "red2", "blue2", "gunmetal2"]
    # chunky lumps: pick a material per 2x2 cell
    ii, jj = np.nonzero(d < 1.0)
    for i, j in zip(ii, jj):
        rng2 = np.random.default_rng(seed * 1000 + (i // 2) * 97 + (j // 2) * 13)
        mat = mats[int(rng2.integers(len(mats)))]
        h = int(hmax * (1 - d[i, j] ** 1.6) + rng2.integers(-1, 2) + rng.integers(0, 2))
        for k in range(z0, min(z0 + max(h, 1), m.sz)):
            if m.g[i, j, k] == 0:
                m.g[i, j, k] = V.M[mat]
    for _ in range(girders):
        a = rng.uniform(0, 2 * np.pi)
        L = rng.uniform(0.5, 0.9)
        p0 = (xc + np.cos(a) * rx * 0.2, yc + np.sin(a) * ry * 0.2, z0 + hmax * 0.6)
        p1 = (xc + np.cos(a) * rx * L, yc + np.sin(a) * ry * L, z0 + hmax + rng.uniform(1, 3))
        rod(m, p0, p1, 0.6, "ochre" if rng.random() < 0.5 else "rusty")
    for _ in range(2):
        a = rng.uniform(0, 2 * np.pi)
        K.paint(m, xc + np.cos(a) * rx * 0.4, yc + np.sin(a) * ry * 0.4, "green_glow")


# ------------------------------------------------------------------ hull frames


def ribs(m, x0, x1, yc, zk, W, Hh, step=3, mat="rusty", alt="ochre2", sparks=(), seed=0):
    """Skeleton of an unfinished hull: a keel along x at layer zk, U-shaped
    frames every `step` voxels (half width W, height Hh) and three stringers
    (top edges + bilge). Hot welding sparks at the given x positions."""
    rng = np.random.default_rng(seed)
    blk(m, x0, x1, yc - 1, yc + 1, zk, zk + 2, "gunmetal")
    x, y, z = m._grid()
    k = 0
    for xr in np.arange(x0 + 1, x1, step):
        e = ((y - yc) / W) ** 2 + ((z - zk - Hh) / Hh) ** 2
        mask = (np.abs(x - xr - 0.5) < 0.6) & (e <= 1.0) & (e >= 0.62) & (z <= zk + Hh + 0.5)
        m.fill(mask, mat if k % 2 == 0 else alt)
        k += 1
    for s in (1, -1):
        blk(m, x0, x1, yc + s * W - 1 if s > 0 else yc - W, yc + W if s > 0 else yc - W + 1,
            zk + Hh - 1, zk + Hh + 1, "ochre")
        yb = yc + s * W * 0.72
        blk(m, x0, x1, yb - 0.5, yb + 0.5, zk + int(Hh * 0.3), zk + int(Hh * 0.3) + 1, "rust2")
    for xs in sparks:
        s = 1 if rng.random() < 0.5 else -1
        K.v(m, xs, yc + s * (W - 0.5), zk + Hh + 1, "plasma")
        K.v(m, xs + 1, yc + s * (W - 0.5), zk + Hh + 1, "green_glow_dim")
        m.anchor("sparks", xs, yc + s * (W - 0.5))


def cradle(m, x, yc, z0, zt, W, mat="ochre"):
    """V-shaped cradle support across y at x: two struts from the deck
    out at +-W rising to a padded saddle (hazard banded) at layer zt."""
    for s in (1, -1):
        rod(m, (x, yc + s * W, z0), (x, yc + s * W * 0.55, zt), 0.9, mat)
        rod(m, (x, yc + s * W * 0.55, zt), (x, yc + s * W * 0.15, zt - 2), 0.8, "rusty")
        blk(m, x - 1.5, x + 1.5, yc + s * W - 1.5, yc + s * W + 1.5, z0, z0 + 1, "gunmetal")
        K.v(m, x, yc + s * W * 0.55, zt + 1, "hazard")
    blk(m, x - 0.5, x + 0.5, yc - W, yc + W, z0, z0 + 1, "hazard_k")


def gantry(m, x, y0, y1, z0, zt, hook_y, cable=6, seed=0):
    """Gantry crane across y at x: two lattice towers (ochre / dark), a
    hazard-banded bridge girder on top, a trolley and a hanging hook."""
    for yy in (y0, y1):
        for k in range(z0, zt):
            for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1)):
                mat = "ochre" if (k + dx + dy) % 3 else "ochre2"
                if k % 4 == 0 and (dx + dy) == 1:
                    mat = "dark"
                K.v(m, x - 0.5 + dx, yy - 0.5 + dy, k, mat)
        blk(m, x - 2, x + 2, yy - 2, yy + 2, z0, z0 + 2, "rusty")
        K.v(m, x - 1.5, yy - 1.5, z0 + 2, "green_glow")
    ya, yb = min(y0, y1) - 1, max(y0, y1) + 2
    blk(m, x - 1.5, x + 2.5, ya, yb, zt, zt + 2, "ochre")
    j0 = int(np.floor(ya + m.cy))
    for j in range(j0, int(np.floor(yb + m.cy))):
        if (j - j0) % 4 < 2:
            K.v(m, x - 1, j + 0.5 - m.cy, zt + 1, "hazard_k")
            K.v(m, x + 2, j + 0.5 - m.cy, zt + 1, "hazard_k")
        if (j - j0) % 3 == 0:
            K.v(m, x + 0.5, j + 0.5 - m.cy, zt, "dark")
    blk(m, x - 2, x + 3, hook_y - 2, hook_y + 2, zt + 2, zt + 4, "rusty")
    K.v(m, x + 0.5, hook_y, zt + 4, "green_glow")
    for k in range(1, cable):
        K.v(m, x + 0.5, hook_y, zt - k, "steel2" if k % 2 else "dark")
    zb = zt - cable
    blk(m, x - 0.5, x + 1.5, hook_y - 1, hook_y + 1, zb - 1, zb + 1, "hazard")
    K.v(m, x + 0.5, hook_y, zb - 2, "steel2")
