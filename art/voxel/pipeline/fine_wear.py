"""Years of use for fine hulls: what turns clean plates into a working ship.
Angus: "ships should feel real and used", keeping the clean shapes under it.

  busy(m, ...)   fittings on every flat stretch: pipe runs, junction boxes,
                 hatches, welded patches, filler caps, bolts, aerials
  wear(m, ...)   panel seams and odd repainted panels, dirt gathered in the
                 corners, chipped edges, streaks down the sides, rust under
                 the steps, soot round the engines and the guns

Order: build the clean hull, busy(), then wear(). Lamps, glass, glow, ore and
markings are left alone, because only the plate materials below are touched.
All of it is seeded, so a hull always comes out the same.
"""
import numpy as np

import voxlib as V

# clean plate -> (a shade down, real dirt, what shows where the paint is gone)
DIRT = {
    "opt_yellow": ("opt_yellow2", "heat_gold", "opt_iron"), "opt_yellow2": ("heat_gold", "grime", "opt_iron"),
    "opt_iron": ("opt_iron2", "grime", "bare_metal"), "opt_iron2": ("gunmetal2", "soot", "steel2"),
    "steel": ("steel2", "grime", "bare_metal"), "steel2": ("gunmetal", "grime", "radiator"),
    "radiator": ("steel", "steel2", "bare_metal"), "war_gun": ("war_gun2", "soot", "steel"),
    "war_gun2": ("dark", "soot", "steel2"), "war_red": ("war_red2", "grime", "steel"), "war_red2": ("grime", "soot", "steel2"),
    "helix_white": ("helix_white2", "atlas_cream2", "steel"), "helix_white2": ("radiator", "atlas_cream2", "steel2"),
    "helix_cyan": ("blue2", "steel2", "steel"), "atlas_cream": ("atlas_cream2", "heat_gold", "steel2"),
    "atlas_cream2": ("bare_metal", "heat_gold", "steel2"), "atlas_green": ("atlas_green2", "grime", "bare_metal"),
    "atlas_green2": ("grime", "soot", "steel2"), "corv_navy": ("corv_navy2", "soot", "steel2"),
    "corv_navy2": ("dark", "soot", "steel2"), "corv_gold": ("corv_gold2", "heat_gold", "steel"),
    "corv_gold2": ("heat_gold", "grime", "steel2"), "umbra_black": ("umbra_black2", "gunmetal2", "gunmetal"),
    "umbra_black2": ("dark", "gunmetal2", "gunmetal"), "umbra_violet": ("umbra_black", "umbra_black2", "gunmetal"),
    "gunmetal": ("gunmetal2", "soot", "steel2"), "gunmetal2": ("dark", "soot", "steel2"),
    "orange": ("orange2", "grime", "steel2"), "orange2": ("rust2", "grime", "steel2"),
    "stencil": ("atlas_cream2", "steel2", "steel2"), "red": ("war_red2", "grime", "steel"),
    "rusty": ("rust2", "grime", "bare_metal"), "rust2": ("rust_streak", "soot", "steel2"), "olive": ("olive2", "grime", "steel2"),
    "olive2": ("grime", "soot", "steel2"), "ochre": ("ochre2", "grime", "steel2"), "ochre2": ("rust2", "grime", "steel2"),
    "blue2": ("corv_navy", "grime", "steel2"), "ivory": ("ivory2", "atlas_cream2", "steel"), "ivory2": ("atlas_cream2", "heat_gold", "steel2"),
    "gold": ("gold2", "heat_gold", "steel"), "gold2": ("heat_gold", "grime", "steel2"), "white2": ("steel", "steel2", "gunmetal"),
    "hazard": ("heat_gold", "grime", "steel2"), "hazard_k": ("soot", "grime", "steel2"), "white": ("white2", "steel", "steel2"),
    "oru_plum": ("oru_plum2", "oru_plum3", "oru_lilac2"), "oru_plum2": ("oru_plum3", "soot", "oru_lilac2"),
    "oru_lilac": ("oru_lilac2", "oru_plum", "oru_pale"), "oru_lilac2": ("oru_plum", "oru_plum2", "oru_pale"),
}
TABLE = np.zeros((3, 256), np.uint8)
for _a, _t in DIRT.items():
    for _k in range(3):
        TABLE[_k, V.M[_a]] = V.M[_t[_k]]
KNOWN = np.zeros(256, bool)
KNOWN[[V.M[a] for a in DIRT]] = True
METALS = ("steel2", "gunmetal", "pipe", "gunmetal2")
PALE = ("radiator", "steel", "pipe", "steel2", "helix_white2")        # fittings on white and cream hulls
DIM = ("gunmetal2", "war_gun2", "war_gun", "umbra_violet")             # and on Umbra black
DIM_ON = [V.M[q] for q in ("umbra_black", "umbra_black2", "umbra_violet")]
PALE_ON = [V.M[q] for q in ("helix_white", "helix_white2", "atlas_cream", "atlas_cream2")]


def noise(rng, shape, cell):
    """Smooth 2D noise, 0..1, with blobs about `cell` voxels across."""
    out = np.zeros(shape)
    for c, w in ((cell, 0.62), (max(cell / 2.6, 1.5), 0.38)):
        n = rng.random((int(shape[0] / c) + 3, int(shape[1] / c) + 3))
        u, v = np.arange(shape[0]) / c, np.arange(shape[1]) / c
        i, j = u.astype(int), v.astype(int)
        fu, fv = ((q - q.astype(int)) for q in (u, v))
        fu, fv = (3 * fu ** 2 - 2 * fu ** 3)[:, None], (3 * fv ** 2 - 2 * fv ** 3)[None]
        g = lambda a, b: n[np.ix_(i + a, j + b)]                                   # noqa: E731
        out += w * ((g(0, 0) * (1 - fu) + g(1, 0) * fu) * (1 - fv) + (g(0, 1) * (1 - fu) + g(1, 1) * fu) * fv)
    lo, hi = np.percentile(out, (1, 99))
    return np.clip((out - lo) / (hi - lo + 1e-9), 0, 1)


def tops(m):
    h = m.heights()
    ii, jj = np.indices(h.shape)
    return h, np.where(h > 0, m.g[ii, jj, np.maximum(h - 1, 0)], 0)


def shift(m, mask, step):
    """Turn the masked top voxels `step` + 1 stages dirtier."""
    h, t = tops(m)
    ii, jj = np.nonzero(mask & KNOWN[t])
    m.g[ii, jj, h[ii, jj] - 1] = TABLE[step][t[ii, jj]]


# ------------------------------------------------------------------ fittings


def busy(m, seed=1, n=60, tall=True):
    """Scatter up to n mirrored fittings over the flat parts of the hull."""
    rng = np.random.default_rng(seed)
    f = m.f
    h, t = tops(m)
    free = KNOWN[t] & (h > 0) & ~m.keep & ~np.isin(t, [V.M[q] for q in ("hazard", "hazard_k", "stencil", "red", "white")])
    used = np.zeros(h.shape, bool)
    ii, jj = np.nonzero(free & (m.y2 >= 0))
    done = 0

    def spot(i, j, a, b):
        """Window of a x b voxels at i, j if it is flat, bare and unused."""
        if i < 1 or j < 1 or i + a >= m.sx - 1 or j + b >= m.sy - 1:
            return None
        s = (slice(i - 1, i + a + 1), slice(j - 1, j + b + 1))
        q = h[s]
        if q.min() != q.max() or not free[s].all() or used[s].any() or q[0, 0] + 4 >= m.sz:
            return None
        return int(q[0, 0])

    def put(i, j, a, b, z0, z1, mat):
        """Block, and its twin across the keel."""
        m.g[i:i + a, j:j + b, z0:z1] = V.M[mat]
        m.g[i:i + a, m.sy - j - b:m.sy - j, z0:z1] = V.M[mat]

    kinds = ["pipe"] * 8 + ["unit"] * 5 + ["box"] * 4 + ["hatch"] * 5 + ["patch"] * 5 + ["cap"] + ["bolts"] * 5 + ["rib"] * 4 + (["aerial"] if tall else [])
    for _ in range(n * 30):
        if done >= n or not len(ii):
            break
        q = rng.integers(len(ii))
        i, j = int(ii[q]), int(jj[q])
        k = kinds[rng.integers(len(kinds))]
        U = lambda lo, hi: max(1, int(round(rng.uniform(lo, hi) / f)))             # noqa: E731
        a, b = {"pipe": (U(5, 14), 2), "box": (U(1.8, 4), U(1.4, 2.6)), "unit": (U(4, 7), U(2.6, 4.4)), "hatch": (U(2.6, 4), U(2.4, 3.4)), "patch": (U(2.4, 5), U(2, 3.6)),
                "cap": (U(1.8, 2.4),) * 2, "bolts": (U(3, 7), 1), "rib": (U(2.4, 5), U(1.6, 2.4)), "aerial": (3, 3)}[k]
        if k in ("pipe", "bolts") and rng.random() < 0.4:
            a, b = b, a
        z = spot(i, j, a, b)
        if z is None:
            continue
        base = int(m.g[i, j, z - 1])
        mats = DIM if base in DIM_ON else PALE if base in PALE_ON and rng.random() < 0.6 else METALS
        metal = mats[rng.integers(len(mats))]
        lower = int(TABLE[0][base])
        if k == "pipe":
            put(i, j, a, b, z, z + 1, metal)
            for c in range(1, max(a, b), max(4, U(2, 3.4))):          # clamps
                put(*((i + c, j, 1, b) if a > b else (i, j + c, a, 1)), z, z + 1, "gunmetal2" if metal != "gunmetal2" else "steel")
        elif k == "box":
            top = z + (3 if rng.random() < 0.35 else 2)
            put(i, j, a, b, z, top, metal)
            if a > 2 and b > 2:
                put(i + 1, j + 1, a - 2, b - 2, top - 1, top, "steel" if metal != "pipe" else "steel2")
            if rng.random() < 0.3:
                put(i, j, 1, 1, top - 1, top, ("lamp_amber", "window", "lamp_red_dim")[rng.integers(3)])
        elif k == "unit":                                             # machinery: skirt, casing, grille, lamp
            put(i, j, a, b, z, z + 1, "gunmetal2")
            if a > 3 and b > 3:
                put(i + 1, j + 1, a - 2, b - 2, z + 1, z + 3, metal)
                for c in range(2, a - 2, 2):
                    put(i + c, j + 2, 1, b - 4 if b > 5 else 1, z + 2, z + 3, "dark")
                put(i + 1, j + 1, 1, 1, z + 2, z + 3, ("lamp_amber", "steel", "lamp_red_dim", "steel")[rng.integers(4)])
        elif k == "hatch":
            for s in (0, a - 1):
                put(i + s, j, 1, b, z - 1, z, "dark")
            for s in (0, b - 1):
                put(i, j + s, a, 1, z - 1, z, "dark")
            put(i + a // 2, j + b // 2, max(1, a // 4), 1, z, z + 1, "steel")
        elif k == "patch":
            put(i, j, a, b, z, z + 1, lower_name(lower) if rng.random() < 0.6 else metal)
            for u in (0, a - 1):
                for v in (0, b - 1):
                    put(i + u, j + v, 1, 1, z, z + 1, "steel")
        elif k == "cap":
            put(i, j, a, b, z, z + 1, metal)
            for u in (0, a - 1):
                for v in (0, b - 1):
                    put(i + u, j + v, 1, 1, z, z + 1, "empty")
            put(i + 1, j + 1, a - 2, b - 2, z + 1, z + 2, ("hazard", "steel", "war_red")[rng.integers(3)])
        elif k == "bolts":
            for c in range(0, max(a, b), 2):
                put(*((i + c, j, 1, 1) if a > b else (i, j + c, 1, 1)), z - 1, z, "steel" if lower != V.M["steel2"] else "gunmetal2")
        elif k == "rib":
            for c in range(0, a, 2):
                put(i + c, j, 1, b, z, z + 1, metal)
        else:
            put(i, j, 3, 3, z, z + 1, "gunmetal2")
            m.g[i + 1, j + 1, z:min(z + U(2, 4), m.sz - 1)] = V.M["steel2"]        # one side only
        s = (slice(max(i - 2, 0), i + a + 2), slice(max(j - 2, 0), j + b + 2))
        used[s] = True
        used[s[0], max(m.sy - j - b - 2, 0):m.sy - j + 2] = True
        done += 1
    return done


def lower_name(i):
    return V.MATERIALS[i][0] if i else "steel2"


# ---------------------------------------------------------------------- wear


def seams(m, rng, pitch=7.0, odd=0.16, line=0.55):
    """Panel lines in a staggered brick pattern, and odd panels a shade off
    where someone replaced one."""
    f = m.f
    w, l = pitch, pitch * 1.7
    row = np.floor(m.a2 / w).astype(int)
    off = (row * 0.37 % 1.0) * l + 0.01 * row
    col = np.floor((m.x2 + 500 + off) / l).astype(int)
    fy, fx = m.a2 - row * w, (m.x2 + 500 + off) - col * l
    edge = (fy < f) | (fx < f)
    side = (m.y2 > 0).astype(int)
    r = rng.random((int(row.max()) + 1, int(col.max()) + 1, 2))[row, col, side]
    h, _ = tops(m)
    flat = np.ones(h.shape, bool)
    for d, ax in ((1, 0), (-1, 0), (1, 1), (-1, 1)):
        flat &= np.abs(h - np.roll(h, d, ax)) <= 1
    shift(m, (r < odd) & ~edge & flat, 0)
    shift(m, edge & flat & (noise(rng, h.shape, 9 / f) < line), 0)


def wear(m, seed=1, dirt=1.0, chips=1.0, rust=1.0, soot=1.0, panels=True, pitch=7.0):
    rng = np.random.default_rng(seed + 1000)
    f = m.f
    if panels:
        seams(m, rng, pitch)
    h, t = tops(m)
    near = max(1, int(round(1.4 / f)))
    up = np.zeros(h.shape, bool)                  # beside something taller: dirt gathers
    drop = np.zeros(h.shape, bool)                # beside a step down: paint chips
    for d in range(1, near + 1):
        for ax in (0, 1):
            for s in (d, -d):
                q = np.roll(h, s, ax)
                back = np.roll(h, -int(np.sign(s)), ax)         # a smooth slope is neither
                up |= ((q - h) >= 2) & (back >= h)
                if d == 1:
                    drop |= ((h - q) >= 2) & (back <= h)
    big, mid, fine = noise(rng, h.shape, 11 / f), noise(rng, h.shape, 4 / f), noise(rng, h.shape, 1.6 / f)
    # dust and oil: broad clouds, thicker in the corners, blown aft in streaks
    k = max(3, int(round(7 / f)))
    blown = np.mean([np.roll(fine, -s, 0) for s in range(k)], axis=0)
    blown = np.clip((blown - np.percentile(blown, 2)) / (np.ptp(blown) + 1e-9), 0, 1)
    film = 0.5 * big + 0.3 * mid + 0.35 * blown + 0.2 * up
    cut = np.quantile(film[h > 0], (1 - 0.20 * dirt, 1 - 0.055 * dirt))
    speck = fine + 0.35 * mid
    shift(m, (film > cut[0]) & (speck > 0.42), 0)
    shift(m, (film > cut[1]) & (speck > 0.5), 1)
    shift(m, up & (mid > 1 - 0.38 * dirt), 1)
    # chips along edges, more on what leads
    lead = np.clip((m.x2 + m.cx * f) / (2 * m.cx * f), 0, 1)
    shift(m, drop & (fine + 0.25 * mid + 0.15 * lead > 1.02 - 0.2 * chips), 2)
    shift(m, (fine > 1.0 - 0.012 * chips) & (mid > 0.5), 2)
    # scratches: short pale lines along the hull
    for _ in range(int(16 * chips)):
        i, j = int(rng.integers(m.sx - 8)), int(rng.integers(m.sy))
        n = int(rng.uniform(2, 7) / f)
        s = np.zeros(h.shape, bool)
        for c in range(n):
            if i + c < m.sx and 0 <= j + c // 6 < m.sy:
                s[i + c, j + c // 6] = True
        shift(m, s, 2)
    flanks(m, rng, dirt, rust)
    if soot:
        burn(m, rng, soot)


def flanks(m, rng, dirt, rust):
    """Runs down the side faces: dirt from every ledge, rust from a few."""
    o = np.pad(m.g != 0, 1)
    c = o[1:-1, 1:-1, 1:-1]
    side = c & ~(o[2:, 1:-1, 1:-1] & o[:-2, 1:-1, 1:-1] & o[1:-1, 2:, 1:-1] & o[1:-1, :-2, 1:-1])
    side &= o[1:-1, 1:-1, 2:]
    run = np.zeros(side.shape[:2])
    f = m.f
    a, b = noise(rng, run.shape, 1.3 / f), noise(rng, run.shape, 6 / f)
    for z in range(m.sz - 1, -1, -1):
        s = side[:, :, z]
        fresh = s & (run <= 0) & ~(side[:, :, min(z + 1, m.sz - 1)])
        run = np.where(fresh, np.where(a + 0.4 * b > 1.06 - 0.3 * dirt, (a * 7 + 2) / f, 0), run - 1)
        on = s & (run > 0)
        g = m.g[:, :, z]
        kn = KNOWN[g]
        deep = on & kn & (run > 5 / f)
        rst = deep & (b > 1 - 0.28 * rust)
        g[on & kn] = TABLE[0][g[on & kn]]
        g[deep] = TABLE[1][g[deep]] * (TABLE[1][g[deep]] > 0) + g[deep] * (TABLE[1][g[deep]] == 0)
        g[rst] = V.M["rust_streak"]
    # the bottom edge is always filthy
    low = side & (m.Z < 2.2) & KNOWN[m.g]
    low &= (a[:, :, None] > 0.45)
    m.g[low] = TABLE[1][m.g[low]]


def burn(m, rng, k):
    """Soot thrown forward from the bells and back from the muzzles."""
    h, _ = tops(m)
    f = m.f
    a = noise(rng, h.shape, 1.5 / f)
    s = np.zeros(h.shape)
    pts = [(x, y, 9.0, 4.6) for x, y in unscaled(m, "engine")] + [(x, y, 5.0, 1.8) for x, y in unscaled(m, "muzzle")]
    for x, y, L, w in pts:
        s = np.maximum(s, 1 - np.hypot((m.x2 - x) / L, (m.y2 - y) / w))
    s = np.clip(s, 0, 1) * k
    shift(m, s + a * 0.55 > 0.78, 0)
    shift(m, s + a * 0.5 > 0.95, 1)


def unscaled(m, key):
    """Anchors back in hull units."""
    return [(p[0] / V.VOXEL, -p[1] / V.VOXEL) for p in m.anchors.get(key, [])]
