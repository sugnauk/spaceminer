"""Galaxy at Large: the table of ship_moves.py, which explains a row: what
moves in the fittings every ship has (CABIN; the pieces only one ship has are
in ship_moves_ships.py). Cupboard doors, drawers and the workshop machines need no row."""
import numpy as np

import kit_lm as KL
import kit_station as K
import voxlib as V
from atelier import model
from ship_cabin import body, front, paint

M = V.M


# ------------------------------------------------------------ parts of their own


def fridge_door(s):
    """A frame with a bar across: the glass in it is only clean."""
    m = model(26, 4, 42)
    m.box(-13, -1, 0, 13, 1, 42, s["a2"])
    m.box(-10, -2, 3, 10, 2, 39, "empty")
    m.box(-10, 0, 3, 10, 1, 4, s["t"])
    m.box(9, -2, 12, 11, -1, 28, "steel")
    for k in range(4):                                             # the light runs over the glass
        m.box(-9 + k, 0, 32 - k * 2, -8 + k, 1, 36 - k * 2, "cyan_dim")
    return m


def lid(mat="steel"):
    m = model(12, 12, 4)
    X, Y = K.xy(m)
    m.g[np.hypot(X, Y) < 5, 0] = M[mat]
    m.g[np.hypot(X, Y) < 3.6, 1] = M[mat]
    m.box(-1, -1, 2, 1, 1, 4, "dark")
    return m


def rotor(r, n, mat, hub, back=None, ring=None):
    """A flat fan seen from above. back: a dark plate that turns with it."""
    m = model(int(r) * 2 + 4, int(r) * 2 + 4, 4)
    X, Y = K.xy(m)
    d, a = np.hypot(X, Y), np.arctan2(Y, X)
    if back:
        m.g[d < r + 0.6, 0] = M[back]
    turn = np.mod((a + d * 0.05) / (2 * np.pi) * n, 1.0)
    m.g[(d < r) & (turn < 0.5), 1] = M[mat]
    m.g[(d < r) & (turn < 0.2), 2] = M[mat]
    m.g[d < max(1.6, r * 0.24), 1:4] = M[hub]
    if ring:
        m.g[(d < r + 1.2) & (d > r), 0:3] = M[ring]
    return m


def vent(s):
    """The round fan set in the lining of every room (ship_moves.gd VENT)."""
    m = model(10, 10, 3)
    X, Y = K.xy(m)
    d, a = np.hypot(X, Y), np.arctan2(Y, X)
    m.g[d < 4.6, 0] = M[s["t"]]
    m.g[d < 3.7, 0] = M["dark"]
    m.g[(d < 3.6) & (np.mod((a + d * 0.12) / (2 * np.pi) * 4, 1.0) < 0.5), 0] = M["steel"]
    m.g[d < 1.1, 0:2] = M[s["t"]]
    return m


# ------------------------------------------------------------ every ship's fittings


def _galley(s):
    return [dict(make=lambda: lid("steel"), pos=(-14, 1, 26), pv=(-10, 1, 26), drive="loop", time=1.9, ord=0.3,
                 keys=[[0.0], [0.5], [0.56, 0, 0, 9], [0.64, 0, 0, 0], [0.7, 0, 0, 6], [0.76], [0.84, 0, 0, 8], [0.92], [1.0]])]


def _fridge(s):
    return [dict(make=lambda: fridge_door(s), pos=(0, -10, 3), pv=(-12, -9, 3), drive="near", time=0.45, ord=0.3, keys=[[0.0], [0.85, 0, 108], [1.0, 0, 100]], snd="cupboard",
                 fill=[(8.6, -12, 15, 11.4, -8.9, 31, "empty")])]


def _med(s):
    return [dict(cut=[(4, -6, 23, 11, 0, 26)], pv=(7.5, -3, 23), drive="near", time=0.7, ord=0.3, keys=[[0.0], [0.5, 0, 0, 0, 0, 2, 7], [1.0, 26, 24, 0, 0, 5, 9]])]


def _bench(s):
    return [dict(cut=[(-1.4, -0.5, 21.6, 3.4, 5, 32)], skip=["copper"], drive="loop", time=7.0, ord=0.25,
                 keys=[[0.0, 0, 0, 0, -5], [0.12, 0, 0, 0, -5, 0, -1], [0.2, 0, 0, 0, -5], [0.36, 0, 0, 0, 3], [0.46, 0, 0, 0, 3, 0, -1], [0.56, 0, 0, 0, 3],
                       [0.7, 0, 0, 0, -1], [0.8, 0, 0, 0, -1, 0, -1], [0.9, 0, 0, 0, -1], [1.0, 0, 0, 0, -5]])]


def _helm(s):
    """The screens stand down in the desk until somebody walks up to it."""
    at = [-48, 4, 48, 78]
    at = [at[0], -at[3], at[2], -at[1]]
    out = []
    for k, x in enumerate((-28, 28, 0)):
        w = 12.6 if x else 14.6
        out.append(dict(cut=[(x - w, 4, 13, x + w, 12, 28)], pv=(x, 8, 13), drive="near", time=0.55 + 0.15 * k, ord=0.05, reach=at, sink=13.4 if s["shape"] != "x" else None,
                        fill=[(x - w + 2, 7, 13, x + w - 2, 9, 14, "dark")], keys=[[0.0, 0, 0, 0, 0, 0, -13], [0.85, 0, 0, 0, 0, 0, 1], [1.0]], **({"snd": "screens"} if k == 0 else {})))
    out.append(dict(cut=[(13.6, -5, 15, 18.4, 1, 21)], pv=(16, -2, 13), drive="near", time=1.4, ord=0.2, reach=at, keys=[[0.0, 24], [1.0, -12]]))
    return out


def _engine(s):
    """The grille over the drive gives way to its two fans."""
    out = []
    for k, y in enumerate((3, 14)):
        out.append(dict(make=lambda k=k: rotor(5, 5, "steel2", s["t"], None, None), pos=(-6.5, y, 31), drive="loop", time=1.0, spin=[0, 260, 0], fly=True, ord=0.3))
        out.append(dict(make=lambda k=k: rotor(5, 5, "steel2", s["t"], None, None), pos=(6.5, y, 31), drive="loop", time=1.0, spin=[0, -260, 0], fly=True, ord=0.3))
    q = [(-13, -2, 29.6, 13, 19, 36, "empty"), (-13, -2, 28, 13, 19, 30, "dark")]
    q += [(-12.4, -1, 28, -0.6, 8, 30, "engine_dim"), (0.6, -1, 28, 12.4, 8, 30, "engine_dim"), (-12.4, 9.6, 28, -0.6, 18.4, 30, "engine_dim"), (0.6, 9.6, 28, 12.4, 18.4, 30, "engine_dim")]
    q += [(-0.6, -2, 29, 0.6, 19, 33, s["t2"]), (-13, 8.2, 29, 13, 9.4, 33, s["t2"])]
    out[0]["cut"] = None
    out[0]["fill"] = q
    return [{k: v for k, v in p.items() if v is not None} for p in out]


def _bed(s):
    """The scanner's arch goes up and down the couch."""
    return [dict(cut=[(-13.5, 7.6, 17, 13.5, 16.4, 38), (-13.5, 7.6, 0, -11.6, 16.4, 38), (11.6, 7.6, 0, 13.5, 16.4, 38)], drive="loop", time=9.0, ord=0.2,
                 keys=[[0.0], [0.1], [0.5, 0, 0, 0, 0, 30], [0.6, 0, 0, 0, 0, 30], [1.0]])]


def _cell(s):
    """The cage's gate runs aside behind the lock."""
    return [dict(cut=[(8, -22, 1, 27, -19, 41)], skip=[s["k"], s["a"]] if s["k"] != "steel" else [s["a"]], drive="near", time=0.7, ord=0.2, keys=[[0.0], [0.1, 0, 0, 0, 0, 2], [1.0, 0, 0, 0, -22, 2]],
                 reach=[-6, -56, 34, 24], snd="gate")]


def _jump(s):
    return [dict(cut=[(-9.5, -8, 9, 9.5, 3, 15.4)], skip=[s["t"]] if s["t"] not in (s["cloth"], s["cloth2"], s["k"]) else [], pv=(0, 2.5, 11), drive="away", time=0.5, ord=0.2,
                 keys=[[0.0], [0.86, 92], [1.0, 84]], reach=[-20, -46, 20, 12], snd="cupboard")]


def _post(s):
    return [dict(cut=[(5.6, -5, 37, 14, 5, 48)], pv=(9.5, 0, 47), drive="loop", time=4.2, ord=0.1, fly=True,
                 keys=[[0.0, 5, 0, -4], [0.5, -5, 0, 4], [1.0, 5, 0, -4]])]


def _seat(s):
    return [dict(cut="all", pv=(0, 1, 0), drive="near", time=0.7, keys=[[0.0], [0.85, 0, 66], [1.0, 0, 60]], reach=[-46, -64, 46, 30], but=7)]


def _crew(s):
    return [dict(cut="all", pv=(0, 1, 0), drive="loop", time=17.0, keys=[[0.0], [0.2], [0.28, 0, 24], [0.5, 0, 24], [0.6, 0, -16], [0.82, 0, -16], [0.9], [1.0]])]


def _console(s):
    return [dict(cut=[(-13, -10, 20, 13, 10, 31)], pv=(0, 6, 21), drive="near", time=0.6, keys=[[0.0, -26, 0, 0, 0, 0, -2], [0.85, 4], [1.0]], reach=[-26, -52, 26, 12], snd="screens")]


def _plant(s):
    return [dict(cut=[(-12, -12, 16, 12, 12, 41)], pv=(0, 0, 16), drive="loop", time=6.0, keys=[[0.0, 1.5, 0, -3], [0.5, -1.5, 0, 3], [1.0, 1.5, 0, -3]])]


CABIN = {
    "galley": _galley, "fridge": _fridge, "med_station": _med, "bench": _bench, "helm": _helm, "engine": _engine, "med_bed": _bed, "cell": _cell,
    "jump_seat": _jump, "post": _post, "seat": _seat, "crew_seat": _crew, "console": _console, "plant": _plant,
    "locker": [], "tiny_locker": [], "bunk": [], "wall_v3": [],
}
