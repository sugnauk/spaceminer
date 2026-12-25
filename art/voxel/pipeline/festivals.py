"""Galaxy at Large: FESTIVALS (stations/festival_deck.gd): what a station puts
up for the days one lasts. Run from the repo root:

    python3 art/voxel/pipeline/festivals.py [names or name starts]

Song Night (Oruun): gold, plum and glass that rings. The Bloom (Thessil):
living wood, leaves and flowers. Pieces wider than one sheet allows are cut
into strips _0, _1, ..., drawn side by side (station_deck.gd add_big).

| model | what |
|---|---|
| vx_fest_or_arch_* , vx_fest_th_arch_* | the gate over a street |
| vx_fest_or_string, vx_fest_th_string | what hangs across it, in place of the plain lights |
| vx_fest_or_tree_*, vx_fest_or_dais_* | the Bell Tree and the round it stands on |
| vx_fest_or_float0..2 | a glass lantern let go |
| vx_fest_or_pad, _on | a step of the song |
| vx_fest_th_bloom0..3_*, vx_fest_th_bowl_* | the Great Bloom, opening, and the bed it grows in |
| vx_fest_th_bed, _v2, _v3 | flower beds |
| vx_fest_th_vine | a climber round a street column |
| vx_fest_th_litter, _v2, _v3 | petals on the floor |
| vx_fest_th_petal0..2 | petals in the air |
| vx_fest_or_stall, vx_fest_th_stall | market stalls |
| vx_fest_th_gold0..3_* | the Great Bloom once the last shoot came home |
| vx_fest_th_lamp | a flower with a light in it, hung in space |
| vx_fest_bells, _lamp, _step, _tree; _pot, _garland, _jar, _bloom | what the stalls sell and the hosts give (stations/festivals.gd DECOR) |
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer  # noqa: E402
from sixth_ship import tube  # noqa: E402
from thessil_things import ball, flower, leaf, line, model as th_model  # noqa: E402

TAU = math.tau
GLASS = (("oru_glow", "oru_glow2"), ("oru_pale", "oru_lilac"), ("oru_orchid", "oru_plum"))


def grid(m):
    return np.broadcast_arrays(*m._grid())


def new(x, y, z):
    m = finer.Model(x, y, z)
    m.soft = False
    return m


def bell(m, c, r, k=0, lit=True):
    """A glass bell hung by its crown at c, r wide at the lip, light inside."""
    x, y, z = grid(m)
    h = r * 2.1
    d = np.hypot(x - c[0], y - c[1])
    dz = c[2] - z                                  # down from the crown
    prof = np.interp(dz, [0, h * 0.06, h * 0.16, h * 0.34, h * 0.6, h * 0.82, h], [r * 0.3, r * 0.5, r * 0.64, r * 0.74, r * 0.82, r * 0.94, r * 1.16])
    body = (dz > 0) & (dz < h) & (d < prof)
    a, b = GLASS[k % 3]
    m.fill(body, a)
    flute = np.mod(np.arctan2(y - c[1], x - c[0]) * 9 / TAU, 1) < (0.3 if r > 3 else 0.0)
    m.fill(body & flute, b)                        # cut in flutes, the light shows between
    m.fill(body & (dz > h - (0.9 if r > 3 else 0.6)), "gold")
    m.fill(body & (dz < h * 0.08), "gold")
    m.fill((d < r * 0.8) & (dz > h - 0.7) & (dz < h), "oru_glow" if lit else b)
    ball(m, (c[0], c[1], c[2] - h - 0.4), max(0.7, r * 0.24), "gold")
    m.bar((c[0], c[1], c[2]), (c[0], c[1], c[2] + 1.2), 0.6, "gold2")


# ============================================================ Song Night


def or_arch():
    """Two horns that lean in from their feet and stop short of each other,
    with a note of light held between the tips, and a peal of bells below."""
    m = new(120, 22, 84)
    for s in (-1, 1):
        x, y, z = grid(m)
        foot = (((x - s * 52) / 7.0) ** 2 + (y / 9.0) ** 2 < 1) & (z < 7 - np.abs(x - s * 52) * 0.25)
        m.fill(foot, "oru_plum3")
        m.fill(foot & (np.abs(z - 4.4) < 0.7), "gold")
        horn = [(s * 52, 0, 4), (s * 55, 0, 20), (s * 54, 0, 38), (s * 47, 0, 54), (s * 34, 0, 66), (s * 19, 0, 73), (s * 7, 0, 76)]
        tube(m, horn, 4.4, "oru_plum", 1.3)
        up = [(q[0] * 1.012, q[1], q[2] + 2.2) for q in horn[2:]]
        tube(m, up, 1.5, "gold", 0.6)
        tube(m, [(s * 54, 0, 34), (s * 44, 3, 43), (s * 32, 4, 49)], 2.0, "oru_lilac2", 0.7)      # a second, smaller crest
        for q in (0.16, 0.4, 0.64):                      # rings round the horn's leg
            i = q * 2.2
            ring = (np.hypot(x - s * (52 + 3 * math.sin(i)), y) < 5.4) & (np.abs(z - (8 + q * 34)) < 0.8)
            m.fill(ring, "gold")
        m.fill((np.abs(x - s * 54.5) < 0.9) & (y < -3.2) & (y > -5) & (z > 14) & (z < 32) & (np.mod(z, 5) < 3.4), "oru_glow")
    ball(m, (0, 0, 76), 4.6, "oru_glow")
    x, y, z = grid(m)
    r = np.sqrt(x ** 2 + y ** 2 + (z - 76) ** 2)
    m.fill((np.abs(r - 6.6) < 0.5) & (np.abs(y * 0.9 + (z - 76) * 0.45) < 0.8), "gold")
    line_ = [(-34, 0, 64), (-20, 0, 61.5), (0, 0, 60), (20, 0, 61.5), (34, 0, 64)]
    line(m, line_, 0.7, "gold2")
    for i in range(9):
        q = (i - 4) * 7.4
        z0 = 60 + (q / 34.0) ** 2 * 4 - 1.4
        bell(m, (q, 0, z0), 2.0 + 0.32 * abs(i - 4), i)
    return m


def or_string():
    """Bells and cloth on a sagging wire."""
    m = new(114, 8, 22)
    wire = [(x, 0, 19.5 - 5.5 * (1 - (x / 55.0) ** 2)) for x in range(-55, 56, 5)]
    line(m, wire, 0.55, "gold2")
    x, y, z = grid(m)
    for i in range(15):
        q = -49 + i * 7.0
        z0 = 19.5 - 5.5 * (1 - (q / 55.0) ** 2)
        if i % 2 == 0:
            bell(m, (q, 0, z0 - 1.0), 2.2 if i % 4 else 2.9, i // 2)
        else:                                            # a swallow-tailed pennant
            w = 2.4
            dz = z0 - z
            cloth = (np.abs(x - q) < w) & (np.abs(y) < 0.5) & (dz > 0) & (dz < 7.5 - (w - np.abs(x - q)) * 1.0)
            m.fill(cloth, ("oru_plum", "oru_indigo", "oru_lilac")[i // 2 % 3])
            m.fill(cloth & (dz < 1.2), "gold")
            m.fill(cloth & (np.abs(dz - 4) < 0.6) & (np.abs(x - q) < 1.2), "oru_glow")
    return m


def or_tree():
    """The Bell Tree: one stem, three pairs of crescent arms, a bell from each
    tip, the deep ones low and the small ones high."""
    m = new(124, 60, 118)
    x, y, z = grid(m)
    root = (np.hypot(x / 14.0, y / 12.0) < 1 - z / 22.0) & (z < 16)
    m.fill(root, "oru_plum3")
    for i in range(7):
        a = TAU * i / 7 + 0.2
        tube(m, [(math.cos(a) * 18, math.sin(a) * 15, 0.5), (math.cos(a) * 9, math.sin(a) * 8, 3.5), (math.cos(a) * 3, math.sin(a) * 3, 13)], 1.6, "oru_plum2", 2.6)
    stem = [(0, 0, 4), (2.6, 0, 26), (-2.2, 0, 52), (1.6, 0, 78), (0, 0, 104)]
    fine_ = [tuple(np.array([np.interp(t, range(5), [p[k] for p in stem]) for k in range(3)])) for t in np.linspace(0, 4, 17)]
    tube(m, fine_, 5.4, "oru_plum", 1.5)
    r = np.hypot(x - np.interp(z, [p[2] for p in stem], [p[0] for p in stem]), y)
    for zz in (18, 36, 58, 80, 95):
        m.fill((np.abs(z - zz) < 0.9) & (r < np.interp(zz, [4, 104], [6.4, 2.6])), "gold")
    for q in range(3):                                  # writing that climbs the stem
        a = np.arctan2(y, x) - z * 0.09 - q * TAU / 3
        rr = np.interp(z, [4, 104], [5.6, 1.7])
        m.fill((np.abs(np.angle(np.exp(1j * a))) < 0.2) & (np.abs(r - rr) < 0.9) & (z > 20) & (z < 92) & (np.mod(z, 6) < 4), "oru_glow", only_solid=True)
    arms = [(34, 57, 22, 7.4), (56, 45, 18, 6.0), (76, 32, 14, 4.7)]
    n = 0
    for z0, reach, rise, size in arms:
        for s in (-1, 1):
            yy = s * (6 if n % 4 < 2 else -6)
            tip = (s * reach, yy, z0 + rise * 0.55)
            arc = [(0, 0, z0), (s * reach * 0.34, yy * 0.3, z0 + rise * 0.72), (s * reach * 0.68, yy * 0.7, z0 + rise), tip]
            t2 = np.linspace(0, 3, 13)
            arc = [tuple(np.interp(t, range(4), [p[k] for p in arc]) for k in range(3)) for t in t2]
            tube(m, arc, 3.0 if z0 < 50 else 2.3, "oru_plum", 0.9)
            tube(m, [(p[0], p[1], p[2] + 1.7) for p in arc[2:]], 0.9, "gold", 0.5)
            m.bar((tip[0] - s, tip[1], tip[2]), (tip[0] - s, tip[1], tip[2] - 3), 0.5, "gold2")
            bell(m, (tip[0] - s, tip[1], tip[2] - 3), size, n // 2 + (0 if s < 0 else 1))
            mid = arc[7]
            m.bar(mid, (mid[0], mid[1], mid[2] - 5), 0.4, "gold2")
            bell(m, (mid[0], mid[1], mid[2] - 5), size * 0.55, n // 2 + 2)
            n += 1
    for yy, zz, size in ((-20, 44, 5.2), (20, 48, 5.2), (-14, 68, 4.0)):       # toward you and away
        arc = [(0, 0, zz), (2, yy * 0.4, zz + 9), (4, yy * 0.8, zz + 10), (4, yy, zz + 6)]
        tube(m, arc, 2.2, "oru_plum", 0.9)
        bell(m, (4, yy, zz + 4), size, n)
        n += 1
    ball(m, (0, 0, 109), 5.6, "oru_glow")
    d = np.sqrt(x ** 2 + y ** 2 + (z - 109) ** 2)
    m.fill((np.abs(d - 8.0) < 0.6) & (np.abs(y * 0.9 + (z - 109) * 0.45) < 0.8), "gold")
    m.fill((np.abs(d - 8.0) < 0.6) & (np.abs(y * 0.5 - (z - 109) * 0.87) < 0.8), "gold")
    return m


def or_dais():
    """Where the choir stands: three low steps and the rings of a struck note."""
    m = new(188, 120, 7)
    x, y, z = grid(m)
    d = np.hypot(x / 92.0, y / 58.0)
    m.fill((d < 1) & (z < 2), "oru_stone2")
    m.fill((d < 0.9) & (z < 4), "oru_stone3")
    m.fill((d < 0.78) & (z < 6), "oru_indigo")
    for r, w, c in ((0.985, 0.012, "gold2"), (0.885, 0.012, "gold"), (0.765, 0.014, "gold")):
        top = {0.985: 2, 0.885: 4, 0.765: 6}[r]
        m.fill((np.abs(d - r) < w) & (z < top + 0.5), c, only_solid=False)
    for i, r in enumerate((0.3, 0.42, 0.56)):
        m.fill((np.abs(d - r) < 0.007 + 0.002 * i) & (z > 5) & (z < 6), "oru_glow")
    a = np.arctan2(y / 58.0, x / 92.0)
    k = np.mod(a * 24 / TAU, 1)
    m.fill((d > 0.61) & (d < 0.72) & (np.abs(k - 0.5) < 0.09) & (z > 5) & (z < 6), "oru_lilac")
    m.fill((np.abs(d - 0.66) < 0.02) & (np.abs(k - 0.0) < 0.06) & (z > 5) & (z < 6), "oru_glow")
    k = np.mod(a * 40 / TAU, 1)
    m.fill((np.abs(d - 0.945) < 0.012) & (np.abs(k - 0.5) < 0.16) & (z > 1) & (z < 2), "oru_glow")
    return m


def or_float(k):
    """Let go with a wish in it: a glass gourd, a gold cap, a tail of thread."""
    m = new(12, 12, 20)
    x, y, z = grid(m)
    d = np.hypot(x, y)
    prof = np.interp(z, [6, 7, 10, 13, 16, 17], [2.0, 3.3, 4.8, 4.6, 2.6, 1.6])
    b = (z > 6) & (z < 17) & (d < prof)
    m.fill(b, GLASS[k][0])
    m.fill(b & (np.mod(np.arctan2(y, x) * 6 / TAU, 1) < 0.14), GLASS[k][1])
    m.fill((d < 2.2) & (np.abs(z - 6.6) < 0.7) | (d < 1.8) & (z > 16.5) & (z < 18), "gold")
    m.bar((0, 0, 6), (0.6, 0, 1), 0.4, "oru_lilac")
    ball(m, (0.6, 0, 1.4), 0.9, "gold")
    return m


def or_pad(on):
    m = new(26, 26, 2.5)
    x, y, z = grid(m)
    d = np.hypot(x, y)
    m.fill((d < 12.6) & (z < 1), "oru_plum3")
    m.fill((np.abs(d - 11.8) < 0.8) & (z < 1.5), "gold2")
    for r in (3.0, 6.0, 9.0):
        m.fill((np.abs(d - r) < 0.6) & (z < 1.2), "oru_glow" if on else "oru_lilac2")
    m.fill((d < 1.4) & (z < 1.5), "oru_glow" if on else "gold2")
    return m


def awning(m, y0, y1, z1, half, mats, scallop=6.0, drop=5.0):
    """A cloth roof, high at the back (y1), with a scalloped edge in front."""
    x, y, z = grid(m)
    u = np.clip((y - y0) / (y1 - y0), 0, 1)
    top = z1 - 9 * (1 - u) ** 1.6 + 1.0 * np.cos(x / half * math.pi * 0.5)
    on = (np.abs(x) < half) & (y > y0) & (y < y1)
    st = np.mod(np.floor((x + half) / scallop), len(mats)).astype(int)
    edge = (np.abs(x) < half) & (np.abs(y - y0) < 0.8)
    bow = np.abs(np.mod(x + half, scallop) - scallop / 2) / (scallop / 2)
    for i, c in enumerate(mats):
        m.fill(on & (np.abs(z - top) < 0.8) & (st == i), c)
        m.fill(edge & (st == i) & (z < top + 0.6) & (z > top - drop * np.sqrt(np.clip(1 - bow ** 2, 0, 1))), c)


def or_stall():
    """Bells, sweets and lanterns to take home."""
    m = new(70, 40, 58)
    x, y, z = grid(m)
    for s in (-1, 1):
        tube(m, [(s * 31, 12, 0), (s * 32, 12, 26), (s * 28, 11, 46)], 1.5, "oru_plum", 1.2)
        tube(m, [(s * 31, -12, 0), (s * 32, -12, 22), (s * 30, -13, 36)], 1.3, "oru_plum", 1.0)
        m.fill((np.hypot(x - s * 31, y - 12) < 2.4) & (z < 2) | (np.hypot(x - s * 31, y + 12) < 2.2) & (z < 2), "gold2")
    awning(m, -15, 14, 48, 34, ("oru_plum", "oru_pale", "oru_indigo", "oru_pale"), 5.66, 5)
    line(m, [(-34, -15.4, 38), (0, -15.4, 39), (34, -15.4, 38)], 0.6, "gold")
    m.block(-28, -9, 0, 28, 1, 14, "oru_plum3", r=4)
    m.block(-29, -10, 14, 29, 2, 15.5, "oru_lilac2", r=4)
    m.fill((np.abs(x) < 28) & (y < -8.4) & (y > -9.1) & (np.abs(z - 11.6) < 0.6), "gold")
    for i in range(6):
        q = -22.5 + i * 9
        m.fill((np.hypot(x - q, z - 6) < 2.6) & (y < -8.4) & (y > -9.4), ("oru_glow2", "gold2")[i % 2])
        m.fill((np.hypot(x - q, z - 6) < 1.3) & (y < -8.4) & (y > -9.6), "oru_glow")
    for i in range(7):                                    # the goods
        q = -24 + i * 8
        if i % 3 == 0:
            bell(m, (q, -4, 23), 3.0, i)
        elif i % 3 == 1:
            for o in ((-1.6, -5.6), (1.8, -5.4), (0, -2.6)):
                ball(m, (q + o[0], o[1], 16.8), 1.7, ("oru_orchid", "oru_glow", "oru_pale")[int(o[0]) % 3])
            ball(m, (q, -4, 19), 1.6, "oru_glow")
        else:
            m.block(q - 2.6, -6.6, 15.5, q + 2.6, -1.6, 20, ("oru_indigo", "oru_orchid")[i % 2], r=1)
            m.box(q - 0.4, -6.8, 15.5, q + 0.4, -1.4, 20.4, "gold")
    for i in range(4):
        bell(m, (-21 + i * 14, -12.8, 34.5), 2.2, i + 1)
    m.block(-26, 9, 0, 26, 14, 24, "oru_plum2", r=1)
    for i in range(6):
        ball(m, (-20 + i * 8, 8.4, 27), 2.6, GLASS[i % 3][0])
    return m


# ============================================================= The Bloom

GREEN = (("th_deep", "th_deep2", "th_lime"), ("th_lime2", "th_deep2", "th_lime"), ("th_teal", "th_teal2", "th_lime"))
PETALS = (("th_petal", "th_petal2", "th_bloom"), ("th_cream", "th_cream2", "th_eye"), ("th_copper", "th_terra", "th_eye"), ("th_bloom", "th_petal", "th_cream"))


def th_arch():
    """Two trunks that were trained over the street and have grown together."""
    m = th_model(122, 26, 84)
    rng = random.Random(4)
    pts = [(-54, 0, 0), (-55, 1, 18), (-52, 0, 38), (-42, -1, 55), (-24, 0, 66), (0, 0, 70), (24, 0, 66), (42, 1, 55), (52, 0, 38), (55, -1, 18), (54, 0, 0)]
    way = [tuple(np.interp(t, range(11), [p[k] for p in pts]) for k in range(3)) for t in np.linspace(0, 10, 61)]
    for j in range(3):                                   # three stems wound round each other
        w = [(p[0] + (2.4 * math.cos(i * 0.42 + j * TAU / 3)) * (0.5 if 15 < i < 45 else 1), p[1] + 2.6 * math.sin(i * 0.42 + j * TAU / 3), p[2] + 1.6 * math.cos(i * 0.42 + j * TAU / 3)) for i, p in enumerate(way)]
        tube(m, w, 2.3, ("th_bark", "th_bark2", "th_bark")[j])
    for s in (-1, 1):
        for i in range(5):
            a = i * TAU / 5
            tube(m, [(s * 54, 0, 8), (s * 54 + math.cos(a) * 4, math.sin(a) * 6, 2.5), (s * 54 + math.cos(a) * 6, math.sin(a) * 11, 0.6)], 1.8, "th_bark2", 0.8)
    for i in range(3, 58):
        p = way[i]
        for q in range(3):
            a = rng.uniform(0, TAU)
            r = rng.uniform(5.5, 9.5)
            leaf(m, p, (p[0] + math.cos(a) * r, p[1] + rng.uniform(-9, 5), p[2] + math.sin(a) * r * 0.8), 2.4, GREEN[rng.randrange(3)], None, 1.4)
    for i in range(6, 55, 3):
        p = way[i]
        r = 5.4 if i in (30, 18, 42) else rng.uniform(2.8, 4.0)
        flower(m, (p[0] + rng.uniform(-2, 2), -7.5, p[2] + rng.uniform(-3, 3)), r, 6, 0.3, 0.85, i, PETALS[(i // 3) % 4])
    for i in range(17, 45, 2):                           # tendrils with a light at the end
        p = way[i]
        n = 7 + (i * 5) % 9
        line(m, [(p[0], -2, p[2]), (p[0] + 0.8, -2, p[2] - n * 0.6), (p[0], -2, p[2] - n - 3)], 0.5, "th_lime2")
        ball(m, (p[0], -2, p[2] - n - 4), 1.4, "th_bloom" if i % 4 else "th_eye")
    return m


def th_string():
    m = th_model(114, 14, 24)
    rng = random.Random(9)
    sag = lambda q: 19.0 - 6.0 * (1 - (q / 55.0) ** 2)
    line(m, [(q, 0, sag(q)) for q in range(-55, 56, 5)], 0.8, "th_bark2")
    for i in range(56):
        q = -54 + i * 1.96
        a = rng.uniform(-2.8, -0.3)
        r = rng.uniform(3.0, 5.0)
        leaf(m, (q, 0, sag(q)), (q + math.cos(a) * r, rng.uniform(-3.5, 2.5), sag(q) + math.sin(a) * r + 1.2), 1.5, GREEN[i % 3], None, 0.7)
    for i in range(9):
        q = -48 + i * 12
        flower(m, (q, -3.2, sag(q) - 0.6), 3.3 if i % 2 else 4.2, 6, 0.3, 0.8, i, PETALS[i % 4])
    for i in range(8):
        q = -42 + i * 12
        line(m, [(q, 0, sag(q)), (q, 0, sag(q) - 6)], 0.45, "th_lime2")
        ball(m, (q, 0, sag(q) - 7.4), 1.7, "th_eye" if i % 2 else "th_bloom")
    return m


def th_bowl():
    """The bed of the Great Bloom: soil, moss and small flowers in a woven rim."""
    m = th_model(188, 120, 16)
    x, y, z = grid(m)
    rng = random.Random(12)
    d = np.hypot(x / 92.0, y / 58.0)
    a = np.arctan2(y / 58.0, x / 92.0)
    rim = (np.abs(d - 0.965) < 0.022) & (z < 7.5)
    m.fill(rim, "th_oat2")
    m.fill(rim & (np.mod(np.floor(a * 90 / TAU) + np.floor(z / 1.5), 2) < 1), "th_oat")
    m.fill((np.abs(d - 0.965) < 0.026) & ((np.abs(z - 7.4) < 0.6) | (z < 1)), "th_copper2")
    lump = finer.noise3(m.g.shape[:2] + (2,), 7, 5)[:, :, :1]
    tuft = np.random.default_rng(6).random(m.g.shape)
    h = 6 + 3.6 * np.clip(1 - d, 0, 1) + lump * 1.6
    bed = (d < 0.95) & (z < h)
    m.fill(bed, "th_deep2")
    m.fill(bed & (tuft > 0.55), "th_dark")
    m.fill(bed & (tuft < 0.18), "th_deep")
    m.fill(bed & (tuft < 0.05), "th_lime2")
    for i in range(330):
        aa, r = rng.uniform(0, TAU), rng.uniform(0.09, 0.8) ** 0.5
        p = (math.cos(aa) * r * 92, math.sin(aa) * r * 58, 7.5)
        if i % 3:
            for q in range(3):
                b = rng.uniform(0, TAU)
                leaf(m, p, (p[0] + math.cos(b) * 4.5, p[1] + math.sin(b) * 4.0, rng.uniform(9, 12)), 1.4, GREEN[(i + q) % 3], None, 1.0)
        else:
            flower(m, (p[0], p[1], 10), rng.uniform(2.2, 3.4), 6, 0.3, 0.9, i, PETALS[rng.randrange(4)])
    return m


GOLD = {"th_petal2": "gold2", "th_petal": "gold", "th_bloom": "th_eye"}


def th_bloom(k, gold=False):
    """The Great Bloom, from a bud (0) to wide open (3): great leaves at the
    foot, three rounds of petals, a crown of lit stamens."""
    m = th_model(132, 104, 96)
    o = (0.04, 0.36, 0.7, 1.0)[k]
    line(m, [(0, 0, 0), (1.5, 0, 12), (0, 0, 24)], 7.0, "th_deep2", 5.4)
    for i in range(9):
        a = TAU * i / 9 + 0.2
        far = 58 if i % 2 else 48
        leaf(m, (math.cos(a) * 3, math.sin(a) * 3, 6), (math.cos(a) * far, math.sin(a) * far * 0.8, 10 + 6 * (i % 3)), 10, GREEN[i % 3], None, 13, 3)
    c = np.array((0, 0, 24.0))
    rounds = ((8, 56, 0.0, ("th_petal2", "th_petal", "th_petal")), (7, 46, 0.3, ("th_petal", "th_petal2", "th_bloom")), (6, 32, 0.6, ("th_bloom", "th_petal", "th_cream")))
    for ri, (n, r, turn, mats) in enumerate(rounds):
        mats = tuple(GOLD.get(q, q) for q in mats) if gold else mats
        turn += 0.21
        oo = max(0.0, min(1.0, o * (1.12 - 0.2 * ri)))
        for i in range(n):
            a = turn + TAU * i / n
            d = np.array((math.cos(a), math.sin(a) * 0.86, 0))
            e = math.radians(86 - 66 * oo + ri * 5)      # up from the floor
            tip = c + d * (3 + r * math.cos(e)) + (0, 0, r * math.sin(e) * (0.92 if k == 0 else 1.0))
            leaf(m, c + d * 3, tip, r * (0.24 + 0.12 * oo), mats, "th_cream" if ri < 2 else "th_eye", -r * (0.30 - 0.16 * oo) if k else -r * 0.2, 3, (-d[1], d[0], 0), 0.62)
    if k:
        ball(m, c + (0, 0, 7), 5.5 + k, "th_eye", 0.8)
        for i in range(8 + 4 * k):
            a = i * 2.4
            r = 5 + (i % 4) * 2.4 * o
            q = c + (math.cos(a) * r, math.sin(a) * r, 16 + 5 * o + (i % 3) * 3)
            m.bar(c + (0, 0, 8), q, 0.6, "th_cream")
            ball(m, q, 1.6, "th_eye" if i % 3 else "th_bloom")
    return m


def th_bed(v):
    m = th_model(56, 34, 26)
    x, y, z = grid(m)
    rng = random.Random(30 + v)
    d = (np.abs(x) / 26.0) ** 2.6 + (np.abs(y) / 15.0) ** 2.6
    pot = (d < 1) & (z < 7)
    m.fill(pot, ("th_terra", "th_teal2", "th_oat2")[v])
    m.fill((d < 1.05) & (np.abs(z - 6.4) < 0.8), "th_copper")
    m.fill((d < 0.8) & (z < 8) & (z > 5), "th_bark2")
    for i in range(46):
        a, r = rng.uniform(0, TAU), rng.uniform(0, 1) ** 0.5
        p = (math.cos(a) * r * 21, math.sin(a) * r * 10, 7)
        b = rng.uniform(0, TAU)
        leaf(m, p, (p[0] + math.cos(b) * 6, p[1] + math.sin(b) * 4.5, rng.uniform(10, 17)), 1.9, GREEN[(i + v) % 3], None, 1.6)
    for i in range(13):
        a, r = i * 2.4, (i / 13.0) ** 0.5
        p = (math.cos(a) * r * 21, math.sin(a) * r * 10)
        h = rng.uniform(15, 21) - r * 4
        m.bar((p[0], p[1], 7), (p[0], p[1], h), 0.5, "th_lime2")
        flower(m, (p[0], p[1], h), rng.uniform(3.2, 4.8), 6, 0.3, 0.88, i, PETALS[(v + (i % 3 == 0)) % 4])
    return m


def th_vine():
    """Round a street column (vx_int_dp_column, 14 across, 44 high)."""
    m = th_model(34, 34, 48)
    rng = random.Random(3)
    for j in range(2):
        w = [(math.cos(t * 0.5 + j * math.pi) * 8.8, math.sin(t * 0.5 + j * math.pi) * 8.8, t * 1.1) for t in range(41)]
        tube(m, w, 1.1, "th_bark" if j else "th_deep2", 0.7)
        for i in range(1, 41):
            p = w[i]
            for q in range(2):
                a = math.atan2(p[1], p[0]) + rng.uniform(-1.1, 1.1)
                leaf(m, p, (p[0] + math.cos(a) * 5, p[1] + math.sin(a) * 5, p[2] + rng.uniform(-3, 2)), 1.9, GREEN[(i + q) % 3], None, 0.9)
            if i % 5 == 2:
                a = math.atan2(p[1], p[0])
                flower(m, (p[0] + math.cos(a) * 3, p[1] + math.sin(a) * 3, p[2]), 3.3, 6, 0.3, 0.85, i, PETALS[(i // 5 + j) % 4])
    return m


def th_litter(v):
    m = th_model(32, 32, 1.5)
    rng = random.Random(70 + v)
    x, y, z = grid(m)
    for i in range(26 + v * 8):
        px, py, a = rng.gauss(0, 6.5), rng.gauss(0, 6.5), rng.uniform(0, math.pi)
        u, w = (x - px) * math.cos(a) + (y - py) * math.sin(a), -(x - px) * math.sin(a) + (y - py) * math.cos(a)
        m.fill((u / 1.5) ** 2 + (w / 0.9) ** 2 + (z / 0.9) ** 2 < 1, rng.choice(("th_petal", "th_petal", "th_petal2", "th_cream", "th_bloom")))
    return m


def th_petal(k):
    m = th_model(6, 6, 4)
    leaf(m, (-2, 0, 1), (2, 0, 1 + k * 0.7), 1.3, (("th_petal", "th_petal2", "th_bloom"), ("th_bloom", "th_petal", "th_cream"), ("th_cream", "th_petal", "th_cream"))[k], None, 0.7)
    return m


def th_stall():
    """Seedlings, fruit and cut flowers under one great leaf."""
    m = th_model(74, 44, 60)
    x, y, z = grid(m)
    rng = random.Random(8)
    for s in (-1, 1):
        line(m, [(s * 29, 13, 0), (s * 31, 12, 24), (s * 25, 8, 47)], 1.9, "th_bark", 1.2)
        line(m, [(s * 30, -11, 0), (s * 32, -12, 20), (s * 27, -9, 40)], 1.6, "th_bark2", 1.0)
        for i in range(6):
            leaf(m, (s * 31, 12, 8 + i * 6), (s * 31 + rng.uniform(-6, 6), 5 + rng.uniform(-3, 3), 12 + i * 6), 2.0, GREEN[i % 3], None, 1.0)
    for i, q in enumerate((-24, 24, -12, 12, 0)):         # the roof: five leaves laid over each other
        leaf(m, (q * 0.8, 15, 47 + i * 0.7), (q * 1.25, -20, 40 - abs(q) * 0.12), 10.5, GREEN[i % 2], None, 7, 3, (1, 0, 0), 0.5)
    m.block(-27, -10, 0, 27, 1, 13, "th_bark", r=3)
    m.fill((np.abs(x) < 26.6) & (y < -9) & (y > -10.6) & (z > 1) & (z < 12) & (np.mod(np.floor(x / 2.5) + np.floor(z / 2), 2) < 1), "th_oat2")
    m.block(-28, -11, 13, 28, 2, 14.5, "th_oat", r=3)
    for i in range(6):
        q = -22.5 + i * 9
        if i % 3 == 0:                                    # fruit in a bowl
            m.fill((np.hypot(x - q, y + 5) < np.interp(z, [14.5, 18], [2.2, 4])) & (z > 14.5) & (z < 18), "th_teal")
            for o in range(6):
                ball(m, (q + math.cos(o) * 2, -5 + math.sin(o) * 2, 18.6), 1.5, ("th_eye", "th_petal", "th_lime")[o % 3])
            ball(m, (q, -5, 20), 1.6, "th_petal")
        elif i % 3 == 1:                                  # a seedling
            m.fill((np.hypot(x - q, y + 5) < 2.6) & (z > 14.5) & (z < 18.5), "th_terra")
            for o in range(5):
                a = o * TAU / 5
                leaf(m, (q, -5, 18), (q + math.cos(a) * 4.4, -5 + math.sin(a) * 4, 23), 1.4, GREEN[o % 3], None, 1.4)
            flower(m, (q, -5, 23), 2.6, 6, 0.3, 0.9, i, PETALS[i % 4])
        else:                                             # cut flowers in a jar
            m.fill((np.hypot(x - q, y + 5) < 2.2) & (z > 14.5) & (z < 20), "th_teal2")
            for o in range(5):
                a = o * TAU / 5
                e = (q + math.cos(a) * 3.2, -5 + math.sin(a) * 2.6, 26 + o % 2 * 2)
                m.bar((q, -5, 19), e, 0.45, "th_lime2")
                flower(m, e, 2.6, 6, 0.3, 0.9, o, PETALS[(o + i) % 4])
    for i in range(5):
        q = -22 + i * 11
        line(m, [(q, -13, 40), (q, -13, 34)], 0.45, "th_lime2")
        ball(m, (q, -13, 32.6), 1.8, "th_eye" if i % 2 else "th_bloom")
    return m


def th_lamp():
    """A flower somebody lights in the dark: petals up round a warm heart."""
    m = th_model(26, 26, 22)
    for i in range(6):
        a = TAU * i / 6
        leaf(m, (0, 0, 3), (math.cos(a) * 11, math.sin(a) * 11, 6), 2.6, GREEN[i % 3], None, 1.5)
    for ri, (n, r, h) in enumerate(((6, 8.5, 11), (5, 5.5, 14))):
        for i in range(n):
            a = TAU * i / n + ri * 0.5
            leaf(m, (0, 0, 4), (math.cos(a) * r, math.sin(a) * r, h), 2.6, PETALS[0 if ri == 0 else 3], "th_cream", -1.6, 1)
    ball(m, (0, 0, 8), 2.8, "th_eye")
    return m


# ================================================= what you take home with you


def plinth(m, r, mats, z=3):
    x, y, _ = grid(m)
    d = np.hypot(x, y)
    zz = grid(m)[2]
    m.fill((d < r) & (zz < z - 1), mats[0])
    m.fill((d < r - 0.9) & (zz < z), mats[1])
    m.fill((np.abs(d - r + 0.4) < 0.5) & (np.abs(zz - z + 1.2) < 0.4), "gold")


def bells():
    """Three glass bells on a rack of plum wood."""
    m = new(27, 13, 30)
    x, y, z = grid(m)
    m.block(-12, -4.5, 0, 12, 4.5, 2, "oru_plum3", r=2)
    m.block(-11.4, -4, 2, 11.4, 4, 2.8, "oru_lilac2", r=2)
    for s in (-1, 1):
        tube(m, [(s * 10.5, 0, 2), (s * 11.6, 0, 13), (s * 9.4, 0, 25)], 1.2, "oru_plum", 0.9)
        ball(m, (s * 9.4, 0, 26), 1.3, "gold")
    tube(m, [(-9.6, 0, 24.6), (0, 0, 27), (9.6, 0, 24.6)], 0.9, "oru_plum", 0.9)
    for i, (q, r) in enumerate(((-6, 2.9), (0.4, 3.7), (6.6, 2.5))):
        top = 26.6 - abs(q) * 0.24
        m.bar((q, 0, top), (q, 0, top - 3), 0.35, "gold")
        bell(m, (q, 0, top - 3), r, i)
    return m


def lamp():
    """A wishing lantern, tied down by its thread to a dish of gold."""
    m = new(18, 18, 36)
    plinth(m, 7, ("oru_plum3", "oru_lilac2"))
    f = or_float(0)
    zz = 13 * 2
    a = f.g
    cx, cy = (m.sx - a.shape[0]) // 2, (m.sy - a.shape[1]) // 2
    dst = m.g[cx:cx + a.shape[0], cy:cy + a.shape[1], zz:zz + a.shape[2]]
    src = a[:, :, :dst.shape[2]]
    dst[src != 0] = src[src != 0]
    line(m, [(0, 0, 3), (1.6, 0, 7), (-1.2, 0, 11), (0.3, 0, 16)], 0.45, "gold")
    for i in range(5):
        a = TAU * i / 5
        ball(m, (math.cos(a) * 4.6, math.sin(a) * 4.6, 3.6), 0.9, GLASS[i % 3][0])
    return m


def tree():
    """The Bell Tree, small enough to carry."""
    m = new(30, 30, 44)
    plinth(m, 11, ("oru_plum3", "oru_lilac2"), 3)
    tube(m, [(0, 0, 2), (1.2, 0.4, 12), (-0.6, 0, 22), (0.4, 0, 34)], 2.3, "oru_plum", 0.9)
    rng = random.Random(4)
    k = 0
    for ri, (z0, far, n) in enumerate(((14, 12.5, 6), (21, 10, 5), (28, 6.6, 4))):
        for i in range(n):
            a = TAU * i / n + ri * 0.55
            e = (math.cos(a) * far, math.sin(a) * far, z0 + 7 - ri)
            tube(m, [(0, 0, z0), (math.cos(a) * far * 0.55, math.sin(a) * far * 0.55, z0 + 7.5 - ri), e], 0.9, "oru_plum2", 0.5)
            m.bar(e, (e[0], e[1], e[2] - 1.6), 0.3, "gold")
            bell(m, (e[0], e[1], e[2] - 1.6), 1.9 + 0.5 * rng.random() - ri * 0.2, k)
            k += 1
    bell(m, (0.4, 0, 41), 2.2, 0)
    ball(m, (0.4, 0, 42), 1.1, "gold")
    return m


def pot():
    """One flower out of the beds, in a woven pot."""
    m = th_model(26, 26, 32)
    x, y, z = grid(m)
    d = np.hypot(x, y)
    r = np.interp(z, [0, 5, 9, 10], [5.2, 7.0, 6.4, 6.9])
    pot_ = (z < 10) & (d < r)
    m.fill(pot_, "th_oat2")
    m.fill(pot_ & (np.mod(np.floor(np.arctan2(y, x) * 18 / TAU) + np.floor(z / 1.5), 2) < 1), "th_oat")
    m.fill((d < 7.2) & (np.abs(z - 9.4) < 0.7) & (d > 5.8), "th_copper")
    m.fill((d < 5.8) & (z > 8) & (z < 9.6), "th_bark2")
    rng = random.Random(9)
    for i in range(16):
        a = i * 2.4
        leaf(m, (math.cos(a) * 2.5, math.sin(a) * 2.5, 9), (math.cos(a) * 10, math.sin(a) * 10, rng.uniform(11, 18)), 2.1, GREEN[i % 3], None, 2.4)
    for i in range(6):
        a = i * TAU / 6 + 0.3
        q = (math.cos(a) * 6.5, math.sin(a) * 6.5, 17 + (i % 3) * 1.6)
        m.bar((q[0] * 0.3, q[1] * 0.3, 9), q, 0.5, "th_lime2")
        flower(m, q, 3.6, 6, 0.3, 0.85, i, PETALS[i % 4])
    m.bar((0, 0, 9), (0, 0, 23), 0.7, "th_lime2")
    flower(m, (0, 0, 23.5), 7.4, 8, 0.45, 0.8, 1, PETALS[0])
    ball(m, (0, 0, 25), 1.9, "th_eye")
    return m


def garland():
    """A small gate of living wood."""
    m = th_model(34, 16, 40)
    rng = random.Random(6)
    for s in (-1, 1):
        m.block(s * 12 - 4, -4, 0, s * 12 + 4, 4, 4, "th_terra", r=2)
        m.block(s * 12 - 3.2, -3.2, 3, s * 12 + 3.2, 3.2, 4.6, "th_bark2", r=2)
    w = [(math.cos(math.pi * t / 30.0) * 12.4, math.sin(t * 0.7) * 1.2, 5 + 28 * math.sin(math.pi * t / 30.0) ** 0.6) for t in range(31)]
    line(m, w, 1.5, "th_bark", 1.5)
    line(m, [(p[0] * 0.94, -p[1], p[2] - 1) for p in w], 1.0, "th_deep2", 1.0)
    for i, p in enumerate(w):
        for q in range(4):
            a = rng.uniform(0, TAU)
            leaf(m, p, (p[0] + math.cos(a) * 4.6, p[1] + rng.uniform(-5, 4), p[2] + math.sin(a) * 4.4), 1.7, GREEN[(i + q) % 3], None, 0.7)
        if i % 3 == 1:
            flower(m, (p[0], p[1] - 3.4, p[2]), 3.5 - (i % 2) * 0.8, 6, 0.3, 0.88, i, PETALS[(i // 3) % 4])
    return m


def jar():
    """A glass jar with a festival's worth of petals in it."""
    m = th_model(18, 18, 26)
    x, y, z = grid(m)
    d = np.hypot(x, y)
    r = np.interp(z, [0, 2, 5, 14, 18, 20], [4.8, 6.4, 7.0, 6.8, 5.0, 4.8])
    body = (z < 20) & (d < r)
    n = np.random.default_rng(3).random(m.g.shape)
    n = np.repeat(np.repeat(np.repeat(n[::3, ::3, ::2], 3, 0), 3, 1), 2, 2)[:m.g.shape[0], :m.g.shape[1], :m.g.shape[2]]
    for i, c in enumerate(("th_petal", "th_petal2", "th_bloom", "th_cream", "th_petal")):
        m.fill(body & (z < 15.5) & (n >= i / 5.0) & (n < (i + 1) / 5.0), c)
    m.fill(body & (z >= 15.5), "oru_pale")
    m.fill(body & (d > r - 0.6) & (np.mod(np.arctan2(y, x) * 8 / TAU, 1) < 0.10), "th_cream2")
    m.fill((d < 5.4) & (np.abs(z - 19) < 1), "th_copper")
    m.fill((d < 5.0) & (z > 20) & (z < 22.5), "th_oat")
    m.fill((d < 5.0) & (z > 20) & (z < 22.5) & (np.mod(np.floor(np.arctan2(y, x) * 12 / TAU), 2) < 1), "th_oat2")
    flower(m, (0, -6.6, 18.6), 2.8, 6, 0.3, 0.9, 0, PETALS[3])
    for i in range(6):
        a = i * 1.1 + 0.4
        m.fill(((x - math.cos(a) * 7.6) / 1.4) ** 2 + ((y - math.sin(a) * 7.4) / 0.9) ** 2 + (z / 0.9) ** 2 < 1, ("th_petal", "th_bloom")[i % 2])
    return m


def daughter():
    """The Great Bloom's own seedling, in a glazed bowl."""
    m = th_model(34, 34, 36)
    x, y, z = grid(m)
    d = np.hypot(x, y)
    r = np.interp(z, [0, 2, 7, 9], [5, 7.5, 10.4, 10.8])
    m.fill((z < 9) & (d < r), "th_teal2")
    m.fill((z < 9) & (d < r) & (np.abs(np.mod(z, 4) - 2) < 0.5), "th_teal")
    m.fill((np.abs(d - 10.3) < 0.8) & (np.abs(z - 8.6) < 0.7), "gold")
    m.fill((d < 9.4) & (z > 7) & (z < 8.8), "th_deep2")
    for i in range(8):
        a = TAU * i / 8 + 0.2
        leaf(m, (math.cos(a) * 2, math.sin(a) * 2, 8.5), (math.cos(a) * 15.5, math.sin(a) * 15.5, 11 + 3 * (i % 2)), 3.4, GREEN[i % 3], None, 4, 1)
    line(m, [(0, 0, 8), (0.8, 0, 13), (0, 0, 17)], 2.0, "th_deep2", 1.5)
    c = np.array((0, 0, 17.0))
    for ri, (n, far, up, mats) in enumerate(((8, 14.5, 6.0, PETALS[0]), (7, 10.5, 9.5, ("th_petal", "th_petal2", "th_bloom")), (5, 6.0, 11.5, PETALS[3]))):
        for i in range(n):
            a = TAU * i / n + ri * 0.4
            leaf(m, c, c + (math.cos(a) * far, math.sin(a) * far, up), far * 0.33, mats, "th_cream" if ri < 2 else "th_eye", -far * 0.18, 1, (-math.sin(a), math.cos(a), 0), 0.6)
    for i in range(9):
        a = i * 2.4
        q = c + (math.cos(a) * 2.6, math.sin(a) * 2.6, 12 + i % 3)
        m.bar(c, q, 0.4, "th_cream")
        ball(m, q, 1.0, "th_eye")
    return m


# ================================================================ export


def strips(m, name, n=3):
    """Cut m into n equal strips, west to east, each with a cell of the next
    ones on its sides so that no seam shows.
    """
    w = m.sx // n
    assert w * n == m.sx and w % 2 == 0, name
    deep = max(2, int(m.heights().max()))
    for i in range(n):
        p = finer.Model(w / 2 + 1, m.sy / 2, deep / 2)
        p.book, p.soft = m.book, False
        p.g = np.pad(m.g, ((1, 1), (0, 0), (0, 0)))[i * w:(i + 1) * w + 2, :, :deep].copy()
        p.export("%s_%d" % (name, i), blend=False, preview=False)
        print("%-24s %dx%dx%d" % ("%s_%d" % (name, i), p.sx, p.sy, p.sz))


def models():
    out = {"vx_fest_or_arch": (or_arch, 3), "vx_fest_or_string": (or_string, 0), "vx_fest_or_tree": (or_tree, 4), "vx_fest_or_dais": (or_dais, 3),
           "vx_fest_or_pad": (lambda: or_pad(False), 0), "vx_fest_or_pad_on": (lambda: or_pad(True), 0), "vx_fest_or_stall": (or_stall, 0),
           "vx_fest_th_arch": (th_arch, 3), "vx_fest_th_string": (th_string, 0), "vx_fest_th_bowl": (th_bowl, 3), "vx_fest_th_vine": (th_vine, 0), "vx_fest_th_stall": (th_stall, 0)}
    for i in range(3):
        out["vx_fest_or_float%d" % i] = (lambda i=i: or_float(i), 0)
        out["vx_fest_th_petal%d" % i] = (lambda i=i: th_petal(i), 0)
        e = "_v%d" % (i + 1) if i else ""
        out["vx_fest_th_bed" + e] = (lambda i=i: th_bed(i), 0)
        out["vx_fest_th_litter" + e] = (lambda i=i: th_litter(i), 0)
    for i in range(4):
        out["vx_fest_th_bloom%d" % i] = (lambda i=i: th_bloom(i), 3)
        out["vx_fest_th_gold%d" % i] = (lambda i=i: th_bloom(i, True), 3)
    out["vx_fest_step"] = (lambda: or_pad(True), 0)
    for k, fn in {"th_lamp": th_lamp, "bells": bells, "lamp": lamp, "tree": tree, "pot": pot, "garland": garland, "jar": jar, "bloom": daughter}.items():
        out["vx_fest_" + k] = (fn, 0)
    return out


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    for n, (fn, cut) in models().items():
        if want and not any(n.startswith(w) or n[3:].startswith(w) for w in want):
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
