"""Galaxy at Large: GRAVELOCK PRISON kit (stations/prison.gd). The prison is
cut into an asteroid: the working tunnels are raw rock (rough floors, rock
faces for walls, steel mine props, sodium work lamps, ore carts) and only
the cell block, commissary and mess are poured concrete with painted guide
lines, cell fronts and a guard post. Star Citizen's prison mine is the
reference, in our own style.

Run from the repo root:
    python3 art/voxel/pipeline/prison.py [names...] [--fast]

Same grid and axes as interior.py and ship_interior.py: a floor tile is
16x16 voxels, x = east, +y voxel = NORTH, z = up; the camera sees top faces
and SOUTH (-y) faces. The walls match the station wall pieces the site
builder places (vx_int_hull_ew 16x6, vx_int_hull_ns 6x16, vx_int_wall_low
16x4), so the prison swaps them in place:

vx_pr_rock_floor(_v2.._v5)  cave floor: uneven rock, grit, cracks; one
                            variant with rubble
vx_pr_conc(_v2.._v4)        cell block concrete: big slabs; variants with a
                            yellow guide line, a drain, an inmate stencil
vx_pr_keepout               doorway into the old workings: red and white
vx_pr_rock_wall(_v2.._v6)   rock face back wall; variants with a steel mine
                            prop, a sodium work lamp, a pipe run, a vein of
                            ore glint, a painted level number
vx_pr_rock_side             rock face side wall
vx_pr_rock_low              rubble lip (front wall)
vx_pr_wall(_v2.._v5)        cell block back wall: concrete over a hazard foot
                            with an orange band; variants: camera, speaker,
                            floodlight, rules board
vx_pr_cell                  a concrete cell: barred front, orange door frame,
                            number plate, bunk, steel toilet
vx_pr_guard_post            raised guard booth with tinted glass and a
                            searchlight (anchor "light")
vx_pr_ore_cart              ore cart heaped with rock on a stub of rail
vx_pr_floodlight            tripod work light (anchor "lights")
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_lm as KL  # noqa: E402
import kit_rough as KR  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M
WALL_H = 13         # as vx_int_hull_ew (ship_interior.WALL_H)
ROCK = ("rock3", "rock2", "ter_basalt", "rock3", "grime")


def _noise2(sx, sy, seed, cell=4):
    """Smooth value noise on an (sx, sy) grid, 0..1."""
    rnd = np.random.RandomState(seed)
    gx, gy = sx // cell + 2, sy // cell + 2
    g = rnd.rand(gx, gy)
    xs = np.arange(sx) / cell
    ys = np.arange(sy) / cell
    x0 = np.floor(xs).astype(int)
    y0 = np.floor(ys).astype(int)
    fx = (xs - x0)[:, None]
    fy = (ys - y0)[None, :]
    fx = fx * fx * (3 - 2 * fx)
    fy = fy * fy * (3 - 2 * fy)
    a = g[x0][:, y0]
    b = g[x0 + 1][:, y0]
    c = g[x0][:, y0 + 1]
    d = g[x0 + 1][:, y0 + 1]
    return a * (1 - fx) * (1 - fy) + b * fx * (1 - fy) + c * (1 - fx) * fy + d * fx * fy


def _rock_tone(rnd, n):
    """Rock materials for n voxels from noise n (0..1) plus speckle."""
    out = np.where(n < 0.45, M["rock3"], np.where(n < 0.78, M["rock2"], M["ter_basalt"]))
    sp = rnd.rand(*n.shape)
    out = np.where(sp < 0.025, M["rock4"], out)
    out = np.where(sp > 0.985, M["grime"], out)
    return out.astype(np.uint8)


# ================================================================ floors


def _rock_floor(seed):
    """Cave floor: 2-3 voxels of uneven rock, its tone and height from
    noise (edges kept at 2 so tiles meet), fine cracks of soot."""
    m = V.Model(16, 16, 4)
    rnd = np.random.RandomState(seed)
    n = _noise2(16, 16, seed, 4)
    n2 = _noise2(16, 16, seed + 7, 2)
    tone = _rock_tone(rnd, 0.6 * n + 0.4 * n2)
    m.g[:, :, 0] = M["rock3"]
    m.g[:, :, 1] = tone
    bump = (n2 > 0.62) & (rnd.rand(16, 16) < 0.7)
    edge = np.zeros((16, 16), bool)
    edge[[0, -1], :] = True
    edge[:, [0, -1]] = True
    m.g[:, :, 2] = np.where(bump & ~edge, tone, 0)
    # a crack or two
    for _ in range(rnd.randint(1, 3)):
        x, y = rnd.randint(2, 14), rnd.randint(2, 14)
        for _s in range(rnd.randint(4, 9)):
            if 0 <= x < 16 and 0 <= y < 16:
                m.g[x, y, 2] = 0
                m.g[x, y, 1] = M["soot"]
            x += rnd.randint(-1, 2)
            y += rnd.choice((-1, 1))
    return m, rnd


def build_rock_floor(feature=None, seed=1):
    def b():
        m, rnd = _rock_floor(seed)
        if feature == "rubble":
            for _ in range(5):
                x, y = rnd.randint(2, 14), rnd.randint(2, 14)
                m.g[x, y, 2] = M["rock4"]
                if rnd.rand() < 0.5 and x + 1 < 16:
                    m.g[x + 1, y, 2] = M["rock2"]
                if rnd.rand() < 0.35:
                    m.g[x, y, 3] = M["rock1"]
        return m
    b.__doc__ = "Cave floor (%s)." % (feature or "plain")
    return b


def _slab_conc(m, seam=True):
    m.box(-8, -8, 0, 8, 8, 2, "ter_conc2")
    X, Y = K.xy(m)
    gu, gv = np.floor(X + 8).astype(int), np.floor(Y + 8).astype(int)
    if seam:
        m.paint_top((gu == 0) | (gv == 0), "hdeck3")
    return gu, gv


def build_conc(feature=None, seed=1):
    def b():
        m = V.Model(16, 16, 4)       # depth 4 like the station floors (the shader lights by depth)
        gu, gv = _slab_conc(m)
        rnd = np.random.RandomState(seed)
        m.paint_top(rnd.rand(16, 16) < 0.08, "ter_rego2")
        m.paint_top(rnd.rand(16, 16) < 0.03, "hdeck3")
        if feature == "line":
            m.paint_top((gv >= 6) & (gv <= 7), "ter_paint")
        elif feature == "drain":
            msk = K.rect_mask(m, -3, -3, 3, 3)
            m.paint_top(msk, "dark")
            m.paint_top(msk & ((gu % 2) == 0), "gunmetal")
            m.paint_top(K.ring_of_rect(m, -3, -3, 3, 3), "steel2")
        elif feature == "stencil":
            # a painted bay number block: an orange box with a white bar
            m.paint_top(K.rect_mask(m, -5, -3, 5, 3), "orange")
            m.paint_top(K.rect_mask(m, -3, -1, 3, 1), "stencil")
        return m
    b.__doc__ = "Cell block concrete (%s)." % (feature or "plain")
    return b


def build_keepout():
    """Doorway into the off-limits old workings: red and white stripes."""
    m = V.Model(16, 16, 4)
    m.box(-8, -8, 0, 8, 8, 2, "hdeck2")
    X, Y = K.xy(m)
    band = (np.floor((X + Y + 16) / 3).astype(int) % 2) == 0
    m.paint_top(band, "war_red")
    m.paint_top(~band, "stencil")
    m.paint_top(K.ring_of_rect(m, -8, -8, 8, 8), "hazard_k")
    return m


# ================================================================ walls


def _rock_face(L, D, H, seed, front=-1):
    """L x D x H rock face. The face toward front (-1: south, the room)
    bulges and recedes by noise; the top is jagged."""
    m = V.Model(L, D, H)
    rnd = np.random.RandomState(seed)
    n = _noise2(L, H, seed, 3)
    top = _noise2(L, D, seed + 3, 3)
    for i in range(L):
        for j in range(D):
            h = int(H - 3 + round(top[i, j] * 3))
            m.g[i, j, :h] = M["rock3"]
    # carve the room face: depth from noise per (x, z)
    for i in range(L):
        for k in range(H):
            depth = int(round(n[i, k] * 2.2))
            for d in range(depth):
                j = d if front < 0 else D - 1 - d
                if k > 0:
                    m.g[i, j, k] = 0
    # strata tones on every solid voxel
    z = np.arange(H)[None, None, :]
    band = (z + (np.arange(L)[:, None, None] // 5)) % 5
    tone = np.choose(band % 4, [M["rock3"], M["rock2"], M["ter_basalt"], M["rock2"]]).astype(np.uint8)
    tone = np.broadcast_to(tone, m.g.shape)
    occ = m.g != 0
    m.g[occ] = tone[occ]
    sp = rnd.rand(*m.g.shape)
    m.g[occ & (sp < 0.07)] = M["rock4"]
    m.g[occ & (sp > 0.95)] = M["grime"]
    # dust on the tops
    h = m.heights()
    for (i, j) in zip(*np.nonzero(h > 0)):
        if rnd.rand() < 0.4:
            m.g[i, j, h[i, j] - 1] = M["rock4"]
    return m, rnd


def _front_j(m, i, k):
    """First solid voxel from the south at column i, layer k."""
    col = np.nonzero(m.g[i, :, k])[0]
    return int(col[0]) if len(col) else None


def build_rock_wall(feature=None, seed=1):
    def b():
        m, rnd = _rock_face(16, 6, WALL_H, seed)
        L = KL.Lights()
        if feature == "prop":
            # steel mine prop: two posts and a cap beam with hazard ends
            for x in (-7, 5):
                m.box(x, -3, 0, x + 2, -1, WALL_H - 1, "war_gun2")
                m.box(x, -3, 0, x + 2, -2, 2, "hazard")
            m.box(-7, -3, WALL_H - 2, 7, 0, WALL_H, "war_gun")
            m.g[:, 0, WALL_H - 1] = M["steel2"]
        elif feature == "lamp":
            # sodium work lamp on a bracket, its cable down the rock
            m.box(-1, -3, 8, 1, -1, 9, "gunmetal")
            L.add(m, 0.5, -2.5, 9, "lamp_amber")
            L.add(m, -0.5, -2.5, 9, "lamp_amber")
            for k in range(1, 8):
                j = _front_j(m, 10, k)
                if j is not None and j > 0:
                    m.g[10, j - 1, k] = M["dark"]
        elif feature == "pipe":
            m.box(-8, -3, 4, 8, -2, 5, "pipe")
            for x in (-6, 2):
                m.box(x, -3, 3, x + 1, -2, 6, "steel2")
        elif feature == "ore":
            # a glinting vein through the face (warm copper and brass)
            for i in range(16):
                k = int(4 + 3 * np.sin(i * 0.5 + seed))
                for kk in (k, k + 1):
                    j = _front_j(m, i, kk)
                    if j is not None and rnd.rand() < 0.8:
                        m.g[i, j, kk] = M["copper"] if rnd.rand() < 0.6 else M["brass"]
        elif feature == "level":
            # a stencilled level marker sprayed on the rock
            for i in range(5, 11):
                for k in range(6, 10):
                    j = _front_j(m, i, k)
                    if j is not None:
                        m.g[i, j, k] = M["stencil"] if (k in (6, 9) or i in (5, 10)) else M["rock3"]
            for k in range(7, 9):
                j = _front_j(m, 8, k)
                if j is not None:
                    m.g[8, j, k] = M["stencil"]
        L.finish(m, beacon=False)
        return m
    b.__doc__ = "Rock face back wall (%s)." % (feature or "plain")
    return b


def build_rock_side():
    a, _rnd = _rock_face(16, 6, WALL_H, 77)
    m = V.Model(6, 16, WALL_H)
    m.g = np.ascontiguousarray(a.g.transpose(1, 0, 2))
    return m


def build_rock_low():
    """Rubble lip along the south edge (the cutaway front wall)."""
    m = V.Model(16, 4, 7)
    rnd = np.random.RandomState(91)
    n = _noise2(16, 4, 91, 3)
    for i in range(16):
        for j in range(4):
            h = 3 + int(round(n[i, j] * 3))
            m.g[i, j, :h] = M["rock3"]
    occ = m.g != 0
    sp = rnd.rand(*m.g.shape)
    m.g[occ & (sp < 0.35)] = M["rock2"]
    m.g[occ & (sp > 0.85)] = M["rock4"]
    return m


def _conc_wall(m):
    """Cell block back wall: concrete over a hazard foot, an orange band
    (the slot colour: the prison paints it its own orange), stencilled
    block number marks and a steel coping."""
    m.box(-8, -3, 0, 8, 3, WALL_H, "hdeck2")
    X, _Y = K.xy(m)
    m.g[:, 0, 0:2] = M["hazard"]
    for i in range(16):
        if (i // 2) % 2:
            m.g[i, 0, 0:2] = M["hazard_k"]
    m.g[:, 0, 5:7] = M["orange"]
    m.g[:, 0, 7] = M["orange2"]
    for i in range(0, 16, 8):
        m.g[i, 0, 2:WALL_H - 1] = M["floor3"]
    m.g[:, :, WALL_H - 1] = M["steel2"]
    m.g[:, 0, WALL_H - 1] = M["steel"]
    return m


def build_wall(feature=None):
    def b():
        m = V.Model(16, 6, WALL_H)
        _conc_wall(m)
        L = KL.Lights()
        if feature == "camera":
            m.box(3, -3, 10, 6, -2, 11, "gunmetal")
            K.vox(m, 3.5, -2.5, 10, "dark")
            L.add(m, 5.5, -2.5, 11, "lamp_red")
        elif feature == "speaker":
            m.box(-3, -3, 9, 2, -2, 11, "gunmetal2")
            for x in (-2, 0):
                K.vox(m, x + 0.5, -2.5, 10, "dark")
        elif feature == "flood":
            m.box(-3, -3, 10, 3, -1, 12, "gunmetal")
            for x in (-2, -1, 0, 1, 2):
                L.add(m, x + 0.5, -2.5, 11, "lamp_white")
        elif feature == "board":
            # rules board: a framed screen of cyan lines
            m.box(-5, -3, 8, 5, -2, 12, "gunmetal")
            m.box(-4, -3, 9, 4, -2, 11, "dark")
            for k in (9, 11):
                m.box(-4, -3, k, 2, -2, k + 1, "cyan_dim")
            m.box(-4, -3, 10, 3, -2, 11, "cyan")
        L.finish(m, beacon=False)
        return m
    b.__doc__ = "Cell block wall (%s)." % (feature or "plain")
    return b


# ================================================================ props


def build_cell():
    """A concrete cell, 2 tiles wide: thick side walls, a barred front with
    an orange door frame and number plate, bunk and steel toilet inside.
    The roof is off so the camera sees in."""
    m = V.Model(30, 22, 20)
    L = KL.Lights()
    m.box(-15, -11, 0, 15, 11, 1, "hdeck2")
    # walls: back and sides, concrete with a steel coping
    m.box(-15, 8, 0, 15, 11, 20, "hdeck2")
    m.box(-15, -11, 0, -13, 11, 20, "hdeck2")
    m.box(13, -11, 0, 15, 11, 20, "hdeck2")
    m.paint_top(K.rect_mask(m, -15, -11, 15, 11), "steel2")
    # front: a sill, bars, a header with the number plate
    m.box(-13, -11, 0, 13, -10, 2, "gunmetal")
    for x in range(-12, 13, 2):
        m.box(x, -11, 2, x + 1, -10, 16, "bare_metal")
    m.box(-13, -11, 16, 13, -9, 20, "hdeck2")
    m.box(-13, -11, 17, 13, -10, 18, "orange")
    m.box(-3, -11, 18, 3, -10, 19, "stencil")
    # the door: an orange frame round a third of the front
    for x in (3, 9):
        m.box(x, -11, 1, x + 1, -10, 17, "orange")
    m.box(3, -11, 15, 10, -10, 16, "orange2")
    L.add(m, 11.5, -10.5, 14, "lamp_red")
    # bunk on the west wall: a steel shelf with a grey mattress
    m.box(-12, -6, 1, -4, 7, 5, "steel2")
    m.box(-12, -5, 5, -4, 6, 6, "ter_conc2")
    m.box(-12, 4, 6, -4, 6, 7, "white2")
    # steel toilet and basin on the back wall
    m.box(6, 3, 1, 10, 7, 5, "bare_metal")
    m.box(7, 4, 4, 9, 6, 5, "dark")
    m.box(1, 6, 7, 4, 7, 9, "bare_metal")
    L.finish(m, beacon=False)
    return m


def build_guard_post():
    """Raised guard booth on four legs: tinted glass on every side, a red
    roof light and a searchlight on a yoke facing south."""
    m = V.Model(24, 20, 34)
    L = KL.Lights()
    for x in (-10, 8):
        for y in (-8, 6):
            m.box(x, y, 0, x + 1, y + 1, 18, "war_gun2")
            m.box(x, y, 0, x + 1, y + 1, 1, "hazard")
    # cross bracing and a ladder on the east
    m.box(-10, -8, 8, 9, -7, 9, "gunmetal")
    m.box(-10, 6, 8, 9, 7, 9, "gunmetal")
    K.ladder(m, 10, -3, 11, 3, along="y")
    for z in range(1, 18, 3):
        m.box(10, -2, z, 11, 2, z + 1, "steel")
    # booth
    m.box(-11, -9, 18, 11, 9, 20, "war_gun")
    m.box(-11, -9, 20, 11, 9, 28, "glass")
    m.box(-10, -8, 20, 10, 8, 28, "dark")
    m.box(-11, -9, 21, 11, 9, 22, "gunmetal")
    for x in (-11, 10):
        for y in (-9, 8):
            m.box(x, y, 20, x + 1, y + 1, 30, "war_gun2")
    m.box(-12, -10, 29, 12, 10, 31, "war_gun2")
    m.box(-12, -10, 30, 12, -9, 31, "orange")
    m.paint_top(K.rect_mask(m, -10, -8, 10, 8), "war_gun")
    L.add(m, 0.5, 0.5, 32, "lamp_red")
    # the searchlight on the south edge
    m.box(-2, -12, 28, 2, -9, 31, "gunmetal")
    for x in (-1, 0, 1):
        L.add(m, x + 0.5, -9.5, 29, "lamp_white")
    m.anchor("light", 0, -10)
    L.finish(m, beacon=False)
    return m


def build_ore_cart():
    """An ore cart heaped with rock on a stub of rail."""
    m = V.Model(18, 12, 12)
    m.box(-9, -4, 0, 9, -3, 1, "bare_metal")
    m.box(-9, 2, 0, 9, 3, 1, "bare_metal")
    for x in (-8, -3, 2, 7):
        m.box(x, -5, 0, x + 1, 4, 1, "rusty")
    for x in (-6, 4):
        for y in (-4, 2):
            m.box(x, y, 1, x + 2, y + 1, 3, "dark")
    m.box(-7, -5, 3, 7, 4, 9, "war_gun2")
    m.box(-6, -4, 4, 6, 3, 9, "rock3")
    m.box(-7, -5, 7, 7, -4, 8, "hazard")
    rnd = np.random.RandomState(5)
    for i in range(m.sx):
        for j in range(m.sy):
            x, y = i - 9 + 0.5, j - 6 + 0.5
            if -6 <= x <= 6 and -4 <= y <= 3:
                h = 9 + int(2 * (1 - (abs(x) / 7) ** 2 - (abs(y) / 5) ** 2) + rnd.rand())
                m.g[i, j, 9:max(9, h)] = M["rock2"] if rnd.rand() < 0.5 else M["rock4"]
    return m


def build_floodlight():
    """Tripod work light: three legs, a mast and a bar of white lamps."""
    m = V.Model(10, 10, 22)
    L = KL.Lights()
    for (x, y) in ((-4, -3), (3, -3), (0, 3)):
        m.box(x, y, 0, x + 1, y + 1, 1, "hazard")
        m.box(x, y, 1, x + 1, y + 1, 6, "gunmetal")
    m.box(-1, -1, 4, 1, 1, 6, "gunmetal2")
    m.box(-1, -1, 6, 0, 0, 18, "steel2")
    m.box(-4, -1, 18, 4, 0, 21, "gunmetal")
    for x in (-3, -1, 1, 3):
        L.add(m, x + 0.5, -1.5, 19, "lamp_white")
    L.finish(m, beacon=False)
    return m


# ================================================================ table

MODELS = {
    "vx_pr_keepout": build_keepout,
    "vx_pr_rock_side": KR.wrap(build_rock_side, seed=301, grow_by=0, chip=0.0, bump=0.0, dapple=0.15, light=0.3),
    "vx_pr_rock_low": build_rock_low,
    "vx_pr_cell": KR.finished(build_cell, seed=310, dapple=0.15, nick=0.02, shade=0.4),
    "vx_pr_guard_post": KR.finished(build_guard_post, seed=311, dapple=0.15, nick=0.02, shade=0.4),
    "vx_pr_ore_cart": KR.finished(build_ore_cart, seed=312, dapple=0.2, nick=0.04, shade=0.4),
    "vx_pr_floodlight": build_floodlight,
}
MODELS["vx_pr_rock_floor"] = build_rock_floor(None, 201)
for _k, (_f, _s) in enumerate(((None, 202), (None, 207), (None, 208), ("rubble", 203))):
    MODELS["vx_pr_rock_floor_v%d" % (_k + 2)] = build_rock_floor(_f, _s)
MODELS["vx_pr_conc"] = build_conc(None, 221)
for _k, (_f, _s) in enumerate((("line", 222), ("drain", 223), ("stencil", 224))):
    MODELS["vx_pr_conc_v%d" % (_k + 2)] = build_conc(_f, _s)
MODELS["vx_pr_rock_wall"] = build_rock_wall(None, 241)
for _k, (_f, _s) in enumerate((("prop", 242), ("lamp", 243), ("pipe", 244), ("ore", 245), ("level", 246))):
    MODELS["vx_pr_rock_wall_v%d" % (_k + 2)] = build_rock_wall(_f, _s)
MODELS["vx_pr_wall"] = build_wall(None)
for _k, _f in enumerate(("camera", "speaker", "flood", "board")):
    MODELS["vx_pr_wall_v%d" % (_k + 2)] = KR.wrap(build_wall(_f), seed=260 + _k, grow_by=0, chip=0.0, bump=0.0, dapple=0.1,
                                                  south=0.2, light=0.0)
MODELS["vx_pr_wall"] = KR.wrap(build_wall(None), seed=259, grow_by=0, chip=0.0, bump=0.0, dapple=0.1, south=0.2, light=0.0)


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a if a in MODELS else "vx_pr_" + a for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
