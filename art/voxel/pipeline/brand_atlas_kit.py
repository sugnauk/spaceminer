"""Atlas Haulage kit (see BRANDS.md): freight green and cream, steel
structure, amber utility lamps, hazard stripes on doors. Helpers for the
Atlas hulls in brand_atlas.py, built on kit_ships / kit_hulls.

Coordinates as in kit_hulls: centred voxel coords, x forward, y port, z up;
box helpers take cell *edges* (`blk`), z0..z1 are layers [z0, z1).
"""
import numpy as np

import voxlib as V
import kit_ships as K
import kit_hulls as H
from kit_hulls import blk, rect

G, G2, C, C2 = "atlas_green", "atlas_green2", "atlas_cream", "atlas_cream2"
ATLAS = (G, G2, C, C2)
DARKER = {G: G2, C: C2, "steel": "steel2", "gunmetal": "gunmetal2", "orange": "orange2",
          "deck": "deck2", G2: "gunmetal2", C2: "steel2", "steel2": "gunmetal", "gunmetal2": "dark"}
IDS = {i: n for n, i in V.M.items() if isinstance(i, int)}


def sym(s, a, b):
    """Span a..b on the +y side mirrored to side s (+1 port, -1 starboard)."""
    return (a, b) if s > 0 else (-b, -a)


def name_of(mid):
    return V.MATERIALS[mid][0] if mid < len(V.MATERIALS) else None


# ------------------------------------------------------------- side walls


def walls2(m, x0, x1, fn, sides=(1, -1), z0=0, z1=None, only=None, depth=1):
    """Repaint the outermost voxel(s) of each (x, z) row of the port (+1) /
    starboard (-1) wall: fn(x, z, mat_name) -> material or None. `only`
    limits the materials changed (None = any)."""
    z1 = m.sz if z1 is None else z1
    ids = None if only is None else {V.M[o] for o in only}
    for i in range(m.sx):
        xc = i + 0.5 - m.cx
        if not (x0 < xc < x1):
            continue
        for k in range(max(z0, 0), min(z1, m.sz)):
            col = np.nonzero(m.g[i, :, k])[0]
            if len(col) == 0:
                continue
            for s in sides:
                for d in range(min(depth, len(col))):
                    j = col[-1 - d] if s > 0 else col[d]
                    cur = int(m.g[i, j, k])
                    if ids is not None and cur not in ids:
                        continue
                    mat = fn(xc, k, name_of(cur))
                    if mat:
                        m.g[i, j, k] = V.M[mat]


def wallsx(m, y0, y1, fn, front=True, z0=0, z1=None, only=None, xlim=None):
    """Same for the front (+x) or rear (-x) faces in a y range:
    fn(y, z, mat_name) -> material or None. xlim=(xa, xb) restricts which
    columns count as the face (the outermost voxel inside that x range)."""
    z1 = m.sz if z1 is None else z1
    ids = None if only is None else {V.M[o] for o in only}
    xs = np.arange(m.sx) + 0.5 - m.cx
    for j in range(m.sy):
        yc = j + 0.5 - m.cy
        if not (y0 < yc < y1):
            continue
        for k in range(max(z0, 0), min(z1, m.sz)):
            occ = m.g[:, j, k] != 0
            if xlim is not None:
                occ &= (xs > xlim[0]) & (xs < xlim[1])
            col = np.nonzero(occ)[0]
            if len(col) == 0:
                continue
            i = col[-1] if front else col[0]
            cur = int(m.g[i, j, k])
            if ids is not None and cur not in ids:
                continue
            mat = fn(yc, k, name_of(cur))
            if mat:
                m.g[i, j, k] = V.M[mat]


def skin(m, x0, x1, z_lo, z_hi, seams=6, band=None, lit=None, lit_step=3, sides=(1, -1),
         only=ATLAS, seed=0, stripe=None, stripe_mat="atlas_green2", lit_span=None):
    """Atlas side-wall treatment: darker panel seams every `seams` cells, a
    dark rub strip at z_lo+1, an optional band row, a row of lit ports at
    layer `lit` (lit_span limits it in x) and an optional livery stripe row."""
    rng = np.random.default_rng(seed)
    memo = {}

    def fn(x, z, cur):
        c = int(np.floor(x))
        if z < z_lo or z > z_hi:
            return None
        if z == z_lo + 1:
            return "gunmetal2" if c % 2 else "gunmetal"
        if band is not None and z == band:
            return DARKER.get(cur, cur)
        if stripe is not None and z in (stripe if isinstance(stripe, (tuple, list)) else (stripe,)):
            return stripe_mat
        if lit is not None and z in (lit if isinstance(lit, (tuple, list)) else (lit,)) and c % lit_step == 0:
            if lit_span is None or lit_span[0] < x < lit_span[1]:
                key = (c, z)
                if key not in memo:
                    memo[key] = rng.random()
                v = memo[key]
                return "window" if v < 0.15 else ("window_dim" if v < 0.8 else "dark")
        if seams and c % seams == 0:
            return DARKER.get(cur, cur)
        return None
    walls2(m, x0, x1, fn, sides=sides, only=only)


def side_window(m, x0, x1, z0, z1, s, frame="dark", glass="glass", mullion=None, only=None):
    """Glass window on side s's wall: framed band from x0..x1, layers z0..z1-1."""
    def fn(x, z, cur):
        if not (x0 < x < x1) or not (z0 <= z < z1):
            return None
        edge = z in (z0, z1 - 1) or x < x0 + 1 or x > x1 - 1
        if edge:
            return frame
        if mullion and int(np.floor(x)) % mullion == 0:
            return frame
        return glass
    walls2(m, x0, x1, fn, sides=(s,), z0=z0, z1=z1, only=only)


def cargo_door(m, x0, x1, z0, z1, s, panel=C2, seam="steel2", frame=True, window=False, lamp=True):
    """Big side cargo door on side s: hazard-striped frame, ribbed panel
    with horizontal seams, a dark centre split and amber lamps above."""
    xm = (x0 + x1) / 2.0

    def fn(x, z, cur):
        if not (x0 < x < x1) or not (z0 <= z < z1):
            return None
        c = int(np.floor(x))
        if frame and (z in (z0, z1 - 1) or x < x0 + 1 or x > x1 - 1):
            return "hazard" if (c + z) % 2 == 0 else "hazard_k"
        if abs(x - xm) < 0.5:
            return "dark"
        if window and z == z1 - 3 and abs(x - xm) > 2 and abs(x - xm) < 4:
            return "window_dim"
        if (z - z0) % 3 == 0:
            return seam
        return panel
    walls2(m, x0, x1, fn, sides=(s,), z0=z0, z1=z1)
    if lamp:
        y_wall = wall_y(m, xm, z1, s)
        if y_wall is not None:
            K.v(m, x0 + 1.5, y_wall, z1, "lamp_amber")
            K.v(m, x1 - 1.5, y_wall, z1, "lamp_amber")


def hatch_door(m, x0, x1, z0, z1, s, panel="steel", step=True):
    """Crew hatch on side s: steel door with dark frame, a lit porthole
    and a hazard sill (boarding door)."""
    def fn(x, z, cur):
        if not (x0 < x < x1) or not (z0 <= z < z1):
            return None
        if z == z0:
            return "hazard" if int(np.floor(x)) % 2 == 0 else "hazard_k"
        if z == z1 - 1 or x < x0 + 1 or x > x1 - 1:
            return "dark"
        if z == z1 - 3 and abs(x - (x0 + x1) / 2.0) < 1:
            return "window"
        return panel
    walls2(m, x0, x1, fn, sides=(s,), z0=z0, z1=z1)


def wall_y(m, x, z, s):
    """Centred y of the outer wall voxel on side s at (x, layer z) or None."""
    i = int(np.floor(x + m.cx))
    if not (0 <= i < m.sx) or not (0 <= z < m.sz):
        return None
    col = np.nonzero(m.g[i, :, min(z, m.sz - 1)])[0]
    if len(col) == 0:
        col = np.nonzero(m.g[i, :, max(z - 1, 0)])[0]
        if len(col) == 0:
            return None
    j = col[-1] if s > 0 else col[0]
    return j + 0.5 - m.cy


# ---------------------------------------------------------------- blocks


def slab(m, x0, x1, y0, y1, z0, z1, mat=G, trim=None, under="gunmetal"):
    """Armour block in Atlas colours (stepped rim as a bevel)."""
    return H.armour(m, x0, x1, y0, y1, z0, z1, mat=mat, trim=trim or DARKER.get(mat, mat), under=under)


def plate(m, x0, x1, y0, y1, mat=C, trim=None, n=1, ribs=None):
    """Raised plate on top of whatever is below, with a darker rim."""
    r = rect(m, x0, x1, y0, y1)
    K.raise_top(m, r, mat, n)
    m.paint_top(H.ring(r), trim or DARKER.get(mat, mat))
    if ribs:
        m.paint_top(r & H.grid_mod(m, "x", ribs), trim or DARKER.get(mat, mat))
    return r


def ribbed_top(m, mask, period=3, axis="x", mat=None):
    """Darker ribs across the top of a masked area (corrugated roofs)."""
    h = m.heights()
    for (i, j) in zip(*np.nonzero(mask & H.grid_mod(m, axis, period) & (h > 0))):
        cur = name_of(int(m.g[i, j, h[i, j] - 1]))
        m.g[i, j, h[i, j] - 1] = V.M[mat or DARKER.get(cur, cur)]


def container(m, x0, x1, y0, y1, z0, z1, body=C, door=1, seed=0, stencil=True, lamp=None):
    """Atlas freight container: corrugated walls (alternating body / darker
    cells), steel end frames with corner castings, locking bars on the door
    end (+x if door=1, -x if -1), a ribbed roof with a rim and stencils."""
    rng = np.random.default_rng(abs(int(seed)) + 7)
    dk = DARKER.get(body, body)
    blk(m, x0, x1, y0, y1, z0, z1, body)
    for ex in (x0, x1 - 1):
        blk(m, ex, ex + 1, y0, y1, z0, z1, "steel")
        for ey in (y0, y1 - 1):
            blk(m, ex, ex + 1, ey, ey + 1, z0, z1, "gunmetal")
    r = rect(m, x0, x1, y0, y1)
    inner = rect(m, x0 + 1, x1 - 1, y0, y1)
    m.paint_top(inner & H.grid_mod(m, "x", 2), dk)
    m.paint_top(H.ring(r), "steel2")
    for ex in (x0 + 0.5, x1 - 0.5):
        for ey in (y0 + 0.5, y1 - 0.5):
            K.paint(m, ex, ey, "gunmetal2")
    if stencil and (x1 - x0) > 8 and rng.random() < 0.7:
        xs = x0 + 2.5 + rng.integers(0, max(int(x1 - x0) - 7, 1))
        for d in range(3):
            K.paint(m, xs + d, (y0 + y1) / 2.0, "dark" if body != "gunmetal" else C2)
    if lamp or (lamp is None and rng.random() < 0.25):
        K.paint(m, x1 - 1.5 if door > 0 else x0 + 1.5, y0 + 1.5, "lamp_amber")

    def side(x, z, cur):
        if not (x0 + 1 < x < x1 - 1) or not (z0 <= z < z1):
            return None
        c = int(np.floor(x))
        if z == z0:
            return "steel2"
        if z == z1 - 1:
            return dk if c % 2 else body
        return dk if c % 2 == 0 else None
    walls2(m, x0, x1, side, z0=z0, z1=z1, only=(body, dk))
    # door end: two locking bars per leaf
    def door_fn(y, z, cur):
        if not (y0 < y < y1) or not (z0 < z < z1 - 1):
            return None
        dy = y - y0
        if abs(y - (y0 + y1) / 2.0) < 0.5:
            return "dark"
        if int(np.floor(dy)) % 3 == 1:
            return "steel2"
        return None
    wallsx(m, y0, y1, door_fn, front=door > 0, z0=z0, z1=z1, xlim=(x0 - 0.5, x1 + 0.5))


def flood(m, x, y, mat="lamp_amber", housing="steel", n=1):
    """Utility floodlight on a short housing on top of (x, y)."""
    K.stack(m, x, y, housing, n)
    K.stack(m, x, y, mat)


def light_bar(m, x, y0, y1, z, mat="lamp_amber", housing="gunmetal2", step=2):
    """Truck-style roof light bar along y at layer z."""
    blk(m, x - 0.5, x + 0.5, y0, y1, z, z + 1, housing)
    for yy in np.arange(y0 + 0.5, y1, step):
        K.v(m, x, yy, z, mat)


def windscreen(m, x0, x1, y0, y1, ztop, step=None, mullions=4, seed=0, frame=C2, hot="engine_dim"):
    """Stepped top windscreen cut into a cab block: glass with cream
    mullions (every `mullions` cells in y) and a few lit console cells."""
    scr = rect(m, x0, x1, y0, y1)
    K.cut_above(m, scr, ztop - 1)
    if step is not None:
        K.cut_above(m, rect(m, step, x1, y0, y1), ztop - 2)
    m.paint_top(scr, "glass")
    x, y = m.xy()
    yc = (y0 + y1) / 2.0
    m.paint_top(scr & ((np.mod(np.floor(y - yc + 0.5), mullions) == 0)), frame)
    if step is not None:
        m.paint_top(scr & (np.abs(x - step) < 0.5), frame)
    m.paint_top(H.ring(scr) & ~rect(m, x1 - 1, x1 + 1, -99, 99), frame)
    rng = np.random.default_rng(seed)
    hh = m.heights()
    for (i, j) in zip(*np.nonzero(scr & (x < x0 + 2))):
        if rng.random() < 0.5:
            m.g[i, j, hh[i, j] - 1] = V.M[hot]
    return scr


def front_glass(m, y0, y1, z0, z1, frame=C2, mullions=4, xlim=None):
    """Glass on the front (+x) face between layers z0..z1-1."""
    yc = (y0 + y1) / 2.0

    def fn(y, z, cur):
        if not (z0 <= z < z1):
            return None
        if z == z0 or int(np.floor(y - yc + 0.5)) % mullions == 0:
            return frame
        return "glass"
    wallsx(m, y0, y1, fn, front=True, z0=z0, z1=z1, xlim=xlim)


def skid(m, x, y, z_top, foot=2, mat="steel"):
    """Landing leg from the belly down to layer 0 with a hazard foot pad."""
    for k in range(0, z_top):
        K.v(m, x, y, k, mat if k > 0 else "gunmetal2")
        K.v(m, x + 1, y, k, "gunmetal" if k > 0 else "gunmetal2")
    blk(m, x - foot, x + foot + 1, y - foot, y + foot, 0, 1, "hazard_k")
    blk(m, x - foot + 1, x + foot, y - foot + 1, y + foot - 1, 0, 1, "hazard")


def bell(m, x0, y, zc, r, length=4):
    H.bell(m, x0, y, zc, r, length=length)
    m.anchor("engine", x0, y)


def bells(m, x0, spec, length=5):
    """Thruster bank, bottom to top (keeps recessed mouths intact)."""
    for e in sorted(spec, key=lambda t: t[1]):
        y, zc, r = e[:3]
        dx = e[3] if len(e) > 3 else 0
        bell(m, x0 + dx, y, zc, r, length=length)


def nav_lamps(m, xp, yp, xt, yt, zp=None, zt=None):
    """Red port / green starboard lamps (+ halos) and a white tail lamp, as
    `lights` anchors in that order."""
    for s, core, dim in ((1, "lamp_red", "lamp_red_dim"), (-1, "lamp_green", "lamp_green_dim")):
        if zp is None:
            K.stack(m, xp, yp * s, "steel")
            K.glow(m, xp, yp * s, core, dim)
        else:
            K.v(m, xp, yp * s, zp, core)
            K.v(m, xp - 1, yp * s, zp, dim)
        m.anchor("lights", xp, yp * s)
    if zt is None:
        K.stack(m, xt, yt, "lamp_white")
    else:
        K.v(m, xt, yt, zt, "lamp_white")
    m.anchor("lights", xt, yt)


def cargo_points(m, pts):
    for (px, py) in pts:
        m.anchor("cargo", px, py)


def laser(m, x0, x1, y, zc, r=1.0):
    """Small utility mining laser along +x: steel barrel, green collar, cream
    ring and a hot tip. Returns the tip x."""
    m.cylinder((x0, y, zc), r, x1 - x0, "x", "steel")
    m.cylinder((x0, y, zc), r + 0.7, 2.0, "x", G2)
    m.cylinder((x1 - 3, y, zc), r + 0.45, 1.0, "x", C)
    K.v(m, x1 - 0.5, y, int(zc), "laser")
    K.v(m, x1 - 1.5, y, int(zc), "ember")
    return x1


def turret(m, xc, yc, z0, r=3.0, barrel=5, angle=0.0, cap=C):
    """Point-defence turret: gunmetal ring, cream cap with a green band,
    twin steel barrels. Returns the barrel tip (x, y)."""
    m.cylinder((xc, yc, z0), r + 0.7, 1.0, "z", "gunmetal")
    m.cylinder((xc, yc, z0 + 1), r, 2.0, "z", cap)
    m.cylinder((xc, yc, z0 + 3), r - 1.2, 1.0, "z", DARKER.get(cap, cap))
    x, y = m.xy()
    rr = np.hypot(x - xc, y - yc)
    ca, sa = np.cos(angle), np.sin(angle)
    ax = (x - xc) * ca + (y - yc) * sa
    m.paint_top((rr < r) & (np.abs(ax) < 0.6), G)
    K.paint(m, xc - ca * 0.5, yc - sa * 0.5, "dark")
    for o in (-0.8, 0.8):
        px, py = -sa * o, ca * o
        x1 = xc + ca * (r + barrel) + px
        y1 = yc + sa * (r + barrel) + py
        K.line(m, [(xc + ca * (r - 1) + px, yc + sa * (r - 1) + py), (x1, y1)], z0 + 2, "steel")
        K.v(m, x1, y1, z0 + 2, "dark")
    return xc + ca * (r + barrel), yc + sa * (r + barrel)


def mast(m, x, y, z0, h, lamp="lamp_amber", bars=((2, 2),), mat="steel"):
    return H.mast(m, x, y, z0, h, lamp=lamp, bars=bars, mat=mat)


def dish(m, x, y, z, r=1.6):
    K.dish(m, x, y, z, r=r, mat=C2)


def strut(m, p0, p1, r, mat, **kw):
    """Round 3D strut between centred points p0 and p1."""
    x, y, z = m._grid()
    p0 = np.array(p0, float)
    d = np.array(p1, float) - p0
    L2 = max(float(d @ d), 1e-6)
    t = np.clip(((x - p0[0]) * d[0] + (y - p0[1]) * d[1] + (z - p0[2]) * d[2]) / L2, 0, 1)
    dd = (x - p0[0] - t * d[0]) ** 2 + (y - p0[1] - t * d[1]) ** 2 + (z - p0[2] - t * d[2]) ** 2
    return m.fill(dd <= r * r, mat, **kw)


def chevrons(m, x0, y0, x1, y1, yc=0.0, period=1, point=1):
    K.chevrons(m, x0, y0, x1, y1, yc=yc, period=period, point=point)


def hazard_rect(m, x0, x1, y0, y1, period=1):
    K.hazard(m, x0 + 0.5, y0 + 0.5, x1 - 0.5, y1 - 0.5, period=period)


def gantry(m, x0, x1, y0, y1, z0, z1, mat=C, post=G, lamp=True, hazard=True):
    """Portal gantry across the ship at x0..x1: two posts at the y ends
    (layers z0..z1) and a cross beam on top with a lit underside edge and
    amber lamps at both shoulders."""
    for (a, b) in ((y0, y0 + 2), (y1 - 2, y1)):
        blk(m, x0, x1, a, b, z0, z1, post)
        if hazard:
            def fn(x, z, cur, z0=z0):
                if z0 + 1 <= z <= z0 + 4:
                    return "hazard" if (int(np.floor(x)) + z) % 2 == 0 else "hazard_k"
                return None
            walls2(m, x0, x1, fn, z0=z0, z1=z1, only=(post,))
    blk(m, x0, x1, y0, y1, z1 - 2, z1, mat)
    r = rect(m, x0, x1, y0, y1)
    m.paint_top(H.ring(r), DARKER.get(mat, mat))
    m.paint_top(r & H.grid_mod(m, "y", 4), DARKER.get(mat, mat))
    if lamp:
        K.stack(m, (x0 + x1) / 2.0, y0 + 1, "lamp_amber")
        K.stack(m, (x0 + x1) / 2.0, y1 - 1, "lamp_amber")
