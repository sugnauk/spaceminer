#!/usr/bin/env python3
"""Painted advert posters: a scene rendered from the game's own voxel models
with the loading screens' tools (brand_render.py), a painted sky behind it and
lettering over it. godot/src/art/banners.gd hangs them on walls.

    python3 tools/posters.py [name ...] [--quick] [--paint]

Writes godot/assets/posters/<name>.webp (a 512 x 768 sheet and its bars) and
<name>_tag.webp (the strip before it in the shop). --paint keeps the last
render (art/brand/posters/) and only redoes sky and lettering; --quick renders
small and rough. Needs `pip install bpy scipy pillow`.

A poster is a function in POSTERS: it builds the scene round the origin (the
thing for sale stands on z 0, about 20 high, seen from -y) and returns a dict:
sky (gradient stops), sun ([x, y, radius, colour] of a disc behind it, 0..1 of
the width), rays, stars, aurora, word (the big words, a line each), tag (the
small line), ink (the colours of the lettering). Also, where they differ from
a station special's: shape (SHAPES: "sheet", "wide" or "tall"), foot (what the
ribbon says), maker and place (the line at the bottom) and face (a portrait of
assets/cast instead of a rendered scene), neon (two tube colours: a glowing
frame in place of the bars) and glow_word (its lettering is tubes too, over a
night sky). The specials are here, everything
else that is advertised in posters_ads.py.
"""
import json
import math
import os
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
sys.path[:0] = [os.path.join(ROOT, "tools"), os.path.join(ROOT, "art", "voxel", "pipeline")]
import numpy as np  # noqa: E402
from PIL import Image, ImageDraw, ImageFilter  # noqa: E402

PAINT = "--paint" in sys.argv
if not PAINT:
    import bpy  # noqa: E402
    import brand_render as B  # noqa: E402
    import voxlib as V  # noqa: E402
import brand as P  # noqa: E402

OUT = os.path.join(ROOT, "godot", "assets", "posters")
KEEP = os.path.join(ROOT, "art", "brand", "posters")
SHAPES = {"sheet": ((768, 1152), (512, 768)), "wide": ((1152, 576), (768, 384)), "tall": ((576, 1152), (384, 768))}
RES, SIZE = SHAPES["sheet"]     # of the poster being made
EDGE = 22                       # bare rim round a sheet for its bars and shadow
cache = {}

# ------------------------------------------------------------------ scenes


def put(name, loc=(0, 0, 0), yaw=0.0, high=None, scale=1.0, rot=None):
    """A model standing on its foot at loc, `high` units tall if given."""
    if name not in cache:
        g = V.read_vox(os.path.join(ROOT, "art", "voxel", "source", "vx_%s.vox" % name))
        g[g == 239] = 0
        ob = B.fast_mesh(g, name)
        used = np.argwhere(g.any(axis=(0, 1)))
        lo, hi = int(used.min()), int(used.max()) + 1
        ob.data.transform(__import__("mathutils").Matrix.Translation((0, 0, g.shape[2] / 2 - lo)))
        cache[name] = (ob.data, hi - lo)
    else:
        ob = bpy.data.objects.new(name, cache[name][0])
        bpy.context.scene.collection.objects.link(ob)
    s = high / cache[name][1] if high else scale
    ob.scale = (s, s, s)
    ob.location = loc
    ob.rotation_euler = [math.radians(a) for a in (rot or (0, 0, yaw))]
    bpy.context.view_layer.update()
    return ob, s


def special(key, high=20.0, yaw=0.0, z=0.0, part=None, at=(0, 0), turn=0.0):
    """The station special, its moving part set `part` cells up."""
    _, s = put("keep_" + key, (0, 0, z), yaw, high)
    if part is not None:
        a = math.radians(yaw)
        x, y = at[0] * s, -at[1] * s
        put("keep_%s_m" % key, (x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a), z + part * s), yaw + turn, scale=s)
    return s


def ground(top, under, bumps=3.0, seed=1, lift=0.0, size=220, step=1.0, flat=16):
    """Rolling voxel ground, level round the middle."""
    rng = np.random.default_rng(seed)
    x = (np.arange(size) - size / 2)[:, None]
    y = (np.arange(size) - size * 0.3)[None, :]
    h = bumps * (np.sin(x * 0.07 + seed) * np.cos(y * 0.05 + seed * 2) + 0.5 * np.sin(x * 0.19 + y * 0.13))
    far = np.clip((np.hypot(x, y) - flat) / 30.0, 0, 1)
    h = (h * far + np.maximum(0, y - 30) * 0.12 * far + lift + 14).astype(int)
    h = np.clip(h, 2, 38)
    z = np.arange(40)[None, None]
    g = np.zeros((size, size, 40), np.uint8)
    g[z < h[..., None]] = V.M[under]
    pick = np.array([V.M[t] for t in top], np.uint8)[rng.integers(len(top), size=(size, size))]
    t = z == h[..., None] - 1
    g[t] = np.broadcast_to(pick[..., None], g.shape)[t]
    ob = B.fast_mesh(g, "ground")
    ob.scale = (step,) * 3
    ob.location = (0, size * 0.2 * step, (20 - 14) * step)

    def at(X, Y):
        i = int(np.clip(X / step + size / 2, 0, size - 1))
        j = int(np.clip(Y / step + size * 0.3, 0, size - 1))
        return (h[i, j] - 14) * step
    return at


def ship(name, loc, rot, scale, trail, rgb):
    s = B.load(name, loc=loc, rot=rot, scale=scale)
    B.engines(s, name, trail, scale * 2, rgb, 2.4)
    return s


def rocks(n, seed, near=26, far=120, size=(1.5, 6.0), low=-14, high=40):
    rng = np.random.default_rng(seed)
    for _ in range(n):
        d = rng.uniform(near, far)
        x = rng.uniform(-0.55, 0.55) * (d + 30)
        put("rock_0%d" % rng.integers(6), (x, d, rng.uniform(low, high)), high=rng.uniform(*size), rot=tuple(rng.uniform(0, 360, 3)))


def lights(key=(1, 0.92, 0.82), rim=(0.4, 0.6, 1), power=1.0, side=-1):
    B.light_area((side * 26, -40, 34), (0, 0, 9), 18, 3.4e4 * power, key)
    B.light_area((-side * 30, 26, 26), (0, 0, 10), 14, 5e4 * power, rim)
    B.light_sun((62, 0, 30 * side), 0.7 * power, key, 10)


def stage(world, cam=(0, -62, 7), look=(0, 0, 13.5), lens=55):
    cache.clear()
    B.reset(RES, 24)
    b = bpy.context.scene.world.node_tree.nodes["Background"]
    b.inputs[0].default_value = (*world, 1)
    B.camera(cam, look, lens=lens)


def kepler():
    if not PAINT:
        stage((0.05, 0.06, 0.12), cam=(0, -62, 24), look=(0, 0, 11))
        special("kepler", 17, -20, part=32, turn=30)
        rocks(34, 4, size=(1.5, 8), low=-40, high=16)
        put("rock_03", (-17, 6, -22), high=20, yaw=40)
        put("rock_01", (17, 10, -24), high=16, yaw=120)
        ship("vx_ship_prospector", (9, -6, 19), (-20, -14, 150), 0.13, 26, (1, 0.6, 0.2))
        lights((1, 0.8, 0.55), (0.35, 0.65, 1))
    return dict(sky=[(0, (8, 12, 34)), (0.5, (36, 48, 92)), (1, (12, 14, 34))], sun=(0.70, 0.40, 0.46, (232, 158, 92)), stars=260,
                word=["RING", "DOCKS"], tag="IN MINIATURE", ink=((255, 244, 220), (236, 138, 54)), place="KEPLER STATION")


def aurora():
    if not PAINT:
        stage((0.05, 0.12, 0.14), cam=(0, -62, 9))
        special("aurora", 19, 0, part=38)
        at = ground(["ice_white", "ice_white", "ice_top"], "ice_blue", 3, 3)
        rng = np.random.default_rng(2)
        for _ in range(60):
            x, y = rng.uniform(-60, 60), rng.uniform(14, 110)
            if abs(x) < 13 and y < 40:
                continue
            put(["fl_snowpine", "fl_snowpine_v2"][rng.integers(2)], (x, y, at(x, y) - 0.4), rng.integers(4) * 90, rng.uniform(9, 17))
        lights((0.75, 0.95, 1), (0.2, 1, 0.6), 0.7)
        B.light_point((0, -8, 16), 5000, (0.4, 1, 0.7), 3)
    return dict(sky=[(0, (6, 10, 40)), (0.55, (18, 70, 92)), (1, (30, 60, 80))], stars=300, aurora=[(70, 255, 170), (120, 120, 255)],
                word=["LIGHTFALL", "LAMP"], tag="TAKE THE NORTHERN SKY HOME", ink=((236, 255, 246), (40, 170, 130)), place="AURORA STATION")


def free_port():
    if not PAINT:
        stage((0.10, 0.04, 0.14), cam=(0, -62, 8))
        special("free_port", 19, 0, part=26, at=(-14, -6))
        ground(["gunmetal", "gunmetal2", "gunmetal"], "gunmetal2", 0, 1)
        rng = np.random.default_rng(6)
        for k in range(16):
            x = -56 + k * 7.5
            put("city_tower_%d" % rng.integers(4), (x, 60 + rng.uniform(0, 40), 0), rng.integers(4) * 90, rng.uniform(26, 52))
        for x, y, m, h, r in ((-15, 5, "city_stall", 9, 0), (15, 6, "city_stall", 9, 0), (-12, -9, "int_clut_crates", 4, 20), (12, -10, "int_clut_crates", 4.5, -30)):
            put(m, (x, y, 0), r, h)
        lights((1, 0.82, 0.5), (1, 0.25, 0.7))
        B.light_point((-15, -3, 8), 5000, (1, 0.5, 0.2), 2)
        B.light_point((15, -3, 8), 5000, (0.2, 0.9, 1), 2)
    return dict(sky=[(0, (30, 8, 52)), (0.5, (170, 34, 110)), (1, (255, 150, 80))], sun=(0.5, 0.42, 0.40, (255, 206, 104)), rays=(255, 214, 120),
                word=["LUCKY", "BROKER"], tag="IT WAVES. MONEY COMES.", ink=((255, 246, 214), (214, 60, 40)), place="FREE PORT EXCHANGE")


def clan_hold():
    if not PAINT:
        stage((0.16, 0.07, 0.04), cam=(0, -62, 5), look=(0, 0, 14))
        special("clan_hold", 20, 0)
        at = ground(["ter_dirt", "rust", "ter_dirt2"], "ter_dirt", 4, 7)
        rng = np.random.default_rng(3)
        for _ in range(26):
            x, y = rng.uniform(-50, 50), rng.uniform(16, 90)
            if abs(x) < 12:
                continue
            put("ter_boulder_0", (x, y, at(x, y) - 1), rng.uniform(0, 360), rng.uniform(3, 14))
        for x, y in ((-16, 4), (16, 4), (-24, 22), (24, 22)):
            put("ter_lamp", (x, y, at(x, y) - 0.3), 0, 9)
            B.light_point((x, y - 2, 8), 2600, (1, 0.45, 0.12), 1)
        lights((1, 0.72, 0.45), (0.45, 1, 0.55), 0.9)
        for l, r in (((-20, 50, 24), (10, -10, -60)), ((25, 70, 32), (10, -10, -60))):
            ship("vx_pirate_grapnel", l, r, 0.16, 18, (1, 0.4, 0.1))
    return dict(sky=[(0, (58, 12, 26)), (0.45, (206, 66, 34)), (1, (255, 184, 84))], sun=(0.5, 0.45, 0.43, (255, 196, 96)), rays=(255, 160, 70),
                word=["WARLORD'S", "SEAT"], tag="WIN ONE. OR BUY ONE.", ink=((255, 240, 210), (120, 22, 20)), place="CLAN FREEPORT")


def vharr_hive():
    if not PAINT:
        stage((0.10, 0.01, 0.03), cam=(0, -62, 6))
        special("vharr_hive", 20, 0, part=22)
        at = ground(["umbra_black", "gunmetal2", "red"], "umbra_black", 5, 5)
        rng = np.random.default_rng(8)
        for _ in range(26):
            x, y = rng.uniform(-46, 46), rng.uniform(8, 80)
            if abs(x) < 11 and y < 40:
                continue
            put("md_vharr_pod_%d" % rng.integers(3), (x, y, at(x, y) - 0.4), rng.uniform(0, 360), rng.uniform(5, 15))
        lights((1, 0.55, 0.5), (1, 0.05, 0.15), 0.9)
        B.light_point((0, -7, 9), 5000, (1, 0.1, 0.15), 2)
        for l, r in (((-18, 34, 22), (10, 12, -50)), ((22, 50, 27), (-10, 12, -130))):
            ship("vx_vharr_interceptor", l, r, 0.16, 14, (1, 0.08, 0.12))
    return dict(sky=[(0, (14, 0, 8)), (0.5, (150, 8, 28)), (1, (40, 0, 14))], sun=(0.5, 0.36, 0.38, (255, 44, 48)), stars=120,
                word=["HEART OF", "THE CROWN"], tag="IT IS STILL BEATING", ink=((255, 226, 220), (150, 0, 22)), place="CROWN SPIRE")


def crossroads():
    if not PAINT:
        stage((0.10, 0.05, 0.16), cam=(0, -62, 8))
        special("crossroads", 20, 0, part=9)
        put("rock_02", (0, 4, -17), high=17, yaw=30)
        rocks(16, 11, size=(1, 4))
        for n, l, r, t, c in (("talon", (-15, 14, 17), (-20, -10, 200), 40, (1, 0.3, 0.8)), ("swift", (17, 24, 20), (20, -10, -20), 40, (0.2, 0.9, 1)),
                              ("cutter", (18, 8, 5), (-10, 0, 170), 34, (1, 0.7, 0.2)), ("kestrel", (-18, 16, 6), (10, 0, 10), 34, (0.5, 1, 0.4))):
            ship("vx_ship_" + n, l, r, 0.12, t, c)
        lights((1, 0.9, 0.85), (1, 0.3, 0.8))
    return dict(sky=[(0, (16, 10, 50)), (0.5, (120, 40, 140)), (1, (24, 60, 110))], stars=260, rays=(255, 120, 220),
                word=["FOUR", "LANES"], tag="WAYS OUT OF ANYWHERE", ink=((255, 240, 252), (190, 40, 140)), place="FOUR LANES EXCHANGE")


def scatter(names, at, seed, n=26, size=(5, 15), clear=12, wide=50, near=10, far=85, sink=0.5):
    """Models strewn over the ground, none in front of the thing for sale."""
    rng = np.random.default_rng(seed)
    for _ in range(n):
        x, y = rng.uniform(-wide, wide), rng.uniform(near, far)
        if abs(x) >= clear or y > 45:
            put(names[rng.integers(len(names))], (x, y, at(x, y) - sink), rng.uniform(0, 360), rng.uniform(*size))


def scene(key, word, tag, place, sky, ink, world, build, part=None, at=(0, 0), yaw=0, high=20, cam=None, z=0.0, **sky_more):
    """A poster in the common form: one special, what `build` puts round it."""
    def make():
        if not PAINT:
            stage(world, **(cam or {}))
            special(key, high, yaw, z, part, at)
            build()
        return dict(sky=sky, word=word, tag=tag, ink=ink, place=place, **sky_more)
    make.__name__ = key
    return make


def flat(*top, bumps=0, seed=1, under="gunmetal2"):
    return ground(list(top), under, bumps, seed)


def glows(*spots):
    for loc, e, c in spots:
        B.light_point(loc, e, c, 1.5)


def g_glacier():
    at = ground(["ice_white", "ice_top", "ice_white"], "ice_blue", 6, 4)
    scatter(["fl_crystal", "fl_shards", "ter_boulder_0"], at, 4, 30, (4, 18))
    lights((0.8, 0.95, 1), (0.2, 0.7, 1))


def g_prime():
    flat("helix_white", "helix_white2")
    for x, y, h in ((-26, 40, 50), (26, 40, 50), (-44, 60, 62), (44, 60, 62), (-13, 80, 58), (13, 80, 58)):
        put("city_arcology", (x, y, 0), 0, h)
    lights((1, 0.95, 0.85), (0.4, 0.9, 1))


def g_highbank():
    flat("gunmetal", "gunmetal2")
    rng = np.random.default_rng(5)
    for k in range(22):
        x = rng.choice([-1, 1]) * rng.uniform(12, 26)
        put(["int_clut_crates", "ter_lamp"][k % 9 == 0], (x, rng.uniform(-6, 22), 0), rng.uniform(0, 90), rng.uniform(4, 8))
    for x in (-34, -17, 0, 17, 34):
        put("city_tower_%d" % (abs(x) % 4), (x, 70, 0), 0, 46 + (x * 7) % 13)
    lights((1, 0.86, 0.5), (1, 0.7, 0.25), 1.1)


def g_haven():
    at = ground(["ter_rego1", "ter_rego2", "ter_dirt"], "ter_dirt", 5, 9)
    scatter(["ter_boulder_0"], at, 3, 24, (3, 12))
    ship("vx_ship_prospector", (-15, 34, 24), (0, -8, 20), 0.14, 18, (1, 0.6, 0.2))
    lights((1, 0.85, 0.6), (0.5, 0.7, 1))


def g_outlaw():
    flat("rust", "gunmetal2", "rusty", bumps=2, seed=3)
    for x, y, n, h in ((-15, 5, "city_stall", 10), (15, 7, "city_stall", 10), (-24, 26, "city_stall", 10), (24, 28, "city_stall", 10), (-11, -9, "int_clut_crates", 4), (12, -9, "int_clut_crates", 5)):
        put(n, (x, y, 0), 0, h)
    lights((1, 0.6, 0.45), (1, 0.15, 0.2), 0.8)
    glows(((-14, -3, 9), 5000, (1, 0.35, 0.15)), ((14, -3, 9), 5000, (1, 0.35, 0.15)))


def g_narrows():
    put("rock_04", (0, 4, -16), 40, 17)
    rocks(44, 21, near=16, size=(2, 11), low=-20, high=30)
    ship("vx_pirate_marlinspike", (17, 34, 17), (10, 0, 200), 0.16, 22, (1, 0.3, 0.15))
    lights((1, 0.7, 0.55), (1, 0.15, 0.15))


def g_works():
    flat("ter_conc", "ter_conc2", "gunmetal", bumps=1)
    for x, y, h in ((-22, 26, 20), (22, 30, 24), (-40, 56, 34), (38, 60, 30), (0, 74, 34)):
        put("bd_tanks", (x, y, 0), 0, h * 0.7)
    for x in (-14, 14):
        put("int_clut_crates", (x, -3, 0), x * 3, 6)
    lights((1, 0.82, 0.5), (0.4, 0.6, 1), 0.9)


def g_ember():
    at = ground(["ter_basalt", "ter_scorch", "gunmetal2"], "ter_basalt", 7, 12)
    scatter(["fl_ember", "ter_boulder_0"], at, 6, 30, (4, 15))
    lights((1, 0.6, 0.35), (1, 0.3, 0.08))
    glows(((0, -8, 10), 6000, (1, 0.4, 0.1)), ((-18, 20, 3), 12000, (1, 0.3, 0.05)), ((18, 20, 3), 12000, (1, 0.3, 0.05)))


def g_anvil():
    at = ground(["ter_basalt", "rust", "ter_scorch"], "ter_basalt", 6, 14)
    for x, y, h in ((-24, 34, 22), (25, 38, 26), (-42, 60, 30), (44, 62, 28)):
        put("cb_furnace", (x, y, at(x, y) - 1), 0, h)
    lights((1, 0.65, 0.35), (1, 0.4, 0.1))
    glows(((-20, 18, 4), 14000, (1, 0.35, 0.05)), ((20, 18, 4), 14000, (1, 0.35, 0.05)))


def g_cinder():
    at = ground(["ter_scorch", "ter_basalt", "ter_dirt"], "ter_basalt", 4, 16)
    scatter(["fl_dead", "fl_ember"], at, 9, 34, (5, 17))
    lights((1, 0.6, 0.3), (1, 0.35, 0.05), 0.8)
    glows(((0, -7, 9), 6000, (1, 0.5, 0.1)),)


def g_ironwake():
    rocks(70, 31, near=14, size=(1.5, 9), low=-18, high=34)
    ship("vx_ship_dreadminer", (15, 46, 20), (0, 0, 200), 0.10, 14, (0.4, 1, 0.5))
    lights((0.95, 1, 0.85), (0.3, 1, 0.45))


def g_foundry():
    flat("rust", "gunmetal", "gunmetal2")
    for x, y, h in ((-20, 24, 26), (20, 24, 26), (-34, 48, 34), (34, 48, 34)):
        put("bd_truss", (x, y, 0), 90, h)
    ship("vx_ship_bastion", (0, 90, 30), (0, 0, 180), 0.12, 1, (0.4, 0.8, 1))
    lights((0.85, 0.95, 1), (1, 0.55, 0.2))
    glows(((-10, -6, 12), 4000, (0.5, 0.85, 1)),)


def g_keth():
    at = ground(["umbra_black", "ter_basalt", "gunmetal2"], "umbra_black", 6, 22)
    scatter(["md_vharr_shells", "md_vharr_pod_0", "md_vharr_pod_2"], at, 13, 26, (4, 14))
    lights((1, 0.6, 0.5), (1, 0.1, 0.1), 0.9)


def g_silith():
    at = ground(["umbra_black", "gunmetal2"], "umbra_black", 4, 24)
    scatter(["fl_crystal", "fl_lumen", "md_vharr_garden", "fl_shroom"], at, 15, 34, (5, 17))
    lights((0.85, 0.75, 1), (0.5, 0.25, 1), 0.9)
    glows(((0, -7, 10), 4000, (0.6, 0.4, 1)),)


def g_broodfall():
    at = ground(["ter_dirt", "umbra_black", "ter_moss"], "umbra_black", 5, 26)
    scatter(["md_vharr_pod_0", "md_vharr_pod_1", "md_vharr_pod_2"], at, 17, 34, (5, 13))
    lights((1, 0.75, 0.5), (1, 0.4, 0.1), 0.8)
    glows(((0, -7, 9), 5000, (1, 0.5, 0.15)),)


def g_gate():
    flat("umbra_black", "gunmetal2", bumps=2, seed=8)
    for x in (-19, 19):
        put("md_vharr_column", (x, 12, 0), 0, 28)
        put("md_vharr_column", (x * 1.6, 40, 0), 0, 34)
    lights((1, 0.75, 0.45), (1, 0.45, 0.1), 0.9)
    ship("vx_ship_kestrel", (0, 80, 34), (0, 0, 90), 0.12, 20, (0.3, 0.8, 1))


def g_eidolon():
    at = ground(["ter_rego3", "umbra_black", "ter_rego2"], "umbra_black", 5, 28)
    scatter(["fl_shards", "fl_crystal", "ter_boulder_0"], at, 19, 28, (4, 20))
    lights((0.85, 0.75, 1), (0.6, 0.2, 1))
    glows(((0, -7, 13), 5000, (0.7, 0.4, 1)),)


def g_pale():
    at = ground(["ter_dust", "ter_rego1", "ter_sand"], "ter_dust", 5, 30)
    scatter(["ter_boulder_0", "fl_dead"], at, 23, 20, (4, 13))
    for x, y in ((-20, 12), (21, 16)):
        put("dw_tent_c", (x, y, at(x, y) - 0.4), 0, 8)
    lights((0.95, 0.92, 1), (0.6, 0.6, 1))


def g_farwatch():
    at = ground(["ter_moss", "ter_grass2", "ter_dirt"], "ter_dirt", 6, 32)
    scatter(["fl_snowpine", "fl_birch", "ter_boulder_0"], at, 25, 34, (6, 17), clear=14)
    lights((1, 0.88, 0.65), (0.3, 1, 0.6), 0.8)
    glows(((0, -8, 9), 3000, (0.5, 1, 0.6)),)


PAPER = (255, 244, 222)
MORE = [
    scene("glacier", ["THE THING", "IN THE ICE"], "FROZEN. MOSTLY.", "GLACIER EXCHANGE", [(0, (6, 22, 52)), (0.55, (52, 140, 186)), (1, (170, 222, 240))],
          ((240, 252, 255), (20, 78, 128)), (0.10, 0.18, 0.26), g_glacier, sun=(0.5, 0.42, 0.36, (176, 226, 246)), stars=160),
    scene("concord_prime", ["SEAL OF", "THE SPIRES"], "SEVEN STARS OVER ONE CITY", "CONCORD EXCHANGE", [(0, (14, 40, 92)), (0.5, (70, 150, 196)), (1, (252, 226, 176))],
          ((255, 252, 240), (24, 92, 128)), (0.16, 0.20, 0.26), g_prime, part=52, rays=(255, 246, 214), sun=(0.5, 0.42, 0.34, (255, 240, 196))),
    scene("highbank", ["VAULT RING", "DOOR"], "THE GOLD IS REAL. SO IS THE ALARM.", "HIGHBANK EXCHANGE", [(0, (24, 14, 30)), (0.5, (150, 92, 30)), (1, (248, 196, 90))],
          ((255, 244, 206), (116, 66, 10)), (0.12, 0.09, 0.05), g_highbank, rays=(255, 220, 120), sun=(0.5, 0.44, 0.38, (255, 214, 110))),
    scene("haven", ["HAVEN", "SHAFT"], "A MINE CLEAN THROUGH A WORLD", "HAVEN STATION", [(0, (26, 34, 66)), (0.5, (206, 128, 84)), (1, (250, 214, 150))],
          (PAPER, (150, 72, 36)), (0.12, 0.10, 0.12), g_haven, part=34, at=(0, -3), sun=(0.32, 0.40, 0.30, (255, 220, 160))),
    scene("outlaw_port", ["LANTERN", "MARKET"], "A STRING OF LAMPS OFF A WRECK", "GALLOWS FREEPORT", [(0, (12, 6, 22)), (0.5, (110, 24, 34)), (1, (226, 96, 44))],
          ((255, 236, 206), (150, 26, 24)), (0.10, 0.04, 0.05), g_outlaw, sun=(0.70, 0.36, 0.26, (255, 190, 130)), stars=180),
    scene("narrows", ["TOLL LINE", "BEACON"], "FOUR FLAGS. ONE PRICE.", "TOLL LINE STATION", [(0, (10, 10, 26)), (0.5, (96, 30, 44)), (1, (40, 12, 24))],
          (PAPER, (170, 34, 30)), (0.07, 0.04, 0.06), g_narrows, part=44, sun=(0.5, 0.40, 0.42, (196, 84, 70)), stars=260),
    scene("abandoned_works", ["THE LAST", "EMPLOYEE"], "STILL ON SHIFT. STILL WAVING.", "RECEIVERS' DOCK", [(0, (30, 52, 66)), (0.5, (190, 150, 84)), (1, (250, 214, 130))],
          (PAPER, (52, 78, 84)), (0.12, 0.12, 0.11), g_works, part=30, at=(-12, 5), rays=(255, 236, 170), sun=(0.5, 0.42, 0.38, (255, 224, 140))),
    scene("ember", ["HEART OF", "THE CUT"], "IT HAS NOT GONE OUT", "EMBER STATION", [(0, (22, 6, 8)), (0.5, (176, 48, 14)), (1, (255, 150, 50))],
          ((255, 238, 204), (156, 40, 6)), (0.10, 0.04, 0.02), g_ember, sun=(0.5, 0.40, 0.42, (255, 122, 40)), glow=0.4, fire=0.22),
    scene("anvil", ["SLAGFALL"], "IT NEVER STOPS. NOR DO WE.", "ANVIL FREEPORT", [(0, (20, 10, 12)), (0.5, (150, 60, 20)), (1, (255, 176, 70))],
          ((255, 240, 206), (130, 40, 10)), (0.09, 0.05, 0.03), g_anvil, rays=(255, 150, 60), sun=(0.5, 0.40, 0.40, (255, 170, 70)), glow=0.2),
    scene("cinder", ["CAGED", "FIRE DEVIL"], "DO NOT OPEN. DO NOT FEED.", "CINDER FREEPORT", [(0, (16, 6, 20)), (0.5, (140, 40, 30)), (1, (250, 130, 40))],
          ((255, 240, 200), (150, 44, 10)), (0.08, 0.04, 0.05), g_cinder, part=12, sun=(0.70, 0.36, 0.26, (255, 196, 110)), stars=140, glow=0.4, fire=0.22),
    scene("ironwake", ["POCKET", "BELT"], "ASTEROIDS ON A LEASH", "IRONWAKE FREEPORT", [(0, (6, 22, 26)), (0.5, (24, 96, 74)), (1, (8, 30, 34))],
          ((240, 255, 236), (20, 104, 66)), (0.05, 0.09, 0.08), g_ironwake, part=22, sun=(0.36, 0.42, 0.44, (120, 206, 140)), stars=280, high=14, z=2.0),
    scene("foundry", ["KEEL ON", "THE SLIP"], "A WARSHIP FOR YOUR SHELF", "FOUNDRY FREEPORT", [(0, (12, 26, 46)), (0.5, (60, 112, 140)), (1, (240, 160, 90))],
          (PAPER, (24, 70, 104)), (0.09, 0.11, 0.14), g_foundry, part=10, rays=(190, 226, 240), sun=(0.5, 0.42, 0.40, (244, 196, 130)), high=13),
    scene("keth", ["SHELL", "SENTINEL"], "NOBODY INSIDE. EYES ON ANYWAY.", "KETH FREEPORT", [(0, (10, 4, 14)), (0.5, (112, 16, 44)), (1, (200, 60, 50))],
          ((255, 228, 218), (128, 10, 34)), (0.09, 0.03, 0.05), g_keth, rays=(255, 90, 90), sun=(0.5, 0.40, 0.38, (232, 74, 66)), high=23),
    scene("silith", ["CIRCUIT", "BLOOM"], "EVERY LEAF A WORKING CHIP", "SILITH FREEPORT", [(0, (10, 8, 34)), (0.5, (84, 44, 160)), (1, (60, 170, 190))],
          ((244, 238, 255), (84, 40, 160)), (0.08, 0.06, 0.14), g_silith, sun=(0.5, 0.40, 0.40, (176, 130, 255)), stars=200),
    scene("broodfall", ["SLEEPING", "POD"], "IT WILL NOT HATCH. WE PROMISE.", "BROODFALL FREEPORT", [(0, (22, 12, 12)), (0.5, (150, 76, 22)), (1, (250, 176, 76))],
          ((255, 242, 212), (126, 54, 8)), (0.10, 0.06, 0.03), g_broodfall, sun=(0.5, 0.42, 0.40, (255, 180, 84)), high=18, glow=0.3, fire=0.35),
    scene("vharr_gate", ["CUSTOMS", "EYE"], "ANYTHING TO DECLARE?", "CUSTOMS MAW", [(0, (14, 8, 10)), (0.5, (160, 84, 16)), (1, (252, 190, 60))],
          ((255, 244, 206), (134, 58, 4)), (0.10, 0.06, 0.03), g_gate, part=28, at=(0, -3), rays=(255, 200, 80), sun=(0.5, 0.42, 0.36, (255, 190, 70))),
    scene("eidolon", ["KNOT OF", "THE FOLD"], "TIED THROUGH ITSELF", "RIFT WATCH", [(0, (8, 6, 30)), (0.5, (86, 34, 150)), (1, (200, 110, 220))],
          ((248, 238, 255), (90, 30, 150)), (0.08, 0.05, 0.14), g_eidolon, part=16, rays=(206, 150, 255), sun=(0.5, 0.38, 0.32, (222, 176, 255)), stars=240, high=15, glow=0.12),
    scene("pale_reach", ["PALE ARCH", "SHARD"], "THE STARS IN IT ARE NOT OURS", "ARCH CAMP", [(0, (22, 26, 62)), (0.5, (120, 126, 190)), (1, (236, 220, 226))],
          ((250, 250, 255), (62, 66, 134)), (0.13, 0.13, 0.20), g_pale, sun=(0.36, 0.36, 0.28, (236, 236, 255)), stars=300, high=18),
    scene("farwatch", ["WARDEN'S", "LISTENING SET"], "SOME NIGHTS IT ANSWERS", "LISTENING POST", [(0, (6, 16, 30)), (0.55, (22, 84, 76)), (1, (150, 190, 120))],
          ((240, 255, 232), (14, 92, 72)), (0.06, 0.10, 0.09), g_farwatch, part=40, at=(9, 2), sun=(0.72, 0.34, 0.20, (226, 244, 214)), stars=300, high=13),
]

POSTERS = {f.__name__: f for f in [kepler, aurora, free_port, clan_hold, vharr_hive, crossroads] + MORE}

# ---------------------------------------------------------------- painting


def backdrop(d):
    W, H = RES
    night = "glow_word" in d
    if night:                                # the same sky after dark
        d = dict(d, sky=[(t, tuple(int(v * k + b) for v, b in zip(c, (6, 4, 16)))) for (t, c), k in zip(d["sky"], (0.5, 0.42, 0.5))])
    im = P.vgrad(W, H, d["sky"]).convert("RGBA")
    if d.get("rays"):
        cx, cy = W * d.get("sun", (0.5, 0.42))[0], H * d.get("sun", (0.5, 0.42))[1]
        lay = Image.new("RGBA", (W, H), d["rays"] + (0,))
        m = Image.new("L", (W, H), 0)
        dr = ImageDraw.Draw(m)
        for k in range(18):
            a = math.tau * k / 18 + 0.09
            dr.polygon([(cx, cy)] + [(cx + math.cos(a + e) * H * 1.3, cy + math.sin(a + e) * H * 1.3) for e in (-0.085, 0.085)], fill=80)
        lay.putalpha(m.filter(ImageFilter.GaussianBlur(1.2)))
        im.alpha_composite(lay)
    if d.get("stars"):
        rng = np.random.default_rng(3)
        dr = ImageDraw.Draw(im)
        for _ in range(d["stars"]):
            x, y, s = rng.uniform(0, W), rng.uniform(0, H * 0.75), rng.integers(1, 4)
            dr.rectangle([x, y, x + s, y + s], fill=(255, 255, 255, int(rng.uniform(70, 255))))
    for k, c in enumerate(d.get("aurora", [])):
        m = Image.new("L", (W, H), 0)
        dr = ImageDraw.Draw(m)
        for x in range(0, W, 5):
            y = H * (0.30 + 0.10 * k) + 70 * math.sin(x * 0.009 + k * 2) + 26 * math.sin(x * 0.031)
            tall = H * (0.20 + 0.06 * math.sin(x * 0.05 + k))
            for j in range(14):
                dr.rectangle([x, y - tall * (j + 1) / 14, x + 5, y - tall * j / 14], fill=int(190 * (1 - j / 14)))
        lay = Image.new("RGBA", (W, H), c + (0,))
        lay.putalpha(m.filter(ImageFilter.GaussianBlur(5)))
        im.alpha_composite(lay)
    if d.get("sun"):
        x, y, r, c = d["sun"]
        x, y, r = x * W, y * H, r * W
        halo = Image.new("L", (W, H), 0)
        ImageDraw.Draw(halo).ellipse([x - r * 1.12, y - r * 1.12, x + r * 1.12, y + r * 1.12], fill=150)
        lay = Image.new("RGBA", (W, H), c + (0,))
        lay.putalpha(halo.filter(ImageFilter.GaussianBlur(46)))
        im.alpha_composite(lay)
        ys, xs = np.mgrid[0:H, 0:W]
        q = np.hypot(xs - x, ys - y) / r
        shade = np.clip(1.05 - 0.55 * np.clip(((xs - x) * -0.5 + (ys - y) * 0.8) / r + 0.35, 0, 1), 0, 1)
        band = 1 - 0.07 * (np.sin((ys + 14 * np.sin(xs * 0.012)) * 0.055) > 0.25)
        disc = np.zeros((H, W, 4), np.uint8)
        disc[..., :3] = np.clip(np.array(c)[None, None] * (shade * band)[..., None], 0, 255)
        disc[..., 3] = np.clip((1 - q) * r, 0, 1) * 255
        if night:                            # a ring of light in place of the disc, and rain
            disc[..., :3] = disc[..., :3] * 0.30
            im.alpha_composite(Image.fromarray(disc, "RGBA"))
            for k, w in ((1.0, 7), (0.90, 3)):
                ring = Image.new("L", (W, H), 0)
                ImageDraw.Draw(ring).ellipse([x - r * k, y - r * k, x + r * k, y + r * k], outline=255, width=w)
                im = light(im, ring, d["neon"][0 if w > 4 else 1], tuple(int(v * 0.3 + 178) for v in d["neon"][0]), 0.9)
            rng = np.random.default_rng(5)
            lay = Image.new("RGBA", (W, H), (0, 0, 0, 0))
            dr = ImageDraw.Draw(lay)
            for _ in range(90):
                a, b, n = rng.uniform(0, W * 1.1), rng.uniform(-60, H), rng.uniform(30, 110)
                dr.line([a, b, a - n * 0.16, b + n], fill=d["neon"][int(rng.integers(2))] + (int(rng.uniform(30, 90)),), width=2)
            im.alpha_composite(lay)
        else:
            im.alpha_composite(Image.fromarray(disc, "RGBA"))
    return im


def light(im, mask, colour, core=(255, 255, 255), power=1.0, radii=(5, 16, 44)):
    """Lay a glowing tube over im: mask is its shape, colour its glow."""
    a = np.asarray(im).astype(np.float32)
    add = np.zeros((*mask.size[::-1], 1), np.float32)
    small = mask.resize((mask.width // 4, mask.height // 4), Image.BILINEAR)
    for k, q in enumerate(radii):
        b = small.filter(ImageFilter.GaussianBlur(q / 4)).resize(mask.size, Image.BILINEAR)
        add += np.asarray(b).astype(np.float32)[..., None] / 255 * (0.95, 0.75, 0.75)[k]
    add *= power
    lit = add * np.array(colour, np.float32)
    al = a[..., 3:4] / 255
    m = np.asarray(mask).astype(np.float32)[..., None] / 255
    rgb = a[..., :3] * al + lit
    out = np.clip(al + np.clip(add, 0, 1) * (1 - al) * 0.9, 0, 1)
    rgb = np.where(out > 0.004, rgb / np.maximum(out, 0.004), 0)
    rgb = rgb * (1 - m) + np.array(core, np.float32) * m
    out = np.maximum(out, m)
    return Image.fromarray(np.clip(np.concatenate([rgb, out * 255], 2), 0, 255).astype(np.uint8), "RGBA")


TUBES = []                      # the colours of the poster being lettered, if its letters glow


def words(im, text, font, cx, y, fill, edge, deep, slant=0.0):
    """A line of lettering with a solid drop behind it, like a printed logo."""
    if TUBES and deep > 6:
        return neon_words(im, text, font, cx, y)
    bb = font.getbbox(text)
    w, h = bb[2] - bb[0], bb[3] - bb[1]
    x = cx - w / 2 - bb[0]
    dr = ImageDraw.Draw(im)
    st = max(2, deep // 2)
    for k in range(deep, 0, -1):
        dr.text((x + k * 0.6, y - bb[1] + k), text, font=font, fill=edge, stroke_width=st, stroke_fill=edge)
    dr.text((x, y - bb[1]), text, font=font, fill=fill, stroke_width=st, stroke_fill=edge)
    dr.text((x, y - bb[1]), text, font=font, fill=fill)
    return h


def neon_words(im, text, font, cx, y):
    """The same line in glass tubes: a white-hot outline round letters that
    are only half lit, on a dark backing."""
    bb = font.getbbox(text)
    x, y0 = cx - (bb[2] - bb[0]) / 2 - bb[0], y - bb[1]
    fat, thin, slim = [Image.new("L", im.size, 0) for _ in range(3)]
    ImageDraw.Draw(fat).text((x, y0), text, font=font, fill=255, stroke_width=9)
    ImageDraw.Draw(thin).text((x, y0), text, font=font, fill=255, stroke_width=4)
    ImageDraw.Draw(slim).text((x, y0), text, font=font, fill=255)
    c = TUBES[0]
    back = Image.new("RGBA", im.size, tuple(int(v * 0.12) for v in c) + (0,))
    back.putalpha(fat.point(lambda v: v * 0.85))
    im.alpha_composite(back)
    tint = Image.new("RGBA", im.size, c + (0,))
    tint.putalpha(slim.point(lambda v: v * 0.80))
    im.alpha_composite(tint)
    ring = Image.fromarray(np.clip(np.asarray(thin).astype(int) - np.asarray(slim), 0, 255).astype(np.uint8), "L")
    im.paste(light(im, ring, c, tuple(int(v * 0.15 + 216) for v in c), 0.85))
    TUBES.append(TUBES.pop(0))
    return bb[3] - bb[1]


def fit(mk, text, wide, most):
    s = most
    while s > 12:
        f = mk(s)
        bb = f.getbbox(text)
        if bb[2] - bb[0] <= wide:
            return f
        s -= 2
    return mk(s)


def shade(im, box, c, k, side):
    """Darken towards one side of a box, so lettering reads."""
    x, y, w, h = box
    n = w if side in "lr" else h
    a = np.linspace(1, 0, n) ** 1.3 * 255 * k
    a = a[::-1] if side in "rb" else a
    a = np.repeat(a[None, :], h, 0) if side in "lr" else np.repeat(a[:, None], w, 1)
    lay = Image.new("RGBA", (w, h), c + (0,))
    lay.putalpha(Image.fromarray(a.astype(np.uint8), "L"))
    im.alpha_composite(lay, (x, y))


def ribbon(im, x1, y0, high, slant, text, ink, edge, most, cut=0):
    """A slanted ribbon from the left edge to x1, with text along it."""
    ImageDraw.Draw(im).polygon([(0, y0 + slant), (x1, y0), (x1 - cut, y0 + high), (0, y0 + high + slant)], fill=ink)
    f = fit(P.exo, text, x1 - cut - 70, most)
    bb = f.getbbox(text)
    lay = Image.new("RGBA", (x1, high + 80), (0, 0, 0, 0))
    ImageDraw.Draw(lay).text(((x1 - cut) / 2 - (bb[0] + bb[2]) / 2, lay.height / 2 - (bb[1] + bb[3]) / 2), text, font=f, fill=edge)
    im.alpha_composite(lay.rotate(math.degrees(math.atan2(slant, x1)), Image.BICUBIC), (0, int(y0 + (slant + high) / 2 - lay.height / 2)))


def letter_tall(im, d, foot, last, ink, edge):
    """Big words over the thing, a ribbon and a line under it."""
    W, H = im.size
    n = int(H * 0.32)
    shade(im, (0, 0, W, n), d["sky"][0][1], 0.75, "t")
    shade(im, (0, H - n, W, n), tuple(int(v * 0.25) for v in edge), 0.95, "b")
    y = 50
    for w in d["word"]:
        y += words(im, w, fit(P.exo, w, W - 90, 210), W / 2, y, ink, edge, 12) + 26
    words(im, d["tag"], fit(P.raj, d["tag"], W - (170 if W > 600 else 90), 50), W / 2, y + 6, ink, edge, 3)
    ribbon(im, W, H - 250, 110, 48, foot, ink, edge, 120)
    words(im, last, fit(P.raj, last, W - 100, 46), W / 2, H - 78, ink, edge, 2)


def letter_wide(im, d, foot, last, ink, edge):
    """Words down the left, the thing on the right."""
    W, H = im.size
    shade(im, (0, 0, int(W * 0.62), H), d["sky"][0][1], 0.85, "l")
    mid = int(W * 0.29)
    fonts = [fit(P.exo, w, int(W * 0.50), 170 if len(d["word"]) > 1 else 210) for w in d["word"]]
    high = [f.getbbox(w)[3] - f.getbbox(w)[1] for w, f in zip(d["word"], fonts)]
    y = max(34, (H - 190 - sum(high) - 22 * len(high) - 40) // 2 + 6)
    for w, f in zip(d["word"], fonts):
        y += words(im, w, f, mid, y, ink, edge, 11) + 22
    words(im, d["tag"], fit(P.raj, d["tag"], int(W * 0.48), 46), mid, y + 6, ink, edge, 3)
    ribbon(im, int(W * 0.62), H - 176, 84, 26, foot, ink, edge, 74, 40)
    words(im, last, fit(P.raj, last, int(W * 0.50), 38), mid, H - 56, ink, edge, 2)


def portrait(im, d):
    """A face of the story, cut out like a campaign print: its own shape again
    behind it in flat colour."""
    W, H = im.size
    f = Image.open(os.path.join(ROOT, "godot", "assets", "cast", d["face"] + ".png")).convert("RGBA")
    f = f.crop(f.getbbox())
    s = min(W * 1.0 / f.width, H * 0.50 / f.height)
    f = f.resize((int(f.width * s), int(f.height * s)), Image.NEAREST)
    x, y = (W - f.width) // 2, H - 190 - f.height
    for dx, c in ((34, d["ink"][1]), (17, d["ink"][0])):
        flat = Image.new("RGBA", f.size, c + (0,))
        flat.putalpha(f.getchannel("A"))
        im.alpha_composite(flat, (max(0, x + dx), y - dx // 2), (max(0, -x - dx), 0))
    im.alpha_composite(f, (max(0, x), y), (max(0, -x), 0))


def paint(name, d):
    W, H = RES
    TUBES[:] = list(d["neon"]) if "glow_word" in d else []
    im = backdrop(d)
    if "face" in d:
        portrait(im, d)
    else:
        r = Image.open(os.path.join(KEEP, name + ".png")).convert("RGBA").resize(RES, Image.LANCZOS)
        im.alpha_composite(P.bloom(r, 0.86, (4, 14, 40), 0.55))
    ink, edge = d["ink"]
    foot, last = d.get("foot", "ONLY SOLD HERE"), "  ·  ".join(t for t in (d.get("maker", "HABITAT WORKS"), d["place"]) if t)
    (letter_wide if W > H else letter_tall)(im, d, foot, last, ink, edge)
    im = P.vignette(im, 0.35)
    sheet = im.convert("RGB").resize(SIZE, Image.LANCZOS)
    (neon_frame(sheet, *d["neon"]) if "neon" in d else hang(sheet)).save(os.path.join(OUT, name + ".webp"), quality=90)
    if "foot" not in d:
        tag(name, ink, edge)
    print("painted", name)


def hang(art):
    """The printed sheet as it hangs: cloth with a slight fold, a bar through
    its head and foot, and the shadow it throws on the wall."""
    w, h = art.size
    x = np.linspace(0, 1, w)[None, :, None]
    y = np.linspace(0, 1, h)[:, None, None]
    fold = 1 + 0.07 * np.sin(x * 17 + y * 2.2) * (0.35 + 0.65 * y) + 0.05 * np.sin(x * 41 - y * 3) * y
    a = np.clip(np.asarray(art).astype(np.float32) * fold, 0, 255).astype(np.uint8)
    im = Image.new("RGBA", (w + 2 * EDGE, h + 2 * EDGE), (0, 0, 0, 0))
    sh = Image.new("L", im.size, 0)
    ImageDraw.Draw(sh).rectangle([EDGE + 8, EDGE + 8, EDGE + w + 12, EDGE + h + 12], fill=150)
    im.putalpha(sh.filter(ImageFilter.GaussianBlur(7)))
    im.paste(Image.fromarray(a, "RGB"), (EDGE, EDGE))
    dr = ImageDraw.Draw(im)
    for y0 in (EDGE - 10, EDGE + h - 6):
        for k, c in enumerate(((190, 196, 204), (126, 132, 142), (84, 88, 98), (44, 46, 54))):
            dr.rectangle([4, y0 + k * 4, w + 2 * EDGE - 5, y0 + k * 4 + 3], fill=c + (255,))
        for x0 in (0, w + 2 * EDGE - 14):
            dr.rectangle([x0, y0 - 4, x0 + 13, y0 + 19], fill=(36, 38, 46, 255))
    return im


def neon_frame(art, c1, c2, rim=44):
    """The sheet behind glass in a dark case, a neon tube round it in two
    colours that light the wall."""
    w, h = art.size
    im = Image.new("RGBA", (w + 2 * rim, h + 2 * rim), (0, 0, 0, 0))
    # the case stands off the wall: its shadow falls below it, and from up
    # here its top shows, catching the light of the tube
    sh = Image.new("L", im.size, 0)
    ImageDraw.Draw(sh).rounded_rectangle([rim - 8, rim - 2, rim + w + 14, rim + h + 32], 12, fill=200)
    im.putalpha(sh.filter(ImageFilter.GaussianBlur(6)))
    dr = ImageDraw.Draw(im)
    dr.rounded_rectangle([rim - 16, rim - 30, rim + w + 15, rim + h + 15], 8, fill=tuple(int(v * 0.30 + 22) for v in c1) + (255,))
    for x in range(rim, rim + w, 56):          # ribs of the top
        dr.rectangle([x, rim - 28, x + 4, rim - 18], fill=(24, 26, 38, 255))
    dr.rounded_rectangle([rim - 16, rim - 16, rim + w + 15, rim + h + 15], 10, fill=(14, 15, 24, 255), outline=(52, 56, 74, 255), width=3)
    im.paste(art, (rim, rim))
    W, H = im.size
    for part, c in ((0, c1), (1, c2)):
        m = Image.new("L", im.size, 0)
        ImageDraw.Draw(m).rounded_rectangle([rim - 9, rim - 9, rim + w + 8, rim + h + 8], 10, outline=255, width=5)
        cut = Image.new("L", im.size, 0)       # the tube is in two halves, parted at two corners
        gap = 26
        ImageDraw.Draw(cut).polygon([(0, 0), (W - rim - gap, 0), (W - rim - gap, rim * 2), (rim * 2, H - rim - gap), (0, H - rim - gap)] if part == 0 else
                                    [(W, H), (rim + gap, H), (rim + gap, H - rim * 2), (W - rim * 2, rim + gap), (W, rim + gap)], fill=255)
        m = Image.fromarray(np.minimum(np.asarray(m), np.asarray(cut)), "L")
        im = light(im, m, c, tuple(int(v * 0.25 + 190) for v in c), 1.0, (5, 14, 30))
    # nothing may reach the edge of the picture: it would show as a line
    ys, xs = np.mgrid[0:H, 0:W]
    edge = np.clip(np.minimum(np.minimum(xs, W - 1 - xs), np.minimum(ys, H - 1 - ys)) / 20.0, 0, 1)
    a = np.asarray(im).copy()
    a[..., 3] = (a[..., 3] * edge).astype(np.uint8)
    return Image.fromarray(a, "RGBA")


def tag(name, ink, edge):
    """The strip that stands before the thing itself in the shop."""
    im = Image.new("RGBA", (396, 78), edge + (255,))
    dr = ImageDraw.Draw(im)
    dr.rectangle([6, 6, 389, 71], fill=ink + (255,))
    f = fit(P.exo, "ONLY SOLD HERE", 356, 60)
    bb = f.getbbox("ONLY SOLD HERE")
    dr.text((198 - (bb[0] + bb[2]) / 2, 39 - (bb[1] + bb[3]) / 2), "ONLY SOLD HERE", font=f, fill=edge)
    im.save(os.path.join(OUT, name + "_tag.webp"), quality=90)


import posters_ads  # noqa: E402

POSTERS.update(posters_ads.make(sys.modules[__name__]))

if __name__ == "__main__":
    os.makedirs(KEEP, exist_ok=True)
    os.makedirs(OUT, exist_ok=True)
    # the colours of the neon ones, for the light they throw in the game
    with open(os.path.join(OUT, "tubes.json"), "w") as fp:
        json.dump({n: posters_ads.TUBES[f.mood][0] for n, f in POSTERS.items() if hasattr(f, "mood")} | {"after_" + k: posters_ads.TUBES[m][0] for k, m in posters_ads.AFTER.items()}, fp)
    if "ways" in sys.argv:
        posters_ads.ways()
        sys.argv.remove("ways")
        sys.argv.remove("--paint") if len(sys.argv) == 2 else None
        if len(sys.argv) == 1:
            sys.exit()
    for n in [a for a in sys.argv[1:] if not a.startswith("--")] or list(POSTERS):
        f = POSTERS[n]
        RES, SIZE = SHAPES[getattr(f, "shape", "sheet")]
        d = f()
        if not PAINT and "face" not in d:
            B.OUT = KEEP
            for m in bpy.data.materials:         # a big fire burns out to white: turn it down
                node = m.node_tree.nodes.get("Principled BSDF") if m.node_tree else None
                if node is not None:
                    node.inputs["Emission Strength"].default_value *= d.get("fire", 1.0)
            B.render(n, glow=d.get("glow", 0.35))
        paint(n, d)
