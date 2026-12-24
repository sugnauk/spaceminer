"""Folding wings: cuts the outer wings off finished hulls along a line of their
own plating, so that the game can fold them when a ship is parked, spread them
as it launches and sweep them back on boost.

Each wing becomes a model `vx_wk_<hull>_fold_l/_r`, `<hull>_bare` is the hull
without them, and they lead the manifest's "works" list (ship_parts.py says
what those are) as

  move "wing"     at: the hinge, at the wing's leading corner, so that a wing
                  that turns back slides in under the hull and opens no gap
  fold            radians it turns up about the hinge when parked
  stow            radians it turns back along the hull when parked instead
  sweep           radians it turns back on boost
  droop           radians its tip bends down on boost

Parts that stand on a wing (missiles, rails) are tied to it with "of", or "on"
for a rack. Mounts for bought guns and radiators move in to the hinge, off the
part that folds.

Run after everything that draws, fits or cuts a hull (hull_fittings.py --mounts,
ship_parts.py), then rcs.py --mounts. It can be run again on its own output.
Run: python3 art/voxel/pipeline/wings.py [names without vx_ship_...]
"""
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import ship_parts as P  # noqa: E402
import voxlib as V  # noqa: E402

UP = 1.72                # just past upright: the tip leans in over the hull


def wing(y, x=(-300, 300), fold=UP, stow=0.0, sweep=0.0, droop=0.0, **cut):
    """The wing beyond y (px from the middle line), between the x given."""
    return dict(y=y, cut=dict(x=list(x), **cut), how=dict(fold=fold, stow=stow, sweep=sweep, droop=droop))


WINGS = {
    # ---- Helix: gliders and racers, long and light
    "swift": wing(20, (-60, 10), droop=0.5),
    "tern": wing(17, (-45, 60), sweep=0.12),
    "heron": wing(13, (-30, 4), fold=1.62),
    # ---- WarTech: a carrier deck's hard fold, or swing wings
    "talon": wing(17, (-42, 22), sweep=0.34),
    "kestrel": wing(29, (-60, 30), sweep=0.3),
    "stiletto": wing(13.5, (-50, 12), sweep=0.22),
    "tusker": wing(31, (-20, 22)),
    "warhammer": wing(46, (-70, -14)),
    "gemini": wing(30, (-45, 0), sweep=0.3),
    # ---- Umbra: stealth shapes that close up on themselves
    "vesper": wing(19, (-60, 10), sweep=0.2),
    "nightjar": wing(38, (-60, 20), sweep=0.2),
    "ghostrunner": wing(12, (-24, 24), sweep=0.3),
    "eclipse": wing(24, (-80, 20), sweep=0.16),
    "starling": wing(18, (-56, 10), sweep=0.18),
    "flint": wing(22, (-60, 20), sweep=0.18),
    "blackcap": wing(46, (-80, 0), sweep=0.25),
    "hawkmoth": wing(37, (-80, 0), droop=0.55),
    "duskwing": wing(25, (-60, 16), fold=0.0, stow=0.8, sweep=0.42),
    "strix": wing(33, (-58, 20), sweep=0.2),
    "nocturne": wing(45, (-40, 30), sweep=0.25),
    "cormorant": wing(44, (-110, 0), droop=0.95),
    # ---- the Oruun: a courier puts its hands together
    "cantor": wing(21, (-62, -14), sweep=0.12),
    # ---- the Thessil: leaves that close for the night
    "samara": wing(19.5, (-30, 60), droop=0.3),
}
# wings that turn already: how far more they go when parked
STOW = {"petrel": (0.72, [-60, 60]), "broadsword": (0.42, [-45, 5])}     # how much further back than on boost, where along the hull they are


def lay(g, box, lo):
    """A wing's voxels back where they were cut from."""
    n = box.shape
    part = g[lo[0]:lo[0] + n[0], lo[1]:lo[1] + n[1], lo[2]:lo[2] + n[2]]
    part[box != 0] = box[box != 0]


def plate(box, side, at):
    """Close the cut: dark metal on the open end, under its outer plating."""
    solid = box != 0
    j = at if side > 0 else at - 1
    if not 0 <= j < box.shape[1]:
        return
    face = solid[:, j].copy()
    top = np.where(face.any(1), face.shape[1] - 1 - face[:, ::-1].argmax(1), -1)
    face[np.arange(face.shape[0]), np.maximum(top, 0)] = False
    box[:, j][face] = V.M["gunmetal2"]


def cut(key, w):
    hull = "vx_ship_" + key
    full = P.Solid(hull)
    man = full.man
    has = man.get("bare") and os.path.exists(os.path.join(V.OUT, hull + "_bare.json"))
    body = P.Solid(hull + "_bare") if has else P.Solid(hull)
    g = body.g
    works = []
    for p in man.get("works", []):
        if p.get("move") == "wing":            # cut before: put it back first
            lay(g, P.Solid(p["model"]).g, p["from"])
        else:
            for k in ("of", "on"):
                if k in p and "fold" in str(p[k]):
                    del p[k]
            works.append(p)
    f, nx, ny = body.f, g.shape[0], g.shape[1]
    y = round(w["y"] / f) * f                  # on a line between voxels
    out = []
    for tag, s in (("l", -1), ("r", 1)):
        m = body.region(dict(w["cut"], y=[s * y, s * 400])) & (g != 0)
        assert m.any(), (key, "no wing there")
        root = np.nonzero(m[:, int(round(ny / 2 + s * y / f)) - (0 if s > 0 else 1)])
        front = (root[0].max() + 0.5 - nx / 2) * f
        row = m[:, int(round(ny / 2 + s * y / f)) - (0 if s > 0 else 1)]
        high = float(np.median((row.shape[1] - row[:, ::-1].argmax(1))[row.any(1)])) * f      # its skin, not a fin on it
        ii, jj, kk = np.nonzero(m)
        lo = [int(ii.min()), int(jj.min()), int(kk.min())]
        hi = [int(ii.max()) + 1, int(jj.max()) + 1, int(kk.max()) + 1]
        for a in (0, 1):                       # its middle on a line of the hull's grid
            if (hi[a] - lo[a]) % 2:
                hi[a] += 1
                if hi[a] > g.shape[a]:
                    lo[a], hi[a] = lo[a] - 1, hi[a] - 1
        if full.book:                          # an empty edge: the first pixel says whose colours it has
            lo, hi = [lo[0] - 1, lo[1] - 1, lo[2]], [hi[0] + 1, hi[1] + 1, hi[2]]
            assert min(lo) >= 0 and all(hi[a] <= g.shape[a] for a in (0, 1)), (key, "no room round the wing")
        box = np.where(m, g, 0)[lo[0]:hi[0], lo[1]:hi[1], lo[2]:hi[2]]
        edge = int(round(ny / 2 + s * y / f))
        plate(box, s, edge - lo[1])
        g[m] = 0
        plate(g, -s, edge)
        name = "vx_wk_%s_fold_%s" % (key, tag)
        P.save(box, name, {"voxel": P.PX, "pad": 0, "volume_atlas": True, "anchors": {}, "parts": {}, "fine": f / P.PX}, full.book)
        at = [round(front - 1.5, 2), round(s * y, 2), round(high - 1.0, 2)]
        mid = [((lo[0] + hi[0]) / 2 - nx / 2) * f, ((lo[1] + hi[1]) / 2 - ny / 2) * f]
        out.append(dict(model=name, move="wing", drive=["fold", "boost"], s=s, at=at, name="fold_" + tag,
                        pivot=[round(at[0] - mid[0], 3), round(at[1] - mid[1], 3), round(at[2] - lo[2] * f, 3)],
                        hold=[w["cut"]["x"][0], w["cut"]["x"][1], y], **{"from": lo}, **{k: v for k, v in w["how"].items() if v}))
    P.save(g, hull + "_bare", dict({k: v for k, v in man.items() if k not in ("works", "bare", "baked")}, pad=0), full.book)

    def on(x, yy):
        c = w["cut"]["x"]
        return ("fold_l" if yy < 0 else "fold_r") if abs(yy) > y and c[0] <= x <= c[1] else ""
    for p in works:
        if "slots" in p:
            up = [on(q[0], q[1]) for q in p["slots"]]
            if any(up):
                p["on"] = up
        elif on(*p["at"][:2]) and not p.get("of"):
            p["of"] = on(*p["at"][:2])
    tops = np.where((g != 0).any(2), g.shape[2] - (g != 0)[:, :, ::-1].argmax(2), 0)
    for k in ("fit_gun", "fit_rad", "fit_turret"):
        for a in man["anchors"].get(k, []):
            if on(a[0], a[1]):
                a[1] = round((y - 4.0) * (1 if a[1] > 0 else -1), 2)
                i, j = int(a[0] / f + nx / 2), int(a[1] / f + ny / 2)
                a[2] = round(float(np.median(tops[i - 1:i + 2, j - 1:j + 2])) * f, 2)
    man["works"], man["bare"] = out + works, True
    with open(os.path.join(V.OUT, hull + ".json"), "w") as fh:
        json.dump(man, fh, indent=1)
    print("%-12s hinge %.1f px out, span %.0f to %.0f px" % (key, y, ny * f, (g != 0).any((0, 2)).sum() * f))


def stow(key, more, reach):
    path = os.path.join(V.OUT, "vx_ship_" + key + ".json")
    man = json.load(open(path))
    for p in man["works"]:
        if "_wing_" in p["model"]:
            s = 1 if p["at"][1] > 0 else -1
            p.update(move="wing", drive=[p["drive"]] if isinstance(p["drive"], str) else p["drive"], s=s, sweep=abs(p["sweep"]), stow=round(abs(p["sweep"]) + more, 3), under=True, hold=reach + [round(abs(p["at"][1]) + 2.0, 2)])
            if "fold" not in p["drive"]:
                p["drive"] = ["fold"] + p["drive"]
    with open(path, "w") as fh:
        json.dump(man, fh, indent=1)
    print("%-12s stows its own wings" % key)


def main(names):
    for k, w in WINGS.items():
        if not names or k in names:
            cut(k, w)
    for k, (more, reach) in STOW.items():
        if not names or k in names:
            stow(k, more, reach)


if __name__ == "__main__":
    main(sys.argv[1:])
