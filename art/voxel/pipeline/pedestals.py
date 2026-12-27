"""The museum's pedestals, one kind for each kind of boss (stations/museum_hall.gd),
and the outlaws' toy figures (made like trophies.py, from godot/tools/outlaw_pose.gd).

    python3 art/voxel/pipeline/pedestals.py [names...] [--fast]
    python3 art/voxel/pipeline/pedestals.py --poses /tmp/poses king ... [--fast]

  vx_mu_ped_space, _gold     giants of space: the widest, a two-step oval of dark metal, light in its rims
  vx_mu_ped_outlaw, _gold    outlaws: a slim column, waist high
  vx_mu_ped_<concord rust vharr>  story bosses: a stepped plinth in their faction's colours
  vx_mu_out_<who>            an outlaw or story boss as a toy

The giants of planets keep trophies.py's stand. y here is a model's own: front is -y.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer  # noqa: E402
import trophies  # noqa: E402
import voxlib as V  # noqa: E402

K = finer.K


def oval(m, w, d, p=2.6):
    X, Y = K.xy(m)
    return lambda g=0.0: (np.abs(X) / (w / 2 - g)) ** p + (np.abs(Y) / (d / 2 - g)) ** p < 1


def plate(m, y, z, w, h, gold):
    m.box(-w, y - 0.5, z, w, y + 2.5, z + h, "umbra_black" if gold else "steel2")
    m.box(-w + 0.8, y - 1, z + 0.8, w - 0.8, y, z + h - 0.8, "gold" if not gold else "gold2")
    for k, q in enumerate((0.62, 0.4)):
        m.box(-w * q, y - 1.5, z + h * (0.62 - 0.3 * k) - 0.3, w * q, y - 1, z + h * (0.62 - 0.3 * k) + 0.4, "bark2")


SPACE = (68, 52, 17)                                     # how wide and deep it is, and how high its top


def space(gold=False):
    w, d, h = SPACE
    m = finer.Model(w + 4, d + 4, h + 2)
    m.soft = False
    X, Y = K.xy(m)
    a, b, lip, glow = ("umbra_black", "umbra_black2", "gold2", "lamp_amber") if gold else ("gunmetal2", "gunmetal", "steel2", "lamp_blue")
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
    plate(m, -hd + 0.6, 7.2, 11, 6, gold)
    return m


OUT_H = 21


def outlaw(gold=False):
    h = OUT_H
    m = finer.Model(30, 30, h + 2)
    m.soft = False
    a, b, lip, glow = ("umbra_black", "umbra_black2", "gold2", "lamp_amber") if gold else ("bark2", "bark", "brass", "lamp_amber")
    m.block(-13, -13, 0, 13, 13, 1.5, "gunmetal2", 2)
    m.block(-12, -12, 1.5, 12, 12, 3, lip, 2)
    m.block(-9.5, -9.5, 3, 9.5, 9.5, h - 4, a, 1.5)
    n = finer.noise3(m.g.shape, 14, 5)
    X, Y, Z = m._grid()
    m.fill((m.g == V.M[a]) & (np.sin(X * 1.6 + n * 5) > 0.45), b)           # upright grain
    for s in (-1, 1):                                    # a brass strip up each corner
        for t in (-1, 1):
            m.block(s * 9.4 - 0.9, t * 9.4 - 0.9, 3, s * 9.4 + 0.9, t * 9.4 + 0.9, h - 4, lip, 0.8)
    m.block(-11, -11, h - 4, 11, 11, h - 3.5, glow, 2)
    m.block(-12.5, -12.5, h - 3.5, 12.5, 12.5, h - 0.5, "gunmetal2" if not gold else "gold", 2.5)
    m.block(-12.5, -12.5, h - 1, 12.5, 12.5, h, lip, 2.5)
    m.block(-11.7, -11.7, h - 1, 11.7, 11.7, h, "smoke_dark", 2.2)
    plate(m, -9.4, 8, 6.2, 5.5, gold)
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
    plate(m, -STORY[2][1] / 2 + 0.2, STORY[1][2] + 1.4, 9, 5.5, False)
    return m


DAY = dict(wall="helix_white", wall2="helix_white2", foot="wood_warm", rail="wood_warm2", edge="brass", floor="ivory", floor2="atlas_cream", bed="corv_navy", bed2="corv_navy2")
WELL = (9.2, 6.4)                                        # half the round glass floor, in tiles


def alcove():
    """The wall behind one outlaw: an arch lined in deep blue, lit from below, half a column at each side."""
    s, w = DAY, 68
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
        for grow, mat, front, back in ((2.0, s["edge"], -4, -2.5), (0.0, 0, -9, 3.5), (0.0, s["bed"], 3.5, 4.5)):
            r = 22.0 + grow
            on = (np.abs(X - c) < r) & (Z > 4.5 - grow) & ((Z < 26) | (np.hypot(X - c, (Z - 26) * r / (12 + grow)) < r)) & (Y > front) & (Y < back)
            m.fill(on, mat)
        ray = (np.abs((X - c) % 5.5 - 2.75) < 0.4) & (m.g == V.M[s["bed"]])
        m.fill(ray, s["bed2"])
        m.box(c - 20, 2.5, 4.5, c + 20, 3.5, 5, "lamp_amber")
        m.box(c - 3, -5, 36.5, c + 3, -3, 39.5, "gold")
        m.box(c - 2, -5.5, 37.2, c + 2, -5, 38.8, "gold2")
    for c in (-a, a):                                    # half a column at each side: the next one has the other
        m.box(c - 4, -6, 0, c + 4, -3, 42, s["wall"])
        m.box(c - 5, -7, 0, c + 5, -3, 3.5, s["foot"])
        m.box(c - 5, -7, 38.5, c + 5, -3, 40.5, s["edge"])
        m.box(c - 1.5, -6.5, 28, c + 1.5, -6, 33, "lamp_amber")
    return m


def well():
    """The rim of the glass floor and its brass bars; space shows between them."""
    a, b = WELL[0] * 16, WELL[1] * 16
    m = finer.Model(2 * a + 212, 2 * b + 212, 4)
    m.soft = False
    X, Y = K.xy(m)
    q = np.hypot(X / a, Y / b)
    far = (q - 1) * q / np.maximum(np.hypot(X / a ** 2, Y / b ** 2), 1e-9)      # voxels out from the edge
    ang = np.arctan2(Y / b, X / a)
    band = lambda lo, hi: (far > lo) & (far < hi)
    m.col(band(0, 25), 0, 1.5, DAY["floor2"])
    blocks = np.abs((ang * 40 / np.pi) % 1 - 0.5) > 0.47
    m.col(band(9, 25) & blocks, 1, 1.5, DAY["floor"])
    stars = np.random.default_rng(4)
    m.col(band(24, 104), 0, 1, "umbra_black2")             # the dark round the giants of space stand on
    m.col(band(24, 104) & ~blocks, 0.5, 1, "corv_navy2")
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
    for r in (0.34, 0.70):                               # rings and spokes
        m.col(np.abs(q - r) * min(a, b) < 0.8, 0, 1.5, "brass")
    spoke = np.abs(np.sin(ang * 5)) * q * min(a, b) / 5 < 0.75
    m.col(spoke & (q > 0.34) & (q < 1), 0, 1.5, "brass")
    m.col(q < 0.05, 0, 2, "gold")
    return m


RACK = [(-42.5 + 17 * i, 4.5 + 4.5 * i) for i in range(6)]     # the great hall's ship shelves, front to back: middle, height
RACK_W = 34


def rack(end=False):
    """museum.py's rack for toys nearly twice as long: six places deep."""
    import museum
    s, w = museum.STYLES["day"], 3 if end else RACK_W
    m = finer.Model(w, 108, 36 if end else 29)
    m.soft = False
    back = 53
    for y, z in RACK:
        f = y - 8.5
        if end:
            m.box(-1.5, f - 0.5, 0, 1.5, back, z + 3, s["case2"])
            m.box(-1.5, f - 0.5, z + 2.5, 1.5, f + 17, z + 3, s["edge"])
            m.box(-0.5, f - 1, z - 1, 0.5, f - 0.5, z + 1.5, s["lamp"])
            continue
        m.box(-w / 2, f, 0, w / 2, back, z, s["case"])
        m.box(-w / 2, f, z - 0.5, w / 2, back, z, s["top"])
        m.box(-w / 2, f, z - 0.5, w / 2, f + 1, z, s["edge"])
        m.box(-w / 2, f - 0.5, z - 2, w / 2, f, z - 1.5, s["lamp"])
        m.box(-w / 2 + 1, f + 2, z - 0.5, w / 2 - 1, f + 15.5, z, s["bed"])
    if end:
        m.box(-1.5, 48, 28, 1.5, back, 34, s["case2"])
        m.dot(0, 50, 34, "gold", 1.4)
    return m


MODELS = {"rack": rack, "rack_end": lambda: rack(True), "alcove": alcove, "well": well, "space": space, "space_gold": lambda: space(True), "outlaw": outlaw, "outlaw_gold": lambda: outlaw(True)}
MODELS.update({f: (lambda f=f: story(f)) for f in FACTIONS})

# ------------------------------------------------------------- the outlaws

HALF = (11.0, 11.0)


def ground(f, base, tones, cut, seed, half=HALF):
    """A round-cornered slab of their own floor on the column's top."""
    X, Y, Z = f.grid()
    f.top, f.edge = None, trophies.rim(X, Y, half, 2.0)
    n, fine = f.flat_noise(6, seed), f.flat_noise(1.6, seed + 1)
    on = (f.edge < 0) & (Z < 3.0) & (f.g == 0)
    f.g[on] = V.M[base]
    t = np.broadcast_to(0.55 * n + 0.45 * fine, on.shape)
    seam = np.broadcast_to((np.abs(X % 5.6 - 2.8) < 0.22) | (np.abs((Y + 1) % 5.6 - 2.8) < 0.22), on.shape)
    f.g[on & (Z > 2.2) & (t > 0.72)] = V.M[tones[0]]
    f.g[on & (Z > 2.2) & seam] = V.M[tones[1]]
    f.g[on & (Z < 1.8) & (f.edge > -0.8)] = V.M[cut]


def king(pose):
    """The Crownless King, his keel in the deck of the hall that kneels, two fires by him."""
    f = trophies.Figure(0.72, (36, 34, 52), (0, 2), 3.0)
    f.pose(pose)
    X, Y, Z = f.grid()
    k = 0.95
    for s in (-1, 1):
        f.put("vx_king_brazier_1", (s * 18.5, -12, 0), [k, 0, 0], [0, k, 0], [0, 0, k], (0, 0, 0), None, -1e5, 1e5)
    n = f.flat_noise(4, 5)
    ground(f, "steel", ("steel2", "steel2"), "ck_iron", 11)                 # pale ash: he is all black
    strip = (np.abs(X) < 4.2) & (Y > -3) & (f.edge < -0.4) & (Z > 2.4) & (Z < 3.0)
    f.g[np.broadcast_to(strip, f.g.shape) & (f.g > 0)] = V.M["ck_cape"]
    seam = (np.abs(((X * 0.8 + Y) % 5.2) - 2.6) < 0.22) | (np.abs(((X * 0.9 - Y * 0.7) % 7.0) - 3.5) < 0.2)
    crack = np.broadcast_to(seam & (n > 0.56) & (Z > 2.2) & (Z < 3.0) & (f.edge < 0) & (np.abs(X) > 4.4), f.g.shape)
    f.g[crack & (f.g > 0)] = V.M["ck_ember"]
    return f.done()


FLOORS = {"ivy": ("wood_warm2", "bark", "bark2"), "dax": ("steel2", "gunmetal", "rust2"), "keeper": ("ter_rego2", "rock2", "rock3"), "vale": ("ivory2", "atlas_cream", "steel2"), "greenwing": ("atlas_green2", "atlas_green", "bark2"),
          "marshal": ("helix_white2", "ivory2", "steel"), "malo": ("red2", "bark", "bark2"), "thorn": ("atlas_green", "bark", "bark2"), "vesna": ("corv_navy", "corv_navy2", "gunmetal2"), "warden": ("ter_basalt", "umbra_black", "red2"),
          "holt": ("helix_white2", "steel", "corv_navy"), "kell": ("gunmetal", "rust2", "bark2")}


def plain(who, pose):
    """A first draft: the boss on a patch of floor, its scene still to come."""
    big = who in ("holt", "kell")
    f = trophies.Figure({"kell": 0.66, "holt": 1.0, "warden": 0.6, "keeper": 0.72, "greenwing": 0.7, "malo": 0.76}.get(who, 0.82), (44, 34, 60) if big else (34, 32, 48), (0, 0), 3.0)
    f.pose(pose)
    a, b, c = FLOORS[who]
    ground(f, a, (b, c), c, 21, (18.5, 14.0) if big else HALF)
    return f.done()


def main():
    args, fast, poses = sys.argv[1:], "--fast" in sys.argv, None
    if "--poses" in args:
        i = args.index("--poses")
        poses = args[i + 1]
        del args[i:i + 2]
    want = [a for a in args if not a.startswith("--")]
    for n in want or MODELS:
        if poses:
            p = os.path.join(poses, n + ".json")
            m, name = (king(p) if n == "king" else plain(n, p)), "vx_mu_out_" + n
        else:
            m, name = MODELS[n](), "vx_mu_ped_" + n
        man = m.export(name, blend=not fast, preview=not fast)
        print(name, m.g.shape, "img", man["w"] * (1 + man["depth"]), man["h"])


if __name__ == "__main__":
    main()
