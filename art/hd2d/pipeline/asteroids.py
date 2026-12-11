"""Beltbreaker asteroids: 10 procedural rock variants x 3 LODs + 8 debris chips.

  python3 art/hd2d/pipeline/asteroids.py            # everything + QC sheet
  python3 art/hd2d/pipeline/asteroids.py --only 0,3 # some variants
  python3 art/hd2d/pipeline/asteroids.py --sheet    # rebuild the QC sheet only

Output (godot/assets/hd2d/):
  rock_NN_l0 (192 px canvas, rock ~180 px across), rock_NN_l1 (96), rock_NN_l2 (48)
    _albedo  neutral warm-grey rock, AO in crevices, veins/crystals neutral light
    _normal  camera-space normal (no light is baked anywhere)
    _emit    black (the game makes veins/crystals/cracks glow from the mask)
    _mask    R = mineral vein / ore deposit coverage 0-1 (tint with the mineral colour)
             G = crystal coverage 0-1 (tint + faint glow)
             B = fracture order: a crack pixel with value v (0.2-1.0) is shown
                 once damage >= v; 0 = no crack. Cracks start as 2-3 through
                 lines (0.2-0.5), branch (0.42-0.85) and end as a dense fine
                 network (0.68-1.0). Same crack pattern at every LOD.
    .json    + "radius" (equal-area radius of the rock body in px),
               "radius_max" (furthest opaque px from the centre), "lod", "variant"
  rock_frag_00..07: small debris chips 10-24 px, albedo + normal.
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common  # noqa: E402
import kit_rocks as K  # noqa: E402
import bpy  # noqa: E402
import bmesh  # noqa: E402
import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402

LODS = ((0, 192, 1.0), (1, 96, 0.5), (2, 48, 0.25))
FIT = 0.475            # rock fits within FIT * canvas from the centre

ROCK = dict(base=(0.19, 0.16, 0.128), base2=(0.13, 0.115, 0.10),
            vein_col=(0.60, 0.58, 0.55), veins=0.6, vein_scale=1.5, vein_width=0.022,
            pockets=0.0, pocket_scale=3.0, strata=0.12, speckle=0.12)

VARIANTS = [
    # 0 lumpy potato
    dict(name="potato", body=dict(scale=(1.0, 0.78, 0.62), lump=0.24, lump_freq=1.1, cuts=5,
                                  cut_depth=(0.8, 0.94), chips=9, craters=((0.22, 0.10),)),
         crystals=2, nodules=2),
    # 1 elongated shard
    dict(name="shard", body=dict(scale=(1.0, 0.36, 0.34), lump=0.12, lump_freq=1.6, cuts=14,
                                 cut_depth=(0.6, 0.86), cut_hbias=0.6, chips=10, chip_r=(0.15, 0.35)),
         rot=0.5, crystals=1, crystal_size=0.8, nodules=0, mat=dict(veins=0.8, vein_scale=1.2)),
    # 2 angular blocky fractured
    dict(name="blocky", body=dict(scale=(0.95, 0.85, 0.7), lump=0.1, cuts=16, cut_depth=(0.62, 0.86),
                                  chips=16, chip_r=(0.3, 0.6), chip_d=(0.06, 0.16)),
         crystals=0, nodules=3, mat=dict(pockets=0.6)),
    # 3 cratered
    dict(name="cratered", body=dict(scale=(1.0, 0.92, 0.75), lump=0.14, cuts=3, chips=4,
                                    craters=((0.42, 0.24), (0.28, 0.18), (0.2, 0.14), (0.16, 0.12),
                                             (0.13, 0.1), (0.1, 0.08), (0.09, 0.07))),
         crystals=0, nodules=1, mat=dict(veins=0.35)),
    # 4 flattened slab
    dict(name="slab", body=dict(scale=(1.0, 0.82, 0.3), lump=0.15, cuts=9, cut_hbias=0.9,
                                top_cut=((0.05, 0.08, 1.0), 0.55), chips=12, chip_r=(0.25, 0.5),
                                chip_d=(0.03, 0.07)),
         crystals=1, crystal_size=0.7, nodules=1, mat=dict(veins=0.8, strata=0.25)),
    # 5 split / cleft
    dict(name="cleft", body=dict(scale=(1.0, 0.86, 0.66), lump=0.18, cuts=6, chips=8,
                                 cleft=dict(normal=(0.35, 1.0, 0.0), width=0.24, depth=0.62, gap=0.12,
                                            bend=0.15)),
         crystals=2, crystal_cleft=True, nodules=1),
    # 6 clustered rubble pile
    dict(name="rubble", rubble=6, crystals=1, crystal_size=0.6, nodules=1),
    # 7 crystal-heavy
    dict(name="crystal", body=dict(scale=(0.82, 0.76, 0.62), lump=0.18, cuts=7, chips=8),
         crystals=5, crystal_size=1.3, crystal_rim=0.3, nodules=0, mat=dict(veins=0.3)),
    # 8 metallic-rich
    dict(name="metallic", body=dict(scale=(1.0, 0.86, 0.66), lump=0.16, cuts=9, chips=10),
         crystals=0, nodules=4, nodule_size=0.8,
         mat=dict(base=(0.062, 0.062, 0.068), base2=(0.04, 0.042, 0.05), veins=1.4, vein_width=0.03,
                  vein_scale=2.0, pockets=1.0, pocket_scale=4.5, vein_col=(0.62, 0.62, 0.62))),
    # 9 icy
    dict(name="icy", body=dict(scale=(0.98, 0.84, 0.7), lump=0.1, cuts=11, cut_depth=(0.72, 0.9),
                               chips=4, rough=0.004,
                               facets=((16, (0.05, 0.12), 0.35), (30, (0.01, 0.03), 0.3))),
         crystals=2, crystal_size=1.0, nodules=0,
         mat=dict(base=(0.42, 0.46, 0.52), base2=(0.32, 0.37, 0.44), veins=0.25, speckle=0.05,
                  strata=0.06, vein_col=(0.7, 0.72, 0.75))),
]


def build_variant(i):
    spec = VARIANTS[i]
    rng = np.random.default_rng(1000 + i * 17)
    common.reset()
    root = common.empty("root")
    p = dict(ROCK, seed=float(i * 3.1 + 1))
    p.update(spec.get("mat", {}))
    rock = K.rock_material(f"rock_{i:02d}", p)
    cr = K.crystal_material("crystal") if i != 9 else K.crystal_material("crystal", (0.82, 0.88, 0.95))
    ore = K.crystal_material("ore", (0.72, 0.68, 0.62), mask=(1.0, 0.0, 0.0))
    bodies = []
    if spec.get("rubble"):
        n = spec["rubble"]
        for k in range(n):
            ang = k * 2 * math.pi / (n - 1) + rng.normal() * 0.3
            rad = 0 if k == 0 else rng.uniform(0.5, 0.64)
            s = rng.uniform(0.34, 0.44) if k else 0.5
            loc = (math.cos(ang) * rad, math.sin(ang) * rad, rng.uniform(-0.1, 0.05) if k else 0.05)
            bm, _ = K.body_verts(rng, scale=(s, s * rng.uniform(0.7, 0.95), s * 0.75), subdiv=6,
                                 lump=0.18, cuts=7, cut_depth=(0.66, 0.9), chips=5,
                                 chip_r=(0.15, 0.3), rough=0.02)
            bodies.append(K.body_obj(f"chunk{k}", bm, rock, loc))
    else:
        bm, _ = K.body_verts(rng, **spec["body"])
        bodies.append(K.body_obj("body", bm, rock))
    for b in bodies:
        b["body"] = True
        b.parent = root
    extra = []
    sites_used = []
    # crystals
    if spec.get("crystals"):
        bm = bmesh.new()
        layer = bm.verts.layers.float.new("h")
        cs = spec.get("crystal_size", 1.0)
        for c in range(spec["crystals"]):
            if spec.get("crystal_cleft"):
                b = bodies[0]
                P = np.array([v.co[:] for v in b.data.vertices])
                N = np.array([v.normal[:] for v in b.data.vertices])
                nc = K._unit(np.array(spec["body"]["cleft"]["normal"], dtype=float))
                s = np.abs(P @ nc)
                cand = np.where((s < 0.12) & (N[:, 2] > 0.2))[0]
                j = cand[np.argsort(-np.linalg.norm(P[cand, :2], axis=1))][rng.integers(0, len(cand) // 3)]
                j = rng.choice(cand) if c else j
                site = (P[j], N[j])
            else:
                b = bodies[rng.integers(len(bodies))]
                site = K.surface_sites(b, rng, 1, rim=spec.get("crystal_rim", 0.7),
                                       exclude=sites_used)[0]
            sites_used.append(site[0])
            K.crystal_cluster(bm, layer, site, rng, n=(4, 7), r=(0.065 * cs, 0.11 * cs),
                              L=(0.26 * cs, 0.48 * cs), outward=0.45)
        ob = common.mesh_obj("crystals", bm, cr)
        ob.parent = root
        extra.append(ob)
    if spec.get("nodules"):
        bm = bmesh.new()
        layer = bm.verts.layers.float.new("h")
        ns = spec.get("nodule_size", 1.0)
        for c in range(spec["nodules"]):
            b = bodies[rng.integers(len(bodies))]
            site = K.surface_sites(b, rng, 1, rim=0.0, zmin=0.5, exclude=sites_used)[0]
            sites_used.append(site[0])
            K.ore_nodules(bm, site, rng, r=(0.05 * ns, 0.095 * ns))
        for v in bm.verts:
            v[layer] = 0.6
        ob = common.mesh_obj("ore", bm, ore)
        ob.parent = root
        extra.append(ob)
    objs = bodies + extra
    unit_px = K.fit_root(root, objs, 1.0)
    root.rotation_euler = (0, 0, spec.get("rot", 0.0))
    return root, unit_px


def body_alpha(name):
    d = K.load_set(name)
    a = d["albedo"]
    rgb = np.round(a[..., :3] * 255).astype(int)
    ol = np.all(rgb == np.round(np.array(common.OUTLINE) * 255).astype(int), axis=-1)
    return (a[..., 3] > 0.5) & ~ol, d


def render_variant(i, lods=(0, 1, 2)):
    root, unit_px = build_variant(i)
    rng = np.random.default_rng(77 + i)
    paths = None
    for lod, size, f in LODS:
        if lod not in lods and lod != 0:
            continue
        name = f"rock_{i:02d}_l{lod}"
        for c in [o for o in bpy.data.objects if o.type == "CAMERA"]:
            bpy.data.objects.remove(c)
        s = unit_px * FIT * size
        root.scale = (s, s, s)
        K.AO["dist"] = 16.0 * f ** 0.6
        K.DETAIL["speckle"] = (1.0, 0.6, 0.25)[lod]
        if lod in lods:
            common.render_sprite(name, size, size, modes=("albedo", "normal", "emit", "mask"),
                                 quantize=48 if lod < 2 else 32)
        inside, d = body_alpha(name)
        if paths is None:      # crack pattern defined once, at LOD0
            paths = K.crack_paths(inside, rng)
        if lod not in lods:
            continue
        mask = d["mask"]
        b = K.raster_cracks(paths, inside.shape, f, inside, wide=(lod == 0))
        b[mask[..., 1] > 0.5] = 0.0
        mask[..., 2] = b
        common._save(mask, os.path.join(common.OUT, f"{name}_mask.png"))
        area_r = math.sqrt(inside.sum() / math.pi)
        ys, xs = np.nonzero(inside)
        rmax = float(np.hypot(xs + 0.5 - size / 2, ys + 0.5 - size / 2).max())
        jp = os.path.join(common.OUT, name + ".json")
        man = json.load(open(jp))
        man.update(radius=round(area_r, 2), radius_max=round(rmax, 2), lod=lod, variant=i,
                   kind=VARIANTS[i]["name"],
                   mask={"r": "vein", "g": "crystal", "b": "crack order (visible when damage >= v)"})
        json.dump(man, open(jp, "w"), indent=1)
    root.scale = (1, 1, 1)
    common.save_blend(f"rock_{i:02d}")


def render_frags():
    sizes = (10, 12, 14, 16, 18, 20, 22, 24)
    for k, size in enumerate(sizes):
        rng = np.random.default_rng(500 + k)
        common.reset()
        root = common.empty("root")
        p = dict(ROCK, seed=float(k), speckle=0.05, veins=0.5 if k % 3 == 0 else 0.0)
        rock = K.rock_material("frag", p)
        sc = (1.0, rng.uniform(0.5, 0.85), rng.uniform(0.4, 0.6))
        bm, _ = K.body_verts(rng, scale=sc, subdiv=4, lump=0.15, cuts=rng.integers(6, 10),
                             cut_depth=(0.55, 0.85), cut_hbias=0.3, chips=2, rough=0.0)
        b = K.body_obj("frag", bm, rock, voxel=0.03)
        b["body"] = True
        b.parent = root
        unit = K.fit_root(root, [b], 1.0)
        s = unit * size * 0.44
        root.scale = (s, s, s)
        root.rotation_euler = (0, 0, rng.uniform(0, math.pi))
        K.AO["dist"] = 2.0
        K.DETAIL["speckle"] = 0.2
        name = f"rock_frag_{k:02d}"
        common.render_sprite(name, size, size, modes=("albedo", "normal"), quantize=32)
        inside, _ = body_alpha(name)
        jp = os.path.join(common.OUT, name + ".json")
        man = json.load(open(jp))
        man.update(radius=round(math.sqrt(inside.sum() / math.pi), 2))
        json.dump(man, open(jp, "w"), indent=1)
        if k == len(sizes) - 1:
            root.scale = (1, 1, 1)
            common.save_blend("rock_frags")


# ------------------------------------------------------------------ QC sheet

TINTS = [("amber", (1.0, 0.6, 0.15)), ("teal", (0.2, 0.95, 0.85)),
         ("violet", (0.7, 0.35, 1.0)), ("copper", (0.95, 0.45, 0.25))]


def _up(img, k):
    im = Image.fromarray((img * 255).astype(np.uint8), "RGB")
    return np.asarray(im.resize((im.width * k, im.height * k), Image.NEAREST)).astype(np.float32) / 255


def build_sheet():
    cell = 192
    rows = []

    def row(cells, w=1920):
        if not cells:
            return
        r = np.zeros((max(c.shape[0] for c in cells), w, 3), np.float32) + (0.02, 0.03, 0.07)
        x = 0
        for c in cells:
            r[:c.shape[0], x:x + c.shape[1]] = c
            x += c.shape[1]
        rows.append(r)
    sets = {(i, l): K.load_set(f"rock_{i:02d}_l{l}") for i in range(10) for l in range(3)
            if os.path.exists(os.path.join(common.OUT, f"rock_{i:02d}_l{l}_albedo.png"))}
    have = sorted({i for i, _ in sets})
    # L0 at 2x, two rows of five
    for half in (have[:5], have[5:]):
        if half:
            row([_up(K.shade(sets[(i, 0)]), 2) for i in half])
    # L1 at 2x
    row([_up(K.shade(sets[(i, 1)]), 2) for i in have if (i, 1) in sets])
    # L2 at 2x and at 1x side by side
    row([np.concatenate([_up(K.shade(sets[(i, 2)]), 2),
                         np.pad(K.shade(sets[(i, 2)]), ((0, 48), (0, 0), (0, 0)))], 1)
         for i in have if (i, 2) in sets])
    # mineral tints on L0 at 1x
    row([K.shade(sets[(i, 0)], tint=TINTS[n % 4][1]) for n, i in enumerate(have)])
    row([K.shade(sets[(i, 0)], tint=TINTS[(n + 2) % 4][1]) for n, i in enumerate(have)])
    # cracks at damage 0.3 / 0.6 / 0.9 on three rocks
    pick = [have[j] for j in (0, len(have) // 2, len(have) - 1)] if len(have) >= 3 else have
    row([K.shade(sets[(i, 0)], tint=TINTS[0][1], damage=dmg) for i in pick for dmg in (0.3, 0.6, 0.9)])
    sheet = np.concatenate(rows, 0)
    os.makedirs(common.PREVIEW, exist_ok=True)
    p = os.path.join(common.PREVIEW, "rocks_sheet.png")
    Image.fromarray((sheet * 255).astype(np.uint8), "RGB").save(p)
    # fragments strip at 4x
    frs = [K.load_set(f"rock_frag_{k:02d}") for k in range(8)
           if os.path.exists(os.path.join(common.OUT, f"rock_frag_{k:02d}_albedo.png"))]
    if frs:
        cells = [_up(K.shade(d), 4) for d in frs]
        h = max(c.shape[0] for c in cells)
        strip = np.zeros((h, sum(c.shape[1] + 8 for c in cells), 3), np.float32) + (0.02, 0.03, 0.07)
        x = 0
        for c in cells:
            strip[:c.shape[0], x:x + c.shape[1]] = c
            x += c.shape[1] + 8
        Image.fromarray((strip * 255).astype(np.uint8), "RGB").save(
            os.path.join(common.PREVIEW, "rocks_frags.png"))
    return p


def main(argv):
    only = list(range(10))
    lods = (0, 1, 2)
    frags = True
    if "--sheet" in argv:
        print(build_sheet())
        return
    if "--only" in argv:
        only = [int(x) for x in argv[argv.index("--only") + 1].split(",")]
        frags = "--frags" in argv
    if "--lods" in argv:
        lods = tuple(int(x) for x in argv[argv.index("--lods") + 1].split(","))
    if "--no-frags" in argv:
        frags = False
    if "--frags-only" in argv:
        only = []
        frags = True
    for i in only:
        render_variant(i, lods)
        print("rock", i, "done", flush=True)
    if frags:
        render_frags()
    print(build_sheet())


if __name__ == "__main__":
    main(sys.argv[1:])
