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
vx_arm_wall_0..3  the same wall with that many bays, spread to fill it, so a
                wall never shows a place with nothing in it (BAY_SETS: keep
                in step with armoury_wall.gd BAY_SETS). 0 is a closed cabinet.
vx_arm_feature  the named guns' panel in the middle of the hall: a lit board in
                a brass frame under picture lamps, 46 wide
vx_arm_crest    what hangs on that board before you have a named gun
vx_arm_named_<gun>  a boss's gun lying flat, muzzle to the right, over a brass
                plate with its name (NAMED: keep in step with bosses.gd TABLE)
vx_arm_rare     the raised plinth a boss's armour stands on (RARE_LIFT voxels)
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

import finer  # noqa: E402
import guns as GU  # noqa: E402
import kit_int as KI  # noqa: E402
import kit_lm as KL  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M
BAYS = (-12, -4, 4, 12)
BAY_SETS = {0: (), 1: (0,), 2: (-7, 7), 3: (-10, 0, 10), 4: BAYS}
POD_LIFT = 2
RARE_LIFT = 6
NAMED = {"leech": "LEECH", "arc9": "ARC-9", "scatterhawk": "SCATTERHAWK", "caromel": "CAROMEL", "energy": "VOIDCASTER", "lastrites": "LAST RITES", "turncoat": "TURNCOAT", "hushmoney": "HUSH MONEY",
         "clearday": "CLEAR DAY", "firefly": "FIREFLY", "bitterroot": "BITTERROOT", "lullaby": "LULLABY"}


def build_wall(n=4):
    """Gun wall: black glass back, n lit bays, white pilasters, a header with
    a light line and a plinth along the deck. n 0: two closed doors."""
    m = V.Model(32, 6, 26)
    L = KL.Lights()
    bays = BAY_SETS[n]
    half = 3.5 if n > 2 else 4.5
    m.box(-16, 0, 0, 16, 3, 26, "umbra_black")                 # the back slab
    m.box(-16, -3, 0, 16, 0, 2, "gunmetal")                    # plinth
    KI.face_cells(m, -16, 16, 1, 2, "cyan_dim")                # its light line
    m.paint_top(K.rect_mask(m, -16, -3, 16, 0), "gunmetal2")
    # slim pilasters between and round the bays, each with a light line
    if n == 4:
        posts = [(-16, -15.5), (-8.5, -7.5), (-0.5, 0.5), (7.5, 8.5), (15.5, 16)]
    else:
        mids = [(p + q) / 2 for p, q in zip(bays, bays[1:])]
        posts = [(-16, -15), (15, 16)] + [(c - 1, c + 1) for c in mids]
        # white panels fill what the bays leave
        edges = [-15] + [e for c in bays for e in (c - half, c + half)] + [15]
        for x0, x1 in zip(edges[::2], edges[1::2]):
            if x1 - x0 >= 1:
                m.box(x0, -1, 3, x1, 0, 20, "helix_white2" if n else "steel2")
    for x0, x1 in posts:
        m.box(x0, -2, 2, x1, 0, 21, "steel2")
        m.paint_top(K.rect_mask(m, x0, -2, x1, 0), "helix_white2")
    for x0, x1 in posts[1:4] if n == 4 else posts[2:]:
        KI.face_cells(m, (x0 + x1) / 2 - 0.4, (x0 + x1) / 2 + 0.4, 4, 19, "cyan_dim", j=1)
    # header: white band, a cyan line, a dark cap
    m.box(-16, -2, 21, 16, 0, 26, "helix_white")
    KI.face_cells(m, -16, 16, 22, 23, "cyan", j=1)
    m.box(-16, -1, 25, 16, 3, 26, "gunmetal2")
    m.paint_top(K.rect_mask(m, -16, -2, 16, 3), "gunmetal2")
    # the cap seen from above (ship decks look nearly straight down): a white
    # front rim and a light over each bay
    m.paint_top(K.rect_mask(m, -16, -2, 16, -1), "helix_white")
    for cx in bays:
        m.paint_top(K.rect_mask(m, cx - 2.5, 0, cx + 2.5, 1), "cyan")
        x0, x1 = cx - half, cx + half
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
    if n == 0:
        # a closed cabinet: ribbed doors that meet at a lit seam, two handles
        for z in range(5, 19, 3):
            KI.face_cells(m, -14, -2, z, z + 1, "gunmetal2", j=2)
            KI.face_cells(m, 2, 14, z, z + 1, "gunmetal2", j=2)
        KI.face_cells(m, -0.5, 0.5, 3, 20, "cyan_dim", j=2)
        for x0 in (-3, 2):
            m.box(x0, -2, 9, x0 + 1, -1, 14, "helix_white")
    L.finish(m, beacon=False)
    return m


FONT = {
    "A": "010101111101101", "B": "110101110101110", "C": "011100100100011", "D": "110101101101110", "E": "111100110100111",
    "F": "111100110100100", "G": "011100101101011", "H": "101101111101101", "I": "111010010010111", "J": "001001001101010",
    "K": "101101110101101", "L": "100100100100111", "M": "101111111101101", "N": "110101101101101", "O": "010101101101010",
    "P": "110101110100100", "Q": "010101101111011", "R": "110101110101101", "S": "011100010001110", "T": "111010010010010",
    "U": "101101101101111", "V": "101101101101010", "W": "101101111111101", "X": "101101010101101", "Y": "101101010010010",
    "Z": "111001010100111", "-": "000000111000000", " ": "000000000000000", "9": "111101111001001",
}


def build_named(key):
    """A boss's gun lying flat over a brass plate with its name on."""
    s, text = GU.GUNS[key](), NAMED[key]
    tw = len(text) * 4 - 1
    w = max(s.L, tw + 4) + 2
    w += w % 2
    m = V.Model(w, GU.GW + 1, s.H + 12)
    m.extra["fine"] = 0.5
    # the plate, its rim proud of it, the letters cut dark into it
    x0 = (w - tw - 4) // 2
    m.g[x0:x0 + tw + 4, 8:11, 0:9] = M["brass"]
    m.g[x0:x0 + tw + 4, 7, [0, 8]] = M["gold"]
    m.g[[x0, x0 + tw + 3], 7, 0:9] = M["gold"]
    for i, ch in enumerate(text):
        for c, on in enumerate(FONT[ch]):
            if on == "1":
                m.g[x0 + 2 + i * 4 + c % 3, 7:9, 6 - c // 3] = M["dark"]
    # the gun on two brass pegs
    gx = (w - s.L) // 2
    G = s.g[:s.L, ::-1, :s.H]
    box = m.g[gx:gx + s.L, 0:GU.GW, 11:11 + s.H]
    box[G != 0] = G[G != 0]
    for f in (0.28, 0.72):
        i = gx + int(s.L * f)
        low = np.nonzero(m.g[i, :, 11:].any(axis=0))[0]
        z = 11 + (int(low[0]) if len(low) else 0)
        m.g[i:i + 2, 3:11, z - 1] = M["brass"]
    return m


def build_feature():
    """The named guns' panel: a pale lit board in a brass frame, dark wood
    round it, three picture lamps leaning over the top."""
    m = finer.Model(46, 8, 38)
    fK = finer.K
    m.box(-23, 0, 0, 23, 4, 37, "umbra_black")
    m.block(-23, -3, 0, 23, 0, 3, "gunmetal", 0.5, "gunmetal2")       # the foot
    m.box(-22, -3.5, 1, 22, -3, 1.5, "lamp_amber")
    m.box(-22.5, -1, 3, 22.5, 0, 35, "wood_warm2")                    # dark wood
    for z in range(6, 35, 4):
        m.box(-22.5, -1, z, 22.5, -0.5, z + 0.5, "wood_warm")
    m.box(-20.5, -1.5, 4.5, 20.5, 0, 33.5, "brass")                    # the frame
    m.box(-20, -1.5, 5, 20, -1, 33, "gold2", only_solid=True)
    m.box(-19.5, -1.5, 5.5, 19.5, -0.5, 32.5, 0)
    m.box(-19.5, -0.5, 5.5, 19.5, 0, 32.5, "steel2", only_solid=True)  # the board
    m.box(-19.5, -0.5, 25, 19.5, 0, 32.5, "steel", only_solid=True)    # brighter under the lamps
    for sx in (-1, 1):                                                 # corner bosses
        for z in (5, 33):
            m.dot(sx * 20, -1.5, z, "gold", 0.8)
    m.block(-23, -2, 35, 23, 4, 38, "gunmetal2", 0.5, "gunmetal")      # the cornice
    m.box(-22, -2.5, 36, 22, -2, 36.5, "brass")
    m.paint_top(fK.rect_mask(m, -22, -1.5, 22, -0.5), "brass", 0.5)
    for x in (-13, 0, 13):                                             # picture lamps
        m.bar((x, -2, 36.5), (x, -3.5, 35), 0.5, "brass")
        m.box(x - 3, -4, 33.5, x + 3, -2.5, 35, "gold2")
        m.box(x - 2.5, -4, 33, x + 2.5, -2.5, 33.5, "lamp_white")
    return m


def build_crest():
    """A brass star in a ring: the board before any boss's gun hangs on it."""
    m = V.Model(52, 6, 44)
    m.extra["fine"] = 0.5
    x, y, z = np.broadcast_arrays(*m._grid())
    r, th = np.hypot(x, z - 22), np.arctan2(x, z - 22)
    m.g[(r < 20) & (r > 17.5) & (y > 0)] = M["brass"]
    m.g[(r < 18.6) & (r > 18) & (y > -1)] = M["gold"]
    for n, size, y0, mat in ((4, 17, -1, "gold"),):
        f = np.abs((th / (2 * np.pi / n)) % 1.0 - 0.5) * 2          # 1 on a ray, 0 between two
        m.g[(r < 3.5 + (size - 3.5) * f ** 2.5) & (y > y0)] = M[mat]
    m.g[(r < 4) & (y > -2)] = M["brass"]
    for sx in (-1, 1):                                              # a bar out to each side
        m.g[(sx * x > 20) & (sx * x < 25) & (np.abs(z - 22) < 1.5) & (y > 1)] = M["gold2"]
    return m


def build_rare():
    """The plinth a boss's armour stands on: two round steps in black stone
    with brass edges and a warm ring of light under the feet."""
    m = finer.Model(24, 24, RARE_LIFT)
    x, y, z = np.broadcast_arrays(*m._grid())
    r = np.hypot(x, y)
    m.fill((r < 11.8) & (z < 2.5), "umbra_black")
    m.fill((r < 11.8) & (r > 11) & (z > 1.5) & (z < 2.5), "brass")
    m.fill((r < 9.2) & (z >= 2.5), "gunmetal2")
    m.fill((r < 9.2) & (r > 8.4) & (z >= RARE_LIFT - 1), "gold")
    m.paint_top(finer.K.disc_mask(m, 0, 0, 8.2), "umbra_black2", 0.5)
    m.paint_top(finer.K.disc_mask(m, 0, 0, 7.0, 7.8), "lamp_amber", 0.5)
    m.fill((r < 9.4) & (r > 8.6) & (z > 3) & (z < 3.5), "lamp_amber")
    # a brass plate on the front step
    m.box(-4.5, -9.7, 3, 4.5, -8.4, 5, "brass")
    m.box(-3.5, -9.7, 3.5, 3.5, -9.2, 4.5, "gold2")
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
    "vx_arm_feature": build_feature,
    "vx_arm_crest": build_crest,
    "vx_arm_rare": build_rare,
}
for _n in range(4):
    MODELS["vx_arm_wall_%d" % _n] = lambda n=_n: build_wall(n)
for _k in NAMED:
    MODELS["vx_arm_named_" + _k] = lambda k=_k: build_named(k)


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
