"""The adverts of the painted posters (posters.py): ships, guns, dishes, shops
and campaigns. One row each; godot/src/art/ad_picks.gd decides where they hang
by name:

  ship_<hull>    wide or tall, by the hull's key
  gun_<gun>      a gun of each house, by its key (gun_data.gd)
  food_<dish>    by the dish's key (personal.gd FOODS)
  shop_<zone>    a shop you can walk to, by its zone (shop_items.gd ZONES)
  vote_<ruler>_<n>   the campaigns of whoever rules (ad_copy.gd CAMPAIGNS)
  after_<deed>   put up after something you did (art/aftermath.gd)
  way_<0..7>     the small plate under a shop's banner that points at it

No prices and no places here: those change from game to game.
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw

PAPER = (255, 244, 222)
S = None                        # posters.py, set by make()

# sky (top, middle, foot), a disc's colour, the world's light, the letters' two
# colours, a key light and a rim light
MOODS = {
    "dawn": ([(26, 34, 66), (206, 128, 84), (250, 214, 150)], (255, 220, 160), (0.12, 0.10, 0.12), (PAPER, (150, 72, 36)), (1, 0.85, 0.6), (0.5, 0.7, 1)),
    "ember": ([(22, 6, 8), (176, 48, 14), (255, 150, 50)], (255, 150, 60), (0.10, 0.04, 0.02), ((255, 238, 204), (156, 40, 6)), (1, 0.75, 0.5), (1, 0.35, 0.1)),
    "blood": ([(14, 4, 10), (150, 14, 28), (60, 8, 20)], (232, 64, 56), (0.08, 0.03, 0.04), ((255, 236, 228), (140, 12, 26)), (1, 0.85, 0.8), (1, 0.15, 0.15)),
    "ice": ([(10, 40, 84), (74, 164, 204), (206, 238, 248)], (226, 246, 255), (0.14, 0.20, 0.27), ((246, 253, 255), (16, 84, 140)), (1, 0.97, 0.92), (0.3, 0.8, 1)),
    "deep": ([(4, 8, 24), (20, 52, 104), (10, 20, 48)], (96, 150, 214), (0.05, 0.07, 0.12), ((236, 246, 255), (18, 60, 122)), (1, 0.94, 0.86), (0.3, 0.6, 1)),
    "gold": ([(10, 16, 42), (92, 66, 44), (240, 188, 84)], (255, 214, 120), (0.10, 0.09, 0.08), ((255, 244, 206), (108, 62, 10)), (1, 0.88, 0.6), (1, 0.75, 0.35)),
    "violet": ([(8, 4, 24), (72, 26, 124), (28, 10, 60)], (190, 110, 255), (0.07, 0.04, 0.12), ((246, 236, 255), (84, 26, 144)), (0.9, 0.85, 1), (0.65, 0.25, 1)),
    "neon": ([(20, 6, 48), (170, 34, 120), (40, 90, 160)], (255, 120, 200), (0.10, 0.05, 0.15), ((255, 242, 252), (176, 24, 120)), (1, 0.9, 0.9), (0.2, 0.9, 1)),
    "green": ([(6, 24, 26), (26, 112, 84), (176, 206, 120)], (226, 244, 170), (0.08, 0.12, 0.09), ((248, 255, 232), (16, 88, 58)), (1, 0.95, 0.8), (0.4, 1, 0.6)),
    "teal": ([(6, 22, 36), (20, 116, 126), (244, 190, 130)], (255, 214, 160), (0.07, 0.12, 0.14), (PAPER, (12, 86, 98)), (1, 0.9, 0.75), (0.2, 0.9, 0.9)),
    "sun": ([(196, 60, 20), (248, 160, 40), (255, 224, 130)], (255, 244, 190), (0.20, 0.14, 0.08), ((255, 250, 230), (150, 44, 10)), (1, 0.95, 0.85), (1, 0.7, 0.3)),
    "pop": ([(180, 24, 60), (250, 90, 70), (255, 190, 110)], (255, 230, 150), (0.20, 0.12, 0.12), ((255, 250, 236), (140, 14, 50)), (1, 0.95, 0.9), (1, 0.5, 0.4)),
}


# the two tubes of each mood's frame and letters
TUBES = {
    "ember": ((255, 96, 40), (255, 40, 120)), "blood": ((255, 36, 70), (255, 120, 60)), "deep": ((60, 180, 255), (130, 90, 255)), "gold": ((255, 196, 64), (255, 80, 150)),
    "violet": ((190, 80, 255), (60, 220, 255)), "neon": ((255, 60, 190), (50, 230, 255)), "teal": ((40, 240, 215), (255, 110, 180)), "pop": ((255, 60, 130), (255, 196, 70)),
    "sun": ((255, 170, 40), (255, 60, 90)), "dawn": ((255, 160, 100), (90, 180, 255)), "ice": ((90, 215, 255), (200, 120, 255)), "green": ((80, 255, 150), (60, 220, 255))}
DAY = ("sun", "dawn", "ice", "green")      # these keep their painted skies and letters


def poster(name, shape, word, tag, foot, maker, mood, build, place="", cam=None, **more):
    sky, disc, world, ink, key, rim = MOODS[mood]

    def f():
        if not S.PAINT and build is not None:
            wide = shape == "wide"
            S.stage(world, **(cam or (dict(cam=(0, -62, 6), look=(0, 0, 0), lens=38) if wide else dict(cam=(0, -62, 6), look=(0, 0, 0), lens=48))))
            build(key, rim)
        x, y, r = more.get("disc", (0.70, 0.46, 0.24) if shape == "wide" else (0.5, 0.45, 0.40))
        d = dict(sky=[(0, sky[0]), (0.55, sky[1]), (1, sky[2])], sun=(x, y, r, disc), word=word, tag=tag, ink=ink, foot=foot, maker=maker, place=place, glow=0.2)
        d["neon"] = TUBES[mood]
        if mood not in DAY and "face" not in more:
            d["glow_word"] = True
        d.update({k: v for k, v in more.items() if k != "disc"})
        return d
    f.shape = shape
    f.mood = mood
    f.__name__ = name
    return f


# ------------------------------------------------------------------- ships

BLUE, HOT, PINK, LIME = (0.35, 0.7, 1), (1, 0.55, 0.2), (0.8, 0.3, 1), (0.4, 1, 0.6)


def craft(key, loc, rot, long, trail=0.0, rgb=BLUE):
    """A ship `long` units from nose to tail, about its own middle."""
    from mathutils import Euler
    nm = key if key.startswith("vx_") else "vx_ship_" + key
    if nm not in S.cache:
        g = S.V.read_vox(os.path.join(S.ROOT, "art", "voxel", "source", nm + ".vox"))
        g[g == 239] = 0
        used = np.argwhere(g.any(axis=(1, 2)))
        S.cache[nm] = (S.B.fast_mesh(g, nm).data, int(used.max() - used.min()) + 1)
        S.bpy.context.scene.collection.objects.unlink(S.bpy.context.scene.collection.objects[-1])
    me, n = S.cache[nm]
    ob = S.bpy.data.objects.new(nm, me)
    S.bpy.context.scene.collection.objects.link(ob)
    ob.scale = (long / n,) * 3
    ob.location = loc
    ob.rotation_euler = Euler([math.radians(a) for a in rot], "XYZ")
    S.bpy.context.view_layer.update()
    if trail:
        S.B.engines(ob, nm, trail, long * 0.022, rgb, 3.0)
    return ob


def stand(name, *a, **k):
    """posters.py put(), in the colours of the model's own book if it has one
    (voxlib.py BOOKS)."""
    ob = S.put(name, *a, **k)[0]
    book = int(np.asarray(Image.open(os.path.join(S.ROOT, "godot", "assets", "voxel", "vx_%s.png" % name)))[0, 0, 3])
    book = {n: b for b, n in S.V.BOOK_NO.items()}.get(book)
    for slot in ob.data.materials if book else []:
        i = int(slot.name.split("_")[1]) - S.V.BOOK0 if slot.name.startswith("vox_") else -1
        if not 0 <= i < len(S.V.BOOKS[book]):
            continue
        _n, col, emit, metal = S.V.BOOKS[book][i]
        nm = "%s_%d" % (book, i)
        m = S.bpy.data.materials.get(nm)
        if m is None:
            m = slot.copy()
            m.name = nm
            p = m.node_tree.nodes["Principled BSDF"]
            rgb = (*[(v / 255.0 / 12.92 if v < 11 else ((v / 255.0 + 0.055) / 1.055) ** 2.4) for v in S.V.hex_rgb(col)], 1)
            p.inputs["Base Color"].default_value = rgb
            p.inputs["Metallic"].default_value = metal * 0.6
            p.inputs["Emission Color"].default_value = rgb
            p.inputs["Emission Strength"].default_value = emit * 0.4
        ob.data.materials[ob.data.materials.find(slot.name)] = m
    return ob


def space(key, rot, long, at=(13, 0, 0), rock=26, seed=1, rgb=BLUE, trail=26, wing=None):
    """The ship before a planet, rocks going by, perhaps a wing behind it."""
    def f(k, r):
        craft(key, at, rot, long, trail, rgb)
        if rock:
            S.rocks(rock, seed, near=24, size=(1, 6), low=-26, high=30)
        for loc, s in wing or []:
            craft(key, loc, rot, long * s, trail, rgb)
        S.lights(k, r, 1.15)
    return f


def landed(key, rot, long, top, under, seed, scenery, at=(12, 0), high=0.0, bumps=4.0):
    """The ship over open ground."""
    def f(k, r):
        z = S.ground(top, under, bumps, seed, lift=-13)
        craft(key, (at[0], at[1], high), rot, long)
        S.scatter(scenery, z, seed, 30, (3, 11), clear=0, near=26, far=100, wide=70)
        S.lights(k, r, 1.1)
    return f


def over_city(key, rot, long, at=(13, 0, 2), rgb=PINK):
    def f(k, r):
        rng = np.random.default_rng(4)
        for i in range(26):
            S.put("city_tower_%d" % rng.integers(4), (-70 + i * 5.6, 60 + rng.uniform(0, 50), -40), rng.integers(4) * 90, rng.uniform(30, 58))
        craft(key, at, rot, long, 30, rgb)
        S.lights(k, r, 1.1)
    return f


def in_rock(key, rot, long, at=(13, 0, 0), rock=5):
    """At work on an asteroid."""
    def f(k, r):
        craft(key, at, rot, long, 12, HOT)
        S.put("rock_0%d" % rock, (at[0] - long * 0.66, -2, -13), 30, long * 0.62)
        S.rocks(40, 9, near=20, size=(1, 7), low=-26, high=30)
        S.glows(((at[0] - long * 0.36, -5, -2), 9000, (1, 0.5, 0.12)))
        S.lights(k, r, 1.1)
    return f


SHIPS = [
    # hull, shape, words, line, ribbon, maker, mood, scene
    ("dreadminer", "wide", ["BREAKFAST:", "ONE ASTEROID"], "THE DREADMINER", "THE ROCK LOSES", "OPTIMUS", "sun", in_rock("dreadminer", (18, 8, 208), 30)),
    ("prospector", "wide", ["YOUR FIRST", "FORTUNE"], "THE PROSPECTOR", "BUY YOUR OWN SKY", "OPTIMUS", "dawn", in_rock("prospector", (22, 10, 205), 24, rock=2)),
    ("worldbreaker", "wide", ["WORLD", "BREAKER"], "IT IS IN THE NAME", "DIG DEEPER", "OPTIMUS", "ember", space("worldbreaker", (18, 6, 205), 34, rgb=HOT, seed=5)),
    ("kestrel", "tall", ["STRIKE", "FROM THE", "SUN"], "THE KESTREL", "SHOOT FIRST", "WARTECH", "blood", space("kestrel", (-60, 0, 62), 17, (0, 0, -1), rgb=HOT, seed=7, wing=[((-9, 30, -13), 0.6), ((10, 40, 12), 0.5)]), ),
    ("warhammer", "wide", ["PEACE HAS", "A PRICE"], "THE WARHAMMER", "BRING MORE GUN", "WARTECH", "blood", space("warhammer", (18, 8, 207), 28, rgb=HOT, seed=3, wing=[((-6, 60, 16), 0.7), ((38, 70, 14), 0.7)])),
    ("culverin", "wide", ["A GUN WITH", "A SHIP ON IT"], "THE CULVERIN", "THEY WILL MOVE", "WARTECH", "ember", space("culverin", (16, 6, 204), 33, rgb=HOT, seed=11)),
    ("hound", "tall", ["IT NEVER", "LOSES", "A SCENT"], "THE HOUND", "HUNT WITH IT", "WARTECH", "blood", space("hound", (-58, 0, 66), 18, (0, 0, -1), rgb=HOT, seed=13)),
    ("nomad", "wide", ["HOME IS WHERE", "YOU PARK"], "THE NOMAD", "GO AND SEE", "HELIX", "ice", landed("nomad", (12, 0, 205), 25, ["ice_white", "ice_top"], "ice_blue", 4, ["fl_snowpine", "ter_boulder_0"], high=-2)),
    ("albatross", "wide", ["A TOWN", "THAT FLIES"], "THE ALBATROSS", "FURTHER. LIGHTER.", "HELIX", "deep", space("albatross", (18, 6, 205), 34, seed=17)),
    ("sparrow", "tall", ["SMALL SHIP", "BIG SKY"], "THE SPARROW", "CLEAN LINES, LONG LEGS", "HELIX", "ice", space("sparrow", (-58, 0, 60), 16, (0, 0, -2), rock=0, wing=[((8, 34, 14), 0.45)])),
    ("packhorse", "wide", ["MORE HOLD", "PER CREDIT"], "THE PACKHORSE", "ONE MORE CRATE", "ATLAS", "green", landed("packhorse", (12, 0, 206), 26, ["ter_grass2", "ter_moss"], "ter_dirt", 6, ["fl_birch", "fl_snowpine"], high=-1)),
    ("leviathan", "wide", ["BRING THE", "WAREHOUSE"], "THE LEVIATHAN", "IT ALL FITS", "ATLAS", "teal", space("leviathan", (18, 6, 205), 33, rgb=HOT, seed=19)),
    ("teamster", "wide", ["TWO WAGONS.", "NO WAITING."], "THE TEAMSTER", "ON TIME SINCE FOREVER", "ATLAS", "gold", space("teamster", (20, 6, 200), 36, rgb=HOT, seed=23)),
    ("monarch", "wide", ["LONG MAY", "IT REIGN"], "THE MONARCH", "COMMAND IT", "CORVANE", "gold", space("monarch", (18, 6, 205), 34, seed=29, wing=[((-4, 80, 18), 0.6)])),
    ("palatine", "tall", ["RANK", "HAS ITS", "HULL"], "THE PALATINE", "YOUR FLEET AWAITS", "CORVANE", "gold", space("palatine", (-60, 0, 68), 24, (0, 0, -2), seed=31)),
    ("nightjar", "wide", ["YOU SAW", "NOTHING"], "THE NIGHTJAR", "NOT ON ANY SCAN", "UMBRA", "violet", over_city("nightjar", (24, 8, 208), 27)),
    ("strix", "tall", ["QUIET", "IS", "POWER"], "THE STRIX", "WHO WAS THAT?", "UMBRA", "violet", space("strix", (-52, 0, 70), 20, (0, 0, -2), rgb=PINK, seed=37)),
    ("trawler", "wide", ["ONE CREW'S", "WRECK..."], "THE TRAWLER", "HAUL IT HOME", "TIDEWRIGHT", "teal", space("trawler", (18, 6, 206), 30, rgb=HOT, seed=41)),
    ("aurelia", "wide", ["DRIFT", "IN GLASS"], "THE AURELIA", "TRAVEL WELL", "HALCYON", "neon", over_city("aurelia", (20, 6, 206), 29, rgb=BLUE)),
    ("mistral", "tall", ["OPEN", "THE FANS"], "THE MISTRAL", "NEVER HURRY. ARRIVE.", "HALCYON", "pop", space("mistral", (-58, 0, 64), 19, (0, 0, -2), rock=0, rgb=HOT)),
]

# -------------------------------------------------------------------- guns


def gun(key, long=26, tilt=20, around=None):
    """A gun hung in the light, muzzle up to the right, in the finer cut the
    menus show (gun_pics.py)."""
    def f(k, r):
        from mathutils import Matrix
        import gun_pics
        g = gun_pics.finer(S.V.read_vox(os.path.join(S.ROOT, "art", "voxel", "source", "vx_gun_%s.vox" % key)))
        ob = S.B.fast_mesh(g, "gun")
        ob.matrix_world = Matrix.Translation((0, 0, -1.5)) @ Matrix.Rotation(math.radians(-tilt), 4, "Y") @ Matrix.Rotation(math.radians(-24), 4, "Z") @ Matrix.Scale(long / g.shape[0], 4)
        if around:
            around(k, r)
        S.lights(k, r, 1.2)
        S.B.light_area((0, -30, -20), (0, 0, 0), 14, 9e3, r)
    return f


def rocky(seed):
    return lambda k, r: S.rocks(26, seed, near=22, size=(1, 7), low=-22, high=24)


GUNS = [
    ("revolver", ["AN HONEST", "GUN"], "SIX REASONS TO BE POLITE", "GOOD SHOTS WANTED", "KESSLER ARMS", "dawn", gun("revolver", 19)),
    ("rampart", ["HOLD YOUR", "GROUND"], "THE RAMPART", "STAND BEHIND IT", "ATLAS ARMOURY", "green", gun("rampart")),
    ("cinderjaw", ["LOUD ON", "PURPOSE"], "THE CINDERJAW", "IT MIGHT GO OFF", "RUSTBANNER SCRAPWORKS", "ember", gun("cinderjaw", around=rocky(3))),
    ("maw", ["IT IS", "HUNGRY"], "THE MAW", "FEED IT WELL", "THE BROOD PIT", "blood", gun("maw", 23)),
    ("sixkings", ["DOUBLE OR", "NOTHING"], "SIX KINGS", "WIN IN STYLE", "THE GILDED BARREL", "gold", gun("sixkings", 20)),
    ("nightfall", ["THEY WON'T", "HEAR"], "THE NIGHTFALL", "SHH.", "UMBRA", "violet", gun("nightfall")),
    ("lmg", ["ASK THEM", "TWICE"], "BIG. SLOW. FINAL.", "THE LAST WORD", "WARTECH ARSENAL", "blood", gun("lmg")),
    ("piledriver", ["A TOOL", "FOR PEOPLE"], "THE PILEDRIVER", "GETS THE JOB DONE", "OPTIMUS INDUSTRIAL", "sun", gun("piledriver", around=rocky(8))),
    ("prism", ["FEEL", "THE HUM"], "THE PRISM", "CLEAN ENERGY", "HELIX LABS", "ice", gun("prism")),
    ("verdict", ["ONE PERFECT", "SHOT"], "THE VERDICT", "TAKE YOUR TIME", "CORVANE", "gold", gun("verdict")),
]

# -------------------------------------------------------------------- food


def dish(key, high=13, props=(), top=("rust", "rust"), yaw=25, x=0, flyers=()):
    """A dish on a counter, close up and steaming."""
    def f(k, r):
        S.ground(list(top), top[0], 0, 1, lift=-8)
        stand("int_food_" + key, (x, 0, -8), yaw, high)
        for m, loc, y, h in props:
            stand(m, (loc[0], loc[1], -8), y, h)
        for m, loc, rot, h in flyers:
            stand(m, loc, 0, h, rot=rot)
        S.lights(k, r, 1.05)
        S.B.light_point((x, 9, 6), 7000, r, 3)
    return f



FOODS = [
    ("noodles", "sheet", ["SLURP", "LOUD"], "BELT-SHIP BROTH, PULLED BY HAND", "SECOND BOWL, NO SHAME", "BELT NOODLES", "pop", dish("noodles", 11)),
    ("burger", "wide", ["HITS LIKE", "A FREIGHTER"], "THE THRUST BURGER", "EAT WITH BOTH HANDS", "LONG HAUL ROASTERS", "sun", dish("burger", 14, x=14)),
    ("coffee", "tall", ["STAY", "AWAKE.", "STAY ALIVE."], "BLACK, HOT, HONEST", "COFFEE FIRST", "LONG HAUL ROASTERS", "dawn", dish("coffee", 9.5)),
    ("skewers", "sheet", ["HOT OFF", "THE COIL"], "FOLLOW THE SMOKE", "ONE IS NEVER ENOUGH", "GRAV-GRILL", "ember", dish("skewers", 4.6)),
    ("ribs", "wide", ["BRING", "A TOWEL"], "SMOKED SINCE DAWN", "FEEDS ONE. HONESTLY.", "GRAV-GRILL", "ember", dish("ribs", 12, x=14)),
    ("fizz", "tall", ["TASTE", "THE", "STATIC"], "NEBULA FIZZ", "COLD AS ORBIT", "THE SLAG PIT", "neon", dish("fizz", 10.5)),
    ("brew", "tall", ["BLACK", "AS THE", "VOID"], "STOUT, POURED SLOW", "LAST ORDERS: NEVER", "THE SLAG PIT", "gold", dish("brew", 10.5)),
    ("hotpot", "sheet", ["AFTER A", "LONG SHIFT"], "THE HOTPOT FOR ONE. OR SIX.", "SIT. BREATHE. EAT.", "BELT NOODLES", "ember", dish("hotpot", 11)),
    ("star_cake", "sheet", ["SAVE", "A SLICE"], "STAR CAKE", "TODAY ONLY. EVERY DAY.", "LONG HAUL ROASTERS", "neon", dish("star_cake", 12)),
    ("gold_rum", "tall", ["SPEND", "IT ON", "THIS"], "GOLD RUM", "ONE FOR THE ORBIT", "THE SLAG PIT", "gold", dish("gold_rum", 10)),
    ("banner_ale", "tall", ["RAISE", "THE", "BANNER"], "CLAN ALE", "CHEERS, SPACER", "THE SLAG PIT", "blood", dish("banner_ale", 10.5)),
    ("lantern_crab", "wide", ["CLAWS", "OUT"], "LANTERN CRAB", "CAUGHT THIS ORBIT", "GRAV-GRILL", "teal", dish("lantern_crab", 12, x=14)),
]

# ------------------------------------------------------------------- shops


def shopfront(*things, floor=("gunmetal", "gunmetal2"), glow=(), also=None):
    """What the shop is full of, stood in a row: (model, x, y, yaw, high)."""
    def f(k, r):
        S.ground(list(floor), floor[0], 0, 1, lift=-10)
        for m, x, y, yaw, h in things:
            stand(m, (x, y, -10), yaw, h)
        if also:
            also()
        S.lights(k, r, 1.0)
        S.B.light_point((0, 10, 12), 9000, r, 3)
        if glow:
            S.glows(*glow)
    return f


def suited(key, at, yaw, high):
    """Somebody in a set of armour (suits.py), put together from its layers."""
    legs = S.V.read_vox(os.path.join(S.ROOT, "art", "voxel", "source", "vx_chr_legs_%s_idle.vox" % key))
    g = np.zeros((*legs.shape[:2], 64), np.uint8)
    for part in ("legs_%s_idle", "torso_%s", "arms_%s_idle", "helmet_%s"):
        nm = "vx_chr_" + part % key
        m = S.V.read_vox(os.path.join(S.ROOT, "art", "voxel", "source", nm + ".vox"))
        z0 = int(S.B.manifest(nm).get("base", 0))
        a, b, c = [(g.shape[i] - m.shape[i]) // 2 for i in (0, 1)] + [z0]
        put = g[a:a + m.shape[0], b:b + m.shape[1], c:c + m.shape[2]]
        put[m > 0] = m[m > 0]
    top = int(np.argwhere(g.any(axis=(0, 1))).max()) + 1
    ob = S.B.fast_mesh(g, key)
    ob.scale = (high / top,) * 3
    ob.rotation_euler[2] = math.radians(yaw)
    ob.location = (at[0], at[1], at[2] + high * 32 / top)


HERE = "COME VISIT US"
SHOPS = [
    ("cafe", ["COME IN,", "WARM UP"], "COFFEE AND THINGS WE BAKED", "LONG HAUL ROASTERS", "dawn", shopfront(("sh_kitchen_cafe", 0, 8, 0, 15), ("int_food_coffee", -5, -9, 20, 7), ("int_food_bun", 5, -9, -20, 5), floor=("rust", "rust"))),
    ("noodles", ["HUNGRY?", "OVER HERE!"], "SEATS AT THE COUNTER", "BELT NOODLES", "pop", shopfront(("sh_kitchen_noodles", 0, 8, 0, 15), ("int_food_noodles", -5, -9, 20, 5), ("int_food_hotpot", 5, -9, -20, 5), floor=("rust", "rust"))),
    ("grill", ["FOLLOW", "YOUR NOSE"], "THE COALS ARE HOT", "GRAV-GRILL", "ember", shopfront(("sh_kitchen_grill", 0, 8, 0, 15), ("int_food_skewers", -5, -9, 20, 6), ("int_food_ribs", 5, -9, -20, 5), floor=("rust", "rust"))),
    ("bar", ["PULL UP", "A STOOL"], "LAST ORDERS: NEVER", "THE SLAG PIT", "neon", shopfront(("sh_kitchen_bar", 0, 8, 0, 15), ("int_food_brew", -5, -9, 20, 7), ("int_food_fizz", 5, -9, -20, 7))),
    ("barber", ["NEW HEAD,", "NEW YOU"], "CUTS, FADES AND BAD IDEAS", "FADE & FLUX", "neon", shopfront(("sh_barber_chair", 0, 0, 25, 14), ("sh_barber_pole", -9, 8, 0, 18), ("sh_barber_pole", 9, 8, 0, 18), glow=[((0, -12, 8), 6000, (1, 0.8, 0.7))])),
    ("threads", ["WEAR THE", "NEBULA"], "LOOK EXPENSIVE. PAY LESS.", "NEBULA THREADS", "violet", shopfront(("sh_mannequin", 0, -2, 15, 17), ("sh_clothes_rail", -9, 9, 10, 13), ("sh_clothes_rail", 9, 9, -10, 13))),
    ("armour", ["BE HARD", "TO KILL"], "PLATE FOR EVERY BAD DAY", "IRONHIDE", "blood", shopfront(also=lambda: [suited("bastion", (0, -4, -10), -75, 18), suited("ronin", (-9, 8, -10), -65, 16), suited("vector", (9, 8, -10), -115, 16)])),
    ("guns", ["ARMED IS", "POLITE"], "COME AND HOLD ONE", "THE GUN SHOP", "ember", shopfront(("sh_gunrack", 0, 4, 0, 17), ("sh_mag_box", -7, -7, 20, 6), ("sh_mag_box", 7, -7, -20, 6))),
    ("bots", ["MAKE A", "FRIEND"], "BEEP. BOLT. BUDDY.", "BOLT & BEEP", "teal", shopfront(("bot_rollo_cheer0", -6, 0, -60, 11), ("bot_tink_cheer0", 6, 0, -120, 11), ("bot_glim_cheer0", 0, 6, -90, 14))),
    ("paint", ["NEVER FLY", "GREY"], "FOUR HUNDRED LOUD COLOURS", "CHROMA WORKS", "neon", shopfront(("sh_paint_wall", 0, 6, 0, 18), ("sh_model_table", 0, -5, 0, 9))),
    ("pharmacy", ["STILL", "BLEEDING?"], "BACK ON YOUR FEET BY LUNCH", "MEDI-SPARK", "ice", shopfront(("sh_med_cabinet", 0, 2, 0, 18), floor=("helix_white", "helix_white2"))),
    ("yard", ["FLY HOME", "IN ONE"], "SMALL SHIPS, SMALL PRINT", "CONCORD YARDS", "deep", shopfront(("sh_turntable", 0, 0, 0, 4), also=lambda: craft("sparrow", (0, 0, -1), (0, -6, 215), 19))),
    ("decor", ["HOMES NEED", "PLANTS"], "TALK TO A FERN", "GREEN THUMB", "green", shopfront(("fl_birch", -8, 8, 0, 18), ("fl_shroom", 7, 5, 0, 13), ("fl_lumen", 0, -4, 0, 11), floor=("ter_moss", "ter_grass2"))),
]

# --------------------------------------------------------------- campaigns

VOTES = [
    ("concord", 1, "abara", ["COLONIES", "FIRST"], "ROOTS, NOT RED TAPE", "VOTE ABARA", "FOR CHANCELLOR", "teal"),
    ("concord", 2, "okafor", ["DECLARE IT"], "HONEST CARGO, SHORT QUEUES", "CUSTOMS KEEPS YOU SAFE", "CONCORD CUSTOMS SERVICE", "gold"),
    ("concord", 3, "holt", ["STAND", "WATCH"], "THE LANES NEED YOU", "JOIN THE FLEET", "CONCORD FLEET COMMAND", "deep"),
    ("concord", 4, "merriweather", ["ROOM TO", "GROW"], "A WORLD WITH YOUR NAME ON IT", "SETTLE THE GULF", "GULF SETTLERS' PACT", "green"),
    ("free_port", 0, "abara", ["FREE", "MEANS FREE"], "ONE PORT, ONE VOICE", "VOTE ABARA", "THE FREE PORTS", "neon"),
    ("free_port", 1, "tarrant", ["WHOSE HAUL?", "OURS."], "STAND TOGETHER, GET PAID", "JOIN THE GUILD", "HAULERS AND DIGGERS", "sun"),
    ("clans", 0, "vosk", ["HOLD THE", "BANNER"], "ONE CLAN. MANY FIRES.", "STAND WITH VOSK", "THE CLAN MOOT", "blood"),
    ("clans", 1, "haldane", ["THE SWARM", "BLEEDS"], "AND WE HAVE KNIVES", "SAIL WITH HALDANE", "WARMASTER OF THE CLANS", "ember"),
    ("clans", 2, "kell", ["BRING ME", "STEEL"], "HOT WORK, COLD ALE", "THE KEELYARD IS HIRING", "ASK FOR KELL", "gold"),
    ("swarm", 0, "voice", ["ONE", "OF MANY"], "THE VOICE HEARS", "COME CLOSER", "", "blood"),
    ("swarm", 1, "sketh", ["FEED", "THE BROOD"], "NOTHING IS WASTED", "GIVE", "", "ember"),
    ("syndicate", 0, "lamplighter", ["PAY", "ON TIME"], "A FRIENDLY REMINDER", "HE KNOWS WHERE YOU PARK", "", "violet"),
]

# ------------------------------------------------- after your deeds (aftermath.gd)


def homecoming(k, r):
    """The sixth ship with the little ships of her people round her."""
    craft("vx_sixth_ship", (1, 0, -3), (-40, -10, 62), 40)
    for loc, s in (((-15, 22, 12), 5.0), ((14, 26, 13), 4.0), ((15, 8, -13), 4.6), ((-13, 6, -15), 3.6)):
        craft("vx_oruun_skiff", loc, (-34, -12, 58), s, 14, (1, 0.8, 0.4))
    S.lights((1, 0.93, 0.8), (1, 0.7, 0.3), 1.9)
    S.glows(((4, -14, 4), 14000, (1, 0.75, 0.35)))


AFTER = [
    ("home", "tall", ["SHE'S", "HOME"], "FORTY ABOARD. ALL FORTY.", "LISTEN TONIGHT", "CROSSROADS RING", "violet", homecoming),
]


def way(n):
    """The plate that hangs under a shop's banner: an arrow and THIS WAY."""
    im = Image.new("RGBA", (384, 96), (18, 22, 34, 255))
    dr = ImageDraw.Draw(im)
    dr.rectangle([5, 5, 378, 90], outline=(150, 226, 246, 255), width=4)
    a = n * math.pi / 4
    pts = [(-30, -9), (2, -9), (2, -26), (32, 0), (2, 26), (2, 9), (-30, 9)]
    dr.polygon([(58 + x * math.cos(a) - y * math.sin(a), 48 + x * math.sin(a) + y * math.cos(a)) for x, y in pts], fill=(255, 224, 120, 255))
    f = S.fit(S.P.exo, "THIS WAY", 256, 58)
    bb = f.getbbox("THIS WAY")
    dr.text((236 - (bb[0] + bb[2]) / 2, 48 - (bb[1] + bb[3]) / 2), "THIS WAY", font=f, fill=(240, 250, 255, 255))
    im.save(os.path.join(S.OUT, "way_%d.webp" % n), quality=90)


def make(posters):
    global S
    S = posters
    out = {}
    for k, shape, word, tag, foot, maker, mood, build in SHIPS:
        out["ship_" + k] = poster("ship_" + k, shape, word, tag, foot, maker, mood, build, "", stars=220)
    for k, word, tag, foot, maker, mood, build in GUNS:
        out["gun_" + k] = poster("gun_" + k, "sheet", word, tag, foot, maker, mood, build, "", rays=MOODS[mood][1])
    for k, shape, word, tag, foot, maker, mood, build in FOODS:
        out["food_" + k] = poster("food_" + k, shape, word, tag, foot, maker, mood, build, "", rays=MOODS[mood][1])
    for k, word, tag, maker, mood, build in SHOPS:
        out["shop_" + k] = poster("shop_" + k, "sheet", word, tag, HERE, maker, mood, build, "", rays=MOODS[mood][1])
    for rule, n, face, word, tag, foot, maker, mood in VOTES:
        nm = "vote_%s_%d" % (rule, n)
        out[nm] = poster(nm, "sheet", word, tag, foot, maker, mood, None, "", face=face, rays=MOODS[mood][1])
    for k, shape, word, tag, foot, maker, mood, build in AFTER:
        out["after_" + k] = poster("after_" + k, shape, word, tag, foot, maker, mood, build, "", stars=260)
    return out


def ways():
    for n in range(8):
        way(n)
