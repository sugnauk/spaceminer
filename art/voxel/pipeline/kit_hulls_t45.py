"""Capital-ship kit for the tier 4-5 player hulls (hulls_t45.py), built on
kit_hulls (round 1): thruster banks, capital mining emitters, turrets,
horizontal ring structures, container racks, landing pads, lattice cranes,
flight decks, phase vanes, reactor stacks, refinery blocks and bridges.

Coordinates and edge conventions as in kit_hulls: centred voxel coords,
x forward, y port, z up; box helpers take cell *edges* (`blk`), z0..z1 are
layers [z0, z1).
"""
import numpy as np

import voxlib as V
import kit_ships as K
import kit_hulls as H
from kit_hulls import blk, rect


# ------------------------------------------------------------------ basics


def poly2d(m, pts):
    """2D inside mask of a polygon in centred (x, y) coords."""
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
    """Mirror +y polygon points to side s."""
    return [(px, py * s) for (px, py) in pts]


def layers(m, mask2d, z0, z1, mat, **kw):
    """Fill a 2D mask between layers [z0, z1)."""
    z = np.arange(m.sz)
    mask = mask2d[:, :, None] & ((z >= z0) & (z < z1))[None, None, :]
    return m.fill(mask, mat, **kw)


def bells(m, x0, spec, length=5):
    """Thruster bank: spec = [(y, zc, r[, dx])], built bottom to top so a
    lower bell's recessed mouth never cuts an upper one. One "engine" anchor
    per bell, at its rear face."""
    for e in sorted(spec, key=lambda t: t[1]):
        y, zc, r = e[:3]
        dx = e[3] if len(e) > 3 else 0
        H.bell(m, x0 + dx, y, zc, r, length=length)
        m.anchor("engine", x0 + dx, y)


def lit_wall(m, x0, x1, row, only=("white",), step=3, seed=0, sides=(1, -1)):
    """A row of amber lit ports on the side walls at layer `row`."""
    rng = np.random.default_rng(seed)
    memo = {}

    def fn(x, z):
        c = int(np.floor(x))
        if z != row or c % step:
            return None
        if c not in memo:
            memo[c] = rng.random()
        v = memo[c]
        return "window" if v < 0.18 else ("window_dim" if v < 0.85 else "dark")
    H.walls(m, x0, x1, fn, only=only, sides=sides)


def band_wall(m, x0, x1, rows, mat, only=("white",), every=1, sides=(1, -1)):
    """Paint whole side-wall bands at the given layers (every n cells)."""
    rows = set(rows)
    H.walls(m, x0, x1, lambda x, z: mat if z in rows and int(np.floor(x)) % every == 0 else None,
            only=only, sides=sides)


# ------------------------------------------------------------- equipment


def emitter(m, x0, y, zc, r=3.0, length=10, tip="laser"):
    """Capital mining beam emitter pointing +x from x0: a gunmetal mount
    collar, white housing with an orange band, a steel focusing barrel with
    gunmetal rings and a hot lens. Returns the tip x."""
    m.cylinder((x0, y, zc), r + 1.2, 2.0, "x", "gunmetal")
    hl = max(int(length * 0.45), 3)
    m.cylinder((x0 + 2, y, zc), r + 0.3, float(hl), "x", "white")
    m.cylinder((x0 + 2 + hl * 0.5, y, zc), r + 0.7, 1.0, "x", "orange")
    m.cylinder((x0 + 2 + hl - 1, y, zc), r + 0.5, 1.0, "x", "white2")
    xb = x0 + 2 + hl
    bl = length - hl
    m.cylinder((xb, y, zc), max(r - 1.0, 1.0), float(bl), "x", "steel")
    for k in range(1, bl - 1, 3):
        m.cylinder((xb + k, y, zc), max(r - 0.3, 1.3), 1.0, "x", "gunmetal2")
    xt = xb + bl
    m.cylinder((xt - 1, y, zc), max(r - 0.4, 1.3), 1.0, "x", "ember")
    m.cylinder((xt - 1, y, zc), max(r - 1.6, 0.8), 1.0, "x", tip)
    return xt


def turret(m, xc, yc, z0, r=3.5, barrel=7, twin=True, cap="white", angle=0.0, tip="dark"):
    """Weapon turret: gunmetal ring, white domed cap with an orange stripe,
    twin steel barrels at layer z0+2 pointing along `angle` (radians from
    +x). Returns the barrel tip (x, y)."""
    m.cylinder((xc, yc, z0), r + 0.7, 1.0, "z", "gunmetal")
    m.cylinder((xc, yc, z0 + 1), r, 2.0, "z", cap)
    m.cylinder((xc, yc, z0 + 3), r - 1.3, 1.0, "z", "white2" if cap == "white" else cap)
    x, y = m.xy()
    rr = np.hypot(x - xc, y - yc)
    ca, sa = np.cos(angle), np.sin(angle)
    ax = (x - xc) * ca + (y - yc) * sa
    m.paint_top((rr < r) & (np.abs(ax) < 0.6), "orange")
    K.paint(m, xc - ca * 0.5, yc - sa * 0.5, "dark")
    offs = (-1.0, 1.0) if twin else (0.0,)
    for o in offs:
        px, py = -sa * o, ca * o
        x1 = xc + ca * (r + barrel) + px
        y1 = yc + sa * (r + barrel) + py
        K.line(m, [(xc + ca * (r - 1) + px, yc + sa * (r - 1) + py), (x1, y1)], z0 + 2, "steel")
        K.v(m, xc + ca * (r + 0.5) + px, yc + sa * (r + 0.5) + py, z0 + 2, "gunmetal2")
        K.v(m, x1, y1, z0 + 2, tip)
    return xc + ca * (r + barrel), yc + sa * (r + barrel)


def drill_turret(m, xc, yc, z0, r=4.0, head=3.4, length=5):
    """Drill turret: gunmetal base ring, white housing and a rotary drill
    head pointing +x. Returns the tip x."""
    m.cylinder((xc, yc, z0), r + 0.7, 1.0, "z", "gunmetal")
    m.cylinder((xc, yc, z0 + 1), r, 4.0, "z", "white")
    x, y = m.xy()
    rr = np.hypot(x - xc, y - yc)
    m.paint_top((rr < r) & (rr > r - 1.2), "white2")
    m.paint_top((rr < r - 1.2) & (x < xc) , "orange")
    m.paint_top((rr < r - 1.2) & (x < xc) & (np.abs(y - yc) < 0.6), "orange2")
    m.paint_top((rr < r - 1.2) & (rr > r - 2.2) & (x >= xc), "gunmetal")
    K.paint(m, xc - r + 1.5, yc, "lamp_amber")
    return H.drill_head(m, xc + r - 1.5, yc, z0 + 3.5, head, length=length)


def hring(m, xc, z0, z1, r_in, r_out, seg=12, mat="white", joint="gunmetal",
          inner=("window_dim", "dark"), panel="orange", yc=0.0, skip=None, rim="white2"):
    """Horizontal ring structure around (xc, yc): white armour segments
    split by gunmetal joints, orange panels on alternate segments, a lit
    inner face (amber slits) and a gunmetal band on the outer face.
    `skip(angle)` -> True leaves a gap."""
    xg, yg, zg = m._grid()
    rr = np.hypot(xg - xc, yg - yc)
    a = np.arctan2(yg - yc, xg - xc)
    body = (rr >= r_in) & (rr <= r_out) & (zg >= z0) & (zg < z1)
    if skip is not None:
        body &= ~skip(a)
    m.fill(body, mat)
    step = 2 * np.pi / seg
    fa = np.mod(a + np.pi, step) / step
    jt = body & ((fa < 0.12) | (fa > 0.88))
    m.fill(jt, joint)
    # outer and inner faces
    m.fill(body & ~jt & (rr > r_out - 1.0) & (np.floor(zg) == z0 + 1), "gunmetal2")
    m.fill(body & ~jt & (rr > r_out - 1.0) & (np.floor(zg) == z1 - 2), rim or mat)
    if inner:
        lit = body & ~jt & (rr < r_in + 1.0) & (zg > z0 + 1.5) & (zg < z1 - 1.5)
        k = np.floor(a / (step / 4))
        m.fill(lit & (np.mod(k, 2) == 0), inner[0])
        m.fill(lit & (np.mod(k, 2) == 1), inner[1])
    # top: seam lines and orange panels on alternate segments
    x, y = m.xy()
    rr2 = np.hypot(x - xc, y - yc)
    a2 = np.arctan2(y - yc, x - xc)
    seg2 = np.floor((a2 + np.pi) / step)
    fa2 = np.mod(a2 + np.pi, step) / step
    top = (rr2 >= r_in) & (rr2 <= r_out)
    if skip is not None:
        top &= ~skip(a2)
    mid = top & (rr2 > r_in + 1.2) & (rr2 < r_out - 1.2) & (fa2 > 0.25) & (fa2 < 0.75)
    if panel:
        K.raise_top(m, mid & (np.mod(seg2, 2) == 0), panel)
        m.paint_top(mid & (np.mod(seg2, 2) == 0) & ((fa2 < 0.32) | (fa2 > 0.68)), panel + "2" if panel in ("orange",) else panel)
    if rim:
        m.paint_top(top & ((rr2 < r_in + 0.8) | (rr2 > r_out - 0.8)) & ~((fa2 < 0.12) | (fa2 > 0.88)), rim)
    return top


def tank(m, x0, x1, y, zc, r, mat="white", band="gunmetal", stripe="orange", every=4):
    """Horizontal storage tank along x with banded rings and one orange band."""
    m.cylinder((x0, y, zc), r, float(x1 - x0), "x", mat)
    for xb in range(int(x0) + 1, int(x1) - 1, every):
        m.cylinder((xb, y, zc), r + 0.45, 1.0, "x", band)
    m.cylinder(((x0 + x1) / 2.0, y, zc), r + 0.3, 2.0, "x", stripe)
    m.cylinder((x1 - 1, y, zc), r - 0.8, 1.0, "x", "white2")


def container(m, x0, x1, y0, y1, z0, z1, body="orange", seed=0):
    """Rack container: coloured box, white end frames, seams and a strap,
    stencil marks and the odd amber status lamp."""
    rng = np.random.default_rng(abs(int(seed)))
    trim = {"orange": "orange2", "white": "white2", "steel": "steel2", "teal": "teal2",
            "gunmetal": "gunmetal2", "rust": "rust2"}[body]
    blk(m, x0 + 1, x1 - 1, y0, y1, z0, z1, body)
    for ex in (x0, x1 - 1):
        blk(m, ex, ex + 1, y0, y1, z0, z1 + 1, "white" if body != "white" else "steel")
    r = rect(m, x0 + 1, x1 - 1, y0, y1)
    m.paint_top(H.ring(r), trim)
    x, y = m.xy()
    m.paint_top(r & (np.abs(x - (x0 + x1) / 2.0) < 0.5), "dark")
    if rng.random() < 0.5:
        for d in range(3):
            K.paint(m, x0 + 2.5 + d, y0 + 1.5, "dark")
    if rng.random() < 0.3:
        K.stack(m, x1 - 2.5, y1 - 1.5, "lamp_amber")


def pad(m, xc, yc, r, mat="deck2"):
    """Landing pad on top of the deck: raised plate, white rim, hazard ring,
    white circle and H marking, lamps around the rim."""
    x, y = m.xy()
    rr = np.hypot(x - xc, y - yc)
    K.raise_top(m, rr < r, mat)
    m.paint_top((rr < r) & (rr >= r - 1.0), "white2")
    a = np.arctan2(y - yc, x - xc)
    hz = (rr < r - 1.0) & (rr >= r - 2.2)
    m.paint_top(hz & (np.mod(np.floor(a / 0.35), 2) == 0), "hazard")
    m.paint_top(hz & (np.mod(np.floor(a / 0.35), 2) == 1), "hazard_k")
    ri = r * 0.55
    m.paint_top((rr < ri) & (rr >= ri - 1.0), "white")
    hw = max(int(ri * 0.5), 2)
    m.paint_top((np.abs(y - yc) < hw) & (np.abs(x - xc - hw + 0.5) < 0.6) & (rr < ri), "white")
    m.paint_top((np.abs(y - yc) < hw) & (np.abs(x - xc + hw - 0.5) < 0.6) & (rr < ri), "white")
    m.paint_top((np.abs(y - yc) < 0.6) & (np.abs(x - xc) < hw), "white")
    for k in range(8):
        aa = k * np.pi / 4 + np.pi / 8
        K.paint(m, xc + (r - 0.6) * np.cos(aa), yc + (r - 0.6) * np.sin(aa),
                "lamp_amber" if k % 2 else "lamp_white")


def crane(m, base, tip, z, mast_h, cable=5, mats=("orange", "white2")):
    """Lattice crane: a gunmetal mast from the deck under `base` up to layer
    z, a two-voxel-deep boom to `tip` in alternating orange / white cells
    with dark ties, and a hook block hanging `cable` voxels below the tip."""
    bx, by = base
    tx, ty = tip
    for k in range(z - mast_h, z + 2):
        for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1)):
            K.v(m, bx - 0.5 + dx, by - 0.5 + dy, k, "gunmetal" if k < z else "steel")
    blk(m, bx - 2, bx + 2, by - 2, by + 2, z + 1, z + 3, "orange")      # slewing house
    K.v(m, bx - 1.5, by, z + 3, "window_dim")
    n = int(max(abs(tx - bx), abs(ty - by)) * 2) + 1
    L0 = np.hypot(tx - bx, ty - by)
    ux0, uy0 = (tx - bx) / L0, (ty - by) / L0
    for i, t in enumerate(np.linspace(0, 1, n)):
        px, py = bx + (tx - bx) * t, by + (ty - by) * t
        mat = mats[int(t * n / 3) % 2]
        for o in (-0.5, 0.5):
            qx, qy = px - uy0 * o, py + ux0 * o
            K.v(m, qx, qy, z + 2, mat)
            K.v(m, qx, qy, z + 1, "dark" if int(t * n) % 3 == 0 else mat)
    # counter-jib behind the mast
    L = np.hypot(tx - bx, ty - by)
    ux, uy = (tx - bx) / L, (ty - by) / L
    for d in np.linspace(0, 5, 11):
        K.v(m, bx - ux * d, by - uy * d, z + 2, "gunmetal")
    blk(m, bx - ux * 5 - 1.5, bx - ux * 5 + 1.5, by - uy * 5 - 1.5, by - uy * 5 + 1.5, z, z + 3, "steel2")
    for k in range(1, cable):
        K.v(m, tx, ty, z + 1 - k, "steel2")
    K.v(m, tx, ty, z + 1 - cable, "hazard")
    K.v(m, tx + 0.9, ty, z + 1 - cable, "hazard_k")
    K.v(m, tx, ty, z + 3, "lamp_amber")


def flight_deck(m, x0, x1, y0, y1, z0, z1, s, bays=3):
    """Carrier flight deck on side s: gunmetal underside, deck plating with
    a dashed centre line, white edge trim, blue edge lamps, hazard chevrons
    at the aft end and drone-bay mouths (dark, amber-lit) on the deck."""
    blk(m, x0 + 1, x1 - 1, y0, y1, z0, z0 + 1, "gunmetal2")
    blk(m, x0, x1, y0, y1, z0 + 1, z1, "deck")
    r = rect(m, x0, x1, y0, y1)
    x, y = m.xy()
    yc = (y0 + y1) / 2.0
    m.paint_top(r & H.grid_mod(m, "x", 6), "deck2")
    m.paint_top(r & (np.abs(np.abs(y - yc) - (y1 - y0) / 4.0) < 0.5), "deck2")
    m.paint_top(H.ring(r), "white2")
    m.paint_top(r & (np.abs(y - yc) < 0.6) & (np.mod(np.floor(x), 4) < 2) & (x > x0 + 8), "white")
    yo = y1 - 0.5 if s > 0 else y0 + 0.5
    yi = y0 + 0.5 if s > 0 else y1 - 0.5
    for xx in np.arange(x0 + 2.5, x1 - 1, 4):
        K.paint(m, xx, yo, "lamp_blue")
        K.paint(m, xx, yi, "engine_dim")
    K.chevrons(m, x0 + 1, y0 + 1, x0 + 6, y1 - 1, yc=yc, period=1, point=1)
    # drone bays: recessed dark lift wells with amber-lit rims, a parked
    # drone (white / teal) beside each, landing circle aft of each well
    bl = (x1 - x0 - 14) / bays
    for b in range(bays):
        bx0 = x0 + 9 + b * bl
        mouth = rect(m, bx0, bx0 + 8, yc - 3, yc + 3)
        K.cut_above(m, mouth, z1 - 2)
        m.paint_top(mouth, "dark")
        m.paint_top(mouth & H.grid_mod(m, "x", 2) & (np.abs(y - yc) < 2), "gunmetal2")
        rim = H.ring(rect(m, bx0 - 1, bx0 + 9, yc - 4, yc + 4)) & ~mouth
        m.paint_top(rim, "white2")
        m.paint_top(rim & H.grid_mod(m, "x", 3), "window")
        for cx_ in (bx0 - 0.5, bx0 + 8.5):
            for cy_ in (yc - 3.5, yc + 3.5):
                K.paint(m, cx_, cy_, "hazard")
        # parked drone on the deck past the well
        dx = bx0 + 12
        dy = yc + 2.5 * (1 if b % 2 else -1)
        blk(m, dx - 1.5, dx + 1.5, dy - 1.5, dy + 1.5, z1, z1 + 2, "white")
        K.paint(m, dx + 1, dy, "teal")
        K.paint(m, dx - 1, dy, "engine_dim")
        rr = np.hypot(x - (bx0 + 13), y - (yc - 2.5 * (1 if b % 2 else -1)))
        m.paint_top((rr < 3.0) & (rr >= 2.2) & r, "white2")
    return r


def vane(m, s, pts, z0, z1, body="gunmetal2", edge="tractor_dim", hot="tractor", nodes=3, outer_y=None):
    """Phase vane on side s from +y polygon pts: dark body, cyan rim line on
    top, hot cyan nodes along the outermost edge."""
    msk = poly2d(m, mir(pts, s))
    layers(m, msk, z0, z1, "dark")
    layers(m, msk, z1 - 1, z1, body)
    m.paint_top(H.ring(msk), edge)
    x, y = m.xy()
    ys = np.where(msk, np.abs(y), -1)
    ymax = ys.max() if outer_y is None else outer_y
    tipm = msk & (np.abs(y) > ymax - 1.2)
    m.paint_top(tipm, hot)
    # inner spine line
    xs = [p[0] for p in pts]
    return msk


def stack(m, x, y, z0, h, r, glow="tractor", dim="tractor_dim", mat="steel"):
    """Reactor / exhaust stack: banded steel cylinder with a glowing cap."""
    m.cylinder((x, y, z0), r, float(h), "z", mat)
    for k in range(z0 + 1, z0 + h - 1, 3):
        m.cylinder((x, y, k), r + 0.6, 1.0, "z", "gunmetal2")
    m.cylinder((x, y, z0 + h - 1), r + 0.5, 1.0, "z", "white")
    xx, yy = m.xy()
    rr = np.hypot(xx - x, yy - y)
    m.paint_top(rr < r - 0.6, dim)
    m.paint_top(rr < max(r - 2.0, 0.8), glow)


def refinery(m, x0, x1, y0, y1, z0, z1, seed=0):
    """Ore refinery block: gunmetal housing, sunken grate with molten glow,
    orange end panels and ember slits on the side walls."""
    H.armour(m, x0, x1, y0, y1, z0, z1, mat="gunmetal", trim="steel2", under=None)
    x, y = m.xy()
    g = rect(m, x0 + 2, x1 - 2, y0 + 2, y1 - 2)
    K.cut_above(m, g, z1 - 1)
    m.paint_top(g, "dark")
    yc = (y0 + y1) / 2.0
    hw = (y1 - y0) / 2.0 - 3
    m.paint_top(g & H.grid_mod(m, "x", 2) & (np.abs(y - yc) < hw), "ember")
    m.paint_top(g & H.grid_mod(m, "x", 4) & (np.abs(y - yc) < hw - 1.5), "furnace")
    m.paint_top(g & H.grid_mod(m, "y", 3), "gunmetal2")
    H.walls(m, x0, x1, lambda xx, z: "ember" if z == z1 - 3 and int(np.floor(xx)) % 2 == 0 else
            ("orange" if z == z0 + 1 else None), only=("gunmetal", "steel2"))


def bridge(m, x0, x1, y0, y1, z0, z1, glass_len=5, mat="white", seed=0):
    """Bridge block: white armour, stepped glass windscreen at the front with
    mullions and blue-lit consoles, a lit window row on its side walls."""
    H.armour(m, x0, x1, y0, y1, z0, z1, mat=mat, under=None)
    x, y = m.xy()
    scr = rect(m, x1 - glass_len, x1, y0 + 1, y1 - 1)
    K.cut_above(m, scr, z1 - 1)
    K.cut_above(m, rect(m, x1 - 2, x1, y0 + 1, y1 - 1), z1 - 2)
    m.paint_top(scr, "glass")
    yc = (y0 + y1) / 2.0
    m.paint_top(scr & ((np.abs(y - yc) < 0.6) | (np.mod(np.floor(y), 4) == 0)), "white2")
    rng = np.random.default_rng(seed)
    for (i, j) in zip(*np.nonzero(scr)):
        if rng.random() < 0.18:
            m.g[i, j, m.heights()[i, j] - 1] = V.M["engine_dim"]
    K.paint(m, x1 - 0.5, yc + 0.5, "lamp_blue")
    m.paint_top(rect(m, x0 + 1, x1 - glass_len, yc - 1, yc + 1), "white2")
    lit_wall(m, x0 + 1, x1 - 1, z1 - 3, only=(mat, "white2"), step=2, seed=seed)
    band_wall(m, x0, x1, [z1 - 2], "glass", only=(mat, "white2"))
    return scr


def hull_skin(m, x0, x1, ztop, lit_rows=(), seams=6, seed=0, stripe=None, only=("white",)):
    """kit_hulls.hull_walls plus extra lit rows and an orange stripe."""
    H.hull_walls(m, x0, x1, ztop, seams=seams, lit=lit_rows[0] if lit_rows else None, seed=seed, only=only)
    for k, row in enumerate(lit_rows[1:]):
        lit_wall(m, x0, x1, row, only=only, seed=seed + 10 + k)
    if stripe is not None:
        H.walls(m, x0, x1, lambda xx, z: "orange" if z == stripe and int(np.floor(xx)) % 5 else None,
                only=only + ("white2",))



def wheel_cutter(m, cx, cy, z0, r, teeth=20, hub=4):
    """Giant face-up rotary cutter wheel (reads from above as a toothed
    disc): gunmetal base plate, a tall white crown ring notched into teeth
    with steel tips biting outward, a white face plate with an orange glow
    ring, dark radial slots and a stepped steel hub with a hot centre.
    Built from flat terraces so it stays clean in the game shader. Returns
    the hub tip layer."""
    xg, yg, zg = m._grid()
    rad = np.hypot(xg - cx, yg - cy)
    ang = np.arctan2(yg - cy, xg - cx)
    sector = np.mod(np.floor((ang + np.pi) / (2 * np.pi / teeth)), 2) == 0
    lay = np.floor(zg)
    cw = max(r * 0.2, 2.5)
    m.fill((rad < r - 0.5) & (lay >= z0) & (lay < z0 + 2), "gunmetal")
    crown = (rad >= r - cw) & (rad < r + 0.9) & (lay >= z0) & (lay < z0 + 5)
    m.fill(crown, "white")
    m.fill(crown & (lay == z0 + 1), "gunmetal2")
    m.fill(crown & (lay == z0 + 3) & sector, "orange")
    m.carve(crown & sector & (rad > r - 1.2) & (lay >= z0 + 3))
    m.fill((rad >= r + 0.9) & (rad < r + 2.2) & (lay >= z0 + 1) & (lay < z0 + 3) & ~sector, "steel")
    face = (rad < r - cw) & (lay == z0 + 2)
    m.fill(face, "steel2")
    m.fill(face & (rad >= r - cw - 1.8), "ember")
    m.fill(face & (rad >= r - cw - 1.8) & sector, "orange")
    m.fill(face & (rad >= r - cw - 1.8) & (rad < r - cw - 0.8) & sector, "furnace")
    spoke = face & (np.mod(np.floor((ang + np.pi) / (2 * np.pi / 6) * 4), 4) == 0) & (rad < r - cw - 1.8) & (rad > hub + 1)
    m.fill(spoke, "white2")
    m.fill(face & (np.abs(rad - (r - cw) * 0.62) < 0.5), "gunmetal2")
    m.fill(face & (np.abs(rad - (r - cw) * 0.62) < 0.5) & sector & (np.mod(np.floor((ang + np.pi) * 6), 3) == 0), "lamp_amber")
    # hub: stepped steel / gunmetal / steel cone with a hot tip
    zt = z0 + 3
    for k, (rk, mat) in enumerate(((hub, "steel"), (hub * 0.7, "gunmetal2"), (hub * 0.4, "steel"))):
        m.fill((rad < rk) & (lay >= zt) & (lay < zt + 2), mat)
        zt += 2
    m.fill((rad < hub) & (rad > hub - 1) & (lay == z0 + 4), "orange")
    m.fill((rad < 1.0) & (lay == zt), "laser")
    return zt
