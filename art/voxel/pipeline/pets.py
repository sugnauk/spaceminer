"""Animals that live with people (vx_pet_*), in fine voxels (see finer.py):
the pack ox and hens. Cats and dogs are own_pets.py.
godot/src/onfoot/pets.gd says who keeps which and moves them.

Run from the repo root:
    python3 art/voxel/pipeline/pets.py [names...] [--fast]

Every animal faces +x and stands on z 0. All have the bare name (standing)
and `_w0`..`_w3` (a full stride); the rest by kind:

| Kind | Models | Poses |
|---|---|---|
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


def tail(m, pts, r, mat, tip=None):
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        m.bar(a, b, r, tip if tip and i >= len(pts) - 3 else mat, r2=r * 0.92)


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


SIZE = {"hen": 0.7, "hen_v2": 0.7}       # drawn that small (KINDS in pets.gd): made in bigger cells (armour_blocks.py)
MODELS = {"packer": (packer, WALK + ("_l", "_e"))}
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
