"""Cloth that moves: the capes, coat tails and scarf ends people wear on
foot, each as a piece of its own, and their wearers without them.

Run from the repo root (after a cape, a coat or anything that wears one
changes in suits.py, looks.py, enemies.py or folk.py):
    python3 art/voxel/pipeline/cloth.py [owner ...]

The shapes are drawn where they always were, by cape(), tails() and scarf()
in suits.py; this only takes them apart. For each owner (an armour set, a
garment, an enemy look, a job in the crowd) it writes
    vx_cloth_<owner>_<kind>     the loose piece, kind: cape, tails, scarf
    vx_bare_<model>             the model it hangs from, with the piece left
                                out (not where the plain model already lacks it)
The whole models stay as they are for shop stands, thumbnails and the fallen.
godot/src/onfoot/cloth.gd hangs the pieces on the bare models and swings them.

A piece's manifest carries "cloth": kind, z0 and z1 (its hem and where it is
sewn on), y0 and y1 (its sides, y down the screen when facing right), x (how
far behind the middle it is sewn on) and x1 (the most it reaches out at rest).

Feathers, plumes, a cord's ends and the flag on a pack are pieces too (kind
plume, PLUMES below): springy, held at one end, with the rest of what they are
on along as the invisible stand-in.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import enemies as E  # noqa: E402
import figure as F  # noqa: E402
import folk  # noqa: E402
import faces as P  # noqa: E402
import looks as L  # noqa: E402
import suits as S  # noqa: E402
import voxlib as V  # noqa: E402

KINDS = ("cape", "tails", "scarf")
# owner -> where its plume is held (x, y, z in the wearer's voxels). A flag is
# held all along its pole (upright: True).
PLUMES = {
    "helm_aegis": (1, 6, 41), "helm_kestrel": (1, 0, 39), "helm_courier": (-8, 0, 39),
    "helm_oni": (-7, 0, 34), "helm_cavalier": (3, 6.6, 40), "pack_mule": (-7.5, 7, 46),
    "foe_bandit_boss": (-3, 5, 40), "foe_bandit_sniper": (-3, 4.5, 38),
}
FLAGS = ("pack_mule",)
WALKS = ("idle", "walk0", "walk0h", "walk1", "walk1h")


def piece(grid, kind, book=None):
    m = S._model()
    m.g[:] = grid
    ii, jj, kk = np.nonzero(m.g)
    hx = int(max(F.SX // 2 - ii.min(), ii.max() + 1 - F.SX // 2))
    hy = int(max(F.SY // 2 - jj.min(), jj.max() + 1 - F.SY // 2))
    z0, z1 = int(kk.min()), int(kk.max()) + 1
    out = V.Model(hx * 2, hy * 2, z1)
    out.book = book
    cx, cy = F.SX // 2, F.SY // 2
    out.g = m.g[cx - hx:cx + hx, cy - hy:cy + hy, :z1].copy()
    out.extra = dict(m.extra)
    top = ii[kk == z1 - 1] + 0.5 - cx
    out.extra["cloth"] = {"kind": kind, "z0": z0, "z1": z1, "y0": int(cy - jj.max() - 1), "y1": int(cy - jj.min()),
                          "x": round(float(top.min()), 1), "x1": round(float(ii.min() + 0.5 - cx), 1)}
    return out


def plume(owner, whole, bare):
    """The loose piece of whole, in the grid of what it is on."""
    fig = whole.sx == F.SX and whole.sz == F.SZ
    bx = [(m, int(m.extra.get("base", 0))) for m in (whole, bare)]
    hx, hy = (max(m.sx for m, _ in bx) // 2, max(m.sy for m, _ in bx) // 2)
    top = max(m.sz + b for m, b in bx)
    g = np.zeros((2, hx * 2, hy * 2, top), np.uint8)
    for a, (m, b) in zip(g, bx):
        a[hx - m.sx // 2:hx + m.sx // 2, hy - m.sy // 2:hy + m.sy // 2, b:b + m.sz] = m.g
    loose = (g[0] != 0) & (g[0] != S.MASK) & ((g[1] == 0) | (g[1] == S.MASK))
    if not loose.any():
        return None
    ii, jj, kk = np.nonzero(loose)
    z0, z1 = max(0, int(kk.min()) - 5), top if not fig else int(kk.max()) + 1
    out = V.Model(hx * 2, hy * 2, z1 - z0 + 4)              # room to spring up into
    out.g[:, :, :z1 - z0] = np.where(loose, g[0], np.where(g[1] != 0, S.MASK, 0)).astype(np.uint8)[:, :, z0:z1]
    x, y, z = PLUMES[owner]
    r = np.sqrt((ii + 0.5 - hx - x) ** 2 + (jj + 0.5 - hy - y) ** 2 + (0 if owner in FLAGS else (kk + 0.5 - z) ** 2))
    out.extra = {k: v for k, v in whole.extra.items() if k != "base"}
    out.extra["base"] = z0
    out.extra["cloth"] = {"kind": "plume", "root": [x, -y, z - z0], "len": round(float(r.max()), 1), "flag": owner in FLAGS}
    return out


def apart(build):
    """build()'s model taken apart: (the wearer, {kind: the loose piece})."""
    def off(kinds):
        folk._tops.clear()
        g = S.without(set(kinds), build)
        folk._tops.clear()
        return g
    whole, bare = off(()), off(KINDS + ("plume",))
    out = {}
    for k in KINDS:
        rest = off((k,)).g
        g = np.where((whole.g != rest) & (whole.g != S.MASK), whole.g, 0)
        if k == "tails":                    # the front flaps and the waist stay put
            loose = (F.X < 1) & (F.Z < 14)
            bare.g[(g != 0) & ~loose] = g[(g != 0) & ~loose]
            g[~loose] = 0
        if g.any():
            out[k] = g
    return bare, out


def jobs():
    """owner -> {model name: its builder}"""
    out = {}
    for k in list(S.SETS) + list(S.LOOSE):
        out[k] = {"chr_torso_" + k: (lambda k=k: S.torso(k))}
    for k in L.CLOTHES:
        if k not in ("poncho", "flannel"):              # no loose scarf end: under the blanket, or cut off
            out[k] = {"chr_torso_" + k: (lambda k=k: L.clothes(k))}
    for name, d in E.LOOKS.items():
        base = "foe_" + name if "_" in name else "chr_" + name
        out["foe_" + name] = {"%s_%s" % (base, p): (lambda n=name, p=p: E.enemy(n, p)) for p in (E.armed(d["hold"]) if d["hold"] else E.UNARMED)}
    for j in folk.GARB:
        if j not in ("poncho", "flannel", "kaftan"):
            out["folk_" + j] = {"folk_%s_%s" % (j, p): (lambda j=j, p=p: folk.dress(j, p)) for p in WALKS}
    return out


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    n = 0
    for owner, models in jobs().items():
        if want and owner not in want:
            continue
        pieces = {}
        for name, build in models.items():
            m, pieces = apart(build)
            if not pieces and owner not in PLUMES:
                break
            if not name.startswith("chr_torso_") or set(pieces) != {"cape"}:
                (folk.crop(m) if name.startswith("folk_") else m).export("vx_bare_" + name, blend=False, preview=False)
                n += 1
        for kind, g in pieces.items():
            piece(g, kind, m.book).export("vx_cloth_%s_%s" % (owner, kind), blend=False, preview=False)
            n += 1
        if pieces:
            print(owner, " ".join(pieces))
    for owner in PLUMES:
        if want and owner not in want:
            continue
        kind, _, key = owner.partition("_")
        if kind == "foe":                       # jobs() already left it off the bare ones
            build = lambda k=key: E.enemy(k, "idle")
        else:
            name = "chr_%s_%s" % ("helmet" if kind == "helm" else kind, key)
            build = P.MODELS["vx_" + name] if "vx_" + name in P.MODELS else (lambda k=key: S.helmet(k)) if kind == "helm" else (lambda k=key: S.pack(k))
        bare = S.without({"plume"}, build)
        p = plume(owner, S.without(set(), build), bare)
        assert p is not None, owner
        p.export("vx_cloth_%s_plume" % owner, blend=False, preview=False)
        if kind != "foe":
            bare.export("vx_bare_" + name, blend=False, preview=False)
        n += 1
    print("built", n)


if __name__ == "__main__":
    main()
