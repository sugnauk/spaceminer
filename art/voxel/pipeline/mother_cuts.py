"""Galaxy at Large: motherships and war bases as you see them from their own
decks (stations/deck_room.gd). The same models as from space
(motherships.py, warbases.py, dens.py, line_stations.py) with everything above the harbour deck pressed
down to SQUASH of its height, so the hull lies round the deck you walk on
instead of standing in front of it.

Run from the repo root (slow: it builds the whole ship first):
    python3 art/voxel/pipeline/mother_cuts.py [mother_concord warbase_rust den_split ...]

Out: vx_cut_<name>_0..7, the same eight pieces, scale and layout as the model
they come from.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402

DECK = 9                 # the harbour deck, in the models' voxels
SQUASH = 0.14
# under the deck lamps the citadel's ivory burns out, so its hull is
# a tone down; so is the hive's red, which would shout over the street
DULL = {"concord": {"ivory": "ter_conc", "ivory2": "ore_grey", "gold": "brass"},
        "vharr": {"red": "war_red2"}}


def cut(kind, f):
    mod = __import__({"mother": "motherships", "warbase": "warbases", "den": "dens", "line": "line_stations"}[kind])
    mod.Mother.write = lambda s, *a, **k: None          # the layout file belongs to the full model
    if kind == "line":
        mod.Line.write = mod.Line.export = lambda s, *a, **k: None
        b = getattr(mod, f)("open", True)
        del mod.Line.export
    else:
        b = getattr(mod, f)()
    g = b.g.copy()
    top = DECK + int(np.ceil((g.shape[2] - DECK) * SQUASH))
    out = np.zeros_like(b.g)
    out[:, :, :DECK] = g[:, :, :DECK]
    h = g.shape[2] - np.argmax((g > 0)[:, :, ::-1], axis=2)
    h[~(g > 0).any(axis=2)] = 0
    i, j = np.indices(h.shape)
    roof = g[i, j, np.maximum(h - 1, 0)]
    for z in range(DECK, top):
        src = min(g.shape[2] - 1, int(DECK + (z - DECK) / SQUASH))
        here = h > src
        out[:, :, z][here] = g[:, :, src][here]
        # a hollow still shows its roof
        gap = here & (out[:, :, z] == 0)
        out[:, :, z][gap] = roof[gap]
        last = here & (h <= int(DECK + (z + 1 - DECK) / SQUASH))
        out[:, :, z][last] = roof[last]
    low = (h > 0) & (h <= DECK)
    out[:, :, DECK - 1][low & (h == DECK)] = roof[low & (h == DECK)]
    for x, y in DULL.get(f, {}).items():
        out[out == V.M[x]] = V.M[y]
    b.g[:] = out
    for k in range(out.shape[0] // 120):                # export() wants something in every piece
        if not out[k * 120:(k + 1) * 120].any():
            b.g[k * 120 + 60, min(220, out.shape[1] - 2), 0] = V.M["dark"]
    b.export("vx_cut_%s_%s" % (kind, f))
    print(kind, f, "done, top", top)


if __name__ == "__main__":
    for a in sys.argv[1:] or [k + "_" + f for k in ("mother", "warbase") for f in ("concord", "vharr", "rust")] + ["den_kitchens", "den_split", "den_liner", "line_works", "line_trade", "line_gate"]:
        cut(*a.split("_"))
