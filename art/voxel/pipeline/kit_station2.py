"""Station kit 2: extra greebles for the hub station and the industry
structures (depot, power, lab, terminal). Builds on kit_station: same
centred-coordinate conventions (integer values are voxel edges; z1 of a box
is the resulting column height). Everything is designed to read from above
at roughly 40 degrees off top-down.
"""
import math
import random

import numpy as np

import kit_station as K
import voxlib as V

M = V.M


# ------------------------------------------------------------ shapes


def ngon(cx, cy, r, n=8, rot=None):
    """Polygon points (centred coords); default rotation puts flats on the axes."""
    if rot is None:
        rot = math.pi / n
    return [(cx + r * math.cos(rot + k * math.tau / n), cy + r * math.sin(rot + k * math.tau / n)) for k in range(n)]


def poly_mask(m, pts):
    tmp = V.Model(m.sx, m.sy, 1)
    tmp.polygon(pts, 0, 1, 1)
    return tmp.g[:, :, 0] == 1


def prism(m, pts, z0, z1, mat):
    m.polygon(pts, z0 + 0.01, z1 - 0.01, mat)
    return poly_mask(m, pts)


def extrude(m, mask2d, z0, z1, mat):
    """Fill columns of mask2d from layer z0 up to (excluding) z1."""
    mm = M[mat] if isinstance(mat, str) else mat
    m.g[mask2d, int(z0):int(z1)] = mm


def band(mask2d, inset=1, width=1):
    """Band of cells `inset` cells inside a mask's border, `width` wide."""
    a = K.erode(mask2d, inset)
    return a & ~K.erode(a, width)


def angle_of(m, cx, cy):
    X, Y = K.xy(m)
    return np.arctan2(Y - cy, X - cx)


def ring_windows(m, mask2d, cx, cy, n=24, lit_every=3, frame="gunmetal2", duty=0.68, depth=1, phase=0.0):
    """Framed window panes around a closed band (any shape) by angle about
    (cx, cy): n panes of window_dim sunk `depth`, mullions between, every
    `lit_every`-th pane bright. Returns a few window centre points."""
    a = (angle_of(m, cx, cy) + math.pi) / math.tau * n + phase
    k = np.floor(a)
    f = a - k
    pane = mask2d & (f < duty)
    lit = pane & (k % lit_every == 0) & (np.abs(f - duty / 2) < duty / 3)
    m.paint_top(mask2d & ~pane, frame)
    K.sink(m, pane & ~lit, "window_dim", depth)
    K.sink(m, lit, "window", depth)
    X, Y = K.xy(m)
    pts = []
    for q in range(4):
        ang = q * math.pi / 2 + math.pi / 4
        sel = mask2d & (np.abs(np.angle(np.exp(1j * (np.arctan2(Y - cy, X - cx) - ang)))) < 0.3)
        if sel.any():
            pts.append((float(X[sel].mean()), float(Y[sel].mean())))
    return pts


def radial_seams(m, mask2d, cx, cy, n=8, width=0.5, mat="white2", sink=True, phase=0.0, rmin=0.0):
    X, Y = K.xy(m)
    a = np.arctan2(Y - cy, X - cx) + phase
    r = np.hypot(X - cx, Y - cy)
    s = mask2d & (np.abs(np.sin(n / 2 * a)) * r < width) & (r > rmin)
    if sink:
        K.sink(m, s, mat)
    else:
        m.paint_top(s, mat)
    return s


def dome(m, cx, cy, r, z0, h, mat="white", rim="white2", seams=8, seam_mat="white2"):
    """Stepped dome on a ring collar: ellipsoid cap, radial panel seams, rim ring."""
    m.ellipsoid((cx, cy, z0), (r, r, h), mat)
    dm = K.disc_mask(m, cx, cy, r)
    m.paint_top(K.disc_mask(m, cx, cy, r - 1.0, r + 0.1), rim)
    if seams:
        radial_seams(m, dm & ~K.disc_mask(m, cx, cy, 1.6), cx, cy, n=seams, mat=seam_mat, sink=False)
    return dm


def cooling_tower(m, cx, cy, r0, rw, r1, z0, z1, mat="white", band_mat="hazard", steam=True):
    """Hyperboloid cooling tower: radius r0 at base, waist rw at 2/3 height,
    r1 at the lip; hollow throat (dark) with a lighter steam haze inside."""
    H = z1 - z0
    for z in range(int(z0), int(z1)):
        t = (z - z0) / max(H - 1, 1)
        tw = 0.66
        if t < tw:
            r = r0 + (rw - r0) * math.sin(t / tw * math.pi / 2)
        else:
            r = rw + (r1 - rw) * ((t - tw) / (1 - tw)) ** 2
        m.cylinder((cx, cy, z), r, 0.99, "z", mat)
    # bands
    for zb in (z0 + 3, z1 - 2):
        m.box(cx - r0 - 1, cy - r0 - 1, zb, cx + r0 + 1, cy + r0 + 1, zb + 1, band_mat, only_solid=True)
    m.carve(K._cyl_mask(m, cx, cy, min(rw, r1) - 1.3, z0 + 3, m.sz))
    m.paint_top(K.disc_mask(m, cx, cy, r1 - 1.3), "dark")
    lip = K.disc_mask(m, cx, cy, r1 - 1.3, r1 + 0.2)
    X, Y = K.xy(m)
    seg = np.floor((np.arctan2(Y - cy, X - cx) + math.pi) / (math.tau / 16)) % 2 == 0
    m.paint_top(lip, "white2")
    m.paint_top(lip & seg & K.disc_mask(m, cx, cy, r1 - 0.6, r1 + 0.2), band_mat)
    if steam:
        # steam: a pale haze disc a few layers down inside the throat
        st = K.disc_mask(m, cx + 0.8, cy - 0.8, r1 - 2.6)
        m.g[st, z1 - 6] = M["white2"]
        st2 = K.disc_mask(m, cx + 1.2, cy - 1.2, r1 - 3.8)
        m.g[st2, z1 - 5] = M["white"]
    return (cx, cy, z1)


def container(m, x0, y0, x1, y1, z0, h=3, mat="teal", mat2=None, along="x", seed=0):
    """Shipping container: corrugated top (alternate ribs one shade darker),
    darker door end, steel corner castings."""
    mat2 = mat2 or mat
    m.box(x0, y0, z0, x1, y1, z0 + h, mat)
    X, Y = K.xy(m)
    area = K.rect_mask(m, x0, y0, x1, y1)
    a = np.floor(X if along == "x" else Y)
    m.paint_top(area & (a % 2 == 1), mat2)
    end = K.rect_mask(m, x1 - 1, y0, x1, y1) if along == "x" else K.rect_mask(m, x0, y1 - 1, x1, y1)
    m.paint_top(end, "gunmetal2")
    for (cx, cy) in ((x0 + 0.5, y0 + 0.5), (x1 - 0.5, y0 + 0.5), (x0 + 0.5, y1 - 0.5), (x1 - 0.5, y1 - 0.5)):
        K.top_paint(m, cx, cy, "steel")


def h_pad(m, cx, cy, half, z, accent="hazard", letter="white", lamp="lamp_green", base="gunmetal",
          deck="deck", edge_lamp="lamp_green_dim"):
    """Square landing pad: raised slab with a darker lip, chevron border,
    a big H, corner lamps and edge marker lights. Returns lamp positions."""
    m.box(cx - half - 1, cy - half - 1, 0, cx + half + 1, cy + half + 1, z - 2, "gunmetal2")
    m.box(cx - half, cy - half, 0, cx + half, cy + half, z, base)
    pad = K.rect_mask(m, cx - half, cy - half, cx + half, cy + half)
    m.paint_top(pad, deck)
    K.seam_plating(m, K.erode(pad, 3), a="deck", b="deck2", cell=6, seam="gunmetal2", hatch=0.0,
                   offset=(cx - half, cy - half))
    border = K.ring_of_rect(m, cx - half, cy - half, cx + half, cy + half, w=1)
    K.hazard(m, border, period=4)
    # accent touchdown square line (gaps on the axes)
    sq = K.ring_of_rect(m, cx - half + 2, cy - half + 2, cx + half - 2, cy + half - 2, w=1)
    m.paint_top(sq & ~K.rect_mask(m, cx - 2, cy - half, cx + 2, cy + half) &
                ~K.rect_mask(m, cx - half, cy - 2, cx + half, cy + 2), accent)
    # H (vertical bars along y)
    hw = max(2, int(round(half * 0.5)))
    hh = max(3, int(round(half * 0.7)))
    hm = (K.rect_mask(m, cx - hw - 1, cy - hh, cx - hw + 1, cy + hh) |
          K.rect_mask(m, cx + hw - 1, cy - hh, cx + hw + 1, cy + hh) |
          K.rect_mask(m, cx - hw, cy - 1, cx + hw, cy + 1))
    m.paint_top(hm, letter)
    lamps = []
    for (sx, sy) in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
        lx, ly = cx + sx * (half - 0.5), cy + sy * (half - 0.5)
        K.vox(m, lx, ly, z, lamp)
        lamps.append((lx, ly))
    if edge_lamp:
        for t in (-0.5, 0.0, 0.5):
            for (lx, ly) in ((cx + t * half * 1.2, cy - half - 0.5), (cx + t * half * 1.2, cy + half + 0.5),
                             (cx - half - 0.5, cy + t * half * 1.2), (cx + half + 0.5, cy + t * half * 1.2)):
                K.vox(m, lx, ly, z - 2, edge_lamp)
    return lamps


def round_pad(m, cx, cy, r, z, accent="orange", lamp="lamp_green", n_lamps=6):
    """Round landing pad (station style): octagon slab, chevron rim pointing in,
    white ring and accent target. Returns lamp positions."""
    pts = ngon(cx, cy, r, 8, math.pi / 8)
    big = ngon(cx, cy, r + 1.2, 8, math.pi / 8)
    prism(m, big, 0, z - 2, "gunmetal2")
    prism(m, pts, 0, z, "gunmetal")
    X, Y = K.xy(m)
    d = np.hypot(X - cx, Y - cy)
    pa = np.arctan2(Y - cy, X - cx)
    pad = poly_mask(m, pts) & (m.heights() == z)
    m.paint_top(pad, "deck")
    K.sink(m, pad & (np.abs(np.sin(4 * pa)) * d < 0.5) & (d > 3.0) & (d < r - 2.2), "deck2")
    rim = pad & (d > r - 1.8)
    s = np.floor((pa / math.tau) * 32 + (d - r) * 0.9) % 2 == 0
    m.paint_top(rim & s, "hazard")
    m.paint_top(rim & ~s, "hazard_k")
    m.paint_top(pad & (np.abs(d - (r - 3.2)) < 0.55), "white")
    m.paint_top(pad & (d < 1.8), accent)
    m.paint_top(pad & (d < 0.8), "white")
    lamps = []
    for k in range(n_lamps):
        a = math.pi / n_lamps + k * math.tau / n_lamps
        lx, ly = cx + (r - 2.2) * math.cos(a), cy + (r - 2.2) * math.sin(a)
        K.vox(m, lx, ly, z, lamp)
        lamps.append((lx, ly))
    return lamps


def gantry(m, x0, x1, y0, y1, z, along="y", mat="orange", mat2="orange2", leg=2, trolley_at=0.5,
           trolley="steel", lamp="lamp_amber"):
    """Portal gantry crane: two legs (at the `along` ends), a twin-girder beam
    with hazard ends at layer z, a trolley with hoist on the beam."""
    if along == "y":
        for yy in (y0, y1 - leg):
            m.box(x0, yy, 0, x1, yy + leg, z, mat2)
            m.paint_top(K.rect_mask(m, x0, yy, x1, yy + leg), mat)
        m.box(x0, y0, z - 2, x1, y1, z, mat)
        K.sink(m, K.rect_mask(m, x0 + 1, y0 + leg, x1 - 1, y1 - leg), "orange2" if mat == "orange" else mat2)
        K.chevrons(m, K.rect_mask(m, x0, y0, x1, y0 + leg) | K.rect_mask(m, x0, y1 - leg, x1, y1), along="y",
                   centre=(x0 + x1) / 2, period=4)
        ty = y0 + (y1 - y0) * trolley_at
        m.box(x0 - 1, ty - 2, z - 1, x1 + 1, ty + 2, z + 2, trolley)
        m.paint_top(K.rect_mask(m, x0 - 1, ty - 2, x1 + 1, ty + 2), "steel2")
        m.cylinder((x0 - 1, ty, z + 2), 1.0, x1 - x0 + 2, "x", "copper")
        K.vox(m, x0 + 0.5, y1 - 0.5, z, lamp)
        K.vox(m, x1 - 0.5, y0 + 0.5, z, lamp)
        return [(x0 + 0.5, y1 - 0.5), (x1 - 0.5, y0 + 0.5)]
    else:
        for xx in (x0, x1 - leg):
            m.box(xx, y0, 0, xx + leg, y1, z, mat2)
            m.paint_top(K.rect_mask(m, xx, y0, xx + leg, y1), mat)
        m.box(x0, y0, z - 2, x1, y1, z, mat)
        K.sink(m, K.rect_mask(m, x0 + leg, y0 + 1, x1 - leg, y1 - 1), mat2)
        K.chevrons(m, K.rect_mask(m, x0, y0, x0 + leg, y1) | K.rect_mask(m, x1 - leg, y0, x1, y1), along="x",
                   centre=(y0 + y1) / 2, period=4)
        tx = x0 + (x1 - x0) * trolley_at
        m.box(tx - 2, y0 - 1, z - 1, tx + 2, y1 + 1, z + 2, trolley)
        m.paint_top(K.rect_mask(m, tx - 2, y0 - 1, tx + 2, y1 + 1), "steel2")
        K.vox(m, x0 + 0.5, y0 + 0.5, z, lamp)
        K.vox(m, x1 - 0.5, y1 - 0.5, z, lamp)
        return [(x0 + 0.5, y0 + 0.5), (x1 - 0.5, y1 - 0.5)]


def glass_roof(m, x0, y0, x1, y1, z, cell=3, frame="white2", lit=0.35, seed=1, ridge=True):
    """Glazed roof: glass panes in a white frame grid; some panes lit warm
    (window_dim / window) so the labs read as occupied. Ridge raised."""
    X, Y = K.xy(m)
    area = K.rect_mask(m, x0, y0, x1, y1)
    m.paint_top(area, frame)
    u = np.floor(X - x0)
    v = np.floor(Y - y0)
    pane = area & (u % cell != 0) & (v % cell != 0) & K.erode(area, 1)
    rnd = random.Random(seed)
    ci, cj = np.floor((X - x0) / cell), np.floor((Y - y0) / cell)
    cells = sorted(set(zip(ci[pane].astype(int).tolist(), cj[pane].astype(int).tolist())))
    litm = np.zeros_like(pane)
    for (p, q) in cells:
        if rnd.random() < lit:
            litm |= pane & (ci == p) & (cj == q)
    K.sink(m, pane & ~litm, "glass")
    K.sink(m, litm, "window_dim")
    hot = litm & ((u + v) % 4 == 1)
    m.paint_top(hot, "window")
    return ((x0 + x1) / 2, (y0 + y1) / 2)


def mast(m, x, y, z0, z1, mat="steel", base="gunmetal2", tip="lamp_red", foot=1.5):
    m.box(x - foot, y - foot, z0, x + foot, y + foot, z0 + 1, base)
    K.column(m, x, y, z0, z1, mat)
    K.vox(m, x, y, z1, tip)
    return (x, y)


def beacon(m, x, y, z, lamp="lamp_red", halo=None):
    """Lamp voxel with an optional dim halo cross one layer below."""
    if halo:
        for (dx, dy) in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            K.vox(m, x + dx, y + dy, z - 1, halo)
    K.vox(m, x, y, z, lamp)
    return (x, y)


def corner_panels(m, x0, y0, x1, y1, mat, mat2, s=4):
    for (ox, oy) in ((x0, y0), (x1 - s, y0), (x0, y1 - s), (x1 - s, y1 - s)):
        m.paint_top(K.rect_mask(m, ox, oy, ox + s, oy + s), mat)
        m.paint_top(K.rect_mask(m, ox + 1, oy + 1, ox + s - 1, oy + s - 1), mat2)


def block(m, x0, y0, x1, y1, z0, z1, mat="white", edge="white2", band_mat=None, seams=True, seed=1, cell=8):
    """White building block: edge trim, seam plating on the roof, optional
    accent band on the side walls (visible on the camera-facing side)."""
    m.box(x0, y0, z0, x1, y1, z1, mat)
    if band_mat:
        m.box(x0, y0, z0 + (z1 - z0) // 2 - 1, x1, y1, z0 + (z1 - z0) // 2 + 1, band_mat, only_solid=True)
    top = K.rect_mask(m, x0, y0, x1, y1)
    if seams and (x1 - x0) > 6 and (y1 - y0) > 6:
        K.seam_plating(m, top & ~K.ring_of_rect(m, x0, y0, x1, y1, 2), a=mat, b=mat, cell=cell, seam=edge,
                       seed=seed, hatch=0.0, offset=(x0, y0))
    m.paint_top(K.ring_of_rect(m, x0, y0, x1, y1), edge)
    return top


def skirt_deck(m, pts_outer, pts_inner, h, seed=3, cell=8, rail=True):
    """Hull deck slab with a darker lower skirt step, seam plating and an
    edge rail; returns the deck mask."""
    prism(m, pts_outer, 0, h - 2, "gunmetal2")
    prism(m, pts_inner, 0, h, "gunmetal")
    deck = (m.heights() == h) & poly_mask(m, pts_inner)
    edge = deck & ~K.erode(deck, 1)
    K.seam_plating(m, deck & ~edge, a="deck", b="deck2", cell=cell, seed=seed, hatch=0.2)
    sk = (m.heights() == h - 2) & poly_mask(m, pts_outer)
    K.rivets(m, sk & ~K.erode(sk, 1), every=3, mat="gunmetal")
    return deck, edge


def finish_edge(m, edge, h, seed=21, n=10, free=None):
    e = edge & (m.heights() == h)
    K.railing(m, e, mat="steel2", post="steel", every=4)
    if free is not None:
        K.greebles(m, K.erode(free & (m.heights() == h), 1), h, n, seed=seed)


def tank_h(m, x0, x1, y, r, z, mat="white", band_mat="teal", cap="steel"):
    """Horizontal pressure tank along x, axis at height z, radius r."""
    m.cylinder((x0, y, z), r, x1 - x0, "x", mat)
    for xb in (x0 + 2, x1 - 3):
        m.cylinder((xb, y, z), r + 0.05, 1, "x", band_mat, only_solid=True)
    m.ellipsoid((x0, y, z), (1.6, r, r), cap, only_empty=True)
    m.ellipsoid((x1, y, z), (1.6, r, r), cap, only_empty=True)
