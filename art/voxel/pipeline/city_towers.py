"""Galaxy at Large: the tall blocks behind every capital, the spaceport's
terminal and its control tower. The same plain kind of building as the housing
of city_plain.py, only taller: even rows of windows, a step back every few
storeys, shops at the foot, and tanks, huts and masts on top. They differ by a
row in TOWERS: steps, wall, windows, balconies, corner, crown.

Run from the repo root:
    python3 art/voxel/pipeline/city_towers.py [names...] [--look out.png]

| Model | Footprint | Where |
|---|---|---|
| vx_city_tower_0 to _7 | 112 x 90 cells of 0.675 world units | city_gen.gd TOWERS, the station's tube |
| vx_city_terminal | 200 x 40 cells of 1.5 | the port, both sides of the grand hall |
| vx_city_ctower | 60 x 60 cells of 1 | the port, Lowtown's docks |
"""
import sys

import numpy as np

import voxlib as V
from buildkit import Build, STOREY as S
from city_plain import LIT, TOPS, WALLS, things

G = 3
FINE = 0.45                               # a tower is drawn at up to twice this, and stands far off

# steps: (half its width, how far south it comes, storeys), each at least 17
# behind the last, then wall and its
# second kind above, windows (kind, wide, high, gap), frame, balconies, crown
TOWERS = (
    (((54, -40, 3), (46, -24, 4), (36, -6, 3)), "brick", "brick", ("plain", 11, 18, 9), "hn_milk2", "", "hut tank fan"),
    (((52, -40, 4), (42, -20, 4)), "pale", "pale", ("plain", 13, 17, 7), "hn_ink", "ends", "hut dish tank"),
    (((55, -40, 2), (48, -23, 4), (40, -6, 4), (28, 11, 2)), "slate", "slate", ("arch", 10, 19, 10), "hn_milk2", "", "hut mast"),
    (((50, -40, 4), (50, -23, 4)), "grey", "tiles", ("plain", 15, 15, 6), "hn_conc3", "all", "tank fan hut"),
    (((54, -40, 4), (44, -22, 4), (30, -4, 2)), "tiles", "tiles", ("grid", 15, 18, 8), "hn_ink", "", "hut mast"),
    (((52, -40, 3), (44, -23, 4), (34, -6, 4)), "slate", "pale", ("plain", 11, 18, 11), "hn_milk2", "middle", "bed hut"),
    (((55, -40, 4), (38, -18, 3)), "brick", "pale", ("arch", 11, 19, 9), "hn_milk2", "ends", "hut tank dish"),
    (((48, -40, 4), (40, -23, 4), (32, -6, 3)), "grey", "grey", ("plain", 17, 14, 5), "hn_conc3", "", "duct hut mast"),
)
BACK = 44


def tower(i):
    steps, wall, wall2, (kind, w, h, gap), frame, out, crown = TOWERS[i]
    top = G + S * (sum(n for _w, _y, n in steps) + 1)
    b = Build(118, 94, top + 60, "h_neon", 400 + i)
    b.extra["fine"] = FINE
    b.put(-58, 58, -45, 45, 0, G, "hn_conc3")
    z = G
    for k, (wide, y, n) in enumerate(steps):
        tex = WALLS[wall if k == 0 else wall2](b)
        n += k == 0                                          # shops at the foot take a storey
        up = z + n * S
        b.block(-wide, wide, y, BACK, z, up, tex)
        if k == 0:
            _foot(b, wide, y, frame)
        z0 = z + (S if k == 0 else 0)
        b.windows(-wide + 1, wide - 1, y, z0, n - (k == 0), kind, w, h, gap, 8, S, frame, LIT, 0.42, False)
        step = w + gap                                       # the same places as windows()
        c = max(1, (2 * wide - 8) // step)
        x0 = -wide + 1 + (2 * wide - 2 - (c * step - gap)) // 2
        if out:
            for s in range(n - (k == 0)):
                for q in {"ends": (0, c - 1), "middle": (c // 2,), "all": range(c)}[out]:
                    b.balcony(x0 + q * step - 2, x0 + q * step + w + 2, y, z0 + s * S + 5, "hn_conc3")
        for s in range(0 if k else 1, n, 2):                 # a ledge every other floor
            b.put(-wide, wide, y - 1, y, z + s * S, z + s * S + 2, "hn_conc2")
        for x in (-wide, wide - 3):                          # and a pier up each corner
            b.put(x, x + 3, y - 1, y, z, up, "hn_conc3")
        b.put(-wide - 1, wide + 1, y - 2, y, up - 4, up, "hn_conc2")
        b.flat(-wide, wide, y, BACK, up, TOPS[(i + k) % len(TOPS)](b), "hn_conc3", 5, "hn_conc2")
        z = up
        if k + 1 < len(steps):
            nw, ny, _n = steps[k + 1]
            deep = ny - y
            if k % 2 == 0 and deep >= 14:                    # a planted terrace on the step, or its plant
                for q in range(-wide + 7, wide - 20, 26):
                    b.bed(q, q + 18, y + 6, y + 12, up, "hn_conc3")
            elif deep >= 14:
                for q in (-wide // 2, wide // 2 - 8):
                    b.put(q, q + 12, y + 5, y + 12, up, up + 8, "steel2")
                    b.put(q + 1, q + 11, y + 6, y + 11, up + 7, up + 8, "dark")
            b.cut(ny - 10)
    names = crown.replace(" mast", "").replace("mast", "")
    things(b, names, z, y, BACK, wide, tex)
    if "mast" in crown:
        b.mast(0, BACK - 12, z, 46)
    else:
        b.mast(wide - 10, BACK - 8, z, 26)
    return b


def _foot(b, wide, y, frame):
    """Shops and the way in, under a ledge."""
    glow = ("hn_pink", "hn_cyan", "hn_warm")
    cols = ("hn_rose", "hn_blue", "hn_patina")
    k = b.r.randrange(3)
    b.shop(-wide + 6, -12, y - 1, G, "hn_warm", glow[k], "hn_milk", cols[k], 18)
    b.shop(12, wide - 6, y - 1, G, "hn_warm", glow[(k + 1) % 3], "hn_milk", cols[(k + 1) % 3], 18)
    b.door(-6, y, G, frame if frame != "hn_ink" else "hn_conc2", "hn_blue")


def terminal():
    """Where the ships' passengers come in: a long hall with tall arched
    windows, a clock over the doors and a glazed roof along its middle."""
    b = Build(200, 44, 72, "h_neon", 431)
    b.extra["fine"] = 1.0
    brick = WALLS["brick"](b)
    pale = WALLS["pale"](b)
    b.put(-100, 100, -20, 21, 0, 2, "hn_conc3")
    b.block(-98, 98, -14, 20, 2, 38, brick)
    b.put(-98, 98, -15, -14, 2, 5, "hn_conc3")
    b.put(-98, 98, -16, -14, 35, 38, "hn_conc2")
    for x in range(-96, 96, 16):
        if -34 < x < 22:
            continue
        b.window(x + 2, 8, -14, 11, 23, "arch", "hn_milk2", True, b.r.choice(LIT) if b.r.random() < 0.6 else None)
        b.put(x - 2, x, -16, -14, 2, 35, "hn_conc2")
    b.put(94, 96, -16, -14, 2, 35, "hn_conc2")
    b.flat(-98, 98, -14, 20, 38, b.flags("hn_roof", "hn_roof2", "hn_grout", 7), "hn_conc3", 3, "hn_conc2", 2)
    for x0, x1 in ((-90, -32), (32, 90)):                    # the glazed roofs over the hall
        b.gable(x0, x1, -4, 15, 38, 9, b.ribs("glass", "hn_blue", 7, "hn_milk2"), "x", "hn_milk2")
        for x in range(x0 + 4, x1 - 3, 14):
            b.put(x, x + 4, 0, 2, 41, 44, "hn_warm2")
    # the middle: three doors under a canopy, a clock and a stepped gable
    b.block(-28, 28, -18, 20, 2, 48, pale)
    b.put(-29, 29, -20, -18, 45, 48, "hn_conc2")
    for x in (-21, -6, 9):
        b.door(x, -18, 2, "hn_milk2", "hn_blue", w=12, h=17)
    b.put(-27, 27, -22, -18, 24, 26, "hn_patina")
    for x in range(-26, 27, 6):
        b.put(x, x + 3, -22, -21, 24, 26, "hn_milk2")
    for x in (-24, 14):
        b.window(x, 30, -18, 10, 12, "plain", "hn_milk2", True, "hn_warm")
    b.flat(-28, 28, -18, 20, 48, TOPS[3](b), "hn_conc3", 3, "hn_conc2", 2)
    b.block(-14, 14, -18, 20, 48, 60, pale)
    b.flat(-14, 14, -18, 20, 60, TOPS[3](b), "hn_conc3", 3, "hn_conc2", 2)
    b.put(-15, 15, -19, -18, 58, 60, "hn_conc2")
    for x in range(-9, 9):                                   # the clock, taller than wide: it is seen from above
        for z in range(31, 53):
            d = ((x + 0.5) / 8.5) ** 2 + ((z + 0.5 - 42) / 10.5) ** 2
            if d < 1:
                b.put(x, x + 1, -20, -18, z, z + 1, "hn_ink" if d > 0.72 else "hn_milk")
    b.put(0, 1, -21, -20, 42, 49, "hn_ink")
    b.put(0, 5, -21, -20, 41, 43, "hn_ink")
    for x in (-23, 17):
        b.put(x, x + 6, 2, 10, 48, 54, "steel2")
    b.mast(0, 12, 60, 10)
    return b


def ctower():
    """The control tower: a plain shaft with stair windows, a glazed cab with
    a walk round it, an aerial."""
    b = Build(60, 60, 214, "h_neon", 432)
    pale = WALLS["pale"](b)
    b.block(-24, 24, -24, 24, 0, 30, WALLS["brick"](b))
    b.flat(-24, 24, -24, 24, 30, TOPS[1](b), "hn_conc3", 4, "hn_conc2")
    b.door(-18, -24, 0, "hn_milk2", "hn_blue")
    b.window(4, 9, -24, 12, 15, "plain", "hn_milk2", True, "hn_warm")
    b.block(-13, 13, -13, 15, 30, 140, pale)
    for x in (-13, 10):
        b.put(x, x + 3, -14, -13, 34, 140, "hn_conc3")
    for k, z in enumerate(range(42, 132, 22)):
        b.window(-5, z, -13, 10, 14, "plain", "hn_ink", True, "hn_warm" if k % 2 else None)
    for k in range(8):                                       # the shaft spreads to carry the cab
        b.put(-14 - k, 14 + k, -14 - k, 16 + k, 132 + k, 133 + k, "hn_conc2")
    b.put(-27, 27, -27, 27, 140, 143, "hn_conc3")
    for x in range(-27, 27):                                 # a railing round the walk
        for y in (-27, 26):
            b.put(x, x + 1, y, y + 1, 143, 151 if x % 6 == 3 else 143, "hn_conc2")
            b.dot(x, y, 151, "hn_conc2")
    b.tube(0, 0, 143, 149, 21, "hn_conc")
    b.tube(0, 0, 149, 166, 20, "glass", 23)
    X, Y = np.indices((b.sx, b.sy))
    a = np.degrees(np.arctan2(Y + 0.5 - b.oy, X + 0.5 - b.ox))
    bars = np.abs((a + 9) % 18 - 9) < 1.6
    for z in range(149, 166):
        g = b.g[:, :, z]
        on = (g == b.m("glass"))
        g[on & bars] = b.m("hn_milk2")
        if 151 <= z < 155:
            g[on & ~bars] = b.m("hn_warm2")                  # the desks inside
    b.tube(0, 0, 166, 170, 25, "hn_conc2")
    b.tube(0, 0, 170, 173, 21, "hn_roof")
    b.dish(-9, 2, 173, 7)
    b.put(6, 14, 2, 10, 173, 179, "steel2")
    b.mast(1, 4, 173, 38)
    return b


MODELS = {"vx_city_tower_%d" % i: (lambda i=i: tower(i)) for i in range(len(TOWERS))}
MODELS.update({"vx_city_terminal": terminal, "vx_city_ctower": ctower})


def main():
    args = sys.argv[1:]
    sheet = args[args.index("--look") + 1] if "--look" in args else None
    want = [a for a in args if not a.startswith("--") and a != sheet]
    pics = []
    for n, f in MODELS.items():
        if want and n not in want:
            continue
        b = f()
        if sheet:
            pics.append(b.picture(k=3))
        else:
            mb, slabs = b.save(n)
            print("%s: %d high, %d slabs, %.1f MB" % (n, b.heights().max(), len(slabs), mb))
    if sheet:
        from PIL import Image
        out = np.full((max(p.shape[0] for p in pics), sum(p.shape[1] for p in pics), 3), 58, np.uint8)
        x = 0
        for p in pics:
            out[out.shape[0] - p.shape[0]:, x:x + p.shape[1]] = p
            x += p.shape[1]
        Image.fromarray(out).save(sheet)
    else:
        V.write_palette()


if __name__ == "__main__":
    main()
