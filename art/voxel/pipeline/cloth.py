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
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import enemies as E  # noqa: E402
import figure as F  # noqa: E402
import folk  # noqa: E402
import looks as L  # noqa: E402
import suits as S  # noqa: E402
import voxlib as V  # noqa: E402

KINDS = ("cape", "tails", "scarf")
WALKS = ("idle", "walk0", "walk0h", "walk1", "walk1h")


def piece(grid, kind):
    m = S._model()
    m.g[:] = grid
    ii, jj, kk = np.nonzero(m.g)
    hx = int(max(F.SX // 2 - ii.min(), ii.max() + 1 - F.SX // 2))
    hy = int(max(F.SY // 2 - jj.min(), jj.max() + 1 - F.SY // 2))
    z0, z1 = int(kk.min()), int(kk.max()) + 1
    out = V.Model(hx * 2, hy * 2, z1)
    cx, cy = F.SX // 2, F.SY // 2
    out.g = m.g[cx - hx:cx + hx, cy - hy:cy + hy, :z1].copy()
    out.extra = dict(m.extra)
    top = ii[kk == z1 - 1] + 0.5 - cx
    out.extra["cloth"] = {"kind": kind, "z0": z0, "z1": z1, "y0": int(cy - jj.max() - 1), "y1": int(cy - jj.min()),
                          "x": round(float(top.min()), 1), "x1": round(float(ii.min() + 0.5 - cx), 1)}
    return out


def apart(build):
    """build()'s model taken apart: (the wearer, {kind: the loose piece})."""
    def off(kinds):
        folk._tops.clear()
        g = S.without(set(kinds), build)
        folk._tops.clear()
        return g
    whole, bare = off(()), off(KINDS)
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
            if not pieces:
                break
            if not name.startswith("chr_torso_") or set(pieces) != {"cape"}:
                (folk.crop(m) if name.startswith("folk_") else m).export("vx_bare_" + name, blend=False, preview=False)
                n += 1
        for kind, g in pieces.items():
            piece(g, kind).export("vx_cloth_%s_%s" % (owner, kind), blend=False, preview=False)
            n += 1
        if pieces:
            print(owner, " ".join(pieces))
    print("built", n)


if __name__ == "__main__":
    main()
