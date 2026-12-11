"""Extra hull kit for the tier 1-3 player hulls (hulls_t13.py), on top of
kit_hulls: 3D struts and booms, parked mini drones, launch rails, vertical
radiator fin banks, a glowing heat core, flat collector rings, capacitor
coils, antenna masts, hangar bays and side docking collars.

Coordinates follow kit_hulls: centred voxel coords, x forward, y port, z up;
`blk` / `rect` take cell edges.
"""
import numpy as np

import voxlib as V
import kit_ships as K
import kit_hulls as H
from kit_hulls import blk, rect


def sym(s, a, b):
    """Span a..b on the +y side mirrored to side s (+1 port, -1 starboard)."""
    return (a, b) if s > 0 else (-b, -a)


def nav_lamps(m, xp, yp, xt, yt, zt=None):
    """Red port / green starboard lamps at (xp, +-yp) and a white tail lamp
    (anchors in that order, as the game expects)."""
    for s, core, dim in ((1, "lamp_red", "lamp_red_dim"), (-1, "lamp_green", "lamp_green_dim")):
        K.stack(m, xp, yp * s, "steel")
        K.glow(m, xp, yp * s, core, dim)
        m.anchor("lights", xp, yp * s)
    if zt is None:
        K.stack(m, xt, yt, "lamp_white")
    else:
        K.v(m, xt, yt, zt, "lamp_white")
    m.anchor("lights", xt, yt)


def cargo_points(m, pts):
    for (px, py) in pts:
        m.anchor("cargo", px, py)


def strut(m, p0, p1, r, mat, **kw):
    """Round 3D strut (capsule) between centred points p0 and p1."""
    x, y, z = m._grid()
    p0 = np.array(p0, float)
    d = np.array(p1, float) - p0
    L2 = max(float(d @ d), 1e-6)
    t = np.clip(((x - p0[0]) * d[0] + (y - p0[1]) * d[1] + (z - p0[2]) * d[2]) / L2, 0, 1)
    dd = (x - p0[0] - t * d[0]) ** 2 + (y - p0[1] - t * d[1]) ** 2 + (z - p0[2] - t * d[2]) ** 2
    return m.fill(dd <= r * r, mat, **kw)


def paste(m, sub, xc, yc, z0, flip_x=False):
    """Paste the solid voxels of a small model centred at (xc, yc), its
    layer 0 on layer z0 (flip_x turns it to face -x)."""
    g = sub.g[::-1] if flip_x else sub.g
    i0 = int(np.floor(xc - sub.sx / 2.0 + m.cx + 0.5))
    j0 = int(np.floor(yc - sub.sy / 2.0 + m.cy + 0.5))
    ii, jj, kk = np.nonzero(g)
    ti, tj, tk = ii + i0, jj + j0, kk + z0
    ok = (ti >= 0) & (ti < m.sx) & (tj >= 0) & (tj < m.sy) & (tk >= 0) & (tk < m.sz)
    m.g[ti[ok], tj[ok], tk[ok]] = g[ii[ok], jj[ok], kk[ok]]


def mini_drone(m, xc, yc, z0, accent="orange", facing=1):
    """Parked 8 x 6 mini drone on layer z0, facing +x (facing=-1: -x):
    gunmetal skids, white shell with side pods, a livery panel, blue
    thruster glow at the tail, a sensor eye and a small laser nub."""
    d = V.Model(10, 8, 6)
    blk(d, -4, 3, -3, -2, 0, 1, "gunmetal2")                 # skids
    blk(d, -4, 3, 2, 3, 0, 1, "gunmetal2")
    blk(d, -3, 3, -2, 2, 0, 1, "gunmetal")
    blk(d, -4, 3, -2, 2, 1, 4, "white")
    blk(d, -3, 2, -3, 3, 1, 3, "white2")                     # side pods
    d.paint_top(rect(d, -1, 2, -2, 2), accent)
    d.paint_top(rect(d, -3, -1, -1, 1), "gunmetal2")
    for py in (-1.5, 1.5):
        K.v(d, -4.5, py, 2, "engine")
        K.v(d, -3.5, py, 3, "engine_dim")
    blk(d, 3, 4, -1, 1, 1, 3, "gunmetal")
    K.v(d, 3.5, 0.5, 2, "lamp_blue")
    K.v(d, 3.5, -0.5, 1, "laser")
    K.v(d, 4.5, -0.5, 1, "steel")
    K.v(d, -2.5, 2.5, 3, "lamp_amber")
    paste(m, d, xc, yc, z0, flip_x=facing < 0)


def launch_rail(m, x0, x1, y, z, glow_step=3):
    """Twin steel launch rail along x at layer z with cyan guide lights and
    hazard-striped stops at both ends."""
    for dy in (-2.5, 2.5):
        blk(m, x0, x1, y + dy - 0.5, y + dy + 0.5, z, z + 1, "steel")
        if glow_step:
            for xx in np.arange(x0 + 1.5, x1 - 1, glow_step):
                K.v(m, xx, y + dy, z, "tractor_dim")
        K.v(m, x1 - 1.5, y + dy, z, "tractor")
    blk(m, x0, x0 + 1, y - 3, y + 3, z, z + 1, "hazard")
    blk(m, x1 - 1, x1, y - 3, y + 3, z, z + 1, "hazard_k")
    for k, xx in enumerate((x0 + 0.5, x1 - 0.5)):
        for dy in np.arange(-2.5, 3, 1):
            K.v(m, xx, y + dy, z, "hazard" if (int(dy + 2.5) + k) % 2 else "hazard_k")


def fin_bank(m, x0, x1, y0, y1, z0, z1, pitch=2, frame="orange", fin="radiator",
             root="ember", hot="furnace", seed=0):
    """Vertical radiator fin bank: thin fins (1 voxel in x, y0..y1 wide)
    every `pitch` cells standing on a frame, ember glow between the roots
    and a couple of hotter cells. Fins taper by one layer at the outer edge."""
    rng = np.random.default_rng(seed)
    blk(m, x0, x1, y0, y1, z0, z0 + 1, "gunmetal2")
    blk(m, x0, x1, y0, y1, z0 + 1, z0 + 2, root)                         # glowing bed
    out = 1 if (y0 + y1) > 0 else -1
    yo0, yo1 = (y1 - 1, y1) if out > 0 else (y0, y0 + 1)
    for xx in np.arange(x0 + 1.5, x1 - 1, pitch):
        blk(m, xx - 0.5, xx + 0.5, y0, y1, z0 + 1, z1, fin)
        K.cut_above(m, rect(m, xx - 0.5, xx + 0.5, yo0, yo1), z1 - 1)
        m.paint_top(rect(m, xx - 0.5, xx + 0.5, y0, y1) & H.grid_mod(m, "y", 3), "steel")
    # glowing gaps (top of the bed seen between the fins)
    x, y = m.xy()
    bed = rect(m, x0 + 1, x1 - 1, y0 + 0.5, y1 - 0.5) & (m.heights() == z0 + 2)
    for (i, j) in zip(*np.nonzero(bed)):
        if rng.random() < 0.12:
            m.g[i, j, z0 + 1] = V.M[hot]
    # frame ends (chunky, orange) and an outer lip
    for ex in (x0, x1 - 1):
        blk(m, ex, ex + 1, y0, y1, z0, z1 + 1, frame)
        m.paint_top(rect(m, ex, ex + 1, y0, y1) & H.grid_mod(m, "y", 2), "orange2")
    blk(m, x0, x1, yo0, yo1, z0, z0 + 3, frame)
    m.paint_top(rect(m, x0, x1, yo0, yo1) & H.grid_mod(m, "x", 3), "orange2")


def heat_core(m, xc, yc, r, z0, z1):
    """Vertical reactor drum: banded gunmetal / steel shell, white cage
    posts, a grated top over a molten pool with furnace and ember rings."""
    m.cylinder((xc, yc, z0), r, z1 - z0, "z", "gunmetal")
    for zb in range(z0 + 1, z1 - 1, 3):
        m.cylinder((xc, yc, zb), r + 0.5, 1.0, "z", "steel2")
    m.cylinder((xc, yc, z1 - 1), r + 0.6, 1.0, "z", "steel")
    x, y = m.xy()
    rr = np.hypot(x - xc, y - yc)
    a = np.arctan2(y - yc, x - xc)
    for k in range(8):
        ang = k * np.pi / 4 + np.pi / 8
        px, py = xc + (r + 0.4) * np.cos(ang), yc + (r + 0.4) * np.sin(ang)
        for z in range(z0, z1 + 1):
            K.v(m, px, py, z, "white" if z < z1 else "white2")
    pool = rr < r - 1.0
    K.cut_above(m, pool, z1 - 1)
    m.paint_top(pool, "ember")
    m.paint_top(rr < r - 2.0, "furnace")
    m.paint_top(rr < r - 3.4, "molten")
    # grate bars across the pool
    bars = pool & ((np.abs(x - xc) < 0.5) | (np.abs(y - yc) < 0.5))
    K.raise_top(m, bars & (rr > 1.2), "gunmetal2")
    m.paint_top((rr < r - 0.4) & (rr >= r - 1.0), "dark")
    return rr


def flat_ring(m, xc, yc, ro, ri, z0, z1, mat="white", seg="gunmetal", nseg=12, glow=True):
    """Flat collector ring (torus-ish band in the xy plane) between radii ri
    and ro, layers z0..z1-1: armour segments split by gunmetal joints,
    stepped-down outer rim, cyan emitter band on the inner face and hot
    emitter nodes around it."""
    x, y, z = m._grid()
    rr = np.hypot(x - xc, y - yc)
    a = np.arctan2(y - yc, x - xc)
    band = (rr <= ro) & (rr >= ri) & (z >= z0) & (z <= z1)
    m.fill(band, mat)
    joint = np.mod(np.floor((a + np.pi) / (2 * np.pi / nseg) * 4), 4) == 0
    m.fill(band & joint, seg)
    x2, y2 = m.xy()
    rr2 = np.hypot(x2 - xc, y2 - yc)
    a2 = np.arctan2(y2 - yc, x2 - xc)
    outer = (rr2 <= ro) & (rr2 > ro - 1.1)
    K.cut_above(m, outer, int(z1) - 1)
    m.paint_top(outer, "white2")
    if glow:
        inner = (rr2 >= ri) & (rr2 < ri + 1.1)
        m.paint_top(inner, "tractor_dim")
        mid = (rr2 >= ri + 1.1) & (rr2 < ro - 1.1)
        m.paint_top(mid & (np.mod(np.floor((a2 + np.pi) / (2 * np.pi / nseg) * 4), 4) == 2), "steel2")
        for k in range(nseg):
            ang = (k + 0.5) * 2 * np.pi / nseg - np.pi
            K.paint(m, xc + (ri + 0.5) * np.cos(ang), yc + (ri + 0.5) * np.sin(ang), "tractor")
        # inner wall glows on the side faces too
        inner3 = (rr >= ri) & (rr < ri + 1.0) & (z >= z0) & (z <= z1 - 2)
        m.fill(inner3, "tractor_dim", only_solid=True)
    return rr2


def coil(m, x0, x1, y, zc, r, pitch=2, core="tractor", dim="tractor_dim", band="teal2"):
    """Capacitor coil stack along x: alternating glowing rings and dark /
    teal bands around a barrel of radius r - 1."""
    m.cylinder((x0, y, zc), r - 0.6, x1 - x0, "x", "gunmetal2")
    k = 0
    for xx in np.arange(x0, x1, pitch):
        m.cylinder((xx, y, zc), r + 0.2, 1.0, "x", dim if k % 2 == 0 else band)
        k += 1
    x, yy = m.xy()
    for xx in np.arange(x0, x1, pitch * 2):
        K.paint(m, xx + 0.5, y, core)


def antenna(m, x, y, z0, h, lamp="lamp_red", mat="steel", bars=()):
    """Thin whip antenna with optional crossbars and a lamp tip."""
    return H.mast(m, x, y, z0, h, lamp=lamp, bars=bars, mat=mat)


def dish_big(m, x, y, z, r=3.0, mat="white", rim="white2", core="dark", mast="steel", tilt=0.0):
    """Larger upturned sensor dish on a short pylon: a shallow bowl (rim one
    layer above the centre), dark centre, a feed horn on top."""
    K.v(m, x, y, z, mast)
    K.v(m, x, y, z + 1, mast)
    xg, yg, zg = m._grid()
    rr = np.hypot(xg - x, yg - y)
    lift = (rr / r) ** 2 * 1.6 + tilt * (xg - x) / r
    bowl = (rr <= r) & (zg >= z + 2 + lift) & (zg <= z + 3.0 + lift)
    m.fill(bowl, mat)
    xx, yy = m.xy()
    r2 = np.hypot(xx - x, yy - y)
    m.paint_top((r2 <= r) & (r2 > r - 1.0), rim)
    m.paint_top(r2 < 1.2, core)
    K.v(m, x, y, z + 3, "steel")
    K.v(m, x, y, z + 4, "lamp_blue")


def hangar(m, x0, x1, y0, y1, z0, z1, s, bays=2, seed=0):
    """Side drone hangar: white armour shell with an open top hatch per bay
    (dark well, lit floor ring, docked drone), orange door leaves folded
    back at both ends, hazard lip and a lit bay mouth on the outboard wall."""
    H.armour(m, x0, x1, y0, y1, z0, z1)
    bw = (x1 - x0) / bays
    centres = []
    for b in range(bays):
        bx0 = x0 + b * bw + 2
        bx1 = x0 + (b + 1) * bw - 2
        hy0, hy1 = (y0 + 1, y1 - 1)
        well = rect(m, bx0, bx1, hy0, hy1)
        K.cut_above(m, well, z0 + 3)
        m.paint_top(well, "window_dim")
        m.paint_top(well & ~H.ring(well), "deck2")
        xc, yc = (bx0 + bx1) / 2, (hy0 + hy1) / 2
        mini_drone(m, xc, yc, z0 + 3, accent="orange" if b % 2 == 0 else "teal")
        # door leaves folded up at both ends of the hatch
        for dx0 in (bx0 - 2, bx1):
            blk(m, dx0, dx0 + 2, hy0, hy1, z1, z1 + 1, "orange")
            m.paint_top(rect(m, dx0, dx0 + 2, hy0, hy1) & H.grid_mod(m, "y", 2), "orange2")
        # outboard bay mouth on the side wall: dark opening, lit sill
        def mouth(xx, z, bx0=bx0, bx1=bx1):
            if not (bx0 < xx < bx1):
                return None
            if z == z0 + 2:
                return "window_dim"
            if z0 + 3 <= z <= z1 - 3:
                return "dark"
            return None
        H.walls(m, bx0, bx1, mouth, only=("white", "white2", "gunmetal"), sides=(s,))
        centres.append((xc, yc))
    return centres


def dock_collar(m, xc, yc, z0, r=4.6, height=2):
    """Top-facing docking port (as on the Mule): gunmetal collar, steel lip,
    orange / black hazard ring, dark lock, amber lamps."""
    x, y = m.xy()
    rr = np.hypot(x - xc, y - yc)
    K.raise_top(m, rr < r, "gunmetal", height)
    K.raise_top(m, (rr < r) & (rr > r - 1.4), "steel", 1)
    m.paint_top((rr < r - 1.4) & (rr > r - 2.4), "orange")
    m.paint_top((rr <= r - 1.4) & (rr > r - 2.4) & (np.mod(np.floor(np.arctan2(y - yc, x - xc) / 0.5), 2) == 0), "hazard_k")
    m.paint_top(rr <= r - 2.4, "dark")
    m.paint_top(rr <= 1.0, "steel2")
    for a in range(4):
        K.paint(m, xc + r * np.cos(a * np.pi / 2 + 0.78), yc + r * np.sin(a * np.pi / 2 + 0.78), "lamp_amber")


def side_dock(m, x, s, y_wall, zc, r=4.0, depth=3):
    """Side-facing docking collar sticking out of the flank (s = +1 port,
    -1 starboard) at the wall y_wall: a gunmetal drum, steel lip, hazard
    ring face and dark lock. Reads from the 40 degree camera and top."""
    y0 = y_wall if s > 0 else y_wall - depth
    xg, yg, zg = m._grid()
    rr = np.hypot(xg - x, zg - zc)
    shell = (yg * s >= abs(y_wall) - 0.5) & (yg * s <= abs(y_wall) + depth)
    m.fill(shell & (rr <= r), "gunmetal")
    m.fill(shell & (rr <= r + 0.7) & (yg * s >= abs(y_wall) + depth - 1.5), "steel")
    face = (yg * s > abs(y_wall) + depth - 0.6) & (yg * s <= abs(y_wall) + depth + 0.5)
    m.fill(face & (rr <= r + 0.7) & (rr > r - 0.8), "orange")
    ang = np.arctan2(zg - zc, xg - x)
    m.fill(face & (rr <= r + 0.7) & (rr > r - 0.8) & (np.mod(np.floor(ang / 0.5), 2) == 0), "hazard_k")
    m.fill(face & (rr <= r - 0.8), "dark")
    m.fill(face & (rr <= 1.0), "steel2")
    # amber lamps on the lip top
    K.v(m, x - r, s * (abs(y_wall) + depth - 0.5), int(zc), "lamp_amber")
    K.v(m, x + r, s * (abs(y_wall) + depth - 0.5), int(zc), "lamp_amber")


def wing(m, pts, z0, z1, s, mat="white", lead="gunmetal", tip_panel=None):
    """Swept wing plate from a +y polygon (mirrored by s), armour top with
    a white2 trailing seam and gunmetal leading-edge strip."""
    p = [(px, py * s) for (px, py) in pts]
    m.polygon(p, z0, z1, mat)
    return p


def lit_band(m, x0, x1, z, s_list=(1, -1), only=("white",), step=3, seed=0, period_dark=0.15):
    """Row of amber lit ports on the side walls at layer z."""
    rng = np.random.default_rng(seed)
    cells = {}

    def fn(xx, zz):
        if zz != z:
            return None
        c = int(np.floor(xx))
        if c % step:
            return None
        if c not in cells:
            cells[c] = rng.random()
        v = cells[c]
        return "window" if v < 0.2 else ("window_dim" if v < 1 - period_dark else "dark")
    H.walls(m, x0, x1, fn, only=only, sides=s_list)
