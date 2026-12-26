"""Galaxy at Large: CHILDREN in the streets of a city. Run from the repo root:

    python3 art/voxel/pipeline/kids.py [name prefixes...]

Made the way folk.py makes grown-ups, so godot/src/onfoot/folk.gd draws them
with no code of their own (child()):
  vx_folk_<kid>_<legs>       boots to collar: idle, the walk, sit (on the
                             ground, legs out), hop and kick
  vx_folk_<kid>_a_<arms>     the sleeves in one arm pose
  vx_folk_head_kid<n>        faces of their own on the shared round skull

They have the grown-ups' voxel size and shorter bones: never draw a grown-up
smaller. Colours as in folk.py: "orange" is the cloth, or a head's skin.
"""
import functools
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import figure as F  # noqa: E402
import folk  # noqa: E402
import suits as S  # noqa: E402
from figure import FAR, Limb, X, Y, Z, _snap, put  # noqa: E402

AY = np.abs(Y)
DOWN = 9                          # how much lower than a grown-up's their head sits (body voxels)
SIT = 6                           # on the ground: folk.gd lowers arms and head by its DROP, which is this
LEGS = ("idle", "walk0", "walk0h", "walk1", "walk1h", "sit", "hop", "kick")
# hold0 and hold1: the right or the left hand out to whoever takes it
ARMS = ("idle", "walk0", "walk0h", "walk1", "walk1h", "sit", "cheer", "hup", "wave0", "wave1", "clap0", "clap1", "point", "hold0", "hold1")
KIDS = ("kidhood", "kiddung", "kidcoat")
HEADS = 8


class Kid(F.Figure):
    def __init__(self, pose, legs):
        self.pose, self.drop = pose, SIT if pose == "sit" else 0
        self.sit = pose == "sit"
        self.legs = self._bones(legs)
        self.arms = [Limb(sd, self._reach(pose, sd)) for sd in (1, -1)]

    def _bones(self, pose):
        out = []
        for sd in (1, -1):
            y = 2.5 * sd
            if pose == "sit":
                j = [(9, -1, y, 3, 2, 2), (5, 5, y, 3, 2, 2), (4, 6, y, 3, 1.5, 2), (0, 9, y, 2, 1.5, 2)]
            elif pose == "hop" and sd > 0:
                j = [(9, 0, y, 10, 2.5, 2), (5, 3.5, y, 7, 2, 2), (4, 3, y, 6, 2, 2), (0, -1.5, y, 4, 2, 2)]
            elif pose == "kick" and sd < 0:
                j = [(9, 0, y, 9, 2.5, 2), (5, 3, y, 6, 2, 2), (4, 4, y, 5, 2, 2), (0, 7, y, 2.5, 2, 2)]
            else:
                f = {"walk0": 1.0, "walk0h": 0.5, "walk1": -1.0, "walk1h": -0.5, "kick": -0.6}.get(pose, 0.0) * sd
                j = [(9, 0, y, 9, 2.5, 2), (5.5, 1.2 * f + 0.3 * abs(f), y, 5.5, 2, 2), (3, 2.4 * f, y, 3, 2, 2), (0, 3.0 * f, y, 1.0 if f < -0.4 else 0.0, 2, 2)]
            l = Limb(sd, j)
            l.foot = (_snap(j[-1][1], 2), y, float(np.floor(j[-1][3])) if pose != "sit" else 0)
            out.append(l)
        return out

    def _reach(self, pose, sd):
        def arm(elbow, hand):
            return [(17, 0, 6 * sd, 17, 1.5, 1), (12, elbow[0], elbow[1] * sd, elbow[2], 1.5, 1), (6, hand[0], hand[1] * sd, hand[2], 1.5, 1)]
        rest = arm((-0.3, 6, 12), (0.6, 6, 6.5))
        right = sd < 0
        if pose == "sit":
            return arm((1, 6.5, 12), (4, 5, 8))
        if pose == "cheer":
            return arm((0, 8.5, 19), (1, 9.5, 27))
        if pose == "hup":
            return arm((2, 9, 16), (3, 8.5, 22))
        if pose in ("wave0", "wave1"):
            return arm((1, 8, 19), (1.5, 7 if pose == "wave0" else 11, 25)) if right else rest
        if pose in ("clap0", "clap1"):
            return arm((1.5, 7, 12.5), (6, 0.8 if pose == "clap0" else 4, 14.5))
        if pose == "point":
            return arm((4, 6.5, 16.5), (10, 6.5, 16)) if right else rest
        if pose in ("hold0", "hold1"):
            return arm((0.5, 9, 13), (0.5, 11.5, 9)) if right == (pose == "hold0") else rest
        a = {"walk0": -2.6, "walk0h": -1.3, "walk1": 2.6, "walk1h": 1.3}.get(pose, 0.0) * sd
        return [(17, 0, 6 * sd, 17, 1.5, 1), (12, a * 0.45 - 0.3, 6 * sd, 12, 1.5, 1), (6, a * 1.3 + 0.6, 6 * sd, 6.5 + abs(a) * 0.2, 1.5, 1)]

    def torso(self, z0, z1, g=0, x0=-FAR, x1=FAR, y0=-FAR, y1=FAR, gy=None, corner=True):
        z, gy = Z + self.drop, g if gy is None else gy
        a, b = np.abs(X) - 3, AY - np.select([z < 12, z < 17], [4, 5], 4)
        s = (z > z0) & (z < z1) & (a < g) & (b < gy)
        if corner:
            s &= ~((a > g - 1) & (b > gy - 1))
        return s & (X > x0) & (X < x1) & (Y > y0) & (Y < y1)

    def neck(self):
        z = Z + self.drop
        return (np.abs(X) < 2) & (AY < 2) & (z > 17) & (z < 20)

    def shoe(self, l):
        x, y, z = l.foot
        s = (X > x - 2) & (X < x + 4) & (np.abs(Y - y) < 2) & (Z > z) & (Z < z + 2.9)
        if self.sit:                                                # soles towards you
            s = (X > x - 2) & (X < x + 1) & (np.abs(Y - y) < 2) & (Z < 5)
        else:
            s &= ~((X > x + 2) & (Z > z + 1.9)) & ~((X > x + 3) & (np.abs(Y - y) > 1))
        return s


@functools.lru_cache(maxsize=None)
def kid(pose, legs="idle"):
    return Kid(pose, legs)


# trousers and their shade, shoe and its sole, glove or hand, cuff
WEAR = {
    "kidhood": dict(legs=("gunmetal", "gunmetal2"), shoe=("ivory", "war_red"), hand="wood_warm", cuff="orange2"),
    "kiddung": dict(legs=("orange", "orange2"), shoe=("opt_yellow", "wood_warm2"), hand="wood_warm", cuff="teal"),
    "kidcoat": dict(legs=("corv_navy", "corv_navy2"), shoe=("teal", "gunmetal2"), hand="ivory", cuff="ivory"),
}


def dress(job, legs):
    d, f, m = WEAR[job], kid("sit" if legs == "sit" else "idle", legs), F.model()
    dz = f.drop
    T = f.torso
    for l in f.legs:
        put(m, l.band(0.5, 9.6) & f.gap() if legs != "sit" else l.band(0.5, 9.6), d["legs"][0])
        put(m, l.band(4.2, 5.4, u0=0) & (m.g != 0), d["legs"][1])
        put(m, l.band(1.8, 3.2, g=1) & (AY > 0.0), d["cuff"] if job != "kiddung" else d["legs"][1])
        put(m, f.shoe(l), d["shoe"][0])
        if legs != "sit":
            put(m, f.shoe(l) & (Z < l.foot[2] + 1), d["shoe"][1])
    put(m, f.neck(), "ter_path")
    box = lambda a, b, c, e, g_, h, mat: m.box(a, b, c - dz, e, g_, h - dz, mat)  # noqa: E731
    if job == "kidhood":                                            # a hooded top, a small pack on both shoulders
        put(m, T(8, 18, g=1), "orange")
        put(m, T(8, 9.5, g=1), "orange2")
        put(m, T(10, 12, g=1, x0=3, y0=-3, y1=3), "orange2")
        put(m, T(13, 14, g=1), "ivory")
        put(m, T(16.5, 20, g=1) & (X < 1.5) & (np.hypot(X, Y) > 2.4), "orange2")
        put(m, T(10, 18, g=1.99, x0=2) & (np.abs(AY - 3) < 0.6), "teal2")
        S.rbox(m, -8, -4, 9 - dz, -4, 4, 17 - dz, "teal")
        box(-8.9, -2, 10, -8, 2, 13, "teal2")
        box(-9, -1, 14, -8, 1, 15, "lamp_amber")
    elif job == "kiddung":                                          # dungarees over a striped shirt
        put(m, T(12, 18, g=1), "ivory")
        for z in (13, 15, 17):
            put(m, T(z, z + 1, g=1), "teal")
        put(m, T(7.5, 12, g=1), "orange")
        put(m, T(11, 15, g=2, x0=3.2, y0=-3, y1=3), "orange")
        put(m, T(11.9, 14, g=2, x0=3.2, y0=-1.6, y1=1.6), "orange2")
        put(m, T(12, 19, g=1.99) & (np.abs(AY - 2.6) < 0.7) & (np.abs(X) > 1.5 - (Z + dz > 17) * 9), "orange2")
        box(4, 2, 14, 6, 3, 15, "brass")
        box(4, -3, 14, 6, -2, 15, "brass")
        put(m, T(17, 18.5, g=1), "teal")
    else:                                                           # a padded coat, a scarf with its end behind
        put(m, T(6.5, 18, g=2), "orange")
        for z in (8, 11, 14):
            put(m, T(z, z + 1, g=2, corner=False), "orange2", only_solid=True)
        put(m, T(6.5, 18, g=2, x0=4) & (AY < 0.6), "ivory")
        put(m, T(6.5, 7.5, g=2), "ivory")
        put(m, T(17, 20, g=2) & (np.hypot(X, Y) > 2.2), "ivory")
        put(m, T(17.9, 19, g=2) & (np.hypot(X, Y) > 2.2), "war_red2")
        box(-6, 1, 10, -5, 4, 18, "ivory")
        box(-6, 1, 10, -5, 4, 12, "war_red2")
    return m


def sleeves(job, pose):
    d, f, m = WEAR[job], kid(pose), F.model()
    if pose == "sit":                                               # made standing: folk.gd lowers them
        f = kid("sit_", "idle")
        f.arms = [Limb(sd, f._reach("sit", sd)) for sd in (1, -1)]
    main = "ivory" if job == "kiddung" else "orange"
    for l in f.arms:
        put(m, l.band(5.5, 17.6, g=0), main)
        if job == "kidcoat":
            put(m, l.band(8.5, 17.8, g=1, w0=-1), main)
            put(m, l.band(12.5, 13.5, g=1, w0=-1), "orange2")
        elif job == "kiddung":
            for q in (10, 12, 14, 16):
                put(m, l.band(q, q + 1), "teal")
        else:
            put(m, l.band(12.8, 13.8), "ivory")
        put(m, l.band(7.6, 9, g=1, corner=True), d["cuff"])
        put(m, l.band(5.5, 7.7, corner=False), d["hand"])
    return m


def face(i):
    she = i % 2 == 1
    d = dict(skin="slim", lid="lashes" if she else "", eyes=("dark", "brown", "blue", "green")[i // 2 % 4], nose="button", mouth="smile", ear="round", brow="straight",
             hair=("crop", "pigtails", "curls", "bob", "shag", "braids", "afro", "pixie")[i], colour=("brown", "black", "black", "ginger", "blond", "dark", "dark", "chestnut")[i])
    if i in (4, 7):
        d["mark"] = "freckles"
    m = folk.made(d)
    m.extra["base"] = int(m.extra["base"]) - DOWN * 2
    return m


MODELS = {}
for _j in KIDS:
    for _p in LEGS:
        MODELS["vx_folk_%s_%s" % (_j, _p)] = (lambda j=_j, p=_p: folk.crop(dress(j, p)))
    for _p in ARMS:
        MODELS["vx_folk_%s_a_%s" % (_j, _p)] = (lambda j=_j, p=_p: folk.crop(sleeves(j, p)))
for _i in range(HEADS):
    MODELS["vx_folk_head_kid%d" % _i] = (lambda i=_i: face(i))


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    todo = [n for n in MODELS if not want or any(n.startswith(w) for w in want)]
    for n in todo:
        MODELS[n]().export(n, blend=False, preview=False)
    print("built", len(todo))


if __name__ == "__main__":
    main()
