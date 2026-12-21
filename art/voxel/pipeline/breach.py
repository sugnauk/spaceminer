"""Galaxy at Large: SHIP BREACHING kit (stations/site_breach.gd). What a
boarded ship's crew seal against you and what you do about it: the pressure
doors on every bulkhead hatch, the same door once you've cut through it, the
emergency vent panel beside it, and the hole a vented section leaves in the
hull.

Run from the repo root:
    python3 art/voxel/pipeline/breach.py [names...] [--fast]

Same grid and axes as interior.py: a floor tile is 16x16 voxels, x = east,
+y voxel = NORTH, z = up; the camera sees top faces and SOUTH (-y) faces.

vx_br_door      one tile of a sealed pressure door across the hatch (16
                wide): a thick slab in a heavy frame, locking bars, hazard
                chevrons on top and a red lock lamp
vx_br_door_cut  the same after the torch: the frame with the slab gone, a
                glowing cut line round the hole and the cut-out lying in it
vx_br_vent      emergency vent panel against the bulkhead: a red pull
                handle behind a hazard-striped guard, a warning lamp
vx_br_strut     a hull frame stanchion standing in a big hold or bay: a
                boxed column on a bolted foot, a hazard band, a bracket
                where the deck beam above meets it
vx_br_hole      a vented section's blown hull: torn plating bent outward
                round a black hole onto space (two tiles across, laid over
                the deck)
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import kit_lm as KL  # noqa: E402
import kit_rough as KR  # noqa: E402
import voxlib as V  # noqa: E402

DOOR_H = 20


def _frame(m):
    """The hatch frame both door models share: posts and a lintel."""
    m.box(-8, -3, 0, -6, 3, DOOR_H + 2, "gunmetal2")
    m.box(6, -3, 0, 8, 3, DOOR_H + 2, "gunmetal2")
    m.box(-8, -3, DOOR_H, 8, 3, DOOR_H + 2, "gunmetal")
    m.box(-8, -3, DOOR_H + 1, 8, -2, DOOR_H + 2, "hazard")


def build_door():
    """Sealed pressure door: a slab between the posts, two locking bars
    across its face, chevrons on top and a red lamp over the hatch."""
    m = V.Model(16, 6, DOOR_H + 3)
    L = KL.Lights()
    _frame(m)
    m.box(-6, -2, 0, 6, 2, DOOR_H, "war_gun")
    m.box(-6, -2, 0, 6, -1, DOOR_H, "war_gun2")
    for z in (5, 13):
        m.box(-6, -3, z, 6, -2, z + 2, "steel")         # locking bars
        m.box(-1, -3, z - 1, 1, -2, z + 3, "gunmetal2")  # their clamp
    m.box(-6, -3, 1, 6, -2, 3, "hazard")
    xs, ys = m.xy()
    band = ((np.floor(xs + ys) // 3) % 2 == 0)
    inside = (xs >= -6) & (xs < 6) & (ys >= -2) & (ys < 2)
    m.paint_top(inside & band, "hazard")
    m.paint_top(inside & ~band, "hazard_k")
    L.add(m, 0.5, -2.5, DOOR_H - 2, "lamp_red")
    L.finish(m, beacon=False)
    return m


def build_door_cut():
    """The door after the torch: the frame, a ragged rim of slab still in it
    with a hot cut line, and the cut-out lying on the deck in front."""
    m = V.Model(16, 14, DOOR_H + 3)
    _frame(m)
    rim = np.zeros((m.sx, m.sy), bool)
    xs, ys = m.xy()
    # the slab's ragged edges left in the frame
    for x in range(-6, 6):
        top = 2 + (x * 7) % 3
        m.box(x, -2, DOOR_H - top, x + 1, 2, DOOR_H, "war_gun2")
        side = 1 + (x * 5) % 2
        if x < -6 + side or x >= 6 - side:
            m.box(x, -2, 0, x + 1, 2, DOOR_H, "war_gun2")
    # the glowing cut line round the hole (south face)
    for x in range(-5, 5):
        m.box(x, -3, DOOR_H - 4 - (x * 7) % 3 + 1, x + 1, -2, DOOR_H - 3 - (x * 7) % 3 + 1, "molten")
    m.box(-5, -3, 1, -4, -2, DOOR_H - 4, "ember")
    m.box(4, -3, 1, 5, -2, DOOR_H - 4, "ember")
    # the cut-out slab lying on the deck just aft of the hatch
    m.box(-5, -7, 0, 5, -3, 2, "war_gun")
    m.box(-5, -7, 2, 5, -6, 3, "hazard")
    m.box(-4, -6, 2, 4, -4, 3, "war_gun2")
    del rim, xs, ys
    return m


def build_vent():
    """Emergency vent panel on the bulkhead: a box with a red pull handle
    behind a striped guard, a warning lamp and stencil bars."""
    m = V.Model(12, 6, 18)
    L = KL.Lights()
    m.box(-5, 0, 2, 5, 3, 16, "steel2")
    m.box(-5, -1, 2, 5, 0, 16, "gunmetal")
    m.box(-4, -2, 4, 4, -1, 13, "dark")
    for z in range(4, 13, 2):
        m.box(-4, -2, z, 4, -1, z + 1, "hazard")
    m.box(-1, -4, 7, 1, -1, 10, "red")                # the pull handle
    m.box(-2, -4, 9, 2, -3, 10, "red")
    m.box(-5, -1, 14, 5, 0, 16, "hazard_k")
    L.add(m, 0.5, -1.5, 15, "lamp_red")
    L.finish(m, beacon=False)
    return m


def build_hole():
    """Blown hull: a ring of torn deck plating bent up and outward round a
    black hole onto space, a star or two showing through."""
    m = V.Model(32, 32, 8)
    xs, ys = m.xy()
    r = np.hypot(xs + 0.5, ys + 0.5)
    ang = np.arctan2(ys + 0.5, xs + 0.5)
    ragged = 9.0 + 2.2 * np.sin(ang * 5.0) + 1.3 * np.sin(ang * 11.0 + 1.0)
    plate = (r >= ragged) & (r < ragged + 4.5)
    g = m.g
    for z in range(0, 2):
        g[:, :, z][plate] = V.M["war_gun2"]
    # the hole itself: black space over the deck it replaces, a star or two
    hole = r < ragged
    g[:, :, 1][hole] = V.M["umbra_black2"]
    stars = hole & (((xs * 13 + ys * 7) % 29) == 0)
    g[:, :, 1][stars] = V.M["lamp_white"]
    # petals bent up at the torn edge, taller where the plating split
    lip = (r >= ragged) & (r < ragged + 1.6)
    hgt = (2 + 3 * (0.5 + 0.5 * np.sin(ang * 7.0 + 0.6))).astype(int)
    for (x, y) in zip(*np.nonzero(lip)):
        g[x, y, 2:2 + hgt[x, y]] = V.M["steel2"]
        g[x, y, 1 + hgt[x, y]] = V.M["ember"] if (x + y) % 5 == 0 else V.M["gunmetal"]
    # scorched plating further out
    scorch = (r >= ragged + 1.6) & (r < ragged + 4.5) & (((xs * 3 + ys * 7) % 4) == 0)
    m.paint_top(scorch, "dark")
    return m


def build_strut():
    """Hull frame stanchion: a boxed steel column on a bolted foot plate,
    a hazard band at knee height and a bracket at the top."""
    m = V.Model(10, 10, 24)
    m.box(-4, -4, 0, 4, 4, 2, "gunmetal2")
    for (x, y) in ((-4, -4), (3, -4), (-4, 3), (3, 3)):
        m.box(x, y, 2, x + 1, y + 1, 3, "steel")
    m.box(-2, -2, 2, 2, 2, 22, "war_gun")
    m.box(-2, -3, 2, 2, -2, 22, "war_gun2")
    m.box(-2, -3, 6, 2, 2, 9, "hazard")
    m.box(-3, -3, 20, 3, 3, 24, "gunmetal")
    m.box(-4, -1, 18, 4, 1, 21, "gunmetal2")
    return m


MODELS = {
    "vx_br_door": KR.finished(build_door, seed=601, dapple=0.12, nick=0.03, shade=0.4),
    "vx_br_door_cut": KR.finished(build_door_cut, seed=602, dapple=0.12, nick=0.04, shade=0.4),
    "vx_br_vent": KR.finished(build_vent, seed=603, dapple=0.12, nick=0.03, shade=0.4),
    "vx_br_strut": KR.finished(build_strut, seed=605, dapple=0.12, nick=0.04, shade=0.4),
    "vx_br_hole": KR.finished(build_hole, seed=604, dapple=0.1, nick=0.05, shade=0.4),
}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a if a in MODELS else "vx_br_" + a for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
