"""Galaxy at Large: the ordinary housing of the capitals, most of what stands
in a street (the rest are the feature buildings of city_houses.py and the
city_* files, dealt out thinly by art/houses.gd). Plain blocks: even rows of
windows, a door or a small shop below, a flat or a pitched roof with a few
usual things on it. They differ by a row in HOMES: storeys, wall, windows,
balconies, ground floor, roof. Drawn in the neon capitals' colours; city_skins.py
gives them every other city's.
"""
from buildkit import PAINT, STOREY as S, TRIM

G = 3
LIT = ("hn_warm", "hn_warm", "hn_warm2")

WALLS = {                                 # what a wall is made of
    "brick": lambda b: b.brick("hn_plum", "hn_plum2", "hn_plum3", "hn_grout"),
    "slate": lambda b: b.brick("hn_slate", "hn_slate2", "hn_slate3", "hn_grout"),
    "paint": lambda b: b.plaster(PAINT, b.brick("hn_plum", "hn_plum2", "hn_plum3", "hn_grout"), "hn_conc3", 0.87),
    "trim": lambda b: b.plaster(TRIM, b.brick("hn_slate", "hn_slate2", "hn_slate3", "hn_grout"), "hn_conc3", 0.87),
    "pale": lambda b: b.plaster("hn_milk2", b.brick("hn_conc", "hn_conc2", "hn_conc", "hn_conc3"), "hn_conc", 0.84),
    "grey": lambda b: b.panels("hn_conc2", "hn_conc", "hn_conc3", 28, S),
    "boards": lambda b: b.lap(PAINT, PAINT, TRIM, 5),
    "tiles": lambda b: b.tiles("hn_conc", "hn_milk2", "hn_conc3", 5),
}

TOPS = (                                  # and a flat roof
    lambda b: b.felt("hn_felt", "hn_felt2", "hn_conc3"),
    lambda b: b.flags("hn_roof", "hn_roof2", "hn_grout", 7),
    lambda b: b.lap("wood_warm", "wood_warm2", "bark", 6),
    lambda b: b.flags("hn_conc2", "hn_conc", "hn_conc3", 11),
    lambda b: b.tiles("hn_patina2", "hn_patina", "hn_grout", 8),
)

# name: storeys, wall, (windows: kind, wide, high, gap), frame, balconies, ground floor, roof, things on it
HOMES = {
    "home1": (3, "brick", ("plain", 11, 18, 11), "hn_milk2", "", "door", "flat", "hut tank washing"),
    "home2": (3, "paint", ("plain", 13, 17, 10), "hn_milk2", "ends", "door", "flat", "hut fan bed"),
    "home3": (2, "pale", ("arch", 11, 19, 12), TRIM, "", "door", "hip", "chimney"),
    "home4": (4, "grey", ("plain", 14, 15, 7), "hn_conc3", "all", "doors", "flat", "hut fan duct"),
    "home5": (2, "slate", ("plain", 11, 18, 11), "hn_milk2", "", "shop", "gable", "chimney dormers"),
    "home6": (3, "tiles", ("plain", 16, 15, 9), "hn_ink", "", "shop", "flat", "tank solar"),
    "home7": (3, "boards", ("plain", 11, 17, 13), "hn_milk", "middle", "door", "gable", "chimney"),
    "home8": (4, "paint", ("plain", 10, 18, 12), TRIM, "middle", "shop", "flat", "hut washing dish"),
    "home9": (2, "brick", ("grid", 16, 18, 12), "hn_milk2", "", "garage", "flat", "skylight washing fan"),
    "home10": (3, "slate", ("arch", 10, 19, 11), "hn_milk2", "ends", "doors", "hip", "chimney dormers"),
    "home11": (2, "trim", ("plain", 12, 17, 9), "hn_milk", "", "door", "flat", "bed washing"),
    "home12": (4, "pale", ("plain", 11, 17, 10), "hn_ink", "ends", "shop", "flat", "tank bed hut"),
    "low_home1": (1, "brick", ("plain", 11, 17, 11), "hn_milk2", "", "door", "flat", "hut washing"),
    "low_home2": (1, "paint", ("plain", 12, 16, 11), "hn_milk2", "", "door", "gable", "chimney"),
    "low_home3": (1, "grey", ("plain", 15, 15, 8), "hn_conc3", "", "shop", "flat", "fan solar"),
    "low_home4": (1, "slate", ("arch", 11, 18, 12), "hn_milk2", "", "doors", "hip", "chimney"),
    "low_home5": (1, "boards", ("plain", 12, 16, 12), "hn_milk", "", "door", "flat", "bed tank"),
    "low_home6": (1, "pale", ("plain", 11, 17, 10), TRIM, "", "shop", "gable", "dormers"),
    "low_home7": (1, "tiles", ("plain", 14, 15, 9), "hn_ink", "", "garage", "flat", "skylight duct"),
    "low_home8": (1, "trim", ("grid", 14, 16, 10), "hn_milk2", "", "doors", "flat", "hut bed dish"),
}


def ground(b, kind, y, frame, wide):
    """The way in, and what is beside it."""
    a, e = -wide + 6, wide - 6
    if kind == "shop":
        b.shop(a, 14, y - 1, G, "hn_warm", b.r.choice(("hn_pink", "hn_cyan", "hn_warm")), "hn_milk", b.r.choice(("hn_rose", "hn_blue", "hn_patina")), 18)
        b.door(28, y, G, frame, TRIM)
        return
    if kind == "garage":
        b.roller(a, -14, y, G, 23, "hn_slate")
        b.roller(-6, 26, y, G, 23, "hn_slate")
        b.door(e - 14, y, G, frame, PAINT)
        return
    doors = (-6,) if kind == "door" else (-32, 20)
    for x in doors:
        b.door(x, y, G, frame, TRIM if b.r.random() < 0.5 else PAINT)
        b.put(x - 5, x + 17, y - 7, y, G + 28, G + 30, frame)
    for x in range(a + 3, e - 11, 19):
        if all(x + 13 < d - 5 or x > d + 17 for d in doors):
            b.window(x, G + 7, y, 11, 16, "plain", frame, True, b.r.choice(LIT) if b.r.random() < 0.5 else None)


def things(b, names, z, y0, y1, wide, wall):
    """The usual things of a flat roof, left to right."""
    names = names.split()
    room = 2 * (wide - 6) // len(names)
    mid = (y0 + y1) // 2
    for i, n in enumerate(names):
        x0 = -wide + 6 + i * room
        x = x0 + room // 2
        if n == "hut":
            b.hut(x, y1 - 14, z, wall, "hn_conc2")
        elif n == "tank":
            b.tank(x, y1 - 18, z, 11, 16, "hn_conc", "hn_conc3")
        elif n == "fan":
            b.fan(x, y1 - 18, z, 9)
            b.put(x - 3, x + 4, mid - 16, mid - 9, z, z + 7, "hn_conc3")
        elif n == "washing":
            b.washing(x0 + 1, x0 + room - 2, mid - 4, z, 18)
        elif n == "bed":
            b.bed(x0 + 2, x0 + room - 4, y1 - 16, y1 - 6, z, "hn_conc3")
            b.bed(x0 + 2, x0 + room - 4, y0 + 14, y0 + 22, z, "hn_conc3")
        elif n == "solar":
            b.solar(x0 + 1, x0 + room - 3, y0 + 10, y1 - 6, z, 2)
        elif n == "duct":
            b.duct(x0, x0 + room - 2, mid - 2, z)
        elif n == "dish":
            b.dish(x, mid + 6, z, 9)
        elif n == "skylight":
            for k in range(2):
                q = x0 + 4 + k * (room // 2)
                b.put(q, q + room // 2 - 8, y0 + 14, y1 - 12, z, z + 5, "hn_conc3")
                b.put(q + 2, q + room // 2 - 10, y0 + 16, y1 - 14, z + 4, z + 6, "hn_warm2")
                for j in range(y0 + 22, y1 - 14, 8):
                    b.put(q + 2, q + room // 2 - 10, j, j + 1, z + 5, z + 7, "hn_conc3")


def pitched(b, kind, names, z, y0, y1, wide, wall, frame):
    """A tiled roof, its chimneys and the windows in it."""
    colour = ("hn_roof", "hn_roof2") if b.r.random() < 0.6 else ("hn_slate2", "hn_slate")
    tex = b.pantile(*colour, "hn_grout", 6, 8)
    h = 24 if y1 - y0 > 70 else 19
    if kind == "hip":
        b.hip(-wide - 3, wide + 3, y0 - 4, y1 + 1, z, h, tex, 0.0, "hn_conc2")
    else:
        b.gable(-wide - 3, wide + 3, y0 - 4, y1 + 1, z, h, tex, "x", "hn_conc2")
    mid = (y0 + y1) // 2
    if "chimney" in names:
        for x in (-34, 28):
            b.block(x, x + 9, mid - 2, mid + 9, z + h - 12, z + h + 11, wall)
            b.put(x - 1, x + 10, mid - 3, mid + 10, z + h + 11, z + h + 13, "hn_conc2")
            b.put(x + 3, x + 6, mid + 1, mid + 5, z + h + 13, z + h + 16, "hn_plum")
    if "dormers" in names:
        for x in ((-40, -8, 24) if "chimney" not in names else (-14, 4)):
            f = y0 + (y1 - y0) // 7
            b.block(x, x + 15, f, mid, z + 2, z + 19, wall)
            b.window(x + 3, z + 6, f, 9, 10, "plain", frame, False, b.r.choice(LIT) if b.r.random() < 0.6 else None)
            b.gable(x - 2, x + 17, f - 2, mid + 2, z + 19, 7, tex, "y")


def home(start, look, name):
    n, wall, (kind, w, h, gap), frame, out, floor, roof, names = HOMES[name]
    low = name.startswith("low_")
    b = start(look, low, 40 + S * (n + 1) + 24, 200 + 7 * list(HOMES).index(name))
    wide = 55 if n % 2 else 53
    y, back = (-27, 33) if low else (-35, 44)
    tex = WALLS[wall](b)
    top = G + S * (n + 1) + 1
    b.block(-wide, wide, y, back, G, top, tex)
    b.put(-wide, wide, y - 1, y, G, G + 4, "hn_conc3")
    b.put(-wide, wide, y - 2, y, G + S, G + S + 3, frame if frame != "hn_ink" else "hn_conc2")
    z0 = G + S + 1
    b.windows(-wide + 2, wide - 2, y, z0, n, kind, w, h, gap, 8, S, frame, LIT, 0.5, False)
    step = w + gap                                           # the same places as windows()
    c = max(1, (2 * wide - 10) // step)
    x0 = -wide + 2 + (2 * wide - 4 - (c * step - gap)) // 2
    if out:
        for s in range(1 if n > 2 else 0, n):
            for i in {"ends": (0, c - 1), "middle": (c // 2,), "all": range(c)}[out]:
                b.balcony(x0 + i * step - 2, x0 + i * step + w + 2, y, z0 + s * S + 5, "hn_conc3")
    for _k in range(2 if n > 1 else 1):                      # a cooler or a box of flowers here and there
        i, s = b.r.randrange(c), b.r.randrange(n)
        if out != "all":
            (b.ac if b.r.random() < 0.6 else lambda q, v, z: b.planter(q, q + w, v, z))(x0 + i * step + 1, y, z0 + s * S + 5)
    b.pipe(wide - 5, y, G, top, "hn_conc3", 2)
    ground(b, floor, y, frame, wide)
    if roof == "flat":
        b.put(-wide - 1, wide + 1, y - 2, y, top - 3, top, "hn_conc2")
        b.flat(-wide, wide, y, back, top, TOPS[list(HOMES).index(name) % len(TOPS)](b), "hn_conc3", 5, "hn_conc2" if frame == "hn_ink" else frame)
        things(b, names, top, y, back, wide, tex)
    else:
        pitched(b, roof, names, top, y, back, wide, tex, frame)
    b.cut(-20)
    return b
