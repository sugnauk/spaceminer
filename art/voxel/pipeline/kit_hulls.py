"""Hull kit for the round-1 player hulls (hulls.py): chunky armour blocks,
thruster bell clusters, rotary drill heads, masts, lit window strips,
radiator panels and the gravity-clamped cargo pod.

Coordinates are centred voxel coordinates as in voxlib (x forward, y port,
z up). Unlike voxlib.Model.box, the helpers here take cell *edges*:
`blk(m, -3, 3, ...)` covers the six cells between x = -3 and x = 3, and
z0..z1 covers layers z0 .. z1-1. Keep model sizes even so edges are integers.
"""
import numpy as np

import voxlib as V
import kit_ships as K


def blk(m, x0, x1, y0, y1, z0, z1, mat, **kw):
    """Box over cells [x0, x1) x [y0, y1) x layers [z0, z1)."""
    return m.box(x0 + 0.1, y0 + 0.1, z0 + 0.1, x1 - 0.1, y1 - 0.1, z1 - 0.1, mat, **kw)


def rect(m, x0, x1, y0, y1):
    x, y = m.xy()
    return (x > x0) & (x < x1) & (y > y0) & (y < y1)


def ring(mask):
    """Rim cells of a 2D mask."""
    inner = np.roll(mask, 1, 0) & np.roll(mask, -1, 0) & np.roll(mask, 1, 1) & np.roll(mask, -1, 1)
    return mask & ~inner


def grid_mod(m, axis, period, phase=0):
    x, y = m.xy()
    c = np.floor((x + m.cx) if axis == "x" else (y + m.cy))
    return np.mod(c + phase, period) == 0


def armour(m, x0, x1, y0, y1, z0, z1, mat="white", trim="white2", bevel=True, under="gunmetal"):
    """Chunky armour block: a gunmetal under-layer, the plate on top with its
    top rim stepped down one voxel (reads as a bevel in the game shader) and
    a seam on the rim."""
    if under and z1 - z0 > 2:
        blk(m, x0 + 0.5, x1 - 0.5, y0 + 0.5, y1 - 0.5, z0, z0 + 1, under)
        z0 += 1
    blk(m, x0, x1, y0, y1, z0, z1, mat)
    r = rect(m, x0, x1, y0, y1)
    if bevel and x1 - x0 > 2 and y1 - y0 > 2:
        e = ring(r)
        K.cut_above(m, e, z1 - 1)
        m.paint_top(e, trim)
    else:
        m.paint_top(ring(r), trim)
    return r


def panel(m, x0, x1, y0, y1, mat="orange", raise_=1, trim="orange2", seam=None):
    """Raised livery panel on whatever is below (one or more voxels thick)."""
    r = rect(m, x0, x1, y0, y1)
    K.raise_top(m, r, mat, raise_)
    if trim:
        m.paint_top(ring(r) & grid_mod(m, "x", 2), trim)
    if seam is not None:
        x, _ = m.xy()
        for s in seam:
            m.paint_top(r & (np.abs(x - s) < 0.5), trim or "white2")
    return r


def windows(m, x0, x1, yrow, lit="window_dim", hot="window", frame="dark", step=2, seed=0):
    """Row of small amber lit windows (paint on the top face) along x at y."""
    rng = np.random.default_rng(seed)
    x = x0 + 0.5
    while x < x1:
        K.paint(m, x, yrow, frame)
        if rng.random() < 0.8:
            K.paint(m, x, yrow, hot if rng.random() < 0.2 else lit)
        x += step


def bell(m, x0, y, zc, r, length=4, housing="gunmetal", rim="engine_rim", lip="gunmetal2",
         glow=("engine_halo", "engine_ring", "engine", "engine_hot"), tint=True, band=("steel2", "steel")):
    """Thruster bell facing -x, rear face at x0, with real depth: a lipped
    mouth opens into a bore 2-3 voxels deep whose walls go from soot at the
    mouth to a glowing rim deep inside, ending in layered glow (halo, bright
    injector ring, core, white-hot centre). Big bells get a dark centre plug
    with a hot tip silhouetted against the glow, mid-size bells a stator
    cross; the housing gets cooling ribs and heat-tinted metal by the lip.
    The engine glows dim to a pilot light when the ship is parked (voxel.gd
    ENGINES_IDLE). `glow` = (halo, ring, core, centre) materials."""
    halo, ring_, core, hot = glow
    m.cylinder((x0 + 1.0, y, zc), r + 0.45, length, "x", housing)
    xg, yg, zg = m._grid()
    rr = np.hypot(yg - y, zg - zc)
    a = np.arctan2(zg - zc, yg - y)
    # cooling ribs: two raised bands, notched every 45 degrees
    notch = np.mod(np.floor((a + np.pi) / (np.pi / 4)), 2) == 0
    for bx in ([0.55] if length < 4 else [0.4, 0.75]):
        xb = x0 + 1.0 + length * bx
        rib = (xg > xb - 0.5) & (xg < xb + 0.5) & (rr <= r + 0.8) & (rr > r - 0.5)
        m.fill(rib & ~notch, band[0])
        m.fill(rib & notch, band[1])
    # heat tint on the housing just ahead of the lip
    if tint:
        shell = (xg > x0 + 1.0) & (xg < x0 + 2.0) & (rr > r - 0.2) & (rr <= r + 0.5)
        m.fill(shell, "heat_blue", only_solid=True)
        shell2 = (xg > x0 + 2.0) & (xg < x0 + 3.0) & (rr > r - 0.2) & (rr <= r + 0.5)
        m.fill(shell2 & (np.mod(np.floor((a + np.pi) * 3), 3) != 0), "heat_gold", only_solid=True)
    # lip ring, flared a touch wider than the housing, its outer edge in
    # nozzle petals (alternating bright and dark flaps)
    m.cylinder((x0, y, zc), r + 0.2, 1.1, "x", lip)
    # the bore
    small = r < 2.6                      # small bells: shallow, mostly glow
    rb = max(r - (0.5 if small else 0.75), 0.9)
    depth = 1 if small else (2 if r < 3.4 else 3)
    depth = int(min(depth, max(length - 1, 1)))
    xin = (xg > x0) & (xg < x0 + depth)
    m.fill(xin & (rr < rb), "empty")
    wall = xin & (rr >= rb) & (rr < rb + 1.0)
    m.fill(wall & (xg < x0 + 1.0), "soot", only_solid=True)
    if depth > 1:
        m.fill(wall & (xg > x0 + 1.0), rim, only_solid=True)
    if not small:
        petals = np.mod(np.floor((a + np.pi) / (np.pi / (6 if r < 3.5 else 8))), 2) == 0
        edge = (xg > x0) & (xg < x0 + 1.0) & (rr > r - 0.5) & (rr <= r + 0.2)
        m.fill(edge & petals, "bare_metal", only_solid=True)
    # layered glow at the bottom of the bore
    back = (xg > x0 + depth) & (xg < x0 + depth + 1.0)
    m.fill(back & (rr < rb), halo)
    m.fill(back & (rr < rb * (0.92 if small else 0.8)), ring_)
    m.fill(back & (rr < max(rb * (0.55 if small else 0.42), 0.6)), core)
    m.fill(back & (rr < max(min(rb * 0.2, 1.0), 0.5)), hot)
    if r >= 3.2 and depth >= 2:
        # centre plug: dark spike from the back plate toward the mouth, hot tip
        plug = (xg > x0 + 1.0) & (xg < x0 + depth) & (rr < 1.0)
        m.fill(plug, "gunmetal2")
        m.fill((xg > x0 + 1.0) & (xg < x0 + 2.0) & (rr < 0.75), core)
    elif r >= 2.4 and depth >= 2:
        # stator cross just in front of the glow
        st = (xg > x0 + depth - 1.0) & (xg < x0 + depth) & (rr < rb) & \
            ((np.abs(yg - y) < 0.5) | (np.abs(zg - zc) < 0.5)) & (rr > 0.8)
        m.fill(st, "dark")


def drill_head(m, x0, y, zc, r, length=6, tip="laser", crown=2):
    """Rotary cutter head pointing +x from x0: gunmetal collar, a white
    toothed crown (notched every 30 degrees, steel teeth biting forward), an
    orange-lit ring on its face, a stepped steel / gunmetal cone and a hot
    tip. Returns the tip x."""
    xg, yg, zg = m._grid()
    a = np.arctan2(zg - zc, yg - y)
    rr = np.hypot(yg - y, zg - zc)
    sector = np.mod(np.floor((a + np.pi) / (np.pi / 6)), 2) == 0
    m.cylinder((x0, y, zc), r - 0.6, 1.0, "x", "gunmetal")
    xf = x0 + 1.0 + crown
    m.cylinder((x0 + 1.0, y, zc), r + 0.7, float(crown), "x", "white")
    ring_ = (xg > x0 + 1.0) & (xg < xf) & (rr > r - 0.4) & (rr < r + 0.8)
    m.fill(ring_ & sector, "gunmetal2", only_solid=True)
    m.fill(ring_ & ~sector & (xg > xf - 1), "white2", only_solid=True)
    m.fill((xg > xf) & (xg < xf + 1.0) & (rr > r - 0.8) & (rr < r + 0.6) & ~sector, "steel")
    m.fill((xg > xf - 1.0) & (xg < xf) & (rr > r - 2.4) & (rr < r - 0.9), "ember", only_solid=True)
    m.fill((xg > xf - 1.0) & (xg < xf) & (rr > r - 2.4) & (rr < r - 0.9) & sector, "orange", only_solid=True)
    seg = max(length / 3.0, 1.0)
    for k, mat in enumerate(("steel", "gunmetal2", "steel")):
        rk = max(r - 1.6 - k * (r - 1.6) / 3.0, 0.9)
        m.cylinder((xf + k * seg, y, zc), rk, seg, "x", mat)
    xt = xf + length
    K.v(m, xt - 0.5, y + 0.5, int(zc), tip)
    K.v(m, xt - 0.5, y - 0.5, int(zc), tip)
    K.v(m, xt - 1.5, y + 0.5, int(zc), "ember")
    return xt


def mast(m, x, y, z0, h, lamp="lamp_amber", bars=((2, 2),), mat="steel"):
    """Thin mast of h voxels from layer z0 with cross bars (layer offset,
    half span) and a lamp on top. Returns the top layer."""
    for k in range(h):
        K.v(m, x, y, z0 + k, mat)
    for off, span in bars:
        for d in range(1, span + 1):
            K.v(m, x, y + d, z0 + off, "steel2")
            K.v(m, x, y - d, z0 + off, "steel2")
        K.v(m, x, y + span, z0 + off + 1, "dark")
        K.v(m, x, y - span, z0 + off + 1, "dark")
    if lamp:
        K.v(m, x, y, z0 + h, lamp)
    return z0 + h


def radiator(m, x0, x1, y0, y1, z0, z1, frame="orange", fin="radiator", gap="dark", axis="y"):
    """Radiator panel: orange frame, alternating raised fins and dark gaps."""
    blk(m, x0, x1, y0, y1, z0, z1, frame)
    r = rect(m, x0 + 1, x1 - 1, y0 + 1, y1 - 1)
    alt = grid_mod(m, axis, 2)
    K.cut_above(m, r & alt, z1 - 1)
    m.paint_top(r & alt, gap)
    m.paint_top(r & ~alt, fin)
    m.paint_top(ring(rect(m, x0, x1, y0, y1)) & grid_mod(m, "x" if axis == "y" else "y", 3), "orange2")


def hazard_edge(m, x0, x1, y0, y1, period=1):
    K.hazard(m, x0 + 0.5, y0 + 0.5, x1 - 0.5, y1 - 0.5, period=period)


# --------------------------------------------------------------- cargo pod

POD_L, POD_W, POD_H = 12, 9, 7          # footprint x, y and body height (voxels)


def cargo_pod(m, xc, yc, z0=0, lid=True, clamp=True, flip=False, seed=3):
    """Modular orange/white ore container (12 x 9 footprint) with its centre
    at (xc, yc), resting on layer z0: white end frames and ribs, orange side
    panels, a dark hatch, clamp lugs on the inboard side and a cyan
    gravity-clamp emitter on top. `flip` puts the lugs on -y (mount side)."""
    hx, hy = POD_L / 2, POD_W / 2
    s = -1 if flip else 1
    # chassis and body
    blk(m, xc - hx + 0.5, xc + hx - 0.5, yc - hy + 0.5, yc + hy - 0.5, z0, z0 + 1, "gunmetal")
    blk(m, xc - hx + 1, xc + hx - 1, yc - hy, yc + hy, z0 + 1, z0 + POD_H - 1, "orange")
    # white end frames (chunky)
    for ex in (xc - hx, xc + hx - 2):
        blk(m, ex, ex + 2, yc - hy, yc + hy, z0, z0 + POD_H, "white")
        r = rect(m, ex, ex + 2, yc - hy, yc + hy)
        m.paint_top(ring(r) & grid_mod(m, "y", 2), "white2")
    # rib across the middle
    blk(m, xc - 0.5, xc + 0.5, yc - hy, yc + hy, z0 + 1, z0 + POD_H - 1, "white2")
    # orange lid: two panels with seams, a dark hatch on one
    body = rect(m, xc - hx + 2, xc + hx - 2, yc - hy, yc + hy) & ~rect(m, xc - 0.5, xc + 0.5, -99, 99)
    m.paint_top(ring(body), "orange2")
    m.paint_top(rect(m, xc - hx + 2, xc - 0.5, yc - 3, yc + 3) & grid_mod(m, "y", 2), "orange2")
    hatch = rect(m, xc + 1.0, xc + hx - 3.0, yc - 2.0, yc + 2.0)
    K.raise_top(m, hatch, "gunmetal")
    m.paint_top(ring(hatch), "dark")
    K.paint(m, xc + 2.5, yc, "hazard")
    # side walls: lower seam band, panel seams, a black stencil block
    def side(xx, z):
        c = int(np.floor(xx - xc))
        if z == z0 + 2:
            return "orange2"
        if z == z0 + 4 and -4 <= c <= -2:
            return "dark"
        if c % 3 == 0:
            return "orange2"
        return None
    walls(m, xc - hx, xc + hx, side, only=("orange",))
    # stencil marks (black) and an amber status light
    K.paint(m, xc - 4.5, yc - 3.5 * s, "dark")
    K.paint(m, xc - 3.5, yc - 3.5 * s, "dark")
    K.paint(m, xc - 2.5, yc - 3.5 * s, "dark")
    K.stack(m, xc + hx - 1.5, yc - (hy - 1.5) * s, "lamp_amber")
    # clamp lugs on the mount side (+y unless flipped): gunmetal jaws
    for lx in (xc - hx + 2.5, xc + hx - 2.5):
        ly0 = yc + hy if s > 0 else yc - hy - 1
        blk(m, lx - 1, lx + 1, ly0, ly0 + 1, z0 + 1, z0 + 5, "gunmetal2")
        blk(m, lx - 1, lx + 1, ly0 - s, ly0 + 1 - s, z0 + POD_H, z0 + POD_H + 1, "gunmetal2")
        K.v(m, lx - 0.5, yc + s * (hy + 0.5), z0 + 5, "steel")
        K.v(m, lx + 0.5, yc + s * (hy + 0.5), z0 + 5, "steel")
    if clamp:
        # gravity-clamp emitter on top: steel collar, cyan ring, hot core
        cx, cy = xc - 3.0, yc + 0.0
        x, y = m.xy()
        rr = np.hypot(x - cx, y - cy)
        K.raise_top(m, rr < 2.3, "steel")
        m.paint_top((rr < 2.3) & (rr >= 1.5), "steel2")
        m.paint_top(rr < 1.5, "tractor_dim")
        K.stack(m, cx, cy, "tractor")
        return (cx, cy)
    return None


def walls(m, x0, x1, fn, only=("white",), sides=(1, -1), z0=0, z1=None):
    """Repaint the outermost voxel of each (x, z) row on the port (+1) and/or
    starboard (-1) wall: fn(x, z) -> material name or None. Only voxels whose
    material is in `only` are changed (keeps fitted details intact). The 40
    degree camera sees these side faces, so seams, bands and lit windows here
    add a lot of density."""
    ids = {V.M[o] for o in only}
    z1 = m.sz if z1 is None else z1
    for i in range(m.sx):
        xc = i + 0.5 - m.cx
        if not (x0 < xc < x1):
            continue
        for k in range(z0, z1):
            col = np.nonzero(m.g[i, :, k])[0]
            if len(col) == 0:
                continue
            for s in sides:
                j = col[-1] if s > 0 else col[0]
                if int(m.g[i, j, k]) in ids:
                    mat = fn(xc, k)
                    if mat:
                        m.g[i, j, k] = V.M[mat]


def wall_x(m, y0, y1, fn, only=("white",), front=True, z0=0, z1=None):
    """Same for the front (+x, front=True) or rear wall in a y range."""
    ids = {V.M[o] for o in only}
    z1 = m.sz if z1 is None else z1
    for j in range(m.sy):
        yc = j + 0.5 - m.cy
        if not (y0 < yc < y1):
            continue
        for k in range(z0, z1):
            col = np.nonzero(m.g[:, j, k])[0]
            if len(col) == 0:
                continue
            i = col[-1] if front else col[0]
            if int(m.g[i, j, k]) in ids:
                mat = fn(yc, k)
                if mat:
                    m.g[i, j, k] = V.M[mat]


def hull_walls(m, x0, x1, ztop, seams=6, band=True, lit=None, only=("white",), seed=0):
    """Standard white side-wall treatment: panel seams every `seams` cells,
    a gunmetal band one voxel below the top, an orange-trim stripe low down
    and (optionally) a row of amber lit ports at layer `lit`."""
    rng = np.random.default_rng(seed)
    lit_cells = {}

    def fn(x, z):
        c = int(np.floor(x))
        if band and z == ztop - 2:
            return "white2"
        if z == 2:
            return "gunmetal2" if c % 2 else "gunmetal"
        if lit is not None and z == lit and c % 3 == 0:
            if c not in lit_cells:
                lit_cells[c] = rng.random()
            v = lit_cells[c]
            return "window" if v < 0.15 else ("window_dim" if v < 0.85 else "dark")
        if c % seams == 0:
            return "white2"
        return None
    walls(m, x0, x1, fn, only=only)
