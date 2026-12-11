"""Station kit: reusable voxel greebles for Beltbreaker stations (refinery,
outposts). All coordinates are the Model's centred voxel coords: integer
values are voxel EDGES, so box(x0, y0, z0, x1, y1, z1) covers the cells
between them and z1 is the resulting column height.

Only the top surface reads in game, so every helper is built to read from
above: silhouettes, height steps that cast shadows, and top colours.
"""
import math
import random

import numpy as np

import voxlib as V

M = V.M


# ------------------------------------------------------------ cell helpers


def idx(m, x, y):
    """Centred coordinate (any point inside a cell) -> grid index."""
    return int(math.floor(x + m.cx)), int(math.floor(y + m.cy))


def xy(m):
    """Full (sx, sy) arrays of centred column-centre coords."""
    X, Y = m.xy()
    return np.broadcast_to(X, (m.sx, m.sy)), np.broadcast_to(Y, (m.sx, m.sy))


def inside(m, i, j, k=0):
    return 0 <= i < m.sx and 0 <= j < m.sy and 0 <= k < m.sz


def vox(m, x, y, z, mat):
    """Set one voxel; (x, y) is any point inside the cell, z the layer index."""
    i, j = idx(m, x, y)
    if inside(m, i, j, z):
        m.g[i, j, z] = M[mat] if isinstance(mat, str) else mat


def column(m, x, y, z0, z1, mat):
    for z in range(z0, z1):
        vox(m, x, y, z, mat)


def top_paint(m, x, y, mat):
    """Repaint the top voxel of one column."""
    i, j = idx(m, x, y)
    if not inside(m, i, j):
        return
    h = m.heights()[i, j]
    if h > 0:
        m.g[i, j, h - 1] = M[mat]


def rect_mask(m, x0, y0, x1, y1):
    X, Y = xy(m)
    return (X >= x0) & (X <= x1) & (Y >= y0) & (Y <= y1)


def disc_mask(m, cx, cy, r0, r1=None):
    """Columns with centre distance in [r0, r1) (r1 None: disc of radius r0)."""
    X, Y = xy(m)
    d = np.hypot(X - cx, Y - cy)
    return d < r0 if r1 is None else (d >= r0) & (d < r1)


def ring_of_rect(m, x0, y0, x1, y1, w=1):
    """Border cells (width w) of an edge-aligned rectangle."""
    return rect_mask(m, x0, y0, x1, y1) & ~rect_mask(m, x0 + w, y0 + w, x1 - w, y1 - w)


# ------------------------------------------------------------ surface paint


def hazard(m, mask2d, period=4):
    """Diagonal yellow/black hazard stripes on the top voxels of mask2d."""
    X, Y = xy(m)
    s = (np.floor(X) + np.floor(Y)) % period < period / 2
    m.paint_top(mask2d & s, "hazard")
    m.paint_top(mask2d & ~s, "hazard_k")


def plating(m, mask2d, a="deck", b="deck2", cell=4, seed=1):
    """Deck plates: a checker of slightly different tones in `cell`-sized
    panels, with an occasional darker access hatch."""
    X, Y = xy(m)
    ci = np.floor(X / cell)
    cj = np.floor(Y / cell)
    chk = (ci + cj) % 2 == 0
    m.paint_top(mask2d & chk, a)
    m.paint_top(mask2d & ~chk, b)
    rnd = random.Random(seed)
    cells = set(zip(ci[mask2d].astype(int).tolist(), cj[mask2d].astype(int).tolist()))
    for (u, v) in sorted(cells):
        if rnd.random() < 0.18:
            hx, hy = u * cell + 1, v * cell + 1
            hm = mask2d & rect_mask(m, hx, hy, hx + 2, hy + 1)
            m.paint_top(hm, "gunmetal2")


# ------------------------------------------------------------ structures


def truss_x(m, x0, x1, y, z, mat="steel", rung="steel2", width=2, step=2):
    """Open lattice beam along x: two rails `width` apart with rungs every
    `step` voxels, all at layer z (gaps show what lies below)."""
    for x in range(int(x0), int(x1)):
        vox(m, x + 0.5, y + 0.5, z, mat)
        vox(m, x + 0.5, y + width - 0.5, z, mat)
        if (x - int(x0)) % step == 0:
            for w in range(1, width - 1):
                vox(m, x + 0.5, y + w + 0.5, z, rung)


def truss_y(m, y0, y1, x, z, mat="steel", rung="steel2", width=2, step=2):
    for y in range(int(y0), int(y1)):
        vox(m, x + 0.5, y + 0.5, z, mat)
        vox(m, x + width - 0.5, y + 0.5, z, mat)
        if (y - int(y0)) % step == 0:
            for w in range(1, width - 1):
                vox(m, x + w + 0.5, y + 0.5, z, rung)


def pipe_x(m, x0, x1, y, z, mat="pipe", flange="steel2", every=5):
    """One-voxel pipe along x at layer z with raised flanges (cast small
    shadows so the run reads from above)."""
    for x in range(int(x0), int(x1)):
        vox(m, x + 0.5, y + 0.5, z, mat)
        if every and (x - int(x0)) % every == every - 1:
            vox(m, x + 0.5, y + 0.5, z + 1, flange)


def pipe_y(m, y0, y1, x, z, mat="pipe", flange="steel2", every=5):
    for y in range(int(y0), int(y1)):
        vox(m, x + 0.5, y + 0.5, z, mat)
        if every and (y - int(y0)) % every == every - 1:
            vox(m, x + 0.5, y + 0.5, z + 1, flange)


def chimney(m, x, y, r, z0, z1, band="orange", lamp="lamp_red"):
    """Tall smoke stack: steel shaft, hazard bands, sooty hollow top and an
    aircraft-warning lamp on the rim. Returns the stack-top centre."""
    m.cylinder((x, y, z0), r, z1 - z0, "z", "steel")
    for zb in (z1 - 3, z0 + (z1 - z0) // 2):
        m.cylinder((x, y, zb), r + 0.01, 1, "z", band, only_solid=True)
    m.cylinder((x, y, z1 - 1), r, 1, "z", "steel2", only_solid=True)
    # hollow mouth with soot
    # red/white warning checker on the rim, sooty hollow mouth
    X, Y = xy(m)
    seg = np.floor((np.arctan2(Y - y, X - x) + math.pi) / (math.tau / 8)) % 2 == 0
    rim = disc_mask(m, x, y, r + 0.1)
    m.paint_top(rim & seg, "orange")
    m.paint_top(rim & ~seg, "white")
    m.carve(_cyl_mask(m, x, y, r - 1.0, z1 - 3, z1))
    m.paint_top(disc_mask(m, x, y, r - 1.0), "dark")
    if lamp:
        vox(m, x + r - 0.6, y + r * 0.3, z1 - 1, lamp)
    return (x, y, z1)


def _cyl_mask(m, x, y, r, z0, z1):
    X, Y, Z = m._grid()
    return ((X - x) ** 2 + (Y - y) ** 2 <= r * r) & (Z >= z0) & (Z <= z1)


def silo(m, x, y, r, z0, z1, mat="white", band="orange", cap="brass"):
    """Storage silo seen from above: white drum, domed top (height steps
    shade it), orange rim ring, central hatch."""
    m.cylinder((x, y, z0), r, z1 - z0, "z", mat)
    m.cylinder((x, y, z0 + 2), r + 0.01, 1, "z", band, only_solid=True)
    m.ellipsoid((x, y, z1), (r - 0.4, r - 0.4, 2.4), "white")
    m.paint_top(disc_mask(m, x, y, r - 0.3, r + 0.1), "white2")
    m.paint_top(disc_mask(m, x, y, 0.75), cap)


def solar_wing(m, x0, y0, x1, y1, z, along="y", panel=4, cell=3):
    """Flat solar array at layer z: cells with a light grid every `cell`
    voxels, steel frame and a gap between panels so the wing reads as segments."""
    X, Y = xy(m)
    area = rect_mask(m, x0, y0, x1, y1)
    a = (Y - y0) if along == "y" else (X - x0)
    gap = np.floor(a) % (panel + 1) == panel
    cells = area & ~gap
    ii, jj = np.nonzero(cells)
    m.g[ii, jj, z] = M["solar"]
    u = np.floor(X - x0) % cell == cell - 1
    v = np.floor(Y - y0) % cell == cell - 1
    line = cells & (u | v)
    ii, jj = np.nonzero(line)
    m.g[ii, jj, z] = M["solar_line"]


def radiator(m, x0, y0, x1, y1, z, along="x"):
    """Radiator panel: ribbed fins alternating one voxel up/down along `along`
    (ribs run across), so the sun rakes a stripe pattern of shadows."""
    X, Y = xy(m)
    area = rect_mask(m, x0, y0, x1, y1)
    a = np.floor(X if along == "x" else Y)
    ii, jj = np.nonzero(area)
    m.g[ii, jj, z] = M["radiator"]
    hi = area & (a % 2 == 0)
    ii, jj = np.nonzero(hi)
    m.g[ii, jj, z + 1] = M["radiator"]
    rim = area & ring_of_rect(m, x0, y0, x1, y1)
    ii, jj = np.nonzero(rim)
    m.g[ii, jj, z] = M["steel2"]


def antenna(m, x, y, z0, z1, tip="lamp_red", mat="steel"):
    column(m, x, y, z0, z1, mat)
    vox(m, x, y, z1, tip)
    return (x, y, z1)


def dish(m, x, y, r, z0, z_mast):
    """Comms dish on a mast: white disc, dark feed at the centre."""
    column(m, x, y, z0, z_mast, "steel2")
    m.ellipsoid((x, y, z_mast + 0.5), (r, r, 1.2), "white", only_empty=True)
    m.paint_top(disc_mask(m, x, y, r - 0.6, r + 0.2), "white2")
    vox(m, x, y, z_mast + 1, "dark")
    vox(m, x, y, z_mast + 2, "lamp_white")


def vent_grille(m, x0, y0, x1, y1, ztop, glow="furnace", along="x"):
    """Recessed vent: slots carved one voxel into the roof, alternating
    glowing slats and dark bars."""
    X, Y = xy(m)
    area = rect_mask(m, x0, y0, x1, y1)
    a = np.floor(X if along == "x" else Y)
    ii, jj = np.nonzero(area)
    m.g[ii, jj, ztop - 1:] = 0
    hot = area & (a % 2 == 0)
    ii, jj = np.nonzero(hot)
    m.g[ii, jj, ztop - 2] = M[glow]
    ii, jj = np.nonzero(area & ~hot)
    m.g[ii, jj, ztop - 2] = M["dark"]


def window_row(m, x0, x1, y, mat="window", frame="white2", pattern=(1, 1, 0)):
    """Row of glowing windows painted on the top voxels along x at row y,
    following `pattern` (1 = window, 0 = frame). Returns the row centre."""
    n = 0
    for x in range(int(x0), int(x1)):
        on = pattern[n % len(pattern)]
        top_paint(m, x + 0.5, y + 0.5, mat if on else frame)
        n += 1
    return ((x0 + x1) / 2.0, y + 0.5)


def window_col(m, y0, y1, x, mat="window", frame="white2", pattern=(1, 1, 0)):
    n = 0
    for y in range(int(y0), int(y1)):
        on = pattern[n % len(pattern)]
        top_paint(m, x + 0.5, y + 0.5, mat if on else frame)
        n += 1
    return (x + 0.5, (y0 + y1) / 2.0)


def greebles(m, mask2d, base_h, n, seed=7, mats=("gunmetal", "steel2", "pipe", "gunmetal2", "white2")):
    """Scatter small boxes (vents, junction boxes, tanks) over columns of mask2d
    whose top is exactly base_h, never touching each other."""
    rnd = random.Random(seed)
    h = m.heights()
    free = mask2d & (h == base_h)
    cand = list(zip(*np.nonzero(free)))
    rnd.shuffle(cand)
    used = np.zeros_like(free)
    placed = 0
    for (i, j) in cand:
        if placed >= n:
            break
        w, d = rnd.choice([(1, 1), (2, 1), (1, 2), (2, 2), (3, 1), (1, 3)])
        if i + w > m.sx or j + d > m.sy:
            continue
        i0, i1, j0, j1 = max(i - 1, 0), min(i + w + 1, m.sx), max(j - 1, 0), min(j + d + 1, m.sy)
        if not free[i:i + w, j:j + d].all() or used[i0:i1, j0:j1].any():
            continue
        hh = rnd.choice([1, 1, 2])
        mat = M[rnd.choice(mats)]
        m.g[i:i + w, j:j + d, base_h:base_h + hh] = mat
        if w * d >= 2 and rnd.random() < 0.3:
            m.g[i, j, base_h + hh - 1] = M[rnd.choice(["copper", "hazard", "orange"])]
        used[i:i + w, j:j + d] = True
        placed += 1
    return placed


# ------------------------------------------------- fine-scale detail (1.5u voxels)


def top_layer(m, mask2d, mat, dz=0):
    """Set the voxel at height (top + dz) of each masked column: dz=0 adds one
    voxel on top, dz=-1 repaints the top, dz=-2 the one below, etc."""
    h = m.heights()
    mm = M[mat] if isinstance(mat, str) else mat
    for (i, j) in zip(*np.nonzero(mask2d & (h > 0))):
        z = h[i, j] + dz
        if 0 <= z < m.sz:
            m.g[i, j, z] = mm


def sink(m, mask2d, mat, depth=1):
    """Carve the top `depth` voxels of masked columns and paint the new top:
    recessed seams, slots and window panes that catch real shadow."""
    h = m.heights()
    mm = M[mat] if isinstance(mat, str) else mat
    for (i, j) in zip(*np.nonzero(mask2d & (h > depth))):
        m.g[i, j, h[i, j] - depth:] = 0
        m.g[i, j, h[i, j] - depth - 1] = mm


def erode(mask, n=1):
    out = mask.copy()
    for _ in range(n):
        e = out.copy()
        e[1:, :] &= out[:-1, :]
        e[:-1, :] &= out[1:, :]
        e[:, 1:] &= out[:, :-1]
        e[:, :-1] &= out[:, 1:]
        out = e
    return out


def seam_plating(m, mask2d, a="deck", b="deck2", cell=8, seam="gunmetal2", seed=1,
                 hatch=0.2, offset=(0, 0)):
    """Deck plates in `cell`-sized panels of two tones, separated by one-voxel
    seams sunk one voxel deep; some plates carry a hatch or a floor grate."""
    X, Y = xy(m)
    u = X - offset[0]
    v = Y - offset[1]
    ci, cj = np.floor(u / cell), np.floor(v / cell)
    chk = (ci + cj) % 2 == 0
    m.paint_top(mask2d & chk, a)
    m.paint_top(mask2d & ~chk, b)
    rnd = random.Random(seed)
    lu, lv = np.floor(u) % cell, np.floor(v) % cell
    cells = sorted(set(zip(ci[mask2d].astype(int).tolist(), cj[mask2d].astype(int).tolist())))
    for (p, q) in cells:
        r = rnd.random()
        if r < hatch:
            plate = mask2d & (ci == p) & (cj == q)
            hm = plate & (lu >= 2) & (lu <= cell - 3) & (lv >= 2) & (lv <= cell - 4)
            if hm.sum() >= 4:
                m.paint_top(hm, "gunmetal2")
                m.paint_top(plate & (lu == 2) & (lv == 2), "steel")
        elif r < hatch * 1.6:
            plate = mask2d & (ci == p) & (cj == q)
            gm = plate & (lu >= 2) & (lu <= cell - 3) & (lv >= 2) & (lv <= cell - 3)
            if gm.sum() >= 4:
                sink(m, gm & (lv % 2 == 0), "dark")
    sink(m, mask2d & ((lu == 0) | (lv == 0)), seam)


def rivets(m, mask2d, every=3, mat="steel", phase=0):
    """Raised one-voxel rivet bumps on every `every`-th masked column."""
    X, Y = xy(m)
    pick = mask2d & ((np.floor(X) + np.floor(Y) + phase) % every == 0)
    top_layer(m, pick, mat, 0)


def chevrons(m, mask2d, along="x", centre=0.0, period=6, flip=False):
    """Yellow/black chevron (V) stripes on top voxels of mask2d, pointing
    along +`along` (or - with flip), symmetric about `centre` across it."""
    X, Y = xy(m)
    a, c = (X, Y) if along == "x" else (Y, X)
    if flip:
        a = -a
    s = np.floor(a + np.abs(c - centre)) % period < period / 2
    m.paint_top(mask2d & s, "hazard")
    m.paint_top(mask2d & ~s, "hazard_k")


def railing(m, mask2d, mat="steel", post="steel2", every=4, h=1):
    """Guard rail along a 1-voxel line: a raised rail `h` voxels above the
    surface, posts one higher every `every` voxels."""
    X, Y = xy(m)
    for _ in range(h):
        top_layer(m, mask2d, mat, 0)
    posts = mask2d & ((np.floor(X) + np.floor(Y)) % every == 0)
    top_layer(m, posts, post, 0)


def louvre(m, x0, y0, x1, y1, along="x", hot=None, mat="steel2", gap="dark"):
    """Vent with slats: alternate rows sunk two voxels (dark or glowing) and
    raised slats, so the sun rakes a ribbed shadow."""
    X, Y = xy(m)
    area = rect_mask(m, x0, y0, x1, y1)
    a = np.floor(X if along == "x" else Y)
    slot = area & (a % 2 == 1)
    sink(m, slot, hot or gap, depth=1)
    m.paint_top(area & ~slot, mat)


def ladder(m, x0, y0, x1, y1, along="x", mat="steel", rung="hazard"):
    """Access ladder / step strip lying across a surface: two side rails one
    voxel up, rungs between them every other voxel, gaps sunk."""
    X, Y = xy(m)
    area = rect_mask(m, x0, y0, x1, y1)
    a = np.floor(X if along == "x" else Y)
    b = np.floor(Y if along == "x" else X)
    lo, hi = (np.floor(y0 + 0.5), np.floor(y1 - 0.5)) if along == "x" else (np.floor(x0 + 0.5), np.floor(x1 - 0.5))
    side = area & ((b == lo) | (b == hi))
    mid = area & ~side
    top_layer(m, side, mat, 0)
    m.paint_top(mid & (a % 2 == 0), rung)
    sink(m, mid & (a % 2 == 1), "dark")


def pipe_run(m, a0, a1, c, z, along="x", width=2, mat="pipe", flange="steel2", every=8, phase=0):
    """Pipe `width` voxels across with its top at layer z-1 (columns from z-3),
    flanged collars one voxel wider and taller every `every` voxels."""
    for a in range(int(a0), int(a1)):
        for w in range(width):
            px, py = (a + 0.5, c + w + 0.5) if along == "x" else (c + w + 0.5, a + 0.5)
            column(m, px, py, max(z - 3, 0), z, mat)
        if every and (a - int(a0) + phase) % every == 0:
            for w in range(-1, width + 1):
                px, py = (a + 0.5, c + w + 0.5) if along == "x" else (c + w + 0.5, a + 0.5)
                column(m, px, py, max(z - 3, 0), z + 1, flange)


def hvac(m, x0, y0, x1, y1, z0, h=3, fan_r=None):
    """Roof machinery: a gunmetal unit with a steel lid, a dark fan grille
    disc (if fan_r) and a slatted vent on the rest."""
    m.box(x0, y0, z0, x1, y1, z0 + h, "gunmetal")
    m.paint_top(rect_mask(m, x0, y0, x1, y1), "steel2")
    m.paint_top(ring_of_rect(m, x0, y0, x1, y1), "gunmetal")
    if fan_r:
        cx, cy = x0 + fan_r + 1, (y0 + y1) / 2
        sink(m, disc_mask(m, cx, cy, fan_r), "dark")
        m.paint_top(disc_mask(m, cx, cy, 0.8), "steel")
        if x1 - (cx + fan_r) >= 3:
            louvre(m, cx + fan_r + 1, y0 + 1, x1 - 1, y1 - 1, along="x")
    else:
        louvre(m, x0 + 1, y0 + 1, x1 - 1, y1 - 1, along="x")


def window_strip(m, a0, a1, c, along="x", pane=3, bright=3, frame="gunmetal2", depth=1):
    """Framed window row one voxel deep at row/column c: panes of window_dim
    sunk `depth` voxels between raised mullions; only the middle voxel of
    every `bright`-th pane glows bright. Returns the strip centre."""
    n = 0
    for a in range(int(a0), int(a1)):
        k = (a - int(a0)) % (pane + 1)
        px, py = (a + 0.5, c + 0.5) if along == "x" else (c + 0.5, a + 0.5)
        msk = rect_mask(m, px - 0.5, py - 0.5, px + 0.5, py + 0.5)
        if k == pane:
            m.paint_top(msk, frame)
            n += 1
        else:
            lit = (n % bright == 0) and k == pane // 2
            sink(m, msk, "window" if lit else "window_dim", depth)
    return ((a0 + a1) / 2.0, c + 0.5) if along == "x" else (c + 0.5, (a0 + a1) / 2.0)


def lattice(m, a0, a1, c, z, along="x", width=4, mat="steel", brace="steel2", step=4):
    """Finer truss: two chords `width` apart at layer z with zig-zag diagonal
    bracing between them (one layer lower), open gaps between."""
    for a in range(int(a0), int(a1)):
        t = (a - int(a0)) % (2 * step)
        w = t if t < step else 2 * step - t
        off = int(round(w * (width - 1) / step))
        for (ww, mm, zz) in ((0, mat, z), (width - 1, mat, z), (off, brace, z - 1)):
            px, py = (a + 0.5, c + ww + 0.5) if along == "x" else (c + ww + 0.5, a + 0.5)
            if mm == brace and ww in (0, width - 1):
                continue
            vox(m, px, py, zz, mm)
