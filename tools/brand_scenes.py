#!/usr/bin/env python3
"""The loading screen scenes, built from the game's own voxel models and
rendered with Blender into art/brand/renders/. tools/brand.py adds the sky,
fog, shafts of light, title and vignette; tools/brand_cast.py stands the
people, animals, giants and ships in them.

    python3 tools/brand_scenes.py [camp] [belt] [maw] [kraken] [street] [worm]
        [leviathan] [festival] [hangar] [table] [words] [--quick]

* camp    a crew in armour round a fire at sunset, their Sirocco behind them
* belt    the Bride and a shoal of silkfins among the asteroids, a Katar beside her
* maw     a Scythe and her wing running from the Vharr mothership
* kraken  four against the Ice kraken under the northern lights
* street  a crew in armour walking a capital's high street at night
* worm    the Great worm out of the dunes at noon, a crew and their mech under it
* leviathan  the Nebula leviathan out of its sea of cloud, three ships before it
* festival  two contractors at a festival with the Oruun and Thessil
* hangar  a crew and their robots getting a Cruiser ready
* table   a game of Broadside at home

All but maw and table also write <name>_d.png, how far away each pixel is, for the fog. words
renders the title in its colourings. The giants' poses are in art/brand/poses/;
to take another, set GAME to an imported copy of godot/ and have `godot` on the
path. Needs `pip install bpy scipy`.
"""

import math
import os
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
sys.path[:0] = [os.path.join(ROOT, "tools"), os.path.join(ROOT, "art", "voxel", "pipeline")]
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Vector  # noqa: E402
import brand_render as B  # noqa: E402
import brand_cast as C  # noqa: E402
import voxlib as V  # noqa: E402

RES = (1920, 1080)              # a wide phone shows only the top 880: keep what matters above y 800
BLUE = (0.08, 0.5, 1)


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


def shot(name, spots, glow, near=0, far=0):
    """Renders the scene and, given how near and far it goes, its depth. spots: what burns, for the pulse the
    game draws over it. Lamps light the scene but are not seen themselves."""
    for o in bpy.data.objects:
        if o.type == "LIGHT":
            o.visible_camera = False
    B.render(name, {"glow": [B.to_px(p) for p in spots]}, glow=glow)
    if far:
        depth(name, near, far)


def dim(name, k):
    """A model's own glow turned down: the camera is closer than the game's."""
    for m in C.model_mesh(name).materials:
        m.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value *= k


def rock(n, loc, rot, scale, vein=("helix_cyan", "teal2")):
    """An asteroid, its veins and crystals in two colours."""
    def tint(g):
        g[(g == 241) | (g == 243)] = V.M[vein[0]]
        g[(g == 240) | (g == 242)] = V.M[vein[1]]
        return g
    o = C.model("rock_0%d" % n, tint)
    o.location = loc
    o.rotation_euler = [math.radians(a) for a in rot]
    o.scale = (scale,) * 3


def land(h, top, under, step, y0, seed=5, book=None):
    """Voxel ground from a height map h[x, y], its cells `step` wide, its near
    edge at y0. top: {material: share}, from a book of voxlib.py if given. Returns the height at a spot."""
    rng = np.random.default_rng(seed)
    nx, ny = h.shape
    base = int(h.min()) - 3
    hh = h.astype(int) - base
    z = np.arange(hh.max() + 1)
    g = np.zeros((nx, ny, len(z)), np.uint8)
    g[z[None, None] < hh[..., None]] = V.M[under]
    names, share = list(top), np.cumsum(list(top.values()))
    # patches of a few cells, broken up at their edges
    n = rng.random((nx // 5 + 2, ny // 5 + 2)).repeat(5, 0).repeat(5, 1)[:nx, :ny] * 0.55 + rng.random((nx, ny)) * 0.45
    n = n.argsort(axis=None).argsort().reshape(n.shape) / n.size * share[-1]
    pick = np.array([V.M[k] for k in names], np.uint8)[np.searchsorted(share, n).clip(0, len(names) - 1)]
    t = z[None, None] == hh[..., None] - 1
    g[t] = np.broadcast_to(pick[..., None], g.shape)[t]
    ob = B.fast_mesh(g, "land")
    if book:
        C.paint(ob, book)
    for m in ob.data.materials:             # no glare towards a low sun
        m.node_tree.nodes["Principled BSDF"].inputs["IOR"].default_value = 1.0
    ob.scale = (step,) * 3
    ob.location = (0, y0 + ny * step / 2, (base + len(z) / 2) * step)

    def at(x, y):
        i, j = int(np.clip(x / step + nx / 2, 0, nx - 1)), int(np.clip((y - y0) / step, 0, ny - 1))
        return float(int(h[i, j])) * step
    return at


def grid(nx, ny, step, y0):
    return (np.arange(nx)[:, None] - nx / 2) * step, np.arange(ny)[None, :] * step + y0


def plates(size, at, rot, mats, cell, step=0.5, seam=None, rough=None, seed=3):
    """A floor or a wall of plates about its own middle, a seam sunk round
    each: size in units, cell the plate in cells (wide, deep)."""
    rng = np.random.default_rng(seed)
    nx, ny = int(size[0] / step), int(size[1] / step)
    cx, cy = cell
    pick = rng.integers(0, len(mats), (nx // cx + 2, ny // cy + 2)).repeat(cx, 0).repeat(cy, 1)[:nx, :ny]
    g = np.zeros((nx, ny, 2), np.uint8)
    g[..., 0] = V.M[seam or mats[0]]
    g[..., 1] = np.array([V.M[m] for m in mats], np.uint8)[pick]
    g[::cx, :, 1] = 0
    g[:, ::cy, 1] = 0
    ob = B.fast_mesh(g, "plates")
    ob.scale = (step,) * 3
    ob.location = at
    ob.rotation_euler = [math.radians(a) for a in rot]
    for m in ob.data.materials:
        if rough is not None:
            m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = rough
    return ob


def camp():
    B.reset(RES, 64)
    world((0.32, 0.22, 0.42), 0.55)
    rng = np.random.default_rng(5)
    x, y = grid(560, 520, 0.5, -34)
    far = np.clip((y - 40) / 60, 0, 1)
    h = 1.6 * np.sin(x * 0.045 + 1) * np.cos(y * 0.04) * (0.4 + far) + np.maximum(0, y - 95) * 0.09 * (1 + 0.5 * np.sin(x * 0.05))
    at = land(h / 0.5, {"pine1": 0.45, "leaf2": 0.3, "ter_grass3": 0.25}, "ter_dirt", 0.5, -34)

    def on(k, X, Y, yaw=0, high=None, scale=1.0, sink=0.3):
        return C.prop(k, (X, Y, at(X, Y)), yaw, high, scale, sink)

    # the wood behind, open where the sun goes down
    for _ in range(95):
        X, Y = rng.uniform(-125, 125), rng.uniform(80, 215)
        if abs(X + 22) < 13 + (Y - 80) * 0.10 or (-5 < X < 76 and Y < 112):
            continue
        on(rng.choice(["fl_lumen", "fl_willow", "fl_broad", "fl_snowpine", "fl_birch", "fl_lumen"]), X, Y, rng.integers(4) * 90, rng.uniform(22, 40))
    for X, Y, hi, k in ((-66, 58, 46, "fl_willow"), (76, 62, 44, "fl_willow"), (60, 26, 30, "fl_lumen")):
        on(k, X, Y, 90, hi)
    for _ in range(380):
        X, Y = rng.uniform(-80, 80), rng.uniform(-10, 120)
        if np.hypot(X + 8, Y - 20) < 16 or (Y < 12 and -26 < X < 8):
            continue
        on(rng.choice(["fl_c_tuft", "fl_c_petals", "fl_tallgrass", "fl_fern", "fl_c_clover", "ter_bush"]), X, Y, rng.integers(4) * 90, rng.uniform(1.0, 2.6))
    C.craft("sirocco", (35, 72, at(35, 72) + 9), (0, 0, 208), 48)
    for X in (22, 34, 46):
        B.light_point((X, 62, at(33, 74) + 2), 1500, (0.3, 0.9, 1), 1)
    # the herd comes down to look
    for k, X, Y, yaw, hi in (("an_antler", -26, 66, -40, 9.5), ("an_antler_e", -34, 74, 30, 7), ("an_antler", -17, 84, -65, 9), ("an_loper", -10, 100, -30, 13),
                             ("an_woolback", -40, 88, 40, 8), ("an_antler", -28, 98, 50, 8.5)):
        on(k, X, Y, yaw, hi)
    on("an_dog", 1.5, 15.5, -70, 3.6)
    # the fire, and who is round it
    fx, fy = -8.0, 20.0
    f = at(fx, fy)
    for a, k in ((0, 0), (120, 2), (240, 1)):
        C.prop("wo_hearth_fire_%d" % k, (fx + 0.7 * math.cos(math.radians(a)), fy + 0.7 * math.sin(math.radians(a)), f + 0.3), a, 5.2 - k * 0.8)
        dim("wo_hearth_fire_%d" % k, 0.3)
    for a in range(9):
        C.prop("ter_boulder_0", (fx + 2.9 * math.cos(a * 0.7), fy + 2.9 * math.sin(a * 0.7), f), a * 50, 1.2, sink=0.3)
    B.light_point((fx, fy - 1.5, f + 4), 3200, (1, 0.42, 0.12), 1.2)
    B.light_point((fx, fy + 1.5, f + 7), 700, (1, 0.42, 0.12), 1.2)
    C.armoured("stilt", (-21.5, 21, at(-21, 21)), 42, 11)
    C.armoured("oni", (-15, 27, at(-15, 27)), 16, 11)
    C.armoured("aegis", (-1.5, 27.5, at(-1, 27)), -20, 11)
    C.prop("int_clut_crates", (7, 22.5, at(7, 22)), 20, 3.4)
    C.armoured("vector", (6.3, 21.5, at(6, 21) + 1.2), -40, 11, legs="sit", arms="sit")
    # sundown behind the trees, the sky's own blue from the front
    B.light_sun((80, 0, 190), 4.2, (1, 0.50, 0.30), 2)
    B.light_sun((48, 0, -34), 1.5, (0.62, 0.55, 1), 30)
    B.camera((0, -24, 12), (1.5, 60, 4.6), lens=24)
    shot("camp", [(fx, fy, f + 2.6)], 0.45, 40, 230)


def belt():
    B.reset(RES, 64)
    world((0.05, 0.04, 0.11), 1)
    rng = np.random.default_rng(8)
    veil = ("neon_violet", "umbra_violet")
    for n, l, r, s in ((3, (-46, 40, -24), (20, 30, 10), 0.26), (1, (66, 66, -34), (60, 20, 40), 0.30), (6, (-32, 128, -30), (10, 60, 5), 0.14), (2, (78, 150, 34), (40, 60, 5), 0.13)):
        rock(n, l, r, s, veil)
    for _ in range(64):
        d = rng.uniform(130, 700)
        rock(rng.integers(6), (rng.uniform(-0.9, 0.9) * d, d, -d * 0.12 + rng.normal(0, 0.06) * d), tuple(rng.uniform(0, 360, 3)), rng.uniform(0.03, 0.12), veil)
    C.fish("bride", (17, 104, -4), (-50, 4, 190), 86, 12)
    for l, r, s, b in (((-44, 92, -7), (-50, 0, 200), 14, 12), ((-33, 100, -19), (-55, 4, 190), 13, -14), ((-60, 112, 5), (-48, 0, 205), 12, -10), ((-17, 90, -23), (-50, 0, 196), 13, 14),
                       ((-60, 98, -18), (-52, 0, 196), 12, 12)):
        C.fish("silkfin", l, r, s, b)
    C.craft("katar", (15, 62, -17.5), (-40, 8, 197), 19, 26, BLUE)
    B.light_area((-60, 10, 60), (10, 100, -4), 30, 2.6e5, (1, 0.93, 0.82))
    B.light_sun((62, 0, 208), 5.5, (1, 0.72, 0.5), 2)
    B.light_sun((70, 0, -50), 0.7, (0.45, 0.4, 1), 20)
    B.camera((0, -40, 6), (0, 300, -24), lens=29)
    shot("belt", [], 0.35, 60, 700)


def maw():
    """The whole mothership has to fit between the title and the progress bar:
    its jaws end at about y 900 of 1080."""
    B.reset(RES, 64)
    world((0.05, 0.01, 0.02), 1)
    B.mothership("vharr", (0, 470, 22), (0, 24, -90), 0.60)
    C.craft("scythe", (-1, -170, 24.5), (0, 20, -82), 13, 15, (1, 0.45, 0.12))
    for k, l, r in (("sirocco", (-17, -150, 23), (18, 20, -72)), ("glaive", (15, -140, 27), (-18, 20, -100))):
        C.craft(k, l, r, 11, 13, BLUE)
    for l, r in (((-34, -70, 46), (-10, 10, -78)), ((37, -60, 40), (-10, -10, -100)), ((-66, 20, 34), (0, 0, -80)), ((62, 10, 50), (0, 0, -104)), ((-20, 40, 56), (0, 10, -86)), ((26, 60, 60), (0, 10, -95))):
        s = C.craft("vharr_interceptor", l, r, 11, 13, (1, 0.08, 0.12))
        f = (s.matrix_world.to_3x3() @ Vector((1, 0, 0))).normalized()
        for j in (16, 34):
            B.bolt(s.location + f * j, f, 7, 0.32, (1, 0.06, 0.1), 6)
    B.blast(3, (-47, 40, 40), 0.30, (20, 40, 0))
    B.blast(5, (54, 90, 50), 0.34, (60, 10, 30))
    B.light_sun((60, 0, 60), 3.5, (1, 0.4, 0.35), 4)
    B.light_sun((50, 0, -50), 1.4, (0.5, 0.6, 1), 8)
    B.light_sun((112, 0, 180), 3.0, (1, 0.35, 0.2), 4)
    B.light_area((-20, -205, 66), (-2, -165, 26), 20, 5e4, (1, 0.95, 0.9))
    B.light_point((10, 330, 30), 1.2e6, (1, 0.06, 0.08), 20)
    B.camera((0, -230, 40), (0, -130, 32.7), lens=25)
    shot("maw", [(10, 330, 30)], 0.6)


def kraken():
    B.reset(RES, 64)
    world((0.10, 0.20, 0.26), 0.6)
    rng = np.random.default_rng(3)
    x, y = grid(620, 460, 0.5, -30)
    shore = 24 + 5 * np.sin(x * 0.09) + 3 * np.sin(x * 0.23 + 1)
    h = np.where(y < shore, 1.5 + 0.8 * np.sin(x * 0.14) * np.cos(y * 0.2), -2.0)
    crags = np.maximum(0, np.abs(x) - 62 - 10 * np.sin(y * 0.06)) * 0.9 + np.maximum(0, y - 150) * 0.35
    h = np.maximum(h, crags * (0.8 + 0.4 * np.sin(x * 0.2 + y * 0.13)) - 2)
    at = land(h / 0.5, {"ice_top": 0.62, "ice_white": 0.38}, "ice_blue", 0.5, -30, book="kraken")
    # the lake, broken round the arms
    bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 100, -0.8))
    lake = bpy.context.active_object
    lake.scale = (320, 260, 1)
    m = bpy.data.materials.new("lake")
    m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (0.004, 0.03, 0.05, 1)
    p.inputs["Roughness"].default_value = 0.12
    lake.data.materials.append(m)
    for _ in range(80):
        X, Y = rng.uniform(-70, 70), rng.uniform(26, 150)
        C.prop("gb_krak_floe_%d" % rng.integers(2), (X, Y, -1.1), rng.uniform(0, 360), scale=rng.uniform(0.10, 0.22))
    k = 0.235
    C.beast("krak", "rise", (17, 86, -4), -10, k)
    for X, Y, yaw, pose, size in ((57, 78, -45, "rear", k), (44, 118, -20, "up", k), (-33, 112, 30, "up", 0.14), (-12, 128, 10, "up", 0.15), (-52, 96, 45, "rear", 0.15)):
        C.beast("krak", pose, (X, Y, -3), yaw, size)
    for s, X, Y, yaw, gun in (("kraken", -17.5, 11, 160, "frostline"), ("warbrand", -8, 7, 172, "dragonmouth"), ("praetor", 2.5, 8.5, 190, "goliath"), ("stag", 13, 12, 204, "longbow")):
        C.armoured(s, (X, Y, at(X, Y)), yaw, 10.5, arms="rifle", gun=gun)
    for _ in range(46):
        X, Y = rng.uniform(-60, 60), rng.uniform(-4, 22)
        if abs(X) < 25 and Y < 18:
            continue
        C.prop(rng.choice(["fl_shards", "fl_crystal", "fl_c_frost", "ter_boulder_0"]), (X, Y, at(X, Y)), rng.uniform(0, 360), rng.uniform(1.5, 6), sink=0.4)
    B.light_sun((58, 0, 158), 3.2, (0.35, 1, 0.75), 6)
    B.light_sun((55, 0, -35), 1.3, (0.6, 0.75, 1), 10)
    B.light_area((-26, -34, 26), (-2, 9, 5), 14, 3e4, (1, 0.84, 0.66))
    B.light_point((14, 58, 20), 5e4, (0.2, 0.9, 1), 6)
    B.camera((1, -31, 9.0), (1, 60, 6.9), lens=24)
    shot("kraken", [], 0.4, 40, 200)


def street():
    B.reset(RES, 64)
    world((0.10, 0.06, 0.20), 0.45)
    rng = np.random.default_rng(12)
    # wet paving: every plate a little rougher or smoother than the next
    g = np.zeros((300, 400, 2), np.uint8)
    pl = rng.random((38, 50)).repeat(8, 0).repeat(8, 1)[:300, :400]
    g[..., 0] = V.M["gunmetal2"]
    g[..., 1] = np.where(pl < 0.5, V.M["gunmetal2"], V.M["umbra_black"])
    g[::8, :, 1] = 0
    g[:, ::8, 1] = 0
    ob = B.fast_mesh(g, "paving")
    ob.scale = (0.5,) * 3
    ob.location = (0, 70, -0.5)
    for m in ob.data.materials:
        p = m.node_tree.nodes["Principled BSDF"]
        p.inputs["Roughness"].default_value = 0.16
        p.inputs["Metallic"].default_value = 0.35
    signs = ["shop_noodles", "shop_guns", "shop_bar", "shop_bots", "food_lantern_crab", "shop_armour", "gun_maw", "ship_aurelia", "food_hotpot", "shop_paint", "ship_kestrel", "food_ribs", "shop_grill", "gun_verdict", "ship_mistral"]
    n = 0
    for side in (-1, 1):
        y = 6.0
        while y < 190:
            v = rng.integers(1, 7)
            nm = "cb_block_neon" + ("" if v == 1 else "_v%d" % v)
            hi = rng.uniform(34, 52)
            C.prop(nm, (side * (39 + rng.uniform(0, 3)), y, 0), 90 - 90 * side, hi)
            for z in (13, 25) if y > 40 else (13,):         # none so near that it runs into the title
                s = signs[(n + (7 if side > 0 else 0)) % len(signs)]
                n += 1
                C.prop("as_tube_" + s, (side * 23.5, y + rng.uniform(-4, 4), z + rng.uniform(-1, 2)), 90 - side * 42, rng.uniform(8, 11))
                B.light_point((side * 19, y, z + 3), 900, [(1, 0.25, 0.6), (0.15, 0.8, 1), (1, 0.55, 0.15), (0.5, 0.3, 1)][n % 4], 2)
            y += 27
    for k in range(12):
        C.prop("city_tower_%d" % (k % 8), ((k - 5.5) * 24, 225 + rng.uniform(0, 40), 0), 0, rng.uniform(60, 120))
    for X, Y, yaw in ((-20, 30, 150), (20, 40, 30), (-20, 66, 150), (20, 82, 30)):
        C.prop("city_stall", (X, Y, 0), yaw, 9)
    for X, Y in ((-15, 44), (15, 54), (-15, 92), (15, 100)):
        C.prop("city_neonpost", (X, Y, 0), 0, 12)
    for s, X, Y, yaw, legs in (("ronin", -16.5, 15, 14, "walk0"), ("kestrel", -8.4, 9.5, 8, "walk1"), ("warden", 0, 5, 0, "walk0"), ("foxfire", 8.4, 9.5, -8, "walk1"), ("colossus", 17, 15, -14, "walk0")):
        C.armoured(s, (X, Y, 0), yaw, 11, legs=legs, arms=legs)
    C.craft("strix", (-9, 150, 47), (-12, -4, 205), 30, 26, (0.6, 0.35, 1))
    B.light_area((-18, -26, 26), (0, 9, 6), 12, 2.6e4, (1, 0.88, 0.8))
    B.light_area((-28, 32, 22), (0, 9, 6), 10, 5e4, (1, 0.2, 0.6))
    B.light_area((28, 32, 22), (0, 9, 6), 10, 5e4, (0.1, 0.75, 1))
    for y in (30, 62, 94, 126):
        B.light_point((0, y, 16), 3e3, (1, 0.35, 0.75) if y % 4 else (0.25, 0.7, 1), 3)
    B.camera((0, -33, 6.2), (0, 40, 8.0), lens=24)
    shot("street", [], 0.8, 40, 260)


def worm():
    """The Great worm out of the dunes at noon, a crew and their mech under it."""
    B.reset(RES, 64)
    world((0.45, 0.62, 0.80), 0.75)
    rng = np.random.default_rng(6)
    x, y = grid(700, 560, 0.5, -34)
    far = np.clip((y - 30) / 90, 0, 1)
    ridge = np.abs(np.sin(x * 0.026 + y * 0.018 + 0.7 * np.sin(y * 0.03)))
    h = (1 - ridge) * (1.5 + 13 * far) + 0.5 * np.sin(x * 0.4 + 2 * np.sin(y * 0.12)) * 0.5
    d = np.hypot(x + 30, (y - 92))
    h = h * np.clip((d - 14) / 26, 0.15, 1) + 6 * np.exp(-((d - 19) / 7) ** 2) - 7 * np.exp(-(d / 14) ** 2)
    at = land(h / 0.5, {"ter_sand": 0.8, "fabric_oat": 0.2}, "ter_dust", 0.5, -34)
    C.beast("worm", "rear", (-30, 92, -3), 88, 0.132)
    for a in range(26):             # what it threw up as it came
        t, r = rng.uniform(0, 6.28), rng.uniform(15, 30)
        X, Y = -30 + r * math.cos(t), 92 + r * math.sin(t)
        C.prop("ter_boulder_0", (X, Y, at(X, Y) + rng.uniform(0, 1) ** 3 * 16), rng.uniform(0, 360), rng.uniform(1.2, 4.5), sink=0.4)
    C.prop("veh_mech", (35, 38, at(35, 38)), -28, 23)
    C.armoured("bastion", (35, 38, at(35, 38) + 12.5), -28, 9)
    for s, X, Y, yaw, legs, arms, gun in (("greatworm", -15.5, 16, -112, "idle", "rifle", "goliath"), ("bulwark", -4.5, 9, 6, "walk0", "low", "frostline"),
                                          ("tiburon", 6.5, 12, -8, "walk1", "low", "dragonmouth"), ("cobra", 17.5, 16, -48, "idle", "rifle", "longbow")):
        C.armoured(s, (X, Y, at(X, Y)), yaw, 10.5, legs=legs, arms=arms, gun=gun)
    for _ in range(60):
        X, Y = rng.uniform(-80, 80), rng.uniform(-8, 130)
        if (abs(X) < 38 and Y < 30) or np.hypot(X + 30, Y - 92) < 34:
            continue
        C.prop(rng.choice(["fl_cactus", "ter_boulder_0", "fl_tallgrass", "ter_boulder_0"]), (X, Y, at(X, Y)), rng.integers(4) * 90, rng.uniform(2, 7), sink=0.4)
    B.light_sun((52, 0, -58), 4.6, (1, 0.90, 0.72), 1)
    B.light_area((20, -34, 24), (6, 10, 5), 14, 1.4e4, (1, 0.9, 0.75))
    B.camera((2, -32, 8.0), (-1, 60, 11.2), lens=24)
    shot("worm", [], 0.3, 40, 230)


def leviathan():
    """The Nebula leviathan out of its sea of cloud, a Mistral and her wing in front of it."""
    B.reset(RES, 64)
    world((0.20, 0.12, 0.34), 0.6)
    x, y = grid(520, 520, 1.0, -30)
    h = sum(a * np.sin(x * u + p) * np.cos(y * v + q) for a, u, v, p, q in ((5, 0.045, 0.05, 0, 1), (3.5, 0.10, 0.08, 2, 0), (2, 0.19, 0.21, 1, 3)))
    h = np.abs(h) * 1.3 + np.maximum(0, y - 200) * 0.10 - 24
    land(h, {"oru_lilac": 0.72, "oru_lilac2": 0.28}, "oru_lilac2", 1.0, -30, seed=9)
    k = 0.135
    C.beast("levi", "breach", (34, 118, 0), -34, k)
    C.craft("mistral", (-13, 44, 1), (-24, -14, 28), 19, 22, BLUE)
    for key, l, r in (("sirocco", (-36, 62, 7), (-30, -10, 24)), ("cruiser", (9, 40, -5), (-20, -12, 34))):
        C.craft(key, l, r, 12, 14, BLUE)
    for l, r, s, b in (((-62, 120, -4), (-50, 0, 20), 13, 10), ((-74, 130, 6), (-50, 0, 28), 11, -10), ((-50, 136, 0), (-52, 0, 15), 12, 8)):
        C.fish("silkfin", l, r, s, b)
    B.light_sun((64, 0, 150), 4.5, (1, 0.62, 0.45), 2)
    B.light_sun((48, 0, -30), 2.0, (0.70, 0.72, 1), 12)
    B.light_area((-30, -10, 40), (-8, 44, 0), 24, 5e4, (1, 0.95, 0.9))
    B.camera((0, -40, 9), (0, 80, 9), lens=26)
    shot("leviathan", [], 0.45, 60, 330)


def festival():
    """Song Night and the Bloom at once: Oruun and Thessil round the bell tree, two contractors among them."""
    B.reset(RES, 64)
    world((0.16, 0.10, 0.30), 0.5)
    plates((260, 240), (0, 80, -0.5), (0, 0, 0), ("oru_plum", "oru_plum2", "oru_indigo", "oru_plum"), (20, 20), seam="oru_plum3", rough=0.35, seed=2)
    k = 11 / 26
    tx, ty = 26, 74
    C.strips("fest_or_dais", 3, (tx, ty, 0), k)
    C.strips("fest_or_tree", 4, (tx, ty + 1, 2), k * 1.05)
    C.strips("fest_th_bloom3", 3, (-33, 96, 0), k * 1.1)
    for X, Y, m, yaw in ((-47, 50, "fest_th_stall", 125), (-40, 24, "fest_th_stall", 125), (55, 34, "fest_or_stall", 40), (68, 70, "fest_or_stall", 60), (-66, 82, "fest_th_stall", 120)):
        C.prop(m, (X, Y, 0), yaw, 17)
    for X, Y in ((-24, 40), (46, 24), (-16, 72), (58, 98), (4, 104)):
        C.prop("fest_lamp", (X, Y, 0), 0, 14)
        B.light_point((X, Y - 2, 14), 1100, (1, 0.74, 0.42), 1.5)
    for X, Y, m, hi in ((-29, 30, "fest_th_bed", 5), (-22, 56, "fest_th_bed_v2", 5), (38, 20, "fest_bloom", 5), (-34, 13, "fest_pot", 7), (44, 13, "fest_th_bed_v3", 4)):
        C.prop(m, (X, Y, 0), 90, hi)
    for m, X, Y, Z, w in (("fest_th_string", -34, 72, 22, 0.6), ("fest_or_string", 52, 66, 30, 0.6), ("fest_or_string", -2, 104, 27, 0.6)):
        C.prop(m, (X, Y, Z), 90, scale=w * k / 0.5)
    rng = np.random.default_rng(21)
    for i in range(26):             # lanterns let go into the dark
        X, Y, Z = rng.uniform(-80, 95), rng.uniform(70, 190), rng.uniform(34, 90)
        C.prop("fest_or_float%d" % (i % 3), (X, Y, Z), 0, rng.uniform(3.0, 5.0))
    for i in range(34):
        C.prop("fest_th_litter" + ("", "_v2", "_v3")[i % 3], (rng.uniform(-50, 55), rng.uniform(-6, 60), 0.02), rng.integers(4) * 90, scale=k * 0.8)
    # who came
    C.armoured("aegis", (-3.5, 12, 0), 14, 11)
    C.armoured("foxfire", (6, 10.5, 0), -12, 11)
    for role, head, pose, X, Y, yaw, hands in (("oruun_singer", "ember", "talk0", -14.5, 14, 46, "lilac"), ("thessil_kin", "fern", "wave0", 16, 15, -38, None), ("oruun_warden", "warden", "idle", 25, 24, 170, "orchid"),
                                               ("thessil_grower", "grower", "clasp", -24, 21, 60, None), ("oruun_kin", "elder", "clasp", 9, 30, 150, "pale"), ("thessil_healer", "medic", "talk1", -9, 31, 20, None),
                                               ("oruun_tuner", "tuner", "wave1", 34, 30, -160, "lilac"), ("thessil_kin", "lime", "idle", -30, 42, 40, None), ("oruun_kin", "violet", "walk0", -12, 50, 200, "lilac"),
                                               ("thessil_kin", "heron", "talk0", 14, 43, 165, None), ("oruun_kin", "mauve", "idle", 42, 42, -120, "lilac"), ("thessil_grower", "reed", "walk1", 2, 58, 160, None)):
        C.kin(role, head, pose, (X, Y, 0), yaw, 11 if role.startswith("oruun") else 10, hands)
    C.prop("bot_sprig_cheer0", (25, 11.5, 0), -20, 6)
    B.light_area((-16, -26, 28), (2, 14, 5), 14, 2.8e4, (1, 0.86, 0.74))
    B.light_point((tx, ty - 14, 26), 1.3e4, (1, 0.78, 0.48), 5)
    B.light_point((-33, 80, 24), 1.2e4, (1, 0.45, 0.70), 5)
    B.light_sun((62, 0, 170), 1.8, (0.62, 0.50, 1), 4)
    B.camera((0, -33, 8.5), (1, 40, 9.8), lens=24)
    shot("festival", [], 0.6, 50, 230)


def hangar():
    """A crew and their robots getting a Cruiser ready, the bay open to space."""
    B.reset(RES, 64)
    world((0.10, 0.14, 0.24), 0.5)
    plates((180, 200), (0, 60, -0.5), (0, 0, 0), ("gunmetal2", "gunmetal2", "dark", "gunmetal"), (24, 24), seam="dark", rough=0.5, seed=2)
    for s in (-1, 1):
        plates((190, 64), (s * 62, 60, 32), (90, 0, s * 90), ("gunmetal", "gunmetal2", "steel2", "gunmetal"), (30, 32), seam="dark", seed=4 + s)
        for i in range(5):
            Y = 14 + i * 30
            C.prop("hg_yard_pillar", (s * 58, Y, 0), 90 * s, 62)
            if i:
                B.light_area((s * 52, Y - 12, 44), (s * 10, Y - 12, 0), 8, 9e3, (0.75, 0.88, 1))
    # the bay's own frame, wide open
    for a in ((0, 154, 62, 130, 14), ):
        plates((a[3], a[4]), a[:3], (90, 0, 0), ("gunmetal", "steel2"), (20, 14), seam="dark", seed=8)
    for i in range(3):
        plates((124, 5), (0, 40 + i * 40, 60), (90, 0, 0), ("steel2", "gunmetal"), (12, 10), seam="dark", seed=10 + i)
    for i in range(32):             # the edge you don't cross
        C.prop("int_bay_edge", (-60 + i * 4, 146, 0), 90, 1.2)
    # the ship on her legs
    C.craft("cruiser", (15, 66, 14.5), (0, 0, 214), 86)
    for X, Y in ((-4, 44), (6, 68), (30, 62), (36, 90)):
        C.prop("gear_opt_11", (X, Y, 0), 124, 7.5)
    C.prop("hg_yard_tower", (-44, 74, 0), 90, 30)
    for X, Y, hi, k in ((-34, 34, 5, "int_clut_crates"), (-41, 40, 7, "int_crates"), (-30, 44, 5, "int_clut_barrels"), (45, 26, 6, "int_crates"), (40, 20, 4, "int_clut_canisters"), (-46, 56, 6, "int_clut_barrels")):
        C.prop(k, (X, Y, 0), 60, hi)
    C.armoured("aegis", (-20, 15, 0), 20, 11, arms="low", gun="longbow")
    C.armoured("brace", (-9.5, 10, 0), 6, 11, legs="walk0", arms="walk0")
    C.armoured("corvid", (20, 11, 0), -10, 11, legs="walk1", arms="walk1")
    C.armoured("widow", (30, 17, 0), -26, 11)
    C.prop("bot_rollo", (1.5, 9, 0), -4, 5)
    C.prop("bot_tink_work0", (8, 33, 0), 160, 5.5)
    C.robot("porter", (-27, 24, 0), 30, 7)
    B.light_point((8, 36, 7), 1500, (1, 0.8, 0.45), 0.4)
    B.light_sun((74, 0, 176), 3.4, (0.55, 0.75, 1), 2)
    B.light_area((-16, -26, 34), (0, 14, 5), 14, 4.2e4, (1, 0.93, 0.84))
    B.light_area((30, 6, 48), (18, 60, 14), 26, 4e4, (1, 0.95, 0.9))
    B.camera((0, -33, 8), (0, 40, 8.4), lens=24)
    shot("hangar", [(8, 35, 6)], 0.6, 40, 200)


def table():
    """A game of Broadside at home, late: two contractors, an Oruun and a Thessil, the window full of space."""
    B.reset(RES, 64)
    world((0.10, 0.09, 0.20), 0.35)
    plates((120, 90), (0, 30, -0.25), (0, 0, 0), ("wood_warm2", "wood_warm", "wood_warm2", "bark2"), (56, 7), 0.5, "bark", 0.42, seed=2)
    wall = ("fabric_sage", "fabric_sage")
    # a wall with one great window in it
    for size, at in (((120, 6), (0, 62, 3)), ((120, 12), (0, 62, 40)), ((48, 40), (-36, 62, 22)), ((12, 40), (54, 62, 22))):
        plates(size, at, (90, 0, 0), ("corv_navy", "corv_navy2", "corv_navy"), (16, 24), seam="corv_navy2", seed=int(size[0]))
    for X in (-12, 18, 48):
        plates((1.5, 28), (X, 61, 20), (90, 0, 0), ("gold2",), (99, 99))
    for Z in (6, 34):
        plates((61, 1.5), (18, 61, Z), (90, 0, 0), ("gold2",), (199, 99))
    for s in (-1, 1):
        plates((90, 46), (s * 48, 30, 22), (90, 0, s * 90), ("corv_navy", "corv_navy2"), (24, 24), seam="corv_navy2", seed=5)
    tx, ty = 2.0, 13.0
    C.prop("decor_rug", (tx, ty + 1, 0), 90, scale=0.62)
    C.prop("decor_cards_s", (tx, ty, 0), 90, 6.2)
    hi = 11
    for dx, dy, yaw, sit in ((-10.5, 2.5, 48, 0), (10.5, 2.5, -48, 1), (-4.6, 8.5, 14, 2), (5.2, 8.5, -14, 3)):
        p = (tx + dx, ty + dy, 0)
        C.prop("decor_stool", p, yaw, 2.6)
        q = (p[0], p[1], 0.2)
        if sit == 0:
            C.armoured("cobra", q, yaw, hi, legs="sit", arms="sit")
        elif sit == 1:
            C.armoured("stormray", q, yaw, hi, legs="sit", arms="sit")
        elif sit == 2:
            C.kin("oruun_singer", "ember", "sit", q, yaw, hi, "lilac")
        else:
            C.kin("thessil_grower", "fern", "sit", q, yaw, hi)
    C.armoured("foxfire", (tx + 17.5, ty + 9, 0), -40, hi)
    C.robot("ambrose", (tx - 20, ty + 9, 0), 35, 10)
    C.prop("an_dog", (tx + 15.5, ty - 2, 0), -60, 3.6)
    C.prop("decor_sofa", (-28, 50, 0), 90, 9)
    C.prop("decor_lamp_floor", (-41, 46, 0), 90, 17)
    C.prop("decor_tree_small", (37, 46, 0), 90, 17)
    C.prop("decor_ship_model", (22, 54, 0), 90, 9)
    C.prop("decor_shelf", (44, 28, 0), 0, 18)
    C.prop("decor_bonsai", (-6, 55, 0), 90, 9)
    C.prop("decor_bloom", (-43, 26, 0), 90, 9)
    # what swims by outside
    C.fish("bride", (47, 190, 19), (-50, 4, 190), 88, 12)
    for l, s, b in (((-5, 150, 26), 18, 12), ((14, 160, 6), 16, -10)):
        C.fish("silkfin", l, (-50, 0, 196), s, b)
    B.light_area((tx, ty - 1, 27), (tx, ty, 5), 5, 1.6e4, (1, 0.72, 0.40))
    B.light_area((-20, -22, 22), (tx, ty, 6), 14, 2.2e4, (1, 0.80, 0.62))
    B.light_point((-41, 43, 15), 2600, (1, 0.62, 0.30), 1.5)
    B.light_sun((60, 0, 168), 2.4, (0.72, 0.6, 1), 2)
    B.light_area((-60, 110, 90), (20, 190, 34), 40, 1.5e5, (1, 0.93, 0.85))
    B.camera((0, -25, 17.5), (1, 30, 5.2), lens=24)
    shot("table", [(-41, 43, 15)], 0.5)


def letters(s, h, track=0.0):
    """s in the heavy italic as a voxel mask (x right, y up), h voxels tall."""
    import brand
    from PIL import Image, ImageDraw
    f = brand.exo(600)
    top = -f.getbbox("H", anchor="ls")[1]
    k = h / top
    im = Image.new("L", (int(sum(f.getlength(c) for c in s) * 1.3 + len(s) * track * 600 + 900), 1000), 0)
    d = ImageDraw.Draw(im)
    x = 300
    for c in s:
        d.text((x, 700), c, font=f, fill=255, anchor="ls")
        x += f.getlength(c) + track * 600
    m = (np.asarray(im.resize((int(im.width * k), int(im.height * k)), Image.BOX)) > 118)[::-1].T
    i = np.argwhere(m)
    return m[i[:, 0].min():i[:, 0].max() + 1, i[:, 1].min():i[:, 1].max() + 1]


def word(name, big, big2, small, edge, key):
    """INTERSTELLAR over CONTRACTOR, as in the logo."""
    from scipy.ndimage import binary_dilation as grown
    main = letters("CONTRACTOR", 34)
    lo, hi = 0.0, 1.0
    for _ in range(14):             # space the upper line out to the lower one's width
        t = (lo + hi) / 2
        lo, hi = (t, hi) if letters("INTERSTELLAR", 25, t).shape[0] < main.shape[0] - 8 else (lo, t)
    over = letters("INTERSTELLAR", 25, lo)
    pad, up = 8, 51
    tag = np.zeros((max(main.shape[0], 12 + over.shape[0]) + pad * 2, up + over.shape[1] + pad * 2), int)
    tag[pad:pad + main.shape[0], pad:pad + main.shape[1]][main] = 1
    tag[pad + 12:pad + 12 + over.shape[0], pad + up:pad + up + over.shape[1]][over] = 2
    g = np.zeros(tag.shape + (14,), np.uint8)
    M = V.M
    back = grown(tag > 0, iterations=2)
    g[back, 0:4] = M["gunmetal2"]
    for t, front, side in ((1, big, big2), (2, small, small)):
        g[tag == t, 4:14] = M[side]
        g[tag == t, 13] = M[front]
    g[back & ~grown(tag > 0), 3] = M[edge]
    B.reset((1800, 900), 48)
    ob = B.fast_mesh(g, "w")
    ob.rotation_euler = (math.radians(90), 0, 0)
    w = g.shape[0]
    k = (w / 190) ** 2
    B.light_area((-w * 0.4, -w * 0.9, w * 0.6), (0, 0, 0), w * 0.8, 9e5 * k, key)
    B.light_area((w * 0.6, w * 0.5, w * 0.2), (0, 0, 0), w * 0.5, 4e5 * k, (0.45, 0.65, 1))
    d = w * 1.06 * 70 / 36
    B.camera((-d * 0.04, -d, -d * 0.06), (0, 0, 0), lens=70)
    B.render("title_" + name, glow=0.35)


def words():
    word("ice", "helix_white", "helix_white2", "helix_cyan", "cyan", (1, 0.98, 0.95))
    word("warm", "atlas_cream", "atlas_cream2", "fabric_sage", "window", (1, 0.95, 0.88))
    word("red", "helix_white", "steel", "red", "red_glow", (1, 0.95, 0.95))


SCENES = {"camp": camp, "belt": belt, "maw": maw, "kraken": kraken, "street": street, "worm": worm,
          "leviathan": leviathan, "festival": festival, "hangar": hangar, "table": table, "words": words}

if __name__ == "__main__":
    for k in [a for a in sys.argv[1:] if not a.startswith("--")] or list(SCENES):
        C.clear()
        SCENES[k]()
