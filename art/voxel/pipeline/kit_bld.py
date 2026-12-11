"""Building kit: helpers on top of kit_station for the industry buildings
(factory, drone fab, shipyard, trade port, crusher). Same coordinate
conventions as kit_station: centred voxel coords, integer values are voxel
edges, box(x0, y0, z0, x1, y1, z1) covers the cells between them and z1 is
the resulting column height.
"""
import math
import random

import numpy as np

import kit_station as K
import voxlib as V

M = V.M


def gp(x, y):
    """Centred voxel coords -> game px from the body centre."""
    return [round(x * V.VOXEL, 2), round(-y * V.VOXEL, 2)]


def ang(frm, to):
    """Clockwise game angle (deg) from frm to to (voxel coords, y up)."""
    return round(math.degrees(math.atan2(-(to[1] - frm[1]), to[0] - frm[0])) % 360, 1)


def chamfer(x0, y0, x1, y1, c):
    return [(x0 + c, y0), (x1 - c, y0), (x1, y0 + c), (x1, y1 - c), (x1 - c, y1), (x0 + c, y1), (x0, y1 - c), (x0, y0 + c)]


# ------------------------------------------------------------ hull deck


def deck_slab(m, x0, y0, x1, y1, deck, c=5, seed=3, skirt=2):
    """Refinery-style hull: darker chamfered underskirt `skirt` voxels wider and
    two lower, the deck slab on top with seam plating and a rivet row on the
    skirt. Returns (deck_mask, edge_mask)."""
    m.polygon(chamfer(x0 - skirt, y0 - skirt, x1 + skirt, y1 + skirt, c + 1), 0, deck - 2, "gunmetal2")
    m.polygon(chamfer(x0, y0, x1, y1, c), 0, deck, "gunmetal")
    deck_mask = m.heights() == deck
    edge = deck_mask & ~K.erode(deck_mask, 1)
    K.seam_plating(m, deck_mask & ~edge, a="deck", b="deck2", cell=8, seed=seed, hatch=0.22, offset=(0, 1))
    sk = m.heights() == deck - 2
    K.rivets(m, sk & ~K.erode(sk, 1), every=3, mat="gunmetal")
    return deck_mask, edge


def finish_deck(m, deck, edge, seed=21, n=14, avoid=None, lamps=()):
    """Deck guard rail on the remaining hull edge, greebles on free deck and
    red edge running lights (anchors 'lights')."""
    edge_now = edge & (m.heights() == deck)
    K.railing(m, edge_now, mat="steel2", post="steel", every=4)
    free = m.heights() == deck
    if avoid is not None:
        free &= ~avoid
    K.greebles(m, K.erode(free, 1), deck, n, seed=seed)
    for (lx, ly) in lamps:
        lamp(m, lx, ly, "lamp_red")


def lamp(m, x, y, mat="lamp_amber", z=None, anchor="lights"):
    """One glowing voxel on top of the column at (x, y) (or at layer z)."""
    if z is None:
        i, j = K.idx(m, x, y)
        if not K.inside(m, i, j):
            return
        z = int(m.heights()[i, j])
    K.vox(m, x, y, z, mat)
    if anchor:
        m.anchor(anchor, x, y)


# ------------------------------------------------------------ blocks


def block(m, x0, y0, x1, y1, z1, wall="white", band="orange", band_z=None, z0=0, roof="white",
          seam="white2", rim="white2", seed=5, cell=8, corners=None):
    """Hull block: wall-coloured box with an accent band on its sides, a white2
    rim and seam-plated roof; optional accent corner panels."""
    m.box(x0, y0, z0, x1, y1, z1, wall)
    if band:
        bz = band_z if band_z is not None else max(z0 + 2, z1 - 6)
        m.box(x0, y0, bz, x1, y1, bz + 2, band, only_solid=True)
    top = K.rect_mask(m, x0, y0, x1, y1)
    inner = top & ~K.ring_of_rect(m, x0, y0, x1, y1, 2)
    K.seam_plating(m, inner & (m.heights() == z1), a=roof, b=roof, cell=cell, seam=seam, seed=seed,
                   hatch=0.0, offset=(x0, y0))
    m.paint_top(K.ring_of_rect(m, x0, y0, x1, y1) & (m.heights() == z1), rim)
    if corners:
        a, b = corners
        for (ox, oy) in ((x0, y0), (x1 - 4, y0), (x0, y1 - 4), (x1 - 4, y1 - 4)):
            m.paint_top(K.rect_mask(m, ox, oy, ox + 4, oy + 4) & (m.heights() == z1), a)
            m.paint_top(K.rect_mask(m, ox + 1, oy + 1, ox + 3, oy + 3) & (m.heights() == z1), b)
    return top


def sawtooth(m, x0, y0, x1, y1, z0, period=6, rise=4, mat="white", mat2="white2", glaze="window_dim",
             frame="gunmetal2", lit=4):
    """Saw-tooth factory roof: teeth step up along +x from z0 to z0+rise, the
    vertical north-light glazing at each peak is a column of window_dim panes
    with gunmetal mullions (every `lit`th pane glows bright). The roof ramps
    shade by height in the game shader; peaks cast stripes of shadow.
    Returns the glazing line centres."""
    X, Y = K.xy(m)
    area = K.rect_mask(m, x0, y0, x1, y1)
    t = (np.floor(X - x0) % period).astype(int)
    lines = []
    for (i, j) in zip(*np.nonzero(area)):
        k = t[i, j]
        h = z0 + int(round(k * rise / (period - 1)))
        m.g[i, j, :h] = M[mat]
        m.g[i, j, h:] = 0
        if k == period - 1:
            jj = int(math.floor(Y[i, j] - y0))
            if jj % 3 == 2:
                m.g[i, j, h - 1] = M[frame]
            else:
                m.g[i, j, h - 2:h] = 0
                m.g[i, j, h - 3] = M["window" if (jj // 3) % lit == 1 and jj % 3 == 1 else glaze]
        elif k == period - 2:
            m.g[i, j, h - 1] = M[mat2]
    for xx in range(int(x0) + period - 1, int(x1), period):
        lines.append((xx + 0.5, (y0 + y1) / 2.0))
    return lines


# ------------------------------------------------------------ lines and frames


def beam(m, p0, p1, z0, z1, mat, w=1.0):
    """Thick straight beam between two centred (x, y) points, layers z0..z1-1."""
    L = math.hypot(p1[0] - p0[0], p1[1] - p0[1])
    n = max(int(L * 2.5), 1)
    for s in range(n + 1):
        t = s / n
        x = p0[0] + (p1[0] - p0[0]) * t
        y = p0[1] + (p1[1] - p0[1]) * t
        r = w / 2.0
        for dx in np.arange(-r + 0.5, r, 1.0) if w > 1 else (0.0,):
            for dy in np.arange(-r + 0.5, r, 1.0) if w > 1 else (0.0,):
                for z in range(z0, z1):
                    K.vox(m, x + dx, y + dy, z, mat)


def lattice_line(m, p0, p1, z, mat="orange", brace="orange2", width=3, step=3, cap="hazard"):
    """Open jib lattice along any direction: two chords `width` apart at layer
    z with zig-zag bracing a layer below and hazard ties every 2*step."""
    L = math.hypot(p1[0] - p0[0], p1[1] - p0[1])
    ux, uy = (p1[0] - p0[0]) / L, (p1[1] - p0[1]) / L
    nx, ny = -uy, ux
    half = (width - 1) / 2.0
    n = int(L * 2)
    for s in range(n + 1):
        a = s * L / n
        cx, cy = p0[0] + ux * a, p0[1] + uy * a
        for side in (-half, half):
            K.vox(m, cx + nx * side, cy + ny * side, z, mat)
            K.vox(m, cx + nx * side, cy + ny * side, z - 1, brace)
        ph = (a % (2 * step)) / step
        off = (ph if ph < 1 else 2 - ph) * 2 * half - half
        K.vox(m, cx + nx * off, cy + ny * off, z - 1, brace)
        if cap and int(a) % (2 * step) == 0:
            for k in np.arange(-half, half + 0.01, 0.5):
                K.vox(m, cx + nx * k, cy + ny * k, z, cap)


def tower_crane(m, x, y, z0, ztop, jib_to, counter_len=7, mat="orange", mat2="orange2"):
    """Tower crane: lattice mast, slewing cab, lattice jib toward jib_to (x, y)
    at ztop, counter jib with ballast slabs. Returns the jib tip."""
    for (dx, dy) in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
        K.column(m, x + dx * 1.0, y + dy * 1.0, z0, ztop - 2, "steel2" if (dx + dy) else "steel")
    for z in range(z0, ztop - 2, 3):
        for (dx, dy) in ((0, -1), (0, 1), (-1, 0), (1, 0)):
            K.vox(m, x + dx, y + dy, z, mat2)
    m.box(x - 2, y - 2, ztop - 3, x + 2, y + 2, ztop - 1, mat)
    L = math.hypot(jib_to[0] - x, jib_to[1] - y)
    ux, uy = (jib_to[0] - x) / L, (jib_to[1] - y) / L
    lattice_line(m, (x, y), jib_to, ztop, mat=mat, brace=mat2, width=3, step=3)
    back = (x - ux * counter_len, y - uy * counter_len)
    beam(m, (x, y), back, ztop - 1, ztop + 1, "gunmetal", w=3)
    bx, by = x - ux * (counter_len - 2), y - uy * (counter_len - 2)
    m.box(bx - 2, by - 2, ztop - 2, bx + 2, by + 2, ztop + 2, "gunmetal2", only_empty=True)
    m.paint_top(K.rect_mask(m, bx - 2, by - 2, bx + 2, by + 2), "concrete" if "concrete" in M else "steel2")
    # cab beside the mast head
    cx, cy = x + nx_(ux, uy)[0] * 2.5, y + nx_(ux, uy)[1] * 2.5
    m.box(cx - 1.5, cy - 1.5, ztop - 3, cx + 1.5, cy + 1.5, ztop + 1, "white", only_empty=True)
    K.vox(m, cx, cy, ztop + 1, "glass")
    # hook trolley and tip lamp
    tx, ty = x + ux * L * 0.7, y + uy * L * 0.7
    K.vox(m, tx, ty, ztop + 1, "steel")
    K.vox(m, jib_to[0], jib_to[1], ztop + 1, "lamp_red")
    m.anchor("lights", jib_to[0], jib_to[1])
    return jib_to


def nx_(ux, uy):
    return (-uy, ux)


def gantry_rail(m, a0, a1, c, z, along="x", posts=8, w=2, z0=0, mat="steel", post="gunmetal"):
    """Elevated crane rail: a `w`-wide girder at top layer z-1 carried on
    posts every `posts` voxels, a steel running rail on top and hazard end
    stops."""
    for a in range(int(a0), int(a1)):
        for k in range(w):
            px, py = (a + 0.5, c + k + 0.5) if along == "x" else (c + k + 0.5, a + 0.5)
            K.column(m, px, py, z - 2, z, "gunmetal2")
            K.vox(m, px, py, z, mat if k == w // 2 else "steel2")
            if (a - int(a0)) % posts == 0 or a == int(a1) - 1:
                K.column(m, px, py, z0, z - 2, post)
    for a in (int(a0), int(a1) - 1):
        for k in range(w):
            px, py = (a + 0.5, c + k + 0.5) if along == "x" else (c + k + 0.5, a + 0.5)
            K.vox(m, px, py, z + 1, "hazard" if (a + k) % 2 else "hazard_k")


# ------------------------------------------------------------ cargo


CONTAINER_COLS = [("orange", "orange2"), ("blue", "blue2"), ("teal", "teal2"), ("rust", "rust2"),
                  ("white", "white2"), ("hazard", "hazard_k"), ("copper", "rust2"), ("steel", "steel2")]


def container(m, x0, y0, along, L, W, z0, h, col):
    """Shipping container on top of z0: ribbed roof (corrugation casts tiny
    shadows), darker door end and corner castings."""
    a, b = col
    x1, y1 = (x0 + L, y0 + W) if along == "x" else (x0 + W, y0 + L)
    m.box(x0, y0, z0, x1, y1, z0 + h, a)
    X, Y = K.xy(m)
    top = K.rect_mask(m, x0, y0, x1, y1)
    rib = np.floor(X if along == "x" else Y) % 2 == 0
    m.paint_top(top & rib, b)
    if along == "x":
        m.paint_top(K.rect_mask(m, x1 - 1, y0, x1, y1), b)
    else:
        m.paint_top(K.rect_mask(m, x0, y1 - 1, x1, y1), b)
    for (cx, cy) in ((x0 + 0.5, y0 + 0.5), (x1 - 0.5, y0 + 0.5), (x0 + 0.5, y1 - 0.5), (x1 - 0.5, y1 - 0.5)):
        K.top_paint(m, cx, cy, "gunmetal2")


def container_yard(m, x0, y0, x1, y1, z0, along="x", L=8, W=3, seed=1, hmax=3, gap=1, h=3, cols=None):
    """Grid of container stacks (1..hmax high, random colours) on z0."""
    rnd = random.Random(seed)
    cols = cols or CONTAINER_COLS
    if along == "x":
        nx, ny = int((x1 - x0 + gap) // (L + gap)), int((y1 - y0) // W)
        for i in range(nx):
            for j in range(ny):
                n = rnd.choice([0, 1, 1, 2, 2, 3][:hmax + 3])
                n = min(n, hmax)
                for k in range(n):
                    container(m, x0 + i * (L + gap), y0 + j * W, "x", L, W, z0 + k * h, h, rnd.choice(cols))
    else:
        nx, ny = int((x1 - x0) // W), int((y1 - y0 + gap) // (L + gap))
        for i in range(nx):
            for j in range(ny):
                n = min(rnd.choice([0, 1, 1, 2, 2, 3]), hmax)
                for k in range(n):
                    container(m, x0 + i * W, y0 + j * (L + gap), "y", L, W, z0 + k * h, h, rnd.choice(cols))


# ------------------------------------------------------------ pads


def octo_pad(m, cx, cy, R, ztop, deck, ring="white", centre=("orange", "white"), n_lamps=8,
             lamp_mats=("lamp_amber", "lamp_green"), trench=True):
    """Refinery-style landing pad: raised octagon, radial seams, chevron rim,
    landing ring, centre target, rim lamps (anchors 'lights')."""
    X, Y = K.xy(m)
    pts = [(cx + R * math.cos(math.pi / 8 + k * math.pi / 4), cy + R * math.sin(math.pi / 8 + k * math.pi / 4))
           for k in range(8)]
    if trench:
        big = [(cx + (R + 2.0) * math.cos(math.pi / 8 + k * math.pi / 4),
                cy + (R + 2.0) * math.sin(math.pi / 8 + k * math.pi / 4)) for k in range(8)]
        tmp = V.Model(m.sx, m.sy, 1)
        tmp.polygon(big, 0, 1, 1)
        tr = (tmp.g[:, :, 0] == 1) & (m.heights() <= deck + 1)
        m.g[tr] = 0
        m.g[tr, 0:2] = M["gunmetal2"]
    m.polygon(pts, 0, ztop, "gunmetal")
    d = np.hypot(X - cx, Y - cy)
    pa = np.arctan2(Y - cy, X - cx)
    pad = (m.heights() == ztop) & (d < R + 0.5)
    m.paint_top(pad, "deck")
    radial = pad & (d > R * 0.36) & (d < R - 2.4) & (np.abs(np.sin(8 * pa)) * d < 0.55)
    K.sink(m, radial, "gunmetal2")
    K.sink(m, pad & (np.abs(d - R * 0.66) < 0.5), "gunmetal2")
    rim = pad & (d > R - 2.2)
    s = np.floor((pa / math.tau) * 40 + (d - R) * 0.9) % 2 == 0
    m.paint_top(rim & s, "hazard")
    m.paint_top(rim & ~s, "hazard_k")
    m.paint_top(pad & (d > R * 0.32) & (d < R * 0.32 + 1.2), ring)
    m.paint_top(pad & (d < 2.2), centre[0])
    m.paint_top(pad & (d < 1.0), centre[1])
    if trench:
        for k in range(4):
            a = k * math.pi / 2 + math.pi / 4
            sx, sy = cx + (R + 1.0) * math.cos(a), cy + (R + 1.0) * math.sin(a)
            m.box(sx - 1, sy - 1, 0, sx + 1, sy + 1, deck + 1, "steel2", only_empty=True)
    for k in range(n_lamps):
        a = math.pi / 8 + k * math.tau / n_lamps
        lx, ly = cx + (R - 3.0) * math.cos(a), cy + (R - 3.0) * math.sin(a)
        K.vox(m, lx, ly, ztop, lamp_mats[1] if k % 4 == 0 else lamp_mats[0])
        m.anchor("lights", lx, ly)
    return pad


def stack_gallery(m, x, y, r, z_gal, ztop, band="orange"):
    """Smokestack with a railed gallery platform and hollow sooty mouth
    (refinery style). Records anchor 'smoke'."""
    X, Y = K.xy(m)
    gal = K.disc_mask(m, x, y, r + 1.6)
    m.cylinder((x, y, z_gal - 3), r + 1.6, 3, "z", "gunmetal")
    m.paint_top(gal, "deck")
    K.railing(m, gal & ~K.disc_mask(m, x, y, r + 0.8), mat="hazard", post="hazard_k", every=3)
    top = K.chimney(m, x, y, r, 0, ztop, band=band)
    seg = np.floor((np.arctan2(Y - y, X - x) + math.pi) / (math.tau / 12)) % 2 == 0
    rim = K.disc_mask(m, x, y, r - 1.4, r + 0.1)
    m.paint_top(rim & seg, band)
    m.paint_top(rim & ~seg, "white")
    m.carve(K._cyl_mask(m, x, y, r - 1.4, ztop - 5, m.sz))
    m.paint_top(K.disc_mask(m, x, y, r - 1.4), "dark")
    K.vox(m, x + r - 0.6, y + 0.5, ztop, "lamp_red")
    m.anchor("smoke", top[0], top[1])
    m.anchor("lights", x + r - 0.6, y + 0.5)
    return top


def gear_sprite(n=8, h=6, teeth=10, hub="orange", hub2="orange2", body="steel2", tooth="gunmetal",
                mark="hazard"):
    """Toothed gear seen from above (part sprite, pivot at its centre)."""
    m = V.Model(n, n, h)
    X, Y = K.xy(m)
    r = np.hypot(X, Y)
    a = np.arctan2(Y, X)
    R = n / 2.0
    bod = r < R - 1.1
    tth = (r < R) & (np.cos(teeth * a) > 0.0) & ~bod
    hh = np.zeros(r.shape, int)
    mat = np.zeros(r.shape, int)
    hh[tth], mat[tth] = h - 2, M[tooth]
    hh[bod], mat[bod] = h - 1, M[body]
    spoke = bod & (np.abs(np.sin(2 * a)) * r < 0.7) & (r > 1.2)
    hole = bod & ~spoke & (r > 1.4) & (r < R - 1.9)
    hh[hole], mat[hole] = h - 3, M["gunmetal2"]
    hc = r < 1.3
    hh[hc], mat[hc] = h, M[hub]
    for i in range(n):
        for j in range(n):
            if hh[i, j]:
                m.g[i, j, :hh[i, j]] = M["gunmetal2"]
                m.g[i, j, hh[i, j] - 1] = mat[i, j]
    m.paint_top(tth & (np.abs(a) < 0.5), mark)
    m.paint_top(r < 0.6, hub2)
    return m
