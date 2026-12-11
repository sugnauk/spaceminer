"""Concord faction kit (concept sheet factions_c): ivory armour plates with
gold trim, teal emissive windows / engines, flat crescent blades, tilted
halo rings, spires and gold-ringed turrets.

Coordinates as in kit_hulls: centred voxel coords, x forward, y port, z up;
box helpers take cell *edges*, z0..z1 are layers [z0, z1).
"""
import numpy as np

import voxlib as V
import kit_ships as K
import kit_hulls as H
import kit_hulls_t45 as C
from kit_hulls import blk, rect

IVORY = ("ivory", "ivory2")


def slab(m, mask, z0, z1, mat="ivory", trim="gold", bevel=True, under=None):
    """Extruded 2D mask with a bevelled (stepped-down) rim painted `trim`."""
    if under:
        C.layers(m, mask, z0, z0 + 1, under)
        z0 += 1
    C.layers(m, mask, z0, z1, mat)
    e = H.ring(mask)
    if bevel and z1 - z0 > 1:
        K.cut_above(m, e, z1 - 1)
    if trim:
        m.paint_top(e, trim)
    return mask


def pslab(m, pts, z0, z1, mat="ivory", trim="gold", sym=True, **kw):
    """Polygon slab (+y points), mirrored to both sides when sym."""
    if sym:
        msk = C.poly2d(m, pts) | C.poly2d(m, C.mir(pts, -1))
    else:
        msk = C.poly2d(m, pts)
    return slab(m, msk, z0, z1, mat, trim, **kw)


def plate(m, x0, x1, y0, y1, z0, z1, mat="ivory", trim="gold", under="gunmetal2", bevel=True):
    return H.armour(m, x0, x1, y0, y1, z0, z1, mat=mat, trim=trim, bevel=bevel, under=under)


def seams(m, mask, xs=(), ys=(), mat="ivory2"):
    x, y = m.xy()
    for xv in xs:
        m.paint_top(mask & (np.abs(x - xv) < 0.5), mat)
    for yv in ys:
        m.paint_top(mask & (np.abs(y - yv) < 0.5), mat)


def lit_walls(m, x0, x1, rows, step=3, seed=0, only=IVORY, sides=(1, -1), band=None, bands=()):
    """Teal lit ports along the side walls at the given layers; optional
    gold band layer."""
    rng = np.random.default_rng(seed)
    memo = {}
    rows = set(rows)

    def fn(x, z):
        c = int(np.floor(x))
        if (band is not None and z == band) or z in bands:
            return "gold2" if c % 4 == 0 else "gold"
        if z in rows and c % step == 1:
            if (c // step, z) not in memo:
                memo[(c // step, z)] = rng.random()
            v = memo[(c // step, z)]
            return "teal_glow" if v < 0.15 else ("teal_glow_dim" if v < 0.6 else "gunmetal2")
        if c % 7 == 0:
            return "ivory2"
        return None
    H.walls(m, x0, x1, fn, only=only, sides=sides)


def channel(m, x0, x1, y0, y1, depth=1, step=3, seed=0, frame="gold"):
    """Recessed dark channel with teal windows (the hull's lit spine)."""
    r = rect(m, x0, x1, y0, y1)
    h = m.heights()
    for (i, j) in zip(*np.nonzero(r & (h > depth))):
        m.g[i, j, h[i, j] - depth:h[i, j]] = 0
    m.paint_top(r, "gunmetal2")
    x, y = m.xy()
    rng = np.random.default_rng(seed)
    c = np.broadcast_to(np.floor(x + m.cx), r.shape)
    inner = r & ~H.ring(r)
    for k in np.unique(c[inner]):
        if k % step == 0:
            continue
        sel = inner & (c == k)
        v = rng.random()
        m.paint_top(sel, "teal_glow" if v < 0.15 else ("teal_glow_dim" if v < 0.6 else "glass"))
    if frame:
        m.paint_top(H.ring(rect(m, x0 - 1, x1 + 1, y0 - 1, y1 + 1)) & ~r, frame)


def tbell(m, x0, y, zc, r, length=4, housing="gunmetal", lip="gold2", band="gold"):
    """Teal thruster bell facing -x, rear face at x0; one engine anchor."""
    m.cylinder((x0 + 1.0, y, zc), r + 0.45, length, "x", housing)
    m.cylinder((x0 + 1.0 + length * 0.55, y, zc), r + 0.8, 1.0, "x", band)
    m.cylinder((x0, y, zc), r + 0.2, 1.1, "x", lip)
    m.cylinder((x0, y, zc), r - 0.5, 1.1, "x", "teal_glow_dim")
    m.cylinder((x0, y, zc), max(r - 1.5, 0.6), 1.1, "x", "teal_glow")
    x, yy = m.xy()
    mouth = (x > x0) & (x < x0 + 2.0) & (np.abs(yy - y) < r - 0.9)
    K.cut_above(m, mouth, int(zc + r - 1.6))
    m.paint_top(mouth, "teal_glow_dim")
    m.paint_top(mouth & (x < x0 + 1.0) & (np.abs(yy - y) < max(r - 2.0, 0.9)), "teal_glow")
    m.anchor("engine", x0, y)


def cannon(m, x0, x1, y, z, r=0.9, collar="gold", tip_len=2):
    """Fixed forward cannon along x at layer z (gunmetal barrel, gold
    collars, glowing teal muzzle). Returns the tip x."""
    m.cylinder((x0, y, z + 0.5), r + 0.6, 2.0, "x", "gold2")
    m.cylinder((x0 + 2, y, z + 0.5), r, float(x1 - x0 - 2), "x", "gunmetal")
    for xb in range(int(x0) + 4, int(x1) - tip_len, 4):
        m.cylinder((xb, y, z + 0.5), r + 0.4, 1.0, "x", collar)
    m.cylinder((x1 - tip_len, y, z + 0.5), r, float(tip_len), "x", "teal_glow_dim")
    m.cylinder((x1 - 1, y, z + 0.5), r, 1.0, "x", "teal_glow")
    m.anchor("muzzle", x1, y)
    return x1


def turret(m, xc, yc, z0, r=2.5, barrel=6, twin=True, angle=0.0):
    """Gold-ringed turret: gold base ring, ivory cap, teal sensor, twin
    gunmetal barrels with teal tips. Records a muzzle anchor."""
    m.cylinder((xc, yc, z0), r + 0.7, 1.0, "z", "gold2")
    m.cylinder((xc, yc, z0 + 1), r, 2.0, "z", "ivory")
    x, y = m.xy()
    rr = np.hypot(x - xc, y - yc)
    m.paint_top((rr < r) & (rr > r - 1.0), "gold")
    ca, sa = np.cos(angle), np.sin(angle)
    K.paint(m, xc - ca * 0.8, yc - sa * 0.8, "teal_glow")
    offs = (-0.8, 0.8) if twin else (0.0,)
    for o in offs:
        px, py = -sa * o, ca * o
        x1 = xc + ca * (r + barrel) + px
        y1 = yc + sa * (r + barrel) + py
        K.line(m, [(xc + ca * (r - 1) + px, yc + sa * (r - 1) + py), (x1, y1)], z0 + 2, "gunmetal")
        K.v(m, xc + ca * (r + 0.5) + px, yc + sa * (r + 0.5) + py, z0 + 2, "gold")
        K.v(m, x1, y1, z0 + 2, "teal_glow")
    m.anchor("muzzle", xc + ca * (r + barrel), yc + sa * (r + barrel))


def blade(m, s, root, ctrl, tip, w0, z0, thick=2, rise=0, w1=0.6,
          body="ivory", edge="gold", glow=True, n=80, hollow=False):
    """Flat crescent blade on side s: a quadratic Bezier centreline from
    root through ctrl to tip (+y coords, mirrored by s), width tapering
    w0 -> w1, top rising `rise` layers toward the tip. Gold rim, ivory body,
    a teal-lit slot down the middle. Returns the 2D mask."""
    xs, ys = m.xy()
    tmap = np.full((m.sx, m.sy), -1.0)
    dmap = np.full((m.sx, m.sy), 9e9)
    for t in np.linspace(0, 1, n):
        px = (1 - t) ** 2 * root[0] + 2 * (1 - t) * t * ctrl[0] + t ** 2 * tip[0]
        py = ((1 - t) ** 2 * root[1] + 2 * (1 - t) * t * ctrl[1] + t ** 2 * tip[1]) * s
        w = w0 + (w1 - w0) * t ** 1.3
        d = np.hypot(xs - px, ys - py)
        sel = d <= w / 2.0
        tmap = np.where(sel & (d / max(w, 1e-6) < dmap), t, tmap)
        dmap = np.where(sel, np.minimum(dmap, d / max(w, 1e-6)), dmap)
    msk = tmap >= 0
    zt = (z0 + thick + np.round(rise * tmap)).astype(int)
    for (i, j) in zip(*np.nonzero(msk)):
        m.g[i, j, z0:zt[i, j]] = V.M["gunmetal2"]
        m.g[i, j, zt[i, j] - 1] = V.M[body]
    m.paint_top(H.ring(msk), edge)
    if glow:
        core = msk & (dmap < 0.16) & (tmap > 0.12) & (tmap < 0.8)
        if hollow:
            m.paint_top(core, "teal_glow_dim")
            m.paint_top(core & (np.mod(np.floor(tmap * 14), 3) == 0), "teal_glow")
        else:
            m.paint_top(core & (np.mod(np.floor(tmap * 12), 3) == 0), "teal_glow_dim")
            m.paint_top(core & (np.mod(np.floor(tmap * 12), 6) == 0), "teal_glow")
        m.paint_top(msk & (np.abs(dmap - 0.3) < 0.07) & (tmap < 0.85), "ivory2")
    # gold tip
    m.paint_top(msk & (tmap > 0.9), edge)
    return msk


def halo(m, xc, zc, r_in, r_out, thick, lean, yc=0.0, seg=16, yscale=1.0, nodes=True):
    """Tilted halo ring around the x axis at (xc, yc, zc). lean = angle of
    the ring plane from vertical (radians, top leaning aft): 0 is a ring
    standing across the hull, pi/2 lies flat. Ivory segments with gold
    joints and rims, a teal-glowing inner face, gold outer band and teal
    nodes on the face. yscale > 1 stretches it across the hull."""
    xg, yg, zg = m._grid()
    cl, sl = np.cos(lean), np.sin(lean)
    dx, dy, dz = xg - xc, (yg - yc) / yscale, zg - zc
    # ring normal n = (cos lean, 0, sin lean); in-plane w = (-sin, 0, cos)
    a = dx * cl + dz * sl
    pw = -dx * sl + dz * cl
    rad = np.hypot(dy, pw)
    ang = np.arctan2(pw, dy)
    body = (np.abs(a) <= thick / 2.0) & (rad >= r_in) & (rad <= r_out)
    m.fill(body, "ivory")
    step = 2 * np.pi / seg
    fa = np.mod(ang + np.pi, step) / step
    jt = body & ((fa < 0.1) | (fa > 0.9))
    m.fill(body & (rad > r_out - 0.9), "gold")
    inner = body & (rad < r_in + 1.0)
    m.fill(inner, "gunmetal2")
    m.fill(inner & (fa > 0.2) & (fa < 0.8), "teal_glow_dim")
    m.fill(inner & (fa > 0.4) & (fa < 0.6), "teal_glow")
    m.fill(body & (rad >= r_in + 1.0) & (rad < r_in + 1.6), "gold2")
    m.fill(jt & (rad >= r_in + 1.0), "gold2")
    # face rims and a mid seam on the visible faces
    face = body & (np.abs(a) > thick / 2.0 - 1.0) & (rad >= r_in + 1.3) & (rad <= r_out - 1.3)
    mid = (r_in + r_out) / 2.0
    m.fill(face & (np.abs(rad - mid) < 0.55) & ~jt, "ivory2")
    if nodes:
        m.fill(face & (np.abs(rad - mid) < 0.9) & (fa > 0.42) & (fa < 0.58), "teal_glow")
    return body


def spire(m, x, y, z0, h, r=1.2, glow=True):
    """Ornate spire: gold foot, ivory shaft with a teal window column and
    gold bands, stepped gold cap and a pointed tip."""
    m.cylinder((x, y, z0), r + 1.0, 2.0, "z", "gold2")
    m.cylinder((x, y, z0 + 2), r + 0.5, float(h - 2), "z", "ivory")
    for k in range(z0 + 4, z0 + h - 2, 4):
        m.cylinder((x, y, k), r + 0.9, 1.0, "z", "gold")
    if glow:
        for k in range(z0 + 3, z0 + h - 1):
            if (k - z0) % 4:
                for dx, dy in ((r + 0.5, 0), (-r - 0.5, 0), (0, r + 0.5), (0, -r - 0.5)):
                    K.v(m, x + dx, y + dy, k, "teal_glow_dim" if k % 2 else "teal_glow")
    m.cylinder((x, y, z0 + h), r + 0.4, 1.0, "z", "gold")
    m.cylinder((x, y, z0 + h + 1), max(r - 0.3, 0.5), 2.0, "z", "gold2")
    K.v(m, x, y, z0 + h + 3, "gold")
    K.v(m, x, y, z0 + h + 4, "teal_glow")
    return z0 + h + 5


def glyph(m, xc, yc, mat="gold"):
    """Small gold diamond ornament painted on top."""
    for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
        K.paint(m, xc + dx, yc + dy, mat)
    K.paint(m, xc, yc, "teal_glow")


def nav_lamps(m, xp, yp, xt, yt):
    """Red port, green starboard, white tail lamp (each on its column)."""
    for s, core, dim in ((1, "lamp_red", "lamp_red_dim"), (-1, "lamp_green", "lamp_green_dim")):
        K.stack(m, xp, yp * s, "gold2")
        K.glow(m, xp, yp * s, core, dim)
        m.anchor("lights", xp, yp * s)
    K.stack(m, xt, yt, "lamp_white")
    m.anchor("lights", xt, yt)
