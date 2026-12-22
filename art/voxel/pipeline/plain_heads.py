"""Galaxy at Large: PLAIN HEADS. Two characters at three levels of detail,
to settle how simple a head should be: a smooth shape in one skin colour,
clear eyes, a strong brow, hair in one clean shape, one thing you remember.

    python3 art/voxel/pipeline/plain_heads.py [names...] [--fast]

vx_chr_hero_<who><level> and vx_chr_herohair_<who><level>, drawn like
hero_heads.py. Level 1: eyes, brow, hair. 2: whites, nose, ears, a second
hair tone. 3: a jaw, a mouth, cut locks.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import heads as H  # noqa: E402
from hero_heads import AY, SH, SK, X, Y, Z, b, bb, put  # noqa: E402


def rb(x0, x1, y0, y1, z0, z1, r):
    """A box with every edge and corner rounded."""
    q = [np.maximum(np.abs(c - (lo + hi) / 2) - (hi - lo) / 2 + r, 0) for c, lo, hi in ((X, x0, x1), (Y, y0, y1), (Z, z0, z1))]
    return np.sqrt(q[0] ** 2 + q[1] ** 2 + q[2] ** 2) < r + 0.1


def loft(rows, r, g=0.0):
    """A shape given by its outline at a few heights: rows of (z, front,
    back, half width), corners rounded by r. g shrinks it (locks)."""
    rows = sorted(rows)
    zs = [q[0] for q in rows]
    f, k, w = (np.interp(Z, zs, [q[n] for q in rows]) for n in (1, 2, 3))
    f, k, w = f - g, k + g, w - g
    qx = np.maximum(np.abs(X - (f + k) / 2) - (f - k) / 2 + r, 0)
    qy = np.maximum(AY - w + r, 0)
    return (np.sqrt(qx ** 2 + qy ** 2) < r + 0.1) & (Z > zs[0]) & (Z < zs[-1] - g)


def face(lv, iris, fem=False):
    m = H.model()
    put(m, rb(-3, 2.5, -3, 3, 25, 31, 1), SH)
    s = rb(-4.5, 4.5, -4.5, 4.5, 28.5, 39, 1.6)
    if fem or lv == 3:                                  # the jaw narrows to a chin
        lo = 2.6 if fem else 3.4
        s &= (AY < np.interp(Z, (28.5, 31.5), (lo, 4.5))) & (X > np.interp(Z, (28.5, 31.5), (-2, -4.5)))
    put(m, s, SK)
    on = m.g != 0
    if lv > 1:
        put(m, rb(-1, 1, -5.5, 5.5, 32, 34.5, 0.7), SK)
        put(m, b(4, 5, -0.5, 0.5, 31.8, 33) if fem else b(4, 5.2, -0.8, 0.8, 31.6, 33.4), SK)
    if lv == 1:
        put(m, bb(4, 5, 1.2, 2.8, 32.5, 34.8) & on, "dark")
    else:
        put(m, bb(4, 5, 1.2, 3.5, 32.6, 34.6) & on, "white")
        put(m, bb(4, 5, 1.2, 2.5, 32.6, 34.6) & on, "dark" if lv == 2 else iris)
        if lv == 3:
            put(m, bb(4, 5, 1.2, 2, 32.6, 34) & on, "dark")
    if fem:
        put(m, bb(4, 5, 1, 4, 34.5, 35.1) & on, "dark")
    if lv == 3:
        put(m, b(4, 5, -1.1, 1.1, 30.2, 30.8) & on, "wood_warm2" if fem else SH)
    return m


def finish(m, skin):
    m.g[skin.g != 0] = 0
    m.g[((skin.g != 0) | H.trunk()) & (m.g == 0)] = H.MASK
    return H.crop(m, True)


def cut(shape, lv, across, wide):
    """The shape whole (1), or in broad locks (2, 3), every other one set
    back a little; the dark tone is where they meet (3)."""
    if lv == 1:
        return shape(0.0), None
    n = np.floor((across + 20) / wide)
    s = np.where(n % 2 == 0, shape(0.0), shape(0.5))
    return s, (s & (np.abs((across + 20) % wide - wide / 2) > wide / 2 - 0.3)) if lv == 3 else (s & (n % 2 == 1) & ~shape(1.0) & False)


def corsair(lv):
    m = face(lv, "blue")
    put(m, rb(4, 5.5, -3.8, -0.9, 32, 35, 0.4), "dark")              # the patch
    h = H.model()
    mane = [(25.5, 0, -7.6, 4.2), (28, 0, -7.4, 5.2), (33, 3, -6.4, 5.6), (36.4, 5.4, -5.9, 5.6), (38.6, 6, -5.4, 5.3), (40, 5.6, -4.4, 4.5), (41, 4.6, -2.5, 3.4)]
    s, dark = cut(lambda g: loft(mane, 2.0, g), lv, Y, 2.2)
    face_side = (X > np.where(Z < 33, -1.2, 0.8)) & (Z < 36.6)
    if lv > 1:
        face_side |= (AY > 4.4) & (X > -1.6) & (Z < 35)
    s = (s | rb(-5, 5, -5, 5, 30, 39.5, 1.6)) & ~face_side
    put(h, s, SK)
    if dark is not None:
        put(h, dark & s & (Z < 38), SH)
    jaw = [(24.8, 5.6, 2.5, 1.6), (26.5, 6, 1, 3.2), (29, 5.9, 0.4, 4.9), (31.4, 5.6, 0.2, 5.0)]
    be, dark = cut(lambda g: loft(jaw, 1.2, g), lv, Y + 0.9, 1.8)
    if lv > 1:
        be &= ~b(4, 7, -1.3, 1.3, 30, 30.7)
        be |= bb(0.2, 1.4, 4, 5, 31, 34)
    if lv == 3:
        be |= rb(4.2, 6.4, -1, 1, 22, 27, 0.8)
    put(h, be, SK)
    if dark is not None:
        put(h, dark & be & (Z < 30), SH)
    put(h, bb(4, 5.4, 0.8, 3.9, 35.2, 36.2), SK)                      # brows
    strap = (AY > 4.2) & (Y < 0) & (AY < 5.2) & (X > 0) & (X < 5) & (np.abs(Z - 34.6) < 0.5)
    put(m, strap, "dark")
    if lv == 3:
        put(h, b(3.9, 6.8, -1.3, 1.3, 23.6, 24.6), "gold")
    return m, h


def pilot(lv):
    m = face(lv, "green_glow_dim", True)
    put(m, b(4, 6, -4, 4, 31.3, 32.1) & (m.g != 0), "teal")            # one stripe of paint, cheek to cheek
    h = H.model()
    bob = [(26.8, 2.8, -4.8, 5), (28.6, 3.4, -5.6, 5.8), (30, 3.8, -6, 6.2), (33, 4.4, -6.2, 6), (36.5, 5.8, -5.9, 5.5), (39, 5.6, -5, 4.9), (40.2, 4.6, -3.8, 3.9), (41, 3, -2.4, 2.6)]
    around = np.where(AY - 1 > np.abs(X), X, Y * 1.0)
    s, dark = cut(lambda g: loft(bob, 2.2, g), lv, np.where(Z > 39, Y, around), 2.4)
    s |= rb(-5, 5, -5, 5, 30, 39.5, 1.6)                               # no skin between the locks
    s &= ~((X > np.where(AY > 4.4, 2.6, 0)) & (Z < 36.2 + 0.3 * Y * (lv > 1)))   # the fringe, swept to one side
    if lv > 1:                                                         # tips of different lengths
        s &= Z > 26.8 + 1.0 * (np.floor((around + 20) / 2.4) % 2)
    put(h, s, SK)
    if dark is not None:
        put(h, dark & s & (Z < 39), SH)
    put(h, bb(4, 5.2, 1, 3.8, 35.6, 36.2), SK)
    return m, h


WHO = {"corsair": corsair, "pilot": pilot}
MODELS = {}
for _k in WHO:
    for _n in (1, 2, 3):
        MODELS[f"vx_chr_hero_{_k}{_n}"] = (lambda k=_k, n=_n: H.crop(WHO[k](n)[0]))
        MODELS[f"vx_chr_herohair_{_k}{_n}"] = (lambda k=_k, n=_n: (lambda f: finish(f[1], f[0]))(WHO[k](n)))


def main():
    fast = "--fast" in sys.argv
    names = [a for a in sys.argv[1:] if not a.startswith("--")]
    for n in [k for k in MODELS if not names or any(k.startswith(q) for q in names)]:
        MODELS[n]().export(n, blend=not fast, preview=not fast)


if __name__ == "__main__":
    main()
