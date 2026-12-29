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
    <set>_dome, _seg, _bomb, _pool, _root, _leaves    what the giants' sets do with
                          them (giant_arts.gd): see each one
    <set>_arm, _fore      your arms, for poses no sleeve model has
    arc_0..2              what a cut leaves in the air, as it goes round

    python3 art/voxel/pipeline/arc_pairs.py [part ...]

Measures are fine voxels (half a world voxel): you stand about 45 tall. The
light is a hologram: its voxels are half that size again, and are painted with
the fire ramp only for how solid they are (EDGE to FAINT). The game gives the
colour, the see-through and the scan lines (voxel.gd put_limb() with an
energy() tint; `holo` in shaders/voxel.gdshader). Everything here uses the
shared colours, except the solid parts of the giants' sets (BOOK).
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


def booked(m, name):
    m.book = name
    return m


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


# ============================================ the sets made from the giants
# Hilts, arms and projectors are in the beast's own colours (BOOK).


# ------------------------------------------------ Great worm: the round maw


def greatworm_blade():
    """One long fang, hooked, its back edge stepped like a saw."""
    m, x, y, z = blade_grid(27)
    v = y + 0.0105 * x * x - 0.10 * x - 0.4
    w = np.interp(x, (1, 5, 15, 24.4), (2.0, 2.9, 2.2, 0.1))
    t = (x % 3.4) / 3.4
    on = (x > 0.6) & (x < 24.4) & (v > -w) & (v < np.maximum(w, 0.3))
    saw = (x > 2.5) & (x < 20) & (v >= w - 0.3) & (v < w + 1.7 * (1 - t))
    sheet(m, on | saw, (np.abs(v - 0.2) < 0.3) | ((np.floor(x + v) % 4 == 0) & (v < 0.2)), (np.abs(v + w * 0.55) < 0.3) & (x < 18))
    return m


def greatworm_hilt():
    m, x, y, z = cells(16, 14, 6, (-2, 0, 0))
    grip(m, x, np.hypot(y, z), "gb_rim", "gb_hide", "fabric_oat2")
    for s in (-1, 1):                                                   # two teeth for a guard
        c = 0.2 + 0.13 * (y * s) ** 2
        t = (y * s > 0.4) & (y * s < 5.0) & (np.abs(x - c) < np.interp(y * s, (0, 5), (1.5, 0.5))) & (np.abs(z) < 1.7)
        m.fill(t, "gb_hide")
        m.fill(t & (y * s > 2.2), "fabric_oat2")
    m.fill((np.hypot(x - 0.4, y) < 1.2) & (np.abs(z) < 2.0), "window_dim")
    return m


def greatworm_shield():
    """Its mouth, seen from in front: three rings of teeth, all pointing in."""
    m, x, y, z = shield_grid(31, 31)
    r, a = np.hypot(y, z), np.degrees(np.arctan2(z, y)) % 360
    c = 3.0 * (1 - (r / 14.5) ** 2)
    skin = np.abs(x - c) < 0.5
    m.fill((r < 14) & skin, FAINT)
    m.fill((r < 14.4) & (r > 13.2) & skin, EDGE)
    for r1, l, n, off in ((13.2, 5.4, 12, 0), (8.0, 4.0, 9, 14)):
        f = np.abs((a + off) % (360.0 / n) - 180.0 / n) / (180.0 / n)
        t = skin & (r < r1) & (r > r1 - l * (1 - f) ** 0.8) & (f < 0.94)
        m.fill(t, LINE)
        m.fill(t & (f < 0.34), EDGE)
        m.fill(skin & (np.abs(r - r1) < 0.45), EDGE)
    m.fill((r < 2.4) & skin, HOT)
    return m


def _cast(plate, ring, light, shape="round"):
    m, x, y, z = cells(6, 9, 9, (-1.5, 0, 0))
    r = np.hypot(y, z) if shape == "round" else np.maximum(np.abs(z), np.abs(y) * 0.866 + np.abs(z) * 0.5)
    m.fill((r < 3.5) & (np.abs(x + 1.6) < 1.0), plate)
    m.fill((r < 3.5) & (r > 2.4) & (np.abs(x + 1.1) < 1.1), ring)
    m.fill((r < 1.4) & (x > -1.6) & (x < 0.2), light)
    return m


def greatworm_cast():
    return _cast("gb_hide", "fabric_oat2", "window_dim")


# ------------------------------------------------ Hillback: a wall of shell


def hillback_blade():
    """A horn beaten out into a great cleaver: straight back, a belly to it,
    the end cut off square."""
    m, x, y, z = blade_grid(25)
    lo = -np.interp(x, (1, 4, 12, 19, 22.6), (1.6, 2.6, 4.2, 5.2, 4.0))
    hi = np.interp(x, (1, 4, 20, 22.6), (1.6, 2.1, 2.1, 3.0))
    on = (x > 0.6) & (x < 22.6 + y * 0.25) & (y > lo) & (y < hi)
    stone = (np.abs(x % 5.6 - 2.8) < 0.28) | (np.abs(y + 0.9) < 0.28)
    sheet(m, on, stone, on & (np.abs(y - lo - 1.1) < 0.35) & (x > 5) & (x < 21))
    for px in (7.4, 12.4, 17.4):
        m.fill(np.hypot(x - px, y - 0.7) < 0.75, 0)
    return m


def hillback_hilt():
    m, x, y, z = cells(16, 14, 6, (-2, 0, 0))
    a = np.abs(y)
    grip(m, x, np.hypot(y, z), "hb_rim", "bark2", "st_tooth")
    g = (a < 5.0) & (np.abs(x - 0.4) < 1.5) & (np.abs(z) < 2.0)
    m.fill(g, "hb_hide")
    m.fill(g & (np.abs(a - 2.4) < 0.5), "hb_rim")
    m.fill(g & (a > 3.6), "st_tooth")
    m.fill(g & (z > 1.2) & (a < 2.0), "hb_turf")
    m.fill((np.hypot(x - 0.6, y) < 1.1) & (np.abs(z) < 2.4), "hb_sap")
    return m


def hillback_shield():
    """The whole shell: tall, bulging, in six-sided stones."""
    m, x, y, z = shield_grid(26, 38)
    e = (np.abs(y) / 12.2) ** 2.5 + (np.abs(z) / 18.0) ** 2.5
    c = 3.4 * (1 - e)
    skin = np.abs(x - c) < 0.55
    on = (e < 1) & skin
    s = 5.4                                                             # hexagons: distance to the nearest middle and the next
    best, nxt = np.full(y.shape, 99.0), np.full(y.shape, 99.0)
    for i in range(-3, 4):
        for j in range(-4, 5):
            d = np.hypot(y - (i * s * 0.95), z - (j + (i % 2) * 0.5) * s * 1.1)
            nxt = np.where(d < best, best, np.minimum(nxt, d))
            best = np.minimum(best, d)
    m.fill(on, FAINT)
    m.fill(on & (best < 1.3), LINE)
    m.fill(on & (nxt - best < 0.75), EDGE)
    m.fill(on & (e > 0.86), HOT)
    return m


def hillback_cast():
    return _cast("hb_hide", "st_tooth", "hb_sap", "hex")


# ------------------------------------------------ Ice kraken: the open eye


def kraken_blade():
    """An arm of it: thick at the hand, bending twice, a hook at the end,
    suckers of light down one side."""
    m, x, y, z = blade_grid(28)
    v = y - 1.7 * np.sin((x - 1) * 0.30) * np.interp(x, (0, 6, 24), (0, 1, 1.2))
    w = np.interp(x, (1, 8, 18, 25.4), (2.3, 2.0, 1.4, 0.35))
    on = (x > 0.6) & (x < 25.4) & (np.abs(v) < w)
    hook = (np.abs(np.hypot(x - 21.6, v - 2.9) - 3.0) < 0.75) & (x > 21.0) & (v > -0.6) & (v < 5.4)
    sheet(m, on | hook, np.floor(x * 0.8) % 3 == 0, None)
    for i in range(7):
        px = 3.2 + i * 2.7
        cv = np.hypot(x - px, v + w * 0.35)
        m.fill(on & (cv < 0.95 - i * 0.05), HOT)
    return m


def kraken_hilt():
    m, x, y, z = cells(16, 14, 6, (-2, 0, 0))
    grip(m, x, np.hypot(y, z), "kr_rim", "kr_suit3", "kr_bone")
    for s in (-1, 1):                                                   # two arms curl up for a guard
        c = np.hypot(x - 1.6, y * s - 3.0)
        g = (np.abs(c - 2.4) < 0.85) & (y * s > 0) & (x < 3.4) & (np.abs(z) < 1.5)
        m.fill(g, "kr_suit")
        m.fill(g & (c < 2.1), "kr_cup")
    m.fill((np.hypot(x - 0.2, y) < 1.6) & (np.abs(z) < 1.9), "kr_suit2")
    m.fill((np.hypot(x - 0.2, y) < 1.0) & (np.abs(z) < 2.4), "kr_glow")
    return m


def kraken_shield():
    """Its eye, with eight arms curling away round it."""
    m, x, y, z = shield_grid(34, 34)
    r, a = np.hypot(y, z), np.arctan2(z, y)
    c = 3.0 * (1 - (r / 16) ** 2)
    skin = np.abs(x - c) < 0.5
    m.fill((r < 9.4) & skin, FAINT)
    m.fill((r < 9.4) & (r > 4.6) & skin & (np.abs(np.mod(a * 12 / np.pi, 1) - 0.5) < 0.2), LINE)
    m.fill((np.abs(r - 8.8) < 0.6) & skin, EDGE)
    m.fill((np.abs(r - 6.0) < 0.35) & skin, LINE)
    m.fill((np.hypot(y / 1.35, z / 4.9) < 1) & skin, HOT)               # the slit
    turn = a - np.clip(r - 9, 0, 9) * 0.115                             # the arms, each leaning the same way
    f = np.abs(np.mod(turn * 8 / (2 * np.pi), 1) - 0.5) * 2 * r * np.pi / 8
    wide = np.interp(r, (9, 13, 16.4), (2.6, 1.7, 0.5))
    arms = (r > 9.2) & (r < 16.4) & (f < wide) & skin
    m.fill(arms, LINE)
    m.fill(arms & (f > wide - 0.8), EDGE)
    m.fill(arms & (f < 0.6) & (np.floor(r * 0.8) % 2 == 0), HOT)
    return m


def kraken_cast():
    return _cast("kr_suit", "kr_bone", "kr_glow")


# ------------------------------------------------ Storm ray: spread wings


def stormray_blade():
    """The sting: two straight tines with lightning jumping between them."""
    m, x, y, z = blade_grid(28)
    a = np.abs(y)
    c = np.interp(x, (1, 6, 20, 25), (0.9, 3.2, 3.0, 2.0))
    w = np.interp(x, (1, 6, 19, 25.6), (0.9, 0.95, 0.8, 0.2))
    tine = (x > 0.6) & (x < 25.6) & (np.abs(a - c) < w)
    m.fill(tine, WEB)
    m.fill(tine & (a > c + w - 0.6), EDGE)
    zig = np.abs(((x * 0.30) % 2) - 1) * 4.0 - 2.0
    bolt = (x > 1.5) & (x < 23) & (np.abs(y - zig) < 0.6) & ~tine
    m.fill(bolt, HOT)
    return m


def stormray_hilt():
    m, x, y, z = cells(16, 16, 6, (-2, 0, 0))
    a = np.abs(y)
    grip(m, x, np.hypot(y, z), "ry_rim", "ry_blue", "ry_bone")
    c = 1.6 - 0.36 * a                                                  # its wings, swept back
    g = (a < 6.6) & (np.abs(x - c) < np.interp(a, (0, 6.6), (1.7, 0.45))) & (np.abs(z) < 1.4)
    m.fill(g, "ry_blue")
    m.fill(g & (x > c + 0.5), "ry_edge")
    m.fill((a < 0.9) & (np.abs(x - 0.8) < 1.6) & (np.abs(z) < 1.9), "ry_glow")
    return m


def stormray_shield():
    """The ray itself from above: two wings swept back to points, its veins
    alight, a short tail below."""
    m, x, y, z = shield_grid(42, 32)
    a = np.abs(y)
    top = 11.0 - 0.030 * a ** 2 + np.where(a < 5, -1.6 + 0.32 * a, 0)      # the leading edge
    foot = -13.5 + 0.052 * a ** 2 + 0.30 * a                             # and the trailing one
    c = 3.0 - a * a * 0.014
    skin = np.abs(x - c) < 0.55
    on = (a < 20) & (z < top) & (z > foot) & skin
    m.fill(on, FAINT)
    u = np.clip((top - z) / np.maximum(top - foot, 0.5), 0, 1)
    for k in (0.24, 0.48, 0.72):
        m.fill(on & (np.abs(u - k) * (top - foot) < 0.55) & (a > 2.5 + k * 3) & (a < 18 - k * 3), EDGE)
    m.fill(on & (np.abs(u - 0.48) * (top - foot) < 0.4) & (a > 5) & (a < 14), HOT)
    m.fill(on & ((top - z < 0.9) | (z - foot < 0.8)), EDGE)
    m.fill(on & (a < 1.0), LINE)
    m.fill(on & (top - z < 0.9) & (a > 3) & (a < 17), HOT)
    return m


def stormray_cast():
    return _cast("ry_blue", "ry_edge", "ry_glow")


# ------------------------------------------------ Volcano crab: the shut claw


def crab_blade():
    """Its cutter: two halves that shut on what they cut, toothed inside."""
    m, x, y, z = blade_grid(26)
    c = np.interp(x, (1, 8, 17, 23.6), (1.4, 2.9, 2.6, 0.7))
    big = (x > 0.6) & (x < 23.6) & (y > 0.35) & (y < c + np.interp(x, (1, 10, 23.6), (0.6, 1.7, 0.1)))
    small = (x > 0.6) & (x < 19.6) & (y < -0.35) & (y > -np.interp(x, (1, 7, 15, 19.6), (1.6, 3.2, 2.4, 0.3)))
    t = np.abs((x % 3.0) - 1.5)
    gape = (x > 5) & (np.abs(y) < 0.4 + 0.7 * (t / 1.5))
    on = (big | small) & ~gape
    sheet(m, on, np.floor(x * 0.5 + np.abs(y)) % 3 == 0, on & (np.abs(y) < 1.6) & (x > 5) & (t < 0.7))
    m.fill((x > 0.6) & (x < 5) & (np.abs(y) < 0.4), HOT)
    return m


def crab_hilt():
    m, x, y, z = cells(16, 14, 6, (-2, 0, 0))
    a = np.abs(y)
    grip(m, x, np.hypot(y, z), "cr_char", "cr_hide", "cr_bone2")
    g = (a < 4.8) & (np.abs(x - 0.3) < 1.7 - (a > 3.4) * 0.5) & (np.abs(z) < 2.0)
    m.fill(g, "cr_rock")
    m.fill(g & (np.abs(a - 2.6) < 0.4), "cr_glow3")
    m.fill(g & (a > 3.8), "cr_rock3")
    m.fill((np.hypot(x - 0.6, y) < 1.2) & (np.abs(z) < 2.4), "cr_glow2")
    return m


def crab_shield():
    """The crab's own shell in light: one broad dome with a spine at either
    side and small teeth along its brow, split by a few cracks of lava."""
    m, x, y, z = shield_grid(42, 32)
    a = np.abs(y)
    h = z + 1.0
    side = np.interp(h, (-12, -9, -4, 1, 6, 10, 12.4), (5.0, 9.0, 13.2, 15.4, 14.6, 10.6, 5.6))
    spine = 4.4 * np.clip(1 - np.abs(h - 2.6 - (a - 15) * 0.35) / 2.3, 0, 1)
    brow = 12.6 - 0.030 * a ** 2 + 1.5 * np.clip(1 - np.abs(np.mod(a, 5.0) - 2.5) / 1.3, 0, 1)
    c = 3.4 - 0.0125 * (y ** 2 + 1.3 * z ** 2)
    skin = np.abs(x - c) < 0.5
    on = (a < side + spine) & (h < brow) & (h > -12) & skin
    m.fill(on, FAINT)
    m.fill(on & (np.floor(z * 2) % 2 == 0), WEB)
    # the grooves of a shell: a mask of its middle, not a grid
    m.fill(on & (np.abs(a - 6.2 - 1.8 * np.sin(h * 0.42 + 0.7)) < 0.4) & (h > -9) & (h < 9), LINE)

    def crack(pts, w):
        d = np.full(y.shape, 99.0)
        for (y0, z0), (y1, z1) in zip(pts, pts[1:]):
            ly, lz = y1 - y0, z1 - z0
            u = np.clip(((y - y0) * ly + (z - z0) * lz) / (ly * ly + lz * lz), 0, 1)
            d = np.minimum(d, np.hypot(y - y0 - ly * u, z - z0 - lz * u))
        return on & (d < w)
    for pts in ([(0, 0), (2.4, 3.2), (1.6, 6.0), (4.6, 10.4)], [(0, 0), (-3.4, 1.4), (-6.0, 0.2), (-9.4, 3.4), (-13.4, 2.4)],
                [(0, 0), (1.4, -3.6), (5.2, -5.4), (7.0, -9.4)], [(-6.0, 0.2), (-7.4, -4.0), (-5.6, -8.2)], [(2.4, 3.2), (6.8, 2.2), (9.4, 5.0)]):
        m.fill(crack(pts, 0.85), EDGE)
        m.fill(crack(pts, 0.4), HOT)
    m.fill(on & (np.hypot(y, z) < 1.8), HOT)
    m.fill(rim(on), EDGE)
    return m


def crab_cast():
    return _cast("cr_rock", "cr_hide", "cr_glow2", "hex")


# ------------------------------------------------ Stiltwalker: the web


def stilt_blade():
    """A long thorn off one of its legs, buds of light along it."""
    m, x, y, z = blade_grid(30)
    v = y + 0.5 * np.sin(x * 0.42)
    w = np.interp(x, (1, 4, 9, 20, 27.4), (0.9, 1.5, 1.9, 1.1, 0.1))
    on = (x > 0.6) & (x < 27.4) & (np.abs(v) < np.maximum(w, 0.3))
    thorn = on & False
    for px, s in ((5.0, 1), (8.6, -1), (12.4, 1), (16.4, -1), (20.2, 1)):      # smaller ones, by turns, all leaning to the point
        t = (x - px) / 4.2
        thorn = thorn | (t > 0) & (t < 1) & (v * s > 0) & (np.abs(v * s - w - t * 2.0 + 0.2) < 0.85 * (1 - t) + 0.15)
    sheet(m, on | thorn, np.abs(v) < 0.3, (np.abs(v) < 0.3) & (x < 22) & (np.floor(x) % 4 < 3))
    return m


def stilt_hilt():
    m, x, y, z = cells(24, 16, 6, (2, 0, 0))
    grip(m, x, np.hypot(y, z), "sw_bark2", "sw_rope", "sw_bone")
    for s in (-1, 1):                                                   # two roots
        c = 0.4 - 0.9 * np.sin(y * s * 0.9)
        g = (y * s > 0) & (y * s < 5.4) & (np.abs(x - c) < np.interp(y * s, (0, 5.4), (1.3, 0.5))) & (np.abs(z) < 1.4)
        m.fill(g, "sw_bark")
        m.fill(g & (y * s > 3.8), "sw_bone2")
    m.fill((np.hypot(x - 0.4, y) < 1.7) & (np.abs(z) < 1.7), "sw_leaf")
    m.fill((np.hypot(x - 0.4, y) < 0.95) & (np.abs(z) < 2.3), "sw_glow2")
    for px, s, k in ((2.6, 1, 0), (6.0, -1, 1)):            # leaves up the foot of the blade
        leaf(m, x, y - s * 1.2, z, px, 0.0, s * 0.8, 4.4, 1.3, k)
    return m


def leaf(m, u, v, d, u0, v0, turn, long, wide, k):
    """A leaf in the plane u, v, its stalk at u0, v0; d is across it."""
    c, s = np.cos(turn), np.sin(turn)
    p, q = (u - u0) * c + (v - v0) * s, -(u - u0) * s + (v - v0) * c
    f = p / long
    on = (f > 0) & (f < 1) & (np.abs(q) < wide * np.sin(np.pi * np.clip(f, 0, 1) ** 0.7) + 0.2) & (np.abs(d) < 0.8)
    m.fill(on, ("sw_leaf", "sw_leaf3", "sw_moss")[k % 3])
    m.fill(on & (np.abs(q) < 0.45), ("sw_leaf3", "sw_leaf", "sw_leaf3")[k % 3])


def stilt_leaves():
    """The leaves on the rim of its shield, where four of the threads end."""
    m, x, y, z = cells(8, 42, 42)
    for i, big in ((1, 1.0), (4, 0.85), (6, 1.0)):
        b = 2 * np.pi * i / 8 - 0.12
        for j, off in enumerate((-0.75, 0.55)):
            leaf(m, y, z, x, np.cos(b) * 14.6, np.sin(b) * 14.6, b + off, 5.4 * big, 1.7 * big, i + j)
    return m


def stilt_shield():
    """A web: eight threads from the middle, each ring sagging between them."""
    m, x, y, z = shield_grid(34, 34)
    r, a = np.hypot(y, z), np.arctan2(z, y) + 0.12
    f = np.abs(np.mod(a * 8 / (2 * np.pi), 1) - 0.5) * 2                # 1 on a thread, 0 half way between two
    sag = 1 - 0.20 * (1 - f ** 1.4)
    c = 3.2 * (1 - (r / 16) ** 2)
    skin = np.abs(x - c) < 0.5
    q = r / sag
    m.fill((q < 15.4) & skin, FAINT)
    for i, k in enumerate((4.2, 7.0, 9.8, 12.6)):
        m.fill((np.abs(q - k) * sag < 0.42) & skin, LINE if i % 2 else EDGE)
    m.fill((q < 15.4) & (q > 14.3) & skin, EDGE)
    m.fill(((1 - f) * r * np.pi / 8 < 0.5) & (q < 16.4) & skin, EDGE)
    m.fill((r < 1.9) & skin, HOT)
    for i in range(8):                                                  # a bud where each thread ends
        b = 2 * np.pi * i / 8 - 0.12
        m.fill((np.hypot(y - np.cos(b) * 15.2, z - np.sin(b) * 15.2) < 1.15) & skin, HOT)
    return m


def stilt_cast():
    return _cast("sw_bark", "sw_bone2", "sw_glow2")


# ------------------------------------------------ Strategos: spear and round shield


def strategos_blade():
    """A leaf of fire on the end of a spear, well out in front of the hand."""
    m, x, y, z = cells(22, 10, 2, (27, 0, 0), True)
    a = np.abs(y)
    w = np.interp(x, (17, 20.5, 24, 36.6), (1.0, 3.3, 3.0, 0.1))
    on = (x > 17) & (x < 36.6) & (a < np.maximum(w, 0.3))
    sheet(m, on, (np.abs(a - w * 0.5) < 0.3) | (np.floor(x) % 4 == 0), (a < 0.3) & (x < 34))
    return m


def strategos_hilt():
    """The shaft, its gold collar and grip, and the spike on its other end."""
    m, x, y, z = cells(48, 6, 6, (0, 0, 0))
    r = np.hypot(y, z)
    m.fill((x > -20) & (x < 21.5) & (r < 1.1), "bark2")
    m.fill((x > -4) & (x < 4) & (r < 1.6), "red_dark")
    m.fill((np.abs(np.abs(x) - 4.2) < 0.8) & (r < 1.9), "gold2")
    m.fill((x > 18.5) & (x < 22.5) & (r < np.interp(x, (18.5, 20, 22.5), (1.5, 2.3, 1.5))), "gold2")
    m.fill((x > 20.6) & (x < 21.8) & (r < 2.4), "furnace")
    m.fill((x < -17) & (r < np.interp(x, (-23.5, -19, -17), (0.7, 2.0, 1.5))), "gold2")
    return m


def strategos_shield():
    """A round shield, a shallow bowl: a broad rim, two rings and a sun."""
    m, x, y, z = shield_grid(28, 28)
    r, a = np.hypot(y, z), np.arctan2(z, y)
    c = 3.0 * (1 - (r / 13) ** 2)
    skin = np.abs(x - c) < 0.55
    f = np.abs(np.mod(a * 12 / (2 * np.pi), 1) - 0.5) * 2               # 1 on a ray, 0 half way between two
    m.fill((r < 13) & skin, FAINT)
    m.fill((np.abs(r - 8.6) < 0.35) & skin, LINE)
    m.fill((r > 2.6) & (r < 3.4 + 4.6 * f ** 3) & (f > 0.5) & skin, EDGE)    # the sun's rays, each to a point
    m.fill((r > 10.8) & (r < 13) & skin, WEB)
    m.fill((np.abs(r - 11.0) < 0.35) & skin, EDGE)
    m.fill((r > 12.3) & (r < 13.2) & skin, HOT)
    m.fill((r < 2.4) & skin, HOT)
    return m


def strategos_cast():
    return _cast("umbra_black", "gold2", "furnace")


# ------------------------------------- what the giants' sets do with them
# (godot/src/onfoot/giant_arts.gd)


def hillback_dome():
    """Half a dome (y above 0) of shell plates, 36 cells in radius, standing
    on the floor: the game draws the far half behind you and the near before."""
    m, x, y, z = cells(76, 38, 38, (0, 18.5, 18.5), True)
    x, y, z = np.broadcast_arrays(x, y, z)
    r = np.sqrt(x * x + y * y + z * z)
    skin = (np.abs(r - 35.2) < 0.55) & (y >= 0) & (z >= 0)
    n = 74                                              # plates, evenly spread over the whole ball
    k = np.arange(n) + 0.5
    up = 1 - 2 * k / n
    a = np.pi * (1 + 5 ** 0.5) * k
    c = np.stack([np.sqrt(1 - up ** 2) * np.cos(a), np.sqrt(1 - up ** 2) * np.sin(a), up])
    p = np.stack([x[skin], y[skin], z[skin]]) / r[skin]
    near = np.sort(np.degrees(np.arccos(np.clip(p.T @ c, -1, 1))), axis=1)
    seam, mid = near[:, 1] - near[:, 0], near[:, 0]

    def some(on):
        q = np.zeros(skin.shape, bool)
        q[skin] = on
        return q
    m.fill(some((mid > 7.0) & (np.floor(z[skin] * 2) % 3 == 0)), FAINT)
    m.fill(some(np.abs(mid - 7.2) < 0.55), WEB)          # a growth ring in each
    m.fill(some(seam < 1.7), LINE)
    m.fill(some(seam < 0.8), EDGE)
    m.fill(some(z[skin] < 1.6), EDGE)
    m.fill(some(z[skin] < 0.8), HOT)
    return m


def hillback_foot():
    m, x, y, z = cells(10, 16, 6, (0, 0, 2.5))
    on = (np.abs(y) < 6.5) & (np.abs(x) < 2.6 - 0.18 * np.abs(y)) & (z < 3.0 - 0.3 * np.abs(y))
    m.fill(on, "hb_hide")
    m.fill(on & (np.abs(np.abs(y) - 3.4) < 0.6), "hb_rim")
    m.fill(on & (np.abs(y) < 1.6) & (np.abs(x) < 1.0) & (z > 1.2), "hb_sap")
    return m


def kraken_seg():
    """A joint of an arm of light, +x along it, its suckers underneath."""
    m, x, y, z = cells(16, 14, 14, (0, 0, 0), True)
    r = np.hypot(y, z)
    on = (np.abs(x) < 6.6) & (r < 5.4) & (r > 4.2)
    m.fill(on, FAINT)
    m.fill(on & (np.floor(x) % 3 == 0), WEB)
    m.fill(on & (z > 0) & (np.abs(np.abs(y) - 2.4) < 0.5), LINE)
    m.fill(on & (np.abs(y) < 0.7) & (z > 0), EDGE)
    for c in (-3.3, 3.3):
        cup = np.hypot(np.hypot(x - c, y), (z + 5.2) * 1.4)
        m.fill(cup < 2.5, EDGE)
        m.fill(cup < 1.3, HOT)
    return m


def crab_bomb():
    """A gout of half-set lava: dark crust over a bright heart."""
    m, x, y, z = cells(16, 16, 16, (0, 0, 0))
    r = np.sqrt(x * x + y * y + z * z)
    a, b = np.arctan2(y, x), np.arctan2(z, np.hypot(x, y))
    lump = 5.6 + 0.8 * np.sin(a * 3 + 1.1) * np.cos(b * 2) + 0.6 * np.sin(b * 5 + a)
    on = r < lump
    m.fill(on, "cr_glow2")
    crack = np.abs(np.sin(a * 2.5 + b * 1.7) + 0.55 * np.sin(b * 4.0 - a)) < 0.45
    m.fill(on & (r > lump - 1.3) & ~crack, "cr_rock")
    m.fill(on & (r > lump - 0.7) & ~crack & (np.sin(a * 7) * np.sin(b * 6) > 0.35), "cr_rock2")
    m.fill(on & crack & (r > lump - 1.4), "cr_glow")
    return m


def crab_pool():
    """What a bomb leaves on the floor, 26 cells in radius."""
    m, x, y, z = cells(56, 56, 2, (0, 0, 0), True)
    x, y, z = np.broadcast_arrays(x, y, z)
    r, a = np.hypot(x, y), np.arctan2(y, x)
    edge = 21 + 3.0 * np.sin(a * 3 + 0.6) + 1.8 * np.sin(a * 7)
    on = (np.abs(z) < 0.5) & (r < edge)
    crust = np.sin(x * 0.42 + 1.5 * np.sin(y * 0.25)) + np.sin(y * 0.47 + 1.3 * np.sin(x * 0.3))
    m.fill(on, WEB)
    m.fill(on & (np.abs(crust) < 0.28), EDGE)
    m.fill(on & (np.abs(crust) < 0.12), HOT)
    m.fill(on & (crust > 0.9), FAINT)
    m.fill(on & (r > edge - 1.4), LINE)
    return m


def stilt_root():
    """A root out of the floor, bent over to a pale point like the beast's own
    feet. +x is the way it leans; its foot is at the floor."""
    m, x, y, z = cells(32, 16, 48, (8, 0, 23.5))
    x, y, z = np.broadcast_arrays(x, y, z)

    def bar(pts, r0, r1):
        on, along = np.zeros(x.shape, bool), np.zeros(x.shape)
        for i, (px, py, pz) in enumerate(pts):
            u = i / (len(pts) - 1.0)
            new = (np.sqrt((x - px) ** 2 + (y - py) ** 2 + (z - pz) ** 2) < r0 + (r1 - r0) * u) & ~on
            along = np.where(new, u, along)
            on = on | new
        return on, along
    u = np.linspace(0, 1, 40)
    main_, k = bar(list(zip(16 * u ** 2.4 + 1.3 * np.sin(u * 6), 1.5 * np.sin(u * 5), 42 * u - 9 * u ** 5)), 3.1, 0.7)
    side, _ = bar([(1.5 - 6 * q, 5 * q, 9 + 11 * q - 5 * q * q) for q in np.linspace(0, 1, 14)], 1.7, 0.6)
    m.fill(side, "sw_bark2")
    m.fill(main_, "sw_bark")
    m.fill(main_ & (np.sin(np.arctan2(y, x) * 3 + z * 0.3) > 0.5), "sw_bark2")
    m.fill(main_ & (np.sin(np.arctan2(y, x) * 3 + z * 0.3) < -0.75), "sw_ridge")
    m.fill(main_ & (k > 0.72), "sw_bone2")
    m.fill(main_ & (k > 0.84), "sw_bone")
    for h, w in ((0.34, 0.02), (0.62, 0.03)):                # and its light, where it bends
        m.fill(main_ & (np.abs(k - h) < w), "sw_glow2")
    return m


# -------------------------------------------------------------------- arms

ARMS = {"dread": (1.5, "gunmetal2", "dark", "ember", "gunmetal2", "red_dark"),
        "mirage": (1.3, "gunmetal2", "st_haze", "helix_cyan", "st_haze2", "gunmetal2"),
        "shade": (1.25, "st_ink", "st_ink2", "st_ash", "st_slate", "st_ink"),
        "mantis": (1.3, "st_beetle", "st_beetle2", "st_acid", "st_beetle", "st_beetle2"),
        "greatworm": (1.5, "gb_hide", "gb_rim", "fabric_oat2", "gb_hide2", "gb_rim"),
        "hillback": (1.6, "hb_hide", "hb_rim", "st_tooth", "hb_hide2", "hb_hide2"),
        "kraken": (1.35, "kr_suit", "kr_suit2", "kr_bone", "kr_suit2", "kr_rim"),
        "stormray": (1.25, "ry_hide3", "ry_blue2", "ry_glow", "ry_blue", "ry_rim"),
        "crab": (1.55, "cr_rock2", "cr_hide2", "cr_bone2", "cr_rock", "cr_hide2"),
        "stilt": (1.35, "sw_bark2", "sw_rim", "sw_bone2", "sw_bark", "sw_rim"),
        "strategos": (1.5, "umbra_black", "umbra_black2", "gold2", "umbra_black", "umbra_black2")}
# whose own colours (voxlib BOOKS) a set's solid parts are painted in
BOOK = {"kraken": "kraken", "stormray": "ray", "crab": "crab", "stilt": "stilt"}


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
    for _p in ("blade", "hilt", "shield", "cast", "half", "wall", "foot", "dome", "seg", "bomb", "pool", "root", "leaves"):
        if "%s_%s" % (_key, _p) in globals():
            _fn = globals()["%s_%s" % (_key, _p)]
            PARTS["%s_%s" % (_key, _p)] = (lambda fn=_fn: thin(fn())) if _p in ("blade", "half") else _fn
    PARTS[_key + "_arm"] = lambda key=_key: upper(key)
    PARTS[_key + "_fore"] = lambda key=_key: fore(key)
for _key, _b in BOOK.items():
    for _n in [n for n in PARTS if n.startswith(_key + "_")]:
        PARTS[_n] = lambda fn=PARTS[_n], b=_b: booked(fn(), b)
PARTS["mantis_shield"] = lambda: _plate(True, True)
PARTS["mantis_plate_0"] = lambda: _plate(False)
PARTS["mantis_plate_1"] = lambda: _plate(True)
for _k in range(3):
    PARTS["arc_%d" % _k] = lambda k=_k: arc(k)

if __name__ == "__main__":
    main(PARTS, "vx_ap_", None)
