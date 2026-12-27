"""Galaxy at Large: the WONDERS of the great stations (see wonders.py, which
exports these with the rest). Freestanding pieces on a base you can walk
round, of clean materials and working parts.

| Model | What |
|---|---|
| vx_wo_shuttle_stand, _hull | Kepler Reach: the first colony shuttle, its bay full of seedlings |
| vx_wo_spire_kiln, _glass, _arm | Ember Verge: a flame of blown glass and the arm that makes it |
| vx_wo_berg_drum, _ice | Glacier Drift: a pillar of old ice with something in it |
| vx_wo_veil_basin, _0 to _7 | Aurora Expanse: a curtain of northern light |
| vx_wo_pendulum_sand, _back, _front, _0 to _12 | Eidolon Rift: a pendulum that swings slightly wrong |
| vx_wo_flaps_frame, _0 to _11, _ship | Central Free Port: a departure board that makes waves |
| vx_wo_vault_door, _ring_0 to _9, _wheel_0 to _9 | Highbank: the first vault's door, its works turning |
| vx_wo_anchor_foot, _iron, _lamp | Clan Hold: the anchor of the first ship |
| vx_wo_turbine_case, _fan_0 to _5 | Anvil: an engine, retired and polished |
| vx_wo_cascade_pool, _crane, _ladle, _fall_0 to _3 | Cinder: a smelter's ladle that waters a garden |
| vx_wo_longship_case, _crank, _wave_0 to _2, _0 to _8 | Ironwake: a clockwork ship on iron waves |
| vx_wo_printer_table, _head, _ship_0 to _8 | Foundry: a ship printed over and over |
| vx_wo_comb_wall, _lit | Vharr Hive: a comb whose cells light in turn |
| vx_wo_loom_frame, _cloth_0 to _5, _shuttle | Keth: a grown loom, weaving |
| vx_wo_geode_foot, _left, _right, _heart | Silith: a split stone with a crystal hung in it |
| vx_wo_honey_bowls, _fall_0 to _3 | Broodfall: resin running down three shells |
| vx_wo_nautilus_shell, _lit_0 to _10 | Vharr Gate: a sawn shell, a light going round it |
| vx_wo_lantern_foot, _cart, _lamp, _fire_0 to _3 | Haven: a miner's lamp taller than a door |
| vx_wo_reeds_pool, _0 to _2 (_lit) | Crossroads: an Oruun pool of light reeds |
| vx_wo_lens_foot, _glass | The Narrows: a signal lens on clockwork |
| vx_wo_toys_line, _press, _toy_0 to _3 | Abandoned Works: a toy line that never stopped |
| vx_wo_relic_plate, _stone, _chip | Pale Reach: a stone that floats |
| vx_wo_scope_floor, _mount, _tube | Farwatch: a telescope on a floor of stars |
"""
import math
import random

import numpy as np

import finer as F
import voxlib as V
from wonder_kit import GREENS, TAU, Fine, bloom, bricks, grid, joints, limb, noise, slab, studs, trail, tuft


# --------------------------------------------- Kepler Reach: the first shuttle


def shuttle_stand():
    """A launch pad gone to garden: a round of deck plate, the flame trench
    lit under it, and two swept arms that hold the ship up."""
    m = Fine(132, 96, 46)
    X, Y, Z = grid(m)
    rnd = random.Random(3)
    n = noise(m, 5, 4)
    r = np.hypot(X / 62.0, Y / 44.0)
    a = np.arctan2(Y / 44.0, X / 62.0) / TAU
    m.fill((r < 1) & (Z < 4.5), "steel2")
    m.fill((r < 1) & (Z < 1), "umbra_black")
    m.fill((r < 1) & (r > 0.985) & (Z >= 1) & (Z < 4) & ((a * 60) % 1 < 0.08), "umbra_black")      # the rim is made of plates
    m.fill((r < 1) & (r > 0.95) & (Z >= 4) & (Z < 5.5), "opt_iron2")
    m.fill((r < 0.988) & (r > 0.962) & (Z >= 5) & (Z < 5.5), "ad_rust")
    m.fill((r < 0.988) & (r > 0.962) & (Z >= 5) & (Z < 5.5) & ((a * 60) % 2 < 0.9), "ad_orange")
    deck = (r < 0.95) & (Z >= 4) & (Z < 4.5)
    m.fill(deck & ((X % 16 < 0.5) | (Y % 16 < 0.5)), "opt_iron2")
    m.fill(deck & (np.abs(X % 16 - 8.2) > 6.6) & (np.abs(X % 16 - 8.2) < 7.2) & (np.abs(Y % 16 - 8.2) > 6.6) & (np.abs(Y % 16 - 8.2) < 7.2), "bare_metal")      # a bolt in each corner
    m.fill(deck & (np.abs(Y) < 13) & (np.hypot(X / 44, Y / 13) < 1) & (n > 0.44), "soot")          # scorched by the trench
    for s in (-1, 1):                                                                            # the way in, front and back
        m.fill(deck & (np.abs(np.abs(X) - 12.5) < 0.5) & (np.abs(Y) > 14), "ad_yellow")
    bed = (r < 0.9) & (r > 0.7) & (np.abs(X) > 14)
    m.fill(bed & (Z >= 4) & (Z < 5.5), "ad_bark")
    m.fill(bed & (Z >= 5) & (Z < 5.5) & (n > 0.56), "ad_brown")
    edge = (((r < 0.915) & (r > 0.89)) | ((r < 0.71) & (r > 0.685))) & (np.abs(X) > 13)
    m.fill(edge & (Z >= 4) & (Z < 6.5), "steel")
    m.fill((np.abs(X) < 40) & (np.abs(Y) < 7) & (Z >= 1) & (Z < 5), 0)
    m.fill((np.abs(X) < 40) & (np.abs(Y) < 7) & (Z >= 0.5) & (Z < 1.5), "umbra_black")
    m.fill((np.abs(X) < 39) & (np.abs(Y) < 3) & (Z >= 1) & (Z < 1.5), "window_dim")
    m.fill((np.abs(X) < 40) & (np.abs(Y) < 7) & (Z >= 3) & (Z < 4.5) & (X % 4 < 0.9), "opt_iron")      # a grating over the light
    m.fill((np.abs(X) < 40) & ((np.abs(Y - 2.4) < 0.4) | (np.abs(Y + 2.4) < 0.4)) & (Z >= 3) & (Z < 4.5), "opt_iron")
    m.fill((np.abs(X) < 41) & (np.abs(Y) < 8) & ((np.abs(X) > 40) | (np.abs(Y) > 7)) & (Z >= 4) & (Z < 5.5), "corv_gold2")
    for k in range(120):
        t = k * TAU / 120
        q = rnd.uniform(0.73, 0.87)
        x, y = 62 * q * math.cos(t), 44 * q * math.sin(t)
        if abs(x) < 16:
            continue
        tuft(m, rnd, x, y, 5, rnd.uniform(3, 8), rnd.uniform(2.5, 4.5))
        if k % 5 == 0:
            bloom(m, x, y - 1.5, 5, rnd.uniform(8, 12), rnd.choice(("ad_coral", "ad_cream", "ad_yellow")))
    for s in (-1, 1):
        slab(m, s * 34 - 8, -9, 4, s * 34 + 8, 9, 7, "opt_iron2", 2)
        slab(m, s * 34 - 7, -8, 7, s * 34 + 7, 8, 8, "opt_iron", 2)
        for x in (-6, 6):
            for y in (-7, 7):
                m.dot(s * 34 + x, y, 8, "bare_metal", 0.8)
        for y in (-5, 5):
            limb(m, (s * 34, y, 7), (s * 24, y, 24), 3.0, 2.2, "steel")
            limb(m, (s * 24, y, 24), (s * 21, y, 42), 2.2, 1.7, "steel")
            limb(m, (s * 35.5, y, 9), (s * 27, y, 24), 0.8, 0.8, "bare_metal")                    # its ram
            limb(m, (s * 35.5, y, 9), (s * 31.5, y, 16), 1.3, 1.3, "ad_rust")
            m.cylinder((s * 24, y, 24), 2.8, 5, "y", "opt_iron2")
            m.ellipsoid((s * 24, y - 2.6, 24), (1.2, 0.6, 1.2), "corv_gold2")
            slab(m, s * 21 - 3, y - 2.6, 41, s * 21 + 3, y + 2.6, 43, "ad_coal", 1)
        limb(m, (s * 27.5, -5, 18), (s * 27.5, 5, 18), 1.0, 1.0, "ad_rust")
        limb(m, (s * 27.5, -5, 13), (s * 25, 5, 21), 0.5, 0.5, "steel2")
        limb(m, (s * 27.5, 5, 13), (s * 25, -5, 21), 0.5, 0.5, "steel2")
        m.sag((s * 40, -8, 6), (s * 23, -7, 40), 6, 0.6, "ad_rust")                               # power and air, still plugged in
        m.sag((s * 40, -6, 6), (s * 22, -7, 41), 9, 0.6, "umbra_black")
    m.most = 40                                                  # the arms stand on a tenth of it
    return m


def shuttle_hull():
    """The ship: white tiles over a black belly, stubby wings, one tail, and
    its bay doors open on beds of seedlings under lamps. Points east."""
    m = Fine(122, 84, 46)
    X, Y, Z = grid(m)
    rnd = random.Random(8)
    n = noise(m, 7, 5)
    nose = np.clip((X - 26) / 30.0, 0, 1)
    w, h = 13 * (1 - nose ** 2.2 * 0.86), 11 * (1 - nose ** 2 * 0.8)
    cz = 14 - nose * 3
    # wings: tiles above, black below, elevons with a gap round each
    span = np.where(X < -22, 36.0, np.where(X < 8, 36 - (X + 22) * 0.75, np.where(X < 30, 13.5 - (X - 8) * 0.1, 0)))
    thick = 8.5 - 1.5 * np.abs(Y) / 36.0
    wing = (X > -48) & (np.abs(Y) < span) & (Z >= 5) & (Z < thick)
    top = wing & (Z >= thick - 1)
    m.fill(wing, "ad_silver")
    m.fill(wing & (Z < 6.5), "umbra_black")
    m.fill(top & (n > 0.62), "ter_conc")
    m.fill(top & ((Y % 6 < 0.5) | ((X + 3 * (np.floor(Y / 6) % 2)) % 8 < 0.5)), "ter_conc2")
    m.fill(wing & (Z >= 6.5) & (np.abs(Y) > span - 1.8), "ad_coal")
    m.fill(top & (X < -40) & (np.abs(Y) > 15), "ter_conc")
    m.fill(wing & (np.abs(X + 40) < 0.5) & (np.abs(Y) > 15), "umbra_black")
    m.fill(wing & (X < -40) & ((np.abs(np.abs(Y) - 15) < 0.5) | (np.abs(np.abs(Y) - 25) < 0.5)), "umbra_black")
    m.fill(top & (X < -45) & (np.abs(Y) > 15.5), "ad_rust")
    m.fill(top & (np.abs(X + 30 + (np.abs(Y) - 26) * 0.4) < 1.4) & (np.abs(Y) > 18) & (np.abs(Y) < 31), "ad_orange")       # a stripe across each
    # body
    e = (Y / np.maximum(w, .1)) ** 2 + ((Z - cz) / np.maximum(h, .1)) ** 2
    body = (X > -52) & (X < 56) & (e < 1)
    turn = np.arctan2(Z - cz, np.abs(Y))                         # up the side
    row = np.floor(turn * 7)
    m.fill(body, "ad_silver")
    m.fill(body & (n > 0.62), "ter_conc")
    m.fill(body & (((turn * 7) % 1 < 0.13) | ((X + 3 * (row % 2)) % 7 < 0.5)), "ter_conc2")                               # its tiles
    m.fill(body & (Z < cz - 3), "umbra_black")
    m.fill(body & (Z < cz - 3) & (n > 0.5), "ad_coal")
    m.fill(body & (np.abs(Z - cz + 1.2) < 0.8) & (X < 30), "ad_orange")
    m.fill(body & (np.abs(Z - cz - 0.6) < 0.4) & (X < 26), "ad_rust")
    m.fill(body & (nose > 0.82), "ad_coal")
    m.fill(body & (np.abs(X - 27) < 0.4), "ad_grey")
    m.fill(body & (np.abs(X + 30) < 0.4), "ad_grey")
    # the cockpit: panes in black frames
    pane = body & (X > 32) & (X < 41) & (Z > cz + 2.2)
    m.fill(pane, "umbra_black")
    m.fill(pane & (X > 33) & (X < 40.2) & (np.abs(X - 36.8) > 0.4) & (np.abs(np.abs(Y) - 3.4) > 0.4) & (np.abs(Y) > 0.4), "glass")
    m.fill(pane & (X > 37.4) & (X < 39.4) & (np.abs(np.abs(Y) - 3.4) > 0.4) & (np.abs(Y) > 0.4) & (Y + X * 0.5 > 15), "ad_teal")
    for x in (44, 46.5):                                         # thrusters in the nose
        for s in (-1, 1):
            m.fill(body & (np.hypot(X - x, Y - s * 3) < 0.9) & (Z > cz), "umbra_black")
    for s in (-1, 1):                                            # a hatch, and round windows down each side
        m.fill(body & (np.abs(np.hypot((X - 29.5) * 1.2, Z - 15.5) - 3) < 0.4) & (Y * s > 0), "ad_grey")
        for x in range(-46, -31, 5):
            q = np.hypot(X - x, Z - 18.5)
            m.fill(body & (q < 1.6) & (Y * s > 0), "ad_grey")
            m.fill(body & (q < 1.0) & (Y * s > 0), "window_dim")
    # the bay
    bay = (X > -28) & (X < 24) & (np.abs(Y) < 9)
    m.fill(bay & (Z >= 15), 0)
    m.fill(bay & (Z >= 13) & (Z < 15), "ad_bark")
    m.fill(bay & (Z >= 14.5) & (Z < 15) & (n > 0.55), "ad_brown")
    m.fill(bay & (Z >= 14) & (Z < 16) & ((np.abs(X + 11) < 0.6) | (np.abs(X - 7) < 0.6)), "wood_warm2")                    # three beds
    m.fill((X > -29) & (X < 25) & (np.abs(np.abs(Y) - 9.5) < 1) & (Z >= 12) & (Z < 18.5), "ad_coal")
    m.fill((X > -29) & (X < 25) & (np.abs(np.abs(Y) - 9.5) < 1) & (Z >= 18) & (Z < 18.5), "steel")
    for s in (-1, 1):                                            # doors folded right back, ribbed inside
        for k in range(17):
            y = s * (11 + k * 0.45)
            z = 19 + 5 * math.sin(k / 16.0 * 1.7)
            m.box(-28, y - 0.4, z, 24, y + 0.4, z + 1, "ad_silver" if k > 1 else "ad_rust")
            for x in range(-27, 24, 6):
                m.box(x, y - 0.4, z + 0.9, x + 1, y + 0.4, z + 1.7, "steel")
        for x in (-22, -2, 18):                                  # hinges
            m.cylinder((x, s * 10.6, 18.6), 1, 3, "x", "corv_gold2")
    for x in range(-26, 24, 2):
        for y in (-6.5, -3.2, 0, 3.2, 6.5):
            if abs(x + 11) < 1 or abs(x - 7) < 1:
                continue
            tuft(m, rnd, x + rnd.uniform(-.5, .5), y, 14.5, rnd.uniform(3, 7) * (1.2 if x < -11 else 0.9), 2.4)
            if rnd.random() < 0.15:
                bloom(m, x, y, 14.5, rnd.uniform(19, 22), ("ad_coral", "ad_yellow", "ad_cream")[(x > -11) + (x > 7)])
    for x in (-20, -2, 16):                                      # grow lamps on hoops
        limb(m, (x, -9, 18), (x, -6, 26), 0.5, 0.5, "corv_gold2")
        limb(m, (x, -6, 26), (x, 6, 26), 0.5, 0.5, "corv_gold2")
        limb(m, (x, 9, 18), (x, 6, 26), 0.5, 0.5, "corv_gold2")
        m.box(x - 3, -1.3, 25, x + 3, 1.3, 26.5, "ad_coal")
        m.box(x - 2.5, -1.6, 24.6, x + 2.5, 0.9, 25.4, "neon_amber")
    for x in (-24, -14, -5, 9, 19):
        trail(m, rnd, x, -11.5, 18, rnd.uniform(8, 13))
    # tail and engines
    fin = (np.abs(Y) < 1.5 - (Z - 20) * 0.02) & (X > -54 - (Z - 22) * 0.2) & (X < -34 - (Z - 22) * 0.75) & (Z >= 20) & (Z < 44)
    m.fill(fin, "ad_silver")
    m.fill(fin & ((Z % 6 < 0.5) | ((X + 3 * (np.floor(Z / 6) % 2)) % 7 < 0.5)), "ter_conc2")
    m.fill(fin & (Z > 35) & (Z < 39), "ad_orange")
    m.fill(fin & (Z > 40) & (Z < 41), "ad_rust")
    m.fill(fin & (np.abs(X + 49 + (Z - 22) * 0.25) < 0.5), "umbra_black")                         # the rudder's gap
    m.fill(fin & (X > -36 - (Z - 22) * 0.75), "ad_coal")
    for y in (-8, 8):                                            # pods either side of it
        m.ellipsoid((-43, y, 21), (10, 4, 4), "ad_silver")
        m.fill((np.abs(X + 43) < 0.4) & (np.hypot(Y - y, Z - 21) < 4.2) & (Z > 20), "ad_grey")
    for y, z in ((-6, 11), (6, 11), (0, 19)):
        q = np.hypot(Y - y, Z - z)
        R = 5.5 - (X + 59) * 0.15
        m.fill((X > -59) & (X <= -50) & (q < R), "opt_iron")
        m.fill((X > -59) & (X <= -50) & (q < R + 0.4) & (X % 2.5 < 0.7), "copper")
        m.fill((X > -59) & (X < -55) & (q < R - 1), 0)
        m.fill((X > -56) & (X < -55) & (q < R - 1), "umbra_black")
        m.fill((X > -56) & (X < -54.5) & (q < 2), "heat_blue")
    return m


# ----------------------------------------------- Ember Verge: the glass flame


def spire_kiln():
    """A round furnace let into the deck, brick inside a brass ring, a rail
    round it for the arm, offcuts of glass in a gutter."""
    m = Fine(124, 104, 22)
    X, Y, Z = grid(m)
    rnd = random.Random(12)
    r = np.hypot(X, Y / 0.84)
    a = np.arctan2(Y, X)
    m.fill((r < 59) & (Z < 4), "ad_coal")
    m.fill((r < 59) & (r > 56) & (Z < 5), "corv_gold2")
    m.fill((np.abs(r - 50) < 1.6) & (Z >= 3) & (Z < 6), "steel")
    m.fill((np.abs(r - 50) < 4) & (Z >= 3) & (Z < 4) & (np.floor(a * 26) % 3 == 0), "opt_iron2")
    bricks(m, (r < 34) & (Z < 12), a * 34, Z - 4, 2, 5, ("ad_rust", "ad_maroon", "umbra_black"))
    m.fill((r < 36) & (Z >= 10) & (Z < 14), "corv_gold2")
    m.fill((r < 31) & (Z >= 12), 0)
    m.fill((r < 31) & (Z >= 11) & (Z < 13), "fire_dark")
    m.fill((r < 28) & (Z >= 11) & (Z < 13), "fire_red")
    m.fill((r < 31) & (Z >= 12) & (Z < 13) & (noise(m, 3, 9) > 0.58), "fire_deep")
    for k in range(150):
        t = rnd.uniform(0, TAU)
        q = rnd.uniform(39, 44)
        x, y = q * math.cos(t), q * 0.84 * math.sin(t)
        m.box(x, y, 4, x + rnd.uniform(0.5, 2), y + rnd.uniform(0.5, 2), 4.5 + rnd.uniform(0, 1.5), rnd.choice(("ad_rust", "ad_red", "ad_maroon", "ad_teal", "ad_blue")))
    for k in range(8):                                           # doors to the fire, on the side you see
        t = -math.pi + (k + 0.5) * math.pi / 8
        x, y = 34 * math.cos(t), 34 * 0.84 * math.sin(t)
        m.box(x - 3, y - 1.6, 4, x + 3, y + 2, 9.6, "opt_iron2")
        m.box(x - 2, y - 2, 5, x + 2, y + 1.6, 8.6, "fire_orange")
        for q in (-1.2, 0, 1.2):
            m.box(x + q - 0.2, y - 2.2, 5, x + q + 0.2, y - 1.5, 8.6, "umbra_black")
    studs(m, 57.5, 48.3, 5, 48, "corv_gold")
    studs(m, 35, 29.4, 14, 40, "bare_metal")
    joints(m, (r < 59) & (r > 58) & (Z < 4), 59, 49.6, 36)
    m.fill((np.abs(r - 32) < 0.5) & (Z >= 13.5) & (Z < 14), "umbra_black")
    return m


def spire_glass():
    """Horns of blown glass, each with a twist, crowded up into a flame."""
    m = Fine(74, 66, 92)
    rnd = random.Random(21)
    ink = (("ad_maroon", "ad_red", "ad_orange"), ("ad_maroon", "ad_rust", "ad_coral"), ("ad_plum", "ad_maroon", "ad_red"), ("ad_navy", "ad_teal", "ad_cyan"))
    limb(m, (0, 0, 0), (0, 0, 70), 5, 2, "ad_maroon")
    N = 74
    for k in range(N):
        u = k / N
        z0 = 2 + 70 * u
        a = k * 2.39996
        reach = (30 - 20 * u) * rnd.uniform(0.8, 1.05)
        up = 13 + 7 * u
        c = ink[3] if k % 9 == 4 else ink[k % 3]
        p = (0.0, 0.0, z0)
        for q in range(1, 9):
            t = q / 8.0
            b = a + 1.5 * t * t
            e = (math.cos(b) * reach * t, math.sin(b) * reach * 0.88 * t, z0 + up * t ** 2.2 - 3 * math.sin(t * 3.1))
            limb(m, p, e, 3.0 * (1 - t) + 1.0, 3.0 * (1 - t) + 0.75, c[0 if t < 0.4 else (1 if t < 0.8 else 2)])
            if q > 1:                                            # the light runs along the top of it
                limb(m, (p[0], p[1] - 0.6, p[2] + 2.2 * (1 - t) + 0.5), (e[0], e[1] - 0.6, e[2] + 2.0 * (1 - t) + 0.3), 0.7, 0.4, c[2])
            p = e
    for k in range(5):
        a = k * TAU / 5
        limb(m, (0, 0, 66), (math.cos(a) * 5, math.sin(a) * 5, 80), 2.6, 1.6, "ad_red")
        limb(m, (math.cos(a) * 5, math.sin(a) * 5, 80), (math.cos(a + 1) * 2, math.sin(a + 1) * 2, 90), 1.6, 0.8, "ad_orange")
    return m


def spire_arm():
    """The arm, out on its rail to +x, leaning in with a gather of hot glass
    on its pipe."""
    m = Fine(118, 22, 58)
    slab(m, 41, -8, 0, 57, 8, 7, "opt_iron2", 2)
    m.box(42, -8, 5, 56, 8, 6, "ad_orange")
    m.cylinder((49, 0, 11), 5.5, 9, "z", "steel2")
    limb(m, (49, 0, 13), (53, 0, 36), 3.8, 3.0, "ad_orange")
    m.ellipsoid((53, 0, 36), (4.4, 4.6, 4.4), "opt_iron")
    limb(m, (53, 0, 36), (36, 0, 48), 3.0, 2.2, "ad_orange")
    m.ellipsoid((36, 0, 48), (3.4, 3.6, 3.4), "opt_iron")
    limb(m, (36, 0, 48), (24, 0, 42), 1.0, 1.0, "steel")
    m.ellipsoid((22, 0, 41), (4, 4, 3.6), "fire_orange")
    m.ellipsoid((21, 0, 41), (2.6, 2.8, 2.6), "fire_yellow")
    m.ellipsoid((49, -7, 9), (1.6, 1.2, 1.6), "neon_amber")
    for x in (-5, 5):
        for y in (-6, 6):
            m.dot(49 + x, y, 7, "bare_metal", 0.8)
    for z in (17, 24, 31):                                       # clamps on the arm, a gas hose through them
        x = 49 + (z - 13) * 4 / 23.0
        m.cylinder((x, 0, z), 4.0, 1, "z", "opt_iron2")
    m.sag((50, -5, 12), (52, -5, 36), 0, 0.7, "umbra_black")
    m.sag((52, -4.6, 37), (37, -3.6, 48), 3, 0.7, "umbra_black")
    m.cylinder((53, 0, 36), 2.2, 10, "y", "corv_gold2")
    m.cylinder((36, 0, 48), 1.8, 8, "y", "corv_gold2")
    return m


# ----------------------------------------- Glacier Drift: what the ice kept


def berg_drum():
    """The cold drum it stands in: ribbed steel, a pipe going round, frost
    on the lip, lamps set in the foot."""
    m = Fine(104, 84, 22)
    X, Y, Z = grid(m)
    n = noise(m, 4, 3)
    r = np.hypot(X, Y / 0.8)
    a = np.arctan2(Y, X)
    m.fill((r < 49) & (Z < 4), "ad_navy")
    m.fill((r < 49) & (r > 46) & (Z < 5), "steel")
    m.fill((r < 40) & (Z < 15), "steel2")
    m.fill((r < 40.8) & (Z < 15) & (Z >= 4) & (np.floor(a * 22) % 3 == 0), "steel")
    for z in (7, 12):
        m.fill((np.hypot(r - 42, Z - z) < 1.8), "copper")
    m.fill((r < 41) & (Z >= 14) & (Z < 17), "steel")
    m.fill((r < 37) & (Z >= 15), 0)
    m.fill((r < 37) & (Z >= 13) & (Z < 15), "ad_sky")
    m.fill((r < 42) & (r > 36) & (Z >= 16) & (Z < 18) & (n > 0.45), "rock_ice")
    m.fill((r < 47) & (r > 41) & (Z >= 4) & (Z < 5) & (n > 0.58), "ad_ice")
    for k in range(9):
        t = -math.pi + (k + 0.5) * math.pi / 9
        x, y = 40.5 * math.cos(t), 32.4 * math.sin(t)
        m.box(x - 1.5, y - 1.5, 8, x + 1.5, y + 1, 11, "neon_cyan")
    studs(m, 47.5, 38, 5, 40)
    joints(m, (r < 49) & (r > 48) & (Z < 4), 49, 39.2, 32)
    for k in range(18):                                          # brackets that hold the pipe
        t = k * TAU / 18 + 0.1
        m.box(42.5 * math.cos(t) - 0.8, 34 * math.sin(t) - 0.8, 4, 42.5 * math.cos(t) + 0.8, 34 * math.sin(t) + 0.8, 14.5, "opt_iron2")
    rnd = random.Random(5)
    for k in range(46):                                          # icicles off the lip
        t = rnd.uniform(0, TAU)
        x, y = 41.6 * math.cos(t), 33.3 * math.sin(t)
        limb(m, (x, y, 17), (x, y, 17 - rnd.uniform(1.5, 6)), 0.8, 0.3, rnd.choice(("ad_ice", "rock_ice")))
    return m


def berg_ice():
    """A pillar of ice, cut in long faces, clear in front, where a long
    swimmer with a crest hangs as it stopped."""
    m = Fine(70, 58, 104)
    X, Y, Z = grid(m)
    n = noise(m, 9, 5)
    f = noise(m, 2.4, 6)
    a = np.arctan2(Y / 0.82, X + 2 * np.sin(Z / 17.0))
    r = np.hypot(X + 2 * np.sin(Z / 17.0), Y / 0.82)
    face = 9
    b = (a / TAU * face) % 1 - 0.5
    rim = 31 * np.cos(math.pi / face) / np.cos(b * TAU / face) * (1 - 0.26 * (Z / 100.0) ** 2) + (n - 0.5) * 5
    top = 86 + 12 * np.sin(np.floor(a / TAU * face + 0.5) * 2.3) - r * 0.35
    ice = (r < rim) & (Z < top)
    m.fill(ice, "ad_sky")
    k = np.floor(a / TAU * face + 0.5) % 3
    m.fill(ice & (k == 1), "rock_ice")
    m.fill(ice & (f > 0.7), "ad_ice")
    m.fill(ice & (np.abs(b) > 0.46), "ad_ice")
    m.fill(ice & (np.abs(n - 0.5) < 0.006), "ad_blue")
    m.fill(ice & (np.abs(n - 0.38 - 0.1 * (f - 0.5)) < 0.006), "ad_white")
    m.fill(ice & (Z > top - 3), "ad_ice")
    # the clear window: everything on the south side of the pillar
    south = ice & (Y < 0)
    u, w = X, Z - 44
    win = south & (((u / 27.0) ** 2 + (w / 37.0) ** 2) < 1)
    m.fill(win, "ad_blue")
    m.fill(win & (((u / 24.0) ** 2 + (w / 33.0) ** 2) < 1), "ad_navy")
    m.fill(win & (f > 0.8), "ad_blue")
    # what hangs in it: a big old fish, nose up to the right, fins spread
    c, q = math.cos(0.85), math.sin(0.85)
    p, h = u * c + w * q, -u * q + w * c                         # along it, across it
    body = (np.abs(p) < 25) & (np.abs(h) < 11.5 * np.clip(1 - (np.abs(p - 5) / np.where(p > 5, 20.0, 27.0)) ** 2.2, 0, 1) + 1.2)
    fork = (p < -19) & (p > -31) & (np.abs(h) < (-p - 17) * 0.95) & (np.abs(h) > (-p - 26) * 1.2)
    crest = (h > 0) & (p > -13) & (p < 11) & (h < 11 + (11 - p) * 0.32 - np.abs((p - 1)) * 0.25)
    under = (h < 0) & (p > -4) & (p < 6) & (h > -15 + (p - 2) * 0.6)
    for part, c1, c2 in ((fork, "ad_teal", "ad_cyan"), (crest, "ad_teal", "ad_cyan"), (under, "ad_teal", "ad_cyan")):
        m.fill(win & part, c1)
        m.fill(win & part & (np.floor(p * 0.7) % 2 == 0), c2)
    m.fill(win & body, "ad_silver")
    m.fill(win & body & (h > -1.5), "ad_teal")
    m.fill(win & body & (h > 3.5), "ad_pine")
    m.fill(win & body & (p < 11) & (h > -1) & (np.floor(p + 1.6 * np.abs(h)) % 6 == 0), "ad_cyan")
    m.fill(win & body & (np.abs(p - 12 + 0.12 * h * h) < 0.8), "ad_night")
    m.fill(win & (np.hypot(p - 17, h - 1.5) < 2.4), "neon_amber")
    m.fill(win & (np.hypot(p - 17, h - 1.5) < 1.1), "ad_night")
    m.fill(win & body & (np.abs(p) < 12) & (h < 3) & ((((p * 0.9 + h) % 2.4) < 0.4) | (((p * 0.9 - h) % 2.4) < 0.4)), "ad_grey")      # its scales
    rnd = random.Random(6)
    for _ in range(40):                                          # air caught as it froze
        x, z = rnd.uniform(-20, 20), rnd.uniform(16, 74)
        js = np.nonzero(m.g[int((x + 35) * 2), :, int(z * 2)])[0]
        if len(js):
            m.dot(x, js[0] / 2.0 - 29 + 0.2, z, "ad_ice", rnd.uniform(0.4, 0.9))
    return m


# ---------------------------------------- Aurora Expanse: the curtain of light

VEIL_F = 8


def veil_basin():
    """A round of black glass with stars in it, in a rim of pale steel: the
    light stands on it."""
    m = Fine(132, 88, 9)
    X, Y, Z = grid(m)
    rnd = random.Random(31)
    r = np.hypot(X / 63.0, Y / 41.0)
    m.fill((r < 1) & (Z < 6), "steel")
    m.fill((r < 1) & (Z < 1), "ad_coal")
    m.fill((r < 1.01) & (Z >= 2) & (Z < 3), "ad_teal")
    m.fill((r < 0.93) & (Z >= 5), 0)
    m.fill((r < 0.93) & (Z >= 3) & (Z < 5), "ad_night")
    m.fill((r < 0.93) & (r > 0.9) & (Z >= 4) & (Z < 5), "neon_cyan2")
    for _ in range(260):
        t, q = rnd.uniform(0, TAU), rnd.random() ** 0.5 * 0.86
        x, y = 63 * q * math.cos(t), 41 * q * math.sin(t)
        m.box(x, y, 4, x + 0.4, y + 0.4, 5, rnd.choice(("ad_white", "ad_ice", "ad_lilac", "ad_teal")))
    for k in range(121):                                         # the slot it rises from
        x = -54 + k * 0.9
        for s in (0, 1):
            m.box(x, _fold(x, s, 0) - 1.6, 4, x + 1.2, _fold(x, s, 0) + 1.6, 5, "ad_green" if s == 0 else "ad_violet")
    joints(m, (r < 1) & (r > 0.97) & (Z < 6), 63, 41, 44)
    studs(m, 60.6, 39.4, 6, 44, "opt_iron2")
    return m


def _fold(x, s, ph):
    """Where the curtain hangs at x: s which of the two, ph its sway."""
    if s == 0:
        return -11 + 9 * math.sin(x * 0.085) + 2.2 * math.sin(x * 0.17 + ph)
    return 14 + 8 * math.sin(x * 0.07 + 2) + 2.2 * math.sin(x * 0.15 - ph)


def _veil(f):
    """Two folds of light, green at the hem, going through teal to violet
    and thinning out in rays."""
    m = V.Model(118, 66, 78)
    ph = f * TAU / VEIL_F
    rnd = random.Random(5)
    for s, h, ink in ((1, 74, ("ad_teal", "ad_blue", "ad_violet", "ad_plum")), (0, 58, ("ad_green", "ad_teal", "ad_blue", "ad_violet"))):
        x = -54.0
        while x < 54:
            y = _fold(x, s, ph)
            edge = min(1.0, (54 - abs(x)) / 14.0)
            ray = 0.5 + 0.5 * math.sin(x * 0.31 + s * 2 + ph) * math.sin(x * 0.13 - ph)
            top = h * edge * (0.45 + 0.55 * ray)
            step = int(x + 54) % 3
            for z in range(int(top)):
                t = z / h
                if t > 0.45 and step == 1 or t > 0.72 and step == 2:
                    break
                k = t * 4.2 + rnd.uniform(-0.55, 0.55) - 0.5 * ray
                m.box(x, y, z, x + 1, y + 1, z + 1, ink[max(0, min(3, int(k)))])
            x += 1.0
    return m


# ------------------------------------------- Eidolon Rift: the wrong pendulum

PEND_F = 13
PEND_L = 78


def pendulum_sand():
    """Its bed of pale sand, raked in the rounds it has drawn: they don't
    share a middle."""
    m = Fine(124, 96, 12)
    X, Y, Z = grid(m)
    r = np.hypot(X / 59.0, Y / 45.0)
    m.fill((r < 1) & (Z < 6), "ad_coal")
    m.fill((r < 1) & (r > 0.95) & (Z >= 5) & (Z < 7), "corv_gold2")
    m.fill((r < 0.88) & (Z >= 5) & (Z < 7), "ter_sand")
    m.fill((r < 0.88) & (r > 0.84) & (Z >= 5) & (Z < 7), "ad_brown")
    for k in range(3):                                           # three sets of rounds, each raked over the last
        cx, cy = 5 * math.cos(k * 1.9), 4 * math.sin(k * 1.9)
        q = np.hypot((X - cx) / 1.25, Y - cy)
        m.fill((q > 6 + k * 11) & (q < 17 + k * 11) & (q % 1.9 < 0.55) & (r < 0.84) & (Z >= 6.5) & (Z < 7), "ter_dirt")
    for k in range(0):
        cx, cy = 5 * math.cos(k * 1.9), 4 * math.sin(k * 1.9)
        q = np.hypot((X - cx) / 1.25, Y - cy)
        m.fill((np.abs(q - 5 - k * 5.4) < 0.7) & (r < 0.84) & (Z >= 6) & (Z < 7), "ter_dirt")
    a = np.arctan2(Y, X)
    for k in range(12):                                          # an hour stone at each hour, one out of line
        t = k * TAU / 12 + (0.2 if k == 10 else 0)
        x, y = 54 * math.cos(t), 41 * math.sin(t)
        slab(m, x - 2.2, y - 1.8, 5, x + 2.2, y + 1.8, 8, "ter_conc2", 1)
        m.box(x - 0.9, y - 0.7, 8, x + 0.9, y + 0.7, 8.6, "neon_violet" if k == 10 else "corv_gold")
    joints(m, (r < 1) & (r > 0.98) & (Z < 5), 59, 45, 36)
    studs(m, 57.5, 43.8, 7, 48, "corv_gold", 0.6)
    rnd = random.Random(2)
    for _ in range(26):                                          # pebbles where the rake turns
        t, e = rnd.uniform(0, TAU), rnd.uniform(0.78, 0.83)
        m.ellipsoid((59 * e * math.cos(t), 45 * e * math.sin(t), 7), (rnd.uniform(0.6, 1.5), rnd.uniform(0.6, 1.2), 0.8), rnd.choice(("rock1", "ter_conc", "rock4")))
    return m


def _pend_leg(front):
    m = Fine(124, 96, 104)
    s = -1 if front else 1
    for x in (-1, 1):
        limb(m, (x * 44, s * 31, 6), (x * 6, s * 4, 96), 2.8, 2.0, "steel2")
        limb(m, (x * 44, s * 31, 6), (x * 42.4, s * 29.8, 12), 4.0, 3.4, "corv_gold2")
        limb(m, (x * 24, s * 16.8, 53), (x * 23, s * 16.1, 56), 3.4, 3.4, "corv_gold2")
    if front:
        slab(m, -9, -7, 94, 9, 7, 99, "corv_gold2", 2)
        m.ellipsoid((0, 0, 99), (5, 5, 4), "opt_iron")
        m.ellipsoid((0, -7, 96), (2.2, 1.4, 2.2), "neon_violet")
    for x in (-1, 1):
        for t in (0.12, 0.3, 0.46, 0.66, 0.84):                  # a collar at each joint of the leg
            p = [a + (b - a) * t for a, b in zip((x * 44, s * 31, 6), (x * 6, s * 4, 96))]
            q = [a + (b - a) * (t + 0.012) for a, b in zip((x * 44, s * 31, 6), (x * 6, s * 4, 96))]
            limb(m, p, q, 3.7 - t, 3.7 - t, "opt_iron2")
        m.ellipsoid((x * 44, s * 31, 6), (5, 4.4, 1.6), "opt_iron2")
        for k in range(6):
            m.dot(x * 44 + 4.2 * math.cos(k * TAU / 6), s * 31 + 3.6 * math.sin(k * TAU / 6), 7, "bare_metal", 0.6)
    limb(m, (-34, s * 24, 30), (34, s * 24, 30), 0.9, 0.9, "steel")      # a tie between them, and a turnbuckle on it
    limb(m, (-3, s * 24, 30), (3, s * 24, 30), 1.7, 1.7, "corv_gold2")
    return m


def pendulum_back():
    return _pend_leg(False)


def pendulum_front():
    return _pend_leg(True)


def _pend(f):
    """The rod and its bob at one of thirteen angles."""
    m = Fine(74, 24, 92)
    a = (f - (PEND_F - 1) / 2) / ((PEND_F - 1) / 2) * 0.33
    top = (0, 0, 86)
    x, z = PEND_L * math.sin(a), 86 - PEND_L * math.cos(a) + 5
    limb(m, top, (x, 0, z), 0.7, 0.7, "steel")
    X, Y, Z = grid(m)
    q = np.sqrt((X - x) ** 2 + Y ** 2 + ((Z - z - 2) * 1.1) ** 2)
    m.fill(q < 10, "corv_gold")
    m.fill((q < 10) & (np.abs(Z - z - 2) < 1.4), "opt_iron2")
    m.fill((q < 10.6) & (np.abs(Z - z - 2) < 0.7) & (np.floor(X - x) % 3 == 0), "neon_violet")
    limb(m, (x, 0, z - 6), (x + 3 * math.sin(a), 0, z - 12), 2.0, 0.6, "corv_gold2")
    m.fill((q < 10.4) & (np.abs(np.abs(Z - z - 2) - 3.2) < 0.4), "corv_gold2")
    m.fill((q < 10) & (np.abs(Z - z - 2) > 4) & (np.abs(Z - z - 2) < 7.5) & (((X - x + 40) % 2.6) < 0.5), "corv_gold2")
    for k in range(1, 6):
        e = k / 6.0
        limb(m, (x * e, 0, 86 + (z - 86) * e), (x * (e + 0.012), 0, 86 + (z - 86) * (e + 0.012)), 1.3, 1.3, "corv_gold2")
    return m


# ------------------------------------------- Central Free Port: the flap board

FLAP_C = 20                      # columns; each 5 voxels wide
FLAP_R = 11
FLAP_F = 12


def flaps_frame():
    """The board, back and front the same: a case of dark steel with lamps
    along the top, on a stepped foot with the port's lanterns."""
    m = Fine(130, 44, 92)
    X, Y, Z = grid(m)
    slab(m, -62, -19, 0, 62, 19, 4, "ter_conc2", 5)
    m.fill((np.abs(X) < 62) & (np.abs(Y) < 19.1) & (Z < 4) & (m.g > 0) & ((X % 12 < 0.5) | ((np.abs(Y) < 14.5) & (np.abs(Y) > 14))), "rock1")
    slab(m, -57, -14, 4, 57, 14, 8, "ad_maroon", 4)
    m.fill((np.abs(X) < 57) & (np.abs(Y) < 14) & (Z >= 7.5) & (Z < 8) & ((np.abs(X) > 56) | (np.abs(Y) > 13)) & (m.g > 0), "corv_gold")
    m.fill((np.abs(X) < 57) & (np.abs(Y) > 13.6) & (np.abs(Y) < 14.1) & (np.abs(Z - 5.8) < 0.8) & (np.abs(X % 9.5 - 4.75) < 3.6) & (m.g > 0), "corv_gold2")
    m.box(-55, -5, 8, 55, 5, 82, "ad_coal")
    m.box(-55, -6, 8, 55, 6, 13, "opt_iron2")
    for s in (-1, 1):                                            # grilles in the plinth, where the works breathe
        for x in range(-46, 47, 23):
            m.fill((np.abs(X - x) < 8) & (Y * s > 5.4) & (Y * s < 6.1) & (np.abs(Z - 10.5) < 1.6) & (X % 1.5 < 0.8), "umbra_black")
        for x in range(-50, 51, 5):
            m.dot(x, s * 6, 12.5, "steel", 0.5)
    m.box(-51, -6, 14, 51, -3, 72, "umbra_black")
    m.fill((np.abs(X) < 52.5) & (np.abs(X) > 50.5) & (np.abs(Y) < 6.6) & (Z > 13) & (Z < 73), "steel2")
    m.fill((np.abs(X) < 52.5) & (np.abs(Y) < 6.6) & (((Z > 72) & (Z < 73.5)) | ((Z > 12.5) & (Z < 13.5))), "steel2")
    for x in (-54, 54):                                          # posts: a square shaft with a sunk panel and a cap
        s = 1 if x > 0 else -1
        m.box(x - 3, -8, 8, x + 3, 8, 84, "corv_gold2")
        m.box(x - 3.6, -8.6, 8, x + 3.6, 8.6, 11, "corv_gold")
        m.box(x - 3.6, -8.6, 82, x + 3.6, 8.6, 84.5, "corv_gold")
        for f in (-1, 1):
            m.fill((np.abs(X - x) < 1.7) & (Y * f > 7.4) & (Y * f < 8.2) & (Z > 14) & (Z < 71), 0)
            m.fill((np.abs(X - x) < 1.7) & (Y * f > 6.9) & (Y * f < 7.5) & (Z > 14) & (Z < 71), "ad_maroon")
            for z in range(18, 70, 8):
                m.dot(x, f * 7.6, z, "corv_gold", 0.6)
        m.box(x - 1.6, -1.6, 84.5, x + 1.6, 1.6, 86, "opt_iron2")
        m.ellipsoid((x, 0, 88), (2.6, 2.6, 2.8), "neon_amber")
        for k in range(4):                                       # a cage round the lamp
            t = k * TAU / 4 + TAU / 8
            limb(m, (x + 3 * math.cos(t), 3 * math.sin(t), 85), (x + 3 * math.cos(t), 3 * math.sin(t), 90.5), 0.35, 0.35, "corv_gold2")
        m.fill((np.hypot(X - x, Y) < 3.4) & (np.abs(Z - 90.8) < 0.5), "corv_gold2")
    m.box(-56, -7, 74, 56, 7, 82, "corv_gold2")
    m.box(-56.5, -7.5, 81, 56.5, 7.5, 82.5, "corv_gold2")
    m.box(-50, -6, 82, 50, 6, 82.5, "opt_iron2")                 # its lid: dark plates and a louvre in each
    for x in range(-40, 41, 20):
        m.fill((np.abs(X - x - 10) < 0.4) & (np.abs(Y) < 6) & (Z > 82) & (Z < 82.5), "umbra_black")
        m.fill((np.abs(X - x) < 5) & (np.abs(Y) < 3) & (Z > 82) & (Z < 82.5) & (Y % 1.5 < 0.8), "umbra_black")
    m.box(-56.5, -7.5, 73.5, 56.5, 7.5, 74.5, "corv_gold")
    for f in (-1, 1):
        m.box(-52, min(f * 6, f * 7.6), 75.5, 52, max(f * 6, f * 7.6), 80.5, "ad_maroon")
        for k in range(26):
            x = -50 + k * 4
            m.dot(x, f * 7.7, 78, "corv_gold2", 1.1)
            m.dot(x, f * 8.1, 78, "neon_amber" if k % 2 else "window_dim", 0.75)
    m.most = 40                                                  # the board is thinner than its foot
    return m


def _flap(f):
    """A column of the board at one height of the wave, two flaps wide: sky
    over, foam at the crest, deeper blues below, every flap split across the
    middle; the ones about to turn stand half open."""
    m = Fine(6, 6, 64, "ads")                                    # the bright book: a board is lit from inside
    for i in (0, 1):
        ph = f / FLAP_F - i * 0.026
        crest, rise = 5.0 + 2.6 * math.sin(ph * TAU), math.cos(ph * TAU)
        x0, x1 = -2.5 + i * 2.5, -0.5 + i * 2.5
        for r in range(FLAP_R * 2):
            z = 1 + r * 2.6
            d = crest - r / 2.0
            c = "ad_maroon" if d < -1.7 else ("ad_rust" if d < -1.2 else ("ad_orange" if d < -0.7 else ("ad_cream" if d < 0.1 else ("ad_ice" if d < 0.6 else (
                "ad_cyan" if d < 1.3 else ("ad_sky" if d < 2.4 else ("ad_teal" if d < 3.4 else ("ad_blue" if d < 5.2 else "ad_navy"))))))))
            m.box(x0, 0, z, x1, 1, z + 2.1, c)
            m.box(x0, -0.1, z + 0.9, x1, 0.6, z + 1.1, "umbra_black")
            if abs(d) < 0.8 and abs(rise) > 0.35 and (r + i) % 2:
                m.box(x0, -1.6, z + 1, x1, 0, z + 1.5, "ad_cream")
    return m


def flaps_ship():
    """The little gold ship that rides the wave, made of flaps too."""
    m = Fine(24, 6, 24, "ads")
    for z, x0, x1, c in ((0, -6.5, 5.5, "ad_rust"), (1.5, -8, 7.5, "ad_brown"), (3, -9, 9, "ad_orange"), (4.5, -9.5, 10, "ad_yellow")):
        m.box(x0, -1, z, x1, 1, z + 1.4, c)
    m.box(-0.4, -1, 6, 0.4, 1, 21, "ad_bark")
    for k in range(9):
        z, t = 7 + k * 1.4, k / 9.0
        m.box(1, -1, z, 1 + 7.5 * (1 - t) ** 0.7, 1, z + 1.1, "ad_cream")
        m.box(-1 - 5.5 * (1 - t) ** 0.8, -1, z, -1, 1, z + 1.1, "ad_white" if k % 3 else "ad_coral")
    m.box(0.4, -1, 20, 3.4, 1, 21.2, "ad_red")
    return m


# ------------------------------------------------ Highbank: the first vault

VAULT_F = 10


def _disc(m, y0, y1, r0, r1, mat, cz=50, extra=True):
    X, Y, Z = grid(m)
    q = np.hypot(X, Z - cz)
    m.fill((q < r1) & (q >= r0) & (Y >= y0) & (Y < y1) & extra, mat)


def vault_door():
    """The door of the bank's first vault, stood up in its own ring of steel
    on three steps of dark stone."""
    m = Fine(118, 64, 100)
    X, Y, Z = grid(m)
    slab(m, -56, -29, 0, 56, 29, 2.5, "ter_conc2", 6)
    slab(m, -53, -26, 2.5, 53, 26, 5, "ad_navy", 6)
    slab(m, -50, -23, 5, 50, 23, 10, "ad_coal", 5)
    on = m.g > 0
    m.fill(on & (Z < 2.5) & ((X + 7) % 14 < 0.5), "rock1")
    m.fill(on & (Z >= 2.5) & (Z < 5) & (X % 14 < 0.5), "umbra_black")
    m.fill(on & (Z >= 9.5) & (Z < 10) & ((X % 12 < 0.5) | (Y % 12 < 0.5)), "umbra_black")
    m.fill(on & (Z >= 4.5) & (Z < 5) & ((np.abs(X) > 51.5) | (np.abs(Y) > 24.5)), "corv_gold2")
    m.fill(on & (Z >= 9.5) & (Z < 10) & ((np.abs(X) > 48.8) | (np.abs(Y) > 21.8)), "corv_gold")
    m.fill(on & (np.abs(Z - 7.3) < 0.8) & (Y < -22.4) & (np.abs(X % 10 - 5) < 3.8) & (np.abs(X) < 44), "corv_gold2")      # a frieze along its front
    for s in (-1, 1):
        limb(m, (s * 45, 0, 8), (s * 34, 0, 34), 8, 5, "steel2")
        for y in (-5, 0, 5):                                     # ribs down each buttress
            limb(m, (s * 46.5, y * 1.2, 12), (s * 37, y, 35), 1.6, 1.0, "steel")
        slab(m, s * 45 - 9, -10, 9, s * 45 + 9, 10, 12, "corv_gold2", 2)
        slab(m, s * 45 - 8, -9, 12, s * 45 + 8, 9, 13, "corv_gold", 2)
        for x in (-7, 7):
            for y in (-8, 8):
                m.dot(s * 45 + x, y, 12.8, "bare_metal", 0.9)
    q = np.hypot(X, Z - 54)
    a = np.arctan2(Z - 54, X) / TAU
    ring = (q < 44) & (q >= 35) & (np.abs(Y) < 9)
    m.fill(ring, "steel")
    m.fill(ring & ((a * 24) % 1 < 0.05), "umbra_black")          # its segments, a bolt to each side of the joint
    m.fill(ring & (np.abs(Y) > 8) & (np.abs(q - 39.5) < 2.6) & (np.abs((a * 24) % 1 - 0.5) < 0.3), "steel2")
    m.fill((np.abs(Y) < 9.6) & (np.abs(q - 39.5) < 1.0) & ((np.abs((a * 24) % 1 - 0.13) < 0.04) | (np.abs((a * 24) % 1 - 0.92) < 0.04)), "bare_metal")
    m.fill((q < 44.6) & (q >= 42.8) & (np.abs(Y) < 9.6), "corv_gold2")
    m.fill((q < 45) & (q >= 43) & ((np.abs(np.abs(Y) - 9) < 0.6) | (np.abs(Y) < 0.8)), "corv_gold")
    m.fill((q < 44.8) & (q >= 43.5) & (np.abs(np.abs(Y) - 4.8) < 3) & ((a * 96) % 1 < 0.16), "umbra_black")               # flutes over the crown
    m.fill((q < 36.2) & (q >= 35) & (np.abs(Y) < 9.6), "corv_gold2")
    m.fill((q < 35) & (np.abs(Y) < 5), "opt_iron")
    m.fill((q < 35) & (np.abs(Y) < 5) & (np.abs(Y) > 4.4) & ((q % 3) < 0.5), "opt_iron2")                                 # turned on a lathe
    m.fill((q < 33) & (q >= 29) & (Y >= -7) & (Y < -4), "corv_gold2")
    m.fill((q < 32.4) & (q >= 29.6) & (Y >= -7) & (Y < -6.5) & (np.abs((a * 60) % 1 - 0.5) < 0.12), "umbra_black")        # a scale round it
    m.fill((q < 29) & (q >= 28) & (Y >= -6) & (Y < -4), "umbra_black")
    for k in range(16):                                          # the bolts, home in the ring
        t = k * TAU / 16
        x, z = math.cos(t), math.sin(t)
        limb(m, (x * 31, -7.5, 54 + z * 31), (x * 40, -7.5, 54 + z * 40), 1.9, 1.9, "bare_metal")
        limb(m, (x * 33.6, -7.5, 54 + z * 33.6), (x * 35.4, -7.5, 54 + z * 35.4), 2.6, 2.6, "corv_gold")
        limb(m, (x * 30.6, -7.5, 54 + z * 30.6), (x * 31.4, -7.5, 54 + z * 31.4), 2.3, 2.3, "steel2")
    for x in (-44, 44):                                          # lamps in little brass cups
        m.cylinder((x, -13, 10), 2.2, 2, "z", "corv_gold2")
        m.ellipsoid((x, -13, 13.4), (1.7, 1.7, 2), "neon_amber")
        m.cylinder((x, -13, 15.4), 2, 1, "z", "corv_gold2")
    m.most = 40                                                  # the door is thinner than its steps
    return m


def _vault_ring(f):
    """The geared ring behind the wheel, turning one tooth's worth."""
    m = Fine(62, 6, 62)
    X, Y, Z = grid(m)
    q, a = np.hypot(X, Z - 30), np.arctan2(Z - 30, X) - f * TAU / 12 / VAULT_F
    k = np.abs(Y) < 1.6
    m.fill(k & (q < 24.4 + 2.2 * np.clip(np.sin(a * 36) * 2.5 + 0.3, 0, 1)) & (q >= 17), "steel")
    m.fill(k & (Y < -1) & (q < 23.6) & (q >= 23), "steel2")
    m.fill(k & (Y < -0.5) & (q < 22) & (q >= 21.5), "umbra_black")
    m.fill(k & (Y < -0.5) & (q < 17.8) & (q >= 17), "corv_gold2")
    m.fill(k & (Y < -1) & (q < 21) & (q >= 18.4) & (np.abs((a * 36 / TAU) % 1 - 0.5) < 0.1), "opt_iron2")
    for j in range(12):
        t = j * TAU / 12 + f * TAU / 12 / VAULT_F
        d = np.hypot(X - 19.7 * math.cos(t), Z - 30 - 19.7 * math.sin(t))
        m.fill((Y > -2.4) & (Y < 0) & (d < 1.6), "corv_gold")
        m.fill((Y > -2.6) & (Y < 0) & (d < 0.8), "helix_cyan" if j % 4 == 0 else "umbra_black")
    return m


def _vault_wheel(f):
    """The wheel you would turn it with: five turned arms."""
    m = Fine(44, 10, 44)
    X, Y, Z = grid(m)
    q = np.hypot(X, Z - 21)
    m.fill(np.hypot(q - 13.8, Y) < 1.5, "corv_gold")
    m.fill((q < 5) & (np.abs(Y) < 3), "corv_gold2")
    m.fill((q < 4) & (Y < 0) & (Y > -3.6), "corv_gold")
    m.fill((q < 2.8) & (Y < 0) & (Y > -4.2), "opt_iron2")
    m.fill((q < 1.6) & (Y < 0) & (Y > -4.6), "neon_amber")
    for j in range(5):
        t = j * TAU / 5 - f * TAU / 5 / VAULT_F
        x, z = math.cos(t), math.sin(t)
        limb(m, (3 * x, 0, 21 + 3 * z), (16 * x, 0, 21 + 16 * z), 1.4, 0.9, "corv_gold")
        limb(m, (6.4 * x, 0, 21 + 6.4 * z), (7.6 * x, 0, 21 + 7.6 * z), 1.7, 1.7, "corv_gold2")
        limb(m, (15 * x, 0, 21 + 15 * z), (16.6 * x, 0, 21 + 16.6 * z), 1.5, 1.2, "corv_gold2")
        m.ellipsoid((18 * x, 0, 21 + 18 * z), (2.1, 2.1, 2.1), "ad_red")
    return m


# ------------------------------------------------- Clan Hold: the old anchor


def anchor_foot():
    """Deck plate cut and bent up where it came down, chain heaped on it."""
    m = Fine(130, 92, 26)
    X, Y, Z = grid(m)
    n = noise(m, 5, 8)
    rnd = random.Random(77)
    r = np.hypot(X / 61.0, Y / 42.0)
    a = np.arctan2(Y / 42.0, X / 61.0)
    m.fill((r < 1) & (Z < 4), "opt_iron2")
    m.fill((r < 1) & (r > 0.955) & (Z < 6), "rusty")
    m.fill((r < 0.95) & (Z >= 3) & (Z < 4) & ((X % 18 < 0.5) | (Y % 14 < 0.5)), "umbra_black")
    m.fill((r < 0.95) & (Z >= 3) & (Z < 4) & (n > 0.64), "rust_streak")
    for k in range(0):
        t = k * TAU / 20
        m.box(57 * math.cos(t) - 1, 38.5 * math.sin(t) - 1, 4, 57 * math.cos(t) + 1, 38.5 * math.sin(t) + 1, 7, "steel")
    path = [(48 * math.cos(t) * (1 - 0.055 * t), 30 * math.sin(t) * (1 - 0.055 * t)) for t in np.linspace(3.4, 9.6, 30)]
    for i in range(len(path) - 1):                               # a chain, link by link
        (x0, y0), (x1, y1) = path[i], path[i + 1]
        z = 7 + 1.5 * math.sin(i * 1.3)
        if i % 2:
            limb(m, (x0, y0, z), (x1, y1, z), 1.6, 1.6, "steel2")
        else:
            d = math.hypot(x1 - x0, y1 - y0)
            nx, ny = -(y1 - y0) / d * 3, (x1 - x0) / d * 3
            for s in (-1, 1):
                limb(m, (x0 + nx * s, y0 + ny * s, z), (x1 + nx * s, y1 + ny * s, z), 1.5, 1.5, "steel")
            limb(m, (x0 - nx, y0 - ny, z), (x0 + nx, y0 + ny, z), 1.5, 1.5, "steel")
            limb(m, (x1 - nx, y1 - ny, z), (x1 + nx, y1 + ny, z), 1.5, 1.5, "steel")
    for k in range(80):                                          # what grows through the plate
        t = rnd.uniform(0, TAU)
        q = rnd.uniform(0.2, 0.36)
        tuft(m, rnd, 61 * q * math.cos(t), 42 * q * math.sin(t), 4, rnd.uniform(3, 7), 3)
    studs(m, 58.5, 40.2, 6, 44, "steel", 0.9)
    f = noise(m, 1.8, 9)
    m.fill((r < 0.95) & (Z >= 3.5) & (Z < 4) & (np.hypot(X / 40, Y / 26) < 1) & (np.abs(n - 0.5) < 0.012), "umbra_black")      # it cracked where it came down
    m.fill((m.g == V.M["opt_iron2"]) & (f > 0.72), "opt_iron")
    return m


def anchor_iron():
    """The anchor of the clans' first ship, set on its crown, leaning a
    little, clan cloth tied to it."""
    m = Fine(104, 30, 112)
    X, Y, Z = grid(m)
    n = noise(m, 4, 18)
    lean = 0.09
    U = X - (Z - 10) * lean
    W = Z
    shank = (np.abs(U) < 5.5 - W * 0.02) & (np.abs(Y) < 4) & (W > 12) & (W < 96)
    m.fill(shank, "opt_iron")
    q = np.hypot(U, (W - 52) * 1.0)
    arm = (q < 44) & (q > 35 - 0) & (W < 52) & (np.abs(Y) < 4.5) & (W < 40)
    m.fill(arm, "opt_iron")
    m.fill((q < 48) & (q > 34) & (np.abs(U) < 6) & (W < 20) & (np.abs(Y) < 5.5), "steel2")
    for s in (-1, 1):                                            # flukes
        u, w = U * s - 41, W - 38
        m.fill((np.abs(u + w * 0.35) < 9 - np.maximum(w, 0) * 0.55) & (w > -7) & (w < 14) & (np.abs(Y) < 7 - np.abs(w) * 0.25), "steel2")
        m.fill((np.abs(u + w * 0.35) < 9 - np.maximum(w, 0) * 0.55) & (w > 10) & (w < 14) & (np.abs(Y) < 5), "bare_metal")
    m.fill((np.abs(W - 84) < 3.2) & (np.abs(U) < 27) & (np.abs(Y) < 3.6), "ad_bark")       # the stock, timber in iron bands
    for u in (-24, -9, 9, 24):
        m.fill((np.abs(W - 84) < 4.2) & (np.abs(U - u) < 1.8) & (np.abs(Y) < 4.6), "corv_gold2")
    ring = np.hypot(U, W - 101)
    m.fill((np.abs(ring - 7.5) < 1.9) & (np.abs(Y) < 2), "steel")
    f = noise(m, 1.4, 19)
    m.fill((m.g > 0) & (n * 0.7 + f * 0.3 > 0.6), "rusty")
    m.fill((m.g > 0) & (n * 0.7 + f * 0.3 > 0.67), "rust_streak")
    for z, c in ((30, "ad_red"), (34, "ad_maroon"), (62, "ad_orange")):
        m.fill((np.abs(U) < 7) & (np.abs(Y) < 5.4) & (np.abs(W - z - U * 0.25) < 2), c)
    for x0, z0, c in ((-7, 60, "ad_orange"), (8, 30, "ad_red")):
        for k in range(24):
            m.box(x0 + z0 * lean + 1.4 * math.sin(k * 0.35), -6, z0 - k * 0.7, x0 + z0 * lean + 4 + 1.4 * math.sin(k * 0.35), -5, z0 - k * 0.7 + 0.9, c)
    m.fill((np.abs(W - 84) < 3.3) & (np.abs(U) < 27) & (np.abs(Y) < 3.7) & (m.g == V.M["ad_bark"]) & (((W + 0.3 * np.sin(U * 0.4)) % 1.7) < 0.5), "umbra_black")      # the grain
    for u in (-24, -9, 9, 24):
        for w in (-3, 3):
            m.dot(u + (84 + w - 10) * lean, -4.6, 84 + w, "bare_metal", 0.6)
    m.fill((np.abs(U) < 2.4) & (Y < -3.4) & (np.abs(W - 72) < 4) & ((np.abs(U) < 0.5) | (np.abs(W - 72) > 3.3)) & (m.g > 0), "corv_gold2")      # her mark
    return m


def anchor_lamp():
    """A ship's lantern on a hook."""
    m = Fine(12, 12, 24)
    m.box(-0.5, -0.5, 14, 0.5, 0.5, 23, "opt_iron")
    m.box(-3.5, -3.5, 12, 3.5, 3.5, 14, "corv_gold2")
    m.cylinder((0, 0, 4), 2.2, 8, "z", "neon_amber")
    for z in (6, 8, 10):
        m.fill((np.abs(np.hypot(*grid(m)[:2]) - 3) < 0.4) & (np.abs(grid(m)[2] - z) < 0.3), "opt_iron")
    for x in (-3, 3):
        for y in (-3, 3):
            m.box(x - 0.25, y - 0.25, 3, x + 0.25, y + 0.25, 13, "opt_iron")
    m.box(-3.5, -3.5, 2, 3.5, 3.5, 4, "corv_gold2")
    return m


# ------------------------------------------------- Anvil: the retired engine

TURB_F = 6


def turbine_case():
    """An engine off a hauler, polished and set down facing you: copper lip,
    bands of heat-blued steel, pipes over its back."""
    m = Fine(112, 92, 90)
    X, Y, Z = grid(m)
    slab(m, -52, -40, 0, 52, 40, 5, "opt_iron2", 6)
    m.fill((np.abs(X) < 52) & (np.abs(Y) < 40) & (Z >= 4) & (Z < 5) & ((np.abs(X) > 49.5) | (np.abs(Y) > 37.5)) & (np.floor((X + Y) / 5) % 2 == 0), "ad_orange")
    for y in (-14, 16):
        slab(m, -34, y - 5, 5, 34, y + 5, 16, "steel2", 2)
    q = np.hypot(X, Z - 47)
    a = np.arctan2(Z - 47, X)
    R = 38 - np.clip((Y - 2) / 32.0, 0, 1) * 10
    body = (q < R) & (Y > -24) & (Y < 34)
    m.fill(body, "steel")
    m.fill(body & (np.abs(Y - 6) < 4), "heat_blue")
    m.fill(body & (np.abs(Y - 14) < 4), "heat_gold")
    m.fill(body & (np.abs(Y - 22) < 3), "copper")
    m.fill(body & (Y % 11 < 0.5), "opt_iron2")
    m.fill((np.hypot(q - 38.5, Y + 22) < 3.6), "copper")
    m.fill((q < 35) & (Y < -8), 0)
    m.fill((q < 35) & (Y >= -9) & (Y < -7), "umbra_black")
    m.fill((q < 35.5) & (q > 34) & (Y < -8) & (Y > -24), "heat_blue")
    for k in range(7):
        t = 0.35 + k * 0.4
        x, z = math.cos(t), math.sin(t)
        limb(m, (39 * x, -14, 47 + 39 * z), (33 * x, 22, 47 + 33 * z), 1.7, 1.7, "copper" if k % 2 else "bare_metal")
    for x in (-44, 44):
        for y in (-32, 32):
            m.cylinder((x, y, 9), 3, 8, "z", "opt_iron")
            m.ellipsoid((x, y, 14), (2.6, 2.6, 2.6), "neon_amber")
    skin = (q < R + 0.1) & (q > R - 1) & (Y > -18) & (Y < 34)
    m.fill(skin & (np.abs((a / TAU * 24) % 1 - 0.5) < 0.03), "opt_iron2")                             # panels round it
    m.fill((q < R + 0.4) & (q > R - 1) & (Y > -18) & (Y < 34) & (np.abs((Y % 11) - 1.6) < 0.35) & (np.abs((a / TAU * 96) % 1 - 0.5) < 0.14), "bare_metal")
    m.fill((np.abs(q - 38.5) < 4.2) & (np.abs(Y + 22) < 0.5) & (q > 38.5), "corv_gold2")
    for k in range(7):                                           # clamps on the pipes
        t = 0.35 + k * 0.4
        x, z = math.cos(t), math.sin(t)
        for e in (0.25, 0.7):
            limb(m, ((39 - 6 * e) * x, -14 + 36 * e, 47 + (39 - 6 * e) * z), ((39 - 6 * e) * x, -12.6 + 36 * e, 47 + (39 - 6 * e) * z), 2.4, 2.4, "opt_iron2")
    top = (np.abs(X) < 49) & (np.abs(Y) < 37) & (Z >= 4.5) & (Z < 5) & (m.g == V.M["opt_iron2"])
    m.fill(top & (((X + Y) % 4 < 0.5) & ((X - Y) % 4 < 2)), "opt_iron")                              # tread
    for x in (-34, -17, 0, 17, 34):
        m.dot(x, -19, 13, "bare_metal", 0.9)
    return m


def _turbine_fan(f):
    """Its fan, eighteen blades, and the white curl on the hub."""
    m = Fine(74, 14, 74)
    X, Y, Z = grid(m)
    q, a = np.hypot(X, Z - 36), np.arctan2(Z - 36, X)
    w = (a - f * TAU / 18 / TURB_F + q * 0.012 + (Y + 4) * 0.028) / TAU * 18 % 1
    b = (q < 34) & (q > 8) & (np.abs(Y - 1) < 4)
    m.fill(b & (w < 0.55), "bare_metal")
    m.fill(b & (w < 0.55) & (q > 31), "corv_gold")
    m.fill(b & (w < 0.55) & (w > 0.42), "steel2")
    m.fill(b & (w < 0.08), "white2")
    m.fill(b & (w < 0.55) & (np.abs(q - 22) < 0.5), "steel2")
    hub = (q < 9.5 - np.maximum(-Y, 0) * 0.9) & (Y > -7) & (Y < 5)
    m.fill(hub, "ad_coal")
    m.fill(hub & (np.abs(((a - f * TAU / TURB_F) / TAU - q * 0.09) % 1 - 0.5) < 0.16), "ad_white")
    return m


# ----------------------------------------------- Cinder: the crane that waters


def cascade_pool():
    """A round pool in slag brick; three beds rise out of it in steps."""
    m = Fine(132, 100, 44)
    X, Y, Z = grid(m)
    rnd = random.Random(14)
    r = np.hypot(X / 62.0, Y / 46.0)
    a = np.arctan2(Y, X)
    bricks(m, (r < 1) & (Z < 8), a * 54, Z, 2, 5, ("ad_maroon", "rusty", "umbra_black"))
    m.fill((r < 1.01) & (r > 0.93) & (Z >= 7) & (Z < 9), "steel2")
    m.fill((r < 0.93) & (Z >= 5), 0)
    m.fill((r < 0.93) & (Z >= 4) & (Z < 5), "liq_water")
    for x, y, w, h, c in ((-6, 14, 30, 34, "rusty"), (-24, -4, 20, 22, "steel2"), (14, -10, 22, 14, "rusty")):
        q = np.hypot(X - x, (Y - y) / 0.8)
        m.fill((q < w * (0.8 + 0.2 * Z / h)) & (Z < h), c)
        b = (np.arctan2((Y - y) / 0.8, X - x) * w / 7) % 1
        m.fill((q < w * (0.8 + 0.2 * Z / h) + 0.1) & (q > w * 0.7) & (Z < h) & ((b < 0.07) | (Z % 9 < 0.5)), "umbra_black")      # plates, and a rivet in the corner of each
        m.fill((q < w * (0.8 + 0.2 * Z / h) + 0.5) & (q > w * 0.7) & (Z < h) & (np.abs(b - 0.18) < 0.05) & (np.abs(Z % 9 - 1.8) < 0.5), "steel")
        m.fill((q < w + 0.8) & (Z >= h - 3) & (Z < h), "corv_gold2")
        m.fill((q < w - 3) & (Z >= h - 2), 0)
        m.fill((q < w - 3) & (Z >= h - 4) & (Z < h - 2), "ad_bark")
        for _ in range(int(w * 3)):
            t, e = rnd.uniform(0, TAU), rnd.random() ** 0.5 * (w - 4)
            tuft(m, rnd, x + e * math.cos(t), y + e * 0.8 * math.sin(t), h - 2, rnd.uniform(4, 9), 3.6)
            if rnd.random() < 0.22:
                bloom(m, x + e * math.cos(t), y + e * 0.8 * math.sin(t), h - 2, h + rnd.randint(3, 7), rnd.choice(("ad_pink", "ad_coral", "ad_lilac")))
        for k in range(int(w)):
            t = -math.pi * (k + 0.5) / int(w)
            trail(m, rnd, x + (w + 1) * math.cos(t), y + (w + 1) * 0.8 * math.sin(t), h, h - rnd.uniform(4, h * 0.8))
    studs(m, 60, 44.5, 9, 48, "bare_metal", 0.6)
    m.most = 40
    return m


def cascade_crane():
    """The smelter's old ladle crane, its jib over the beds."""
    m = Fine(112, 24, 116)
    for y in (-7, 7):
        limb(m, (44, y, 0), (44, y, 88), 2.2, 2.0, "ad_orange")
        limb(m, (32, y, 0), (36, y, 88), 2.2, 2.0, "ad_orange")
        for k in range(14):
            limb(m, (32 + (k % 2) * 12, y, k * 6.25), (44 - (k % 2) * 12, y, (k + 1) * 6.25), 0.6, 0.6, "opt_iron")
        limb(m, (46, y, 88), (-28, y * 0.5, 100), 2.0, 1.6, "ad_orange")
        limb(m, (40, y, 90), (30, y * .5, 110), 1.4, 1.2, "opt_iron")
        limb(m, (30, y * 0.5, 110), (-22, y * .5, 100), 0.8, 0.8, "steel")
        limb(m, (30, y * 0.5, 110), (48, y, 88), 0.8, 0.8, "steel")
    slab(m, 26, -11, 0, 52, 11, 6, "opt_iron2", 2)
    slab(m, 38, -9, 82, 54, 9, 96, "steel2", 2)
    m.box(40, -10, 86, 50, -8, 92, "neon_amber")
    m.box(-30, -4, 97, -20, 4, 103, "opt_iron2")
    m.box(-26, -0.7, 78, -24, 0.7, 98, "opt_iron")
    for y in (-7, 7):                                            # lattice along the jib
        for k in range(12):
            x0, x1 = 34 - k * 5, 34 - (k + 1) * 5
            f = lambda x: (y * (0.5 + 0.5 * (x + 28) / 74.0), 88 + 12 * (46 - x) / 74.0)
            up = 3 if k % 2 else 0
            limb(m, (x0, f(x0)[0], f(x0)[1] + up), (x1, f(x1)[0], f(x1)[1] + 3 - up), 0.45, 0.45, "opt_iron")
        limb(m, (34, y, 93), (-26, y * 0.5, 102.5), 0.8, 0.7, "ad_orange")
    for x in (-10, 0, 10):
        for y in (-8, 8):
            m.dot(39 + x, y, 6, "bare_metal", 0.9)
    m.fill((np.hypot(grid(m)[0] - 46, grid(m)[2] - 91) < 5) & (grid(m)[1] > 8.4) & (grid(m)[1] < 9.4), "opt_iron2")
    for z in range(70, 97, 2):                                   # the chain it hangs by
        m.dot(-25, 0, z, "steel", 0.9 if z % 4 else 0.6)
    m.most = 40
    return m


def cascade_ladle():
    """The ladle, tipped, water in it now."""
    m = Fine(40, 34, 32)
    X, Y, Z = grid(m)
    c, s = math.cos(0.42), math.sin(0.42)
    U, W = X * c + (Z - 13) * s, -X * s + (Z - 13) * c
    q = np.hypot(U, Y)
    shell = (q < 11 + W * 0.2) & (W > -9) & (W < 9)
    m.fill(shell, "rusty")
    m.fill(shell & (np.abs(W + 2) < 1.2), "corv_gold2")
    m.fill((q < 13.6) & (q > 11) & (W >= 7.4) & (W < 9.6), "corv_gold2")
    m.fill((q < 10 + W * 0.2) & (W > 4), 0)
    m.fill((q < 10 + W * 0.2) & (W > 3) & (W < 5.4), "ad_cyan")
    for y in (-13, 13):
        limb(m, (0, y, 13), (0, 0, 30), 1.0, 1.0, "steel")
    b = np.arctan2(Y, U)
    m.fill((q < 11.5 + W * 0.2) & (q > 10) & (W > -9) & (W < 7) & (np.abs(W - 3) < 0.4) & (np.sin(b * 22) > 0.3), "steel")
    m.fill(shell & (q > 10.4 + W * 0.2) & (np.abs((b / TAU * 8) % 1 - 0.5) < 0.03), "umbra_black")
    return m


def _cascade_fall(f):
    """Water from the lip to the top bed: strands that move down."""
    m = V.Model(16, 12, 52)
    rnd = random.Random(4)
    for k in range(15):
        x, y, ph = rnd.uniform(-4, 4), rnd.uniform(-3, 3), rnd.randint(0, 11)
        for z in range(50):
            if (z + ph + f * 3) % 12 < 8:
                w = 1 + (50 - z) * 0.02
                m.box(x * w, y * w, z, x * w + 1, y * w + 1, z + 1, ("ad_cyan", "ad_sky", "ad_ice")[k % 3])
    return m


# ------------------------------------------- Ironwake: the ship on iron waves

LONG_F = 9


def longship_case():
    """A long case of clan iron, open along the top, a wheel at one end."""
    m = Fine(132, 60, 40)
    X, Y, Z = grid(m)
    slab(m, -60, -26, 0, 60, 26, 5, "opt_iron2", 4)
    slab(m, -55, -20, 5, 55, 20, 24, "rusty", 3)
    m.fill((np.abs(X) < 55) & (np.abs(Y) < 20) & (Z >= 5) & (Z < 24) & (X % 22 < 0.5), "opt_iron")
    m.fill((np.abs(X) < 55.6) & (np.abs(Y) < 20.6) & (Z >= 21) & (Z < 25) & ((np.abs(X) > 53) | (np.abs(Y) > 18)), "corv_gold2")
    m.fill((np.abs(X) < 53) & (np.abs(Y) < 18) & (Z >= 14), 0)
    m.fill((np.abs(X) < 53) & (np.abs(Y) < 18) & (Z >= 13) & (Z < 14), "umbra_black")
    for k in range(5):                                           # knots cut in the front, lit behind
        x = -44 + k * 22
        q = np.hypot(X - x, Z - 13)
        m.fill((Y < -19) & (Y > -21.5) & (q < 6), "wood_warm2")
        m.fill((Y < -19) & (Y > -21.5) & (q < 4), "umbra_black")
        m.fill((Y < -19) & (Y > -21.5) & ((q < 1.6) | ((q < 4) & (np.abs(X - x) < 0.6))), "ad_orange")
    front = (np.abs(X) < 55) & (np.abs(Y) > 19) & (np.abs(Y) < 20.1) & (Z >= 5) & (Z < 21) & (m.g == V.M["rusty"])
    m.fill(front & (Z % 5 < 0.5), "umbra_black")                 # planks of iron, a nail each side of the joint
    m.fill(front & (np.abs(X % 22 - 2.2) < 0.5) & (np.abs(Z % 5 - 2.7) < 0.5), "steel")
    m.fill(front & (np.abs(X % 22 - 19.8) < 0.5) & (np.abs(Z % 5 - 2.7) < 0.5), "steel")
    for x in range(-52, 53, 8):
        for y in (-19.5, 19.5):
            m.dot(x, y, 25, "corv_gold", 0.6)
    for x in range(-56, 57, 14):
        m.dot(x, -23.5, 5, "bare_metal", 0.8)
    return m


def _long_wave(k):
    """One plate of the sea: riveted steel cut in waves, foam welded on."""
    m = Fine(150, 4, 34)
    X, Y, Z = grid(m)
    top = 17 - k * 2.5 + 5.5 * np.sin(X * TAU / 36.0) + 1.6 * np.sin(X * TAU / 18.0 + 1)
    c = ("ad_navy", "ad_blue", "ad_teal")[k]
    m.fill((np.abs(Y) < 1) & (Z < top), c)
    m.fill((np.abs(Y) < 1.6) & (Z < top) & (Z > top - 2.4), ("ad_sky", "ad_cyan", "ad_ice")[k])
    m.fill((np.abs(Y) < 1.4) & (X % 9 < 0.8) & (np.abs(Z % 7 - 2) < 0.4) & (Z < top - 3), "steel")
    m.fill((np.abs(Y) < 1.2) & (np.abs(Z - top + 5 + 0.6 * np.sin(X * 0.9)) < 0.4) & (X % 14 < 9), ("ad_blue", "ad_sky", "ad_cyan")[k])      # a second line of swell under the foam
    m.fill((np.abs(Y) < 1.8) & (Z < top + 0.3) & (Z > top - 1.0) & (np.sin(X * 2.1 + k) > 0.2), "ad_white")
    return m


def _longship(f):
    """The ship at one of nine leans: lapped planks, shields, a striped
    sail, a beak at each end."""
    m = Fine(92, 26, 78)
    X, Y, Z = grid(m)
    t = (f - (LONG_F - 1) / 2) * 0.045
    c, s = math.cos(t), math.sin(t)
    U, W = X * c + (Z - 16) * s, -X * s + (Z - 16) * c
    keel = -8 + (U / 36.0) ** 2 * 13
    rail = 3 + (U / 36.0) ** 4 * 14
    half = 9 * np.sqrt(np.clip(1 - (U / 38.0) ** 2, 0, 1)) + 0.8
    hull = (np.abs(U) < 38) & (W > keel) & (W < rail) & (np.abs(Y) < half * np.clip((W - keel) / 7 + 0.3, 0, 1))
    m.fill(hull, "wood_warm")
    m.fill(hull & ((W - keel) % 2.4 < 0.5), "wood_warm2")
    m.fill(hull & (W > rail - 1.6), "corv_gold2")
    m.fill((np.abs(U) < 30) & (W > keel + 5) & (W >= 1) & (np.abs(Y) < half - 2), 0)
    for e in (-1, 1):
        q = np.hypot(U - e * 34, W - 18)
        m.fill((np.abs(q - 6) < 1.8) & (np.abs(Y) < 1.6) & ((U - e * 34) * e > -3), "wood_warm2")
        m.fill((np.hypot(U - e * 32, W - 25) < 2.6) & (np.abs(Y) < 1.8), "corv_gold")
    for k in range(7):
        u = -21 + k * 7
        q = np.hypot(U - u, W - 2)
        m.fill((q < 3.4) & (Y < -half + 1.5) & (Y > -half - 1.5), ("ad_red", "ad_cream", "ad_teal")[k % 3])
        m.fill((q < 1.2) & (Y < -half + 1.5) & (Y > -half - 2), "corv_gold")
    m.fill((np.abs(U) < 1) & (np.abs(Y) < 1) & (W > 0) & (W < 55), "wood_warm2")
    m.fill((np.abs(W - 51) < 1) & (np.abs(U) < 22) & (np.abs(Y) < 1), "wood_warm2")
    belly = 3.4 * np.sin(np.clip((W - 18) / 32.0, 0, 1) * math.pi)
    sail = (W > 18) & (W < 51) & (np.abs(U) < 20 + (51 - W) * 0.08) & (np.abs(Y + 1.5 + belly) < 0.9)
    m.fill(sail, "ad_cream")
    m.fill(sail & (np.floor((U + 100) / 5) % 2 == 0), "ad_red")
    m.fill((np.abs(U) < 20) & (W >= 0.5) & (W < 1.2) & (np.abs(Y) < half - 2) & (U % 5 < 1.4), "wood_warm2")      # benches
    for u0, w0 in ((-33, 6), (33, 6), (-12, 3), (12, 3)):        # rigging
        for y in ((-0.8, 0.8) if abs(u0) == 33 else (-7, 7)):
            a, b = (u0, w0), (0, 54)
            limb(m, (a[0] * c - a[1] * s, y, 16 + a[0] * s + a[1] * c), (b[0] * c - b[1] * s, 0, 16 + b[0] * s + b[1] * c), 0.3, 0.3, "ad_sand")
    m.fill(sail & (np.abs((W - 18) % 8) < 0.4), "ad_sand")       # its reef lines
    m.fill((np.hypot(U, W - 35) < 6) & (np.hypot(U, W - 35) > 4.6) & sail, "ad_coal")
    m.fill((np.abs(np.hypot(U, W - 35)) < 2) & sail, "ad_coal")
    return m


def longship_crank():
    """The wheel on the end of the case (spun by yaw it would lie flat, so it
    stands and only its light moves)."""
    m = Fine(10, 30, 32)
    X, Y, Z = grid(m)
    q, a = np.hypot(Y, Z - 15), np.arctan2(Z - 15, Y)
    m.fill((q < 12.5 + 1.8 * (np.sin(a * 12) > 0)) & (q > 9) & (np.abs(X) < 2), "corv_gold2")
    m.fill((q < 10) & (np.abs(np.sin(a * 2)) * q < 1.5) & (np.abs(X) < 1.4), "steel2")
    m.fill((q < 3) & (np.abs(X) < 3), "steel")
    m.fill((np.abs(q - 7) < 1.1) & (np.abs(np.sin(a * 2)) < 0.12) & (np.abs(X) < 1.6), "corv_gold")
    m.fill((q < 1.4) & (np.abs(X) < 3.5), "corv_gold")
    return m


# ---------------------------------------- Foundry: the ship that gets printed

PRINT_F = 9


def printer_table():
    """A round of clean steel with a lit bed, and a hoop over it that the
    head runs along."""
    m = Fine(118, 92, 96)
    X, Y, Z = grid(m)
    r = np.hypot(X / 55.0, Y / 42.0)
    a = np.arctan2(Y / 42.0, X / 55.0)
    m.fill((r < 1) & (Z < 6), "steel2")
    m.fill((r < 1) & (r > 0.95) & (Z >= 5) & (Z < 6.5), "opt_iron2")
    m.fill((r < 0.985) & (r > 0.965) & (Z >= 6) & (Z < 6.5), "ad_orange")
    m.fill((r < 0.95) & (r > 0.86) & (Z >= 5) & (Z < 6) & (np.floor(a / TAU * 40) % 2 == 0), "ad_coal")
    m.fill((r < 0.74) & (Z < 16), "opt_iron")
    m.fill((r < 0.745) & (Z >= 9) & (Z < 11), "neon_amber")
    m.fill((r < 0.76) & (Z >= 14) & (Z < 17), "bare_metal")
    m.fill((r < 0.7) & (Z >= 16), 0)
    m.fill((r < 0.7) & (Z >= 15) & (Z < 16), "ad_night")
    m.fill((r < 0.7) & (Z >= 15) & (Z < 16) & ((X % 8 < 0.5) | (Y % 8 < 0.5)), "ad_teal")
    q = np.hypot(X, (Z - 16) * 0.72)
    m.fill((np.abs(q - 50) < 2.6) & (np.abs(Y - 24) < 3) & (Z > 4), "bare_metal")
    m.fill((np.abs(q - 50) < 1.0) & (np.abs(Y - 20.6) < 1) & (Z > 8), "ad_orange")
    for s in (-1, 1):
        m.box(s * 50 - 6, 17, 4, s * 50 + 6, 31, 12, "opt_iron2")
    joints(m, (r < 1) & (r > 0.98) & (Z < 6), 55, 42, 36)
    m.fill((r < 0.745) & (r > 0.72) & (Z >= 9) & (Z < 11) & ((a / TAU * 48) % 1 < 0.25), "umbra_black")      # the light comes in windows
    m.fill((r < 0.76) & (r > 0.71) & (Z >= 16.5) & (Z < 17) & ((a / TAU * 90) % 1 < 0.2), "umbra_black")
    m.fill((r < 0.7) & (Z >= 15.5) & (Z < 16) & ((X % 2 < 0.4) & (Y % 2 < 0.4)), "ad_teal")
    hoop = np.arctan2((Z - 16) * 0.72, X)
    m.fill((np.abs(q - 50) < 2.7) & (np.abs(Y - 24) < 3.1) & (Z > 12) & (np.abs((hoop / TAU * 28) % 1 - 0.5) < 0.04), "opt_iron2")
    m.fill((np.abs(q - 50) < 1.6) & (Y < 21.4) & (Y > 20) & (Z > 14) & ((hoop / TAU * 160) % 1 < 0.4), "opt_iron")      # the rack the head climbs along
    for s in (-1, 1):
        for x in (-4.5, 4.5):
            for y in (19, 29):
                m.dot(s * 50 + x, y, 12, "bare_metal", 0.8)
    m.most = 40
    return m


def _printer_ship(f):
    """A courier ship, nose to the left, as far up as it has been printed."""
    m = Fine(76, 46, 40)
    X, Y, Z = grid(m)
    u = (X + 32) / 64.0
    w = 11 * np.clip(u * 2.6, 0, 1) ** 0.6 * np.clip((1.06 - u) * 5, 0.5, 1)
    h = 9 * np.clip(u * 2.2, 0, 1) ** 0.7
    body = (u > 0) & (u < 1) & ((Y / np.maximum(w, .1)) ** 2 + ((Z - 11) / np.maximum(h, .1)) ** 2 < 1)
    m.fill(body, "ad_silver")
    m.fill(body & (np.abs(Z - 11) < 1.6), "ad_red")
    m.fill(body & (X % 10 < 0.5), "ad_grey")
    wing = (X > 4) & (X < 28) & (np.abs(Y) < 8 + (X - 4) * 0.55) & (Z >= 8) & (Z < 11)
    m.fill(wing, "ad_coal")
    m.fill(wing & (np.abs(Y) > 6 + (X - 4) * 0.55), "ad_red")
    m.fill(body & (X < -8) & (X > -18) & (Z > 14), "neon_cyan")
    m.fill((X > 16) & (X < 28 + (Z - 18) * 0.3) & (np.abs(Y) < 1.2) & (Z >= 18) & (Z < 18 + (X - 14) * 1.1), "ad_red")
    for y in (-6, 6):
        q = np.hypot(Y - y, Z - 11)
        m.fill((X > 28) & (X < 36) & (q < 4.6), "opt_iron")
        m.fill((X > 34.5) & (X < 36) & (q < 3), "neon_cyan")
    m.fill(body & (X % 5 < 0.5) & (Z > 13), "ter_conc")
    m.fill(body & (np.abs(X + 13) < 5.6) & (Z > 13.6) & ((np.abs(Y) < 0.4) | (np.abs(np.abs(X + 13) - 5.2) < 0.4)), "ad_coal")
    m.fill(wing & (X % 6 < 0.5), "ad_grey")
    m.fill(wing & (np.abs(X - 24) < 0.4), "umbra_black")
    for y in (-6, 6):
        m.fill((X > 28) & (X < 36) & (np.hypot(Y - y, Z - 11) < 4.9) & (np.hypot(Y - y, Z - 11) > 4) & (X % 2 < 0.7), "copper")
    top = 2 + f * 38.0 / (PRINT_F - 1)
    m.g[np.broadcast_to(Z >= top, m.g.shape)] = 0
    if f < PRINT_F - 1:                                          # the layer it is laying glows
        m.fill((m.g > 0) & (Z >= top - 1.2), "fire_orange")
    return m


def printer_head():
    m = Fine(20, 34, 22)
    m.box(-6, -6, 9, 6, 6, 18, "ad_orange")
    m.box(-6.5, -6.5, 12, 6.5, 6.5, 13.5, "opt_iron2")
    m.box(-2, 4, 13, 2, 15, 16, "bare_metal")
    limb(m, (0, 0, 9), (0, 0, 3), 3.0, 1.2, "bare_metal")
    m.box(-1, -1, 0, 1, 1, 3, "fire_yellow")
    for z in (10, 14.5, 16.5):
        m.box(-4.5, -6.3, z, 4.5, -5.8, z + 0.6, "umbra_black")
    for x in (-5, 5):
        for z in (10, 17):
            m.dot(x, -6, z, "bare_metal", 0.6)
    m.sag((3, 5, 17), (3, 15, 20), 3, 0.6, "umbra_black")
    m.sag((-3, 5, 17), (-3, 15, 20), 4, 0.6, "copper")
    return m


# ---------------------------------------------- the Vharr's: grown, not built


def _nest(sx, sy, sz, fine=True):
    m = Fine(sx, sy, sz) if fine else V.Model(sx, sy, sz)
    m.book = "nest"
    return m


def _grown_foot(m, rx, ry, h, seed):
    """A round of shell the floor has grown, ridged, a resin light in it."""
    X, Y, Z = grid(m)
    n = noise(m, 6, seed)
    a = np.arctan2(Y / ry, X / rx)
    r = np.hypot(X / rx, Y / ry) + 0.05 * np.sin(a * 9 + seed) + (n - 0.5) * 0.05
    m.fill((r < 1 - 0.16 * Z / h) & (Z < h), "vn_shell2")
    m.fill((r < 1 - 0.16 * Z / h) & (Z < h) & (np.abs(np.sin(a * 13 + r * 5 + n * 3)) < 0.14), "vn_edge")
    m.fill((r < 0.99) & (Z >= h - 1) & (Z < h) & (n > 0.6), "vn_flesh")
    m.fill((r < 1 - 0.16 * Z / h) & (r > 0.72) & (Z >= h - 1) & (Z < h) & (np.abs(np.sin(a * 4.5 + r * 9 + n * 2)) < 0.06), "vn_resin3")
    f = noise(m, 1.6, seed + 40)
    m.fill((m.g == V.M["vn_shell2"]) & (Z < h) & (f > 0.7), "vn_shell")                               # pores
    m.fill((m.g == V.M["vn_flesh"]) & (f > 0.6), "vn_flesh2")
    m.fill((r < 1.0) & (r > 0.93) & (Z < 2) & (np.abs(np.sin(a * 40)) < 0.4), "vn_edge")
    rnd = random.Random(seed)
    for _ in range(24):                                          # little spurs along its edge
        t = rnd.uniform(0, TAU)
        x, y = rx * 0.86 * math.cos(t), ry * 0.86 * math.sin(t)
        limb(m, (x, y, h * 0.4), (x * 1.07, y * 1.07, h + rnd.uniform(0, 3)), 1.3, 0.4, "vn_edge")
    return r


COMB = [(c, r) for c in range(-4, 5) for r in range(9 - abs(c) // 2) if not (abs(c) == 4 and r in (0, 6)) and (c, r) not in ((-3, 0), (3, 0))]


def comb_at(c, r):
    return c * 10.4, 11 + (r + (0.5 if c % 2 else 0) + abs(c) * 0.35) * 9.6


def _hexagon(X, Z, x, z, size):
    dx, dz = np.abs(X - x), np.abs(Z - z)
    return np.maximum(dz, dz * 0.5 + dx * 0.866) < size


def comb_wall():
    """A comb as tall as a house, stood on its edge, cells cut deep."""
    m = _nest(118, 66, 116)
    _grown_foot(m, 55, 30, 9, 3)
    X, Y, Z = grid(m)
    n = noise(m, 5, 9)
    for c, r in COMB:
        x, z = comb_at(c, r)
        m.fill(_hexagon(X, Z, x, z + 2, 6.6) & (np.abs(Y) < 8 + 2 * n), "vn_resin2")
    m.fill((m.g > 0) & (Z >= 9) & (np.abs(Y) < 11) & (n > 0.62), "vn_resin")
    for c, r in COMB:
        x, z = comb_at(c, r)
        m.fill(_hexagon(X, Z, x, z + 2, 4.3) & (Y < -3), 0)
        m.fill(_hexagon(X, Z, x, z + 2, 4.3) & (Y >= -3) & (Y < -1), "vn_char")
    for s in (-1, 1):
        limb(m, (s * 40, 2, 5), (s * 47, 0, 38), 6, 4, "vn_shell2")
        limb(m, (s * 47, 0, 38), (s * 40, 0, 62), 4, 1.6, "vn_edge")
    for c, r in COMB:                                            # a lip of wax to each cell, a drop in some
        x, z = comb_at(c, r)
        lip = _hexagon(X, Z, x, z + 2, 5.0) & ~_hexagon(X, Z, x, z + 2, 4.3)
        m.fill(lip & (Y < -6) & (m.g > 0), "vn_resin")
        m.fill(_hexagon(X, Z, x, z + 2, 4.3) & ~_hexagon(X, Z, x, z + 2, 3.6) & (Y > -4.5) & (Y < -1), "vn_resin2")
        if (c * 5 + r * 3) % 7 == 0:
            limb(m, (x + 1, -8, z - 3), (x + 1, -8.4, z - 8), 0.8, 0.4, "vn_resin3")
            m.dot(x + 1, -8.6, z - 8.4, "vn_resin3", 0.9)
    m.most = 40
    return m


def comb_lit():
    """What fills a cell when its turn comes."""
    m = _nest(12, 6, 12)
    X, Y, Z = grid(m)
    m.fill(_hexagon(X, Z, 0, 5, 4.2) & (np.abs(Y) < 2), "vn_resin3")
    m.fill(_hexagon(X, Z, 0, 5, 2.8) & (np.abs(Y) < 2), "vn_acid")
    m.fill(_hexagon(X, Z, 0, 5, 4.2) & ~_hexagon(X, Z, 0, 5, 3.7) & (np.abs(Y) < 2.1), "vn_resin")
    return m


LOOM_F = 6


def loom_frame():
    """Two grown horns bent toward each other, spools at their feet, threads
    strung up between."""
    m = _nest(124, 62, 104)
    _grown_foot(m, 58, 28, 8, 5)
    for s in (-1, 1):
        p = (s * 47, 0, 4)
        for k in range(1, 15):
            t = k / 14.0
            q = (s * (47 + 6 * math.sin(t * 3.0) - 21 * t ** 3), 0, 4 + 92 * t)
            limb(m, p, q, 6.4 - 4.0 * t, 6.2 - 4.0 * t, "vn_shell2" if k % 3 else "vn_edge")
            p = q
        m.ellipsoid(p, (2.6, 2.6, 2.6), "vn_vat2")
        for k in range(3):
            x = s * (24 + k * 9)
            m.cylinder((x, -20, 12), 3.6, 9, "z", ("vn_vat", "vn_resin3", "vn_heart3")[k])
            m.cylinder((x, -20, 8), 4.4, 1.4, "z", "vn_bone2")
            m.cylinder((x, -20, 17), 4.4, 1.4, "z", "vn_bone2")
    limb(m, (-40, 0, 86), (40, 0, 86), 2.6, 2.6, "vn_bone")
    limb(m, (-43, 0, 16), (43, 0, 16), 3.0, 3.0, "vn_bone")
    for k in range(58):
        x = -34 + k * 1.2
        m.box(x, -0.3, 17, x + 0.4, 0.3, 86, "vn_tendon")
    for s in (-1, 1):
        for k in range(1, 12):                                   # rings of growth on the horns, a thorn on every third
            t = k / 12.0
            p = (s * (47 + 6 * math.sin(t * 3.0) - 21 * t ** 3), 0, 4 + 92 * t)
            m.cylinder((p[0], 0, p[2]), 6.9 - 4 * t, 0.8, "z", "vn_edge")
            if k % 3 == 1:
                limb(m, (p[0] + s * 4, 0, p[2]), (p[0] + s * (10 - 4 * t), 0, p[2] + 4), 1.5, 0.3, "vn_edge")
        for k in range(3):                                       # thread wound on the spools
            x = s * (24 + k * 9)
            for z in range(4):
                m.cylinder((x, -20, 9.8 + z * 2), 3.9, 0.6, "z", ("vn_vat2", "vn_resin", "vn_heart")[k])
            m.sag((x, -20, 18.5), (s * (20 + k * 5), -1, 84), 6, 0.3, ("vn_vat2", "vn_resin3", "vn_heart3")[k])
    for k in range(-13, 14):                                     # lashings along the beams
        for z, r in ((86, 3.0), (16, 3.4)):
            limb(m, (k * 3, 0, z), (k * 3 + 0.7, 0, z), r, r, "vn_bone2")
    m.most = 40
    return m


def _loom_cloth(f):
    """The cloth so far, its pattern a row further on each picture."""
    m = _nest(76, 6, 58)
    X, Y, Z = grid(m)
    k = np.abs(Y) < 1.4
    m.fill(k & (np.abs(X) < 35) & (Z < 52), "vn_vat")
    z = (Z + f * 24.0 / LOOM_F) % 24
    d = np.abs(np.abs((X + 100 * 14) % 28 - 14) - z * 14 / 24.0 * 1.0)
    m.fill(k & (np.abs(X) < 35) & (Z < 52) & (d < 2.2), "vn_vat2")
    m.fill(k & (np.abs(X) < 35) & (Z < 52) & (np.abs(z - 12) + np.abs((X + 1400) % 28 - 14) < 5), "vn_resin3")
    m.fill(k & (np.abs(X) < 35) & (Z < 52) & (np.abs(z - 12) + np.abs((X + 1400) % 28 - 14) < 2.4), "vn_heart3")
    m.fill(k & (np.abs(np.abs(X) - 34) < 1.6) & (Z < 52), "vn_heart")
    m.fill((np.abs(Y) < 2) & (np.abs(X) < 35) & (Z >= 51) & (Z < 53), "vn_resin3")
    on = k & (np.abs(X) < 32.4) & (Z < 51)
    for u in (4.4, 7.4):                                         # two finer lines that follow the big wave
        m.fill(on & (np.abs(d - u) < 0.4), "vn_heart3" if u < 5 else "vn_vat2")
    m.fill(on & (Y < -0.8) & ((np.floor(X * 2) + np.floor((Z + f * 24.0 / LOOM_F) * 2)) % 6 == 0) & (d > 8.5), "vn_vat2")
    m.fill((np.abs(Y) < 1) & (np.abs(X) < 34) & (Z < 1.5) & (X % 1.4 < 0.7), 0)      # a fringe
    return m


def loom_shuttle():
    m = _nest(18, 8, 8)
    m.ellipsoid((0, 0, 3), (7, 2.6, 2.6), "vn_bone")
    m.ellipsoid((0, -1.4, 3), (3, 2, 1.8), "vn_vat2")
    limb(m, (-3, -2.4, 3), (3, -2.4, 3), 0.7, 0.7, "vn_heart3")
    return m


def _geode(s):
    """Half of a split stone: rough shell outside, bands, then crystal."""
    m = _nest(62, 66, 84)
    X, Y, Z = grid(m)
    n = noise(m, 7, 20 + s)
    f = noise(m, 3, 30 + s)
    U = X * s
    q = np.sqrt(((U + 24) / 46.0) ** 2 + (Y / 29.0) ** 2 + ((Z - 36) / 41.0) ** 2) + (n - 0.5) * 0.14
    half = (q < 1) & (U > -20 + 3 * np.sin(Z * 0.22))
    m.fill(half, "vn_shell2")
    m.fill(half & (f > 0.62), "vn_edge")
    m.fill(half & (q < 0.9), "vn_bone2")
    m.fill(half & (np.abs(q - 0.88) < 0.008), "vn_bone")
    m.fill(half & (q < 0.86), "vn_vat")
    m.fill(half & (q < 0.82) & (q > 0.8), "vn_vat2")
    m.fill((q < 0.72) & (U < 60), 0)
    rnd = random.Random(60 + s)
    for _ in range(190):                                          # points of crystal growing in from the wall
        t, e = rnd.uniform(-1.3, 1.3), rnd.uniform(-1.2, 1.2)
        d = np.array([math.cos(t) * math.cos(e), math.sin(t) * math.cos(e), math.sin(e)])
        p0 = np.array([-24, 0, 36]) + d * np.array([46, 29, 41]) * 0.78
        p1 = p0 - d * rnd.uniform(4, 15)
        if p0[0] < -18:
            continue
        limb(m, (p0[0] * s, p0[1], p0[2]), (p1[0] * s, p1[1], p1[2]), 2.0, 0.5, rnd.choice(("vn_vat", "vn_vat", "vn_vat2")))
    m.g[np.broadcast_to(Z < 1, m.g.shape)] = 0
    m.fill(half & (q > 0.93) & (np.abs(n - 0.5) < 0.012), "vn_char")      # cracks in the shell
    return m


def geode_foot():
    m = _nest(128, 84, 10)
    _grown_foot(m, 60, 38, 7, 11)
    rnd = random.Random(9)
    for _ in range(60):
        x, y = rnd.uniform(-44, 44), rnd.uniform(-28, -14)
        limb(m, (x, y, 6), (x + rnd.uniform(-2, 2), y, 9), 1.2, 0.6, "vn_vat2")
    return m


def geode_left():
    return _geode(-1)


def geode_right():
    return _geode(1)


def geode_heart():
    """The long crystal that hangs between the halves."""
    m = _nest(24, 24, 50)
    X, Y, Z = grid(m)
    a = np.round(np.arctan2(Y, X) / (TAU / 6)) * TAU / 6
    d = X * np.cos(a) + Y * np.sin(a)
    w = np.clip(np.minimum(Z / 14.0, (48 - Z) / 20.0), 0, 1) * 9
    m.fill(d < w, "vn_vat2")
    m.fill((d < w) & (np.round(np.arctan2(Y, X) / (TAU / 6)) % 2 == 0), "vn_vat")
    e = np.abs(((np.arctan2(Y, X) / (TAU / 6)) + 0.5) % 1 - 0.5)
    m.fill((d < w) & (d > w - 0.8) & (e > 0.44), "vn_bone")      # a bright line where two faces meet
    return m


HONEY_F = 4


def honey_bowls():
    """Three shells, one over another on a twisted stalk, brimming."""
    m = _nest(124, 96, 104)
    X, Y, Z = grid(m)
    r = _grown_foot(m, 58, 44, 8, 17)
    m.fill((r < 0.66) & (Z >= 6), 0)
    m.fill((r < 0.66) & (Z >= 5) & (Z < 6), "vn_resin")
    m.fill((r < 0.66) & (Z >= 5) & (Z < 6) & (np.abs(np.sin(r * 16)) < 0.2), "vn_resin3")
    for k in range(40):
        t = k / 39.0
        for j in range(3):
            a = t * 5 + j * TAU / 3
            m.ellipsoid((5 * math.cos(a), 5 * math.sin(a), 5 + 80 * t), (4.4 - 2 * t, 4.4 - 2 * t, 2.4), "vn_bone2" if j else "vn_edge")
    for z, R in ((28, 35), (56, 25), (81, 15)):
        q = np.hypot(X, Y / 0.8)
        a = np.arctan2(Y, X)
        rim = R * (1 + 0.05 * np.sin(a * 8))
        h = (Z - z) / 9.0
        m.fill((q < rim * np.sqrt(np.clip(h, 0, 1))) & (h > 0) & (h < 1), "vn_shell2")
        m.fill((q < rim * np.sqrt(np.clip(h, 0, 1))) & (h > 0) & (h < 1) & (np.abs(np.sin(a * 16 + h * 2)) < 0.22), "vn_edge")
        m.fill((np.abs(q - rim) < 1.6) & (Z >= z + 7) & (Z < z + 10), "vn_bone")
        m.fill((q < rim * 0.74) & (Z >= z + 7) & (Z < z + 9), "vn_resin")
        m.fill((q < rim * 0.74) & (Z >= z + 8) & (Z < z + 9) & (np.abs(np.sin(q * 0.35 + a)) < 0.2), "vn_resin3")
    m.ellipsoid((0, 0, 93), (4, 4, 6), "vn_acid")
    for z, R in ((28, 35), (56, 25), (81, 15)):
        q = np.hypot(X, Y / 0.8)
        a = np.arctan2(Y, X)
        rim = R * (1 + 0.05 * np.sin(a * 8))
        m.fill((np.abs(q - rim) < 1.2) & (Z >= z + 9.5) & (Z < z + 10) & (np.sin(a * 48) > 0.5), "vn_bone2")      # teeth of the lip
        m.fill((np.abs(q - rim * 0.76) < 0.6) & (Z >= z + 8.5) & (Z < z + 9), "vn_resin3")
        for k in range(14):                                      # beads hanging under it
            t = k * TAU / 14 + z
            limb(m, (R * 0.9 * math.cos(t), R * 0.72 * math.sin(t), z + 6), (R * 0.9 * math.cos(t), R * 0.72 * math.sin(t), z + 2 - k % 3), 0.8, 0.4, "vn_resin3")
    m.most = 40
    return m


def _honey_fall(f):
    """The strands that run from lip to lip, thick and slow."""
    m = _nest(100, 82, 94, False)
    rnd = random.Random(13)
    for z1, z0, R, n in ((36, 6, 36, 5), (64, 37, 26, 3), (89, 65, 16, 2)):
        for k in range(n):
            a = -math.pi * (k + 0.5) / n + rnd.uniform(-0.12, 0.12)
            x, y = R * math.cos(a), R * 0.8 * math.sin(a)
            ph = rnd.random()
            for z in range(z0, z1):
                w = 0.8 + 1.1 * max(0.0, math.sin((z / 15.0 + ph + f / HONEY_F) * TAU)) ** 3
                m.box(x - w, y - w, z, x + w, y + w, z + 1, "vn_resin3" if w > 1.5 else "vn_resin")
    return m


NAUT_N = 11


def _naut(k):
    """Middle and size of the k-th chamber of the shell, from the mouth in."""
    t = -0.35 + k * 0.52
    R = 35 * math.exp(-0.17 * t)
    return 2 + R * math.cos(t) * 0.98, 47 + R * math.sin(t), R * 0.42


def nautilus_shell():
    """A great coiled shell, stood up and sawn through, every chamber open."""
    m = _nest(124, 66, 104)
    _grown_foot(m, 56, 30, 9, 23)
    X, Y, Z = grid(m)
    n = noise(m, 4, 2)
    for y in (-10, 10):
        limb(m, (-26, y * 1.6, 6), (-18, y * 0.6, 26), 5, 3, "vn_edge")
        limb(m, (26, y * 1.6, 6), (20, y * 0.6, 26), 5, 3, "vn_edge")
    ch = [_naut(k * 0.5) for k in range(NAUT_N * 2)]
    for i, (x, z, w) in enumerate(ch):                           # outside first, then hollowed
        q = np.hypot(X - x, Z - z)
        m.fill((q < w + 2.6) & (np.abs(Y) < 4 + w * 0.55), "vn_bone")
        m.fill((q < w + 2.7) & (q > w) & (np.abs(Y) < 4 + w * 0.55) & (n > 0.68), "vn_tendon2")
        m.fill((q < w + 2.7) & (q > w - 1) & (np.abs(Y) < 4.2 + w * 0.55) & (i % 4 == 0) & (np.abs(Y) > 1), "vn_flesh3")
    for x, z, w in ch:
        q = np.hypot(X - x, Z - z)
        m.fill((q < w - 0.6) & (Y < 1), 0)
    for x, z, w in ch:
        q = np.hypot(X - x, Z - z)
        m.fill((q < w - 0.6) & (Y >= 0) & (Y < 2), "vn_vat")
    for k in range(NAUT_N):                                      # a wall between one chamber and the next
        x0, z0, w0 = _naut(k + 0.5)
        t = -0.35 + (k + 0.5) * 0.52
        d = -(X - x0) * math.sin(t) + (Z - z0) * math.cos(t)
        e = (X - x0) * math.cos(t) + (Z - z0) * math.sin(t)
        m.fill((np.abs(d - 0.05 * (w0 * w0 - e * e) / max(w0, 1)) < 0.9) & (np.abs(e) < w0) & (Y > -4) & (Y < 1), "vn_bone")
    for i, (x, z, w) in enumerate(ch):                           # growth lines over the outside, thin and close
        q = np.hypot(X - x, Z - z)
        t = np.arctan2(Z - 47, X - 2)
        m.fill((q < w + 2.7) & (q > w + 1.4) & (np.abs(Y) > 1) & (m.g == V.M["vn_bone"]) & ((t * 26 / TAU + np.abs(Y) * 0.05) % 1 < 0.12), "vn_tendon2")
    m.fill((m.g == V.M["vn_vat"]) & (noise(m, 1.6, 7) > 0.66), "vn_vat2")
    m.most = 40
    return m


def _naut_lit(k):
    x, z, w = _naut(k)
    m = _nest(int(w * 2) + 6, 4, int(w * 2) + 6)
    X, Y, Z = grid(m)
    q = np.hypot(X, Z - w)
    m.fill((q < w * 0.72) & (np.abs(Y) < 1), "vn_vat2")
    m.fill((q < w * 0.4) & (np.abs(Y) < 1.4), "vn_vat")
    return m


# ------------------------------------------------- Haven: the great pit lamp


def lantern_foot():
    """Sleepers and a loop of rail round a round of rock-steel; the last
    cart out of the first shaft, full of flowers."""
    m = Fine(128, 98, 34)
    X, Y, Z = grid(m)
    rnd = random.Random(19)
    r = np.hypot(X / 60.0, Y / 45.0)
    a = np.arctan2(Y / 45.0, X / 60.0)
    m.fill((r < 1) & (Z < 3), "opt_iron2")
    m.fill((r < 1) & (r > 0.96) & (Z < 5), "corv_gold2")
    m.fill((r < 0.94) & (r > 0.62) & (Z >= 3) & (Z < 3.5 + noise(m, 1.4, 3) * 1.6), "rock1")
    m.fill((r < 0.94) & (r > 0.62) & (Z >= 3) & (Z < 4.5) & (noise(m, 1.2, 4) > 0.66), "ter_conc2")
    m.fill((r < 0.94) & (r > 0.62) & (Z >= 3) & (Z < 5) & ((a / TAU * 34) % 1 < 0.42), "wood_warm2")
    for q in (0.7, 0.86):
        m.fill((np.abs(r - q) < 0.013) & (Z >= 5) & (Z < 8), "bare_metal")
    m.fill((r < 0.56) & (Z < 12), "steel2")
    m.fill((r < 0.57) & (Z >= 10) & (Z < 13), "corv_gold2")
    m.fill((r < 0.5) & (Z >= 11) & (Z < 14), "opt_iron")
    joints(m, (r < 0.56) & (r > 0.54) & (Z < 10), 33.6, 25.2, 20)
    studs(m, 32.6, 24.4, 13, 28, "corv_gold")
    joints(m, (r < 1) & (r > 0.98) & (Z < 5), 60, 45, 40)
    return m


def lantern_cart():
    m = Fine(30, 24, 26)
    rnd = random.Random(2)
    for x in (-7, 7):
        for y in (-7, 7):
            m.cylinder((x, y, 3), 3, 2, "y", "opt_iron")
    m.box(-11, -8, 4, 11, 8, 6, "opt_iron2")
    m.box(-11, -8, 6, 11, 8, 14, "rusty")
    m.box(-12, -9, 13, 12, 9, 15, "corv_gold2")
    m.box(-9, -6, 13, 9, 6, 15, "ad_bark")
    for _ in range(34):
        tuft(m, rnd, rnd.uniform(-8, 8), rnd.uniform(-5, 5), 14, rnd.uniform(3, 6), 2.6)
    for _ in range(14):
        bloom(m, rnd.uniform(-8, 8), rnd.uniform(-6, 4), 14, rnd.randint(17, 21), rnd.choice(("ad_yellow", "ad_coral", "ad_cream")))
    X, Y, Z = grid(m)
    m.fill((np.abs(X) < 11) & (np.abs(Y) < 8) & (Z > 6) & (Z < 13) & (m.g == V.M["rusty"]) & (Z % 2.4 < 0.5), "umbra_black")
    for x in (-10, 0, 10):
        for y in (-8, 8):
            m.box(x - 0.8, y - 0.5, 6, x + 0.8, y + 0.5, 13, "opt_iron2")
            for z in (8, 11):
                m.dot(x, y * 1.06, z, "bare_metal", 0.6)
    return m


def lantern_lamp():
    """A miner's flame lamp, higher than a door: brass, a glass, a gauze
    crown and a hook."""
    m = Fine(58, 58, 110)
    X, Y, Z = grid(m)
    r = np.hypot(X, Y)
    for z0, z1, R0, R1, c in ((0, 5, 25, 25, "corv_gold2"), (5, 20, 23, 21, "corv_gold"), (20, 24, 24, 24, "corv_gold2"),
                              (54, 58, 24, 24, "corv_gold2"), (58, 78, 17, 14, "steel2"), (78, 82, 20, 20, "corv_gold2"), (82, 90, 17, 5, "corv_gold")):
        R = R0 + (R1 - R0) * np.clip((Z - z0) / float(z1 - z0), 0, 1)
        m.fill((r < R) & (Z >= z0) & (Z < z1), c)
    a = np.arctan2(Y, X)
    m.fill((r < 17.2) & (r > 12) & (Z >= 58) & (Z < 78) & (Z % 1.5 < 0.8) & ((a / TAU * 60) % 1 < 0.6), "umbra_black")
    for k in range(6):
        t = (k + 0.5) * TAU / 6
        limb(m, (21.5 * math.cos(t), 21.5 * math.sin(t), 22), (21.5 * math.cos(t), 21.5 * math.sin(t), 56), 1.4, 1.4, "corv_gold2")
    m.fill((r < 12) & (Z >= 24) & (Z < 27), "opt_iron")
    q = np.hypot(X, Z - 98)
    m.fill((np.abs(q - 8) < 1.6) & (np.abs(Y) < 1.6), "steel")
    m.box(-6, -24, 9, 6, -21, 16, "opt_iron")
    m.box(-4, -25, 11, 4, -23, 14, "neon_amber")
    m.fill((r < 25.4) & (r > 23.5) & (Z >= 1) & (Z < 4) & ((a / TAU * 90) % 1 < 0.4), "opt_iron2")      # knurled, to be turned by hand
    m.fill((r < 24.4) & (r > 22.5) & (Z >= 20.5) & (Z < 23.5) & ((a / TAU * 70) % 1 < 0.3), "opt_iron2")
    for z in (7.5, 17.5):
        m.fill((r < 23.4 - (z - 5) * 0.13) & (r > 20) & (np.abs(Z - z) < 0.4), "corv_gold2")
    for z, R in ((56, 24.2), (80, 20.2)):
        studs(m, R, R, z, 24, "corv_gold")
    for t in range(12):                                          # vents in the bonnet
        x, y = 12 * math.cos(t * TAU / 12), 12 * math.sin(t * TAU / 12)
        m.ellipsoid((x, y, 85.4), (1.2, 1.2, 1.2), "umbra_black")
    m.box(-6.5, -24.4, 8.5, 6.5, -23.4, 9.2, "corv_gold")
    m.most = 40
    return m


def _lantern_fire(f):
    m = V.Model(26, 26, 32)
    X, Y, Z = grid(m)
    n = F.noise3(m.g.shape, 5, 6 + f)
    for k, c in ((1.0, "fire_deep"), (0.74, "fire_orange"), (0.46, "fire_yellow")):
        r = np.hypot(X - 1.2 * np.sin(Z / 5.0 + f * TAU / 4), Y + 9 * (1 - k))     # the hot heart to the front
        h = 28 * k
        w = 9.5 * k * np.sin(np.clip((Z + 3) / (h + 4), 0, 1) * math.pi) ** 0.8 * (0.75 + 0.5 * n)
        m.fill((r < w) & (Z < h), c)
    return m


# --------------------------------------------- Crossroads: the Oruun's reeds


def reeds_pool():
    """An Oruun pool: plum stone in petals, still water, moss."""
    m = Fine(134, 100, 12)
    X, Y, Z = grid(m)
    rnd = random.Random(29)
    a = np.arctan2(Y / 47.0, X / 63.0)
    r = np.hypot(X / 63.0, Y / 47.0) / (0.93 + 0.07 * np.abs(np.cos(a * 4)))
    m.fill((r < 1) & (Z < 7), "oru_plum2")
    m.fill((r < 1) & (Z < 1), "oru_plum3")
    m.fill((r < 1) & (r > 0.95) & (Z >= 6) & (Z < 8), "corv_gold2")
    m.fill((r < 0.95) & (r > 0.86) & (Z >= 6) & (Z < 7) & (np.abs(np.sin(a * 16)) < 0.3), "oru_lilac")
    m.fill((r < 0.86) & (Z >= 4), 0)
    m.fill((r < 0.86) & (Z >= 3) & (Z < 4), "liq_water")
    for k in range(60):
        t = k * TAU / 60
        if k % 5 != 2:
            m.ellipsoid((51 * math.cos(t), 38 * math.sin(t), 4), (rnd.uniform(1.4, 3), rnd.uniform(1.2, 2.4), 2), rnd.choice(("ad_teal", "ad_pine")))
    m.fill((r < 1) & (Z >= 3) & (Z < 3.5) & (r > 0.97), "oru_lilac")
    joints(m, (r < 0.95) & (r > 0.86) & (Z >= 6), 63, 47, 40, "oru_plum3")
    for k in range(18):                                          # leaves lying on the water
        t, q = k * 2.4, 0.3 + 0.45 * ((k * 0.37) % 1)
        x, y = 63 * q * math.cos(t), 47 * q * math.sin(t)
        w = 1.8 + (k % 3) * 0.7
        g, b = np.hypot(X - x, (Y - y) / 0.85), np.arctan2(Y - y, X - x)
        m.fill((g < w) & (np.abs(b - 1 + k % 3) > 0.3) & (Z >= 4) & (Z < 4.5), "ad_green" if k % 2 else "ad_teal")
    return m


def _reed(k, lit):
    """A reed of light: a stem with a long head; its head wakes up."""
    h = (46, 60, 74)[k]
    m = Fine(14, 14, h + 8)
    p = (0, 0, 0)
    for q in range(1, 17):
        t = q / 16.0
        e = (3.5 * t * t, 0, h * t)
        limb(m, p, e, 1.2 - 0.4 * t, 1.1 - 0.4 * t, "oru_plum" if q < 7 else "oru_lilac2")
        p = e
    c = (("oru_lilac", "oru_glow"), ("oru_orchid", "neon_pink"), ("oru_lilac", "neon_violet"))[k]
    m.ellipsoid((3.0, 0, h - 7), (2.4, 2.4, 9), c[1] if lit else c[0])
    if lit:
        m.ellipsoid((3.0, -1.4, h - 7), (1.4, 1.6, 6), "ad_cream")
    limb(m, (0, 0, 2), (-4, 0, 16), 1.0, 0.6, "ad_teal")
    limb(m, (0, 0, 2), (4, 1, 20), 1.0, 0.6, "ad_green")
    X, Y, Z = grid(m)
    head = np.abs(Z - (h - 7)) < 8.6
    if not lit:                                                  # asleep: closed scales, a dim seam between them
        m.fill((m.g > 0) & head & ((Z + np.arctan2(Y, X - 3) * 0.5) % 2.2 < 0.5), "oru_plum")
    limb(m, (3.4, 0, h), (3.8, 0, h + 5), 0.5, 0.3, "oru_lilac2")
    limb(m, (0.5, 0, h * 0.3), (5, -1, h * 0.45), 0.6, 0.3, "ad_green")
    limb(m, (1, 0, h * 0.45), (-3.5, 1, h * 0.6), 0.6, 0.3, "ad_teal")
    return m


# --------------------------------------------- The Narrows: the signal lens


def lens_foot():
    """A clockwork table for it: three steps, brass gearing in the open."""
    m = Fine(116, 94, 34)
    X, Y, Z = grid(m)
    for w, h, z0, z1, c in ((55, 43, 0, 5, "steel2"), (45, 34, 5, 11, "ad_navy")):
        q = np.maximum(np.maximum(np.abs(X) / w, np.abs(Y) / h), (np.abs(X) / w + np.abs(Y) / h) / 1.5)
        m.fill((q < 1) & (Z >= z0) & (Z < z1), c)
        m.fill((q < 1) & (q > 0.95) & (Z >= z1 - 1) & (Z < z1), "corv_gold2")
    r, a = np.hypot(X, Y), np.arctan2(Y, X)
    m.fill((r < 27 + 1.8 * (np.sin(a * 48) > 0)) & (Z >= 14) & (Z < 18), "corv_gold")
    m.fill((r < 21) & (Z >= 11) & (Z < 24), "opt_iron")
    m.fill((r < 25) & (Z >= 23) & (Z < 27), "corv_gold2")
    for x, y in ((-34, -8), (34, -8)):
        q, b = np.hypot(X - x, Y - y), np.arctan2(Y - y, X - x)
        m.fill((q < 8 + 1.6 * (np.sin(b * 14) > 0)) & (Z >= 14) & (Z < 18), "copper")
        m.fill((q < 2.5) & (Z >= 11) & (Z < 21), "steel")
    q0 = np.maximum(np.maximum(np.abs(X) / 55, np.abs(Y) / 43), (np.abs(X) / 55 + np.abs(Y) / 43) / 1.5)
    m.fill((q0 < 1) & (Z < 4) & ((X % 11 < 0.4) | (Y % 11 < 0.4)), "umbra_black")
    m.fill((np.abs(r - 24.5) < 0.4) & (Z >= 17.5) & (Z < 18), "umbra_black")
    m.fill((r < 25.2) & (r > 24) & (Z >= 23.5) & (Z < 26.5) & ((a / TAU * 40) % 1 < 0.2), "umbra_black")
    for x, y in ((-34, -8), (34, -8)):
        q, b = np.hypot(X - x, Y - y), np.arctan2(Y - y, X - x)
        m.fill((q < 6.4) & (q > 3.4) & (np.abs(np.sin(b * 2.5)) > 0.35) & (Z >= 14) & (Z < 18), 0)
        m.fill((q < 6.4) & (Z >= 11) & (Z < 12), "umbra_black")
        m.dot(x, y, 21, "corv_gold", 1.2)
    return m


def lens_glass():
    """The lens: four bull's-eyes ringed with ribs of glass in a brass cage,
    a light inside."""
    m = Fine(66, 66, 92)
    X, Y, Z = grid(m)
    cz = 34
    R = 24 * np.clip(1 - np.abs((Z - cz) / 34.0) ** 5 * 0.45, 0, 1)
    d = np.maximum(np.abs(X), np.abs(Y))
    o = np.minimum(np.abs(X), np.abs(Y))
    k = np.maximum(d, (np.abs(X) + np.abs(Y)) * 0.74)
    body = (k < R) & (Z >= 2) & (Z < 67)
    q = np.hypot(o, Z - cz)
    m.fill(body, "ad_sky")
    m.fill(body & ((q / 1.7) % 2 < 0.55), "ad_ice")
    m.fill(body & (((q / 1.7) % 2 > 1.3)), "ad_blue")
    m.fill(body & (q < 7), "ad_cream")
    m.fill(body & (q < 4), "neon_amber")
    m.fill((k < R + 1.2) & (k > R - 1.5) & (Z >= 2) & (Z < 67) & (np.abs(np.abs(X) - np.abs(Y)) < 3.2), "corv_gold2")
    m.fill((k < 14) & (Z < 4), "corv_gold2")
    m.fill((k < R + 2.6) & (Z >= 62) & (Z < 66), "corv_gold2")
    m.fill((k < 23 - (Z - 66) * 1.7) & (Z >= 66) & (Z < 78), "ad_navy")
    m.fill((k < 23 - (Z - 66) * 1.7) & (Z >= 66) & (Z < 78) & (np.abs(np.abs(X) - np.abs(Y)) < 2), "corv_gold2")
    m.cylinder((0, 0, 80), 3.4, 6, "z", "corv_gold2")
    m.ellipsoid((0, 0, 85), (3.6, 3.6, 3.6), "corv_gold")
    m.fill(body & (np.abs(q - 7) < 0.5), "corv_gold2")
    m.fill((k < 23.4 - (Z - 66) * 1.7) & (Z >= 66) & (Z < 78) & (Z % 3 < 0.5), "ad_night")
    for z in range(6, 64, 7):
        for s in (-1, 1):
            for t in (-1, 1):
                rr = 24 * min(1, max(0, 1 - abs((z - cz) / 34.0) ** 5 * 0.45))
                m.dot(s * rr * 0.69, t * rr * 0.69, z, "bare_metal", 0.8)
    return m


# ------------------------------------ Abandoned Works: the toy line still runs


def toys_line():
    """A ring of belt round a drum of old machinery, a packing shed on one
    side, lamps that still work."""
    m = Fine(134, 104, 66)
    X, Y, Z = grid(m)
    n = noise(m, 4, 40)
    r = np.hypot(X / 63.0, Y / 48.0)
    a = np.arctan2(Y / 48.0, X / 63.0)
    m.fill((r < 1) & (Z < 4), "opt_iron2")
    ring = (r < 0.95) & (r > 0.62)
    m.fill(ring & (Z < 13), "rusty")
    m.fill(ring & (Z < 13) & ((a / TAU * 16) % 1 < 0.2), "opt_yellow2")
    m.fill(ring & (Z >= 12) & (Z < 14), "umbra_black")
    m.fill(ring & (Z >= 13) & (Z < 14) & ((a / TAU * 110) % 1 < 0.2), "ad_coal")
    m.fill((r < 0.96) & (r > 0.92) & (Z >= 12) & (Z < 16), "steel2")
    m.fill((r < 0.65) & (r > 0.61) & (Z >= 12) & (Z < 16), "steel2")
    m.fill((r < 0.5) & (Z < 26), "ad_teal")
    m.fill((r < 0.5) & (Z < 26) & (n > 0.62), "rusty")
    m.fill((r < 0.52) & (Z >= 23) & (Z < 27), "opt_iron")
    for k in range(5):
        x = -22 + k * 11
        m.fill((np.hypot(X - x, Z - 16) < 3.4) & (Y < -14) & (Y > -30) & (r < 0.52), "opt_iron")
        m.fill((np.hypot(X - x, Z - 16) < 2.2) & (Y < -14) & (Y > -30) & (r < 0.52), ("neon_amber", "ad_green", "neon_amber", "ad_red", "ad_coal")[k])
    m.cylinder((12, 8, 38), 5, 26, "z", "steel2")
    m.cylinder((12, 8, 50), 6.4, 3, "z", "ad_orange")
    limb(m, (-12, 6, 26), (-12, 6, 42), 3, 3, "copper")
    limb(m, (-12, 6, 42), (6, 8, 42), 3, 3, "copper")
    slab(m, 34, -14, 12, 38, 14, 42, "ad_rust", 0)               # the packing shed, over the belt on the east
    slab(m, 62, -14, 12, 66, 14, 42, "ad_rust", 0)
    m.box(34, -14, 36, 66, 14, 44, "ad_rust")
    m.box(34, -15, 38, 66, -13, 42, "ad_yellow")
    m.box(38, -14.6, 30, 62, -12, 36, "ad_coral")
    slab(m, -66, -8, 0, -59, 8, 50, "steel2", 0)                 # the press's post, on the west
    m.box(-66, -7, 46, -42, 7, 52, "steel2")
    joints(m, ring & (r > 0.93) & (Z < 12), 63, 48, 32)
    m.fill(ring & (r > 0.94) & (np.abs(Z - 2) < 0.4), "umbra_black")
    studs(m, 59.5, 45.4, 16, 60, "bare_metal", 0.5)
    drum = (r < 0.5) & (r > 0.485) & (Z < 23)
    joints(m, drum, 31.5, 24, 14)
    m.fill((r < 0.5) & (Z >= 25) & (Z < 27) & ((X % 7 < 0.4) | (Y % 7 < 0.4)), "umbra_black")
    for k in range(5):                                           # needles and a rim on the gauges
        x = -22 + k * 11
        q = np.hypot(X - x, Z - 16)
        m.fill((np.abs(q - 3) < 0.4) & (Y < -14) & (r < 0.53), "corv_gold2")
        m.fill((q < 2) & (np.abs((X - x) - (Z - 16) * (k - 2) * 0.5) < 0.35) & (Z > 16) & (Y < -14) & (r < 0.51), "umbra_black")
    for x in range(35, 66, 3):                                   # the shed: tin sheet, a sign, a stripe curtain
        m.box(x, -14, 43.6, x + 0.5, 14, 44.4, "ad_maroon")
    m.fill((X > 38) & (X < 62) & (Y < -11.8) & (Y > -14.8) & (Z > 30) & (Z < 36) & (X % 3 < 0.5), "ad_maroon")
    m.fill((X > 38) & (X < 62) & (np.abs(Z - 40) < 1) & (Y < -14) & (X % 4 < 2.4) & (m.g > 0), "ad_maroon")
    for z in range(16, 50, 6):
        m.dot(-62.5, -8, z, "bare_metal", 0.8)
    for z in (40, 46, 60):
        m.cylinder((12, 8, z), 5.6, 0.8, "z", "opt_iron2")
    m.most = 40
    return m


def toys_press():
    m = Fine(26, 26, 26)
    m.box(-9, -9, 0, 9, 9, 7, "opt_yellow")
    m.box(-9.6, -9.6, 0, 9.6, 9.6, 2, "opt_iron2")
    for k in range(4):
        m.box(-8 + k * 5, -9.6, 3, -5.6 + k * 5, -9, 6, "umbra_black")
    m.box(-3, -3, 7, 3, 3, 24, "bare_metal")
    for x in (-8, 8):
        for z in (4.4, 6):
            m.dot(x, -9, z, "bare_metal", 0.6)
    for z in range(9, 24, 2):
        m.box(-3.2, -3.2, z, 3.2, 3.2, z + 0.5, "steel2")
    return m


def _toy(k):
    """What it makes: a plain block, then a duck, a robot, a rocket."""
    m = Fine(18, 16, 24)
    if k == 0:
        slab(m, -5, -4, 0, 5, 4, 8, "ad_grey", 1)
    elif k == 1:
        m.ellipsoid((-1, 0, 4), (6, 4.4, 4), "ad_yellow")
        m.ellipsoid((4, 0, 10), (3.6, 3.4, 3.4), "ad_yellow")
        m.box(7, -1.4, 9, 9, 1.4, 10.6, "ad_orange")
        m.box(4.4, -3.6, 10.6, 6, -2.8, 12, "ad_black")
        limb(m, (-6, 0, 5), (-8, 0, 8), 1.6, 0.8, "ad_yellow")
    elif k == 2:
        m.box(-4, -3, 3, 4, 3, 11, "ad_red")
        m.box(-3, -3, 12, 3, 3, 17, "ad_silver")
        for s in (-1, 1):
            m.box(s * 2.4 - 1.2, -2, 0, s * 2.4 + 1.2, 2, 3, "ad_coal")
            m.box(s * 5 - 1, -1, 4, s * 5 + 1, 1, 10, "ad_silver")
            m.box(s * 1.5 - 0.6, -3.8, 14, s * 1.5 + 0.6, -3, 15.4, "neon_cyan")
        m.box(-0.5, -0.5, 17, 0.5, 0.5, 21, "ad_yellow")
        m.box(-2, -3.6, 6, 2, -3, 9, "ad_yellow")
    else:
        X, Y, Z = grid(m)
        r = np.hypot(X, Y)
        m.fill((r < 4.2 * np.sqrt(np.clip((21 - Z) / 14.0, 0, 1))) & (Z >= 3) & (Z < 21), "ad_white")
        m.fill((r < 5) & (Z >= 15) & (m.g > 0), "ad_red")
        m.fill((np.hypot(X, Z - 11) < 1.8) & (Y < -2), "ad_blue")
        for s in (-1, 1):
            limb(m, (s * 3, 0, 6), (s * 6.4, 0, 0), 1.4, 1.2, "ad_red")
        limb(m, (0, -3, 6), (0, -6, 0), 1.4, 1.2, "ad_red")
    if k == 1:                                                   # a wing each side
        for s in (-1, 1):
            m.ellipsoid((-2, s * 3.8, 5), (3.4, 1, 2), "ad_orange")
    elif k == 2:
        for x in (-1.2, 1.2):
            m.dot(x, -3.2, 7.5, "ad_red", 0.6)
        m.box(-2, -3.4, 12.6, 2, -2.9, 13.2, "ad_coal")
        m.dot(0, 0, 21.6, "ad_red", 1.1)
        limb(m, (3.6, 2.4, 7), (3.6, 4.6, 7), 0.5, 0.5, "corv_gold2")      # its key
    return m


# ------------------------------------------------ Pale Reach: the stone that floats


def relic_plate():
    """What they put under it: a dark plate with instruments all pointing
    in, and the ring on the floor it won't let anybody cover."""
    m = Fine(124, 96, 26)
    X, Y, Z = grid(m)
    r = np.hypot(X / 59.0, Y / 45.0)
    a = np.arctan2(Y / 45.0, X / 59.0)
    m.fill((r < 1) & (Z < 5), "ad_coal")
    m.fill((r < 1) & (r > 0.95) & (Z >= 4) & (Z < 6), "steel")
    m.fill((r < 0.95) & (Z >= 4) & (Z < 5) & (np.floor(a / TAU * 24 + 0.5) % 2 == 0) & (r > 0.7), "opt_iron2")
    m.fill((r < 0.6) & (Z >= 4) & (Z < 6), "ter_rego2")
    m.fill((np.abs(r - 0.5) < 0.012) & (Z >= 5) & (Z < 6), "teal_glow_dim")
    m.fill((np.abs(r - 0.34) < 0.025) & (Z >= 5) & (Z < 6) & ((a / TAU * 36) % 1 > 0.25), "teal_glow_dim")
    for k in range(6):
        t = (k + 0.5) * TAU / 6
        x, y = 48 * math.cos(t), 36 * math.sin(t)
        for s in (-1, 0, 1):
            limb(m, (x + s * 3, y + (1 - abs(s)) * 3, 5), (x, y, 15), 0.8, 0.8, "opt_iron")
        m.ellipsoid((x, y, 17), (3.2, 3.2, 3), "ad_orange")
        m.ellipsoid((x - 3 * math.cos(t), y - 3 * math.sin(t), 18), (1.6, 1.6, 1.6), "teal_glow")
    joints(m, (r < 1) & (r > 0.98) & (Z < 5), 59, 45, 32)
    studs(m, 57.4, 43.8, 6, 40, "bare_metal", 0.6)
    m.fill((r < 0.6) & (r > 0.58) & (Z >= 5.5) & (Z < 6.5), "opt_iron2")
    m.fill((r < 0.47) & (r > 0.38) & (Z >= 5.5) & (Z < 6) & (np.abs((a / TAU * 24) % 1 - 0.5) < 0.12 + 0.2 * (np.floor(a / TAU * 24) % 3 == 0)), "teal_glow_dim")      # its signs, copied
    m.fill((r < 0.58) & (Z >= 5.5) & (Z < 6) & (noise(m, 3, 9) > 0.64) & (r > 0.52), "ter_rego1")
    for k in range(6):                                           # a cable from each instrument to its neighbour
        t, u = (k + 0.5) * TAU / 6, (k + 1.5) * TAU / 6
        p = None
        for i in range(13):
            w = t + (u - t) * i / 12.0
            e = ((51 + math.sin(i * 1.3)) * math.cos(w), (38.6 + math.sin(i * 1.3)) * math.sin(w), 5.4)
            if p:
                limb(m, p, e, 0.6, 0.6, "umbra_black" if k % 2 else "ad_rust")
            p = e
        m.cylinder((48 * math.cos(t), 36 * math.sin(t), 14), 2, 1, "z", "steel")
    return m


def relic_stone():
    """A tall wedge of pale stone nobody here cut, writing down two faces."""
    m = Fine(46, 36, 74)
    X, Y, Z = grid(m)
    n = noise(m, 7, 50)
    f = noise(m, 2.5, 51)
    w = np.interp(Z, (0, 14, 52, 72), (3, 14, 18, 9))
    d = np.interp(Z, (0, 14, 52, 72), (3, 9, 12, 7))
    q = np.maximum(np.maximum(np.abs(X - (Z - 36) * 0.06) / w, np.abs(Y) / d), (np.abs(X) / w + np.abs(Y) / d) / 1.5) + (n - 0.5) * 0.18
    st = (q < 1) & (Z < 72 - np.abs(X) * 0.3)
    m.fill(st, "ter_rego1")
    m.fill(st & (f > 0.6), "ter_rego3")
    m.fill(st & (np.abs(n - 0.5) < 0.008), "rock3")
    m.fill(st & (f < 0.3), "ter_rego2")
    rnd = random.Random(8)
    for face in (-1, 1):
        for row in range(9):
            for col in (-1, 0, 1):
                if rnd.random() < 0.2:
                    continue
                x, z = col * 7 + (18 + row * 5.4 - 36) * 0.06, 14 + row * 5.6
                for _ in range(3):
                    dx, dz = rnd.choice(((0, 3), (3, 0), (2, 2), (-2, 2)))
                    x0, z0 = x + rnd.randint(-2, 0), z + rnd.randint(-1, 1)
                    for s in range(7):
                        px, pz = x0 + dx * s / 6.0, z0 + dz * s / 6.0
                        m.fill(st & (np.abs(X - px) < 0.45) & (np.abs(Z - pz) < 0.45) & (Y * face > 0) & ((q > 0.72)), "teal_glow_dim")
    return m


def relic_chip():
    m = Fine(12, 12, 14)
    X, Y, Z = grid(m)
    m.fill((np.abs(X) + np.abs(Y) * 1.2 < 5 - np.abs(Z - 6) * 0.7), "ter_rego1")
    m.fill((np.abs(X) + np.abs(Y) * 1.2 < 5 - np.abs(Z - 6) * 0.7) & (np.abs(Z - 6) < 0.8), "teal_glow_dim")
    return m


# ---------------------------------------------- Farwatch: the big telescope


def scope_floor():
    """A round of night-blue tile with the sky inlaid, two steps up, a brass
    rail behind."""
    m = Fine(130, 100, 30)
    X, Y, Z = grid(m)
    rnd = random.Random(88)
    r = np.hypot(X / 62.0, Y / 47.0)
    a = np.arctan2(Y / 47.0, X / 62.0)
    m.fill((r < 1) & (Z < 4), "steel2")
    m.fill((r < 0.9) & (Z < 8), "ad_navy")
    m.fill((r < 0.9) & (r > 0.86) & (Z >= 7) & (Z < 9), "corv_gold2")
    m.fill((np.abs(r - 0.7) < 0.012) & (Z >= 7) & (Z < 8), "corv_gold2")
    m.fill((r < 0.7) & (r > 0.45) & (Z >= 7) & (Z < 8) & (np.abs(np.sin(a * 6)) < 0.05), "corv_gold2")
    stars = [(rnd.uniform(0, TAU), rnd.uniform(0.3, 0.82)) for _ in range(34)]
    pts = [(62 * q * math.cos(t), 47 * q * math.sin(t)) for t, q in stars]
    for i, (x, y) in enumerate(pts):
        m.box(x - 0.6, y - 0.6, 7, x + 0.6, y + 0.6, 8, "ad_cream" if i % 3 else "ad_ice")
        if i % 3 and i:
            limb(m, (x, y, 7.5), (pts[i - 1][0] if math.dist(pts[i - 1], (x, y)) < 30 else x, pts[i - 1][1] if math.dist(pts[i - 1], (x, y)) < 30 else y, 7.5), 0.32, 0.32, "solar_line")
    for k in range(13):
        t = 0.35 + k * (math.pi - 0.7) / 12
        x, y = 58.5 * math.cos(t), 44 * math.sin(t)
        limb(m, (x, y, 4), (x, y, 20), 1, 1, "corv_gold2")
        if k:
            limb(m, (x0, y0, 20), (x, y, 20), 1, 1, "corv_gold")
        x0, y0 = x, y
    joints(m, (r < 1) & (r > 0.985) & (Z < 4), 62, 47, 40)
    m.fill((r < 0.86) & (r > 0.835) & (Z >= 7.5) & (Z < 8) & ((a / TAU * 144) % 1 < 0.3), "corv_gold2")
    m.fill((r < 0.86) & (r > 0.8) & (Z >= 7.5) & (Z < 8) & ((a / TAU * 24) % 1 < 0.07), "corv_gold")
    m.fill((r < 0.84) & (Z >= 7.5) & (Z < 8) & (noise(m, 0.8, 5) > 0.86), "solar_line")
    studs(m, 58.8, 44.5, 4, 40, "corv_gold2", 0.6)
    p = None
    for k in range(25):                                          # a second rail lower down
        t = 0.35 + k * (math.pi - 0.7) / 24
        e = (58.5 * math.cos(t), 44 * math.sin(t), 12)
        if p:
            limb(m, p, e, 0.5, 0.5, "corv_gold2")
        p = e
    return m


def scope_mount():
    m = Fine(44, 44, 52)
    X, Y, Z = grid(m)
    r = np.hypot(X, Y)
    a = np.arctan2(Y, X)
    m.fill((r < 19 + 1.6 * (np.sin(a * 40) > 0)) & (Z < 5), "corv_gold2")
    m.fill((r < 13 - Z * 0.12) & (Z < 34), "ad_silver")
    m.fill((r < 13.4 - Z * 0.12) & ((np.floor(Z) % 11) < 1) & (Z < 34), "ad_orange")
    m.fill((r < 12) & (Z >= 33) & (Z < 37), "opt_iron")
    m.fill((r < 13.1 - Z * 0.12) & (r > 11 - Z * 0.12) & (Z > 6) & (Z < 32) & (np.abs((a / TAU * 8) % 1 - 0.5) < 0.03), "ad_grey")
    m.fill((np.abs(X) < 4) & (Y < -8) & (Z > 13) & (Z < 20) & (m.g > 0), "opt_iron2")
    m.fill((np.abs(X) < 3) & (Y < -8) & (Z > 16) & (Z < 19) & (m.g > 0), "window_dim")
    m.fill((r < 12.4) & (r > 11) & (Z >= 34) & (Z < 36) & ((a / TAU * 30) % 1 < 0.3), "corv_gold2")
    return m


def scope_tube():
    """The telescope in its fork, nose up to +x; turned by yaw."""
    m = Fine(118, 34, 84)
    X, Y, Z = grid(m)
    for s in (-1, 1):
        limb(m, (0, s * 10, 0), (0, s * 12, 22), 3.6, 3.2, "ad_orange")
        m.cylinder((0, s * 12, 24), 5.4, 4, "y", "corv_gold2")
    m.box(-7, -12, 0, 7, 12, 4, "ad_orange")
    c, s = math.cos(0.62), math.sin(0.62)
    U, W = X * c + (Z - 24) * s, -X * s + (Z - 24) * c
    q = np.hypot(Y, W)
    for u0, u1, R, col in ((-30, 54, 8.4, "ad_silver"), (28, 58, 10.5, "ad_silver"), (-38, -30, 5, "corv_gold2"), (-46, -38, 3, "opt_iron")):
        m.fill((U >= u0) & (U < u1) & (q < R), col)
    for u in (-29, -6, 7, 28, 55):
        m.fill((np.abs(U - u) < 1.5) & (q < (9.4 if u < 28 else 11.5)), "corv_gold")
    m.fill((U > 40) & (U < 45) & (q < 10.7), "ad_orange")
    m.fill((U > 53) & (q < 9), 0)
    m.fill((U > 51.5) & (U < 53.5) & (q < 9), "ad_sky")
    m.fill((U > 52) & (U < 54.5) & (np.hypot(Y - 3, W - 3) < 2.4), "ad_white")
    q2 = np.hypot(Y, W - 13)
    m.fill((U > -20) & (U < 18) & (q2 < 2.6), "corv_gold")
    m.fill((np.abs(np.abs(U) - 12) < 1) & (np.abs(Y) < 1) & (W > 6) & (W < 13), "opt_iron")
    m.fill((U > -14) & (U < -6) & (W < -7) & (W > -15) & (np.abs(Y) < 5), "opt_iron2")
    m.fill((U > -28) & (U < 28) & (q < 8.5) & (q > 7.6) & (np.abs(U % 9) < 0.4) & (m.g == V.M["ad_silver"]), "ad_grey")
    b = np.arctan2(Y, W)
    for u in (-29, 7, 28, 55):
        m.fill((np.abs(U - u) < 0.6) & (q < (9.9 if u < 28 else 12)) & (q > 8.6) & (np.abs((b / TAU * 16) % 1 - 0.5) < 0.12), "bare_metal")
    m.fill((np.abs(U + 34) < 3) & (q < 5.5) & (q > 4) & ((b / TAU * 30) % 1 < 0.4), "opt_iron2")
    for s in (-1, 1):
        m.cylinder((0, s * 14.6, 24), 2.4, 1.6, "y", "corv_gold")
    return m


MODELS = {"vx_wo_" + f.__name__: f for f in (
    shuttle_stand, shuttle_hull, spire_kiln, spire_glass, spire_arm, berg_drum, berg_ice, veil_basin,
    pendulum_sand, pendulum_back, pendulum_front, flaps_frame, flaps_ship,
    vault_door, anchor_foot, anchor_iron, anchor_lamp, turbine_case, cascade_pool, cascade_crane, cascade_ladle,
    longship_case, longship_crank, printer_table, printer_head, comb_wall, comb_lit, loom_frame, loom_shuttle,
    geode_foot, geode_left, geode_right, geode_heart, honey_bowls, nautilus_shell,
    lantern_foot, lantern_cart, lantern_lamp, reeds_pool, lens_foot, lens_glass, toys_line, toys_press,
    relic_plate, relic_stone, relic_chip, scope_floor, scope_mount, scope_tube)}
for _k in range(VEIL_F):
    MODELS["vx_wo_veil_%d" % _k] = lambda k=_k: _veil(k)
for _k in range(PEND_F):
    MODELS["vx_wo_pendulum_%d" % _k] = lambda k=_k: _pend(k)
for _k in range(FLAP_F):
    MODELS["vx_wo_flaps_%d" % _k] = lambda k=_k: _flap(k)
for _n, _c, _f in (("vault_ring", VAULT_F, _vault_ring), ("vault_wheel", VAULT_F, _vault_wheel), ("turbine_fan", TURB_F, _turbine_fan),
                   ("cascade_fall", 4, _cascade_fall), ("longship_wave", 3, _long_wave), ("longship", LONG_F, _longship),
                   ("printer_ship", PRINT_F, _printer_ship), ("loom_cloth", LOOM_F, _loom_cloth), ("honey_fall", HONEY_F, _honey_fall),
                   ("nautilus_lit", NAUT_N, _naut_lit), ("lantern_fire", 4, _lantern_fire), ("toys_toy", 4, _toy)):
    for _k in range(_c):
        MODELS["vx_wo_%s_%d" % (_n, _k)] = lambda f=_f, k=_k: f(k)
for _k in range(3):
    MODELS["vx_wo_reeds_%d" % _k] = lambda k=_k: _reed(k, False)
    MODELS["vx_wo_reeds_%d_lit" % _k] = lambda k=_k: _reed(k, True)
