"""Voxel asteroid kit: signed-distance style shape building and geological
material painting on a fixed S x S x Z voxel volume (numpy only).

Coordinates: x, y centred on the grid (voxel centres at -S/2+0.5 ..), z is the
raw height (voxel centres at 0.5 .. Z-0.5). Shapes are fields d (negative
inside); `solid = d < 0`. Features are kept chunky (>= 2-3 voxels) so the
volume survives nearest-neighbour downsampling to a quarter of its size.
"""
import math

import numpy as np

import voxlib as V

RES = 2         # sampling density: shapes are designed in RES=1 units (48 x 48 x 32)
S = 48 * RES    # canonical diameter (x, y) in voxels
Z = 32 * RES    # canonical depth
ZC = 15.0       # body centre height (design units)

ROCKS = ("rock1", "rock2", "rock3", "rock4")


# ------------------------------------------------------------------ coords

def coords():
    x = (np.arange(S, dtype=np.float32)[:, None, None] + 0.5 - S / 2.0) / RES
    y = (np.arange(S, dtype=np.float32)[None, :, None] + 0.5 - S / 2.0) / RES
    z = (np.arange(Z, dtype=np.float32)[None, None, :] + 0.5) / RES
    X, Y, Zz = np.broadcast_arrays(x, y, z)
    return np.stack([X, Y, Zz - ZC], axis=0).astype(np.float32)   # (3, S, S, Z), z centred


def unit(v):
    v = np.asarray(v, np.float64)
    return v / (np.linalg.norm(v) + 1e-9)


def rot_matrix(yaw=0.0, pitch=0.0, roll=0.0):
    cy, sy = math.cos(yaw), math.sin(yaw)
    cp, sp = math.cos(pitch), math.sin(pitch)
    cr, sr = math.cos(roll), math.sin(roll)
    Rz = np.array([[cy, -sy, 0], [sy, cy, 0], [0, 0, 1]])
    Ry = np.array([[cp, 0, sp], [0, 1, 0], [-sp, 0, cp]])
    Rx = np.array([[1, 0, 0], [0, cr, -sr], [0, sr, cr]])
    return Rz @ Ry @ Rx


def local(P, c=(0, 0, 0), R=None):
    """Coordinates of P relative to centre c, in a frame rotated by R."""
    Q = P - np.asarray(c, np.float32)[:, None, None, None]
    if R is not None:
        Q = np.einsum("ji,jxyz->ixyz", np.asarray(R, np.float32), Q)
    return Q


def dot(P, n):
    n = np.asarray(n, np.float32)
    return P[0] * n[0] + P[1] * n[1] + P[2] * n[2]


# ------------------------------------------------------------------- noise

def vnoise(P, freq, seed):
    """Smooth value noise in -1..1 sampled at points P (3, ...)."""
    rng = np.random.default_rng(seed)
    q = P * freq + 64.0
    i0 = np.floor(q).astype(np.int32)
    f = q - i0
    f = f * f * (3 - 2 * f)
    n = 256
    perm = rng.permutation(n)
    vals = rng.uniform(-1, 1, n).astype(np.float32)

    def h(ix, iy, iz):
        return vals[perm[(perm[(perm[ix % n] + iy) % n] + iz) % n]]

    out = 0
    for dx in (0, 1):
        wx = f[0] if dx else 1 - f[0]
        for dy in (0, 1):
            wy = f[1] if dy else 1 - f[1]
            for dz in (0, 1):
                wz = f[2] if dz else 1 - f[2]
                out = out + wx * wy * wz * h(i0[0] + dx, i0[1] + dy, i0[2] + dz)
    return out


def fbm(P, freq, seed, octaves=3, gain=0.5):
    tot, amp, norm = 0, 1.0, 0
    for o in range(octaves):
        tot = tot + amp * vnoise(P, freq * (2 ** o), seed + 101 * o)
        norm += amp
        amp *= gain
    return tot / norm


# ------------------------------------------------------------------ shapes

def ellipsoid(P, c, r, R=None):
    Q = local(P, c, R)
    k = np.sqrt((Q[0] / r[0]) ** 2 + (Q[1] / r[1]) ** 2 + (Q[2] / r[2]) ** 2)
    return (k - 1.0) * min(r)


def sphere(P, c, r):
    Q = local(P, c)
    return np.sqrt(Q[0] ** 2 + Q[1] ** 2 + Q[2] ** 2) - r


def polyhedron(P, c, normals, dists, R=None):
    """Convex polyhedron: intersection of half-spaces dot(q, n_i) <= d_i."""
    Q = local(P, c, R)
    d = None
    for n, r in zip(normals, dists):
        v = dot(Q, unit(n)) - r
        d = v if d is None else np.maximum(d, v)
    return d


def random_normals(rng, n, zbias=0.0):
    """Roughly even directions (golden spiral) jittered: chunky facets."""
    out = []
    ga = math.pi * (3 - math.sqrt(5))
    off = rng.uniform(0, math.tau)
    for i in range(n):
        zz = 1 - 2 * (i + 0.5) / n
        rr = math.sqrt(max(0.0, 1 - zz * zz))
        a = off + i * ga
        v = np.array([math.cos(a) * rr, math.sin(a) * rr, zz]) + rng.normal(0, 0.18, 3)
        v[2] += zbias
        out.append(unit(v))
    return out


def cut(d, P, p0, n):
    """Fracture plane: remove everything on the +n side of the plane through p0."""
    return np.maximum(d, dot(local(P, p0), unit(n)))


def subtract(d, d2):
    return np.maximum(d, -d2)


def union(d, d2):
    return np.minimum(d, d2)


def crater(d, P, c, n, R, lip=1.8):
    """Bowl crater with a raised lip, centred where the axis n leaves c."""
    n = unit(n)
    cc = np.asarray(c, np.float32) + n * R * 0.55
    rim = np.maximum(sphere(P, cc, R * 1.3), d - lip)
    return subtract(union(d, rim), sphere(P, cc, R))


def surface_point(solid, P, direction, origin=(0, 0, 0)):
    """March from far outside toward origin along -direction; return the first
    solid voxel centre (centred coords) and the direction."""
    direction = unit(direction)
    o = np.asarray(origin, np.float64)
    for t in np.arange(40, -5, -0.5):
        p = o + direction * t
        i, j, k = int(math.floor(p[0] * RES + S / 2)), int(math.floor(p[1] * RES + S / 2)), int(math.floor((p[2] + ZC) * RES))
        if 0 <= i < S and 0 <= j < S and 0 <= k < Z and solid[i, j, k]:
            return p
    return o


def normal_at(d, p):
    """Gradient of the field d at centred point p (outward normal)."""
    i, j, k = int(p[0] * RES + S / 2), int(p[1] * RES + S / 2), int((p[2] + ZC) * RES)
    o = 2 * RES
    i, j, k = np.clip(i, o, S - o - 1), np.clip(j, o, S - o - 1), np.clip(k, o, Z - o - 1)
    g = np.array([d[i + o, j, k] - d[i - o, j, k], d[i, j + o, k] - d[i, j - o, k], d[i, j, k + o] - d[i, j, k - o]])
    return unit(g)


# ---------------------------------------------------------------- cleanup

def neighbours6(m):
    p = np.pad(m, 1).astype(np.int8)
    return (p[2:, 1:-1, 1:-1] + p[:-2, 1:-1, 1:-1] + p[1:-1, 2:, 1:-1] + p[1:-1, :-2, 1:-1]
            + p[1:-1, 1:-1, 2:] + p[1:-1, 1:-1, :-2])


def clean(solid, passes=2):
    """Drop dangling voxels and fill pinholes so nothing turns to dust."""
    for _ in range(passes):
        n = neighbours6(solid)
        solid = (solid & (n >= 2)) | (~solid & (n >= 5))
    return largest_component(solid)


def largest_component(solid):
    """Keep only the biggest 6-connected piece (flood fill, numpy)."""
    lab = np.zeros(solid.shape, np.int32)
    best, best_n, cur = 0, 0, 0
    idx = np.argwhere(solid)
    seen = np.zeros(solid.shape, bool)
    for s in idx:
        s = tuple(s)
        if seen[s]:
            continue
        cur += 1
        front = np.zeros(solid.shape, bool)
        front[s] = True
        comp = front.copy()
        while front.any():
            g = np.zeros_like(front)
            g[1:] |= front[:-1]
            g[:-1] |= front[1:]
            g[:, 1:] |= front[:, :-1]
            g[:, :-1] |= front[:, 1:]
            g[:, :, 1:] |= front[:, :, :-1]
            g[:, :, :-1] |= front[:, :, 1:]
            front = g & solid & ~comp
            comp |= front
        seen |= comp
        lab[comp] = cur
        if comp.sum() > best_n:
            best, best_n = cur, comp.sum()
        if best_n > solid.sum() / 2:
            break
    return lab == best


def dilate(m, r=1):
    for _ in range(r):
        m = m | (neighbours6(m) > 0)
    return m


def erode(m, r=1):
    for _ in range(r):
        m = m & (neighbours6(m) == 6)
    return m


# --------------------------------------------------------------- painting

def strata(P, solid, rng, tones=ROCKS, normal=None, thick=4.0, warp=2.0, seed=0):
    """Layered rock tones: tilted, gently warped bands of `thick` voxels."""
    if normal is None:
        normal = unit([rng.normal(0, 1), rng.normal(0, 1), rng.uniform(0.6, 1.6)])
    t = dot(P, normal) + warp * fbm(P, 0.09, seed, 2)
    band = np.floor(t / thick).astype(np.int32)
    lo, hi = band.min(), band.max()
    seq, prev = {}, None
    ids = [V.M[m] if isinstance(m, str) else m for m in tones]
    for b in range(lo, hi + 1):
        choice = [i for i in ids if i != prev] or ids
        prev = choice[rng.integers(len(choice))]
        seq[b] = prev
    lut = np.array([seq[b] for b in range(lo, hi + 1)], np.uint8)
    vol = np.zeros(solid.shape, np.uint8)
    vol[solid] = lut[band[solid] - lo]
    return vol


def vein_sheets(P, solid, rng, n=3, width=1.1, presence=0.0, seed=0, branch=True):
    """Mineral seams: warped planar sheets ~2-3 voxels thick that fade in and
    out (presence noise) and fork (secondary sheets confined to one side)."""
    mask = np.zeros(solid.shape, bool)
    for i in range(n):
        nrm = unit(rng.normal(0, 1, 3) * [1, 1, 0.7])
        p0 = rng.normal(0, 4, 3)
        Q = local(P, p0)
        w = fbm(P, 0.07, seed + 17 * i, 2) * 4.0
        dist = np.abs(dot(Q, nrm) + w)
        gate = fbm(P, 0.06, seed + 31 * i + 5, 2) > presence
        sheet = (dist < width) & gate
        mask |= sheet
        if branch:
            nb = unit(nrm + rng.normal(0, 0.9, 3))
            side = unit(rng.normal(0, 1, 3))
            pb = p0 + side * rng.uniform(2, 6)
            distb = np.abs(dot(local(P, pb), nb) + w * 0.5)
            mask |= (distb < width * 0.85) & (dot(local(P, pb), side) > 0) & gate & \
                    (fbm(P, 0.08, seed + 7 * i, 2) > 0.05)
    return mask & solid


def blob_mask(P, c, r, seed, rough=0.35):
    return (sphere(P, c, r) + rough * r * fbm(P, 0.25, seed, 2)) < 0


def hexprism(P, base, axis, r, L, root=3.0, tip=0.38):
    """Hex crystal: prism of radius r along axis, pointed over the last `tip`
    fraction of its length L; `root` voxels sink into the rock."""
    axis = unit(axis)
    a0 = unit(np.cross(axis, [0.3, 0.7, 0.2]))
    b0 = np.cross(axis, a0)
    Q = local(P, base)
    a = dot(Q, axis)
    u, v = dot(Q, a0), dot(Q, b0)
    s3 = math.sqrt(3) / 2
    hexd = np.maximum(np.abs(u), np.maximum(np.abs(0.5 * u + s3 * v), np.abs(0.5 * u - s3 * v)))
    t0 = L * (1 - tip)
    rr = np.where(a < t0, r, r * np.clip(1 - (a - t0) / (L * tip), 0, 1))
    return (a >= -root) & (a <= L) & (hexd <= rr + 0.15)


def crystal_cluster(P, base, normal, rng, n=(4, 6), r=(1.1, 1.9), L=(6, 11), spread=0.55, up=0.45):
    """Fan of hex prisms rooted at `base`, leaning out along normal + up: one
    long central spire and shorter, thinner satellites splayed around it so
    each tip reads separately from above."""
    axis0 = unit(unit(normal) + np.array([0, 0, up]))
    m = np.zeros(P.shape[1:], bool)
    k = rng.integers(n[0], n[1] + 1)
    a0 = unit(np.cross(axis0, [0.3, 0.7, 0.2]))
    b0 = np.cross(axis0, a0)
    phase = rng.uniform(0, math.tau)
    for i in range(k):
        if i == 0:
            ax, rad, ln, off = axis0, r[1], L[1], np.zeros(3)
        else:
            ang = phase + i * math.tau / (k - 1) + rng.uniform(-0.4, 0.4)
            side = a0 * math.cos(ang) + b0 * math.sin(ang)
            ax = unit(axis0 + side * spread * rng.uniform(0.7, 1.3))
            rad = rng.uniform(r[0], r[1] * 0.8)
            ln = rng.uniform(L[0], L[1] * 0.75)
            off = side * rng.uniform(1.5, 2.5)
        m |= hexprism(P, np.asarray(base) + off - axis0 * 1.0, ax, rad, ln, tip=0.42)
    return m


def surface_sites(solid, d, rng, n, minsep=9.0, zmin=0.25, exclude=()):
    """Points on the visible upper surface with their normals."""
    sites = []
    tries = 0
    while len(sites) < n and tries < 400:
        tries += 1
        a = rng.uniform(0, math.tau)
        el = rng.uniform(0.25, 1.1)
        dirn = np.array([math.cos(a) * math.cos(el), math.sin(a) * math.cos(el), math.sin(el)])
        p = surface_point(solid, None, dirn)
        nrm = normal_at(d, p)
        if nrm[2] < zmin:
            continue
        if any(np.linalg.norm(p - q) < minsep for q, _ in sites) or any(np.linalg.norm(p - q) < minsep for q in exclude):
            continue
        if abs(p[0]) > S / RES / 2 - 6 or abs(p[1]) > S / RES / 2 - 6:
            continue
        sites.append((p, nrm))
    return sites


# --------------------------------------------------------------- export

def volume_png(vol, path):
    """Volume layout of the runtime contract: Z slices side by side; slice z at
    columns [z*S, (z+1)*S); row = S-1-y; R = material, A = 255 if solid."""
    from PIL import Image
    sx, sy, sz = vol.shape
    img = np.zeros((sy, sx * sz, 4), np.uint8)
    for z in range(sz):
        sl = vol[:, :, z].T[::-1]            # (y, x), row 0 = max y
        img[:, z * sx:(z + 1) * sx, 0] = sl
        img[:, z * sx:(z + 1) * sx, 3] = np.where(sl > 0, 255, 0)
    Image.fromarray(img, "RGBA").save(path)


def read_volume_png(path, s=S, z=Z):
    from PIL import Image
    img = np.array(Image.open(path).convert("RGBA"))
    vol = np.zeros((s, s, z), np.uint8)
    for k in range(z):
        sl = img[:, k * s:(k + 1) * s]
        vol[:, :, k] = np.where(sl[:, :, 3] > 0, sl[:, :, 0], 0)[::-1].T
    return vol


def downsample(vol, n):
    """Nearest-neighbour resample of the canonical volume to n x n (x, y),
    z scaled by the same factor."""
    sx, sy, sz = vol.shape
    f = sx / n
    nz = max(1, int(round(sz / f)))
    ix = np.minimum((np.arange(n) * f + f / 2).astype(int), sx - 1)
    iz = np.minimum((np.arange(nz) * f + f / 2).astype(int), sz - 1)
    return vol[ix][:, ix][:, :, iz]


def top_colours(vol, tint=(225, 150, 60), tint2=(90, 200, 230)):
    """Flat-shaded top-down colour image (rows = -y) for quick previews."""
    occ = vol != 0
    sx, sy, sz = vol.shape
    h = np.where(occ.any(2), sz - np.argmax(occ[:, :, ::-1], axis=2), 0)
    mat = np.zeros((sx, sy), np.uint8)
    ii, jj = np.nonzero(h)
    mat[ii, jj] = vol[ii, jj, h[ii, jj] - 1]
    pal = np.zeros((256, 3), np.float32)
    for i, (_n, col, *_r) in enumerate(V.MATERIALS):
        pal[i] = V.hex_rgb(col)
    pal[V.TINT_VEIN] = tint
    pal[V.TINT_CRYSTAL] = [min(255, c * 1.25) for c in tint2]
    pal[V.TINT_VEIN2] = (170, 90, 210)
    pal[V.TINT_CORE] = (255, 200, 90)
    col = pal[mat] * (0.55 + 0.45 * (h / sz))[:, :, None]
    # simple sun-side relief
    gx = np.zeros_like(h, dtype=np.float32)
    gx[1:] = h[1:].astype(np.float32) - h[:-1]
    gy = np.zeros_like(gx)
    gy[:, :-1] = h[:, :-1].astype(np.float32) - h[:, 1:]
    col *= np.clip(1 + 0.08 * (-gx - gy), 0.6, 1.3)[:, :, None]
    col[h == 0] = (8, 10, 18)
    return np.clip(col, 0, 255).astype(np.uint8).transpose(1, 0, 2)[::-1]
