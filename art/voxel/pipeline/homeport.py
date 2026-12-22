"""Your own base as seen from space: four solid hubs, one per home, and the
deck tiles that join the hub, its modules and every building into one body.
Run from the repo root:

    python3 art/voxel/pipeline/homeport.py [yard|frost|forge|rock|deck ...]

Hubs (vx_base_<key>, drawn at industry.HUB_SCALE by voxel_world.draw_station):
    yard     Kepler: a warehouse, a slipway with a ship on it, a corner tower
    frost    Glacier: three drums of different sizes, one a glasshouse
    forge    Ember Cut: a smelter with two stacks and a casting channel
    rock     Gallows Rock: a hideout bolted into half an asteroid
Decks (vx_base_deck_<style>_<shape><n>): a tile is CELL world units a side and
its top is level with the plane; the game turns it to fit (base_deck.gd).
Shapes, by the sides that join on: full (4), tee (3, open side south), corner
(east and north), run (east and west), end (east), lone (none).
Lots (vx_base_lot_<style>_<n>) are the small blocks that fill free plots; vx_base_plinth_<style>_<n> raises one,
vx_base_bit_<style>_<n> goes beside buildings.
Every hub's landing hatches are at (PAD, PAD) and (-PAD, -PAD), where exchange_dock lands you.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
from spacedock import Piece  # noqa: E402

TAU = math.tau
U = 2.0              # world units a voxel
HUB_K = 2.4          # industry.HUB_SCALE
PAD = 44.8           # 89.6 world units
CELL = 32            # voxels a deck tile
DECK_H = 13          # voxels a deck tile is thick


def keep_pads(p, m):
    """Off limits to buildings: both hatches and the sky over them."""
    return m & ~p.disc(PAD, PAD, 21) & ~p.disc(-PAD, -PAD, 21)


def hatch(p, cx, cy, z=13):
    """A landing pad over a round iris door."""
    p.pit(p.disc(cx, cy, 20), 0)
    p.slab(p.disc(cx, cy, 20), 0, z, "hull", top="deck2")
    a = np.arctan2(p.y - cy, p.x - cx)
    d = np.hypot(p.x - cx, p.y - cy)
    ring = p.disc(cx, cy, 20, 16.5)
    p.top(ring & (np.mod(np.floor(a / TAU * 24 + 24), 2) == 0), "hazard")
    p.top(ring & (np.mod(np.floor(a / TAU * 24 + 24), 2) == 1), "hazard_k")
    iris = d < 14
    p.pit(iris, z - 2, "metal2")
    blade = np.mod(np.floor((a + d * 0.07) / TAU * 8 + 16), 2) == 0
    p.top(iris & blade, "metal")
    p.top(iris & (np.mod((a + d * 0.07) / TAU * 8, 1) * d < 0.9), "dark")
    p.top(d < 2, "dark2")
    p.top(p.disc(cx, cy, 15.5, 14), "glow2")
    p.lamps([(cx + math.cos(t) * 18.5, cy + math.sin(t) * 18.5) for t in np.arange(8) * TAU / 8 + 0.2], "lamp_green")
    p.anchor("pads", cx, cy)


def base(p, plan, z=13):
    """The hub's body under everything: keel, wall with a lit band, deck."""
    plan = plan | p.disc(PAD, PAD, 22) | p.disc(-PAD, -PAD, 22)
    p.slab(p.inset(plan, 2), 0, 4, "dark")
    p.slab(plan, 3, z, "hull", top="deck", rim="trim", bevel=True)
    p.g[p.rim(plan), 6] = p.c("dim")
    p.g[p.rim(plan) & (np.mod(np.floor(p.x + p.y), 9) < 2), 3:z - 2] = p.c("dark")
    p.plates(p.inset(plan, 3), 12, 9, "deck2", "dark2", 0.4)
    return plan


def block(p, x0, x1, y0, y1, z0, z1, mat="hull", rim="trim", roof=14):
    m = p.rect(x0, x1, y0, y1)
    p.slab(m, z0, z1, mat, rim=rim, bevel=True)
    p.plates(p.inset(m, 2), 9, 7)
    if roof:
        p.greeble(p.inset(m, 2), roof, size=(2, 6), tall=4)
    return m


def finish(p, plan, name, key, beacon, dish, dirt):
    """Fill what is left, then lamps, wear and the marks the game reads."""
    free = keep_pads(p, p.inset(plan, 4)) & (p.h() == 13)
    p.greeble(free, int(free.sum() / 34), size=(2, 6), tall=5)
    p.pipe([(-62, -8), (-20, -8)], 14, "copper", 0.8)
    hatch(p, PAD, PAD)
    hatch(p, -PAD, -PAD)
    p.windows(8, 52, 3, share=0.6)
    e = np.argwhere(p.rim(p.inset(plan, 1)))
    ang = np.arctan2(p.y[e[:, 0], e[:, 1]], p.x[e[:, 0], e[:, 1]])
    for k in range(12):                                   # chasing lights round the edge
        i, j = e[np.argmin(np.abs(np.angle(np.exp(1j * (ang - k * TAU / 12)))))]
        p.lamps([(p.x[i, j], p.y[i, j])])
        p.anchor("dock_lights", p.x[i, j], p.y[i, j])
    p.mast(beacon[0], beacon[1], 14)
    p.anchor("beacon", *beacon)
    p.dirt(dirt)
    p.export(name)
    if dish:
        import json
        f = os.path.join(V.OUT, name + ".json")
        man = json.load(open(f))
        u = U / HUB_K
        man["parts"]["dish"] = {"sprite": "vx_station_dish", "pos": [round(dish[0] * u, 2), round(-dish[1] * u, 2)], "pivot": [0, 0], "spin": True,
                                "rpm": 8, "lift": round(float(p.h()[int(dish[0] + p.m.cx), int(dish[1] + p.m.cy)] + 1) * u, 1)}
        json.dump(man, open(f, "w"), indent=1)


def yard():
    p = Piece("colony", 156, 152, 74, HUB_K, 21, U)
    x, y = p.x, p.y
    plan = (p.rect(-74, 74, -46, 72) | p.rect(-74, 44, -73, 0)) & (x - y > -128) & (x - y < 102) & (x + y < 132)
    plan = base(p, plan)
    # the warehouse: a long hall with a ribbed roof, radiators down one flank
    hall = p.rect(-68, 14, 28, 66) & (x - y > -118)
    p.slab(hall, 13, 28, "hull", rim="trim", bevel=True)
    for k in range(5):
        r = p.rect(-66 + k * 16, -54 + k * 16, 31, 63) & p.inset(hall, 2)
        p.slab(r, 28, 32, "alt", rim="trim2" if k % 2 else None, bevel=True)
        p.top(p.inset(r, 3) & (np.mod(y, 6) < 3), "dim" if k % 2 else "solar")
    p.slab(p.rect(-68, 14, 24, 27.5) & (np.mod(np.floor(x), 4) < 2), 13, 24, "radiator")
    for k in range(3):                                    # loading doors onto the yard
        p.slab(p.rect(-58 + k * 22, -44 + k * 22, 21, 28), 13, 15, "dark", top="hazard")
    # the slipway: a hull on the stocks, ribs showing, a crane astride it
    way = p.rect(-6, 70, -42, -10)
    p.pit(way, 7, "dark2")
    p.hazard(p.rim(p.rect(-9, 73, -45, -7), 2) & (p.h() == 13))
    half = np.interp(x, [0, 14, 48, 66], [8, 11, 10, 2])
    ship = (np.abs(y + 26) < half) & (x > 0) & (x < 66)
    p.slab(ship, 8, 11, "metal2")
    p.slab(ship & (np.mod(np.floor(x), 6) < 2), 11, 19, "metal")
    p.slab(ship & (x > 34), 11, 20, "hull", rim="trim", bevel=True)
    p.slab(p.rect(46, 54, -29, -23), 20, 23, "alt", top="glass")
    for s in (-32, -20):
        p.slab(p.rect(-3, 5, s - 3, s + 3), 10, 17, "dark", top="trim2")
    for s in (-44, -8):
        p.slab(p.rect(20, 26, s - 2, s + 2), 7, 38, "trim")
    p.slab(p.rect(20, 26, -46, -6), 38, 42, "trim", top="trim2")
    p.slab(p.rect(18, 28, -22, -14), 34, 44, "dark", top="lit")
    # the control tower, off in the middle of nothing much
    for r, z0, z1, m in ((17, 13, 26, "hull"), (13, 26, 40, "alt"), (10, 40, 48, "hull")):
        p.slab(p.ngon(-20, -4, r, 8, 0.39), z0, z1, m, rim="trim", bevel=True)
    p.slab(p.ngon(-20, -4, 14, 8, 0.39), 48, 53, "dark", top="hull")
    p.g[p.rim(p.ngon(-20, -4, 14, 8, 0.39)), 49:52] = p.c("lit")
    p.slab(p.ngon(-20, -4, 11, 8, 0.39), 53, 56, "hull", rim="trim", bevel=True)
    # homes, tanks and freight
    block(p, -72, -46, -18, 18, 13, 24)
    block(p, -70, -54, -12, 8, 24, 31, "alt", "trim2", 8)
    for k in range(3):
        p.dome(16 + k * 15, 66 - k * 4, 6.5, 13, 13, ("alt", "trim", "alt")[k], 6, "metal2")
    p.boxes(18, 72, 2, 24, 13, 3)
    p.boxes(-20, 40, -70, -50, 13, 3)
    p.slab(p.rect(56, 72, -8, 6), 13, 22, "hull", rim="trim", bevel=True)
    finish(p, plan, "vx_base_yard", "yard", (-24, 0), (-62, -2), 0.9)


def frost():
    p = Piece("concord", 156, 156, 78, HUB_K, 22, U)
    x, y = p.x, p.y
    plan = p.disc(-26, 24, 52) | p.disc(34, -28, 42) | p.disc(24, 40, 33) | p.disc(-44, -36, 32)
    plan = base(p, plan)
    # the great glasshouse
    p.slab(p.disc(-28, 26, 40), 13, 20, "hull", rim="trim", bevel=True)
    bed = p.disc(-28, 26, 34)
    p.slab(bed, 20, 21, "deck")
    p.garden(bed, 21, 0.03)
    p.top(bed & ((np.abs(x + 28) < 1.5) | (np.abs(y - 26) < 1.5)) & (p.h() <= 22), "ter_path")
    d = np.hypot(x + 28, y - 26)
    a = np.arctan2(y - 26, x + 28)
    z = (21 + 22 * np.sqrt(np.clip(1 - (d / 35.0) ** 2, 0, 1))).astype(int)
    rib = (d < 35) & ((np.abs(np.sin(a * 5)) * d < 0.8 * 5) | (np.abs(d - 34) < 1) | (np.abs(d - 20) < 0.7))
    i, j = np.nonzero(rib)
    for q in range(2):
        p.g[i, j, z[i, j] - q] = p.c("alt" if q == 0 else "metal")
    p.slab(p.disc(-28, 26, 5), 40, 46, "trim", top="lit")
    # the tower: a stack of shrinking drums, each off centre from the last
    for cx, cy, r, z0, z1, m in ((36, -30, 30, 13, 22, "hull"), (38, -32, 23, 22, 34, "alt"), (41, -30, 17, 34, 46, "hull"), (39, -33, 11, 46, 56, "alt"), (40, -32, 6, 56, 62, "hull")):
        p.slab(p.disc(cx, cy, r), z0, z1, m, rim="trim", bevel=True)
        p.g[p.rim(p.disc(cx, cy, r)), z1 - 4] = p.c("glow2")
        p.greeble(p.disc(cx, cy, r - 1, r - 6), 9, size=(2, 4), tall=3)
    # fuel ice: a cracked block in a cradle, tanks fed from it
    c = p.turned(14, 58, 0.25, 14, 9)
    p.slab(c, 13, 27, "rock_ice", bevel=True)
    p.top(c & (np.abs(np.sin(x * 0.7 + y * 0.4)) < 0.2), "glow2")
    for s in (3, 26):
        p.slab(p.turned(s, 58 + (s - 14) * 0.25, 0.25, 2, 12), 13, 30, "trim")
    for k, (cx, cy) in enumerate(((44, 14), (56, 2), (30, 10))):
        p.dome(cx, cy, 8 - k, 13, 15 - k * 2, "alt", 6, "trim")
    # quarters
    block(p, -22, 0, -46, -14, 13, 25)
    block(p, -18, -4, -40, -20, 25, 33, "alt", "trim", 6)
    p.slab(p.turned(-62, -12, 0.5, 9, 12), 13, 23, "hull", rim="trim", bevel=True)
    p.solar(p.turned(-2, -58, 0.1, 13, 8), 14)
    finish(p, plan, "vx_base_frost", "frost", (40, -32), (-62, -10), 0.7)


def forge():
    p = Piece("clans", 156, 152, 76, HUB_K, 23, U)
    x, y = p.x, p.y
    plan = p.rect(-74, 74, -72, 72) & (x + y > -116) & (y - x < 96) & (x - y < 100) & (x + y < 128)
    plan &= ~p.rect(40, 80, -20, 6)
    plan = base(p, plan)
    # smelter house
    block(p, -62, 4, 10, 62, 13, 30, "hull", "orange", 26)
    block(p, -50, -8, 20, 52, 30, 40, "alt", "trim", 14)
    for cx, cy, r, z in ((-36, 36, 10, 70), (-14, 42, 8, 58)):   # the stacks
        t = p.disc(cx, cy, r)
        p.slab(t, 38, z, "dark", rim="orange")
        p.slab(p.disc(cx, cy, r + 1.5), z - 9, z - 6, "trim2")
        p.slab(p.disc(cx, cy, r + 2), 38, 43, "metal", rim="trim")
        p.pit(p.disc(cx, cy, r - 3), z - 5, "furnace")
    # the crucible and the channel it pours down
    p.slab(p.disc(24, 26, 17), 13, 30, "dark", rim="orange2")
    p.pit(p.disc(24, 26, 12), 24, "molten")
    p.top(p.disc(24, 26, 12, 8), "furnace")
    ch = (p.rect(20, 28, -56, 12)) | p.rect(-24, 28, -58, -50)
    p.slab(p.inset(ch, -1) if False else ch, 13, 17, "dark")
    p.pit(p.inset(ch, 2), 15, "furnace")
    for k in range(5):                                    # ingot moulds beside it
        for s in (12, 33):
            q = p.rect(s, s + 7, -44 + k * 10, -38 + k * 10)
            p.slab(q, 13, 18, "metal2", rim="metal")
            p.top(p.inset(q, 2), "ember" if (k + s) % 3 else "furnace")
    for cy in (-30, -6):
        p.slab(p.rect(8, 11, cy - 2, cy + 2) | p.rect(42, 45, cy - 2, cy + 2), 13, 34, "trim")
        p.slab(p.rect(8, 45, cy - 2, cy + 2), 34, 37, "trim", top="orange")
        p.slab(p.rect(21, 28, cy - 4, cy + 4), 29, 39, "dark", top="lit")
    # ore bunkers and patched homes
    for k in range(3):
        q = p.rect(-70 + k * 19, -54 + k * 19, -26, 4)
        p.slab(q, 13, 24, "alt", rim="trim", bevel=True)
        p.pit(p.inset(q, 2), 19, ("rock1", "rust", "rock2")[k])
        p.greeble(p.inset(q, 2), 26, ("rock1", "rock2", "ore_grey"), (2, 4), 4, None)
    block(p, 48, 70, -56, -24, 13, 25, "alt", "trim", 14)
    block(p, 50, 66, -48, -34, 25, 32, "hull", "orange", 5)
    block(p, -14, 4, -44, -30, 13, 23, "hull", "trim2", 8)
    p.boxes(0, 40, -72, -60, 13, 3)
    p.boxes(4, 24, 50, 70, 13, 3)
    finish(p, plan, "vx_base_forge", "forge", (-44, 24), (58, -41), 1.0)


def rock():
    p = Piece("clans", 160, 156, 74, HUB_K, 24, U)
    x, y = p.x, p.y
    a = np.arctan2(y, x)
    r = np.hypot(x / 1.04, y)
    edge = 66 + 5 * np.sin(a * 3 + 1) + 4 * np.sin(a * 7 + 2) + 2.5 * np.sin(a * 13)
    plan = r < edge
    plan = base(p, plan)
    p.L = dict(p.L, deck="opt_iron2")
    # the rock: a craggy back over the north-west and east, blocky terraces
    n = np.sin(x * 0.11 + 1.3) * np.cos(y * 0.13) + 0.6 * np.sin(x * 0.23 - y * 0.19) + 0.35 * np.sin(x * 0.51 + y * 0.43)
    ridge = 34 * np.exp(-((x + 34) ** 2 + (y - 38) ** 2) / 900.0) + 30 * np.exp(-((x - 46) ** 2 + (y + 30) ** 2) / 620.0) + 16 * np.exp(-((x + 60) ** 2 + y ** 2) / 300.0)
    ht = np.floor((ridge + n * 5) / 4) * 4
    body = keep_pads(p, (r < edge + 1.5)) & (ht > 5)
    zt = np.minimum(13 + ht, 60).astype(int)
    for z in range(0, 60):
        s = body & (z < zt)
        k = np.mod(np.floor(x / 5) * 3 + np.floor(y / 6) * 5 + z // 4, 4).astype(int)
        for q, mat in enumerate(("rock1", "rock2", "rock3", "rock2")):
            p.g[s & (k == q), z] = V.M[mat]
    p.top(body & (np.abs(np.sin(x * 0.17 + y * 0.09 + np.sin(y * 0.2))) < 0.05), "dark")
    # raw edge below deck level
    e = p.rim(p.inset(r < edge, 0), 3) & (np.sin(a * 11) > -0.2)
    for z in range(0, 12):
        p.g[e, z] = V.M["rock2" if z % 5 else "rock3"]
    # the hideout: plating let into the rock, a gun, a lit mouth, a lash-up tower
    block(p, -22, 26, -24, 14, 13, 27, "hull", "orange2", 18)
    block(p, -10, 18, -14, 8, 27, 38, "alt", "trim", 8)
    p.slab(p.rect(-4, 6, -8, 2), 38, 56, "metal2", rim="trim")
    p.slab(p.rect(-9, 11, -12, 6), 56, 61, "dark", top="hull", rim="trim")
    p.g[p.rim(p.rect(-9, 11, -12, 6)), 57:60] = p.c("lit")
    for cx, cy, s in ((-40, 26, 12), (40, -14, 11), (-20, 48, 9)):
        m = p.rect(cx - s, cx + s, cy - s * 0.7, cy + s * 0.7)
        z = int(np.median(p.h()[m]))
        p.pit(m, max(z - 4, 13), "dark")
        p.slab(m, max(z - 4, 13), z + 5, "alt", rim="trim2", bevel=True)
        p.greeble(p.inset(m, 1), 9, size=(2, 5), tall=4)
    p.slab(p.disc(50, -36, 12), 13, 46, "dark", rim="metal")
    p.dome(50, -36, 9, 46, 8, "metal2")
    for s in (-3, 3):
        p.slab(p.rect(50, 74, -36 + s - 1.5, -36 + s + 1.5), 48, 51, "metal")
    mouth = p.rect(8, 30, -60, -24)
    p.pit(keep_pads(p, mouth), 9, "dark2")
    p.top(mouth & (np.abs(np.abs(x - 19) - 8) < 1), "glow2")
    p.top(mouth & (np.abs(x - 19) < 1) & (np.mod(y, 6) < 3), "hazard")
    p.boxes(-24, 4, -52, -28, 13, 3)
    p.boxes(-2, 22, 22, 40, 13, 2)
    finish(p, plan, "vx_base_rock", "rock", (1, -3), None, 0.9)


SHAPES = {"full": "ENWS", "tee": "ENW", "corner": "EN", "run": "EW", "end": "E", "lone": ""}
COUNT = {"full": 7, "tee": 3, "corner": 2, "run": 3, "end": 2, "lone": 1}


def deck(style, shape, n):
    # a colour a base wears: its trim takes the livery whatever the kit
    p = Piece(style, CELL, CELL, DECK_H + 8, 1.0, 100 + n * 7 + len(shape), U)
    x, y = p.x, p.y
    h = CELL / 2.0
    all_ = np.ones(x.shape, bool)
    dist = {"E": h - x, "W": h + x, "N": h - y, "S": h + y}
    shut = [s for s in "ENWS" if s not in SHAPES[shape]]
    m = all_.copy()
    for q in range(4):                                    # chamfer where two open sides meet
        s, t = "ENWS"[q], "ENWS"[(q + 1) % 4]
        if s in shut and t in shut:
            m &= dist[s] + dist[t] > 7
    lip = np.full(x.shape, 99.0)
    for s in shut:
        lip = np.minimum(lip, dist[s])
    for q in range(4):
        s, t = "ENWS"[q], "ENWS"[(q + 1) % 4]
        if s in shut and t in shut:
            lip = np.minimum(lip, (dist[s] + dist[t] - 7) * 0.7)
    D = DECK_H
    p.slab(m & (lip > 3), 0, 4, "dark2")
    p.slab(m & (lip > 1), 3, 8, "dark", top="metal2")
    p.slab(m, 7, D, "hull", top="deck")
    p.g[m & (lip < 1), 9] = p.c("glow2")
    p.g[m & (lip < 1) & (np.mod(np.floor(x + y), 8) < 1), 7:D] = p.c("dark")
    ribs = m & (lip > 1) & (lip < 4) & (np.mod(np.floor(x + y + 64), 7) < 2)
    p.slab(ribs, 2, 8, "metal2")
    inner = m & (lip > 4)
    p.plates(inner, 16, 11, "deck2", "dark2", 0.45)
    p.top(m & (lip < 3), "orange")
    p.top(m & (lip < 3) & (lip > 1.6), "orange2")
    p.g[m & (lip < 1), D - 1] = 0
    edge = inner & (lip > 6)
    core = edge & p.rect(-h + 3, h - 3, -h + 3, h - 3)
    if shape == "full":
        if n == 0:
            pass                                          # plain: goes under buildings
        elif n == 1:                                      # sunken pipe run
            p.pit(p.rect(-13, 13, -7, 7), D - 5, "dark2")
            for k, mat in enumerate(("copper", "pipe", "trim")):
                p.pipe([(-13, -4 + k * 4), (13, -4 + k * 4)], D - 4, mat, 1.0)
            p.hazard(p.rim(p.rect(-14, 14, -8, 8)))
        elif n == 2:
            p.solar(p.rect(-13, 13, 1, 13), D)
            p.solar(p.rect(-13, 13, -13, -1), D)
        elif n == 3:
            p.boxes(-13, 13, -13, 12, D, 1, 8, 4, 0.3)
        elif n == 4:                                      # vents and a hot fan
            p.greeble(core, 22, size=(2, 6), tall=4)
            p.slab(p.disc(4, 3, 6), D, D + 3, "dark", rim="metal")
            p.top(p.disc(4, 3, 4) & (np.mod(np.floor(np.arctan2(y - 3, x - 4) / TAU * 6 + 6), 2) == 0), "metal2")
        elif n == 6:                                      # a shaft down to the machinery
            q = p.rect(-13, 13, -13, 13)
            p.pit(q, 2, "dark2")
            w = p.rim(q)
            p.slab(p.rim(p.rect(-15, 15, -15, 15), 2), D - 1, D + 2, "hull", top="orange")
            p.g[(p.x > -14) & (p.x < 14) & (np.abs(np.abs(p.y) - 13.5) < 0.6), 5] = p.c("lit")
            p.greeble(p.rect(-12, 12, -12, 12), 16, size=(2, 6), tall=6)
            p.top(p.disc(-5, 5, 3), "glow2")
            p.slab(p.rect(-13, 13, -2, 2), D - 3, D - 1, "metal2", top="metal")
        else:                                             # greens under a frame
            q = p.rect(-12, 12, -10, 10)
            p.slab(q, D, D + 2, "alt", rim="trim")
            if style == "clans":                              # nothing grows out here: a scrap pen
                p.top(p.inset(q, 1), "grime")
                p.greeble(p.inset(q, 1), 26, ("rust", "metal2", "rusty", "metal"), (2, 6), 3, None)
            else:
                p.garden(p.inset(q, 1), D + 2, 0.05)
    elif n == 0:
        p.greeble(core, 9, size=(2, 5), tall=3)
    elif n == 1:
        p.boxes(-12, 12, -5, 11, D, 2, 8, 4, 0.4)
    else:                                                 # radiators or tanks by the rail
        p.tank_x(-11, 11, 1, D + 3, 3, "alt")
        p.greeble(core & (y > 6), 8, size=(2, 5), tall=3)
    if shut:
        e = np.argwhere(m & (np.abs(lip - 2) < 0.8))
        i, j = e[(n * 37 + 11) % len(e)]
        p.lamps([(p.x[i, j], p.y[i, j])])
    if n:
        p.dirt(0.7, ("deck", "deck2", "hull", "alt"))
    p.export("vx_base_deck_%s_%s%d" % (style, shape, n), 1)


LOTS = 13


def lot(style, n):
    """What fills a free plot of deck: stands on a tile, low enough to fly over."""
    p = Piece(style, 30, 30, 52, 1.0, 300 + n, U)
    x, y = p.x, p.y
    p.slab(p.rect(-14, 14, -14, 14), 0, 1, "dark2")
    if n == 0:                                            # homes round a court
        for x0, x1, y0, y1, z in ((-13, -3, -13, 13, 13), (-3, 13, 4, 13, 9), (4, 13, -13, -4, 7)):
            block(p, x0, x1, y0, y1, 0, z, "hull", "orange", 5)
        p.garden(p.rect(-2, 13, -4, 4), 1, 0.08)
    elif n == 1:                                          # tank farm
        for cx, cy, r, h in ((-6, 6, 7, 14), (8, 8, 5, 10), (7, -5, 6, 12), (-8, -8, 4, 7)):
            p.slab(p.disc(cx, cy, r), 0, h, "alt", rim="orange2")
            p.slab(p.disc(cx, cy, r - 2), h, h + 2, "hull", bevel=True)
            p.g[p.rim(p.disc(cx, cy, r)), h // 2] = p.c("orange")
        p.pipe([(-6, 6), (8, 8), (7, -5), (-8, -8)], 3, "copper", 0.8)
    elif n == 2:                                          # workshop, saw-tooth roof
        p.slab(p.rect(-13, 13, -11, 12), 0, 8, "hull", rim="orange", bevel=True)
        for k in range(4):
            for q in range(5):
                p.slab(p.rect(-11 + k * 6 + q, -6 + k * 6, -9, 10), 8 + q, 9 + q, "alt")
            p.slab(p.rect(-7 + k * 6, -6 + k * 6, -8, 9), 9, 12, "metal", top="lit" if k % 2 else "dim")
        p.slab(p.rect(-6, 5, -14, -11), 0, 2, "metal2", top="hazard")
    elif n == 3:                                          # freight under a crane
        p.boxes(-13, 13, -12, 12, 1, 4, 8, 4, 0.12)
        for cx in (-14, 13):
            p.slab(p.rect(cx, cx + 1.5, -13, -11) | p.rect(cx, cx + 1.5, 11, 13), 0, 21, "orange")
        p.slab(p.rect(-14, 14.5, -13, -11) | p.rect(-14, 14.5, 11, 13), 21, 23, "orange", top="orange2")
        p.slab(p.rect(2, 5, -13, 13), 21, 24, "metal", top="hazard")
    elif n == 4:                                          # power: a drum in a ring of fans
        p.slab(p.rect(-13, 13, -13, 13), 0, 6, "dark", rim="metal")
        p.dome(0, 0, 8, 6, 9, "alt", 8, "metal2")
        p.top(p.disc(0, 0, 3), "glow")
        for cx in (-9.5, 9.5):
            for cy in (-9.5, 9.5):
                p.slab(p.disc(cx, cy, 3.6), 6, 9, "metal2", rim="orange")
                p.top(p.disc(cx, cy, 2.6), "dark")
    elif n == 5:                                          # listening post
        block(p, -13, 13, -13, -2, 0, 7, "hull", "orange2", 6)
        p.dish(-3, 5, 9, 4)
        p.mast(11, 10, 17)
        p.mast(9, 5, 11)
    elif n == 6:                                          # a stepped block with a lit crown
        block(p, -13, 13, -13, 13, 0, 8, "alt", "orange2", 14)
        block(p, -9, 7, -5, 11, 8, 16, "hull", "orange", 5)
        block(p, -6, 2, 0, 8, 16, 21, "dark", "metal", 0)
        p.top(p.rect(-4, 0, 2, 6), "lit")
    elif n == 7:                                          # a shuttle on its pad
        p.slab(p.ngon(0, 0, 13, 8, 0.39), 0, 3, "metal2", top="deck2")
        p.hazard(p.ngon(0, 0, 13, 8, 0.39) & ~p.ngon(0, 0, 11.5, 8, 0.39))
        half = np.interp(x, [-9, -5, 4, 10], [4, 4, 3.4, 1])
        p.slab((np.abs(y) < half) & (np.abs(x) < 10), 5, 10, "hull", rim="orange", bevel=True)
        p.slab(p.rect(-8, 0, -9, 9) & (np.abs(y) + x < 6), 5, 7, "alt", rim="orange2")
        p.slab(p.rect(3, 7, -2, 2), 10, 11, "glass")
        p.slab(p.rect(-11, -8, -3, 3), 5, 9, "dark")
    elif n == 9:                                          # a housing tower in setbacks
        for k, (r, z) in enumerate(((13, 12), (10.5, 24), (8, 35), (5, 42))):
            block(p, -r, r - 1, -r + 1, r, 0 if k == 0 else (12, 24, 35)[k - 1], z, "hull" if k % 2 == 0 else "alt", "orange", 5 if k < 3 else 0)
        p.mast(-1, 0, 6)
    elif n == 10:                                         # tall silos under a walkway
        for cx, cy, z in ((-7, 7, 32), (7, 7, 27), (-7, -7, 23), (7, -7, 36)):
            p.slab(p.disc(cx, cy, 6), 0, z, "alt", rim="orange2")
            p.dome(cx, cy, 5.5, z, 4, "hull", 6, "metal2")
            p.g[p.rim(p.disc(cx, cy, 6)), z - 6:z - 4] = p.c("orange")
        p.slab(p.rect(-1.5, 1.5, -13, 13), 18, 20, "metal", top="metal2")
        p.slab(p.rect(-13, 13, -1.5, 1.5), 18, 20, "metal", top="metal2")
    elif n == 11:                                         # twin offices joined by a bridge
        block(p, -13, -2, -12, 10, 0, 34, "hull", "orange", 8)
        block(p, 4, 13, -9, 12, 0, 25, "alt", "orange2", 8)
        p.slab(p.rect(-3, 5, -3, 3), 14, 18, "dark", top="glass")
        block(p, 3, 13, -14, -10, 0, 6, "dark", "metal", 0)
    elif n == 12:                                         # a cooling tower and its pumps
        for z in range(0, 34):
            r = 9.5 + 3.0 * ((z - 22) / 22.0) ** 2
            p.g[p.disc(-1, 1, r, r - 2.2), z] = p.c("orange" if z in (27, 28) else ("hull" if z % 9 else "alt"))
        p.slab(p.disc(-1, 1, 9), 0, 10, "dark2", top="glow2")
        p.boxes(-14, 14, -15, -11, 1, 2, 6, 3)
    else:                                                 # a machine hall, pipes over the roof
        block(p, -13, 6, -13, 13, 0, 10, "alt", "orange", 10)
        for k in range(3):
            p.pipe([(-12, -8 + k * 6), (13, -8 + k * 6)], 12, ("copper", "pipe", "metal")[k], 1.0)
            p.slab(p.rect(11, 14, -10 + k * 6, -6 + k * 6), 0, 13, "metal2")
        p.greeble(p.rect(6, 14, -13, 13), 8, size=(2, 4), tall=6)
    p.windows(2, 40, 4, share=0.6, every=3)
    p.dirt(0.8)
    p.export("vx_base_lot_%s_%d" % (style, n), 1)


BITS = 6


def bit(style, n):
    """Something small for a gap beside a building."""
    p = Piece(style, 14, 14, 30, 1.0, 500 + n, U)
    if n == 0:
        p.boxes(-6, 6, -6, 6, 0, 4, 6, 3, 0.1)
    elif n == 1:                                          # a hut with a lit door
        block(p, -6, 5, -5, 6, 0, 9, "hull", "orange", 3)
        p.g[p.rect(-1, 2, -5, -4), 1:6] = p.c("lit")
    elif n == 2:                                          # a tank on legs
        p.slab(p.disc(0, 0, 4), 0, 3, "dark")
        p.slab(p.disc(0, 0, 5.6), 3, 15, "alt", rim="orange2")
        p.dome(0, 0, 5, 15, 3, "hull")
    elif n == 3:                                          # a vent stack
        p.slab(p.rect(-6, 6, -6, 6), 0, 4, "dark", rim="metal")
        p.slab(p.disc(-2, 1, 3.2), 4, 20, "hull", top="dark")
        p.slab(p.disc(-2, 1, 3.2), 15, 17, "orange")
        p.slab(p.disc(4, -3, 2.2), 4, 11, "metal", top="ember")
    elif n == 4:                                          # a mast with dishes
        p.slab(p.rect(-4, 4, -4, 4), 0, 5, "hull", rim="orange")
        p.mast(0, 0, 20, bars=2)
    else:                                                 # an apartment slab
        block(p, -6, 6, -4, 5, 0, 18, "alt", "orange2", 3)
    p.windows(2, 20, 4, share=0.7, every=3)
    p.export("vx_base_bit_%s_%d" % (style, n), 1)


def plinth(style, n):
    """A block that lifts a plot n steps of 5 voxels off the deck."""
    p = Piece(style, CELL, CELL, 5 * n + 2, 1.0, 400 + n, U)
    z = 5 * n
    m = np.ones(p.x.shape, bool)
    p.slab(m, 0, z, "alt", top="deck", rim="orange2")
    p.g[p.rim(m), 1] = p.c("glow2")
    p.g[p.rim(m) & (np.mod(np.floor(p.x + p.y), 8) < 2), 0:z - 1] = p.c("dark")
    p.plates(p.inset(m, 1), 10, 10, "deck2", "dark2", 0.4)
    p.export("vx_base_plinth_%s_%d" % (style, n), 1)


if __name__ == "__main__":
    want = sys.argv[1:] or ["yard", "frost", "forge", "rock", "deck"]
    V.write_palette()
    for w in want:
        if w == "deck":
            for st in ("colony", "concord", "clans"):
                for s, c in COUNT.items():
                    for n in range(c):
                        deck(st, s, n)
                for n in range(BITS):
                    bit(st, n)
                for n in (1, 2):
                    plinth(st, n)
                for n in range(LOTS):
                    lot(st, n)
        else:
            globals()[w]()
