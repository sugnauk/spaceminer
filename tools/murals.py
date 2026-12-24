#!/usr/bin/env python3
"""What goes up on walls after your deeds (godot/src/art/aftermath.gd): murals
of the bosses you beat and of you, whole scenes painted like the loading
screens; campaign posters somebody has been at with a spray can; and the
pictures that stand in memorials.

    python3 tools/murals.py [name ...] [--quick] [--paint]

Writes godot/assets/posters/<name>.webp:

  mural_<boss>       a named outlaw (bosses.gd TABLE), in the body you fought
  you_<deed>_back    the scene behind you and
  after_<deed>       a poster put up after something you did
  you_<deed>_front   what stands before you, with the words: the game puts
                     your own likeness in between
  spoiled_<poster>   a poster of posters_ads.py, sprayed over
  mem_<who>          the picture in a memorial

A mural is a scene (SCENES) of the game's own models rendered with Blender, a
sky behind it, a title cut out of voxels (TITLES) and lines of lettering, all
of it brushed on to the wall. The bosses stand as their duel poses them:
godot/tools/pose_dump.gd writes the pose, so Godot has to be on the path.

--paint keeps the last render (art/brand/posters/) and redoes only the paint;
--quick renders small and rough. Needs what posters.py needs. A new one: a
scene and a row in WORDS below, run this, then import with lossy compression
like the other posters (docs/SYSTEMS.md).
"""
import json
import math
import os
import subprocess
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import posters as S  # noqa: E402
import posters_ads as A  # noqa: E402
import graffiti as G  # noqa: E402

A.S = S
W, H = MURAL = (1212, 1400)      # a mural is painted this big
OUT_W = 768
VOX = 1.5                        # limbs.gd: a voxel in the game's units
RIM = 46                         # bare wall round the paint


def paper(size, rim):
    """The next picture is this big, with this much kept clear round it."""
    global W, H, RIM
    W, H = size
    RIM = rim

# ------------------------------------------------------------------ bodies


def mesh(name):
    """A model about its foot, in its own colours, not yet placed."""
    if ("raw", name) not in S.cache:
        g = S.V.read_vox(os.path.join(S.ROOT, "art", "voxel", "source", "vx_%s.vox" % name))
        g[g == 239] = 0
        ob = S.B.fast_mesh(g, name)
        ob.data.transform(__import__("mathutils").Matrix.Translation((0, 0, g.shape[2] / 2)))
        A.own(ob, name)
        S.cache[("raw", name)] = ob.data
        return ob
    ob = S.bpy.data.objects.new(name, S.cache[("raw", name)])
    S.bpy.context.scene.collection.objects.link(ob)
    return ob


def body(boss, pose, at, yaw, high, heat=0):
    """A boss in a pose of their duel, `high` units from floor to crown.
    yaw 0 faces the camera."""
    from mathutils import Matrix, Vector
    path = os.path.join(S.KEEP, "pose_%s_%s_%d.json" % (boss, pose, heat))
    if not os.path.exists(path):
        subprocess.run(["godot", "--headless", "--path", os.path.join(S.ROOT, "godot"), "-s", "res://tools/pose_dump.gd", "--", path, boss, pose, str(heat)],
                       check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    rows = json.load(open(path))
    head = max(r[1][2] for r in rows if r[0].endswith("_head")) + 14
    k = high / head
    flip = Matrix.Diagonal((1, -1, 1, 1))              # the game's y runs towards the camera
    base = Matrix.Translation(at) @ Matrix.Rotation(math.radians(yaw - 90), 4, "Z") @ Matrix.Scale(k, 4)
    for name, p, way, pivot in rows:
        name = name[3:]
        f = S.B.fine("vx_" + name)
        turn = Matrix(way).transposed().to_4x4()
        part = Matrix.Translation(p) @ turn @ Matrix.Translation(Vector(pivot) * -VOX) @ Matrix.Scale(VOX * f, 4)
        mesh(name).matrix_world = base @ flip @ part @ flip
    S.bpy.context.view_layer.update()


def person(layers, at, yaw, high):
    """Somebody made of layers (folk.gd, oruun.gd): each hangs at its own
    height over the feet. yaw 0 faces the camera."""
    from mathutils import Matrix
    k = high / 26.0
    base = Matrix.Translation(at) @ Matrix.Rotation(math.radians(yaw - 90), 4, "Z") @ Matrix.Scale(k, 4)
    for name in layers:
        f = S.B.fine("vx_" + name)
        z = float(S.B.manifest("vx_" + name).get("base", 0)) * f
        mesh(name).matrix_world = base @ Matrix.Translation((0, 0, z)) @ Matrix.Scale(f, 4)


def oruun(at, yaw, high, rng, pose=None):
    tone = ["lilac", "orchid", "pale", "plum", "violet"][rng.integers(5)]
    pose = pose or ["wave0", "wave1", "clasp"][rng.integers(3)]
    role = ["kin", "singer", "tuner"][rng.integers(3)]
    person(["chr_oruun_%s_%s" % (role, pose), "chr_oruun_hands_%s_%s" % (tone, pose), "chr_oruun_head_" + {"lilac": "lilac", "orchid": "orchid", "pale": "pale", "plum": "deep", "violet": "violet"}[tone]], at, yaw, high)


# ------------------------------------------------------------------ scenes


def open_scene(world, cam, look, lens):
    S.stage(world, cam=cam, look=look, lens=lens)


def s_ivy():
    """Her own graveyard by moonlight: she stands on a fresh mound over an open
    grave with a light in it, the spade over her head."""
    open_scene((0.05, 0.07, 0.10), (0, -52, 15), (0, 0, 8.2), 42)
    at = S.ground(["ter_dirt", "ter_dirt2", "ter_moss"], "ter_dirt", 3.0, 5)
    rng = np.random.default_rng(12)
    for j, y in enumerate((16, 27, 39, 54, 72, 92)):
        for i in range(-5, 6):
            x = i * 9.5 + (j % 2) * 4.7 + rng.uniform(-1.2, 1.2)
            if abs(x) < 7 and y < 20:
                continue
            A.stand("ivy_stone_%d" % rng.integers(3), (x, y, at(x, y) - 0.6), rng.uniform(-14, 14), rng.uniform(6.5, 9.5))
            if rng.random() < 0.32:
                A.stand("ivy_lantern", (x + 3.6, y - 2, at(x + 3.6, y - 2)), 0, 3.4)
                S.B.light_point((x + 3.6, y - 4, at(x, y) + 3), 900, (0.35, 1, 0.55), 0.6)
    for x, y, h, n in ((-27, 34, 34, "fl_dead"), (26, 30, 38, "fl_dead_v2"), (-44, 60, 40, "fl_dead"), (43, 66, 44, "fl_dead"), (15, 88, 36, "fl_dead")):
        A.stand(n if os.path.exists(os.path.join(S.ROOT, "art", "voxel", "source", "vx_%s.vox" % n)) else "fl_dead", (x, y, at(x, y) - 1), rng.uniform(0, 360), h)
    A.stand("ivy_mound", (0, 2, 0), 0, 4.5)
    body("ivy", "rage", (0, 0, 3.0), -16, 18.5)
    A.stand("ivy_stone_1", (-14, 3, -0.6), 16, 9)
    A.stand("ivy_stone_2", (14, 4, -0.6), -14, 8.5)
    A.stand("ivy_lantern", (-9.5, -4, 0), 20, 5)
    A.stand("ivy_lantern", (9.5, -4, 0), -20, 5)
    S.B.light_point((-9.5, -7, 5), 3600, (0.35, 1, 0.5), 1)
    S.B.light_point((9.5, -7, 5), 3600, (0.35, 1, 0.5), 1)
    S.B.light_area((-16, -34, 34), (0, 0, 16), 8, 3.4e4, (1, 0.86, 0.8))
    S.B.light_area((20, 24, 34), (0, 0, 14), 10, 5.5e4, (0.55, 0.75, 1))
    S.B.light_area((-24, 20, 22), (0, 0, 14), 9, 3.5e4, (0.3, 1, 0.6))
    return (58, 190)


def s_tinman():
    """His smelter: he comes out of the furnace light with the sledge up, slag
    running past his feet."""
    open_scene((0.06, 0.02, 0.012), (0, -54, 15), (0, 0, 8.6), 42)
    S.ground(["ter_basalt", "gunmetal2", "ter_scorch"], "ter_basalt", 0, 3)
    for y in (34, 58, 84, 112):
        for x in (-29, 29):
            A.stand("tin_pillar", (x * (1 + y * 0.006), y, 0), 0, 34)
            S.B.light_point((x * 0.72, y - 3, 10), 2600, (1, 0.32, 0.06), 1.5)
    for x, y in ((-10, 2), (10, 4), (-13, 16), (12, 22), (0, 36), (-8, 52), (10, 60)):
        A.stand("tin_slag_%d" % (abs(x) % 3), (x, y, 0), x * 20, scale=0.20)
        S.B.light_point((x, y, 2.5), 2600, (1, 0.35, 0.05), 1.5)
    for x, y, h, r in ((-15, 6, 5, 20), (15, 8, 5, 80), (-24, 20, 8, 140), (25, 22, 8, 30)):
        A.stand("tin_scrap_%d" % (int(h) % 4), (x, y, 0), r, h)
    A.stand("tin_mouth", (0, 92, 0), 0, 46)
    S.B.light_point((0, 80, 18), 1.6e5, (1, 0.42, 0.08), 8)
    for x in (-13, 14):
        A.stand("tin_ladle", (x, 48, 20), 0, 12)
        S.B.light_point((x, 38, 36), 9000, (1, 0.5, 0.1), 2)
    body("tinman", "rage", (0, 0, 0), -14, 19, 2)
    S.B.light_area((-18, -38, 30), (0, 0, 14), 8, 2.6e4, (1, 0.80, 0.62))
    S.B.light_area((24, 18, 30), (0, 0, 14), 9, 6e4, (1, 0.42, 0.10))
    S.B.light_area((-26, 14, 22), (0, 0, 14), 9, 3.6e4, (0.35, 0.65, 1))
    return (60, 190)


def s_home_back():
    """Crossroads the night she came in: the sixth ship over the towers, lane
    spires alight, her people on the terraces with every lamp they own."""
    open_scene((0.12, 0.06, 0.16), (0, -54, 15), (0, 0, 9.5), 38)
    rng = np.random.default_rng(6)
    S.ground(["gunmetal", "umbra_black", "gunmetal2"], "gunmetal2", 0, 1)
    for x, y, h in ((-34, 60, 40), (36, 64, 44), (-56, 90, 58), (58, 96, 54), (-20, 112, 40), (22, 116, 46)):
        A.stand("lane_spire_concord", (x, y, -2), 30, h)
        S.B.light_point((x, y - 12, h * 0.7), 5000, (1, 0.7, 0.3), 3)
    for y, n in ((2, 8), (9, 10), (17, 12), (26, 14), (37, 18)):
        for i in range(n):
            x = (i - (n - 1) / 2) * 5.0 + rng.uniform(-1, 1)
            if abs(x) < 6.5 + y * 0.10:
                continue
            oruun((x, y + rng.uniform(-2, 2), 0), -x * 1.2 + rng.uniform(-20, 20), rng.uniform(8, 10), rng)
            if rng.random() < 0.4:
                A.stand("or_lantern", (x + 2.4, y - 2, 0), 0, 6)
                S.B.light_point((x + 2.4, y - 4, 6), 700, (1, 0.62, 0.25), 0.5)
    for x, y in ((-17, 13), (17, 13), (-24, 30), (24, 30)):
        A.stand("or_banner", (x, y, 0), 0, 19)
    A.craft("vx_sixth_ship", (2, 74, 38), (-24, -10, 200), 84)
    for loc, s in (((-26, 40, 27), 9.0), ((25, 46, 30), 8.0), ((-6, 50, 25), 6.0)):
        A.craft("vx_oruun_skiff", loc, (-18, -10, 210), s, 16, (1, 0.75, 0.35))
    S.B.light_area((0, 20, 20), (2, 74, 45), 20, 5e4, (1, 0.66, 0.36))
    S.B.light_area((-50, 40, 60), (2, 74, 45), 24, 8e4, (0.65, 0.5, 1))
    S.B.light_area((-22, -34, 26), (0, 14, 8), 12, 3e4, (1, 0.86, 0.72))
    S.B.light_area((26, -8, 24), (0, 14, 8), 10, 3e4, (0.5, 0.8, 1))
    return (62, 230)


def s_after_home():
    """One of the forty with her head back, singing; the ship over the towers."""
    open_scene((0.12, 0.06, 0.16), (0, -46, 13), (0, 0, 4.6), 50)
    rng = np.random.default_rng(3)
    S.ground(["gunmetal", "umbra_black", "gunmetal2"], "gunmetal2", 0, 1)
    for x, y, h in ((-19, 70, 24), (20, 78, 27), (0, 120, 28)):
        A.stand("lane_spire_concord", (x, y, -2), 30, h)
        S.B.light_point((x, y - 12, h * 0.7), 4000, (1, 0.7, 0.3), 3)
    person(["chr_oruun_marune_talk1", "chr_oruun_head_marune"], (0, 0, 0), -14, 17)
    for x, y, h in ((-7, 6, 13), (7, 5, 12.5), (-11, 13, 13), (11, 13, 13), (-4, 15, 13), (4, 16, 13), (-15, 22, 13), (15, 22, 13), (0, 25, 13), (-8, 26, 13), (8, 26, 13)):
        oruun((x, y, 0), -x * 2, h, rng, ["wave0", "wave1", "clasp"][rng.integers(3)])
    for x in (-8.5, 8.5):
        A.stand("or_lantern", (x, -3, 0), 0, 9)
        S.B.light_point((x, -5, 8), 1500, (1, 0.6, 0.25), 0.6)
    A.craft("vx_sixth_ship", (1, 74, 27), (-30, -14, 215), 60)
    for loc, s in (((-10, 44, 17), 6.0), ((12, 50, 14), 5.0)):
        A.craft("vx_oruun_skiff", loc, (-18, -10, 215), s, 14, (1, 0.75, 0.35))
    S.B.light_area((0, 20, 20), (1, 74, 27), 20, 5e4, (1, 0.66, 0.36))
    S.B.light_area((-40, 40, 60), (1, 74, 27), 24, 9e4, (0.65, 0.5, 1))
    S.B.light_area((-14, -30, 24), (0, 0, 13), 8, 1.3e4, (1, 0.88, 0.76))
    S.B.light_area((16, 12, 24), (0, 0, 13), 6, 2.6e4, (0.5, 0.8, 1))
    return (56, 220)


def s_roake():
    """At her set, the dishes she listened with behind her, candles before."""
    open_scene((0.05, 0.05, 0.10), (0, -40, 13), (0, 0, 7.6), 48)
    S.ground(["ter_rego1", "ter_rego3", "ter_rego2"], "ter_rego2", 3, 28)
    person(["folk_c_roake_idle", "folk_c_roake_a_fold", "folk_head_c_roake"], (0, 0, 0), -12, 20)
    for x, y, h, r in ((-15, 30, 24, 30), (17, 42, 27, -30), (-32, 70, 30, 20), (3, 80, 28, 0)):
        A.stand("lm_megadish", (x, y, 0), r, h)
    for x in (-10, 10):
        A.stand("int_clut_crates", (x, -1, 0), x * 3, 7.4)
    for x, h in ((-11.6, 4.4), (-8.8, 3.4), (8.4, 4.0), (11.4, 4.8)):
        A.stand("mem_lights_0", (x, -2, 7.0), x * 9, h)
        S.B.light_point((x, -4, 10), 500, (1, 0.6, 0.25), 0.4)
    S.B.light_area((-12, -26, 22), (0, 0, 13), 6, 1.1e4, (1, 0.86, 0.72))
    S.B.light_area((14, 14, 22), (0, 0, 14), 6, 2.4e4, (0.65, 0.35, 1))
    S.B.light_area((-15, 14, 16), (0, 0, 14), 6, 1.4e4, (0.3, 0.7, 1))
    return (46, 150)


def s_home_front():
    """The ones nearest, backs to us, hands up."""
    open_scene((0.12, 0.06, 0.16), (0, -54, 15), (0, 0, 9.5), 38)
    rng = np.random.default_rng(9)
    for i in range(9):
        x = (i - 4) * 5.0 + rng.uniform(-0.8, 0.8)
        oruun((x, -14 + abs(x) * -0.12, -3.2 + abs(x) * 0.02), 180 - x * 1.4 + rng.uniform(-14, 14), 10, rng, ["wave0", "wave1"][i % 2])
    for x in (-22, 22):
        A.stand("or_lantern", (x, -14, 0), 0, 11)
        S.B.light_point((x * 0.86, -16, 4), 2600, (1, 0.6, 0.25), 0.8)
    S.B.light_area((0, 24, 26), (0, -14, 0), 12, 6e4, (1, 0.70, 0.35))
    S.B.light_area((-30, -10, 20), (0, -14, 0), 10, 2.4e4, (0.6, 0.45, 1))
    return None


# scene, sky (top to foot), a planet (picture, x, y, across, tint, how much of
# it), stars, haze (top, foot, how much), the ring of light (x, y, radius,
# colour), sparks (colour, how many)
SCENES = {
    "ivy": (s_ivy, [(0, (6, 10, 30)), (0.5, (22, 62, 74)), (1, (60, 120, 92))], ("planet_frozen", 0.60, 0.30, 900, (150, 235, 190), 0.45), 420,
            ((30, 84, 92), (70, 130, 100), 0.72), None, ((150, 255, 170), 90)),
    "tinman": (s_tinman, [(0, (20, 6, 8)), (0.5, (120, 34, 10)), (1, (255, 130, 40))], None, 0,
               ((90, 24, 10), (235, 104, 30), 0.60), None, ((255, 190, 90), 260)),
    "home": (s_home_back, [(0, (20, 12, 56)), (0.45, (96, 44, 128)), (0.8, (236, 116, 128)), (1, (255, 196, 140))], ("planet_gas", 0.24, 0.27, 620, (240, 170, 190), 0.35), 520,
             ((110, 60, 140), (240, 140, 130), 0.55), None, ((255, 214, 130), 150)),
    "after_home": (s_after_home, [(0, (16, 10, 52)), (0.45, (92, 40, 130)), (0.8, (236, 110, 130)), (1, (255, 196, 140))], ("planet_gas", 0.70, 0.36, 560, (240, 170, 190), 0.35), 420,
                   ((110, 60, 140), (240, 140, 130), 0.55), None, ((255, 214, 130), 120)),
    "roake": (s_roake, [(0, (8, 6, 30)), (0.5, (54, 26, 92)), (1, (170, 84, 90))], ("planet_frozen", 0.74, 0.22, 420, (200, 170, 255), 0.5), 420,
              ((44, 26, 84), (130, 70, 100), 0.6), None, ((255, 190, 100), 80)),
}
# name: what is cut in voxels: (text, letters this many voxels high, face,
# side, edge), then lines of lettering: over the title and under it
WORDS = {
    "ivy": ([("IVY SORROW", 15, "helix_white", "red", "red_glow"), ("DUG HER OWN GRAVE", 11, "red", "red", "helix_white")], "THE VEIL SLEEPS EASY TONIGHT",
            ["SHE BURIED EVERY PILOT WHO CAME LOOKING", "THEN ONE OF THEM DUG BACK"], (214, 255, 222), (6, 20, 22), "red"),
    "tinman": ([("THE TINMAN", 15, "atlas_cream", "rust", "window"), ("SOLD FOR SCRAP", 12, "hazard", "rust", "window")], "LAST SHIFT AT THE OLD SMELTER",
               ["HE MELTED DOWN WHOLE CREWS FOR PARTS", "SOMEBODY TURNED THE HEAT UP ON HIM"], (255, 236, 206), (30, 8, 4), "orange"),
    "home": ([("BROUGHT HER HOME", 11, "atlas_cream", "rust", "window"), ("AND ALL FORTY SANG", 11, "gold", "rust", "window")], "THE SIXTH SHIP IS BACK AT CROSSROADS",
             ["FORTY SINGERS WENT OUT. FORTY CAME IN.", "ONE PILOT FLEW HER WING THE WHOLE WAY"], (255, 240, 214), (36, 12, 44), "yellow"),
    "after_home": ([("SHE'S", 13, "atlas_cream", "umbra_violet", "helix_cyan"), ("HOME", 15, "gold", "rust", "window")], "THE LOST SIXTH SHIP",
                   ["FORTY ABOARD. ALL FORTY.", "COME AND HEAR THEM SING", "CROSSROADS RING, EVERY NIGHT"], (255, 240, 214), (30, 10, 46), "violet"),
    "roake": ([("SELA ROAKE", 13, "atlas_cream", "gold2", "window")], "IN MEMORY OF CAPTAIN",
              ["SHE HEARD IT FIRST", "PIRATE. LISTENER. KEEPER OF HALF A SONG.", "LEAVE A LIGHT. TURN YOUR RADIO ON."], (255, 238, 208), (16, 8, 30), "yellow"),
}

# ----------------------------------------------------------------- lettering


def cut_title(name):
    """The big words as a block of voxels, like the title of the game."""
    lines = WORDS[name][0]
    M = S.V.M
    rows = []
    for text, tall, face, side, edge in lines:
        f = S.P.exo(200)
        bb = f.getbbox(text)
        im = Image.new("L", (bb[2] - bb[0] + 40, bb[3] - bb[1] + 40), 0)
        ImageDraw.Draw(im).text((20 - bb[0], 20 - bb[1]), text, font=f, fill=255)
        k = 2 * tall / (bb[3] - bb[1])
        a = np.asarray(im.resize((int(im.width * k), int(im.height * k)), Image.BOX)) > 118
        rows.append((np.pad(a, 5)[::-1].T, face, side, edge))
    wide = max(a.shape[0] for a, *_ in rows)
    S.RES = (1400, 760)
    S.stage((0.10, 0.10, 0.14))
    from scipy.ndimage import binary_dilation as grow
    z = 0.0
    for a, face, side, edge in rows[::-1]:            # each line as wide as the widest
        g = np.zeros((*a.shape, 18), np.uint8)
        back = grow(a, iterations=4)
        g[back, 0:5] = M["umbra_black"]
        g[back & ~grow(a, iterations=2), 4] = M[edge]
        g[a, 5:17] = M[side]
        g[a, 17] = M[face]
        g[a & ~grow(~a, iterations=1), 17] = M[face]
        k = wide / a.shape[0]
        ob = S.B.fast_mesh(g, "word")
        ob.rotation_euler = (math.radians(90), 0, 0)
        ob.scale = (k, k, k)
        ob.location = (0, 0, z + a.shape[1] * k / 2)
        z += (a.shape[1] - 8) * k
    span = max(wide, z * 1400 / 760) * 1.10
    d = span * 70 / 36
    mid = (0, 0, z / 2 + 2)
    S.B.light_area((-wide * 0.4, -wide * 0.9, z + wide * 0.5), mid, wide * 0.7, 13.0 * wide * wide, (1, 0.98, 0.95))
    S.B.light_area((wide * 0.7, -wide * 0.3, -wide * 0.2), mid, wide * 0.4, 6.0 * wide * wide, (1, 0.6, 0.5))
    S.B.camera((-d * 0.07, -d, z / 2 - d * 0.13), mid, lens=70)
    S.B.OUT = S.KEEP
    S.B.render("title_" + name, glow=0.25)


def lettering(im, name, foot):
    """The title over its own shadow, the line above it, the lines below."""
    _cut, over, under, ink, dark, _c = WORDS[name]
    t = Image.open(os.path.join(S.KEEP, "title_%s.png" % name)).convert("RGBA")
    t = t.crop(t.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox())
    wide = W - 2 * RIM - 76
    t = S.P.bloom(t.resize((wide, t.height * wide // t.width), Image.LANCZOS), 0.92, (4, 14), 0.35)
    fonts = [S.fit(S.P.raj, line, W - 2 * RIM - 130, 58) for line in under]
    y = foot - sum(f.size + 4 for f in fonts) - t.height - 16
    s = Image.new("L", im.size, 0)
    s.paste(t.getchannel("A"), (RIM + 38, y))
    s = s.filter(ImageFilter.MaxFilter(15)).resize((W // 4, H // 4)).filter(ImageFilter.GaussianBlur(9)).resize((W, H)).point(lambda v: int(v * 0.86))
    im.paste(Image.new("RGBA", im.size, dark + (255,)), (0, 0), s)
    im.alpha_composite(t, (RIM + 38, y))
    S.TUBES[:] = []
    f = S.fit(S.P.raj, over, W - 2 * RIM - 200, 52)
    S.words(im, over, f, W / 2, y - f.size + 2, ink, dark, 4)
    y += t.height + 12
    for line, f in zip(under, fonts):
        S.words(im, line, f, W / 2, y, ink, dark, 4)
        y += f.size + 4
    return im


# ------------------------------------------------------------------- paint


def render(name, scene):
    S.RES = (W, H)
    air = scene()
    S.B.OUT = S.KEEP
    S.B.render(name, glow=0.35)
    if air:
        import brand_scenes as BS
        S.B.OUT, keep = S.KEEP, S.B.OUT
        BS.depth(name, *air)
        S.B.OUT = keep


def sky(name):
    """What is behind the scene: a graded sky, stars, a planet."""
    _s, stops, planet, stars, _haze, _ring, _sparks = SCENES[name]
    im = S.P.vgrad(W, H, stops).convert("RGBA")
    rng = np.random.default_rng(4)
    dr = ImageDraw.Draw(im)
    for _ in range(stars):
        x, y, s = rng.uniform(0, W), rng.uniform(0, H * 0.62) ** 1.0, rng.integers(1, 4)
        dr.rectangle([x, y, x + s, y + s], fill=(255, 255, 255, 255))
    if planet:
        pic, x, y, d, tint, mix = planet
        p = S.P.render(pic)
        p = p.crop(p.getbbox()).resize((d, d), Image.LANCZOS)
        a = np.asarray(p).astype(np.float32)
        a[..., :3] = a[..., :3] * (1 - mix) + np.array(tint) * mix * (0.35 + 0.65 * a[..., :3].mean(2, keepdims=True) / max(1.0, float(np.quantile(a[..., :3], 0.97))))
        halo = Image.new("L", (W // 4, H // 4), 0)
        ImageDraw.Draw(halo).ellipse([(x * W - d * 0.56) / 4, (y * H - d * 0.56) / 4, (x * W + d * 0.56) / 4, (y * H + d * 0.56) / 4], fill=150)
        im.alpha_composite(G.flat(halo.filter(ImageFilter.GaussianBlur(20)).resize((W, H), Image.BICUBIC), tint))
        lay = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        lay.paste(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA"), (int(x * W - d / 2), int(y * H - d / 2)))
        im.alpha_composite(lay)
    return im


def scene(name, pic):
    """The render in its own air, before its sky."""
    top, foot, k = SCENES[name][4]
    r = Image.open(os.path.join(S.KEEP, pic + ".png")).convert("RGBA").resize((W, H), Image.LANCZOS)
    d = Image.open(os.path.join(S.KEEP, pic + "_d.png")).convert("L").resize((W, H), Image.LANCZOS)
    m = (np.asarray(d).astype(np.float32)[..., None] / 255) ** 0.9 * k
    a = np.asarray(r).astype(np.float32).copy()
    a[..., :3] = a[..., :3] * (1 - m) + np.asarray(S.P.vgrad(W, H, [(0, top), (1, foot)])).astype(np.float32) * m
    im = sky(name)
    im.alpha_composite(S.P.bloom(Image.fromarray(a.astype(np.uint8), "RGBA"), 0.80, (5, 18, 50), 0.6))
    return im


def sparks(im, name, sd=2):
    col, n = SCENES[name][6]
    rng = np.random.default_rng(sd)
    m = Image.new("L", im.size, 0)
    dr = ImageDraw.Draw(m)
    for _ in range(n):
        x, y, s = rng.uniform(0, W), H * rng.uniform(0.05, 0.95), rng.choice([2, 3, 3, 4, 6])
        dr.rectangle([x, y, x + s, y + s], fill=int(rng.uniform(120, 255)))
    return S.light(im, m, col, tuple(int(v * 0.5 + 127) for v in col), 0.5, (3, 9, 20))


def brushed(sd):
    """The shape a mural has on the wall: broad strokes to a rough edge, runs
    of paint under it and flecks round it."""
    rng = np.random.default_rng(sd)
    m = Image.new("L", (W, H), 0)
    dr = ImageDraw.Draw(m)
    foot = H - 104
    y = RIM
    while y < foot - 8:
        h = rng.uniform(16, 44)
        dr.rounded_rectangle([RIM - rng.uniform(0, 26), y, W - RIM + rng.uniform(0, 26), min(foot, y + h + 5)], 7, fill=255)
        y += h
    dr.rectangle([RIM + 6, RIM, W - RIM - 6, foot - 4], fill=255)
    m = G.drips(m, 26, sd, 88)
    dr = ImageDraw.Draw(m)
    for _ in range(120):
        side = rng.integers(2)
        x = rng.uniform(4, RIM) if side else W - rng.uniform(4, RIM)
        r = rng.uniform(1, 4.5)
        yy = rng.uniform(20, H - 70)
        dr.ellipse([x - r, yy - r, x + r, yy + r], fill=255)
    return m


def out(im, name, sd, shape=None, worn=0.16):
    """On to the wall: cut to its brushed shape, the wall coming through where
    it is worn, scaled down whole so layers painted apart still fit."""
    a = np.asarray(im).copy().astype(np.float32)
    n = G.noise(W, H, 5, sd) * 0.5 + G.noise(W, H, 44, sd + 1) * 0.5
    a[..., 3] *= np.clip(1.06 - np.clip((n - 0.66) * 3.4, 0, 1) * worn, 0, 1)
    if shape is not None:
        a[..., 3] *= np.asarray(shape).astype(np.float32) / 255
    im = Image.fromarray(a.astype(np.uint8), "RGBA").resize((OUT_W, OUT_W * H // W), Image.LANCZOS)
    im.save(os.path.join(S.OUT, name + ".webp"), quality=90)
    print("painted", name, im.size)


def tube_edge(im, name, sd):
    """A line of neon run round the paint, in two lengths, on the wall itself."""
    c = G.CAN[WORDS[name][5]]
    rng = np.random.default_rng(sd)
    m = Image.new("L", im.size, 0)
    dr = ImageDraw.Draw(m)
    a, b = RIM - 14, H - 92
    g = rng.uniform(0.25, 0.4)
    dr.line([(a, H * g), (a, a), (W * (0.5 + g), a)], fill=255, width=9, joint="curve")
    dr.line([(W - a, H * (1 - g)), (W - a, b), (W * (0.5 - g), b)], fill=255, width=9, joint="curve")
    return S.light(im, m, c, tuple(int(v * 0.25 + 190) for v in c), 1.0, (5, 14, 34))


def boss(key):
    paper(MURAL, 46)
    name = "mural_" + key
    if not S.PAINT:
        render(name, SCENES[key][0])
        cut_title(key)
    sd = sum(map(ord, key))
    im = S.P.vignette(sparks(scene(key, name), key), 0.34)
    S.shade(im, (0, H - 700, W, 700), WORDS[key][4], 0.92, "b")
    im = lettering(im, key, H - 128)
    a = np.asarray(im).copy()
    a[..., 3] = np.asarray(brushed(sd))
    out(tube_edge(Image.fromarray(a, "RGBA"), key, sd), name, sd)


def you(key):
    paper(MURAL, 46)
    if not S.PAINT:
        render("you_%s_back" % key, SCENES[key][0])
        render("you_%s_front" % key, FRONTS[key])
        cut_title(key)
    sd = sum(map(ord, key))
    im = S.P.vignette(sparks(scene(key, "you_%s_back" % key), key), 0.30)
    a = np.asarray(im).copy()
    shape = brushed(sd)
    a[..., 3] = np.asarray(shape)
    out(tube_edge(Image.fromarray(a, "RGBA"), key, sd), "you_%s_back" % key, sd)
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    im.alpha_composite(S.P.bloom(Image.open(os.path.join(S.KEEP, "you_%s_front.png" % key)).convert("RGBA").resize((W, H), Image.LANCZOS), 0.8, (5, 16, 40), 0.5))
    S.shade(im, (0, H - 560, W, 560), WORDS[key][4], 0.94, "b")
    out(lettering(im, key, H - 128), "you_%s_front" % key, sd, shape)


def framed(key, name, size, small, tubes):
    """The same kind of picture as a poster behind glass."""
    paper(size, 12)
    if not S.PAINT:
        render(name, SCENES[key][0])
        cut_title(key)
    im = S.P.vignette(sparks(scene(key, name), key), 0.34)
    n = int(H * 0.5)
    S.shade(im, (0, H - n, W, n), WORDS[key][4], 0.92, "b")
    im = lettering(im, key, H - 26)
    if key in MEMORIALS:                       # the black ribbon over one corner
        dr = ImageDraw.Draw(im)
        dr.polygon([(W - 300, 0), (W - 190, 0), (W, 190), (W, 300)], fill=(8, 8, 12, 255))
        for a in (290, 200):
            dr.line([(W - a, 0), (W, a)], fill=(196, 160, 90, 255), width=4)
    S.neon_frame(im.convert("RGB").resize(small, Image.LANCZOS), *tubes).save(os.path.join(S.OUT, name + ".webp"), quality=90)
    print("painted", name)


def poster(key):
    framed(key, key, (768, 1536), (384, 768), A.TUBES["violet"])


def memorial(key):
    framed(key, "mem_" + key, (900, 1172), (512, 667), ((255, 190, 90), A.TUBES[MEMORIALS[key]][0]))


FRONTS = {"home": s_home_front}
YOU = ["home"]
BOSSES = ["ivy", "tinman"]
SPOILED = {                      # poster: (what is sprayed over it, its paint)
    "vote_concord_3": ("WHAT WAS|IN THE|VAULT?", "lime", [("20 YEARS IN A BOX", 0.80, 0.90, 4, "pink"), ("ASK HOLT", 0.52, 0.10, 6, "cyan")]),
}
MEMORIALS = {"roake": "violet"}     # who: the other light of its frame
POSTERS = ["after_home"]             # new ones: after_<deed>


def tube(im, mask, col, power=1.0):
    c = G.CAN[col]
    return S.light(im, mask, c, tuple(int(v * 0.25 + 190) for v in c), power, (6, 18, 52))


def sprayed(im, m, col):
    """Letters somebody sprayed over a poster, still wet."""
    lay = G.flat(m.filter(ImageFilter.GaussianBlur(7)).point(lambda v: int(v * 0.6)), (10, 14, 10))
    lay.alpha_composite(G.flat(m.filter(ImageFilter.MaxFilter(9)), (12, 14, 20)))
    core = np.asarray(tube(lay, m, col, 0.45)).copy()
    core[np.asarray(m) > 128] = (*G.CAN[col], 255)
    im.alpha_composite(Image.fromarray(core, "RGBA"))


def spoiled(key):
    """The poster still hangs, but nobody reads it now."""
    text, col, more = SPOILED[key]
    im = Image.open(os.path.join(S.OUT, key + ".webp")).convert("RGBA")
    face = np.asarray(im.getchannel("A"))
    w, h = im.size
    for t, wide, y, turn, c in more:
        m = Image.new("L", (w * 2, h * 2), 0)
        f = S.fit(lambda s: G.font("sedgwick-ave-display", s), t, w * 2 * wide, 150)
        bb = f.getbbox(t)
        lay = Image.new("L", (w * 2, 400), 0)
        ImageDraw.Draw(lay).text((w - (bb[0] + bb[2]) / 2, 200 - (bb[1] + bb[3]) / 2), t, font=f, fill=255, stroke_width=2)
        m.paste(lay.rotate(turn, Image.BICUBIC), (0 if wide > 0.6 else int((0.5 - wide / 2) * w), int(h * 2 * y) - 200))
        sprayed(im, G.drips(m, 4, 3, 70).resize((w, h), Image.LANCZOS), c)
    m = Image.new("L", (w * 2, h * 2), 0)
    dr = ImageDraw.Draw(m)
    for i, t in enumerate(text.split("|")):
        f = S.fit(lambda s: G.font("permanent-marker", s), t, w * 2 - 260, 330)
        bb = f.getbbox(t)
        dr.text((w - (bb[0] + bb[2]) / 2 + (i % 2 * 40 - 20), h * 2 * (0.24 + 0.215 * i) - bb[1]), t, font=f, fill=255)
    sprayed(im, G.drips(m, 14, 5, 170).rotate(5, Image.BICUBIC).resize((w, h), Image.LANCZOS), col)
    a = np.asarray(im).copy()
    a[..., 3] = np.maximum(a[..., 3] * (face > 0), face)
    Image.fromarray(a, "RGBA").save(os.path.join(S.OUT, "spoiled_" + key + ".webp"), quality=90)
    print("painted spoiled_" + key)


ALL = {}
for table, fn, pre in ((BOSSES, boss, "mural_"), (YOU, you, "you_"), (POSTERS, poster, ""), (SPOILED, spoiled, "spoiled_"), (MEMORIALS, memorial, "mem_")):
    for key_ in table:
        ALL[pre + key_] = (fn, key_)

if __name__ == "__main__":
    os.makedirs(S.KEEP, exist_ok=True)
    for nm in [a for a in sys.argv[1:] if not a.startswith("--")] or list(ALL):
        ALL[nm][0](ALL[nm][1])
