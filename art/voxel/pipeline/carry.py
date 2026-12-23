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
    vx_strap_<torso>        the gun's strap round it (vx_strap2_: the second's)
    carry.json              for each wearer, in voxels:
        sling, sling2  how far back a long gun slung across the back lies,
                       and a second one
        pack   how far a pack is moved out
        hip    how far a holster is moved out sideways, to lie against the
               thigh (the arm hangs over it: carry.gd draws it under the arm)
    and for each pack ("pack_<key>") the same two.
Coat tails and capes hang below a pack, and a cape under it lies flat
(cloth.gd held()), so there they count as one layer of cloth.
--check prints what still overlaps, for every torso with every load.
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import characters as B  # noqa: E402
import cloth as C  # noqa: E402
import enemies as E  # noqa: E402
import figure as F  # noqa: E402
import guns as G  # noqa: E402
import looks as L  # noqa: E402
import suits as S  # noqa: E402
import voxlib as V  # noqa: E402

N, H = 32, 60                    # a common box: x and y -N..N, z 0..H
SLANT = math.radians(45.0)        # how a gun's strap crosses the chest
FEW = 3                          # this many voxels touching is contact, not a clash
SNUG = 25                        # a holster presses into the thigh this much: any less and slim pistols hang in the air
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


def onto(there, cloth=0, few=FEW):
    """How far back a slung gun lies to rest on what is there: the first,
    then the second over or beside it. cloth: a cape pressed flat between."""
    out = {}
    for n in GUNS:
        out[n] = 1 + cloth + max((d for g in GUNS[n].values() for d in range(-4, 20) if (there & move(g, 0, -d)).sum() > few), default=-5)
    out["sling2"] = max(out["sling2"], out["sling"])
    return out


def strap(s, sgn):
    """A gun's strap: over one shoulder (sgn 1: the left), across the chest to
    the other hip and round behind, one voxel proud of the trunk s, which
    comes along as the invisible stand-in that hides the far side."""
    proud = s.copy()
    for ax in range(3):
        for d in (1, -1):
            proud |= np.roll(s, d, ax)
    proud &= ~s
    along = np.abs((PZ - 21.0) * math.cos(SLANT) - sgn * PY * math.sin(SLANT))
    band = proud & (along < 1.6) & (PZ > 13) & (np.abs(PY) < 9)
    m = F.model()
    cut = (slice(N - F.SX // 2, N + F.SX // 2), slice(N - F.SY // 2, N + F.SY // 2), slice(0, F.SZ))
    m.g[s[cut]] = S.MASK
    m.g[band[cut]] = V.M["wood_warm"]
    m.g[(band & (along > 0.9))[cut]] = V.M["wood_warm2"]
    m.g[(band & (np.abs(PZ - 23.0) < 1) & (PX > 0))[cut]] = V.M["brass"]
    return m


PACKS = {k: solid(S.MODELS["vx_chr_pack_" + k]()) for k in list(S.PACKS) + S.PACK_STYLES}
FAR = 9                       # the furthest a gun hangs off anyone's own back
GUNS = {n: {k: solid(G.back(k, n == "sling2")) for k in BIG} for n in ("sling", "sling2")}
HIPS = {k: solid(G.hip(k)) for k in SMALL}


def bare(build):
    """The torso without its loose cloth, and whether it has a cape."""
    m = S.without(set(C.KINDS), build)
    return m, bool((S.without(set(), build).g != S.without({"cape"}, build).g).any())


def packed(m, room, stays=99):
    """The torso m with what stands out behind it, where a pack goes,
    taken off, up to the height stays. None if a pack fits as it is."""
    s = solid(m)
    # what may be a back unit: behind the plain cuirass, between the shoulders
    unit = s & (PX < -room) & (np.abs(PY) < 9) & (PZ > 7) & (PZ < stays)
    if not any((unit & p).sum() > FEW for p in PACKS.values()):
        return None
    keep = linked(s & ~unit)
    a, b, c = m.g.shape
    k = keep[N - a // 2:N - a // 2 + a, N - b // 2:N - b // 2 + b, :c]
    m.g[~k & (m.g != S.MASK)] = 0
    return m


def wearers():
    """name -> its builder, whole ("": just the flight suit)"""
    out = {"": lambda: B.body("idle")}
    for k in list(S.SETS) + list(S.LOOSE):
        out[k] = lambda k=k: S.torso(k)
    for k in L.CLOTHES:
        out[k] = lambda k=k: L.clothes(k)
    return out


def main():
    check = "--check" in sys.argv
    table, n = {}, 0
    thighs = solid(B.body("aim"))    # hands up in front, so only the legs are beside a holster
    for old in os.listdir(V.OUT):
        if not check and old.startswith("vx_packed_") and not old.endswith(".import"):
            os.remove(os.path.join(V.OUT, old))
    for name, build in wearers().items():
        m, cape = bare(build)
        whole = solid(m)
        cut = packed(m, 6, S.SETS.get(name, {}).get("stays", 99))
        under = whole if cut is None else solid(cut)
        if cut is not None and not check:
            cut.export("vx_packed_chr_torso_" + name, blend=False, preview=False)
            n += 1
        legs = solid(S.legs(name, "idle")) if name in S.SETS else np.zeros_like(whole)
        worn = whole if name else thighs     # the flight suit's own arms are part of it
        row = {"pack": max([clear(under, p, 0, -1) for p in PACKS.values()] + [int(cape)]),
               "hip": min(clear(worn | legs | thighs, h, 1, -1, few=SNUG) for h in HIPS.values())}
        row.update(onto(whole & (PX < -2), int(cape)))
        # tails standing off the back (Foxfire): the gun pushes in among them instead of hanging behind
        row.update({s: min(row[s], FAR) for s in ("sling", "sling2")})
        if not check:
            for sgn, side in ((-1, ""), (1, "2")):
                strap(whole, sgn).export("vx_strap%s_%s" % (side, name or "suit"), blend=False, preview=False)
        table[name] = row
        if check:
            print("%-10s" % name, row, "cut" if cut is not None else "")
    for name, d in E.LOOKS.items():
        if d["hold"]:
            m, cape = bare(lambda: E.enemy(name, "idle"))
            behind = solid(m) & (PX < -2)
            table["foe_" + name] = {"hip": 0, **onto(behind, int(cape))}
            if check:
                print("foe_%-12s" % name, table["foe_" + name])
    for p, s in PACKS.items():
        table["pack_" + p] = onto(s, few=25)     # pressed into its pouches a little
        if check:
            print(p, table["pack_" + p])
    if check:
        return
    with open(os.path.join(V.OUT, "carry.json"), "w") as f:
        json.dump(table, f, indent=1, sort_keys=True)
    print("built", n)


if __name__ == "__main__":
    main()
