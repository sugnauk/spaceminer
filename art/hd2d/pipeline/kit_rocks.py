"""Asteroid kit: procedural rock geometry, rock / crystal / ore materials,
fracture-crack masks and the lit QC sheet. Used by asteroids.py.

Geometry is built in a unit space (rock radius ~1) under a root empty that is
scaled to pixels at render time, so every LOD is a real re-render of the same
model (crisp outlines, no resampling) and object-space textures stay put.
"""
import math

import bpy  # noqa: I001
import bmesh
import numpy as np
from mathutils import Vector, noise

import common

# --------------------------------------------------------------- render hooks
#
# common._build() fixes the AO distance at 6 world units. Rocks are rendered at
# three scales, so the AO radius is rescaled per LOD by wrapping set_mode in
# this process only (common.py itself is untouched).

AO = {"dist": 16.0, "floor": 0.22}
DETAIL = {"speckle": 1.0}          # fine-texture amplitude, lowered for small LODs
_orig_set_mode = common.set_mode


def _set_mode(mode):
    _orig_set_mode(mode)
    if mode != "albedo":
        return
    for d in common.MATS.values():
        for n in d["mat"].node_tree.nodes:
            if n.bl_idname == "ShaderNodeAmbientOcclusion":
                n.inputs["Distance"].default_value = AO["dist"]
                n.samples = 16
            if n.bl_idname == "ShaderNodeMath" and n.operation == "MULTIPLY_ADD" \
                    and abs(n.inputs[1].default_value - 0.65) < 1e-6:
                n.inputs[1].default_value = 1.0 - AO["floor"]
                n.inputs[2].default_value = AO["floor"]


common.set_mode = _set_mode

# ------------------------------------------------------------- node helpers


def _sock(nt, x):
    if isinstance(x, (int, float)):
        n = nt.nodes.new("ShaderNodeValue")
        n.outputs[0].default_value = float(x)
        return n.outputs[0]
    return x


def m_(nt, op, a, b=0.0, c=0.0, clamp=False):
    n = nt.nodes.new("ShaderNodeMath")
    n.operation = op
    n.use_clamp = clamp
    for i, x in enumerate((a, b, c)):
        if isinstance(x, (int, float)):
            n.inputs[i].default_value = float(x)
        else:
            nt.links.new(x, n.inputs[i])
    return n.outputs[0]


def v_(nt, op, a, b=None, scale=None):
    n = nt.nodes.new("ShaderNodeVectorMath")
    n.operation = op
    for i, x in enumerate((a, b)):
        if x is None:
            continue
        if isinstance(x, (tuple, list)):
            n.inputs[i].default_value = x
        else:
            nt.links.new(x, n.inputs[i])
    if scale is not None:
        if isinstance(scale, (int, float)):
            n.inputs["Scale"].default_value = scale
        else:
            nt.links.new(scale, n.inputs["Scale"])
    return n.outputs[0]


def noise_(nt, vec, scale, detail=2.0, rough=0.5, distortion=0.0):
    n = nt.nodes.new("ShaderNodeTexNoise")
    n.inputs["Scale"].default_value = scale
    n.inputs["Detail"].default_value = detail
    n.inputs["Roughness"].default_value = rough
    n.inputs["Distortion"].default_value = distortion
    nt.links.new(vec, n.inputs["Vector"])
    return n


def range_(nt, x, fmin, fmax, tmin=0.0, tmax=1.0, smooth=True):
    n = nt.nodes.new("ShaderNodeMapRange")
    n.interpolation_type = "SMOOTHSTEP" if smooth else "LINEAR"
    n.clamp = True
    n.inputs[1].default_value = fmin
    n.inputs[2].default_value = fmax
    n.inputs[3].default_value = tmin
    n.inputs[4].default_value = tmax
    nt.links.new(x, n.inputs[0])
    return n.outputs[0]


def lerp_(nt, a, b, t):
    """a + (b - a) * t for colour sockets / tuples."""
    if isinstance(a, tuple):
        a = common._rgb(nt, a)
    if isinstance(b, tuple):
        b = common._rgb(nt, b)
    d = v_(nt, "SUBTRACT", b, a)
    return v_(nt, "ADD", a, v_(nt, "SCALE", d, scale=t))

# ----------------------------------------------------------------- materials


def vein_factor(nt, coord, p):
    """Mineral coverage (0-1) on the rock surface: thin warped vein lines
    gated into regions, plus small ore pockets."""
    obj = coord.outputs["Object"]
    off = v_(nt, "ADD", obj, (p["seed"] * 1.7, p["seed"] * 0.37, p["seed"] * 2.3))
    out = None
    if p["veins"] > 0:
        n1 = noise_(nt, off, p["vein_scale"], 3.0, 0.55, 0.35)
        d = m_(nt, "ABSOLUTE", m_(nt, "SUBTRACT", n1.outputs[0], 0.5))
        line = range_(nt, d, 0.0, p["vein_width"], 1.0, 0.0)
        g = noise_(nt, v_(nt, "ADD", off, (11.0, 3.0, 7.0)), 0.9, 1.0)
        gate = range_(nt, g.outputs[0], 0.62 - 0.12 * p["veins"], 0.70 - 0.12 * p["veins"])
        out = m_(nt, "MULTIPLY", line, gate)
    if p["pockets"] > 0:
        vo = nt.nodes.new("ShaderNodeTexVoronoi")
        vo.inputs["Scale"].default_value = p["pocket_scale"]
        nt.links.new(v_(nt, "ADD", off, (5.0, 1.0, 9.0)), vo.inputs["Vector"])
        spot = range_(nt, vo.outputs["Distance"], 0.10 + 0.08 * p["pockets"], 0.05, 0.0, 1.0)
        g2 = noise_(nt, v_(nt, "ADD", off, (2.0, 17.0, 4.0)), 1.3, 1.0)
        gate2 = range_(nt, g2.outputs[0], 0.58, 0.64)
        sp = m_(nt, "MULTIPLY", spot, gate2)
        out = sp if out is None else m_(nt, "MAXIMUM", out, sp)
    return out if out is not None else _sock(nt, 0.0)


def rock_material(name, p):
    """p: dict(seed, base, base2, vein_col, veins, vein_scale, vein_width,
    pockets, pocket_scale, strata, speckle, wear)."""
    def colour(nt, coord):
        obj = coord.outputs["Object"]
        off = v_(nt, "ADD", obj, (p["seed"] * 0.71, p["seed"] * 1.3, 0.0))
        big = noise_(nt, off, 1.1, 2.0, 0.5)
        t = range_(nt, big.outputs[0], 0.35, 0.65)
        col = lerp_(nt, p["base"], p["base2"], t)
        k = _sock(nt, 1.0)
        if p["strata"] > 0:
            wv = nt.nodes.new("ShaderNodeTexWave")
            wv.wave_type = "BANDS"
            wv.bands_direction = "Z"
            wv.inputs["Scale"].default_value = p.get("strata_scale", 2.2)
            wv.inputs["Distortion"].default_value = 3.0
            wv.inputs["Detail"].default_value = 2.0
            nt.links.new(off, wv.inputs["Vector"])
            k = m_(nt, "MULTIPLY_ADD", wv.outputs["Factor"], p["strata"], 1.0 - p["strata"] * 0.5)
        sp = p["speckle"] * DETAIL["speckle"]
        if sp > 0:
            fine = noise_(nt, off, 9.0, 3.0, 0.6)
            s = m_(nt, "MULTIPLY_ADD", fine.outputs[0], sp * 2.0, 1.0 - sp)
            k = m_(nt, "MULTIPLY", k, s)
            # mid-scale facet tone: voronoi cells read as chipped planes
            vo = nt.nodes.new("ShaderNodeTexVoronoi")
            vo.inputs["Scale"].default_value = 3.5
            nt.links.new(off, vo.inputs["Vector"])
            sep = nt.nodes.new("ShaderNodeSeparateColor")
            nt.links.new(vo.outputs["Color"], sep.inputs[0])
            k = m_(nt, "MULTIPLY", k, m_(nt, "MULTIPLY_ADD", sep.outputs[0], sp * 1.2, 1.0 - sp * 0.6))
        col = v_(nt, "SCALE", col, scale=k)
        vf = vein_factor(nt, coord, p)
        return lerp_(nt, col, p["vein_col"], vf)

    def mask(nt, coord):
        vf = vein_factor(nt, coord, p)
        cc = nt.nodes.new("ShaderNodeCombineColor")
        nt.links.new(vf, cc.inputs["Red"])
        return cc.outputs[0]

    return common.mat(name, builder=colour, mask=mask, wear=p.get("wear", 0.18))


def crystal_material(name, tone=(0.78, 0.80, 0.84), mask=(0.0, 1.0, 0.0)):
    """Neutral light crystal: darker at the embedded base, bright tips, facet
    tone from the up component of the normal (rotation invariant)."""
    def colour(nt, coord):
        at = nt.nodes.new("ShaderNodeAttribute")
        at.attribute_name = "h"
        geo = nt.nodes.new("ShaderNodeNewGeometry")
        sep = nt.nodes.new("ShaderNodeSeparateXYZ")
        nt.links.new(geo.outputs["Normal"], sep.inputs[0])
        k = m_(nt, "MULTIPLY_ADD", at.outputs["Factor"], 0.55, 0.28)
        k = m_(nt, "ADD", k, m_(nt, "MULTIPLY", sep.outputs["Z"], 0.2))
        return v_(nt, "SCALE", tone, scale=k)
    return common.mat(name, builder=colour, mask=mask, wear=0.25)

# ------------------------------------------------------------------ geometry


def _unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def fnoise(P, freq, octaves=4, seed=0.0, H=1.0):
    off = Vector((seed * 3.17 + 0.3, seed * 1.91 + 5.1, seed * 2.53 + 9.7))
    out = np.fromiter((noise.fractal(Vector(p) * freq + off, H, 2.0, octaves) for p in P),
                      dtype=np.float64, count=len(P))
    return (out - out.mean()) / (out.std() + 1e-9)


def rand_dir(rng, hbias=0.0, zmin=-1.0):
    while True:
        d = rng.normal(size=3)
        d[2] *= (1.0 - hbias)
        d /= np.linalg.norm(d)
        if d[2] >= zmin:
            return d


def _cut(V, n, d, sel=None, cap=None):
    """Shear vertices beyond plane (n, d) back onto it along n (a flat
    fracture plane). n may be per-vertex (N,3) with per-vertex d. `sel`
    weights the move, `cap` limits it (local chips must not pull long
    columns out of lumpy surfaces)."""
    n = np.broadcast_to(n, V.shape)
    excess = np.maximum((V * n).sum(1) - d, 0)
    if cap is not None:
        excess = np.minimum(excess, cap)
    if sel is not None:
        excess = excess * sel
    V -= n * excess[:, None]


def body_verts(rng, scale=(1, 1, 1), subdiv=7, lump=0.2, lump_freq=1.2, cuts=6,
               cut_depth=(0.75, 0.92), cut_hbias=0.4, chips=8, chip_r=(0.25, 0.55),
               chip_d=(0.04, 0.12), craters=(), cleft=None, rough=0.008, rough_freq=3.5,
               top_cut=None, warp=0.0, facets=((16, (0.06, 0.15), 0.4), (60, (0.02, 0.05), 0.45))):
    """Return (bm, V) for a rock body: a lumpy ellipsoid chopped by global
    fracture planes and local chips (stepped ledges), with craters, an optional
    cleft and fine roughness. V is the final vertex array."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
    D = _unit(np.array([v.co[:] for v in bm.verts]))
    S = np.array(scale, dtype=np.float64)
    size = float(S.mean())
    seed = rng.uniform(0, 100)
    if warp:
        Dw = _unit(D + warp * np.stack([fnoise(D, 0.9, 2, seed + k) for k in range(3)], -1))
    else:
        Dw = D
    V = Dw * S
    V *= np.maximum(1.0 + lump * fnoise(D, lump_freq, 3, seed), 0.45)[:, None]
    if top_cut is not None:
        n = _unit(np.array(top_cut[0], dtype=np.float64))
        pr = V @ n
        d = pr.max() * top_cut[1]
        V -= np.maximum(pr - d, 0)[:, None] * n
        V += np.maximum(-pr - d, 0)[:, None] * n
    for _ in range(cuts):
        n = rand_dir(rng, cut_hbias)
        d = (V @ n).max() * rng.uniform(*cut_depth)
        _cut(V, n, d)
    for _ in range(chips):
        i = rng.integers(len(V))
        p = V[i].copy()
        if p[2] < -0.3 * S[2]:
            p[2] = -p[2]
        n = _unit(_unit(p / S ** 2) + rng.normal(size=3) * 0.35)
        R = rng.uniform(*chip_r) * size
        dep = rng.uniform(*chip_d) * size
        d = p @ n - dep
        dist = np.linalg.norm(V - p, axis=1)
        _cut(V, n, d, np.clip((R - dist) / (0.15 * R), 0, 1), cap=dep * 1.6)
    # voronoi faceting: every surface cell is sheared off by its own plane,
    # giving the blocky, chipped planes of fractured rock (steps at cell edges)
    for k_cells, fdepth, jit in facets:
        if not k_cells:
            continue
        seeds = rng.choice(len(V), size=k_cells, replace=False)
        SP = V[seeds].copy()
        SN = _unit(_unit(SP / S ** 2) + rng.normal(size=(k_cells, 3)) * jit)
        SD = (SP * SN).sum(1) - rng.uniform(*fdepth, size=k_cells) * size
        owner = np.empty(len(V), dtype=np.int64)
        for a in range(0, len(V), 8192):
            dd = ((V[a:a + 8192, None, :] - SP[None]) ** 2).sum(-1)
            owner[a:a + 8192] = dd.argmin(1)
        _cut(V, SN[owner], SD[owner], cap=fdepth[1] * size * 1.6)
    for cr in craters:
        rad, depth = cr
        cand = np.where(_unit(V / S ** 2)[:, 2] > 0.45)[0]
        p = V[rng.choice(cand)].copy()
        nrm = _unit(p / S ** 2)
        R = rad * size
        t = np.linalg.norm(V - p, axis=1) / R
        prof = np.where(t < 1.0, -depth * size * (1.0 - t ** 2), 0.0)
        prof += 0.35 * depth * size * np.exp(-((t - 1.0) / 0.2) ** 2)
        V += prof[:, None] * _unit(V)
    if cleft is not None:
        nc = _unit(np.array(cleft["normal"], dtype=np.float64))
        jag = fnoise(D, 3.0, 3, seed + 7)
        s = V @ nc + cleft.get("bend", 0.0) * V[:, 0] ** 2
        w = cleft["width"] * size * (1.0 + 0.3 * jag)
        f = np.clip(1.0 - np.abs(s) / w, 0, 1)
        # V-groove carved towards the centre (radial, so it cannot fold)
        r = np.linalg.norm(V, axis=1)
        V *= np.maximum(1.0 - cleft["depth"] * size * f ** 1.5 / r, 0.12)[:, None]
    if rough:
        V += _unit(V) * (rough * size * fnoise(D, rough_freq, 4, seed + 3))[:, None]
    for v, co in zip(bm.verts, V):
        v.co = co
    bm.normal_update()
    return bm, V


def body_obj(name, bm, material, loc=(0, 0, 0), voxel=0.011):
    """Mesh object for a rock body. A voxel remesh evens out the triangles
    the planar cuts stretched (no streaky shading on the fracture walls)
    while keeping the planes flat and their edges crisp."""
    ob = common.mesh_obj(name, bm, material)
    ob.data.shade_smooth()
    ob.location = loc
    if voxel:
        m = ob.modifiers.new("remesh", "REMESH")
        m.mode = "VOXEL"
        m.voxel_size = voxel
        m.use_smooth_shade = True
    return ob


def surface_sites(ob, rng, n, zmin=-0.15, rim=0.5, exclude=()):
    """Pick n points (world, normal) on a body, biased towards the visible
    rim (so crystals break the silhouette) when rim > 0."""
    me = ob.data
    P = np.array([v.co[:] for v in me.vertices]) + np.array(ob.location)
    N = np.array([v.normal[:] for v in me.vertices])
    ok = N[:, 2] > zmin
    r = np.linalg.norm(P[:, :2] - np.array(ob.location[:2]), axis=1)
    w = ok * (0.2 + rim * (r / r.max()) ** 4 + (1 - rim) * np.clip(N[:, 2], 0, 1))
    for e in exclude:
        w *= np.linalg.norm(P - e, axis=1) > 0.35
    w = w / w.sum()
    idx = rng.choice(len(P), size=n, replace=False, p=w)
    return [(P[i], N[i]) for i in idx]


def _basis(a):
    t = np.array((0, 0, 1.0)) if abs(a[2]) < 0.9 else np.array((1.0, 0, 0))
    u = _unit(np.cross(a, t))
    return u, np.cross(a, u)


def hex_crystal(bm, layer, base, axis, r, L, rng):
    """Hexagonal prism with a pointed six-facet tip, base sunk into the rock."""
    a = _unit(np.asarray(axis, dtype=np.float64))
    u, w = _basis(a)
    tw = rng.uniform(0, math.pi)
    tip_len = r * rng.uniform(1.1, 1.9)
    rings = []
    for z, rr, h in ((-0.45 * L, r * 0.92, 0.0), (L - tip_len, r, 0.72)):
        ring = []
        for k in range(6):
            ang = tw + k * math.pi / 3
            rj = rr * rng.uniform(0.9, 1.08)
            co = base + a * z + (u * math.cos(ang) + w * math.sin(ang)) * rj
            vv = bm.verts.new(co)
            vv[layer] = h
            ring.append(vv)
        rings.append(ring)
    tipco = base + a * L + (u * rng.normal() + w * rng.normal()) * r * 0.15
    tip = bm.verts.new(tipco)
    tip[layer] = 1.0
    r0, r1 = rings
    for k in range(6):
        k2 = (k + 1) % 6
        bm.faces.new((r0[k], r0[k2], r1[k2], r1[k]))
        bm.faces.new((r1[k], r1[k2], tip))
    bm.faces.new(list(reversed(r0)))


def crystal_cluster(bm, layer, site, rng, n=(3, 6), r=(0.05, 0.09), L=(0.25, 0.5), spread=0.45,
                    outward=0.5, center=(0, 0, 0)):
    p, nrm = site
    radial = np.array((p[0] - center[0], p[1] - center[1], 0.0))
    radial = _unit(radial) if np.linalg.norm(radial) > 1e-6 else np.zeros(3)
    main = _unit(np.asarray(nrm) + outward * radial)
    if main[2] < 0.05:
        main[2] = 0.05
        main = _unit(main)
    k = rng.integers(n[0], n[1] + 1)
    for i in range(k):
        big = 1.0 if i == 0 else rng.uniform(0.45, 0.85)
        ax = _unit(main + rng.normal(size=3) * spread * (0.4 if i == 0 else 1.0))
        if ax[2] < -0.05:
            ax[2] = -ax[2]
        off = rng.normal(size=3) * r[1] * 1.2 * (0 if i == 0 else 1)
        rr = rng.uniform(*r) * (0.6 + 0.4 * big)
        hex_crystal(bm, layer, p + off - main * rr * 0.9, ax, rr, rng.uniform(*L) * big, rng)


def ore_nodules(bm, site, rng, n=(3, 6), r=(0.05, 0.10)):
    """Faceted ore lumps half embedded in the rock (mask R)."""
    p, nrm = site
    u, w = _basis(_unit(np.asarray(nrm)))
    for _ in range(rng.integers(n[0], n[1] + 1)):
        rr = rng.uniform(*r)
        c = p + (u * rng.normal() + w * rng.normal()) * r[1] * 1.1 - np.asarray(nrm) * rr * 0.15
        g = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=rr)
        sx, sy, sn = rng.uniform(0.8, 1.4), rng.uniform(0.8, 1.4), rng.uniform(0.45, 0.7)
        nn = _unit(np.asarray(nrm))
        for v in g["verts"]:
            x, y, z = v.co
            v.co = Vector(c + u * x * sx + w * y * sy + nn * z * sn)


def fit_root(root, objs, target_r):
    """Centre the rock bodies on the origin and scale root so every vertex lies
    within target_r (unit-space measure). Returns the unit->px factor."""
    allp, bodyp = [], []
    for ob in objs:
        P = np.array([v.co[:] for v in ob.data.vertices]) + np.array(ob.location)
        allp.append(P)
        if ob.get("body"):
            bodyp.append(P)
    B = np.concatenate(bodyp)
    c = (B[:, :2].min(0) + B[:, :2].max(0)) / 2
    for ob in objs:
        ob.location.x -= c[0]
        ob.location.y -= c[1]
    A = np.concatenate(allp)
    A[:, :2] -= c
    rmax = np.linalg.norm(A[:, :2], axis=1).max()
    return target_r / rmax

# ------------------------------------------------------------------- cracks


def _dist_inside(alpha):
    """Chessboard-ish distance (px) from each inside pixel to the outside."""
    a = alpha.copy()
    d = np.zeros(a.shape, np.float32)
    k = 0
    while a.any() and k < 400:
        d += a
        e = a.copy()
        e[1:, :] &= a[:-1, :]
        e[:-1, :] &= a[1:, :]
        e[:, 1:] &= a[:, :-1]
        e[:, :-1] &= a[:, 1:]
        a = e
        k += 1
    return d


def crack_paths(alpha, rng, density=1.0):
    """Branching crack polylines over a silhouette (bool HxW at LOD0). Each
    path is an array of (x, y, v): v = damage at which that point shows; v
    rises along each crack so cracks grow progressively."""
    H, W = alpha.shape
    dist = _dist_inside(alpha)
    ds = common.blur(dist[..., None], 2)[..., 0]
    gy, gx = np.gradient(ds)
    dmax = dist.max()

    def inside(x, y, m=1.0):
        xi, yi = int(x), int(y)
        return 0 <= xi < W and 0 <= yi < H and dist[yi, xi] >= m

    def walk(x, y, h, v0, v1, maxlen, jitter=0.22, step=1.5, follow=0.0, level=0.0):
        pts = [(x, y, v0)]
        L = 0.0
        while L < maxlen:
            h += rng.normal() * jitter
            if follow:
                xi, yi = int(x), int(y)
                tx, ty = -gy[yi, xi], gx[yi, xi]   # along the contour
                if tx * math.cos(h) + ty * math.sin(h) < 0:
                    tx, ty = -tx, -ty
                th = math.atan2(ty, tx)
                dh = (th - h + math.pi) % (2 * math.pi) - math.pi
                h += dh * follow
            nx, ny = x + math.cos(h) * step, y + math.sin(h) * step
            if not inside(nx, ny):
                break
            x, y = nx, ny
            L += step
            pts.append((x, y, v0 + (v1 - v0) * min(L / maxlen, 1.0)))
        return np.array(pts)

    def pick_inside(lo, hi):
        ys, xs = np.where((dist >= lo) & (dist <= hi))
        i = rng.integers(len(xs))
        return xs[i] + rng.uniform(0, 1), ys[i] + rng.uniform(0, 1)

    paths = []
    R = math.sqrt(alpha.sum() / math.pi)
    # level 1: two or three through-cracks from interior impact points
    n1 = 2 + int(rng.uniform() < 0.5)
    for i in range(n1):
        x, y = pick_inside(dmax * 0.35, dmax)
        h = rng.uniform(0, 2 * math.pi)
        v0 = 0.2 + 0.1 * i
        for hh in (h, h + math.pi + rng.normal() * 0.3):
            paths.append((walk(x, y, hh, v0, v0 + 0.22, R * 1.6, 0.18), 2))
    # level 2: branches off level-1
    lvl1 = [p for p, _ in paths]
    for _ in range(int(7 * density)):
        par = lvl1[rng.integers(len(lvl1))]
        if len(par) < 4:
            continue
        j = rng.integers(1, len(par) - 1)
        x, y, pv = par[j]
        dx, dy = par[j + 1][:2] - par[j - 1][:2]
        h = math.atan2(dy, dx) + rng.choice((-1, 1)) * rng.uniform(0.5, 1.3)
        v0 = max(pv + 0.08, 0.42) + rng.uniform(0, 0.1)
        paths.append((walk(x, y, h, v0, min(v0 + 0.25, 0.85), R * rng.uniform(0.3, 0.7)), 1))
    # rim cracks following the silhouette
    for _ in range(int(4 * density)):
        lvl = rng.uniform(0.08, 0.2) * R
        x, y = pick_inside(lvl * 0.8, lvl * 1.25)
        v0 = rng.uniform(0.5, 0.7)
        paths.append((walk(x, y, rng.uniform(0, 2 * math.pi), v0, min(v0 + 0.3, 1.0),
                           R * rng.uniform(0.5, 1.0), 0.1, follow=0.5, level=lvl), 1))
    # level 3: dense fine network off everything
    base = [p for p, _ in paths]
    for _ in range(int(22 * density)):
        par = base[rng.integers(len(base))]
        if len(par) < 4:
            continue
        j = rng.integers(1, len(par) - 1)
        x, y, pv = par[j]
        dx, dy = par[j + 1][:2] - par[j - 1][:2]
        h = math.atan2(dy, dx) + rng.choice((-1, 1)) * rng.uniform(0.6, 1.5)
        v0 = max(pv + 0.1, 0.68) + rng.uniform(0, 0.12)
        paths.append((walk(x, y, h, min(v0, 0.95), 1.0, R * rng.uniform(0.12, 0.35), 0.3), 0))
    return paths


def raster_cracks(paths, shape, scale, inside, wide=True):
    """Rasterise crack paths (LOD0 px coords) into an HxW order map at
    `scale`. Pixel value = earliest damage that shows it, 0 = no crack."""
    H, W = shape
    out = np.full(shape, 2.0, np.float32)
    for pts, rank in paths:
        if len(pts) < 2:
            continue
        for (x0, y0, v0), (x1, y1, v1) in zip(pts[:-1], pts[1:]):
            n = max(2, int(math.hypot(x1 - x0, y1 - y0) * scale * 3))
            t = np.linspace(0, 1, n)
            xs = (x0 + (x1 - x0) * t) * scale
            ys = (y0 + (y1 - y0) * t) * scale
            vs = v0 + (v1 - v0) * t
            offs = [(0, 0)]
            if wide and rank >= 2:
                offs += [(1, 0), (0, 1)]
            for ox, oy in offs:
                xi = np.clip((xs + ox).astype(int), 0, W - 1)
                yi = np.clip((ys + oy).astype(int), 0, H - 1)
                np.minimum.at(out, (yi, xi), vs.astype(np.float32))
    out[out > 1.5] = 0.0
    out[~inside] = 0.0
    return out

# ------------------------------------------------------------------ preview


LIGHT = np.array((-0.55, 0.6, 0.58))
LIGHT = LIGHT / np.linalg.norm(LIGHT)


def load_set(name):
    import os

    from PIL import Image
    d = {}
    for k in ("albedo", "normal", "mask"):
        p = os.path.join(common.OUT, f"{name}_{k}.png")
        if os.path.exists(p):
            d[k] = np.asarray(Image.open(p).convert("RGBA")).astype(np.float32) / 255.0
    return d


def shade(d, tint=None, damage=0.0, bg=(0.02, 0.03, 0.07), bands=6):
    """Approximate the game shader: banded top-left sun on the normal map,
    mineral tint + faint glow on vein/crystal masks, glowing cracks."""
    alb = d["albedo"][..., :3].copy()
    a = d["albedo"][..., 3:4]
    n = d["normal"][..., :3] * 2 - 1
    lam = np.clip((n * LIGHT).sum(-1, keepdims=True), 0, 1)
    lam = np.floor(lam * bands) / bands
    glow = np.zeros_like(alb)
    if tint is not None and "mask" in d:
        t = np.array(tint)
        m = d["mask"]
        cov = np.clip(m[..., 0:1] + m[..., 1:2], 0, 1)
        lum = alb.mean(-1, keepdims=True)
        alb = alb * (1 - cov) + (lum * 1.25 * t) * cov
        glow += t * (0.18 * m[..., 0:1] + 0.3 * m[..., 1:2])
    col = alb * (0.2 + 1.05 * lam) + glow
    if damage > 0 and "mask" in d:
        b = d["mask"][..., 2:3]
        on = ((b > 0.01) & (b <= damage)).astype(np.float32)
        hot = np.array((1.0, 0.45, 0.08))
        col = col * (1 - on) + on * hot * 1.2
        halo = common.blur(on, 2) * 1.6
        col += halo * hot * 0.6 * a
    img = col * a + np.array(bg) * (1 - a)
    return np.clip(img, 0, 1)
