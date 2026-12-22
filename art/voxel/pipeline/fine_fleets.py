"""Faction warships rebuilt in the fine style (fine_kit.py), with the used
look of fine_wear.py. Same classes, sizes and anchors as the ships they
replace. Run from the repo root:

    python3 art/voxel/pipeline/fine_fleets.py [name ...]

  fine_vharr.py    Vharr Swarm
  fine_rust.py     Rust Clan
  fine_concord.py  Concord
  fine_war.py      your own faction
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import fine_concord  # noqa: E402
import fine_rust  # noqa: E402
import fine_vharr  # noqa: E402
import fine_war  # noqa: E402
import fine_wear  # noqa: E402

MODELS = {**fine_vharr.MODELS, **fine_rust.MODELS, **fine_concord.MODELS, **fine_war.MODELS}
# fittings by class, wear by faction
BUSY = {"fighter": 10, "interceptor": 12, "raider": 30, "gunship": 30, "corvette": 34, "frigate": 60, "destroyer": 70, "repair": 50,
        "hauler": 40, "cruiser": 100, "battleship": 130, "carrier": 110, "capital": 140, "dreadnought": 170}
WEAR = {"vharr": (0.35, dict(dirt=0.6, chips=0.8, rust=0.0, panels=False)),
        "rust": (1.0, dict(dirt=1.4, chips=1.6, rust=2.2)),
        "concord": (0.7, dict(dirt=0.8, chips=0.8, rust=0.2)), "war": (1.0, dict(dirt=1.1, chips=1.2, rust=0.6))}


def aged(name):
    m = MODELS[name]()
    _, fac, cls = name.split("_", 2)
    k, kw = WEAR[fac]
    seed = sum(map(ord, name))
    fine_wear.busy(m, seed, int(BUSY[cls] * k), tall=False)
    fine_wear.wear(m, seed, **kw)
    return m


def main(args):
    for n in args or MODELS:
        m = aged(n)
        man = m.done(n, need=("muzzle", "engine", "lights"))
        print("%-22s %dx%dx%d @ %.3f, anchors %s" % (n, m.sx, m.sy, m.sz, m.f, {k: len(a) for k, a in man["anchors"].items()}))


if __name__ == "__main__":
    main(sys.argv[1:])
