"""Animals that live with people (vx_pet_*), in fine voxels (see finer.py):
godot/src/onfoot/pets.gd says who keeps which and moves them.

Run from the repo root:
    python3 art/voxel/pipeline/pets.py [names...] [--fast]

Every animal faces +x and stands on z 0. All have the bare name (standing)
and `_w0`..`_w3` (a full stride); the rest by kind:

| Kind | Models | Poses |
|---|---|---|
| cat | cat_ginger, cat_grey, cat_black, cat_patch | `_s` sitting, `_g` washing, `_l` loaf, `_z` asleep curled up, `_t` stretching |
| dog | dog_shep (working dog), dog_terrier, dog_guard (heavy, collared) | `_s` sitting, `_l` lying with its head up, `_z` asleep on its side, `_e` nose down |
| packer | packer (pack ox under its load) | `_l` couched, `_e` eating |
| hen | hen, hen_v2 | `_e` pecking, `_z` sitting |
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from finer import V  # noqa: E402
import armour_blocks as blocks  # noqa: E402
from nature import noise  # noqa: E402

TAU = math.tau
WALK = ("", "_w0", "_w1", "_w2", "_w3")


def phase(pose):
    return int(pose[2]) * TAU / 4 if pose.startswith("_w") else None


def tube(m, pts, radii, mat):
    """A rounded limb or body through these points."""
    for a, b, r, r2 in zip(pts, pts[1:], radii, radii[1:]):
        m.bar(a, b, r, mat, r2=r2)


def leg(m, hip, knee, foot, r, mat, paw=None):
    tube(m, (hip, knee, foot), (r * 1.7, r * 1.1, r * 0.85), mat)
    m.ellipsoid((foot[0] + r * 0.6, foot[1], r * 0.75), (r * 1.5, r * 1.15, r * 0.85), paw or mat)


def legs(m, ph, fore, hind, w, top, r, step, mat, paws=None, back=1.0):
    """Four legs, standing or in the stride `ph`; the hind ones bend back."""
    for x, front in ((fore, True), (hind, False)):
        for sd in (-1, 1):
            a = 0.0 if ph is None else ph + (0.0 if (sd > 0) == front else math.pi)
            dx = 0.0 if ph is None else math.sin(a) * step
            up = 0.0 if ph is None else max(0.0, math.cos(a)) * top * 0.2
            bend = 0.35 if front else -back
            leg(m, (x, sd * w, top), (x + dx * 0.45 + bend * 0.9, sd * w, top * 0.5 + up * 0.7), (x + dx - (0 if front else back * 0.3), sd * w, 0.6 + up), r * (1.0 if front else 1.12), mat, paws)


# -------------------------------------------------------------------- cats
CATS = {"ginger": ("wood_warm", "bark", "fabric_oat", "olive"), "grey": ("radiator", "gunmetal", "deck", "ochre"),
        "black": ("umbra_black", "smoke_dark", "umbra_black", "ochre"), "patch": ("ivory", "smoke_dark", "ivory", "olive")}


def cat_head(m, h, coat, pale, eye, asleep=False, down=0.0):
    x, y, z = h
    m.ellipsoid((x, y, z), (1.95, 1.9, 1.7), coat)
    m.ellipsoid((x + 1.5, y, z - 0.6 - down), (1.0, 1.05, 0.8), pale)
    m.dot(x + 2.4, y, z - 0.3 - down, "fabric_rust", 0.35)
    for sd in (-1, 1):
        m.bar((x - 0.3, y + sd * 1.15, z + 1.2), (x - 0.5, y + sd * 1.45, z + 2.9), 0.8, coat, r2=0.3)
        m.dot(x + 0.15, y + sd * 1.25, z + 1.8, "fabric_rust", 0.38)
        m.dot(x + 1.45, y + sd * 0.95, z + 0.35 - down * 0.5, "dark" if asleep else eye, 0.36)


def tail(m, pts, r, mat, tip=None):
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        m.bar(a, b, r, tip if tip and i >= len(pts) - 3 else mat, r2=r * 0.92)


def cat(pose, look):
    coat, mark, pale, eye = CATS[look]
    m = V.Model(28, 14, 18)
    X, Y, Z = m._grid()
    ph = phase(pose)
    if pose in ("_s", "_g"):                          # on its haunches, tail round its feet
        tube(m, ((-3.0, 0, 2.4), (-1.6, 0, 5.0), (0.6, 0, 8.2)), (2.7, 2.4, 1.6), coat)
        for sd in (-1, 1):
            m.ellipsoid((-1.8, sd * 1.7, 1.9), (2.4, 1.1, 1.9), coat)
            m.ellipsoid((0.4, sd * 1.8, 0.55), (1.4, 0.7, 0.55), pale)
            if pose == "_s" or sd < 0:
                leg(m, (0.8, sd * 0.95, 5.6), (1.5, sd * 0.95, 3.0), (1.6, sd * 0.95, 0.6), 0.62, coat, pale)
        m.ellipsoid((1.4, 0, 6.2), (1.0, 1.1, 1.9), pale)
        if pose == "_g":                              # a paw up to its mouth
            tube(m, ((1.0, 1.0, 5.6), (2.9, 1.5, 6.0), (3.4, 0.7, 7.7)), (1.0, 0.7, 0.75), coat)
            cat_head(m, (1.9, 0.2, 9.2), coat, pale, eye, True, 0.5)
        else:
            cat_head(m, (1.6, 0, 10.4), coat, pale, eye)
        tail(m, [(-4.6 + 1.0 * k, 2.6 + 0.7 * math.sin(k * 0.6), 0.75) for k in range(8)], 0.7, coat, mark)
    elif pose == "_l":                                # paws tucked under
        tube(m, ((-3.6, 0, 2.4), (0, 0, 2.7), (3.0, 0, 2.7)), (2.4, 2.8, 2.1), coat)
        m.fill((X > 3.2) & (X < 5.4) & (np.abs(Y) < 1.6) & (Z < 1.2), pale)
        cat_head(m, (4.7, 0, 5.2), coat, pale, eye)
        tail(m, [(-5.4 + 1.0 * k, 2.5 + 0.5 * math.sin(k * 0.55), 0.75) for k in range(7)], 0.7, coat, mark)
    elif pose == "_z":                                # curled up, nose under its tail
        ring = [(4.0 * math.cos(a), 3.0 * math.sin(a), 2.0) for a in np.linspace(0.5, 4.9, 12)]
        tube(m, ring, [1.7 + 0.8 * math.sin(k / 11 * math.pi) for k in range(12)], coat)
        m.ellipsoid((0, 0, 1.4), (3.0, 2.2, 1.4), coat)
        x, y = 3.0, 1.6
        m.ellipsoid((x, y, 2.6), (1.8, 1.9, 1.5), coat)
        m.ellipsoid((x + 0.2, y - 1.6, 2.1), (0.9, 0.9, 0.8), pale)
        for k in (-1, 1):
            m.bar((x + k * 1.1, y + 0.3, 3.4), (x + k * 1.4, y + 0.6, 4.8), 0.75, coat, r2=0.3)
        tail(m, [(4.6 * math.cos(a), 3.6 * math.sin(a), 1.0) for a in np.linspace(4.6, 6.5, 8)], 0.8, coat, mark)
    elif pose == "_t":                                # chest down, rump up
        tube(m, ((-3.6, 0, 6.0), (-0.4, 0, 4.8), (3.2, 0, 2.6)), (2.0, 1.9, 1.7), coat)
        for sd in (-1, 1):
            leg(m, (-3.8, sd * 1.2, 5.0), (-4.6, sd * 1.2, 2.8), (-3.8, sd * 1.2, 0.6), 0.65, coat, pale)
            tube(m, ((3.2, sd * 1.2, 2.2), (5.6, sd * 1.4, 0.8), (7.6, sd * 1.4, 0.6)), (0.95, 0.65, 0.65), coat)
            m.ellipsoid((7.9, sd * 1.4, 0.6), (0.9, 0.75, 0.55), pale)
        cat_head(m, (5.2, 0, 4.1), coat, pale, eye, True)
        tail(m, [(-5.0 - 0.45 * k * (1 - k * 0.12), 0, 6.8 + 1.0 * k) for k in range(8)], 0.68, coat, mark)
    else:
        bob = 0.0 if ph is None else 0.25 * math.cos(ph * 2)
        legs(m, ph, 3.4, -3.6, 1.15, 4.6 + bob, 0.6, 2.0, coat, pale, 1.0)
        tube(m, ((-4.2, 0, 5.7 + bob), (-1.0, 0, 5.7 + bob), (3.6, 0, 5.9 + bob), (5.4, 0, 7.4 + bob)), (1.95, 2.0, 1.95, 1.3), coat)
        m.fill((m.g == V.M[coat]) & (Z < 4.6 + bob) & (Z > 3.4) & (np.abs(X) < 4.4), pale)
        cat_head(m, (6.4, 0, 8.6 + bob), coat, pale, eye)
        sway = 0.0 if ph is None else math.sin(ph)
        tail(m, [(-5.4 - 2.6 * math.sin(k / 8 * 2.0), sway * 0.12 * k, 6.4 + bob + 0.9 * k) for k in range(9)], 0.65, coat, mark)
    body = m.g == V.M[coat]
    if look in ("ginger", "grey"):                    # tabby bars over the back
        m.fill(body & (np.mod(X + 0.5 * np.abs(Y), 2.4) < 0.75) & ((X < 3.4) if pose != "_z" else (Z > 2.0)) & (Z > 1.6), mark)
    elif look == "patch":
        n = noise(m, 5.0, 11)
        m.fill(body & (n > 0.55) & (Z > 1.4), mark)
        m.fill(body & (n < 0.3) & (Z > 1.4), "wood_warm")
    return m


# -------------------------------------------------------------------- dogs
# body length, chest radius, waist radius, leg, leg thickness, neck (forward, up), head size, muzzle, ears, tail
DOGS = {
    "shep": dict(coat="bark", saddle="umbra_black", pale="wood_warm", L=6.6, chest=2.75, waist=2.15, leg=7.0, r=0.8, neck=(3.0, 3.4), head=2.0, muz=2.7, ear="up", tail=1.0, thick=1.15, collar="fabric_rust"),
    "terrier": dict(coat="ivory", saddle="wood_warm", pale="ivory", L=4.3, chest=2.1, waist=1.8, leg=4.3, r=0.62, neck=(1.9, 2.4), head=1.75, muz=2.0, ear="fold", tail=0.55, thick=0.7, collar="teal2"),
    "guard": dict(coat="smoke", saddle="umbra_black", pale="bark", L=7.0, chest=3.5, waist=2.7, leg=7.0, r=1.05, neck=(2.8, 2.6), head=2.5, muz=2.3, ear="drop", tail=0.7, thick=0.9, collar="brass"),
}


def dog_head(m, d, h, down=0.0, asleep=False):
    x, y, z = h
    r, c = d["head"], d["coat"]
    m.ellipsoid((x, y, z), (r * 1.05, r * 0.95, r * 0.9), c)
    tip = (x + r * 0.7 + d["muz"], y, z - 0.5 - down)
    m.bar((x + r * 0.5, y, z - 0.35 - down * 0.3), tip, r * 0.58, d["pale"], r2=r * 0.42)
    m.dot(tip[0] + 0.45, y, tip[2] + 0.35, "dark", 0.62)
    for sd in (-1, 1):
        m.dot(x + r * 0.72, y + sd * r * 0.5, z + r * 0.35, "dark" if not asleep else c, 0.45)
        a = (x - r * 0.35, y + sd * r * 0.6, z + r * 0.55)
        if d["ear"] == "up":
            m.bar(a, (a[0] - 0.2, a[1] + sd * 0.45, a[2] + 2.5), 0.95, d["saddle"], r2=0.35)
        elif d["ear"] == "fold":
            m.bar(a, (a[0] - 0.1, a[1] + sd * 0.4, a[2] + 1.0), 0.75, d["saddle"])
            m.bar((a[0] - 0.1, a[1] + sd * 0.4, a[2] + 1.0), (a[0] + 1.2, a[1] + sd * 0.8, a[2] + 0.5), 0.6, d["saddle"], r2=0.4)
        else:
            m.bar(a, (a[0] - 0.1, a[1] + sd * 1.1, a[2] - 1.9), 0.85, d["saddle"], r2=0.65)


def collar(m, d, a, b):
    """A band round the neck where it runs from a to b."""
    X, Y, Z = m._grid()
    a, b = np.array(a, float), np.array(b, float)
    u = (b - a) / np.linalg.norm(b - a)
    q = a + (b - a) * 0.5
    t = (X - q[0]) * u[0] + (Y - q[1]) * u[1] + (Z - q[2]) * u[2]
    far = (X - q[0]) ** 2 + (Y - q[1]) ** 2 + (Z - q[2]) ** 2
    m.fill((m.g > 0) & (np.abs(t) < 0.55) & (far < 9.0), d["collar"])


def dog(pose, kind):
    d = DOGS[kind]
    c, L, R, W, G, r = d["coat"], d["L"], d["chest"], d["waist"], d["leg"], d["r"]
    m = V.Model(int(L * 2 + 26), 18, int(G + R * 2 + 16))
    X, Y, Z = m._grid()
    ph = phase(pose)
    side = R * 0.55
    if pose == "_s":
        top = (L * 0.42, 0, G + R * 0.55)
        tube(m, ((-L * 0.62, 0, R * 0.95), (-L * 0.2, 0, G * 0.62), top), (W * 1.12, W * 1.05, R * 0.86), c)
        for sd in (-1, 1):
            m.ellipsoid((-L * 0.4, sd * side * 1.25, R * 0.75), (R * 1.05, r * 1.7, R * 0.8), c)
            m.ellipsoid((L * 0.12, sd * side * 1.4, r * 0.8), (r * 2.3, r * 1.1, r * 0.8), d["pale"])
            leg(m, (L * 0.5, sd * side * 0.8, G * 0.9), (L * 0.62, sd * side * 0.8, G * 0.5), (L * 0.6, sd * side * 0.8, 0.6), r, c, d["pale"])
        h = (top[0] + d["neck"][0] * 0.7, 0, top[2] + d["neck"][1] + 0.4)
        a, b = (top[0], 0, top[2]), h
        m.bar(a, b, R * 0.66, c, r2=d["head"] * 0.72)
        tail(m, [(-L * 0.9 - 0.8 * k * d["tail"], 0.12 * k * k * 0.5, 0.95) for k in range(8)], r * d["thick"], c)
        back = (X < top[0] - 0.6) & (X + (Z - G) * 0.55 < -L * 0.05)
    elif pose in ("_l", "_z"):
        z = R * 0.86
        tube(m, ((-L * 0.8, 0, z * 0.95), (0, 0, z * 0.95), (L * 0.55, 0, z * 1.08)), (W, W * 0.96, R * 0.95), c)
        if pose == "_l":
            for sd in (-1, 1):
                m.ellipsoid((-L * 0.62, sd * side * 1.5, R * 0.7), (R * 1.05, r * 1.5, R * 0.72), c)
                m.ellipsoid((-L * 0.18, sd * side * 1.8, r * 0.8), (r * 2.2, r, r * 0.8), d["pale"])
                tube(m, ((L * 0.6, sd * side * 0.95, z * 0.7), (L * 1.0, sd * side, r), (L * 1.55, sd * side, r * 0.9)), (r * 1.5, r * 1.1, r * 1.05), c)
                m.ellipsoid((L * 1.6, sd * side, r * 0.85), (r * 1.4, r * 1.15, r * 0.85), d["pale"])
            a = (L * 0.62, 0, z * 1.3)
            h = (a[0] + d["neck"][0] * 0.8, 0, a[2] + d["neck"][1] * 0.95 + 0.6)
            b = h
            m.bar(a, b, R * 0.66, c, r2=d["head"] * 0.72)
        else:                                          # flat out, legs to one side, head down
            for x in (L * 0.55, L * 0.2, -L * 0.7, -L * 1.0):
                tube(m, ((x, R * 0.4, r * 1.5), (x + 0.6, R + G * 0.34, r), (x + 0.2, R + G * 0.62, r * 0.9)), (r * 1.6, r, r * 0.9), c)
                m.ellipsoid((x + 0.3, R + G * 0.66, r * 0.8), (r * 1.0, r * 1.4, r * 0.8), d["pale"])
            a = (L * 0.6, 0, z)
            b = h = (a[0] + d["neck"][0] + 1.6, 0.6, d["head"] * 0.85)
            m.bar(a, b, R * 0.66, c, r2=d["head"] * 0.75)
        tail(m, [(-L * 0.95 - 0.75 * k * d["tail"], 0.1 * k * k * 0.5, 0.95) for k in range(8)], r * d["thick"], c)
        back = Z > z * 1.35
    else:
        bob = 0.0 if ph is None else 0.35 * math.cos(ph * 2)
        zb = G + R * 0.35 + bob
        legs(m, ph, L * 0.62, -L * 0.74, side, G + bob * 0.5, r, G * 0.4, c, d["pale"], 1.3)
        tube(m, ((-L * 0.8, 0, zb + 0.2), (-L * 0.1, 0, zb + 0.35), (L * 0.55, 0, zb)), (W, W * 0.94, R), c)
        a = (L * 0.72, 0, zb + R * 0.3)
        if pose == "_e":
            h = (a[0] + d["neck"][0] * 1.25 + 0.6, 0, d["head"] + 0.9)
        else:
            h = (a[0] + d["neck"][0], 0, a[2] + d["neck"][1])
        b = h
        m.bar(a, b, R * 0.68, c, r2=d["head"] * 0.74)
        lift = 0.55 if kind != "guard" else 0.1
        wag = 0.0 if ph is None else math.sin(ph) * 0.18
        tail(m, [(-L * 1.0 - W * 0.4 - 0.8 * k * d["tail"], wag * k, zb + 0.7 + (lift * k * d["tail"] - (0.0 if kind == "terrier" else 0.09 * k * (7 - k)))) for k in range(8)], r * d["thick"], c)
        back = (Z > zb + R * 0.12) & (X < L * 0.7) & (X > -L * 1.1)
    dog_head(m, d, h, 0.9 if pose == "_e" else 0.0, pose == "_z")
    if kind == "terrier":
        n = noise(m, 5.0, 23)
        m.fill((m.g == V.M[c]) & back & (n > 0.42), d["saddle"])
        m.fill((m.g == V.M[c]) & ((X - h[0] + 0.6) ** 2 + (Y - h[1] - 1.2) ** 2 + (Z - h[2] - 0.6) ** 2 < 4.2), d["saddle"])
    else:
        m.fill((m.g == V.M[c]) & back, d["saddle"])
    if kind == "shep":                                 # lighter chest and belly
        m.fill((m.g == V.M[c]) & (X > L * 0.5) & (X < h[0] - 0.5) & (Z < h[2] - 1.5) & (np.abs(Y) < 1.6) & (X - L * 0.9 > (Z - G) * 0.4), d["pale"])
    collar(m, d, a, b)
    return m


# -------------------------------------------------------------- pack oxen
def packer(pose):
    """A shaggy pack ox, split hooves and short horns, with panniers and a roll."""
    m = V.Model(48, 28, 36)
    X, Y, Z = m._grid()
    ph = phase(pose)
    coat, dark, pale = "bark", "bark2", "th_bark"
    low = pose == "_l"
    bob = 0.0 if ph is None else 0.4 * math.cos(ph * 2)
    zb = (6.2 if low else 13.2) + bob
    if low:
        for sd in (-1, 1):
            m.ellipsoid((-7.0, sd * 4.6, 2.6), (4.2, 2.0, 2.6), coat)
            tube(m, ((6.8, sd * 3.2, 4.0), (10.2, sd * 3.6, 1.3), (6.8, sd * 4.2, 1.1)), (2.0, 1.3, 1.2), dark)
    else:
        legs(m, ph, 7.2, -7.6, 3.1, 9.0 + bob * 0.5, 1.45, 3.4, coat, "ochre2", 1.2)
    n = noise(m, 1.8, 5)
    tube(m, ((-8.2, 0, zb), (-1.0, 0, zb + 0.2), (6.4, 0, zb + 0.9)), (5.0, 5.4, 5.9), coat)
    m.ellipsoid((6.2, 0, zb + 4.4), (4.4, 3.6, 3.4), coat)
    body = m.g == V.M[coat]
    m.fill(body & (n > 0.6), dark)
    m.fill(body & (n < 0.3) & (Z > zb), pale)
    if not low:                                        # long hair under the belly
        m.fill((np.abs(X + 0.5) < 9.5) & (np.abs(Y) > 2.6) & (np.abs(Y) < 5.0) & (Z < zb - 1.5) & (Z > zb - 6.4 - 1.8 * n) & (n > 0.42), dark)
    h = (15.0, 0, 3.4) if pose == "_e" else (14.4, 0, zb + 3.4)
    m.bar((9.4, 0, zb + 1.6), h, 3.7, coat, r2=2.7)
    m.bar(h, (h[0] + 3.8, 0, h[2] - 2.0), 2.7, coat, r2=1.9)
    m.ellipsoid((h[0] + 4.3, 0, h[2] - 2.3), (1.5, 1.9, 1.5), pale)
    for sd in (-1, 1):
        m.dot(h[0] + 5.5, sd * 0.8, h[2] - 2.0, "dark", 0.45)
        m.dot(h[0] + 1.9, sd * 2.15, h[2] + 0.3, "dark", 0.55)
        m.bar((h[0] - 0.8, sd * 2.2, h[2] + 0.8), (h[0] - 1.6, sd * 4.8, h[2] + 0.2), 0.95, dark, r2=0.6)
        tube(m, ((h[0] - 0.3, sd * 1.5, h[2] + 2.1), (h[0] + 0.1, sd * 3.8, h[2] + 3.2), (h[0] + 1.4, sd * 4.5, h[2] + 5.2)), (0.95, 0.75, 0.4), "fabric_oat2")
    m.ellipsoid((h[0] + 0.4, 0, h[2] + 2.2), (1.9, 1.7, 1.3), dark)
    tail(m, [(-13.0 - 0.25 * k, (0.0 if ph is None else math.sin(ph) * 0.2 * k), zb + 2.2 - 1.15 * k) for k in range(8 if not low else 6)], 0.75, coat, dark)
    X, Y, Z = m._grid()
    ring = ((Y / 6.1) ** 2 + ((Z - zb - 0.3) / 6.2) ** 2)
    m.fill((np.abs(X + 1.2) < 5.6) & (ring < 1.0) & (Z > zb + 1.0) & (m.g > 0), "fabric_rust")           # blanket
    m.fill((np.abs(X + 1.2) < 5.6) & (np.abs(X + 1.2) > 4.8) & (ring < 1.0) & (Z > zb + 1.0) & (m.g > 0), "fabric_oat")
    for sd in (-1, 1):
        y = sd * 7.0
        m.box(-6.0, min(y - sd * 1.8, y + sd * 2.0), zb - 3.2, 3.6, max(y - sd * 1.8, y + sd * 2.0), zb + 3.2, "olive")
        m.box(-6.2, min(y - sd * 1.8, y + sd * 2.3), zb + 2.0, 3.8, max(y - sd * 1.8, y + sd * 2.3), zb + 3.7, "olive2")
        for x in (-4.2, 1.2):
            m.box(x, y + sd * 2.0 if sd > 0 else y - 2.6, zb - 3.2, x + 1.0, y + 2.6 if sd > 0 else y - 2.0, zb + 3.6, "bark2")
            m.dot(x + 0.5, y + sd * 2.6, zb + 1.4, "brass", 0.55)
    m.cylinder((-1.2, -6.0, zb + 7.4), 2.2, 12.0, "y", "fabric_oat")
    for y in (-3.6, 3.0):
        m.cylinder((-1.2, y, zb + 7.4), 2.4, 0.8, "y", "bark2")
    m.box(-0.9 - 5.0, -2.6, zb + 5.2, -3.9, 2.6, zb + 8.6, "wood_warm2")
    m.fill((m.g > 0) & (np.abs((X - h[0] - 2.4) + (Z - h[2]) * 0.4) < 0.5) & (X > h[0]), "fabric_rust")        # halter
    return m


# --------------------------------------------------------------------- hens
def hen(pose, white=False):
    m = V.Model(18, 10, 14)
    X, Y, Z = m._grid()
    coat, wing, tl = ("ivory", "ivory2", "smoke") if white else ("rust", "bark", "umbra_black")
    ph = phase(pose)
    z = 2.6 if pose == "_z" else 4.6
    if pose != "_z":
        for sd in (-1, 1):
            dx = 0.0 if ph is None else math.sin(ph + (0 if sd > 0 else math.pi)) * 1.3
            m.bar((0.2, sd * 0.9, 2.8), (0.2 + dx, sd * 0.9, 0.5), 0.36, "ochre")
            m.bar((0.0 + dx, sd * 0.9, 0.3), (1.4 + dx, sd * 0.9, 0.3), 0.34, "ochre")
    m.ellipsoid((0, 0, z), (3.4, 2.2, 2.3), coat)
    m.ellipsoid((1.6, 0, z + 0.3), (2.0, 1.9, 2.0), coat)
    for k in range(4):
        m.bar((-2.4, 0, z + 0.8), (-4.6 + k * 0.5, 0, z + 1.4 + k * 0.9), 0.75, tl, r2=0.5)
    m.fill((np.abs(Y) > 1.5) & (((X + 0.7) / 2.3) ** 2 + ((Z - z - 0.1) / 1.4) ** 2 < 1) & (np.abs(Y) < 2.5) & (m.g > 0), wing)
    nod = 0.0 if ph is None else 0.5 * math.cos(ph * 2)
    h = (4.6, 0, 1.6) if pose == "_e" else (3.4 + nod, 0, z + 3.6)
    m.bar((2.2, 0, z + 0.8), h, 1.3, coat, r2=0.95)
    m.ellipsoid(h, (1.15, 1.0, 1.05), coat)
    m.bar((h[0] + 0.9, 0, h[2]), (h[0] + 1.9, 0, h[2] - (0.9 if pose == "_e" else 0.2)), 0.45, "ochre", r2=0.3)
    m.bar((h[0] - 0.7, 0, h[2] + 1.2), (h[0] + 0.6, 0, h[2] + 1.3), 0.45, "war_red")
    m.dot(h[0] + 0.9, 0, h[2] - 1.0, "war_red", 0.45)
    for sd in (-1, 1):
        m.dot(h[0] + 0.5, sd * 0.85, h[2] + 0.25, "dark", 0.36)
    return m


def snug(m):
    """The same model in the smallest box round its middle: every cell of the
    box is graphics memory, empty or not."""
    k = np.argwhere(m.g > 0)
    c = np.array(m.g.shape[:2]) / 2
    hx, hy = (int(math.ceil(np.abs(k[:, i] + 0.5 - c[i]).max() / 2)) * 2 for i in (0, 1))
    out = V.Model(hx, hy, math.ceil(m.g.shape[2] / 2))
    x, y = int(c[0]) - hx, int(c[1]) - hy
    out.g[:, :, :m.g.shape[2]] = m.g[x:x + 2 * hx, y:y + 2 * hy]
    return out


CAT_POSES = WALK + ("_s", "_g", "_l", "_z", "_t")
DOG_POSES = WALK + ("_s", "_l", "_z", "_e")
MODELS = {"cat_" + k: ((lambda p, k=k: cat(p, k)), CAT_POSES) for k in CATS}
MODELS.update({"dog_" + k: ((lambda p, k=k: dog(p, k)), DOG_POSES) for k in DOGS})
MODELS["packer"] = (packer, WALK + ("_l", "_e"))
SIZE = {"hen": 0.7, "hen_v2": 0.7}       # drawn that small (KINDS in pets.gd): made in bigger cells (armour_blocks.py)
MODELS["hen"] = (hen, WALK + ("_e", "_z"))
MODELS["hen_v2"] = (lambda p: hen(p, True), WALK + ("_e", "_z"))


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    kw = dict(blend="--fast" not in sys.argv, preview="--fast" not in sys.argv)
    for n, (make, poses) in MODELS.items():
        if args and not any(n.startswith(a) for a in args):
            continue
        blocks.S = SIZE.get(n, 1.0)
        for pose in poses:
            m = blocks.whole(snug, make(pose))
            m.extra["true_shade"] = True
            m.export("vx_pet_" + n + pose, **kw)
        print(n, m.g.shape)


if __name__ == "__main__":
    main()
