"""Optimus Heavy Industries kit for the big Optimus hulls (brand_optimus_b.py):
dreadminer, bastion and worldbreaker.

Built on kit_ships / kit_hulls / kit_hulls_t13 / kit_hulls_t45. Those kits
paint in the round-1 white / orange language, so `tinted` runs any of their
helpers and remaps only the voxels that helper wrote into the Optimus
palette (hazard yellow armour, worn iron structure, hazard chevrons).

Coordinates as in kit_hulls: centred voxel coords, x forward, y port, z up;
box helpers take cell edges, z0..z1 are layers [z0, z1).
"""
import numpy as np

import voxlib as V
import kit_ships as K
import kit_hulls as H
import kit_hulls_t13 as T
import kit_hulls_t45 as C
from kit_hulls import blk, rect

# round-1 kit colours -> Optimus
OPT = {"white": "opt_yellow", "white2": "opt_yellow2", "orange": "hazard",
       "orange2": "hazard_k", "gunmetal": "opt_iron", "gunmetal2": "opt_iron2"}
# iron-dominant variant (machinery, drills)
OPT_IRON = {"white": "opt_iron", "white2": "opt_iron2", "orange": "opt_yellow",
            "orange2": "opt_yellow2", "gunmetal": "opt_iron2", "gunmetal2": "dark"}
# WarTech partner parts
WAR = {"white": "war_gun", "white2": "war_gun2", "orange": "war_red",
       "orange2": "war_red2", "gunmetal": "gunmetal2", "gunmetal2": "dark", "steel": "gunmetal"}


def tinted(mapping, fn, m, *a, **kw):
    """Run fn(m, ...) and remap the materials of the voxels it changed."""
    before = m.g.copy()
    r = fn(m, *a, **kw)
    ch = m.g != before
    masks = [(ch & (m.g == V.M[s]), V.M[d]) for s, d in mapping.items()]
    for msk, d in masks:
        m.g[msk] = d
    return r


def sym(s, a, b):
    return (a, b) if s > 0 else (-b, -a)


def nav_lamps(m, xp, yp, xt, yt, zt=None):
    """Red port / green starboard / white tail (anchor order the game expects)."""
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


# ------------------------------------------------------------------ armour


def slab(m, x0, x1, y0, y1, z0, z1, mat="opt_yellow", trim="opt_yellow2", under="opt_iron2",
         bolts="opt_iron", bolt_step=3):
    """Thick armour slab: iron under-layer, bevelled top rim, bolt heads
    along the rim every few cells."""
    r = H.armour(m, x0, x1, y0, y1, z0, z1, mat=mat, trim=trim, under=under)
    if bolts:
        x, y = m.xy()
        e = H.ring(r)
        k = np.floor(x + m.cx) + np.floor(y + m.cy)
        m.paint_top(e & (np.mod(k, bolt_step) == 0), bolts)
    return r


def plate_grid(m, mask, px=6, py=5, seam="opt_yellow2", bolt="opt_iron", ox=0, oy=0):
    """Bolted plate pattern on a top area: seams every px / py cells and a
    bolt head at each seam crossing."""
    x, y = m.xy()
    cx = np.mod(np.floor(x + m.cx) + ox, px) == 0
    cy = np.mod(np.floor(y + m.cy) + oy, py) == 0
    m.paint_top(mask & (cx | cy), seam)
    m.paint_top(mask & cx & cy, bolt)


def chev_band(m, x0, x1, y0, y1, axis="x"):
    """Diagonal hazard band (yellow / black) on top of a rectangle."""
    K.hazard(m, x0 + 0.5, y0 + 0.5, x1 - 0.5, y1 - 0.5, period=2)


def skin(m, x0, x1, ztop, only=("opt_yellow",), seams=6, lit=None, lit2=None, iron=(2,),
         hazard_rows=(), band=True, seed=0, sides=(1, -1), step=3):
    """Side-wall treatment for yellow armour: dark iron rows low down, panel
    seams, a darker band under the top rim, rows of amber ports (pilot
    scale windows) and hazard chevron rows."""
    rng = np.random.default_rng(seed)
    memo = {}
    hz = set(hazard_rows)
    lits = [r for r in (lit, lit2) if r is not None]

    def fn(x, z):
        c = int(np.floor(x))
        if z in iron:
            return "opt_iron2" if c % 2 else "opt_iron"
        if z in hz:
            return "hazard" if (c + z) % 4 < 2 else "hazard_k"
        if band and z == ztop - 2:
            return "opt_yellow2"
        if z in lits and c % step == 0:
            key = (c, z)
            if key not in memo:
                memo[key] = rng.random()
            v = memo[key]
            return "window" if v < 0.2 else ("window_dim" if v < 0.85 else "dark")
        if c % seams == 0:
            return "opt_yellow2"
        return None
    H.walls(m, x0, x1, fn, only=only, sides=sides)


def iron_skin(m, x0, x1, rows=(), seams=4, only=("opt_iron",), sides=(1, -1), lit=None, seed=0):
    """Side walls of iron structure: steel ribs, dark slots, optional lit row."""
    rng = np.random.default_rng(seed)

    def fn(x, z):
        c = int(np.floor(x))
        if lit is not None and z == lit and c % 3 == 0:
            return "window_dim" if rng.random() < 0.7 else "window"
        if z in rows:
            return "dark" if c % 3 else "steel2"
        if c % seams == 0:
            return "opt_iron2"
        return None
    H.walls(m, x0, x1, fn, only=only, sides=sides)


# ------------------------------------------------------------- machinery


def piston(m, p0, p1, r=1.2, barrel="opt_iron", rod="steel", frac=0.55, ends="opt_iron2"):
    """Exposed hydraulic ram between 3D points: a fat banded iron cylinder
    from p0 over `frac` of the length and a polished steel rod to p1, with
    dark clevis knuckles on both ends."""
    p0 = np.array(p0, float)
    p1 = np.array(p1, float)
    pm = p0 + (p1 - p0) * frac
    T.strut(m, p0, p1, max(r * 0.55, 0.6), rod)
    T.strut(m, p0, pm, r, barrel)
    d = p1 - p0
    L = float(np.linalg.norm(d))
    for t in np.arange(0.15, frac, 0.2):
        q = p0 + d * t
        T.strut(m, q, q + d / L * 0.6, r + 0.35, "pipe")
    T.strut(m, pm - d / L * 0.8, pm, r + 0.4, "opt_iron2")
    for q in (p0, p1):
        T.strut(m, q, q, r + 0.5, ends)


def hopper(m, x0, x1, y0, y1, z0, z1, seed=0, wall="opt_iron", rim="opt_yellow"):
    """Open-topped ore hopper: iron walls with a yellow bolted rim and
    hazard corners, a sunken heap of raw ore (rock, ore grey, glinting
    veins) inside."""
    rng = np.random.default_rng(seed)
    blk(m, x0, x1, y0, y1, z0, z1, wall)
    r = rect(m, x0, x1, y0, y1)
    inner = rect(m, x0 + 1, x1 - 1, y0 + 1, y1 - 1)
    K.cut_above(m, inner, z0 + 1)
    m.paint_top(H.ring(r), rim)
    x, y = m.xy()
    k = np.floor(x + m.cx) + np.floor(y + m.cy)
    m.paint_top(H.ring(r) & (np.mod(k, 3) == 0), "opt_yellow2")
    for cx_ in (x0 + 0.5, x1 - 0.5):
        for cy_ in (y0 + 0.5, y1 - 0.5):
            K.paint(m, cx_, cy_, "hazard_k")
    # ore heap: a mound highest in the middle
    xc, yc = (x0 + x1) / 2.0, (y0 + y1) / 2.0
    hx, hy = (x1 - x0) / 2.0 - 1, (y1 - y0) / 2.0 - 1
    mats = ["ore_grey", "rock1", "rock2", "rock4", "ore_grey", "rock3"]
    for (i, j) in zip(*np.nonzero(inner)):
        px, py = i + 0.5 - m.cx, j + 0.5 - m.cy
        d = np.hypot((px - xc) / hx, (py - yc) / hy)
        hgt = int(round((z1 - z0 - 1) * max(0.0, 1.05 - d * 0.75) + rng.random() * 1.3))
        hgt = min(max(hgt, 1), z1 - z0)
        for zz in range(z0 + 1, z0 + hgt):
            m.g[i, j, zz] = V.M[mats[rng.integers(len(mats))]]
        top = z0 + hgt - 1
        if top > z0 and rng.random() < 0.07:
            m.g[i, j, top] = V.M["vein"]
    # inner wall lips (slightly darker) show the depth
    H.walls(m, x0, x1, lambda xx, z: "opt_iron2" if z == z0 + 1 else
            ("steel2" if int(np.floor(xx)) % 4 == 0 else None), only=(wall,))


def conveyor(m, x0, x1, y, w=2.5, z=None, mat="opt_iron"):
    """Raised ore conveyor along x: iron frame, grey ore belt with dark
    roller lines, steel side rails."""
    r = rect(m, x0, x1, y - w, y + w)
    if z is None:
        K.raise_top(m, r, mat)
    else:
        blk(m, x0, x1, y - w, y + w, z - 1, z, mat)
    x, yy = m.xy()
    belt = r & (np.abs(yy - y) < w - 1)
    m.paint_top(belt, "ore_grey")
    m.paint_top(belt & H.grid_mod(m, "x", 3), "dark")
    m.paint_top(r & ~belt & H.grid_mod(m, "x", 2), "steel2")
    rng = np.random.default_rng(int(abs(x0 * 7 + y * 13)))
    for (i, j) in zip(*np.nonzero(belt)):
        if rng.random() < 0.25:
            h = m.heights()[i, j]
            if h < m.sz:
                m.g[i, j, h] = V.M["rock1" if rng.random() < 0.5 else "rock4"]
    return r


def drill(m, x0, y, zc, r, length=6, mapping=None):
    """Rotary cutter head pointing +x (kit_hulls.drill_head) in Optimus colours."""
    mp = dict(OPT) if mapping is None else mapping
    mp["orange"] = "hazard"
    return tinted(mp, H.drill_head, m, x0, y, zc, r, length=length)


def bells(m, x0, spec, length=5):
    """Thruster bank with iron housings (one engine anchor per bell)."""
    return tinted({"gunmetal": "opt_iron", "gunmetal2": "opt_iron2", "steel2": "pipe"},
                  C.bells, m, x0, spec, length=length)


def stack(m, x, y, z0, h, r, glow="furnace", dim="ember", mat="steel"):
    """Exhaust / reactor stack with an iron band and a yellow cap ring."""
    tinted({"white": "opt_yellow", "gunmetal2": "opt_iron2"}, C.stack, m, x, y, z0, h, r,
           glow=glow, dim=dim, mat=mat)


def bridge(m, x0, x1, y0, y1, z0, z1, glass_len=4, seed=0, mat="opt_yellow"):
    """Bridge block (kit_hulls_t45.bridge) in Optimus yellow: stepped glass
    screen with mullions, lit console glow, amber lit ports on the walls."""
    mp = {"white": mat, "white2": "opt_yellow2" if mat == "opt_yellow" else mat + "2"}
    return tinted(mp, C.bridge, m, x0, x1, y0, y1, z0, z1, glass_len=glass_len, seed=seed)


def refinery(m, x0, x1, y0, y1, z0, z1, seed=0):
    """Smelter block with a molten grate, iron housing, hazard end panels."""
    return tinted({"gunmetal": "opt_iron", "gunmetal2": "opt_iron2", "orange": "hazard"},
                  C.refinery, m, x0, x1, y0, y1, z0, z1, seed=seed)


def fins(m, x0, x1, y0, y1, z0, z1, pitch=2, seed=0):
    """Vertical radiator fin bank with an iron frame."""
    return tinted({"orange": "opt_iron", "orange2": "opt_iron2", "gunmetal2": "opt_iron2"},
                  T.fin_bank, m, x0, x1, y0, y1, z0, z1, pitch=pitch, seed=seed)


def side_hatch(m, x0, x1, s, z0, z1, wall_only=("opt_yellow", "opt_yellow2", "opt_iron")):
    """Boarding hatch on the side wall s: dark door with an iron frame, a
    hazard sill and amber lamps either side."""
    def fn(xx, z):
        if not (x0 <= xx <= x1):
            return None
        edge = xx < x0 + 1 or xx > x1 - 1
        if z == z0:
            return "hazard" if int(np.floor(xx)) % 2 else "hazard_k"
        if z == z1:
            return "opt_iron"
        if z0 < z < z1:
            if edge:
                return "opt_iron2"
            return "lamp_amber" if z == z1 - 1 and abs(xx - (x0 + x1) / 2) < 0.6 else "dark"
        return None
    H.walls(m, x0 - 1, x1 + 1, fn, only=wall_only, sides=(s,))


def gun_turret(m, xc, yc, z0, r=4.5, barrel=10, angle=0.0, twin=True, body="war_gun",
               trim="war_gun2", stripe="war_red"):
    """WarTech heavy gun turret: an iron slewing ring, a long faceted
    armoured housing with a stepped top, a red kill-stripe across it, rear
    vents, a gunner's hatch and twin long steel barrels lying on the
    housing top with a mantlet and muzzle brakes. Returns the barrel tip."""
    x, y = m.xy()
    ca, sa = np.cos(angle), np.sin(angle)
    ax = (x - xc) * ca + (y - yc) * sa          # along the barrels
    ay = -(x - xc) * sa + (y - yc) * ca         # across
    rr = np.hypot(x - xc, y - yc)
    w = r * 0.8
    base = rr < r + 0.8
    C.layers(m, base, z0, z0 + 1, "gunmetal2")
    m.paint_top(base & (rr > r - 0.2) & (np.mod(np.floor(np.arctan2(y - yc, x - xc) * 3), 2) == 0), "steel2")
    hous = (np.abs(ax) < r) & (np.abs(ay) < w) & (np.abs(ax) + np.abs(ay) < r * 1.35)
    C.layers(m, hous, z0 + 1, z0 + 3, body)
    upper = hous & (ax > -r + 1.2) & (ax < r - 1.6) & (np.abs(ay) < w - 1.1)
    C.layers(m, upper, z0 + 3, z0 + 4, body)
    m.paint_top(hous & ~upper, trim)
    m.paint_top(H.ring(upper), "gunmetal")
    m.paint_top(upper & (np.abs(ax + r * 0.35) < 0.7), stripe)
    m.paint_top(hous & ~upper & (ax < -r + 1.2) & (np.mod(np.floor(ay + 50), 2) == 0), "dark")   # rear vents
    hx, hy = xc - ca * (r * 0.05) - sa * (w - 2.0), yc - sa * (r * 0.05) + ca * (w - 2.0)
    K.paint(m, hx, hy, "steel")
    K.paint(m, hx + ca, hy + sa, "glass")
    offs = (-1.0, 1.0) if twin else (0.0,)
    for o in offs:
        px, py = -sa * o, ca * o
        x1 = xc + ca * (r + barrel) + px
        y1 = yc + sa * (r + barrel) + py
        K.line(m, [(xc + px, yc + py), (x1, y1)], z0 + 4, "steel")
        K.line(m, [(xc + ca * (r - 2.0) + px, yc + sa * (r - 2.0) + py), (xc + ca * (r + 0.5) + px, yc + sa * (r + 0.5) + py)],
               z0 + 4, "gunmetal")
        K.v(m, xc + ca * (r + barrel * 0.6) + px, yc + sa * (r + barrel * 0.6) + py, z0 + 4, "steel2")
        K.v(m, x1 - ca * 1.0, y1 - sa * 1.0, z0 + 4, "gunmetal")
        K.v(m, x1, y1, z0 + 4, "dark")
    # mantlet block between the barrels
    K.line(m, [(xc + ca * (r - 2.0), yc + sa * (r - 2.0)), (xc + ca * (r - 0.5), yc + sa * (r - 0.5))], z0 + 4, trim)
    return xc + ca * (r + barrel), yc + sa * (r + barrel)


def windows_top(m, x0, x1, yrow, step=2, seed=0):
    """Row of small lit windows on a top face (crew decks)."""
    H.windows(m, x0, x1, yrow, step=step, seed=seed)


def lamp_posts(m, pts, mat="lamp_amber"):
    for (px, py) in pts:
        K.stack(m, px, py, "steel")
        K.stack(m, px, py, mat)


def bolt_rows(m, mask, mat="opt_iron", step=2):
    """Bolt heads along the rim of a top area."""
    x, y = m.xy()
    k = np.floor(x + m.cx) + np.floor(y + m.cy)
    m.paint_top(H.ring(mask) & (np.mod(k, step) == 0), mat)


def auger(m, x0, y, zc, r, length, collar="opt_yellow", flute="steel", groove="opt_iron2",
          teeth="laser", turns=2.2, axis_sign=1):
    """Conical spiral auger pointing +x from x0: a banded yellow collar,
    then a cone (radius r -> 1) wound with a raised steel flute, dark
    grooves between the flights and hot cutter teeth on the flute crest.
    Reads from above as a striped spike. Returns the tip x."""
    xg, yg, zg = m._grid()
    m.cylinder((x0, y, zc), r + 1.0, 1.0, "x", "opt_iron2")
    m.cylinder((x0 + 1, y, zc), r + 0.6, 2.0, "x", collar)
    m.cylinder((x0 + 2, y, zc), r + 0.9, 1.0, "x", "opt_yellow2")
    xs = x0 + 3
    t = (xg - xs) / float(length)
    rad = np.hypot(yg - y, zg - zc)
    rc = r - (r - 0.8) * np.clip(t, 0, 1)
    ang = np.arctan2(zg - zc, yg - y)
    ph = np.mod(ang + t * turns * 2 * np.pi * axis_sign, 2 * np.pi)
    inside = (t >= 0) & (t <= 1) & (rad <= rc + 0.4)
    core = inside & (rad <= rc - 0.9)
    m.fill(inside, groove)
    fl = inside & ((ph < 1.3) | ((ph > np.pi) & (ph < np.pi + 1.3)))
    m.fill(fl, flute)
    crest = fl & (rad > rc - 0.6) & (np.mod(np.floor(xg - xs), 3) == 0)
    m.fill(crest, teeth)
    m.fill(core & ~fl, "dark")
    xt = xs + length
    K.v(m, xt - 0.5, y, int(zc), "laser")
    return xt


def drum_cutter(m, xc, zc, r, y0, y1, pitch=7.0, twist=0.85):
    """Full-width surface-miner drum (axis along y): an iron drum wound with
    yellow helical flights that meet in a V at the centre line (they read
    as forward chevrons from above), steel picks with hot tips on the
    flight crests, iron end discs with yellow rims and hazard-dashed bands."""
    xg, yg, zg = m._grid()
    rad = np.hypot(xg - xc, zg - zc)
    ang = np.arctan2(zg - zc, xg - xc)
    span = (yg >= y0) & (yg <= y1)
    m.fill(span & (rad <= r - 0.5), "opt_iron")
    m.fill(span & (rad <= r - 0.5) & (rad > r - 1.5) & (np.mod(np.floor(yg), 6) == 0), "opt_iron2")
    phase = ang * r + np.abs(yg) * twist
    fl = span & (rad > r - 1.5) & (rad <= r + 0.7) & (np.mod(phase, pitch) < 1.8)
    m.fill(fl, "opt_yellow")
    m.fill(fl & (np.mod(phase, pitch) < 0.6), "opt_yellow2")
    pick = span & (rad > r + 0.7) & (rad <= r + 1.9) & (np.mod(phase, pitch) < 1.4) & (np.mod(np.floor(yg), 3) == 0)
    m.fill(pick, "steel")
    m.fill(pick & (rad > r + 1.3), "laser")
    # centre ring where the flights meet
    m.fill((np.abs(yg) < 1.0) & (rad <= r + 0.4), "hazard_k")
    for ye in (y0, y1 - 1):
        disc = (yg >= ye) & (yg <= ye + 1) & (rad <= r + 1.2)
        m.fill(disc, "opt_iron2")
        m.fill(disc & (rad > r + 0.2), "opt_yellow")
        m.fill(disc & (rad > r + 0.2) & (np.mod(np.floor(ang * 4), 2) == 0), "hazard_k")
    return xc + r + 2


def silo(m, x, y, z0, h, r, cap="opt_yellow", body="opt_iron", band="opt_yellow2"):
    """Vertical ore silo: banded iron drum, yellow conical cap with a hatch
    and a lamp, a hazard band near the base."""
    m.cylinder((x, y, z0), r, float(h), "z", body)
    for k in range(z0 + 2, z0 + h - 1, 3):
        m.cylinder((x, y, k), r + 0.4, 1.0, "z", "opt_iron2")
    m.cylinder((x, y, z0 + 1), r + 0.5, 1.0, "z", "hazard")
    m.cylinder((x, y, z0 + h - 2), r + 0.5, 1.0, "z", band)
    m.cylinder((x, y, z0 + h - 1), r, 1.0, "z", cap)
    m.cylinder((x, y, z0 + h), r - 1.5, 1.0, "z", cap)
    xx, yy = m.xy()
    rr = np.hypot(xx - x, yy - y)
    m.paint_top((rr < r) & (rr > r - 1.0), "opt_yellow2")
    m.paint_top(rr < 1.2, "opt_iron2")
    K.stack(m, x, y, "lamp_amber")
