"""Galaxy at Large: ARMOURY kit (stations/armoury_wall.gd). The hall of
armour in your base and the gun wall and suit pods aboard your ship: black
glass, white trim and cold cyan light, every gun in its own lit bay and
every suit standing in its own pod.

Run from the repo root:
    python3 art/voxel/pipeline/armoury.py [names...] [--fast]

Same grid and axes as interior.py: a floor tile is 16x16 voxels, x = east,
+y voxel = NORTH, z = up; the camera sees top faces and SOUTH (-y) faces.

vx_arm_wall     gun wall against a north wall, 32 wide like the old weapon
                wall: four recessed bays outlined in light, a cradle at the
                foot of each, white pilasters and a lit header. The game
                hangs a gun model (vx_int_gun_*) in front of each bay at
                x = -12, -4, 4, 12 voxels.
vx_arm_pod      suit pod, one deck tile: a lit base ring, a curved black
                glass back with light ribs, a half canopy over the back and
                the gantry that holds the suit. Centred on the character
                layer box, so the game stands vx_chr_legs/torso/helmet layers
                in it, lifted onto the base (POD_LIFT voxels).
vx_arm_plinth   holo plinth for the middle of the hall: the game turns a
                hologram of your drawn gun above it.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_int as KI  # noqa: E402
import kit_lm as KL  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M
BAYS = (-12, -4, 4, 12)
POD_LIFT = 2


def build_wall():
    """Gun wall: black glass back, four lit bays, white pilasters, a header
    with a light line and a plinth along the deck."""
    m = V.Model(32, 6, 26)
    L = KL.Lights()
    m.box(-16, 0, 0, 16, 3, 26, "umbra_black")                 # the back slab
    m.box(-16, -3, 0, 16, 0, 2, "gunmetal")                    # plinth
    KI.face_cells(m, -16, 16, 1, 2, "cyan_dim")                # its light line
    m.paint_top(K.rect_mask(m, -16, -3, 16, 0), "gunmetal2")
    # slim pilasters between and round the bays, each with a light line
    for x0, x1 in ((-16, -15.5), (-8.5, -7.5), (-0.5, 0.5), (7.5, 8.5), (15.5, 16)):
        m.box(x0, -2, 2, x1, 0, 21, "steel2")
        m.paint_top(K.rect_mask(m, x0, -2, x1, 0), "helix_white2")
    for cx in (-8, 0, 8):
        KI.face_cells(m, cx - 0.4, cx + 0.4, 4, 19, "cyan_dim", j=1)
    # header: white band, a cyan line, a dark cap
    m.box(-16, -2, 21, 16, 0, 26, "helix_white")
    KI.face_cells(m, -16, 16, 22, 23, "cyan", j=1)
    m.box(-16, -1, 25, 16, 3, 26, "gunmetal2")
    m.paint_top(K.rect_mask(m, -16, -2, 16, 3), "gunmetal2")
    # the cap seen from above (ship decks look nearly straight down): a white
    # front rim and a light over each bay
    m.paint_top(K.rect_mask(m, -16, -2, 16, -1), "helix_white")
    for cx in BAYS:
        m.paint_top(K.rect_mask(m, cx - 2.5, 0, cx + 2.5, 1), "cyan")
    for cx in BAYS:
        x0, x1 = cx - 3.5, cx + 3.5
        # the recess: dark glass, outlined in light
        KI.face_cells(m, x0 + 0.5, x1 - 0.5, 2, 21, "umbra_black2", j=3)
        KI.face_cells(m, x0 + 0.5, x0 + 0.5, 3, 20, "cyan", j=3)
        KI.face_cells(m, x1 - 0.5, x1 - 0.5, 3, 20, "cyan", j=3)
        KI.face_cells(m, x0 + 0.5, x1 - 0.5, 19, 20, "lamp_white", j=3)
        # a faint grid in the glass
        for z in (8, 14):
            KI.face_cells(m, x0 + 1.5, x1 - 1.5, z, z + 1, "glass", j=3)
        # the cradle at the foot of the bay and its lip light
        m.box(x0, -2, 2, x1, 0, 3, "steel")
        KI.face_cells(m, x0 + 1.5, x1 - 1.5, 2, 3, "cyan_dim", j=1)
        # a status lamp in the header over each bay
        L.add(m, cx + 0.5, -1.5, 24, "lamp_white")
        L.add(m, cx - 0.5, 0.5, 19, "cyan")
    L.finish(m, beacon=False)
    return m


def build_pod():
    """Suit pod in one deck tile: base ring, curved glass back, ribs of
    light, a half canopy and the gantry that holds the suit."""
    m = V.Model(16, 16, 30)
    L = KL.Lights()
    x, y, z = m._grid()
    r = np.hypot(x, y)
    # base: a round plinth with a light ring, a white lip at the front
    m.fill((r < 7.8) & (z < POD_LIFT), "gunmetal2")
    m.paint_top(K.disc_mask(m, 0, 0, 7.8), "umbra_black")
    m.paint_top(K.disc_mask(m, 0, 0, 6.0, 7.0), "cyan")
    m.paint_top(K.disc_mask(m, 0, 0, 7.0, 7.8), "helix_white2")
    m.fill((r < 7.8) & (r >= 6.8) & (y < -2.0) & (z < 1), "helix_white")
    # the curved back: black glass round the north half, rising behind the
    # suit and wrapping its sides
    shell = (r >= 6.6) & (r < 8.0) & (y > 0.6) & (z >= POD_LIFT) & (z < 28)
    m.fill(shell, "umbra_black")
    ang = np.degrees(np.arctan2(y, x))
    for a, mat in ((25, "lamp_white"), (155, "lamp_white"), (60, "cyan"), (120, "cyan"), (90, "cyan_dim")):
        rib = shell & (np.abs(ang - a) < 5.5) & (r < 7.2) & (z >= POD_LIFT + 1) & (z < 27)
        m.fill(rib, mat)
    # a white band round the shell's foot and its top edge
    m.fill(shell & (z < POD_LIFT + 1), "helix_white2")
    m.fill(shell & (z >= 26), "helix_white")
    # half canopy over the back (the camera keeps a clear view of the helmet)
    m.fill((r < 8.0) & (y > 2.0) & (z >= 28) & (z < 30), "gunmetal2")
    m.fill((r < 8.0) & (r >= 7.0) & (y > 2.0) & (z >= 29) & (z < 30), "helix_white")
    m.fill((r < 5.6) & (r >= 4.6) & (y > 2.6) & (z >= 29) & (z < 30), "cyan")
    # the gantry: a spine off the back and shoulder clamps
    m.box(-1, 3, POD_LIFT, 1, 7, 22, "steel2")
    m.box(-5, 3, 17, 5, 5, 19, "steel")
    m.box(-5, 3, 17, -4, 4, 21, "gunmetal")
    m.box(4, 3, 17, 5, 4, 21, "gunmetal")
    m.box(-3, 3, 9, 3, 5, 10, "steel")
    L.add(m, 0.5, 2.5, 22, "cyan")
    L.add(m, 0.5, -7.2, 1, "cyan")
    L.finish(m, beacon=False)
    return m


def build_plinth():
    """Holo plinth: an octagonal step, a white collar and a glowing glass
    emitter the game projects a gun hologram from."""
    m = V.Model(14, 14, 10)
    L = KL.Lights()
    m.polygon(KI.octagon(0, 0, 7.4), 0, 2, "gunmetal2")
    m.polygon(KI.octagon(0, 0, 5.6), 2, 6, "helix_white2")
    m.polygon(KI.octagon(0, 0, 4.6), 6, 8, "umbra_black")
    m.paint_top(K.disc_mask(m, 0, 0, 3.6), "glass")
    m.paint_top(K.disc_mask(m, 0, 0, 3.0, 3.9), "cyan")
    KI.face_cells(m, -3, 3, 3, 4, "cyan_dim")
    m.paint_top(K.disc_mask(m, 0, 0, 6.2, 7.6), "helix_white")
    L.add(m, 0.5, 0.5, 7, "lamp_white")
    L.finish(m, beacon=False)
    return m


MODELS = {
    "vx_arm_wall": build_wall,
    "vx_arm_pod": build_pod,
    "vx_arm_plinth": build_plinth,
}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a if a in MODELS else "vx_arm_" + a for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        mdl = MODELS[n]()
        man = mdl.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (mdl.sx, mdl.sy, mdl.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
