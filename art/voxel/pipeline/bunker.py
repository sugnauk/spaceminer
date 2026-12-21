"""Galaxy at Large: BUNKER kit (stations/site_bunker.gd). The fortified
trench lines of a bunker contract: sandbagged gun nests covering the
approach trenches, the command bunker's armoured doors you blow with a
breach charge, the charge itself, the demolitions locker with spares and
the comms relay that calls up reinforcements until you cut it.

Run from the repo root:
    python3 art/voxel/pipeline/bunker.py [names...] [--fast]

Same grid and axes as interior.py: a floor tile is 16x16 voxels, x = east,
+y voxel = NORTH, z = up; the camera sees top faces and SOUTH (-y) faces.

vx_bk_nest          a sandbag horseshoe facing south (open at the back),
                    an ammo box and a pintle post for the gun
vx_bk_gun           the heavy gun on its pintle, faces +x: long barrel with
                    a cooling jacket, a gun shield, an ammo drum
vx_bk_gun_dead      the same knocked out: barrel drooping, shield torn,
                    scorched
vx_bk_door_ew       one tile of the command bunker's armoured door across a
                    north-south trench (16 wide): olive slab in a concrete
                    frame, rivets, a red lamp on top
vx_bk_door_ns       the same across an east-west trench (16 deep)
vx_bk_charge        a breach charge stuck to the floor at a door: a brick
                    of explosive, detonator, red lamp
vx_bk_relay         the comms relay: radio cabinets against a back wall, a
                    mast with crossbar aerials and a dish, red lamp on top
vx_bk_relay_cut     the same cut: aerials snapped, cabinets dark, cables
                    hanging
vx_bk_locker        a demolitions locker: olive chest, hazard band,
                    amber lamp
vx_bk_locker_open   the same opened and empty
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import kit_lm as KL  # noqa: E402
import kit_rough as KR  # noqa: E402
import voxlib as V  # noqa: E402

DOOR_H = 18


def _bag(m, x0, y0, z, x1, y1, mat):
    """One sandbag: a low rounded slab (corners shaved), 2 high."""
    m.box(x0, y0, z, x1, y1, z + 2, mat)
    for (x, y) in ((x0, y0), (x1 - 1, y0), (x0, y1 - 1), (x1 - 1, y1 - 1)):
        m.box(x, y, z + 1, x + 1, y + 1, z + 2, "empty")


def build_nest():
    """A horseshoe of sandbags three courses high round a pintle post: the
    wall faces south (the approach), the back is open to the trench."""
    m = V.Model(24, 20, 9)
    tones = ("ter_sand", "ochre2", "ter_path")
    for c in range(3):
        z = c * 2
        off = 2 if c % 2 else 0
        # the south wall
        for x in range(-11 + off, 10, 4):
            _bag(m, x, -9, z, min(x + 4, 11), -6, tones[(x // 4 + c) % 3])
        # the sides, running back north
        for y in range(-6 + off, 6, 4):
            _bag(m, -11, y, z, -8, min(y + 4, 8), tones[(y // 4 + c + 1) % 3])
            _bag(m, 8, y, z, 11, min(y + 4, 8), tones[(y // 4 + c + 2) % 3])
    m.box(-11, -9, 6, 11, -6, 7, "ochre2")             # the top course's seam
    # the post the gun sits on, and its floor plate
    m.box(-4, -4, 0, 4, 4, 1, "gunmetal2")
    m.box(-1, -1, 1, 1, 1, 7, "gunmetal")
    # an ammo box and spent casings at the back
    m.box(3, 3, 0, 7, 6, 3, "olive2")
    m.box(3, 3, 3, 7, 6, 4, "olive")
    m.box(4, 2, 1, 6, 3, 2, "stencil")
    for (x, y) in ((-5, 4), (-3, 5), (-6, 2)):
        m.box(x, y, 0, x + 1, y + 1, 1, "brass")
    return m


def build_gun(dead=False):
    """The heavy gun facing +x on its swivel: receiver, a long jacketed
    barrel, a curved gun shield, an ammo drum and grips at the back."""
    m = V.Model(26, 16, 11)
    body = "soot" if dead else "war_gun"
    m.box(-5, -2, 0, 4, 2, 4, body)                    # receiver
    m.box(-5, -2, 4, 3, 2, 5, "war_gun2")
    m.box(-8, -1, 1, -5, 1, 3, "gunmetal2")            # grips
    m.box(-9, -2, 1, -8, 2, 4, "gunmetal2")
    m.box(-2, 2, 0, 2, 6, 4, "olive" if not dead else "soot")   # ammo drum
    m.box(-2, 2, 4, 2, 6, 5, "olive2")
    if dead:
        # the barrel snapped and drooping, the shield torn half away
        m.box(4, -1, 0, 9, 1, 2, "soot")
        m.box(9, -1, 0, 12, 1, 1, "heat_blue")
        m.box(5, -7, 0, 6, -2, 5, "soot")
        m.box(5, 3, 0, 6, 5, 3, "rust_streak")
    else:
        m.box(4, -1, 1, 13, 1, 3, "gunmetal")          # cooling jacket
        for x in range(5, 13, 2):
            m.box(x, -1, 3, x + 1, 1, 4, "gunmetal2")  # jacket fins
        m.box(13, -1, 1, 17, 0, 2, "dark")             # bare barrel
        m.box(17, -1, 1, 18, 0, 2, "gunmetal2")        # muzzle
        # the shield: a plate across the front, a little taller each side
        m.box(4, -7, 0, 5, 7, 7, "olive")
        m.box(4, -7, 0, 5, -5, 8, "olive2")
        m.box(4, 5, 0, 5, 7, 8, "olive2")
        m.box(4, -1, 2, 5, 1, 4, "empty")              # the slot for the barrel
        m.box(4, -1, 2, 5, 1, 3, "gunmetal")
        m.box(4, -7, 6, 5, 7, 7, "hazard")
    return m


def build_door(along="x"):
    """One tile of the command bunker's door: an olive steel slab, rivet
    rows, a stencilled bar, set in a concrete frame with a red lamp."""
    if along == "x":
        m = V.Model(16, 8, DOOR_H + 2)
        x0, x1, y0, y1 = -8, 8, -4, 4
    else:
        m = V.Model(8, 16, DOOR_H + 2)
        x0, x1, y0, y1 = -4, 4, -8, 8
    L = KL.Lights()
    m.box(x0, y0, 0, x1, y1, DOOR_H, "ter_conc2")       # the frame
    if along == "x":
        m.box(x0 + 1, y0, 0, x1 - 1, y1 - 2, DOOR_H - 2, "olive2")
        m.box(x0 + 1, y0, 1, x1 - 1, y0 + 1, DOOR_H - 3, "olive")
        for z in (3, 9, 14):
            for x in range(x0 + 2, x1 - 1, 3):
                m.box(x, y0 - 1, z, x + 1, y0, z + 1, "steel")
        m.box(x0 + 2, y0 - 1, 6, x1 - 2, y0, 7, "stencil")
        m.box(-1, y0 - 1, 0, 0, y0, DOOR_H - 3, "war_gun2")    # the seam
        m.box(x0, y0, 0, x1, y0 + 1, 1, "hazard")
        L.add(m, 0.5, y0 + 0.5, DOOR_H, "lamp_red")
    else:
        m.box(x0, y0 + 1, 0, x1 - 2, y1 - 1, DOOR_H - 2, "olive2")
        for z in (3, 9, 14):
            for y in range(y0 + 2, y1 - 1, 3):
                m.box(x0 - 1, y, z, x0, y + 1, z + 1, "steel")
        m.box(x0, y0 + 1, 6, x1 - 2, y1 - 1, 7, "stencil")
        m.box(x0, y0, 0, x1, y0 + 1, 1, "hazard")
        L.add(m, 0.5, 0.5, DOOR_H, "lamp_red")
    # the top: concrete with a hazard band where the slab runs
    import numpy as np
    xs, ys = m.xy()
    band = ((np.floor(xs + ys) // 3) % 2 == 0)
    inside = _rect(m, x0 + 1, y0 + 1, x1 - 1, y1 - 1)
    m.paint_top(inside & band, "hazard")
    m.paint_top(inside & ~band, "hazard_k")
    L.finish(m, beacon=False)
    return m


def _rect(m, x0, y0, x1, y1):
    import numpy as np
    mask = np.zeros((m.sx, m.sy), dtype=bool)
    xs, ys = m.xy()
    mask[(xs >= x0) & (xs < x1) & (ys >= y0) & (ys < y1)] = True
    return mask


def build_charge():
    """A breach charge on the floor: a wrapped brick, detonator box, wire."""
    m = V.Model(12, 8, 5)
    L = KL.Lights()
    m.box(-4, -2, 0, 4, 2, 3, "ochre")
    m.box(-4, -1, 0, 4, 1, 3, "ochre2")
    m.box(-3, -3, 1, 3, -2, 2, "hazard_k")             # the wrap
    m.box(1, -1, 3, 4, 2, 4, "war_gun2")               # detonator
    m.box(-5, 0, 0, -4, 1, 1, "war_red")               # wire
    L.add(m, 2.5, -1.5, 4, "lamp_red")
    L.finish(m, beacon=False)
    return m


def build_relay(cut=False):
    """Radio cabinets against the back wall and a mast above them: crossbar
    aerials, a dish, a red lamp; cut, the aerials hang and the sets are dark."""
    m = V.Model(18, 10, 40)
    L = KL.Lights()
    m.box(-8, 0, 0, 8, 4, 2, "gunmetal2")              # plinth
    m.box(-8, 0, 2, -1, 4, 13, "olive2")               # two radio cabinets
    m.box(0, 0, 2, 8, 4, 11, "olive2")
    m.box(-7, -1, 4, -2, 0, 11, "dark")
    m.box(1, -1, 4, 7, 0, 9, "dark")
    if cut:
        m.box(-6, -2, 5, -4, -1, 7, "soot")
        m.box(2, -2, 3, 5, -1, 5, "soot")
        for (x, z) in ((-3, 3), (4, 2)):
            m.box(x, -2, 0, x + 1, -1, z, "war_red")   # cables hanging loose
    else:
        for z in (5, 7, 9):
            for x in range(-6, -2, 2):
                L.add(m, x + 0.5, -1.5, z, "lamp_green" if z == 9 else "lamp_amber")
        m.box(2, -2, 5, 6, -1, 8, "green_glow_dim")    # the set's dial
        L.add(m, 6.5, -1.5, 9, "lamp_red")
    # the mast
    top = 26 if cut else 37
    m.box(-1, 1, 13, 1, 3, top, "steel2")
    m.box(-2, 1, 13, 2, 3, 14, "gunmetal")
    for z in (20, 27, 33):
        if z >= top:
            continue
        m.box(-6, 1, z, 6, 2, z + 1, "steel")          # crossbar aerials
        m.box(-6, 1, z + 1, -5, 2, z + 3, "steel2")
        m.box(5, 1, z + 1, 6, 2, z + 3, "steel2")
    if cut:
        m.box(1, 0, 18, 6, 1, 19, "steel2")            # an aerial snapped and hanging
        m.box(6, 0, 12, 7, 1, 19, "steel2")
    else:
        m.box(2, -1, 22, 7, 0, 27, "white2")           # the dish
        m.box(3, -2, 23, 6, -1, 26, "white")
        m.box(4, -3, 24, 5, -2, 25, "gunmetal")
        L.add(m, 0.5, 2.5, top, "lamp_red")
    L.finish(m, beacon=not cut)
    return m


def build_locker(open_=False):
    """A demolitions chest: olive with a hazard band, a stencilled charge
    sign and an amber lamp; open, the lid up and the trays empty."""
    m = V.Model(16, 10, 14)
    L = KL.Lights()
    m.box(-7, -3, 0, 7, 4, 7, "olive2")
    m.box(-7, -4, 1, 7, -3, 6, "olive")
    m.box(-7, -4, 3, 7, -3, 4, "hazard")
    m.box(-2, -5, 4, 2, -4, 6, "stencil")
    m.box(-8, -1, 2, -7, 2, 5, "gunmetal")             # handles
    m.box(7, -1, 2, 8, 2, 5, "gunmetal")
    if open_:
        m.box(-6, -2, 5, 6, 3, 7, "dark")              # empty trays
        m.box(-7, 3, 7, 7, 5, 14, "olive")             # the lid up
        m.box(-6, 3, 8, 6, 4, 13, "olive2")
    else:
        m.box(-7, -3, 7, 7, 4, 8, "olive")
        m.box(-7, -3, 8, 7, -2, 9, "olive2")
        L.add(m, 5.5, -3.5, 8, "lamp_amber")
    L.finish(m, beacon=False)
    return m


MODELS = {
    "vx_bk_nest": KR.finished(build_nest, seed=601, dapple=0.25, nick=0.04, shade=0.45),
    "vx_bk_gun": KR.finished(lambda: build_gun(False), seed=602, dapple=0.12, nick=0.03, shade=0.4),
    "vx_bk_gun_dead": KR.finished(lambda: build_gun(True), seed=602, dapple=0.25, nick=0.08, shade=0.4),
    "vx_bk_door_ew": KR.finished(lambda: build_door("x"), seed=603, dapple=0.15, nick=0.04, shade=0.4),
    "vx_bk_door_ns": KR.finished(lambda: build_door("y"), seed=604, dapple=0.15, nick=0.04, shade=0.4),
    "vx_bk_charge": KR.finished(build_charge, seed=605, dapple=0.08, nick=0.0, shade=0.3),
    "vx_bk_relay": KR.finished(lambda: build_relay(False), seed=606, dapple=0.12, nick=0.03, shade=0.4),
    "vx_bk_relay_cut": KR.finished(lambda: build_relay(True), seed=606, dapple=0.2, nick=0.06, shade=0.4),
    "vx_bk_locker": KR.finished(lambda: build_locker(False), seed=607, dapple=0.12, nick=0.03, shade=0.4),
    "vx_bk_locker_open": KR.finished(lambda: build_locker(True), seed=607, dapple=0.12, nick=0.03, shade=0.4),
}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a if a in MODELS else "vx_bk_" + a for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
