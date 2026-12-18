"""Optimus Heavy Industries kit (brand_optimus_a.py): hazard-yellow armour
slabs over worn iron, bolted plates, hydraulic rams, fluted drill cones,
boxy mining laser heads, ore hoppers, radiator banks, salvage claws and
Atlas container racks. See BRANDS.md for the palette.

Coordinates follow kit_hulls: centred voxel coords, x forward, y port, z up;
`blk` / `rect` take cell edges, z0..z1 are layers [z0, z1).
"""
import numpy as np

import voxlib as V
import kit_ships as K
import kit_hulls as H
from kit_hulls import blk, rect
from kit_hulls_t13 import strut

Y, Y2, I, I2 = "opt_yellow", "opt_yellow2", "opt_iron", "opt_iron2"


def sym(s, a, b):
    """Span a..b on the +y side mirrored to side s (+1 port, -1 starboard)."""
    return (a, b) if s > 0 else (-b, -a)


# --------------------------------------------------------------- plating


def pebble(m, c, a_fore, a_aft, b, h, mat, p=2.4, **kw):
    """Rounded pebble / teardrop solid: a superellipsoid centred at c with
    half-length a_fore ahead of c and a_aft behind it, half-width b and
    half-height h. Higher p is boxier; 2 is an ellipsoid."""
    x, y, z = m._grid()
    dx = x - c[0]
    a = np.where(dx > 0, a_fore, a_aft)
    d = np.abs(dx / a) ** p + np.abs((y - c[1]) / b) ** p + np.abs((z - c[2]) / h) ** p
    m.fill(d <= 1.0, mat, **kw)
    return d <= 1.0



def slab(m, x0, x1, y0, y1, z0, z1, mat=Y, trim=Y2, under=I, bevel=True):
    """Chunky armour slab: iron under-layer, bevelled yellow plate."""
    return H.armour(m, x0, x1, y0, y1, z0, z1, mat=mat, trim=trim, bevel=bevel, under=under)


def bolts(m, x0, x1, y0, y1, mat=I2, step=2):
    """Bolt heads around the rim of a plate (top face)."""
    K.rivets(m, x0 + 0.5, y0 + 0.5, x1 - 0.5, y1 - 0.5, mat=mat, step=step)


def plate(m, x0, x1, y0, y1, mat=Y, trim=Y2, raise_=1, bolt=True):
    """Raised bolted plate on whatever is below."""
    r = rect(m, x0, x1, y0, y1)
    K.raise_top(m, r, mat, raise_)
    m.paint_top(H.ring(r), trim)
    if bolt:
        bolts(m, x0, x1, y0, y1, mat=I2, step=3)
    return r


def hazard_band(m, x0, x1, y0, y1, period=2, diag=1):
    K.hazard(m, x0 + 0.5, y0 + 0.5, x1 - 0.5, y1 - 0.5, period=period, diag=diag)


def chevrons(m, x0, x1, y0, y1, yc=0.0, period=2, point=1):
    K.chevrons(m, x0 + 0.5, y0 + 0.5, x1 - 0.5, y1 - 0.5, yc=yc, period=period, point=point)


def grille(m, x0, x1, y0, y1, axis="x"):
    """Sunken louvre grille in iron."""
    K.vent(m, x0 + 0.5, y0 + 0.5, x1 - 0.5, y1 - 0.5, slat=I2, gap="dark", axis=axis)


def walls_opt(m, x0, x1, ztop, z_low=2, seams=5, lit=None, stripe=None, hazard_row=None,
              only=(Y,), seed=0, sides=(1, -1)):
    """Side-wall treatment for yellow hulls: iron skirt low down, panel
    seams, a darker band under the roof edge, optional amber window row,
    an optional repaint stripe and a hazard-striped row."""
    rng = np.random.default_rng(seed)
    memo = {}

    def fn(x, z):
        c = int(np.floor(x))
        if z <= z_low:
            return I2 if c % 2 else I
        if hazard_row is not None and z == hazard_row:
            return "hazard" if (c // 2) % 2 == 0 else "hazard_k"
        if stripe is not None and z == stripe:
            return "orange"
        if lit is not None and z == lit and c % 3 == 0:
            if c not in memo:
                memo[c] = rng.random()
            v = memo[c]
            return "window" if v < 0.2 else ("window_dim" if v < 0.85 else "dark")
        if z == ztop - 2:
            return Y2
        if c % seams == 0:
            return Y2
        if c % seams == 2 and z == z_low + 2:
            return I2
        return None
    H.walls(m, x0, x1, fn, only=only, sides=sides)


def lit_row(m, x0, x1, z, only=(Y, Y2), step=2, seed=0, sides=(1, -1), mat_hi="window",
            mat_lo="window_dim"):
    rng = np.random.default_rng(seed)
    memo = {}

    def fn(x, zz):
        c = int(np.floor(x))
        if zz != z or c % step:
            return None
        if c not in memo:
            memo[c] = rng.random()
        v = memo[c]
        return mat_hi if v < 0.25 else (mat_lo if v < 0.9 else "dark")
    H.walls(m, x0, x1, fn, only=only, sides=sides)


# ------------------------------------------------------------ machinery


def piston(m, p0, p1, r=1.0, split=0.55):
    """Hydraulic ram from p0 (cylinder end) to p1 (rod end): iron barrel,
    steel gland collar, polished pipe rod and iron end lugs."""
    p0 = np.array(p0, float)
    p1 = np.array(p1, float)
    pm = p0 + (p1 - p0) * split
    strut(m, p0, pm, r + 0.45, I2)
    strut(m, pm, p1, max(r * 0.7, 0.75), "pipe")
    strut(m, pm - (p1 - p0) * 0.04, pm + (p1 - p0) * 0.03, r + 0.75, "steel")
    strut(m, p0, p0, r + 0.9, I)
    strut(m, p1, p1, r + 0.7, I)


def hose(m, pts, z, mat="pipe", clamp=I2, every=4):
    """Hydraulic hose run at layer z with clamps."""
    K.line(m, pts, z, mat)
    k = 0
    for (x0, y0), (x1, y1) in zip(pts[:-1], pts[1:]):
        n = int(max(abs(x1 - x0), abs(y1 - y0)))
        for t in np.linspace(0, 1, max(n // every, 1) + 1):
            k += 1
            if k % 2 == 0:
                K.v(m, x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, z, clamp)


def drill(m, x0, y, zc, r, length, flutes=3, tip="laser", body=I, flute="steel", collar=True):
    """Fluted cone drill pointing +x from x0: spiral steel flutes on an
    iron cone, a hazard-banded collar and a hot tip. Returns the tip x."""
    xg, yg, zg = m._grid()
    t = (xg - x0) / float(length)
    rr = np.hypot(yg - y, zg - zc)
    rad = r * (1 - t) + 0.7 * t
    inside = (t >= 0) & (t <= 1) & (rr <= rad)
    m.fill(inside, body)
    ang = np.arctan2(zg - zc, yg - y)
    phase = ang * flutes / (2 * np.pi) - (xg - x0) / 3.5
    spiral = np.mod(phase, 1.0) < 0.38
    shell = inside & (rr > rad - 1.3)
    m.fill(shell & spiral, flute)
    m.fill(shell & spiral & (rr > rad - 0.5), "pipe")
    if collar:
        m.cylinder((x0 - 3, y, zc), r + 0.6, 3.0, "x", I2)
        m.cylinder((x0 - 2.2, y, zc), r + 1.2, 1.4, "x", "hazard")
        band = (xg > x0 - 2.3) & (xg < x0 - 0.7) & (rr <= r + 1.3)
        m.fill(band & (np.mod(np.floor((ang + np.pi) / (np.pi / 4)), 2) == 0), "hazard_k", only_solid=True)
        m.cylinder((x0 - 0.6, y, zc), r + 0.2, 0.7, "x", "steel")
    xt = x0 + length
    K.v(m, xt - 0.5, y, int(zc), tip)
    K.v(m, xt - 1.5, y, int(zc), "ember")
    K.v(m, xt - 1.5, y + 0.6, int(zc), tip)
    return xt


def laser_head(m, x0, x1, y, zc, r=2.0, coil="copper"):
    """Boxy Optimus mining laser pointing +x: square iron housing with
    yellow side cheeks and cooling ribs, copper focusing coils on a steel
    barrel, a dark shroud and a hot lens. Returns the tip x."""
    L = x1 - x0
    hl = max(int(L * 0.45), 3)
    hr = int(round(r + 1))
    blk(m, x0, x0 + hl, y - hr, y + hr, int(zc - hr), int(zc + hr), I)
    blk(m, x0 + 1, x0 + hl - 1, y - hr - 0.01, y + hr + 0.01, int(zc - hr) + 1, int(zc + hr) - 1, Y)
    for k in range(int(x0) + 1, int(x0 + hl) - 1, 2):
        blk(m, k, k + 1, y - hr, y + hr, int(zc + hr), int(zc + hr) + 1, I2)
    xb = x0 + hl
    m.cylinder((xb, y, zc), max(r - 0.6, 0.9), float(L - hl), "x", "steel")
    for k in range(1, L - hl - 2, 2):
        m.cylinder((xb + k, y, zc), r + 0.2, 1.0, "x", coil)
    m.cylinder((x1 - 2, y, zc), r + 0.5, 1.6, "x", "dark")
    m.cylinder((x1 - 1, y, zc), max(r - 0.6, 0.9), 1.0, "x", "laser")
    K.v(m, x1 - 0.5, y, int(zc), "plasma")
    return x1


def bell(m, x0, y, zc, r, length=4):
    """Iron thruster bell (rear face at x0)."""
    H.bell(m, x0, y, zc, r, length=length, housing=I, lip=I2)
    m.anchor("engine", x0, y)


def flood(m, x, y, z, face="lamp_white"):
    """Boxy floodlight: iron housing with a lit face."""
    K.v(m, x, y, z, I2)
    K.v(m, x + 0.6, y, z, face)


def canopy(m, x0, x1, y0, y1, ztop, step_x=None, frame=I2, seed=0, bars=4):
    """Glass canopy cut into the top front of a cab whose top is ztop:
    glass with iron frame bars (every `bars` cells), sparse amber cockpit
    glow and a centre bar."""
    scr = rect(m, x0, x1, y0, y1)
    K.cut_above(m, scr, ztop - 1)
    if step_x is not None:
        K.cut_above(m, rect(m, step_x, x1, y0, y1), ztop - 2)
    m.paint_top(scr, "glass")
    x, y = m.xy()
    yc = (y0 + y1) / 2.0
    fr = scr & ((np.abs(y - yc) < 0.6) | (np.mod(np.floor(x - x0), bars) == 0) | H.ring(scr))
    m.paint_top(fr, frame)
    rng = np.random.default_rng(seed)
    for (i, j) in zip(*np.nonzero(scr & ~fr)):
        if rng.random() < 0.12:
            m.g[i, j, m.heights()[i, j] - 1] = V.M["window_dim"]
    return scr


def hopper(m, x0, x1, y0, y1, z0, z1, ore_z=None, seed=0, rib=6):
    """Open-top ore hopper: iron walls with a yellow lip, cross ribs, a
    lumpy heap of ore inside and hazard-striped ends."""
    rng = np.random.default_rng(seed)
    blk(m, x0, x1, y0, y1, z0, z1, I)
    inner = rect(m, x0 + 1, x1 - 1, y0 + 1, y1 - 1)
    K.cut_above(m, inner, z0 + 1)
    blk(m, x0 + 1, x1 - 1, y0 + 1, y1 - 1, z0, z0 + 1, "dark")
    lip = H.ring(rect(m, x0, x1, y0, y1))
    m.paint_top(lip, Y)
    m.paint_top(lip & H.grid_mod(m, "x", 3) & H.grid_mod(m, "y", 3), I2)
    ore_z = z1 - 3 if ore_z is None else ore_z
    xc, yc = (x0 + x1) / 2.0, (y0 + y1) / 2.0
    hx, hy = (x1 - x0) / 2.0, (y1 - y0) / 2.0
    for (i, j) in zip(*np.nonzero(inner)):
        xx, yy = i + 0.5 - m.cx, j + 0.5 - m.cy
        d = ((xx - xc) / hx) ** 2 + ((yy - yc) / hy) ** 2
        h = int(ore_z + (1.6 - 1.6 * d) + rng.random() * 1.6)
        for k in range(z0 + 1, min(h, z1 + 1)):
            mat = ["ore_grey", "rock1", "rock3", "rock4", "ore_grey"][rng.integers(5)]
            m.g[i, j, k] = V.M[mat]
        if rng.random() < 0.02 and h - 1 < m.sz:
            m.g[i, j, min(h, z1) - 1] = V.M["copper"]
    # cross ribs over the heap
    for xr in np.arange(x0 + rib, x1 - 1, rib):
        blk(m, xr, xr + 1, y0, y1, z1 - 1, z1 + 1, I2)
        K.v(m, xr + 0.5, y0 + 0.5, z1 + 1, Y)
        K.v(m, xr + 0.5, y1 - 0.5, z1 + 1, Y)
    for ex in (x0, x1 - 1):
        rr = rect(m, ex, ex + 1, y0, y1)
        yy = m.xy()[1]
        m.paint_top(rr & (np.mod(np.floor(yy), 2) == 0), "hazard")
        m.paint_top(rr & (np.mod(np.floor(yy), 2) == 1), "hazard_k")


def fin_bank(m, x0, x1, y0, y1, z0, z1, pitch=2, seed=0, hot=True):
    """Vertical radiator fin bank in Optimus iron: thin fins every `pitch`
    cells on an ember bed, chunky iron frame ends with yellow caps."""
    rng = np.random.default_rng(seed)
    blk(m, x0, x1, y0, y1, z0, z0 + 1, I2)
    blk(m, x0, x1, y0, y1, z0 + 1, z0 + 2, "ember" if hot else "dark")
    out = 1 if (y0 + y1) > 0 else -1
    yo0, yo1 = (y1 - 1, y1) if out > 0 else (y0, y0 + 1)
    for xx in np.arange(x0 + 1.5, x1 - 1, pitch):
        blk(m, xx - 0.5, xx + 0.5, y0, y1, z0 + 1, z1, "radiator")
        K.cut_above(m, rect(m, xx - 0.5, xx + 0.5, yo0, yo1), z1 - 1)
        m.paint_top(rect(m, xx - 0.5, xx + 0.5, y0, y1) & H.grid_mod(m, "y", 4), "steel")
    if hot:
        bed = rect(m, x0 + 1, x1 - 1, y0 + 0.5, y1 - 0.5) & (m.heights() == z0 + 2)
        for (i, j) in zip(*np.nonzero(bed)):
            if rng.random() < 0.15:
                m.g[i, j, z0 + 1] = V.M["furnace"]
    for ex in (x0, x1 - 1):
        blk(m, ex, ex + 1, y0, y1, z0, z1 + 1, I)
        m.paint_top(rect(m, ex, ex + 1, y0, y1), Y)
        m.paint_top(rect(m, ex, ex + 1, y0, y1) & H.grid_mod(m, "y", 2), Y2)
    blk(m, x0, x1, yo0, yo1, z0, z0 + 3, I)
    m.paint_top(rect(m, x0, x1, yo0, yo1) & H.grid_mod(m, "x", 4), "hazard")


def mast(m, x, y, z0, h, lamp="lamp_amber", bars=((2, 2),)):
    return H.mast(m, x, y, z0, h, lamp=lamp, bars=bars, mat="pipe")


def roll_bar(m, x, y0, y1, z0, z1, mat=I2, lamps=True):
    """Roll cage hoop across the roof at x from layer z0 up to z1, with
    floodlights along the top bar."""
    for yy in (y0 + 0.5, y1 - 0.5):
        for z in range(z0, z1):
            K.v(m, x, yy, z, mat)
    blk(m, x - 0.5, x + 0.5, y0, y1, z1 - 1, z1, mat)
    if lamps:
        for yy in np.arange(y0 + 2.5, y1 - 2, 3):
            K.v(m, x, yy, z1, I)
            K.v(m, x + 1, yy, z1 - 1, "lamp_white")


# --------------------------------------------------------- salvage parts


def claw(m, hub, s, reach=16, spread=7, r=1.6, tip="steel", zdrop=True):
    """Three-finger salvage claw pointing +x from hub (x, y, z): an iron
    wrist drum, an outer and an inner pincer finger opening sideways in
    the xy plane (s = +1 port claw, -1 starboard) and a lower thumb, each
    with a yellow knuckle, hazard cuff and steel teeth. Returns the grip
    centre (x, y)."""
    hx, hy, hz = hub
    hub = np.array(hub, float)
    m.cylinder((hx - 3, hy, hz), r + 1.6, 4.0, "x", I2)
    m.cylinder((hx - 2, hy, hz), r + 2.1, 1.0, "x", "hazard")
    m.cylinder((hx, hy, hz), r + 1.2, 1.0, "x", "steel")
    dirs = [(0.0, s * 1.0, 0.0), (0.0, -s * 1.0, 0.0)]
    if zdrop:
        dirs.append((0.0, 0.0, -0.75))
    for k, (dx, dy, dz) in enumerate(dirs):
        sp = spread * (0.7 if k == 2 else 1.0)
        d = np.array([0.0, dy, dz])
        p1 = hub + np.array([reach * 0.4, 0, 0]) + d * sp
        p2 = hub + np.array([reach * 0.82, 0, 0]) + d * sp * 0.9
        p3 = hub + np.array([reach, 0, 0]) + d * sp * 0.3
        strut(m, hub + [1, 0, 0], p1, r + 0.3, Y)
        strut(m, p1, p2, r + 0.1, Y)
        strut(m, p2, p3, max(r - 0.3, 0.9), tip)
        strut(m, p1, p1, r + 0.8, I2)
        strut(m, p2, p2, r + 0.4, I2)
        strut(m, p1 + [0.8, 0, 0], p1 + [1.6, 0, 0], r + 0.6, "hazard_k")
        # teeth on the inside edge of the finger
        for t in (0.35, 0.7):
            q = p1 + (p2 - p1) * t
            strut(m, q, q - d * 2.2, 0.65, tip)
        # hydraulic ram along the finger's back
        if k == 2:
            continue
        piston(m, hub + np.array([-1.5, 0, 0]) + [0, 0, r + 1.2], p1 * 0.5 + p2 * 0.5 + [0, 0, r + 0.6], r=0.45)
    return hx + reach * 0.75, hy


def container(m, x0, x1, y0, y1, z0, z1, body="atlas_green", seed=0):
    """Atlas freight container: coloured box, cream end frames, corrugation
    seams, a hazard-striped door end, stencil and status lamp."""
    rng = np.random.default_rng(abs(int(seed)))
    trim = {"atlas_green": "atlas_green2", "atlas_cream": "atlas_cream2", Y: Y2}[body]
    frame = "atlas_cream" if body != "atlas_cream" else "atlas_green2"
    blk(m, x0 + 1, x1 - 1, y0, y1, z0, z1, body)
    for ex in (x0, x1 - 1):
        blk(m, ex, ex + 1, y0, y1, z0, z1 + 1, frame)
    r = rect(m, x0 + 1, x1 - 1, y0, y1)
    m.paint_top(H.ring(r), trim)
    m.paint_top(r & H.grid_mod(m, "x", 2, 1), trim)
    yy = m.xy()[1]
    dr = rect(m, x1 - 1, x1, y0, y1)
    m.paint_top(dr & (np.mod(np.floor(yy), 2) == 0), "hazard")
    if rng.random() < 0.6:
        K.paint(m, x0 + 2.5, y0 + 1.5, "dark")
        K.paint(m, x0 + 3.5, y0 + 1.5, "dark")
    K.stack(m, x0 + 1.5, y1 - 1.5, "lamp_amber")

    def side(xx, z):
        c = int(np.floor(xx))
        if z == z0:
            return "dark"
        if c % 2 == 0:
            return trim
        return None
    H.walls(m, x0 + 1, x1 - 1, side, only=(body,))


def gantry(m, x, y0, y1, z0, z1, mat="atlas_cream", trolley_y=0.0, cable=4):
    """Atlas gantry crane straddling the ship at x: two legs, a 2-deep top
    beam with dark ties, a green trolley with hook block, amber lamps."""
    for yy in (y0, y1 - 2):
        blk(m, x - 1, x + 1, yy, yy + 2, z0, z1, mat)
        blk(m, x - 1.5, x + 1.5, yy - 0.5, yy + 2.5, z0, z0 + 1, I2)
        for z in range(z0 + 2, z1 - 1, 3):
            K.v(m, x - 0.5, yy + 1 if yy > 0 else yy + 1, z, "atlas_cream2")
    blk(m, x - 1, x + 1, y0, y1, z1, z1 + 2, mat)
    yy = m.xy()[1]
    m.paint_top(rect(m, x - 1, x + 1, y0, y1) & (np.mod(np.floor(yy), 3) == 0), "atlas_cream2")
    blk(m, x - 2, x + 2, trolley_y - 1.5, trolley_y + 1.5, z1 + 1, z1 + 3, "atlas_green")
    K.v(m, x + 1.5, trolley_y, z1 + 3, "window_dim")
    for k in range(1, cable + 1):
        K.v(m, x, trolley_y, z1 - k, "steel2")
    K.v(m, x, trolley_y, z1 - cable - 1, "hazard")
    for yy_ in (y0 + 0.5, y1 - 0.5):
        K.v(m, x, yy_, z1 + 2, "lamp_amber")


def chamfer(m, xc, yc, dx, dy, size, z, trim=Y2):
    """Cut the corner at (xc, yc) of a block (dx, dy = outward signs) on a
    45 degree line `size` cells in, down to layer z, and trim the new edge."""
    x, y = m.xy()
    u = dx * (x - xc) + dy * (y - yc)
    loc = (dx * (x - xc) <= 0) & (dy * (y - yc) <= 0) & (dx * (x - xc) > -size - 1) & (dy * (y - yc) > -size - 1)
    cut = loc & (u > -size)
    K.cut_above(m, cut, z)
    if trim:
        m.paint_top(loc & (u <= -size) & (u > -size - 1.5), trim)
