"""How things sit on people's backs: guns, packs and pistols against every
armour, garment and enemy, so nothing runs through anything.

Run from the repo root after a torso, a pack or a gun changes shape
(suits.py, looks.py, enemies.py, guns.py), after cloth.py:
    python3 art/voxel/pipeline/carry.py [--check]

It writes
    vx_packed_<torso>       the torso without what stands out of its back
                            (turbines, cranes, spines), for wearing a pack:
                            the pack goes where that was. Only where a pack
                            would run into it.
    carry.json              for each wearer, in voxels:
        left, right   how far a long gun behind that shoulder is moved out
                      sideways, past a wide back and the cape
        behind        and how far back, past a shield on the arm
        pack   how far a pack is moved out
        hip    how far a holster is moved out sideways
    and for each pack ("pack_<key>") the same left and right.
Coat tails and capes hang below a pack, and a cape under it lies flat
(cloth.gd held()), so there they count as one layer of cloth.
--check prints what still overlaps, for every torso with every load.
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import cloth as C  # noqa: E402
import enemies as E  # noqa: E402
import figure as F  # noqa: E402
import guns as G  # noqa: E402
import looks as L  # noqa: E402
import suits as S  # noqa: E402
import voxlib as V  # noqa: E402

N, H = 32, 60                    # a common box: x and y -N..N, z 0..H
FEW = 3                          # this many voxels touching is contact, not a clash
BIG = [k for k in G.GUNS if "vx_chr_gunback_" + k in G.MODELS]
SMALL = [k for k in G.GUNS if "vx_chr_gunhip_" + k in G.MODELS]
_ax = np.arange(2 * N) + 0.5 - N
PX, PY, PZ = np.meshgrid(_ax, _ax, np.arange(H) + 0.5, indexing="ij")


def solid(m):
    """A model's voxels in the common box, without the invisible stand-ins."""
    g = m.g if hasattr(m, "g") else m
    s = (g != 0) & (g != S.MASK)
    out = np.zeros((2 * N, 2 * N, H), bool)
    a, b, c = s.shape
    c = min(c, H)
    out[N - a // 2:N - a // 2 + a, N - b // 2:N - b // 2 + b, :c] = s[:, :, :c]
    return out


def move(o, axis, d):
    return np.roll(o, d, axis)


def clear(there, item, axis, sign, most=20, few=FEW, start=0):
    """How far item moves along axis until it no longer runs into there."""
    for d in range(start, most):
        if (there & move(item, axis, sign * d)).sum() <= few:
            return d
    return most


def linked(s):
    """The part of s that hangs together with its middle."""
    seen = np.zeros_like(s)
    seen[N - 4:N + 4, N - 4:N + 4, 14:27] = True
    seen &= s
    while True:
        more = seen.copy()
        for ax in range(3):
            more |= np.roll(seen, 1, ax) | np.roll(seen, -1, ax)
        more &= s
        if (more == seen).all():
            return seen
        seen = more


def beside(there):
    """How far the guns behind each shoulder move out past there."""
    return {side: max(clear(there, g, 1, 1 if side == "left" else -1, start=-1) for g in GUNS[side].values()) for side in GUNS}


PACKS = {k: solid(S.pack(k)) for k in S.PACKS}
GUNS = {side: {k: solid(G.back(k, side == "right", clips=False)) for k in BIG} for side in ("left", "right")}
HIPS = {k: solid(G.hip(k)) for k in SMALL}


def bare(build):
    """The torso without its loose cloth, and whether it has a cape."""
    m = S.without(set(C.KINDS), build)
    return m, bool((S.without(set(), build).g != S.without({"cape"}, build).g).any())


def packed(m, room):
    """The torso m with what stands out behind it, where a pack goes,
    taken off. None if a pack fits as it is."""
    s = solid(m)
    # what may be a back unit: behind the plain cuirass, between the shoulders
    unit = s & (PX < -room) & (np.abs(PY) < 9) & (PZ > 7)
    if not any((unit & p).sum() > FEW for p in PACKS.values()):
        return None
    keep = linked(s & ~unit)
    a, b, c = m.g.shape
    k = keep[N - a // 2:N - a // 2 + a, N - b // 2:N - b // 2 + b, :c]
    m.g[~k & (m.g != S.MASK)] = 0
    return m


def wearers():
    """name -> its builder, whole"""
    out = {}
    for k in list(S.SETS) + list(S.LOOSE):
        out[k] = lambda k=k: S.torso(k)
    for k in L.CLOTHES:
        out[k] = lambda k=k: L.clothes(k)
    return out


def main():
    check = "--check" in sys.argv
    table, n = {}, 0
    for old in os.listdir(V.OUT):
        if not check and old.startswith("vx_packed_") and not old.endswith(".import"):
            os.remove(os.path.join(V.OUT, old))
    for name, build in wearers().items():
        m, cape = bare(build)
        whole = solid(m)
        cut = packed(m, 6)
        under = whole if cut is None else solid(cut)
        if cut is not None and not check:
            cut.export("vx_packed_chr_torso_" + name, blend=False, preview=False)
            n += 1
        legs = solid(S.legs(name, "idle")) if name in S.SETS else np.zeros_like(whole)
        row = {"pack": max([clear(under, p, 0, -1) for p in PACKS.values()] + [int(cape)]),
               "hip": max(clear(whole | legs, h, 1, -1) for h in HIPS.values())}
        row.update(beside(solid(build()) & (PX < -3)))
        if name in S.SETS:
            arms = [solid(S.arms(name, p)) for p in ("idle", "walk0", "walk1", "rifle")]
            row["behind"] = max(clear(a, move(g, 1, row[side] * (1 if side == "left" else -1)), 0, -1)
                                for side in GUNS for g in GUNS[side].values() for a in arms)
        table[name] = row
        if check:
            print("%-10s" % name, row, "cut" if cut is not None else "")
    for name, d in E.LOOKS.items():
        if d["hold"]:
            behind = solid(E.enemy(name, "idle")) & (PX < -3)
            table["foe_" + name] = {"hip": 2, **beside(behind)}
            if check:
                print("foe_%-12s" % name, table["foe_" + name])
    for p, s in PACKS.items():
        table["pack_" + p] = beside(s)
        if check:
            print(p, table["pack_" + p])
    if check:
        return
    with open(os.path.join(V.OUT, "carry.json"), "w") as f:
        json.dump(table, f, indent=1, sort_keys=True)
    print("built", n)


if __name__ == "__main__":
    main()
