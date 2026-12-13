"""Brand kit for the Corvane Systems and Umbra Works hulls
(brand_corvane_umbra.py). See BRANDS.md.

Corvane: navy layered armour terraces with gold trim, flank drone cradles,
launch bays with teal bay lights, command bridges.
Umbra: faceted matte-black planar hulls built from height planes, thin
glowing violet seams on chosen facet edges, recessed louvred engines.

Coordinates as in kit_hulls: centred voxel coords, x forward, y port, z up;
`blk` / `rect` take cell edges, z0..z1 are layers [z0, z1).
"""
import numpy as np

import voxlib as V
import kit_ships as K
import kit_hulls as H
import kit_hulls_t13 as T
from kit_hulls import blk, rect


# ------------------------------------------------------------------ masks


def poly2d(m, pts):
    xs, ys = m.xy()
    inside = np.zeros((m.sx, m.sy), bool)
    n = len(pts)
    for i in range(n):
        x1, y1 = pts[i]
        x2, y2 = pts[(i + 1) % n]
        cond = ((y1 > ys) != (y2 > ys)) & (xs < (x2 - x1) * (ys - y1) / (y2 - y1 + 1e-9) + x1)
        inside ^= cond
    return inside


def sympoly(pts):
    """+y half outline (x, y>=0) from nose to tail -> full mirrored polygon."""
    return list(pts) + [(px, -py) for (px, py) in reversed(pts)]


def mir(pts, s):
    return [(px, py * s) for (px, py) in pts]


def erode(mask, n=1, diag=True):
    for _ in range(n):
        e = mask & np.roll(mask, 1, 0) & np.roll(mask, -1, 0) & np.roll(mask, 1, 1) & np.roll(mask, -1, 1)
        if diag:
            e &= np.roll(np.roll(mask, 1, 0), 1, 1) & np.roll(np.roll(mask, -1, 0), -1, 1)
            e &= np.roll(np.roll(mask, 1, 0), -1, 1) & np.roll(np.roll(mask, -1, 0), 1, 1)
        mask = e
    return mask


def layers(m, mask2d, z0, z1, mat, **kw):
    z = np.arange(m.sz)
    mask = mask2d[:, :, None] & ((z >= z0) & (z < z1))[None, None, :]
    return m.fill(mask, mat, **kw)


def colmask(m, mask2d, h):
    """Columns of mask2d whose top is exactly layer h (top voxel at h-1)."""
    return mask2d & (m.heights() == h)


# ================================================================ CORVANE

NAVY, NAVY2, GOLD, GOLD2 = "corv_navy", "corv_navy2", "corv_gold", "corv_gold2"


def terraces(m, mask, steps, z0, trims=(GOLD2, NAVY2), mat=NAVY, under=NAVY2, seams=6, seed=0):
    """Layered armour: `steps` = [(erode_by, ztop)], each terrace the mask
    eroded further and raised higher. Terrace rims get alternating gold /
    navy2 trim, the flat of each terrace panel seams every `seams` cells.
    Returns the list of terrace masks."""
    if under:
        layers(m, erode(mask, 1), z0, z0 + 1, under)
        z0 += 1
    out = []
    zprev = z0
    for k, (e, zt) in enumerate(steps):
        mk = erode(mask, e)
        layers(m, mk, z0, zt, mat)
        out.append(mk)
    # trims and seams after all terraces exist
    for k, ((e, zt), mk) in enumerate(zip(steps, out)):
        top = colmask(m, mk, zt)
        rim = H.ring(mk) & top
        m.paint_top(rim, trims[k % len(trims)])
        if seams:
            m.paint_top(top & ~rim & H.grid_mod(m, "x", seams, phase=k * 2), NAVY2)
    return out


def plate(m, x0, x1, y0, y1, mat=NAVY, trim=GOLD2, raise_=1, rivet=GOLD):
    """Raised armour plate with a trimmed rim and a couple of gold rivets."""
    r = rect(m, x0, x1, y0, y1)
    K.raise_top(m, r, mat, raise_)
    m.paint_top(H.ring(r), trim)
    if rivet:
        for (px, py) in ((x0 + 0.5, y0 + 0.5), (x1 - 0.5, y0 + 0.5), (x0 + 0.5, y1 - 0.5), (x1 - 0.5, y1 - 0.5)):
            K.paint(m, px, py, rivet)
    return r


def scale_plates(m, band, x0, x1, pitch=5, gap=1, mat=NAVY, edge=GOLD2, hot=None):
    """Overlapping armour scales: raise the 2D band by one voxel in
    segments along x (each `pitch` long, `gap` cells apart), leading edge
    trimmed. Gives the layered Corvane plating rhythm on terrace rims."""
    x, y = m.xy()
    for xa in np.arange(x0, x1, pitch):
        seg = band & (x > xa) & (x < xa + pitch - gap)
        K.raise_top(m, seg, mat)
        m.paint_top(seg & (x > xa + pitch - gap - 1), edge)
        if hot:
            m.paint_top(seg & (x > xa) & (x < xa + 1), hot)


def gold_chevron(m, xt, half, length, yc=0.0, mat=GOLD, back=GOLD2, w=1.5):
    """A gold V chevron painted on top, pointing +x at xt."""
    x, y = m.xy()
    d = (xt - x) - np.abs(y - yc) * (length / max(half, 1e-6))
    msk = (d >= 0) & (d < w * 1.6) & (np.abs(y - yc) <= half) & (x <= xt)
    m.paint_top(msk, mat)
    m.paint_top(msk & (d < 0.6), back)
    return msk


def walls_corv(m, x0, x1, ztop, gold_row=None, lit_row=None, seams=5, seed=0, only=(NAVY,),
               low_row=2, sides=(1, -1), lit="window_dim"):
    """Navy side-wall treatment: navy2 panel seams, gold trim row, a lit
    window row, gunmetal at the keel line."""
    rng = np.random.default_rng(seed)
    memo = {}

    def fn(x, z):
        c = int(np.floor(x))
        if gold_row is not None and z == gold_row:
            return GOLD if c % 4 else GOLD2
        if lit_row is not None and z == lit_row and c % 3 == 0:
            if c not in memo:
                memo[c] = rng.random()
            v = memo[c]
            return "window" if v < 0.15 else (lit if v < 0.85 else "dark")
        if z == low_row:
            return NAVY2
        if z == ztop - 1:
            return NAVY2 if c % 2 else None
        if c % seams == 0:
            return NAVY2
        return None
    H.walls(m, x0, x1, fn, only=only, sides=sides)


def corv_drone(length=12, accent=GOLD):
    """Corvane escort drone as a small model facing +x: a navy delta wing
    with gold leading edges, a white fuselage with a navy canopy strip and a
    teal sensor eye, blue thrusters at the tail."""
    L = int(length)
    W = max(int(L * 0.75) // 2 * 2, 6)
    Hh = max(3, L // 4 + 1)
    d = V.Model(L + 2, W + 2, Hh + 1)
    hx = L / 2.0
    hw = W / 2.0
    wing = poly2d(d, [(hx * 0.6, 0.5), (-hx * 0.35, hw + 0.2), (-hx, hw + 0.2), (-hx * 0.75, 0.5),
                      (-hx * 0.75, -0.5), (-hx, -hw - 0.2), (-hx * 0.35, -hw - 0.2), (hx * 0.6, -0.5)])
    layers(d, wing, 0, 1, "gunmetal2")
    layers(d, wing, 1, 2, NAVY)
    x, y = d.xy()
    d.paint_top(wing & (np.abs(np.abs(y) - hw * 0.6) < 0.5) & (x < 0), "white2")
    lead = wing & ~np.roll(wing, 1, 0)
    d.paint_top(H.ring(wing), accent)
    fus = (np.abs(y) < 1.1) & (x > -hx) & (x < hx)
    layers(d, fus, 0, Hh, "white2")
    layers(d, fus & (x < hx - 1) & (x > -hx + 1), Hh, Hh + 1, "white")
    d.paint_top(fus & (x > hx - 1.5), NAVY2)
    d.paint_top(fus & (x > hx * 0.1) & (x < hx * 0.5) & (np.abs(y) < 0.6), NAVY)
    K.paint(d, hx - 0.5, 0.3, "teal_glow")
    for py in (-0.5, 0.5):
        K.v(d, -hx + 0.5, py, 1, "engine")
    return d


def cradle(m, xc, yc, z0, s, length=12, arm_to=None, zarm=None, accent=GOLD, frame="gunmetal", drone=True):
    """Flank drone cradle on side s: a navy2 bed with gold clamp jaws front
    and back, teal guide lights on the bed edge, a parked drone, and a
    gunmetal support arm reaching inboard to y = arm_to."""
    L = int(length)
    W = max(int(L * 0.75) // 2 * 2, 6) + 2
    hx, hw = L / 2.0 + 1, W / 2.0
    blk(m, xc - hx, xc + hx, yc - hw, yc + hw, z0, z0 + 1, frame)
    blk(m, xc - hx + 1, xc + hx - 1, yc - hw + 1, yc + hw - 1, z0 + 1, z0 + 2, "steel2")
    bed = rect(m, xc - hx, xc + hx, yc - hw, yc + hw)
    m.paint_top(bed & H.grid_mod(m, "x", 3) & ~H.ring(bed), "gunmetal")
    # outboard armoured half-shell
    ys0, ys1 = sorted((yc + s * (hw - 1), yc + s * (hw + 1)))
    blk(m, xc - hx, xc + hx, ys0, ys1, z0, z0 + 4, NAVY)
    m.paint_top(rect(m, xc - hx, xc + hx, ys0, ys1), GOLD2)
    m.paint_top(rect(m, xc - hx, xc + hx, ys0, ys1) & H.grid_mod(m, "x", 4), GOLD)
    # teal guide lights along both long edges
    for xx in np.arange(xc - hx + 1.5, xc + hx - 1, 2):
        for yy in (yc - hw + 0.5, yc + hw - 0.5):
            K.v(m, xx, yy, z0, "teal_glow_dim")
    K.v(m, xc + hx - 0.5, yc - hw + 0.5, z0, "teal_glow")
    K.v(m, xc + hx - 0.5, yc + hw - 0.5, z0, "teal_glow")
    # clamp jaws (gold) at both ends
    for ex in (xc - hx, xc + hx - 1):
        blk(m, ex, ex + 1, yc - hw, yc + hw, z0 + 1, z0 + 4, GOLD2)
        blk(m, ex, ex + 1, yc - hw + 1, yc + hw - 1, z0 + 4, z0 + 5, GOLD)
    # outboard guard rail
    if drone:
        d = corv_drone(L, accent)
        T.paste(m, d, xc, yc, z0 + 2)
    if arm_to is not None:
        za = z0 if zarm is None else zarm
        ya0, ya1 = sorted((yc - s * (hw - 1), arm_to))
        for ax in (xc - hx * 0.5, xc + hx * 0.5):
            blk(m, ax - 1, ax + 1, ya0, ya1, za, za + 2, frame)
            blk(m, ax - 1, ax + 1, ya0, ya1, za + 1, za + 2, "steel2")
            for yy in np.arange(ya0 + 1.5, ya1 - 1, 3):
                K.v(m, ax, yy, za + 1, GOLD2)
    return bed


def launch_bay(m, x0, x1, y0, y1, ztop, depth=3, drone_len=8, rails=True, mouth_front=False, drones=1, pitch=None):
    """Recessed launch bay in a deck: gold lip, dark well, teal side light
    strips, a dashed launch rail along x and a drone ready on the rail."""
    well = rect(m, x0, x1, y0, y1)
    lip = H.ring(rect(m, x0 - 1, x1 + 1, y0 - 1, y1 + 1)) & ~well
    m.paint_top(lip & colmask(m, lip, ztop), GOLD2)
    m.paint_top(lip & colmask(m, lip, ztop) & H.grid_mod(m, "x", 3), GOLD)
    K.cut_above(m, well, ztop - depth)
    m.paint_top(well, "dark")
    x, y = m.xy()
    yc = (y0 + y1) / 2.0
    edge = well & ((np.abs(y - (y0 + 0.5)) < 0.5) | (np.abs(y - (y1 - 0.5)) < 0.5))
    m.paint_top(edge, "teal_glow_dim")
    m.paint_top(edge & H.grid_mod(m, "x", 4), "teal_glow")
    if rails:
        m.paint_top(well & (np.abs(y - yc) < 0.6) & (np.mod(np.floor(x), 3) == 0), "teal_glow_dim")
    if drone_len and (x1 - x0) > drone_len + 4:
        d = corv_drone(drone_len)
        step = pitch or (drone_len + 4)
        for k in range(drones):
            T.paste(m, d, x1 - drone_len / 2.0 - 2 - k * step, yc, ztop - depth)
    if mouth_front:
        K.cut_above(m, rect(m, x1 - 1, x1 + 4, y0, y1), ztop - depth)
    return well


def bridge_corv(m, x0, x1, y0, y1, z0, z1, glass_rows=1, seed=0, nose_cut=2):
    """Corvane command bridge block: navy armour with a stepped front, a
    wrap-around glass band with gold mullions, gold crown trim, consoles
    lit teal behind the glass."""
    H.armour(m, x0, x1, y0, y1, z0, z1, mat=NAVY, trim=GOLD2, under=None)
    x, y = m.xy()
    K.cut_above(m, rect(m, x1 - nose_cut, x1, y0, y1), z1 - 1)
    scr = rect(m, x1 - nose_cut - 3, x1, y0 + 1, y1 - 1)
    K.cut_above(m, rect(m, x1 - nose_cut, x1, y0 + 1, y1 - 1), z1 - 2)
    m.paint_top(scr, "glass")
    yc = (y0 + y1) / 2.0
    m.paint_top(scr & (np.mod(np.floor(y - yc), 3) == 0), GOLD2)
    rng = np.random.default_rng(seed)
    for (i, j) in zip(*np.nonzero(scr)):
        if rng.random() < 0.15:
            m.g[i, j, m.heights()[i, j] - 1] = V.M["teal_glow_dim"]

    def band(xx, z):
        if z1 - 1 - glass_rows <= z < z1 - 1:
            return "glass" if int(np.floor(xx)) % 4 else GOLD2
        if z == z1 - 1 - glass_rows - 1:
            return GOLD
        return None
    H.walls(m, x0 + 1, x1, band, only=(NAVY, GOLD2))
    H.wall_x(m, y0 + 1, y1 - 1, lambda yy, z: ("glass" if int(np.floor(yy)) % 3 else GOLD2)
             if z1 - 1 - glass_rows - 1 <= z < z1 - 1 else None, only=(NAVY, GOLD2), front=True)
    return scr


def canopy(m, x0, x1, y0, y1, z0, z1, frame=GOLD2, bars_x=(), glow="teal_glow_dim", rows=None):
    """Raised bubble canopy: a stepped glass block (front and rear rows one
    lower), gold frame rim and cross bars at bars_x."""
    blk(m, x0, x1, y0, y1, z0, z1 - 1, "glass")
    blk(m, x0 + 1.5, x1 - 1.5, y0 + 1, y1 - 1, z1 - 1, z1, "glass")
    x, y = m.xy()
    r = rect(m, x0, x1, y0, y1)
    m.paint_top(H.ring(r), frame)
    yc = (y0 + y1) / 2
    for bx in bars_x:
        m.paint_top(r & (np.abs(x - bx) < 0.5), frame)
    m.paint_top(r & (np.abs(y - yc) < 0.5) & (np.abs(x - (x0 + x1) / 2) < (x1 - x0) / 2 - 2), "white2")
    # glass side faces read as glass with a gold sill
    H.walls(m, x0, x1, lambda xx, z: frame if z == z0 else None, only=("glass",))
    return r


def canopy_poly(m, pts, z0, z1, frame=GOLD2, bars_x=(), shine=True):
    """Bubble canopy from a polygon: glass block z0..z1-1 with a one-cell
    inset top layer, gold frame rim and cross bars, a white glint streak."""
    msk = poly2d(m, pts)
    layers(m, msk, z0, z1 - 1, "glass")
    layers(m, erode(msk, 1), z1 - 1, z1, "glass")
    x, y = m.xy()
    m.paint_top(H.ring(msk), frame)
    for bx in bars_x:
        m.paint_top(msk & (np.abs(x - bx) < 0.5), frame)
    if shine:
        xf, yf = np.broadcast_to(x, msk.shape), np.broadcast_to(y, msk.shape)
        xa, xb = xf[msk].min(), xf[msk].max()
        glint = msk & (np.abs((x - xa) - (y - yf[msk].min()) * 1.0 - (xb - xa) * 0.55) < 0.6)
        m.paint_top(glint & ~H.ring(msk), "white2")
    H.walls(m, -999, 999, lambda xx, z: frame if z == z0 else None, only=("glass",))
    return msk


def turret_corv(m, xc, yc, z0, r=3.0, barrel=6, angle=0.0, twin=True):
    """Navy/gold turret: gunmetal ring, navy cap with gold band, twin steel
    barrels. Returns the barrel tip."""
    m.cylinder((xc, yc, z0), r + 0.7, 1.0, "z", "gunmetal")
    m.cylinder((xc, yc, z0 + 1), r, 2.0, "z", NAVY)
    m.cylinder((xc, yc, z0 + 3), r - 1.2, 1.0, "z", NAVY2)
    x, y = m.xy()
    rr = np.hypot(x - xc, y - yc)
    m.paint_top((rr < r) & (rr > r - 1.0), GOLD2)
    ca, sa = np.cos(angle), np.sin(angle)
    K.paint(m, xc - ca * 0.5, yc - sa * 0.5, "teal_glow")
    offs = (-0.8, 0.8) if twin else (0.0,)
    for o in offs:
        px, py = -sa * o, ca * o
        x1 = xc + ca * (r + barrel) + px
        y1 = yc + sa * (r + barrel) + py
        K.line(m, [(xc + ca * (r - 1) + px, yc + sa * (r - 1) + py), (x1, y1)], z0 + 2, "steel")
        K.v(m, xc + ca * (r + 0.5) + px, yc + sa * (r + 0.5) + py, z0 + 2, GOLD2)
        K.v(m, x1, y1, z0 + 2, "dark")
    return xc + ca * (r + barrel), yc + sa * (r + barrel)


def bells_corv(m, x0, spec, length=5):
    """Corvane thrusters: navy2 housings, gold band, blue cores."""
    for e in sorted(spec, key=lambda t: t[1]):
        y, zc, r = e[:3]
        dx = e[3] if len(e) > 3 else 0
        H.bell(m, x0 + dx, y, zc, r, length=length, housing=NAVY2, lip="gunmetal2")
        m.cylinder((x0 + dx + 1.0 + length * 0.55, y, zc), r + 0.8, 1.0, "x", GOLD2, only_solid=True)
        m.anchor("engine", x0 + dx, y)


def mast(m, x, y, z0, h, lamp="lamp_white", bars=((2, 2),), mat="steel"):
    return H.mast(m, x, y, z0, h, lamp=lamp, bars=bars, mat=mat)


def door_hatch(m, x0, x1, s, z0, z1, only=(NAVY,)):
    """Boarding hatch on side wall s: dark outline, gold handle, amber lamp
    above. Returns the hatch centre x."""
    def fn(xx, z):
        c = xx
        if z0 <= z < z1 and x0 < c < x1:
            edge = (z == z0 or z == z1 - 1 or c < x0 + 1 or c > x1 - 1)
            return "dark" if edge else "gunmetal"
        if z == z1 and abs(c - (x0 + x1) / 2) < 1:
            return "lamp_amber"
        return None
    H.walls(m, x0 - 1, x1 + 1, fn, only=only + (GOLD, GOLD2, NAVY2), sides=(s,))
    return (x0 + x1) / 2.0


# ================================================================== UMBRA

BLK, BLK2, VIO, SEAM = "umbra_black", "umbra_black2", "umbra_violet", "umbra_seam"


def facets(m, mask, planes, z0, zmax=None, mats=(BLK, BLK2), seam=VIO, seam_w=0.55, fill=BLK2):
    """Faceted planar hull: height = min over planes (c, gx, gy, x0, ay) of
    c + gx * (x - x0) + gy * |y| (ay True) or gy * y. Columns in mask are
    filled from z0 to that height. Facets alternate two blacks, the creases
    where two planes meet get a thin seam. Returns (heights, facet index)."""
    x, y = m.xy()
    vals = []
    for p in planes:
        c, gx, gy = p[:3]
        x0 = p[3] if len(p) > 3 else 0.0
        ay = p[4] if len(p) > 4 else True
        vals.append(c + gx * (x - x0) + gy * (np.abs(y) if ay else y))
    vals = np.stack(vals)
    order = np.sort(vals, axis=0)
    h = order[0]
    idx = np.argmin(vals, axis=0)
    if zmax is not None:
        h = np.minimum(h, zmax)
    hi = np.floor(h + 0.5).astype(int)
    z = np.arange(m.sz)
    solid = mask[:, :, None] & (z[None, None, :] >= z0) & (z[None, None, :] < hi[:, :, None])
    m.fill(solid, fill)
    top = mask & (hi > z0)
    for k in range(len(planes)):
        m.paint_top(top & (idx == k), mats[k % len(mats)])
    # 1-voxel crease: cells whose +x or +y neighbour lies on another facet
    # (or, where |y| planes fold at the centre line, the -y neighbour)
    it = np.where(top, idx, -1)
    hh = np.where(top, h, -1e9)
    crease = np.zeros_like(top)
    for ax in (0, 1):
        for sh in (-1, 1):
            nb = np.roll(it, sh, ax)
            nh = np.roll(hh, sh, ax)
            crease |= top & (nb >= 0) & (nb != it) & (hh > nh + 1e-6)
    if seam:
        m.paint_top(crease, seam)
    return hi, idx, crease


def seam_line(m, pts, mat=SEAM, z=None):
    """Thin glowing seam painted on top (z None) or set at layer z."""
    for (x0, y0), (x1, y1) in zip(pts[:-1], pts[1:]):
        n = int(max(abs(x1 - x0), abs(y1 - y0)) * 2) + 1
        for t in np.linspace(0, 1, n):
            xx = x0 + (x1 - x0) * t
            yy = y0 + (y1 - y0) * t
            if z is None:
                K.paint(m, xx, yy, mat)
            else:
                K.v(m, xx, yy, z, mat)


def edge_glow(m, mask, mat=SEAM, every=None, inset=0):
    """Glowing seam on the outline of mask (optionally inset, dashed)."""
    mk = erode(mask, inset) if inset else mask
    e = H.ring(mk)
    if every:
        x, y = m.xy()
        e &= np.mod(np.floor(x) + np.floor(y), every) != 0
    m.paint_top(e, mat)


def umbra_walls(m, x0, x1, seam_row=None, seams=7, only=(BLK, BLK2, VIO), sides=(1, -1), hot_every=0):
    """Side-wall faceting: black2 panel joints and one thin violet seam row
    (only where the wall continues above the row, so thin wing edges don't
    get a glowing rim from above)."""
    ids = {V.M[o] for o in only}
    for i in range(m.sx):
        xc = i + 0.5 - m.cx
        if not (x0 < xc < x1):
            continue
        c = int(np.floor(xc))
        for k in range(m.sz - 1):
            col = np.nonzero(m.g[i, :, k])[0]
            if len(col) == 0:
                continue
            for s in sides:
                j = col[-1] if s > 0 else col[0]
                if int(m.g[i, j, k]) not in ids:
                    continue
                if seam_row is not None and k == seam_row and m.g[i, j, k + 1]:
                    m.g[i, j, k] = V.M[VIO if hot_every and c % hot_every == 0 else SEAM]
                elif c % seams == 0 and m.g[i, j, k + 1]:
                    m.g[i, j, k] = V.M[BLK2]


def quiet_engine(m, xr, y, zc, w, hgt, depth=4, louvres=True, anchor=True):
    """Recessed stealth engine: a slot cut into the rear face (xr = rear
    face x) w wide and hgt tall, its throat deep inside glowing violet /
    engine-dim, with black louvres across the mouth so it reads as a dim
    slit. One engine anchor at the rear face."""
    x, yy, zz = m._grid()
    slot = (x < xr + depth) & (x > xr - 2) & (np.abs(yy - y) < w / 2.0) & (np.abs(zz - zc) < hgt / 2.0)
    m.carve(slot)
    back = (x >= xr + depth - 1) & (x < xr + depth) & (np.abs(yy - y) < w / 2.0) & (np.abs(zz - zc) < hgt / 2.0)
    m.fill(back, "engine_dim")
    core = back & (np.abs(yy - y) < max(w / 2.0 - 1.5, 0.6)) & (np.abs(zz - zc) < max(hgt / 2.0 - 1, 0.6))
    m.fill(core, SEAM)
    # recess walls dark violet
    shell = (x < xr + depth) & (x > xr - 1) & (np.abs(yy - y) < w / 2.0 + 1) & (np.abs(zz - zc) < hgt / 2.0 + 1) & ~slot
    m.fill(shell, VIO, only_solid=True)
    if louvres:
        for k in range(1, int(depth), 2):
            lv = (x >= xr + k - 0.5) & (x < xr + k + 0.5) & (np.abs(yy - y) < w / 2.0) & \
                 (np.abs(zz - zc) < hgt / 2.0) & (np.mod(np.floor(zz), 2) == 0)
            m.fill(lv, BLK2)
    if anchor:
        m.anchor("engine", xr, y)


def flush_hatch(m, x0, x1, y0, y1, frame=VIO, hot=True, mat=BLK2):
    """Flush cargo hatch: outlined panel in the skin (barely visible)."""
    r = rect(m, x0, x1, y0, y1)
    m.paint_top(r, mat)
    m.paint_top(H.ring(r), frame)
    if hot:
        for (px, py) in ((x0 + 0.5, y0 + 0.5), (x1 - 0.5, y1 - 0.5)):
            K.paint(m, px, py, SEAM)
    return r


def umbra_canopy(m, pts, z_base, z_top_planes, frame=VIO):
    """Faceted canopy: glass facets raised over the hull, violet frame."""
    msk = poly2d(m, pts)
    hi, idx, cr = facets(m, msk, z_top_planes, z_base, mats=("glass", "glass"), seam=frame, fill="glass")
    m.paint_top(H.ring(msk), frame)
    return msk


def nav_lamps(m, xp, yp, xt, yt):
    T.nav_lamps(m, xp, yp, xt, yt)
