"""The energy blades and shields that come with a full set of Relic armour, in
loose parts the game holds in your hands (godot/src/onfoot/arc_pairs.gd). A
pair a set, named for it:

    <set>_hilt            the sword's grip and what throws the light
    <set>_blade           the light itself
    <set>_cast            the shield's projector, on your left arm
    <set>_shield          the light of the shield, or its middle piece
    <set>_plate_0, _1     a loose plate of it: dark, and charged
    <set>_wall, _foot     the shield stood on the floor, and its base
    <set>_half            half a blade, for one that comes apart in the air
    <set>_arm, _fore      your arms, for poses no sleeve model has
    arc_0..2              what a cut leaves in the air, as it goes round

    python3 art/voxel/pipeline/arc_pairs.py [part ...]

Measures are fine voxels (half a world voxel): you stand about 45 tall. The
light is a hologram: its voxels are half that size again, and are painted with
the fire ramp only for how solid they are (EDGE to FAINT). The game gives the
colour, the see-through and the scan lines (voxel.gd put_limb() with an
energy() tint; `holo` in shaders/voxel.gdshader). Everything here uses the
shared colours, so it needs no palette book.
"""
from boss_kit import Model, limb, main, np

HOT, EDGE, LINE, WEB, FAINT = "fire_white", "fire_yellow", "fire_deep", "fire_red", "fire_dark"


def cells(l, w, h, at=(0, 0, 0), light=False):
    """A model l x w x h fine voxels and its grid, `at` the point in the
    middle of it."""
    k = 1.0 if light else 2.0
    m = Model(l / k, w / k, h / k)
    X, Y, Z = m._grid()
    m.soft = False
    return m, X * k + at[0], Y * k + at[1], Z * k - h / 2.0 + at[2]


def rim(on, n=1):
    """The cells of a flat shape that lie on its outline. A bent one stands
    across x, a blade lies across z: only the other two count."""
    flat = on.any(axis=0) if on.shape[0] < 20 else None
    if flat is not None:
        k = flat.copy()
        for ax in range(2):
            for s in (-1, 1):
                k &= np.roll(flat, s * n, axis=ax)
        return on & ~k
    keep = on.copy()
    for ax in range(2):
        for s in (-1, 1):
            r = np.roll(on, s * n, axis=ax)
            keep &= r
    return on & ~keep


def grip(m, x, r, wrap, band, end):
    on = (x > -6.5) & (x < 0.6) & (r < 1.3)
    m.fill(on, wrap)
    m.fill(on & (np.floor(x * 0.9) % 2 == 0), band)
    m.fill((x > -8) & (x < -6.2) & (r < 1.8), end)


def sheet(m, on, line, hot=None):
    """A flat piece of hologram: faint inside, drawn lines, a bright outline."""
    m.fill(on, FAINT)
    m.fill(on & line, LINE)
    m.fill(rim(on), EDGE)
    if hot is not None:
        m.fill(on & hot, HOT)


def blade_grid(l=26):
    return cells(l, 14, 2, (l / 2.0 - 1, 0, 0), True)


def thin(m):
    """Down to three cells: light has no body."""
    n = m.g.shape[2] // 2
    m.g[:, :, :n - 1] = 0
    m.g[:, :, n + 2:] = 0
    return m


def shield_grid(w, h):
    return cells(8, w, h, (0, 0, 0), True)


# ------------------------------------------------- Dread King: the tall one


def dread_blade():
    """An executioner's sword, its edges licking like fire."""
    m, x, y, z = blade_grid(26)
    a = np.abs(y)
    w = np.interp(x, (1, 4, 17, 23.5), (1.8, 2.6, 3.5, 0.1)) + 0.75 * np.maximum(0, np.sin(x * 1.05 + 0.6)) * np.interp(x, (1, 5, 22), (0, 1, 0.2))
    on = (x > 0.6) & (x < 23.4) & (a < w)
    sheet(m, on, (np.abs(a - w * 0.55) < 0.3) | (np.floor(x) % 4 == 0), (a < 0.3) & (x < 18) & (np.floor(x * 2) % 5 < 4))
    return m


def dread_hilt():
    m, x, y, z = cells(16, 16, 6, (-2, 0, 0))
    a = np.abs(y)
    c = 0.2 + 0.09 * np.maximum(a - 2, 0) ** 2                    # two horns for a guard
    g = (a < 6.4) & (np.abs(x - c) < np.interp(a, (0, 3, 6.4), (1.5, 1.2, 0.6))) & (np.abs(z) < 1.9)
    m.fill(g, "gunmetal2")
    m.fill(g & (a > 5.0), "ember")
    m.fill(g & (a < 1.0) & (x > 0.6), "red_glow")
    grip(m, x, np.hypot(y, z), "dark", "red_dark", "ivory2")
    return m


def dread_shield():
    """A door of light with a crown for a top edge."""
    m, x, y, z = shield_grid(24, 38)
    c = 2.6 * (1 - (y / 11) ** 2)
    a = np.abs(y)
    top = np.where(a < 3.2, 11.0, np.where((a > 9.0), 17.5, np.where((a > 5.0) & (a < 7.2), 15.0, 12.0)))
    on = (a < 11) & (z < top) & (z > -17 + np.maximum(a - 6, 0) * 1.1) & (np.abs(x - c) < 0.5)
    ribs = (np.abs(z % 6 - 3) < 0.5) | (np.abs(a - 5.5) < 0.3)
    horn = (np.abs(a - (1.6 + 0.28 * np.maximum(z - 1, 0) ** 1.2)) < 0.8) & (z > 0) & (z < 9)      # the mark: a horned skull
    skull = (np.hypot(y, (z + 0.5) * 0.85) < 3.2) & (z > -4) & ~((np.hypot(a - 1.3, z - 0.2) < 0.85) | ((a < 0.4) & (z < -2)))
    sheet(m, on, ribs, horn | skull)
    return m


def dread_wall():
    """The same shield stood on the floor: it opens out to a barricade, a tall
    middle and a wing folded back on either side, low enough to shoot over."""
    m, x, y, z = cells(18, 48, 40, (-3, 0, 0), True)
    a = np.abs(y)
    c = 2.5 - np.maximum(a - 11, 0) * 0.55
    crown = 15.0 - 5.0 * np.minimum(1, np.abs(a - 8.5) / 4.0)             # a point over each wing's hinge
    top = np.where(a < 11.5, np.maximum(crown, 9.0), 9.5 - (a - 11.5) * 0.35)
    on = (a < 22.5) & (z < top) & (z > -18.5) & (np.abs(x - c) < 0.6)
    ribs = (np.abs(z % 7 - 3.5) < 0.3) | (np.abs(a - 5.7) < 0.3) | (np.abs(a - 17) < 0.3)
    horn = (np.abs(a - (2.0 + 0.24 * np.maximum(z + 4, 0) ** 1.25)) < 0.9) & (z > -4) & (z < 6)
    skull = (np.hypot(y, (z + 6) * 0.85) < 4.0) & (z > -10.5) & ~((np.hypot(a - 1.6, z + 5) < 1.05) | ((a < 0.45) & (z < -7.5)))
    m.fill(on, FAINT)
    m.fill(on & ribs, LINE)
    m.fill(on & ((z > top - 0.8) | (a > 21.8) | (np.abs(a - 11.3) < 0.35)), EDGE)
    m.fill(on & (z < -17.5), HOT)                                        # hottest where it leaves the base
    m.fill(on & (horn | skull), HOT)
    return m


def dread_foot():
    """What it stands on: an iron sill in three lengths, clawed into the floor."""
    m, x, y, z = cells(24, 50, 8, (-2, 0, 0))
    a = np.abs(y)
    c = 2.5 - np.maximum(a - 11, 0) * 0.55
    sill = (a < 23.5) & (np.abs(x - c) < 1.9) & (z < 0.6)
    m.fill(sill, "gunmetal2")
    m.fill(sill & (np.abs(x - c) > 1.0) & (z > -0.5), "dark")
    m.fill(sill & (np.abs(x - c) < 0.8) & (z > -0.6), "red_glow")
    for q in (0.0, 11.3, 22.3):
        post = (np.abs(a - q) < 1.6) & (np.abs(x - c) < 2.8) & (z < 2.4)
        m.fill(post, "gunmetal2")
        m.fill(post & (z > 1.2), "ember")
        claw = (np.abs(a - q) < 1.0) & (np.abs(x - c) < 6.5) & (z < 0.4 - np.abs(x - c) * 0.5)
        m.fill(claw & (m.g == 0), "dark")
        m.fill(claw & (np.abs(x - c) > 5.2), "ivory2")
    return m


def dread_cast():
    m, x, y, z = cells(6, 10, 8, (-1.5, 0, 0))
    m.fill((np.abs(y) < 4) & (np.abs(z) < 2.4) & (np.abs(x + 1.4) < 1.2), "gunmetal2")
    m.fill((np.abs(np.abs(y) - 3.4) < 0.8) & (np.abs(z) < 3.2) & (np.abs(x + 1) < 1.5), "ember")
    m.fill((np.abs(y) < 1.6) & (np.abs(z) < 1.1) & (x > -0.8) & (x < 0.4), "red_glow")
    return m


# ------------------------------------------------- Mirage: the round one


def mirage_blade():
    """A long straight sword, not all of it here: its last third is splinters."""
    m, x, y, z = blade_grid(28)
    a = np.abs(y)
    w = np.interp(x, (1, 2.5, 18, 25), (1.2, 2.1, 1.8, 0))
    gap = (x > 13) & (((x - a * 0.8) % 3.4) < np.interp(x, (13, 25), (0.5, 1.2)))
    on = (x > 0.8) & (x < 25) & (a < np.maximum(w, 0.3)) & ~gap
    sheet(m, on, a < 0.3, (a < 0.3) & (x < 12))
    for px, py in ((15, 3.0), (18.5, -2.9), (21.5, 2.3), (9, -3.4), (6, 3.6)):      # and some that float beside it
        chip = np.abs(x - px) * 0.55 + np.abs(y - py) < 0.8
        m.fill(chip & (m.g == 0), EDGE)
    return m


def mirage_hilt():
    m, x, y, z = cells(16, 14, 6, (-2, 0, 0))
    a = np.abs(y)
    c = 0.8 + 0.10 * a ** 1.8
    g = (a < 5.2) & (np.abs(x - c) < np.interp(a, (0, 3, 5.2), (1.2, 0.9, 0.5))) & (np.abs(z) < 1.4)
    grip(m, x, np.hypot(y, z), "gunmetal2", "helix_white2", "helix_white")
    m.fill(g, "helix_white")
    m.fill(g & (x < c - 0.4), "helix_white2")
    m.fill((np.hypot(x - 0.6, y) < 1.2) & (np.abs(z) < 2.0), "helix_glow")
    return m


def mirage_shield():
    """Rings round a bright eye, the outer one in loose arcs."""
    m, x, y, z = shield_grid(28, 28)
    r, a = np.hypot(y, z), np.degrees(np.arctan2(z, y)) % 360
    c = 3.0 * (1 - (r / 13) ** 2)
    skin = np.abs(x - c) < 0.5
    disc = (r < 10.2) & skin
    ray = (np.abs((a + 15) % 30 - 15) * r / 57.3 < 0.3) & (r > 4.5)
    m.fill(disc, FAINT)
    m.fill(disc & ((np.abs(r - 7.2) < 0.3) | ray), LINE)
    m.fill(disc & (np.abs(r - 4.2) < 0.4), EDGE)
    m.fill(disc & (r > 9.5), EDGE)
    m.fill((np.abs(r - 12.2) < 0.75) & skin & (a % 60 > 9), EDGE)
    m.fill((np.abs(r - 12.2) < 0.75) & skin & (np.abs(a % 60 - 34) < 5), HOT)
    m.fill(disc & (r < 1.7), HOT)
    return m


def mirage_cast():
    m, x, y, z = cells(6, 8, 8, (-1.5, 0, 0))
    r = np.hypot(y, z)
    m.fill((r < 3.4) & (np.abs(x + 1.6) < 1.0), "helix_white")
    m.fill((r < 3.4) & (r > 2.3) & (np.abs(x + 1.2) < 1.2), "helix_white2")
    m.fill((r < 1.5) & (x > -1.6) & (x < 0.2), "helix_glow")
    return m


# ------------------------------------------------- Shade: the one that splits


def _sabre(x, y):
    v = y - (-0.024 * x * x + 0.20 * x) + 0.6
    lo, hi = -np.interp(x, (0, 13, 18, 24), (1.1, 1.2, 1.8, -1.2)), np.interp(x, (0, 13, 18, 24), (1.1, 1.2, 1.9, 1.0))
    return v, lo, hi


def shade_blade():
    """A thin curved sabre: two edges with the dark between them."""
    m, x, y, z = blade_grid(27)
    v, lo, hi = _sabre(x, y)
    on = (x > 0.8) & (x < 24) & (v > lo) & (v < np.maximum(hi, lo + 0.6))
    m.fill(on, FAINT)
    m.fill(on & (np.floor(x * 1.0 + v) % 3 == 0), LINE)
    m.fill(on & (v < lo + 0.6), EDGE)
    m.fill(on & (v > hi - 0.6), EDGE)
    m.fill(on & (v > hi - 0.6) & (x > 5) & (x < 21), HOT)
    return m


def shade_half():
    """One of the two it comes apart into: a sickle that spins."""
    m, x, y, z = cells(22, 22, 2, (0, 0, 0), True)
    r = np.hypot(x, y)
    on = (r < 9.5) & (np.hypot(x - 3.6, y - 1.4) > 8.0)
    sheet(m, on, np.floor(x + y) % 3 == 0, None)
    m.fill(rim(on) & (r > 8.7), HOT)
    return m


def shade_hilt():
    m, x, y, z = cells(16, 12, 6, (-2, 0, 0))
    moon = (np.hypot(x + 0.6, y) < 3.9) & (np.hypot(x - 1.6, y) > 3.3) & (np.abs(z) < 1.4)
    grip(m, x, np.hypot(y, z), "st_ink", "umbra_violet", "st_ink2")
    m.fill(moon, "st_ink2")
    m.fill(moon & (np.abs(y) > 2.4), "umbra_violet")
    m.fill((np.hypot(x, y) < 1.2) & (np.abs(z) < 1.9), "umbra_seam")
    return m


def shade_shield():
    """An eclipse: a dark disc, and the light that comes round its edge."""
    m, x, y, z = shield_grid(24, 24)
    r, a = np.hypot(y, z), np.arctan2(z, y)
    c = 1.8 * (1 - (r / 10) ** 2)
    skin = np.abs(x - c) < 0.5
    crown = 8.6 + 2.6 * np.maximum(0, np.sin(a * 9)) ** 3 * (0.6 + 0.4 * np.sin(a * 2 + 1))
    m.fill((r < 8) & skin, FAINT)
    m.fill((r < 8) & skin & (np.hypot(y - 2.4, z - 2.0) > 7.6), LINE)
    m.fill((r < crown) & (r > 7.6) & skin, EDGE)
    m.fill((np.abs(r - 8.0) < 0.5) & skin, HOT)
    m.fill((np.hypot(y - 5.8, z - 5.4) < 1.1) & skin, HOT)          # the last of the sun
    return m


def shade_cast():
    m, x, y, z = cells(6, 8, 8, (-1.5, 0, 0))
    r = np.hypot(y, z)
    m.fill((r < 3.0) & (np.abs(x + 1.6) < 1.0), "st_ink")
    m.fill((np.abs(r - 2.7) < 0.6) & (np.abs(x + 1.0) < 0.8), "umbra_violet")
    m.fill((r < 1.0) & (x > -1.6) & (x < 0.0), "umbra_seam")
    return m


# ------------------------------------------------- Mantis: the one in plates


def mantis_blade():
    """A scythe's forearm: hooked forward, teeth all down its inside."""
    m, x, y, z = blade_grid(26)
    v = y + 0.013 * (x - 4) ** 2 - 1.0
    w = np.interp(x, (1, 6, 17, 23), (1.0, 2.1, 1.7, 0.1))
    on = (x > 0.8) & (x < 23) & (np.abs(v) < np.maximum(w, 0.3))
    t = (x % 2.8) / 2.8
    teeth = (x > 3) & (x < 20.5) & (v < -w + 0.4) & (v > -w - 1.9 * t)
    sheet(m, on | teeth, (np.abs(v - 0.3) < 0.3) | ((np.floor(x) % 3 == 0) & (v > 0.3)), None)
    m.fill(teeth & (t > 0.7), HOT)
    return m


def mantis_hilt():
    m, x, y, z = cells(16, 12, 6, (-2, 0, 0))
    grip(m, x, np.hypot(y, z), "st_beetle", "ivory2", "st_acid")
    for s in (-1, 1):                                  # two claws for a guard
        c = 0.4 + 0.10 * (y * s) ** 2
        m.fill((y * s > 0.4) & (y * s < 4.6) & (np.abs(x - c) < np.interp(y * s, (0, 4.6), (1.4, 0.5))) & (np.abs(z) < 1.6), "st_beetle2")
        m.fill((y * s > 3.0) & (y * s < 4.6) & (np.abs(x - c) < np.interp(y * s, (0, 4.6), (1.4, 0.5))) & (np.abs(z) < 1.6), "st_acid")
    m.fill((np.hypot(x - 0.4, y) < 1.1) & (np.abs(z) < 1.9), "lamp_green")
    return m


def _plate(on, middle=False):
    m, x, y, z = cells(6, 12, 12, (0, 0, 0), True)
    h = np.maximum(np.abs(z), np.abs(y) * 0.866 + np.abs(z) * 0.5)
    c = 0.7 * (1 - (h / 5.0) ** 2)
    skin = np.abs(x - c) < 0.5
    m.fill((h < 4.9) & skin, WEB if on else FAINT)
    m.fill((np.abs(h - 2.6) < 0.3) & skin, EDGE if on else LINE)
    m.fill((h < 4.9) & (h > 4.2) & skin, HOT if on else EDGE)
    if on or middle:
        m.fill((h < 1.3) & skin, HOT)
    return m


def mantis_cast():
    m, x, y, z = cells(6, 8, 8, (-1.5, 0, 0))
    h = np.maximum(np.abs(z), np.abs(y) * 0.866 + np.abs(z) * 0.5)
    m.fill((h < 3.2) & (np.abs(x + 1.6) < 1.0), "st_beetle2")
    m.fill((h < 3.2) & (h > 2.3) & (np.abs(x + 1.0) < 0.9), "st_acid")
    m.fill((h < 1.1) & (x > -1.6) & (x < 0.0), "lamp_green")
    return m


# -------------------------------------------------------------------- arms

ARMS = {"dread": (1.5, "gunmetal2", "dark", "ember", "gunmetal2", "red_dark"),
        "mirage": (1.3, "gunmetal2", "st_haze", "helix_cyan", "st_haze2", "gunmetal2"),
        "shade": (1.25, "st_ink", "st_ink2", "st_ash", "st_slate", "st_ink"),
        "mantis": (1.3, "st_beetle", "st_beetle2", "st_acid", "st_beetle", "st_beetle2")}


def upper(key):
    r, main_, joint, trim, plate, hand = ARMS[key]
    m, x, Y, z, q = limb(4.2, 6, [(0, r, r), (1, r - 0.35, r - 0.35)], main_, joint)
    d = np.sqrt((x - 0.3) ** 2 + Y ** 2 + z ** 2)
    m.fill((d < r + 0.25) & (z > -0.6) & (x < 2.2), plate)
    m.fill((d < r + 0.4) & (np.abs(z + 0.5) < 0.4) & (x < 2.2), trim)
    return m


def fore(key):
    r, main_, joint, trim, plate, hand = ARMS[key]
    m, x, Y, z, q = limb(4.4, 6, [(0, r - 0.4, r - 0.4), (0.6, r, r), (1, r - 0.3, r - 0.3)], main_, joint)
    m.fill((q < 1.25) & (x > 1.0) & (x < 3.4) & (z > -0.6), plate)
    m.fill((q < 1.4) & (np.abs(x - 1.2) < 0.4), trim)
    m.fill(np.sqrt((x - 4.7) ** 2 + Y ** 2 + z ** 2) < r - 0.05, hand)
    return m


def arc(k):
    """A cut going round from the left (y below 0) to the right: strokes that
    thin out behind the edge. A thrust has none: the blade is its own streak."""
    m, x, y, z = cells(88, 88, 4)
    r, a = np.hypot(x, y), np.degrees(np.arctan2(y, x))
    head, tail = (-20, 45, 85)[k], (-95, -75, -10)[k]
    f = (a - tail) / (head - tail)
    wide = np.clip(f, 0, 1) * (15, 17, 10)[k]
    on = (f > 0) & (f < 1) & (r < 42) & (r > 42 - wide) & (np.abs(z) < 0.6)
    m.fill(on, FAINT)
    m.fill(on & (np.floor(r) % 4 == 0), LINE)
    m.fill(on & (r > 40) & (f > 0.2), EDGE)
    m.fill(on & (r > 41) & (f > 0.45), HOT)
    m.fill(on & (f > 0.955), EDGE)
    return m


PARTS = {}
for _key in ARMS:
    for _p in ("blade", "hilt", "shield", "cast", "half", "wall", "foot"):
        if "%s_%s" % (_key, _p) in globals():
            _fn = globals()["%s_%s" % (_key, _p)]
            PARTS["%s_%s" % (_key, _p)] = (lambda fn=_fn: thin(fn())) if _p in ("blade", "half") else _fn
    PARTS[_key + "_arm"] = lambda key=_key: upper(key)
    PARTS[_key + "_fore"] = lambda key=_key: fore(key)
PARTS["mantis_shield"] = lambda: _plate(True, True)
PARTS["mantis_plate_0"] = lambda: _plate(False)
PARTS["mantis_plate_1"] = lambda: _plate(True)
for _k in range(3):
    PARTS["arc_%d" % _k] = lambda k=_k: arc(k)

if __name__ == "__main__":
    main(PARTS, "vx_ap_", None)
