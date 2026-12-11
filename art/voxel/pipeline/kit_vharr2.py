"""Vharr kit, second pass (vharr2.py): extra shapes on top of kit_vharr for
the larger warship classes: rising crest sickles (crescent hoops over the
hull), glowing lance trenches, hive brood-cell fields, stacked flank blades
and rib frames for half-grown ships in the shipyard cradle.

Coordinates as in kit_vharr (centred voxels, x forward, y port, z up).
"""
import numpy as np

import voxlib as V
import kit_ships as K
import kit_hulls as H
import kit_vharr as X
from kit_hulls import blk, rect
from kit_hulls_t45 import poly2d


def sickle(m, x, y0, z0, s, out, height, rake=6.0, tip_y=3.0, w=(3.0, 0.7), t=(1.4, 0.6), **kw):
    """Crescent crest blade: rises from the hull shoulder (x, y0*s, z0),
    bulges outward by `out`, climbs `height` layers and hooks back over the
    hull to end at tip_y from the centre line, raked aft by `rake`. A row of
    these reads as the concept's arching hoop blades (open at the top)."""
    ctrl = [(x, y0 * s, z0), (x - rake * 0.25, (y0 + out) * s, z0 + height * 0.45),
            (x - rake * 0.6, (y0 + out * 0.4) * s, z0 + height * 1.05), (x - rake, tip_y * s, z0 + height)]
    kw.setdefault("seg", 5)
    kw.setdefault("side", "red_dark")
    return X.sweep(m, ctrl, (w[0], t[0], t[0]), (w[1], t[1], t[1]), mode="flat", power=0.85, **kw)


def trench(m, x0, x1, y, hw, z, every=5, housing="dark", lip="red2", hot="red_glow"):
    """Glowing beam trench along x (lance spine): a raised dark housing with
    a red lip, the core channel `red_glow_dim` and hot `red_glow` focus nodes
    every `every` voxels. Housing top is at layer z + 1."""
    blk(m, x0, x1, y - hw - 1, y + hw + 1, 0, z + 1, housing, only_empty=True)
    blk(m, x0, x1, y - hw - 1, y + hw + 1, z, z + 1, housing)
    r = rect(m, x0, x1, y - hw - 1, y + hw + 1)
    m.paint_top(r & ~rect(m, x0 - 1, x1 + 1, y - hw, y + hw), lip)
    core = rect(m, x0 + 0.5, x1 - 0.5, y - hw, y + hw)
    m.paint_top(core, "red_glow_dim")
    xs, _ = m.xy()
    m.paint_top(core & (np.mod(np.floor(xs - x0), every) == 0), hot)


def cells(m, mask, w=3, h=2, hot_every=7, seed=0, wall="dark", lit="red_glow_dim", hot="red_glow",
          off="red_dark", dark_frac=0.25):
    """Hive brood-cell field painted on the top of `mask`: staggered rows of
    w x h cells separated by dark walls; most cells glow dim, a few hot,
    some dormant (red_dark)."""
    rng = np.random.default_rng(seed)
    x, y = np.broadcast_arrays(*m.xy())
    row = np.floor((y + 200) / (h + 1)).astype(int)
    xs = x + 200 + (row % 2) * ((w + 1) / 2.0)
    col = np.floor(xs / (w + 1)).astype(int)
    inx = np.mod(xs, w + 1) < w
    iny = np.mod(y + 200, h + 1) < h
    cell = mask & inx & iny
    m.paint_top(mask & ~(inx & iny), wall)
    keys = np.unique(np.stack([row[cell], col[cell]], 1), axis=0) if cell.any() else []
    for (r, c) in keys:
        sel = cell & (row == r) & (col == c)
        v = rng.random()
        mat = off if v < dark_frac else (hot if v > 1 - 1.0 / hot_every else lit)
        m.paint_top(sel, mat)


def stacked(m, x, y0, s, z_list, reach, sweep_back, w=3.2, **kw):
    """Vertically stacked flank blades: one swept claw per layer in z_list,
    each higher one a little shorter and set further aft (layered look)."""
    for k, z in enumerate(z_list):
        r = reach - k * 3.0
        b = sweep_back + k * 3.0
        body = "red" if k == len(z_list) - 1 else "red2"
        X.claw(m, (x - k * 2, y0 * s, z), (x - k * 2 - b * 0.3, (y0 + r * 0.9) * s, z + 0.5),
               (x - k * 2 - b, (y0 + r) * s, z - 2), w=(w - k * 0.3, 0.6), h=(1.2, 0.5),
               body=body, **kw)


def rib_frame(m, x, hw, z0, z1, th=1, mat="gunmetal2", cap="gunmetal"):
    """Upright U-shaped rib frame across y (skeleton of a half-grown hull)."""
    blk(m, x, x + th, -hw, hw, z0, z0 + 1, mat)
    for s in (1, -1):
        a, b = (hw - 1, hw) if s > 0 else (-hw, -hw + 1)
        blk(m, x, x + th, a, b, z0, z1, mat)
        # top of the rib curls inward
        a2, b2 = (hw - 3, hw) if s > 0 else (-hw, -hw + 3)
        blk(m, x, x + th, a2, b2, z1 - 1, z1, cap)


def wall_cells(m, x0, x1, rows, only=("gunmetal2",), every=3, seed=0):
    """Lit brood cells on the side walls (seen by the 40 degree camera)."""
    X.slits(m, x0, x1, rows, only=only, every=every, on=2, seed=seed)


def glow_line(m, pts, z, mat="red_glow_dim", nodes=None, node_mat="red_glow"):
    """Umbilical feed: a glowing polyline at layer z, hot beads at `nodes`."""
    K.line(m, pts, z, "red_dark", thick=1)
    K.line(m, pts, z + 1, mat)
    for (nx, ny) in nodes or []:
        K.v(m, nx, ny, z + 1, node_mat)


def panels(m, mask, seed=0, lx=(4, 8), ly=(3, 6), mats=("gunmetal2", "gunmetal2", "gunmetal", "red_dark"),
           seam="dark", sym=True):
    """Break a top surface into irregular charcoal hull panels with dark
    seams (keeps big decks near-black but detailed). Mirrored in y."""
    rng = np.random.default_rng(seed)
    x, y = np.broadcast_arrays(*m.xy())
    yy = np.abs(y) if sym else y
    xs = np.nonzero(mask.any(axis=1))[0]
    if len(xs) == 0:
        return
    i = xs[0]
    pid = np.full(mask.shape, -1)
    seams = np.zeros(mask.shape, bool)
    k = 0
    while i <= xs[-1]:
        L = int(rng.integers(lx[0], lx[1] + 1))
        j = 0.0 if sym else -m.cy
        while j < m.cy:
            W = float(rng.integers(ly[0], ly[1] + 1))
            sel = np.zeros(mask.shape, bool)
            sel[i:i + L] = True
            sel &= (yy >= j) & (yy < j + W)
            pid[sel] = k
            if j > 0:
                seams |= sel & (yy < j + 1)
            k += 1
            j += W
        seams[i, :] = True
        i += L
    mats_k = rng.choice(len(mats), size=k)
    for kk in range(k):
        m.paint_top(mask & (pid == kk), mats[mats_k[kk]])
    m.paint_top(mask & seams, seam)


def brood_pit(m, xc, yc, rx, ry, zf, eggs=1, seed=0, floor="red_glow_dim"):
    """Recessed oval brood bay: cut down to layer zf, glowing floor with a
    hot ring, a dark red lip and dark eggs with hot crowns in the glow."""
    rng = np.random.default_rng(seed)
    x, y = m.xy()
    d = ((x - xc) / rx) ** 2 + ((y - yc) / ry) ** 2
    pit = d <= 1.0
    lip = (d <= 1.5) & ~pit
    K.raise_top(m, lip & (m.heights() > 0), "red_dark")
    m.paint_top(lip & (np.mod(np.floor(np.arctan2(y - yc, x - xc) * 4), 2) == 0), "red2")
    K.cut_above(m, pit, zf)
    m.paint_top(pit, floor)
    m.paint_top(pit & (np.abs(d - 0.45) < 0.12), "red_glow")
    for k in range(eggs):
        ex = xc + (k - (eggs - 1) / 2) * (2 * rx / (eggs + 1))
        ey = yc + rng.uniform(-0.15, 0.15) * ry
        m.ellipsoid((ex, ey, zf), (1.3, 1.2, 2.0), "red_dark")
        K.paint(m, ex, ey, "red_glow")
