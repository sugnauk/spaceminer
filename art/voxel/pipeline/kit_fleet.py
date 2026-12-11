"""Fleet kit (fleet.py): modules for the industrial fleet vehicles on top of
kit_hulls: crawler treads, horizontal ore / fuel tanks, open ore hoppers,
refinery stacks, rotary cutter drums, a tilted bucket wheel, 3D struts and
glowing beam tubes, lattice drill derricks, landing pads, docking rings,
cargo clamps, launch decks and recessed drone bays.

Coordinates follow kit_hulls: centred voxel coordinates, x forward, y port,
z up; box helpers take cell *edges* (blk covers [x0, x1) x [y0, y1) x layers
[z0, z1)). Point helpers (seg, disc) take continuous coordinates where a
voxel's centre is at (i + 0.5 - cx, j + 0.5 - cy, k + 0.5).
"""
import numpy as np

import voxlib as V
import kit_ships as K
import kit_hulls as H
from kit_hulls import blk, rect


def sym(s, a, b):
    """Span a..b on the +y side mirrored to side s (+1 port, -1 starboard)."""
    return (a, b) if s > 0 else (-b, -a)


def nav(m, xp, yp, xt, yt, zt=None):
    """Red port / green starboard lamps at (xp, +-yp), white tail at (xt, yt)."""
    for s, core, dim in ((1, "lamp_red", "lamp_red_dim"), (-1, "lamp_green", "lamp_green_dim")):
        K.stack(m, xp, yp * s, "steel")
        K.glow(m, xp, yp * s, core, dim)
        m.anchor("lights", xp, yp * s)
    if zt is None:
        K.stack(m, xt, yt, "lamp_white")
    else:
        K.v(m, xt, yt, zt, "lamp_white")
    m.anchor("lights", xt, yt)


def engines(m, x0, pts, length=4):
    """Thruster bells (rear face at x0): pts = [(y, zc, r), ...]."""
    for (y, zc, r) in pts:
        H.bell(m, x0, y, zc, r, length=length)
        m.anchor("engine", x0, y)


def rr(m, xc, yc):
    x, y = m.xy()
    return np.hypot(x - xc, y - yc)


# ------------------------------------------------------------ 3D geometry


def seg(m, p0, p1, r, mat, **kw):
    """Round strut / tube between two points (continuous coords)."""
    x, y, z = m._grid()
    p0 = np.asarray(p0, float)
    d = np.asarray(p1, float) - p0
    L2 = max(float(d @ d), 1e-6)
    t = np.clip(((x - p0[0]) * d[0] + (y - p0[1]) * d[1] + (z - p0[2]) * d[2]) / L2, 0, 1)
    dd = (x - p0[0] - t * d[0]) ** 2 + (y - p0[1] - t * d[1]) ** 2 + (z - p0[2] - t * d[2]) ** 2
    return m.fill(dd <= r * r, mat, **kw)


def beam(m, p0, p1, r=1.6, collars=6):
    """Excavator beam array tube: dim cyan body with a hot core line along
    its top, steel collars every `collars` voxels, a gunmetal root sleeve
    and an orange emitter head with a glowing lens."""
    seg(m, p0, p1, r, "tractor_dim")
    p0 = np.asarray(p0, float)
    p1 = np.asarray(p1, float)
    L = float(np.linalg.norm(p1 - p0))
    n = int(L // collars)
    for k in range(1, n + 1):
        a = p0 + (p1 - p0) * (k * collars / L)
        b = p0 + (p1 - p0) * min((k * collars + 1.0) / L, 1)
        seg(m, a, b, r + 0.5, "steel")
    # hot core line on the top of the tube
    for k in range(int(L * 2)):
        q = p0 + (p1 - p0) * (k / (L * 2))
        i, j = K.ij(m, q[0], q[1])
        col = np.nonzero(m.g[i, j])[0]
        if len(col) and m.g[i, j, col[-1]] == V.M["tractor_dim"]:
            m.g[i, j, col[-1]] = V.M["tractor"]
    seg(m, p0, p0 + (p1 - p0) * (2.0 / L), r + 0.8, "gunmetal")
    seg(m, p1 - (p1 - p0) * (2.0 / L), p1, r + 0.7, "orange")
    seg(m, p1, p1 + (p1 - p0) * (0.8 / L), r - 0.4, "tractor")


def disc(m, c, e1, e2, R, thick, mat, r0=0.0, sector=None, **kw):
    """Annulus r0..R in the plane spanned by unit vectors e1, e2 through c,
    `thick` voxels thick. sector(angle) -> bool mask filter."""
    x, y, z = m._grid()
    p = (x - c[0], y - c[1], z - c[2])
    e1 = np.asarray(e1, float)
    e2 = np.asarray(e2, float)
    n = np.cross(e1, e2)
    u = p[0] * e1[0] + p[1] * e1[1] + p[2] * e1[2]
    w = p[0] * e2[0] + p[1] * e2[1] + p[2] * e2[2]
    d = p[0] * n[0] + p[1] * n[1] + p[2] * n[2]
    r = np.hypot(u, w)
    mask = (np.abs(d) <= thick / 2.0) & (r <= R) & (r >= r0)
    if sector is not None:
        mask &= sector(np.arctan2(w, u))
    return m.fill(mask, mat, **kw)


# ---------------------------------------------------------------- modules


def tread(m, x0, x1, y0, y1, h=5, fender="orange", seed=0):
    """Crawler track unit: rounded gunmetal belt with grousers on top, road
    wheels and hubs on the outer wall, drive sprockets at the ends and an
    orange fender over the inner half."""
    blk(m, x0 + 1, x1 - 1, y0, y1, 0, h, "gunmetal2")
    blk(m, x0, x1, y0, y1, 1, h - 1, "gunmetal2")
    r = rect(m, x0, x1, y0, y1)
    alt = H.grid_mod(m, "x", 2)
    m.paint_top(r & alt, "dark")
    m.paint_top(r & ~alt, "gunmetal")
    zc = (h - 1) / 2.0
    span = x1 - x0 - 2
    nw = max(int(span // 3), 2)
    centres = [x0 + 1.5 + k * (span - 1) / (nw - 1) for k in range(nw)]

    def fn(xx, z):
        d = min(np.hypot(xx - c, (z + 0.5) - zc - 0.5) for c in centres)
        if z == h - 1 or z == 0:
            return "dark" if int(np.floor(xx)) % 2 else None
        if d < 0.8:
            return "steel"
        if d < 1.6:
            return "gunmetal"
        return None
    H.walls(m, x0, x1, fn, only=("gunmetal2",))
    # sprockets: steel ends
    for ex in (x0, x1 - 1):
        blk(m, ex, ex + 1, y0 + 0.5 if y0 + 0.5 < y1 else y0, y1 - 0.5, 2, h - 2, "steel2")
    if fender:
        if y0 < 0 and y1 <= 0:                       # inner half (toward the hull)
            yi = ((y0 + y1) / 2, y1)
        else:
            yi = (y0, (y0 + y1) / 2)
        blk(m, x0 + 2, x1 - 2, yi[0], yi[1], h, h + 1, fender)
        fr = rect(m, x0 + 2, x1 - 2, yi[0], yi[1])
        m.paint_top(fr & H.grid_mod(m, "x", 3), fender + "2" if fender in ("orange", "white", "teal", "rust") else "dark")
        K.paint(m, x0 + 2.5, (yi[0] + yi[1]) / 2, "hazard")
        K.paint(m, x0 + 3.5, (yi[0] + yi[1]) / 2, "hazard_k")


def tank_x(m, x0, x1, y, zc, r, body="white", band="orange", cap="steel", bands=None,
           stencil=True, lamp=True, lit=True, seed=0):
    """Horizontal pressure tank along x: banded body, steel end domes, a
    dark stencil and an amber status lamp on top, a lit gauge strip on the
    sides."""
    m.cylinder((x0, y, zc), r, x1 - x0, "x", body)
    m.cylinder((x0 - 1, y, zc), r - 1.3, 1.0, "x", cap)
    m.cylinder((x1, y, zc), r - 1.3, 1.0, "x", cap)
    if bands is None:
        bands = (x0 + 1, x1 - 2)
    for b in bands:
        m.cylinder((b, y, zc), r + 0.45, 1.0, "x", band)
    x, yy = m.xy()
    top = rect(m, x0 + 2, x1 - 2, y - 0.6, y + 0.6)
    m.paint_top(top & H.grid_mod(m, "x", 2), body + "2" if body in ("white", "orange", "steel", "teal") else "white2")
    if stencil:
        for d in range(3):
            K.paint(m, x0 + 3.5 + d, y + min(r - 2, 2.5), "dark")
    if lamp:
        K.stack(m, x1 - 3.5, y - min(r - 2, 2.5), "lamp_amber")
    if lit:
        zl = int(zc)
        rng = np.random.default_rng(abs(seed))
        for k in range(int(x0 + 3), int(x1 - 2), 2):
            for s in (1, -1):
                i, j = K.ij(m, k + 0.5, y)
                col = np.nonzero(m.g[i, :, zl])[0]
                col = [c for c in col if abs(c + 0.5 - m.cy - y) <= r + 0.5]
                if col:
                    jj = max(col) if s > 0 else min(col)
                    if m.g[i, jj, zl] == V.M[body]:
                        m.g[i, jj, zl] = V.M["window_dim" if rng.random() < 0.8 else "window"]


def hopper(m, x0, x1, y0, y1, z0, z1, wall="orange", rim=None, seed=0, depth=2):
    """Open ore hopper: walls with a trimmed rim and steel corner posts, a
    heap of mixed ore (grey rock, rusty and coppery chunks) mounding up in
    the middle of the well."""
    blk(m, x0, x1, y0, y1, z0, z1, wall)
    outer = rect(m, x0, x1, y0, y1)
    inner = rect(m, x0 + 1, x1 - 1, y0 + 1, y1 - 1)
    K.cut_above(m, inner, z1 - depth)
    m.paint_top(inner, "dark")
    rng = np.random.default_rng(seed)
    x, y = m.xy()
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    hx, hy = (x1 - x0) / 2 - 1, (y1 - y0) / 2 - 1
    ores = ["ore_grey", "rock4", "rock1", "ore_grey", "rust2", "copper", "rock4"]
    for (i, j) in zip(*np.nonzero(inner)):
        u = max(abs(x[i, 0] - cx) / max(hx, 1), abs(y[0, j] - cy) / max(hy, 1))
        n = int(depth - 1 + (1 if u < 0.6 and rng.random() < 0.7 else 0) - (1 if rng.random() < 0.15 else 0))
        for k in range(max(n, 0)):
            m.g[i, j, z1 - depth + k] = V.M[ores[rng.integers(len(ores))]]
    trim = wall + "2" if wall in ("orange", "white") else "steel2"
    m.paint_top(H.ring(outer) & H.grid_mod(m, "x", 2), trim)
    for (px, py) in ((x0 + 0.5, y0 + 0.5), (x0 + 0.5, y1 - 0.5), (x1 - 0.5, y0 + 0.5), (x1 - 0.5, y1 - 0.5)):
        K.paint(m, px, py, rim or "steel")
    H.walls(m, x0, x1, lambda xx, z: trim if (z == z0 + 1 or int(np.floor(xx)) % 3 == 0) else None,
            only=(wall,))


def chimney(m, x, y, z0, h, r=1.6, mat="steel", band="orange", glow="ember", hot="furnace", lamp=False):
    """Refinery stack from layer z0, h layers tall: banded body, catwalk
    ring, dark rim with a glowing ember throat."""
    m.cylinder((x, y, z0), r, h, "z", mat)
    for k in range(2, h - 1, 3):
        m.cylinder((x, y, z0 + k), r + 0.45, 0.9, "z", band)
    m.cylinder((x, y, z0 + h - 3), r + 1.0, 0.9, "z", "gunmetal2")          # catwalk
    m.cylinder((x, y, z0 + h - 1), r + 0.3, 0.9, "z", "gunmetal")
    d = rr(m, x, y)
    K.cut_above(m, d < r - 0.7, z0 + h - 1)
    m.paint_top(d < r - 0.7, glow)
    m.paint_top(d < max(r - 1.6, 0.8), hot)
    if lamp:
        K.v(m, x + r, y, z0 + h - 2, "lamp_amber")
    return z0 + h


def silo(m, x, y, z0, h, r=3.5, body="white", band="orange", cap="steel"):
    """Vertical storage tank with bands and a domed steel cap."""
    m.cylinder((x, y, z0), r, h, "z", body)
    for k in range(1, h - 1, 4):
        m.cylinder((x, y, z0 + k), r + 0.4, 0.9, "z", band)
    m.cylinder((x, y, z0 + h), r - 1.0, 0.9, "z", cap)
    K.v(m, x, y, z0 + h + 1, "steel2")
    d = rr(m, x, y)
    m.paint_top((d < r) & (d > r - 1.0) & H.grid_mod(m, "x", 2), body + "2" if body in ("white", "orange") else "steel2")


def cutter_drum(m, x0, x1, y, zc, r, ring_step=3, teeth=1.3):
    """Rotary cutter drum along x (front at x1): gunmetal core, white tooth
    rings with steel teeth sectors, glowing ember / furnace slots between
    the rings, a stepped front face with radial orange strakes, hub cone
    and a hot tip. Returns the tip x."""
    xg, yg, zg = m._grid()
    a = np.arctan2(zg - zc, yg - y)
    d = np.hypot(yg - y, zg - zc)
    sector = np.mod(np.floor((a + np.pi) / (np.pi / 8)), 2) == 0
    inx = (xg > x0) & (xg < x1)
    m.fill(inx & (d <= r - 0.6), "gunmetal")
    cx = np.floor(xg - x0)
    ringx = inx & (np.mod(cx, ring_step) != 0)
    slot = inx & (np.mod(cx, ring_step) == 0)
    m.fill(ringx & (d <= r), "white")
    m.fill(ringx & (d <= r) & (d > r - 1.0) & (np.mod(cx, ring_step) == ring_step - 1), "white2")
    m.fill(ringx & (d > r) & (d <= r + teeth) & sector, "steel")
    m.fill(ringx & (d > r + teeth - 0.6) & (d <= r + teeth) & sector & (np.mod(cx, ring_step) == 1), "gunmetal2")
    m.fill(slot & (d <= r - 0.6) & (d > r - 1.8), "ember")
    m.fill(slot & (d <= r - 0.6) & (d > r - 1.8) & sector, "furnace")
    # front face: steel disc, radial orange strakes, hub
    face = (xg > x1 - 0.01) & (xg < x1 + 1.0)
    m.fill(face & (d <= r - 0.4), "steel2")
    sp = np.mod(np.floor((a + np.pi) / (np.pi / 4)), 2) == 0
    m.fill(face & (d <= r - 0.4) & (d > r * 0.35) & sp, "orange")
    m.fill(face & (d <= r - 0.4) & (d > r - 1.6) & ~sp, "steel")
    m.fill((xg > x1 + 0.99) & (xg < x1 + 2.0) & (d <= r * 0.45), "gunmetal2")
    m.fill((xg > x1 + 0.99) & (xg < x1 + 2.0) & (d <= r * 0.45) & (d > r * 0.45 - 1.0), "ember")
    m.cylinder((x1 + 2.0, y, zc), r * 0.3, 2.0, "x", "steel", r2=1.0)
    K.v(m, x1 + 4.5, y + 0.5, int(zc), "laser")
    K.v(m, x1 + 4.5, y - 0.5, int(zc), "laser")
    # top slots of the drum glow too (top-down read): repaint top voxels
    top = rect(m, x0, x1, y - r + 1, y + r - 1)
    x, _ = m.xy()
    m.paint_top(top & (np.mod(np.floor(x - x0), ring_step) == 0) & (np.abs(m.xy()[1] - y) < r - 2), "ember")
    return x1 + 5


def bucket_wheel(m, c, R, tilt_deg=55.0, thick=5, nb=12):
    """Bucket wheel facing forward and tilted back by `tilt_deg` from upright,
    so the game's top-down camera sees its face: steel rim, gunmetal spokes,
    an orange-lit hub ring and `nb` toothed buckets round the rim."""
    t = np.radians(tilt_deg)
    e1 = (0.0, 1.0, 0.0)
    e2 = (np.cos(t), 0.0, np.sin(t))
    n = np.cross(e1, e2)                      # points back-up toward the camera
    if n[2] < 0:
        n = -n
    # rim, web plate, spokes, glowing ring, hub
    disc(m, c, e1, e2, R, thick, "gunmetal", r0=R - 2.2)
    disc(m, c, e1, e2, R - 0.8, thick + 1.2, "steel", r0=R - 1.6,
         sector=lambda a: np.mod(np.floor((a + np.pi) / (np.pi / 12)), 2) == 0)
    disc(m, c, e1, e2, R - 2.0, 2.0, "gunmetal2", r0=R * 0.3)
    disc(m, c, e1, e2, R - 2.2, 3.0, "ember", r0=R - 3.4)
    disc(m, c, e1, e2, R - 2.2, 3.2, "furnace", r0=R - 3.2,
         sector=lambda a: np.mod(np.floor((a + np.pi) / (np.pi / 16)), 2) == 0)
    disc(m, c, e1, e2, R - 3.4, thick - 1, "gunmetal", r0=R * 0.3,
         sector=lambda a: np.mod(np.floor((a + np.pi) / (np.pi / 16)), 4) == 0)
    disc(m, c, e1, e2, R - 3.4, thick, "steel2", r0=R * 0.45,
         sector=lambda a: np.mod(np.floor((a + np.pi) / (np.pi / 32)), 8) == 0)
    disc(m, c, e1, e2, R * 0.42, thick + 1, "white", r0=R * 0.3)
    disc(m, c, e1, e2, R * 0.42, thick + 1.8, "orange", r0=R * 0.36,
         sector=lambda a: np.mod(np.floor((a + np.pi) / (np.pi / 6)), 2) == 0)
    disc(m, c, e1, e2, R * 0.3, thick + 2, "ember", r0=R * 0.22)
    disc(m, c, e1, e2, R * 0.3, thick + 2.4, "furnace", r0=R * 0.24,
         sector=lambda a: np.mod(np.floor((a + np.pi) / (np.pi / 6)), 2) == 0)
    disc(m, c, e1, e2, R * 0.22, thick + 3, "gunmetal")
    disc(m, c, e1, e2, R * 0.12, thick + 4, "steel")
    # buckets: boxes past the rim, dark mouths, orange shells, steel teeth
    c = np.asarray(c, float)
    E1, E2 = np.asarray(e1), np.asarray(e2)
    for k in range(nb):
        a0 = k * 2 * np.pi / nb
        rad = E1 * np.cos(a0) + E2 * np.sin(a0)
        tan_ = -E1 * np.sin(a0) + E2 * np.cos(a0)
        p0 = c + rad * (R - 1.5)
        p1 = c + rad * (R + 1.8)
        seg(m, p0, p1, 2.5, "orange")
        seg(m, p1 - tan_ * 1.4, p1 + tan_ * 1.8, 1.6, "orange2")
        seg(m, p1 + rad * 0.6 + tan_ * 1.4, p1 + rad * 1.2 + tan_ * 2.2, 0.9, "steel")
        seg(m, c + rad * (R + 0.6) + tan_ * 1.2, c + rad * (R + 1.4) + tan_ * 1.2, 1.0, "dark")
    return n


def lattice_tower(m, x, y, z0, z1, w0=4.0, w1=2.0, post="steel", bar="gunmetal2", step=4, crown="orange"):
    """Drill derrick: four tapering posts with cross bars every `step`
    layers and an orange crown block with an amber lamp on top."""
    for sx in (1, -1):
        for sy in (1, -1):
            seg(m, (x + sx * w0, y + sy * w0, z0), (x + sx * w1, y + sy * w1, z1), 0.7, post)
    for z in range(z0 + step, z1, step):
        f = (z - z0) / max(z1 - z0, 1)
        w = w0 + (w1 - w0) * f
        for (a, b) in (((1, 1), (1, -1)), ((-1, 1), (-1, -1)), ((1, 1), (-1, 1)), ((1, -1), (-1, -1))):
            seg(m, (x + a[0] * w, y + a[1] * w, z + 0.5), (x + b[0] * w, y + b[1] * w, z + 0.5), 0.55, bar)
    blk(m, x - w1 - 1, x + w1 + 1, y - w1 - 1, y + w1 + 1, z1, z1 + 2, crown)
    cr = rect(m, x - w1 - 1, x + w1 + 1, y - w1 - 1, y + w1 + 1)
    m.paint_top(H.ring(cr) & H.grid_mod(m, "x", 2), crown + "2" if crown in ("orange", "white") else "steel2")
    m.paint_top(rect(m, x - 1, x + 1, y - 1, y + 1), "gunmetal2")
    K.v(m, x + w1 + 0.5, y + w1 + 0.5, z1 + 2, "lamp_amber")
    K.v(m, x - w1 - 0.5, y - w1 - 0.5, z1 + 2, "lamp_red")


def auger(m, x, y, z0, z1, r=2.0, body="steel", flute="brass"):
    """Vertical drill auger: steel shaft with a helical brass flute."""
    xg, yg, zg = m._grid()
    a = np.arctan2(yg - y, xg - x)
    d = np.hypot(xg - x, yg - y)
    zin = (zg > z0) & (zg < z1)
    m.fill(zin & (d <= r - 0.8), body)
    hel = np.mod(a - zg * 0.9, np.pi) < 0.9
    m.fill(zin & (d <= r + 0.4) & (d > r - 1.0) & hel, flute)
    m.cylinder((x, y, z0 - 2), 0.8, 2.0, "z", "gunmetal2", r2=r * 0.7)


def docking_ring(m, xc, yc, r=4.6, lamps=4):
    """Raised docking collar: gunmetal base, steel collar, orange / black
    hazard ring, dark lock with a steel centre, amber lamps round it."""
    d = rr(m, xc, yc)
    x, y = m.xy()
    K.raise_top(m, d < r, "gunmetal", 2)
    K.raise_top(m, (d < r) & (d > r - 1.4), "steel", 1)
    ri = r - 1.4
    m.paint_top((d < ri) & (d > ri - 1.0), "orange")
    m.paint_top((d <= ri) & (d > ri - 1.0) & (np.mod(np.floor(np.arctan2(y - yc, x - xc) / 0.5), 2) == 0), "hazard_k")
    m.paint_top(d <= ri - 1.0, "dark")
    m.paint_top(d <= max(ri - 2.2, 0.8), "steel2")
    for a in range(lamps):
        ang = a * 2 * np.pi / lamps + np.pi / lamps
        K.paint(m, xc + r * 0.86 * np.cos(ang), yc + r * 0.86 * np.sin(ang), "lamp_amber")


def clamp(m, x0, x1, y0, y1, z0, z1, glow=True):
    """Cargo clamp jaw: gunmetal post with a steel-pinned head and a cyan
    gravity-lock glow on top."""
    blk(m, x0, x1, y0, y1, z0, z1 - 1, "gunmetal2")
    blk(m, x0 - 0.5 if x1 - x0 > 1 else x0, x1, y0, y1, z1 - 1, z1, "gunmetal")
    r = rect(m, x0, x1, y0, y1)
    m.paint_top(r & H.grid_mod(m, "x", 2), "steel")
    if glow:
        K.stack(m, (x0 + x1) / 2, (y0 + y1) / 2, "tractor")


def landing_pad(m, xc, yc, r, z0, z1, mark="white"):
    """Raised landing pad: gunmetal drum, deck top, hazard rim, white
    H marking, blue rim lights."""
    m.cylinder((xc, yc, z0), r, z1 - z0, "z", "gunmetal")
    x, y = m.xy()
    d = np.hypot(x - xc, y - yc)
    pad = d < r
    m.paint_top(pad, "deck")
    m.paint_top(pad & (np.mod(np.floor(x + m.cx) + np.floor(y + m.cy), 2) == 0) & (d < r - 2), "deck2")
    rim = pad & (d >= r - 1.2)
    K.hazard(m, xc - r, yc - r, xc + r, yc + r, period=2)
    m.paint_top(pad & (d < r - 1.2), "deck")
    m.paint_top(pad & (d < r - 1.2) & (np.mod(np.floor(x + m.cx) + np.floor(y + m.cy), 2) == 0) & (d < r - 2.2), "deck2")
    m.paint_top(rim & (np.mod(np.floor(np.arctan2(y - yc, x - xc) / 0.25), 2) == 0), "hazard_k")
    m.paint_top(rim & ~(np.mod(np.floor(np.arctan2(y - yc, x - xc) / 0.25), 2) == 0), "hazard")
    ring2 = pad & (np.abs(d - (r - 2.6)) < 0.5)
    m.paint_top(ring2, mark)
    h = r * 0.35
    m.paint_top(rect(m, xc - h - 0.1, xc - h + 1.1, yc - h, yc + h) | rect(m, xc + h - 1.1, xc + h + 0.1, yc - h, yc + h)
                | rect(m, xc - h, xc + h, yc - 0.6, yc + 0.6), mark)
    for k in range(8):
        a = k * np.pi / 4 + np.pi / 8
        K.paint(m, xc + (r - 0.6) * np.cos(a), yc + (r - 0.6) * np.sin(a), "lamp_blue")


def mini_drone(m, x, y, z, s=1, body="white", panel="orange"):
    """Parked 4 x 3 drone (bays / decks): white body, orange cap, blue tail."""
    blk(m, x - 2, x + 2, y - 1.5, y + 1.5, z, z + 1, "gunmetal")
    blk(m, x - 1.5, x + 1.5, y - 1, y + 1, z + 1, z + 2, body)
    K.paint(m, x + 0.5 * s, y, panel)
    K.paint(m, x - 0.5 * s, y, panel)
    K.v(m, x - 1.5 * s, y + 0.5, z, "engine")
    K.v(m, x - 1.5 * s, y - 0.5, z, "engine_dim")


def launch_deck(m, x0, x1, y0, y1, z, lamp_side=None, step=3, point=1):
    """Flat launch deck top at layer z-1: deck plating, painted lanes, blue
    lamps along an edge, hazard chevrons at the launch end."""
    blk(m, x0, x1, y0, y1, 0, z, "gunmetal")
    r = rect(m, x0, x1, y0, y1)
    x, y = m.xy()
    m.paint_top(r, "deck")
    m.paint_top(r & H.grid_mod(m, "x", 4), "deck2")
    yc = (y0 + y1) / 2
    m.paint_top(r & (np.abs(y - yc) < 0.5) & ~H.grid_mod(m, "x", 3, 1) & ~H.grid_mod(m, "x", 3, 2), "white2")
    if point > 0:
        K.chevrons(m, x1 - 2, y0, x1, y1, yc=yc, period=1)
    else:
        K.chevrons(m, x0, y0, x0 + 2, y1, yc=yc, period=1, point=-1)
    if lamp_side is not None:
        ly = (y1 - 0.5) if lamp_side > 0 else (y0 + 0.5)
        for k in np.arange(x0 + 1.5, x1 - 2, step):
            K.paint(m, k, ly, "lamp_blue")
            K.paint(m, k + 1, ly, "engine_dim")


def drone_bay(m, x0, x1, y0, y1, zf, drone=True, s=1):
    """Recessed drone bay cut into whatever is there: floor at layer zf,
    deck plating, blue corner lamps, hazard lip at the open end (+x), a
    parked drone."""
    r = rect(m, x0, x1, y0, y1)
    K.cut_above(m, r, zf)
    blk(m, x0, x1, y0, y1, zf - 1, zf, "deck")
    m.paint_top(r & H.grid_mod(m, "y", 2), "deck2")
    m.paint_top(r & (H.ring(r)), "engine_dim")
    for cx in (x0 + 0.5, x1 - 0.5):
        for cy in (y0 + 0.5, y1 - 0.5):
            K.paint(m, cx, cy, "lamp_blue")
    if drone:
        mini_drone(m, (x0 + x1) / 2, (y0 + y1) / 2, zf, s=s)
