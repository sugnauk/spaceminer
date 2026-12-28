"""What the museum at your base (stations/museum_hall.gd) needs for its expansions:
a stand for each kind of boss, the outlaws and captains as toys (made like
trophies.py, from godot/tools/outlaw_pose.gd), the alcoves, the round floor and
the big ship shelves of the great hall.

    python3 art/voxel/pipeline/pedestals.py [models...] [--fast]
    python3 art/voxel/pipeline/pedestals.py --poses /tmp/poses [who...] [--fast]

  vx_pd_space                giants of space: the widest, a two-step oval of dark metal, light in its rims
  vx_pd_outlaw               outlaws: a slim column, waist high
  vx_pd_<concord rust vharr> captains of the last war: a stepped plinth in their faction's colours
  vx_pd_boss_<who>           an outlaw or captain as a toy, on a piece of their lair (SCENE)
  vx_mu_<look>_<piece>       as in museum.py, once per look: alcove, bigrack, bigrack_end, rose
                             (the round floor of the great hall), window (the same with glass)

The giants of planets keep trophies.py's stand. y here is a model's own: front is -y.
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer  # noqa: E402
import museum  # noqa: E402
import trophies  # noqa: E402
import voxlib as V  # noqa: E402

K = finer.K


def oval(m, w, d, p=2.6):
    X, Y = K.xy(m)
    return lambda g=0.0: (np.abs(X) / (w / 2 - g)) ** p + (np.abs(Y) / (d / 2 - g)) ** p < 1


def plate(m, y, z, w, h):
    m.box(-w, y - 0.5, z, w, y + 2.5, z + h, "steel2")
    m.box(-w + 0.8, y - 1, z + 0.8, w - 0.8, y, z + h - 0.8, "gold")
    for k, q in enumerate((0.62, 0.4)):
        m.box(-w * q, y - 1.5, z + h * (0.62 - 0.3 * k) - 0.3, w * q, y - 1, z + h * (0.62 - 0.3 * k) + 0.4, "bark2")


SPACE = (68, 52, 17)                                     # how wide and deep it is, and how high its top


def space():
    w, d, h = SPACE
    m = finer.Model(w + 4, d + 4, h + 2)
    m.soft = False
    X, Y = K.xy(m)
    a, b, lip, glow = "gunmetal2", "gunmetal", "steel2", "lamp_blue"
    lo = oval(m, w, d)
    hw, hd = 26.0, 19.0                                  # the upper step is cut to the scene that stands on it

    def hi(g=0.0):
        r = 7.0
        q = np.hypot(np.maximum(np.abs(X) - hw + r, 0), np.maximum(np.abs(Y) - hd + r, 0))
        return (q < r - g) & (np.abs(X) < hw - g) & (np.abs(Y) < hd - g)
    m.col(lo(0.6), 0, 1.5, b)
    m.col(lo(2.0), 1.5, 5, a)
    m.col(lo(1.4), 3, 3.5, glow)
    m.col(lo(0.4), 5, 6.5, lip)
    m.col(lo(1.4), 6, 6.5, a)
    m.col(hi(1.8), 6.5, h - 2, a)
    rib = np.where(np.abs(X) / hw > np.abs(Y) / hd, np.cos(Y * 1.4), np.cos(X * 1.4)) > 0.5
    m.col(hi(0.9) & rib, 6.5, h - 3.5, b)
    m.col(hi(1.2), h - 3.5, h - 3, glow)
    m.col(hi(0), h - 3, h - 0.5, lip)
    m.col(hi(0.8), h - 1, h, glow)
    m.col(hi(1.6), h - 1, h, "smoke_dark")
    plate(m, -hd + 0.6, 7.2, 11, 6)
    return m


OUT_H = 21


def outlaw():
    h = OUT_H
    m = finer.Model(35, 35, h + 2)
    m.soft = False
    a, b, lip, glow = "bark2", "bark", "brass", "lamp_amber"
    m.block(-15.6, -15.6, 0, 15.6, 15.6, 1.5, "gunmetal2", 2)
    m.block(-14.6, -14.6, 1.5, 14.6, 14.6, 3, lip, 2)
    m.block(-12.1, -12.1, 3, 12.1, 12.1, h - 4, a, 1.5)
    n = finer.noise3(m.g.shape, 14, 5)
    X, Y, Z = m._grid()
    m.fill((m.g == V.M[a]) & (np.sin(X * 1.6 + n * 5) > 0.45), b)           # upright grain
    for s in (-1, 1):                                    # a brass strip up each corner
        for t in (-1, 1):
            m.block(s * 12 - 0.9, t * 12 - 0.9, 3, s * 12 + 0.9, t * 12 + 0.9, h - 4, lip, 0.8)
    m.block(-13.6, -13.6, h - 4, 13.6, 13.6, h - 3.5, glow, 2)
    m.block(-15.1, -15.1, h - 3.5, 15.1, 15.1, h - 0.5, "gunmetal2", 2.5)
    m.block(-15.1, -15.1, h - 1, 15.1, 15.1, h, lip, 2.5)
    m.block(-14.3, -14.3, h - 1, 14.3, 14.3, h, "smoke_dark", 2.2)
    plate(m, -12, 8, 6.2, 5.5)
    return m


FACTIONS = {"concord": ("helix_white", "helix_white2", "concord_ring", "teal2"), "rust": ("rust2", "bark2", "lamp_amber", "orange2"), "vharr": ("umbra_black", "umbra_black2", "red_glow", "red2")}
STORY = ((72, 54, 6), (56, 42, 12), (40, 31, 21))


def story(fac):
    a, b, glow, cloth = FACTIONS[fac]
    w, d, h = STORY[0][0], STORY[0][1], STORY[-1][2]
    m = finer.Model(w + 4, d + 4, h + 2)
    m.soft = False
    z = 0.0
    for i, (w, d, top) in enumerate(STORY):
        x, y, c = w / 2, d / 2, 5 - i
        m.block(-x, -y, z, x, y, top - 1.5, b if i % 2 else a, c)
        m.block(-x + 0.5, -y + 0.5, top - 2.2, x - 0.5, y - 0.5, top - 1.6, glow, c)
        m.block(-x - 0.5, -y - 0.5, top - 1.5, x + 0.5, y + 0.5, top, a, c)
        m.block(-x - 0.5, -y - 0.5, top - 0.5, x + 0.5, y + 0.5, top, "brass", c)
        m.block(-x + 0.3, -y + 0.3, top - 0.5, x - 0.3, y - 0.3, top, b if i < 2 else "smoke_dark", c)
        z = top
    # a runner in their colour, up the steps
    for i, (w, d, top) in enumerate(STORY[:2]):
        m.box(-7, -d / 2 - 1, 0 if i == 0 else STORY[0][2], 7, -d / 2 + 0.2, top + 0.5, cloth)
        m.box(-7, -d / 2 - 1, top, 7, -STORY[i + 1][1] / 2, top + 0.5, cloth)
        for s in (-7, 6.5):
            m.box(s, -d / 2 - 1, top, s + 0.5, -STORY[i + 1][1] / 2, top + 0.5, "gold2")
            m.box(s, -d / 2 - 1.2, 0 if i == 0 else STORY[0][2], s + 0.5, -d / 2 + 0.2, top + 0.5, "gold2")
    plate(m, -STORY[2][1] / 2 + 0.2, STORY[1][2] + 1.4, 9, 5.5)
    return m


BEDS = {"day": ("corv_navy", "corv_navy2"), "night": ("teal2", "corv_navy"), "old": ("red2", "bark2")}      # the lining of the alcoves, the dark of the round floor
WELL = (9.2, 6.4)                                        # half the round glass floor, in tiles


def alcove(look):
    """The wall behind one outlaw: an arch lined in a deep colour, lit from below, half a column at each side."""
    s, w, (bed, bed2) = museum.STYLES[look], 68, BEDS[look]
    m = finer.Model(w, 14, 46)
    m.soft = False
    a = w / 2
    m.box(-a, -3, 0, a, 5, 43, s["wall2"])
    m.box(-a, -4, 0, a, 5, 4, s["foot"])
    m.box(-a, -4.5, 3.5, a, 5, 4.5, s["edge"])
    m.box(-a, -4.5, 40, a, 5, 43, s["foot"])
    m.box(-a, -5, 42, a, 5, 43, s["edge"])
    X, Y, Z = np.broadcast_arrays(*m._grid())
    for c in (0,):
        for grow, mat, front, back in ((2.0, s["edge"], -4, -2.5), (0.0, 0, -9, 3.5), (0.0, bed, 3.5, 4.5)):
            r = 22.0 + grow
            on = (np.abs(X - c) < r) & (Z > 4.5 - grow) & ((Z < 26) | (np.hypot(X - c, (Z - 26) * r / (12 + grow)) < r)) & (Y > front) & (Y < back)
            m.fill(on, mat)
        ray = (np.abs((X - c) % 5.5 - 2.75) < 0.4) & (m.g == V.M[bed])
        m.fill(ray, bed2)
        m.box(c - 20, 2.5, 4.5, c + 20, 3.5, 5, "lamp_amber")
        m.box(c - 3, -5, 36.5, c + 3, -3, 39.5, "gold")
        m.box(c - 2, -5.5, 37.2, c + 2, -5, 38.8, "gold2")
    for c in (-a, a):                                    # half a column at each side: the next one has the other
        m.box(c - 4, -6, 0, c + 4, -3, 42, s["wall"])
        m.box(c - 5, -7, 0, c + 5, -3, 3.5, s["foot"])
        m.box(c - 5, -7, 38.5, c + 5, -3, 40.5, s["edge"])
        m.box(c - 1.5, -6.5, 28, c + 1.5, -6, 33, "lamp_amber")
    return m


def well(look, glass):
    """The round floor of the great hall. glass: brass bars with space between them, else a compass rose let into the stone."""
    s, (bed, bed2) = museum.STYLES[look], BEDS[look]
    a, b = WELL[0] * 16, WELL[1] * 16
    m = finer.Model(2 * a + 212, 2 * b + 212, 4)
    m.soft = False
    X, Y = K.xy(m)
    q = np.hypot(X / a, Y / b)
    far = (q - 1) * q / np.maximum(np.hypot(X / a ** 2, Y / b ** 2), 1e-9)      # voxels out from the edge
    ang = np.arctan2(Y / b, X / a)
    band = lambda lo, hi: (far > lo) & (far < hi)
    m.col(band(0, 25), 0, 1.5, s["floor2"])
    blocks = np.abs((ang * 40 / np.pi) % 1 - 0.5) > 0.47
    m.col(band(9, 25) & blocks, 1, 1.5, s["floor"])
    stars = np.random.default_rng(4)
    m.col(band(24, 104), 0, 1, "umbra_black2")             # the dark round the giants of space stand on
    m.col(band(24, 104) & ~blocks, 0.5, 1, bed2 if look != "night" else bed)
    m.col((band(63.6, 64.4) | band(99, 100)), 0.5, 1, "brass")
    m.col(band(103, 105), 0, 1.5, "brass")
    for _ in range(420):                                 # brass stars let into it
        t, d = stars.uniform(0, 2 * np.pi), stars.uniform(30, 98)
        x, y = (a + d) * np.cos(t), (b + d) * np.sin(t)
        r = stars.choice([0.4, 0.6, 1.1])
        m.col((np.abs(X - x) + np.abs(Y - y) < r * 1.5) & band(26, 99), 0.5, 1, "gold2" if r > 1 else "brass")
    m.col(band(0, 3), 0, 3, "brass")
    m.col(band(0.8, 2.2), 2.5, 3, "gold2")
    m.col(band(4, 5.5), 1, 1.5, "lamp_blue")
    m.col(band(7.5, 8.5) | band(24, 25), 1, 1.5, "brass")
    if not glass:
        eight = np.minimum(np.abs(((ang * 4 / np.pi + 1) % 2) - 1), 1)              # 0 along each of eight points, 1 between them
        far8 = 0.86 * (1 - eight * 0.72) * np.where(np.abs(((ang * 2 / np.pi + 1) % 2) - 1) < 0.5, 1.0, 0.72)
        m.col(q < far8, 0, 1, bed2 if look != "night" else bed)
        m.col((q < far8) & (np.sin(ang * 8) > 0), 0, 1, "brass")
        m.col(np.abs(q - 0.93) * min(a, b) < 0.8, 0, 1, "brass")
        m.col(q < 0.1, 0, 1, "gold")
        return m
    for r in (0.34, 0.70):                               # rings and spokes
        m.col(np.abs(q - r) * min(a, b) < 0.8, 0, 1.5, "brass")
    spoke = np.abs(np.sin(ang * 5)) * q * min(a, b) / 5 < 0.75
    m.col(spoke & (q > 0.34) & (q < 1), 0, 1.5, "brass")
    m.col(q < 0.05, 0, 2, "gold")
    return m


RACK = [(-48 + 16 * i, 4 + 4 * i) for i in range(7)]     # the great hall's ship shelves, front to back: middle, height
RACK_W = 34


def rack(look, end=False):
    """museum.py's rack for toys nearly twice as long: seven places deep."""
    s, w = museum.STYLES[look], 3 if end else RACK_W
    m = finer.Model(w, 116, 37 if end else 30)
    m.soft = False
    back = 57
    for y, z in RACK:
        f = y - 8
        if end:
            m.box(-1.5, f - 0.5, 0, 1.5, back, z + 3, s["case2"])
            m.box(-1.5, f - 0.5, z + 2.5, 1.5, f + 16, z + 3, s["edge"])
            m.box(-0.5, f - 1, z - 1, 0.5, f - 0.5, z + 1.5, s["lamp"])
            continue
        m.box(-w / 2, f, 0, w / 2, back, z, s["case"])
        m.box(-w / 2, f, z - 0.5, w / 2, back, z, s["top"])
        m.box(-w / 2, f, z - 0.5, w / 2, f + 1, z, s["edge"])
        m.box(-w / 2, f - 0.5, z - 2, w / 2, f, z - 1.5, s["lamp"])
        m.box(-w / 2 + 1, f + 2, z - 0.5, w / 2 - 1, f + 14.5, z, s["bed"])
    if end:
        m.box(-1.5, 52, 29, 1.5, back, 35, s["case2"])
        m.dot(0, 54, 35, "gold", 1.4)
    return m


MODELS = {"vx_pd_space": space, "vx_pd_outlaw": outlaw}
MODELS.update({"vx_pd_" + f: (lambda f=f: story(f)) for f in FACTIONS})
for _k in museum.STYLES:
    MODELS.update({"vx_mu_%s_%s" % (_k, n): fn for n, fn in {"alcove": lambda k=_k: alcove(k), "rose": lambda k=_k: well(k, False), "window": lambda k=_k: well(k, True),
                                                            "bigrack": lambda k=_k: rack(k), "bigrack_end": lambda k=_k: rack(k, True)}.items()})

# ------------------------------------------------------------- the outlaws

HALF = (13.6, 13.6)
U = 1.5                                                  # units of the game to a voxel, as poses are written


def ground(f, base, tones, cut, seed, half=HALF, seam=5.6):
    """A round-cornered slab of their own floor on the stand's top; seam: how wide its plates are (0: bare earth)."""
    X, Y, Z = f.grid()
    f.top, f.edge = None, trophies.rim(X, Y, half, 2.0)
    n, fine = f.flat_noise(6, seed), f.flat_noise(1.6, seed + 1)
    on = (f.edge < 0) & (Z < 3.0) & (f.g == 0)
    f.g[on] = V.M[base]
    t = np.broadcast_to(0.55 * n + 0.45 * fine, on.shape)
    f.g[on & (Z > 2.2) & (t > (0.72 if seam else 0.58))] = V.M[tones[0]]
    line = (np.abs(X % seam - seam / 2) < 0.22) | (np.abs((Y + 1) % seam - seam / 2) < 0.22) if seam else t < 0.36
    f.g[on & (Z > 2.2) & np.broadcast_to(line, on.shape)] = V.M[tones[1]]
    f.g[on & (Z < 1.8) & (f.edge > -0.8)] = V.M[cut]


# floor (base, two tones, cut sides, seam), how much of life size, and what stands
# about them: [model, x, y from the middle (front is +y), size, degrees, how high]
SCENE = {
    "ivy": (("bark2", ("bark", "umbra_black2"), "rock2", 0), 0.82, (("vx_ivy_stone_0", -8.2, -7.5, 0.62, -8), ("vx_ivy_stone_2", 0.8, -9.2, 0.62, 5), ("vx_ivy_stone_1", 8.6, -7.0, 0.62, 10), ("vx_ivy_mound", -6.4, 5.8, 0.42, 20), ("vx_ivy_lantern", 8.6, 6.0, 0.44, 0))),
    "dax": (("steel2", ("gunmetal", "rust2"), "rust2", 5.6), 0.80, (("vx_dax_crate_0", -6.2, -7.0, 0.40, 8), ("vx_dax_crate_1", 6.8, -7.4, 0.40, -6), ("vx_dax_crate_2", -5.8, -7.2, 0.32, -14, 10.4), ("vx_dax_toll", 7.8, 6.6, 0.44, 20))),
    "keeper": (("ter_rego2", ("rock2", "rock3"), "rock3", 0), 0.72, (("vx_keep_coffin", 0.0, -8.0, 0.60, 4), ("vx_keep_candles_0", -7.8, 5.8, 0.46, 0), ("vx_keep_candles_1", 8.2, 5.2, 0.46, 60))),
    "vale": (("wood_warm2", ("wood_warm", "bark"), "bark", 4.0), 0.80, (("vx_vale_safe_0", -6.6, -6.8, 0.46, 12), ("vx_vale_lamp_0", 8.0, -7.4, 0.52, 0), ("vx_vale_coin", 7.4, 6.4, 0.42, 0), ("vx_vale_coin", 5.0, 8.4, 0.30, 0))),
    "greenwing": (("rock2", ("atlas_green", "rock3"), "rock3", 0), 0.68, (("vx_green_cocoon", 7.6, -7.2, 0.56, 0), ("vx_green_lure_1", -8.0, -6.6, 0.56, 0), ("vx_green_cocoon", -8.2, 6.4, 0.30, 40))),
    "marshal": (("helix_white2", ("ivory2", "steel"), "steel", 5.6), 0.80, (("vx_marsh_pane_0", -8.6, -5.0, 0.44, 25), ("vx_marsh_pane_0", 8.8, -5.4, 0.44, -25), ("vx_marsh_pane_1", 0.0, -9.6, 0.44, 90), ("vx_marsh_shard", 7.6, 7.2, 0.6, 30))),
    "malo": (("ter_sand", ("ochre2", "bark"), "bark2", 0), 0.74, (("vx_rm_heap", 0.0, -7.6, 0.54, 0), ("vx_rm_drum_1", -8.2, 4.6, 0.36, 0), ("vx_rm_motor", 7.6, 6.4, 0.42, 30))),
    "thorn": (("atlas_green", ("bark", "umbra_black2"), "bark2", 0), 0.80, (("vx_tt_briar", -4.4, -7.8, 0.52, 0), ("vx_tt_trophy", 8.2, -6.6, 0.56, 0), ("vx_tt_briar", 6.6, 7.6, 0.24, 160))),
    "doukas": (("ter_rego2", ("rock2", "rock3"), "rock3", 0), 0.76, (("vx_dk_fence_1", 0.0, -8.6, 0.40, 0), ("vx_dk_wheel", 8.6, 6.6, 0.42, 0))),
    "vesna": (("corv_navy", ("corv_navy2", "steel2"), "gunmetal2", 5.6), 0.80, (("vx_vk_post", -8.0, -7.0, 0.52, 0), ("vx_vk_post", 8.2, -7.0, 0.52, 0), ("vx_vk_mine", -7.4, 6.8, 0.5, 0), ("vx_vk_mine", 8.0, 5.6, 0.5, 0))),
    "warden": (("ter_basalt", ("umbra_black", "red2"), "red2", 0), 0.62, (("vx_hw_egg_0", -7.4, -6.4, 0.40, 0), ("vx_hw_egg_1", 7.6, -6.8, 0.40, 40), ("vx_hw_egg_0", 7.8, 5.8, 0.26, 90))),
    "tinman": (("gunmetal2", ("gunmetal", "rust2"), "rust2", 5.6), 0.66, (("vx_tin_anvil", -6.8, -7.6, 0.52, 10), ("vx_tin_scrap_0", 7.6, -7.4, 0.70, 0), ("vx_tin_scrap_1", 5.2, -9.0, 0.60, 50), ("vx_tin_scrap_3", 8.4, 5.8, 0.52, 80))),
    "king": (("steel", ("ivory2", "steel2"), "ck_iron", 5.6), 0.72, (("vx_king_brazier_1", -8.8, -5.4, 0.42, 0), ("vx_king_brazier_1", 8.8, -5.4, 0.42, 0))),
    "holt": (("helix_white2", ("steel", "corv_navy"), "corv_navy", 5.6), 0.92, (("vx_holt_flag", -15.0, -10.0, 0.76, 0), ("vx_holt_flag", 15.0, -10.0, 0.76, 0), ("vx_holt_slate_0", 14.6, 7.4, 0.6, 15), ("vx_holt_slate_1", -14.6, 8.0, 0.6, -10))),
    "kell": (("gunmetal", ("rust2", "bark2"), "bark2", 5.6), 0.66, (("vx_kell_mould", -13.4, -6.0, 0.36, 90), ("vx_kell_ingot", 14.4, 7.0, 0.44, 20), ("vx_kell_ingot", 13.8, 4.6, 0.44, 5), ("vx_kell_ingot", 14.0, 5.8, 0.44, 100, 2.9), ("vx_kell_puddle_1", 13.6, -7.0, 0.26, 0))),
    "sketh": (("ter_basalt", ("umbra_black", "red2"), "red2", 0), 0.80, (("vx_hw_egg_0", -13.6, -8.2, 0.42, 0), ("vx_hw_egg_1", 13.8, -8.4, 0.42, 40), ("vx_hw_egg_0", 14.4, 7.4, 0.28, 90), ("vx_hw_egg_1", -14.6, 7.0, 0.26, 10))),
}


def lay(f, half, name, x, y, size, turn=0.0, up=0.0):
    """A thing out of their lair on the slab, size times as big as in the fight, and all of it on the slab."""
    if half == HALF:
        x, y = x * 1.24, y * 1.24
    a, q = np.radians(turn), U * size / (f.k * U)
    c, s = np.cos(a) * q, np.sin(a) * q
    f.mid[:] = 0
    was = f.g.copy()
    for _ in range(2):
        f.g[:] = 0
        f.put(name, (x / f.k, y / f.k, up / f.k), [c, s, 0], [-s, c, 0], [0, 0, q], (0, 0, 0), None, -1e5, 1e5)
        at = []
        for on, ax, h in zip(((f.g > 0).any((1, 2)), (f.g > 0).any((0, 2))), f.axes(), half):
            ax = ax[on]
            at.append(max(0.4 - h - ax[0], 0) + min(h - 0.4 - ax[-1], 0))
        x, y = x + at[0], y + at[1]
    f.g[:] = np.where(was > 0, was, f.g)


def boss(who, poses):
    (base, tones, cut, seam), k, things = SCENE[who]
    big = who in ("holt", "kell", "sketh")
    half = (18.5, 14.0) if big else HALF
    f = trophies.Figure(k, (60, 60, 68) if big else (56, 60, 62), (0, 0), 3.0)
    path = os.path.join(poses, who + ".json")
    if who == "sketh":                                   # one model: they never had a fight body of parts
        a = np.radians(70)
        c, s = np.cos(a) * U, np.sin(a) * U
        f.fitted(lambda: f.put("vx_vh_sketh", (0, 0, 0), [c, s, 0], [-s, c, 0], [0, 0, U], (0, 0, 0), None, -1e5, 1e5), half)
    elif who in PLANTED:
        f.fitted(lambda: planted(f, path, *PLANTED[who]), half)
    else:
        f.pose(path, half)
    if who == "king":
        court(f)
    for t in things:
        lay(f, half, *t)
    ground(f, base, tones, cut, 21 + len(who), half, seam)
    return f.done(half)


PLANTED = {"king": ("vx_king_sword", (-0.06, -0.10, -0.99)), "kell": ("vx_kell_hammer", (-0.16, -0.06, 0.98))}


def planted(f, path, thing, way):
    """What they hold is longer than the slab is deep: it stands on the stone, the way it points given, instead of
    out over the edge."""
    with open(path) as src:
        parts = json.load(src)["parts"]
    way = np.array(way) / np.linalg.norm(way)
    flat = np.array([0.94, 0.34, 0.0])
    flat -= way * (flat @ way)
    flat /= np.linalg.norm(flat)
    for p in parts:
        if p[0].startswith(thing):
            p[2], p[3], p[4] = way * U, flat * U, np.cross(way, flat) * U
            if way[2] < 0:
                p[8] = p[1][2] / U + 0.5                 # the rest of it is in the stone
        was = f.g.copy()
        f.put(*p)
        if p[0].endswith("_head"):
            f.head = f.g != was
    f.beast = f.g > 0


def court(f):
    """The Crownless King is black iron all over, in tones that turn to noise at this size: his toy keeps two, each
    in one piece, with pale horns and a redder cape, and stands before a broken arch of grey stone that shows them."""
    X, Y, Z = f.grid()
    was = f.g.copy()
    iron = f.on("ck_iron", "ck_iron2", "ck_edge")
    lit = np.pad((was == V.M["ck_edge"]) * 1.0 + (was == V.M["ck_iron"]) * 0.5, 2)
    many = np.pad(iron * 1.0, 2)
    for a in range(3):                                   # what most of the iron about a cell is
        lit, many = (sum(np.roll(q, k, a) for k in (-2, -1, 0, 1, 2)) for q in (lit, many))
    share = (lit / np.maximum(many, 1))[2:-2, 2:-2, 2:-2]
    f.g[iron] = V.M["ck_iron2"]
    f.g[iron & (share > 0.40)] = V.M["ck_iron"]
    top = iron & (np.pad(was, ((0, 0), (0, 0), (0, 1)))[:, :, 1:] == 0)                    # light on what faces up
    f.g[top & (share > 0.34)] = V.M["ck_edge"]
    hot = f.on("ck_ember", "ck_ember2")
    near = np.pad(hot * 1, 1)
    for a in range(3):
        near = sum(np.roll(near, k, a) for k in (-1, 0, 1))
    hot &= (near[1:-1, 1:-1, 1:-1] < 11) & ~f.head                                                   # sparks: only whole cracks glow
    f.g[hot] = V.M["ck_iron2"]
    for a, b in (("ck_horn", "ivory"), ("ck_cape", "red2"), ("ck_ember2", "ck_ember")):
        f.g[was == V.M[a]] = V.M[b]
    n = f.flat_noise(3, 8)
    r = np.hypot(X, np.maximum(Z - 31.0, 0))
    wall = (np.abs(Y + 9.4) < 1.2) & (r < 10.8) & (Z > 2.5) & (Z < 42 - 7 * (X > 5.5) - 2.5 * n) & (f.g == 0)
    f.g[wall] = V.M["steel2"]
    row = np.floor(Z / 4.6)
    joint = (Z % 4.6 < 0.4) | ((X + 3.1 * (row % 2)) % 6.2 < 0.4)
    f.g[wall & joint] = V.M["gunmetal"]
    f.g[wall & (r > 9.6)] = V.M["steel"]


def main():
    args, fast, poses = sys.argv[1:], "--fast" in sys.argv, None
    if "--poses" in args:
        i = args.index("--poses")
        poses = args[i + 1]
        del args[i:i + 2]
    want = [a for a in args if not a.startswith("--")]
    for n in want or (SCENE if poses else MODELS):
        m, name = (boss(n, poses), "vx_pd_boss_" + n) if poses else (MODELS[n](), n)
        man = m.export(name, blend=not fast, preview=not fast)
        print(name, m.g.shape, "img", man["w"] * (1 + man["depth"]), man["h"])


if __name__ == "__main__":
    main()
