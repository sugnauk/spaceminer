"""Voxel asteroids: 10 procedural 3D variants, three voxels to a design unit.

Run from the repo root:  python3 art/voxel/pipeline/asteroids.py [k ...]
then `godot --headless --path godot --editor --import --quit` and
godot/tools/bake_volumes.gd.

Writes for each variant k:
  godot/assets/voxel/vx_rock_0k_vol.png   full volume (runtime carving), layout:
      S x S x Z voxels (kit_rocks), Z slices side by side (slice z = columns
      z*S..), row = S-1-y, R = material id, A = 255 where solid
  godot/assets/voxel/vx_rock_0k.png/.json data map (B: how open to the sky each
      column's top is) + manifest (radius, variant, kind)
  art/voxel/source/vx_rock_0k.vox (the outer skin only)
and art/voxel/previews/rocks_downsampled.png (top colours at 144, 72, 36).
"""
import json
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxlib as V  # noqa: E402
import kit_rocks as K  # noqa: E402
from kit_rocks import unit, fbm  # noqa: E402

M = V.M


# --------------------------------------------------------------- recipes
# Each returns (d, spec): d = shape field (negative inside), spec = painting.

def potato(P, rng, seed):
    R = K.rot_matrix(rng.uniform(0, math.tau), 0.15, -0.1)
    d = K.ellipsoid(P, (0, 0, -0.5), (19.5, 15.5, 10.5), R)
    for _ in range(3):        # lumps
        c = R @ np.array([rng.uniform(-11, 11), rng.uniform(-7, 7), rng.uniform(-1, 3)])
        d = K.union(d, K.ellipsoid(P, c, (rng.uniform(6, 9), rng.uniform(6, 8), rng.uniform(5, 7)), R))
    d = d + 3.0 * fbm(P, 0.055, seed, 3)
    for _ in range(4):
        n = unit(rng.normal(0, 1, 3) * [1, 1, 0.5] + [0, 0, 0.3])
        d = K.cut(d, P, n * rng.uniform(13, 15), n)
    return d, dict(kind="lumpy potato", tones=("rock1", "rock4", "rock2", "rock4"), veins=3,
                   presence=0.0, crystals=1, pockets=2, core=0)


def shard(P, rng, seed):
    R = K.rot_matrix(rng.uniform(0.4, 0.9), 0.12, 0.3)
    normals, dists = [], []
    for i in range(6):
        a = i * math.tau / 6 + rng.uniform(-0.2, 0.2)
        normals.append([0.12 * rng.normal(), math.cos(a), math.sin(a)])
        dists.append(rng.uniform(7.0, 9.5))
    for sgn in (1, -1):
        normals.append([sgn, rng.normal(0, 0.45), rng.normal(0, 0.45)])
        dists.append(rng.uniform(19, 21))
        normals.append([sgn, rng.normal(0, 0.3), 0.9])
        dists.append(rng.uniform(13, 16))
    d = K.polyhedron(P, (0, 0, 0), normals, dists, R)
    d = d + 1.2 * fbm(P, 0.08, seed, 2)
    axis = R @ np.array([1.0, 0, 0])
    return d, dict(kind="elongated shard", tones=("rock3", "rock2", "rock1"), veins=1,
                   vein_normal=unit(np.cross(axis, [0, 0, 1])), strata_normal=unit(axis + [0, 0, 0.5]),
                   strata_thick=3.0, presence=-0.1, crystals=1, pockets=1, core=0)


def blocky(P, rng, seed):
    Q = P * np.array([1, 1, 1.55], np.float32)[:, None, None, None]
    ns = K.random_normals(rng, 9)
    d = K.polyhedron(Q, (0, 0, 0), ns, [rng.uniform(14.5, 17.2) for _ in ns]) / 1.2
    for _ in range(3):        # knocked-off corners
        n = unit(rng.normal(0, 1, 3) + [0, 0, 0.6])
        d = K.cut(d, P, n * rng.uniform(11, 13), n)
    d = d + 0.8 * fbm(P, 0.09, seed, 2)
    return d, dict(kind="angular blocky fractured", tones=("rock2", "rock3", "rock4"), veins=3,
                   presence=0.0, crystals=1, pockets=1, core=5.5, cracks=3)


def cratered(P, rng, seed):
    d = K.ellipsoid(P, (0, 0, -1), (19.5, 18, 11.5))
    d = d + 2.4 * fbm(P, 0.06, seed, 3)
    for _ in range(2):
        n = unit(rng.normal(0, 1, 3) * [1, 1, 0.3])
        d = K.cut(d, P, n * 15, n)
    return d, dict(kind="cratered", tones=("rock1", "rock4", "rock2"), veins=2, presence=0.1,
                   crystals=1, pockets=2, core=4.5, craters=[7.5, 5.5, 4.5, 3.5])


def slab(P, rng, seed):
    R = K.rot_matrix(rng.uniform(0, math.tau), 0, 0)
    d = K.ellipsoid(P, (0, 0, -1), (21.5, 16.5, 9.5), R)
    d = d + 2.0 * fbm(P, 0.06, seed, 3)
    tilt = unit([0.22, -0.12, 1.0])
    d = K.cut(d, P, (0, 0, 4.5), tilt)
    d = K.cut(d, P, (0, 0, -6.5), [0.1, 0.05, -1])
    n = unit([1, 0.4, 0.15])
    d = K.cut(d, P, n * 15, n)
    return d, dict(kind="flattened slab", tones=("rock4", "rock1", "rock2", "rock1"), veins=2,
                   presence=0.15, crystals=1, pockets=4, core=0,
                   strata_normal=unit([0.05, 0.35, 1.0]), strata_thick=2.4, warp=1.2, stones=22)


def cleft(P, rng, seed):
    d = K.ellipsoid(P, (0, 0, 0), (20, 16.5, 11))
    d = d + 2.6 * fbm(P, 0.055, seed, 3)
    a = rng.uniform(0, math.pi)
    n = np.array([math.cos(a), math.sin(a), 0.0])
    Q = K.local(P, (1.5, 0, 0))
    w = 1.2 + 0.62 * np.clip(Q[2] + 3.0, 0, None) + 1.2 * fbm(P, 0.1, seed + 9, 2)
    wedge = np.abs(K.dot(Q, n) + 0.12 * Q[2]) - w
    wedge = np.where(Q[2] > -3.0, wedge, 1.0)
    d = K.subtract(d, wedge)
    return d, dict(kind="split cleft rock", tones=("rock2", "rock1", "rock3"), veins=2, presence=0.0,
                   crystals=0, cleft_crystals=(n, 3), pockets=2, core=0)


def rubble(P, rng, seed):
    d, labels = None, []
    centres = [(1, -1, 0.0, 10.0)]
    for i in range(4):
        ang = i * math.tau / 4 + rng.uniform(-0.35, 0.35)
        rr = rng.uniform(11, 13)
        centres.append((math.cos(ang) * rr, math.sin(ang) * rr, rng.uniform(-4, 0), rng.uniform(6.5, 8.5)))
    for i, (x, y, z, r) in enumerate(centres):
        ns = K.random_normals(rng, 8)
        Q = P * np.array([1, 1, 1.25], np.float32)[:, None, None, None]
        di = K.polyhedron(Q, (x, y, z * 1.25), ns, [r * rng.uniform(0.85, 1.05) for _ in ns]) / 1.1
        di = di + 0.6 * fbm(P, 0.1, seed + i, 2)
        labels.append(di)
        d = di if d is None else np.minimum(d, di)
    return d, dict(kind="rubble pile cluster", tones=("rock4", "rock2", "rock1", "rock3"), veins=2,
                   presence=0.0, crystals=1, pockets=3, core=3.5, labels=labels, plate_step=0.45)


def crystal_rock(P, rng, seed):
    R = K.rot_matrix(rng.uniform(0, math.tau), 0, 0)
    d = K.ellipsoid(P, (0, 0, -2), (19.5, 16.5, 10), R)
    d = d + 2.2 * fbm(P, 0.06, seed, 3)
    for _ in range(3):
        n = unit(rng.normal(0, 1, 3) * [1, 1, 0.4] + [0, 0, 0.3])
        d = K.cut(d, P, n * rng.uniform(11, 13), n)
    return d, dict(kind="crystal-heavy", tones=("rock3", "rock2", "rock3", "rock1"), veins=2,
                   presence=0.1, crystals=5, crystal_scale=1.2, pockets=1, core=0, geode=5.5)


def metallic(P, rng, seed):
    Q = P * np.array([1, 1, 1.5], np.float32)[:, None, None, None]
    ns = K.random_normals(rng, 11)
    d = K.polyhedron(Q, (0, 0, 0), ns, [rng.uniform(16, 18.5) for _ in ns]) / 1.15
    d = np.maximum(d, K.ellipsoid(P, (0, 0, 0), (20, 18, 12)))
    d = d + 1.4 * fbm(P, 0.07, seed, 3)
    return d, dict(kind="metallic-rich", tones=("rock_metal", "rock3", "rock_metal", "rock2"),
                   veins=4, presence=0.0, width=1.0, crystals=0, pockets=3, core=7.0, metal=True, edge="rock4", hollow="rock_metal", plate_step=0.45, dust=None)


def icy(P, rng, seed):
    R = K.rot_matrix(rng.uniform(0, math.tau), 0.1, 0)
    d = K.ellipsoid(P, (0, 0, -1), (21, 17.5, 11), R)
    d = d + 1.6 * fbm(P, 0.06, seed, 2)
    for n in K.random_normals(rng, 10, zbias=0.15):   # big clean facets
        d = K.cut(d, P, n * rng.uniform(13, 15.5) * np.array([1, 1, 0.75]), n)
    return d, dict(kind="icy faceted", tones=("rock_ice", "rock4", "rock_ice", "rock_ice"), veins=2,
                   vein_mat="vein2", presence=-0.1, crystals=2, pockets=0, core=0, inclusions=3, edge="rock_ice", hollow="rock4", dust=None, plate_step=0.5, pits=4, stones=6,
                   strata_thick=4.5, warp=3.0)


RECIPES = [potato, shard, blocky, cratered, slab, cleft, rubble, crystal_rock, metallic, icy]


# ------------------------------------------------------------------ build

ORE = ("veins", "vein_normal", "crystals", "cleft_crystals", "pockets", "core", "geode", "inclusions", "metal")


def build(k, bare=False):
    """bare: the rock alone, with no ore in it (ice_rocks.py casts these in ice)."""
    seed = 7000 + 131 * k
    rng = np.random.default_rng(seed)
    P = K.coords()
    d, sp = RECIPES[k](P, rng, seed)
    if bare:
        sp = {q: v for q, v in sp.items() if q not in ORE}
    d = K.plates(d, P, rng, seed, n=sp.get("plates", 70), step=sp.get("plate_step", 0.7))
    d = d + 0.45 * fbm(P, 0.3, seed + 61, 2)
    solid = K.clean(d < 0)
    d = np.where(solid, np.minimum(d, -0.01), np.maximum(d, 0.01))
    d = K.pits(d, P, solid, rng, sp.get("pits", 9))
    d = K.stones(d, P, d < 0, rng, sp.get("stones", 14))
    solid = K.clean(d < 0)

    # craters (after the base shape so they bite the real surface)
    for i, r in enumerate(sp.get("craters", [])):
        sites = K.surface_sites(solid, d, rng, 1, zmin=0.55)
        if not sites:
            continue
        p, n = sites[0]
        d = K.crater(d, P, p, unit(n + [0, 0, 0.8]), r)
        solid = K.clean(d < 0)
        if i == 0:
            sp["core_at"] = p - unit(n) * (r * 0.5 + 3)

    # tones: strata (per boulder for rubble piles)
    if "labels" in sp:
        st = np.stack(sp["labels"])
        lab = np.argmin(st, axis=0)
        srt = np.sort(st, axis=0)
        gap = (srt[1] - srt[0]) < 1.0                          # dark gaps between boulders
        for zf in (-4, -2, 0, 2, 4, 99):                       # as deep as stays one piece
            s2 = solid & ~(gap & (d > -3.0) & (P[2] > zf))
            if K.largest_component(s2).sum() > 0.985 * s2.sum():
                break
        solid = K.largest_component(s2)
        vol = np.zeros(solid.shape, np.uint8)
        for i in range(len(sp["labels"])):
            tones = tuple(np.roll(sp["tones"], i))[:2]
            sub = K.strata(P, solid & (lab == i), rng, tones, thick=rng.uniform(2.5, 4), seed=seed + i)
            vol[lab == i] = sub[lab == i]
    else:
        vol = K.strata(P, solid, rng, sp["tones"], normal=sp.get("strata_normal"),
                       thick=sp.get("strata_thick", 3.5), warp=sp.get("warp", 2.0), seed=seed)

    # dark rock inclusions (icy)
    for i in range(sp.get("inclusions", 0)):
        c = rng.normal(0, [9, 8, 4])
        vol[K.blob_mask(P, c, rng.uniform(2.5, 4), seed + 50 + i) & solid] = M["rock3"]

    K.wear(vol, P, seed, edge=sp.get("edge", "rock4"), hollow=sp.get("hollow", "rock3"), dust=sp.get("dust", "rock1"))

    # veins: branching seams through the interior
    if sp.get("veins"):
        vm = K.vein_sheets(P, solid, rng, n=sp["veins"], width=sp.get("width", 0.8),
                           presence=sp.get("presence", 0.0), seed=seed + 3)
        if sp.get("vein_normal") is not None:
            nrm = sp["vein_normal"]
            w = fbm(P, 0.07, seed + 77, 2) * 3.0
            vm |= (np.abs(K.dot(P, nrm) + w) < 1.1) & (fbm(P, 0.06, seed + 78, 2) > -0.2) & solid
        vol[vm] = M[sp.get("vein_mat", "vein")]
        # its heart glows here and there, and it stands a little proud
        heart = K.erode(vm, 1) & (fbm(P, 0.16, seed + 79, 2) > 0.05)
        vol[heart] = M["crystal"]
        proud = K.dilate(vm, 1) & ~solid & (fbm(P, 0.22, seed + 80, 2) > 0.0)
        vol[proud] = M[sp.get("vein_mat", "vein")]
    if sp.get("metal"):
        vm2 = K.vein_sheets(P, solid, rng, n=2, width=1.0, presence=0.1, seed=seed + 300, branch=False)
        vol[vm2] = M["vein2"]

    # secondary-mineral pockets
    for i in range(sp.get("pockets", 0)):
        c = rng.normal(0, [8, 7, 4])
        vol[K.blob_mask(P, c, rng.uniform(2.2, 3.4), seed + 90 + i) & solid] = M["vein2"]

    # rich core with an ore halo
    if sp.get("core"):
        c = sp.get("core_at", rng.normal(0, 1.2, 3))
        r = sp["core"]
        core = K.blob_mask(P, c, r, seed + 11, rough=0.3) & solid
        halo = K.blob_mask(P, c, r + 2.2, seed + 12, rough=0.3) & solid & ~core
        halo &= fbm(P, 0.15, seed + 13, 2) > -0.15
        vol[halo] = M["vein"]
        vol[core] = M["core"]

    # geode: crystal-lined hollow
    if sp.get("geode"):
        r = sp["geode"]
        c = (0.5, -1.0, -1.0)
        shell = K.blob_mask(P, c, r + 1.8, seed + 21, rough=0.2) & solid
        hollow = K.blob_mask(P, c, r - 0.6, seed + 22, rough=0.25)
        vol[shell] = M["crystal"]
        for i in range(4):     # crystal teeth into the hollow
            a = unit(rng.normal(0, 1, 3))
            hollow &= ~K.hexprism(P, np.asarray(c) + a * (r + 0.5), -a, 1.4, 4.0, root=1)
        vol[hollow & shell] = 0
        vol[hollow & solid & ~shell] = 0

    # cracks: narrow fracture slots from the surface
    for i in range(sp.get("cracks", 0)):
        n = unit(rng.normal(0, 1, 3) * [1, 1, 0.2])
        p0 = rng.normal(0, 4, 3)
        slot = (np.abs(K.dot(K.local(P, p0), n)) < 0.75) & (d > -4.5) & (fbm(P, 0.07, seed + 40 + i, 2) > 0.0)
        vol[slot] = 0

    solid = vol != 0
    # surface crystal clusters
    if sp.get("crystals"):
        for p, n in K.surface_sites(solid, d, rng, sp["crystals"], minsep=11, zmin=0.3):
            K.grow_cluster(vol, solid, d, P, p, n, rng, sp.get("crystal_scale", 1.0) * rng.uniform(0.8, 1.1))
    if sp.get("cleft_crystals"):
        n, cnt = sp["cleft_crystals"]
        along = np.cross(n, [0, 0, 1])
        for t in np.linspace(-9, 9, cnt):
            base = np.array([1.5, 0, 0]) + along * t
            p = K.surface_point(solid, None, [0, 0, 1], origin=(base[0], base[1], 0))
            K.grow_cluster(vol, solid, d, P, p, n * rng.choice([-1, 1]) * 0.6 + [0, 0, 0.6], rng, 0.95, n=(4, 6))

    # keep inside the volume (crystals may not touch the top slice edge)
    vol[:, :, Z_TOP:] = 0
    vol[~K.largest_component(vol != 0)] = 0
    return vol, sp["kind"]


Z_TOP = K.Z - 1


def export(k, vol, kind):
    from PIL import Image
    name = "vx_rock_%02d" % k
    occ = vol != 0
    cols = occ.any(axis=2)
    h = np.where(cols, K.Z - np.argmax(occ[:, :, ::-1], axis=2), 0)
    top = np.take_along_axis(vol, np.maximum(h - 1, 0)[:, :, None], 2)[:, :, 0]
    body = np.stack([h, top, K.sky(vol) * 255, np.where(cols, 255, 0)], -1).astype(np.uint8)
    Image.fromarray(body.transpose(1, 0, 2)[::-1], "RGBA").save(os.path.join(V.OUT, name + ".png"))
    extra = {"name": name, "voxel": V.VOXEL, "w": K.S, "h": K.S, "depth": K.Z,
             "radius": round(math.sqrt(cols.sum() / math.pi), 2), "variant": k, "kind": kind,
             "volume": name + "_vol.png", "vol_size": [K.S, K.S, K.Z]}
    with open(os.path.join(V.OUT, name + ".json"), "w") as f:
        json.dump(extra, f, indent=1)
    path = os.path.join(V.OUT, name + "_vol.png")
    K.volume_png(vol, path)
    assert np.array_equal(K.read_volume_png(path), vol), "volume round trip mismatch " + name
    V.write_vox(np.where(K.neighbours6(occ) < 6, vol, 0), os.path.join(V.SOURCE, name + ".vox"))
    return extra


def preview_sheet(vols, path):
    from PIL import Image
    tiles = []
    for vol in vols:
        row = []
        for n in (144, 72, 36):
            im = K.top_colours(K.downsample(vol, n))
            im = np.kron(im, np.ones((K.S // n, K.S // n, 1), np.uint8))
            row.append(np.pad(im, ((4, 4), (4, 4), (0, 0)), constant_values=20))
        tiles.append(np.concatenate(row, axis=0))
    sheet = np.concatenate(tiles, axis=1)
    Image.fromarray(sheet).save(path)


def main():
    args = sys.argv[1:]
    ks = [int(a) for a in args if a.isdigit()] or list(range(10))
    vols = []
    for k in ks:
        vol, kind = build(k)
        info = export(k, vol, kind)
        mats = {int(i): int(c) for i, c in zip(*np.unique(vol[vol > 0], return_counts=True))}
        top = int(np.nonzero((vol != 0).any(axis=(0, 1)))[0].max())
        print("vx_rock_%02d %-26s r=%.1f top_z=%d voxels=%d mats=%s" % (k, kind, info["radius"], top,
                                                                      (vol > 0).sum(), mats))
        vols.append(vol)
    if len(ks) == 10:
        preview_sheet(vols, os.path.join(V.PREVIEW, "rocks_downsampled.png"))


if __name__ == "__main__":
    main()
