"""Galaxy at Large: what moves in the pieces that only one ship has: ship,
piece, its parts (ship_moves.py explains a part; run that after a change here).
Every ship has two or three at least, and what turns is what would: a winch, a
globe, a mill, a reel. The helpers below are the ways things move."""
import numpy as np

import kit_station as K
import voxlib as V
from atelier import model

M = V.M
AX = {"x": 0, "z": 1, "y": 2}          # what a turn about that axis is in a row: pitch, yaw, roll


def way(ax, a):
    v = [0.0, 0.0, 0.0]
    v[AX[ax]] = a
    return v


def spin(cut, ax, rate, pv=None, **k):
    """Turns for ever: rate in degrees a second."""
    p = dict(cut=cut, spin=way(ax, rate), drive="loop", time=1.0, **k)
    if pv:
        p["pv"] = pv
    return p


def sway(cut, ax, a, pv, t=4.0, **k):
    """To and fro on pv."""
    k.setdefault("drive", "loop")
    return dict(cut=cut, pv=pv, time=t, keys=[[0.0] + way(ax, a), [0.5] + way(ax, -a), [1.0] + way(ax, a)], **k)


def goes(cut, d, t=4.0, rest=0.1, **k):
    """There and back: d is east, north, up. rest: how long at each end."""
    x, y, z = d
    k.setdefault("drive", "loop")
    far = [0, 0, 0, x, -y, z]
    keys = [[0.0], [rest], [0.5] + far, [0.5 + rest] + far, [1.0]] if rest else [[0.0], [0.5] + far, [1.0]]
    return dict(cut=cut, time=t, keys=keys, **k)


def bob(cut, h=1.0, t=3.0, **k):
    """Breathes, or floats."""
    return goes(cut, (0, 0, h), t, 0.0, **k)


def opens(cut, ax, a, pv, t=0.6, **k):
    """A lid or a door, for whoever stands at it."""
    k.setdefault("snd", "lid")
    return dict(cut=cut, pv=pv, time=t, drive="near", keys=[[0.0], [0.85] + way(ax, a * 1.06), [1.0] + way(ax, a)], **k)


def shut(cut, ax, a, pv, t=0.6, **k):
    """The same, of a lid that was drawn open: shut until somebody comes."""
    k.setdefault("snd", "lid")
    return dict(cut=cut, pv=pv, time=t, drive="near", keys=[[0.0] + way(ax, a), [0.85] + way(ax, -a * 0.05), [1.0]], **k)


def steps(cut, ax, n, pv, t, **k):
    """Turns a place at a time, n to the round."""
    keys = [[0.0]]
    for i in range(n):
        keys += [[(i + 0.6) / n] + way(ax, i * 360.0 / n), [(i + 1.0) / n] + way(ax, (i + 1) * 360.0 / n)]
    return dict(cut=cut, pv=pv, time=t, drive="loop", keys=keys, **k)


def rattle(cut, pv, t=1.7, ax="y", a=8, **k):
    """A lid on the boil."""
    return dict(cut=cut, pv=pv, time=t, drive="loop", keys=[[0.0], [0.45], [0.52] + way(ax, a), [0.6], [0.68] + way(ax, a * 0.6), [0.76], [0.84] + way(ax, a * 0.8), [0.92], [1.0]], **k)


def steam(x, y, z, n=3, mat="ivory2"):
    """Puffs over a mug or a pot."""
    def puff():
        m = model(4, 4, 4)
        m.ellipsoid((0, 0, 1.4), (1.5, 1.5, 1.3), mat)
        return m
    return [dict(make=puff, pos=(x, y, z), pv=(x, y, z), drive="loop", time=2.4 + 0.5 * i, ord=0.3, keys=[[0.0, 0, 0, 0, 0, 0, -1.5], [0.5, 0, 0, 0, 1.5 - i, 0, 3], [1.0, 0, 0, 0, -0.5 + i, 0, 8]]) for i in range(n)]


def disc(r, mats, hub="steel", z=1, mark=None):
    """A record, a plate, a wheel lying flat, with a mark to see it turn by."""
    def make():
        m = model(int(r) * 2 + 2, int(r) * 2 + 2, z + 1)
        X, Y = K.xy(m)
        d, a = np.hypot(X, Y), np.degrees(np.arctan2(Y, X))
        for k, c in enumerate(mats):
            m.g[d < r * (1 - k / float(len(mats))), 0:z] = M[c]
        m.g[(d < r * 0.92) & (d > r * 0.4) & (np.abs(a) < 13), z - 1] = M[mark or "steel"]
        m.g[(d < r * 0.92) & (d > r * 0.4) & (np.abs(np.abs(a) - 180) < 13), z - 1] = M[mark or "steel"]
        m.g[d < max(1.2, r * 0.16), 0:z + 1] = M[hub]
        return m
    return make


def turning(make, pos, rate, ax="z", pv=None, **k):
    return dict(make=make, pos=pos, pv=pv or pos, spin=way(ax, rate), drive="loop", time=1.0, **k)


def needle(n=8, mat="red", w=1):
    """A hand of a dial that faces the room, its foot in the middle."""
    def make():
        m = model(2, 2, n)
        m.box(-w, -1, 0, w, 1, n, mat)
        return m
    return make


def gauge(x, y, z, n=5, a=40, t=5.0, mat="red"):
    return dict(make=needle(n, mat), pos=(x, y, z), pv=(x, y, z), drive="loop", time=t, ord=0.3,
                keys=[[0.0, 0, 0, -a], [0.3, 0, 0, a * 0.6], [0.45, 0, 0, a * 0.2], [0.7, 0, 0, a], [1.0, 0, 0, -a]])


def hands(x, y, z, r, t=60.0):
    """A clock's two hands, the minutes and the seconds."""
    return [dict(make=needle(int(r * 0.7), "umbra_black2"), pos=(x, y, z), pv=(x, y, z), drive="loop", time=1.0, spin=[0, 0, 360.0 / t], ord=0.3),
            dict(make=needle(int(r * 0.85), "red"), pos=(x, y - 1, z), pv=(x, y - 1, z), drive="loop", time=1.0, spin=[0, 0, 60.0], ord=0.32)]


Z = "z"
SHIPS = {}

# ------------------------------------------------------------ small

SHIPS["nomad"] = {
    "drone": [spin([(sx - 18, y - 3, 19, sx + 12, y + 3, 22)], Z, r, (sx - 3, y, 19)) for sx, y, r in ((-16, -24, 420), (-16, 24, -420), (14, -24, -420), (14, 24, 420))],
    "maker": [dict(cut=[(0, -2, 26, 20, 9, 38)], only=["helix_white2", "steel2", "lamp_amber"], pv=(17, 6, 34), drive="loop", time=5.0,
                   keys=[[0.0, 0, -14], [0.3, 0, 22], [0.45, 0, 22], [0.7, 0, 4], [0.8, 0, 4], [1.0, 0, -14]])],
    "tree": [sway([(-40, -40, 38, 40, 40, 90)], "y", 1.2, (-12, 4, 36), 7.0)],
}
SHIPS["trawler"] = {
    "range": [opens([(-28.5, -9.5, 4, -11.5, -6.5, 14)], "x", -84, (-20, -8, 4)), rattle([(-26, -1, 27, -18, 9, 30)], (-19, 4, 27))] + steam(-22, 4, 30, 2),
    "winch": [spin([("x", 4, 20, 0, 17.4, -26, 24), ("x", 4, 20, 0, 19.4, -31, -26), ("x", 4, 20, 0, 19.4, 23, 28)], "x", -30, (0, 4, 20)),
              spin([("x", -12, 14, 0, 14.4, 34, 41.5)], "x", 42, (38, -12, 14))],
    "sorter": [sway([(-20, -6, 26, 2, 6, 40)], "y", 5, (-17, 0, 38), 3.6, only=["lamp_amber", "steel2", "steel", "gunmetal", "gunmetal2", "lamp_white"])],
}
SHIPS["halberd"] = {
    "gunner": [sway([(-14, -14, 6, 24, 14, 60)], Z, 8, (5, 0, 6), 9.0)],
    "gunner_e": [sway([(-24, -14, 6, 24, 14, 60)], Z, 6, (0, 0, 6), 8.0)],
    "weights": [sway([(Z, 34, 4, 0, 9.5, 6, 39)], "y", 4, (34, 4, 39), 3.2)],
    "carousel": [steps([(Z, 0, 0, 25, 51, 3, 30)], Z, 12, (0, 0, 3), 26.0),
                 dict(cut=[(3, -26, 36, 42, 0, 48)], only=["steel2", "war_red2"], pv=(0, 0, 44), drive="loop", time=9.0, ord=0.4, keys=[[0.0], [0.2, 0, 34], [0.4, 0, 34], [0.6, 0, -18], [0.8, 0, -18], [1.0]])],
}
SHIPS["skiff"] = {"hammock": [sway([(-10.9, -60, 4, 40, 60, 36)], "y", 3, (0, 0, 36), 5.0)]}
SHIPS["sparrow"] = {"pod": [goes([(-40, -60, 14, 40, -7.8, 60)], (0, 24, 0), 1.2, 0.0, drive="away")]}
SHIPS["sparrow"]["pod"][0]["keys"] = [[0.0], [1.0, 0, 0, 0, 0, -24]]
SHIPS["prospector"] = {"sluice": [sway([(Z, 1, -20, 0, 9.4, 14, 17)], "y", 7, (1, -20, 15), 1.4, ord=0.2)]}
SHIPS["cutter"] = {
    "bits": [dict(cut=[("x", -1, 22, 0, 8, -30, 30)], pv=(0, -1, 22), spin=[300, 0, 0], drive="work", time=1.0)],
    "slurry": [spin([(-1, 8, 30, 1, 18, 31.6), (-6, 7, 30, 6, 19, 32)], Z, 60, (0, 13, 30))],
}
SHIPS["outrider"] = {"cones": [spin([(7, -16, 11, 11, -12, 15)], Z, 260, (9, -14, 11), ink=[(9, -17, 11, 12, -11, 16, "umbra_black2")])]}
SHIPS["gaff"] = {
    "chest": [shut([(-22, 5.9, 14, 8, 16, 26)], "x", -78, (-7, 8, 14), skip=["gold", "gold2", "crystal"])],
    "perch": [sway([(-30, -30, 38.6, 30, 30, 70)], Z, 24, (0, 0, 39), 5.0)],
    "winch": [spin([("x", 0, 13, 0, 9.5, -30, 30)], "x", -40, (0, 0, 13), ink=[(-30, -2, 20, 30, 2, 24, "steel2")])],
}
SHIPS["tusker"] = {"bag": [sway([(-14, -17, 4, 14, 11, 47)], "y", 5, (0, -3, 48), 2.6)], "bell": [sway([(-9, -9, 14, 9, 9, 40)], "y", 6, (0, 0, 40), 2.2)]}
SHIPS["partisan"] = {"kites": [sway([(-40, -20, 24, 40, 20, 70)], "x", 3, (0, 0, 62), 5.5)]}
SHIPS["petrel"] = {"scope": [sway([(-30, -40, 24, 30, 40, 60)], Z, 12, (0, 0, 24), 10.0)]}
SHIPS["tern"] = {"cone": [spin([(-30, -30, 8, 30, 30, 70)], Z, 40, (0, 0, 8))]}
SHIPS["starling"] = {
    "ball": [spin([(Z, 0, 0, 0, 9.8, 28, 47.6)], Z, 50, (0, 0, 28))],
    "decks": [turning(disc(8, ("umbra_black2", "war_gun2", "neon_pink")), (-5, y, 19), 200, ord=0.2) for y in (-20, 20)],
}
SHIPS["flint"] = {"shelf": [goes([(23, -40, 0, 33, -4.5, 80)], (-50, 0, 0), 12.0, 0.3, only=["wood_warm"], ord=0.2)]}
SHIPS["limpet"] = {"wheel": [spin([(Z, 0, 12, 0, 10.4, 13, 25)], Z, 220, (0, 12, 13), ink=[(3, 11, 13, 11, 13, 26, "rust2")])]}
SHIPS["cuttle"] = {"prints": [sway([(-60, -8, 12, 60, 8, 47)], "x", 3, (0, 0, 48), 4.4)]}
SHIPS["mistral"] = {"table": [spin([(Z, 0, 15, 0, 9.3, 14, 18)], Z, 90, (0, 15, 14)), dict(make=lambda: dot("ivory"), pos=(7, 15, 17), pv=(0, 15, 17), drive="loop", time=1.0, spin=[0, -170, 0], ord=0.4)]}
SHIPS["swift"] = {"lounger": [spin([(Z, 8, 16, 2, 13.5, 33, 46)], Z, 9, (8, 16, 33))]}
SHIPS["barnacle"] = {"dory": [sway("all", "y", 2.5, (0, 0, 2), 4.0)]}
SHIPS["hound"] = {"dog": [bob("all", 0.7, 2.6)]}


def dot(mat, r=1.6):
    m = model(4, 4, 4)
    m.ellipsoid((0, 0, 1.6), (r, r, r), mat)
    return m


# ------------------------------------------------------------ medium

SHIPS["packhorse"] = {
    "fork": [goes([(-12, 25, 1, 13, 47, 4)], (0, 0, 22), 7.0, 0.2, only=["steel"], ord=0.3), sway([(-6, -2, 24, 6, 10, 26)], Z, 40, (0, 4, 24), 5.0, only=["dark"], ord=0.2)],
    "office": [dict(cut=[(-9, -25, 9, 9, -8, 23)], pv=(0, -16, 9), drive="loop", time=11.0, keys=[[0.0], [0.3], [0.4, 0, 28], [0.7, 0, 28], [0.85, 0, -14], [1.0]])],
}
SHIPS["lodestar"] = {
    "eye": [spin([(Z, 0, 0, 0, 52, 1, 26)], Z, 14, (0, 0, 1))],
    "belt": [dict(cut=[(-46, -8, 13, 46, 8, 26)], drive="loop", time=6.0, ord=0.2, keys=[[0.0, 0, 0, 0, -3], [0.5, 0, 0, 0, 3], [1.0, 0, 0, 0, -3]])],
    "hopper": [gauge(12, -39, 16, 6)],
    "washing": [sway([(-90, -8, 8, 90, 8, 37)], "x", 4, (0, 0, 38), 4.6)],
    "lapidary": [dict(cut=[("y", -9, 24, 0, 9.4, -30, 4)], pv=(-9, -6, 24), spin=[0, 0, 500], drive="work", time=1.0)],
}
SHIPS["scrapjaw"] = {
    "fan": [spin([(Z, 0, 0, 0, 26, 15, 16)], Z, 240, (0, 0, 15), ord=0.05, fly=True)],
    "press": [dict(cut=[(-26, 28, 20, 26, 41, 38)], only=["opt_iron"], drive="loop", time=8.0, ord=-0.05, keys=[[0.0], [0.3], [0.5, 0, 0, 0, 0, 14], [0.65, 0, 0, 0, 0, 14], [0.9], [1.0]])],
    "claw": [dict(cut=[(23, -22, 20, 65, 22, 42), (28, -10, 40, 58, -4.2, 53), (28, 4.2, 40, 58, 10, 53), (28, -10, 49, 58, 10, 53)], pv=(43, 0, 40), drive="loop", time=14.0, ord=0.3,
                  keys=[[0.0], [0.12], [0.4, 0, 0, 0, -84], [0.55, 0, 0, 0, -84], [0.85], [1.0]])],
    "arcade": [sway([(-26, -13, 18, -22, -9, 23)], "y", 14, (-24, -11, 18), 0.9, drive="work", ord=0.2)],
}
SHIPS["lifeline"] = {"tank": [dict(make=lambda: dot("ivory", 1.2), pos=(x, y, 10), pv=(x, y, 10), drive="loop", time=t, ord=0.3, keys=[[0.0], [1.0, 0, 0, 0, 1, 0, 20]]) for x, y, t in ((-6, -8, 2.2), (5, 2, 2.9), (0, 10, 2.5))]}
SHIPS["seeker"] = {
    "globe": [spin([(-15.4, -17, 11, 15.4, 15.4, 41.4)], Z, 26, (0, 0, 11), skip=["brass"])],
    "probe": [spin([(Z, 0, 6, 0, 11.6, 29, 40)], Z, 40, (0, 6, 29), ink=[(3, 5, 29, 9, 7, 40, "gunmetal")])],
    "jelly": [bob([(-16, y0, 32, 17, y1, 36)], 0.9, t, only=[c, "ivory"]) for y0, y1, c, t in ((8, 34, "oru_lilac", 3.1), (-11, 7, "neon_pink", 2.3), (-36, -12, "helix_glow", 3.7))],
    "scope": [sway([(-46, -34, 15, 54, 44, 60)], Z, 9, (0, 0, 15), 14.0, only=["ivory", "gunmetal2", "brass", "helix_glow", "dark", "gunmetal", "steel2"])],
}
SHIPS["wraith"] = {
    "borer": [spin([("x", 0, 20, 0, 15.4, 18.5, 57)], "x", 60, (30, 0, 20))],
    "brew": steam(-28, 0, 26, 2) + steam(-9, 0, 23, 2),
}
SHIPS["ghostrunner"] = {
    "plates": [dict(cut=[(-29 + i * 20 + row % 2 * 1.5 - 0.6, 2, z - 0.4, -12 + i * 20 + row % 2 * 1.5 + 0.6, 4.99, z + 7.4)], drive="loop", time=9.0, ord=0.2, keys=[[0.0], [0.1 + n * 0.12], [0.2 + n * 0.12, 180], [0.88 + n * 0.01, 180], [1.0, 360]])
               for n, (row, i, z) in enumerate(((0, 0, 33), (0, 2, 33), (1, 0, 24), (2, 1, 15)))],
    "trap": [shut([(-26, 24.1, 0, 26, 36, 34), (-25.5, -2, 0.5, -22.5, 24.2, 26)], "x", -78, (0, 24, 0), 0.9, snd="gate", sink=0.0, only=["floor3", "umbra_black", "hdeck2", "steel"])],
}
SHIPS["eclipse"] = {
    "synth": [turning(lambda: record(7, "umbra_violet"), (x, 12, 27), 70, "y", pv=(x, 12, 35), ord=0.2) for x in (-27, -4)],
}
SHIPS["bullock"] = {
    "reel": [dict(make=lambda: drum_whole(), fill=[("x", 0, 10, 0, 45.4, -52, 52, "empty")], pos=(0, 0, -35), pv=(0, 0, 10), drive="loop", time=1.0, spin=[-7, 0, 0], sink=0.0)],
    "heater": [rattle([(-8, -8, 30, 8, 8, 34)], (-6, 0, 30))],
}
SHIPS["percheron"] = {"porch": [dict(cut=[(x - 10, y - 16, 0, x + 10, y + 17, 34)], pv=(x, y, 0), drive="loop", time=t, keys=[[0.0, 5], [0.5, -5], [1.0, 5]]) for x, y, t in ((-22, 6, 3.4), (18, 0, 2.8))]}
SHIPS["quarryman"] = {"saw": [dict(cut=[(-15, s * 30 - 24, 30, 7, s * 30 + 21, 54)], only=["opt_yellow2", "opt_yellow", "opt_iron", "ember"], pv=(2, s * 52, 36), drive="loop", time=6.0, ord=0.2,
                                  keys=[[0.0, 0, s * 6], [0.5, 0, -s * 6], [1.0, 0, s * 6]]) for s in (1, -1)]}
SHIPS["mattock"] = {
    "lance": [goes([(-14, 10, 10, 14, 78, 38)], (0, 9, 0), 5.0, 0.2, only=["gunmetal", "copper", "red", "lamp_red"])],
    "canary": [dict(cut=[(-9, 17, 20, -1, 31, 30)], only=["gold", "orange2"], pv=(-5, 25, 20), drive="loop", time=6.0, ord=-0.05, keys=[[0.0], [0.2], [0.24, 0, 40, 0, 0, 0, 2], [0.28, 0, 80], [0.6, 0, 80], [0.64, 0, 130, 0, 0, 0, 2], [0.7, 0, 180], [0.9, 0, 180], [1.0, 0, 360]])],
}
SHIPS["heron"] = {
    "plotter": [dict(cut=[(4, 5, 15, 13, 8.9, 26), (4, 13, 15, 13, 15, 26), (4, 5, 24, 13, 15, 26)], drive="loop", time=9.0, ord=0.3, keys=[[0.0, 0, 0, 0, -30], [0.2, 0, 0, 0, 8], [0.35, 0, 0, 0, -14], [0.6, 0, 0, 0, 16], [0.8, 0, 0, 0, -2], [1.0, 0, 0, 0, -30]])],
    "globe": [spin([(-21.4, -15.4, 11, 21.4, 27.4, 53.4)], Z, 22, (0, 6, 11), skip=["brass", "wood_warm", "wood_warm2"])],
}
SHIPS["kingfisher"] = {
    "pod": [dict(cut=[(20.9, -50, 20, 26, 50, 42)], pv=(23, 0, 20), drive="near", time=0.9, snd="lid", ord=0.3, keys=[[0.0, 0, 0, -86], [0.85, 0, 0, 5], [1.0]], reach=[-46, -66, 46, 66])],
    "basket": [bob([(-19, -15, 0, 19, 47, 30)], 3, 5.0)],
}
SHIPS["floe"] = {"harpoon": [dict(cut=[(-12, 10, 8, 12, 123, 33)], only=["gunmetal", "steel2", "copper", "steel", "white2"], skip=[], drive="loop", time=10.0, keys=[[0.0], [0.7], [0.74, 0, 0, 0, 0, 14], [0.95], [1.0]])]}
SHIPS["aurelia"] = {"loom": [
    dict(cut=[(-47, -4.5, 24, 47, 1, 35.5)], pv=(0, -1, 52), drive="loop", time=3.0, ord=0.2, keys=[[0.0], [0.4], [0.5, 0, 0, 0, 0, 7], [0.6, 0, 0, 0, 0, 7], [0.8], [1.0]]),
    dict(cut=[(-8, -14, 22.4, 8, -10, 26)], only=["bark"], drive="loop", time=6.0, ord=0.25, keys=[[0.0, 0, 0, 0, -34], [0.2, 0, 0, 0, -34], [0.32, 0, 0, 0, 34], [0.7, 0, 0, 0, 34], [0.82, 0, 0, 0, -34], [1.0, 0, 0, 0, -34]])]}
SHIPS["lancer"] = {"juke": [turning(lambda: record(7, "red"), (0, -7, 24), 200, "y", pv=(0, -7, 32), ord=0.2)]}
SHIPS["broadsword"] = {"dummy": [dict(cut=[(-17, -16, 16, 17, 9, 58)], pv=(0, 2, 16), drive="work", time=1.4, ord=0.1, reach=[-24, -44, 24, 30], keys=[[0.0], [0.2, 0, 40, 3], [0.6, 0, -30, -3], [0.85, 0, 8], [1.0]])]}
SHIPS["cataphract"] = {"sarge": [bob([(-10, 4, 10, 17, 21, 18)], 0.8, 2.8, only=["ochre", "bark2"])]}


def record(r, label="red"):
    """A record that faces the room, its foot at the bottom."""
    n = int(r) * 2 + 2
    m = model(n, 2, n)
    x, y, z = np.broadcast_arrays(*m._grid())
    d, a = np.hypot(x, z - n / 2.0), np.degrees(np.arctan2(z - n / 2.0, x))
    m.g[d < r] = M["umbra_black2"]
    m.g[(d < r * 0.9) & (d > r * 0.5) & (np.abs(np.mod(a, 180) - 90) < 16)] = M["steel2"]
    m.g[d < r * 0.45] = M[label]
    m.g[d < 1.2] = M["ivory"]
    return m


def drum_whole():
    """Bullock's reel, all of it: half of it stands under the deck."""
    m = model(104, 92, 92)
    gx, gy, gz = np.broadcast_arrays(*m._grid())
    r, ang = np.hypot(gy, gz - 45), np.arctan2(gz - 45, gy)
    lay = np.mod(gx + 100, 5)
    m.g[(np.abs(gx) < 46) & (r < 36) & (r > 26)] = M["steel2"]
    m.g[(np.abs(gx) < 46) & (r < 36) & (r > 33) & (lay < 1.4)] = M["gunmetal2"]
    m.g[(np.abs(gx) < 46) & (r < 36) & (r > 34) & (lay >= 2) & (np.mod(ang * 14 + gx, 3) < 1)] = M["steel"]
    m.g[(gx > 12) & (gx < 40) & (r < 39) & (r > 35) & (lay >= 1)] = M["steel2"]
    rim = np.abs(np.abs(gx) - 49) < 3
    m.g[rim & (r < 45)] = M["opt_yellow2"]
    m.g[rim & (r < 45) & (r > 41)] = M["ochre"]
    m.g[rim & (r < 38) & (r > 14) & (np.mod(np.degrees(ang), 45) < 20)] = M["dark"]
    return m


# ------------------------------------------------------------ large


def arm(R, s, mat, h=8, hoop=False):
    """One planet of an orrery on its arm, which reaches east from the middle."""
    def make():
        m = model(int(2 * (R + s + 2)) // 2 * 2, int(2 * s + 24) // 2 * 2 if hoop else int(2 * s + 4), int(h + s + 2))
        x, y, z = np.broadcast_arrays(*m._grid())
        c = R / 2.0
        m.g[(np.abs(y) < 1) & (z < 2) & (x > -c) & (x < c)] = M["gold2"]
        m.g[(np.hypot(x - c, y) < 1) & (z < h)] = M["brass"]
        m.g[np.sqrt((x - c) ** 2 + y ** 2 + (z - h) ** 2) < s] = M[mat]
        if hoop:
            m.g[(np.abs(np.hypot(x - c, y) - 10) < 1.4) & (np.abs(z - h) < 1)] = M["ivory2"]
        return m
    return make


PLANETS = ((18, 30, 2.6, "copper", 46), (27, 28, 3.6, "teal", 33), (37, 26, 4.2, "red", 24), (46, 24, 6.4, "ochre", 15), (56, 20, 5, "blue2", 9))


def pony(k):
    t = np.radians(k * 45 + 10)
    x, y = 59 * np.cos(t), 59 * np.sin(t)
    p = dict(cut=[(x - 18, y - 18, 6, x + 18, y + 18, 46.9)], pv=(0, 0, 6), spin=[0, 16, 0], drive="loop", time=3.0, ord=0.0, skip=["ivory2"],
             keys=[[0.0], [0.5, 0, 0, 0, 0, 0, 4 if k % 2 else -1], [1.0]])
    return p


def bell(y, h):
    return sway([(4, y - 3.95, 36 - h, 14.5, y + 3.95, 39)], "y", 9, (9, y, 39), 2.0 + abs(y) * 0.03, skip=["gold", "gold2"])


def arc(k):
    """A drop of the fountain, down from the bowl."""
    t = np.radians(k * 45 + 22)
    c, s = np.cos(t), np.sin(t)
    q = lambda u: [0, 0, 0, 12 * u * c, -12 * u * s, 5 * u - 27 * u * u]
    return dict(make=lambda: dot("ivory", 1.5), pos=(19 * c, 19 * s, 29), pv=(19 * c, 19 * s, 29), drive="loop", time=1.1 + (k % 3) * 0.13, ord=0.4, keys=[[u] + q(u) for u in (0.0, 0.25, 0.5, 0.75, 1.0)])


def lever(k):
    x = -87 + k * 6
    return dict(cut=[(x - 1.6, -13, 11, x + 1.6, 6, 33)], pv=(x, 0, 9), drive="loop", time=9.0 + k % 5 * 2.3, ord=0.2, keys=[[0.0], [0.3], [0.36, 44], [0.38, 41], [0.7, 41], [0.76, -3], [0.78], [1.0]])


SHIPS["large"] = {
    "washing": [sway([(-68, -4, 8, 68, 4, 53.4)], "x", 4, (0, 0, 54), 4.8)],
    "trolley": [dict(cut=[(-18.5, -12.5, 11.6, 18.5, -9.6, 16.4)], drive="near", time=0.4, ord=0.2, snd="drawer", keys=[[0.0], [1.0, 0, 0, 0, 0, 6]]),
                dict(cut=[(-18.5, -12.5, 17.6, 18.5, -9.6, 22.4)], drive="near", time=0.6, ord=0.25, keys=[[0.0], [1.0, 0, 0, 0, 0, 4]])],
    "radio": [gauge(3.5, -7, 24, 4, 50, 7.0)],
    "fig": [sway([(-20, -20, 14, 20, 20, 62)], "y", 1.4, (0, 0, 12), 7.0)],
    "leaves": [sway([(-20, -20, 13, 20, 20, 62)], "y", 1.8, (0, 0, 12), 6.0)],
}
SHIPS["dreadminer"] = {"wheel": [spin([(Z, 0, 0, 41, 90, 5, 18)], Z, 7, (0, 0, 5))]}
SHIPS["forge"] = {"furnace": steam(0, 8, 58, 3)}
SHIPS["tender"] = {
    "handcar": [sway([(-16, -31, 25, 16, 31, 39)], "x", 12, (0, 0, 32), 1.7, drive="work", only=["red", "wood_warm2"], ord=0.2, reach=[-34, -56, 34, 56])],
    "levers": [lever(k) for k in (3, 11, 19, 26)],
    "signals": [dict(cut=[(-1, -3, 48, 26, 3, 62)], only=["red", "ivory"], pv=(0, 1, 52), drive="loop", time=12.0, ord=0.2, keys=[[0.0], [0.4], [0.46, 0, 0, 50], [0.5, 0, 0, 44], [0.9, 0, 0, 44], [0.96, 0, 0, -4], [1.0]])],
}
SHIPS["harrow"] = {"ropes": [sway([(x - 7.4, 0, 8, x + 7.4, 5.9, 37.8)], "y", 3, (x, 3, 40), 3.0 + i * 0.4) for i, x in ((1, -29), (3, -3), (5, 23))]}
SHIPS["warhammer"] = {
    "bellows": [dict(cut=[(-29, -51, 34, 29, 23, 42)], pv=(0, 22, 34), drive="loop", time=4.6, ord=0.2, keys=[[0.0], [0.45, -7], [0.55, -7], [1.0]])],
    "bell": [sway([(-26, -26, 1, 26, 26, 57.9)], "y", 11, (0, 0, 58), 2.8, only=["brass", "gold2", "umbra_black", "gunmetal", "fabric_oat"])],
}
SHIPS["bombard"] = {"wheel": [spin([("y", 0, 58, 0, 58, -12, 1.6)], "y", 13, (0, -2, 58), skip=["wood_warm2", "bark"])]}
SHIPS["poleaxe"] = {"mill": [dict(cut=[("y", 4, 38, 0, 31, -25.5, -18.8)], ink=[(3, -26, 48, 6, -18, 68, "gunmetal")], pv=(4, -22, 38), spin=[0, 0, 420], drive="work", time=1.0)]}
SHIPS["culverin"] = {"windmill": [spin([("y", 0, 46, 0, 42, -23, -19)], "y", 26, (0, -21, 46), skip=("umbra_black",))]}
SHIPS["nocturne"] = {"orrery": [dict(make=arm(R, s, c, hoop=c == "ochre"), pos=(R / 2.0, 0, z - 8), pv=(0, 0, z - 8), drive="loop", time=1.0, spin=[0, v, 0], ord=0.1 + z * 0.01,
                                     **({"fill": [(Z, 0, 0, 9.5, 76, 9, 46, "empty")] + [(Z, 0, 0, q[0] - 0.9, q[0] + 0.9, q[1] - 9, q[1] - 8, "brass") for q in PLANETS]} if R == 18 else {})) for R, z, s, c, v in PLANETS]}
SHIPS["cormorant"] = {"doves": [
    sway([(-9.6, -4, 38.8, 0, 4, 49)], Z, 32, (-6, 0, 39), 3.4, only=["ivory", "ochre"], ord=0.0), sway([(0.1, -4, 38.8, 9.6, 4, 49)], Z, 38, (6, 0, 39), 4.7, only=["ivory", "ochre"], ord=0.0)]}
SHIPS["sojourn"] = {"laundry": [dict(cut=[(-35, -18.5, 8, 1, -13.9, 42)], only=["ivory", "red2", "corv_navy"], pv=(-17, -15, 25), spin=[0, 0, 90], drive="loop", time=1.0, ord=-0.05)]}
SHIPS["albatross"] = {
    "fountain": [arc(k) for k in range(8)],
    "clock": [dict(cut=[(-0.9, -17, 83.6, 0.9, -13.0, 92.4)], only=["umbra_black"], pv=(0, -15, 84), spin=[0, 0, 6], drive="loop", time=1.0, ord=0.3),
              dict(cut=[(-7, -17, 82, 1.4, -13.0, 88)], only=["umbra_black"], pv=(0, -15, 84), spin=[0, 0, 0.5], drive="loop", time=1.0, ord=0.28)],
}
SHIPS["condor"] = {
    "projector": [dict(cut=[("x", y, 51, 0, 10.4, -4, 4)], ink=[(-5, y - 1, 53, 5, y + 1, 58, "ivory2")], pv=(0, y, 51), spin=[110, 0, 0], drive="loop", time=1.0) for y in (6, -16)],
    "popcorn": [dict(make=lambda: dot("ivory", 1.7), pos=(x, y, 38), pv=(x, y, 38), drive="loop", time=t, ord=0.1, keys=[[0.0], [0.25, 0, 0, 0, d, 0, 9], [0.45, 0, 0, 0, d * 2, 0, 0], [1.0, 0, 0, 0, d * 2, 0, 0]])
                for x, y, t, d in ((-8, -6, 0.9, 2), (0, -7, 1.3, -2), (7, -5, 1.1, 2), (-3, 2, 1.5, 1))],
}
SHIPS["seneschal"] = {"carousel": [pony(k) for k in range(8) if k != 6]}
SHIPS["palatine"] = {"lathe": [dict(cut=[("x", 0, 23, 0, 3.4, -50, 52)], ink=[(-50, -4, 22, 52, 0, 24, "ochre2")], pv=(0, 0, 23), spin=[900, 0, 0], drive="work", time=1.0)]}
SHIPS["paragon"] = {"mobile": [spin([(-70, -62, 43, 70, 62, 84)], Z, 7, (5, 4, 43))]}
SHIPS["stevedore"] = {"setter": [dict(cut=[("y", 46, 30, 0, 17, -30, -22.6)], pv=(46, -26, 30), spin=[0, 0, 70], drive="loop", time=1.0)]}
SHIPS["dray"] = {"trike": [dict(cut=[("y", 20, 9, 0, 9.4, -22, -18.6)], pv=(20, -20, 9), spin=[0, 0, 60], drive="loop", time=1.0, ord=0.2)]}
SHIPS["teamster"] = {"press": [dict(cut=[(-29, -15, 32, 29, 17, 51.9)], drive="loop", time=9.0, ord=-0.05, keys=[[0.0], [0.4], [0.6, 0, 0, 0, 0, 0, 9], [0.75, 0, 0, 0, 0, 0, 9], [0.95], [1.0]])]}
SHIPS["capstan"] = {"drum": [spin([(Z, 0, 0, 0, 72, 9.1, 62)], Z, 9, (0, 0, 9))]}
SHIPS["cauldron"] = {"pot": [q for x, y in ((-12, 6), (10, -4), (0, 14)) for q in steam(x, y, 46, 2)]}
SHIPS["leviathan"] = {
    "chairlift": [sway([("y", 17, 22, 0, 9, -17, -11)], "y", 9, (17, -14, 30), 3.2, ord=0.2)],
}
SHIPS["bastion"] = {"trebuchet": [dict(cut=[(-108, -10, 9.5, 56, 10, 72), (35, -17, 25, 67, 19, 62)], skip=["bark"], pv=(0, 0, 58), drive="loop", time=7.0, ord=0.1, keys=[[0.0], [0.5, 0, 0, 3.5], [1.0]])],
                    "gate": [dict(cut=[(-49, -5, 1, 49, 3, 60.8)], drive="near", time=1.6, snd="gate", ord=0.0, keys=[[0.0], [0.9, 0, 0, 0, 0, 0, 34], [1.0, 0, 0, 0, 0, 0, 32]], reach=[-60, -60, 60, 50])]}
SHIPS["derrick"] = {"horse": [dict(cut=[(-46, -20, 20, 52, 20, 66)], skip=["steel"], pv=(0, 0, 21), drive="loop", time=3.0, keys=[[0.0, 0, -10, -7], [0.25, 3, 8, 6], [0.5, 0, 22, -7], [0.75, -3, 4, 6], [1.0, 0, -10, -7]])]}
SHIPS["clydesdale"] = {
    "pump": [spin([("y", 32, 26, 0, 10, -5, 2.4)], "y", 45, (32, 0, 26), only=["red"], ord=0.2), gauge(-8, -12, 34, 5, 55, 4.0)],
    "sub": [spin([("x", 0, 30, 0, 20, -87, -81.6)], "x", 70, (-84, 0, 30))],
    "jelly": [bob([(x - s - 2, -14, z - 2 * s - 1, x + s + 2, 3.9, z + s)], 5, t, only=[c]) for x, z, s, c, t in ((-5, 58, 7, "neon_pink", 5.0), (6, 40, 6, "teal_glow_dim", 6.3), (-4, 26, 5, "ivory", 4.2))],
}
SHIPS["chamberlain"] = {"dock": [dict(cut=[(-20, 7, 42, -0, 21, 50)], only=["ivory", "lamp_white", "corv_gold"], drive="loop", pv=(-46, 14, 44), time=8.0, ord=0.3, keys=[[0.0], [0.3, 0, 9], [0.5, 0, 9], [0.8, 0, -6], [1.0]])]}
SHIPS["castellan"] = {
    "dial": [spin([(-1.4, 1, 17.5, 1.4, 15.4, 19)], Z, 6, (0, 1, 17), only=["umbra_black2"], ord=0.3), spin([(-8, -4, 18, 1, 1.9, 20)], Z, 0.5, (0, 1, 17), only=["umbra_black2"], ord=0.28)],
    "clocks": [sway([(-34.7, -5, 11, -29.3, 0.5, 28)], "y", 9, (-31.5, -2, 30), 1.6, only=["gold", "gold2"], ord=0.2),
               dict(cut=[(25, -6, 43, 29, -1.1, 46)], drive="loop", time=8.0, ord=0.2, only=["gold"], keys=[[0.0, 0, 0, 0, 0, -5], [0.7, 0, 0, 0, 0, -5], [0.74], [0.8, 0, 0, 0, 0, -3], [0.86], [0.92, 0, 0, 0, 0, -3], [0.97], [1.0, 0, 0, 0, 0, -5]])],
    "works": [spin([(Z, x, y, 0, r + 1, z0, z1)], Z, v, (x, y, z0), ord=0.02 * n, skip=["corv_navy", "gunmetal2", "red2", "gunmetal"]) for n, (x, y, r, z0, z1, v) in enumerate((
        (0, 0, 25, 3, 8.9, 5), (30, 14, 12, 2, 6.9, -10.4), (13, -31, 13, 5, 9.9, -9), (-28, -15, 11, 2, 7.9, -11), (-24, 24, 13, 6, 10.9, -9.4), (0, 0, 13, 9, 20, 9)))]
        + [dict(cut=[(-28, -6, 19.9, 28, 6, 31)], pv=(0, 0, 20), drive="loop", time=1.6, ord=0.3, keys=[[0.0, 0, 38], [0.5, 0, -38], [1.0, 0, 38]])],
}

# ------------------------------------------------------------ the others: spies, aliens, classics, long and wide ones

SHIPS["nightjar"] = {
    "booth": [turning(disc(7, ("umbra_black2", "war_gun2", c)), (x - 1, -5, 19), 200, ord=0.2) for x, c in ((-34, "neon_pink"), (30, "ochre"))],
    "drum": [spin([(Z, 0, 0, 16.5, 50.4, 3, 20)], Z, 10, (0, 0, 3), ord=0.05)],
}
SHIPS["blackcap"] = {"prints": [sway([(-62, -5, 18, 62, 2, 42)], "x", 3, (0, 0, 45), 4.2), ], "enlarger": [bob([(-15, 26, 24.9, 6, 45.9, 43)], 3, 7.0)]}
SHIPS["hawkmoth"] = {
    "moonlamp": [dict(cut=[(x - 7, y - 3, z - 4, x + 7, y + 2, z + 5)], only=[c, "ivory2"], pv=(0, 4, z), drive="loop", time=t, ord=0.3, keys=[[0.0], [0.5, 0, a, 0, 0, 0, 4], [1.0]])
                 for x, y, z, c, t, a in ((-17, -4, 35, "umbra_violet", 3.0, 26), (15, -8, 32, "bark", 2.4, -22), (3, -10, 42, "bark", 3.6, 30))],
    "pond": [dict(make=lambda: fish("orange"), pos=(16, 0, 4), pv=(2, 2, 4), drive="loop", time=1.0, spin=[0, -24, 0], ord=0.2, fill=[(-4, -1, 4, 8, 5, 6, "empty")])],
}
SHIPS["duskwing"] = {"line": [sway([(-46, -4, 24, 46, 4, 43)], "x", 4, (0, 1, 46), 4.4)], "fire": steam(8, 6, 16, 2)}


def fish(mat):
    m = model(14, 6, 3)
    m.ellipsoid((0, 0, 1), (5, 2, 1.3), mat)
    m.box(-7, -1.6, 0, -4, 1.6, 2, mat)
    return m


SHIPS["arbour"] = {"press": [dict(cut=[(-28.5, -7.5, 22, -1.5, 10.5, 25), (-17.4, -0.4, 25, -12.6, 4.4, 33.9), (-17.4, -0.4, 37, -12.6, 4.4, 39)], drive="loop", time=8.0, ord=0.0, keys=[[0.0], [0.35], [0.5, 0, 0, 0, 0, 0, -3], [0.7, 0, 0, 0, 0, 0, -3], [0.9], [1.0]])],
                   "vats": [dict(make=lambda c=c: dot(c, 1.6), pos=(x, y, 19), pv=(x, y, 19), drive="loop", time=t, ord=0.3, keys=[[0.0, 0, 0, 0, 0, 0, -2], [0.6, 0, 0, 0, 0, 0, 1], [1.0, 0, 0, 0, 0, 0, -2]]) for x, y, c, t in ((-20, 0, "th_lime", 2.0), (-12, 5, "th_lime", 2.7), (13, 4, "th_petal", 2.3), (20, -1, "th_petal", 3.1))]}
SHIPS["cantor"] = {"harp": [bell(-24 + i * 8, 20 - i * 1.7) for i in range(7)]}
SHIPS["chorale"] = {"heart": [
    spin([(-23.6, -23.6, 19, 23.6, 23.6, 65)], Z, 30, (0, 0, 19), only=["gold", "oru_lilac"], ord=0.05, skip=["gold2"])]}
SHIPS["merlin"] = {"perch": [sway([(-20, -20, 30.4, 11, 20, 56)], Z, 26, (-2, 0, 30), 6.0)]}
SHIPS["goshawk"] = {"still": steam(-22, 0, 44, 2) + [dict(make=lambda: dot("teal_glow_dim", 1), pos=(22, -16, 14), pv=(22, -16, 14), drive="loop", time=1.6, ord=0.4, keys=[[0.0, 0, 0, 0, 0, 0, -3.5], [0.6, 0, 0, 0, 0, 0, -3.5], [0.61, 0, 0, 0, 0, 0, -1], [1.0, 0, 0, 0, 0, 0, -6]])]}
SHIPS["mace"] = {"hammer": [dict(cut=[(-22.4, -7.4, 27, -5.6, 11.4, 36), (Z, -14, 2, 0, 5.4, 36, 49.9)], drive="loop", time=3.4, ord=-0.05, keys=[[0.0], [0.4], [0.72, 0, 0, 0, 0, 0, 11], [0.78, 0, 0, 0, 0, 0, 11], [0.84, 0, 0, 0, 0, 0, -2], [1.0]])]}
SHIPS["turbot"] = {
    "drive": [goes([(Z, 2, 2, 0, 6.4, 50, 58)], (0, 0, -4), 0.9, 0.0)],
    "smoker": steam(14, 6, 70, 3, "steel2"),
    "trap": [shut([(-33, 21.5, 3.1, 33, 37, 34), (29.4, -2, 1, 32.5, 21.5, 26)], "x", -72, (0, 22, 3), 0.9, snd="gate", sink=0.0, only=["hazard", "hdeck2", "steel"])],
}
SHIPS["sirocco"] = {"horn": [turning(disc(9.4, ("umbra_black2", "dark", "red2")), (-6, 0, 24), 200, ord=0.05)]}
SHIPS["scythe"] = {"scales": [sway([(-48, -14, 15, -4, 14, 56), (4, -14, 15, 48, 14, 58)], "y", 3, (0, 0, 49), 3.8)]}
SHIPS["katar"] = {"wheel": [spin([("y", 0, 40, 0, 33, -14, 5)], "y", 24, (0, 2, 40), skip=["gunmetal"])]}
SHIPS["glaive"] = {"chair": [dict(cut=[(-20, -20, 4.9, 20, 20, 50)], skip=["steel"], pv=(0, 0, 5), drive="near", time=0.9, keys=[[0.0, 0, 34], [0.9, 0, -4], [1.0]], reach=[-40, -60, 40, 40], but=8)]}
SHIPS["gyrfalcon"] = {"resurfacer": [sway([(-53, -10, 40, -34, 10, 43)], Z, 24, (-43, 0, 40), 5.0, only=["umbra_black"], ord=0.2)]}


def bee():
    m = model(4, 2, 2)
    m.box(-1, -1, 0, 0, 1, 1, "opt_yellow")
    m.box(0, -1, 0, 1, 1, 1, "dark")
    return m


SHIPS["pilgrim"] = {"tea": steam(0, 5, 17)}
SHIPS["kestrel"] = {"chair": steam(17, -20, 13, 2)}
SHIPS["talon"] = {"stool": [sway([(-9, -9, 10, 9, 9, 18)], Z, 70, (0, 0, 10), 8.0)]}
SHIPS["vesper"] = {"tea": steam(12, 2, 23), "bonsai": [sway([(-20, -12, 28, 20, 12, 46)], "y", 2, (-3, 0, 24), 6.0)]}
SHIPS["stiletto"] = {"rail": steam(-2, 24, 20, 2)}
SHIPS["badger"] = {"hive": [dict(make=bee, pos=(x + r, y, z), pv=(x, y, z), drive="loop", time=t, spin=[0, v, 0], ord=0.4, keys=[[0.0], [0.3, 0, 40, 0, 2, 0, 3], [0.7, 0, -30, 0, -2, 3, -2], [1.0]])
                                    for x, y, z, r, v, t in ((-4, 17, 28, 13, 95, 2.3), (0, -16, 32, 11, -120, 3.1), (4, 4, 26, 17, 80, 2.7), (-6, -24, 30, 8, 140, 1.9))]}
SHIPS["drover"] = {"oven": steam(-5, 10, 46, 3, "steel2")}
SHIPS["consul"] = {"bar": [sway([(Z, 1, -42, 0, 4.4, 19, 31)], "x", 12, (1, -42, 25), 0.5, drive="work", ord=0.2, reach=[-44, -70, 24, -14])]}
SHIPS["strix"] = {"game": steam(-27, 10, 20, 2)}
SHIPS["samara"] = {"study": [sway([(9, -9, 17, 23, 2.5, 31)], Z, 14, (18, -2, 17), 9.0, only=["th_copper", "th_eye"])], "nest": [sway([(-4, 15, 30, 6, 26, 40)], "y", 9, (0, 23, 38), 4.4, only=["th_petal", "th_bloom"])]}


# ------------------------------------------------------------ two pilots, a post office, a painter


def drawer(x0, x1, z0, z1, face, deep, t, mats):
    """A front that slides out with its box and what is in it."""
    def box():
        m = model(int(x1 - x0) - 2, deep + 2, int(z1 - z0))
        w, d = (x1 - x0) / 2.0 - 1, deep / 2.0
        m.box(-w, -d, 0, w, d, 1, "bark2")
        for x in (-w, w - 1):
            m.box(x, -d, 0, x + 1, d, 5, "bark2")
        m.box(-w, d - 1, 0, w, d, 5, "bark2")
        for i, c in enumerate(mats):
            u = -w + 2 + i * (2 * w - 3) / len(mats)
            m.box(u, -d + 1, 1, u + 4, d - 2, 3 + i % 2 * 2, c)
        return m
    out = [[0.0], [1.0, 0, 0, 0, 0, deep - 2]]
    k = dict(keys=out, drive="near", time=t, reach=[x0 - 4, face - 44, x1 + 4, face + 4])
    return [dict(cut=[(x0, face - 1, z0, x1, face + 2, z1)], fill=[(x0 + 1, face + 2, z0 + 1, x1 - 1, face + 2 + deep, z1 - 1, "empty")], ord=0.2, snd="drawer", **k),
            dict(make=box, pos=((x0 + x1) / 2.0, face + 2 + deep / 2.0, z0 + 1), ord=0.15, **k)]


SHIPS["gemini"] = {
    # hers: everything has its drawer, and the convoy sails along the shelf by clockwork
    "tidy": [goes([(-30, -8, 29, 30, 4.9, 38)], (6, 0, 0), 14.0, 0.06, ord=0.2),
             dict(cut=[(14, -4, 17, 25, 5, 27)], pv=(22, 1, 17), time=0.7, drive="near", keys=[[0.0], [0.85, 0, -76], [1.0, 0, -70]], ord=0.2)]
    + drawer(-28, -1, 2, 12, -7, 10, 0.4, ("ivory2", "corv_gold", "ivory2", "teal2")) + drawer(1, 28, 2, 12, -7, 10, 0.5, ("fabric_oat", "blue2", "ivory2", "blue2")),
    # his: the tape machine, one reel fuller than the other, and supper
    "mess": [spin([(Z, x, 6, 0, 3.7, 18, 20)], Z, v, (x, 6, 18), ord=0.2) for x, v in ((-4, 80), (2, 110))] + steam(-18, 4, 25, 3),
}


def sorting():
    """The Halyard's sorter: across, up or down, letter in, and on to the next."""
    stops = ((1, 1), (4, 3), (2, 4), (0, 2), (3, 1), (1, 3))          # slot from the west, row from the bottom
    n = float(len(stops))
    over, lift, push = [], [], []
    for i in range(len(stops) + 1):
        col, row = stops[i % len(stops)]
        x, z = -11.5 + col * 6, 6 + row * 8 - 23
        for t in ((0.0, 0.5) if i < n else (0.0,)):                     # half the time there, half on the way
            over.append([(i + t) / n, 0, 0, 0, x])
            lift.append([(i + t) / n, 0, 0, 0, 0, 0, z])
        if i < n:
            push += [[i / n], [(i + 0.2) / n, 0, 0, 0, 0, -4], [(i + 0.3) / n, 0, 0, 0, 0, -4], [(i + 0.48) / n]]
    k = dict(drive="loop", time=15.0)
    return [dict(cut=[(-1, 32, 5, 1, 34, 21.9), (-1, 32, 27.1, 1, 34, 46)], pv=(0, 33, 5), keys=over, ord=0.2, **k),
            dict(cut=[(-3, 30, 22, 3, 34, 24), (-3, 32, 24, 3, 34, 27)], pv=(0, 32, 22), keys=lift, on=0, ord=0.25, **k),
            dict(cut=[(-2, 30, 24, 2, 32, 28)], pv=(0, 31, 24), keys=push + [[1.0]], on=1, ord=0.3, **k)]


SHIPS["halyard"] = {
    "holes": sorting() + [dict(cut=[(1, 2, 15, 9, 10, 19.5)], drive="loop", time=6.0, ord=0.2,
                               keys=[[0.0], [0.4], [0.46, 0, 0, 0, 0, 0, -1.6], [0.52, 0, 0, 0, 0, 0, -0.6], [0.58, 0, 0, 0, 0, 0, -1.2], [0.9, 0, 0, 0, 0, 0, -1.2], [1.0]])],
}


def house(x, z, things):
    """One of the two real houses: the shield is a door, and keeps something."""
    back = [(x - 5, 8, z - 5, x + 5, 9.9, z + 6, "dark"), (x - 5, 8, z, x + 5, 9.9, z + 1, "bark2")]
    back += [(x - 4 + i * 3, 8, z - 5 + (i % 2) * 6, x - 2 + i * 3, 9.9, z - 2 + (i % 2) * 6, c) for i, c in enumerate(things)]
    p = shut([(x - 7.4, 4.9, z - 10, x + 7.4, 8, z + 8.6)], Z, 0, (x - 6.5, 7, z - 10), 0.6, snd="cupboard", ord=0.3, fill=back)
    p["keys"] = [[0.0], [0.85, 0, -112], [1.0, 0, -104]]
    return p


SHIPS["buckler"] = {
    "shields": [house(-17, 42, ("gold", "ivory", "gold")), house(17, 18, ("ivory2", "red2", "gold"))],
    # the arm draws the chevron down its right side; its elbow does most of it
    "easel": [dict(cut=[(6, -3, 21.1, 17, 2, 43)], skip=["steel2"], pv=(8, -1, 21), drive="loop", time=7.0, ord=0.25, keys=[[0.0, 0, 0, -5], [0.45, 0, 0, 5], [0.6, 0, 0, 5], [1.0, 0, 0, -5]]),
              dict(cut=[(-7, -4, 29, 14, 0.9, 42)], pv=(13, -2, 40), on=0, drive="loop", time=7.0, ord=0.3, keys=[[0.0, 0, 0, 9], [0.45, 0, 0, -9], [0.6, 0, 0, -9], [1.0, 0, 0, 9]])]
    + [spin([(x - 1, y - 1.5, 17.7, x + 2.6, y + 1.5, 26)], Z, v, (x, y, 17), ord=0.2) for x, y, v in ((25.6, 11, 160), (31.2, 17, -130))],
}
