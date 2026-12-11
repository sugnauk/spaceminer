"""Kit for the second player warship line (warships2.py): heavy multi-barrel
turrets, spinal railgun, torpedo tube banks, layered armour belts, crane
arms, shipyard scaffolding pieces and the damage tools used by the wreck
set (rotated pasting, hollowing to ribs, jagged breaks, craters, scorch).

Coordinates and edge conventions as in kit_hulls: centred voxel coords,
x forward, y port, z up; box helpers take cell *edges*, z0..z1 = [z0, z1).
"""
import numpy as np

import voxlib as V
import kit_ships as K
import kit_hulls as H
import kit_hulls_t45 as C
import kit_war as W
import kit_fleet as F
from kit_hulls import blk, rect


# ------------------------------------------------------------- weapons


def heavy_turret(m, xc, yc, z0, w=11, l=12, h=4, barrels=3, barrel=16, r=1.1, spacing=2.6,
                 back=False, stripe=True):
    """Main-battery turret (multi-barrel), +x or -x (back=True) only:
    gunmetal barbette ring, white housing with a sloped mantlet face, a
    gunmetal rear block, orange side bands, sensor eyes and n thick steel
    barrels with collars and hot bores. Returns the tips [(x, y), ...]."""
    d = -1 if back else 1
    m.cylinder((xc, yc, z0), max(w, l) * 0.5 + 0.6, 1.0, "z", "gunmetal")
    m.cylinder((xc, yc, z0), max(w, l) * 0.5 - 0.6, 1.0, "z", "gunmetal2")
    hw, hl = w / 2.0, l / 2.0
    pts = [(-hl, -hw), (hl - 2.5, -hw), (hl, -hw + 2.5), (hl, hw - 2.5), (hl - 2.5, hw), (-hl, hw)]
    pts = [(xc + d * u, yc + v) for (u, v) in pts]
    hm = C.poly2d(m, pts)
    x, y = m.xy()
    u = (x - xc) * d
    v = y - yc
    C.layers(m, hm, z0 + 1, z0 + 2, "gunmetal2")
    C.layers(m, hm, z0 + 2, z0 + h, "white")
    C.layers(m, hm & (np.abs(v) < hw - 1) & (u < hl - 1.5), z0 + h, z0 + h + 1, "white")
    m.paint_top(H.ring(hm), "white2")
    # sloped mantlet: front rows stepped down
    K.cut_above(m, hm & (u > hl - 3.0), z0 + h)
    K.cut_above(m, hm & (u > hl - 1.5), z0 + h - 1)
    m.paint_top(hm & (u > hl - 3.0), "white2")
    m.paint_top(hm & (u > hl - 1.5), "gunmetal")
    # rear block and vents
    rear = hm & (u < -hl + 3)
    K.raise_top(m, rear & (np.abs(v) < hw - 1.5), "gunmetal")
    m.paint_top(rear & (np.abs(v) < hw - 1.5) & H.grid_mod(m, "y", 2), "gunmetal2")
    m.paint_top(hm & (np.abs(u + 0.5) < 0.5) & (np.abs(v) < hw - 1), "white2")
    if stripe:
        for s in (1, -1):
            band = hm & (v * s > hw - 2.2) & (u > -hl + 3) & (u < hl - 3)
            m.paint_top(band, "orange")
            m.paint_top(band & (np.abs(u) < 0.5), "orange2")
    K.paint(m, xc + d * (hl - 4), yc + hw - 2.5, "lamp_blue")
    K.paint(m, xc + d * (hl - 4), yc - hw + 2.5, "engine_dim")
    K.paint(m, xc - d * 1.5, yc + 1.5, "dark")
    K.paint(m, xc - d * 1.5, yc + 0.5, "dark")
    # rangefinder ears
    for s in (1, -1):
        blk(m, xc - 1, xc + 1, *sorted((yc + s * hw, yc + s * (hw + 1.5))), z0 + h - 1, z0 + h + 1, "gunmetal")
        K.v(m, xc, yc + s * (hw + 1), z0 + h + 1, "steel")
    tips = []
    zc = z0 + h - 1.5
    n = barrels
    for k in range(n):
        yo = yc + (k - (n - 1) / 2.0) * spacing
        xs = xc + d * (hl - 1)
        xe = xs + d * barrel
        a, b = (xs, xe) if d > 0 else (xe, xs)
        m.cylinder((a, yo, zc), r, float(b - a), "x", "steel")
        m.cylinder((xs if d > 0 else xs - 3, yo, zc), r + 0.7, 3.0, "x", "gunmetal")
        for q in np.arange(4, barrel - 3, 4):
            xq = xs + d * q
            m.cylinder((xq if d > 0 else xq - 1, yo, zc), r + 0.4, 1.0, "x", "gunmetal2")
        xt = xe - d * 2.5
        m.cylinder((xt if d > 0 else xt - 2.5, yo, zc), r + 0.6, 2.5, "x", "gunmetal")
        K.v(m, xe - d * 0.5, yo, int(zc), "furnace")
        K.v(m, xe - d * 0.5, yo, int(zc) + 1, "orange")
        K.v(m, xe - d * 1.5, yo, int(zc) + 1, "dark")
        tips.append((xe + d * 0.5, yo))
    return tips


def railgun(m, x0, x1, zt, gap=1.5, coil=5, coil_w=4.5, glow=True):
    """Spinal railgun along y = 0 from x0 to x1 resting on layer zt: twin
    steel rails with a glowing accelerator channel between them, gunmetal
    coil collars every `coil` voxels (white + orange every third), a capacitor
    block at the breech and a hot muzzle ring. Returns the tip x."""
    blk(m, x0, x1, -gap - 1.5, gap + 1.5, zt - 1, zt, "gunmetal2")
    for s in (1, -1):
        blk(m, x0, x1 + 1, *sorted((s * gap, s * (gap + 1.5))), zt, zt + 2, "steel")
        blk(m, x0, x1 + 1, *sorted((s * (gap + 0.5), s * (gap + 1.5))), zt + 2, zt + 3, "steel2")
    if glow:
        blk(m, x0 + 2, x1 - 1, -gap, gap, zt, zt + 1, "cyan_dim")
        x, y = m.xy()
        ch = rect(m, x0 + 2, x1 - 1, -gap, gap)
        m.paint_top(ch & (np.mod(np.floor(x), 3) == 0) & (np.abs(y) < 0.6), "cyan")
    k = 0
    for xc in np.arange(x0 + 3, x1 - 3, coil):
        white = k % 3 == 1
        blk(m, xc, xc + 2, -coil_w, coil_w, zt - 1, zt + 3, "white" if white else "gunmetal")
        blk(m, xc + 0.5, xc + 1.5, -coil_w + 0.5, coil_w - 0.5, zt + 3, zt + 4, "orange" if white else "gunmetal2")
        if white:
            K.v(m, xc + 0.5, coil_w - 0.5, zt + 2, "lamp_blue")
            K.v(m, xc + 0.5, -coil_w + 0.5, zt + 2, "lamp_blue")
        k += 1
    # muzzle crown
    blk(m, x1 - 1, x1 + 1, -gap - 2, gap + 2, zt - 1, zt + 3, "gunmetal")
    blk(m, x1, x1 + 1, -gap, gap, zt, zt + 2, "plasma")
    K.v(m, x1 + 0.5, 0, zt + 2, "cyan")
    return x1 + 1


def torpedo_bank(m, x0, x1, y, zc, r=1.6, cap="orange"):
    """Long armoured torpedo tube along x (mouth at x1): gunmetal tube with
    white sleeves and steel rings, a load hatch row on top and a dark mouth
    with an orange cap ring and ember warhead glow. Returns the mouth x."""
    m.cylinder((x0, y, zc), r + 0.4, float(x1 - x0), "x", "gunmetal")
    m.cylinder((x0 + 2, y, zc), r + 0.8, float(x1 - x0 - 5), "x", "white")
    for xs in np.arange(x0 + 4, x1 - 4, 6):
        m.cylinder((xs, y, zc), r + 0.9, 1.0, "x", "gunmetal2")
    m.cylinder((x1 - 2, y, zc), r + 1.0, 2.0, "x", cap)
    m.cylinder((x1 - 1, y, zc), r - 0.2, 1.0, "x", "dark")
    K.v(m, x1 - 0.5, y, int(zc), "ember")
    return x1


def hatch_row(m, x0, x1, y, step=3, mat="dark", rim="orange2"):
    """Row of 2x2 missile / torpedo load hatches on the top surface."""
    for xc in np.arange(x0, x1, step):
        r = rect(m, xc, xc + 2, y - 1, y + 1)
        m.paint_top(r, mat)
        K.paint(m, xc + 0.5, y + 0.5, rim)


# ----------------------------------------------------------- armour


def belt(m, x0, x1, s, y_in, y_out, z0, z1, segs=4, seed=0, orange_every=3, mats=None):
    """Layered side armour belt on side s: segmented bevelled plates with
    gunmetal joints, one orange plate every `orange_every`, panel detail
    and seams on the outer wall."""
    L = (x1 - x0) / float(segs)
    for k in range(segs):
        a = x0 + k * L
        b = a + L - 1
        if mats:
            mat = mats[(k + seed) % len(mats)]
        else:
            mat = "orange" if (k + seed) % orange_every == orange_every - 1 else "white"
        trim = {"orange": "orange2", "gunmetal": "gunmetal2"}.get(mat, "white2")
        H.armour(m, a, b, *sorted((y_in * s, y_out * s)), z0, z1, mat=mat, trim=trim, under="gunmetal")
        if mat == "gunmetal":
            W.top_ports(m, rect(m, a + 1, b - 1, *sorted(((y_in + 1) * s, (y_out - 1) * s))), seed=seed + k, density=0.35)
        blk(m, b, b + 1, *sorted(((y_in) * s, (y_out - 1) * s)), z0, z1 - 1, "gunmetal2")
    W.wall_detail(m, x0, x1, seed=seed, sides=(s,), density=0.16)


def step_bevel(m, mask, z_top, rows=2):
    """Bevel a masked block's rim down by `rows` layers in steps."""
    cur = mask.copy()
    for k in range(rows):
        e = H.ring(cur)
        K.cut_above(m, e, z_top - k - 1)
        m.paint_top(e, "white2")
        cur = cur & ~e


# ----------------------------------------------------------- support


def arm(m, pts, r=1.0, mats=("orange", "white"), joint="gunmetal", seglen=3.0, joint_r=0.8):
    """Articulated crane arm through 3D points: banded tube segments
    (alternating mats every `seglen`), gunmetal joint balls at the knots.
    Returns the last point."""
    pts = [np.asarray(p, float) for p in pts]
    for a, b in zip(pts[:-1], pts[1:]):
        L = float(np.linalg.norm(b - a))
        n = max(int(L / seglen), 1)
        for k in range(n):
            p = a + (b - a) * (k / n)
            q = a + (b - a) * ((k + 1) / n)
            F.seg(m, p, q, r, mats[k % 2])
    for p in pts[:-1]:
        F.seg(m, p, p + 0.01, r + joint_r, joint)
    return pts[-1]


def work_light(m, x, y, z, mat="lamp_amber", post=2):
    for k in range(post):
        K.v(m, x, y, z + k, "steel2")
    K.v(m, x, y, z + post, mat)


def truss(m, p0, p1, r=0.6, mat="orange", tie="orange2", step=3.0, w=1.5, up=(0, 0, 1)):
    """Two-chord lattice truss between p0 and p1 (offset +-w along `up`),
    zig-zag ties every `step`."""
    p0 = np.asarray(p0, float)
    p1 = np.asarray(p1, float)
    up = np.asarray(up, float) * w
    F.seg(m, p0 + up, p1 + up, r, mat)
    F.seg(m, p0 - up, p1 - up, r, mat)
    L = float(np.linalg.norm(p1 - p0))
    n = max(int(L / step), 1)
    for k in range(n):
        a = p0 + (p1 - p0) * (k / n)
        b = p0 + (p1 - p0) * ((k + 1) / n)
        F.seg(m, a + up, b - up, r * 0.8, tie)


# ------------------------------------------------------------- damage


def depth_map(g, maxd=4):
    """Per-voxel distance to the outside (6-neighbour erosion): 1 = shell."""
    cur = g != 0
    depth = np.zeros(g.shape, np.int16)
    for d in range(1, maxd + 1):
        p = np.pad(cur, 1, constant_values=False)
        inner = (cur & p[2:, 1:-1, 1:-1] & p[:-2, 1:-1, 1:-1] & p[1:-1, 2:, 1:-1]
                 & p[1:-1, :-2, 1:-1] & p[1:-1, 1:-1, 2:] & p[1:-1, 1:-1, :-2])
        depth[cur & ~inner] = d
        cur = inner
    depth[cur] = maxd + 1
    return depth


def ribs_open(m, region3d, step=4, shell=1, rib="steel2", rib_alt="gunmetal", stringer_z=(),
              floor=None, rib_depth=2, keep_shell=False):
    """Hollow the solid inside region3d down to rib frames: keep voxels at
    x slices (every `step`) within rib_depth of the outside, longitudinal
    stringers at the given layers, and (optionally) the shell and a floor
    layer. Rib voxels are repainted."""
    g = m.g
    dep = depth_map(g, rib_depth + 1)
    xs = np.arange(m.sx)[:, None, None]
    zs = np.arange(m.sz)[None, None, :]
    rib_cells = (np.mod(xs, step) == 0) & (dep >= 1) & (dep <= rib_depth)
    str_cells = np.zeros_like(rib_cells)
    for z in stringer_z:
        str_cells |= (zs == z) & (dep >= 1) & (dep <= rib_depth)
    keep = rib_cells | str_cells
    if keep_shell:
        keep |= dep == 1
    if floor is not None:
        keep |= (zs == floor) & (g != 0)
    solid = g != 0
    carve = region3d & solid & ~keep
    m.g[carve] = 0
    rr = region3d & rib_cells & solid
    m.g[rr] = V.M[rib]
    m.g[region3d & str_cells & solid & ~rib_cells] = V.M[rib_alt]
    if floor is not None:
        m.g[region3d & (zs == floor) & solid & ~rib_cells & ~str_cells] = V.M["deck2"]
    return m


def noise2(shape, scale, seed):
    """Smooth 2D value noise in 0..1 (bilinear upsampled random grid)."""
    rng = np.random.default_rng(seed)
    gx = int(np.ceil(shape[0] / scale)) + 2
    gy = int(np.ceil(shape[1] / scale)) + 2
    g = rng.random((gx, gy))
    xi = np.arange(shape[0]) / scale
    yi = np.arange(shape[1]) / scale
    x0 = np.floor(xi).astype(int)
    y0 = np.floor(yi).astype(int)
    fx = (xi - x0)[:, None]
    fy = (yi - y0)[None, :]
    a = g[x0][:, y0]
    b = g[x0 + 1][:, y0]
    c = g[x0][:, y0 + 1]
    d = g[x0 + 1][:, y0 + 1]
    return a * (1 - fx) * (1 - fy) + b * fx * (1 - fy) + c * (1 - fx) * fy + d * fx * fy


def scorch(m, mask2d, seed=0, scale=4.0, amount=0.45, mats=("dark", "gunmetal2", "steel2")):
    """Paint scorch patches (smooth noise thresholds) over the top of a mask:
    darkest in the middle of each patch."""
    n = noise2((m.sx, m.sy), scale, seed)
    t = 1.0 - amount
    m.paint_top(mask2d & (n > t), mats[2])
    m.paint_top(mask2d & (n > t + amount * 0.35), mats[1])
    m.paint_top(mask2d & (n > t + amount * 0.7), mats[0])


def scorch_walls(m, x0, x1, seed=0, amount=0.4, only=None):
    """Scorch the side walls with the same noise idea (per x, z)."""
    rng = np.random.default_rng(seed)
    n = noise2((m.sx + 2, m.sz + 2), 3.0, seed + 99)
    only = only or tuple(nm for nm, *_r in V.MATERIALS[1:12]) + ("radiator", "deck", "deck2", "rock_metal", "pipe")

    def fn(x, z):
        i = int(np.floor(x + m.cx))
        v = n[i, z]
        if v > 1 - amount * 0.35:
            return "dark"
        if v > 1 - amount * 0.7:
            return "gunmetal2"
        if v > 1 - amount:
            return "steel2" if rng.random() < 0.5 else None
        return None
    H.walls(m, x0, x1, fn, only=only)


def crater(m, x, y, r, depth=3, ember=True, rim="dark"):
    """Blast crater punched down from the top at (x, y): carved bowl, a
    dark scorched rim and floor, an ember glow at the bottom."""
    h = m.heights()
    i, j = K.ij(m, x, y)
    zt = int(h[i, j])
    if zt == 0:
        return
    xg, yg, zg = m._grid()
    d = ((xg - x) / r) ** 2 + ((yg - y) / r) ** 2 + ((zg - zt - r * 0.3) / (depth + r * 0.3)) ** 2
    m.g[d <= 1.0] = 0
    xx, yy = m.xy()
    rr = np.hypot(xx - x, yy - y)
    m.paint_top(rr < r + 0.8, rim)
    m.paint_top((rr < r + 1.5) & (rr > r + 0.4), "gunmetal2")
    if ember:
        K.paint(m, x, y, "ember")
        K.paint(m, x + 1, y, "furnace" if r > 2.5 else "ember")


def jagged_cut(m, xb, keep_lt=True, amp=3.0, seed=0, slope=0.0, width=4.0):
    """Break the model along a jagged plane near x = xb (+ slope * y):
    keep the side below (keep_lt) or above. Returns the 3D mask of the
    voxels within 3 of the break on the kept side."""
    rng = np.random.default_rng(seed)
    xg, yg, zg = m._grid()
    jj = rng.integers(-1, 2, size=(m.sy, m.sz)).astype(float) * 0.9
    edge = xb + slope * yg + amp * (np.sin(yg * 0.7 + seed) * 0.6 + np.sin(zg * 1.1 + seed * 1.7) * 0.4) + jj[None, :, :]
    cut = (xg > edge) if keep_lt else (xg < edge)
    m.g[cut] = 0
    near = (np.abs(xg - edge) < width) & ~cut
    return near


def paste(dst, src, xc, yc, ang=0.0, dz=0, roll=0.0, pitch=0.0):
    """Paste a source model into dst rotated by `ang` about z (yaw), with a
    roll / pitch shear (layers per voxel of y / x), its centre at (xc, yc).
    Nearest-neighbour sampling; only non-empty source voxels are written."""
    x, y, z = dst._grid()
    ca, sa = np.cos(ang), np.sin(ang)
    u = (x - xc) * ca + (y - yc) * sa
    v = -(x - xc) * sa + (y - yc) * ca
    zs = z - dz - roll * v - pitch * u
    iu = np.floor(u + src.cx).astype(int)
    iv = np.floor(v + src.cy).astype(int)
    iz = np.floor(zs).astype(int)
    iu, iv, iz = np.broadcast_arrays(iu, iv, iz)
    ok = (iu >= 0) & (iu < src.sx) & (iv >= 0) & (iv < src.sy) & (iz >= 0) & (iz < src.sz)
    val = np.zeros(dst.g.shape, np.uint8)
    val[ok] = src.g[iu[ok], iv[ok], iz[ok]]
    dst.g[val != 0] = val[val != 0]

    def tf(px, py):
        return xc + px * ca - py * sa, yc + px * sa + py * ca
    return tf


def settle(m):
    """Drop the whole grid so its lowest voxel sits on layer 0."""
    occ = (m.g != 0).any(axis=(0, 1))
    if occ.any():
        z0 = int(np.argmax(occ))
        if z0:
            m.g[:, :, :-z0] = m.g[:, :, z0:]
            m.g[:, :, -z0:] = 0
    return m
