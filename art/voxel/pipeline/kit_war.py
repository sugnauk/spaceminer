"""Warship kit for the player-faction warships (warships.py, concept sheet
factions_a): boxy twin-barrel turrets, long main cannons with hot muzzles,
segmented white / gunmetal armour runs, blue and amber lit ports, the orange
lattice gantry and small parked craft. Built on kit_hulls / kit_hulls_t45.

Coordinates and edge conventions as in kit_hulls: centred voxel coords,
x forward, y port, z up; box helpers take cell *edges*, z0..z1 = [z0, z1).
"""
import numpy as np

import voxlib as V
import kit_ships as K
import kit_hulls as H
import kit_hulls_t45 as C
from kit_hulls import blk, rect


def rot_pts(pts, xc, yc, ang):
    ca, sa = np.cos(ang), np.sin(ang)
    return [(xc + u * ca - v * sa, yc + u * sa + v * ca) for (u, v) in pts]


def local_uv(m, xc, yc, ang):
    x, y = m.xy()
    ca, sa = np.cos(ang), np.sin(ang)
    return (x - xc) * ca + (y - yc) * sa, -(x - xc) * sa + (y - yc) * ca


# ----------------------------------------------------------------- turret


def wturret(m, xc, yc, z0, w=6, l=7, h=3, barrel=8, angle=0.0, gap=1.0, thick=False,
            stripe=True, base=True, tip="dark", barrel_mat="gunmetal"):
    """Boxy warship turret (concept factions_a): gunmetal slewing ring, a
    white housing with a chamfered, stepped-down front, gunmetal rear block,
    an orange side stripe, a blue sensor eye and twin steel barrels with
    gunmetal collars. Returns the barrel tips [(x, y), ...]."""
    ca, sa = np.cos(angle), np.sin(angle)
    if base:
        m.cylinder((xc, yc, z0), max(w, l) * 0.5 + 0.2, 1.0, "z", "gunmetal")
        m.cylinder((xc, yc, z0), max(w, l) * 0.5 - 0.8, 1.0, "z", "gunmetal2")
    hw, hl = w / 2.0, l / 2.0
    pts = [(-hl, -hw), (hl - 1.5, -hw), (hl, -hw + 1.5), (hl, hw - 1.5), (hl - 1.5, hw), (-hl, hw)]
    hm = C.poly2d(m, rot_pts(pts, xc, yc, angle))
    C.layers(m, hm, z0 + 1, z0 + h, "gunmetal")
    C.layers(m, hm, z0 + h, z0 + 1 + h, "white")
    u, v = local_uv(m, xc, yc, angle)
    m.fill(H.ring(hm)[:, :, None] & (np.arange(m.sz) == z0 + 1)[None, None, :], "gunmetal2", only_solid=True)
    # stepped front, gunmetal rear block, seams
    K.cut_above(m, hm & (u > hl - 2.0), z0 + h)
    m.paint_top(hm & (u > hl - 2.0), "white2")
    rear = hm & (u < -hl + 1.6)
    K.raise_top(m, rear & (np.abs(v) < hw - 0.8), "gunmetal")
    m.paint_top(rear, "gunmetal")
    m.paint_top(hm & (np.abs(u + 0.3) < 0.5) & (np.abs(v) < hw - 0.7), "white2")
    if stripe:
        m.paint_top(hm & (v > hw - 1.6) & (u > -hl + 1.5) & (u < hl - 1.5), "orange")
        m.paint_top(hm & (v > hw - 1.6) & (u > -hl + 1.5) & (u < hl - 1.5) & (np.abs(u) < 0.5), "orange2")
    # sensor eye
    K.paint(m, xc + ca * (hl - 2.5) - sa * (-hw + 1.5), yc + sa * (hl - 2.5) + ca * (-hw + 1.5), "lamp_blue")
    # hatch on top
    K.paint(m, xc - ca * 1.5, yc - sa * 1.5, "dark")
    zb = z0 + 2
    tips = []
    offs = (-gap, gap) if gap else (0.0,)
    for o in offs:
        px, py = -sa * o, ca * o
        x0, y0 = xc + ca * (hl - 1.5) + px, yc + sa * (hl - 1.5) + py
        x1, y1 = xc + ca * (hl + barrel) + px, yc + sa * (hl + barrel) + py
        zt = zb + (1 if thick else 0)
        K.line(m, [(x0, y0), (x1, y1)], zt, barrel_mat, thick=1 if thick else 0)
        for d in (0.5, 1.5):
            K.v(m, xc + ca * (hl + d) + px, yc + sa * (hl + d) + py, zt, "steel")
        K.v(m, x1 - ca * 1.0, y1 - sa * 1.0, zt, "steel2")
        K.v(m, x1, y1, zt, tip)
        if thick:
            K.v(m, x1, y1, zt - 1, tip)
        tips.append((x1 + ca * 0.5, y1 + sa * 0.5))
    return tips


# ----------------------------------------------------------------- cannon


def cannon(m, x0, x1, y, zc, r=2.0, rings=4, sleeve=4, flash=0):
    """Long main gun along +x from x0 to x1: thick gunmetal sleeve at the
    breech, a steel barrel with gunmetal rings, a slotted muzzle brake and
    a white-hot bore in an orange glow ring (the concept's muzzle flash).
    Returns the tip x."""
    L = float(x1 - x0)
    m.cylinder((x0, y, zc), r + 0.9, float(sleeve), "x", "gunmetal")
    m.cylinder((x0 + sleeve - 1, y, zc), r + 1.1, 1.0, "x", "gunmetal2")
    m.cylinder((x0 + sleeve, y, zc), r, L - sleeve, "x", "steel")
    for xr in np.arange(x0 + sleeve + 2, x1 - 5, rings):
        m.cylinder((xr, y, zc), r + 0.45, 1.0, "x", "gunmetal2")
    m.cylinder((x1 - 4, y, zc), r + 0.8, 3.0, "x", "gunmetal")
    xg, yg, zg = m._grid()
    slot = (xg > x1 - 3.5) & (xg < x1 - 2) & (np.abs(zg - zc - r - 0.3) < 1.0) & (np.abs(yg - y) < r)
    m.fill(slot, "dark", only_solid=True)
    m.cylinder((x1 - 1, y, zc), r + 0.3, 1.0, "x", "orange")
    m.cylinder((x1 - 1, y, zc), r - 0.4, 1.0, "x", "furnace")
    m.cylinder((x1 - 1, y, zc), max(r - 1.2, 0.6), 1.0, "x", "plasma")
    if flash:
        # short muzzle flash: a hot plasma core and an orange flare ahead
        m.cylinder((x1, y, zc), max(r - 0.8, 0.7), float(flash), "x", "laser", r2=0.4)
        m.cylinder((x1, y, zc), 0.6, 1.0, "x", "furnace")
    return x1 + (flash or 0)


# ----------------------------------------------------------- armour runs


def lit_ports(m, x0, x1, row, only=("gunmetal2",), step=2, seed=0, blue=0.6, sides=(1, -1)):
    """Row of lit ports on the side walls, a mix of blue (engine glow) and
    amber, as on the concept's dark hull sections."""
    rng = np.random.default_rng(seed)
    memo = {}

    def fn(x, z):
        c = int(np.floor(x))
        if z != row or c % step:
            return None
        if c not in memo:
            memo[c] = rng.random()
        r = memo[c]
        if r < blue * 0.85:
            return "lamp_blue" if r < blue * 0.2 else "engine_dim"
        if r < 0.85:
            return "window" if r < blue + 0.08 else "window_dim"
        return "dark"
    H.walls(m, x0, x1, fn, only=only, sides=sides)


def top_ports(m, mask, seed=0, density=0.35, step=2):
    """Scatter lit ports on the top of a (dark) masked area."""
    rng = np.random.default_rng(seed)
    x, y = m.xy()
    cand = mask & H.grid_mod(m, "x", step)
    for (i, j) in zip(*np.nonzero(cand)):
        r = rng.random()
        if r < density:
            K.paint(m, i + 0.5 - m.cx, j + 0.5 - m.cy, "engine_dim" if r < density * 0.6 else "window_dim")


def plate_run(m, segs, y0, y1, z0, z1, seed=0):
    """Segmented armour along x: segs = [(x0, x1, mat), ...] with mat white /
    orange / gunmetal. White and orange blocks get the stepped bevel; the
    orange ones a white2 seam; gunmetal ones lit ports on top."""
    for k, (a, b, mat) in enumerate(segs):
        if mat == "gunmetal":
            H.armour(m, a, b, y0, y1, z0, z1, mat="gunmetal", trim="gunmetal2", under=None)
            top_ports(m, rect(m, a + 1, b - 1, y0 + 1, y1 - 1), seed=seed + k, density=0.25)
        elif mat == "orange":
            H.armour(m, a, b, y0, y1, z0, z1, mat="orange", trim="orange2", under=None)
        else:
            H.armour(m, a, b, y0, y1, z0, z1, mat=mat, trim="white2", under=None)


def chamfer(m, mask, x_from, slope, z_keep, side_y=None):
    """Cut columns forward of a diagonal (x - x_from > (|y| - side_y) * slope)
    above layer z_keep."""
    x, y = m.xy()
    c = (x > x_from) if side_y is None else (x - x_from > (side_y - np.abs(y)) * slope)
    K.cut_above(m, mask & c, z_keep)


# ----------------------------------------------------------------- gantry


def gantry(m, x0, x1, s, y_in, y_out, z0, z1, reach=4):
    """Orange lattice gantry on side s (concept carrier): two square posts
    outboard from z0 to z1, X-braced lattice between them in the outer
    plane, a top truss, and cross arms reaching `reach` voxels in over the
    hull. Edges in cells; y_in < y_out are +y magnitudes."""
    ya, yb = (y_in, y_out) if s > 0 else (-y_out, -y_in)
    yo = (y_out - 1.5) * s
    for px in (x0, x1 - 2):
        blk(m, px, px + 2, *(sorted((y_out * s, (y_out - 2) * s))), z0, z1, "orange")
        K.v(m, px + 0.5, yo, z1 - 1, "orange2")
    # X lattice in the outer plane (y = yo and yo inward one)
    n = 24
    for t in np.linspace(0, 1, n * 2):
        for (ax, az, bx, bz) in ((x0 + 2, z0 + 1, x1 - 2, z1 - 2), (x0 + 2, z1 - 2, x1 - 2, z0 + 1)):
            xx = ax + (bx - ax) * t
            zz = az + (bz - az) * t
            K.v(m, xx, yo, int(zz), "orange")
    for zz in (z0 + 1, (z0 + z1) // 2):
        for xx in np.arange(x0 + 2, x1 - 2, 0.5):
            K.v(m, xx, yo, zz, "orange2")
    # top truss and cross arms over the hull
    blk(m, x0, x1, *(sorted((y_out * s, (y_out - 2) * s))), z1 - 1, z1 + 1, "orange")
    for px in (x0, x1 - 2):
        blk(m, px, px + 2, *(sorted(((y_in - reach) * s, y_out * s))), z1, z1 + 1, "orange")
        K.v(m, px + 0.5, (y_in - reach + 0.5) * s, z1 + 1, "lamp_amber")
    m.paint_top(rect(m, x0, x1, *(sorted((y_out * s, (y_out - 2) * s)))) & H.grid_mod(m, "x", 2), "orange2")
    # hook block hanging from the middle
    xm = (x0 + x1) / 2.0
    for k in range(z1 - 1, z1 - 6, -1):
        K.v(m, xm, yo, k, "steel2")
    K.v(m, xm, yo, z1 - 6, "hazard")


def parked_craft(m, xc, yc, z, ang=0.0):
    """Tiny parked fighter on a deck: white body, orange stripe, dark canopy,
    swept wings."""
    ca, sa = np.cos(ang), np.sin(ang)

    def p(u, v, k, mat):
        K.v(m, xc + u * ca - v * sa, yc + u * sa + v * ca, z + k, mat)
    for u in (-1, 0, 1, 2):
        p(u, 0, 0, "white")
    p(2, 0, 0, "orange")
    p(1, 0, 1, "glass")
    for u, v in ((-1, 1), (-1, -1), (0, 1), (0, -1), (-1, 2), (-1, -2)):
        p(u, v, 0, "white2")
    p(-2, 0, 0, "engine_dim")


def deck_edge(m, mask, z_raise=1, period=3):
    """Raised deck lip in alternating orange / white blocks."""
    K.raise_top(m, mask, "white", z_raise)
    x, y = m.xy()
    m.paint_top(mask & (np.mod(np.floor(x + m.cx), period * 2) < period), "orange")


def plate_detail(m, mask, seed=0, density=0.05, mats=("dark", "gunmetal", "white2", "white2", "steel2", "gunmetal2")):
    """Sprinkle small panel marks (1x2, 2x1, 2x2, 3x1 rectangles) over the
    top of a masked armour area: the concept's busy, panelled plates."""
    rng = np.random.default_rng(seed)
    x, y = m.xy()
    shapes = ((1, 2), (2, 1), (2, 2), (3, 1), (1, 3), (1, 1))
    for (i, j) in zip(*np.nonzero(mask)):
        if rng.random() >= density:
            continue
        w, l = shapes[rng.integers(len(shapes))]
        mat = mats[rng.integers(len(mats))]
        sub = np.zeros_like(mask)
        sub[i:i + w, j:j + l] = True
        m.paint_top(sub & mask, mat)


def engine_glow(m, x0, x1, y0, y1, step=2):
    """Blue glow grille on top of an engine block (concept rear glow)."""
    r = rect(m, x0, x1, y0, y1)
    K.cut_above(m, r & H.grid_mod(m, "y", step), m.heights().max())
    m.paint_top(r & H.grid_mod(m, "y", step), "engine_dim")
    m.paint_top(r & ~H.grid_mod(m, "y", step), "gunmetal2")


def wall_detail(m, x0, x1, seed=0, only=("white",), density=0.12, z0=2, sides=(1, -1)):
    """Panel marks on the side walls: short dark / gunmetal / white2 slabs
    (2-3 cells wide, 1-2 layers tall) seeded per block."""
    rng = np.random.default_rng(seed)
    memo = {}

    def fn(x, z):
        c = int(np.floor(x))
        key = (c // 3, z // 2)
        if key not in memo:
            r = rng.random()
            memo[key] = None if r > density else ("dark", "gunmetal", "white2", "gunmetal2")[int(r / density * 4) % 4]
        if z < z0:
            return None
        return memo[key]
    H.walls(m, x0, x1, fn, only=only, sides=sides)
