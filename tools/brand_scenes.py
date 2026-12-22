#!/usr/bin/env python3
"""The three loading screen scenes, built from the game's own voxel models and
rendered with Blender into art/brand/renders/. tools/brand.py adds the sky,
fog, title and vignette.

    python3 tools/brand_scenes.py [belt] [camp] [maw] [words]

* belt  a Talon among ore-bearing asteroids
* camp  a Nomad set down at a campfire at sunset
* maw   a Skiff fleeing the Vharr mothership

camp also writes camp_d.png, how far away each pixel is, for the fog.
words renders the title in three colourings. Needs `pip install bpy scipy`.
"""

import math
import os
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
sys.path[:0] = [os.path.join(ROOT, "tools"), os.path.join(ROOT, "art", "voxel", "pipeline")]
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
import brand_render as B  # noqa: E402
import voxlib as V  # noqa: E402

RES = (1920, 1080)
cache = {}


def put(n, loc, yaw=0, s=1.0, rot=None):
    """a model standing on its foot at loc"""
    if n not in cache:
        g = V.read_vox(ROOT + "/art/voxel/source/vx_%s.vox" % n)
        g[g == 239] = 0
        ob = B.fast_mesh(g, n)
        f = B.fine("vx_" + n)
        ob.data.transform(Matrix.Translation((0, 0, g.shape[2] / 2)))
        cache[n] = (ob.data, f)
    else:
        ob = bpy.data.objects.new(n, cache[n][0])
        bpy.context.scene.collection.objects.link(ob)
    ob.scale = (s * cache[n][1],) * 3
    ob.location = loc
    r = rot or (0, 0, yaw)
    ob.rotation_euler = [math.radians(a) for a in r]
    bpy.context.view_layer.update()
    return ob


def world(c, s):
    b = bpy.context.scene.world.node_tree.nodes["Background"]
    b.inputs[0].default_value = (*c, 1)
    b.inputs[1].default_value = s


def depth(name, near, far):
    m = bpy.data.materials.new("depth")
    m.use_nodes = True
    nt = m.node_tree
    for x in list(nt.nodes):
        nt.nodes.remove(x)
    c = nt.nodes.new("ShaderNodeCameraData")
    r = nt.nodes.new("ShaderNodeMapRange")
    r.inputs[1].default_value = near
    r.inputs[2].default_value = far
    e = nt.nodes.new("ShaderNodeEmission")
    o = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(c.outputs["View Z Depth"], r.inputs[0])
    nt.links.new(r.outputs[0], e.inputs[0])
    nt.links.new(e.outputs[0], o.inputs[0])
    s = bpy.context.scene
    s.view_layers[0].material_override = m
    s.view_settings.view_transform = "Raw"
    s.view_settings.look = "None"
    s.cycles.samples = 4
    s.cycles.use_denoising = False
    s.render.filepath = os.path.join(B.OUT, "%s_d.png" % name)
    bpy.ops.render.render(write_still=True)


def ship(n, loc, rot, sc, trail, glow):
    s = B.load("vx_ship_" + n, loc=loc, rot=rot, scale=sc)
    B.engines(s, "vx_ship_" + n, trail, sc * 2, glow, 2.4)
    return s


def rock(n, loc, rot, scale):
    f = ROOT + "/art/voxel/source/vx_rock_0%d.vox" % n
    g = V.read_vox(f)
    g[(g == 241) | (g == 243)] = V.M["helix_cyan"]
    g[(g == 240) | (g == 242)] = V.M["teal2"]
    o = B.fast_mesh(g, "rock")
    o.location = loc
    o.rotation_euler = [math.radians(a) for a in rot]
    o.scale = (scale,) * 3


def belt():
    B.reset(RES, 48)
    world((0.02, 0.03, 0.06), 1)
    rng = np.random.default_rng(8)
    for l, r, s in (
        ((-46, 46, -22), (20, 30, 10), 0.30),
        ((58, 74, -30), (60, 20, 40), 0.34),
        ((-20, 120, -26), (10, 60, 5), 0.16),
        ((62, 130, 10), (40, 60, 5), 0.10),
    ):
        rock(rng.integers(10), l, r, s)
    for k in range(60):
        d = rng.uniform(120, 700)
        rock(
            rng.integers(4),
            (rng.uniform(-0.9, 0.9) * d, d, -d * 0.13 + rng.normal(0, 0.05) * d),
            tuple(rng.uniform(0, 360, 3)),
            rng.uniform(0.03, 0.13),
        )
    ship("talon", (4, 62, -5), (-26, 10, 214), 0.24, 34, (0.08, 0.5, 1))
    B.light_area((-30, 20, 40), (4, 74, -4), 30, 1.6e5, (1, 0.95, 0.9))
    B.light_sun((50, 0, 70), 6, (1, 0.86, 0.7), 2)
    B.light_sun((70, 0, -60), 0.5, (0.3, 0.5, 1), 20)
    B.camera((0, -40, 6), (0, 300, 0), lens=34)
    B.render("belt", {"glow": []}, glow=0.15)


def camp():
    B.reset(RES, 48)
    world((0.32, 0.22, 0.42), 0.8)
    rng = np.random.default_rng(5)
    # rolling voxel ground
    n = 300
    x = np.arange(n)
    h = (
        8
        + 3 * np.sin(x[:, None] * 0.035 + 1) * np.cos(x[None, :] * 0.03)
        + np.maximum(0, (x[None, :] - 150) * 0.10) * (1 + 0.5 * np.sin(x[:, None] * 0.05))
    )
    h = h.astype(int)
    z = np.arange(40)
    g = np.zeros((n, n, 40), np.uint8)
    top = z[None, None] < h[..., None]
    g[top] = V.M["ter_dirt"]
    t = z[None, None] == h[..., None] - 1
    no = rng.random((n, n))
    pick = np.where(no < 0.45, V.M["pine1"], np.where(no < 0.8, V.M["leaf2"], V.M["ter_grass3"])).astype(np.uint8)
    g[t] = np.broadcast_to(pick[..., None], g.shape)[t]
    B.fast_mesh(g, "ground").location = (0, 170, 0)
    H = lambda X, Y: h[int(np.clip(X + 150, 0, n - 1)), int(np.clip(Y - 20, 0, n - 1))] - 20

    def on(k, X, Y, yaw=0, s=0.5):
        return put(k, (X, Y, H(X, Y) - 0.5), yaw, s)

    for k in range(70):
        X = rng.uniform(-145, 145)
        Y = rng.uniform(110, 310)
        if abs(X - 5) < 45 and Y < 170:
            continue
        on(rng.choice(["fl_lumen", "fl_willow", "fl_bamboo", "fl_snowpine", "fl_birch", "fl_lumen"]), X, Y, 0, rng.uniform(0.45, 0.8))
    for X, Y, s in ((-62, 62, 0.7), (-78, 80, 0.8), (74, 66, 0.75), (60, 50, 0.4), (-46, 48, 0.35)):
        on("fl_lumen", X, Y, 0, s)
    for k in range(230):
        on(
            rng.choice(["ter_grass", "ter_bush", "ter_grass", "fl_birch"] if k % 9 == 0 else ["ter_grass", "ter_bush"]),
            rng.uniform(-90, 90),
            rng.uniform(42, 150),
            0,
            rng.uniform(0.12, 0.2),
        )
    s = B.load("vx_ship_nomad", loc=(8, 108, H(8, 108) + 8), rot=(0, 0, 205), scale=0.34)
    for X, Y, yaw in ((-52, 120, 200), (-66, 128, 160), (-44, 134, 190)):
        on("an_loper", X, Y, yaw, 0.22)
    [on("at_chair_e", -54, 104, 0, 0.26), on("at_chair_w", -34, 104, 0, 0.26), on("ter_lamp", -60, 112, 0, 0.3)]
    for k in range(3):
        on("int_clut_crates", 50 + k * 6, 104 + k * 3, 20 * k, 0.2)
    B.load("vx_fx_blast_6", loc=(-44, 104, H(-44, 104) + 2.6), scale=0.13)
    B.light_point((-44, 99, H(-44, 104) + 6), 8000, (1, 0.42, 0.12), 1.5)
    for a in range(6):
        on("ter_boulder_0", -44 + 4.8 * math.cos(a), 104 + 4.8 * math.sin(a), 0, 0.07)
    for X in (-14, 8, 28):
        B.light_point((X, 98, H(8, 108) + 2), 1800, (0.3, 0.9, 1), 1)
    B.light_sun((66, 0, 140), 5.5, (1, 0.55, 0.42), 3)
    B.light_sun((40, 0, -30), 2.0, (0.55, 0.55, 1), 30)
    B.camera((-4, 8, 15), (-2, 130, 13), lens=30)
    B.render("camp", {"glow": [B.to_px((-44, 99, H(-44, 104) + 4))]}, glow=0.3)
    depth("camp", 90, 330)


def maw():
    """The whole mothership has to fit between the title and the progress bar:
    its jaws end at about y 900 of 1080."""
    B.reset(RES, 48)
    world((0.05, 0.01, 0.02), 1)
    B.mothership("vharr", (0, 470, 26), (0, 24, -90), 0.62)
    ship("skiff", (-2, -168, 24), (0, 16, -78), 0.14, 16, (0.08, 0.5, 1))
    for l, r in (((-30, -70, 42), (-10, 10, -88)), ((34, -50, 34), (-10, -10, -96)), ((-62, 40, 22), (0, 0, -90))):
        s = B.load("vx_vharr_interceptor", loc=l, rot=r, scale=0.2)
        B.engines(s, "vx_vharr_interceptor", 14, 0.5, (1, 0.08, 0.12), 2.4)
        f = (s.matrix_world.to_3x3() @ Vector((1, 0, 0))).normalized()
        for j in (18, 40):
            B.bolt(s.location + f * j, f, 7, 0.35, (1, 0.06, 0.1), 6)
    B.light_sun((60, 0, 60), 3.5, (1, 0.4, 0.35), 4)
    B.light_sun((50, 0, -50), 1.4, (0.5, 0.6, 1), 8)
    B.light_area((-20, -200, 66), (-2, -158, 27), 20, 5e4, (0.9, 0.95, 1))
    B.light_point((10, 330, 30), 1.2e6, (1, 0.06, 0.08), 20)
    B.camera((0, -230, 40), (0, -130, 32.7), lens=25)
    B.render("maw", {"glow": [B.to_px((10, 330, 30))]}, glow=0.6)


def word(name, face, face2, edge, sub, key):
    B.reset((1400, 700), 48)
    m, sb, g = B.word_grid(30, 14)
    a = m | sb
    M = V.M
    from scipy.ndimage import binary_dilation as bd

    back = bd(a, iterations=2)
    g[back, 0:4] = M["gunmetal2"]
    g[a, 4:14] = M[face2]
    g[a, 13] = M[face]
    e = back & ~bd(a, iterations=1)
    g[e, 3] = M[edge]
    g[sb, 4:14] = M[sub]
    ob = B.fast_mesh(g, "w")
    ob.rotation_euler = (math.radians(90), 0, 0)
    sx = g.shape[0]
    B.light_area((-sx * 0.4, -sx * 0.9, sx * 0.6), (0, 0, 0), sx * 0.8, 9e5, key)
    B.light_area((sx * 0.6, sx * 0.5, sx * 0.2), (0, 0, 0), sx * 0.5, 4e5, (0.45, 0.65, 1))
    span = sx * 1.08
    d = span / (2 * math.tan(math.atan(36 / 140)))
    B.camera((-d * 0.06, -d, -d * 0.1), (0, 0, 0), lens=70)
    B.render("title_" + name, glow=0.3)


def words():
    word("ice", "helix_white", "helix_white2", "cyan", "helix_cyan", (1, 1, 1))
    word("warm", "atlas_cream", "atlas_cream2", "window", "fabric_sage", (1, 0.95, 0.88))
    word("red", "helix_white", "steel", "red_glow", "red", (1, 0.95, 0.95))


SCENES = {"belt": belt, "camp": camp, "maw": maw, "words": words}

if __name__ == "__main__":
    for k in [a for a in sys.argv[1:] if not a.startswith("--")] or list(SCENES):
        cache.clear()
        SCENES[k]()
