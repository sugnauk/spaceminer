"""Concord kit, round 2 (concord2.py warship line), on top of kit_concord:
warm cream skin pass, shield-emitter domes, gold-ribbed beam spines,
overlay helper (half rings / arches), lit hangar galleries, gantries.

Coordinates as in kit_hulls: centred voxel coords, x forward, y port, z up;
box helpers take cell *edges*, z0..z1 are layers [z0, z1).
"""
import numpy as np

import voxlib as V
import kit_ships as K
import kit_hulls as H
from kit_hulls import blk


def warm(m, frac=0.22, tile=(6, 4), seed=0, hi="brass", pilaster=6):
    """Warm the ivory armour for the game shader, whose sun clips the pale
    ivory to white and whose cool ambient / fill turn it blue-grey: every
    ivory voxel becomes the deeper cream ivory2, staggered panel tiles on the
    top faces get a warm brass-cream inlay (inset one cell so ivory2 seams
    frame them), and the side walls get brass pilasters every `pilaster`
    cells."""
    iv, iv2 = V.M["ivory"], V.M["ivory2"]
    m.g[m.g == iv] = iv2
    h = m.heights()
    x, y = m.xy()
    tx, ty = tile
    cx = np.floor((x + m.cx) / tx)
    cy = np.floor((y + m.cy + (cx % 2) * ty / 2.0) / ty)
    rng = np.random.default_rng(seed)
    lut = rng.random(4096)
    pick = lut[((cx * 73 + cy * 151).astype(int)) % 4096] < frac
    fx = np.mod(x + m.cx, tx)
    fy = np.mod(y + m.cy + (cx % 2) * ty / 2.0, ty)
    inset = (fx >= 1) & (fy >= 1)
    sel = pick & inset & (h > 0)
    ii, jj = np.nonzero(sel)
    top = m.g[ii, jj, h[ii, jj] - 1]
    ok = top == iv2
    m.g[ii[ok], jj[ok], h[ii[ok], jj[ok]] - 1] = V.M[hi]
    if pilaster:
        H.walls(m, -m.sx, m.sx, lambda xx, z: "brass" if int(np.floor(xx)) % pilaster == 0 else None,
                only=("ivory2",))


def overlay(m, build, keep):
    """Build into a scratch model of the same size and copy the voxels where
    keep(x, y, z) holds (e.g. the upper half of a ring = an arch)."""
    t = V.Model(m.sx, m.sy, m.sz)
    build(t)
    x, y, z = t._grid()
    mask = (t.g != 0) & keep(x, y, z)
    m.g[mask] = t.g[mask]
    for k, a in t.anchors.items():
        m.anchors.setdefault(k, []).extend(a)
    return mask


def dome(m, xc, yc, z0, r, h, seg=6):
    """Shield-emitter dome: gold foot ring, translucent-teal shell with a
    glowing lattice, ivory crown and a hot apex."""
    m.cylinder((xc, yc, z0), r + 1.2, 1.0, "z", "gold2")
    m.cylinder((xc, yc, z0 + 1), r + 0.6, 1.0, "z", "gold")
    xg, yg, zg = m._grid()
    dz = zg - (z0 + 1.5)
    d = ((xg - xc) / r) ** 2 + ((yg - yc) / r) ** 2 + (dz / h) ** 2
    body = (d <= 1.0) & (dz >= 0)
    m.fill(body, "teal2")
    az = np.arctan2(yg - yc, xg - xc)
    el = np.arctan2(dz, np.hypot(xg - xc, yg - yc) + 1e-6)
    shell = body & (d > 0.55)
    rib = np.mod((az + np.pi) * seg / (2 * np.pi), 1.0) < 0.2
    band = np.abs(el - 0.55) < 0.12
    m.fill(shell & (rib | band), "teal_glow_dim")
    m.fill(body & (el > 1.15), "gold")
    m.fill(body & (el > 1.35), "teal_glow")
    return body


def beam(m, x0, x1, y, zc, r, rib=4, mat="ivory", ribmat="gold", core="gunmetal"):
    """Gold-ribbed beam spine along x: gunmetal core, ivory upper sheath,
    gold rib collars every `rib` cells."""
    m.cylinder((x0, y, zc), r, float(x1 - x0), "x", core)
    xg, yg, zg = m._grid()
    sheath = (xg >= x0) & (xg <= x1) & ((yg - y) ** 2 + (zg - zc) ** 2 <= (r + 0.6) ** 2) & (zg > zc + 0.3)
    m.fill(sheath, mat)
    for xb in range(int(x0) + 1, int(x1), rib):
        m.cylinder((xb, y, zc), r + 1.0, 1.0, "x", ribmat)


def gallery(m, x0, x1, s, y_wall, z0, z1, depth=2, pillar=5, seed=0):
    """Lit hangar gallery cut into a straight wall at y = y_wall whose open
    side faces s (+1 faces +y, -1 faces -y): an arcade of teal-lit bays
    between gold pillars, a gold lintel and sill. Returns the bay centres."""
    u_wall = y_wall * s
    rng = np.random.default_rng(seed)
    centres = []
    for i in range(m.sx):
        xc = i + 0.5 - m.cx
        if not (x0 <= xc < x1):
            continue
        c = int(np.floor(xc - x0))
        is_pillar = c % pillar == 0
        for j in range(m.sy):
            yc = (j + 0.5 - m.cy) * s
            if not (u_wall - depth - 1 <= yc <= u_wall + 0.5):
                continue
            for k in range(z0 - 1, z1 + 1):
                if not (0 <= k < m.sz) or m.g[i, j, k] == 0:
                    continue
                inner = yc < u_wall - depth
                if k == z1:
                    m.g[i, j, k] = V.M["gold"]
                elif k == z0 - 1:
                    m.g[i, j, k] = V.M["gold2"]
                elif is_pillar:
                    m.g[i, j, k] = V.M["gold" if yc > u_wall - 1 else "gold2"]
                elif inner:
                    v = rng.random()
                    lit = k in (z0 + 1, z1 - 2) or (k - z0) % 3 == 1
                    m.g[i, j, k] = V.M["teal_glow" if (lit and v < 0.25) else ("teal_glow_dim" if lit else "gunmetal2")]
                else:
                    m.g[i, j, k] = 0
        if c % pillar == pillar // 2 + 1:
            centres.append(xc)
    return centres


def girder(m, x0, x1, y0, y1, z0, z1, mat="gold", brace="gold2", axis="y"):
    """Open gold truss girder (two chords plus diagonal bracing)."""
    blk(m, x0, x1, y0, y1, z1 - 1, z1, mat)
    blk(m, x0, x1, y0, y1, z0, z0 + 1, mat)
    n = int((y1 - y0) if axis == "y" else (x1 - x0))
    hgt = z1 - z0
    for k in range(n):
        zz = z0 + 1 + (k % max(hgt - 2, 1))
        if axis == "y":
            K.v(m, x0 + 0.5, y0 + k + 0.5, zz, brace)
            K.v(m, x1 - 0.5, y0 + k + 0.5, z0 + hgt - 2 - (k % max(hgt - 2, 1)), brace)
        else:
            K.v(m, x0 + k + 0.5, y0 + 0.5, zz, brace)
            K.v(m, x0 + k + 0.5, y1 - 0.5, z0 + hgt - 2 - (k % max(hgt - 2, 1)), brace)


def column(m, x, y, z0, z1, r=0.8, mat="ivory", cap="gold"):
    """Temple column: ivory shaft with gold foot and capital."""
    m.cylinder((x, y, z0), r + 0.5, 1.0, "z", cap)
    m.cylinder((x, y, z0 + 1), r, float(z1 - z0 - 2), "z", mat)
    m.cylinder((x, y, z1 - 1), r + 0.6, 1.0, "z", cap)


def lamp(m, x, y, core, name="lights", dim=None):
    """One nav lamp stacked on the column at (x, y)."""
    K.stack(m, x, y, core)
    if dim:
        K.glow(m, x, y, core, dim)
    m.anchor(name, x, y)


def emitter_tip(m, x0, x1, y, zc, r):
    """Conical focusing emitter along +x ending at x1: gold collar, cone of
    gold narrowing to a teal-glow point. Records a muzzle at x1."""
    m.cylinder((x0, y, zc), r + 0.8, 1.0, "x", "gold2")
    m.cylinder((x0 + 1, y, zc), r, float(x1 - x0 - 1), "x", "gold", r2=0.6)
    m.cylinder((x1 - 3, y, zc), 1.2, 3.0, "x", "teal_glow_dim", r2=0.5)
    K.v(m, x1 - 0.5, y, int(zc), "teal_glow")
    m.anchor("muzzle", x1, y)
