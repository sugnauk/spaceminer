"""The casino (godot/src/stations/casino_deck.gd): the only one there is, close
in round a star. Run from the repo root, then a Godot import:

    python3 art/voxel/pipeline/casino.py [names or name starts]

Wine and navy, brass and warm lamps, the same make as the games tables
(cards.py, cup.py). South is -y.

| model | what |
|---|---|
| vx_cas_orbit_0..2 | the Orbit wheel: a star, its rings, and the pockets round it |
| vx_cas_bets | a smaller one, for the others |
| vx_cas_redline | a Redline table, the reactor gauge at the dealer's hand |
| vx_cas_redline_mine, vx_cas_dice_mine, vx_cas_reel_0_mine..2 | the same, while you play there: cleared for what the game draws |
| vx_cas_cloth | where your chips go down for Orbit, before the wheel |
| vx_cas_dice | the Meteors table, a long tub with a moon's floor |
| vx_cas_reel_0..2 | an Ore Reels machine, three liveries |
| vx_cas_cage_0..1 | the cashier, behind brass bars |
| vx_cas_stool, vx_cas_lamp, vx_cas_column, vx_cas_rope | what stands about |
| vx_cas_glass | a tile of the great window |
| vx_cas_drop_0..3, vx_cas_wall_0..3 | panelling: the face of a step, the outer wall |
| vx_cas_kerb, vx_cas_rail (and _side), vx_cas_stairs | the edge of the floor, the rails, a flight |
| vx_cas_booth, vx_cas_planter, vx_cas_house | a booth, a palm, the house's Broadside table |
| vx_cas_edge_N | marble with its carpet edges dressed, N the sides and corners |
| vx_cas_gala_string, vx_cas_gala_banner | what goes up on gala night |
| vx_cas_reel_home | the reels to take home (stations/decor.gd) |
| vx_cas_carpet_0..3, vx_cas_marble, vx_cas_runner | floor tiles |
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from cup import foot, lathe, little_ship  # noqa: E402
from festivals import grid, new, strips  # noqa: E402
from sixth_ship import tube  # noqa: E402
from thessil_things import ball  # noqa: E402

TAU = math.tau
POCKETS = 25                      # twelve red, twelve navy, and the black hole (casino/orbit.gd)
CHIPS = ("red", "ivory", "teal", "gold", "corv_navy")


def chips(m, x, y, z, n, mat):
    """A stack of n chips, a pale edge on every other one."""
    X, Y, Z = grid(m)
    d = np.hypot(X - x, Y - y)
    for i in range(n):
        m.fill((d < 1.3) & (Z >= z + i * 0.5) & (Z < z + i * 0.5 + 0.5), mat if i % 2 == 0 else "ivory2" if mat != "ivory" else "gold2")


def card(m, x, y, z, up=True, red=False):
    m.box(x, y, z, x + 3, y + 4.5, z + 0.5, "ivory" if up else "corv_navy")
    if up:
        m.box(x + 1, y + 1.5, z + 0.5, x + 2, y + 3, z + 1, "red" if red else "umbra_black")
    else:
        m.box(x + 1, y + 1.5, z + 0.5, x + 2, y + 3, z + 1, "gold")


# ================================================================ the tables


def orbit():
    """A wheel you could park a skiff in. The star is the lamp of the whole room."""
    m = new(108, 84, 46)
    x, y, z = grid(m)
    k = 0.76                                                  # wider than deep, like the room
    d = np.hypot(x, y / k)
    a = np.mod(np.arctan2(y / k, x) / TAU, 1) * POCKETS
    m.fill((d < 52) & (z < 2), "gunmetal")
    m.fill((d < 51) & (d > 49.6) & (z < 2.5), "lamp_amber")
    m.fill((d < 49) & (z < 11), "bark2")
    panel = np.mod(np.arctan2(y / k, x) / TAU * 40, 1)
    m.fill((d < 49.6) & (d > 47) & (z >= 3) & (z < 10) & (panel > 0.12) & (panel < 0.88), "wood_warm2")
    m.fill((d < 50.5) & (d > 42) & (z >= 11) & (z < 13), "red_dark")          # the padded rail
    m.fill((d < 50.2) & (d > 48.8) & (z >= 10.5) & (z < 11.5), "gold2")
    m.fill((d < 42.6) & (d > 41) & (z >= 11) & (z < 13.5), "gold")
    m.carve((d < 41) & (z >= 9))
    m.fill((d < 41) & (d > 33) & (z >= 8) & (z < 9 + (d - 33) * 0.3), "corv_navy2")      # the track the comet runs on
    m.fill((np.abs(d - 37) < 0.35) & (z >= 9) & (z < 9.6 + (d - 33) * 0.3), "gold2")
    ring = (d < 33) & (d > 24.5)
    idx = np.floor(a).astype(int) % POCKETS
    m.fill(ring & (z >= 7) & (z < 8), "red")
    m.fill(ring & (z >= 7) & (z < 8) & (idx % 2 == 0), "corv_navy")
    m.fill(ring & (z >= 7) & (z < 8) & (idx == 0), "teal_glow")
    m.carve(ring & (z >= 8))
    m.fill(ring & (z >= 8) & (z < 9.5) & (np.abs(np.mod(a + 0.5, 1) - 0.5) < 0.09), "gold")
    m.fill((np.abs(d - 24.5) < 0.8) & (z >= 7) & (z < 10), "gold")
    m.fill((np.abs(d - 33) < 0.7) & (z >= 7) & (z < 9.5), "gold2")
    m.fill((d < 24) & (z >= 7) & (z < 8 + (24 - d) * 0.12), "umbra_black")
    rnd = random.Random(9)
    for i in range(70):                                       # stars let into the lacquer
        q, r = rnd.random() * TAU, rnd.uniform(9, 23)
        px, py = r * math.cos(q), r * k * math.sin(q)
        zt = 8 + (24 - r) * 0.12
        m.box(px, py, zt - 1, px + 0.5, py + 0.5, zt + 0.5, rnd.choice(["ivory", "ivory", "gold", "helix_glow"]))
    for r in (13, 18.5):
        m.fill((np.abs(d - r) < 0.35) & (z >= 8) & (z < 9 + (24 - r) * 0.12), "gold2")
    lathe(m, [8, 10, 12, 16, 19], [7, 6.4, 3, 2, 3.4], "gold2")
    ball(m, (0, 0, 27), 9.4, "lamp_amber")
    s = np.sqrt(x ** 2 + y ** 2 + (z - 27) ** 2)
    n = np.sin(x * 0.9 + 1.3 * np.sin(z * 0.7)) * np.cos(y * 0.8 + z * 0.5)
    m.fill((s < 9.4) & (n > 0.45), "fire_yellow")
    m.fill((s < 9.4) & (n < -0.55), "fire_orange")
    for rr, tx, ty in ((15.5, 0.22, 0.1), (21, -0.16, 0.2)):  # the rings the planets ride
        plane = z - 27 - x * tx - y * ty
        m.fill((np.abs(np.sqrt(x ** 2 + y ** 2 + (z - 27) ** 2) - rr) < 0.55) & (np.abs(plane) < 0.6), "gold")
    for rr, tx, ty, q, r, mat, band in ((15.5, 0.22, 0.1, 3.6, 2.6, "teal", "ivory2"), (21, -0.16, 0.2, 5.3, 3.6, "copper", "ochre"), (21, -0.16, 0.2, 2.2, 1.9, "corv_navy", "blue2")):
        px, py = math.cos(q) * rr, math.sin(q) * rr
        n_ = math.sqrt(1 + (math.cos(q) * tx + math.sin(q) * ty) ** 2)
        c = (px / n_, py / n_, 27 + (px * tx + py * ty) / n_)
        ball(m, c, r, mat)
        m.fill(((x - c[0]) ** 2 + (y - c[1]) ** 2 + (z - c[2]) ** 2 < r * r) & (np.mod(z - c[2], 2) < 0.7), band)
    for i in range(9):                                        # chips left on the rail
        q = rnd.random() * TAU
        chips(m, 46 * math.cos(q), 46 * k * math.sin(q), 13, rnd.randint(2, 6), rnd.choice(CHIPS))
    return m


def bets():
    """The cloth for Orbit: the pockets as squares, the long bets along the foot."""
    m = new(52, 26, 18)
    m.block(-22, -8, 0, 22, 8, 2, "gunmetal", r=2)
    m.block(-19, -6, 2, 19, 6, 11, "bark2", r=2)
    m.block(-25, -12, 11, 25, 12, 13, "red_dark", r=3)
    m.block(-25.4, -12.4, 11, 25.4, 12.4, 11.5, "gold2", r=3)
    m.block(-23, -10, 13, 23, 10, 13.5, "corv_navy", r=2)
    for i in range(12):
        for j in range(2):
            c = "red" if (i + j) % 2 else "umbra_black"
            m.box(-18 + i * 3, -1 + j * 4.5, 13, -15.5 + i * 3, 3 + j * 4.5, 14, c)
    m.box(-21.5, -1, 13, -18.7, 7.5, 14, "teal_glow")
    for i, c in enumerate(("red", "umbra_black", "gold2", "gold2")):
        m.box(-18 + i * 9.1, -7.5, 13, -10 + i * 9.1, -3, 14, c)
    rnd = random.Random(4)
    for i in range(9):
        chips(m, -16.5 + rnd.randint(0, 11) * 3, rnd.choice([1, 5.5, -5]), 14, rnd.randint(1, 5), rnd.choice(CHIPS))
    return m


def redline(mine=False):
    """Half a moon of cloth. The gauge climbs with your hand: over the line, and it burns.
    mine: with the middle and the house's side cleared, for the hand you play there."""
    m = new(70, 44, 34)
    x, y, z = grid(m)
    d = np.hypot(x, (y - 12) / 0.92)
    half = y < 12
    m.fill((np.hypot(x, (y - 6) / 0.7) < 17) & half & (z < 2), "gunmetal")
    m.fill((np.hypot(x, (y - 6) / 0.7) < 14) & half & (z < 11), "bark2")
    m.fill((d < 32) & half & (z >= 11) & (z < 13), "red_dark")
    m.fill((d < 32.4) & (d > 30) & half & (z >= 11) & (z < 11.5), "gold2")
    m.fill((d < 28) & half & (z >= 13) & (z < 13.5), "st_teal")
    m.fill((np.abs(d - 27.6) < 0.5) & half & (z >= 13) & (z < 14), "gold")
    if mine:
        m.fill((np.abs(np.hypot(x, y + 10) - 3) < 0.4) & (z >= 13) & (z < 14), "gold")
    else:
        m.fill((np.abs(d - 13) < 0.4) & half & (z >= 13) & (z < 14) & (y < 9), "gold2")
    for i, q in enumerate((-2.72, -2.14, -1.57, -1.0, -0.42)):                      # five places
        px, py = 21 * math.cos(q), 12 + 21 * 0.92 * math.sin(q)
        if mine and 0 < i < 4:
            continue
        m.fill((np.abs(np.hypot(x - px, y - py) - 3.6) < 0.4) & (z >= 13) & (z < 14), "ivory2")
        if i != 3:
            chips(m, px, py, 13.5, 2 + i, CHIPS[i])
            qx, qy = 15 * math.cos(q), 12 + 15 * 0.92 * math.sin(q)
            card(m, qx - 3, qy - 2, 13.5, True, i % 2 == 0)
            card(m, qx, qy - 1, 14, True, i % 2 == 1)
    if not mine:
        card(m, -4, 5, 13.5, False)
        card(m, 0.5, 5, 13.5, True, True)
    bank = -24 if mine else -15
    m.box(bank, 8.5, 13, bank + 9.5, 11.5, 15, "gunmetal2")                                # the bank
    for i in range(4):
        chips(m, bank + 1.4 + i * 2.4, 10, 14, 4, CHIPS[i])
    m.box(7, 7, 13, 12, 11, 17, "corv_navy2")                                       # the shoe
    m.box(7, 6.4, 13, 12, 7, 15, "ivory")
    m.block(15, 7, 11, 23, 13, 15, "gunmetal2", r=1)                                # the gauge
    m.box(16.5, 8.5, 15, 21.5, 11.5, 31, "umbra_black")
    for i in range(7):
        m.box(17.5, 8, 16 + i * 2, 20.5, 8.6, 17.5 + i * 2, "gunmetal" if mine else ("teal_glow", "teal_glow", "teal_glow", "lamp_amber", "lamp_amber", "gunmetal", "gunmetal")[i])
    m.box(16, 7.8, 28, 22, 8.6, 28.6, "neon_red")
    m.block(15.5, 7.5, 31, 22.5, 12.5, 33, "gold2", r=1)
    return m


def cloth():
    """Where your chips go down for the great wheel; what is on it is drawn in the game."""
    m = new(100, 46, 18)
    for s in (-1, 1):
        m.block(s * 32 - 8, -9, 0, s * 32 + 8, 9, 2, "gunmetal", r=2)
        m.block(s * 32 - 6, -7, 2, s * 32 + 6, 7, 11, "bark2", r=2)
    m.block(-48, -22, 11, 48, 22, 13, "red_dark", r=3)
    m.block(-48.4, -22.4, 11, 48.4, 22.4, 11.5, "gold2", r=3)
    m.block(-45.5, -19.5, 13, 45.5, 19.5, 13.5, "gold", r=2)
    m.block(-45, -19, 13, 45, 19, 13.5, "corv_navy2", r=2)
    return m


def dice(mine=False):
    """A long tub, its floor a moon with craters; the dice are two lit rocks.
    mine: a cloth laid in at the right for your bets, and no rocks: you hold them."""
    m = new(84, 38, 22)
    x, y, z = grid(m)
    d = np.hypot(np.maximum(np.abs(x) - 24, 0), y)
    for s in (-1, 1):
        m.block(s * 24 - 8, -9, 0, s * 24 + 8, 9, 2, "gunmetal", r=2)
        m.block(s * 24 - 6, -7, 2, s * 24 + 6, 7, 8, "bark2", r=2)
    m.fill((d < 16.5) & (z >= 7) & (z < 17), "wood_warm2")
    m.fill((d < 16.8) & (z >= 7) & (z < 8), "gold2")
    m.fill((d < 17) & (z >= 16) & (z < 18), "red_dark")
    m.carve((d < 13.2) & (z >= 11))
    m.fill((d < 13.8) & (d >= 13.2) & (z >= 11) & (z < 18.5), "gold")
    m.fill((d < 13.2) & (z >= 10) & (z < 11), "ore_grey")
    rnd = random.Random(12)
    for i in range(13):
        px, py, r = rnd.uniform(-34, 34), rnd.uniform(-10, 10), rnd.uniform(1.4, 3.4)
        e = np.hypot(x - px, y - py)
        m.fill((d < 13) & (e < r) & (z >= 10.5) & (z < 11), "steel2")
        m.fill((d < 13) & (np.abs(e - r) < 0.5) & (z >= 10.5) & (z < 11.5), "ivory2")
    m.fill((d < 13) & (np.abs(x) < 0.4) & (z >= 10.5) & (z < 11.5), "gold2")
    if mine:
        m.fill((d < 13.2) & (z >= 11) & (z < 16), "ore_grey")
        for i in range(11):
            px, py, r = rnd.uniform(-35, -15), rnd.uniform(-10, 10), rnd.uniform(1.2, 2.8)
            e = np.hypot(x - px, y - py)
            m.fill((d < 13) & (e < r) & (z >= 15.5) & (z < 16), "steel2")
            m.fill((d < 13) & (np.abs(e - r) < 0.5) & (z >= 15.5) & (z < 16), "ivory2")
        m.fill((d < 13.2) & (x > -12.5) & (z >= 15.5) & (z < 16), "corv_navy2")
        m.fill((d < 13.2) & (np.abs(x + 12.5) < 0.5) & (z >= 15.5) & (z < 16), "gold")
    for px, py, t in () if mine else ((9, -2, "lamp_amber"), (15, 3, "lamp_amber")):
        m.block(px - 2, py - 2, 11, px + 2, py + 2, 15, "rock1", r=1)
        for q, w in ((-1, -1), (0.5, 0.5)):
            m.box(px + q, py + w, 15, px + q + 1, py + w + 1, 15.5, t)
            m.box(px + q, py - 2.5, 13 + w, px + q + 1, py - 2, 14 + w, t)
    for i in range(12):
        s = rnd.choice([-1, 1])
        chips(m, rnd.uniform(-28, 28), s * 15.2, 18, rnd.randint(2, 6), rnd.choice(CHIPS))
    return m


REEL = (("red_dark", "red"), ("corv_navy", "blue"), ("st_teal", "teal"))
ROCKS = (("neon_cyan", "tractor"), ("gold", "corv_gold"), ("neon_violet", "oru_lilac"), ("copper", "ochre"))


def reel_mine(v):
    """The one you sit at: a high window for its reels, which turn in the game, as
    the pot above it does and the lever beside it (casino_bits.py)."""
    a, b = REEL[v]
    m = new(28, 24, 52)
    m.block(-10, -8, 0, 10, 9, 3, "gunmetal", r=1.5)
    m.block(-9, -5, 3, 9, 8, 14, a, r=1.5)
    m.box(-6, -7.5, 9, 6, -5, 11, "gold2")
    m.box(-5, -7, 10.5, 5, -5.5, 11.5, "gunmetal")
    for k in range(4):
        m.box(-9, -6 + k, 13 + k * 0.5, 9, -5 + k, 14 + k * 0.5, "umbra_black")
    for i, c in enumerate(("lamp_amber", "neon_cyan", "neon_red")):
        m.box(-5.5 + i * 4, -5, 14, -3 + i * 4, -3, 15, c)
    m.block(-10, -1.5, 14, 10, 8, 38, a, r=1.5)
    m.box(-8.5, -2, 16, 8.5, 0, 38, "gold")
    m.box(-7.5, -2, 17, 7.5, 0, 37, "umbra_black")
    m.block(-10.5, -2, 38, 10.5, 8, 43, "gold2", r=1.5)
    m.box(-8.5, -2.5, 38.5, 8.5, 0, 42.5, "umbra_black")
    m.block(-8, -0.5, 43, 8, 7, 47, b, r=2)
    for i in range(6):
        m.box(-7 + i * 2.5, -1, 44, -5.5 + i * 2.5, 0, 45.5, "lamp_amber")
    ball(m, (0, 3, 48), 1.8, ("neon_red", "neon_cyan", "teal_glow")[v])
    m.block(9.5, -2, 16.5, 12.5, 2, 19.5, "gold2", r=1)
    return m


def reel(v):
    """A drill rig in small: three drums of ore behind glass, a lever, a tray."""
    a, b = REEL[v]
    m = new(26, 24, 46)
    m.block(-10, -8, 0, 10, 9, 3, "gunmetal", r=1.5)
    m.block(-9, -5, 3, 9, 8, 14, a, r=1.5)
    m.box(-6, -7.5, 9, 6, -5, 11, "gold2")                    # the tray
    m.box(-5, -7, 10.5, 5, -5.5, 11.5, "gunmetal")
    for i in range(4):
        chips(m, -3.6 + i * 2.4, -6.2, 11, 1 + i % 2, "gold")
    for k in range(6):                                        # a sloping desk with the buttons
        m.box(-9, -6 + k, 13 + k * 0.5, 9, -5 + k, 14 + k * 0.5, "umbra_black")
    for i, c in enumerate(("lamp_amber", "neon_cyan", "neon_red")):
        m.box(-5.5 + i * 4, -5, 14, -3 + i * 4, -3, 15, c)
    m.block(-9, 0, 14, 9, 8, 36, a, r=1.5)
    m.box(-8, -1, 18, 8, 0.5, 30, "gold")
    m.box(-7, -1.5, 19, 7, 0, 29, "umbra_black")
    for i in range(3):                                        # the drums, and a lump of ore on each
        x0 = -6.5 + i * 4.5
        m.box(x0, -2, 19.5, x0 + 4, -0.5, 28.5, "ivory")
        for r in range(3):
            hot, dim = ROCKS[(i * 2 + r + v) % 4] if r != 1 else ROCKS[v]
            z0 = 20 + r * 3
            m.box(x0 + 1, -2.5, z0, x0 + 3, -1.5, z0 + 2, hot)
            m.box(x0 + 0.5, -2.5, z0, x0 + 1.5, -1.5, z0 + 1, dim)
    m.box(-7.5, -2.6, 23.8, 7.5, -2, 24.2, "neon_red")
    m.block(-10, -1, 36, 10, 8, 38, "gold2", r=1.5)
    m.block(-8, -0.5, 38, 8, 7, 42, b, r=2)
    m.box(-6, -1, 39, 6, 0, 41, "lamp_amber")
    ball(m, (0, 3, 43), 1.8, ("neon_red", "neon_cyan", "teal_glow")[v])
    m.bar((9.5, 2, 20), (12, 0, 28), 0.7, "steel")
    ball(m, (12, 0, 29), 1.5, "red")
    return m


# ============================================================= the furniture


def cage():
    """The cashier: a long counter, brass bars, and the vault door behind."""
    m = new(120, 30, 56)
    m.block(-58, -10, 0, 58, -2, 3, "gunmetal", r=1)
    m.block(-57, -9, 3, 57, -2, 17, "bark2", r=1)
    for i in range(9):
        m.box(-54 + i * 12.2, -9.6, 5, -45 + i * 12.2, -9, 15, "wood_warm2")
        m.box(-51 + i * 12.2, -10, 9.4, -48 + i * 12.2, -9.4, 10.6, "gold2")
    m.block(-59, -11, 17, 59, 0, 19, "umbra_black", r=1)
    m.box(-59, -11.4, 17.6, 59, -11, 18.4, "gold2")
    for i in range(37):
        px = -54 + i * 3
        if not (abs(px + 27) < 5 or abs(px - 27) < 5) :
            m.box(px - 0.4, -5.5, 19, px + 0.4, -4.7, 40, "gold")
    for px in (-27, 27):                                      # the two windows
        m.box(px - 6, -6, 19, px - 5, -4, 34, "gold")
        m.box(px + 5, -6, 19, px + 6, -4, 34, "gold")
        m.box(px - 6, -6, 33, px + 6, -4, 34.5, "gold")
        chips(m, px + 3, -8, 19, 6, "red")
        chips(m, px - 3, -8, 19, 3, "gold")
        m.box(px - 4, -7, 42, px + 4, -6, 45, "lamp_amber")
    m.box(-57, -6.5, 40, 57, -3.5, 47, "corv_navy")
    m.box(-57, -7, 46, 57, -3, 47.5, "gold2")
    m.box(-57, -7, 39.5, 57, -3, 40.5, "gold2")
    x, y, z = grid(m)
    m.box(-57, 11, 0, 57, 14, 50, "corv_navy2")
    r = np.hypot(x, z - 24)
    m.fill((r < 17) & (y > 8) & (y < 12), "gunmetal2")
    m.fill((r < 17.5) & (r > 15) & (y > 7) & (y < 12), "gold2")
    m.fill((np.abs(r - 8) < 0.9) & (y > 5.5) & (y < 8), "steel")
    for i in range(6):
        q = i * TAU / 6
        m.bar((0, 6.5, 24), (8 * math.cos(q), 6.5, 24 + 8 * math.sin(q)), 0.7, "steel")
        ball(m, (13 * math.cos(q + 0.5), 8, 24 + 13 * math.sin(q + 0.5)), 1.4, "gold")
    return m


def stool():
    m = new(14, 14, 14)
    x, y, z = grid(m)
    d = np.hypot(x, y)
    m.fill((d < 4.5) & (z < 1.5), "gold2")
    m.fill((d < 1) & (z < 9), "gold")
    m.fill((d < 5) & (z >= 8.5) & (z < 11), "red_dark")
    m.fill((d < 5.4) & (d > 4.4) & (z >= 9) & (z < 9.6), "gold2")
    return m


def lamp():
    """A standing lamp: a small planet in a brass ring."""
    m = new(18, 18, 50)
    x, y, z = grid(m)
    foot(m, 5.5, 0)
    m.fill((np.hypot(x, y) < 0.9) & (z >= 4) & (z < 34), "gold2")
    ball(m, (0, 0, 40), 5, "lamp_amber")
    s = np.sqrt(x ** 2 + y ** 2 + (z - 40) ** 2)
    m.fill((np.abs(s - 7.4) < 0.5) & (np.abs(z - 40 - x * 0.35) < 0.6), "gold")
    m.fill((np.hypot(x, y) < 1.6) & (z >= 33) & (z < 36), "gold")
    return m


def column():
    """Dark marble with a gold foot and head, a lit line up each side."""
    m = new(28, 26, 68)
    x, y, z = grid(m)
    d = np.hypot(x, y)
    foot(m, 11, 0, "umbra_black")
    m.fill((d < 7.5) & (z >= 4) & (z < 56), "corv_navy2")
    vein_ = np.sin(x * 0.5 + z * 0.23 + 2 * np.sin(z * 0.11 + y * 0.4))
    m.fill((d < 7.5) & (d > 6) & (z >= 5) & (z < 56) & (np.abs(vein_) < 0.07), "gold2")
    for q in (-2.2, -0.94):
        m.fill((np.hypot(x - 7.2 * math.cos(q), y - 7.2 * math.sin(q)) < 0.9) & (z > 8) & (z < 52), "lamp_amber")
    lathe(m, [52, 56, 60, 62, 65], [7.6, 8, 9, 9.6, 9.6], "gold2")
    m.fill((d < 10) & (z >= 63) & (z < 66), "corv_navy2")
    m.fill((np.abs(d - 7) < 0.6) & (z >= 65.5) & (z < 66.5), "gold2")
    return m


def rope():
    m = new(52, 12, 22)
    x, y, z = grid(m)
    for px in (-22, 22):
        d = np.hypot(x - px, y)
        m.fill((d < 4) & (z < 1.5), "gold2")
        m.fill((d < 1) & (z < 17), "gold")
        ball(m, (px, 0, 18), 1.9, "gold")
    tube(m, [(-21, 0, 15), (-14, 0, 10.5), (-5, 0, 8.6), (5, 0, 8.6), (14, 0, 10.5), (21, 0, 15)], 1.2, "red")
    return m


def glass():
    """The great window, a tile of it: brass ribs, and nothing between them."""
    m = new(16, 6, 78)
    m.box(-8, -2, 0, 8, 3, 5, "umbra_black")
    m.box(-8, -2.5, 4, 8, 3, 5.5, "gold2")
    m.box(-8, -1.5, 5, -6.5, 1.5, 76, "gold2")
    m.box(-8, -2, 5, -7, -1.5, 76, "gold")
    for zz in (28, 52):
        m.box(-8, -0.5, zz, 8, 0.5, zz + 1, "gold2")
    m.box(-8, -2, 74, 8, 2, 78, "umbra_black")
    m.box(-8, -2.5, 75, 8, -2, 76, "lamp_amber")
    return m


# ================================================== the hall's own bones
# dark wood, brass and velvet, where every other station has plating. Each has
# the place and the size of the piece of exchange.gd's kit it stands in for.

VELVET = ("st_wine", "red_dark")


def panel(m, y, z0, z1, kind):
    """One bay of panelling with its face at y: a brass bead round velvet (0),
    the same with buttons (1), a lamp on it (2), or a star let into lacquer (3)."""
    a, b = VELVET
    m.box(-8, y, z0, 8, y + 5, z1, "bark2")
    for x0, x1 in ((-8, -6.5), (6.5, 8)):                     # the stiles, half of one at each side
        m.box(x0, y - 0.5, z0, x1, y, z1, "wood_warm2")
    m.box(-8, y - 0.5, z1 - 1, 8, y, z1, "wood_warm2")
    m.box(-5.5, y - 0.5, z0 + 1, 5.5, y, z1 - 2, "gold2")
    m.box(-5, y - 0.5, z0 + 1.5, 5, y, z1 - 2.5, a if kind < 3 else "corv_navy2")
    mid = (z0 + z1) / 2
    if kind == 1:
        for i in range(-1, 2):
            for j in range(-1, 2):
                if (i + j) % 2 == 0:
                    m.box(i * 3 - 0.5, y - 1, mid + j * 3.5 - 0.5, i * 3 + 0.5, y - 0.5, mid + j * 3.5, "gold2")
        for i in (-3, 3):
            m.box(i - 0.25, y - 0.5, z0 + 2, i + 0.25, y, z1 - 3, b)
    elif kind == 2:                                           # a shell of brass with the light behind it
        m.box(-0.5, y - 1.5, mid - 4, 0.5, y - 0.5, mid + 1, "gold2")
        m.box(-1.5, y - 2, mid, 1.5, y - 0.5, mid + 1, "gold")
        m.box(-2, y - 2, mid + 1, 2, y - 0.5, mid + 3.5, "lamp_amber")
        m.box(-2.5, y - 2, mid + 3.5, 2.5, y - 0.5, mid + 4, "gold2")
    elif kind == 3:
        x, yy, z = grid(m)
        face = (yy > y - 0.5) & (yy < y)
        s = np.sqrt(np.abs(x)) + np.sqrt(np.abs(z - mid) * 0.7)
        m.fill(face & (s < 1.9), "gold")
        m.fill(face & (np.abs(np.hypot(x, z - mid) - 3.8) < 0.3), "gold2")


def skirt(m, y):
    m.box(-8, y - 1, 0, 8, y + 5, 2.5, "umbra_black")
    m.box(-8, y - 1, 2.5, 8, y, 3, "gold2")


def drop(kind):
    """The face of a step in the hall: the panel, and the marble lip of the floor above."""
    m = new(16, 10, 26)
    skirt(m, -2.5)
    panel(m, -2.5, 3, 22, kind)
    m.box(-8, -3.5, 21.5, 8, 4, 23.5, "corv_navy2")
    m.box(-8, -4, 22, 8, -3.5, 23, "gold")
    m.box(-8, -3, 21, 8, -2.5, 21.5, "gold2")
    return m


def wall(kind):
    """The hall's outer wall, taller, a cornice with a lit line under it."""
    m = new(16, 10, 34)
    skirt(m, -2.5)
    panel(m, -2.5, 3, 27, kind)
    m.box(-8, -3, 27, 8, 3, 28, "lamp_amber")
    m.box(-8, -4, 28, 8, 3, 30, "bark2")
    m.box(-8, -4.5, 30, 8, 3, 31, "gold2")
    m.box(-8, -4, 31, 8, 3, 32, "umbra_black")
    return m


def kerb(side=False):
    """Where the floor ends and nothing is beyond it: low, so that you see in."""
    m = new(6, 16, 6) if side else new(16, 6, 6)
    a = (lambda u0, w0, z0, u1, w1, z1, c: m.box(w0, u0, z0, w1, u1, z1, c)) if side else (lambda u0, w0, z0, u1, w1, z1, c: m.box(u0, w0, z0, u1, w1, z1, c))
    a(-8, -2, 0, 8, 2, 3.5, "bark2")
    a(-8, -2.5, 3.5, 8, 2.5, 4.5, "umbra_black")
    a(-8, -0.5, 4.5, 8, 0.5, 5, "gold2")
    return m


def rail(side=False):
    """Brass balusters and a padded rail, as low as the old one."""
    m = new(6, 16, 10) if side else new(16, 6, 10)
    a = (lambda u0, w0, z0, u1, w1, z1, c: m.box(w0, u0, z0, w1, u1, z1, c)) if side else (lambda u0, w0, z0, u1, w1, z1, c: m.box(u0, w0, z0, u1, w1, z1, c))
    a(-8, -1, 0, 8, 1, 0.5, "gold2")
    for i in range(4):
        a(-6.5 + i * 4, -0.5, 0.5, -5.5 + i * 4, 0.5, 6, "gold")
        a(-7 + i * 4, -1, 2.5, -5 + i * 4, 1, 3.5, "gold2")
    a(-8, -1.5, 6, 8, 1.5, 7.5, "red_dark")
    a(-8, -1.5, 6, 8, 1.5, 6.5, "gold2")
    return m


def stairs():
    """Two tiles of a flight: carpet, a brass rod in every step. As steep as vx_int_stairs_wide."""
    m = new(32, 32, 26)
    n = 12
    for i in range(n):
        y0, z1 = -16 + i * 32 / n, (i + 1) * 2
        m.box(-16, y0, 0, 16, 16, z1 - 0.5, "bark2")
        m.box(-16, y0, max(0, z1 - 2), 16, y0 + 0.5, z1 - 0.5, "red_dark")
        m.box(-16, y0, z1 - 0.5, 16, y0 + 32 / n + 0.5, z1, "st_wine")
        m.box(-16, y0, z1 - 0.5, 16, y0 + 0.5, z1, "gold2")
    return m


def booth():
    """A round booth for four: a horseshoe of buttoned velvet, a marble table, a small lamp."""
    m = new(50, 36, 26)
    x, y, z = grid(m)
    d = np.hypot(x, (y - 1) / 0.72)
    open_ = (y < -3) & (np.abs(x) < -y * 1.3 + 4)             # you slide in from the front
    a = np.arctan2((y - 1) / 0.72, x)
    m.fill((d < 23) & (d > 11.5) & ~open_ & (z < 1.5), "gold2")
    m.fill((d < 23) & (d > 11.5) & ~open_ & (z >= 1.5) & (z < 7), "corv_navy")
    m.fill((d < 19) & (d > 11) & ~open_ & (z >= 7) & (z < 8.5), "red_dark")
    m.fill((d < 23) & (d > 18.5) & ~open_ & (z >= 7) & (z < 15 + 2 * (y > 6)), "st_wine")
    m.fill((d < 19.1) & (d > 18.4) & ~open_ & (z >= 8.5) & (z < 15) & (np.abs(np.mod(a * 6, 1) - 0.5) < 0.08), "red_dark")
    m.fill((d < 23.4) & (d > 18.2) & ~open_ & (z >= 15 + 2 * (y > 6)) & (z < 16 + 2 * (y > 6)), "gold2")
    t = np.hypot(x, (y - 0) / 0.72)
    m.fill((t < 4) & (z < 1.5), "gold2")
    m.fill((t < 1.2) & (z < 11), "gold")
    m.fill((t < 8.5) & (z >= 11) & (z < 12), "corv_navy2")
    m.fill((t < 9) & (t > 8.2) & (z >= 11) & (z < 12), "gold2")
    m.box(-0.5, 0.5, 12, 0.5, 1.5, 14.5, "gold2")
    ball(m, (0, 1, 16), 1.8, "lamp_amber")
    for px, py, c in ((-4, -2, "teal"), (4, -1.5, "copper"), (3, 3, "ivory2")):
        m.box(px - 0.5, py - 0.5, 12, px + 0.5, py + 0.5, 14, c)
    chips(m, -3.5, 2.5, 12, 4, "gold")
    return m


def planter():
    """A palm in a lacquered tub with a brass collar."""
    m = new(30, 30, 46)
    x, y, z = grid(m)
    d = np.hypot(x, y)
    lathe(m, [0, 2, 10, 13], [5.5, 6, 7.6, 7.8], "corv_navy")
    for zz in (2, 11.5):
        m.fill((d < 6.6 + zz * 0.13) & (z >= zz) & (z < zz + 1), "gold2")
    m.fill((d < 6.8) & (z >= 12) & (z < 13.5), "bark2")
    rnd = random.Random(3)
    for k, (px, py, top) in enumerate(((-1.5, 0.5, 33), (1.8, -0.8, 27), (0.2, 2, 23))):
        m.bar((px, py, 13), (px * 1.6, py * 1.6, top), 0.9, "wood_warm2")
        for i in range(9):
            q = i * TAU / 9 + k * 0.5
            r, pts = rnd.uniform(9, 11.5), []
            for j in range(7):
                u = j / 6
                pts.append((px * 1.6 + math.cos(q) * r * u, py * 1.6 + math.sin(q) * r * u, top + 5.5 * math.sin(u * 2.5) - 5 * u * u))
            for p, w in zip(pts, pts[1:]):
                m.bar(p, w, 0.8, "leaf3" if (i + k) % 3 else "leaf2")
    return m


def house():
    """The house's own Broadside table: two fleets of cards on navy, a brass line between them."""
    m = new(44, 26, 20)
    x, y, z = grid(m)
    d = np.hypot(np.maximum(np.abs(x) - 10, 0), y)
    for s in (-1, 1):
        m.block(s * 9 - 4, -5, 0, s * 9 + 4, 5, 2, "gold2", r=2)
        m.block(s * 9 - 2.5, -3.5, 2, s * 9 + 2.5, 3.5, 11, "bark2", r=1.5)
    m.fill((d < 11) & (z >= 10) & (z < 11), "gold2")
    m.fill((d < 11.5) & (z >= 11) & (z < 13), "red_dark")
    m.fill((d < 9.3) & (z >= 12) & (z < 13.5), "gold")
    m.fill((d < 8.8) & (z >= 13) & (z < 13.5), "corv_navy")
    m.box(-15, -0.2, 13, 15, 0.3, 14, "gold2")
    for i in range(5):                                        # her five lanes, and yours
        card(m, -13 + i * 5.4, 2, 13.5, i != 3, i % 2 == 0)
        card(m, -13 + i * 5.4, -6.5, 13.5, i not in (1, 4), i % 2 == 1)
    chips(m, 17, 2.5, 13.5, 7, "gold")
    chips(m, 17.5, -2.5, 13.5, 5, "teal")
    chips(m, -17.5, 1, 13.5, 6, "red")
    return m


def reel_home():
    """The reels for a captain's own room: narrower, on a brass foot."""
    m = new(20, 18, 46)
    foot(m, 5.5, 0)
    m.bar((0, 1, 3), (0, 1, 13), 1.4, "gold2")
    m.block(-7, -5, 12, 7, 6, 15, "umbra_black", r=1.5)
    m.box(-5, -6, 14, 5, -4.5, 15.5, "gold2")
    chips(m, -1.5, -5.4, 15.5, 2, "gold")
    m.block(-6.5, -2, 15, 6.5, 6, 33, "red_dark", r=1.5)
    m.box(-6, -2.5, 19, 6, 0, 29, "gold")
    m.box(-5.5, -3, 19.5, 5.5, 0, 28.5, "umbra_black")
    for i in range(3):
        x0 = -5 + i * 3.5
        m.box(x0, -3.5, 20, x0 + 3, -2, 28, "ivory")
        for r in range(3):
            hot, dim = ROCKS[(i * 2 + r) % 4] if r != 1 else ROCKS[1]
            m.box(x0 + 0.5, -4, 20.5 + r * 2.7, x0 + 2.5, -3, 22.5 + r * 2.7, hot)
            m.box(x0 + 0.5, -4, 20.5 + r * 2.7, x0 + 1, -3, 21.5 + r * 2.7, dim)
    m.box(-5.5, -4.1, 23.9, 5.5, -3.5, 24.3, "neon_red")
    m.block(-7, -3, 33, 7, 6, 35, "gold2", r=1.5)
    m.block(-5.5, -1.5, 35, 5.5, 5, 38.5, "red", r=2)
    m.box(-4, -2, 36, 4, -1, 37.5, "lamp_amber")
    ball(m, (0, 2, 39.5), 1.6, "neon_red")
    m.bar((6.5, 1, 20), (8.5, -0.5, 27), 0.6, "steel")
    ball(m, (8.5, -0.5, 28), 1.4, "red")
    return m


# ================================================================ the floors


def tile(kind):
    """A tile of 16 x 16 world voxels. Carpet: wine, a ring where four tiles
    meet and a star in the middle of every other one."""
    m = new(16, 16, 2)
    x, y, z = grid(m)
    rng = np.random.default_rng(31 + kind)
    n = rng.random(m.g.shape[:2])[:, :, None] * np.ones_like(z)
    top = (z >= 1) & (z < 1.5)
    if kind < 4:                                              # quiet, so that the tables are what shines
        m.fill(z < 1.5, "st_wine")
        m.fill(top & (n < 0.10), "red_dark")
        for sx in (-8, 8):
            for sy in (-8, 8):
                e = np.hypot(x - sx, y - sy)
                m.fill(top & (np.abs(e - 5.4) < 0.45), "red_dark")
                if kind % 2 == 0:
                    m.fill(top & (e < 0.8), "gold2")
        if kind % 2 == 0:
            m.fill(top & (np.sqrt(np.abs(x)) + np.sqrt(np.abs(y)) < 1.5), "ochre2")
    elif kind == 4:                                           # dark marble, thin brass in the joints
        m.fill(z < 1.5, "corv_navy2")
        m.fill(top & (n < 0.05), "corv_navy")
        m.fill(top & ((x > 7.5) | (y > 7.5)), "gold2")
    else:                                                     # the runner from the door
        m.fill(z < 1.5, "red_dark")
        m.fill(top & (n < 0.14), "st_wine")
        m.fill(top & (np.abs(np.abs(x) + np.abs(y) - 5) < 0.5), "ochre2")
    return m


# the sides and corners of a marble tile that lie against carpet (casino_plans.gd _edges): north is +y
SIDES = {1: (0, 1), 2: (1, 0), 4: (0, -1), 8: (-1, 0)}
CORNERS = {16: (1, 1), 32: (1, -1), 64: (-1, -1), 128: (-1, 1)}


def edged(mask):
    """A marble tile with its carpet edges dressed."""
    m = tile(4)
    x, y, z = grid(m)
    top = (z >= 1) & (z < 1.5)
    d = np.full(x.shape, 99.0)                                # how far in from the carpet
    for bit, (dx, dy) in SIDES.items():
        if mask & bit:
            d = np.minimum(d, 8 - (x * dx + y * dy))
    for bit, (dx, dy) in CORNERS.items():
        if mask & bit:
            d = np.minimum(d, np.maximum(8 - x * dx, 8 - y * dy))
    m.fill(top & (d < 3.5), "umbra_black")                    # a brass band and a dark one inside it
    m.fill(top & (d < 1.5), "gold2")
    m.fill(top & (d >= 3.5) & (d < 4), "gold2")
    return m


def edge_masks():
    out = []
    for s in range(16):
        free = [c for c, (dx, dy) in CORNERS.items() if not any(s & b for b, (sx, sy) in SIDES.items() if (sx and sx == dx) or (sy and sy == dy))]
        for k in range(1 << len(free)):
            mask = s + sum(c for i, c in enumerate(free) if k >> i & 1)
            if mask:
                out.append(mask)
    return out


def gala_string():
    """Gala night: two brass posts, a sagging wire of warm bulbs and pennants
    between them, high enough to walk under."""
    m = new(72, 8, 52)
    x, y, z = grid(m)
    for s in (-1, 1):
        d = np.hypot(x - s * 32, y)
        m.fill((d < 3.6) & (z < 2), "gold2")
        m.fill((d < 1.1) & (z < 46), "gold")
        m.fill((d < 2) & (np.abs(z - 24) < 0.8), "gold2")
        ball(m, (s * 32, 0, 48), 2.6, "lamp_amber")
    for top, sag in ((45.0, 7.0), (41.0, 12.0)):
        at = [(q, 0, top - sag * (1 - (q / 32.0) ** 2)) for q in range(-32, 33, 4)]
        tube(m, at, 0.5, "gold2", 0.5)
    for i in range(9):                                    # the bulbs, on the upper wire
        q = -28 + i * 7.0
        h = 45.0 - 7.0 * (1 - (q / 32.0) ** 2)
        ball(m, (q, 0, h - 1.8), 1.7, ("lamp_amber", "ivory", "red")[i % 3])
    for i in range(8):                                    # the pennants, on the lower one
        q = -24.5 + i * 7.0
        h = 41.0 - 12.0 * (1 - (q / 32.0) ** 2)
        dz = h - z
        cloth = (np.abs(y) < 0.6) & (dz > 0) & (dz < 7) & (np.abs(x - q) < 2.6 * (1 - dz / 8.0))
        m.fill(cloth, "red" if i % 2 == 0 else "corv_navy2")
        m.fill(cloth & (dz < 1.2), "gold")
    return m


def gala_banner():
    """Gala night: a wine red banner on a brass stand, the house's star on it."""
    m = new(22, 12, 60)
    x, y, z = grid(m)
    foot(m, 5, 0)
    m.fill((np.hypot(x, y) < 0.9) & (z < 56), "gold2")
    m.fill((np.abs(x) < 10) & (np.abs(y) < 0.9) & (np.abs(z - 54) < 0.9), "gold")
    for s in (-1, 1):
        ball(m, (s * 10, 0, 54), 1.5, "gold")
        ball(m, (s * 8, -1.4, 17), 1.4, "gold")           # tassels
    cloth = (np.abs(x) < 8.5) & (y > -2) & (y < -0.6) & (z < 53) & (z > 18 + np.maximum(0, 6 - np.abs(x)))
    m.fill(cloth, "red")
    m.fill(cloth & (np.abs(x) > 7), "gold")
    a, r = np.arctan2(z - 38, x), np.hypot(x, z - 38)
    m.fill(cloth & (r < 2.4 + 4.2 * np.abs(np.cos(a * 4)) ** 6), "lamp_amber")
    m.fill(cloth & (r < 2.4), "ivory")
    ball(m, (0, 0, 57.5), 2.2, "lamp_amber")
    return m


MODELS = {"vx_cas_gala_string": (gala_string, 0), "vx_cas_gala_banner": (gala_banner, 0), "vx_cas_orbit": (orbit, 3), "vx_cas_bets": (bets, 0), "vx_cas_redline": (redline, 0), "vx_cas_redline_mine": (lambda: redline(True), 0), "vx_cas_dice": (dice, 0), "vx_cas_dice_mine": (lambda: dice(True), 0), "vx_cas_cloth": (cloth, 0), "vx_cas_cage": (cage, 2),
          "vx_cas_stool": (stool, 0), "vx_cas_lamp": (lamp, 0), "vx_cas_column": (column, 0), "vx_cas_rope": (rope, 0), "vx_cas_glass": (glass, 0),
          "vx_cas_marble": (lambda: tile(4), 0), "vx_cas_runner": (lambda: tile(5), 0)}
MODELS.update({"vx_cas_kerb": (kerb, 0), "vx_cas_kerb_side": (lambda: kerb(True), 0), "vx_cas_rail": (rail, 0), "vx_cas_rail_side": (lambda: rail(True), 0),
               "vx_cas_stairs": (stairs, 0), "vx_cas_booth": (booth, 0), "vx_cas_planter": (planter, 0), "vx_cas_house": (house, 0), "vx_cas_reel_home": (reel_home, 0)})
for _i in range(4):
    MODELS["vx_cas_drop_%d" % _i] = (lambda v=_i: drop(v), 0)
    MODELS["vx_cas_wall_%d" % _i] = (lambda v=_i: wall(v), 0)
for _i in range(3):
    MODELS["vx_cas_reel_%d" % _i] = (lambda v=_i: reel(v), 0)
    MODELS["vx_cas_reel_%d_mine" % _i] = (lambda v=_i: reel_mine(v), 0)
for _i in edge_masks():
    MODELS["vx_cas_edge_%d" % _i] = (lambda v=_i: edged(v), 0)
for _i in range(4):
    MODELS["vx_cas_carpet_%d" % _i] = (lambda v=_i: tile(v), 0)


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    for n, (fn, cut) in MODELS.items():
        if want and not any(n.startswith(w) or n[7:].startswith(w) for w in want):
            continue
        m = fn()
        if cut:
            while m.sx % (cut * 2):                       # an even strip each
                m.g = np.pad(m.g, ((0, 1), (0, 0), (0, 0)))
                m.sx += 1
            strips(m, n, cut)
        else:
            m.export(n, blend=False, preview=False)
            print("%-24s %dx%dx%d" % (n, m.sx, m.sy, m.sz))


if __name__ == "__main__":
    main()
