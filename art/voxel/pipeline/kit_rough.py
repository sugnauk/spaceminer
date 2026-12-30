"""Rough voxel finish (v0.29): breaks up flat surfaces the way the hall's
planter tree does, with small uneven bits that catch the light.

The tree reads as solid 3D voxels because almost no two neighbouring
columns share a height or a colour: holes, one-voxel steps, two or three
tones dappled through it. Floors, walls and props built as clean slabs read
as flat paint under the 65 degree camera. These helpers add that texture
to any model after it is built:

    roughen(m, seed)        chips, one-voxel bumps and tone dapple on the top
                            surface (and the south face for upright pieces)
    plate_steps(m, ...)     lifts or sinks whole deck plates by a voxel
    grow(m, dz)             adds headroom so bumps have somewhere to go
    debris(m, mask, z, ..)  loose bits (bolts, chips, grit) lying on a floor

Tones only move to a neighbouring shade of the same material family
(TONE), so a piece keeps its colour scheme and brand tints still work.
Glows, signs and livery (orange slot) are never touched.
"""
import random

import numpy as np

import voxlib as V

M = V.M

# material -> (darker, lighter) neighbouring shades used for dapple
TONE = {
    "oru_plum": ("oru_plum2", "oru_lilac2"),
    "oru_plum2": ("oru_plum3", "oru_plum"),
    "oru_plum3": ("umbra_black", "oru_plum2"),
    "oru_lilac": ("oru_lilac2", "oru_pale"),
    "oru_lilac2": ("oru_plum", "oru_lilac"),
    "oru_indigo": ("oru_indigo2", "oru_plum2"),
    "oru_indigo2": ("oru_plum3", "oru_indigo"),
    "oru_stone": ("oru_stone2", "oru_stone3"),
    "oru_stone2": ("oru_stone", "oru_stone"),
    "oru_stone3": ("oru_stone", "oru_stone"),
    "gunmetal2": ("dark", "gunmetal"),
    "gunmetal": ("gunmetal2", "steel2"),
    "steel2": ("gunmetal", "steel"),
    "steel": ("steel2", "white2"),
    "deck": ("deck2", "steel2"),
    "deck2": ("gunmetal2", "deck"),
    "dark": ("umbra_black", "gunmetal2"),
    "white": ("white2", "ivory"),
    "white2": ("ivory2", "white"),
    "ivory": ("ivory2", "white"),
    "ivory2": ("white2", "ivory"),
    "rusty": ("rust2", "ochre2"),
    "rust2": ("rust", "rusty"),
    "rust": ("rust2", "ochre2"),
    "ochre2": ("rusty", "ochre"),
    "pipe": ("gunmetal", "steel2"),
    "copper": ("rust", "brass"),
    "brass": ("copper", "gold2"),
    "banner": ("olive2", "olive"),
    "olive": ("banner", "atlas_green2"),
    "olive2": ("atlas_green", "banner"),
    "atlas_green": ("olive2", "atlas_green2"),
    "atlas_green2": ("banner", "olive"),
    "ore_grey": ("rock4", "rock2"),
    "rock1": ("rock2", "ore_grey"),
    "rock2": ("rock3", "rock1"),
    "rock3": ("rock4", "rock2"),
    "rock4": ("dark", "rock3"),
    "corv_navy": ("corv_navy2", "gunmetal"),
    "corv_navy2": ("dark", "corv_navy"),
    "war_gun": ("war_gun2", "steel2"),
    "war_gun2": ("dark", "war_gun"),
    "floor": ("floor2", "floor3"),
    "floor2": ("dark", "floor"),
    "floor3": ("floor", "steel2"),
    # v0.35 furniture fabrics, timber and character materials
    "ochre": ("ochre2", "opt_yellow2"),
    "atlas_cream": ("atlas_cream2", "ivory"),
    "atlas_cream2": ("ochre2", "atlas_cream"),
    "war_red": ("war_red2", "red"),
    "war_red2": ("red_dark", "war_red"),
    "red": ("red2", "war_red"),
    "red2": ("red_dark", "red"),
    "red_dark": ("umbra_black", "red2"),
    "teal": ("teal2", "helix_cyan"),
    "teal2": ("corv_navy", "teal"),
    "corv_gold": ("corv_gold2", "gold2"),
    "corv_gold2": ("ochre2", "corv_gold"),
    "opt_yellow": ("opt_yellow2", "corv_gold"),
    "opt_yellow2": ("ochre2", "opt_yellow"),
    "umbra_black": ("umbra_black2", "dark"),
    "umbra_black2": ("umbra_black", "dark"),
    "helix_white": ("helix_white2", "white"),
    "helix_white2": ("white2", "helix_white"),
    "blue": ("blue2", "teal"),
    "blue2": ("corv_navy2", "blue"),
    "hdeck": ("hdeck2", "hdeck3"),
    "hdeck2": ("floor3", "hdeck"),
    "hdeck3": ("hdeck", "steel2"),
    "soot": ("umbra_black", "grime"),
    "grime": ("soot", "rock4"),
}
# livery (colour slot) shades: orange is the slot colour, orange2 the same
# colour at 74% (the shader swaps both), so dapple stays in the wearer's or
# owner's colour
LIVERY = {"orange": ("orange2", "orange"), "orange2": ("orange2", "orange")}
# floor_tile(): the metallic deck tones become matte floor plating (a lit
# metallic top reads as a bright sheet under the station lamps)
FLOOR_MAP = {"deck": "floor", "deck2": "floor2", "gunmetal2": "floor2", "gunmetal": "floor3", "steel2": "floor3"}
# v0.55: loose grit on floors is a faint grey fleck, never dark or rust
FLOOR_GRIT = ("floor3", "steel2")
_TONE_ID = {M[k]: (M[a], M[b]) for k, (a, b) in TONE.items()}
_LIV_ID = {M[k]: (M[a], M[b]) for k, (a, b) in LIVERY.items()}
# never chip, bump or recolour these (lights, screens, livery, hazard paint)
KEEP = {M[k] for k in ("window", "window_dim", "cyan", "cyan_dim", "teal_glow", "teal_glow_dim", "lamp_white",
                       "lamp_amber", "lamp_red", "lamp_green", "lamp_blue", "orange", "orange2", "hazard",
                       "hazard_k", "gold", "glass", "umbra_seam", "green_glow", "red_glow", "furnace", "plasma",
                       "helix_glow", "engine", "tractor", "laser")}


def grow(m, dz=1):
    """Add dz empty layers on top (headroom for bumps). Returns m."""
    m.g = np.concatenate([m.g, np.zeros((m.sx, m.sy, dz), np.uint8)], axis=2)
    m.sz += dz
    return m


def _tone(mat_id, dark):
    t = _TONE_ID.get(int(mat_id))
    if t is None:
        return mat_id
    return t[0] if dark else t[1]


def roughen(m, seed=1, chip=0.05, bump=0.035, dapple=0.22, mask2d=None, base=None, edge=0,
            bump_mats=None, south=0.0, light=0.45):
    """Texture the top surface of m.

    chip:   fraction of columns that lose their top voxel (often in pairs)
    bump:   fraction that gain a voxel (needs headroom: grow() first)
    dapple: fraction recoloured one shade darker or lighter
    mask2d: only these columns (default: every solid column)
    base:   only columns whose top is exactly this height (e.g. the floor
            level, so props on it are left alone)
    edge:   keep this many columns clear of chips and bumps at the borders
            (tiles that must butt cleanly against their neighbours)
    bump_mats: materials for bumps (default: a shade of the column)
    south:  fraction of south-facing (-y) side voxels dappled
    light:  share of the dapple that goes a shade lighter (rest darker)
    """
    rnd = np.random.RandomState(seed)
    h = m.heights()
    sel = h > 0 if mask2d is None else (mask2d & (h > 0))
    if base is not None:
        sel &= h == base
    top = np.zeros(h.shape, np.int32)
    ii, jj = np.nonzero(h)
    top[ii, jj] = m.g[ii, jj, h[ii, jj] - 1]
    keep = np.isin(top, list(KEEP))
    work = sel & ~keep
    inner = work.copy()
    if edge > 0:
        inner[:edge, :] = inner[-edge:, :] = False
        inner[:, :edge] = inner[:, -edge:] = False
    # dapple first (on the existing surface)
    n = rnd.rand(m.sx, m.sy)
    for (i, j) in zip(*np.nonzero(work & (n < dapple))):
        k = h[i, j] - 1
        m.g[i, j, k] = _tone(m.g[i, j, k], dark=n[i, j] < dapple * (1.0 - light))
    # chips: knock the top voxel off, sometimes a neighbour too
    c = rnd.rand(m.sx, m.sy)
    for (i, j) in zip(*np.nonzero(inner & (c < chip))):
        if h[i, j] >= 2:
            m.g[i, j, h[i, j] - 1] = 0
            m.g[i, j, h[i, j] - 2] = _tone(m.g[i, j, h[i, j] - 2], dark=True)
            if rnd.rand() < 0.5:
                di, dj = [(1, 0), (0, 1), (-1, 0), (0, -1)][rnd.randint(4)]
                a, b = i + di, j + dj
                if 0 <= a < m.sx and 0 <= b < m.sy and inner[a, b] and h[a, b] == h[i, j]:
                    m.g[a, b, h[a, b] - 1] = 0
    # bumps: one voxel proud, a shade lighter, sometimes a two-voxel nub
    b = rnd.rand(m.sx, m.sy)
    for (i, j) in zip(*np.nonzero(inner & (b < bump))):
        k = h[i, j]
        if k < m.sz and m.g[i, j, k] == 0 and m.g[i, j, k - 1] != 0:
            if bump_mats:
                m.g[i, j, k] = M[bump_mats[rnd.randint(len(bump_mats))]]
            else:
                m.g[i, j, k] = _tone(m.g[i, j, k - 1], dark=False)
            if rnd.rand() < 0.3:
                di, dj = [(1, 0), (0, 1)][rnd.randint(2)]
                a, bb = i + di, j + dj
                if a < m.sx and bb < m.sy and inner[a, bb] and m.g[a, bb, k] == 0 and m.g[a, bb, k - 1] != 0:
                    m.g[a, bb, k] = m.g[i, j, k]
    if south > 0:
        # the camera sees -y faces: dapple the first solid voxel from -y
        occ = m.g != 0
        first = np.argmax(occ, axis=1)                    # (sx, sz) first j
        any_ = occ.any(axis=1)
        s = rnd.rand(m.sx, m.sz)
        for (i, k) in zip(*np.nonzero(any_ & (s < south))):
            j = first[i, k]
            if int(m.g[i, j, k]) not in KEEP:
                m.g[i, j, k] = _tone(m.g[i, j, k], dark=s[i, k] < south * 0.6)
    return m


def plate_steps(m, cell=8, seed=1, up=0.25, down=0.2, offset=(-8, -8), base=None):
    """Lift (up) or sink (down) whole cell x cell deck plates by one voxel so
    a floor reads as separate heavy plates, not one painted sheet. Plates
    keep a one-voxel seam at their west and south edges."""
    rnd = random.Random(seed)
    h = m.heights()
    X, Y = m.xy()
    ci = np.floor((X - offset[0]) / cell).astype(int)
    cj = np.floor((Y - offset[1]) / cell).astype(int)
    lu = np.floor(X - offset[0]).astype(int) % cell
    lv = np.floor(Y - offset[1]).astype(int) % cell
    body = (lu > 0) & (lv > 0)
    for p in sorted(set(ci.ravel().tolist())):
        for q in sorted(set(cj.ravel().tolist())):
            r = rnd.random()
            plate = (ci == p) & (cj == q) & body & (h > 0)
            if base is not None:
                plate &= h == base
            if r < up:
                for (i, j) in zip(*np.nonzero(plate)):
                    k = h[i, j]
                    if k < m.sz and int(m.g[i, j, k - 1]) not in KEEP:
                        m.g[i, j, k] = m.g[i, j, k - 1]
            elif r < up + down:
                for (i, j) in zip(*np.nonzero(plate)):
                    k = h[i, j] - 1
                    if k >= 1 and int(m.g[i, j, k]) not in KEEP:
                        mat = m.g[i, j, k]
                        m.g[i, j, k] = 0
                        m.g[i, j, k - 1] = mat
    return m


def debris(m, mask2d, seed=1, frac=0.03, mats=("steel2", "gunmetal", "rust2", "ore_grey")):
    """Loose bits lying on the surface: grit, bolts, flakes of rust."""
    rnd = np.random.RandomState(seed)
    h = m.heights()
    sel = mask2d & (h > 0) & (h < m.sz) & (rnd.rand(m.sx, m.sy) < frac)
    for (i, j) in zip(*np.nonzero(sel)):
        if int(m.g[i, j, h[i, j] - 1]) not in KEEP:
            m.g[i, j, h[i, j]] = M[mats[rnd.randint(len(mats))]]
    return m


def wrap(build, seed=1, grow_by=1, **kw):
    """A builder that builds then roughens (grown by grow_by layers)."""
    def b():
        m = build()
        if grow_by:
            grow(m, grow_by)
        return roughen(m, seed=seed, **kw)
    b.__doc__ = build.__doc__
    return b


# ------------------------------------------------------- props and people
# finish(): the whole-surface version of roughen() for pieces that stand up
# and turn (furniture, people, outfits). The plants read as solid 3D voxels
# because their surface is never one flat colour and their corners are
# never clean; this gives every other piece the same.

_N6 = ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1))


def _exposed(g):
    """Per voxel: how many of its six faces touch air (0 for empty)."""
    occ = g != 0
    pad = np.pad(occ, 1)
    n = np.zeros(g.shape, np.int8)
    sx, sy, sz = g.shape
    for (a, b, c) in _N6:
        n += ~pad[1 + a:1 + a + sx, 1 + b:1 + b + sy, 1 + c:1 + c + sz]
    n[~occ] = 0
    return n


def finish(m, seed=1, dapple=0.2, light=0.35, nick=0.0, livery=0.0, shade=0.0, keep=(), grain=0.0, bump=0.0, zmin=2):
    """Texture every visible surface of m (all faces: these pieces turn).

    dapple: share of surface voxels moved a shade darker or lighter (TONE)
    light:  share of that dapple that goes lighter
    nick:   share of outer corner voxels knocked off (uneven silhouette);
            only voxels with three or more open faces and enough solid
            neighbours to stay attached
    livery: dapple rate for the colour slot (orange / orange2)
    shade:  the bottom rows of every material run a shade darker (form
            shading under seats, cushions, folds) with this probability
    keep:   extra materials never touched (e.g. a face's eyes)
    grain:  timber grain: rusty / ochre2 / rust2 streaks along x
    bump:   share of side-facing surface voxels that push one voxel out
            sideways (folds, pouches, dents: an uneven silhouette); not
            below zmin, so feet still stand on the floor
    """
    rnd = np.random.RandomState(seed)
    keep_ids = set(KEEP) | {M[k] for k in keep}
    keep_ids -= {M["orange"], M["orange2"]} if livery > 0 else set()
    g = m.g
    exp = _exposed(g)
    ii, jj, kk = np.nonzero(exp)
    r = rnd.rand(len(ii))
    wood = {M["rusty"], M["ochre2"], M["rust2"], M["ochre"]}
    for t, (i, j, k) in enumerate(zip(ii, jj, kk)):
        mat = int(g[i, j, k])
        if mat in keep_ids:
            continue
        liv = _LIV_ID.get(mat)
        if liv is not None:
            if r[t] < livery:
                g[i, j, k] = liv[0] if rnd.rand() < 0.7 else liv[1]
            continue
        if grain and mat in wood and ((j * 7 + k * 3 + (i // 5)) % 4 == 0) and rnd.rand() < grain:
            g[i, j, k] = _tone(mat, dark=True)
            continue
        if r[t] < dapple:
            g[i, j, k] = _tone(mat, dark=rnd.rand() >= light)
    if bump > 0:
        exp = _exposed(g)
        sx, sy, sz = g.shape
        side = ((1, 0), (-1, 0), (0, 1), (0, -1))
        src = np.nonzero(exp)
        rb = rnd.rand(len(src[0]))
        for t, (i, j, k) in enumerate(zip(*src)):
            if rb[t] >= bump or k < zmin:
                continue
            mat = int(g[i, j, k])
            if mat in keep_ids and mat not in _LIV_ID:
                continue
            di, dj = side[rnd.randint(4)]
            a, b = i + di, j + dj
            if 0 <= a < sx and 0 <= b < sy and g[a, b, k] == 0:
                liv = _LIV_ID.get(mat)
                g[a, b, k] = (liv[0] if liv else _tone(mat, dark=True)) if rnd.rand() < 0.5 else mat
    if shade > 0:
        # the lowest voxel of each run of one material (looking down z) a
        # shade darker: undersides of cushions, slats and folds
        below = np.zeros(g.shape, bool)
        below[:, :, 1:] = (g[:, :, 1:] != g[:, :, :-1])
        below[:, :, 0] = False
        sel = below & (g != 0) & (exp > 0) & (rnd.rand(*g.shape) < shade)
        for (i, j, k) in zip(*np.nonzero(sel)):
            mat = int(g[i, j, k])
            if mat not in keep_ids and mat not in _LIV_ID:
                g[i, j, k] = _tone(mat, dark=True)
    if nick > 0:
        exp = _exposed(g)
        occ = np.pad(g != 0, 1)
        sx, sy, sz = g.shape
        nb = np.zeros(g.shape, np.int8)
        for (a, b, c) in _N6:
            nb += occ[1 + a:1 + a + sx, 1 + b:1 + b + sy, 1 + c:1 + c + sz]
        cand = (exp >= 3) & (nb >= 3)
        cand[:, :, 0] = False                       # keep what stands on the floor
        for (i, j, k) in zip(*np.nonzero(cand & (rnd.rand(*g.shape) < nick))):
            if int(g[i, j, k]) not in keep_ids and int(g[i, j, k]) not in _LIV_ID:
                g[i, j, k] = 0
    return m


def finished(build, seed=1, **kw):
    """A builder that builds then finish()es."""
    def b():
        return finish(build(), seed=seed, **kw)
    b.__doc__ = build.__doc__
    return b


# ------------------------------------------------------------ floor tiles
# A 16 x 16 floor tile, roughened, optionally with one feature set into it.
# The game picks among a tile's variants by position (src/art/vx_vary.gd), so
# a big floor reads as worn, uneven plating rather than a repeated stamp.


# Features are built in fine voxels (v0.224): the tile is doubled to 32 x 32
# with the manifest's "fine": 0.5, so a hatch or a vent has a real lip, slots
# and bolts instead of a few coloured squares.


def refine(m):
    """The same model at twice the resolution, drawn at the same size."""
    f = V.Model(m.sx * 2, m.sy * 2, m.sz * 2)
    f.g = np.repeat(np.repeat(np.repeat(m.g, 2, 0), 2, 1), 2, 2)
    f.anchors, f.parts, f.extra = m.anchors, m.parts, dict(m.extra, fine=0.5)
    return f


def _feature(m, kind, rnd):
    """Set a feature into a refined, matte floor tile. Only floor tones and
    steel, so the regional kits recolour it with the rest of the floor."""
    h = m.heights()
    top = int(np.median(h[h > 0]))
    x, y, z = (q / getattr(m, "f", 1.0) for q in m._grid())          # in cells
    cx, cy = rnd.choice((-5, -2, 2, 5)), rnd.choice((-5, -1, 3))
    u, v = np.abs(x - cx), np.abs(y - cy)

    def lay(mask, lo, hi, mat):
        m.fill(mask & (z >= top + lo) & (z < top + hi), mat)

    if kind == "hatch":
        # a round-cornered lid in a frame, a sunk grip, a bolt in each corner
        lid = (u <= 7) & (v <= 6) & (u + v <= 11.5)
        lay((u <= 8.5) & (v <= 7.5) & (u + v <= 14.5), 0, 1, "floor2")
        lay(lid, 0, 2, "floor3")
        lay((u <= 3) & (np.abs(y - cy + 2.5) <= 1.2), 0, 2, 0)
        lay((u <= 3) & (np.abs(y - cy + 2.5) <= 1.2), -1, 0, "dark")
        lay((u <= 2) & (np.abs(y - cy + 2.5) <= 0.6), 0, 1.5, "hazard")
        lay((np.abs(u - 5) < 0.8) & (np.abs(v - 4.4) < 0.8), 2, 3, "steel")
    elif kind == "vent":
        # a raised lip round slots that go down into the dark
        w, d = rnd.choice(((8, 6), (6, 7), (9, 4)))
        lay((u <= w + 1.5) & (v <= d + 1.5), 0, 1, "floor3")
        inside = (u <= w) & (v <= d)
        lay(inside, -3, 1, 0)
        lay(inside, -4, -3, "dark")
        lay(inside & (np.floor(x - cx) % 3 == 0), -2, 1, "steel2")
        lay((np.abs(u - w - 0.7) < 0.7) & (np.abs(v - d - 0.7) < 0.7), 1, 2, "steel")
    elif kind == "cable":
        # two round conduits between a pair of floor sockets, clipped down
        for o, mat in ((-1.6, "floor2"), (1.6, "steel2")):
            lay((np.abs(x) <= 12) & (np.hypot(y - cy - o, z - top - 1.2) <= 1.5), 0, 3, mat)
        for e in (-12.5, 12.5):
            lay((np.abs(x - e) <= 2) & (v <= 4), 0, 3, "floor3")
            lay((np.abs(x - e) <= 1) & (v <= 3), 3, 4, "floor3")
        for e in (-4.5, 4.5):
            lay((np.abs(x - e) <= 1) & (v <= 3.6), 0, 3.4, "steel")
    elif kind == "drain":
        # a round drain: a rolled rim, slots cut through the grate
        q = np.hypot(x - cx, y - cy)
        lay(q <= 6.5, 0, 1, "floor3")
        lay(q <= 5, -1, 1, 0)
        lay((q <= 5) & (np.floor(x - cx) % 2 == 0), -3, -1, 0)
        lay((q <= 5) & (np.floor(x - cx) % 2 == 0), -4, -3, "dark")
        lay((q <= 5) & (np.floor(x - cx) % 2 != 0), -2, -1, "steel2")
    elif kind == "scuff":
        # a repair: a cut plate riveted over the deck, one corner cropped
        plate = (u <= 8) & (v <= 5.5) & ((x - cx) + (y - cy) <= 10.5)
        lay(plate, 0, 1, "floor3")
        lay((np.abs(u - 6.6) < 0.6) & (np.abs(v - 4.2) < 0.6) & plate, 1, 2, "steel")
        lay((u < 0.6) & (np.abs(v - 4.2) < 0.6), 1, 2, "steel")


def _wear(m, rnd):
    """A few fine scratches on a tile built in fine cells, a shade paler: a dark
    one is black in some halls' colours, and the same on every tile."""
    h = m.heights()
    top = int(np.median(h[h > 0]))
    for _ in range(rnd.randint(1, 2)):
        i, j, n = rnd.randrange(4, m.sx - 12), rnd.randrange(4, m.sy - 8), rnd.randint(3, 7)
        lean = rnd.choice((0, 0.5, -0.5))
        for k in range(n):
            a, b = i + k, int(j + k * lean)
            if h[a, b] == top and int(m.g[a, b, top - 1]) not in KEEP:
                m.g[a, b, top - 1] = _tone(m.g[a, b, top - 1], False)


def floor_tile(build, seed=1, feature=None, plates=0, chip=0.0, bump=0.0, dapple=0.03, grit=0.0006, light=0.1, matte=True):
    """Builder: build() roughened, with headroom, optional plate steps and
    one feature (hatch, vent, cable, drain, scuff: a riveted patch). v0.55: no chips or bumps
    and only a rare grey fleck by default (the dark pits and rust dots read
    as noise across a whole floor)."""
    def b():
        m = build()
        if hasattr(m, "f"):                          # built in fine cells (finer.py): no speckle, a scratch or two
            grow(m, 4)
            _wear(m, random.Random(seed * 17 + 5))
            if matte:
                g = m.g.copy()
                for a, b2 in FLOOR_MAP.items():
                    m.g[g == M[a]] = M[b2]
            if feature:
                _feature(m, feature, random.Random(seed * 31 + 7))
            return m
        # two layers of headroom: lifted plates and bumps sit one above the
        # deck, and a top at the sprite's depth bound draws as a dark side
        # face (v0.37 fix: lifted plates read as black squares)
        grow(m, 2)
        h0 = int(np.median(m.heights()))
        if plates:
            plate_steps(m, cell=plates, seed=seed, up=0.05, down=0.0, base=h0)
        roughen(m, seed=seed, chip=chip, bump=bump, dapple=dapple, edge=1, light=light)
        if grit:
            debris(m, m.heights() > 0, seed=seed + 3, frac=grit, mats=FLOOR_GRIT)
        if matte:
            g = m.g.copy()
            for a, b2 in FLOOR_MAP.items():
                m.g[g == M[a]] = M[b2]
        if feature:
            m = refine(m)
            _feature(m, feature, random.Random(seed * 31 + 7))
        return m
    b.__doc__ = build.__doc__
    return b


def add_floor_variants(models, name, build, seed, plates=0, plain=2, features=("hatch", "scuff"), **kw):
    """Replace models[name] with its roughened tile and add name_v2, _v3...:
    first `plain` more plain tiles (other plates lifted), then one per
    feature. src/art/vx_vary.gd must list the same counts."""
    models[name] = floor_tile(build, seed=seed, plates=plates, **kw)
    k = 2
    for p in range(plain):
        models["%s_v%d" % (name, k)] = floor_tile(build, seed=seed + 101 * (p + 1), plates=plates, **kw)
        k += 1
    for i, f in enumerate(features):
        models["%s_v%d" % (name, k)] = floor_tile(build, seed=seed + 11 * (i + 1), plates=plates, feature=f, **kw)
        k += 1
