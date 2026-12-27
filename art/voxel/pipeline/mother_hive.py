"""Aboard the Vharr's mothership and war base: what stands on their decks, grown
and not built (mother_deck.gd and warbase_raid.gd, through md()). Black shell,
bone, wax and a red light inside, as in the halls round them (hive_halls.py):
the other two fleets' pieces are in mother_decks.py, at the same sizes.

    python3 art/voxel/pipeline/mother_hive.py [piece ...]      then import in Godot

Out: vx_hh_md_<piece>, book "nest", fine voxels.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import mother_decks as MD  # noqa: E402
from prison_ship import grid  # noqa: E402
from vharr_larder import hexes  # noqa: E402
from vharr_nest import M, blob, curve, new, noise, tube  # noqa: E402

TAU = math.tau


# ------------------------------------------------------------------ helpers


def shell(m, on, seed, worn=0.62):
    """Black shell with a paler sheen where it is rubbed."""
    m.fill(on, "vn_shell")
    m.fill(on & (noise(m, 6, seed) > worn), "vn_shell2")


def horn(m, pts, r0, r1, mat="vn_bone2", tip="vn_bone"):
    """A horn or claw, pale at the point."""
    tube(m, pts, r0, mat, r1)
    k = max(1, len(pts) // 3)
    r = r0 + (r1 - r0) * (len(pts) - 1 - k) / (len(pts) - 1)
    tube(m, pts[-k - 1:], r, tip, r1)


def ribbed(m, pts, r, seed, step=2, mat="vn_shell2", ring="vn_edge", r1=None):
    """A limb with a ring round it every few points."""
    r1 = r if r1 is None else r1
    tube(m, pts, r, mat, r1)
    n = len(pts) - 1
    for i in range(1, n, step):
        x, y, z = pts[i]
        m.dot(x, y, z, ring, r + (r1 - r) * i / n + 0.3)


def sac(m, c, r, glow="red_glow_dim", skin="vn_heart2", seed=1):
    """A lit sac held in dark skin: veined, brighter where it faces you."""
    X, Y, Z = grid(m)
    d = ((X - c[0]) / r[0]) ** 2 + ((Y - c[1]) / r[1]) ** 2 + ((Z - c[2]) / r[2]) ** 2
    m.fill(d <= 1, skin)
    n = noise(m, 3.5, seed)
    m.fill((d <= 1) & (np.abs(n - 0.5) > 0.045), glow)
    m.fill(((X - c[0] + r[0] * 0.3) / r[0]) ** 2 + ((Y - c[1] + r[1] * 0.8) / r[1]) ** 2 + ((Z - c[2] - r[2] * 0.4) / r[2]) ** 2 < 0.09, "vn_heart3", only_solid=True)


def roots(m, n, a, b, z, seed, r=1.2, mat="vn_shell2", start=0.0):
    """Roots that grip the floor all round an a by b foot."""
    rnd = random.Random(seed)
    for k in range(n):
        t = start + k * TAU / n + rnd.uniform(-0.1, 0.1)
        x, y = math.cos(t), math.sin(t)
        q = rnd.uniform(0.9, 1.0)
        tube(m, curve((a * 0.62 * x, b * 0.62 * y, z), (a * 0.9 * x, b * 0.9 * y, z * 0.8), (a * q * x, b * q * y, 0.4), 6), r, mat, r * 0.5)


def eyes(m, pts, r=0.9, mat="vn_yolk"):
    for x, y, z in pts:
        m.dot(x, y, z, "vn_deep", r + 0.5)
        m.dot(x, y - r * 0.6, z, mat, r)


# ================================================================= harbour


def pad():
    m = new(108, 58, 4)
    X, Y = m.xy()
    a = np.arctan2(Y * 1.9, X)
    r = np.hypot(X, Y * 1.9)
    edge = 50 + 2.5 * np.sin(a * 5) + 1.5 * np.sin(a * 9 + 1)
    n = noise(m, 9, 3)[:, :, 0]
    fine = noise(m, 3.4, 4)[:, :, 0]
    u = r / edge
    ins = u < 1
    m.col(ins, 0, 1.5, "vn_shell")
    m.col(ins & (n > 0.56), 1, 1.5, "vn_shell2")
    d, _ = hexes(X + 60, Y + 40, 7.0, 6.0)               # its skin is cells, flattened by the weight of ships
    m.col(ins & (u > 0.34) & (d > 0.86), 1, 1.5, "vn_deep")
    m.col(ins & (u > 0.34) & (d < 0.3) & (fine > 0.6), 1, 1.5, "vn_edge")
    for k in range(12):                                  # veins to the middle, thinner as they go out
        t = k * TAU / 12
        pts = []
        for q in range(14, 47, 2):
            b = t + 0.09 * math.sin(q * 0.35 + k)
            pts.append((q * math.cos(b), q * math.sin(b) / 1.9, 1.2))
        tube(m, pts, 1.3, "vn_heart2", 0.6)
        tube(m, [(x, y, 1.7) for x, y, z in pts], 0.65, "red_glow_dim", 0.35)
        if k % 2:
            q = pts[8]
            b = t + 0.22
            tube(m, [(q[0], q[1], 1.4), (42 * math.cos(b), 42 * math.sin(b) / 1.9, 1.2)], 0.5, "vn_vein2")
    lip = ins & (u > 0.92)
    m.col(lip, 1, 2.5 , "vn_shell2")
    m.col(lip & (np.abs(np.sin(a * 32)) > 0.86), 2, 3, "vn_bone2")                       # teeth along the lip
    m.col(ins & (u > 0.9) & (u < 0.925), 1, 2, "vn_rim")
    mid = r < 15 + 1.5 * np.sin(a * 7)
    m.col(mid, 1, 1.5, "vn_heart2")
    m.col(mid & (np.abs(np.sin(a * 11 + r * 0.25)) < 0.3), 1, 1.5, "vn_heart")
    m.col((r < 4.5), 1, 2, "vn_deep")
    m.col(np.abs(r - 5.2) < 0.9, 1, 2, "vn_rim")
    for k in range(8):
        t = (k + 0.5) * TAU / 8
        e = 47 + 2.5 * math.sin(t * 5) + 1.5 * math.sin(t * 9 + 1)
        x, y = e * math.cos(t), e * math.sin(t) / 1.9
        m.dot(x, y, 2, "vn_shell2", 2.0)
        m.dot(x, y, 3, "vn_yolk", 1.1)
    return m


# =================================================================== works


def core_base():
    """A nest of roots and arteries; the heart sits in it."""
    m = new(66, 48, 36)
    X, Y, Z = grid(m)
    n = noise(m, 8, 5)
    shell(m, (X / 29) ** 2 + (Y / 20.5) ** 2 + (Z / 8) ** 2 + (n - 0.5) * 0.25 < 1, 6)
    bowl = (X / 19) ** 2 + (Y / 13) ** 2 + ((Z - 9) / 6.5) ** 2 < 1
    m.fill(bowl, "vn_heart2")
    m.fill(bowl & (noise(m, 4, 7) > 0.55), "vn_heart")
    m.fill((X / 15) ** 2 + (Y / 10) ** 2 + ((Z - 14) / 5) ** 2 < 1, 0)
    rnd = random.Random(3)
    for k in range(11):                                  # great roots, ringed
        a = k * TAU / 11 + 0.2
        x, y = math.cos(a), math.sin(a)
        top = 10 + rnd.random() * 4
        ribbed(m, curve((16 * x, 11 * y, 8), (25 * x, 17 * y, top + 5), (31 * x, 22 * y, 0.6), 13), 2.0, 4, 2, r1=1.0)
        if y > 0.1:                                      # bones hold it from behind, bent in over it
            horn(m, curve((27 * x, 19 * y, 3), (29 * x, 21 * y, 24), (13 * x, 11 * y, 33), 12), 1.7, 0.4)
    for x in (-14, -9, -4, 1, 6, 11):                    # arteries, down to the deck
        tube(m, curve((x * 0.6, -10, 11), (x * 0.95, -15, 12), (x * 1.1, -20.5, 0.8), 8), 1.1, "vn_heart2", 0.9)
        tube(m, curve((x * 0.6, -10.4, 11.6), (x * 0.95, -15.6, 12.4), (x * 1.1, -21, 1.3), 8), 0.55, "vn_vein2", 0.4)
    for x, y in ((-20, -11), (19, -12), (-23, 3), (23, 4)):
        sac(m, (x, y, 8), (2.6, 2.4, 2.8), seed=int(x) + 40)
    return m


def core():
    """The heart itself; it beats (_draw_core)."""
    m = new(36, 28, 33)
    X, Y, Z = grid(m)
    n = noise(m, 7, 8)
    lobe = lambda c, r: ((X - c[0]) / r[0]) ** 2 + ((Y - c[1]) / r[1]) ** 2 + ((Z - c[2]) / r[2]) ** 2 + (n - 0.5) * 0.2 < 1
    big, small = lobe((-3, 0, 13.5), (11, 10, 13)), lobe((6, 1, 16), (9, 9, 11))
    on = big | small
    m.fill(on, "vn_heart2")
    fib = np.sin(X * 0.9 + Z * 0.6 + n * 9)              # muscle runs slantwise round it
    m.fill(on & (fib > 0.1), "vn_heart")
    m.fill(on & (fib > 0.86), "vn_heart3")
    m.fill(on & (np.abs(X - 2.4 - (Z - 14) * 0.24) < 0.8), "vn_deep")                    # the cleft between its halves
    w = noise(m, 10, 9)
    m.fill(on & (np.abs(w - 0.5) < 0.022), "red_glow")
    m.fill(on & (np.abs(w - 0.36) < 0.014), "red_glow_dim")
    for p, r in ((curve((-6, 1, 23), (-8, 3, 33), (-15, 4, 30), 9), 2.2), (curve((4, 2, 24), (4, 4, 34), (14, 4, 30), 9), 2.2), (curve((-1, 0, 25), (-1, 1, 29), (0, 1, 32), 6), 1.8)):
        ribbed(m, p, r, 2, 2, "vn_heart2", "vn_tendon2", r * 0.8)
        m.dot(p[-1][0], p[-1][1], p[-1][2], "vn_deep", r * 0.55)
    for x0, z0, x1, z1 in ((-9, 20, -12, 8), (-2, 24, -5, 9), (9, 22, 12, 11), (5, 15, 7, 7)):                                # white cords over it
        pts = []
        for t in np.linspace(0, 1, 9):
            x, z = x0 + (x1 - x0) * t + math.sin(t * 7) * 0.7, z0 + (z1 - z0) * t
            col = np.nonzero(m.g[int((x + 18) * 2), :, int(z * 2)])[0]
            if len(col):
                pts.append((x, col[0] / 2 - 14 + 0.2, z))
        tube(m, pts, 0.55, "vn_tendon", 0.35)
    return m


def engine():
    """A gland, ringed like a grub, that breathes fire at its west end."""
    m = new(48, 32, 28)
    X, Y, Z = grid(m)
    r = np.hypot(Y, Z - 12)
    prof = 10 + 1.6 * np.abs(np.sin(X * 0.4)) - np.clip(X - 8, 0, 20) * 0.5
    on = (np.abs(X) < 20.5) & (r < prof) & ((X < 17) | (r < prof - (X - 17) * 1.2))
    shell(m, on, 14)
    ang = np.arctan2(Z - 12, -Y)
    fold = np.abs(np.sin(X * 0.4))
    m.fill(on & (r > prof - 1.2) & (fold > 0.93), "vn_edge")
    m.fill(on & (r > prof - 1.4) & (fold < 0.16), "vn_rim")
    m.fill(on & (r > prof - 1) & (np.abs(np.sin(ang * 7)) < 0.09) & (fold > 0.2), "vn_deep")
    mouth = (X < -19) & (r < 10.4 - (X + 23) * 0.25)
    m.fill(mouth & (X > -23.5), "vn_heart2")
    m.fill(mouth & (r < 8), 0)
    m.fill((X < -18.5) & (X > -20) & (r < 8), "red_glow_dim")
    m.fill((X < -18.5) & (X > -21.5) & (r < 4.4 + (X + 20)), "red_glow")
    for k in range(11):                                  # teeth round it
        a = k * TAU / 11
        horn(m, [(-21, 9.4 * math.cos(a), 12 + 9.4 * math.sin(a)), (-22.6, 8 * math.cos(a), 12 + 8 * math.sin(a)), (-23.2, 6 * math.cos(a), 12 + 6 * math.sin(a))], 1.0, 0.3)
    for x in (-12, -4, 4):
        sac(m, (x, -9.6, 13), (2.4, 2.4, 3.6), seed=int(x) + 30)
        for s in (-1, 1):                                # claws it holds the deck with
            horn(m, curve((x + 2, s * 9, 9), (x + 3, s * 14.5, 9), (x + 3, s * 14, 0.8), 8), 1.4, 0.5, "vn_shell2", "vn_bone2")
    for y in (-5, 0, 5):                                 # feeders along its back
        ribbed(m, curve((16, y * 0.6, 15), (11, y * 1.1, 27), (-2, y * 0.8, 22.5), 11), 1.0, 3, 2, "vn_heart2", "vn_tendon2")
    horn(m, curve((18, 0, 10), (23, 0, 9), (22, 0, 1), 7), 2.4, 0.6, "vn_shell2", "vn_bone2")
    return m


# ==================================================================== guns


def gun(south=False):
    """A throat that spits."""
    m = new(44, 64, 30)
    X, Y, Z = grid(m)
    n = noise(m, 8, 17)
    x2, y2 = m.xy()
    a = np.arctan2(y2 + 8, x2)
    foot = np.hypot(x2, y2 + 8)
    m.col(foot < 18 + 1.0 * np.sin(a * 9), 0, 2, "vn_shell")
    m.col((foot < 18) & (foot > 16.2), 1.5, 3, "vn_shell2")
    m.col((foot < 17.8) & (foot > 16.4) & (np.abs(np.sin(a * 14)) > 0.9), 2.5, 3.5, "vn_bone2")
    m.col((foot < 15.6) & (foot > 14.6), 1.5, 2, "vn_deep")
    body = (X / 13) ** 2 + ((Y + 9) / 13) ** 2 + ((Z - 11) / 10.5) ** 2 + (n - 0.5) * 0.14 < 1
    shell(m, body & (Z > 1), 18)
    row = np.floor((Y + 0.5 * np.abs(X)) / 3.2)          # plates, one over the next
    lap = np.mod((Y + 0.5 * np.abs(X)) / 3.2, 1)
    m.fill(body & (lap < 0.16) & (Z > 9), "vn_edge")
    m.fill(body & (lap > 0.86) & (Z > 9), "vn_deep")
    m.fill(body & (np.abs(X) < 0.8) & (Z > 16) & (row % 1 == 0) & (lap > 0.3) & (lap < 0.7), "vn_bone2")
    rr = np.hypot(X, Z - 15)
    ring = np.mod(Y + 40, 4) / 4
    neck = 7.4 - (Y + 4) * 0.11 + 1.0 * np.sin(ring * np.pi)
    thr = (Y > -4) & (Y < 28) & (rr < neck)
    shell(m, thr, 19)
    m.fill(thr & (ring < 0.18), "vn_rim")
    m.fill(thr & (ring > 0.42) & (ring < 0.6), "vn_edge")
    lips = (Y > 27) & (Y < 31) & (rr < 5.6 + (Y - 27) * 0.35)
    m.fill(lips, "vn_heart2")
    m.fill(lips & (rr < 4.4), 0)
    m.fill((Y > 27) & (Y < 28.5) & (rr < 4.4), "red_glow")
    for k in range(8):
        t = (k + 0.5) * TAU / 8
        horn(m, [(6 * math.cos(t), 28, 15 + 6 * math.sin(t)), (6.4 * math.cos(t), 30, 15 + 6.4 * math.sin(t)), (4.8 * math.cos(t), 31.6, 15 + 4.8 * math.sin(t))], 0.9, 0.3)
    for s in (-1, 1):                                    # legs, and what it spits with
        ribbed(m, curve((s * 9, -18, 8), (s * 17, -13, 22), (s * 6, 4, 18), 12), 1.8, 2, 2, r1=1.1)
        horn(m, curve((s * 10, -4, 12), (s * 19, 0, 13), (s * 18.5, 3, 0.8), 9), 1.7, 0.5, "vn_shell2", "vn_bone2")
        horn(m, curve((s * 9, -18, 10), (s * 17, -23, 13), (s * 16.5, -22, 0.8), 9), 1.7, 0.5, "vn_shell2", "vn_bone2")
        for y, q in ((-14, 1.9), (-9, 2.3), (-3.5, 1.9)):    # along its flanks, never in pairs at the back: that made a face
            sac(m, (s * 12.4, y, 12), (q * 0.8, q, q), seed=20 + s)
    pucker = (np.hypot(X, Z - 11) < 4.8) & (Y < -17)     # where it is fed
    m.fill(pucker & (m.g > 0), "vn_heart2")
    m.fill(pucker & (np.abs(np.sin(np.arctan2(Z - 11, X) * 5)) < 0.3), "vn_deep", only_solid=True)
    if south:
        m.g = m.g[:, ::-1].copy()
    return m


def shells():
    m = new(20, 26, 18)
    blob(m, (0, 0, 0), (8.6, 11, 4.6), "vn_shell", 0.3, 20)
    roots(m, 9, 9.4, 12, 3, 5, 1.0)
    rnd = random.Random(4)
    for i, (x, y, r) in enumerate(((-3, 6, 3.7), (3.4, 6.5, 3.3), (3.4, -0.6, 4.0), (-3.6, -0.4, 3.6), (0.2, -6, 3.8))):         # eggs that burst
        X, Y, Z = grid(m)
        d = ((X - x) / r) ** 2 + ((Y - y) / r) ** 2 + ((Z - 6.5) / (r + 1.8)) ** 2
        on = d < 1
        m.fill(on, "vn_heart2")
        m.fill(on & (np.abs(np.sin(np.arctan2(Y - y, X - x) * 3 + Z * 0.3)) < 0.16), "vn_shell2")
        m.fill((((X - x) / (r * 0.55)) ** 2 + ((Z - 7.4) / (r * 0.8)) ** 2 < 1) & on & (Y < y), "red_glow_dim")
        m.dot(x + rnd.uniform(-0.5, 0.5), y - r * 0.85, 8.4, "red_glow", 0.8)
        m.dot(x, y, 6.5 + r + 1.8, "vn_shell2", 1.0)
    return m


# ================================================================== street


def column():
    m = new(22, 18, 58)
    X, Y, Z = grid(m)
    k = np.abs(Z / 56 - 0.45)
    a = np.arctan2(Y, X - 1.4 * np.sin(Z * 0.13))
    n = noise(m, 7, 23)
    r = 3.4 + 12 * k ** 2.1 + (n - 0.5) * 0.8
    tw = np.sin(a * 5 + Z * 0.11)                        # sinews wound round it
    r = r + 0.5 * tw
    on = (np.hypot((X - 1.4 * np.sin(Z * 0.13)) / np.minimum(r, 9.6), Y / np.minimum(r, 7.6)) < 1) & (Z < 57)
    shell(m, on, 24)
    m.fill(on & (tw > 0.8), "vn_edge")
    m.fill(on & (tw < -0.88), "vn_deep")
    m.fill(on & (Z > 53) & (tw > 0.2), "vn_shell2")
    m.fill(on & (np.mod(Z, 9.5) < 0.6) & (k < 0.36), "vn_rim")
    for i, z in enumerate(range(11, 47, 9)):
        x = 1.4 * math.sin(z * 0.13)
        sac(m, (x, -3.6, z), (1.7, 1.8, 2.8), seed=25 + i)
        for s in (-1, 1):                                # lids of bone
            tube(m, curve((x, -4.2, z + 3.6), (x + s * 3.4, -4.8, z), (x, -4.2, z - 3.6), 8), 0.5, "vn_bone2")
    roots(m, 9, 10, 8, 4, 26, 1.2)
    for t in (3.7, 4.4, 5.1, 5.8):                       # talons under the roof
        horn(m, curve((8 * math.cos(t), 6 * math.sin(t), 55), (9.6 * math.cos(t), 8 * math.sin(t), 50), (6 * math.cos(t), 6.4 * math.sin(t), 46), 7), 1.0, 0.3)
    return m


def banner():
    """A flayed skin on a standard of bone."""
    m = new(22, 9, 52)
    X, Y, Z = grid(m)
    blob(m, (0, 1, 0), (4, 3.4, 3), "vn_shell", 0.4, 27)
    ribbed(m, [(0.4 * math.sin(z * 0.3), 1.6, z) for z in range(1, 48, 2)], 0.8, 5, 3, "vn_bone2", "vn_bone")
    for s in (-1, 1):
        horn(m, curve((0, 1.4, 44.5), (s * 6, 1.2, 44), (s * 10, 0.8, 48.5), 9), 1.0, 0.3)
    wave = 0.4 - 1.2 * np.sin(Z * 0.22 + X * 0.35)
    foot = 10 + 3.2 * np.sin(X * 1.35 + 0.6) + 2 * np.sin(X * 0.5)
    side = 7.8 - 0.8 * np.abs(np.sin(Z * 0.33)) - np.clip(24 - Z, 0, 20) * 0.1
    skin = (np.abs(X) < side) & (Z < 44.5) & (Z > foot) & (np.abs(Y - wave) < 0.5)
    m.fill(skin, "vn_flesh2")
    n = noise(m, 8, 28)
    m.fill(skin & (n > 0.56), "vn_flesh")
    m.fill(skin & (n > 0.68), "vn_flesh3")
    m.fill(skin & (np.abs(noise(m, 11, 29) - 0.5) < 0.016), "vn_vein2")
    m.fill(skin & ((np.abs(X) > side - 0.9) | (Z < foot + 1)), "vn_deep")
    u, w = X, Z - 31                                     # their mark: two jaws and an eye
    m.fill(skin & (np.abs(np.abs(u) - 3.4 + 0.075 * w * w) < 0.75) & (np.abs(w) < 6), "red_glow_dim")
    m.fill(skin & (np.hypot(u / 0.9, w / 2.2) < 1), "red_glow")
    for x in (-6, -3, 0, 3, 6):                          # sewn on with sinew
        tube(m, [(x, 0, 43.2), (x + 0.4, 0.8, 45.2)], 0.45, "vn_tendon")
    return m


def garden():
    m = new(32, 24, 27)
    blob(m, (0, 0, 0), (13, 9.5, 5), "vn_shell", 0.35, 28)
    X, Y, Z = grid(m)
    m.fill((np.hypot(X / 11, Y / 7.6) < 1) & (Z > 3.2), "vn_flesh2", only_solid=True)
    m.fill((np.hypot(X / 11, Y / 7.6) < 1) & (Z > 3.2) & (noise(m, 3.4, 30) > 0.55), "vn_flesh3", only_solid=True)
    roots(m, 12, 14, 10.4, 4, 9, 1.0)
    rnd = random.Random(29)
    for i in range(12):                                  # stalks with a lit bulb, a collar of leaves of skin
        x, y = -9.5 + (i % 6) * 3.8 + rnd.uniform(-0.7, 0.7), (-3.6 if i < 6 else 3.6) + rnd.uniform(-1, 1)
        h = rnd.uniform(9, 14) if i < 6 else rnd.uniform(15, 23)
        q = (x + rnd.uniform(-2.4, 2.4), y - 1.4, h)
        tube(m, curve((x, y, 3), (x, y + 0.6, h * 0.8), q, 8), 0.75, "vn_shell2", 0.45)
        c = ("red_glow_dim", "vn_yolk", "red_glow")[i % 3]
        m.ellipsoid(q, (1.6, 1.5, 2.1), "vn_heart2" if c != "vn_yolk" else "vn_resin2")
        m.ellipsoid((q[0], q[1] - 0.5, q[2] + 0.3), (1.2, 1.3, 1.6), c)
        for k in range(4):
            t = k * TAU / 4 + i
            horn(m, [(q[0], q[1], q[2] - 1.8), (q[0] + 1.9 * math.cos(t), q[1] + 1.9 * math.sin(t), q[2] - 1), (q[0] + 2.4 * math.cos(t), q[1] + 2.4 * math.sin(t), q[2] + 1)], 0.5, 0.25, "vn_shell2", "vn_edge")
    for x, y in ((-6, -6.4), (0.5, -7), (7, -6)):        # little cups at the front
        m.cylinder((x, y, 3.4), 1.6, 1.6, "z", "vn_flesh3", r2=2.2)
        m.cylinder((x, y, 4.4), 1.3, 0.8, "z", "vn_acid")
    return m


def stall(v):
    """An open shell with things in it."""
    m = new(44, 26, 36)
    X, Y, Z = grid(m)
    rnd = random.Random(33 + v)
    u = np.hypot(X / 18.5, Z / 30)
    deep = 1 - (np.clip(Y - 9, -20, 20)) ** 2 * 0.0016
    hood = (u < deep) & (u > deep - 0.085) & (Y > -3) & (Y < 9.5)
    shell(m, hood, 34 + v)
    lap = np.mod(Y + 20 + 0.8 * np.sin(np.arctan2(Z, X) * 9), 3.2)
    m.fill(hood & (lap < 0.7), "vn_edge")
    m.fill(hood & (lap > 2.7), "vn_deep")
    back = (u < deep - 0.08) & (Y > 7.5) & (Y < 9.5)
    m.fill(back, "vn_flesh2")
    m.fill(back & (noise(m, 6, 35) > 0.55), "vn_flesh")
    d, who = hexes(X + 40, Z + 3, 6.4, 5.4)              # shelves are cells of wax
    comb = back & (Z > 4) & (u < 0.76) & (Y < 8.5)
    m.fill(comb, "vn_resin2")
    m.fill(comb & (d > 0.84), "vn_resin")
    cup = comb & (d < 0.74)
    m.fill(cup & (Y < 8.2), 0)
    lit = np.random.default_rng(5 + v).random(997)[np.mod(who.astype(int), 997)]
    m.fill(back & (d < 0.74) & (Y > 8.2) & (Z > 4) & (u < 0.76), "vn_deep")
    m.fill(back & (d < 0.74) & (Y > 8.2) & (Z > 4) & (u < 0.76) & (lit > 0.55), ("vn_resin3", "red_glow_dim", "vn_resin3")[v])
    for k in range(9):                                   # horns along the hood's edge
        t = math.radians(14 + k * 19)
        x, z = -17.6 * math.cos(t), 28.6 * math.sin(t)
        horn(m, [(x, -2, z), (x * 1.06, -4.4, z * 1.02), (x * 1.04, -6.4, z * 0.97 - 0.6)], 1.0, 0.3)
    blob(m, (0, -4, 1), (17, 6, 7), "vn_shell", 0.12, 36)                                                              # the counter
    m.fill((Z > 7) & (Y < 3) & (m.g == M["vn_shell"]), 0)
    m.fill((Z > 6) & (Z < 7) & (Y < 3), "vn_shell2", only_solid=True)
    for x in range(-13, 14, 5):
        horn(m, curve((x + 2.5, -8.4, 5.6), (x + 2.5, -10.6, 4), (x + 2.5, -10, 0.6), 6), 0.7, 0.35, "vn_shell2", "vn_edge")
    for i, x in enumerate(range(-13, 14, 5)):            # what is for sale
        if v == 0:                                       # jelly in cups, skewers
            m.cylinder((x, -5, 7), 1.7, 2.2, "z", "vn_bone2", r2=2.3)
            m.ellipsoid((x, -5, 9.2), (1.9, 1.9, 1.3), ("vn_acid", "red_glow_dim", "vn_egg")[i % 3])
        elif v == 1:                                     # teeth, claws and bone things
            m.ellipsoid((x, -5, 7), (2.2, 2.2, 0.9), "vn_flesh3")
            for k in range(3):
                horn(m, curve((x - 1 + k, -5, 7.4), (x - 1.6 + k * 1.4, -5.4, 10), (x - 0.4 + k * 1.3, -5.8, 11.6 + (i + k) % 3), 6), 0.65, 0.25)
        else:                                            # living things in sacs
            m.ellipsoid((x, -5, 9), (2.1, 2.1, 2.7), "vn_egg2")
            m.ellipsoid((x, -5.5, 9), (1.8, 1.9, 2.3), ("vn_egg", "vn_vat", "vn_egg")[i % 3])
            m.bar((x - 0.7, -7.4, 8), (x + 0.7, -7.4, 9.8), 0.45, "vn_young")
    for x in (-8, 0, 8):                                 # lamps hung in sinew
        top = 29.2 * math.sqrt(max(0.05, 1 - (x / 18.5) ** 2)) - 1
        tube(m, [(x, 0, top), (x + rnd.uniform(-0.5, 0.5), -1, 20.5)], 0.45, "vn_tendon2")
        m.ellipsoid((x, -1, 19), (1.8, 1.8, 2.3), "vn_resin2")
        m.ellipsoid((x, -1.7, 18.8), (1.4, 1.5, 1.8), "vn_yolk")
    return m


def home(v):
    """Hive cells people sleep in: ringed, a round door each."""
    m = new(58, 34, 40)
    X, Y, Z = grid(m)
    n = noise(m, 9, 40 + v)
    for cx, w, h in (((-10, 15, 34), (12.5, 13, 26)) if v == 0 else ((8, 17, 36), (-15, 11, 24))):
        ring = np.mod(Z + n * 1.6, 5) / 5
        r = w * np.sqrt(np.clip(1 - (Z / h) ** 2.2, 0, None)) + 0.9 * np.sin(ring * np.pi)
        a = np.arctan2((Y - 3) / 0.8, X - cx)
        on = np.hypot((X - cx) / np.maximum(r, 0.1), (Y - 3) / np.maximum(r * 0.8, 0.1)) < 1
        on &= Z < h
        shell(m, on, 41 + v)
        m.fill(on & (ring < 0.14), "vn_deep")
        m.fill(on & (ring > 0.4) & (ring < 0.62) & (np.abs(np.sin(a * 11 + np.floor(Z / 5) * 1.6)) > 0.42), "vn_edge")       # scales in rows
        south = Y < 3
        door = np.hypot((X - cx) / 5.4, (Z - 7.6) / 8.6)
        m.fill(on & south & (door < 1.18) & (Y < 3 - w * 0.4), "vn_flesh3")                                                  # lips of muscle
        m.fill(on & south & (door < 1.18) & (np.abs(np.sin(np.arctan2(Z - 7.6, X - cx) * 9)) < 0.2), "vn_flesh2")
        inner = on & south & (door < 0.86)
        front = 3 - w * 0.8 + 2.2
        m.fill(inner & (Y < front), 0)
        m.fill(inner & (Y >= front) & (Y < front + 1.5), "red_glow_dim")
        m.fill(inner & (Y >= front) & (Y < front + 1.5) & (door < 0.42) & (Z < 9), "vn_yolk")
        for s in (-1, 1):                                # a curtain, drawn aside
            tube(m, curve((cx + s * 1.0, front - 0.6, 14.6), (cx + s * 3.2, front - 0.8, 9), (cx + s * 4.4, front - 0.6, 1), 7), 0.8, "vn_flesh", 1.1)
            horn(m, curve((cx + s * 5.6, 3 - w * 0.74, 1), (cx + s * 8, -2 - w * 0.74, 11), (cx + s * 2, 0.6 - w * 0.8, 18.4), 10), 1.1, 0.4)
        for q in (-5.4, 0, 5.4):                         # small windows of wax
            zz = h * 0.66
            rr = w * math.sqrt(1 - 0.66 ** 2.2)
            yy = 3 - 0.8 * rr * math.sqrt(max(0.0, 1 - (q / rr) ** 2))
            m.ellipsoid((cx + q, yy, zz), (1.9, 1.2, 2.3), "vn_bone2")
            m.ellipsoid((cx + q, yy - 0.6, zz), (1.2, 1.1, 1.6), "vn_resin3")
        for k in range(5):                               # a chimney that breathes
            t = k * TAU / 5
            horn(m, [(cx + 2.4 * math.cos(t), 3 + 2 * math.sin(t), h - 2), (cx + 3 * math.cos(t), 3 + 2.6 * math.sin(t), h + 0.4), (cx + 1.8 * math.cos(t), 3 + 1.6 * math.sin(t), h + 2)], 0.9, 0.35, "vn_shell2", "vn_bone2")
        m.fill((np.hypot(X - cx, Y - 3) < 1.7) & (np.abs(Z - h + 0.8) < 1), "red_glow_dim")
        for k in range(7):
            t = math.pi + k * math.pi / 6
            tube(m, curve((cx + w * 0.86 * math.cos(t), 3 + w * 0.7 * math.sin(t), 3), (cx + w * 1.02 * math.cos(t), 3 + w * 0.86 * math.sin(t), 2.4), (cx + w * 1.12 * math.cos(t), 3 + w * 0.95 * math.sin(t), 0.5), 5), 1.1, "vn_shell2", 0.6) if abs(math.cos(t)) > 0.45 else None
    return m


def pod(v):
    """Brood pods, lit from inside; one is empty."""
    m = new(30, 26, 32)
    X, Y, Z = grid(m)
    blob(m, (0, 1, 0), (12.6, 9.6, 4.6), "vn_shell", 0.4, 50)
    h, r = ((28, 9), (23, 8), (17, 9))[v]
    n = noise(m, 8, 51 + v)
    d = (X / r) ** 2 + ((Y - 1) / (r * 0.9)) ** 2 + ((Z - h * 0.52) / (h * 0.5)) ** 2 + (n - 0.5) * 0.12
    a = np.arctan2(Y - 1, X)
    if v < 2:
        m.fill(d <= 1, "vn_flesh2")
        rib = np.abs(np.sin(a * 3 + Z * 0.12))
        m.fill((d <= 1) & (rib < 0.24), "vn_shell2")
        m.fill((d <= 1) & (rib < 0.08), "vn_edge")
        pane = (d <= 1) & (Y < 0) & (np.hypot(X / 5.4, (Z - h * 0.5) / (h * 0.34)) < 1)
        rim = (d <= 1) & (Y < 0.5) & (np.hypot(X / 6.4, (Z - h * 0.5) / (h * 0.38)) < 1)
        m.fill(rim, "vn_bone2")
        m.fill(pane, "red_glow_dim")
        m.fill(pane & (np.abs(noise(m, 6, 53) - 0.5) < 0.02), "vn_heart2")
        z0 = h * 0.5                                     # something curled up in it: back, head, a folded limb
        X2, Z2 = (X - 0.4) / 1.4, (Z - z0) / 1.4
        q = np.hypot(X2, Z2 / 1.35)
        body = (np.abs(q - 2.3) < 0.95) & ~((X2 < 0) & (np.abs(Z2 - 0.4) < 1.6))
        head = np.hypot(X2 + 1.4, Z2 - 3) < 1.6
        limb = np.abs(Z2 + X2 * 0.8 + 0.4) < 0.45
        m.fill(pane & (body | head | (limb & (q < 2.4))), "vn_young")
        m.fill(pane & (np.hypot(X2 + 1.9, Z2 - 3.2) < 0.45), "vn_yolk")
        for k in range(5):                               # tied off at the top
            t = k * TAU / 5
            tube(m, [(0, 1, h + 0.6), (2.6 * math.cos(t), 1 + 2.4 * math.sin(t), h - 2.6)], 0.9, "vn_tendon2", 0.5)
        m.dot(0, 1, h + 0.8, "vn_tendon", 1.2)
    else:                                                # split open and left
        lip = h * 0.72 + 2.6 * np.sin(a * 5)
        wall = (d <= 1) & (d > 0.66)
        m.fill(wall & (Z < lip), "vn_flesh2")
        m.fill(wall & (Z < lip) & (np.abs(np.sin(a * 3 + Z * 0.12)) < 0.24), "vn_shell2")
        m.fill(wall & (Z < lip) & (Z > lip - 1), "vn_tendon2")
        m.fill((d <= 0.7) & (Z < 5.5), "vn_heart2")
        m.fill((d <= 0.68) & (Z >= 5) & (Z < 6.2), "red_glow_dim")
        for t in (0.3, 2.2, 3.9, 5.2):                   # flaps peeled back
            c, s = math.cos(t), math.sin(t)
            tube(m, curve((8 * c, 1 + 7 * s, 11), (12.4 * c, 1 + 10 * s, 14), (13.4 * c, 1 + 10.8 * s, 6), 8), 1.7, "vn_flesh3", 0.5)
    roots(m, 8, 14, 11, 6, 52, 1.1, start=0.2)
    return m


def table():
    """A table with two seats; people sit at its west and east ends."""
    m = new(32, 15, 14)
    blob(m, (0, 0, 0), (4, 3.6, 2), "vn_shell", 0.3, 54)
    ribbed(m, [(0, 0, z) for z in range(0, 9)], 1.7, 1, 2)
    x, y = m.xy()
    a = np.arctan2(y, x)
    r = np.hypot(x, y) - 0.4 * np.sin(a * 7)
    m.col(r < 6.2, 8, 10, "vn_shell")
    m.col((r < 6.2) & (r > 5.3), 8.5, 10, "vn_bone2")
    m.col((r < 5.3), 9.5, 10, "vn_resin2")
    d, _ = hexes(x + 20, y + 20, 3.4, 2.9)
    m.col((r < 5.3) & (d > 0.82), 9.5, 10, "vn_resin")
    for s in (-1, 1):
        blob(m, (s * 11.5, 0, 2.4), (3.6, 3.5, 3.2), "vn_shell2", 0.2, 55)
        m.ellipsoid((s * 11.5, 0, 5), (3.8, 3.7, 1.3), "vn_flesh")
        m.ellipsoid((s * 11.5, 0, 5.6), (2.6, 2.5, 1.1), "vn_flesh3")
        for k in range(5):
            t = k * TAU / 5 + 0.3
            horn(m, [(s * 11.5 + 2.6 * math.cos(t), 2.6 * math.sin(t), 2.4), (s * 11.5 + 4 * math.cos(t), 3.9 * math.sin(t), 1.4), (s * 11.5 + 4.1 * math.cos(t), 4.0 * math.sin(t), 0.4)], 0.7, 0.3)
    m.ellipsoid((-1.8, -1, 11), (1.4, 1.4, 1.7), "vn_resin2")                                                             # a lamp of wax, two bowls
    m.ellipsoid((-1.8, -1.5, 11.2), (1.0, 1.1, 1.3), "vn_yolk")
    for x0, y0, c in ((2.8, 1.4, "vn_acid"), (2.2, -2.8, "red_glow_dim")):
        m.cylinder((x0, y0, 10), 1.0, 1.3, "z", "vn_bone2", r2=1.6)
        m.cylinder((x0, y0, 10.8), 1.0, 0.6, "z", c)
    return m


# ================================================================= command


def war_table():
    """The front, grown in jelly."""
    m = new(74, 44, 18)
    X, Y, Z = grid(m)
    n = noise(m, 9, 60)
    bowl = ((X / 34) ** 2 + (Y / 19.5) ** 2 + (Z / 14) ** 2 + (n - 0.5) * 0.12 < 1) & (Z < 13)
    shell(m, bowl, 61)
    x, y = m.xy()
    u = np.hypot(x / 26.5, y / 14)
    a = np.arctan2(y / 14, x / 26.5)
    m.col(u < 1.1, 12, 13.5, "vn_shell2")
    m.col((u < 1.1) & (u > 1.02) & (np.abs(np.sin(a * 22)) > 0.7), 13, 14, "vn_bone2")
    m.col(u < 1.0, 9, 18, 0)
    m.col(u < 1.0, 8.5, 9.5, "vn_heart2")
    n2 = noise(m, 10, 62)[:, :, 0]                       # the galaxy: land and gulfs, in relief
    m.col((u < 0.98) & (n2 > 0.5), 9.5, 10, "vn_flesh")
    m.col((u < 0.98) & (n2 > 0.6), 9.5, 10.5, "vn_flesh3")
    m.col((u < 0.98) & (n2 > 0.7), 10, 11, "vn_ridge")
    m.col((u < 0.98) & (np.abs(n2 - 0.5) < 0.02), 9.5, 10, "red_glow_dim")
    m.col((u < 0.98) & (np.abs(noise(m, 14, 63)[:, :, 0] - 0.5) < 0.012), 9.5, 10.5, "vn_vein")
    rnd = random.Random(2)
    pts = []
    while len(pts) < 14:                                 # worlds: theirs lit, the others' not
        p = (rnd.uniform(-22, 22), rnd.uniform(-10.5, 10.5))
        if math.hypot(p[0] / 24, p[1] / 12) < 0.9 and all(math.dist(p, q) > 4.6 for q in pts):
            pts.append(p)
    for i, (px, py) in enumerate(pts):
        c = ("red_glow", "vn_bone", "vn_yolk")[i % 3]
        m.cylinder((px, py, 9.5), 1.7, 1.2, "z", "vn_shell2", r2=1.2)
        m.ellipsoid((px, py, 11.8), (1.3, 1.3, 1.3), c)
    for k in range(10):                                  # legs that hold the rim
        t = k * TAU / 10 + 0.15
        c, s = math.cos(t), math.sin(t)
        horn(m, curve((36 * c, 21 * s, 0.6), (37 * c, 21.4 * s, 12), (28 * c, 15 * s, 15.5), 11), 1.7, 0.6, "vn_shell2", "vn_bone2")
    for q in (-18, -9, 0, 9, 18):
        yy = -19.5 * math.sqrt(max(0.0, 1 - (q / 34) ** 2 - 0.22))
        sac(m, (q, yy, 6), (2.6, 1.6, 2.2), seed=70 + q)
    return m


def holo():
    m = MD.holo("vharr")
    m.soft = False
    return m


def helm():
    """A bridge station looking east; its crew sits to the west of it."""
    m = new(30, 40, 27)
    X, Y, Z = grid(m)
    n = noise(m, 8, 64)
    on = ((X - 4) / 8) ** 2 + (Y / 17) ** 2 + (Z / 12.5) ** 2 + (n - 0.5) * 0.14 < 1
    shell(m, on, 65)
    lap = np.mod(Y + 40, 3.6)
    m.fill(on & (X > 4.6) & (lap < 0.7), "vn_edge")
    for i, y in enumerate((-11, -3.8, 3.8, 11)):         # an eye at every place, on a stalk, and what it sees
        z = 9.4 - abs(y) * 0.14
        m.ellipsoid((0.6, y, z), (3.0, 2.8, 2.8), "vn_flesh3")
        m.ellipsoid((-0.2, y, z + 0.4), (2.7, 2.2, 2.3), "red_glow_dim" if i % 2 else "vn_yolk")
        m.ellipsoid((-1.9, y, z + 1.2), (1.1, 0.6, 1.5), "vn_deep")
        ribbed(m, curve((7, y, 8), (13, y * 1.1, 15), (7, y * 1.12, 23), 11), 1.2, 3, 2, r1=0.8)
        q = (5.6, y * 1.12, 23)
        m.ellipsoid(q, (2.1, 2.0, 2.0), "vn_shell2")
        m.ellipsoid((4.8, q[1], 23), (1.8, 1.6, 1.6), "red_glow")
        m.ellipsoid((3.4, q[1], 23), (0.8, 0.5, 1.1), "vn_deep")
    for y in (-7.4, 0, 7.4):                             # cords to pull
        for k in (-0.9, 0.9):
            tube(m, curve((1, y + k, 8), (-4, y + k, 11.5), (-5, y + k * 1.6, 8), 7), 0.45, "vn_tendon", 0.6)
            m.dot(-5, y + k * 1.6, 7.6, "vn_bone", 0.8)
    blob(m, (-9.6, 0, 2.2), (4.4, 4.4, 3.4), "vn_shell2", 0.2, 66)                                                         # the seat
    m.ellipsoid((-9.2, 0, 5.2), (3.6, 3.6, 1.2), "vn_flesh3")
    for y in (-2.8, 0, 2.8):
        horn(m, curve((-12.8, y, 3), (-15, y * 1.2, 10), (-12.6, y * 1.4, 16 - abs(y) * 0.6), 8), 0.9, 0.35)
    return m


def dais():
    m = new(58, 46, 5)
    x, y = m.xy()
    a = np.arctan2(y, x)
    r = np.hypot(x, y * 1.25) + 1.6 * np.sin(a * 7)
    n = noise(m, 7, 67)[:, :, 0]
    m.col(r < 27, 0, 2, "vn_shell")
    m.col((r < 27) & (n > 0.56), 1.5, 2, "vn_shell2")
    m.col((r < 25.6) & (r > 24.4), 1.5, 2, "red_glow_dim")
    m.col(r < 24, 2, 4, "vn_shell")
    d, _ = hexes(x + 60, y * 1.1 + 40, 6.4, 5.5)         # comb, worn by whoever kneels
    m.col((r < 22) & (r > 10), 3.5, 4, "vn_resin2")
    m.col((r < 22) & (r > 10) & (d > 0.84), 3.5, 4, "vn_resin")
    m.col((r < 22) & (r > 10) & (n < 0.42), 3.5, 4, "vn_shell2")
    m.col((r < 24) & (r > 22), 3.5, 4.5, "vn_shell2")
    m.col((r < 23.8) & (r > 22.4) & (np.abs(np.sin(a * 24)) > 0.72), 4, 5, "vn_bone2")
    m.col(r < 10, 3.5, 4, "vn_flesh2")
    m.col((r < 10) & (np.abs(np.sin(a * 7 + r * 0.12)) < 0.3), 3.5, 4, "vn_heart")
    m.col(np.abs(r - 10) < 0.7, 3.5, 4.5, "vn_rim")
    return m


def chair():
    """A throne of ribs, facing east."""
    m = new(26, 26, 37)
    blob(m, (0, 0, 0), (10, 9.6, 6), "vn_shell", 0.25, 68)
    roots(m, 9, 11.4, 11.2, 4, 69, 1.2)
    m.block(-5.5, -6, 4, 6.4, 6, 8, "vn_shell2", 2)
    m.ellipsoid((0.6, 0, 8), (6, 5.8, 1.6), "vn_flesh")
    m.ellipsoid((1, 0, 8.8), (4.4, 4.2, 1.2), "vn_flesh3")
    for k in range(-3, 4):                               # the back: ribs that open like a hand
        horn(m, curve((-6.4, k * 1.7, 5), (-12, k * 2.6, 20), (-5.6, k * 3.4, 35 - abs(k) * 3), 13), 1.35, 0.35, "vn_shell2" if k % 2 else "vn_bone2")
        if k < 3:                                        # skin between them
            for t in (0.25, 0.4, 0.55):
                p, q = (curve((-6.4, j * 1.7, 5), (-12, j * 2.6, 20), (-5.6, j * 3.4, 35 - abs(j) * 3), 41)[int(t * 40)] for j in (k, k + 1))
                tube(m, [p, q], 0.7, "vn_flesh2")
    for s in (-1, 1):                                    # arms that end in claws
        ribbed(m, curve((-7, s * 7, 7), (2, s * 9.4, 14.5), (7.4, s * 7.6, 11), 11), 1.7, 2, 2, r1=1.2)
        for d in (-1.2, 0, 1.2):
            horn(m, curve((7, s * 7.6 + d, 11), (9.6, s * 7.6 + d * 1.3, 10.6), (9.6, s * 7.6 + d * 1.4, 8), 5), 0.7, 0.3)
        sac(m, (0, s * 9.4, 9), (2, 1.6, 2), seed=72 + s)
    m.ellipsoid((-7.8, 0, 25), (1.8, 2.6, 3.6), "vn_bone2")
    m.ellipsoid((-6.8, 0, 25), (1.6, 1.9, 2.8), "red_glow")
    m.ellipsoid((-5.4, 0, 25), (0.7, 0.6, 2.0), "vn_deep")
    return m


def glass(side=False):
    """The bridge's windows toward the camera: a lip of shell, ribs, a film."""
    m = new(16, 4, 13)
    X, Y, Z = grid(m)
    wob = np.sin(X * TAU / 16) * 0.4                     # the same at both ends
    sill = (np.abs(Y) < 1.7 + 0.3 * np.sin(Z * 1.1)) & (Z < 4.6 + wob)
    m.fill(sill, "vn_shell")
    m.fill(sill & (np.mod(X + 8, 4) < 0.6), "vn_deep")
    m.fill(sill & (np.mod(X + 8, 4) > 2) & (np.mod(X + 8, 4) < 2.6) & (Z > 1), "vn_edge")
    m.fill(sill & (Z > 3.9 + wob), "vn_rim")
    horn(m, curve((-7, 0, 4), (-7.4, -0.6, 8), (-7, 0, 12), 6), 1.0, 0.6)
    m.box(-8, -0.5, 4.5, 8, 0.5, 5.2, "red_glow_dim", only_empty=True)
    top = (np.abs(Y) < 0.8) & (np.abs(Z - 11.8 - wob * 0.6) < 0.6)
    m.fill(top, "vn_shell2")
    m.fill(top & (Z > 12 + wob * 0.6), "vn_edge")
    if side:
        g = m.g
        m = new(4, 16, 13)
        m.g[:] = g.transpose(1, 0, 2)[::-1]
    return m


PIECES = {"pad": pad, "core_base": core_base, "core": core, "engine": engine, "gun": gun, "gun_s": lambda: gun(True), "shells": shells,
          "column": column, "banner": banner, "garden": garden, "table": table, "war_table": war_table, "holo": holo, "helm": helm,
          "dais": dais, "chair": chair, "glass": glass, "glass_side": lambda: glass(True)}
PIECES.update({"stall_%d" % v: (lambda v=v: stall(v)) for v in range(3)})
PIECES.update({"home_%d" % v: (lambda v=v: home(v)) for v in range(2)})
PIECES.update({"pod_%d" % v: (lambda v=v: pod(v)) for v in range(3)})


def build(_f, n):
    m = MD.fit(PIECES[n]())
    m.book = "nest"
    return m


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    for n in PIECES:
        if not want or n in want:
            m = build("vharr", n)
            m.export("vx_hh_md_" + n, blend=False, preview=False)
            print("vharr", n, "%dx%dx%d" % (m.sx, m.sy, m.sz))


if __name__ == "__main__":
    main()
