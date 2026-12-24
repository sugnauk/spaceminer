"""Galaxy at Large: the GIANT ADVERTS of the capital cities, one design for
each kind of city (planets/city_form.gd FORMS). They stand in the market's
river and before the great towers; art/ad_giants.gd puts the parts together
with a painted banner or a live hologram, its flames and its light.

Run from the repo root:
    python3 art/voxel/pipeline/ad_giants.py [names...] [--fast]

16 voxels to a tile, x = east, +y = NORTH, z = up; the camera sees top and
SOUTH (-y) faces. A model may be no wider than 16384 texels (width x height),
which is why a tall one comes in parts.

| Model | What |
|---|---|
| vx_ag_forge_base, _stack, _frame | furnace city: two blast stacks pouring metal either side of a banner in a red-hot frame |
| vx_ag_frost_base, _back, _rim | dome city: a banner frozen into a slab of ice |
| vx_ag_pavise_tower, _beam | walled city: two beacon towers with a war banner slung between |
| vx_ag_crane_base, _leg, _beam, _trolley, _board | harbour city: a gantry crane with a hoarding on its hook |
| vx_ag_amber_base, _back, _rim | stilt city: a banner in a drop of resin |
| vx_ag_globe_base, _back, _front | pressure city: a hologram in a globe |
| vx_ag_mast_base, _pole, _screen, _screen_v2 | the other river cities: two great screens on a mast |
| vx_ag_prism_back, _front, _side | crystal city: the giant crystals a hologram hangs among, and the emitter at their feet |
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer as F  # noqa: E402
import kit_lm as KL  # noqa: E402
import voxlib as V  # noqa: E402
from city_blocks import rough, shard  # noqa: E402

line3 = KL.line3


# ---------------------------------------------------------- furnace city


def islet(m, z0, top, mats, seed, amp):
    """Rough rock with no corners."""
    rough(m, z0, top, mats, seed, amp)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    rnd = np.random.default_rng(seed)
    wob = np.repeat(np.repeat(rnd.random((m.sx // 4 + 1, m.sy // 4 + 1)), 4, 0), 4, 1)[:m.sx, :m.sy, None]
    m.g[(X / (m.sx * 0.5)) ** 2 + (Y / (m.sy * 0.5)) ** 2 > 0.80 + 0.2 * wob] = 0


def pour(m, x0, y0, z0, x1, y1, z1, seed):
    """Metal running down a wall, white-hot in the middle, in streaks."""
    rnd = random.Random(seed)
    n = int(x1 - x0)
    for i in range(n):
        side = min(i, n - 1 - i) / max(1.0, (n - 1) / 2.0)
        z = z1
        while z > z0:
            h = rnd.randint(5, 16)
            k = side + rnd.uniform(-0.35, 0.35)
            m.box(x0 + i, y0, max(z0, z - h), x0 + i + 1, y1, z, "fire_white" if k > 0.75 else ("fire_yellow" if k > 0.25 else "fire_orange"))
            z -= h


def forge_base():
    """The plinth in the lava: basalt piers, a hot gutter along its front."""
    m = V.Model(200, 52, 24)
    rough(m, 0, 5, ("ter_basalt", "ter_scorch"), 3, 5)
    m.box(-94, -18, 0, 94, 20, 11, "ter_basalt")
    m.box(-95, -19, 11, 95, 21, 14, "opt_iron")
    m.box(-93, -17, 13, 93, 19, 14, "opt_iron2")
    for x in range(-88, 92, 16):                              # piers with a lit grate between each two
        m.box(x - 3, -23, 0, x + 3, -17, 13, "opt_iron")
        m.box(x - 3, -23, 13, x + 3, -17, 15, "copper")
        if x < 80:
            m.box(x + 4, -19, 3, x + 12, -17, 9, "fire_deep")
            for k in range(4):
                m.box(x + 4 + k * 2 + 0.5, -20, 2, x + 5 + k * 2 + 0.5, -18, 10, "opt_iron2")
    for x0, x1 in ((-60, -12), (12, 60)):                     # the gutters from the stacks to the spout in the middle
        m.box(x0, -15, 13, x1, -9, 16, "opt_iron")
        m.box(x0, -14, 15, x1, -10, 16, "fire_yellow")
    m.box(-13, -24, 8, 13, -8, 17, "opt_iron")
    m.box(-10, -23, 16, 10, -9, 17, "fire_yellow")
    pour(m, -7, -25, 0, 7, -23, 16, 2)                        # and over the edge
    m.box(-10, -26, 0, -7, -22, 18, "opt_yellow2")
    m.box(7, -26, 0, 10, -22, 18, "opt_yellow2")
    return m


def forge_stack():
    """A blast stack: banded iron, stoves at its foot, metal poured down the front."""
    m = V.Model(54, 54, 176)
    m.cylinder((0, 0, 0), 24, 14, "z", "ter_basalt")
    m.cylinder((0, 0, 14), 21, 52, "z", "opt_iron", r2=18)
    m.cylinder((0, 0, 66), 18, 60, "z", "ter_basalt", r2=14)
    m.cylinder((0, 0, 126), 14, 30, "z", "opt_iron", r2=13)
    m.cylinder((0, 0, 156), 13, 10, "z", "opt_iron2", r2=19)
    m.cylinder((0, 0, 166), 19, 4, "z", "copper")
    m.cylinder((0, 0, 168), 15, 4, "z", 0)
    m.cylinder((0, 0, 165), 15, 3, "z", "liq_lava")
    X, Y, Z = np.broadcast_arrays(*m._grid())
    R = np.hypot(X, Y)
    on = m.g > 0
    ang = np.arctan2(X, -Y)
    for z in (14, 38, 64, 84, 104, 124, 144):                 # bands, with rivets
        r = float(R[on & (np.abs(Z - z - 1) < 1)].max())
        m.cylinder((0, 0, z), r + 1.5, 3, "z", "copper")
        m.fill((np.abs(Z - z - 1.5) < 0.6) & (R > r + 0.6) & (R < r + 2) & (np.abs(ang * 8 / math.pi % 1 - 0.5) < 0.12), "opt_iron2")
    for z in (46, 74, 94, 114, 134):                          # slits, the fire behind them
        hot = on & (R > 9) & (np.abs(ang) > 0.5) & (np.abs(ang) < 1.35) & (Z > z) & (Z < z + 7) & (np.abs(ang * 14 / math.pi % 1 - 0.5) < 0.24)
        m.fill(hot & (m.g > 0), "fire_orange")
        m.fill(hot & (Z < z + 3), "fire_yellow")
    rnd = random.Random(4)
    for _ in range(60):                                       # plates and soot
        a, z = rnd.uniform(-1.6, 1.6), rnd.uniform(16, 150)
        m.fill((np.abs(ang - a) < 0.16) & (np.abs(Z - z) < rnd.uniform(2, 5)) & np.isin(m.g, (V.M["opt_iron"], V.M["ter_basalt"])), rnd.choice(("opt_iron2", "ter_scorch", "rust2")))
    # the tap high on the front, its fall and the runner that catches it
    m.box(-7, -24, 98, 7, -10, 101, "opt_iron")
    m.box(-7, -24, 101, -5, -10, 106, "opt_yellow2")
    m.box(5, -24, 101, 7, -10, 106, "opt_yellow2")
    m.box(-5, -24, 100, 5, -8, 103, "fire_yellow")
    pour(m, -5, -25, 12, 5, -22, 103, 8)
    m.box(-9, -27, 10, 9, -18, 15, "opt_iron")
    m.box(-7, -26, 14, 7, -19, 16, "fire_yellow")
    for sx in (-1, 1):                                        # the ladder and a down pipe
        line3(m, (sx * 19, -14, 14), (sx * 15, -11, 150), "pipe", r=1.6)
    for z in range(20, 150, 5):
        r = 21 - (z - 14) * 0.052
        m.box(-r - 2, 2, z, -r + 1, 7, z + 1, "opt_yellow")
    m.cylinder((0, 0, 118), 21, 2, "z", "opt_iron2")          # the gallery
    m.fill((np.abs(R - 20.4) < 0.8) & (Z > 120) & (Z < 126) & (np.abs(ang * 12 / math.pi % 1 - 0.5) < 0.16), "opt_yellow2")
    m.fill((np.abs(R - 20.4) < 0.8) & (Z > 125) & (Z < 127), "opt_yellow")
    m.box(-7, -24, 118, 7, -14, 128, 0)
    return m


def forge_frame():
    """What the banner hangs in (87 x 140 voxels of it): iron with a red-hot
    inner rim, a crown of teeth and lamps."""
    m = V.Model(98, 16, 160)
    m.box(-47, 0, 0, 47, 6, 150, "opt_iron2")
    for x in (-47, 43.5):
        m.box(x, -4, 0, x + 3.5, 6, 152, "opt_iron")
    m.box(-47, -4, 0, 47, 6, 4, "opt_iron")
    m.box(-47, -4, 147, 47, 6, 153, "opt_iron")
    for x in (-44.5, 43.5):
        m.box(x - 0.5, -2, 3, x + 1.5, 0, 148, "fire_yellow")
    m.box(-44, -3, 146, 44, 0, 147.5, "fire_yellow")
    m.box(-44, -5, 4, 44, 0, 5, "fire_orange")
    for x in range(-42, 44, 12):
        m.box(x, -5, 149, x + 4, 5, 157, "copper")
        m.box(x + 1, -6, 151, x + 3, -4, 154, "molten")
    for z in range(10, 146, 17):
        for x in (-47, 44):
            m.box(x, -5, z, x + 3, -3, z + 3, "copper")
    return m


# ---------------------------------------------------------- crystal city


def _glow(m, z0, z1, n, seed, mat="helix_glow"):
    """Sparks deep in the stone, showing at its faces."""
    rnd = np.random.default_rng(seed)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    on = np.isin(m.g, [V.M[k] for k in ("oru_lilac", "oru_lilac2", "oru_plum", "teal")]) & (Z > z0) & (Z < z1)
    m.g[on & (rnd.random(m.g.shape) < n)] = V.M[mat]


def prism_back():
    """The tall ones behind, leaning apart to leave the hologram its room."""
    m = V.Model(108, 56, 144)
    islet(m, 0, 6, ("ter_rego3", "oru_stone", "oru_plum2"), 9, 5)
    shard(m, 0, 10, 0, 138, 15, "oru_lilac", (0.0, 0.0), "umbra_seam")
    shard(m, -22, 6, 0, 112, 11, "oru_lilac2", (-0.13, 0.0), "cyan")
    shard(m, 22, 6, 0, 120, 11, "teal", (0.13, 0.0), "umbra_seam")
    shard(m, -36, 0, 0, 62, 8, "teal", (-0.12, -0.02), "cyan")
    shard(m, 37, 0, 0, 56, 8, "oru_lilac", (0.10, -0.02), "umbra_seam")
    shard(m, 10, -10, 0, 50, 6, "oru_lilac2", (0.10, -0.05), "cyan")
    shard(m, -11, -10, 0, 40, 6, "oru_lilac", (-0.08, -0.05), "umbra_seam")
    _glow(m, 10, 140, 0.012, 2)
    return m


def prism_side():
    """A cluster for either end."""
    m = V.Model(76, 60, 112)
    islet(m, 0, 5, ("ter_rego3", "oru_stone", "oru_plum2"), 12, 5)
    shard(m, -4, 6, 0, 106, 13, "teal", (-0.10, 0.0), "cyan")
    shard(m, 14, 2, 0, 74, 9, "oru_lilac", (0.12, 0.0), "umbra_seam")
    shard(m, -21, -4, 0, 54, 8, "oru_lilac2", (-0.10, -0.03), "umbra_seam")
    shard(m, 4, -13, 0, 36, 7, "oru_lilac", (0.02, -0.05), "cyan")
    shard(m, 24, -10, 0, 28, 5, "teal", (0.14, -0.04), "cyan")
    shard(m, -14, -18, 0, 20, 4, "teal", (-0.10, -0.05), "umbra_seam")
    _glow(m, 8, 100, 0.012, 5)
    return m


def prism_front():
    """The emitter: a ring of cut stones round a pool of light."""
    m = V.Model(132, 60, 30)
    islet(m, 0, 4, ("ter_rego3", "oru_stone"), 21, 5)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    d = np.hypot(X / 60.0, Y / 25.0)
    m.fill((d < 1.0) & (Z < 8), "oru_indigo2")
    m.fill((d < 0.96) & (Z >= 8) & (Z < 9), "oru_indigo")
    m.fill((np.abs(d - 0.86) < 0.035) & (Z >= 8) & (Z < 10), "neon_cyan")
    m.fill((np.abs(d - 0.62) < 0.035) & (Z >= 8) & (Z < 10), "umbra_seam")
    m.fill((d < 0.36) & (Z >= 8) & (Z < 10), "helix_glow")
    m.fill((d < 0.2) & (Z >= 9) & (Z < 11), "lamp_white")
    m.fill((np.abs(d - 0.99) < 0.03) & (Z > 2) & (Z < 5), "neon_violet")
    for k in range(14):
        a = math.tau * (k + 0.5) / 14
        h = 12 + (k * 7) % 11 if math.sin(a) > -0.3 else 8 + (k * 5) % 5
        shard(m, math.cos(a) * 59, math.sin(a) * 24.5, 0, h + 6, 3.4, ("teal", "oru_lilac", "oru_lilac2")[k % 3], (math.cos(a) * 0.3, math.sin(a) * 0.2), ("cyan", "umbra_seam")[k % 2])
    return m


# -------------------------------------------------------------- dome city


def _ice(m, on, seed):
    """Paint `on` as ice: pale at its skin, blue where it is thick, cracked."""
    n = F.noise3(m.g.shape, 9, seed)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    m.fill(on, "ice_blue")
    m.fill(on & (n > 0.50), "ice_white")
    m.fill(on & (n < 0.30), "ice_deep")
    m.fill(on & (np.abs(n - 0.48) < 0.012), "ice_spray")


def frost_base():
    m = V.Model(192, 54, 26)
    islet(m, 0, 9, ("ice_top", "ice_white"), 31, 6)
    ice = m.g > 0
    X, Y, Z = np.broadcast_arrays(*m._grid())
    m.fill(ice & (Z < 5), "ice_deep")
    m.fill(ice & (Z < 2), "cyan_dim")
    rnd = random.Random(8)
    for k in range(16):                                       # blocks pushed up round it
        a = math.tau * k / 16
        x, y = math.cos(a) * 80, math.sin(a) * 19
        shard(m, x, y, 0, rnd.uniform(12, 22), rnd.uniform(4, 7), "ice_white", (math.cos(a) * 0.3, 0.0), "ice_spray")
    m.g[np.isin(m.g, [V.M[k] for k in ("oru_lilac2", "oru_pale")])] = V.M["ice_blue"]
    for x in (-66, 66):                                       # the heaters that keep it from growing
        m.box(x - 6, -22, 6, x + 6, -14, 15, "white2")
        m.box(x - 5, -23, 8, x + 5, -21, 13, "fire_orange")
    return m


def _slab(m, r):
    X, Y, Z = np.broadcast_arrays(*m._grid())
    n = F.noise3((m.sx, 2, m.sz), 11, 77)[:, :1, :]
    top = 137 - np.abs(X) ** 2 * 0.003 + (n - 0.5) * 6
    return (np.abs(X) < 49 + (n - 0.5) * 9 - r) & (Z < top - r)


def frost_back():
    """The slab a banner is frozen into."""
    m = V.Model(110, 22, 144)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    on = _slab(m, 0) & (Y > -4) & (Y < 9 - Z * 0.02)
    _ice(m, on, 5)
    m.fill(on & (Z > 128 - np.abs(X) * 0.1) & (Y > -2), "ice_top")
    return m


def frost_rim():
    """Its front edge, over the banner: frost creeping in, snow on top, icicles."""
    m = V.Model(110, 16, 144)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    n = F.noise3((m.sx, 2, m.sz), 6, 13)[:, :1, :]
    inside = (np.abs(X) < 44 - n * 5) & (Z > 4 + n * 6) & (Z < 131 - n * 4)
    on = _slab(m, 0) & ~inside & (Y > -5) & (Y < 5)
    _ice(m, on, 6)
    edge = on & (np.abs(X) < 46 - n * 5) & (Z > 2 + n * 6) & (Z < 133 - n * 4) & (Y < -3)
    m.fill(edge, "ice_spray")
    rnd = random.Random(3)
    for x in range(-42, 44, 3):                               # icicles
        h = rnd.uniform(2, 8) if abs(x) < 36 else rnd.uniform(8, 26)
        for k in range(int(h)):
            r = 1.2 * (1 - k / h)
            m.box(x - r, -6, 129 - k, x + r, -6 + r * 2, 130 - k, "ice_white" if k < h - 2 else "ice_spray")
    top = _slab(m, 0) & ~_slab(m, 5) & (Z > 118) & (Y > -7) & (Y < 7)
    m.fill(top, "ice_top")
    return m


# ------------------------------------------------------------ walled city


def pavise_tower():
    """A beacon tower in the town wall's stone, its pennant down the front."""
    m = V.Model(56, 56, 146)
    islet(m, 0, 5, ("ter_sand", "ter_dirt"), 41, 4)
    m.box(-22, -20, 0, 22, 20, 16, "ter_dirt")
    m.box(-20, -18, 16, 20, 18, 18, "ter_sand")
    for k in range(5):                                        # battered walls
        t = 17 - k * 1.1
        m.box(-t, -t, 18 + k * 20, t, t, 38 + k * 20, "ter_sand" if k % 2 == 0 else "fabric_oat2")
        m.box(-t - 1, -t - 1, 36 + k * 20, t + 1, t + 1, 38 + k * 20, "ter_dirt")
    m.box(-18, -18, 114, 18, 18, 120, "ter_sand")
    for x in range(-18, 18, 9):
        for y in (-18, 13):
            m.box(x, y, 120, x + 5, y + 5, 126, "ter_sand")
        for y in (-18, 13):
            m.box(y, x, 120, y + 5, x + 5, 126, "ter_sand")
    m.cylinder((0, 0, 120), 6, 8, "z", "opt_iron")
    m.cylinder((0, 0, 128), 8, 8, "z", "copper", r2=14)
    m.cylinder((0, 0, 135), 12, 3, "z", "fire_orange")
    X, Y, Z = np.broadcast_arrays(*m._grid())
    rnd = np.random.default_rng(6)                            # courses of stone
    stone = np.isin(m.g, (V.M["ter_sand"], V.M["fabric_oat2"]))
    row = (Z // 5).astype(int)
    joint = (Z % 5 < 1) | (((X + Y + row * 4) % 9) < 1)
    m.fill(stone & joint & (rnd.random(m.g.shape) < 0.75), "ter_dirt")
    m.box(-11, -20, 105, 11, -17, 108, "brass")               # the pennant
    for z in range(34, 106):
        cut = max(0.0, 44 - z) * 1.0
        for x in range(-9, 9):
            if z < 44 and abs(x + 0.5) < cut:
                continue
            m.box(x, -19.5 - (1 if math.sin(x * 0.7 + z * 0.09) > 0.3 else 0), z, x + 1, -17.5, z + 1, "gold" if abs(abs(x + 0.5) - 7.5) < 0.6 or z in (100, 101) else "war_red")
    d = np.abs(X) + np.abs(Z - 76) * 0.75
    front = np.isin(m.g, (V.M["war_red"],)) & (Y < -17)
    m.fill(front & (d < 7) & (d > 4), "gold")
    m.fill(front & (d < 2), "gold")
    for z in (52, 72, 92):
        for s in (-1, 1):
            m.box(s * 13 - 1.5, -17.5, z, s * 13 + 1.5, -12, z + 7, "fire_yellow", only_solid=True)
    return m


def pavise_beam():
    """The beam between the towers, with the chains the cloth hangs on."""
    m = V.Model(176, 14, 30)
    m.box(-88, -4, 18, 88, 4, 26, "wood_warm2")
    m.box(-88, -5, 20, 88, 5, 22, "wood_warm")
    for x in range(-84, 88, 24):
        m.box(x - 2, -5, 17, x + 2, 5, 27, "brass")
    for x in (-72, -36, 0, 36, 72):
        for z in range(0, 18, 3):
            m.box(x - 1.5, -2 if z % 2 else -1, z, x + 1.5, 0 if z % 2 else 1, z + 2, "steel2")
    return m


# ----------------------------------------------------------- harbour city


def crane_base():
    m = V.Model(200, 52, 38)
    for x in range(-90, 96, 20):                              # piles
        for y in (-18, 16):
            m.cylinder((x, y, 0), 3.4, 12, "z", "bark2")
            m.cylinder((x, y, 9), 3.8, 2, "z", "steel2")
    m.box(-97, -22, 11, 97, 21, 14, "wood_warm2")
    for x in range(-96, 97, 6):
        m.box(x, -22, 13, x + 5, 21, 15, "wood_warm" if x % 4 else "wood_warm2")
    m.box(-97, -24, 10, 97, -22, 15, "hazard")
    X, Y, Z = np.broadcast_arrays(*m._grid())
    m.fill((m.g == V.M["hazard"]) & ((X + Z) % 8 < 4), "hazard_k")
    for x, c in ((-46, "teal"), (-16, "war_red"), (18, "opt_yellow2"), (47, "blue2")):       # boxes waiting to go
        h = 12 if x != 18 else 20
        m.box(x - 13, -8, 15, x + 13, 6, 15 + h, c)
        for k in range(-12, 13, 3):
            m.box(x + k, -9, 16, x + k + 1, -8, 14 + h, c)
        m.box(x - 13, -9, 15, x - 12, 6, 15 + h, "steel2")
        m.box(x + 12, -9, 15, x + 13, 6, 15 + h, "steel2")
    return m


def crane_leg():
    """A lattice leg of the gantry."""
    m = V.Model(44, 48, 138)
    for x in (-14, 14):
        for y in (-17, 17):
            m.box(x - 2.5, y - 2.5, 0, x + 2.5, y + 2.5, 136, "war_red2")
            m.box(x - 4, y - 4, 0, x + 4, y + 4, 6, "opt_iron")
    for k, z in enumerate(range(6, 130, 26)):
        for y in (-17, 17):
            line3(m, (-14, y, z), (14, y, z + 26), "white2", r=1.3)
            line3(m, (14, y, z), (-14, y, z + 26), "white2", r=1.3)
            m.box(-14, y - 1.5, z - 1, 14, y + 1.5, z + 2, "war_red2")
        for x in (-14, 14):
            line3(m, (x, -17, z), (x, 17, z + 26), "war_red2", r=1.2)
            m.box(x - 1, -17, z - 1, x + 1, 17, z + 2, "war_red2")
        m.box(-15, -21, z, -13, -19, z + 2, "lamp_red" if k % 2 else "lamp_white")
    return m


def crane_beam():
    m = V.Model(214, 44, 26)
    for y in (-15, 15):
        m.box(-105, y - 3, 0, 105, y + 3, 4, "war_red2")
        m.box(-105, y - 2, 14, 105, y + 2, 17, "war_red2")
        for x in range(-104, 104, 13):
            line3(m, (x, y, 3), (x + 6.5, y, 15), "white2", r=1.2)
            line3(m, (x + 6.5, y, 15), (x + 13, y, 3), "white2", r=1.2)
    for x in range(-100, 104, 25):
        m.box(x, -15, 14, x + 2, 15, 16, "opt_iron")
        m.box(x, -19, 5, x + 2, -17, 8, "lamp_amber")
    for x in (-105, 101):
        m.box(x, -17, 0, x + 4, 17, 18, "war_red2")
        m.box(x + 1, -1, 18, x + 3, 1, 23, "steel2")
        m.box(x + 1, -1, 22, x + 3, 1, 24, "lamp_red")
    return m


def crane_trolley():
    """The trolley on the beam with four falls of rope."""
    m = V.Model(130, 34, 34)
    m.box(-58, -13, 24, 58, 13, 28, "opt_yellow2")
    m.box(-60, -14, 27, 60, 14, 30, "opt_iron")
    for x in (-52, 52):
        for y in (-1.5, 1.5):
            m.box(x - 0.5, y - 0.5, 0, x + 0.5, y + 0.5, 25, "steel")
        m.box(x - 4, -3, 0, x + 4, 3, 5, "opt_yellow2")
        m.cylinder((x, -5, 25), 4, 3, "y", "steel2")
    return m


def crane_board():
    """The hoarding on the hook (143 x 89 voxels of banner)."""
    m = V.Model(152, 10, 100)
    m.box(-75, 0, 0, 75, 4, 98, "opt_iron2")
    m.box(-75, -3, 0, 75, 4, 3, "steel2")
    m.box(-75, -3, 94, 75, 4, 98, "steel2")
    for s in (-1, 1):
        m.box(min(s * 75, s * 72), -3, 0, max(s * 75, s * 72), 4, 98, "steel2")
    for x in range(-70, 72, 14):
        m.box(x, -4, 95, x + 3, -2, 97, "lamp_white")
    for x in (-75, 67):
        for z in (0, 90):
            m.box(x, -4, z, x + 8, 5, z + 8, "opt_yellow2")
    return m


# ------------------------------------------------------------- stilt city


def _squircle(m, a, b, z0, k):
    X, Y, Z = np.broadcast_arrays(*m._grid())
    return np.abs(X / a) ** k + np.abs((Z - z0) / b) ** k


def _resin(m, on, seed):
    n = F.noise3(m.g.shape, 8, seed)
    m.fill(on, "vn_resin")
    m.fill(on & (n > 0.57), "vn_resin3")
    m.fill(on & (n < 0.36), "vn_resin2")
    m.fill(on & (np.abs(n - 0.56) < 0.010), "vn_yolk")


def amber_base():
    """Stilts and roots in the mire, dripping."""
    m = V.Model(180, 54, 34)
    rnd = random.Random(12)
    for k in range(17):
        a = -math.pi + math.tau * k / 17
        x, y = math.cos(a), math.sin(a)
        p0, p1, p2 = (x * 84, y * 23, 0), (x * 58, y * 15, 13 + rnd.uniform(0, 5)), (x * 34, y * 6, 26)
        line3(m, p0, p1, "vn_resin2", r=3.6)
        line3(m, p1, p2, "vn_resin", r=4.4)
        if k % 3 == 0:
            m.ellipsoid((x * 64, y * 17 - 2, 13), (6, 5, 7), "vn_yolk")
            m.ellipsoid((x * 64, y * 17, 11), (7.5, 5.5, 6), "vn_resin2", only_empty=True)
    m.ellipsoid((0, 0, 28), (52, 17, 10), "vn_resin")
    m.fill((F.noise3(m.g.shape, 7, 4) > 0.6) & (m.g == V.M["vn_resin"]), "vn_resin3")
    return m


def amber_back():
    m = V.Model(110, 26, 144)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    s = _squircle(m, 53, 71, 71, 5)
    _resin(m, (s < 1 - np.clip(Y, 0, 12) ** 2 * 0.004) & (Y > -4) & (Y < 11), 21)
    return m


def amber_rim():
    """The lip of the drop, over the banner's edge."""
    m = V.Model(110, 22, 144)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    n = F.noise3((m.sx, 2, m.sz), 10, 4)[:, :1, :]
    s = _squircle(m, 53, 71, 71, 5)
    hole = np.abs(X / (43 - n * 4)) ** 8 + np.abs((Z - 71) / (62 - n * 3)) ** 8
    round_ = np.clip((1.0 - s) * 14, 0, 6) * np.where(Z > 100, 0.4, 1.0)
    on = (s < 1) & (hole > 1) & (Y > -4 - round_) & (Y < 4)
    _resin(m, on, 22)
    m.fill(on & (hole < 1.35) & (Y < -4), "vn_resin3")
    rnd = random.Random(9)
    for x in range(-32, 36, 9):                               # drips
        h = rnd.uniform(1, 4) if abs(x) < 30 else rnd.uniform(10, 22)
        z = 132
        for k in range(int(h)):
            r = 1.4 - k / h * 0.7
            m.box(x - r, -7, z - k, x + r, -7 + r * 2, z - k + 1, "vn_resin3" if k % 5 else "vn_yolk")
        m.ellipsoid((x, -6, z - h), (2, 2, 2.6), "vn_yolk")
    for k in range(9):                                        # blisters with light in them
        a = math.tau * k / 9 + 0.2
        x, z = math.cos(a) * 47, 71 + math.sin(a) * 65
        m.ellipsoid((x, -6, z), (4.5, 4, 5), "vn_yolk")
        m.ellipsoid((x, -4, z), (6, 4, 6.5), "vn_resin2", only_empty=True)
    return m


# ---------------------------------------------------------- pressure city


def _globe(front):
    R = 53.0
    m = V.Model(110, 110, 110)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    z = Z - 55
    r = np.sqrt(X ** 2 + Y ** 2 + z ** 2)
    skin = np.abs(r - R) < 1.1
    half = (Y < 0) if front else (Y >= 0)
    az = np.arctan2(Y, X) * 12 / math.tau
    wide = np.cos(np.arcsin(np.clip(z / R, -1, 1)))
    rib = (np.abs(az - np.round(az)) * wide * R * math.tau / 12 < 1.1) & (~np.isin(np.round(az) % 12, (8, 9, 10)) | (np.abs(z) > 27))
    belt = np.abs(np.abs(z) - 27) < 1.1
    eq = np.abs(z) < 1.6
    m.fill(skin & half & (rib | belt), "white2")
    m.fill((np.abs(r - R - 0.5) < 1.8) & half & eq, "steel2")
    m.fill((np.abs(r - R - 1.5) < 1.0) & half & (np.abs(z) < 0.6), "neon_cyan")
    knot = (np.abs(az - np.round(az)) * wide * R * math.tau / 12 < 2.0) & (np.abs(np.abs(z) - 27) < 2.0)
    m.fill((np.abs(r - R) < 1.9) & half & knot, "neon_cyan")
    m.fill((np.hypot(X, Y) < 8) & (np.abs(r - R) < 1.8) & half & (np.abs(z) > 30), "steel2")
    return m


def globe_back():
    return _globe(False)


def globe_front():
    return _globe(True)


def globe_base():
    """Its cradle: a ring on four landing legs over the pool."""
    m = V.Model(156, 66, 34)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    d = np.hypot(X / 60.0, Y / 25.0)
    m.fill((d < 1) & (d > 0.72) & (Z > 14) & (Z < 24), "white2")
    m.fill((d < 1.03) & (d > 0.97) & (Z > 17) & (Z < 20), "neon_cyan")
    m.fill((d < 0.72) & (Z > 14) & (Z < 18), "gunmetal2")
    m.fill((np.abs(d - 0.5) < 0.05) & (Z > 16) & (Z < 19), "helix_glow")
    m.fill((d < 0.22) & (Z > 16) & (Z < 20), "lamp_white")
    for sx in (-1, 1):
        for sy in (-1, 1):
            line3(m, (sx * 46, sy * 13, 20), (sx * 69, sy * 24, 5), "steel2", r=3.4)
            line3(m, (sx * 40, sy * 17, 14), (sx * 64, sy * 24, 5), "gunmetal", r=1.8)
            m.cylinder((sx * 69, sy * 24, 0), 7, 5, "z", "white2")
            m.box(sx * 57 - 2, sy * 18 - 3, 15, sx * 57 + 2, sy * 18 - 1, 19, "hazard")
    return m


# -------------------------------------------------------------- river city


def mast_base():
    m = V.Model(150, 54, 26)
    for x, r in ((-52, 14), (52, 14), (0, 22)):               # moored drums
        m.cylinder((x, 0, 0), r, 9, "z", "umbra_black")
        m.cylinder((x, 0, 6), r + 1, 2, "z", "neon_cyan" if x else "neon_pink")
    m.box(-70, -12, 9, 70, 12, 14, "gunmetal2")
    m.box(-71, -13, 13, 71, 13, 15, "steel2")
    for x in range(-64, 66, 16):
        m.box(x, -14, 9, x + 8, -12, 12, "cyan_dim")
    m.box(-16, -14, 14, 16, 14, 24, "gunmetal")
    m.box(-12, -15, 16, 12, -13, 21, "neon_pink")
    return m


def mast_pole():
    m = V.Model(54, 30, 186)
    for x in (-19, 19):
        m.box(x - 4, -2, 0, x + 4, 8, 174, "gunmetal2")
        m.box(x - 1, -3, 0, x + 1, -1, 172, "umbra_seam")
    for z in range(4, 172, 16):
        line3(m, (-19, 4, z), (19, 4, z + 16), "steel2", r=1.4)
        line3(m, (19, 4, z), (-19, 4, z + 16), "steel2", r=1.4)
    m.box(-25, -4, 170, 25, 10, 176, "steel2")
    m.box(-1, 2, 176, 1, 4, 183, "steel")
    m.box(-2, 1, 182, 2, 5, 184, "lamp_red")
    return m


def mast_screen(a="neon_cyan", b="neon_pink"):
    """A screen (126 x 79 voxels of banner) in two colours of tube."""
    m = V.Model(138, 14, 90)
    m.box(-66, 0, 0, 66, 6, 86, "umbra_black")
    m.box(-67, -3, 0, 67, 6, 3, "gunmetal")
    m.box(-67, -3, 83, 67, 6, 86, "gunmetal")
    for s in (-1, 1):
        m.box(min(s * 67, s * 64), -3, 0, max(s * 67, s * 64), 6, 86, "gunmetal")
    m.box(-67, -5, 86, 20, -3, 88, a)
    m.box(-69, -5, 30, -67, -3, 88, a)
    m.box(-20, -5, 1, 67, -3, 3, b)
    m.box(67, -5, 1, 69, -3, 58, b)
    for x in range(-60, 62, 20):
        m.box(x, 0, 86, x + 6, 5, 88, "steel2")
    return m


def mast_screen_v2():
    return mast_screen("neon_violet", "neon_amber")


OWN = {"vx_ag_frost": "kraken", "vx_ag_amber": "nest"}        # whose colours a design borrows (voxlib.py BOOKS)
MODELS = {"vx_ag_" + f.__name__: f for f in (
    forge_base, forge_stack, forge_frame, prism_back, prism_side, prism_front, frost_base, frost_back, frost_rim, pavise_tower, pavise_beam,
    crane_base, crane_leg, crane_beam, crane_trolley, crane_board, amber_base, amber_back, amber_rim, globe_base, globe_back, globe_front,
    mast_base, mast_pole, mast_screen, mast_screen_v2)}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    names = [n for n in MODELS if not want or any(n.startswith("vx_ag_" + a) or n == a for a in want)]
    if not names:
        sys.exit("unknown model (choose from %s)" % ", ".join(MODELS))
    for n in names:
        m = MODELS[n]()
        m.extra["true_shade"] = True
        m.book = OWN.get(n.rsplit("_", 1)[0])
        m.g[:, :, -1] = 0                                        # a full top layer would draw dark
        man = m.export(n, blend=not fast, preview=not fast)
        assert man["w"] * (man["depth"] + 1) <= 16384, (n, man["w"] * man["depth"])
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
