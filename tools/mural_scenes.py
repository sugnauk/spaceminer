"""The scenes of the murals, story posters and memorials that murals.py paints,
and what is written on them. Each scene builds the game's own models round the
origin, seen from -y, and returns how far off its air starts and ends.
"""
import json
import math
import os
import subprocess

import numpy as np

import posters as S
import posters_ads as A

VOX = 1.5                        # limbs.gd: a voxel in the game's units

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


def bent(ob, b):
    """A model bent across its y, as godot/src/art/bent.gd bends it."""
    ob.data = ob.data.copy()
    v = np.empty(len(ob.data.vertices) * 3, np.float32)
    ob.data.vertices.foreach_get("co", v)
    v = v.reshape(-1, 3)
    k = np.array(b["knots"])
    to = b["from"] + b["step"] * np.arange(len(k))
    y = -v[:, 1]                                       # the game's y runs the other way
    at = np.interp(y, k[:, 0], np.arange(len(k)))
    up, tilt, back = (np.interp(at, np.arange(len(k)), k[:, i]) for i in (1, 2, 3))
    v[:, 2] += up + tilt * v[:, 0]
    v[:, 0] += back
    v[:, 1] = -np.interp(at, np.arange(len(k)), to)
    ob.data.vertices.foreach_set("co", v.ravel())
    ob.data.update()


def body(boss, pose, at, yaw, high, heat=0, tilt=0.0):
    """A boss in a pose of their duel, `high` units from floor to crown, or a
    giant beast in one of giant_sheet.gd's, `high` for its highest part. yaw 0
    faces the camera."""
    from mathutils import Matrix, Vector
    path = os.path.join(S.KEEP, "pose_%s_%s_%d.json" % (boss, pose, heat))
    if not os.path.exists(path):
        subprocess.run(["godot", "--headless", "--path", os.path.join(S.ROOT, "godot"), "-s", "res://tools/pose_dump.gd", "--", path, boss, pose, str(heat)],
                       check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    rows = json.load(open(path))
    head = max([r[1][2] for r in rows if r[0].endswith("_head") and "gb_" not in r[0]] or [max(r[1][2] for r in rows)]) + 14
    k = high / head
    flip = Matrix.Diagonal((1, -1, 1, 1))              # the game's y runs towards the camera
    base = Matrix.Translation(at) @ Matrix.Rotation(math.radians(yaw - 90), 4, "Z") @ Matrix.Rotation(math.radians(tilt), 4, "Y") @ Matrix.Scale(k, 4)
    for name, p, way, pivot, size, *bend in rows:
        name = name[3:]
        f = S.B.fine("vx_" + name)
        turn = Matrix(way).transposed().to_4x4()
        part = Matrix.Translation(p) @ turn @ Matrix.Translation(Vector(pivot) * -VOX) @ Matrix.Scale(VOX * f, 4)
        part = Matrix.Translation(p) @ Matrix.Scale(size, 4) @ Matrix.Translation(p).inverted() @ part
        ob = mesh(name)
        if bend:
            bent(ob, bend[0])
        ob.matrix_world = base @ flip @ part @ flip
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


HIGH = ((0, -52, 15), (0, 0, 8.2), 42)        # from a little above: whoever it is fills the upper part, the words get the rest
AIR = (58, 190)


def studio(key, left, right, power=1.0, z=14):
    """The three lights on whoever it is about."""
    S.B.light_area((-16, -34, 34), (0, 0, z), 8, 3e4 * power, key)
    S.B.light_area((20, 24, 34), (0, 0, z), 10, 5.5e4 * power, right)
    S.B.light_area((-24, 20, 22), (0, 0, z), 9, 3.5e4 * power, left)


def rows(name, spots, high, light=None, e=2500):
    """The same thing again and again: (x, y, turn)."""
    for x, y, yaw in spots:
        A.stand(name, (x, y, 0), yaw, high)
        if light:
            S.B.light_point((x, y - 2.5, high * 0.7), e, light, 1)


def s_dax():
    """A dark hold full of other people's freight, his rail gun up."""
    open_scene((0.03, 0.05, 0.08), *HIGH)
    S.ground(["gunmetal", "gunmetal2", "gunmetal"], "gunmetal2", 0, 2)
    rng = np.random.default_rng(4)
    for y in (14, 28, 44, 62, 84):
        for sd in (-1, 1):
            x = sd * (12 + y * 0.22)
            for k in range(1 + rng.integers(3)):
                A.stand("dax_crate_%d" % rng.integers(3), (x + sd * k * 9.5, y, 0), rng.uniform(-8, 8), 8)
                if rng.random() < 0.6:
                    A.stand("dax_crate_%d" % rng.integers(3), (x + sd * k * 9.5, y, 8), rng.uniform(-14, 14), 7.4)
    for y in (22, 52, 90):
        for x in (-6, 6):
            A.stand("dax_gate", (x * (1 + y * 0.01), y + 4, 0), 0, 16)
            S.B.light_point((x, y, 9), 6000, (0.15, 0.7, 1), 1)
    for x, y in ((-9, 2), (9.6, 4)):
        A.stand("dax_breaker_1", (x, y, 0), 0, 7)
        S.B.light_point((x, y - 3, 6), 2200, (1, 0.35, 0.1), 0.6)
    body("dax", "aim", (0, 0, 0), 28, 20, 1)
    studio((0.95, 0.95, 1), (1, 0.4, 0.15), (0.15, 0.7, 1))
    return AIR


def s_vesna():
    """Her camp by night: she comes down out of the dark with her wings open."""
    open_scene((0.05, 0.05, 0.10), *HIGH)
    at = S.ground(["ter_sand", "ter_dirt", "ter_dust"], "ter_dirt", 4, 14)
    rng = np.random.default_rng(5)
    for x, y in ((-15, 14), (15, 16), (-24, 38), (25, 42), (-9, 60), (12, 66)):
        A.stand("vk_mast_0", (x, y, at(x, y)), 0, 26)
        S.B.light_point((x, y - 3, 23), 9000, (1, 0.62, 0.25), 1)
    for x, y, yaw in ((-10, 5, 12), (11, 7, -14), (-20, 24, 30), (19, 28, -30), (0, 40, 0), (-32, 54, 10), (34, 58, -10)):
        A.stand("vk_slab_%d" % rng.integers(2), (x, y, at(x, y) - 0.3), yaw, 7)
    for x, y in ((-30, 74), (30, 80), (4, 92)):
        A.stand("dw_tent_c", (x, y, at(x, y) - 0.3), 0, 11)
    body("vesna", "glide", (0, 0, 3.5), -12, 17)
    studio((1, 0.9, 0.8), (1, 0.55, 0.2), (0.45, 0.6, 1), 1.1, 17)
    return AIR


def s_king():
    """The hall of the last throne: braziers, black pillars, husks on their
    knees, and him with his keel of a sword planted."""
    open_scene((0.03, 0.02, 0.06), (0, -54, 16), (0, 0, 9), 42)
    S.ground(["umbra_black", "gunmetal2", "umbra_black"], "umbra_black", 0, 2)
    for y in (16, 34, 54, 76):
        rows("king_pillar_0", ((-19 - y * 0.05, y, 0), (19 + y * 0.05, y, 0)), 30)
    rows("king_brazier_1", ((-12.5, 6, 0), (12.5, 6, 0), (-13, 26, 0), (13, 26, 0), (-14, 46, 0), (14, 46, 0)), 8.5, (0.62, 0.2, 1), 5000)
    A.stand("king_throne", (0, 62, 0), 0, 34)
    S.B.light_point((0, 50, 16), 3e4, (0.6, 0.2, 1), 3)
    rng = np.random.default_rng(3)
    for x, y in ((-8.5, 13), (8.5, 14), (-9, 20), (9, 21), (-6.5, 34), (6.5, 35), (-10, 38), (10, 39)):
        A.stand("king_husk_%d" % rng.integers(3), (x, y, 0), -x * 3, 7)
    body("king", "rage", (0, 0, 0), -10, 21, 1)
    studio((1, 0.88, 0.82), (0.7, 0.2, 1), (0.35, 0.5, 1), 1.25)
    return (60, 170)


def s_keeper():
    """The Gravekeeper's rows of boxes, candles, and the bell."""
    open_scene((0.03, 0.06, 0.08), *HIGH)
    S.ground(["gunmetal2", "ter_scorch", "gunmetal2"], "gunmetal2", 0, 2)
    rng = np.random.default_rng(6)
    for j, y in enumerate((8, 20, 33, 48, 66, 88)):
        for x in range(-4, 5):
            if abs(x) < 1 or (abs(x) < 2 and y < 12):
                continue
            A.stand("keep_slab" if (x + j) % 3 else "keep_rack", (x * 8.4, y, 0), rng.uniform(-6, 6), 7 if (x + j) % 3 else 13)
    for x, y in ((-8, -2), (8.6, -1), (-13, 5), (13.6, 6), (-6, 14), (6.4, 15), (-16, 26), (16, 27), (-5, 30), (5, 32)):
        A.stand("keep_candles_1", (x, y, 0), rng.uniform(0, 360), 3.2)
        S.B.light_point((x, y - 1, 4.4), 900, (1, 0.62, 0.22), 0.4)
    A.stand("keep_bell", (0, 44, 0), 0, 26)
    S.B.light_point((0, 36, 14), 1.4e4, (0.3, 0.9, 1), 3)
    body("keeper", "toll_up", (0, 0, 0), -14, 20, 1)
    studio((1, 0.92, 0.84), (0.2, 0.9, 1), (0.4, 0.75, 1), 1.0)
    return AIR


def s_malo():
    """His yard, a banner of each side he sold, the saw gun going."""
    open_scene((0.12, 0.07, 0.04), *HIGH)
    at = S.ground(["ter_dirt", "rust", "ter_dirt2"], "ter_dirt", 3, 9)
    rng = np.random.default_rng(8)
    for x, y, yaw in ((-14, 10, 20), (14, 12, -20), (-27, 24, 40), (27, 26, -40), (-10, 34, 0), (12, 38, 0), (-38, 48, 20), (38, 50, -20), (0, 60, 0)):
        A.stand("rm_wall_%d" % rng.integers(2), (x, y, at(x, y) - 0.4), yaw, 9)
    for x, y in ((-11, 6), (-21, 40)):
        A.stand("rm_pole_l", (x, y, at(x, y)), 0, 25)
    for x, y in ((11.5, 7), (22, 42)):
        A.stand("rm_pole_r", (x, y, at(x, y)), 0, 25)
    for x, y, h in ((-18, 2, 6), (17, 3, 7), (-30, 34, 14), (31, 36, 15), (6, 74, 18)):
        A.stand("rm_heap", (x, y, at(x, y) - 0.4), x * 20, h)
    for x, y in ((-7.5, 3), (8, 4), (-16, 20), (17, 22)):
        A.stand("fo_drumfire" if os.path.exists(os.path.join(S.ROOT, "art", "voxel", "source", "vx_fo_drumfire.vox")) else "ph_drumfire", (x, y, at(x, y)), 0, 4.6)
        S.B.light_point((x, y - 2, 6.4), 2600, (1, 0.5, 0.15), 0.6)
    body("malo", "hoof_up", (0, 0, 0), -16, 18.5)
    studio((1, 0.86, 0.7), (0.35, 0.65, 1), (1, 0.45, 0.15), 1.1)
    return AIR


def s_vale():
    """The back office: gold, safes, a desk, and his good manners."""
    open_scene((0.05, 0.05, 0.04), *HIGH)
    S.ground(["umbra_black", "corv_gold2", "umbra_black", "umbra_black"], "umbra_black", 0, 5)
    for y in (18, 36, 58, 84):
        rows("vale_safe_0", ((-14 - y * 0.1, y, 0), (14 + y * 0.1, y, 0), (-25 - y * 0.1, y, 0), (25 + y * 0.1, y, 0)), 13)
    rows("vale_lamp_1", ((-9.5, 5, 0), (9.5, 5, 0), (-10, 25, 0), (10, 25, 0), (-11, 46, 0), (11, 46, 0)), 13, (1, 0.72, 0.28), 4600)
    A.stand("vale_desk", (0, 30, 0), 0, 9)
    rng = np.random.default_rng(2)
    for _ in range(70):
        x, y = rng.uniform(-16, 16), rng.uniform(-8, 26)
        A.stand("vale_coin", (x, y, 0 if rng.random() < 0.6 else rng.uniform(4, 24)), rng.uniform(0, 360), 0.9)
    body("vale", "bow", (0, 0, 0), -18, 18)
    studio((1, 0.92, 0.78), (0.3, 1, 0.7), (1, 0.75, 0.3), 1.15)
    return AIR


def s_marshal():
    """The Lens House: panes of glass either side, and light in every one."""
    open_scene((0.08, 0.13, 0.17), *HIGH)
    S.ground(["helix_white2", "helix_white", "helix_white2"], "gunmetal2", 0, 3)
    rng = np.random.default_rng(7)
    for y in (6, 17, 30, 45, 63, 85):
        for sd in (-1, 1):
            A.stand("marsh_pane_%d" % rng.integers(2), (sd * (11.5 + y * 0.12), y, 0), 90 + sd * (28 + rng.uniform(-12, 12)), 17)
            S.B.light_point((sd * (8 + y * 0.12), y - 3, 9), 3000, (0.25, 0.85, 1) if (sd + int(y)) % 2 else (0.8, 0.5, 1), 1)
    A.stand("marsh_lens_1", (0, 30, 0), 0, 5)
    S.B.light_point((0, 30, 12), 1.6e4, (0.7, 0.95, 1), 3)
    rows("marsh_flag", ((-8, 40, 0), (8, 40, 0), (-22, 24, 0), (22, 24, 0)), 22)
    body("marshal", "salute", (0, 0, 0), 24, 18.5)
    studio((1, 0.98, 0.95), (0.2, 0.85, 1), (0.75, 0.5, 1), 1.5)
    return AIR


def s_greenwing():
    """The green dark, her lures lit, her wings out over what she has kept."""
    open_scene((0.03, 0.08, 0.05), *HIGH)
    at = S.ground(["ter_moss", "ter_dirt", "ter_grass2"], "ter_dirt", 4, 21)
    rng = np.random.default_rng(9)
    for x, y in ((-15, 9), (16, 11), (-27, 22), (28, 25), (-12, 32), (14, 36), (-34, 44), (35, 48), (-4, 60), (20, 66), (-20, 70)):
        A.stand("green_trunk_%d" % rng.integers(3), (x, y, at(x, y) - 0.6), rng.uniform(0, 360), rng.uniform(26, 38))
    for x, y in ((-9, 4), (9.6, 5), (-18, 18), (19, 19), (-6, 22), (7, 26), (0, 44), (-22, 50), (24, 54)):
        A.stand("green_lure_%d" % rng.integers(3), (x, y, at(x, y)), rng.uniform(-30, 30), 9)
        S.B.light_point((x, y - 2, 9), 3800, (0.55, 1, 0.3), 0.7)
    for x, y in ((-12, 2), (13, 3), (-9, 14), (11, 17)):
        A.stand("green_cocoon", (x, y, at(x, y)), rng.uniform(-60, 60), 5.5)
    body("greenwing", "wings", (0, 0, 0), -12, 18)
    studio((0.95, 1, 0.85), (0.5, 1, 0.3), (0.25, 0.8, 1), 1.1)
    return AIR


def s_thorn():
    """Out of her own hedge, the pack round her and its eyes behind."""
    open_scene((0.09, 0.03, 0.05), *HIGH)
    at = S.ground(["ter_dirt", "umbra_black", "ter_moss"], "umbra_black", 3, 26)
    rng = np.random.default_rng(10)
    for y in (12, 26, 42, 62):
        for x in range(-5, 6):
            if abs(x) * 7.6 < 9 and y < 40:
                continue
            A.stand(["tt_hedge", "tt_briar", "tt_hedge"][rng.integers(3)], (x * 7.6 + rng.uniform(-1, 1), y, at(x * 7.6, y) - 0.5), rng.uniform(-20, 20), rng.uniform(7, 11))
    for x, y, h in ((-18, 30, 34), (19, 34, 38), (-36, 54, 40), (38, 58, 42), (0, 78, 44)):
        A.stand("tt_tree", (x, y, at(x, y) - 0.6), rng.uniform(0, 360), h)
    for x, y, yaw, n in ((-9.5, 2, -110, "tt_hound_sit"), (10, 3, -70, "tt_hound_sit"), (-15, 9, -80, "tt_hound_0"), (15.5, 10, -100, "tt_hound_2")):
        A.stand(n, (x, y, at(x, y)), yaw, 6.5)
    for x, y in ((-6, 9), (7, 11), (-14, 20), (15, 22)):
        S.B.light_point((x, y, 4), 2200, (1, 0.12, 0.15), 0.6)
    body("thorn", "rage", (0, 0, 0), -16, 17)
    studio((1, 0.88, 0.78), (0.6, 1, 0.25), (1, 0.15, 0.2), 1.1)
    return AIR


def s_warden():
    """The cradle behind the hatchery: eggs to the back wall, and its song."""
    open_scene((0.08, 0.02, 0.05), (0, -54, 16), (0, 0, 9), 42)
    S.ground(["umbra_black", "red_dark", "umbra_black"], "umbra_black", 0, 26)
    rng = np.random.default_rng(12)
    for y in (6, 17, 30, 45, 62, 82):
        for x in range(-4, 5):
            if abs(x) < 2 and y < 40:
                continue
            A.stand("hw_egg_%d" % rng.integers(2), (x * 7.6 + rng.uniform(-1, 1), y, 0), rng.uniform(0, 360), rng.uniform(5.5, 8))
    for x, y in ((-11, 5), (11, 6), (-18, 22), (18, 23), (0, 40), (-24, 48), (24, 50)):
        S.B.light_point((x, y - 3, 6), 4200, (1, 0.3, 0.4) if x < 0 else (1, 0.55, 0.15), 1)
    for y in (20, 44, 70):
        rows("hw_rib", ((-23, y, 0), (23, y, 180)), 34)
    A.stand("hw_nest", (0, 58, 0), 0, 30)
    S.B.light_point((0, 46, 18), 2.6e4, (1, 0.4, 0.25), 3)
    body("warden", "sing", (0, 0, 0), -14, 20)
    studio((1, 0.86, 0.8), (1, 0.5, 0.15), (1, 0.15, 0.35), 1.2)
    return (60, 170)


def s_worm():
    """A Great worm out of the sand over the camp it came for."""
    open_scene((0.16, 0.10, 0.06), (0, -58, 13), (0, 0, 11), 42)
    at = S.ground(["ter_sand", "ter_sand", "ter_dust"], "ter_sand", 6, 30, flat=8)
    rng = np.random.default_rng(1)
    body("worm", "mouth", (-4, 16, -2), 90, 33)
    for x, y, h in ((-26, 40, 10), (30, 50, 13), (-44, 74, 18), (46, 84, 16)):
        A.stand("ter_boulder_0", (x, y, at(x, y) - 2), rng.uniform(0, 360), h)
    A.stand("dw_tent_c", (-11, 0, at(-11, 0)), 20, 5.5)
    A.stand("dw_tent_c", (12, 2, at(12, 2)), -30, 5.5)
    A.stand("ph_drumfire", (-6, -3, at(-6, -3)), 0, 2.2)
    S.B.light_point((-6, -5, 3), 2600, (1, 0.5, 0.15), 0.6)
    A.suited("marine", (5, -4, at(5, -4)), 100, 4.6)
    studio((1, 0.86, 0.66), (1, 0.5, 0.2), (0.6, 0.6, 1), 1.7, 20)
    S.B.light_area((0, -20, 2), (0, 10, 26), 8, 2.4e4, (1, 0.6, 0.3))
    return (70, 210)


def s_hill():
    """A Hillback roaring with its trees and grass still on it, a village under
    its feet."""
    open_scene((0.14, 0.15, 0.16), (0, -58, 12), (0, 0, 9.5), 42)
    at = S.ground(["ter_grass2", "ter_moss", "ter_grass1"], "ter_dirt", 5, 33, flat=14)
    rng = np.random.default_rng(3)
    body("hill", "roar", (0, 16, 0), -34, 27)
    for x, y, h in ((-30, 44, 13), (33, 50, 14), (-44, 70, 16), (48, 78, 17), (-12, 90, 15), (18, 96, 16)):
        A.stand("fl_acacia", (x, y, at(x, y) - 0.4), rng.uniform(0, 360), h)
    A.stand("gb_hill_wreck", (-13, -3, at(-13, -3)), 30, 4.5)
    A.suited("marine", (6, -7, at(6, -7)), 100, 4.0)
    studio((1, 0.94, 0.8), (1, 0.8, 0.4), (0.5, 0.75, 1), 1.9, 16)
    return (70, 210)


def s_kraken():
    """Up through the lake with its arms out, northern lights behind."""
    open_scene((0.06, 0.12, 0.16), (0, -58, 14), (0, 0, 10), 42)
    at = S.ground(["ice_white", "ice_top", "ice_white"], "ice_blue", 2, 35, flat=14)
    rng = np.random.default_rng(2)
    body("krak", "rise", (0, 12, -3), 0, 27)
    for x, y in ((-12, 1), (13, 2), (-19, 14), (20, 16), (-7, -5), (8, -4)):
        A.stand("gb_krak_shard_%d" % rng.integers(4), (x, y, -0.5), rng.uniform(0, 360), rng.uniform(4, 8))
    for x, y in ((-34, 46), (-26, 54), (32, 48), (40, 58), (-46, 66), (24, 70), (52, 80), (-14, 86), (6, 92)):
        A.stand("fl_snowpine", (x, y, at(x, y) - 0.4), rng.uniform(0, 360), rng.uniform(13, 20))
    A.suited("marine", (4.5, -8, 0.3), 100, 4.0)
    studio((0.95, 0.98, 1), (0.2, 1, 0.7), (0.3, 0.7, 1), 1.8, 16)
    S.B.light_point((0, 6, 2), 1.4e4, (0.2, 0.8, 1), 3)
    return (70, 210)


def s_ray():
    """A Storm ray over its spires with its wings up, the storm on them."""
    open_scene((0.10, 0.09, 0.18), (0, -58, 14), (0, 0, 10), 42)
    at = S.ground(["ter_scorch", "ter_basalt", "ter_scorch"], "ter_scorch", 6, 40, flat=9)
    rng = np.random.default_rng(6)
    body("ray", "stone-up", (-3, 12, 10), 30, 12.5, 0, 26)
    for x, y, h in ((-19, 18, 25), (20, 20, 27), (-32, 40, 30), (33, 44, 32), (-13, 62, 26), (16, 70, 30)):
        A.stand("gb_ray_spire_%d_ch" % rng.integers(2), (x, y, at(x, y) - 1), rng.uniform(0, 360), h)
        S.B.light_point((x, y - 5, h * 0.8), 14000, (0.5, 0.55, 1), 1)
    for x, y in ((-12, 0), (13, 1), (-7, -4), (8, -3)):
        A.stand("gb_ray_shard_%d" % rng.integers(4), (x, y, at(x, y) - 0.3), rng.uniform(0, 360), rng.uniform(3, 5))
    for a, b in (((-26, 40, 50), (-19, 18, 25)), ((26, 60, 56), (20, 20, 27)), ((4, 62, 56), (-13, 62, 26))):
        last = a
        for k in range(1, 10):
            p = tuple(a[i] + (b[i] - a[i]) * k / 9 + (rng.uniform(-2.2, 2.2) if k < 9 and i == 0 else 0) for i in range(3))
            S.B.streak(last, tuple(p[i] + (p[i] - last[i]) * 0.3 for i in range(3)), 0.4, 0.4, (0.6, 0.65, 1), 14.0, "bolt%d%d" % (int(a[0]), k))
            last = p
    A.suited("marine", (5, -8, at(5, -8)), 100, 4.0)
    studio((0.95, 0.95, 1), (0.5, 0.5, 1), (0.8, 0.4, 1), 1.8, 16)
    return (70, 210)


def s_stilt():
    """A Stiltwalker stepping out of the wood it was hiding in, a leg up."""
    open_scene((0.07, 0.11, 0.09), (0, -58, 25), (0, 0, 8.5), 42)
    at = S.ground(["ter_moss", "ter_grass2", "ter_moss"], "ter_dirt", 4, 47, flat=14)
    rng = np.random.default_rng(4)
    body("stilt", "walk", (-2, 14, 0), 20, 29)
    for x, y, h in ((-27, 34, 32), (28, 38, 34), (-42, 54, 38), (44, 60, 40), (-20, 74, 36), (22, 80, 38)):
        A.stand("gb_stilt_tree_%d" % rng.integers(2), (x, y, at(x, y) - 1), rng.uniform(0, 360), h)
    for x, y in ((-15, 3), (15, 4), (-20, 12), (21, 14), (-9, -5), (10, -5)):
        A.stand("fl_fern", (x, y, at(x, y) - 0.2), rng.uniform(0, 360), rng.uniform(2.2, 3.4))
    A.suited("marine", (5, 5, at(5, 5)), 100, 4.6)
    studio((1, 0.93, 0.78), (1, 0.75, 0.3), (0.4, 0.9, 0.8), 1.45, 16)
    S.B.light_point((1, -1, 7), 1500, (1, 0.8, 0.3), 0.5)
    return (70, 210)


def s_crab():
    """A Volcano crab over its lava with a claw up, columns of basalt behind."""
    open_scene((0.14, 0.06, 0.05), (0, -58, 14), (0, 0, 10), 42)
    at = S.ground(["ter_basalt", "ter_scorch", "ter_basalt"], "ter_scorch", 4, 44, flat=16)
    rng = np.random.default_rng(8)
    body("crab", "smash", (1, 14, 3), 14, 22.5, 0, 8)
    for x, y, h in ((-25, 34, 26), (27, 38, 30), (-38, 56, 34), (40, 62, 36), (-14, 72, 30), (18, 78, 34)):
        A.stand("gb_crab_col_%d" % rng.integers(2), (x, y, at(x, y) - 1), rng.uniform(0, 360), h)
    for x, y, e in ((-13, 4, 9000), (13, 5, 9000), (0, 16, 14000), (-22, 26, 16000), (24, 28, 16000), (0, 52, 40000)):
        S.B.light_point((x, y, 1.5), e, (1, 0.32, 0.06), 2)
    A.suited("marine", (5, -8, at(5, -8)), 100, 4.0)
    studio((1, 0.9, 0.8), (1, 0.4, 0.12), (0.6, 0.55, 1), 1.8, 14)
    return (70, 210)


def crowd(rng, clear=6.5, deep=(2, 9, 17, 26, 37), pose=None):
    """The forty and those who came to meet them, a way kept open for you."""
    for y in deep:
        n = 8 + int(y * 0.28)
        for i in range(n):
            x = (i - (n - 1) / 2) * 5.0 + rng.uniform(-1, 1)
            if abs(x) >= clear + y * 0.10:
                oruun((x, y + rng.uniform(-2, 2), 0), -x * 1.2 + rng.uniform(-20, 20), rng.uniform(8, 10), rng, pose)


def s_lure():
    """The sixth ship burning bright as she sings the Swarm in; the forty safe
    in front of it."""
    open_scene((0.10, 0.04, 0.08), (0, -54, 15), (0, 0, 9.5), 38)
    rng = np.random.default_rng(16)
    S.ground(["gunmetal", "umbra_black", "gunmetal2"], "gunmetal2", 0, 1)
    A.craft("vx_sixth_ship", (0, 78, 36), (-22, -6, 196), 74)
    for x, z in ((-24, 44), (-6, 37), (16, 32), (30, 28)):
        S.B.blast(int(rng.integers(3, 7)), (x, 70, z), 0.24)
    for loc, rot, long in (((-30, 60, 52), (10, 10, -60), 15), ((28, 64, 50), (-10, 14, -130), 14), ((-34, 74, 26), (6, -8, -40), 13), ((8, 58, 56), (0, 12, -95), 11), ((38, 80, 38), (0, 0, -150), 16), ((-14, 90, 58), (0, 0, -80), 14)):
        A.craft("vx_vharr_interceptor", loc, rot, long, 12, (1, 0.08, 0.12))
    crowd(rng, pose="clasp")
    for x, y in ((-9, 4), (9, 4), (-14, 14), (14, 14), (-19, 27), (19, 27)):
        A.stand("or_lantern", (x, y, 0), 0, 7)
        S.B.light_point((x, y - 2, 7), 900, (1, 0.62, 0.25), 0.5)
    studio((1, 0.86, 0.74), (1, 0.4, 0.15), (0.6, 0.5, 1), 0.9, 8)
    return (62, 230)


def s_trade():
    """The Broodcrown with its doors open, and the forty walking out."""
    open_scene((0.10, 0.02, 0.04), (0, -54, 15), (0, 0, 9.5), 38)
    rng = np.random.default_rng(18)
    S.ground(["umbra_black", "red_dark", "umbra_black"], "umbra_black", 0, 1)
    S.B.mothership("vharr", (0, 150, 34), (0, 20, -90), 0.30)
    S.B.light_point((0, 96, 30), 2.2e5, (1, 0.12, 0.12), 12)
    S.B.light_sun((55, 0, 40), 2.4, (1, 0.45, 0.35), 5)
    for y in (12, 30, 52):
        rows("md_vharr_column", ((-20 - y * 0.12, y, 0), (20 + y * 0.12, y, 0)), 28)
    crowd(rng, pose=None)
    A.stand("light_cradle", (0, 26, 0), 0, 9)
    A.stand("light_lamp", (0, 26, 8), 0, 7)
    S.B.light_point((0, 20, 14), 3e4, (1, 0.92, 0.7), 2)
    studio((1, 0.88, 0.8), (1, 0.8, 0.5), (1, 0.15, 0.2), 0.8, 8)
    return (62, 260)


def s_light():
    """The Light turned right up over Highbank, a beam to every road, and every
    kind of ship steering by it."""
    open_scene((0.07, 0.09, 0.14), (0, -54, 15), (0, 0, 9.5), 38)
    rng = np.random.default_rng(20)
    S.ground(["gunmetal", "corv_gold2", "gunmetal2", "gunmetal"], "gunmetal2", 0, 1)
    A.stand("lane_spire_concord", (0, 62, -2), 30, 34)
    A.stand("light_lamp", (0, 62, 31), 0, 12)
    top = (0, 60, 37)
    S.B.light_point((0, 50, 38), 9e4, (1, 0.9, 0.62), 4)
    for a in (8, 38, 66, 98, 126, 156, 184, 352):
        d = math.radians(a)
        S.B.streak(top, (math.cos(d) * 120, 60, 37 + math.sin(d) * 120), 0.7, 5.0, (1, 0.86, 0.5), 2.2, "ray%d" % a)
    for n, loc, rot, long, c in (("ship_kestrel", (-22, 48, 44), (-20, 0, -40), 12, (1, 0.55, 0.2)), ("rust_capital", (30, 84, 50), (-16, 0, 200), 26, (1, 0.5, 0.2)), ("concord_frigate", (-34, 90, 34), (-14, 0, -20), 24, (0.4, 0.7, 1)),
                                 ("oruun_skiff", (20, 46, 30), (-18, -8, 205), 8, (1, 0.75, 0.35)), ("vharr_corvette", (-14, 78, 60), (-18, 0, -60), 15, (1, 0.1, 0.15)), ("ship_packhorse", (26, 52, 20), (-14, 0, 190), 9, (0.4, 0.8, 1))):
        A.craft("vx_" + n, loc, rot, long, long, c)
    crowd(rng)
    rows("lane_spire_concord", ((-36, 74, 10), (38, 80, 50)), 30, (1, 0.8, 0.4), 5000)
    studio((1, 0.92, 0.78), (1, 0.8, 0.4), (0.4, 0.75, 1), 0.9, 8)
    return (62, 230)


# ------------------------------------------------------- posters after a deed


def s_after_bells():
    """Six bells over the ring, one of them lit, people under it."""
    open_scene((0.05, 0.06, 0.13), (0, -46, 13), (0, 0, 4.6), 50)
    rng = np.random.default_rng(22)
    S.ground(["gunmetal", "umbra_black", "gunmetal2"], "gunmetal2", 0, 1)
    for x, y, h in ((-11, 26, 19), (11, 26, 19), (-17, 44, 22), (17, 44, 22), (-24, 64, 26), (24, 64, 26)):
        A.stand("keep_bell", (x, y, 0), 0, h)
        S.B.light_point((x, y - 5, h * 0.4), 2500, (0.35, 0.6, 1), 1)
    A.stand("keep_bell", (0, 7, 0), 0, 21)
    S.B.light_point((0, 2, 9), 5200, (1, 0.72, 0.32), 1)
    for x, y in ((-7, 0), (7, 0.5), (-10, 5), (10, 6), (-5, 14), (5, 15), (-9, 18), (9, 19)):
        oruun((x, y, 0), 180 - x * 6 if y < 4 else -x * 4, 9.5, rng, "clasp")
        A.stand("mem_lights_%d" % rng.integers(3), (x * 0.72, y - 2.4, 0), 0, 1.8)
        S.B.light_point((x * 0.72, y - 3.4, 2.4), 260, (1, 0.6, 0.25), 0.3)
    S.B.light_area((-14, -30, 24), (0, 0, 13), 8, 1.2e4, (0.9, 0.92, 1))
    S.B.light_area((16, 12, 24), (0, 0, 13), 6, 2e4, (0.4, 0.6, 1))
    return (52, 190)


def s_after_nolight():
    """The Senate's own poster: an empty cradle, two guards, nothing to see."""
    open_scene((0.05, 0.06, 0.09), (0, -46, 13), (0, 0, 4.6), 50)
    S.ground(["gunmetal", "gunmetal2", "gunmetal"], "gunmetal2", 0, 1)
    A.stand("light_cradle", (0, 12, 0), 0, 12)
    S.B.light_point((0, 12, 24), 1.6e4, (1, 0.25, 0.2), 2)
    A.stand("light_door", (0, 44, 0), 0, 34)
    for x in (-6.4, 6.4):
        person(["folk_c_brandt_idle", "folk_c_brandt_a_fold", "folk_head_c_brandt"], (x, 0, 0), -x * 2, 14)
    for y in (22, 40):
        rows("holt_flag", ((-14, y, 0), (14, y, 0)), 24)
    S.B.light_area((-14, -30, 24), (0, 0, 13), 8, 1.7e4, (1, 0.92, 0.86))
    S.B.light_area((16, 12, 24), (0, 0, 13), 6, 2.4e4, (1, 0.3, 0.2))
    return (52, 170)


def s_after_light():
    """The Light over the lanes, every ship on its way."""
    open_scene((0.08, 0.08, 0.12), (0, -46, 13), (0, 0, 7), 50)
    A.stand("lane_spire_concord", (0, 34, -26), 30, 40)
    A.stand("light_lamp", (0, 34, 13), 0, 11)
    S.B.light_point((0, 26, 20), 5e4, (1, 0.9, 0.62), 3)
    for a in (12, 48, 82, 118, 150, 190, 350):
        d = math.radians(a)
        S.B.streak((0, 33, 18.5), (math.cos(d) * 70, 33, 18.5 + math.sin(d) * 70), 0.5, 3.4, (1, 0.86, 0.5), 2.0, "ray%d" % a)
    for n, loc, rot, long, c in (("ship_sparrow", (-7, 6, 14), (-26, 0, 30), 9, (0.4, 0.8, 1)), ("ship_teamster", (9, 14, 9), (-20, 0, 160), 13, (1, 0.6, 0.2)), ("oruun_skiff", (-9, 20, 25), (-20, -8, 20), 7, (1, 0.75, 0.35)),
                                 ("concord_frigate", (15, 60, 36), (-16, 0, 200), 22, (0.4, 0.7, 1)), ("rust_capital", (-22, 80, 8), (-16, 0, -30), 26, (1, 0.5, 0.2))):
        A.craft("vx_" + n, loc, rot, long, long, c)
    S.rocks(22, 5, near=30, size=(1, 5), low=-22, high=34)
    S.lights((1, 0.92, 0.8), (1, 0.75, 0.35), 1.2)
    return (56, 170)


# --------------------------------------------------------------- the dead


def shrine(who, arms, world, build, left, right):
    """A portrait of somebody where they belonged, candles either side."""
    def f():
        open_scene(world, (0, -40, 13), (0, 0, 7.6), 48)
        build(np.random.default_rng(len(who)))
        person(["folk_c_%s_idle" % who, "folk_c_%s_a_%s" % (who, arms), "folk_head_c_%s" % who], (0, 0, 0), -12, 20)
        for x in (-10, 10):
            A.stand("int_clut_crates", (x, -1, 0), x * 3, 7.4)
        for x, h in ((-11.6, 4.4), (-8.8, 3.4), (8.4, 4.0), (11.4, 4.8)):
            A.stand("mem_lights_0", (x, -2, 7.0), x * 9, h)
            S.B.light_point((x, -4, 10), 500, (1, 0.6, 0.25), 0.4)
        S.B.light_area((-12, -26, 22), (0, 0, 13), 6, 1.1e4, (1, 0.86, 0.72))
        S.B.light_area((14, 14, 22), (0, 0, 14), 6, 2.4e4, right)
        S.B.light_area((-15, 14, 16), (0, 0, 14), 6, 1.4e4, left)
        return (46, 150)
    return f


def b_corran(rng):
    """The freight lane he worked, rocks and a hauler going by unrobbed."""
    S.ground(["gunmetal", "rust", "gunmetal2"], "gunmetal2", 0, 1)
    S.rocks(26, 4, near=36, size=(2, 9), low=4, high=40)
    A.craft("teamster", (-6, 60, 28), (-14, 0, 165), 40, 26, (1, 0.6, 0.2))
    A.craft("packhorse", (22, 80, 38), (-14, 0, 170), 24, 20, (1, 0.6, 0.2))


def b_fenn(rng):
    """The pit head he took his readings from."""
    at = S.ground(["ter_dirt", "ter_dirt2", "rust"], "ter_dirt", 4, 19)
    for x, y, h in ((-20, 34, 26), (22, 40, 30), (0, 74, 34)):
        A.stand("bd_truss", (x, y, 0), 90, h)
        S.B.light_point((x, y - 4, h * 0.6), 5000, (0.4, 1, 0.8), 2)
    S.scatter(["ter_boulder_0"], at, 6, 20, (3, 9), near=16)


def b_marr(rng):
    """Her ship, the Headsman, and her last warrants."""
    S.ground(["gunmetal2", "umbra_black", "gunmetal"], "gunmetal2", 0, 1)
    A.craft("vx_hunter_corvette" if os.path.exists(os.path.join(S.ROOT, "art", "voxel", "source", "vx_hunter_corvette.vox")) else "hound", (2, 46, 25), (-12, 0, 205), 44)
    for x in (-17, 17):
        A.stand("ter_lamp", (x, 14, 0), 0, 17)
        S.B.light_point((x, 11, 15), 4000, (1, 0.25, 0.2), 1)


def b_teague(rng):
    """The Red Anvil burning."""
    S.ground(["rust", "gunmetal2", "umbra_black"], "gunmetal2", 0, 1)
    A.craft("vx_rust_capital", (0, 70, 28), (-12, 6, 200), 66)
    for x, z in ((-20, 32), (4, 26), (22, 22)):
        S.B.blast(int(rng.integers(3, 7)), (x, 62, z), 0.17)


def b_sorrel(rng):
    """The Reliquary's hall."""
    S.ground(["helix_white2", "corv_gold2", "helix_white2"], "gunmetal2", 0, 1)
    for y in (20, 38, 60):
        rows("sf_relic_spire", ((-17 - y * 0.1, y, 0), (17 + y * 0.1, y, 180)), 24, (0.35, 0.75, 1), 3600)
    A.stand("light_case_0", (0, 40, 0), 0, 22)
    S.B.light_point((0, 32, 14), 1.4e4, (0.4, 0.8, 1), 3)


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
    "dax": (s_dax, [(0, (4, 8, 20)), (0.5, (14, 44, 72)), (1, (30, 90, 120))], None, 0, ((10, 40, 66), (40, 100, 130), 0.72), None, ((130, 220, 255), 120)),
    "vesna": (s_vesna, [(0, (8, 8, 30)), (0.5, (48, 34, 82)), (1, (214, 110, 70))], ("planet_gas", 0.30, 0.24, 520, (250, 190, 150), 0.35), 460, ((56, 40, 84), (190, 104, 76), 0.6), None, ((255, 200, 130), 130)),
    "king": (s_king, [(0, (4, 2, 12)), (0.5, (34, 14, 64)), (1, (80, 34, 120))], None, 0, ((26, 12, 52), (72, 30, 110), 0.7), None, ((200, 130, 255), 150)),
    "keeper": (s_keeper, [(0, (4, 10, 20)), (0.5, (16, 52, 66)), (1, (60, 110, 110))], ("planet_frozen", 0.70, 0.20, 560, (160, 230, 240), 0.4), 420, ((14, 46, 60), (56, 104, 108), 0.72), None, ((255, 200, 120), 110)),
    "malo": (s_malo, [(0, (40, 18, 46)), (0.45, (170, 70, 54)), (1, (255, 190, 110))], ("planet_gas", 0.72, 0.30, 460, (255, 180, 130), 0.4), 90, ((130, 60, 60), (230, 150, 96), 0.6), None, ((255, 200, 120), 200)),
    "vale": (s_vale, [(0, (6, 10, 10)), (0.5, (30, 44, 30)), (1, (130, 100, 44))], None, 0, ((18, 30, 24), (120, 92, 44), 0.7), None, ((255, 216, 120), 170)),
    "marshal": (s_marshal, [(0, (24, 60, 100)), (0.5, (90, 160, 200)), (1, (214, 236, 246))], ("planet_frozen", 0.66, 0.22, 620, (210, 240, 255), 0.55), 160, ((90, 150, 196), (196, 226, 240), 0.62), None, ((255, 255, 255), 150)),
    "greenwing": (s_greenwing, [(0, (2, 12, 10)), (0.5, (12, 62, 40)), (1, (70, 130, 50))], None, 0, ((10, 52, 38), (62, 120, 54), 0.75), None, ((190, 255, 110), 260)),
    "thorn": (s_thorn, [(0, (20, 6, 20)), (0.5, (120, 26, 40)), (1, (240, 120, 70))], ("planet_gas", 0.34, 0.27, 560, (255, 110, 100), 0.55), 120, ((96, 24, 40), (200, 84, 60), 0.66), None, ((255, 130, 90), 170)),
    "warden": (s_warden, [(0, (14, 2, 10)), (0.5, (90, 14, 36)), (1, (190, 60, 40))], None, 0, ((70, 12, 32), (170, 50, 40), 0.7), None, ((255, 170, 110), 200)),
    "worm": (s_worm, [(0, (60, 40, 90)), (0.45, (220, 120, 80)), (1, (255, 214, 140))], ("planet_gas", 0.22, 0.20, 380, (255, 200, 160), 0.4), 60, ((190, 110, 90), (250, 196, 130), 0.62), None, ((255, 230, 170), 240)),
    "hill": (s_hill, [(0, (40, 92, 150)), (0.5, (130, 180, 190)), (1, (255, 226, 160))], ("planet_frozen", 0.78, 0.16, 330, (230, 240, 240), 0.6), 0, ((110, 160, 176), (236, 214, 160), 0.62), None, ((255, 250, 200), 120)),
    "kraken": (s_kraken, [(0, (6, 14, 40)), (0.45, (20, 90, 104)), (0.75, (70, 190, 160)), (1, (190, 236, 240))], None, 420, ((30, 90, 110), (170, 222, 230), 0.62), None, ((235, 250, 255), 240)),
    "ray": (s_ray, [(0, (10, 8, 34)), (0.5, (52, 46, 110)), (1, (150, 130, 190))], None, 0, ((44, 40, 92), (120, 106, 160), 0.62), None, ((190, 200, 255), 260)),
    "stilt": (s_stilt, [(0, (14, 34, 62)), (0.45, (40, 116, 112)), (0.8, (236, 190, 110)), (1, (255, 226, 150))], ("planet_frozen", 0.47, 0.115, 190, (255, 236, 200), 0.5), 60, ((50, 104, 96), (226, 196, 120), 0.62), None, ((230, 255, 160), 240)),
    "crab": (s_crab, [(0, (24, 10, 28)), (0.5, (120, 34, 30)), (0.85, (236, 96, 40)), (1, (255, 180, 90))], ("planet_gas", 0.76, 0.18, 330, (255, 150, 110), 0.5), 120, ((96, 30, 34), (220, 90, 46), 0.6), None, ((255, 170, 70), 340)),
    "lure": (s_lure, [(0, (16, 6, 30)), (0.45, (120, 30, 50)), (0.8, (240, 110, 60)), (1, (255, 190, 120))], None, 420, ((90, 26, 54), (230, 110, 80), 0.5), None, ((255, 190, 110), 260)),
    "trade": (s_trade, [(0, (14, 2, 12)), (0.5, (110, 12, 30)), (1, (210, 70, 50))], None, 260, ((80, 10, 28), (180, 50, 44), 0.5), None, ((255, 210, 150), 160)),
    "light": (s_light, [(0, (10, 18, 60)), (0.45, (50, 84, 150)), (0.8, (240, 180, 110)), (1, (255, 226, 160))], ("planet_frozen", 0.80, 0.22, 360, (200, 220, 255), 0.4), 420, ((60, 84, 140), (240, 196, 130), 0.5), None, ((255, 236, 170), 200)),
    "after_bells": (s_after_bells, [(0, (6, 10, 40)), (0.5, (30, 54, 120)), (1, (120, 120, 180))], ("planet_frozen", 0.70, 0.20, 420, (190, 200, 255), 0.45), 420, ((26, 44, 104), (90, 100, 160), 0.65), None, ((255, 200, 120), 110)),
    "after_nolight": (s_after_nolight, [(0, (14, 16, 26)), (0.5, (60, 26, 34)), (1, (120, 40, 40))], None, 0, ((40, 24, 34), (110, 40, 44), 0.6), None, ((255, 120, 100), 40)),
    "after_light": (s_after_light, [(0, (10, 16, 56)), (0.45, (70, 90, 160)), (0.8, (250, 180, 100)), (1, (255, 214, 140))], ("planet_gas", 0.30, 0.62, 700, (255, 210, 170), 0.35), 460, ((70, 90, 150), (250, 200, 130), 0.45), None, ((255, 236, 170), 160)),
    "corran": (shrine("corran", "hips", (0.07, 0.05, 0.05), b_corran, (0.3, 0.7, 1), (1, 0.5, 0.2)), [(0, (10, 8, 26)), (0.5, (80, 36, 44)), (1, (190, 110, 60))], ("planet_gas", 0.74, 0.24, 420, (255, 190, 140), 0.4), 420, ((60, 30, 44), (150, 84, 60), 0.5), None, ((255, 190, 100), 80)),
    "fenn": (shrine("fenn", "fold", (0.05, 0.08, 0.08), b_fenn, (0.3, 1, 0.8), (1, 0.7, 0.35)), [(0, (6, 20, 30)), (0.5, (24, 84, 84)), (1, (190, 160, 100))], ("planet_frozen", 0.72, 0.22, 420, (190, 240, 220), 0.45), 320, ((24, 70, 74), (140, 130, 90), 0.6), None, ((255, 210, 130), 90)),
    "marr": (shrine("marr", "fold", (0.07, 0.03, 0.04), b_marr, (0.5, 0.6, 1), (1, 0.2, 0.2)), [(0, (12, 6, 20)), (0.5, (80, 14, 30)), (1, (150, 50, 50))], ("planet_frozen", 0.28, 0.24, 460, (255, 160, 150), 0.5), 420, ((56, 14, 30), (120, 40, 46), 0.45), None, ((255, 150, 110), 80)),
    "teague": (shrine("teague", "hips", (0.09, 0.05, 0.02), b_teague, (1, 0.7, 0.3), (1, 0.4, 0.12)), [(0, (24, 8, 12)), (0.5, (140, 50, 20)), (1, (250, 160, 70))], None, 260, ((90, 34, 22), (200, 100, 50), 0.4), None, ((255, 190, 100), 220)),
    "sorrel": (shrine("sorrel", "fold", (0.06, 0.09, 0.13), b_sorrel, (0.3, 0.7, 1), (1, 0.85, 0.5)), [(0, (8, 18, 44)), (0.5, (40, 80, 130)), (1, (180, 180, 170))], None, 0, ((30, 62, 110), (140, 150, 160), 0.6), None, ((210, 235, 255), 100)),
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
    "dax": ([("DAX HOLLOW", 14, "helix_white", "helix_cyan", "helix_cyan"), ("PAID THE TOLL", 12, "hazard", "rust", "window")], "THE NARROWS ARE OPEN", ["HE TOOK A CUT OF EVERY SHIP THROUGH HERE", "SOMEBODY CAME AND TOOK IT BACK"], (222, 244, 255), (4, 14, 26), "cyan"),
    "vesna": ([("SANNA KROLL", 14, "atlas_cream", "umbra_violet", "helix_cyan"), ("HEARD YOU LAND", 12, "gold", "rust", "window")], "THREE ARMIES. THREE BETRAYALS.", ["SHE SCOUTED FOR ANYONE WHO PAID", "NOBODY WAS LEFT TO WARN HER"], (255, 238, 216), (20, 12, 36), "violet"),
    "king": ([("THE CROWNLESS KING", 11, "helix_white", "umbra_violet", "helix_white"), ("NOBODY KNELT", 14, "red", "red2", "window")], "THE LAST THRONE IS EMPTY", ["A DEAD CREW KNELT TO HIM IN THE DARK", "ONE VISITOR STAYED STANDING"], (240, 226, 255), (12, 4, 26), "violet"),
    "keeper": ([("THE GRAVEKEEPER", 12, "helix_white", "teal2", "teal"), ("PLOT FILLED", 14, "gold", "rust", "window")], "THE BELL HAS STOPPED", ["EVERY SALVAGER HAD A PLOT WAITING", "THE LAST ONE DUG WAS THE KEEPER'S OWN"], (222, 250, 246), (4, 18, 24), "teal"),
    "malo": ([("TWO-COAT MALO", 13, "atlas_cream", "orange2", "window"), ("OUT OF COATS", 13, "red", "red2", "helix_white")], "SOLD TO THE HIGHEST BIDDER", ["HE SOLD THE CLANS TWICE AND THE CONCORD TWICE", "NOBODY IS BUYING NOW"], (255, 238, 212), (34, 12, 12), "orange"),
    "vale": ([("ORRIN VALE", 14, "atlas_cream", "atlas_green2", "teal"), ("PAID IN FULL", 13, "gold", "gold2", "window")], "THE OFFICE IS CLOSED", ["HE HAD A PRICE FOR JUDGES, LAWS AND PEOPLE", "ONE PILOT WAS NOT FOR SALE"], (250, 244, 214), (8, 16, 10), "yellow"),
    "marshal": ([("THE GLASS MARSHAL", 12, "helix_white", "st_teal", "helix_cyan"), ("NEVER SAW IT", 14, "red", "red2", "helix_white")], "THE LENS HOUSE IS DARK", ["SHE SAW EVERYBODY COMING AN HOUR AWAY", "EXCEPT THE ONE WHO MATTERED"], (240, 252, 255), (8, 30, 50), "cyan"),
    "greenwing": ([("GREENWING", 15, "helix_white", "atlas_green2", "teal"), ("LIGHTS OUT", 13, "hazard", "atlas_green2", "window")], "THE SOUTH DUST BANK IS SAFE TO FLY", ["SHE LEFT A LIGHT ON AND CREWS FOLLOWED IT", "SOMEBODY FINALLY SWITCHED IT OFF"], (232, 255, 216), (4, 20, 12), "lime"),
    "thorn": ([("THORNMOTHER", 14, "atlas_cream", "red2", "red_glow"), ("CALLED OFF THE HUNT", 11, "hazard", "atlas_green2", "window")], "THE PACK HAS GONE HOME", ["SHE LIKED IT BEST WHEN PEOPLE RAN", "THIS ONE WALKED RIGHT UP TO HER"], (255, 234, 220), (28, 6, 14), "red"),
    "warden": ([("THE BROOD WARDEN", 12, "atlas_cream", "red2", "red_glow"), ("SLEEPS AT LAST", 13, "gold", "rust", "window")], "HUSH NOW", ["BRED NEVER TO CLOSE ITS EYES", "SOMEBODY SANG IT THE LAST VERSE"], (255, 234, 222), (26, 4, 14), "pink"),
    "worm": ([("THE GREAT WORM", 13, "atlas_cream", "rust", "window"), ("BIT OFF TOO MUCH", 12, "orange", "red2", "window")], "THE SAND IS STILL AGAIN", ["LONGER THAN A FREIGHTER AND ALWAYS HUNGRY", "ONE HUNTER. ON FOOT."], (255, 244, 214), (52, 22, 16), "orange"),
    "hill": ([("THE HILLBACK", 14, "helix_white", "atlas_green2", "window"), ("OVER THE HILL", 13, "hazard", "atlas_green2", "window")], "THAT WAS NOT A HILL", ["IT SLEPT A HUNDRED YEARS. THEN IT GOT UP.", "ONE HUNTER PUT IT BACK TO BED"], (250, 255, 230), (14, 34, 26), "lime"),
    "kraken": ([("THE ICE KRAKEN", 13, "helix_white", "st_teal", "helix_cyan"), ("ON THE ROCKS", 13, "helix_cyan", "st_teal", "helix_white")], "THE LAKE IS OPEN FOR SKATING", ["IT PULLED WHOLE CREWS DOWN THROUGH THE ICE", "ONE HUNTER PULLED BACK"], (232, 252, 255), (6, 26, 44), "cyan"),
    "ray": ([("THE STORM RAY", 13, "helix_white", "umbra_violet", "helix_white"), ("BROUGHT TO EARTH", 11, "gold", "umbra_violet", "window")], "CLEAR SKIES OVER THE HIGH ROCK", ["IT WORE THE WEATHER LIKE A COAT", "ONE HUNTER PULLED IT OUT OF THE SKY"], (236, 236, 255), (16, 12, 44), "violet"),
    "stilt": ([("THE STILTWALKER", 13, "helix_white", "atlas_green2", "window"), ("CUT DOWN TO SIZE", 12, "gold", "rust", "window")], "COUNT THE TREES AGAIN", ["IT STOOD IN THE WOOD AND WAITED FOR COMPANY", "ONE HUNTER SAW IT BLINK"], (250, 255, 226), (14, 30, 18), "lime"),
    "crab": ([("THE VOLCANO CRAB", 12, "atlas_cream", "red2", "window"), ("BOILED OVER", 14, "orange", "red2", "window")], "THE MOUNTAIN HAS GONE QUIET", ["IT CARRIED ITS OWN VOLCANO ABOUT", "ONE HUNTER STOOD THE HEAT"], (255, 238, 212), (40, 10, 10), "red"),
    "lure": ([("SHE SANG THEM IN", 12, "atlas_cream", "rust", "window"), ("FORTY GOT OUT", 13, "gold", "red2", "window")], "THE LAST SONG OF THE SIXTH SHIP", ["THE SWARM FLEW TO HER VOICE AND NEVER CAME BACK", "ONE PILOT WALKED THE FORTY CLEAR"], (255, 236, 212), (34, 8, 20), "orange"),
    "trade": ([("ONE LIGHT", 14, "gold", "rust", "window"), ("FOR FORTY LIVES", 12, "helix_white", "red2", "red_glow")], "THE SENATE SAYS THERE WAS NO LIGHT", ["FORTY SINGERS CAME HOME BECAUSE OF THIS ONE", "ASK THEM IF IT WAS WORTH IT"], (255, 232, 214), (26, 4, 12), "red"),
    "light": ([("LIT IT FOR ALL", 13, "helix_white", "gold2", "window"), ("STEER BY IT", 14, "gold", "rust", "window")], "THE LIGHT IS ON AT HIGHBANK", ["TWENTY YEARS IN A LOCKED BOX", "ONE PILOT TURNED THE DIAL ALL THE WAY UP"], (255, 246, 220), (14, 16, 44), "yellow"),
    "after_bells": ([("SIX", 17, "helix_white", "st_teal", "helix_cyan"), ("BELLS", 15, "gold", "rust", "window")], "EVERY NIGHT AT CROSSROADS", ["ONE FOR EACH SHIP", "THE SIXTH IS FOR HER", "COME AND STAND WITH US"], (232, 240, 255), (8, 12, 40), "blue"),
    "after_nolight": ([("WHAT", 15, "helix_white", "red2", "red_glow"), ("LIGHT?", 15, "red", "red2", "helix_white")], "A MESSAGE FROM YOUR SENATE", ["THERE WAS NO LIGHT", "THERE WAS NO VAULT", "PLEASE STOP ASKING"], (255, 240, 236), (22, 8, 14), "red"),
    "after_light": ([("THE LIGHT", 13, "helix_white", "gold2", "window"), ("IS ON", 17, "gold", "rust", "window")], "HIGHBANK", ["STEER BY IT", "NO TOLL. NO LICENCE. NO SECRETS.", "FREE TO EVERY SHIP THERE IS"], (255, 246, 220), (18, 18, 46), "yellow"),
    "corran": ([("GIL CORRAN", 13, "atlas_cream", "rust", "window")], "IN MEMORY OF CAPTAIN", ["HE NEVER FIRED FIRST", "ELEVEN SHIPS ROBBED. NOT ONE BODY.", "THE KETTLE IS ON, GIL"], (255, 238, 208), (28, 10, 10), "orange"),
    "fenn": ([("IDRIS FENN", 13, "atlas_cream", "teal2", "teal")], "IN MEMORY OF", ["HE TOOK THE READINGS AND SHOWED THE FAMILIES", "THE AIR WAS BAD. HE SAID SO.", "CHECK YOUR METER. TELL SOMEBODY."], (238, 250, 232), (8, 24, 26), "teal"),
    "marr": ([("YSOLDE MARR", 13, "helix_white", "red2", "red_glow")], "THE HEADSMAN HAS LANDED", ["SHE NEVER MISSED A WARRANT", "NO ESCORTS. NO TRICKS. NO EXCUSES.", "ONE DRINK EACH. SHE'D HATE MORE."], (255, 232, 226), (24, 4, 12), "red"),
    "teague": ([("HALVARD TEAGUE", 12, "gold", "rust", "window")], "NO CLAN HUNG A BANNER, SO WE DID", ["OUTCAST. WARMASTER. OURS.", "HE WENT DOWN WITH THE RED ANVIL", "DRINK ONCE AND SAY HIS NAME"], (255, 238, 204), (36, 12, 6), "yellow"),
    "sorrel": ([("BENEDEK SORREL", 12, "helix_white", "st_teal", "helix_cyan")], "IN MEMORY OF THE ARCHIVIST", ["FOUR THOUSAND YEARS IN HIS CARE", "HE STAYED WITH HIS SHIP AND HIS SHELVES", "PLEASE DO NOT TOUCH THE GLASS"], (232, 244, 255), (8, 18, 40), "blue"),
    "roake": ([("SELA ROAKE", 13, "atlas_cream", "gold2", "window")], "IN MEMORY OF CAPTAIN",
              ["SHE HEARD IT FIRST", "PIRATE. LISTENER. KEEPER OF HALF A SONG.", "LEAVE A LIGHT. TURN YOUR RADIO ON."], (255, 238, 208), (16, 8, 30), "yellow"),
}

FRONT = s_home_front              # before you, whichever scene you are in
