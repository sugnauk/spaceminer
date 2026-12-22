"""Backpacks by style: one for each kind of armour (stealth, explorer,
scavenger, battle, beast), each in three sizes ("s", "m", "l").

suits.py builds them with the older packs as vx_chr_pack_<style>_<size>. Same
grid as pack() there: behind the torso (fine x -18..-6), the outside facing
-x. A slung gun lies flat over the outside, so what gives a pack its outline
sits at its edges, its top and its bottom, and nothing small stands out of
the middle of its back.

After changing one run suits.py for it, then cloth.py (nothing here sways
yet) and carry.py, which measures how far out a gun has to hang.
"""

import numpy as np

import suits as S

X, Y, Z = S.X, S.Y, S.Z
AY = np.abs(Y)
put, seg, rbox = S.put, S.seg, S.rbox

SIZES = "sml"


def bag(x, w, z0, z1, y=0.0, soft=2.6, taper=0.0, sag=0.0):
    """A filled bag: x (its outside) to the back, w to each side, soft edges.
    taper narrows it to the top (+) or the bottom (-), sag pushes the bulge
    down."""
    zc, h = (z0 + z1) / 2.0, (z1 - z0) / 2.0
    t = np.clip((Z - zc) / h, -1.0, 1.0)
    ww = w * (1.0 - taper * t * np.sign(taper) if taper < 0 else 1.0 - taper * (t + 1.0) / 2.0)
    if taper < 0:
        ww = w * (1.0 + taper * (1.0 - t) / 2.0)
    d = (-6.0 - x) * (1.0 - sag * np.clip(t, 0.0, 1.0))
    q = (np.abs(X + 6.0) / d) ** soft + (np.abs(Y - y) / ww) ** (soft + 1.4) + np.abs((Z - zc) / h) ** (soft + 1.4)
    return (q < 1.0) & (X < -5.0)


def skin(m, s, deep=1):
    """The outermost cells of s towards -x."""
    out = np.zeros_like(s)
    seen = np.zeros(s.shape[1:], bool)
    for i in range(s.shape[0]):
        now = s[i] & ~seen
        for k in range(deep):
            if i + k < s.shape[0]:
                out[i + k] |= now & s[i + k]
        seen |= s[i]
    return out


def stealth(m, n):
    """Close to the back and matt: three lapped plates coming to a point, one
    dim seam down the middle."""
    x, w, z0, z1 = ((-9.6, 5.5, 13, 27), (-10.8, 6.5, 11, 29), (-12.2, 7.5, 9, 31))[n]
    s = bag(x, w, z0, z1, soft=2.2, taper=-0.55)
    put(m, s, "umbra_black")
    step = (z1 - z0) / 3.0
    for i in range(3):                                              # each plate laps over the one below, cut to a V
        low = z0 + step * i + AY * 0.55
        put(m, s & (Z > low + 1) & (Z < low + step + 1), "gunmetal2")
        put(m, s & (Z > low) & (Z < low + 1.4), "umbra_black2")
        put(m, skin(m, s) & (Z > low + 1.4) & (Z < low + 2.4) & (AY > 1), "steel2")   # a worn lip, the only pale thing on it
        put(m, skin(m, s) & (AY < 1.0) & (Z > low + 2.4) & (Z < low + step - 0.5), "umbra_violet")
    for sg in (1, -1):                                              # blades of folded cloth down the sides
        for k in range(n + 1):
            seg(m, (-7.5, sg * (w - 0.5 - k * 0.4), z1 - 4 - k * 4), (-8.0, sg * (w - 2.0), z0 - 1 + k * 3.0), 1.0, "umbra_black")
    if n:                                                           # a rolled hood on top
        c = np.hypot(X + 8.2, Z - z1 + 0.5) < 1.7
        put(m, c & (AY < w - 1), "umbra_black")
        put(m, c & (AY > w - 2) & (AY < w - 1), "umbra_black2")
    if n == 2:                                                      # two flat pouches low at the sides
        for y in (-6.5, 6.5):
            put(m, bag(-10.5, 2.4, 12, 20, y=y), "gunmetal2")


def explorer(m, n):
    """A traveller's rucksack: canvas, a rolled top, a bedroll and rope."""
    x, w, z0, z1 = ((-11, 5.2, 13, 26), (-12.6, 6.2, 12, 28), (-14, 7.0, 11, 31))[n]
    s = bag(x, w, z0, z1, soft=3.0, sag=0.18)
    put(m, s, "fabric_oat")
    put(m, s & (Z < z0 + 4), "wood_warm2")                          # leather foot
    put(m, s & (Z > z0 + 4) & (Z < z0 + 5), "bark2")
    lid = bag(x - 0.8, w + 0.5, z1 - 6, z1 + 2, soft=2.6)
    put(m, lid, "fabric_sage")
    put(m, lid & (Z < z1 - 5 + 0.1), "atlas_green2")
    put(m, bag(x - 1.0, w - 2.0, z0 + 3, z1 - 8 if n else z1 - 6, soft=2.4), "fabric_oat2")   # front pocket
    for y in (-w + 1.8, w - 1.8):                                   # straps
        put(m, skin(m, (m.g != 0) & (X < -6)) & (np.abs(Y - y) < 0.6) & (Z > z0 + 2) & (Z < z1), "wood_warm2")
        put(m, skin(m, (m.g != 0) & (X < -6)) & (np.abs(Y - y) < 0.6) & (Z > z1 - 8) & (Z < z1 - 6), "brass")
    if n:                                                           # bedroll under the bag
        r = 2.0 + 0.4 * n
        S.roll(m, -9.5, z0 - r + 0.5, r, -w - 1.5, w + 1.5, "fabric_rust", "ivory2", "wood_warm2")
    # a coil of rope at the left hip, a canteen at the right
    for q in range(2 + n):
        ring = np.abs(np.hypot((Z - (z0 + 9)) / 1.45, X + 9.0) - 2.2) < 0.7
        put(m, ring & (np.abs(Y - (w + 0.6)) < 0.9), "fabric_oat2")
    put(m, np.abs(Y - (w + 0.6)) + np.abs(Z - z0 - 12) * 0.9 < 1.4, "wood_warm", only_solid=True)
    can = (np.hypot(X + 9.0, Y + w + 0.8) < 1.9) & (Z > z0 + 3) & (Z < z0 + 10)
    put(m, can, "steel2")
    put(m, can & (Z > z0 + 5) & (Z < z0 + 7), "fabric_sage")
    put(m, (np.hypot(X + 9.0, Y + w + 0.8) < 0.9) & (Z > z0 + 9) & (Z < z0 + 12), "steel")
    if n == 2:                                                      # map tubes standing at one side, a lantern at the other
        seg(m, (-9.0, 6.5, 20.0), (-8.5, 7.5, 38.0), 1.4, "ivory2")
        seg(m, (-8.5, 7.4, 36.5), (-8.5, 7.5, 38.0), 1.5, "wood_warm2")
        S.lantern(m, -9.0, -w - 1.5, z0 + 11)


def scavenger(m, n):
    """A bent pipe frame with whatever was worth taking lashed onto it: a
    patched tarp bundle hanging to one side, cable, a fuel can."""
    x, w, z0, z1 = ((-10.6, 5.0, 14, 25), (-12.4, 6.0, 12, 27), (-14.0, 7.0, 11, 29))[n]
    top = z1 + (2, 4, 6)[n]
    for y in (-w - 0.6, w + 0.6):                                   # the frame
        seg(m, (-7.0, y, z0 - 2), (-7.0, y, top - 3), 0.9, "rusty")
        seg(m, (-7.0, y, top - 3), (-7.0, y * 0.6, top), 0.9, "rusty")
        seg(m, (-7.0, y, z0 - 2), (x + 1.0, y * 0.9, z0 - 2), 0.9, "rusty")
    seg(m, (-7.0, -w * 0.6, top), (-7.0, w * 0.6, top), 0.9, "rusty")
    seg(m, (x + 1.0, -w * 0.9, z0 - 2), (x + 1.0, w * 0.9, z0 - 2), 0.9, "bare_metal")
    s = bag(x, w, z0 - 1, z1, y=0.6, soft=2.3, sag=0.35)            # the bundle, heavier at the bottom
    put(m, s, "olive")
    put(m, s & (Y - 0.25 * (Z - z0) > 0.5) , "olive2")
    put(m, s & (Y < -1.5) & (Z > z0 + 6 + 0.4 * Y) & (Z < z0 + 12), "rust2")   # patch
    lump = bag(x + 1.6, w * 0.62, z1 - 4, z1 + 3 + n, y=-1.6, soft=2.0)      # a second sack tied on top
    put(m, lump, "fabric_oat2")
    put(m, lump & (np.abs(Z - z1 - 1 - n * 0.4) < 0.7), "bark2")
    solid = (m.g != 0) & (X < -6)
    for k in (0.42, -0.42):                                         # rope lashed crosswise
        put(m, skin(m, solid) & (np.abs(Y - 0.6 - (Z - (z0 + z1) / 2) * k * 1.6) < 0.8), "wood_warm")
    # cable on a hook, left; a fuel can, right
    for r, c in ((3.0, "copper"), (1.8, "dark")):
        ring = np.abs(np.hypot((Z - z0 - 6) / 1.2, X + 8.5) - r) < 0.7
        put(m, ring & (np.abs(Y - w - 1.8) < 1.0), c)
    if n:
        rbox(m, -11, int(-w - 4), z0 - 1, -7, int(-w - 1), z0 + 8, "war_red2")
        m.box(-11, int(-w - 4), z0 + 2, -7, int(-w - 1), z0 + 3, "rusty", only_solid=True)
        m.box(-10, int(-w - 3), z0 + 8, -8, int(-w - 2), z0 + 10, "gunmetal2")
    if n == 2:                                                      # lengths of pipe and bar standing out of the top
        for y, z, c in ((3.0, 41, "bare_metal"), (5.0, 38, "rust"), (1.4, 36, "copper")):
            seg(m, (-9.0, y, 24.0), (-8.5, y + 1.5, z), 0.8, c)


def battle(m, n):
    """Armoured: big overlapping steel plates down the spine of a dark hard
    case, handles over the shoulders, exhausts under it."""
    x, w, z0, z1 = ((-10.4, 5.8, 13, 27), (-12.0, 6.8, 11, 29), (-13.6, 7.8, 9, 31))[n]
    zc, h = (z0 + z1) / 2.0, (z1 - z0) / 2.0
    over = np.maximum(np.abs(Z - zc) - h + 4.0, 0.0)
    s = (AY + over * 0.8 < w) & (np.abs(Z - zc) < h) & (X < -5)
    s &= -X - 6.0 + np.maximum(AY - w + 3.0, 0) * 0.8 + over * 0.7 < -6.0 - x
    put(m, s, "opt_iron2")
    put(m, skin(m, s) & (AY > w - 1.6) & (np.abs(Z - zc) < h - 4), "war_red2")        # a painted edge each side
    count = 2 + n
    step = (z1 - z0 - 3.0) / count
    for i in range(count):                                          # the plates: each a wide V with a bright lip, riveted
        low = z0 + 2.0 + i * step + AY * 0.5
        half = w - 2.2 + i * 0.35
        p = (X > x - 0.6) & (X < x + 2.6) & (AY < half) & (Z > low) & (Z < low + step - 0.6) & (AY + over * 0.8 < w)
        put(m, p, "steel2")
        put(m, p & (Z < low + 1), "radiator")
        put(m, p & (Z > low + step - 1.8), "war_gun2")
        put(m, skin(m, p) & (np.abs(AY - half + 1.5) < 0.5) & (Z > low + 1.6) & (Z < low + 2.6), "dark")
    for sg in (1, -1):
        seg(m, (-7.5, sg * (w - 2), z1 - 2), (-9.0, sg * (w - 0.5), z1 + 3 + n), 1.3, "steel2")       # handles
        seg(m, (-9.0, sg * (w - 0.5), z1 + 3 + n), (x + 1.0, sg * (w - 0.5), z1 - 2), 1.3, "radiator")
        pipe = np.hypot(X + 9.0 + n * 0.5, Y - sg * (w - 2.4))
        put(m, (pipe < 2.1) & (Z > z0 - 3) & (Z < z0 + 2), "gunmetal")
        put(m, (pipe < 2.1) & (Z > z0 - 3) & (Z < z0 - 2), "steel2")
        put(m, (pipe < 1.1) & (Z > z0 - 3.1) & (Z < z0 - 2), "ember")
    if n:                                                           # an aerial with a lamp at its foot
        y = int(w) - 2.5
        put(m, (np.hypot(X + 7.5, Y - y) < 0.8) & (Z > z1 - 2) & (Z < z1 + 11), "steel")
        m.box(-9, int(w) - 4, z1 - 1, -6, int(w) - 1, z1 + 2, "gunmetal2")
        m.box(-10, int(w) - 3, z1, -9, int(w) - 2, z1 + 1, "lamp_red")
    if n == 2:                                                      # an ammunition drum on the other side
        c = np.hypot(X + 9.5, Z - z0 - 7.0)
        put(m, (c < 3.6) & (Y < -w + 0.5) & (Y > -w - 3), "olive2")
        put(m, (c < 3.6) & (c > 2.6) & (Y < -w - 2) & (Y > -w - 3), "brass")
        put(m, (c < 1.0) & (Y < -w - 2) & (Y > -w - 4), "steel")


def beast(m, n):
    """A hide lashed shut inside a rib cage: a few heavy ribs wrap it from the
    spine outwards, a mane spills over the top, horns hold it from below."""
    x, w, z0, z1 = ((-10.4, 5.0, 13, 25), (-12.0, 6.0, 11, 27), (-13.6, 6.8, 9, 29))[n]
    s = bag(x + 1.0, w, z0, z1, soft=2.3, sag=0.1)
    put(m, s, "red_dark")
    put(m, s & (np.floor(Z + 1.2 * np.sin(Y * 1.1)) % 4 == 0), "bark2")
    hold = bag(x - 0.6, w + 1.2, z0 - 1, z1 + 1, soft=2.3, sag=0.1)
    shell = hold & ~bag(x + 1.4, w - 0.6, z0, z1, soft=2.3, sag=0.1)
    count = (2, 3, 3)[n]
    gap = (z1 - z0 - 2.0) / count
    for i in range(count):                                          # ribs: high at the spine, dropping round the sides
        d = Z - (z0 + 3.5 + i * gap) + AY * 0.8
        put(m, shell & (np.abs(d) < 1.05) & (AY > 0.9), "ivory2")
        put(m, shell & (d > 0) & (d < 1.05) & (AY > 0.9) & (AY < w * 0.8), "ivory")
    put(m, (AY < 1.1) & (X > x - 0.8) & (X < x + 2) & (Z > z0) & (Z < z1 - 1) & (np.floor(Z - z0) % 4 != 3), "ivory2")   # the spine
    put(m, (AY < 0.6) & (X > x - 1.6) & (X < x) & (Z > z0) & (Z < z1 - 2) & (np.floor(Z - z0) % 4 == 1), "ivory")
    fur = bag(x - 0.6, w + 2.4, z1 - 5, z1 + 3, soft=2.2)            # the mane, in locks of different length
    lock = (np.floor((Y + 20) / 1.6) * 7 % 5) * 0.8
    put(m, fur & (Z > z1 - 1.5 - lock), "wood_warm2")
    put(m, fur & (Z > z1 - 1.5 - lock) & (Z < z1 - 0.5 - lock), "fabric_oat2")
    put(m, fur & (Z > z1 + 1.0 - lock * 0.4), "bark2")
    for sg in (1, -1):                                              # horns closing round it from below, tips up and out
        pts = [(-8.5, sg * (w - 2.0), z0 - 0.5), (-10.0, sg * (w + 2.0), z0 + 0.5), (-10.5, sg * (w + 4.6), z0 + 5), (-9.5, sg * (w + 5.2), z0 + 10 + 2 * n)]
        for k in range(3):
            seg(m, pts[k], pts[k + 1], 1.9 - k * 0.5, ("bark2", "ivory2", "ivory")[k])
    if n == 2:                                                      # two long bones standing up at the edges
        for sg in (1, -1):
            seg(m, (-8.0, sg * 4.5, z1), (-9.0, sg * 8.5, z1 + 9), 1.1, "ivory2")
            seg(m, (-9.0, sg * 7.6, z1 + 7), (-9.0, sg * 8.5, z1 + 9), 1.1, "ivory")


def build(key):
    style, size = key.rsplit("_", 1)
    m = S._model()
    globals()[style](m, SIZES.index(size))
    return m
