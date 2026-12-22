"""Motherships (voxel): one capital ship per war faction, a class above the
titans, that fights in the big sieges and carries a town. You fly into its
harbour, park and walk aboard. Never sold and never flown by the player. Run
from the repo root:

    python3 art/voxel/pipeline/motherships.py [concord vharr rust]

vx_mother_<fleet>_0..7  the ship in pieces side by side, bow at +x
vx_mother_<fleet>.json  where things are, in world units from its centre
                        (y down): harbour (mouth, berth, half width), engines
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
from warbases import RUS, Mother, smooth  # noqa: E402,F401


def biggun(b, cx, cy, r, a, look, barrels=2):
    """A siege battery: a barbette, a wedge of armour and long thick barrels."""
    hull, dark, trim, glow = look
    d = b.disc(cx, cy, r + 3)
    z = int(np.percentile(b.h()[d], 80))
    if z < 13:
        return
    x, y = b.x - cx, b.y - cy
    u, v = x * np.cos(a) + y * np.sin(a), -x * np.sin(a) + y * np.cos(a)
    b.g[d, z:] = 0
    b.slab(d, max(4, z - 9), z + 2, dark, rim=trim)
    house = (u > -r) & (u < r * 0.8) & (np.abs(v) < r * (0.92 - 0.22 * np.clip(u / r, 0, 1)))
    b.raise_to(house, z + 2, z + 4 + r * 0.55 - np.clip(u, 0, r) * 0.25, hull)
    b.top(house & ~b.inset(house, 1), trim)
    b.top(b.inset(house, 2) & (u < -r * 0.45), dark)
    n = barrels
    for k in range(n):
        o = (k - (n - 1) / 2.0) * r * (0.9 if n == 2 else 0.58)
        w = np.abs(v - o)
        zb = z + 3 + int(r * 0.15)
        t = max(3, int(r * 0.34))
        b.slab((w < r * 0.2) & (u > r * 0.6) & (u < r * 3.1), zb, zb + t, dark)
        b.slab((w < r * 0.29) & (u > r * 0.6) & (u < r * 1.4), zb, zb + t + 1, hull, top=trim)
        b.slab((w < r * 0.29) & (u > r * 2.75) & (u < r * 3.1), zb - 1, zb + t + 1, dark)
        b.slab((w < r * 0.14) & (u > r * 3.0) & (u < r * 3.14), zb, zb + t, glow)


# ------------------------------------------------------------------ Concord


def concord():
    """The Concord's: an old siege carrier, dark iron under rows of chipped
    ivory armour. Two blunt bow prongs hold the launch canyon, superfiring
    batteries climb to a citadel, and broadsides line both flanks."""
    b = Mother(61)
    x, y = b.x, b.y
    hy, ay = 0.0, np.abs(y)
    LOOK = ("ivory2", "gunmetal", "gold2", "teal_glow")
    w = np.interp(x, [-420, -392, -300, -150, -30, 60, 150, 250, 360, 424], [86, 106, 128, 134, 112, 116, 122, 114, 92, 62])
    hull = (x > -420) & (x < 424) & (ay < w)
    slip = (ay < 43) & (x > 118)
    b.slab(b.inset(hull, 9), 0, 6, "gunmetal2")
    b.slab(b.inset(hull, 4), 5, 14, "opt_iron2")
    b.slab(hull, 12, 32, "gunmetal", top="opt_iron", rim="steel2")
    b.patches(b.inset(hull, 2), 260, (8, 28, 5, 14), ["gunmetal", "opt_iron", "steel2", "opt_iron2", "grime"])
    # belt armour: big ivory plates in one even row down each side
    for k, x0 in enumerate(range(-404, 400, 46)):
        for s in (1, -1):
            v = w - y * s
            q = (x > x0) & (x < x0 + 42) & (v > -7) & (v < 25) & (y * s > 0)
            q &= ~((x - x0 < 7) & (v < 0)) & ~((x - x0 > 35) & (v < 0))
            if x0 > 380:
                continue
            miss = (k, s) in ((5, -1), (13, 1))
            b.raise_to(q, 8, 40 - np.clip(6 - v, 0, 13) * 1.1, "gunmetal2" if miss else "ivory2")
            if miss:
                b.greeble(q, 26, ["opt_iron", "copper", "steel2"], "ember", size=(3, 9), tall=4)
                continue
            b.top(b.inset(q, 1) & (v > 4), "ivory")
            b.patches(b.inset(q, 3), 5, (6, 16, 5, 11), ["ivory2", "ter_conc", "steel2", "ivory2"])
            b.top(q & (v > 19) & (v < 22), "gold2")
            b.top(q & (np.mod(x - x0, 9) < 1.6) & (v > 7) & (v < 9), "bare_metal")
    # the upper works between the belts
    up = (ay < w - 34) & (x > -372) & (x < 392) & ~slip
    b.slab(up, 32, 42, "opt_iron", top="gunmetal", rim="steel2")
    b.greeble(b.inset(up, 1), 760, ["gunmetal", "steel2", "opt_iron", "gunmetal2", "ivory2"], "teal_glow_dim", size=(3, 13), tall=7)
    # sponsons: armoured shoulders that carry the broadside clear of the hull
    for gx in (-303, -139, 25):
        for s in (1, -1):
            e = float(np.interp(gx, [-420, -392, -300, -150, -30, 60], [86, 106, 128, 134, 112, 116]))
            u, v = np.abs(x - gx), y * s - e
            q = (u < 33) & (v > -46) & (v < 21) & (u + np.maximum(v, 0) * 1.1 < 41)
            b.raise_to(q, 7, 52 - np.clip(v, 0, 30) * 0.7, "ivory2")
            b.top(b.inset(q, 2), "ivory")
            b.patches(b.inset(q, 3), 9, (6, 16, 5, 12), ["ivory2", "ter_conc", "steel2"])
            b.top(b.inset(q, 4) & ~b.inset(q, 6), "gold2")
            b.top(q & (np.mod(x - gx + 200, 16) < 1.2), "steel")
    # a second storey of works either side of the citadel
    up2 = (ay < w - 52) & (ay > 50) & (x > -340) & (x < 96)
    b.slab(up2, 42, 54, "gunmetal", top="opt_iron", rim="ivory2")
    b.greeble(b.inset(up2, 1), 260, ["gunmetal", "steel2", "ivory2", "gunmetal2", "copper"], "teal_glow", size=(4, 14), tall=11)
    # ribs: heavy hoops over the whole hull, the strength of the ship
    for rx in (-344, -262, -180, -98, -16, 70):
        q = (np.abs(x - rx) < 7) & (ay < w + 5)
        b.raise_to(q, 10, 42 + 28 * np.sqrt(np.clip(1 - (ay / (w + 6)) ** 2, 0, 1)), "ivory2")
        b.top(q & (np.abs(x - rx) < 4), "ivory")
        b.top(q & (np.abs(x - rx) < 1), "gold2")
        b.top(q & (np.mod(ay, 24) < 2), "gunmetal")
    # the citadel along the spine, stepping up from the bow
    for x0, x1, hw, z0, z1, mat in ((-318, 74, 50, 42, 56, "ivory2"), (-298, 4, 40, 56, 68, "ivory2"), (-276, -70, 31, 68, 80, "ivory"), (-252, -138, 23, 80, 93, "ivory2"), (-236, -164, 16, 93, 104, "ivory")):
        q = (x > x0) & (x < x1) & (ay < hw) & (ay < hw - (x - x1 + hw * 0.6) * 0.9) & (ay < hw + (x - x0 - hw * 0.4) * 0.9)
        b.slab(q, z0, z1, mat, rim="gold2")
        b.top(b.inset(q, 3) & (np.mod(x, 23) < 1.2), "steel")
        b.patches(b.inset(q, 2), 26, (7, 20, 5, 12), ["ivory2", "ter_conc", "steel2", "gunmetal"])
        b.greeble(b.inset(q, 3) & (ay > hw - 11), 40, ["gunmetal", "steel2", "ivory2"], "teal_glow", size=(3, 9), tall=4)
    b.slab((np.abs(x + 163) < 2) & (ay < 13), 97, 101, "teal_glow")
    for px, py, z in ((-206, 0, 128), (-222, 9, 120), (-190, -8, 117)):
        b.slab(b.disc(px, py, 1.8), 104, z, "steel2")
        b.slab(b.disc(px, py, 4), z - 9, z - 7, "gunmetal")
    b.m.anchor("core", -200, 0)
    for gx, r in ((44, 16), (-34, 15), (-104, 12)):
        biggun(b, gx, 0, r, 0.0, LOOK, 3)
    # the launch canyon between the prongs
    b.g[slip] = 0
    d = slip & (x < 402)
    b.slab(b.inset(d, 4), 0, 5, "gunmetal2")
    b.slab(d, 4, 9, "gunmetal", top="hdeck2")
    b.plates(d, "hdeck", "gunmetal2", 17, 13)
    b.patches(b.inset(d, 2), 80, (6, 24, 5, 13), ["hdeck", "opt_iron", "hdeck3", "gunmetal", "rust_streak"])
    b.top(d & (x > 396), "hazard")
    b.top(d & (x > 396) & (np.mod(y + 300, 8) < 4), "hazard_k")
    b.top(d & (ay < 0.8) & (np.mod(x, 14) < 8), "lamp_white")
    b.top(d & (np.abs(ay - 39.5) < 0.9), "teal_glow_dim")
    for px, r in ((350, 28), (270, 30), (186, 31)):
        b.pad(px, 0, r, 9, "hdeck2", "gold", "lamp_white")
    b.g[(ay < 37) & (x > 104) & (x < 120), 9:30] = 0
    b.g[(ay < 37) & (x > 104) & (x < 108), 9:30] = V.M["teal_glow_dim"]
    b.g[(np.abs(ay - 40) < 3) & (x > 112) & (x < 124), 5:46] = V.M["gold2"]
    b.slab((ay < 48) & (x > 96) & (x < 121), 32, 52, "ivory2", rim="gold2")
    # the prongs: armoured rams, each with its own battery and braces
    for s in (1, -1):
        yy = y * s
        lip = (yy > 42) & (yy < 53) & (x > 122) & (x < 410)
        b.slab(lip, 8, 46 if s > 0 else 38, "gunmetal", top="steel2", rim="gold2")
        b.top(lip & (np.mod(x, 23) < 3), "opt_iron2")
        ram = (x > 366) & (x < 446) & (yy > 45) & (yy < np.interp(x, [372, 420, 446], [100, 84, 66]))
        b.raise_to(ram, 6, np.minimum(52 - np.clip(x - 392, 0, 60) * 0.42, 34 + (x - 366) * 0.9), "ivory2")
        b.top(b.inset(ram, 3), "ivory")
        b.patches(b.inset(ram, 3), 12, (6, 16, 5, 11), ["ivory2", "ter_conc", "steel2"])
        b.top(ram & (np.mod(x, 25) < 2), "gunmetal")
        b.top(ram & ~b.inset(ram, 2) & (x > 410), "gold")
        biggun(b, 318, 78 * s, 13, 0.10 * s, LOOK)
        biggun(b, 212, 82 * s, 13, 0.16 * s, LOOK)
        for gx in (-303, -221, -139, -57, 25, 112):       # the broadside
            biggun(b, gx, (112 if gx in (-303, -139, 25) else 88) * s, 12 if gx in (-303, -139, 25) else 8, 0.8 * s, LOOK)
        # flank launch bays, low in the belt
        for bx in (-221, -57):
            edge = np.interp(bx, [-420, -392, -300, -150, -30, 60, 150], [86, 106, 128, 134, 112, 116, 122])
            q = (np.abs(x - bx) < 25) & (yy > edge - 16) & (yy < edge + 12)
            b.g[q, 12:28] = 0
            b.g[q & (yy < edge - 11), 12:28] = V.M["teal_glow_dim"]
    # drives
    for cy, r, x1 in ((92, 11, -384), (-92, 11, -384), (52, 20, -366), (-52, 20, -366), (0, 24, -352)):
        t = np.abs(y - cy) / (r + 2.0)
        q = (x > -454) & (x < x1) & (t < 1)
        flare = np.interp(x, [-454, -430, -400, x1], [1.0, 0.94, 0.86, 0.6])
        b.raise_to(q & (t < flare), 5, 24 + (r + 7) * flare * np.sqrt(np.clip(1 - (t / flare) ** 2, 0, 1)), "opt_iron")
        for px in (-448, -418):
            b.top(q & (t < flare) & (np.abs(x - px) < 4), "ivory2")
        b.top(q & (np.abs(t - 0.5) < 0.06) & (x > -412), "gunmetal2")
    b.bells(-464, [(0, 26, 22), (52, 24, 18), (-52, 24, 18), (92, 20, 9), (-92, 20, 9)], "opt_iron2", "concord_ring", "engine_hot")
    for px, py, r in ((-140, 112, 15), (300, -86, 12), (-300, -70, 13), (60, 84, 11)):
        b.scar(px, py, r)
    b.ports([15, 21, 27, 45, 50, 60, 64, 72, 77, 85, 90, 97], ("ivory2", "ivory", "gunmetal"), "window", "window_dim", every=6)
    b.grime("grime", "bare_metal", 1.0)
    b.grime("rust_streak", "soot", 0.5)
    for cy in (0, 52, -52):
        b.soot(-446, cy, 24)
    b.prune()
    b.write("vx_mother_concord", (402, 186, 0, 43, 9))
    return b


# -------------------------------------------------------------------- Vharr


def vharr():
    """The Vharr's: a war beast grown round stolen hulls. Thick banded armour
    like a beetle's, blunt jaws forward round the launch maw, a ridge of
    broken horns and rows of brood hatches along its flanks."""
    b = Mother(73)
    x, y = b.x, b.y
    ay = np.abs(y)
    LOOK = ("red2", "gunmetal2", "red_dark", "red_glow")
    worn = smooth(b.rng, x.shape, 26, 3)
    w = np.interp(x, [-392, -340, -240, -100, 40, 130, 178], [52, 92, 128, 142, 130, 108, 78])
    body = (x > -392) & (x < 178) & (ay < w)
    b.slab(b.inset(body, 9), 0, 6, "dark")
    b.slab(b.inset(body, 3), 5, 14, "gunmetal2")
    b.slab(body, 12, 22, "red_dark")
    # the guts between the bands: machinery, pipes, a dull glow
    b.greeble(body, 500, ["gunmetal2", "opt_iron2", "dark", "gunmetal"], "red_glow_dim", size=(3, 10), tall=5)
    f = np.clip(ay / np.maximum(w, 1), 0, 1)
    dome = np.sqrt(np.clip(1 - f ** 2.4, 0, 1))
    # nine bands, each lapping the next, swept back at the edges
    n = 10
    for k in range(n):
        x0 = 178 - 57 * (k + 1)
        u = (x - x0 + (f ** 2) * 34 + 3 * np.sin(y * 0.16 + k * 2)) / 64.0
        q = (u > 0) & (u < 1) & (ay < w + 6 * (1 - u)) & (x > -396)
        # the ridge plate, then two flank plates a side with gaps between
        part = np.digitize(f, [0.30, 0.66])
        gap = (np.abs(f - 0.30) < 0.018) | (np.abs(f - 0.66) < 0.016)
        lost = (k, 1) in ((2, 1), (6, 1)) and True
        q &= ~gap
        if lost:
            q &= ~((part == 1) & (y * (1 if k == 2 else -1) > 0))
        z = 24 + dome * 40 + np.clip(1 - u, 0, 1) * 13 - part * 2.0
        b.raise_to(q, 14, z, "red_dark")
        inn = b.inset(q, 2)
        b.on_top(inn, "red2", 2)
        b.on_top(b.inset(q, 6) & (worn < 0.56), "red", 1)
        b.top(inn & (worn > 0.62), "gunmetal2")
        b.top(q & (u < 0.07), "bare_metal")
        b.top(inn & (u > 0.2) & (np.mod(y + k * 7, 19) < 1.6) & (worn < 0.5), "red_dark")
        b.top(b.inset(q, 8) & (np.abs(u - 0.62) < 0.02) & (part == 1), "red_glow_dim")
    # a ridge of blunt horns, some snapped
    h = b.h()
    for k, hx in enumerate(range(-330, 120, 42)):
        s = 1 if k % 2 else -1
        ln = 30 if k not in (3, 8) else 12
        t = (hx + 14 - x) / float(ln)
        q = (t > 0) & (t < 1) & (np.abs(y - s * 9) < 8.5 * (1 - t * 0.75))
        zz = float(np.median(h[b.disc(hx, s * 9, 4)]))
        b.raise_to(q, 20, np.minimum(zz + 6 + 22 * t, 122), "red_dark")
        b.top(q & (t > 0.55), "ivory2" if ln < 20 else "red2")
    # the hive: low mounds crowded behind the brow, off to one side
    for cx, cy, r, tall in ((-190, 50, 34, 38), (-136, 72, 22, 26), (-236, 26, 21, 24), (-242, 72, 18, 20), (-150, 28, 17, 18)):
        a = np.arctan2(y - cy, x - cx)
        d = np.hypot(x - cx, y - cy) / (1 + 0.12 * np.sin(a * 5 + cx))
        z0 = int(np.median(h[d < r]))
        q = d < r
        b.raise_to(q, 14, np.minimum(z0 + tall * 1.2 * (1 - np.clip(d / r, 0, 1)) ** 0.75 + (np.mod(d, 5) < 2) * 1.6 - 2, 124), "red2")
        b.top(q & (np.mod(d, 5) < 2), "red_dark")
        b.top(q & (np.mod(d, 10) > 7) & (np.mod(a * 9 / np.pi + cx, 1) < 0.25), "red_glow_dim")
        zt = int(min(118, z0 + tall * 0.95))
        b.g[d < r * 0.26, zt - 7:] = 0
        b.top(d < r * 0.26, "red_glow_dim")
        b.top(d < r * 0.12, "red_glow")
    b.m.anchor("core", -190, 50)
    # the launch maw: a deck run out between the jaws
    cut = (ay < 43) & (x > 74)
    b.g[cut & (x < 150), 9:46] = 0
    b.g[cut & (x >= 150)] = 0
    d = (ay < 43) & (x > 70) & (x < 384 - (y / 14.0) ** 2)
    b.slab(b.inset(d, 4), 0, 5, "dark")
    b.slab(d, 4, 9, "gunmetal2", top="hdeck2")
    b.plates(d, "gunmetal2", "dark", 15, 13)
    b.patches(b.inset(d, 2), 80, (6, 20, 5, 13), ["opt_iron2", "gunmetal", "red_dark", "gunmetal2"])
    b.top(d & (np.abs(ay - 39) < 1.0), "red_glow_dim")
    b.top(d & (ay < 0.9) & (np.mod(x, 12) < 6), "red_glow")
    b.g[(ay < 38) & (x > 74) & (x < 79), 10:40] = V.M["red_glow_dim"]
    for s in (1, -1):                       # gums: the deck is rooted in the jaws
        q = (y * s > 42) & (y * s < 74) & (x > 120) & (x < 392 - (y * s - 42) * 0.5)
        b.raise_to(q, 5, 17 + (y * s - 42) * 0.45 + 2 * np.sin(x * 0.35), "red_dark")
        b.top(q & (np.mod(x + y * s * 0.5, 13) < 3), "gunmetal2")
    for px, r in ((332, 27), (258, 29), (188, 30)):
        b.pad(px, 0, r, 9, "gunmetal2", "red", "red_glow_dim")
    # the jaws: massive, plated, blunt; one has lost its tip
    for s, cutoff in ((1, 1.0), (-1, 0.80)):
        dd, t = b.along([(p, q * s) for p, q in b.bend((110, 88), (300, 132), (452, 46), 50)])
        r = np.interp(t, [0, 0.3, 0.75, 1], [44, 38, 27, 9])
        side = (y * s > 44) | (x > 392)
        q = (dd < r) & side & (t < cutoff + 0.02 * np.sin(y * 0.8)) & (t > 0.02)
        zt = 14 + (36 if s > 0 else 27) * np.sqrt(np.clip(1 - (dd / np.maximum(r, 0.1)) ** 2, 0, 1)) * (1 - 0.35 * t)
        b.raise_to(q, 7, zt, "red_dark")
        sg = np.mod(t * 8 + (dd / 60.0), 1)
        b.on_top(q & (sg > 0.16) & (dd < r - 3), "red2", 3)
        b.on_top(q & (sg > 0.16) & (sg < 0.7) & (dd < r - 8) & (worn < 0.56), "red", 1)
        b.top(q & (sg > 0.16) & (sg < 0.2), "bare_metal")
        b.top(q & (dd < 1.2) & (sg > 0.4) & (sg < 0.8), "red_glow")
        if cutoff < 1:
            end = q & (t > cutoff - 0.05)
            b.top(end, "gunmetal2")
            b.top(end & (worn < 0.5), "ember")
        # cutting edge along the inside
        for k in range(8):
            tx = 176 + k * 25
            tt = (y * s - 40 + 0.0) / -17.0
            fang = (tt > 0) & (tt < 1) & (np.abs(x - tx - tt * 7) < 5.5 * (1 - tt * 0.8))
            b.raise_to(fang & (k % 3 != 1), 16, 34 - 12 * np.clip(tt, 0, 1), "ivory2")
    # brood hatches: a double row down each flank, launch slots for its swarm
    for s in (1, -1):
        for k, bx in enumerate(range(-296, 60, 32)):
            e = float(np.interp(bx, [-392, -340, -240, -100, 40, 130, 178], [52, 92, 128, 142, 130, 108, 78])) - 12
            q = np.maximum(np.abs(x - bx) * 0.87 + np.abs(y - e * s) * 0.5, np.abs(y - e * s))
            z = int(np.median(b.h()[q < 8]))
            b.slab(q < 12, max(8, z - 12), z + 4, "gunmetal2", rim="bare_metal")
            b.g[q < 8.4, max(10, z - 8):] = 0
            b.top(q < 8.4, "red_glow_dim" if k % 4 else "dark")
            b.top(q < 3.6, "red_glow" if k % 4 else "gunmetal2")
        for px, a, r in ((-250, 0.8, 11), (-120, 0.7, 12), (20, 0.5, 12)):
            biggun(b, px, 82 * s, r, a * s, LOOK)
        biggun(b, 214, 84 * s, 12, 0.12 * s, LOOK)
    biggun(b, 92, 0, 17, 0.0, LOOK, 3)
    # what it has eaten: rock and other people's hulls, grown into the shell
    rk = b.rock([(-330, -70, 54, 40, 34), (60, 112, 46, 30, 34)], rough=22, tones=("ter_basalt", "rock3", "rock2", "rock4"))
    b.top(rk & (worn > 0.6), "red_dark")
    for px, py, a, ln, mat in ((-40, -84, 0.2, 84, "ivory2"), (-290, 60, -0.35, 66, "olive")):
        u, v = (x - px) * np.cos(a) + (y - py) * np.sin(a), -(x - px) * np.sin(a) + (y - py) * np.cos(a)
        q = (np.abs(u) < ln / 2) & (np.abs(v) < 15 - np.abs(u) * 0.14)
        zz = float(np.median(b.h()[q])) + 4
        b.raise_to(q & ((np.mod(u, 12) < 3) | (worn > 0.42)), 16, zz + 5 - np.abs(v) * 0.4, mat)
        b.top(q & (np.mod(u, 12) < 3), "gunmetal")
        b.top(q & (worn > 0.6), "rust_streak")
    for cy, r, x1 in ((76, 11, -330), (-76, 11, -330), (44, 17, -336), (-44, 17, -336), (0, 24, -336)):
        flare = np.interp(x, [-450, -432, -396, x1], [1.0, 0.92, 0.78, 0.9])
        t = np.abs(y - cy) / ((r + 4.0) * flare)
        q = (x > -450 + (r == 11) * 14) & (x < x1) & (t < 1)
        zt = 23 + (r + 7) * flare * np.sqrt(np.clip(1 - t ** 2, 0, 1))
        q &= zt > b.h()
        b.raise_to(q, 6, zt, "gunmetal2")
        sg = np.mod((x + 450) / 24.0 + t * 0.5, 1)
        b.on_top(q & (sg > 0.3) & (x > -434), "red2", 2)
        b.top(q & (sg > 0.3) & (sg < 0.36) & (x > -434), "bare_metal")
    b.bells(-458, [(0, 26, 21), (44, 23, 15), (-44, 23, 15), (76, 19, 9), (-76, 19, 9)], "gunmetal2", "vharr_ring", "red_glow")
    for px, py, r in ((-60, 60, 13), (300, 96, 12), (-180, -90, 12)):
        b.scar(px, py, r)
    b.grime("dark", "bare_metal", 0.8)
    b.grime("grime", "red_dark", 0.5)
    b.prune()
    b.write("vx_mother_vharr", (384, 188, 0, 43, 9))
    return b


# --------------------------------------------------------------- Rustbanner


def rust():
    """The Clans': a town welded onto anything that would fly. An armoured
    asteroid for a ram with siege guns sunk in it, more rock jammed between
    three old hulls, a foundry, a shanty town and a dry dock down one flank."""
    b = Mother(47)
    x, y = b.x, b.y
    # hull 1, the spine: a long ore barge
    spine = (x > -430) & (x < 250) & (y > -52) & (y < 58)
    # hull 2, to port: a shorter freighter stacked with containers
    port = (x > -330) & (x < 160) & (y > 62) & (y < 150) & ~((x > 110) & (y - 62 > (160 - x) * 1.76)) & ~((x < -300) & (y > 130))
    ties = np.zeros(x.shape, bool)
    for tx in (-290, -210, -120, -40, 50, 120):
        ties |= b.rect(tx, tx + 16, 50, 72)
    b.slab(ties, 6, 30, "opt_iron", rim="hazard_k")
    for m, hullc, topc in ((spine, "olive2", "olive"), (port, "rusty", "ochre2")):
        b.slab(b.inset(m, 6), 0, 6, "gunmetal2")
        b.slab(b.inset(m, 2), 5, 12, "gunmetal")
        b.slab(m, 11, 30, hullc, top=topc, rim="hazard_k")
        b.patches(b.inset(m, 2), 520, (8, 32, 6, 18), ["olive", "rusty", "ochre2", "gunmetal", "olive2", "rust_streak", "opt_iron", "steel2"])
    # ram: a captured asteroid, plated, drilled and chained on
    c = (326.0, 26.0)
    rock = b.rock([(322, 34, 118, 118, 62), (286, -52, 86, 62, 44), (238, 116, 70, 48, 40)], rough=32)
    b.craters(rock, 9, 6, 14)
    # and more of it wedged between the hulls, for armour and for ore
    rock2 = b.rock([(-286, 118, 78, 58, 52), (-352, 62, 60, 50, 40), (30, 142, 66, 40, 38), (-372, -64, 62, 44, 34)], rough=28)
    b.craters(rock2, 6, 5, 11)
    vein = np.abs(smooth(b.rng, x.shape, 64, 3) - 0.5) < 0.012
    b.top((rock | rock2) & vein, "copper")
    # ram plates over its brow, bolted in overlapping sheets
    for k, ang in enumerate(np.linspace(-1.05, 1.0, 9)):
        px, py = c[0] + np.cos(ang) * 98, c[1] + np.sin(ang) * 104
        ca, sa = np.cos(ang), np.sin(ang)
        u, v = (x - px) * ca + (y - py) * sa, -(x - px) * sa + (y - py) * ca
        m = (np.abs(u) < 25) & (np.abs(v) < 14.5) & (x < 474)
        z = 34 + (k % 2) * 4
        b.raise_to(m, 6, z + 6 - u * 0.5, ["opt_iron", "rusty", "ochre2", "gunmetal"][k % 4])
        b.top(m & ((np.abs(np.abs(v) - 12) < 1) & (np.mod(u, 6) < 2)), "bare_metal")
        b.top(m & (u > 20), "hazard")
        b.top(m & (u > 20) & (np.mod(v, 7) < 3.5), "hazard_k")
    # mine workings: lit adits, rails and a head-frame on the rock
    for cx, cy, r in ((286, 62, 8), (352, 8, 9), (330, 84, 7), (300, -26, 7)):
        z = int(b.h()[b.disc(cx, cy, r)].mean())
        b.slab(b.disc(cx, cy, r + 3), z - 8, z + 4, "opt_iron", rim="hazard")
        b.g[b.disc(cx, cy, r), z - 6:] = 0
        b.top(b.disc(cx, cy, r), "ember")
        b.top(b.disc(cx, cy, r * 0.5), "furnace")
    for pts in ([(286, 62), (316, 46), (352, 8)], [(330, 84), (316, 46), (268, 20), (240, 10)], [(300, -26), (280, 0), (240, 10)]):
        dd, t = b.along(pts)
        b.on_top((dd < 3) & rock & ~b.lit_top(), "opt_iron", 1)
        b.top((dd < 0.8) & rock & ~b.lit_top(), "ochre")
    # three siege guns run out through the ram
    gx, gy, gz = b.m._grid()
    for cy, cz, r0, x1 in ((66, 44, 10, 470), (22, 54, 12, 478), (-26, 42, 10, 462)):
        rr = np.hypot(gy - cy, gz - cz)
        for p0, p1, r1, mat in ((330, 404, r0 + 5, "opt_iron"), (400, x1, r0 - 3, "gunmetal"), (412, 420, r0, "ochre2"), (436, 443, r0 - 1, "ochre2"), (x1 - 14, x1, r0, "hazard_k")):
            b.g[np.broadcast_to((gx > p0) & (gx < p1) & (rr < r1), b.g.shape)] = V.M[mat]
        b.g[np.broadcast_to((gx > x1 - 5) & (gx < x1 + 1) & (rr < r0 - 5), b.g.shape)] = V.M["ember"]
    b.scatter(rock | rock2, 2600, (6, 13), lambda px, py: 8, ["rusty", "olive2", "opt_iron", "ochre2", "gunmetal"], ["ochre", "hazard_k", "steel2"], "lamp_amber",
              lambda px, py: b.rng.uniform(0, 3.1), flat=3)
    # chains from rock to hulls
    for y0, y1 in ((-46, -58), (-20, -22), (30, 34), (90, 110), (54, 70)):
        dd, t = b.along([(196, y0), (274, y1)])
        lk = np.mod(t * 9, 1)
        b.g[(dd < np.where(lk < 0.55, 4.6, 2.2)), 30:36] = V.M["opt_iron"]
        b.top((dd < 1.4) & (lk < 0.55), "bare_metal")
    # the spine's upper deck: the foundry aft, the town amidships
    up = b.inset(spine, 7) & (x < 188)
    b.slab(up, 30, 38, "olive2", top="opt_iron", rim="ochre2")
    b.greeble(spine & ~up & (x < 250), 420, ["gunmetal", "rusty", "opt_iron", "ochre2"], "green_glow_dim", size=(2, 9), tall=6)
    b.patches(b.inset(up, 1), 420, (5, 26, 4, 13), ["gunmetal", "rusty", "olive2", "opt_iron2", "grime", "rust_streak", "ochre2"])
    main = (np.abs(y - 2) < 4) & (x > -210) & (x < 190)
    town = up & (x > -206) & (x < 176) & ~main
    b.town(town, 38, 12, lambda px, py: 8 + 26 * np.exp(-((px + 60) / 80.0) ** 2 - ((py - 28) / 34.0) ** 2) + 5 * np.sin(px * 0.2) ** 2,
           ["rusty", "olive", "ochre2", "opt_iron", "olive2", "rust_streak", "red2", "teal2"], ["ochre", "hazard_k", "steel2", "ochre2"], "lamp_amber", gap=2, skip=0.08)
    b.top(main, "ter_dirt2")
    b.top(main & (np.abs(np.abs(y - 2) - 3.4) < 0.7) & (np.mod(x, 9) < 2), "lamp_amber")
    for k, lx in enumerate(range(-196, 176, 17)):        # washing lines and awnings over the street
        b.slab(b.rect(lx, lx + 5, -5, 9), 47 + k % 3 * 2, 48 + k % 3 * 2, ["banner", "red2", "ochre", "rusty"][k % 4])
    # the big hall, with its banner mast
    for w, dp, z0, z1, m in ((56, 34, 38, 62, "olive2"), (46, 28, 62, 72, "rusty"), (30, 20, 72, 82, "olive2")):
        b.block(-58, 32, w, dp, z0, z1, m, "ochre")
    b.slab(b.disc(-66, 34, 1.8), 82, 111, "steel2")
    b.g[(np.abs(y - 34) < 1.0) & (x < -66) & (x > -104), 92:109] = V.M["banner"]
    b.g[(np.abs(y - 34) < 1.0) & (x < -80) & (x > -90), 97:104] = V.M["stencil"]
    b.m.anchor("core", -58, 32)
    # foundry: casting floor, crucible, chimneys
    fd = up & (x < -214)
    b.slab(b.inset(fd, 2) & (x > -392), 38, 46, "opt_iron", rim="hazard")
    b.patches(b.inset(fd, 4) & (x > -388), 150, (5, 24, 4, 13), ["gunmetal", "rusty", "opt_iron2", "grime", "rust_streak", "hazard_k"])
    pour = np.hypot(x + 300, (y - 4))
    b.g[pour < 24, 36:] = 0
    b.slab((pour < 27) & (pour > 21), 38, 56, "gunmetal", top="hazard")
    b.top((pour < 27) & (pour > 21) & (np.mod(np.arctan2(y - 4, x + 300) * 10 / np.pi, 2) < 1), "hazard_k")
    b.slab(pour < 21, 36, 44, "ember")
    b.top((pour < 21) & (smooth(b.rng, x.shape, 10) > 0.5), "furnace")
    for pts in ([(-276, 4), (-250, 4), (-236, -30)], [(-300, -18), (-300, -44)], [(-322, 4), (-370, 4), (-384, 30)]):
        dd, t = b.along(pts)
        b.slab((dd < 4) & fd, 44, 48, "gunmetal")
        b.g[(dd < 2.6) & fd, 46:] = 0
        b.top((dd < 2.6) & fd, "ember")
        b.top((dd < 1.1) & fd & (np.mod(t * 17, 1) < 0.7), "furnace")
    for cx, cy, r, z in ((-346, 36, 10, 106), (-372, 34, 8, 92), (-322, 40, 7, 88), (-350, -34, 9, 98), (-384, -30, 7, 80), (-256, 38, 6, 78), (-250, -38, 5, 70)):
        b.slab(b.disc(cx, cy, r + 3), 38, 52, "gunmetal", rim="ochre2")
        b.slab(b.disc(cx, cy, r), 38, z, "rusty")
        for q in range(58, z, 11):
            b.g[b.disc(cx, cy, r + 0.9), q:q + 2] = V.M["ochre2"]
        b.slab(b.disc(cx, cy, r + 1.2) & ~b.disc(cx, cy, r - 2.4), z - 3, z + 1, "hazard_k")
        b.g[b.disc(cx, cy, r - 2.4), z - 7:] = 0
        b.slab(b.disc(cx, cy, r - 2.4), z - 9, z - 7, "ember", top="furnace")
    # hull 2: container stacks in rows, its own old bridge at the bow
    cols = ["red2", "ochre", "teal2", "olive", "steel2", "banner", "rusty", "blue2", "ochre2"]
    for i, cx in enumerate(range(-200, 0, 30)):
        for j, cy in enumerate(range(72, 142, 11)):
            if (rock2 & b.rect(cx, cx + 27, cy, cy + 9)).any():
                continue
            hi = int(b.rng.integers(0, 5)) if b.rng.random() > 0.1 else 0
            for k in range(hi):
                m = b.rect(cx, cx + 27, cy, cy + 9)
                b.slab(m, 30 + k * 8, 37 + k * 8, cols[int(b.rng.integers(len(cols)))])
                b.top(m & (np.mod(x - cx, 4) < 1), "hazard_k")
    for w, dp, z0, z1, m in ((44, 50, 30, 48, "rusty"), (34, 42, 48, 58, "olive2"), (24, 34, 58, 66, "rusty")):
        b.block(88, 98, w, dp, z0, z1, m, "ochre")
    b.slab(b.rect(99, 101, 84, 112), 59, 64, "lamp_amber")
    # gantry crane straddling the stacks
    for cx in (-176, 6):
        b.arch(cx - 5, cx + 5, 62, 152, 28, 84, 6, "ochre", "hazard_k", "lamp_amber")
        b.slab(b.rect(cx - 9, cx + 9, 96, 112), 76, 88, "opt_iron", rim="ochre")
        b.slab(b.rect(cx - 0.8, cx + 0.8, 103, 105), 62, 76, "dark")
    # the dry dock to starboard: your way in, open to space at the bow end
    dy = -112.0
    dock = (x > -330) & (x < 206) & (y < -56) & (y > -168)
    b.slab(b.inset(dock, 5), 0, 4, "gunmetal2")
    b.slab(dock, 3, 9, "gunmetal", top="hdeck2")
    b.plates(dock, "hdeck2", "gunmetal2", 17, 13)
    b.patches(b.inset(dock, 2), 150, (6, 22, 5, 13), ["rusty", "opt_iron", "hdeck3", "rust_streak", "ochre2"])
    wall = dock & (y < -156)
    b.slab(wall, 9, 24, "olive2", top="rusty", rim="hazard_k")
    b.greeble(wall, 170, ["rusty", "gunmetal", "ochre2"], "green_glow_dim", size=(3, 10), tall=7)
    b.top(dock & (x > 200), "hazard")
    b.top(dock & (x > 200) & (np.mod(y + 300, 8) < 4), "hazard_k")
    b.top(dock & (np.abs(y - dy + 0) < 0.8) & (x > -60) & (np.mod(x, 14) < 8), "lamp_white")
    for px, r in ((160, 30), (84, 32), (4, 32)):
        b.pad(px, dy, r, 9, "opt_iron", "hazard", "green_glow")
    # a ship on the slip: keel, ribs and the first plates
    for k in range(17):
        rx = -314 + k * 13
        w = 34 * np.sin(np.pi * np.clip((k + 1.5) / 18.5, 0, 1)) ** 0.6
        m = (np.abs(x - rx) < 1.8) & (np.abs(y - dy) < w)
        zt = 14 + 26 * (np.abs(y - dy) / max(w, 1)) ** 2.4
        b.raise_to(m, 9, zt + 4, "ochre")
        b.g[m & (np.abs(y - dy) < w - 6), 9:11] = 0
    b.slab((np.abs(y - dy) < 3) & (x > -318) & (x < -100), 10, 18, "opt_iron", top="ochre2")
    sk = np.abs(y - dy) / np.maximum(34 * np.sin(np.pi * np.clip((x + 334) / 240.0, 0.001, 1)) ** 0.6, 1)
    skin = (sk > 0.72) & (sk < 1.0) & (x > -316) & (x < -196)
    b.raise_to(skin, 12, 36, "steel2")
    b.top(skin & (np.mod(x, 13) < 1), "gunmetal")
    b.top(skin & (x > -200), "furnace")
    # jib cranes over it, and tunnel mouths into the spine
    for cx, reach in ((-268, 70), (-150, 84), (52, 58)):
        b.slab(b.rect(cx - 6, cx + 6, -66, -54), 28, 74, "ochre2", rim="hazard_k")
        jib = b.rect(cx - 3, cx + 3, -60 - reach, -50)
        b.slab(jib, 72, 77, "ochre", rim="hazard_k")
        b.g[jib & (np.mod(y, 9) < 4) & (np.abs(x - cx) < 2), 73:77] = 0
        b.slab(b.rect(cx - 0.8, cx + 0.8, -58 - reach, -56 - reach), 40, 72, "dark")
        b.slab(b.rect(cx - 5, cx + 5, -62 - reach, -52 - reach), 34, 40, "red2", top="hazard_k")
    for tx in (-84, 4, 92, 164):
        b.g[b.rect(tx - 15, tx + 15, -58, -46), 9:27] = 0
        b.g[b.rect(tx - 15, tx + 15, -48, -45), 9:27] = V.M["window_dim"]
        b.g[b.rect(tx - 18, tx - 15, -58, -46), 9:30] = V.M["hazard"]
        b.g[b.rect(tx + 15, tx + 18, -58, -46), 9:30] = V.M["hazard"]
    # draped clan banners on the outer walls
    for bx, by, z0, z1, cloth in ((-250, -168.5, 7, 24, "banner"), (-40, -168.5, 7, 24, "red2"), (120, -168.5, 7, 24, "banner"), (-186, -53, 12, 38, "red2"), (130, -53, 12, 38, "banner")):
        b.g[(np.abs(x - bx) < 11) & (np.abs(y - by) < 1.3), z0:z1] = V.M[cloth]
        b.g[(np.abs(x - bx) < 4) & (np.abs(y - by) < 1.3), z0 + 6:z1 - 6] = V.M["stencil"]
    # drives: no two alike
    for cy, w, x0 in ((6, 96, -446), (106, 70, -352)):
        b.slab(b.rect(x0, x0 + 40, cy - w / 2.0, cy + w / 2.0), 6, 40, "opt_iron", rim="hazard")
        b.greeble(b.rect(x0 + 2, x0 + 38, cy - w / 2.0 + 2, cy + w / 2.0 - 2), 60, ["rusty", "gunmetal", "copper"], "green_glow_dim", size=(3, 9), tall=6)
    b.bells(-460, [(28, 23, 20), (-20, 22, 17), (-44, 12, 7)], "hazard_k", "rust_ring", "green_glow")
    b.bells(-366, [(90, 22, 13), (122, 21, 14)], "hazard_k", "rust_ring", "green_glow")
    b.bells(-344, [(-94, 6, 6), (-130, 6, 6)], "hazard_k", "rust_ring", "green_glow")
    for px, py, r, t in ((300, 96, 13, 0.35), (288, -52, 13, -0.35), (-286, 122, 13, 0.7), (30, 144, 11, 0.5), (-250, -162, 9, -0.7), (-60, -162, 9, -0.7), (150, -162, 9, -0.6)):
        biggun(b, px, py, r, t, ("olive", "opt_iron", "ochre", "green_glow"))
    for px, py, r in ((120, 118, 13), (-196, -20, 11), (376, -30, 12)):
        b.scar(px, py, r)
    b.ports([8, 14, 17, 21, 25, 33, 36, 42, 45, 50, 54, 58, 65, 69, 76], ("olive2", "rusty", "olive", "ochre2", "rust_streak"), "lamp_amber", "window_dim", every=4)
    b.cliff_lights(("rock2", "rock3", "rock4"), "window", 14, 60, 0.42)
    b.grime("rust_streak", "bare_metal", 1.0)
    b.grime("grime", "soot", 0.6)
    for cx, cy in ((-436, 6), (-344, 106), (-300, 4)):
        b.soot(cx, cy, 40)
    b.prune()
    b.write("vx_mother_rust", (206, 84, dy, 44, 9))
    return b


if __name__ == "__main__":
    for f in sys.argv[1:] or ["concord", "vharr", "rust"]:
        {"concord": concord, "vharr": vharr, "rust": rust}[f]().export("vx_mother_" + f)
