"""Lived-in pass for the v0.24 ship hulls (v0.28): run on a finished hull
just before export, it adds the practical clutter and wear a working ship
picks up, tuned per maker so each brand keeps its own character.

    import lived_in
    lived_in.finish(m, "vx_ship_cutter")

What it adds, all on surfaces the 65-degree hangar camera sees:

  panels    a patchwork of slightly different paint panels (replaced plates)
  chips     paint chipped back to bare metal (or iron) along exposed edges
  soot      carbon soot and heat staining on the hull just ahead of each
            engine and around gun muzzles
  streaks   dirt / oil streaks swept aft on the top and running down the
            side walls under seams, rust weeping on the working brands
  greebles  small practical fittings on flat plating: access hatches with
            handles, vent grilles, sensor bumps, antenna whips (some with a
            lamp), tie-down rings, fuel / service caps, warning stencils,
            hull numbers, kill marks, utility lamps

Optimus (miners) are the most battered, Atlas (haulers) dirty and stencilled,
WarTech (military) kept tidy with soot round the guns and kill marks, Helix
(explorers) nearly spotless, Corvane (command) polished with gold fittings,
Umbra (stealth) gets no clutter at all, only a tile patchwork in its black.
Everything is seeded from the model name, so re-exports are identical.
"""
import zlib

import numpy as np

import voxlib as V

# lead brand of each hull (collabs: the lead brand sets the wear)
BRAND = {
    "prospector": "optimus", "skiff": "optimus", "cutter": "optimus", "forge": "optimus", "dreadminer": "optimus",
    "worldbreaker": "optimus", "bastion": "optimus", "scrapjaw": "optimus",
    "kestrel": "wartech", "hound": "wartech", "halberd": "wartech", "harrow": "wartech",
    "paragon": "wartech", "talon": "wartech", "lancer": "wartech", "gemini": "wartech",
    "tusker": "wartech", "stiletto": "wartech", "partisan": "wartech", "broadsword": "wartech", "cataphract": "wartech",
    "warhammer": "wartech", "bombard": "wartech", "poleaxe": "wartech", "culverin": "wartech", "buckler": "wartech", "mace": "wartech", "claymore": "wartech", "katar": "wartech", "glaive": "wartech",
    "sparrow": "helix", "seeker": "helix", "nomad": "helix", "lifeline": "helix",
    "eclipse": "helix", "swift": "helix",
    "cruiser": "helix", "petrel": "helix", "tern": "helix", "kingfisher": "helix", "heron": "helix", "albatross": "helix", "condor": "helix",
    "mule": "atlas", "packhorse": "atlas", "lodestar": "atlas", "leviathan": "atlas",
    "drover": "atlas", "bullock": "atlas", "percheron": "atlas", "dray": "atlas", "teamster": "atlas", "clydesdale": "atlas",
    "pilgrim": "corvane", "tender": "corvane", "monarch": "corvane",
    "badger": "optimus", "quarryman": "optimus", "mattock": "optimus", "dragline": "optimus", "cauldron": "optimus", "derrick": "optimus",
    "halyard": "corvane", "castellan": "corvane", "consul": "corvane", "chamberlain": "corvane", "seneschal": "corvane", "palatine": "corvane", "margrave": "corvane",
    "wraith": "umbra", "ghostrunner": "umbra", "nightjar": "umbra", "vesper": "umbra",
    "merlin": "umbra", "goshawk": "umbra", "gyrfalcon": "umbra",
}

# the older fleets (v0.28 scope): faction warships and the player's fleet
# units take their wear from the faction, by name prefix
PREFIX = {"vx_war_": "navy", "vx_rust_": "rust", "vx_vharr_": "vharr", "vx_concord_": "concord",
          "vx_unit_": "fleet"}
SKIP = {"vx_war_pdturret", "vx_unit_crusher", "vx_unit_platform", "vx_unit_refinery",
        "vx_rust_outpost", "vx_rust_shipyard", "vx_vharr_outpost", "vx_vharr_shipyard",
        "vx_concord_outpost", "vx_concord_shipyard"}


def brand_of(name):
    """Wear profile for a model name, or None for models the pass skips."""
    if name in SKIP:
        return None
    if name.startswith("vx_ship_"):
        return BRAND.get(name[8:], "wartech")
    for pre, b in PREFIX.items():
        if name.startswith(pre):
            return b
    return None


# paint -> (alternate panel shade, what shows through a chip)
PAINT = {
    "opt_yellow": ("opt_yellow2", "opt_iron"), "opt_yellow2": ("opt_yellow", "opt_iron"),
    "opt_iron": ("opt_iron2", "bare_metal"), "opt_iron2": ("opt_iron", "bare_metal"),
    "war_gun": ("war_gun2", "bare_metal"), "war_gun2": ("war_gun", "bare_metal"),
    "war_red": ("war_red2", "bare_metal"), "war_red2": ("war_red", "bare_metal"),
    "helix_white": ("helix_white2", "steel"), "helix_white2": ("helix_white", "steel"),
    "atlas_green": ("atlas_green2", "bare_metal"), "atlas_green2": ("atlas_green", "bare_metal"),
    "atlas_cream": ("atlas_cream2", "steel"), "atlas_cream2": ("atlas_cream", "steel"),
    "corv_navy": ("corv_navy2", "steel2"), "corv_navy2": ("corv_navy", "steel2"),
    "umbra_black": ("umbra_black2", "umbra_black2"), "umbra_black2": ("umbra_black", "umbra_black"),
    "white": ("white2", "steel"), "white2": ("white", "steel"),
    "gunmetal": ("gunmetal2", "steel"), "gunmetal2": ("gunmetal", "steel"),
    "orange": ("orange2", "bare_metal"), "orange2": ("orange", "bare_metal"),
    "olive": ("olive2", "rusty"), "olive2": ("olive", "rusty"),
    "ochre": ("ochre2", "rusty"), "ochre2": ("ochre", "rusty"),
    "rusty": ("rust2", "dark"),
    "red": ("red2", "gunmetal2"), "red2": ("red", "gunmetal2"),
    "ivory": ("ivory2", "steel"), "ivory2": ("ivory", "steel"),
}

# how hard each brand is worn, and which fittings it carries
PROFILE = {
    "optimus": dict(seam="dark", panels=0.16, chips=0.10, wall_chips=0.05, soot=0.75, streaks=0.9, rust=0.45,
                    greebles=1.0, kinds=("hatch", "vent", "cap", "antenna", "bump", "hazard", "ring", "lamp"),
                    lamp="lamp_amber", stencil="stencil", trim_metal="opt_iron2"),
    "atlas": dict(seam="dark", panels=0.12, chips=0.05, wall_chips=0.03, soot=0.6, streaks=0.7, rust=0.3,
                  greebles=1.0, kinds=("hatch", "ring", "number", "vent", "cap", "lamp", "antenna", "hazard"),
                  lamp="lamp_amber", stencil="stencil", trim_metal="steel2"),
    "wartech": dict(seam="gunmetal2", panels=0.09, chips=0.025, wall_chips=0.015, soot=0.55, streaks=0.25, rust=0.0,
                    greebles=0.8, kinds=("hatch", "vent", "bump", "kills", "number", "antenna", "cap"),
                    lamp="lamp_red", stencil="stencil", trim_metal="gunmetal2"),
    "helix": dict(seam="helix_white2", panels=0.05, chips=0.0, wall_chips=0.0, soot=0.3, streaks=0.08, rust=0.0,
                  greebles=0.55, kinds=("hatch", "bump", "lamp", "antenna", "stripe"),
                  lamp="helix_glow", stencil="helix_cyan", trim_metal="helix_white2"),
    "corvane": dict(seam="corv_navy2", panels=0.06, chips=0.008, wall_chips=0.0, soot=0.35, streaks=0.12, rust=0.0,
                    greebles=0.6, kinds=("hatch", "bump", "antenna", "goldcap", "lamp", "number"),
                    lamp="lamp_white", stencil="corv_gold", trim_metal="corv_gold2"),
    # older fleets
    "navy": dict(seam="gunmetal2", panels=0.08, chips=0.03, wall_chips=0.015, soot=0.5, streaks=0.3, rust=0.0,
                 greebles=0.8, kinds=("hatch", "vent", "bump", "number", "antenna", "cap", "lamp"),
                 lamp="lamp_amber", stencil="stencil", trim_metal="gunmetal2"),
    "fleet": dict(seam="dark", panels=0.12, chips=0.06, wall_chips=0.03, soot=0.6, streaks=0.7, rust=0.25,
                  greebles=0.9, kinds=("hatch", "vent", "cap", "ring", "hazard", "number", "lamp", "antenna"),
                  lamp="lamp_amber", stencil="stencil", trim_metal="steel2"),
    "rust": dict(seam="dark", panels=0.2, chips=0.12, wall_chips=0.06, soot=0.85, streaks=1.0, rust=0.7,
                 greebles=1.0, kinds=("hatch", "vent", "cap", "antenna", "hazard", "ring", "lamp", "kills"),
                 lamp="green_glow", stencil="ochre", trim_metal="rusty"),
    "vharr": dict(seam="red_dark", panels=0.1, chips=0.02, wall_chips=0.01, soot=0.5, streaks=0.15, rust=0.0,
                  greebles=0.6, kinds=("vent", "bump", "antenna", "lamp", "kills"),
                  lamp="red_glow", stencil="red_dark", trim_metal="gunmetal2"),
    "concord": dict(seam="ivory2", panels=0.05, chips=0.0, wall_chips=0.0, soot=0.3, streaks=0.06, rust=0.0,
                    greebles=0.55, kinds=("hatch", "bump", "goldcap", "lamp", "antenna", "number"),
                    lamp="teal_glow", stencil="gold", trim_metal="gold2"),
    "umbra": dict(seam="umbra_black2", panels=0.14, chips=0.0, wall_chips=0.0, soot=0.0, streaks=0.0, rust=0.0,
                  greebles=0.0, kinds=(), lamp=None, stencil=None, trim_metal="umbra_black2"),
}


def _ids(names):
    return np.array(sorted({V.M[n] for n in names}), np.uint8)


class _Ctx:
    def __init__(self, m, name):
        self.m = m
        self.key = name.replace("vx_ship_", "")
        self.brand = brand_of(name)
        self.p = PROFILE[self.brand]
        self.rng = np.random.default_rng(zlib.crc32(name.encode()))
        self.paint_ids = _ids(PAINT)
        self.alt = np.zeros(256, np.uint8)
        self.chip = np.zeros(256, np.uint8)
        for k, (a, c) in PAINT.items():
            self.alt[V.M[k]] = V.M[a]
            self.chip[V.M[k]] = V.M[c]
        self.refresh()

    def refresh(self):
        m = self.m
        self.h = m.heights()
        hi = np.clip(self.h - 1, 0, m.sz - 1)
        self.top = np.where(self.h > 0, np.take_along_axis(m.g, hi[:, :, None], 2)[:, :, 0], 0)
        self.paint = np.isin(self.top, self.paint_ids) & (self.h > 0)

    def anchors(self, key):
        """Anchor positions as voxel index (i, j)."""
        out = []
        for gx, gy in self.m.anchors.get(key, []):
            x, y = gx / V.VOXEL, -gy / V.VOXEL
            out.append((int(np.floor(x + self.m.cx)), int(np.floor(y + self.m.cy))))
        return out

    def keepout(self):
        """Columns to leave alone: near doors, seats, muzzles and lights."""
        m = self.m
        ko = np.zeros((m.sx, m.sy), bool)
        for key, r in (("door", 5), ("seat", 6), ("muzzle", 3), ("lights", 2), ("tractor", 0)):
            for i, j in self.anchors(key):
                ko[max(i - r, 0):i + r + 1, max(j - r, 0):j + r + 1] = True
        return ko


def _set_top(c, mask, mat_ids):
    """Repaint the top voxel of the masked columns (mat_ids: scalar or array per column)."""
    m = c.m
    ii, jj = np.nonzero(mask & (c.h > 0))
    if len(ii) == 0:
        return
    vals = mat_ids if np.isscalar(mat_ids) else mat_ids[ii, jj]
    m.g[ii, jj, c.h[ii, jj] - 1] = vals
    c.top[ii, jj] = vals


def panels(c):
    """Patchwork of replaced panels: blocks of plating in the other shade."""
    m, rng = c.m, c.rng
    if c.p["panels"] <= 0:
        return
    pw, ph = (4, 3) if c.brand != "umbra" else (3, 3)
    ox, oy = rng.integers(0, pw), rng.integers(0, ph)
    bi = (np.arange(m.sx)[:, None] + ox) // pw
    bj = (np.arange(m.sy)[None, :] + oy) // ph
    # same choice on both sides of the centre line keeps the ship symmetric
    bj_sym = np.minimum(bj, (m.sy - 1 + oy) // ph - bj)
    key = (bi * 7919 + bj_sym * 104729 + zlib.crc32(c.key.encode())) % 9973
    pick = (key / 9973.0) < c.p["panels"]
    level = c.h == np.roll(c.h, 1, 0)   # only flat runs, never edges and trims
    _set_top(c, pick & c.paint & level, c.alt[c.top])


def _edges(c):
    h = c.h
    e = np.zeros_like(h, dtype=bool)
    for d, ax in ((1, 0), (-1, 0), (1, 1), (-1, 1)):
        e |= np.roll(h, d, ax) < h - 0
    return e & (h > 0)


def chips(c):
    """Paint chipped back to the metal along exposed edges and corners."""
    m, rng = c.m, c.rng
    if c.p["chips"] > 0:
        e = _edges(c) & c.paint
        pick = e & (rng.random(e.shape) < c.p["chips"])
        # chips come in little clusters: grow some by one cell along the edge
        grow = pick & (rng.random(e.shape) < 0.5)
        pick |= (np.roll(grow, 1, 0) | np.roll(grow, 1, 1)) & e
        _set_top(c, pick, c.chip[c.top])
    if c.p["wall_chips"] > 0:
        paint_ids = set(int(i) for i in c.paint_ids)
        for i in range(m.sx):
            for k in range(2, m.sz):
                col = np.nonzero(m.g[i, :, k])[0]
                if len(col) == 0:
                    continue
                for j in (col[0], col[-1]):
                    v = int(m.g[i, j, k])
                    if v in paint_ids and rng.random() < c.p["wall_chips"]:
                        m.g[i, j, k] = c.chip[v]


def soot(c):
    """Soot and heat staining ahead of every engine, scoring round the guns."""
    m, rng = c.m, c.rng
    if c.p["soot"] <= 0:
        return
    ii = np.arange(m.sx)[:, None]
    jj = np.arange(m.sy)[None, :]
    for (ai, aj) in c.anchors("engine"):
        # the hull just ahead of the nozzle: falls off over ~8 voxels forward
        dx = ii - ai
        dy = np.abs(jj - aj)
        reach = 9.0
        w = np.clip(1.0 - dx / reach, 0, 1) * (dx >= 1) * (dy <= 4 + dx * 0.3)
        p = w * c.p["soot"] * (0.9 - 0.12 * dy)
        pick = c.paint & (rng.random(p.shape) < p)
        heat = pick & (dx <= 3) & (rng.random(p.shape) < 0.35)
        _set_top(c, pick & ~heat, V.M["soot"])
        _set_top(c, heat, V.M["heat_blue"])
    for (ai, aj) in c.anchors("muzzle"):
        d = np.hypot(ii - ai, jj - aj)
        p = np.clip(1.0 - d / 4.0, 0, 1) * c.p["soot"]
        pick = c.paint & (rng.random(p.shape) < p) & (ii <= ai)
        _set_top(c, pick, V.M["soot"])


def streaks(c):
    """Dirt and oil swept aft along the top; drips down the side walls."""
    m, rng = c.m, c.rng
    if c.p["streaks"] <= 0:
        return
    grime, rust = V.M["grime"], V.M["rust_streak"]
    n = int(m.sx * m.sy * 0.004 * c.p["streaks"])
    cand = np.argwhere(c.paint)
    if len(cand):
        for _ in range(n):
            i, j = cand[rng.integers(len(cand))]
            mat = rust if rng.random() < c.p["rust"] else grime
            length = int(rng.integers(3, 9))
            h0 = c.h[i, j]
            for t in range(length):
                ii = i - t
                if ii < 0 or c.h[ii, j] != h0 or not c.paint[ii, j]:
                    break
                if rng.random() < 0.8 - t * 0.06:
                    m.g[ii, j, h0 - 1] = mat
                    c.top[ii, j] = mat
    # side walls: drips running down from seams, bolts and window rows
    paint_ids = set(int(i) for i in c.paint_ids)
    drips = int(m.sx * 0.35 * c.p["streaks"])
    for _ in range(drips):
        i = int(rng.integers(0, m.sx))
        side = 1 if rng.random() < 0.5 else -1
        zs = [k for k in range(3, m.sz) if m.g[i, :, k].any()]
        if not zs:
            continue
        k0 = int(rng.choice(zs))
        mat = rust if rng.random() < c.p["rust"] else grime
        length = int(rng.integers(2, 6))
        for t in range(length):
            k = k0 - t
            if k < 1:
                break
            col = np.nonzero(m.g[i, :, k])[0]
            if len(col) == 0:
                break
            j = col[-1] if side > 0 else col[0]
            if int(m.g[i, j, k]) not in paint_ids:
                break
            if rng.random() < 0.85 - t * 0.1:
                m.g[i, j, k] = mat


# ---------------------------------------------------------------- greebles


def _flat_spots(c, w, d, ko, used):
    """Top-left corners of w x d windows of flat paint (equal heights)."""
    m = c.m
    ok = c.paint & ~ko & ~used
    h = c.h
    spots = []
    for i in range(1, m.sx - w - 1):
        for j in range(1, m.sy - d - 1):
            if not ok[i, j]:
                continue
            win = h[i - 1:i + w + 1, j - 1:j + d + 1]
            if win.min() == win.max() and ok[i:i + w, j:j + d].all():
                spots.append((i, j))
    return spots


def _v(c, i, j, k, mat):
    if 0 <= i < c.m.sx and 0 <= j < c.m.sy and 0 <= k < c.m.sz:
        c.m.g[i, j, k] = V.M[mat] if isinstance(mat, str) else mat


def _top(c, i, j, mat):
    hh = c.h[i, j]
    if hh > 0:
        _v(c, i, j, hh - 1, mat)


GREEBLE = {   # kind -> footprint (x, y)
    "hatch": (4, 3), "vent": (3, 3), "cap": (2, 2), "goldcap": (2, 2), "antenna": (1, 1),
    "bump": (2, 2), "hazard": (4, 2), "ring": (1, 1), "lamp": (1, 1), "number": (3, 2),
    "kills": (4, 1), "stripe": (5, 1),
}


def _place(c, kind, i, j):
    m, rng, p = c.m, c.rng, c.p
    h = int(c.h[i, j])
    base = int(c.top[i, j])
    alt = int(c.alt[base]) or base
    metal = p["trim_metal"]
    if kind == "hatch":
        # outlined access panel with a handle and (sometimes) a status lamp
        for a in range(4):
            for b in range(3):
                edge = a in (0, 3) or b in (0, 2)
                _top(c, i + a, j + b, p["seam"] if edge else alt)
        _top(c, i + 2, j + 1, "bare_metal")
        if rng.random() < 0.4 and p["lamp"]:
            _top(c, i + 3, j + 1, p["lamp"])
    elif kind == "vent":
        # sunk grille: alternate slats drop one voxel
        for a in range(3):
            for b in range(3):
                if a % 2 == 0:
                    _v(c, i + a, j + b, h - 1, "dark")
                else:
                    _top(c, i + a, j + b, metal)
        if rng.random() < 0.6:
            _top(c, i - 1, j + 1, "soot") if i > 0 and c.paint[i - 1, j + 1] else None
    elif kind in ("cap", "goldcap"):
        # raised service / fuel cap, 2x2 with a dark centre-ish notch
        mat = "corv_gold" if kind == "goldcap" else "steel"
        for a in range(2):
            for b in range(2):
                _v(c, i + a, j + b, h, mat)
        _v(c, i, j, h, "gunmetal2" if kind == "cap" else "corv_gold2")
    elif kind == "antenna":
        tall = int(rng.integers(3, 6))
        if h + tall + 1 >= m.sz:
            return False
        _v(c, i, j, h, "gunmetal2")
        for k in range(1, tall):
            _v(c, i, j, h + k, "steel")
        if rng.random() < 0.5:
            _v(c, i, j, h + tall, p["lamp"] or "lamp_red")
    elif kind == "bump":
        # sensor blister: raised steel 2x2 with a dark eye
        for a in range(2):
            for b in range(2):
                _v(c, i + a, j + b, h, "steel2" if c.brand != "helix" else "helix_white2")
        _v(c, i + 1, j, h, "dark" if c.brand != "helix" else "glass")
    elif kind == "hazard":
        for a in range(4):
            for b in range(2):
                _top(c, i + a, j + b, "hazard" if (a + b) % 2 == 0 else "hazard_k")
    elif kind == "ring":
        # tie-down / lifting ring
        _v(c, i, j, h, "steel")
        _top(c, i, j, "dark")
    elif kind == "lamp":
        if not p["lamp"]:
            return False
        _v(c, i, j, h, p["lamp"])
    elif kind == "number":
        # stencilled hull number: two short bars and a dot
        st = p["stencil"]
        _top(c, i, j, st)
        _top(c, i, j + 1, st)
        _top(c, i + 2, j, st)
        _top(c, i + 2, j + 1, st)
        _top(c, i + 1, j + 1, st)
    elif kind == "kills":
        # kill marks: a row of short red / white ticks
        for a in range(4):
            if a % 2 == 0:
                _top(c, i + a, j, p["stencil"] if base != V.M["war_red"] else "dark")
            else:
                _top(c, i + a, j, "war_red" if base != V.M["war_red"] else "stencil")
    elif kind == "stripe":
        # thin cyan pinstripe with a lit end
        for a in range(5):
            _top(c, i + a, j, p["stencil"])
        _top(c, i + 4, j, p["lamp"])
    return True


def greebles(c):
    m, rng, p = c.m, c.rng, c.p
    if p["greebles"] <= 0 or not p["kinds"]:
        return
    ko = c.keepout()
    used = np.zeros((m.sx, m.sy), bool)
    area = int(c.paint.sum())
    n = int(area / 70.0 * p["greebles"]) + 2
    kinds = list(p["kinds"])
    cap = {"antenna": 2 + m.sx // 60, "lamp": 3 + m.sx // 50, "kills": 1, "stripe": 4, "hazard": 4}
    count = {}
    placed = 0
    tries = 0
    spots_cache = {}
    while placed < n and tries < n * 10:
        tries += 1
        kind = kinds[int(rng.integers(len(kinds)))]
        if count.get(kind, 0) >= cap.get(kind, 99):
            continue
        w, d = GREEBLE[kind]
        if (w, d) not in spots_cache:
            spots_cache[(w, d)] = _flat_spots(c, w, d, ko, used)
        spots = [s for s in spots_cache[(w, d)] if not used[s[0]:s[0] + w, s[1]:s[1] + d].any()]
        spots_cache[(w, d)] = spots
        if not spots:
            continue
        i, j = spots[int(rng.integers(len(spots)))]
        if _place(c, kind, i, j):
            used[max(i - 1, 0):i + w + 1, max(j - 1, 0):j + d + 1] = True
            count[kind] = count.get(kind, 0) + 1
            placed += 1
    c.refresh()


def finish(m, name):
    """Run the whole lived-in pass on hull model m (exported as `name`).
    Models with no wear profile (stations, turrets, yards) pass unchanged."""
    if brand_of(name) is None:
        return m
    c = _Ctx(m, name)
    greebles(c)
    c.refresh()
    panels(c)
    soot(c)
    streaks(c)
    chips(c)
    return m
