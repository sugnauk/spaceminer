"""The Tinman, in loose parts the game poses itself (godot/src/art/limbs.gd,
strung together by godot/src/onfoot/duels/tinman_body.gd), and the smelter he
fights in.

Twice a person's height: Colossus plate round a furnace, a boiler on his back,
a sledge made from a press head and a Scatterhawk he holds like a pistol.
Coordinates are world voxels; a limb's own x runs along the bone.

    torso_0..2    his chest: cold, lit, white hot (a pauldron's plate gone)
    door          the furnace door, hung on its left edge
    boiler_0..2   drum, gauge and two stacks, hotter as he goes
    hips, head, pad, pad_x, arm, fore, fist, thigh, shin, foot
    hammer_0..2   the sledge, its head cold to glowing
    gun           the Scatterhawk
    pillar, pillar_x, channel, channel_end, mouth, shutter, ladle, anvil
    slag_0..2     a splash of slag cooling; glob: one in the air
    scrap_0..3    plate knocked off him

    python3 art/voxel/pipeline/boss_tinman.py [part ...] [--fast]
"""
import sys

import numpy as np

from finer import V, noise3

IRON, IRON2, YEL, YEL2 = "tn_iron", "tn_iron2", "tn_yel", "tn_yel2"


class Model(V.Model):
    """Masks may leave out an axis they don't depend on."""

    def fill(self, mask, mat, **kw):
        return super().fill(np.broadcast_to(mask, self.g.shape), mat, **kw)


def rr(a, b, r):
    """Distance outside a rounded box: <= 0 inside. a, b: lists of (coord, half)."""
    q = [np.maximum(np.abs(c) - (h - r), 0) for c, h in zip(a, b)]
    return np.sqrt(sum(x * x for x in q)) - r


def worn(m, seed=1, rust=0.70):
    """Old plate: rust in broad patches, and its edges rubbed bright."""
    n = noise3(m.g.shape, 9, seed) * 0.8 + noise3(m.g.shape, 3.0, seed + 1) * 0.2
    e = noise3(m.g.shape, 6, seed + 2)
    iron = np.isin(m.g, [V.M[IRON], V.M[IRON2]])
    yel = m.g == V.M[YEL]
    m.fill(iron & (n > rust), "tn_rust")
    m.fill(iron & (n > rust + 0.07), "tn_rust2")
    m.fill(yel & (n > 0.66), YEL2)
    m.fill(yel & (n > 0.76), IRON2)
    solid = m.g > 0
    p = np.pad(solid, 1)
    near = sum(p[1 + dx:p.shape[0] - 1 + dx, 1 + dy:p.shape[1] - 1 + dy, 1 + dz:p.shape[2] - 1 + dz].astype(np.int8)
               for dx, dy, dz in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)))
    m.fill(iron & solid & (near <= 3) & (e > 0.5), "tn_edge")
    return m


def hazard(m, on):
    X, Y, Z = m._grid()
    m.fill(on, YEL)
    m.fill(on & (np.floor((Y + Z + X) / 1.5) % 2 == 0), "tn_black")


def coals(m, on, heat, seed=4):
    """A bed of fire: dead, burning, white."""
    n = noise3(m.g.shape, 3.0, seed)
    m.fill(on, ("soot", "ember", "furnace")[heat])
    m.fill(on & (n > 0.5), ("ember", "furnace", "molten")[heat])
    m.fill(on & (n > 0.72), ("furnace", "molten", "molten")[heat])


# ------------------------------------------------------------------- the man


def torso(heat):
    m = Model(20, 24, 21)
    X, Y, Z = m._grid()
    wide = np.interp(Z, (0, 5, 12, 17, 19), (6.2, 7.6, 10.2, 9.8, 7.0))
    deep = np.interp(Z, (0, 5, 12, 17, 19), (5.0, 6.4, 7.8, 7.0, 4.6))
    q = (np.abs(Y) / wide) ** 3.2 + (np.abs(X) / deep) ** 3.0
    on = (q < 1) & (Z < 19)
    m.fill(on, IRON)
    m.fill(on & (Z < 4.5), IRON2)
    for z in (4.5, 14.0):                                               # belts of plate
        m.fill((q < 1.13) & (np.abs(Z - z) < 0.8), IRON2)
        m.fill((q < 1.13) & (q > 0.96) & (np.abs(Z - z) < 0.5) & (np.floor(Y * 2) % 5 == 0), "tn_edge")
    m.fill((q < 1.10) & (np.abs(np.abs(Y) - 6.6) < 0.8) & (Z > 4) & (Z < 14.5) & (X > 0), YEL)
    # the furnace: a round-cornered mouth in his chest
    mouth = rr((Y, Z - 9.2), (4.6, 4.0), 1.6)
    frame = (mouth < 1.4) & (X > 2.0) & (X < 8.4) & (Z < 14.8)
    m.fill(frame, "tn_pipe")
    hazard(m, frame & (mouth > 0.7) & (X > 7.6))
    m.fill((mouth < 0) & (X > 3.0), 0)
    coals(m, (mouth < 0.4) & (X > 2.0) & (X <= 3.2) & (mouth < 0), heat)
    bed = (mouth < 0) & (X > 3.0) & (X < 6.6) & (Z < 6.6 + 0.8 * np.sin(Y * 2.1) + 0.5 * np.sin(X * 3))
    coals(m, bed, heat, 7)
    # a collar the head sits in
    r = np.hypot(X - 0.6, Y)
    m.fill((r < 5.4) & (r > 3.4) & (Z > 17.4) & (Z < 20), IRON2)
    m.fill((r < 5.4) & (r > 3.4) & (Z > 19.4) & (Z < 20) & (np.floor(np.arctan2(Y, X) * 7 / np.pi) % 2 == 0), YEL)
    # louvres under the mouth
    for z in (1.2, 2.4, 3.6):
        m.fill((q < 1.05) & (q > 0.7) & (np.abs(Y) < 3.6) & (X > 0) & (np.abs(Z - z) < 0.3), ("soot", "ember", "furnace")[heat])
    worn(m, 11)
    if heat:                                                             # it glows through the seams
        n = noise3(m.g.shape, 6.0, 21) + noise3(m.g.shape, 2.0, 22) * 0.35
        line = np.abs(n - 0.68)
        skin = on & (q > 0.80) & (mouth > 1.6)
        m.fill(skin & (line < (0.022 if heat == 1 else 0.045)), "ember")
        m.fill(skin & (line < (0.008 if heat == 1 else 0.022)), "furnace")
    if heat == 2:                                                        # plate torn off his right breast
        gap = ((X - 5) / 4.0) ** 2 + ((Y - 7.6) / 2.8) ** 2 + ((Z - 14.2) / 3.0) ** 2 + (noise3(m.g.shape, 2.5, 31) - 0.5) * 0.9
        m.fill(on & (gap < 0.9), "ember")
        m.fill(on & (gap < 0.5), "furnace")
    return m


def door():
    m = Model(4, 11, 11)
    X, Y, Z = m._grid()
    q = rr((Y, Z - 5.2), (4.7, 4.2), 1.7)
    m.fill((q < 0) & (X > -0.9) & (X < 0.6), IRON2)
    m.fill((q < 0) & (q > -1.0) & (X > -0.9) & (X < 1.1), YEL)
    for z in (3.4, 5.2, 7.0):                                           # the slots you see the fire through
        m.fill((np.abs(Y) < 2.8) & (np.abs(Z - z) < 0.4) & (X > -1) & (X < 1), "furnace")
    m.box(-0.5, 2.6, 4.2, 1.8, 3.4, 6.2, "tn_edge")
    for z in (2.4, 8.0):
        m.box(-0.6, -4.9, z - 0.8, 1.2, -3.0, z + 0.8, "tn_edge")
    return worn(m, 5, 0.74)


def boiler(heat):
    m = Model(18, 20, 30)
    X, Y, Z = m._grid()
    r = np.hypot(X, Y)
    dome = np.where(Z > 13, np.sqrt(np.maximum(1 - ((Z - 13) / 4.0) ** 2, 0)), 1) * np.where(Z < 2, 0.86, 1)
    on = (r < 6.6 * dome) & (Z < 17)
    m.fill(on, "tn_cop")
    n = noise3(m.g.shape, 5, 3)
    m.fill(on & (n > 0.62), "tn_rust")
    m.fill(on & (n < 0.36), "tn_cop2")
    for z in (3.0, 8.0, 13.0):
        band = (r < 7.2) & (np.abs(Z - z) < 0.8)
        m.fill(band, IRON2)
        m.fill(band & (r > 6.6) & (np.floor(np.arctan2(Y, X) * 10 / np.pi) % 2 == 0) & (np.abs(Z - z) < 0.35), "tn_edge")
    if heat:
        hot = on & (r > 5.4) & (np.abs(Z - 5.5) < (0.9 if heat == 1 else 1.7))
        m.fill(hot, "ember" if heat == 1 else "furnace")
        hot = on & (r > 5.4) & (np.abs(Z - 10.5) < (0.6 if heat == 1 else 1.7))
        m.fill(hot, "ember" if heat == 1 else "furnace")
        m.fill(on & (r > 5.4) & (np.floor(np.arctan2(Y, X) * 5 / np.pi) % 2 == 0) & (np.abs(Z - 5.5) < 0.6), "furnace" if heat == 1 else "molten")
    for s in (-1, 1):                                                    # the stacks
        m.bar((-1.5, 4.4 * s, 11), (-3.4, 7.2 * s, 27), 1.7, "tn_pipe")
        m.bar((-3.2, 6.9 * s, 25.4), (-3.4, 7.2 * s, 27.4), 2.2, IRON2)
        m.bar((-3.3, 7.05 * s, 26.6), (-3.45, 7.25 * s, 28.0), 1.1, "soot" if not heat else "ember")
        m.bar((2.0, 6.2 * s, 2), (2.0, 6.6 * s, 12), 0.7, "tn_brass")
        m.bar((2.0, 6.6 * s, 12), (5.0, 4.0 * s, 14), 0.7, "tn_brass")
    g = np.hypot(Y, Z - 11.6)                                            # a gauge on the back of it
    m.fill((g < 2.4) & (X < -5.4) & (X > -7.8), "tn_brass")
    m.fill((g < 1.7) & (X < -7.0) & (X > -8.2), "white")
    m.fill((np.abs(Y - (Z - 11.6) * (0.7, 0.1, -0.7)[heat]) < 0.35) & (g < 1.6) & (X < -7.4) & (X > -8.6) & (Z > 11.2), "lamp_red")
    return m


def hips():
    m = Model(14, 18, 8)
    X, Y, Z = m._grid()
    q = rr((X, Y, Z - 3.6), (4.8, 6.6, 3.4), 2.0)
    m.fill(q < 0, IRON2)
    m.fill((q < 0.5) & (np.abs(Z - 5.6) < 0.8), "dark")
    m.box(4.2, -2.0, 3.6, 5.8, 2.0, 7.0, YEL)
    m.box(5.4, -1.0, 4.4, 6.2, 1.0, 6.2, "tn_pipe")
    for s in (-1, 1):                                                    # hanging tassets
        m.box(2.6, 2.6 * s - 1.8, 0, 5.4, 2.6 * s + 1.8, 4.2, IRON)
    return worn(m, 7)


def head():
    m = Model(14, 13, 13)
    X, Y, Z = m._grid()
    q = (X / 5.2) ** 2 + (Y / 5.2) ** 2 + (np.maximum(Z - 4.6, 0) / 6.4) ** 2
    on = (q < 1) & (Z < 10.8)
    m.fill(on, IRON)
    m.fill((np.abs(Y) < 0.8) & (q < 1.16) & (Z > 4.6), IRON2)
    m.fill((q < 1.12) & (Z < 1.6), IRON2)
    f = np.hypot(Y, Z - 5.0)                                             # one lamp for a face
    m.fill((f < 3.7) & (X > 2.6) & (X < 5.6), YEL)
    m.fill((f < 3.7) & (f > 2.9) & (X > 4.6) & (np.floor(np.arctan2(Z - 5, Y) * 6 / np.pi) % 2 == 0) & (X < 5.8), "tn_black")
    m.fill((f < 2.9) & (X > 4.6) & (X < 6.0), "tn_pipe")
    m.fill((f < 2.3) & (X > 5.0) & (X < 6.3), "lamp_amber")
    m.fill((f < 1.0) & (X > 5.4) & (X < 6.6), "molten")
    m.fill(((np.abs(Y) < 0.35) | (np.abs(Z - 5) < 0.35)) & (f < 3.0) & (X > 5.9) & (X < 6.9), "tn_pipe")
    for s in (-1, 1):
        m.bar((0, 4.6 * s, 4), (0, 5.8 * s, 4), 1.7, "tn_edge")
        m.bar((-1, 5.0 * s, 3), (-4.4, 3.2 * s, 0.6), 0.7, "tn_brass")
    return worn(m, 9)


def pad(torn=False):
    """The left shoulder; the right is its mirror. Pivot: the joint, under its middle."""
    m = Model(17, 13, 12)
    X, Y, Z = m._grid()
    q = (X / 7.2) ** 2 + ((Y + 1) / 6.0) ** 2 + (Z / 9.0) ** 2
    on = (q < 1) & (q > 0.46)
    m.fill(on, IRON)
    m.fill(on & (np.abs(X) < 1.6), YEL)
    m.fill((q < 1.12) & (q > 0.46) & (Z < 2.0), IRON2)
    hazard(m, (q < 1.12) & (q > 0.95) & (Z < 2.0) & (Y > -1))
    for x in (-4.4, 4.4):
        m.dot(x, 2.6, 6.0, "tn_edge", 0.8)
    m.bar((0, 1.0, 8.2), (0, 1.6, 11.0), 1.5, "tn_edge", 0.5)               # a spike off a drill
    worn(m, 13)
    if torn:
        n = noise3(m.g.shape, 4, 5)
        m.g[(n + X / 16.0 > 0.62)] = 0
        edge = (m.g > 0) & (n + X / 16.0 > 0.56)
        m.fill(edge, "ember")
    return m


def bone(l, r0, r1, seed, bands=(), sleeve=IRON, w=None):
    """A limb of plate from joint to joint, along x."""
    w = w or max(r0, r1) * 2 + 4
    m = Model(l + 2 * r0 + 2, w, w)
    X, Y, Z = m._grid()
    c = w / 2.0
    x = X + l / 2.0
    r = np.hypot(Y, Z - c)
    m.ellipsoid((-l / 2.0, 0, c), (r0, r0, r0), "tn_pipe")
    rad = np.interp(x, (0, l * 0.4, l), (r0 * 0.9, max(r0, r1), r1))
    m.fill((r < rad) & (x > r0 * 0.4) & (x < l), sleeve)
    for b in bands:
        m.fill((r < rad + 0.7) & (np.abs(x - b) < 0.8), IRON2)
        m.fill((r < rad + 0.7) & (r > rad) & (np.abs(x - b) < 0.3) & (np.floor(np.arctan2(Y, Z - c) * 6 / np.pi) % 2 == 0), "tn_edge")
    m.bar((-l / 2.0 + r0 * 0.6, r0 * 0.8, c), (l / 2.0 - 1, r1 * 0.8, c), 0.6, "tn_brass")
    return m


def arm():
    return worn(bone(8.0, 3.0, 2.7, 3, (5.4,)), 15)


def fore():
    m = bone(9.0, 2.8, 4.0, 4, (2.6, 7.4), YEL)
    X, Y, Z = m._grid()
    c = m.sz / 4.0
    m.box(-0.5, -2.0, c + 2.6, 4.2, 2.0, c + 4.8, IRON2)                      # a cuff of armour over the wrist
    return worn(m, 16)


def fist():
    m = Model(8, 8, 8)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y, Z - 4), (3.2, 3.0, 3.0), 1.2) < 0, "tn_iron2")
    for y in (-2.0, 0.0, 2.0):
        m.fill((np.abs(Y - y) < 0.75) & (X > 1.4) & (X < 3.8) & (np.abs(Z - 4) < 2.8), "tn_pipe")
    m.fill((np.abs(Y) < 2.8) & (X > 0.4) & (X < 1.4) & (Z > 6.4) & (Z < 7.4), "tn_edge")
    return m


def thigh():
    return worn(bone(7.5, 3.4, 3.2, 5, (4.8,)), 17)


def shin():
    m = bone(7.5, 3.0, 3.7, 6, (2.4, 6.6))
    X, Y, Z = m._grid()
    c = m.sz / 4.0
    m.box(-4.6, -2.0, c + 2.2, -0.6, 2.0, c + 4.4, YEL)                        # knee cop, on the front
    return worn(m, 18)


def foot():
    m = Model(15, 10, 6)
    X, Y, Z = m._grid()
    h = np.interp(X, (-5, 0, 3, 7), (4.6, 4.6, 3.4, 2.4))
    on = (rr((X - 1.0, Y), (6.0, 3.8), 1.6) < 0) & (Z < h)
    m.fill(on, IRON)
    m.fill(on & (Z < 1.0), "tn_pipe")
    hazard(m, on & (X > 4.4) & (Z > 1.0))
    return worn(m, 19)


def hammer(heat):
    """Along x: the grip at 0 of the shaft's own middle, the head at +x."""
    m = Model(38, 12, 12)
    X, Y, Z = m._grid()
    c = 6.0
    m.bar((-17.5, 0, c), (12, 0, c), 0.95, "tn_edge")
    for x in np.arange(-15.5, -4, 1.2):
        m.fill((np.hypot(Y, Z - c) < 1.3) & (np.abs(X - x) < 0.35), "dark")
    m.bar((-18.4, 0, c), (-17.2, 0, c), 1.7, YEL)
    m.bar((6.0, 0, c), (10.0, 0, c), 1.6, IRON2)
    # the head: a press block, faces up and down
    q = rr((X - 13.6, Y, Z - c), (4.4, 4.4, 5.8), 0.8)
    m.fill(q < 0, "tn_iron2")
    m.fill((q < 0) & (np.abs(np.abs(Z - c) - 4.9) < 0.95), "tn_edge")
    hazard(m, (q < 0) & (np.abs(Z - c) < 1.4) & ((np.abs(Y) > 3.8) | (np.abs(X - 13.6) > 3.8)))
    if heat:
        lo = {1: 3.6, 2: 1.8}[heat]
        n = noise3(m.g.shape, 3.0, 8)
        hot = (q < 0) & (np.abs(Z - c) > lo)
        m.fill(hot & (n > (0.45 if heat == 1 else 0.25)), "ember")
        m.fill(hot & (np.abs(Z - c) > lo + 1.0) & (n > 0.4), "furnace")
        if heat == 2:
            m.fill(hot & (np.abs(Z - c) > 4.6) & (n > 0.35), "molten")
    worn(m, 23)
    return m


def gun():
    """The Scatterhawk, as long as a person: grip at 0, muzzle at +x."""
    m = Model(26, 8, 11)
    X, Y, Z = m._grid()
    m.fill(rr((X - 0.5, Y, Z - 6.0), (6.4, 2.3, 2.6), 0.8) < 0, "tn_red")
    m.box(-5.6, -2.5, 5.4, 6.0, 2.5, 6.4, YEL)
    m.box(-1.2, -1.2, 0.4, 1.4, 1.2, 4.0, "dark")
    for y in (-1.3, 1.3):
        m.bar((5, y, 6.6), (12.2, y, 6.6), 1.35, "tn_iron2")
        m.bar((10.6, y, 6.6), (12.4, y, 6.6), 1.7, "tn_edge")
        m.bar((11.6, y, 6.6), (12.7, y, 6.6), 0.8, "soot")
    m.fill((np.hypot(X - 3.0, Z - 3.2) < 2.9) & (np.abs(Y) < 1.6), "tn_pipe")   # the drum
    m.fill((np.hypot(X - 3.0, Z - 3.2) < 1.2) & (np.abs(Y) < 2.0), "tn_brass")
    m.bar((-11.5, 0, 5.0), (-5, 0, 6), 1.6, "tn_pipe")
    return worn(m, 25)


# --------------------------------------------------------------- the smelter


def pillar(broken=False):
    m = Model(20, 20, 34)
    X, Y, Z = m._grid()
    s = rr((X, Y), (6.4, 6.4), 1.0)
    n = noise3(m.g.shape, 5, 41) * 0.7 + noise3(m.g.shape, 2, 42) * 0.3
    top = 32.0 if not broken else 7.0 + n * 9 - np.hypot(X - 2, Y) * 0.25
    m.fill((s < 0) & (Z < top), "ter_conc")
    m.fill((s < 0) & (Z < top) & (n > 0.62), "ter_conc2")
    m.fill((rr((X, Y), (7.6, 7.6), 1.0) < 0) & (Z < 3.2), IRON2)
    if not broken:
        for z in (12.0, 24.0):
            m.fill((rr((X, Y), (7.0, 7.0), 1.0) < 0) & (np.abs(Z - z) < 1.1), IRON)
        hazard(m, (s < 0.4) & (s > -0.8) & (Z > 4.0) & (Z < 8.0))
        m.fill((rr((X, Y), (7.8, 7.8), 1.0) < 0) & (Z > 29.6) & (Z < 32), IRON2)
        m.bar((-3, -7.0, 3), (-3, -7.0, 31), 0.8, "tn_cop")
        m.bar((3, -7.0, 3), (3, -7.0, 31), 0.6, "tn_brass")
    else:
        for x, y in ((-4, -4), (4, -4), (-4, 4), (4, 4), (0, 4)):          # the iron in it, bent over
            m.bar((x, y, 5), (x + 0.6, y - 0.4, 15 + x * 0.5), 0.45, "tn_rust2")
            m.bar((x + 0.6, y - 0.4, 15 + x * 0.5), (x + 3, y - 2, 17.4 + x * 0.4), 0.45, "tn_rust2")
        r = np.random.default_rng(5)
        for _ in range(16):
            a, d, k = r.random() * 6.28, 6.0 + r.random() * 2.6, 0.8 + r.random() * 1.1
            m.fill(rr((X - np.cos(a) * d, Y - np.sin(a) * d, Z - k * 0.7), (k, k * 0.8, k * 0.8), 0.3) < 0, "ter_conc")
    return worn(m, 43)


def channel(end=False):
    """One floor tile of the pouring channel, along x, slag moving in it."""
    m = Model(16, 16, 3)
    X, Y, Z = m._grid()
    m.fill((np.abs(Y) < 6.4) & (Z < 2.0), IRON2)
    m.fill((np.abs(Y) < 6.4) & (np.abs(Y) > 4.6) & (Z < 2.4) & (np.floor((X + 8) / 4) % 2 == 0), "tn_black")
    m.fill((np.abs(Y) < 6.4) & (np.abs(Y) > 4.6) & (Z < 2.4) & (np.floor((X + 8) / 4) % 2 == 1), YEL2)
    on = np.abs(Y) < 4.6
    if end:
        m.fill((X > 4.5) & (np.abs(Y) < 6.4) & (Z < 2.4), IRON)
        on = on & (X < 4.5)
    m.fill(on & (Z > 1.0), 0)
    m.fill(on & (Z < 1.4), "liq_lava")
    m.soft = False
    return m


def mouth():
    """The great furnace in the back wall."""
    m = Model(52, 14, 40)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y - 1), (25.0, 5.6), 2.0) < 0, "tn_pipe")
    m.fill(Z > 38, 0)
    m.fill((rr((X, Y - 1), (25.6, 6.0), 2.0) < 0) & ((np.abs(Z - 2) < 2) | (np.abs(Z - 36) < 1.6)), IRON2)
    a = np.where(Z > 14, np.hypot(X / 13.0, (Z - 14) / 13.0), np.abs(X) / 13.0)
    arch = (a < 1) & (Z > 4)
    m.fill((a < 1.22) & (Z > 3) & (Y > 5.6) & (Y < 7.0), YEL2)
    m.fill((a < 1.22) & (Z > 3) & (Y > 6.0) & (Y < 7.0) & (np.floor(np.arctan2(Z - 14, X) * 8 / np.pi) % 2 == 0), "tn_black")
    m.fill(arch & (Y > 0), 0)
    n = noise3(m.g.shape, 5, 51)
    fire = arch & (Y > -1.0) & (Y <= 0.4)
    m.fill(fire, "furnace")
    m.fill(fire & (n > 0.55), "molten")
    m.fill(fire & (n < 0.3), "ember")
    coals(m, arch & (Y > 0) & (Y < 6) & (Z < 7 + 1.5 * np.sin(X * 0.9)), 1, 52)
    for x in (-9.75, -6.5, -3.25, 0, 3.25, 6.5, 9.75):                  # the grate
        m.fill((np.abs(X - x) < 0.6) & arch & (Y > 5.2) & (Y < 6.4) & (Z < 20), "soot")
    for s in (-1, 1):
        m.bar((19 * s, 4.6, 0), (19 * s, 4.6, 38), 2.4, "tn_cop")
        for z in (8, 20, 32):
            m.bar((19 * s, 4.6, z - 1), (19 * s, 4.6, z + 1), 3.0, "tn_brass")
        m.fill((np.hypot(X - 19 * s, Z - 26) < 3.4) & (Y > 5.4) & (Y < 7), "tn_brass")
        m.fill((np.hypot(X - 19 * s, Z - 26) < 2.5) & (Y > 6.4) & (Y < 7), "lamp_amber")
    return worn(m, 53)


def leaf():
    """One door of the great furnace: hinge at x 0, its inner edge at x 13."""
    m = Model(28, 6, 30)
    X, Y, Z = m._grid()
    top = 14 + np.sqrt(np.clip(169 - (13 - X) ** 2, 0, None)) * 0.92
    on = (X > -0.6) & (X < 13.0) & (Z < top) & (np.abs(Y) < 1.3)
    m.fill(on, IRON2)
    edge = on & ((X < 1.4) | (X > 11.4) | (Z < 2) | (Z > top - 2.2))
    m.fill(edge | ((X > -0.6) & (X < 13.0) & (Z < top) & (np.abs(Y) < 1.9) & edge), YEL)
    for z in (6, 10, 14, 18):                                           # slots the fire shows through
        m.fill((X > 3.6) & (X < 9.4) & (np.abs(Z - z) < 0.6) & (np.abs(Y) < 1.6), "furnace")
    for z in (4, 17):
        m.bar((-0.4, 0, z - 1.5), (-0.4, 0, z + 1.5), 1.7, "tn_edge")
    m.box(9.6, 1.0, 11.4, 11.2, 2.8, 15.0, "tn_brass")
    return worn(m, 55)


def chute(broken=False):
    """A coal hopper on the back wall, and the trough it feeds the furnace by."""
    m = Model(32, 22, 40)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 4, 56)
    # legs and the wide box over them
    for x in (-9, 9):
        for y in (-5, 5):
            m.bar((x, y, 0), (x, y, 16), 1.2, IRON2)
    wx = np.interp(Z, (10, 20, 33), (4.0, 11.0, 12.0))
    wy = np.interp(Z, (10, 20, 33), (3.4, 7.0, 7.6))
    q = np.maximum(np.abs(X) - wx, np.abs(Y) - wy)
    box = (q < 0) & (Z > 10) & (Z < 33)
    m.fill(box, YEL)
    m.fill((q < 0.9) & (q > -1) & (np.abs(Z - 32) < 1.0), "tn_brass")
    m.fill((q < 0.9) & (q > -1) & (np.abs(Z - 20) < 0.9), IRON2)
    hazard(m, box & (q > -1) & (Z > 21.5) & (Z < 25.5))
    m.fill((q < -1.3) & (Z > 28), 0)
    m.fill((q < -1.2) & (Z > 24) & (Z < 30.5 + 2.4 * n), "soot")
    coals(m, (q < -1.2) & (Z > 27) & (Z < 30.5 + 2.4 * n) & (n > 0.5), 1, 60)            # it is alight already
    # a mouth at the front, the coal in it catching
    m.fill((np.abs(X) < 5.2) & (Y > 1) & (Y < 9.5) & (Z > 4) & (Z < 13 - 0.5 * Y), IRON2)
    m.fill((np.abs(X) < 4.0) & (Y > 2) & (Y < 9.6) & (Z > 5.4) & (Z < 11.8 - 0.5 * Y), 0)
    coals(m, (np.abs(X) < 4.0) & (Y > 1) & (Y < 8.6) & (Z > 5.2) & (Z < 7.4 + n), 1, 57)
    m.bar((-13, 4, 21), (-13, 8.5, 29), 0.9, "tn_edge")
    m.box(-14.4, 7.4, 28, -11.6, 10.0, 31, "lamp_red")
    if broken:                                                           # stove in, its coal across the floor
        m.fill((Z > 15 + 9 * n + 0.35 * X), 0)
        heap = (np.hypot(X / 13.0, (Y - 3) / 7.5) < 0.75 + 0.35 * n) & (Z < 7.5 * (1.15 - np.hypot(X / 13.0, (Y - 3) / 7.5)) + 2 * n)
        m.fill(heap, "soot")
        m.fill(heap & (n > 0.6), "tn_black")
        m.fill(heap & (n < 0.26), "ember")
        for a, b in (((-12, 7, 0), (-3, 9, 6)), ((4, 8, 1), (13, 5, 3))):
            m.bar(a, b, 1.1, YEL2)
    return worn(m, 58)


def core():
    """The fire in his chest, a bank of coals in the open door. Pivot: its foot."""
    m = Model(12, 13, 15)
    m.ellipsoid((0, 0, 5.4), (2.8, 3.9, 4.8), "furnace")
    m.ellipsoid((1.6, 1.2, 7.0), (1.8, 1.8, 2.4), "tn_edge")
    m.ellipsoid((1.8, -1.6, 4.0), (1.6, 1.6, 2.0), "tn_edge")
    return m


def bellow():
    """One lung: ribbed hide between two boards. Pivot: the middle of its foot."""
    m = Model(14, 12, 18)
    X, Y, Z = m._grid()
    z = np.clip(Z - 1.5, 0, 13)
    rib = 0.75 * np.abs(((z / 2.6) % 1) - 0.5) * 2
    q = rr((X, Y), (5.4, 3.9), 1.8) + rib + np.abs(z - 6.5) * 0.10
    m.fill((q < 0) & (Z > 1) & (Z < 15), "tn_cop")
    m.fill((q < 0) & (Z > 1) & (Z < 15) & (rib > 0.5), "soot")
    for lo in (0, 14.4):
        m.fill((rr((X, Y), (5.8, 4.3), 1.6) < 0) & (Z >= lo) & (Z < lo + 1.8), YEL)
    m.bar((0, 0, 15), (0, 0, 17.6), 1.5, "tn_brass")
    return worn(m, 59)


def shutter():
    """One tile of the slab that drops behind you."""
    m = Model(17, 8, 28)
    X, Y, Z = m._grid()
    m.fill((np.abs(Y) < 2.4), IRON)
    m.fill((np.abs(Y) < 3.0) & (np.floor(Z / 3.5) % 2 == 0), IRON2)
    hazard(m, (np.abs(Y) < 3.2) & (Z < 4.5))
    m.fill((np.abs(Y) < 3.4) & (np.abs(Z - 20) < 1.0) & (np.abs(X) < 5), "lamp_red")
    return worn(m, 61)


def ladle():
    m = Model(24, 24, 22)
    X, Y, Z = m._grid()
    r = np.hypot(X, Y)
    w = np.interp(Z, (3, 18), (6.5, 9.4))
    m.fill((r < w) & (Z > 3) & (Z < 19), "tn_pipe")
    m.fill((r < w + 0.8) & ((np.abs(Z - 17.6) < 1.2) | (np.abs(Z - 9) < 0.8)), IRON)
    m.fill((r < w - 1.6) & (Z > 16), 0)
    m.fill((r < w - 1.6) & (Z > 14) & (Z < 16.6), "liq_lava")
    for s in (-1, 1):
        m.bar((0, 9.0 * s, 12), (0, 11.4 * s, 12), 1.8, "tn_edge")
        m.box(-3.4, 9.6 * s - 1.2, 0, 3.4, 9.6 * s + 1.2, 11, IRON2)
    return worn(m, 63)


def anvil():
    m = Model(20, 12, 12)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y), (5.0, 4.0), 1.0) < 0, "tn_pipe")
    m.fill(Z > 7, 0)
    m.fill((np.abs(X) < 7) & (np.abs(Y) < 3.4) & (Z > 7) & (Z < 11), "tn_iron2")
    m.fill((np.abs(Y) < 3.4 * np.clip((9.5 - X) / 3, 0, 1)) & (X >= 6.5) & (Z > 8.4) & (Z < 11), "tn_iron2")
    m.fill((np.abs(X) < 7) & (np.abs(Y) < 3.4) & (Z > 10.4) & (Z < 11), "tn_edge")
    m.fill((np.abs(X + 2) < 3) & (np.abs(Y) < 1.0) & (Z > 11) & (Z < 11.8), "furnace")
    return m


def slag(k):
    m = Model(40, 40, 3)
    X, Y, Z = m._grid()
    a = np.arctan2(Y, X)
    r = np.hypot(X, Y) / (15.5 + 1.8 * np.sin(a * 3 + 1) + 1.3 * np.sin(a * 7 + 2) + 0.8 * np.sin(a * 13))
    on = (r < 1) & (Z < 1.5 - r)
    n = noise3(m.g.shape, 4, 71)
    m.fill(on, ("furnace", "ember", "soot")[k])
    m.fill(on & (n > 0.5) & (r < 0.85), ("molten", "furnace", "ember")[k])
    m.fill(on & (n < 0.32), ("ember", "soot", "soot")[k])
    m.soft = False
    return m


def glob():
    m = Model(9, 9, 9)
    m.ellipsoid((0, 0, 4.5), (3.8, 3.2, 3.2), "ember")
    m.ellipsoid((0.5, 0.2, 4.7), (3.4, 2.9, 2.9), "furnace")
    m.ellipsoid((1.2, 0.3, 5.4), (2.4, 2.0, 2.2), "molten")
    return m


def scrap(k):
    m = Model(9, 9, 5)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 3, 80 + k)
    on = (rr((X, Y), (3.6 - k * 0.4, 2.4 + k * 0.3), 0.6) < (n - 0.6) * 2) & (np.abs(Z - 2 - 0.12 * X * X) < 0.8)
    m.fill(on, (IRON, YEL, IRON2, IRON)[k])
    m.fill(on & (n < 0.4), "ember")
    return worn(m, 80 + k)


PARTS = {"core": core, "door": door, "leaf": leaf, "chute": chute, "chute_x": lambda: chute(True), "bellow": bellow, "hips": hips, "head": head, "pad": pad, "pad_x": lambda: pad(True), "arm": arm, "fore": fore, "fist": fist,
         "thigh": thigh, "shin": shin, "foot": foot, "gun": gun, "pillar": pillar, "pillar_x": lambda: pillar(True),
         "channel": channel, "channel_end": lambda: channel(True), "mouth": mouth, "shutter": shutter, "ladle": ladle, "anvil": anvil, "glob": glob}
for _k in range(3):
    PARTS["torso_%d" % _k] = lambda k=_k: torso(k)
    PARTS["boiler_%d" % _k] = lambda k=_k: boiler(k)
    PARTS["hammer_%d" % _k] = lambda k=_k: hammer(k)
    PARTS["slag_%d" % _k] = lambda k=_k: slag(k)
for _k in range(4):
    PARTS["scrap_%d" % _k] = lambda k=_k: scrap(k)
FLOOR = ("channel", "slag", "mouth", "shutter")


def make(n):
    slow = "--fast" not in sys.argv
    m = PARTS[n]()
    m.book = "tinman"
    m.export("vx_tin_" + n, blend=slow, preview=slow)
    print(n, m.g.shape, "sheet", (m.sx + 2) * (m.sz + 1), flush=True)


def main():
    import multiprocessing
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    with multiprocessing.Pool(4) as pool:
        pool.map(make, [n for n in PARTS if not args or n in args], chunksize=1)


if __name__ == "__main__":
    main()
