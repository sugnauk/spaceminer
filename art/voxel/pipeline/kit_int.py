"""Interior kit: helpers for the walkable station interiors (interior.py).
Same centred voxel coordinates as kit_station (integer values are voxel
EDGES, box z1 = resulting column height).

Interiors are read by the game's fixed 40-degree camera, which looks "north":
it sees top faces plus the SOUTH faces (-y voxel side = the bottom of the
data map). So the room-facing side of a back wall is its -y face, and
anything detailed on a model's side should sit on -y (or wrap round).
"""
import math

import numpy as np

import kit_lm as KL
import kit_station as K
import voxlib as V

M = V.M
Lights = KL.Lights


def mat_id(mat):
    return M[mat] if isinstance(mat, str) else mat


def layer_box(m, x0, x1, y0, y1, z, mat):
    """One layer z of a box (centred edges)."""
    m.box(x0, y0, z, x1, y1, z + 1, mat)


def limb(m, y0, y1, z0, z1, xb, xt, w, mat):
    """Slanted limb: layers z0..z1-1, centre x moving from xb (bottom) to xt
    (top), `w` voxels wide along x, spanning y0..y1."""
    n = max(z1 - z0 - 1, 1)
    for z in range(z0, z1):
        t = (z - z0) / n
        c = xb + (xt - xb) * t
        x0 = int(round(c - w / 2.0))
        layer_box(m, x0, x0 + w, y0, y1, z, mat)


def round_box(m, x0, y0, z0, x1, y1, z1, mat, r=1):
    """Box with its four vertical edges and top edges bevelled by one voxel."""
    m.box(x0, y0, z0, x1, y1, z1, mat)
    X, Y = K.xy(m)
    for (cx, cy) in ((x0 + 0.5, y0 + 0.5), (x1 - 0.5, y0 + 0.5), (x0 + 0.5, y1 - 0.5), (x1 - 0.5, y1 - 0.5)):
        i, j = K.idx(m, cx, cy)
        if K.inside(m, i, j):
            m.g[i, j, int(z0):int(z1)] = 0
    if r > 0:
        edge = K.ring_of_rect(m, x0, y0, x1, y1)
        m.g[edge, int(z1) - 1] = 0
    return m


def stripes(m, mask2d, a="orange", b="hazard_k", period=4, z=None):
    """Diagonal two-tone stripes on the top voxels (or layer z) of mask2d."""
    X, Y = K.xy(m)
    s = (np.floor(X) + np.floor(Y)) % period < period / 2
    if z is None:
        m.paint_top(mask2d & s, a)
        m.paint_top(mask2d & ~s, b)
    else:
        m.g[mask2d & s & (m.g[:, :, z] != 0), z] = mat_id(a)
        m.g[mask2d & ~s & (m.g[:, :, z] != 0), z] = mat_id(b)


def face_paint(m, x0, x1, z0, z1, mat, y_face=None, depth=1, only_solid=True):
    """Paint the -y face of a model (the side the camera sees) over x0..x1,
    layers z0..z1-1, `depth` voxels deep from the front-most solid voxel of
    each column (per layer)."""
    mm = mat_id(mat)
    X, _Y = K.xy(m)
    cols = (X[:, 0] >= x0) & (X[:, 0] <= x1)
    for z in range(int(z0), int(z1)):
        for i in np.nonzero(cols)[0]:
            js = np.nonzero(m.g[i, :, z])[0]
            if len(js) == 0:
                continue
            j0 = js[0]
            for d in range(depth):
                if j0 + d < m.sy and (m.g[i, j0 + d, z] or not only_solid):
                    m.g[i, j0 + d, z] = mm


def face_cells(m, x0, x1, z0, z1, mat, j=0):
    """Set the cells of row j (0 = the -y face) over x0..x1, layers z0..z1-1."""
    mm = mat_id(mat)
    X, _Y = K.xy(m)
    cols = (X[:, 0] >= x0) & (X[:, 0] <= x1)
    m.g[cols, j, int(z0):int(z1)] = mm


def shell_paint(m, z0, z1, mat, sides="xy"):
    """Paint the outer shell (cells with an empty 4-neighbour) of layers
    z0..z1-1 (accent bands that wrap round a body)."""
    mm = mat_id(mat)
    for z in range(int(z0), int(z1)):
        s = m.g[:, :, z] != 0
        inner = K.erode(s, 1)
        m.g[s & ~inner, z] = mm


def disc_layer(m, cx, cy, r0, r1, z, mat):
    sel = K.disc_mask(m, cx, cy, r0, r1) if r0 > 0 else K.disc_mask(m, cx, cy, r1)
    m.g[sel, int(z)] = mat_id(mat)


def ring_xz(m, cx, cz, r0, r1, y0, y1, mat):
    """Upright ring (annulus) in the x-z plane between y0..y1 (faces -y)."""
    x, y, z = m._grid()
    d = np.hypot(x - cx, z - cz)
    mask = (d >= r0) & (d < r1) & (y >= y0) & (y <= y1)
    return m.fill(mask, mat)


def disc_xz(m, cx, cz, r, y0, y1, mat):
    x, y, z = m._grid()
    mask = (np.hypot(x - cx, z - cz) < r) & (y >= y0) & (y <= y1)
    return m.fill(mask, mat)


def octagon(cx, cy, r):
    return [(cx + r * math.cos(math.pi / 8 + k * math.tau / 8), cy + r * math.sin(math.pi / 8 + k * math.tau / 8))
            for k in range(8)]


# ---------------------------------------------------------- expo hall kit


def disc_slab(m, cx, cy, r, z0, z1, mat, r0=0.0):
    """Solid round slab (or annulus r0..r) of columns, layers z0..z1-1."""
    sel = K.disc_mask(m, cx, cy, r0, r) if r0 > 0 else K.disc_mask(m, cx, cy, r)
    m.g[sel, int(z0):int(z1)] = mat_id(mat)
    return sel


def radial_seams(m, cx, cy, r0, r1, n, z, mat, phase=0.0, width=0.55):
    """Thin radial seam lines (n spokes) between radii r0..r1 on layer z
    (only where solid)."""
    X, Y = K.xy(m)
    dx, dy = X - cx, Y - cy
    d = np.hypot(dx, dy)
    sel = np.zeros(d.shape, bool)
    for k in range(n):
        a = phase + k * math.tau / n
        ux, uy = math.cos(a), math.sin(a)
        along = dx * ux + dy * uy
        perp = np.abs(-dx * uy + dy * ux)
        sel |= (along > 0) & (perp < width) & (d >= r0) & (d < r1)
    sel &= m.g[:, :, int(z)] != 0
    m.g[sel, int(z)] = mat_id(mat)
    return sel


def ellipse_mask(m, a, b, cx=0.0, cy=0.0):
    """Columns inside the ellipse with semi-axes a (x) and b (y)."""
    X, Y = K.xy(m)
    return ((X - cx) / a) ** 2 + ((Y - cy) / b) ** 2 <= 1.0


def pixel_face(m, x0, z_top, rows, cmap, j=0):
    """Pixel art on row j (0 = the -y face): rows are strings top -> bottom
    starting at layer z_top, columns from centred x0; cmap maps a character
    to a material ('.' / ' ' = leave)."""
    for r, row in enumerate(rows):
        z = z_top - r
        for c, ch in enumerate(row):
            if ch in cmap:
                i, _j = K.idx(m, x0 + c + 0.5, 0)
                if K.inside(m, i, j, z):
                    m.g[i, j, z] = mat_id(cmap[ch])
